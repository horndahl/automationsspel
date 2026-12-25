extends SceneTree
## Genomspelning utan demofabrik. Inga ändringar av lager, order, forskning,
## tidsteg eller spelarkoordinater. Spelaren går, bär, bygger och forskar.
## --capture=<befintlig katalog> skriver frivilliga kontrollpunkter utanför
## spelarens sparfiler. --resume=N fortsätter därifrån vid felsökning.
## --timings mäter uttrycklig väntan, skild från gång och manuellt arbete.
## --steady bygger fasta linjer efter första omgången stål och kretskort.
## --overlap använder samma linjer och gör nästa jobb medan det förra går.
## --link-lines bygger två fasta linjer redan under motorordern. Ett band mellan dem matar två omgångar kretskort.
## --probe-flow fortsätter med en tredje arbetsplats och börjar leverera under tillverkningen.
## --optics fortsätter med parallella linjer för optik, navigatorer och månlandarens delar.
## --biofuel låter odlingen och bränslelinjen arbeta under resan till bauxit och is.
## --charging kör även isrutten tidigt och matar kajen direkt från två laddare och montering.
## --aluminium kör ett mindre första lass och sätter in en andra bärare på samma linje.
## --handoff fortsätter med samma fabrik till industrinivå 2. --one-belt är kontrollen utan en extra kajbana.
## Med --capture sparas också rådgivarens förslag var tionde spelsekund.
const Advisor = preload("res://scripts/advisor.gd")
const B = preload("res://scripts/sim/balance.gd")
const Game = preload("res://scripts/sim/game.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Industry = preload("res://scripts/sim/industry.gd")
const Graph = preload("res://scripts/supply_graph.gd")
var s
var capture := ""
var failed := false
var recipes := {}
var stage := 0
var until := 99
var started := 0
var driven := 0.0
var walked := 0.0
var actions := 0
var last_order := 0
var timings := OS.get_cmdline_user_args().has("--timings")
var advice: FileAccess
var idle_ticks := 0
# Kontrollomgång med samma leveranser och samma slutlager men enbart grundreceptet.
var paired := not OS.get_cmdline_user_args().has("--single-servos")
var handoff := OS.get_cmdline_user_args().has("--handoff")
var extra_lane := handoff and not OS.get_cmdline_user_args().has("--one-belt")
var aluminium := handoff or OS.get_cmdline_user_args().has("--aluminium")
var charging := aluminium or OS.get_cmdline_user_args().has("--charging")
var biofuel := charging or OS.get_cmdline_user_args().has("--biofuel")
var optics := biofuel or OS.get_cmdline_user_args().has("--optics")
var probe_flow := optics or OS.get_cmdline_user_args().has("--probe-flow")
var linked := probe_flow or OS.get_cmdline_user_args().has("--link-lines")
var overlap := linked or OS.get_cmdline_user_args().has("--overlap")
var steady := overlap or OS.get_cmdline_user_args().has("--steady")

func _initialize() -> void:
	started = Time.get_ticks_msec()
	B.set_lang("sv")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			capture = a.trim_prefix("--capture=")
		if a.begins_with("--resume="):
			stage = int(a.trim_prefix("--resume="))
		if a.begins_with("--until="):
			until = int(a.trim_prefix("--until="))
	if stage < 0 or stage > (12 if handoff else 11) or until < stage or (stage > 0 and capture.is_empty()):
		printerr("Ange en giltig etapp och en katalog för kontrollpunkter")
		quit(1)
		return
	if probe_flow and not paired:
		printerr("--probe-flow behöver Servopar för att hålla kajtakten.")
		quit(1)
		return
	if stage > 0:
		var file := FileAccess.open(checkpoint(), FileAccess.READ)
		if file == null:
			printerr("Kontrollpunkten saknas ", checkpoint())
			quit(1)
			return
		var data = file.get_var()
		file.close()
		if not data is Dictionary or not data.has_all(["state", "recipes", "walked", "actions"]):
			printerr("Skadad kontrollpunkt")
			quit(1)
			return
		s = Game.from_dict(data.state)
		if s == null:
			printerr("Kunde inte läsa kampanjen")
			quit(1)
			return
		if (overlap != data.get("overlap", false) or (stage > 3 and steady != data.get("steady", false))
			or (stage >= 2 and linked != data.get("linked", false)) or (stage >= 5 and probe_flow != data.get("probe_flow", false))
			or (stage >= 6 and optics != data.get("optics", false))
			or (stage >= 7 and biofuel != data.get("biofuel", false))
			or (stage >= 10 and extra_lane != data.get("extra_lane", false))
			or (stage >= 9 and (charging != data.get("charging", false) or aluminium != data.get("aluminium", false)))):
			printerr("Välj samma produktionssätt som vid kontrollpunkten (--steady, --overlap, --link-lines, --probe-flow, --optics, --biofuel, --charging, --aluminium, --handoff med eller utan --one-belt, eller utan flaggor).")
			quit(1)
			return
		recipes = data.recipes
		walked = data.walked
		driven = data.get("driven", 0.0)
		actions = data.actions
	else:
		s = Game.new_game()
		check(s.store.is_empty() and s.order_idx == 0 and s.research_done.is_empty() and s.library.is_empty(), "nytt garage")
	last_order = s.order_idx
	if timings and not capture.is_empty():
		advice = FileAccess.open(capture.path_join("advice-%02d.tsv" % stage), FileAccess.WRITE)
		check(advice != null, "Kan inte skriva rådgivarloggen")
	note("start")
	var chapters := [
		["Garaget", garage],
		["Borrar och motorer", startup],
		["Kretskort och stål", circuits],
		["Bergslaget och utbyggnad", second_factory],
		["Sondmoduler", probes],
		["Optik och navigering", navigation],
		["Hallen och månlandare", landers],
		["Odling och biodrivmedel", cultivate],
		["Bauxit och aluminium", outpost],
		["Is, litium och kraftmoduler", frost],
		["Tio plåtar till", landing],
	]
	if handoff:
		chapters.append(["Industriepoken, nivå 2", first_project])
	while stage < mini(until, chapters.size()) and not failed:
		var begin: int = s.tick_n
		idle_ticks = 0
		chapters[stage][1].call()
		if timings:
			note("Etapp %d  %.1f s varav %.1f s väntan" % [stage + 1, (s.tick_n - begin) / float(B.TPS), idle_ticks / float(B.TPS)])
		if advice != null:
			advice.flush()
		if failed:
			break
		stage += 1
		note(chapters[stage - 1][0])
		if stage in [1, 2, 7, 9, 10, 11, 12]:
			save_view("stage-%02d" % stage)
		if capture != "":
			var dest := FileAccess.open(checkpoint(), FileAccess.WRITE)
			if dest == null:
				check(false, "Kan inte skriva kontrollpunkt")
				break
			dest.store_var({"state": s.snapshot(), "steady": steady, "overlap": overlap, "linked": linked, "probe_flow": probe_flow,
				"optics": optics, "biofuel": biofuel, "charging": charging, "aluminium": aluminium, "extra_lane": extra_lane,
				"recipes": recipes, "walked": walked, "driven": driven, "actions": actions})
			dest.close()
	print("KAMPANJ ", "FEL" if failed else "OK", " etapp ", stage, "  ", s.tick_n, " steg, ", roundi(walked), " rutor till fots, ",
		roundi(driven), " med bil, ", actions, " handlingar, ", s.research_done.size(), " projekt, ",
		s.mined_total, " handbrutna, ", s.world.entities.size(), " byggdelar")
	quit(1 if failed else 0)

func checkpoint() -> String:
	return capture.path_join("campaign-%02d.bin" % stage)

func note(what: String) -> void:
	if failed and not what.begins_with("STOPP"):
		return
	print("%02d:%02d:%02d  +%.1f s  " % [s.tick_n / 72000, s.tick_n / 1200 % 60, s.tick_n / 20 % 60,
		(Time.get_ticks_msec() - started) / 1000.0], what)

func check(ok: bool, issue: String) -> void:
	if not ok and not failed:
		failed = true
		note("STOPP " + issue)
		print("Spelare ", s.player, "  ryggsäck ", s.store, "  lagren ", s.depots().map(func(e): return [e.x, e.y, e.get("inv", {})]))
		push_error(issue)

func expect(msg, where: String) -> void:
	actions += 1
	if msg != null and msg != "":
		check(false, where + " " + str(msg))

func tick(n := 1) -> void:
	if failed:
		return
	for i in n:
		# Hela den skriptade kampanjen körs i ×1 utan pauser. I spelet
		# räknas den här tiden av main, även innan slutbilden visas.
		s.play_ms += 1000.0 / B.TPS
		s.tick()
		s.events.clear()
		if advice != null and s.tick_n % (10 * B.TPS) == 0:
			var tip := Advisor.suggest(s, "bench" if s.phase == "bench" else "floor")
			advice.store_csv_line(PackedStringArray([str(s.tick_n / B.TPS), str(stage + 1), str(s.order_idx + 1),
					s.research_active, tip.get("action", ""), str(tip.get("target", "")), tip.get("text", "").replace("\n", " "),
					"parallel" if tip.get("parallel", false) else ""]), "\t")
		if s.order_idx != last_order:
			last_order = s.order_idx
			note("Order %d klar" % last_order)

func waiting(begin: int, why: String) -> void:
	if not timings or failed:
		return
	var duration: int = s.tick_n - begin
	idle_ticks += duration
	if duration >= 30 * B.TPS:
		note("Väntan %.1f s  %s" % [duration / float(B.TPS), why])

func wait_for(predicate: Callable, seconds: int, why: String) -> void:
	var begin: int = s.tick_n
	for i in seconds * 4:
		if failed or predicate.call():
			waiting(begin, why)
			return
		tick(B.TPS / 4)
	check(predicate.call(), "Väntar på " + why)
	waiting(begin, why)

func walk(goal: Vector2i) -> void:
	if failed:
		return
	var start := Vector2i(s.player.floor())
	if start == goal:
		return
	var path: Array[Vector2i] = []
	for margin in [6, 48, 130]:
		var nav := AStarGrid2D.new()
		nav.region = Rect2i(start, Vector2i.ONE).expand(goal).grow(margin)
		nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		nav.update()
		for y in range(nav.region.position.y, nav.region.end.y):
			for x in range(nav.region.position.x, nav.region.end.x):
				var e = s.world.at(x, y)
				if not B.in_world(x, y) or B.garage_wall(x, y) or Game.terrain_at(x, y) != "" or (e != null and Game.SOLID.has(e.kind)):
					nav.set_point_solid(Vector2i(x, y))
		path = nav.get_id_path(start, goal)
		if not path.is_empty():
			break
	check(not path.is_empty(), "Ingen väg till " + str(goal))
	for cell in path:
		var target := Vector2(cell) + Vector2(0.5, 0.5)
		for j in 12:
			var dir: Vector2 = target - s.player
			if dir.length() < 0.001:
				break
			var before: Vector2 = s.player
			s.move_player(dir, minf(1.0 / B.TPS, dir.length() / float(s.fx("speed", B.PLAYER_SPEED))))
			walked += before.distance_to(s.player)
			tick()
		check(target.distance_to(s.player) < 0.001, "Fastnade vid " + str(cell))
		if failed:
			return

func near(c: Vector2i) -> void:
	if failed or s.in_reach(c.x, c.y):
		return
	for r in range(1, 8):
		for dir in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			var p: Vector2i = c + r * dir
			if not s._blocked(Vector2(p) + Vector2(0.5, 0.5)):
				walk(p)
				return
	check(false, "Ingen ståplats vid " + str(c))

func bag(it: String) -> int:
	return int(s.store.get(it, 0))

func mine(it: String, target: int, field: Vector2i) -> void:
	if failed or bag(it) >= target:
		return
	check(target <= B.BAG_CAP, "Över ryggsäckens kapacitet " + it)
	for r in 15:
		for y in range(field.y - r, field.y + r + 1):
			for x in range(field.x - r, field.x + r + 1):
				if failed or bag(it) >= target:
					return
				var p := Vector2i(x, y)
				if s.ore_at(x, y) != it or s.world.at(x, y) != null:
					continue
				near(p)
				expect(s.set_mining(p), "Bryt " + it)
				var amount := mini(target - bag(it), s.ore_left(x, y))
				tick(amount * s.mine_ticks())
				s.set_mining(null)
	check(bag(it) >= target, "Hittar inte " + it)

func make(view: String, tool: Dictionary, x: int, y: int, rot := 1) -> void:
	if failed:
		return
	if view == "floor":
		near(Vector2i(x, y))
	expect(s.build(view, tool, x, y, rot), str([view, tool, x, y]))

func bench(tool: Dictionary, x: int, y: int, rot := 1) -> void:
	make("bench", tool, x, y, rot)

func machine(kind: String, x: int, y: int, recipe := "") -> void:
	var tool := {"kind": "machine", "mtype": kind}
	if not recipe.is_empty():
		tool.recipe = recipe
	bench(tool, x, y)

func strip_bench() -> void:
	for e in s.bench.grid.entities.duplicate():
		if e.kind not in ["source", "sink"]:
			expect(s.remove_at("bench", e.x, e.y), "Rensa arbetsbänken")

func seal(it: String, label: String) -> void:
	if failed:
		return
	var r: Dictionary = s.seal(label)
	check(r.has("module_id"), label + " " + str(r))
	if failed:
		return
	recipes[it] = r.module_id
	var card: Dictionary = s.get_version(r.module_id, 1).card
	check(card.outputs.size() == 1 and card.outputs[0].item == it, "Ritning " + it)
	note("%s  %.2f/min  %s" % [it, card.outputs[0].rate, card.cost])
	s.new_design()

func garage() -> void:
	mine("metall", 50, Vector2i(26, 9))
	if not overlap:
		mine("koppar", 50, Vector2i(28, 26))
	walk(Vector2i(12, 16))
	check(s.near_workbench() and s.load_hatch(-1, 1), "Öppna metalluckan")
	if overlap:
		mine("koppar", 50, Vector2i(28, 26))
		walk(Vector2i(12, 16))
		# Det befintliga dragverket och pressen delar sista bandrutan.
		for x in 9:
			if x != 2:
				bench({"kind":"belt"}, x, 3)
	else:
		wait_for(func(): return bag("plat") >= 50, 150, "första plåten")
		strip_bench()
		for x in 10:
			if x == 2:
				machine("dragverk", x, 3)
			else:
				bench({"kind": "belt"}, x, 3)
	check(s.order_idx == 1, "första ordern")
	check(s.load_hatch(-1, 3), "Kopparluckan")
	wait_for(func(): return bag("trad") >= 100 and bag("plat") >= 50, 150, "tråd")
	check(s.order_idx == 2, "andra ordern")
	strip_bench()
	for x in 10:
		if x == 1:
			machine("press", x, 1)
			machine("dragverk", x, 3)
		elif x == 4:
			machine("montering", 4, 1, "motor")
		elif x != 5:
			bench({"kind": "belt"}, x, 1, 2 if x == 9 else 1)
			if x<4:
				bench({"kind": "belt"}, x, 3, 0 if x == 3 else 1)
	bench({"kind": "belt"}, 3, 2)
	bench({"kind": "belt"}, 9, 2, 2)
	bench({"kind": "belt"}, 9, 3)
	mine("metall", 30, Vector2i(26, 9))
	mine("koppar", 45, Vector2i(28, 26))
	walk(Vector2i(12, 16))
	check(s.near_workbench() and s.load_hatch(-1, 1) and s.load_hatch(-1, 3), "Mata motorlinjen")
	wait_for(func(): return s.order_idx == 3, 210, "motorer")
	save_view("first-seal")
	seal("motor", "Startmotorn")

const PLATE := Vector2i(50, 28)
const WIRE := Vector2i(12, 29)
const MOTOR := Vector2i(41, 16)
const SILICON := Vector2i(45, 8)
const METAL := Vector2i(-9, 11)
const COAL := Vector2i(18, 2)
const COPPER := Vector2i(-7, 42)
const DOCK := Vector2i(50, 17)
const DEPOTS := {"kristall": Vector2i(18, 23), "plat": PLATE, "trad": WIRE,
	"motor": MOTOR, "kisel": SILICON, "metall": METAL, "kol": COAL, "koppar": COPPER}

func stock(p: Vector2i, it: String) -> int:
	var e = s.world.at(p.x, p.y)
	return int(e.get("inv", {}).get(it, 0)) if e != null else 0

func fetch(p: Vector2i, it: String, n: int) -> void:
	if failed or n <= 0:
		return
	near(p)
	var start := bag(it)
	expect(s.lager_take(p.x, p.y, it, n), "Hämta " + it)
	check(bag(it) == start + n, "Fel antal hämtade " + it)

func supply(it: String, total: int) -> void:
	if failed or bag(it) >= total:
		return
	check(DEPOTS.has(it) and total <= B.BAG_CAP, "Behöver %d %s" % [total, it])
	if failed:
		return
	var sources := [DEPOTS[it]]
	if EXTRA.has(it):
		sources.append(EXTRA[it])
	var need := total - bag(it)
	wait_for(func():
		var n := 0
		for p in sources:
			n += stock(p, it)
		return n >= need, 1200, "lager %s %d" % [it, need])
	for p in sources:
		fetch(p, it, mini(total - bag(it), stock(p, it)))

func deposit(p: Vector2i, it: String, n: int) -> void:
	if failed:
		return
	supply(it, n)
	near(p)
	var before := bag(it)
	expect(s.lager_put(p.x, p.y, it, n), "Lägg i " + it)
	check(bag(it) == before - n, "Kunde inte lägga i " + it)

func research(id: String) -> void:
	if failed:
		return
	expect(s.start_research(id), "Forska " + id)
	for it in B.research_def(id).cost:
		supply(it, s.workshop_missing(it))
	if not s.near_workbench():
		walk(Vector2i(12, 16))
	if s.workshop_hand() > 0:
		expect(s.deliver_research(id), "Lämna till verkstaden " + id)
	if Game.Trial.TOOLS.has(id):
		wait_for(func(): return s.trials.has(id), 60, "provexemplar " + id)
		if failed:
			return
		if id == "bro":
			# Två korta utgångar går att bygga redan innan Lager finns.
			var at := Vector2i(15, 18)
			build(Game.Trial.tool(id), at)
			belt(at + Vector2i.RIGHT)
			belt(at + Vector2i.DOWN, 2)
			if failed:
				return
			expect(s.send_test_plates(s.world.at(at.x, at.y).id), "Skicka provplåtar")
			wait_for(func(): return s.research_is_done(id), 5, "båda banorna")
			for p in [at, at + Vector2i.RIGHT, at + Vector2i.DOWN]:
				expect(s.remove_at("floor", p.x, p.y), "Ta tillbaka provbanan")
		else:
			var drill := METAL - Vector2i(3, 0)
			build(Game.Trial.tool(id), drill)
			wait_for(func(): return s.research_is_done(id), 150, "bryt 50 metall med Borr II")
	wait_for(func(): return s.research_is_done(id), 900, "forskning " + id)
	if not failed:
		note("F " + id)

func build(tool: Dictionary, p: Vector2i, rot := 1) -> void:
	if failed:
		return
	var size := Game.tool_size(tool, rot, s)
	if not s.in_reach(p.x, p.y, size.x, size.y) or s.covers_player(p.x, p.y, size.x, size.y):
		var spot := p + Vector2i(0, size.y + 1)
		for a in [spot, p + Vector2i(-2, 0), p + Vector2i(0, -2), p + Vector2i(size.x + 1, 0)]:
			if not s._blocked(Vector2(a) + Vector2(0.5, 0.5)):
				walk(a)
				break
	make("floor", tool, p.x, p.y, rot)

func belt(p: Vector2i, rot:=1) -> void:
	make("floor", {"kind": "belt"}, p.x, p.y, rot)

func depot(p: Vector2i, rot:=1) -> void:
	build({"kind": "lager"}, p, rot)

func wind(p: Vector2i) -> void:
	build({"kind": "power", "ptype": "vind"}, p)

func ports(w: int, h: int, inputs: Array) -> void:
	for p in s.bench.ports.duplicate():
		expect(s.remove_port(Grid.port_id(p)), "Ta bort port")
	expect(s.set_frame(w, h), "Ramen")
	var cells := [Vector2i(-1, 1), Vector2i(2, -1), Vector2i(2, h)]
	for i in inputs.size():
		expect(s.place_port(cells[i].x, cells[i].y, "in", inputs[i]), "Ingång")
	expect(s.place_port(w, 1, "out", null), "Utgång")

func design(it: String) -> void:
	if failed or recipes.has(it):
		return
	s.new_design()
	var required: Array = B.RECIPES[it].inputs.keys()
	var kind: String = {"plat": "press", "trad": "dragverk", "wafer": "ugn", "grafit": "ugn",
		"stal": "smaltverk", "kolfiber": "dragverk", "lins": "slipverk"}.get(it, "montering")
	ports(4, 4, required)
	bench({"kind": "belt"}, 0, 1)
	machine(kind, 1, 1, it)
	if kind in ["press", "dragverk"]:
		bench({"kind": "belt"}, 2, 1)
	bench({"kind": "belt"}, 3, 1)
	if required.size() > 1:
		bench({"kind": "belt"}, 2, 0, 2)
	if required.size() > 2:
		bench({"kind": "belt"}, 2, 3, 0)
	seal(it, B.item_name(it))

func line(it: String, p: Vector2i) -> void:
	build({"kind": "copy", "module_id": recipes[it]}, p, 0)

func mill(p: Vector2i, it: String, dest = null) -> void:
	build({"kind": "drill"}, p)
	belt(p + Vector2i(2, 0))
	if it in ["plat", "trad"]:
		design(it)
		line(it, p + Vector2i(3, 0))
		belt(p + Vector2i(5, 0))
	depot(DEPOTS[it] if dest == null else dest)
	wind(p + Vector2i(1, -2))

func connect_motor(end: Vector2i, metal: Vector2i, copper: Vector2i) -> void:
	if end == MOTOR:
		for p in [Vector2i(33, 13), Vector2i(32, 21), Vector2i(31, 29)]:
			build({"kind": "power", "ptype": "pole"}, p)
	else:
		wind(end + Vector2i(-6, -3))
	depot(end)
	belt(end + Vector2i.LEFT)
	for i in 2:
		var p := metal if i == 0 else copper
		var goal := end.y - 1 + i
		var step := 1 if i == 0 else -1
		build({"kind": "drill"}, p)
		wind(p + Vector2i(-1, 2))
		for x in range(p.x + 2, end.x - 7):
			belt(Vector2i(x, p.y))
		for y in range(p.y, goal, step):
			belt(Vector2i(end.x - 7, y), 2 if i == 0 else 0)
		belt(Vector2i(end.x - 7, goal))

func first_lines() -> void:
	research("bro")
	research("lager")
	# Den första kopian är gratis. Två borrar matar den med metall och koppar.
	line("motor", Vector2i(35, 15))
	mill(Vector2i(44, 28), "plat")
	mill(Vector2i(6, 29), "trad")
	supply("plat", 135)
	supply("trad", 90)
	# Flytta båda startverken till motorlinjen. Tre av de fem stolparna räcker.
	for p in [Vector2i(45, 26), Vector2i(7, 27)]:
		near(p)
		expect(s.remove_at("floor", p.x, p.y), "Flytta startverk")
	connect_motor(MOTOR, Vector2i(26, 11), Vector2i(26, 27))
	save_view("first-motor")
	wait_for(func(): return stock(MOTOR, "motor") >= 2, 45, "första motorn i lager")
	check(s.first_steps.has("motor"), "Första motorn har lämnat containern")
	note("Motorlinjen fyller lagret")
	check(s.world.at(35, 15).pw == 1.0 and not s.has_unlock("vind"), "Startverket driver hela motorlinjen")
	research("vind")
	supply("motor", 12)
	wind(Vector2i(45, 26))
	wind(Vector2i(7, 27))

func startup() -> void:
	first_lines()
	supply("plat", 65)
	depot(DOCK)
	belt(Vector2i(51, 17))
	for it in ["kisel", "metall", "kol", "koppar"]:
		supply("plat", 35)
		supply("trad", 20)
		supply("motor", 6)
		mill(DEPOTS[it] - Vector2i(3, 0), it)
	fetch(COAL, "kol", 1)
	tick()
	check(s.has_unlock("kol"), "upptäcka kol")
	research("ugn")
	research("borr1")
	research("verktyg")
	research("stovlar")
	if overlap:
		workshop()
		save_view("motor-buffer")
		if linked:
			steady_lines(["wafer", "kretskort"])
			prepare("wafer", 80)
			deposit(BASE_LINES.kretskort + INLETS[1], "trad", 160)
			check_feeds()
			save_view("connected")
			supply("plat", 135)
			supply("trad", 90)
			supply("motor", 18)
			expand_motors()
		else:
			batch("wafer", 80)
	supply("motor", 138)
	expect(s.lager_rate(DOCK.x, DOCK.y, 45), "Motorer till kajen")
	deposit(DOCK, "motor", 138)
	if overlap and not linked:
		start_batch("kretskort", 80)
	wait_for(func(): return s.flow_hold >= B.TPS * 25, 100, "starta motortakten")
	save_view("motors")
	if linked:
		check(s.first_steps.kretskort, "Första kretskortet ska ha lämnat linjen före smältverket")
		research("smaltverk")
		start_batch("stal", 90)
	wait_for(func(): return s.order_idx == 4, 190, "45 motorer/min")

const WORK := Vector2i(18, 18)
const FEEDS := [Vector2i(16, 18), Vector2i(19, 16), Vector2i(19, 21)]
const OUT := Vector2i(21, 18)
const EXTRA_LINE := Vector2i(15, -12)

func workshop(offset := Vector2i.ZERO) -> void:
	supply("plat", 90)
	supply("trad", 60)
	supply("motor", 6)
	wind(Vector2i(16, 16) + offset)
	for i in 3:
		depot(FEEDS[i] + offset, [1, 2, 0][i])
		belt(FEEDS[i] + offset + [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP][i], [1, 2, 0][i])
	belt(Vector2i(20, 18) + offset)
	depot(OUT + offset)

# Andra omgången. Betala för tre fasta linjer och egna in- och utlager.
# Spelaren bär fortfarande dit råvarorna och hämtar samma antal som förut.
# Hela containern behöver få plats norr om garageväggen på rad 7.
const BASE_LINES := {"stal": Vector2i(5, 5), "wafer": Vector2i(13, 5), "kretskort": Vector2i(21, 5)}
const OUTPUT := Vector2i(3, 0)
const INLETS := [Vector2i(-2, 0), Vector2i(1, -2)]

func steady_lines(items: Array) -> void:
	for it in items:
		if failed:
			return
		var p: Vector2i = BASE_LINES[it]
		design(it)
		supply("plat", 60)
		supply("trad", 30)
		supply("motor", 6)
		line(it, p)
		for i in B.RECIPES[it].inputs.size():
			var rot: int = 1 + i
			if not (linked and it == "kretskort" and i == 0):
				depot(p + INLETS[i], rot)
			belt(p + INLETS[i] + Vector2i(Grid.DX[rot], Grid.DY[rot]), rot)
		belt(p + Vector2i(2, 0))
		if linked and it == "wafer":
			for x in range(p.x + OUTPUT.x, BASE_LINES.kretskort.x + INLETS[0].x + 1):
				belt(Vector2i(x, p.y))
			wind(p + Vector2i(-2, -3))
			continue
		depot(p + OUTPUT)
		wind(p + Vector2i(-2, -3))
		if failed:
			return
		var dst: Vector2i = p + OUTPUT
		expect(s.lager_fill(s.world.at(dst.x, dst.y).id, it, 100), "Fyll till 100 " + it)

func separate_lines() -> void:
	# Nästa sats behövs till sensorer. Återställ samma två lager som i kontrollprovet.
	var a: Vector2i = BASE_LINES.wafer + OUTPUT
	var b: Vector2i = BASE_LINES.kretskort + INLETS[0]
	for x in range(a.x, b.x + 1):
		near(Vector2i(x, a.y))
		var belt_cell = s.world.at(x, a.y)
		check(belt_cell != null and belt_cell.kind == "belt" and belt_cell.item == null, "Bandet ska vara tomt")
		if failed:
			return
		expect(s.remove_at("floor", x, a.y), "Ta tillbaka förbindelsebandet")
	depot(a)
	depot(b)
	expect(s.lager_fill(s.world.at(a.x, a.y).id, "wafer", 100), "Fyll till 100 wafer")

func check_feeds() -> void:
	if failed:
		return
	var oven = s.world.at(BASE_LINES.wafer.x, BASE_LINES.wafer.y)
	var board = s.world.at(BASE_LINES.kretskort.x, BASE_LINES.kretskort.y)
	var supply: Vector2i = BASE_LINES.kretskort + INLETS[1]
	var wire = s.world.at(supply.x, supply.y)
	var inputs: Array = Graph.trace(s, board).branches.filter(func(b): return b.input)
	check(inputs.any(func(b): return b.item == "wafer" and b.ends == [oven.id]), "Wafer direkt från ugnen")
	check(inputs.any(func(b): return b.item == "trad" and b.ends == [wire.id]), "Tråd på eget band från lager")

func prepare(it: String, n: int) -> void:
	if not steady or failed:
		return
	var inputs: Dictionary = B.RECIPES[it].inputs
	for i in inputs.size():
		var raw: String = inputs.keys()[i]
		deposit(BASE_LINES[it] + INLETS[i], raw, n * int(inputs[raw]))

func collect(it: String, n: int) -> void:
	if it == "kretskort":
		prepare(it, n)
	collect_prepared(it, n)

func collect_prepared(it: String, n: int) -> void:
	var out: Vector2i = BASE_LINES[it] + OUTPUT
	wait_for(func(): return stock(out, it) >= n, n * int(B.RECIPES[it].seconds) + 35, "%d %s" % [n, B.item_name(it)])
	fetch(out, it, n)

func batch(it: String, n: int, recipe := "") -> void:
	if steady and stage >= 3 and it in BASE_LINES:
		collect(it, n)
		return
	start_batch(it, n, recipe)
	finish_batch(it, n, recipe)

func start_batch(it: String, n: int, recipe := "", offset := Vector2i.ZERO) -> void:
	if failed:
		return
	design(it)
	if failed:
		return
	var r: Dictionary = B.RECIPES[it if recipe.is_empty() else recipe]
	check(r.output == it and n % r.count == 0, "Hel serie av " + it)
	supply("plat", 30)
	supply("trad", 30)
	line(it, WORK + offset)
	feed_line(r, n, offset)

func feed_line(r: Dictionary, n: int, offset := Vector2i.ZERO) -> void:
	var cycles: int = n / r.count
	var inputs: Dictionary = r.inputs
	var i := 0
	for raw in inputs:
		deposit(FEEDS[i] + offset, raw, cycles * int(inputs[raw]))
		i += 1

func finish_batch(it: String, n: int, recipe := "", offset := Vector2i.ZERO) -> void:
	if failed:
		return
	var r: Dictionary = B.RECIPES[it if recipe.is_empty() else recipe]
	var limit: int = n / r.count * int(r.seconds) + 35
	wait_for(func(): return stock(OUT + offset, it) == n, limit, "%d %s" % [n, B.item_name(it)])
	fetch(OUT + offset, it, n)
	if not failed:
		var p := WORK + offset
		near(p)
		expect(s.remove_at("floor", p.x, p.y), "Byt ritning")

func ship(p: Vector2i, it: String, n: int, rate: int) -> void:
	if failed:
		return
	near(p)
	# En gemensam bana. Plocka tillbaka föregående orders marginal
	# ur lagret och från sista bandrutan innan vi byter vara.
	var inv: Dictionary = s.world.at(p.x, p.y).inv
	for rest in inv.keys():
		check(not s.dock_wants(rest), "Föregående beställning pågår")
		fetch(p, rest, int(inv[rest]))
	clear_last_belt(p)
	check(Grid.inv_total(s.world.at(p.x, p.y)) == 0, "Kajen har kvar gods")
	expect(s.lager_rate(p.x, p.y, rate), "Leveranstakt")
	deposit(p, it, n)

func clear_last_belt(p: Vector2i) -> void:
	var last := p + Vector2i.RIGHT
	var extra := Grid.belt_item(s.world.at(last.x, last.y), -1)
	if extra != "":
		near(last)
		check(not s.dock_wants(extra) and s.take_belt("floor", last, -1, extra) == true, "Ta tillbaka " + extra)
		actions += 1
		note("Tog tillbaka " + extra + " från kajbandet")

func circuits() -> void:
	if linked:
		collect_prepared("kretskort", 80)
	elif overlap:
		finish_batch("kretskort", 80)
	else:
		workshop()
		batch("wafer", 80)
		check(bag("wafer") == 80, "Alla 80 wafers från 160 kisel ska komma ut")
		batch("kretskort", 80)
	ship(DOCK, "kretskort", 32, 10)
	research("sensor")
	research("servo")
	if linked:
		finish_batch("stal", 90)
	else:
		research("smaltverk")
		batch("stal", 90)
	wait_for(func(): return s.order_idx >= 5, 200, "kretskort till kajen")
	ship(DOCK, "stal", 20, 60)
	research("tryck")
	research("robot")
	supply("motor", 6)
	supply("plat", 50)
	supply("trad", 40)
	near(Vector2i(17, 24))
	expect(s.buy_robot(17, 24), "Bygg första lärlingen")
	mine("kristall", 30, Vector2i(18, 26))
	tick()
	check(s.has_unlock("kristall"), "upptäcka kristall")
	wait_for(func(): return s.side_idx == 1, 60, "stål till Bergslaget")

const EXTRA := {"motor": Vector2i(1, 26), "kisel": Vector2i(-22, -12), "kol": Vector2i(-27, 30), "plat": Vector2i(26, -30)}
const CRYSTAL := Vector2i(18, 23)

func expand_motors() -> void:
	# Återanvänd samma ritning vid två rikare fält.
	line("motor", Vector2i(-5, 25))
	connect_motor(EXTRA.motor, Vector2i(-14, 15), Vector2i(-11, 44))
	wait_for(func(): return stock(EXTRA.motor, "motor")>0, 80, "motorfabriken i väster")

func second_factory() -> void:
	supply("plat", 195)
	supply("trad", 180)
	supply("motor", 55)
	if not linked:
		expand_motors()
	for it in ["plat", "kisel", "kol"]:
		supply("plat", 55)
		mill(EXTRA[it] - Vector2i(6 if it == "plat" else 3, 0), it, EXTRA[it])
	depot(CRYSTAL)
	walk(Vector2i(17, 25))
	expect(s.teach_robot(1, [{"k": "mine", "c": Vector2i(18, 26), "p": s.player, "n": 10},
		{"k": "feed", "c": CRYSTAL, "p": s.player}]), "Visa kristallbrytning")
	if steady:
		steady_lines(["stal"] if linked else BASE_LINES.keys())
		prepare("wafer", 80)
		if linked:
			deposit(BASE_LINES.kretskort + INLETS[1], "trad", 160)
		prepare("stal", 90)
	# Forska och leverera till Bergslaget medan lärlingen samlar kristall.
	batch("kolfiber", 20)
	if linked:
		check_feeds()
		save_view("linked")
	batch("tryckkarl", 20)
	ship(DOCK, "tryckkarl", 20, 6)
	if not linked:
		batch("wafer", 80)
	# Lägg första omgången på slipverket. Resten tillverkas under linskörningen.
	var first_boards: int = s.research_cost("slipverk").kretskort + B.MACHINES.slipverk.cost.kretskort
	if overlap:
		if not linked:
			prepare("kretskort", 80)
		collect_prepared("kretskort", first_boards)
	else:
		batch("kretskort", 80)
	check(stock(CRYSTAL, "kristall")>0, "kristallbrytning")
	batch("stal", 90)
	if linked and not failed:
		wait_for(func(): return stock(BASE_LINES.kretskort + OUTPUT, "kretskort") >= 80 - first_boards, 360, "Kopplade kretskort")
		separate_lines()
	prepare("wafer", 55 if paired else 80)
	prepare("stal", 94)
	research("slipverk")
	supply("kretskort", 4)
	supply("kristall", 130)
	batch("lins", 65)
	if overlap:
		collect_prepared("kretskort", 80 - first_boards)
	check(s.side_idx == 2, "tryckkärl till Bergslaget")
	ship(DOCK, "lins", 20, 60)
	research("sol")
	research("laser")
	research("bil")
	research("bil2")
	research("lastbil")
	research("barare")
	research("ram1")
	check(s.side_idx == 3, "linser till Bergslaget")
	note("Lager " + str(s.store))

func upgrade_servos() -> void:
	if failed:
		return
	var mid: String = recipes.servo
	s.open_module(mid)
	s.set_recipe(s.bench.grid.at(1, 1).id, "servo_par")
	expect(s.reseal("update"), "Uppdatera servolinjen")
	if failed:
		return
	var card: Dictionary = s.get_version(mid, 2).card
	check(card.outputs[0].item == "servo" and is_equal_approx(card.outputs[0].rate, 20.0), "Servopar ska ge 20/min")
	note("Servopar  %.2f/min" % card.outputs[0].rate)
	s.new_design()

func probes() -> void:
	if probe_flow:
		probe_batches()
		return
	# Ta fram den första sändningen innan vi bygger upp lagret till hallen.
	batch("wafer", 55 if paired else 80)
	batch("kretskort", 20 if paired else 45)
	prepare("wafer", int(s.research_cost("slutmontering").sondmodul) + 35)
	if overlap:
		workshop(EXTRA_LINE)
		start_batch("sensor", 35, "", EXTRA_LINE)
	else:
		batch("sensor", 35)
	batch("servo", 10)
	if overlap:
		finish_batch("sensor", 35, "", EXTRA_LINE)
	save_view("research")
	research("sond")
	if paired:
		upgrade_servos()
	mount_parts(25)
	batch("sondmodul", 25)
	save_view("probes")
	ship(DOCK, "sondmodul", 25, 6)
	batch("stal", 94)
	prepare("stal", navigation_steel())
	research("ram2")
	wait_for(func(): return s.order_idx == 6, 250, "sondmoduler till kajen")
	note("Lager " + str(s.store))

func probe_batches() -> void:
	# Samma material och 25 moduler som i kontrollen. Kortlinjen kan redan
	# arbeta med nästa omgång medan vi använder de 80 kort vi har kvar.
	var offset := DOCK - Vector2i(2, 0) - OUT
	var output := OUT + offset
	var first := int(B.ORDERS[5].amount)
	var boards := 20
	batch("wafer", 35 + boards)
	prepare("kretskort", boards)
	prepare("wafer", int(s.research_cost("slutmontering").sondmodul) + 35)
	workshop(EXTRA_LINE)
	start_batch("sensor", 35, "", EXTRA_LINE)
	start_batch("servo", 10)
	workshop(offset)
	start_batch("ram", 25, "", offset)
	save_view("parts")
	finish_batch("servo", 10)
	wait_for(func(): return stock(OUT + EXTRA_LINE, "sensor") >= 10, 90, "sensorer till forskning")
	fetch(OUT + EXTRA_LINE, "sensor", 10)
	save_view("research")
	research("sond")
	upgrade_servos()
	collect_prepared("kretskort", boards)
	start_batch("servo", 50, "servo_par")
	finish_batch("ram", 25, "", offset)
	# Flytta den första minutens delar till den lediga platsen för ramar.
	probe_refill(first)
	save_view("first-kit")
	start_batch("sondmodul", first, "", offset)
	probe_refill(first)
	feed_line(B.RECIPES.sondmodul, first, offset)
	wait_for(func(): return stock(output, "sondmodul") >= first, 90, "första minuten till kajen")
	save_view("probes")
	expect(s.lager_rate(output.x, output.y, first), "Sex moduler i minuten")
	belt(output + Vector2i.RIGHT)
	note("Sondlinjen ansluten till kajen")
	var rest := 25 - 2 * first
	finish_batch("servo", 2 * rest, "servo_par")
	finish_batch("sensor", rest, "", EXTRA_LINE)
	feed_line(B.RECIPES.sondmodul, rest, offset)
	batch("stal", 94)
	prepare("stal", navigation_steel())
	research("ram2")
	research("hall")
	save_view("dock-running")
	wait_for(func(): return s.order_idx == 6, 250, "sondmoduler till kajen")
	check(not s.last_flow_break.has("sondmodul"), "Sondlinjen ska klara ordern utan avbrott")
	note("Lager " + str(s.store))

func probe_refill(n: int) -> void:
	wait_for(func(): return stock(OUT + EXTRA_LINE, "sensor") >= n and stock(OUT, "servo") >= 2 * n, 100, "nästa minuts delar")
	fetch(OUT, "servo", 2 * n)
	fetch(OUT + EXTRA_LINE, "sensor", n)

func navigation_steel() -> int:
	# Lasern och tryckkärlet tar sammanlagt tre stål per navigator.
	return 30 + 3 * int(s.research_cost("slutmontering").navigator)

func mount_parts(modules: int, extra_frames := 0) -> void:
	if overlap:
		start_batch("ram", modules + extra_frames, "", EXTRA_LINE)
	batch("servo", 2 * modules, "servo_par" if paired else "servo")
	if overlap:
		finish_batch("ram", modules + extra_frames, "", EXTRA_LINE)
	else:
		batch("ram", modules + extra_frames)

func navigation() -> void:
	if optics:
		optics_and_navigation()
		return
	# Behåll samma reserv och leveranser när forskningskostnaden ändras.
	var price: Dictionary = s.research_cost("slutmontering")
	var modules := int(price.sondmodul) + 10
	var nav := int(price.navigator) + 5 + 13 # Fem landare och Bergslaget
	var second := modules if paired else 2 * modules
	batch("wafer", modules + 25)
	prepare("wafer", modules + second)
	batch("kretskort", modules + 25)
	batch("wafer", modules)
	start_batch("sensor", modules)
	if not overlap:
		finish_batch("sensor", modules)
	batch("wafer", second)
	prepare("wafer", 2 * nav + 14)
	batch("kretskort", second)
	if overlap:
		finish_batch("sensor", modules)
	mount_parts(modules, 20)
	start_batch("sondmodul", modules)
	if not overlap:
		finish_batch("sondmodul", modules)
	batch("stal", navigation_steel())
	prepare("stal", 50)
	prepare("wafer", nav + 10)
	batch("wafer", 2 * nav + 14)
	batch("kretskort", 2 * nav + 14)
	batch("wafer", nav + 10)
	if overlap:
		finish_batch("sondmodul", modules)
	check(bag("sondmodul") == modules, "Moduler till forskning och fem landare")
	start_batch("sensor", nav + 10)
	if not overlap:
		finish_batch("sensor", nav + 10)
	supply("kristall", 2 * (nav + 12))
	if overlap:
		start_batch("lins", nav + 12, "", EXTRA_LINE)
		save_view("optics")
		finish_batch("sensor", nav + 10)
		finish_batch("lins", nav + 12, "", EXTRA_LINE)
		start_batch("kolfiber", nav + 30, "", EXTRA_LINE)
	else:
		batch("lins", nav + 12)
	batch("laser", nav + 10)
	research("navigator")
	if overlap:
		finish_batch("kolfiber", nav + 30, "", EXTRA_LINE)
	else:
		batch("kolfiber", nav + 30)
	batch("tryckkarl", nav)
	batch("navigator", nav)
	ship(DOCK, "navigator", 13, 4)
	if not probe_flow:
		research("hall")
	research("slutmontering")
	batch("stal", 50)
	wait_for(func(): return s.side_idx == 4, 190, "navigatorer till Bergslaget")
	note("Lager " + str(s.store))

# Två nya platser för kolfiber → navigator och laser → servopar.
# Behåll sensor- och sondlinjerna och växla mellan lins, tryckkärl och ram.
const FIBRE_SITE := Vector2i(3, 14)
const LASER_SITE := Vector2i(12, 14)
const PROBE_SITE := DOCK - Vector2i(2, 0) - OUT

func take_parts(it: String, n: int, offset: Vector2i) -> void:
	wait_for(func(): return stock(OUT + offset, it) >= n, 250, "%d %s" % [n, B.item_name(it)])
	fetch(OUT + offset, it, n)

func optics_and_navigation() -> void:
	# Samma 223 wafers och 155 kretskort som i jämförelsen. Låt även
	# sensorerna få lösa wafers medan nya kort tillverkas.
	var gap := DOCK + Vector2i.LEFT
	near(gap)
	expect(s.remove_at("floor", gap.x, gap.y), "Skilj sondlagret från kajen")
	batch("wafer", 55)
	prepare("kretskort", 40)
	prepare("wafer", 90)
	supply("kristall", 80)
	collect_prepared("kretskort", 4)
	start_batch("lins", 40)
	workshop(FIBRE_SITE)
	start_batch("kolfiber", 58, "", FIBRE_SITE)
	collect_prepared("kretskort", 10)
	start_batch("sensor", 10, "", EXTRA_LINE)
	workshop(LASER_SITE)
	take_parts("lins", 10, Vector2i.ZERO)
	collect_prepared("kretskort", 10)
	start_batch("laser", 10, "", LASER_SITE)
	save_view("optics")
	batch("wafer", 38)
	prepare("kretskort", 38)
	take_parts("sensor", 10, EXTRA_LINE)
	take_parts("laser", 10, LASER_SITE)
	research("navigator")
	# Lasrar och sensorer till de första navigatorerna. Behåll kopiorna.
	finish_batch("lins", 30)
	collect_prepared("kretskort", 24)
	feed_line(B.RECIPES.laser, 28, LASER_SITE)
	finish_batch("kolfiber", 58, "", FIBRE_SITE)
	start_batch("tryckkarl", 28)
	batch("wafer", 23)
	collect_prepared("kretskort", 12)
	feed_line(B.RECIPES.sensor, 12, EXTRA_LINE)
	save_view("navigation")
	batch("wafer", 29)
	prepare("wafer", 78)
	prepare("kretskort", 29)
	collect_prepared("kretskort", 18)
	feed_line(B.RECIPES.sensor, 16, EXTRA_LINE)
	# De första tolv räcker för att starta nästa montering.
	take_parts("laser", 12, LASER_SITE)
	take_parts("sensor", 12, EXTRA_LINE)
	take_parts("tryckkarl", 12, Vector2i.ZERO)
	start_batch("navigator", 12, "", FIBRE_SITE)
	finish_batch("tryckkarl", 16)
	finish_batch("laser", 16, "", LASER_SITE)
	# Tre lediga platser får göra delar till fler sondmoduler.
	walk(Vector2i(16, 19))
	start_batch("ram", 50)
	collect_prepared("kretskort", 12)
	start_batch("servo", 24, "servo_par", LASER_SITE)
	collect_prepared("kretskort", 17)
	batch("wafer", 24)
	prepare("kretskort", 24)
	take_parts("sensor", 16, EXTRA_LINE)
	feed_line(B.RECIPES.navigator, 16, FIBRE_SITE)
	batch("wafer", 12)
	feed_line(B.RECIPES.sensor, 12, EXTRA_LINE)
	take_parts("navigator", 13, FIBRE_SITE)
	ship(DOCK, "navigator", 13, 4)
	save_view("navigation-dock")
	collect_prepared("kretskort", 12)
	take_parts("servo", 24, LASER_SITE)
	feed_line(B.RECIPES.servo_par, 36, LASER_SITE)
	take_parts("ram", 12, Vector2i.ZERO)
	take_parts("sensor", 12, EXTRA_LINE)
	feed_line(B.RECIPES.sondmodul, 12, PROBE_SITE)
	batch("wafer", 24)
	prepare("kretskort", 24)
	batch("wafer", 18)
	collect_prepared("kretskort", 18)
	feed_line(B.RECIPES.sensor, 18, EXTRA_LINE)
	batch("stal", navigation_steel())
	prepare("stal", 50)
	finish_batch("navigator", 15, "", FIBRE_SITE)
	finish_batch("ram", 38)
	finish_batch("servo", 36, "servo_par", LASER_SITE)
	collect_prepared("kretskort", 18)
	finish_batch("sensor", 18, "", EXTRA_LINE)
	feed_line(B.RECIPES.sondmodul, 18, PROBE_SITE)
	take_parts("sondmodul", 20, PROBE_SITE)
	save_view("navigation-research")
	research("slutmontering")
	take_parts("sondmodul", 10, PROBE_SITE)
	batch("stal", 50)
	wait_for(func(): return s.side_idx == 4, 190, "navigatorer till Bergslaget")
	check(not s.last_flow_break.has("navigator"), "Håll Bergslagets takt utan avbrott")
	check(bag("navigator") >= 5 and bag("sondmodul") >= 10 and bag("ram") >= 20, "Fem månlandare efter forskningen")
	note("Lager " + str(s.store))

func landers() -> void:
	prepare("stal", 80)
	prepare("wafer", 60)
	expect(s.new_hall(), "Ny hall")
	ports(6, 6, ["sondmodul", "navigator", "ram"])
	machine("slutmontering", 1, 1)
	bench({"kind": "belt"}, 0, 1)
	bench({"kind": "belt"}, 2, 0, 2)
	bench({"kind": "belt"}, 2, 5, 0)
	bench({"kind": "belt"}, 5, 1)
	seal("manlandare", "Norrsken")
	supply("plat", 155)
	supply("motor", 40)
	supply("trad", 80)
	line("manlandare", Vector2i(25, 17))
	wind(Vector2i(23, 15))
	var input := [Vector2i(23, 17), Vector2i(26, 15), Vector2i(26, 21)]
	for i in 3:
		depot(input[i], [1, 2, 0][i])
		belt(input[i]+[Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP][i], [1, 2, 0][i])
	belt(Vector2i(28, 17))
	var output := Vector2i(29, 17)
	depot(output)
	deposit(input[0], "sondmodul", 10)
	deposit(input[1], "navigator", 5)
	deposit(input[2], "ram", 20)
	if overlap:
		saplings(20)
		if biofuel:
			prepare("stal", 94)
	wait_for(func(): return stock(output, "manlandare") >= 5, 210, "fem verkliga månlandare")
	fetch(output, "manlandare", 5)
	ship(DOCK, "manlandare", 5, 1)
	if overlap:
		saplings(36 if biofuel else 34)
		plant_beds()
		if biofuel:
			start_batch("kolfiber", 56, "", FIBRE_SITE)
	wait_for(func(): return s.expedition_open(), 240, "månlandarordern")
	check(s.order_idx == 7 and not s.loaded() and s.has_unlock("recipe:kraftmodul"), "tom last efter order 7")
	note("Lager " + str(s.store))

const BARK := Vector2i(28, 36)
const FUEL := Vector2i(40, 36)

func fluid(vt: String, x: int, y: int) -> void:
	build({"kind": "vatska", "vt": vt}, Vector2i(x, y), 0)

func craft(it: String, batches: int) -> void:
	if failed:
		return
	expect(s.queue_craft(it, batches), "Tillverka " + it)
	wait_for(func(): return s.craft.is_empty(), 150, it)

func saplings(goal: int) -> void:
	for y in range(24, 78):
		for x in range(-48, 49):
			if failed or bag("savskott") >= goal:
				break
			if s.tree_at(x, y) == "small" and s.world.at(x, y) == null:
				var p := Vector2i(x, y)
				near(p)
				expect(s.set_mining(p), "Hugg träd")
				tick(s.mine_ticks() * int(B.CHOP_HITS.small))
				s.set_mining(null)
		if bag("savskott") >= goal:
			break

func plant_beds() -> void:
	supply("plat", 195)
	deposit(OUT, "savskott", 2)
	research("odling")
	for i in 8:
		var p := Vector2i(6 + 4 * (i % 4), 35 + 7 * (i / 4) if biofuel else 36 + 4 * (i / 4))
		build({"kind": "odling"}, p)
		expect(s.tend(p.x, p.y), "Plantera")

## En enda handskörd räcker till forskning och skott. Sedan matar delaren både
## plantskolan och bränslelinjen. Samma ritningar kan öppnas från receptboken.
func orchard() -> void:
	start_batch("grafit", 28, "", LASER_SITE)
	supply("motor", 60)
	supply("trad", 80)
	supply("plat", 195)
	wait_for(func(): return s.odlingar().all(func(e): return Game.bed_ripe(e) == 4), 130, "första skörden")
	for b in s.odlingar():
		near(Vector2i(b.x, b.y) + Vector2i.ONE)
		expect(s.tend(b.x, b.y), "Skörda")
	expect(s.queue_craft("savskott", 16), "Skott till nästa omgång")
	expect(s.queue_craft("harts", 20), "Harts till vätskor")
	research("skordare")
	expect(s.process_example("plantskola", Game.SealPlan.signature(s)), "Prova plantskola")
	seal("savskott", "Plantskola")
	wind(Vector2i(10, 38))
	build({"kind": "power", "ptype": "pole"}, Vector2i(17, 37))
	line("savskott", Vector2i(16, 39))
	belt(Vector2i(18, 39), 2)
	belt(Vector2i(18, 40), 2)
	for x in range(18, 13, -1):
		belt(Vector2i(x, 41), 3)
	belt(Vector2i(13, 41), 0)
	belt(Vector2i(13, 40), 0)
	belt(Vector2i(15, 39))
	build({"kind": "splitter"}, Vector2i(15, 38))
	belt(Vector2i(14, 38))
	wait_for(func(): return bag("savskott") >= 32, 60, "nya skott")
	for b in s.odlingar():
		near(Vector2i(b.x, b.y) + Vector2i.ONE)
		expect(s.tend(b.x, b.y), "Plantera andra omgången")
	fluid("skordare", 12, 38)
	if failed:
		return
	check(s.harvester_beds(s.world.at(12, 38)).size() == 8, "Skördaren når alla bäddar")
	var bark := Vector2i(28, 38)
	for x in range(16, 28):
		belt(Vector2i(x, 38))
	depot(bark)
	wait_for(func(): return s.craft.is_empty(), 80, "harts")
	deposit(bark, "savbark", bag("savbark"))
	research("vatskor")
	if failed:
		return
	expect(s.process_example("tappverk", Game.SealPlan.signature(s)), "Prova drivceller")
	seal("drivcell", "Drivceller")
	supply("plat", 195)
	wind(Vector2i(32, 34))
	line("drivcell", Vector2i(30, 37))
	belt(Vector2i(29, 38))
	for x in range(35, 40):
		belt(Vector2i(x, 38))
	belt(Vector2i(40, 38), 0)
	belt(Vector2i(40, 37), 0)
	depot(FUEL)
	wind(Vector2i(25, 41))
	line("tryckkarl", Vector2i(29, 43))
	depot(Vector2i(27, 43))
	belt(Vector2i(28, 43))
	depot(Vector2i(30, 41), 2)
	belt(Vector2i(30, 42), 2)
	belt(Vector2i(31, 43))
	belt(Vector2i(32, 43))
	for y in range(43, 40, -1):
		belt(Vector2i(33, y), 0)
	batch("stal", 80)
	finish_batch("kolfiber", 56, "", FIBRE_SITE)
	deposit(Vector2i(27, 43), "stal", 172)
	deposit(Vector2i(30, 41), "kolfiber", 86)
	batch("wafer", 60)
	prepare("kretskort", 60)
	finish_batch("grafit", 28, "", LASER_SITE)
	batch("stal", 40)
	collect_prepared("kretskort", 10)
	save_view("orchard")
	note("Drivceller inför avfärd %d" % stock(FUEL, "drivcell"))
	note("Lager " + str(s.store))

func cultivate() -> void:
	if biofuel:
		orchard()
		return
	if not overlap:
		saplings(34)
		plant_beds()
	var beds: Array = s.odlingar().map(func(e): return Vector2i(e.x, e.y))
	check(beds.size() == 8, "Bäddar efter omstart")
	var vessels := 86
	for cycle in 14:
		if failed:
			return
		wait_for(func(): return s.odlingar().all(func(e): return Game.bed_ripe(e) == 4), 130, "skörd")
		for p in beds:
			near(p + Vector2i.ONE)
			expect(s.tend(p.x, p.y), "Skörda")
		if cycle == 0:
			craft("harts", 20)
			research("vatskor")
			supply("plat", 195)
			supply("motor", 60)
			supply("trad", 80)
			depot(BARK)
			belt(Vector2i(29, 36))
			fluid("extraktor", 30, 36)
			fluid("ror", 32, 36)
			fluid("ror", 33, 36)
			fluid("destillator", 34, 36)
			fluid("tank", 36, 36)
			fluid("tappverk", 38, 36)
			wind(Vector2i(34, 34))
			depot(FUEL)
			depot(Vector2i(38, 39), 0)
			belt(Vector2i(38, 38), 0)
		if cycle < 13:
			craft("savskott", 16)
			for p in beds:
				near(p + Vector2i.ONE)
				expect(s.tend(p.x, p.y), "Återplantera")
		deposit(BARK, "savbark", bag("savbark"))
		if cycle == 0:
			batch("stal", 80)
			prepare("stal", 94)
			batch("kolfiber", 56)
			start_batch("tryckkarl", vessels)
			if overlap:
				batch("wafer", 60)
				prepare("kretskort", 60)
		# Ta med de färdiga kärlen på samma runda som barken.
		if vessels > 0:
			var ready := stock(OUT, "tryckkarl")
			if not overlap or ready == vessels or cycle == 13:
				finish_batch("tryckkarl", vessels)
				ready = vessels
			elif ready > 0:
				fetch(OUT, "tryckkarl", ready)
			if ready > 0:
				deposit(Vector2i(38, 39), "tryckkarl", ready)
				vessels -= ready
	wait_for(func(): return stock(FUEL, "drivcell") == 86, 600, "tappverk")
	batch("stal", 94)
	if overlap:
		fetch(BASE_LINES.kretskort + OUTPUT, "kretskort", 60)
	else:
		batch("wafer", 60)
		batch("kretskort", 60)
	batch("grafit", 28)
	note("Lager " + str(s.store))

const ALU := Vector2i(52, 23)
const ICE := Vector2i(52, 11)

# Följ vägen med gas och ratt. Sampla rutten med samma tre rutors
# avstånd som när en spelare visar den för en bärare från flaket.
func drive(stops: Array, target: Vector2, close: float) -> void:
	var stuck := 0
	for i in 800:
		if failed or s.player.distance_to(target)<close:
			return
		var forward := -Vector2(sin(s.car.dir), cos(s.car.dir))
		var angle := forward.angle_to(target - s.player)
		var prev: Vector2 = s.player
		s.drive_car(7.0 / float(s.fx("car_speed", B.CAR_SPEED)), clampf(-angle * 2.7, -1.0, 1.0), 1.0 / B.TPS)
		driven += prev.distance_to(s.player)
		stuck = stuck + 1 if prev.distance_to(s.player)<0.02 else 0
		if s.player.distance_to(stops.back().p) >= 3.0:
			stops.append({"k": "go", "p": s.player})
		tick()
		if stuck>8:
			break
	check(false, "Fastnade vid %s mot %s" % [s.player, target])

func route(src: Vector2i, dst: Vector2i, it: String) -> void:
	if failed:
		return
	walk(src + Vector2i(-5 if it == "aluminium" else 1, 1))
	expect(s.build_car(), "Bygg bil")
	expect(s.buy_truck(), "Koppla flak")
	expect(s.toggle_car(), "Kliv i")
	if failed:
		return
	expect(s.truck_load(src.x, src.y, it, 0), "Lastning")
	var trees: int = s.felled.size()
	var stops := [{"k": "load", "p": s.player, "c": src, "items": [it]}]
	var way := [Vector2(-526, -159), Vector2(-523, -147), Vector2(-515, -142), Vector2(-508, -139), Vector2(-485, -139),
		Vector2(-414, -71), Vector2(-342, -36), Vector2(-171, -5), Vector2(-152, 13),
		Vector2(-127, 18), Vector2(-28, 37), Vector2(-17, 55), Vector2(6, 53), # söder om den extra motorlinjen
		Vector2(26, 52 if biofuel else 44), Vector2(46, 52 if biofuel else 45), Vector2(54, 39)] if it == "aluminium" else [
		Vector2(10, -163), Vector2(10, -144), Vector2(19, -132), Vector2(48, -129), Vector2(53, -119), Vector2(52, -28), Vector2(54, 1)]
	for p in way:
		drive(stops, p, 3.8)
	drive(stops, Vector2(dst) + Vector2(1.5, 0.5), 2.5)
	if failed:
		return
	for i in 7:
		s.drive_car(0.0, 0.0, 1.0 / B.TPS)
		tick()
	expect(s.truck_unload(dst.x, dst.y, it, 0), "Lossning")
	stops.append({"k": "unload", "p": s.player, "c": dst, "items": [it]})
	check(stops.size() <= B.CARRIER_STEPS, "För många vägval")
	expect(s.buy_carrier(stops), "Linje " + it)
	expect(s.toggle_car(), "Kliv ur")
	note("Transport %s, %d vägpunkter, %d fällda träd" % [it, stops.size(), s.felled.size() - trees])

func receiving(p: Vector2i, rot: int, rate: int) -> void:
	depot(p, rot)
	for i in range(1, 4 if rot == 0 else 5):
		belt(p + Vector2i(0, -i if rot == 0 else i), rot)
	expect(s.lager_rate(p.x, p.y, rate), "Utlastning")

func field_trip() -> void:
	supply("plat", 125)
	supply("trad", 60)
	supply("motor", 40)
	expect(s.start_research("aluminium"), "Fältforskning")
	walk(Vector2i(12, 16))
	expect(s.deliver_research("aluminium"), "Provstationens delar")
	wait_for(func(): return s.trials.has("aluminium"), 30, "mobil provstation")
	walk(Vector2i(2, 14))
	expect(s.build_car(), "Bygg provbil")
	expect(s.buy_truck(), "Koppla flak")
	expect(s.toggle_car(), "Kliv i provbilen")
	if failed:
		return
	expect(s.field_action("pickup"), "Hämta stationen")
	var route := [Vector2(-13, 14), Vector2(-28, 37), Vector2(-127, 18), Vector2(-152, 13), Vector2(-171, -5),
		Vector2(-342, -36), Vector2(-414, -71), Vector2(-485, -139), Vector2(-501, -148)]
	var trail := [{"p": s.player}]
	for p in route:
		drive(trail, p, 3.8)
	if failed:
		return
	expect(s.field_action("sample"), "Ta borrprov")
	tick(2 * B.TPS)
	reload_game()
	wait_for(func(): return s.fieldwork.stage == "back", 5, "20 borrprov")
	check(s.fieldwork.ore == 40, "40 bauxit i proverna")
	route.reverse()
	route.pop_front()
	route.pop_back()
	route.append_array([Vector2(-13, 24), Vector2(-7, 19)])
	for p in route:
		drive(trail, p, 3.8)
	drive(trail, Vector2(3, 14), 3.0)
	if failed:
		return
	expect(s.field_action("deliver"), "Lämna borrprover")
	expect(s.toggle_car(), "Kliv ur provbilen")
	note("20 borrprov från bauxitfältet")

func outpost() -> void:
	field_trip()
	if biofuel:
		batch("stal", 54)
		collect_prepared("kretskort", 50)
	supply("plat", 200)
	supply("trad", 125)
	supply("motor", 60)
	# Kajen tar de första 20 i full fart och begränsar sedan själv till 12/min.
	receiving(ALU, 0, 0 if aluminium else 12)
	receiving(ICE, 2, 0 if charging else 30)
	if charging:
		ice_route()
		supply("trad", 125)
		supply("motor", 60)
	supply("plat", 200)
	fluid("pump", -508, -169)
	fluid("tank", -506, -168)
	fluid("ror", -505, -166)
	fluid("ror", -505, -165)
	build(Game.Trial.tool("aluminium"), Vector2i(-506, -164), 0)
	for p in [Vector2i(-510, -166), Vector2i(-510, -158), Vector2i(-501, -158)]:
		wind(p)
	build({"kind": "power", "ptype": "pole"}, Vector2i(-505, -160))
	for x in [-506, -504]:
		build({"kind": "drill"}, Vector2i(x, -159), 0)
		belt(Vector2i(x, -160), 0)
		belt(Vector2i(x, -161), 0)
	var src := Vector2i(-513, -163)
	for x in range(-507, -513, -1):
		belt(Vector2i(x, -163), 3)
	depot(src, 3)
	wait_for(func(): return s.research_is_done("aluminium"), 120, "tio aluminium i prototypen")
	# Första ordern, två minuters leveranser och två extra. Nästa lass
	# måste nå kajen innan den tredje minutens leveranser behövs.
	var first_load := 46 if aluminium else 60
	wait_for(func(): return stock(src, "aluminium") >= first_load, 400, "raffinaderiet")
	save_view("refinery")
	route(src, ALU, "aluminium")
	if charging:
		mine("litium", 21, Vector2i(-54, 181))
		research("kolkraft")
		supply("plat", 170 if aluminium else 140)
		if aluminium:
			save_view("bergslaget")
			expect(s.buy_for_line(s.carriers.back().line), "Extra bärare till gruvan")
		supply("trad", 70)
		supply("kol", 70)
		supply("koppar", 20)
		ship_fuel()
	elif overlap:
		ice_route()
	wait_for(func(): return s.side_idx == B.SIDE_ORDERS.size(), 740, "Bergslaget")
	if aluminium:
		check(not s.last_flow_break.has("aluminium"), "Bergslaget utan tappad takt")
	near(ALU)
	expect(s.remove_at("floor", 52, 22), "Spara resten till kraftmoduler")
	var take := 20 if aluminium else (46 if charging else 38)
	wait_for(func(): return stock(ALU, "aluminium") >= take, 500, "nästa lass aluminium")
	fetch(ALU, "aluminium", take)
	check(bag("aluminium") >= take + 20, "Aluminium för batterier och kraftmoduler")
	note("Bergslaget klart")

func ice_route() -> void:
	supply("plat", 170)
	supply("motor", 40)
	if charging:
		supply("trad", 125)
	else:
		supply("koppar", 40)
		craft("trad", 40)
	var src := Vector2i(-3, -165)
	mill(src - Vector2i(3, 0), "is", src)
	wait_for(func(): return stock(src, "is") >= (5 if charging else 70), 170, "isborren")
	route(src, ICE, "is")
	save_view("ice-route")

func ship_fuel() -> void:
	if not overlap:
		wait_for(func(): return s.ice_idx >= 2, 1300, "Frostviken och expeditionsis")
	if biofuel:
		note("Drivceller efter resa %d" % stock(FUEL, "drivcell"))
		wait_for(func(): return stock(FUEL, "drivcell") >= 60, 600, "drivceller efter resa")
	var count := 60 if biofuel else 86
	fetch(FUEL, "drivcell", count)
	ship(DOCK, "drivcell", count, 0 if charging else 6)

func charge_line() -> void:
	research("batteri")
	expect(s.process_example("kraftmodul", Game.SealPlan.signature(s)), "Prova kraftmoduler")
	seal("kraftmodul", "Kraftmoduler")
	save_view("module-parts")
	line("kraftmodul", Vector2i(37, 22))
	build({"kind": "power", "ptype": "pole"}, Vector2i(36, 24))
	build({"kind": "power", "ptype": "kolkraft"}, Vector2i(38, 29))
	depot(Vector2i(36, 29))
	belt(Vector2i(37, 29))
	deposit(Vector2i(36, 29), "kol", 70)
	for x in range(42, 49):
		belt(Vector2i(x, 23))
	for y in range(23, 18, -1):
		belt(Vector2i(49, y), 0)
	for x in range(49, 52):
		belt(Vector2i(x, 18))
	depot(Vector2i(35, 23))
	belt(Vector2i(36, 23))
	for x in [38, 41]:
		depot(Vector2i(x, 20), 2)
		belt(Vector2i(x, 21), 2)
		depot(Vector2i(x, 27), 0)
		belt(Vector2i(x, 26), 0)
	deposit(Vector2i(38, 20), "grafit", 20)
	deposit(Vector2i(38, 27), "koppar", 20)
	deposit(Vector2i(35, 23), "litium", 20)
	var first := mini(40, bag("aluminium")) if aluminium else 40
	deposit(Vector2i(41, 20), "aluminium", first)
	deposit(Vector2i(41, 27), "kretskort", 20)
	save_view("charge")
	if aluminium:
		wait_for(func(): return stock(ALU, "aluminium") >= 40 - first, 360, "påfyllning aluminium")
		fetch(ALU, "aluminium", 40 - first)
		deposit(Vector2i(41, 20), "aluminium", 40 - first)
	# Låt Frostvikens klocka börja medan de sista cellerna tappas.
	for n in ([18, 8] if aluminium else [26]):
		wait_for(func(): return stock(FUEL, "drivcell") >= n, 360, "buffert för Frostviken")
		fetch(FUEL, "drivcell", n)
		deposit(DOCK, "drivcell", n)

func frost() -> void:
	if charging:
		charge_line()
	else:
		battery_batches()
	wait_for(func(): return s.loading_ticks() >= 90 * B.TPS, 180, "påbörjad lastning")
	if charging:
		check(s.received("kraftmodul") > 0 and s.received("kraftmodul") < s.payload_goal("kraftmodul"), "Lasta medan linjen arbetar")
	save_view("loading")
	if handoff:
		var offer := Industry.offer(1, 1)
		check(offer.phases[0].items.stal == 500 and offer.phases[1].items.motor == 100 and not s.dock_wants("stal"), "Förhandsvisning utan beställning")
		if extra_lane:
			# Eget band så att förberedelsen inte blockerar Frostvikens drivceller.
			depot(STEEL_DOCK)
			belt(STEEL_DOCK + Vector2i.RIGHT)
			deposit(STEEL_DOCK, "stal", 250)
			note("Förberedde 250 stål under lastningen")
	if aluminium:
		check(not s.last_flow_break.has("drivcell"), "Frostviken håller takten före omladdning")
	reload_game()
	if overlap:
		wait_for(func(): return s.ice_idx == B.ICE_ORDERS.size(), 920, "Frostviken")
		if aluminium:
			check(not s.last_flow_break.has("drivcell"), "Frostviken utan tappad takt")
		note("Frostviken klar")
	if handoff:
		save_view("ready")
		check(s.industry.is_empty() and not s.loaded() and not s.dock_wants("stal"), "Ingen industrileverans före månen")
	wait_for(func(): return s.loaded(), 400, "lasten till månen")
	if charging:
		check(s.received("kraftmodul") == 20 and s.ice_idx == B.ICE_ORDERS.size(), "20 kraftmoduler och alla Frostvikens leveranser")
	note("Allt lastat")

func battery_batches() -> void:
	if not overlap:
		ice_route()
	# Kajen tar de första 30 till landaren. Övriga får vänta på bandet
	# tills Frostviken byter order från is till drivceller.
	ship_fuel()
	mine("litium", 21, Vector2i(-488, 188))
	research("batteri")
	batch("batteri", 20)
	supply("plat", 100)
	for x in [22, 30, 38]:
		wind(Vector2i(x, 45))
	fluid("laddare", 32, 48)
	depot(Vector2i(30, 48))
	belt(Vector2i(31, 48))
	depot(Vector2i(34, 48))
	deposit(Vector2i(30, 48), "batteri", 20)
	var charged := Vector2i(34, 48)
	if biofuel:
		# Fyll på samma lager under laddningen. Behåll utmatningen på 6/min.
		wait_for(func(): return stock(FUEL, "drivcell") >= 26, 240, "buffert för Frostviken")
		fetch(FUEL, "drivcell", 26)
		deposit(DOCK, "drivcell", 26)
	if overlap:
		wait_for(func(): return stock(charged, "laddat") >= 10, 250, "första tio batterierna")
		fetch(charged, "laddat", 10)
		start_batch("kraftmodul", 10)
		wait_for(func(): return s.ice_idx >= 2, 1300, "Frostviken och expeditionsis")
		wait_for(func(): return stock(charged, "laddat") == 10, 230, "sista tio batterierna")
		fetch(charged, "laddat", 10)
		feed_line(B.RECIPES.kraftmodul, 10)
		# En ledig sida av kajen kan ta moduler medan Frostviken får drivceller.
		var second_dock := DOCK + Vector2i.DOWN
		supply("plat", 7)
		depot(second_dock)
		belt(second_dock + Vector2i.RIGHT)
		finish_batch("kraftmodul", 20)
		ship(second_dock, "kraftmodul", 20, 4)
	else:
		wait_for(func(): return stock(charged, "laddat") == 20, 450, "laddaren")
		fetch(charged, "laddat", 20)
		batch("kraftmodul", 20)
		wait_for(func(): return s.ice_idx == B.ICE_ORDERS.size(), 920, "Frostviken")
		note("Frostviken klar")
		ship(DOCK, "kraftmodul", 20, 4)

func reload_game() -> void:
	if failed:
		return
	var restored = Game.from_text(s.to_text())
	check(restored != null and restored.tick_n == s.tick_n and restored.payload == s.payload
		and restored.loading_ticks() == s.loading_ticks() and restored.first_landing == s.first_landing, "Omladdning")
	if not failed:
		s = restored
		note("Laddade textsparning")


func landing() -> void:
	check(s.side_idx == B.SIDE_ORDERS.size() and s.ice_idx == B.ICE_ORDERS.size() and s.loaded(), "Alla kundorder")
	for it in B.EXPEDITION:
		check(s.aboard(it) == Game.payload_goal(it), "Saknar " + it)
	wait_for(func(): return s.flight != null, 2, "automatisk avfärd")
	if failed:
		return
	var pilot: int = s.robots[0].id
	wait_for(func(): return s.flight.plates(1) >= 3, 150, "första månplåtarna")
	reload_game()
	check(s.flight != null and s.flight.plates(1) >= 3, "Pågående landning")
	wait_for(func(): return s.flight.finished(), 120, "tio plåtar till")
	check(s.flight.plates(1) == 10 and s.first_landing.get("pilot") == pilot, "Landningsbevis")
	note("Tio plåtar på månen med lärling %d" % pilot)
	save_view("moon")
	reload_game()
	check(not s.journey.is_empty() and not s.first_landing.is_empty(), "Minnet av första landningen")
	var count: int = s.world.entities.size()
	belt(Vector2i(48, 21))
	tick(5 * B.TPS)
	check(s.world.entities.size() == count + 1 and s.current_order() == null, "Bygg vidare på jorden")
	near(Vector2i(48, 21))
	expect(s.remove_at("floor", 48, 21), "Riv testband")

const STEEL_DOCK := Vector2i(50, 19)

func first_project() -> void:
	var stats: Dictionary = s.journey.duplicate(true)
	var landing_proof: Dictionary = s.first_landing.duplicate(true)
	check(s.industry.is_empty() and not s.dock_wants("stal"), "Fritt bygge efter månen")
	save_view("offers")
	expect(s.industry_choice(1, 0), "Välj Bergslaget")
	fetch(DOCK, "drivcell", stock(DOCK, "drivcell"))
	deposit(DOCK, "stal", 250 if extra_lane else 400)
	var hint := Advisor.suggest(s, "floor")
	check(hint.get("focus", {}).get("id") == s.world.at(51, 17).id and hint.text.contains(B.item_name("drivcell")), "Rådgivaren hittar sista drivcellen från Frostviken")
	if failed:
		return
	save_view("leftover")
	clear_last_belt(DOCK)
	wait_for(func(): return Industry.received(Industry.active(s), "stal") >= 120, 110, "stål till Bergslaget")
	if failed:
		return
	var delivered := Industry.received(Industry.active(s), "stal")
	note("Pausade vid %d stål" % delivered)
	save_view("steel")
	expect(s.industry_choice(-1, s.industry.revision), "Återgå till fritt bygge")
	tick(5 * B.TPS)
	reload_game()
	check(not s.dock_wants("stal") and Industry.received(s.industry.runs[1], "stal") == delivered, "Sparad paus håller kajen stängd")
	expect(s.industry_choice(1, s.industry.revision), "Fortsätt elektrifieringen")
	if not extra_lane:
		deposit(DOCK, "stal", 100)
	wait_for(func(): return s.dock_wants("motor"), 320, "500 stål")
	if failed:
		return
	check(not s.dock_wants("stal") and Industry.active(s).step == 1, "Bara motorer i andra etappen")
	note("Dags för 100 motorer")
	ship(DOCK, "motor", 100, 0)
	wait_for(func(): return s.industry.level == 2, 90, "100 motorer")
	reload_game()
	check(Industry.active(s).is_empty() and s.industry.level == 2 and not s.dock_wants("motor")
		and s.journey == stats and s.first_landing == landing_proof, "Nivå två sparad med slutstatistik och ledig kaj")

func save_view(label: String) -> void:
	if capture.is_empty() or failed:
		return
	var file := FileAccess.open(capture.path_join(label+".txt"), FileAccess.WRITE)
	if file == null:
		check(false, "Kunde inte spara provet")
		return
	file.store_string(s.to_text())
	file.close()
