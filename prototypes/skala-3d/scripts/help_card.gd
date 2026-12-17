extends PanelContainer
## En gemensam hjälpruta utanför rullistorna. Lås med ett klick för att läsa i lugn och ro.
const B = preload("res://scripts/sim/balance.gd")
var heading := Label.new()
var body := Label.new()
var hint := Label.new()
var anchor: Button
var pinned := false
var topic := ""

func setup(hud) -> void:
	name = "HelpCard"
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", hud._flat(Color("0c1c2b"), Color("54748e"), 15, 12))
	var col: VBoxContainer = hud._column(7)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	heading.add_theme_color_override("font_color", Color("ffb24c"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 15)
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color("a6c4d9"))
	for label in [heading, body, hint]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(label)
	hud.root.add_child(self)
	dismiss()

func badge(caption: String, tip: String, key: String) -> Button:
	var b := Button.new()
	b.name = "HelpButton"
	b.text = "?"
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.accessibility_name = caption
	b.accessibility_description = tip
	b.custom_minimum_size = Vector2(26, 26)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_color_override("font_color", Color("bce6ff"))
	b.mouse_entered.connect(func():
		if not pinned:
			_open(b, caption, tip, key, false))
	b.mouse_exited.connect(func():
		if anchor == b and not pinned:
			dismiss())
	b.pressed.connect(func():
		if anchor == b and pinned:
			dismiss()
		else:
			_open(b, caption, tip, key, true))
	# Lagersaldon kan byta ut hela raden. Behåll hjälpen för samma lager.
	b.ready.connect(func():
		if pinned and topic == key and (not is_instance_valid(anchor) or not anchor.is_inside_tree()):
			anchor = b)
	return b

func _open(b: Button, caption: String, tip: String, key: String, lock: bool) -> void:
	anchor = b
	pinned = lock
	topic = key
	heading.text = caption
	body.text = tip
	hint.text = B.t("Close") + "  ·  Esc" if lock else B.t("Click ? to keep this open.")
	show()
	set_process(true)
	set_process_input(true)
	_position()

func dismiss() -> void:
	hide()
	anchor = null
	pinned = false
	set_process(false)
	set_process_input(false)

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		if pinned:
			get_viewport().set_input_as_handled()
		dismiss()
	elif ev is InputEventMouseButton and ev.pressed:
		if not is_instance_valid(anchor) or not anchor.get_global_rect().has_point(ev.position):
			dismiss()

func _process(_dt: float) -> void:
	if not is_instance_valid(anchor) or not anchor.is_visible_in_tree():
		dismiss()
		return
	_position()

func _position() -> void:
	var r := anchor.get_global_rect()
	var view := get_viewport_rect().size
	body.custom_minimum_size.x = minf(328.0, view.x - 56.0)
	reset_size()
	var row: Rect2 = anchor.get_parent().get_global_rect()
	var x := row.position.x - size.x - 24
	if x < 8:
		x = r.end.x + 12 if r.end.x + size.x + 20 <= view.x else r.position.x - size.x - 12
	position = Vector2(x, r.get_center().y - size.y / 2.0).clamp(Vector2(8, 8), view - size - Vector2(8, 8)).round()
