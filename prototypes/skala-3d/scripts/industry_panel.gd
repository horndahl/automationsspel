extends PanelContainer
## Tre förslag på samma nivå. Endast aktiva etappens mätvärden uppdateras
## löpande, så att knappar, fokus och rullning ligger kvar under leveransen.
const B = preload("res://scripts/sim/balance.gd")
const Industry = preload("res://scripts/sim/industry.gd")
const Scenery = preload("res://scripts/industry_scenery.gd")
const UI = preload("res://scripts/expedition_panel.gd")
const Report = preload("res://scripts/production_report.gd")
const ACCENTS := [Color("8dc9ff"), Color("ffbd69"), Color("91dca7")]
var hud
var _stamp := []
var _rows := {}
var _stocks := []
var _time: Label
var _held: ProgressBar
var _tip: Label
var _preview := 0
var _focus := {}
var _dock_button: Button
var _roomy := false
var _sample := -1

func _set_preview(level: int) -> void:
	_preview = level
	refresh.call_deferred()

func _wrap(caption: String, px := 15, col := UI.TEXT) -> Label:
	var label := UI._text(caption, px, col, true)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _icon(it: String, px: int) -> TextureRect:
	var img := TextureRect.new()
	img.texture = hud.item_icon(it)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.custom_minimum_size = Vector2(px, px)
	return img

func _tile(parent, bg: Color, edge := Color.TRANSPARENT, pad := 14) -> VBoxContainer:
	var surface = hud._surface(bg, pad, pad, edge)
	surface.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(surface)
	var col = hud._column(12 if _roomy else 5)
	surface.add_child(col)
	return col

func _choose(slot: int, revision: int) -> void:
	hud.main.act("industry_choice", [slot, revision])

func _title(col, project: Dictionary) -> void:
	var line := UI._row()
	col.add_child(line)
	line.add_child(_icon(["sondmodul", "stal", "drivcell"][project.client], 60 if _roomy else 42))
	var heading = hud._column(2)
	line.add_child(heading)
	heading.add_child(_wrap(Industry.CLIENTS[project.client].to_upper(), 13, ACCENTS[project.client]))
	heading.add_child(_wrap(B.t(project.title), 23 if _roomy else 18))

static func stage_name(p: Dictionary, i: int) -> String:
	var name_key := B.t("Materials") if i == 0 else B.t("Delivery")
	if p.seconds > 0:
		name_key = B.t("Joint operation") if not p.customers.is_empty() else B.t("Production run")
		name_key += "  ·  %d min" % (p.seconds / 60)
	return "%d   %s" % [i + 1, name_key]

func _phase(col, project: Dictionary, i: int, track: bool) -> void:
	var p: Dictionary = project.phases[i]
	var step: int = project.get("step", -1)
	var current := step == i
	var done := step > i
	var accent: Color = ACCENTS[project.client]
	var block := _tile(col, Color("1b3347") if current else Color("15293b"), accent if current else Color.TRANSPARENT, 12 if _roomy else 7)
	var head := UI._row(5)
	block.add_child(head)
	head.add_child(_wrap(stage_name(p, i), 16 if _roomy else 14, accent if current else UI.MUTED))
	if done:
		head.add_child(UI._text("✓ " + B.t("Done"), 14, UI.MINT))
	if p.seconds > 0 and current:
		_time = UI._text("%s / %s" % [Report.duration(project.held), Report.duration(p.seconds)], 14, UI.MINT)
		head.add_child(_time)
	for it in p.items:
		var line := UI._row(7)
		block.add_child(line)
		line.add_child(_icon(it, 38 if _roomy else 25))
		var product = hud._column(0)
		line.add_child(product)
		product.add_child(_wrap(B.item_name(it), 17 if _roomy else 15))
		if not track and p.seconds == 0 and not done:
			var stock := _wrap("", 13, UI.MUTED)
			product.add_child(stock)
			_stocks.append({"item":it, "label":stock, "need":p.items[it] - (project.delivered.get(it, 0) if current else 0)})
		if p.customers.has(it):
			product.add_child(_wrap(Industry.CLIENTS[p.customers[it]], 13, UI.MUTED))
		var amount := UI._text(goal(project, i, it), 18 if _roomy else 15, UI.MINT if done else UI.TEXT)
		line.add_child(amount)
		if current and track:
			_rows[it] = {"amount": amount}
			if p.seconds == 0:
				var bar := UI._bar(p.items[it], accent)
				block.add_child(bar)
				_rows[it].bar = bar
	if current and track and p.seconds > 0:
		_held = UI._bar(p.seconds, UI.MINT)
		block.add_child(_held)

static func goal(project: Dictionary, i: int, it: String) -> String:
	var p: Dictionary = project.phases[i]
	var target := str(Industry.total(p, it))
	if project.get("step", -1) == i:
		target = "%d / %s" % [Industry.received(project, it), target]
	return target + ("  ·  %d/min" % p.items[it] if p.seconds > 0 else "")

func _offers(body, book: Dictionary) -> void:
	var level: int = book.get("level", 1)
	var before_landing := _preview == 1
	var header := UI._row()
	body.add_child(header)
	header.add_child(_wrap(B.t("Industry level %d") % level, 24, UI.AMBER))
	if before_landing:
		var cargo = hud._top(B.t("Expedition") + "  ·  O", "expedition", hud.show_expedition.bind(true))
		cargo.name = "BackToCargo"
		header.add_child(cargo)
	elif _preview:
		var back = hud._top(B.t("Current project"), "vanster", _set_preview.bind(0), B.t("Back to the current delivery"))
		back.name = "CurrentProject"
		header.add_child(back)
	elif book.get("last", "") != "":
		header.add_child(UI._text("✓ " + B.t(book.last), 15, UI.MINT))
	var intro := B.t("Choose one project. Finishing it replaces all three offers, including paused projects.")
	if before_landing:
		intro = B.t("Preview · Prepare now. After the Moon landing, choose one project or keep building freely.")
	elif _preview:
		intro = B.t("Preview only. Prepare supplies now and choose one project when the current level is complete.")
	body.add_child(_wrap(intro, 16, UI.MUTED))
	var cards := UI._row(16 if _roomy else 10)
	cards.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(cards)
	for slot in Industry.CLIENTS.size():
		var project: Dictionary = book.get("runs", {}).get(slot, {})
		var parked := not project.is_empty()
		if not parked:
			project = Industry.offer(level, slot)
		var col := _tile(cards, Color("0d1e2e"), UI.STEEL, 20 if _roomy else 11)
		if _roomy or project.phases.size() < 3:
			col.add_child(Scenery.new(slot))
		_title(col, project)
		for i in project.phases.size():
			_phase(col, project, i, false)
		if not _roomy and project.phases.size() == 3:
			col.add_spacer(false)
		if _preview:
			var links := UI._row(5)
			col.add_child(links)
			var seen := {}
			for phase in project.phases:
				seen.merge(phase.items)
			for it in seen:
				var link = hud._top(B.item_name(it) if seen.size() <= 2 else "", "recept", hud.show_book.bind(true, it), B.t("Recipe") + " · " + B.item_name(it))
				link.icon = hud.item_icon(it)
				link.name = "Recipe_" + it
				link.add_theme_color_override("icon_normal_color", Color.WHITE)
				link.add_theme_constant_override("icon_max_width", 22)
				links.add_child(link)
			continue
		var button = hud._cta(B.t("Resume project") if parked else B.t("Accept project"), _choose.bind(slot, book.get("revision", 0)), "", true)
		button.name = "Accept%d" % slot
		button.custom_minimum_size.y = 42 if _roomy else 38
		col.add_child(button)
	var footer := UI._row()
	body.add_child(footer)
	var note := B.t("Free building · The dock waits until you accept a project. Reopen with F4.")
	if before_landing:
		note = B.t("Only current orders use the dock. Set aside these goods on a separate belt.")
	elif _preview:
		note = B.t("The dock is still working on your current project.")
	footer.add_child(_wrap(note, 15, UI.MUTED))
	footer.add_child(hud._button(B.t("Continue building"), hud.close_window))

func _store_link(it: String) -> Button:
	var tip := B.t("Show on the map which storages have %s") % B.item_name(it).to_lower()
	var button: Button = hud._top("", "karta", hud.show_item_stores.bind(it), tip)
	button.name = "Stores_" + it
	button.custom_minimum_size = Vector2(38, 38)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	return button

## För en kommande mängdleverans går det att samla hela partiet i förväg.
## En tidsstyrd etapp behöver i stället sin löpande takt.
func _prepare(col, project: Dictionary) -> void:
	if project.step + 1 >= project.phases.size():
		return
	var pending: Dictionary = project.phases[project.step + 1]
	if pending.seconds > 0:
		return
	col.add_child(hud._group_label(B.t("Prepare the next delivery")))
	for it in pending.items:
		var box := _tile(col, Color("172e42"), Color.TRANSPARENT, 8)
		var row := UI._row(6)
		box.add_child(row)
		row.add_child(_icon(it, 36))
		var info = hud._column(2)
		row.add_child(info)
		info.add_child(_wrap("%d × %s" % [pending.items[it], B.item_name(it)], 17))
		var stock := _wrap("", 14, UI.MUTED)
		info.add_child(stock)
		var stores := _store_link(it)
		row.add_child(stores)
		_stocks.append({"item":it, "label":stock, "need":pending.items[it], "stores":stores})
		var recipe = hud._top("", "recept", hud.show_book.bind(true, it), B.t("Recipe") + " · " + B.item_name(it))
		recipe.custom_minimum_size = Vector2(38, 38)
		recipe.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(recipe)

func _current(body, book: Dictionary, project: Dictionary) -> void:
	var header := UI._row()
	body.add_child(header)
	header.add_child(_wrap(B.t("Industry level %d") % book.level + "    ·    " + B.t("Stage %d of %d") % [project.step + 1, project.phases.size()], 21, UI.AMBER))
	var next = hud._top(B.t("Preview level %d") % (book.level + 1), "hoger", _set_preview.bind(book.level + 1), B.t("See upcoming projects without pausing this delivery."))
	next.name = "PreviewLevel"
	header.add_child(next)
	var pause = hud._top(B.t("Free building"), "paus", _choose.bind(-1, book.revision), B.t("Pause this project and keep its deliveries and time."))
	pause.name = "PauseProject"
	header.add_child(pause)
	var split := UI._row(14)
	split.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(split)
	var left := _tile(split, Color("0d1e2e"), UI.STEEL)
	if project.phases.size() < 3 or _roomy:
		left.add_child(Scenery.new(project.client))
	_title(left, project)
	for i in project.phases.size():
		_phase(left, project, i, true)
	var right := _tile(split, Color("0d1e2e"), UI.STEEL)
	var p := Industry.phase(project)
	right.add_child(_wrap(B.t("Deliver to the loading dock"), 22, UI.TEXT))
	right.add_child(_wrap(B.t("The dock holds up to one minute of each item. If anything runs out, the timer stops and all supplies are kept.") if p.seconds else B.t("Only the current stage is accepted. Extra goods stay on the belts."), 16, UI.MUTED))
	for it in p.items:
		var box := _tile(right, Color("172e42"), Color.TRANSPARENT, 12 if _roomy else 8)
		var line := UI._row(6)
		box.add_child(line)
		line.add_child(_icon(it, 36))
		var info = hud._column(2)
		line.add_child(info)
		info.add_child(_wrap(B.item_name(it), 17))
		_rows[it].supply = _wrap("", 14, UI.MUTED)
		info.add_child(_rows[it].supply)
		_rows[it].stores = _store_link(it)
		line.add_child(_rows[it].stores)
		for action in [["produktion", B.t("Production"), hud.expedition_panel.production.bind(it)], ["recept", B.t("Recipe"), hud.show_book.bind(true, it)]]:
			var btn = hud._top("", action[0], action[2], action[1] + " · " + B.item_name(it))
			btn.custom_minimum_size = Vector2(38, 38)
			btn.size_flags_vertical = SIZE_SHRINK_CENTER
			line.add_child(btn)
	_tip = _wrap("", 16, UI.AMBER)
	right.add_child(_tip)
	_prepare(right, project)
	right.add_spacer(false)
	_dock_button = hud._cta(B.t("Show dock"), _dock, "", true)
	right.add_child(_dock_button)
	body.add_child(_wrap(B.t("Choose Free building to pause the project. Open the order book with F4 to resume it."), 14, UI.MUTED))

func _dock() -> void:
	if not _focus.is_empty():
		hud.close_window()
		hud.main.focus_issue(_focus)
		return
	var dock = hud.main.s.world.at(B.DELIVERY.position.x, B.DELIVERY.position.y)
	hud.close_window()
	if dock != null:
		hud.main.focus_issue({"kind":"sink", "id":dock.id, "x":dock.x + dock.w * 0.5, "y":dock.y + dock.h * 0.5})

static func _holdings(s, stock: Dictionary, it: String) -> String:
	var text := B.t("In storage %d") % stock.get(it, 0)
	var carried: int = s.store.get(it, 0)
	if carried > 0:
		text += " · " + B.t("Backpack %d") % carried
	return text

func refresh(reopen := false) -> void:
	var s = hud.main.s
	var book: Dictionary = s.industry
	var project := Industry.active(s)
	_roomy = size.y >= 790 and size.x >= 1350
	if s.first_landing.is_empty():
		_preview = 1
	elif reopen or project.is_empty() or _preview != book.level + 1:
		_preview = 0
	var key := [s.get_instance_id(), book.get("revision", 0), _roomy, _preview]
	if key != _stamp:
		_stamp = key
		_rows.clear()
		_stocks.clear()
		_time = null
		_held = null
		_sample = -1
		for child in get_children():
			remove_child(child)
			child.queue_free()
		var sc = hud._scroll()
		add_child(sc)
		var body = hud._column(16 if _roomy else 8)
		body.size_flags_vertical = SIZE_EXPAND_FILL
		sc.add_child(body)
		if project.is_empty() or _preview:
			_offers(body, {"level":_preview} if _preview else book)
		else:
			_current(body, book, project)
	var sample: bool = _sample != s.tick_n / B.TPS
	var stock := {}
	if sample:
		_sample = s.tick_n / B.TPS
		stock = s.stock_totals()
		for field in _stocks:
			var count: int = stock.get(field.item, 0)
			var enough: bool = count + s.store.get(field.item, 0) >= field.need
			field.label.text = _holdings(s, stock, field.item) + ("  ✓" if enough else "")
			field.label.add_theme_color_override("font_color", UI.MINT if enough else UI.MUTED)
			if field.has("stores"):
				field.stores.disabled = count == 0
	if project.is_empty() or _preview:
		return
	var p := Industry.phase(project)
	for it in _rows:
		var row: Dictionary = _rows[it]
		row.amount.text = goal(project, project.step, it)
		if row.has("bar"):
			row.bar.value = project.delivered.get(it, 0)
	if _held != null:
		_held.value = project.held
		_time.text = "%s / %s" % [Report.duration(project.held), Report.duration(p.seconds)]
	if sample:
		var rates: Dictionary = s.production.project_rates()
		for it in _rows:
			var produced: Vector3 = rates.get(it, Vector3.ZERO)
			# Minuthistoriken börjar om efter omladdning. Noll betyder då
			# bara att vi ännu inte hunnit observera ett produktionsvarv.
			var measuring: bool = s.production.seconds < 10 and produced.x == 0
			_rows[it].stores.disabled = stock.get(it, 0) == 0
			_rows[it].supply.text = B.t("Measuring rate") if measuring else B.t("Made %s/min") % Report.number(produced.x)
			if p.seconds:
				var reserve := Industry.coverage(project, it)
				_rows[it].supply.text += "  ·  " + (B.t("Reserve %d s") % reserve if reserve else B.t("Waiting for delivery"))
				_rows[it].supply.add_theme_color_override("font_color", UI.MUTED if reserve else UI.AMBER)
			_rows[it].supply.text += "\n" + _holdings(s, stock, it)
			if not p.seconds and s.production.stage_seconds() >= 5 and produced.z > 0 and Industry.remaining(project, it) > 0:
				var seconds := ceili(60.0 * Industry.remaining(project, it) / produced.z)
				_rows[it].supply.text += "\n" + B.t("At %s/min, about %s left.") % [Report.number(produced.z), Report.duration(seconds)]
		var advice: Dictionary = hud.advisor.industry_tip(s, project, rates, stock)
		_tip.text = advice.text
		_focus = advice.get("focus", {})
		_dock_button.text = B.t("Show dock") if _focus.is_empty() else B.t(advice.action)
