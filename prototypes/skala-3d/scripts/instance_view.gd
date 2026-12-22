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
var _light := OmniLight3D.new()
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
	var box := Grid.box_size(design.frame)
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
	Shapes._part(self, GridView.FactoryCase.tray(design), null, Vector3.ZERO).name = "Tray"
	_rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Shapes._part(self, GridView._ring_mesh(box.x, box.y, 0.058), _rim, Vector3.UP * 0.16).scale.y = 0.55
	_light.light_color = Color("ffc580")
	_light.omni_range = minf(6.0, maxf(box.x, box.y) * 0.67)
	_light.light_energy = 1.7
	_light.position = Vector3(0, 1.57, -box.y * 0.18)
	_light.hide()
	add_child(_light)

func _ready() -> void:
	view.sync()
	_shortage = view._label("", Vector3.ZERO, 36, 0.006)
	_shortage.modulate = Color("ffbf58")
	_shortage.hide()
	add_child(_shortage)

## Lyft av skalet utan att hålla kvar originalet om spelaren hinner
## byta ritning, riva eller stänga insynen medan locket är i rörelse.
func lift_cover(building: Node3D) -> void:
	var original := building.get_node_or_null("Inner/Body")
	if original == null:
		return
	var cover := original.duplicate(0) as Node3D
	add_child(cover)
	var motion := cover.create_tween().set_parallel()
	motion.tween_property(cover, "position", Vector3(0, 0.62, -0.75), 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for piece in cover.find_children("*", "MeshInstance3D", true, false):
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		motion.tween_property(piece, "transparency", 1.0, 0.175).set_delay(0.055)
	motion.chain().tween_callback(cover.queue_free)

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

func render(frac: float, paused: bool, selected := false) -> void:
	_light.visible = selected and part.flow.status != "noel"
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
