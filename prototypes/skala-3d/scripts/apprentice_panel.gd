extends PanelContainer
## En lärling behåller sitt kort, sin plats och sin knapp. Mätvärdena
## uppdateras även när ett filter håller kvar ett tidigare urval.
const B = preload("res://scripts/sim/balance.gd")
const Models = preload("res://scripts/models.gd")

const IdeaPanel = preload("res://scripts/idea_panel.gd")
var idea_panel: IdeaPanel
var idea_toggle: Button

enum Filter { ALL, FREE, ASSIGNED, TROUBLE, LOADED }

var hud
var search: LineEdit
var filters := []
var refresh_btn: Button
var shown: Label
var scroll: ScrollContainer
var list: GridContainer
var empty: Label
var place: Button
var cards := {}
var mode := Filter.ALL
var _members := {}
var _world := 0
var _timer := 0.0
var _robot: Texture2D
var _styles := []

func setup(owner_hud) -> void:
	hud = owner_hud
	var box: VBoxContainer = hud._column(10)
	add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	search = LineEdit.new()
	search.placeholder_text = B.t("Find by number, chore, status or cargo  ·  Ctrl+F")
	search.clear_button_enabled = true
	search.size_flags_horizontal = SIZE_EXPAND_FILL
	search.custom_minimum_size.y = 38
	search.add_theme_font_size_override("font_size", 15)
	search.text_changed.connect(func(_value): apply(mode))
	search.text_submitted.connect(func(_value): search.release_focus())
	top.add_child(search)
	shown = hud._small("")
	top.add_child(shown)
	refresh_btn = hud._cta(B.t("Update results"), func(): apply(mode, false),
		B.t("Status updates live. Update the results when you want to change which apprentices are shown."))
	top.add_child(refresh_btn)
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 6)
	box.add_child(tabs)
	for caption in [B.t("All"), B.t("No chore"), B.t("Assigned"), B.t("In trouble"), B.t("Carrying cargo")]:
		var index := filters.size()
		var tab: Button = hud._button("", func(): apply(index))
		tab.set_meta("caption", caption)
		tab.toggle_mode = true
		tab.add_theme_font_size_override("font_size", 14)
		tabs.add_child(tab)
		filters.append(tab)
	idea_panel = IdeaPanel.new()
	idea_panel.setup(hud)
	box.add_child(idea_panel)
	idea_toggle = hud._top(B.t("Ideas"), "idea", func(): idea_panel.visible = idea_toggle.button_pressed,
		B.t("Show or hide apprentice ideas. Work is counted separately for each apprentice."))
	idea_toggle.toggle_mode = true
	idea_toggle.button_pressed = true
	tabs.add_child(idea_toggle)
	var none := hud._column(12) as VBoxContainer
	none.name = "Empty"
	empty = hud._small("")
	empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	none.add_child(empty)
	place = hud._cta(B.t("Place apprentice"), func():
		hud.close_window()
		hud.main.set_tool({"kind": "robot"}), "", true)
	place.size_flags_horizontal = SIZE_SHRINK_BEGIN
	none.add_child(place)
	box.add_child(none)
	scroll = hud._scroll(0, 120)
	list = GridContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("h_separation", 12)
	list.add_theme_constant_override("v_separation", 5)
	# Behåll korten och nummerordningen även när fönstret ändrar storlek.
	scroll.resized.connect(func(): list.columns = 2 if scroll.size.x >= 1440 else 1)
	scroll.add_child(list)
	box.add_child(scroll)
	var note: Label = hud._small(B.t("Numbers stay in order. Status updates live. Update results to include new matches."))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", Color("9bb9cd"))
	box.add_child(note)
	_styles = [hud._flat(Color("192e42"), Color("294056"), 12, 8),
		hud._flat(Color("322b28"), Color("795340"), 12, 8),
		hud._flat(Color("22394c"), hud.ACCENT, 12, 8)]

static func matches(row: Dictionary, filter: int, query: String) -> bool:
	match filter:
		Filter.FREE:
			if not row.free: return false
		Filter.ASSIGNED:
			if row.free: return false
		Filter.TROUBLE:
			if not row.bad: return false
		Filter.LOADED:
			if row.carry == "": return false
	var q := query.strip_edges().to_lower()
	if q == "":
		return true
	if q.is_valid_int():
		return int(q) == row.id
	return " ".join([row.name, row.chore, row.doing, row.carry]).to_lower().contains(q)

func apply(filter: int, reset_scroll := true) -> void:
	mode = filter
	if reset_scroll:
		scroll.scroll_vertical = 0
	refresh(0.0, true)

func _label(parent: Control, px: int, width := 0) -> Label:
	var l: Label = hud._small("")
	l.add_theme_font_size_override("font_size", px)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.x = width
	if width == 0:
		l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.mouse_filter = MOUSE_FILTER_PASS
	parent.add_child(l)
	return l

func _card(id: int) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	list.add_child(panel)
	var icon := TextureRect.new()
	if _robot == null:
		_robot = Models.icons.robot_icon()
	icon.texture = _robot
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var info: VBoxContainer = hud._column(3)
	row.add_child(info)
	var first := HBoxContainer.new()
	first.add_theme_constant_override("separation", 12)
	info.add_child(first)
	var who := _label(first, 16, 136)
	who.text = B.t("Apprentice %d") % id
	var chore := _label(first, 15)
	chore.add_theme_color_override("font_color", Color("b6d2e4"))
	var where := _label(first, 14, 196)
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	where.add_theme_color_override("font_color", Color("a6c4d6"))
	var status := _label(info, 14)
	var go: Button = hud._cta(B.t("Show"), func(): hud.main.watch(id),
		B.t("The camera goes to the apprentice and follows it. Walk or press Esc to come back."))
	go.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(go)
	return {"panel": panel, "who": who, "chore": chore, "where": where, "status": status, "go": go, "style": -1}

func refresh(dt: float, refilter := false) -> void:
	_timer -= dt
	if _timer > 0.0 and not refilter and dt > 0.0:
		return
	_timer = 0.4
	var s = hud.main.s
	if _world != s.get_instance_id():
		_world = s.get_instance_id()
		# Världsbyten kan återinföra tidigare skrotade nummer mitt i listan.
		for card in cards.values():
			card.panel.visible = false
			card.panel.queue_free()
		cards.clear()
		search.text = ""
		mode = Filter.ALL
		refilter = true
		scroll.scroll_vertical = 0
	idea_toggle.visible = s.has_unlock("robot")
	idea_panel.visible = idea_toggle.visible and idea_toggle.button_pressed
	var ready := idea_panel.refresh(hud) if idea_toggle.visible else 0
	idea_toggle.text = B.t("Ideas") + ("  %d" % ready if ready else "")
	idea_toggle.add_theme_color_override("icon_normal_color", IdeaPanel.GOLD if ready else IdeaPanel.BLUE)
	var rows: Array = hud.robot_rows(s, s.player, hud.main.ROBOT_STATE)
	var counts := [rows.size(), 0, 0, 0, 0]
	var alive := {}
	var matched := {}
	var frozen := mode != Filter.ALL or search.text.strip_edges() != ""
	for r in rows:
		alive[r.id] = true
		counts[Filter.FREE if r.free else Filter.ASSIGNED] += 1
		if r.bad: counts[Filter.TROUBLE] += 1
		if r.carry != "": counts[Filter.LOADED] += 1
		if matches(r, mode, search.text):
			matched[r.id] = true
	for id in cards.keys():
		if not alive.has(id):
			cards[id].panel.visible = false
			cards[id].panel.queue_free()
			cards.erase(id)
			_members.erase(id)
	if refilter or not frozen:
		_members = matched
	for i in filters.size():
		var tab: Button = filters[i]
		tab.text = "%s  %d" % [tab.get_meta("caption"), counts[i]]
		tab.set_pressed_no_signal(mode == i)
	refresh_btn.disabled = matched == _members
	refresh_btn.modulate = Color.WHITE if refresh_btn.disabled else hud.ACCENT
	shown.text = B.t("%d of %d shown") % [_members.size(), rows.size()] if frozen else B.t("%d / %d apprentices") % [rows.size(), B.ROBOT_MAX]
	for r in rows:
		if not cards.has(r.id):
			cards[r.id] = _card(r.id)
		var card: Dictionary = cards[r.id]
		card.panel.visible = _members.has(r.id)
		if not card.panel.visible:
			continue
		var style := 2 if r.id == hud.main.selected_robot else (1 if r.bad else 0)
		if card.style != style:
			card.style = style
			card.panel.add_theme_stylebox_override("panel", _styles[style])
		card.who.modulate = hud.ACCENT if style == 2 else Color.WHITE
		card.chore.text = r.chore
		card.where.text = r.where
		card.status.text = r.doing + (B.t("  ·  carrying %s") % r.carry if r.carry != "" else "")
		card.status.modulate = Color("ffac8c") if r.bad else Color("c3dfef")
		for l in [card.chore, card.where, card.status]:
			l.tooltip_text = l.text
	empty.get_parent().visible = _members.is_empty()
	place.visible = rows.is_empty() and hud.main.view == "floor" and s.has_unlock("robot")
	empty.text = B.t("An apprentice can build from nearby storage and repeat a chore you teach it.") if rows.is_empty() else B.t("No matches. Try another filter or clear the search.")
