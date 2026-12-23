extends SceneTree
## Mäter verklig tid mellan bilder, inklusive rendrering. Körs enbart i en separat demovärld.
## Med --demo=skapbil --travel går och kör man samma sträcka i ×1 och ×4.
## Med --demo=skapbil --speed kontrolleras förflyttning i ×1, ×2 och ×4 samt paus.
## Lägg till --active för 160 motorlinjer med el, in- och utmatning i ×4.
## Lägg till --coverage för att även söka efter luckor i landskapet under färd.
## Med --demo=lagarbete --large arbetar 24 lärlingar i bild i ×4 i den stora fabriken.
## godot --disable-vsync --resolution 1600x900 -s res://tests/frame_times.gd -- --demo=fel --lang=sv --mute --tid=0.3 --prof

const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Scenery = preload("res://scripts/scenery.gd")
var game
var gaps := 0

## Samma körfält varje gång. Bara styrningen är skriptad. Vanlig
## kollision, minikarta, terränginläsning och kameraföljning är på.
class TravelGame extends "res://scripts/main.gd":
	var travel := false

	func _move_dir() -> Vector2:
		return Vector2.DOWN if travel and not s.in_car else Vector2.ZERO

	func _car_input() -> Vector2:
		return Vector2.DOWN if travel else Vector2.ZERO

const START := Vector2(-193, 72)
var motor_lines: Array[Dictionary] = []

func _start_travel(no: int) -> void:
	var s = game.s
	s.in_car = false
	# Parkera utanför provsträckan, så att bilen inte blockerar skåplastbilen.
	s.cars[0].x = 46.5
	s.cars[0].y = 36.0
	s.cars[1].x = 42.4
	s.cars[1].y = 31.5
	s.player = START
	if no > 0:
		s.car_no = no
		s.car.x = START.x
		s.car.y = START.y
		s.car.dir = PI
		s.car.v = 0.0
		s.car.steer = 0.0
		var err = s.toggle_car(no)
		assert(err == null)

## En verklig sekund i 60 bilder. I ×4 växlar bildtiden mellan 8 och 25 ms
## under andra halvsekunden. Kameran ska följa lika jämnt på raksträckan.
func _speed_trial() -> void:
	var s = game.s
	var ok := true
	game.hud.close_window()
	game.stop_watch()
	game.set_process(false)
	for no in [0, 1, 2]:
		for rate in [1, 2, 4]:
			game.set_speed(rate)
			_start_travel(no)
			game.focus = game._player_pos()
			var top := float(s.fx("speed", B.PLAYER_SPEED))
			if no > 0:
				top = B.BOX_SPEED if no == 2 else float(s.fx("car_speed", B.CAR_SPEED))
				s.car.v = top
			game.travel = true
			var start_ms: float = s.play_ms
			var start_phase: float = game.walk_phase
			var steady := 0.0
			var wobble := 0.0
			for i in 60:
				var dt := 1.0 / 60.0
				if rate == 4 and i >= 30:
					dt *= 0.5 if i % 2 == 0 else 1.5
				game._process(dt)
				if rate == 4:
					var gap: float = game.focus.distance_to(game._player_pos())
					if i == 29:
						steady = gap
					elif i >= 30:
						wobble = maxf(wobble, absf(gap - steady))
				if i % 10 == 0:
					await process_frame
			var moved: float = s.player.y - START.y
			var expected: float = top * rate
			var lag: float = game.focus.distance_to(game._player_pos())
			print("%s ×%d  %.2f av %.2f rutor, kamera %.2f bakom" % [
				["Till fots", "Bil", "Skåplastbil"][no], rate, moved, expected, lag])
			ok = ok and absf(moved - expected) < 0.01 and lag < 1.6
			if rate == 4:
				print("  Avvikelse vid ojämn bildtid %.5f rutor" % wobble)
				ok = ok and wobble < 0.001
			ok = ok and absf(s.play_ms - start_ms - 1000) < 0.1
			if no == 0:
				ok = ok and absf(game.walk_phase - start_phase - 10.5 * rate) < 0.01
			var at: Vector2 = s.player
			var phase: float = game.walk_phase
			game.toggle_pause()
			game._process(0.1)
			ok = ok and s.player == at and game.walk_phase == phase
			game.travel = false
	print("FARTPROV ", "OK" if ok else "FEL")
	quit(0 if ok else 1)

func _travel() -> void:
	var active: bool = game.args.has("active")
	_add_load(0, 20 if active else 24, false, true)
	for rate in ([4] if active else [1, 4]):
		game.set_speed(rate)
		for no in [0, 1, 2]:
			_start_travel(no)
			var mode: String = ["walk", "pickup", "truck"][no]
			await _measure("%s%s_x%d" % [mode, "active" if active else "5k", rate], 1.15 if no != 2 else 1.9)
			if active:
				assert(motor_lines.size() == 160 and motor_lines.all(func(e): return e.flow.status == "work"))
			assert(game.speed == rate and game.hud.mini_panel.is_visible_in_tree())

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var demos := ["fel", "rorbro", "sortering", "insyn", "lagarbete", "produktion", "utpost", "transport", "expedition", "arbetslag", "central", "skapbil", "lastrutt", "tio", "sond"]
	if not demos.any(func(name): return args.has("--demo=" + name)):
		push_error("Välj demo med --demo=" + " | ".join(demos))
		quit(2)
		return
	for a in args:
		if a.get_slice("=", 0) not in ["--demo", "--lang", "--mute", "--tid", "--prof", "--samples", "--capture", "--large", "--tools", "--travel", "--active", "--speed", "--coverage"]:
			quit(2)
			return
	var travel := args.has("--demo=skapbil") and (args.has("--travel") or args.has("--speed"))
	if (args.has("--active") or args.has("--travel") or args.has("--speed")) and not travel:
		push_error("Använd --demo=skapbil --travel för körprovet.")
		quit(2)
		return
	game = TravelGame.new() if travel else load("res://scripts/main.gd").new()
	root.add_child(game)
	assert(not game.saving)
	if args.has("--speed"):
		await _speed_trial()
		return
	if travel:
		await _travel()
	elif args.has("--demo=insyn"):
		game.hud.toggle_compact()
		await _measure("inside", 1.18)
		assert(game.insyn.size() == 2 and game.insyn[game.s.world.at(38, 19).id].meter.steps == 0)
		game.s.build("floor", {"kind": "belt"}, 37, 22, 0, false)
		await _measure("restarted", 1.18)
		assert(game.insyn[game.s.world.at(38, 19).id].meter.steps > 0)
	elif args.has("--demo=sond"):
		game.hud.order_open = true
		await _measure("probes", 1.75)
		game.hud.step_button.pressed.emit()
		assert(game.hud.book_visible() and game.hud.probe_plan.edit.visible)
		await _measure("plan_probes", 1.75, true)
		game.hud.probe_plan.edit.pressed.emit()
		assert(game.view == "bench" and game.s.bench.editing == "m3")
		await _measure("servo", 1.05)
		game.toggle_bench(true)
		_add_load(0, 24)
		game.hud.show_book(true, "sondmodul")
		game.set_speed(4)
		await _measure("probes5k_x4", 2.45)
	elif args.has("--demo=lastrutt"):
		game.hud.toggle_compact()
		game.act("truck_load", [38, 30, "stal", 20])
		for i in 200:
			game.s.drive_car(1.0, 0.0, 1.0 / 60)
			game._route_sample()
			if game.s.player.y >= 44.25:
				break
		game.act("truck_unload", [38, 43, "stal", 0])
		game.dispatch_truck()
		assert(game.s.auto_truck(2) != null and not game.s.in_car)
		await _measure("truck_line", 1.4)
		_add_load(0, 24)
		game.set_speed(4)
		game.hud.show_lines(1)
		game.hud.line_page.select_stop(0)
		await _measure("truck_line5k_x4", 2.45)
		assert(game.s.world.at(38, 43).inv.get("stal", 0) > 20)
	elif args.has("--demo=skapbil"):
		game.hud.toggle_compact()
		await _measure("cargo", 0.92)
		await _measure("drive", 0.96)
		_add_load(0, 24)
		game.s.car.x = game.s.player.x
		game.s.car.y = game.s.player.y
		game.hud.show_map(true)
		await _measure("fleet5k", 2.45)
		if args.has("--large"):
			for rate in [1, 4]:
				game.set_speed(rate)
				if rate == 4:
					game.hud.show_map(true)
					await _measure("fleet5k_x4", 2.45, true)
					assert(game.hud.map_visible())
				game.hud.show_power_map()
				await _measure("power_map5k_x%d" % rate, 2.45, true)
				assert(game.hud.map_panel.power.is_visible_in_tree())
				game.hud.show_power(true)
				await _measure("power5k_x%d" % rate, 2.45, true)
				assert(game.hud.power_panel.is_visible_in_tree())
				game.hud.close_window()
	elif args.has("--demo=central"):
		game.hud.toggle_compact()
		game.selected_id = game.s.world.at(41, 29).id
		game.hud.refresh_context()
		await _measure("warehouse", 0.96)
		game.hud.show_map(true)
		await _measure("hubs", 1.05)
		_add_load(0, 24)
		await _measure("hubs5k", 2.45)
	elif args.has("--demo=arbetslag"):
		game.hud.toggle_compact()
		assert(game.s.robots.size() == 24 and game.s.robots.all(func(r): return r.chore != ""))
		await _measure("garage", 1.05)
		game.hud.show_map(true)
		await _measure("fleet", 1.05)
		game.hud.show_robots(true)
		await _measure("roster", 1.05)
		_add_load(0, 24)
		await _measure("workers5k", 2.45)
		game.hud.show_map(true)
		await _measure("map5k", 2.45)
	elif args.has("--demo=tio"):
		if game.s.flight == null:
			game.s.tick()
		game.hud.show_expedition(true)
		await _measure("descent", 0.94)
		for i in 90:
			game.s._tick_flight()
		assert(game.s.flight != null and not game.s.flight.finished())
		await _measure("moon", 0.94)
		_add_load(0, 24)
		await _measure("build5k", 2.45)
		game.hud.close_window()
		await _measure("hidden5k", 2.45)
	elif args.has("--demo=expedition"):
		game.hud.toggle_compact()
		game.hud.show_expedition(true)
		var page = game.hud.expedition_panel
		assert(page.action.visible and game.s.waiting_for() == "kraftmodul")
		await _measure("manifest", 0.94)
		page.location.pressed.emit()
		await _measure("lander", 1.3)
		game.stop_watch()
		game.s.build("floor", {"kind": "belt"}, 38, 30, 1)
		for i in 24 * 20:
			game.s.tick()
		assert(game.s.waiting_for().is_empty())
		_add_load(0, 24)
		game.hud.show_expedition(true)
		await _measure("loading5k", 2.45)
	elif args.has("--demo=transport") and args.has("--large"):
		# Samma 5 000-delars fabrik och samma linje vid alla tre farterna.
		# Sex bärare rör sig samtidigt, transportfönstret förblir öppet.
		game.hud.toggle_compact()
		while game.s.carriers.size() < B.CARRIER_MAX:
			var err = game.s.buy_for_line(2)
			if err != null:
				push_error(str(err))
				quit(1)
				return
		_add_load(0, 24)
		game.hud.show_lines(2)
		for rate in [1, 2, 4]:
			game.set_speed(rate)
			await _measure("carriers6_5k_x%d" % rate, 2.45, true)
			assert(game.speed == rate and game.hud.line_page.is_visible_in_tree() and game.s.carriers.size() == B.CARRIER_MAX)
		game.hud.close_window()
	elif args.has("--demo=transport"):
		game.hud.toggle_compact()
		await _measure("freight", 1.88)
		game.hud.show_lines(1)
		game.hud.line_page.select_stop(1)
		assert(game.hud.line_page.stops.size() == 4)
		await _measure("terminals", 1.88)
		game.hud.show_lines(2)
		assert(game.hud.line_page.vehicles.size() == 2)
		_add_load(0, 24)
		await _measure("lines5k", 2.45)
	elif args.has("--demo=utpost"):
		game.hud.toggle_compact()
		await _measure("outpost", 1.36)
		game.selected_id = game.s.world.at(-502, -162).id
		game.hud.toggle_flow()
		assert(game.hud.routing.graph.branches.size() == 2)
		await _measure("batteries", game.zoom_target)
		game.hud.end_flow()
	elif args.has("--demo=produktion"):
		assert(game.hud.production_panel.visible)
		await _measure("production", 1.10)
		_add_load(0, 24)
		game.hud.show_production(true)
		game.hud.production_panel._periods[1].pressed.emit()
		assert(game.hud.production_panel.visible and game.hud.production_panel.period == 300)
		await _measure("production5k", 2.45)
	elif args.has("--demo=lagarbete"):
		game.hud.toggle_compact()
		await _measure("team", 0.82)
		var large := args.has("--large")
		game.s.store = {"plat": 300, "motor": 60, "trad": 300}
		if large:
			game.s.player = Vector2(24.5, 17.5)
		for i in (21 if large else 9):
			assert(game.s.buy_robot(21 + i % 3, 16 + i / 3) == null)
			assert(game.s.assign_chore(i + 4, "s1") == null)
		_add_load(0, 24)
		if large:
			# Behåll kameran vid malmfältet i stället för att flytta till lastslingorna.
			game.s.player = Vector2(25.5, 15.5)
			game.set_speed(4)
			await _measure("team24_5k_x4", 1.24)
			assert(game.robot_nodes.values().filter(func(n): return n.visible).size() == 24)
		else:
			await _measure("team12", 2.45)
	elif args.has("--demo=sortering"):
		game.selected_id = game.s.world.at(24, 35).id
		game.hud.toggle_compact()
		await _measure("sorting", 0.56)
		game.selected_id = -1
		_add_load(0, 8, true)
		await _measure("junctions", 2.45)
	elif args.has("--large"):
		_add_load(0, 24)
		await _measure("5k", 2.45)
		_add_load(24, 48)
		await _measure("10k", 2.45)
	elif args.has("--tools"):
		game.selected_id = game.s.world.entities.filter(func(e): return e.kind == "instance").front().id
		game.hud.toggle_flow()
		await _measure("flow", game.zoom_target)
		game.hud.end_flow()
		game.hud.toggle_compact()
		game.set_tool({"kind": "belt"})
		await _measure("plan", 1.10)
		game.cancel_pointer()
	else:
		await _measure("demo", 1.10)
		await _measure("panels", 1.10)
		_add_load()
		await _measure("dense", 2.45)
	game.queue_free()
	game = null
	for i in 4:
		await process_frame
	quit(1 if gaps > 0 else 0)

func _supply(factory: Dictionary) -> void:
	motor_lines.append(factory)
	var world = game.s.world
	for p in Grid.instance_ports(factory, game.s):
		var d := Vector2i(Grid.DX[p.outward], Grid.DY[p.outward])
		var cell := Vector2i(p.ax, p.ay) + d
		var rot: int = Grid.opposite(p.outward) if p.dir == "in" else p.outward
		world.add(Grid.make_belt(cell.x, cell.y, rot))
		var depot := Grid.make_sink(cell.x + d.x, cell.y + d.y, rot, "depot")
		depot.inv = {}
		if p.dir == "in":
			Grid.inv_add(depot, p.item, 400)
		world.add(depot)
	var power := Grid.make_power("kolkraft", factory.x + 7, factory.y)
	power.fuel = 40
	world.add(power)

## I standardtestet används 64 block med var sin container, två strömlösa borrar och en sluten slinga med 24 band.
## Avsiktligt tätare än ett normalt bygge. Förändrar bara provets tillfälliga värld.
func _add_load(start := 0, end := 8, junctions := false, road := false) -> void:
	var world = game.s.world
	var active: bool = road and game.args.has("active")
	var src: Dictionary = world.entities.filter(func(e): return e.kind == "instance").front()
	for j in range(start, end):
		for i in 8:
			var x := -247 + i * 13 - (j / 24) * 104
			if road and i >= 4:
				x += 6 if active else 4
			var y := 62 + (j % 24) * (8 if active else 6)
			var factory := src.duplicate(true)
			factory.x = x
			factory.y = y
			factory.flow = Grid.empty_flow()
			world.add(factory)
			if active:
				_supply(factory)
				y += 2
			else:
				for offset in [6, 9]:
					world.add(Grid.make_drill(x + offset, y, 1, "metall"))
			for k in 12:
				var a := Grid.make_belt(x + k, y + 3, 2 if k == 11 else 1)
				var b := Grid.make_belt(x + k, y + 4, 0 if k == 0 else 3)
				if junctions and k == 5:
					# 64 slutna slingor. Delarens sidoutlopp saknar mottagare.
					a = Grid.make_sorter(x + k, y + 3, 1, "motor")
					b = Grid.make_splitter(x + k, y + 4, 3)
				if k % 2 == 0:
					a.item = "koppar"
					b.item = "plat"
				world.add(a)
				world.add(b)
	game.s.player = Vector2(-195, 86)

## Hela markrektangeln, även hörnen utanför en vriden kamerabild.
func _covered() -> bool:
	var r: Rect2 = game.world_view.view_rect.grow(-3.0)
	var first := Vector2i((r.position / Scenery.CHUNK).floor())
	var last := Vector2i((r.end / Scenery.CHUNK).floor())
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			if not game.scenery.chunks.has(Vector2i(x, y)) and game.scenery._in_range(x, y):
				return false
	return true

func _measure(scene: String, distance: float, keep_open := false) -> void:
	var panel := scene == "panels"
	var n := clampi(int(game.args.get("samples", 600)), 180, 850)
	game.zoom = distance
	game.zoom_target = distance
	game.yaw = 0.0
	game.yaw_target = 0.0
	game.focus = game._player_pos()
	if scene == "plan":
		game.start_plan(Vector2i(36, 18))
		game.args["hover"] = "40,17"
	for warm in 120:
		await process_frame
	var times := PackedFloat64Array()
	var calls := 0.0
	var start_cpu: float = game.proc_sum
	var start_sim: float = game.sim_sum
	var start_cut: int = game.sim_cut
	var start_tick: int = game.s.tick_n
	game._pf_sum.clear()
	game._pf_max.clear()
	var over := 0
	var last := Time.get_ticks_usec()
	var direction := 1.0
	var travel := game is TravelGame
	var coverage: bool = travel and game.args.has("coverage")
	var missed := 0
	var length := 76.0 if game.s.in_car else 48.0
	if travel:
		game.travel = true
	for frame in (2400 if travel else n):
		if scene == "cargo" and frame % 30 == 0:
			game.act("truck_unload" if frame % 60 == 0 else "truck_load", [38, 30, "motor", 20])
		if scene == "drive":
			# Växla mellan gas och back i den fria körfilen.
			if game.s.player.y >= 43.0:
				direction = -1.0
			elif game.s.player.y <= 31.0:
				direction = 1.0
			game.s.drive_car(direction, 0.0, 0.035)
		if panel and frame % 30 == 0:
			match (frame / 30) % 6:
				0: game.hud.show_bag(true)
				1: game.hud.show_book(true, "motor")
				2: game.hud.show_research(true)
				3: game.hud.show_help(true)
				4: game.hud.show_log(true)
				5: game.hud.close_window()
		if scene == "plan":
			game.args["hover"] = "%d,%d" % [38 + (frame / 6) % 7, 17 + (frame / 42) % 2]
		if travel:
			game.yaw_target = 0.48 * sin(TAU * (game.s.player.y - START.y) / length)
		elif not panel:
			game.yaw_target = 0.48 * sin(TAU * frame / float(n))
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		if now - last > 20000:
			over += 1
		last = now
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		if coverage and not _covered():
			missed += 1
		if travel and game.s.player.y >= START.y + length:
			break
	if travel:
		game.travel = false
		n = times.size()
		if coverage:
			print("Mark saknades i %d av %d bilder" % [missed, n])
			gaps += missed
		assert(absf(game.s.player.x - START.x) < 0.01 and game.s.player.y >= START.y + length)
	times.sort()
	if scene.begins_with("production"):
		assert(game.hud.production_panel.is_visible_in_tree() and game.hud.production_panel.report.elapsed > 0)
	var sum := 0.0
	for t in times:
		sum += t
	print("BENCH %s n=%d entities=%d alerts=%d fps=%.1f p50=%.2f p95=%.2f p99=%.2f worst=%.2f over20=%d calls=%.0f script=%.2f sim=%.2f cuts=%d ticks=%.1f/s" % [
		scene, n, game.s.world.entities.size(), game.s.troubles().size(), 1000 * n / sum,
		times[n / 2], times[ceili(0.95 * n) - 1], times[ceili(0.99 * n) - 1], times[-1], over, calls / n,
		(game.proc_sum - start_cpu) * 1000 / n, (game.sim_sum - start_sim) * 1000 / n, game.sim_cut - start_cut, (game.s.tick_n - start_tick) * 1000 / sum])
	for k in game._pf_sum:
		if game._pf_sum[k] > n * 60 or game._pf_max[k] > 3000:
			print("  %s avg=%.2f max=%.2f" % [k, game._pf_sum[k] / 1000.0 / n, game._pf_max[k] / 1000.0])
	if game.args.has("capture"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(game.args.capture + "-" + scene + ".png")
	if not keep_open:
		game.hud.close_window()
