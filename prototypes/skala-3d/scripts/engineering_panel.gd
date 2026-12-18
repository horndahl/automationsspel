extends RefCounted
## Genvägar, mätkort och valfria markeringar för motorprovet.
const B = preload("res://scripts/sim/balance.gd")
const Exam = preload("res://scripts/sim/engineering.gd")
const MotorPlan = preload("res://scripts/motor_plan.gd")
const Models = preload("res://scripts/models.gd")
const S = preload("res://scripts/shapes.gd")
const AMBER := Color("ffbc61")
const DRAWER := {"kind":"machine", "mtype":"dragverk"}
const ROUTE := [Vector2i(1,5), Vector2i(2,5), Vector2i(3,5), Vector2i(4,5), Vector2i(4,4), Vector2i(4,3)]

static func shortcut(ui) -> Button:
	var s = ui.main.s
	var caption := B.t("Engineering challenge · Motor pair")
	if Exam.active(s):
		caption = B.t("Back to the challenge")
	elif s.engineering.has("parked"):
		caption = B.t("Resume challenge · Motor pair")
	var button: Button = ui._cta(caption, func():
		if not Exam.active(s) and not ui.bench_free("engineering"):
			return
		var draft: String = ui.design_name() if ui.main.view == "bench" else ""
		ui.close_window()
		if Exam.active(s):
			ui.main._enter_bench(true)
		else:
			ui.main.act("engineering_board", [true, draft.left(40)]),
		B.t("Optional · Make 24 motors/min in 10×6. Your current drawing is set aside until you return."))
	button.name = "EngineeringChallenge"
	button.icon = Models.icons.item_icon("motor")
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 26)
	return button

static func build(ui) -> void:
	var main = ui.main
	var s = main.s
	var panel: PanelContainer = ui._panel(Color("172f40"))
	var box: VBoxContainer = ui._column(6)
	panel.add_child(box)
	ui.context_box.add_child(panel)
	var title := HBoxContainer.new()
	var name_label: Label = ui._h(B.t("Engineering challenge"))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(name_label)
	var frame: Label = ui._small("10 × 6  →  5 × 3")
	frame.modulate = AMBER
	title.add_child(frame)
	var reset: Button = ui._button(B.t("Reset"), func():
		var stamp: int = s.SealPlan.signature(s)
		ui.ask(B.t("Restore the starting layout? Only your changes in this challenge will be lost."), B.t("Reset"), func(): main.act("reset_engineering", [stamp])))
	reset.name = "ResetChallenge"
	title.add_child(reset)
	box.add_child(title)
	var score := HBoxContainer.new()
	score.add_child(Models.icons._icon_rect("motor", 32))
	var goal: Label = ui._h(B.t("Motor pair"))
	goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score.add_child(goal)
	var report: Dictionary = s.engineering.get("report", {})
	var result: Label = ui._h(B.t("Goal · %d motors/min") % Exam.GOAL if report.is_empty() else B.t("%s/%d motors/min") % [MotorPlan.pace(report.rate), Exam.GOAL])
	result.name = "MotorScore"
	result.modulate = Color("ffc479")
	score.add_child(result)
	box.add_child(score)
	if not report.is_empty():
		var bar := ProgressBar.new()
		bar.max_value = Exam.GOAL
		bar.step = 0.01
		bar.value = report.rate
		bar.show_percentage = false
		bar.custom_minimum_size.y = 7
		bar.add_theme_stylebox_override("fill", ui._flat(AMBER, Color.TRANSPARENT, 0, 0))
		bar.add_theme_stylebox_override("background", ui._flat(Color("0b192a"), Color.TRANSPARENT, 0, 0))
		box.add_child(bar)
	var changed: bool = not report.is_empty() and report.wiring != Exam.wiring(s)
	var advice: Label = ui._small(B.t("Layout changed. Test again to measure the new output.") if changed else Exam.advice(report.get("reason", "")))
	advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	advice.name = "MotorAdvice"
	box.add_child(advice)
	var actions := HBoxContainer.new()
	var run: Button = ui._cta(B.t("Test line") if report.is_empty() else B.t("Test again"), main.do_seal,
		B.t("Test 10 simulated minutes. After 2 minutes of warm-up, only motors reaching an output count."), true)
	run.name = "TestMotorLine"
	run.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(run)
	var hint: Button = ui._button(B.t("Hide hints") if main.motor_hints else B.t("Build hints"), func():
		main.motor_hints = not main.motor_hints
		ui.refresh_context(), B.t("Show one possible route on the original drawing. You can build your own."))
	hint.name = "BuildHints"
	actions.add_child(hint)
	var pause: Button = ui._button(B.t("Pause test"), func():
		if ui.bench_free("pause_exam"):
			main.act("engineering_board", [false, ""]), B.t("Return to your own drawing. Resume this test later."))
	pause.name = "PauseChallenge"
	actions.add_child(pause)
	box.add_child(actions)
	if main.motor_hints:
		var drawer = s.bench.grid.at(1, 5)
		var place: bool = drawer == null or drawer.get("mtype") != "dragverk" or drawer.rot != 1
		var ready: bool = not place and ROUTE.slice(1).all(func(cell):
			var part = s.bench.grid.at(cell.x, cell.y)
			return part != null and part.kind == "belt" and part.rot == (1 if cell.x < 4 else 0))
		var help := B.t("Fit a wire drawer on the orange square by the lower copper input. Point it right.") if place else B.t("Follow the arrows with belts. Feed the assembler from below, then test again.")
		var tip: Label = ui._small(B.t("The second belt is in place. Test the line again.") if ready else help)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.modulate = Color("c9e6ae")
		box.add_child(tip)
		var tool: Button = ui._button(B.t("Wire drawer") if place else B.t("Belt"), func():
			main.rot = 1
			main.set_tool(DRAWER.duplicate() if place else {"kind":"belt"}))
		tool.name = "HintTool"
		tool.icon = Models.icons.tool_icon(DRAWER if place else {"kind":"belt"})
		tool.expand_icon = true
		tool.add_theme_constant_override("icon_max_width", 26)
		tool.visible = not ready
		box.add_child(tool)
	else:
		var reward: Label = ui._small(B.t("Pass to save this container and unlock Motor pair for all assemblers. Your own draft will be restored."))
		reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reward.modulate = Color("bbd1e4")
		box.add_child(reward)
	ui.context_box.add_child(Models.icons.recipe_row(Exam.RECIPE, 28, 16))

## Bygg bara om markeringarna när ritningen eller tipset ändras.
static func draw_hints(root: Node3D, grid) -> void:
	var bright := S._mat(Color("a9ebac"), 0.8)
	var orange := S._mat(AMBER, 0.8)
	var ground := S._mat(Color("1d3448"))
	for i in ROUTE.size():
		var cell: Vector2i = ROUTE[i]
		var part = grid.at(cell.x, cell.y)
		var dir := 1 if i < 3 else 0
		if part != null and part.rot == dir and (part.get("mtype") == "dragverk" if i == 0 else part.kind == "belt"):
			continue
		var node := Node3D.new()
		root.add_child(node)
		node.position = Vector3(cell.x + 0.5, 0.025 if part == null else 0.65, cell.y + 0.5)
		var ink = bright if i > 0 else orange
		S._part(node, S._box(0.90, 0.016, 0.90), ink, Vector3.ZERO)
		S._part(node, S._box(0.83, 0.02, 0.83), ground, Vector3(0,0.012,0))
		if i == 0:
			var model := Sprite3D.new()
			model.texture = Models.icons.tool_icon(DRAWER)
			model.pixel_size = 0.82 / model.texture.get_width()
			model.position.y = 0.05
			model.rotation.x = -PI / 2
			node.add_child(model)
		else:
			if dir == 1:
				node.rotation.y = -PI / 2
			for side in [-1, 1]:
				S._part(node, S._box(0.36, 0.025, 0.10), ink, Vector3(0.11 * side, 0.04, 0), Vector3(0, -side * PI / 4, 0))
