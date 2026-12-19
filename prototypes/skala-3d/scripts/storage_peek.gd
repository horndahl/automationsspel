extends Control
## En enda genomsläpplig yta. När pekaren rör sig över samma lager
## flyttar vi bara rutan. Bandens och lärlingarnas saldon följs i lästakt.
const B = preload("res://scripts/sim/balance.gd")
const D = preload("res://scripts/sim/distribution.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const WIDTH := 276
const SHOW_STOCK := 9
const SHOW_WANTS := 3
const BLUE := Color("a9c7dc")
const GOLD := Color("ffbf6a")
const GREEN := Color("b4de92")
const RULE := Color("334b60")

var hud
var depot
var stock := []
var needs := []
var _map := false
var _delay := 0.0
var _poll := 0.0
var _stamp := []
var _panel: StyleBoxFlat

func setup(ui) -> void:
	hud = ui
	name = "StoragePeek"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 45
	_panel = ui._flat(Color("0e1e2efa"), Color("4a677f"), 0, 0)
	_panel.set_corner_radius_all(9)
	_panel.shadow_size = 6
	_panel.shadow_color = Color(0, 0, 0, 0.34)
	_panel.shadow_offset = Vector2(0, 3)
	hide()
	ui.root.add_child(self)

func dismiss() -> void:
	if depot != null:
		depot = null
		hide()

func _under_pointer():
	var m = hud.main
	if hud.menu_visible() or m.preview != null or hud.confirm.visible:
		return null
	if hud.window_visible():
		var page = hud.delivery_page
		if hud.distribution_panel.visible and page != null and page.selector == null and page.hover > 0:
			return D.depot(m.s, page.hover)
		return null
	if m.hover == null or m.view != "floor" or m.tool.kind != "select" or m.teach != null or m.route_rec != null:
		return null
	if m.drag != null or m.mouse_down or m.mid_drag or hud.hint_panel.visible or hud.flow_id >= 0:
		return null
	var e = m.s.world.at(m.hover.x, m.hover.y)
	return e if e != null and e.kind == "sink" and e.role == "depot" else null

func refresh(dt: float) -> void:
	var e = _under_pointer()
	if e == null:
		dismiss()
		return
	if not is_same(e, depot) or _map != hud.distribution_panel.visible:
		hide()
		depot = e
		_map = hud.distribution_panel.visible
		_delay = 0.16
		_poll = 0.0
		_stamp.clear()
	if not visible:
		_delay -= dt
		if _delay > 0.0:
			return
		show()
		hud.inspector_panel.hide()
	_poll -= dt
	if _poll <= 0.0:
		_poll = 0.15
		_read()
	var pointer: Vector2 = hud.root.get_local_mouse_position()
	# Skärmbildsverktyget anger en världsruta utan att flytta systemets pekare.
	if not _map and hud.main.args.has("hover"):
		var cell: Vector2i = hud.main.hover
		pointer = hud.main.camera.unproject_position(Vector3(cell.x + 0.5, 1.37 if depot.has("hub") else 0.7, cell.y + 0.5))
	position = _place(pointer, hud.root.size)

func _place(pointer: Vector2, screen: Vector2) -> Vector2:
	var p := pointer - Vector2(size.x * 0.5, size.y + 14)
	if p.y < 8:
		p.y = pointer.y + 24
	return p.clamp(Vector2(8, 8), (screen - size - Vector2(8, 8)).max(Vector2(8, 8))).round()

func _read() -> void:
	var want: Dictionary = depot.get("want", {})
	var key := [hash(depot.inv), hash(want), hash(depot.get("urgent", [])), depot.get("title", "")]
	if key == _stamp:
		return
	_stamp = key
	stock.clear()
	needs.clear()
	# Behåll samma varuordning även när ett band matar ut varorna i tur och ordning.
	var met := []
	for it in B.ITEMS:
		var n: int = depot.inv.get(it, 0)
		if n > 0:
			stock.append(it)
		if want.has(it):
			if n < want[it]:
				needs.append(it)
			else:
				met.append(it)
	needs.append_array(met)
	var lines := _stock_rows() + mini(needs.size(), SHOW_WANTS)
	size = Vector2(WIDTH, 105 + lines * 24 + (0 if _map else 26))
	queue_redraw()

func _stock_rows() -> int:
	return stock.size() if stock.size() <= 2 else ceili(mini(stock.size(), SHOW_STOCK) / 3.0)

func _text(value: String, x: int, y: int, width: int, color: Color, px := 14, right := false) -> void:
	draw_string(get_theme_default_font(), Vector2(x, y), value, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, width, px, color)

func _icon(image: Texture2D, x: int, y: int, px := 22) -> void:
	draw_texture_rect(image, Rect2(x, y - 16, px, px), false)

func _heading(label: String, y: int, more: int, right: String) -> void:
	if more > 0:
		label += "  " + B.t("+%d more") % more
	_text(label, 13, y, 142, BLUE, 13)
	_text(right, 158, y, WIDTH - 171, BLUE, 13, true)

func _draw() -> void:
	if depot == null:
		return
	draw_style_box(_panel, Rect2(Vector2.ZERO, size))
	_icon(hud._research_icon("tool:central" if depot.has("hub") else "tool:lager"), 11, 23, 26)
	_text(D.title(depot), 43, 26, WIDTH - 55, Color.WHITE, 16)
	draw_line(Vector2(12, 39), Vector2(WIDTH - 12, 39), RULE)
	var capacity := B.t("%d / %d slots") % [Grid.inv_slots(depot), Grid.storage_slots(depot)]
	_heading(B.t("In storage"), 59, stock.size() - SHOW_STOCK, B.t("Empty") if stock.is_empty() else capacity)
	for i in mini(stock.size(), SHOW_STOCK):
		var it: String = stock[i]
		var compact := stock.size() > 2
		var x := 12 + (i % 3 * 86 if compact else 0)
		var y := 81 + (i / 3 if compact else i) * 24
		_icon(hud.item_icon(it), x, y)
		if compact:
			_text(str(depot.inv.get(it, 0)), x + 26, y, 55, Color.WHITE)
		else:
			_text(B.item_name(it), x + 28, y, 160, Color.WHITE)
			_text(str(depot.inv.get(it, 0)), 208, y, WIDTH - 221, Color.WHITE, 14, true)
	var base := 88 + _stock_rows() * 24
	draw_line(Vector2(12, base - 20), Vector2(WIDTH - 12, base - 20), RULE)
	_heading(B.t("Requests"), base, needs.size() - SHOW_WANTS, B.t("None") if needs.is_empty() else B.t("Stock / target"))
	for i in mini(needs.size(), SHOW_WANTS):
		var it: String = needs[i]
		var y := base + 22 + i * 24
		var n: int = depot.inv.get(it, 0)
		var target: int = depot.get("want", {}).get(it, 0)
		_icon(hud.item_icon(it), 12, y)
		_text(("★ " if D.priority(depot, it) else "") + B.item_name(it), 40, y, 132, Color.WHITE)
		_text("%d / %d" % [n, target], 170, y, WIDTH - 183, GOLD if n < target else GREEN, 14, true)
	if not _map:
		draw_line(Vector2(12, size.y - 33), Vector2(WIDTH - 12, size.y - 33), RULE)
		_text(B.t("Click for details"), 13, int(size.y) - 12, WIDTH - 30, GOLD, 13)
		draw_texture_rect(hud.ui_icon("hoger"), Rect2(WIDTH - 31, size.y - 26, 18, 18), false)
