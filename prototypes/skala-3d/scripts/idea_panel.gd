extends HBoxContainer
## Tre fasta platser så att listan under inte hoppar när en idé blir klar.
const B = preload("res://scripts/sim/balance.gd")
const Ideas = preload("res://scripts/sim/apprentice_ideas.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const GOLD := Color("ffc165")
const GREEN := Color("a6d78e")
const BLUE := Color("a9c7d9")
var cards := {}

static func task(id: String) -> String:
	match id:
		"robot2": return B.t("units mined")
		"sele": return B.t("full deliveries")
		_: return B.t("sites built")

static func story(id: String, author: int) -> String:
	match id:
		"robot2": return B.t("After mining %d units, Apprentice %d found a shorter swing for the pickaxe.") % [Ideas.GOALS[id], author]
		"sele": return B.t("After %d full deliveries, Apprentice %d suggested shifting the load from arms to shoulders.") % [Ideas.GOALS[id], author]
		_: return B.t("After building %d sites, Apprentice %d suggested stamping out the whole layout at once.") % [Ideas.GOALS[id], author]

static func counter(id: String, work: Vector2i) -> String:
	var progress := "%d/%d %s" % [work.y, Ideas.GOALS[id], task(id)]
	return B.t("Apprentice %d") % work.x + "  ·  " + progress if work.x > 0 else progress

static func lamp(hud, color: Color) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = hud.ui_icon("idea")
	icon.modulate = color
	icon.custom_minimum_size = Vector2(21, 21)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

static func shortcut(hud, id: String) -> Button:
	var title := B.t(B.research_def(id).name)
	var b: Button = hud._top(B.t("Idea · %s") % title, "idea", func(): hud._focus_research(id), story(id, hud.main.s.ideas[id].author))
	b.name = "Idea_" + id
	b.add_theme_color_override("icon_normal_color", GOLD)
	b.add_theme_color_override("font_color", GOLD)
	b.add_theme_stylebox_override("normal", hud._flat(Color("3a3024"), Color("926537"), 10, 5))
	return b

static func quantity(item: String, n: int) -> String:
	if n > 1:
		match item:
			"motor": return B.t("%d motors") % n
			"kretskort": return B.t("%d circuit boards") % n
			"lins": return B.t("%d lenses") % n
	return "%d %s" % [n, B.item_name(item).to_lower()]

static func saving_text(id: String) -> String:
	var parts := []
	var diff := Grid.cost_diff(B.research_def(id).cost, Ideas.price(id))
	for item in diff:
		parts.append(quantity(item, diff[item]))
	return B.t(" and ").join(parts)

## På forskningskortet. Innan en gren öppnas visas bara procenten.
static func detail(hud, parent: VBoxContainer, id: String, show_material: bool) -> Label:
	var s = hud.main.s
	var idea = s.ideas.get(id)
	if idea == null:
		if not Ideas.GOALS.has(id) or not s.has_unlock("robot") or s.research_is_done(id):
			return null
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(lamp(hud, BLUE))
		var progress: Label = hud._small("")
		progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		progress.size_flags_horizontal = SIZE_EXPAND_FILL
		progress.modulate = BLUE
		progress.mouse_filter = Control.MOUSE_FILTER_STOP
		progress.tooltip_text = B.t("One apprentice must do all the work for an idea. You can always research the project at full cost.")
		row.add_child(progress)
		parent.add_child(row)
		return progress
	if s.research_is_done(id) and not idea.used:
		return null
	var tint := GREEN if idea.used else GOLD
	var panel: PanelContainer = hud._surface(Color("1d342e") if idea.used else Color("332d26"), 9, 6)
	var col: VBoxContainer = hud._column(4)
	panel.add_child(col)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	line.add_child(lamp(hud, tint))
	var text: Label = hud._small(story(id, idea.author))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(text)
	col.add_child(line)
	var saving := B.t("%d%% on parts") % Ideas.DISCOUNT
	if show_material:
		saving = saving_text(id)
	if idea.used:
		var used: Label = hud._small(B.t("Idea applied · saving %s") % saving)
		used.modulate = GREEN
		used.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(used)
	else:
		var use: Button = hud._cta(B.t("Use idea · save %s") % saving, func(): hud.main.act("apply_idea", [id]),
			B.t("Keeps the discount if you switch projects. Excess parts stay at the workshop."), true)
		use.name = "ApplyIdea"
		col.add_child(use)
	parent.add_child(panel)
	return null

func setup(hud) -> void:
	add_theme_constant_override("separation", 9)
	for id in Ideas.GOALS:
		var project: String = id
		var b: Button = hud._button("", func(): hud._focus_research(project))
		b.name = "Project_" + id
		b.custom_minimum_size.y = 84
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("hover", hud._flat(Color("31475a"), GOLD))
		add_child(b)
		var col: VBoxContainer = hud._column(4)
		b.add_child(col)
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		col.add_child(row)
		var icon := lamp(hud, BLUE)
		row.add_child(icon)
		var title: Label = hud._small(B.t(B.research_def(id).name))
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		title.clip_text = true
		title.add_theme_font_size_override("font_size", 15)
		row.add_child(title)
		var state: Label = hud._small("")
		row.add_child(state)
		var progress: Label = hud._small("")
		progress.clip_text = true
		progress.modulate = BLUE
		col.add_child(progress)
		var bar := ProgressBar.new()
		bar.max_value = Ideas.GOALS[id]
		bar.show_percentage = false
		bar.custom_minimum_size.y = 5
		bar.add_theme_stylebox_override("background", hud._flat(Color("0c1b2b"), Color.TRANSPARENT, 0, 0))
		col.add_child(bar)
		for child in b.find_children("*", "Control", true, false):
			child.mouse_filter = MOUSE_FILTER_IGNORE
		cards[id] = {"button":b, "icon":icon, "state":state, "progress":progress, "bar":bar, "key":[]}

func refresh(hud) -> int:
	var s = hud.main.s
	var n := 0
	for id in cards:
		var card = cards[id]
		var work := Ideas.progress(s, id)
		var available := Ideas.available(s, id)
		var done: bool = s.research_is_done(id)
		var used: bool = s.ideas.has(id) and s.ideas[id].used
		if available:
			n += 1
		var key := [work, done, used, available]
		if card.key == key:
			continue
		card.key = key
		var tint := GOLD if available else (GREEN if done or used else BLUE)
		card.state.modulate = tint
		card.icon.modulate = tint
		card.state.text = B.t("Done") if done else (B.t("Applied") if used else ("−%d%%  →" % Ideas.DISCOUNT if available else "→"))
		card.progress.text = B.t("Researched at full cost") if done and not used else counter(id, work)
		card.button.tooltip_text = story(id, work.x) if s.ideas.has(id) else B.t("Each apprentice works towards an idea individually. Select the project to open Research (F).")
		card.bar.value = Ideas.GOALS[id] if done else work.y
		card.bar.add_theme_stylebox_override("fill", hud._flat(tint, Color.TRANSPARENT, 0, 0))
		card.button.add_theme_stylebox_override("normal", hud._flat(Color("332d26") if available else Color("182e42"), Color("926537") if available else hud.EDGE))
	return n
