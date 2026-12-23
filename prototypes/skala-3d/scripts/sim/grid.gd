extends RefCounted
## Rutnätssimulering (port av src/sim/grid.ts, geometry.ts och module.ts).
## Entiteter är Dictionary med fältet "kind". Tickordningen är listans ordning, så simuleringen är deterministisk.

const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Production = preload("res://scripts/sim/production.gd")

const DX := [0, 1, 0, -1]
const DY := [-1, 0, 1, 0]
const UTIL_A := 1.0 / 600.0

# Vyn behöver veta vilken utgång som verkligen tog emot varan, även om den
# passerar flera förgreningar mellan två bilder. Händelserna sparas inte.
signal junction_entered(part: Dictionary)
signal junction_exited(part: Dictionary, direction: int)

# Räknarna hör till öppna vyer. De ingår varken i entiteterna, sparfilen
# eller nätverkets kontrollsumma. Två inlopp för samma vara räknas var för sig.
class PortMeter:
	var received := {}
	var shipped := {}
	var steps := 0

var meters := {} # id -> PortMeter
var production: Production # endast aktiva rutnät, aldrig ritbord eller provmätningar

var entities: Array = []
var next_id := 1
var rev := 0
var output_rev := 0 # Ändrad varusort i en lagerutgång påverkar spårning, inte simuleringens rutnät.
var parts_rev := 0 # påverkar vilka delar som ingår i varje grupp
var fluid_rev := 0 # rör, vätskemaskiner och biokraftverk
var power_rev := 0 # ändras bara när stolpar, kraftverk, borrar eller containrar byggs, rivs eller ändras
var _idx := {}
var _idx_rev := -1
# De senaste ändringarna, en per steg i `rev`, så att vyn kan rita om bara det som ändrats:
# [rev, x, y, w, h, borttaget id eller -1]. touch() lägger [rev], som betyder "vad som helst kan ha ändrats".
var changes: Array = []
const CHANGES_MAX := 256
# det tick() behöver, uträknat en gång per ändring av rutnätet i stället för en gång per tick
var _t_rev := -1
var _t_ents: Array = [] # entiteterna i tickordning
var _t_fwd: Array = [] # för band och vanliga lager: det som står på rutan framför
var _t_steps := {} # id -> FlowSteps för den ritning som faktiskt körs
var _t_ports := {} # containerns id -> anslutningar i världens koordinater
## Band som står i kö vilar: ett fullt band vars band framför också är fullt kan inte göra något förrän det
## framför har lämnat sin vara. Då väcks det. Resultatet är detsamma steg för steg, men en fabrik som
## står och väntar kostar nästan ingenting.
var _t_sleep := PackedByteArray()
## Inför autosparning kopieras bandens fasta uppgifter i små omgångar.
## Ordningen följer transportregistret. Ombyggnad nollställer båda.
var _prepared: Array = []
var _changed_belts := PackedByteArray() # bara dessa band behöver aktuellt innehåll vid sparning
var _t_back: Array = [] # för varje entitet: index på banden som matar in i den (eller null)
## En vara på väg längs ett band räknas inte upp i varje steg. Bandet vilar (läge 2) och väcks det steg då
## varan är framme. Ett tomt band vilar (läge 1) tills någon lämnar en vara på det. Resultatet är detsamma
## steg för steg, men `prog` på ett band med en vara på väg är inaktuell mellan gångerna: den som läser den
## går genom belt_prog(), och to_data() skriver tillbaka alla innan något sparas eller jämförs.
var _t_at := {} # entitetens id -> index i tickordningen
var _t_fwdi := PackedInt32Array() # index på bandet framför, eller -1
var _t_due := PackedInt32Array() # för varje band med en vara på väg: steget då den är framme, annars -1
var _t_now := 0 # numret på steget som pågår, eller mellan stegen på nästa steg
var _t_bs := 0 # bandens steg per ruta när dagens väntetider räknades ut
var _t_in := false # ett steg pågår
## Det som står i kö försöker inte lämna sin vara i varje steg. Ett band, en delare eller en sorterare vars
## mottagare är full vilar (läge 3), och en borr eller en bandbro låter bli att försöka (_t_blk), tills
## mottagaren har lämnat ifrån sig något. Bara mottagare vars plats ändras i tick() räknas: band, bandbro,
## delare, sorterare och container. Lager, kraftverk och arbetsbänk ändras utifrån, så dit försöker man som förr.
var _t_wait: Array = [] # för varje entitet: index på dem som väntar på att den ska få plats (eller null)
var _t_blk := PackedByteArray() # för varje entitet: vilka av dess utgångar som väntar (en bit per utgång)
const WAITABLE := {"belt": true, "bridge": true, "splitter": true, "sorter": true, "instance": true}

## `i` väntar på att det som står på rutan (x, y) ska få plats. Svarar om det går att vänta på:
## en tom ruta får aldrig plats (förrän något byggs, och då räknas allt om), så den går också att vänta på.
func _wait_on(i: int, x: int, y: int) -> bool:
	var t = at(x, y)
	if t == null:
		return true
	if not WAITABLE.has(t.kind):
		return false
	return _wait_for(i, _t_at.get(t.id, -1))

func _wait_for(i: int, j: int) -> bool:
	if j < 0:
		return false
	var ws = _t_wait[j]
	if ws == null:
		_t_wait[j] = PackedInt32Array([i])
	elif not ws.has(i):
		ws.append(i)
	return true

## Entiteten `j` har fått plats: de som väntade på den försöker igen.
func _wake(j: int) -> void:
	var ws = _t_wait[j]
	if ws == null or ws.is_empty():
		return
	for k in ws:
		if _t_sleep[k] == 3:
			_t_sleep[k] = 0
		_t_blk[k] = 0
	ws.clear()
var _t_cur := -1 # entiteten som steget står på

## Skriver tillbaka `prog` för varorna som är på väg. Går att anropa hur ofta som helst mellan stegen.
func sync_prog() -> void:
	if _t_in:
		return
	for j in _t_due.size():
		var d: int = _t_due[j]
		if d >= 0:
			_t_ents[j].prog = _t_bs - (d - _t_now + 1)

## Hur många steg varan på bandet har rört sig, också när bandet vilar.
func belt_prog(e: Dictionary) -> int:
	if _t_bs > 0:
		var j: int = _t_at.get(e.id, -1)
		if j >= 0 and j < _t_due.size() and is_same(_t_ents[j], e):
			var d: int = _t_due[j]
			if d >= 0:
				return _t_bs - (d - _t_now + 1)
	return e.prog

## Ett band har fått en vara: det vilar tills varan är framme. `passed` säger att bandets tur i det här
## steget redan har varit, så att varan börjar röra sig först i nästa steg.
func _belt_wait(j: int, passed: bool) -> void:
	if j < _prepared.size():
		_changed_belts[j] = 1
	var due: int = _t_now + _t_bs - (0 if passed else 1)
	if due <= _t_now:
		_t_sleep[j] = 0
		return
	_t_due[j] = due
	_t_sleep[j] = 2

static func opposite(d: int) -> int: return (d + 2) % 4
static func left(d: int) -> int: return (d + 3) % 4
static func right(d: int) -> int: return (d + 1) % 4

# ---------- grund ----------

func transport_tick() -> int:
	return _t_now if _t_in else _t_now - 1

## Ett vanligt band har spår -1. På en bro går det övre spåret (1) först.
static func pickup_lane(e: Dictionary) -> int:
	if e.kind == "bridge":
		return 1 if e.lanes[1] != null else 0
	return -1

static func belt_item(e, lane: int) -> String:
	if e != null:
		if e.kind == "belt" and lane == -1 and e.item != null:
			return e.item
		if e.kind == "bridge" and lane in [0, 1] and e.lanes[lane] != null:
			return e.lanes[lane].item
	return ""

## Mellan två steg kan spelaren ta en vara som redan har en bokad ankomst.
## Ta bort även den tiden och väck bara dem som står i kö till just den rutan.
func take_belt_item(e, lane: int, expected: String) -> bool:
	if expected == "" or belt_item(e, lane) != expected:
		return false
	var i: int = _t_at.get(e.id, -1)
	if e.kind == "bridge":
		e.lanes[lane] = null
		if _t_rev == rev and i >= 0:
			_t_blk[i] &= ~(1 << lane)
			_wake(i)
	else:
		e.item = null
		e.prog = 0
		if i >= 0 and is_same(_t_ents[i], e):
			_t_due[i] = -1 # även före sync_prog när rutnätet är på väg att byggas om
			_belt_emptied(i)
	return true

func _belt_emptied(i: int) -> void:
	if i < _prepared.size():
		_changed_belts[i] = 1
	_t_sleep[i] = 1
	var incoming = _t_back[i]
	if incoming != null:
		for k in incoming:
			if _t_sleep[k] == 1:
				_t_sleep[k] = 0
	_wake(i)

## Bara sorterarens utgångsval har ändrats. Väck eventuell kö och
## rita om lokalt utan att bygga om rutregistret eller elnätet.
func change_filter(part: Dictionary, item: String) -> void:
	if part.filter == item:
		return
	part.filter = item
	if _t_rev == rev:
		_t_sleep[_t_at[part.id]] = 0
	_setting_changed(part)

## Recept och filter syns på modellen, men flyttar inga delar eller band.
func _setting_changed(part: Dictionary) -> void:
	if _t_rev == rev:
		_t_rev += 1
	if _idx_rev == rev:
		_idx_rev += 1
	rev += 1
	_log_change([rev, int(part.x), int(part.y), int(part.w), int(part.h), -1])

func change_recipe(machine: Dictionary, recipe: String) -> void:
	if machine.recipe == recipe:
		return
	machine.recipe = recipe
	machine.inbuf = {}
	machine.prog = -1
	machine.out = 0
	machine.missing = null
	machine.status = "idle"
	_setting_changed(machine)

## Ny version på samma plats. Väntande inlopp måste få försöka igen
## även om portarna flyttat. Vid annan storlek byggs bandens länkar om.
func instance_changed(e: Dictionary, old_size: Vector2i) -> void:
	var size := Vector2i(e.w, e.h)
	if size == old_size:
		if _idx_rev == rev:
			_idx_rev += 1
		if _t_rev == rev:
			_wake(_t_at[e.id])
			_t_ports.erase(e.id)
			_t_rev += 1
	elif _idx_rev == rev:
		var pos := Vector2i(e.x, e.y)
		for y in old_size.y:
			for x in old_size.x:
				_idx.erase(pos + Vector2i(x, y))
		for y in size.y:
			for x in size.x:
				_idx[pos + Vector2i(x, y)] = e
		_idx_rev += 1
	rev += 1
	power_rev += 1
	_log_change([rev, int(e.x), int(e.y), maxi(size.x, old_size.x), maxi(size.y, old_size.y), -1])

func touch() -> void:
	parts_rev += 1
	rev += 1
	power_rev += 1
	fluid_rev += 1
	_log_change([rev])

## Byggena och rivningarna sedan version `since`, eller null om allt måste gås igenom
## (touch() har anropats, eller så räcker loggen inte så långt bakåt).
func changes_since(since: int):
	var k: int = rev - since
	if since < 0 or k <= 0 or k > changes.size():
		return null
	var out := changes.slice(changes.size() - k)
	for i in k:
		var c: Array = out[i]
		if c.size() < 6 or c[0] != since + 1 + i:
			return null
	return out

func _log_change(c: Array) -> void:
	changes.append(c)
	if changes.size() > CHANGES_MAX:
		changes = changes.slice(CHANGES_MAX / 2)

static func _uses_fluid(e: Dictionary) -> bool:
	return e.kind == "vatska" or (e.kind == "power" and e.ptype == "biokraft")

static func _power_kind(e: Dictionary) -> bool:
	return e.kind == "power" or power_user(e)

## Det som drar el i världen: borrar, containrar, fältreläer, pumpar och vätskemaskiner.
static func power_user(e: Dictionary) -> bool:
	return e.kind == "drill" or e.kind == "instance" or e.kind == "rela" or (e.kind == "vatska" and B.FLUID_PARTS[e.vt].has("kw"))

## En del i vätskesystemet: rör, tank, pump, post eller maskin. `fl` är litrarna den håller, `fk` vilken vätska.
static func make_fluid(vt: String, x: int, y: int, rot: int) -> Dictionary:
	var d: Dictionary = B.FLUID_PARTS[vt]
	var size := rotated_size(d.w, d.h, rot)
	var e := {"kind": "vatska", "vt": vt, "x": x, "y": y, "w": size.x, "h": size.y, "rot": rot, "fl": 0, "fk": "", "fnet": -1, "st": "idle"}
	if d.has("kw"):
		e["net"] = -1
		e["pw"] = 1.0
	if d.get("machine", false):
		e["prog"] = -1
		e["buf"] = {}
		e["made"] = 0
		e["out"] = {}
		e["rc"] = 0
	if d.get("valve", false):
		e["mode"] = 0
	return e

## Receptet en vätskemaskin kör: spjälkaren har flera att välja på, de andra ett.
static func fluid_recipe(e: Dictionary) -> Dictionary:
	var d: Dictionary = B.FLUID_PARTS[e.vt]
	if d.has("recipes"):
		return d.recipes[clampi(int(e.get("rc", 0)), 0, d.recipes.size() - 1)]
	return d

## Bara delar med egen volym ingår i nätet. Maskiner och ventiler arbetar mot ett eller flera nät.
static func fluid_member(e: Dictionary) -> bool:
	return e.kind == "vatska" and B.FLUID_PARTS[e.vt].has("cap")

static func has_pipe_port(e: Dictionary) -> bool:
	if e.kind == "vatska":
		var part: Dictionary = B.FLUID_PARTS[e.vt]
		return not part.get("harvest", false) and not part.get("dry", false)
	return e.kind == "power" and e.ptype == "biokraft"

## Samma kontakter för simulering, spökbild och färdig modell. En kontakt per granne,
## mitt på den gemensamma kanten. Behåll ordningen som avgör vilket tomt rör en maskin fyller först.
func fluid_links(e: Dictionary) -> Array:
	var links := []
	if not has_pipe_port(e):
		return links
	var seen := {}
	for dx in int(e.w):
		_pipe_contact(links, seen, e, at(e.x + dx, e.y - 1), 0)
		_pipe_contact(links, seen, e, at(e.x + dx, e.y + e.h), 2)
	for dy in int(e.h):
		_pipe_contact(links, seen, e, at(e.x - 1, e.y + dy), 3)
		_pipe_contact(links, seen, e, at(e.x + e.w, e.y + dy), 1)
	if e.get("vt") == "rorbro":
		for d in [1, 3, 2, 0]:
			var other = at(e.x + 2 * DX[d], e.y + 2 * DY[d])
			if other != null and other.get("vt") == "rorbro":
				links.append({"other": other, "dir": d, "span": true, "at": Vector2(e.x + 0.5 + DX[d], e.y + 0.5 + DY[d])})
	return links

func pipe_under_bridge(x: int, y: int) -> bool:
	for d in 2:
		var a = at(x + DX[d], y + DY[d])
		if a != null and a.get("vt") == "rorbro":
			var b = at(x - DX[d], y - DY[d])
			if b != null and b.get("vt") == "rorbro":
				return true
	return false

## En sockel ansluter på marken utanför bron. Mot mittfältet går den upp
## till spannet. d pekar från markröret mot sockeln.
func _under_span(pipe: Dictionary, d: int, placing_pillar: bool) -> bool:
	var far = at(pipe.x - DX[d], pipe.y - DY[d])
	if far != null and far.get("vt") == "rorbro":
		return true
	# Om röret byggdes först får första pelaren inte tappa ur det.
	if not placing_pillar or (far != null and has_pipe_port(far)):
		return false
	for side in [left(d), right(d)]:
		var along = at(pipe.x + DX[side], pipe.y + DY[side])
		if along == null or along.get("vt") != "ror":
			return false
	return true

## Spara isoleringen på markröret. Att riva ena pelaren får aldrig
## koppla ihop två nät. Redan sparade kopplingar behåller sitt beteende.
func _set_crossing(e: Dictionary) -> void:
	var pillar: bool = e.vt == "rorbro"
	for d in 4:
		var neighbor = at(e.x + DX[d], e.y + DY[d])
		if neighbor == null or neighbor.get("vt") != ("ror" if pillar else "rorbro"):
			continue
		var pipe: Dictionary = neighbor if pillar else e
		var axis := 1 << (d % 2)
		var mask := int(pipe.get("under_span", 0)) & ~axis
		if _under_span(pipe, opposite(d) if pillar else d, pillar):
			mask |= axis
		if mask != 0:
			pipe.under_span = mask
		else:
			pipe.erase("under_span")

func _pipe_contact(links: Array, seen: Dictionary, e: Dictionary, o, d: int) -> void:
	if o == null or seen.has(o.id) or not has_pipe_port(o) or not (fluid_member(e) or fluid_member(o)):
		return
	var pillar: bool = e.get("vt") == "rorbro"
	if (pillar and o.get("vt") == "ror") or (e.get("vt") == "ror" and o.get("vt") == "rorbro"):
		var pipe: Dictionary = o if pillar else e
		if e.has("id"):
			if int(pipe.get("under_span", 0)) & (1 << (d % 2)):
				return
		elif _under_span(pipe, opposite(d) if pillar else d, pillar):
			return
	if (e.get("vt") == "ventil" and e.rot % 2 != d % 2) or (o.get("vt") == "ventil" and o.rot % 2 != d % 2):
		return
	seen[o.id] = true
	var x := (maxi(e.x, o.x) + mini(e.x + e.w, o.x + o.w)) * 0.5
	var y := (maxi(e.y, o.y) + mini(e.y + e.h, o.y + o.h)) * 0.5
	links.append({"other": o, "dir": d, "span": false, "at": Vector2(x, y)})

## Sant om två byggnader har en sida mot varandra (hörn mot hörn räknas inte).
static func touching(a: Dictionary, b: Dictionary) -> bool:
	var ox: int = mini(a.x + a.w, b.x + b.w) - maxi(a.x, b.x)
	var oy: int = mini(a.y + a.h, b.y + b.h) - maxi(a.y, b.y)
	return (ox > 0 and oy == 0) or (oy > 0 and ox == 0)

func index() -> Dictionary:
	if _idx_rev == rev:
		return _idx
	_idx = {}
	for e in entities:
		for dy in int(e.h):
			for dx in int(e.w):
				_idx[Vector2i(e.x + dx, e.y + dy)] = e
	_idx_rev = rev
	return _idx

func at(x: int, y: int):
	return index().get(Vector2i(x, y), null)

func is_free(x: int, y: int, w: int, h: int, ignore_id := -1) -> bool:
	var idx := index()
	for dy in h:
		for dx in w:
			var e = idx.get(Vector2i(x + dx, y + dy), null)
			if e != null and e.id != ignore_id:
				return false
	return true

func add(e: Dictionary) -> Dictionary:
	if e.get("vt") in ["ror", "rorbro"]:
		_set_crossing(e)
	e.id = next_id
	next_id += 1
	entities.append(e)
	parts_rev += 1
	var fresh := _idx_rev == rev
	rev += 1
	if fresh:
		# rutregistret följer med i stället för att byggas om från början vid varje bygge
		for dy in int(e.h):
			for dx in int(e.w):
				_idx[Vector2i(e.x + dx, e.y + dy)] = e
		_idx_rev = rev
	_log_change([rev, int(e.x), int(e.y), int(e.w), int(e.h), -1])
	if _power_kind(e):
		power_rev += 1
	if _uses_fluid(e):
		fluid_rev += 1
	if _t_rev >= 0 and _t_rev == rev - 1 and _t_bs == belt_step and not _t_in:
		_append_tick_part(e)
	return e

func remove(id: int) -> void:
	for i in entities.size():
		if entities[i].id == id:
			var e: Dictionary = entities[i]
			if _power_kind(e):
				power_rev += 1
			if _uses_fluid(e):
				fluid_rev += 1
			entities.remove_at(i)
			parts_rev += 1
			var fresh := _idx_rev == rev
			rev += 1
			if fresh:
				for dy in int(e.h):
					for dx in int(e.w):
						var c := Vector2i(e.x + dx, e.y + dy)
						if is_same(_idx.get(c, null), e):
							_idx.erase(c)
						else:
							fresh = false # något annat stod på samma ruta: bygg om registret
				if fresh:
					_idx_rev = rev
			_log_change([rev, int(e.x), int(e.y), int(e.w), int(e.h), id])
			return

func find_id(id: int):
	if _t_rev == rev:
		var i: int = _t_at.get(id, -1)
		return _t_ents[i] if i >= 0 else null
	for e in entities:
		if e.id == id:
			return e
	return null

func to_data() -> Dictionary:
	sync_prog()
	return {"entities": entities, "next_id": next_id}

func prepare_save(batch := 128) -> void:
	var first := _prepared.size()
	if _t_rev != rev or first == entities.size():
		return
	var stop := mini(first + batch, entities.size())
	_prepared.resize(stop)
	_changed_belts.resize(stop)
	for i in range(first, stop):
		var e: Dictionary = entities[i]
		if e.kind == "belt":
			_prepared[i] = e.duplicate(true)
			_changed_belts[i] = int(_t_sleep[i] != 1 and _t_sleep[i] != 3)

## Anropas efter to_data. Lämna över hela listan till skrivartråden.
## Alla nytillkomna och förändrade delar får sitt aktuella innehåll här.
func snapshot_entities() -> Array:
	var frozen := _prepared
	_prepared = []
	if _t_rev != rev or frozen.is_empty():
		return entities.duplicate(true)
	frozen.resize(entities.size())
	for i in entities.size():
		var belt = frozen[i]
		if belt == null:
			frozen[i] = entities[i].duplicate(true)
			continue
		if _changed_belts[i] == 0:
			continue
		var e: Dictionary = entities[i]
		# to_data har synkat prog. Last, läge och turordning vid en
		# sammanfogning är de enda bandfält som simuleringen ändrar.
		belt.item = e.item
		belt.prog = e.prog
		if e.has("merge_from"):
			belt.merge_from = e.merge_from
	return frozen

static func from_data(d: Dictionary) -> Grid:
	var g := Grid.new()
	g.entities = d.entities
	g.next_id = d.next_id
	g.rev = 1
	return g

# ---------- konstruktorer ----------

static func rotated_size(w: int, h: int, rot: int) -> Vector2i:
	return Vector2i(w, h) if rot % 2 == 0 else Vector2i(h, w)

static func make_belt(x: int, y: int, rot: int) -> Dictionary:
	return {"kind": "belt", "x": x, "y": y, "w": 1, "h": 1, "rot": rot, "item": null, "prog": 0}

static func make_bridge(x: int, y: int) -> Dictionary:
	return {"kind": "bridge", "x": x, "y": y, "w": 1, "h": 1, "rot": 0, "lanes": [null, null]}

static func make_splitter(x: int, y: int, rot: int) -> Dictionary:
	return {"kind": "splitter", "x": x, "y": y, "w": 1, "h": 1, "rot": rot, "item": null, "ptr": 0}

static func make_sorter(x: int, y: int, rot: int, filter: String) -> Dictionary:
	return {"kind": "sorter", "x": x, "y": y, "w": 1, "h": 1, "rot": rot, "item": null, "filter": filter}

static func make_machine(mtype: String, x: int, y: int, rot: int, recipe = null) -> Dictionary:
	var d: Dictionary = B.MACHINES[mtype]
	var s := rotated_size(d.w, d.h, rot)
	var r = d.fixed if d.fixed != "" else recipe
	return {"kind": "machine", "mtype": mtype, "x": x, "y": y, "w": s.x, "h": s.y, "rot": rot, "recipe": r,
		"inbuf": {}, "out": 0, "prog": -1, "util": 0.0, "status": "idle", "missing": null}

static func make_source(x: int, y: int, rot: int, item: String, role: String, rate: float, cap: int, stock: float, pid := "") -> Dictionary:
	return {"kind": "source", "x": x, "y": y, "w": 1, "h": 1, "rot": rot, "item": item, "role": role, "rate": rate,
		"cap": cap, "stock": stock, "acc": 0.0, "emitted": 0, "port_id": pid}

static func make_sink(x: int, y: int, rot: int, role: String, pid := "") -> Dictionary:
	return {"kind": "sink", "x": x, "y": y, "w": 1, "h": 1, "rot": rot, "role": role, "counts": {}, "port_id": pid}

static func make_drill(x: int, y: int, rot: int, item) -> Dictionary:
	return {"kind": "drill", "x": x, "y": y, "w": 2, "h": 2, "rot": rot, "item": item, "prog": 0, "out": 0, "util": 0.0}

## Elstolpe eller kraftverk. `ptype` är en nyckel i B.POWER.
static func make_power(ptype: String, x: int, y: int, rot := 0) -> Dictionary:
	var d: Dictionary = B.POWER[ptype]
	return {"kind": "power", "ptype": ptype, "x": x, "y": y, "w": d.w, "h": d.h, "rot": rot, "fuel": 0, "burn": 0.0, "lit": false}

## En odlingsbädd: fyra platser där skott växer till savträd. -1 är en tom plats, annars hur långt trädet har vuxit.
static func make_bed(x: int, y: int, rot := 0) -> Dictionary:
	return {"kind": "odling", "x": x, "y": y, "w": 3, "h": 3, "rot": rot, "plots": [-1, -1, -1, -1], "fert": B.FERT_MAX}

static func make_rela(x: int, y: int, rot := 0) -> Dictionary:
	return {"kind": "rela", "x": x, "y": y, "w": 2, "h": 2, "rot": rot, "net": -1, "pw": 0.0}

## Antal tomma rutor mellan två fotytor (0 om de ligger kant i kant eller överlappar).
static func gap(a: Dictionary, b: Dictionary) -> int:
	return maxi(maxi(maxi(a.x - (b.x + b.w), b.x - (a.x + a.w)), maxi(a.y - (b.y + b.h), b.y - (a.y + a.h))), 0)

## Arbetssteg den här ticken: 1 med full el, 0 utan. `pw` 0.5 ger ett steg varannan tick.
## Spelet sätter `pw` på borrar och containrar i världen. Saknas det (bänken, tester utan spel) går allt som vanligt.
static func power_steps(e: Dictionary) -> int:
	var p: float = e.get("pw", 1.0)
	if p >= 1.0:
		return 1
	if p <= 0.0:
		return 0
	var a: float = e.get("pacc", 0.0) + p
	var n := int(a)
	e.pacc = a - n
	return n

static func make_workbench(x: int, y: int, w: int, h: int) -> Dictionary:
	return {"kind": "workbench", "x": x, "y": y, "w": w, "h": h, "rot": 0}

static func empty_flow() -> Dictionary:
	return {"inbuf": {}, "outacc": {}, "util": 0.0, "status": "starve", "reason": "startar"}

## Flödesmodellen lagrar delar av en vara. Matcha sida och vara, helst
## samma port, och flytta även decimalerna. Bara hela varor får tas ut.
static func transfer_flow(old: Dictionary, card: Dictionary, target := {}) -> Dictionary:
	var flow := empty_flow()
	var spare := {}
	for side in ["inputs", "outputs"]:
		var buf := "inbuf" if side == "inputs" else "outacc"
		for p in card[side]:
			var suffix: String = "" if side == "inputs" else "|" + p.item
			var n: float = old[buf].get(p.port + suffix, 0.0)
			if n <= 0:
				continue
			var dest := ""
			for q in target.get(side, []):
				if p.item == q.item and (dest == "" or q.port == p.port):
					dest = q.port
			if dest != "":
				var key := dest + suffix
				flow[buf][key] = flow[buf].get(key, 0.0) + n
			else:
				spare[p.item] = spare.get(p.item, 0.0) + n
	var cargo := {}
	for it in spare:
		var whole := floori(spare[it] + FLOW_EPS)
		if whole > 0:
			cargo[it] = whole
	return {"flow":flow, "cargo":cargo}

## Fysiskt innehåll separat från byggpriset. Påbörjade jobb har redan
## dragit sina råvaror, men har ännu inte skapat någon färdig produkt.
static func contents(e: Dictionary, ctx = null) -> Dictionary:
	var cargo := {}
	match e.kind:
		"belt", "splitter", "sorter":
			if e.item != null:
				cargo[e.item] = 1
		"bridge":
			for lane in e.lanes:
				if lane != null:
					cargo[lane.item] = cargo.get(lane.item, 0) + 1
		"source":
			if e.role in ["hatch","feeder"] and e.stock >= 1:
				cargo[e.item] = int(e.stock)
		"sink":
			if e.role == "depot":
				cargo = e.get("inv", {}).duplicate()
		"machine":
			for it in e.inbuf:
				if e.inbuf[it] > 0:
					cargo[it] = int(e.inbuf[it])
			if e.recipe != null:
				var r: Dictionary = B.RECIPES[e.recipe]
				if e.prog >= 0:
					cargo = add_cost(cargo, r.inputs)
				if e.out > 0:
					cargo[r.output] = cargo.get(r.output, 0) + int(e.out)
		"instance":
			if ctx != null:
				var v = ctx.get_version(e.module_id, e.version)
				if v != null:
					cargo = transfer_flow(e.flow, v.card).cargo
		"drill":
			if e.out > 0 and e.item != null:
				cargo[e.item] = int(e.out)
		"power":
			if e.ptype == "batteribank":
				cargo = e.get("out", {}).duplicate()
				if e.fuel > 0:
					cargo["laddat"] = int(e.fuel)
				if e.burn > 0:
					cargo["batteri"] = int(cargo.get("batteri", 0)) + 1
			elif e.ptype in B.BURNERS:
				if e.fuel > 0:
					cargo["kol"] = int(e.fuel)
				if e.get("wood", 0) > 0:
					cargo["ved"] = int(e.wood)
		"vatska":
			if e.has("buf"):
				cargo = add_cost(e.buf, e.out)
				if e.prog >= 0:
					cargo = add_cost(cargo, fluid_recipe(e).get("solid", {}))
					# Provstationens del av satsen följer med vid flytt.
					if e.has("sample_used"):
						cargo.bauxit -= e.sample_used
						if cargo.bauxit == 0:
							cargo.erase("bauxit")
	return cargo

static func make_instance(module_id: String, version: int, x: int, y: int, rot: int, frame: Vector2i) -> Dictionary:
	var b := box_size(frame)
	var s := rotated_size(b.x, b.y, rot)
	return {"kind": "instance", "module_id": module_id, "version": version, "x": x, "y": y, "w": s.x, "h": s.y, "rot": rot,
		"flow": empty_flow(), "pending": null, "stale": false, "flash": 0}

# ---------- geometri ----------

static func port_id(p: Dictionary) -> String:
	return "%d:%d" % [p.edge, p.offset]

## Lådans storlek i världen: ramens mått delat med två, avrundat uppåt.
static func box_size(frame: Vector2i) -> Vector2i:
	return Vector2i(ceili(frame.x / 2.0), ceili(frame.y / 2.0))

## Var portarna hamnar på lådan, givet ramens portar och lådans rotation.
static func box_ports(frame: Vector2i, ports: Array, rot: int) -> Array:
	var b := box_size(frame)
	var out := []
	for p in ports:
		var o: int = int(p.offset) / 2
		var x := 0
		var y := 0
		match int(p.edge):
			0: x = o; y = 0
			1: x = b.x - 1; y = o
			2: x = o; y = b.y - 1
			_: x = 0; y = o
		var W := b.x
		var H := b.y
		var d: int = p.edge
		for i in rot:
			var nx := H - 1 - y
			var ny := x
			x = nx; y = ny
			var t := W; W = H; H = t
			d = (d + 1) % 4
		out.append({"id": port_id(p), "dir": p.dir, "item": p.item, "cx": x, "cy": y, "outward": d})
	return out

## Portar som skulle hamna på samma ruta och sida på lådan.
## Släpets riktning (från draget mot axeln) när draget har flyttat sig till `hitch`.
## Axeln rullar bara längs släpet, så den dras efter framåt och viker sig när bilen backar.
## `back` är bilens riktning bakåt; vinkeln mellan dem stannar vid `max_ang` (släpet slår i bilen).
static func trailer_dir(hitch: Vector2, axle: Vector2, back: Vector2, max_ang: float) -> Vector2:
	var d := axle - hitch
	d = back if d.length() < 0.001 else d.normalized()
	var a := back.angle_to(d)
	if absf(a) > max_ang:
		d = back.rotated(signf(a) * max_ang)
	return d

static func port_collisions(ports: Array) -> Array:
	var seen := {}
	var bad := []
	for p in ports:
		var k := "%d:%d" % [p.edge, int(p.offset) / 2]
		if seen.has(k):
			bad.append(seen[k]); bad.append(port_id(p))
		else:
			seen[k] = port_id(p)
	return bad

## Portens ruta på bänken (utanför ramen).
static func bench_port_cell(p: Dictionary, frame: Vector2i) -> Vector2i:
	match int(p.edge):
		0: return Vector2i(p.offset, -1)
		1: return Vector2i(frame.x, p.offset)
		2: return Vector2i(p.offset, frame.y)
	return Vector2i(-1, p.offset)

static func edge_length(edge: int, frame: Vector2i) -> int:
	return frame.x if edge % 2 == 0 else frame.y

## Så mycket ved ett kraftverk rymmer.
static func wood_cap(e: Dictionary) -> int:
	return int(B.POWER[e.ptype].get("wood_cap", B.WOOD_CAP))

static func machine_output_cell(m: Dictionary) -> Vector2i:
	# Gamla byggen har utloppet på första rutan längs kanten. En vriden
	# markering kan behöva sista rutan för att behålla sitt anslutna band.
	var far: bool = m.get("far_outlet", false)
	match int(m.rot):
		0: return Vector2i(m.x + (m.w - 1 if far else 0), m.y - 1)
		1: return Vector2i(m.x + m.w, m.y + (m.h - 1 if far else 0))
		2: return Vector2i(m.x + (m.w - 1 if far else 0), m.y + m.h)
	return Vector2i(m.x - 1, m.y + (m.h - 1 if far else 0))

## Följ även fulla band enligt riktningarna i offer. En fungerande gren
## räcker. Försegling behöver bara första luckan på vägen till Förråd.
func output_gap(item: String, frame: Vector2i) -> Dictionary:
	return bench_route(item, frame, "", false).gap

## Rådgivaren kan även söka från en lucka till en maskin. Undersök
## befintliga vägar först, därefter vägar med exakt en lagd eller
## vriden bandruta. Ingen provbyggnad och ingen ändring av lasten.
func bench_route(item: String, frame: Vector2i, product := "", try_turn := true) -> Dictionary:
	var queue := []
	for e in entities:
		if e.kind == "machine" and e.recipe != null and B.RECIPES[e.recipe].output == item:
			queue.append([machine_output_cell(e), e.rot, {}])
		elif e.kind == "source" and e.item == item and product != "":
			queue.append([Vector2i(e.x + DX[e.rot], e.y + DY[e.rot]), e.rot, {}])
	var seen := {}
	var first := {}
	var bypass := false
	var alternatives := []
	var i := 0
	while i < queue.size() or not alternatives.is_empty():
		if i == queue.size():
			queue = alternatives
			alternatives = []
			i = 0
		var cell: Vector2i = queue[i][0]
		var d: int = queue[i][1]
		var fix: Dictionary = queue[i][2]
		i += 1
		var key := Vector3i(cell.x, cell.y, d)
		if seen.has(key) or fix.get("cell") == cell:
			continue
		seen[key] = true
		var e = at(cell.x, cell.y)
		var inside := Rect2i(Vector2i.ZERO, frame).has_point(cell)
		if try_turn and fix.is_empty() and inside and (e == null or e.kind == "belt"):
			for turn in [d, left(d), right(d)]:
				if e == null or e.rot != turn:
					var change := {"cell":cell, "rot":turn, "turn":e != null}
					alternatives.append([cell + Vector2i(DX[turn], DY[turn]), turn, change])
		if e == null or (e.kind == "belt" and d == opposite(e.rot)):
			if fix.is_empty() and first.is_empty() and inside:
				first = {"cell":cell, "rot":d}
			continue
		var dirs := []
		match e.kind:
			"sink":
				if e.get("port_id", "") != "":
					if product == "":
						return {"connected":fix.is_empty(), "gap":fix, "bypass":false}
					if fix.is_empty():
						bypass = true
			"machine":
				if e.recipe != null and B.RECIPES[e.recipe].output == product and B.RECIPES[e.recipe].inputs.has(item):
					return {"connected":fix.is_empty(), "gap":fix, "bypass":bypass}
			"belt": dirs = [e.rot]
			"bridge": dirs = [d]
			"splitter":
				if d == e.rot:
					dirs = [d, left(d), right(d)]
			"sorter":
				if d == e.rot:
					dirs = [left(d) if e.filter == item else d]
		for out in dirs:
			queue.append([cell + Vector2i(DX[out], DY[out]), out, fix])
	return {"connected":false, "gap":first, "bypass":bypass}

static func instance_ports(inst: Dictionary, ctx) -> Array:
	var v = ctx.get_version(inst.module_id, inst.version) if ctx != null else null
	if v == null:
		return []
	var out := []
	for p in box_ports(v.frame, v.ports, inst.rot):
		p.ax = inst.x + p.cx
		p.ay = inst.y + p.cy
		out.append(p)
	return out

## Följ en förbrukares tomma ingång bakåt. Gissa aldrig förbi en förgrening,
## ett mötande band eller en slinga. En lucka kräver två ändar i linje.
func input_gap(inst: Dictionary, item: String, ctx) -> Dictionary:
	var version = ctx.get_version(inst.module_id, inst.version)
	if version == null:
		return {}
	var ports := instance_ports(inst, ctx)
	for inp in version.card.inputs:
		if inp.item != item or inst.flow.inbuf.get(inp.port, 0.0) >= inp.rate / B.TICKS_PER_MIN - FLOW_EPS:
			continue
		for p in ports:
			if p.dir != "in" or p.id != inp.port:
				continue
			var result := _trace_gap(Vector2i(p.ax, p.ay), opposite(p.outward), item, ctx)
			if not result.is_empty():
				return result
	return {}

func _trace_gap(port: Vector2i, direction: int, item: String, ctx) -> Dictionary:
	var path: Array[Vector2i] = [port]
	var pos := port - Vector2i(DX[direction], DY[direction])
	for step in 48:
		var part = at(pos.x, pos.y)
		if part == null:
			var before := pos - Vector2i(DX[direction], DY[direction])
			var src = at(before.x, before.y)
			var feeds: bool = src != null and src.kind == "belt" and src.rot == direction and src.item == item
			if src != null and src.kind == "bridge":
				var lane = src.lanes[direction % 2]
				feeds = lane != null and lane.dir == direction and lane.item == item
			if feeds:
				return {"cell": pos, "rot": direction, "path": path}
			break
		if pos in path or part.kind not in ["belt", "bridge"]:
			break
		if part.kind == "bridge" and part.lanes[direction % 2] != null:
			break
		if part.kind == "belt" and (part.rot != direction or part.item != null):
			break
		path.append(pos)
		var incoming := -1
		for d in 4:
			if d == opposite(direction) or (part.kind == "bridge" and d != direction):
				continue
			var n = at(pos.x - DX[d], pos.y - DY[d])
			if _feeds(n, pos, d, ctx):
				if incoming >= 0:
					return {}
				incoming = d
		if incoming >= 0:
			direction = incoming
		pos -= Vector2i(DX[direction], DY[direction])
	return {}

## Samma marginal på båda sidor av containern. Annars kan t.ex. den
## sista wafern stanna i utbufferten som 0,99999999999989 när kislet tar slut.
const FLOW_EPS := 1e-9

static func in_cap(rate: float) -> float: return max(3.0, rate * B.FLOW_BUFFER_SECONDS / 60.0)
## Bandet lämnar alltid över en hel vara, även när kortet drar bråkdelar.
static func input_fits(amount: float, rate: float) -> bool:
	return amount + 1.0 <= in_cap(rate) + FLOW_EPS

static func out_cap(rate: float) -> float: return max(2.0, rate * B.FLOW_BUFFER_SECONDS / 60.0)
static func out_cap_of(count: int) -> int: return max(count * 2, 5)

static func machine_accepts(m: Dictionary, item: String, by_hand := false) -> bool:
	if m.recipe == null:
		return false
	var need = B.RECIPES[m.recipe].inputs.get(item, 0)
	if need == 0:
		return false
	var have: int = m.inbuf.get(item, 0)
	return have < (max(need * 2, 10) if by_hand else need * 2)

## Bandens och borrarnas takt. Forskningen ändrar dem; Game sätter dem före varje tick och mätning.
static var belt_step := B.BELT_STEP
static var drill_ticks := B.TICKS_PER_MIN / B.DRILL_RATE

static var _prototype_period: int = B.TICKS_PER_MIN / B.research_def("borr1").fx.drill_rate

static func drill_period(e: Dictionary) -> int:
	return _prototype_period if e.has("prototype") else drill_ticks


## Recept som är låsta just nu (ritningar som inte är upplåsta). Sätts av Game före varje tick och mätning.
static var locked := {}

## Ritbordets prov kan gå i bakgrunden. Det läser enbart frysta regler,
## även när ny forskning blir klar i den riktiga fabriken.
var test_belt_step := 0
var test_locks := {}

static func machine_empty(m: Dictionary) -> bool:
	if m.prog >= 0 or m.out > 0:
		return false
	for k in m.inbuf:
		if m.inbuf[k] > 0:
			return false
	return true

## Formarna är verb: en tom press, ugn eller dragverk ställer om sig efter råvaran som kommer in.
static func _switch_verb(m: Dictionary, item: String, locks: Dictionary = locked) -> bool:
	var by: Dictionary = B.MACHINES[m.mtype].get("by_input", {})
	var rid = by.get(item, null)
	if rid == null or rid == m.recipe or locks.has(rid) or not machine_empty(m):
		return false
	m.recipe = rid
	m.inbuf = {}
	return true

# ---------- överlämning ----------

# ---------- lagrets innehåll ----------

static func inv_total(e: Dictionary) -> int:
	var n := 0
	var inv: Dictionary = e.get("inv", {})
	for it in inv:
		n += int(inv[it])
	return n

static func hub_title(e: Dictionary) -> String:
	return "%d · %s" % [e.hub, e.title] if e.has("title") else B.t("Warehouse %d") % e.hub

static func storage_slots(e: Dictionary) -> int:
	return B.HUB_SLOTS if e.has("hub") else B.LAGER_SLOTS

static func storage_center(e: Dictionary) -> Vector2:
	return Vector2(e.x + e.get("w", 1) * 0.5, e.y + e.get("h", 1) * 0.5)

## A till vänster och B till höger sett i bandets färdriktning.
static func hub_exit(e: Dictionary, lane: int) -> Vector2i:
	match int(e.rot):
		0: return Vector2i(e.x + lane, e.y - 1)
		1: return Vector2i(e.x + 2, e.y + lane)
		2: return Vector2i(e.x + 1 - lane, e.y + 2)
	return Vector2i(e.x - 1, e.y + 1 - lane)

## Antal platser som används: varje vara ligger i buntar om B.STACK, en bunt per plats.
static func inv_slots(e: Dictionary) -> int:
	var n := 0
	var inv: Dictionary = e.get("inv", {})
	for it in inv:
		n += ceili(float(int(inv[it])) / B.STACK)
	return n

## Hur många till av `item` som får plats: resten av den påbörjade bunten plus de tomma platserna.
static func inv_room(e: Dictionary, item: String, slots := -1) -> int:
	if slots < 0:
		slots = storage_slots(e)
	var have: int = int(e.get("inv", {}).get(item, 0))
	var part: int = (B.STACK - have % B.STACK) % B.STACK
	return part + (slots - inv_slots(e)) * B.STACK

## Buntarna i den ordning de ligger: [[vara, antal], ...].
static func inv_stacks(e: Dictionary) -> Array:
	var out := []
	var inv: Dictionary = e.get("inv", {})
	for it in inv:
		var n: int = int(inv[it])
		while n > 0:
			out.append([it, mini(n, B.STACK)])
			n -= B.STACK
	return out

## Ledigt för automatik. En transport kan dessutom behöva lämna kvar en större reserv.
static func stock_free(e: Dictionary, item: String) -> int:
	var n: int = e.get("inv", {}).get(item, 0)
	return maxi(0, n - int(e.minimum.get(item, 0))) if e.has("minimum") else n

static func note_draw(e: Dictionary, item: String, source: String) -> void:
	if not e.has("last_draw"):
		e["last_draw"] = {}
	e.last_draw[item] = source

static func inv_add(e: Dictionary, item: String, n: int) -> void:
	if not e.has("inv"):
		e["inv"] = {}
	e.inv[item] = int(e.inv.get(item, 0)) + n
	if int(e.inv[item]) <= 0:
		e.inv.erase(item)

## Lämna `item` till rutan (x,y). `dir` är riktningen varan rör sig i.
func offer(ctx, x: int, y: int, item: String, dir: int) -> bool:
	var e = at(x, y)
	if e == null:
		return false
	return _offer_to(e, ctx, x, y, item, dir)

## Ett band har redan sin granne i _t_fwd.
func _offer_to(e: Dictionary, ctx, x: int, y: int, item: String, dir: int) -> bool:
	match e.kind:
		"belt":
			if e.item != null or dir == opposite(e.rot):
				return false
			e.item = item; e.prog = 0
			if _t_rev == rev and _t_bs > 0:
				var wi: int = _t_at.get(e.id, -1)
				if wi >= 0:
					_belt_wait(wi, _t_in and wi < _t_cur)
			return true
		"bridge":
			var k := dir % 2
			if e.lanes[k] != null:
				return false
			e.lanes[k] = {"item": item, "dir": dir, "prog": 0}
			return true
		"splitter", "sorter":
			if e.item != null or dir != e.rot:
				return false
			e.item = item
			junction_entered.emit(e)
			return true
		"machine":
			if _switch_verb(e, item, test_locks if test_belt_step else locked):
				_setting_changed(e)
			if not machine_accepts(e, item):
				return false
			e.inbuf[item] = e.inbuf.get(item, 0) + 1
			return true
		"sink":
			if e.role == "depot":
				# Bara den fysiska inmatningen. En väntande vara ligger kvar
				# på bandet och försöker igen efter nästa uttag ur lagret.
				if e.has("fill_to") and e.fill_to.has(item) and e.get("inv", {}).get(item, 0) >= e.fill_to[item]:
					return false
				if inv_room(e, item) < 1:
					return false
				inv_add(e, item, 1)
			elif ctx != null and e.role == "store":
				if e.get("port_id", "") != "":
					if ctx.has_method("bag_blocks") and ctx.bag_blocks(item):
						return false
				elif ctx.has_method("dock_blocks") and ctx.dock_blocks(e, item):
					return false # lämna varan på bandet, före både räkning och leverans
			e.counts[item] = e.counts.get(item, 0) + 1
			if ctx != null and e.role != "test":
				ctx.on_deliver(e, item)
			return true
		"workbench":
			return ctx != null and ctx.workbench_accept(e, x, y, item, dir)
		"vatska":
			# vätskemaskiner tar sin fasta råvara från band
			var need: int = int(B.FLUID_PARTS[e.vt].get("solid", {}).get(item, 0))
			if need == 0 or int(e.buf.get(item, 0)) >= need * 2:
				return false
			e.buf[item] = int(e.buf.get(item, 0)) + 1
			return true
		"power":
			if e.ptype == "batteribank" and item == "laddat" and e.fuel < B.BATTERY_CAP:
				e.fuel += 1
				return true
			if not (e.ptype in B.BURNERS):
				return false
			if item == "kol" and e.ptype == "kolkraft" and e.fuel < B.COAL_CAP:
				e.fuel += 1
				return true
			if item == "ved" and int(e.get("wood", 0)) < wood_cap(e):
				e["wood"] = int(e.get("wood", 0)) + 1
				return true
			return false
		"instance":
			if ctx == null:
				return false
			var v = ctx.get_version(e.module_id, e.version)
			if v == null:
				return false
			var p = _ports_of(e, ctx, v).inputs.get(Vector3i(x, y, dir))
			if p == null or p.item != item:
				return false
			var buf: float = e.flow.inbuf.get(p.id, 0.0)
			if buf + 1.0 > p.limit:
				return false
			e.flow.inbuf[p.id] = buf + 1.0
			if meters.has(e.id):
				var counts: Dictionary = meters[e.id].received
				counts[p.id] = counts.get(p.id, 0) + 1
			return true
	return false

# ---------- tick ----------

## Nytillkomna delar hamnar sist i tickordningen. Alla tidigare index
## är giltiga. Uppdatera bara anslutningarna längs den nya delens kant.
func _append_tick_part(e: Dictionary) -> void:
	var j := _t_ents.size()
	_t_ents.append(e)
	_t_at[e.id] = j
	_t_fwd.append(null)
	_t_fwdi.append(-1)
	_t_wait.append(null)
	_t_sleep.append(0)
	_t_due.append(-1)
	_t_blk.append(0)
	_t_back.append(null)
	if _has_front(e):
		_link_front(j, e, index())
	if e.kind == "belt":
		if e.item != null:
			var due: int = _t_now + _t_bs - int(e.prog) - 1
			if due > _t_now:
				_t_due[j] = due
				_t_sleep[j] = 2
	for dir in 4:
		var step := Vector2i(DX[dir], DY[dir])
		var across := Vector2i(absi(step.y), absi(step.x))
		var p := Vector2i(e.x, e.y) + (step if dir == 0 or dir == 3 else step * Vector2i(e.w, e.h))
		for k in across.x * e.w + across.y * e.h:
			var cell: Vector2i = p + across * k
			var other = at(cell.x, cell.y)
			if other == null:
				continue
			var i: int = _t_at[other.id]
			if _has_front(other) and other.rot == opposite(dir):
				_link_front(i, other, _idx)
			# Även en tom ruta kan ha satt en borr, bro eller delare i vänteläge.
			if _t_sleep[i] == 3:
				_t_sleep[i] = 0
			_t_blk[i] = 0
	_t_rev = rev

static func _has_front(e: Dictionary) -> bool:
	return e.kind == "belt" or (e.kind == "sink" and e.role == "depot" and not e.has("hub") and e.has("rot"))

func _link_front(i: int, e: Dictionary, idx: Dictionary) -> void:
	var front = idx.get(Vector2i(e.x + DX[e.rot], e.y + DY[e.rot]))
	_t_fwd[i] = front
	_t_fwdi[i] = -1
	if front != null and front.kind == "belt":
		var j: int = _t_at[front.id]
		_t_fwdi[i] = j
		# Lager väntar via _wait_for och deltar inte i bandens turordning.
		if e.kind != "belt":
			return
		if _t_back[j] == null:
			_t_back[j] = PackedInt32Array()
		_t_back[j].append(i)

## I en sammanfogning får nästa färdiga band i turordningen lämna en vara.
## Ett band som ännu inte hunnit ticka kan vara framme redan detta steg.
## Minnet sitter på mottagaren så att turen följer med vid sparning.
func _merge_turn(target: Dictionary, incoming: PackedInt32Array, i: int, dir: int) -> bool:
	var last: int = target.get("merge_from", target.rot)
	var rank := (dir - last + 3) % 4
	for k in incoming:
		if k == i or _t_due[k] > _t_now:
			continue
		var other: Dictionary = _t_ents[k]
		if other.item == null or other.rot == opposite(target.rot):
			continue
		if _t_due[k] < 0 and other.prog + int(k > i) < _t_bs:
			continue
		if (int(other.rot) - last + 3) % 4 < rank:
			return false
	target.merge_from = dir
	return true

func _tick_cache(step: int) -> void:
	sync_prog() # de gamla väntetiderna skrivs tillbaka innan de räknas om
	_prepared = []
	var idx := index()
	_t_ents = entities.duplicate()
	_t_fwd = []
	_t_fwd.resize(_t_ents.size())
	_t_ports = {}
	_t_steps.clear()
	_t_sleep = PackedByteArray()
	_t_sleep.resize(_t_ents.size())
	_t_back = []
	_t_back.resize(_t_ents.size())
	var at_i := {}
	for i in _t_ents.size():
		at_i[_t_ents[i].id] = i
	_t_at = at_i
	_t_fwdi = PackedInt32Array()
	_t_fwdi.resize(_t_ents.size())
	_t_fwdi.fill(-1)
	_t_wait = []
	_t_wait.resize(_t_ents.size())
	_t_blk = PackedByteArray()
	_t_blk.resize(_t_ents.size())
	# varor som redan är på väg: räkna ut när var och en är framme
	_t_bs = step
	_t_due = PackedInt32Array()
	_t_due.resize(_t_ents.size())
	_t_due.fill(-1)
	for i in _t_ents.size():
		var e: Dictionary = _t_ents[i]
		if _has_front(e):
			_link_front(i, e, idx)
		if e.kind != "belt" or e.item == null:
			continue
		var due: int = _t_now + _t_bs - int(e.prog) - 1
		if due > _t_now:
			_t_due[i] = due
			_t_sleep[i] = 2
	_t_rev = rev

## En ruta i ett hörn kan ha två olika inportar. Slå upp rätt inport med
## både rutan och bandets riktning. Utportarna nås via sina id på kortet.
func _ports_of(inst: Dictionary, ctx, v) -> Dictionary:
	var c = _t_ports.get(inst.id, null)
	if c != null and is_same(c[0], v) and c[1] == inst.x and c[2] == inst.y and c[3] == inst.rot:
		return c[4]
	var ports := {"inputs": {}, "outputs": {}}
	var limits := {}
	for i in v.card.inputs:
		limits[i.port] = in_cap(i.rate) + FLOW_EPS
	for p in instance_ports(inst, ctx):
		if p.dir == "in" and limits.has(p.id):
			p.limit = limits[p.id]
			ports.inputs[Vector3i(p.ax, p.ay, opposite(p.outward))] = p
		elif p.dir == "out":
			ports.outputs[p.id] = p
	_t_ports[inst.id] = [v, inst.x, inst.y, inst.rot, ports]
	return ports

## Fördela hela tick över minuten. Vid 45/min blir intervallen 26, 27,
## 27 tick. Spara resten i porten så att även omladdning håller takten.
static func _meter(out: Dictionary) -> void:
	var rate := int(out.per_min)
	var total := B.TICKS_PER_MIN + int(out.get("rate_rest", 0))
	out["cooldown"] = total / rate - 1
	if B.TICKS_PER_MIN % rate != 0:
		out["rate_rest"] = total % rate

## Läs saldot på nytt för varje utgång. Ett skyddat varuslag får inte blockera andra.
static func _output_item(e: Dictionary, filter := "") -> String:
	if filter != "":
		return filter if stock_free(e, filter) > 0 else ""
	for it in e.inv:
		if stock_free(e, it) > 0:
			return it
	return ""

static func _ship(e: Dictionary, item: String) -> void:
	var left: int = e.inv[item] - 1
	# Bara ett blandat lager behöver flytta varan sist i kön.
	if left == 0 or e.inv.size() > 1:
		e.inv.erase(item)
	if left > 0:
		e.inv[item] = left
	note_draw(e, item, "Belt")

func _hub_outputs(ctx, e: Dictionary) -> void:
	# Vila bara om båda utgångarna saknar ett ledigt, anslutet band.
	# Saldo och filter kan ändras utifrån och mätarna måste räknas ned.
	var can_wait := true
	for i in 2:
		var lane: Dictionary = e.lanes[i]
		if lane.cooldown > 0:
			lane.cooldown -= 1
			can_wait = false
			continue
		if e.inv.is_empty() or lane.item == "off":
			can_wait = false
			continue
		var pos := hub_exit(e, i)
		var belt = at(pos.x, pos.y)
		if belt == null or belt.kind != "belt" or belt.rot != e.rot:
			continue
		if belt.item != null:
			if not _wait_on(_t_cur, pos.x, pos.y):
				can_wait = false
			continue
		can_wait = false
		var item := _output_item(e, lane.item)
		if item != "" and offer(ctx, pos.x, pos.y, item, e.rot):
			_ship(e, item)
			if lane.per_min > 0:
				_meter(lane)
	if can_wait:
		_t_sleep[_t_cur] = 3

func tick(ctx) -> void:
	var bs: int = test_belt_step if test_belt_step else belt_step
	if _t_rev != rev or _t_bs != bs:
		_tick_cache(bs)
	var ents := _t_ents
	var fwd := _t_fwd
	var back := _t_back
	var fwdi := _t_fwdi
	var now := _t_now
	# Läs ankomststeget direkt i ordinarie tur. Då slipper även tusentals
	# samtidiga leveranser en separat genomgång och en extra skrivning av prog.
	_t_in = true
	for i in ents.size():
		var sleep: int = _t_sleep[i]
		if sleep != 0:
			if sleep != 2 or _t_due[i] != now:
				continue
			_t_due[i] = -1
			_t_sleep[i] = 0
		_t_cur = i
		var e: Dictionary = ents[i]
		match e.kind:
			"belt":
				if i < _prepared.size():
					_changed_belts[i] = 1
				var bi = e.item
				if bi == null:
					_t_sleep[i] = 1 # tomt band: vilar tills det får en vara
					continue
				if sleep == 2:
					e.prog = bs
				elif e.prog < bs:
					e.prog += 1
					if e.prog < bs:
						continue
				var tj: int = fwdi[i]
				if tj >= 0:
					# Direkt väg mellan två band. Samma turordning och ankomststeg
					# som i offer(), även när nästa band ännu inte fått sin tur.
					var t: Dictionary = fwd[i]
					if t.item != null or int(e.rot) == (int(t.rot) + 2) % 4:
						_t_sleep[i] = 1
						continue
					var incoming: PackedInt32Array = back[tj]
					if incoming.size() > 1 and not _merge_turn(t, incoming, i, e.rot):
						continue
					t.item = bi
					t.prog = 0
					_belt_wait(tj, tj < i)
					e.item = null
					e.prog = 0
					_t_sleep[i] = 1
					if back[i] != null:
						var feeders: PackedInt32Array = back[i]
						for k in feeders:
							if _t_sleep[k] == 1:
								_t_sleep[k] = 0
					if _t_wait[i] != null:
						_wake(i)
				elif fwd[i] == null:
					_t_sleep[i] = 3 # ny granne väcker bandet i _append_tick_part
					continue
				elif _offer_to(fwd[i], ctx, e.x + DX[e.rot], e.y + DY[e.rot], bi, e.rot):
					e.item = null; e.prog = 0
					_belt_emptied(i)
				elif WAITABLE.has(fwd[i].kind) and _wait_for(i, _t_at[fwd[i].id]):
					_t_sleep[i] = 3 # mottagaren är full: vilar tills den har lämnat något
			"bridge":
				for k in 2:
					var l = e.lanes[k]
					if l == null:
						continue
					if l.prog < bs:
						l.prog += 1
					if l.prog >= bs and _t_blk[i] & (1 << k) == 0:
						if offer(ctx, e.x + DX[l.dir], e.y + DY[l.dir], l.item, l.dir):
							e.lanes[k] = null
							if e.has("prototype"):
								ctx.Trial.record(ctx, e, k)
							_wake(i)
						elif _wait_on(i, e.x + DX[l.dir], e.y + DY[l.dir]):
							_t_blk[i] |= 1 << k
			"splitter":
				if e.item == null:
					continue
				var dirs := [int(e.rot), left(e.rot), right(e.rot)]
				for k in 3:
					var d: int = dirs[(e.ptr + k) % 3]
					if offer(ctx, e.x + DX[d], e.y + DY[d], e.item, d):
						junction_exited.emit(e, d)
						e.item = null
						e.ptr = (e.ptr + k + 1) % 3
						_wake(i)
						break
				if e.item != null:
					# alla tre hållen är fulla: vilar tills något av dem får plats (om alla går att vänta på)
					var can_wait := true
					for d in dirs:
						if not _wait_on(i, e.x + DX[d], e.y + DY[d]):
							can_wait = false
					if can_wait:
						_t_sleep[i] = 3
			"sorter":
				if e.item == null:
					continue
				var d: int = left(e.rot) if e.item == e.filter else e.rot
				if offer(ctx, e.x + DX[d], e.y + DY[d], e.item, d):
					junction_exited.emit(e, d)
					e.item = null
					_wake(i)
				elif _wait_on(i, e.x + DX[d], e.y + DY[d]):
					_t_sleep[i] = 3
			"machine":
				_tick_machine(ctx, e)
			"source":
				var infinite: bool = e.role == "test"
				if e.rate > 0:
					e.acc += e.rate / B.TICKS_PER_MIN
					while e.acc >= 1.0:
						e.acc -= 1.0
						if e.stock < e.cap:
							e.stock += 1
				if (infinite or e.stock >= 1) and offer(ctx, e.x + DX[e.rot], e.y + DY[e.rot], e.item, e.rot):
					if not infinite:
						e.stock -= 1
					e.emitted += 1
			"sink":
				# lagret lämnar ut på ett band som leder rakt bort från framsidan, en sort i taget i tur och ordning
				if e.role != "depot":
					continue
				if e.has("hub"):
					_hub_outputs(ctx, e)
					continue
				# Bara lyckade uttag startar en ny period. Väntan på nästa last ger
				# inget uppdämt försprång som kan tömma hela lagret på en gång.
				if e.get("cooldown", 0) > 0:
					e.cooldown -= 1
					continue
				if e.get("inv", {}).is_empty():
					continue
				var j: int = fwdi[i]
				if j < 0 or fwd[i].rot != e.rot:
					_t_sleep[i] = 3
					continue
				# Mätaren har gått ut. Vänta med att välja nästa vara tills
				# bandet lämnar sin last eller spelaren plockar upp den.
				var fb: Dictionary = fwd[i]
				if fb.item != null:
					_wait_for(i, j)
					_t_sleep[i] = 3
					continue
				var it := _output_item(e)
				if it != "":
					fb.item = it
					fb.prog = 0
					_belt_wait(j, j < i)
					_ship(e, it)
					if e.get("per_min", 0) > 0:
						_meter(e)
			"drill":
				if e.item == null:
					continue
				# En stilla borr utan ström behöver varken uppdatera en
				# redan nollställd mätare eller försöka mata ut ett tomt förråd.
				if e.out == 0 and e.util == 0.0 and e.get("pw", 1.0) <= 0.0:
					continue
				var working: bool = e.out < 2 and not e.get("empty", false) and power_steps(e) > 0
				if working:
					e.prog += 1
					if e.prog >= drill_period(e):
						e.prog = 0
						# malmen tas ur fältet under borren; tar den slut stannar borren
						if ctx == null or not ctx.has_method("drill_take") or ctx.drill_take(e):
							e.out += 1
						else:
							working = false
				if e.out > 0 and _t_blk[i] == 0:
					var c := machine_output_cell(e)
					if offer(ctx, c.x, c.y, e.item, e.rot):
						e.out -= 1
					elif _wait_on(i, c.x, c.y):
						_t_blk[i] = 1 # bandet framför är fullt: borren försöker igen när det har lämnat sin vara
				e.util += ((1.0 if working else 0.0) - e.util) * UTIL_A
			"instance":
				_tick_instance(ctx, e)
			_:
				# El, rör, odlingar och reläer sköts av egna system. Behåll
				# platsen i ordningen men hoppa över den i transportsteget.
				_t_sleep[i] = 4
	_t_in = false
	_t_cur = -1
	_t_now += 1

func _tick_machine(ctx, m: Dictionary) -> void:
	if m.recipe == null:
		m.status = "idle"
		m.util *= 1.0 - UTIL_A
		return
	var r: Dictionary = B.RECIPES[m.recipe]
	var T: int = r.seconds * B.TPS
	if m.prog >= 0:
		m.prog += 1
		if m.prog >= T:
			m.out += r.count
			if production != null:
				production.made(r.output, r.count)
			m.prog = -1
	if m.prog < 0:
		m.missing = null
		var ok := true
		for it in r.inputs:
			if m.inbuf.get(it, 0) < r.inputs[it]:
				ok = false
				m.missing = it
				break
		if ok and m.out + r.count <= out_cap_of(r.count):
			for it in r.inputs:
				m.inbuf[it] = m.inbuf.get(it, 0) - r.inputs[it]
				if production != null:
					production.used(it, r.inputs[it])
			m.prog = 0
	if m.out > 0:
		var c := machine_output_cell(m)
		if offer(ctx, c.x, c.y, r.output, m.rot):
			m.out -= 1
	var working: bool = m.prog >= 0
	m.status = "work" if working else ("block" if m.out + r.count > out_cap_of(r.count) else "starve")
	m.util += ((1.0 if working else 0.0) - m.util) * UTIL_A

## Förseglade produktionskort är konstanta. Beräkna flödet per steg
## och namnen på utbuffertarna en gång. Ingenting sparas på själva kortet.
class PortStep:
	var port: String
	var item: String
	var key: String
	var amount: float
	var limit: float

	func _init(p: Dictionary, output: bool) -> void:
		port = p.port
		item = p.item
		amount = p.rate / B.TICKS_PER_MIN
		if output:
			key = port + "|" + item
			limit = Grid.out_cap(p.rate) - FLOW_EPS
		else:
			limit = Grid.in_cap(p.rate) + FLOW_EPS

class FlowSteps:
	var card: Dictionary
	var inputs: Array[PortStep] = []
	var outputs: Array[PortStep] = []

	func _init(source: Dictionary) -> void:
		card = source
		for p in card.inputs:
			inputs.append(PortStep.new(p, false))
		for p in card.outputs:
			outputs.append(PortStep.new(p, true))

func _tick_instance(ctx, inst: Dictionary) -> void:
	if inst.flash > 0:
		inst.flash -= 1
	if ctx == null:
		return
	var f: Dictionary = inst.flow
	var power: float = inst.get("pw", 1.0)
	var dark := power <= 0.0
	# Uppdatera fortfarande nyttjandegrad och mata ut redan tillverkade
	# varor vid elavbrott. En tom, redan stoppad kopia kan vänta på ström.
	if dark and f.status == "noel" and f.outacc.is_empty() and f.has("why"):
		if f.util != 0.0:
			f.util += (0.0 - f.util) * UTIL_A
		return
	var v = ctx.get_version(inst.module_id, inst.version)
	if v == null:
		return
	var card: Dictionary = v.card
	var steps: FlowSteps = _t_steps.get(inst.id)
	if steps == null or not is_same(steps.card, card):
		steps = FlowSteps.new(card)
		_t_steps[inst.id] = steps
	var inbuf: Dictionary = f.inbuf
	var outacc: Dictionary = f.outacc
	var ok := true
	var ready := false
	if dark:
		ok = false; f.status = "noel"; f.reason = ""
	elif power < 1.0 and power_steps(inst) < 1:
		# elen räcker inte till full fart: containern hoppar över den här ticken men räknas som i arbete
		f.util += (1.0 - f.util) * UTIL_A
		ok = false
	if ok:
		for inp in steps.inputs:
			if inbuf.get(inp.port, 0.0) < inp.amount - FLOW_EPS:
				ok = false; f.status = "starve"; f.reason = inp.item
				break
		if ok:
			for o in steps.outputs:
				if outacc.get(o.key, 0.0) >= o.limit:
					ok = false; f.status = "block"; f.reason = o.item
					break
		if ok:
			# Kopian drar bråkdelar per steg. Väck kön först när en
			# inport just fått plats för en hel vara enligt input_fits().
			var room := false
			for inp in steps.inputs:
				var before: float = inbuf.get(inp.port, 0.0)
				var after := maxf(0.0, before - inp.amount)
				inbuf[inp.port] = after
				if before + 1.0 > inp.limit and after + 1.0 <= inp.limit:
					room = true
			if room and _t_in and _t_wait[_t_cur] != null:
				_wake(_t_cur)
			for o in steps.outputs:
				var k: String = o.key
				var amount: float = outacc.get(k, 0.0) + o.amount
				outacc[k] = amount
				if amount >= 1.0 - FLOW_EPS:
					ready = true
			f.status = "work"; f.reason = ""
			if production != null:
				production.worked(inst.id, card)
			if meters.has(inst.id):
				meters[inst.id].steps += 1
	if not ok and f.status != "work":
		var why = f.get("why")
		if why == null or why[0] != f.status or why[1] != f.reason:
			f["why"] = [f.status, f.reason] # det senaste stoppet visas i felöversikten
	f.util += ((1.0 if ok else 0.0) - f.util) * UTIL_A
	# Ett arbetssteg ser redan om det finns hela varor. En stoppad
	# container måste fortfarande försöka lämna sådant som står i kö.
	if (ok and not ready) or outacc.is_empty():
		return
	# Plocka fram portarnas positioner först när det finns en hel vara.
	var ports: Dictionary
	var used: Dictionary
	for o in steps.outputs:
		var k: String = o.key
		if outacc.get(k, 0.0) < 1.0 - FLOW_EPS or used.has(o.port):
			continue
		if ports.is_empty():
			ports = _ports_of(inst, ctx, v)
		var p = ports.outputs.get(o.port)
		if p == null:
			continue
		used[o.port] = true
		if offer(ctx, p.ax + DX[p.outward], p.ay + DY[p.outward], o.item, p.outward):
			outacc[k] = maxf(0.0, outacc[k] - 1.0)
			if o.item == "sondmodul" and production != null:
				ctx.record_probe_output(self, card)
			if o.item == "motor" and production != null and ctx.order_idx == 3 and not ctx.first_steps.has("motor"):
				ctx.record_first_output(self, inst, card, "motor")
			elif o.item == "kretskort" and production != null and ctx.order_idx <= 4 and not ctx.first_steps.kretskort:
				ctx.record_first_output(self, inst, card, "kretskort")
			if meters.has(inst.id):
				var counts: Dictionary = meters[inst.id].shipped
				counts[k] = counts.get(k, 0) + 1

# ---------- moduler: kostnad, kopia, mätning ----------

static func entity_cost(e: Dictionary, ctx = null) -> Dictionary:
	if e.get("trial_new", false):
		return {}
	match e.kind:
		"instance":
			# en container som står i en hall kostar det dess kort säger
			var v = ctx.get_version(e.module_id, e.version) if ctx != null else null
			return v.card.cost if v != null else {}
		"machine": return B.MACHINES[e.mtype].cost
		"belt", "splitter", "sorter", "drill", "bridge", "rela", "odling": return B.LOGISTICS_COST[e.kind]
		"vatska": return B.FLUID_PARTS[e.vt].cost
		"power":
			if e.get("starter", false):
				return {}
			if e.ptype == "vind" and e.get("legacy_power", false):
				return {"plat": 2, "motor": 4, "trad": 10}
			return B.POWER[e.ptype].cost
		"sink": return B.LOGISTICS_COST.central if e.has("hub") else (B.LOGISTICS_COST.lager if e.role == "depot" else {})
		"source": return B.LOGISTICS_COST.matare if e.role == "feeder" else {}
	return {}

static func add_cost(a: Dictionary, b: Dictionary, k := 1) -> Dictionary:
	var r := a.duplicate()
	for it in b:
		r[it] = r.get(it, 0) + b[it] * k
	return r

static func bom(ents: Array, ctx = null) -> Dictionary:
	var c := {}
	for e in ents:
		c = add_cost(c, entity_cost(e, ctx))
	return c

## Maskiner i en ritning, räknat genom alla nivåer.
static func machine_count(ents: Array, ctx = null, in_kw := false) -> int:
	var n := 0
	for e in ents:
		if e.kind == "machine":
			n += B.POWER_MACHINE_KW if in_kw else 1
		elif e.kind == "vatska" and B.FLUID_PARTS[e.vt].has("kw"):
			n += int(B.FLUID_PARTS[e.vt].kw) if in_kw else 1
		elif e.kind == "instance" and ctx != null:
			var v = ctx.get_version(e.module_id, e.version)
			if v != null:
				var count := int(v.card.get("machines", 0))
				n += int(v.card.get("kw", count * B.POWER_MACHINE_KW)) if in_kw else count
	return n

static func cost_diff(next: Dictionary, prev: Dictionary) -> Dictionary:
	var r := add_cost(next, prev, -1)
	for k in r.keys():
		if r[k] == 0:
			r.erase(k)
	return r

## Kopiera bänkens innehåll och nollställ allt tillstånd.
static func clean_copy(ents: Array) -> Array:
	var out := []
	for e in ents:
		if not (e.kind in ["machine", "belt", "splitter", "sorter", "bridge", "instance", "vatska", "odling"]):
			continue
		var c: Dictionary = e.duplicate(true)
		match c.kind:
			"odling":
				c = make_bed(e.x, e.y, e.rot)
			"vatska":
				# Bara medvetna inställningar följer ritningen, aldrig provvätska,
				# automatisk färgning av rör, växande skott eller färdiga varor.
				c = make_fluid(e.vt, e.x, e.y, e.rot)
				for key in ["rc", "mode", "mark"]:
					if e.has(key):
						c[key] = e[key]
				c.fk = e.get("mark", "")
			"instance":
				c.flow = empty_flow(); c.pending = null; c.stale = false; c.flash = 0
				c.erase("pw"); c.erase("pacc")
			"belt":
				c.item = null
				c.prog = 0
				c.erase("merge_from")
			"splitter": c.item = null; c.ptr = 0
			"sorter": c.item = null
			"bridge": c.lanes = [null, null]
			"machine":
				c.inbuf = {}; c.out = 0; c.prog = -1; c.util = 0.0; c.status = "idle"; c.missing = null
		if e.has("id"):
			c.id = e.id
		out.append(c)
	return out

## Provkörningen har fri tillförsel. Insynen laddar bara verkligt mottagna varor.
static func build_test_grid(frame: Vector2i, ents: Array, ports: Array, live := false) -> Grid:
	var g := Grid.new()
	for e in clean_copy(ents):
		e.erase("id")
		g.add(e)
	for p in ports:
		var c := bench_port_cell(p, frame)
		if p.dir == "in" and p.item != null:
			g.add(make_source(c.x, c.y, opposite(p.edge), p.item, "hatch" if live else "test", 0, 0, 0, port_id(p)))
		if p.dir == "out":
			g.add(make_sink(c.x, c.y, p.edge, "test", port_id(p)))
	return g

## Provkör modulen i 10 simulerade minuter och räkna fram dess recept.
## `ctx` behövs när ritningen innehåller containrar (en hall): de räknas som sina kort.
static func measure(frame: Vector2i, ents: Array, ports: Array, ctx = null) -> Dictionary:
	var test := begin_measure(frame, ents, ports)
	advance_measure(test, ctx, B.MEASURE_TICKS)
	return measured_card(test, ctx)

## Samma prov för direkt simulering och för ritbordets korta arbetspass mellan bilderna.
## Samma växt- och rörregler som ute, med egen klocka, el, nät och statistik.
## Skapas bara för ritningar med sådana delar, aldrig per utställd kopia.
static func process_lab(g: Grid):
	if not g.entities.any(func(e): return e.kind in ["vatska", "odling"]):
		return null
	var lab = load("res://scripts/sim/game.gd").new()
	lab.world = g
	return lab

static func begin_measure(frame: Vector2i, ents: Array, ports: Array) -> Dictionary:
	var g := build_test_grid(frame, ents, ports)
	return {"grid": g, "lab": process_lab(g), "step": 0, "frame": frame, "entities": ents, "ports": ports,
		"sources": g.entities.filter(func(e): return e.kind == "source"),
		"sinks": g.entities.filter(func(e): return e.kind == "sink"), "snap_in": {}, "snap_out": {}}

static func advance_measure(test: Dictionary, ctx, steps: int) -> void:
	var g: Grid = test.grid
	var end := mini(test.step + steps, B.MEASURE_TICKS)
	for t in range(test.step, end):
		if t == B.MEASURE_WARMUP:
			for s in test.sources:
				test.snap_in[s.port_id] = s.emitted
			for s in test.sinks:
				for it in s.counts:
					test.snap_out[s.port_id + "|" + it] = s.counts[it]
		g.tick(ctx)
		if test.lab != null and (t + 1) % B.TPS == 0:
			test.lab.process_second(t + 1)
	test.step = end

## En tom eller redan laddad cell på lager ersätter en nytillverkad.
static func module_inputs(count: int, batteries := 0) -> Dictionary:
	var cost := add_cost({}, B.RECIPES.kraftmodul.inputs, count)
	var make := maxi(0, int(cost.laddat) - batteries)
	cost.erase("laddat")
	return add_cost(cost, B.RECIPES.batteri.inputs, make)

## Två laddare gör sex batterier per minut medan monteringen tar fem.
## Kön växer genom hela mätningen. Den är en engångsfyllning och ska
## inte debiteras varje minut i en förseglad kopia. Använd utportens
## uppmätta takt och receptens mängder för entydiga laddningslinjer.
static func _balance_charge_inputs(ents: Array, inputs: Array, outputs: Array) -> void:
	if outputs.size() != 1 or outputs[0].item != "kraftmodul":
		return
	var charger := false
	var cells := false
	var modules := false
	for e in ents:
		match e.kind:
			"vatska":
				if e.vt != "laddare":
					return
				charger = true
			"machine":
				match e.recipe:
					"batteri": cells = true
					"kraftmodul": modules = true
					_: return
			"instance", "odling": return
	if not charger or not modules:
		return
	var cost := module_inputs(1)
	if not cells:
		cost = B.RECIPES.kraftmodul.inputs.duplicate()
		cost.erase("laddat")
		cost.merge(B.FLUID_PARTS.laddare.solid)
	# Blandade flöden och flera inportar med samma vara behåller mätningen.
	var rates := {}
	for p in inputs:
		if not cost.has(p.item) or rates.has(p.item):
			return
		rates[p.item] = snappedf(cost[p.item] * outputs[0].rate, 0.01)
	if rates.size() != cost.size():
		return
	for p in inputs:
		p.rate = rates[p.item]

static func measured_card(test: Dictionary, ctx) -> Dictionary:
	var frame: Vector2i = test.frame
	var ents: Array = test.entities
	var ports: Array = test.ports
	var sources: Array = test.sources
	var sinks: Array = test.sinks
	var snap_in: Dictionary = test.snap_in
	var snap_out: Dictionary = test.snap_out
	var minutes := float(B.MEASURE_TICKS - B.MEASURE_WARMUP) / B.TICKS_PER_MIN
	var inputs := []
	var outputs := []
	for s in sources:
		var rate := snappedf((s.emitted - snap_in.get(s.port_id, 0)) / minutes, 0.01)
		if rate > 0:
			inputs.append({"port": s.port_id, "item": s.item, "rate": rate})
	for s in sinks:
		for it in s.counts:
			var rate := snappedf((s.counts[it] - snap_out.get(s.port_id + "|" + it, 0)) / minutes, 0.01)
			if rate > 0:
				outputs.append({"port": s.port_id, "item": it, "rate": rate})
	_balance_charge_inputs(ents, inputs, outputs)
	var used := {}
	for i in inputs:
		used[i.port] = true
	for o in outputs:
		used[o.port] = true
	var clean := clean_copy(ents)
	var unused := []
	for p in ports:
		if not used.has(port_id(p)):
			unused.append(port_id(p))
	return {
		"card": {"inputs": inputs, "outputs": outputs, "cost": bom(clean, ctx), "box": box_size(frame),
			"machines": machine_count(clean, ctx), "kw": machine_count(clean, ctx, true)},
		"unused": unused,
	}

# ---------- bandens form (för grafiken) ----------

static func junction_output(n: Dictionary, d: int) -> bool:
	return d == n.rot or d == left(n.rot) or (n.kind == "splitter" and d == right(n.rot))

## Matar entiteten `n` in i rutan c i riktning d?
func _feeds(n, c: Vector2i, d: int, ctx) -> bool:
	if n == null:
		return false
	match n.kind:
		"belt":
			return int(n.rot) == d and Vector2i(n.x + DX[n.rot], n.y + DY[n.rot]) == c
		"splitter", "sorter":
			return junction_output(n, d) and Vector2i(n.x + DX[d], n.y + DY[d]) == c
		"bridge":
			return true
		"vatska":
			return not fluid_recipe(n).get("items", {}).is_empty()
		"power":
			return n.ptype == "batteribank"
		"machine", "drill":
			return machine_output_cell(n) == c and int(n.rot) == d
		"source":
			return Vector2i(n.x + DX[n.rot], n.y + DY[n.rot]) == c
		"instance":
			for p in instance_ports(n, ctx):
				if p.dir == "out" and Vector2i(p.ax + DX[p.outward], p.ay + DY[p.outward]) == c:
					return true
			return false
	return false

## 0 = rakt, 1 = böj till höger (varan kom från vänster sida sett bakifrån... se README), -1 = böj till vänster.
## Böjen väljs när inget matar bandet bakifrån men exakt en sida gör det.
func belt_shape(e: Dictionary, ctx) -> int:
	var c := Vector2i(e.x, e.y)
	var r: int = e.rot
	var back := c - Vector2i(DX[r], DY[r])
	var bn = at(back.x, back.y)
	# Lagret matar bara ett rakt utgående band. En sidomatning får
	# inte böja bort bandets början från den fysiska lagerporten.
	if bn != null and bn.kind == "sink" and bn.role == "depot" and bn.rot == r:
		return 0
	if bn != null and _feeds(bn, c, r, ctx):
		return 0
	var from_left := c + Vector2i(DX[left(r)], DY[left(r)])
	var from_right := c + Vector2i(DX[right(r)], DY[right(r)])
	var l = at(from_left.x, from_left.y)
	var rr = at(from_right.x, from_right.y)
	var fl: bool = l != null and l.kind in ["belt", "bridge", "splitter", "sorter"] and _feeds(l, c, right(r), ctx)
	var fr: bool = rr != null and rr.kind in ["belt", "bridge", "splitter", "sorter"] and _feeds(rr, c, left(r), ctx)
	if fl and not fr:
		return -1 # kommer från vänster, svänger vänster sett i färdriktningen in i bandet
	if fr and not fl:
		return 1
	return 0
