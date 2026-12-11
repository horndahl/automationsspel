extends CanvasLayer
## HUD: verktygsrad, ryggsäck, beställning, bänk/ritbord, bibliotek, granskare, meddelanden, hjälp och förhandsvisning.

const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")

var main # main.gd
var root: Control
var top_bar: HBoxContainer
var pack_label: RichTextLabel
var car_btn: Button
var truck_btn: Button
var order_label: RichTextLabel
var context_box: VBoxContainer
var context_panel: PanelContainer
var inspector: RichTextLabel
var inspector_panel: PanelContainer
var tools_box: HBoxContainer
var tools_panel: Control
var tools_info: Label
var msg_box: VBoxContainer
var help_panel: PanelContainer
var preview_panel: PanelContainer
var preview_label: RichTextLabel
var confirm: ConfirmationDialog
var name_edit: LineEdit
var messages := [] # {"text", "until", "error"}
var t_acc := 0.0
var context_key := ""
var sound_panel: PanelContainer

func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	add_child(root)
	_build_top()
	_build_pack()
	_build_order()
	_build_context()
	_build_inspector()
	_build_tools()
	_build_messages()
	_build_help()
	_build_preview()
	_build_bag()
	_build_research()
	_build_library()
	_build_robots()
	_build_log()
	_build_map()
	_build_minimap()
	_build_book()
	_build_net()
	_build_menu()
	confirm = ConfirmationDialog.new()
	confirm.cancel_button_text = B.t("Cancel")
	confirm.theme = root.theme
	confirm.confirmed.connect(func():
		if _confirm_cb.is_valid():
			_confirm_cb.call())
	add_child(confirm)
	refresh_all()

# ---------- utseendet: ett tema för alla knappar, fält och rutor ----------

const ACCENT := Color("e08a2c")
const DANGER := Color("ff7a6a")
const BUS_NAMES := {"Musik": "Music", "Effekter": "Effects", "Miljö": "Ambience"} # bussarna heter som i inställningsfilen
const DANGER_WORDS := ["Scrap", "Remove", "Remove all"]

static func _flat(bg: Color, border := Color(0, 0, 0, 0), mx := 10, my := 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(6)
	if border.a > 0.0:
		sb.set_border_width_all(1)
		sb.border_color = border
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	return sb

## Vanlig knapp: svag ram. Vald (verktyg, fart): orange ram och ton. Huvudknappar görs med _cta.
static func make_theme() -> Theme:
	var t := Theme.new()
	var line := Color(1, 1, 1, 0.16)
	for type in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, _flat(Color(1, 1, 1, 0.05), line))
		t.set_stylebox("hover", type, _flat(Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.34)))
		t.set_stylebox("pressed", type, _flat(Color(ACCENT, 0.3), ACCENT))
		t.set_stylebox("hover_pressed", type, _flat(Color(ACCENT, 0.4), ACCENT))
		t.set_stylebox("disabled", type, _flat(Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.07)))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, Color(0.93, 0.95, 1.0))
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, Color.WHITE)
		t.set_color("font_hover_pressed_color", type, Color.WHITE)
		t.set_color("font_focus_color", type, Color(0.93, 0.95, 1.0))
		t.set_color("font_disabled_color", type, Color(1, 1, 1, 0.38))
	t.set_stylebox("normal", "LineEdit", _flat(Color(0, 0, 0, 0.35), line, 8, 4))
	t.set_stylebox("focus", "LineEdit", _flat(Color(0, 0, 0, 0.35), ACCENT, 8, 4))
	t.set_stylebox("panel", "TooltipPanel", _flat(Color(0.04, 0.05, 0.07, 0.97), Color(1, 1, 1, 0.22), 10, 6))
	t.set_color("font_color", "TooltipLabel", Color(0.93, 0.95, 1.0))
	t.set_font_size("font_size", "TooltipLabel", 14)
	t.set_stylebox("panel", "PopupMenu", _flat(Color(0.07, 0.09, 0.12, 0.98), Color(1, 1, 1, 0.22), 6, 6))
	t.set_stylebox("hover", "PopupMenu", _flat(Color(ACCENT, 0.3)))
	t.set_stylebox("background", "ProgressBar", _flat(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("fill", "ProgressBar", _flat(Color("5cc489"), Color(0, 0, 0, 0), 0, 0))
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, _flat(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 3, 3))
		t.set_stylebox("grabber", type, _flat(Color(1, 1, 1, 0.25), Color(0, 0, 0, 0), 3, 3))
		t.set_stylebox("grabber_highlight", type, _flat(Color(1, 1, 1, 0.4), Color(0, 0, 0, 0), 3, 3))
		t.set_stylebox("grabber_pressed", type, _flat(Color(ACCENT, 0.8), Color(0, 0, 0, 0), 3, 3))
	return t

## En knapp som tar bort något: röd text och röd ram, så att den inte trycks av misstag.
func _danger(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _flat(Color(DANGER, 0.06), Color(DANGER, 0.45)))
	b.add_theme_stylebox_override("hover", _flat(Color(DANGER, 0.22), DANGER))
	b.add_theme_stylebox_override("pressed", _flat(Color(DANGER, 0.34), DANGER))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color("ffb0a6"))

# ---------- varuikoner i löpande text ----------

static var _bb_icons := {} # vara -> sökväg som [img] kan läsa
var _bb_keep := [] # håller ikonerna vid liv
var _bb_wait := 3

## Ikonerna ritas av grafikkortet och är klara först efter ett par bilder. Då kopieras de till bilder med
## en egen sökväg, så att de går att sätta in i löpande text. Tills dess, och utan fönster, visas färgrutor.
func _make_bb_icons() -> void:
	if _bb_wait < 0 or DisplayServer.get_name() == "headless":
		return
	if _bb_wait == 3:
		for it in B.ITEMS:
			item_icon(it)
	_bb_wait -= 1
	if _bb_wait >= 0:
		return
	for it in B.ITEMS:
		var img: Image = item_icon(it).get_image()
		if img == null or img.is_empty():
			continue
		img.resize(48, 48, Image.INTERPOLATE_LANCZOS)
		var tex := ImageTexture.create_from_image(img)
		var path := "res://_ikon/%s.png" % it
		tex.take_over_path(path)
		_bb_keep.append(tex)
		_bb_icons[it] = path

# ---------- byggstenar ----------

func _panel(color := Color(0.08, 0.1, 0.13, 0.86)) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	return p

func _rich(min_w := 300) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(min_w, 0)
	r.add_theme_font_size_override("normal_font_size", 15)
	r.add_theme_font_size_override("bold_font_size", 15)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static var _ui_icons := {}

## En liten vit ikon till menyraden, ritad med streck, rutor och prickar på ett rutnät om 24 × 24.
## Den ritas tre gånger så stor och krymps, så att kanterna blir mjuka.
static func ui_icon(name: String) -> ImageTexture:
	if _ui_icons.has(name):
		return _ui_icons[name]
	var k := 3.0
	var img := Image.create(72, 72, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var dot := func(c: Vector2, r: float, col := Color.WHITE):
		var cx := c.x * k
		var cy := c.y * k
		var rr := r * k
		for y in range(maxi(0, int(cy - rr)), mini(72, int(cy + rr) + 1)):
			for x in range(maxi(0, int(cx - rr)), mini(72, int(cx + rr) + 1)):
				if Vector2(x + 0.5 - cx, y + 0.5 - cy).length() <= rr:
					img.set_pixel(x, y, col)
	var box := func(x0: float, y0: float, x1: float, y1: float, col := Color.WHITE):
		img.fill_rect(Rect2i(int(x0 * k), int(y0 * k), int((x1 - x0) * k), int((y1 - y0) * k)), col)
	var line := func(pts: Array, w: float):
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var n := int(a.distance_to(b) * k) + 1
			for j in n + 1:
				dot.call(a.lerp(b, float(j) / n), w * 0.5)
	var ring := func(c: Vector2, r: float, w: float):
		for j in 120:
			dot.call(c + Vector2.from_angle(j * TAU / 120.0) * r, w * 0.5)
	var clear := Color(1, 1, 1, 0)
	match name:
		"meny":
			for y in [6.0, 11.0, 16.0]:
				box.call(4, y, 20, y + 2.4)
		"recept":
			box.call(2, 9, 8, 15)
			box.call(16, 9, 22, 15)
			line.call([Vector2(9.6, 12), Vector2(14.2, 12)], 1.6)
			line.call([Vector2(12.2, 9.8), Vector2(14.4, 12), Vector2(12.2, 14.2)], 1.6)
		"bibliotek":
			for c in [Vector2(4, 4), Vector2(13, 4), Vector2(4, 13), Vector2(13, 13)]:
				box.call(c.x, c.y, c.x + 7, c.y + 7)
		"larlingar":
			box.call(5, 8, 19, 19)
			box.call(8, 11, 10.6, 13.6, clear)
			box.call(13.4, 11, 16, 13.6, clear)
			line.call([Vector2(12, 8), Vector2(12, 4.5)], 1.6)
			dot.call(Vector2(12, 4), 1.7)
		"forskning":
			line.call([Vector2(8.5, 4), Vector2(15.5, 4)], 1.8)
			line.call([Vector2(10, 4), Vector2(10, 10), Vector2(5, 19.5), Vector2(19, 19.5), Vector2(14, 10), Vector2(14, 4)], 1.8)
			line.call([Vector2(7.6, 16), Vector2(16.4, 16)], 2.6)
		"karta":
			ring.call(Vector2(12, 9.5), 5.0, 2.2)
			line.call([Vector2(7.6, 12.2), Vector2(12, 21), Vector2(16.4, 12.2)], 2.0)
		"bil":
			box.call(2, 8, 14, 16)
			box.call(15, 11, 21.5, 16)
			line.call([Vector2(15.8, 11), Vector2(18.5, 8.6)], 1.6)
			dot.call(Vector2(6.5, 18), 2.6)
			dot.call(Vector2(17.5, 18), 2.6)
		"logg":
			for y in [7.0, 12.0, 17.0]:
				dot.call(Vector2(5, y), 1.4)
				box.call(8, y - 1.1, 20, y + 1.1)
		"hjalp":
			ring.call(Vector2(12, 12), 8.6, 2.0)
			line.call([Vector2(9.4, 9.6), Vector2(10.1, 7.7), Vector2(12, 6.9), Vector2(13.9, 7.7), Vector2(14.5, 9.5), Vector2(13.6, 11.2), Vector2(12, 12.4), Vector2(12, 14)], 1.8)
			dot.call(Vector2(12, 16.9), 1.25)
	img.resize(36, 36, Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(img)
	_ui_icons[name] = tex
	return tex

## En knapp i menyraden: ikon och text, med smalare marginaler så att raden får plats bredvid uppdragsrutan.
func _top(text: String, icon: String, cb: Callable, tip := "") -> Button:
	var b := _button(text, cb, tip)
	b.icon = ui_icon(icon)
	b.add_theme_constant_override("icon_max_width", 17)
	b.add_theme_constant_override("h_separation", 5)
	for stn in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb = b.get_theme_stylebox(stn)
		if sb is StyleBoxFlat:
			var s2: StyleBoxFlat = sb.duplicate()
			s2.content_margin_left = 7
			s2.content_margin_right = 8
			b.add_theme_stylebox_override(stn, s2)
	return b

func _button(text: String, cb: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		main.play("click", -14.0)
		cb.call())
	if DANGER_WORDS.any(func(w): return B.t(w) == text):
		_danger(b)
	return b

func _options(items: Array, current, cb: Callable) -> OptionButton:
	# items: [[värde, text], ...]
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	for i in items.size():
		o.add_item(items[i][1], i)
		if items[i][0] == current:
			o.select(i)
	o.item_selected.connect(func(i): cb.call(items[i][0]))
	return o

## Varans märke i löpande text: dess ikon, eller en färgad ruta innan ikonerna är ritade.
static func dot(it) -> String:
	if _bb_icons.has(it):
		return "[img=20x20]%s[/img]" % _bb_icons[it]
	return "[color=#%s]■[/color]" % B.item_color(it).to_html(false)

static func cost_bb(c: Dictionary) -> String:
	var parts := []
	for it in c:
		if c[it]:
			parts.append("%s%d" % [dot(it), c[it]])
	return " ".join(parts) if parts.size() > 0 else B.t("free")

func _build_top() -> void:
	var p := _panel()
	p.position = Vector2(16, 12)
	top_bar = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 6)
	p.add_child(top_bar)
	root.add_child(p)

func refresh_top() -> void:
	for c in top_bar.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "Skala 3D  "
	title.add_theme_font_size_override("font_size", 18)
	top_bar.add_child(title)
	top_bar.add_child(_top(B.t("Menu"), "meny", func(): show_menu(true), B.t("Esc: new game, load, save, settings, play together")))
	var pb := _button("▶" if main.paused else "❚❚", func(): main.toggle_pause(), B.t("Pause (space)"))
	top_bar.add_child(pb)
	for sp in [1, 2, 4]:
		var b := _button("×%d" % sp, func(): main.set_speed(sp))
		b.toggle_mode = true
		b.button_pressed = main.speed == sp and not main.paused
		top_bar.add_child(b)
	top_bar.add_child(_top(B.t("Recipes"), "recept", func(): show_book(not book_visible()), B.t("K: what leads to what")))
	top_bar.add_child(_top(B.t("Library"), "bibliotek", func(): show_library(not library_visible()), B.t("B: your containers, halls and templates")))
	robots_btn = _top(B.t("Apprentices"), "larlingar", func(): show_robots(not robots_visible()), B.t("L: what each apprentice is doing and where it is"))
	robots_btn.visible = false
	top_bar.add_child(robots_btn)
	research_btn = _top(_research_short(), "forskning", func(): show_research(not research_visible()), B.t("F: the research tree and the queue"))
	top_bar.add_child(research_btn)
	top_bar.add_child(_top(B.t("Map"), "karta", func(): show_map(not map_visible()), B.t("M: the whole world, with what has stopped")))
	top_bar.add_child(_top(B.t("Car"), "bil", func(): main.car_button(), B.t("Build a car, or get in and out of it (G)")))
	top_bar.add_child(_top(B.t("Log"), "logg", func(): show_log(not log_visible()), B.t("J: the messages that have faded away")))
	top_bar.add_child(_top(B.t("Help"), "hjalp", func(): show_help(not help_visible()), B.t("H: all keys")))

func _build_pack() -> void:
	var p := _panel()
	p.position = Vector2(16, 62)
	var v := VBoxContainer.new()
	pack_label = _rich(260)
	v.add_child(pack_label)
	var hb := HBoxContainer.new()
	# att förädla för hand bor i ryggsäcksfönstret (Q), tillsammans med allt annat som görs för hand
	hb.add_child(_button(B.t("Open (Q)"), func(): show_bag(not bag_visible()), B.t("Show everything in the backpack")))
	v.add_child(hb)
	car_btn = _button(B.t("Build car"), func(): main.car_button(), B.t("The car is almost three times as fast as you. G gets in and out."))
	car_btn.icon = Models.icons.model_icon("car", "car", 35.0, 44)
	car_btn.expand_icon = false
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color("c9701f")
	cs.set_corner_radius_all(6)
	cs.set_content_margin_all(6)
	car_btn.add_theme_stylebox_override("normal", cs)
	var ch := cs.duplicate()
	ch.bg_color = Color("e58a2f")
	car_btn.add_theme_stylebox_override("hover", ch)
	v.add_child(car_btn)
	truck_btn = _button(B.t("Build flatbed"), func(): main.act("buy_truck", []), B.t("The car becomes a truck with a flatbed for %d stacks. Load and unload at a storage, from the driver's seat.") % B.TRUCK_SLOTS)
	truck_btn.add_theme_stylebox_override("normal", cs)
	truck_btn.add_theme_stylebox_override("hover", ch)
	truck_btn.visible = false
	v.add_child(truck_btn)
	p.add_child(v)
	root.add_child(p)

var right_col: VBoxContainer
var order_open := false # uppdragstexterna utfällda
var order_btn: Button
var _order_init := false

## Takten mot en beställning. Kort: en rad och mätaren. Långt: som förut.
func _rate_text(rate: float, amount: int, hold: float, minutes: int, full: bool) -> String:
	if full:
		return B.t("At the loading dock: [b]%.0f/min[/b] of %d/min\n%s\nTime held: %.1f of %d min") % [rate, amount, _bar(rate / amount), hold / 1200.0, minutes]
	return B.t("[b]%.0f[/b] of %d/min · held %.1f of %d min\n%s") % [rate, amount, hold / 1200.0, minutes, _bar(rate / amount)]

func _build_order() -> void:
	right_col = VBoxContainer.new()
	right_col.anchor_left = 1.0
	right_col.anchor_right = 1.0
	right_col.offset_left = -396
	right_col.offset_right = -16
	right_col.offset_top = 12
	# skulle något ändå bli för brett växer kolumnen inåt, aldrig ut över skärmkanten
	right_col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_col.add_theme_constant_override("separation", 8)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right_col)
	var p := _panel()
	var ovb := VBoxContainer.new()
	ovb.add_theme_constant_override("separation", 6)
	order_label = _rich(356)
	ovb.add_child(order_label)
	# rutan visar bara vara, takt och mätare. Uppdragstexten fälls ut med ett klick.
	order_btn = _button("", func():
		order_open = not order_open
		_update_texts(), B.t("Show or hide the mission texts"))
	order_btn.add_theme_font_size_override("font_size", 13)
	order_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ovb.add_child(order_btn)
	# det som står still, i klartext. Ett klick öppnar kartan, där felen är utmärkta.
	trouble_btn = _button("", func(): show_map(true), B.t("Show on the map (M): what has stopped is marked in red and orange"))
	trouble_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	trouble_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	trouble_btn.custom_minimum_size = Vector2(356, 0)
	trouble_btn.add_theme_font_size_override("font_size", 14)
	trouble_btn.add_theme_color_override("font_color", Color("ffb347"))
	trouble_btn.visible = false
	ovb.add_child(trouble_btn)
	# skyltarna i världen: bara en symbol, också text, eller inga alls
	alert_btn = _button("", func():
		var gv = main.world_view
		gv.set_alert_mode(GridView.ALERT_MODES[(GridView.ALERT_MODES.find(gv.alert_mode) + 1) % GridView.ALERT_MODES.size()])
		_trouble_t = 0.0, B.t("Switch how stopped things are marked in the world: symbol, text or nothing"))
	alert_btn.add_theme_font_size_override("font_size", 13)
	alert_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	alert_btn.visible = false
	ovb.add_child(alert_btn)
	# kameran följer en lärling: ett klick (eller Esc, eller att gå) tar den tillbaka
	watch_btn = _cta("", func():
		if main.is_remote():
			main.stop_remote()
		else:
			main.stop_watch(), B.t("The camera returns to you"), true)
	watch_btn.anchor_left = 0.5
	watch_btn.anchor_right = 0.5
	watch_btn.offset_top = 70
	watch_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	watch_btn.visible = false
	root.add_child(watch_btn)
	p.add_child(ovb)
	right_col.add_child(p)

func _build_context() -> void:
	context_panel = _panel()
	context_box = VBoxContainer.new()
	context_box.add_theme_constant_override("separation", 6)
	context_box.custom_minimum_size = Vector2(356, 0)
	# panelen rullar när innehållet (till exempel ett långt bibliotek) inte får plats ovanför verktygsraden
	context_scroll = ScrollContainer.new()
	context_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	context_scroll.add_child(context_box)
	context_panel.add_child(context_scroll)
	right_col.add_child(context_panel)

var context_scroll: ScrollContainer

## För felsökning (--bredd): skriver ut det i högerkolumnen som är bredare än kolumnen.
func _wide(n: Control, depth: int) -> void:
	if n.get_combined_minimum_size().x > 381.0:
		var t = n.get("text")
		print("BRED ", "  ".repeat(depth), n.get_class(), " ", n.get_combined_minimum_size().x, " ", str(t).left(40) if t != null else "")
		for c in n.get_children():
			if c is Control:
				_wide(c, depth + 1)

func _fit_context() -> void:
	if main.args.has("bredd") and main.frame_n == 30:
		_wide(right_col, 0)
	var want: float = context_box.get_combined_minimum_size().y
	var avail: float = root.size.y - 176.0 - context_panel.global_position.y - 20.0
	context_scroll.custom_minimum_size = Vector2(372, minf(want, maxf(140.0, avail)))

func _build_inspector() -> void:
	inspector_panel = _panel(Color(0.08, 0.1, 0.13, 0.75))
	inspector_panel.anchor_top = 1.0
	inspector_panel.anchor_bottom = 1.0
	inspector_panel.offset_left = 16
	# ovanför verktygsraden, som kan vara lika bred som fönstret
	inspector_panel.offset_top = -162
	inspector_panel.offset_bottom = -162
	inspector_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	inspector = _rich(260)
	inspector_panel.add_child(inspector)
	root.add_child(inspector_panel)

## Verktygsraden krymps när den är bredare än fönstret, så att alla verktyg syns också sent i spelet.
func _fit_tools() -> void:
	await get_tree().process_frame
	if tools_panel == null or not is_instance_valid(tools_panel):
		return
	var avail: float = get_viewport().get_visible_rect().size.x - 12.0
	var w: float = tools_panel.size.x
	tools_panel.pivot_offset = Vector2(w / 2.0, tools_panel.size.y)
	var k := minf(1.0, avail / maxf(w, 1.0))
	tools_panel.scale = Vector2(k, k)

func _build_tools() -> void:
	var p := _panel()
	tools_panel = p
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_top = -150
	p.offset_bottom = -12
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var vb := VBoxContainer.new()
	tools_box = HBoxContainer.new()
	tools_box.add_theme_constant_override("separation", 5)
	vb.add_child(tools_box)
	tools_info = Label.new()
	tools_info.add_theme_font_size_override("font_size", 13)
	tools_info.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	tools_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tools_info)
	p.add_child(vb)
	root.add_child(p)

func _build_messages() -> void:
	msg_box = VBoxContainer.new()
	msg_box.anchor_left = 0.5
	msg_box.anchor_right = 0.5
	msg_box.anchor_top = 1.0
	msg_box.anchor_bottom = 1.0
	msg_box.offset_left = -380
	msg_box.offset_right = 380
	msg_box.offset_bottom = -168
	msg_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	msg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	msg_box.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(msg_box)

func _build_help() -> void:
	help_panel = _panel(Color(0.06, 0.08, 0.1, 0.94))
	help_panel.anchor_left = 0.5
	help_panel.anchor_right = 0.5
	help_panel.anchor_top = 0.3
	help_panel.anchor_bottom = 0.3
	help_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	help_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var t := _rich(600)
	t.add_theme_font_size_override("normal_font_size", 16)
	t.add_theme_font_size_override("bold_font_size", 16)
	t.text = B.t("[font_size=24][b]Skala 3D[/b][/font_size]\n") \
		+ B.t("A finished factory becomes a machine. What you build in the workbench is sealed into a container that you place in the world – and when you improve the original, every copy follows.\n\n") \
		+ B.t("[b]WASD[/b] walk · hold the [b]left mouse button[/b] on ore to mine, or on a tree to chop wood · [b]E[/b] enter the workbench\n") \
		+ B.t("[b]1–9, 0[/b] tools · [b]R[/b] rotate · [b]right-click[/b] demolish (hold and drag) · [b]wheel[/b] zoom\n") \
		+ B.t("[b]Z / X[/b] or the [b]middle button[/b] turns the camera · [b]N[/b] north up\n") \
		+ B.t("[b]Q[/b] backpack (make plate and wire by hand) · [b]F[/b] research · [b]M[/b] map · [b]G[/b] get in and out of the car\n") \
		+ B.t("In the car: [b]W[/b] throttle · [b]A / D[/b] steer · [b]S[/b] brake and reverse\n") \
		+ B.t("Power: place a wind turbine, a wood boiler or a coal plant and run power poles to drills and containers. Without power they stand still.\n") \
		+ B.t("[b]Tab[/b] drawing board (after the first sealing) · [b]I[/b] look inside a container · [b]space[/b] pause\n") \
		+ B.t("[b]B[/b] library · [b]L[/b] apprentices · [b]K[/b] recipes · [b]J[/b] earlier messages\n") \
		+ B.t("[b]Ctrl+Z[/b] puts back what you last demolished · [b]Shift+click[/b] lets an apprentice build\n") \
		+ B.t("The backpack holds %d of each item. The rest belongs in storages (researched), and builds are also paid from storages within reach.\n") % B.BAG_CAP \
		+ B.t("[b]Esc[/b] the main menu: new game, load, save, settings, play together\n\n") \
		+ B.t("Yellow arrows show which way belts and machines run while you have a build tool selected.\n\n") \
		+ B.t("[i]Click to begin. H shows the help again.[/i]")
	help_panel.add_child(t)
	root.add_child(help_panel)

# ---------- huvudmenyn ----------

var menu_layer: ColorRect
var menu_page: VBoxContainer
var menu_now := ""
var menu_buttons: VBoxContainer
var _confirm_cb := Callable()

func ask(text: String, ok_text: String, cb: Callable) -> void:
	confirm.dialog_text = text
	confirm.ok_button_text = ok_text
	_confirm_cb = cb
	confirm.popup_centered()

func _menu_button(text: String, cb: Callable, tip := "") -> Button:
	var b := _button(text, cb, tip)
	b.custom_minimum_size = Vector2(230, 40)
	b.add_theme_font_size_override("font_size", 18)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b

func _build_menu() -> void:
	menu_layer = ColorRect.new()
	menu_layer.color = Color(0.02, 0.03, 0.05, 0.62)
	menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.mouse_filter = Control.MOUSE_FILTER_STOP # klick går inte igenom till spelet
	var p := _panel(Color(0.06, 0.08, 0.1, 0.98))
	_center(p)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 22)
	menu_buttons = VBoxContainer.new()
	menu_buttons.add_theme_constant_override("separation", 6)
	hb.add_child(menu_buttons)
	menu_page = VBoxContainer.new()
	menu_page.custom_minimum_size = Vector2(460, 380)
	menu_page.add_theme_constant_override("separation", 8)
	hb.add_child(menu_page)
	p.add_child(hb)
	menu_layer.add_child(p)
	menu_layer.visible = false
	root.add_child(menu_layer)

func menu_visible() -> bool:
	return menu_layer != null and menu_layer.visible

func show_menu(v: bool, page := "") -> void:
	menu_layer.visible = v
	if v:
		show_bag(false)
		show_research(false)
		show_map(false)
		show_net(false)
		book_panel.visible = false
		_menu_page(page)
	else:
		get_viewport().gui_release_focus()

func _menu_page(page: String) -> void:
	menu_now = page
	for c in menu_buttons.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "Skala 3D"
	title.add_theme_font_size_override("font_size", 34)
	menu_buttons.add_child(title)
	menu_buttons.add_child(_small(B.t("The game stands still while the menu is open.") if not main.net.active else B.t("You are playing together: the game goes on.")))
	var items := [
		[B.t("Continue"), "", func(): show_menu(false), "Esc"],
		[B.t("New game"), "", func(): _menu_new(), ""],
		[B.t("Load game"), "ladda", func(): _menu_page("ladda"), ""],
		[B.t("Save game"), "spara", func(): _menu_page("spara"), ""],
		[B.t("Settings"), "installningar", func(): _menu_page("installningar"), B.t("Sound, picture and language")],
		[B.t("Play together"), "", func(): show_menu(false); show_net(true), "P"],
		[B.t("Help"), "", func(): show_menu(false); show_help(true), "H"],
		[B.t("Quit"), "", func(): main.quit_game(), B.t("The game is saved first")],
	]
	for it in items:
		var b := _menu_button(it[0], it[2], it[3])
		if it[1] != "" and it[1] == page:
			b.modulate = Color(1.0, 0.85, 0.5)
		menu_buttons.add_child(b)
	for c in menu_page.get_children():
		c.queue_free()
	match page:
		"ladda": _menu_load()
		"spara": _menu_save()
		"installningar": menu_page.add_child(_settings_box())
		_: _menu_front()

func _menu_front() -> void:
	var s = main.s
	menu_page.add_child(_h(B.t("The game in progress")))
	var mins := int(s.play_ms / 60000.0)
	var ord: String = B.t("all orders done") if s.order_idx >= B.ORDERS.size() else B.t("order %d of %d") % [s.order_idx + 1, B.ORDERS.size()]
	menu_page.add_child(_p(B.t("Play time %d h %02d min · %s\nIt saves by itself every ten seconds and when you close the game.") % [mins / 60, mins % 60, ord]))
	menu_page.add_child(_p(B.t("[color=#9aa7b5]Esc opens and closes the menu. New game and Load game first put away what you are playing now under Load game, so nothing is lost.[/color]")))

func _menu_new() -> void:
	ask(B.t("Start a new game?\nWhat you are playing now is put away under Load game."), B.t("New game"), func():
		main.new_game()
		show_menu(false))

func _when(unix: int) -> String:
	var bias: int = int(Time.get_time_zone_from_system().bias) * 60
	return Time.get_datetime_string_from_unix_time(unix + bias, true).left(16)

func _save_rows(with_load: bool) -> void:
	var saves: Array = main.list_saves()
	if saves.is_empty():
		menu_page.add_child(_p(B.t("[color=#9aa7b5]There are no saved games yet. Save one under Save game.[/color]")))
		return
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(460, 300)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for sv in saves:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = sv.name
		l.clip_text = true
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_small(_when(sv.time) + " "))
		var path: String = sv.path
		var nm: String = sv.name
		if with_load:
			row.add_child(_button(B.t("Load"), func():
				var r = main.load_save(path)
				if r != null:
					main.err(r)
				else:
					push_message(B.t("Loaded %s.") % nm)
					show_menu(false)))
		row.add_child(_button(B.t("Remove"), func():
			ask(B.t("Remove the save %s?\nIt cannot be brought back.") % nm, B.t("Remove"), func():
				main.delete_save(path)
				_menu_page(menu_now))))
		vb.add_child(row)
	sc.add_child(vb)
	menu_page.add_child(sc)

func _menu_load() -> void:
	menu_page.add_child(_h(B.t("Load game")))
	menu_page.add_child(_small(B.t("What you are playing now is put away here before another game is loaded.")))
	_save_rows(true)

func _menu_save() -> void:
	menu_page.add_child(_h(B.t("Save game")))
	menu_page.add_child(_small(B.t("A copy of the game as it is now. The same name overwrites the old one.")))
	var row := HBoxContainer.new()
	var ed := LineEdit.new()
	ed.text = B.t("Factory ") + main.stamp()
	ed.max_length = 60
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.select_all_on_focus = true
	row.add_child(ed)
	var do_save := func():
		var r = main.save_as(ed.text)
		if r != null:
			main.err(r)
		else:
			push_message(B.t("Saved %s.") % main.save_name(ed.text))
			_menu_page("spara")
	ed.text_submitted.connect(func(_t): do_save.call())
	row.add_child(_button(B.t("Save"), do_save))
	menu_page.add_child(row)
	_save_rows(false)

## Ljud och bild, på sidan Inställningar i menyn.
func _settings_box() -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.add_child(_h(B.t("Sound")))
	var au = main.audio
	for bus in au.BUSES:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = B.t(BUS_NAMES.get(bus, bus))
		l.custom_minimum_size = Vector2(80, 0)
		row.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = au.vol.get(bus, 0.7)
		sl.custom_minimum_size = Vector2(180, 0)
		sl.focus_mode = Control.FOCUS_NONE
		var b: String = bus
		sl.value_changed.connect(func(v): au.set_volume(b, v))
		row.add_child(sl)
		vb.add_child(row)
	var mute := CheckBox.new()
	mute.text = B.t("Turn off all sound")
	mute.button_pressed = au.muted
	mute.focus_mode = Control.FOCUS_NONE
	mute.toggled.connect(func(_on): au.toggle_mute())
	vb.add_child(mute)
	vb.add_child(_h(B.t("Picture")))
	var dygn := CheckBox.new()
	dygn.text = B.t("Day and night: the sun rises and sets")
	dygn.button_pressed = main.daylight.enabled
	dygn.focus_mode = Control.FOCUS_NONE
	dygn.toggled.connect(func(on): main.daylight.set_enabled(on))
	vb.add_child(dygn)
	vb.add_child(_h(B.t("Language")))
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 8)
	for l in B.LANG_NAMES:
		var code: String = l
		var lb := _button(B.LANG_NAMES[l], func(): main.set_language(code), "")
		if l == B.lang:
			lb.modulate = Color(1.0, 0.85, 0.5)
		lrow.add_child(lb)
	vb.add_child(lrow)
	return vb

func _build_preview() -> void:
	preview_panel = _panel(Color(0.06, 0.08, 0.1, 0.96))
	preview_panel.anchor_left = 0.5
	preview_panel.anchor_right = 0.5
	preview_panel.anchor_top = 0.35
	preview_panel.anchor_bottom = 0.35
	preview_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	preview_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	preview_label = _rich(520)
	vb.add_child(preview_label)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.add_child(_button(B.t("Update all"), func(): main.resolve_preview("update")))
	hb.add_child(_button(B.t("Fork (new module)"), func(): main.resolve_preview("fork")))
	hb.add_child(_button(B.t("Cancel"), func(): main.resolve_preview("cancel")))
	vb.add_child(hb)
	preview_panel.add_child(vb)
	preview_panel.visible = false
	root.add_child(preview_panel)

# ---------- ryggsäcken (Q) ----------

const Models = preload("res://scripts/models.gd")
var bag_panel: PanelContainer
var bag_slots := {} # vara -> {"panel", "count", "icon"}
var bag_groups := [] # {"label", "grid", "items"}: gruppens rubrik och rutnät, för att dölja tomma grupper
var bag_craft := {} # recept -> {"bar", "label"}
var bag_foot: Label
var _icons := {}

## Ikon för en vara (ritas av scripts/icons.gd).
func item_icon(it: String) -> Texture2D:
	return Models.icons.item_icon(it)

static func uses_of(it: String) -> Array:
	var out := []
	for rid in B.RECIPES:
		var r: Dictionary = B.RECIPES[rid]
		var nm: String = B.item_name(r.output).to_lower()
		if r.inputs.has(it) and not out.has(nm):
			out.append(nm)
	if it == "plat" or it == "trad":
		out.append(B.t("building machines, belts and containers"))
	return out

func _build_bag() -> void:
	bag_panel = _panel(Color(0.06, 0.08, 0.1, 0.99))
	bag_panel.anchor_left = 0.5
	bag_panel.anchor_right = 0.5
	bag_panel.anchor_top = 0.45
	bag_panel.anchor_bottom = 0.45
	bag_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bag_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = B.t("Backpack")
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button(B.t("Close (Q)"), func(): show_bag(false)))
	vb.add_child(head)
	for g in B.ITEM_GROUPS:
		var gl := Label.new()
		gl.text = B.t(g[0]).to_upper()
		gl.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72))
		gl.add_theme_font_size_override("font_size", 13)
		vb.add_child(gl)
		var grid := GridContainer.new()
		grid.columns = 7
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		bag_groups.append({"label": gl, "grid": grid, "items": g[1]})
		for it in g[1]:
			var item: String = it
			var slot := _panel(Color(0.14, 0.17, 0.21, 1.0))
			slot.custom_minimum_size = Vector2(96, 112)
			var u := uses_of(it)
			slot.tooltip_text = B.item_name(it) + ((B.t("\nUsed for: ") + ", ".join(u)) if u.size() > 0 else B.t("\nDelivered to Norrsken Rymdteknik"))
			if B.HAND_RECIPES.has(it):
				# klick på varan förädlar den för hand, när upplåsningen finns
				slot.tooltip_text += B.t("\nClick: put 5 in the by-hand queue.")
				slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				slot.gui_input.connect(func(ev):
					if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
						if main.s.hand_unlocked(item):
							main.play("click", -14.0)
							main.act("queue_craft", [item, 5])
							_update_bag())
			var sv := VBoxContainer.new()
			sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sv.add_theme_constant_override("separation", 0)
			var icon := TextureRect.new()
			icon.texture = item_icon(it)
			icon.custom_minimum_size = Vector2(72, 72)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sv.add_child(icon)
			var nl := Label.new()
			nl.text = B.item_name(it)
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.add_theme_font_size_override("font_size", 12)
			nl.add_theme_color_override("font_color", B.item_color(it).lightened(0.25))
			sv.add_child(nl)
			var cl := Label.new()
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cl.add_theme_font_size_override("font_size", 17)
			sv.add_child(cl)
			slot.add_child(sv)
			grid.add_child(slot)
			bag_slots[it] = {"panel": slot, "count": cl, "icon": icon}
		vb.add_child(grid)
	var cl2 := Label.new()
	cl2.text = B.t("MAKE BY HAND")
	cl2.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72))
	cl2.add_theme_font_size_override("font_size", 13)
	vb.add_child(cl2)
	var cg := GridContainer.new()
	cg.columns = 2
	cg.add_theme_constant_override("h_separation", 22)
	cg.add_theme_constant_override("v_separation", 4)
	for r0 in B.HAND_RECIPES:
		var rd: Dictionary = B.RECIPES[r0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var rr: HBoxContainer = Models.icons.recipe_row(r0, 28, 14)
		rr.custom_minimum_size = Vector2(196, 0)
		row.add_child(rr)
		var tip := B.t("%s: %s gives %d in %d s") % [B.item_name(r0), recipe_text(r0), rd.count, rd.seconds]
		row.add_child(_button("+5", func(): main.act("queue_craft", [r0, 5]), tip))
		row.add_child(_button(B.t("Max"), func(): main.act("queue_craft", [r0, 9999]), tip))
		var stop: Button = _button("×", func(): main.act("clear_craft", [r0]), B.t("Cancel: empty the queue for %s. No material is lost.") % B.item_name(r0).to_lower())
		stop.disabled = true
		row.add_child(stop)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(64, 14)
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var ql := Label.new()
		ql.custom_minimum_size = Vector2(62, 0)
		ql.add_theme_font_size_override("font_size", 13)
		row.add_child(ql)
		cg.add_child(row)
		bag_craft[r0] = {"bar": bar, "label": ql, "row": row, "stop": stop}
	vb.add_child(cg)
	bag_foot = Label.new()
	bag_foot.add_theme_color_override("font_color", Color(0.6, 0.63, 0.68))
	bag_foot.add_theme_font_size_override("font_size", 13)
	vb.add_child(bag_foot)
	bag_panel.add_child(vb)
	bag_panel.visible = false
	root.add_child(bag_panel)

## Ett fönster åt gången: det som öppnas stänger de andra, så att inget hamnar ovanpå något annat.
func _close_others(keep: Control) -> void:
	for p in [bag_panel, research_panel, lib_panel, rob_panel, log_panel, map_panel, book_panel, net_panel, help_panel]:
		if p == null or p == keep or not p.visible:
			continue
		p.visible = false
		if p == net_panel:
			get_viewport().gui_release_focus() # annars tror spelet att man fortfarande skriver
		elif p == log_panel:
			msg_box.visible = true

## Fönstret som är öppet, eller "".
func open_window() -> String:
	var names := {"ryggsäck": bag_panel, "forskning": research_panel, "bibliotek": lib_panel, "lärlingar": rob_panel, "logg": log_panel, "karta": map_panel, "recept": book_panel, "nät": net_panel, "hjälp": help_panel}
	var out := []
	for k in names:
		if names[k] != null and names[k].visible:
			out.append(k)
	return ",".join(out)

func show_bag(v: bool) -> void:
	bag_panel.visible = v
	if v:
		_close_others(bag_panel)
		_update_bag()
	main.play("click", -12.0)

func bag_visible() -> bool:
	return bag_panel.visible

func _update_bag() -> void:
	var s = main.s
	for it in bag_slots:
		var n: int = int(s.store.get(it, 0))
		var sl: Dictionary = bag_slots[it]
		sl.count.text = str(n)
		sl.count.add_theme_color_override("font_color", Color(1.0, 0.72, 0.4) if n >= B.BAG_CAP else Color(1, 1, 1))
		# bara det man har (eller just förädlar) visas: färre symboler att leta bland
		sl.panel.visible = n > 0 or int(s.craft.get(it, 0)) > 0
		sl.panel.modulate = Color(1, 1, 1, 1) if n > 0 else Color(1, 1, 1, 0.38)
	for grp in bag_groups:
		var has_any: bool = grp.items.any(func(it2): return int(s.store.get(it2, 0)) > 0 or int(s.craft.get(it2, 0)) > 0)
		grp.label.visible = has_any
		grp.grid.visible = has_any
	var active := ""
	for k in s.HAND_RECIPES:
		if int(s.craft.get(k, 0)) > 0:
			active = k
			break
	for k in bag_craft:
		bag_craft[k].row.visible = s.hand_unlocked(k)
		var q: int = int(s.craft.get(k, 0))
		bag_craft[k].bar.value = float(s.craft_prog) / float(s.craft_ticks(k)) if k == active else 0.0
		bag_craft[k].label.text = (B.t("%d left") % (q * int(B.RECIPES[k].count))) if q > 0 else ""
		bag_craft[k].stop.disabled = q <= 0
	bag_foot.text = B.t("Holds %d of each item (yellow = full): put the rest in storage · builds are also paid from storages within reach · ") % B.BAG_CAP
	bag_foot.text += B.t("Mined by hand: %d ore · plate and wire pay for builds · new hand recipes come when the machine or recipe is unlocked · Q opens and closes") % s.mined_total

# ---------- forskning (F) ----------

var research_panel: PanelContainer
var research_box: VBoxContainer
var research_key := ""
var research_bar: ProgressBar
var research_paid_label: RichTextLabel

func _center(p: PanelContainer, top := 0.45) -> void:
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = top
	p.anchor_bottom = top
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH

func _build_research() -> void:
	research_panel = _panel(Color(0.06, 0.08, 0.1, 0.99))
	_center(research_panel, 0.5)
	research_box = VBoxContainer.new()
	research_box.add_theme_constant_override("separation", 10)
	research_panel.add_child(research_box)
	research_panel.visible = false
	root.add_child(research_panel)

# ---------- lärlingsfönstret: vad var och en gör och var den är ----------

var rob_panel: PanelContainer
var rob_box: VBoxContainer
var rob_head: RichTextLabel
var rob_rows := {} # id -> texten på raden
var rob_key := "-"
var rob_t := 0.0
var robots_btn: Button
var watch_btn: Button

func _build_robots() -> void:
	rob_panel = _panel(Color(0.06, 0.08, 0.1, 0.99))
	_center(rob_panel, 0.5)
	rob_box = VBoxContainer.new()
	rob_box.add_theme_constant_override("separation", 8)
	rob_panel.add_child(rob_box)
	rob_panel.visible = false
	root.add_child(rob_panel)

func show_robots(v: bool) -> void:
	rob_panel.visible = v
	if v:
		_close_others(rob_panel)
		rob_key = "-"
		rob_t = 0.0
		_update_robots_window(0.0)

func robots_visible() -> bool:
	return rob_panel != null and rob_panel.visible

## En rad per lärling, de med problem först: {id, name, chore, doing, carry, where, bad, free}.
## `states` är texterna för lärlingens tillstånd, `from` platsen avståndet räknas från.
static func robot_rows(s, from: Vector2, states: Dictionary) -> Array:
	var out := []
	for r in s.robots:
		var ch = s.chore_by_id(r.chore) if r.chore != "" else null
		var bad: bool = r.state in ["empty", "nolager", "nomat"]
		var doing: String = B.t(states.get(r.state, str(r.state)))
		if ch == null and r.state == "idle":
			doing = B.t("idle, waiting for a build site") if s.sites.is_empty() else B.t("idle, on its way to a build site")
		elif ch == null and r.state == "nomat":
			doing = B.t("waiting: the storages don't have everything for the build")
		var parts := []
		var carry: Dictionary = r.get("carry", {})
		for it in carry:
			if int(carry[it]) > 0:
				parts.append("%d %s" % [int(carry[it]), B.item_name(it).to_lower()])
		var where: String = Game.trouble_where([{"x": r.x, "y": r.y}], from)
		out.append({"id": int(r.id), "name": B.t("Apprentice %d") % int(r.id), "chore": B.tname(ch.name) if ch != null else B.t("No chore (builds build sites)"),
			"doing": doing, "carry": ", ".join(parts), "where": where if where != "" else B.t("right here"), "bad": bad, "free": ch == null})
	out.sort_custom(func(a, b): return a.id < b.id if a.bad == b.bad else a.bad)
	return out

static func robot_row_text(row: Dictionary) -> String:
	var t := "[b]%s[/b]  ·  %s\n" % [row.name, row.chore]
	t += ("[color=#ff9a7a][b]%s[/b][/color]" if row.bad else "[color=#cfe8ff]%s[/color]") % row.doing
	if row.carry != "":
		t += B.t("  ·  carrying %s") % row.carry
	return t + B.t("  ·  [color=#aaaaaa]%s[/color]") % row.where

func _update_robots_window(dt: float) -> void:
	rob_t -= dt
	if rob_t > 0.0:
		return
	rob_t = 0.4
	var s = main.s
	var rows := robot_rows(s, s.player, main.ROBOT_STATE)
	var key := str(rows.map(func(r): return r.id)) + str(main.selected_robot)
	var bad: int = rows.filter(func(r): return r.bad).size()
	var free: int = rows.filter(func(r): return r.free).size()
	var head := B.t("%d %s  ·  %d without a chore  ·  %s") % [rows.size(), B.t("apprentice") if rows.size() == 1 else B.t("apprentices"), free,
		B.t("[color=#ff9a7a]%d in trouble[/color]") % bad if bad > 0 else B.t("[color=#8fe0a0]none in trouble[/color]")]
	if key != rob_key:
		rob_key = key
		rob_rows = {}
		for c in rob_box.get_children():
			c.queue_free()
		var top := HBoxContainer.new()
		top.add_child(_h(B.t("Apprentices")))
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(gap)
		top.add_child(_button(B.t("Close (L)"), func(): show_robots(false)))
		rob_box.add_child(top)
		rob_head = _rich(620)
		rob_box.add_child(rob_head)
		if rows.is_empty():
			rob_box.add_child(_p(B.t("[color=#aaaaaa]You have no apprentices yet. Place one from the toolbar.[/color]")))
		var vp: Vector2 = root.get_viewport_rect().size if root.is_inside_tree() else Vector2(1600, 900)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(650, minf(rows.size() * 62.0, clampf(vp.y - 260.0, 240.0, 620.0)))
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 4)
		for row in rows:
			var id: int = row.id
			var card := _panel(Color(1, 1, 1, 0.1 if id == main.selected_robot else 0.04))
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			var txt := _rich(500)
			txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(txt)
			var go := _cta(B.t("Show"), func(): main.watch(id), B.t("The camera goes to the apprentice and follows it. Walk or press Esc to come back."), true)
			go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(go)
			card.add_child(hb)
			list.add_child(card)
			rob_rows[id] = txt
		scroll.add_child(list)
		rob_box.add_child(scroll)
		var foot := _small(B.t("Show: the camera goes to the apprentice and follows it, and the apprentice is selected so that you can change its chore. Walk or press Esc and the camera comes back."))
		foot.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
		foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		foot.custom_minimum_size = Vector2(620, 0)
		rob_box.add_child(foot)
	if rob_head.text != head:
		rob_head.text = head
	for row in rows:
		var t := robot_row_text(row)
		if rob_rows.has(row.id) and rob_rows[row.id].text != t:
			rob_rows[row.id].text = t

func _update_watch() -> void:
	var s = main.s
	robots_btn.visible = s.has_unlock("robot")
	if main.is_remote():
		watch_btn.visible = true
		var rc: Vector2 = main.remote_cam
		var rx := floori(rc.x)
		var ry := floori(rc.y)
		var t: String
		if s.in_relay(rx, ry):
			t = B.t("Remote view · WASD pan · back to me (Esc)")
		elif s.relay_dark_covering(rx, ry) != null:
			t = B.t("Remote view · relay has no power · back to me (Esc)")
		else:
			t = B.t("Remote view · outside relay coverage · back to me (Esc)")
		if watch_btn.text != t:
			watch_btn.text = t
		return
	var on: bool = main.watch_robot >= 0
	watch_btn.visible = on
	if on:
		var t := B.t("Following apprentice %d · back to me (Esc)") % main.watch_robot
		if watch_btn.text != t:
			watch_btn.text = t

# ---------- biblioteksfönstret: containrar, hallar och mallar i ett rutnät ----------

var lib_panel: PanelContainer
var lib_box: VBoxContainer
var lib_tab := "alla"
var lib_key := "-"
const LIB_TABS := [["alla", "All"], ["container", "Containers"], ["hall", "Halls"], ["mall", "Templates"]]

func _build_library() -> void:
	lib_panel = _panel(Color(0.06, 0.08, 0.1, 0.99))
	_center(lib_panel, 0.5)
	lib_box = VBoxContainer.new()
	lib_box.add_theme_constant_override("separation", 10)
	lib_panel.add_child(lib_box)
	lib_panel.visible = false
	root.add_child(lib_panel)

func show_library(v: bool) -> void:
	lib_panel.visible = v
	if v:
		_close_others(lib_panel)
		lib_key = "-"
		_update_library()

func library_visible() -> bool:
	return lib_panel != null and lib_panel.visible

## Det som ska visas under fliken: [["modul", m] eller ["mall", m], ...].
static func library_entries(s, tab: String) -> Array:
	var out := []
	for m in s.library:
		var hall: bool = int(m.versions[-1].get("level", 1)) >= 2
		if tab == "alla" or (tab == "hall" and hall) or (tab == "container" and not hall):
			out.append(["modul", m])
	if tab == "alla" or tab == "mall":
		for m in s.templates:
			out.append(["mall", m])
	return out

func _update_library() -> void:
	var s = main.s
	var vp: Vector2 = root.get_viewport_rect().size if root.is_inside_tree() else Vector2(1600, 900)
	var key := "%s|%s|%d|%d|%d|%s|%s|%d|%d" % [lib_tab, str(s.library.map(func(m): return [m.id, m.name, m.versions.size()])), s.templates.size(), s.free_copies,
		s.world.entities.filter(func(e): return e.kind == "instance").size(), main.view, str(main.tool.get("tid", "")) + str(main.tool.get("module_id", "")), s.unlocks.size(), int(vp.x)]
	if key == lib_key:
		return
	lib_key = key
	for c in lib_box.get_children():
		c.queue_free()
	var cols := 3 if vp.x >= 1240.0 else 2
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var hl := _h(B.t("Library"))
	head.add_child(hl)
	for tb0 in LIB_TABS:
		var tb := [tb0[0], B.t(tb0[1])]
		var id: String = tb[0]
		var n: int = library_entries(s, id).size()
		if id == "mall" and not s.has_unlock("mall"):
			continue
		var b := _cta("%s (%d)" % [tb[1], n], func():
			lib_tab = id
			_update_library(), "", lib_tab == id)
		head.add_child(b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	if s.has_unlock("mall") and main.view == "floor":
		head.add_child(_cta(B.t("New template: mark area"), func():
			show_library(false)
			main.set_tool({"kind": "mall"}), B.t("Drag over what you want to save as a template")))
	head.add_child(_button(B.t("Close (B)"), func(): show_library(false)))
	lib_box.add_child(head)
	var info := _small(B.t("Place: you build it yourself from the backpack and nearby storages. Apprentice builds: you lay a build site, and an idle apprentice fetches the material from the storages. Shift+click does the same with what you hold in your hand. A template is always stamped as build sites."))
	info.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(cols * 372, 0)
	lib_box.add_child(info)
	var entries := library_entries(s, lib_tab)
	if entries.is_empty():
		lib_box.add_child(_p(B.t("[color=#aaaaaa]Nothing here yet. Seal a bench to get a container, and mark an area in the world to get a template.[/color]")))
		return
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rows: int = ceili(entries.size() / float(cols))
	scroll.custom_minimum_size = Vector2(cols * 372 + 16, minf(rows * 215.0, clampf(vp.y - 250.0, 300.0, 640.0)))
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 0)
	for en in entries:
		var card: Control = _library_card(en[1], true) if en[0] == "modul" else _template_card(en[1], true)
		card.custom_minimum_size = Vector2(364, 0)
		card.size_flags_vertical = Control.SIZE_FILL
		grid.add_child(card)
	scroll.add_child(grid)
	lib_box.add_child(scroll)

func show_research(v: bool) -> void:
	research_panel.visible = v
	if v:
		_close_others(research_panel)
		research_key = ""
		_update_research()

func research_visible() -> bool:
	return research_panel.visible

func _paid_text(r: Dictionary) -> String:
	var s = main.s
	var parts := []
	for it in r.cost:
		parts.append("%s %d/%d" % [dot(it), int(s.research_paid.get(it, 0)), int(r.cost[it])])
	return "  ".join(parts)

var research_sel := "" # projektet som visas i rutan under trädet
const RES_W := 110.0
const RES_H := 94.0
const RES_GX := 6.0
const RES_GY := 22.0

var research_btn: Button
var _research_btn_t := 0.0

## Texten på knappen i menyraden: vad som forskas nu, hur långt det har kommit och hur många som står i kö.
func _research_short() -> String:
	var s = main.s
	var r = B.research_def(s.research_active)
	if r == null:
		return B.t("Research")
	var t := B.t("Research: %s %d %%") % [B.t(r.name), int(s.research_progress() * 100.0)]
	if s.research_waiting():
		t += B.t(" (waiting for items)")
	if not s.research_queue.is_empty():
		t += B.t(" · %d queued") % s.research_queue.size()
	return t

func _update_research_btn(dt: float) -> void:
	_research_btn_t -= dt
	if _research_btn_t > 0.0 or research_btn == null or not is_instance_valid(research_btn):
		return
	_research_btn_t = 0.3
	var t := _research_short()
	if research_btn.text != t:
		research_btn.text = t
		research_btn.add_theme_color_override("font_color", Color(1.0, 0.75, 0.45) if main.s.research_waiting() else Color(0.6, 0.85, 1.0) if main.s.research_active != "" else Color(0.88, 0.88, 0.88))

func _update_research() -> void:
	var s = main.s
	var key := "%s|%s|%s|%d|%s|%s" % [str(s.research_done), s.research_active, s.phase, s.unlocks.size(), research_sel, str(s.research_queue)]
	if key != research_key:
		research_key = key
		_rebuild_research()
	if research_bar != null and is_instance_valid(research_bar):
		research_bar.value = s.research_progress()
		var r = B.research_def(s.research_active)
		if r != null and research_paid_label != null and is_instance_valid(research_paid_label):
			research_paid_label.text = _paid_text(r)

func _research_icon(spec: String) -> Texture2D:
	var p := spec.split(":")
	match p[0]:
		"item": return item_icon(p[1])
		"machine": return Models.icons.tool_icon({"kind": "machine", "mtype": p[1]})
		"power": return Models.icons.tool_icon({"kind": "power", "ptype": p[1]})
		"vatska": return Models.icons.tool_icon({"kind": "vatska", "vt": p[1]})
		"model": return Models.icons.model_icon("res_" + p[1], p[1], 35.0)
	return Models.icons.tool_icon({"kind": p[1]})

## Lägger ut trädet: löven får var sin kolumn och varje projekt hamnar mitt över sina barn.
func _research_place(id: String, depth: int, kids: Dictionary, pos: Dictionary, next: Array) -> float:
	var ch: Array = kids.get(id, [])
	var x := 0.0
	if ch.is_empty():
		x = next[0]
		next[0] += 1.0
	else:
		var first := 0.0
		var last := 0.0
		for i in ch.size():
			var cx := _research_place(ch[i], depth + 1, kids, pos, next)
			if i == 0:
				first = cx
			last = cx
		x = (first + last) / 2.0
	pos[id] = Vector2(x * (RES_W + RES_GX), depth * (RES_H + RES_GY))
	return x

func _research_card(title: String, sub: String, icon: Texture2D, bg: Color, selected: bool, dim: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = "%s\n%s" % [title, sub]
	b.icon = icon
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 44)
	b.add_theme_font_size_override("font_size", 13)
	b.clip_text = true
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg.lightened(0.08) if st == "hover" else bg
		sb.set_corner_radius_all(8)
		sb.set_border_width_all(3 if selected else 1)
		sb.border_color = Color(1.0, 0.85, 0.3) if selected else Color(1, 1, 1, 0.18)
		sb.content_margin_top = 6
		sb.content_margin_bottom = 4
		b.add_theme_stylebox_override(st, sb)
	if dim:
		b.modulate = Color(1, 1, 1, 0.5)
	b.size = Vector2(RES_W, RES_H)
	return b

func _rebuild_research() -> void:
	var s = main.s
	for c in research_box.get_children():
		c.queue_free()
	research_bar = null
	research_paid_label = null
	if B.research_def(research_sel) == null:
		research_sel = s.research_active
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = B.t("Research   ")
	title.add_theme_font_size_override("font_size", 22)
	head.add_child(title)
	# det som pågår och kön, på samma rad som rubriken: klicka på ett namn för att se projektet
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 6)
	qrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qrow.clip_contents = true
	head.add_child(qrow)
	head.add_child(_button(B.t("Close (F)"), func(): show_research(false)))
	research_box.add_child(head)
	var info := Label.new()
	info.add_theme_color_override("font_color", Color(0.7, 0.73, 0.78))
	info.add_theme_font_size_override("font_size", 14)
	if s.research_open():
		info.text = B.t("Choose a project in the tree. One is researched at a time: the items are drawn from the backpack while it runs. Queue more, and they take over in turn.")
	else:
		info.text = B.t("Research opens when you have sealed your first container.")
	research_box.add_child(info)
	if s.research_active != "" or not s.research_queue.is_empty():
		var ids: Array = ([s.research_active] if s.research_active != "" else []) + s.research_queue
		for qi in ids.size():
			var qr = B.research_def(ids[qi])
			if qr == null:
				continue
			var now: bool = ids[qi] == s.research_active
			var qid: String = ids[qi]
			var n_q: int = qi if s.research_active != "" else qi + 1
			var qb := _cta((B.t("Researching now: %s") % B.t(qr.name)) if now else "%d. %s" % [n_q, B.t(qr.name)], func():
				research_sel = qid
				_update_research(), qr.text, now)
			qb.icon = _research_icon(qr.icon)
			qb.expand_icon = true
			qb.add_theme_constant_override("icon_max_width", 22)
			qrow.add_child(qb)
			if qi < ids.size() - 1:
				qrow.add_child(_small("→"))
	# trädet
	var kids := {}
	for r in B.RESEARCH:
		var par: String = r.get("needs", "")
		if not kids.has(par):
			kids[par] = []
		kids[par].append(r.id)
	var pos := {}
	var next := [0.0]
	_research_place("", 0, kids, pos, next)
	var depth := 0.0
	for id in pos:
		depth = maxf(depth, pos[id].y)
	var tree := Control.new()
	tree.custom_minimum_size = Vector2(next[0] * (RES_W + RES_GX) - RES_GX, depth + RES_H)
	var open_now: bool = s.research_open()
	tree.draw.connect(func():
		for r in B.RESEARCH:
			var par: String = r.get("needs", "")
			var a: Vector2 = pos[par] + Vector2(RES_W / 2.0, RES_H)
			var b: Vector2 = pos[r.id] + Vector2(RES_W / 2.0, 0)
			var mid := (a.y + b.y) / 2.0
			var lit: bool = open_now and (par == "" or s.research_is_done(par))
			var col := Color(0.45, 0.9, 0.6, 0.9) if lit else Color(1, 1, 1, 0.22)
			tree.draw_line(a, Vector2(a.x, mid), col, 2.0)
			tree.draw_line(Vector2(a.x, mid), Vector2(b.x, mid), col, 2.0)
			tree.draw_line(Vector2(b.x, mid), b, col, 2.0))
	var root_card := _research_card(B.t("Sealing"), B.t("Done") if open_now else B.t("Order 3"), Models.icons.tool_icon({"kind": "copy"}),
		Color(0.12, 0.26, 0.17) if open_now else Color(0.14, 0.17, 0.21), false, not open_now)
	root_card.position = pos[""]
	root_card.tooltip_text = B.t("Research opens when you have sealed your first container.")
	tree.add_child(root_card)
	for r in B.RESEARCH:
		var st: String = s.research_state(r.id)
		var sub := B.cost_label(r.cost)
		var bg := Color(0.16, 0.2, 0.26)
		match st:
			"done":
				sub = B.t("Done")
				bg = Color(0.12, 0.26, 0.17)
			"active":
				sub = B.t("Researching now")
				bg = Color(0.14, 0.24, 0.4)
			"queued":
				sub = B.t("Queued · %d") % (s.research_queue.find(r.id) + 1)
				bg = Color(0.26, 0.21, 0.36)
			"locked":
				bg = Color(0.11, 0.13, 0.16)
		var card := _research_card(B.t(r.name), sub, _research_icon(r.icon), bg, r.id == research_sel, st == "locked" or not open_now)
		card.position = pos[r.id]
		card.tooltip_text = B.t(r.text)
		var rid: String = r.id
		card.pressed.connect(func():
			research_sel = rid
			main.play("click", -14.0)
			_update_research())
		tree.add_child(card)
	# trädet rullar om fönstret är för litet för hela, så att rubriken och rutan under alltid syns
	var sc := ScrollContainer.new()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	sc.custom_minimum_size = Vector2(minf(tree.custom_minimum_size.x + 4.0, vp.x - 90.0), minf(tree.custom_minimum_size.y + 16.0, vp.y - 330.0))
	sc.add_child(tree)
	research_box.add_child(sc)
	# det valda projektet
	var det := _panel(Color(0.1, 0.13, 0.17, 1.0))
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	var r = B.research_def(research_sel)
	if r == null:
		dv.add_child(_small(B.t("Click a project in the tree to see what it gives and what it costs.")))
	else:
		var st: String = s.research_state(r.id)
		var dh := HBoxContainer.new()
		dh.add_theme_constant_override("separation", 10)
		var ic := TextureRect.new()
		ic.texture = _research_icon(r.icon)
		ic.custom_minimum_size = Vector2(56, 56)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dh.add_child(ic)
		var txt := _rich(620)
		txt.text = "[b]%s[/b]\n[color=#cccccc]%s[/color]" % [B.t(r.name), B.t(r.text)]
		dh.add_child(txt)
		dv.add_child(dh)
		var crow := HBoxContainer.new()
		crow.add_theme_constant_override("separation", 4)
		crow.add_child(_small(B.t("Costs")))
		for it in r.cost:
			crow.add_child(Models.icons._icon_rect(it, 26))
			crow.add_child(_small("%d %s   " % [r.cost[it], B.item_name(it).to_lower()]))
		dv.add_child(crow)
		var rid2: String = r.id
		if st == "done":
			var dl := _small(B.t("Done"))
			dl.add_theme_color_override("font_color", Color(0.45, 0.9, 0.6))
			dv.add_child(dl)
		elif st == "active":
			research_bar = ProgressBar.new()
			research_bar.max_value = 1.0
			research_bar.show_percentage = false
			research_bar.custom_minimum_size = Vector2(0, 14)
			dv.add_child(research_bar)
			research_paid_label = _rich(620)
			dv.add_child(research_paid_label)
			var brow := HBoxContainer.new()
			brow.add_child(_button(B.t("Cancel (the items come back)"), func(): main.act("stop_research"),
				B.t("The next project in the queue takes over") if not s.research_queue.is_empty() else ""))
			dv.add_child(brow)
		elif st == "queued":
			var ql := _small(B.t("Queued, place %d of %d.") % [s.research_queue.find(r.id) + 1, s.research_queue.size()])
			ql.add_theme_color_override("font_color", Color(0.78, 0.7, 1.0))
			dv.add_child(ql)
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 8)
			brow.add_child(_button(B.t("Remove from queue"), func(): main.act("unqueue_research", [rid2]), B.t("What is queued and builds on this is removed too")))
			brow.add_child(_button(B.t("Research now instead"), func(): main.act("start_research", [rid2]), B.t("What is running is put first in the queue, and what was paid on it comes back")))
			dv.add_child(brow)
		elif not open_now:
			dv.add_child(_small(B.t("Research opens when you have sealed your first container.")))
		elif st == "locked":
			var ll := _small(s.research_block(r.id))
			ll.add_theme_color_override("font_color", Color(1.0, 0.7, 0.45))
			dv.add_child(ll)
			# det går att köa om det ovanför redan pågår eller står i kön
			var par: String = r.get("needs", "")
			if par != "" and (s.research_active == par or par in s.research_queue) and (not r.has("when") or s.has_unlock(r.when)):
				var brow := HBoxContainer.new()
				brow.add_child(_cta(B.t("Add to queue"), func(): main.act("queue_research", [rid2]), B.t("Starts when %s is done") % B.t(B.research_def(par).name), true))
				dv.add_child(brow)
		elif s.research_active == "":
			var brow := HBoxContainer.new()
			brow.add_child(_cta(B.t("Research it"), func(): main.act("start_research", [rid2]), "", true))
			dv.add_child(brow)
		else:
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 8)
			brow.add_child(_cta(B.t("Add to queue"), func(): main.act("queue_research", [rid2]), B.t("Starts when what is running and what is ahead in the queue is done"), true))
			brow.add_child(_button(B.t("Research now instead"), func(): main.act("start_research", [rid2]), B.t("What is running is put first in the queue, and what was paid on it comes back")))
			dv.add_child(brow)
	det.add_child(dv)
	research_box.add_child(det)

# ---------- karta (M) ----------

var map_panel: PanelContainer
var map_rect: TextureRect
var map_relays_box: HFlowContainer
var map_relays_key := ""
var map_stock_box: HFlowContainer # lagren: summan av varje vara, ett klick märker ut lagren som har den
var map_stock_label: RichTextLabel
var map_stock_key := ""
var map_item := ""
var map_t := 0.0

func _build_map() -> void:
	map_panel = _panel(Color(0.06, 0.08, 0.1, 0.99))
	# kartan får nästan hela skärmen; kartbilden tar ytan som blir över mellan rubrik och teckenförklaring
	map_panel.anchor_left = 0.0
	map_panel.anchor_right = 1.0
	map_panel.anchor_top = 0.0
	map_panel.anchor_bottom = 1.0
	map_panel.offset_left = 12
	map_panel.offset_right = -12
	map_panel.offset_top = 10
	map_panel.offset_bottom = -10
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = B.t("Map")
	title.add_theme_font_size_override("font_size", 22)
	head.add_child(title)
	map_relays_box = HFlowContainer.new()
	map_relays_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_relays_box.add_theme_constant_override("h_separation", 6)
	map_relays_box.add_theme_constant_override("v_separation", 4)
	head.add_child(map_relays_box)
	map_zoom_btn = _button(B.t("Zoom in"), func():
		map_zoom = not map_zoom
		map_focus = null
		map_zoom_btn.text = B.t("Whole world") if map_zoom else B.t("Zoom in")
		map_t = 0.0)
	map_zoom_btn.tooltip_text = B.t("The scroll wheel also zooms, in on the spot you point at")
	head.add_child(map_zoom_btn)
	head.add_child(_button(B.t("Close (M)"), func(): show_map(false)))
	vb.add_child(head)
	map_stock_box = HFlowContainer.new()
	map_stock_box.add_theme_constant_override("h_separation", 5)
	map_stock_box.add_theme_constant_override("v_separation", 4)
	vb.add_child(map_stock_box)
	map_stock_label = _rich(MAP_PX)
	map_stock_label.visible = false
	vb.add_child(map_stock_label)
	map_rect = TextureRect.new()
	map_rect.custom_minimum_size = Vector2(MAP_PX, MAP_PX * B.WORLD_H / B.WORLD_W / 2.0)
	map_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	map_rect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	map_rect.gui_input.connect(_on_map_input)
	map_rect.draw.connect(_draw_map_icons)
	vb.add_child(map_rect)
	var legend := _rich(MAP_PX)
	var parts := []
	for it in B.RAW:
		parts.append("[color=#%s]■[/color] %s" % ["70757f" if it == "kol" else _map_color(it).to_html(false), B.t("Coal (black)") if it == "kol" else B.item_name(it)])
	parts.append(B.t("[color=#ffffff]■[/color] you"))
	parts.append(B.t("[color=#ff9a2e]■[/color] the car"))
	parts.append(B.t("[color=#c8c8c0]■[/color] the garage and the loading dock"))
	parts.append(B.t("[color=#214521]■[/color] forest"))
	parts.append(B.t("[color=#78736b]■[/color] mountain"))
	parts.append(B.t("[color=#2966a0]■[/color] lake"))
	parts.append(B.t("[color=#4aa0e8]■[/color] containers"))
	parts.append(B.t("[color=#e0b040]■[/color] drills"))
	parts.append(B.t("[color=#4ce8ff]■[/color] field relay (click to jump)"))
	parts.append(B.t("[color=#ff5a4a]■[/color][color=#ffb347]■[/color] stopped (red: no power or empty field, orange: waiting for an item)"))
	legend.text = "   ".join(parts) + B.t("\n[color=#aaaaaa]The fields near the garage are small. The farther away, the bigger and richer. Click inside a field relay circle to build there remotely.[/color]")
	vb.add_child(legend)
	map_panel.add_child(vb)
	map_panel.visible = false
	root.add_child(map_panel)

## Minikartan: trakten runt kameran, alltid framme i världen. Ett klick öppnar kartan.
func _build_minimap() -> void:
	mini_panel = _panel(Color(0.05, 0.07, 0.09, 0.85))
	mini_panel.anchor_left = 0.0
	mini_panel.anchor_right = 0.0
	mini_panel.anchor_top = 1.0
	mini_panel.anchor_bottom = 1.0
	mini_panel.offset_left = 12
	mini_panel.offset_bottom = -162 # ovanför verktygsraden
	mini_panel.grow_horizontal = Control.GROW_DIRECTION_END
	mini_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	mini_rect = TextureRect.new()
	mini_rect.custom_minimum_size = Vector2(MINI_W, MINI_W * MINI_TILES.y / MINI_TILES.x)
	mini_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_rect.stretch_mode = TextureRect.STRETCH_SCALE
	mini_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mini_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	mini_rect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mini_rect.tooltip_text = B.t("The area around you. Click to open the map (M).")
	mini_rect.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			main.play("click", -12.0)
			show_map(true))
	mini_panel.add_child(mini_rect)
	mini_panel.visible = false
	root.add_child(mini_panel)

## Rutorna minikartan visar: trakten runt kameran (gubben, eller platsen man fjärrstyr).
func _mini_region() -> Rect2i:
	var cen := Vector2(main.focus.x, main.focus.z)
	var x: int = clampi(floori(cen.x) - MINI_TILES.x / 2, B.WORLD_X0, B.WORLD_X1 - MINI_TILES.x)
	var y: int = clampi(floori(cen.y) - MINI_TILES.y / 2, B.WORLD_Y0, B.WORLD_Y1 - MINI_TILES.y)
	return Rect2i(x, y, MINI_TILES.x, MINI_TILES.y)

func _update_minimap(dt: float) -> void:
	if mini_panel == null:
		return
	var s = main.s
	var show: bool = main.view == "floor" and s.phase == "floor" and not map_visible()
	if mini_panel.visible != show:
		mini_panel.visible = show
		# granskaren delar hörn med minikartan: den flyttar upp ovanför så att inget täcks
		var lift: float = (MINI_W * MINI_TILES.y / MINI_TILES.x + 26.0) if show else 0.0
		inspector_panel.offset_top = -162 - lift
		inspector_panel.offset_bottom = -162 - lift
	if not show:
		return
	mini_t -= dt
	if mini_t > 0.0:
		return
	mini_t = 0.5
	mini_n += 1
	if not _map_base_ready(s, mini_n % 10 == 0):
		return
	var img := _map_image(s, 1, "", _mini_region())
	mini_rect.texture = ImageTexture.create_from_image(img)

## Var kartbilden faktiskt ritas i rutan: den håller formen, så det kan bli kanter runtom.
func _map_draw_rect() -> Rect2:
	var sz: Vector2 = map_rect.size
	var tex := map_rect.texture
	if tex == null or tex.get_width() <= 0 or tex.get_height() <= 0:
		return Rect2(Vector2.ZERO, sz)
	var ts := Vector2(tex.get_width(), tex.get_height())
	var k: float = minf(sz.x / ts.x, sz.y / ts.y)
	var ds: Vector2 = ts * k
	return Rect2((sz - ds) / 2.0, ds)

func _on_map_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed):
		return
	var dr := _map_draw_rect()
	if dr.size.x <= 1.0 or dr.size.y <= 1.0:
		return
	var s = main.s
	var reg := map_region(s)
	var u: Vector2 = (ev.position - dr.position) / dr.size
	var wx: int = reg.position.x + floori(clampf(u.x, 0.0, 0.9999) * reg.size.x)
	var wy: int = reg.position.y + floori(clampf(u.y, 0.0, 0.9999) * reg.size.y)
	# scrollhjulet zoomar in där pekaren är, och ut igen
	if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
		if not map_zoom:
			map_zoom = true
			map_focus = Vector2(wx + 0.5, wy + 0.5)
			map_zoom_btn.text = B.t("Whole world")
			map_t = 0.0
		return
	if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		if map_zoom:
			map_zoom = false
			map_focus = null
			map_zoom_btn.text = B.t("Zoom in")
			map_t = 0.0
		return
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	if not dr.has_point(ev.position): # klick i kanten bredvid kartbilden
		return
	if s.relay_covering(wx, wy) != null or s.relay_dark_covering(wx, wy) != null:
		main.play("click", -10.0)
		main.enter_remote(Vector2(wx + 0.5, wy + 0.5))
		return
	if Vector2(wx, wy).distance_to(s.player) <= maxf(s.reach(), 16.0):
		main.play("click", -12.0)
		main.stop_remote()
		show_map(false)
		return
	main.err(B.t("No field relay covers that spot. Place a powered field relay there first."))

static func _map_color(it: String) -> Color:
	match it:
		"metall": return Color("c2c8d2")
		"koppar": return Color("e08a45")
		"kisel": return Color("7f95ff")
		"kol": return Color("15161a")
		"kristall": return Color("c58cff")
		"is": return Color("d8f6ff")
	return B.item_color(it)

func show_map(v: bool) -> void:
	map_panel.visible = v
	if v:
		_close_others(map_panel)
		map_t = 0.0
		_map_base = null
		map_relays_key = ""

func map_visible() -> bool:
	return map_panel.visible

const MAP_PX := 690 # kartans bredd på skärmen
const Scenery = preload("res://scripts/scenery.gd")
const Game = preload("res://scripts/sim/game.gd")
const GridView = preload("res://scripts/grid_view.gd")
var _map_land: Image = null # skog, äng, berg och sjöar: ändras aldrig, så den ritas en enda gång
var _map_thread: Thread = null
const MAP_NEAR := Vector2i(160, 132) # så många rutor visar den inzoomade kartan
var map_zoom := false
var map_focus = null # Vector2: dit scrollhjulet zoomade; null = runt gubben
var map_zoom_btn: Button
var mini_panel: PanelContainer # minikartan i nedre vänstra hörnet
var mini_rect: TextureRect
var mini_t := 0.0
var mini_n := 0
const MINI_TILES := Vector2i(96, 76) # rutor minikartan visar
const MINI_W := 230.0 # bredd på skärmen
var _map_base: Image = null # marken, malmen, garaget och lastkajen: ritas om var femte sekund
var _map_base_n := 0

## Skog, äng, berg och sjöar över hela världen, två gånger två rutor i taget. Ändras aldrig.
static func _map_land_image() -> Image:
	var img := Image.create(B.WORLD_W, B.WORLD_H, false, Image.FORMAT_RGB8)
	img.fill(Color(0.24, 0.37, 0.18))
	var x0: int = B.WORLD_X0
	var y0: int = B.WORLD_Y0
	for by in range(0, B.WORLD_H, 4):
		for bx in range(0, B.WORLD_W, 4):
			var bio: String = Scenery.biome(x0 + bx + 2, y0 + by + 2)
			if bio != "":
				img.fill_rect(Rect2i(bx, by, 4, 4), Color(0.13, 0.27, 0.13) if bio == "skog" else Color(0.36, 0.47, 0.2))
	for by in range(0, B.WORLD_H, 2):
		for bx in range(0, B.WORLD_W, 2):
			var t: String = Game.terrain_at(x0 + bx, y0 + by)
			if t != "":
				img.fill_rect(Rect2i(bx, by, 2, 2), Color(0.47, 0.45, 0.42) if t == "berg" else Color(0.16, 0.4, 0.62))
	return img

func _exit_tree() -> void:
	if _map_thread != null:
		_map_thread.wait_to_finish()
		_map_thread = null

## Marken och malmen. Det ändras långsamt, så bilden återanvänds mellan uppdateringarna.
func _map_ground(s) -> Image:
	var x0: int = B.WORLD_X0
	var y0: int = B.WORLD_Y0
	var img: Image
	if _map_land != null:
		img = _map_land.duplicate()
	else:
		img = Image.create(B.WORLD_W, B.WORLD_H, false, Image.FORMAT_RGB8)
		img.fill(Color(0.24, 0.37, 0.18))
	for c in s.ore:
		var px: int = c.x - x0
		var py: int = c.y - y0
		if px < 0 or py < 0 or px >= B.WORLD_W or py >= B.WORLD_H:
			continue
		img.set_pixel(px, py, _map_color(s.ore[c]) if s.ore_left(c.x, c.y) > 0 else Color(0.33, 0.29, 0.22))
	for r in [B.GARAGE, B.DELIVERY]:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				img.set_pixel(x - x0, y - y0, Color(0.6, 0.6, 0.57))
	return img

## Rutorna som kartan visar: hela världen, eller trakten runt gubben (eller runt det man scrollzoomade på).
func map_region(s) -> Rect2i:
	if not map_zoom:
		return Rect2i(B.WORLD_X0, B.WORLD_Y0, B.WORLD_W, B.WORLD_H)
	var cen: Vector2 = map_focus if map_focus != null else s.player
	var x: int = clampi(floori(cen.x) - MAP_NEAR.x / 2, B.WORLD_X0, B.WORLD_X1 - MAP_NEAR.x)
	var y: int = clampi(floori(cen.y) - MAP_NEAR.y / 2, B.WORLD_Y0, B.WORLD_Y1 - MAP_NEAR.y)
	return Rect2i(x, y, MAP_NEAR.x, MAP_NEAR.y)

## Markbilden som kartan och minikartan ritar på. Landskapet byggs i en tråd första gången.
func _map_base_ready(s, refresh: bool) -> bool:
	if _map_land == null:
		# landskapet ritas i en egen tråd (det tar en knapp sekund). Tills det är klart visas bara gräsmark.
		if _map_thread == null:
			Game.keep_clear(0.0, 0.0) # så att tråden inte är den som bygger fältens register
			_map_thread = Thread.new()
			_map_thread.start(_map_land_image)
		elif not _map_thread.is_alive():
			_map_land = _map_thread.wait_to_finish()
			_map_thread = null
			_map_base = null
	if _map_base == null:
		_map_base = _map_ground(s)
		_map_ore_keys = []
	else:
		_map_ground_step(s)
	return _map_base != null

var _map_ore_keys: Array = []
var _map_ore_i := 0

## Håller markbilden aktuell en bit i taget: några hundra malmrutor per gång i stället för alla femton tusen
## på en gång, som gav ett hack var femte sekund. Ett fält som tar slut syns på kartan inom några sekunder.
func _map_ground_step(s) -> void:
	if _map_ore_keys.size() != s.ore.size():
		_map_ore_keys = s.ore.keys()
		_map_ore_i = 0
	var n: int = mini(600, _map_ore_keys.size())
	for k in n:
		_map_ore_i = (_map_ore_i + 1) % _map_ore_keys.size()
		var c: Vector2i = _map_ore_keys[_map_ore_i]
		var px: int = c.x - B.WORLD_X0
		var py: int = c.y - B.WORLD_Y0
		if px < 0 or py < 0 or px >= B.WORLD_W or py >= B.WORLD_H:
			continue
		_map_base.set_pixel(px, py, _map_color(s.ore[c]) if s.ore_left(c.x, c.y) > 0 else Color(0.33, 0.29, 0.22))

## Hela världen med byggnader, reläringar, fel, bil och gubbe. `small` är markörstorleken:
## 1 på den inzoomade kartan och minikartan, 3 på kartan över hela världen.
## Kartbilden över `reg` (hela världen om inget sägs). Bara den delen byggs: minikartan ritas om två gånger
## i sekunden, och hela världen i varje omritning gav ett hack i bilden.
func _map_image(s, small: int, item := "", reg := Rect2i()) -> Image:
	if reg.size.x <= 0:
		reg = Rect2i(B.WORLD_X0, B.WORLD_Y0, B.WORLD_W, B.WORLD_H)
	var x0: int = reg.position.x
	var y0: int = reg.position.y
	var mw: int = reg.size.x
	var mh: int = reg.size.y
	var img: Image = _map_base.get_region(Rect2i(x0 - B.WORLD_X0, y0 - B.WORLD_Y0, mw, mh))
	var wide: bool = small > 1
	var big := small
	for e in s.world.entities:
		if e.x >= x0 + mw or e.y >= y0 + mh or e.x + e.w <= x0 or e.y + e.h <= y0:
			continue
		var col := Color(0.16, 0.17, 0.2)
		match e.kind:
			"instance": col = Color("4aa0e8")
			"drill": col = Color("e0b040")
			"power": col = Color("fff06a")
			"rela": col = Color("4ce8ff") if s.relay_online(e) else Color("ff6a4a")
			"workbench": col = Color("b07a45")
			"sink": col = Color(0.85, 0.85, 0.8)
			"odling": col = Color("8fcf52")
			"vatska": col = Color("4aa8e8")
		for dy in int(e.h):
			for dx in int(e.w):
				var px: int = e.x + dx - x0
				var py: int = e.y + dy - y0
				if px >= 0 and py >= 0 and px < mw and py < mh:
					img.set_pixel(px, py, col)
	# fältreläer: tydlig 40-rutors täckningsring
	for e in s.relays():
		var on: bool = s.relay_online(e)
		var cx: float = e.x + e.w / 2.0 - x0
		var cy: float = e.y + e.h / 2.0 - y0
		var rcol := Color("4ce8ff") if on else Color("ff6a4a")
		var steps := 240
		for si in steps:
			if not on and (si / 6) % 2 == 1:
				continue # streckad ring när reläet saknar el
			var a := TAU * float(si) / float(steps)
			var rx := roundi(cx + cos(a) * B.RELAY_RADIUS)
			var ry := roundi(cy + sin(a) * B.RELAY_RADIUS)
			for oy in ([-1, 0, 1] if wide else [0]):
				for ox in ([-1, 0, 1] if wide else [0]):
					var qx: int = rx + int(ox)
					var qy: int = ry + int(oy)
					if qx >= 0 and qy >= 0 and qx < mw and qy < mh:
						img.set_pixel(qx, qy, rcol)
		var rb := 4 if wide else 2
		for dy in range(-rb, rb + 1):
			for dx in range(-rb, rb + 1):
				var q := Vector2i(roundi(cx) + dx, roundi(cy) + dy)
				if q.x >= 0 and q.y >= 0 and q.x < mw and q.y < mh:
					img.set_pixel(q.x, q.y, Color.WHITE if (absi(dx) == rb or absi(dy) == rb) else rcol)
	# lagren som har den utpekade varan: vit ram i varans färg
	if item != "":
		var mb := 5 if wide else 2
		var mcol: Color = B.item_color(item)
		for d in s.depots_with(item):
			for dy in range(-mb, mb + 1):
				for dx in range(-mb, mb + 1):
					var q := Vector2i(int(d.x) - x0 + dx, int(d.y) - y0 + dy)
					if q.x >= 0 and q.y >= 0 and q.x < mw and q.y < mh:
						img.set_pixel(q.x, q.y, Color.WHITE if (absi(dx) == mb or absi(dy) == mb) else mcol)
	# det som står still: en fyrkant med vit kant, så att den syns också på kartan över hela världen
	var tb := 4 if wide else 2
	for t in s.troubles():
		var tc: Color = GridView.trouble_color(t.kind)
		for dy in range(-tb, tb + 1):
			for dx in range(-tb, tb + 1):
				var q := Vector2i(floori(t.x) - x0 + dx, floori(t.y) - y0 + dy)
				if q.x >= 0 and q.y >= 0 and q.x < mw and q.y < mh:
					img.set_pixel(q.x, q.y, Color.WHITE if (absi(dx) == tb or absi(dy) == tb) else tc)
	if s.car != null:
		# vit ram runt bilen, så att den inte drunknar bland kopparfält och varningar
		var cb := big + 1
		for dy in range(-cb, cb + 1):
			for dx in range(-cb, cb + 1):
				var q := Vector2i(floori(s.car.x) - x0 + dx, floori(s.car.y) - y0 + dy)
				if q.x >= 0 and q.y >= 0 and q.x < mw and q.y < mh:
					img.set_pixel(q.x, q.y, Color.WHITE if (absi(dx) == cb or absi(dy) == cb) else Color("ff9a2e"))
	var pp := Vector2i(floori(s.player.x) - x0, floori(s.player.y) - y0)
	for dy in range(-big, big + 1):
		for dx in range(-big, big + 1):
			var q := pp + Vector2i(dx, dy)
			if q.x >= 0 and q.y >= 0 and q.x < mw and q.y < mh:
				img.set_pixel(q.x, q.y, Color.WHITE if (dx == 0 or dy == 0) else Color(0.9, 0.2, 0.2))
	return img

func _update_map() -> void:
	var s = main.s
	_map_base_ready(s, _map_base_n % 10 == 0)
	_map_base_n += 1
	var img := _map_image(s, 1 if map_zoom else 3, map_item, map_region(s))
	# snabbknappar för reläerna i kartfönstret
	var rlist: Array = s.relays()
	var rparts := []
	for e in rlist:
		rparts.append("%d:%d" % [e.id, 1 if s.relay_online(e) else 0])
	var rkey := "|".join(rparts)
	if rkey != map_relays_key:
		map_relays_key = rkey
		for c in map_relays_box.get_children():
			c.queue_free()
		for i in rlist.size():
			var re: Dictionary = rlist[i]
			var on: bool = s.relay_online(re)
			var rpos := Vector2(re.x + re.w / 2.0, re.y + re.h / 2.0)
			var st: Dictionary = s.relay_stats(re)
			var lbl := B.t("Field relay %d · %s") % [i + 1, B.t("online") if on else B.t("no power")]
			var tip := B.t("Jump to field relay %d (%d storages, %d idle apprentices)") % [i + 1, st.depots, st.idle]
			map_relays_box.add_child(_cta(lbl, func(): main.enter_remote(rpos), tip, on))
	# lagren: vad som finns totalt, och var den valda varan ligger
	var totals: Dictionary = s.stock_totals()
	if map_item != "" and not totals.has(map_item):
		map_item = ""
	var skey := str(totals) + map_item + str(Vector2i(s.player))
	if skey != map_stock_key:
		map_stock_key = skey
		for c in map_stock_box.get_children():
			c.queue_free()
		map_stock_box.add_child(_small(B.t("In the storages:") if not totals.is_empty() else B.t("The storages are empty.")))
		for it in B.ITEMS:
			if not totals.has(it):
				continue
			var item: String = it
			var pick := func():
				map_item = "" if map_item == item else item
				map_t = 0.0
			var sb := _button("%s %d" % [B.item_name(it), int(totals[it])], pick, B.t("Show on the map which storages have %s") % B.item_name(it).to_lower())
			sb.icon = item_icon(it)
			sb.add_theme_constant_override("icon_max_width", 22)
			if it == map_item:
				sb.modulate = Color(1.0, 0.85, 0.5)
			map_stock_box.add_child(sb)
		var where_txt := ""
		if map_item != "":
			var places := []
			for d in s.depots_with(map_item):
				var where: String = Game.trouble_where([{"x": d.x + 0.5, "y": d.y + 0.5}], s.player)
				places.append("[b]%d[/b] %s" % [int(d.inv[map_item]), where if where != "" else B.t("right here")])
			where_txt = B.t("%s %s: [b]%d[/b] in all, in %d places (white ring on the map)") % [dot(map_item), B.item_name(map_item), int(totals[map_item]), places.size()] + "   " + " · ".join(places)
		map_stock_label.text = where_txt
		map_stock_label.visible = where_txt != ""
	map_rect.texture = ImageTexture.create_from_image(img)
	map_rect.queue_redraw()

## Om någon lärling är på väg till lagret med varan, och annars varför ingen kommer.
static func haul_status_text(hs: Dictionary) -> String:
	if int(hs.coming) > 0:
		return "[color=#8fe08f]" + (B.t("1 apprentice is on its way with %d") % int(hs.amount) if int(hs.coming) == 1 else B.t("%d apprentices are on their way with %d") % [int(hs.coming), int(hs.amount)]) + "[/color]"
	match hs.why:
		"full": return "[color=#ffb347]" + B.t("Nobody delivers: the storage is full") + "[/color]"
		"nosource": return "[color=#ffb347]" + B.t("Nobody delivers: no storage within %d tiles has any to spare") % int(B.HAUL_RANGE) + "[/color]"
		"noidle": return "[color=#ffb347]" + B.t("Nobody delivers: every apprentice has a chore. Only those without one carry between storages") + "[/color]"
	return "[color=#aaaaaa]" + B.t("Nobody is on the way yet: the idle apprentices are busy or too far away") + "[/color]"

var _map_fields: Array = []
var _map_fields_key := ""

## Malmfälten som kartan märker ut: varje sammanhängande fält med sin vara och sin mittpunkt.
func map_fields(s) -> Array:
	var key := "%d:%d" % [s.ore.size(), _map_base_n / 10]
	if key == _map_fields_key:
		return _map_fields
	_map_fields_key = key
	_map_fields = []
	var seen := {}
	for c0 in s.ore:
		if seen.has(c0):
			continue
		var it: String = s.ore[c0]
		var sum := Vector2.ZERO
		var n := 0
		var left := false
		var queue := [c0]
		seen[c0] = true
		while not queue.is_empty():
			var c: Vector2i = queue.pop_back()
			sum += Vector2(c.x + 0.5, c.y + 0.5)
			n += 1
			left = left or s.ore_left(c.x, c.y) > 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = c + d
				if not seen.has(q) and s.ore.get(q, "") == it:
					seen[q] = true
					queue.append(q)
		if left and n >= 4:
			_map_fields.append({"item": it, "at": sum / n, "n": n})
	return _map_fields

## Ikonerna ovanpå kartbilden: vad varje malmfält är, och var den valda varan ligger i lagren.
func _draw_map_icons() -> void:
	if map_rect.texture == null:
		return
	var s = main.s
	var dr := _map_draw_rect()
	var reg := map_region(s)
	var at := func(w: Vector2) -> Vector2:
		return dr.position + (w - Vector2(reg.position)) / Vector2(reg.size) * dr.size
	var inside := Rect2(Vector2(reg.position), Vector2(reg.size))
	for f in map_fields(s):
		if not inside.has_point(f.at):
			continue
		var sz := 26.0 if map_zoom else 20.0
		var p: Vector2 = at.call(f.at)
		map_rect.draw_circle(p, sz * 0.62, Color(0.05, 0.06, 0.08, 0.6))
		map_rect.draw_texture_rect(item_icon(f.item), Rect2(p - Vector2(sz, sz) / 2.0, Vector2(sz, sz)), false)
	if map_item != "":
		var tex := item_icon(map_item)
		for d in s.depots_with(map_item):
			var w := Vector2(d.x + 0.5, d.y + 0.5)
			if not inside.has_point(w):
				continue
			var p: Vector2 = at.call(w)
			map_rect.draw_circle(p, 17.0, Color.WHITE)
			map_rect.draw_circle(p, 15.0, Color(0.08, 0.09, 0.12))
			map_rect.draw_texture_rect(tex, Rect2(p - Vector2(13, 13), Vector2(26, 26)), false)

## Läget i en odlingsbädd: träden och jorden.
static func _bed_text(e: Dictionary) -> String:
	var ripe: int = Game.bed_ripe(e)
	var empty: int = Game.bed_empty(e)
	var growing: int = B.BED_PLOTS - ripe - empty
	var parts := []
	if ripe > 0:
		parts.append(B.t("[color=#ffb52e][b]%d ripe[/b][/color]") % ripe)
	if growing > 0:
		var most := 0
		for p in e.plots:
			if int(p) < B.GROW_TICKS:
				most = maxi(most, int(p))
		parts.append(B.t("%d growing (%d %%)") % [growing, most * 100 / B.GROW_TICKS])
	if empty > 0:
		parts.append(B.t("%d empty") % empty)
	var pct: int = int(e.fert) * 100 / B.FERT_MAX
	var soil: String = B.t("Soil: [b]%d %%[/b] fertile") % pct
	if int(e.fert) < B.FERT_SLOW:
		soil = B.t("[color=#ffb060]Soil: [b]%d %%[/b] fertile. Worn out: the trees grow at half speed. Dig in saplings or let it rest.[/color]") % pct
	return " · ".join(parts) + "\n" + soil

## Raden om el för en borr eller container.
func _power_text(e: Dictionary) -> String:
	var s = main.s
	if not s.power_required():
		return ""
	var kw: float = s.power_demand_of(e)
	if e.get("net", -1) < 0:
		return B.t("\n[color=#ff7a6a][b]No power – standing still.[/b] Wants %d kW. Place a power pole or a power plant within %d tiles.[/color]") % [kw, B.POWER_REACH]
	var p: float = e.get("pw", 0.0)
	if p <= 0.0:
		return B.t("\n[color=#ff7a6a][b]The grid has no power – standing still.[/b] Wants %d kW. Build a wind turbine or put coal in the plant.[/color]") % kw
	if p < 0.999:
		return B.t("\n[color=#ffb060]Power: %d kW, but the grid only covers %d %% of the speed.[/color]") % [kw, roundi(p * 100)]
	return B.t("\n[color=#ffe14a]Power: %d kW[/color]") % kw

# ---------- receptbok (K) ----------

var book_panel: PanelContainer
var book_list: VBoxContainer
var book_right: VBoxContainer
var book_item := ""
var book_key := ""

## Grundreceptet för en vara (inte ritningarna), eller "" för råvaror.
static func main_recipe(item: String) -> String:
	for rid in B.RECIPES:
		var r: Dictionary = B.RECIPES[rid]
		if r.output == item and not r.has("name"):
			return rid
	return ""

static func alt_recipes(item: String) -> Array:
	var out := []
	for rid in B.RECIPES:
		var r: Dictionary = B.RECIPES[rid]
		if r.output == item and r.has("name"):
			out.append(rid)
	return out

static func machine_of(rid: String) -> String:
	for mt in B.MACHINES:
		var d: Dictionary = B.MACHINES[mt]
		if d.fixed == rid or d.get("by_input", {}).values().has(rid) or d.get("recipes", []).has(rid):
			return mt
	return "montering"

## Går receptet att använda just nu?
func recipe_known(rid: String) -> bool:
	var s = main.s
	var mt := machine_of(rid)
	if mt == "montering":
		return s.has_unlock("montering") and s.has_unlock("recipe:" + rid)
	if B.GATED_VERBS.has(rid):
		return s.has_unlock("recipe:" + rid)
	if mt == "ugn" and not s.has_unlock("ugn"):
		return false
	if mt == "smaltverk" and not s.has_unlock("smaltverk"):
		return false
	if mt == "slutmontering" and not s.has_unlock("slutmontering"):
		return false
	if B.RECIPES[rid].inputs.has("kol") and not s.has_unlock("kol"):
		return false
	return true

## Råvaror som går åt för `qty` av varan, hela vägen ner.
static func raw_need(item: String, qty: float, totals: Dictionary) -> void:
	var rid := main_recipe(item)
	if rid == "":
		totals[item] = totals.get(item, 0.0) + qty
		return
	var r: Dictionary = B.RECIPES[rid]
	var batches: float = qty / float(r.count)
	for it in r.inputs:
		raw_need(it, batches * float(r.inputs[it]), totals)

func _build_book() -> void:
	book_panel = _panel(Color(0.06, 0.08, 0.1, 0.99))
	_center(book_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = B.t("Recipes: what leads to what")
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button(B.t("Close (K)"), func(): show_book(false)))
	vb.add_child(head)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(230, 600)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	book_list = VBoxContainer.new()
	book_list.add_theme_constant_override("separation", 2)
	book_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(book_list)
	hb.add_child(sc)
	book_right = VBoxContainer.new()
	book_right.custom_minimum_size = Vector2(640, 600)
	book_right.add_theme_constant_override("separation", 8)
	hb.add_child(book_right)
	vb.add_child(hb)
	book_panel.add_child(vb)
	book_panel.visible = false
	root.add_child(book_panel)

func show_book(v: bool, item := "") -> void:
	book_panel.visible = v
	if not v:
		return
	_close_others(book_panel)
	if item != "" and B.ITEM_INFO.has(item):
		book_item = item
	elif book_item == "":
		var o = main.s.current_order()
		book_item = o.item if o != null else "sondmodul"
	book_key = ""
	_update_book()

func book_visible() -> bool:
	return book_panel.visible

func _update_book() -> void:
	var key := "%s|%d" % [book_item, main.s.unlocks.size()]
	if key == book_key:
		return
	book_key = key
	_rebuild_book()

func _group_label(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72))
	l.add_theme_font_size_override("font_size", 13)
	return l

func _item_button(it: String, selected := false) -> Button:
	var b := Button.new()
	b.text = "  " + B.item_name(it)
	b.icon = item_icon(it)
	b.add_theme_constant_override("icon_max_width", 26)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.flat = not selected
	b.toggle_mode = true
	b.button_pressed = selected
	var rid := main_recipe(it)
	if rid != "" and not recipe_known(rid):
		b.modulate = Color(1, 1, 1, 0.5)
		b.tooltip_text = B.t("Not unlocked yet")
	b.pressed.connect(func():
		main.play("click", -14.0)
		show_book(true, it))
	return b

func _book_tree_add(tree: Tree, parent: TreeItem, item: String, count: int) -> void:
	var ti := tree.create_item(parent)
	ti.set_icon(0, item_icon(item))
	ti.set_icon_max_width(0, 26)
	ti.set_selectable(0, false)
	var rid := main_recipe(item)
	if rid == "":
		ti.set_text(0, (B.t("%d × %s   ·   harvested in a planter bed") if item == "savbark" else B.t("%d × %s   ·   raw material: mined by hand or with a drill")) % [count, B.item_name(item)])
		return
	var r: Dictionary = B.RECIPES[rid]
	var known := recipe_known(rid)
	ti.set_text(0, "%d × %s   ·   %s, %d s%s%s" % [count, B.item_name(item), B.t(B.MACHINES[machine_of(rid)].name).to_lower(), r.seconds,
		(B.t(", gives %d at a time") % r.count) if int(r.count) > 1 else "", B.t("   (not unlocked yet)") if not known else ""])
	if not known:
		ti.set_custom_color(0, Color(0.6, 0.62, 0.66))
	for it in r.inputs:
		_book_tree_add(tree, ti, it, int(r.inputs[it]))

func _rebuild_book() -> void:
	for c in book_list.get_children():
		c.queue_free()
	for c in book_right.get_children():
		c.queue_free()
	var groups := [[B.t("End products and assemblies"), ["sondmodul", "navigator", "servo", "sensor"]],
		[B.t("Parts"), ["motor", "ram", "kretskort", "tryckkarl", "laser", "drivcell"]],
		[B.t("Materials"), ["plat", "trad", "wafer", "stal", "kolfiber", "grafit", "folie", "lins", "harts", "savskott"]],
		[B.t("Raw materials"), ["metall", "koppar", "kisel", "kol", "kristall", "is", "savbark"]]]
	for g in groups:
		book_list.add_child(_group_label(g[0]))
		for it in g[1]:
			book_list.add_child(_item_button(it, it == book_item))
	var item := book_item
	var rid := main_recipe(item)
	# rubrik
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var ic := TextureRect.new()
	ic.texture = item_icon(item)
	ic.custom_minimum_size = Vector2(64, 64)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(ic)
	var hv := VBoxContainer.new()
	var nm := Label.new()
	nm.text = B.item_name(item)
	nm.add_theme_font_size_override("font_size", 24)
	hv.add_child(nm)
	var sub := Label.new()
	sub.add_theme_color_override("font_color", Color(0.72, 0.75, 0.8))
	if rid == "":
		sub.text = B.t("Harvested from sap trees in a planter bed. A tree gives %d.") % B.BARK_YIELD if item == "savbark" else B.t("Raw material. Mined by hand or with a drill. The fields show on the map (M).")
	else:
		var r: Dictionary = B.RECIPES[rid]
		sub.text = B.t("Made in %s · %d s · %.0f/min per machine%s") % [B.t(B.MACHINES[machine_of(rid)].name).to_lower(), r.seconds,
			60.0 / r.seconds * r.count, "" if recipe_known(rid) else B.t(" · not unlocked yet")]
	hv.add_child(sub)
	head.add_child(hv)
	book_right.add_child(head)
	if rid != "":
		book_right.add_child(Models.icons.recipe_row(rid, 40, 20))
		# hela kedjan ner till råvarorna
		book_right.add_child(_group_label(B.t("The whole chain")))
		var tree := Tree.new()
		tree.hide_root = false
		tree.custom_minimum_size = Vector2(640, 300)
		tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tree.focus_mode = Control.FOCUS_NONE
		tree.add_theme_font_size_override("font_size", 15)
		_book_tree_add(tree, null, item, 1)
		book_right.add_child(tree)
		var totals := {}
		raw_need(item, 1.0, totals)
		var parts := []
		for it in B.RAW:
			if totals.has(it):
				var q: float = totals[it]
				parts.append("%s %s %s" % [dot(it), ("%d" % int(q)) if is_equal_approx(q, round(q)) else ("%.1f" % q).replace(".", ","), B.item_name(it).to_lower()])
		book_right.add_child(_p(B.t("[b]Raw materials each:[/b]  ") + "   ".join(parts)))
	# ritningar
	for alt in alt_recipes(item):
		book_right.add_child(_group_label(B.t("Blueprint: %s%s") % [B.recipe_name(alt), "" if recipe_known(alt) else B.t(" (not unlocked yet)")]))
		book_right.add_child(Models.icons.recipe_row(alt, 32, 17))
	# vad varan används till
	var uses := []
	for r2 in B.RECIPES:
		var rr: Dictionary = B.RECIPES[r2]
		if rr.inputs.has(item) and not uses.has(rr.output):
			uses.append(rr.output)
	book_right.add_child(_group_label(B.t("Used for")))
	if uses.is_empty():
		book_right.add_child(_p(B.t("Delivered to Norrsken Rymdteknik.") if item == "sondmodul" else (B.t("Delivered to Bergslaget.") if item == "tryckkarl" else (B.t("Delivered to Frostviken Drivmedel. Made in a bottling plant from 1 pressure vessel and 6 litres of biofuel.") if item == "drivcell" else B.t("Nothing yet.")))))
	else:
		var flow := HFlowContainer.new()
		for u in uses:
			flow.add_child(_item_button(u))
		book_right.add_child(flow)
	if item == "plat" or item == "trad" or item == "motor" or item == "stal" or item == "kretskort":
		var extra := {"plat": B.t("builds: machines, belts, drills and containers"), "trad": B.t("builds: machines and drills"),
			"motor": "forskning", "stal": "forskning", "kretskort": "sorterare"}
		book_right.add_child(_p(B.t("[color=#bbbbbb]Also: %s.[/color]") % extra[item]))

# ---------- publikt ----------

# ---------- nätspel ----------

var net_panel: PanelContainer
var net_box: VBoxContainer
var net_key := "-"

func _build_net() -> void:
	net_panel = _panel(Color(0.06, 0.08, 0.1, 0.99))
	_center(net_panel)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(540, 0)
	vb.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = B.t("Play together")
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button(B.t("Close (P)"), func(): show_net(false)))
	vb.add_child(head)
	net_box = VBoxContainer.new()
	net_box.add_theme_constant_override("separation", 8)
	vb.add_child(net_box)
	net_panel.add_child(vb)
	net_panel.visible = false
	root.add_child(net_panel)

func show_net(v: bool) -> void:
	net_panel.visible = v
	if v:
		_close_others(net_panel)
		net_key = "-"
		_update_net()
	else:
		get_viewport().gui_release_focus() # annars tror spelet att man fortfarande skriver

func net_visible() -> bool:
	return net_panel.visible

func _update_net() -> void:
	var n = main.net
	var key := "%s|%s|%s|%d" % [n.active, n.is_host, n.joined, n.rev]
	if key == net_key:
		return
	net_key = key
	for c in net_box.get_children():
		c.queue_free()
	if not n.active:
		net_box.add_child(_p(B.t("Up to four play in the same world. The backpack, the research and the drawing board are shared. The host has the world and saves it.")))
		var nrow := HBoxContainer.new()
		var nl := Label.new()
		nl.text = B.t("Your name:")
		nrow.add_child(nl)
		var ne := LineEdit.new()
		ne.text = n.my_name
		ne.max_length = 16
		ne.custom_minimum_size = Vector2(200, 0)
		ne.text_changed.connect(func(tx): n.my_name = n.clean_name(tx, B.t("Player")))
		nrow.add_child(ne)
		net_box.add_child(nrow)
		net_box.add_child(_h(B.t("Host")))
		net_box.add_child(_p(B.t("The others join the world you are playing now. A copy of your save is put away first.")))
		var hrow := HBoxContainer.new()
		hrow.add_child(_button(B.t("Start as host"), func(): main.host_game()))
		net_box.add_child(hrow)
		net_box.add_child(_h(B.t("Join")))
		net_box.add_child(_p(B.t("Type the address the host sees in this box. Your own game is saved and waits for you until you leave.")))
		var arow := HBoxContainer.new()
		var ae := LineEdit.new()
		ae.text = n.last_addr
		ae.placeholder_text = "t.ex. 192.168.1.20"
		ae.max_length = 60
		ae.custom_minimum_size = Vector2(260, 0)
		ae.text_submitted.connect(func(tx): main.join_game(tx))
		arow.add_child(ae)
		arow.add_child(_button(B.t("Connect"), func(): main.join_game(ae.text)))
		net_box.add_child(arow)
	elif n.is_host:
		net_box.add_child(_h(B.t("You are the host")))
		var addrs: Array = n.local_addresses()
		if addrs.is_empty():
			net_box.add_child(_p(B.t("Can't find an address on the local network. Is the computer connected?")))
		else:
			net_box.add_child(_p(B.t("Your address: [b]%s[/b]") % B.t("[/b] or [b]").join(addrs)))
		net_box.add_child(_p(B.t("[color=#aaaaaa]It works on the same network. Over the internet you need a shared VPN network, or port %d (UDP) opened in the router. The first time, Windows asks whether the game may receive connections.[/color]") % n.PORT))
		net_box.add_child(_p(B.t("Here now: %s") % ", ".join(n.players())))
		var srow := HBoxContainer.new()
		srow.add_child(_button(B.t("Stop hosting"), func(): main.leave_net(), B.t("The others are disconnected. You play on alone.")))
		net_box.add_child(srow)
	elif n.joined:
		net_box.add_child(_h(B.t("You have joined %s") % n.host_name))
		net_box.add_child(_p(B.t("Here now: %s") % ", ".join(n.players())))
		net_box.add_child(_p(B.t("[color=#aaaaaa]The world is saved at the host. Only the host can pause and change the speed.[/color]")))
		var lrow := HBoxContainer.new()
		lrow.add_child(_button(B.t("Leave"), func(): main.leave_net(), B.t("Back to your own game")))
		net_box.add_child(lrow)
	else:
		net_box.add_child(_p(n.note))
		var crow := HBoxContainer.new()
		crow.add_child(_button(B.t("Cancel"), func(): main.leave_net()))
		net_box.add_child(crow)

func show_help(v: bool) -> void:
	help_panel.visible = v
	if v:
		_close_others(help_panel)

func help_visible() -> bool:
	return help_panel.visible

## Hur länge ett meddelande står kvar: längre text, längre tid.
static func message_ms(t: String) -> int:
	return clampi(5000 + 55 * t.length(), 6000, 20000)

static func age_text(ms: int) -> String:
	if ms < 60000:
		return B.t("just now")
	if ms < 3600000:
		return B.t("%d min ago") % (ms / 60000)
	return B.t("%d h ago") % (ms / 3600000)

func _log_add(t: String, error: bool) -> void:
	if not msg_log.is_empty() and msg_log[-1].text == t:
		msg_log[-1].ms = Time.get_ticks_msec()
		return
	msg_log.append({"text": t, "error": error, "ms": Time.get_ticks_msec()})
	while msg_log.size() > 80:
		msg_log.pop_front()

func push_message(t: String) -> void:
	if t == "":
		return
	if order_open:
		for o in B.ORDERS:
			if B.t(o.flavor) == t:
				_log_add(t, false)
				return # beställningens text står redan utfälld i panelen
	for m in messages:
		if m.text == t:
			return
	_log_add(t, false)
	messages.append({"text": t, "until": Time.get_ticks_msec() + message_ms(t), "error": false})
	while messages.size() > 2:
		messages.pop_front()
	_render_messages()

func push_error(t: String) -> void:
	messages = messages.filter(func(m): return not (m.error and m.text == t))
	_log_add(t, true)
	messages.append({"text": t, "until": Time.get_ticks_msec() + 3500, "error": true})
	while messages.size() > 3:
		messages.pop_front()
	_render_messages()

func design_name() -> String:
	return name_edit.text if name_edit != null and is_instance_valid(name_edit) else ""

## I nätspel delar alla samma ritbord. Står någon annan där och det finns något på det
## krävs ett andra klick innan det ersätts. Sant om det är fritt fram.
var _replace_ok_ms := 0
var _replace_what := ""

func bench_free(what: String) -> bool:
	var mates: Array = main.bench_mates()
	if mates.is_empty() or not main.s.bench_has_content():
		return true
	var now := Time.get_ticks_msec()
	if _replace_what == what and now - _replace_ok_ms < 6000:
		_replace_what = ""
		return true
	_replace_what = what
	_replace_ok_ms = now
	push_message(B.t("%s is working at the drawing board, and you share it. Click once more to replace what is there.") % B.t(" and ").join(mates))
	return false

func open_module(id: String) -> void:
	var s = main.s
	if s.bench.editing != id and not bench_free("open:" + id):
		return
	if s.bench_has_content() and s.bench.editing != id:
		push_message(B.t("The drawing board had an unsaved draft – it was replaced."))
	main.act("open_module", [id]) # main._done går in i ritbordet när modulen är öppnad

func show_preview(pv: Dictionary) -> void:
	var lines := [B.t("[font_size=20][b]Seal again – %s[/b][/font_size]") % B.tname(main.s.get_module(pv.module_id).name)]
	for r in pv.rates:
		var col := "#5cc489" if r.after > r.before + 0.01 else ("#ff7a6a" if r.after < r.before - 0.01 else "#cccccc")
		lines.append(B.t("%s %s: %.1f/min → [color=%s][b]%.1f/min[/b][/color]") % [dot(r.item), B.item_name(r.item), r.before, col, r.after])
	lines.append(B.t("Copies in the world: [b]%d[/b]") % pv.copies)
	lines.append(B.t("Cost per copy: %s") % cost_bb(pv.cost_per_copy))
	if pv.port_changes.size() > 0:
		lines.append(B.t("[color=#ffb347]%d port(s) move or disappear – belts in the world may need to be re-laid.[/color]") % pv.port_changes.size())
	if pv.new_ports > 0:
		lines.append(B.t("[color=#ffb347]%d new port(s) – the copies need new belts to them.[/color]") % pv.new_ports)
	if pv.blocked > 0:
		lines.append(B.t("[color=#ff7a6a]%d copies have no room and stay on the old version.[/color]") % pv.blocked)
	if pv.removed.size() > 0:
		lines.append(B.t("[color=#aaaaaa]%d port(s) without flow are removed.[/color]") % pv.removed.size())
	lines.append(B.t("\n[i]Update all:[/i] a wave goes over the copies and each copy pays the difference. [i]Fork:[/i] a new module, the copies are left untouched."))
	preview_label.text = "\n".join(lines)
	preview_panel.visible = true

func hide_preview() -> void:
	preview_panel.visible = false

func refresh_all() -> void:
	refresh_top()
	refresh_tools()
	context_key = ""
	refresh_context()
	_update_texts()

# ---------- verktygsrad ----------

func palette() -> Array:
	var s = main.s
	var out := []
	if main.view == "floor":
		# Grupperad ordning: välj · band och sortering · borr · kraft · lager och mark · lärling,
		# och sist de egna containrarna ur biblioteket, så att de inte blandas in bland husen.
		out.append({"label": B.t("Select / mine"), "tool": {"kind": "select"}})
		out.append({"label": B.t("Belt"), "tool": {"kind": "belt"}})
		out.append({"label": B.t("Belt bridge"), "tool": {"kind": "bridge"}})
		out.append({"label": B.t("Splitter"), "tool": {"kind": "splitter"}})
		out.append({"label": B.t("Sorter"), "tool": {"kind": "sorter", "filter": main.sorter_filter}})
		out.append({"label": B.t("Drill"), "tool": {"kind": "drill"}})
		for pt in ["pole", "vind", "vedpanna", "kolkraft"]:
			out.append({"label": B.t(B.POWER[pt].name), "tool": {"kind": "power", "ptype": pt}})
		if s.has_unlock("sol"):
			out.append({"label": B.t("Solar panel"), "tool": {"kind": "power", "ptype": "sol"}})
		if s.has_unlock("biokraft"):
			out.append({"label": B.t("Bio plant"), "tool": {"kind": "power", "ptype": "biokraft"}})
		out.append({"label": B.t("Storage"), "tool": {"kind": "lager"}})
		if s.has_unlock("odling"):
			out.append({"label": B.t("Planter bed"), "tool": {"kind": "odling"}})
		if s.has_unlock("skordare"):
			out.append({"label": B.t("Harvester"), "tool": {"kind": "vatska", "vt": "skordare"}})
		if s.has_unlock("vatska"):
			# ett verktyg för alla vätskedelar; ▾ säger att ett klick öppnar menyn med alla delarna
			out.append({"label": B.t(B.FLUID_PARTS[main.fluid_part].name) + " ▾", "tool": {"kind": "vatska", "vt": main.fluid_part}})
		if s.has_unlock("rela"):
			out.append({"label": B.t("Field relay"), "tool": {"kind": "rela"}})
		out.append({"label": B.t("Apprentice"), "tool": {"kind": "robot"}})
		for m in s.library:
			if out.size() >= 18:
				break
			out.append({"label": B.tname(m.name), "tool": {"kind": "copy", "module_id": m.id}})
	elif s.bench_level() >= 2:
		# en hall: band och containrar, inga maskiner
		out.append({"label": B.t("Select"), "tool": {"kind": "select"}})
		out.append({"label": B.t("Belt"), "tool": {"kind": "belt"}})
		out.append({"label": B.t("Splitter"), "tool": {"kind": "splitter"}})
		out.append({"label": B.t("Sorter"), "tool": {"kind": "sorter", "filter": main.sorter_filter}})
		out.append({"label": B.t("Belt bridge"), "tool": {"kind": "bridge"}})
		for m in s.library:
			if out.size() >= 12:
				break
			if s.module_level(m.id) < s.bench_level():
				out.append({"label": B.tname(m.name), "tool": {"kind": "copy", "module_id": m.id}})
		if s.has_unlock("slutmontering"):
			out.append({"label": B.t("Final assembly"), "tool": {"kind": "machine", "mtype": "slutmontering"}})
		out.append({"label": B.t("In port"), "tool": {"kind": "inport"}})
		out.append({"label": B.t("Out port"), "tool": {"kind": "outport"}})
	else:
		out.append({"label": B.t("Select / fill hatch"), "tool": {"kind": "select"}})
		out.append({"label": B.t("Belt"), "tool": {"kind": "belt"}})
		out.append({"label": B.t("Splitter"), "tool": {"kind": "splitter"}})
		out.append({"label": B.t("Sorter"), "tool": {"kind": "sorter", "filter": main.sorter_filter}})
		out.append({"label": B.t("Belt bridge"), "tool": {"kind": "bridge"}})
		var mts := ["press", "dragverk", "ugn", "montering"]
		if s.has_unlock("smaltverk"):
			mts.insert(3, "smaltverk")
		if s.has_unlock("slipverk"):
			mts.insert(mts.size() - 1, "slipverk")
		if s.has_unlock("plantskola"):
			mts.insert(mts.size() - 1, "plantskola")
		for mt in mts:
			var t := {"kind": "machine", "mtype": mt}
			if mt == "montering":
				t.recipe = main.recipe
			out.append({"label": B.t(B.MACHINES[mt].name), "tool": t})
		if s.phase == "floor":
			out.append({"label": B.t("In port"), "tool": {"kind": "inport"}})
			out.append({"label": B.t("Out port"), "tool": {"kind": "outport"}})
	return out

## Rörknappen öppnar menyn med alla vätskedelar. Delar med egen knapp (skördaren) väljs direkt.
static func tool_opens_menu(t: Dictionary) -> bool:
	return t.kind == "vatska" and not B.FLUID_PARTS[t.vt].get("own", false)

func _same_tool(a: Dictionary, b: Dictionary) -> bool:
	if a.kind == "vatska" and b.kind == "vatska":
		# rörknappen står för alla delar i menyn; en del med egen knapp är bara sig själv
		return tool_opens_menu(a) == tool_opens_menu(b) and (tool_opens_menu(a) or a.vt == b.vt)
	return a.kind == b.kind and a.get("mtype", "") == b.get("mtype", "") and a.get("ptype", "") == b.get("ptype", "") and a.get("module_id", "") == b.get("module_id", "")

var _tool_styles := {}
var _tool_rows := [] # verktygen som kostar något: {"button", "cost", "labels", "tool", "label"}
var _tool_have_t := 0.0

## Vad verktyget gör, i en mening. Samma ord som i rutan för det man pekar på.
static func tool_about(t: Dictionary) -> String:
	match t.kind:
		"select": return B.t("Select what stands in the world. Hold on ore or a tree to mine and chop.")
		"belt": return B.t("Moves items in the direction of the arrow, 120 items/min.")
		"bridge": return B.t("Two belts cross without mixing.")
		"splitter": return B.t("Distributes straight ahead, left and right in turn.")
		"sorter": return B.t("The chosen item goes left, everything else straight ahead.")
		"drill": return B.t("Mines the ore it stands on and puts it on the belt in front. Draws %d kW.") % B.POWER_DRILL_KW
		"lager": return B.t("Holds %d stacks. Belts and apprentices leave items here, and builds are paid from storages within reach.") % B.LAGER_SLOTS
		"rela": return B.t("Gives remote control within %d tiles when powered. Draws %d kW.") % [int(B.RELAY_RADIUS), B.RELAY_KW]
		"odling": return B.t("Four saplings grow into sap trees here. Click to harvest and plant. Harvesting wears the soil.")
		"vatska": return B.t("A click opens the menu with every pipe part: pipe, bridge, tank, pump and the machines.") + "\n" + fluid_about(str(t.get("vt", "ror")))
		"robot": return B.t("An apprentice that mines ore, refuels power plants or builds build sites for you.")
		"copy": return B.t("A copy of the container in the library. Draws %d kW per machine in it.") % B.POWER_MACHINE_KW
		"inport": return B.t("An item enters the box here.")
		"outport": return B.t("An item leaves the box here.")
		"machine": return machine_about(str(t.get("mtype", "")))
		"power":
			var d: Dictionary = B.POWER[t.ptype]
			match t.ptype:
				"pole": return B.t("Supplies drills and containers within %d tiles. Connects to poles and power plants within %d tiles.") % [B.POWER_REACH, B.POWER_WIRE]
				"vind", "sol": return B.t("Gives %d kW. Always runs and needs no fuel.") % d.kw
				"biokraft": return B.t("Gives %d kW. Burns biofuel from a pipe or a tank next to it.") % d.kw
				"vedpanna": return B.t("Gives %d kW. Fired with wood, by hand or by belt.") % d.kw
				"kolkraft": return B.t("Gives %d kW. Fired with coal, or wood if the coal runs out.") % d.kw
	return ""

## Vad en del i vätskesystemet gör, i en eller två meningar.
static func fluid_about(vt: String) -> String:
	var d: Dictionary = B.FLUID_PARTS[vt]
	match vt:
		"ror": return B.t("Carries one liquid. Pipes, tanks and pumps that touch share what is in them. Drag to lay a line.")
		"rorbro": return B.t("A pipe that also reaches another pipe bridge two tiles away, straight across a belt or another pipe.")
		"tank": return B.t("Holds %d litres of one liquid.") % int(d.cap)
		"pump": return B.t("Must stand at a lake. Pumps %d litres of water a minute into the pipe next to it. Draws %d kW.") % [B.PUMP_RATE * 60, int(d.kw)]
		"post": return B.t("Waters planter beds within %d tiles with water from the pipe next to it, so the soil recovers faster.") % B.POST_RADIUS + " " + B.t("With nutrient in the pipe instead of water, the trees also grow twice as fast.")
		"skordare": return B.t("Tends the planter beds within %d tiles by itself: harvests ripe trees and plants saplings. Saplings come by belt or by hand, and the bark goes out on a belt or into a storage next to it. Draws %d kW.") % [B.HARVEST_RADIUS, int(d.kw)]
		"tappverk": return B.t("Fills a pressure vessel with %d litres of biofuel from the pipe next to it. The fuel cell goes out on a belt or into a storage next to it. Draws %d kW.") % [int(d.ins.biodrivmedel), int(d.kw)]
		"smaltare": return B.t("Melts 1 ice into %d litres of water. Ice comes by belt or by hand. Draws %d kW.") % [int(d.outs.vatten), int(d.kw)]
		"fraktionator": return B.t("Gets tar resin, biofuel and nutrient out of raw sap and water, all at once. It stands still when any of the three has no room. Give it one pipe for each liquid, and mark the empty ones so it knows what goes where. Draws %d kW.") % int(d.kw)
		"spjalkare": return B.t("Turns one liquid into another, or tar resin into solid resin. Choose what in the panel. Draws %d kW.") % int(d.kw)
		"ventil": return B.t("Lets liquid through in the direction of the arrow, but only what is above the limit in the pipes behind it. Sends the surplus of a full tank on to something that can use it.")
		"extraktor": return B.t("Presses %d litres of raw sap from %d sap bark. Bark comes by belt or by hand, and the sap goes into the pipe next to it. Draws %d kW.") % [int(d.outs.rasav), int(d.solid.savbark), int(d.kw)]
		"destillator": return B.t("Makes %d litres of biofuel from %d litres of raw sap. It needs two pipes: one with sap in, and an empty one for the fuel. Draws %d kW.") % [int(d.outs.biodrivmedel), int(d.ins.rasav), int(d.kw)]
	return ""

## Rutan för en del i vätskesystemet: vad den gör, vad som finns i rören intill och varför den står.
func _fluid_text(e: Dictionary) -> String:
	var s = main.s
	var d: Dictionary = B.FLUID_PARTS[e.vt]
	var lines := ["[b]%s[/b]" % B.t(d.name), fluid_about(e.vt)]
	if d.get("harvest", false):
		# skördaren har inga rör: den säger hur många bäddar den når, vad den har i sig och varför den står
		var hb: Array = s.harvester_beds(e)
		lines.append(B.t("Reaches %d planter beds, %d ripe trees right now.") % [hb.size(), hb.reduce(func(a, b): return a + Game.bed_ripe(b), 0)] if not hb.is_empty() else B.t("[color=#ffb060]No planter bed within reach. Move it closer.[/color]"))
		for it in e.get("out", {}):
			lines.append(B.t("%s Ready: %d %s") % [dot(it), int(e.out[it]), B.item_name(it).to_lower()])
		lines.append("%s %s: %d" % [dot("savskott"), B.item_name("savskott"), int(e.buf.get("savskott", 0))])
		match str(e.get("st", "")):
			"work": lines.append(B.t("[color=#8fe36b]Working.[/color]"))
			"wait": lines.append(B.t("[color=#aaaaaa]Nothing to do right now: no ripe trees, and no saplings to plant.[/color]") if not hb.is_empty() else "")
			"full": lines.append(B.t("[color=#ffb060]Full of bark. Put a belt or a storage next to it.[/color]"))
		return "\n".join(lines.filter(func(l): return l != "")) + _power_text(e)
	if d.get("machine", false):
		lines.append(fluid_recipe_text(Grid.fluid_recipe(e)))
		for it in e.get("out", {}):
			lines.append(B.t("%s Ready: %d %s") % [dot(it), int(e.out[it]), B.item_name(it).to_lower()])
	if d.get("valve", false):
		lines.append(valve_mode_text(int(e.get("mode", 0))))
	for it in d.get("solid", {}):
		lines.append("%s %s: %d" % [dot(it), B.item_name(it), int(e.buf.get(it, 0))])
	var nets: Array = s.nets_at(e)
	for net in nets:
		if net.kind == "":
			lines.append(B.t("Empty pipes: room for %d litres of any liquid.") % int(net.cap))
		else:
			lines.append(B.t("[color=#%s]■[/color] %s: %d of %d litres") % [B.FLUIDS[net.kind].color.to_html(false), B.fluid_name(net.kind), int(net.amount), int(net.cap)])
	if nets.is_empty() and not s.fluid_member(e):
		lines.append(B.t("[color=#ffb060]No pipe next to it.[/color]"))
	match str(e.get("st", "")):
		"work": lines.append(B.t("[color=#8fe36b]Working.[/color]"))
		"wait": lines.append(B.t("[color=#ffb060]Waiting for something to work with.[/color]"))
		"full": lines.append(B.t("[color=#ffb060]Nowhere to put the liquid. Connect an empty pipe or a tank, or use what is there.[/color]"))
	return "\n".join(lines) + (_power_text(e) if d.has("kw") else "")

## "6 L råsav + 4 L vatten → 2 L tjärharts + 3 L biodrivmedel (6 s)"
static func fluid_recipe_text(rc: Dictionary) -> String:
	var a := []
	var b := []
	for it in rc.get("solid", {}):
		a.append("%d %s" % [int(rc.solid[it]), B.item_name(it).to_lower()])
	for f in rc.ins:
		a.append(B.t("%d L %s") % [int(rc.ins[f]), B.fluid_name(f).to_lower()])
	for f in rc.outs:
		b.append(B.t("%d L %s") % [int(rc.outs[f]), B.fluid_name(f).to_lower()])
	for it in rc.get("items", {}):
		b.append("%d %s" % [int(rc.items[it]), B.item_name(it).to_lower()])
	return B.t("%s → %s (%d s)") % [" + ".join(a), " + ".join(b), int(rc.seconds)]

static func valve_mode_text(mode: int) -> String:
	var lim: int = B.VALVE_MODES[clampi(mode, 0, B.VALVE_MODES.size() - 1)]
	return B.t("One-way valve: lets everything through") if lim == 0 else B.t("Overflow: lets through what is above %d %%") % lim

func _fluid_row() -> HBoxContainer:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = B.t("Build:")
	r.add_child(l)
	var opts := []
	for vt in B.FLUID_PARTS:
		if not main.s.tool_unlocked({"kind": "vatska", "vt": vt}) or B.FLUID_PARTS[vt].get("own", false):
			continue
		opts.append([vt, "%s · %s" % [B.t(B.FLUID_PARTS[vt].name), B.cost_label(B.FLUID_PARTS[vt].cost)]])
	r.add_child(_options(opts, main.fluid_part, func(v):
		main.fluid_part = v
		main.set_tool({"kind": "vatska", "vt": v})
		refresh_tools()))
	return r

static func _and(parts: Array) -> String:
	if parts.size() < 2:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + B.t(" and ") + parts[-1]

## Vad en maskin på bänken gör, uträknat ur dess recept: "Gör plåt av metall och folie av koppar."
static func machine_about(mtype: String) -> String:
	var m = B.MACHINES.get(mtype)
	if m == null:
		return B.t("A machine on the bench.")
	var out := []
	if m.has("by_input"):
		var ps := []
		for src in m.by_input:
			var r = B.RECIPES.get(m.by_input[src])
			ps.append(B.t("%s from %s") % [B.item_name(r.output if r != null else m.by_input[src]).to_lower(), B.item_name(src).to_lower()])
		out.append(B.t("Makes %s. It retools itself for what comes in.") % _and(ps))
	elif m.has("recipes"):
		var names := []
		for rid in m.recipes:
			var nm: String = B.item_name(B.RECIPES[rid].output).to_lower()
			if not names.has(nm):
				names.append(nm)
		out.append(B.t("Assembles the recipe you choose: %s.") % _and(names))
	elif B.RECIPES.has(m.get("fixed", "")):
		var r2: Dictionary = B.RECIPES[m.fixed]
		var ins := []
		for it in r2.inputs:
			ins.append(B.item_name(it).to_lower())
		out.append(B.t("Makes %s from %s.") % [B.item_name(r2.output).to_lower(), _and(ins)])
	if int(m.w) * int(m.h) > 1:
		out.append(B.t("Takes %d × %d tiles.") % [m.w, m.h])
	if m.get("hall_only", false):
		out.append(B.t("Can only be placed in a hall."))
	return " ".join(out)

## Hjälprutan för ett verktyg: namn, vad det gör, vad det kostar och vad som fattas.
static func tool_tip(label: String, about: String, cost: String, missing: Dictionary, unlocked := true) -> String:
	var lines := [label]
	if about != "":
		lines.append(about)
	if not unlocked:
		lines.append(B.t("Locked: research it (F)."))
	elif cost != "":
		lines.append(B.t("Costs: %s") % cost)
	if not missing.is_empty():
		lines.append(B.t("You are missing: %s") % B.cost_label(missing))
	return "\n".join(lines)

## Vad som fattas för att betala kostnaden, givet vad som finns: {vara: antal}.
static func missing_of(cost: Dictionary, have: Dictionary) -> Dictionary:
	var out := {}
	for it in cost:
		var lack: int = int(cost[it]) - int(have.get(it, 0))
		if lack > 0:
			out[it] = lack
	return out

## Priset blir rött för det som fattas, och hjälprutan säger vad. Räknas om tre gånger i sekunden.
func _update_tool_costs(dt: float) -> void:
	_tool_have_t -= dt
	if _tool_have_t > 0.0 or _tool_rows.is_empty():
		return
	_tool_have_t = 0.3
	var s = main.s
	var have := {}
	for r in _tool_rows:
		if not is_instance_valid(r.button):
			continue
		for it in r.cost:
			if not have.has(it):
				have[it] = s.have(it)
		var miss := missing_of(r.cost, have)
		for it in r.labels:
			var col := Color("ff8576") if miss.has(it) else Color(1, 1, 1, 0.9)
			var l: Label = r.labels[it]
			if l.get_theme_color("font_color") != col:
				l.add_theme_color_override("font_color", col)
		var tip := tool_tip(r.label, tool_about(r.tool), B.cost_label(r.cost), miss)
		if r.button.tooltip_text != tip:
			r.button.tooltip_text = tip

func refresh_tools() -> void:
	if tools_box == null:
		return
	if _tool_styles.is_empty():
		_tool_styles = {
			"normal": _flat(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.16), 3, 4),
			"hover": _flat(Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.34), 3, 4),
			"pressed": _flat(Color(ACCENT, 0.3), ACCENT, 3, 4),
			"hover_pressed": _flat(Color(ACCENT, 0.4), ACCENT, 3, 4),
			"disabled": _flat(Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.07), 3, 4),
		}
	for c in tools_box.get_children():
		tools_box.remove_child(c)
		c.queue_free()
	_tool_rows = []
	_fit_tools()
	_tool_have_t = 0.0
	var s = main.s
	var pal := palette()
	for i in pal.size():
		var p: Dictionary = pal[i]
		var unlocked: bool = s.tool_unlocked(p.tool)
		var cost := ""
		var cdict := {}
		if unlocked:
			var c: Dictionary = s.tool_cost(p.tool)
			if p.tool.kind == "copy" and (s.free_copies > 0 or main.view == "bench"):
				cost = B.t("free") if main.view != "bench" else ""
			elif not c.is_empty():
				cost = B.cost_label(c)
				for it in c:
					if int(c[it]) > 0:
						cdict[it] = int(c[it])
		var full_cost := cost
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		var key := "" if i >= 10 else str((i + 1) % 10)
		# priset står som ikoner i en egen rad längst ner i knappen; texten lämnar plats åt den
		b.text = "%s  %s\n%s" % [key, p.label, " " if not cdict.is_empty() else (cost if unlocked else B.t("locked"))]
		b.disabled = not unlocked
		b.toggle_mode = true
		b.button_pressed = _same_tool(main.tool, p.tool)
		b.add_theme_font_size_override("font_size", 13)
		b.custom_minimum_size = Vector2(maxf(96.0, 12.0 + 33.0 * cdict.size()), 96)
		if not cdict.is_empty():
			var row := HBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 1)
			row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			row.offset_top = -23
			row.offset_bottom = -5
			var labels := {}
			for it in cdict:
				var ic := TextureRect.new()
				ic.texture = item_icon(it)
				ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ic.custom_minimum_size = Vector2(16, 16)
				ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(ic)
				var cl := Label.new()
				cl.text = "%d " % cdict[it]
				cl.add_theme_font_size_override("font_size", 12)
				cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(cl)
				labels[it] = cl
			b.add_child(row)
			_tool_rows.append({"button": b, "cost": cdict, "labels": labels, "tool": p.tool, "label": p.label})
		for stn in _tool_styles: # smalare marginaler än andra knappar: tretton verktyg ska få plats på bredden
			b.add_theme_stylebox_override(stn, _tool_styles[stn])
		if p.tool.kind == "copy":
			# egna containrar ur biblioteket: blå ram, så att de syns mot husen som spelet ger
			b.add_theme_stylebox_override("normal", _flat(Color(0.35, 0.6, 1.0, 0.09), Color(0.5, 0.72, 1.0, 0.5), 3, 4))
			b.add_theme_stylebox_override("hover", _flat(Color(0.35, 0.6, 1.0, 0.2), Color(0.6, 0.8, 1.0, 0.8), 3, 4))
		b.icon = Models.icons.tool_icon(p.tool)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 54)
		if not unlocked:
			b.modulate = Color(1, 1, 1, 0.55)
		b.tooltip_text = tool_tip(p.label, tool_about(p.tool), full_cost if unlocked else "", {}, unlocked)
		var t: Dictionary = p.tool
		b.pressed.connect(func():
			main.play("click", -14.0)
			if tool_opens_menu(t):
				_show_fluid_menu(b) # tank, pump och maskinerna göms inte: klicket visar alla delarna
			else:
				main.set_tool(t))
		tools_box.add_child(b)
	var dirs := [B.t("north"), B.t("east"), B.t("south"), B.t("west")]
	var where := B.t("Workbench") if main.view == "bench" and s.phase == "bench" else (B.t("Drawing board") if main.view == "bench" else B.t("World"))
	var kind: String = main.tool.kind
	tools_info.text = B.t("%s · %s%s · H: all keys") % [
		where, B.t("facing: %s · ") % dirs[main.rot] if kind != "select" and kind != "robot" else "",
		tool_hint(kind, main.view == "floor", s.has_unlock("robot"))]

## Menyn bakom rörknappen: alla vätskedelar med ikon, namn och pris. Valet blir verktyget i handen.
func _show_fluid_menu(b: Button) -> void:
	var pm := PopupMenu.new()
	pm.add_theme_constant_override("icon_max_width", 26)
	var vts := []
	for vt in B.FLUID_PARTS:
		if main.s.tool_unlocked({"kind": "vatska", "vt": vt}) and not B.FLUID_PARTS[vt].get("own", false):
			vts.append(vt)
	for i in vts.size():
		var vt: String = vts[i]
		pm.add_item("%s · %s" % [B.t(B.FLUID_PARTS[vt].name), B.cost_label(B.FLUID_PARTS[vt].cost)], i)
		pm.set_item_icon(i, Models.icons.tool_icon({"kind": "vatska", "vt": vt}))
	pm.index_pressed.connect(func(i):
		var vt2: String = vts[i]
		main.fluid_part = vt2
		main.play("click", -14.0)
		main.set_tool({"kind": "vatska", "vt": vt2})
		refresh_tools())
	pm.popup_hide.connect(func():
		refresh_tools() # knappen släpper trycket om man ångrar sig
		pm.queue_free())
	add_child(pm)
	var gr := b.get_global_rect()
	pm.popup(Rect2i(Vector2i(gr.position), Vector2i.ZERO))
	pm.position = Vector2i(int(gr.position.x), int(gr.position.y) - pm.size.y - 4) # ovanför knappen

## Tipsraden under verktygen: bara det som gäller verktyget du håller. Resten står i hjälpen (H).
static func tool_hint(kind: String, in_world: bool, robots: bool) -> String:
	if kind == "select":
		if in_world:
			return B.t("Left: select, or hold on ore and trees to mine · Right-click: demolish · Ctrl+Z: undo demolition")
		return B.t("Left: select · Right-click: demolish · Ctrl+Z: undo demolition")
	if kind == "robot":
		return B.t("Left: place the apprentice · Esc: put away")
	var t := B.t("Left: build · R: rotate · Right-click: demolish · Esc: put away")
	if in_world and robots:
		t += B.t(" · Shift+click: let an apprentice build")
	return t

# ---------- sammanhangspanel ----------

func refresh_context() -> void:
	if context_box == null:
		return
	var s = main.s
	var sel = s.grid_of(main.view).find_id(main.selected_id) if main.selected_id >= 0 else null
	var key := "%s|%s|%s|%s|%d|%s|%s|%s|%d|%s" % [main.view, s.phase, str(s.bench.editing), s.bench.name, s.library.size(),
		str(sel.id if sel else -1), str(sel.get("recipe", "") if sel else ""), main.tool.kind, s.unlocks.size(), str(s.bench.frame)]
	if s.in_car and s.beds.has(s.me):
		var td = s.truck_depot()
		key += "|flak%d|%d|%d|%d" % [hash(s.beds[s.me]), hash(s.store), td.id if td != null else -1, hash(td.get("inv", {})) if td != null else 0]
	key += "|%s|%s|%s|%d|%d|%s|%s" % [str(s.sites_missing()) if not s.sites.is_empty() else "", lib_open, main.robot_key(), s.templates.size(), s.sites.size(), str(main.tool.get("tid", "")) + str(main.tool.get("module_id", "")), ",".join(main.bench_mates())]
	if sel != null and sel.kind == "sink" and sel.get("role", "") == "depot":
		key += "|%d|%d" % [hash(sel.get("inv", {})), hash(s.store)]
		for it in sel.get("want", {}):
			key += "|" + str(s.haul_status(sel, it))
	for m in s.library:
		key += "|%s%d" % [m.name, m.versions.size()]
	key += "|%d|%d" % [s.free_copies, s.world.entities.filter(func(e): return e.kind == "instance").size()]
	if key == context_key:
		return
	context_key = key
	for c in context_box.get_children():
		c.queue_free()
	name_edit = null
	if main.view == "bench":
		_context_bench(sel)
	else:
		_context_floor(sel)
	context_panel.visible = context_box.get_child_count() > 0
	_update_chore_markers()

const CHORE_LABEL_NAMES := {"text": "Marks in the world: number and text", "nummer": "Marks in the world: number only", "av": "Marks in the world: off"}

## Växlar hur sysslans steg märks ut i världen: nummer med text, bara nummer, eller inte alls.
func _chore_labels_button() -> Button:
	var b := _button(B.t(CHORE_LABEL_NAMES[main.chore_labels]), func():
		main.chore_labels = main.CHORE_LABELS[(main.CHORE_LABELS.find(main.chore_labels) + 1) % main.CHORE_LABELS.size()]
		context_key = ""
		refresh_context(), B.t("Switch how the steps of the chore are marked in the world: number and text, number only, or nothing"))
	b.add_theme_font_size_override("font_size", 13)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b

## Markeringarna i världen följer panelen: den valda lärlingens syssla, eller stegen som visas just nu.
func _update_chore_markers() -> void:
	var s = main.s
	if main.view == "bench":
		main.hide_chore_markers()
		return
	if main.teach != null:
		main.show_chore_markers(main.teach.steps)
		return
	var rb = s.robot_by_id(main.selected_robot) if main.selected_robot >= 0 else null
	var ch = s.chore_by_id(rb.chore) if rb != null and rb.chore != "" else null
	main.show_chore_markers(ch.steps if ch != null else [])

var lib_open := true # biblioteket i sammanhangspanelen: utfällt eller hopfällt

func _small(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	return l

func _h(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 17)
	return l

func _p(text: String) -> RichTextLabel:
	var r := _rich(356)
	r.text = text
	r.add_theme_font_size_override("normal_font_size", 14)
	r.add_theme_font_size_override("bold_font_size", 14)
	return r

## Vad en form (press, dragverk, ugn) gör av olika råvaror.
func _verbs_text(mtype: String) -> String:
	var by: Dictionary = B.MACHINES[mtype].get("by_input", {})
	var parts := []
	for it in by:
		var rid: String = by[it]
		if B.GATED_VERBS.has(rid) and not main.s.has_unlock("recipe:" + rid):
			continue
		if it == "kol" and not main.s.has_unlock("kol"):
			continue
		var r: Dictionary = B.RECIPES[rid]
		parts.append("%s → %s" % [B.item_name(it).to_lower(), B.item_name(r.output).to_lower()])
	if parts.size() < 2:
		return ""
	return B.t("\n[color=#aaaaaa]Retools itself for the raw material: %s[/color]") % ", ".join(parts)

func _recipe_options() -> Array:
	var s = main.s
	var items := []
	for r in B.MACHINES.montering.recipes:
		if s.has_unlock("recipe:" + r):
			items.append([r, "%s  (%s)" % [B.recipe_name(r), recipe_text(r)]])
	return items

## Receptets insatsvaror som text: "1 plåt + 3 tråd".
static func recipe_text(rid: String) -> String:
	var r: Dictionary = B.RECIPES[rid]
	var parts := []
	for it in r.inputs:
		parts.append("%d %s" % [r.inputs[it], B.item_name(it).to_lower()])
	return " + ".join(parts)

## Receptet med ikoner och takt, för sammanhangspanelen.
func _recipe_block(rid) -> void:
	if rid == null or not B.RECIPES.has(rid):
		return
	var r: Dictionary = B.RECIPES[rid]
	context_box.add_child(Models.icons.recipe_row(rid, 30, 16))
	context_box.add_child(_p(B.t("[color=#bbbbbb]Requires %s. Gives %d %s in %d s, that is %.0f/min.[/color]") % [
		recipe_text(rid), r.count, B.item_name(r.output).to_lower(), r.seconds, 60.0 / r.seconds * r.count]))
	context_box.add_child(_button(B.t("Show in the recipe book (K)"), func(): show_book(true, r.output)))

func _item_options(only_raw := false) -> Array:
	var items := []
	for it in (B.RAW if only_raw else B.ITEMS):
		items.append([it, B.item_name(it)])
	return items

func _context_bench(sel) -> void:
	var s = main.s
	if s.phase == "bench":
		context_box.add_child(_h(B.t("Workbench")))
		context_box.add_child(_p(B.t("Click a hatch to put in ore from the backpack. Belts from drills in the world can also feed the hatches (the arrows on the left side of the bench). What reaches [b]Stores[/b] ends up in the backpack.")))
		if s.has_unlock("floor"):
			context_box.add_child(_button(B.t("Seal the bench"), func(): main.do_seal(), B.t("Everything on the bench becomes a container")))
		else:
			context_box.add_child(_p(B.t("[color=#aaaaaa]Sealing is unlocked when 20 motors are delivered.[/color]")))
	else:
		var is_hall: bool = s.bench_level() >= 2
		context_box.add_child(_h((B.t("Drawing board – hall: ") if is_hall else B.t("Drawing board – ")) + (B.tname(s.bench.name) if s.bench.editing != null else (B.t("new draft") if not is_hall else B.t("new")))))
		var hb := HBoxContainer.new()
		hb.add_child(Label.new())
		hb.get_child(0).text = B.t("Name:")
		name_edit = LineEdit.new()
		name_edit.text = s.bench.name
		name_edit.custom_minimum_size = Vector2(220, 0)
		name_edit.text_submitted.connect(func(t):
			if s.bench.editing != null:
				main.act("rename_module", [s.bench.editing, t.left(40)])
			else:
				refresh_all())
		hb.add_child(name_edit)
		context_box.add_child(hb)
		var row := HBoxContainer.new()
		row.add_child(_button(B.t("Seal") if s.bench.editing == null else B.t("Seal again"), func(): main.do_seal()))
		row.add_child(_button(B.t("New draft"), func():
			if bench_free("new_design"):
				main.act("new_design"), B.t("An empty drawing board for a container of machines")))
		if s.has_unlock("hall"):
			row.add_child(_button(B.t("New hall"), func():
				if bench_free("new_hall"):
					main.act("new_hall"), B.t("A bigger drawing board where you place containers instead of machines")))
		context_box.add_child(row)
		var mates: Array = main.bench_mates()
		if not mates.is_empty():
			context_box.add_child(_p(B.t("[color=#ffd75a]%s is at the drawing board too. You are changing the same board.[/color]") % B.t(" and ").join(mates)))
		var fr: Vector2i = s.bench.frame
		var frow := HBoxContainer.new()
		var fl := Label.new()
		fl.text = B.t("Frame %d×%d  →  box %d×%d   ") % [fr.x, fr.y, Grid.box_size(fr).x, Grid.box_size(fr).y]
		frow.add_child(fl)
		frow.add_child(_button("B−", func(): main.act("set_frame", [fr.x - 1, fr.y]), B.t("Narrower frame")))
		frow.add_child(_button("B+", func(): main.act("set_frame", [fr.x + 1, fr.y]), B.t("Wider frame")))
		frow.add_child(_button("H−", func(): main.act("set_frame", [fr.x, fr.y - 1]), B.t("Lower frame")))
		frow.add_child(_button("H+", func(): main.act("set_frame", [fr.x, fr.y + 1]), B.t("Taller frame")))
		context_box.add_child(frow)
		var prow := HBoxContainer.new()
		var pl := Label.new()
		pl.text = B.t("In port:")
		prow.add_child(pl)
		prow.add_child(_options(_item_options(), main.inport_item, func(v):
			main.inport_item = v
			main.set_tool({"kind": "inport"})))
		context_box.add_child(prow)
		if is_hall:
			# alla containrar i biblioteket: verktygsraden rymmer bara de första
			context_box.add_child(_h(B.t("Containers (%d)") % s.library.filter(func(m): return s.module_level(m.id) < s.bench_level()).size()))
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 6)
			flow.add_theme_constant_override("v_separation", 6)
			for m in s.library:
				if s.module_level(m.id) >= s.bench_level():
					continue
				var mid: String = m.id
				var card: Dictionary = m.versions[-1].card
				var gives := ", ".join(card.outputs.map(func(o): return "%s %.0f/min" % [B.t(B.ITEM_INFO[o.item].name), o.rate]))
				var needs := ", ".join(card.inputs.map(func(i): return "%s %.0f/min" % [B.t(B.ITEM_INFO[i.item].name), i.rate]))
				var cb := _button(B.tname(m.name), func(): main.set_tool({"kind": "copy", "module_id": mid}), B.t("Gives: %s\nNeeds: %s") % [gives, needs if needs != "" else B.t("nothing")])
				cb.toggle_mode = true
				cb.button_pressed = main.tool.kind == "copy" and main.tool.get("module_id", "") == mid
				flow.add_child(cb)
			context_box.add_child(flow)
			context_box.add_child(_p(B.t("[color=#aaaaaa]A hall is built from containers. Choose a container below or in the toolbar and place it in the frame, and run belts between the containers' ports and the hall's ports at the edge. The containers cost nothing here: the hall costs the sum of them when you place it. If you change a container later, the hall follows.[/color]")))
		context_box.add_child(_p(B.t("[color=#aaaaaa]Ports sit in the dark edge around the frame. The in port / out port tool places them; right-click removes. Click a port to change its item. The test run feeds the in ports without limit.[/color]")))
	# recept för monteringsverktyget och filter för sorteraren
	if main.tool.kind == "machine" and main.tool.mtype == "montering":
		var r := HBoxContainer.new()
		var l := Label.new()
		l.text = B.t("Recipe:")
		r.add_child(l)
		r.add_child(_options(_recipe_options(), main.recipe, func(v):
			main.recipe = v
			main.set_tool({"kind": "machine", "mtype": "montering", "recipe": v})))
		context_box.add_child(r)
		_recipe_block(main.recipe)
	if main.tool.kind == "vatska" and not tool_opens_menu(main.tool):
		context_box.add_child(_p("[color=#aaaaaa]" + fluid_about(main.tool.vt) + "[/color]"))
	if tool_opens_menu(main.tool):
		context_box.add_child(_fluid_row())
		context_box.add_child(_p("[color=#aaaaaa]" + fluid_about(main.tool.vt) + "[/color]"))
	if main.tool.kind == "sorter":
		context_box.add_child(_sorter_row(null))
	if sel != null:
		_selected_block(sel)

func _sorter_row(sel) -> HBoxContainer:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = B.t("The sorter's filter:")
	r.add_child(l)
	var cur = sel.filter if sel != null else main.sorter_filter
	r.add_child(_options(_item_options(), cur, func(v):
		if sel != null:
			main.act("set_sorter_filter", [main.view, sel.id, v])
		else:
			main.sorter_filter = v
			main.set_tool({"kind": "sorter", "filter": v})))
	return r

func _selected_block(sel: Dictionary) -> void:
	var s = main.s
	match sel.kind:
		"machine":
			context_box.add_child(_h(B.t("Selected: ") + B.t(B.MACHINES[sel.mtype].name)))
			if B.MACHINES[sel.mtype].fixed == "":
				var r := HBoxContainer.new()
				var l := Label.new()
				l.text = B.t("Recipe:")
				r.add_child(l)
				r.add_child(_options(_recipe_options(), sel.recipe, func(v):
					main.act("set_recipe", [sel.id, v])))
				context_box.add_child(r)
			_recipe_block(sel.recipe)
		"sorter":
			context_box.add_child(_h(B.t("Selected: Sorter")))
			context_box.add_child(_sorter_row(sel))
		"source", "sink":
			if sel.kind == "sink" and sel.role == "depot":
				_lager_block(sel)
				return
			if s.phase != "floor" or main.view != "bench" or sel.get("port_id", "") == "":
				return
			var is_in: bool = sel.kind == "source"
			context_box.add_child(_h(B.t("Selected: ") + (B.t("In port") if is_in else B.t("Out port"))))
			var px: int = sel.x
			var py: int = sel.y
			if is_in:
				context_box.add_child(_p(B.t("Click the item that should come in here.")))
				var g := GridContainer.new()
				g.columns = 8
				for it in B.ITEMS:
					var b := Button.new()
					b.icon = item_icon(it)
					b.expand_icon = true
					b.custom_minimum_size = Vector2(38, 38)
					b.tooltip_text = B.item_name(it)
					b.focus_mode = Control.FOCUS_NONE
					b.toggle_mode = true
					b.button_pressed = it == sel.item
					var item: String = it
					b.pressed.connect(func():
						main.play("click", -14.0)
						main.inport_item = item
						main.act("place_port", [px, py, "in", item]))
					g.add_child(b)
				context_box.add_child(g)
			var prow := HBoxContainer.new()
			if is_in:
				prow.add_child(_button(B.t("Make it an out port"), func(): main.act("place_port", [px, py, "out", null])))
			else:
				prow.add_child(_button(B.t("Make it an in port"), func(): main.act("place_port", [px, py, "in", main.inport_item]),
					B.t("Receives ") + B.item_name(main.inport_item).to_lower()))
			prow.add_child(_button(B.t("Remove"), func(): main.do_remove("bench", px, py)))
			context_box.add_child(prow)
		"instance":
			var m = s.get_module(sel.module_id)
			context_box.add_child(_h(B.t("Selected: %s v%d") % [B.tname(m.name), sel.version]))
			var row := HBoxContainer.new()
			if main.view == "bench":
				# en container i en hall på ritbordet: visa vad den ger och behöver
				var cv = s.get_version(sel.module_id, sel.version)
				if cv != null:
					context_box.add_child(_library_line(B.t("Gives"), cv.card.outputs.map(func(o): return [o.item, "%.0f/min" % o.rate])))
					context_box.add_child(_library_line(B.t("Needs"), cv.card.inputs.map(func(i): return [i.item, "%.0f/min" % i.rate])))
				var sx: int = sel.x
				var sy: int = sel.y
				row.add_child(_button(B.t("Remove"), func(): main.do_remove("bench", sx, sy)))
				context_box.add_child(row)
				return
			row.add_child(_button(B.t("Look inside (I)"), func(): main.toggle_insyn(sel)))
			row.add_child(_button(B.t("Open on the drawing board"), func(): open_module(sel.module_id)))
			if sel.stale:
				row.add_child(_button(B.t("Try to upgrade"), func(): main.act("retry_upgrade", [sel.id])))
			context_box.add_child(row)
		"vatska":
			context_box.add_child(_h(B.t("Selected: ") + B.t(B.FLUID_PARTS[sel.vt].name)))
			context_box.add_child(_p(_fluid_text(sel)))
			var fx: int = sel.x
			var fy: int = sel.y
			var frow := HBoxContainer.new()
			frow.add_theme_constant_override("separation", 8)
			var fd: Dictionary = B.FLUID_PARTS[sel.vt]
			if not sel.get("out", {}).is_empty():
				frow.add_child(_cta(B.t("Take the goods"), func(): main.act("fluid_take", [fx, fy]), B.t("Moves what the machine has made to the backpack."), true))
			if not fd.get("solid", {}).is_empty():
				frow.add_child(_cta(B.t("Put in %s") % B.item_name(fd.solid.keys()[0]).to_lower(), func(): main.act("fluid_load", [fx, fy]), B.t("Puts it in from the backpack."), sel.get("out", {}).is_empty()))
			if s.fluid_member(sel):
				frow.add_child(_button(B.t("Empty the pipes"), func(): main.act("fluid_flush", [fx, fy]), B.t("Pours out everything in these pipes and tanks, so that they can carry another liquid.")))
			context_box.add_child(frow)
			if fd.has("recipes"):
				var ropts := []
				for i in fd.recipes.size():
					ropts.append([i, fluid_recipe_text(fd.recipes[i])])
				context_box.add_child(_options(ropts, int(sel.get("rc", 0)), func(v): main.act("fluid_recipe", [fx, fy, int(v)])))
			if fd.get("valve", false):
				var mopts := []
				for i in B.VALVE_MODES.size():
					mopts.append([i, valve_mode_text(i)])
				context_box.add_child(_options(mopts, int(sel.get("mode", 0)), func(v): main.act("fluid_mode", [fx, fy, int(v)])))
			if s.fluid_member(sel) and int(sel.get("fl", 0)) == 0:
				# tomma rör kan märkas, så att en maskin med flera utflöden vet vart vad ska
				var kopts := [["", B.t("Any liquid")]]
				for f in B.FLUIDS:
					kopts.append([f, B.t("Only %s") % B.fluid_name(f).to_lower()])
				var krow := HBoxContainer.new()
				var kl := Label.new()
				kl.text = B.t("These pipes take:")
				krow.add_child(kl)
				krow.add_child(_options(kopts, str(sel.get("fk", "")), func(v): main.act("fluid_mark", [fx, fy, str(v)])))
				context_box.add_child(krow)
		"odling":
			context_box.add_child(_h(B.t("Selected: Planter bed")))
			context_box.add_child(_p(_bed_text(sel)))
			var bx: int = sel.x
			var by: int = sel.y
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 8)
			brow.add_child(_cta(B.t("Harvest and plant"), func(): main.act("tend", [bx, by]), B.t("Ripe trees become bark in the backpack. Saplings from the backpack are planted, and the rest are dug into the soil."), true))
			context_box.add_child(brow)
			context_box.add_child(_p("[color=#aaaaaa]" + B.t("A tree gives %d bark. The press makes resin from bark, and the nursery makes 2 saplings from 1 bark: part of the harvest has to go back. Show an apprentice the bed and a storage, and it fetches saplings from storages by itself.") % B.BARK_YIELD + "[/color]"))
		"rela":
			context_box.add_child(_h(B.t("Selected: Field relay")))
			var on: bool = s.relay_online(sel)
			var st: Dictionary = s.relay_stats(sel)
			var status := B.t("[color=#4ce8ff][b]Online[/b][/color] · remote build radius %d tiles") % int(B.RELAY_RADIUS) if on else B.t("[color=#ff7a6a][b]Offline – no power.[/b][/color]")
			context_box.add_child(_p("%s\n%s%s" % [
				status,
				B.t("Within radius: %d storage(s) · %d apprentice(s) (%d idle)") % [st.depots, st.robots, st.idle],
				_power_text(sel)]))
			var rpos := Vector2(sel.x + sel.w / 2.0, sel.y + sel.h / 2.0)
			var rrow := HBoxContainer.new()
			if not main.is_remote():
				rrow.add_child(_cta(B.t("Remote view"), func(): main.enter_remote(rpos), B.t("Pan over the outpost with WASD and lay build sites"), true))
			else:
				rrow.add_child(_button(B.t("Back to me (Esc)"), func(): main.stop_remote()))
			context_box.add_child(rrow)

## En plats i lagret eller en hög i ryggsäcken: en ruta med varans bild och antalet i hörnet.
func _slot(item, n: int, tip: String, cb = null) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(58, 58)
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.35) if item == null else (Color(1, 1, 1, 0.2) if st == "hover" else Color(1, 1, 1, 0.09))
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(1)
		sb.border_color = Color(1, 1, 1, 0.14 if item == null else 0.3)
		b.add_theme_stylebox_override(st, sb)
	if item == null:
		b.disabled = true
		return b
	b.icon = item_icon(item)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 36)
	b.tooltip_text = tip
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var l := Label.new()
	l.text = str(n)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 5)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.grow_vertical = Control.GROW_DIRECTION_BEGIN
	l.position -= Vector2(5, 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	if cb != null:
		b.pressed.connect(func():
			main.play("click", -14.0)
			cb.call())
	return b

func _slot_grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	return g

## Ett avgränsat block i sammanhangspanelen: egen ruta, så att lagret, önskemålen
## och ryggsäcken inte flyter ihop.
func _block() -> VBoxContainer:
	var p := _panel(Color(1, 1, 1, 0.05))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	context_box.add_child(p)
	return v

## Ryggsäcken i grupper (råvaror, material, delar), så att en full ryggsäck går att läsa.
## `tip` och `cb` anropas med varan och antalet.
func _backpack_groups(into: Container, tip: Callable, cb: Callable) -> void:
	var s = main.s
	for grp in B.ITEM_GROUPS:
		var owned: Array = grp[1].filter(func(it): return int(s.store.get(it, 0)) > 0)
		if owned.is_empty():
			continue
		into.add_child(_grey(B.t(grp[0])))
		var g := _slot_grid()
		for it in owned:
			var item: String = it
			var n: int = int(s.store.get(item, 0))
			g.add_child(_slot(item, n, tip.call(item, n), func(): cb.call(item, n)))
		into.add_child(g)

## Det öppnade lagret: tjugo platser med en bunt på varje, och ryggsäcken under, så att man flyttar åt båda håll.
func _lager_block(sel: Dictionary) -> void:
	var s = main.s
	var x: int = sel.x
	var y: int = sel.y
	var stacks: Array = Grid.inv_stacks(sel)
	# tre tydligt skilda block: lagret, önskemålen och ryggsäcken
	var lb := _block()
	lb.add_child(_h(B.t("Storage · %d of %d slots") % [stacks.size(), B.LAGER_SLOTS]))
	lb.add_child(_grey(B.t("Click a stack to take it.")))
	var g := _slot_grid()
	# bara så många rader som behövs (minst två), så att önskemålen får plats under
	for i in clampi(ceili((stacks.size() + 1) / 5.0) * 5, 10, B.LAGER_SLOTS):
		if i < stacks.size():
			var it: String = stacks[i][0]
			var n: int = stacks[i][1]
			g.add_child(_slot(it, n, B.t("Take %d %s") % [n, B.item_name(it).to_lower()], func(): main.act("lager_take", [x, y, it, n])))
		else:
			g.add_child(_slot(null, 0, ""))
	lb.add_child(g)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	r.add_child(_cta(B.t("Close"), func():
		main.selected_id = -1
		refresh_context()))
	r.add_child(_cta(B.t("Take all"), func(): main.act("lager_take", [x, y, "", 0]), B.t("Everything in the storage to the backpack"), true))
	r.add_child(_cta(B.t("Put in all"), func(): main.act("lager_put", [x, y, "", 0]), B.t("Everything in the backpack that fits")))
	lb.add_child(r)
	lb.add_child(_p(B.t("[color=#aaaaaa]The storage hands out onto a belt that leads away from its front (%s).[/color]") % [B.t("north"), B.t("east"), B.t("south"), B.t("west")][int(sel.rot) % 4]))
	_lager_wants(sel)
	var bb := _block()
	bb.add_child(_h(B.t("Backpack")))
	bb.add_child(_grey(B.t("Click a stack to put it into the storage.")))
	_backpack_groups(bb,
		func(it, n): return B.t("Put in %d %s") % [mini(int(n), B.STACK), B.item_name(it).to_lower()],
		func(it, _n): main.act("lager_put", [x, y, it, B.STACK]))

## Önskemålen i ett lager: så mycket vill det ha av varje vara. Lediga lärlingar fyller på från andra lager.
func _lager_wants(sel: Dictionary) -> void:
	var s = main.s
	var x: int = sel.x
	var y: int = sel.y
	var want: Dictionary = sel.get("want", {})
	var wb := _block()
	wb.add_child(_h(B.t("Keep in this storage")))
	wb.add_child(_p("[color=#aaaaaa]" + B.t("Idle apprentices fill it up from other storages within %d tiles. Only what lies above the wish is given away.") % int(B.HAUL_RANGE) + "[/color]"))
	for it in B.ITEMS:
		if not want.has(it):
			continue
		var item: String = it
		var w: int = int(want[it])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var ic := TextureRect.new()
		ic.texture = item_icon(it)
		ic.custom_minimum_size = Vector2(20, 20)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(ic)
		var l := _small(B.t("%s  %d of %d") % [B.item_name(it), int(sel.get("inv", {}).get(it, 0)), w])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_button("−20", func(): main.act("lager_want", [x, y, item, maxi(0, w - B.STACK)]), B.t("Wish for 20 fewer")))
		row.add_child(_button("+20", func(): main.act("lager_want", [x, y, item, mini(B.LAGER_CAP, w + B.STACK)]), B.t("Wish for 20 more")))
		row.add_child(_button("×", func(): main.act("lager_want", [x, y, item, -1]), B.t("Remove the wish")))
		wb.add_child(row)
		var hs: Dictionary = s.haul_status(sel, it)
		if hs.why != "ok":
			wb.add_child(_p("      " + haul_status_text(hs)))
	# nya önskemål läggs till med varurutor (samma rutor som i lagret), inte med textknappar
	var totals: Dictionary = s.stock_totals()
	var ag := _slot_grid()
	for grp in B.ITEM_GROUPS:
		for it in grp[1]:
			if want.has(it) or (int(totals.get(it, 0)) <= 0 and int(s.store.get(it, 0)) <= 0):
				continue
			var item2: String = it
			ag.add_child(_slot(item2, int(totals.get(item2, 0)), B.t("Keep %s here. The number is what all storages hold together.") % B.item_name(item2).to_lower(),
				func(): main.act("lager_want", [x, y, item2, B.STACK])))
	if ag.get_child_count() > 0:
		wb.add_child(_grey(B.t("Add: ")))
		wb.add_child(ag)

## Från förarplatsen i lastbilen: flaket, lagret intill och ryggsäcken.
func _truck_block() -> void:
	var s = main.s
	var b: Dictionary = s.beds[s.me]
	var stacks: Array = Grid.inv_stacks(b)
	var dep = s.truck_depot()
	context_box.add_child(_h(B.t("Flatbed · %d of %d slots") % [stacks.size(), B.TRUCK_SLOTS]))
	context_box.add_child(_grey(B.t("Click a stack to unload it into the storage.") if dep != null else B.t("Click a stack to take it to the backpack.")))
	var g := _slot_grid()
	for i in B.TRUCK_SLOTS:
		if i < stacks.size():
			var it: String = stacks[i][0]
			var n: int = stacks[i][1]
			if dep != null:
				var dx: int = dep.x
				var dy: int = dep.y
				g.add_child(_slot(it, n, B.t("Unload %d %s into the storage") % [n, B.item_name(it).to_lower()], func(): main.act("truck_unload", [dx, dy, it, n])))
			else:
				g.add_child(_slot(it, n, B.t("Take %d %s to the backpack") % [n, B.item_name(it).to_lower()], func(): main.act("truck_take", [it, n])))
		else:
			g.add_child(_slot(null, 0, ""))
	context_box.add_child(g)
	if dep != null:
		var x: int = dep.x
		var y: int = dep.y
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		r.add_child(_cta(B.t("Load all"), func(): main.act("truck_load", [x, y, "", 0]), B.t("Everything in the storage that fits on the flatbed"), true))
		r.add_child(_cta(B.t("Unload all"), func(): main.act("truck_unload", [x, y, "", 0]), B.t("Everything on the flatbed that fits in the storage")))
		context_box.add_child(r)
		var ls: Array = Grid.inv_stacks(dep)
		var gap := MarginContainer.new()
		gap.add_theme_constant_override("margin_top", 8)
		gap.add_child(_h(B.t("The storage alongside · %d of %d slots") % [ls.size(), B.LAGER_SLOTS]))
		context_box.add_child(gap)
		context_box.add_child(_grey(B.t("Click a stack to load it onto the flatbed.")))
		var lg := _slot_grid()
		for i in B.LAGER_SLOTS:
			if i < ls.size():
				var it2: String = ls[i][0]
				var n2: int = ls[i][1]
				lg.add_child(_slot(it2, n2, B.t("Load %d %s onto the flatbed") % [n2, B.item_name(it2).to_lower()], func(): main.act("truck_load", [x, y, it2, n2])))
			else:
				lg.add_child(_slot(null, 0, ""))
		context_box.add_child(lg)
	else:
		context_box.add_child(_p(B.t("[color=#aaaaaa]Drive up to a storage, within %d tiles, to load and unload without getting out.[/color]") % int(B.TRUCK_REACH)))
		var gap2 := MarginContainer.new()
		gap2.add_theme_constant_override("margin_top", 8)
		gap2.add_child(_grey(B.t("The backpack. Click to put a stack on the flatbed.")))
		context_box.add_child(gap2)
		_backpack_groups(context_box,
			func(it, n): return B.t("Put %d %s on the flatbed") % [mini(int(n), B.STACK), B.item_name(it).to_lower()],
			func(it, _n): main.act("truck_put", [it, B.STACK]))
		var r2 := HBoxContainer.new()
		r2.add_child(_cta(B.t("All to the backpack"), func(): main.act("truck_take", ["", 0]), B.t("Everything on the flatbed ends up in the backpack")))
		context_box.add_child(r2)

func _context_robot() -> void:
	var s = main.s
	if main.teach != null:
		context_box.add_child(_h(B.t("Showing a chore to apprentice %d") % main.teach.robot))
		context_box.add_child(_p(B.t("Do the chore yourself now: mine ore or crystal, or fell a tree (hold the left mouse button). Click a storage if the apprentice should unload right there, otherwise it goes to the nearest storage when it is full. A click on a coal plant makes it refuel the plant with coal it has mined. A click on a planter bed makes it tend the bed.")))
		var done: String = s.steps_text(main.teach.steps)
		context_box.add_child(_p(B.t("[b]So far:[/b] %s") % (done if done != "" else B.t("nothing yet"))))
		var trow := HBoxContainer.new()
		trow.add_child(_button(B.t("Done"), func(): main.finish_teach(), B.t("The apprentice starts working")))
		trow.add_child(_button(B.t("Cancel"), func(): main.cancel_teach()))
		context_box.add_child(trow)
		context_box.add_child(_chore_labels_button())
		return
	var rb = s.robot_by_id(main.selected_robot) if main.selected_robot >= 0 else null
	if rb == null:
		return
	var id: int = int(rb.id)
	context_box.add_child(_h(B.t("Apprentice %d") % id))
	var ch = s.chore_by_id(rb.chore) if rb.chore != "" else null
	# lärlingar utan syssla bygger byggplatser: härifrån når man biblioteket
	if not s.library.is_empty() or not s.templates.is_empty():
		var rb0 := HBoxContainer.new()
		rb0.add_child(_cta(B.t("Let it build from the library"), func(): show_library(true),
			B.t("Choose a container (Apprentice builds) or a template (Stamp). They become build sites that idle apprentices build from the storages."), ch == null))
		context_box.add_child(rb0)
		if ch != null:
			context_box.add_child(_p(B.t("[color=#ffd27a]This apprentice has a chore and does not build. Only apprentices without a chore build build sites.[/color]")))
	if ch == null:
		context_box.add_child(_p(B.t("Has no chore. Show it one: you do the work once, then it repeats it.")))
		var r0 := HBoxContainer.new()
		r0.add_child(_button(B.t("Show a chore"), func(): main.start_teach(id)))
		context_box.add_child(r0)
	else:
		var n: int = s.chore_users(ch.id)
		context_box.add_child(_p("[b]%s[/b] · %d %s\n%s" % [B.tname(ch.name), n, B.t("apprentice") if n == 1 else B.t("apprentices"), s.steps_text(ch.steps)]))
		context_box.add_child(_chore_labels_button())
		if ch.steps.any(func(st): return st.k == "tend"):
			context_box.add_child(_p("[color=#aaaaaa]" + B.t("Tending one bed = planting saplings (fetched from a storage nearby), mulching the rest and harvesting sap bark. Unloading is its own step: click a storage while you show the chore.") + "[/color]"))
		var r1 := HBoxContainer.new()
		r1.add_child(_button(B.t("Show the chore again"), func(): main.start_teach(id),
			B.t("Changes the chore for all %d that have it") % n if n > 1 else B.t("Replaces the steps with what you show now")))
		r1.add_child(_button(B.t("Own chore") if n > 1 else B.t("Stop"), func(): main.act("assign_chore", [id, ""]),
			B.t("The apprentice leaves the shared chore and waits for one of its own") if n > 1 else B.t("The apprentice stops working and forgets the chore")))
		context_box.add_child(r1)
	var others: Array = s.chores.filter(func(o): return ch == null or o.id != ch.id)
	if not others.is_empty():
		context_box.add_child(_grey(B.t("Or give it a chore that already exists. Point at a row to see where in the world it happens.")))
	for other in others:
		var oid: String = other.id
		var osteps: Array = other.steps
		var n2: int = s.chore_users(other.id)
		var r2 := HBoxContainer.new()
		r2.add_theme_constant_override("separation", 8)
		var b2 := _button(B.t("Do as %s") % B.tname(other.name), func(): main.act("assign_chore", [id, oid]))
		b2.mouse_entered.connect(func(): main.show_chore_markers(osteps))
		b2.mouse_exited.connect(func(): _update_chore_markers())
		r2.add_child(b2)
		var d := _grey("%d %s · %s" % [n2, B.t("apprentice") if n2 == 1 else B.t("apprentices"), s.steps_text(osteps)])
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r2.add_child(d)
		context_box.add_child(r2)
	var r3 := HBoxContainer.new()
	r3.add_child(_button(B.t("Scrap"), func(): main.act("scrap_robot", [id]), B.t("Gives back %s") % B.cost_label(B.ROBOT_COST)))
	context_box.add_child(r3)

## En knapp som ser ut som en knapp: fylld (primary) eller med ram.
func _cta(text: String, cb: Callable, tip := "", primary := false) -> Button:
	var b := _button(text, cb, tip)
	var base := Color("e08a2c") if primary else Color(1, 1, 1, 0.06)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = base
		if st == "hover":
			sb.bg_color = base.lightened(0.15) if primary else Color(1, 1, 1, 0.16)
		elif st == "pressed":
			sb.bg_color = base.darkened(0.15) if primary else Color(1, 1, 1, 0.1)
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(0 if primary else 1)
		sb.border_color = Color(1, 1, 1, 0.38)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_font_size_override("font_size", 15)
	var fc := Color("1a1206") if primary else Color(0.95, 0.96, 1.0)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fc)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if DANGER_WORDS.any(func(w): return B.t(w) == text):
		_danger(b)
	return b

func _grey(text: String, w := 0) -> Label:
	var l := _small(text)
	l.add_theme_color_override("font_color", Color(0.66, 0.7, 0.76))
	if w > 0:
		l.custom_minimum_size = Vector2(w, 0)
	return l

## En rad i bibliotekskortet: grå etikett till vänster, sedan ikon och tal för varje vara.
func _library_line(label: String, items: Array, empty := "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(_grey(label, 62))
	if items.is_empty() and empty != "":
		row.add_child(_small(empty))
	# varorna bryts på flera rader när de är många, annars blir kortet bredare än panelen
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 2)
	for it in items:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 4)
		pair.add_child(Models.icons._icon_rect(it[0], 24))
		var n := _small(it[1])
		n.custom_minimum_size = Vector2(46, 0)
		pair.add_child(n)
		flow.add_child(pair)
	row.add_child(flow)
	return row

## Ett kort per modul i biblioteket: namn, vad den ger, vad den behöver, vad en kopia kostar, och två knappar.
func _library_card(m: Dictionary, in_window := false) -> Control:
	var s = main.s
	var v: Dictionary = m.versions[-1]
	var mid: String = m.id
	var copies: int = s.world.entities.filter(func(e): return e.kind == "instance" and e.module_id == mid).size()
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_top", 8)
	var card := _panel(Color(1, 1, 1, 0.07))
	wrap.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	card.add_child(box)
	var head := HBoxContainer.new()
	var name_l := Label.new()
	name_l.text = B.tname(m.name)
	name_l.add_theme_font_size_override("font_size", 17)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	head.add_child(name_l)
	var lvl: int = int(v.get("level", 1))
	head.add_child(_grey("%sv%d · %d %s" % ["Hall · " if lvl >= 2 else "", m.versions.size(), copies, B.t("copy") if copies == 1 else B.t("copies")]))
	box.add_child(head)
	box.add_child(_library_line(B.t("Gives"), v.card.outputs.map(func(o): return [o.item, "%.0f/min" % o.rate])))
	box.add_child(_library_line(B.t("Needs"), v.card.inputs.map(func(i): return [i.item, "%.0f/min" % i.rate])))
	var cost := []
	if s.free_copies <= 0:
		for it in v.card.cost:
			if v.card.cost[it]:
				cost.append([it, "%d" % v.card.cost[it]])
	box.add_child(_library_line(B.t("Costs"), cost, B.t("nothing (free copy)")))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	var gap := MarginContainer.new()
	gap.add_theme_constant_override("margin_top", 4)
	gap.add_child(row)
	var in_hall: bool = main.view == "bench" and s.bench_level() > lvl
	row.add_child(_cta(B.t("Place in the hall") if in_hall else B.t("Place"), func():
		if in_window:
			show_library(false)
		main.set_tool({"kind": "copy", "module_id": mid}), B.t("Hold a copy in your hand and click where it should stand. You build it yourself."), true))
	if main.view == "floor" and s.has_unlock("robot"):
		row.add_child(_cta(B.t("Apprentice builds"), func():
			if in_window:
				show_library(false)
			main.set_tool({"kind": "copy", "module_id": mid, "site": true}), B.t("Click where it should stand: it becomes a build site, and an idle apprentice fetches the material from the storages and builds")))
	row.add_child(_cta(B.t("Change") if in_window else B.t("Change on the drawing board"), func():
		if in_window:
			show_library(false)
		open_module(mid), B.t("Open the original on the drawing board. When you seal again, all copies are upgraded.")))
	box.add_child(gap)
	return wrap

## Ett kort per mall: namn, storlek, kostnad och knappar.
func _template_card(m: Dictionary, in_window := false) -> Control:
	var s = main.s
	var tid: String = m.id
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_top", 8)
	var held: bool = main.tool.kind == "stamp" and main.tool.tid == tid
	var card := _panel(Color(0.56, 0.85, 1.0, 0.16) if held else Color(1, 1, 1, 0.07))
	wrap.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	card.add_child(box)
	var top := HBoxContainer.new()
	var nl := Label.new()
	nl.text = B.tname(m.name)
	nl.add_theme_font_size_override("font_size", 17)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.clip_text = true
	top.add_child(nl)
	top.add_child(_grey(B.t("Template · %d parts · %d × %d") % [m.parts.size(), m.w, m.h]))
	box.add_child(top)
	# vad mallen består av, så att man känner igen den
	var kinds := {}
	for q in m.parts:
		var nm: String = _part_name(q.t)
		kinds[nm] = int(kinds.get(nm, 0)) + 1
	var bits := []
	for k in kinds:
		bits.append("%d %s" % [kinds[k], k])
	var cl := _small(", ".join(bits))
	cl.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72))
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cl.custom_minimum_size = Vector2(300, 0)
	box.add_child(cl)
	var cost := []
	var tc: Dictionary = s.template_cost(m)
	for it in tc:
		if tc[it]:
			cost.append([it, "%d" % tc[it]])
	box.add_child(_library_line(B.t("Costs"), cost, B.t("nothing")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_cta(B.t("Stamp"), func():
		if in_window:
			show_library(false)
		main.set_tool({"kind": "stamp", "tid": tid}), B.t("Hold the template in your hand and click where it should stand. The parts become build sites that apprentices build."), true))
	row.add_child(_cta(B.t("Remove"), func(): main.act("delete_template", [tid]), B.t("The template disappears. What is already built stays.")))
	box.add_child(row)
	return wrap

## Vad en del i en mall heter, i klartext.
func _part_name(t: Dictionary) -> String:
	match t.kind:
		"belt": return B.t("belt")
		"bridge": return B.t("belt bridge")
		"splitter": return B.t("splitter")
		"sorter": return B.t("sorter")
		"drill": return B.t("drill")
		"lager": return B.t("storage")
		"rela": return B.t("field relay")
		"odling": return B.t("planter bed")
		"vatska": return B.t(B.FLUID_PARTS[t.vt].name).to_lower()
		"power": return B.t(str(B.POWER[t.ptype].get("name", t.ptype))).to_lower()
		"copy":
			var md = main.s.get_module(t.module_id)
			return B.tname(md.name) if md != null else B.t("container")
	return t.kind

## Ritningsstämpeln: knappen som markerar ett område, mallarna och byggplatserna som väntar.
func _templates_block() -> void:
	var s = main.s
	if not s.has_unlock("mall"):
		return
	var head := HBoxContainer.new()
	var hl := _h(B.t("Templates (%d)") % s.templates.size())
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	head.add_child(_cta(B.t("Mark area"), func(): main.set_tool({"kind": "mall"}), B.t("Drag over what you want to save as a template"), s.templates.is_empty()))
	context_box.add_child(head)
	if main.tool.kind == "mall":
		context_box.add_child(_p(B.t("[color=#8fd8ff]Hold the left mouse button and drag over drills, belts, poles, storages and containers. Release to save.[/color]")))
	elif s.templates.is_empty():
		context_box.add_child(_p(B.t("[color=#aaaaaa]A template is a piece of the world that you can stamp again somewhere else.[/color]")))
	# mallarna själva ligger i biblioteksfönstret (B). Här visas bara den man håller i handen.
	for m in s.templates:
		if main.tool.kind == "stamp" and main.tool.tid == m.id:
			context_box.add_child(_template_card(m))
	if not s.sites.is_empty():
		var free: int = s.robots.filter(func(r): return r.chore == "").size()
		var srow := HBoxContainer.new()
		var sl := _small(B.t("%d build sites waiting · %d %s") % [s.sites.size(), free, B.t("idle apprentice") if free == 1 else B.t("idle apprentices")])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.custom_minimum_size = Vector2(120, 0)
		srow.add_child(sl)
		srow.add_child(_cta(B.t("Remove all"), func(): main.act("clear_sites", []), B.t("All build sites disappear. Nothing is paid for yet.")))
		var sg := MarginContainer.new()
		sg.add_theme_constant_override("margin_top", 8)
		sg.add_child(srow)
		context_box.add_child(sg)
		var smiss: Dictionary = s.sites_missing()
		if not smiss.is_empty():
			context_box.add_child(_p(B.t("[color=#ff9a7a][b]Missing in the storages:[/b] %s[/color]") % Game.cost_text(smiss)))
		if s.depots().is_empty():
			context_box.add_child(_p(B.t("[color=#ffd27a]There is no storage. Apprentices only fetch from storages, not from the backpack.[/color]")))
		if free == 0:
			context_box.add_child(_p(B.t("[color=#ffd27a]No apprentice is idle. Give an apprentice \"no chore\", or click a build site with Select to build it yourself from the backpack.[/color]")))
		else:
			context_box.add_child(_p(B.t("[color=#aaaaaa]The apprentices fetch the material from the nearest storage that has it. Right-click on a build site removes it.[/color]")))

## Från lastbilen: spela in en rutt åt en bärare. Under inspelningen syns stoppen och knapparna Klar och Avbryt.
func _route_block() -> void:
	var s = main.s
	if not s.has_unlock("barare"):
		return
	var rec = main.route_rec
	if rec != null:
		var id: int = int(rec.carrier)
		context_box.add_child(_h(B.t("Recording a route") if id < 0 else B.t("Recording a new route for carrier %d") % id))
		context_box.add_child(_p(B.t("Drive the route now, and load and unload as usual. The carrier drives the same way and loads the same kinds.")))
		var done: String = s.route_text(main.route_steps())
		context_box.add_child(_p(B.t("[b]So far:[/b] %s") % (done if done != "" else B.t("no stops yet"))))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		if id < 0:
			row.add_child(_cta(B.t("Done: build carrier"), func(): main.finish_route(), B.t("Costs %s. The carrier starts driving the route at once.") % B.cost_label(B.CARRIER_COST), true))
		else:
			row.add_child(_cta(B.t("Done: new route"), func(): main.finish_route(), B.t("The carrier switches to this route"), true))
		row.add_child(_cta(B.t("Cancel"), func(): main.cancel_route()))
		context_box.add_child(row)
	elif s.in_car and s.beds.has(s.me):
		var row2 := HBoxContainer.new()
		row2.add_child(_cta(B.t("Record a route for a carrier"), func(): main.start_route(-1),
			B.t("Drive the route once yourself, and the carrier then drives it again and again. The carrier costs %s and carries %d stacks. You have %d of %d.") % [B.cost_label(B.CARRIER_COST), B.CARRIER_SLOTS, s.carriers.size(), B.CARRIER_MAX]))
		context_box.add_child(row2)

func _context_carrier() -> void:
	var s = main.s
	var cb = s.carrier_by_id(main.selected_carrier) if main.selected_carrier >= 0 else null
	if cb == null or main.route_rec != null:
		return
	var id: int = int(cb.id)
	context_box.add_child(_h(B.t("Carrier %d") % id))
	context_box.add_child(_p(B.t("%s · carrying %d of %d\n[b]The route:[/b] %s") % [B.t(main.CARRIER_STATE.get(cb.state, "")).capitalize(), s.carrier_load(cb), B.CARRIER_SLOTS * B.STACK, s.route_text(cb.route)]))
	if cb.state == "lost":
		context_box.add_child(_p(B.t("[color=#ffd27a]The storage it is going to has been demolished. Place a storage on the same tile or record the route again.[/color]")))
	var row := HBoxContainer.new()
	row.add_child(_button(B.t("Record the route again"), func(): main.start_route(id), B.t("Get in the truck and drive the new route. The cargo comes along.")))
	row.add_child(_button(B.t("Scrap"), func(): main.act("scrap_carrier", [id]), B.t("Gives back %s. The cargo ends up in the backpack.") % B.cost_label(B.CARRIER_COST)))
	context_box.add_child(row)

func _context_floor(sel) -> void:
	var s = main.s
	_route_block()
	_context_carrier()
	# i lastbilen visar panelen flaket och lagret intill
	if s.in_car and s.beds.has(s.me) and main.teach == null:
		_truck_block()
		return
	# ett öppnat lager får hela panelen, så att alla platser syns utan att rulla
	if sel != null and sel.kind == "sink" and sel.get("role", "") == "depot" and main.teach == null:
		_lager_block(sel)
		return
	_context_robot()
	_templates_block()
	if s.library.size() > 0:
		var head := HBoxContainer.new()
		var hl := _h(B.t("Library (%d)") % s.library.size())
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(hl)
		head.add_child(_cta(B.t("Open (B)"), func(): show_library(true), B.t("All containers, halls and templates in a window of their own"), true))
		context_box.add_child(head)
		# korten ligger i fönstret. Här visas bara den container man håller i handen.
		for m in s.library:
			if main.tool.kind == "copy" and main.tool.get("module_id", "") == m.id:
				context_box.add_child(_library_card(m))
				if main.tool.get("site", false):
					context_box.add_child(_p(B.t("[color=#8fd8ff]Click where it should stand. It becomes a build site that an idle apprentice builds from the storages.[/color]")))
	if main.tool.kind == "vatska" and not tool_opens_menu(main.tool):
		context_box.add_child(_p("[color=#aaaaaa]" + fluid_about(main.tool.vt) + "[/color]"))
	if tool_opens_menu(main.tool):
		context_box.add_child(_fluid_row())
		context_box.add_child(_p("[color=#aaaaaa]" + fluid_about(main.tool.vt) + "[/color]"))
	if main.tool.kind == "sorter":
		context_box.add_child(_sorter_row(null))
	if sel != null:
		_selected_block(sel)

# ---------- texter som uppdateras löpande ----------

var trouble_btn: Button
var alert_btn: Button
var _trouble_t := 0.0
const ALERT_NAMES := {"symbol": "Signs in the world: symbol", "text": "Signs in the world: text", "av": "Signs in the world: off"}

## Raden under beställningarna: vad som står still och var det närmaste felet ligger.
func _update_trouble(dt: float) -> void:
	_trouble_t -= dt
	if _trouble_t > 0.0 or trouble_btn == null:
		return
	_trouble_t = 0.5
	var s = main.s
	var list: Array = s.troubles() if s.phase == "floor" else []
	trouble_btn.visible = not list.is_empty()
	alert_btn.visible = not list.is_empty()
	if list.is_empty():
		return
	var an: String = B.t(ALERT_NAMES[main.world_view.alert_mode])
	if alert_btn.text != an:
		alert_btn.text = an
	var where: String = Game.trouble_where(list, s.player)
	# högst fyra slag av fel i rutan: en lång lista trycker ner det som ligger under bakom verktygsraden
	var kinds: PackedStringArray = Game.trouble_summary(list).split(" · ")
	var sum_txt: String = " · ".join(kinds.slice(0, 4)) + (B.t(" · and %d more kinds (the map, M)") % (kinds.size() - 4) if kinds.size() > 4 else "")
	var t: String = B.t("Stopped: ") + sum_txt + (B.t("\nNearest: ") + where if where != "" else "")
	if trouble_btn.text != t:
		trouble_btn.text = t

func update(dt: float) -> void:
	_make_bb_icons()
	_update_tool_costs(dt)
	main._pf("h:toolcost")
	var now0 := Time.get_ticks_msec()
	for m in messages: # den sista sekunden tonar meddelandet bort
		var nd = m.get("node")
		if nd != null and is_instance_valid(nd):
			nd.modulate.a = clampf((m.until - now0) / 1200.0, 0.0, 1.0)
	_fit_context()
	main._pf("h:fit")
	_update_research_btn(dt)
	main._pf("h:resbtn")
	_update_trouble(dt)
	main._pf("h:trouble")
	_update_watch()
	main._pf("h:watch")
	_update_minimap(dt)
	main._pf("h:minimap")
	if robots_visible():
		_update_robots_window(dt)
	if library_visible():
		_update_library()
	if bag_panel.visible:
		_update_bag()
	if research_panel.visible:
		_update_research()
	if book_panel.visible:
		_update_book()
	if net_panel.visible:
		_update_net()
	if map_panel.visible:
		map_t -= dt
		if map_t <= 0.0:
			map_t = 0.5
			_update_map()
	t_acc += dt
	if t_acc < 0.15:
		return
	t_acc = 0.0
	_update_texts()
	main._pf("h:texts")
	if log_visible():
		_update_log()
	refresh_context()
	main._pf("h:context")
	var now := Time.get_ticks_msec()
	var n := messages.size()
	messages = messages.filter(func(m): return m.until > now)
	if messages.size() != n:
		_render_messages()

func _render_messages() -> void:
	for c in msg_box.get_children():
		c.queue_free()
	for m in messages:
		var p := _panel(Color(0.35, 0.08, 0.06, 0.88) if m.error else Color(0.08, 0.1, 0.13, 0.82))
		var l := _rich(700)
		l.text = ("[color=#ffd27a]%s[/color]" if m.error else "%s") % m.text
		l.add_theme_font_size_override("normal_font_size", 15)
		p.add_child(l)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		msg_box.add_child(p)
		m.node = p

# ---------- loggen: meddelandena som har tonat bort ----------

var msg_log := [] # {"text", "error", "ms"}: bara den här sessionen, sparas inte
var log_panel: PanelContainer
var log_text: RichTextLabel
var _log_shown := ""

func _build_log() -> void:
	log_panel = _panel(Color(0.06, 0.08, 0.1, 0.99))
	_center(log_panel, 0.5)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = B.t("Messages")
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button(B.t("Close (J)"), func(): show_log(false)))
	vb.add_child(head)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(740, 420)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	log_text = _rich(700)
	log_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(log_text)
	vb.add_child(sc)
	log_panel.add_child(vb)
	log_panel.visible = false
	root.add_child(log_panel)

func show_log(v: bool) -> void:
	log_panel.visible = v
	msg_box.visible = not v # samma text står i loggen
	if v:
		_close_others(log_panel)
		_update_log()

func log_visible() -> bool:
	return log_panel != null and log_panel.visible

static func log_text_of(entries: Array, now_ms: int) -> String:
	if entries.is_empty():
		return B.t("[color=#aaaaaa]No messages yet.[/color]")
	var rows := []
	for i in range(entries.size() - 1, -1, -1):
		var m: Dictionary = entries[i]
		rows.append("[color=#8a929c]%s[/color]\n%s" % [age_text(now_ms - int(m.ms)), ("[color=#ffb08a]%s[/color]" % m.text) if m.error else str(m.text)])
	return "\n\n".join(rows)

func _update_log() -> void:
	var t := log_text_of(msg_log, Time.get_ticks_msec())
	if t != _log_shown:
		_log_shown = t
		log_text.text = t

func _update_texts() -> void:
	var s = main.s
	# ryggsäcken
	var parts := []
	for it in B.ITEMS:
		var n: int = int(s.store.get(it, 0))
		if n > 0 or it in ["metall", "koppar", "plat"]:
			parts.append("%s %s [b]%d[/b]%s" % [dot(it), B.item_name(it), n, " [color=#ffb866]full[/color]" if n >= B.BAG_CAP else ""])
	for k in s.HAND_RECIPES:
		var q: int = int(s.craft.get(k, 0))
		if q > 0:
			parts.append(B.t("[color=#aaaaaa]By hand: %d %s left[/color]") % [q * int(B.RECIPES[k].count), B.item_name(k).to_lower()])
	var pw: Dictionary = s.power_summary()
	if pw.nodes > 0:
		parts.append(B.t("[color=#ffe14a]Power:[/color] [b]%d[/b] of %d kW in use") % [minf(pw.demand, pw.supply), pw.supply]
			+ (B.t("\n[color=#ff9a6a]Not enough power: %d kW needed[/color]") % pw.demand if pw.demand > pw.supply else ""))
	if pw.dark > 0:
		parts.append(B.t("[color=#ff7a6a][b]%d without power[/b] (drills and containers, %d kW) standing still[/color]") % [pw.dark, pw.dark_kw])
	pack_label.text = B.t("[b]Backpack[/b]\n") + "\n".join(parts)
	if car_btn:
		if s.car == null:
			car_btn.text = B.t("Build car · ") + s.cost_text(B.CAR_COST)
			car_btn.disabled = false # går alltid att trycka på; saknas varor säger spelet vad som fattas
			car_btn.modulate = Color.WHITE if s.can_pay(B.CAR_COST) else Color(1, 1, 1, 0.75)
		else:
			var vname := B.t("the truck") if s.beds.has(s.me) else B.t("the car")
			car_btn.text = (B.t("Get out of %s (G)") if s.in_car else B.t("Get in %s (G)")) % vname
			car_btn.disabled = false
			car_btn.modulate = Color.WHITE
	if truck_btn:
		truck_btn.visible = s.car != null and s.has_unlock("lastbil") and not s.beds.has(s.me)
		truck_btn.text = B.t("Build flatbed · ") + s.cost_text(B.TRUCK_COST)
		truck_btn.modulate = Color.WHITE if s.can_pay(B.TRUCK_COST) else Color(1, 1, 1, 0.75)
	# beställningen. Är något valt behövs platsen under till dess ruta: då visas bara det korta.
	var tight: bool = main.selected_robot >= 0 or main.selected_carrier >= 0
	var o = s.current_order()
	if not _order_init:
		_order_init = true
		order_open = o != null and int(o.id) == 1 # en ny spelare ser uppdraget utan att leta
	var full: bool = order_open and not tight
	if order_btn != null:
		order_btn.visible = not tight
		var ob := B.t("Hide the mission text ▴") if order_open else B.t("Show the mission text ▾")
		if order_btn.text != ob:
			order_btn.text = ob
	if o == null:
		var r: Dictionary = s.records
		order_label.text = B.t("[b]All orders done![/b]\nProbe modules: %.0f/min\nRecords: best %.1f/min · smallest area %s · lowest cost %s") % [
			s.flow_rate("sondmodul"), r.best_rate, str(r.min_area if r.min_area != null else "–"), str(r.min_cost if r.min_cost != null else "–")]
	else:
		var prog := ""
		if o.kind == "count":
			prog = "%d / %d" % [s.order_count, o.amount]
			prog += "\n" + _bar(float(s.order_count) / o.amount)
		else:
			var rate: float = s.flow_rate(o.item)
			prog = _rate_text(rate, o.amount, s.flow_hold, o.minutes, full)
			if s.phase != "floor":
				prog += B.t("\n[color=#aaaaaa]Counted when the floor is open.[/color]")
		var un := []
		for u in o.unlocks:
			un.append(B.t("recipe ") + B.recipe_name(u.substr(7)).to_lower() if u.begins_with("recipe:") else B.t(B.UNLOCK_NAMES.get(u, u)))
		order_label.text = B.t("[color=#aaaaaa]ORDER %d OF %d · NORRSKEN RYMDTEKNIK[/color]\n%s [b]%s[/b]\n%s%s%s") % [
			o.id, B.ORDERS.size(), dot(o.item), B.t(o.text), prog, "\n[color=#bbbbbb]%s[/color]" % B.t(o.flavor) if full else "",
			(B.t("\n[color=#aaaaaa]Unlocks: %s[/color]") % ", ".join(un)) if un.size() > 0 and full else ""]
	# Bergslagets beställning (kolgrenen)
	var so = s.current_side_order()
	var io = s.current_ice_order()
	var both: bool = (so != null and io != null) or tight # två sidokunder samtidigt: då får de korta texter
	if so != null:
		var sp := ""
		if so.kind == "count":
			sp = "%d / %d\n%s" % [s.side_count, so.amount, _bar(float(s.side_count) / so.amount)]
			if s.phase == "floor" and full:
				sp += B.t("\n[color=#aaaaaa]Counted at the loading dock.[/color]")
		else:
			var srate: float = s.flow_rate(so.item)
			sp = _rate_text(srate, so.amount, s.side_hold, so.minutes, full)
			if s.phase != "floor":
				sp += B.t("\n[color=#aaaaaa]Counted when the floor is open.[/color]")
		var sun := []
		for u in so.unlocks:
			sun.append(B.t("blueprint ") + B.recipe_name(u.substr(7)).to_lower() if u.begins_with("recipe:") else B.t(B.UNLOCK_NAMES.get(u, u)))
		order_label.text += B.t("\n\n[color=#aaaaaa]BERGSLAGET %d OF %d[/color]\n%s [b]%s[/b]\n%s") % [so.id, B.SIDE_ORDERS.size(), dot(so.item), B.t(so.text), sp]
		# rutan får inte växa över biblioteket: med tre kunder får sidokunderna korta texter
		if full and not both:
			order_label.text += "\n[color=#bbbbbb]%s[/color]" % B.t(so.flavor)
		if not sun.is_empty() and full:
			order_label.text += B.t("\n[color=#aaaaaa]Gives: %s[/color]") % ", ".join(sun)
	elif s.has_unlock("kol"):
		order_label.text += B.t("\n\n[color=#aaaaaa]BERGSLAGET · all orders done[/color]")
	# Frostvikens beställning (isen långt norrut)
	if io != null:
		var ip := ""
		if io.kind == "count":
			ip = "%d / %d\n%s%s" % [s.ice_count, io.amount, _bar(float(s.ice_count) / io.amount), B.t("\n[color=#aaaaaa]Counted at the loading dock.[/color]") if full else ""]
		else:
			var irate: float = s.flow_rate(io.item)
			ip = _rate_text(irate, io.amount, s.ice_hold, io.minutes, full)
		order_label.text += B.t("\n\n[color=#aaaaaa]FROSTVIKEN DRIVMEDEL %d OF %d[/color]\n%s [b]%s[/b]\n%s") % [io.id, B.ICE_ORDERS.size(), dot(io.item), B.t(io.text), ip]
		if full:
			order_label.text += "\n[color=#bbbbbb]%s[/color]" % B.t(io.short if both else io.flavor)
	elif s.has_unlock("frostviken"):
		order_label.text += B.t("\n\n[color=#aaaaaa]FROSTVIKEN DRIVMEDEL · all orders done[/color]")
	# granskaren: det musen pekar på
	inspector.text = _inspect()
	inspector_panel.visible = inspector.text != ""

func _bar(f: float) -> String:
	var n := int(clamp(f, 0.0, 1.0) * 24)
	return "[color=#5cc489]%s[/color][color=#3a3f47]%s[/color]" % ["█".repeat(n), "█".repeat(24 - n)]

## Byggplatsen under musen: vad den är, vad den kostar, vad som fattas i lagren och vem som bygger.
func _inspect_site(q: Dictionary) -> String:
	var s = main.s
	var cost: Dictionary = s._site_cost(q)
	var miss: Dictionary = s.site_missing(q)
	var lines := [B.t("[b]Build site: %s[/b]") % _part_name(q.t), B.t("Costs: %s") % (Game.cost_text(cost) if not cost.is_empty() else B.t("nothing"))]
	if miss.is_empty():
		lines.append(B.t("[color=#8fe0a0]Everything is in the storages.[/color]"))
	else:
		lines.append(B.t("[color=#ff9a7a][b]Missing in the storages: %s[/b][/color]") % Game.cost_text(miss))
	var free: int = s.robots.filter(func(r): return r.chore == "").size()
	var owner = s.robot_by_id(int(q.by)) if int(q.by) != 0 else null
	if owner != null:
		lines.append(B.t("Apprentice %d is on its way to build it.") % int(owner.id))
	elif s.depots().is_empty():
		lines.append(B.t("[color=#ffd27a]There is no storage. Apprentices only fetch from storages, not from the backpack.[/color]"))
	elif free == 0:
		lines.append(B.t("[color=#ffd27a]No apprentice is idle. Only apprentices without a chore build.[/color]"))
	elif not miss.is_empty():
		lines.append(B.t("The apprentice waits until the storages have everything."))
	else:
		lines.append(B.t("An idle apprentice fetches the material from the nearest storage and builds."))
	lines.append(B.t("[color=#aaaaaa]Click: build it yourself from the backpack · right-click: remove[/color]"))
	return "\n".join(lines)

func _inspect() -> String:
	var s = main.s
	var h = main.hover
	if h == null:
		return ""
	var g = s.grid_of(main.view)
	var e = g.at(h.x, h.y)
	if e == null:
		if main.view == "floor" and s.site_at(h.x, h.y) != null:
			return _inspect_site(s.site_at(h.x, h.y))
		if main.view == "floor":
			var it = s.ore_at(h.x, h.y)
			if it != null:
				return B.t("%s [b]%s[/b] ore · %d left in the tile\nHold the left mouse button to mine%s") % [dot(it), B.item_name(it), s.ore_left(h.x, h.y), "" if s.in_reach(h.x, h.y) else B.t(" (go closer)")]
			elif s.ore.has(Vector2i(h.x, h.y)):
				return B.t("[color=#aaaaaa]The ore has run out here.[/color]")
			var tree: String = s.tree_at(h.x, h.y)
			if tree != "":
				var left: int = int(B.CHOP_HITS[tree]) - int(s.chop_hits.get(Vector2i(h.x, h.y), 0))
				return B.t("%s [b]%s[/b] · gives %d wood\nHold the left mouse button to chop (%d strokes left)%s") % [dot("ved"), B.t("Big tree") if tree == "big" else B.t("Tree"), int(B.WOOD_YIELD[tree]), left, "" if s.in_reach(h.x, h.y) else B.t(" (go closer)")]
			if s.felled.has(Vector2i(h.x, h.y)):
				var mins: int = ceili(maxf(0.0, float(B.REGROW_TICKS - (s.tick_n - int(s.felled[Vector2i(h.x, h.y)]))) / B.TICKS_PER_MIN))
				return B.t("[color=#aaaaaa]A stump. The tree grows back in about %d min.[/color]") % mins
		elif s.phase == "floor" and s.port_at_cell(h.x, h.y) != null:
			return B.t("Edge: a port can sit here (In port / Out port).")
		return ""
	match e.kind:
		"belt":
			return B.t("[b]Belt[/b]\n120 items/min%s") % (B.t("\nCarries: %s %s") % [dot(e.item), B.item_name(e.item)] if e.item != null else "")
		"bridge":
			return B.t("[b]Belt bridge[/b]\nTwo belts cross without mixing.")
		"splitter":
			return B.t("[b]Splitter[/b]\nDistributes straight ahead, left and right in turn.")
		"sorter":
			return B.t("[b]Sorter[/b]\n%s %s goes left, everything else straight ahead.") % [dot(e.filter), B.item_name(e.filter)]
		"drill":
			var left := 0
			for dy in int(e.h):
				for dx in int(e.w):
					if s.ore.get(Vector2i(e.x + dx, e.y + dy), null) == e.item:
						left += s.ore_left(e.x + dx, e.y + dy)
			if e.get("empty", false) or left <= 0:
				return B.t("[b]Drill[/b] on %s %s\n[color=#ffb060]The field under the drill is empty. Demolish it and place it on new ore.[/color]") % [dot(e.item), B.item_name(e.item)]
			var drate: float = B.TICKS_PER_MIN / float(Grid.drill_ticks) * maxf(e.get("pw", 1.0), 0.01)
			return B.t("[b]Drill[/b] on %s %s\n%d/min · %d%% working\n%d ore left under the drill (lasts about %d min)%s") % [
				dot(e.item), B.item_name(e.item), drate, int(e.util * 100), left, int(left / drate), _power_text(e)]
		"machine":
			var st: String = {"work": B.t("working"), "starve": B.t("waiting for ") + B.item_name(e.missing).to_lower() if e.missing != null else B.t("waiting"), "block": B.t("the output is full"), "idle": B.t("no recipe")}.get(e.status, e.status)
			var r = B.RECIPES.get(e.recipe) if e.recipe != null else null
			var rtxt := ""
			if r != null:
				var ins := []
				for it in r.inputs:
					ins.append("%d %s" % [r.inputs[it], B.item_name(it).to_lower()])
				rtxt = B.t("\n%s → %d %s in %d s (%.0f/min)") % [", ".join(ins), r.count, B.item_name(r.output).to_lower(), r.seconds, 60.0 / r.seconds * r.count]
			var out_txt := ""
			if int(e.out) > 0 and s.phase == "bench" and main.view == "bench":
				out_txt = B.t("\n[color=#ffd75a]%d finished ones are left in the machine. Click with Select to take them, or lay a belt at the green arrow.[/color]") % int(e.out)
			return B.t("[b]%s[/b] · %s%s\n%d%% working%s%s") % [B.t(B.MACHINES[e.mtype].name), st, rtxt, int(e.util * 100), _verbs_text(e.mtype), out_txt]
		"source":
			if e.role == "hatch":
				return B.t("[b]Hatch[/b] %s %s\n%d of %d · click to refill from the backpack") % [dot(e.item), B.item_name(e.item), int(e.stock), e.cap]
			if e.role == "feeder":
				return B.t("[b]Feeder[/b] %s %s · %d of %d\nPuts crystal on the belt in front of it. Click to refill from the backpack, or let an apprentice carry here what it mines.") % [dot(e.item), B.item_name(e.item), int(e.stock), e.cap]
			return B.t("[b]In port[/b] %s %s (test run: unlimited)") % [dot(e.item), B.item_name(e.item)]
		"sink":
			if e.role == "depot":
				var tot := 0
				for it in e.counts:
					tot += int(e.counts[it])
				return B.t("[b]Storage[/b] · %d of %d slots\nBelts and apprentices leave items here. Click to open it.\nIf a belt leads away from the front (%s), the storage hands the items out onto it.") % [
					Grid.inv_slots(e), B.LAGER_SLOTS, [B.t("north"), B.t("east"), B.t("south"), B.t("west")][int(e.rot) % 4]]
			if main.view == "floor":
				var o = s.current_order()
				return B.t("[b]The loading dock[/b] to Norrsken Rymdteknik\nWhat is delivered is sold. Lead some of it to a storage if you want to keep anything.%s") % (B.t("\n%s: %.0f/min") % [B.item_name(o.item), s.flow_rate(o.item)] if o != null else "")
			return B.t("[b]Stores[/b] → the backpack") if e.role == "store" else B.t("[b]Out port[/b] (test run)")
		"workbench":
			return B.t("[b]The workbench[/b]\nPress E when you stand at it.")
		"instance":
			var m = s.get_module(e.module_id)
			var v = s.get_version(e.module_id, e.version)
			var lines := ["[b]%s[/b] v%d" % [B.tname(m.name), e.version]]
			for o in v.card.outputs:
				lines.append(B.t("out %s %s %.1f/min") % [dot(o.item), B.item_name(o.item), o.rate])
			for i in v.card.inputs:
				lines.append(B.t("in %s %s %.1f/min (buffer %.0f)") % [dot(i.item), B.item_name(i.item), i.rate, e.flow.inbuf.get(i.port, 0.0)])
			lines.append(B.t("%d%% working · I = look inside") % int(e.flow.util * 100))
			if e.pending != null:
				lines.append(B.t("[color=#8fd8ff]waiting for upgrade to v%d (%s)[/color]") % [e.pending, e.flow.reason])
			if e.stale:
				lines.append(B.t("[color=#ff7a6a]no room for the new version[/color]"))
			return "\n".join(lines) + _power_text(e)
		"vatska":
			return _fluid_text(e)
		"odling":
			return B.t("[b]Planter bed[/b]") + "\n" + _bed_text(e)
		"rela":
			var on: bool = s.relay_online(e)
			var st: Dictionary = s.relay_stats(e)
			return B.t("[b]Field relay[/b] · %s\nRemote control within %d tiles. Within radius: %d storage(s), %d idle apprentice(s).%s") % [
				B.t("[color=#4ce8ff]online[/color]") if on else B.t("[color=#ff7a6a]no power[/color]"),
				int(B.RELAY_RADIUS), st.depots, st.idle, _power_text(e)]
		"power":
			var d: Dictionary = B.POWER[e.ptype]
			var net = s.power_nets[e.net] if e.get("net", -1) >= 0 and e.net < s.power_nets.size() else null
			var nt := ""
			if net != null:
				nt = B.t("\nThe grid: %d kW available, %d kW needed · %d consumers") % [net.supply, net.demand, net.cons.size()]
				if net.supply <= 0.0:
					nt += B.t("\n[color=#ffb060]The grid has no power plant running.[/color]")
			match e.ptype:
				"pole":
					return B.t("[b]Power pole[/b]\nSupplies drills and containers within %d tiles. Connects to poles and power plants within %d tiles.%s") % [B.POWER_REACH, B.POWER_WIRE, nt]
				"vind":
					return B.t("[b]Wind turbine[/b] · %d kW\nAlways runs and needs no fuel.%s") % [d.kw, nt]
				"sol":
					return B.t("[b]Solar panel[/b] · %d kW\nAlways runs and needs no fuel.%s") % [d.kw, nt]
				"biokraft":
					return B.t("[b]Bio plant[/b] · %d kW · %s\nBiofuel: %d of %d litres\nTakes biofuel from a pipe or a tank next to it. One litre lasts %d s at full load and longer when the load is small.%s") % [
						d.kw, B.t("[color=#ffb060]burning[/color]") if e.get("lit", false) else B.t("unlit"), e.fuel, B.BIO_CAP, int(d.fuel_ticks) / B.TPS, nt]
				"vedpanna":
					return B.t("[b]Wood boiler[/b] · %d kW · %s\n%s Wood: %d of %d\nClick: put in wood from the backpack. Or run a belt here. One wood lasts %d s at full load and longer when the load is small.%s") % [
						d.kw, B.t("[color=#ffb060]burning[/color]") if e.get("lit", false) else B.t("unlit"), dot("ved"), int(e.get("wood", 0)), Grid.wood_cap(e), int(d.wood_ticks) / B.TPS, nt]
				"kolkraft":
					return B.t("[b]Coal plant[/b] · %d kW · %s\n%s Coal: %d of %d · %s Wood: %d of %d\nClick: put in coal, or wood if you have no coal. Or run a belt here. The wood is burnt first; one wood lasts %d s, one coal %d s.%s") % [
						d.kw, B.t("[color=#ffb060]burning[/color]") if e.get("lit", false) else B.t("unlit"), dot("kol"), e.fuel, B.COAL_CAP, dot("ved"), int(e.get("wood", 0)), Grid.wood_cap(e),
						B.WOOD_BURN_TICKS / B.TPS, B.COAL_BURN_TICKS / B.TPS, nt]
	return ""
