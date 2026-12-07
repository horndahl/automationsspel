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
	_build_book()
	_build_net()
	_build_menu()
	confirm = ConfirmationDialog.new()
	confirm.cancel_button_text = "Avbryt"
	confirm.theme = root.theme
	confirm.confirmed.connect(func():
		if _confirm_cb.is_valid():
			_confirm_cb.call())
	add_child(confirm)
	refresh_all()

# ---------- utseendet: ett tema för alla knappar, fält och rutor ----------

const ACCENT := Color("e08a2c")
const DANGER := Color("ff7a6a")
const DANGER_WORDS := ["Skrota", "Ta bort", "Ta bort alla"]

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
	if text in DANGER_WORDS:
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
	return " ".join(parts) if parts.size() > 0 else "gratis"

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
	top_bar.add_child(_top("Meny", "meny", func(): show_menu(true), "Esc: nytt spel, ladda, spara, inställningar, spela tillsammans"))
	var pb := _button("▶" if main.paused else "❚❚", func(): main.toggle_pause(), "Paus (mellanslag)")
	top_bar.add_child(pb)
	for sp in [1, 2, 4]:
		var b := _button("×%d" % sp, func(): main.set_speed(sp))
		b.toggle_mode = true
		b.button_pressed = main.speed == sp and not main.paused
		top_bar.add_child(b)
	top_bar.add_child(_top("Recept", "recept", func(): show_book(not book_visible()), "K: vad leder till vad"))
	top_bar.add_child(_top("Bibliotek", "bibliotek", func(): show_library(not library_visible()), "B: dina containrar, hallar och mallar"))
	robots_btn = _top("Lärlingar", "larlingar", func(): show_robots(not robots_visible()), "L: vad varje lärling gör och var den är")
	robots_btn.visible = false
	top_bar.add_child(robots_btn)
	research_btn = _top(_research_short(), "forskning", func(): show_research(not research_visible()), "F: forskningsträdet och kön")
	top_bar.add_child(research_btn)
	top_bar.add_child(_top("Karta", "karta", func(): show_map(not map_visible()), "M: hela världen, med det som står still"))
	top_bar.add_child(_top("Bil", "bil", func(): main.car_button(), "Bygg en bil, eller kliv i och ur den (G)"))
	top_bar.add_child(_top("Logg", "logg", func(): show_log(not log_visible()), "J: meddelandena som har tonat bort"))
	top_bar.add_child(_top("Hjälp", "hjalp", func(): show_help(not help_visible()), "H: alla tangenter"))

func _build_pack() -> void:
	var p := _panel()
	p.position = Vector2(16, 62)
	var v := VBoxContainer.new()
	pack_label = _rich(260)
	v.add_child(pack_label)
	var hb := HBoxContainer.new()
	hb.add_child(_button("Öppna (Q)", func(): show_bag(not bag_visible()), "Visa allt i ryggsäcken"))
	hb.add_child(_button("Pressa plåt", func(): main.act("queue_craft", ["plat", 5]),
		"Gör 5 plåt av 5 metall ur ryggsäcken, för hand (2 s styck)"))
	hb.add_child(_button("Dra tråd", func(): main.act("queue_craft", ["trad", 5]),
		"Gör 10 tråd av 5 koppar ur ryggsäcken, för hand (2 s per 2 tråd)"))
	v.add_child(hb)
	car_btn = _button("Bygg bil", func(): main.car_button(), "Bilen går nästan tre gånger så fort som du. G kliver i och ur.")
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
	truck_btn = _button("Bygg flak", func(): main.act("buy_truck", []), "Bilen blir en lastbil med ett flak för %d buntar. Lasta och lossa vid ett lager, från förarplatsen." % B.TRUCK_SLOTS)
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
		return "Vid lastkajen: [b]%.0f/min[/b] av %d/min\n%s\nHållen tid: %.1f av %d min" % [rate, amount, _bar(rate / amount), hold / 1200.0, minutes]
	return "[b]%.0f[/b] av %d/min · hållen %.1f av %d min\n%s" % [rate, amount, hold / 1200.0, minutes, _bar(rate / amount)]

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
		_update_texts(), "Visa eller dölj uppdragstexterna")
	order_btn.add_theme_font_size_override("font_size", 13)
	order_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ovb.add_child(order_btn)
	# det som står still, i klartext. Ett klick öppnar kartan, där felen är utmärkta.
	trouble_btn = _button("", func(): show_map(true), "Visa på kartan (M): det som står still är utmärkt i rött och orange")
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
		_trouble_t = 0.0, "Växla hur det som står still märks ut i världen: symbol, text eller inget")
	alert_btn.add_theme_font_size_override("font_size", 13)
	alert_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	alert_btn.visible = false
	ovb.add_child(alert_btn)
	# kameran följer en lärling: ett klick (eller Esc, eller att gå) tar den tillbaka
	watch_btn = _cta("", func(): main.stop_watch(), "Kameran går tillbaka till dig", true)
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

func _build_tools() -> void:
	var p := _panel()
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
	t.text = "[font_size=24][b]Skala 3D[/b][/font_size]\n" \
		+ "En färdig fabrik blir en maskin. Det du bygger i arbetsbänken förseglas till en container som du ställer ut i världen – och förbättrar du originalet följer alla kopior med.\n\n" \
		+ "[b]WASD[/b] gå · håll [b]vänster musknapp[/b] på malm för att bryta, eller på ett träd för att hugga ved · [b]E[/b] gå in i arbetsbänken\n" \
		+ "[b]1–9, 0[/b] verktyg · [b]R[/b] vrid · [b]högerklick[/b] riv (håll och dra) · [b]hjulet[/b] zooma\n" \
		+ "[b]Z / X[/b] eller [b]mittenknappen[/b] vrider kameran · [b]N[/b] norr upp\n" \
		+ "[b]Q[/b] ryggsäcken (förädla plåt och tråd för hand) · [b]F[/b] forskning · [b]M[/b] karta · [b]G[/b] kliv i och ur bilen\n" \
		+ "I bilen: [b]W[/b] gas · [b]A / D[/b] ratt · [b]S[/b] broms och back\n" \
		+ "El: ställ en vindsnurra, en vedpanna eller ett kolkraftverk och dra elstolpar till borrar och containrar. Utan el står de still.\n" \
		+ "[b]Tab[/b] ritbordet (efter första förseglingen) · [b]I[/b] insyn i en container · [b]mellanslag[/b] paus\n" \
		+ "[b]B[/b] bibliotek · [b]L[/b] lärlingar · [b]K[/b] recept · [b]J[/b] tidigare meddelanden\n" \
		+ "[b]Ctrl+Z[/b] ställer tillbaka det du rev senast · [b]Shift+klick[/b] låter en lärling bygga\n" \
		+ "Ryggsäcken rymmer %d av varje vara. Resten hör hemma i lager (forskas fram), och byggen betalas också ur lager inom räckhåll.
" % B.BAG_CAP 		+ "[b]Esc[/b] huvudmenyn: nytt spel, ladda, spara, inställningar, spela tillsammans\n\n" \
		+ "Gula pilar visar åt vilket håll banden och maskinerna går när du har ett byggverktyg valt.\n\n" \
		+ "[i]Klicka för att börja. H visar hjälpen igen.[/i]"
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
	menu_buttons.add_child(_small("Spelet står still medan menyn är framme." if not main.net.active else "Ni spelar tillsammans: spelet går vidare."))
	var items := [
		["Fortsätt", "", func(): show_menu(false), "Esc"],
		["Nytt spel", "", func(): _menu_new(), ""],
		["Ladda spel", "ladda", func(): _menu_page("ladda"), ""],
		["Spara spel", "spara", func(): _menu_page("spara"), ""],
		["Inställningar", "installningar", func(): _menu_page("installningar"), "Ljud och bild"],
		["Spela tillsammans", "", func(): show_menu(false); show_net(true), "P"],
		["Hjälp", "", func(): show_menu(false); show_help(true), "H"],
		["Avsluta", "", func(): main.quit_game(), "Spelet sparas först"],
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
	menu_page.add_child(_h("Spelet som är igång"))
	var mins := int(s.play_ms / 60000.0)
	var ord: String = "alla beställningar klara" if s.order_idx >= B.ORDERS.size() else "beställning %d av %d" % [s.order_idx + 1, B.ORDERS.size()]
	menu_page.add_child(_p("Speltid %d h %02d min · %s\nDet sparas av sig självt var tionde sekund och när du stänger spelet." % [mins / 60, mins % 60, ord]))
	menu_page.add_child(_p("[color=#9aa7b5]Esc öppnar och stänger menyn. Nytt spel och Ladda spel lägger först undan det du spelar nu under Ladda spel, så inget går förlorat.[/color]"))

func _menu_new() -> void:
	ask("Börja ett nytt spel?\nDet du spelar nu läggs undan under Ladda spel.", "Nytt spel", func():
		main.new_game()
		show_menu(false))

func _when(unix: int) -> String:
	var bias: int = int(Time.get_time_zone_from_system().bias) * 60
	return Time.get_datetime_string_from_unix_time(unix + bias, true).left(16)

func _save_rows(with_load: bool) -> void:
	var saves: Array = main.list_saves()
	if saves.is_empty():
		menu_page.add_child(_p("[color=#9aa7b5]Det finns inga sparade spel än. Spara ett under Spara spel.[/color]"))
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
			row.add_child(_button("Ladda", func():
				var r = main.load_save(path)
				if r != null:
					main.err(r)
				else:
					push_message("Laddade %s." % nm)
					show_menu(false)))
		row.add_child(_button("Ta bort", func():
			ask("Ta bort sparningen %s?\nDen går inte att få tillbaka." % nm, "Ta bort", func():
				main.delete_save(path)
				_menu_page(menu_now))))
		vb.add_child(row)
	sc.add_child(vb)
	menu_page.add_child(sc)

func _menu_load() -> void:
	menu_page.add_child(_h("Ladda spel"))
	menu_page.add_child(_small("Det du spelar nu läggs undan här innan ett annat spel laddas."))
	_save_rows(true)

func _menu_save() -> void:
	menu_page.add_child(_h("Spara spel"))
	menu_page.add_child(_small("En kopia av spelet som det är nu. Samma namn skriver över den gamla."))
	var row := HBoxContainer.new()
	var ed := LineEdit.new()
	ed.text = "Fabrik " + main.stamp()
	ed.max_length = 60
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.select_all_on_focus = true
	row.add_child(ed)
	var do_save := func():
		var r = main.save_as(ed.text)
		if r != null:
			main.err(r)
		else:
			push_message("Sparade %s." % main.save_name(ed.text))
			_menu_page("spara")
	ed.text_submitted.connect(func(_t): do_save.call())
	row.add_child(_button("Spara", do_save))
	menu_page.add_child(row)
	_save_rows(false)

## Ljud och bild, på sidan Inställningar i menyn.
func _settings_box() -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.add_child(_h("Ljud"))
	var au = main.audio
	for bus in au.BUSES:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = bus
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
	mute.text = "Stäng av allt ljud"
	mute.button_pressed = au.muted
	mute.focus_mode = Control.FOCUS_NONE
	mute.toggled.connect(func(_on): au.toggle_mute())
	vb.add_child(mute)
	vb.add_child(_h("Bild"))
	var dygn := CheckBox.new()
	dygn.text = "Dygn: solen går upp och ner"
	dygn.button_pressed = main.daylight.enabled
	dygn.focus_mode = Control.FOCUS_NONE
	dygn.toggled.connect(func(on): main.daylight.set_enabled(on))
	vb.add_child(dygn)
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
	hb.add_child(_button("Uppdatera alla", func(): main.resolve_preview("update")))
	hb.add_child(_button("Förgrena (ny modul)", func(): main.resolve_preview("fork")))
	hb.add_child(_button("Avbryt", func(): main.resolve_preview("cancel")))
	vb.add_child(hb)
	preview_panel.add_child(vb)
	preview_panel.visible = false
	root.add_child(preview_panel)

# ---------- ryggsäcken (Q) ----------

const Models = preload("res://scripts/models.gd")
var bag_panel: PanelContainer
var bag_slots := {} # vara -> {"panel", "count", "icon"}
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
		out.append("att bygga maskiner, band och containrar")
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
	title.text = "Ryggsäck"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("Stäng (Q)", func(): show_bag(false)))
	vb.add_child(head)
	var groups := [["Råvaror", ["metall", "koppar", "kisel", "kol", "kristall", "is", "ved"]],
		["Material", ["plat", "trad", "wafer", "stal", "kolfiber", "grafit", "folie", "lins"]],
		["Komponenter", ["motor", "ram", "kretskort", "tryckkarl", "sensor", "servo", "sondmodul", "laser", "navigator", "manlandare"]]]
	for g in groups:
		var gl := Label.new()
		gl.text = g[0].to_upper()
		gl.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72))
		gl.add_theme_font_size_override("font_size", 13)
		vb.add_child(gl)
		var grid := GridContainer.new()
		grid.columns = 7
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		for it in g[1]:
			var slot := _panel(Color(0.14, 0.17, 0.21, 1.0))
			slot.custom_minimum_size = Vector2(96, 112)
			var u := uses_of(it)
			slot.tooltip_text = B.item_name(it) + (("\nAnvänds till: " + ", ".join(u)) if u.size() > 0 else "\nLevereras till Norrsken Rymdteknik")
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
	cl2.text = "FÖRÄDLA FÖR HAND"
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
		var tip := "%s: %s ger %d på %d s" % [B.item_name(r0), recipe_text(r0), rd.count, rd.seconds]
		row.add_child(_button("+5", func(): main.act("queue_craft", [r0, 5]), tip))
		row.add_child(_button("Allt", func(): main.act("queue_craft", [r0, 9999]), tip))
		var stop: Button = _button("×", func(): main.act("clear_craft", [r0]), "Avbryt: töm kön för %s. Inget material går förlorat." % B.item_name(r0).to_lower())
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
		sl.panel.modulate = Color(1, 1, 1, 1) if n > 0 else Color(1, 1, 1, 0.38)
	var active := ""
	for k in s.HAND_RECIPES:
		if int(s.craft.get(k, 0)) > 0:
			active = k
			break
	for k in bag_craft:
		bag_craft[k].row.visible = s.hand_unlocked(k)
		var q: int = int(s.craft.get(k, 0))
		bag_craft[k].bar.value = float(s.craft_prog) / float(s.craft_ticks(k)) if k == active else 0.0
		bag_craft[k].label.text = ("%d kvar" % (q * int(B.RECIPES[k].count))) if q > 0 else ""
		bag_craft[k].stop.disabled = q <= 0
	bag_foot.text = "Rymmer %d av varje vara (gult = fullt): lägg resten i lager · byggen betalas också ur lager inom räckhåll · " % B.BAG_CAP
	bag_foot.text += "Brutet för hand: %d malm · plåt och tråd betalar byggen · nya recept för hand kommer när maskinen eller receptet låses upp · Q öppnar och stänger" % s.mined_total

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
		var doing: String = states.get(r.state, str(r.state))
		if ch == null and r.state == "idle":
			doing = "ledig, väntar på en byggplats" if s.sites.is_empty() else "ledig, på väg att ta en byggplats"
		elif ch == null and r.state == "nomat":
			doing = "väntar: lagren har inte allt till bygget"
		var parts := []
		var carry: Dictionary = r.get("carry", {})
		for it in carry:
			if int(carry[it]) > 0:
				parts.append("%d %s" % [int(carry[it]), B.item_name(it).to_lower()])
		var where: String = Game.trouble_where([{"x": r.x, "y": r.y}], from)
		out.append({"id": int(r.id), "name": "Lärling %d" % int(r.id), "chore": ch.name if ch != null else "Ingen syssla (bygger byggplatser)",
			"doing": doing, "carry": ", ".join(parts), "where": where if where != "" else "här intill", "bad": bad, "free": ch == null})
	out.sort_custom(func(a, b): return a.id < b.id if a.bad == b.bad else a.bad)
	return out

static func robot_row_text(row: Dictionary) -> String:
	var t := "[b]%s[/b]  ·  %s\n" % [row.name, row.chore]
	t += ("[color=#ff9a7a][b]%s[/b][/color]" if row.bad else "[color=#cfe8ff]%s[/color]") % row.doing
	if row.carry != "":
		t += "  ·  bär %s" % row.carry
	return t + "  ·  [color=#aaaaaa]%s[/color]" % row.where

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
	var head := "%d %s  ·  %d utan syssla  ·  %s" % [rows.size(), "lärling" if rows.size() == 1 else "lärlingar", free,
		"[color=#ff9a7a]%d har problem[/color]" % bad if bad > 0 else "[color=#8fe0a0]ingen har problem[/color]"]
	if key != rob_key:
		rob_key = key
		rob_rows = {}
		for c in rob_box.get_children():
			c.queue_free()
		var top := HBoxContainer.new()
		top.add_child(_h("Lärlingar"))
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(gap)
		top.add_child(_button("Stäng (L)", func(): show_robots(false)))
		rob_box.add_child(top)
		rob_head = _rich(620)
		rob_box.add_child(rob_head)
		if rows.is_empty():
			rob_box.add_child(_p("[color=#aaaaaa]Du har inga lärlingar ännu. Ställ ut en från verktygsraden.[/color]"))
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
			var go := _cta("Visa", func(): main.watch(id), "Kameran går till lärlingen och följer den. Gå eller tryck Esc för att komma tillbaka.", true)
			go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(go)
			card.add_child(hb)
			list.add_child(card)
			rob_rows[id] = txt
		scroll.add_child(list)
		rob_box.add_child(scroll)
		var foot := _small("Visa: kameran går till lärlingen och följer den, och lärlingen blir vald så att du kan byta syssla. Gå själv eller tryck Esc så kommer kameran tillbaka.")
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
	var on: bool = main.watch_robot >= 0
	watch_btn.visible = on
	if on:
		var t := "Följer lärling %d · tillbaka till mig (Esc)" % main.watch_robot
		if watch_btn.text != t:
			watch_btn.text = t

# ---------- biblioteksfönstret: containrar, hallar och mallar i ett rutnät ----------

var lib_panel: PanelContainer
var lib_box: VBoxContainer
var lib_tab := "alla"
var lib_key := "-"
const LIB_TABS := [["alla", "Alla"], ["container", "Containrar"], ["hall", "Hallar"], ["mall", "Mallar"]]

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
	var hl := _h("Bibliotek")
	head.add_child(hl)
	for tb in LIB_TABS:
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
		head.add_child(_cta("Ny mall: markera område", func():
			show_library(false)
			main.set_tool({"kind": "mall"}), "Dra över det du vill spara som en mall"))
	head.add_child(_button("Stäng (B)", func(): show_library(false)))
	lib_box.add_child(head)
	var info := _small("Ställ ut: du bygger själv ur ryggsäcken och lager intill. Lärling bygger: du lägger en byggplats, och en ledig lärling hämtar materialet i lagren. Shift+klick gör samma sak med det du håller i handen. En mall stämplas alltid som byggplatser.")
	info.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(cols * 372, 0)
	lib_box.add_child(info)
	var entries := library_entries(s, lib_tab)
	if entries.is_empty():
		lib_box.add_child(_p("[color=#aaaaaa]Här finns inget ännu. Försegla en bänk för att få en container, och markera ett område i världen för att få en mall.[/color]"))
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
		return "Forskning"
	var t := "Forskning: %s %d %%" % [r.name, int(s.research_progress() * 100.0)]
	if s.research_waiting():
		t += " (väntar på varor)"
	if not s.research_queue.is_empty():
		t += " · %d i kö" % s.research_queue.size()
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
	title.text = "Forskning   "
	title.add_theme_font_size_override("font_size", 22)
	head.add_child(title)
	# det som pågår och kön, på samma rad som rubriken: klicka på ett namn för att se projektet
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 6)
	qrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qrow.clip_contents = true
	head.add_child(qrow)
	head.add_child(_button("Stäng (F)", func(): show_research(false)))
	research_box.add_child(head)
	var info := Label.new()
	info.add_theme_color_override("font_color", Color(0.7, 0.73, 0.78))
	info.add_theme_font_size_override("font_size", 14)
	if s.research_open():
		info.text = "Välj ett projekt i trädet. Ett i taget forskas: varorna dras ur ryggsäcken medan det pågår. Ställ fler i kö, så tar de vid i tur och ordning."
	else:
		info.text = "Forskningen öppnar när du har förseglat din första container."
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
			var qb := _cta(("Forskas nu: %s" % qr.name) if now else "%d. %s" % [n_q, qr.name], func():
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
	var root_card := _research_card("Försegling", "Klar" if open_now else "Beställning 3", Models.icons.tool_icon({"kind": "copy"}),
		Color(0.12, 0.26, 0.17) if open_now else Color(0.14, 0.17, 0.21), false, not open_now)
	root_card.position = pos[""]
	root_card.tooltip_text = "Forskningen öppnar när du har förseglat din första container."
	tree.add_child(root_card)
	for r in B.RESEARCH:
		var st: String = s.research_state(r.id)
		var sub := B.cost_label(r.cost)
		var bg := Color(0.16, 0.2, 0.26)
		match st:
			"done":
				sub = "Klar"
				bg = Color(0.12, 0.26, 0.17)
			"active":
				sub = "Forskas nu"
				bg = Color(0.14, 0.24, 0.4)
			"queued":
				sub = "I kö · %d" % (s.research_queue.find(r.id) + 1)
				bg = Color(0.26, 0.21, 0.36)
			"locked":
				bg = Color(0.11, 0.13, 0.16)
		var card := _research_card(r.name, sub, _research_icon(r.icon), bg, r.id == research_sel, st == "locked" or not open_now)
		card.position = pos[r.id]
		card.tooltip_text = r.text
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
		dv.add_child(_small("Klicka på ett projekt i trädet för att se vad det ger och vad det kostar."))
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
		txt.text = "[b]%s[/b]\n[color=#cccccc]%s[/color]" % [r.name, r.text]
		dh.add_child(txt)
		dv.add_child(dh)
		var crow := HBoxContainer.new()
		crow.add_theme_constant_override("separation", 4)
		crow.add_child(_small("Kostar"))
		for it in r.cost:
			crow.add_child(Models.icons._icon_rect(it, 26))
			crow.add_child(_small("%d %s   " % [r.cost[it], B.item_name(it).to_lower()]))
		dv.add_child(crow)
		var rid2: String = r.id
		if st == "done":
			var dl := _small("Klar")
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
			brow.add_child(_button("Avbryt (varorna kommer tillbaka)", func(): main.act("stop_research"),
				"Nästa projekt i kön tar vid" if not s.research_queue.is_empty() else ""))
			dv.add_child(brow)
		elif st == "queued":
			var ql := _small("Står i kö, plats %d av %d." % [s.research_queue.find(r.id) + 1, s.research_queue.size()])
			ql.add_theme_color_override("font_color", Color(0.78, 0.7, 1.0))
			dv.add_child(ql)
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 8)
			brow.add_child(_button("Ta ur kön", func(): main.act("unqueue_research", [rid2]), "Det i kön som bygger på det här tas också bort"))
			brow.add_child(_button("Forska nu i stället", func(): main.act("start_research", [rid2]), "Det som pågår ställs först i kön, och det som var betalt på det kommer tillbaka"))
			dv.add_child(brow)
		elif not open_now:
			dv.add_child(_small("Forskningen öppnar när du har förseglat din första container."))
		elif st == "locked":
			var ll := _small(s.research_block(r.id))
			ll.add_theme_color_override("font_color", Color(1.0, 0.7, 0.45))
			dv.add_child(ll)
			# det går att köa om det ovanför redan pågår eller står i kön
			var par: String = r.get("needs", "")
			if par != "" and (s.research_active == par or par in s.research_queue) and (not r.has("when") or s.has_unlock(r.when)):
				var brow := HBoxContainer.new()
				brow.add_child(_cta("Lägg i kö", func(): main.act("queue_research", [rid2]), "Börjar när %s är klart" % B.research_def(par).name, true))
				dv.add_child(brow)
		elif s.research_active == "":
			var brow := HBoxContainer.new()
			brow.add_child(_cta("Forska", func(): main.act("start_research", [rid2]), "", true))
			dv.add_child(brow)
		else:
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 8)
			brow.add_child(_cta("Lägg i kö", func(): main.act("queue_research", [rid2]), "Börjar när det som pågår och det som står före i kön är klart", true))
			brow.add_child(_button("Forska nu i stället", func(): main.act("start_research", [rid2]), "Det som pågår ställs först i kön, och det som var betalt på det kommer tillbaka"))
			dv.add_child(brow)
	det.add_child(dv)
	research_box.add_child(det)

# ---------- karta (M) ----------

var map_panel: PanelContainer
var map_rect: TextureRect
var map_t := 0.0

func _build_map() -> void:
	map_panel = _panel(Color(0.06, 0.08, 0.1, 0.99))
	_center(map_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = "Karta"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	map_zoom_btn = _button("Zooma in", func():
		map_zoom = not map_zoom
		map_zoom_btn.text = "Hela världen" if map_zoom else "Zooma in"
		map_t = 0.0)
	head.add_child(map_zoom_btn)
	head.add_child(_button("Stäng (M)", func(): show_map(false)))
	vb.add_child(head)
	map_rect = TextureRect.new()
	map_rect.custom_minimum_size = Vector2(MAP_PX, MAP_PX * B.WORLD_H / B.WORLD_W)
	map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_rect.stretch_mode = TextureRect.STRETCH_SCALE
	map_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vb.add_child(map_rect)
	var legend := _rich(MAP_PX)
	var parts := []
	for it in B.RAW:
		parts.append("[color=#%s]■[/color] %s" % ["70757f" if it == "kol" else _map_color(it).to_html(false), "Kol (svart)" if it == "kol" else B.item_name(it)])
	parts.append("[color=#ffffff]■[/color] du")
	parts.append("[color=#ff9a2e]■[/color] bilen")
	parts.append("[color=#c8c8c0]■[/color] garaget och lastkajen")
	parts.append("[color=#214521]■[/color] skog")
	parts.append("[color=#78736b]■[/color] berg")
	parts.append("[color=#2966a0]■[/color] sjö")
	parts.append("[color=#4aa0e8]■[/color] containrar")
	parts.append("[color=#e0b040]■[/color] borrar")
	parts.append("[color=#ff5a4a]■[/color][color=#ffb347]■[/color] står still (rött: ingen el eller tomt fält, orange: väntar på en vara)")
	legend.text = "   ".join(parts) + "\n[color=#aaaaaa]Fälten nära garaget är små. Ju längre bort, desto större och rikare. Zooma in för att se trakten runt dig.[/color]"
	vb.add_child(legend)
	map_panel.add_child(vb)
	map_panel.visible = false
	root.add_child(map_panel)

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

func map_visible() -> bool:
	return map_panel.visible

const MAP_PX := 800 # kartans bredd på skärmen
const Scenery = preload("res://scripts/scenery.gd")
const Game = preload("res://scripts/sim/game.gd")
const GridView = preload("res://scripts/grid_view.gd")
var _map_land: Image = null # skog, äng, berg och sjöar: ändras aldrig, så den ritas en enda gång
var _map_thread: Thread = null
const MAP_NEAR := Vector2i(160, 132) # så många rutor visar den inzoomade kartan
var map_zoom := false
var map_zoom_btn: Button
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

## Rutorna som kartan visar: hela världen, eller trakten runt gubben.
func map_region(s) -> Rect2i:
	if not map_zoom:
		return Rect2i(B.WORLD_X0, B.WORLD_Y0, B.WORLD_W, B.WORLD_H)
	var x: int = clampi(floori(s.player.x) - MAP_NEAR.x / 2, B.WORLD_X0, B.WORLD_X1 - MAP_NEAR.x)
	var y: int = clampi(floori(s.player.y) - MAP_NEAR.y / 2, B.WORLD_Y0, B.WORLD_Y1 - MAP_NEAR.y)
	return Rect2i(x, y, MAP_NEAR.x, MAP_NEAR.y)

func _update_map() -> void:
	var s = main.s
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
	if _map_base == null or _map_base_n % 10 == 0:
		_map_base = _map_ground(s)
	_map_base_n += 1
	var img: Image = _map_base.duplicate()
	var x0: int = B.WORLD_X0
	var y0: int = B.WORLD_Y0
	var big := 1 if map_zoom else 3 # på kartan över hela världen ritas gubben och bilen större, så att de syns
	for e in s.world.entities:
		var col := Color(0.16, 0.17, 0.2)
		match e.kind:
			"instance": col = Color("4aa0e8")
			"drill": col = Color("e0b040")
			"power": col = Color("fff06a")
			"workbench": col = Color("b07a45")
			"sink": col = Color(0.85, 0.85, 0.8)
		for dy in int(e.h):
			for dx in int(e.w):
				var px: int = e.x + dx - x0
				var py: int = e.y + dy - y0
				if px >= 0 and py >= 0 and px < B.WORLD_W and py < B.WORLD_H:
					img.set_pixel(px, py, col)
	# det som står still: en fyrkant med vit kant, så att den syns också på kartan över hela världen
	var tb := 2 if map_zoom else 4
	for t in s.troubles():
		var tc: Color = GridView.trouble_color(t.kind)
		for dy in range(-tb, tb + 1):
			for dx in range(-tb, tb + 1):
				var q := Vector2i(floori(t.x) - x0 + dx, floori(t.y) - y0 + dy)
				if q.x >= 0 and q.y >= 0 and q.x < B.WORLD_W and q.y < B.WORLD_H:
					img.set_pixel(q.x, q.y, Color.WHITE if (absi(dx) == tb or absi(dy) == tb) else tc)
	if s.car != null:
		for dy in range(-big, big + 1):
			for dx in range(-big, big + 1):
				var q := Vector2i(floori(s.car.x) - x0 + dx, floori(s.car.y) - y0 + dy)
				if q.x >= 0 and q.y >= 0 and q.x < B.WORLD_W and q.y < B.WORLD_H:
					img.set_pixel(q.x, q.y, Color("ff9a2e"))
	var pp := Vector2i(floori(s.player.x) - x0, floori(s.player.y) - y0)
	for dy in range(-big, big + 1):
		for dx in range(-big, big + 1):
			var q := pp + Vector2i(dx, dy)
			if q.x >= 0 and q.y >= 0 and q.x < B.WORLD_W and q.y < B.WORLD_H:
				img.set_pixel(q.x, q.y, Color.WHITE if (dx == 0 or dy == 0) else Color(0.9, 0.2, 0.2))
	var reg := map_region(s)
	if map_zoom:
		img = img.get_region(Rect2i(reg.position.x - x0, reg.position.y - y0, reg.size.x, reg.size.y))
	map_rect.texture = ImageTexture.create_from_image(img)

## Raden om el för en borr eller container.
func _power_text(e: Dictionary) -> String:
	var s = main.s
	if not s.power_required():
		return ""
	var kw: float = s.power_demand_of(e)
	if e.get("net", -1) < 0:
		return "\n[color=#ff7a6a][b]Ingen el – står still.[/b] Vill ha %d kW. Ställ en elstolpe eller ett kraftverk inom %d rutor.[/color]" % [kw, B.POWER_REACH]
	var p: float = e.get("pw", 0.0)
	if p <= 0.0:
		return "\n[color=#ff7a6a][b]Nätet har ingen el – står still.[/b] Vill ha %d kW. Bygg en vindsnurra eller lägg kol i kraftverket.[/color]" % kw
	if p < 0.999:
		return "\n[color=#ffb060]El: %d kW, men nätet räcker bara till %d %% av farten.[/color]" % [kw, roundi(p * 100)]
	return "\n[color=#ffe14a]El: %d kW[/color]" % kw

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
	title.text = "Recept: vad leder till vad"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("Stäng (K)", func(): show_book(false)))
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
		b.tooltip_text = "Inte upplåst än"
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
		ti.set_text(0, "%d × %s   ·   råvara: bryts för hand eller med borr" % [count, B.item_name(item)])
		return
	var r: Dictionary = B.RECIPES[rid]
	var known := recipe_known(rid)
	ti.set_text(0, "%d × %s   ·   %s, %d s%s%s" % [count, B.item_name(item), B.MACHINES[machine_of(rid)].name.to_lower(), r.seconds,
		(", ger %d åt gången" % r.count) if int(r.count) > 1 else "", "   (inte upplåst än)" if not known else ""])
	if not known:
		ti.set_custom_color(0, Color(0.6, 0.62, 0.66))
	for it in r.inputs:
		_book_tree_add(tree, ti, it, int(r.inputs[it]))

func _rebuild_book() -> void:
	for c in book_list.get_children():
		c.queue_free()
	for c in book_right.get_children():
		c.queue_free()
	var groups := [["Slutprodukter och aggregat", ["sondmodul", "navigator", "servo", "sensor"]],
		["Delar", ["motor", "ram", "kretskort", "tryckkarl", "laser"]],
		["Material", ["plat", "trad", "wafer", "stal", "kolfiber", "grafit", "folie", "lins"]],
		["Råvaror", ["metall", "koppar", "kisel", "kol", "kristall", "is"]]]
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
		sub.text = "Råvara. Bryts för hand eller med borr. Fälten syns på kartan (M)."
	else:
		var r: Dictionary = B.RECIPES[rid]
		sub.text = "Görs i %s · %d s · %.0f/min per maskin%s" % [B.MACHINES[machine_of(rid)].name.to_lower(), r.seconds,
			60.0 / r.seconds * r.count, "" if recipe_known(rid) else " · inte upplåst än"]
	hv.add_child(sub)
	head.add_child(hv)
	book_right.add_child(head)
	if rid != "":
		book_right.add_child(Models.icons.recipe_row(rid, 40, 20))
		# hela kedjan ner till råvarorna
		book_right.add_child(_group_label("Hela kedjan"))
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
		book_right.add_child(_p("[b]Råvaror per styck:[/b]  " + "   ".join(parts)))
	# ritningar
	for alt in alt_recipes(item):
		book_right.add_child(_group_label("Ritning: %s%s" % [B.recipe_name(alt), "" if recipe_known(alt) else " (inte upplåst än)"]))
		book_right.add_child(Models.icons.recipe_row(alt, 32, 17))
	# vad varan används till
	var uses := []
	for r2 in B.RECIPES:
		var rr: Dictionary = B.RECIPES[r2]
		if rr.inputs.has(item) and not uses.has(rr.output):
			uses.append(rr.output)
	book_right.add_child(_group_label("Används till"))
	if uses.is_empty():
		book_right.add_child(_p("Levereras till Norrsken Rymdteknik." if item == "sondmodul" else ("Levereras till Bergslaget." if item == "tryckkarl" else "Ingenting än.")))
	else:
		var flow := HFlowContainer.new()
		for u in uses:
			flow.add_child(_item_button(u))
		book_right.add_child(flow)
	if item == "plat" or item == "trad" or item == "motor" or item == "stal" or item == "kretskort":
		var extra := {"plat": "byggen: maskiner, band, borrar och containrar", "trad": "byggen: maskiner och borrar",
			"motor": "forskning", "stal": "forskning", "kretskort": "sorterare"}
		book_right.add_child(_p("[color=#bbbbbb]Också: %s.[/color]" % extra[item]))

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
	title.text = "Spela tillsammans"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("Stäng (P)", func(): show_net(false)))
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
		net_box.add_child(_p("Upp till fyra spelar i samma värld. Ryggsäcken, forskningen och ritbordet är gemensamma. Den som är värd har världen och sparar den."))
		var nrow := HBoxContainer.new()
		var nl := Label.new()
		nl.text = "Ditt namn:"
		nrow.add_child(nl)
		var ne := LineEdit.new()
		ne.text = n.my_name
		ne.max_length = 16
		ne.custom_minimum_size = Vector2(200, 0)
		ne.text_changed.connect(func(tx): n.my_name = n.clean_name(tx, "Spelare"))
		nrow.add_child(ne)
		net_box.add_child(nrow)
		net_box.add_child(_h("Var värd"))
		net_box.add_child(_p("De andra går med i världen du spelar nu. En kopia av din sparning läggs undan först."))
		var hrow := HBoxContainer.new()
		hrow.add_child(_button("Starta som värd", func(): main.host_game()))
		net_box.add_child(hrow)
		net_box.add_child(_h("Gå med"))
		net_box.add_child(_p("Skriv adressen som värden ser i den här rutan. Ditt eget spel sparas och väntar på dig tills du lämnar."))
		var arow := HBoxContainer.new()
		var ae := LineEdit.new()
		ae.text = n.last_addr
		ae.placeholder_text = "t.ex. 192.168.1.20"
		ae.max_length = 60
		ae.custom_minimum_size = Vector2(260, 0)
		ae.text_submitted.connect(func(tx): main.join_game(tx))
		arow.add_child(ae)
		arow.add_child(_button("Anslut", func(): main.join_game(ae.text)))
		net_box.add_child(arow)
	elif n.is_host:
		net_box.add_child(_h("Du är värd"))
		var addrs: Array = n.local_addresses()
		if addrs.is_empty():
			net_box.add_child(_p("Hittar ingen adress i det lokala nätverket. Är datorn ansluten?"))
		else:
			net_box.add_child(_p("Din adress: [b]%s[/b]" % "[/b] eller [b]".join(addrs)))
		net_box.add_child(_p("[color=#aaaaaa]Det fungerar i samma nätverk. Över internet behöver ni ett gemensamt VPN-nätverk, eller port %d (UDP) öppnad i routern. Första gången frågar Windows om spelet får ta emot anslutningar.[/color]" % n.PORT))
		net_box.add_child(_p("Med just nu: %s" % ", ".join(n.players())))
		var srow := HBoxContainer.new()
		srow.add_child(_button("Sluta vara värd", func(): main.leave_net(), "De andra kopplas från. Du spelar vidare ensam."))
		net_box.add_child(srow)
	elif n.joined:
		net_box.add_child(_h("Du är med hos %s" % n.host_name))
		net_box.add_child(_p("Med just nu: %s" % ", ".join(n.players())))
		net_box.add_child(_p("[color=#aaaaaa]Världen sparas hos värden. Bara värden kan pausa och ändra farten.[/color]"))
		var lrow := HBoxContainer.new()
		lrow.add_child(_button("Lämna", func(): main.leave_net(), "Tillbaka till ditt eget spel"))
		net_box.add_child(lrow)
	else:
		net_box.add_child(_p(n.note))
		var crow := HBoxContainer.new()
		crow.add_child(_button("Avbryt", func(): main.leave_net()))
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
		return "nyss"
	if ms < 3600000:
		return "%d min sedan" % (ms / 60000)
	return "%d h sedan" % (ms / 3600000)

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
			if o.flavor == t:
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
	push_message("%s arbetar vid ritbordet, och ni delar det. Klicka en gång till för att ersätta det som står där." % " och ".join(mates))
	return false

func open_module(id: String) -> void:
	var s = main.s
	if s.bench.editing != id and not bench_free("open:" + id):
		return
	if s.bench_has_content() and s.bench.editing != id:
		push_message("Ritbordet hade ett osparat utkast – det ersattes.")
	main.act("open_module", [id]) # main._done går in i ritbordet när modulen är öppnad

func show_preview(pv: Dictionary) -> void:
	var lines := ["[font_size=20][b]Försegla igen – %s[/b][/font_size]" % main.s.get_module(pv.module_id).name]
	for r in pv.rates:
		var col := "#5cc489" if r.after > r.before + 0.01 else ("#ff7a6a" if r.after < r.before - 0.01 else "#cccccc")
		lines.append("%s %s: %.1f/min → [color=%s][b]%.1f/min[/b][/color]" % [dot(r.item), B.item_name(r.item), r.before, col, r.after])
	lines.append("Kopior i världen: [b]%d[/b]" % pv.copies)
	lines.append("Kostnad per kopia: %s" % cost_bb(pv.cost_per_copy))
	if pv.port_changes.size() > 0:
		lines.append("[color=#ffb347]%d port(ar) flyttas eller försvinner – band i världen kan behöva dras om.[/color]" % pv.port_changes.size())
	if pv.new_ports > 0:
		lines.append("[color=#ffb347]%d ny(a) port(ar) – kopiorna behöver nya band dit.[/color]" % pv.new_ports)
	if pv.blocked > 0:
		lines.append("[color=#ff7a6a]%d kopior får inte plats och stannar på den gamla versionen.[/color]" % pv.blocked)
	if pv.removed.size() > 0:
		lines.append("[color=#aaaaaa]%d port(ar) utan flöde tas bort.[/color]" % pv.removed.size())
	lines.append("\n[i]Uppdatera alla:[/i] en våg går över kopiorna och varje kopia betalar mellanskillnaden. [i]Förgrena:[/i] en ny modul, kopiorna lämnas orörda.")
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
		out.append({"label": "Välj / bryt", "tool": {"kind": "select"}})
		out.append({"label": "Rullband", "tool": {"kind": "belt"}})
		out.append({"label": "Bandbro", "tool": {"kind": "bridge"}})
		out.append({"label": "Delare", "tool": {"kind": "splitter"}})
		out.append({"label": "Sorterare", "tool": {"kind": "sorter", "filter": main.sorter_filter}})
		out.append({"label": "Borr", "tool": {"kind": "drill"}})
		for pt in ["pole", "vind", "vedpanna", "kolkraft"]:
			out.append({"label": B.POWER[pt].name, "tool": {"kind": "power", "ptype": pt}})
		if s.has_unlock("sol"):
			out.append({"label": "Solpanel", "tool": {"kind": "power", "ptype": "sol"}})
		for m in s.library:
			if out.size() >= 12:
				break
			out.append({"label": m.name, "tool": {"kind": "copy", "module_id": m.id}})
		out.append({"label": "Lager", "tool": {"kind": "lager"}})
		out.append({"label": "Lärling", "tool": {"kind": "robot"}})
	elif s.bench_level() >= 2:
		# en hall: band och containrar, inga maskiner
		out.append({"label": "Välj", "tool": {"kind": "select"}})
		out.append({"label": "Rullband", "tool": {"kind": "belt"}})
		out.append({"label": "Delare", "tool": {"kind": "splitter"}})
		out.append({"label": "Sorterare", "tool": {"kind": "sorter", "filter": main.sorter_filter}})
		out.append({"label": "Bandbro", "tool": {"kind": "bridge"}})
		for m in s.library:
			if out.size() >= 12:
				break
			if s.module_level(m.id) < s.bench_level():
				out.append({"label": m.name, "tool": {"kind": "copy", "module_id": m.id}})
		if s.has_unlock("slutmontering"):
			out.append({"label": "Slutmontering", "tool": {"kind": "machine", "mtype": "slutmontering"}})
		out.append({"label": "Inport", "tool": {"kind": "inport"}})
		out.append({"label": "Utport", "tool": {"kind": "outport"}})
	else:
		out.append({"label": "Välj / fyll lucka", "tool": {"kind": "select"}})
		out.append({"label": "Rullband", "tool": {"kind": "belt"}})
		out.append({"label": "Delare", "tool": {"kind": "splitter"}})
		out.append({"label": "Sorterare", "tool": {"kind": "sorter", "filter": main.sorter_filter}})
		out.append({"label": "Bandbro", "tool": {"kind": "bridge"}})
		var mts := ["press", "dragverk", "ugn", "montering"]
		if s.has_unlock("smaltverk"):
			mts.insert(3, "smaltverk")
		if s.has_unlock("slipverk"):
			mts.insert(mts.size() - 1, "slipverk")
		for mt in mts:
			var t := {"kind": "machine", "mtype": mt}
			if mt == "montering":
				t.recipe = main.recipe
			out.append({"label": B.MACHINES[mt].name, "tool": t})
		if s.phase == "floor":
			out.append({"label": "Inport", "tool": {"kind": "inport"}})
			out.append({"label": "Utport", "tool": {"kind": "outport"}})
	return out

func _same_tool(a: Dictionary, b: Dictionary) -> bool:
	return a.kind == b.kind and a.get("mtype", "") == b.get("mtype", "") and a.get("ptype", "") == b.get("ptype", "") and a.get("module_id", "") == b.get("module_id", "")

var _tool_styles := {}
var _tool_rows := [] # verktygen som kostar något: {"button", "cost", "labels", "tool", "label"}
var _tool_have_t := 0.0

## Vad verktyget gör, i en mening. Samma ord som i rutan för det man pekar på.
static func tool_about(t: Dictionary) -> String:
	match t.kind:
		"select": return "Välj det som står i världen. Håll på malm eller träd för att bryta och hugga."
		"belt": return "Flyttar varor i pilens riktning, 120 varor/min."
		"bridge": return "Två band korsar utan att blandas."
		"splitter": return "Fördelar rakt fram, vänster och höger i tur och ordning."
		"sorter": return "Den valda varan går åt vänster, allt annat rakt fram."
		"drill": return "Bryter malmen den står på och lägger den på bandet framför. Drar %d kW." % B.POWER_DRILL_KW
		"lager": return "Rymmer %d buntar. Band och lärlingar lämnar varor här, och byggen betalas ur lager inom räckhåll." % B.LAGER_SLOTS
		"robot": return "En lärling som bryter malm, fyller på kraftverk eller bygger byggplatser åt dig."
		"copy": return "En kopia av containern i biblioteket. Drar %d kW per maskin i den." % B.POWER_MACHINE_KW
		"inport": return "Här kommer en vara in i lådan."
		"outport": return "Här lämnar en vara lådan."
		"machine": return machine_about(str(t.get("mtype", "")))
		"power":
			var d: Dictionary = B.POWER[t.ptype]
			match t.ptype:
				"pole": return "Försörjer borrar och containrar inom %d rutor. Hänger ihop med stolpar och kraftverk inom %d rutor." % [B.POWER_REACH, B.POWER_WIRE]
				"vind", "sol": return "Ger %d kW. Går alltid och behöver inget bränsle." % d.kw
				"vedpanna": return "Ger %d kW. Eldas med ved, för hand eller på band." % d.kw
				"kolkraft": return "Ger %d kW. Eldas med kol, eller ved om kolet är slut." % d.kw
	return ""

static func _and(parts: Array) -> String:
	if parts.size() < 2:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + " och " + parts[-1]

## Vad en maskin på bänken gör, uträknat ur dess recept: "Gör plåt av metall och folie av koppar."
static func machine_about(mtype: String) -> String:
	var m = B.MACHINES.get(mtype)
	if m == null:
		return "En maskin på bänken."
	var out := []
	if m.has("by_input"):
		var ps := []
		for src in m.by_input:
			var r = B.RECIPES.get(m.by_input[src])
			ps.append("%s av %s" % [B.item_name(r.output if r != null else m.by_input[src]).to_lower(), B.item_name(src).to_lower()])
		out.append("Gör %s. Den ställer om sig efter vad som kommer in." % _and(ps))
	elif m.has("recipes"):
		var names := []
		for rid in m.recipes:
			var nm: String = B.item_name(B.RECIPES[rid].output).to_lower()
			if not names.has(nm):
				names.append(nm)
		out.append("Sätter ihop det recept du väljer: %s." % _and(names))
	elif B.RECIPES.has(m.get("fixed", "")):
		var r2: Dictionary = B.RECIPES[m.fixed]
		var ins := []
		for it in r2.inputs:
			ins.append(B.item_name(it).to_lower())
		out.append("Gör %s av %s." % [B.item_name(r2.output).to_lower(), _and(ins)])
	if int(m.w) * int(m.h) > 1:
		out.append("Tar %d × %d rutor." % [m.w, m.h])
	if m.get("hall_only", false):
		out.append("Går bara att ställa i en hall.")
	return " ".join(out)

## Hjälprutan för ett verktyg: namn, vad det gör, vad det kostar och vad som fattas.
static func tool_tip(label: String, about: String, cost: String, missing: Dictionary, unlocked := true) -> String:
	var lines := [label]
	if about != "":
		lines.append(about)
	if not unlocked:
		lines.append("Låst: forskas fram (F).")
	elif cost != "":
		lines.append("Kostar: %s" % cost)
	if not missing.is_empty():
		lines.append("Du saknar: %s" % B.cost_label(missing))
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
		c.queue_free()
	_tool_rows = []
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
				cost = "gratis" if main.view != "bench" else ""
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
		b.text = "%s  %s\n%s" % [key, p.label, " " if not cdict.is_empty() else (cost if unlocked else "låst")]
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
			main.set_tool(t))
		tools_box.add_child(b)
	var dirs := ["norr", "öster", "söder", "väster"]
	var where := "Arbetsbänken" if main.view == "bench" and s.phase == "bench" else ("Ritbordet" if main.view == "bench" else "Världen")
	var kind: String = main.tool.kind
	tools_info.text = "%s · %s%s · H: alla tangenter" % [
		where, "riktning: %s · " % dirs[main.rot] if kind != "select" and kind != "robot" else "",
		tool_hint(kind, main.view == "floor", s.has_unlock("robot"))]

## Tipsraden under verktygen: bara det som gäller verktyget du håller. Resten står i hjälpen (H).
static func tool_hint(kind: String, in_world: bool, robots: bool) -> String:
	if kind == "select":
		if in_world:
			return "Vänster: välj, eller håll på malm och träd för att bryta · Högerklick: riv · Ctrl+Z: ångra rivning"
		return "Vänster: välj · Högerklick: riv · Ctrl+Z: ångra rivning"
	if kind == "robot":
		return "Vänster: ställ ut lärlingen · Esc: lägg undan"
	var t := "Vänster: bygg · R: vrid · Högerklick: riv · Esc: lägg undan"
	if in_world and robots:
		t += " · Shift+klick: låt en lärling bygga"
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
	return "\n[color=#aaaaaa]Ställer om sig efter råvaran: %s[/color]" % ", ".join(parts)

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
	context_box.add_child(_p("[color=#bbbbbb]Kräver %s. Ger %d %s på %d s, alltså %.0f/min.[/color]" % [
		recipe_text(rid), r.count, B.item_name(r.output).to_lower(), r.seconds, 60.0 / r.seconds * r.count]))
	context_box.add_child(_button("Visa i receptboken (K)", func(): show_book(true, r.output)))

func _item_options(only_raw := false) -> Array:
	var items := []
	for it in (B.RAW if only_raw else B.ITEMS):
		items.append([it, B.item_name(it)])
	return items

func _context_bench(sel) -> void:
	var s = main.s
	if s.phase == "bench":
		context_box.add_child(_h("Arbetsbänken"))
		context_box.add_child(_p("Klicka på en lucka för att lägga i malm ur ryggsäcken. Band från borrar i världen kan också mata luckorna (pilarna på bänkens vänstra sida). Det som når [b]Förråd[/b] hamnar i ryggsäcken."))
		if s.has_unlock("floor"):
			context_box.add_child(_button("Försegla bänken", func(): main.do_seal(), "Allt på bänken blir en container"))
		else:
			context_box.add_child(_p("[color=#aaaaaa]Försegling låses upp när 20 motorer är levererade.[/color]"))
	else:
		var is_hall: bool = s.bench_level() >= 2
		context_box.add_child(_h(("Ritbordet – hall: " if is_hall else "Ritbordet – ") + (s.bench.name if s.bench.editing != null else ("nytt utkast" if not is_hall else "ny"))))
		var hb := HBoxContainer.new()
		hb.add_child(Label.new())
		hb.get_child(0).text = "Namn:"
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
		row.add_child(_button("Försegla" if s.bench.editing == null else "Försegla igen", func(): main.do_seal()))
		row.add_child(_button("Nytt utkast", func():
			if bench_free("new_design"):
				main.act("new_design"), "Ett tomt ritbord för en container av maskiner"))
		if s.has_unlock("hall"):
			row.add_child(_button("Ny hall", func():
				if bench_free("new_hall"):
					main.act("new_hall"), "Ett större ritbord där du ställer containrar i stället för maskiner"))
		context_box.add_child(row)
		var mates: Array = main.bench_mates()
		if not mates.is_empty():
			context_box.add_child(_p("[color=#ffd75a]%s är också vid ritbordet. Ni ändrar samma ritbord.[/color]" % " och ".join(mates)))
		var fr: Vector2i = s.bench.frame
		var frow := HBoxContainer.new()
		var fl := Label.new()
		fl.text = "Ram %d×%d  →  låda %d×%d   " % [fr.x, fr.y, Grid.box_size(fr).x, Grid.box_size(fr).y]
		frow.add_child(fl)
		frow.add_child(_button("B−", func(): main.act("set_frame", [fr.x - 1, fr.y]), "Smalare ram"))
		frow.add_child(_button("B+", func(): main.act("set_frame", [fr.x + 1, fr.y]), "Bredare ram"))
		frow.add_child(_button("H−", func(): main.act("set_frame", [fr.x, fr.y - 1]), "Lägre ram"))
		frow.add_child(_button("H+", func(): main.act("set_frame", [fr.x, fr.y + 1]), "Högre ram"))
		context_box.add_child(frow)
		var prow := HBoxContainer.new()
		var pl := Label.new()
		pl.text = "Inport:"
		prow.add_child(pl)
		prow.add_child(_options(_item_options(), main.inport_item, func(v):
			main.inport_item = v
			main.set_tool({"kind": "inport"})))
		context_box.add_child(prow)
		if is_hall:
			# alla containrar i biblioteket: verktygsraden rymmer bara de första
			context_box.add_child(_h("Containrar (%d)" % s.library.filter(func(m): return s.module_level(m.id) < s.bench_level()).size()))
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 6)
			flow.add_theme_constant_override("v_separation", 6)
			for m in s.library:
				if s.module_level(m.id) >= s.bench_level():
					continue
				var mid: String = m.id
				var card: Dictionary = m.versions[-1].card
				var gives := ", ".join(card.outputs.map(func(o): return "%s %.0f/min" % [B.ITEM_INFO[o.item].name, o.rate]))
				var needs := ", ".join(card.inputs.map(func(i): return "%s %.0f/min" % [B.ITEM_INFO[i.item].name, i.rate]))
				var cb := _button(m.name, func(): main.set_tool({"kind": "copy", "module_id": mid}), "Ger: %s
Behöver: %s" % [gives, needs if needs != "" else "ingenting"])
				cb.toggle_mode = true
				cb.button_pressed = main.tool.kind == "copy" and main.tool.get("module_id", "") == mid
				flow.add_child(cb)
			context_box.add_child(flow)
			context_box.add_child(_p("[color=#aaaaaa]En hall byggs av containrar. Välj en container här nedanför eller i verktygsraden och ställ den i ramen, och dra band mellan containrarnas portar och hallens portar i kanten. Containrarna kostar ingenting här: hallen kostar summan av dem när du ställer ut den. Ändrar du en container senare följer hallen med.[/color]"))
		context_box.add_child(_p("[color=#aaaaaa]Portar sitter i den mörka kanten runt ramen. Inport/utport-verktyget placerar dem; högerklick tar bort. Klicka på en port för att byta vara. Provkörningen matar inportarna obegränsat.[/color]"))
	# recept för monteringsverktyget och filter för sorteraren
	if main.tool.kind == "machine" and main.tool.mtype == "montering":
		var r := HBoxContainer.new()
		var l := Label.new()
		l.text = "Recept:"
		r.add_child(l)
		r.add_child(_options(_recipe_options(), main.recipe, func(v):
			main.recipe = v
			main.set_tool({"kind": "machine", "mtype": "montering", "recipe": v})))
		context_box.add_child(r)
		_recipe_block(main.recipe)
	if main.tool.kind == "sorter":
		context_box.add_child(_sorter_row(null))
	if sel != null:
		_selected_block(sel)

func _sorter_row(sel) -> HBoxContainer:
	var r := HBoxContainer.new()
	var l := Label.new()
	l.text = "Sorterarens filter:"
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
			context_box.add_child(_h("Vald: " + B.MACHINES[sel.mtype].name))
			if B.MACHINES[sel.mtype].fixed == "":
				var r := HBoxContainer.new()
				var l := Label.new()
				l.text = "Recept:"
				r.add_child(l)
				r.add_child(_options(_recipe_options(), sel.recipe, func(v):
					main.act("set_recipe", [sel.id, v])))
				context_box.add_child(r)
			_recipe_block(sel.recipe)
		"sorter":
			context_box.add_child(_h("Vald: Sorterare"))
			context_box.add_child(_sorter_row(sel))
		"source", "sink":
			if sel.kind == "sink" and sel.role == "depot":
				_lager_block(sel)
				return
			if s.phase != "floor" or main.view != "bench" or sel.get("port_id", "") == "":
				return
			var is_in: bool = sel.kind == "source"
			context_box.add_child(_h("Vald: " + ("Inport" if is_in else "Utport")))
			var px: int = sel.x
			var py: int = sel.y
			if is_in:
				context_box.add_child(_p("Klicka på varan som ska komma in här."))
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
				prow.add_child(_button("Gör till utport", func(): main.act("place_port", [px, py, "out", null])))
			else:
				prow.add_child(_button("Gör till inport", func(): main.act("place_port", [px, py, "in", main.inport_item]),
					"Tar emot " + B.item_name(main.inport_item).to_lower()))
			prow.add_child(_button("Ta bort", func(): main.do_remove("bench", px, py)))
			context_box.add_child(prow)
		"instance":
			var m = s.get_module(sel.module_id)
			context_box.add_child(_h("Vald: %s v%d" % [m.name, sel.version]))
			var row := HBoxContainer.new()
			if main.view == "bench":
				# en container i en hall på ritbordet: visa vad den ger och behöver
				var cv = s.get_version(sel.module_id, sel.version)
				if cv != null:
					context_box.add_child(_library_line("Ger", cv.card.outputs.map(func(o): return [o.item, "%.0f/min" % o.rate])))
					context_box.add_child(_library_line("Behöver", cv.card.inputs.map(func(i): return [i.item, "%.0f/min" % i.rate])))
				var sx: int = sel.x
				var sy: int = sel.y
				row.add_child(_button("Ta bort", func(): main.do_remove("bench", sx, sy)))
				context_box.add_child(row)
				return
			row.add_child(_button("Insyn (I)", func(): main.toggle_insyn(sel)))
			row.add_child(_button("Öppna på ritbordet", func(): open_module(sel.module_id)))
			if sel.stale:
				row.add_child(_button("Försök uppgradera", func(): main.act("retry_upgrade", [sel.id])))
			context_box.add_child(row)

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

## Det öppnade lagret: tjugo platser med en bunt på varje, och ryggsäcken under, så att man flyttar åt båda håll.
func _lager_block(sel: Dictionary) -> void:
	var s = main.s
	var x: int = sel.x
	var y: int = sel.y
	var stacks: Array = Grid.inv_stacks(sel)
	context_box.add_child(_h("Lager · %d av %d platser" % [stacks.size(), B.LAGER_SLOTS]))
	context_box.add_child(_grey("Klicka på en bunt för att ta den."))
	var g := _slot_grid()
	for i in B.LAGER_SLOTS:
		if i < stacks.size():
			var it: String = stacks[i][0]
			var n: int = stacks[i][1]
			g.add_child(_slot(it, n, "Ta %d %s" % [n, B.item_name(it).to_lower()], func(): main.act("lager_take", [x, y, it, n])))
		else:
			g.add_child(_slot(null, 0, ""))
	context_box.add_child(g)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	r.add_child(_cta("Stäng", func():
		main.selected_id = -1
		refresh_context()))
	r.add_child(_cta("Ta allt", func(): main.act("lager_take", [x, y, "", 0]), "Allt i lagret till ryggsäcken", true))
	r.add_child(_cta("Lägg i allt", func(): main.act("lager_put", [x, y, "", 0]), "Allt i ryggsäcken som får plats"))
	context_box.add_child(r)
	var gap := MarginContainer.new()
	gap.add_theme_constant_override("margin_top", 8)
	gap.add_child(_grey("Ryggsäcken. Klicka för att lägga i en bunt."))
	context_box.add_child(gap)
	var bg := _slot_grid()
	for it in B.ITEMS:
		var n: int = int(s.store.get(it, 0))
		if n > 0:
			var item: String = it
			bg.add_child(_slot(it, n, "Lägg i %d %s" % [mini(n, B.STACK), B.item_name(it).to_lower()], func(): main.act("lager_put", [x, y, item, B.STACK])))
	context_box.add_child(bg)
	context_box.add_child(_p("[color=#aaaaaa]Lagret lämnar ut på ett band som leder bort från framsidan (%s).[/color]" % ["norr", "öster", "söder", "väster"][int(sel.rot) % 4]))

## Från förarplatsen i lastbilen: flaket, lagret intill och ryggsäcken.
func _truck_block() -> void:
	var s = main.s
	var b: Dictionary = s.beds[s.me]
	var stacks: Array = Grid.inv_stacks(b)
	var dep = s.truck_depot()
	context_box.add_child(_h("Flaket · %d av %d platser" % [stacks.size(), B.TRUCK_SLOTS]))
	context_box.add_child(_grey("Klicka på en bunt för att lossa den i lagret." if dep != null else "Klicka på en bunt för att ta den till ryggsäcken."))
	var g := _slot_grid()
	for i in B.TRUCK_SLOTS:
		if i < stacks.size():
			var it: String = stacks[i][0]
			var n: int = stacks[i][1]
			if dep != null:
				var dx: int = dep.x
				var dy: int = dep.y
				g.add_child(_slot(it, n, "Lossa %d %s i lagret" % [n, B.item_name(it).to_lower()], func(): main.act("truck_unload", [dx, dy, it, n])))
			else:
				g.add_child(_slot(it, n, "Ta %d %s till ryggsäcken" % [n, B.item_name(it).to_lower()], func(): main.act("truck_take", [it, n])))
		else:
			g.add_child(_slot(null, 0, ""))
	context_box.add_child(g)
	if dep != null:
		var x: int = dep.x
		var y: int = dep.y
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		r.add_child(_cta("Lasta på allt", func(): main.act("truck_load", [x, y, "", 0]), "Allt i lagret som får plats på flaket", true))
		r.add_child(_cta("Lossa allt", func(): main.act("truck_unload", [x, y, "", 0]), "Allt på flaket som får plats i lagret"))
		context_box.add_child(r)
		var ls: Array = Grid.inv_stacks(dep)
		var gap := MarginContainer.new()
		gap.add_theme_constant_override("margin_top", 8)
		gap.add_child(_h("Lagret intill · %d av %d platser" % [ls.size(), B.LAGER_SLOTS]))
		context_box.add_child(gap)
		context_box.add_child(_grey("Klicka på en bunt för att lasta den på flaket."))
		var lg := _slot_grid()
		for i in B.LAGER_SLOTS:
			if i < ls.size():
				var it2: String = ls[i][0]
				var n2: int = ls[i][1]
				lg.add_child(_slot(it2, n2, "Lasta %d %s på flaket" % [n2, B.item_name(it2).to_lower()], func(): main.act("truck_load", [x, y, it2, n2])))
			else:
				lg.add_child(_slot(null, 0, ""))
		context_box.add_child(lg)
	else:
		context_box.add_child(_p("[color=#aaaaaa]Kör fram till ett lager, inom %d rutor, för att lasta och lossa utan att kliva ur.[/color]" % int(B.TRUCK_REACH)))
		var gap2 := MarginContainer.new()
		gap2.add_theme_constant_override("margin_top", 8)
		gap2.add_child(_grey("Ryggsäcken. Klicka för att lägga en bunt på flaket."))
		context_box.add_child(gap2)
		var bg := _slot_grid()
		for it3 in B.ITEMS:
			var n3: int = int(s.store.get(it3, 0))
			if n3 > 0:
				var item: String = it3
				bg.add_child(_slot(it3, n3, "Lägg %d %s på flaket" % [mini(n3, B.STACK), B.item_name(it3).to_lower()], func(): main.act("truck_put", [item, B.STACK])))
		context_box.add_child(bg)
		var r2 := HBoxContainer.new()
		r2.add_child(_cta("Allt till ryggsäcken", func(): main.act("truck_take", ["", 0]), "Allt på flaket hamnar i ryggsäcken"))
		context_box.add_child(r2)

func _context_robot() -> void:
	var s = main.s
	if main.teach != null:
		context_box.add_child(_h("Visar en syssla för lärling %d" % main.teach.robot))
		context_box.add_child(_p("Gör sysslan själv nu: bryt malm eller kristall (håll vänster musknapp). Klicka på ett lager om lärlingen ska lasta av just där, annars går den till närmaste lager när den har fullt. Ett klick på ett kolkraftverk gör att den fyller på det med kol den har brutit."))
		var done: String = s.steps_text(main.teach.steps)
		context_box.add_child(_p("[b]Hittills:[/b] %s" % (done if done != "" else "ingenting än")))
		var trow := HBoxContainer.new()
		trow.add_child(_button("Klar", func(): main.finish_teach(), "Lärlingen börjar arbeta"))
		trow.add_child(_button("Avbryt", func(): main.cancel_teach()))
		context_box.add_child(trow)
		return
	var rb = s.robot_by_id(main.selected_robot) if main.selected_robot >= 0 else null
	if rb == null:
		return
	var id: int = int(rb.id)
	context_box.add_child(_h("Lärling %d" % id))
	var ch = s.chore_by_id(rb.chore) if rb.chore != "" else null
	# lärlingar utan syssla bygger byggplatser: härifrån når man biblioteket
	if not s.library.is_empty() or not s.templates.is_empty():
		var rb0 := HBoxContainer.new()
		rb0.add_child(_cta("Låt bygga ur biblioteket", func(): show_library(true),
			"Välj en container (Lärling bygger) eller en mall (Stämpla). Det blir byggplatser som lediga lärlingar bygger ur lagren.", ch == null))
		context_box.add_child(rb0)
		if ch != null:
			context_box.add_child(_p("[color=#ffd27a]Den här lärlingen har en syssla och bygger inte. Bara lärlingar utan syssla bygger byggplatser.[/color]"))
	if ch == null:
		context_box.add_child(_p("Har ingen syssla. Visa den en: du gör arbetet en gång, sedan upprepar den det."))
		var r0 := HBoxContainer.new()
		r0.add_child(_button("Visa en syssla", func(): main.start_teach(id)))
		context_box.add_child(r0)
	else:
		var n: int = s.chore_users(ch.id)
		context_box.add_child(_p("[b]%s[/b] · %d %s\n%s" % [ch.name, n, "lärling" if n == 1 else "lärlingar", s.steps_text(ch.steps)]))
		var r1 := HBoxContainer.new()
		r1.add_child(_button("Visa om sysslan", func(): main.start_teach(id),
			"Ändrar sysslan för alla %d som har den" % n if n > 1 else "Byter ut stegen mot det du visar nu"))
		r1.add_child(_button("Egen syssla" if n > 1 else "Sluta", func(): main.act("assign_chore", [id, ""]),
			"Lärlingen lämnar den delade sysslan och väntar på en egen" if n > 1 else "Lärlingen slutar arbeta och glömmer sysslan"))
		context_box.add_child(r1)
	for other in s.chores:
		if ch == null or other.id != ch.id:
			var oid: String = other.id
			var r2 := HBoxContainer.new()
			r2.add_child(_button("Gör som %s" % other.name, func(): main.act("assign_chore", [id, oid]), s.steps_text(other.steps)))
			context_box.add_child(r2)
	var r3 := HBoxContainer.new()
	r3.add_child(_button("Skrota", func(): main.act("scrap_robot", [id]), "Ger tillbaka %s" % B.cost_label(B.ROBOT_COST)))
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
	if text in DANGER_WORDS:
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
	name_l.text = m.name
	name_l.add_theme_font_size_override("font_size", 17)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	head.add_child(name_l)
	var lvl: int = int(v.get("level", 1))
	head.add_child(_grey("%sv%d · %d %s" % ["Hall · " if lvl >= 2 else "", m.versions.size(), copies, "kopia" if copies == 1 else "kopior"]))
	box.add_child(head)
	box.add_child(_library_line("Ger", v.card.outputs.map(func(o): return [o.item, "%.0f/min" % o.rate])))
	box.add_child(_library_line("Behöver", v.card.inputs.map(func(i): return [i.item, "%.0f/min" % i.rate])))
	var cost := []
	if s.free_copies <= 0:
		for it in v.card.cost:
			if v.card.cost[it]:
				cost.append([it, "%d" % v.card.cost[it]])
	box.add_child(_library_line("Kostar", cost, "ingenting (fri kopia)"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	var gap := MarginContainer.new()
	gap.add_theme_constant_override("margin_top", 4)
	gap.add_child(row)
	var in_hall: bool = main.view == "bench" and s.bench_level() > lvl
	row.add_child(_cta("Ställ i hallen" if in_hall else "Ställ ut", func():
		if in_window:
			show_library(false)
		main.set_tool({"kind": "copy", "module_id": mid}), "Håll en kopia i handen och klicka där den ska stå. Du bygger själv.", true))
	if main.view == "floor" and s.has_unlock("robot"):
		row.add_child(_cta("Lärling bygger", func():
			if in_window:
				show_library(false)
			main.set_tool({"kind": "copy", "module_id": mid, "site": true}), "Klicka där den ska stå: det blir en byggplats, och en ledig lärling hämtar materialet i lagren och bygger"))
	row.add_child(_cta("Ändra" if in_window else "Ändra på ritbordet", func():
		if in_window:
			show_library(false)
		open_module(mid), "Öppna originalet på ritbordet. När du förseglar igen uppgraderas alla kopior."))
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
	nl.text = m.name
	nl.add_theme_font_size_override("font_size", 17)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.clip_text = true
	top.add_child(nl)
	top.add_child(_grey("Mall · %d delar · %d × %d" % [m.parts.size(), m.w, m.h]))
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
	box.add_child(_library_line("Kostar", cost, "ingenting"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_cta("Stämpla", func():
		if in_window:
			show_library(false)
		main.set_tool({"kind": "stamp", "tid": tid}), "Håll mallen i handen och klicka där den ska stå. Delarna blir byggplatser som lärlingar bygger.", true))
	row.add_child(_cta("Ta bort", func(): main.act("delete_template", [tid]), "Mallen försvinner. Det som redan är byggt står kvar."))
	box.add_child(row)
	return wrap

## Vad en del i en mall heter, i klartext.
func _part_name(t: Dictionary) -> String:
	match t.kind:
		"belt": return "band"
		"bridge": return "bandbro"
		"splitter": return "delare"
		"sorter": return "sorterare"
		"drill": return "borr"
		"lager": return "lager"
		"power": return str(B.POWER[t.ptype].get("name", t.ptype)).to_lower()
		"copy":
			var md = main.s.get_module(t.module_id)
			return md.name if md != null else "container"
	return t.kind

## Ritningsstämpeln: knappen som markerar ett område, mallarna och byggplatserna som väntar.
func _templates_block() -> void:
	var s = main.s
	if not s.has_unlock("mall"):
		return
	var head := HBoxContainer.new()
	var hl := _h("Mallar (%d)" % s.templates.size())
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	head.add_child(_cta("Markera område", func(): main.set_tool({"kind": "mall"}), "Dra över det du vill spara som en mall", s.templates.is_empty()))
	context_box.add_child(head)
	if main.tool.kind == "mall":
		context_box.add_child(_p("[color=#8fd8ff]Håll vänster musknapp och dra över borrar, band, stolpar, lager och containrar. Släpp för att spara.[/color]"))
	elif s.templates.is_empty():
		context_box.add_child(_p("[color=#aaaaaa]En mall är ett stycke av världen som du kan stämpla igen någon annanstans.[/color]"))
	# mallarna själva ligger i biblioteksfönstret (B). Här visas bara den man håller i handen.
	for m in s.templates:
		if main.tool.kind == "stamp" and main.tool.tid == m.id:
			context_box.add_child(_template_card(m))
	if not s.sites.is_empty():
		var free: int = s.robots.filter(func(r): return r.chore == "").size()
		var srow := HBoxContainer.new()
		var sl := _small("%d byggplatser väntar · %d %s" % [s.sites.size(), free, "ledig lärling" if free == 1 else "lediga lärlingar"])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.custom_minimum_size = Vector2(120, 0)
		srow.add_child(sl)
		srow.add_child(_cta("Ta bort alla", func(): main.act("clear_sites", []), "Alla byggplatser försvinner. Inget är betalt än."))
		var sg := MarginContainer.new()
		sg.add_theme_constant_override("margin_top", 8)
		sg.add_child(srow)
		context_box.add_child(sg)
		var smiss: Dictionary = s.sites_missing()
		if not smiss.is_empty():
			context_box.add_child(_p("[color=#ff9a7a][b]Saknas i lagren:[/b] %s[/color]" % Game.cost_text(smiss)))
		if s.depots().is_empty():
			context_box.add_child(_p("[color=#ffd27a]Det finns inget lager. Lärlingar hämtar bara ur lager, inte ur ryggsäcken.[/color]"))
		if free == 0:
			context_box.add_child(_p("[color=#ffd27a]Ingen lärling är ledig. Ge en lärling \"ingen syssla\", eller klicka på en byggplats med Välj för att bygga den själv ur ryggsäcken.[/color]"))
		else:
			context_box.add_child(_p("[color=#aaaaaa]Lärlingarna hämtar materialet i närmaste lager som har det. Högerklick på en byggplats tar bort den.[/color]"))

## Från lastbilen: spela in en rutt åt en bärare. Under inspelningen syns stoppen och knapparna Klar och Avbryt.
func _route_block() -> void:
	var s = main.s
	if not s.has_unlock("barare"):
		return
	var rec = main.route_rec
	if rec != null:
		var id: int = int(rec.carrier)
		context_box.add_child(_h("Spelar in en rutt" if id < 0 else "Spelar in en ny rutt åt bärare %d" % id))
		context_box.add_child(_p("Kör rutten nu, och lasta och lossa som vanligt. Bäraren kör samma väg och lastar samma sorter."))
		var done: String = s.route_text(main.route_steps())
		context_box.add_child(_p("[b]Hittills:[/b] %s" % (done if done != "" else "inga stopp än")))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		if id < 0:
			row.add_child(_cta("Klar: bygg bärare", func(): main.finish_route(), "Kostar %s. Bäraren börjar köra rutten direkt." % B.cost_label(B.CARRIER_COST), true))
		else:
			row.add_child(_cta("Klar: ny rutt", func(): main.finish_route(), "Bäraren byter till den här rutten", true))
		row.add_child(_cta("Avbryt", func(): main.cancel_route()))
		context_box.add_child(row)
	elif s.in_car and s.beds.has(s.me):
		var row2 := HBoxContainer.new()
		row2.add_child(_cta("Spela in en rutt åt en bärare", func(): main.start_route(-1),
			"Kör rutten en gång själv, så kör bäraren den sedan om och om igen. Bäraren kostar %s och bär %d buntar. Du har %d av %d." % [B.cost_label(B.CARRIER_COST), B.CARRIER_SLOTS, s.carriers.size(), B.CARRIER_MAX]))
		context_box.add_child(row2)

func _context_carrier() -> void:
	var s = main.s
	var cb = s.carrier_by_id(main.selected_carrier) if main.selected_carrier >= 0 else null
	if cb == null or main.route_rec != null:
		return
	var id: int = int(cb.id)
	context_box.add_child(_h("Bärare %d" % id))
	context_box.add_child(_p("%s · bär %d av %d
[b]Rutten:[/b] %s" % [main.CARRIER_STATE.get(cb.state, "").capitalize(), s.carrier_load(cb), B.CARRIER_SLOTS * B.STACK, s.route_text(cb.route)]))
	if cb.state == "lost":
		context_box.add_child(_p("[color=#ffd27a]Lagret den ska till är rivet. Ställ ett lager på samma ruta eller spela in rutten på nytt.[/color]"))
	var row := HBoxContainer.new()
	row.add_child(_button("Spela in om rutten", func(): main.start_route(id), "Sätt dig i lastbilen och kör den nya rutten. Lasten följer med."))
	row.add_child(_button("Skrota", func(): main.act("scrap_carrier", [id]), "Ger tillbaka %s. Lasten hamnar i ryggsäcken." % B.cost_label(B.CARRIER_COST)))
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
		var hl := _h("Bibliotek (%d)" % s.library.size())
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(hl)
		head.add_child(_cta("Öppna (B)", func(): show_library(true), "Alla containrar, hallar och mallar i ett eget fönster", true))
		context_box.add_child(head)
		# korten ligger i fönstret. Här visas bara den container man håller i handen.
		for m in s.library:
			if main.tool.kind == "copy" and main.tool.get("module_id", "") == m.id:
				context_box.add_child(_library_card(m))
				if main.tool.get("site", false):
					context_box.add_child(_p("[color=#8fd8ff]Klicka där den ska stå. Det blir en byggplats som en ledig lärling bygger ur lagren.[/color]"))
	if main.tool.kind == "sorter":
		context_box.add_child(_sorter_row(null))
	if sel != null:
		_selected_block(sel)

# ---------- texter som uppdateras löpande ----------

var trouble_btn: Button
var alert_btn: Button
var _trouble_t := 0.0
const ALERT_NAMES := {"symbol": "Skyltar i världen: symbol", "text": "Skyltar i världen: text", "av": "Skyltar i världen: av"}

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
	var an: String = ALERT_NAMES[main.world_view.alert_mode]
	if alert_btn.text != an:
		alert_btn.text = an
	var where: String = Game.trouble_where(list, s.player)
	# högst fyra slag av fel i rutan: en lång lista trycker ner det som ligger under bakom verktygsraden
	var kinds: PackedStringArray = Game.trouble_summary(list).split(" · ")
	var sum_txt: String = " · ".join(kinds.slice(0, 4)) + (" · och %d slag till (kartan, M)" % (kinds.size() - 4) if kinds.size() > 4 else "")
	var t: String = "Står still: " + sum_txt + ("\nNärmast: " + where if where != "" else "")
	if trouble_btn.text != t:
		trouble_btn.text = t

func update(dt: float) -> void:
	_make_bb_icons()
	_update_tool_costs(dt)
	var now0 := Time.get_ticks_msec()
	for m in messages: # den sista sekunden tonar meddelandet bort
		var nd = m.get("node")
		if nd != null and is_instance_valid(nd):
			nd.modulate.a = clampf((m.until - now0) / 1200.0, 0.0, 1.0)
	_fit_context()
	_update_research_btn(dt)
	_update_trouble(dt)
	_update_watch()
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
	if log_visible():
		_update_log()
	refresh_context()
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
	title.text = "Meddelanden"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("Stäng (J)", func(): show_log(false)))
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
		return "[color=#aaaaaa]Inga meddelanden än.[/color]"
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
			parts.append("[color=#aaaaaa]För hand: %d %s kvar[/color]" % [q * int(B.RECIPES[k].count), B.item_name(k).to_lower()])
	var pw: Dictionary = s.power_summary()
	if pw.nodes > 0:
		parts.append("[color=#ffe14a]El:[/color] [b]%d[/b] av %d kW används" % [minf(pw.demand, pw.supply), pw.supply]
			+ ("\n[color=#ff9a6a]Elen räcker inte: %d kW behövs[/color]" % pw.demand if pw.demand > pw.supply else ""))
	if pw.dark > 0:
		parts.append("[color=#ff7a6a][b]%d utan el[/b] (borrar och containrar, %d kW) står still[/color]" % [pw.dark, pw.dark_kw])
	pack_label.text = "[b]Ryggsäck[/b]\n" + "\n".join(parts)
	if car_btn:
		if s.car == null:
			car_btn.text = "Bygg bil · " + s.cost_text(B.CAR_COST)
			car_btn.disabled = false # går alltid att trycka på; saknas varor säger spelet vad som fattas
			car_btn.modulate = Color.WHITE if s.can_pay(B.CAR_COST) else Color(1, 1, 1, 0.75)
		else:
			var vname := "lastbilen" if s.beds.has(s.me) else "bilen"
			car_btn.text = ("Kliv ur %s (G)" if s.in_car else "Kliv i %s (G)") % vname
			car_btn.disabled = false
			car_btn.modulate = Color.WHITE
	if truck_btn:
		truck_btn.visible = s.car != null and s.has_unlock("lastbil") and not s.beds.has(s.me)
		truck_btn.text = "Bygg flak · " + s.cost_text(B.TRUCK_COST)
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
		var ob := "Dölj uppdragstexten ▴" if order_open else "Visa uppdragstexten ▾"
		if order_btn.text != ob:
			order_btn.text = ob
	if o == null:
		var r: Dictionary = s.records
		order_label.text = "[b]Alla beställningar klara![/b]\nSondmoduler: %.0f/min\nRekord: bäst %.1f/min · minsta yta %s · lägsta kostnad %s" % [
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
				prog += "\n[color=#aaaaaa]Räknas när golvet är öppet.[/color]"
		var un := []
		for u in o.unlocks:
			un.append("recept " + B.recipe_name(u.substr(7)).to_lower() if u.begins_with("recipe:") else B.UNLOCK_NAMES.get(u, u))
		order_label.text = "[color=#aaaaaa]BESTÄLLNING %d AV %d · NORRSKEN RYMDTEKNIK[/color]\n%s [b]%s[/b]\n%s%s%s" % [
			o.id, B.ORDERS.size(), dot(o.item), o.text, prog, "\n[color=#bbbbbb]%s[/color]" % o.flavor if full else "",
			("\n[color=#aaaaaa]Låser upp: %s[/color]" % ", ".join(un)) if un.size() > 0 and full else ""]
	# Bergslagets beställning (kolgrenen)
	var so = s.current_side_order()
	var io = s.current_ice_order()
	var both: bool = (so != null and io != null) or tight # två sidokunder samtidigt: då får de korta texter
	if so != null:
		var sp := ""
		if so.kind == "count":
			sp = "%d / %d\n%s" % [s.side_count, so.amount, _bar(float(s.side_count) / so.amount)]
			if s.phase == "floor" and full:
				sp += "\n[color=#aaaaaa]Räknas vid lastkajen.[/color]"
		else:
			var srate: float = s.flow_rate(so.item)
			sp = _rate_text(srate, so.amount, s.side_hold, so.minutes, full)
			if s.phase != "floor":
				sp += "\n[color=#aaaaaa]Räknas när golvet är öppet.[/color]"
		var sun := []
		for u in so.unlocks:
			sun.append("ritning " + B.recipe_name(u.substr(7)).to_lower() if u.begins_with("recipe:") else B.UNLOCK_NAMES.get(u, u))
		order_label.text += "\n\n[color=#aaaaaa]BERGSLAGET %d AV %d[/color]\n%s [b]%s[/b]\n%s" % [so.id, B.SIDE_ORDERS.size(), dot(so.item), so.text, sp]
		# rutan får inte växa över biblioteket: med tre kunder får sidokunderna korta texter
		if full and not both:
			order_label.text += "\n[color=#bbbbbb]%s[/color]" % so.flavor
		if not sun.is_empty() and full:
			order_label.text += "\n[color=#aaaaaa]Ger: %s[/color]" % ", ".join(sun)
	elif s.has_unlock("kol"):
		order_label.text += "\n\n[color=#aaaaaa]BERGSLAGET · alla beställningar klara[/color]"
	# Frostvikens beställning (isen långt norrut)
	if io != null:
		var ip := ""
		if io.kind == "count":
			ip = "%d / %d\n%s%s" % [s.ice_count, io.amount, _bar(float(s.ice_count) / io.amount), "\n[color=#aaaaaa]Räknas vid lastkajen.[/color]" if full else ""]
		else:
			var irate: float = s.flow_rate(io.item)
			ip = _rate_text(irate, io.amount, s.ice_hold, io.minutes, full)
		order_label.text += "\n\n[color=#aaaaaa]FROSTVIKEN DRIVMEDEL %d AV %d[/color]\n%s [b]%s[/b]\n%s" % [io.id, B.ICE_ORDERS.size(), dot(io.item), io.text, ip]
		if full:
			order_label.text += "\n[color=#bbbbbb]%s[/color]" % (io.short if both else io.flavor)
	elif s.has_unlock("frostviken"):
		order_label.text += "\n\n[color=#aaaaaa]FROSTVIKEN DRIVMEDEL · alla beställningar klara[/color]"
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
	var lines := ["[b]Byggplats: %s[/b]" % _part_name(q.t), "Kostar: %s" % (Game.cost_text(cost) if not cost.is_empty() else "ingenting")]
	if miss.is_empty():
		lines.append("[color=#8fe0a0]Allt finns i lagren.[/color]")
	else:
		lines.append("[color=#ff9a7a][b]Saknas i lagren: %s[/b][/color]" % Game.cost_text(miss))
	var free: int = s.robots.filter(func(r): return r.chore == "").size()
	var owner = s.robot_by_id(int(q.by)) if int(q.by) != 0 else null
	if owner != null:
		lines.append("Lärling %d är på väg att bygga den." % int(owner.id))
	elif s.depots().is_empty():
		lines.append("[color=#ffd27a]Det finns inget lager. Lärlingar hämtar bara ur lager, inte ur ryggsäcken.[/color]")
	elif free == 0:
		lines.append("[color=#ffd27a]Ingen lärling är ledig. Bara lärlingar utan syssla bygger.[/color]")
	elif not miss.is_empty():
		lines.append("Lärlingen väntar tills lagren har allt.")
	else:
		lines.append("En ledig lärling hämtar materialet i närmaste lager och bygger.")
	lines.append("[color=#aaaaaa]Klick: bygg själv ur ryggsäcken · högerklick: ta bort[/color]")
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
				return "%s [b]%s[/b]-malm · %d kvar i rutan\nHåll vänster musknapp för att bryta%s" % [dot(it), B.item_name(it), s.ore_left(h.x, h.y), "" if s.in_reach(h.x, h.y) else " (gå närmare)"]
			elif s.ore.has(Vector2i(h.x, h.y)):
				return "[color=#aaaaaa]Här är malmen slut.[/color]"
			var tree: String = s.tree_at(h.x, h.y)
			if tree != "":
				var left: int = int(B.CHOP_HITS[tree]) - int(s.chop_hits.get(Vector2i(h.x, h.y), 0))
				return "%s [b]%s[/b] · ger %d ved\nHåll vänster musknapp för att hugga (%d hugg kvar)%s" % [dot("ved"), "Stort träd" if tree == "big" else "Träd", int(B.WOOD_YIELD[tree]), left, "" if s.in_reach(h.x, h.y) else " (gå närmare)"]
			if s.felled.has(Vector2i(h.x, h.y)):
				var mins: int = ceili(maxf(0.0, float(B.REGROW_TICKS - (s.tick_n - int(s.felled[Vector2i(h.x, h.y)]))) / B.TICKS_PER_MIN))
				return "[color=#aaaaaa]En stubbe. Trädet växer upp igen om cirka %d min.[/color]" % mins
		elif s.phase == "floor" and s.port_at_cell(h.x, h.y) != null:
			return "Kant: här kan en port sitta (Inport / Utport)."
		return ""
	match e.kind:
		"belt":
			return "[b]Rullband[/b]\n120 varor/min%s" % ("\nBär: %s %s" % [dot(e.item), B.item_name(e.item)] if e.item != null else "")
		"bridge":
			return "[b]Bandbro[/b]\nTvå band korsar utan att blandas."
		"splitter":
			return "[b]Delare[/b]\nFördelar rakt fram, vänster och höger i tur och ordning."
		"sorter":
			return "[b]Sorterare[/b]\n%s %s går åt vänster, allt annat rakt fram." % [dot(e.filter), B.item_name(e.filter)]
		"drill":
			var left := 0
			for dy in int(e.h):
				for dx in int(e.w):
					if s.ore.get(Vector2i(e.x + dx, e.y + dy), null) == e.item:
						left += s.ore_left(e.x + dx, e.y + dy)
			if e.get("empty", false) or left <= 0:
				return "[b]Borr[/b] på %s %s\n[color=#ffb060]Fältet under borren är tomt. Riv den och ställ den på ny malm.[/color]" % [dot(e.item), B.item_name(e.item)]
			var drate: float = B.TICKS_PER_MIN / float(Grid.drill_ticks) * maxf(e.get("pw", 1.0), 0.01)
			return "[b]Borr[/b] på %s %s\n%d/min · %d%% i arbete\n%d malm kvar under borren (räcker cirka %d min)%s" % [
				dot(e.item), B.item_name(e.item), drate, int(e.util * 100), left, int(left / drate), _power_text(e)]
		"machine":
			var st: String = {"work": "arbetar", "starve": "väntar på " + B.item_name(e.missing).to_lower() if e.missing != null else "väntar", "block": "utgången är full", "idle": "inget recept"}.get(e.status, e.status)
			var r = B.RECIPES.get(e.recipe) if e.recipe != null else null
			var rtxt := ""
			if r != null:
				var ins := []
				for it in r.inputs:
					ins.append("%d %s" % [r.inputs[it], B.item_name(it).to_lower()])
				rtxt = "\n%s → %d %s på %d s (%.0f/min)" % [", ".join(ins), r.count, B.item_name(r.output).to_lower(), r.seconds, 60.0 / r.seconds * r.count]
			var out_txt := ""
			if int(e.out) > 0 and s.phase == "bench" and main.view == "bench":
				out_txt = "\n[color=#ffd75a]%d färdiga ligger kvar i maskinen. Klicka med Välj för att ta dem, eller lägg ett band vid den gröna pilen.[/color]" % int(e.out)
			return "[b]%s[/b] · %s%s\n%d%% i arbete%s%s" % [B.MACHINES[e.mtype].name, st, rtxt, int(e.util * 100), _verbs_text(e.mtype), out_txt]
		"source":
			if e.role == "hatch":
				return "[b]Lucka[/b] %s %s\n%d av %d · klicka för att fylla på ur ryggsäcken" % [dot(e.item), B.item_name(e.item), int(e.stock), e.cap]
			if e.role == "feeder":
				return "[b]Matare[/b] %s %s · %d av %d\nLägger kristall på bandet framför sig. Klicka för att fylla på ur ryggsäcken, eller låt en lärling bära hit det den bryter." % [dot(e.item), B.item_name(e.item), int(e.stock), e.cap]
			return "[b]Inport[/b] %s %s (provkörning: obegränsat)" % [dot(e.item), B.item_name(e.item)]
		"sink":
			if e.role == "depot":
				var tot := 0
				for it in e.counts:
					tot += int(e.counts[it])
				return "[b]Lager[/b] · %d av %d platser\nBand och lärlingar lämnar varor här. Klicka för att öppna det.\nLeder ett band bort från framsidan (%s) lämnar lagret ut varorna på det." % [
					Grid.inv_slots(e), B.LAGER_SLOTS, ["norr", "öster", "söder", "väster"][int(e.rot) % 4]]
			if main.view == "floor":
				var o = s.current_order()
				return "[b]Lastkajen[/b] till Norrsken Rymdteknik\nDet som levereras är sålt. Led en del till ett lager om du vill ha kvar något.%s" % ("\n%s: %.0f/min" % [B.item_name(o.item), s.flow_rate(o.item)] if o != null else "")
			return "[b]Förråd[/b] → ryggsäcken" if e.role == "store" else "[b]Utport[/b] (provkörning)"
		"workbench":
			return "[b]Arbetsbänken[/b]\nTryck E när du står vid den."
		"instance":
			var m = s.get_module(e.module_id)
			var v = s.get_version(e.module_id, e.version)
			var lines := ["[b]%s[/b] v%d" % [m.name, e.version]]
			for o in v.card.outputs:
				lines.append("ut %s %s %.1f/min" % [dot(o.item), B.item_name(o.item), o.rate])
			for i in v.card.inputs:
				lines.append("in %s %s %.1f/min (buffert %.0f)" % [dot(i.item), B.item_name(i.item), i.rate, e.flow.inbuf.get(i.port, 0.0)])
			lines.append("%d%% i arbete · I = insyn" % int(e.flow.util * 100))
			if e.pending != null:
				lines.append("[color=#8fd8ff]väntar på uppgradering till v%d (%s)[/color]" % [e.pending, e.flow.reason])
			if e.stale:
				lines.append("[color=#ff7a6a]får inte plats för den nya versionen[/color]")
			return "\n".join(lines) + _power_text(e)
		"power":
			var d: Dictionary = B.POWER[e.ptype]
			var net = s.power_nets[e.net] if e.get("net", -1) >= 0 and e.net < s.power_nets.size() else null
			var nt := ""
			if net != null:
				nt = "\nNätet: %d kW finns, %d kW behövs · %d förbrukare" % [net.supply, net.demand, net.cons.size()]
				if net.supply <= 0.0:
					nt += "\n[color=#ffb060]Nätet har inget kraftverk som går.[/color]"
			match e.ptype:
				"pole":
					return "[b]Elstolpe[/b]\nFörsörjer borrar och containrar inom %d rutor. Hänger ihop med stolpar och kraftverk inom %d rutor.%s" % [B.POWER_REACH, B.POWER_WIRE, nt]
				"vind":
					return "[b]Vindsnurra[/b] · %d kW\nGår alltid och behöver inget bränsle.%s" % [d.kw, nt]
				"sol":
					return "[b]Solpanel[/b] · %d kW\nGår alltid och behöver inget bränsle.%s" % [d.kw, nt]
				"vedpanna":
					return "[b]Vedpanna[/b] · %d kW · %s\n%s Ved: %d av %d\nKlicka: lägg i ved ur ryggsäcken. Eller dra ett band hit. En ved räcker %d s vid full last och längre när lasten är liten.%s" % [
						d.kw, "[color=#ffb060]eldar[/color]" if e.get("lit", false) else "släckt", dot("ved"), int(e.get("wood", 0)), Grid.wood_cap(e), int(d.wood_ticks) / B.TPS, nt]
				"kolkraft":
					return "[b]Kolkraftverk[/b] · %d kW · %s\n%s Kol: %d av %d · %s Ved: %d av %d\nKlicka: lägg i kol, eller ved om du inte har kol. Eller dra ett band hit. Veden eldas först; en ved räcker %d s, ett kol %d s.%s" % [
						d.kw, "[color=#ffb060]eldar[/color]" if e.get("lit", false) else "släckt", dot("kol"), e.fuel, B.COAL_CAP, dot("ved"), int(e.get("wood", 0)), Grid.wood_cap(e),
						B.WOOD_BURN_TICKS / B.TPS, B.COAL_BURN_TICKS / B.TPS, nt]
	return ""
