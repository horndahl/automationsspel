extends Node3D
## En förseglad kopia simuleras som ett produktionskort. Portarna och arbetsstegen
## kan mätas exakt. Placeringen av enskilda varor innanför väggarna återskapas här.

const Grid = preload("res://scripts/sim/grid.gd")
const GridView = preload("res://scripts/grid_view.gd")
const Shapes = preload("res://scripts/shapes.gd")
const B = preload("res://scripts/sim/balance.gd")

var part: Dictionary
var version: int
var grid: Grid
var _lab
var meter := Grid.PortMeter.new()
var view := GridView.new()
var _world: Grid
var _opened_at: int
var _box: Vector2i
var _feeds := []
var _rim := StandardMaterial3D.new()
var _shown_step := -1.0
var _last_state := ""
var _shortage: Label3D
var _inputs: Array

func _init(world: Grid, unit: Dictionary, design: Dictionary, ctx) -> void:
	_world = world
	_opened_at = world.transport_tick()
	part = unit
	version = unit.version
	_box = Grid.box_size(design.frame)
	grid = Grid.build_test_grid(design.frame, design.entities, design.ports, true)
	_lab = Grid.process_lab(grid)
	for e in grid.entities:
		if e.kind == "source":
			e.stock = floorf(maxf(0, unit.flow.inbuf.get(e.port_id, 0.0)) + 1e-9)
			_feeds.append([e, 0])
	world.meters[unit.id] = meter
	position = Vector3(unit.x + unit.w * 0.5, 0, unit.y + unit.h * 0.5)
	rotation.y = GridView.rot_y(unit.rot)
	view.setup(grid, ctx, false)
	view.hide_ports = true
	view.playback = true
	_inputs = design.card.inputs
	view.scale = Vector3.ONE * 0.5
	view.position = Vector3(-design.frame.x * 0.25, 0.22, -design.frame.y * 0.25)
	add_child(view)

func _ready() -> void:
	var box := _box
	var deck := Node3D.new()
	Shapes._plinth(deck, Shapes._mat(Color("142339")), Shapes._mat(Color("263745"), 0.0, 0.45, 0.24), box.x, box.y)
	var steel := Shapes._mat(Color("20334a"), 0.0, 0.36, 0.42)
	# Försänkta skarvar och fästpunkter på modulgolvet. Samma nät
	# och material för alla golvplåtar, oberoende av hallens storlek.
	var plate := Shapes._mat(Color("415266"), 0.0, 0.6, 0.28)
	var tile := Shapes._box(0.968, 0.014, 0.968)
	var bolt := Shapes._box(0.044, 0.012, 0.044)
	for z in box.y:
		for x in box.x:
			var middle := Vector3(x + 0.5 - box.x * 0.5, 0.222, z + 0.5 - box.y * 0.5)
			Shapes._part(deck, tile, plate, middle)
			Shapes._part(deck, bolt, steel, middle + Vector3(0.406, 0.009, 0.406))
			Shapes._part(deck, bolt, steel, middle - Vector3(0.406, -0.009, 0.406))
	_rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for dx in [-1, 1]:
		for dz in [-1, 1]:
			var corner := Vector3(dx * (box.x * 0.5 - 0.105), 0.32, dz * (box.y * 0.5 - 0.105))
			Shapes._part(deck, Shapes._box(0.21, 0.44, 0.21), steel, corner)
			Shapes._part(deck, Shapes._box(0.17, 0.06, 0.17), _rim, corner + Vector3.UP * 0.24)
	Shapes._bake(deck)
	add_child(deck)
	Shapes._part(self, GridView._ring_mesh(box.x - 0.12, box.y - 0.12, 0.055), _rim, Vector3.UP * 0.16)
	view.sync()
	_shortage = view._label("", Vector3.ZERO, 36, 0.006)
	_shortage.modulate = Color("ffbf58")
	_shortage.hide()
	add_child(_shortage)

## Visa bara verklig brist vid den inport som stoppar kopian.
## En hall kan ha flera inportar med samma vara.
func missing_input():
	if part.flow.status == "starve":
		for row in _inputs:
			if row.item == part.flow.reason and part.flow.inbuf.get(row.port, 0.0) < row.rate / B.TICKS_PER_MIN - Grid.FLOW_EPS:
				return row
	return null

func _show_shortage() -> void:
	var row = missing_input()
	_shortage.visible = row != null
	if row == null:
		return
	for feed in _feeds:
		var hatch: Dictionary = feed[0]
		if hatch.port_id == row.port:
			_shortage.position = view.position + Vector3(hatch.x + 0.5, 1.65, hatch.y + 0.5) * 0.5
			_shortage.text = B.t("Waiting for %s") % B.item_name(row.item).to_lower()
			return

func elapsed_ticks() -> int:
	return _world.transport_tick() - _opened_at

func detach() -> void:
	if _world.meters.get(part.id) == meter:
		_world.meters.erase(part.id)

func _exit_tree() -> void:
	detach()

func matches(e) -> bool:
	return is_same(e, part) and e.version == version and _world.meters.get(e.id) == meter

func advance(ctx) -> void:
	# Bara lyckade arbetssteg räknas, också när spänningen sjunker och
	# status fortfarande är "work" men vissa steg hoppas över.
	if meter.steps <= grid.transport_tick() + 1:
		return
	for feed in _feeds:
		var hatch: Dictionary = feed[0]
		var count: int = meter.received.get(hatch.port_id, 0)
		hatch.stock += count - feed[1]
		feed[1] = count
	grid.tick(ctx) # fristående testutlopp, ingen leverans till spelaren
	var elapsed := grid.transport_tick() + 1
	if _lab != null and elapsed % B.TPS == 0:
		_lab.process_second(elapsed)

func render(frac: float, paused: bool) -> void:
	var state: String = part.flow.status
	var working: bool = state == "work" and not paused
	var power: float = part.get("pw", 1.0)
	var pos := 0.0
	if working:
		pos = minf(1.0, (float(part.get("pacc", 0.0)) if power < 1.0 else 0.0) + frac * power)
	var t := maxf(_shown_step, meter.steps + pos)
	if state == "starve" or _last_state == "starve":
		_show_shortage()
	if _last_state == state and _shown_step == t and view.moving == working:
		return
	_rim.albedo_color = Color("ffe14a") if state == "noel" else GridView._status_color(state)
	view.moving = working
	view.animate(clampf((t - maxf(_shown_step, 0.0)) / B.TPS, 0.0, 0.1), clampf(t - meter.steps, 0.0, 1.0))
	_shown_step = t
	_last_state = state
