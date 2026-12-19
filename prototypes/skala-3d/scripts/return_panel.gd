extends VBoxContainer
## En enda avläsning när den pausade fabrikens meny öppnas. Inga steg,
## nätkommandon eller materialuttag för att kunna visa läget.
const B = preload("res://scripts/sim/balance.gd")
const Advisor = preload("res://scripts/advisor.gd")
const Expedition = preload("res://scripts/expedition_panel.gd")
const GOLD := Color("ffc06e")
const GREEN := Color("b0d98c")
const BLUE := Color("aaccdf")
const WARNING := Color("ff987a")
var hud
var rows: VBoxContainer

## Sammanfatta den senaste igenkända handlingen i stället för att gissa
## vad spelaren tänkte göra. Äldre sparningar kan sakna logg eller ritning.
static func recent(s) -> String:
	for i in range(s.log.size() - 1, maxi(-1, s.log.size() - 65), -1):
		var ev: Dictionary = s.log[i]
		var d: Dictionary = ev.get("data", {})
		match ev.get("type", ""):
			"copy_placed", "seal", "reseal", "open_module":
				var m = s.get_module(d.get("new_module", d.get("module", "")))
				if m == null:
					continue
				var title := B.tname(m.name)
				if ev.type == "copy_placed":
					return B.t("Placed a copy of %s") % title
				if ev.type == "open_module":
					return B.t("Opened %s on the drawing board") % title
				return B.t("Sealed %s") % title
			"research_start", "research_done":
				var r = B.research_def(d.get("id", ""))
				if r != null:
					return (B.t("Started researching %s") if ev.type == "research_start" else B.t("Research complete · %s")) % B.t(r.name)
			"order_done":
				var n = d.get("order")
				if n is int and n >= 1 and n <= B.ORDERS.size():
					return B.t("Completed order %d") % n
			"robot_taught":
				return B.t("Taught an apprentice a task")
			"carrier_built":
				return B.t("Started a transport line")
			"build":
				if d.get("view") == "bench":
					return B.t("Worked on the drawing board")
				match d.get("kind"):
					"belt", "splitter", "bridge", "sorter": return B.t("Worked on the conveyor network")
					"power": return B.t("Expanded the power grid")
					"sink": return B.t("Built storage")
					"drill": return B.t("Placed a drill")
			"mine":
				if d.get("item") in B.ITEMS:
					return B.t("Mined %s") % B.item_name(d.item).to_lower()
	return ""

## Visa i första hand ett stopp på den efterfrågade linjen, sedan elfel
## och till sist närmaste övriga stopp. Bevara ordningen i kartans lista.
static func priority_stop(s, issues: Array) -> Dictionary:
	var o = s.current_order()
	var target: String = "" if o == null else (s.waiting_for() if o.kind == "expedition" else o.item)
	var needed := {}
	if target != "":
		for e in s.containers():
			var v = s.get_version(e.module_id, e.version)
			if v != null and v.card.outputs.any(func(p): return p.item == target and p.rate > 0):
				needed[e.id] = true
	var best := {}
	var best_rank := 10
	var distance := INF
	for t in issues:
		var rank := 0 if needed.has(t.id) else (2 if t.kind == "noel" else 3)
		if rank == 0 and t.kind != "noel":
			rank = 1
		var d: float = s.player.distance_squared_to(Vector2(t.x, t.y))
		if rank < best_rank or (rank == best_rank and d < distance):
			best = t
			best_rank = rank
			distance = d
	return best

func setup(ui, stamp: int) -> void:
	hud = ui
	var s = hud.main.s
	name = "ReturnPanel"
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_heading(s, stamp)
	var scroll: ScrollContainer = hud._scroll()
	scroll.name = "SummaryScroll"
	add_child(scroll)
	rows = hud._column(8)
	scroll.add_child(rows)
	_order(s)
	var tip := Advisor.suggest(s, hud.main.view, hud.motor_plan, hud.assembly_plan) if hud.main.advisor_on else {}
	var topic: String = tip.target if tip.get("action") == "Research" else ""
	var muted: bool = hud.advisor.quiet(tip)
	if muted:
		tip = {}
	var stops: Array = s.troubles() if s.phase == "floor" else []
	if not stops.is_empty():
		var stop := priority_stop(s, stops)
		if tip.get("action") == "Show gap" and tip.focus.id == stop.id:
			tip = {}
		if tip.get("focus", {}).get("id") != stop.id and not (tip.has("carrier") and stop.id == "b%d" % tip.carrier):
			_stop(s, stops, stop)
	if not tip.is_empty() and (topic == "" or topic != s.research_active):
		var label: String = B.t(tip.action) if tip.action != "" else ""
		_row("Tip", B.t("Next step"), tip.text, hud.ui_icon("idea"), GREEN, label, func(): hud.advisor.open_tip(tip))
	_research(s, topic, hud.main.advisor_on and not (muted and topic != "" and topic == s.research_active))
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 8)
	add_child(links)
	var order = s.current_order()
	links.add_child(hud._top(B.t("Recipes") + "  K", "recept", func(): hud.show_book(true, order.item if order != null else "")))
	links.add_child(hud._top(B.t("Map") + "  M", "karta", func(): hud.show_map(true)))
	links.add_child(hud._top(B.t("Messages") + "  J", "logg", func(): hud.show_log(true)))
	if s.phase == "floor":
		links.add_child(hud._top(B.t("Production") + "  T", "produktion", func(): hud.show_production(true)))

func _heading(s, stamp: int) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	add_child(line)
	if hud.main.advisor_on:
		var face := Control.new()
		face.custom_minimum_size = Vector2(48, 48)
		face.size_flags_vertical = SIZE_SHRINK_CENTER
		face.draw.connect(Advisor._portrait.bind(face))
		line.add_child(face)
	var col: VBoxContainer = hud._column(2)
	line.add_child(col)
	var title: Label = hud._h(B.t("Welcome back") if stamp > 0 else B.t("My factory"))
	title.name = "Greeting"
	title.add_theme_font_size_override("font_size", 25)
	col.add_child(title)
	var last := recent(s)
	if last != "":
		var activity: Label = hud._small(B.t("Last time · %s") % last)
		activity.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		activity.tooltip_text = activity.text
		activity.modulate = BLUE
		col.add_child(activity)
	var mins := int(s.play_ms / 60000.0)
	var time: Label = hud._small(B.t("Play time %d h %02d min") % [mins / 60, mins % 60])
	if stamp > 0:
		time.text += "\n" + B.t("Saved %s") % hud._when(stamp)
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	time.modulate = BLUE
	line.add_child(time)

func _row(key: String, title: String, detail: String, icon: Texture2D, color: Color, action: String, cb: Callable) -> VBoxContainer:
	var goal := key == "Goal"
	var card: PanelContainer = hud._surface(Color("23384a") if goal else Color("102133"), 14, 10, Color("566576") if goal else Color("294056"))
	card.name = key
	rows.add_child(card)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 13)
	card.add_child(line)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(44, 44)
	pic.size_flags_vertical = SIZE_SHRINK_CENTER
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = icon
	if key in ["Tip", "Issue"]:
		pic.modulate = color
		pic.custom_minimum_size = Vector2(30, 30)
		var pad := CenterContainer.new()
		pad.custom_minimum_size.x = 44
		pad.add_child(pic)
		line.add_child(pad)
	else:
		line.add_child(pic)
	var body: VBoxContainer = hud._column(3)
	line.add_child(body)
	var heading: Label = hud._group_label(title)
	heading.add_theme_color_override("font_color", color)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(heading)
	var text: Label = hud._h(detail)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 18 if goal else 15)
	body.add_child(text)
	if not action.is_empty():
		var go: Button = hud._top(action, "hoger", func():
			hud.show_menu(false)
			cb.call())
		go.name = key + "Action"
		go.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		go.size_flags_vertical = SIZE_SHRINK_CENTER
		go.custom_minimum_size.x = 128
		line.add_child(go)
	return body

func _order(s) -> void:
	var o = s.current_order()
	if o == null:
		var done: bool = not s.first_landing.is_empty()
		var msg := B.t("Your factory is still running. Try to beat your records.") if done else B.t("The lander is loaded. Prepare the trial on Earth.")
		if s.flight != null and not done:
			msg = B.t("Moon") if s.flight.lunar else B.t("Earth  /  Trial")
			if s.flight.finished():
				msg += "  ·  " + B.t("Trial passed")
			elif s.flight.stalled():
				msg += "  ·  " + s.flight.supply_hint()
			else:
				msg += "  ·  " + B.t("Follow the build")
		_row("Goal", B.t("Free play") if done else B.t("Ten more plates"), msg, hud.item_icon("manlandare"), GOLD, B.t("Expedition"), hud._open_order_step)
		return
	var title := B.t("Order %d of %d") % [o.id, B.ORDERS.size()]
	var progress := ""
	var fraction := 0.0
	var cargo: bool = o.kind == "expedition"
	if cargo:
		progress = Expedition.elapsed(s.loading_ticks()) + " / " + Expedition.duration(B.LOAD_TICKS)
		var missing: String = s.waiting_for()
		if missing != "":
			progress += "  ·  " + B.t("Waiting for %s") % B.item_name(missing).to_lower()
		fraction = float(s.loading_ticks()) / B.LOAD_TICKS
	elif o.kind == "flow":
		var total: int = o.minutes * B.TICKS_PER_MIN
		var rate := int(s.flow_rate(o.item))
		progress = B.t("Rate") + "  %d/%d " % [rate, o.amount] + "  ·  " + B.t("Time left") + "  " + Expedition.duration(maxi(0, total - s.flow_hold))
		if rate > 0 and rate < o.amount:
			progress += "  ·  " + B.t("Short by %d/min at the dock") % (o.amount - rate)
		fraction = float(s.flow_hold) / total
	else:
		progress = "%d / %d" % [s.order_count, o.amount]
		fraction = float(s.order_count) / o.amount
	var body := _row("Goal", title, B.t(o.text), hud.item_icon(o.item), GOLD, B.t("Expedition") if cargo else B.t("Recipes"), func():
		if cargo:
			hud.show_expedition(true)
		else:
			hud.show_book(true, o.item))
	var amount: Label = hud._small(progress)
	amount.modulate = BLUE
	amount.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(amount)
	var bar: ProgressBar = hud._stock_bar(100)
	bar.add_theme_stylebox_override("fill", hud._flat(Color("91ba6e"), Color.TRANSPARENT, 0, 0))
	bar.value = fraction * 100.0
	body.add_child(bar)

func _stop(s, stops: Array, t: Dictionary) -> void:
	var text: String = s.trouble_summary([t])
	if t.what == "instance":
		var e = s.world.find_id(t.id)
		if e != null:
			text = B.tname(s.get_module(e.module_id).name) + "  ·  " + s.trouble_text(t)
	var repair := Advisor.belt_tip(s, t) if hud.main.advisor_on else {}
	if hud.advisor.quiet(repair):
		repair = {}
	if repair.is_empty():
		text += "  ·  %d, %d" % [floori(t.x), floori(t.y)]
	else:
		text = repair.text
	_row("Issue", B.t("Stops (%d)") % stops.size(), text, hud.ui_icon("halt"), WARNING, B.t("Show stop") if repair.is_empty() else B.t("Show gap"), func():
		if hud.main.view == "bench":
			hud.main._leave_bench()
		hud.main.focus_issue(t))

func _research(s, topic: String, advice: bool) -> void:
	if not s.research_open() or s.lunar:
		return
	var id: String = s.research_active
	var label := B.t("Research")
	var text := ""
	if id != "":
		label += "  ·  %d %%" % int(100 * s.research_progress())
		if advice and Advisor._can_supply(s, id):
			text = B.t("Your backpack covers the rest. Deliver at the workshop.")
		else:
			var gaps: Dictionary = s.workshop_gaps()
			if gaps.is_empty():
				text = B.t("All parts delivered")
			elif s.workshop_haul and gaps.keys().all(func(it): return s.haul_incoming(s.workbench(), it) >= gaps[it]):
				text = B.t("Apprentices are bringing the remaining parts.")
			else:
				text = B.t("Needed at the workshop · %s") % B.cost_label(gaps)
	elif advice:
		var ready := Advisor.ready_projects(s, topic)
		if ready.is_empty():
			return
		id = ready.front()
		text = B.t("You have the parts to start this project.")
	else:
		return
	var r = B.research_def(id)
	if r != null:
		_row("Project", label, B.t(r.name) + "  ·  " + text, hud._research_icon(r.icon), BLUE, B.t("Research"), func(): hud._focus_research(id))
