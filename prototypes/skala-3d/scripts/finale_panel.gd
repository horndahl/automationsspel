extends Control
## Slutfilmen följer själva bygget. Stängning påverkar inte månen.
const B = preload("res://scripts/sim/balance.gd")
const MoonView = preload("res://scripts/moon_view.gd")
const SHADE := """
shader_type canvas_item;
uniform float reveal = 0.0;
void fragment() {
	float edge = .74*(1.-smoothstep(.0,.16,UV.y)) + .93*smoothstep(.71,.99,UV.y);
	float panel = .99 - .99*smoothstep(.34,.60,UV.x);
	COLOR=vec4(.023,.055,.10, mix(edge, max(.22*edge,panel),reveal));
}
"""
var hud
var stage: MoonView
var veil: ShaderMaterial
var captions: VBoxContainer
var subtitle: Label
var materials: HBoxContainer
var builder: Label
var progress: ProgressBar
var amount: Label
var playback: Button
var counter: HBoxContainer
var tally: Label
var result: CenterContainer
var story: VBoxContainer
var heading: Label
var stats_title: Label
var partial: Label
var next_step: Label
var values := {}
var primary: Button
var orders: Button
var back: Button
var _session := -1
var _last := -1
var _elapsed := 0.0
var _ended := false
var _revision := -1

func setup(page) -> void:
	hud = page.hud
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	stage = MoonView.new()
	add_child(stage)
	stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.setup(hud.main)
	stage.sky.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var layer := ColorRect.new()
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil = ShaderMaterial.new()
	veil.shader = Shader.new()
	veil.shader.code = SHADE
	layer.material = veil

	var bar = page._row(12)
	add_child(bar)
	bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	bar.offset_left = 32
	bar.offset_right = -32
	bar.offset_top = 23
	bar.offset_bottom = 59
	bar.add_child(_icon(hud.ui_icon("expedition"), 28))
	bar.add_child(page._text("SKALA 3D", 18, page.AMBER))
	bar.add_child(page._text(" /  " + B.t("Ten more plates"), 17))
	playback = hud._top("", "paus", hud.main.toggle_pause, B.t("Pause (space)"))
	bar.add_child(playback)
	bar.add_spacer(false)
	back = hud._button(B.t("Back to factory") + "    Esc", hud.close_window)
	bar.add_child(back)
	captions = hud._column(10)
	add_child(captions)
	captions.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	captions.offset_top = -126
	captions.offset_bottom = -26
	captions.alignment = BoxContainer.ALIGNMENT_CENTER
	subtitle = page._text("", 24)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	captions.add_child(subtitle)
	materials = page._row(10)
	materials.alignment = BoxContainer.ALIGNMENT_CENTER
	captions.add_child(materials)
	builder = page._text("", 16, page.MUTED)
	materials.add_child(builder)
	materials.add_child(_icon(hud.item_icon("plat"), 26))
	progress = page._bar(1, page.AMBER)
	progress.custom_minimum_size = Vector2(146, 7)
	progress.size_flags_vertical = SIZE_SHRINK_CENTER
	materials.add_child(progress)
	amount = page._text("", 17, page.AMBER)
	amount.custom_minimum_size.x = 78
	materials.add_child(amount)
	counter = page._row(9)
	counter.alignment = BoxContainer.ALIGNMENT_CENTER
	captions.add_child(counter)
	for i in 10:
		counter.add_child(_icon(hud.item_icon("plat"), 30))
	tally = page._text("", 19, page.MINT)
	tally.custom_minimum_size.x = 84
	counter.add_child(tally)

	result = CenterContainer.new()
	add_child(result)
	result.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	result.anchor_right = 0.47
	result.hide()
	story = hud._column(16)
	result.add_child(story)
	heading = page._text(B.t("You completed Skala 3D!"), 36, page.AMBER)
	story.add_child(heading)
	story.add_child(_wrap(page, B.t("You made the first ten plates in the garage. On the Moon, the line your apprentice built has just made ten more."), 18, page.TEXT))
	stats_title = page._text("", 14, page.MINT)
	story.add_child(stats_title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	story.add_child(grid)
	for field in [
		["seconds", B.t("Play time"), hud.ui_icon("clock")],
		["units", B.t("Goods produced"), hud.ui_icon("produktion")],
		["plates", B.t("Plates on Earth"), hud.item_icon("plat")],
		["litres", B.t("Fluids produced"), hud.ui_icon("droppe")],
		["shipped", B.t("Delivered to docks"), hud.ui_icon("flode")],
		["research", B.t("Projects completed"), hud.ui_icon("forskning")]]:
		var tile = hud._surface(Color("142a3fe6"), 14, 8, Color("2a455e"))
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(tile)
		var row = page._row(12)
		tile.add_child(row)
		row.add_child(_icon(field[2], 26))
		var col = hud._column(0)
		row.add_child(col)
		col.add_child(page._text(field[1], 14, page.MUTED))
		values[field[0]] = page._text("", 23)
		col.add_child(values[field[0]])
	partial = _wrap(page, B.t("Production totals start when recording began in this save."), 14, page.MUTED)
	story.add_child(partial)
	next_step = _wrap(page, "", 17, page.TEXT)
	story.add_child(next_step)
	story.add_child(_wrap(page, B.t("Future versions will bring new orders from the Moon and other places."), 14, page.MUTED))
	var buttons = page._row(10)
	story.add_child(buttons)
	primary = hud._cta(B.t("Continue building"), hud.close_window, "", true)
	primary.size_flags_horizontal = SIZE_EXPAND_FILL
	primary.custom_minimum_size.y = 44
	buttons.add_child(primary)
	orders = hud._cta(B.t("Industry era") + "  ·  F4", hud.show_industry.bind(true), B.t("Continue with new orders on Earth."))
	orders.size_flags_horizontal = SIZE_EXPAND_FILL
	orders.custom_minimum_size.y = 44
	buttons.add_child(orders)
	var details = hud._button("", hud.show_production.bind(true), B.t("Production"))
	details.icon = hud.ui_icon("produktion")
	details.add_theme_constant_override("icon_max_width", 20)
	buttons.add_child(details)
	resized.connect(_fit)
	_fit()
	visibility_changed.connect(func(): _session = -1)

func _icon(tex: Texture2D, pixels: int) -> TextureRect:
	var img := TextureRect.new()
	img.texture = tex
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.custom_minimum_size = Vector2(pixels, pixels)
	return img

func _wrap(page, message: String, px: int, tint: Color) -> Label:
	var label: Label = page._text(message, px, tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _fit() -> void:
	story.custom_minimum_size.x = clampf(size.x * 0.405, 416, 630)
	story.add_theme_constant_override("separation", clampi(int((size.y - 535) / 16), 6, 22))
	heading.add_theme_font_size_override("font_size", clampi(int(story.custom_minimum_size.x * .074), 29, 42))
	subtitle.add_theme_font_size_override("font_size", clampi(int(size.x * .0185), 17, 30))
	result.offset_top = 48

static func _count(n: int) -> String:
	var digits := str(n)
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, " ")
	return digits

func _summary(s) -> void:
	var totals: Dictionary = s.journey_stats()
	stats_title.text = B.t("Current totals").to_upper() if s.journey.is_empty() else B.t("At the finish").to_upper()
	partial.visible = totals.partial
	for key in values:
		values[key].text = _count(totals[key])
	var t: int = totals.seconds
	values.seconds.text = "%02d:%02d:%02d" % [t / 3600, t / 60 % 60, t % 60]
	values.litres.text += " L"
	_revision = s.industry.get("revision", 0)
	next_step.text = B.t("Your factory keeps running. Build freely or open the order book to choose one of three projects on Earth.")
	if s.industry.get("active", -1) >= 0:
		next_step.text = B.t("In progress on Earth · %s") % B.t(s.industry.runs[s.industry.active].title)

func _reveal(fade: float) -> void:
	stage.ending = fade
	veil.set_shader_parameter("reveal", fade)
	result.visible = fade > 0.18
	result.modulate.a = smoothstep(0.18, 1, fade)
	captions.visible = fade < 1
	captions.modulate.a = 1.0 - smoothstep(0, 0.4, fade)
	back.visible = fade < 1
	playback.visible = not _ended

func refresh() -> void:
	var s = hud.main.s
	var f = s.flight
	var done: bool = not s.first_landing.is_empty()
	if _session != s.get_instance_id() or stage.flight != f:
		_session = s.get_instance_id()
		_elapsed = 0.0
		_last = -1
		_ended = done
		_reveal(1.0 if done else 0.0)
		stage.visible = f != null
		stage.sky.show()
		if f != null:
			stage.show_flight(f)
			var pilot := B.t("Onboard apprentice") if f.plan.get("onboard", false) else B.t("Apprentice %d") % f.plan.pilot
			var blueprint := B.t("Lander press") if f.plan.has("standard") else B.tname(f.plan.name)
			if blueprint.length() > 28:
				blueprint = blueprint.left(27) + "…"
			builder.text = "%s   ·   %s v%d" % [pilot, blueprint, f.plan.version]
			progress.max_value = f.plan.cost
		else:
			stage.flight = null
		if done:
			_summary(s)
	if _ended and _revision != s.industry.get("revision", 0):
		_summary(s)
	if _ended or f == null:
		return
	var paused: bool = hud.main.paused
	var speed := B.t("Paused") if paused else "×1"
	if playback.text != speed:
		playback.text = speed
		playback.icon = hud.ui_icon("spela" if paused else "paus")
	var n: int = f.plates(1)
	var step := 0
	if f.built > 0:
		step = 3
	elif f.plates(0) >= f.plan.cost or (f.sim.sites.size() < 3 and f.plates(0) > 0.5 * f.plan.cost):
		step = 2
	elif f.approach == 0:
		step = 1
	if step != _last:
		_last = step
		materials.visible = step == 1 or step == 2
		counter.visible = step == 3
		match step:
			0: subtitle.text = B.t("You made the first ten plates in your garage.")
			1: subtitle.text = B.t("The first line turns lunar metal into building material.")
			2: subtitle.text = B.t("Your apprentice uses those plates to build a copy.")
			3: subtitle.text = B.t("Now the copy makes the last ten plates.")
		subtitle.modulate.a = 0
		subtitle.create_tween().tween_property(subtitle, "modulate:a", 1.0, 0.32)
	if materials.visible:
		var made := mini(f.plan.cost, f.plates(0))
		progress.value = made
		amount.text = "%d / %d" % [made, f.plan.cost]
	if counter.visible:
		tally.text = "  %d / 10" % n
		for i in 10:
			counter.get_child(i).modulate.a = 1.0 if i < n else 0.24
	if done:
		_ended = true
		playback.hide()
		_summary(s)

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	if not _ended:
		refresh()
	if _ended and stage.ending < 1.0:
		_elapsed += dt
		_reveal(smoothstep(1.35, 2.85, _elapsed))
