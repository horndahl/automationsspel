extends SceneTree
## Kör: godot --headless --path . -s res://tests/run_tests.gd   (eller testa.cmd)
## Samma fall som webbversionens tester (test/*.test.ts), plus 3D-specifika (bandböjar).

const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Game = preload("res://scripts/sim/game.gd")
const Demo = preload("res://scripts/demo.gd")
const Production = preload("res://scripts/sim/production.gd")
const Report = preload("res://scripts/production_report.gd")
const Advisor = preload("res://scripts/advisor.gd")
const GridView = preload("res://scripts/grid_view.gd")
const Robot = preload("res://scripts/robot.gd")
const Workshop = preload("res://scripts/workshop.gd")
const RobotPath = preload("res://scripts/sim/robot_path.gd")
const InstanceView = preload("res://scripts/instance_view.gd")
const Bridge = preload("res://scripts/belt_bridge.gd")
const Planner = preload("res://scripts/path_planner.gd")
const Graph = preload("res://scripts/supply_graph.gd")
const Scenery = preload("res://scripts/scenery.gd")
const Tracks = preload("res://scripts/ground_tracks.gd")
const Daylight = preload("res://scripts/daylight.gd")
const Shapes = preload("res://scripts/shapes.gd")
const Models = preload("res://scripts/models.gd")
const Audio = preload("res://scripts/audio.gd")

var failed := 0
var passed := 0

func check(name: String, ok: bool, info = "") -> void:
	if ok:
		passed += 1
		print("  ok   ", name)
	else:
		failed += 1
		print("  FEL  ", name, "  ", str(info))

func ticks(s, n: int) -> void:
	for i in n:
		s.tick()

## En liten fabrik med köer: en delare med ett stängt håll, en bandbro, en sorterare och två band som går ihop.
func queue_grid() -> Grid:
	var g := Grid.new()
	g.add(Grid.make_source(0, 0, 1, "metall", "test", 0, 0, 0))
	for x in range(1, 5):
		g.add(Grid.make_belt(x, 0, 1))
	g.add(Grid.make_splitter(5, 0, 1))
	g.add(Grid.make_belt(6, 0, 1))
	g.add(Grid.make_belt(7, 0, 1))
	g.add(Grid.make_sink(8, 0, 1, "test"))
	g.add(Grid.make_belt(5, -1, 0))
	g.add(Grid.make_belt(5, -2, 0)) # slutar i tomma luften: här blir det kö
	g.add(Grid.make_belt(5, 1, 2))
	g.add(Grid.make_bridge(5, 2))
	g.add(Grid.make_belt(5, 3, 2))
	g.add(Grid.make_sorter(5, 4, 2, "koppar"))
	g.add(Grid.make_belt(5, 5, 2)) # kö här också
	g.add(Grid.make_source(2, 2, 1, "koppar", "hatch", 40, 5, 0))
	g.add(Grid.make_belt(3, 2, 1))
	g.add(Grid.make_belt(4, 2, 1))
	g.add(Grid.make_belt(6, 2, 1))
	g.add(Grid.make_belt(7, 2, 0))
	g.add(Grid.make_belt(7, 1, 0))
	return g

func gticks(g, n: int) -> void:
	for i in n:
		g.tick(null)

func _init() -> void:
	B.set_lang("sv") # testerna jämför med svensk text: så prövas hela översättningen
	print("Skala 3D – tester")
	_sim_tests()
	_process_tests()
	_large_factory_tests()
	_port_lookup_tests()
	_queue_tests()
	_line_chain_tests()
	_depot_sign_tests()
	_prepared_save_tests()
	_autosave_tests()
	_game_tests()
	_discovery_tests()
	_kol_tests()
	_map_tests()
	_exploration_tests()
	_car_tests()
	_drive_tree_tests()
	_delivery_tests()
	_free_play_tests()
	_fleet_tests()
	_box_truck_tests()
	_warehouse_tests()
	_storage_gate_tests()
	_power_tests()
	_meter_tests()
	_energy_tests()
	_garage_power_tests()
	_dock_filter_tests()
	_factory_start_tests()
	_net_tests()
	_shape_tests()
	_bridge_tests()
	_belt_pickup_tests()
	_junction_tests()
	_inside_tests()
	_hall_tests()
	_mall_tests()
	_truck_tests()
	_carrier_tests()
	_freight_tests()
	_speed_tests()
	_movement_tests()
	_model_tests()
	_workshop_detail_tests()
	_look_tests()
	_shore_tests()
	_tree_tests()
	_landscape_tests()
	_bag_tests()
	_lander_tests()
	_advisor_tests()
	_recovery_tests()
	_expedition_tests()
	_preflight_tests()
	_finale_tests()
	_industry_tests()
	_ice_tests()
	_trouble_tests()
	_site_copy_tests()
	_rela_tests()
	_relay_catalog_tests()
	_music_tests()
	_haul_tests()
	_odling_tests()
	_robot_chop_tests()
	_garage_path_tests()
	_smart_robot_tests()
	_production_tests()
	_steady_production_tests()
	_vatska_tests()
	_port_tests()
	_fraktion_tests()
	_drivcell_tests()
	_outpost_tests()
	_tend_full_tests()
	_haul_status_tests()
	_haul_range_tests()
	_distribution_tests()
	_fleet_limit_tests()
	_buffer_tests()
	_probe_tests()
	_optics_tests()
	_truck_route_tests()
	_buy_line_truck_tests()
	_save_line_tests()
	_skordare_tests()
	_overflow_tests()
	_lager_filter_tests()
	_workshop_tests()
	_prototype_tests()
	_idea_tests()
	_order_pace_tests()
	_engineering_tests()
	_field_tests()
	_material_tests()
	_recipe_board_tests()
	_pack_van_tests()
	_toolbar_tests()
	_road_tests()
	_lang_tests()
	Shapes.free_templates()
	print("%d ok, %d fel" % [passed, failed])
	quit(1 if failed > 0 else 0)

## Samma beräkningar efter att kameran, elen eller ritningen har ändrats.
func _large_factory_tests() -> void:
	var view := GridView.new()
	var clipped := false
	var kept := true
	# Ytterhörnen snurrar med kameran, också i negativa världskoordinater.
	for i in 16:
		var corners := PackedVector2Array()
		for p in [Vector2(-30, -15), Vector2(30, -15), Vector2(19, 14), Vector2(-19, 14)]:
			corners.append(p.rotated(i * PI / 8.0) + Vector2(-193, 72))
		view.ground_corners = corners
		view._clip_rows(-235, -150, 30, 115, 3.0)
		for y in range(30, 116):
			var lo: int = view._row_left[y - 30]
			var hi: int = view._row_right[y - 30]
			for x in range(-235, -149):
				var center := Vector2(x + 0.5, y + 0.5)
				if x < lo or x > hi:
					clipped = true
					if Geometry2D.is_point_in_polygon(center, corners):
						kept = false
	check("kameran sorterar bort dolda varor och behåller alla synliga i sexton riktningar", clipped and kept)
	view.free()

	var overlay := preload("res://scripts/flow_overlay.gd").new()
	for x in range(-80, 81):
		overlay._issues.append({"id":x, "x":float(x), "y":1.0})
	var rect := Rect2(-72, -10, 30, 20)
	var first: Array = overlay._local_issues(rect)
	var front: int = first[0].id
	var same: bool = first.size() < 60 and is_same(first, overlay._local_issues(rect.grow(1.0)))
	rect.position.x = 40
	var moved: Array = overlay._local_issues(rect)
	check("stoppskyltar följer spelaren och behåller sin inbördes ordning", same and front == -80 and moved[0].id == 30 and moved[-1].id == 79)
	overlay._issues = overlay._issues.slice(0, 40)
	check("ändrat driftläge slår igenom med stillastående kamera", overlay._local_issues(rect).is_empty())
	overlay.free()

	var s = Game.new()
	var g := Grid.new()
	var size := Vector2i(10, 8)
	var card := {"inputs":[{"port":"3:1", "item":"metall", "rate":120.0}], "outputs":[{"port":"1:3", "item":"plat", "rate":120.0}]}
	var v := {"frame":size, "ports":[{"edge":3, "offset":1, "dir":"in", "item":"metall"},
		{"edge":1, "offset":3, "dir":"out", "item":null}], "card":card}
	var newer := v.duplicate(true)
	newer.card.outputs[0].rate = 60.0
	s.library = [{"id":"line", "versions":[v, newer]}]
	var unit := g.add(Grid.make_instance("line", 1, 0, 0, 0, size))
	var belt := g.add(Grid.make_belt(5, 1, 1))
	unit.pw = 0.0
	unit.flash = 2
	g.tick(s)
	g.tick(s)
	check("strömavbrott syns även när helt tomma kopior vilar", unit.flow.status == "noel" and unit.flow.why == ["noel", ""] and unit.flash == 0)
	unit.flow.inbuf["3:1"] = 4.0
	unit.pw = 1.0
	g.tick(s)
	var old_rate: float = unit.flow.outacc["1:3|plat"]
	unit.version = 2
	g.tick(s)
	check("strömmen återkommer och samma kopia följer genast den nya takten", is_equal_approx(old_rate, 0.1) and is_equal_approx(unit.flow.outacc["1:3|plat"], 0.15))
	unit.pw = 0.0
	unit.flow.outacc["1:3|plat"] = 1.0
	g.tick(s)
	check("ett elavbrott hindrar inte redan färdigt gods från att gå ut", belt.item == "plat" and unit.flow.outacc["1:3|plat"] == 0.0)

	# Jämför varje steg med en fabrik där alla köer väcks inför varje tick.
	var line := Grid.new()
	var control := Grid.new()
	for world in [line, control]:
		var copy: Dictionary = world.add(Grid.make_instance("line", 1, 0, 0, 0, size))
		copy.flow.inbuf["3:1"] = Grid.in_cap(120.0)
		var entry: Dictionary = world.add(Grid.make_belt(-1, 0, 1))
		entry.item = "metall"
		entry.prog = Grid.belt_step
		var stock: Dictionary = world.add(Grid.make_sink(-2, 0, 1, "depot"))
		stock.inv = {"metall":30}
		world.add(Grid.make_sink(5, 1, 1, "test"))
	var diff := -1
	var queued := false
	var picked := true
	for t in 150:
		for world in [line, control]:
			var copy: Dictionary = world.at(0, 0)
			copy.pw = 0.0 if t < 5 else 0.5
			if t == 45:
				picked = world.take_belt_item(world.at(-1, 0), -1, "metall") and picked
		control.rev += 1
		line.tick(s)
		control.tick(s)
		if t == 12:
			queued = line._t_sleep[1] == 3 and line._t_sleep[2] == 3
		if diff < 0 and var_to_bytes(line.to_data()) != var_to_bytes(control.to_data()):
			diff = t
	check("lager och band vilar tills en hel vara ryms även vid halv effekt", queued and diff < 0, diff)
	check("plock väcker lagret och rätt antal varor kommer ut i rätt steg", picked and diff < 0 and line.at(5, 1).counts.get("plat", 0) == 7, diff)

func _port_lookup_tests() -> void:
	var s = Game.new()
	var g := Grid.new()
	var frame := Vector2i(8, 8)
	var v := {"frame":frame, "ports":[{"edge":3,"offset":0,"dir":"in","item":"plat"},
		{"edge":0,"offset":0,"dir":"in","item":"trad"}], "card":{"inputs":[
		{"port":"3:0","item":"plat","rate":60.0}, {"port":"0:0","item":"trad","rate":120.0}], "outputs":[]}}
	var next := v.duplicate(true)
	next.ports[0].item = "stal"
	next.card.inputs[0].item = "stal"
	s.library = [{"id":"corner", "versions":[v, next]}]
	var unit := g.add(Grid.make_instance("corner", 1, 0, 0, 0, frame))
	check("två inportar på samma hörnruta skiljer på bandens riktningar",
		not g.offer(s, 0, 0, "trad", 1) and not g.offer(s, 0, 0, "plat", 2)
		and g.offer(s, 0, 0, "plat", 1) and g.offer(s, 0, 0, "trad", 2)
		and unit.flow.inbuf == {"3:0":1.0, "0:0":1.0})
	unit.flow.inbuf["3:0"] = Grid.in_cap(60.0) - 0.5
	check("en halv plats räcker inte för bandets nästa plåt", not g.offer(s, 0, 0, "plat", 1))
	unit.version = 2
	unit.flow = Grid.empty_flow()
	g.instance_changed(unit, frame / 2)
	check("uppdaterad container tar emot den nya varan på samma plats",
		not g.offer(s, 0, 0, "plat", 1) and g.offer(s, 0, 0, "stal", 1))
	unit.rot = 1
	g.touch()
	check("en vriden inport tappar sin gamla anslutning",
		not g.offer(s, 0, 0, "stal", 1) and g.offer(s, 3, 0, "stal", 2))

func _line_chain_tests() -> void:
	var s = Demo.floor_phase()
	var bin := Grid.make_sink(0, 0, 1, "depot")
	bin.inv = {}
	s.world.add(bin)
	var belt: Dictionary = s.world.add(Grid.make_belt(1, 0, 1))
	var cell := Vector2i(1, 0)
	check("ett tomt lager är anslutet till bandet framför", Graph._send(s.world, bin, cell, 1, "wafer", s))
	belt.rot = 2
	check("ett tvärgående band kan inte hämta ur lagret", not Graph._send(s.world, bin, cell, 1, "wafer", s))
	var hub := Grid.make_sink(5, 0, 1, "depot")
	hub.merge({"inv":{"trad":5}, "hub":1, "lanes":[{"item":"", "per_min":0, "cooldown":0},{"item":"trad", "per_min":0, "cooldown":0}]})
	hub.w = 2
	hub.h = 2
	s.world.add(hub)
	for lane in 2:
		var dst := Grid.hub_exit(hub, lane)
		s.world.add(Grid.make_belt(dst.x, dst.y, 1))
		check("spårning följer rätt utgång på centrallagret", Graph._send(s.world, hub, dst, 1, "wafer", s) == (lane == 0))
	var rev: int = s.world.output_rev
	check("ändrat filter uppdaterar kartan även i paus", s.hub_output(5, 0, 1, "wafer", 0) == null and s.world.output_rev != rev and Graph._send(s.world, hub, Vector2i(7, 1), 1, "wafer", s))
	check("stängd lagerutgång räknas inte", s.hub_output(5, 0, 1, "off", 0) == null and not Graph._send(s.world, hub, Vector2i(7, 1), 1, "wafer", s))
	var Chain = preload("res://scripts/line_chain.gd")
	check("inget planeringskort för dolt recept", Chain.plan(s, "kretskort").is_empty())
	s.unlocks.append_array(["ugn", "recipe:kretskort"])
	var goal: Dictionary = Chain.plan(s, "kretskort")
	check("en montering behöver 15 wafer och 30 tråd per minut", goal.card.inputs == [{"item":"wafer", "rate":15.0}, {"item":"trad", "rate":30.0}])
	var a: Dictionary = s.containers()[0]
	var b: Dictionary = s.containers()[1]
	s.get_version(a.module_id, a.version).card.outputs = [{"item":"wafer", "rate":15.0}]
	a.flow.status = "work"
	var advice := Advisor._prepare_boards(s, 42)
	check("rådet bygger vidare på ugnen under motorordern", advice.action == "Steady production" and advice.target == "kretskort" and advice.text.contains("42/138") and advice.text.contains("Behåll"))
	s.get_version(b.module_id, b.version).card.outputs = [{"item":"kretskort", "rate":15.0}]
	for e in [a, b]:
		e.flow.status = "starve"
		e.flow.reason = "harts"
	advice = Advisor._board_step(s)
	check("stannad montering visar rätt kopia och rätt råvara", advice.line_id in [a.id,b.id] and advice.text.contains("harts") and not advice.text.contains("tråd"))
	b.flow.status = "work"
	check("en fungerande linje går före en ny ritning", Advisor._prepare_boards(s, 42).is_empty() and Advisor._board_step(s).line_id == b.id)
	s.record_first_output(s.bench.grid, {}, {"inputs":[]}, "kretskort")
	s.record_first_output(s.world, {}, {"inputs":[{"item":"kretskort"}]}, "kretskort")
	check("prov och vidarebefordran ger inte första kretskortet", not s.first_steps.kretskort)
	s.record_first_output(s.world, b, {"inputs":[{"item":"harts"}]}, "kretskort")
	check("riktig leverans ger första kretskortet", s.first_steps.kretskort and s.events.back().kind == "first_board")

func _queue_tests() -> void:
	print("väntande band och lager")
	var g := Grid.new()
	var depot := g.add(Grid.make_sink(0, 0, 1, "depot"))
	depot.inv = {"plat": 3}
	gticks(g, 2)
	var first := g.add(Grid.make_belt(1, 0, 1))
	gticks(g, Grid.belt_step + 2)
	var tail := g.add(Grid.make_belt(2, 0, 1))
	gticks(g, 2)
	check("ett nytt band väcker både ändband och lager", tail.item == "plat" and first.item == "plat" and depot.inv.plat == 1)
	g.remove(first.id)
	gticks(g, 1)
	var replacement := g.add(Grid.make_belt(1, 0, 3))
	gticks(g, 1)
	check("ett ersättningsband vänt mot lagret hämtar ingenting", replacement.item == null and depot.inv.plat == 1)
	replacement.rot = 1
	g.touch()
	gticks(g, 1)
	check("det vända bandet hämtar sista plåten från lagret", replacement.item == "plat" and depot.inv.is_empty())

	var hub := Grid.make_sink(5, 0, 1, "depot")
	hub.merge({"inv":{"motor":6}, "hub":1, "lanes":[{"item":"", "per_min":0, "cooldown":0},{"item":"", "per_min":0, "cooldown":0}]})
	hub.w = 2
	hub.h = 2
	g.add(hub)
	gticks(g, 2)
	var pos := Grid.hub_exit(hub, 1)
	var second := g.add(Grid.make_belt(pos.x, pos.y, 1))
	gticks(g, Grid.belt_step + 2)
	check("utgång B kan öppnas först", second.item == "motor" and hub.inv.motor == 5)
	pos = Grid.hub_exit(hub, 0)
	var main := g.add(Grid.make_belt(pos.x, pos.y, 1))
	gticks(g, Grid.belt_step + 2)
	check("utgång A vaknar medan B är full", main.item == "motor" and hub.inv.motor == 4)
	for belt in [second, main, second]:
		var took := g.take_belt_item(belt, -1, "motor")
		gticks(g, Grid.belt_step + 2)
		check("utgången fylls på vid plock från band %d" % belt.id, took and belt.item == "motor")
	check("båda utgångarna drar exakt en vara per plock", hub.inv.motor == 1)

	var view := GridView.new()
	view._ready()
	view.setup(g, null)
	view.sync()
	depot.terminal = {"item":"tryckkarl", "goal":0, "reserve":0}
	view.animate(0.0, 0.0)
	var roof: MeshInstance3D = view.nodes[depot.id].get_node("Terminal")
	var label: Label3D = view.nodes[depot.id].get_node("Count")
	var mesh := GridView.terminal_mesh("tryckkarl")
	check("terminalens mått, takhöjd och gemensamma yta", is_same(roof.mesh, mesh) and mesh.get_surface_count() == 1
		and mesh.get_aabb().size.is_equal_approx(Vector3(0.9, 0.222, 0.913)) and is_equal_approx(label.position.y, 1.38))
	depot.terminal.item = "savbark"
	view.animate(0.0, 0.0)
	check("byte av terminalvara byter skylt", not is_same(roof.mesh, mesh) and is_same(roof.mesh, GridView.terminal_mesh("savbark")))
	depot.erase("terminal")
	view.animate(0.0, 0.0)
	check("lagrets etikett sänks när terminalen tas bort", not roof.visible and is_equal_approx(label.position.y, 1.0))
	view.free()

func _depot_sign_tests() -> void:
	var g := Grid.new()
	for i in 100:
		var depot := g.add(Grid.make_sink(i % 10, i / 10, 1, "depot"))
		depot.inv = {"plat": 10}
	var view := GridView.new()
	view._ready()
	view.setup(g, null, true)
	view.view_rect = Rect2(0, 0, 10, 10)
	view.sync()
	view.animate(0.016, 0.0)
	var labels := g.entities.map(func(e): return view.nodes[e.id].get_node("Count"))
	check("alla lagerskyltar har rätt saldo redan vid infart", labels.all(func(l): return l.visible and l.text == "10"))
	for e in g.entities:
		e.inv.plat = 9
	view.animate(0.016, 0.0)
	var changed := labels.filter(func(l): return l.text == "9").size()
	check("samtidiga leveranser fördelas över flera bilder", changed > 0 and changed < labels.size())
	for i in GridView.COUNT_FRAMES - 1:
		view.animate(0.016, 0.0)
	check("alla skyltar hinner ikapp inom en omgång", labels.all(func(l): return l.text == "9"))
	view.view_rect = Rect2(40, 40, 10, 10)
	view.animate(0.016, 0.0)
	for e in g.entities:
		e.inv.plat = 8
	view.view_rect = Rect2(0, 0, 10, 10)
	view.animate(0.016, 0.0)
	check("återbesök visar omedelbart rätt saldo för samtliga lager", labels.all(func(l): return l.text == "8"))
	view.free()

func _prepared_save_tests() -> void:
	var s = Game.new_game()
	var g := queue_grid()
	s.world = g
	gticks(g, 150)
	var ok := true
	var prepared := false
	var previous := {}
	var text := ""
	for i in 100:
		g.prepare_save(5)
		gticks(g, 1)
		if i % 7 == 4:
			prepared = prepared or g._prepared.any(func(row): return row != null)
			var snap: Dictionary = s.snapshot(true)
			ok = ok and var_to_str(snap) == s.to_text()
			if previous.is_empty():
				previous = snap
				text = var_to_str(snap)
	check("förberedda band, köer och överlämningar ger samma spartext", ok and prepared)
	check("en färdig autosparning är orörd när nästa förbereds", var_to_str(previous) == text)

	var pair := Grid.new()
	s.world = pair
	var a := pair.add(Grid.make_belt(0, 0, 1))
	var b := pair.add(Grid.make_belt(1, 0, 1))
	a.item = "plat"
	b.item = "kol"
	gticks(pair, 20)
	pair.prepare_save()
	var picked := pair.take_belt_item(a, -1, "plat")
	check("plock från ett förberett köband syns direkt", picked and s.snapshot(true).world.entities[0].item == null)
	pair.prepare_save()
	var offered := pair.offer(s, 0, 0, "trad", 1)
	check("ny last följer med även mellan steg", offered and s.snapshot(true).world.entities[0].item == "trad")
	gticks(pair, 20)
	pair.prepare_save()
	pair.remove(b.id)
	pair.add(Grid.make_belt(2, 0, 3))
	check("rivning och bygge precis före sparning ger rätt delar", var_to_str(s.snapshot(true)) == s.to_text())
	gticks(pair, 1)
	pair.prepare_save(1)
	pair.add(Grid.make_belt(3, 0, 3))
	check("en påbörjad kopia tar med nytillkomna band", var_to_str(s.snapshot(true)) == s.to_text())

	var merge := Grid.new()
	s.world = merge
	var left := merge.add(Grid.make_belt(-1, 0, 1))
	var top := merge.add(Grid.make_belt(0, -1, 2))
	var exit_belt := merge.add(Grid.make_belt(0, 0, 1))
	left.item = "trad"
	top.item = "plat"
	merge.tick(null)
	merge.prepare_save()
	check("även band i rörelse förbereds", merge._prepared[0] != null and merge._prepared[1] != null)
	gticks(merge, Grid.belt_step - 1)
	var saved: Dictionary = s.snapshot(true)
	check("ny last, läge och turordning följer med vid en sammanfogning",
		exit_belt.has("merge_from") and exit_belt.item != null and var_to_str(saved) == s.to_text())
	var restored := Grid.from_data(saved.world)
	merge.take_belt_item(exit_belt, -1, exit_belt.item)
	restored.take_belt_item(restored.at(0, 0), -1, restored.at(0, 0).item)
	gticks(merge, 2)
	gticks(restored, 2)
	check("samma band får lämna nästa vara efter återläsning",
		exit_belt.item != null and merge.to_data() == restored.to_data())

func _autosave_tests() -> void:
	# Kör riktiga skrivartråden två gånger mot en egen tillfällig fil.
	var scratch := FileAccess.create_temp(FileAccess.WRITE, "skala-test", "sav", true)
	if scratch == null:
		check("kunde skapa tillfällig sparfil", false)
		return
	var path := scratch.get_path_absolute()
	scratch.close()
	var main = load("res://scripts/main.gd").new()
	main.save_path = path
	main.s = Game.new_game()
	var g: Grid = main.s.world
	for y in 8:
		for x in 100:
			g.add(Grid.make_belt(x, y, 1))
	g.tick(main.s)
	var heavy := Time.get_ticks_usec() - 20000
	main.save_timer = 9.99
	main._autosave(0.02, heavy)
	check("autosparningen väntar om bilden redan är tung", main.save_thread == null and not g._prepared.is_empty())
	var expected: String = main.s.to_text()
	main._autosave(0.1, heavy)
	check("även tunga bilder får en sparning efter högst 100 ms", main.save_thread != null and is_equal_approx(main.save_timer, 0.11))
	main.s.tick()
	main._save_join()
	check("sparfilen innehåller hela fabriken från ett och samma steg", FileAccess.get_file_as_string(path) == expected)
	main._autosave(10.0, heavy)
	main._save_join()
	check("nästa sparning följer den nya spelvärlden", FileAccess.get_file_as_string(path) == main.s.to_text())
	main.saving = false
	main.free()
	DirAccess.remove_absolute(path)

func _sim_tests() -> void:
	print("simulering")
	var g := Grid.new()
	g.add(Grid.make_source(0, 0, 1, "metall", "test", 0, 0, 0))
	for x in range(1, 6):
		g.add(Grid.make_belt(x, 0, 1))
	var sink := g.add(Grid.make_sink(6, 0, 1, "test"))
	gticks(g, B.TICKS_PER_MIN)
	var before: int = sink.counts.get("metall", 0)
	gticks(g, B.TICKS_PER_MIN)
	check("ett band flyttar 120 varor per minut", sink.counts.metall - before == 120, sink.counts.metall - before)

	g = Grid.new()
	g.add(Grid.make_source(0, 0, 1, "metall", "test", 0, 0, 0))
	g.add(Grid.make_belt(1, 0, 1))
	g.add(Grid.make_machine("press", 2, 0, 1))
	g.add(Grid.make_belt(3, 0, 1))
	sink = g.add(Grid.make_sink(4, 0, 1, "test"))
	gticks(g, B.TICKS_PER_MIN)
	before = sink.counts.get("plat", 0)
	gticks(g, B.TICKS_PER_MIN)
	check("en press gör 30 plåt per minut", sink.counts.plat - before == 30, sink.counts.plat - before)

	var l := Demo.motor_line()
	var m := Grid.measure(l.frame, l.entities, l.ports)
	var motor = m.card.outputs.filter(func(o): return o.item == "motor")
	check("motorlinjen mäts till 12 motorer per minut", motor.size() == 1 and abs(motor[0].rate - 12.0) < 0.2, m.card.outputs)
	var m2 := Grid.measure(l.frame, l.entities, l.ports)
	check("samma layout ger alltid samma kort", str(m.card) == str(m2.card))
	check("kostnaden är summan av maskiner och band", m.card.cost.get("plat", 0) == 5 + 4 + 6 + 13 and m.card.cost.get("trad", 0) == 2 + 6, m.card.cost)
	var lx := Demo.motor_line()
	lx.ports.append({"edge": 0, "offset": 8, "dir": "in", "item": "kisel"})
	check("oanvända portar rapporteras", "0:8" in Grid.measure(lx.frame, lx.entities, lx.ports).unused)
	check("lådan är halva ramen, avrundat uppåt", Grid.box_size(Vector2i(10, 8)) == Vector2i(5, 4) and Grid.box_size(Vector2i(7, 3)) == Vector2i(4, 2))
	var bp := Grid.box_ports(Vector2i(10, 8), [{"edge": 3, "offset": 1, "dir": "in", "item": "metall"}], 1)
	check("portarna följer med när lådan roteras", bp[0].cx == 3 and bp[0].cy == 0 and bp[0].outward == 0, bp)
	check("två portar på samma lådruta ger krock", Grid.port_collisions([{"edge": 3, "offset": 2, "dir": "in", "item": "metall"}, {"edge": 3, "offset": 3, "dir": "in", "item": "koppar"}]).size() == 2)

	var lk := Demo.motor_line(true)
	var mk := Grid.measure(lk.frame, lk.entities, lk.ports)
	check("ett extra dragverk ger fortfarande 12/min (monteringen begränsar)", abs(mk.card.outputs[0].rate - 12.0) < 0.2, mk.card.outputs)

	# bandbro
	g = Grid.new()
	g.add(Grid.make_source(0, 2, 1, "metall", "test", 0, 0, 0))
	g.add(Grid.make_belt(1, 2, 1))
	g.add(Grid.make_belt(3, 2, 1))
	var east := g.add(Grid.make_sink(4, 2, 1, "test"))
	g.add(Grid.make_source(2, 0, 2, "koppar", "test", 0, 0, 0))
	g.add(Grid.make_belt(2, 1, 2))
	g.add(Grid.make_belt(2, 3, 2))
	var south := g.add(Grid.make_sink(2, 4, 2, "test"))
	g.add(Grid.make_bridge(2, 2))
	gticks(g, B.TICKS_PER_MIN)
	var m0: int = east.counts.get("metall", 0)
	var k0: int = south.counts.get("koppar", 0)
	gticks(g, B.TICKS_PER_MIN)
	check("bandbro: två band korsar i full fart", east.counts.metall - m0 == 120 and south.counts.koppar - k0 == 120)
	check("bandbro: varorna blandas inte", not east.counts.has("koppar") and not south.counts.has("metall"))

	# delare och sorterare
	g = Grid.new()
	g.add(Grid.make_source(0, 1, 1, "metall", "test", 0, 0, 0))
	g.add(Grid.make_splitter(1, 1, 1))
	var a := g.add(Grid.make_sink(2, 1, 1, "test"))
	var up := g.add(Grid.make_sink(1, 0, 0, "test"))
	var dn := g.add(Grid.make_sink(1, 2, 2, "test"))
	gticks(g, 600)
	check("delaren fördelar på tre håll", a.counts.get("metall", 0) > 50 and up.counts.get("metall", 0) > 50 and dn.counts.get("metall", 0) > 50, [a.counts, up.counts, dn.counts])
	g = Grid.new()
	g.add(Grid.make_source(0, 1, 1, "metall", "test", 0, 0, 0))
	g.add(Grid.make_sorter(1, 1, 1, "metall"))
	var st := g.add(Grid.make_sink(2, 1, 1, "test"))
	var lf := g.add(Grid.make_sink(1, 0, 0, "test"))
	gticks(g, 300)
	check("sorteraren skickar filtervaran åt vänster", lf.counts.get("metall", 0) > 50 and st.counts.get("metall", 0) == 0, [lf.counts, st.counts])

func _process_tests() -> void:
	var s := Game.new_game()
	var catalog := preload("res://scripts/build_catalog.gd")
	var rows := {}
	var all_parts := catalog.entries(s)
	for entry in all_parts:
		rows[entry[1].id] = entry[1]
	check("samma byggkatalog visar alla maskiner, kraftverk, vätskedelar och logistikverktyg utan dubletter",
		rows.size() == all_parts.size() and B.MACHINES.keys().all(func(k): return rows.has("machine_" + k))
		and B.POWER.keys().all(func(k): return rows.has("power_" + k)) and B.FLUID_PARTS.keys().all(func(k): return rows.has("vatska_" + k))
		and B.LOGISTICS_COST.keys().all(func(k): return rows.has(k)))
	check("redan i garaget syns val och rätt byggplats utan att låsa upp forskning", rows.machine_press.ready and not rows.vatska_raffinaderi.ready
		and catalog.routes(rows.machine_slutmontering) == ["hall"] and catalog.routes(rows.vatska_pump) == ["floor"]
		and catalog.routes(rows.odling) == ["floor", "bench"] and rows.pack.price == Game.PackVan.COST)
	var bed := {"kind":"odling"}
	var pipe := {"kind":"vatska", "vt":"ror"}
	s.unlocks.append_array(["odling", "skordare", "vatska", "aluminium", "fraktion", "frostviken", "hall"])
	check("garaget ger ingen gratis odling", s.build("bench", bed, 6, 4, 0) != null)
	s.phase = "floor"
	s.unlocks.append("floor")
	s.new_design()
	var before := s.store.duplicate()
	check("bädd, skördare och rör får stå på ett containerritbord", s.build("bench", bed, 0, 0, 0) == null
		and s.build("bench", {"kind":"vatska", "vt":"skordare"}, 4, 0, 0) == null and s.build("bench", pipe, 8, 2, 0) == null
		and s.build("bench", {"kind":"vatska", "vt":"pump"}, 6, 6, 0) != null)
	var mark: Dictionary = s.bench.grid.at(8, 2)
	s.draft_setting(mark.id, "mark", "naring")
	var stamp := Game.SealPlan.signature(s)
	mark.fl = 7
	var clean := Grid.clean_copy([mark])[0] as Dictionary
	check("rörmärkning men ingen provvätska följer med vid försegling", clean.fk == "naring" and clean.fl == 0 and clean.fnet == -1 and Game.SealPlan.signature(s) == stamp)
	s.draft_setting(mark.id, "mark", "")
	check("ett ändrat utkast ersätts inte av en gammal bekräftelse", s.process_example("skordare", stamp) != null and s.bench.grid.at(8, 2) != null)
	s.build("bench", {"kind":"vatska", "vt":"spjalkare"}, 4, 4, 0)
	s.build("bench", {"kind":"vatska", "vt":"ventil"}, 7, 2, 1)
	var cracker: Dictionary = s.bench.grid.at(4,4)
	var valve: Dictionary = s.bench.grid.at(7,2)
	s.draft_setting(cracker.id, "recipe", "2")
	s.draft_setting(valve.id, "mode", "1")
	var cleaned := Grid.clean_copy([cracker, valve])
	check("recept och ventilinställning bevaras, orimliga index nekas", cleaned[0].rc == 2 and cleaned[1].mode == 1
		and s.draft_setting(cracker.id, "recipe", "999") != null and s.draft_setting(valve.id, "mode", "-1") != null)
	check("en laddare i en container drar lika mycket som ute", Grid.machine_count([Grid.make_fluid("laddare",0,0,0)], s, true) == 100)
	check("inga provritningar för skott och drivceller före respektive forskning", not s.can_try_example("plantskola") and not s.can_try_example("tappverk"))
	s.unlocks.append_array(["plantskola", "recipe:tryckkarl"])
	s.unlocks.append_array(["recipe:kraftmodul", "splitter", "montering"])
	check("laddningslinjen kräver även batterilogistik", not s.can_try_example("kraftmodul"))
	s.unlocks.append_array(B.research_def("batteri").unlocks)
	s.unlocks.erase("recipe:kraftmodul")
	check("laddare i sig avslöjar inte kraftmodulerna", not s.can_try_example("kraftmodul"))
	s.unlocks.append("recipe:kraftmodul")
	for spec in [["raffinaderi", "aluminium", 5, 2, 50], ["skordare", "savbark", 5, 1, 10],
			["plantskola", "savskott", 1, 1, 10], ["tappverk", "drivcell", 3, 2, 30],
			["kraftmodul", "kraftmodul", 3, 5, 220]]:
		var kind: String = spec[0]
		var product: String = spec[1]
		var result = s.process_example(kind, Game.SealPlan.signature(s))
		check("öppna provritning " + kind, result == null, result)
		if result != null:
			continue
		var grid: Grid = s.bench.grid
		var job = s.begin_seal().job
		ticks(s, 65 * B.TPS)
		var test_out: Dictionary = grid.at(s.bench.frame.x, spec[2])
		check("provkörning levererar " + product + " bara till provutgången", test_out.counts.get(product, 0) > 0 and s.store == before
			and s.fluid_nets.is_empty() and s.odlingar().is_empty() and s.production.totals().is_empty(), test_out.counts)
		job.run()
		var res := s.seal(kind, job)
		check("provflöden gör inte förseglingen inaktuell " + kind, res.has("module_id"), res)
		if not res.has("module_id"):
			continue
		var v: Dictionary = s.get_version(res.module_id, 1)
		var card: Dictionary = v.card
		check("rätt förbrukning och elbehov " + kind, card.outputs.size() == 1 and card.outputs[0].item == product and card.outputs[0].rate > 0
			and card.inputs.size() == spec[3] and card.kw == spec[4] and card.cost == Grid.bom(grid.entities)
			and v.entities.all(func(e): return e.get("fl", 0) == 0 and e.get("plots", []).all(func(p): return p < 0)), card)
		if kind == "plantskola":
			check("plantskolan gör två skott av varje bark", card.inputs[0].rate == 30 and card.outputs[0].rate == 60)
		if kind == "tappverk":
			var rates := {}
			for input in card.inputs:
				rates[input.item] = input.rate
			check("ett par separata rör ger rätt förbrukning vid fem drivceller i minuten", rates == {"savbark":60.0, "tryckkarl":5.0} and card.outputs[0].rate == 5.0)
		if kind == "kraftmodul":
			var rates := {}
			for input in card.inputs:
				rates[input.item] = input.rate
			check("två laddare och montering tar ett batteri per kraftmodul även när interna köer växer",
				rates == {"litium":5.0, "grafit":5.0, "koppar":5.0, "aluminium":10.0, "kretskort":5.0}
				and card.outputs[0].rate == 5.0 and card.kw == Advisor.ChargePlan.POWER, card)
		var copy_grid := Grid.new()
		var box := copy_grid.add(Grid.make_instance(res.module_id, 1, 0, 0, 0, v.frame))
		var dest := copy_grid.add(Grid.make_sink(box.w, int(spec[2]) / 2, 1, "test"))
		for i in 200:
			copy_grid.tick(s)
		check("kopian väntar på band utan provvaror " + kind, dest.counts.is_empty() and box.flow.status == "starve"
			and s.power_demand_of(box) == card.kw and Grid.machine_count([box], s, true) == card.kw)
		for p in Grid.instance_ports(box, s):
			if p.dir == "in":
				var supply := Grid.make_source(p.ax + Grid.DX[p.outward], p.ay + Grid.DY[p.outward], Grid.opposite(p.outward), p.item, "test", 0, 0, 0)
				if kind == "kraftmodul":
					supply.role = "hatch"
					supply.stock = 40 if p.item == "aluminium" else 20
				copy_grid.add(supply)
		for i in (260 if kind == "kraftmodul" else 30) * B.TPS:
			copy_grid.tick(s)
		if kind == "kraftmodul":
			check("exakt material till 20 kraftmoduler ger alla 20 genom portarna", dest.counts.get(product, 0) == 20, dest.counts)
		check("förseglad kopia levererar på riktigt " + kind, dest.counts.get(product, 0) > 0, [box.flow, dest.counts])
		for source in copy_grid.entities.duplicate():
			if source.kind == "source":
				copy_grid.remove(source.id)
		for i in 180 * B.TPS:
			copy_grid.tick(s)
		check("kopian stannar när matningen tas bort " + kind, box.flow.status == "starve", box.flow)
		var saved = Game.from_bytes(s.to_bytes())
		check("sparning och återladdning behåller inställningar " + kind, saved != null and saved.library[-1].versions[-1].card == card
			and saved.bench.grid.entities.any(func(e): return e.get("vt", e.get("mtype")) == ("laddare" if kind == "kraftmodul" else kind))
			and (saved.draft_lab() == null if kind == "plantskola" else saved.draft_lab() != null and saved.draft_lab().world == saved.bench.grid))
	check("hallen tar emot färdiga containrar men inga egna bäddar eller rör", s.new_hall() == null and s.build("bench", bed, 0, 0, 0) != null and s.build("bench", pipe, 4, 4, 0) != null)
	s.new_design()
	s.bench.ports = [{"edge":3,"offset":5,"dir":"in","item":"kol"}, {"edge":1,"offset":6,"dir":"out","item":null}]
	s.sync_bench_ports()
	var g: Grid = s.bench.grid
	g.add(Grid.make_belt(0, 5, 2))
	g.add(Grid.make_splitter(0, 6, 1))
	for x in range(1, 10):
		g.add(Grid.make_belt(x, 6, 1))
	var error: String = s.seal().get("error","")
	check("vid felvänd delare anger provet vara, kolumn, rad och rätt riktning", "Kol" in error and "kolumn 1" in error and "rad 7" in error and "söder" in error, error)
	s.set_rot("bench", 0, 6, 2)
	check("rättvänd delare kan förseglas", s.seal().has("module_id"))

func _discovery_tests() -> void:
	const Hud = preload("res://scripts/hud.gd")
	var s := Game.new_game()
	check("bara plåt och tråd med insatsvaror i garaget", s.item_catalog() == {"plat":true, "trad":true, "metall":true, "koppar":true})
	check("pressens hjälptext avslöjar inte folie eller harts", not Hud.machine_about("press", s).contains("folie") and not Hud.machine_about("press", s).contains("harts"))
	var c: Vector2i = s.ore.find_key("litium")
	s.player = Vector2(c)
	s.mine(c)
	check("ett fynd visar litium men varken batteriet eller aluminium", s.item_catalog().has("litium") and not s.item_catalog().has("batteri") and not s.item_catalog().has("aluminium"))
	s.store.erase("litium")
	var copy = Game.from_text(s.to_text())
	check("tom ryggsäck glömmer inte fyndet efter laddning", copy.item_catalog().has("litium") and not copy.store.has("litium"))
	var legacy := s.to_dict()
	legacy.erase("discoveries")
	legacy.store["bauxit"] = 1
	var old = Game.from_dict(legacy)
	check("äldre sparningar minns både brutna fält och varor i ryggsäcken", old.item_catalog().has("litium") and old.item_catalog().has("bauxit"))
	s = Game.new_game()
	s.unlocks.append("ugn")
	check("ugnen visar wafer och den kisel som behövs utan att visa nästa recept", s.item_catalog().has("kisel") and s.item_catalog().has("wafer") and not s.item_catalog().has("kretskort"))
	s.unlocks.append("aluminium")
	check("raffinaderiet behöver bauxit men inte litium", s.item_catalog().has("bauxit") and s.item_catalog().has("aluminium") and not s.item_catalog().has("litium"))
	s.phase = "floor"
	check("litium syns när det behövs till nästa forskning utan att batterireceptet avslöjas", s.item_catalog().has("litium") and not s.item_catalog().has("batteri"))
	s.unlocks.append_array(["batteri", "recipe:batteri"])
	check("receptet leder bakåt genom grafit till kol utan att öppna kolgrenen", s.item_catalog().has("litium") and s.item_catalog().has("kol") and not s.has_unlock("kol") and not s.item_catalog().has("kolfiber"))
	s.unlocks.append("vatska")
	check("extraktorn och issmältaren visar sina råvaror i receptboken", s.item_catalog().has("savbark") and s.item_catalog().has("is"))
	s.unlocks.append("fraktion")
	check("vätskor hamnar aldrig bland bandvarorna", B.FLUIDS.keys().all(func(f): return not s.item_catalog().has(f)))
	s = Game.new_game()
	var cell: Vector2i = s.ore.find_key("kol")
	var drill := {"x":cell.x, "y":cell.y, "w":1, "h":1, "item":"kol"}
	check("även borren hittar en råvara", s.drill_take(drill) and s.item_catalog().has("kol") and not s.has_unlock("kol"))
	s.unlocks.append("recipe:folie")
	check("en alternativ ritning visas först när den är upplåst", not s.recipe_known("trad_folie") and s.recipe_known("folie"))
	s.unlocks.append("recipe:trad_folie")
	check("upplåst ritning visas", s.recipe_known("trad_folie") and Hud.machine_about("dragverk", s).contains("folie"))

func _recipe_board_tests() -> void:
	print("receptskyltar på ritbordet")
	var s = Demo.floor_phase()
	s.new_design()
	s.unlocks.append_array(["recipe:motor", "recipe:batteri"])
	var g: Grid = s.bench.grid
	var e := g.add(Grid.make_machine("montering", 4, 3, 1, "motor"))
	var press := g.add(Grid.make_machine("press", 0, 0, 1))
	var view := GridView.new()
	view._ready()
	view.setup(g, s)
	view.sync()
	var old = view.nodes[press.id]
	var before := g.rev
	var power := g.power_rev
	s.set_recipe(e.id, "batteri")
	view.sync()
	check("bara den ändrade monteringen byter modell direkt", g.rev == before+1 and g.power_rev == power and is_same(old, view.nodes[press.id]) and ":batteri:" in view.nodes[e.id].get_meta("key"))
	check("tomt batteri tar litium, grafit och koppar", not g.offer(null,4,3,"plat",1) and g.offer(null,4,3,"litium",1) and g.offer(null,4,3,"grafit",1) and g.offer(null,4,3,"koppar",1))
	s.set_recipe(e.id, "batteri")
	check("omval bevarar material utan ny modell", e.inbuf.size() == 3 and g.rev == before+1)
	gticks(g, 101)
	check("tillverkningen matchar skylten", e.recipe == "batteri" and e.out == 1)
	g.test_belt_step = B.BELT_STEP
	g.offer(null, 0, 0, "koppar", 1)
	view.sync()
	check("automatisk omställning visar också rätt skylt", press.recipe == "folie" and ":folie:" in view.nodes[press.id].get_meta("key"))
	view.free()

func _pack_van_tests() -> void:
	print("packbil med stående behov")
	var s = Demo.freight_yard()
	var a = s.world.at(38,30)
	var b = s.world.at(38,43)
	a.inv = {"plat": 70}
	a.want = {"plat": 15}
	a.terminal = {"item":"plat", "reserve":30}
	b.inv = {"plat":30, "motor":8}
	var old = s.to_dict()
	old.erase("pack_vans")
	check("äldre sparning får en tom fordonslista", Game.from_dict(old).pack_vans.is_empty())
	check("kliv ur för att bygga", s.buy_pack_van() != null and s.pack_van() == null)
	s.leave_car(Vector2(50.5,35.5))
	s.store = Game.PackVan.COST.duplicate()
	check("en packbil per spelare", s.buy_pack_van() == null and s.buy_pack_van() != null)
	var v = s.pack_van()
	if v == null:
		return
	check("tom packbil får tips om stående behov", Advisor.pack_tip(s).contains("stående behov"))
	v.state = "blocked"
	check("blockerad packbil får förslag på ny väg", Advisor.pack_tip(s).contains("blockerad"))
	v.paused = true
	check("pausad packbil får arbeta i fred", Advisor.pack_tip(s).is_empty())
	v.state = "idle"
	v.paused = false
	check("bara riktiga varor, heltalsmål och egna kommandon", Game.valid_cmd(cmd("pack_need",["plat",60],s.player)) and not Game.valid_cmd(cmd("pack_need",["?",1],s.player)) and not Game.valid_cmd(cmd("pack_command",["hack"],s.player)) and not Game.valid_cmd(cmd("pack_track",[true],s.player)))
	check("stående mål ryms och en halv bunt tar en plats", s.pack_need("plat",60) == null and s.pack_need("motor",8) == null and s.pack_need("stal",161) != null and v.want == {"plat":60, "motor":8})
	s.store.plat = 80
	s.tick()
	check("packbil på uppdrag får inget köpråd", Advisor.pack_tip(s).is_empty())
	check("lasten bokas utan att tas på distans", v.to == a.id and v.booking == {"plat":40} and a.inv.plat == 70 and s.haul_spare(a,"plat") == 0 and v.carry.is_empty(), v)
	check("packbilen kan beräkna om utan att dubbelboka", s.pack_command("reroute") == null and v.to == a.id and v.booking == {"plat":40} and not v.path.is_empty() and s.haul_spare(a,"plat") == 0)
	s.pack_command("pause")
	check("paus frigör bokningen", s.haul_spare(a,"plat") == 40 and v.path.is_empty())
	s.pack_command("auto")
	s.tick()
	var saved = Game.from_bytes(s.to_bytes())
	var safe := true
	var loaded := false
	var moved := false
	for i in 550:
		if not moved and v.state == "return":
			moved = true
			check("inget uttag på distans", s.pack_take("",0) != null)
			s.player = Vector2(26.5,36.5)
			saved.player = s.player
		s.tick()
		saved.tick()
		safe = safe and Game.PackVan.clear(s, v.pos)
		loaded = loaded or (v.carry.get("plat") == 40 and v.to == b.id)
		if v.state == "ready":
			break
	check("två fysiska stopp lämnar lagrets egen reserv", loaded and safe and a.inv.plat == 30 and b.inv == {"plat":10} and v.carry == {"plat":60, "motor":8}, [v,a.inv,b.inv])
	check("följer spelaren och lämnar ryggsäcken i fred", moved and v.state == "ready" and Game.PackVan.nearby(s,v) and s.store.plat == 80, v)
	check("samma körning efter laddning mitt på vägen", saved.pack_van() == v and saved.checksum() == s.checksum())
	check("ta en bunt och behåll mål", s.pack_take("plat",B.STACK) == null and s.store.plat == 100 and v.carry.plat == 40 and v.want.plat == 60)
	ticks(s,420)
	check("kommer tillbaka med det som fanns", v.state == "ready" and v.carry.plat == 50 and b.inv.is_empty() and Game.PackVan.gap(v,"plat") == 10, v)
	s.store.plat = B.BAG_CAP - 5
	check("överflöd ligger kvar på flaket", s.pack_take("",0) == null and s.store.plat == B.BAG_CAP and v.carry == {"plat":45} and s.pack_take("",0) != null)
	s.store.plat = 0
	s.pack_take("",0)
	var wait_at = v.pos
	ticks(s,70)
	check("ingen tomkörning utan överskott", v.pos == wait_at and v.state == "missing" and v.carry.is_empty(), v)
	b.inv = {"plat":20}
	ticks(s,30)
	check("upptäcker påfyllning utan nytt kommando", v.to == b.id)
	b.want = {"plat":20}
	ticks(s,240)
	check("ny reserv under färd respekteras", b.inv.plat == 20 and v.carry.is_empty() and v.state == "missing")
	s.pack_need("plat",0)
	s.pack_command("call")
	ticks(s,240)
	check("kan kallas in tom och väntar vid spelaren", v.called and v.state == "ready" and Game.PackVan.nearby(s,v) and not v.want.has("plat"))
	s.pack_command("auto")
	var box = s.world.add({"kind":"sink","role":"depot","x":32,"y":35,"w":2,"h":2,"inv":{}})
	check("lager utan utgång behöver ingen bandlänk", not Grid._has_front(box))
	var route = s.pack_driver.route(s,Vector2(26.5,36.5),Vector2(44.5,36.5))
	check("planerar runt lager med luft för karossen", box != null and route.size() > 1 and Array(route).any(func(p): return absf(p.y - 36.5) >= 2.0), route)
	s.net_mode = true
	s.exec_cmd({"op":"pack_track","a":[false],"pos":s.player,"garage":0,"from":1})
	var at = v.pos
	b.inv.motor = 3
	ticks(s,32)
	check("frånkopplad förare bokar inget", v.pos == at and v.booking.is_empty() and not v.online)
	# Vid ett instängt mål ska andra lager fortfarande kunna hjälpa.
	var trapped = Demo.freight_yard()
	for i in [20,36]:
		trapped.world.add({"kind":"sink","role":"depot","x":i,"y":12,"w":1,"h":16})
		trapped.world.add({"kind":"sink","role":"depot","x":20,"y":i-8,"w":16,"h":1})
	check("ingen väg genom ett helt inbyggt område", trapped.pack_driver.route(trapped,Vector2(50.5,35.5),Vector2(27,20)).is_empty())
	var demo = Demo.build("packbil")
	var van = demo.pack_van()
	check("provbilen är byggd på fri mark", van != null and demo._clear_of_cars(van.pos,0,2.4))
	var at_van := Vector2i(van.pos.floor())
	check("går inte att bygga in en parkerad packbil", demo.build("floor",{"kind":"lager"},at_van.x,at_van.y,0,false) == B.t("The supply van is in the way. Call it from a clear spot."))
	ticks(demo,420)
	check("demots två stopp ger rätt last och visar bristen", van.state == "ready" and van.carry == {"plat":100,"motor":16,"kretskort":10,"stal":30} and demo.world.at(38,30).inv.plat == 40, van)
	var online = Demo.supply_van()
	online.net_mode = true
	online.store = Game.PackVan.COST.duplicate()
	var request := cmd("buy_pack_van",[],Vector2(33.5,26.5),7)
	request.garage = "Signe"
	online.exec_cmd(request)
	request.op = "pack_need"
	request.a = ["plat",60]
	online.exec_cmd(request)
	var peer = Game.from_bytes(online.to_bytes())
	peer.net_mode = true
	peer.garage = "Signe"
	peer.player = Vector2(32.5,23.5)
	var sync := {"op":"pack_track","garage":"Signe","from":7,"a":[true],"pos":peer.player}
	online.exec_cmd(sync)
	peer.exec_cmd(sync)
	ticks(online,1)
	ticks(peer,1)
	check("första packbilen reserverar bara lagrets överskott", online.pack_van().booking.plat == 84 and online.pack_vans["Signe"].to != online.pack_van().to)
	ticks(online,420)
	ticks(peer,420)
	check("två spelares packbilar hämtar sina egna mål i samma värld", peer.pack_van().carry == {"plat":60} and online.pack_van().carry.plat == 100 and peer.checksum() == online.checksum())

func _toolbar_tests() -> void:
	var model := preload("res://scripts/tool_rows.gd")
	var bar = model.new()
	var path := "user://test_tool_rows_%d.cfg" % OS.get_process_id()
	bar.switch("floor",-1)
	bar.assign("floor",1,"@power")
	bar.assign("floor",2,"")
	bar.assign("floor",0,"drill")
	bar.assign("hall",2,"copy:m1:Test")
	check("spara personliga byggrader", bar.write_file(path) == OK)
	var restored = model.new()
	restored.read_file(path)
	check("tre oberoende rader utan att tappa Välj", restored.index("floor") == 2 and restored.rows.floor[2].slice(0,3) == ["select","@power",""] and restored.rows.bench == model.DEFAULTS.bench and restored.rows.hall[0][2] == "copy:m1:Test" and restored.rows.floor[0] == model.DEFAULTS.floor[0])
	check("rad tre pekar på borren på första raden och skiljer på rad och tangent", restored.shortcut("floor","drill") == {"row":0,"key":4})
	restored.assign("floor",9,"drill")
	check("dubbel genväg föredrar aktiv rad och visar noll för sista platsen", restored.shortcut("floor","drill") == {"row":2,"key":0})
	restored.switch("bench",1)
	restored.switch("hall",2)
	var personal = restored.rows.duplicate(true)
	restored.last["floor@belt"] = "bridge"
	restored.start_game()
	check("nytt spel väljer rad ett i alla vyer och sparar de egna verktygen", restored.index("floor") == 0 and restored.index("bench") == 0 and restored.index("hall") == 0 and restored.rows == personal and restored.last.is_empty())
	var fresh = model.new()
	fresh.start_game()
	check("nya standardrader behöver inte sparas om", not fresh.dirty)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _road_tests() -> void:
	print("trånga passager och nya hinder")
	var s = Demo.freight_yard()
	for no in [2, 1]:
		s.car_no = no
		for fps in [30, 144]:
			s.player = Vector2(35.29 if no == 2 else 37.29, 30)
			s.car.x = s.player.x
			s.car.y = s.player.y
			s.car.dir = -3.0 * PI / 4
			s.car.v = 0.0
			var safe := true
			for i in fps * 2:
				s.drive_car(1.0, 0.0, 1.0 / fps)
				safe = safe and s._drive_clear(s.player, no == 2)
			check("fordon %d glider längs hörnet vid %d bilder/s" % [no, fps], safe and s.player.y > 34.0, s.player)
	s = Demo.freight_yard()
	var route := [{"k":"load", "p":Vector2(42.4,31.5), "dir":PI, "c":Vector2i(38,30), "items":["stal"]},
		{"k":"go", "p":Vector2(42.4,37.5), "dir":PI},
		{"k":"unload", "p":Vector2(42.4,44.5), "dir":PI, "c":Vector2i(38,43), "items":["stal"]}]
	var id: int = s.save_line(route).id
	var copy: Array = s.lines[-1].route.duplicate(true)
	check("varning på linjen men inte bredvid", Game.Road.risk(s,Rect2i(42,37,2,2)) != "" and Game.Road.risk(s,Rect2i(33,37,2,2)) == "")
	s.buy_box_for_line(id,3)
	s.buy_box_for_line(id,4)
	if s.carriers.size() != 2:
		check("två skåplastbilar på linjen", false)
		return
	var a: Dictionary = s.carriers[0]
	var b: Dictionary = s.carriers[1]
	a.carry = {"stal":75}
	a.step = 1
	b.y = 44.5
	b.dir = 0.0
	b.back = true
	b.step = 1
	s.world.at(38,30).inv = {}
	s.world.at(38,43).inv = {}
	s.world.add(Grid.make_drill(42,37,1,"metall"))
	var manual = Game.from_bytes(s.to_bytes())
	var truck: Dictionary = manual.carriers[0]
	truck.state = "blocked"
	var start := Vector2(truck.x, truck.y)
	var cmd := {"op":"reroute", "a":["line", truck.id], "pos":manual.player, "car":false}
	check("ny väg kräver fordonsgrupp och id", Game.valid_cmd(cmd) and not Game.valid_cmd({"op":"reroute","a":["other",1],"pos":manual.player,"car":false}))
	var answer = manual.exec_cmd(cmd)
	check("beräkna om från lastbilen utan att ändra linjen eller nästa stopp", answer == null and truck.has("detour") and truck.step == 2 and truck.route == copy and Vector2(truck.x,truck.y) == start and truck.carry == {"stal":75}, answer)
	var resume = Game.from_bytes(manual.to_bytes())
	for i in 300:
		resume.tick_n += 1
		resume._tick_carriers()
		if resume.world.at(38,43).inv.get("stal",0) == 75:
			break
	check("den nya vägen går att köra och spara", resume.world.at(38,43).inv == {"stal":75} and resume.carriers[0].carry.is_empty())
	manual.world.add(Grid.make_drill(42,44,1,"metall"))
	var before := truck.duplicate(true)
	check("om stoppet är blockerat lämnas planen orörd", manual.exec_cmd(cmd) is String and truck == before)
	var seen := {}
	var saved = null
	var clear := true
	for i in 300:
		s.tick_n += 1
		s._tick_carriers()
		for c in s.carriers:
			clear = clear and s._box_clear(Vector2(c.x,c.y), c.dir, -1)
			if c.has("detour"):
				seen[c.id] = true
		if saved == null and seen.size() == 2:
			saved = Game.from_bytes(s.to_bytes())
		elif saved != null:
			saved.tick_n += 1
			saved._tick_carriers()
		if b.state == "wait_load" and s.world.at(38,43).inv.get("stal",0) == 75:
			break
	check("två blockerade skåplastbilar tar sig runt ett nybygge från båda håll", seen.size() == 2 and clear and b.state == "wait_load" and s.world.at(38,43).inv == {"stal":75}, [seen,clear,a.state,b.state])
	check("omvägen bevarar linje, last och stopp även efter laddning", saved != null and s.lines[-1].route == copy and saved.checksum() == s.checksum())
	for kind in ["box","van","moped"]:
		s = Demo.freight_yard()
		var home = s.world.at(38,30)
		var dest = s.world.at(38,43)
		home.inv = {"stal":40}
		dest.inv = {}
		s.lager_want(dest.x,dest.y,"stal",40)
		var path := PackedVector2Array([Vector2(44.5,31.5), Vector2(44.5,37.5), Vector2(44.5,44.5)])
		var result = s.distribution_link(home.id,dest.id,kind,0,path)
		if result is String:
			check("anslut " + kind, false, result)
			continue
		var v = s.couriers[0]
		s.world.add(Grid.make_sink(44,37,0,"depot"))
		var active = Game.from_bytes(s.to_bytes())
		var car = active.couriers[0]
		for i in 40:
			active.tick_n += 1
			Game.Distribution.tick(active)
			if car.to > 0:
				break
		var stock: Dictionary = car.carry.duplicate()
		var booking: Dictionary = car.booking.duplicate()
		var old_pos: Vector2 = car.pos
		var report = active.reroute("courier", car.id)
		check(kind + " räknar om förbindelsen med lasten och returbokningen kvar", report == null and car.has("detour") and car.legs[0].path != path and car.pos == old_pos and car.carry == stock and car.booking == booking, report)
		active = Game.from_bytes(active.to_bytes())
		car = active.couriers[0]
		var again := false
		for i in 500:
			active.tick_n += 1
			Game.Distribution.tick(active)
			if car.to == car.home and not again:
				again = active.reroute("courier", car.id) == null
			if car.trips == 1:
				break
		check(kind + " kör ny led ut och hem efter sparning", again and car.trips == 1 and active.world.at(38,43).inv == {"stal":40} and car.carry.is_empty(), [car.state,car.pos])
		var detour := false
		for i in 500:
			s.tick_n += 1
			Game.Distribution.tick(s)
			detour = detour or v.state == "detour"
			if v.trips == 1:
				break
		check(kind + " når lagret och kommer hem runt nytt hinder", detour and v.trips == 1 and dest.inv == {"stal":40} and v.carry.is_empty() and v.legs[0].path == path, [v.state,v.pos,v.trips,dest.inv])

func _material_tests() -> void:
	print("materialbesked vid delbetalning")
	var s = Demo.floor_phase(false)
	s.unlocks.append_array(["bil", "lager", "lastbil", "robot", "barare"])
	s.player = Vector2(20.5, 30.5)
	var near = s.world.add(Grid.make_sink(20, 33, 0, "depot"))
	near.inv = {"plat":17, "stal":3, "motor":1}
	var far = s.world.add(Grid.make_sink(40, 33, 0, "depot"))
	far.inv = B.BOX_COST.duplicate()
	s.store = {"plat":13, "trad":7, "motor":1}
	var original := [s.store, near.inv, far.inv].duplicate(true)
	check("bil räknar in närmaste lager och utelämnar täckt plåt", s.buy_car() == "Saknas just nu   Motor × 4  ·  Tråd × 13")
	check("lärling anger enbart tråden som fattas", s.buy_robot(21, 30) == B.missing_text({"trad":3}))
	check("skåplastbil visar varje brist", s.buy_box_truck(1) == B.missing_text({"plat":50, "stal":27, "motor":10}))
	check("inget debiteras när bygget nekas", [s.store, near.inv, far.inv] == original and s.beds.is_empty() and s.robots.is_empty())
	B.set_lang("en")
	check("bilens feltext på engelska", s.buy_car() == "Still needed   Motor × 4  ·  Wire × 13")
	B.set_lang("sv")
	s.place_car(Vector2(21.5, 30.5))
	check("flak visar återstående mängder", s.buy_truck() == B.missing_text({"plat":10, "stal":7, "motor":2}))
	s.store = B.TRUCK_COST.duplicate()
	check("med rätt material kan bygget slutföras", s.buy_truck() == null and s.has_truck())
	s.bed().inv = {"plat":13, "stal":5, "motor":3}
	check("parkeringen bidrar inte till en bärare", s._carrier_error() == B.missing_text({"plat":13, "stal":7, "motor":5}))
	s.in_car = true
	check("bäraren använder även flaket när spelaren kör", s._carrier_error() == B.missing_text({"stal":2, "motor":2}))
	s.bed().inv = B.CARRIER_COST.duplicate()
	check("ingen varning när allt finns", s._carrier_error() == "" and B.missing_text({}) == "")
	s.in_car = false
	s.store = {"plat":2, "trad":2}
	near.inv = {"plat":1, "trad":8}
	check("lagerbygge visar mellanskillnaden", s.build("floor", {"kind":"lager"}, 22, 32, 0) == B.missing_text({"plat":3}))
	var mid: String = s.library[0].id
	var cost: Dictionary = s.tool_cost({"kind":"copy", "module_id":mid})
	s.store = cost.duplicate()
	s.store.plat -= 3
	check("container får rätt belopp från samma kostnad som kortet", s.place_copy(mid, 40, 40, 0, false) == B.missing_text({"plat":2}))
	s.free_copies = 1
	check("ingen brist på fri kopia", s.place_copy(mid, 40, 40, 0, false) == null)
	s.unlocks.append("recipe:motor")
	s.store = {"trad":1}
	check("handförädling räknar inte material i lagret", s.hand_supply("motor").missing == {"plat":1, "trad":2} and s.queue_craft("motor") == "Saknas i ryggsäcken · 1 plåt, 2 tråd")
	s.store = {"plat":1, "trad":4}
	check("bara nästa omgång saknar delar", s.queue_craft("motor") == "" and s.hand_supply("motor").missing == {"plat":1, "trad":2})
	s.store.trad = 1
	s._tick_craft()
	check("om kön tappar material anges bristen för första omgången", s.craft.is_empty() and s.messages.back().text.contains("2 tråd"))
	var g = Game.new_game()
	g.phase = "floor"
	g.store = {"plat":7}
	g.start_research("bro")
	g.deliver_research("bro")
	g._tick_research()
	check("levererat och använt räknas av vid tom ryggsäck", g.workshop_gaps() == {"plat":33} and g.deliver_research("bro") == "Saknas i ryggsäcken · 33 plåt")
	g.store.plat = 33
	g.deliver_research("bro")
	check("full hylla begär inte nya delar", g.workshop_gaps().is_empty() and g.deliver_research("bro") == B.t("All parts delivered"))

func _idea_tests() -> void:
	var s = Demo.build("ideer")
	check("tre hela leveranser från samma lärling ger bärselen", s.world.at(17, 18).inv.plat == 30 and Game.Ideas.progress(s, "sele") == Vector2i(1, 3))
	check("20 brutna enheter ger en egen idé", Game.Ideas.progress(s, "robot2") == Vector2i(2, 20) and s.ideas.size() == 2)
	check("forskningen behåller ordinarie kostnad tills spelaren tackat ja", s.research_cost("robot2") == {"motor":30, "kretskort":10} and s.apply_idea("mall") != "")
	var cmd := {"op":"apply_idea", "a":["sele"], "pos":s.player, "car":false}
	check("en idé kan väljas i förväg men ger ingen genväg förbi förkunskaperna", Game.valid_cmd(cmd) and s.exec_cmd(cmd) == "" and s.start_research("sele") != "")
	check("rabatten dras bara en gång", s.apply_idea("sele") != "" and s.research_cost("sele") == {"lins":8, "motor":16})
	cmd.a = ["bro"]
	check("andra projekt kan inte få rabatt via nätet", not Game.valid_cmd(cmd) and s.apply_idea("bro") != "")
	ticks(s, 300)
	check("bara färdiga byggen räknas", not s.ideas.has("mall") and Game.Ideas.progress(s, "mall") == Vector2i(1, 4))
	s = Game.from_text(s.to_text())
	ticks(s, 300)
	check("sista bygget efter omladdning ger idén och tidigare val ligger kvar", Game.Ideas.available(s, "mall") and s.ideas.mall.author == 1 and s.ideas.sele.used and s.research_cost("sele").lins == 8)
	var copy = Game.from_bytes(s.to_bytes())
	check("nätets omstart bevarar upphov, framsteg och rabatter", copy.net_state() == s.net_state() and copy.ideas == s.ideas)
	copy.scrap_robot(1)
	check("fabriken behåller färdiga idéer när lärlingen försvinner", copy.apply_idea("mall") == "" and copy.ideas.mall.author == 1)
	for id in ["robot2", "sele", "mall"]:
		s.queue_research(id)
	s.apply_idea("robot2")
	s.apply_idea("mall")
	check("även projekt i kön får rätt kostnad", s.workshop_gaps() == {"motor":24, "kretskort":8} and s.research_queue == ["sele", "mall"] and s.research_cost("mall") == {"motor":32, "kretskort":16})
	for i in 500:
		if i % 50 == 0 and s.research_active != "":
			s.deliver_research(s.research_active)
		s.tick()
	check("band och handleveranser räcker till alla tre projekten", s.research_is_done("robot2") and s.research_is_done("sele") and s.research_is_done("mall") and s.robot_carry_max() == 20 and s.workshop.is_empty())
	check("inga nya erbjudanden efter avslutad forskning", not Game.Ideas.available(s, "sele") and s.apply_idea("robot2") != "")

	var late = Demo.build("ideer")
	late.start_research("robot2")
	late.deliver_research("robot2")
	for i in 13:
		late._tick_research()
	var bag: Dictionary = late.store.duplicate()
	check("verkstaden har redan bearbetat mer än det nya priset", late.research_paid == {"motor":26, "kretskort":10} and late.workshop.motor == 4)
	late.apply_idea("robot2")
	check("överskottet stannar i garaget även om delarna bearbetats", late.store == bag and late.research_progress() == 1.0 and late.workshop == {"motor":6, "kretskort":2} and late.workshop_spare("motor") == 6)
	var paused = Game.from_text(late.to_text())
	paused.stop_research()
	paused.start_research("robot2")
	check("avbrott och omstart behåller exakt antal delar och valt pris", paused.workshop == {"motor":30, "kretskort":10} and paused.workshop_spare("kretskort") == 2)
	late._tick_research()
	late.collect_research()
	late.collect_research()
	check("spelaren kan hämta överskottet en gång", late.research_is_done("robot2") and late.store.motor == bag.motor + 6 and late.store.kretskort == bag.kretskort + 2 and late.workshop.is_empty())

	var normal = Game.new_game()
	normal.phase = "floor"
	normal.unlocks.append("robot")
	normal.store = {"motor":30, "kretskort":10}
	normal.start_research("robot2")
	normal.deliver_research("robot2")
	ticks(normal, 160)
	check("vanlig forskning fungerar utan lärlingar och grundpriset är oförändrat", normal.research_is_done("robot2") and normal.workshop.is_empty() and B.research_def("robot2").cost.motor == 30)

	var team = Demo.floor_phase()
	team.unlocks.append("robot")
	team.store.motor = 10
	team.player = Vector2(25.5, 15.5)
	Demo._depot(team, Vector2i(25, 18), 0, "metall")
	team.buy_robot(25, 16)
	team.buy_robot(26, 16)
	team.teach_robot(1, [{"k":"mine", "c":Vector2i(25, 11), "p":Vector2(25.5, 13.3), "n":10},
		{"k":"feed", "c":Vector2i(25, 18), "p":Vector2(25.5, 17.5)}])
	team.assign_chore(2, "s1")
	for i in 2000:
		team.tick()
		if team.world.at(25, 18).inv.get("metall", 0) >= 20:
			break
	check("två lärlingar delar syssla men samlar varsin erfarenhet", team.ideas.is_empty() and team.robots[0].experience.sele == 1 and team.robots[1].experience.sele == 1 and Game.Ideas.progress(team, "robot2").y < 20)
	for i in 2000:
		team.tick()
		if team.ideas.has("sele"):
			break
	check("ett visat arbete ger också idéer för brytning och fulla lass", team.ideas.has("robot2") and team.ideas.has("sele") and team.world.at(25, 18).inv.metall >= 50)

	var haul = Demo.floor_phase()
	haul.unlocks.append("robot")
	haul.player = B.PLAYER_START
	haul.store.motor = 10
	Demo._depot(haul, Vector2i(7, 18), 0, "plat", 35)
	Demo._depot(haul, Vector2i(17, 18), 0, "plat")
	haul.lager_want(17, 18, "plat", 5)
	haul.buy_robot(8, 18)
	ticks(haul, 200)
	check("ett halvt lass är ingen full leverans", haul.world.at(17, 18).inv.get("plat") == 5 and not haul.robots[0].has("experience"))
	haul.lager_want(17, 18, "plat", 15)
	for step in 200:
		if Game.carried(haul.robots[0]) == 10:
			break
		haul.tick()
	check("lärlingen bär ett fullt lass", Game.carried(haul.robots[0]) == 10)
	haul.lager_want(17, 18, "plat", 5)
	ticks(haul, 250)
	check("en avbruten leverans som lämnas tillbaka räknas inte", Game.carried(haul.robots[0]) == 0 and not haul.robots[0].has("experience"))

func _prototype_tests() -> void:
	var s = Game.new_game()
	s.phase = "floor"
	s.store = {"plat":40, "motor":30}
	var bridge := Game.Trial.tool("bro")
	var drill := Game.Trial.tool("borr1")
	check("inga gratisverktyg utan leverans", s.build("floor", bridge, 15, 18, 0) != null and not s.tool_unlocked(drill))
	s.start_research("bro")
	s.deliver_research("bro")
	s.queue_research("lager")
	s.queue_research("borr1")
	ticks(s, 210)
	check("verkstaden arbetar vidare förbi ett väntande prov", s.research_active == "borr1" and s.research_queue == ["lager"] and s.trials.has("bro"))
	s.deliver_research("borr1")
	ticks(s, 160)
	check("två prov samtidigt, inga ordinarie upplåsningar i förtid", s.trials.size() == 2 and not s.has_unlock("bridge") and not s.research_is_done("borr1"))
	s.start_research("band1")
	var invalid := {"op":"build", "a":["floor",{"kind":"lager","prototype":"bro"},15,18,0], "pos":s.player, "car":false}
	check("provsatsen gäller bara rätt verktyg ute i världen", not Game.valid_cmd(invalid) and s.build("bench", bridge, 3, 3, 0) != null and s.build("floor", bridge, 15, 18, 0, false) != null)
	check("högst ett exemplar per prov", s.build("floor", bridge, 15, 18, 0) == null and s.build("floor", bridge, 16, 18, 0) != null)
	var uid: int = s.world.at(15, 18).id
	check("utan utband används inga plåtar", s.send_test_plates(uid) != "" and s.trials.bro.samples == 3)
	s.world.add(Grid.make_belt(16, 18, 1))
	s.world.offer(s, 16, 18, "metall", 1)
	s.send_test_plates(uid)
	ticks(s, 30)
	check("blockerad utfart räknas inte", s.trials.bro.progress == 0 and s.trials.bro.samples == 1 and s.send_test_plates(uid) != "")
	s.world.add(Grid.make_sink(17, 18, 1, "test"))
	ticks(s, 40)
	check("första utfarten räknas när plåten passerat", s.trials.bro.progress == 2)
	s.world.offer(s, 15, 18, "metall", 1)
	ticks(s, 30)
	check("två varor längs samma bana räcker inte", s.trials.bro.progress == 2 and not s.has_unlock("bridge"))
	check("rivning ger tillbaks provet utan extra byggmaterial", s.remove_at("floor", 15, 18) == null and s.store.plat == 0 and s.tool_unlocked(bridge))
	s.world.add(Grid.make_belt(14, 18, 1))
	s.build("floor", bridge, 14, 18, 0)
	check("montering på band återlämnar endast bandet", s.store.plat == 1)
	s.store.plat = 0
	check("ångra kräver att bandet finns kvar", s.restore_belt("floor", 14, 18, 1) != null and s.store.plat == 0 and s.world.at(14, 18).kind == "bridge")
	s.store.plat = 1
	check("ångrat broprov behåller framstegen", s.restore_belt("floor", 14, 18, 1) == null and s.trials.bro.progress == 2 and s.tool_unlocked(bridge) and s.store.plat == 0)
	s.build("floor", bridge, 14, 18, 0)
	check("gammalt kommando avvisas, provet behåller sina plåtar och passager", s.send_test_plates(uid) != "" and s.trials.bro.progress == 2 and s.trials.bro.samples == 1)
	var saved = Game.from_bytes(s.to_bytes())
	check("nätets omstart bevarar båda proven", saved.trials == s.trials and saved.net_state() == s.net_state())
	s = Game.from_text(s.to_text())
	s.world.add(Grid.make_belt(14, 17, 0))
	s.world.offer(s, 14, 18, "metall", 0)
	ticks(s, 30)
	check("vanligt gods slutför provet utan att avbryta annat projekt", s.has_unlock("bridge") and s.research_active == "band1" and s.research_queue == ["lager"])
	check("bron blir kvar som ordinarie byggnad", not s.world.at(14, 18).has("prototype") and Grid.entity_cost(s.world.at(14, 18)) == B.LOGISTICS_COST.bridge)
	var old: Dictionary = s.snapshot()
	old.erase("trials")
	var migrated = Game.from_dict(old)
	check("en redan upplåst bro kräver inget omprov", migrated.trials.is_empty() and migrated.research_is_done("bro"))
	s = Demo.floor_phase(false)
	s.player = B.PLAYER_START
	s.store.motor = 30
	s.start_research("borr1")
	s.deliver_research("borr1")
	ticks(s, 160)
	s.player = Vector2(29, 13)
	var base = s.world.at(29, 9)
	check("prov på en befintlig borr behåller riktning och id", s.build("floor", drill, 30, 10, 3) == null and base.rot == 1 and base.id == s.trials.borr1.unit)
	ticks(s, 75)
	check("utan ström bryts ingen malm", s.trials.borr1.progress == 0 and Game.Trial.guidance(s, "borr1").contains("kW"))
	check("det går att lossa provet utan att riva borren", s.detach_drill(base.id) == "" and s.world.at(29, 9) == base and not base.has("prototype") and s.tool_unlocked(drill))
	s = Demo.build("prototyp")
	var auto = Game.from_bytes(s.to_bytes())
	auto.send_test_plates(auto.trials.bro.unit)
	ticks(auto, B.TICKS_PER_MIN)
	check("demons båda prov går i mål inom en minut efter knappen", auto.trials.is_empty() and auto.research_active == "lager")
	var done: int = s.trials.borr1.progress
	check("demofabriken har båda proven i drift", s.trials.size() == 2 and done > 0 and done < Game.Trial.DRILL_GOAL)
	s.detach_drill(s.trials.borr1.unit)
	s.player = Vector2(29, 13)
	s.build("floor", drill, 29, 9, 0)
	s = Game.from_text(s.to_text())
	check("flytt och textsparning behåller pågående brytning", s.trials.borr1.progress == done and s.trials.borr1.unit == s.world.at(29, 9).id)
	for i in 1500:
		if not s.trials.has("borr1") or s.trials.borr1.progress >= 49:
			break
		s.tick()
	check("49 enheter räcker inte", s.trials.has("borr1") and s.trials.borr1.progress == 49 and not s.research_is_done("borr1"))
	ticks(s, 35)
	check("den femtionde ger alla borrar uppgraderingen", not s.trials.has("borr1") and s.research_is_done("borr1") and not s.world.at(29, 9).has("prototype") and Grid.drill_ticks == B.TICKS_PER_MIN / 45)

func _pass_bridge(s) -> void:
	s.player = B.PLAYER_START
	check("provbron kan placeras före Lager", s.build("floor", Game.Trial.tool("bro"), 15, 18, 0) == null)
	s.world.add(Grid.make_belt(16, 18, 1))
	s.world.add(Grid.make_belt(15, 19, 2))
	s.send_test_plates(s.world.at(15, 18).id)
	ticks(s, 30)
	check("båda provplåtarna passerar", s.has_unlock("bridge") and not s.trials.has("bro"))

func _workshop_tests() -> void:
	var s = Game.new_game()
	s.phase = "floor"
	s.store = {"plat": 7}
	s.start_research("bro")
	var c := {"op":"deliver_research", "a":["bro"], "pos":Vector2(70, 32), "car":false}
	check("nätspel använder den som lämnar delar", Game.valid_cmd(c) and s.exec_cmd(c) != "" and s.store.plat == 7)
	c.pos = B.PLAYER_START
	c.a[0] = "fel"
	check("okänt projekt avslås", not Game.valid_cmd(c))
	c.a[0] = "band1"
	check("försenad leverans går inte till annat projekt", Game.valid_cmd(c) and s.exec_cmd(c) != "" and s.store.plat == 7)
	c.a[0] = "bro"
	check("en del av kostnaden kan lämnas", s.exec_cmd(c) == "" and s.store.plat == 0 and s.workshop_missing("plat") == 33)
	s._tick_research()
	s.set_workshop_haul(true)
	var restored = Game.from_bytes(s.to_bytes())
	check("delar, bearbetning och hämtning överlever nätets omstart", restored.workshop == {"plat":5} and restored.research_paid == {"plat":2} and restored.workshop_haul and restored.net_state() == s.net_state())
	var old: Dictionary = s.snapshot()
	old.erase("workshop")
	old.erase("workshop_haul")
	var migrated = Game.from_dict(old)
	check("äldre sparning behåller projekt och använda delar utan nya hämtningar", migrated.workshop_missing("plat") == 38 and migrated.research_waiting() and not migrated.workshop_haul)
	s.stop_research()
	s.store.plat = B.BAG_CAP - 2
	s.player = Vector2(70, 32)
	check("verkstaden kan inte tömmas på avstånd", s.collect_research() != "" and s.workshop.plat == 7)
	s.player = B.PLAYER_START
	check("bara det som ryms hämtas ut", s.collect_research() == "" and s.store.plat == B.BAG_CAP and s.workshop.plat == 5)
	var g = s.world
	var path := Planner.plan(s, "floor", {"kind":"belt"}, Vector2i(12, 19), Vector2i(12, 15), 1)
	check("Ctrl-drag kan sluta vid verkstaden", path.error == "" and path.cells.back() == Vector2i(12, 16) and path.dirs.back() == 0, path)
	check("enskilt band riktas in i verkstaden", Planner.snap(s, "floor", Vector2i(9, 14), 2) == 1)
	g.add(Grid.make_source(6, 13, 1, "plat", "test", 0, 0, 0))
	for x in range(7, 10):
		g.add(Grid.make_belt(x, 13, 1))
	ticks(s, 100)
	var inlets := GridView.belt_gates(g, s.workbench(), s)
	check("bandet får en blå verkstadsport vid rätt ruta", inlets.size() == 1 and inlets[0].at == Vector2(10, 13.5) and inlets[0].fitting == "store_in")
	check("utan projekt ligger varan kvar på bandet", g.at(9,13).item == "plat" and s.workshop.plat == 5)
	s.start_research("bro")
	check("fel vara avvisas", not g.offer(s, 10, 13, "motor", 1))
	ticks(s, 500)
	check("ett band ger en prototyp och stannar vid exakt kostnad", s.trials.has("bro") and not s.has_unlock("bridge") and s.workshop.is_empty() and g.at(9, 13).item == "plat" and s.store.plat == B.BAG_CAP)
	s = Game.new_game()
	s.phase = "floor"
	s.unlocks.append_array(["lager", "robot"])
	s.store = {"plat": 20, "motor": 4, "trad": 20}
	s.buy_robot(13, 17)
	s.buy_robot(14, 17)
	var d = s.world.add(Grid.make_sink(21, 16, 0, "depot"))
	d.inv = {"plat": 50}
	d.want = {"plat": 36}
	s.start_research("bro")
	ticks(s, 100)
	check("lärlingar väntar på beställning", s.robots.size() == 2 and d.inv.plat == 50 and s.haul_incoming(s.workbench(), "plat") == 0)
	s.set_workshop_haul(true)
	ticks(s, 10)
	check("hämtningar bokas utan att röra lagrets behov", s.haul_incoming(s.workbench(), "plat") == 14 and d.inv.plat == 50 and s.workshop.is_empty())
	ticks(s, 560)
	check("överskott levereras fysiskt till garaget", d.inv.plat == 36 and s.research_waiting() and s.workshop_missing("plat") == 26, [d.inv, s.research_paid, s.robots])
	d.want.clear()
	ticks(s, 500)
	check("lärlingarna levererar till prototypen utan överleverans", s.trials.has("bro") and not s.has_unlock("bridge") and s.workshop.is_empty() and d.inv.plat == 10)
	# En rutt och en handinlämning kan hinna före ett inbokat bud.
	var demo = Demo.build("verkstad")
	demo.set_workshop_haul(true)
	ticks(demo, 50)
	var saved = Game.from_text(demo.to_text())
	check("båda hämtningarna följer med sparningen", saved.haul_incoming(saved.workbench(), "trad") == 20 and saved.workshop_haul)
	check("handinlämning under hämtningen", saved.deliver_research("bil") == "" and saved.store.trad == 0)
	ticks(saved, 650)
	check("överflödig tråd återlämnas medan nästa projekt får sina motorer", saved.research_is_done("bil") and saved.research_is_done("ugn") and saved.world.at(16, 19).inv.get("trad", 0) == 20 and saved.workshop.is_empty(), saved.robots)
	demo.set_workshop_haul(false)
	ticks(demo, 320)
	check("avstängd hämtning behåller tråd i lagret och ryggsäcken", demo.research_waiting() and demo.workshop_missing("trad") == 20 and demo.store.trad == 20 and demo.world.at(16, 19).inv.get("trad", 0) == 20, demo.robots)
	demo.set_workshop_haul(true)
	ticks(demo, 620)
	check("verkstadsdemot går att spela till två klara projekt utan handinlämning", demo.research_done == ["bil", "ugn"] and demo.store.trad == 20)

	# En äldre sparning kan redan ha en blockerad bokning av hela behovet.
	var stuck = Game.new_game()
	stuck.phase = "floor"
	stuck.unlocks.append_array(["lager", "robot", "smaltverk"])
	stuck.store = {"plat":20, "motor":4, "trad":20, "stal":200}
	stuck.buy_robot(13,17)
	stuck.buy_robot(14,17)
	var steel = stuck.world.add(Grid.make_sink(21,16,0,"depot"))
	steel.inv = {"stal":40}
	stuck.start_research("tryck")
	stuck.set_workshop_haul(true)
	var r = stuck.robots[0]
	r.x = 34.5
	r.y = 31.5
	for side in RobotPath.SIDES:
		stuck.world.add(Grid.make_sink(34+side.x,31+side.y,0,"depot"))
	r["haul"] = {"from":Vector2i(21,16),"to":B.WORKBENCH_POS,"it":"stal","got":false,"n":20}
	r.state = "no_path"
	stuck = Game.from_text(stuck.to_text())
	check("blockerad hämtning markeras och visas inte som på väg",stuck.haul_status(stuck.workbench(),"stal").why=="no_path")
	stuck.tick()
	check("fast lärling släpper obearbetad bokning",stuck.robots[0].get("haul")==null and stuck._find_haul(stuck.robots[0])==null and stuck._find_haul(stuck.robots[1])!=null)
	ticks(stuck,450)
	check("annan lärling gör klart Tryckkärl utan dubbeluttag",stuck.research_is_done("tryck") and stuck.store.stal==200 and stuck.world.at(21,16).inv.stal==20 and stuck.haul_incoming(stuck.workbench(),"stal")==0)

func _kol_tests() -> void:
	print("kolgrenen")
	Grid.locked = {}
	var g := Grid.new()
	g.add(Grid.make_source(0, 0, 1, "kol", "test", 0, 0, 0))
	g.add(Grid.make_belt(1, 0, 1))
	g.add(Grid.make_machine("dragverk", 2, 0, 1))
	g.add(Grid.make_belt(3, 0, 1))
	var sink := g.add(Grid.make_sink(4, 0, 1, "test"))
	gticks(g, B.TICKS_PER_MIN)
	var before: int = sink.counts.get("kolfiber", 0)
	gticks(g, B.TICKS_PER_MIN)
	check("dragverket ställer om sig: kol blir 20 kolfiber per minut", sink.counts.get("kolfiber", 0) - before == 20 and not sink.counts.has("trad"), sink.counts)

	for locked in [true, false]:
		Grid.locked = {"folie": true} if locked else {}
		g = Grid.new()
		g.add(Grid.make_source(0, 0, 1, "koppar", "test", 0, 0, 0))
		g.add(Grid.make_belt(1, 0, 1))
		g.add(Grid.make_machine("press", 2, 0, 1))
		g.add(Grid.make_belt(3, 0, 1))
		g.add(Grid.make_machine("dragverk", 4, 0, 1))
		g.add(Grid.make_belt(5, 0, 1))
		sink = g.add(Grid.make_sink(6, 0, 1, "test"))
		gticks(g, B.TICKS_PER_MIN * 2)
		before = sink.counts.get("trad", 0)
		gticks(g, B.TICKS_PER_MIN)
		if locked:
			check("utan ritning gör pressen ingen folie", sink.counts.is_empty(), sink.counts)
		else:
			check("ritningen tråd av folie: 30 koppar blir 90 tråd per minut", sink.counts.get("trad", 0) - before == 90, sink.counts)
	Grid.locked = {}

	var l := Demo.steel_line()
	var m := Grid.measure(l.frame, l.entities, l.ports)
	var st: Array = m.card.outputs.filter(func(o): return o.item == "stal")
	check("stållinjen mäts till 15 stål per minut", st.size() == 1 and abs(st[0].rate - 15.0) < 0.2, m.card.outputs)
	var ins := {}
	for i in m.card.inputs:
		ins[i.item] = i.rate
	check("smältverket tar 2 metall och 1 kol per stål", abs(ins.get("metall", 0) - 30.0) < 0.5 and abs(ins.get("kol", 0) - 15.0) < 0.5, ins)

	g = Grid.new()
	g.add(Grid.make_source(0, 0, 1, "stal", "test", 0, 0, 0))
	g.add(Grid.make_belt(1, 0, 1))
	g.add(Grid.make_machine("montering", 2, 0, 1, "motor_stal"))
	g.add(Grid.make_source(2, 3, 0, "trad", "test", 0, 0, 0))
	g.add(Grid.make_belt(2, 2, 0))
	g.add(Grid.make_belt(4, 0, 1))
	sink = g.add(Grid.make_sink(5, 0, 1, "test"))
	gticks(g, B.TICKS_PER_MIN)
	before = sink.counts.get("motor", 0)
	gticks(g, B.TICKS_PER_MIN)
	check("ritningen motor (stål) ger 12 motorer per minut", sink.counts.get("motor", 0) - before == 12, sink.counts)

	var s = Game.new_game()
	check("kolgrenen är stängd från början", not s.has_unlock("kol") and s.current_side_order() == null)
	s.player = Vector2(16.5, 7.2)
	s.set_mining(Vector2i(16, 4))
	ticks(s, B.MINE_TICKS + 2)
	check("första kolet öppnar Bergslaget och gör smältverket forskningsbart",
		not s.has_unlock("smaltverk") and s.research_state("smaltverk") == "open" and s.current_side_order() != null and s.current_side_order().item == "stal", s.unlocks)
	s.phase = "floor"
	s.store["motor"] = 30
	check("smältverket forskas fram", s.start_research("smaltverk") == "")
	s.player = B.PLAYER_START
	s.deliver_research("smaltverk")
	ticks(s, 200)
	check("och går sedan att välja som verktyg", s.research_state("smaltverk") == "done" and s.tool_unlocked({"kind": "machine", "mtype": "smaltverk"}), s.unlocks)
	s.phase = "bench"
	for i in 20:
		s.on_deliver({"role": "store"}, "stal")
	ticks(s, 2)
	check("20 stål klarar Bergslagets första steg utan att ge ritningar", s.side_idx == 1 and not s.has_unlock("recipe:tryckkarl"), s.unlocks)
	var txt: String = s.to_text()
	var s2 = Game.from_text(txt)
	check("Bergslagets steg sparas", s2 != null and s2.side_idx == 1 and s2.has_unlock("kol"))

func _car_tests() -> void:
	print("bilen")
	var s = Game.new_game()
	s.player = Vector2(0.5, 24.5)
	s.store = {"plat": 30, "motor": 6, "trad": 20}
	check("bilen måste forskas fram", s.build_car() == "Forska fram Bilen först (F)." and s.car == null and s.store.plat == 30)
	s.store = {}
	s.unlocks.append("bil")
	check("utan varor går bilen inte att bygga", s.build_car() != null and s.car == null)
	check("utan bil går det inte att kliva i", s.toggle_car() != null)
	s.store = {"plat": 30, "motor": 6, "trad": 20}
	check("bilen byggs av varor ur ryggsäcken", s.build_car() == null and s.car != null and s.store.plat == 0 and s.store.motor == 0)
	check("en bil till kräver nytt material", s.build_car() != null and s.cars.size() == 1)
	check("bilen står bredvid gubben", s.near_car() and not s.in_car)
	check("gubben kliver i", s.toggle_car() == null and s.in_car and s.player == Vector2(s.car.x, s.car.y))
	s.car.dir = PI / 2 # nosen västerut
	var x0: float = s.player.x
	s.move_player(Vector2(-1, 0), 0.5)
	check("i bilen går gubben inte till fots", s.player.x == x0)
	s.drive_car(0, 1, 1.0)
	check("ratten vrider inte bilen när den står still", s.player.x == x0 and absf(s.car.dir - PI / 2) < 0.001 and s.car.steer == 1.0)
	s.drive_car(0, 0, 1.0)
	for i in 40:
		s.drive_car(1, 0, 0.05)
	check("gasen kör bilen rakt fram i nosens riktning", s.player.x < x0 - 20.0 and absf(s.player.y - 24.5) < 0.01 and s.car.x == s.player.x, s.player)
	check("bilen når 16 rutor i sekunden", absf(s.car.v - 16.0) < 0.01, s.car.v)
	for i in 10:
		s.drive_car(1, 1, 0.05)
	check("A svänger vänster: från väst mot söder", s.car.dir > PI / 2 + 0.3 and s.player.y > 24.6, s.car.dir)
	var d1: float = s.car.dir
	for i in 10:
		s.drive_car(1, -1, 0.05)
	check("D svänger höger", s.car.dir < d1, s.car.dir)
	for i in 40:
		s.drive_car(-1, 0, 0.05)
	check("S bromsar och backar sedan i 7 rutor i sekunden", absf(s.car.v + 7.0) < 0.01, s.car.v)
	var p1: Vector2 = s.player
	var d2: float = s.car.dir
	s.drive_car(-1, 0, 0.5)
	var back: Vector2 = s.player - p1
	check("backen går mot bilens bakände", back.dot(Vector2(-sin(d2), -cos(d2))) < -3.0, back)
	for i in 40:
		s.drive_car(0, 0, 0.05)
	check("utan gas rullar bilen ut och stannar", s.car.v == 0.0)
	check("i bilen går det inte att bryta", s.set_mining(Vector2i(-12, 14)) != "" and s.mining == null)
	s.store = {"plat": 5}
	check("i bilen går det inte att bygga", s.build("floor", {"kind": "belt"}, floori(s.player.x) + 2, 24, 1) != null)
	var cx: float = s.car.x
	check("gubben kliver ur bredvid bilen", s.toggle_car() == null and not s.in_car and s.player.distance_to(Vector2(s.car.x, s.car.y)) > 1.0 and s.near_car())
	for i in 40:
		s.move_player(Vector2(1, 0), 0.05)
	check("till fots står bilen kvar", s.car.x == cx and not s.near_car())
	check("långt från bilen går det inte att kliva i", s.toggle_car() != null and not s.in_car)
	# bilen kör inte genom containrar och borrar
	s = Game.new_game()
	s.player = Vector2(-20.5, 24.5)
	s.store = {"plat": 38, "motor": 6, "trad": 24}
	s.unlocks.append("bil")
	s.build_car()
	s.toggle_car()
	s.car.dir = PI / 2
	s.world.add(Grid.make_drill(floori(s.player.x) - 6, 24, 1, "metall"))
	for i in 40:
		s.drive_car(1, 0, 0.05)
	check("bilen stannar mot en borr", s.player.x > floori(-20.5 + 1.8) - 6 + 2 and s.car.v == 0.0)
	# sparning
	var s2 = Game.from_bytes(s.to_bytes())
	check("bilen följer med i sparningen", s2 != null and s2.car != null and s2.in_car and absf(s2.car.x - s.car.x) < 0.001)
	s = Game.new_game()
	var s3 = Game.from_text(s.to_text())
	check("en sparning utan bil laddas utan bil", s3 != null and s3.car == null and not s3.in_car)

func _drive_tree_tests() -> void:
	print("påkörda träd")
	var cell := Vector2i(-50, -60)
	var trunk := Game.plant_position(cell.x, cell.y)
	for kind in ["bil", "flak", "skåp"]:
		var s = Game.new_game()
		var box: bool = kind == "skåp"
		# Skåpets högra hörn når längre ut än personbilen. Flaket backar.
		var at := trunk + (Vector2(-0.95, 3.2) if box else (Vector2(0,-4.8) if kind=="flak" else Vector2(0,1.8)))
		s.player = at
		s.place_car(at)
		if kind != "bil":
			s.beds[Game.bed_key(s.garage, 1)] = {"inv":{"motor":3}, "box":box}
		s.toggle_car()
		s.chop_hits[cell] = 2
		s.store = {"ved":B.BAG_CAP}
		s.events.clear()
		s.drive_car(0, 1, 0.1)
		check(kind + " fäller inget stillastående", s.tree_at(cell.x, cell.y)=="small")
		for i in 12:
			s.drive_car(-1 if kind=="flak" else 1, 0, 0.05)
		var hits: Array = s.events.filter(func(e): return e.kind=="tree_fell" and e.cell==cell)
		check(kind + " fäller en gång och rensar gamla hugg", hits.size()==1 and hits[0].impact and s.felled.has(cell) and not s.chop_hits.has(cell))
		check(kind + " lämnar last och ryggsäck ifred", s.store=={"ved":B.BAG_CAP} and (kind=="bil" or s.bed().inv=={"motor":3}))
		var restored = Game.from_text(s.to_text())
		check(kind + " sparar stubben", restored.tree_at(cell.x,cell.y)=="")
		restored.tick_n += B.REGROW_TICKS
		restored._tick_regrow()
		check(kind + " ger återväxt som vid huggning", restored.tree_at(cell.x,cell.y)=="small")
	var s = Game.new_game()
	s.player = trunk + Vector2(1.05,2.0)
	s.place_car(s.player)
	s.toggle_car()
	s.drive_car(1,0,0.42)
	check("en nära passage lämnar stammen hel", not s.felled.has(cell))
	var guest = Game.new_game()
	guest.player = trunk + Vector2(0,2.0)
	guest.place_car(guest.player)
	guest.toggle_car()
	guest.net_mode = true
	guest.drive_car(1,0,0.42)
	var reports: Array = guest.outbox.filter(func(c): return c.a[0]==cell)
	check("ingen lokal förhandsfällning och en träff även vid långa bildsteg", not guest.felled.has(cell) and reports.size()==1)
	if reports.size()==1:
		var c := cmd("run_over", reports[0].a, guest.player, 2, true)
		var host = Game.new_game()
		check("nätet kräver en förare och en giltig riktning", Game.valid_cmd(c) and not Game.valid_cmd(cmd("run_over", c.a, guest.player)) and not Game.valid_cmd(cmd("run_over", [cell, Vector2.INF], guest.player, 2, true)))
		host.exec_cmd(c)
		guest.exec_cmd(c)
		guest.exec_cmd(c)
		check("värd och gäst fäller på samma steg utan dubbel belöning", host.felled.has(cell) and guest.felled==host.felled and guest.checksum()==host.checksum())
	var hidden = Game.new_game()
	hidden.player = trunk
	hidden.place_car(trunk)
	hidden.toggle_car()
	hidden.world.add(Grid.make_belt(cell.x, cell.y, 0))
	hidden.drive_car(1,0,0.1)
	check("inget osynligt träd under ett band", not hidden.felled.has(cell))

func _delivery_tests() -> void:
	print("exakta leveranser")
	var s = Game.new_game()
	var depot := Grid.make_sink(30, 30, 1, "depot")
	depot.inv = {"motor":200}
	var hub := Grid.make_sink(29, 34, 1, "depot")
	hub.merge({"inv":{"motor":200, "manlandare":6}, "hub":1, "lanes":[{"item":"", "per_min":0, "cooldown":0},{"item":"", "per_min":0, "cooldown":0}]})
	hub.w = 2
	hub.h = 2
	s.world.add(depot)
	s.world.add(hub)
	for y in [30,34,35]:
		s.world.add(Grid.make_belt(31, y, 1))
		s.world.add(Grid.make_sink(32, y, 1, "depot"))
	check("lager och centrallager tar emot båda ordertakterna", s.lager_rate(30,30,45)==null and s.hub_output(29,34,0,"motor",45)==null and s.hub_output(29,34,1,"manlandare",1)==null)
	s.world.tick(s)
	var backup = Game.from_text(s.to_text())
	check("resttick överlever textsparning mitt i första perioden", backup.world.at(30,30).get("rate_rest")==30 and backup.world.at(29,34).lanes[0].get("rate_rest")==30)
	for minute in range(1,5):
		for step in B.TICKS_PER_MIN:
			backup.world.tick(backup)
		check("minut %d har exakt rätt antal även efter omladdning" % minute, backup.world.at(32,30).counts.get("motor",0)==minute*45 and backup.world.at(32,34).counts.get("motor",0)==minute*45 and backup.world.at(32,35).counts.get("manlandare",0)==minute)
	backup.lager_rate(30,30,1)
	backup.hub_output(29,34,0,"motor",0)
	check("taktbyte nollställer väntetid och rest", not backup.world.at(30,30).has("rate_rest") and not backup.world.at(29,34).lanes[0].has("rate_rest") and backup.world.at(30,30).cooldown==0)
	s = Demo.build("insyn")
	var unit: Dictionary = s.world.at(38,19)
	unit.flow.inbuf = {}
	var p: Dictionary = s.world.instance_ports(unit,s).filter(func(port):return port.id=="1:3")[0]
	var dest = s.world.at(p.ax+1,p.ay)
	dest.item = null
	unit.flow.outacc["1:3|motor"] = 0.99999
	s.world._tick_instance(s, unit)
	check("en ofullständig vara stannar i bufferten", dest.item==null)
	unit.flow.outacc["1:3|motor"] = 0.99999999999989
	s.world._tick_instance(s, unit)
	check("avrundningsfel får inte låsa sista varan eller ge negativt saldo", dest.item=="motor" and unit.flow.outacc["1:3|motor"]==0.0)

func _free_play_tests() -> void:
	var s = Demo.probe_line()
	check("inga rekord före sista ordern", s.probe_output_rate() == 0 and s.records.best_rate == 0)
	s.order_idx = B.ORDERS.size()
	s.record_probe_output(s.bench.grid, {"inputs":[]})
	s.record_probe_output(s.world, {"inputs":[{"item":"sondmodul"}]})
	s._tick_records()
	check("provkörning, kajhistorik och genomströmning räknas inte", s.probe_output_rate() == 0)
	var unit = s.world.at(42, 16)
	var dest = s.world.at(46, 17)
	var port = s.get_version(unit.module_id, unit.version).card.outputs[0].port
	unit.flow.inbuf = {}
	unit.flow.outacc[port + "|sondmodul"] = 6.0
	for i in 6:
		dest.item = null
		s.world._tick_instance(s, unit)
		s.world._tick_instance(s, unit)
	s = Game.from_text(s.to_text())
	s._tick_records()
	check("sista ordern följs av riktiga fabriksrekord även med spärrad kaj", s.probe_output_rate() == 6 and s.records.best_rate == 6 and s.records.min_area != null and s.records.min_cost != null)
	s = Game.from_bytes(s.to_bytes())
	for i in 60:
		s._tick_records()
	check("rekordet ligger kvar när produktionen upphör", s.probe_output_rate() == 0 and s.records.best_rate == 6)

func _fleet_tests() -> void:
	print("bilparken och lärlingslistan")
	var s = Demo.floor_phase()
	s.unlocks.append("lastbil")
	s.player = Vector2(1.5, 24.5)
	s.store = {"plat": 200, "trad": 150, "motor": 60, "stal": 60}
	check("första bilen kan få ett flak", s.build_car() == null and s.buy_truck() == null and s.toggle_car() == null)
	s.truck_put("motor", 6)
	var before: Dictionary = s.store.duplicate()
	check("inget nytt bilköp från förarsätet", s.build_car() != null and s.store == before and s.in_car)
	s.toggle_car()
	var parked: Dictionary = s.car.duplicate()
	s.player = Vector2(-14.5, 24.5)
	check("en andra bil kostar lika mycket", s.build_car() == null and s.cars.size() == 2 and s.car_no == 2 and s.store.plat == before.plat - B.CAR_COST.plat and s.store.motor == before.motor - B.CAR_COST.motor)
	check("nya bilen har inget flak eller tillgång till första lasten", not s.has_truck() and s.vehicle_bed(1).inv.motor == 6 and s.toggle_car(1) != null)
	s.buy_truck()
	s.toggle_car()
	s.truck_put("trad", 8)
	s.drive_car(1.0, 0.1, 0.05)
	check("bara den bil som körs flyttar sig", s.cars[0] == parked and s.car_no == 2 and s.bed().inv == {"trad": 8})
	var copy = Game.from_text(s.to_text())
	check("båda flaken, bilnummer och riktning sparas", copy.cars.size() == 2 and copy.car_no == 2 and copy.in_car and is_equal_approx(copy.car.dir, s.car.dir) and copy.bed().inv.trad == 8 and copy.vehicle_bed(1).inv.motor == 6)
	copy.toggle_car()
	copy.player = Vector2(parked.x - 1.4, parked.y)
	check("G väljer närmaste parkerade bil och rätt last", copy.toggle_car() == null and copy.car_no == 1 and copy.bed().inv.motor == 6)
	var legacy: Dictionary = copy.snapshot()
	legacy.car = legacy.cars[0]
	legacy.erase("cars")
	legacy.erase("car_no")
	legacy.beds = {0: legacy.beds[0]}
	var old = Game.from_dict(legacy)
	check("tidigare sparning med en lastbil blir bil 1", old.cars.size() == 1 and old.car_no == 1 and old.in_car and old.bed().inv.motor == 6)
	var remote = Game.from_bytes(copy.to_bytes())
	remote.car_no = 2
	remote.garage = "Kim"
	for op in ["buy_truck", "truck_put"]:
		var c := cmd(op, [] if op == "buy_truck" else ["motor", 2], copy.player, 42, true)
		c.vehicle = 2
		c.garage = "Kim"
		check("nätkommandot väljer angivet fordon på båda datorerna " + op, Game.valid_cmd(c) and copy.exec_cmd(c) == null and remote.exec_cmd(c) == null and copy.checksum() == remote.checksum())
	check("samma fordonsnummer har egna flak för varje förare", remote.bed().inv == {"motor": 2} and copy.vehicle_bed(2).inv.trad == 8 and copy.bed().inv.motor == 6)
	var bad := cmd("buy_truck", [], s.player)
	bad.vehicle = -1
	check("ogiltiga bilnummer avvisas", not Game.valid_cmd(bad))
	s = Demo.fleet()
	check("fyra bilar på fri mark och en ledig byggplats", s.cars.size() == 4 and s.cars.all(func(v): return not s._blocked(Vector2(v.x, v.y), B.CAR_R)) and s.car_spot() != null, [s.cars, s.car_spot()])
	check("24 lärlingar ryms, den 25:e nekas utan betalning", s.robots.size() == 24 and s.buy_robot(26, 30) == B.t("You can have at most %d apprentices.") % 24 and s.robots.size() == 24)
	check("fyra reläer och minst 20 lagervaror på provkartan", s.relays().size() == 4 and s.stock_totals().size() >= 20)
	var loaded = Game.from_bytes(s.to_bytes())
	check("sparningen behåller hela arbetslaget och bilparken", loaded.robots.size() == 24 and loaded.cars.size() == 4 and loaded.bed().inv.motor == 24)
	var extra = Demo.fleet(true)
	ticks(extra, 200)
	check("alla 24 är i arbete i bildtidsprovet", extra.robots.size() == 24 and extra.robots.all(func(r): return r.chore != "" and r.state != "idle" and not Game.robot_stuck(r)))
	var Hud = load("res://scripts/hud.gd")
	var Panel = load("res://scripts/apprentice_panel.gd")
	var rows: Array = Hud.robot_rows(s, s.player, {})
	check("filtret hittar tre utan syssla", rows.filter(func(r): return Panel.matches(r, Panel.Filter.FREE, "")).map(func(r): return r.id) == [22, 23, 24])
	check("sökning på nummer träffar exakt och kan kombineras med syssla", rows.filter(func(r): return Panel.matches(r, Panel.Filter.ASSIGNED, "1")).size() == 1 and Panel.matches(rows[1], Panel.Filter.ALL, "SYSSLA 1") and not Panel.matches(rows[21], Panel.Filter.ASSIGNED, "22"))

func _box_truck_tests() -> void:
	print("flakbil och skåplastbil")
	var s = Demo.floor_phase()
	s.player = Vector2(26.5, 33.5)
	s.store = B.BOX_COST.duplicate()
	check("skåplastbilen kräver Godsfordon och tar inget i förskott", s.buy_box_truck(1) != null and s.beds.is_empty() and s.store == B.BOX_COST)
	s.unlocks.append("lastbil")
	var at = s.car_spot(true)
	check("en egen parkering rymmer hela skåpet", at != null and s._box_clear(at, 0.0, 0), at)
	check("går att bygga först i bilparken utan bil eller flak", s.buy_box_truck(1) == null and s.store.plat == 0 and s.store.stal == 0 and s.store.motor == 0)
	if at == null:
		return
	s.place_car(at)
	check("befintligt skåp får inget extra flak", Game.is_box(s.bed()) and s.buy_truck() != null and s.buy_box_truck(1) != null and s.beds.size() == 1)
	check("fordonsköp utan material ger inget nytt lastutrymme", s.buy_box_truck(2) != null and s.vehicle_bed(2) == null)
	s.store = {"plat": 500}
	check("kliv i skåpbilen och fyll med 480 från ryggsäcken", s.toggle_car() == null and s.truck_put("plat", 0) == null and s.bed().inv.plat == 480 and s.store.plat == 20)
	check("full last hindrar överfyllning", s.truck_put("plat", 1) != null and s.store.plat == 20)
	check("ryggsäckens tak gäller även vid stor lossning", s.truck_take("plat", 0) == null and s.bed().inv.plat == 300 and s.store.plat == B.BAG_CAP)
	var wall = s.world.add(Grid.make_sink(floori(at.x), floori(at.y - 4.0), 0, "depot"))
	check("hyttens framkant stoppar före en byggnad", not s._box_clear(at - Vector2(0, 1.5), 0.0, 1))
	for i in 45:
		s.drive_car(1.0, 0.0, 0.016)
	check("skåplastbilen stannar med hela hytten utanför väggen", s.player.y >= wall.y + 1 + B.BOX_HALF_LENGTH - 0.001 and s.car.v == 0.0, s.car)
	s.world.remove(wall.id)
	var back: Vector2 = s.player + Vector2(0, 2.45)
	wall = s.world.add(Grid.make_sink(floori(back.x), floori(back.y), 0, "depot"))
	check("även bakänden räknas vid hinder", not s._box_clear(s.player, 0.0, 1) and s._box_clear(s.player, PI / 2.0, 1))
	s.world.remove(wall.id)
	s = Demo.freight_yard()
	var flak = s.vehicle_bed(1)
	var before: Dictionary = flak.inv.duplicate()
	check("flakbilen har kvar släpet och skåplastbilen har egen last", not Game.is_box(flak) and Game.is_box(s.bed()) and Game.cargo_slots(flak) == 8 and Game.cargo_slots(s.bed()) == 24 and Grid.inv_slots(s.bed()) == 14)
	check("samma forskningsläge räcker i äldre sparningar", s.has_unlock("lastbil") and s.tool_unlocked({"kind":"central"}) and s.vehicle_name(1) == "Flakbil 1" and s.vehicle_name(2) == "Skåplastbil 2")
	var src = s.truck_depot()
	check("hämtar ur centrallagret ända upp till 24 buntar", src != null and src.hub == 1 and s.truck_load(38, 30, "", 0) == null and Grid.inv_total(s.bed()) == 480)
	check("ingen överlast eller omfördelning till flakbilen", s.truck_load(38, 30, "", 0) != null and Grid.inv_total(src) == 300 and flak.inv == before)
	var top := 0.0
	for i in 80:
		s.drive_car(1.0 if i < 69 else 0.0, 0.0, 1.0/60)
		top = maxf(top, s.car.v)
	var dst = s.truck_depot()
	check("rakt fram till södra depån i högst 14 rutor per sekund", dst != null and dst.get("hub") == 2 and is_equal_approx(top, B.BOX_SPEED), [s.car, top])
	check("lossar 480 utan att ta ur grannens flak", s.truck_unload(38, 43, "", 0) == null and s.bed().inv.is_empty() and Grid.inv_total(s.world.at(38, 43)) == 480 and flak.inv == before)
	s.truck_load(38, 43, "motor", 10)
	var saved = Game.from_text(s.to_text())
	check("skåp, bilnummer och båda lasterna följer sparningen", saved.car_no == 2 and saved.in_car and Game.is_box(saved.bed()) and saved.bed().inv == {"motor":10} and saved.vehicle_bed(1).inv == before)
	saved.toggle_car()
	saved.player = Vector2(saved.cars[0].x + 1.6, saved.cars[0].y)
	check("G väljer fortfarande flakbilen när den är närmast", saved.toggle_car() == null and saved.car_no == 1 and not Game.is_box(saved.bed()) and saved.bed().inv == before)
	var cp = Game.from_bytes(s.to_bytes())
	cp.garage = "Kim"
	var buy := cmd("buy_box_truck", [1], Vector2(8.5, 24.5), 21, false)
	buy.garage = "Kim"
	check("ogiltigt fordonsnummer avvisas", not Game.valid_cmd(cmd("buy_box_truck", [0], s.player)))
	check("nätköpet gäller rätt förare på båda datorerna", Game.valid_cmd(buy) and s.exec_cmd(buy) == null and cp.exec_cmd(buy) == null and Game.is_box(cp.vehicle_bed(1)) and not Game.is_box(s.vehicle_bed(1)) and s.checksum() == cp.checksum())
	var load_cmd := cmd("truck_load", [38, 43, "", 0], s.player, 21, true)
	load_cmd.garage = "Kim"
	check("gästen kan fylla skåpet över flakgränsen utan att röra värdens fordon", s.exec_cmd(load_cmd) == null and cp.exec_cmd(load_cmd) == null and Grid.inv_total(cp.vehicle_bed(1)) == 470 and s.vehicle_bed(1).inv == before and s.bed().inv.motor == 10 and s.checksum() == cp.checksum())

func _storage_gate_tests() -> void:
	print("lagerportar")
	var demo = Demo.warehouse()
	var depot: Dictionary = demo.world.at(41, 29)
	for rot in 4:
		var g := Grid.new()
		var w := g.add(depot.duplicate(true))
		w.rot = rot
		var a := Grid.hub_exit(w, 0)
		var b := Grid.hub_exit(w, 1)
		var front := g.add(Grid.make_belt(a.x, a.y, Grid.opposite(rot)))
		g.add(Grid.make_belt(b.x, b.y, rot))
		var view := GridView.new()
		view._ready()
		view.setup(g, null, true)
		view.sync()
		var body: Node3D = view.nodes[w.id]
		var ports := GridView.belt_gates(g, w)
		var intake := ports.filter(func(p): return p.inlet)
		var step: Vector2i = Planner.STEP[rot]
		var edge := Vector2(a) + Vector2(0.5, 0.5) - Vector2(step) * 0.5
		check("rätt vägg och rätt halva på ett vridet centrallager %d" % rot, ports.size() == 2 and intake.size() == 1 and intake[0].at == edge and intake[0].fitting == "hub_in" and intake[0].lane == 0 and ports.any(func(p): return p.fitting == "hub_b"))
		check("inmatning på A visar bara utgång B %d" % rot, GridView.inlets(body) == Vector2i(1, 1) and not body.get_node("Lane0").visible and body.get_node("Lane1").visible)
		var before: Array = w.lanes.duplicate(true)
		front.rot = rot
		g.touch()
		view.sync()
		var current: Node3D = view.nodes[w.id]
		check("vändning utan positionsbyte återställer A och behåller båda inställningarna %d" % rot, not is_same(body, current) and GridView.inlets(current) == Vector2i.ZERO and current.get_node("Lane0").visible and w.lanes == before)
		var small := Grid.make_sink(0, 0, rot, "depot")
		g.add(small)
		var intake_belt := g.add(Grid.make_belt(step.x, step.y, Grid.opposite(rot)))
		var parallel: Vector2i = Planner.STEP[Grid.right(rot)]
		g.add(Grid.make_belt(parallel.x, parallel.y, rot))
		view.sync()
		check("parallellt band öppnar ingen extra ingång %d" % rot, GridView.inlets(view.nodes[small.id]) == Vector2i(1, 1) and GridView.belt_gates(g, small).size() == 1)
		g.remove(intake_belt.id)
		view.sync()
		check("rivning stänger ingången utan att bygga om grannlagret %d" % rot, GridView.inlets(view.nodes[small.id]) == Vector2i.ZERO and is_same(current, view.nodes[w.id]))
		view.free()
	var grid := Grid.new()
	var bin := grid.add(Grid.make_sink(5, 4, 2, "depot"))
	grid.add(Grid.make_bridge(4, 4))
	grid.add(Grid.make_bridge(3, 4))
	grid.add(Grid.make_bridge(5, 3))
	var rendered := GridView.new()
	rendered._ready()
	rendered.setup(grid, null, true)
	rendered.sync()
	check("en bro utan tillförsel öppnar ingen port", GridView.belt_gates(grid, bin).is_empty())
	var west := grid.add(Grid.make_belt(2, 4, 1))
	grid.add(Grid.make_belt(5, 2, 2))
	rendered.sync()
	var gates := GridView.belt_gates(grid, bin)
	check("både brodäcket och spåret vid marken har ingång i rätt höjd", GridView.inlets(rendered.nodes[bin.id]) == Vector2i(2, 0) and gates.any(func(p): return p.dir == 3 and p.fitting == "store_high") and gates.any(func(p): return p.dir == 0 and p.fitting == "store_in"))
	grid.remove(west.id)
	rendered.sync()
	check("borttagen matning stänger även porten på andra sidan två broar", GridView.inlets(rendered.nodes[bin.id]) == Vector2i(1, 0))
	grid.add(Grid.make_splitter(6, 4, 0))
	var sorter := grid.add(Grid.make_sorter(5, 5, 3, "plat"))
	check("delarens sidoutgång räknas men inte sorterarens stängda sida", GridView.belt_gates(grid, bin).size() == 2)
	sorter.rot = 1
	grid.touch()
	rendered.sync()
	check("vriden sorterare öppnar också frontporten", GridView.inlets(rendered.nodes[bin.id]) == Vector2i(3, 1))
	grid.remove(sorter.id)
	var belt := grid.add(Grid.make_belt(5, 5, 2))
	grid.add(Grid.make_belt(6, 5, 3))
	check("sidomatning böjer inte bort utgångens band", grid.belt_shape(belt, null) == 0)
	rendered.free()

func _warehouse_tests() -> void:
	print("centrallager")
	var s = Demo.floor_phase()
	var tool := {"kind": "central"}
	for order in [["lager", "lastbil"], ["lastbil", "lager"]]:
		var f = Demo.floor_phase()
		f.unlocks.erase("lager") # demot börjar annars med små lager
		f.finish_research(order[0])
		var target := B.t(B.research_def(order[1]).name)
		check("centrallager visar saknat projekt " + target, not f.tool_unlocked(tool) and f.warehouse_requirement() == order[1] and f.tool_lock_reason(tool).contains(target) and f.messages.back().text.contains(target))
		f = Game.from_dict(f.snapshot())
		f.finish_research(order[1])
		check("centrallager meddelas efter det andra projektet " + target, f.tool_unlocked(tool) and f.messages.back().text == B.t("Warehouse unlocked! Storage and Freight vehicles are complete. Pick Warehouse in the Storage group or in Research (F)."))
		f.events.clear()
		f.finish_research(order[1])
		check("inget nytt besked för redan upplåst centrallager", f.events.is_empty() and Game.from_dict(f.snapshot()).tool_unlocked(tool))
	s.unlocks.append("lager")
	s.player = Vector2(40, 31.7)
	s.store = {"plat": 150, "stal": 85, "motor": 30, "trad": 65}
	check("ett vanligt lager räcker inte för att låsa upp centrallager", not s.tool_unlocked(tool))
	s.unlocks.append_array(["lastbil", "barare", "bil", "robot"])
	check("centrallagret tar två gånger två rutor och betalas en gång", s.build("floor", tool, 41, 29, 2, false) == null and s.store.plat == 120 and s.store.stal == 73 and s.store.motor == 28 and Game.tool_size(tool, 2) == Vector2i(2, 2))
	var hub = s.world.at(41, 29)
	if hub == null:
		return
	check("hela huset hör ihop, en byggdel kan inte överlappa", is_same(s.world.at(42, 30), hub) and s.build("floor", {"kind":"lager"}, 42, 30, 0, false) != null)
	var small := Grid.make_sink(0, 0, 0, "depot")
	small.inv = {"plat": 399}
	hub.inv = {"plat": 1999}
	check("ett vanligt lager har 20 platser, centrallagret har 100", Grid.storage_slots(small) == 20 and Grid.storage_slots(hub) == 100 and Grid.inv_room(hub, "plat") == 1 and Grid.inv_room(small, "plat") == 1)
	check("sista platsen rymmer bara resten av samma bunt", not s.world.offer(s, 42, 29, "motor", 2) and s.world.offer(s, 41, 30, "plat", 1) and not s.world.offer(s, 42, 30, "plat", 3))
	check("uttag från valfri hörnruta och påfyllning stannar vid taket", s.lager_take(42, 30, "plat", 40) == null and s.lager_put(41, 29, "plat", 60) == null and hub.inv.plat == B.HUB_CAP)
	hub.inv = {"plat": 800}
	s.place_car(Vector2(39.2, 30.0))
	check("lastbilen når ett större lager", s.buy_truck() == null and s.toggle_car() == null and s.truck_depot() == hub)
	s.truck_put("trad", 20)
	check("lastbilen lossar över 400 och kan hämta tillbaka", s.truck_unload(42, 30, "trad", 20) == null and hub.inv.trad == 20 and s.truck_load(41, 29, "trad", 20) == null and not hub.inv.has("trad"))
	s.toggle_car()
	check("även önskemål och transportmål tar hänsyn till större lager", s.lager_want(41, 29, "motor", 1200) == null and hub.want.motor == 1200 and s.set_terminal(41, 29, "plat", 2000, 630) == null and s.set_terminal(41, 29, "plat", 2001, 0) != null)
	check("ogiltiga utgångar, varor och hastigheter avvisas", not Game.valid_cmd(cmd("hub_output", [41, 29, 2, "motor", 10], s.player)) and s.hub_output(41, 29, 0, "okänd", 10) != null and s.hub_output(41, 29, 1, "", 7) != null)
	for rot in 4:
		var g := Grid.new()
		var w: Dictionary = hub.duplicate(true)
		w.rot = rot
		w.inv = {"motor": 2, "plat": 2}
		w.lanes[0].item = "motor"
		w.lanes[1].item = "plat"
		g.add(w)
		var a := Grid.hub_exit(w, 0)
		var b := Grid.hub_exit(w, 1)
		g.add(Grid.make_belt(a.x, a.y, rot))
		g.add(Grid.make_belt(b.x, b.y, rot))
		g.tick(null)
		check("två fysiska band och två portanslutningar, riktning %d" % rot, g.at(a.x, a.y).item == "motor" and g.at(b.x, b.y).item == "plat" and Grid.inv_total(w) == 2 and GridView.belt_gates(g, w).size() == 2)
	for cell in [Vector2i(41, 28), Vector2i(40, 29)]:
		s.world.add(Grid.make_sink(cell.x, cell.y, 0, "depot"))
	check("lärlingen hittar den öppna sidan av ett centrallager med blockerat hörn", is_same(s._nearest_depot(Vector2(43.5, 30.5), "plat"), hub))
	var before: int = s.store.plat
	check("rivning ger tillbaka material och kvarvarande varor", s.remove_at("floor", 42, 30, false) == null and s.store.plat == before + 830 and s.world.at(41, 29) == null)
	s = Demo.warehouse()
	hub = s.world.at(41, 29)
	var remote = s.world.at(-170, 52)
	check("utpostens centrallager täcks av ett uppkopplat fältrelä", s.relay_covering(-170, 52) != null)
	check("nätspel kan sätta ett målsaldo över 400 i ett centrallager", Game.valid_cmd(cmd("set_terminal", [41, 29, "stal", 900, 600], s.player)) and Game.valid_cmd(cmd("hub_name", [41, 29, "Bergvik"], s.player)))
	var a_dest = s.world.at(46, 33)
	var b_dest = s.world.at(37, 33)
	check("tre egna saldon, kartan summerar även utposten", s.depots().filter(func(d): return d.has("hub")).size() == 3 and remote.inv.aluminium == 240 and not hub.inv.has("aluminium") and s.stock_totals().aluminium == 240)
	check("bäraren lossar i centrallager och banden delar upp blandad last", hub.inv.stal > 40 and hub.inv.trad > 100 and a_dest.inv.keys() == ["motor"] and b_dest.inv.keys() == ["plat"])
	var copy = Game.from_bytes(s.to_bytes())
	var c := cmd("hub_output", [41, 29, 0, "off", 0], s.player)
	check("portval och pågående utmatning återskapas på gästens dator", Game.valid_cmd(c) and s.exec_cmd(c) == null and copy.exec_cmd(c) == null and s.checksum() == copy.checksum())
	var motors: int = hub.inv.motor
	var plates: int = hub.inv.plat
	ticks(s, 120)
	ticks(copy, 120)
	check("stängd A stoppar bara motorerna, B matar 30 plåt/min", hub.inv.motor == motors and hub.inv.plat == plates - 3 and s.checksum() == copy.checksum())
	var saved = Game.from_text(s.to_text())
	var reloaded = saved.world.at(42, 30)
	check("lager, nummer, terminal och båda utgångarna följer med sparningen", reloaded.hub == 1 and reloaded.inv == hub.inv and reloaded.lanes == hub.lanes and reloaded.terminal.goal == 600 and saved.world.at(-170, 52).get("title", "") == "Västberget")
	check("ett vanligt lager kan inte få två band eller mål över 400", s.hub_output(46, 33, 1, "", 0) != null and s.set_terminal(46, 33, "plat", 600, 0) != null)
	s.buy_robot(40, 32)
	s.lager_want(37, 33, "kretskort", 8)
	ticks(s, 480)
	check("en ledig lärling kan hämta varor ur ett centrallager", int(b_dest.inv.get("kretskort", 0)) == 8 and int(hub.inv.kretskort) == 50, [s.robots, b_dest.inv])

## Från motororderns startutrustning till ett nät med vindskugga och dygn.
func _factory_start_tests() -> void:
	const Hud = preload("res://scripts/hud.gd")
	print("Lägsta saldo, byggpaus och motorplan")
	var s = Game.new_game()
	s.phase = "floor"
	s.player = Vector2(30.5, 31.5)
	s.store = {}
	var d := Grid.make_sink(30, 30, 1, "depot")
	d.inv = {"plat":20}
	s.world.add(d)
	var out := Grid.make_belt(31, 30, 1)
	s.world.add(out)
	check("äldre lager har inga gränser", s.have("plat") == 20 and s.haul_spare(d, "plat") == 20)
	check("lägsta saldo valideras även i nätspel", Game.valid_cmd(cmd("lager_minimum", [30,30,"plat",20], s.player))
		and not Game.valid_cmd(cmd("lager_minimum", [30,30,"plat",-1], s.player)) and s.lager_minimum(30,30,"plat",401) != null)
	s.lager_minimum(30,30,"plat",20)
	s.world.tick(s)
	check("20 av 20 skyddas mot band, byggare, inköp, forskning och transporter", out.item == null
		and s.have("plat") == 0 and s.research_stock("plat") == 0 and s.haul_spare(d, "plat") == 0
		and s._short_in_storage({"plat":1}) == {"plat":1} and s._depot_with(s.player, {"plat":1}) == null)
	var other := Grid.make_sink(38, 32, 1, "depot")
	other.inv = {"plat":5, "trad":7}
	s.world.add(other)
	var need := {"plat":8, "trad":6}
	var short := need.duplicate()
	check("byggaren räknar flera material utan att ta reserverad plåt", is_same(s._depot_with(s.player, need, short), other) and short == {"plat":3})
	d.inv.plat = 23
	short = need.duplicate()
	check("byggaren väljer närmaste delleverans och räknar med resten längre bort", is_same(s._depot_with(s.player, need, short), d) and short.is_empty())
	d.inv.plat = 20
	s.world.remove(other.id)
	var request := {"x":32, "y":33, "inv":{}, "want":{"plat":1}}
	var waiting: Dictionary = s.haul_status(request, "plat")
	check("behovet pekar ut lagret vars saldo är skyddat", waiting.why == "minimum" and Hud.haul_status_text(waiting).contains("(30, 30)"))
	d.inv.plat = 21
	d.terminal = {"item":"plat","reserve":12,"goal":0}
	d.want = {"plat":15}
	check("av 21 får en lämna, gränser läggs inte ihop", s.haul_spare(d, "plat") == 1 and s.have("plat") == 1)
	var cargo := {}
	s.load_cargo(d, cargo, "plat", 10, 4, "Distribution")
	s.world.tick(s)
	check("band och två transporter tar tillsammans en", s.load_cargo(d, cargo, "plat", 20, 4, "Pack van") == 0
		and cargo == {"plat":1} and out.item == null and d.inv.plat == 20 and d.last_draw.plat == "Distribution")
	d.inv.trad = 1
	s.world.tick(s)
	check("skyddad plåt blockerar inte tråd på blandat band", out.item == "trad" and d.last_draw.trad == "Belt")
	d.inv.plat = 21
	s.pay({"plat":1})
	s = Game.from_text(s.to_text())
	d = s.world.at(30,30)
	check("lägsta saldo och senaste uttag följer med sparningen", d.minimum.plat == 20 and d.last_draw.plat == "Purchase" and s.have("plat") == 0)
	check("spelaren kan själv ta skyddade varor och stänga av skyddet", s.lager_take(30,30,"plat",1) == null
		and d.inv.plat == 19 and Grid.stock_free(d,"plat") == 0 and s.lager_minimum(30,30,"plat",0) == null and Grid.stock_free(d,"plat") == 19)
	var hub := Grid.make_sink(29,34,1,"depot")
	hub.merge({"inv":{"plat":21},"hub":1,"lanes":[{"item":"plat","per_min":45,"cooldown":0},{"item":"","per_min":45,"cooldown":0}]})
	hub.w = 2
	hub.h = 2
	s.world.add(hub)
	for y in [34,35]:
		s.world.add(Grid.make_belt(31,y,1))
	s.lager_minimum(29,34,"plat",20)
	s.world.tick(s)
	check("centrallagrets två portar delar skyddat saldo och bara den första startar sin klocka",
		hub.inv.plat == 20 and hub.lanes[0].cooldown > 0 and hub.lanes[1].cooldown == 0 and s.world.at(31,35).item == null)
	s = Demo.build("lagarbete")
	var steps: Array = s.chores[0].steps.duplicate(true)
	s.assign_chore(1, "")
	check("även pausad lärling räknas vid ny demonstration", s.chore_users("s1") == 2 and s.chore_members("s1") == [1,2,3])
	s.scrap_robot(2)
	s.scrap_robot(3)
	s.world.at(27,14).inv = {"plat":21}
	s.lager_minimum(27,14,"plat",20)
	var site = s.place_site({"kind":"belt"}, 27,16,1)
	ticks(s,400)
	check("sista utföraren bygger från lagret medan sysslan är pausad", site == null and s.sites.is_empty()
		and s.world.at(27,16) != null and s.world.at(27,14).inv.plat == 20 and s.chore_users("s1") == 0, [site, s.robots])
	s = Game.from_bytes(Game.from_text(s.to_text()).to_bytes())
	check("samma runda kan återupptas efter sparning och nätladdning", s.forget_chore("s1") != null
		and s.assign_chore(1,s.robots[0].paused_chore) == null and not s.robots[0].has("paused_chore") and s.chore_by_id("s1").steps == steps)
	var ore_left: int = s.ore_left(25,11)
	ticks(s,400)
	check("lärlingen bryter metall på nytt utan demonstration", s.ore_left(25,11) < ore_left)
	s = Demo.floor_phase()
	var plan = preload("res://scripts/motor_plan.gd").new()
	var data: Dictionary = plan.sample(s)
	s.record_first_output(s.bench.grid, {}, {"inputs":[]}, "motor")
	s.record_first_output(s.world, {}, {"inputs":[{"item":"motor"}]}, "motor")
	check("prov och vidarebefordran ger ingen första tillverkad motor", not s.first_steps.has("motor"))
	check("motorplanen räknar på den egna ritningen", data.copies == 4 and is_equal_approx(data.rate,12.0) and is_equal_approx(data.capacity,24.0), data)
	ticks(s, B.TICKS_PER_MIN + B.TPS)
	data = plan.sample(s)
	check("tillverkning och kaj avläses separat", data.made > 0 and data.delivered == int(s.flow_rate("motor")) and data.delivered > 0 and s.first_motor_docked, data)
	check("två produktionslinjer ger en enda första motor", s.events.filter(func(ev): return ev.kind == "first_motor").size() == 1)
	s = Game.from_text(s.to_text())
	var count: int = s.messages.size()
	s.on_deliver(s.world.at(B.DELIVERY.position.x, B.DELIVERY.position.y), "motor")
	check("första motorhälsningen upprepas inte vid laddning", s.first_motor_docked and s.messages.size() == count)
	var batch := Grid.make_sink(22,32,1,"depot")
	batch.inv = {"motor":150}
	s.world.add(batch)
	s.lager_minimum(22,32,"motor",20)
	check("motorplanens buffert räknar bara frisläppta motorer", plan.sample(s).stock == 130)
	var second := Grid.make_sink(23,32,1,"depot")
	second.inv = {"motor":8}
	s.world.add(second)
	var split := plan.sample(s)
	split.delivered = 0
	check("flera lager räcker tillsammans men ska samlas före kajen", split.stock == 130 and split.combined == 138 and plan.advice(split).contains("Samla"))
	var state: Dictionary = data.duplicate()
	state.problem = "starve"
	state.material = "koppar"
	check("motortipset säger vilken vara som saknas", plan.advice(state).contains("koppar") and not plan.advice(state).contains("138"))
	state.problem = "noel"
	check("strömbrist går före fler motorlinjer", plan.advice(state).contains("elstolpen"))
	state.problem = "block"
	check("ett stopp leder till utporten", plan.advice(state).contains("utgången"))
	state.problem = ""
	check("under målet föreslås ett riskfritt prov", plan.advice(state).contains("sandlådan"))
	state.capacity = 48.0
	check("tillräcklig kapacitet ger råd om matningen", plan.advice(state).contains("material"))
	state.made = 12
	state.capacity = 12
	state.delivered = 0
	state.stock = 54
	check("motorrådet visar hur långt bufferten räcker", plan.advice(state).contains("54/138") and plan.advice(state).contains("45/min"))
	state.stock = plan.BUFFER
	check("färdigt lager ger hjälp att ansluta till kajen", plan.advice(state).contains("45/min"))
	state.delivered = 45
	check("rätt takt går före ändringar i fabriken", plan.advice(state) == B.t("The dock is on pace. Keep this line running until the timer finishes."))

func _garage_power_tests() -> void:
	var s = Game.new_game()
	s.phase = "floor"
	s.unlocks.append("floor")
	s.order_idx = 3
	var drill := Grid.make_drill(25, 10, 0, "metall")
	var alone := Grid.make_drill(-14, 11, 0, "metall")
	s.world.add(drill)
	s.world.add(alone)
	s._tick_power()
	check("garaget behöver en ledning", s.garage_net < 0 and drill.pw == 0 and s.power_nets.is_empty())
	var near := Grid.make_power("pole", 23, 12)
	var west := Grid.make_power("pole", 1, 13)
	s.world.add(near)
	s.world.add(west)
	s._tick_power()
	check("två ledningar delar på samma garage, inte två gånger effekten", s.power_nets.size() == 1 and
		near.net == west.net and s.garage_net == near.net and drill.pw == 1 and alone.pw == 0 and s.power_summary().supply == 240)
	check("förhandsvisning och nät har samma räckvidd", s.reaches_garage(near) and not s.reaches_garage(Grid.make_power("pole",24,12)))
	for point in [Vector2i(20,18), Vector2i(26,31), Vector2i(25,21), Vector2i(27,26)]:
		s.world.add(Grid.make_power("pole" if point.x in [25,27] else "vind",point.x,point.y))
	s._tick_power()
	check("garage och två fria vindlägen ger 320 kW utan bränsle", s.power_summary().supply == 320 and s.power_nets.size() == 1)
	var loaded = Game.from_text(s.to_text())
	loaded._tick_power()
	check("garagets anslutning byggs om en gång vid laddning", loaded.power_summary().supply == 320 and loaded.world.entities.size() == s.world.entities.size())
	s = Game.new_game()
	s.phase = "floor"
	s.unlocks.append("floor")
	s.order_idx = 3
	var p := Grid.make_power("pole", 27, 8)
	s.world.add(p)
	drill = Grid.make_drill(25, 8, 0, "metall")
	s.world.add(drill)
	s._tick_power()
	var help := Advisor.suggest(s,"floor")
	check("nät utan garage får tips om anslutning före bandbro", help.action == "Show workshop" and help.text.contains("20 kW") and help.text.contains("240 kW"),help)
	s.world.add(Grid.make_power("pole", 22, 8))
	s._tick_power()
	for dy in 2:
		for dx in 2:
			var c := Vector2i(25 + dx, 8 + dy)
			if c in s.ore_cap:
				s.ore_used[c] = s.ore_cap[c] - (1 if dx == 1 and dy == 1 else 0)
	drill.prog = Grid.drill_period(drill) - 1
	s.tick()
	s.tick()
	help = Advisor.suggest(s, "floor")
	check("sista malmen finns kvar i utloppet och uttömd borr slutar dra el", drill.out == 1 and drill.get("empty",false) and s.power_summary().demand == 0 and s.power_summary().dark == 0)
	check("rådet kan visa rätt borr trots annan forskning", help.action == "Show drill" and help.focus.id == drill.id and help.text.contains("metall"),help)
	ticks(s, 31 * B.TPS)
	check("en gammal borrvarning ger plats åt nästa råd men finns kvar bland stoppen", Advisor.suggest(s,"floor").action != "Show drill" and s.troubles().any(func(t): return t.kind == "empty" and t.id == drill.id))
	var old := s.to_dict()
	for e in old.world.entities:
		if e.kind == "drill":
			e.erase("empty")
	loaded = Game.from_dict(old)
	check("tom borr syns vid laddning även utan el", loaded.world.at(25,8).get("empty",false) and loaded.troubles()[0].kind == "empty")
	s = Game.new_game()
	s.phase = "floor"
	s.order_idx = 3
	s.unlocks.append("floor")
	s.world.add(Grid.make_power("pole", 78, 16))
	for x in 4:
		for y in 3:
			s.world.add(Grid.make_drill(74+x*2, 17+y*2, 0, "metall"))
	s.world.add(Grid.make_power("pole", 78, 23))
	s.world.add(Grid.make_power("pole", 73, 20))
	s.world.add(Grid.make_power("pole", 82, 20))
	s._tick_power()
	help = Advisor.suggest(s,"floor")
	check("ett underskott på 240 kW ger förslag om vindkraft och tre pannor", help.target == "vind" and help.text.contains("240 kW") and help.text.contains("3 vedpannor"), help)

func _dock_filter_tests() -> void:
	var s = Game.new_game()
	s.phase = "floor"
	s.unlocks.append_array(["floor", "kol", "frostviken"])
	s.order_idx = 3
	var p := B.DELIVERY.position
	var dock = s.world.at(p.x,p.y)
	check("kajen vägrar gods utan order från början", not s.world.offer(s,p.x,p.y,"plat",1) and not dock.counts.has("plat"))
	check("inget gammalt kommando kan öppna kajen för allt", not Game.valid_cmd({"op":"set_dock_orders_only","a":[false],"pos":s.player,"car":false}))
	check("huvudkund och båda sidokunder får varor", s.world.offer(s,p.x,p.y,"motor",1) and s.world.offer(s,p.x,p.y,"is",1)
		and s.world.offer(s,p.x,p.y,"stal",1) and s.ice_count == 1 and s.side_count == 1)
	s.side_count = 19
	check("sista enheten räknas exakt en gång före orderbytet", s.world.offer(s,p.x,p.y,"stal",1) and not s.world.offer(s,p.x,p.y,"stal",1) and s.side_count == 20)
	s._complete_side_order()
	var belt := Grid.make_belt(p.x - 1, p.y, 1)
	s.world.add(belt)
	belt.item = "kretskort"
	ticks(s, 30)
	check("inget tappas eller bokförs när bandet stoppas", belt.item == "kretskort" and not dock.counts.has("kretskort") and not s.flow_cur.has("kretskort"))
	var legacy := s.to_dict()
	legacy.dock_orders_only = false
	s = Game.from_dict(legacy)
	ticks(s,30)
	check("äldre fabriker behåller också kön", s.world.at(p.x-1,p.y).item == "kretskort" and not s.world.offer(s,p.x,p.y,"plat",1))
	check("stoppet gäller inte lager eller arbetsbänken", not s.dock_blocks(Grid.make_sink(3,3,1,"depot"),"plat") and not s.dock_blocks(Grid.make_sink(1,1,1,"store","bench"),"plat"))
	s._complete_order()
	ticks(s,30)
	check("bandet går igen när kort efterfrågas, motorer väntar", s.world.at(p.x-1,p.y).item == null and s.world.at(p.x,p.y).counts.get("kretskort",0) == 1 and not s.dock_wants("motor"))
	s.order_idx = B.ORDERS.size() - 1
	for it in B.EXPEDITION:
		for i in s.payload_goal(it):
			s.world.offer(s,p.x,p.y,it,1)
		check("landarens last före överskott "+it, s.received(it) == s.payload_goal(it))
	check("bara aktuell sidokund får överskott av is", s.dock_wants("is") and not s.dock_wants("drivcell") and not s.dock_wants("kraftmodul"))
	s.ice_idx = B.ICE_ORDERS.size()
	check("efter sista beställningen stannar alla tre varorna", B.EXPEDITION.keys().all(func(it): return not s.world.offer(s,p.x,p.y,it,1)))
	s.order_idx = 6
	s.flow_buckets.clear()
	s.flow_cur.clear()
	check("bara en landare tas emot även med två samtidiga leveranser", s.world.offer(s,p.x,p.y,"manlandare",1) and not s.world.offer(s,p.x,p.y+1,"manlandare",1))
	var line = s.world.at(p.x-1,p.y)
	check("nästa månlandare går ut på matningsbandet", s.world.offer(s,p.x-1,p.y,"manlandare",1))
	ticks(s, 55 * B.TPS)
	check("nästa månlandare står kvar under den första minuten", line.item == "manlandare" and s.flow_hold > 0)
	ticks(s, 6 * B.TPS)
	check("bandet går igen utan att takten bryts", line.item == null and s.flow_hold >= 60 * B.TPS and s.flow_rate("manlandare") == 1, [line, s.flow_hold, s.flow_rate("manlandare")])

func _energy_tests() -> void:
	print("Vindkraft och solenergi")
	var turbine := {"kind": "power", "ptype": "vind"}
	var pole := {"kind": "power", "ptype": "pole"}
	var s = Game.new_game()
	s.order_idx = 2
	s._complete_order()
	s.phase = "floor"
	s.player = Vector2(28.5, 32.5)
	s.store = {}
	check("motorordern ger två snurror, fem stolpar och fri tillgång till vedpannan",
		s.power_kit == {"vind": 2, "pole": 5} and s.tool_unlocked({"kind":"power", "ptype":"vedpanna"})
		and not s.research_is_done("vind") and s.tool_cost(turbine).is_empty())
	check("första snurran går på tom ryggsäck", s.build("floor", turbine, 24, 34, 0) == null)
	check("nekad placering drar ingen snurra", s.build("floor", turbine, 24, 34, 0) != null and s.starter_count(turbine) == 1)
	s.unlocks.append("robot")
	check("lärlingens plats reserverar sista snurran utan material", s.place_site(turbine, 32, 34, 0) == null and s.sites_missing().is_empty() and not s.tool_unlocked(turbine))
	s = Game.from_bytes(s.to_bytes())
	s.remove_site(32, 34)
	check("avbokning även efter nätladdning ger tillbaka snurran", s.starter_count(turbine) == 1)
	s.place_site(turbine, 32, 34, 0)
	check("handbygge använder platsens reservation", s.build_site(32, 34) == null and s.sites.is_empty() and s.starter_count(turbine) == 0)
	s._tick_power()
	check("två verk åtta rutor isär ger 80 kW och en tredje kräver forskning",
		s.power_summary().supply == 80 and s.build("floor", turbine, 28, 34, 0) == s.tool_lock_reason(turbine))
	s = Game.from_text(s.to_text())
	check("rivning efter sparning ger ett flyttbart verk och inga material",
		s.remove_at("floor", 32, 34) == null and s.starter_count(turbine) == 1 and s.store.is_empty())
	var near: Dictionary = s.wind.preview(s, Vector2i(28, 34))
	check("förhandsvisningen räknar förlusten på båda tornen", near.kw == 20 and near.loss == 20 and near.others == 20)
	s.build("floor", turbine, 28, 34, 0)
	s._tick_power()
	check("den verkliga effekten stämmer efter flytt", s.power_summary().supply == 40 and s.wind.output(s.world.at(24, 34)) == 20)
	s.store = B.ROBOT_COST.duplicate()
	s.buy_robot(27, 31)
	s.place_site(pole, 31, 35, 0)
	ticks(s, 800)
	check("lärlingen kan resa en startstolpe utan lager", s.sites.is_empty() and s.world.at(31, 35) != null and s.starter_count(pole) == 4)
	s.remove_at("floor", 31, 35)
	check("stolparna kan flyttas utan att ge tråd", s.starter_count(pole) == 5 and s.store.get("trad", 0) == 0)
	s.start_research("vind")
	ticks(s, 200)
	check("forskningen behöver leveranser till verkstaden", not s.tool_unlocked(turbine) and s.research_waiting())
	s.player = B.PLAYER_START
	s.store = B.research_def("vind").cost.duplicate()
	s.deliver_research("vind")
	ticks(s, 260)
	check("forskat vindkraft öppnar fler snurror till ordinarie kostnad", s.research_is_done("vind") and s.tool_unlocked(turbine) and s.tool_cost(turbine) == B.POWER.vind.cost)
	check("skog, strand och berg ger olika effekt på byggbar mark", s.wind.preview(s, Vector2i(-506, -175)).kw == 10
		and s.wind.preview(s, Vector2i(-506, -173)).kw == 45 and s.wind.preview(s, Vector2i(-524, -175)).kw == 50)
	var yard = Demo.build("energi")
	check("demot har full solel och en startturbin kvar", yard.power_summary().supply == 140 and yard.power_summary().dark == 0 and yard.starter_count(turbine) == 1)
	yard.tick_n = 9000
	yard._tick_power()
	check("i natt saknas 20 kW även med vedpanna", yard.power_summary().short_kw == 20 and yard.world.at(43, 15).lit)
	yard.build("floor", turbine, 33, 14, 0)
	yard._tick_power()
	check("andra snurran löser demots nattbrist", yard.power_summary().short_kw == 0 and yard.power_summary().supply == 160)
	var legacy = Game.new_game()
	legacy.unlocks.append("floor")
	for x in [24, 26]:
		legacy.world.add(Grid.make_power("vind", x, 34))
	legacy.world.add(Grid.make_power("sol", 29, 34))
	var old: Dictionary = legacy.to_dict()
	old.erase("power_kit")
	s = Game.from_dict(old)
	s.tick_n = 9000
	s._tick_power()
	check("gammal sparning behåller både tätt placerade verk och nattens solenergi", s.research_is_done("vind") and s.power_summary().supply == 180)
	s = Game.from_bytes(s.to_bytes())
	s._tick_power()
	check("gammalt köp överlever ny sparning och ger endast sin ursprungliga kostnad vid rivning",
		s.power_summary().supply == 180 and s.remove_at("floor", 24, 34, false) == null and s.store == {"plat": 2, "motor": 4, "trad": 10})
	var clock = Game.Energy
	check("tolv minuters dygn med gryning, dag, skymning och natt", clock.DAY_TICKS == 720 * B.TPS
		and clock.solar_kw(0) == 100 and clock.solar_kw(7056) == 50 and clock.solar_kw(7776) == 0
		and clock.solar_kw(12096) == 0 and clock.solar_kw(12816) == 50 and clock.solar_kw(14400) == 100)
	s = Game.new_game()
	s.unlocks.append("floor")
	var boiler := Grid.make_power("vedpanna", 28, 34)
	var bank := Grid.make_power("batteribank", 31, 34)
	boiler.wood = 2
	bank.fuel = 1
	var drill := Grid.make_drill(25, 32, 0, "metall")
	for e in [Grid.make_power("sol", 25, 34), boiler, bank, drill]:
		s.world.add(e)
	s._tick_power()
	check("solen sparar både ved och batterier", drill.pw == 1 and boiler.wood == 2 and bank.fuel == 1 and s.power_summary().supply == 100)
	var rev: int = s.power_rev
	s.tick_n = 9000
	s._tick_power()
	check("vedpannan tar vid efter solnedgången utan att bygga om nätet", boiler.lit and boiler.wood == 1 and bank.fuel == 1 and drill.pw == 1 and s.power_rev == rev)
	var left: float = boiler.burn
	s.tick_n = 14400
	s._tick_power()
	check("dagsljus pausar också påbörjad ved", not boiler.lit and boiler.burn == left)
	s.world.remove(boiler.id)
	s.tick_n = 9000
	s._tick_power()
	check("batteribanken täcker natten när vedpannan saknas", bank.lit and bank.fuel == 0 and drill.pw == 1)
	s.world.remove(bank.id)
	s._tick_power()
	check("utan reserver syns underskottet", s.power_summary().short_kw == 20 and drill.pw == 0)
	for x in [21, 23, 27]:
		s.world.add(Grid.make_drill(x, 32, 0, "metall"))
	check("ett tätt industriområde sänker grundvinden", s.wind.preview(s, Vector2i(25, 35)).base == 15)

func _meter_tests() -> void:
	var s = Game.new_game()
	s.unlocks.append("floor")
	var w := Grid.make_power("vind", 30, 6)
	var d := Grid.make_drill(26, 8, 1, "metall")
	var alone := Grid.make_drill(55, 10, 0, "metall")
	for e in [w, d, alone]:
		s.world.add(e)
	ticks(s, B.TPS)
	var meter = s.power_meter
	var now: Dictionary = meter.read(s)
	check("elöversikten skiljer behov och förbrukning även vid överskott", now[""] == Vector3(20,40,40) and now.drill == Vector3(20,40,0) and now["source/vind"].z == 40 and meter.counts.drill == 2, now)
	s._empty_drill(d)
	s._tick_power()
	for i in 60:
		meter.sample(s)
	check("tömd borr slutar dra el och försvinner ur antal", meter.counts.drill == 1 and meter.trace("drill",60).average == Vector3(0,20,0))
	var backup = Game.from_text(s.to_text())
	check("historik och tillgång följer med sparningen", backup.power_meter.trace("",300).points[0] == Vector3(20,40,40) and backup.power_meter.trace("source/vind",0).average.z == 40)
	var old: Dictionary = s.to_dict()
	old.erase("power_meter")
	check("äldre sparningar börjar mäta vid laddning", Game.from_dict(old).power_meter.seconds == 0)
	var disk: Dictionary = s.snapshot(true)
	var saved_text: String = s.to_text()
	for i in 604:
		meter.sample(s)
	check("autosparad elhistorik står still när nya mätningar slås ihop", var_to_str(disk) == saved_text)
	var all: Dictionary = meter.trace("",0)
	check("hela mätningen viktas efter tid även med påbörjat intervall", all.span == 665 and all.points.size() <= 120 and is_equal_approx(all.energy.x, 20.0/3600.0) and is_equal_approx(all.average.y, 20.0+20.0/665))
	check("de senaste tio minuterna behåller sekundupplösning", meter.trace("",600).points.size() == 600 and meter.trace("drill",600).average.x == 0)
	s = Demo.probe_line()
	now = s.power_meter.read(s)
	check("varje containerritning kan följas separat", now.has("copy/" + s.world.at(42,16).module_id) and now[""].y == s.power_summary().demand + s.power_summary().dark_kw, now)

func _power_tests() -> void:
	print("el")
	var s = Game.new_game()
	s.store = {"plat": 500, "trad": 500, "motor": 50, "stal": 50, "kol": 30}
	s.unlocks.append("drill")
	check("el är låst före förseglingen", s.build("floor", {"kind": "power", "ptype": "vind"}, 30, 6, 0, false) != null)
	check("borren ställs på malm", s.build("floor", {"kind": "drill"}, 26, 8, 1, false) == null)
	var d1 = s.world.at(26, 8)
	var p0: int = d1.prog
	ticks(s, 10)
	check("före förseglingen går borren utan el", d1.prog - p0 == 10 and not s.power_required(), d1.prog - p0)
	s.unlocks.append_array(["floor", "vind"])
	p0 = d1.prog
	ticks(s, 10)
	check("efter förseglingen står borren still utan el", d1.prog == p0 and d1.pw == 0.0 and s.power_nets.is_empty() and s.power_summary().dark == 1, d1.prog - p0)
	var plat0: int = s.store.plat
	check("vindsnurran byggs i världen och kostar varor", s.build("floor", {"kind": "power", "ptype": "vind"}, 30, 6, 0, false) == null and s.store.plat == plat0 - 12 and s.store.motor == 44)
	check("kraftverk går inte att ställa på bänken", s.build("bench", {"kind": "power", "ptype": "vind"}, 1, 1, 0, false) != null)
	s.tick()
	check("en borr inom tre rutor från snurran får el", d1.pw == 1.0 and s.power_nets.size() == 1 and s.power_nets[0].demand == 20.0 and s.power_nets[0].supply == 40.0 and s.power_summary().dark == 0, s.power_nets)
	p0 = d1.prog
	ticks(s, 10)
	check("med full el går borren i full fart", d1.prog - p0 == 10, d1.prog - p0)
	# en borr längre bort nås inte förrän en stolpe står emellan
	check("andra borren", s.build("floor", {"kind": "drill"}, 26, 12, 1, false) == null)
	var d2 = s.world.at(26, 12)
	s.tick()
	check("en borr utom räckhåll får ingen el", d2.pw == 0.0)
	check("stolpen byggs", s.build("floor", {"kind": "power", "ptype": "pole"}, 29, 12, 0, false) == null)
	s.tick()
	check("stolpen hänger ihop med snurran och försörjer borren", d2.pw == 1.0 and s.power_nets.size() == 1 and s.power_nets[0].nodes.size() == 2, s.power_nets.size())
	check("tredje borren", s.build("floor", {"kind": "drill"}, 28, 10, 1, false) == null)
	s.tick()
	check("räcker elen inte delas den lika: 40 av 60 kW", absf(d1.pw - 40.0 / 60.0) < 0.001 and absf(s.power_nets[0].sat - 2.0 / 3.0) < 0.001, d1.pw)
	d1.out = 0
	d1.prog = 0
	p0 = 0
	ticks(s, 30)
	check("med två tredjedelar av elen går borren två tredjedelar så fort", d1.prog + d1.out * Grid.drill_ticks >= 19 and d1.prog + d1.out * Grid.drill_ticks <= 21, d1.prog)
	# kolkraftverket
	check("kolkraftverket måste forskas fram", s.build("floor", {"kind": "power", "ptype": "kolkraft"}, 31, 11, 0, false) != null)
	s.unlocks.append("kolkraft")
	check("kolkraftverket byggs", s.build("floor", {"kind": "power", "ptype": "kolkraft"}, 31, 11, 0, false) == null)
	var kk = s.world.at(31, 11)
	s.tick()
	check("utan kol ger kraftverket ingenting", not kk.lit and s.power_nets[0].supply == 40.0)
	s.player = Vector2(30.5, 13.5)
	check("kol läggs i för hand ur ryggsäcken", s.load_coal(31, 11) == null and kk.fuel == 10 and s.store.kol == 20)
	s.tick()
	check("med kol tänds verket och elen räcker", kk.lit and kk.fuel == 9 and s.power_nets[0].supply == 280.0 and d1.pw == 1.0)
	ticks(s, 1200)
	check("verket drar lite kol när lasten är liten", kk.fuel >= 7 and kk.fuel < 9, kk.fuel)
	check("kol tas emot från band", s.world.offer(s, 31, 11, "kol", 1) and not s.world.offer(s, 31, 11, "metall", 1))
	check("en stolpe tar inte emot kol", not s.world.offer(s, 29, 12, "kol", 1))
	var n_plat: int = s.store.plat
	check("snurran rivs och varorna kommer tillbaka", s.remove_at("floor", 30, 6, false) == null and s.store.plat == n_plat + 12)
	s.tick()
	check("utan snurran bär kolkraftverket nätet", s.power_nets[0].supply == 240.0 and d1.pw == 1.0 and d2.pw == 1.0, [d1.pw, d2.pw])
	var s2 = Game.from_bytes(s.to_bytes())
	s2.tick()
	check("elnätet byggs upp igen efter laddning", s2 != null and s2.power_nets.size() == 1 and s2.world.at(26, 12).pw == 1.0 and s2.world.at(31, 11).fuel == s.world.at(31, 11).fuel)
	s.remove_at("floor", 29, 12, false)
	s.tick()
	check("utan stolpen når kraftverket bara borren intill", d1.pw == 0.0 and d2.pw == 0.0 and s.power_nets[0].cons.size() == 1 and s.power_links.size() == 1, [d1.pw, d2.pw])
	kk.fuel = 0
	kk.burn = 0.0
	ticks(s, 2)
	check("när kolet tar slut slocknar verket och nätet står still", not kk.lit and s.power_nets[0].sat == 0.0 and s.world.at(28, 10).pw == 0.0)
	# ved som bränsle
	s.store["kol"] = 0
	check("utan kol och ved går det inte att elda", s.load_coal(31, 11) == "Ryggsäcken har varken kol eller ved.")
	s.store["ved"] = 30
	check("utan kol läggs ved i för hand", s.load_coal(31, 11) == null and int(kk.get("wood", 0)) == 20 and s.store.ved == 10, [kk.get("wood", 0), s.store.ved])
	ticks(s, 2)
	check("veden tänder verket", kk.lit and int(kk.wood) == 19 and s.world.at(28, 10).pw == 1.0, [kk.lit, kk.wood])
	kk.fuel = 5
	ticks(s, 1500)
	check("veden eldas före kolet, och räcker kortare", kk.fuel == 5 and int(kk.wood) < 19 and int(kk.wood) >= 14, [kk.fuel, kk.wood])
	check("ved tas emot från band", s.world.offer(s, 31, 11, "ved", 1) and int(kk.wood) >= 15)
	# vedpannan: finns från det att golvet öppnas, och eldas bara med ved
	kk.wood = 0
	kk.fuel = 0
	kk.burn = 0.0
	s.store["plat"] = 50
	s.store["trad"] = 50
	s.store["kol"] = 10
	check("vedpannan behöver ingen forskning", s.tool_unlocked({"kind": "power", "ptype": "vedpanna"}) and s.build("floor", {"kind": "power", "ptype": "vedpanna"}, 26, 14, 0, false) == null, s.build("floor", {"kind": "power", "ptype": "vedpanna"}, 26, 14, 0, false))
	var vp = s.world.at(26, 14)
	s.player = Vector2(27.0, 16.5)
	s.store["ved"] = 0
	check("vedpannan tar inte kol", vp != null and s.load_coal(26, 14) != null and int(vp.fuel) == 0 and s.store.kol == 10 and not s.world.offer(s, 26, 14, "kol", 1))
	s.store["ved"] = 50
	check("ved läggs i pannan för hand, upp till 30", s.load_coal(26, 14) == null and int(vp.wood) == 20 and s.load_coal(26, 14) == null and int(vp.wood) == 30 and s.store.ved == 20 and s.load_coal(26, 14) == "Pannan är full.", [vp.get("wood", 0), s.store.ved])
	ticks(s, 2)
	var vnet = s.power_nets[int(vp.net)]
	check("pannan tänds och ger 80 kW", vp.lit and int(vp.wood) == 29 and vnet.supply == 80.0 and vnet.demand > 0.0, [vp.lit, vp.wood, vnet.supply, vnet.demand])
	var w0: int = int(vp.wood)
	ticks(s, 2000)
	var used: int = w0 - int(vp.wood)
	check("pannan drar ved efter lasten", used >= 1 and used <= ceili(2000.0 / 200.0 * maxf(0.1, vnet.demand / 80.0)) + 1, [used, vnet.demand])
	check("ved tas emot från band", s.world.offer(s, 26, 14, "ved", 1))
	var s3 = Game.from_bytes(s.to_bytes())
	check("veden i pannan följer med i sparningen", s3 != null and int(s3.world.at(26, 14).wood) == int(vp.wood))
	check("veden i verket följer med i sparningen", s3 != null and int(s3.world.at(31, 11).wood) == int(kk.wood))
	# containrar
	s = Demo.floor_phase(false)
	var inst = null
	for e in s.world.entities:
		if e.kind == "instance":
			inst = e
	check("demot har en container", inst != null)
	if inst != null:
		ticks(s, 5)
		check("en container utan el står still", inst.flow.status == "noel" and inst.pw == 0.0, inst.flow.status)
		Demo.power_all(s)
		ticks(s, 200)
		var machines := 0
		for m in s.get_version(inst.module_id, inst.version).entities:
			if m.kind == "machine":
				machines += 1
		check("en container drar 10 kW per maskin och går med el", machines > 0 and s.power_demand_of(inst) == machines * 10.0 and inst.pw == 1.0 and inst.flow.status != "noel", [machines, inst.pw, inst.flow.status])
		check("alla i demot får el av snurrorna", s.power_summary().dark == 0 and s.power_summary().supply >= s.power_summary().demand, s.power_summary())

## Ett kommando som det ser ut på nätet.
func cmd(op: String, a: Array, pos: Vector2, from := 1, car := false) -> Dictionary:
	return {"op": op, "a": a, "pos": pos, "car": car, "from": from}

func _net_tests() -> void:
	print("nätspel")
	var a = Demo.floor_phase()
	ticks(a, 137)
	a.craft = {"plat": 2}
	var b = Game.from_bytes(a.to_bytes())
	check("en kopia över nätet har samma kontrollsumma", b != null and a.checksum() == b.checksum())
	check("handförädlingens kö följer med över nätet", b.craft.get("plat", 0) == 2)
	var a2 = Demo.build("golv")
	ticks(a2, 53)
	var b2 = Game.from_bytes(a2.to_bytes())
	ticks(a2, 400)
	ticks(b2, 400)
	check("en binär kopia mitt i gången håller takten (text avrundar decimaltalen)", a2.checksum() == b2.checksum())
	# de två spelarna står på olika ställen: det får inte påverka reglerna
	var pa: Vector2 = a.player
	var pb: Vector2 = a.player + Vector2(1.5, 1.0)
	b.player = pb
	a.net_mode = true
	b.net_mode = true
	a.me = 1
	b.me = 2
	a.store = Grid.add_cost(a.store, Grid.add_cost(B.CAR_COST, {"metall": 30}))
	b.store = Grid.add_cost(b.store, Grid.add_cost(B.CAR_COST, {"metall": 30}))
	var f := [] # lediga rutor intill gubbarna
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var fx := int(a.player.x) + dx
			var fy := int(a.player.y) + dy
			if a.world.is_free(fx, fy, 1, 1) and a.ore_at(fx, fy) == null and not a.covers_player(fx, fy, 1, 1) and not b.covers_player(fx, fy, 1, 1):
				f.append(Vector2i(fx, fy))
	var oc := Vector2i.ZERO # en malmruta utan något på
	for c in a.ore:
		if a.ore_left(c.x, c.y) > 0 and a.world.at(c.x, c.y) == null:
			oc = c
			break
	var po := Vector2(oc.x + 0.5, oc.y + 1.5)
	var mid: String = a.library[0].id
	var fr: Vector2i = a.library[0].versions[-1].frame
	var cmds := {
		3: [cmd("build", ["floor", {"kind": "belt"}, f[0].x, f[0].y, 1], pa)],
		4: [cmd("build", ["floor", {"kind": "belt"}, f[1].x, f[1].y, 1], pb, 2),
			cmd("build", ["floor", {"kind": "belt"}, f[1].x, f[1].y, 2], pa)],
		50: [cmd("set_rot", ["floor", f[0].x, f[0].y, 2], pa)],
		90: [cmd("build", ["floor", {"kind": "power", "ptype": "pole"}, f[2].x, f[2].y, 0], pb, 2)],
		200: [cmd("remove_at", ["floor", 38, 12], pb, 2)],
		400: [cmd("build", ["floor", {"kind": "belt"}, 2, 2, 1], pa)],
		410: [cmd("build", ["floor", {"kind": "belt"}, f[3].x, f[3].y, 1], pa, 1, true)], # sitter i bilen
		420: [cmd("mine", [oc], po, 2), cmd("mine", [oc], pa)], # den andra står för långt bort
		430: [cmd("queue_craft", ["plat", 3], pb, 2)],
		440: [cmd("start_research", [B.RESEARCH[0].id], pa)],
		425: [cmd("buy_car", [], pb, 2)],
		600: [cmd("open_module", [mid], pb, 2)],
		610: [cmd("set_frame", [fr.x, fr.y], pa)],
		620: [cmd("rename_module", [mid, "Gemensam linje"], pb, 2)],
		700: [cmd("seal", [""], pa)],
		710: [cmd("reseal", ["fork"], pa)],
		800: [cmd("new_design", [], pb, 2)],
		810: [cmd("reseal", ["update"], pb, 2)], # nekas: inget är öppet
		900: [cmd("stop_research", [], pb, 2)],
	}
	var same := true
	var res := {}
	var first_bad := -1
	var valid := true
	var ore0: int = a.ore_left(oc.x, oc.y)
	var lib0: int = a.library.size()
	var active_at_450 := ""
	for i in 2400:
		for c in cmds.get(i, []):
			if not Game.valid_cmd(c):
				valid = false
			var ra = a.exec_cmd(c)
			var rb = b.exec_cmd(c.duplicate(true))
			if not res.has(i):
				res[i] = []
			res[i].append(ra)
			if var_to_str(ra) != var_to_str(rb):
				same = false
		a.tick()
		b.tick()
		if i == 450:
			active_at_450 = a.research_active
		if i % 40 == 0 and a.checksum() != b.checksum() and first_bad < 0:
			first_bad = i
	check("alla kommandon i testet godkänns av värdens kontroll", valid)
	check("kommandon ger samma svar på båda datorerna", same, res)
	check("två simuleringar med samma kommandon är lika efter 2400 steg", first_bad < 0 and a.checksum() == b.checksum(), first_bad)
	check("bygga och riva: band byggt, dubbelbygget nekat, containern riven, för långt bort nekat, nekat från bilen",
		res[3][0] == null and res[4][0] == null and res[4][1] != null and res[90][0] == null and res[200][0] == null and res[400][0] != null
		and res[410][0] != null and a.world.at(f[0].x, f[0].y).rot == 2 and a.world.at(f[2].x, f[2].y).kind == "power" and a.world.at(38, 12) == null, res)
	check("brytning: ett hackslag tar en malm, och bara för den som står nära", ore0 - a.ore_left(oc.x, oc.y) == 1 and ore0 - b.ore_left(oc.x, oc.y) == 1)
	check("handförädling och forskning går som kommandon", res[430][0] == "" and res[440][0] == "" and active_at_450 == B.RESEARCH[0].id and a.research_active == "")
	check("bilköpet går igenom hos båda, och ingen får en bil av sig själv", res[425][0] == null and a.car == null and b.car == null)
	check("ritbordet är gemensamt: öppna, ändra ramen, döpa om, försegla om som förgrening",
		res[700][0].has("preview") and res[710][0] == null and a.library.size() == lib0 + 1 and b.library.size() == lib0 + 1
		and a.get_module(mid).name == "Gemensam linje" and res[610][0] == null and res[810][0] != null, [res[700], res[710], res[810]])
	check("gubbarna flyttas inte av kommandon", a.player == pa and b.player == pb and not a.in_car)
	a.world.at(f[0].x, f[0].y).rot = 3
	check("kontrollsumman märker en skillnad", a.checksum() != b.checksum())
	# brytning i nätspel: hackan ger ett kommando, inte malm direkt
	var m = Game.new_game()
	var mc := Vector2i.ZERO
	for c in m.ore:
		if m.world.at(c.x, c.y) == null:
			mc = c
			break
	m.player = Vector2(mc.x + 0.5, mc.y + 1.5)
	m.net_mode = true
	m.set_mining(mc)
	ticks(m, m.mine_ticks() + 1)
	var raw: String = m.ore[mc]
	check("brytning i nätspel väntar på kommandot", m.outbox.size() == 1 and m.outbox[0].op == "mine" and int(m.store.get(raw, 0)) == 0)
	var mcmd := cmd(m.outbox[0].op, m.outbox[0].a, m.player)
	check("och hackslaget är ett giltigt kommando som ger malmen", Game.valid_cmd(mcmd) and m.exec_cmd(mcmd) == null and int(m.store.get(raw, 0)) == 1)
	# värdens kontroll av det gästerna skickar
	var bad := [
		{"op": "tick", "a": [], "pos": pa, "car": false},
		{"op": "build", "a": ["floor", {"kind": "machine", "mtype": "finns_inte"}, 1, 1, 0], "pos": pa, "car": false},
		{"op": "build", "a": ["floor", {"kind": "belt"}, 1, 1, 7], "pos": pa, "car": false},
		{"op": "build", "a": ["tak", {"kind": "belt"}, 1, 1, 0], "pos": pa, "car": false},
		{"op": "build", "a": ["floor", {"kind": "belt"}, 1.5, 1, 0], "pos": pa, "car": false},
		{"op": "start_research", "a": ["finns_inte"], "pos": pa, "car": false},
		{"op": "set_recipe", "a": [1, "finns_inte"], "pos": pa, "car": false},
		{"op": "seal", "a": [], "pos": pa, "car": false},
		{"op": "pay", "a": [{"metall": -999}], "pos": pa, "car": false},
		{"op": "mine", "a": [oc], "car": false},
		{"op": "rename_module", "a": ["m1", "x".repeat(200)], "pos": pa, "car": false},
		"build",
	]
	var let_in := 0
	for c in bad:
		if Game.valid_cmd(c):
			let_in += 1
	check("värden släpper inte igenom trasiga kommandon", let_in == 0, let_in)
	# de andra spelarnas lägen sparas hos värden
	var h = Demo.floor_phase()
	h.crew["Kim"] = {"pos": Vector2(20.5, 14.5), "car": {"x": 22.0, "y": 14.0, "dir": 0.5}, "in_car": false}
	var h2 = Game.from_text(h.to_text())
	check("värdens sparning minns var de andra stod och deras bilar", h2 != null and h2.crew.has("Kim") and h2.crew.Kim.pos == Vector2(20.5, 14.5) and h2.crew.Kim.car.x == 22.0)
	var k = Game.new_game()
	k.unlocks.append("bil")
	k.store = Grid.add_cost(k.store, B.CAR_COST)
	var k0: Dictionary = k.store.duplicate()
	var kr = k.exec_cmd(cmd("buy_car", [], k.player, 2))
	var paid := true
	for it in B.CAR_COST:
		if int(k0[it]) - int(k.store[it]) != int(B.CAR_COST[it]):
			paid = false
	check("bilköpet dras ur den gemensamma ryggsäcken, och utan varor nekas det", kr == null and paid and k.car == null and k.exec_cmd(cmd("buy_car", [], k.player, 2)) != null)
	# ensam fungerar bilen som förut
	var solo = Game.new_game()
	solo.unlocks.append("bil")
	solo.store = Grid.add_cost(solo.store, B.CAR_COST)
	check("ensam: bilen byggs direkt", solo.build_car() == null and solo.car != null and solo.build_car() != null)

func _exploration_tests() -> void:
	print("utforskning")
	var s = Game.new_game()
	var chart = s.exploration
	var far := Vector2(-490.5, 147.5)
	var ice := Vector2(-6, -165)
	check("garaget, kajen och de första fälten är kända", chart.known(B.PLAYER_START) and chart.known(Vector2(53, 17)) and chart.known(Vector2(27, 9)) and chart.known(Vector2(28, 26)))
	check("startkartan gömmer avlägsna fält", not chart.known(far) and not chart.known(ice) and chart.fraction() < 0.02 and chart.fits_near(B.PLAYER_START, Vector2i(160,132)))
	var picture := Image.create(22, 16, false, Image.FORMAT_RGBA8)
	var corner := Vector2i(-504, 140)
	picture.fill(Color.RED)
	chart.cover(picture, corner)
	var unknown := picture.get_data()
	picture.fill(Color.WHITE)
	chart.cover(picture, corner)
	check("okänd mark är helt ogenomskinlig i ett beskuret kartutsnitt", picture.get_data() == unknown)
	var checksum: int = s.checksum()
	chart.reveal(far)
	var covered: int = chart.count
	var stamp: int = chart.revision
	chart.reveal(far)
	check("samma besök ritar inte om kartan eller påverkar nätets kontrollsumma", stamp == chart.revision and chart.count == covered and s.checksum() == checksum)
	picture.fill(Color.RED)
	chart.cover(picture, corner)
	check("den nya platsen visas i samma utsnitt och garageområdet finns kvar", picture.get_pixelv(Vector2i(far.floor()) - corner) == Color.RED and chart.known(B.PLAYER_START) and not chart.fits_near(B.PLAYER_START, Vector2i(160,132)))
	chart.reveal(Vector2(-583.9, -245.9))
	chart.reveal(Vector2(55.99, 281.99))
	check("dimman klipps vid kartkanten utan att spilla över", chart.known(Vector2(-584, -246)) and chart.known(Vector2(55, 281)) and not chart.known(Vector2(-584.1, -245)) and not chart.known(Vector2(56, 281)) and not chart.known(Vector2(-584,281)))
	var snap: Dictionary = s.snapshot()
	chart.reveal(ice)
	var autosave = Game.from_dict(snap)
	check("autosparning fryser utforskningen vid rätt ögonblick", autosave.exploration.known(far) and not autosave.exploration.known(ice))
	var text_game = Game.from_text(s.to_text())
	var guest = Game.from_bytes(s.to_bytes())
	check("kartminnet följer med sparning och nätspel", text_game.exploration.data() == chart.data() and guest.exploration.data() == chart.data() and guest.exploration.known(ice))
	var p := Vector2i(-205, 132)
	var depot: Dictionary = s.world.add(Grid.make_sink(p.x, p.y, 0, "depot"))
	chart.update(s)
	check("ett nybyggt lager visar marken runt sig", chart.known(Vector2(p + Vector2i(7, 1))))
	s.world.remove(depot.id)
	chart.update(s)
	check("en riven byggnad lämnar kvar kartminnet", chart.known(Vector2(p)))
	s.unlocks.append("floor")
	var mast: Dictionary = s.world.add(Grid.make_rela(-320, 24))
	chart.update(s)
	var rim := Vector2(-285, 24)
	check("strömmen behövs för att ett relä ska visa hela området", chart.known(Vector2(-319,25)) and not chart.known(rim))
	mast.net = 0
	mast.pw = 1.0
	chart.update(s)
	check("ett strömsatt relä öppnar sin räckvidd", chart.known(rim))
	mast.pw = 0.0
	chart.update(s)
	check("ett strömavbrott raderar inget", chart.known(rim))
	var older: Dictionary = s.to_dict()
	older.erase("exploration")
	older.ore_used[Vector2i(-6,-165)] = 1
	older.cars = [{"x": -414.5, "y": -184.5, "dir": 0.0}]
	var imported = Game.from_dict(older)
	check("äldre sparning får kända gruvor, bilar och byggnader utan att hela världen öppnas", imported.exploration.known(ice) and imported.exploration.known(Vector2(-414,-184)) and imported.exploration.known(Vector2(-319,25)) and not imported.exploration.known(far))
	var rider = Game.new_game()
	rider.player = Vector2(-90, 50)
	rider.move_player(Vector2.LEFT, 0.1)
	check("promenad utforskar även när kartan är stängd", rider.exploration.known(Vector2(-90,50)))
	rider.player = Vector2(-90, -36)
	rider.car = {"x": -90.0, "y": -36.0, "dir": 0.0}
	rider.in_car = true
	rider.drive_car(1.0, 0.0, 0.1)
	check("körning bevarar både den gamla och nya platsen", rider.exploration.known(Vector2(-90,50)) and rider.exploration.known(Vector2(-90,-36)))

func _map_tests() -> void:
	print("karta och forskning")
	var s = Game.new_game()
	check("världen är större än förut och den gamla delen ligger kvar", B.in_world(-100, -40) and B.in_world(55, 83) and not B.in_world(56, 0) and B.in_world(27, 9))
	check("den stora världen: 640 × 528 rutor, och lastkajen ligger kvar vid östra kanten", B.WORLD_W == 640 and B.WORLD_H == 528 and B.WORLD_X1 == 56
		and B.in_world(-584, -246) and B.in_world(55, 281) and not B.in_world(-585, 0) and not B.in_world(0, 282))
	# de gamla fälten får inte röras av de nya: sparningar har borrar och urholkade rutor där
	var old_n := 0
	var far_ok := true
	var by_item := {}
	for p in B.ORE_PATCHES:
		var box := Rect2(p.cx - p.r - 2, p.cy - p.r - 2, p.r * 2 + 4, p.r * 2 + 4)
		if Rect2(B.OLD_WORLD).encloses(box):
			old_n += 1
		else:
			far_ok = far_ok and not Rect2(B.OLD_WORLD).intersects(box) and B.in_world(floori(box.position.x), floori(box.position.y), ceili(box.size.x), ceili(box.size.y))
			by_item[p.item] = by_item.get(p.item, 0) + 1
	check("de 30 gamla fälten ligger kvar i den gamla världen", old_n == 30, old_n)
	check("de nya fälten ligger utanför den, inne i världen", far_ok)
	check("ett bauxitfält och två litiumfält utanför den gamla världen", by_item.get("bauxit", 0) == 1 and by_item.get("litium", 0) == 2)
	by_item.erase("bauxit")
	by_item.erase("litium")
	var ice_n: int = by_item.get("is", 0)
	by_item.erase("is") # isen finns med flit bara på ett ställe
	check("det finns nya fält av alla fem råvaror, och ett enda av is", by_item.size() == 5 and by_item.values().min() >= 5 and ice_n == 1, by_item)
	var far_cells := 0
	var s0 = Game.new_game()
	for c in s0.ore:
		if not B.OLD_WORLD.has_point(c):
			far_cells += 1
			if not B.in_world(c.x, c.y):
				far_ok = false
	check("malmen i de nya markerna: över 10 000 rutor, alla i världen", far_cells > 10000 and far_ok, far_cells)
	check("ett fält långt bort är rikare än de gamla", s0.ore_cap[Vector2i(-565, -230)] > 300 and s0.ore_left(-400, 200) >= 0)
	var fx0 := -300
	while Game.terrain_at(fx0, 200) != "" or Game.terrain_at(fx0 - 1, 200) != "" or Game.terrain_at(fx0 - 2, 200) != "":
		fx0 -= 1
	s0.player = Vector2(fx0 + 0.5, 200.5)
	s0.move_player(Vector2(-1, 0), 0.1)
	check("gubben kan gå i de nya markerna", s0.player.x < fx0 + 0.1 and s0.player.y == 200.5, s0.player)
	s0.player = Vector2(B.WORLD_X0 + 0.4, 0.5)
	s0.move_player(Vector2(-1, 0), 0.1)
	check("men inte ut ur världen", is_equal_approx(s0.player.x, B.WORLD_X0 + 0.4), s0.player)
	check("marken: den gamla världen är vanlig gräsmark, och det finns skog och äng längre bort", Scenery.biome(0, 0) == "" and Scenery.biome(-100, 80) == ""
		and range(-580, -120, 7).any(func(x): return Scenery.biome(x, 100) == "skog") and range(-580, -120, 7).any(func(x): return Scenery.biome(x, 100) == "ang"))
	# landskapet: berg och sjöar i de nya markerna
	var berg = null
	var sjo = null
	var n_land := {"": 0, "berg": 0, "vatten": 0}
	for y in range(B.WORLD_Y0, B.WORLD_Y1, 3):
		for x in range(B.WORLD_X0, B.WORLD_X1, 3):
			var tt: String = Game.terrain_at(x, y)
			n_land[tt] += 1
			if tt == "berg" and berg == null and Game.terrain_at(x - 1, y) == "":
				berg = Vector2i(x, y)
			if tt == "vatten" and sjo == null and Game.terrain_at(x - 1, y) == "":
				sjo = Vector2i(x, y)
	var tot: float = n_land[""] + n_land.berg + n_land.vatten
	check("det finns berg och sjöar, men mest fri mark", berg != null and sjo != null and n_land.berg / tot > 0.05 and n_land.vatten / tot > 0.04 and n_land[""] / tot > 0.65, n_land)
	var free_old := true
	for y in range(B.OLD_WORLD.position.y - 10, B.OLD_WORLD.end.y + 10, 2):
		for x in range(B.OLD_WORLD.position.x - 10, B.OLD_WORLD.end.x, 2):
			free_old = free_old and Game.terrain_at(x, y) == ""
	check("den gamla världen och marken närmast den är fri", free_old)
	var free_ore := true
	for c in s0.ore:
		free_ore = free_ore and Game.terrain_at(c.x, c.y) == "" and Game.terrain_at(c.x + 3, c.y) == "" and Game.terrain_at(c.x, c.y - 3) == ""
	check("malmfälten och marken runt dem är fria", free_ore)
	check("berget är högst inne i berget och noll utanför", Game.hill_height(-0.1) == 0.0 and Game.hill_height(0.02) > 0.5 and Game.hill_height(0.2) > Game.hill_height(0.05) and Game.hill_height(0.05) > 3.0)
	if berg != null and sjo != null:
		check("lärlingar går varken genom berg eller vatten", not RobotPath.clear_cell(s0, berg) and not RobotPath.clear_cell(s0, sjo))
		check("det går inte att bygga på berg eller i vatten", Game.ground_error(berg.x, berg.y) == "Det går inte att bygga på berget." and Game.ground_error(sjo.x, sjo.y) == "Det går inte att bygga i vattnet."
			and Game.ground_error(berg.x - 1, berg.y, 2, 1) != "" and Game.ground_error(berg.x - 1, berg.y) == "" and not s0.in_bounds("floor", sjo.x, sjo.y, 1, 1))
		s0.store = {"plat": 50}
		s0.player = Vector2(berg.x - 2.5, berg.y + 0.5)
		check("ett band byggs intill berget men inte på det", s0.build("floor", {"kind": "belt"}, berg.x - 1, berg.y, 1) == null and s0.build("floor", {"kind": "belt"}, berg.x, berg.y, 1) == "Det går inte att bygga på berget.")
		s0.player = Vector2(berg.x - 2.5, berg.y + 0.5)
		s0.world.remove(s0.world.at(berg.x - 1, berg.y).id)
		for i in 60:
			s0.move_player(Vector2(1, 0), 0.05)
		check("gubben stannar vid berget", s0.player.x > berg.x - 1.0 and s0.player.x < berg.x - 0.2, s0.player)
		s0.player = Vector2(sjo.x - 2.5, sjo.y + 0.5)
		for i in 60:
			s0.move_player(Vector2(1, 0), 0.05)
		check("och vid vattnet", s0.player.x > sjo.x - 1.0 and s0.player.x < sjo.x - 0.2, s0.player)
	# alla fält ska gå att köra till: fyll ut från garaget över fri mark, med en bils bredd (två rutor)
	var open := {}
	for y in range(B.WORLD_Y0, B.WORLD_Y1, 2):
		for x in range(B.WORLD_X0, B.WORLD_X1, 2):
			if Game.terrain_at(x, y) == "" and Game.terrain_at(x + 1, y + 1) == "" and Game.terrain_at(x + 1, y) == "" and Game.terrain_at(x, y + 1) == "":
				open[Vector2i(x, y)] = true
	var start := Vector2i(12, 18)
	var seen := {start: true}
	var queue := [start]
	var qi := 0
	while qi < queue.size():
		var q: Vector2i = queue[qi]
		qi += 1
		for d in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			var nq: Vector2i = q + d
			if open.has(nq) and not seen.has(nq):
				seen[nq] = true
				queue.append(nq)
	var cut := []
	for p in B.ORE_PATCHES:
		var pc := Vector2i(floori(p.cx / 2.0) * 2, floori(p.cy / 2.0) * 2)
		if not seen.has(pc):
			cut.append(pc)
	check("alla malmfält går att nå från garaget med bil", cut.is_empty(), cut)
	check("det mesta av den fria marken hänger ihop", float(seen.size()) / open.size() > 0.97, [seen.size(), open.size()])
	check("bruset håller sig mellan 0 och 1 och är mjukt", range(200).all(func(i): return Scenery.noise(i * 3.7, i * 1.3, 40.0, 5) >= 0.0 and Scenery.noise(i * 3.7, i * 1.3, 40.0, 5) <= 1.0)
		and absf(Scenery.noise(10.0, 10.0, 40.0, 5) - Scenery.noise(10.5, 10.0, 40.0, 5)) < 0.05)
	var far := 0
	for c in s.ore:
		if c.x < -40:
			far += s.ore_left(c.x, c.y)
	check("de stora fälten i väster rymmer mycket malm", far > 200000, far)
	s.store = {"plat": 50}
	check("det går att bygga väster om den gamla världen", s.build("floor", {"kind": "belt"}, -30, 5, 1, false) == null)
	check("utanför världen går det inte att bygga", s.build("floor", {"kind": "belt"}, 60, 5, 1, false) != null)

	# gubben kan gå till de stora fälten
	s = Game.new_game()
	var goal := Vector2(-80.0, 50.0)
	var walked := 0
	while s.player.distance_to(goal) > 1.0 and walked < 2000:
		s.move_player(goal - s.player, 0.05)
		walked += 1
	check("gubben kan gå från garaget till det stora metallfältet längst i väster", s.player.distance_to(goal) <= 1.0 and s.ore_at(-80, 50) != null, walked)
	check("vägen dit tar under en halv minut", walked * 0.05 < 30.0, walked * 0.05)

	# brytning för hand tar av rutan
	s = Game.new_game()
	s.player = Vector2(27.5, 13.5)
	var before: int = s.ore_left(27, 9)
	s.set_mining(Vector2i(27, 9))
	ticks(s, B.MINE_TICKS * 5)
	check("brytning för hand tar malm ur rutan", before - s.ore_left(27, 9) == 5 and before >= 100, [before, s.ore_left(27, 9)])

	# en borr tömmer rutorna under sig och stannar
	s = Game.new_game()
	s.unlocks.append("drill")
	s.store = {"plat": 50, "trad": 20}
	check("borren står på malm", s.build("floor", {"kind": "drill"}, 26, 8, 1, false) == null)
	var total := 0
	for dy in 2:
		for dx in 2:
			var c := Vector2i(26 + dx, 8 + dy)
			if s.ore.has(c):
				s.ore_used[c] = int(s.ore_cap[c]) - 2
				total += 2
	s.world.add(Grid.make_sink(28, 8, 1, "test"))
	ticks(s, B.TICKS_PER_MIN)
	var drill = s.world.entities.filter(func(e): return e.kind == "drill")[0]
	var sink = s.world.entities.filter(func(e): return e.kind == "sink" and e.role == "test")[0]
	check("borren ger precis det som fanns kvar och stannar sedan", sink.counts.get("metall", 0) == total and drill.get("empty", false), [sink.counts, total])
	check("tomma rutor räknas inte längre som malm", s.ore_at(26, 8) == null and s.build("floor", {"kind": "drill"}, 26, 8, 1, false) != null)
	var s2 = Game.from_bytes(s.to_bytes())
	check("uttagen malm sparas", s2 != null and s2.ore_left(26, 8) == 0 and s2.ore_left(30, 9) == s.ore_left(30, 9))

	# forskning
	s = Game.new_game()
	s.store = {"motor": 200, "stal": 100, "plat": 200, "trad": 100}
	check("forskningen är stängd före första förseglingen", s.start_research("band1") != "")
	s.phase = "floor"
	check("Snabbband II kräver Snabbband I", s.start_research("band2") != "" and s.research_active == "")
	check("ett projekt går att starta", s.start_research("band1") == "" and s.research_active == "band1")
	ticks(s, 100)
	check("verkstaden drar inget ur ryggsäcken av sig själv", s.store.motor == 200 and s.research_waiting() and s.research_paid.is_empty())
	check("endast projektets behov lämnas och inget två gånger", s.deliver_research("band1") == "" and s.deliver_research("band1") != "" and s.store.motor == 160 and s.workshop == {"motor":40})
	ticks(s, 100)
	check("delar bearbetas i verkstaden", s.research_paid.get("motor", 0) == 20 and s.workshop.motor == 20)
	s.stop_research()
	check("avbrott behåller även bearbetade delar i garaget", s.store.motor == 160 and s.workshop == {"motor":40} and s.research_active == "")
	s.start_research("band1")
	ticks(s, 300)
	check("klar forskning drar varorna och ger snabbare band", "band1" in s.research_done and s.store.motor == 160 and Grid.belt_step == 8, [s.research_done, s.store, Grid.belt_step])
	# forskningskön
	var q = Game.new_game()
	q.phase = "floor"
	q.store = {"motor": 400, "stal": 100, "plat": 200, "trad": 100}
	check("kön: det första börjar direkt", q.queue_research("bro") == "" and q.research_active == "bro" and q.research_queue.is_empty())
	check("kön: nästa ställs i kö", q.queue_research("band1") == "" and q.research_queue == ["band1"] and q.research_state("band1") == "queued")
	check("kön: det som bygger på något i kön får köas", q.queue_research("band2") == "" and q.queue_research("lager") == "" and q.research_queue == ["band1", "band2", "lager"])
	var q2 = Game.new_game()
	q2.phase = "floor"
	check("kön: det som bygger på något ostartat får inte köas", q2.queue_research("band2") != "" and q2.research_queue.is_empty())
	check("kön: samma projekt köas inte två gånger", q.queue_research("band1") == "" and q.research_queue.size() == 3)
	q.unqueue_research("band1")
	check("kön: tas ett projekt ur kön följer det som bygger på det med", q.research_queue == ["lager"], q.research_queue)
	q.queue_research("band1")
	var q_text: String = q.to_text()
	check("kön sparas", Game.from_text(q_text).research_queue == ["lager", "band1"])
	check("kön: forska nu ställer det som pågick först i kön", q.start_research("band1") == "" and q.research_active == "band1" and q.research_queue == ["bro", "lager"] and q.store.plat == 200, [q.research_queue, q.store])
	for id in ["band1", "bro", "lager"]:
		check("kön väntar på leverans till " + id, q.research_active == id and q.research_waiting() and q.deliver_research(id) == "")
		ticks(q, 220)
		if id == "bro":
			check("Lager ligger kvar i kön under broprovet", q.research_queue == ["lager"] and q.research_active == "" and q.research_state(id) == "trial")
			_pass_bridge(q)
	check("kön forskas i tur och ordning", q.research_done == ["band1", "bro", "lager"] and q.research_active == "" and q.research_queue.is_empty(), [q.research_done, q.research_queue])
	q.queue_research("band2")
	q.queue_research("borr1")
	q.stop_research()
	check("kön: avbryts det som pågår tar nästa vid", q.research_active == "borr1" and q.research_queue.is_empty(), [q.research_active, q.research_queue])
	q.store = {}
	check("forskningen väntar när varorna saknas", q.research_waiting())
	var g: Grid = s.world
	g.add(Grid.make_source(-20, 60, 1, "metall", "test", 0, 0, 0))
	for x in range(-19, -14):
		g.add(Grid.make_belt(x, 60, 1))
	var sk := g.add(Grid.make_sink(-14, 60, 1, "test"))
	ticks(s, B.TICKS_PER_MIN)
	var b0: int = sk.counts.get("metall", 0)
	ticks(s, B.TICKS_PER_MIN)
	check("bandet flyttar 150 varor per minut efter Snabbband I", sk.counts.metall - b0 == 150, sk.counts.metall - b0)
	s.start_research("borr1")
	s.deliver_research("borr1")
	ticks(s, 300)
	s.player = Vector2(24, 11)
	check("ställ provborren direkt på malm", s.build("floor", Game.Trial.tool("borr1"), 26, 8, 1) == null)
	s.world.add(Grid.make_sink(28, 8, 1, "test"))
	ticks(s, 1500)
	s.player = B.PLAYER_START
	check("Borr II ger 45 per minut", s.research_is_done("borr1") and Grid.drill_ticks == B.TICKS_PER_MIN / 45, Grid.drill_ticks)
	s.start_research("ram1")
	s.deliver_research("ram1")
	ticks(s, 900)
	check("Större ram I tillåter 12 × 9", s.max_frame() == Vector2i(12, 9) and s.set_frame(12, 9) == null and s.bench.frame == Vector2i(12, 9), s.bench.frame)
	var fc: int = s.free_copies
	s.start_research("frikopior")
	s.deliver_research("frikopior")
	ticks(s, 400)
	check("Två fria kopior ger två fria kopior", s.free_copies == fc + 2)
	s2 = Game.from_text(s.to_text())
	check("forskningen sparas", s2 != null and "ram1" in s2.research_done and s2.max_frame() == Vector2i(12, 9))
	# forskningsträdet
	var ids := B.RESEARCH.map(func(r): return r.id)
	var whole := true
	for r in B.RESEARCH:
		if (r.has("needs") and not (r.needs in ids)) or not r.has("fx") or not r.has("icon") or r.cost.is_empty():
			whole = false
	check("trädet hänger ihop: varje projekt har en förälder som finns, ikon och kostnad", whole and ids.size() >= 20)
	var t3 = Game.new_game()
	t3.phase = "floor"
	t3.store = {"plat": 200, "trad": 100, "motor": 100}
	check("lagret är låst under bandbron", t3.research_state("lager") == "locked" and t3.start_research("lager").contains("Bandbro") and not t3.tool_unlocked({"kind": "lager"}))
	check("smältverket är låst tills kolet är hittat", t3.research_state("smaltverk") == "locked" and t3.start_research("smaltverk").contains("kol"))
	t3.start_research("bro")
	t3.deliver_research("bro")
	ticks(t3, 30)
	var paid: int = int(t3.research_paid.get("plat", 0))
	t3.start_research("bil")
	check("projektbyte frigör material på plats", paid > 0 and t3.research_active == "bil" and t3.store.plat == 160 and t3.workshop.plat == 40)
	t3.deliver_research("bil")
	check("överskott kan hämtas, beställda delar ligger kvar", t3.collect_research() == "" and t3.store.plat == 170 and t3.workshop.plat == 30)
	check("det avbrutna projektet står först i kön", t3.research_queue == ["bro"])
	t3.unqueue_research("bro")
	ticks(t3, 300)
	check("Bilen låser upp bilen", t3.has_unlock("bil") and t3.research_state("bil") == "done" and t3.research_state("bil2") == "open" and t3.store.plat == 170)
	t3.start_research("bro")
	t3.deliver_research("bro")
	ticks(t3, 300)
	_pass_bridge(t3)
	t3.start_research("lager")
	t3.deliver_research("lager")
	ticks(t3, 300)
	check("Bandbro och Lager låser upp byggnaderna", t3.tool_unlocked({"kind": "bridge"}) and t3.tool_unlocked({"kind": "lager"}) and t3.research_state("sorterare") == "open")
	t3.unlocks.append_array(["ugn", "recipe:kretskort", "recipe:ram"])
	check("det som redan är upplåst räknas som klart i trädet", t3.research_state("ugn") == "done" and t3.research_state("sensor") == "open")
	# en sparning från före trädet: det som redan är byggt följer med
	var old = Game.new_game()
	old.car = {"x": 1.0, "y": 1.0, "dir": 0.0}
	old.world.add(Grid.make_sink(40, 40, 0, "depot"))
	old.world.add(Grid.make_power("kolkraft", 44, 40))
	var od: Dictionary = str_to_var(old.to_text())
	od.erase("tree")
	var old2 = Game.from_dict(od)
	check("äldre sparning behåller bil, lager och kolkraftverk", old2 != null and old2.has_unlock("bil") and old2.has_unlock("lager") and old2.has_unlock("kolkraft"), old2.unlocks if old2 != null else null)
	var fresh = Game.from_text(Game.new_game().to_text())
	check("en ny sparning får ingenting gratis", fresh != null and not fresh.has_unlock("bil") and not fresh.has_unlock("lager"))
	# lärlingar
	var rg = Game.new_game()
	rg.phase = "floor"
	rg.store = {"plat": 30, "motor": 6, "trad": 30}
	var roc := Vector2i.ZERO
	for c in rg.ore:
		if rg.ore[c] == "metall" and rg.world.at(c.x, c.y) == null:
			roc = c
			break
	rg.player = Vector2(roc.x + 0.5, roc.y + 1.5)
	check("lärlingen måste forskas fram", rg.buy_robot(roc.x, roc.y + 3) == "Forska fram Lärling först (F)." and rg.robots.is_empty())
	rg.unlocks.append("robot")
	check("lärlingen byggs av varor ur ryggsäcken", rg.buy_robot(roc.x, roc.y + 3) == null and rg.robots.size() == 1 and rg.store.plat == 20 and rg.store.motor == 4)
	var rid: int = rg.robots[0].id
	check("en syssla utan steg nekas", rg.teach_robot(rid, []) != null and rg.chores.is_empty())
	check("inget diplom för en tom syssla", not rg.first_steps.has("taught"))
	var rsteps := [{"k": "mine", "c": roc, "p": rg.player, "n": 3}]
	check("stegen godkänns som kommando", Game.valid_cmd(cmd("teach_robot", [rid, rsteps], rg.player)))
	check("trasiga steg nekas", not Game.valid_cmd(cmd("teach_robot", [rid, [{"k": "dansa", "c": roc, "p": rg.player}]], rg.player)) and not Game.valid_cmd(cmd("teach_robot", [rid, [{"k": "mine", "c": roc, "p": rg.player, "n": 999}]], rg.player)))
	check("lärlingen får en syssla", rg.teach_robot(rid, rsteps) == null and rg.chores.size() == 1 and rg.robots[0].chore == "s1" and rg.steps_text(rg.chores[0].steps) == "bryter 3 metall")
	var left0: int = rg.ore_left(roc.x, roc.y)
	ticks(rg, 420)
	check("utan lager står lärlingen med fullt i famnen", Game.carried(rg.robots[0]) == 10 and rg.robots[0].state == "nolager" and int(rg.store.get("metall", 0)) == 0, rg.robots[0])
	rg.world.add(Grid.make_sink(roc.x + 2, roc.y + 5, 0, "depot"))
	var rdep = rg.world.at(roc.x + 2, roc.y + 5)
	var rcopy = Game.from_bytes(rg.to_bytes())
	check("första sysslan bekräftas en gång", rcopy.first_steps.has("taught") and rg.events.filter(func(ev): return ev.kind == "first_chore").size() == 1)
	ticks(rg, 400)
	ticks(rcopy, 400)
	var got: int = Grid.inv_total(rdep) + Game.carried(rg.robots[0])
	check("lärlingen bryter, går till närmaste lager och lastar av", int(rdep.inv.get("metall", 0)) >= 10 and got >= 15 and left0 - rg.ore_left(roc.x, roc.y) == got
		and rg.mined_total == 0 and int(rg.store.get("metall", 0)) == 0, [rdep.inv, got])
	check("lärlingarna går likadant på två datorer", rg.checksum() == rcopy.checksum())
	rg.buy_robot(roc.x, roc.y + 3)
	var rid2: int = rg.robots[1].id
	check("en andra lärling kan dela sysslan", rg.assign_chore(rid2, "s1") == null and rg.chore_users("s1") == 2 and rg.assign_chore(rid2, "finns_inte") != null)
	rg.teach_robot(rid2, [{"k": "mine", "c": roc, "p": rg.player, "n": 1}])
	check("en ändrad syssla utlöser inget nytt diplom", rg.events.filter(func(ev): return ev.kind == "first_chore").size() == 1)
	check("visar man om sysslan ändras den för alla som delar den", rg.chores.size() == 1 and rg.chores[0].steps[0].n == 1 and rg.robots[0].step == 0 and rg.robots[0].chore == "s1")
	check("en lärling kan lämna sysslan", rg.assign_chore(rid2, "") == null and rg.chore_users("s1") == 1 and rg.robots[1].chore == "")
	rg.ore_used[roc] = rg.ore_cap[roc]
	got = Grid.inv_total(rdep) + Game.carried(rg.robots[0])
	ticks(rg, 300)
	check("är rutan slut letar lärlingen upp samma malm intill", rg.robots[0].tc != null and Grid.inv_total(rdep) + Game.carried(rg.robots[0]) > got, rg.robots[0])
	rg.world.add(Grid.make_power("kolkraft", roc.x + 8, roc.y + 8))
	rg.store["kol"] = 15
	rg.teach_robot(rid2, [{"k": "coal", "c": Vector2i(roc.x + 8, roc.y + 8), "p": Vector2(roc.x + 7.5, roc.y + 8.5)}])
	rg.robots[1].carry = {"kol": 6}
	ticks(rg, 200)
	check("lärlingen fyller på kolkraftverket med kolet den bär, inte ur ryggsäcken", rg.world.at(roc.x + 8, roc.y + 8).fuel > 0 and rg.chores.size() == 2
		and rg.store.kol == 15 and Game.carried(rg.robots[1]) == 0, [rg.store, rg.robots[1]])
	var rg2 = Game.from_text(rg.to_text())
	check("lärlingar och sysslor sparas", rg2 != null and rg2.robots.size() == 2 and rg2.chores.size() == 2 and rg2.chores[0].steps[0].c == roc and rg2.next_robot_id == 3)
	var pl: int = rg.store.plat
	check("skrotad lärling ger kostnaden tillbaka och sysslan finns kvar", rg.scrap_robot(rid2) == null and rg.robots.size() == 1 and rg.store.plat == pl + 10 and rg.chores.size() == 2)
	check("bara en oanvänd syssla kan tas bort", rg.forget_chore("s1") != null and rg.forget_chore("s2") == null and rg.chores.size() == 1)
	# optikgrenen: kristall går inte att borra, den bärs till en matare
	var kg = Demo.floor_phase()
	var kc: Vector2i = Demo.crystal_cell(kg)
	check("det finns kristall i världen", kg.ore.get(kc, null) == "kristall" and kg.ore_left(kc.x, kc.y) > 0)
	kg.store = {"plat": 100, "trad": 100, "motor": 20}
	kg.player = Vector2(kc.x + 0.5, kc.y + 1.6)
	var kmsg = kg.build("floor", {"kind": "drill"}, kc.x, kc.y, 1, false)
	check("borren går inte att ställa på kristall", typeof(kmsg) == TYPE_STRING and kmsg.begins_with("Kristall spricker") and kg.world.at(kc.x, kc.y) == null, kmsg)
	kg.mine(kc)
	kg.tick()
	check("kristall bryts för hand och upptäcks", int(kg.store.get("kristall", 0)) == 1 and kg.has_unlock("kristall"))
	check("slipverket väntar på kristallen i trädet", Game.new_game().research_block("slipverk").begins_with("Hitta kristall"))
	var fpos := kc + Vector2i(3, 3)
	check("mataren måste forskas fram", kg.build("floor", {"kind": "matare"}, fpos.x, fpos.y, 1, false) == "Inte upplåst ännu.")
	kg.unlocks.append_array(["matare", "slipverk", "robot", "lager"])
	check("mataren byggs", kg.build("floor", {"kind": "matare"}, fpos.x, fpos.y, 1, false) == null and kg.world.at(fpos.x, fpos.y).role == "feeder" and kg.store.plat == 92)
	Demo.line(kg, [fpos + Vector2i(1, 0), fpos + Vector2i(4, 0)])
	kg.build("floor", {"kind": "lager"}, fpos.x + 5, fpos.y, 0, false)
	kg.player = Vector2(fpos.x + 0.5, fpos.y + 1.5)
	check("mataren fylls på för hand ur ryggsäcken", kg.load_feeder(fpos.x, fpos.y) == null and kg.world.at(fpos.x, fpos.y).stock == 1 and int(kg.store.get("kristall", 0)) == 0)
	check("tom ryggsäck ger ett besked", kg.load_feeder(fpos.x, fpos.y) == "Ryggsäcken har ingen kristall.")
	ticks(kg, 200)
	var kdep = kg.world.at(fpos.x + 5, fpos.y)
	check("mataren lägger kristallen på bandet och den når lagret", int(kdep.inv.get("kristall", 0)) == 1 and kg.world.at(fpos.x, fpos.y).stock == 0, kdep.inv)
	kg.store.kristall = 0
	check("lärlingen byggs", kg.buy_robot(kc.x, kc.y + 3) == null)
	var ksteps := [{"k": "mine", "c": kc, "p": Vector2(kc.x + 0.5, kc.y + 1.6), "n": 4}, {"k": "feed", "c": fpos, "p": Vector2(fpos.x - 0.5, fpos.y + 0.5)}]
	check("en syssla kan sluta vid mataren", Game.valid_cmd({"op": "teach_robot", "a": [1, ksteps], "pos": kg.player, "car": false}) and kg.teach_robot(1, ksteps) == null
		and kg.steps_text(kg.chores[0].steps) == "1 bryter 4 kristall → 2 bär till mataren", kg.steps_text(kg.chores[0].steps))
	var kcopy = Game.from_bytes(kg.to_bytes())
	var carried_max := 0
	var fed := false
	for i9 in 1500:
		kg.tick()
		kcopy.tick()
		carried_max = maxi(carried_max, Game.carried(kg.robots[0]))
		if kg.world.at(fpos.x, fpos.y).emitted > 1:
			fed = true
	check("lärlingen bär kristallen i stället för att lägga den i ryggsäcken", carried_max == 4 and int(kg.store.get("kristall", 0)) == 0, carried_max)
	check("lärlingen lämnar kristallen i mataren, och bandet tar den till lagret", fed and int(kdep.inv.get("kristall", 0)) >= 4, [fed, kdep.inv])
	check("bärande lärlingar går likadant på två datorer", kg.checksum() == kcopy.checksum())
	# samma syssla, men med ett lager som mål: klicket på lagret blir steget
	var ksteps2 := [{"k": "mine", "c": kc, "p": Vector2(kc.x + 0.5, kc.y + 1.6), "n": 3}, {"k": "feed", "c": Vector2i(fpos.x + 5, fpos.y), "p": Vector2(fpos.x + 5.5, fpos.y + 1.4)}]
	var before_dep: int = int(kdep.inv.get("kristall", 0))
	kg.teach_robot(1, ksteps2)
	check("sysslan kan sluta vid ett utpekat lager", kg.steps_text(kg.chores[0].steps) == "1 bryter 3 kristall → 2 lastar av i lagret", kg.steps_text(kg.chores[0].steps))
	ticks(kg, 600)
	check("lärlingen lastar av i det utpekade lagret", int(kdep.inv.get("kristall", 0)) >= before_dep + 3, kdep.inv)
	kg.robots[0].carry = {"kristall": 3}
	var k0: int = int(kg.store.get("kristall", 0))
	kg.scrap_robot(1)
	check("skrotas lärlingen hamnar det den bar i ryggsäcken", int(kg.store.get("kristall", 0)) == k0 + 3)
	kg.world.at(fpos.x, fpos.y).stock = 5
	k0 = int(kg.store.get("kristall", 0))
	var pl0: int = kg.store.plat
	check("mataren går att riva och ger tillbaka kostnad och innehåll", kg.remove_at("floor", fpos.x, fpos.y, false) == null and kg.world.at(fpos.x, fpos.y) == null
		and kg.store.kristall == k0 + 5 and kg.store.plat == pl0 + 8, kg.store)
	check("solpanelen måste forskas fram", kg.build("floor", {"kind": "power", "ptype": "sol"}, fpos.x, fpos.y + 3, 0, false) == "Inte upplåst ännu.")
	kg.unlocks.append("sol")
	kg.store = Grid.add_cost(kg.store, B.POWER.sol.cost)
	check("solpanelen byggs och ger el", kg.build("floor", {"kind": "power", "ptype": "sol"}, fpos.x, fpos.y + 3, 0, false) == null)
	# slipverket på ritbordet: 2 kristall blir en lins på 4 sekunder
	kg.new_design()
	check("slipverket byggs på ritbordet", kg.build("bench", {"kind": "machine", "mtype": "slipverk"}, 1, 1, 1) == null, kg.bench.grid.at(1, 1))
	kg.bench.ports = []
	kg.place_port(-1, 1, "in", "kristall")
	kg.place_port(10, 1, "out", null)
	Demo.line(kg, [Vector2i(0, 1), Vector2i(1, 1)], "bench")
	Demo.line(kg, [Vector2i(3, 1), Vector2i(9, 1)], "bench")
	var ks: Dictionary = kg.seal("Linsslip")
	var kv = kg.library[-1].versions[-1] if not ks.has("error") else null
	var lr: float = 0.0
	if kv != null:
		for o9 in kv.card.outputs:
			if o9.item == "lins":
				lr = o9.rate
	check("slipverket ger 15 linser i minuten", abs(lr - 15.0) < 0.6, [ks.get("error", ""), lr])
	check("monteringen kan laser och navigator", "laser" in B.MACHINES.montering.recipes and "navigator" in B.MACHINES.montering.recipes
		and B.RECIPES.navigator.inputs.has("laser") and B.HAND_NEEDS.lins == "slipverk")
	check("Bergslagets fyra beställningar följs av två för aluminium", B.SIDE_ORDERS.size() == 6 and B.SIDE_ORDERS[3].item == "navigator" and B.SIDE_ORDERS[4].item == "aluminium" and B.SIDE_ORDERS[5].item == "aluminium")
	for rdef in B.RESEARCH:
		if rdef.has("needs"):
			check("forskningsprojektet %s har en förälder som finns" % rdef.id, B.research_def(rdef.needs) != null)
	# nollställ takterna för testerna efter det här
	Game.new_game().sync_locks()

func _game_tests() -> void:
	print("spelet")
	var s = Game.new_game()
	s.player = Vector2(27.5, 13.5)
	s.set_mining(Vector2i(27, 9))
	ticks(s, B.MINE_TICKS * 5)
	check("gubben bryter malm inom räckhåll", s.store.get("metall", 0) == 5, s.store)

	s = Game.new_game()
	s.store = {"metall": 10}
	var hatch = s.bench.grid.entities.filter(func(e): return e.kind == "source" and e.item == "metall")[0]
	s.load_hatch(hatch.x, hatch.y)
	ticks(s, B.TICKS_PER_MIN)
	check("malm i luckan blir plåt i ryggsäcken via startpaketet", s.store.get("plat", 0) >= 10, s.store)
	check("beställning 1 klar och borren upplåst", s.order_idx == 1 and s.has_unlock("drill"), s.order_idx)

	# en nybörjare vid "Leverera 20 motorer": monteringen får plåt och tråd men saknar band vid utkastet
	s = Demo.build("motorfel")
	var mont = s.bench.grid.entities.filter(func(e): return e.kind == "machine" and e.mtype == "montering")[0]
	check("utan band vid utkastet blir motorerna liggande i monteringen", mont.status == "block" and int(mont.out) == 5 and s.order_count == 0, [mont.status, mont.out])
	var m_before: int = int(s.store.get("motor", 0))
	s.exec_cmd({"op": "take_output", "a": [mont.x + 1, mont.y + 1]})
	check("ett klick tar motorerna ur maskinen, och de räknas som levererade", int(mont.out) == 0 and int(s.store.get("motor", 0)) == m_before + 5 and s.order_count == 5, [mont.out, s.store, s.order_count])
	for i in 4:
		ticks(s, B.TICKS_PER_MIN / 2)
		s.take_output(mont.x, mont.y)
	check("beställningen går att klara för hand", s.order_idx == 3 and s.has_unlock("floor"), [s.order_idx, s.order_count])
	s.phase = "floor"
	mont.out = 3
	s.take_output(mont.x, mont.y)
	check("på ritbordet går det inte att plocka ur maskinerna", int(mont.out) == 3)

	s = Game.new_game()
	var wp = s.workbench_ports().filter(func(p): return p.item == "metall")[0]
	var outside := Vector2i(wp.ax - 1, wp.ay)
	s.world.add(Grid.make_source(outside.x - 1, outside.y, 1, "metall", "test", 0, 0, 0))
	s.world.add(Grid.make_belt(outside.x, outside.y, 1))
	ticks(s, 200)
	var h2 = s.bench.grid.entities.filter(func(e): return e.kind == "source" and e.item == "metall")[0]
	check("band i världen matar bänkens lucka", h2.emitted + h2.stock > 5, h2)

	s = Game.new_game()
	s.unlocks.append("drill")
	s.store = {"plat": 50, "trad": 20}
	s.player = Vector2(27.5, 13.5)
	check("borren kräver malm", s.build("floor", {"kind": "drill"}, 14, 30, 1) != null)
	check("maskiner byggs inte i världen", s.build("floor", {"kind": "machine", "mtype": "press"}, 30, 15, 1) != null)
	check("borr på malm går att bygga", s.build("floor", {"kind": "drill"}, 26, 8, 1) == null)

	s = Demo.bench_phase()
	s.order_idx = 3
	var r: Dictionary = s.seal()
	check("första förseglingen öppnar golvet och ger en gratis kopia", s.phase == "floor" and s.free_copies == 1 and r.has("module_id"), r)
	check("bänken är tom efter första förseglingen", not s.bench_has_content())
	s.store = {"metall": 3, "koppar": 2, "plat": 0, "trad": 0}
	var oc: int = s.order_count
	check("ryggsäcken visar tre möjliga omgångar plåt", s.hand_supply("plat").batches == 3)
	check("handförädling kräver malm", s.queue_craft("plat") == "" and s.queue_craft("plat") != "")
	check("ryggsäcken räknar av kön och visar råvaran som fattas", s.hand_supply("plat") == {"batches": 0, "missing": {"metall": 1}})
	s.queue_craft("trad")
	ticks(s, 40 * 5 + 5)
	check("handförädling i golvfasen: 3 metall -> 3 plåt, 2 koppar -> 4 tråd",
		s.store.plat == 3 and s.store.metall == 0 and s.store.trad == 4 and s.store.koppar == 0 and s.craft.is_empty(), s.store)
	check("handförädling räknas inte till beställningen", s.order_count == oc)
	s.store = {"metall": 4, "kol": 2}
	s.unlocks.erase("smaltverk")
	check("stål för hand är låst tills smältverket finns", s.queue_craft("stal") != "" and s.craft.is_empty())
	s.unlocks.append("smaltverk")
	check("stål för hand tar två råvaror: 2 metall + 1 kol", s.queue_craft("stal", 9999) == "" and s.craft.stal == 2)
	ticks(s, 80 * 2 + 5)
	check("och ger 2 stål av 4 metall och 2 kol", s.store.get("stal", 0) == 2 and s.store.metall == 0 and s.store.kol == 0 and s.craft.is_empty(), s.store)
	s.store = {"metall": 6, "koppar": 4}
	s.queue_craft("plat", 9999)
	s.queue_craft("trad", 9999)
	ticks(s, 40 + 20)
	s.exec_cmd({"op": "clear_craft", "a": ["plat"]})
	check("avbryt tömmer kön för det receptet och nollar den påbörjade omgången",
		not s.craft.has("plat") and s.craft.trad == 4 and s.craft_prog == 0 and s.store.plat == 1 and s.store.metall == 5, [s.craft, s.store])
	ticks(s, 40 * 4 + 5)
	check("nästa recept i kön fortsätter efter avbrottet, och inget material försvann",
		s.store.trad == 8 and s.store.koppar == 0 and s.store.metall == 5 and s.craft.is_empty(), s.store)
	s.store = {"plat": 1, "trad": 2}
	s.unlocks.append("recipe:motor")
	check("komponenter går för hand när receptet är upplåst, och säger vad som saknas",
		s.queue_craft("motor").contains("tråd") and s.queue_craft("sondmodul") == "Inte upplåst ännu.")
	# lagret: sparar i ryggsäcken utan att räknas som levererat
	if not s.has_unlock("drill"):
		s.unlocks.append("drill")
	s.store = {"plat": 7}
	var lr = s.build("floor", {"kind": "lager"}, 31, 18, 0, false)
	var br = s.build("floor", {"kind": "belt"}, 30, 18, 1, false)
	check("lagret byggs i världen och kostar 6 plåt", lr == null and br == null and s.store.plat == 0, [lr, br])
	check("lagret byggs inte på ritbordet", s.build("bench", {"kind": "lager"}, 1, 1, 0) != null)
	s.world.at(30, 18).item = "motor"
	oc = s.order_count
	var fl: int = int(s.flow_cur.get("motor", 0))
	ticks(s, 30)
	var lg = s.world.at(31, 18)
	check("det som når lagret stannar i lagret, inte i ryggsäcken", int(lg.inv.get("motor", 0)) == 1 and int(s.store.get("motor", 0)) == 0 and s.world.at(30, 18).item == null, [lg.inv, s.store])
	s.player = Vector2(31.5, 20.0)
	check("fel sort ur lagret ger ett besked", s.lager_take(31, 18, "plat") == "Lagret har ingen plåt.")
	check("jag tar ur lagret till ryggsäcken", s.lager_take(31, 18, "motor") == null and s.store.motor == 1 and Grid.inv_total(lg) == 0)
	check("tomt lager ger ett besked", s.lager_take(31, 18, "") == "Lagret är tomt.")
	check("jag lägger i lagret ur ryggsäcken", s.lager_put(31, 18, "motor") == null and int(s.store.motor) == 0 and lg.inv.motor == 1)
	s.player = Vector2(80.0, 80.0)
	check("lagret måste vara inom räckhåll", s.lager_take(31, 18, "") == "För långt bort – gå närmare." and lg.inv.motor == 1)
	s.player = Vector2(31.5, 20.0)
	check("kommandona för lagret godkänns", Game.valid_cmd(cmd("lager_take", [31, 18, "", 0], s.player)) and Game.valid_cmd(cmd("lager_put", [31, 18, "motor", 20], s.player))
		and not Game.valid_cmd(cmd("lager_put", [31, 18, "guld", 0], s.player)) and not Game.valid_cmd(cmd("lager_take", [31, 18, "", -1], s.player)))
	# buntar: 20 av samma vara per plats, 20 platser
	lg.inv = {"plat": 45, "trad": 20}
	check("45 plåt och 20 tråd tar fyra platser", Grid.inv_slots(lg) == 4 and Grid.inv_stacks(lg) == [["plat", 20], ["plat", 20], ["plat", 5], ["trad", 20]], Grid.inv_stacks(lg))
	check("plats räknas per vara: den påbörjade bunten plus de tomma platserna", Grid.inv_room(lg, "plat") == 15 + 16 * 20 and Grid.inv_room(lg, "trad") == 16 * 20 and Grid.inv_room(lg, "motor") == 16 * 20)
	s.store = {"plat": 0}
	check("jag tar en bunt i taget", s.lager_take(31, 18, "plat", 20) == null and s.store.plat == 20 and lg.inv.plat == 25)
	s.store = {"motor": 50}
	check("jag lägger i en bunt i taget", s.lager_put(31, 18, "motor", 20) == null and s.store.motor == 30 and lg.inv.motor == 20)
	var mixed := {}
	for mi in 19:
		mixed[B.ITEMS[mi]] = 1
	lg.inv = mixed
	check("nitton sorter med en av varje lämnar en plats över", Grid.inv_slots(lg) == 19 and Grid.inv_room(lg, B.ITEMS[19]) == 20 and Grid.inv_room(lg, B.ITEMS[0]) == 39)
	lg.inv[B.ITEMS[19]] = 1
	s.world.at(30, 18).item = B.ITEMS[20]
	ticks(s, 30)
	check("alla platser upptagna: en ny sort får inte plats, men en påbörjad bunt fylls på", s.world.at(30, 18).item == B.ITEMS[20] and Grid.inv_room(lg, B.ITEMS[0]) == 19)
	s.world.at(30, 18).item = null
	s.store = {"motor": 1}
	lg.inv = {"motor": 1}
	# fullt lager tar inte emot, och då står varan kvar på bandet
	lg.inv = {"plat": B.LAGER_CAP}
	s.world.at(30, 18).item = "motor"
	ticks(s, 30)
	check("ett fullt lager stoppar bandet", s.world.at(30, 18).item == "motor" and Grid.inv_total(lg) == B.LAGER_CAP)
	s.world.at(30, 18).item = null
	# lagret lämnar ut på ett band som leder bort från framsidan (norr här), sorterna i tur och ordning
	lg.inv = {"plat": 2, "trad": 2}
	ticks(s, 30)
	check("utan band från framsidan lämnar lagret inget ut", Grid.inv_total(lg) == 4)
	s.store.plat = 2
	s.build("floor", {"kind": "belt"}, 31, 17, 0, false)
	s.build("floor", {"kind": "belt"}, 31, 16, 0, false)
	ticks(s, 12)
	check("lagret lämnar ut på bandet framför sig", Grid.inv_total(lg) < 4 and (s.world.at(31, 17).item != null or s.world.at(31, 16).item != null), lg.inv)
	ticks(s, 60)
	var seen := {}
	for bc in [Vector2i(31, 17), Vector2i(31, 16)]:
		if s.world.at(bc.x, bc.y).item != null:
			seen[s.world.at(bc.x, bc.y).item] = true
	check("sorterna turas om på bandet", seen.size() == 2, seen)
	s.remove_at("floor", 31, 17, false)
	s.remove_at("floor", 31, 16, false)
	s.store = {"motor": 0}
	lg.inv = {"motor": 3}
	check("lagret räknas inte som leverans", s.order_count == oc and int(s.flow_cur.get("motor", 0)) == fl)
	check("lagret går att riva och ger plåten och innehållet tillbaka", s.remove_at("floor", 31, 18, false) == null and s.world.at(31, 18) == null and s.store.plat == 6 and s.store.motor == 3, s.store)
	check("lastkajen går fortfarande inte att riva", s.remove_at("floor", B.DELIVERY.position.x, B.DELIVERY.position.y, false) != null)

	s = Demo.floor_phase()
	check("demovärlden har en bandbro", s.world.entities.any(func(e): return e.kind == "bridge"))
	var motors0: int = int(s.store.get("motor", 0))
	ticks(s, B.TICKS_PER_MIN * 3)
	var rate: float = s.flow_rate("motor")
	check("två containrar levererar 24 motorer/min till lastkajen", abs(rate - 24.0) <= 1.5, rate)
	check("det som levereras till lastkajen hamnar inte i ryggsäcken", int(s.store.get("motor", 0)) == motors0, [motors0, s.store.get("motor", 0)])
	var insts = s.world.entities.filter(func(e): return e.kind == "instance")
	check("båda containrarna arbetar", insts.all(func(e): return e.flow.util > 0.8), insts.map(func(e): return [e.flow.status, e.flow.reason, e.flow.util]))

	# omförsegling: dubbla linjen, förhandsvisning, våg
	s.open_module("m1")
	check("ritbordet öppnar originalet", s.bench.editing == "m1" and s.bench_has_content())
	s.build("bench", {"kind": "machine", "mtype": "montering", "recipe": "motor"}, 4, 5, 1)
	s.build("bench", {"kind": "machine", "mtype": "press"}, 1, 5, 1)
	s.build("bench", {"kind": "machine", "mtype": "dragverk"}, 1, 7, 1)
	Demo.line(s, [Vector2i(0, 5), Vector2i(1, 5)], "bench")
	Demo.line(s, [Vector2i(2, 5), Vector2i(4, 5)], "bench")
	Demo.line(s, [Vector2i(0, 7), Vector2i(1, 7)], "bench")
	Demo.line(s, [Vector2i(2, 7), Vector2i(3, 7), Vector2i(3, 6), Vector2i(4, 6)], "bench")
	Demo.line(s, [Vector2i(6, 5), Vector2i(9, 5), Vector2i(9, 6), Vector2i(10, 6)], "bench")
	s.place_port(-1, 5, "in", "metall")
	s.place_port(-1, 7, "in", "koppar")
	s.place_port(10, 6, "out", null)
	# en port byter vara på plats: samma ruta, en port, ny vara
	var n_ports: int = s.bench.ports.size()
	s.place_port(-1, 7, "in", "plat")
	var pe = s.bench.grid.at(-1, 7)
	check("en inport byter vara utan att tas bort först", s.bench.ports.size() == n_ports and pe != null and pe.kind == "source" and pe.item == "plat", [s.bench.ports.size(), pe])
	s.place_port(-1, 7, "out", null)
	check("en inport kan göras om till utport", s.bench.ports.size() == n_ports and s.bench.grid.at(-1, 7).kind == "sink")
	s.place_port(-1, 7, "in", "koppar")
	check("och tillbaka till inport", s.bench.grid.at(-1, 7).kind == "source" and s.bench.grid.at(-1, 7).item == "koppar")
	for r4 in 4:
		var ocx := Grid.machine_output_cell({"x": 0, "y": 0, "w": 2, "h": 2, "rot": r4})
		var spx: Node3D = GridView.drill_spout(r4)
		var wx := Basis(Vector3.UP, GridView.rot_y(r4)) * spx.position
		var sidex := Vector3(ocx.x + 0.5 - 1.0, 0, ocx.y + 0.5 - 1.0)
		var fwdx := Vector3(GridView.DX[r4], 0, GridView.DY[r4])
		check("borrens utkast pekar mot utrutan, rot %d" % r4, (wx - (sidex - fwdx * sidex.dot(fwdx))).length() < 0.01, [wx, sidex])
		spx.free()
	var rs: Dictionary = s.seal()
	check("omförseglingen ger en förhandsvisning", rs.has("preview"), rs.get("error", ""))
	if rs.has("preview"):
		var pv: Dictionary = rs.preview
		var mo = pv.rates.filter(func(x): return x.item == "motor")[0]
		check("förhandsvisningen visar dubblad takt", abs(mo.before - 12) < 0.3 and abs(mo.after - 24) < 0.3, pv.rates)
		check("förhandsvisningen visar två kopior och ny kostnad", pv.copies == 2 and pv.cost_per_copy.get("plat", 0) > 0, [pv.copies, pv.cost_per_copy])
		s.store = {"plat": 500, "trad": 300}
		s.apply_reseal(pv, "update")
		ticks(s, 40)
		insts = s.world.entities.filter(func(e): return e.kind == "instance")
		check("vågen uppgraderar alla kopior", insts.all(func(e): return e.version == 2), insts.map(func(e): return [e.version, e.pending, e.stale]))
		check("en enda bekräftelse när flera kopior uppdaterats", s.events.filter(func(ev): return ev.kind == "first_wave").size() == 1)
		var changed: Dictionary = preload("res://scripts/workshop_note.gd").describe(s, {"kind":"first_wave", "module":"m1", "version":2})
		check("kapacitet för olika utportar summeras inte till en enda takt", not changed.detail.contains("→"), changed.detail)
		var before_notes: Dictionary = s.to_dict()
		before_notes.erase("first_steps")
		var existing = Game.from_dict(before_notes)
		check("en äldre fabrik får inte gamla framsteg på nytt", existing.first_steps.has("motor") and existing.first_steps.has("wave"))
		ticks(s, B.TICKS_PER_MIN * 3)
		# den nya versionen har nya portar som inte är anslutna i världen ännu: kopiorna väntar på råvara
		insts = s.world.entities.filter(func(e): return e.kind == "instance")
		check("uppgraderade kopior väntar på de nya portarna", insts.all(func(e): return e.flow.status == "starve"), insts.map(func(e): return e.flow.status))

	# vågen väntar när ryggsäcken inte räcker
	s = Demo.floor_phase()
	s.open_module("m1")
	s.build("bench", {"kind": "machine", "mtype": "press"}, 1, 5, 1)
	rs = s.seal()
	if rs.has("preview"):
		s.store = {}
		s.apply_reseal(rs.preview, "update")
		ticks(s, 40)
		insts = s.world.entities.filter(func(e): return e.kind == "instance")
		check("vågen väntar när ryggsäcken inte räcker", insts.all(func(e): return e.version == 1 and e.pending == 2), insts.map(func(e): return [e.version, e.flow.reason]))
		var first_copy: Dictionary = insts[0]
		check("nätbeslut bär bara val och ritningens kontrollsumma", Game.valid_cmd(cmd("confirm_reseal", ["update", rs.preview.stamp], s.player)) and not Game.valid_cmd(cmd("confirm_reseal", ["other", rs.preview.stamp], s.player)))
		var shortage: Dictionary = s.upgrade_status(first_copy)
		check("uppdateringen visar hela bristen per kopia", shortage.state == "material" and shortage.target == 2 and shortage.missing == rs.preview.cost_per_copy, shortage)
		first_copy.flow.reason = "koppar"
		s._tick_wave()
		check("materialkö skriver inte över orsaken till ett produktionsstopp", first_copy.flow.reason == "koppar")
		var resumed = Game.from_bytes(s.to_bytes())
		var pending_copy = resumed.world.find_id(first_copy.id)
		check("spara och ladda behåller rätt materialbesked", resumed.upgrade_status(pending_copy) == shortage)
		var nearby := Grid.make_sink(40, 40, 0, "depot")
		nearby.inv = shortage.missing.duplicate()
		resumed.world.add(nearby)
		resumed.player = Vector2(40, 40)
		resumed.net_mode = true
		check("nätspel använder gemensam ryggsäck trots olika närlager", resumed.upgrade_status(pending_copy).state == "material")
		resumed.net_mode = false
		check("ett lager inom räckhåll löser bristen", resumed.upgrade_status(pending_copy).state == "queued")
		resumed._tick_wave()
		check("en kopia i taget betalas och får ny version", resumed.upgrade_status(pending_copy).state == "current" and nearby.inv.is_empty() and resumed.upgrade_status(resumed.containers()[1]).state == "material")
		check("ingen bekräftelse medan bara en kopia fått material", not resumed.first_steps.has("wave"))
		var split_save = Game.from_bytes(resumed.to_bytes())
		split_save.store = shortage.missing.duplicate()
		split_save._tick_wave()
		check("laddning mitt i vågen minns den första kopian", split_save.first_steps.has("wave"))
		# En billigare kopia längre bak ska inte blockeras av den första.
		insts[1].module_id = "m2"
		var old_design = s.get_module("m1").versions[0]
		s.library.append({"id":"m2", "name":"Test", "versions":[old_design, old_design.duplicate(true)]})
		s._tick_wave()
		check("kön går förbi en dyr kopia som väntar på material", insts[1].version == 2 and first_copy.version == 1 and first_copy.pending == 2)
		# Samma förhandsberäkning används vid publicering och nytt försök.
		var larger: Dictionary = old_design.duplicate(true)
		larger.frame.x += 2
		var candidate = s.world.add(Grid.make_instance("m2", 2, 40, 40, 0, old_design.frame))
		var tile := Vector2i(candidate.x + candidate.w, 40)
		var obstruction = s.world.add(Grid.make_belt(tile.x, tile.y, 0))
		var impact: Dictionary = s._impact("m2", larger)
		s._publish(impact)
		check("hindret visas före och efter beslut på samma ruta", impact.blocked > 0 and candidate.stale and s.upgrade_status(candidate).space.get("cell") == tile)
		s.world.remove(obstruction.id)
		check("när platsen blir ledig erbjuds ett nytt försök", s.upgrade_status(candidate).state == "retry")
		s.retry_upgrade(candidate.id)
		ticks(s, 30)
		check("nytt försök uppgraderar rätt kopia", candidate.version == 3 and not candidate.stale and s.world.at(tile.x, tile.y) == candidate)
	else:
		check("vågen väntar när ryggsäcken inte räcker", false, rs)

	# förgrening
	s = Demo.floor_phase()
	s.open_module("m1")
	rs = s.seal()
	if rs.has("preview"):
		s.apply_reseal(rs.preview, "fork")
		check("förgrening lämnar originalet orört", s.library.size() == 2 and s.get_module("m1").versions.size() == 1)
	else:
		check("förgrening lämnar originalet orört", false, rs)

	# beställning 4: håll 45/min i två minuter
	s = Demo.floor_phase()
	var done := false
	for t in B.TICKS_PER_MIN * 4:
		s.flow_cur["motor"] = s.flow_cur.get("motor", 0) + (1 if t % 26 == 0 else 0)
		s.tick()
		if s.order_idx == 4:
			done = true
			break
	check("beställning 4 klaras när 45/min hålls i 2 minuter", done, [s.order_idx, s.flow_hold, s.flow_rate("motor")])
	check("beställningen låser inte upp ugnen: den forskas fram", not s.has_unlock("ugn") and s.research_state("ugn") == "open")

	# sparning
	s = Demo.floor_phase()
	ticks(s, 200)
	var txt: String = s.to_text()
	var s2 = Game.from_text(txt)
	check("sparat spel läses in igen", s2 != null and s2.world.entities.size() == s.world.entities.size() and s2.library.size() == 1)
	if s2 != null:
		ticks(s2, B.TICKS_PER_MIN * 2)
		check("inläst spel fortsätter leverera", s2.flow_rate("motor") > 18, s2.flow_rate("motor"))
	check("gamla sparningar avvisas", Game.from_text(var_to_str({"save_version": 1})) == null)

func _pipe_crossing_tests() -> void:
	for d in 2:
		for bridge_first in [true, false]:
			var s := Game.new()
			s.world = Grid.new()
			var span := Vector2i(Grid.DX[d], Grid.DY[d])
			var under := Vector2i(-span.y, span.x)
			var pipes := [under, Vector2i.ZERO, -under]
			var posts := [span, -span]
			var plan: Array = posts + pipes if bridge_first else pipes + posts
			var valid := true
			for cell in plan:
				var preview := Grid.make_fluid("rorbro" if cell in posts else "ror", cell.x, cell.y, 0)
				preview.fk = "vatten" if cell in posts else "naring"
				preview.fl = 2 if cell in posts else 3
				var links := s.world.fluid_links(preview)
				valid = valid and s.prepare_fluid(preview, links).is_empty()
				s.world.add(preview)
				valid = valid and links == s.world.fluid_links(preview)
			var mid = s.world.at(0, 0)
			var pier = s.world.at(span.x, span.y)
			var label := "axel %d, bron först %s" % [d, bridge_first]
			s._rebuild_fluids()
			check("förhandsvisning och byggt rör ger skilda nät, " + label, valid and s.fluid_nets.size() == 2
				and s.nets_at(mid)[0].amount == 9 and s.nets_at(pier)[0].amount == 4 and mid.fnet != pier.fnet)
			check("flödesvyn följer bara den valda ledningen, " + label, Graph.trace(s, mid).count == 2 and Graph.trace(s, pier).count == 1)
			# Endast den ena pelaren ritar spannet, oavsett byggriktning.
			var windows := 0
			for cell in posts:
				var pillar = s.world.at(cell.x, cell.y)
				var model := GridView.pipe_model(pillar, s.world.fluid_links(pillar))
				var window: AABB = model.get_node("Fluid").mesh.get_aabb()
				if (window.size.z if d == 0 else window.size.x) > 1.5:
					windows += 1
				model.free()
			check("precis ett synglas över spannets mitt, " + label, windows == 1)
			s.world = Grid.from_data(s.world.to_data().duplicate(true))
			s.world.remove(pier.id)
			s._rebuild_fluids()
			check("efter laddning och rivning av en pelare hålls vätskorna isär, " + label, s.fluid_nets.size() == 2
				and s.nets_at(s.world.at(0, 0))[0].kind == "naring" and s.nets_at(s.world.at(-span.x, -span.y))[0].amount == 2)
	var demo = Demo.build("rorkorsning")
	var beds: Array = demo.odlingar()
	check("demots två bevattnare förbrukar vatten och näring var för sig", beds.size() == 2 and demo.fluid_nets.size() == 2
		and beds[0].fert > 550 and beds[1].fert > beds[0].fert and beds[1].plots[0] > beds[0].plots[0])

func _port_tests() -> void:
	print("anslutningar på byggnader och rörbroar")
	_pipe_crossing_tests()
	var g := Grid.new()
	var tank := g.add(Grid.make_fluid("tank", 0, 0, 0))
	var plant := g.add(Grid.make_fluid("fraktionator", -1, 2, 0))
	var pipe := g.add(Grid.make_fluid("ror", 2, 1, 0))
	var links := g.fluid_links(tank)
	check("bred gemensam kant ger en enda koppling i mitten", links.size() == 2 and links[0].at == Vector2(1, 2)
		and g.fluid_links(plant).size() == 1 and g.fluid_links(plant)[0].at == links[0].at)
	check("samma fäste från röret och tanken, ingen diagonal", g.fluid_links(pipe).size() == 1 and g.fluid_links(pipe)[0].at == Vector2(2, 1.5) and links[1].at == Vector2(2, 1.5))
	var harvester := g.add(Grid.make_fluid("skordare", 3, 1, 0))
	check("skördare får inget röruttag", g.fluid_links(harvester).is_empty() and g.fluid_links(pipe).size() == 1)
	var bio := g.add(Grid.make_power("biokraft", 2, -1))
	check("biokraftverk får röruttag mot båda nätdelarna", g.fluid_links(bio).size() == 2 and g.fluid_links(pipe).size() == 2)
	g = Grid.new()
	var valve := g.add(Grid.make_fluid("ventil", 0, 0, 0))
	for d in 4:
		g.add(Grid.make_fluid("ror", Grid.DX[d], Grid.DY[d], 0))
	for rot in 4:
		valve.rot = rot
		var ok := g.fluid_links(valve).size() == 2
		for d in 4:
			var neighbor = g.at(Grid.DX[d], Grid.DY[d])
			ok = ok and g.fluid_links(neighbor).size() == (1 if d % 2 == rot % 2 else 0)
		check("ventilen släpper bara till två motstående rör, läge %d" % rot, ok)
	for d in [1, 2]:
		g = Grid.new()
		var dx: int = Grid.DX[d]
		var dy: int = Grid.DY[d]
		var a := g.add(Grid.make_fluid("rorbro", 0, 0, 0))
		var view := GridView.new()
		view.setup(g, null, true)
		view.sync()
		var key = view.nodes[a.id].get_meta("key")
		var b := g.add(Grid.make_fluid("rorbro", dx * 2, dy * 2, 0))
		view.sync()
		check("bortre pelaren får ett spann när den andra byggs, axel %d" % d,
			view.nodes[a.id].get_meta("key") != key and g.fluid_links(a)[0].span and g.fluid_links(a)[0].at == g.fluid_links(b)[0].at)
		g.remove(b.id)
		view.sync()
		check("spannet försvinner även på bortre pelaren, axel %d" % d, view.nodes[a.id].get_meta("key") == key)
		view.free()
		a.fk = "vatten"
		var sap := g.add(Grid.make_fluid("ror", dx * 3, dy * 3, 0))
		sap.fk = "rasav"
		var preview := Grid.make_fluid("rorbro", dx * 2, dy * 2, 0)
		check("förhandsvisningen stoppar blandning över en bro, axel %d" % d, Game.new().prepare_fluid(preview, g.fluid_links(preview)) != ""
			and a.fk == "vatten" and sap.fk == "rasav" and g.entities.size() == 2)
	var cross := Game.new()
	cross.world = Grid.new()
	for d in 4:
		var pillar := cross.world.add(Grid.make_fluid("rorbro", Grid.DX[d], Grid.DY[d], 0))
		pillar.fk = "vatten" if d % 2 == 0 else "rasav"
	cross._rebuild_fluids()
	check("två bropar över samma tomma ruta har skilda vätskor", cross.fluid_nets.size() == 2 and cross.fluid_nets[0].kind == "vatten"
		and cross.fluid_nets[1].kind == "rasav" and cross.fluid_nets.all(func(net): return net.members.size() == 2))
	var s = Demo.build("rorbro")
	var pump = s.world.entities.filter(func(e): return e.get("vt") == "pump").front()
	check("demot har en vattenpump", pump != null)
	if pump == null:
		return
	var intake := Vector2(pump.x + 1, pump.y + 1) + Game.pump_intake(pump)
	check("pumpens sugledning slutar i sjön", Game.terrain_at(floori(intake.x), floori(intake.y)) == "vatten")
	var tap = s.world.at(pump.x + 7, pump.y + 4)
	var dest = s.world.at(pump.x + 8, pump.y + 7)
	var extractor = s.world.at(pump.x, pump.y + 4)
	check("barken kommer på band och håller sig inom maskinens kapacitet", extractor != null and int(extractor.made) > 0
		and int(extractor.buf.get("savbark", 0)) <= 8 and GridView.belt_gates(s.world, extractor).size() == 1)
	check("band både in och ut ur tappverket", tap != null and GridView.belt_gates(s.world, tap).size() == 2)
	check("bandet under vattenröret levererar ända till lagret", s.fluid_nets.size() == 3 and dest != null and int(dest.inv.get("drivcell", 0)) > 0)

func _shape_tests() -> void:
	print("bandböjar")
	var g := Grid.new()
	g.add(Grid.make_belt(2, 0, 2))
	g.add(Grid.make_belt(2, 1, 2))
	var corner := g.add(Grid.make_belt(2, 2, 1))
	var after := g.add(Grid.make_belt(3, 2, 1))
	check("söder till öster är en vänsterböj", g.belt_shape(corner, null) == -1, g.belt_shape(corner, null))
	check("bandet efter böjen är rakt", g.belt_shape(after, null) == 0)
	var c2 := g.add(Grid.make_belt(5, 0, 0))
	g.add(Grid.make_belt(4, 0, 1))
	check("öster till norr är en vänsterböj", g.belt_shape(c2, null) == -1)
	var c4 := g.add(Grid.make_belt(10, 0, 1))
	g.add(Grid.make_belt(10, 1, 0))
	check("norr till öster är en högerböj", g.belt_shape(c4, null) == 1)
	var c5 := g.add(Grid.make_belt(20, 0, 0))
	g.add(Grid.make_belt(20, 1, 0))
	g.add(Grid.make_belt(19, 0, 1))
	check("band som matas bakifrån är rakt även med sidomatning", g.belt_shape(c5, null) == 0)
	var view := GridView.new()
	view._ready()
	view.setup(g, null)
	view.sync()
	for e in [corner, c4]:
		var shape := g.belt_shape(e, null)
		var frame: Mesh = view.nodes[e.id].get_node("Frame").mesh
		var vertices: PackedVector3Array = frame.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var joined := true
		for end in [0.0, 1.0]:
			for side in [-1, 1]:
				var lip := Bridge.pose(shape, 0, end) * Vector3(0.485 * side, 0.07, 0)
				joined = joined and Array(vertices).any(func(v): return v.distance_to(lip) < 0.0005)
		check("böj %d möter det raka bandets skyddslist i båda ändar" % shape, joined)
	view.free()

func _belt_pickup_tests() -> void:
	print("plocka från band")
	var s := Game.new_game()
	var g := s.world
	var cell := Vector2i(23, 18)
	var pos := Vector2(23.5, 20.5)
	var front := g.add(Grid.make_belt(23, 18, 1))
	var back := g.add(Grid.make_belt(22, 18, 1))
	g.offer(s, 22, 18, "koppar", 1)
	g.offer(s, 23, 18, "kol", 1)
	gticks(g, 2 * B.BELT_STEP)
	var args := ["floor", cell, -1, "kol"]
	var pick := cmd("take_belt", args, pos, 2)
	check("bara giltig vy, spår och vara tillåts i nätspel", Game.valid_cmd(pick)
		and not Game.valid_cmd(cmd("take_belt", ["test", cell, 0, "kol"], pos))
		and not Game.valid_cmd(cmd("take_belt", ["floor", cell, 2, "kol"], pos))
		and not Game.valid_cmd(cmd("take_belt", ["floor", cell, -1, "x"], pos)))
	check("avstånd och fordon hindrar plock utan att röra lasten", s.exec_cmd(cmd("take_belt", args, Vector2.ZERO)) == B.t("Too far away – go closer.")
		and s.exec_cmd(cmd("take_belt", args, pos, 1, true)) is String and front.item == "kol" and s.store.is_empty())
	s.store["kol"] = B.BAG_CAP
	check("full ryggsäck lämnar bandet och kön orörda", s.exec_cmd(pick) == s.bag_full_text("kol") and front.item == "kol" and back.item == "koppar")
	s.store.clear()
	var rev := g.rev
	check("plocket går till ryggsäcken en gång utan att ändra bandet eller bokföra ny produktion",
		s.exec_cmd(pick) == true and not s.exec_cmd(pick) and s.store == {"kol": 1} and s.discoveries.has("kol")
		and front.item == null and front.rot == 1 and g.rev == rev and s.production._now.is_empty())
	g.tick(null)
	check("kön fortsätter direkt och gammalt nätkommando tar inte fel vara", back.item == null and front.item == "koppar" and not s.exec_cmd(pick))
	s.player = pos
	check("en vara under färd försvinner även ur tidtabellen", s.take_belt("floor", cell, -1, "koppar") and g.belt_prog(front) == 0)
	g.sync_prog()
	var copy = Game.from_bytes(s.to_bytes())
	check("spara och läs efter plock ger varken kopior eller förluster", copy.store == {"kol": 1, "koppar": 1} and copy.world.at(23, 18).item == null and front.prog == 0)
	g.offer(s, 23, 18, "metall", 1)
	gticks(g, B.BELT_STEP)
	check("ny last går hela vägen efter avbruten färd", front.item == "metall" and g.belt_prog(front) == Grid.belt_step)

	var bridge := g.add(Grid.make_bridge(24, 18))
	g.offer(s, 24, 18, "trad", 1)
	g.offer(s, 24, 18, "is", 2)
	gticks(g, 2 * B.BELT_STEP)
	var at := Vector2i(24, 18)
	check("på bron tas övre lasten först, undre ligger kvar", Grid.pickup_lane(bridge) == 1
		and s.take_belt("floor", at, 1, "trad") and not s.take_belt("floor", at, 1, "is")
		and Grid.belt_item(bridge, Grid.pickup_lane(bridge)) == "is" and s.store.trad == 1)
	g.tick(null)
	check("bron tar genast emot nästa last från ett väntande band", front.item == null and Grid.belt_item(bridge, 1) == "metall")
	var splitter := g.add(Grid.make_splitter(21, 18, 1))
	g.offer(s, 21, 18, "kol", 1)
	g.offer(s, 22, 18, "kol", 1)
	g.offer(s, 23, 18, "kol", 1)
	gticks(g, B.BELT_STEP * 2)
	s.take_belt("floor", Vector2i(22, 18), -1, "kol")
	g.tick(null)
	check("ett plock väcker också en blockerad delare", splitter.item == null and back.item == "kol")

	s = Game.new_game()
	var b: Grid = s.bench.grid
	b.offer(s, 3, 1, "plat", 1)
	check("riktig plåt på arbetsbänken räknas som ett uttag ur pressen", s.take_belt("bench", Vector2i(3, 1), -1, "plat") and s.order_count == 1 and s.store.plat == 1)
	g = s.world
	g.add(Grid.make_belt(23, 18, 1))
	g.offer(s, 23, 18, "plat", 1)
	s.player = pos
	check("ett uttag i världen är ingen leverans", s.take_belt("floor", cell, -1, "plat") and s.order_count == 1 and s.store.plat == 2 and s.flow_cur.is_empty())
	s.phase = "floor"
	b.offer(s, 3, 1, "plat", 1)
	check("provkörning ger inga gratisvaror ens via nätkommando", s.exec_cmd(cmd("take_belt", ["bench", Vector2i(3, 1), -1, "plat"], B.PLAYER_START)) is String
		and b.at(3, 1).item == "plat" and s.store.plat == 2 and s.order_count == 1)
	# Kameran ser bron snett uppifrån. Båda pekpunkterna hamnar i fel markruta.
	var view := GridView.new()
	view.grid = Grid.new()
	var deck = view.grid.add(Grid.make_bridge(0, 0))
	view.grid.offer(null, 0, 0, "metall", 1)
	deck.lanes[1].prog = Grid.belt_step / 2
	var ray := Vector3(0, -1, -0.85)
	var ground := Vector3(0.5, 0, 0.5) + ray * (Bridge.DECK_Y + 0.08)
	check("pekaren träffar brons last ovanför markrutan", ground.z < 0 and view.pickup_cell(ground, ray, 0.0) == Vector2i.ZERO)
	var end = view.grid.add(Grid.make_belt(3, 0, 1))
	view.grid.offer(null, 3, 0, "koppar", 1)
	end.prog = Grid.belt_step
	check("en vara i skarven väljer bandet som faktiskt bär den", view.pickup_cell(Vector3(4.05, 0, 0.28), ray, 0.0) == Vector2i(3, 0))
	view.is_world = true
	var depot := Grid.make_sink(5, 1, 0, "depot")
	view.grid.add(depot)
	var hub := Grid.make_sink(9, 2, 0, "depot")
	hub.merge({"w":2, "h":2, "hub":1}, true)
	view.grid.add(hub)
	check("pekaren över lagertaket når lagret framför markrutan", view.pickup_cell(Vector3(5.5, 0, 0.9), ray, 0.0) == Vector2i(5, 1))
	check("centrallagrets tak kan träffas från sidan", view.pickup_cell(Vector3(8.7, 0, 3.2), Vector3(-1, -1, 0), 0.0) == Vector2i(10, 3))
	check("pekaren precis bredvid lagret träffar inget tak", view.pickup_cell(Vector3(6.1, 0, 0.9), ray, 0.0) == null)
	view.free()

func _bridge_tests() -> void:
	print("bandbrons anslutningar och last")
	for dir in 4:
		var g := Grid.new()
		var d := Vector2i(Grid.DX[dir], Grid.DY[dir])
		var a := g.add(Grid.make_belt(-d.x, -d.y, dir))
		var b := g.add(Grid.make_belt(d.x, d.y, dir))
		var view := GridView.new()
		view._ready()
		view.setup(g, null)
		view.sync()
		var crossing := g.add(Grid.make_bridge(0, 0))
		view.sync()
		var deck := dir % 2 == 1
		var height := Bridge.DECK_Y if deck else Bridge.FLOOR_Y
		var entry: int = view.nodes[a.id].get_meta("track", -1)
		var exit: int = view.nodes[b.id].get_meta("track", -1)
		var begin: Transform3D = view.nodes[a.id].transform * Bridge.pose(0, entry, 1.0)
		var end: Transform3D = view.nodes[b.id].transform * Bridge.pose(0, exit, 0.0)
		view._ensure_cache()
		var queue_end: Transform3D = view._c_ent[a.id][1][-3]
		check("köande last ligger på brons anslutning, riktning %d" % dir, queue_end.is_equal_approx(begin))
		var face: MeshInstance3D = view.nodes[crossing.id].find_child("Surface" if deck else "Under", true, false)
		var forward := Vector3(d.x, 0, d.y)
		var center := Vector3(0.5, height, 0.5)
		check("bandet ansluter på rätt höjd i båda ändar, riktning %d" % dir,
			entry >= 0 and exit >= 0 and begin.origin.is_equal_approx(center - forward * 0.5)
			and end.origin.is_equal_approx(center + forward * 0.5) and is_equal_approx((face.transform * face.mesh.get_aabb()).end.y, height))
		check("pilar och last går åt samma håll, riktning %d" % dir, (-face.basis.z).is_equal_approx(forward)
			and (-begin.basis.z).is_equal_approx(forward) and (-end.basis.z).is_equal_approx(forward))
		g.remove(crossing.id)
		view.sync()
		check("banden ligger plant efter rivning, riktning %d" % dir, not view.nodes[a.id].has_meta("track") and not view.nodes[b.id].has_meta("track"))
		view.free()
	var g := Grid.new()
	var corner := g.add(Grid.make_belt(1, 0, 0))
	g.add(Grid.make_bridge(0, 0))
	var turn := g.belt_shape(corner, null)
	var arc := Transform3D(Basis.IDENTITY, Vector3(1.5, 0, 0.5))
	check("nedfarten får svänga direkt efter bron", turn == -1 and Bridge.track(g, corner, turn) == Bridge.HIGH_IN
		and (arc * Bridge.pose(turn, Bridge.HIGH_IN, 0.0)).origin.is_equal_approx(Vector3(1, Bridge.DECK_Y, 0.5))
		and (arc * Bridge.pose(turn, Bridge.HIGH_IN, 1.0)).origin.is_equal_approx(Vector3(1.5, Bridge.FLOOR_Y, 0)))
	corner.rot = 1
	g.add(Grid.make_bridge(2, 0))
	var both := Bridge.track(g, corner, 0)
	check("två broar med en ruta emellan delar ett högt band", both == 3 and is_equal_approx(Bridge.pose(0, both, 0.5).origin.y, Bridge.DECK_Y))
	var smooth := true
	for shape in [-1, 0, 1]:
		for i in 41:
			var t := i / 40.0
			var up := Bridge.pose(shape, Bridge.HIGH_OUT, t)
			var down := Bridge.pose(shape, Bridge.HIGH_IN, 1.0 - t)
			smooth = smooth and is_equal_approx(up.origin.y, down.origin.y) and up.basis.z.y <= 0.0001 and down.basis.z.y >= -0.0001
			if i in [0, 40]:
				smooth = smooth and up.basis.y.is_equal_approx(Vector3.UP)
	check("lasten lutar med rampen och står plant i skarvarna", smooth)
	var timing := true
	for steps in [4, 6, 8, 10]:
		for early in [true, false]:
			timing = timing and Bridge.progress(1 if early else 0, 0.0, steps, early) == 0.0 and Bridge.progress(steps - 1, 1.0, steps, early) == 1.0 \
				and Bridge.progress(steps, 0.5, steps, early) == 1.0
	check("samma överlämning även vid snabba band, omvänd byggordning och kö", timing)
	var all_fit := true
	for item in B.ITEMS:
		var model: String = "item_" + item
		var bounds := Models.cargo_mesh(model if Models.has(model) else "item").get_aabb()
		all_fit = all_fit and is_zero_approx(bounds.position.y) and bounds.end.y + Bridge.FLOOR_Y < Bridge.DECK_Y - Bridge.THICKNESS
	check("alla varumodeller står på bandet och ryms under bron", all_fit)
	var demo = Demo.build("bandbro")
	var c: Vector2i = Demo.BAND_BRIDGE
	var top: Dictionary = demo.world.at(c.x + 5, c.y).inv
	var bottom: Dictionary = demo.world.at(c.x, c.y - 5).inv
	check("brodemot levererar metall och motorer åt öster, koppar norrut", top.size() == 2 and top.get("motor", 0) > 0
		and top.get("metall", 0) > 0 and bottom.size() == 1 and bottom.get("koppar", 0) > 0)

func _junction_tests() -> void:
	print("rörelse och köer i förgreningar")
	for r in 4:
		var g := Grid.new()
		var part := g.add(Grid.make_sorter(0, 0, r, "koppar"))
		var d := Grid.left(r)
		var left := g.add(Grid.make_belt(Grid.DX[d], Grid.DY[d], r))
		var right := g.add(Grid.make_belt(-Grid.DX[d], -Grid.DY[d], r))
		check("bara sorterarens aktiva sida ger en böj, läge %d" % r,
			g.belt_shape(left, null) == 1 and g.belt_shape(right, null) == 0)
		var view := GridView.new()
		view._ready()
		view.setup(g, null)
		view.sync()
		var input := g.add(Grid.make_belt(-Grid.DX[r], -Grid.DY[r], r))
		input.item = "koppar"
		input.prog = Grid.belt_step - 1
		view.sync()
		g.tick(null) # inloppet ligger sist i turordningen, varan ligger kvar ett steg
		var path = view._passes[part.id]
		var start := Vector3(0.5, Bridge.FLOOR_Y, 0.5) - Vector3(Grid.DX[r], 0, Grid.DY[r]) * 0.5
		var first: Vector3 = path.pose(0.0).origin
		var last: Vector3 = path.pose(path.distance_at(g.transport_tick() + 1.0)).origin
		g.tick(null)
		var same: bool = is_same(path, view._passes.get(left.id))
		var after: Transform3D = path.pose(path.length + path.belt_progress(0.0))
		var corner: Transform3D = view.nodes[left.id].transform * Bridge.pose(1, 0, 0)
		var end: Transform3D = path.pose(path.length)
		check("samma last från inlopp genom vänstersväng till böjt band, läge %d" % r,
			same and first.is_equal_approx(start) and last.is_equal_approx(after.origin)
			and end.is_equal_approx(corner) and is_equal_approx(path.belt_progress(1.0), 1.0))
		view.free()

	var s = Game.new_game()
	var g := Grid.new()
	s.world = g
	var view := GridView.new()
	view._ready()
	view.setup(g, s)
	var sorter := g.add(Grid.make_sorter(0, 0, 1, "koppar"))
	var forward := g.add(Grid.make_belt(1, 0, 1))
	var full := g.add(Grid.make_belt(0, -1, 0))
	full.item = "koppar"
	full.prog = Grid.belt_step
	view.sync()
	g.offer(null, 0, 0, "koppar", 1)
	for i in 12:
		g.tick(null)
	view.animate(0.016, 0.25)
	var path = view._passes[sorter.id]
	var before: Vector3 = path.pose(path.distance_at(g.transport_tick())).origin
	check("röd stopplist och väntande vara i mitten när filtret leder till ett fullt band",
		view.nodes[sorter.id].get_node("Stop").visible and view.junction_waiting(sorter)
		and before.is_equal_approx(Vector3(0.5, Bridge.FLOOR_Y, 0.5)) and forward.item == null)
	var old_rev := g.rev
	var old_power := g.power_rev
	s.set_sorter_filter("floor", sorter.id, "motor")
	check("filterbyte ändrar en enda ruta utan att bygga om elnät eller bandtider",
		g.changes_since(old_rev) == [[g.rev, 0, 0, 1, 1, -1]] and g.power_rev == old_power and g._t_rev == g.rev)
	view.sync()
	g.tick(null)
	view.animate(0.016, 0.0)
	check("filterbyte väcker kön och byter prov utan hopp",
		forward.item == "koppar" and sorter.item == null and view.nodes[sorter.id].get_meta("key").contains("motor")
		and not view.nodes[sorter.id].get_node("Stop").visible and is_same(path, view._passes.get(forward.id))
		and path.pose(path.traveled).origin.is_equal_approx(before))
	g.remove(forward.id)
	view.sync()
	check("rivning tar bort den gamla överlämningen", not view._passes.has(forward.id))

	g = Grid.new()
	view.setup(g, null)
	var one := g.add(Grid.make_sorter(0, 0, 1, "koppar"))
	var two := g.add(Grid.make_splitter(1, 0, 1))
	var closed := g.add(Grid.make_belt(2, 0, 1))
	closed.item = "metall"
	var out := g.add(Grid.make_belt(1, -1, 0))
	view.sync()
	g.offer(null, 0, 0, "motor", 1)
	g.tick(null)
	var chain = view._passes.get(out.id)
	check("två växlar i samma steg följer den lediga grenen förbi det fulla bandet",
		chain != null and chain.legs.size() == 2 and one.item == null and two.item == null
		and chain.pose(1).origin.is_equal_approx(Vector3(1, Bridge.FLOOR_Y, 0.5))
		and chain.pose(1.5).origin.is_equal_approx(Vector3(1.375, Bridge.FLOOR_Y, 0.375))
		and chain.pose(2).origin.is_equal_approx(Vector3(1.5, Bridge.FLOOR_Y, 0)))
	g = Grid.new()
	view.setup(g, null)
	var split := g.add(Grid.make_splitter(0, 0, 1))
	var target := g.add(Grid.make_sink(0, 1, 0, "depot"))
	view.sync()
	g.offer(null, 0, 0, "motor", 1)
	g.tick(null)
	view.animate(0.016, 0.0)
	check("varan syns på väg in i ett direktanslutet lager", view._deliveries.size() == 1 and target.inv.motor == 1
		and GridView.belt_gates(g, target).size() == 1 and split.item == null)
	for i in Grid.belt_step:
		g.tick(null)
	view.animate(0.016, 0.0)
	check("leveransen ligger inte kvar som en extra vara", view._deliveries.is_empty() and target.inv.motor == 1)
	g = Grid.new()
	view.setup(g, null)
	var west := g.add(Grid.make_bridge(-1, 0))
	var center := g.add(Grid.make_splitter(0, 0, 1))
	var east := g.add(Grid.make_bridge(1, 0))
	view.sync()
	west.lanes[1] = {"item": "motor", "dir": 1, "prog": Grid.belt_step - 1}
	g.tick(null)
	var ramp = view._passes.get(-east.id)
	check("kort ramp i båda riktningarna mellan delare och hög bro",
		view.nodes[center.id].has_node("Ramp1") and view.nodes[center.id].has_node("Ramp3") and ramp != null
		and ramp.pose(0.0).origin.is_equal_approx(Vector3(0, Bridge.DECK_Y, 0.5))
		and ramp.pose(0.5).origin.is_equal_approx(Vector3(0.5, Bridge.FLOOR_Y, 0.5))
		and ramp.pose(1.0).origin.is_equal_approx(Vector3(1, Bridge.DECK_Y, 0.5)))
	g.remove(west.id)
	view.sync()
	check("den korta rampen följer med vid rivning", not view.nodes[center.id].has_node("Ramp3") and view.nodes[center.id].has_node("Ramp1"))
	g = Grid.new()
	view.setup(g, null)
	g.add(Grid.make_splitter(0, 0, 1))
	var merge := g.add(Grid.make_belt(1, 0, 0))
	g.add(Grid.make_belt(1, 1, 0))
	view.sync()
	g.offer(null, 0, 0, "motor", 1)
	g.tick(null)
	var active = view._passes[merge.id]
	check("ett nytt exemplar av samma vara kan inte ärva föregångarens rörelse",
		view._active_path(merge.id, "motor", g.transport_tick(), g.belt_prog(merge)) == active
		and view._active_path(merge.id, "motor", g.transport_tick() + Grid.belt_step, 0) == null)
	view.free()

	var demo = Demo.build("sortering")
	for i in 120:
		demo.tick()
	var copper: Dictionary = demo.world.at(24, 32).inv
	var motors := []
	for pos in [Vector2i(27, 32), Vector2i(27, 38), Vector2i(30, 35)]:
		var inv: Dictionary = demo.world.at(pos.x, pos.y).inv
		if inv.size() == 1 and inv.has("motor"):
			motors.append(inv.motor)
	check("demot sorterar koppar och fördelar motorer jämnt på de tre andra lagren",
		copper.size() == 1 and copper.get("koppar", 0) > 5 and motors.size() == 3 and motors.max() - motors.min() <= 1, [copper, motors])

func _inside_tests() -> void:
	print("insyn")
	var s = Demo.build("insyn")
	var control = Game.from_bytes(s.to_bytes())
	var a: Dictionary = s.world.at(38, 12)
	var b: Dictionary = s.world.at(38, 19)
	var v: Dictionary = s.get_version(a.module_id, a.version)
	var run := InstanceView.new(s.world, a, v, s)
	var idle := InstanceView.new(s.world, b, v, s)
	check("nästa kol kräver plats för en hel enhet i en buffert på 3,75", not Grid.input_fits(3.69, 22.5) and Grid.input_fits(2.75, 22.5))
	check("insyn visar verklig kopparbrist men inte en tom startbild", run.missing_input() == null and idle.missing_input().item == "koppar")
	var gap: Dictionary = s.world.input_gap(b, "koppar", s)
	check("insynsdemot har en motorlinje i drift och en med avbrott vid 37, 22",
		a.flow.status == "work" and b.flow.status == "starve" and gap.get("cell") == Vector2i(37, 22), gap)
	check("öppningen skapar inga varor på banden och fyller inte på från provkörningen",
		run.grid.transport_tick() < 0 and run.meter.received.is_empty()
		and not run.grid.entities.any(func(e): return (e.kind == "source" and e.role == "test") or (e.kind == "belt" and e.item != null)))
	var steel: float = floorf(a.flow.inbuf["3:1"])
	var counter := 0
	var last: float = a.flow.outacc.get("1:3|motor", 0.0)
	for i in 300:
		s.tick()
		control.tick()
		run.advance(s)
		idle.advance(s)
		var amount: float = a.flow.outacc["1:3|motor"]
		if amount < last:
			counter += 1
		last = amount
	var inlet: Dictionary = run.grid.at(-1, 1)
	check("den arbetande kopian matar bara in öppningslagret och verkliga leveranser",
		inlet.emitted > 0 and inlet.emitted + inlet.stock == steel + run.meter.received.get("3:1", 0))
	check("uträkningen följer lyckade avlämningar vid den egna porten",
		counter > 0 and run.meter.shipped.get("1:3|motor", 0) == counter and run.elapsed_ticks() == 300)
	check("samma ritning utan koppar står helt still och visar inga motorer",
		idle.meter.shipped.is_empty() and idle.meter.steps == 0 and idle.grid.transport_tick() < 0)
	check("tittaren påverkar varken kontrollsumman eller sparade varor",
		s.checksum() == control.checksum() and s.store == control.store and control.world.meters.is_empty())
	var fix = s.build("floor", {"kind": "belt"}, 37, 22, 0)
	for i in 300:
		s.tick()
		idle.advance(s)
		run.advance(s)
	check("spelaren når luckan och kan få igång den nedre linjen med ett enda band",
		fix == null and idle.meter.steps > 0 and idle.meter.received.get("3:3", 0) > 0
		and idle.meter.shipped.get("1:3|motor", 0) > 0, [fix, b.flow, idle.meter.received])
	run.detach()
	idle.detach()
	run.free()
	idle.free()
	check("en stängd vy lämnar inga mätare i världen", s.world.meters.is_empty())

	# Fristående kopia med exakt styrd matning, hastighet och mottagare.
	var g := Grid.new()
	var unit := Grid.make_instance(a.module_id, a.version, 0, 0, 0, v.frame)
	g.add(unit)
	var inside := InstanceView.new(g, unit, v, s)
	check("fel råvara och fel riktning räknas inte",
		not g.offer(s, 0, 0, "koppar", 1) and not g.offer(s, 0, 0, "metall", 2) and inside.meter.received.is_empty())
	for i in 5:
		g.offer(s, 0, 0, "metall", 1)
		g.offer(s, 0, 1, "koppar", 1)
	check("fulla portar räknar bara det som fick plats", inside.meter.received == {"3:1": 3, "3:3": 3})
	unit.pw = 0.0
	g.tick(s)
	inside.advance(s)
	check("utan el finns insatsvarorna kvar och inget band rullar", unit.flow.status == "noel" and inside.meter.steps == 0)
	unit.pw = 0.5
	for i in 20:
		g.tick(s)
		inside.advance(s)
	check("halv effekt ger exakt tio arbetssteg på tjugo tick", inside.meter.steps == 10 and inside.grid.transport_tick() == 9)
	unit.pw = 1.0
	unit.flow.outacc["1:3|motor"] = Grid.out_cap(v.card.outputs[0].rate)
	g.tick(s)
	inside.advance(s)
	check("blockerat utlopp stoppar insidan utan påhittad leverans", unit.flow.status == "block" and inside.meter.steps == 10 and inside.meter.shipped.is_empty())
	g.add(Grid.make_belt(5, 1, 1))
	g.tick(s)
	inside.advance(s)
	check("första varan ut räknas även när kön släpper före nästa arbetssteg",
		inside.meter.shipped == {"1:3|motor": 1} and inside.meter.steps == 10 and g.at(5, 1).item == "motor")
	unit.version += 1
	check("uppgradering eller utbytt kopia stänger gammal insyn", not inside.matches(unit) and not inside.matches(a))
	inside.detach()
	inside.free()
	check("inga träd söks utanför världskanten", s.plant_kind(B.WORLD_X1 + 80, 46) == "")

func _hall_merge_tests() -> void:
	# Tre lika snabba band som möts får turas om även när utbandet är fullt.
	var g := Grid.new()
	var items := ["metall", "koppar", "kol"]
	for d in 3:
		g.add(Grid.make_source(-2 * Grid.DX[d], -2 * Grid.DY[d], d, items[d], "test", 0, 0, 0))
		g.add(Grid.make_belt(-Grid.DX[d], -Grid.DY[d], d))
	var merge := g.add(Grid.make_belt(0, 0, 1))
	var sink := g.add(Grid.make_sink(1, 0, 1, "test"))
	gticks(g, B.TICKS_PER_MIN)
	var counts: Array = items.map(func(item): return sink.counts.get(item, 0))
	check("tre band som går ihop delar på hela kapaciteten", counts.min() >= 39 and counts.max() - counts.min() <= 1, counts)
	check("en ny ritning ärver inte förra körningens turordning", merge.has("merge_from") and not Grid.clean_copy([merge])[0].has("merge_from"))

	# Fem plåtlinjer mynnar på samma band. I ett gammalt utkast överlevde
	# bara de två inportarna i mitten när de andra linjerna blev utan tur.
	var s = Demo.floor_phase()
	var frame := Vector2i(10, 8)
	var ports := [{"edge": 3, "offset": 1, "dir": "in", "item": "metall"}, {"edge": 1, "offset": 3, "dir": "out", "item": null}]
	var card := {"inputs": [{"port": "3:1", "item": "metall", "rate": 120.0}], "outputs": [{"port": "1:3", "item": "plat", "rate": 120.0}],
		"machines": 5, "cost": {"plat": 53}, "box": Grid.box_size(frame)}
	s.library.append({"id": "test_plat", "name": "Plåt", "versions": [{"frame": frame, "ports": ports, "level": 1, "entities": [], "card": card}]})
	s.unlocks.append("hall")
	s.new_hall()
	s.bench.frame = Vector2i(27, 24)
	s.bench.ports = [{"edge": 1, "offset": 7, "dir": "out", "item": null}]
	g = s.bench.grid
	s.sync_bench_ports()
	for y in [0, 5, 10, 14, 18]:
		g.add(Grid.make_instance("test_plat", 1, 7, y, 0, frame))
		for x in 7:
			g.add(Grid.make_belt(x, y, 1))
		for x in range(12, 15):
			g.add(Grid.make_belt(x, y + 1, 1))
	for y in range(1, 20):
		g.add(Grid.make_belt(15, y, 2 if y < 7 else (0 if y > 7 else 1)))
	for x in range(16, 27):
		g.add(Grid.make_belt(x, 7, 1))
	for off in [10, 14]:
		s.place_port(-1, off, "in", "metall")
	var add: Array = s.missing_hall_inputs()
	check("bara tre lediga band till en känd inport föreslås", add.map(func(p): return p.offset) == [0, 5, 18] and add.all(func(p): return p.edge == 3 and p.item == "metall"), add)
	check("ett inaktuellt förslag lämnar hallen orörd", s.add_hall_inputs(hash(add) + 1) != null and s.bench.ports.size() == 3)
	check("komplettera en gång utan att ersätta spelarnas portar", s.add_hall_inputs(hash(add)) == null and s.missing_hall_inputs().is_empty() and s.bench.ports.size() == 6)
	s.place_port(20, -1, "in", "koppar")
	var result: Dictionary = s.seal("Fem linjer")
	check("hallen förseglas med bara den fristående kopparporten inaktiv", result.has("module_id") and result.removed.size() == 1, result)
	if result.has("module_id"):
		var v = s.get_version(result.module_id, 1)
		check("alla fem metallinportar har flöde trots det gemensamma utbandet", v.ports.size() == 6 and v.card.inputs.size() == 5 and v.card.inputs.all(func(p): return p.item == "metall" and p.rate > 0), v.card.inputs)
		# En nyöppnad insyn startar med tomma band inuti, även om den
		# förseglade hallen redan producerar från sin riktiga buffert.
		var outer := Grid.new()
		var unit := outer.add(Grid.make_instance(result.module_id, 1, 0, 0, 3, v.frame))
		for row in v.card.inputs:
			unit.flow.inbuf[row.port] = 2.0
		var inside := InstanceView.new(outer, unit, v, s)
		outer.tick(s)
		inside.advance(s)
		check("en fungerande hall får ingen bristvarning från den återskapade matningen", unit.flow.status == "work" and inside.missing_input() == null
			and inside.view.playback and inside.grid.entities.any(func(e): return e.kind == "instance" and e.flow.status == "starve"))
		unit.flow.inbuf["3:18"] = 0.0
		outer.tick(s)
		var missing = inside.missing_input()
		check("insyn hittar rätt inport även när alla fem tar samma vara", missing != null and missing.port == "3:18")
		unit.flow.inbuf["3:18"] = 1.0
		outer.tick(s)
		check("bristvarningen upphör när rätt port får en vara", unit.flow.status == "work" and inside.missing_input() == null)
		inside.detach()
		inside.free()
		s = Game.from_text(s.to_text())
		s.open_module(result.module_id)
		check("den inaktiva porten finns kvar på ritningen efter sparning", s.bench.ports.size() == 7 and s.bench.ports.any(func(p): return p.item == "koppar") and s.missing_hall_inputs().is_empty(), s.bench.ports)

func _hall_tests() -> void:
	print("hallen")
	_hall_merge_tests()
	var s = Demo.floor_phase()
	var m1 = s.get_module("m1")
	var c1: Dictionary = m1.versions[-1].card
	var rate1: float = c1.outputs[0].rate
	check("hallen kräver forskning", s.new_hall() == "Forska fram Hallen först (F).")
	check("en container går inte att ställa på ett vanligt ritbord",
		s.build("bench", {"kind": "copy", "module_id": "m1"}, 0, 0, 0, false) == "Containrar ställs i världen, eller i en hall på ritbordet.")
	var store0: Dictionary = s.store.duplicate()
	Demo.hall_draft(s)
	check("hallens ritbord har en större ram", s.bench.frame == B.HALL_START and s.max_frame() == Vector2i(B.HALL_W, B.HALL_H) and s.bench_level() == 2, s.bench.frame)
	# två portar i samma par i kanten krockar, och felet nämner dem vid namn
	var ports0: Array = s.bench.ports.duplicate(true)
	s.bench.ports.append({"edge": 1, "offset": 12, "dir": "in", "item": "koppar"})
	s.bench.ports.append({"edge": 1, "offset": 13, "dir": "in", "item": "kisel"})
	var pe: Dictionary = s.seal("x")
	check("portkrocken pekar ut portarna", s.clashing_ports().size() == 2 and str(pe.get("error", "")).begins_with("Koppar (inport) och Kisel (inport) hamnar"), pe)
	s.bench.ports = ports0
	check("utan krock finns inga utpekade portar", s.clashing_ports().is_empty())
	var insts: Array = s.bench.grid.entities.filter(func(e): return e.kind == "instance")
	check("två containrar står på ritbordet och kostade ingenting", insts.size() == 2 and s.store == store0 and insts[0].w == 5 and insts[0].h == 4, s.store)
	check("vanliga maskiner går inte att ställa i en hall",
		str(s.build("bench", {"kind": "machine", "mtype": "press"}, 12, 12, 1, false)).begins_with("I en hall ställer du containrar, band och slutmonteringen."))
	check("slutmonteringen kräver forskning", s.build("bench", {"kind": "machine", "mtype": "slutmontering"}, 12, 10, 1, false) == "Inte upplåst ännu.")
	check("ramen kan växa till hallens mått", s.set_frame(30, 24) == null and s.bench.frame == Vector2i(30, 24) and s.set_frame(20, 16) == null)
	ticks(s, B.TICKS_PER_MIN)
	check("containrarna går på ritbordet", insts[0].flow.status == "work" and insts[1].flow.status == "work", insts[0].flow)
	var r: Dictionary = s.seal("")
	check("hallen går att försegla", r.has("module_id"), r)
	var hid: String = r.get("module_id", "")
	var hall = s.get_module(hid)
	var hv: Dictionary = hall.versions[-1]
	var total := 0.0
	for o in hv.card.outputs:
		total += o.rate
	check("hallen ger lika mycket som sina två containrar", hv.card.outputs.size() == 2 and abs(total - 2 * rate1) < 0.5, [hv.card.outputs, rate1])
	var belts: Array = hv.entities.filter(func(e): return e.kind == "belt")
	check("hallen kostar sina containrar och sina band", hv.card.cost == Grid.add_cost(Grid.bom(belts), c1.cost, 2), hv.card.cost)
	check("hallen räknar maskinerna genom nivåerna", hv.card.machines == 2 * int(c1.machines) and s.module_level(hid) == 2 and s.module_level("m1") == 1, hv.card.machines)
	check("lådan är halva ramen: 10 × 8", hv.card.box == Vector2i(10, 8) and hall.name == "Motorhall", [hv.card.box, hall.name])
	check("en hall kan inte stå i en hall", s.build("bench", {"kind": "copy", "module_id": hid}, 10, 9, 0, false) == "En hall kan inte stå i en hall.")
	check("en riven container på ritbordet ger inget tillbaka", s.remove_at("bench", 3, 1, false) == null and s.store == store0 and s.bench.grid.at(3, 1) == null, s.store)
	s.open_module(hid)
	check("hallen öppnas på ritbordet med sina containrar", s.bench_level() == 2 and s.bench.frame == B.HALL_START
		and s.bench.grid.entities.filter(func(e): return e.kind == "instance").size() == 2)
	# ute i världen
	s.store = Grid.add_cost(hv.card.cost, {"plat": 500, "trad": 500})
	check("hallen ställs ut och kostar det kortet säger", s.place_copy(hid, 40, 40, 0, false) == null
		and s.store.keys().all(func(k): return s.store[k] == (500 if k in ["plat", "trad"] else 0)), s.store)
	var hi = s.world.at(40, 40)
	check("hallen är en byggnad på 10 × 8 rutor", hi != null and hi.kind == "instance" and hi.w == 10 and hi.h == 8 and s.world.at(49, 47) == hi)
	check("hallen drar el för alla sina maskiner", s.power_demand_of(hi) == hv.card.machines * B.POWER_MACHINE_KW, s.power_demand_of(hi))
	for k in 4:
		s.world.add(Grid.make_source(39, 40 + k, 1, "metall" if k % 2 == 0 else "koppar", "test", 0, 0, 0))
	var sk1 = s.world.add(Grid.make_sink(50, 41, 1, "test"))
	var sk2 = s.world.add(Grid.make_sink(50, 43, 1, "test"))
	Demo.power_all(s)
	ticks(s, B.TICKS_PER_MIN * 2)
	var n0: int = int(sk1.counts.get("motor", 0)) + int(sk2.counts.get("motor", 0))
	ticks(s, B.TICKS_PER_MIN * 2)
	var n1: int = int(sk1.counts.get("motor", 0)) + int(sk2.counts.get("motor", 0))
	check("hallen i världen levererar ur båda portarna", abs((n1 - n0) / 2.0 - total) < 1.5 and sk1.counts.get("motor", 0) > 0 and sk2.counts.get("motor", 0) > 0, [n0, n1, total])
	var s2 = Game.from_bytes(s.to_bytes())
	check("hallen sparas och läses in", s2 != null and s2.bench_level() == 2 and s2.checksum() == s.checksum() and s2.module_level(hid) == 2)
	check("kommandot för en ny hall godkänns", Game.valid_cmd(cmd("new_hall", [], s.player)))
	# vågen går genom nivåerna: containern ändras, hallen följer med
	s.store = {"plat": 500, "trad": 500}
	s.open_module("m1")
	check("containern öppnas som en vanlig ritning", s.bench_level() == 1 and s.max_frame().x < B.HALL_W)
	s.build("bench", {"kind": "belt"}, 6, 6, 1, false)
	var plan: Dictionary = s.seal().preview
	check("förhandsvisningen ändrar inget i fabriken", hall.versions.size() == 1 and m1.versions.size() == 1 and hi.pending == null)
	check("förhandsvisningen tar med de två containrarna i hallen", plan.halls.size() == 1 and plan.halls[0].copies == 1 and plan.halls[0].total == Grid.add_cost({}, B.LOGISTICS_COST.belt, 2))
	check("kostnaden summerar fristående kopior och hallar", plan.all_cost == Grid.add_cost({}, B.LOGISTICS_COST.belt, plan.copies + 2))
	check("varje uppgraderbar kopia har position och egen kostnad", plan.locations.size() == plan.copies and plan.halls[0].locations[0].x == hi.x and plan.halls[0].locations[0].cost == plan.halls[0].total)
	var later = Game.from_bytes(s.to_bytes())
	later.world.remove(hi.id)
	var price := later.price_preview(plan.module_id, plan.next, plan.stamp, plan.removed, plan.halls) as Dictionary
	check("riven hall tas bort från priset utan nytt prov", price.halls[0].copies == 0 and price.all_cost == plan.total)
	check("containern förseglas om", s.apply_reseal(plan, "update") == "m1" and m1.versions.size() == 2)
	check("hallen får en ny version med den nya containern", hall.versions.size() == 2
		and hall.versions[-1].entities.filter(func(e): return e.kind == "instance").all(func(e): return e.version == 2) and hi.pending == 2, hall.versions.size())
	check("hallens nya kort kostar två band till", Grid.cost_diff(hall.versions[-1].card.cost, hv.card.cost) == Grid.add_cost({}, B.LOGISTICS_COST.belt, 2),
		Grid.cost_diff(hall.versions[-1].card.cost, hv.card.cost))
	ticks(s, 60)
	check("hallen i världen uppgraderas av vågen", hi.version == 2 and hi.pending == null, [hi.version, hi.pending])
	# en ändring som flyttar portarna: hallen kan inte följa med och står kvar
	Demo.load_bench(s, true)
	var warning: Dictionary = s.seal().preview
	check("nya porten och hallen som inte ger något visas innan beslut", warning.new_ports > 0 and warning.halls[0].get("issue") == "ports" and warning.all_cost == warning.total)
	check("containern får en tredje inport", s.apply_reseal(warning, "update") == "m1" and m1.versions.size() == 3)
	check("hallen står kvar när den inte fungerar med den nya containern", hall.versions.size() == 2 and hi.pending == null
		and s.messages[-1].text.contains("ger ingenting"), s.messages[-1].text)
	s.open_module(hid)
	check("på ritbordet öppnas hallen med containrarna den förseglades med", s.bench.grid.entities.filter(func(e): return e.kind == "instance").all(func(e): return e.version == 2))
	check("äldre innehåll hittas även utan ny hallversion", s.old_parts(hall.versions[-1]) == ["m1"])
	check("byte av container påverkar bara hallens utkast", s.refresh_part("m1") == null and s.old_parts({"entities":s.bench.grid.entities}).is_empty()
		and s.old_parts(hall.versions[-1]) == ["m1"] and hi.version == 2)
	check("fel utkast kan inte publiceras från en gammal förhandsvisning", s.confirm_reseal("update", warning.stamp) != null and hall.versions.size() == 2)

func _rotation_tests() -> void:
	var s = Demo.floor_phase()
	var m := {"w": 6, "h": 3, "parts": [
		{"t": {"kind": "drill"}, "x": 0, "y": 0, "rot": 1},
		{"t": {"kind": "belt"}, "x": 2, "y": 0, "rot": 1},
		{"t": {"kind": "vatska", "vt": "fraktionator"}, "x": 3, "y": 1, "rot": 0}]}
	var original := m.duplicate(true)
	var turned := m
	for turns in 4:
		var q: Dictionary = turned.parts[0]
		var b: Dictionary = turned.parts[1]
		var fluid: Dictionary = turned.parts[2]
		var e := Grid.make_drill(q.x, q.y, q.rot, "metall")
		e.far_outlet = q.t.get("far_outlet", false)
		var f := Grid.make_fluid(fluid.t.vt, fluid.x, fluid.y, fluid.rot)
		check("borrutloppet följer sitt band vid %d°" % (90 * turns), Grid.machine_output_cell(e) == Vector2i(b.x, b.y) and e.rot == b.rot, turned)
		check("fraktionatorns mått stämmer med förhandsvisningen vid %d°" % (90 * turns), Vector2i(f.w, f.h) == Game.tool_size(fluid.t, fluid.rot, s)
			and f.x + f.w <= turned.w and f.y + f.h <= turned.h and turned == s.turned_template(m, turns))
		turned = s.turned_template(turned, 1)
	check("fyra kvartsvarv återställer hela mallen och originalet är orört", turned == original and m == original)

	s.unlocks.append_array(["mall", "lager"])
	s.world = Grid.new()
	s.player = Vector2(37.5, 26.5)
	s.templates.append({"id": "turn", "name": "Lager", "w": 2, "h": 1, "parts": [
		{"t": {"kind": "lager"}, "x": 0, "y": 0, "rot": 1}, {"t": {"kind": "belt"}, "x": 1, "y": 0, "rot": 1}]})
	var cmd := {"op": "stamp", "a": ["turn", 35, 25], "pos": s.player, "car": false}
	check("ursprungligt stämpelkommando fungerar fortfarande", Game.valid_cmd(cmd))
	cmd.a.append(4)
	check("ogiltiga vridningar avvisas", not Game.valid_cmd(cmd))
	cmd.a[3] = 1
	check("en vriden stämpel ger de byggplatser som visas", s.stamp_fit("turn", 35, 25, 1) == 2 and Game.valid_cmd(cmd)
		and s.exec_cmd(cmd) == null and s.sites.size() == 2 and s.site_at(35, 26).rot == 2 and s.site_at(36, 25) == null, s.sites)
	s.store = {"plat": 10}
	s = Game.from_text(s.to_text())
	check("ett vridet lager byggs i vald riktning efter laddning", s.build_site(35, 25) == null and s.world.at(35, 25).rot == 2 and s.templates[0].parts[0].rot == 1)
	s.world.add(Grid.make_fluid("fraktionator", 40, 30, 0))
	s.world.at(40, 30).rot = 1
	var old: Dictionary = s.to_dict()
	old.erase("building_rotation")
	var loaded = Game.from_dict(old)
	var part = loaded.world.at(40, 30)
	check("äldre fraktionatorer ligger kvar på 3 × 2 rutor", part.rot == 0 and part.w == 3 and part.h == 2)

func _mall_tests() -> void:
	print("ritningsstämpeln")
	_rotation_tests()
	var s = Demo.floor_phase()
	check("stämpeln kräver forskning", s.save_template(29, 9, 34, 10, "") == "Forska fram Ritningsstämpeln först (F).")
	for u in ["mall", "robot", "lager"]:
		s.unlocks.append(u)
	check("ett tomt område ger ett besked", str(s.save_template(0, 40, 3, 43, "")).begins_with("Det finns inget att spara"))
	check("ett för stort område ger ett besked", str(s.save_template(0, 0, 30, 5, "")).begins_with("Området är för stort"))
	check("ett område sparas som en mall", s.save_template(34, 10, 29, 9, "Borr med band") == null and s.templates.size() == 1)
	var m: Dictionary = s.templates[0]
	check("mallen har borren och de fem banden", m.parts.size() == 6 and m.w == 6 and m.h == 2 and m.name == "Borr med band"
		and m.parts.filter(func(q): return q.t.kind == "drill").size() == 1, m)
	check("mallen kostar sina delar", s.template_cost(m) == Grid.add_cost(B.LOGISTICS_COST.drill, B.LOGISTICS_COST.belt, 5), s.template_cost(m))
	# en plats med malm där hela mallen får plats, med fritt under
	var c = null
	for y in range(B.OLD_WORLD.position.y, B.OLD_WORLD.end.y - 12):
		for x in range(B.OLD_WORLD.position.x, B.OLD_WORLD.end.x - 8):
			s.player = Vector2(x + 3.0, y + 4.5)
			if s.stamp_fit("t1", x, y) == 6 and s.world.is_free(x, y + 2, 6, 9):
				c = Vector2i(x, y)
				break
		if c != null:
			break
	check("det finns en plats för mallen", c != null)
	if c == null:
		return
	s.player = Vector2(60.0, 80.0)
	check("stämpeln måste vara inom räckhåll", s.stamp("t1", c.x, c.y) == "För långt bort – gå närmare.")
	s.player = Vector2(c.x + 3.0, c.y + 4.5)
	var store0: Dictionary = s.store.duplicate()
	check("stämpeln lägger ut byggplatser utan att kosta något", s.stamp("t1", c.x, c.y) == null and s.sites.size() == 6 and s.store == store0
		and s.world.at(c.x, c.y) == null, s.sites.size())
	check("samma plats kan inte stämplas två gånger", s.stamp("t1", c.x, c.y) == "Inget i mallen får plats här." and s.stamp_fit("t1", c.x, c.y) == 0)
	s.store = {"plat": 100, "trad": 100, "motor": 10}
	check("jag bygger en byggplats själv ur ryggsäcken", s.build_site(c.x + 2, c.y) == null and s.world.at(c.x + 2, c.y) != null
		and s.world.at(c.x + 2, c.y).kind == "belt" and s.sites.size() == 5 and s.store.plat == 99, s.store)
	check("en byggplats går att ta bort", s.remove_site(c.x + 3, c.y) == null and s.sites.size() == 4 and s.site_at(c.x + 3, c.y) == null)
	# en ledig lärling bygger resten med varor ur lagret
	check("lagret och lärlingen ställs ut", s.build("floor", {"kind": "lager"}, c.x, c.y + 4, 0) == null and s.buy_robot(c.x + 1, c.y + 5) == null)
	var lg = s.world.at(c.x, c.y + 4)
	ticks(s, 60)
	check("utan material i något lager väntar lärlingen", s.robots[0].state == "nomat" and s.sites.size() == 4, s.robots[0].state)
	Grid.inv_add(lg, "plat", 40)
	Grid.inv_add(lg, "trad", 20)
	var store1: Dictionary = s.store.duplicate()
	var copy = Game.from_bytes(s.to_bytes())
	ticks(s, 700)
	ticks(copy, 700)
	var dr = s.world.at(c.x, c.y)
	check("lärlingen bygger alla byggplatser", s.sites.is_empty() and dr != null and dr.kind == "drill" and s.world.at(c.x + 5, c.y) != null, s.sites.size())
	check("bygget betalas ur lagret, inte ur ryggsäcken", s.store == store1 and int(lg.inv.get("plat", 0)) == 40 - 8 - 3 and int(lg.inv.get("trad", 0)) == 16, [s.store, lg.inv])
	check("lärlingen är ledig igen och bär ingenting", s.robots[0].state == "idle" and Game.carried(s.robots[0]) == 0, s.robots[0])
	check("bandet står åt samma håll som i mallen", int(s.world.at(c.x + 4, c.y).rot) == 1 and int(s.world.at(c.x + 5, c.y + 1).rot) == 2, s.world.at(c.x + 5, c.y + 1))
	check("reglerna går lika på två kopior", copy.checksum() == s.checksum())
	# en lärling med en syssla bygger inte
	s.stamp("t1", c.x, c.y + 7)
	var left: int = s.sites.size()
	s.teach_robot(1, [{"k": "feed", "c": Vector2i(c.x, c.y + 4), "p": Vector2(c.x + 0.5, c.y + 5.4)}])
	ticks(s, 200)
	check("en lärling med en syssla bygger inte", left >= 1 and s.sites.size() == left, [left, s.sites.size()])
	check("alla byggplatser kan tas bort på en gång", s.clear_sites() == null and s.sites.is_empty())
	# materialet får ligga i olika lager: plåten i ett, tråden i ett annat
	check("ett andra lager och en ledig lärling", s.build("floor", {"kind": "lager"}, c.x + 4, c.y + 4, 0) == null and s.buy_robot(c.x + 3, c.y + 6) == null)
	var lg2 = s.world.at(c.x + 4, c.y + 4)
	Grid.inv_add(lg, "trad", -int(lg.inv.get("trad", 0)))
	Grid.inv_add(lg2, "trad", 20)
	var plat0: int = int(lg.inv.get("plat", 0))
	s.stamp("t1", c.x, c.y + 7)
	var left2: int = s.sites.size()
	var copy2 = Game.from_bytes(s.to_bytes())
	ticks(s, 1200)
	ticks(copy2, 1200)
	check("lärlingen hämtar i två lager och bygger", left2 >= 1 and s.sites.is_empty() and int(lg.inv.get("plat", 0)) < plat0 and int(lg2.inv.get("trad", 0)) < 20
		and int(lg2.inv.get("plat", 0)) == 0, [left2, s.sites.size(), lg.inv, lg2.inv, s.robots[1].state])
	check("bygget ur två lager går lika på två kopior", copy2.checksum() == s.checksum())
	Grid.inv_add(lg, "plat", -int(lg.inv.get("plat", 0)))
	s.stamp("t1", c.x, c.y + 10)
	ticks(s, 60)
	check("fattas plåten i alla lager väntar lärlingen", s.sites.is_empty() or s.robots[1].state == "nomat", s.robots[1].state)
	s.clear_sites()
	var s2 = Game.from_bytes(s.to_bytes())
	check("mallarna sparas och läses in", s2 != null and s2.templates.size() == 1 and s2.checksum() == s.checksum())
	var pp: Vector2 = s.player
	check("kommandona för stämpeln godkänns", Game.valid_cmd(cmd("save_template", [1, 2, 3, 4, "x"], pp)) and Game.valid_cmd(cmd("stamp", ["t1", 1, 2], pp))
		and Game.valid_cmd(cmd("build_site", [1, 2], pp)) and Game.valid_cmd(cmd("remove_site", [1, 2], pp)) and Game.valid_cmd(cmd("clear_sites", [], pp))
		and Game.valid_cmd(cmd("delete_template", ["t1"], pp)) and not Game.valid_cmd(cmd("stamp", [1, 1, 2], pp)))
	check("en mall går att ta bort", s.delete_template("t1") == null and s.templates.is_empty() and s.stamp("t1", c.x, c.y + 7) == "Mallen finns inte.")

func _truck_tests() -> void:
	print("lastbilen")
	var s = Demo.floor_phase()
	s.unlocks.append("bil")
	s.unlocks.append("lager")
	s.player = Vector2(20.5, 30.5)
	s.store = {"plat": 200, "trad": 100, "motor": 20, "stal": 20}
	s.build_car()
	check("flaket kräver forskning", s.buy_truck() == "Forska fram Godsfordon först (F).")
	s.unlocks.append("lastbil")
	check("flaket byggs och kostar", s.buy_truck() == null and s.has_truck() and s.store.stal == 10 and s.store.plat == 200 - 30 - 40, s.store)
	check("bara ett flak per bil", s.buy_truck() == "Bilen har redan ett flak.")
	s.build("floor", {"kind": "lager"}, 20, 33, 0, false)
	s.build("floor", {"kind": "lager"}, 40, 60, 0, false)
	var a = s.world.at(20, 33)
	var b = s.world.at(40, 60)
	Grid.inv_add(a, "motor", 90)
	Grid.inv_add(a, "plat", 100)
	check("utan att sitta i bilen går det inte att lasta", s.truck_load(20, 33, "", 0) == "Sätt dig i en flakbil eller skåplastbil först (G)." and s.truck_depot() == null)
	s.toggle_car()
	check("jag sitter i lastbilen", s.in_car)
	s.player = Vector2(20.5, 31.5)
	check("lagret intill hittas från förarplatsen", s.truck_depot() == a)
	check("jag lastar en bunt på flaket", s.truck_load(20, 33, "motor", 20) == null and s.bed().inv.motor == 20 and a.inv.motor == 70, s.bed())
	check("Lasta allt fyller flakets åtta platser", s.truck_load(20, 33, "", 0) == null and Grid.inv_slots(s.bed()) == B.TRUCK_SLOTS
		and Grid.inv_total(s.bed()) + Grid.inv_total(a) == 190, [s.bed(), a.inv])
	check("ett fullt flak säger ifrån", s.truck_load(20, 33, "", 0) == "Flaket är fullt.")
	var on_bed: int = Grid.inv_total(s.bed())
	check("lastbilen måste stå nära lagret", s.truck_unload(40, 60, "", 0) == "Kör närmare lagret.")
	s.player = Vector2(40.5, 58.0)
	check("jag lossar allt i det andra lagret", s.truck_unload(40, 60, "", 0) == null and Grid.inv_total(s.bed()) == 0 and Grid.inv_total(b) == on_bed, b.inv)
	check("ett tomt flak säger ifrån", s.truck_unload(40, 60, "", 0) == "Flaket är tomt.")
	var bag: int = s.store.plat
	check("ryggsäcken läggs på flaket", s.truck_put("plat", 20) == null and s.bed().inv.plat == 20 and s.store.plat == bag - 20, s.bed())
	check("och tas tillbaka från flaket", s.truck_take("plat", 0) == null and s.store.plat == bag and Grid.inv_total(s.bed()) == 0)
	# i nätspel har varje spelare sitt eget flak
	var p2 := Vector2(40.5, 58.0)
	check("en gäst utan flak kan inte lasta", s.exec_cmd(cmd("truck_load", [40, 60, "", 0], p2, 2, true)) == "Bilen har inget flak.")
	s.store.stal = 10
	s.exec_cmd(cmd("buy_truck", [], p2, 2, true))
	s.exec_cmd(cmd("truck_load", [40, 60, "motor", 20], p2, 2, true))
	check("gästens flak är skilt från mitt", s.beds.has(2) and int(s.beds[2].inv.get("motor", 0)) == 20 and Grid.inv_total(s.bed()) == 0, s.beds)
	var s2 = Game.from_bytes(s.to_bytes())
	check("flaken sparas och läses in", s2 != null and s2.checksum() == s.checksum() and s2.beds.has(2))
	# släpet: följer efter framåt, viker sig vid backning, stannar vid stoppet
	var L := 2.0
	var hh := Vector2(0, 0)
	var ax := Vector2(0.3, L).normalized() * L # lite snett bakom
	var bk := Vector2(0, 1)
	for i in 60:
		hh += Vector2(0, -0.1)
		ax = hh + Grid.trailer_dir(hh, ax, bk, 1.1) * L
	check("släpet rätar ut sig när bilen kör framåt", absf(bk.angle_to(ax - hh)) < 0.02, bk.angle_to(ax - hh))
	hh = Vector2(0, 0)
	ax = Vector2(0.05, L).normalized() * L
	var a0: float = absf(bk.angle_to(ax))
	for i in 12:
		hh += Vector2(0, 0.1)
		ax = hh + Grid.trailer_dir(hh, ax, bk, 1.1) * L
	check("släpet viker sig mer och mer när bilen backar", absf(bk.angle_to(ax - hh)) > a0 * 1.5, [a0, bk.angle_to(ax - hh)])
	for i in 150:
		hh += Vector2(0, 0.1)
		ax = hh + Grid.trailer_dir(hh, ax, bk, 1.1) * L
	check("och stannar vid stoppet i stället för att vända sig om", absf(absf(bk.angle_to(ax - hh)) - 1.1) < 0.001, bk.angle_to(ax - hh))
	check("kommandona för flaket godkänns", Game.valid_cmd(cmd("buy_truck", [], p2)) and Game.valid_cmd(cmd("truck_load", [1, 2, "", 0], p2))
		and Game.valid_cmd(cmd("truck_take", ["plat", 20], p2)) and not Game.valid_cmd(cmd("truck_put", ["guld", 1], p2)))

## Det som räknas ut i förväg för fartens skull måste följa med när världen ändras.
func _movement_tests() -> void:
	print("förflyttning i stora fabriker")
	check("alla terrängrutor stämmer med världens regler", Game.terrain == Game.make_terrain())
	var s = Demo.floor_phase()
	var start := Vector2i(B.WORLD_X0 + 1, B.WORLD_Y0 + 1)
	var work := Vector2i(12, 46)
	var to := Vector2(work) + RobotPath.HALF
	var path := RobotPath._search(s, start, to, work)
	var valid := path.size() > 500 and path[-1] == to
	var previous := start
	for p in path:
		var cell := Vector2i(p.floor())
		var span := (cell - previous).length_squared()
		valid = valid and span in [1, 2] and RobotPath._can_step(s, previous, cell)
		previous = cell
	check("lång gångväg passerar fri mark med fria hörn hela vägen", valid, path.size())
	var guest = Game.from_bytes(s.to_bytes())
	check("en annan dator väljer samma väg från kartans kant", RobotPath._search(guest, start, to, work) == path)
	var stop := Vector2i(path[-4].floor()) if valid else Vector2i(11, 45)
	var wall = s.world.add(Grid.make_sink(stop.x, stop.y, 0, "depot"))
	var detour := RobotPath._search(s, start, to, work)
	check("nytillkommet lager spärrar även en lång väg", not detour.is_empty() and not detour.has(Vector2(stop) + RobotPath.HALF))
	s.world.remove(wall.id)
	check("rivet lager lämnar tillbaka gångvägen", RobotPath._search(s, start, to, work) == path)
	var doors := []
	for d in RobotPath.SIDES:
		doors.append(s.world.add(Grid.make_sink(work.x + d.x, work.y + d.y, 0, "depot")))
	check("ingen väg till instängd ruta", RobotPath._search(s, start, to, work).is_empty() and RobotPath._search(s, start, to, work).is_empty())
	s.world.remove(doors.front().id)
	check("öppnad sida låser upp en sparad misslyckad sökning", not RobotPath._search(s, start, to, work).is_empty())
	# Nytt band mellan gamla delar. Jämför varje steg med ett helt nybyggt register.
	var g := Grid.new()
	g.add(Grid.make_source(-1, 0, 1, "metall", "test", 0, 0, 0))
	g.add(Grid.make_belt(0, 0, 1))
	g.add(Grid.make_belt(2, 0, 1))
	g.add(Grid.make_sink(3, 0, 1, "test"))
	g.add(Grid.make_splitter(1, 2, 0))
	g.at(1, 2).item = "koppar"
	gticks(g, 50)
	g.add(Grid.make_belt(1, 0, 1))
	g.add(Grid.make_belt(1, 1, 0))
	var other := Grid.from_data(g.to_data().duplicate(true))
	var same := true
	for i in 120:
		g.tick(null)
		other.tick(null)
		same = same and g.to_data() == other.to_data()
	check("nya band väcker grannar i rätt ordning och behåller varor på väg", same and g.at(1, 2).item == null and g.at(3, 0).counts.get("metall", 0) > 0)
	var Main = load("res://scripts/main.gd")
	var bytes: PackedByteArray = Main.wear_bytes(g.entities)
	var old := g.rev
	var plant = g.add(Grid.make_power("sol", 4, 0))
	g.remove(g.at(1, 0).id)
	Main.patch_wear(bytes, g, g.changes_since(old))
	check("lokalt slitage efter bygge och rivning stämmer med hela bilden", bytes == Main.wear_bytes(g.entities))
	old = g.rev
	g.remove(plant.id)
	Main.patch_wear(bytes, g, g.changes_since(old))
	check("grannens kant syns när kraftverket rivs", bytes == Main.wear_bytes(g.entities))
	var inst = g.add(Grid.make_instance("test", 1, -24, -23, 0, Vector2i(4,4)))
	var before := Vector2i(inst.w, inst.h)
	g.index()
	inst.w += 1
	inst.h -= 1
	g.instance_changed(inst, before)
	check("ändrad containerstorlek uppdaterar exakt de berörda rutorna", g.at(inst.x, inst.y + before.y - 1) == null and g.at(inst.x + before.x, inst.y) == inst)
	var power = Demo.floor_phase()
	power.world = Grid.new()
	var a = power.world.add(Grid.make_power("pole", -18, -8))
	var b = power.world.add(Grid.make_power("pole", -9, -8))
	var c = power.world.add(Grid.make_power("pole", 1, -8))
	var d = power.world.add(Grid.make_drill(-7, -6, 0, "metall"))
	power._tick_power()
	check("elområden över negativa koordinater behåller gränser och byggordning", a.net == b.net and c.net != a.net and d.net == b.net)
	power.world.remove(b.id)
	power._tick_power()
	check("rivning uppdaterar elområden", d.net == -1)

func _speed_tests() -> void:
	print("fart: förhandsuträkningarna följer världen")
	var g := Grid.new()
	var a: Dictionary = g.add(Grid.make_belt(0, 0, 1))
	var b: Dictionary = g.add(Grid.make_belt(1, 0, 1))
	g.index()
	var c: Dictionary = g.add(Grid.make_machine("press", 5, 5, 0))
	var same := func(gr) -> bool:
		var full: Dictionary = Grid.from_data(gr.to_data()).index()
		var inc: Dictionary = gr.index()
		if full.size() != inc.size():
			return false
		for k in full:
			if not inc.has(k) or inc[k].id != full[k].id:
				return false
		return true
	check("rutregistret följer med när något byggs", g._idx_rev == g.rev and same.call(g))
	g.remove(c.id)
	check("och när något rivs", g._idx_rev == g.rev and g.at(5, 5) == null and same.call(g))
	check("ändringarna loggas: bygge, bygge, bygge, rivning", g.changes.size() == 4 and g.changes[0] == [1, 0, 0, 1, 1, -1] and g.changes[3][5] == c.id, g.changes)
	g.touch()
	check("touch loggas som 'allt kan ha ändrats'", g.changes[-1] == [g.rev])
	for i in Grid.CHANGES_MAX + 10:
		g.touch()
	check("loggen växer inte utan gräns", g.changes.size() <= Grid.CHANGES_MAX and g.changes[-1] == [g.rev])
	# bandens mål räknas ut i förväg: det ska märkas direkt när målet rivs, byggs eller vrids
	a.item = "plat"
	gticks(g, Grid.belt_step + 1)
	check("varan går från band till band", a.item == null and b.item == "plat")
	b.item = null
	g.remove(b.id)
	a.item = "plat"
	gticks(g, Grid.belt_step + 3)
	check("utan band framför står varan kvar", a.item == "plat")
	var b2: Dictionary = g.add(Grid.make_belt(1, 0, 3))
	gticks(g, 3)
	check("ett band som pekar mot tar inte emot", a.item == "plat" and b2.item == null)
	b2.rot = 2
	g.touch()
	gticks(g, 2)
	check("efter vridning tar det emot från sidan", a.item == null and b2.item == "plat")
	var pr := g.power_rev
	g.add(Grid.make_belt(9, 9, 0))
	check("ett band rör inte elnätets version", g.power_rev == pr)
	var d: Dictionary = g.add(Grid.make_drill(12, 12, 0, "metall"))
	check("en borr gör det, både byggd och riven", g.power_rev == pr + 1)
	g.remove(d.id)
	check("riven borr räknas också", g.power_rev == pr + 2)

	var s = Demo.floor_phase()
	if not s.has_unlock("lager"):
		s.unlocks.append("lager")
	s.player = Vector2(20.5, 30.5)
	s.store = {"plat": 100}
	var n0: int = s.depots().size()
	s.build("floor", {"kind": "lager"}, 20, 33, 0, false)
	check("lagerlistan får med ett nytt lager", s.depots().size() == n0 + 1 and s.depots()[-1] == s.world.at(20, 33))
	s.world.remove(s.world.at(20, 33).id)
	check("och tappar ett rivet", s.depots().size() == n0)
	s.build("floor", {"kind": "lager"}, 20, 33, 0, false)
	var s2 = Game.from_bytes(s.to_bytes())
	check("lagerlistan gäller den värld som är laddad", s2.depots().size() == n0 + 1 and is_same(s2.depots()[-1], s2.world.at(20, 33)))
	# sparning i bakgrunden: kopian ska ge samma text och inte ändras när spelet går vidare
	var snap: Dictionary = s.snapshot()
	var txt: String = s.to_text()
	check("ögonblicksbilden ger samma spartext", var_to_str(snap) == txt)
	ticks(s, 40)
	s.log_event("build", {"kind": "belt"})
	check("och står still när spelet går vidare", var_to_str(snap) == txt and s.to_text() != txt)
	check("den går att ladda", Game.from_text(var_to_str(snap)) != null)

## Dygnet och malmens modeller. Dygnet är bara stämning: reglerna ska inte märka det.
func _lander_tests() -> void:
	print("månlandaren och slutmonteringen")
	check("månlandaren är sjunde beställningen och kräver slutmonteringen", B.ORDERS[6].item == "manlandare" and B.MACHINES.slutmontering.fixed == "manlandare" and B.research_def("slutmontering").needs == "hall")
	var f = Demo.floor_phase()
	f.unlocks.append_array(["hall", "slutmontering"])
	f.store = {"plat": 400, "trad": 300, "stal": 100, "motor": 60, "kretskort": 40}
	f.player = Vector2(30.5, 20.5)
	check("slutmonteringen går inte att ställa i världen", str(f.build("floor", {"kind": "machine", "mtype": "slutmontering"}, 30, 22, 1, false)).contains("bara i en hall"))
	check("slutmonteringen går inte att ställa på ett vanligt ritbord", str(f.build("bench", {"kind": "machine", "mtype": "slutmontering"}, 2, 2, 1, false)).contains("bara i en hall"))
	Demo.landare_draft(f)
	var sm = f.bench.grid.entities.filter(func(e): return e.kind == "machine")
	check("slutmonteringen står i hallen, fyra gånger fyra rutor", sm.size() == 1 and sm[0].mtype == "slutmontering" and sm[0].w == 4 and sm[0].h == 4 and sm[0].recipe == "manlandare")
	var r: Dictionary = f.seal("Landarhall")
	check("hallen med slutmonteringen går att försegla", r.has("module_id"), r)
	var card: Dictionary = f.get_module(r.get("module_id", "")).versions[-1].card if r.has("module_id") else {}
	var outs: Array = card.get("outputs", [])
	check("hallens kort ger månlandare och räknar maskinen", outs.size() == 1 and outs[0].item == "manlandare" and outs[0].rate >= 1.0 and int(card.get("machines", 0)) == 1, card)
	var w = Demo.build("landare")
	var got := 0
	for e in w.depots():
		got += int(e.get("inv", {}).get("manlandare", 0))
	check("hallen i världen bygger månlandare av delarna", got >= 2, got)
	w.order_idx = 6
	check("sjunde beställningen mäter månlandare", w.current_order().item == "manlandare" and w.current_order().kind == "flow")

func _preflight_tests() -> void:
	var s = Demo.finale(true)
	var progress: int = s.loading_ticks()
	var cargo: Dictionary = s.payload.duplicate(true)
	s._tick_flight()
	check("lastning utan krav på jordprov", progress == 3 * B.TICKS_PER_MIN and s.flight == null and s.payload == cargo)
	s.ice_idx = B.ICE_ORDERS.size()
	s.payload = {"is":range(35), "drivcell":range(19), "kraftmodul":range(14)}
	check("kortaste kön avgör när landaren kan stanna", s.limiting_cargo() == "drivcell" and s.reserve_ticks("drivcell") == 10 * B.TPS
		and Advisor._expedition(s).target == "drivcell")
	for it in B.EXPEDITION:
		s.payload[it] = range(s.payload_goal(it))
	check("tillräckligt vid kajen ger förhandstitt innan allt är ombord", s.limiting_cargo() == "" and s.aboard("is") < 50
		and Advisor._expedition(s).action == "Order book" and Game.Industry.book_available(s))
	check("förhandsvisningen kan inte öppna kajen för industriprojekt", s.industry_choice(1, 0) != null and s.industry.is_empty() and not s.dock_wants("stal"))
	var d: Dictionary = Demo.finale().to_dict()
	d.flight = {"lunar":false}
	var old = Game.from_dict(d)
	old.tick()
	check("äldre jordprov ersätts av riktig avfärd när lasten är klar", old.flight != null and old.flight.approach > 0 and old.first_landing.is_empty())
	var empty = Demo.finale()
	empty.library.pop_back()
	empty.robots.clear()
	empty.tick()
	check("egen press och lärling ombord om båda saknas", empty.flight.plan.has("standard") and empty.flight.plan.onboard)
	var resume = Game.from_text(empty.to_text())
	for i in 1200:
		resume._tick_flight()
	check("även reservlinjen bygger och levererar efter omladdning", resume.flight.finished() and resume.flight.plates(1) == 10 and resume.robots.is_empty())

func _finale_tests() -> void:
	var stats = Game.new().production
	stats.made("plat", 14)
	stats.made("vatten", 2.5)
	for i in B.TPS:
		stats.tick()
	stats.made("trad", 7)
	stats.made("vatten", 1.5)
	stats.shipped("plat")
	check("hela produktionen med sista sekunden, liter skilda från styck", stats.journey_totals() == {"units":21, "litres":4, "shipped":1, "plates":14, "partial":false})
	var s = Demo.finale()
	var pilot: int = s.robots.front().id
	var payload: Dictionary = s.payload.duplicate(true)
	s.play_ms = 7365789
	s.tick()
	check("automatisk avfärd med första lärlingen och egen ritning", s.flight.plan.pilot == pilot and s.flight.plan.name == "Gryning" and s.flight.approach == Game.Moon.DESCENT)
	for i in Game.Moon.DESCENT:
		s._tick_flight()
	check("landning före produktion", s.flight.sim.tick_n == 0 and s.flight.approach == 0)
	for i in 600:
		s._tick_flight()
		if not s.flight.sim.robots.front().carry.is_empty():
			break
	var remote = Game.from_bytes(s.to_bytes())
	var resumed = Game.from_text(s.to_text())
	check("nätanslutning mitt i en hämtning behåller last och gångväg", not remote.flight.sim.robots.front().carry.is_empty() and remote.checksum() == s.checksum())
	for i in 1300:
		if s.flight.plates(1) == 9:
			break
		s._tick_flight()
		resumed._tick_flight()
		remote._tick_flight()
	check("bara plåtar från kopian räknas", s.flight.plates(1) == 9 and s.flight.built > 0 and s.first_landing.is_empty() and s.journey.is_empty())
	for i in 200:
		s._tick_flight()
		resumed._tick_flight()
		remote._tick_flight()
	check("sparning och nät återupptar samma självbygge", remote.checksum() == s.checksum() and resumed.first_landing == s.first_landing and resumed.flight.plates(1) == 10)
	check("automatisk målgång med rätt tid, lärling och ritning", s.flight.finished() and s.first_landing.name == "Gryning" and s.first_landing.pilot == pilot and s.journey.seconds == 7365)
	var before: int = s.tick_n
	var totals: Dictionary = s.journey.duplicate(true)
	s.play_ms += 60000
	for i in 4:
		s.tick()
	check("jordfabriken fortsätter och målgången firas en gång", s.tick_n == before + 4 and s.log.filter(func(e): return e.type == "ten_more_plates").size() == 1 and s.flight.plates(1) == 10 and s.payload == payload)
	var done = Game.from_text(s.to_text())
	check("statistiken vid segern följer sparningen", done.journey == totals and done.journey_stats().seconds < done.play_ms / 1000)
	var d: Dictionary = s.to_dict()
	d.erase("journey")
	d.erase("flight")
	var old = Game.from_dict(d)
	old.tick()
	check("redan vunnet spel utan historik påbörjar inte ny landning", old.flight == null and old.first_landing == s.first_landing and old.journey.is_empty() and old.journey_stats().seconds == 7425)

func _industry_tests() -> void:
	print("Industriepoken")
	var I = Game.Industry
	var s = Demo.finale()
	var pick := cmd("industry_choice", [1, 0], s.player)
	check("bara giltiga val efter månens tionde plåt", Game.valid_cmd(pick) and s.exec_cmd(pick) != null and not Game.valid_cmd(cmd("industry_choice", [3,0], s.player)))
	for i in 950:
		s._tick_flight()
	var stats: Dictionary = s.journey.duplicate(true)
	var old: Dictionary = s.to_dict()
	old.erase("industry")
	s = Game.from_dict(old)
	check("äldre vunnet spel är i fritt bygge", s.industry.is_empty() and not s.dock_wants("stal"))
	check("ett val per version även i nätspel", s.exec_cmd(pick) == null and s.exec_cmd(pick) != null and I.phase(I.active(s)).items == {"stal":500})
	var rate_test := Production.new()
	for i in 40 * B.TPS:
		rate_test.made("motor")
		rate_test.tick()
	rate_test.begin_stage()
	for i in 10 * B.TPS:
		if i % 10 == 0:
			rate_test.shipped("motor")
		rate_test.tick()
	var rates: Vector3 = rate_test.project_rates().motor
	var entire: Vector3 = rate_test.rates(60).motor
	check("ny etapp mäter 120/min direkt och lämnar produktionsgrafen i fred", is_equal_approx(rates.z, 120.0)
		and is_equal_approx(entire.z, 24.0) and rates.x == entire.x and entire.x > 0, [rates, entire])
	var p := B.DELIVERY.position
	var ok := true
	for i in 499:
		ok = ok and s.world.offer(s,p.x,p.y,"stal",1)
	check("bara beställda varor på riktiga kajen", ok and not s.world.offer(s,p.x,p.y,"motor",1) and I.active(s).delivered.stal == 499)
	s.industry_choice(-1, 1)
	check("fritt bygge fryser kvoten och blockerar kajen", not s.world.offer(s,p.x,p.y,"stal",1) and not s.dock_wants("stal"))
	s.industry_choice(0, 2)
	s.industry_choice(-1, 3)
	s = Game.from_text(s.to_text())
	s.industry_choice(1, 4)
	check("två parkerade projekt och exakt antal efter omladdning", s.industry.runs.size() == 2 and s.world.offer(s,p.x,p.y,"stal",1) and not s.world.offer(s,p.x,p.y,"stal",1))
	s.tick()
	check("automatiskt etappbyte stoppar tidigare material", I.active(s).step == 1 and not s.dock_wants("stal") and s.dock_wants("motor"))
	for i in 100:
		s.world.offer(s,p.x,p.y,"motor",1)
	s.tick()
	check("ny nivå med tre val och bevarad månstatistik", s.industry.level == 2 and I.active(s).is_empty() and s.industry.runs.is_empty() and s.journey == stats and s.first_landing.pilot == 1)
	var valid := true
	for level in [1, 2, 3, 4, 5, 6, 7, 25, 100, 1000, 1000000]:
		for client in 3:
			var project: Dictionary = I.offer(level, client)
			valid = valid and project == I.offer(level, client) and project.phases.size() >= 2 and B.LANGS.sv.T.has(project.title)
			for stage in project.phases:
				var total := 0
				for it in stage.items:
					total += stage.items[it]
					valid = valid and (stage.seconds == 0 or stage.items[it] in B.DEPOT_RATES)
					valid = valid and it in B.ITEMS and stage.items[it] > 0
				valid = valid and (stage.seconds == 0 or (stage.seconds <= 600 and total <= B.TICKS_PER_MIN / B.BELT_STEP))
	check("alla kunder får giltiga projekt även långt senare, takterna ryms på ett band", valid)
	s.industry.level = 6
	s.industry_choice(2, s.industry.revision)
	var run: Dictionary = I.active(s)
	run.step = 2
	var goals: Dictionary = I.phase(run).items
	var first: String = goals.keys()[0]
	var last: String = goals.keys()[2]
	for it in goals:
		for j in goals[it]:
			if it != last:
				s.world.offer(s,p.x,p.y,it,1)
	for i in B.TPS:
		I.tick(s)
	check("kräver samtidig drift hos alla tre, ingen överleverans", run.held == 0 and not s.world.offer(s,p.x,p.y,first,1) and I.phase(run).customers.size() == 3)
	for j in goals[last]:
		s.world.offer(s,p.x,p.y,last,1)
	for i in 2 * B.TPS + 3:
		I.tick(s)
	s.industry_choice(-1, s.industry.revision)
	var frozen: Dictionary = run.duplicate(true)
	for i in B.TICKS_PER_MIN:
		I.tick(s)
	check("paus behåller buffert, sekund och intjänad tid", run == frozen and run.held == 2 and run.clock == 3)
	var remote = Game.from_bytes(s.to_bytes())
	for state in [s, remote]:
		state.industry_choice(2, state.industry.revision)
		for i in 61 * B.TPS:
			I.tick(state)
	check("för låg takt pausar klockan, kontrollsumman håller vid återanslutning", run.held > 2 and run.held < 61 and s.checksum() == remote.checksum() and run.delivered[first] == 0)
	for second in 601:
		if s.industry.level == 7:
			break
		for it in goals:
			while I.accepts(s,it):
				if not s.world.offer(s,p.x,p.y,it,1):
					break
		for i in B.TPS:
			I.tick(s)
	check("samproduktion går i mål efter tio intjänade minuter", s.industry.level == 7 and not s.dock_wants(first))
	# Ett parti i taget, precis som lagret med 60 sensorer i spelprovet.
	# Varken ett uppehåll eller den sista minuten får kosta extra varor.
	s.industry.level = 3
	s.industry_choice(0, s.industry.revision)
	run = I.active(s)
	run.step = 1
	ok = I.total(I.phase(run), "sensor") == 60
	for batch in 5:
		for i in 12:
			ok = ok and s.world.offer(s,p.x,p.y,"sensor",1)
		ok = ok and I.coverage(run,"sensor") == 60 and not s.world.offer(s,p.x,p.y,"sensor",1)
		for i in 65 * B.TPS:
			I.tick(s)
		if batch < 4:
			ok = ok and run.held == (batch + 1) * 60 and I.remaining(run,"sensor") == 48 - batch * 12
	check("exakt 60 sensorer räcker till fem minuter även i omgångar", ok and s.industry.level == 4)
	var broken = Demo.industry()
	broken.industry_choice(2, 0)
	broken.remove_at("floor",52,12,false)
	var hint := Advisor.industry_tip(broken, I.active(broken), {}, broken.stock_totals())
	check("visar luckan när is finns men bandet till kajen är brutet", hint.action == "Show gap" and hint.focus.x == 52.5 and hint.focus.y == 12.5)
	broken.world.add(Grid.make_belt(52,12,2))
	var final_belt = broken.world.at(52,15)
	final_belt.item = "stal"
	hint = Advisor.industry_tip(broken, I.active(broken), {}, broken.stock_totals())
	check("gammal vara spärrar just isens kajband", hint.action == "Show line" and hint.focus.id == final_belt.id and hint.text.contains(B.item_name("stal")))
	hint = Advisor.industry_tip(broken, I.active(broken), {"is":Vector3(0,0,120)}, broken.stock_totals())
	check("en annan leverans av samma vara döljer inte stoppet", hint.get("focus", {}).get("id") == final_belt.id)
	var source = broken.world.at(52,11)
	source.inv.stal = 1
	check("töm först lagret som matar fram fel vara", Advisor._wrong_cargo(broken, "is").focus.id == source.id)
	final_belt.item = "is"
	check("rätt vara på bandet ska vara kvar", Advisor._wrong_cargo(broken, "is").is_empty())
	var order: Dictionary = I.offer(3, 1)
	order.step = 1
	I._reset(order)
	var factory = Game.new()
	factory.world = Grid.new()
	factory.library = [{"name":"Motorpar", "versions":[{"card":{"outputs":[{"item":"motor","rate":24.0}]}}]}]
	var shortfall := Advisor.industry_tip(factory, order, {"motor":Vector3(12,0,0)}, {})
	var surplus := Advisor.industry_tip(factory, order, {"motor":Vector3(60,0,0)}, {})
	check("rådgivaren skiljer tillverkning från transport", shortfall.text.contains("48/min") and shortfall.text.contains("Motorpar") and shortfall.text.contains("2 ") and not surplus.text.contains("Motorpar") and surplus.action == "Order book")
	factory.library[0].id = "existing"
	for x in [0, 3, 6]:
		var line := Grid.make_instance("existing", 1, x, 0, 0, Vector2i(4,4))
		line.flow.status = "starve"
		line.flow.reason = "trad"
		factory.world.add(line)
	var restart := Advisor.industry_tip(factory, order, {}, {})
	check("rådgivaren hittar stillastående linje före nybygge", restart.action == "Show line" and restart.has("focus") and restart.text.contains(B.item_name("trad").to_lower()))
	var sat: Dictionary = I.offer(6,0)
	sat.step = 1
	I._reset(sat)
	sat.delivered = {"sondmodul":6, "sensor":5}
	var plan := Advisor.industry_tip(factory, sat, {"sondmodul":Vector3(6,0,6)}, {"is":300})
	check("räknar med den löpande sondlinjen i nästa etapp", plan.action == "Recipes" and plan.target == "motor" and plan.text.contains("300"))
	var demo = Demo.industry()
	demo.industry_choice(2, 0)
	for i in 10 * B.TPS:
		demo.tick()
	var underway := Advisor.industry_tip(demo, I.active(demo), demo.production.rates(60), demo.stock_totals())
	check("rådgivaren tipsar om nästa etapp när isen redan levereras", underway.text.contains(B.item_name("drivcell").to_lower()))
	for i in 2500:
		demo.tick()
		if demo.industry.level == 2:
			break
	check("Frostvikens båda etapper med riktiga lager och band", demo.industry.level == 2 and demo.industry.last == "The Arctic research base" and demo.dock_blocks(demo.world.at(p.x,p.y), "drivcell"))
	var ore = Game.new()
	ore.world = Grid.new()
	var a := Vector2i(1, 1)
	var b := Vector2i(9, 9)
	ore.ore = {a:"metall", b:"metall"}
	ore.ore_cap = {a:1, b:1}
	ore._take_ore(a)
	ore.industry = {"active":0}
	check("enstaka tömda rutor förblir tomma", ore.ore_at(a.x,a.y) == null)
	ore._take_ore(b)
	check("bara en helt slut råvara får nya fyndigheter under kontrakt", ore.ore_at(a.x,a.y) == "metall" and ore.ore_at(b.x,b.y) == "metall")

func _recovery_tests() -> void:
	print("Varor vid ombyggnad")
	var s = Demo.bench_phase()
	s.order_idx = 3
	s.store.metall = B.BAG_CAP
	var seal = s.seal()
	check("första förseglingen tömmer luckorna till full ryggsäck", seal.has("module_id") and s.store.metall == B.BAG_CAP + 40 and s.store.koppar == 40)
	s.open_module("m1")
	var before: Dictionary = s.store.duplicate()
	for i in 300:
		s.tick()
	var part = s.bench.grid.entities.filter(func(e): return e.kind == "machine")[0]
	s.remove_at("bench", part.x, part.y)
	check("provvaror och ritade maskiner ger ingen återbetalning", s.store == before)
	s = Demo.floor_phase()
	s.remove_at("floor",43,13,false)
	for i in 1800:
		s.tick()
	var inst = s.world.at(38,12)
	var original: Dictionary = inst.flow.duplicate(true)
	s.open_module("m1")
	before = s.store.duplicate()
	var preview = s.seal("").preview
	s.apply_reseal(preview, "update")
	s._tick_wave()
	check("uppdateringen bevarar påbörjade satser och färdiga motorer", inst.version == 2 and not original.outacc.is_empty() and original.inbuf == inst.flow.inbuf and original.outacc == inst.flow.outacc and s.store == before)
	s = Game.from_bytes(s.to_bytes())
	inst = s.world.at(38,12)
	var cargo := Grid.contents(inst, s)
	check("buffertar finns kvar vid omladdning", cargo == {"metall":3,"koppar":3,"motor":2}, cargo)
	var moved := Grid.transfer_flow(inst.flow, s.get_version("m1",2).card, {"inputs":[{"port":"2:2","item":"metall"}],"outputs":[]})
	check("flyttad port behåller bråkdelar och stängd port lämnar hela varor", moved.cargo == {"koppar":3,"motor":2} and moved.flow.inbuf["2:2"] == original.inbuf["3:1"])
	s.player = Vector2(37.5,12.5)
	check("ångrad frikopia lämnar bara lasten", s.undo_free_copy("floor",38,12) == null and s.store == Grid.add_cost(before,cargo))
	s = Game.new_game()
	s.player = Vector2(12.5,18.5)
	s.world.add(Grid.make_bridge(16,18))
	s.world.offer(s,16,18,"motor",1)
	s.world.offer(s,16,18,"kol",2)
	s.restore_belt("floor",16,18,1)
	check("ångrad bro behåller rätt fil och lämnar korsande last", s.store.get("kol",0) == 1 and s.world.at(16,18).item == "motor")
	s.remove_at("floor",16,18)
	s.remove_at("floor",16,18)
	check("rivet band lämnar en vara exakt en gång", s.store.get("motor",0) == 1 and s.order_count == 0)
	var m = s.bench.grid.add(Grid.make_machine("montering",6,5,1,"motor"))
	m.inbuf = {"plat":2}
	m.prog = 1
	m.out = 3
	s.unlocks.append("recipe:kretskort")
	before = s.store.duplicate()
	s.set_recipe(m.id, "kretskort")
	s.set_recipe(m.id, "kretskort")
	check("receptbyte tar hand om insats, pågående jobb och resultat en gång", s.store == Grid.add_cost(before, {"plat":3,"trad":3,"motor":3}) and s.order_count == 3, s.store)

func _garage_advice_tests() -> void:
	var s = Game.new_game()
	check("kopparrådet väntar på att metalluckan fylls", not Advisor.suggest(s, "bench").get("parallel", false))
	s.store = {"metall": 10}
	s.load_hatch(-1, 1)
	var copper := Advisor.suggest(s, "bench")
	check("koppar till nästa order medan pressen går", copper.get("parallel", false) and copper.action == "Map" and copper.target == "koppar" and copper.text.contains("15"), copper)
	s.store.koppar = 15
	check("kopparrådet försvinner när ryggsäcken räcker", not Advisor.suggest(s, "bench").get("parallel", false))
	s = Game.new_game()
	s.order_idx = 1
	s.store = {"koppar": 15, "plat": 20}
	var tip := Advisor.suggest(s, "bench")
	check("tråd börjar med band från kopparluckan", tip.action == "Show stop" and tip.target == "koppar" and tip.gap.cell == Vector2i(0, 3), tip)
	Demo.line(s, [Vector2i(0, 3), Vector2i(1, 3)], "bench")
	tip = Advisor.suggest(s, "bench")
	check("efter dragverkets ingång visas trådbandet till Förråd", tip.target == "trad" and tip.gap.cell == Vector2i(3, 3), tip)
	Demo.line(s, [Vector2i(3, 3), Vector2i(8, 3)], "bench")
	check("färdig trådlinje ber om påfyllning", Advisor.suggest(s, "bench").text.contains(B.item_name("koppar").to_lower()))
	s.load_hatch(-1, 3)
	check("fylld kopparlucka ger inget nytt påfyllningsråd", Advisor.suggest(s, "bench").text.contains(B.t("Stores")) and Advisor.suggest(s, "bench").action != "Show stop")
	s = Demo.build("motorstopp")
	var before: String = s.to_text()
	tip = Advisor.suggest(s, "bench")
	check("förbikopplad montering visar plåtbandets sväng", tip.action == "Show stop" and tip.target == "plat" and tip.gap.cell == Vector2i(5,1) and tip.gap.rot == 2 and tip.gap.turn and tip.text.contains(B.t("Stores")), tip)
	check("rådet flyttar inga varor eller band", s.to_text() == before)
	s.set_rot("bench", 5, 1, 2)
	s.store.metall = 0
	s.store.koppar = 0
	tip = Advisor.suggest(s, "bench")
	check("tjugo motorer kräver tjugo metall och trettio koppar trots byggmaterial i väskan", tip.target == "metall" and tip.text.contains("20") and tip.text.contains("30"), tip)
	s.store.metall = 20
	s.store.koppar = 29
	check("bara koppar återstår när metall finns i ryggsäcken", Advisor.suggest(s, "floor").target == "koppar" and Advisor.suggest(s, "floor").text.contains("1 "))
	s.store.koppar = 30
	s.load_hatch(-1, 1)
	s.load_hatch(-1, 3)
	var interruptions := []
	for i in 130 * B.TPS:
		s.tick()
		if s.order_idx == 3:
			break
		if i % (B.TPS / 2) == 0:
			tip = Advisor.suggest(s, "bench")
			if tip.action != "Recipes" or not tip.text.contains(B.t("Stores")):
				interruptions.append(tip)
	check("exakt mängd räcker genom hela motorordern utan falskt stopp", s.order_idx == 3 and interruptions.is_empty(), interruptions.slice(0, 2))
	check("rättad linje går att försegla", s.seal().has("module_id"))
	s = Demo.build("motorstopp")
	var grid = s.bench.grid
	grid.remove(grid.at(5,1).id)
	tip = Advisor.suggest(s, "bench")
	check("en saknad böj får riktningen mot monteringen", tip.gap.cell == Vector2i(5, 1) and tip.gap.rot == 2 and not tip.gap.turn)
	grid.add(Grid.make_splitter(5,1,1))
	check("en gren till monteringen räcker även när huvudbandet går vidare", grid.bench_route("plat", s.bench.frame, "motor").connected)
	s.set_rot("bench", 5, 1, 3)
	check("felvänd delare räknas inte som en anslutning", not grid.bench_route("plat", s.bench.frame, "motor").connected)

func _return_tests() -> void:
	var overview = preload("res://scripts/return_panel.gd")
	var saved = Demo.probe_line()
	var line = saved.world.at(42, 16)
	var stop := {"id":line.id, "x":44.0, "y":17.0, "kind":"starve"}
	var other := {"id":-5, "x":saved.player.x, "y":saved.player.y, "kind":"noel"}
	check("återblicken hittar stopp på orderns linje före närmare fel", overview.priority_stop(saved, [other, stop]) == stop)
	saved.log_event("build", {"kind":"power"})
	saved.log_event("copy_placed", {"module":"removed"})
	check("återblicken hoppar över borttagna ritningar", overview.recent(saved) == B.t("Expanded the power grid"))
	var delivery = Game.new_game()
	delivery.tick_n = 700
	delivery.couriers.append({"kind":"van", "home":12, "id":9, "state":"blocked", "waiting":700})
	check("kort omväg lämnas åt föraren", Advisor.route_tip(delivery).is_empty())
	delivery.tick_n += 5 * B.TPS
	check("stopp i distributionen pekar ut rätt bil", Advisor.route_tip(delivery).get("courier") == 9 and Advisor.route_tip(delivery).get("home") == 12)
	delivery.couriers[0].state = "driving"
	delivery.carriers.append({"id":4, "line":8, "state":"lost"})
	check("en förlorad hållplats leder till rätt linje", Advisor.route_tip(delivery).get("carrier") == 4 and Advisor.route_tip(delivery).get("line") == 8)
	delivery.carriers.clear()
	check("inga vägråd när alla kör igen", Advisor.route_tip(delivery).is_empty())

func _advisor_tests() -> void:
	_return_tests()
	var guide = Game.new_game()
	guide.store = {"motor":40,"stal":20}
	check("inga extra forskningsråd i garaget", Advisor.ready_projects(guide).is_empty() and Advisor.pack_tip(guide).is_empty())
	guide.phase = "floor"
	guide.unlocks.append_array(["floor","lastbil","smaltverk"])
	check("bara öppna projekt med hela kostnaden täckt", "tryck" in Advisor.ready_projects(guide) and "band1" in Advisor.ready_projects(guide) and "band2" not in Advisor.ready_projects(guide) and not Advisor.pack_tip(guide).is_empty())
	guide.start_research("tryck")
	guide.research_paid = {"stal": 4}
	guide.workshop = {"stal": 6}
	guide.store.stal = 9
	var steel_store = guide.world.add(Grid.make_sink(21,16,0,"depot"))
	steel_store.inv = {"stal": 40}
	check("lager räknas inte som ryggsäck", "tryck" not in Advisor.ready_projects(guide))
	guide.store.stal = 10
	var saved_guide: String = guide.to_text()
	check("pågående projekt har förtur när ryggsäcken räcker till resten", Advisor.ready_projects(guide) == ["tryck"] and Advisor._project(guide,"tryck").text.contains("resten") and "tryck" not in Advisor.ready_projects(guide,"tryck") and guide.to_text() == saved_guide)
	guide.research_active = ""
	guide.research_queue = ["tryck"]
	guide.store = Game.PackVan.COST.duplicate()
	guide.unlocks.append("barare")
	check("köråd dubbleras inte och packbilen går att köpa", "tryck" not in Advisor.ready_projects(guide) and Advisor.pack_tip(guide).contains("Bygg en packbil"))
	var steel = Demo.floor_phase()
	check("inget ståltips före smältverket", Advisor.steel_tip(steel).is_empty())
	steel.unlocks.append_array(["kol", "smaltverk"])
	steel.unlocks.erase("lager")
	check("ståltipset visar hur man låser upp lager", Advisor.steel_tip(steel).target == "lager")
	steel.unlocks.append("lager")
	check("en första stållinje får receptet", Advisor.steel_tip(steel).target == "stal")
	var line: Dictionary = steel.containers()[0]
	steel.get_version(line.module_id, line.version).card.outputs = [{"item":"stal", "rate":15.0}]
	var prompt := Advisor.steel_tip(steel)
	check("en utställd stållinje pekas ut för lagring", prompt.get("focus", {}).get("id") == line.id)
	steel.store.stal = 7
	var reserve := Grid.make_sink(48, 23, 0, "depot")
	reserve.inv = {"stal": B.STACK - 7}
	steel.world.add(reserve)
	check("stål i lager och ryggsäck räknas ihop", Advisor.steel_tip(steel).is_empty())
	_garage_advice_tests()
	print("Rådgivaren")
	var s = Game.new_game()
	s.order_count = 6
	s.store = {"plat":6}
	var press = s.bench.grid.entities.filter(func(e): return e.get("recipe") == "plat")[0]
	check("fyra metall återstår efter sex plåtar", Advisor.suggest(s,"floor").text.contains("4"))
	press.inbuf = {"metall":1}
	press.prog = 1
	check("två råvaror i pressen räknas", Advisor.suggest(s,"bench").text.contains("2"))
	press.out = 1
	s.store.metall = 1
	check("färdig plåt och ryggsäcken täcker resten", Advisor.suggest(s,"floor").target != "metall")
	s = Demo.build("motorfel")
	var assembler = s.bench.grid.at(5,1)
	for i in 5:
		s.take_output(assembler.x,assembler.y)
		for j in 600:
			s.tick()
	var gap: Dictionary = s.bench.grid.output_gap("motor",s.bench.frame)
	check("handplock klarar ordern men pekar ut luckan före försegling", s.order_idx == 3 and Advisor.suggest(s,"bench").action == "Show stop" and gap.get("cell") == Vector2i(7,1), gap)
	check("underkänd provkörning förklarar motorstoppet", s.seal().error.contains(B.t("Stores")))
	Demo.line(s,[Vector2i(7,1),Vector2i(9,1),Vector2i(9,3),Vector2i(10,3)],"bench")
	check("åtgärdad utgång går att försegla utan ny order", Advisor.suggest(s,"bench").action == "" and s.seal().has("module_id"))
	s = Game.new_game()
	s.store.metall = 1
	check("fortsätt bryta när den första metallen inte räcker", Advisor.suggest(s, "floor").target == "metall")
	s.store.metall = 10
	s.player = Vector2(12.5, 17.5)
	check("tillräcklig malm vid garaget leder till arbetsbänken", Advisor.suggest(s, "floor").action == "Workbench")
	s.order_idx = 1
	check("andra beställningen pekar ut koppar", Advisor.suggest(s, "floor").target == "koppar")
	s.order_idx = 2
	check("motorer före försegling", Advisor.suggest(s, "bench").target == "motor")
	s = Demo.bench_phase()
	s.order_idx = 3
	check("arbetsbänken kan nu bli en container", Advisor.suggest(s, "bench").text.contains(B.t("Seal the bench")))
	s.seal()
	check("första kopian finns i biblioteket", Advisor.suggest(s, "floor").action == "Library" and s.free_copies == 1)
	s = Demo.floor_phase()
	s.tick()
	s.unlocks.erase("bridge")
	s.unlocks.erase("lager")
	check("bandbro före lager", Advisor.suggest(s, "floor").target == "bro")
	s.unlocks.append("bridge")
	check("forskning föreslår nästa upplåsta projekt", Advisor.suggest(s, "floor").target == "lager")
	s.order_idx = 4
	s.store.motor = 3
	var storage := Grid.make_sink(48, 23, 0, "depot")
	storage.inv = {"motor": 5}
	s.world.add(storage)
	s.research_active = "ugn"
	s.research_paid = {"motor": 7}
	var advice := Advisor.suggest(s, "floor")
	check("rådgivaren skiljer material som finns från levererade delar", advice.target == "ugn" and advice.text.contains("13") and s.research_stock("motor", "ugn") == 15, advice)
	s.research_active = ""
	s.research_paid.clear()
	s.research_done = ["ugn"]
	s.order_idx = 5
	s.research_queue = ["sensor"]
	check("köad forskning får inget nytt startråd", Advisor.suggest(s, "floor").text == B.t("%s is already queued. Check its materials before it starts.") % B.t("Sensor"))
	s.research_queue.clear()
	s.order_idx = 6
	check("rådet följer kraven från tryckkärl till kolfyndigheten", Advisor.suggest(s, "floor").target == "kol")
	s.unlocks.append("kol")
	check("efter kolfyndet leder rådet till smältverket", Advisor.suggest(s, "floor").target == "smaltverk")
	s.order_idx = 7
	check("sista ordern kan peka ut is på kartan", Advisor.suggest(s, "floor").target == "is")
	s.on_deliver(s.world.at(52, 16), "is")
	var before: String = s.to_text()
	advice = Advisor.suggest(s, "floor")
	check("saknad drivcell leder via vätskor och odling till ett skott", advice.text == s.research_block("odling"))
	check("råd ändrar inget i fabriken", before == s.to_text())
	s.unlocks.append_array(["odling", "vatska", "recipe:laser"])
	var bed := Grid.make_bed(39, 31)
	s.world.add(bed)
	s.player = Grid.storage_center(bed)
	s.payload.clear()
	check("vid odlingen går skottrådet före en avlägsen isleverans", Advisor.suggest(s,"floor").target == "savskott")
	bed.plots = [0,0,0,0]
	check("växande bäddar ger ett val om automatisk skörd", Advisor.suggest(s,"floor").target == "skordare")
	bed.fert = B.FERT_SLOW - 1
	s.store.savskott = 1
	advice = Advisor.suggest(s,"floor")
	check("överblivna skott är ett val vid sliten jord", advice.get("parallel", false) and advice.text.contains(B.t("Mulch")), advice)
	s.store.erase("savskott")
	check("inget myllningsråd utan skott", Advisor.suggest(s,"floor").target == "skordare")
	storage.inv.drivcell = 30
	check("färdiga drivceller kan gå före isen", Advisor.suggest(s,"floor").action == "Expedition")
	var fuel_plan := preload("res://scripts/fuel_plan.gd")
	storage.inv.drivcell = 0
	s.unlocks.append_array(["skordare", "plantskola", "lastbil"])
	var cutter: Dictionary = s.world.add(Grid.make_fluid("skordare", 42, 31, 0))
	bed.plots = [-1,-1,-1,-1]
	check("stannad återplantering pekar på skott till skördaren", Advisor.suggest(s,"floor").target == "savbark" and fuel_plan.garden(s).no_shoots == 4)
	cutter.buf.savskott = 4
	bed.plots = [B.GROW_TICKS,0,0,0]
	cutter.st = "full"
	check("full skördare utan utmatning behöver band", fuel_plan.garden(s).blocked == 1)
	var outlet: Dictionary = s.world.add(Grid.make_belt(44, 31, 1))
	check("normal kö vid skördaren ger inget falsklarm", fuel_plan.garden(s).blocked == 0)
	s.world.remove(outlet.id)
	bed.plots = [-1,-1,-1,-1]
	cutter.st = "work"
	var other: Dictionary = s.world.add(Grid.make_fluid("skordare", 42, 34, 0))
	other.st = "nopower"
	var garden := fuel_plan.garden(s)
	check("två skördare räknar bara en bädd och en fungerande räcker", garden.covered == 1 and garden.empty == 4 and fuel_plan.tending(garden) == ""
		and Advisor.suggest(s,"floor").target == "drivcell", garden)
	storage.inv.drivcell = 4
	check("några sparade drivceller betyder inte att linjen är igång", Advisor.suggest(s,"floor").target == "drivcell")
	var plant: Dictionary = s.world.add(Grid.make_fluid("tappverk", 45, 31, 0))
	s._rebuild_fluids()
	plant.st = "work"
	advice = Advisor.suggest(s,"floor")
	check("med bränsle på gång kan spelaren ta provstationen till fältet", advice.target == "aluminium" and advice.get("parallel", false), advice)
	s.world.remove(cutter.id)
	s.world.remove(other.id)
	s.world.remove(plant.id)
	s._rebuild_fluids()
	storage.inv.drivcell = 30
	s.payload = {"is":[0], "drivcell":[0]}
	s.unlocks.append_array(B.research_def("batteri").unlocks)
	storage.inv.laddat = 5
	check("rådet om två laddare visar tillgängliga batterier", Advisor.suggest(s,"floor").text.contains("5 laddade"))
	s.unlocks.append("recipe:kraftmodul")
	s.store.aluminium = 6
	s.store.kretskort = 4
	advice = Advisor.suggest(s,"floor")
	check("en första serie räknar även aluminium och kretskort", advice.get("parallel", false) and advice.target == "kraftmodul" and advice.text.contains("3"), advice)
	s.store.batteri = 4
	s.store.kraftmodul = 2
	s.payload.kraftmodul = range(6)
	var charge := Advisor.ChargePlan.calculate(s)
	check("rådet skiljer mottagna moduler, färdiga moduler, tomma och laddade batterier", charge.remaining == 14 and charge.make == 12
		and charge.batch == 3 and charge.parts == {"litium":3, "koppar":3, "grafit":3, "aluminium":24, "kretskort":12}, charge)
	s.store.batteri = 24
	check("extra batterier gör inte behovet negativt", Advisor.ChargePlan.calculate(s).parts.litium == 0)
	s.unlocks.append("frostviken")
	s.ice_idx = 2
	var frost := Advisor.FrostPlan
	check("landaren har förtur också när Frostviken bytt till drivceller", frost.reserved(s, "drivcell") == 29 and frost.guide(s, s.current_ice_order()).contains("29"))
	s.payload.drivcell = range(30)
	s.ice_count = 11
	advice = Advisor._expedition(s)
	check("medan landaren lastas syns både återstående antal och nästa takt", advice.target == "drivcell" and advice.get("parallel", false)
		and advice.text.contains("19") and advice.text.contains("6/min"), advice)
	s.ice_idx = 3
	s.ice_count = 0
	advice = Advisor._expedition(s)
	check("Frostvikens buffert räcker för upptakt och tre hela minuter", frost.buffer(B.ICE_ORDERS[1]) == 122 and advice.text.contains("26"), advice)
	s.ice_hold = 2 * B.TICKS_PER_MIN
	s.flow_buckets.drivcell = [6]
	check("takt i mål visar kvarvarande tid utan ny buffert", frost.progress(s,s.current_ice_order()).contains("1 min") and not frost.guide(s, s.current_ice_order()).contains("26"))
	s.ice_idx = 4
	check("efter Frostviken återgår rådgivaren till månen", Advisor._expedition(s).target == "moon")
	var advanced = Demo.floor_phase()
	advanced.unlocks.append_array(["recipe:laser", "recipe:sensor", "recipe:kretskort", "recipe:ram", "slipverk", "smaltverk", "ugn"])
	advanced.store = {"lins":4, "laser":3, "sensor":5, "kretskort":20, "stal":7}
	var needed: Dictionary = advanced.research_cost("navigator")
	var planned := Advisor._part_tip(advanced, B.t("Navigator"), needed)
	check("råd räknar insatsvaror till återstående lasrar och visar båda delarna", planned.target == "lins" and planned.text.contains("4/7") and planned.text.contains("3/10") and planned.text.contains("5/10"), planned)
	advanced.store.wafer = 5
	planned = Advisor._part_tip(advanced, B.t("Navigator"), needed)
	check("föreslår en möjlig sensorserie medan linser fattas", planned.target == "sensor" and planned.action == "Recipes", planned)
	advanced.store.sensor = 10
	advanced.workshop.lins = 3
	planned = Advisor._part_tip(advanced, B.t("Navigator"), needed)
	check("reserv i verkstaden räknas vid planering av laser", planned.target == "laser", planned)
	advanced.store.laser = 10
	check("färdiga delar ger plats för forskningsrådet", Advisor._part_tip(advanced, B.t("Navigator"), needed).is_empty())
	advanced.unlocks.erase("recipe:laser")
	check("okänt recept avslöjas inte som lösning", Advisor._part_tip(advanced, B.t("Navigator"), needed).is_empty())
	advanced.unlocks.erase("recipe:sensor")
	advanced.order_idx = 4
	advanced.flow_hold = 1
	advanced.store.kretskort = 8
	var saving := Advisor.suggest(advanced, "floor")
	advanced.store.kretskort = 20
	var ready := Advisor.suggest(advanced, "floor")
	check("under hålltiden föreslås reserv och sedan nästa projekt", saving.target == "sensor" and saving.text.contains("20") and ready.action == "Research" and ready.text != saving.text, [saving, ready])


func _expedition_tests() -> void:
	print("Jordens sista order")
	var s = Demo.floor_phase()
	s.order_idx = 6
	var dock: Dictionary = s.world.at(52, 16)
	s.on_deliver(dock, "is")
	check("last före sjunde ordern räknas inte i efterhand", s.payload.is_empty() and not s.expedition_open() and not s.has_unlock("recipe:kraftmodul"))
	s.flow_buckets.manlandare = [1]
	s.flow_hold = 3 * B.TICKS_PER_MIN - 2
	s._tick_orders()
	check("tre minuters månlandare krävs fortfarande", s.current_order().id == 7)
	s._tick_orders()
	check("sjunde ordern ger kraftmodul och öppnar lastkajen", s.current_order().kind == "expedition" and s.has_unlock("recipe:kraftmodul") and s.loading_ticks() == 0)
	var legacy = s.snapshot()
	legacy.erase("payload")
	legacy.unlocks.erase("recipe:kraftmodul")
	var resumed = Game.from_dict(legacy)
	check("äldre slutspel fortsätter med en tom last och upplåst recept", resumed.expedition_open() and not resumed.loaded() and resumed.has_unlock("recipe:kraftmodul") and resumed.received("is") == 0)
	check("kraftmodulen görs i monteringen och förbrukar ett laddat batteri", B.MACHINES.montering.recipes.has("kraftmodul") and not B.HAND_RECIPES.has("kraftmodul") and B.RECIPES.kraftmodul.inputs == {"aluminium": 2, "kretskort": 1, "laddat": 1})
	var raw := {}
	load("res://scripts/hud.gd").raw_need("kraftmodul", 1.0, raw)
	check("receptboken räknar bauxit, vatten och ett helt batteri per kraftmodul", raw == {"bauxit": 8.0, "vatten": 4.0, "koppar": 2.0, "kisel": 2.0, "litium": 1.0, "kol": 1.0}, raw)
	var m := Grid.make_machine("montering", 2, 1, 1, "kraftmodul")
	m.inbuf = B.RECIPES.kraftmodul.inputs.duplicate()
	var grid := Grid.new()
	grid.add(m)
	gticks(grid, 12 * B.TPS + 2)
	check("ingen tom förpackning frigörs vid monteringen", m.out == 1 and m.inbuf.get("laddat", 0) == 0 and not m.inbuf.has("batteri"), m)
	s.on_deliver({"role": "store", "port_id": "bench"}, "kraftmodul")
	s.on_deliver({"role": "depot"}, "kraftmodul")
	s.on_deliver({"role": "store"}, "kraftmodul")
	check("bara världens lastkaj kan bygga upp lasten", s.payload.is_empty())
	s.unlocks.append("frostviken")
	s.ice_idx = 0
	s.ice_count = 0
	s.production = Production.new()
	for i in 51:
		s.world.offer(s, 52, 16, "is", 1)
	for i in 30:
		s.world.offer(s, 53, 19, "drivcell", 0)
	ticks(s, B.TPS)
	check("två flöden kan komma i förväg men lastningen inväntar det tredje", s.received("is") == 50 and s.received("drivcell") == 30 and s.waiting_for() == "kraftmodul" and s.loading_ticks() == 0)
	check("bara den efterfrågade isen går vidare till Frostviken och inget dubbelräknas", s.ice_count == 1 and is_equal_approx(s.production.rates(1)["is"].z, 51.0 * 60.0) and s.arrival_rate("is") == 50, [s.ice_count, s.production.rates(1)["is"], s.arrival_rate("is")])
	s.world.offer(s, 52, 18, "kraftmodul", 1)
	ticks(s, 15 * B.TPS + 13)
	check("en modul ger exakt femton sekunder, sedan står klockan still", s.loading_ticks() == 15 * B.TPS and s.aboard("is") == 3 and s.aboard("drivcell") == 2 and s.aboard("kraftmodul") == 1)
	var copy = Game.from_text(s.to_text())
	check("tid, kö, ankomsttakt och last överlever sparning under avbrott", copy.payload == s.payload and copy.loading_ticks() == s.loading_ticks() and copy.reserve_ticks("is") == 285 * B.TPS and copy.arrival_rate("drivcell") == 30)
	ticks(s, 65 * B.TPS)
	check("taktfönstret töms utan att tidigare leveranser försvinner", s.arrival_rate("is") == 0 and s.received("is") == 50 and s.loading_ticks() == 15 * B.TPS)
	var guest = Game.from_bytes(s.to_bytes())
	var old_hash: int = guest.checksum()
	guest.world.offer(guest, 52, 18, "kraftmodul", 1)
	check("leveranser påverkar nätets kontrollsumma", guest.checksum() != old_hash)
	for i in 19:
		s.world.offer(s, 52, 18, "kraftmodul", 1)
		if i > 0:
			guest.world.offer(guest, 52, 18, "kraftmodul", 1)
	ticks(s, 70)
	ticks(guest, 70)
	check("värd och nätkopia fortsätter lika efter leveransstopp", guest.checksum() == s.checksum() and guest.payload == s.payload)
	ticks(s, B.LOAD_TICKS - s.loading_ticks() - 1)
	check("ett fullt mellanlager kan inte hoppa över lastningstiden", not s.loaded() and s.loading_ticks() == B.LOAD_TICKS - 1)
	ticks(s, 2)
	check("efter fem aktiva minuter är tre laster säkrade en gång", s.loaded() and s.current_order() == null and s.loading_ticks() == B.LOAD_TICKS and s.aboard("is") == 50 and s.aboard("drivcell") == 30 and s.aboard("kraftmodul") == 20 and s.log.filter(func(e): return e.type == "goal_reached").size() == 1)
	var finished = Game.from_bytes(s.to_bytes())
	finished.world.offer(finished, 52, 17, "is", 1)
	check("fritt spel efter omladdning behåller full last och Frostviken tar emot beställd is", finished.loaded() and finished.received("is") == 50 and finished.ice_count == 2)
	for it in B.EXPEDITION:
		var paced = Game.from_bytes(resumed.to_bytes())
		for other in B.EXPEDITION:
			if other != it:
				for n in paced.payload_goal(other):
					paced.world.offer(paced, 52, 18, other, 1)
		# Varje ström provas som flaskhals, med leveranser i rätt intervall.
		var step: int = B.TICKS_PER_MIN / int(B.EXPEDITION[it])
		for i in B.EXPEDITION[it]:
			paced.world.offer(paced, 52, 18, it, 1)
			ticks(paced, step)
		ticks(paced, 17)
		check("en minut med rätt takt följd av stopp för " + it, paced.waiting_for() == it and paced.loading_ticks() == B.TICKS_PER_MIN and paced.aboard(it) == B.EXPEDITION[it])
	var factory = Demo.build("expedition")
	var report := Report.new()
	report.read(factory, 60)
	var row = report.rows.kraftmodul
	var producer = factory.world.at(39, 28)
	check("tre linjer från gruvan, isfältet och tappverket", factory.lines.size() == 3 and factory.arrival_rate("is") == 10 and factory.arrival_rate("drivcell") == 6 and factory.arrival_rate("kraftmodul") == 0)
	check("bristfiltret hittar kraftmodulen och den saknade batteriförbindelsen", row.shortage() and row.dock_wait and is_same(row.source, producer) and producer.flow.reason == "laddat" and factory.world.input_gap(producer, "laddat", factory).get("cell") == Vector2i(38, 30))
	check("lastningen går att reparera från spelarens position", factory.build("floor", {"kind": "belt"}, 38, 30, 1) == null)
	ticks(factory, 22 * B.TPS)
	report.read(factory, 60)
	check("reparation ger nya moduler och automatisk återstart", factory.received("kraftmodul") > 8 and factory.loading_ticks() > 120 * B.TPS and not report.rows.kraftmodul.dock_wait)
	ticks(factory, 210 * B.TPS)
	check("demots band och tre transportslingor kan avsluta hela ordern", factory.loaded() and factory.payload.kraftmodul.size() == 20 and factory.world.at(52, 16).counts["is"] >= 50)
	Game.new_game().sync_locks()

func _site_copy_tests() -> void:
	print("lärlingen bygger ur biblioteket")
	var s = Demo.floor_phase()
	var mid: String = s.library[0].id
	var t := {"kind": "copy", "module_id": mid, "site": true}
	var sz: Vector2i = Game.tool_size({"kind": "copy", "module_id": mid}, 0, s)
	var c = null
	for y in range(30, 70):
		for x in range(-40, 20):
			if c == null and s.world.is_free(x, y, sz.x + 2, sz.y + 6) and Game.ground_error(x, y, sz.x + 2, sz.y + 6) == "":
				var ore := false
				for dy in sz.y + 6:
					for dx in sz.x + 2:
						ore = ore or s.ore_at(x + dx, y + dy) != null
				if not ore:
					c = Vector2i(x, y)
	check("det finns en fri plats för containern", c != null)
	if c == null:
		return
	s.player = Vector2(c.x + 1.5, c.y + sz.y + 3.5)
	s.unlocks.erase("robot")
	check("utan lärling går det inte att lägga en byggplats", str(s.place_site(t, c.x, c.y, 0)).contains("Lärlingen") and s.sites.is_empty())
	s.unlocks.append("robot")
	s.player = Vector2(c.x + 90.0, c.y)
	check("byggplatsen måste vara inom räckhåll", s.place_site(t, c.x, c.y, 0) == "För långt bort – gå närmare.")
	s.player = Vector2(c.x + 1.5, c.y + sz.y + 3.5)
	var store0: Dictionary = s.store.duplicate()
	check("en container ur biblioteket blir en byggplats utan att kosta något", s.place_site(t, c.x, c.y, 0) == null and s.sites.size() == 1
		and s.sites[0].t == {"kind": "copy", "module_id": mid} and s.sites[0].w == sz.x and s.store == store0 and s.world.at(c.x, c.y) == null, s.sites)
	var cost0: Dictionary = s.tool_cost({"kind": "copy", "module_id": mid})
	check("utan lager saknas hela kostnaden", s.site_missing(s.sites[0]) == cost0 and s.sites_missing() == cost0, [s.site_missing(s.sites[0]), cost0])
	check("två byggplatser får inte ligga på varandra", s.place_site(t, c.x + 1, c.y, 0) == "Rutorna är upptagna." and s.sites.size() == 1)
	s.store = {"plat": 400, "trad": 300, "motor": 40, "stal": 40}
	check("lagret och lärlingen ställs ut", s.build("floor", {"kind": "lager"}, c.x, c.y + sz.y + 1, 0) == null and s.buy_robot(c.x + 1, c.y + sz.y + 2) == null, s.unlocks)
	var lg = s.world.at(c.x, c.y + sz.y + 1)
	var cost: Dictionary = s.tool_cost({"kind": "copy", "module_id": mid})
	for it in cost:
		Grid.inv_add(lg, it, int(cost[it]))
	var half: Dictionary = s.site_missing(s.sites[0])
	check("med allt i lagret saknas inget", half.is_empty() and s.sites_missing().is_empty(), half)
	var first: String = cost.keys()[0]
	Grid.inv_add(lg, first, -1)
	check("fattas en enda vara syns just den", s.site_missing(s.sites[0]) == {first: 1}, s.site_missing(s.sites[0]))
	Grid.inv_add(lg, first, 1)
	var bag: Dictionary = s.store.duplicate()
	ticks(s, 900)
	var built = s.world.at(c.x, c.y)
	check("lärlingen bygger containern ur lagret", built != null and built.kind == "instance" and built.module_id == mid and s.sites.is_empty() and s.store == bag,
		[s.sites.size(), s.robots[0].state if not s.robots.is_empty() else "ingen", lg.inv])
	var pp: Vector2 = s.player
	check("kommandot för byggplatsen godkänns", Game.valid_cmd(cmd("place_site", [{"kind": "copy", "module_id": mid}, 1, 2, 0], pp))
		and not Game.valid_cmd(cmd("place_site", [{"kind": "hittepå"}, 1, 2, 0], pp)) and not Game.valid_cmd(cmd("place_site", [{"kind": "copy", "module_id": mid}, 1, 2, 7], pp)))
	var Main = load("res://scripts/main.gd")
	check("Shift+klick låter band behålla sitt dragkommando medan borrar, kraft, lager och containrar blir byggplatser", not ("belt" in Main.SITE_KINDS) and not ("bridge" in Main.SITE_KINDS)
		and "copy" in Main.SITE_KINDS and "drill" in Main.SITE_KINDS and "power" in Main.SITE_KINDS and "lager" in Main.SITE_KINDS)
	s.player = Vector2(c.x + sz.x + 3.5, c.y + 1.5)
	check("också ett lager går att lägga som byggplats", s.place_site({"kind": "lager"}, c.x + sz.x + 1, c.y, 0) == null and s.sites.size() == 1 and s.sites[0].t.kind == "lager", s.sites)
	var Hud = load("res://scripts/hud.gd")
	# lärlingsfönstret
	var s2 = Demo.floor_phase()
	s2.robots = [{"id": 1, "x": 10.5, "y": 10.5, "chore": "", "step": 0, "prog": 0, "n": 0, "tc": null, "state": "idle", "carry": {}},
		{"id": 2, "x": 10.5, "y": -40.5, "chore": "", "step": 0, "prog": 0, "n": 0, "tc": null, "state": "nomat", "carry": {"plat": 3}}]
	var rr: Array = Hud.robot_rows(s2, Vector2(10.5, 10.5), Main.ROBOT_STATE)
	check("lärlingarna visas i nummerordning trots stopp", rr.size() == 2 and rr[0].id == 1 and rr[1].bad and not rr[0].bad and rr[0].free, rr)
	check("raden säger var lärlingen är och vad den bär", rr[1].where == "51 rutor norrut" and rr[0].where == "här intill" and rr[1].carry == "3 plåt", rr)
	check("en ledig lärling väntar på en byggplats", rr[0].doing == "ledig, väntar på en byggplats" and Hud.robot_row_text(rr[1]).contains("Lärling 2"), rr[0])
	var wb: PackedByteArray = Main.wear_bytes([{"kind": "belt", "x": B.WORLD_X0, "y": B.WORLD_Y0, "w": 1, "h": 1}, {"kind": "instance", "x": 3, "y": 4, "w": 2, "h": 2}, {"kind": "drill", "x": B.WORLD_X1, "y": 0, "w": 1, "h": 1}])
	var wi: int = (4 - B.WORLD_Y0) * B.WORLD_W + 3 - B.WORLD_X0
	check("marken slits där det är byggt: band lite, byggnader mer, inget utanför världen", wb.size() == B.WORLD_W * B.WORLD_H and wb[0] == 150 and wb[wi] == 255 and wb[wi + B.WORLD_W + 1] == 255 and wb[wi + 2] == 114 and wb[wi + 3] == 0 and wb[1] == 67 and wb.count(255) == 4, [wb[0], wb[wi]])
	check("lampan: utan el blinkar gult, ny version blixtrar blått, annars statusfärgen", GridView.lamp_color("noel", false, 0.2) == Color("ffe14a") and GridView.lamp_color("noel", false, 0.7) == Color("3a3d44")
		and GridView.lamp_color("noel", true, 0.2) == Color("8fd8ff") and GridView.lamp_color("work", false, 0.2) == Color("5cff98"), GridView.lamp_color("noel", false, 0.2))
	var th: Theme = Hud.make_theme()
	check("temat ger knappar, fält och hjälprutor samma utseende", th.has_stylebox("normal", "Button") and th.has_stylebox("pressed", "Button") and th.has_stylebox("normal", "OptionButton")
		and th.has_stylebox("panel", "TooltipPanel") and th.has_stylebox("focus", "LineEdit") and (th.get_stylebox("pressed", "Button") as StyleBoxFlat).border_color == Hud.ACCENT)
	check("utan ritade ikoner är varans märke en färgad ruta", Hud.dot("plat").begins_with("[color=#") and Hud.dot("plat").contains("■"), Hud.dot("plat"))
	check("det som fattas till ett bygge räknas per vara", Hud.missing_of({"plat": 8, "trad": 4}, {"plat": 3, "trad": 9}) == {"plat": 5} and Hud.missing_of({"plat": 1}, {"plat": 1}).is_empty() and Hud.missing_of({"motor": 2}, {}) == {"motor": 2})
	var tt: String = Hud.tool_tip("Borr", Hud.tool_about({"kind": "drill"}), "8 plåt, 4 tråd", {"plat": 5})
	check("verktygets hjälpruta säger vad det gör, kostar och vad som fattas", tt.begins_with("Borr\n") and tt.contains("20 kW") and tt.contains("Kostar: 8 plåt, 4 tråd") and tt.ends_with("Du saknar: 5 plåt")
		and Hud.tool_tip("Sorterare", "x", "", {}, false).contains("Låst") and Hud.tool_about({"kind": "power", "ptype": "vind"}).contains("40 kW"), tt)
	var belt_model := Models.inst("belt")
	var bm0: Mesh = Models.find_mesh(belt_model).mesh
	belt_model.free()
	var bm1: Mesh = Models.one_surface(bm0)
	var tri0 := 0
	for si in bm0.get_surface_count():
		tri0 += bm0.surface_get_arrays(si)[Mesh.ARRAY_INDEX].size()
	var arr1: Array = bm1.surface_get_arrays(0)
	check("bandets ram blir en yta med lika många trianglar och färgen i hörnen", bm0.get_surface_count() == 5 and bm1.get_surface_count() == 1 and arr1[Mesh.ARRAY_INDEX].size() == tri0
		and arr1[Mesh.ARRAY_COLOR].size() == arr1[Mesh.ARRAY_VERTEX].size() and Models.one_surface(bm0) == bm1, [bm0.get_surface_count(), bm1.get_surface_count(), tri0])
	# Köer som vilar: resultatet ska vara detsamma steg för steg som när allt räknas om och väcks i varje steg
	var qa := queue_grid()
	var qb := queue_grid()
	var q_diff := -1
	var q_slept := 0
	for qi in 500:
		if qi == 300:
			# kön i norr släpps: ett lager byggs där bandet slutade
			qa.add(Grid.make_sink(5, -3, 0, "test"))
			qb.add(Grid.make_sink(5, -3, 0, "test"))
		qa.tick(null)
		qb.rev += 1
		qb.tick(null)
		if qi == 250:
			for qs in qa._t_sleep:
				if qs != 0:
					q_slept += 1
		if q_diff < 0 and var_to_bytes(qa.to_data()) != var_to_bytes(qb.to_data()):
			q_diff = qi
	var q_sink = qa.at(8, 0)
	check("band, delare och sorterare i kö vilar, och fabriken går ändå exakt som förr", q_diff == -1 and q_slept >= 8 and int(q_sink.counts.get("metall", 0)) > 20 and int(q_sink.counts.get("koppar", 0)) > 5 and int(qa.at(5, -3).counts.get("metall", 0)) > 5, [q_diff, q_slept, q_sink.counts])
	var qg := Grid.new()
	var qbelt: Dictionary = qg.add(Grid.make_belt(0, 0, 1))
	qg.add(Grid.make_belt(1, 0, 1))
	qg.tick(null)
	check("en vara lämnas på bandet", qg.offer(null, 0, 0, "plat", 1))
	gticks(qg, 3)
	var q_stale: int = qbelt.prog
	check("en vara på väg räknas inte upp i varje steg, men belt_prog och sparningen vet var den är", qg.belt_prog(qbelt) == 3 and q_stale == 0 and qg.to_data().entities[0].prog == 3 and qbelt.prog == 3, [qg.belt_prog(qbelt), q_stale, qbelt.prog])
	gticks(qg, Grid.belt_step - 3)
	check("och den kommer fram i samma steg som förr", qbelt.item == null and qg.at(1, 0).item == "plat", [qbelt.item, qbelt.prog])
	var ic: ImageTexture = Hud.ui_icon("karta")
	var ic_px := 0
	for iy in ic.get_height():
		for ix in ic.get_width():
			if ic.get_image().get_pixel(ix, iy).a > 0.5:
				ic_px += 1
	check("menyradens ikoner ritas en gång och har något i sig", ic.get_width() == 36 and ic_px > 80 and ic_px < 900 and Hud.ui_icon("karta") == ic and Hud.ui_icon("hjalp") != ic, ic_px)
	var ma_press: String = Hud.machine_about("press")
	var ma_mont: String = Hud.machine_about("montering")
	check("varje maskin har en egen hjälptext ur sina recept", ma_press.begins_with("Gör plåt av metall, folie av koppar och harts av savbark.") and Hud.machine_about("smaltverk").contains("Gör stål av") and Hud.machine_about("smaltverk").contains("2 × 2")
		and ma_mont.contains("motor") and ma_mont.count("motor,") + ma_mont.count("motor ") <= 1 and Hud.machine_about("slutmontering").contains("hall") and Hud.tool_about({"kind": "machine", "mtype": "ugn"}).contains("wafer av kisel"), [ma_press, ma_mont])
	check("borrens läge: arbetar, tomt fält, fullt ut, ingen el", GridView.drill_status({"out": 0}) == "work" and GridView.drill_status({"out": 2}) == "block" and GridView.drill_status({"out": 2, "empty": true}) == "empty" and GridView.drill_status({"out": 0, "pw": 0.0, "empty": true}) == "empty" and GridView.drill_status({"out":0, "pw":0.0}) == "noel")
	check("tipsraden visar bara det som gäller verktyget", Hud.tool_hint("select", true, true).contains("bryta") and not Hud.tool_hint("select", true, true).contains("vrid")
		and Hud.tool_hint("belt", true, true).contains("lärling") and not Hud.tool_hint("belt", true, false).contains("lärling") and not Hud.tool_hint("belt", false, true).contains("lärling"),
		Hud.tool_hint("belt", true, true))
	check("ett långt meddelande står kvar längre, men aldrig mer än 20 s", Hud.message_ms("kort") == 6000 and Hud.message_ms("x".repeat(100)) == 10500 and Hud.message_ms("x".repeat(900)) == 20000, Hud.message_ms("x".repeat(100)))
	var logg_t: String = Hud.log_text_of([{"text": "först", "error": false, "ms": 0}, {"text": "sist", "error": true, "ms": 170000}], 200000)
	check("loggen visar det senaste överst med ålder", logg_t.find("sist") < logg_t.find("först") and logg_t.contains("nyss") and logg_t.contains("3 min sedan") and Hud.age_text(7300000) == "2 h sedan", logg_t)
	var h = Demo.build("hall")
	h.templates.append({"id": "t9", "name": "Prov", "w": 1, "h": 1, "parts": []})
	var halls: Array = Hud.library_entries(h, "hall")
	var conts: Array = Hud.library_entries(h, "container")
	check("biblioteksfönstrets flikar delar upp containrar, hallar och mallar", halls.size() >= 1 and conts.size() >= 1 and Hud.library_entries(h, "mall").size() == 1
		and Hud.library_entries(h, "alla").size() == halls.size() + conts.size() + 1 and halls.all(func(e): return int(e[1].versions[-1].get("level", 1)) >= 2),
		[halls.size(), conts.size()])

func _trouble_tests() -> void:
	print("det som står still")
	var ok = Demo.floor_phase()
	ticks(ok, 2 * B.TICKS_PER_MIN)
	check("en fabrik som går har inga fel", ok.troubles().is_empty(), ok.troubles())
	var s = Demo.build("fel")
	var ts: Array = s.troubles()
	var starve: Array = ts.filter(func(t): return t.kind == "starve")
	var empty: Array = ts.filter(func(t): return t.kind == "empty")
	var items: Array = starve.map(func(t): return t.item)
	items.sort()
	check("brutet kopparband och tom borr: en container väntar på koppar och en på metall", starve.size() == 2 and items == ["koppar", "metall"] and starve[0].what == "instance", ts)
	check("borren på tomt fält är med", empty.size() == 1 and empty[0].what == "drill" and Vector2(empty[0].x, empty[0].y) == Vector2(28, 12), ts)
	check("felen i klartext", Game.trouble_summary(ts).contains("1 container väntar på koppar") and Game.trouble_summary(ts).contains("1 borr på tomt fält"), Game.trouble_summary(ts))
	check("skylten säger vad som är fel", Game.trouble_text(starve[0]) == "väntar på " + starve[0].item and Game.trouble_text(empty[0]) == "Slut på metall" and empty[0].item == "metall")
	check("symboler utan text, förklaringar i textläge", GridView.alert_label("symbol", "ingen el") == "" and GridView.alert_label("text", "ingen el") == "Ingen el"
		and GridView.ALERT_MODES == ["symbol", "text", "av"])
	check("två av samma slag räknas ihop", Game.trouble_summary([{"what": "drill", "kind": "noel", "item": ""}, {"what": "drill", "kind": "noel", "item": ""}]) == "2 borrar utan el")
	var far := [{"what": "drill", "kind": "empty", "item": "", "x": 10.0, "y": -90.0}]
	check("riktning och avstånd till närmaste fel", Game.trouble_where(far, Vector2(10, 10)) == "100 rutor norrut" and Game.trouble_where(far, Vector2(110, -90)) == "100 rutor västerut", Game.trouble_where(far, Vector2(10, 10)))
	check("inget avstånd när felet är intill", Game.trouble_where(far, Vector2(12, -88)) == "")
	var copper = starve.filter(func(t): return t.item == "koppar")[0]
	var inst = s.world.find_id(copper.id)
	var graph := Graph.trace(s, inst)
	var supply: Array = graph.branches.filter(func(b): return b.input)
	var copper_line: Dictionary = supply.filter(func(b): return b.item == "koppar").front()
	check("flödesvyn skiljer de två inloppen från utloppet", supply.size() == 2 and graph.branches.size() == 3 and graph.count > 4)
	check("flödesvyn stannar på rätt sida av luckan", copper_line.open and copper_line.gap.get("cell") == Vector2i(35, 18))
	check("flödesvyn hittar metallen utan att byta spår på en bro", supply.any(func(b): return b.item == "metall" and b.ends.size() == 1 and not b.open))
	check("flödesvyn följer motorn till lastkajen", graph.branches.any(func(b): return not b.input and b.item == "motor" and not b.open))
	check("effekt och driftstid begränsar uppskattad takt", is_equal_approx(Graph.estimate({"pw": 0.5, "flow": {"util": 0.75}}, 12.0), 4.5))
	check("ett band i luckan får rätt riktning även om verktyget är vänt åt söder", Planner.snap(s, "floor", Vector2i(35, 18), 2) == 0)
	var gap: Dictionary = s.world.input_gap(inst, "koppar", s)
	var fix := Advisor.belt_tip(s, copper)
	check("rådgivaren pekar ut den avbrutna kopparmatningen", fix.get("action") == "Show gap" and fix.focus.id == inst.id)
	check("rätt lucka och riktning hittas från kopparporten", gap.get("cell") == Vector2i(35, 18) and gap.get("rot") == 0 and gap.path.size() >= 2, gap)
	var metal = starve.filter(func(t): return t.item == "metall")[0]
	check("ett tomt fält ger ingen falsk bandlucka", s.world.input_gap(s.world.find_id(metal.id), "metall", s).is_empty())
	var lane = s.world.at(35, 19).lanes[0]
	lane.dir = 2
	check("ett band i motsatt riktning ger inget reparationsförslag", s.world.input_gap(inst, "koppar", s).is_empty())
	lane.dir = 0
	lane.item = "metall"
	check("fel vara på bron räknas inte som ett brutet kopparband", s.world.input_gap(inst, "koppar", s).is_empty())
	lane.item = "koppar"
	# lagar man bandet försvinner felet efter en stund
	Demo.line(s, [Vector2i(35, 19), Vector2i(35, 17)])
	check("markeringen försvinner direkt när bandet är lagat", s.world.input_gap(inst, "koppar", s).is_empty() and Advisor.belt_tip(s, copper).is_empty())
	ticks(s, B.TICKS_PER_MIN)
	check("lagat band: bara den som saknar metall står kvar", s.troubles().filter(func(t): return t.kind == "starve").map(func(t): return t.item) == ["metall"], s.troubles())
	var repaired := Graph.trace(s, inst)
	check("reparerad kedja når rätt kopparborr", repaired.branches.any(func(b): return b.item == "koppar" and not b.open and b.ends.size() == 1 and s.world.find_id(b.ends[0]).item == "koppar"))
	_plan_tests(s)
	var dark = Demo.floor_phase(false)
	ticks(dark, 40)
	var nd: Array = dark.troubles().filter(func(t): return t.kind == "noel")
	check("utan el står borrar och containrar still", nd.size() == 6, dark.troubles())
	var b0 = Game.new_game()
	b0.tick()
	check("på bänken finns inga fel att visa", b0.troubles().is_empty())

func _plan_tests(s) -> void:
	var belt := {"kind": "belt"}
	var pipe := {"kind": "vatska", "vt": "ror"}
	var a := Vector2i(36, 18)
	var b := Vector2i(40, 18)
	var obs = s.world.add(Grid.make_belt(38, 18, 0))
	var rev: int = s.world.rev
	var store: Dictionary = s.store.duplicate()
	var plan := Planner.plan(s, "floor", belt, a, b, 1)
	check("kortaste vägen runt ett hinder har rätt totalpris", plan.error == "" and plan.cells.size() == 7 and plan.cost == {"plat": 7} and Vector2i(38, 18) not in plan.cells, plan)
	var ok: bool = not plan.cells.is_empty()
	for i in maxi(0, plan.cells.size() - 1):
		if plan.cells[i] + Planner.STEP[plan.dirs[i]] != plan.cells[i + 1]:
			ok = false
	check("varje planerad bandruta matar nästa", ok)
	check("förhandsvisning flyttar inget och drar inga varor", s.world.rev == rev and store == s.store)
	s.store.plat = 1
	check("visar bara det som fattas till hela draget", Planner.plan(s, "floor", belt, a, b, 1).error == B.missing_text({"plat":6}))
	s.store = store
	check("planeringen kan inte bygga utanför räckvidd", Planner.plan(s, "floor", belt, a, a + Vector2i(0, 40), 2).error != "")
	s.world.remove(obs.id)
	s.unlocks.append("vatska")
	var src = s.world.add(Grid.make_fluid("ror", 36, 18, 0))
	src.fk = "vatten"
	var dst = s.world.add(Grid.make_fluid("ror", 40, 18, 0))
	dst.fk = "rasav"
	var mixed := Planner.plan(s, "floor", pipe, a, b, 0)
	check("rördraget vägrar blanda vatten och råsav", mixed.error != "" and s.world.at(37, 18) == null, mixed)
	check("bandplanen föreslår inte ett rör som mottagare", Planner.plan(s, "floor", belt, Vector2i(37, 18), b, 1).error != "")
	dst.fk = "vatten"
	var clean := Planner.plan(s, "floor", pipe, a, b, 0)
	check("lägg bara de tre nya delarna mellan befintliga rör", clean.error == "" and clean.cells.size() == 3 and clean.cost == {"plat": 3}, clean)
	for y in [17, 19]:
		s.world.add(Grid.make_fluid("rorbro", 38, y, 0)).fk = "naring"
	var crossing := Planner.plan(s, "floor", pipe, a, b, 0)
	check("Ctrl-drag föreslår ett vanligt rör under bron till samma pris", crossing.error == "" and crossing.cells == clean.cells and crossing.cost == clean.cost)
	var demo = Demo.build("rorbro")
	var tank = demo.world.entities.filter(func(e): return e.get("vt") == "tank").front()
	var route: Dictionary = Graph.trace(demo, tank).branches.front()
	check("flödeslinjen når tankens koppling och går över rörbron", route.heights.size() == route.lines.size()
		and Graph.center(tank) not in route.lines and route.heights.has(Shapes.SPAN_X_Y + 0.14))

func _ice_tests() -> void:
	print("isen långt norrut")
	var fields: Array = B.ORE_PATCHES.filter(func(p): return p.item == "is")
	var g := Vector2(12, 14)
	check("is finns på ett enda ställe, långt från garaget", fields.size() == 1 and Vector2(fields[0].cx, fields[0].cy) == B.ICE_FIELD and g.distance_to(B.ICE_FIELD) > 150.0)
	var berg := 0
	var vatten := 0
	for i in 160:
		var q: Vector2 = g.lerp(B.ICE_FIELD, i / 180.0)
		var t: String = Game.terrain_at(int(q.x), int(q.y))
		berg += 1 if t == "berg" else 0
		vatten += 1 if t == "vatten" else 0
	check("raka vägen dit korsar både berg och sjö", berg >= 5 and vatten >= 5, [berg, vatten])
	var s = Demo.floor_phase()
	var cells: Array = s.ore.keys().filter(func(c): return s.ore[c] == "is")
	var free := true
	for c in cells:
		if Game.terrain_at(c.x, c.y) != "":
			free = false
	check("isfältet ligger på fri mark", cells.size() > 100 and free, cells.size())
	check("snön ligger vid isfältet och inte vid garaget", Game.snow(B.ICE_FIELD.x, B.ICE_FIELD.y) == 1.0 and Game.snow(12, 14) == 0.0 and Game.snow(B.ICE_FIELD.x, B.ICE_FIELD.y + 60) == 0.0)
	var s0 = Game.new_game()
	s0.tick()
	check("Frostviken är stängd utan bil", s0.current_ice_order() == null and not s0.has_unlock("frostviken"), s0.unlocks)
	s.tick()
	check("bilen öppnar Frostviken", s.current_ice_order() != null and s.current_ice_order().item == "is" and s.current_ice_order().kind == "count")
	s.player = Vector2(B.ICE_FIELD.x + 0.5, B.ICE_FIELD.y + 0.5)
	s.store = {"plat": 100, "trad": 50, "motor": 10}
	var ic := Vector2i(int(B.ICE_FIELD.x), int(B.ICE_FIELD.y))
	check("is går att bryta för hand", s.mine(ic) == null or not (s.mine(ic) is String) or int(s.store.get("is", 0)) > 0, s.store)
	var dr = s.build("floor", {"kind": "drill"}, ic.x + 3, ic.y, 1, false)
	check("en borr går att ställa på isen", not (dr is String), dr)
	for i in 199:
		s.on_deliver({"role": "store"}, "is")
	s.tick()
	check("199 is räcker inte", s.ice_idx == 0 and s.ice_count == 199)
	s.on_deliver({"role": "store"}, "is")
	s.tick()
	check("200 is vid lastkajen klarar första beställningen", s.ice_idx == 1 and s.current_ice_order().kind == "flow")
	for i in 2 * B.TICKS_PER_MIN:
		if i % 30 == 0:
			s.on_deliver({"role": "store"}, "is")
		s.tick()
	check("flödet måste hållas i tre minuter", s.ice_idx == 1 and s.ice_hold > 0, s.ice_hold)
	for i in 3 * B.TICKS_PER_MIN:
		if i % 30 == 0:
			s.on_deliver({"role": "store"}, "is")
		s.tick()
	check("is 30/min i tre minuter klarar den andra, och då vill Frostviken ha drivceller", s.ice_idx == 2 and s.current_ice_order().item == "drivcell" and s.current_ice_order().kind == "count", [s.ice_idx, s.ice_hold])
	var back = Game.from_bytes(s.to_bytes())
	check("Frostvikens läge följer med i sparningen", back != null and back.ice_idx == 2 and back.has_unlock("frostviken"))
	check("isen har modeller", Shapes.has("item_is") and Shapes.has("malm_is_a"))

func _bag_tests() -> void:
	print("ryggsäckens tak")
	var s = Game.new_game()
	var oc: Vector2i = s.ore.keys()[0]
	var it: String = s.ore_at(oc.x, oc.y)
	s.player = Vector2(oc.x + 0.5, oc.y + 1.5)
	s.store[it] = B.BAG_CAP - 1
	check("brytning går tills ryggsäcken är full", s.set_mining(oc) == "" and s.mine(oc) == null and s.store[it] == B.BAG_CAP)
	check("full ryggsäck: brytningen nekas med besked", s.set_mining(oc).contains("full") and typeof(s.mine(oc)) == TYPE_STRING and s.store[it] == B.BAG_CAP)
	s.store[it] = B.BAG_CAP + 500
	check("det som redan ligger över taket ligger kvar", s.bag_room(it) == 0 and s.store[it] == B.BAG_CAP + 500)
	check("Förrådet på bänken stannar när ryggsäcken är full, men bara i bänkfasen", s.bag_blocks(it) and not s.bag_blocks("plat"))
	s.phase = "floor"
	check("ritbordets provkörning hindras inte", not s.bag_blocks(it))
	# betalning ur lager inom räckhåll
	var g = Game.new_game()
	g.phase = "floor"
	g.unlocks.append_array(["floor", "lager", "drill"])
	g.store = {"plat": 6}
	g.player = Vector2(20.5, 20.5)
	check("lagret byggs ur ryggsäcken", g.build("floor", {"kind": "lager"}, 22, 20, 0) == null and g.store.plat == 0)
	var dep = g.world.at(22, 20)
	Grid.inv_add(dep, "plat", 50)
	Grid.inv_add(dep, "trad", 50)
	Grid.inv_add(dep, "motor", 60)
	check("lager inom räckhåll räknas när man betalar", g.have("plat") == 50 and g.can_pay({"plat": 8, "trad": 4}))
	g.store.plat = 3
	g.pay({"plat": 8, "trad": 4})
	check("betalningen tar ryggsäcken först och resten ur lagret", g.store.plat == 0 and int(dep.inv.plat) == 45 and int(dep.inv.trad) == 46, [g.store, dep.inv])
	g.player = Vector2(120.5, 20.5)
	check("lager långt bort räknas inte", g.have("plat") == 0 and not g.can_pay({"plat": 1}))
	check("lager långt bort försörjer inte verkstaden av sig själva", g.queue_research("band1") == "" and g.research_waiting())
	ticks(g, 400)
	check("lagret är orört och projektet väntar", g.research_active == "band1" and int(dep.inv.motor) == 60 and g.research_paid.is_empty())
	g.player = Vector2(20.5, 20.5)
	g.store = {"plat": B.BAG_CAP - 10}
	check("ur lagret får man bara det som ryms", g.lager_take(22, 20, "plat") == null and g.store.plat == B.BAG_CAP and int(dep.inv.plat) == 35, [g.store, dep.inv])
	check("full ryggsäck: lagret säger till", str(g.lager_take(22, 20, "plat")).contains("full"))
	g.store = {"plat": B.BAG_CAP, "metall": 40}
	g.unlocks.append("hand:plat")
	g.craft = {"plat": 3}
	ticks(g, 5)
	check("för hand: full ryggsäck stoppar tillverkningen", g.craft.is_empty() and g.store.plat == B.BAG_CAP, [g.craft, g.store])

func _music_tests() -> void:
	print("musik")
	check("ritbordet har eget spår", Audio.music_mood("bench", true, true, 1.0, 0.9, 0.7) == "ritbord")
	check("elbrist går före bilen", Audio.music_mood("floor", true, true, 0.0, 0.3, 0.7) == "problem")
	check("bilen går före natten", Audio.music_mood("floor", false, true, 1.0, 0.9, 0.7) == "bil")
	check("natt", Audio.music_mood("floor", false, false, 1.0, 0.9, 0.7) == "natt")
	check("skymning", Audio.music_mood("floor", false, false, 0.1, 0.68, 0.7) == "skymning")
	check("dag ger main", Audio.music_mood("floor", false, false, 0.0, 0.3, 0.7) == "main")
	var files: Dictionary = Audio.music_files("res://music")
	for nm in files:
		var st: AudioStream = Audio.load_music_file(files[nm])
		check("musikfilen %s går att läsa" % nm, st != null and st.get_length() > 1.0, files[nm])
	check("build.mp3 är bänkens spår", not FileAccess.file_exists("res://music/build.mp3") or str(files.get("ritbord", "")).ends_with("build.mp3"))
	check("okänd mapp ger inga spår", Audio.music_files("res://finns_inte").is_empty())

func _shore_tests() -> void:
	var sc := Scenery.new()
	var s = Demo.build("rorkorsning")
	var pump = s.world.entities.filter(func(e): return e.get("vt") == "pump").front()
	var intake := Vector2(pump.x + 1, pump.y + 1) + Game.pump_intake(pump)
	var chunk := Vector2i((intake / Scenery.CHUNK).floor())
	# Samma strand vid spelstart och när kameran når den under färd.
	sc.reset(s)
	var initial := sc._start(chunk)
	var travel := sc._start(chunk)
	var task := WorkerThreadPool.add_task(Scenery._prepare.bind(travel, sc._ore))
	Scenery._prepare(initial, s.ore)
	WorkerThreadPool.wait_for_task_completion(task)
	check("samma strand, växter och träd vid start och färd", not initial.meshes.is_empty()
		and initial.meshes == travel.meshes and initial.lists == travel.lists and initial.kinds == travel.kinds)
	check("bakgrundsarbetet lämnar scenen orörd", travel.ch.nodes.is_empty() and sc.get_child_count() == 0)
	var shore := {}
	var same := true
	var joins := 0
	var aligned := true
	var smooth := true
	for key in [chunk, chunk + Vector2i.DOWN, chunk + Vector2i.RIGHT]:
		var job := sc._start(key)
		var area: Rect2i = job.area
		for y in range(area.position.y, area.end.y + 1):
			Scenery._corner_row(job, y)
		Scenery._terrain_mesh(job, false)
		if job.meshes.is_empty():
			continue
		var mesh: Array = job.meshes[0][1]
		var v: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = mesh[Mesh.ARRAY_TEX_UV]
		var part := {}
		for i in range(0, v.size(), 6):
			# På diagonalen ska djupet i mitten vara medelvärdet av fyra hörn.
			var middle := (uv[i].x + uv[i+2].x) * 0.5 + uv[i].y * 0.25
			smooth = smooth and absf(middle - (uv[i].x + uv[i+1].x + uv[i+2].x + uv[i+5].x) * 0.25) < 0.000001
			for j in [i, i+1, i+2, i+5]:
				var pos := Vector2(v[j].x, v[j].z)
				part[pos] = uv[j].x
		for pos: Vector2 in part:
			if shore.has(pos):
				joins += 1
				same = same and shore[pos] == part[pos]
			var cell := Vector2i(pos.floor())
			var ground := Game.terrain_at(cell.x, cell.y)
			aligned = aligned and pos == Vector2(cell) + Vector2(0.5, 0.5) and (ground == "berg" or (part[pos] > 0) == (ground == "vatten"))
		shore.merge(part)
	sc.free()
	check("sjön följer rutornas mitt och lämnar vatten under pumpens intag", aligned and shore.get(intake, 0.0) > 0.0024)
	check("samma vattenhöjd i skarven och inget veck längs diagonalen", joins > 0 and same and smooth)

func _landscape_tests() -> void:
	print("spår i landskapet")
	for kind in ["grass", "flower", "reed"]:
		var m := Scenery.Meadow.build(kind)
		var size := m.get_aabb().size
		check("en delad yta för " + kind, m.get_surface_count() == 1 and size.y > 0.1 and size.y < 0.9 and size.x < 1.0)
	var s = Demo.lakeside()
	var boiler = s.world.at(-491, 63)
	var relay = s.world.at(-489, 61)
	check("skogslaget har tre lärlingar och flakmoped", s.robots.size() == 3 and s.couriers.size() == 1 and s.couriers[0].kind == "moped")
	var t := Tracks.new()
	t.sample(s)
	check("stilla maskiner och ny värld lämnar inga märken", t.patches.is_empty())
	var cleared: int = s.felled.size()
	for i in 740:
		s.tick()
		t.sample(s)
	check("skogslaget fäller fler träd vid sjön", s.felled.size() > cleared)
	check("veden kommer fram till en aktiv panna och ett uppkopplat fältrelä", s.couriers[0].delivered >= 180 and boiler.lit and relay.pw == 1.0)
	var before: int = s.checksum()
	check("skogsarbetet nöter in stigar", not t.patches.is_empty())
	t.reset()
	t.sample(s)
	check("inget slitage följer med vid laddning eller påverkar simuleringen", t.patches.is_empty() and before == s.checksum())

	var p := Tracks.ORIGIN + Vector2(Tracks.TILE, Tracks.TILE)
	t._dab(p, true)
	var seam := t.patches.size() == 4
	if seam:
		var a: PackedByteArray = t.patches[0].pixels
		var b: PackedByteArray = t.patches[1].pixels
		var c: PackedByteArray = t.patches[Tracks.COLS].pixels
		for i in Tracks.SIZE:
			seam = seam and a[(i + 1) * Tracks.SIZE - 1] == b[i * Tracks.SIZE + 1] and a[Tracks.SIDE * Tracks.SIZE + i] == c[i]
	check("samma slitage över gränsen mellan fyra markbitar", seam)
	t.reset()
	var actors := {"player": p, "in_car": false, "couriers": [{"kind": "air", "pos": p}], "pack_vans": {}, "carriers": [], "robots": []}
	t.sample(actors)
	actors.player += Vector2(12, 12)
	actors.couriers[0].pos.x += 2.0
	t.sample(actors)
	check("varken hopp mellan platser eller flygande drönare gör hjulspår", t.patches.is_empty())
	actors.player.x += 2.0
	t.sample(actors)
	var patch = t.patches.values()[0]
	var ink: PackedByteArray = patch.pixels.duplicate()
	t.sample(actors)
	check("en paus gör inte stigen djupare", patch.pixels == ink)
	actors.player.x -= 2.0
	t.sample(actors)
	var darker := false
	for i in patch.ink:
		darker = darker or patch.pixels[i] > ink[i]
	check("upprepade passager ökar slitaget", darker)
	for i in 24:
		patch.fade(i * Tracks.FADE)
	check("oanvänd stig växer igen", patch.ink.is_empty() and patch.pixels.count(0) == patch.pixels.size())
	t.reset()
	actors.couriers = [{"id": 1, "kind": "van", "dir": PI / 2, "pos": p + Vector2(12, 12)}]
	t.sample(actors)
	actors.couriers[0].pos.x += 2.0
	t.sample(actors)
	var marks: PackedByteArray = t.patches[Tracks.COLS + 1].pixels
	var row := 12 * Tracks.SCALE + 1
	var center := row * Tracks.SIZE + 13 * Tracks.SCALE + 1
	var wheel := roundi(Tracks.WIDTHS.van * Tracks.SCALE) * Tracks.SIZE
	check("två skilda hjulspår med gräs kvar i mitten", marks[center - wheel] > 0 and marks[center] == 0 and marks[center + wheel] > 0)
	t.reset()
	t.sample(actors)
	actors.couriers[0].id = 2
	actors.couriers[0].pos.x += 2.0
	t.sample(actors)
	check("ett annat fordon fortsätter inte det förras spår", t.patches.is_empty())

func _tree_tests() -> void:
	print("träd och ved")
	var s = Game.new_game()
	var sum0: int = s.checksum()
	# spelets regler för vad som växer var är samma som det Scenery ritar
	var sc = Scenery.new()
	sc.game = s
	var same := true
	var n_trees := 0
	var reeds := 0
	var shallow := true
	var diff := []
	for key in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(-4, 0), Vector2i(-8, 3), Vector2i(-12, -5), Vector2i(-18, 7), Vector2i(1, 8), Vector2i(-19, -8)]:
		var job: Dictionary = sc._start(key)
		var area: Rect2i = job.area
		Scenery._rows(job, s.ore)
		var drawn := {}
		for kind in job.lists:
			if kind == "reed":
				for cc in job.lists[kind]:
					var d := Game.lake_field(cc.x + 0.5, cc.y + 0.5)
					shallow = shallow and d > 0.0 and d < 0.019 and Game.terrain_at(cc.x, cc.y) == "vatten"
					reeds += 1
			elif kind not in ["grass", "flower"]:
				for cc in job.lists[kind]:
					drawn[cc] = kind
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var k: String = s.plant_kind(x, y)
				if k != drawn.get(Vector2i(x, y), ""):
					same = false
					if diff.size() < 5:
						diff.append([x, y, k, drawn.get(Vector2i(x, y), "")])
				if k in Game.TREE_KINDS:
					n_trees += 1
	sc.free()
	check("kaveldun växer bara i grunt sjövatten", reeds > 0 and shallow, reeds)
	check("spelet och bilden är överens om var träden står", same and n_trees > 100 and Game.SCENERY_CHUNK == Scenery.CHUNK and Game.SCENERY_EDGE == Scenery.EDGE, [n_trees, diff])

	# ett litet träd nära garaget
	var small := Vector2i(-999, 0)
	for r in range(1, 60):
		for y in range(14 - r, 14 + r + 1):
			for x in range(13 - r, 13 + r + 1):
				if small.x == -999 and s.tree_at(x, y) == "small" and s.world.at(x, y) == null:
					small = Vector2i(x, y)
		if small.x != -999:
			break
	check("det finns ett träd att hugga nära garaget", small.x != -999, small)
	s.player = Vector2(small.x + 20.5, small.y + 0.5)
	check("för långt bort går det inte att hugga", s.set_mining(small) != "" and s.mining == null)
	s.player = Vector2(small.x + 1.5, small.y + 0.5)
	check("trädet går att börja hugga", s.set_mining(small) == "" and s.mining != null and s.mining.tree)
	ticks(s, s.mine_ticks() * (B.CHOP_HITS.small - 1))
	check("efter tre hugg står trädet kvar", s.tree_at(small.x, small.y) == "small" and int(s.chop_hits.get(small, 0)) == 3 and int(s.store.get("ved", 0)) == 0, s.chop_hits)
	s.events.clear()
	ticks(s, s.mine_ticks())
	check("det fjärde hugget fäller trädet och ger ved", s.tree_at(small.x, small.y) == "" and s.felled.has(small) and int(s.store.get("ved", 0)) == B.WOOD_YIELD.small and s.chop_hits.is_empty(), [s.store, s.felled])
	check("fällningen syns som en händelse", s.events.any(func(e): return e.kind == "tree_fell" and e.cell == small))
	ticks(s, 2)
	check("huggningen slutar när trädet har fallit", s.mining == null)
	check("en stubbe går inte att hugga", s.set_mining(small) == "" and s.mining == null and s.plant_kind(small.x, small.y) in Game.TREE_KINDS)
	check("fällda träd räknas in i kontrollsumman", s.checksum() != sum0)
	var s2 = Game.from_bytes(s.to_bytes())
	check("fällda träd följer med i sparningen", s2 != null and s2.felled.has(small) and s2.tree_at(small.x, small.y) == "")
	var t2 = Game.from_text(s.to_text())
	check("fällda träd följer med i textsparningen", t2 != null and t2.felled.has(small))

	# ett stort träd i skogen
	var big := Vector2i(-999, 0)
	for y in range(-40, 60):
		for x in range(-300, -120):
			if big.x == -999 and s.tree_at(x, y) == "big" and s.terrain_at(x + 1, y) == "":
				big = Vector2i(x, y)
	check("det finns stora träd i skogen", big.x != -999, big)
	var drive = Game.new_game()
	drive.player = Game.plant_position(big.x, big.y) + Vector2(1.4, 0)
	drive.place_car(drive.player)
	drive.car.dir = PI / 2.0
	drive.toggle_car()
	drive.drive_car(1.0, 0.0, 0.13)
	check("även en stor stam faller när bilen kommer från sidan", drive.felled.has(big))
	var turn = Game.new_game()
	turn.player = Game.plant_position(-50, -60) - Vector2(1.12, 2.25)
	turn.place_car(turn.player)
	turn.beds[Game.bed_key(turn.garage, 1)] = {"inv":{}, "box":true}
	turn.toggle_car()
	turn.car.v = 7.0
	turn.car.steer = 1.0
	turn.drive_car(1.0, 1.0, 0.05)
	check("skåpets bakhörn träffar stammen i en sväng", turn.felled.has(Vector2i(-50,-60)))
	s.player = Vector2(big.x + 1.5, big.y + 0.5)
	s.exec_cmd({"op": "chop", "a": [big], "pos": s.player})
	check("ett hugg över nätet räknas", int(s.chop_hits.get(big, 0)) == 1)
	s.set_mining(big)
	ticks(s, s.mine_ticks() * B.CHOP_HITS.big)
	check("ett stort träd tar åtta hugg och ger mer ved", s.felled.has(big) and int(s.store.ved) == B.WOOD_YIELD.small + B.WOOD_YIELD.big, s.store)

	# träden växer upp igen efter ett dygn, men inte under en byggnad
	s.store["plat"] = 50
	s.player = Vector2(small.x + 1.5, small.y + 0.5)
	check("det går att bygga på en stubbe", s.build("floor", {"kind": "belt"}, small.x, small.y, 1, false) == null)
	s.events.clear()
	ticks(s, B.REGROW_TICKS + 200)
	check("det stora trädet har vuxit upp igen", not s.felled.has(big) and s.tree_at(big.x, big.y) == "big" and s.events.any(func(e): return e.kind == "tree_grew" and e.cell == big))
	check("under bandet växer inget upp", s.felled.has(small))
	s.remove_at("floor", small.x, small.y, false)
	ticks(s, 200)
	check("när bandet är rivet växer trädet upp", not s.felled.has(small) and s.tree_at(small.x, small.y) == "small")

	# malm bryts som förut
	s = Game.new_game()
	s.player = Vector2(27.5, 12.6)
	s.set_mining(Vector2i(27, 11))
	check("malm är inte ett träd", s.mining != null and not s.mining.tree and s.tree_at(27, 11) == "")
	check("veden har en modell och ett namn", Models.has("item_ved") and B.item_name("ved") == "Ved" and "ved" in B.ITEMS)

func _crew_tests() -> void:
	var yard = Demo.build("verkstadslag")
	check("verkstadslaget har fyra lediga, två som delar en syssla och två olika bilar",
		yard.robots.size() == 6 and yard.robots[4].chore != "" and yard.robots[4].chore == yard.robots[5].chore
		and yard.robots.slice(0, 4).all(func(r): return r.chore == "")
		and yard.cars.size() == 2 and Game.is_box(yard.vehicle_bed(2)))
	var helmets := {}
	for i in 5:
		var bot := Robot.build(i)
		var portrait := Robot.portrait(Robot.style(i))
		var head: Node3D = bot.get_node("Rig/Body/Head")
		var helmet: Mesh = head.get_node("Shell").mesh
		helmets[helmet] = true
		check("porträtt och hjälm delar samma modell " + str(i + 1), helmet == portrait.get_node("Head/Shell").mesh
			and helmet.get_surface_count() == 1 and head.get_node("Face").material_override != portrait.get_node("Head/Face").material_override)
		portrait.free()
		bot.free()
	check("fyra hjälmar oavsett hur många lärlingar", helmets.size() == 4)
	var member := Robot.build()
	var arm: Node3D = member.get_node("Rig/Body/ArmR")
	var tool: MeshInstance3D = arm.get_node("Tool")
	var box: Node3D = member.get_node("Rig/Body/Box")
	Robot.animate(member, 0.0, 1.0, {"selected": true})
	Robot.animate(member, 0.5, 1.0, {"selected": true})
	check("ledig lärling hälsar på val", arm.rotation.z > 1.0 and not tool.visible and not box.visible)
	var tools := {}
	for job in ["mine", "build", "chop", "tend"]:
		Robot.animate(member, 0.6, 1.0, {"selected": true, "work": true, "job": job, "carry": true})
		check("jobbet tar över hälsning och last " + job, tool.visible and not box.visible and arm.rotation.z < 0.3)
		tools[tool.mesh] = true
	check("hacka, klubba, yxa och kratta har var sitt nät", tools.size() == 4)
	for it in ["kol", "plat", "trad"]:
		Robot.animate(member, 0.7, 1.0, {"carry": true, "cargo": it, "job": "feed"})
		check("överlämning visar lasten " + it, not tool.visible and box.visible and box.get_node("Sample").mesh == Models.one_surface(Models.cargo_mesh("item_" + it)))
	Robot.animate(member, 0.8, 1.0, {"job": "feed"})
	Robot.animate(member, 1.04, 1.0, {"walk": true})
	check("nickar efter avlämning utan att stoppa gången", member.get_node("Rig/Body/Head").rotation.x < -0.2 and not box.visible)
	Robot.animate(member, 1.1, 1.0, {"watch": true})
	check("uppmärksam under upplärning, med händerna fria", not tool.visible and not box.visible
		and member.get_node("Rig/Body/Head/Face").material_override.albedo_texture == Robot._face("watch"))
	member.free()
	for kind in B.MACHINES.keys() + ["drill", "workbench", "dock", "car", "truck"]:
		var instance := Workshop.model(kind)
		var copy := Workshop.model(kind)
		check("beslagen följer modellen och delas " + kind, instance.has_node("Fittings")
			and instance.get_node("Fittings").mesh.get_surface_count() == 1
			and instance.get_node("Fittings").mesh == copy.get_node("Fittings").mesh)
		instance.free()
		copy.free()

func _workshop_detail_tests() -> void:
	_crew_tests()
	var workshop := Shapes.fitting("workshop")
	var tools := Shapes.fitting("bench_tools")
	check("uppfinnarverkstaden har eget bänkstativ och skärmar efter uppgraderingen",
		workshop.mesh != tools.mesh and workshop.mesh.get_surface_count() > 0 and tools.mesh.get_surface_count() > 0
		and workshop.mesh.get_aabb().size.x > 4.5 and workshop.mesh.get_aabb().size.y > 2.0)
	workshop.free()
	tools.free()
	var a := Shapes.cargo_gate("metall", false)
	var b := Shapes.cargo_gate("metall", false)
	var c := Shapes.cargo_gate("metall", true)
	var bounds := a.mesh.get_aabb()
	check("samma lastlucka återanvänds, rättvänd i båda riktningar och smalare än ett band",
		a.mesh == b.mesh and a.mesh != c.mesh and Models.one_surface(a.mesh).get_surface_count() == 1
		and bounds.size.x < 1.0 and bounds.position.z > -0.5 and bounds.end.y < 0.9, bounds)
	a.free()
	b.free()
	c.free()
	var s = Demo.build("hall")
	var g := Grid.new()
	var box = s.world.at(38, 12)
	var hall = s.world.at(42, 29)
	var design = s.get_version(box.module_id, box.version)
	var walls := GridView.FactoryCase.wall_spans(design)
	check("öppen motorlåda lämnar två portar åt väster och en åt öster",
		walls == [Vector3i(0, 0, 5), Vector3i(1, 0, 1), Vector3i(1, 2, 4), Vector3i(2, 0, 5), Vector3i(3, 0, 2)], walls)
	var odd := {"frame":Vector2i(9, 7), "ports":[
		{"edge":0, "offset":0, "dir":"in", "item":"metall"},
		{"edge":0, "offset":6, "dir":"in", "item":"koppar"},
		{"edge":2, "offset":8, "dir":"out", "item":null}],
		"card":{"inputs":[{"port":"0:0"}], "outputs":[{"port":"2:8"}]}}
	check("udda ram lämnar hörnportarna fria och stänger den oanvända porten",
		GridView.FactoryCase.wall_spans(odd) == [Vector3i(0, 1, 5), Vector3i(1, 0, 4), Vector3i(2, 1, 5), Vector3i(3, 0, 4)])
	var copies := []
	for source in [box, hall]:
		var v = s.get_version(source.module_id, source.version)
		var unit := g.add(Grid.make_instance(source.module_id, source.version, copies.size() * 12, 0, 1, v.frame))
		unit.flow.status = "work"
		copies.append(unit)
	g.add(Grid.make_belt(-2, 0, 1))
	var view := GridView.new()
	view._ready()
	view.setup(g, s, true)
	view.sync()
	# Testet körs före första scenen. Rökens emitter har ingen världsposition än.
	for unit in copies:
		view.fx[unit.id].local_coords = true
	view.animate(0.1, 0.25)
	var multi := GridView.FactoryCase.body(false, [{"item":"plat"}, {"item":"plat"}, {"item":"motor"}], Vector2i(8, 3))
	var lid: MeshInstance3D = multi.get_node("Lid")
	check("ett märke per utvara och samma beslag även på ett utdraget tak",
		lid.has_node("Badge_plat") and lid.has_node("Badge_motor") and lid.get_child_count() == 2
		and lid.mesh == view.nodes[copies[0].id].get_node("Inner/Body/Lid").mesh)
	multi.free()
	for unit in copies:
		var cooler: MeshInstance3D = view.nodes[unit.id].get_node("Inner/Body/Cooling")
		var high := GridView.FactoryCase.wire_contact(unit, Vector3(30, 2, -8), unit == copies[1], false)
		var low := GridView.FactoryCase.wire_contact(unit, Vector3(30, 2, -8), unit == copies[1], true)
		check("elkabeln går till närmaste hörn även med öppet tak på %s" % unit.module_id,
			high.y > 2.3 and low.y < 0.6 and [high, low].all(func(p): return absf(unit.x + unit.w - p.x) < 0.4 and absf(unit.y - p.z) < 0.4))
		var rotor: MeshInstance3D = cooler.get_child(0)
		var angle := rotor.rotation.y
		var inner: Node3D = view.nodes[unit.id].get_node("Inner")
		var roof := inner.get_node("Body/Lid") as MeshInstance3D
		check("vriden %s visar sin motor och har beslagen i en rityta" % unit.module_id,
			roof.has_node("Badge_motor") and roof.get_child_count() == 1 and roof.mesh.get_surface_count() == 1)
		var point: Vector3 = inner.basis * (cooler.get_parent().scale * rotor.position)
		check("två fläktar ryms på det vridna taket och går medan %s arbetar" % unit.module_id,
			cooler.get_child_count() == 2 and rotor.mesh == cooler.get_child(1).mesh and angle > 0.0
			and absf(point.x) < unit.w * 0.5 and absf(point.z) < unit.h * 0.5 and view.fx[unit.id].emitting)
		unit.flow.status = "starve"
		view.animate(0.1, 0.25)
		check("fläktar och ånga stannar när %s väntar" % unit.module_id, rotor.rotation.y == angle and not view.fx[unit.id].emitting)
	view.show_arrows = true
	view.far_view = true
	var phase: float = view.belt_mats[0].get_shader_parameter("drive")
	view.animate(0.0, 0.25)
	view.animate(0.0, 0.25)
	check("fjärrvyn visar statuslisten och döljer takdetaljerna", copies.all(func(u):
		var inside = view.nodes[u.id].get_node("Inner")
		return inside.get_node("Ring").visible and not inside.get_node("Body/Cooling").visible))
	check("pilar dämpar alla band utan att flytta bandytan när simuleringen står still",
		view.belt_mats.values().all(func(m): return m.get_shader_parameter("guide") and is_equal_approx(m.get_shader_parameter("drive"), phase)))
	view.show_arrows = false
	view.far_view = false
	view.animate(0.0, 0.75)
	check("bandytans fas följer varorna även mellan två steg", view.belt_mats.values().all(func(m):
		return not m.get_shader_parameter("guide") and is_equal_approx(m.get_shader_parameter("drive"), fposmod(phase + 1.5 / Grid.belt_step, 1.0))))
	view.free()

func _model_tests() -> void:
	print("maskiner, rörliga delar och fordon")
	var hall := Models.inst("hall")
	var body: MeshInstance3D = hall.find_child("Body", true, false)
	var panes := AABB()
	for i in body.mesh.get_surface_count():
		var mat := body.mesh.surface_get_material(i)
		if mat != null and mat.resource_name.begins_with("hall_window"):
			for pt in body.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				panes = panes.expand(body.transform * pt)
	# Karmarnas ytterplan ligger vid x = ±4,94 och z = ±3,94.
	check("hallens glas går fritt från karmarna på alla fyra sidor", panes.position.x < -4.96 and panes.end.x > 4.96 and panes.position.z < -3.96 and panes.end.z > 3.96, panes)
	hall.free()
	var view := GridView.new()
	for kind in B.MACHINES:
		var local := Vector3.ZERO
		var ok := true
		for rot in 4:
			var e := Grid.make_machine(kind, 3, 5, rot, "motor" if kind == "montering" else null)
			e.id = rot + 1
			var n := view._make(e, 0, [])
			var lamp: MeshInstance3D = n.get_node("StatusLamp")
			if rot == 0:
				local = lamp.position
			var offset := n.basis * lamp.position
			ok = ok and lamp.position.is_equal_approx(local) and absf(offset.x) < e.w * 0.5 and absf(offset.z) < e.h * 0.5
			ok = ok and lamp.mesh.get_faces().size() < 600
			n.free()
		check("statuslampan följer " + kind + " i alla fyra riktningar", ok)
	view.free()
	for kind in ["montering", "slipverk", "slutmontering", "dragverk"]:
		var a := Models.inst(kind)
		var b := Models.inst(kind)
		var part := a.find_child("Spin", true, false) as Node3D
		var other := b.find_child("Spin", true, false) as Node3D
		var state := {}
		var ok := part != null and other != null
		if ok:
			var start := other.transform
			for i in 64:
				GridView.move_tool(part, kind, 0.05, state)
				match kind:
					"montering":
						var tip := part.transform * Vector3(0.9, -0.42, 0)
						ok = ok and absf(tip.x) < 0.91 and absf(tip.z) < 0.91
					"slutmontering":
						ok = ok and part.basis.is_equal_approx(start.basis) and absf(part.position.z) < 1.27
					_:
						ok = ok and part.position.is_equal_approx(start.origin) and absf(part.basis.x.x - start.basis.x.x) < 0.001
			ok = ok and other.transform.is_equal_approx(start) and not part.transform.is_equal_approx(start)
		check("arbetsdelen rör sig i " + kind + " utan att påverka nästa maskin", ok)
		a.free()
		b.free()
	var truck := Models.inst("truck")
	Models.one(truck)
	var rolling := true
	for key in ["FrontAxle", "RearAxle"]:
		var axle := truck.find_child(key, true, false) as MeshInstance3D
		rolling = rolling and axle != null and absf(axle.position.y + axle.get_aabb().position.y) < 0.01 and axle.mesh.get_surface_count() == 1
	check("leveransbilens båda axlar har roterbara hjul på marken", rolling)
	truck.free()
	const DeliveryView = preload("res://scripts/delivery_view.gd")
	var delivery := DeliveryView.new()
	for hub in [false, true]:
		var pad := delivery.mesh("dock_hub" if hub else "dock")
		var base := DeliveryView.PAD_Y + pad.get_aabb().position.y
		var top := 1.38 if hub else 0.68
		check("drönarplattan vilar på " + ("centrallager" if hub else "lager"), base <= top and base > top - 0.06 and pad.get_surface_count() == 1, base)

func _look_tests() -> void:
	print("dygnet och malmens modeller")
	var d = Daylight.new()
	d.enabled = true
	check("ett nytt spel börjar på förmiddagen", is_equal_approx(d.time_of(0), Daylight.START) and Daylight.night_at(d.time_of(0)) == 0.0)
	check("ett dygn är 12 minuter och går runt", is_equal_approx(d.time_of(Daylight.DAY_TICKS), d.time_of(0)) and Daylight.DAY_TICKS == 12 * 60 * B.TPS)
	check("mitt på dagen är det ljust och inte varmt", Daylight.night_at(0.35) == 0.0 and Daylight.warm_at(0.35) < 0.01)
	check("vid solnedgången är ljuset varmt", Daylight.warm_at(Daylight.DUSK - 0.01) > 0.9 and Daylight.warm_at(0.0) == 1.0)
	check("natten kommer efter skymningen och är över till gryningen", is_equal_approx(Daylight.night_at(0.85), 1.0) and Daylight.night_at(Daylight.DUSK - 0.04) == 0.0 and Daylight.night_at(0.999) < 0.01)
	var steps_ok := true
	for i in 1000:
		steps_ok = steps_ok and absf(Daylight.night_at((i + 1) / 1000.0) - Daylight.night_at(i / 1000.0)) < 0.05
	check("natten kommer mjukt, utan hopp", steps_ok)
	d.enabled = false
	check("avstängt dygn står stilla på dagen", d.time_of(0) == Daylight.STILL and d.time_of(5000) == Daylight.STILL and Daylight.night_at(Daylight.STILL) == 0.0)
	d.fixed = 0.8
	check("tiden kan låsas för skärmbilder", d.time_of(123) == 0.8)
	d.free()
	var s = Demo.floor_phase()
	var sum0: int = s.checksum()
	var s2 = Game.from_bytes(s.to_bytes())
	ticks(s2, Daylight.DAY_TICKS / 40)
	ticks(s, Daylight.DAY_TICKS / 40)
	check("reglerna går likadant oavsett tid på dygnet", s.checksum() == s2.checksum() and s.checksum() != sum0)
	var all_ok := true
	var tris := {}
	for kind in B.RAW:
		for v in ["a", "b"]:
			var nm: String = "malm_%s_%s" % [kind, v]
			if not Models.has(nm):
				all_ok = false
				continue
			var m: Mesh = Models.mesh_of(nm)
			var n := 0
			for si in m.get_surface_count():
				n += m.surface_get_array_len(si) / 3
			tris[nm] = n
			var box: AABB = m.get_aabb()
			# en sten står på marken, ryms i ungefär en ruta och har flera material (sten och malm)
			all_ok = all_ok and m.get_surface_count() >= 3 and n >= 80 and n <= 400 and box.size.x < 1.15 and box.size.z < 1.15 and box.end.y > 0.3 and box.end.y < 1.2
	check("varje råvara har två malmmodeller med sten och synlig malm", all_ok and tris.size() == B.RAW.size() * 2, tris)
	check("varianterna ser olika ut", Models.mesh_of("malm_metall_a").get_aabb() != Models.mesh_of("malm_metall_b").get_aabb())
	# träd, buskar, stubbar och timmer
	var plants_ok := true
	var ptris := {}
	for nm in Shapes.PLANTS:
		var m: Mesh = Models.mesh_of(nm)
		var n := 0
		for si in m.get_surface_count():
			n += m.surface_get_array_len(si) / 3
		ptris[nm] = n
		var box: AABB = m.get_aabb()
		var tree: bool = nm.begins_with("trad_")
		# träden är ungefär två rutor höga och står på marken, det andra är lågt; inget är tyngre än 700 trianglar
		plants_ok = plants_ok and n >= 20 and n <= 700 and m.get_surface_count() >= (1 if nm == "trad_torr" else 2) and box.position.y > -0.1 \
			and (box.end.y > 1.4 and box.end.y < 2.8 if tree else box.end.y < 0.7)
	check("alla växter har en egen modell i lagom storlek", plants_ok and ptris.size() == 13, ptris)
	var used := {}
	var shares_ok := true
	for kind in Scenery.VARIANTS:
		var last := 0.0
		for v in Scenery.VARIANTS[kind]:
			shares_ok = shares_ok and v[0] > last and Models.has(v[1])
			last = v[0]
			used[v[1]] = true
		shares_ok = shares_ok and last == 1.0
	check("varje sorts växt har sina varianter, och alla modeller används", shares_ok and used.size() == Shapes.PLANTS.size(), used.keys())
	var r1: ArrayMesh = Shapes._rock_mesh(5, Vector3(0.3, 0.2, 0.3))
	var r2: ArrayMesh = Shapes._rock_mesh(5, Vector3(0.3, 0.2, 0.3))
	check("små block har 20 ytor, stora 80, och lövverk kan göras taggigare", Shapes._rock_mesh(5, Vector3(0.05, 0.05, 0.05)).surface_get_array_len(0) == 60
		and Shapes._rock_mesh(5, Vector3(0.3, 0.2, 0.3), -1, 0.42).get_aabb() != r1.get_aabb())
	check("en grankrans har taggig kant: dubbelt så många ytor som spetsar", Shapes._skirt_mesh(0.5, 0.4, 6, 1).surface_get_array_len(0) == 36)
	var mx: StandardMaterial3D = Shapes._matx(Color("6b4a32"), "bark")
	check("ytor med struktur har brus i färgen och i ytan, lagt på från tre håll", mx.albedo_texture != null and mx.normal_enabled and mx.normal_texture != null and mx.uv1_triplanar
		and is_same(mx.albedo_texture, Shapes._matx(Color.WHITE, "bark").albedo_texture) and not is_same(mx.albedo_texture, Shapes._matx(Color.WHITE, "rock").albedo_texture))
	var far_ok := true
	for nm in ["trad_tall", "trad_lov", "malm_metall_a"]:
		var lods: Array = RenderingServer.mesh_get_surface(Models.mesh_of(nm).get_rid(), 1).get("lods", [])
		far_ok = far_ok and lods.size() >= 2
	check("träd och malm har enklare modeller för långt håll", far_ok)
	check("ett stort stenblock är fint delat, lika varje gång", r1.surface_get_array_len(0) == 240 and r1.get_aabb() == r2.get_aabb() and r1.get_aabb() != Shapes._rock_mesh(6, Vector3(0.3, 0.2, 0.3)).get_aabb())

func _freight_tests() -> void:
	print("transportnätet")
	var s = Demo.floor_phase()
	s.unlocks.append("barare")
	s.store = {"plat": 300, "stal": 100, "motor": 60}
	var a := Grid.make_sink(20, 33, 0, "depot")
	var b := Grid.make_sink(40, 33, 0, "depot")
	s.world.add(a)
	s.world.add(b)
	a.inv = {"motor": 200, "plat": 13}
	var pa := Vector2(20.5, 31.5)
	var pb := Vector2(40.5, 31.5)
	var route := [{"k": "load", "p": pa, "c": Vector2i(20, 33), "items": []},
		{"k": "go", "p": Vector2(30.5, 28.5)}, {"k": "unload", "p": pb, "c": Vector2i(40, 33), "items": []}]
	check("inspelning klarar en lång tur och retur över kartan", B.CARRIER_STEPS > 640 and Game.valid_cmd(cmd("buy_carrier", [route], pa)))
	check("linjer och terminalregler är nätkommandon", Game.valid_cmd(cmd("teach_line", [1, route], pa)) and Game.valid_cmd(cmd("buy_for_line", [1], pa)) and Game.valid_cmd(cmd("assign_line", [2, 1], pa)) and Game.valid_cmd(cmd("set_terminal", [20, 33, "motor", 40, 5], pa)))
	check("avvisa orimliga saldo-, reserv- och varuval", not Game.valid_cmd(cmd("set_terminal", [20, 33, "motor", 10, 11], pa)) and not Game.valid_cmd(cmd("set_terminal", [20, 33, "motor", B.HUB_CAP + 1, 5], pa)) and not Game.valid_cmd(cmd("set_terminal", [20, 33, "guld", 0, 0], pa)))
	check("vanligt lager nekar 401 vid utförandet även om ett centrallager får ta emot mer", s.exec_cmd(cmd("set_terminal", [20, 33, "motor", 401, 5], pa)) != null and not a.has("terminal"))
	s.buy_carrier(route)
	var c: Dictionary = s.carriers[0]
	check("ett saknat linjenummer kostar ingenting", s.buy_for_line(999) != null and s.store.motor == 54)
	check("extra bärare kostar och ansluts till originalet", s.buy_for_line(1) == null and s.lines.size() == 1 and s.line_members(1).size() == 2 and s.store.motor == 48)
	var other: Dictionary = s.carriers[1]
	var legacy = s.snapshot()
	legacy.erase("lines")
	for old in legacy.carriers:
		old.erase("line")
	var imported = Game.from_dict(legacy)
	check("äldre bärare får egna linjer även när vägen ser likadan ut", imported.lines.size() == 2 and imported.carriers[0].line != imported.carriers[1].line)
	check("flytta befintlig bärare till delad linje och radera tom linje", imported.assign_line(2, 1) == null and imported.line_members(1).size() == 2 and imported.delete_line(1) != null and imported.delete_line(2) == null and imported.lines.size() == 1)
	s.set_terminal(20, 33, "motor", 0, 10)
	s.set_terminal(40, 33, "motor", 100, 0)
	ticks(s, B.CARRIER_ACT_TICKS)
	check("två fordon reserverar tillsammans rätt antal, även vid samtidig lastning", c.carry == {"motor": 80} and other.carry == {"motor": 20} and a.inv == {"motor": 100, "plat": 13}, [a.inv, c.carry, other.carry])
	var eta: Dictionary = Game.Freight.arrival(s, c)
	check("ankomsten avser lossning efter kröken", eta.st.k == "unload" and eta.ticks > 2 * B.TPS and Game.Freight.carrier_for(s, "motor").id == c.id)
	var new_route := route.duplicate(true)
	new_route[1].p.y = 36.0
	check("en misslyckad ominspelning lämnar båda fordonen i fred", s.teach_line(1, [route[0]]) != null and not c.has("pending") and s.lines[0].rev == 1)
	ticks(s, 6)
	var pos := Vector2(c.x, c.y)
	s.teach_carrier(2, new_route)
	check("en ominspelning ger båda fordonen en väntande ändring utan hopp", s.lines[0].rev == 2 and c.pending and other.pending and c.route == route and Vector2(c.x, c.y) == pos and other.carry.motor == 20)
	var guest = Game.from_bytes(s.to_bytes())
	ticks(s, eta.ticks - 6)
	check("färdtiden stämmer med simuleringen och lasten ligger kvar vid ankomst", Vector2(c.x, c.y).distance_to(pb) <= 0.05 and c.carry.motor == 80)
	ticks(s, 1)
	check("båda byter till den nya vägen vid stoppet", not c.has("pending") and c.route == new_route and other.route == new_route and other.step == 2 and other.carry.motor == 20)
	s.set_terminal(40, 33, "motor", 60, 0)
	guest.set_terminal(40, 33, "motor", 60, 0)
	ticks(s, B.CARRIER_ACT_TICKS)
	ticks(guest, eta.ticks - 6 + 1 + B.CARRIER_ACT_TICKS)
	check("sänkt mål mitt under färd ger dellossning och kö utan svinn", b.inv.motor == 60 and c.carry.motor == 20 and other.carry.motor == 20 and c.state == "wait_goal")
	check("nätkopia med väntande ruttbyte går lika", guest.checksum() == s.checksum())
	check("endast faktiskt lossade varor under senaste minuten räknas", Game.Freight.rate(s.lines[0], s.tick_n) == 60 and Game.Freight.rate(s.lines[0], s.tick_n + B.TICKS_PER_MIN) == 0)
	s.set_terminal(40, 33, "plat", 0, 0)
	ticks(s, B.CARRIER_ACT_TICKS)
	check("fel filter behåller lasten och visar orsaken", c.state == "wait_filter" and c.carry.motor == 20 and other.carry.motor == 20)
	s.set_terminal(40, 33, "motor", 100, 0)
	ticks(s, B.CARRIER_ACT_TICKS)
	var home: Dictionary = Game.Freight.arrival(s, c)
	check("båda lossar färdigt och hemfärden följer den nya kröken", b.inv.motor == 100 and c.carry.is_empty() and other.carry.is_empty() and home.st.k == "load" and home.ticks > eta.ticks)
	ticks(s, home.ticks + B.CARRIER_ACT_TICKS)
	check("när saldot är uppnått väntar bäraren vid källan", c.state == "wait_goal" and a.inv.motor == 100)
	s.set_terminal(40, 33, "", 0, 0)
	ticks(s, B.CARRIER_ACT_TICKS)
	check("reserven och andra varor stannar vid källan", a.inv == {"motor": 10, "plat": 13} and c.carry.motor + other.carry.motor == 90)
	var copy = Game.from_text(s.to_text())
	check("terminalval och aktiv linje bevaras i textsparning", copy.world.at(20, 33).terminal.reserve == 10 and copy.line_members(1).size() == 2 and copy.lines[0].rev == 2)
	s.scrap_carrier(1)
	s.scrap_carrier(2)
	check("en linje i biblioteket kan användas igen efter skrotning", s.lines.size() == 1 and s.buy_for_line(1) == null and s.carriers[0].route == new_route)
	var net = Demo.build("transport")
	var station: Dictionary = net.world.at(-477, -162)
	var plant: Dictionary = net.world.at(-506, -164)
	var before: int = plant.made
	var recharged: int = station.made
	check("tre bärare kör två linjer och fyra batteristopp", net.lines.size() == 2 and net.line_members(2).size() == 2 and net.lines[0].route.size() == 4 and net.has_truck())
	ticks(net, 360 * B.TPS)
	check("verklig returfrakt laddar om batterier och klarar båda beställningarna", net.side_idx == 6 and station.made >= recharged + 11 and plant.made == before + 90 and Game.Freight.rate(net.lines[0], net.tick_n) == 4)
	var bank: Dictionary = net.world.at(-502, -162)
	net.set_terminal(-498, -161, "batteri", 0, 4)
	ticks(net, 150 * B.TPS)
	check("en reserv som håller kvar alla returer stoppar batteridriften", not bank.lit and net.carriers[0].state == "wait_reserve" and net.world.at(-498, -161).inv.batteri > 0)
	before = plant.made
	ticks(net, 60 * B.TPS)
	check("utan returer ger vinden bara sex tackor per minut", plant.made - before == 6, plant.made - before)
	net.set_terminal(-498, -161, "batteri", 0, 0)
	ticks(net, 90 * B.TPS)
	before = plant.made
	ticks(net, 60 * B.TPS)
	check("släppt returreserv återstartar laddningen och full drift utan handmatning", bank.lit and plant.made - before == 15, plant.made - before)
	Game.new_game().sync_locks()

func _carrier_tests() -> void:
	print("bäraren")
	var s = Demo.floor_phase()
	for u in ["bil", "lager", "lastbil"]:
		if not s.has_unlock(u):
			s.unlocks.append(u)
	s.player = Vector2(20.5, 30.5)
	s.store = {"plat": 100, "stal": 30, "motor": 20}
	s.build("floor", {"kind": "lager"}, 20, 33, 0, false)
	s.build("floor", {"kind": "lager"}, 40, 33, 0, false)
	var a = s.world.at(20, 33)
	var b = s.world.at(40, 33)
	Grid.inv_add(a, "motor", 100)
	Grid.inv_add(a, "plat", 60)
	var pa := Vector2(20.5, 31.5)
	var pb := Vector2(40.5, 31.5)
	var route := [{"k": "load", "p": pa, "c": Vector2i(20, 33), "items": ["motor"]}, {"k": "go", "p": Vector2(30.5, 28.5)},
		{"k": "unload", "p": pb, "c": Vector2i(40, 33), "items": []}]
	check("bäraren kräver forskning", s.buy_carrier(route) == B.t("Research the Carrier first (F)."))
	s.unlocks.append("barare")
	check("en rutt utan stopp duger inte", s.buy_carrier([{"k": "go", "p": pa}]).begins_with("Rutten har inga stopp"))
	check("en rutt som bara lastar duger inte", s.buy_carrier([route[0]]).begins_with("Rutten lossar aldrig"))
	check("ett stopp där det inte står något lager faller bort", s.buy_carrier([route[0], {"k": "unload", "p": pb, "c": Vector2i(50, 50), "items": []}]).begins_with("Rutten lossar aldrig"))
	check("bäraren byggs, kostar och börjar där rutten börjar", s.buy_carrier(route) == null and s.carriers.size() == 1 and s.store.motor == 20 - 6
		and s.store.plat == 58 and s.store.stal == 20 and Vector2(s.carriers[0].x, s.carriers[0].y) == pa, s.store)
	var c: Dictionary = s.carriers[0]
	ticks(s, B.CARRIER_ACT_TICKS + 1)
	check("den lastar bara den visade sorten, fyra buntar", c.carry.get("motor", 0) == 80 and not c.carry.has("plat") and a.inv.motor == 20 and a.inv.plat == 60, [c.carry, a.inv])
	ticks(s, 5)
	check("och kör sedan vidare längs vägpunkten", c.state == "go" and c.y < pa.y and c.x > pa.x, [c.x, c.y])
	ticks(s, 100)
	check("den lossar allt i det andra lagret", int(b.inv.get("motor", 0)) == 80 and Game.carrier_load(c) == 0, [b.inv, c.carry, c.state])
	ticks(s, 200)
	check("nästa varv tar resten", int(b.inv.get("motor", 0)) == 100 and not a.inv.has("motor"), [a.inv, b.inv])
	ticks(s, 200)
	check("när det inte finns något att hämta väntar den vid lagret", c.state == "wait_load" and Vector2(c.x, c.y).distance_to(pa) < 0.1 and Game.carrier_load(c) == 0, c)
	Grid.inv_add(a, "motor", 5)
	ticks(s, B.CARRIER_ACT_TICKS + 2)
	check("och åker så fort det finns något", c.carry.get("motor", 0) == 5 and c.state == "go", c)
	# fullt lager dit den ska lossa
	b.inv = {}
	for i in B.LAGER_SLOTS:
		Grid.inv_add(b, B.ITEMS[i], B.STACK if B.ITEMS[i] != "motor" else 0)
	var full: bool = Grid.inv_room(b, "motor") == 0
	if not full:
		b.inv = {}
		var k := 0
		for it in B.ITEMS:
			if it != "motor" and k < B.LAGER_SLOTS:
				Grid.inv_add(b, it, 1)
				k += 1
	ticks(s, 150)
	check("är lagret fullt väntar den med lasten kvar", c.state == "wait_full" and c.carry.get("motor", 0) == 5 and Grid.inv_room(b, "motor") == 0, [c.state, c.carry, Grid.inv_room(b, "motor")])
	b.inv = {}
	ticks(s, B.CARRIER_ACT_TICKS + 2)
	check("och lossar när det blir plats", int(b.inv.get("motor", 0)) == 5 and Game.carrier_load(c) == 0, b.inv)
	# lagret rivs
	Grid.inv_add(a, "motor", 40)
	for i in 400:
		if Game.carrier_load(c) == 40:
			break
		ticks(s, 1)
	s.player = Vector2(40.5, 31.5)
	s.remove_at("floor", 40, 33)
	ticks(s, 150)
	check("är lagret rivet står den kvar där och säger det", c.state == "lost" and Vector2(c.x, c.y).distance_to(pb) < 0.1 and Game.carrier_load(c) == 40, c)
	# ny rutt, nätet, sparning, skrotning
	s.build("floor", {"kind": "lager"}, 40, 33, 0, false)
	var back := [{"k": "load", "p": pb, "c": Vector2i(40, 33), "items": []}, {"k": "unload", "p": pa, "c": Vector2i(20, 33), "items": []}]
	check("bäraren får en ny rutt och lasten följer med", s.exec_cmd(cmd("teach_carrier", [int(c.id), back], pa, 2)) == null and c.route.size() == 2 and c.step == 0 and Game.carrier_load(c) == 40)
	check("rutten går att läsa i ord", Game.route_text(route) == "lastar motor → lossar allt", Game.route_text(route))
	# en rutt som slutar långt från starten körs samma väg tillbaka, inte rakt hem
	var bend := [{"k": "load", "p": Vector2(0, 0)}, {"k": "go", "p": Vector2(10, 0)}, {"k": "unload", "p": Vector2(10, 10)}]
	var ring := [{"k": "load", "p": Vector2(0, 0)}, {"k": "go", "p": Vector2(10, 0)}, {"k": "unload", "p": Vector2(10, 10)}, {"k": "go", "p": Vector2(0, 4)}]
	check("en rutt som slutar långt från starten är öppen, en som går runt är det inte", Game.route_open(bend) and not Game.route_open(ring) and not Game.route_open([bend[0]]))
	var cc := {"route": bend, "step": 2}
	var seq := []
	for i in 6:
		s._carrier_next(cc)
		seq.append([int(cc.step), cc.get("back", false)])
	check("öppen rutt: tillbaka genom vägpunkterna och sedan framåt igen", seq == [[1, true], [0, true], [1, false], [2, false], [1, true], [0, true]], seq)
	var cr := {"route": ring, "step": 3}
	s._carrier_next(cr)
	check("en rutt som går runt börjar om från början", int(cr.step) == 0 and not cr.get("back", false), cr)
	check("kommandona för bäraren godkänns", Game.valid_cmd(cmd("buy_carrier", [route], pa)) and Game.valid_cmd(cmd("teach_carrier", [1, back], pa)) and Game.valid_cmd(cmd("scrap_carrier", [1], pa)))
	check("en rutt med en okänd vara eller fel slags steg godkänns inte", not Game.valid_cmd(cmd("buy_carrier", [[{"k": "load", "p": pa, "c": Vector2i(1, 1), "items": ["guld"]}]], pa))
		and not Game.valid_cmd(cmd("buy_carrier", [[{"k": "mine", "p": pa}]], pa)) and not Game.valid_cmd(cmd("buy_carrier", [[{"k": "go", "p": 3}]], pa)))
	var s2 = Game.from_bytes(s.to_bytes())
	check("bärarna sparas och läses in", s2 != null and s2.checksum() == s.checksum() and s2.carriers.size() == 1 and s2.carriers[0].route.size() == 2)
	ticks(s, 60)
	ticks(s2, 60)
	check("och går likadant på två datorer", s2.checksum() == s.checksum())
	var motors: int = s.store.motor
	var load: int = int(c.carry.get("motor", 0))
	check("skrotad bärare ger tillbaka material och last", s.scrap_carrier(int(c.id)) == null and s.carriers.is_empty() and s.store.motor == motors + 6 + load, s.store)
	s.store = Grid.add_cost(Grid.add_cost(s.store, B.CARRIER_COST), B.CARRIER_COST)
	for i in B.CARRIER_MAX:
		s.store = Grid.add_cost(s.store, B.CARRIER_COST)
		s.buy_carrier(route)
	check("det finns ett tak för antalet bärare", s.carriers.size() == B.CARRIER_MAX and s.buy_carrier(route).begins_with("Du kan ha högst"))

func _relay_catalog_tests() -> void:
	print("alla verktyg vid fältreläet")
	var s = Demo.floor_phase()
	Demo.hall_draft(s)
	var hall: Dictionary = s.seal()
	s.free_copies = 0
	s.unlocks.append_array(["rela", "robot", "mall", "sorter", "lastbil", "odling", "matare", "sol", "biokraft", "batteribank",
		"vatska", "aluminium", "batteri", "skordare", "fraktion"])
	var ice := Vector2i(B.ICE_FIELD)
	var c := ice + Vector2i(1, 13)
	s.player = Vector2(ice) + Vector2(2.5, 12.0)
	s.store = {"plat": 100, "stal": 100, "motor": 30, "kretskort": 50, "trad": 100}
	s.build("floor", {"kind": "rela"}, ice.x + 4, ice.y + 9, 0)
	s.build("floor", {"kind": "power", "ptype": "vind"}, ice.x + 7, ice.y + 9, 0)
	s.build("floor", {"kind": "lager"}, ice.x + 1, ice.y + 10, 0)
	var depot = s.world.at(ice.x + 1, ice.y + 10)
	s.buy_robot(ice.x + 2, ice.y + 11)
	s.player = Vector2(36.0, 20.0)
	s.store = {}
	ticks(s, 5)
	var r = s.robots[0]
	var tools := []
	for kind in B.LOGISTICS_COST:
		tools.append({"kind": kind, "filter": "metall"} if kind == "sorter" else {"kind": kind})
	for pt in B.POWER:
		tools.append({"kind": "power", "ptype": pt})
	for vt in B.FLUID_PARTS:
		tools.append({"kind": "vatska", "vt": vt})
	tools.append({"kind": "copy", "module_id": "m1"})
	tools.append({"kind": "copy", "module_id": hall.module_id})
	for t in tools:
		var pos := c
		if t.kind == "drill":
			pos = ice + Vector2i(0, 2)
		elif t.get("vt") == "pump":
			pos = Vector2i(4, -194) # strand strax innanför täckningsgränsen
		var cost: Dictionary = s.tool_cost(t)
		for it in cost:
			Grid.inv_add(depot, it, cost[it])
		var order := cmd("place_site", [t, pos.x, pos.y, 1], s.player)
		var issue = s.exec_cmd(order)
		var pending = s.site_at(pos.x, pos.y)
		for i in 300:
			if s.sites.is_empty():
				break
			s.tick_n += 1
			s._tick_builder(r, 1.0, 1)
		var part = s.world.at(pos.x, pos.y)
		check("fjärrbygge ur lager %s" % str(t), Game.valid_cmd(order) and issue == null and pending != null
			and part != null and Game.tool_of(part) == t and part.w == pending.w and part.h == pending.h
			and s.sites.is_empty() and s.store.is_empty() and r.carry.is_empty() and depot.inv.is_empty(),
			[issue, r.state, depot.inv, r.carry, Game.tool_of(part) if part != null else null])
		if part != null:
			s.world.remove(part.id)
	# Ett nytt centrallager får inte byggas ovanpå lärlingen när södra kanten är spärrad.
	for dx in 2:
		s.world.add(Grid.make_power("pole", c.x + dx, c.y + 2))
	for it in B.LOGISTICS_COST.central:
		Grid.inv_add(depot, it, B.LOGISTICS_COST.central[it])
	s.place_site({"kind": "central"}, c.x, c.y, 0)
	ticks(s, 350)
	var hub = s.world.at(c.x, c.y)
	check("lärlingen bygger från en öppen sida av hela ritningen", hub != null and hub.has("hub")
		and not Rect2i(c, Vector2i(2, 2)).has_point(Vector2i(floori(r.x), floori(r.y))), [r.x, r.y, r.state])
	s.unlocks.erase("aluminium")
	check("reläet kräver fortfarande upplåst teknik", s.place_site({"kind": "vatska", "vt": "raffinaderi"}, c.x + 4, c.y, 0) != null and s.sites.is_empty())
	s.unlocks.append("aluminium")
	var bench_tool := {"kind": "machine", "mtype": "press"}
	check("en bänkmaskin blir ingen omöjlig byggplats", not Game.valid_cmd(cmd("place_site", [bench_tool, c.x + 4, c.y, 0], s.player))
		and s.place_site(bench_tool, c.x + 4, c.y, 0) != null and s.sites.is_empty())
	var a := c + Vector2i(-20, 6)
	var b := c + Vector2i(26, 6)
	var belt := {"kind": "belt"}
	var pipe := {"kind": "vatska", "vt": "ror"}
	s.in_car = true
	var plan := Planner.plan(s, "floor", belt, a, b, 0, true)
	check("Ctrl-drag når över utposten med tom ryggsäck även från bilen", plan.error == "" and plan.cells.size() >= 47
		and plan.cells.all(func(p): return s.in_relay(p.x, p.y)) and s.sites.is_empty(), [plan.error, plan.cells.size()])
	s.in_car = false
	var outside := Planner.plan(s, "floor", pipe, a, c + Vector2i(55, 0), 0, true)
	check("distansplanering stoppar hela draget vid täckningsgränsen", outside.error == B.t("Too far away – outside field relay coverage.") and outside.cells.is_empty(), outside)
	var rel = s.relays()[0]
	var pw: float = rel.pw
	rel.pw = 0.0
	var dark := Planner.plan(s, "floor", belt, a, b, 0, true)
	check("Ctrl-drag förklarar ett strömlöst relä", dark.error == B.t("The field relay has no power – connect power to build remotely.") and dark.cells.is_empty())
	rel.pw = pw
	var left := c + Vector2i(0, 5)
	var right := left + Vector2i(7, 0)
	s.place_site({"kind": "vatska", "vt": "raffinaderi"}, left.x, left.y, 0)
	s.place_site({"kind": "vatska", "vt": "tank"}, right.x, right.y, 0)
	s.place_site({"kind": "central"}, left.x + 4, left.y, 0)
	var route := Planner.plan(s, "floor", pipe, left + Vector2i.ONE, right, 1, true)
	check("rör fäster i maskinritningar och går runt väntande byggnader", route.error == "" and route.cells.size() >= 4
		and route.cells.all(func(p): return s.site_at(p.x, p.y) == null), route)
	s.clear_sites()
	# Två delar. Den östra ligger precis utanför cirkeln.
	s.templates.append({"id": "kant", "name": "Kant", "w": 3, "h": 1, "parts": [
		{"t": {"kind": "matare"}, "x": 0, "y": 0, "rot": 1}, {"t": belt, "x": 2, "y": 0, "rot": 1}]})
	var edge := ice + Vector2i(43, 10)
	check("stämpelns förhandsvisning och klick tar bara med delar inom täckningen", s.stamp_fit("kant", edge.x, edge.y) == 1
		and s.stamp("kant", edge.x, edge.y) == null and s.sites.size() == 1 and s.sites[0].t.kind == "matare", s.sites)
	s.clear_sites()
	for i in B.SITE_MAX - 2:
		s.sites.append({"x": 100 + i, "y": 120, "w": 1, "h": 1, "t": belt})
	var full := Planner.plan(s, "floor", belt, a, a + Vector2i(3, 0), 0, true)
	check("förhandsvisningen stoppar för långa drag innan någon del läggs", full.error == B.t("The route needs %d build sites. Space left for %d.") % [4, 2]
		and s.sites.size() == B.SITE_MAX - 2, full)

func _rela_tests() -> void:
	print("fältreläet")
	var s = Demo.floor_phase()
	check("fältreläet finns i forskningsträdet och bygger på ritningsstämpeln", B.research_def("rela") != null and B.research_def("rela").needs == "mall")
	check("fältreläet är låst innan det forskas fram", not s.tool_unlocked({"kind": "rela"}) and s.build("floor", {"kind": "rela"}, 35, 18, 0, false) != null)
	# forska fram fältreläet
	s.research_done.append_array(["robot", "mall"])
	s.unlocks.append_array(["robot", "mall", "lager"])
	s.store = {"plat": 200, "stal": 200, "kretskort": 200, "motor": 200, "trad": 200}
	check("forskningen för fältreläet kan startas när mallen är klar", s.start_research("rela") == "")
	s.player = B.PLAYER_START
	s.deliver_research("rela")
	ticks(s, 3000)
	check("forskningen låser upp fältreläet", s.research_is_done("rela") and s.has_unlock("rela") and s.tool_unlocked({"kind": "rela"}))
	# bygg en utpost långt norrut (nära isfältet, ~170 rutor bort)
	var ix: int = int(B.ICE_FIELD.x)
	var iy: int = int(B.ICE_FIELD.y)
	s.player = Vector2(ix + 5.0, iy + 12.0)
	var bag0: Dictionary = s.store.duplicate()
	check("fältreläet byggs och kostar varor", s.build("floor", {"kind": "rela"}, ix + 4, iy + 9, 0) == null
		and s.world.at(ix + 4, iy + 9).kind == "rela" and s.store.plat == bag0.plat - B.LOGISTICS_COST.rela.plat)
	ticks(s, 5)
	var rel = s.world.at(ix + 4, iy + 9)
	check("fältreläet drar el och är nere utan kraft", s.power_demand_of(rel) == B.RELAY_KW and not s.relay_online(rel)
		and s.troubles().any(func(t): return t.what == "rela" and t.kind == "noel"), [rel, s.troubles()])
	# åk hem 170 rutor söderut och försök bygga på distans utan el
	s.player = Vector2(36.0, 20.0)
	var dark_err = s.place_site({"kind": "belt"}, ix + 1, iy + 8, 2)
	check("utan el går det inte att fjärrbygga, och spelet säger varför", typeof(dark_err) == TYPE_STRING and dark_err.contains("ingen el") and s.sites.is_empty(), dark_err)
	# koppla in el på utposten
	s.build("floor", {"kind": "power", "ptype": "vind"}, ix + 7, iy + 9, 0, false)
	s.build("floor", {"kind": "lager"}, ix + 1, iy + 10, 0, false)
	var lg = s.world.at(ix + 1, iy + 10)
	Grid.inv_add(lg, "plat", 40)
	Grid.inv_add(lg, "trad", 20)
	s.player = Vector2(ix + 2.5, iy + 12.0)
	s.buy_robot(ix + 2, iy + 11)
	ticks(s, 5)
	check("med el är fältreläet uppkopplat och försvinner ur felen", s.relay_online(rel)
		and not s.troubles().any(func(t): return t.what == "rela"), [rel, s.troubles()])
	# hem igen: nu går fjärrbygge inom 40 rutor, men inte utanför 40 rutor
	s.player = Vector2(36.0, 20.0)
	var far_err = s.place_site({"kind": "belt"}, ix + 55, iy + 9, 1)
	check("utanför radien på 40 rutor går det inte, och spelet säger varför", typeof(far_err) == TYPE_STRING and far_err.contains("utanför fältreläets"), far_err)
	var bag_before: Dictionary = s.store.duplicate()
	check("inom radien läggs byggplatser utan att gubben är där och utan att ta ur ryggsäcken",
		s.place_site({"kind": "belt"}, ix + 1, iy + 8, 2) == null
		and s.place_site({"kind": "drill"}, ix, iy + 2, 2) == null
		and s.sites.size() == 2 and s.store == bag_before, [s.sites.size(), s.store == bag_before])
	check("klick på fjärr-byggplats bygger den inte ur ryggsäcken", str(s.build_site(ix + 1, iy + 8)).contains("Lärlingarna") and s.store == bag_before)
	s.set_site_rot(ix + 1, iy + 8, 1)
	check("att vrida en fjärr-byggplats ändrar riktningen", s.site_at(ix + 1, iy + 8).rot == 1)
	# lärlingen på platsen bygger fjärr-byggplatserna ur det lokala lagret
	ticks(s, 900)
	check("lärlingen bygger fjärr-byggplatserna ur utpostens lager, ryggsäcken orörd",
		s.sites.is_empty() and s.world.at(ix + 1, iy + 8) != null and s.world.at(ix, iy + 2) != null
		and s.world.at(ix, iy + 2).kind == "drill" and s.store == bag_before and int(lg.inv.get("plat", 0)) == 40 - 1 - 8,
		[s.sites.size(), s.world.at(ix, iy + 2), lg.inv])
	# Raffinaderiet behöver mer än en bunt och ska betalas helt ur utpostens lager.
	var ref := {"kind": "vatska", "vt": "raffinaderi"}
	var rx := ix + 1
	var ry := iy + 13
	s.unlocks.append("vatska")
	check("låst raffinaderi nekas även på distans", s.site_error(ref, rx, ry, 0) == B.t("Not unlocked yet.") and s.place_site(ref, rx, ry, 0) != null)
	s.unlocks.append("aluminium")
	var pump := {"kind": "vatska", "vt": "pump"}
	var shore_err := B.t("The water pump must stand at the edge of a lake.")
	check("en fjärrpump kräver strandkant både vid pekning och klick", s.site_error(pump, rx, ry, 0) == shore_err and s.place_site(pump, rx, ry, 0) == shore_err)
	check("fjärrbygge utanför reläet ger täckningsfel", s.site_error(ref, ix + 55, ry, 0) == far_err and s.place_site(ref, ix + 55, ry, 0) == far_err)
	Grid.inv_add(lg, "stal", 12)
	Grid.inv_add(lg, "motor", 3)
	var before_ref: int = lg.inv.plat
	var ref_cmd := cmd("place_site", [ref, rx, ry, 0], s.player)
	check("fjärrklick reserverar hela raffinaderiet och behåller ryggsäcken", Game.valid_cmd(ref_cmd) and s.exec_cmd(ref_cmd) == null and s.site_at(rx + 2, ry + 2) != null and s.store == bag_before)
	var pipe := {"kind": "vatska", "vt": "ror"}
	check("röret kan planeras vid sidan av byggplatsen och inte inuti", s.place_site(pipe, rx + 2, ry + 1, 0) != null and s.place_site(pipe, rx + 3, ry + 1, 0) == null)
	ticks(s, 900)
	var built = s.world.at(rx, ry)
	check("lärlingen bygger raffinaderiet med anslutet rör ur lagret", built != null and built.get("vt") == "raffinaderi" and s.world.fluid_links(built).size() == 1 and s.sites.is_empty() and lg.inv.plat == before_ref - 11 and lg.inv.get("stal", 0) == 0 and lg.inv.get("motor", 0) == 0 and s.store == bag_before, [lg.inv, s.sites])
	# fjärr-rivning lägger materialet i utpostens lager, aldrig i ryggsäcken
	var plat_in_lg: int = int(lg.inv.get("plat", 0))
	var stored: Dictionary = lg.inv
	lg.inv = {"plat":B.LAGER_CAP - 1}
	var cargo_belt = s.world.at(ix + 1, iy + 8)
	cargo_belt.item = "motor"
	check("fjärrivning kräver plats för lasten också", s.remove_at("floor", cargo_belt.x, cargo_belt.y) != null and s.world.at(cargo_belt.x, cargo_belt.y).item == "motor" and lg.inv == {"plat":B.LAGER_CAP - 1} and s.store == bag_before)
	lg.inv = stored
	var old_motors: int = lg.inv.get("motor",0)
	check("fjärr-rivning lägger materialet i utpostens lager, inte i ryggsäcken",
		s.remove_at("floor", ix + 1, iy + 8) == null and s.world.at(ix + 1, iy + 8) == null
		and int(lg.inv.get("plat", 0)) == plat_in_lg + 1 and lg.inv.get("motor",0) == old_motors + 1 and s.store == bag_before, [lg.inv, s.store == bag_before])
	# utan ledigt lager vid utposten nekas fjärr-rivning
	check("utan annat lager vid utposten kan sista lagret inte rivas på distans",
		typeof(s.remove_at("floor", ix + 1, iy + 10)) == TYPE_STRING and s.world.at(ix + 1, iy + 10) != null)
	# nätspel + sparning
	var pp: Vector2 = s.player
	check("kommandon för fältreläet och fjärr-vridning godkänns i nätspel",
		Game.valid_cmd(cmd("build", ["floor", {"kind": "rela"}, ix + 10, iy + 10, 0], pp))
		and Game.valid_cmd(cmd("place_site", [{"kind": "rela"}, ix + 10, iy + 10, 0], pp))
		and Game.valid_cmd(cmd("set_site_rot", [ix + 1, iy + 8, 2], pp))
		and not Game.valid_cmd(cmd("set_site_rot", [ix + 1, iy + 8, 9], pp)))
	var rcmd := cmd("place_site", [{"kind": "belt"}, ix + 1, iy + 8, 2], pp, 2)
	check("fjärr-byggplats fungerar genom exec_cmd med spelarens position långt bort",
		s.exec_cmd(rcmd) == null and s.site_at(ix + 1, iy + 8) != null)
	var s2 = Game.from_bytes(s.to_bytes())
	check("fältreläet sparas, läses in och ger samma kontrollsumma",
		s2 != null and s2.checksum() == s.checksum() and s2.relays().size() == 1)

## Språk: koden står på engelska, och varje text som visas ska finnas i den svenska tabellen.
func _lang_specs(s: String) -> Array:
	var re := RegEx.create_from_string("%[-+0-9.]*[sdf%]")
	return re.search_all(s).map(func(m): return m.get_string())

func _lang_tests() -> void:
	print("språk")
	var sv = B.LANGS.sv
	var wanted := {} # text -> var den står
	var re := RegEx.create_from_string("\\bt\\(\"((?:[^\"\\\\]|\\\\.)*)\"\\)")
	for dir in ["res://scripts", "res://scripts/sim"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd") or f.begins_with("lang_"):
				continue
			var src := FileAccess.open(dir.path_join(f), FileAccess.READ).get_as_text()
			for m in re.search_all(src):
				wanted[m.get_string(1).c_unescape()] = f
	var code_n := wanted.size()
	for it in B.ITEM_INFO:
		wanted[B.ITEM_INFO[it].name] = "ITEM_INFO"
	for k in B.MACHINES:
		wanted[B.MACHINES[k].name] = "MACHINES"
	for k in B.POWER:
		wanted[B.POWER[k].name] = "POWER"
	for k in B.RECIPES:
		if B.RECIPES[k].has("name"):
			wanted[B.RECIPES[k].name] = "RECIPES"
	for k in B.UNLOCK_NAMES:
		wanted[B.UNLOCK_NAMES[k]] = "UNLOCK_NAMES"
	for r in B.RESEARCH:
		for key in ["name", "text", "when_text"]:
			if r.has(key):
				wanted[r[key]] = "RESEARCH"
	for list in [B.ORDERS, B.SIDE_ORDERS, B.ICE_ORDERS]:
		for o in list:
			for key in ["text", "flavor", "short"]:
				if o.has(key):
					wanted[o[key]] = "ORDERS"
	for k in B.NAME_KEYS:
		wanted[k] = "NAME_KEYS"
	var main_s = load("res://scripts/main.gd")
	var HudS = load("res://scripts/hud.gd")
	for d in [main_s.CARRIER_STATE, main_s.ROBOT_STATE, HudS.ALERT_NAMES, HudS.BUS_NAMES]:
		for k in d:
			wanted[d[k]] = "lägen"
	for w in HudS.DANGER_WORDS:
		wanted[w] = "DANGER_WORDS"
	for tb in HudS.LIB_TABS:
		wanted[tb[1]] = "LIB_TABS"
	for spec in Game.Distribution.VEHICLES.values():
		wanted[spec.label] = "Distribution"
	wanted[Game.NO_CAR_SPOT] = "NO_CAR_SPOT"
	var missing := []
	var bad_spec := []
	for en in wanted:
		if not sv.T.has(en):
			if not sv.SAME.has(en):
				missing.append([wanted[en], en])
		elif _lang_specs(en) != _lang_specs(sv.T[en]):
			bad_spec.append(en)
	check("koden har text att översätta, och allt går genom B.t", code_n > 700, code_n)
	check("svenskan har varje text som koden och speltalen visar", missing.is_empty(), missing.slice(0, 8))
	check("platshållarna är desamma och i samma ordning på båda språken", bad_spec.is_empty(), bad_spec.slice(0, 5))
	B.set_lang("en")
	var en_ok: bool = B.t("Seal the bench") == "Seal the bench" and B.item_name("plat") == "Plate" and B.cost_label({"plat": 2}) == "2 plate" and B.cost_label({}) == "free"
	var en_names: bool = B.tname("Plåtlinje") == "Plate line" and B.tname("Syssla 3") == "Chore 3" and B.tname("Mall 12") == "Template 12" and B.tname("Min fabrik 2") == "Min fabrik 2"
	B.set_lang("sv")
	check("engelska är språket i koden, svenska slås upp", en_ok and B.t("Seal the bench") == "Försegla bänken" and B.item_name("plat") == "Plåt" and B.cost_label({}) == "gratis" and B.t("finns inte i tabellen") == "finns inte i tabellen")
	check("standardnamn lagras på engelska och visas på valt språk, också ur äldre sparningar", en_names and B.tname("Plate line") == "Plåtlinje" and B.tname("Chore 3") == "Syssla 3" and B.tname("Template 12") == "Mall 12" and B.tname("Min fabrik 2") == "Min fabrik 2" and B.tname("Plåtlinje") == "Plåtlinje")
	B.set_lang("xx")
	check("ett okänt språk blir engelska", B.lang == "en" and B.t("Seal the bench") == "Seal the bench")
	B.set_lang("sv")
	check("spelläget innehåller ingen översatt text: ett nytt spel är likadant på båda språken", _lang_state("sv") == _lang_state("en"))
	B.set_lang("sv")

## Ett litet spel som får standardnamn och meddelanden, som text.
func _lang_state(l: String) -> String:
	B.set_lang(l)
	var g = Game.new_game()
	g.unlocks.append_array(["robot", "mall", "drill"])
	g.save_template(0, 0, 4, 4, "")
	for i in 40:
		g.tick()
	return str(g.checksum()) + "|" + str(g.templates.map(func(q): return q.name))

## Ihopkopplade lager: önskemål per lager, och lediga lärlingar som flyttar överskott dit det fattas.
func _distribution_tests() -> void:
	print("distribution mellan lager")
	var plan := preload("res://scripts/delivery_path.gd").new()
	var s = Demo.freight_yard()
	var a = s.world.at(38,30)
	var b = s.world.at(38,43)
	a.inv = {"stal":500,"motor":200}
	b.inv = {"plat":240}
	s.lager_want(a.x,a.y,"plat",140)
	s.lager_want(b.x,b.y,"stal",190)
	s.lager_want(b.x,b.y,"motor",60)
	s.supply_rule(b.id,"urgent","motor",true)
	s.supply_rule(b.id,"disabled_supply","van",true)
	var path := plan.plan(plan.snapshot(s,a,b,"van"))
	var op := cmd("distribution_link",[a.id,b.id,"van",0,path],s.player)
	var guest = Game.from_bytes(s.to_bytes())
	check("planeringen hittar en väg och samma köp i nätspel", path.size() >= 2 and Game.valid_cmd(op) and s.exec_cmd(op) == guest.exec_cmd(op) and s.checksum() == guest.checksum())
	check("ogiltiga vägval avvisas", not Game.valid_cmd(cmd("distribution_link",[a.id,a.id,"van",0,path],s.player)) and not Game.valid_cmd(cmd("distribution_link",[a.id,b.id,"van",0,PackedVector2Array([Vector2.INF,path[0]])],s.player)))
	check("ett okänt val kan inte skriva ett godtyckligt fält i ett lager", not Game.valid_cmd(cmd("supply_rule",[a.id,"inv","plat",true],s.player)))
	var v: Dictionary = s.couriers[0]
	ticks(s,11)
	check("avstängda fordonslag hämtar inget åt mottagaren", v.carry.is_empty() and v.booking == {"plat":140})
	check("lastning visar rätt förbindelse även före en tom utresa", Game.Distribution.trip_stop(v) == b.id and Game.Distribution.serves(v, a.id) and Game.Distribution.serves(v, b.id))
	var pickup := false
	var returning := false
	for tick in 180:
		s.tick()
		if v.state == "out":
			pickup = Game.Distribution.state_text(v) == B.t("Picking up supplies")
		if v.state == "return":
			returning = v.to == a.id and Game.Distribution.trip_stop(v) == b.id
	check("en bokad retur med tomt flak visas som hämtning", pickup)
	check("på hemvägen behåller turen sitt kundlager", returning)
	check("föraren hämtar en ren returfrakt", a.inv.plat == 140 and b.inv.plat == 100)
	check("hemma igen är förbindelsen kvar men ingen tur pågår", Game.Distribution.serves(v, b.id) and Game.Distribution.trip_stop(v) == 0)
	s.supply_rule(b.id,"disabled_supply","van",false)
	ticks(s,11)
	check("föraren prioriterar stjärnan och fyller resten av flaket", v.carry.get("motor",0) == 60 and v.carry.get("stal",0) == 100 and s.haul_short(b,"motor") == 0, v)
	var restored = Game.from_bytes(s.to_bytes())
	var disk = Game.from_text(s.to_text())
	ticks(s,400)
	ticks(restored,400)
	ticks(disk,400)
	check("pågående leverans fortsätter efter laddning och nätanslutning", s.checksum() == restored.checksum() and disk.world.at(38,43).inv == b.inv)
	check("en färdig förbindelse håller rätt lager utan tomma rundturer", b.inv.stal == 190 and b.inv.motor == 60 and v.trips == 3 and v.state == "idle",v)
	var legacy: Dictionary = s.to_dict()
	legacy.erase("couriers")
	legacy.erase("next_courier")
	check("äldre sparningar kan lägga till sin första förbindelse", Game.from_dict(legacy).next_courier == 1 and Game.from_dict(legacy).couriers.is_empty())
	s = Demo.freight_yard()
	a = s.world.at(38,30)
	b = s.world.at(38,43)
	a.inv = {"stal":200}
	b.inv = {"motor":80}
	s.lager_want(b.x,b.y,"stal",170)
	s.lager_want(a.x,a.y,"motor",40)
	s.distribution_link(a.id,b.id,"moped",0,plan.plan(plan.snapshot(s,a,b,"moped")))
	s.distribution_link(a.id,b.id,"van",0,path)
	ticks(s,11)
	check("två fordon dubbelbokar varken ut- eller hemleverans", s.haul_status(b,"stal").amount == 170 and s.haul_status(a,"motor").amount == 40 and s.haul_spare(b,"motor") == 40 and s.haul_short(b,"stal") == 0)
	v = s.couriers[1]
	var stock: int = s.store.stal
	var load: int = v.carry.get("stal",0)
	s.distribution_remove(v.id,0)
	check("skrotning frigör bokning och återlämnar last och material en gång", s.store.stal == stock + load + 12 and s.haul_short(b,"stal") == load and s.distribution_remove(v.id,0) != null)
	var route := [{"k":"load","p":Vector2(42,31),"c":Vector2i(38,30),"items":["stal"]},{"k":"unload","p":Vector2(42,44),"c":Vector2i(38,43),"items":["stal"]}]
	var c := {"route":route,"step":0,"carry":{}}
	s.carriers.append(c)
	s.robots.append({"haul":{"from":Vector2i(38,30),"to":Vector2i(38,43),"got":false,"it":"stal","n":10}})
	a.inv.stal = 200
	s.lager_want(b.x,b.y,"stal",int(s.couriers[0].carry.stal) + 30)
	Game.Freight.pickup(s,c,route[0],a)
	check("inspelad linje räknar både lärling och flakmoped", c.carry.get("stal",0) == 20 and s.haul_short(b,"stal") == 0,c)
	s = Demo.freight_yard()
	a = s.world.at(38,30)
	b = s.world.at(38,43)
	a.inv = {"stal":320}
	b.inv = {}
	s.lager_want(b.x,b.y,"stal",160)
	s.distribution_link(a.id,b.id,"van",0,path)
	# Den vanliga spelvyn har redan byggt gångnätet när spelaren bygger på vägen.
	s.walk_map.prepare(s)
	var wall = s.world.add(Grid.make_sink(39,38,0,"depot"))
	ticks(s,150)
	v = s.couriers[0]
	check("ett nytt hinder stoppar fordonet med lasten kvar", v.state == "blocked" and v.carry.get("stal",0) == 160 and b.inv.is_empty(), v)
	s.world.remove(wall.id)
	b.inv = {"trad":B.HUB_CAP}
	ticks(s,180)
	check("ändrat utrymme under leverans ger lasten tillbaka utan förlust", a.inv.stal == 320 and not b.inv.has("stal") and v.carry.is_empty(),v)
	b.inv.clear()
	var detour := plan.plan(plan.snapshot(s,a,b,"van",null,PackedVector2Array([Vector2(46.5,36.5)])))
	check("egen vägpunkt bevaras i förslaget", detour.has(Vector2(46.5,36.5)),detour)
	var guide := {"route":[route[0],{"k":"go","p":Vector2(45.5,36.5)},route[1]]}
	check("en inspelad linje ger vägpunkter åt båda håll",plan.recorded(guide,a,b) == PackedVector2Array([Vector2(45.5,36.5)]) and plan.recorded(guide,b,a) == plan.recorded(guide,a,b))
	var gone = Game.from_bytes(s.to_bytes())
	ticks(gone,11)
	gone.world.remove(b.id)
	ticks(gone,240)
	check("rivet kundlager skickar hem lasten och visar saknat stopp",gone.world.at(38,30).inv.stal == 320 and gone.couriers[0].state == "lost" and gone.couriers[0].carry.is_empty())
	var flight := plan.plan(plan.snapshot(s,a,b,"air"))
	check("drönaren kräver egen forskning", s.distribution_link(a.id,b.id,"air",0,flight) is String)
	s.unlocks.append("lastdronare")
	s.store = {"aluminium":32,"motor":20,"batteri":4,"kretskort":20}
	s.distribution_remove(v.id,0)
	s.distribution_link(a.id,b.id,"air",0,flight)
	v = s.couriers[0]
	ticks(s,60)
	check("drönaren lämnar lasten i lagret tills batteriet räcker", v.state == "battery" and v.carry.is_empty() and a.inv.stal == 320)
	a.inv["laddat"] = 1
	ticks(s,460)
	check("drönaren levererar 40 i taget och återlämnar tomt batteri", b.inv.stal == 160 and v.trips == 4 and a.inv.batteri == 1 and not a.inv.has("laddat") and is_equal_approx(v.power,496.0),v)
	s = Demo.distribution()
	check("sex lager och fyra fordon i provfabriken", s.depots().size() >= 6 and s.couriers.size() == 4 and s.couriers[0].legs.size() == 2)
	var second: int = s.world.at(44,63).id
	check("bara distributionsbilen är kopplad till det andra stoppet", s.couriers.filter(func(unit): return Game.Distribution.serves(unit, second)) == [s.couriers[0]])
	ticks(s,1600)
	check("samma bil försörjer två mottagare och levererar returlasten", s.world.at(26,64).inv.plat == 280 and s.world.at(44,63).inv.motor == 140 and s.world.at(24,44).inv.ram == 120)
	check("alla fordon återvänder när behovet är täckt", s.couriers.all(func(unit): return unit.to == 0 and unit.state == "idle" and unit.carry.is_empty()) and s.world.at(24,44).inv.stal == 480 and s.world.at(24,44).inv.litium == 120)
	check("ett stopp kan tas bort när fordonet är hemma", s.distribution_remove(1,s.world.at(44,63).id) == null and s.couriers[0].legs.size() == 1)
	check("borttaget stopp försvinner ur fordonets förbindelser", not Game.Distribution.serves(s.couriers[0], second))

func _buffer_tests() -> void:
	print("buffertlager")
	var s = Demo.freight_yard()
	var a = s.world.at(38, 30)
	var b = s.world.at(38, 43)
	var c = s.world.add(Grid.make_sink(27, 43, 0, "depot"))
	a.inv = {"stal": 300}
	b.inv = {}
	c.inv = {}
	s.lager_want(b.x, b.y, "stal", 150)
	s.lager_want(c.x, c.y, "stal", 100)
	check("vanliga behov skyddar fortfarande hela målet", Game.haul_limit(b, "stal") == 150 and s.haul_short(b, "stal") == 150)
	var op := cmd("lager_keep", [b.x, b.y, "stal", 100], s.player)
	var guest = Game.from_bytes(s.to_bytes())
	check("bufferten fungerar även i nätspel", Game.valid_cmd(op) and s.exec_cmd(op) == null and guest.exec_cmd(op) == null
		and s.checksum() == guest.checksum() and Game.haul_limit(b, "stal") == 100)
	check("ogiltiga gränser och varor nekas", not Game.valid_cmd(cmd("lager_keep", [b.x, b.y, "stal", -1], s.player))
		and s.lager_keep(b.x, b.y, "stal", 151) != null and s.lager_keep(b.x, b.y, "motor", 0) != null)
	var plan := preload("res://scripts/delivery_path.gd").new()
	s.distribution_link(a.id, b.id, "van", 0, plan.plan(plan.snapshot(s, a, b, "van")))
	s.distribution_link(b.id, c.id, "moped", 0, plan.plan(plan.snapshot(s, b, c, "moped")))
	ticks(s, 12)
	var saved = Game.from_text(s.to_text())
	ticks(s, 1000)
	ticks(saved, 1000)
	check("två turer med 50 stål till nästa lager och påfyllning till 150", a.inv.get("stal") == 50 and b.inv.get("stal") == 150
		and c.inv.get("stal") == 100 and s.couriers.size() == 2 and s.couriers[1].trips == 2, [a.inv,b.inv,c.inv])
	check("sparad buffert fylls på även efter laddning", saved.world.at(b.x,b.y).get("keep") == {"stal":100}
		and saved.world.at(b.x,b.y).inv == b.inv and saved.world.at(c.x,c.y).inv == c.inv)
	s.lager_minimum(b.x,b.y,"stal",125)
	check("högre lägsta saldo skyddas även mot vidare leverans", s.haul_spare(b,"stal") == 25)
	s.lager_minimum(b.x,b.y,"stal",0)
	s.lager_keep(c.x,c.y,"stal",80)
	c.inv.stal = 75
	a.inv.clear()
	var job = s._find_haul({"x":b.x,"y":b.y})
	check("lärlingar ser bara vad nästa buffert behöver upp till sitt skydd", s.nearby_surplus(c).get("stal") == 5
		and job != null and job.n == 5, job)
	ticks(s, 500)
	check("två buffertar skickar inte samma last i en slinga", b.inv.get("stal") == 145 and c.inv.get("stal") == 80
		and s.couriers[1].trips == 3 and s.couriers[1].state == "idle")
	s.lager_keep(b.x, b.y, "stal", 0)
	check("ett rent mellanlager lämnar ut allt", s.haul_spare(b, "stal") == 145 and s.haul_short(b, "stal") == 5)
	s.lager_want(b.x, b.y, "stal", -1)
	s.lager_want(b.x, b.y, "stal", 150)
	s.lager_want(c.x, c.y, "stal", 40)
	check("raderade och sänkta behov har inget gammalt buffertvärde", not b.has("keep") and not c.has("keep") and Game.haul_limit(b, "stal") == 150 and Game.haul_limit(c, "stal") == 40)

func _fleet_limit_tests() -> void:
	var s = Demo.freight_yard()
	var plan := preload("res://scripts/delivery_path.gd").new()
	var a = s.world.at(38, 30)
	var b = s.world.at(38, 43)
	var path := plan.plan(plan.snapshot(s, a, b, "moped"))
	# Ett fullt lass var. Två omgångar från samma lager skulle dölja en för låg gräns.
	a.inv = {"stal": 1920}
	b.inv = {}
	s.lager_want(b.x, b.y, "stal", 1920)
	for i in 24:
		s.store = Game.Distribution.VEHICLES.moped.cost.duplicate()
		s.distribution_link(a.id, b.id, "moped", 0, path)
		if i == 11:
			s = Game.from_text(s.to_text())
			a = s.world.at(38, 30)
			b = s.world.at(38, 43)
	check("en sparning med tolv distributionsfordon kan utökas till 24", s.couriers.size() == 24)
	s.store = Game.Distribution.VEHICLES.van.cost.duplicate()
	var before: Dictionary = s.store.duplicate()
	var van_path := plan.plan(plan.snapshot(s, a, b, "van"))
	var refused = s.distribution_link(a.id, b.id, "van", 0, van_path)
	check("det 25:e fordonet nekas utan att något dras", refused == B.t("All %d distribution vehicles are in use.") % 24 and s.store == before and s.next_courier == 25, refused)
	var last: Dictionary = s.couriers.back()
	var c = s.world.add(Grid.make_sink(27, 30, 0, "depot"))
	var extra := plan.plan(plan.snapshot(s, a, c, "moped", last))
	var added = s.distribution_link(a.id, c.id, "moped", last.id, extra)
	check("ett nytt stopp får plats även vid full fordonspark", added is Dictionary and last.legs.size() == 2 and s.store == before)
	ticks(s, 12)
	check("24 samtidiga laster täcker exakt behovet", s.haul_status(b, "stal").amount == 1920 and s.couriers.all(func(v): return v.carry.get("stal", 0) == 80))
	var saved = Game.from_bytes(s.to_bytes())
	ticks(s, 250)
	ticks(saved, 250)
	check("hela fordonsparken levererar och återvänder även efter laddning", saved.checksum() == s.checksum() and b.inv.get("stal") == 1920 and s.couriers.all(func(v): return v.trips == 1 and v.state == "idle"))
	s.distribution_remove(last.id, 0)
	var replaced = s.distribution_link(a.id, b.id, "van", 0, van_path)
	check("en frigjord plats kan användas av en annan fordonstyp", replaced is Dictionary and replaced.id == 25 and s.couriers.size() == 24)

func _haul_lager(s, x: int, y: int):
	s.player = Vector2(x + 0.5, y + 2.5)
	return s.world.at(x, y) if s.build("floor", {"kind": "lager"}, x, y, 0) == null else null

func _haul_tests() -> void:
	print("ihopkopplade lager")
	var s = Demo.floor_phase()
	s.unlocks.append_array(["lager", "robot"])
	s.store = {"plat": 400, "trad": 300, "motor": 40, "stal": 40}
	var c = null
	for y in range(30, 70):
		for x in range(-40, 20):
			if c == null and s.world.is_free(x, y, 30, 8) and Game.ground_error(x, y, 30, 8) == "":
				var ore := false
				for dy in 8:
					for dx in 30:
						ore = ore or s.ore_at(x + dx, y + dy) != null
				if not ore:
					c = Vector2i(x, y)
	check("det finns en fri plats för lagren", c != null)
	if c == null:
		return
	var a = _haul_lager(s, c.x + 1, c.y + 1)
	var b = _haul_lager(s, c.x + 12, c.y + 1)
	check("två lager ställs ut", a != null and b != null)
	if a == null or b == null:
		return
	Grid.inv_add(a, "plat", 40)
	Grid.inv_add(a, "trad", 15)
	check("summan per vara räknas över alla lager", s.stock_totals() == {"plat": 40, "trad": 15} and s.depots_with("plat") == [a] and s.depots_with("motor").is_empty(), s.stock_totals())
	check("ett lager får ett önskemål", s.lager_want(b.x, b.y, "plat", 25) == null and b.want == {"plat": 25} and s.haul_short(b, "plat") == 25 and s.haul_spare(a, "plat") == 40)
	check("ett önskemål går bara att sätta på ett lager", s.lager_want(c.x + 20, c.y + 5, "plat", 10) == "Det är inget lager.")
	check("kommandot för önskemål kontrolleras", Game.valid_cmd({"op": "lager_want", "a": [1, 2, "plat", 40], "pos": Vector2.ZERO, "car": false})
		and not Game.valid_cmd({"op": "lager_want", "a": [1, 2, "skrot", 40], "pos": Vector2.ZERO, "car": false})
		and not Game.valid_cmd({"op": "lager_want", "a": [1, 2, "plat", 99999], "pos": Vector2.ZERO, "car": false}))
	ticks(s, 600)
	check("utan lärling flyttas ingenting", int(a.inv.get("plat", 0)) == 40 and b.get("inv", {}).is_empty())
	s.player = Vector2(c.x + 6.5, c.y + 4.5)
	check("lärlingen ställs ut", s.buy_robot(c.x + 6, c.y + 3) == null and s.robots.size() == 1)
	var r: Dictionary = s.robots[0]
	ticks(s, 40)
	check("en ledig lärling tar en flytt och hämtar i lagret med överskott", r.get("haul") != null and r.haul.it == "plat" and r.haul.to == Vector2i(b.x, b.y) and r.state in ["fetch", "haul"], r)
	check("det som är på väg räknas, så att ingen hämtar samma varor två gånger", s.haul_short(b, "plat") == 25 - int(r.haul.n) and (r.haul.got or s.haul_spare(a, "plat") == 40 - int(r.haul.n)))
	var back = Game.from_bytes(s.to_bytes())
	check("önskemål och påbörjad flytt följer med i sparningen", back != null and back.checksum() == s.checksum() and back.world.at(b.x, b.y).want == {"plat": 25} and back.robots[0].haul.it == "plat", [back != null, back.checksum() == s.checksum() if back != null else 0])
	ticks(s, 2400)
	check("lärlingen bär tills önskemålet är fyllt och inte mer", int(b.inv.get("plat", 0)) == 25 and int(a.inv.get("plat", 0)) == 15 and r.get("haul") == null and r.carry.is_empty() and r.state == "idle", [a.inv, b.inv, r])
	check("det som ingen har önskat sig ligger kvar", int(a.inv.get("trad", 0)) == 15 and not b.inv.has("trad"))
	# ett lager med eget önskemål lämnar bara det som ligger över
	s.lager_want(a.x, a.y, "trad", 10)
	s.lager_want(b.x, b.y, "trad", 20)
	check("ett lager med önskemål lämnar bara överskottet", s.haul_spare(a, "trad") == 5 and s.haul_short(b, "trad") == 20)
	ticks(s, 1200)
	check("överskottet flyttas, resten ligger kvar", int(a.inv.get("trad", 0)) == 10 and int(b.inv.get("trad", 0)) == 5, [a.inv, b.inv])
	s.lager_want(b.x, b.y, "trad", -1)
	check("ett önskemål går att ta bort", b.want == {"plat": 25} and s.haul_short(b, "trad") == 0)
	# för långt bort: det är bärarens jobb
	var far = _haul_lager(s, c.x + 12 + int(B.HAUL_RANGE) + 6, c.y + 1) if s.world.is_free(c.x + 12 + int(B.HAUL_RANGE) + 6, c.y + 1, 1, 1) and Game.ground_error(c.x + 12 + int(B.HAUL_RANGE) + 6, c.y + 1, 1, 1) == "" else null
	if far != null:
		s.lager_want(far.x, far.y, "plat", 10)
		ticks(s, 400)
		check("lager längre bort än räckvidden lämnas åt bärare", far.get("inv", {}).is_empty() and r.get("haul") == null)
	# byggplatser går före
	s.lager_want(b.x, b.y, "plat", 35)
	s.player = Vector2(c.x + 6.5, c.y + 6.5)
	Grid.inv_add(a, "plat", 60)
	Grid.inv_add(a, "trad", 60)
	check("en byggplats läggs", s.place_site({"kind": "lager", "site": true}, c.x + 6, c.y + 1, 0) == null and s.sites.size() == 1, s.sites)
	ticks(s, 12)
	check("byggplatser går före flytt mellan lager", r.get("haul") == null and int(s.sites[0].by) == int(r.id) if not s.sites.is_empty() else false, r)
	ticks(s, 2400)
	check("efter bygget fortsätter flytten", s.sites.is_empty() and int(b.inv.get("plat", 0)) == 35, [b.inv, r])
	s.scrap_robot(int(r.id))
	check("skrotad lärling lämnar inga reservationer", s.haul_spare(a, "plat") == int(a.inv.get("plat", 0)) - 0)

## Odling: skott ur stora träd, odlingsbädd, bördighet, och lärlingen som sköter bädden.
func _odling_tests() -> void:
	print("odling")
	var s = Demo.floor_phase()
	s.store = {"plat": 400, "trad": 300, "motor": 40, "ved": 100}
	# varje fällt träd ger ett skott
	var small = null
	for y in range(-40, 80):
		for x in range(-90, 50):
			if small == null and s.world.at(x, y) == null and s.ore_at(x, y) == null and s.tree_at(x, y) == "small":
				small = Vector2i(x, y)
	check("det finns ett träd att fälla", small != null)
	if small == null:
		return
	s.player = Vector2(small.x + 0.5, small.y + 1.5)
	for i in B.CHOP_HITS.small:
		s.chop(small)
	check("ett fällt träd ger ved och ett skott", int(s.store.get("ved", 0)) == 100 + B.WOOD_YIELD.small and int(s.store.get("savskott", 0)) == 1, s.store)
	check("odlingen är låst innan skottet är upptäckt", not s.has_unlock("savskott") and s.build("floor", {"kind": "odling"}, 0, 0, 0) == "Inte upplåst ännu.")
	ticks(s, 20)
	check("första skottet öppnar grenen i forskningen", s.has_unlock("savskott") and B.research_def("odling").when == "savskott" and B.research_def("odling").unlocks == ["odling", "plantskola"])
	s.unlocks.append_array(["odling", "plantskola", "lager", "robot"])
	var c = null
	for y in range(30, 70):
		for x in range(-40, 20):
			if c == null and s.world.is_free(x, y, 12, 9) and Game.ground_error(x, y, 12, 9) == "":
				var ore := false
				for dy in 9:
					for dx in 12:
						ore = ore or s.ore_at(x + dx, y + dy) != null
				if not ore:
					c = Vector2i(x, y)
	check("det finns en fri plats för bädden", c != null)
	if c == null:
		return
	s.player = Vector2(c.x + 2.5, c.y + 5.5)
	var plat0: int = int(s.store.plat)
	check("bädden byggs för plåt och ved och tar tre gånger tre rutor", s.build("floor", {"kind": "odling"}, c.x + 1, c.y + 1, 0) == null and int(s.store.plat) == plat0 - 8
		and s.world.at(c.x + 3, c.y + 3) != null and s.world.at(c.x + 3, c.y + 3).kind == "odling" and s.world.at(c.x + 4, c.y + 1) == null)
	var bed = s.world.at(c.x + 1, c.y + 1)
	check("en ny bädd är tom och bördig", bed.plots == [-1, -1, -1, -1] and bed.fert == B.FERT_MAX and Game.bed_empty(bed) == 4 and Game.bed_wants(bed) == 4)
	s.store.erase("savskott")
	check("utan skott går det inte att plantera", s.tend(bed.x, bed.y) == "Du har inga skott. Fäll ett träd, eller låt en plantskola göra skott av savbark.")
	s.store["savskott"] = 6
	check("skott ur ryggsäcken planteras, och jorden tar inte fler än den behöver", s.tend(bed.x + 2, bed.y + 2) == null and bed.plots == [0, 0, 0, 0] and int(s.store.savskott) == 2)
	check("inget är moget direkt", s.tend(bed.x, bed.y) == "Inget är moget än.")
	ticks(s, B.GROW_TICKS - 20)
	check("träden växer men är inte mogna förrän efter 48 sekunder", Game.bed_ripe(bed) == 0 and int(bed.plots[0]) > 800, bed.plots)
	ticks(s, 40)
	check("efter 48 sekunder är alla fyra mogna", Game.bed_ripe(bed) == 4, bed.plots)
	check("rutan beskriver bädden på svenska", load("res://scripts/hud.gd")._bed_text(bed) == "[color=#ffb52e][b]4 mogna[/b][/color]\nJorden: [b]100 %[/b] bördig", load("res://scripts/hud.gd")._bed_text(bed))
	s.store["savskott"] = 0
	s.store.erase("savskott")
	check("skörden ger bark och tär på jorden", s.tend(bed.x, bed.y) == null and int(s.store.get("savbark", 0)) == 4 * B.BARK_YIELD and bed.fert == B.FERT_MAX - 4 * B.FERT_HARVEST and bed.plots == [-1, -1, -1, -1], [s.store, bed])
	ticks(s, 100)
	check("jorden återhämtar sig långsamt av sig själv", bed.fert == B.FERT_MAX - 4 * B.FERT_HARVEST + 5 * B.FERT_REGEN, bed.fert)
	bed.fert = 300
	s.store["savskott"] = 20
	check("handplantering sparar skott till nästa bädd", s.tend(bed.x, bed.y) == null and bed.plots == [0, 0, 0, 0] and bed.fert == 300 and s.store.savskott == 16)
	check("mylla ner skott är ett eget val", s.mulch_bed(bed.x, bed.y) == null and bed.fert == 300 + 4 * B.FERT_COMPOST and s.store.savskott == 12)
	bed.fert = B.FERT_MAX
	check("bördig jord tar inga skott", s.mulch_bed(bed.x, bed.y) != null and s.store.savskott == 12)
	bed.fert = 100
	bed.plots = [0, 0, -1, -1]
	ticks(s, 200)
	check("i utarmad jord växer träden hälften så fort", int(bed.plots[0]) == 100 and bed.fert == 100 + 10 * B.FERT_REGEN, bed)
	s.store["savbark"] = B.BAG_CAP
	bed.plots = [B.GROW_TICKS, -1, -1, -1]
	s.store.erase("savskott")
	check("full ryggsäck stoppar skörden", s.tend(bed.x, bed.y) == "Ryggsäcken är full av savbark (%d). Lägg i ett lager eller använd det." % B.BAG_CAP and Game.bed_ripe(bed) == 1)
	s.store["savbark"] = 0
	check("kretsloppet går ihop: ett träd ger mer bark än skottet kostar", B.BARK_YIELD * int(B.RECIPES.savskott.count) > 1 and B.RECIPES.savskott.inputs == {"savbark": 1} and B.RECIPES.harts.inputs == {"savbark": 2}
		and B.MACHINES.press.by_input.savbark == "harts" and B.MACHINES.plantskola.fixed == "savskott" and "kretskort_harts" in B.MACHINES.montering.recipes)
	var nursery: Dictionary = Grid.make_machine("plantskola", 0, 0, 0)
	var press: Dictionary = Grid.make_machine("press", 0, 0, 0)
	Grid._switch_verb(press, "savbark")
	check("plantskolan och pressen tar emot bark", press.recipe == "harts" and nursery.recipe == "savskott" and Grid.machine_accepts(nursery, "savbark") and Grid.machine_accepts(press, "savbark") and not Grid.machine_accepts(nursery, "metall"))
	var shapes = load("res://scripts/shapes.gd")
	var built := 0
	for nm in ["item_savskott", "item_savbark", "item_harts", "plantskola", "odling", "savtrad"]:
		var node: Node3D = shapes.build(nm)
		built += 1 if shapes.has(nm) and node.get_child_count() >= 2 else 0
		node.free()
	check("varorna, bädden, savträdet och plantskolan har egna former", built == 6, built)
	check("plantskolan är låst tills odlingen är forskad", s.tool_unlocked({"kind": "machine", "mtype": "plantskola"}) and not Demo.floor_phase().tool_unlocked({"kind": "machine", "mtype": "plantskola"}))
	check("kommandot för att sköta bädden kontrolleras", Game.valid_cmd({"op": "tend", "a": [1, 2], "pos": Vector2.ZERO, "car": false}) and not Game.valid_cmd({"op": "tend", "a": [1, "x"], "pos": Vector2.ZERO, "car": false})
		and Game.valid_cmd({"op": "teach_robot", "a": [1, [{"k": "tend", "c": Vector2i(1, 2), "p": Vector2(1, 2)}]], "pos": Vector2.ZERO, "car": false}))
	# lärlingen sköter bädden: hämtar skott i lagret, planterar, väntar, skördar och lastar av
	bed.plots = [-1, -1, -1, -1]
	bed.fert = B.FERT_MAX
	s.player = Vector2(c.x + 6.5, c.y + 5.5)
	check("lagret och lärlingen ställs ut", s.build("floor", {"kind": "lager"}, c.x + 7, c.y + 2, 0) == null and s.buy_robot(c.x + 6, c.y + 5) == null)
	var lg = s.world.at(c.x + 7, c.y + 2)
	Grid.inv_add(lg, "savskott", 12)
	check("ett steg vid något som inte är en bädd räknas inte", s.teach_robot(1, [{"k": "tend", "c": Vector2i(lg.x, lg.y), "p": Vector2(lg.x, lg.y + 1.5)}]) != null)
	check("lärlingen får sysslan att sköta bädden och lasta av", s.teach_robot(1, [{"k": "tend", "c": Vector2i(bed.x + 1, bed.y + 1), "p": Vector2(bed.x + 1.5, bed.y + 3.6)}, {"k": "feed", "c": Vector2i(lg.x, lg.y), "p": Vector2(lg.x + 0.5, lg.y + 1.6)}]) == null
		and s.chores[0].steps[0].c == Vector2i(bed.x, bed.y) and s.steps_text(s.chores[0].steps) == "1 sköter odlingsbädden → 2 lastar av i lagret", s.chores)
	var r: Dictionary = s.robots[0]
	ticks(s, 300)
	check("lärlingen hämtar skott i lagret och planterar", bed.plots.min() >= 0 and int(lg.inv.get("savskott", 0)) == 8 and r.state == "grow", [bed, lg.inv, r])
	var back = Game.from_bytes(s.to_bytes())
	check("bädden följer med i sparningen", back != null and back.checksum() == s.checksum() and back.world.at(bed.x, bed.y).plots == bed.plots and back.odlingar().size() == 1)
	ticks(s, B.GROW_TICKS + 400)
	check("lärlingen skördar och bär barken till lagret", int(lg.inv.get("savbark", 0)) == 4 * B.BARK_YIELD and int(lg.inv.get("savskott", 0)) < 8, [lg.inv, bed, r])
	Grid.inv_add(lg, "savskott", 60)
	ticks(s, 4 * B.GROW_TICKS)
	check("den håller bädden igång varv efter varv och myllar ner skott", int(lg.inv.get("savbark", 0)) >= 12 * B.BARK_YIELD and bed.fert >= B.FERT_MAX - 4 * B.FERT_HARVEST and int(lg.inv.get("savskott", 0)) < 50, [lg.inv, bed])
	s.player = Vector2(bed.x + 1.5, bed.y + 4.5)
	var n0: int = s.world.entities.size()
	s.remove_at("floor", bed.x, bed.y)
	ticks(s, 100)
	check("river man bädden går lärlingen vidare utan fel", s.world.entities.size() == n0 - 1 and s.odlingar().is_empty() and r.state != "tend")

## Lärlingen hugger träd: fäller det visade trädet och sedan närmaste, och bär ved och skott till lagret.
func _robot_chop_tests() -> void:
	print("lärlingen hugger träd")
	var s = Demo.floor_phase()
	s.unlocks.append_array(["robot", "lager"])
	s.store = {"plat": 400, "trad": 300, "motor": 40}
	# ett träd med minst ett till inom räckvidd, och fri mark intill för lager och lärling
	var a = null
	for y in range(-40, 80):
		for x in range(-90, 50):
			if a == null and s.tree_at(x, y) == "small" and s.world.at(x, y) == null and s.ore_at(x, y) == null and s._robot_find_tree(Vector2i(x, y) + Vector2i(1, 0)) != Vector2i(x, y) 					and s.world.is_free(x - 1, y + 1, 3, 3) and Game.ground_error(x - 1, y + 1, 3, 3) == "" and s.tree_at(x, y + 2) == "" and s.tree_at(x + 1, y + 2) == "":
				var near := 0
				for dy in range(-6, 7):
					for dx in range(-6, 7):
						near += 1 if s._robot_tree_ok(Vector2i(x + dx, y + dy)) else 0
				if near >= 3:
					a = Vector2i(x, y)
	check("det finns en dunge att hugga i", a != null)
	if a == null:
		return
	s.player = Vector2(a.x + 0.5, a.y + 3.5)
	check("lagret och lärlingen ställs ut", s.build("floor", {"kind": "lager"}, a.x, a.y + 2, 0) == null and s.buy_robot(a.x + 1, a.y + 2) == null, [a, s.world.at(a.x, a.y + 2)])
	var lg = s.world.at(a.x, a.y + 2)
	check("ett hugg i något som inte är ett träd räknas inte som steg", s.teach_robot(1, [{"k": "chop", "c": Vector2i(lg.x, lg.y), "p": Vector2(lg.x, lg.y + 1.5), "n": 1}]) != null)
	check("kommandot för att visa hugget kontrolleras", Game.valid_cmd({"op": "teach_robot", "a": [1, [{"k": "chop", "c": a, "p": Vector2(a.x + 0.5, a.y + 1.4), "n": 2}]], "pos": Vector2.ZERO, "car": false})
		and not Game.valid_cmd({"op": "teach_robot", "a": [1, [{"k": "chop", "c": a, "p": Vector2(a.x + 0.5, a.y + 1.4)}]], "pos": Vector2.ZERO, "car": false}))
	check("lärlingen får sysslan att fälla träd", s.teach_robot(1, [{"k": "chop", "c": a, "p": Vector2(a.x + 0.5, a.y + 1.4), "n": 2}, {"k": "feed", "c": Vector2i(lg.x, lg.y), "p": Vector2(lg.x + 1.5, lg.y + 0.5)}]) == null
		and s.steps_text(s.chores[0].steps) == "1 fäller 2 träd → 2 lastar av i lagret", s.chores)
	var r: Dictionary = s.robots[0]
	var bag: Dictionary = s.store.duplicate()
	ticks(s, B.ROBOT_MINE_TICKS * 2 + 40)
	var pair = Game.from_bytes(s.to_bytes())
	pair.buy_robot(a.x - 1, a.y + 2)
	pair.assign_chore(2, "s1")
	ticks(pair, 1)
	check("två skogslärlingar delar dungen och väljer var sitt träd", pair.robots[0].tc == a and pair.robots[1].tc != null and pair.robots[1].tc != a)
	check("den går fram och hugger, och trädet står kvar efter två hugg", r.state == "chop" and s.tree_at(a.x, a.y) == "small" and s.events.any(func(e): return e.kind == "chopped" and e.cell == a), r)
	s.events.clear()
	ticks(s, B.ROBOT_MINE_TICKS * 3)
	check("efter fyra hugg faller trädet, och veden och skottet hamnar i famnen", s.tree_at(a.x, a.y) == "" and s.felled.has(a) and int(r.carry.get("ved", 0)) == B.WOOD_YIELD.small and int(r.carry.get("savskott", 0)) == 1 and s.store == bag, [r, s.felled])
	check("fallet syns och hörs som när du hugger själv", s.events.any(func(e): return e.kind == "tree_fell" and e.cell == a and e.get("robot", false)))
	var back = Game.from_bytes(s.to_bytes())
	check("huggandet följer med i sparningen", back != null and back.checksum() == s.checksum())
	ticks(s, 1500)
	check("den letar själv upp nästa träd och bär sedan allt till lagret", s.felled.size() >= 2 and int(lg.inv.get("ved", 0)) >= 2 * B.WOOD_YIELD.small and int(lg.inv.get("savskott", 0)) >= 2, [lg.inv, s.felled, r])
	# när inga träd finns kvar går den vidare i sysslan i stället för att stå still
	for dy in range(-B.ROBOT_TREE_SEEK, B.ROBOT_TREE_SEEK + 1):
		for dx in range(-B.ROBOT_TREE_SEEK, B.ROBOT_TREE_SEEK + 1):
			if s.tree_at(a.x + dx, a.y + dy) != "":
				s.felled[Vector2i(a.x + dx, a.y + dy)] = s.tick_n
	check("utan träd i närheten hittar den inget", s._robot_find_tree(a) == null)
	ticks(s, 400)
	check("då väntar den utan att krascha, och säger att träden är slut", r.state in ["notree", "feed", "walk", "dump"] and r.carry.get("ved", 0) == 0, r)

## Vätskor: rör som delar på en vätska, pump vid sjö, extraktor, destillator, bevattnare och biokraftverk.
func _fluid_connection_tests() -> void:
	var s = Game.new_game()
	var g := Grid.new()
	s.world = g
	var machine := g.add(Grid.make_fluid("extraktor", 0, 0, 0))
	check("maskinen börjar utan rör", s.nets_at(machine).is_empty())
	var pipe := g.add(Grid.make_fluid("ror", -1, 0, 0))
	var connections: Array = s.nets_at(machine)
	var net: Dictionary = connections[0]
	connections.clear()
	net.amount = 6
	net.kind = "naring"
	s._fluid_store()
	s._fluid_store()
	check("maskinen ser det nya röret och aktuell mängd", is_same(s.nets_at(machine)[0], net) and pipe.fl == 6 and pipe.fk == "naring")
	var extension := g.add(Grid.make_fluid("ror", -2, 0, 0))
	net = s.nets_at(machine)[0]
	s._fluid_store()
	check("oförändrad mängd fördelas om efter utbyggnad", pipe.fl == 3 and extension.fl == 3)
	net.amount = 0
	s._fluid_store()
	net.kind = "vatten"
	s._fluid_store()
	check("tomma rör byter märkning utan att mängden ändras", pipe.fk == "vatten" and extension.fk == "vatten")
	g.remove(pipe.id)
	check("rivet rör kopplar bort nätet även under paus", s.nets_at(machine).is_empty())

func _vatska_tests() -> void:
	print("vätskor")
	_fluid_connection_tests()
	var s0 = Demo.floor_phase()
	check("vätskedelarna är låsta tills de forskats fram", not s0.tool_unlocked({"kind": "vatska", "vt": "ror"}) and not s0.tool_unlocked({"kind": "power", "ptype": "biokraft"}))
	check("vätskorna forskas fram efter odlingen, och biokraftverket efter vätskorna", B.RESEARCH.any(func(r): return r.id == "vatskor" and r.needs == "odling" and "vatska" in r.unlocks)
		and B.RESEARCH.any(func(r): return r.id == "biokraft" and r.needs == "vatskor"))
	var fs: Array = Demo.fluid_setup()
	var s = fs[0]
	check("det finns en plats vid en sjö", fs[1] != null)
	if fs[1] == null:
		return
	var o: Vector2i = fs[1]
	var pump = s.world.at(o.x, o.y)
	var tank = s.world.at(o.x + 5, o.y)
	var post = s.world.at(o.x + 9, o.y)
	var ext = s.world.at(o.x, o.y + 5)
	var dist = s.world.at(o.x + 4, o.y + 5)
	var tank2 = s.world.at(o.x + 8, o.y + 5)
	var bio = s.world.at(o.x + 10, o.y + 5)
	var bed = s.world.at(o.x + 9, o.y + 2)
	check("allt i anläggningen blev byggt", pump != null and pump.get("vt") == "pump" and tank != null and post != null and ext != null and dist != null and tank2 != null and bio != null and bio.get("ptype") == "biokraft" and bed != null)
	check("pumpen går bara att ställa vid en sjö", s.build("floor", {"kind": "vatska", "vt": "pump"}, o.x + 6, o.y + 3, 0, false) == "Vattenpumpen måste stå vid kanten av en sjö.")
	s.new_design()
	var before_pipe: Dictionary = s.store.duplicate()
	var drawn: bool = s.build("bench", {"kind":"vatska", "vt":"ror"}, 1, 1, 0) == null
	check("provritningens rör tar ingen plåt och kopplas bara till ritbordet", drawn and s.store == before_pipe
		and s.draft_setting(s.bench.grid.at(1, 1).id, "mark", "naring") == null and s.draft_lab().fluid_nets.size() == 1
		and s.draft_lab().fluid_nets[0].kind == "naring" and not s.world.entities.has(s.bench.grid.at(1, 1)))
	bed.fert = 100
	ticks(s, 20)
	check("rören, tanken och posten blir ett nät, och den nedre raden två egna", s.fluid_nets.size() == 3 and s.nets_at(tank).size() == 1 and s.nets_at(tank)[0].members.size() == 8 and s.nets_at(tank)[0].cap == 20 + 5 * 10 + 400 + 10, s.fluid_nets.map(func(n): return [n.kind, n.cap, n.members.size()]))
	check("pumpen och maskinerna drar el", s.power_demand_of(pump) == 20.0 and s.power_demand_of(ext) == 10.0 and pump.net >= 0 and ext.net >= 0 and dist.net >= 0, [pump, ext])
	ticks(s, 200)
	var wnet: Dictionary = s.nets_at(tank)[0]
	check("pumpen fyller nätet med vatten, en liter i sekunden, och posten tar en liter var tredje", wnet.kind == "vatten" and tank.fk == "vatten" and pump.st == "work" and wnet.amount >= 5 and wnet.amount <= 9, [wnet.kind, wnet.amount, pump.st])
	check("bevattnaren vattnar bädden, så att jorden återhämtar sig fortare än av sig själv", int(bed.fert) > 100 + 11 * B.FERT_REGEN and post.st == "work", [bed.fert, post.st])
	check("mängden står på delarna och stämmer med nätet", s.nets_at(tank)[0].members.reduce(func(a, m): return a + int(m.fl), 0) == int(wnet.amount))
	# utan el står pumpen
	var wind = s.world.at(o.x + 3, o.y + 2)
	s.remove_at("floor", wind.x, wind.y, false)
	bed.fert = B.FERT_MAX
	ticks(s, 40)
	var before: int = s.nets_at(tank)[0].amount
	ticks(s, 100)
	check("utan el pumpar den inte", s.nets_at(tank)[0].amount == before and pump.st == "nopower", [before, s.nets_at(tank)[0].amount, pump.st])
	s.build("floor", {"kind": "power", "ptype": "vind"}, o.x + 3, o.y + 2, 0, false)
	# bark in: på band, för hand och med felmeddelanden
	check("extraktorn tar bark från band men inget annat, och bara tills den är full", s.world.offer(s, ext.x, ext.y, "savbark", 1) and not s.world.offer(s, ext.x, ext.y, "ved", 1))
	s.store["savbark"] = 20
	s.player = Vector2(ext.x + 1.0, ext.y + 2.6)
	check("bark läggs i för hand tills det är fullt", s.fluid_load(ext.x, ext.y) == null and int(ext.buf.savbark) == 8 and int(s.store.savbark) == 13 and s.fluid_load(ext.x, ext.y) == "Det är fullt.", [ext.buf, s.store])
	check("i en tank går det inte att lägga något för hand", s.fluid_load(tank2.x, tank2.y) == "Där går det inte att lägga i något för hand.")
	check("kommandona kontrolleras", Game.valid_cmd({"op": "fluid_load", "a": [1, 2], "pos": Vector2.ZERO, "car": false}) and Game.valid_cmd({"op": "fluid_flush", "a": [1, 2], "pos": Vector2.ZERO, "car": false})
		and not Game.valid_cmd({"op": "fluid_load", "a": ["x", 2], "pos": Vector2.ZERO, "car": false}) and Game.valid_cmd({"op": "build", "a": ["floor", {"kind": "vatska", "vt": "ror"}, 1, 1, 0], "pos": Vector2.ZERO, "car": false})
		and not Game.valid_cmd({"op": "build", "a": ["floor", {"kind": "vatska", "vt": "raket"}, 1, 1, 0], "pos": Vector2.ZERO, "car": false}))
	ticks(s, 130)
	var snet: Dictionary = s.nets_at(s.world.at(o.x + 2, o.y + 5))[0]
	check("extraktorn pressar fyra liter råsav ur fyra bark", snet.kind == "rasav" and int(ext.made) >= 1 and int(ext.buf.get("savbark", 0)) <= 4, [snet, ext])
	ext.buf = {"savbark": 400}
	ticks(s, 600)
	var fnet: Dictionary = s.nets_at(tank2)[0]
	check("destillatorn gör biodrivmedel av saven och lämnar det i det andra röret", int(dist.made) >= 2 and fnet.kind == "biodrivmedel" and tank2.fk == "biodrivmedel", [dist, fnet.kind, fnet.amount])
	check("biokraftverket fyller sin tank ur röret intill", int(bio.fuel) > 0 and int(bio.fuel) <= B.BIO_CAP, bio)
	check("vätskorna blandas inte: tre nät med var sin vätska", s.fluid_nets.map(func(n): return n.kind) == ["vatten", "rasav", "biodrivmedel"], s.fluid_nets.map(func(n): return n.kind))
	check("ett rör som skulle koppla ihop två vätskor går inte att bygga", s.build("floor", {"kind": "vatska", "vt": "ror"}, o.x + 2, o.y + 1, 0, false) == null and s.build("floor", {"kind": "vatska", "vt": "ror"}, o.x + 2, o.y + 2, 0, false) == null
		and s.build("floor", {"kind": "vatska", "vt": "ror"}, o.x + 2, o.y + 3, 0, false) == null and s.build("floor", {"kind": "vatska", "vt": "ror"}, o.x + 2, o.y + 4, 0, false) == "Då kopplas rör med olika vätskor ihop. Töm ett av dem först.")
	check("ett nytt rör intill ett märkt nät får samma vätska", s.world.at(o.x + 2, o.y + 3).fk == "vatten")
	# biokraftverket driver nätet när det behövs
	var load0: int = int(bio.fuel)
	s.remove_at("floor", o.x + 3, o.y + 2, false)
	check("en stolpe kopplar biokraftverket till maskinerna", s.build("floor", {"kind": "power", "ptype": "pole"}, o.x + 4, o.y + 3, 0, false) == null)
	ticks(s, 20)
	ticks(s, 200)
	check("utan vind tänds biokraftverket och håller maskinerna igång", bio.lit and pump.pw >= 1.0 and bio.net == pump.net, [bio, pump.pw])
	var back = Game.from_bytes(s.to_bytes())
	check("vätskorna följer med i sparningen", back != null and back.checksum() == s.checksum())
	ticks(back, 40)
	ticks(s, 40)
	check("och spelet går likadant vidare efter laddningen", back.checksum() == s.checksum() and back.fluid_nets.size() == s.fluid_nets.size())
	# full tank stoppar maskinen
	for m in s.nets_at(tank2)[0].members:
		m.fl = B.FLUID_PARTS[m.vt].cap
	s._fluid_key = ""
	bio.fuel = B.BIO_CAP
	bio.burn = 99999.0
	dist.prog = 5
	ticks(s, 60)
	check("när drivmedlet inte får plats står destillatorn och säger varför", dist.st == "full" and load("res://scripts/hud.gd").fluid_about("tank") == "Rymmer 400 liter av en vätska.", dist)
	# tömning
	s.player = Vector2(tank2.x + 1.0, tank2.y + 2.6)
	check("tömningen häller ut allt och tar bort märkningen", s.fluid_flush(tank2.x, tank2.y) == null and s.nets_at(tank2)[0].amount == 0 and s.nets_at(tank2)[0].kind == "" and tank2.fk == "" and int(tank2.fl) == 0, s.nets_at(tank2))
	check("en maskin går inte att tömma", s.fluid_flush(ext.x, ext.y) == "Det där är inget rör och ingen tank.")
	# rörbro: når en annan rörbro två rutor bort
	var bx: int = o.x + 5
	var by: int = o.y + 3
	check("två rörbroar med en ruta emellan blir ett nät", s.build("floor", {"kind": "vatska", "vt": "rorbro"}, bx, by, 0, false) == null and s.build("floor", {"kind": "vatska", "vt": "rorbro"}, bx + 2, by, 0, false) == null
		and s.build("floor", {"kind": "belt"}, bx + 1, by, 2, false) == null, s.world.at(bx, by))
	ticks(s, 20)
	check("bron bär vätskan över bandet", s.world.at(bx, by).fnet == s.world.at(bx + 2, by).fnet and s.nets_at(s.world.at(bx, by))[0].members.size() == 2)
	# rivning ger tillbaka byggkostnaden och delar nätet
	var plat0: int = int(s.store.get("plat", 0))
	s.remove_at("floor", o.x + 3, o.y, false)
	ticks(s, 20)
	check("ett rivet rör delar nätet i två och ger plåten tillbaka", int(s.store.get("plat", 0)) == plat0 + 1 and s.world.at(o.x + 2, o.y).fnet != tank.fnet and s.nets_at(tank)[0].kind == "vatten", s.fluid_nets.map(func(n): return [n.kind, n.amount, n.members.size()]))
	check("svenskan har namnen", B.fluid_name("rasav") == "Råsav" and B.t(B.FLUID_PARTS.destillator.name) == "Destillator" and B.t(B.POWER.biokraft.name) == "Biokraftverk")

## Vätskor, pass två: fraktionator med tre utflöden, spjälkare, överflödesventil, issmältare och näring.
func _fraktion_tests() -> void:
	print("fraktionering")
	var s1 = Demo.fluid_setup()[0]
	check("fraktionator, spjälkare och ventil är låsta tills fraktioneringen forskats fram, men issmältaren följer med vätskorna",
		not s1.tool_unlocked({"kind": "vatska", "vt": "fraktionator"}) and not s1.tool_unlocked({"kind": "vatska", "vt": "ventil"}) and s1.tool_unlocked({"kind": "vatska", "vt": "smaltare"})
		and B.RESEARCH.any(func(r): return r.id == "fraktion" and r.needs == "vatskor" and "fraktion" in r.unlocks))
	var fr: Array = Demo.fraction_setup()
	var s = fr[0]
	check("det finns en plats vid en sjö", fr[1] != null)
	if fr[1] == null:
		return
	var o: Vector2i = fr[1]
	var ext = s.world.at(o.x, o.y + 3)
	var frak = s.world.at(o.x + 4, o.y + 2)
	var t_tar = s.world.at(o.x + 3, o.y + 5)
	var t_bio = s.world.at(o.x + 9, o.y)
	var post = s.world.at(o.x + 9, o.y + 3)
	var valve = s.world.at(o.x + 5, o.y + 5)
	var crack = s.world.at(o.x + 7, o.y + 5)
	var lager = s.world.at(o.x + 7, o.y + 7)
	var bed = s.world.at(o.x + 10, o.y + 3)
	var after = s.world.at(o.x + 6, o.y + 5)
	check("anläggningen blev byggd", frak != null and frak.get("vt") == "fraktionator" and frak.w == 3 and valve != null and valve.get("vt") == "ventil" and valve.rot == 1 and crack != null and crack.get("vt") == "spjalkare"
		and t_tar != null and t_bio != null and post != null and lager != null and bed != null and after != null and ext != null, [frak, valve, crack])
	ext.buf = {"savbark": 600}
	bed.plots = [0, -1, -1, -1]
	ticks(s, 20)
	check("ventilen hör inte till något nät, utan står mellan två", not Game.fluid_member(valve) and s.nets_at(t_tar)[0].members.size() == 2 and s.nets_at(after)[0].members.size() == 1 and s.fluid_nets.size() == 6, s.fluid_nets.map(func(n): return [n.kind, n.members.size()]))
	check("fraktionatorn drar 20 kW och har ström", s.power_demand_of(frak) == 20.0 and frak.net >= 0 and crack.net >= 0 and s.world.at(o.x, o.y).net >= 0)
	ticks(s, 500)
	check("fraktionatorn får ut tre vätskor på en gång, var och en i sitt märkta rör", int(frak.made) >= 2 and s.nets_at(t_tar)[0].kind == "tjarharts" and s.nets_at(t_tar)[0].amount == 2 * int(frak.made)
		and s.nets_at(t_bio)[0].kind == "biodrivmedel" and s.nets_at(t_bio)[0].amount + int(s.world.at(o.x + 11, o.y).fuel) == 3 * int(frak.made) and s.nets_at(post)[0].kind == "naring", [frak, s.fluid_nets.map(func(n): return [n.kind, n.amount])])
	check("näringen når bädden, som växer dubbelt så fort", int(bed.get("nar", 0)) > s.tick_n - 80 and int(bed.plots[0]) > 26 * 20 + 100, [bed, s.tick_n])
	check("under gränsen släpper ventilen ingenting", valve.st == "idle" and s.nets_at(after)[0].amount == 0 and int(crack.made) == 0)
	# när en av de tre inte får plats står allt
	bed.plots = [-1, -1, -1, -1]
	bed.fert = B.FERT_MAX
	for m in s.nets_at(post)[0].members:
		m.fl = B.FLUID_PARTS[m.vt].cap
	s._fluid_key = ""
	ticks(s, 200)
	var bio0: int = s.nets_at(t_bio)[0].amount + int(s.world.at(o.x + 11, o.y).fuel)
	var made0: int = int(frak.made)
	ticks(s, 300)
	check("när näringen inte får plats står fraktionatorn, och då kommer inget drivmedel heller", frak.st == "full" and int(frak.made) == made0 and s.nets_at(t_bio)[0].amount + int(s.world.at(o.x + 11, o.y).fuel) <= bio0, [frak, bio0])
	# ventilen: bara det som ligger över gränsen går vidare
	s.player = Vector2(valve.x + 0.5, valve.y + 1.6)
	t_tar.fl = 230
	s._fluid_key = ""
	ticks(s, 100)
	check("vid 80 % släpper den inte 230 av 410 liter", s.nets_at(t_tar)[0].amount >= 230 and int(crack.made) == 0, s.nets_at(t_tar)[0])
	check("ventilen ställs om i rutan", s.fluid_mode(valve.x, valve.y, 1) == null and valve.mode == 1 and s.fluid_mode(valve.x, valve.y, 7) == "Okänd inställning." and s.fluid_mode(t_tar.x, t_tar.y, 1) == "Det där är ingen ventil.")
	ticks(s, 1100)
	check("vid 50 % går överskottet till spjälkaren, och tanken stannar vid gränsen", s.nets_at(t_tar)[0].amount == 205 and int(crack.made) >= 12, [s.nets_at(t_tar)[0].amount, crack])
	check("spjälkaren gör harts av tjärhartsen och lämnar den i lagret intill", int(lager.inv.get("harts", 0)) >= 12 and crack.out.is_empty(), [lager.inv, crack])
	s.fluid_mode(valve.x, valve.y, 2)
	t_tar.fl = 20
	s._fluid_key = ""
	ticks(s, 900)
	check("som backventil släpper den fram allt", s.nets_at(t_tar)[0].amount == 0, s.nets_at(t_tar)[0])
	# utan lager stannar harten i maskinen tills den är full, och tas för hand
	s.remove_at("floor", lager.x, lager.y, false)
	t_tar.fl = 100
	s._fluid_key = ""
	s.store.erase("harts")
	ticks(s, 900)
	check("utan band eller lager intill fylls maskinen och står", int(crack.out.get("harts", 0)) == B.FLUID_OUT_CAP and crack.st == "full", crack)
	s.player = Vector2(crack.x + 1.0, crack.y + 2.6)
	check("varorna tas för hand", s.fluid_take(crack.x, crack.y) == null and int(s.store.get("harts", 0)) == B.FLUID_OUT_CAP and crack.out.is_empty() and s.fluid_take(crack.x, crack.y) == "Där finns inget att ta.")
	# recept
	var Hud = load("res://scripts/hud.gd")
	check("spjälkarens recept går att byta, och står i klartext", s.fluid_recipe(crack.x, crack.y, 0) == null and crack.rc == 0 and Hud.fluid_recipe_text(Grid.fluid_recipe(crack)) == "2 L tjärharts + 1 L vatten → 2 L biodrivmedel (4 s)"
		and Hud.fluid_recipe_text(B.FLUID_PARTS.spjalkare.recipes[2]) == "2 L tjärharts → 1 harts (3 s)" and s.fluid_recipe(crack.x, crack.y, 9) == "Okänt recept.", Hud.fluid_recipe_text(Grid.fluid_recipe(crack)))
	s.player = Vector2(ext.x + 1.0, ext.y + 2.6)
	check("en maskin med ett recept har inget att välja på", s.fluid_recipe(ext.x, ext.y, 0) == "Den maskinen har bara ett recept.")
	check("fraktionatorns recept", Hud.fluid_recipe_text(Grid.fluid_recipe(frak)) == "6 L råsav + 4 L vatten → 2 L tjärharts + 3 L biodrivmedel + 3 L näring (6 s)", Hud.fluid_recipe_text(Grid.fluid_recipe(frak)))
	# märkning
	s.player = Vector2(after.x + 0.5, after.y + 1.6)
	after.fl = 5
	after.fk = "tjarharts"
	s._fluid_key = ""
	check("rör med vätska i går inte att märka om förrän de är tömda", s.fluid_mark(after.x, after.y, "vatten") == "Det finns vätska i rören. Töm dem först." and s.fluid_flush(after.x, after.y) == null
		and s.fluid_mark(after.x, after.y, "vatten") == null and after.fk == "vatten" and s.fluid_mark(after.x, after.y, "olja") == "Okänd vätska." and s.fluid_mark(after.x, after.y, "") == null and after.fk == "", after)
	check("kommandona kontrolleras", Game.valid_cmd({"op": "fluid_mark", "a": [1, 2, "vatten"], "pos": Vector2.ZERO, "car": false}) and not Game.valid_cmd({"op": "fluid_mark", "a": [1, 2, 3], "pos": Vector2.ZERO, "car": false})
		and Game.valid_cmd({"op": "fluid_mode", "a": [1, 2, 99], "pos": Vector2.ZERO, "car": false}) and Game.valid_cmd({"op": "fluid_recipe", "a": [1, 2, -4], "pos": Vector2.ZERO, "car": false})
		and Game.valid_cmd({"op": "fluid_take", "a": [1, 2], "pos": Vector2.ZERO, "car": false}))
	# issmältaren
	s.remove_at("floor", o.x + 11, o.y + 6, false)
	check("issmältaren byggs med ett rör och en stolpe", s.build("floor", {"kind": "vatska", "vt": "smaltare"}, o.x + 11, o.y + 6, 0, false) == null and s.build("floor", {"kind": "vatska", "vt": "ror"}, o.x + 10, o.y + 6, 0, false) == null
		and s.build("floor", {"kind": "power", "ptype": "pole"}, o.x + 10, o.y + 7, 0, false) == null)
	var melt = s.world.at(o.x + 11, o.y + 6)
	check("den tar is från band, två åt gången", s.world.offer(s, melt.x, melt.y, "is", 1) and s.world.offer(s, melt.x, melt.y, "is", 1) and not s.world.offer(s, melt.x, melt.y, "is", 1) and not s.world.offer(s, melt.x, melt.y, "savbark", 1))
	ticks(s, 140)
	check("en is blir fyra liter vatten", int(melt.made) == 2 and s.nets_at(s.world.at(o.x + 10, o.y + 6))[0].kind == "vatten" and s.nets_at(s.world.at(o.x + 10, o.y + 6))[0].amount == 8, [melt, s.nets_at(melt)])
	var back = Game.from_bytes(s.to_bytes())
	check("allt följer med i sparningen", back != null and back.checksum() == s.checksum())
	ticks(back, 60)
	ticks(s, 60)
	check("och spelet går likadant vidare efter laddningen", back.checksum() == s.checksum())
	# en maskin sparad före pass två saknar fälten för färdiga varor och recept
	ext.erase("out")
	ext.erase("rc")
	ticks(s, 40)
	check("en maskin från en äldre sparning går vidare", ext.has("out") and Grid.fluid_recipe(ext).outs.has("rasav"))
	check("svenskan har namnen", B.fluid_name("tjarharts") == "Tjärharts" and B.fluid_name("naring") == "Näring" and B.t(B.FLUID_PARTS.ventil.name) == "Överflödesventil" and Hud.valve_mode_text(0) == "Överflöde: släpper fram det som ligger över 80 %" and Hud.valve_mode_text(2) == "Backventil: släpper fram allt")

## Kund för vätskorna: tappverket gör drivceller, och Frostviken beställer dem efter isen.
func _order_pace_tests() -> void:
	var s = Game.new_game()
	s.phase = "floor"
	s.order_idx = 5
	s.side_idx = 3
	s.ice_idx = 1
	s.unlocks.append_array(["kol", "frostviken"])
	var order: Dictionary = s.current_order()
	var values := []
	values.resize(60)
	values.fill(0)
	for i in 6:
		values[i * 10] = 1
	s.flow_buckets = {"sondmodul":values, "navigator":[4], "is":[30]}
	s.flow_hold = 179 * B.TPS
	check("sista sekunden kan kräva en sondmodul", s.flow_forecast(order, s.flow_hold) == {"rate":6, "units":1, "seconds":1})
	check("ingen varning om ordern hinner bli klar", s.flow_forecast(order, s.flow_hold + 1).units == 0)
	check("kort historik fylls till 60 hela sekunder", s.flow_forecast(s.current_side_order(), 0).seconds == 60)
	s.flow_cur.sondmodul = 1
	check("pågående sekund räddar senaste leveransen utan att räknas dubbelt", s.flow_forecast(order, 0).seconds == 11 and s.flow_rate("sondmodul") == 6)
	var saved = Game.from_text(s.to_text())
	check("samma prognos efter omladdning", saved.flow_forecast(order, 0) == s.flow_forecast(order, 0))
	s.flow_cur.clear()
	s.flow_hold = 3 * B.TICKS_PER_MIN - 1
	s._roll_buckets()
	s._tick_orders()
	check("glapp vid 2:59 startar om endast den berörda kundens klocka", s.order_idx == 5 and s.flow_hold == 0 and s.side_hold == 1 and s.ice_hold == 1 and s.last_flow_break.sondmodul.rate == 5 and s.last_flow_break.sondmodul.held == 3599)
	s._tick_orders()
	check("orsaken ligger kvar under stoppet", s.last_flow_break.size() == 1 and s.last_flow_break.sondmodul.held == 3599)
	s.flow_buckets.navigator.resize(60)
	s.flow_buckets.navigator.fill(0)
	s.flow_buckets.navigator[0] = 3
	s.flow_buckets.navigator[8] = 2
	check("visa två när en samlad leverans på tre förfaller med en i marginal", s.flow_forecast(s.current_side_order(), 1).units == 2)
	s.flow_cur.navigator = 2
	check("ny last flyttar fram tidigaste möjliga tapp", s.flow_forecast(s.current_side_order(), 1).seconds == 9)
	s._roll_buckets()
	s._tick_orders()
	check("två i tid håller Bergslagets klocka igång", s.side_hold == 3)
	s.order_idx = 7
	s.flow_hold = 510
	s._tick_orders()
	check("Jordens sista order väntar utan omstart", s.flow_hold == 510 and not s.last_flow_break.has("kraftmodul"))

	var Plan = preload("res://scripts/assembly_plan.gd")
	var plan = Plan.new()
	var demo = Demo.build("navigator")
	var issue: Dictionary = plan.diagnose(demo)
	check("navigatorn spårar saknad laser till linsen", issue.item == "laser" and issue.issue.item == "lins" and plan.sample(demo).navigator.target == 4)
	var gap: Dictionary = demo.world.input_gap(demo.world.find_id(issue.issue.id), "lins", demo)
	check("Visa stopp hittar den tomma bandrutan", gap.get("cell") == Vector2i(32, 12))
	check("spelaren når felet i demot", demo.build("floor", {"kind":"belt"}, 32, 12, 1) == null)
	ticks(demo, 106 * B.TPS)
	check("fyra per minut går till kajen medan linjen gör sex", demo.flow_rate("navigator") == 4 and plan.sample(demo).navigator.made >= 5.9 and plan.diagnose(demo).is_empty())
	var buffer = Plan.dock_buffer(demo, "navigator")
	check("överskottet stannar i lagret framför kajen", buffer != null and buffer.x == 48 and buffer.per_min == 4 and buffer.inv.navigator > 0)
	var buffers := Plan.dock_buffers(demo, "navigator")
	check("bara ett entydigt utlager kan doseras från planen", Plan.dedicated_buffer(buffers, "navigator") == buffer)
	check("inget förval när två lager skickar samma vara", Plan.dedicated_buffer([buffer, {"inv":{"navigator":4}}], "navigator") == null)
	Grid.inv_add(buffer, "trad", 2)
	check("planen ändrar inte takten för ett blandlager", Plan.dedicated_buffer(buffers, "navigator") == null)
	buffer.inv.erase("trad")
	check("möter bara lager för den efterfrågade varan", Plan.dock_buffer(demo, "sondmodul") == null)
	demo.remove_at("floor", 50, 17, false)
	check("ett brutet utband leder inte till ett felaktigt lagerråd", Plan.dock_buffer(demo, "navigator") == null)
	demo.research_active = "slutmontering"
	demo.store.sondmodul = 25
	demo.workshop.sondmodul = 7
	demo.research_paid.sondmodul = 8
	check("slutmontering räknar både kvarvarande och redan bearbetade delar", plan._stock(demo).sondmodul == 40)
	demo.research_paid = {"sondmodul":35, "navigator":18}
	var old = Game.from_text(demo.to_text())
	check("äldre slutmontering lämnar överskjutande delar i verkstaden", old.workshop.sondmodul == 22 and old.workshop.navigator == 8 and old.research_progress() == 1.0)
	old._tick_research()
	check("betald forskning slutförs utan förlust", old.research_is_done("slutmontering") and old.workshop.sondmodul == 22 and old.workshop.navigator == 8)
	demo.unlocks.erase("recipe:navigator")
	check("okänt recept saknar räknare", not plan._stock(demo).has("navigator"))

## Från en flaskhals till en byggbar kopia, utan att förlora originalet.
func _engineering_tests() -> void:
	var start = Game.new_game()
	check("ingenjörsprovet väntar på första förseglingen", start.engineering_board(true, "") != "")
	var old = Demo.floor_phase().to_dict()
	old.erase("engineering")
	var s = Game.from_dict(old)
	s.open_module("m1")
	s.remove_at("bench", 2, 1)
	var before := Game.Engineering.wiring(s)
	var stock: Dictionary = s.store.duplicate()
	var request := cmd("engineering_board", [true, ""], s.player)
	check("äldre sparfil kan starta provet via spelkommandot", Game.valid_cmd(request) and s.exec_cmd(request) == "" and Game.Engineering.active(s))
	check("inga dubbla starter eller genvägar till färdiga motorer", s.exec_cmd(request) != "" and s.set_frame(10, 8) != null and s.place_port(-1, 1, "in", "motor") != null and s.bench.frame == Vector2i(10, 6))
	var machine = s.bench.grid.at(4, 1)
	s.set_recipe(machine.id, "motor")
	check("försöksreceptet finns bara i provet", machine.recipe == "motor_par" and not s.has_unlock("recipe:motor_par") and not s.recipe_known("motor_par"))
	var first = s.seal()
	check("ett dragverk ger 20 av 24 motorer och råd om tråd", first.has("report") and first.report.reason == "wire" and first.report.rate == 20.0, first)
	check("omprov rör varken resurser eller bibliotek", s.store == stock and s.library.size() == 1 and s.library[0].versions.size() == 1)
	s = Game.from_text(s.to_text())
	var peer = Game.from_bytes(s.to_bytes())
	ticks(s, 30)
	ticks(peer, 30)
	check("aktivt prov och resultat följer med i sparfil och nätspel", s.net_state() == peer.net_state() and s.engineering.report.wiring == Game.Engineering.wiring(s))
	var stamp := Game.SealPlan.signature(s)
	s.remove_at("bench", 7, 1)
	check("avbrott vid utporten räknas inte som trådbrist", s.seal().report.reason == "exit")
	check("en gammal bekräftelse får inte nollställa en nyare ritning", s.reset_engineering(stamp) != "")
	check("återställ bara provet", s.reset_engineering(Game.SealPlan.signature(s)) == "" and not s.engineering.has("report") and s.bench.grid.at(7, 1) != null)
	s.remove_at("bench", 1, 1)
	check("utan press får man råd om plåt", s.seal().report.reason == "plate")
	s.reset_engineering(Game.SealPlan.signature(s))
	s.build("bench", {"kind":"machine", "mtype":"dragverk"}, 1, 5, 1)
	check("det räcker inte att bara ställa dit dragverket", s.seal().report.reason == "feed")
	check("paus återställer den pågående ändringen av m1", s.engineering_board(false, "") == "" and s.bench.editing == "m1" and Game.Engineering.wiring(s) == before and not s.assembler_recipe("motor_par"))
	s = Game.from_text(s.to_text())
	check("återuppta efter omladdning med dragverket kvar", s.engineering_board(true, "") == "" and s.bench.grid.at(1, 5) != null and s.engineering.report.reason == "feed")
	for p in [[2,5,1], [3,5,1], [4,5,0], [4,4,0], [4,3,0]]:
		s.build("bench", {"kind":"belt"}, p[0], p[1], p[2])
	var job = s.begin_seal().job
	job.run()
	var result = s.seal("", job)
	check("uppmätt 24/min låser upp Motorpar och förseglar en ny kopia", result.get("engineering", false) and result.module_id == "m2" and s.engineering.rate == 24 and s.library.size() == 2, result)
	check("originalet är intakt och provet kan inte lösas in igen", Game.Engineering.wiring(s) == before and s.bench.editing == "m1" and s.seal("", job).has("error") and s.engineering_board(true, "") != "")
	s = Game.from_text(s.to_text())
	var v = s.get_version("m2", 1)
	check("recept och riktig kapacitet finns kvar efter omladdning", s.assembler_recipe("motor_par") and s.recipe_known("motor_par") and v != null and v.card.outputs[0].rate == 24 and v.card.inputs.size() == 3)
	check("ingen besparing av råvaror i motorprovet", v != null and v.card.inputs[0].rate == 24 and v.card.inputs[1].rate + v.card.inputs[2].rate == 36)
	s.remove_at("floor", 38, 12)
	check("nya containern kan byggas från biblioteket", s.place_copy("m2", 38, 12, 0, false) == null and s.world.at(38, 12).module_id == "m2")
	var floor_grid := Grid.new()
	var outputs := []
	for y in [0, 5]:
		floor_grid.add(Grid.make_instance("m2", 1, 0, y, 0, v.frame))
		for row in 3:
			floor_grid.add(Grid.make_source(-1, y + row, 1, "metall" if row == 0 else "koppar", "test", 0, 0, 0))
		outputs.append(floor_grid.add(Grid.make_sink(5, y, 1, "test")))
	for i in B.TICKS_PER_MIN * 2:
		floor_grid.tick(s)
	var n: int = outputs[0].counts.get("motor", 0) + outputs[1].counts.get("motor", 0)
	for i in B.TICKS_PER_MIN:
		floor_grid.tick(s)
	var delivered: int = outputs[0].counts.get("motor", 0) + outputs[1].counts.get("motor", 0) - n
	check("två matade containrar med full el lämnar 48 motorer på en minut", delivered == 48, delivered)

## Från betald station till ett färdigt raffinaderi.
func _field_tests() -> void:
	var start = Demo.floor_phase()
	start.player = B.PLAYER_START
	start.unlocks.append_array(["vatska", "lastbil"])
	start.store = {"stal":30, "motor":15, "kretskort":10}
	var kit := Game.Trial.tool("aluminium")
	check("verkstaden tar emot byggsatsen", start.start_research("aluminium") == "" and start.deliver_research("aluminium") == "")
	ticks(start, 160)
	check("en betald provstation väntar vid garaget", start.fieldwork.stage == "pickup" and start.research_state("aluminium") == "trial" and not start.has_unlock("aluminium"))
	check("stationen kräver ett fordon och prov före bygge", start.field_action("pickup") != "" and not start.tool_unlocked(kit))
	for box in [false, true]:
		var s = Demo.field_research(box)
		var cmd := {"op":"field_action", "a":["sample"], "pos":s.player, "car":true}
		check("rätt lastfordon vid bauxiten", s.in_car and s.is_box(s.bed()) == box and s.fieldwork.stage == "out")
		check("föraren får vägen till fältet före byggplanen", Advisor.suggest(s, "floor").text == Game.Trial.Field.guidance(s))
		if box:
			check("stationen kan inte skickas ut på linje", s.dispatch_truck([], 0, 0.0) == B.t("Return the survey station to the garage before assigning this truck to a line."))
		var wrong := cmd.duplicate()
		wrong.vehicle = 2
		s.beds[Game.bed_key(s.garage, 2)] = {"inv":{}, "box":true}
		check("rätt fordon måste vara på plats", s.exec_cmd(wrong) != "" and s.exec_cmd(cmd.merged({"pos":B.PLAYER_START}, true)) != "" and s.exec_cmd(cmd.merged({"car":false}, true)) != "")
		check("ett tryck räcker och dubbelklick startar inte om", Game.valid_cmd(cmd) and s.exec_cmd(cmd) == "" and s.exec_cmd(cmd) != "")
		var parked: Vector2 = s.player
		s.drive_car(1.0, 0.0, 0.2)
		ticks(s, 50)
		check("stödbenen håller bilen på plats under provtagningen", s.player == parked and s.fieldwork.samples == 10 and s.fieldwork.ore == 20)
		s = Game.from_text(s.to_text())
		var peer = Game.from_bytes(s.to_bytes())
		ticks(s, 50)
		ticks(peer, 50)
		check("text- och nätladdning mitt i borrningen ger samma resultat", s.fieldwork.stage == "back" and s.fieldwork.samples == 20 and s.fieldwork.surveyed and peer.net_state() == s.net_state())
		check("provlådan motsvarar uttag ur berget", s.fieldwork.ore == 40 and s.ore_used.get(s.fieldwork.cell) == 40)
		check("rådet byter till hemresa när provlådan är full", Advisor.suggest(s, "floor").text == Game.Trial.Field.guidance(s))
		check("prover kan bara lämnas hemma", s.field_action("deliver") != "" and not s.tool_unlocked(kit))
		s.player = B.PLAYER_START
		s.car.x = s.player.x
		s.car.y = s.player.y
		check("leverans frigör bilen och ett enda raffinaderi", s.field_action("deliver") == "" and not s.fieldwork.has("bed") and s.tool_unlocked(kit) and not s.tool_unlocked(kit.merged({"vt":"laddare"}, true)))
		var plan := Advisor.suggest(s, "floor")
		check("byggplanen räknar in pump och båda borrar", plan.target == "aluminium" and plan.text.contains("100 kW"), plan)
		s.toggle_car()
		s.queue_research("batteri")
		var tank = s.world.at(15, 18)
		tank.fl = 0
		var stock: Dictionary = s.store.duplicate()
		check("provexemplaret är betalt och kan inte dubbleras", s.build("floor", kit, 17, 17, 0) == null and s.store == stock and not s.tool_unlocked(kit))
		ticks(s, 110)
		check("utan vatten går inga prover åt och kön väntar", s.fieldwork.ore == 40 and s.trials.aluminium.progress == 0 and s.research_queue == ["batteri"])
		tank.fl = 100
		tank.fk = "vatten"
		s._rebuild_fluids()
		ticks(s, 110)
		check("första tackan registreras i provet", s.trials.aluminium.progress == 1 and not s.has_unlock("aluminium"))
		check("flytt återför den påbörjade satsen till provlådan", s.remove_at("floor", 17, 17) == null and s.fieldwork.ore == 36 and s.store.get("bauxit", 0) == 0 and s.build("floor", kit, 17, 17, 0) == null)
		s = Game.from_text(s.to_text())
		ticks(s, 850)
		check("tio riktiga tackor öppnar aluminium och släpper fram batterierna", s.fieldwork.stage == "done" and s.fieldwork.ore == 0 and s.has_unlock("aluminium") and s.research_active == "batteri" and s.world.at(20,18).inv.get("aluminium") == 10, s.fieldwork)
		check("undersökt plats sparas även efter provet", Game.from_text(s.to_text()).fieldwork.surveyed)
	# Den som byter fordon ska få en ny tom station. Även ett utbrutet fält går att undersöka.
	var swap = Demo.field_research()
	swap.field_action("sample")
	ticks(swap, 100)
	swap.beds[Game.bed_key(swap.garage, 2)] = {"inv":{}, "box":true}
	var restart := {"op":"field_action", "a":["restart"], "vehicle":2, "car":true, "pos":B.PLAYER_START}
	check("byte av provbil nollställer lådan", swap.exec_cmd(restart) == "" and swap.fieldwork.ore == 0 and swap.fieldwork.number == 2 and swap.field_action("sample") != "")
	for c in swap.ore:
		if swap.ore[c] == "bauxit":
			swap.ore_used[c] = swap.ore_cap[c]
	swap.exec_cmd(restart.merged({"a":["sample"], "pos":swap.player}, true))
	ticks(swap, 100)
	check("tomt fält ger borrprov utan gratis bauxit", swap.fieldwork.stage == "back" and swap.fieldwork.samples == 20 and swap.fieldwork.ore == 0)

## Bauxit, litium och transport av el till en utpost.
func _aluminium_tests() -> void:
	var plan := Advisor.AluminiumPlan
	var s = Demo.build("utpost")
	var buffer: Dictionary = s.world.at(52, 23)
	check("gruvans vatten, el och malm för 15 aluminium/min", plan.drills(s) == 2 and plan.power(s) == 100 and plan.ORE == 60 and plan.WATER == 30 and plan.OUTPUT == 15)
	ticks(s, 3 * B.TPS)
	var load := plan.shipment(s)
	check("linjens nästa lass når tomt kajlager", load.arrival > 0 and load.cargo > 0 and load.next == load.cargo and buffer.get("inv", {}).is_empty(), load)
	var carrier: Dictionary = s.carriers[0]
	carrier.state = "blocked"
	check("blockerad last finns kvar utan utlovad ankomst", plan.shipment(s).arrival == -1 and plan.shipment(s).cargo == load.cargo)
	carrier.state = "go"
	var belt: Dictionary = s.world.at(52, 21)
	belt.rot = 2
	check("ett vänt band gör att lasten inte räknas vid kajen", plan.shipment(s).arrival == -1)
	belt.rot = 0
	check("prognosen återkommer när bandet är helt", plan.shipment(s) == load)
	s.carriers.clear()
	s.unlocks.erase("batteri")
	s.store.erase("litium")
	var advice := Advisor._aluminium_tip(s)
	check("råd om att spela in innan första lastning", advice.target == "aluminium" and advice.text.contains("46") and advice.text.contains("spela in"), advice)
	Grid.inv_add(s.world.at(-513, -163), "aluminium", 46)
	advice = Advisor._aluminium_tip(s)
	check("ett eller två lass med separat första order", advice.target == "aluminium" and advice.text.contains("68") and advice.text.contains("46") and advice.text.contains("22"), advice)
	for first in [68, 46]:
		var run = Game.from_bytes(s.to_bytes())
		var depot: Dictionary = run.world.at(52, 23)
		run.lager_rate(52, 23, 0)
		Grid.inv_add(depot, "aluminium", first)
		ticks(run, 32 * B.TPS)
		check("full fart övergår automatiskt från 20 till 12/min", run.side_idx == 5 and run.side_hold > 0 and run.flow_rate("aluminium") == 12)
		check("litium är ett ärende under pågående leverans", Advisor._aluminium_tip(run).get("target") == "litium")
		var order = run.current_side_order()
		check("varning bara när bilen riskerar att komma för sent och kajlagret inte räcker", plan.guide(run, order, 0, 60).contains("för sent")
			and not plan.guide(run, order, 0, 1).contains("för sent") and not plan.guide(run, order, 20, 60).contains("för sent"))
		ticks(run, 80 * B.TPS)
		if first < 68:
			Grid.inv_add(depot, "aluminium", 68 - first)
		ticks(run, 100 * B.TPS)
		check("exakt 68 aluminium räcker utan omstart med första lass %d" % first, run.current_side_order() == null and not run.last_flow_break.has("aluminium") and run.world.at(52, 16).counts.aluminium == 68)
		check("rådgivaren släpper Bergslaget när leveranserna är klara", Advisor._aluminium_tip(run).is_empty())

func _outpost_tests() -> void:
	_aluminium_tests()
	var s = Demo.floor_phase()
	var refine := {"kind": "vatska", "vt": "raffinaderi"}
	var charge := {"kind": "vatska", "vt": "laddare"}
	var bank_tool := {"kind": "power", "ptype": "batteribank"}
	check("det krävs vätskor och sedan aluminium", s.research_state("aluminium") == "locked" and s.research_state("batteri") == "locked" and not s.tool_unlocked(refine) and not s.tool_unlocked(bank_tool))
	s.unlocks.append_array(["vatska", "kol"])
	s.store = {"motor": 8, "stal": 10, "aluminium": 12, "litium": 2, "grafit": 9, "koppar": 1}
	check("fältforskning kräver även godsfordon", s.start_research("aluminium") != "" and s.queue_research("aluminium") != "")
	# En tidigare sparning med ett påbörjat projekt ska ha kvar samma pris och mål.
	var legacy: Dictionary = s.to_dict()
	legacy.erase("fieldwork")
	legacy.research_active = "aluminium"
	s = Game.from_dict(legacy)
	check("äldre aluminiumprojekt fortsätter enligt tidigare villkor", s.fieldwork.stage == "legacy" and s.research_cost("aluminium") == {"motor":8, "stal":10})
	s.player = B.PLAYER_START
	s.deliver_research("aluminium")
	ticks(s, 200)
	check("raffinaderiet kommer före batterierna", s.tool_unlocked(refine) and not s.tool_unlocked(charge) and not s.hand_unlocked("batteri") and s.start_research("batteri") == "")
	s.player = B.PLAYER_START
	s.deliver_research("batteri")
	ticks(s, 200)
	check("laddare, bank, montering och handarbete öppnas ihop", s.tool_unlocked(charge) and s.tool_unlocked(bank_tool) and s.hand_unlocked("batteri") and s.has_unlock("recipe:batteri"))
	check("tomma batterier kan tillverkas för hand", s.queue_craft("batteri", 1) == "")
	ticks(s, 6 * B.TPS)
	check("batteriet kostar litium, koppar och grafit", s.store.get("batteri", 0) == 1 and s.store.get("litium", 0) == 0 and s.store.get("grafit", 0) == 0 and s.store.get("koppar", 0) == 0, s.store)
	var land := true
	var small := 0
	for c in s.ore:
		if s.ore[c] in ["bauxit", "litium"]:
			land = land and Game.terrain_at(c.x, c.y) == ""
			if c.x > -100:
				small += int(s.ore_cap[c])
	check("fyndigheterna ligger på befintlig byggbar mark", land and s.ore_at(-505, -153) == "bauxit" and s.ore_at(-488, 188) == "litium" and small >= 10 and small <= 40, small)
	var gen = Game.new_game()
	gen.phase = "floor"
	gen.unlocks.append("floor")
	gen.player = Vector2(29, 11)
	var bank := Grid.make_power("batteribank", 27, 11)
	gen.world.add(bank)
	gen.store = {"laddat": 12, "plat": 10}
	check("banken tar åtta laddade men inga tomma batterier", gen.load_coal(27, 11) == null and bank.fuel == B.BATTERY_CAP and gen.store.laddat == 4 and not gen.world.offer(gen, 27, 11, "batteri", 1))
	ticks(gen, B.TPS)
	check("ingen urladdning på tomgång", bank.fuel == 8 and bank.burn == 0 and not bank.lit)
	var solar := Grid.make_power("sol", 29, 11)
	gen.world.add(solar)
	gen.world.add(Grid.make_drill(27, 9, 1, "metall"))
	ticks(gen, B.TPS)
	check("solen används före batterierna", bank.fuel == 8 and bank.burn == 0)
	gen.world.remove(solar.id)
	ticks(gen, 45 * B.TPS)
	check("20 kW i 45 s använder ett halvt batteri", bank.lit and bank.fuel == 7 and is_equal_approx(bank.burn, 0.5 * B.POWER.batteribank.fuel_ticks), bank)
	var clone = Game.from_bytes(gen.to_bytes())
	clone.remove_at("floor", 27, 11, false)
	check("rivning ger tillbaka sju laddade och ett tomt", clone.store.get("laddat", 0) == 11 and clone.store.get("batteri", 0) == 1, clone.store)
	ticks(gen, 45 * B.TPS)
	check("urladdningen ger en tom förpackning vid exakt rätt energi", bank.out.get("batteri", 0) == 1 and bank.burn == 0 and bank.fuel == 7, bank)
	bank.out.batteri = B.BATTERY_CAP
	ticks(gen, B.TPS)
	check("full retursida pausar innan nästa batteri förbrukas", not bank.lit and bank.fuel == 7 and gen.fluid_take(27, 11) == null and gen.store.batteri == B.BATTERY_CAP)
	ticks(gen, 1)
	check("banken startar igen när det finns plats", bank.lit and bank.fuel == 6)
	var charger := Grid.make_fluid("laddare", 31, 11, 0)
	gen.world.add(charger)
	check("laddaren kräver inget rör och kan kopplas i båda riktningarna", not Grid.has_pipe_port(charger)
		and Planner.plan(gen, "floor", {"kind": "belt"}, Vector2i(31, 11), Vector2i(27, 11), 3).error == ""
		and Planner.plan(gen, "floor", {"kind": "belt"}, Vector2i(27, 11), Vector2i(31, 11), 1).error == "")
	gen.fluid_load(31, 11)
	ticks(gen, B.TPS)
	gen.remove_at("floor", 31, 11, false)
	check("även batteriet under laddning återlämnas vid rivning", gen.store.batteri == B.BATTERY_CAP)
	s = Demo.outpost(false)
	var plant: Dictionary = s.world.at(-506, -164)
	var station: Dictionary = s.world.at(-494, -162)
	bank = s.world.at(-502, -162)
	var depot: Dictionary = s.world.at(-513, -163)
	check("gruvan får el från bank och vind, laddaren från solen på separat nät", bank.net != station.net and bank.net == plant.net and bank.lit and plant.pw == 1 and station.pw == 1)
	check("vattenintag och rätt antal bandslussar", Game.pump_intake(s.world.at(-508, -169)) != Vector2.ZERO and GridView.belt_gates(s.world, plant).size() == 3 and GridView.belt_gates(s.world, bank).size() == 2 and GridView.belt_gates(s.world, station).size() == 2)
	var flow := Graph.trace(s, bank)
	check("flödesvyn följer både laddat och tomt batteri", flow.branches.size() == 2 and flow.branches.all(func(route): return station.id in route.ends and route.input == (route.item == "laddat")))
	check("flödesvyn följer även malm och aluminium vid raffinaderiet", Graph.trace(s, plant).branches.size() == 4)
	var copies := [Game.from_text(s.to_text()), Game.from_bytes(s.to_bytes())]
	var before: int = plant.made
	var stored: int = depot.inv.aluminium
	var cycles: int = station.made
	ticks(s, 180 * B.TPS)
	check("två borrar håller 15 aluminium/min i tre minuter och återanvänder batterier", plant.made == before + 45 and depot.inv.aluminium == stored + 45 and station.made >= cycles + 5 and bank.lit, [plant.made, before, depot.inv, stored, station.made])
	for copy in copies:
		ticks(copy, 180 * B.TPS)
		var saved: Dictionary = copy.world.at(-502, -162)
		check("omlopp och påbörjad laddning överlever sparning och nätöverföring", saved.fuel == bank.fuel and is_equal_approx(saved.burn, bank.burn) and copy.world.at(-494, -162).made == station.made and copy.world.at(-513, -163).inv == depot.inv)
	var report := Report.new()
	report.read(s, 60)
	check("produktionsöversikten visar utpostens båda kretslopp", report.rows.aluminium.stock == depot.inv.aluminium and report.rows.laddat.consumer == bank and report.rows.batteri.consumer == station and is_equal_approx(report.rows.bauxit.rates.y, 60.0))
	check("lokalt lager räknas inte som leverans", s.side_idx == 4 and s.side_count == 0)
	for i in 20:
		s.on_deliver({"role": "store"}, "aluminium")
	s.tick()
	check("20 aluminium vid kajen öppnar flödesordern", s.side_idx == 5 and s.current_side_order().amount == 12 and s.current_side_order().minutes == 3)
	# Utpostens första lass kommer enbart från bauxiten som bearbetats
	# under uppvärmningen. Vid kajen börjar lagret tomt.
	var freight = Demo.build("utpost")
	var truck: Dictionary = freight.carriers[0]
	var clear := true
	var last: Vector2 = truck.route[0].p
	for step in truck.route:
		var length := ceili(last.distance_to(step.p) * 4)
		for j in length:
			var p := Vector2i(last.lerp(step.p, j / float(length)).floor())
			if Game.terrain_at(p.x, p.y) != "" or freight.world.at(p.x, p.y) != null:
				clear = false
		last = step.p
	check("bäraren håller sig på fri mark hela vägen till lastkajen", clear and Game.route_open(truck.route))
	var dock: Dictionary = freight.world.at(52, 23)
	check("bara valbara lagertakter godtas i nätspel", Game.valid_cmd({"op": "lager_rate", "a": [52, 23, 12], "pos": Vector2.ZERO, "car": false})
		and not Game.valid_cmd({"op": "lager_rate", "a": [52, 23, -5], "pos": Vector2.ZERO, "car": false}))
	check("tomt lager vid kajen och ingen förskottsleverans", dock.per_min == 12 and dock.get("inv", {}).is_empty() and freight.side_count == 0)
	ticks(freight, 120 * B.TPS)
	check("första aluminiumlasten doseras i stället för att tömmas direkt", freight.side_count > 0 and dock.inv.get("aluminium", 0) > 0 and freight.side_count < 12)
	var resume = Game.from_bytes(freight.to_bytes())
	check("inställning och väntetid bevaras vid laddning", resume.world.at(52, 23).cooldown == dock.cooldown and resume.world.at(52, 23).per_min == 12)
	# Mängdorderns 20 tackor räknas inte längre som första minuten på nästa order.
	for i in 480 * B.TPS:
		freight.tick()
		if freight.side_idx == 6:
			break
	check("verkliga transporter klarar båda beställningarna utan handpåläggning", freight.side_idx == 6 and freight.flow_rate("aluminium") == 12 and freight.world.at(52, 16).counts.aluminium == 68, [freight.side_idx, freight.flow_rate("aluminium"), freight.world.at(52, 16).counts])
	var total: int = freight.world.at(52, 16).counts.aluminium
	ticks(freight, 65 * B.TPS)
	check("efter Bergslagets sista last väntar aluminium före kajen", freight.flow_rate("aluminium") == 0 and freight.world.at(52, 16).counts.aluminium == total and freight.world.at(52, 20).item == "aluminium")
	check("full fart kan återställas", freight.lager_rate(52, 23, 0) == null and dock.cooldown == 0 and dock.per_min == 0)
	var models_ok := true
	for item in B.ITEMS:
		var mesh := Models.cargo_mesh("item_" + item)
		models_ok = models_ok and mesh.get_surface_count() >= 3 and Models.one_surface(mesh).get_surface_count() == 1 and mesh.get_aabb().size.length() > 0.1
	check("alla varor har egna flermaterialmodeller till band och ikoner", models_ok)
	for id in ["raffinaderi", "laddare", "power_batteribank"]:
		var model := Models.inst(id)
		check("arbetsdelar och sammanslagna ytor på " + id, model.get_node_or_null("Glow" if id == "power_batteribank" else "Spin") != null and model.get_child_count() < 18)
		model.free()
	Game.new_game().sync_locks()

func _drivcell_tests() -> void:
	print("drivceller åt Frostviken")
	check("Frostviken har fyra beställningar: två på is och två på drivceller", B.ICE_ORDERS.size() == 4 and B.ICE_ORDERS[2].item == "drivcell" and B.ICE_ORDERS[2].kind == "count" and B.ICE_ORDERS[3].kind == "flow" and B.ICE_ORDERS[3].amount == 6)
	check("drivcellen är en vara med namn och plats i ryggsäcken", "drivcell" in B.ITEMS and B.item_name("drivcell") == "Drivcell" and B.ITEM_GROUPS[2][1].has("drivcell"))
	var fs: Array = Demo.fluid_setup()
	var s = fs[0]
	if fs[1] == null:
		check("det finns en plats vid en sjö", false)
		return
	var o: Vector2i = fs[1]
	check("tappverket följer med vätskorna och byggs intill drivmedelsröret", s.tool_unlocked({"kind": "vatska", "vt": "tappverk"}) and s.build("floor", {"kind": "vatska", "vt": "tappverk"}, o.x + 6, o.y + 6, 0, false) == null
		and s.build("floor", {"kind": "belt"}, o.x + 8, o.y + 7, 1, false) == null and s.build("floor", {"kind": "lager"}, o.x + 9, o.y + 7, 0, false) == null)
	var tap = s.world.at(o.x + 6, o.y + 6)
	var lager = s.world.at(o.x + 9, o.y + 7)
	var ext = s.world.at(o.x, o.y + 5)
	var bio = s.world.at(o.x + 10, o.y + 5)
	check("det tar tryckkärl från band, två åt gången, och inget annat", s.world.offer(s, tap.x, tap.y, "tryckkarl", 1) and s.world.offer(s, tap.x, tap.y, "tryckkarl", 1) and not s.world.offer(s, tap.x, tap.y, "tryckkarl", 1) and not s.world.offer(s, tap.x, tap.y, "savbark", 1))
	ticks(s, 200)
	check("utan drivmedel väntar det", tap.st == "wait" and int(tap.made) == 0 and int(tap.buf.tryckkarl) == 2, tap)
	ext.buf = {"savbark": 600}
	bio.fuel = B.BIO_CAP # annars tar kraftverket de första litrarna
	ticks(s, 900)
	check("ett tryckkärl och sex liter biodrivmedel blir en drivcell", int(tap.made) == 2 and tap.buf.is_empty(), [tap, s.nets_at(tap).map(func(n): return [n.kind, n.amount])])
	check("cellerna går ut på bandet och hamnar i lagret", int(lager.inv.get("drivcell", 0)) == 2 and tap.out.is_empty(), [lager.inv, tap.out])
	s.store["tryckkarl"] = 5
	s.player = Vector2(tap.x + 1.0, tap.y - 0.6)
	check("tryckkärl läggs i för hand", s.fluid_load(tap.x, tap.y) == null and int(tap.buf.tryckkarl) == 2 and int(s.store.tryckkarl) == 3, [tap.buf, s.store])
	var Hud = load("res://scripts/hud.gd")
	check("receptet står i klartext", Hud.fluid_recipe_text(Grid.fluid_recipe(tap)) == "1 tryckkärl + 6 L biodrivmedel → 1 drivcell (6 s)", Hud.fluid_recipe_text(Grid.fluid_recipe(tap)))
	# beställningarna
	s.unlocks.append_array(["bil", "frostviken"])
	s.ice_idx = 2
	check("efter isen beställer Frostviken 30 drivceller", s.current_ice_order().id == 3 and B.t(s.current_ice_order().text) == "Leverera 30 drivceller")
	var stal0: int = int(s.store.get("stal", 0))
	for i in 29:
		s.on_deliver({"role": "store"}, "drivcell")
	s.tick()
	check("29 celler räcker inte", s.ice_idx == 2 and s.ice_count == 29)
	s.on_deliver({"role": "store"}, "drivcell")
	s.tick()
	check("30 celler vid lastkajen klarar beställningen och ger belöningen", s.ice_idx == 3 and s.current_ice_order().kind == "flow" and int(s.store.get("stal", 0)) == stal0 + 150 and int(s.store.get("kretskort", 0)) >= 40, [s.ice_idx, s.store])
	for i in 2 * B.TICKS_PER_MIN:
		if i % 200 == 0:
			s.on_deliver({"role": "store"}, "drivcell")
		s.tick()
	check("sex i minuten måste hållas i tre minuter", s.ice_idx == 3 and s.ice_hold > 0, s.ice_hold)
	for i in 3 * B.TICKS_PER_MIN:
		if i % 200 == 0:
			s.on_deliver({"role": "store"}, "drivcell")
		s.tick()
	check("drivceller 6/min i tre minuter klarar den sista, och sedan har Frostviken inget mer", s.ice_idx == 4 and s.current_ice_order() == null, [s.ice_idx, s.ice_hold])
	var back = Game.from_bytes(s.to_bytes())
	check("läget följer med i sparningen", back != null and back.ice_idx == 4 and back.checksum() == s.checksum())

## Andreas 2026-12-11: en lärling med nio bark i famnen stod still vid en mogen bädd, eftersom ett träd ger tre
## bark och famnen rymmer tio. Då ska den gå till lagret först.
func _tend_full_tests() -> void:
	print("lärlingen med nästan full famn vid bädden")
	var s = Demo.build("odling")
	var bed = s.world.at(41, 33)
	var lg = s.world.at(45, 37)
	check("demot har bädd, lager och en lärling med skötselsyssla", bed != null and bed.kind == "odling" and lg != null and s.robots.size() >= 1 and s.chores[0].steps[0].k == "tend")
	var r: Dictionary = s.robots[0]
	# sysslan utan avlastningssteg, som när tio bäddar sköts i rad
	s.chores[0].steps = [s.chores[0].steps[0]]
	r.step = 0
	r.carry = {"savbark": 9}
	lg.inv.erase("savskott")
	bed.plots = [B.GROW_TICKS, B.GROW_TICKS, B.GROW_TICKS, B.GROW_TICKS]
	var bark0: int = int(lg.inv.get("savbark", 0))
	ticks(s, 700)
	check("med nio bark i famnen går den till lagret i stället för att stå kvar", int(lg.inv.get("savbark", 0)) >= bark0 + 9, [r, lg.inv])
	check("och sedan skördar den bädden", bed.plots.count(B.GROW_TICKS) < 4, [bed.plots, r])

func _steady_production_tests() -> void:
	const Plan = preload("res://scripts/assembly_plan.gd")
	print("Basproduktion och delmål")
	var s = Game.new_game()
	s.phase = "floor"
	s.player = Vector2(30, 31)
	s.store = {}
	var d := Grid.make_sink(30, 30, 1, "depot")
	s.world.add(d)
	var belt := Grid.make_belt(29, 30, 1)
	s.world.add(belt)
	Grid.inv_add(d, "stal", 19)
	var set_goal := cmd("lager_fill", [d.id, "stal", 20], s.player)
	check("bara giltiga mål på rätt byggnad", Game.valid_cmd(set_goal) and not Game.valid_cmd(cmd("lager_fill", [d.id, "stal", -1], s.player))
		and not Game.valid_cmd(cmd("lager_fill", [d.id, "sten", 10], s.player)) and s.lager_fill(d.id, "stal", 401) != null and s.lager_fill(belt.id, "stal", 20) != null)
	var peer = Game.from_bytes(s.to_bytes())
	check("samma bandmål på båda datorerna", peer.exec_cmd(set_goal) == null and s.exec_cmd(set_goal) == null and peer.checksum() == s.checksum())
	for i in 2:
		s.world.offer(s, 29, 30, "stal", 1)
		ticks(s, B.TPS)
	check("den tjugoförsta ligger kvar, andra varor går in och stål kan tas ut", d.inv.stal == 20 and belt.item == "stal"
		and d.counts.stal == 1 and s.world.offer(s, 30, 30, "wafer", 0) and s.haul_spare(d, "stal") == 20)
	s = Game.from_text(s.to_text())
	d = s.world.at(30, 30)
	ticks(s, B.TPS)
	check("väntan tål omladdning", d.fill_to.stal == 20 and d.inv.stal == 20 and s.world.at(29, 30).item == "stal")
	s.lager_take(30, 30, "stal", 1)
	ticks(s, B.TPS)
	check("fyller på automatiskt efter uttag utan att dubblera varan", d.inv.stal == 20 and s.store.get("stal", 0) == 1 and d.counts.stal == 2 and s.world.at(29, 30).item == null)
	check("manuell påfyllning över målet tillåts", s.lager_put(30, 30, "stal", 1) == null and d.inv.stal == 21)
	check("avstängt mål släpper åter igenom allt", s.lager_fill(d.id, "stal", 0) == null and not d.has("fill_to") and s.world.offer(s, 30, 30, "stal", 1) and d.inv.stal == 22)
	var hub := Grid.make_sink(32, 30, 1, "depot")
	hub.hub = 1
	s.world.add(hub)
	check("centrallagret har högre tak", s.lager_fill(hub.id, "wafer", B.HUB_CAP) == null and hub.fill_to.wafer == B.HUB_CAP)
	var meter := Production.new()
	for it in Production.STAPLES + ["motor"]:
		meter.made(it, 20)
	ticks(meter, 30 * B.TPS)
	meter.made("wafer")
	ticks(meter, B.TPS)
	check("29 sekunders lucka utlöser inget råd", meter.repeats.is_empty())
	var resumed := Production.new()
	resumed.restore(meter.data(), true)
	for it in Production.STAPLES + ["motor"]:
		resumed.made(it)
	ticks(resumed, B.TPS)
	check("andra omgången känns igen efter sparning, inte kontinuerlig drift eller andra varor", resumed.repeats == {"stal":true, "kretskort":true}, resumed.repeats)
	resumed.repeats.stal = false
	ticks(resumed, 32 * B.TPS)
	resumed.made("stal")
	ticks(resumed, B.TPS)
	check("redan visat råd upprepas inte", not resumed.repeats.stal)
	s = Demo.floor_phase()
	s.order_idx = 6
	var plan := Plan.new()
	var goal := plan.milestone(s, s.current_order())
	check("börja med fyndet i stället för en låst montering", goal.kind == "map" and goal.target == "kol", goal)
	s.unlocks.append_array(["kol","recipe:tryckkarl","recipe:navigator"])
	s.store = {"tryckkarl":1, "sensor":1}
	s.workshop = {"laser":1}
	var depot = s.world.add(Grid.make_sink(30, 30, 1, "depot"))
	Grid.inv_add(depot, "laser", 1)
	s.lager_minimum(30, 30, "laser", 1)
	goal = plan.milestone(s, s.current_order())
	check("verkstad och skyddat lager är inte lediga delar", goal.target == "laser" and goal.parts.laser == Vector2i(0,1))
	s.lager_minimum(30, 30, "laser", 0)
	s.tick_n += B.TPS
	goal = plan.milestone(s, s.current_order())
	check("alla delar räcker till en navigator", goal.target == "navigator" and goal.parts.laser == Vector2i.ONE)
	s.side_idx = 3
	var split := Advisor.suggest(s, "floor", null, plan)
	check("den första navigatorn visar hur sex i minuten kan fördelas", split.get("target") == "navigator" and split.text.contains("6/min") and split.text.contains("4/min") and split.text.contains("2/min"), split)
	s.production.made("navigator")
	ticks(s.production, B.TPS)
	s.tick_n += B.TPS
	goal = plan.milestone(s, s.current_order())
	check("färdig navigator ger nästa faktiska forskningssteg", goal.kind == "research" and goal.target == "ram1", goal)
	s.unlocks.append("slutmontering")
	goal = plan.milestone(s, s.current_order())
	check("första månlandarens delar hämtas ur receptet", goal.item == "manlandare" and goal.parts.ram.y == 4 and goal.parts.sondmodul.y == 2)
	s.order_idx = 7
	s.payload = {"is":range(50), "drivcell":range(11), "kraftmodul":range(4)}
	goal = plan.milestone(s, s.current_order())
	check("last i valfri ordning ger exakt vad som saknas till andra minuten", goal.minute == 2 and goal.missing == {"drivcell":1, "kraftmodul":4}, goal)
	s.payload = {"is":range(50), "drivcell":range(30), "kraftmodul":range(20)}
	check("alla leveranser klara ger provet som nästa mål", plan.milestone(s, s.current_order()).missing.is_empty())

func _production_tests() -> void:
	print("produktionsöversikt")
	var meter := Production.new()
	meter.made("metall", 3)
	check("pågående sekund lämnas utanför både tabell och diagram", meter.rates(60).is_empty() and meter.trend("metall", 60).is_empty())
	ticks(meter, B.TPS)
	check("korta mätningar räknas upp till en minut", is_equal_approx(meter.rates(60).metall.x, 180.0) and is_equal_approx(meter.trend("metall", 300)[0].x, 180.0))
	var card := {"inputs": [{"item": "metall", "rate": 12}], "outputs": [{"item": "plat", "rate": 6}]}
	var other := {"inputs": [{"item": "koppar", "rate": 18}], "outputs": [{"item": "trad", "rate": 36}]}
	for i in B.TPS:
		meter.worked(1, card if i < B.TPS / 2 else other)
		meter.tick()
	var rates := meter.rates(1)
	check("versionsbyte mitt i en sekund behåller utfört arbete för båda korten", is_equal_approx(rates.metall.y, 6.0) and is_equal_approx(rates.plat.x, 3.0) and is_equal_approx(rates.koppar.y, 9.0) and is_equal_approx(rates.trad.x, 18.0), rates)
	ticks(meter, B.TPS * 239)
	for sec in 60:
		meter.made("motor", 2)
		meter.used("motor")
		meter.shipped("motor")
		ticks(meter, B.TPS)
	rates = meter.rates(300)
	check("en och fem minuter avläser varsin period även efter varvning", meter.rates(60).motor.is_equal_approx(Vector3(120, 60, 60)) and rates.motor.is_equal_approx(Vector3(24, 12, 12)) and rates.metall.x == 0 and rates.metall.y > 0, rates)
	var series := meter.trend("motor", 300)
	check("diagrammet summerar förbrukning och leveranser i rätt tidsordning", series.size() == 12 and series[0] == Vector2.ZERO and series[9].is_equal_approx(Vector2(48, 48)) and series[11].is_equal_approx(Vector2(120, 120)), series)
	meter.made("motor", 10)
	ticks(meter, 300 * B.TPS)
	check("tio minuter behåller äldre aktivitet när fem minuter gått", meter.rates(600).motor.is_equal_approx(Vector3(13, 6, 6)) and meter.rates(300).motor.x == 2 and meter.rates(60).is_empty())
	check("totalen räknar mängder över hela spelet", meter.totals().motor == Vector3(130, 60, 60) and is_equal_approx(meter.totals().metall.x, 3.0))
	var curve := meter.cumulative("motor")
	check("totalkurvan går från noll till de senaste summorna även efter komprimering", curve.size() <= Production.MAX_POINTS + 2 and curve[0] == Vector2.ZERO and curve[-1] == Vector2(130,120) and curve[1].x == 0)
	var report := Report.new()
	var s = Game.new_game()
	s.production = meter
	meter.worked(1, card)
	meter.made("vatten", 6)
	meter.tick()
	var saved = Game.from_text(s.to_text())
	ticks(saved.production, B.TPS - 1)
	report.read(saved, Production.TOTAL)
	check("totalt följer sparningen inklusive arbete och vätska i ofullständig sekund", report.elapsed == 602 and report.rows.vatten.rates.x == 6 and report.rows.motor.net == 10 and is_equal_approx(report.rows.plat.rates.x,0.055) and saved.production.cumulative("motor")[-1] == curve[-1])
	var legacy := s.snapshot()
	legacy.erase("production")
	legacy.tick_n = 900
	var old = Game.from_dict(legacy)
	check("äldre fabrik markerar när mätningen börjar", old.production.partial and old.production.total_seconds == 0 and old.production.totals().is_empty())
	s = Game.new_game()
	var src: Dictionary = s.world.add(Grid.make_sink(8, 33, 1, "depot"))
	s.world.add(Grid.make_belt(9, 33, 1))
	var dst: Dictionary = s.world.add(Grid.make_sink(10, 33, 0, "depot"))
	Grid.inv_add(src, "plat", 1)
	ticks(s, 60)
	report.read(s, 60)
	check("band mellan två lager räknas bara som en flytt", dst.get("inv", {}).get("plat") == 1 and report.rows.plat.stock == 1 and report.rows.plat.rates == Vector3.ZERO, dst)
	s = Demo.build("bank")
	rates = s.production.rates(60)
	check("bänkens maskiner räknas i drift och varor till ryggsäcken är osålda", rates.plat.x > 0 and rates.plat.y > 0 and rates.motor.x > 0 and rates.motor.z == 0, rates)
	s = Demo.build("insyn")
	report.read(s, 60)
	rates = s.production.rates(60)
	check("förseglade kopior räknas vid ytterportarna och bara under arbete", not rates.has("plat") and rates.motor.x > 0 and is_equal_approx(rates.metall.y, rates.motor.x) and is_equal_approx(rates.koppar.y, rates.motor.x * 1.5), rates)
	check("levererat stämmer med lastkajen och ingår i netto", is_equal_approx(rates.motor.z, s.flow_rate("motor")) and is_equal_approx(report.rows.motor.net, rates.motor.x - rates.motor.z))
	var copper: Report.Row = report.rows.koppar
	check("lokal kopparbrist syns trots överskott i fabriken", copper.net > 0 and copper.shortage() and copper.waiting == 1 and is_same(copper.target, s.world.at(38, 19)))
	check("stoppets orsak går att följa till precis rätt bandruta", s.world.input_gap(copper.target, "koppar", s).get("cell") == Vector2i(37, 22))
	var copy = Game.from_bytes(s.to_bytes())
	check("lokala takter börjar om men totalsummorna följer fabriken utan att påverka kontrollsumman", copy.production.seconds == 0 and copy.production.rates(300).is_empty() and copy.production.totals() == s.production.totals() and copy.checksum() == s.checksum())
	ticks(copy, 80)
	ticks(s, 80)
	check("olika långa mätserier påverkar inte nätverkets simulering", copy.checksum() == s.checksum() and s.production.seconds == 64 and copy.production.seconds == 4)
	s = Demo.build("produktion")
	report.read(s, 300)
	check("femminutersvyn visar verklig mättid och råsav i båda riktningarna", report.elapsed == 156 and report.rows.rasav.liquid and report.rows.rasav.rates.x > 0 and report.rows.rasav.rates.y > 0, report.elapsed)
	report.read(s, 60)
	check("förbrukning ur lager ger underskott utan maskinstopp", report.rows.savbark.shortage() and report.rows.savbark.waiting == 0 and report.rows.savbark.net < 0 and not report.rows.savbark.consumer.is_empty())
	check("vätskor och fasta råvaror i samma recept räknas var för sig", report.rows.biodrivmedel.rates.y > 0 and report.rows.tryckkarl.rates.y > 0 and report.rows.drivcell.rates.x > 0)
	s.build("floor", {"kind": "belt"}, 37, 22, 0, false)
	ticks(s, B.TPS * 8)
	report.read(s, 60)
	check("ett lagat band tar bort den lokala bristen direkt när kopparn når fram", report.rows.koppar.waiting == 0 and report.rows.koppar.target.is_empty())

func _garage_path_tests() -> void:
	var s = Game.new_game()
	s.phase = "floor"
	s.unlocks.append_array(["lager", "robot"])
	s.store = {"plat": 60, "motor": 12, "trad": 60}
	s.player = Vector2(13.5, 9.5)
	var goal := Vector2i(12, 11)
	var to := Vector2(goal) + RobotPath.HALF
	var wall := Vector2i(12, 7)
	var gate := Vector2i(10, 7)
	var outpost := Game.new()
	outpost.lunar = true
	outpost.world = Grid.new()
	outpost.walk_map.prepare(outpost)
	check("provet och månen har ingen garagevägg", RobotPath.clear_cell(outpost, wall) and not outpost.walk_map.grid.is_point_solid(wall) and outpost.in_bounds("floor", wall.x, wall.y, 1, 1))
	check("gång, körning och byggande följer samma portöppningar", s._blocked(Vector2(12.5, 7.5)) and not s._blocked(Vector2(10.5, 7.5))
		and not s._box_clear(Vector2(12.5, 7.5), 0.0, -1) and s._box_clear(Vector2(9.5, 7.5), 0.0, -1)
		and Game.ground_error(8, 7, 3) == "" and Game.ground_error(8, 7, 4) != "")
	var roads: PackedByteArray = s.pack_driver._mask(s, Vector2i(12, 4))
	check("packbilen får plats mitt i porten", roads[Game.PackVan._index(Vector2i(9, 7))] == 0 and roads[Game.PackVan._index(gate)] != 0 and roads[Game.PackVan._index(wall)] != 0)
	s.player = Vector2(12.5, 7.5)
	for step in 6:
		s.move_player(Vector2.DOWN, 0.05)
	for step in 6:
		s.move_player(Vector2.UP, 0.05)
	check("spelaren kan lämna väggen från en äldre sparning men inte gå tillbaka in", s.player.y >= 8.29)
	# Ett långt bildsteg vid fyrdubbel fart når förbi en hel vägg.
	s.player = Vector2(12.5, 9.5)
	s.move_player(Vector2.UP, 4.0 * 0.15)
	check("snabbspolning stannar vid garageväggen", s.player.y >= 8.29 and s.player.y < 8.75)
	s.player = Vector2(10.5, 9.5)
	s.move_player(Vector2.UP, 4.0 * 0.15)
	check("samma långa steg genom porten behåller hela sträckan", is_equal_approx(s.player.y, 5.9))
	s.player = Vector2(13.5, 9.5)
	check("garageväggen spärrar även en lärlings startplats men porten är fri", s.buy_robot(wall.x, wall.y) != null and s.robots.is_empty() and not RobotPath.clear_cell(s, wall) and RobotPath.clear_cell(s, gate))
	for y in [4, -20]:
		var path := RobotPath._search(s, Vector2i(12, y), to, goal)
		check("gångvägen från y=%d går genom öppningen utan att skära hörnet" % y, path.has(Vector2(gate) + RobotPath.HALF) and path.has(Vector2(gate + Vector2i.UP) + RobotPath.HALF) and not path.has(Vector2(wall) + RobotPath.HALF), path)
	var r := {"id": 1, "x": 12.5, "y": 6.5, "route": {"i": 0, "work": goal, "to": to, "points": PackedVector2Array([Vector2(wall) + RobotPath.HALF, to])}}
	RobotPath.walk(s, r, to, goal, 0.2, "walk")
	check("en gammal gångväg genom väggen räknas om vid nästa steg", r.route.points.has(Vector2(gate) + RobotPath.HALF) and r.y < 7.0)
	var blocks := []
	for x in range(8, 11):
		blocks.append(s.world.add(Grid.make_sink(x, 7, 0, "depot")))
	var detour := RobotPath._search(s, Vector2i(12, -20), to, goal)
	check("en blockerad port ger omväg genom den andra", detour.has(Vector2(15.5, 7.5)), detour)
	for block in blocks:
		s.world.remove(block.id)
	s.walk_map.prepare(s)
	check("efter rivning öppnas bara porten", not s.walk_map.grid.is_point_solid(gate) and s.walk_map.grid.is_point_solid(wall))
	for x in [9, 16]:
		var depot = s.world.add(Grid.make_sink(x, 2, 1, "depot"))
		depot.inv = {"plat": 20}
		s.buy_robot(x, 11)
	s.start_research("bro")
	s.set_workshop_haul(true)
	var safe := true
	var passages := {}
	for i in 400:
		s.tick()
		for robot in s.robots:
			if floori(robot.y) == 7:
				safe = safe and not B.garage_wall(floori(robot.x), 7)
				passages[[robot.id, robot.state]] = true
	check("båda lärlingarna hämtar och lämnar genom portarna hela vägen till färdig prototyp", safe and passages.size() == 4 and s.trials.has("bro"), passages)

func _smart_robot_tests() -> void:
	print("smartare lärlingar")
	var demo = Demo.build("lagarbete")
	var ch: Dictionary = demo.chores[0]
	var original: Array = ch.steps.duplicate(true)
	var split := false
	var safe := true
	var loaded := false
	var copy = Game.from_bytes(demo.to_bytes())
	var text_copy = Game.from_text(demo.to_text())
	check("en påbörjad väg följer med i båda sparformaten", demo.robots[0].has("route") and copy.robots[0].route == demo.robots[0].route and text_copy.robots[0].route == demo.robots[0].route)
	for i in 420:
		var occupied := {}
		for r in demo.robots:
			safe = safe and RobotPath.clear_cell(demo, Vector2i(floori(r.x), floori(r.y)))
			if r.tc != null and demo.ore.get(r.tc) == "metall":
				occupied[r.tc] = true
			loaded = loaded or (r.state == "dump" and r.carry.get("metall", 0) == 3)
		split = split or occupied.size() == 3
		demo.tick()
		copy.tick()
	check("tre lärlingar delar upp samma malmfält utan att skriva om sysslan", split and ch.steps == original)
	check("lärlingarna går runt solpanelen och levererar till bandet", safe and loaded and demo.world.at(27, 14).inv.get("metall", 0) > 10)
	check("identisk rörelse efter en laddning mitt på vägen", copy.checksum() == demo.checksum())
	var s = Demo.floor_phase()
	s.unlocks.append_array(["lager", "robot"])
	s.store = {"plat": 60, "motor": 10, "trad": 60}
	s.player = Vector2(10.5, 33.5)
	s.buy_robot(8, 32)
	var r: Dictionary = s.robots[0]
	var c := Vector2i(16, 32)
	var to := Vector2(c) + Vector2(0.5, 0.5)
	var dst: Dictionary = s.world.add(Grid.make_sink(16, 32, 0, "depot"))
	s.teach_robot(1, [{"k": "feed", "c": c, "p": to}])
	r.carry = {"metall": 3}
	ticks(s, 2)
	var wall: Dictionary = s.world.add(Grid.make_power("sol", 10, 31))
	var detour := false
	var crossed := false
	for i in 100:
		s.tick()
		detour = detour or r.y > 33.0 or r.y < 31.0
		crossed = crossed or s.world.at(floori(r.x), floori(r.y)) == wall
	check("ett nybygge mitt i vägen ger en omväg utan tappad last", detour and not crossed and dst.inv == {"metall": 3}, r)
	r.x = 8.5
	r.y = 32.5
	r.carry = {"metall": 2}
	var doors := []
	for d in RobotPath.SIDES:
		doors.append(s.world.add(Grid.make_sink(c.x + d.x, c.y + d.y, 0, "depot")))
	ticks(s, 40)
	var Hud = load("res://scripts/hud.gd")
	check("en stängd väg ger råd och lasten stannar hos lärlingen", r.state == "no_path" and Game.robot_stuck(r) and Hud.robot_hint(r) != "" and r.carry == {"metall": 2} and dst.inv == {"metall": 3}, r)
	check("automatisk avlastning föredrar lager med fri sida", s._nearest_depot(to, "metall") != dst)
	s.world.remove(doors[0].id)
	ticks(s, 150)
	check("lärlingen går till den öppna sidan så fort vägen är fri", dst.inv == {"metall": 5} and r.carry.is_empty(), r)
	r.x = 8.5
	r.carry = {"metall": 1}
	ticks(s, 2)
	s.assign_chore(1, "")
	check("bytt syssla rensar gamla mål och gångvägar", not r.has("route") and r.tc == null and r.state == "idle")
	var a: Dictionary = s.world.add(Grid.make_sink(8, 34, 0, "depot"))
	var b: Dictionary = s.world.add(Grid.make_sink(17, 34, 0, "depot"))
	Grid.inv_add(a, "plat", 15)
	b["want"] = {"plat": 10}
	ticks(s, 11)
	a["want"] = {"plat": 12}
	ticks(s, 30)
	check("ett nytt önskemål vid hämtningen skyddar lagrets egna varor", a.inv.plat == 12 and r.carry == {"plat": 3}, r)
	Grid.inv_add(b, "plat", 9)
	ticks(s, 220)
	check("leveransen begränsas till aktuell brist och resten bärs tillbaka", a.inv.plat == 14 and b.inv.plat == 10 and r.carry.is_empty(), [a.inv, b.inv, r])
	var ore := Vector2i(25, 11)
	var stand := Vector2i(25, 14)
	for d in RobotPath.SIDES:
		s.world.add(Grid.make_sink(stand.x + d.x, stand.y + d.y, 0, "depot"))
	s.teach_robot(1, [{"k": "mine", "c": ore, "p": Vector2(stand) + RobotPath.HALF, "n": 10}])
	ticks(s, 230)
	check("en isolerad ståplats får lärlingen att leta efter samma malm intill", r.tc != null and r.tc != ore and int(r.carry.get("metall", 0)) > 0, r)

## Andreas 2026-12-11: lagerrutan ska säga om någon levererar dit.
func _optics_tests() -> void:
	var Optics = preload("res://scripts/optics_plan.gd")
	var s = Demo.floor_phase()
	s.order_idx = 6
	s.unlocks.append_array(["kol", "kristall", "smaltverk", "slipverk", "sol", "recipe:tryckkarl", "recipe:laser"])
	check("optikplanen avslöjar inte en okänd sensor", not s.preparing_navigator() and "navigator" not in s.item_catalog())
	s.unlocks.append_array(["ugn", "recipe:kretskort", "recipe:sensor"])
	check("bara namnet på det aktuella forskningsmålet visas", s.preparing_navigator() and s.item_catalog().get("navigator", true) == false)
	var data := Optics.calculate(s)
	check("båda monteringarna delar på kretskorten", data.needs == {"kretskort":20, "stal":10, "wafer":10, "lins":10}, data)
	s.store = {"laser":3, "sensor":5, "kretskort":8, "lins":4}
	s.workshop = {"sensor":2, "kretskort":2}
	var depot = s.world.add(Grid.make_sink(30, 30, 1, "depot"))
	Grid.inv_add(depot, "kretskort", 8)
	s.lager_minimum(30, 30, "kretskort", 7)
	var before: String = s.to_text()
	data = Optics.calculate(s)
	check("tre sensorer och sju lasrar behöver tio kort, nio kan användas", data.free.kretskort == 9 and data.needs.kretskort == 10 and data.needs.wafer == 3 and data.needs.stal == 7)
	check("slipa bara linserna som fattas", Optics.guide(data, {"sensor":true}).contains("6 kristaller") and Optics.guide(data, {"sensor":true}).contains("3 linser"))
	check("linjer i gång ger inget råd att bygga fler", Optics.guide(data, {"laser":true, "sensor":true}).contains("igång"))
	var tip := Advisor._alongside(s, "manlandare")
	check("rådgivaren öppnar optikplanen utan uttag", tip.get("target") == "navigator" and tip.get("action") == "Recipes" and s.to_text() == before, tip)
	s.store.laser += 7
	s.store.sensor += 3
	tip = Advisor._alongside(s, "manlandare")
	check("tillräckligt med delar går direkt till forskning", tip.get("target") == "navigator" and tip.get("action") == "Research", tip)
	s.research_active = "navigator"
	s.research_paid = {"laser":4}
	s.store.laser = 5
	data = Optics.calculate(s)
	check("redan bearbetade delar räknas en gång även efter sparning", data.missing.laser == 1 and data.needs.kretskort == 1 and Optics.calculate(Game.from_text(s.to_text())) == data)
	s = Demo.build("navigator")
	s.store.sondmodul = 9
	tip = Advisor._navigation(s, {"navigator":true})
	check("navigatorlinjen ger tid till återstående sondmoduler", tip.target == "sondmodul" and tip.text.contains("11"), tip)
	s.store.navigator = 3
	tip = Advisor._navigation(s, {"navigator":true, "sondmodul":true})
	check("rådet skiljer kajtakten från det som ska sparas", tip.target == "navigator" and tip.text.contains("4 navigatorer") and tip.text.contains("7 till"), tip)

func _probe_tests() -> void:
	print("från kretskort till sondmoduler")
	var Plan = preload("res://scripts/probe_plan.gd")
	var plan = Plan.new()
	var start = Demo.floor_phase()
	start.order_idx = 5
	start.unlocks.append_array(B.research_def("ugn").unlocks)
	start.unlocks.append_array(B.research_def("sensor").unlocks)
	check("verkstadsplanen väntar tills båda delarna är kända", not Plan.preparing(start))
	start.unlocks.append_array(B.research_def("servo").unlocks)
	var running := {"servo":true, "sensor":true}
	var advice := Advisor._probe_lines(start, running)
	check("två arbetande monteringar ger utrymme för ramar", Plan.preparing(start) and advice.get("parallel", false) and advice.action == "Steady production" and advice.target == "ram")
	start.store.ram = 13
	start.store.sensor = 10
	start.store.servo = 9
	advice = Advisor._probe_lines(start, running)
	check("sista servot är på väg, ingen tredje linje behövs", advice.action == "Recipes" and advice.target == "sondmodul")
	start.store.servo = 10
	advice = Advisor._probe_lines(start, running)
	check("första tio av varje leder till forskning direkt", advice.action == "Research" and advice.target == "sond" and start.store.sensor == 10 and start.research_active.is_empty())
	start.unlocks.append_array(B.research_def("sond").unlocks)
	var buffer := Grid.make_sink(80, 80, 1, "depot")
	start.world.add(buffer)
	Grid.inv_add(buffer, "servo", 4)
	buffer.minimum = {"servo":3}
	start.workshop.servo = 5
	var saved_start: String = start.to_text()
	check("varken skyddade servon eller verkstadens delar räknas till nästa sats", not Plan.preparing(start) and Plan.first_minute(start) == 5 and plan.guide(start).contains("5 av 6") and start.to_text() == saved_start)
	start.store.servo += 1
	check("första minuten räcker även efter sparning", Plan.first_minute(Game.from_text(start.to_text())) == 6)
	start.store.motor = 100
	start.store.stal = 60
	start.research_done.append("ram1")
	advice = Advisor._on_pace(start, "sondmodul")
	check("förbered nästa hall när sondtakten håller", advice.get("parallel", false) and advice.target == "ram2")
	start.research_done.append("ram2")
	start.store.kretskort = 29
	check("tipsa inte om Hallen innan alla delar finns", Advisor._on_pace(start, "sondmodul").target != "hall")
	start.store.kretskort += 1
	check("Hallen blir ett förslag när den går att betala", Advisor._on_pace(start, "sondmodul").target == "hall")
	var s = Game.new_game()
	s.phase = "floor"
	s.order_idx = 4
	s.unlocks.append_array(["montering", "floor", "lager"])
	check("en saknad ugn visas före elektronikprojekten", Plan.next_project(s) == "ugn")
	s.unlocks.append_array(B.research_def("ugn").unlocks)
	s._complete_order()
	check("kretskortsordern betalar hela Sensor", Plan.next_project(s) == "sensor" and s.research_stock("kretskort") == B.research_def("sensor").cost.kretskort)
	s.start_research("sensor")
	s.deliver_research("sensor")
	s._tick_research()
	check("betalda kort är kvar i räknaren bara för rätt projekt", s.research_stock("kretskort", "sensor") == 20 and s.research_stock("kretskort", "servo") == 18)
	s.queue_research("servo")
	s.queue_research("sond")
	ticks(s, 12 * B.TPS)
	check("rådet följer kön till Servo", Plan.next_project(s) == "servo" and s.research_waiting() and plan.guide(s).contains("motor"))
	var depot := Grid.make_sink(80, 80, 1, "depot")
	s.world.add(depot)
	Grid.inv_add(depot, "kretskort", 20)
	s.store.motor = 20
	ticks(s, 12 * B.TPS)
	check("projektet väntar trots känt lagersaldo", s.research_waiting() and s.research_stock("kretskort") == 20 and depot.inv.kretskort == 20)
	s.player = Vector2(81.5, 80.5)
	s.lager_take(80, 80, "kretskort")
	s.player = B.PLAYER_START
	s.deliver_research("servo")
	ticks(s, 12 * B.TPS)
	check("levererade kort låser upp nästa projekt", Plan.next_project(s) == "sond" and s.research_active == "sond" and s.research_stock("kretskort") == 0)
	s.store.sensor = 10
	s.store.servo = 9
	s.deliver_research("sond")
	ticks(s, 8 * B.TPS)
	check("sista servot behövs för båda recepten", s.research_stock("servo", "sond") == 9 and not s.has_unlock("recipe:servo_par") and not s.has_unlock("recipe:sondmodul"))
	s.store.servo = 1
	s.deliver_research("sond")
	ticks(s, B.TPS)
	check("Sondmodul ger två recept utan att ändra grundreceptet", Plan.next_project(s) == "" and s.has_unlock("recipe:sondmodul") and s.has_unlock("recipe:servo_par") and B.RECIPES.servo.count == 1)
	check("takterna kommer från antal delar per sond och kajens beställning", [Plan.target("ram"), Plan.target("servo"), Plan.target("sensor"), Plan.target("sondmodul")] == [6, 12, 6, 6])
	var factory = Demo.probe_line()
	plan.sample(factory)
	var mid: String = Plan.servo_module(factory)
	check("demots enda servolinje begränsar kajen till fem", mid != "" and plan.reading("servo") == "10/12" and factory.flow_rate("sondmodul") == 5 and plan.guide(factory).contains("Servopar"))
	# Samma ritning kan stå i en annan fabrik där det är något annat som fattas.
	var stalled = Game.from_bytes(factory.to_bytes())
	for missing in ["sensor", "ram", "servo", "kajen"]:
		stalled.production = Production.new()
		for it in Plan.PARTS:
			stalled.production.made(it, Plan.target(it) - (1 if it == missing else 0))
		stalled.production.made("sondmodul", 6 if missing == "kajen" else 5)
		for i in B.TICKS_PER_MIN:
			stalled.production.tick()
		var help: String = plan.guide(stalled)
		check("vägledning för " + missing, help.to_lower().contains(missing), help)
	var old: Dictionary = factory.snapshot()
	old.unlocks.erase("recipe:servo_par")
	var restored = Game.from_dict(old)
	plan.sample(restored)
	check("äldre upplåsning får Servopar men ingen gammal statistik", restored.has_unlock("recipe:servo_par") and restored.research_is_done("sond") and plan.reading("servo") == "–/12")
	restored.open_module(mid)
	var servo: int = Plan.bench_servo(restored)
	var orig: Dictionary = restored.get_version(mid, 1)
	check("den gamla ritningen behåller 10/min", servo >= 0 and orig.card.outputs[0].rate == 10.0)
	restored.set_recipe(servo, "servo_par")
	var saved: Dictionary = restored.snapshot(true)
	var before: String = restored.to_text()
	var change: Dictionary = restored.seal().preview
	check("samma portar, två motorer per kort och 20 servon i minuten", change.new_ports == 0 and change.port_changes.is_empty() and change.next.card.inputs[0].rate == 20.0 and change.next.card.inputs[1].rate == 10.0 and change.next.card.outputs[0].rate == 20.0)
	restored.apply_reseal(change, "update")
	check("autosparad ritning ändras inte vid ny försegling", var_to_str(saved) == before and Game.from_text(before).get_module(mid).versions.size() == 1)
	check("en redan uppgraderad ritning föreslås inte igen", Plan.bench_servo(restored) < 0 and Plan.servo_module(restored) == "" and orig.card.outputs[0].rate == 10.0)
	ticks(restored, 2 * B.TICKS_PER_MIN)
	plan.sample(restored)
	check("kopian når 6/min efter omförsegling", plan.rate("servo") >= 12 and restored.flow_rate("sondmodul") == 6 and restored.flow_hold > 0 and plan.guide(restored).contains("20"))
	var loaded = Game.from_text(restored.to_text())
	ticks(loaded, 3 * B.TICKS_PER_MIN)
	check("ordern går i mål efter omladdning med samma band och byggnader", loaded.order_idx == 6 and loaded.world.entities.size() == factory.world.entities.size() and loaded.unlocks.count("recipe:servo_par") == 1)
	restored.flow_hold = 0
	restored.flow_buckets.sondmodul = [3]
	check("kajen håller på att komma upp i takt", plan.guide(restored).contains("3 av 6"))
	restored.flow_buckets.sondmodul = []
	var a := Grid.make_sink(100, 100, 1, "depot")
	var b := Grid.make_sink(101, 100, 1, "depot")
	restored.world.add(a)
	restored.world.add(b)
	Grid.inv_add(a, "sondmodul", 3)
	Grid.inv_add(b, "sondmodul", 3)
	check("två lager räknas inte ihop till en kajbuffert", not plan.guide(restored).contains("Ett lager har"))
	Grid.inv_add(a, "sondmodul", 3)
	check("första minuten i ett enda lager räcker när linjen håller takten", plan.guide(restored).contains("Ett lager har"))

func _buy_line_truck_tests() -> void:
	print("bygg skåplastbil på sparad linje")
	var s = Demo.build("lastrutt")
	var start: Vector2 = s.player
	s.in_car = false
	s.cars[1].x = 49.0
	s.player = Vector2(35, 35)
	s.world.at(38, 43).inv = {}
	# Äldre inspelning börjar före lastningen och har ingen sparad riktning.
	var route := [{"k": "go", "p": Vector2(42.4, 29)},
		{"k": "load", "p": start, "c": Vector2i(38, 30), "items": ["stal"]},
		{"k": "go", "p": Vector2(42.4, 38)},
		{"k": "unload", "p": Vector2(42.4, 44.5), "c": Vector2i(38, 43), "items": ["stal"]}]
	var entry: Dictionary = s._new_line(s.next_carrier_id, route)
	s.next_carrier_id += 1
	var cmd := {"op": "buy_box_for_line", "a": [entry.id, 3], "pos": s.player, "car": false, "vehicle": 2}
	var bag: Dictionary = s.store.duplicate()
	check("bara giltiga linje- och fordonsnummer godtas", Game.valid_cmd(cmd) and not Game.valid_cmd(dict_with(cmd, "a", [1, 0])) and s.exec_cmd(dict_with(cmd, "a", [99, 3])) != null and s.exec_cmd(dict_with(cmd, "a", [1, 5])) != null)
	route[1].items = ["motor"]
	check("fel varufilter stoppar köp", s.exec_cmd(cmd) != null)
	route[1].items = ["stal"]
	var wall = s.world.add(Grid.make_drill(42, 31, 1, "metall"))
	check("lastplatsen måste rymma skåpet", s.exec_cmd(cmd) != null)
	s.world.remove(wall.id)
	s.store.plat = 0
	check("ingen gratis lastbil när plåten är slut", s.exec_cmd(cmd) != null)
	s.store.plat = bag.plat
	s.carriers.resize(B.CARRIER_MAX)
	check("bärare och skåp delar gräns", s.exec_cmd(cmd) != null)
	s.carriers.clear()
	check("nekade köp lämnar material och fordon orörda", s.cars.size() == 2 and s.store == bag and s.vehicle_bed(3) == null)
	var host = Game.from_bytes(s.to_bytes())
	var guest = Game.from_bytes(s.to_bytes())
	guest.garage = "Ada"
	host.net_mode = true
	guest.net_mode = true
	var send := dict_with(cmd, "garage", "Ada")
	send.from = 7
	check("bara gästen får bilen men båda ser samma förare och kostnad", host.exec_cmd(send) == null and guest.exec_cmd(send) == null and host.cars.size() == 2 and guest.cars.size() == 3 and guest.auto_truck(3) != null and host.checksum() == guest.checksum())
	var error = s.exec_cmd(cmd)
	var driver = s.auto_truck(3)
	check("första laststoppet får ett nytt skåp utan att spelaren flyttas", error == null and driver != null and driver.line == entry.id and driver.step == 1 and Vector2(driver.x, driver.y) == start and s.player == cmd.pos and s.car_no == 2 and not s.in_car, error)
	if driver == null:
		return
	check("en betalning och ingen dubblett", s.exec_cmd(cmd) != null and s.cars.size() == 3 and s.carriers.size() == 1 and s.store == Grid.add_cost(bag, B.BOX_COST, -1))
	var saved = Game.from_bytes(s.to_bytes())
	ticks(s, 240)
	ticks(saved, 240)
	check("köpt lastbil levererar efter omladdning", s.checksum() == saved.checksum() and saved.world.at(38, 43).inv.get("stal", 0) >= 480)
	check("den nya bilen kan parkeras och köras manuellt", s.park_truck(driver.id) == null and s.auto_truck(3) == null and s.lines.size() == 1 and Game.is_box(s.vehicle_bed(3)))
	s.player = Vector2(driver.x, driver.y)
	check("G kan välja samma bil efter parkering", s.toggle_car(3) == null and s.car_no == 3)

func _save_line_tests() -> void:
	print("rutt utan köp")
	var s = Demo.build("lastrutt")
	var route := [{"k": "load", "p": s.player, "c": Vector2i(38, 30), "items": ["stal"]},
		{"k": "unload", "p": Vector2(42.4, 44.5), "c": Vector2i(38, 43), "items": ["stal"]}]
	s.buy_carrier(route)
	for i in B.CARRIER_MAX - 1:
		s.buy_for_line(1)
	s.store.clear()
	var cmd := {"op": "save_line", "a": [route], "vehicle": 2, "car": true, "pos": s.player}
	check("full trafikflotta och tom ryggsäck", s.carriers.size() == B.CARRIER_MAX and s.buy_carrier(route) != null)
	check("en ofullständig linje kan inte sparas", Game.valid_cmd(cmd) and not Game.valid_cmd(dict_with(cmd, "a", [[{"k":"go"}]])) and s.save_line([route[0]]) != null and s.lines.size() == 1)
	var copy = Game.from_bytes(s.to_bytes())
	var result = s.exec_cmd(cmd)
	copy.exec_cmd(cmd)
	check("sparad linje kostar inga resurser eller platser", result is Dictionary and s.lines.size() == 2 and s.carriers.size() == B.CARRIER_MAX and s.store.is_empty() and s.checksum() == copy.checksum())
	var loaded = Game.from_bytes(s.to_bytes())
	var id: int = loaded.lines[-1].id
	var c = loaded.carriers[0]
	c.carry = {"stal": 12}
	check("ledig linje överlever omladdning och tar emot en bärare med last", loaded.line_members(id).is_empty() and loaded.assign_line(c.id, id) == null and loaded.line_members(id).size() == 1 and c.carry == {"stal": 12})
	check("skrotning frigör plats och lämnar tillbaka lasten", loaded.scrap_carrier(c.id) == null and loaded.store.stal == B.CARRIER_COST.stal + 12 and loaded.lines.size() == 2)
	check("återvunnet material kan bygga en ny bärare på den sparade linjen", loaded.buy_for_line(id) == null and loaded.carriers.size() == B.CARRIER_MAX and loaded.line_members(id).size() == 1 and loaded.next_carrier_id > id)

func _test_turn(s) -> void:
	var c = s.auto_truck(2)
	for i in 12:
		s._tick_carriers()
	check("returen börjar med en vändning på fri mark", c.has("turn") and c.state == "turning" and c.x > 43 and s._box_clear(Vector2(c.x, c.y), c.dir, -1))
	var saved = Game.from_bytes(s.to_bytes())
	var wall = s.world.add(Grid.make_drill(47, 47, 1, "metall"))
	for i in 20:
		s._tick_carriers()
	check("ett nybyggt hinder pausar vändningen", c.state == "blocked" and c.has("turn"))
	s.world.remove(wall.id)
	for i in 120:
		s._tick_carriers()
		if c.state == "go" and c.y < 44:
			break
	check("skåpet kör framåt mot lastningen när hindret försvinner", c.y < 44 and cos(c.dir) > 0.99 and s.car.dir == c.dir)
	for i in 60:
		saved._tick_carriers()
	check("sparning mitt i svängen återtar den utan att ändra rutten", not saved.auto_truck(2).has("turn") and cos(saved.car.dir) > 0.99 and saved.car.y < 44 and saved.lines.size() == 1)

func _truck_route_tests() -> void:
	print("skåplastbil på linje")
	var s = Demo.build("lastrutt")
	var route := [{"k": "load", "p": s.player, "c": Vector2i(38, 30), "items": [], "dir": PI},
		{"k": "go", "p": Vector2(42.4, 38), "dir": PI},
		{"k": "unload", "p": Vector2(42.4, 44.5), "c": Vector2i(38, 43), "items": ["stal"], "dir": PI}]
	var raw := {"op": "dispatch_truck", "a": [route, 0, PI], "vehicle": 2, "car": true, "pos": route[-1].p}
	var a = s.world.at(38, 30)
	var b = s.world.at(38, 43)
	a.inv = {"motor": 20, "stal": 1440}
	b.inv = {}
	var bag: Dictionary = s.store.duplicate()
	check("bara skåplastbilen kan själv köra rutten", Game.valid_cmd(raw) and s.exec_cmd(dict_with(raw, "vehicle", 1)) != null and s.lines.is_empty())
	var other := route.duplicate(true)
	other[0].items = ["motor"]
	check("fel vara eller trasig riktning nekas före start", s.exec_cmd(dict_with(raw, "a", [other, 0, PI])) != null and not Game.valid_cmd(dict_with(raw, "a", [route, 0, NAN])) and s.lines.is_empty())
	s.player = route[-1].p
	s.car.y = s.player.y
	var spot: Vector2 = s.car_exit_spot(Vector2.RIGHT)
	var ok = s.exec_cmd(raw)
	check("rutt utan köp startar på plats med samma skåplastbil", ok == null and s.store == bag and s.auto_truck(2) != null and s.auto_truck(2).y == s.player.y and s.cars.size() == 2, ok)
	if ok != null:
		return
	s.leave_car(spot)
	_test_turn(Game.from_bytes(s.to_bytes()))
	var c = s.auto_truck(2)
	check("ingen dubbel förare eller skrotning av lastbilen", s.exec_cmd(raw) != null and s.toggle_car(2) != null and s.scrap_carrier(c.id) != null and s.carriers.size() == 1)
	for i in 100 + Game.Freight.TURN_TICKS:
		s._tick_carriers()
		if Game.carrier_load(c) > 0:
			break
	check("24 buntar av rätt vara och övrigt kvar på ursprungslagret", c.carry == {"stal": 480} and a.inv == {"motor": 20, "stal": 960} and s.vehicle_bed(2).inv.is_empty(), [c, a.inv])
	var copy = Game.from_bytes(s.to_bytes())
	var stop := {"op": "park_truck", "a": [c.id], "pos": s.player, "car": false}
	check("en annan förare kan inte parkera skåpet", Game.valid_cmd(stop) and copy.exec_cmd(dict_with(stop, "garage", "Gäst")) != null)
	check("parkering lämnar linje och gods i samma fordon", copy.exec_cmd(stop) == null and copy.vehicle_bed(2).inv == {"stal": 480} and copy.carriers.is_empty() and copy.lines.size() == 1 and copy.store == bag)
	copy.player = Vector2(c.x, c.y)
	check("föraren kan ta över och starta samma linje igen", copy.toggle_car(2) == null and copy.dispatch_truck([], c.line, PI) == null and copy.lines.size() == 1 and copy.auto_truck(2).carry == {"stal": 480})
	copy = Game.from_bytes(s.to_bytes())
	# Två leveranser omfattar nu tre vändningar sedan första lastningen.
	ticks(s, 300 + 3 * Game.Freight.TURN_TICKS)
	ticks(copy, 300 + 3 * Game.Freight.TURN_TICKS)
	check("flera fulla vändor efter sparning utan dubblerad last", s.checksum() == copy.checksum() and b.inv.get("stal", 0) >= 960 and int(a.inv.get("stal", 0)) + int(b.inv.get("stal", 0)) + Game.carrier_load(c) == 1440, [a.inv, b.inv, c])
	var host = Demo.build("lastrutt")
	host.beds[Game.bed_key("Ada", 2)] = {"box": true, "inv": {}}
	var guest = Game.from_bytes(host.to_bytes())
	guest.garage = "Ada"
	guest.player = raw.pos
	guest.car.y = raw.pos.y
	var send := dict_with(raw, "garage", "Ada")
	send.from = 7
	var host_y: float = host.car.y
	check("gästens bil sätts på linjen även hos värden", host.exec_cmd(send) == null and guest.exec_cmd(send) == null and host.auto_truck(2) == null and guest.auto_truck(2) != null)
	guest.leave_car(spot)
	for sim in [host, guest]:
		var wall = sim.world.add(Grid.make_drill(42, 37, 1, "metall"))
		for i in 55 + Game.Freight.TURN_TICKS:
			sim._tick_carriers()
		check("lastbilen stannar för en ny byggnad", sim.carriers[0].state == "blocked" and sim.carriers[0].y > 40.0)
		sim.world.remove(wall.id)
		sim.set_terminal(38, 30, "stal", 0, 1000)
		sim.set_terminal(38, 43, "stal", 400, 0)
		for i in 200 + Game.Freight.TURN_TICKS:
			sim._tick_carriers()
	check("skåpet följer terminalens mål och reserv när vägen öppnas", guest.world.at(38, 43).inv.get("stal", 0) == 400 and guest.world.at(38, 30).inv.stal == 1040, guest.carriers[0])
	check("båda följer samma lastbil utan att flytta värdens egen", host.checksum() == guest.checksum() and host.car.y == host_y and guest.car.y != host_y + 13.0 and guest.car.y == guest.carriers[0].y)
	var park := dict_with(stop, "garage", "Ada")
	park.from = 7
	check("ägaren parkerar i båda kopiorna", host.exec_cmd(park) == null and guest.exec_cmd(park) == null and host.checksum() == guest.checksum() and guest.auto_truck(2) == null)
	var builder = Demo.build("lastrutt")
	builder.robots = [{"id": 33, "x": 40.0, "y": 35.0, "chore": "", "state": "idle", "carry": {"plat": 2}, "prog": 0},
		{"id": 34, "x": 40.0, "y": 36.0, "chore": "", "state": "idle", "carry": {}, "prog": 0}]
	var r: Dictionary = builder.robots[0]
	builder.sites = [{"t": {"kind": "drill"}, "by": 0, "id": 1, "x": 38, "y": 37, "w": 2, "h": 2, "rot": 0}]
	builder.world.at(38, 30).inv = {"plat": 3, "trad": 1}
	builder.world.at(38, 43).inv = {"trad": 2}
	builder.tick_n = 7
	builder._tick_builder(r, 0.1, 1)
	check("lärlingens brist drar av egen last och båda lagren", r.state == "nomat" and r.shortage.items == {"plat": 3, "trad": 1} and r.shortage.x == 38, r)
	builder.sites[0].by = 34
	builder._tick_builder(r, 0.1, 1)
	check("upptagen byggplats ger inget falsklarm", r.state == "occupied" and not Game.robot_stuck(r) and not r.has("shortage"), r)
	builder.sites[0].by = 0
	builder.world.at(38, 30).inv = {"plat": 6, "trad": 2}
	builder._tick_robots()
	check("lärlingen går och hämtar materialet när det finns", r.state == "fetch" and not r.has("shortage"), r)

func dict_with(d: Dictionary, key: String, value) -> Dictionary:
	var result := d.duplicate()
	result[key] = value
	return result

func _haul_range_tests() -> void:
	print("räckvidd för lagerbehov")
	var test = Game.new_game()
	var dest := test.world.add(Grid.make_sink(-45, 20, 0, "depot")) as Dictionary
	dest.inv = {}
	dest.want = {"plat":12}
	var left := test.world.add(Grid.make_sink(-47, 20, 0, "depot")) as Dictionary
	left.inv = {"plat":8}
	var right := test.world.add(Grid.make_sink(-43, 20, 0, "depot")) as Dictionary
	right.inv = {"plat":10}
	var mid := {"x":-44.5, "y":20.5}
	var first = test._find_haul(mid)
	check("vid lika avstånd väljer lärlingen första lagret", first != null and first.from == Vector2i(-47,20))
	mid.retry_pickup = {left.id: test.tick_n + 1}
	var other = test._find_haul(mid)
	check("lärlingen går vidare till nästa tillgängliga lager", other != null and other.from == Vector2i(-43,20))
	right.inv.clear()
	check("ändrat saldo syns vid nästa sökning i samma steg", test._find_haul(mid) == null)

	var Hud = load("res://scripts/hud.gd")
	var s = Game.new_game()
	var target := Grid.make_sink(-70, 5, 0, "depot")
	target.inv = {}
	target.want = {"plat":20}
	var near := Grid.make_sink(-34, 53, 0, "depot")
	near.inv = {"plat":21}
	near.want = {"plat":20}
	var far := Grid.make_sink(-9, 5, 0, "depot")
	far.inv = {"plat":60}
	for d in [target, near, far]:
		s.world.add(d)
	check("varurutan räknar bara ledigt överskott inom räckvidd", s.nearby_surplus(target)=={"plat":1})
	var here := {"x":-34.5,"y":53.5}
	var job = s._find_haul(here)
	check("36 på bredden och 48 på höjden ger precis 60 och tillåter ett överskott på en", job != null and job.from==Vector2i(-34,53) and job.n==1 and s.haul_status(target,"plat").why=="noidle")
	check("lärlingens egen väg till hämtningen har också en gräns", s._find_haul({"x":-120,"y":40})==null)
	s.robots.append({"haul":{"from":Vector2i(-34,53),"it":"plat","n":1,"got":false}})
	check("en redan reserverad vara räknas inte två gånger", s.nearby_surplus(target).is_empty())
	s.robots.clear()
	near.inv.plat = 20
	var state: Dictionary = s.haul_status(target,"plat")
	check("61 rutor är utanför, överskottets avstånd förklarar stoppet", state.why=="far" and Hud.haul_status_text(state).contains("61") and s._find_haul(here)==null)
	far.want = {"plat":60}
	check("lager som själva behöver allt räknas inte som källa", s.haul_status(target,"plat").why=="nosource")
	var hub := Grid.make_sink(-11, 5, 0, "depot")
	hub.w = 2
	hub.h = 2
	hub.inv = {"plat":2}
	s.world.add(hub)
	check("centrallagrets mitt är inom ringen", Grid.storage_center(hub)==Vector2(-10,6) and s._find_haul(here)!=null)
	var yard = Demo.build("behov")
	var main = yard.world.at(41, 29)
	var nearby: Dictionary = yard.nearby_surplus(main)
	check("demot visar kristall innanför cirkeln och litium utanför", nearby.get("kristall") == 40 and not nearby.has("litium") and ceili(yard.haul_status(main,"litium").get("distance",0)) == 61)
	ticks(yard, 90 * B.TPS)
	check("i demot levererar lärlingen ramar medan litium står kvar", main.inv.get("ram") == 40 and main.inv.get("litium", 0) == 0)
	var late = Game.new_game()
	late.order_idx = 6
	check("huvudordern hjälper till att hitta kolet", Hud.order_guide(late,late.current_order()).contains("kol"))
	late.unlocks.append("kol")
	late.research_done.append("tryck")
	check("nästa ledtråd visar kristall", Hud.order_guide(late,late.current_order()).contains("kristall"))
	late.order_idx = 7
	check("lastningen vägleder till första saknade varan", Hud.order_guide(late,late.current_order()).contains("norr"))
	late.payload["is"] = [late.tick_n]
	check("när isen kommit är det skotten som behövs", Hud.order_guide(late,late.current_order()).contains("skott"))

func _haul_status_tests() -> void:
	print("vem levererar till lagret")
	var Hud = load("res://scripts/hud.gd")
	var s = Demo.build("lagernat")
	var dst = null
	var it := ""
	for d in s.depots():
		for w in d.get("want", {}):
			if s.haul_short(d, w) > 0 and dst == null:
				dst = d
				it = w
	check("demot har ett lager som saknar något det önskar sig", dst != null, s.depots().map(func(d): return d.get("want", {})))
	if dst == null:
		return
	var hs: Dictionary = s.haul_status(dst, it)
	check("läget är antingen att någon är på väg eller en orsak till att ingen kommer", (int(hs.coming) > 0 and hs.why == "") or hs.why in ["wait", "noidle", "nosource"], hs)
	var seen := false
	for i in 600:
		s.tick()
		if int(s.haul_status(dst, it).coming) > 0:
			seen = true
			break
	hs = s.haul_status(dst, it)
	check("när en ledig lärling tar flytten syns den och mängden", seen and int(hs.amount) > 0 and Hud.haul_status_text(hs).contains("på väg hit med %d" % int(hs.amount)), hs)
	dst.want[it] = 0
	check("ett uppfyllt önskemål säger ingenting", s.haul_status({"x": -99, "y": -99, "inv": {it: 5}, "want": {it: 5}}, it).why == "ok")
	for r in s.robots:
		r["haul"] = null
		r.chore = "x"
	dst.want[it] = B.LAGER_CAP
	check("har alla lärlingar en syssla står det varför ingen kommer", s.haul_status(dst, it).why in ["noidle", "nosource", "full"] and Hud.haul_status_text(s.haul_status(dst, it)).begins_with("[color=#ffb347]Ingen levererar"), s.haul_status(dst, it))

## Andreas 2026-12-11: odlingen gick inte att skala med bara tolv lärlingar. Skördaren sköter bäddarna runt sig.
func _skordare_tests() -> void:
	print("skördaren")
	var s0 = Demo.floor_phase()
	check("skördaren är låst tills den forskats fram, och forskningen kommer efter odlingen", not s0.tool_unlocked({"kind": "vatska", "vt": "skordare"})
		and B.RESEARCH.any(func(r): return r.id == "skordare" and r.needs == "odling"))
	var s = Demo.build("skordare")
	var hv = s.world.at(44, 34)
	var b1 = s.world.at(40, 33)
	var b2 = s.world.at(47, 33)
	var lg = s.world.at(44, 36)
	check("demot har skördare, två bäddar och ett lager", hv != null and hv.get("vt") == "skordare" and b1 != null and b2 != null and lg != null and s.harvester_beds(hv).size() == 2, hv)
	if hv == null or b1 == null or b2 == null or lg == null:
		return
	var s2 = Game.from_bytes(s.to_bytes())
	ticks(s, 400)
	check("den skördar de mogna träden i båda bäddarna", Game.bed_ripe(b1) == 0 and Game.bed_ripe(b2) == 0, [b1.plots, b2.plots, hv])
	check("barken hamnar i lagret intill: tre per träd", int(lg.inv.get("savbark", 0)) + int(hv.out.get("savbark", 0)) == 5 * B.BARK_YIELD and int(lg.inv.get("savbark", 0)) >= 12, [lg.inv, hv.out])
	check("och den planterar skott i de tomma platserna", Game.bed_empty(b1) == 0 and Game.bed_empty(b2) == 0 and int(hv.buf.get("savskott", 0)) == 1, [b1.plots, b2.plots, hv.buf])
	ticks(s, 100)
	check("utan mogna träd och utan tomma platser väntar den", hv.st == "wait", hv.st)
	check("ett band tar skott till den, men inte annat", s.world.offer(s, 44, 34, "savskott", 0) and not s.world.offer(s, 44, 34, "metall", 0) and int(hv.buf.get("savskott", 0)) == 2)
	# full korg: utan lager intill står den när barken inte får plats
	var hv2 = s2.world.at(44, 34)
	s2.remove_at("floor", 44, 36, false)
	for b in s2.odlingar():
		b.plots = [B.GROW_TICKS, B.GROW_TICKS, B.GROW_TICKS, B.GROW_TICKS]
	ticks(s2, 600)
	check("utan lager eller band fylls korgen och sedan står den", int(hv2.out.get("savbark", 0)) == B.HARVEST_OUT and hv2.st == "full", [hv2.out, hv2.st])
	check("det som är kvar i bäddarna står orört", s2.odlingar().reduce(func(a, b): return a + Game.bed_ripe(b), 0) == 4, s2.odlingar().map(func(b): return b.plots))
	# utan el gör den ingenting
	var s3 = Demo.build("skordare")
	s3.remove_at("floor", 44, 30, false)
	ticks(s3, 200)
	check("utan el står den still", s3.world.at(44, 34).st == "nopower" and Game.bed_ripe(s3.world.at(40, 33)) == 3, s3.world.at(44, 34))
	var back = Game.from_bytes(s.to_bytes())
	ticks(s, 100)
	ticks(back, 100)
	check("spelet går likadant vidare efter en laddning", back.checksum() == s.checksum())
	var Hud = load("res://scripts/hud.gd")
	check("skördarens knapp väljer skördaren, rörknappen öppnar menyn", not Hud.tool_opens_menu({"kind": "vatska", "vt": "skordare"}) and Hud.tool_opens_menu({"kind": "vatska", "vt": "ror"}) and not Hud.tool_opens_menu({"kind": "belt"}))
	check("verktygstexten säger vad den gör", Hud.fluid_about("skordare").contains("inom 4 rutor"), Hud.fluid_about("skordare"))

## Andreas 2026-12-11: lärlingar stod och väntade vid ett fullt lager fast det fanns lager med plats bredvid.
func _lager_filter_tests() -> void:
	print("lärlingarnas avlämningsfilter")
	var s = Game.new_game()
	s.phase = "floor"
	s.unlocks.append_array(["lager", "robot", "barare"])
	s.store = {"plat":20, "motor":4, "trad":20, "kristall":3}
	s.buy_robot(13, 17)
	var r: Dictionary = s.robots[0]
	var a = s.world.add(Grid.make_sink(15, 17, 0, "depot"))
	var b = s.world.add(Grid.make_sink(21, 16, 0, "depot"))
	a.inv = {"kristall":2, "kretskort":3}
	s.set_terminal(a.x, a.y, "kristall", 60, 0)
	var cmd := {"op":"lager_filter", "a":[15,17,"kretskort"], "pos":Vector2.ZERO, "car":false}
	check("lager utan filter accepterar allt, oavsett terminal", s.accepts_drop(a,"kretskort") and s.accepts_drop(a,"kristall"))
	check("giltigt nätkommando och separat filter", Game.valid_cmd(cmd) and s.exec_cmd(cmd) == null and a.terminal.item == "kristall" and a.inv.kristall == 2)
	cmd.a[2] = "skrot"
	check("fel filter eller mål nekas", not Game.valid_cmd(cmd) and s.lager_filter(15,17,"skrot") != null and s.lager_filter(18,18,"off") != null and a.drop_filter == "kretskort")
	s.player = Vector2(15,18)
	check("handlastning och band får lämna kristall", s.lager_put(15,17,"kristall",1) == null and s.world.offer(s,15,17,"kristall",1) and a.inv.kristall == 4)
	r.carry = {"kristall":7,"kretskort":4}
	s.lager_filter(21,16,"off")
	ticks(s,200)
	check("även andra varan i famnen kan lämnas medan resten väntar", a.inv == {"kristall":4,"kretskort":7} and r.carry == {"kristall":7} and r.state == "filtered" and Game.robot_stuck(r), r)
	var copy = Game.from_bytes(s.to_bytes())
	check("båda filter sparas och ingår i synkroniseringen", s.checksum() == copy.checksum() and copy.world.at(15,17).drop_filter == "kretskort" and copy.world.at(21,16).drop_filter == "off")
	s.lager_filter(21,16,"kristall")
	ticks(s,300)
	check("rätt lager får lasten när filtret ändras", b.inv.get("kristall") == 7 and a.inv.kristall == 4 and r.carry.is_empty(),r)
	s.lager_want(a.x,a.y,"kristall",10)
	ticks(s,60)
	check("filtrerat behov visar orsaken och är tillgängligt för fordon", s.haul_status(a,"kristall").why == "filtered" and r.get("haul") == null and s.haul_short(a,"kristall") == 6)
	s.lager_filter(a.x,a.y,"")
	for i in 200:
		s.tick()
		if r.carry.get("kristall",0) > 0:
			break
	check("återställt filter ger en hämtning", not a.has("drop_filter") and r.carry.get("kristall") == 6)
	s.lager_filter(a.x,a.y,"kretskort")
	check("byte under leverans frigör bokningen direkt", s.haul_incoming(a,"kristall") == 0 and s.haul_short(a,"kristall") == 6)
	ticks(s,300)
	check("lasten återlämnas utan svinn", r.carry.is_empty() and b.inv.kristall == 7 and a.inv.kristall == 4)
	s.teach_robot(r.id,[{"k":"feed","c":Vector2i(15,17),"p":Vector2(15.5,18.5)}])
	r.carry = {"kristall":2}
	ticks(s,230)
	check("även en visad syssla väljer ett tillåtet lager i närheten", b.inv.kristall == 9 and a.inv.kristall == 4 and r.carry.is_empty())
	s.lager_filter(b.x,b.y,"off")
	r.carry = {"kristall":1}
	ticks(s,35)
	check("en visad syssla väntar med varan kvar om inget lager tar emot den", r.state == "filtered" and r.carry == {"kristall":1})

func _overflow_tests() -> void:
	print("fullt lager: lärlingen går till ett annat")
	var s = Demo.build("odling")
	var lg = s.world.at(45, 37)
	var r: Dictionary = s.robots[0]
	lg.inv = {"savbark": B.LAGER_CAP}
	r.carry = {"savbark": 6}
	r.step = 1
	ticks(s, 200)
	check("utan annat lager väntar den vid det fulla", r.state in ["wait", "feed"] and int(r.step) == 1 and Game.carried(r) == 6, r)
	s.store = {"plat": 400, "trad": 300}
	check("ett andra lager byggs en bit bort", s.build("floor", {"kind": "lager"}, 50, 38, 0, false) == null)
	ticks(s, 300)
	var l2 = s.world.at(50, 38)
	check("med ett lager med plats i närheten lastar den av där i stället", int(l2.inv.get("savbark", 0)) >= 6 and int(lg.inv.get("savbark", 0)) == B.LAGER_CAP, [l2.inv, r])
	check("och sedan går sysslan vidare", int(r.step) % 2 == 0 or r.state != "wait", r)
