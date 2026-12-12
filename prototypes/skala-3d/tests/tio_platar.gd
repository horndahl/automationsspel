extends SceneTree
## Kör från spelmappen med godot --headless --path . -s res://tests/tio_platar.gd
## Återanvänder jordens malm, el och band. Ingen spelarsparning, landningsscen eller ny spelregel.
const B = preload("res://scripts/sim/balance.gd")
const Demo = preload("res://scripts/demo.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const A := Vector2i(29, 9)
const B_SITE := Vector2i(43, 29)

func _init() -> void:
	var normal := _run(true, true)
	var no_build_material := _run(false, true)
	var no_second_input := _run(true, false)
	var passed := normal and no_build_material and no_second_input
	print("TIO PLÅTAR ", "OK" if passed else "FEL")
	quit(0 if passed else 1)

func _run(feed_a: bool, feed_b: bool) -> bool:
	var s = Demo.bench_phase()
	s.order_idx = 3
	s.unlocks.append_array(["robot", "mall"])
	var g := Grid.new()
	for i in 10:
		g.add(Grid.make_machine("press", i, 1, 1) if i == 1 else Grid.make_belt(i, 1, 1))
	Demo.load_bench(s, false, {"entities": g.entities, "ports": [
		{"edge": 3, "offset": 1, "dir": "in", "item": "metall"},
		{"edge": 1, "offset": 1, "dir": "out", "item": null}]})
	var seal: Dictionary = s.seal("Start")
	if not seal.has("module_id"):
		return false

	# Landarens fasta utrustning i försöket. Två lokala borrar, el, tomma lager och anslutningar.
	s.store = {"plat": 200, "trad": 100, "motor": 10}
	s.free_copies = 0
	for p in [A, B_SITE]:
		if s.build("floor", {"kind": "drill"}, p.x, p.y, 1, false) != null:
			return false
		s.world.add(Grid.make_power("sol", p.x + 4, p.y - 2))
		s.world.add(Grid.make_sink(p.x + 12, p.y, 0, "depot"))
		if (p == A and feed_a) or (p == B_SITE and feed_b):
			Demo.line(s, [p + Vector2i(2, 0), p + Vector2i(4, 0)])
	if s.place_copy(seal.module_id, 35, 9, 0, false) != null:
		return false
	s.world.add(Grid.make_belt(34, 9, 1))
	s.world.add(Grid.make_belt(40, 9, 1))
	s.player = Vector2(39.5, 15.5)
	if s.buy_robot(41, 12) != null or s.save_template(34, 9, 40, 12, "Start") != null:
		return false
	if s.template_cost(s.templates[0]) != {"plat": 16}:
		return false
	s.player = Vector2(47.5, 34.5)
	if s.stamp("t1", 48, 29) != null or s.sites.size() != 3:
		return false

	# Från och med nu sker allt utan styrning, påfyllning eller fria kopior.
	s.player = B.PLAYER_START
	s.store = {}
	var first = s.world.at(41, 9)
	var other = s.world.at(55, 29)
	if not first.get("inv", {}).is_empty() or not other.get("inv", {}).is_empty():
		return false
	var built := -1
	var delivered := -1
	for tick in B.TPS * 180:
		s.tick()
		if built < 0 and s.sites.is_empty():
			built = tick + 1
		if int(other.get("inv", {}).get("plat", 0)) >= 10:
			delivered = tick + 1
			break
	print("Matning A/B ", feed_a, "/", feed_b, "   Byggd ", _time(built), "   Tio plåtar från B ", _time(delivered))
	if s.free_copies != 0 or not s.store.is_empty():
		return false
	if not feed_a:
		return built < 0 and s.world.at(49, 29) == null and delivered < 0
	var copy = s.world.at(49, 29)
	if built < 0 or copy == null or copy.kind != "instance" or copy.module_id != seal.module_id:
		return false
	return delivered > built if feed_b else delivered < 0 and int(first.get("inv", {}).get("plat", 0)) > 10

func _time(ticks: int) -> String:
	return "–" if ticks < 0 else "%.2f s" % (float(ticks) / B.TPS)
