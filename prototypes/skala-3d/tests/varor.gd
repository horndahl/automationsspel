extends SceneTree
## Fristående jämförelse av fyndigheter och motsvarande varor med spelets ikonljus.
## godot --path . --resolution 1680x1050 -s res://tests/varor.gd -- --output=screenshots/varor.png
const Icons = preload("res://scripts/icons.gd")
const Models = preload("res://scripts/models.gd")
const B = preload("res://scripts/sim/balance.gd")
const ROWS := [
	["Fyndigheter", B.RAW],
	["Från gruvan", B.RAW],
	["Material", ["plat", "stal", "aluminium", "trad", "folie", "wafer", "grafit", "kolfiber", "lins"]],
	["Skog och el", ["ved", "savskott", "savbark", "harts", "drivcell", "batteri", "laddat", "kraftmodul"]],
	["Komponenter", ["motor", "ram", "kretskort", "tryckkarl", "sensor", "servo", "sondmodul", "laser", "navigator", "manlandare"]],
]

func _initialize() -> void:
	_show.call_deferred()

func _show() -> void:
	B.set_lang("sv")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1680, 1050)
	var icons := Icons.new()
	root.add_child(icons)
	_rect(0, 0, 1680, 1050, "0b1725")
	_text("SKALA 3D", 47, 28, 190, 31, "ffb447")
	_rect(222, 29, 2, 39, "384b5c")
	_text("Varor och fyndigheter", 254, 28, 760, 31, "eff7ff")
	_text("JORDENS SISTA ORDER", 1248, 35, 385, 19, "9ec7dd", HORIZONTAL_ALIGNMENT_RIGHT)
	var seen := {}
	for row in ROWS.size():
		var y := 94 + 151 * row
		_rect(32, y, 1616, 149, "172b3c" if row % 2 == 0 else "122434")
		_text("0%d" % (row + 1), 56, y + 40, 180, 17, "8bb7cf")
		_text(ROWS[row][0], 55, y + 67, 196, 22, "edf7ff")
		var items: Array = ROWS[row][1]
		var step := 1400.0 / items.size()
		for i in items.size():
			var it: String = items[i]
			var x := roundi(237 + (i + 0.5) * step)
			var model := "malm_" + it + "_a" if row == 0 else "item_" + it
			assert(Models.has(model))
			if row > 0:
				assert(not seen.has(it))
				seen[it] = true
			_show_icon(icons.model_icon(model, model, 35.0, 128), x - 55, y + 2, 110)
			_text(B.item_name(it), x - 70, y + 113, 140, 16, "e3eef7", HORIZONTAL_ALIGNMENT_CENTER)
	assert(B.ITEMS.size() == seen.size() and B.ITEMS.all(func(it): return seen.has(it)))
	var machines := [
		["raffinaderi", "Raffinaderi", "4 bauxit och 2 liter vatten", "1 aluminium på 4 sekunder"],
		["laddare", "Laddare", "1 tomt batteri och 100 kW", "Fulladdat på 20 sekunder"],
		["power_batteribank", "Batteribank", "Driver utposten med 60 kW i 30 s", "Lämnar tillbaka ett tomt batteri"],
	]
	for i in machines.size():
		var info: Array = machines[i]
		var x := 36 + i * 539
		_show_icon(icons.model_icon(info[0], info[0], 35.0, 192), x, 867, 156)
		_text(info[1], x + 172, 890, 360, 24, "ffb447")
		_text(info[2], x + 172, 932, 360, 18, "ecf5ff")
		_text(info[3], x + 172, 963, 360, 18, "aecddf")
	for i in 12:
		await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output=") and arg.ends_with(".png"):
			var err := root.get_texture().get_image().save_png(arg.trim_prefix("--output="))
			Models.Shapes.free_templates()
			quit(err)
			return

func _rect(x: int, y: int, w: int, h: int, color: String) -> void:
	var r := ColorRect.new()
	r.color = Color(color)
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	root.add_child(r)

func _text(value: String, x: int, y: int, w: int, px: int, color: String, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var label := Label.new()
	label.position = Vector2(x, y)
	label.size = Vector2(w, px + 6)
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", Color(color))
	label.text = value
	root.add_child(label)

func _show_icon(icon: Texture2D, x: int, y: int, px: int) -> void:
	var view := TextureRect.new()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.position = Vector2(x, y)
	view.size = Vector2(px, px)
	view.texture = icon
	root.add_child(view)
