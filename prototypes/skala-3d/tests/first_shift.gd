extends "res://tests/campaign.gd"
## Alternativ första halvtimme. Bygg en andra plåtlinje medan motorerna samlas.
## Använder samma startvärld, vägar, recept och klocka som kampanjprovet.
const FIELD := Vector2i(26, 9)
const BIN := Vector2i(30, 8)
const APPRENTICE_PLATES := BIN + Vector2i(5, 0)

func _initialize() -> void:
	started = Time.get_ticks_msec()
	B.set_lang("sv")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			capture = a.trim_prefix("--capture=")
	overlap = true
	s = Game.new_game()
	garage()
	first_lines()
	if not failed:
		teach()
	if not failed:
		improve()
	if not failed:
		var rest: int = 30 * B.TICKS_PER_MIN - s.tick_n
		check(rest > 0, "Alla fyra ögonblick före halvtimmen")
		var before := stock(APPRENTICE_PLATES, "plat")
		s = Game.from_text(s.to_text())
		tick(rest)
		check(s.first_steps.has("motor") and s.first_steps.has("taught") and s.first_steps.has("wave"), "Minns framstegen")
		check(stock(APPRENTICE_PLATES, "plat") > before, "Lärlingens egen linje fortsätter efter laddning")
		note("I lager efter en halvtimme  %d motorer, %d plåtar från lärlingens linje" % [stock(MOTOR, "motor"), stock(APPRENTICE_PLATES, "plat")])
		save_view("half-hour")
	quit(1 if failed else 0)

func teach() -> void:
	supply("plat", 80)
	supply("trad", 30)
	supply("motor", 14)
	check(Advisor.apprentice_tip(s).get("action") == "research", "Tips om lärlingsforskning")
	save_view("ready")
	research("robot")
	check(Advisor.apprentice_tip(s).get("action") == "place", "Tips om att bygga lärlingen")
	depot(BIN)
	walk(Vector2i(27, 8))
	expect(s.buy_robot(27, 9), "Bygg lärlingen")
	check(Advisor.apprentice_tip(s).get("action") == "watch", "Tips om att visa en syssla")
	save_view("before-teach")
	var start: Vector2 = s.player
	expect(s.set_mining(FIELD), "Visa hur man bryter metall")
	tick(s.mine_ticks() * 3)
	s.set_mining(null)
	near(BIN)
	expect(s.teach_robot(1, [{"k":"mine", "c":FIELD, "p":start, "n":3},
			{"k":"feed", "c":BIN, "p":s.player}]), "Visa lagret")
	check(s.first_steps.has("taught") and Advisor.apprentice_tip(s).is_empty(), "Rådet försvinner efter inlärning")
	wait_for(func(): return stock(BIN, "metall") >= 6, 60, "två egna vändor")
	note("Lärlingen har lämnat metall två gånger")

func improve() -> void:
	supply("plat", 75)
	supply("trad", 20)
	supply("motor", 6)
	belt(BIN + Vector2i.RIGHT)
	line("plat", BIN + Vector2i(2, 0))
	belt(BIN + Vector2i(4, 0))
	depot(APPRENTICE_PLATES)
	wind(BIN + Vector2i(3, -2))
	wait_for(func(): return stock(APPRENTICE_PLATES, "plat") > 0, 30, "plåt av lärlingens metall")
	if failed:
		return
	save_view("copies")
	s.open_module(recipes.plat)
	expect(s.remove_at("bench", 0, 1), "Byt bandet mot en delare")
	bench({"kind":"splitter"}, 0, 1)
	bench({"kind":"belt"}, 0, 2)
	machine("press", 1, 2, "plat")
	bench({"kind":"belt"}, 2, 2)
	bench({"kind":"belt"}, 3, 2, 0)
	save_view("before-wave")
	expect(s.reseal("update"), "Publicera en andra press")
	wait_for(func(): return s.first_steps.has("wave"), 60, "båda kopiorna uppdaterade")
	check(s.world.at(47, 28).version == 2 and s.world.at(32, 8).version == 2, "Båda linjerna kör version två")
	if failed:
		return
	var message := preload("res://scripts/workshop_note.gd").describe(s, {"kind":"first_wave", "module":recipes.plat, "version":2})
	check(message.product == "plat" and message.detail.contains("30 → 60/min"), "Ändringen ska visa kapacitet per kopia")
	note("Två plåtlinjer uppdaterade   " + message.detail)
