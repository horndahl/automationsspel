extends RefCounted
## Demolägen och testfixturer: startpaket, bänkfas, golvfas med två motorcontainrar.

const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Game = preload("res://scripts/sim/game.gd")
const BAND_BRIDGE := Vector2i(25, 35)

## En motorlinje på bänken: en press, ett dragverk och en montering (samma som webbversionens fixtur).
static func motor_line(extra := false) -> Dictionary:
	var g := Grid.new()
	g.add(Grid.make_belt(0, 1, 1))
	g.add(Grid.make_machine("press", 1, 1, 1))
	g.add(Grid.make_belt(2, 1, 1))
	g.add(Grid.make_belt(3, 1, 1))
	g.add(Grid.make_machine("montering", 4, 1, 1, "motor"))
	g.add(Grid.make_belt(0, 3, 1))
	g.add(Grid.make_machine("dragverk", 1, 3, 1))
	g.add(Grid.make_belt(2, 3, 1))
	g.add(Grid.make_belt(3, 3, 0))
	g.add(Grid.make_belt(3, 2, 1))
	if extra:
		g.add(Grid.make_belt(0, 5, 1))
		g.add(Grid.make_machine("dragverk", 1, 5, 1))
		g.add(Grid.make_belt(2, 5, 1))
		g.add(Grid.make_belt(3, 5, 0))
		g.add(Grid.make_belt(3, 4, 0))
	for x in range(6, 9):
		g.add(Grid.make_belt(x, 1, 1))
	g.add(Grid.make_belt(9, 1, 2))
	g.add(Grid.make_belt(9, 2, 2))
	g.add(Grid.make_belt(9, 3, 1))
	var ports := [
		{"edge": 3, "offset": 1, "dir": "in", "item": "metall"},
		{"edge": 3, "offset": 3, "dir": "in", "item": "koppar"},
		{"edge": 1, "offset": 3, "dir": "out", "item": null},
	]
	if extra:
		ports.append({"edge": 3, "offset": 5, "dir": "in", "item": "koppar"})
	return {"frame": Vector2i(10, 8), "entities": g.entities, "ports": ports}

## En stållinje: ett smältverk som matas med metall och kol (15 stål/min).
static func steel_line() -> Dictionary:
	var g := Grid.new()
	g.add(Grid.make_belt(0, 1, 1))
	g.add(Grid.make_belt(1, 1, 1))
	g.add(Grid.make_machine("smaltverk", 2, 1, 1))
	g.add(Grid.make_belt(0, 3, 1))
	g.add(Grid.make_belt(1, 3, 1))
	g.add(Grid.make_belt(2, 3, 0))
	for x in range(4, 9):
		g.add(Grid.make_belt(x, 1, 1))
	g.add(Grid.make_belt(9, 1, 2))
	g.add(Grid.make_belt(9, 2, 2))
	g.add(Grid.make_belt(9, 3, 1))
	var ports := [
		{"edge": 3, "offset": 1, "dir": "in", "item": "metall"},
		{"edge": 3, "offset": 3, "dir": "in", "item": "kol"},
		{"edge": 1, "offset": 3, "dir": "out", "item": null},
	]
	return {"frame": Vector2i(10, 8), "entities": g.entities, "ports": ports}

## Lägg motorlinjen (eller en annan linje) på bänken (behåller luckor och Förråd).
static func load_bench(s, extra := false, line_def = null) -> void:
	var l: Dictionary = line_def if line_def != null else motor_line(extra)
	var g: Grid = s.bench.grid
	for e in g.entities.duplicate():
		if e.kind != "source" and e.kind != "sink":
			g.remove(e.id)
	for e in l.entities:
		var c: Dictionary = e.duplicate(true)
		c.erase("id")
		g.add(c)
	s.bench.ports = l.ports.duplicate(true)
	s.sync_bench_ports()

## Bänkfasen med motorlinjen och fyllda luckor.
static func bench_phase():
	var s = Game.new_game()
	s.unlocks.append_array(["drill", "montering", "recipe:motor", "splitter", "floor", "bridge", "bil", "lager", "kolkraft", "vind"])
	s.store = {"plat": 200, "trad": 120}
	load_bench(s)
	for e in s.bench.grid.entities:
		if e.kind == "source" and e.role == "hatch":
			e.stock = 40
	return s

## Lägg ett band längs hörnpunkter; korsningar blir bandbroar och sista punkten är målet.
## Den sydligaste kristallrutan i fyndigheten söder om garaget.
static func crystal_cell(s) -> Vector2i:
	var best := Vector2i(18, 26)
	var found := false
	for c in s.ore:
		if s.ore[c] == "kristall" and absi(c.x - 18) <= 4 and absi(c.y - 26) <= 5:
			if not found or c.y > best.y or (c.y == best.y and c.x < best.x):
				best = c
				found = true
	return best

static func line(s, pts: Array, view := "world") -> void:
	var cells := []
	for i in range(pts.size() - 1):
		var a: Vector2i = pts[i]
		var b: Vector2i = pts[i + 1]
		var d := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
		var c := a
		while c != b:
			cells.append(c)
			c += d
	cells.append(pts[-1])
	var grid = s.grid_of("bench" if view == "bench" else "floor")
	for i in cells.size():
		var c: Vector2i = cells[i]
		var n: Vector2i = cells[i + 1] if i + 1 < cells.size() else c + (c - cells[i - 1])
		var rot := _dir(n - c)
		var ex = grid.at(c.x, c.y)
		var view_name := "bench" if view == "bench" else "floor"
		if ex != null and ex.kind == "belt" and int(ex.rot) % 2 != rot % 2:
			s.build(view_name, {"kind": "bridge"}, c.x, c.y, rot, false)
		elif ex == null:
			s.build(view_name, {"kind": "belt"}, c.x, c.y, rot, false)

static func _dir(d: Vector2i) -> int:
	if d.x > 0: return 1
	if d.x < 0: return 3
	if d.y > 0: return 2
	return 0

## Närmaste ruta till `near` där hela mallen får plats.
static func stamp_spot(s, id: String, near: Vector2i):
	var m = s.template_by_id(id)
	if m == null:
		return null
	var best = null
	var bd := 999999
	for y in range(near.y - 40, near.y + 40):
		for x in range(near.x - 40, near.x + 40):
			var d: int = (x - near.x) * (x - near.x) + (y - near.y) * (y - near.y)
			if d < bd and s.stamp_fit(id, x, y) == m.parts.size():
				bd = d
				best = Vector2i(x, y)
	return best

## En hall på ritbordet: två containrar av modulen `id` (motorlinjen) med band in och ut.
static func hall_draft(s, id := "m1") -> void:
	if not s.has_unlock("hall"):
		s.unlocks.append("hall")
	s.new_hall()
	s.bench.ports = []
	for y in [1, 5]:
		s.place_port(-1, y, "in", "metall")
		s.place_port(-1, y + 1, "in", "koppar")
		s.place_port(s.bench.frame.x, y + 1, "out", null)
		s.build("bench", {"kind": "copy", "module_id": id}, 3, y, 0, false)
		line(s, [Vector2i(0, y), Vector2i(3, y)], "bench")
		line(s, [Vector2i(0, y + 1), Vector2i(3, y + 1)], "bench")
		line(s, [Vector2i(8, y + 1), Vector2i(s.bench.frame.x - 1, y + 1)], "bench")

## Ett hallutkast med slutmonteringen: sondmoduler, navigatorer och ramar in från vänster, månlandare ut till höger.
static func landare_draft(s) -> void:
	for u in ["hall", "slutmontering"]:
		if not s.has_unlock(u):
			s.unlocks.append(u)
	s.new_hall()
	s.bench.ports = []
	s.place_port(-1, 1, "in", "sondmodul")
	s.place_port(-1, 3, "in", "navigator")
	s.place_port(-1, 5, "in", "ram")
	s.place_port(s.bench.frame.x, 1, "out", null)
	s.build("bench", {"kind": "machine", "mtype": "slutmontering"}, 6, 1, 1, false)
	line(s, [Vector2i(0, 1), Vector2i(5, 1)], "bench")
	line(s, [Vector2i(0, 3), Vector2i(5, 3)], "bench")
	line(s, [Vector2i(0, 5), Vector2i(7, 5), Vector2i(7, 4)], "bench")
	line(s, [Vector2i(10, 1), Vector2i(s.bench.frame.x - 1, 1)], "bench")

## Golvfasen: motorlinjen förseglad, två containrar, fyra borrar, band till lastkajen och en bandbro.
## `power` false lämnar fabriken utan el (demot el bygger sitt eget nät).
## En plats vid en sjö: vatten strax väster om rutan och fri mark `w` gånger `h` rutor åt öster.
static func lake_site(s, w: int, h: int):
	for r in range(40, 400, 2):
		for i in range(-r, r + 1, 2):
			for c in [Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)]:
				if Game.terrain_at(c.x - 1, c.y) == "vatten" and Game.ground_error(c.x, c.y, w, h) == "" and s.world.is_free(c.x, c.y, w, h):
					var clear := true
					for dy in h:
						for dx in w:
							clear = clear and s.tree_at(c.x + dx, c.y + dy) == "" and s.ore_at(c.x + dx, c.y + dy) == null
					if clear:
						return c
	return null

## En liten vätskeanläggning vid en sjö. Övre raden: pump, rör, tank och bevattnare vid en odlingsbädd.
## Nedre raden: extraktor, destillator, tank och biokraftverk. Returnerar [spelet, hörnet].
static func fluid_setup() -> Array:
	var s = floor_phase()
	for u in ["robot", "lager", "savskott", "odling", "plantskola", "vatska", "biokraft"]:
		if not s.has_unlock(u):
			s.unlocks.append(u)
	s.store = {"plat": 900, "trad": 300, "motor": 60, "stal": 300, "ved": 100}
	var o = lake_site(s, 13, 8)
	if o == null:
		return [s, null]
	s.player = Vector2(o.x + 6.5, o.y + 8.5)
	var parts := [["pump", 0, 0], ["ror", 2, 0], ["ror", 3, 0], ["ror", 4, 0], ["tank", 5, 0], ["ror", 7, 0], ["ror", 8, 0], ["post", 9, 0],
		["extraktor", 0, 5], ["ror", 2, 5], ["ror", 3, 5], ["destillator", 4, 5], ["ror", 6, 5], ["ror", 7, 5], ["tank", 8, 5]]
	for p in parts:
		s.build("floor", {"kind": "vatska", "vt": p[0]}, o.x + int(p[1]), o.y + int(p[2]), 0, false)
	s.build("floor", {"kind": "odling"}, o.x + 9, o.y + 2, 0, false)
	s.build("floor", {"kind": "power", "ptype": "vind"}, o.x + 3, o.y + 2, 0, false)
	s.build("floor", {"kind": "power", "ptype": "biokraft"}, o.x + 10, o.y + 5, 0, false)
	return [s, o]

## En fraktioneringsanläggning vid en sjö: pump och extraktor matar fraktionatorn, som lämnar tjärharts till en
## tank (med ventil och spjälkare som gör harts av överskottet), biodrivmedel till en tank vid biokraftverket och
## näring till bevattnaren vid en bädd. Returnerar [spelet, hörnet].
static func fraction_setup() -> Array:
	var s = floor_phase()
	for u in ["robot", "lager", "savskott", "odling", "plantskola", "vatska", "biokraft", "fraktion"]:
		if not s.has_unlock(u):
			s.unlocks.append(u)
	s.store = {"plat": 900, "trad": 300, "motor": 60, "stal": 300, "ved": 100, "kretskort": 40}
	var o = lake_site(s, 13, 8)
	if o == null:
		return [s, null]
	s.player = Vector2(o.x + 6.5, o.y + 8.5)
	var parts := [["pump", 0, 0], ["ror", 2, 0], ["ror", 3, 0], ["ror", 4, 0], ["ror", 4, 1],
		["extraktor", 0, 3], ["ror", 2, 3], ["ror", 3, 3], ["fraktionator", 4, 2],
		["ror", 6, 1], ["ror", 6, 0], ["ror", 7, 0], ["ror", 8, 0], ["tank", 9, 0],
		["ror", 7, 3], ["ror", 8, 3], ["post", 9, 3],
		["ror", 4, 4], ["tank", 3, 5], ["ror", 6, 5], ["spjalkare", 7, 5]]
	for p in parts:
		s.build("floor", {"kind": "vatska", "vt": p[0]}, o.x + int(p[1]), o.y + int(p[2]), 0, false)
	s.build("floor", {"kind": "vatska", "vt": "ventil"}, o.x + 5, o.y + 5, 1, false)
	s.build("floor", {"kind": "odling"}, o.x + 10, o.y + 3, 0, false)
	s.build("floor", {"kind": "lager"}, o.x + 7, o.y + 7, 0, false)
	s.build("floor", {"kind": "power", "ptype": "biokraft"}, o.x + 11, o.y, 0, false)
	for w in [Vector2i(0, 6), Vector2i(11, 6)]:
		s.build("floor", {"kind": "power", "ptype": "vind"}, o.x + w.x, o.y + w.y, 0, false)
	for w in [Vector2i(2, 2), Vector2i(6, 6)]:
		s.build("floor", {"kind": "power", "ptype": "pole"}, o.x + w.x, o.y + w.y, 0, false)
	# de tre utflödenas rör märks, så att fraktionatorn vet vart vad ska
	s.world.at(o.x + 4, o.y + 4).fk = "tjarharts"
	s.world.at(o.x + 6, o.y + 1).fk = "biodrivmedel"
	s.world.at(o.x + 7, o.y + 3).fk = "naring"
	s.world.at(o.x + 7, o.y + 5).rc = 2 # spjälkaren gör fast harts av tjärhartsen
	return [s, o]

## Två förslag kommer ur arbetet på plats. När demon öppnas bygger den
## första lärlingen den sista sträckan från motorlagret till verkstaden.
## Stationen är redan hämtad. Vid garaget väntar en tank med vatten och
## ett tomt lager med tre fria rutor för provraffinaderiet mellan dem.
static func field_research(box := false):
	var s = floor_phase()
	s.unlocks.append_array(["vatska", "lastbil"])
	s.player = B.PLAYER_START
	s.store = {"plat":200, "trad":100, "motor":60, "stal":100, "kretskort":10}
	s.start_research("aluminium")
	s.deliver_research("aluminium")
	s.build("floor", {"kind":"vatska", "vt":"tank"}, 15, 18, 0)
	var tank = s.world.at(15, 18)
	tank.fk = "vatten"
	tank.fl = 100
	s.build("floor", {"kind":"power", "ptype":"vind"}, 17, 14, 0)
	s.build("floor", {"kind":"lager"}, 20, 18, 1)
	for i in 8 * B.TPS:
		s.tick()
	s.place_car(s.player)
	if box:
		s.buy_box_truck(1)
	else:
		s.buy_truck()
	s.toggle_car(1)
	s.field_action("pickup")
	s.player = Game.Field.SITE + Vector2(6.5, 6.5)
	s.car.x = s.player.x
	s.car.y = s.player.y
	s.car.dir = -2.05
	s.exploration.update(s)
	s.events.clear()
	return s

static func apprentice_ideas():
	var s = floor_phase()
	s.unlocks.append("robot")
	s.player = B.PLAYER_START
	s.store = {"plat":100, "motor":10, "trad":40}
	_depot(s, Vector2i(7, 18), 0, "plat", 35)
	_depot(s, Vector2i(17, 18), 0, "plat")
	_depot(s, Vector2i(4, 13), 1, "motor", 20)
	s.lager_want(17, 18, "plat", 30)
	s.buy_robot(8, 18)
	s.player = Vector2(25.5, 15.5)
	_depot(s, Vector2i(25, 18), 0, "metall")
	s.buy_robot(25, 16)
	s.teach_robot(2, [{"k":"mine", "c":Vector2i(25, 11), "p":Vector2(25.5, 13.3), "n":5},
		{"k":"feed", "c":Vector2i(25, 18), "p":Vector2(25.5, 17.5)}])
	s.player = B.PLAYER_START
	for i in B.TICKS_PER_MIN * 2:
		s.tick()
		if s.ideas.has("sele") and s.ideas.has("robot2"):
			break
	for x in range(5, 10):
		s.place_site({"kind":"belt"}, x, 13, 1)
	s.store = {"motor":52, "kretskort":24, "lins":8}
	s.events.clear()
	return s

static func floor_phase(power := true):
	var s = bench_phase()
	s.order_idx = 3
	var r: Dictionary = s.seal()
	var id: String = r.module_id
	s.store = {"plat": 400, "trad": 300}
	s.place_copy(id, 38, 12, 0, false)
	s.place_copy(id, 38, 19, 0, false)
	s.build("floor", {"kind": "drill"}, 29, 9, 1, false)
	s.build("floor", {"kind": "drill"}, 27, 11, 1, false)
	s.build("floor", {"kind": "drill"}, 29, 24, 1, false)
	s.build("floor", {"kind": "drill"}, 29, 26, 1, false)
	line(s, [Vector2i(31, 9), Vector2i(34, 9), Vector2i(34, 12), Vector2i(38, 12)])
	line(s, [Vector2i(29, 11), Vector2i(32, 11), Vector2i(32, 19), Vector2i(38, 19)])
	line(s, [Vector2i(31, 24), Vector2i(35, 24), Vector2i(35, 13), Vector2i(38, 13)])
	line(s, [Vector2i(31, 26), Vector2i(37, 26), Vector2i(37, 20), Vector2i(38, 20)])
	line(s, [Vector2i(43, 13), Vector2i(48, 13), Vector2i(48, 16), Vector2i(52, 16)])
	line(s, [Vector2i(43, 20), Vector2i(47, 20), Vector2i(47, 17), Vector2i(52, 17)])
	if power:
		# Ett sammanhängande nät på 160 kW för 140 kW last. Fria vändplatser söderut.
		s.store = {"plat": 48, "trad": 52, "motor": 24}
		for p in [Vector2i(25, 5), Vector2i(35, 8), Vector2i(43, 15), Vector2i(25, 22)]:
			s.build("floor", {"kind": "power", "ptype": "vind"}, p.x, p.y, 0, false)
		s.build("floor", {"kind": "power", "ptype": "pole"}, 24, 13, 0, false)
		s._tick_power()
	s.store = {"plat": 160, "trad": 90}
	s.player = Vector2(36.5, 16.5)
	return s

## Ställer vindsnurror intill borrar och containrar tills alla har full el.
static func power_all(s) -> void:
	var keep: Dictionary = s.store
	for i in 24:
		s._tick_power()
		var c = null
		for e in s.world.entities:
			if (e.kind == "drill" or e.kind == "instance") and e.get("pw", 1.0) < 1.0:
				c = e
				break
		if c == null:
			break
		s.store = B.POWER.vind.cost.duplicate()
		# Välj ett läge som tillför effekt även när nätet redan har andra snurror.
		var best := Vector2i.ZERO
		var gain := -10000
		for dy in range(-4, int(c.h) + 3):
			for dx in range(-4, int(c.w) + 3):
				var p := Vector2i(c.x + dx, c.y + dy)
				if not s.world.is_free(p.x, p.y, 2, 2) or Game.ground_error(p.x, p.y, 2, 2) != "" or s.covers_player(p.x, p.y, 2, 2):
					continue
				var sample: Dictionary = s.wind.preview(s, p)
				if sample.kw - sample.others > gain:
					best = p
					gain = sample.kw - sample.others
		if gain < 1 or s.build("floor", {"kind": "power", "ptype": "vind"}, best.x, best.y, 0, false) != null:
			break
	s.store = keep

## Ställer en stolpe eller ett kraftverk på första lediga plats vid (x, y).
static func _near(s, ptype: String, x: int, y: int) -> void:
	for r in 5:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if s.build("floor", {"kind": "power", "ptype": ptype}, x + dx, y + dy, 0, false) == null:
					return

## Två separata elnät. Gruvan får 40 kW från vind och resten från batterier
## som går i en slinga till den soldrivna laddaren i öster.
static func outpost(freight := true, network := false):
	var shift := 17 if network else 0
	var s = floor_phase()
	s.unlocks.append_array(["kol", "sol", "vatska", "aluminium", "batteri", "recipe:batteri", "batteribank"])
	s.store = {"plat": 700, "trad": 350, "motor": 60, "stal": 200, "lins": 30, "kretskort": 50,
		"aluminium": 45, "litium": 12, "grafit": 20, "koppar": 20, "laddat": 8, "batteri": 5}
	s.side_idx = 4
	s.player = Vector2(-501.5, -164.5)
	for p in [["pump", -508, -169], ["tank", -506, -168], ["ror", -505, -166], ["ror", -505, -165],
			["raffinaderi", -506, -164], ["laddare", -494 + shift, -162]]:
		s.build("floor", {"kind": "vatska", "vt": p[0]}, p[1], p[2], 0, false)
	for p in [["vind", -510, -166], ["pole", -505, -160], ["batteribank", -502, -162], ["sol", -491 + shift, -162]]:
		s.build("floor", {"kind": "power", "ptype": p[0]}, p[1], p[2], 0, false)
	for x in [-506, -504]:
		s.build("floor", {"kind": "drill"}, x, -159, 0, false)
		line(s, [Vector2i(x, -160), Vector2i(x, -161)])
	line(s, [Vector2i(-507, -163), Vector2i(-512, -163)])
	s.build("floor", {"kind": "lager"}, -513, -163, 3, false)
	if network:
		# Laddaren behöver även el under natten. Eget kolnät i reserv på solsidan.
		s.build("floor", {"kind": "power", "ptype": "kolkraft"}, -471, -162, 0, false)
		s.build("floor", {"kind": "lager"}, -467, -162, 3, false)
		line(s, [Vector2i(-468, -162), Vector2i(-469, -162)])
		var bunker = s.world.at(-467, -162)
		if bunker != null and bunker.kind == "sink":
			Grid.inv_add(bunker, "kol", 100)
		# Fyra separata terminaler. Ett helt varv med stopp även för returen.
		s.unlocks.append_array(["lastbil", "barare"])
		for t in [[-498, -162, 3, "laddat", 4], [-498, -161, 1, "batteri", 0],
				[-481, -162, 3, "laddat", 0], [-481, -161, 1, "batteri", 4]]:
			s.build("floor", {"kind": "lager"}, t[0], t[1], t[2], false)
			s.set_terminal(t[0], t[1], t[3], t[4], 0)
		line(s, [Vector2i(-499, -162), Vector2i(-500, -162)])
		line(s, [Vector2i(-500, -161), Vector2i(-499, -161)])
		line(s, [Vector2i(-478, -162), Vector2i(-480, -162)])
		line(s, [Vector2i(-480, -161), Vector2i(-478, -161)])
		s.buy_carrier([
			{"k": "load", "p": Vector2(-482.5, -161.5), "c": Vector2i(-481, -162), "items": ["laddat"]},
			{"k": "unload", "p": Vector2(-495.5, -161.5), "c": Vector2i(-498, -162), "items": ["laddat"]},
			{"k": "load", "p": Vector2(-495.5, -159.5), "c": Vector2i(-498, -161), "items": ["batteri"]},
			{"k": "unload", "p": Vector2(-482.5, -159.5), "c": Vector2i(-481, -161), "items": ["batteri"]}])
	else:
		line(s, [Vector2i(-495, -162), Vector2i(-500, -162)])
		line(s, [Vector2i(-500, -161), Vector2i(-495, -161)])
	s.load_coal(-502, -162, 2)
	s.player = Vector2(-493.5 + shift, -163.5)
	s.fluid_load(-494 + shift, -162)
	s.player = Vector2(-501.5, -163.15)
	for i in 59 * B.TPS + 18:
		s.tick()
	if freight:
		# Första lasset har brytits under uppvärmningen. Bäraren följer mark
		# runt fältet, bergen och sjöarna och tar samma väg tillbaka.
		if not network:
			s.unlocks.append_array(["lastbil", "barare"])
		s.build("floor", {"kind": "lager"}, 52, 23, 0, false)
		line(s, [Vector2i(52, 22), Vector2i(52, 20)])
		s.lager_rate(52, 23, 12)
		var route := _aluminium_route()
		route.append({"k": "go", "p": Vector2(52.5, 38.5)})
		route.append({"k": "unload", "p": Vector2(52.5, 25.5), "c": Vector2i(52, 23), "items": []})
		s.buy_carrier(route)
		if network:
			s.set_terminal(-513, -163, "aluminium", 0, 2)
			s.set_terminal(52, 23, "aluminium", 40, 0)
			for i in 102 * B.TPS:
				s.tick()
			s.buy_for_line(2)
			s.place_car(Vector2(-492.5, -165.5))
			s.car.dir = PI / 2.0
			s.buy_truck()
			s.player = Vector2(-491.5, -163.5)
			for i in 20 * B.TPS:
				s.tick()
	return s

## Tre försörjningslinjer möts i Norrskens åttonde order.
static func _aluminium_route() -> Array:
	var route := [{"k": "load", "p": Vector2(-512.5, -160.5), "c": Vector2i(-513, -163), "items": ["aluminium"]}]
	for wp in [Vector2(-515.5, -157.5), Vector2(-515.5, -142.5), Vector2(-511.5, -139.5),
			Vector2(-485.5, -139.5), Vector2(-414.5, -71.5), Vector2(-342.5, -36.5),
			Vector2(-171.5, -5.5), Vector2(-152.5, 13.5), Vector2(-127.5, 18.5), Vector2(0.5, 36.5)]:
		route.append({"k": "go", "p": wp})
	return route

static func _depot(s, cell: Vector2i, rot: int, item: String, n := 0, rate := 0) -> void:
	s.build("floor", {"kind": "lager"}, cell.x, cell.y, rot, false)
	s.set_terminal(cell.x, cell.y, item, 0, 0)
	if n > 0:
		Grid.inv_add(s.world.at(cell.x, cell.y), item, n)
	if rate > 0:
		s.lager_rate(cell.x, cell.y, rate)

## I mitten gör en vanlig servolinje tio servon i minuten. Öppna originalet,
## byt monteringen till Servopar och försegla igen utan att flytta ett band.
static func probe_line(navigation := false):
	var s = bench_phase()
	s.seal()
	s.order_idx = 5
	s.unlocks.erase("bil") # Håll Frostviken och fordonsköpen utanför den här övningen.
	s.unlocks.append_array(["ugn", "recipe:kretskort", "recipe:ram", "recipe:sensor", "recipe:servo"])
	s.unlocks.append_array(B.research_def("sond").unlocks)
	s.store = {"plat": 160, "trad": 120, "motor": 20, "kretskort": 20}
	var recipes := ["ram", "servo", "sensor", "sondmodul"]
	if navigation:
		# Samma fyra linjer. Linsbandet är av och lagret framför kajen sparar överskottet.
		s.order_idx = 6
		s.side_idx = 3
		s.unlocks.append_array(["kol", "kristall", "smaltverk", "slipverk", "sol", "recipe:laser", "recipe:navigator", "recipe:tryckkarl"])
		s.store.plat = 260
		s.store.sondmodul = s.research_cost("slutmontering").sondmodul
		recipes = ["laser", "sensor", "tryckkarl", "navigator"]
	for job in [[recipes[0], 34, 12], [recipes[1], 34, 16], [recipes[2], 34, 20], [recipes[3], 42, 16]]:
		var recipe: String = job[0]
		var inputs: Array = B.RECIPES[recipe].inputs.keys()
		s.new_design()
		s.bench.ports = []
		s.set_frame(8, 6)
		s.build("bench", {"kind": "machine", "mtype": "montering", "recipe": recipe}, 4, 3, 1, false)
		s.place_port(8, 3, "out", null)
		line(s, [Vector2i(6, 3), Vector2i(7, 3)], "bench")
		for i in inputs.size():
			var y := 3 if inputs.size() == 1 else 1 + 2 * i
			s.place_port(-1, y, "in", inputs[i])
			line(s, [Vector2i(0, y), Vector2i(4, y), Vector2i(4, 4 if y == 5 else 3)], "bench")
			if recipe != recipes[3]:
				var row: int = job[2] + y / 2
				_depot(s, Vector2i(30, row), 1, inputs[i], 180)
				line(s, [Vector2i(31, row), Vector2i(33, row)])
		var result: Dictionary = s.seal()
		s.place_copy(result.module_id, job[1], job[2], 0, false)
	s.new_design()
	if navigation:
		s.remove_at("floor", 32, 12, false)
		_depot(s, Vector2i(48, 17), 1, "navigator", 0, B.SIDE_ORDERS[3].amount)
	line(s, [Vector2i(38, 13), Vector2i(40, 13), Vector2i(40, 16), Vector2i(42, 16)])
	line(s, [Vector2i(38, 17), Vector2i(42, 17)])
	line(s, [Vector2i(38, 21), Vector2i(40, 21), Vector2i(40, 18), Vector2i(42, 18)])
	line(s, [Vector2i(46, 17), Vector2i(52, 17)])
	# En turbin räcker till de fyra monteringarna. Håll bandens inlopp fria.
	s.build("floor", {"kind": "power", "ptype": "vind"}, 42, 12, 0, false)
	for post in [Vector2i(37, 15), Vector2i(37, 19), Vector2i(44, 15)]:
		s.build("floor", {"kind": "power", "ptype": "pole"}, post.x, post.y, 0, false)
	s.player = Vector2(39.5, 18.5)
	for i in 90 * B.TPS:
		s.tick()
	s.events.clear()
	return s

static func _module_factory(s) -> void:
	s.new_design()
	s.bench.ports = []
	for row in [[1, "aluminium"], [3, "kretskort"], [5, "laddat"]]:
		s.place_port(-1, row[0], "in", row[1])
	s.place_port(s.bench.frame.x, 3, "out", null)
	s.build("bench", {"kind": "machine", "mtype": "montering", "recipe": "kraftmodul"}, 5, 3, 1, false)
	line(s, [Vector2i(0, 1), Vector2i(5, 1), Vector2i(5, 3)], "bench")
	line(s, [Vector2i(0, 3), Vector2i(5, 3)], "bench")
	line(s, [Vector2i(0, 5), Vector2i(5, 5), Vector2i(5, 4)], "bench")
	line(s, [Vector2i(7, 3), Vector2i(s.bench.frame.x - 1, 3)], "bench")
	var r: Dictionary = s.seal()
	s.place_copy(r.module_id, 39, 28, 0, false)
	_depot(s, Vector2i(33, 28), 1, "aluminium", 20)
	_depot(s, Vector2i(33, 29), 1, "kretskort", 32)
	_depot(s, Vector2i(33, 30), 1, "laddat", 32)
	for y in range(28, 31):
		line(s, [Vector2i(34, y), Vector2i(39, y)])
	line(s, [Vector2i(44, 29), Vector2i(50, 29), Vector2i(50, 18), Vector2i(52, 18)])
	var route := _aluminium_route()
	route.append({"k": "go", "p": Vector2(30.5, 37.5)})
	route.append({"k": "unload", "p": Vector2(31.5, 28.5), "c": Vector2i(33, 28), "items": ["aluminium"]})
	s.buy_carrier(route)

static func expedition():
	var s = outpost(false)
	s.unlocks.append_array(["lastbil", "barare", "frostviken", "recipe:kraftmodul", "ugn", "recipe:kretskort", "recipe:ram",
		"recipe:sensor", "recipe:servo", "recipe:sondmodul", "recipe:servo_par", "hall", "slutmontering"])
	s.order_idx = B.ORDERS.size() - 1
	s.side_idx = B.SIDE_ORDERS.size()
	s.ice_idx = B.ICE_ORDERS.size()
	s.store = {"plat": 900, "trad": 350, "motor": 60, "stal": 200, "lins": 30, "kretskort": 50}
	s.player = Vector2(37.5, 32.5)
	_module_factory(s)
	# Is från snöfältet. Lasten från lagret ovanför kajen går ut med tio per minut.
	var ice := Vector2i(B.ICE_FIELD)
	s.build("floor", {"kind": "drill"}, ice.x, ice.y, 1, false)
	line(s, [ice + Vector2i(2, 0), ice + Vector2i(5, 0)])
	var mine := ice + Vector2i(6, 0)
	_depot(s, mine, 1, "is")
	_depot(s, Vector2i(52, 11), 2, "is", 16, 10)
	line(s, [Vector2i(52, 12), Vector2i(52, 16)])
	s.buy_carrier([{"k": "load", "p": Vector2(mine) + Vector2(2.5, 0.5), "c": mine, "items": ["is"]},
		{"k": "go", "p": Vector2(26.5, -127.5)}, {"k": "go", "p": Vector2(53.5, -38.5)},
		{"k": "unload", "p": Vector2(53.5, 9.5), "c": Vector2i(52, 11), "items": ["is"]}])
	# Vid sjön finns biodrivmedel och tryckkärl för en hel expedition.
	var o: Vector2i = lake_site(s, 13, 8)
	s.build("floor", {"kind": "vatska", "vt": "tank"}, o.x, o.y, 0, false)
	var tank = s.world.at(o.x, o.y)
	tank.fk = "biodrivmedel"
	tank.fl = 300
	s.build("floor", {"kind": "vatska", "vt": "tappverk"}, o.x + 2, o.y, 0, false)
	s.build("floor", {"kind": "power", "ptype": "vind"}, o.x, o.y + 3, 0, false)
	_depot(s, o + Vector2i(2, 5), 0, "tryckkarl", 50)
	line(s, [o + Vector2i(2, 4), o + Vector2i(2, 1)])
	var plant := o + Vector2i(8, 1)
	_depot(s, plant, 1, "drivcell")
	line(s, [o + Vector2i(4, 1), plant])
	_depot(s, Vector2i(52, 24), 0, "drivcell", 9, 6)
	line(s, [Vector2i(52, 23), Vector2i(52, 19)])
	s.buy_carrier([{"k": "load", "p": Vector2(plant) + Vector2(2.5, 0.5), "c": plant, "items": ["drivcell"]},
		{"k": "go", "p": Vector2(24.5, 39.5)}, {"k": "go", "p": Vector2(53.5, 37.5)},
		{"k": "unload", "p": Vector2(53.5, 25.5), "c": Vector2i(52, 24), "items": ["drivcell"]}])
	power_all(s)
	# Bryt ett riktigt band. Det som redan hunnit in i containern förbrukas först.
	for i in 74 * B.TPS:
		s.tick()
	s.remove_at("floor", 38, 30, false)
	for i in 105 * B.TPS:
		s.tick()
	return s

## Flera egna bilar och lag med tre lärlingar vid olika malmfält.
## En ledig grupp går att sätta i arbete via lärlingslistan.
static func fleet(all_working := false):
	var s = build("lagarbete")
	s.unlocks.append_array(["rela", "barare", "lastbil", "kol", "kristall"])
	s.store = {"plat": 900, "trad": 700, "motor": 200, "stal": 100, "kretskort": 90}
	var patches := [4, 5, 8, 10, 11, 12, 14]
	for i in patches.size():
		var field: Dictionary = B.ORE_PATCHES[patches[i]]
		var c := Vector2i(field.cx, field.cy)
		var dest := c + Vector2i(0, 5)
		s.player = Vector2(dest) + Vector2(0.5, -2.5)
		s.build("floor", {"kind": "lager"}, dest.x, dest.y, 0, false)
		var storage = s.world.at(dest.x, dest.y)
		for n in 4:
			Grid.inv_add(storage, B.ITEMS[4 * i + n], 40 + 10 * n)
		for j in 3:
			s.buy_robot(dest.x + j - 1, dest.y - 2)
			if i == 6 and not all_working:
				continue
			var id: int = s.next_robot_id - 1
			if j == 0:
				s.teach_robot(id, [{"k": "mine", "c": c, "p": Vector2(c) + Vector2(0.5, 1.5), "n": 2 + i % 4},
					{"k": "feed", "c": dest, "p": Vector2(dest) + Vector2(0.5, -0.5)}])
			else:
				s.assign_chore(id, s.robots[-2].chore)
	for pos in [Vector2i(-512, -155), Vector2i(13, -138), Vector2i(-170, 52), Vector2i(-76, 104)]:
		s.player = Vector2(pos) + Vector2(0, -3)
		s.build("floor", {"kind": "rela"}, pos.x, pos.y, 0, false)
		s.build("floor", {"kind": "power", "ptype": "vind"}, pos.x + 3, pos.y, 0, false)
	s.place_car(Vector2(24.5, 30.5))
	s.buy_truck()
	s.bed().inv = {"motor": 24, "plat": 20}
	s.place_car(Vector2(29.0, 30.5))
	s.place_car(Vector2(-491.5, -163.5))
	s.place_car(Vector2(10.5, -134.5))
	s.player = Vector2(26.5, 30.5)
	s.select_nearest_car()
	s.store = {"plat": 160, "trad": 140, "motor": 32, "stal": 42, "kretskort": 25}
	for i in 93:
		s.tick()
	return s

## Två separata band försörjer var sitt lokallager. En bärare
## hämtar stål från lager 2. Den tredje depån ligger vid utposten i väst.
static func warehouse():
	var s = floor_phase()
	for u in ["lager", "lastbil", "barare", "bil", "robot", "rela"]:
		if not s.has_unlock(u):
			s.unlocks.append(u)
	s.store = {"plat": 700, "stal": 180, "motor": 60, "trad": 190, "kretskort": 50}
	# Ett redan utbrutet industriområde runt lastportarna.
	for x in range(36, 48):
		for y in range(28, 35):
			var cell := Vector2i(x, y)
			if s.ore_cap.has(cell):
				s.ore_used[cell] = s.ore_cap[cell]
	s.build("floor", {"kind": "rela"}, -168, 52, 0, false)
	s.build("floor", {"kind": "power", "ptype": "vind"}, -165, 52, 0, false)
	for pos in [Vector2i(41, 29), Vector2i(52, 28), Vector2i(-170, 52)]:
		s.build("floor", {"kind": "central"}, pos.x, pos.y, 2, false)
	for pos in [Vector2i(37, 33), Vector2i(46, 33), Vector2i(36, 29)]:
		s.build("floor", {"kind": "lager"}, pos.x, pos.y, 1, false)
	line(s, [Vector2i(37, 29), Vector2i(41, 29)])
	line(s, [Vector2i(41, 31), Vector2i(41, 33), Vector2i(37, 33)])
	line(s, [Vector2i(42, 31), Vector2i(42, 33), Vector2i(46, 33)])
	s.world.at(41, 29).inv = {"plat": 640, "motor": 220, "trad": 100, "stal": 40, "kretskort": 58}
	s.world.at(52, 28).inv = {"stal": 900, "ram": 50}
	s.hub_name(52, 28, "Stålhamn")
	s.hub_name(-170, 52, "Västberget")
	s.world.at(-170, 52).inv = {"bauxit": 630, "aluminium": 240, "litium": 70}
	s.world.at(36, 29).inv = {"trad": 200}
	s.hub_output(41, 29, 0, "motor", 60)
	s.hub_output(41, 29, 1, "plat", 30)
	s.set_terminal(41, 29, "stal", 600, 0)
	s.buy_carrier([{"k": "load", "p": Vector2(53, 26.4), "c": Vector2i(52, 28), "items": ["stal"]},
		{"k": "go", "p": Vector2(47.5, 25.8)},
		{"k": "unload", "p": Vector2(42, 27.1), "c": Vector2i(41, 29), "items": []},
		{"k": "go", "p": Vector2(47.5, 25.8)}])
	s.player = Vector2(44.05, 31.65)
	s.store = {"plat": 96, "stal": 45, "motor": 12, "trad": 90, "kretskort": 14}
	for i in 156:
		s.tick()
	return s

## Fri körväg söderut. Lasta vid verkstaden, kör rakt fram till södra depån.
static func freight_yard():
	var s = floor_phase()
	for u in ["lager", "lastbil", "barare", "bil", "frostviken"]:
		if not s.has_unlock(u):
			s.unlocks.append(u)
	for x in range(36, 49):
		for y in range(25, 47):
			var cell := Vector2i(x, y)
			if s.ore_cap.has(cell):
				s.ore_used[cell] = s.ore_cap[cell]
	s.store = {"plat": 440, "stal": 120, "motor": 60, "trad": 120, "kretskort": 24}
	for y in [30, 43]:
		s.build("floor", {"kind": "central"}, 38, y, 2, false)
	s.hub_name(38, 30, "Verkstaden")
	s.hub_name(38, 43, "Södra depån")
	s.world.at(38, 30).inv = {"stal": 400, "plat": 180, "motor": 140, "kretskort": 60}
	# Håll vändplatserna vid båda ändarna av lastbilsrutten fria.
	s.place_car(Vector2(46.5, 36.0))
	s.car.dir = PI
	s.buy_truck()
	s.bed().inv = {"motor": 40, "trad": 20, "kretskort": 8}
	s.buy_box_truck(2)
	s.place_car(Vector2(42.4, 31.5))
	s.car.dir = PI
	s.player = Vector2(42.4, 31.5)
	s.toggle_car(2)
	s.truck_load(38, 30, "motor", 120)
	s.truck_load(38, 30, "stal", 120)
	s.truck_load(38, 30, "kretskort", 40)
	s.store = {"plat": 185, "stal": 72, "motor": 40, "trad": 90, "kretskort": 24}
	return s

## Fullastad landare, en egen plåtlinje och två lärlingar. Ingen provkörning
## eller avfärd har gjorts. Spelaren fattar båda besluten.
## Efter filmen, med två matande band som kan klara Frostvikens första projekt.
static func industry():
	var s = finale()
	for i in 1200:
		s._tick_flight()
		if not s.first_landing.is_empty():
			break
	s.world.at(52, 11).inv = {"is":220}
	s.world.at(52, 24).inv = {"drivcell":45}
	s.lager_rate(52, 11, 0)
	s.lager_rate(52, 24, 0)
	s.events.clear()
	s.messages.clear()
	return s

static func finale(loading := false):
	var s = expedition()
	s.build("floor", {"kind": "belt"}, 38, 30, 1, false)
	if loading:
		# Låt den lagade linjen nå tre minuter med det vanliga lastflödet.
		for i in 90 * B.TPS:
			if s.loading_ticks() >= 3 * B.TICKS_PER_MIN:
				break
			s.tick()
	else:
		s.order_idx = B.ORDERS.size()
		s.flow_hold = 0
		for it in B.EXPEDITION:
			s.payload[it] = []
			for i in s.payload_goal(it):
				s.payload[it].append(s.tick_n - B.LOAD_TICKS)
	s.unlocks.append_array(["robot", "mall"])
	s.buy_robot(38, 33)
	s.buy_robot(39, 33)
	s.new_design()
	var g := Grid.new()
	for i in 10:
		g.add(Grid.make_machine("press", i, 1, 1) if i == 1 else Grid.make_belt(i, 1, 1))
	var outlet := {"edge": 1, "offset": 1, "dir": "out", "item": null}
	if loading:
		# Full produktion, men utgången sitter runt hörnet.
		g.at(9, 1).rot = 0
		g.add(Grid.make_belt(9, 0, 0))
		outlet = {"edge": 0, "offset": 9, "dir": "out", "item": null}
	load_bench(s, false, {"entities": g.entities, "ports": [
		{"edge": 3, "offset": 1, "dir": "in", "item": "metall"}, outlet]})
	s.seal("Gryning")
	if loading:
		s.new_design()
	s.events.clear()
	s.messages.clear()
	return s

## En knutpunkt med returlass, två kunder på samma bil och en batteridocka.
static func distribution():
	var s = floor_phase()
	for u in ["lager","lastbil","barare","bil","robot","batteri","lastdronare"]:
		if not s.has_unlock(u):
			s.unlocks.append(u)
	s.store = {"plat":700,"motor":200,"stal":300,"kretskort":160,"aluminium":90,"batteri":30}
	var cells := [Vector2i(24,44),Vector2i(26,64),Vector2i(44,63),Vector2i(48,44),Vector2i(0,43),Vector2i(4,27)]
	var stores := []
	for i in cells.size():
		var p: Vector2i = cells[i]
		var hub := i in [0,4,5]
		for y in range(p.y,p.y+2):
			for x in range(p.x,p.x+2):
				var tile := Vector2i(x,y)
				if s.ore_cap.has(tile):
					s.ore_used[tile] = s.ore_cap[tile]
		s.build("floor", {"kind":"central" if hub else "lager"}, p.x,p.y,2,false)
		stores.append(s.world.at(p.x,p.y))
	var a: Dictionary = stores[0]
	s.hub_name(a.x,a.y,"Solvik")
	s.hub_name(0,43,"Stålhamn")
	s.hub_name(4,27,"Norrberget")
	a.inv = {"plat":480,"motor":180,"trad":360,"kretskort":300,"laddat":16}
	a.want = {"stal":480,"litium":120,"ram":120}
	stores[1].inv = {"ram":120}
	stores[1].want = {"plat":280}
	stores[2].want = {"motor":140,"plat":120}
	stores[3].want = {"kretskort":240}
	stores[4].inv = {"stal":1080}
	stores[4].want = {"trad":360}
	stores[5].inv = {"litium":200}
	var planner := preload("res://scripts/delivery_path.gd").new()
	for link in [[1,"van",0],[2,"van",1],[3,"moped",0],[4,"box",0],[5,"air",0]]:
		var e: Dictionary = stores[link[0]]
		var path := planner.plan(planner.snapshot(s,a,e,link[1],Game.Distribution.vehicle(s,link[2])))
		s.distribution_link(a.id,e.id,link[1],link[2],path)
	s.player = Vector2(28.5,46.5)
	s.events.clear()
	s.messages.clear()
	return s

## Två stopp. Verkstaden behåller sin reserv. Södra depån har bara
## en del av motorerna så att det går att prova en delleverans.
static func supply_van():
	var s = freight_yard()
	s.leave_car(Vector2(49.5, 23.5))
	var first = s.world.at(38,30)
	first.inv = {"plat":124, "stal":80, "motor":4}
	first.want = {"plat":40}
	s.world.at(38,43).inv = {"plat":160, "motor":12, "kretskort":36}
	s.buy_pack_van()
	s.store = {"plat":24, "motor":2, "trad":40}
	for item in ["plat","stal","motor","kretskort","trad"]:
		s.discoveries[item] = true
	s.pack_need("plat",100)
	s.pack_need("motor",20)
	s.pack_need("stal",30)
	s.pack_need("kretskort",10)
	s.events.clear()
	s.messages.clear()
	return s

## Ett skogslag vid sjön. Verkliga sysslor och ett stående behov nöter upp
## både en gångstig och en körväg. Ingenting är förmålat på marken.
static func lakeside():
	var s = bench_phase()
	s.order_idx = 3
	s.seal()
	s.unlocks.append_array(["robot", "barare", "rela", "frostviken"])
	s.tick_n = roundi((0.59 - Game.Energy.START) * Game.Energy.DAY_TICKS)
	s.store = {"plat": 240, "motor": 60, "trad": 150, "stal": 80, "kretskort": 24}
	var source := Vector2i(-475, 64)
	var dest := Vector2i(-487, 64)
	# Skogslaget har röjt lastplatsen innan första vändan.
	for c in [source + Vector2i.UP, source + Vector2i.LEFT]:
		if s.tree_at(c.x, c.y) != "":
			s.felled[c] = s.tick_n
	for c in [source, dest]:
		s.build("floor", {"kind": "lager"}, c.x, c.y, 3, false)
	# Lagret matar pannan som ger ström åt fältreläet.
	s.build("floor", {"kind": "power", "ptype": "vedpanna"}, -491, 63, 0, false)
	s.build("floor", {"kind": "rela"}, -489, 61, 0, false)
	line(s, [Vector2i(-488, 64), Vector2i(-490, 64)])
	var a: Dictionary = s.world.at(source.x, source.y)
	var b: Dictionary = s.world.at(dest.x, dest.y)
	a.inv = {"ved": 180}
	b.want = {"ved": 400}
	var planner := preload("res://scripts/delivery_path.gd").new()
	var path := planner.plan(planner.snapshot(s, a, b, "moped"))
	s.distribution_link(a.id, b.id, "moped", 0, path)
	s.player = Vector2(-475.5, 59.5)
	for i in 3:
		s.buy_robot(-476 + i, 60)
	var tree := Vector2i(-471, 57)
	s.teach_robot(1, [{"k": "chop", "c": tree, "p": Vector2(tree) + Vector2(0.5, 1.4), "n": 2},
		{"k": "feed", "c": source, "p": Vector2(source) + Vector2(0.5, -0.5)}])
	for id in [2, 3]:
		s.assign_chore(id, s.robots[0].chore)
	s.player = Vector2(-482.4, 61.6)
	s.events.clear()
	s.messages.clear()
	return s

static func build(name: String):
	match name:
		"skogsbrynet":
			return lakeside()
		"sond":
			return probe_line()
		"navigator":
			return probe_line(true)
		"skapbil":
			return freight_yard()
		"distribution":
			return distribution()
		"packbil":
			return supply_van()
		"lastrutt":
			var yard = freight_yard()
			yard.truck_unload(38, 30, "", 0)
			yard.world.at(38, 30).inv = {"stal": 1440}
			return yard
		"behov":
			var yard = warehouse()
			# Två vanliga lager strax innanför och utanför radien från centrallager 1.
			_depot(yard, Vector2i(-18, 29), 1, "kristall", 40)
			_depot(yard, Vector2i(-19, 22), 1, "litium", 40)
			yard.buy_robot(44, 28)
			yard.lager_want(41, 29, "ram", 40)
			yard.lager_want(41, 29, "litium", 20)
			return yard
		"central":
			return warehouse()
		"bilar":
			return fleet()
		"arbetslag":
			return fleet(true)
		"expedition":
			return expedition()
		"industri":
			return industry()
		"tio":
			return finale()
		"manbygge":
			return finale(true)
		"utpost":
			return outpost()
		"transport":
			return outpost(true, true)
		"sortering":
			# Koppar svänger av först. Motorerna fördelas på de tre andra lagren.
			var s = floor_phase()
			s.unlocks.append("sorter")
			s.store.kretskort = 10
			s.build("floor", {"kind": "sorter", "filter": "koppar"}, 24, 35, 1, false)
			s.build("floor", {"kind": "splitter"}, 27, 35, 1, false)
			for pos in [Vector3i(20, 35, 1), Vector3i(24, 32, 0), Vector3i(27, 32, 0), Vector3i(30, 35, 1), Vector3i(27, 38, 2)]:
				s.build("floor", {"kind": "lager"}, pos.x, pos.y, pos.z, false)
			line(s, [Vector2i(21, 35), Vector2i(30, 35)])
			line(s, [Vector2i(24, 34), Vector2i(24, 32)])
			line(s, [Vector2i(27, 34), Vector2i(27, 32)])
			line(s, [Vector2i(27, 36), Vector2i(27, 38)])
			var source = s.world.at(20, 35)
			Grid.inv_add(source, "koppar", B.LAGER_CAP / 2)
			Grid.inv_add(source, "motor", B.LAGER_CAP / 2)
			s.player = Vector2(25.95, 36.95)
			for i in 150:
				s.tick()
			return s
		"bandbro":
			# Två lagerpar söder om motorlinjerna. Båda spåren använder
			# vanliga lager och band så att spelaren kan stoppa eller bygga om dem.
			var s = floor_phase()
			for d in [Vector2i.RIGHT, Vector2i.UP]:
				for pos in [BAND_BRIDGE - d * 5, BAND_BRIDGE + d * 5]:
					s.build("floor", {"kind": "lager"}, pos.x, pos.y, _dir(d), false)
				line(s, [BAND_BRIDGE - d * 4, BAND_BRIDGE + d * 4])
			var west = s.world.at(BAND_BRIDGE.x - 5, BAND_BRIDGE.y)
			Grid.inv_add(west, "motor", B.LAGER_CAP / 2)
			Grid.inv_add(west, "metall", B.LAGER_CAP / 2)
			Grid.inv_add(s.world.at(BAND_BRIDGE.x, BAND_BRIDGE.y + 5), "koppar", B.LAGER_CAP)
			s.player = Vector2(BAND_BRIDGE) + Vector2(1.85, -0.5)
			for i in 120:
				s.tick()
			return s
		"ingenjorsprov":
			var factory = floor_phase()
			factory.engineering_board(true, "")
			return factory
		"faltforskning":
			return field_research()
		"ideer":
			return apprentice_ideas()
		"prototyp":
			var s = floor_phase()
			s.unlocks.erase("bridge")
			s.unlocks.erase("lager")
			s.player = B.PLAYER_START
			s.store.motor = 30
			for project in ["bro", "borr1"]:
				s.start_research(project)
				s.deliver_research(project)
				for i in 200:
					s.tick()
			s.queue_research("lager")
			# Snabbare provborrning än motorlinjen förbrukar. Spara metallen i ett övningslager.
			for p in [Vector2i(31, 11), Vector2i(32, 9)]:
				s.remove_at("floor", p.x, p.y, false)
				s.build("floor", {"kind":"splitter"}, p.x, p.y, 1, false)
			s.build("floor", {"kind":"belt"}, 31, 10, 0, false)
			s.world.add(Grid.make_sink(37, 6, 1, "depot"))
			line(s, [Vector2i(32, 8), Vector2i(32, 6), Vector2i(37, 6)])
			s.player = Vector2(28.5, 15.5)
			s.build("floor", Game.Trial.tool("borr1"), 27, 11, 1)
			s.build("floor", Game.Trial.tool("bro"), 29, 16, 0)
			s.build("floor", {"kind":"belt"}, 30, 16, 1)
			s.build("floor", {"kind":"belt"}, 29, 17, 2)
			for i in 160:
				s.tick()
			s.events.clear()
			return s
		"golv", "demo":
			var s = floor_phase()
			for i in B.TICKS_PER_MIN * 2:
				s.tick()
			return s
		"energi":
			# Två motorlinjer behöver 140 kW. Sista startsnurran kan täcka nattens sista 20.
			var s = floor_phase(false)
			s.unlocks.erase("vind")
			s.unlocks.append("sol")
			s.power_kit = Game.STARTER_POWER.duplicate()
			s.store = {"plat": 160, "motor": 30, "trad": 100, "lins": 8, "kretskort": 4, "ved": 30}
			for p in [["vind", 25, 22], ["sol", 35, 8], ["vedpanna", 43, 15], ["pole", 26, 7], ["pole", 24, 13]]:
				s.build("floor", {"kind": "power", "ptype": p[0]}, p[1], p[2], 0, false)
			s.world.at(43, 15).wood = B.POWER.vedpanna.wood_cap
			s.player = Vector2(31.5, 16.5)
			s.tick_n = roundi((0.56 - Game.Energy.START) * Game.Energy.DAY_TICKS) - 20 * B.TPS
			for i in 20 * B.TPS:
				s.tick()
			return s
		"el":
			# en vindsnurra, ett kolkraftverk och stolpar till borrarna och containrarna
			var s = floor_phase(false)
			s.store = {"plat": 400, "trad": 300, "motor": 20, "stal": 20, "kol": 40}
			_near(s, "kolkraft", 33, 5)
			_near(s, "vind", 31, 13)
			_near(s, "pole", 26, 9)
			_near(s, "pole", 36, 10)
			_near(s, "pole", 36, 17)
			_near(s, "pole", 30, 21)
			_near(s, "pole", 27, 25)
			for e in s.world.entities:
				if e.kind == "power" and e.ptype == "kolkraft":
					e.fuel = B.COAL_CAP
			s.player = Vector2(32.5, 16.5)
			for i in B.TICKS_PER_MIN:
				s.tick()
			return s
		"verkstadslag":
			# Fyra lediga vid arbetsbänken. Två kollegor kan redan visa en syssla österut.
			var s = floor_phase()
			s.unlocks.append_array(["robot", "lager", "lastbil"])
			s.store = {"plat": 240, "trad": 150, "motor": 60, "stal": 60}
			s.place_car(Vector2(8.47, 15.92))
			s.car.dir = 2.67
			s.buy_box_truck(2)
			s.place_car(Vector2(17.92, 13.45))
			s.car.dir = -2.91
			s.player = Vector2(12.5, 17.6)
			for x in [10, 11, 13, 14]:
				s.buy_robot(x, 17)
			s.player = Vector2(24.5, 15.1)
			s.build("floor", {"kind": "lager"}, 24, 17, 1, false)
			for x in [24, 25]:
				s.buy_robot(x, 15)
			s.teach_robot(5, [{"k": "mine", "c": Vector2i(25, 11), "p": Vector2(25.5, 13.3), "n": 3},
				{"k": "feed", "c": Vector2i(24, 17), "p": Vector2(24.5, 16.5)}])
			s.assign_chore(6, s.robots[4].chore)
			s.player = Vector2(12.5, 17.6)
			return s
		"verkstad":
			# Bilen får plåt på band. Lämna tråd själv eller låt lärlingarna hämta.
			var s = floor_phase()
			s.unlocks.erase("bil")
			s.unlocks.append("robot")
			s.player = Vector2(12.5, 16.8)
			s.store = {"plat": 60, "trad": 40, "motor": 4}
			_depot(s, Vector2i(5, 14), 1, "plat", 30)
			line(s, [Vector2i(6, 14), Vector2i(10, 14)])
			_depot(s, Vector2i(16, 19), 3, "trad", 20)
			_depot(s, Vector2i(14, 19), 3, "motor", 20)
			s.buy_robot(15, 16)
			s.buy_robot(16, 16)
			s.store = {"trad": 20}
			s.start_research("bil")
			s.queue_research("ugn")
			for i in 106:
				s.tick()
			return s
		"forskning":
			# forskningsfönstret (--research) med ett projekt på gång och tre i kö
			var s = build("ved")
			s.unlocks.erase("bridge")
			s.unlocks.erase("lager")
			s.store = {"plat": 200, "trad": 100, "motor": 12}
			for id in ["bro", "band1", "lager", "band2"]:
				s.queue_research(id)
			s.player = Vector2(12.5, 17.5)
			s.deliver_research(s.research_active)
			for i in 12:
				s._tick_research()
			return s
		"ved":
			# en vedpanna som eldar, med stolpar till borrarna och containrarna
			var s = floor_phase(false)
			s.store = {"plat": 400, "trad": 300, "ved": 12}
			_near(s, "vedpanna", 31, 13)
			_near(s, "pole", 26, 9)
			_near(s, "pole", 36, 10)
			_near(s, "pole", 36, 17)
			for e in s.world.entities:
				if e.kind == "power" and e.ptype == "vedpanna":
					e["wood"] = 18
					s.player = Vector2(e.x + 1.0, e.y + 3.4)
			for i in B.TICKS_PER_MIN:
				s.tick()
			return s
		"bil":
			# gubben kör bilen västerut över gräset
			var s = floor_phase()
			s.player = Vector2(2.0, 24.0)
			s.store = Grid.add_cost(s.store, B.CAR_COST)
			s.build_car()
			s.toggle_car()
			s.car.dir = PI / 2 # nosen västerut
			return s
		"lagarbete":
			# Tre lärlingar delar ett malmfält. Solpanelen står mitt i gångvägen.
			var s = floor_phase()
			s.unlocks.append_array(["robot", "lager", "sol"])
			s.store = Grid.add_cost(s.store, {"plat": 80, "motor": 12, "trad": 60, "lins": 10, "kretskort": 6})
			s.build("floor", {"kind": "power", "ptype": "sol"}, 24, 14, 0, false)
			s.build("floor", {"kind": "lager"}, 25, 18, 1, false)
			s.build("floor", {"kind": "lager"}, 27, 14, 0, false)
			line(s, [Vector2i(26, 18), Vector2i(29, 18), Vector2i(29, 14), Vector2i(28, 14)])
			s.player = Vector2(27.5, 15.8)
			for i in 3:
				s.buy_robot(24 + i, 17)
			s.teach_robot(1, [{"k": "mine", "c": Vector2i(25, 11), "p": Vector2(25.5, 13.3), "n": 3},
				{"k": "feed", "c": Vector2i(25, 18), "p": Vector2(25.5, 17.5)}])
			for i in 296:
				if i == 64:
					s.assign_chore(2, "s1")
				if i == 122:
					s.assign_chore(3, "s1")
				s.tick()
			return s
		"larling":
			# två lärlingar delar en syssla vid metallfältet, en tredje väntar på att få en
			var s = floor_phase()
			s.unlocks.append("robot")
			s.store = Grid.add_cost(s.store, {"plat": 40, "motor": 8, "trad": 40})
			var oc := Vector2i(24, 9)
			for c in s.ore:
				if s.ore[c] == "metall" and c.y >= 11 and c.x <= 26 and s.world.at(c.x, c.y) == null and s.world.at(c.x, c.y + 1) == null:
					oc = c
					break
			s.player = Vector2(oc.x + 0.5, oc.y + 1.6)
			for i in 3:
				s.buy_robot(oc.x - 1 + i, oc.y + 3)
			s.teach_robot(1, [{"k": "mine", "c": oc, "p": s.player, "n": 4}, {"k": "mine", "c": oc + Vector2i(1, 0), "p": s.player + Vector2(1, 0), "n": 4}])
			s.assign_chore(2, "s1")
			s.robots[1].step = 1
			s.player = Vector2(oc.x + 0.5, oc.y + 4.5)
			for i in 150:
				s.tick()
			return s
		"kristall":
			# två lärlingar bryter kristall och lastar av i närmaste lager, som lämnar ut den på ett band till ett andra lager
			var s = floor_phase()
			s.unlocks.append_array(["robot", "kristall", "slipverk", "matare", "sol", "recipe:laser"])
			s.store = Grid.add_cost(s.store, {"plat": 80, "motor": 12, "trad": 60, "lins": 10, "kretskort": 6})
			var kc := crystal_cell(s)
			var f := kc + Vector2i(3, 3)
			s.build("floor", {"kind": "lager"}, f.x, f.y, 1, false) # lämnar ut österut på bandet
			line(s, [f + Vector2i(1, 0), f + Vector2i(5, 0)])
			s.build("floor", {"kind": "lager"}, f.x + 6, f.y, 0, false)
			s.build("floor", {"kind": "power", "ptype": "sol"}, f.x + 2, f.y + 2, 0, false)
			s.player = Vector2(f.x + 0.5, f.y + 3.0) # lärlingar ställs ut inom räckhåll
			for i in 3:
				s.buy_robot(kc.x - 1 + i, kc.y + 4)
			s.teach_robot(1, [{"k": "mine", "c": kc, "p": Vector2(kc.x + 0.5, kc.y + 1.6), "n": 10}])
			s.assign_chore(2, "s1")
			s.robots[1].x = kc.x + 1.5
			s.player = Vector2(f.x + 0.5, f.y + 3.0)
			for i in 900:
				s.tick()
			# det andra lagret får några buntar att titta på
			var d2 = s.world.at(f.x + 6, f.y)
			if d2 != null:
				Grid.inv_add(d2, "plat", 45)
				Grid.inv_add(d2, "motor", 20)
				Grid.inv_add(d2, "lins", 7)
			# på ritbordet: ett utkast med ett slipverk, kristall in och linser ut
			s.new_design()
			s.bench.ports = []
			s.place_port(-1, 3, "in", "kristall")
			s.place_port(s.bench.frame.x, 3, "out", null)
			s.build("bench", {"kind": "machine", "mtype": "slipverk"}, 3, 3, 1)
			line(s, [Vector2i(0, 3), Vector2i(3, 3)], "bench")
			line(s, [Vector2i(5, 3), Vector2i(s.bench.frame.x - 1, 3)], "bench")
			return s
		"barare":
			# en bärare kör motorer och plåt mellan två lager, på en rutt med en krök
			var s = floor_phase()
			for u in ["bil", "lager", "lastbil", "barare"]:
				if not s.has_unlock(u):
					s.unlocks.append(u)
			s.player = Vector2(46.5, 27.0)
			s.store = Grid.add_cost(Grid.add_cost({"plat": 12}, B.CARRIER_COST), B.TRUCK_COST)
			s.build("floor", {"kind": "lager"}, 40, 34, 0, false)
			s.build("floor", {"kind": "lager"}, 52, 34, 0, false)
			var la = s.world.at(40, 34)
			if la != null:
				Grid.inv_add(la, "motor", 200)
				Grid.inv_add(la, "plat", 160)
			s.buy_carrier([{"k": "load", "p": Vector2(40.5, 32.2), "c": Vector2i(40, 34), "items": ["motor", "plat"]},
				{"k": "go", "p": Vector2(43.5, 29.5)}, {"k": "go", "p": Vector2(49.5, 29.5)},
				{"k": "unload", "p": Vector2(52.5, 32.2), "c": Vector2i(52, 34), "items": []},
				{"k": "go", "p": Vector2(49.5, 36.5)}, {"k": "go", "p": Vector2(43.5, 36.5)}])
			for i in 50:
				s.tick()
			s.store = {"plat": 160, "trad": 90, "stal": 20, "motor": 12}
			return s
		"lastbil":
			# lastbilen står vid ett lager med last på flaket
			var s = floor_phase()
			for u in ["bil", "lager", "lastbil"]:
				if not s.has_unlock(u):
					s.unlocks.append(u)
			s.player = Vector2(40.5, 31.5)
			s.store = Grid.add_cost(Grid.add_cost({"plat": 12}, B.CAR_COST), B.TRUCK_COST)
			s.build("floor", {"kind": "lager"}, 43, 34, 0, false)
			s.build_car()
			s.buy_truck()
			var lg = s.world.at(43, 34)
			if lg != null:
				Grid.inv_add(lg, "motor", 130)
				Grid.inv_add(lg, "plat", 90)
				Grid.inv_add(lg, "stal", 35)
			s.toggle_car()
			s.car.dir = PI / 2
			s.truck_load(43, 34, "motor", 60)
			s.truck_load(43, 34, "plat", 40)
			s.truck_load(43, 34, "stal", 15)
			s.store = {"plat": 160, "trad": 90}
			return s
		"odling":
			# två odlingsbäddar, en bördig och en utarmad, ett lager med skott och en lärling som sköter den ena
			var s = floor_phase()
			for u in ["robot", "lager", "savskott", "odling", "plantskola"]:
				if not s.has_unlock(u):
					s.unlocks.append(u)
			s.player = Vector2(46.5, 31.0)
			s.store = {"plat": 400, "trad": 300, "motor": 40, "ved": 60, "savskott": 12}
			s.build("floor", {"kind": "odling"}, 41, 33, 0, false)
			s.build("floor", {"kind": "odling"}, 47, 33, 0, false)
			s.build("floor", {"kind": "lager"}, 45, 37, 0, false)
			var b1 = s.world.at(41, 33)
			var b2 = s.world.at(47, 33)
			if b1 != null and b2 != null:
				b1.plots = [B.GROW_TICKS, 700, 300, B.GROW_TICKS]
				b2.plots = [400, -1, 150, B.GROW_TICKS]
				b2.fert = 300
				Grid.inv_add(s.world.at(45, 37), "savskott", 30)
				s.buy_robot(44, 36)
				s.teach_robot(1, [{"k": "tend", "c": Vector2i(41, 33), "p": Vector2(42.5, 36.6)}, {"k": "feed", "c": Vector2i(45, 37), "p": Vector2(44.2, 37.5)}])
			s.store = {"plat": 60, "ved": 20, "savskott": 6}
			return s
		"skordare":
			# en skördare mellan två bäddar: skott in från ett lager, bark ut till samma lager
			var s = floor_phase()
			for u in ["robot", "lager", "savskott", "odling", "plantskola", "skordare"]:
				if not s.has_unlock(u):
					s.unlocks.append(u)
			s.player = Vector2(45.5, 38.5)
			s.store = {"plat": 400, "trad": 300, "motor": 40, "ved": 60, "stal": 60, "savskott": 12}
			s.build("floor", {"kind": "odling"}, 40, 33, 0, false)
			s.build("floor", {"kind": "odling"}, 47, 33, 0, false)
			s.build("floor", {"kind": "vatska", "vt": "skordare"}, 44, 34, 0, false)
			s.build("floor", {"kind": "lager"}, 44, 36, 0, false)
			s.build("floor", {"kind": "power", "ptype": "vind"}, 44, 30, 0, false)
			var hb1 = s.world.at(40, 33)
			var hb2 = s.world.at(47, 33)
			var hv = s.world.at(44, 34)
			if hb1 != null and hb2 != null and hv != null:
				hb1.plots = [B.GROW_TICKS, B.GROW_TICKS, 300, B.GROW_TICKS]
				hb2.plots = [B.GROW_TICKS, -1, -1, B.GROW_TICKS]
				hv.buf = {"savskott": 8}
			s.store = {"plat": 60, "ved": 20, "savskott": 6}
			return s
		"vedhuggare":
			# en lärling som fäller träd i en dunge och bär ved och skott till ett lager
			var s = floor_phase()
			for u in ["robot", "lager"]:
				if not s.has_unlock(u):
					s.unlocks.append(u)
			s.store = {"plat": 400, "trad": 300, "motor": 40}
			var spot = null
			for y in range(24, 70):
				for x in range(24, 70):
					if spot == null and s._robot_tree_ok(Vector2i(x, y)) and s.world.is_free(x - 1, y + 2, 3, 2) and Game.ground_error(x - 1, y + 2, 3, 2) == "":
						var near := 0
						for dy in range(-5, 6):
							for dx in range(-5, 6):
								near += 1 if s._robot_tree_ok(Vector2i(x + dx, y + dy)) else 0
						if near >= 4:
							spot = Vector2i(x, y)
			if spot != null:
				s.player = Vector2(spot.x + 2.5, spot.y + 4.0)
				s.build("floor", {"kind": "lager"}, spot.x, spot.y + 3, 0, false)
				s.buy_robot(spot.x + 1, spot.y + 2)
				s.teach_robot(1, [{"k": "chop", "c": spot, "p": Vector2(spot.x + 0.5, spot.y + 1.4), "n": 3}, {"k": "feed", "c": Vector2i(spot.x, spot.y + 3), "p": Vector2(spot.x + 1.5, spot.y + 3.5)}])
			s.store = {"plat": 60}
			return s
		"rorkorsning":
			# Vatten över näring. Varje bevattnare når sin egen bädd.
			var s = floor_phase()
			for i in 600:
				s.tick()
			for u in ["odling", "vatska", "fraktion"]:
				if not s.has_unlock(u):
					s.unlocks.append(u)
			var site = lake_site(s, 16, 10)
			if site == null:
				return s
			var o: Vector2i = site
			s.store = {"plat": 240, "stal": 60, "motor": 10, "trad": 60, "ved": 60}
			s.player = Vector2(o) + Vector2(8.5, 6.5)
			s.build("floor", {"kind":"power", "ptype":"vind"}, o.x + 3, o.y + 1, 0, false)
			for p in [["pump", 0, 0], ["ror", 1, 2], ["ror", 1, 3], ["ror", 1, 4], ["ror", 2, 4],
					["ror", 3, 4], ["ror", 4, 4], ["rorbro", 5, 4], ["rorbro", 7, 4], ["ror", 8, 4],
					["ror", 9, 4], ["ror", 10, 4], ["ror", 11, 4], ["post", 12, 4], ["tank", 6, 0],
					["ror", 6, 2], ["ror", 6, 3], ["ror", 6, 4], ["ror", 6, 5], ["ror", 6, 6], ["ror", 6, 7], ["post", 6, 8]]:
				s.build("floor", {"kind":"vatska", "vt":p[0]}, o.x + p[1], o.y + p[2], 0, false)
			for offset in [Vector2i(13, 3), Vector2i(2, 7)]:
				var pos: Vector2i = o + offset
				s.build("floor", {"kind":"odling"}, pos.x, pos.y, 0, false)
				var bed = s.world.at(pos.x, pos.y)
				bed.plots = [360, 240, 120, 0]
				bed.fert = 550
			var tank = s.world.at(o.x + 6, o.y)
			tank.fk = "naring"
			tank.fl = 320
			s.world.at(o.x, o.y).fk = "vatten"
			s.world.at(o.x, o.y).fl = 16
			for i in 120:
				s.tick()
			return s
		"rorbro":
			# Vatten över tryckkärlens band. Två slutna rörnät och en savledning på samma lilla yta.
			var s = floor_phase()
			for u in ["robot", "lager", "savskott", "odling", "plantskola", "vatska", "biokraft", "fraktion"]:
				if not s.has_unlock(u):
					s.unlocks.append(u)
			s.store = {"plat": 900, "trad": 300, "motor": 60, "stal": 300, "ved": 100, "kretskort": 40}
			var site = lake_site(s, 13, 8)
			if site == null:
				return s
			var o: Vector2i = site
			s.player = Vector2(o) + Vector2(6.5, 3.95)
			for p in [["pump", 0, 0], ["ror", 2, 1], ["ror", 3, 1], ["ror", 4, 1], ["tank", 5, 1],
					["rorbro", 7, 2], ["rorbro", 9, 2], ["post", 10, 2], ["extraktor", 0, 4],
					["ror", 2, 4], ["ror", 3, 4], ["destillator", 4, 4], ["ror", 6, 4], ["ror", 6, 5],
					["tank", 6, 6], ["tappverk", 7, 4]]:
				s.build("floor", {"kind": "vatska", "vt": p[0]}, o.x + p[1], o.y + p[2], 0, false)
			for p in [["vind", 2, 2], ["pole", 9, 0], ["biokraft", 4, 6]]:
				s.build("floor", {"kind": "power", "ptype": p[0]}, o.x + p[1], o.y + p[2], 0, false)
			s.build("floor", {"kind": "odling"}, o.x + 10, o.y + 3, 0, false)
			for y in [0, 7]:
				s.build("floor", {"kind": "lager"}, o.x + 8, o.y + y, 2, false)
			for y in [1, 2, 3, 6]:
				s.build("floor", {"kind": "belt"}, o.x + 8, o.y + y, 2, false)
			s.world.at(o.x + 8, o.y).inv = {"tryckkarl": 45}
			s.build("floor", {"kind": "lager"}, o.x, o.y + 7, 0, false)
			s.build("floor", {"kind": "belt"}, o.x, o.y + 6, 0, false)
			s.world.at(o.x, o.y + 7).inv = {"savbark": 160}
			s.world.at(o.x + 5, o.y + 1).fl = 180
			s.world.at(o.x + 5, o.y + 1).fk = "vatten"
			s.world.at(o.x + 6, o.y + 6).fl = 310
			s.world.at(o.x + 6, o.y + 6).fk = "biodrivmedel"
			s.world.at(o.x + 10, o.y + 3).plots = [800, 400, 200, -1]
			for i in 800:
				s.tick()
			s.store = {"plat": 80, "stal": 40, "motor": 12, "kretskort": 6, "trad": 12, "savbark": 24}
			return s
		"drivcell":
			# den enkla kedjan med ett tappverk: bark blir drivmedel, och tryckkärl blir drivceller som går på band till ett lager
			var dc := fluid_setup()
			var s = dc[0]
			if dc[1] != null:
				var o: Vector2i = dc[1]
				s.unlocks.append_array(["bil", "frostviken"])
				s.ice_idx = 2
				s.build("floor", {"kind": "vatska", "vt": "tappverk"}, o.x + 6, o.y + 6, 0, false)
				s.build("floor", {"kind": "belt"}, o.x + 8, o.y + 7, 1, false)
				s.build("floor", {"kind": "lager"}, o.x + 9, o.y + 7, 0, false)
				s.world.at(o.x, o.y + 5).buf = {"savbark": 600}
				s.world.at(o.x + 6, o.y + 6).buf = {"tryckkarl": 60}
				for i in 2400:
					s.tick()
			s.store = {"plat": 60, "stal": 20, "tryckkarl": 6}
			return s
		"fraktion":
			var fr := fraction_setup()
			var s = fr[0]
			if fr[1] != null:
				var o: Vector2i = fr[1]
				s.world.at(o.x, o.y + 3).buf = {"savbark": 600}
				s.world.at(o.x + 3, o.y + 5).fl = 330
				s.world.at(o.x + 10, o.y + 3).plots = [700, 300, 100, -1]
				s.world.at(o.x + 10, o.y + 3).fert = 400
				for i in 1800:
					s.tick()
			s.store = {"plat": 60, "stal": 20, "savbark": 12}
			return s
		"vatskor":
			# pumpen fyller tanken, posten vattnar en utarmad bädd, och bark blir biodrivmedel till kraftverket
			var fs := fluid_setup()
			var s = fs[0]
			if fs[1] != null:
				var o: Vector2i = fs[1]
				s.world.at(o.x, o.y + 5).buf = {"savbark": 400}
				var bed = s.world.at(o.x + 9, o.y + 2)
				bed.fert = 150
				bed.plots = [960, 500, 200, -1]
				for i in 1600:
					s.tick()
			s.store = {"plat": 60, "stal": 20, "savbark": 12}
			return s
		"lagernat":
			# tre lager: ett fullt vid garaget och två som önskar sig varor. Två lediga lärlingar bär emellan.
			var s = floor_phase()
			for u in ["robot", "lager", "bil"]:
				if not s.has_unlock(u):
					s.unlocks.append(u)
			s.player = Vector2(46.5, 30.5)
			s.store = {"plat": 400, "trad": 300, "motor": 40, "stal": 40}
			for x in [40, 46, 52]:
				s.build("floor", {"kind": "lager"}, x, 34, 0, false)
			var la = s.world.at(40, 34)
			if la != null:
				for it in ["plat", "trad", "motor", "stal"]:
					Grid.inv_add(la, it, 120)
			var lb = s.world.at(46, 34)
			if lb != null:
				Grid.inv_add(lb, "trad", 30)
				s.lager_want(46, 34, "plat", 60)
				s.lager_want(46, 34, "motor", 40)
			s.lager_want(52, 34, "stal", 40)
			s.lager_want(52, 34, "trad", 60)
			s.buy_robot(43, 32)
			s.buy_robot(49, 32)
			for i in 260:
				s.tick()
			s.store = {"plat": 60, "trad": 40}
			return s
		"mall":
			# en mall av en borr med band, stämplad en bit bort. Två lediga lärlingar bygger den ur ett lager.
			var s = floor_phase()
			for u in ["mall", "robot", "lager"]:
				if not s.has_unlock(u):
					s.unlocks.append(u)
			s.save_template(29, 9, 34, 10, B.t("Drill with belt"))
			var sp = stamp_spot(s, "t1", Vector2i(30, 30))
			if sp != null:
				s.store = {"plat": 200, "trad": 200, "motor": 20}
				s.player = Vector2(sp.x + 3.0, sp.y + 5.5)
				s.stamp("t1", sp.x, sp.y)
				for dx in [-3, 7]:
					for dy in [0, 1]:
						if s.world.is_free(sp.x + dx, sp.y + 3 + dy, 1, 1) and s.world.at(sp.x + dx, sp.y + 3) == null:
							s.build("floor", {"kind": "lager"}, sp.x + dx, sp.y + 3 + dy, 0, false)
				for e in s.world.entities:
					if e.kind == "sink" and e.role == "depot":
						Grid.inv_add(e, "plat", 60)
						Grid.inv_add(e, "trad", 40)
				s.buy_robot(sp.x + 1, sp.y + 4)
				s.buy_robot(sp.x + 4, sp.y + 4)
				for i in 20:
					s.tick()
			s.store = {"plat": 160, "trad": 90}
			return s
		"landare":
			# en hall med slutmonteringen, förseglad och utställd. Lager matar den med delarna och tar emot månlandarna.
			var s = floor_phase()
			s.store = {"plat": 400, "trad": 300, "stal": 100, "motor": 60, "kretskort": 40}
			landare_draft(s)
			var lid: String = s.seal(B.t("Lander hall")).module_id
			s.store = s.get_module(lid).versions[-1].card.cost.duplicate()
			s.store["plat"] = int(s.store.get("plat", 0)) + 200
			var lp := Vector2i(42, 29)
			s.place_copy(lid, lp.x, lp.y, 0, false)
			var feed := ["sondmodul", "navigator", "ram"]
			for k in 3:
				s.build("floor", {"kind": "lager"}, lp.x - 2, lp.y + k, 1, false)
				s.build("floor", {"kind": "belt"}, lp.x - 1, lp.y + k, 1, false)
				Grid.inv_add(s.world.at(lp.x - 2, lp.y + k), feed[k], B.LAGER_CAP)
			s.build("floor", {"kind": "belt"}, lp.x + 10, lp.y, 1, false)
			s.build("floor", {"kind": "belt"}, lp.x + 11, lp.y, 1, false)
			s.build("floor", {"kind": "lager"}, lp.x + 12, lp.y, 1, false)
			power_all(s)
			s.store = {"plat": 160, "trad": 90}
			s.player = Vector2(lp.x + 5.0, lp.y + 10.5)
			for i in B.TICKS_PER_MIN * 3:
				s.tick()
			return s
		"hall":
			# en hall med två motorcontainrar, förseglad och utställd. Lager matar den och tar emot motorerna.
			var s = floor_phase()
			hall_draft(s)
			var hid: String = s.seal("").module_id
			s.store = s.get_module(hid).versions[-1].card.cost.duplicate()
			s.store["plat"] = int(s.store.get("plat", 0)) + 200
			var hp := Vector2i(42, 29)
			s.place_copy(hid, hp.x, hp.y, 0, false)
			for k in 4:
				s.build("floor", {"kind": "lager"}, hp.x - 2, hp.y + k, 1, false)
				s.build("floor", {"kind": "belt"}, hp.x - 1, hp.y + k, 1, false)
				Grid.inv_add(s.world.at(hp.x - 2, hp.y + k), "metall" if k % 2 == 0 else "koppar", B.LAGER_CAP)
			for k in [1, 3]:
				s.build("floor", {"kind": "belt"}, hp.x + 10, hp.y + k, 1, false)
				s.build("floor", {"kind": "belt"}, hp.x + 11, hp.y + k, 1, false)
				s.build("floor", {"kind": "lager"}, hp.x + 12, hp.y + k, 1, false)
			power_all(s)
			s.store = {"plat": 160, "trad": 90}
			s.player = Vector2(hp.x + 5.0, hp.y + 10.5)
			for i in B.TICKS_PER_MIN * 2:
				s.tick()
			return s
		"bryt":
			var s = Game.new_game()
			s.player = Vector2(27.5, 12.6)
			s.set_mining(Vector2i(27, 11))
			return s
		"hugg":
			# gubben hugger ett stort träd i skogen, med en stubbe och ett halvhugget träd intill
			var s = Game.new_game()
			var found := []
			for y in range(-10, 40):
				for x in range(-190, -130):
					if found.size() < 3 and s.tree_at(x, y) == "big" and (found.is_empty() or (Vector2(x, y).distance_to(Vector2(found[0])) < 6.0 and Vector2(x, y).distance_to(Vector2(found[0])) > 1.5)):
						found.append(Vector2i(x, y))
			s.player = Vector2(found[0].x + 1.6, found[0].y + 1.4)
			s.store = {"ved": 8}
			if found.size() > 1:
				s.felled[found[1]] = 0
			s.chop_hits[found[0]] = 5
			s.set_mining(found[0])
			return s
		"stal":
			var s = bench_phase()
			s.unlocks.append_array(["kol", "smaltverk"])
			load_bench(s, false, steel_line())
			for e in s.bench.grid.entities:
				if e.kind == "source" and e.role == "hatch":
					e.stock = 40
			s.player = Vector2(12.5, 17.0)
			for i in B.TICKS_PER_MIN:
				s.tick()
			return s
		"produktion":
			# Både vätskor och fasta varor. Koppar finns, men når bara en av linjerna.
			var s = build("drivcell")
			s.remove_at("floor", 37, 22, false)
			for i in 36 * B.TPS:
				s.tick()
			s.player = Vector2(43.5, 18.3)
			return s
		"insyn":
			# Samma ritning. Den övre går som vanligt, den nedre saknar koppar.
			var s = floor_phase()
			s.remove_at("floor", 37, 22, false)
			for i in B.TICKS_PER_MIN:
				s.tick()
			s.player = Vector2(43.5, 18.3)
			return s
		"fel":
			# en fabrik där två saker har gått sönder: kopparbandet till den övre containern är brutet,
			# och en metallborr står på tomt fält
			var s = floor_phase()
			s.remove_at("floor", 35, 18, false)
			for e in s.world.entities:
				if e.kind == "drill" and e.x == 27 and e.y == 11:
					e["empty"] = true
			for i in 2 * B.TICKS_PER_MIN:
				s.tick()
			return s
		"is":
			# gubben har kört till isfältet långt norrut och bryter is
			var s = floor_phase()
			s.unlocks.append_array(["bil"])
			s.store = {"plat": 120, "trad": 60, "motor": 10, "is": 12}
			s.player = Vector2(B.ICE_FIELD.x + 0.5, B.ICE_FIELD.y + 9.6)
			s.set_mining(Vector2i(int(B.ICE_FIELD.x), int(B.ICE_FIELD.y) + 6))
			return s
		"rela":
			# en strömsatt utpost vid isfältet med fältrelä, vindsnurror, lager, lärlingar och några byggplatser,
			# medan gubben står hemma vid fabriken ~170 rutor söderut.
			var s = floor_phase()
			for u in ["bil", "lager", "robot", "mall", "rela"]:
				if not s.has_unlock(u):
					s.unlocks.append(u)
			var ix: int = int(B.ICE_FIELD.x)
			var iy: int = int(B.ICE_FIELD.y)
			s.store = {"plat": 400, "stal": 200, "kretskort": 120, "motor": 80, "trad": 400}
			s.build("floor", {"kind": "rela"}, ix + 4, iy + 9, 0, false)
			s.build("floor", {"kind": "power", "ptype": "vind"}, ix + 7, iy + 9, 0, false)
			s.build("floor", {"kind": "power", "ptype": "vind"}, ix + 15, iy + 9, 0, false)
			s.build("floor", {"kind": "power", "ptype": "pole"}, ix + 2, iy + 8, 0, false)
			s.build("floor", {"kind": "lager"}, ix + 1, iy + 10, 0, false)
			var lg = s.world.at(ix + 1, iy + 10)
			if lg != null:
				Grid.inv_add(lg, "plat", 120)
				Grid.inv_add(lg, "trad", 80)
				Grid.inv_add(lg, "motor", 20)
			s.player = Vector2(ix + 3.5, iy + 12.5)
			s.buy_robot(ix + 2, iy + 11)
			s.buy_robot(ix + 4, iy + 12)
			s.tick()
			# gubben åker hem till garaget – sedan läggs fjärr-byggplatser på isfältet!
			s.player = Vector2(36.0, 20.0)
			s.place_site({"kind": "drill"}, ix, iy + 2, 2)
			for dy in range(4, 10):
				s.place_site({"kind": "belt"}, ix + 1, iy + dy, 2)
			for i in 30:
				s.tick()
			s.store = {"plat": 140, "stal": 40, "kretskort": 20, "trad": 80, "motor": 12}
			return s
		"kol":
			var s = Game.new_game()
			s.player = Vector2(16.5, 7.2)
			s.set_mining(Vector2i(16, 4))
			return s
		"skar":
			# gubben bryter på avstånd med malmskäraren
			var s = Game.new_game()
			s.player = Vector2(27.5, 15.6)
			s.store = {"metall": 30}
			s.set_mining(Vector2i(27, 11))
			return s
		"motorstart", "motorfel", "motorstopp":
			# där en nybörjare står vid beställningen "Leverera 20 motorer": startpaketet plus en trådlinje.
			# "motorfel": en montering som får plåt och tråd men saknar band vid utkastet.
			var s = Game.new_game()
			s.unlocks.append_array(["drill", "montering", "recipe:motor", "splitter"])
			s.order_idx = 2
			s.store = {"plat": 60, "trad": 40, "metall": 20, "koppar": 20}
			s.player = Vector2(12.5, 17.0)
			line(s, [Vector2i(0, 3), Vector2i(1, 3)], "bench")
			line(s, [Vector2i(3, 3), Vector2i(8, 3)], "bench")
			for e in s.bench.grid.entities:
				if e.kind == "source" and e.role == "hatch":
					e.stock = 40
			if name == "motorstopp":
				# Genomspelningens felkoppling. Plåten fortsätter rakt fram
				# förbi bandet ned till monteringen. Ingen last förbrukas i väntan.
				for x in [5, 6]:
					s.remove_at("bench", x, 3, false)
				s.build("bench", {"kind": "machine", "mtype": "montering", "recipe": "motor"}, 5, 3, 1, false)
				s.build("bench", {"kind": "belt"}, 5, 2, 2, false)
				for e in s.bench.grid.entities:
					if e.kind == "source":
						e.stock = 0
				s.store = {"plat": 21, "trad": 36, "metall": 20, "koppar": 30}
			if name == "motorfel":
				for c in [Vector2i(5, 1), Vector2i(6, 1), Vector2i(7, 1), Vector2i(8, 1), Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3), Vector2i(8, 3)]:
					s.remove_at("bench", c.x, c.y, false)
				s.build("bench", {"kind": "machine", "mtype": "montering", "recipe": "motor"}, 5, 1, 1, false)
				s.build("bench", {"kind": "belt"}, 4, 3, 0, false)
				s.build("bench", {"kind": "belt"}, 4, 2, 1, false)
				for x in range(7, 9):
					s.build("bench", {"kind": "belt"}, x, 2, 1, false)
				for i in B.TICKS_PER_MIN:
					s.tick()
			return s
		"bank":
			var s = bench_phase()
			s.player = Vector2(12.5, 17.0)
			for i in B.TICKS_PER_MIN:
				s.tick()
			return s
	return Game.new_game()
