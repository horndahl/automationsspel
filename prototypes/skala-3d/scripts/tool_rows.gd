extends RefCounted
## Lokala genvägar, oberoende av spelspråk, nätspel och ordningen i biblioteket.
## En plats är ett verktygs-id, en grupp (@) eller tom. Spara aldrig själva
## byggkommandot. Recept, filter och upplåsningar hämtas ur det aktuella spelet.

const PATH := "user://skala3d_verktyg.cfg"
const GROUPS := {
	"@belt": "Belts", "@split": "Sorting", "@power": "Power", "@store": "Storage",
	"@fluid": "Pipes", "@field": "Field", "@copy": "Designs", "@machine": "Machines", "@port": "Ports"
}
const BASIC := ["select", "belt", "bridge", "splitter", "sorter", "power:pole", "power:vind", "lager", "central", "rela"]
const DEFAULTS := {
	"floor": [
		["select", "@belt", "@split", "drill", "@power", "@store", "robot", "@fluid", "@field", "@copy"],
		BASIC,
		["select", "@belt", "vatska:ror", "vatska:pump", "vatska:tank", "vatska:raffinaderi", "vatska:laddare", "power:batteribank", "@field", "@copy"],
	],
	"bench": [
		["select", "@belt", "@split", "machine:press", "machine:dragverk", "machine:montering", "@machine", "machine:ugn", "inport", "outport"],
		["select", "belt", "bridge", "splitter", "sorter", "machine:smaltverk", "machine:slipverk", "machine:plantskola", "@port", "@machine"],
		["select", "@belt", "@split", "machine:plantskola", "@field", "@fluid", "@power", "@machine", "inport", "outport"],
	],
	"hall": [
		["select", "@belt", "@split", "@copy", "machine:slutmontering", "", "", "", "inport", "outport"],
		["select", "belt", "bridge", "splitter", "sorter", "@copy", "", "", "inport", "outport"],
		["select", "belt", "splitter", "", "", "", "", "", "", ""],
	],
}

var rows := {}
var active := {}
var last := {}
var dirty := false

static func key(tool: Dictionary, s) -> String:
	match tool.kind:
		"copy":
			var m = s.get_module(tool.module_id)
			# Två världar kan båda ha en m1 med helt olika innehåll.
			return "copy:" + tool.module_id + ":" + m.name if m != null else ""
		"power": return "power:" + tool.ptype
		"machine": return "machine:" + tool.mtype
		"vatska": return "vatska:" + tool.vt
	return tool.kind

static func group(tool: Dictionary) -> String:
	match tool.kind:
		"belt", "bridge": return "@belt"
		"splitter", "sorter": return "@split"
		"lager", "central", "matare": return "@store"
		"power": return "@power"
		"odling", "rela": return "@field"
		"vatska":
			match tool.vt:
				"laddare": return "@power"
				"skordare": return "@field"
			return "@fluid"
		"inport", "outport": return "@port"
		"machine": return "@machine"
		"copy": return "@copy"
	return ""

func _init() -> void:
	rows = DEFAULTS.duplicate(true)

## Nytt spel börjar med startverktygen. Behåll alla egna platser.
func start_game() -> void:
	last.clear()
	for view in rows:
		if index(view) != 0:
			switch(view, 0)

## Föredra den synliga raden om samma verktyg har flera genvägar.
## Sista platsen motsvarar tangenten 0.
func shortcut(view: String, id: String) -> Dictionary:
	var current := index(view)
	for i in rows[view].size():
		var row := posmod(current + i, rows[view].size())
		var slot: int = rows[view][row].find(id)
		if slot >= 0:
			return {"row": row, "key": (slot + 1) % 10}
	return {}

func read_file(path := PATH) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for view in DEFAULTS:
		var n = cfg.get_value(view, "active", 0)
		if n is int and n >= 0 and n < DEFAULTS[view].size():
			active[view] = n
		for i in DEFAULTS[view].size():
			var line = cfg.get_value(view, str(i), [])
			if line is Array and line.size() == 10 and line[0] == "select" and line.all(func(k): return k is String):
				rows[view][i] = line

func write_file(path := PATH) -> Error:
	var cfg := ConfigFile.new()
	for view in rows:
		cfg.set_value(view, "active", index(view))
		for i in rows[view].size():
			cfg.set_value(view, str(i), rows[view][i])
	dirty = false
	return cfg.save(path)

func index(view: String) -> int:
	return active.get(view, 0)

func switch(view: String, n: int) -> void:
	active[view] = posmod(n, rows[view].size())
	dirty = true

func assign(view: String, slot: int, id: String) -> void:
	if slot > 0 and slot < 10:
		rows[view][index(view)][slot] = id
		dirty = true

func reset(view: String, slot: int) -> void:
	assign(view, slot, DEFAULTS[view][index(view)][slot])

## En grupp kommer ihåg det senaste valet under spelet. Oupplåsta delar
## flyttar aldrig andra kort, och en låst del väljs inte framför en öppen.
func resolve(view: String, catalog: Array, s, selected: Dictionary, row := -1) -> Array:
	var entries := {}
	var groups := {}
	var current := key(selected, s)
	for p in catalog:
		var id := key(p.tool, s)
		entries[id] = p
		var g := group(p.tool)
		if g != "":
			if row == -1 and id == current:
				last[view + g] = current
			if not groups.has(g):
				groups[g] = []
			groups[g].append(p)
	var slots := []
	var line: Array = rows[view][index(view) if row == -1 else row]
	for id in line:
		var options: Array = groups.get(id, [])
		var choice: Dictionary = entries.get(id, {})
		var best := -1
		for p in options:
			var candidate := key(p.tool, s)
			var unlocked: bool = s.tool_unlocked(p.tool)
			# Ge företräde åt ett verktyg som inte redan har en egen plats.
			var rank := (2 if unlocked else 0) + (0 if candidate in line else 1)
			if rank > best:
				choice = p
				best = rank
			if unlocked and candidate == last.get(view + id):
				choice = p
				break
		slots.append({"id": id, "options": options, "choice": choice})
	return slots
