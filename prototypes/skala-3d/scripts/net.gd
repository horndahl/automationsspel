extends Node
## Nätspel: upp till fyra spelare i samma värld.
## Värden är klockan: den kör varje steg och skickar stegets kommandon till gästerna, som kör samma
## kommandon på samma steg. Världen skickas en gång när en gäst ansluter. Var 40:e steg jämförs en
## kontrollsumma; skiljer den sig hämtar gästen världen på nytt.
## Allt som ändrar världen går som kommandon (Game.exec_cmd). Gubbarnas och bilarnas lägen skickas
## vid sidan av och påverkar inte reglerna. Ryggsäcken, forskningen och ritbordet är gemensamma.
## Bara värden sparar. Startas från panelen Tillsammans (P), eller för kontroll med
## `-- --host`, `-- --host=lan` och `-- --join[=adress]`, som aldrig sparar.

const Game = preload("res://scripts/sim/game.gd")
const Models = preload("res://scripts/models.gd")
const B = preload("res://scripts/sim/balance.gd")

const PORT := 3220
const SUM_EVERY := 40
const MAX_GUESTS := 3
const CFG := "user://skala3d_nat.cfg"

var main
var active := false
var is_host := false
var joined := false # jag har världen och kan spela
var _local_speed := 1
var my_name := B.t("Player")
var last_addr := ""
var host_name := ""
var peers := {} # värden: peer-id -> namn, för gäster som har fått världen
var pending := [] # värden: kommandon som körs på nästa steg
var steps := [] # gästen: steg från värden som inte är körda än
var remote := {} # peer-id -> {"name", "pos", "facing", "moving", "bench", "in_car", "car", "node", "car_node", "label", "phase"}
var sums_ok := 0
var sums_bad := 0
var resyncs := 0
var cmds_run := 0
var cmds_ok := 0
var note := ""
var last_step_ms := 0
var label: Label
var pos_t := 0.0
var sent_fleet := []
var fleets := {} # spelare -> senast parkerade fordon, uppdateras vid byte
var demo_n := 0
var rev := 0 # ökar när listan över spelare ändras (för panelen)

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	label = Label.new()
	label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.position.y = 52
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color("ffe14a"))
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	layer.add_child(label)
	multiplayer.peer_disconnected.connect(_on_peer_gone)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func():
		if active:
			main.net_ended(B.t("Could not connect to %s. Check the address and that the host has started.") % last_addr))
	multiplayer.server_disconnected.connect(func():
		if active:
			main.net_ended(B.t("The host quit, or the connection was lost.")))
	var cf := ConfigFile.new()
	if cf.load(CFG) == OK:
		my_name = clean_name(str(cf.get_value("nat", "namn", my_name)), my_name)
		last_addr = str(cf.get_value("nat", "adress", ""))

func save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.set_value("nat", "namn", my_name)
	cf.set_value("nat", "adress", last_addr)
	cf.save(CFG)

static func clean_name(nm: String, fallback := "Guest") -> String:
	nm = nm.strip_edges().replace("\n", " ").left(16)
	return nm if nm != "" else fallback

## Reglernas version: båda måste köra samma regler, annars går världarna isär.
static func version() -> int:
	var t := ""
	for f in ["balance", "game", "grid", "seal_plan", "exploration", "freight", "distribution", "robot_path", "pack_van"]:
		t += FileAccess.get_file_as_string("res://scripts/sim/%s.gd" % f).replace("\r", "")
	return (t + FileAccess.get_sha256(Game.TERRAIN_PATH)).hash()

## Datorns adresser i det lokala nätverket, för att visa för den som ska ansluta.
static func local_addresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.split(".")[1]) >= 16 and int(a.split(".")[1]) <= 31):
			out.append(a)
	return out

func my_id() -> int:
	return multiplayer.get_unique_id() if active else 0

## Namnen på alla som är med, jag först.
func players() -> Array:
	var out := [my_name]
	for id in remote:
		out.append(remote[id].name)
	if is_host:
		for id in peers:
			if not remote.has(id):
				out.append(peers[id])
	return out

## Startar som värd. "" om det gick, annars ett felmeddelande.
func start_host(lan: bool) -> String:
	if active:
		return B.t("You are already in a network game.")
	var peer := ENetMultiplayerPeer.new()
	if not lan:
		peer.set_bind_ip("127.0.0.1") # bara den här datorn
	var e := peer.create_server(PORT, MAX_GUESTS)
	if e != OK:
		return B.t("Could not start as host on port %d. Is another game already hosting on this computer?") % PORT
	multiplayer.multiplayer_peer = peer
	active = true
	is_host = true
	joined = true
	host_name = my_name
	note = ""
	main.s.net_mode = true
	main.s.me = 1
	rev += 1
	return ""

## Ansluter till en värd. "" om försöket kom igång, annars ett felmeddelande.
func start_join(addr: String) -> String:
	if active:
		return B.t("You are already in a network game.")
	addr = addr.strip_edges()
	if addr == "":
		return B.t("Type the host's address first.")
	var peer := ENetMultiplayerPeer.new()
	var e := peer.create_client(addr, PORT)
	if e != OK:
		return B.t("The address %s can't be used.") % addr
	multiplayer.multiplayer_peer = peer
	last_addr = addr
	_local_speed = main.speed
	active = true
	is_host = false
	joined = false
	note = B.t("Connecting to %s …") % addr
	main.s.net_mode = true
	rev += 1
	return ""

func stop() -> void:
	if not active:
		return
	if not is_host:
		main.speed = _local_speed
		main.paused = false
	active = false
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for id in remote.keys():
		_drop_remote(id)
	is_host = false
	joined = false
	peers = {}
	pending = []
	steps = []
	note = ""
	main.s.net_mode = false
	main.s.me = 0
	main.s.garage = 0
	sent_fleet = []
	fleets.clear()
	main.s.outbox = []
	rev += 1

# ---------- värden ----------

@rpc("any_peer", "call_remote", "reliable")
func _hello(nm: String, ver: int) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if ver != version():
		_refuse.rpc_id(id, B.t("You have different versions of the game. Get the same version, both of you, and try again."))
		return
	nm = clean_name(nm)
	var taken := [my_name] + peers.values()
	var base := nm
	var n := 2
	while nm in taken:
		nm = "%s %d" % [base.left(13), n]
		n += 1
	peers[id] = nm
	rev += 1
	_send_world(id)
	_publish_fleet.rpc_id(id, 1, _pack_fleet(main.s.cars))
	for other in fleets:
		if other != id:
			_publish_fleet.rpc_id(id, other, _pack_fleet(fleets[other]))
	main.hud.push_message(B.t("%s has joined the game.") % nm)

## Hela världen, binärt och packat. Stegen efter det kommer i ordning på samma kanal.
func _send_world(id: int) -> void:
	var raw: PackedByteArray = main.s.to_bytes()
	_world.rpc_id(id, raw.compress(FileAccess.COMPRESSION_ZSTD), raw.size(), peers[id], my_name)

func _on_peer_gone(id: int) -> void:
	if is_host and peers.has(id):
		main.hud.push_message(B.t("%s has left the game.") % peers[id])
		peers.erase(id)
		rev += 1
	_drop_remote(id)

## Kommandona som ska köras före nästa steg.
func take_cmds() -> Array:
	var s = main.s
	if not s.pack_vans.is_empty() and s.tick_n % 6 == 0:
		for owner in s.pack_vans:
			var v: Dictionary = s.pack_vans[owner]
			var id = 1 if is_same(owner, 0) else peers.find_key(owner)
			var online: bool = id == 1 or (id != null and remote.has(id))
			var at: Vector2 = s.player if id == 1 else (remote[id].pos if online else v.meet)
			if v.online != online or (online and at.distance_to(v.meet) >= 0.5):
				pending.append({"op":"pack_track", "a":[online], "pos":at, "garage":owner,
					"from":id if online else 1, "car":false})
	var c := pending
	pending = []
	return c

## Anropas av värden efter varje steg.
func sent_step(cmds: Array) -> void:
	var tick: int = main.s.tick_n
	var sum := 0
	if tick % SUM_EVERY == 0:
		sum = main.s.checksum()
		if main.args.has("netdemo"):
			print("NET värd steg=%d summa=%d" % [tick, sum])
			_dump("host", tick)
	for id in peers:
		_step.rpc_id(id, tick, cmds, sum)

@rpc("any_peer", "call_remote", "reliable")
func _cmd(c: Dictionary) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if peers.has(id) and pending.size() < 2000 and Game.valid_cmd(c):
		c.from = id
		c.garage = peers[id] # värden sätter ägaren
		pending.append(c)

@rpc("any_peer", "call_remote", "reliable")
func _need_world() -> void:
	if is_host:
		var id := multiplayer.get_remote_sender_id()
		if peers.has(id):
			resyncs += 1
			_send_world(id)

## Bara vid köp, parkering, byte eller anslutning. Den rörliga bilen
## fortsätter med positionstrafiken, oavsett hur många som står parkerade.
static func _pack_fleet(cars: Array) -> PackedVector3Array:
	var packed := PackedVector3Array()
	for c in cars:
		packed.append(Vector3(c.x, c.y, c.dir))
	return packed

func _store_fleet(id: int, packed: PackedVector3Array) -> void:
	var list := []
	for p in packed:
		list.append({"x": p.x, "y": p.y, "dir": p.z})
	fleets[id] = list
	if remote.has(id):
		remote[id].shown = 0
	if is_host and peers.has(id) and main.s.crew.has(peers[id]):
		main.s.crew[peers[id]].cars = list

@rpc("any_peer", "call_remote", "reliable")
func _park(packed: PackedVector3Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_host or not peers.has(id):
		return
	for p in packed:
		if not p.is_finite() or not B.in_world(floori(p.x), floori(p.y)):
			return
	_store_fleet(id, packed)
	for other in peers:
		if other != id:
			_publish_fleet.rpc_id(other, id, packed)

@rpc("authority", "call_remote", "reliable")
func _publish_fleet(id: int, packed: PackedVector3Array) -> void:
	_store_fleet(id, packed)

## En gästs läge: [x, y, riktning, går, vid ritbordet, i bilen, bilen eller null].
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _pos(d: Array) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if not peers.has(id) or not _valid_pos(d):
		return
	_set_remote(id, peers[id], d)
	var list: Array = fleets.get(id, [])
	var no: int = d[6][3] if d[6] != null else 1
	if d[6] != null:
		if no > list.size():
			return # vänta in den tillförlitliga fordonslistan
		list[no - 1] = _car_of(d[6])
	main.s.crew[peers[id]] = {"pos": Vector2(d[0], d[1]), "cars": list, "car_no": no, "in_car": d[5] and d[6] != null}

static func _valid_pos(d: Array) -> bool:
	if d.size() != 7:
		return false
	for i in 3:
		if typeof(d[i]) != TYPE_FLOAT or is_nan(d[i]) or is_inf(d[i]):
			return false
	for i in range(3, 6):
		if typeof(d[i]) != TYPE_BOOL:
			return false
	if d[6] != null:
		if typeof(d[6]) != TYPE_ARRAY or d[6].size() != 4 or typeof(d[6][3]) != TYPE_INT or d[6][3] < 1:
			return false
		for i in 3:
			var v = d[6][i]
			if typeof(v) != TYPE_FLOAT or is_nan(v) or is_inf(v):
				return false
	return true

static func _car_of(a):
	return null if a == null else {"x": a[0], "y": a[1], "dir": a[2]}

# ---------- gästen ----------

func _on_connected() -> void:
	main.s.me = multiplayer.get_unique_id()
	_hello.rpc_id(1, my_name, version())

@rpc("authority", "call_remote", "reliable")
func _refuse(why: String) -> void:
	main.net_ended(why)

@rpc("authority", "call_remote", "reliable")
func _world(data: PackedByteArray, size: int, nm: String, host: String) -> void:
	var g = Game.from_bytes(data.decompress(size, FileAccess.COMPRESSION_ZSTD)) if size > 0 and size < 64000000 else null
	if g == null:
		main.net_ended(B.t("The host's world could not be read. You probably have different versions of the game."))
		return
	var first := not joined
	if first:
		# gubben är min egen. Har jag varit med förut står jag där jag stod; annars bredvid värden.
		my_name = nm
		host_name = host
		var rec = g.crew.get(nm)
		if rec != null:
			g.player = rec.pos
			if rec.has("cars"):
				g.cars = rec.cars.duplicate(true)
				g.car_no = clampi(rec.get("car_no", 1), 1, maxi(1, g.cars.size()))
			else:
				g.car = rec.car
			g.in_car = rec.in_car and g.car != null
		else:
			var at: Vector2 = g.player
			for o in [Vector2(1.5, 1.0), Vector2(-1.5, 1.0), Vector2(1.5, -1.0), Vector2(-1.5, -1.0), Vector2(0, 2.0), Vector2(0, -2.0)]:
				if not g._blocked(at + o):
					at += o
					break
			g.player = at
			g.car = null
			g.in_car = false
	else:
		g.player = main.s.player
		g.cars = main.s.cars
		g.car_no = main.s.car_no
		g.in_car = main.s.in_car
	g.garage = my_name
	g.sync_trucks()
	g.net_mode = true
	g.me = multiplayer.get_unique_id()
	steps = []
	joined = true
	note = ""
	last_step_ms = Time.get_ticks_msec()
	rev += 1
	main.adopt(g, not first)
	if first:
		main.hud.push_message(B.t("You have joined %s's world.") % host)

@rpc("authority", "call_remote", "reliable")
func _step(tick: int, cmds: Array, sum: int) -> void:
	steps.append({"tick": tick, "cmds": cmds, "sum": sum})
	last_step_ms = Time.get_ticks_msec()

## Hastigheten följer med positionerna även när värden pausar och inga steg skickas.
@rpc("authority", "call_remote", "unreliable_ordered")
func _crowd(list: Array, rate: int, paused: bool) -> void:
	if not joined:
		return
	if rate in [1, 2, 4] and (main.speed != rate or main.paused != paused):
		main.speed = rate
		main.paused = paused
		main.hud.refresh_top()
	var seen := {}
	for it in list:
		seen[it[0]] = true
		_set_remote(it[0], it[1], it[2])
	for id in remote.keys():
		if not seen.has(id):
			_drop_remote(id)

## Stegen gästen ska köra den här bilden.
func take_steps() -> Array:
	var n := mini(steps.size(), 80)
	var out := steps.slice(0, n)
	steps = steps.slice(n)
	return out

## Anropas av gästen efter varje kört steg.
func verify(st: Dictionary) -> void:
	if st.sum == 0 or main.s.tick_n != st.tick:
		if main.s.tick_n != st.tick:
			_bad("steg %d mot %d" % [main.s.tick_n, st.tick])
		return
	var mine: int = main.s.checksum()
	if main.args.has("netdemo"):
		print("NET gäst steg=%d summa=%d" % [st.tick, mine])
		_dump("join", st.tick)
	if mine == st.sum:
		sums_ok += 1
	else:
		_bad("kontrollsumman skiljer sig på steg %d" % st.tick)

func _dump(who: String, tick: int) -> void:
	if main.args.netdemo == "1":
		return
	var f := FileAccess.open("%s/dump_%s_%d.txt" % [main.args.netdemo, who, tick], FileAccess.WRITE)
	if f:
		f.store_string(var_to_str(main.s.net_state()))

func _bad(why: String) -> void:
	sums_bad += 1
	resyncs += 1
	print("NET ur takt: ", why)
	steps = []
	_need_world.rpc_id(1)

# ---------- alla ----------

## Skickar ett kommando från den här spelaren. null om det gick iväg, annars ett felmeddelande.
func send(c: Dictionary):
	if not joined:
		return B.t("Not connected yet.")
	c.pos = main.s.player
	c.car = main.s.in_car
	c.vehicle = main.s.car_no
	if is_host:
		c.garage = 0
		c.from = 1
		pending.append(c)
	else:
		_cmd.rpc_id(1, c)
	return null

func _my_pos() -> Array:
	var s = main.s
	return [s.player.x, s.player.y, float(main.facing), main.move_blend > 0.3, main.view == "bench", s.in_car,
		null if s.car == null else [float(s.car.x), float(s.car.y), float(s.car.dir), s.car_no]]

func _set_remote(id: int, nm: String, d: Array) -> void:
	if not remote.has(id):
		var n: Node3D = Models.inst("player")
		main.add_child(n)
		n.position = Vector3(d[0], 0, d[1])
		var l := Label3D.new()
		l.position = Vector3(0, 2.3, 0)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 48
		l.pixel_size = 0.006
		l.outline_size = 12
		l.modulate = Color("ffe14a")
		l.no_depth_test = true
		main.add_child(l)
		remote[id] = {"node": n, "label": l, "car_node": null, "phase": 0.0, "parked": {}, "shown": 0}
		rev += 1
	var r: Dictionary = remote[id]
	if r.get("name", "") != nm:
		rev += 1
	r.name = nm
	r.pos = Vector2(d[0], d[1])
	main.s.exploration.reveal(r.pos)
	r.facing = d[2]
	r.moving = d[3]
	r.bench = d[4]
	r.in_car = d[5]
	r.car = d[6]
	if r.car != null and fleets.has(id) and r.shown != r.car[3] and r.car[3] <= fleets[id].size():
		var owner = 0 if id == 1 else nm
		r.shown = r.car[3]
		r.bed_key = Game.bed_key(owner, r.shown)
		r.axle = Vector2.INF
		main.update_parking(r.parked, fleets[id], r.shown, owner)
		if r.car_node != null:
			r.car_node.position = Vector3(r.car[0], 0, r.car[1])
			r.car_node.rotation.y = r.car[2]

func _drop_remote(id: int) -> void:
	fleets.erase(id)
	if remote.has(id):
		main.clear_parking(remote[id].parked)
		remote[id].node.queue_free()
		remote[id].label.queue_free()
		if remote[id].car_node != null:
			remote[id].car_node.queue_free()
		remote.erase(id)
		rev += 1

func update(dt: float) -> void:
	if not active:
		label.text = ""
		return
	# lägena, 20 gånger i sekunden: gästerna till värden, värden till alla
	pos_t += dt
	if pos_t >= 0.05 and joined:
		pos_t = 0.0
		var s = main.s
		var key := [s.get_instance_id(), s.cars.size(), s.car_no, s.in_car]
		if key != sent_fleet:
			sent_fleet = key
			var packed := _pack_fleet(s.cars)
			if is_host:
				for id in peers:
					_publish_fleet.rpc_id(id, 1, packed)
			else:
				_park.rpc_id(1, packed)
		if is_host:
			for id in peers:
				var list := [[1, my_name, _my_pos()]]
				for o in remote:
					if o != id:
						var r: Dictionary = remote[o]
						list.append([o, r.name, [r.pos.x, r.pos.y, r.facing, r.moving, r.bench, r.in_car, r.car]])
				_crowd.rpc_id(id, list, main.speed, main.paused)
		else:
			_pos.rpc_id(1, _my_pos())
	# de andras gubbar och bilar
	for id in remote:
		var r: Dictionary = remote[id]
		var n: Node3D = r.node
		n.position = n.position.lerp(Vector3(r.pos.x, 0, r.pos.y), minf(1.0, dt * 14.0))
		n.rotation.y = lerp_angle(n.rotation.y, r.facing, minf(1.0, dt * 12.0))
		n.visible = not r.in_car
		r.phase += dt * 10.5 * main.speed if r.moving and not main.paused else 0.0
		var sw: float = sin(r.phase) * 0.6 if r.moving else 0.0
		for pr in [["LegL", sw], ["LegR", -sw], ["ArmL", -sw * 0.7], ["ArmR", sw * 0.7]]:
			var part: Node3D = n.find_child(pr[0], true, false)
			if part:
				part.rotation.x = lerp(part.rotation.x, float(pr[1]), minf(1.0, dt * 14.0 * main.speed))
		var l: Label3D = r.label
		l.text = r.name + (B.t(" · drawing") if r.bench else "")
		var cargo = main.s.beds.get(r.get("bed_key"))
		var box := Game.is_box(cargo)
		l.position = n.position + Vector3(0, (3.45 if box else 2.6) if r.in_car else 2.3, 0)
		if r.car == null:
			if r.car_node != null:
				r.car_node.visible = false
		else:
			if r.car_node != null and r.car_node.has_meta("box_truck") != box:
				r.car_node.hide()
				r.car_node.queue_free()
				r.car_node = null
			if r.car_node == null:
				r.car_node = main.vehicle_model(cargo)
				main.add_child(r.car_node)
				r.car_node.position = Vector3(r.car[0], 0, r.car[1])
				r.car_node.rotation.y = r.car[2]
			var cn: Node3D = r.car_node
			cn.visible = cargo == null or not cargo.has("driver_id")
			cn.position = cn.position.lerp(Vector3(r.car[0], 0, r.car[1]), minf(1.0, dt * 14.0))
			cn.rotation.y = lerp_angle(cn.rotation.y, r.car[2], minf(1.0, dt * 12.0))
			if r.shown == r.car[3]:
				main.update_remote_trailer(r)
			var drv: Node3D = cn.find_child("Driver", true, false)
			if drv:
				drv.visible = r.in_car
	if main.args.has("netdemo"):
		_demo()
	label.text = status()

## En rad om läget, för skärmen.
func status() -> String:
	if not active:
		return ""
	if is_host:
		return B.t("Together · you are the host · %s") % (B.t("waiting for guests") if peers.is_empty() else B.t("%d joined") % peers.size())
	if not joined:
		return note
	var t := B.t("Together · at %s") % host_name
	if Time.get_ticks_msec() - last_step_ms > 1500:
		t += B.t(" · the host has paused")
	if sums_bad > 0:
		t += B.t(" · fetched the world again %d times") % sums_bad
	return t

func stats() -> String:
	return "NET %s steg=%d kommandon=%d lyckade=%d kontroll_ok=%d kontroll_fel=%d omsynk=%d poster=%d band=%d bänk=%d moduler=%d andra_gubbar=%d ryggsäck=%d" % [
		"värd" if is_host else "gäst", main.s.tick_n, cmds_run, cmds_ok, sums_ok, sums_bad, resyncs, main.s.world.entities.size(), main.s.world.entities.filter(func(e): return e.kind == "belt").size(),
		main.s.bench.grid.entities.size(), main.s.library.size(), remote.size(), hash(main.s.store)]

# ---------- --netdemo: båda spelar utan mus, för kontroll ----------

func _free_cell(from_far: bool):
	var s = main.s
	var r := range(2, -3, -1) if from_far else range(-2, 3)
	for dy in r:
		for dx in r:
			var x: int = int(s.player.x) + dx
			var y: int = int(s.player.y) + dy
			if s.world.is_free(x, y, 1, 1) and s.ore_at(x, y) == null and not s.covers_player(x, y, 1, 1):
				return Vector2i(x, y)
	return null

## Början på en ledig rad med n rutor inom räckhåll.
func _free_row(n: int):
	var s = main.s
	for dy in [3, -3, 2, -2, 4, -4, 1, -1, 5, -5]:
		for dx in range(-5, 3):
			var x: int = int(s.player.x) + dx
			var y: int = int(s.player.y) + dy
			var ok := true
			for i in n:
				if not s.world.is_free(x + i, y, 1, 1) or s.ore_at(x + i, y) != null or not s.in_reach(x + i, y):
					ok = false
			if ok:
				return Vector2i(x, y)
	return null

func _demo() -> void:
	if not joined or (is_host and peers.is_empty()):
		return
	demo_n += 1
	var s = main.s
	var c = _free_cell(not is_host)
	if c == null:
		return
	if main.args.has("leave") and demo_n == 345:
		main.leave_net()
		print("NET lämnat: sparar=%s steg=%d poster=%d fas=%s plats=%s" % [main.saving, main.s.tick_n, main.s.world.entities.size(), main.s.phase, main.s.player])
		return
	if is_host:
		match demo_n:
			60: main.act("build", ["floor", {"kind": "belt"}, c.x, c.y, 1])
			150: main.act("build", ["floor", {"kind": "power", "ptype": "pole"}, c.x, c.y, 0])
			170: main.act("start_research", [B.RESEARCH[0].id])
			190: main.act("queue_craft", ["plat", 2])
			230: main.act("build", ["bench", {"kind": "belt"}, 1, 0, 1])
			300: main.do_seal() # gästen har öppnat en modul och ändrat den: det här blir en förhandsvisning
			330: main.resolve_preview("fork")
	else:
		match demo_n:
			1: print("NET med: namn=%s plats=%s bil=%s" % [my_name, s.player, s.car != null])
			20:
				# drar fyra band med musens egna funktioner
				var row = _free_row(4)
				print("NET drar band från %s, band före=%d" % [row, s.world.entities.filter(func(e): return e.kind == "belt").size()])
				if row != null:
					main.set_tool({"kind": "belt"})
					main.left_press(row)
					main.drag_to(row + Vector2i(3, 0))
					main.drag = null
					main.set_tool({"kind": "select"})
			39: print("NET band efter=%d" % s.world.entities.filter(func(e): return e.kind == "belt").size())
			40:
				main.act("build", ["floor", {"kind": "belt"}, c.x, c.y, 2])
				main.act("build", ["floor", {"kind": "belt"}, c.x, c.y, 2]) # nekas: upptaget
			100: main.act("build", ["floor", {"kind": "splitter"}, c.x, c.y, 3])
			120: main.buy_vehicle()
			140: main.act("mine", [Vector2i(c.x, c.y)]) # nekas tyst: ingen malm där
			200:
				# river sitt första band igen
				for e in s.world.entities:
					if e.kind == "belt" and e.rot == 2 and Vector2(e.x, e.y).distance_to(s.player) < 4.0:
						main.act("remove_at", ["floor", int(e.x), int(e.y)])
						break
			210:
				if not s.library.is_empty():
					main.act("open_module", [s.library[0].id])
			250: main.act("set_frame", [s.bench.frame.x + 1, s.bench.frame.y])
			260: main.act("build", ["bench", {"kind": "belt"}, 0, 0, 2])
		if demo_n > 60 and demo_n < 110:
			s.player.x -= 0.02 # gästen går en bit, så att värden ser hen röra sig
