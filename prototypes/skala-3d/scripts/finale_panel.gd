extends HBoxContainer
## Sista steget i samma expeditionsfönster som lasten. Behåll val och
## kontroller medan räknarna uppdateras, även när andra bygger på jorden.
const B = preload("res://scripts/sim/balance.gd")
const Moon = preload("res://scripts/sim/moon.gd")
const Game = preload("res://scripts/sim/game.gd")
const MoonView = preload("res://scripts/moon_view.gd")
var hud
var page
var stage: MoonView
var fallback: TextureRect
var drawing: Control
var _version := {}
var _edit_mid := ""
var zone: Label
var clock: Label
var origin: Label
var result: Label
var plate_icon: TextureRect
var crew_action: Button
var progress: ProgressBar
var title: Label
var status: Label
var detail: Label
var latest: Label
var readings := []
var boxes := []
var choices: VBoxContainer
var controls: HBoxContainer
var manifest: VBoxContainer
var line: OptionButton
var pilot: OptionButton
var stamp: OptionButton
var primary: Button
var _launch_ready := false
var secondary: Button
var follow: Button
var pause: Button
var speed: Button
var back: Button
var editing: Button
var _source := []
var _rendered := []
var _config := {}
var _owner_id := 0

func setup(parent_page) -> void:
	page = parent_page
	hud = page.hud
	add_theme_constant_override("separation", 14)
	var left: VBoxContainer = hud._column(9)
	left.custom_minimum_size.x = 506
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(left)
	var head: HBoxContainer = page._row()
	left.add_child(head)
	zone = page._text("", 17, page.MINT, true)
	head.add_child(zone)
	clock = page._text("", 15, page.MUTED)
	head.add_child(clock)
	var screen: PanelContainer = hud._surface(Color("081422"), 1, 1, page.STEEL)
	screen.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.custom_minimum_size.y = 268
	left.add_child(screen)
	stage = MoonView.new()
	screen.add_child(stage)
	stage.setup(hud.main)
	fallback = TextureRect.new()
	fallback.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fallback.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fallback.texture = page.preview.get_texture()
	screen.add_child(fallback)
	drawing = Control.new()
	drawing.clip_contents = true
	drawing.draw.connect(func():
		if not _version.is_empty():
			hud._draw_design(drawing, _version, _config))
	drawing.resized.connect(drawing.queue_redraw)
	screen.add_child(drawing)
	var strip: HBoxContainer = page._row(8)
	left.add_child(strip)
	origin = page._text("", 15, page.AMBER, true)
	strip.add_child(origin)
	plate_icon = TextureRect.new()
	plate_icon.custom_minimum_size = Vector2(26, 26)
	plate_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plate_icon.texture = hud.item_icon("plat")
	strip.add_child(plate_icon)
	result = page._text("", 17, page.MINT)
	strip.add_child(result)
	progress = page._bar(Moon.GOAL, page.MINT)
	left.add_child(progress)
	var shell: PanelContainer = hud._surface(Color("192f43"), 15, 14, page.STEEL)
	shell.custom_minimum_size.x = 316
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.size_flags_stretch_ratio = 0.52
	add_child(shell)
	var col: VBoxContainer = hud._column(10)
	shell.add_child(col)
	title = page._text("", 21)
	col.add_child(title)
	choices = hud._column(7)
	col.add_child(choices)
	line = _picker(B.t("Sealed design"))
	stamp = _picker(B.t("Build template"))
	pilot = _picker(B.t("Apprentice"))
	manifest = hud._column(5)
	col.add_child(manifest)
	latest = _paragraph(manifest, 17, page.TEXT)
	manifest.add_child(hud._group_label(B.t("Local production")))
	for i in 2:
		var card: PanelContainer = hud._surface(Color("102335"), 12, 9)
		manifest.add_child(card)
		var row: HBoxContainer = page._row(8)
		card.add_child(row)
		row.add_child(page._text("A" if i == 0 else "B", 18, page.AMBER if i == 0 else page.MINT, true))
		for item in ["metall", "plat"]:
			var tex := TextureRect.new()
			tex.custom_minimum_size = Vector2(26, 26)
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.texture = hud.item_icon(item)
			row.add_child(tex)
			var value: Label = page._text("0", 16)
			value.custom_minimum_size.x = 37
			row.add_child(value)
			readings.append(value)
			if item == "metall":
				row.add_child(page._text("→", 16, page.MUTED))
		card.tooltip_text = B.t("Metal mined  →  plates delivered to this storage")
	var tray: HBoxContainer = page._row(2)
	manifest.add_child(tray)
	for i in Moon.GOAL:
		var plate := TextureRect.new()
		plate.texture = hud.item_icon("plat")
		plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		plate.custom_minimum_size = Vector2(22, 25)
		plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tray.add_child(plate)
		boxes.append(plate)
	status = _paragraph(col, 16, page.MINT)
	detail = _paragraph(col, 15, page.MUTED)
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controls = page._row(6)
	col.add_child(controls)
	pause = hud._cta("", func(): command("pause"))
	speed = hud._cta("", func(): command("speed"), B.t("Change the speed here only."))
	follow = hud._cta("", _follow)
	for b in [pause, speed, follow]:
		controls.add_child(b)
	crew_action = hud._cta("", _add_apprentice)
	col.add_child(crew_action)
	primary = hud._cta("", _proceed, "", true)
	col.add_child(primary)
	var tools: HBoxContainer = page._row(6)
	col.add_child(tools)
	back = hud._cta(B.t("Cargo"), func(): page.show_finale(false))
	tools.add_child(back)
	editing = hud._cta(B.t("Drawing board"), _edit)
	tools.add_child(editing)
	secondary = hud._cta("", func(): command("return"))
	secondary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(secondary)

func _paragraph(parent: Control, size_px: int, color: Color) -> Label:
	var label: Label = page._text("", size_px, color)
	label.custom_minimum_size.x = 278
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _picker(caption: String) -> OptionButton:
	choices.add_child(hud._group_label(caption))
	var button := OptionButton.new()
	button.fit_to_longest_item = false
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.item_selected.connect(func(_idx): _plan())
	choices.add_child(button)
	return button

func _fill(box: OptionButton, options: Array, preferred) -> void:
	var pick = box.get_selected_metadata() if box.selected >= 0 and owns_plan(hud.main.s) else preferred
	if box == line and preferred != "":
		var chosen = hud.main.s.get_module(pick)
		if chosen == null or Moon.layout(chosen.versions.back()).has("error") and not Moon.layout(hud.main.s.get_module(preferred).versions.back()).has("error"):
			pick = preferred
	box.clear()
	for i in options.size():
		box.add_item(options[i][1])
		box.set_item_metadata(i, options[i][0])
		if options[i][0] == pick:
			box.select(i)
	box.disabled = box.item_count == 0
	if box.disabled:
		box.text = "—"

func owns_plan(s) -> bool:
	return _owner_id == s.get_instance_id()

func _loadout(s) -> void:
	var key := [s.get_instance_id(), s.library.map(func(m): return [m.id, m.name, m.versions.size()]),
		s.templates.map(func(t): return t.id), s.robots.map(func(r): return r.id), s.has_unlock("robot")]
	if key == _source:
		return
	_source = key
	var designs := []
	var best := ""
	var plate := ""
	for m in s.library:
		designs.append([m.id, "%s  ·  v%d" % [B.tname(m.name), m.versions.size()]])
		var v: Dictionary = m.versions.back()
		if not Moon.layout(v).has("error"):
			best = m.id
		elif v.card.outputs.any(func(p): return p.item == "plat"):
			plate = m.id
	_fill(line, designs, best if best != "" else plate)
	var layouts := [["short", B.t("Compact  ·  2 belts")], ["long", B.t("Wide  ·  6 belts")]]
	for t in s.templates:
		layouts.append([t.id, t.name])
	_fill(stamp, layouts, "short")
	var crew := []
	for r in s.robots:
		crew.append([r.id, B.t("Apprentice %d") % r.id])
	_fill(pilot, crew, -1)
	_owner_id = s.get_instance_id()
	_plan()

func _plan() -> void:
	var s = hud.main.s
	var mid: String = line.get_selected_metadata() if line.selected >= 0 else ""
	var mod_def = s.get_module(mid)
	var version: int = mod_def.versions.size() if mod_def else 0
	var rid: int = pilot.get_selected_metadata() if pilot.selected >= 0 else -1
	_config = Moon.preflight(s, mid, version, rid, stamp.get_selected_metadata())
	var ok := not _config.has("error")
	_version = mod_def.versions.back() if mod_def else {}
	drawing.visible = not ok and mod_def != null
	drawing.queue_redraw()
	fallback.visible = not ok and mod_def == null
	stage.visible = ok
	stage.sky.hide()
	status.add_theme_color_override("font_color", page.MINT if ok else page.AMBER)
	crew_action.visible = pilot.item_count == 0
	if crew_action.visible:
		crew_action.text = B.t("Place apprentice") if s.has_unlock("robot") else B.t("Research Apprentice")
		crew_action.icon = hud.ui_icon("larlingar" if s.has_unlock("robot") else "forskning")
	if ok:
		var preview := Moon.new()
		preview.setup(Game.new(), s, _config)
		stage.show_flight(preview, true)
		status.text = B.t("Check passed  ·  %d plates for the copy") % _config.cost
		detail.text = B.t("Line A supplies %d plates for the container and %d for the belts. The apprentice builds the copy. Only its output at B counts.") % [_version.card.cost.plat, _config.cost - int(_version.card.cost.plat)]
	else:
		match _config.get("field", "line"):
			"pilot": status.text = B.t("Apprentice needed")
			"stamp": status.text = B.t("Check the template")
			_: status.text = B.t("Check the design")
		detail.text = _config.error
	_update_loading(s)

func _add_apprentice() -> void:
	if not hud.main.s.has_unlock("robot"):
		hud._focus_research("robot")
	else:
		hud.close_window()
		if hud.main.view == "bench":
			hud.main._leave_bench()
		hud.main.stop_watch()
		hud.main.set_tool({"kind":"robot"})

func _update_loading(s) -> void:
	var ready: bool = s.loaded()
	plate_icon.visible = ready
	primary.disabled = not s.expedition_open() or _config.has("error")
	primary.text = B.t("Run Earth trial")
	zone.text = B.t("Sealed design") if drawing.visible else B.t("Earth  /  Test pad")
	clock.text = B.t("2 drills  ·  Solar power") if not drawing.visible else ""
	if drawing.visible and _config.get("wall", -1) >= 0:
		clock.text = B.t("Red ×  ·  Move to the green edge")
	if ready:
		origin.text = B.t("A   ·   Material for the build")
		result.text = B.t("B   ·   Copy   %d / 10") % 0
		progress.max_value = Moon.GOAL
		progress.value = 0
	else:
		var waiting: String = s.waiting_for()
		origin.text = B.t("Loading lander") if waiting == "" else B.t("Waiting for %s") % B.item_name(waiting).to_lower()
		result.text = "%s  /  %s" % [page.elapsed(s.loading_ticks()), page.duration(B.LOAD_TICKS)]
		progress.max_value = B.LOAD_TICKS
		progress.value = s.loading_ticks()

func _edit() -> void:
	var s = hud.main.s
	var mid: String = line.get_selected_metadata() if line.selected >= 0 else ""
	if mid != "" and s.get_module(mid) == null:
		_loadout(s)
		return
	if mid == "" or s.bench.editing == mid:
		hud.close_window()
		hud.main._enter_bench()
		hud.main.set_tool({"kind":"select"})
		focus_port(mid)
		return
	if s.bench_has_content():
		hud.ask(B.t("Replace the current drawing with %s? Unsealed changes will be lost.") % B.tname(s.get_module(mid).name), B.t("Open design"), _open.bind(mid))
	else:
		_open(mid)

func _open(mid: String) -> void:
	if not owns_plan(hud.main.s) or hud.main.s.get_module(mid) == null or not hud.bench_free("open:" + mid):
		return
	_edit_mid = mid
	hud.close_window()
	hud.main.act("open_module", [mid])

func focus_port(mid: String) -> void:
	var main = hud.main
	var b = main.s.bench
	if mid != "" and b.editing == mid and _config.get("port", "") != "":
		for e in b.grid.entities:
			if e.get("port_id", "") == _config.port:
				main.selected_id = e.id
				hud.flow_overlay.show_bench_port(e, _config.get("wall", -1))
				hud.refresh_context()
				break
	_edit_mid = ""

func _follow() -> void:
	stage.follow = not stage.follow
	_rendered.clear()
	refresh()

func _proceed() -> void:
	var f = hud.main.s.flight
	if f == null:
		if hud.main.s.expedition_open() and not _config.has("error") and not _config.is_empty():
			hud.main.act("rehearse", [_config.mid, _config.version, _config.pilot, _config.stamp])
			refresh()
	elif f.finished() and not f.lunar and (not _launch_ready or not hud.main.s.loaded()):
		page.show_finale(false)
	elif f.finished() and not f.lunar:
		command("launch")
	elif f.finished():
		hud.close_window()
	else:
		command("return")

func command(op: String) -> void:
	var f = hud.main.s.flight
	if f != null:
		hud.main.act("flight_control", [op, f.plan.serial])
		refresh()

func refresh() -> void:
	var s = hud.main.s
	var f: Moon = s.flight
	hud.page_title.text = B.t("Ten more plates") if s.loaded() else B.t("Plan Moon build")
	var key := [s.get_instance_id(), f.get_instance_id() if f else 0, s.tick_n / 3, s.loaded()]
	if f:
		key.append_array([f.speed, f.paused, f.finished(), f.stalled(), f.approach > 0])
	if f != null and key == _rendered:
		return
	_rendered = key
	choices.visible = f == null
	editing.visible = f == null
	manifest.visible = f != null
	back.visible = f == null or not f.finished() or s.loaded()
	secondary.visible = f != null and not f.stalled()
	if f == null:
		controls.hide()
		primary.show()
		title.text = B.t("Prepare the lander") if s.loaded() else B.t("Preflight check")
		_loadout(s)
		_update_loading(s)
		return
	crew_action.hide()
	plate_icon.show()
	if stage.flight != f:
		_source.clear()
		stage.show()
		fallback.hide()
		drawing.hide()
		progress.max_value = Moon.GOAL
		stage.show_flight(f, false)
	var p := f.plan
	var ended := f.finished()
	_launch_ready = ended and not f.lunar and s.loaded()
	if ended:
		stage.follow = false
	var stopped := f.stalled()
	var landed := f.approach == 0
	var r: Dictionary = f.sim.robots.front()
	var done := f.plates(1)
	for i in 2:
		readings[2 * i].text = str(f.drills[i].get("n", 0))
		readings[2 * i + 1].text = str(f.plates(i))
	for i in boxes.size():
		boxes[i].modulate = Color.WHITE if done > i else Color(0.55, 0.74, 0.88, 0.26)
	var carry := int(r.carry.get("plat", 0))
	var count := mini(p.cost, f.plates(0))
	zone.text = B.t("Moon  /  First outpost") if f.lunar else B.t("Earth  /  Trial")
	clock.text = page.duration(f.sim.tick_n) if landed else B.t("Landing in %d s") % ceili(float(f.approach) / B.TPS)
	origin.text = B.t("A   ·   Build materials   %d / %d") % [count, p.cost]
	result.text = B.t("B   ·   Copy   %d / 10") % done
	progress.value = done
	latest.text = "%s  ·  v%d\n%s" % [B.tname(p.name), p.version, B.t("Apprentice %d") % p.pilot]
	status.add_theme_color_override("font_color", page.AMBER if stopped else page.MINT)
	controls.visible = not ended and not stopped
	pause.text = B.t("Resume") if f.paused else B.t("Pause")
	speed.text = "×%d" % f.speed
	follow.disabled = not landed
	follow.text = B.t("Overview") if stage.follow else B.t("Follow")
	secondary.text = B.t("New trial") if ended else B.t("Change loadout")
	if f.lunar and not ended:
		secondary.text = B.t("Restart on Earth")
	secondary.tooltip_text = B.t("End this run and keep the cargo.")
	primary.visible = ended or stopped
	primary.disabled = false
	if ended:
		title.text = B.t("Order complete") if f.lunar else B.t("Trial passed")
		status.text = B.t("10 plates from the copy")
		if f.lunar:
			detail.text = B.t("You made the first ten. Your apprentice built the line that made the last ten on the Moon. Your factory on Earth keeps running.")
			primary.text = B.t("Continue building")
		elif not s.loaded():
			var missing: String = s.waiting_for()
			status.text = B.t("Loading lander") + "  ·  " + page.elapsed(s.loading_ticks()) + " / " + page.duration(B.LOAD_TICKS)
			detail.text = B.t("Trial passed. You can launch once the lander is loaded.")
			if missing != "":
				status.add_theme_color_override("font_color", page.AMBER)
				status.text = B.t("Waiting for %s") % B.item_name(missing).to_lower()
			primary.text = B.t("View cargo")
		else:
			detail.text = B.t("The copy works. Its test output stays here. On the Moon both storages start empty again.")
			primary.text = B.t("Launch for the Moon")
	elif stopped:
		title.text = B.t("Supply stopped")
		status.text = f.supply_hint()
		detail.text = B.t("Check the drill and the connection to the press. Retry with shorter belts. Your cargo is safe.")
		primary.text = B.t("Back to the test pad")
	elif not landed:
		title.text = B.t("Approaching the Moon")
		status.text = B.t("One line on board")
		detail.text = B.t("Two local metal fields. Two empty storages. Your apprentice has to build the second line here.")
	elif f.built:
		title.text = B.t("Copy online")
		status.text = B.t("Built in %s") % page.duration(f.built)
		detail.text = B.t("Follow the lower belt. Only plates delivered to storage B count towards the final ten.")
	else:
		title.text = B.t("Building the copy")
		status.text = B.t("Built   %d / %d parts") % [p.parts.size() - f.sim.sites.size(), p.parts.size()]
		if r.state == "build":
			detail.text = B.t("Assembling the next part on the marked site.")
		elif carry > 0:
			detail.text = B.t("Carrying %d plates from storage A to the construction site.") % carry
		elif r.state == "fetch":
			detail.text = B.t("Collecting plates from storage A.")
		else:
			detail.text = B.t("Line A still needs to deliver %d plates for the copy. The apprentice collects them one part at a time.") % maxi(0, p.cost - count)
