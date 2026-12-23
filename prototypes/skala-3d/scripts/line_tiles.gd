extends RefCounted
## Likadana val av produktionslinje i receptbokens olika planer.
const B = preload("res://scripts/sim/balance.gd")
const Models = preload("res://scripts/models.gd")
const GOOD := Color("71e3bf")
const LOW := Color("ffc171")

static func build(hud, col: Control, items: Array, prefix: String, research := false, show_recipe := false) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	var cells := {}
	for it in items:
		var tile: Button = hud._button("", hud.production_panel.open_base.bind(it), B.t("Steady production") + " · " + B.item_name(it))
		tile.tooltip_text += "\n" + (B.t("Total in the factory, including the workshop. Open Research to see what still needs delivery.") if research else B.t("Backpack and storage above the protected minimum. Parts already fed to a line are excluded."))
		tile.name = prefix + it
		tile.custom_minimum_size.y = 96
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(tile)
		var stack: VBoxContainer = hud._column(2)
		tile.add_child(stack)
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		var title := HBoxContainer.new()
		title.alignment = BoxContainer.ALIGNMENT_CENTER
		title.add_child(Models.icons._icon_rect(it, 24))
		title.add_child(hud._small(B.item_name(it)))
		stack.add_child(title)
		if show_recipe:
			var recipe: HBoxContainer = Models.icons.recipe_row(it, 24)
			recipe.alignment = BoxContainer.ALIGNMENT_CENTER
			recipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for child in recipe.get_children():
				child.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stack.add_child(recipe)
			tile.custom_minimum_size.y += 30
		var amount: Label = hud._h("")
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(amount)
		var stock: Label = hud._grey("")
		stock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(stock)
		var meter := ProgressBar.new()
		meter.show_percentage = false
		meter.custom_minimum_size.y = 4
		meter.add_theme_stylebox_override("background", hud._flat(Color("101d2c"), Color.TRANSPARENT, 0, 0))
		var fill: StyleBoxFlat = hud._flat(GOOD, Color.TRANSPARENT, 0, 0)
		meter.add_theme_stylebox_override("fill", fill)
		stack.add_child(meter)
		for control in [stack, title, amount, stock, meter] + title.get_children():
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cells[it] = {"button":tile, "amount":amount, "stock":stock, "meter":meter, "fill":fill}
	return cells

static func update(cell: Dictionary, amount: String, stock: String, value: float, goal: int, measured := true) -> void:
	cell.amount.text = amount
	cell.stock.text = stock
	cell.amount.modulate = (GOOD if value >= goal else LOW) if measured else Color.WHITE
	cell.meter.max_value = goal
	cell.meter.value = value
	cell.fill.bg_color = cell.amount.modulate
