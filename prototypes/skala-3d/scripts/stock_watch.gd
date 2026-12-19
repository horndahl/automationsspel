extends HBoxContainer
## En lokal engångspåminnelse. Mäter vad som faktiskt ligger i ett lager.
## Den reserverar ingenting och ändrar aldrig band, behov eller nätspel.
const B = preload("res://scripts/sim/balance.gd")
const D = preload("res://scripts/sim/distribution.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const MotorPlan = preload("res://scripts/motor_plan.gd")

var hud
var jump: Button
var shortcut: Button
var bar: ProgressBar
var depot := {}
var item := ""
var target := 0
var notified := false
var _world := 0
var _last := -1

func setup(ui) -> void:
	hud = ui
	hide()
	var col: VBoxContainer = hud._column(2)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(col)
	jump = hud._button("", _show_depot)
	shortcut = hud._top("", "lager", _show_depot)
	shortcut.add_theme_font_size_override("font_size", 13)
	shortcut.add_theme_constant_override("icon_max_width", 21)
	jump.add_theme_font_size_override("font_size", 14)
	jump.add_theme_constant_override("icon_max_width", 23)
	jump.alignment = HORIZONTAL_ALIGNMENT_LEFT
	jump.clip_text = true
	col.add_child(jump)
	bar = hud._stock_bar(1)
	bar.custom_minimum_size.y = 4
	bar.add_theme_stylebox_override("fill", hud._flat(Color("9bca82"), Color.TRANSPARENT, 0, 0))
	col.add_child(bar)
	add_child(hud._top("", "stang", clear, B.t("Stop tracking this stock")))

func clear() -> void:
	depot = {}
	item = ""
	target = 0
	notified = false
	hide()

func start(d: Dictionary, it: String, n: int) -> void:
	depot = d
	item = it
	target = clampi(n, 1, Grid.storage_slots(d) * B.STACK)
	_world = hud.main.s.get_instance_id()
	_last = -1
	notified = false
	jump.icon = hud.item_icon(it)
	shortcut.icon = jump.icon
	bar.max_value = target
	show()
	refresh()

func refresh() -> void:
	if target == 0:
		return
	var s = hud.main.s
	if _world != s.get_instance_id():
		clear()
		return
	if not is_same(s.world.at(depot.x, depot.y), depot):
		clear()
		hud.push_message(B.t("Storage removed"))
		return
	var n := int(depot.inv.get(item, 0))
	if n == _last:
		return
	_last = n
	var ready := n >= target
	var name_text := B.item_name(item)
	bar.value = n
	jump.text = "%s   %d / %d   ·   %s" % [name_text, n, target, B.t("Target reached") if ready else B.t("Show storage")]
	jump.tooltip_text = D.title(depot) + "  ·  " + B.t("Show storage")
	shortcut.text = "%d/%d" % [n, target]
	shortcut.tooltip_text = name_text + "  ·  " + jump.tooltip_text
	for btn in [jump, shortcut]:
		btn.add_theme_color_override("font_color", Color("b4de92") if ready else Color("deebf6"))
	if ready and not notified:
		notified = true
		hud.push_message(B.t("%s has reached the target of %d × %s.") % [D.title(depot), target, name_text])

func _show_depot() -> void:
	refresh()
	if target > 0:
		hud.show_freight_stop(Vector2i(depot.x, depot.y))

func suggestion(d: Dictionary, it: String) -> int:
	if is_same(d, depot) and it == item:
		return target
	var n: int = d.inv.get(it, 0)
	for count in [d.get("fill_to", {}).get(it, 0), d.get("want", {}).get(it, 0)]:
		if count > n:
			return count
	var order = hud.main.s.current_order()
	if order != null and order.kind == "flow" and order.item == it:
		var buffer: int = MotorPlan.BUFFER if it == "motor" else order.amount * (order.minutes + 1)
		if buffer > n:
			return buffer
	return (n / B.STACK + 1) * B.STACK
