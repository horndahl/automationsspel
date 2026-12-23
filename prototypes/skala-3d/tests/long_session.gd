extends "res://tests/frame_times.gd"
## Samma fabrik under hela passet. Kör med --demo=skapbil --rounds=10.
## Varje varv innehåller gång, flakbil och skåplastbil över samma mark.
## --truck-only upprepar bara körningen. Med --truck-zoom=1.86 syns även lagersaldon.
const GameState = preload("res://scripts/sim/game.gd")
const LENGTH := 74.0

class SessionGame extends TravelGame:
	var north := false
	var saves := 0
	var last_tick := -1
	var save_us := 0
	var work_us := 0

	func _move_dir() -> Vector2:
		return Vector2.UP if north and travel and not s.in_car else super._move_dir()

	func _save_async() -> void:
		var t := Time.get_ticks_usec()
		var old := save_thread
		super._save_async()
		save_us = Time.get_ticks_usec() - t
		if old != save_thread:
			saves += 1
			last_tick = s.tick_n

	func _process(dt: float) -> void:
		save_us = 0
		var t := Time.get_ticks_usec()
		super._process(dt)
		work_us = Time.get_ticks_usec() - t

var inputs := []
var outputs := []
var plants := []
var total := 0
var failed := false
var truck_zoom := 1.9

func _supply(factory: Dictionary) -> void:
	var world = game.s.world
	var start: int = world.entities.size()
	super._supply(factory)
	for e in world.entities.slice(start):
		if e.kind == "power":
			plants.append(e)
		elif e.kind == "sink":
			if e.inv.is_empty():
				outputs.append(e)
			else:
				inputs.append([e, e.inv.keys()[0]])

## Håll belastningen jämn även sedan ett helt lager tråd hade tagit slut.
func _service() -> int:
	for pair in inputs:
		pair[0].inv[pair[1]] = 400
	for plant in plants:
		plant.fuel = 40
	var n := 0
	for depot in outputs:
		n += depot.inv.get("motor", 0)
		depot.inv.clear()
	return n

func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	if not args.has("--demo=skapbil") or not args.all(func(a): return a == "--demo=skapbil" or a.get_slice("=", 0) in ["--rounds", "--lang", "--tid", "--mute", "--prof", "--truck-only", "--truck-zoom"]):
		push_error("Använd --demo=skapbil för långprovet.")
		quit(2)
		return
	var file := FileAccess.create_temp(FileAccess.WRITE, "skala-provet", "sav", true)
	if not file:
		quit(2)
		return
	var path := file.get_path_absolute()
	file.close()
	game = SessionGame.new()
	root.add_child(game)
	game.save_path = path
	game.args["active"] = true
	_add_load(0, 20, false, true)
	game.set_speed(4)
	var truck_only := args.has("--truck-only")
	truck_zoom = clampf(float(game.args.get("truck-zoom", truck_zoom)), 0.35, 3.6)
	_start_travel(2 if truck_only else 0)
	game.zoom = truck_zoom if truck_only else 1.15
	game.zoom_target = game.zoom
	game.focus = game._player_pos()
	for i in 180:
		await process_frame
	_service()
	# Ett ensamt lastbilsvarv tar mindre tid än första autosparningen.
	var rounds := clampi(int(game.args.get("rounds", 10)), 2 if truck_only else 1, 120)
	var first: int = game.s.tick_n
	print("START entities=", game.s.world.entities.size(), " lines=", motor_lines.size(), " outputs=", outputs.size(), " tick=", first)
	game.saving = true
	var begin := Time.get_ticks_usec()
	for lap in rounds:
		for mode in range(2 if truck_only else 0, 3):
			await _leg(lap + 1, mode)
			if failed:
				break
		if failed:
			break
	game.saving = false
	game._save_join()
	var copy = GameState.from_text(FileAccess.get_file_as_string(path))
	var valid: bool = copy != null and copy.tick_n == game.last_tick and copy.world.entities.size() == game.s.world.entities.size()
	if valid:
		for i in B.TPS:
			copy.tick()
		valid = copy.tick_n == game.last_tick + B.TPS
	print("END seconds=%.2f ticks=%d saves=%d reload=%s motors=%d gaps=%d" % [(Time.get_ticks_usec() - begin) * 0.000001, game.s.tick_n - first, game.saves, valid, total, gaps])
	var removed := DirAccess.remove_absolute(path) == OK
	game.queue_free()
	game = null
	for i in 4:
		await process_frame
	quit(1 if failed or not valid or not removed or gaps > 0 else 0)

func _leg(lap: int, mode: int) -> void:
	_start_travel(mode)
	game.north = false
	game.travel = true
	game.zoom_target = [1.15, 1.48, truck_zoom][mode]
	game._pf_max.clear()
	var passes: int = [4, 8, 6][mode]
	var times := PackedFloat64Array()
	var over := 0
	var heavy := 0
	var missed := 0
	var legs := 0
	var save_ms := 0.0
	var save_frame := 0.0
	var slow := []
	var tick0: int = game.s.tick_n
	var cut0: int = game.sim_cut
	var cpu0: float = game.proc_sum
	var sim0: float = game.sim_sum
	var start := Time.get_ticks_usec()
	var prev := start
	while legs < passes:
		game.yaw_target = 0.48 * sin(TAU * (game.s.player.y - START.y) / LENGTH)
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - prev) / 1000.0
		prev = now
		times.append(dt)
		if dt > 20.0:
			over += 1
		if dt > 33.33:
			heavy += 1
			if slow.size() < 5:
				slow.append([times.size(), roundi(dt), game.work_us, game.save_us, roundi(game.s.player.y), game.s.tick_n])
		if game.save_us > 0:
			save_ms = maxf(save_ms, game.save_us / 1000.0)
			save_frame = maxf(save_frame, dt)
		if not _covered():
			missed += 1
		if now - start > 45000000:
			push_error("Fastnade vid %s" % game.s.player)
			failed = true
			return
		var arrived: bool = game.s.player.y <= START.y if game.north else game.s.player.y >= START.y + LENGTH
		if arrived:
			legs += 1
			game.north = not game.north
			if game.s.in_car:
				game.s.car.dir = 0.0 if game.north else PI
				game.s.car.v = 0.0
	game.travel = false
	gaps += missed
	var seconds := (prev - start) * 0.000001
	var ticks: int = game.s.tick_n - tick0
	var motors := _service()
	total += motors
	var running := motor_lines.filter(func(e): return e.flow.status == "work").size()
	var n := times.size()
	times.sort()
	print("LEG lap=%d mode=%s s=%.3f n=%d fps=%.1f p95=%.2f p99=%.2f max=%.2f over=%d heavy=%d cpu=%.2f sim=%.2f cuts=%d ticks=%d tps=%.2f saves=%d save_ms=%.2f save_frame=%.2f active=%d motors=%d gaps=%d mem=%.1f gpu=%.1f nodes=%d objects=%d orphans=%d" % [
		lap, ["walk", "pickup", "truck"][mode], seconds, n, n / seconds, times[ceili(n * 0.95) - 1], times[ceili(n * 0.99) - 1], times[-1], over, heavy,
		1000.0 * (game.proc_sum - cpu0) / n, 1000.0 * (game.sim_sum - sim0) / n, game.sim_cut - cut0, ticks, ticks / seconds, game.saves, save_ms, save_frame, running, motors, missed,
		OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	if not slow.is_empty():
		print("SLOW ", slow, " PEAK ", game._pf_max)
	if game.zoom != game.zoom_target or game.world_view.far_view != (game.zoom_target >= game.GridView.FAR_ZOOM):
		push_error("Kameran nådde inte rätt detaljnivå vid zoom %s" % game.zoom_target)
		failed = true
	if running != 160 or motors < 160:
		failed = true
