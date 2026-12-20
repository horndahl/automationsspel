extends "res://tests/campaign.gd"
## Spelprov från kampanjens målgång. Samma gångvägar, byggkostnader,
## ryggsäck, lager, transportlinjer och lastkaj som under kampanjen.
## --victory=<stage-11.txt från campaign.gd --overlap> [--capture=<katalog>]
## --resume=3 fortsätter från level-3.txt i katalogen. --until=6 är standard.
const I = Game.Industry
const SOUTH := Vector2i(50, 18)
const AT_DOCK := Vector2i(29, 0) # Montering vid (47, 18), ut till SOUTH.
const SENSORS := Vector2i(27, 4) # Sensorlinje vid (45, 22) in i monteringen.
const CABLE := Vector2i(-8, 39)

var longest := 0

func _initialize() -> void:
	started = Time.get_ticks_msec()
	B.set_lang("sv")
	timings = true
	steady = true
	overlap = true
	var victory := ""
	var done := 0
	until = 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			capture = a.trim_prefix("--capture=")
		if a.begins_with("--victory="):
			victory = a.trim_prefix("--victory=")
		if a.begins_with("--resume="):
			done = int(a.trim_prefix("--resume="))
		if a.begins_with("--until="):
			until = int(a.trim_prefix("--until="))
	if not capture.is_empty():
		DirAccess.make_dir_recursive_absolute(capture)
		if done > 0:
			victory = capture.path_join("level-%d.txt" % done)
	if not FileAccess.file_exists(victory) or done < 0 or until > 6 or until <= done:
		printerr("Ange en kampanj med --victory eller en tidigare nivå med --capture och --resume.")
		quit(1)
		return
	s = Game.from_text(FileAccess.get_file_as_string(victory))
	if s == null or s.first_landing.is_empty() or s.industry.get("level", 1) != done + 1 or not I.active(s).is_empty():
		printerr("Ange en vunnen kampanj eller rätt industrinivå.")
		quit(1)
		return
	for m in s.library:
		recipes[m.versions.back().card.outputs[0].item] = m.id
	last_order = s.order_idx
	stage = 11
	if not capture.is_empty():
		advice = FileAccess.open(capture.path_join("advice-%d.tsv" % done), FileAccess.WRITE)
		if advice == null:
			printerr("Kunde inte öppna loggen för rådgivaren.")
			quit(1)
			return
	var chapters := [arctic, railway, satellites, station, coast, network]
	var proof: Dictionary = s.first_landing.duplicate(true)
	for n in range(done, until):
		var begin: int = s.tick_n
		var distance := walked
		var count := actions
		idle_ticks = 0
		longest = 0
		chapters[n].call()
		check(s.industry.get("level", 0) == n + 2 and I.active(s).is_empty() and s.first_landing == proof, "Nivån gick inte i mål")
		if failed:
			break
		note("Nivå %d  %.1f s  väntan %.1f s  längst %.1f s  gång %d  handlingar %d" % [n + 1, (s.tick_n - begin) / float(B.TPS), idle_ticks / float(B.TPS), longest / float(B.TPS), walked - distance, actions - count])
		if not capture.is_empty():
			advice.flush()
			save_view("level-%d" % (n + 1))
		reload_game()
	quit(1 if failed else 0)

func waiting(begin: int, why: String) -> void:
	longest = maxi(longest, s.tick_n - begin)
	super.waiting(begin, why)

func accept(slot: int) -> void:
	expect(s.industry_choice(slot, s.industry.get("revision", 0)), "Ta uppdrag")
	if not failed:
		note("Projekt " + B.t(I.active(s).title) + " " + str(I.active(s).phases))

func rate(p: Vector2i, speed: int) -> void:
	if failed:
		return
	near(p)
	expect(s.lager_rate(p.x, p.y, speed), "Reglera lager")

func phase_done(seconds: int) -> void:
	if failed:
		return
	var rev: int = s.industry.revision
	wait_for(func(): return s.industry.revision != rev, seconds, "Leverans " + str(I.phase(I.active(s)).items))
	note("Kajen klar")

func arctic() -> void:
	accept(2)
	rate(ICE, 0)
	rate(DOCK, 0)
	fetch(OUT, "savskott", 2)
	start_batch("kolfiber", 30)
	saplings(32)
	for e in s.odlingar():
		near(Vector2i(e.x, e.y))
		expect(s.tend(e.x, e.y), "Plantera")
	finish_batch("kolfiber", 30)
	start_batch("tryckkarl", 30)
	for cycle in 5:
		wait_for(func(): return s.odlingar().all(func(e):return Game.bed_ripe(e)==4), 150, "Odling")
		for e in s.odlingar():
			near(Vector2i(e.x, e.y))
			expect(s.tend(e.x, e.y), "Skörda")
		if cycle < 4:
			craft("savskott", 16)
			for e in s.odlingar():
				near(Vector2i(e.x, e.y))
				expect(s.tend(e.x, e.y), "Plantera")
		deposit(BARK, "savbark", bag("savbark"))
		if cycle == 1:
			finish_batch("tryckkarl", 30)
			deposit(Vector2i(38, 39), "tryckkarl", 30)
		if failed:
			return
	var left: int = 30 - I.active(s).delivered.get("drivcell", 0)
	wait_for(func(): return stock(FUEL, "drivcell")>=left, 500, "Tappa drivceller")
	fetch(FUEL, "drivcell", left)
	deposit(DOCK, "drivcell", left)
	phase_done(90)

func railway() -> void:
	accept(1)
	belt(ALU + Vector2i.UP, 0)
	rate(ALU, 0)
	var tanks := amount(1, "tryckkarl")
	batch("kolfiber", tanks)
	start_batch("tryckkarl", tanks)
	expand()
	finish_batch("tryckkarl", tanks)
	ship(DOCK, "tryckkarl", tanks, 0)
	wait_for(func(): return s.industry.level == 3, 5000, "Bauxit, aluminium och tryckkärl")

func move_miner(old: Vector2i) -> void:
	if failed:
		return
	near(old)
	expect(s.remove_at("floor", old.x, old.y), "Flytta borren")
	build({"kind":"drill"}, old - Vector2i(2, 0))
	belt(old)
	belt(old + Vector2i.RIGHT)

func expand() -> void:
	supply("plat", 170)
	supply("trad", 110)
	# Fyll på koppar till motorerna och bygg en andra trådlinje.
	move_miner(Vector2i(-11, 44))
	build({"kind":"drill"}, Vector2i(-9, 45), 0)
	mill(Vector2i(-14, 39), "trad", CABLE)
	move_miner(Vector2i(-14, 15))
	move_miner(Vector2i(-25, -12))
	supply("motor", 125)

func supply(it: String, total: int) -> void:
	if failed or bag(it) >= total:
		return
	if it == "trad" and s.world.at(CABLE.x, CABLE.y) != null:
		var need := total - bag(it)
		wait_for(func(): return stock(CABLE, it) + stock(WIRE, it) >= need, 300, "Tråd")
		fetch(WIRE, it, mini(need, stock(WIRE, it)))
		fetch(CABLE, it, total - bag(it))
		return
	super.supply(it, total)

func boards(n: int) -> void:
	# Båda stationerna kan jobba samtidigt.
	var need := maxi(0, n - bag("kretskort"))
	var count := mini(40, need)
	if count > 0:
		prepare("wafer", count)
	while need > 0 and not failed:
		batch("wafer", count)
		prepare("kretskort", count)
		need -= count
		var following := mini(40, need)
		if following > 0:
			prepare("wafer", following)
		collect_prepared("kretskort", count)
		count = following

func amount(phase: int, it: String) -> int:
	var p: Dictionary = I.active(s).phases[phase]
	return I.total(p, it)

func satellites() -> void:
	accept(0)
	var total := amount(0, "servo")
	var sensors := amount(1, "sensor")
	boards(total / 2)
	prepare("wafer", sensors)
	start_batch("servo", total, "servo_par")
	batch("wafer", sensors)
	start_batch("sensor", sensors, "", EXTRA_LINE)
	finish_batch("servo", total, "servo_par")
	deposit(DOCK, "servo", total)
	finish_batch("sensor", sensors, "", EXTRA_LINE)
	if failed:
		return
	ship(SOUTH, "sensor", sensors, 0)
	save_view("sensors")
	boards(40)
	if not failed and s.industry.level == 3:
		phase_done(700)

func assembly_at_dock() -> void:
	# Sondmoduler i takt med beställningen, direkt till kajlagret.
	supply("plat", 135)
	supply("trad", 85)
	supply("motor", 12)
	wind(Vector2i(45, 16))
	for i in 3:
		var p: Vector2i = FEEDS[i] + AT_DOCK
		depot(p, [1, 2, 0][i])
		belt(p + [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP][i], [1, 2, 0][i])
	belt(SOUTH + Vector2i.LEFT)
	line("sondmodul", WORK + AT_DOCK)
	# Från nivå 4 går sensorerna till monteringen medan den arbetar.
	wind(Vector2i(43, 20))
	for i in 2:
		var p: Vector2i = FEEDS[i] + SENSORS
		depot(p, i + 1)
		belt(p + [Vector2i.RIGHT, Vector2i.DOWN][i], i + 1)
	belt(Vector2i(47, 22))
	belt(Vector2i(48, 22), 0)
	line("sensor", WORK + SENSORS)

func run_assembly(n: int) -> void:
	feed_line(B.RECIPES.sensor, n, SENSORS)
	deposit(FEEDS[0] + AT_DOCK, "ram", n)
	deposit(FEEDS[1] + AT_DOCK, "servo", 2 * n)

func probes_for(n: int) -> void:
	# Sätt igång ramar och servo medan wafer-linjen arbetar.
	boards(n * 2)
	start_batch("ram", n, "", EXTRA_LINE)
	start_batch("servo", 2 * n, "servo_par")
	prepare("wafer", n)
	finish_batch("ram", n, "", EXTRA_LINE)
	batch("wafer", n)
	finish_batch("servo", 2 * n, "servo_par")
	run_assembly(n)

func station() -> void:
	accept(0)
	var cards := amount(0, "kretskort")
	var servos := amount(0, "servo")
	var probes := amount(1, "sondmodul")
	boards(servos / 2)
	start_batch("servo", servos, "servo_par")
	assembly_at_dock()
	boards(cards)
	finish_batch("servo", servos, "servo_par")
	ship(SOUTH, "kretskort", cards, 0)
	ship(DOCK, "servo", servos, 0)
	probes_for(probes)
	if failed:
		return
	boards(40)
	if not failed and s.industry.level == 4:
		phase_done(640)

func coast() -> void:
	accept(1)
	var steel := amount(1, "stal")
	var need := maxi(0, steel - bag("stal"))
	while need > 0 and not failed:
		var n := mini(need, 100)
		prepare("stal", n)
		batch("stal", n)
		need -= n
	ship(DOCK, "stal", steel, 0)
	# Nästa nivås orderbok visar satellitnätets servon i förväg.
	boards(60)
	start_batch("servo", 120, "servo_par")
	boards(60)
	finish_batch("servo", 120, "servo_par")
	boards(120)
	wait_for(func(): return s.industry.level == 6, 4800, "Samtidig leverans av aluminium och stål")

func network() -> void:
	accept(0)
	var servos := amount(0, "servo")
	var probes := amount(1, "sondmodul")
	var sensors := amount(1, "sensor")
	var last := amount(2, "sondmodul")
	var motors := amount(2, "motor")
	supply("plat", 90)
	supply("trad", 60)
	build({"kind":"drill"}, Vector2i(-23, -11), 0)
	var ready := mini(bag("servo"), servos)
	deposit(DOCK, "servo", ready)
	servos -= ready
	while servos > 0 and not failed:
		var n := mini(120, servos)
		boards(n / 2)
		batch("servo", n, "servo_par")
		deposit(DOCK, "servo", n)
		servos -= n
	if failed:
		return
	# Förbered båda etapperna. En och samma linje levererar de första
	# 30 sonderna, fortsätter förbi etappbytet och ger sedan 60 till.
	var units := probes + last
	boards(units + sensors)
	prepare("wafer", sensors)
	start_batch("servo", units * 2, "servo_par")
	start_batch("ram", units, "", EXTRA_LINE)
	finish_batch("ram", units, "", EXTRA_LINE)
	batch("wafer", sensors)
	start_batch("sensor", sensors, "", EXTRA_LINE)
	prepare("wafer", units)
	finish_batch("sensor", sensors, "", EXTRA_LINE)
	ship(DOCK, "sensor", sensors, 0)
	batch("wafer", units)
	boards(units)
	finish_batch("servo", units * 2, "servo_par")
	run_assembly(units)
	if failed:
		return
	phase_done(600)
	while motors > 0 and not failed:
		var n := mini(150, motors)
		deposit(DOCK, "motor", n)
		motors -= n
	if failed:
		return
	wait_for(func(): return I.active(s).held >= 180, 300, "Samdrift till omladdning")
	save_view("shared")
	var before: Dictionary = s.industry.duplicate(true)
	reload_game()
	check(s.industry == before, "Samdrift vid omladdning")
	phase_done(600)
