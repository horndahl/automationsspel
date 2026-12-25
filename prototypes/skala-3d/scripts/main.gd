extends Node3D
## Skala 3D. Världen, bänkens insida, kamera, gubbe, inmatning, ljud och sparning.
## HUD:en finns i hud.gd. Argument efter `--`: --demo[=golv|bank], --new, --selftest, --shot=fil.png, --frames=N, --zoom=Z, --yaw=grader.

const B = preload("res://scripts/sim/balance.gd")
const Grid = preload("res://scripts/sim/grid.gd")
const Game = preload("res://scripts/sim/game.gd")
const Demo = preload("res://scripts/demo.gd")
const Models = preload("res://scripts/models.gd")
const Workshop = preload("res://scripts/workshop.gd")
const BoxTruck = preload("res://scripts/box_truck.gd")
const FieldRig = preload("res://scripts/field_rig.gd")
const GridView = preload("res://scripts/grid_view.gd")
const SealView = preload("res://scripts/seal_view.gd")
const InstanceView = preload("res://scripts/instance_view.gd")
const Scenery = preload("res://scripts/scenery.gd")
const GroundTracks = preload("res://scripts/ground_tracks.gd")
const Daylight = preload("res://scripts/daylight.gd")
const Icons = preload("res://scripts/icons.gd")
const Hud = preload("res://scripts/hud.gd")
const GROUND_SHADER := preload("res://shaders/ground.gdshader")
const SKY_SHADER := preload("res://shaders/sky.gdshader")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")
const Audio = preload("res://scripts/audio.gd")
const Net = preload("res://scripts/net.gd")
const Robot = preload("res://scripts/robot.gd")
const Carrier = preload("res://scripts/carrier.gd")

const SAVE_PATH := "user://skala3d.sav"
const LANG_CFG := "user://skala3d_sprak.cfg" # valt språk; skrivs bara när spelaren byter i inställningarna
const BACKUP_PATH := "user://skala3d.fore-natspel.sav" # kopia av sparningen från precis innan du blev värd
const BENCH_ORIGIN := Vector3(28, 0, B.WORLD_Y0 - 900) # bänkens insida ritas långt norr om världen, bortom bergen (som når 180 rutor utanför kanten)
const DX := [0, 1, 0, -1]
const DY := [-1, 0, 1, 0]

var s # Game
var args := {}
const MINI_CFG := "user://skala3d_karta.cfg"
const ADVISOR_CFG := "user://skala3d_radgivare.cfg"
var advisor_on := true
var return_stamp := 0 # tid på källfilen, bara tills spelaren fortsätter
var mini_zoom := Hud.MINI_DEFAULT
var saving := true
var acc := 0.0
var speed := 1
var _seen_landing := -1
var paused := false
var frame_n := 0
var save_timer := 0.0
var save_thread: Thread = null
const SAVE_INTERVAL := 10.0
const SAVE_FRAME_USEC := 7500 # lämnar plats för kopiering och rendering
var slow_max := 0.0
var slow_n := 0
var proc_sum := 0.0 # skriptens tid per bild, för --shot
var proc_max := 0.0
var sim_sum := 0.0 # därav simuleringen
var sim_cut := 0 # bilder där simuleringens tidsbudget tog slut
var sim_ticks0 := -1
const SIM_BUDGET_USEC := 5000

# vy och verktyg
var view := "floor" # floor | bench
const Planner = preload("res://scripts/path_planner.gd")
var _manual_cell = null
var _snap_key := []
var _snap_dir := 0
var tool := {"kind": "select"}
var rot := 1
var recipe := "motor"
var sorter_filter := "metall"
var fluid_part := "ror" # vilken del vätskeverktyget bygger
var inport_item := "metall"
var selected_id := -1
var drag = null # {"kind": "build"|"remove", "last": Vector2i}
var selected_robot := -1 # lärlingen som är vald i världen
var issue_focus := {} # separat kameramål, ger aldrig rätt att bygga på distans
var watch_robot := -1 # lärlingen som kameran följer i stället för gubben (från lärlingsfönstret)
var remote_cam = null # Vector2 när kameran tittar på en utpost via fältrelä (gubben står kvar)
var haul_ring: MeshInstance3D
var relay_rings_root: Node3D = null
var relay_rings_key := ""
var ghost_relay_ring: MeshInstance3D = null
var _remote_hint_ms := 0
var _site_refresh_pending := false
var teach = null # {"robot": id, "steps": []} medan jag visar en syssla
var robot_nodes := {} # id -> Node3D
var _robot_clock := 0.0
var selected_carrier := -1 # bäraren som är vald i världen
var route_rec = null # {"carrier": id eller -1 för en ny, "steps": [], "last": Vector2} medan jag kör en rutt
var deliveries := preload("res://scripts/delivery_view.gd").new()
var carrier_nodes := {} # id -> {"n": Node3D, "key": int}
var route_root: Node3D = null # rutten utritad på marken
var route_key := ""
var undo := [] # kommandon grupperade efter musdrag
var redo := []
var undo_pending := {} # "vy|x|y" -> {"id", "cmd"} tills rivningen har gått igenom
var undo_gesture := 0 # ett högerdrag är en gest: Ctrl+Z ställer tillbaka hela draget
var undo_hint := false
var mouse_down := false
var _pickup_pending := false # högst ett obesvarat plockkommando i nätspel
var _pickup_from := Vector3.ZERO
var hover = null # Vector2i i aktiv vy
var preview = null # förhandsvisning av omförsegling
var _preview_rev := -1
var _seal_thread: Thread
var _seal_job: Game.SealPlan
var _seal_name := ""
var _seal_view: SealView

# kamera
var camera: Camera3D
var yaw := 0.0
var yaw_target := 0.0
var zoom := 1.0
var zoom_target := 1.0
var floor_zoom := 1.0
var bench_zoom := 1.0
var focus := Vector3.ZERO
var ground_corners := PackedVector2Array() # den synliga markytan på minikartan
var mid_drag := false

# noder
var world_view
var bench_view
var bench_root: Node3D
var worktop: MeshInstance3D
var bench_table: Node3D
var bench_key := ""
var motor_hints := false
var _hint_root: Node3D
var _hint_rev := -1
var wb_markers: Node3D
var chore_markers: Node3D # numrerade skyltar i världen: där den visade sysslans steg sker
var chore_markers_key := ""
const CHORE_LABELS := ["text", "nummer", "av"]
var chore_labels := "text" # sysslans markeringar i världen: nummer med text, bara nummer, eller inga alls
var wb_key := ""
var player_node: Node3D
var player_parts := {}
var walk_phase := 0.0
var facing := 0.0
var ghost: Node3D
var mark = null # ritningsstämpeln: området som dras ut, {"a": Vector2i, "b": Vector2i}
var mark_box: MeshInstance3D
var stamp_ghost: Node3D # spökbilden av mallen man håller i handen
var stamp_ghost_key := ""
var stamp_shape := {}
var stamp_fit_key := []
var stamp_fit_count := 0
var site_root: Node3D # byggplatserna i världen
var site_key := ""
var site_mat: StandardMaterial3D
var ghost_key := ""
var build_hint := ""
var build_contacts := PackedVector3Array()
var preview_power := false
var build_error := false
var build_risk := false
var _road_area := Rect2i()
var _road_check := 0
var _road_hint := ""
var build_frame: MeshInstance3D
var selected_frame: MeshInstance3D
var _selection_key := Vector3i.ZERO
var ghost_arrow: Node3D
# bilen
var car_node: Node3D
var truck_bed: Node3D # flaket bakom bilen, när den är en lastbil
var truck_bed_key := -1
var car_parts := {}
var car_facing := 0.0
var car_last := Vector3.ZERO
var car_body_base := Vector3.ZERO
var car_zoom := 1.0
var car_dust_t := 0.0
var car_hint: Label3D
var car_lights := []
var ghost_ports: Node3D # in- och utgångar på det man håller på att ställa ut
var ghost_ports_key := ""
var inlet_preview: MeshInstance3D
var storage_gates := []
var _storage_hover := []
var _storage_layout := ""
var _storage_part := {}
const WindOverlay = preload("res://scripts/wind_overlay.gd")
var wind_overlay: WindOverlay
var ghost_reach: MeshInstance3D # ytan en elstolpe eller ett kraftverk försörjer
var wire_chunks := {} # ledningar per 32 × 32 rutor
var wire_material: StandardMaterial3D
var wires_key := ""
var ghost_ok: StandardMaterial3D
var ghost_bad: StandardMaterial3D
var hover_box: MeshInstance3D
var insyn := {} # inst_id -> InstanceView
var hud
const ToolRows = preload("res://scripts/tool_rows.gd")
var tool_rows := ToolRows.new()
var _tool_save: Timer
var sounds := {}
var sound_players := []
var last_step_sound := 0.0
var ground_mat: ShaderMaterial
var tracks := GroundTracks.new()
var cam_attr: CameraAttributesPractical
var scenery: Scenery # gräs, buskar, träd och stenar, i bitar runt det kameran ser
var daylight: Daylight # dygnet: solens gång, himlens färger och natten
var sun: DirectionalLight3D
var night_lights := [] # [ljus, styrka]: lyktstolpar, strålkastare och pannlampa, tända i takt med natten
var ore_rocks := {} # Vector2i -> [mm, index, transform]
var _covered_ore := {} # malm under band, containrar och hallar
var prop_cells := {} # Vector2i -> [Node3D]: föremål som göms när något byggs på rutan
var grass_rev := -1
const ROAD_Z := B.DELIVERY.position.y + B.DELIVERY.size.y / 2.0
const ROAD_HALF_WIDTH := 2.5
const RESEARCH_PAD := Vector3(75.5, 0, ROAD_Z - 11.0)
var truck: Node3D
var truck_axles: Array[Node3D] = []
const DOCK_WHEEL_RADIUS := 0.35
const DOCK_REAR := 2.10 # från bilens origo till bakgaveln i landmarks.py
var truck_home := Vector3.ZERO
var truck_state := {"phase": "parked", "t": 0.0, "count": 0}
const Lander = preload("res://scripts/lander.gd")
var lander: Lander
var dock_key := ""
var dock_ent = null
var rocket: Node3D
var rocket_home := RESEARCH_PAD + Vector3.UP * 0.48
var rocket_state := {"phase": "idle", "t": 0.0}
var rocket_fx: CPUParticles3D
var radar_head: Node3D
var audio
var net # nätspelet (net.gd)
var save_path := SAVE_PATH # --save=fil byter sparfil (för kontroll av nätspelet utan att röra den riktiga sparningen)
var own_saving := false # om mitt eget spel sparades innan jag gick med hos någon
var car_pending := false # ett bilköp eller en ruttstart är på väg
var dispatch_exit := Vector2.INF
var pending_spot = null
var parking := {} # bilnummer -> stillastående modell utan förare och lampor
var _active_vehicle := 0
var _station_bed = null
var _fleet_size := 0
var _trailer_template: Node3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var lcf := ConfigFile.new()
	if lcf.load(LANG_CFG) == OK:
		B.set_lang(str(lcf.get_value("sprak", "sprak", "en")))
	elif args.has("default-lang"):
		B.set_lang(args["default-lang"]) # distributionens förval gäller bara till första egna valet
	if args.has("lang"):
		B.set_lang(args.lang) # för skärmbilder och prov: --lang=sv eller --lang=en, sparas inte
	saving = not (args.has("demo") or args.has("selftest") or args.has("shot") or args.has("load") or args.has("host") or args.has("join"))
	if saving and not args.has("save"):
		tool_rows.read_file()
		_tool_save = Timer.new()
		_tool_save.one_shot = true
		_tool_save.timeout.connect(_save_tool_rows)
		add_child(_tool_save)
		advisor_on = read_advisor(ADVISOR_CFG)
		var map_cfg := ConfigFile.new()
		if map_cfg.load(MINI_CFG) == OK:
			var level = map_cfg.get_value("minimap", "zoom", Hud.MINI_DEFAULT)
			if typeof(level) == TYPE_INT and level >= 0 and level < Hud.MINI_SIZES.size():
				mini_zoom = level
	if args.has("save"):
		save_path = args.save
		saving = true
	if args.has("load"):
		# visa en kopia av en sparning utan att spara något (för kontroll och skärmbilder)
		var lf := FileAccess.open(args.load, FileAccess.READ)
		s = Game.from_text(lf.get_as_text()) if lf != null else null
		if s == null:
			s = _fresh_game()
		elif args.has("meny"):
			return_stamp = FileAccess.get_modified_time(args.load)
	elif args.has("demo"):
		s = Demo.build(args.demo if args.demo != "1" else "golv")
		# Demot startar i en färdig fabrik. Visa bara händelser som sker medan man spelar.
		s.events.clear()
		if args.demo == "energi":
			s.say(B.t("Night needs another 20 kW. Place the last turbine at least 8 tiles from the first."))
	elif args.has("save"):
		s = _load()
		if s == null:
			s = _fresh_game()
		elif args.has("meny"):
			return_stamp = FileAccess.get_modified_time(save_path)
	elif args.has("new") or args.has("selftest") or args.has("shot") or args.has("host") or args.has("join"):
		s = _fresh_game()
	else:
		s = _load()
		if s == null:
			s = _fresh_game()
		else:
			return_stamp = FileAccess.get_modified_time(save_path)
	if args.has("at"):
		# för skärmbilder: ställ gubben på en plats, t.ex. --at=55,18
		var xy: PackedStringArray = str(args.at).split(",")
		s.player = Vector2(float(xy[0]), float(xy[1]))
	if args.get("demo") == "rorbro":
		zoom = 1.32
		zoom_target = zoom
		yaw = deg_to_rad(-12.0)
		yaw_target = yaw
	if args.has("zoom"):
		zoom = float(args.zoom); zoom_target = zoom
	if args.has("yaw"):
		yaw = deg_to_rad(float(args.yaw)); yaw_target = yaw
	if not s.robots.is_empty():
		s.walk_map.prepare(s)
	Models.icons = Icons.new()
	add_child(Models.icons)
	_setup_environment()
	_build_ground()
	_build_decor()
	world_view = GridView.new()
	add_child(world_view)
	world_view.setup(s.world, s, true)
	bench_root = Node3D.new()
	bench_root.position = BENCH_ORIGIN
	add_child(bench_root)
	_build_workshop()
	bench_view = GridView.new()
	bench_root.add_child(bench_view)
	bench_view.setup(s.bench.grid, s, false)
	wb_markers = Node3D.new()
	add_child(wb_markers)
	chore_markers = Node3D.new()
	add_child(chore_markers)
	_setup_player()
	_setup_ghost()
	_setup_sounds()
	hud = Hud.new()
	hud.main = self
	add_child(hud)
	focus = _player_pos()
	if args.has("krock") and args.has("demo"):
		# för skärmbilder: två portar i samma par i ritbordets övre kant
		s.bench.ports.append({"edge": 0, "offset": 4, "dir": "in", "item": "koppar"})
		s.bench.ports.append({"edge": 0, "offset": 5, "dir": "in", "item": "kisel"})
		s.sync_bench_ports()
	if args.has("rutt") and args.has("demo"):
		# för skärmbilder: bäraren är upplåst; "--rutt=spela" börjar en inspelning med ett stopp
		if not s.has_unlock("barare"):
			s.unlocks.append("barare")
		var dep = s.truck_depot()
		if args.rutt == "spela" and dep != null:
			start_route(-1)
			_route_stop("load", dep.x, dep.y, "motor")
	if args.get("demo", "") == "lastrutt":
		start_route()
	if args.get("demo", "") == "distribution":
		follow_courier(1)
	if args.get("demo", "") == "packbil":
		follow_pack()
	if args.get("demo", "") == "barare" and not s.carriers.is_empty():
		selected_carrier = int(s.carriers[0].id) # för skärmbilder: bäraren är vald och rutten syns
	if args.get("demo", "") in ["bank", "stal"] or args.has("ritbord"):
		bench_zoom = zoom
		_enter_bench(true)
	if args.has("demo") or args.has("selftest") or args.has("shot") or s.tick_n > 0:
		hud.show_help(false)
	if args.has("bag"):
		hud.show_bag(true)
	if args.has("research"):
		hud.show_research(true)
	if args.get("demo") == "industri":
		hud.show_industry(true)
	if args.has("map"):
		hud.show_map(true)
		hud.map_item = args.get("vara", "") # för skärmbilder: varan som märks ut bland lagren
	if args.has("bibliotek"):
		hud.show_library(true)
	if args.has("last") and (args.has("demo") or args.has("load")):
		hud.show_expedition(true)
		if args.last == "kaj" and s.expedition_open():
			hud.expedition_panel.show_pad()
		elif args.last == "stopp" and s.expedition_open():
			hud.expedition_panel._investigate()
	if args.has("linjer") and args.has("demo"):
		hud.show_lines(int(args.linjer))
		if args.has("terminal") and hud.line_page != null:
			var idx := int(args.terminal) - 1
			if idx >= 0 and idx < hud.line_page.stops.size():
				hud.line_page.select_stop(idx)
	if args.has("larlingar"):
		hud.show_robots(true)
	if args.get("demo") == "produktion" or args.has("produktion"):
		hud.show_production(true)
	if args.has("logg"):
		hud.show_log(true)
	if args.has("fart"):
		speed = int(args.fart) # för mätning: --fart=4
	if args.has("stopp") and args.has("demo"):
		watch_trouble()
	if args.has("titta"):
		watch(int(args.titta))
	if args.has("fjar"):
		var rs: Array = s.relays()
		if str(args.fjar).contains(","):
			var fp: PackedStringArray = str(args.fjar).split(",")
			enter_remote(Vector2(float(fp[0]), float(fp[1])))
		elif not rs.is_empty():
			enter_remote(Vector2(rs[0].x + 1.0, rs[0].y + 1.0))
	if args.get("demo") == "prototyp" and s.trials.has("bro"):
		selected_id = s.trials.bro.unit
		hud.refresh_context()
	if args.has("book"):
		hud.show_book(true, args.get("book", ""))
	if args.has("car"):
		# för skärmbilder: ge gubben en bil. --car=in sätter honom i den.
		s.store = Grid.add_cost(s.store, B.CAR_COST)
		s.build_car()
		if args.car == "in":
			s.toggle_car()
	if args.has("ghost"):
		# för skärmbilder: håll ett verktyg i handen. copy = första modulen i biblioteket, drill, eller en maskintyp
		if args.ghost == "copy" and not s.library.is_empty():
			tool = {"kind": "copy", "module_id": s.library[0].id}
		elif args.ghost == "stamp" and not s.templates.is_empty():
			tool = {"kind": "stamp", "tid": s.templates[0].id, "turns": posmod(int(args.get("rot", 0)), 4)}
		elif args.ghost == "central":
			tool = {"kind": "central"}
		elif args.ghost == "drill":
			tool = {"kind": "drill"}
		elif args.ghost == "rela":
			tool = {"kind": "rela"}
		elif B.POWER.has(args.ghost):
			tool = {"kind": "power", "ptype": args.ghost}
		elif B.FLUID_PARTS.has(args.ghost):
			tool = {"kind": "vatska", "vt": args.ghost}
			if not B.FLUID_PARTS[args.ghost].get("own", false):
				fluid_part = args.ghost
		else:
			tool = {"kind": "machine", "mtype": args.ghost}
		rot = int(args.get("rot", 1))
		hud.refresh_tools()
		hud.refresh_context()
	if args.has("select"):
		# för skärmbilder: markera första maskinen av den typen i aktiv vy
		var sel_list: Array = s.grid_of(view).entities.duplicate()
		if args.select == "lager":
			sel_list.reverse() # det senast byggda lagret
		for e in sel_list:
			if (e.kind in ["instance", "drill", "belt", "sorter", "splitter"] and e.kind == args.select) or (e.kind == "machine" and e.mtype == args.select) or (e.kind == "source" and args.select == "inport") or (e.kind == "sink" and e.role == "depot" and (args.select == "lager" or (args.select == "central" and e.has("hub")))) or (e.kind == "odling" and args.select == "odling") or (e.kind == "vatska" and e.vt == args.select) or (e.kind == "power" and e.ptype == args.select):
				selected_id = e.id
				break
		hud.refresh_context()
		if args.select in ["lager", "central"] and not args.has("range"):
			hud.show_storage()
	if args.has("shot") and args.has("compare") and s.has_unlock("barare") and not s.depots().is_empty():
		hud.show_distribution(true, s.depots()[0].id, true)
		hud.delivery_page.open_picker(true)
	if args.has("range") and haul_center() != null:
		hud.show_haul_map(haul_center())
	if args.has("orders"):
		hud.order_open = true
	if args.has("compact"):
		hud.toggle_compact()
	if args.get("demo") == "lagarbete":
		selected_robot = 1
		chore_labels = "nummer"
		hud.refresh_context()
	if args.get("demo") == "verkstadslag":
		facing = yaw + PI
	if args.has("flow") and args.has("demo"):
		hud.toggle_flow()
	net = Net.new()
	net.name = "Net"
	net.main = self
	add_child(net)
	if args.has("name"):
		net.my_name = Net.clean_name(args.name)
	if args.has("host"):
		host_game(args.host == "lan")
	elif args.has("join"):
		join_game(args.join if args.join != "1" else "127.0.0.1")
	if args.has("net"):
		hud.show_net(true)
	if args.has("meny") or (saving and not args.has("save")):
		# spelet börjar i huvudmenyn. --meny=ladda visar en viss sida (för skärmbilder).
		hud.show_help(false)
		hud.show_menu(true, "" if args.get("meny") == "1" else args.get("meny", ""))
	_update_camera(1.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()

# ---------- sparning ----------

func _load():
	if not FileAccess.file_exists(save_path):
		return null
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return null
	return Game.from_text(f.get_as_text())

func _save() -> void:
	if not saving:
		return
	_save_join()
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(s.to_text())

func _autosave(dt: float, frame_start: int) -> void:
	if not saving:
		return
	save_timer += dt
	if save_timer < SAVE_INTERVAL - 2.0:
		return
	var large: bool = s.world.entities.size() >= 700
	if large:
		s.world.prepare_save()
	if save_timer < SAVE_INTERVAL:
		return
	# Vänta på en lättare bild i högst 100 ms. Räkna av väntan från
	# nästa intervall så att sparningarna håller samma takt över tid.
	if large and save_timer < SAVE_INTERVAL + 0.1 and Time.get_ticks_usec() - frame_start >= SAVE_FRAME_USEC:
		return
	save_timer = fmod(save_timer, SAVE_INTERVAL)
	_save_async()

## Autosparningen. Ögonblicksbilden tas här, men texten skrivs i en egen tråd: att göra text av en stor
## fabrik tar flera bilder, och då hackade spelet var tionde sekund.
func _save_async() -> void:
	if not saving:
		return
	if save_thread != null:
		if save_thread.is_alive():
			return # förra sparningen skriver fortfarande: nästa tur
		save_thread.wait_to_finish()
	var snap: Dictionary = s.snapshot(true)
	var path := save_path
	save_thread = Thread.new()
	save_thread.start(func():
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_string(var_to_str(snap))
		# Trådens anrop håller annars kvar kopian tills nästa sparning.
		# Släpp den här så att huvudtråden slipper frigöra hela fabriken.
		snap.clear())

## Väntar in en sparning som pågår, så att två aldrig skriver i filen samtidigt.
func _save_join() -> void:
	if save_thread != null:
		save_thread.wait_to_finish()
		save_thread = null

## Skriv inte till disk för varje steg när spelaren rullar förbi flera rader.
func _save_tool_rows() -> void:
	if _tool_save != null and tool_rows.dirty and tool_rows.write_file() != OK and is_instance_valid(hud):
		hud.push_message(B.t("Could not save your tool rows."))

func _exit_tree() -> void:
	_save_tool_rows()
	_cancel_seal()
	if _trailer_template:
		_trailer_template.free()
	_save_join()
	preload("res://scripts/shapes.gd").free_templates()

## Rådgivaren är personlig. Äldre världar behöver ingen konvertering.
static func read_advisor(path: String) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		var enabled = cfg.get_value("advisor", "enabled", true)
		if enabled is bool:
			return enabled
	return true

static func write_advisor(path: String, enabled: bool) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("advisor", "enabled", enabled)
	return cfg.save(path)

func set_advisor(enabled: bool) -> void:
	advisor_on = enabled
	hud.advisor.refresh()
	hud.context_key = ""
	hud.refresh_context()
	if (saving or own_saving) and not args.has("save"):
		if write_advisor(ADVISOR_CFG, enabled) != OK:
			hud.push_message(B.t("The advisor setting could not be saved."))

## Lokal inställning. Varken sparvärlden eller andra spelares kartor påverkas.
func set_mini_zoom(level: int) -> void:
	if level == mini_zoom or level < 0 or level >= Hud.MINI_SIZES.size():
		return
	mini_zoom = level
	if (saving or own_saving) and not args.has("save"):
		var cfg := ConfigFile.new()
		cfg.set_value("minimap", "zoom", level)
		cfg.save(MINI_CFG)

## Byter språk direkt och ritar om skyltarna i världen.
func set_language(l: String, store := true) -> void:
	if l == B.lang:
		return
	B.set_lang(l)
	_active_vehicle = 0
	if store:
		var cf := ConfigFile.new()
		cf.set_value("sprak", "sprak", B.lang)
		cf.save(LANG_CFG)
	remove_child(hud)
	hud.queue_free()
	hud = Hud.new()
	hud.main = self
	add_child(hud)
	adopt(s, true)
	hud.refresh_all()
	hud.show_menu(true, "installningar")

func _fresh_game():
	tool_rows.start_game()
	_save_tool_rows()
	return Game.new_game()

func new_game() -> void:
	if net.active:
		err(B.t("Leave the network game first (Play together, P)."))
		return
	keep_current()
	adopt(_fresh_game())
	paused = false
	_save()
	hud.refresh_all()

# ---------- sparade spel (huvudmenyn) ----------
# Spelet som är igång sparas hela tiden i save_path, precis som förut. Sparade spel är kopior med namn
# i mappen sparade bredvid. Inget skrivs över utan att man själv har valt namnet.

func saves_dir() -> String:
	return save_path.get_base_dir().path_join("sparade")

## Ett namn som går att ha som filnamn.
static func save_name(raw: String) -> String:
	var out := ""
	for ch in raw.strip_edges():
		out += "." if ch == ":" else ("" if ch in "\\/*?\"<>|" or ch.unicode_at(0) < 32 else ch)
	return out.strip_edges().trim_suffix(".").left(60)

static func stamp() -> String:
	return Time.get_datetime_string_from_system(false, true).left(16).replace(":", ".")

## De sparade spelen, det senaste först: [{"name", "path", "time"}]
func list_saves() -> Array:
	var out := []
	var dir := DirAccess.open(saves_dir())
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".sav"):
			var p := saves_dir().path_join(f)
			out.append({"name": f.get_basename(), "path": p, "time": FileAccess.get_modified_time(p)})
	out.sort_custom(func(a, b): return a.time > b.time)
	return out

## Sparar en kopia av spelet som det är nu. Ger felet som text, eller null.
func save_as(raw: String):
	var nm := save_name(raw)
	if nm == "":
		return B.t("Give the save a name.")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(saves_dir()))
	var f := FileAccess.open(saves_dir().path_join(nm + ".sav"), FileAccess.WRITE)
	if f == null:
		return B.t("Could not save.")
	f.store_string(s.to_text())
	return null

## Innan spelet som är igång byts mot ett annat sparas det undan, så att inget går förlorat.
func keep_current() -> void:
	if not saving or s == null or s.play_ms < 60000.0:
		return
	save_as("Auto " + stamp())

func load_save(path: String):
	if net.active:
		return B.t("Leave the network game first (Play together, P).")
	var f := FileAccess.open(path, FileAccess.READ)
	var g = Game.from_text(f.get_as_text()) if f != null else null
	if g == null:
		return B.t("The save could not be read.")
	var saved_at := FileAccess.get_modified_time(path)
	keep_current()
	adopt(g)
	return_stamp = saved_at
	paused = false
	_save()
	hud.refresh_all()
	return null

func delete_save(path: String) -> void:
	if path.get_base_dir() == saves_dir() and path.ends_with(".sav"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func quit_game() -> void:
	_save()
	get_tree().quit()

## I enspelarläge stannar världen även i huvudmenyn och under prov i sandlådan.
func halted() -> bool:
	return paused or (not net.active and (hud.menu_visible() or hud.motor_test != null))

# ---------- nätspel ----------

## Byter till en annan värld: den som värden skickade, eller min egen igen när jag lämnar.
## `keep` behåller vyn och verktyget (när världen bara hämtas om).
func adopt(g, keep := false) -> void:
	_dismiss_seal()
	hud.clear_first_notes()
	return_stamp = 0
	_road_check = 0
	hud.end_flow()
	clear_parking(parking)
	_active_vehicle = 0
	_fleet_size = 0
	s = g
	s.remember_stock()
	hud.map_panel.highlight_ore("")
	hud.map_panel.clear_guide()
	if not s.item_catalog().has(inport_item):
		inport_item = "metall"
	if not s.item_catalog().has(sorter_filter):
		sorter_filter = "metall"
	if not s.robots.is_empty():
		s.walk_map.prepare(s)
	hud.map_vehicle = 0
	hud.map_panel.hub_id = 0
	hud.map_focus = null
	hud.map_zoom = false
	hud.map_stock_key = ""
	world_view.setup(s.world, s, true)
	bench_view.setup(s.bench.grid, s, false)
	_clear_insyn()
	if not keep:
		if view == "bench":
			bench_zoom = zoom_target
			zoom = floor_zoom
			zoom_target = zoom
		view = "floor"
		tool = {"kind": "select"}
		focus = _player_pos()
	_cancel_seal()
	preview = null
	hud.hide_preview()
	drag = null
	_pickup_pending = false
	selected_robot = -1
	cancel_pointer()
	stop_watch()
	remote_cam = null
	relay_rings_key = ""
	selected_carrier = -1
	route_rec = null
	dispatch_exit = Vector2.INF
	teach = null
	undo.clear()
	redo.clear()
	undo_pending.clear()
	selected_id = -1
	bench_key = ""
	motor_hints = false
	wb_key = ""
	wires_key = ""
	grass_rev = -1
	_covered_ore.clear()
	scenery.reset(s)
	tracks.reset()
	for c in ore_rocks:
		# stenarna på tömda rutor
		var rk = ore_rocks[c]
		rk[0].set_instance_transform(rk[1], _ore_tr(c))
	hud.refresh_all()

## Blir värd för spelet som är igång. Sparningen kopieras först, och värden fortsätter spara som vanligt.
func host_game(lan := true) -> void:
	if net.active:
		return
	if saving:
		_save()
		var bak := BACKUP_PATH if save_path == SAVE_PATH else save_path + ".fore-natspel"
		DirAccess.copy_absolute(ProjectSettings.globalize_path(save_path), ProjectSettings.globalize_path(bak))
	var m: String = net.start_host(lan)
	err(m)
	if m == "":
		_save_net_cfg()
		hud.push_message(B.t("You are the host. Whoever is joining connects to your address (Play together, P)."))
	hud.refresh_all()

## Går med i någon annans spel. Mitt eget spel sparas först och rörs inte medan jag är gäst.
func join_game(addr: String) -> void:
	if net.active:
		return
	_save()
	own_saving = saving
	saving = false
	paused = false
	var m: String = net.start_join(addr)
	err(m)
	if m != "":
		saving = own_saving
	else:
		_save_net_cfg()
	hud.refresh_all()

## Namnet och adressen minns till nästa gång, men inte när spelet startades med argument för kontroll.
func _save_net_cfg() -> void:
	if not (args.has("host") or args.has("join") or args.has("name")):
		net.save_cfg()

## Lämnar nätspelet. En gäst får tillbaka sitt eget spel; en värd spelar vidare ensam.
func leave_net() -> void:
	if not net.active:
		return
	var was_guest: bool = not net.is_host
	net.stop()
	car_pending = false
	dispatch_exit = Vector2.INF
	if was_guest and own_saving:
		var g = _load()
		if g != null:
			adopt(g)
			saving = true # först nu, när det är mitt eget spel igen
		else:
			hud.push_error(B.t("Your own game could not be loaded. Nothing is saved until you restart the game."))
	own_saving = false
	hud.refresh_all()

## Nätspelet tog slut utan att jag bad om det (värden försvann, fel version, fel adress).
func net_ended(why: String) -> void:
	leave_net()
	hud.push_error(why)
	hud.show_net(true)

## En handling som ändrar världen. Ensam körs den direkt; i nätspel blir den ett kommando som körs
## på nästa steg hos alla. Svaret tas om hand i _done.
func act(op: String, a := []) -> void:
	var c := {"op": op, "a": a}
	if net.active:
		var failure = net.send(c)
		if failure != null and op == "take_belt":
			_pickup_pending = false
			cancel_pointer()
		if failure != null and op in ["buy_car", "buy_truck", "buy_box_truck", "buy_box_for_line", "dispatch_truck", "save_line", "buy_carrier", "teach_carrier", "teach_line"]:
			car_pending = false
			dispatch_exit = Vector2.INF
		if failure != null and op == "distribution_link" and is_instance_valid(hud.delivery_page):
			hud.delivery_page.result(false)
		err(failure)
	else:
		c.pos = s.player
		c.car = s.in_car
		_done(c, s.exec_cmd(c))

# ---------- lärlingar ----------

## Börja visa en syssla för lärlingen: det jag gör för hand från och med nu blir stegen.
func start_teach(id: int) -> void:
	# Sysslan spelas in vid spelaren, även om man hittade lärlingen via Följ.
	stop_watch()
	teach = {"robot": id, "steps": []}
	set_tool({"kind": "select"})
	hud.refresh_context()

func cancel_teach() -> void:
	teach = null
	hud.refresh_context()

func finish_teach() -> void:
	if teach == null:
		return
	var t = teach
	teach = null
	act("teach_robot", [int(t.robot), t.steps])
	hud.refresh_context()

func _teach_mine(c: Vector2i) -> void:
	var st: Array = teach.steps
	if not st.is_empty() and st[-1].k == "mine" and st[-1].c == c:
		st[-1].n = mini(50, int(st[-1].n) + 1)
	elif st.size() < 20:
		st.append({"k": "mine", "c": c, "p": s.player, "n": 1})
	hud.refresh_context()

func _teach_coal(x: int, y: int) -> void:
	var st: Array = teach.steps
	var e = s.world.at(x, y)
	if e == null:
		return
	var c := Vector2i(e.x, e.y)
	if (st.is_empty() or st[-1].k != "coal" or st[-1].c != c) and st.size() < 20:
		st.append({"k": "coal", "c": c, "p": s.player})
	hud.refresh_context()

func _teach_chop(c: Vector2i) -> void:
	var st: Array = teach.steps
	if not st.is_empty() and st[-1].k == "chop":
		st[-1].n = mini(50, int(st[-1].n) + 1) # fler träd i rad blir samma steg: den letar själv upp nästa
	elif st.size() < 20:
		st.append({"k": "chop", "c": c, "p": s.player, "n": 1})
	hud.refresh_context()

func _teach_tend(x: int, y: int) -> void:
	var st: Array = teach.steps
	var e = s.world.at(x, y)
	if e == null or e.kind != "odling":
		return
	var c := Vector2i(e.x, e.y)
	if (st.is_empty() or st[-1].k != "tend" or st[-1].c != c) and st.size() < 20:
		st.append({"k": "tend", "c": c, "p": s.player})
	hud.refresh_context()

func _teach_feed(x: int, y: int) -> void:
	var st: Array = teach.steps
	var e = s.world.at(x, y)
	if e == null or not ((e.kind == "source" and e.role == "feeder") or (e.kind == "sink" and e.role == "depot")):
		return
	var c := Vector2i(e.x, e.y)
	if (st.is_empty() or st[-1].k != "feed" or st[-1].c != c) and st.size() < 20:
		st.append({"k": "feed", "c": c, "p": s.player})
	hud.refresh_context()

# ---------- bärare ----------

## Börja spela in en rutt från lastbilen: vägen jag kör och det jag lastar och lossar blir bärarens rutt.
## `id` är bäraren som ska få rutten, eller -1 för en ny.
func start_route(id := -1) -> void:
	if not (s.in_car and s.has_truck()):
		err(B.t("Get in a flatbed or box truck (G). The route is recorded as you drive."))
		return
	selected_robot = -1
	selected_carrier = -1
	selected_id = -1
	route_rec = {"carrier": id, "steps": [], "last": s.player}
	hud.push_message(B.t("Load at one storage, drive to another and unload. The vehicle follows the same road back."))
	hud.refresh_context()

func record_line(id: int) -> void:
	if s.line_members(id).any(func(c): return c.has("truck")):
		err(B.t("Park the truck before changing lines."))
		return
	if not (s.in_car and s.has_truck()):
		err(B.t("Get in a flatbed or box truck (G). The route is recorded as you drive."))
		return
	hud.close_window()
	stop_watch()
	stop_remote()
	start_route(-1)
	route_rec.line = id
	hud.refresh_context()

func follow_pack() -> void:
	follow_courier(0)

func follow_courier(id: int) -> void:
	var v = s.pack_van() if id == 0 else Game.Distribution.vehicle(s,id)
	if v == null:
		return
	hud.close_window()
	hud.end_flow()
	if view == "bench":
		_leave_bench()
	set_tool({"kind":"select"})
	selected_id = -1
	selected_carrier = -1
	selected_robot = -1
	focus_issue({"kind":"distribution","id":"d%d" % id,"x":v.pos.x,"y":v.pos.y})
	if id == 0:
		issue_focus.pack = true
	else:
		issue_focus.courier = id

func follow_carrier(id: int) -> void:
	var c = s.carrier_by_id(id)
	if c == null:
		return
	hud.close_window()
	hud.end_flow()
	if view == "bench":
		_leave_bench()
	set_tool({"kind": "select"})
	selected_id = -1
	selected_robot = -1
	selected_carrier = id
	focus_issue({"kind": "freight", "id": "b%d" % id, "x": c.x, "y": c.y})
	issue_focus.carrier = id
	hud.refresh_context()

func cancel_route() -> void:
	route_rec = null
	hud.refresh_context()

## Stegen som de skickas: utan inspelningens egna anteckningar.
func route_steps() -> Array:
	var out := []
	if route_rec != null:
		for st in route_rec.steps:
			if st.k == "go":
				out.append({"k": "go", "p": st.p})
			else:
				out.append({"k": st.k, "p": st.p, "c": st.c, "items": [] if st.all else st.items})
			if st.has("dir"):
				out[-1].dir = st.dir
	return out

func dispatch_truck(line_id := 0) -> void:
	if car_pending or not s.in_car or not Game.is_box(s.bed()):
		return
	if line_id == 0 and (route_rec == null or route_rec.get("overflow", false)):
		err(B.t("The recording is full. Cancel and record a shorter route."))
		return
	dispatch_exit = s.car_exit_spot(Vector2(sin(yaw), cos(yaw)))
	if dispatch_exit == Vector2.INF:
		err(B.t("There is no room to get out here."))
		return
	car_pending = net.active
	act("dispatch_truck", [route_steps() if line_id == 0 else [], line_id, float(s.car.dir)])

func finish_route(save_only := false) -> void:
	if route_rec == null or car_pending:
		return
	if route_rec.get("overflow", false):
		err(B.t("The recording is full. Cancel and record a shorter route."))
		return
	car_pending = net.active
	if route_rec.has("line"):
		act("teach_line", [route_rec.line, route_steps()])
	elif int(route_rec.carrier) < 0:
		act("save_line" if save_only else "buy_carrier", [route_steps()])
	else:
		act("teach_carrier", [int(route_rec.carrier), route_steps()])

## Jag lastade eller lossade vid ett lager medan rutten spelas in: det blir ett stopp.
func _route_stop(k: String, x: int, y: int, item: String) -> void:
	var e = s.world.at(x, y)
	if e == null:
		return
	var c := Vector2i(e.x, e.y)
	route_rec.changes = int(route_rec.get("changes", 0)) + 1
	var st: Array = route_rec.steps
	if not st.is_empty() and st[-1].k == k and st[-1].c == c:
		if item == "":
			st[-1].all = true
		elif not (item in st[-1].items):
			st[-1].items.append(item)
	elif st.size() < B.CARRIER_STEPS:
		st.append({"k": k, "p": s.player, "c": c, "items": [] if item == "" else [item], "all": item == ""})
		if Game.is_box(s.bed()):
			st[-1].dir = float(s.car.dir)
	else:
		route_rec.overflow = true
	route_rec.last = s.player
	hud.refresh_context()

## Tre rutor på raksträckor. Tätare punkter i svängar så skåpet följer körspåret.
func _route_sample() -> void:
	if route_rec == null or not s.in_car or route_rec.steps.is_empty():
		return
	var previous: Dictionary = route_rec.steps[-1]
	var turning: bool = Game.is_box(s.bed()) and absf(angle_difference(previous.get("dir", s.car.dir), s.car.dir)) > 0.12
	if s.player.distance_to(route_rec.last) >= (0.6 if turning else 3.0):
		if route_rec.steps.size() >= B.CARRIER_STEPS - 1:
			if not route_rec.get("overflow", false):
				route_rec.overflow = true
				err(B.t("The recording is full. Cancel and record a shorter route."))
			return
		route_rec.steps.append({"k": "go", "p": s.player})
		if Game.is_box(s.bed()):
			route_rec.steps[-1].dir = float(s.car.dir)
		route_rec.last = s.player

func carrier_key() -> String:
	var k := "%d|%d" % [selected_carrier, s.carriers.size()]
	if route_rec != null:
		k += "|rec%d|%d|%d" % [route_rec.carrier, route_rec.get("line", 0), route_rec.get("changes", 0)]
	var cb = s.carrier_by_id(selected_carrier) if selected_carrier >= 0 else null
	if cb != null:
		k += "|%s|%d|%d|%s|%d" % [cb.state, hash(cb.carry), cb.line, cb.get("pending", false), s.lines.size()]
	return k

const CARRIER_STATE := {"detour": "Taking a detour", "turning": "turning around", "blocked": "road blocked", "go": "driving", "load": "loading", "unload": "unloading", "wait_load": "waiting for any item", "wait_full": "waiting, the storage is full",
	"lost": "can't find the storage", "idle": "has no route", "wait_goal": "target reached", "wait_filter": "check terminal filter", "wait_reserve": "stock reserved"}

## Terminalen kan begränsa ett stopp för "allt" till en enda vara.
func carrier_status(c: Dictionary) -> String:
	if c.state == "wait_load" and not c.route.is_empty():
		var stop: Dictionary = c.route[c.step]
		if stop.k == "load":
			var depot = s._depot_at(stop.c.x, stop.c.y)
			if depot != null and depot.has("terminal"):
				return B.t("waiting for %s") % B.item_name(depot.terminal.item).to_lower()
			if not stop.items.is_empty():
				return B.t("waiting for %s") % Game._items_text(stop.items)
	return B.t(CARRIER_STATE.get(c.state, ""))

func _update_carriers(dt: float) -> void:
	_route_sample()
	var seen := {}
	for c in s.carriers:
		var id := int(c.id)
		seen[id] = true
		var target := Vector3(c.x, 0.0, c.y)
		var box: bool = c.has("truck")
		if carrier_nodes.has(id) and carrier_nodes[id].n.has_meta("box_truck") != box:
			carrier_nodes[id].n.queue_free()
			carrier_nodes.erase(id)
		if not carrier_nodes.has(id):
			var nn: Node3D = BoxTruck.build() if box else Carrier.build()
			var l := Label3D.new()
			l.name = "Tag"
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.font_size = 26
			l.fixed_size = true # lika stor på skärmen oavsett zoom
			l.pixel_size = 0.00055
			l.outline_size = 12
			l.outline_modulate = Color(0.04, 0.05, 0.07)
			l.no_depth_test = true
			l.position = Vector3(0, 3.55 if box else 2.0, 0)
			nn.add_child(l)
			nn.position = target
			crew_lamp(nn, 2.81 if box else 0.91)
			add_child(nn)
			carrier_nodes[id] = {"n": nn, "key": -1}
			if box:
				nn.rotation.y = c.dir
				carrier_nodes[id].front = [nn.get_node("SteerL"), nn.get_node("SteerR")]
				carrier_nodes[id].wheels = BoxTruck.WHEELS.map(func(nm): return nn.find_child(nm, true, false))
		var cn: Dictionary = carrier_nodes[id]
		var n: Node3D = cn.n
		var move := target - n.position
		var speed := 0.0
		if move.length() > 4.0:
			n.position = target
		else:
			if not box and move.length() > 0.02:
				n.rotation.y = lerp_angle(n.rotation.y, atan2(-move.x, -move.z), minf(1.0, dt * 7.0))
			var np := n.position.lerp(target, minf(1.0, dt * 12.0))
			speed = (np - n.position).length() / maxf(dt, 0.001)
			n.position = np
		if box:
			n.rotation.y = lerp_angle(n.rotation.y, c.dir, minf(1.0, dt * 12.0))
			var steer := 0.0
			if c.has("turn") and c.turn.tick < 2 * Game.Freight.TURN_ARC:
				steer = c.turn.side * (1.0 if c.turn.tick < Game.Freight.TURN_ARC else -1.0) * atan(B.BOX_WHEELBASE / Game.Freight.TURN_RADIUS)
			for axle in cn.front:
				axle.rotation.y = lerp_angle(axle.rotation.y, steer, minf(1.0, dt * 10.0))
			if speed > 0.01:
				var spin := speed * dt / BoxTruck.RADIUS * signf(-move.dot(n.basis.z))
				for w in cn.wheels:
					w.rotate_object_local(Vector3.RIGHT, spin if w.name.ends_with("L") else -spin)
		else:
			var key: int = hash(c.carry)
			if key != cn.key:
				cn.key = key
				var stacks: Array = Grid.inv_stacks({"inv": c.carry})
				Carrier.set_load(n, stacks, stacks.map(func(st): return B.item_color(st[0])), B.STACK)
			var busy: bool = c.state == "load" or c.state == "unload"
			var mood := "sad" if c.state in ["lost", "wait_filter", "wait_full"] else ("happy" if busy or Game.carrier_load(c) > 0 else "idle")
			Carrier.animate(n, Time.get_ticks_msec() / 1000.0 + id * 0.7, dt, {"speed": speed, "busy": busy, "mood": mood})
		var tag: Label3D = n.get_node("Tag")
		var txt := Game.Freight.vehicle_name(c) + " · " + carrier_status(c)
		if Game.carrier_load(c) > 0 and not hud.compact:
			txt += B.t(" · carrying %d") % Game.carrier_load(c)
		if tag.text != txt:
			tag.text = txt
		tag.modulate = Color(1.0, 0.85, 0.3) if id == selected_carrier else Color.WHITE
		tag.visible = zoom < GridView.FAR_ZOOM or id == selected_carrier # på håll bara den valda
	for id in carrier_nodes.keys():
		if not seen.has(id):
			carrier_nodes[id].n.queue_free()
			carrier_nodes.erase(id)
	_update_route_marks()

## Tre delade ytor för hela rutten. Vägen är oföränderlig tills en ny
## version antas, även om fordonet kör flera varv.
var _marked_steps: Array = []

func _update_route_marks() -> void:
	var steps: Array = []
	if route_rec != null:
		steps = route_rec.steps
	elif selected_carrier >= 0:
		var cb = s.carrier_by_id(selected_carrier)
		if cb != null:
			steps = cb.route
	var key := "%d|%s" % [steps.size(), route_rec != null]
	if key == route_key and (steps.is_empty() or is_same(steps, _marked_steps)):
		return
	_marked_steps = steps
	route_key = key
	if route_root != null:
		route_root.queue_free()
		route_root = null
	if steps.is_empty():
		return
	route_root = Node3D.new()
	add_child(route_root)
	var markers := [[], [], []]
	for i in steps.size():
		var a: Vector2 = steps[i].p
		markers[0 if steps[i].k == "go" else 1].append(Transform3D(Basis.IDENTITY, Vector3(a.x, 0.045, a.y)))
		if i == steps.size() - 1 and (route_rec != null or Game.route_open(steps)):
			continue
		var b: Vector2 = steps[(i + 1) % steps.size()].p
		var length := a.distance_to(b)
		if length < 0.3:
			continue
		var mid := (a + b) * 0.5
		var basis := Basis(Vector3.UP, atan2(b.x - a.x, b.y - a.y)).scaled_local(Vector3(0.085, 0.023, length))
		markers[2].append(Transform3D(basis, Vector3(mid.x, 0.03, mid.y)))
	for i in 3:
		if markers[i].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if i == 2:
			mm.mesh = BoxMesh.new()
		else:
			var dot := CylinderMesh.new()
			dot.top_radius = 0.42 if i == 1 else 0.14
			dot.bottom_radius = dot.top_radius
			dot.radial_segments = 16
			dot.height = 0.04
			mm.mesh = dot
		mm.instance_count = markers[i].size()
		for j in markers[i].size():
			mm.set_instance_transform(j, markers[i][j])
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("53dbbb") if i == 1 else Color("ffb347")
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.8
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = mm
		batch.material_override = m
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		route_root.add_child(batch)

## Namnen på de andra spelarna som står vid ritbordet just nu (nätspel). Alla delar samma ritbord.
func bench_mates() -> Array:
	var out := []
	if net != null and net.active:
		for id in net.remote:
			if net.remote[id].get("bench", false):
				out.append(str(net.remote[id].get("name", B.t("A player"))))
	out.sort()
	return out

## Kameran går till lärlingen och följer den tills du går själv eller trycker Esc. Lärlingen blir vald.
func watch(id: int) -> void:
	if s.robot_by_id(id) == null or view != "floor":
		return
	remote_cam = null
	issue_focus = {}
	watch_robot = id
	selected_robot = id
	selected_id = -1
	selected_carrier = -1
	set_tool({"kind": "select"})
	hud.show_robots(false)
	hud.refresh_context()

## Gå till nästa aktiva stopp. Följ flödet till luckan om den är entydig.
func watch_trouble() -> void:
	var issues: Array = s.troubles()
	if view != "floor" or issues.is_empty():
		return
	var idx := 0
	if not issue_focus.is_empty():
		for i in issues.size():
			if is_same(issues[i].id, issue_focus.id):
				idx = (i + 1) % issues.size()
				break
	focus_issue(issues[idx])

func focus_issue(t: Dictionary) -> void:
	var pos := Vector2(t.x, t.y)
	if t.kind == "starve":
		var inst = s.world.find_id(t.id)
		if inst != null:
			var gap: Dictionary = s.world.input_gap(inst, t.item, s)
			if not gap.is_empty():
				pos = Vector2(gap.cell) + Vector2(0.5, 0.5)
	remote_cam = null
	watch_robot = -1
	issue_focus = {"id": t.id, "pos": Vector3(pos.x, 0, pos.y)}
	if t.kind == "starve":
		issue_focus["input"] = t.item
	if focus.distance_to(issue_focus.pos) > 35.0:
		focus = issue_focus.pos
	hud.refresh_context()

func stop_watch() -> void:
	watch_robot = -1
	if not issue_focus.is_empty():
		issue_focus = {}
		if focus.distance_to(_player_pos()) > 35.0:
			focus = _player_pos()

func is_remote() -> bool:
	return remote_cam != null

## Flyttar kameran till en plats (t.ex. från kartan till ett fältrelä); gubben står kvar.
func enter_remote(pos: Vector2) -> void:
	if view != "floor":
		_leave_bench()
	stop_watch()
	remote_cam = Vector2(clampf(pos.x, B.WORLD_X0 + 2.0, B.WORLD_X1 - 2.0), clampf(pos.y, B.WORLD_Y0 + 2.0, B.WORLD_Y1 - 2.0))
	focus = Vector3(remote_cam.x, 0.0, remote_cam.y)
	hud.show_map(false)
	hud.refresh_all()

func stop_remote() -> void:
	if remote_cam == null:
		return
	remote_cam = null
	var pp := _player_pos()
	if focus.distance_to(pp) > 35.0:
		focus = pp
	hud.refresh_all()

## Ändras när något som rör lärlingarna i panelen ändras.
func robot_key() -> String:
	return "%d|%s|%d|%d" % [selected_robot, str(teach.steps) if teach != null else "-", s.robots.size(), hash(s.chores)] \
		+ "|" + ",".join(s.robots.map(func(r): return r.chore + "/" + r.get("paused_chore", ""))) + "|" + carrier_key()

const ROBOT_STATE := {"idle": "waiting for a chore", "walk": "walking", "mine": "mining", "coal": "refuelling", "empty": "can't find any ore", "chop": "chopping", "notree": "can't find any trees", "feed": "dropping off", "wait": "waiting, it is full", "tend": "tending the bed", "grow": "waiting for the trees", "dump": "carrying to the storage", "haul": "carrying between storages", "nolager": "is full and can't find a storage",
	"filtered": "blocked by the apprentice filter",
	"fetch": "fetching material", "tobuild": "carrying to the build", "build": "building", "nomat": "Waiting for building materials", "occupied": "All build sites are taken", "no_path": "path blocked"}

func _update_robots(dt: float) -> void:
	if not halted():
		_robot_clock += dt
	var seen := {}
	var authors := {}
	for project in s.ideas:
		if Game.Ideas.available(s, project):
			authors[s.ideas[project].author] = true
	var visible_area: Rect2 = world_view.view_rect
	var bounded := visible_area.size.x > 0.0
	visible_area = visible_area.grow(4.0)
	for r in s.robots:
		var id := int(r.id)
		seen[id] = true
		var n: Node3D = robot_nodes.get(id)
		var target := Vector3(r.x, 0.0, r.y)
		if bounded and not visible_area.has_point(Vector2(r.x, r.y)):
			if n != null:
				n.visible = false
			continue
		if n == null:
			n = Robot.build(id - 1)
			n.scale = Vector3.ONE * 0.85
			crew_lamp(n)
			n.rotation.y = yaw + PI
			var l := Label3D.new()
			l.name = "Tag"
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.font_size = 26
			l.fixed_size = true # lika stor på skärmen oavsett zoom
			l.pixel_size = 0.00055
			l.outline_size = 12
			l.outline_modulate = Color(0.04, 0.05, 0.07)
			l.no_depth_test = true
			l.position = Vector3(0, 2.0, 0)
			n.add_child(l)
			n.position = target
			add_child(n)
			robot_nodes[id] = n
		if not n.visible:
			n.position = target
			n.visible = true
		var move := target - n.position
		if move.length() > 3.0:
			n.position = target
		else:
			if move.length() > 0.02:
				n.rotation.y = lerp_angle(n.rotation.y, atan2(-move.x, -move.z), minf(1.0, dt * 10.0))
			n.position = n.position.lerp(target, minf(1.0, dt * 12.0))
		var t := _robot_clock + id
		var watching: bool = teach != null and int(teach.robot) == id
		var working: bool = r.state in ["mine", "chop", "coal", "feed", "build", "tend"]
		if working:
			# vänd dig mot det du arbetar med
			var ch = s.chore_by_id(r.chore)
			var aim := Vector2.INF
			if r.state == "build":
				# Sök bara när slaget börjar. En stor stämpel kan ha många byggplatser.
				if not n.has_meta("build_aim"):
					for site in s.sites:
						if int(site.by) == id:
							n.set_meta("build_aim", Vector2(site.x + site.w * 0.5, site.y + site.h * 0.5))
							break
				aim = n.get_meta("build_aim", Vector2.INF)
			elif r.get("dump") != null:
				aim = Vector2(r.dump) + Vector2(0.5, 0.5)
			elif ch != null and not ch.steps.is_empty():
				var st: Dictionary = ch.steps[int(r.step) % ch.steps.size()]
				var c: Vector2i = r.tc if r.tc != null else st.c
				if st.k == r.state:
					aim = Vector2(c) + Vector2(0.5, 0.5)
			if aim.is_finite() and aim.distance_squared_to(Vector2(n.position.x, n.position.z)) > 0.01:
				var look := Vector3(aim.x, 0, aim.y) - n.position
				n.rotation.y = lerp_angle(n.rotation.y, atan2(-look.x, -look.z), minf(1.0, dt * 10.0))
		elif watching or (id == selected_robot and r.state == "idle" and move.length() <= 0.02):
			var toward: Vector2 = s.player - Vector2(r.x, r.y)
			var heading := atan2(-toward.x, -toward.y) if watching and toward.length_squared() > 0.01 else yaw + PI
			n.rotation.y = lerp_angle(n.rotation.y, heading, minf(1.0, dt * 9.0))
		if r.state != "build" and n.has_meta("build_aim"):
			n.remove_meta("build_aim")
		# Visa det lärlingen bär mest av.
		var carry: Dictionary = r.get("carry", {})
		var best := ""
		for it in carry:
			if int(carry[it]) > 0 and (best == "" or int(carry[it]) > int(carry[best])):
				best = it
		var mood := "idle"
		if Game.robot_stuck(r):
			mood = "sad"
		elif best != "" or working:
			mood = "happy"
		Robot.animate(n, t, dt, {"walk": move.length() > 0.02 and not working, "work": working and r.state not in ["feed", "coal"],
			"job": r.state, "watch": watching, "selected": id == selected_robot, "cargo": best,
			"carry": best != "", "mood": mood, "item": B.item_color(best) if best != "" else Color.WHITE})
		var tag: Label3D = n.get_node("Tag")
		var txt := "#%d" % id
		if watching:
			txt = B.t("Apprentice %d · watching") % id
		elif (id == selected_robot and not working) or s.robots.size() == 1:
			if r.state == "nomat" and r.has("shortage"):
				txt += "  " + B.missing_short(r.shortage.items)
			else:
				txt += "  " + Hud.robot_activity(r, ROBOT_STATE)
		elif Game.robot_stuck(r):
			txt += " !"
		if tag.text != txt:
			tag.text = txt
		# En lång status överst, fri från grannens nummer när de står bredvid varandra.
		var raised: bool = watching or (id == selected_robot and (s.robots.size() > 1 or r.chore != "") and not working)
		tag.position.y = 2.0 + (0.75 * zoom if raised else 0.0)
		tag.modulate = Color("ff9c75") if Game.robot_stuck(r) else (Color("73ffd8") if id == selected_robot else Color.WHITE)
		tag.visible = zoom < GridView.FAR_ZOOM or id == selected_robot # på håll bara den valda
		var idea := n.get_node_or_null("Idea") as Sprite3D
		if idea == null and authors.has(id):
			idea = Sprite3D.new()
			idea.name = "Idea"
			idea.texture = Hud.ui_icon("idea")
			idea.modulate = Color("ffbe51")
			idea.fixed_size = true
			idea.pixel_size = 0.00057
			idea.no_depth_test = true
			idea.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			n.add_child(idea)
		if idea != null:
			idea.position.y = tag.position.y + 0.77
			idea.visible = tag.visible and authors.has(id)
	for id in robot_nodes.keys():
		if not seen.has(id):
			robot_nodes[id].queue_free()
			robot_nodes.erase(id)

## Bygga, riva och vrida (från musen).
func do_build(v: String, t: Dictionary, x: int, y: int, r: int) -> void:
	var grid = s.grid_of(v)
	var previous = grid.at(x, y)
	var free_copy: bool = t.kind == "copy" and s.free_copies > 0 and v == "floor"
	act("build", [v, t.duplicate(), x, y, r])
	if net.active:
		return
	var placed = grid.at(x, y)
	if placed == null or is_same(placed, previous):
		return
	_remember(_reverse_build(v, placed, previous, free_copy))

func _reverse_build(v: String, placed: Dictionary, previous, free_copy: bool) -> Dictionary:
	if previous != null:
		return {"op": "restore_belt", "a": [v, placed.x, placed.y, previous.rot], "id": placed.id, "old_id": previous.id}
	return {"op": "undo_free_copy" if free_copy else "remove_at", "a": [v, placed.x, placed.y], "id": placed.id}

func do_remove(v: String, x: int, y: int) -> void:
	if drag == null or drag.kind != "remove":
		undo_gesture += 1
	var e = s.grid_of(v).at(x, y)
	var back = _restore_cmd(v, e)
	if back != null and not undo_pending.values().any(func(u): return u.id == e.id and u.view == v):
		undo_pending["%s|%d|%d" % [v, x, y]] = {"id": e.id, "view": v, "cmd": back}
	act("remove_at", [v, x, y])

## Kommandot som bygger tillbaka `e` som den stod. null om den inte går att bygga igen.
func _restore_cmd(v: String, e):
	if e == null:
		return null
	if e.get("trial_new", false):
		if not s.in_reach(e.x, e.y, e.w, e.h):
			return null
		return {"op":"build", "a":[v, Game.Trial.tool(e.prototype), e.x, e.y, e.rot]}
	if (e.kind == "source" and e.role != "feeder") or (e.kind == "sink" and e.role != "depot"):
		if v != "bench" or s.phase != "floor":
			return null
		for p in s.bench.ports:
			if Grid.port_id(p) == e.get("port_id", ""):
				return {"op": "place_port", "a": [int(e.x), int(e.y), p.dir, p.item]}
		return null
	var t = Game.tool_of(e)
	if e.kind == "machine" and v == "bench":
		t = {"kind": "machine", "mtype": e.mtype, "recipe": e.recipe}
		if e.get("far_outlet", false):
			t.far_outlet = true
	if t == null:
		return null
	if v == "floor" and (is_remote() or not s.in_reach(int(e.x), int(e.y), int(e.w), int(e.h))):
		return {"op": "place_site", "a": [t, int(e.x), int(e.y), int(e.rot)]}
	return {"op": "build", "a": [v, t, int(e.x), int(e.y), int(e.rot)]}

func _remember(cmd: Dictionary) -> void:
	redo.clear()
	undo.append({"g": undo_gesture, "cmd": cmd})
	if undo.size() > 500:
		var oldest: int = undo[0].g
		while not undo.is_empty() and undo[0].g == oldest:
			undo.pop_front()

## Bara egna lokala kommandon får ta bort en byggdel via historiken.
## Kontrollera identiteten före rivning så att en ersättare inte försvinner.
func undo_remove(forward := false) -> void:
	var source := redo if forward else undo
	var target := undo if forward else redo
	if source.is_empty():
		err(B.t("Nothing to redo.") if forward else B.t("Nothing to undo."))
		return
	var gesture: int = source[-1].g
	var n := 0
	while not source.is_empty() and source[-1].g == gesture:
		var c: Dictionary = source[-1].cmd
		if net.active:
			if c.op not in ["build", "place_port", "place_site"]:
				err(B.t("This action is only available in single player."))
				return
			act(c.op, c.a)
			source.pop_back()
			n += 1
			continue
		var opposite = null
		var a: Array = c.a
		var grid = s.grid_of(a[0]) if c.op in ["remove_at", "set_rot", "build", "restore_belt", "undo_free_copy"] else null
		var previous = null
		var free_copy := false
		if c.op in ["remove_at", "set_rot", "restore_belt", "undo_free_copy"]:
			var part = grid.at(a[1], a[2])
			if part == null or part.id != c.id or (a[0] == "floor" and not s.in_reach(part.x, part.y, part.w, part.h)):
				err(B.t("The building has changed or is out of reach."))
				return
			if c.op == "set_rot":
				opposite = {"op": "set_rot", "a": [a[0], a[1], a[2], part.rot], "id": part.id}
			else:
				opposite = _restore_cmd(a[0], part)
				if opposite != null:
					opposite.old_id = part.id
		elif c.op == "build":
			previous = grid.at(a[2], a[3])
			if c.has("id"):
				if previous == null or previous.id != c.id or previous.kind != "belt":
					err(B.t("The building has changed or is out of reach."))
					return
			elif previous != null:
				err(B.t("Occupied."))
				return
			free_copy = a[1].kind == "copy" and s.free_copies > 0 and a[0] == "floor"
		var actual := {"op": c.op, "a": a, "pos": s.player, "car": s.in_car}
		var result = s.exec_cmd(actual)
		_done(actual, result)
		if result is String and result != "":
			return # behåll återstående kommandon tills spelaren har material och plats
		source.pop_back()
		if c.op in ["build", "restore_belt"]:
			var placed = grid.at(a[2], a[3]) if c.op == "build" else grid.at(a[1], a[2])
			if placed != null:
				if c.op == "build":
					opposite = _reverse_build(a[0], placed, previous, free_copy)
				else:
					opposite.id = placed.id # gör om bron bara på just detta band
				for stack in [source, target]:
					for entry in stack:
						var prev: Dictionary = entry.cmd
						if prev.get("id", -1) == c.get("old_id", -2) and prev.a[0] == a[0]:
							prev.id = placed.id
		if opposite != null:
			target.append({"g": gesture, "cmd": opposite})
		n += 1
	undo_gesture += 1
	if n == 1:
		hud.push_message(B.t("Redone") if forward else B.t("Undone"))
	else:
		hud.push_message((B.t("Redone · %d changes") if forward else B.t("Undone · %d changes")) % n)
	play("click", -10.0)

func do_rot(v: String, x: int, y: int, r: int) -> void:
	if net.active:
		act("set_rot", [v, x, y, r])
		return
	var part = s.grid_of(v).at(x, y)
	if part == null or part.kind not in ["belt", "splitter", "sorter"] or part.rot == r:
		return
	var old: int = part.rot
	act("set_rot", [v, x, y, r])
	if not net.active and part.rot == r:
		_remember({"op": "set_rot", "a": [v, x, y, old], "id": part.id})

func _run_cmds(cmds: Array) -> void:
	for c in cmds:
		_done(c, s.exec_cmd(c))

## Ett långt drag ger många byggkommandon men kräver bara en uppdatering av panelerna.
func _refresh_sites() -> void:
	_site_refresh_pending = false
	hud.refresh_context()

## Efter ett kört kommando: felmeddelanden och följder för den som gjorde det, och uppdaterad HUD för alla.
## Ritbordets två utkast kan ha byggdelar med samma nummer. Låt aldrig
## ångra eller en kvarhängande markering ändra fel ritning vid ett byte.
func _bind_board() -> void:
	cancel_pointer()
	bench_view.setup(s.bench.grid, s, false)
	motor_hints = false
	hud.book_key = ""
	hud.context_scroll.scroll_vertical = 0
	if Game.Engineering.active(s) and inport_item not in Game.Engineering.INPUTS:
		inport_item = "metall"
	if view == "bench":
		selected_id = -1
		tool = {"kind":"select"}
	for history in [undo, redo]:
		for i in range(history.size() - 1, -1, -1):
			var cmd: Dictionary = history[i].cmd
			if cmd.op == "place_port" or (not cmd.a.is_empty() and is_same(cmd.a[0], "bench")):
				history.remove_at(i)
	for key in undo_pending.keys():
		if undo_pending[key].view == "bench":
			undo_pending.erase(key)

func _done(c: Dictionary, r) -> void:
	net.cmds_run += 1
	if r == null or (typeof(r) == TYPE_STRING and r == "") or (typeof(r) == TYPE_BOOL and r) or (typeof(r) == TYPE_DICTIONARY and not r.has("error")):
		net.cmds_ok += 1
	var own: bool = c.get("from", s.me) == s.me
	var msg = r if typeof(r) == TYPE_STRING else null
	if own and c.op == "remove_at":
		var uk := "%s|%d|%d" % c.a
		if undo_pending.has(uk):
			if r == null:
				undo_pending[uk].cmd.old_id = undo_pending[uk].id
				_remember(undo_pending[uk].cmd)
				if not undo_hint:
					undo_hint = true
					hud.push_message(B.t("Demolished. Ctrl+Z puts back what you last demolished."))
			undo_pending.erase(uk)
	match c.op:
		"industry_choice":
			if own:
				err(msg)
			if hud.industry_panel.visible:
				hud.industry_panel.refresh.call_deferred()
		"buy_pack_van", "pack_need", "pack_command", "pack_take":
			if own:
				err(msg)
				if msg == null and c.op == "pack_command" and c.a[0] == "reroute":
					hud.push_message(B.t("New route ready. Cargo and stops kept."))
				if msg == null and c.op == "buy_pack_van":
					play("build", -6)
				if hud.pack_page.is_visible_in_tree():
					hud.pack_page.refresh(true)
			hud.context_key = ""
		"reroute":
			if own:
				if msg == null:
					hud.push_message(B.t("New route ready. Cargo and stops kept."))
					if c.a[0] == "courier" and is_instance_valid(hud.delivery_page):
						hud.delivery_page.refresh_route(c.a[1])
				else:
					err(msg)
			hud.context_key = ""
		"distribution_link", "distribution_remove", "supply_rule":
			if own:
				err(msg)
				if c.op == "distribution_link" and is_instance_valid(hud.delivery_page):
					hud.delivery_page.result(msg == null)
			hud.context_key = ""
		"build", "remove_at", "restore_belt", "undo_free_copy", "set_rot", "mine", "chop", "load_hatch", "take_output", "queue_craft", "set_sorter_filter":
			if own:
				err(msg)
				if msg != null and c.op == "build" and drag != null and drag.kind in ["build", "pipe"]:
					drag = null
		"take_belt":
			if own:
				_pickup_pending = false
				if msg != null:
					if drag != null and drag.kind == "pickup":
						cancel_pointer()
					err(msg)
				elif r and view == c.a[0]:
					var cell: Vector2i = c.a[1]
					var item: String = c.a[3]
					hud.show_pickup(cell, item)
					if view == "floor":
						player_gesture()
						_fly_chunk(item, _pickup_from)
					play("click", -12.0)
		"load_coal":
			if own:
				err(msg)
				if msg == null:
					play("click", -10.0)
					if teach != null:
						_teach_coal(c.a[0], c.a[1])
		"lager_want", "lager_keep", "lager_fill", "lager_rate", "lager_filter", "lager_minimum", "hub_output", "hub_name", "set_terminal":
			if c.op == "set_terminal":
				hud.terminal_updated()
			if c.op == "lager_fill" and hud.production_panel.visible:
				hud.production_panel.refresh(true)
			if own:
				err(msg)
			hud.context_key = ""
			hud.refresh_context()
		"lager_take", "lager_put", "fluid_load", "fluid_flush", "fluid_take", "fluid_recipe", "fluid_mode", "fluid_mark":
			if own:
				err(msg)
				if msg == null:
					play("click", -10.0)
			hud.refresh_all()
		"tend":
			if own:
				# under en visning räknas klicket som ett steg också när inget är moget
				if teach != null:
					_teach_tend(c.a[0], c.a[1])
				else:
					err(msg)
				if msg == null:
					play("click", -10.0)
				hud.context_key = ""
				hud.refresh_context()
		"load_feeder":
			if own:
				# under en visning räknas klicket som ett steg också när ryggsäcken är tom
				if teach != null:
					_teach_feed(c.a[0], c.a[1])
				else:
					err(msg)
				if msg == null:
					play("click", -10.0)
		"engineering_board", "reset_engineering":
			if msg == "":
				_bind_board()
				if own and c.op == "engineering_board" and c.a[0]:
					_enter_bench(true)
				else:
					hud.refresh_all()
			elif own:
				err(msg)
		"seal":
			if r.has("engineering"):
				_bind_board()
			if own:
				_sealed(r)
			else:
				hud.refresh_all()
		"refresh_part":
			if own:
				err(msg)
				if msg == null:
					hud.push_message(B.t("Draft updated. Check the belts and seal the hall again."))
			hud.refresh_all()
		"reseal", "confirm_reseal":
			if own:
				err(msg)
				if msg == null and c.a[0] == "update":
					hud.push_message(B.t("Update started. Follow each copy in Library → Updates (B)."))
			if msg == null and c.a[0] == "update":
				_clear_insyn()
			if own and msg == null and s.bench.editing != null:
				_show_seal(s.bench.editing)
			hud.refresh_all()
		"buy_car", "buy_box_truck":
			if own:
				car_pending = false
				err(msg)
				if msg == null:
					var spot = s.car_spot(c.op == "buy_box_truck")
					s.place_car(spot if spot != null else pending_spot if pending_spot != null else s.player)
					if hud.map_visible():
						hud.focus_vehicle(s.car_no)
					play("enter", -8.0)
			hud.refresh_all()
		"add_hall_inputs":
			if own:
				err(msg)
				if msg == null:
					selected_id = -1
					hud.push_message(B.t("Inputs added to the drawing. Seal the hall to update your copies."))
			hud.refresh_all()
		"place_port":
			if own:
				err(msg)
				if msg == null and view == "bench":
					var pe = s.bench.grid.at(c.a[0], c.a[1])
					selected_id = pe.id if pe != null else -1 # porten byggs om och får nytt nummer
			hud.refresh_all()
		"set_recipe":
			if own and c.a[1] == "servo_par":
				var machine = s.bench.grid.find_id(c.a[0])
				if machine != null and machine.get("recipe") == "servo_par" and s.bench.editing != null:
					hud.push_message(B.t("Servo pair selected. Seal again to update the copies."))
		"open_module":
			if own and view != "bench":
				toggle_bench(true)
			if own:
				set_tool({"kind": "select"})
			hud.refresh_all()
		"buy_truck":
			if own:
				car_pending = false
				err(msg)
				if msg == null:
					play("build", -6.0)
					_active_vehicle = 0 # uppdatera bilens skylt när flaket tillkommer
					hud.push_message(B.t("The car has got a flatbed with %d slots. Get in (G) and drive up to a storage to load.") % B.TRUCK_SLOTS)
			hud.refresh_all()
		"truck_load", "truck_unload", "truck_take", "truck_put":
			if own:
				err(msg)
				if msg == null:
					play("click", -10.0)
					if route_rec != null and (c.op == "truck_load" or c.op == "truck_unload"):
						_route_stop("load" if c.op == "truck_load" else "unload", c.a[0], c.a[1], c.a[2])
			# En flytt av gods ändrar varken forskningen eller verktygsraden.
			hud.refresh_context()
		"dispatch_truck", "park_truck", "buy_box_for_line":
			if msg == null:
				_active_vehicle = 0
				net.sent_fleet = []
				for remote in net.remote.values():
					remote.shown = 0
			if own:
				err(msg)
				if c.op == "buy_box_for_line":
					car_pending = false
					if msg == null:
						play("build", -6.0)
						hud.push_message(B.t("Box truck %d is running on line %d.") % [c.a[1], c.a[0]])
				elif c.op == "dispatch_truck":
					car_pending = false
					if msg == null:
						s.leave_car(dispatch_exit)
						selected_id = -1
						route_rec = null
						selected_carrier = s.next_carrier_id - 1
						hud.close_window()
						hud.push_message(B.t("Truck on route. Park it from the vehicle, map or Lines to take over."))
					dispatch_exit = Vector2.INF
				elif msg == null:
					if selected_carrier == c.a[0]:
						selected_carrier = -1
					if issue_focus.get("carrier") == c.a[0]:
						stop_watch()
					hud.push_message(B.t("Truck parked with its cargo. The line is saved."))
			hud.refresh_all()
		"buy_carrier", "save_line", "teach_carrier", "teach_line":
			if own:
				car_pending = false
				err(msg)
				if msg == null:
					route_rec = null
					play("build", -6.0)
					if c.op == "save_line":
						hud.show_lines(r.id)
						hud.push_message(B.t("Line %d saved without a vehicle.") % r.id)
					elif c.op == "buy_carrier":
						selected_carrier = s.next_carrier_id - 1
						hud.push_message(B.t("The carrier is built and drives the route by itself. Click it to see what it is doing, give it a new route or scrap it."))
					else:
						hud.push_message(B.t("Line updated. Each carrier switches at its next stop."))
			hud.refresh_all()
		"assign_line", "buy_for_line", "delete_line":
			if own:
				err(msg)
				if msg == null and c.op == "buy_for_line":
					play("build", -6.0)
			hud.refresh_all()
		"scrap_carrier":
			if own:
				err(msg)
				if msg == null and selected_carrier == c.a[0]:
					selected_carrier = -1
			hud.refresh_all()
		"save_template":
			if own:
				err(msg)
				if msg == null and not s.templates.is_empty():
					var nt: Dictionary = s.templates[-1]
					tool = {"kind": "stamp", "tid": nt.id}
					play("click", -8.0)
					hud.push_message(B.t("%s is saved with %d parts. Click where you want it. Idle apprentices build it with items from the storages.") % [B.tname(nt.name), nt.parts.size()])
			hud.refresh_all()
		"stamp":
			if own:
				err(msg)
				if msg == null:
					play("click", -8.0)
			hud.refresh_all()
		"place_site":
			if own:
				err(msg)
				if msg != null and drag != null and drag.kind in ["site_belt", "pipe"]:
					drag = null
				elif msg == null and not _site_refresh_pending:
					play("click", -10.0)
					var sx: int = int(c.a[1])
					var sy: int = int(c.a[2])
					var size := Game.tool_size(c.a[0], int(c.a[3]), s)
					if not s.in_reach(sx, sy, size.x, size.y):
						var rel = s.relay_covering(sx, sy, size.x, size.y)
						var now_ms := Time.get_ticks_msec()
						if rel != null and now_ms - _remote_hint_ms > 15000 and s.relay_stats(rel).idle == 0:
							_remote_hint_ms = now_ms
							hud.push_message(B.t("Build site placed. No idle apprentice is at this outpost yet."))
			if msg == null and not _site_refresh_pending:
				_site_refresh_pending = true
				_refresh_sites.call_deferred()
		"set_site_rot":
			pass
		"delete_template":
			if tool.kind == "stamp" and s.template_by_id(tool.tid) == null:
				tool = {"kind": "select"}
			hud.refresh_all()
		"new_hall", "new_design", "process_example":
			if own:
				err(msg)
				if c.op == "process_example" and msg == null:
					hud.close_window()
					_enter_bench(true)
				selected_id = -1
				set_tool({"kind": "select"})
				if msg == null and c.op == "new_hall":
					hud.push_message(B.t("Choose a container on the right, place it in the frame and connect the ports with belts."))
			hud.refresh_all()
		_:
			if own:
				err(msg)
			hud.refresh_all()

func toggle_pause() -> void:
	if net.active and not net.is_host:
		err(B.t("Only the host can pause and change the speed."))
		return
	paused = not paused
	hud.refresh_top()

func set_speed(sp: int) -> void:
	if net.active and not net.is_host:
		err(B.t("Only the host can pause and change the speed."))
		return
	speed = sp
	paused = false
	hud.refresh_top()

## Sant när man skriver i ett textfält: då ska tangenterna inte flytta gubben.
func _can_search() -> bool:
	return not _typing() or hud.distribution_panel.visible or hud.book_visible() or hud.robots_visible() or hud.production_panel.visible or hud.library_visible() or (not hud.window_visible() and (hud.port_search != null or (hud.hall_picker != null and hud.hall_picker.search.visible)))

func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit

# ---------- miljö ----------

func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = SKY_SHADER
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.86
	env.ssil_enabled = true
	env.ssil_intensity = 0.8
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.10
	env.adjustment_contrast = 1.07
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = Color("c4d4e4")
	env.fog_density = 0.0007
	env.fog_aerial_perspective = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.1
	sun.light_color = Color("fff1dc")
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	# Hela den synliga marken ligger på ungefär samma djup i den
	# fasta kameravinkeln. Använd hela skuggkartan för den ytan.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	env.fog_sun_scatter = 0.2 # solen lyser upp diset åt sitt håll
	daylight = Daylight.new()
	daylight.env = env
	daylight.sun = sun
	daylight.sky_mat = sm
	if args.has("tid"):
		daylight.fixed = clampf(float(args.tid), 0.0, 0.999)
	add_child(daylight)
	camera = Camera3D.new()
	camera.fov = 38
	camera.far = 900
	cam_attr = CameraAttributesPractical.new()
	cam_attr.dof_blur_far_enabled = true
	cam_attr.dof_blur_far_transition = 25.0
	cam_attr.dof_blur_near_enabled = true
	cam_attr.dof_blur_near_transition = 6.0
	cam_attr.dof_blur_amount = 0.05
	camera.attributes = cam_attr
	add_child(camera)

## Stenen på en malmruta som den ska stå just nu: krympt efter hur mycket som är kvar, borta när rutan är tom.
func _ore_tr(c: Vector2i) -> Transform3D:
	var tr: Transform3D = ore_rocks[c][2]
	var left: int = s.ore_left(c.x, c.y)
	if left <= 0:
		return tr.scaled_local(Vector3.ZERO)
	var f: float = clampf(float(left) / maxf(1.0, float(s.ore_cap.get(c, 1))), 0.0, 1.0)
	return tr.scaled_local(Vector3.ONE * (0.6 + 0.4 * f))

func _ground_mask() -> ImageTexture:
	# r = malmruta, g = jord runt malm, b = betong. Bilden täcker hela världen från (WORLD_X0, WORLD_Y0).
	var img := Image.create(B.WORLD_W, B.WORLD_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	for c in s.ore:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var px: int = c.x + dx - B.WORLD_X0
				var py: int = c.y + dy - B.WORLD_Y0
				if px < 0 or py < 0 or px >= B.WORLD_W or py >= B.WORLD_H:
					continue
				var col := img.get_pixel(px, py)
				col.g = max(col.g, 0.6)
				if dx == 0 and dy == 0:
					col.r = 1.0
				img.set_pixel(px, py, col)
	# betongen: garaget och plattan vid lastkajen
	for r in [B.GARAGE.grow_side(SIDE_TOP, 1), Rect2i(50, 14, B.WORLD_X1 - 50, 8)]:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var col := img.get_pixel(x - B.WORLD_X0, y - B.WORLD_Y0)
				col.b = 1.0
				img.set_pixel(x - B.WORLD_X0, y - B.WORLD_Y0, col)
	return ImageTexture.create_from_image(img)

## Slitaget i marken: en bild över hela världen där varje byggd ruta är ljus. Markens shader gör den till
## packad jord med ojämn kant. Byggs om när något byggs eller rivs, högst två gånger i sekunden.
var wear_tex: ImageTexture
var wear_world := 0
var wear_rev := -1
var wear_data := PackedByteArray()
var wear_t := 0.0
var grid_now := 0.14
const WEAR := {"belt": 150, "bridge": 150, "power": 120}

static func wear_bytes(entities: Array) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(B.WORLD_W * B.WORLD_H)
	for e in entities:
		var v: int = WEAR.get(e.kind, 255)
		var ring: int = v * 45 / 100 # rutorna intill slits också, men mindre
		for dy in range(-1, int(e.h) + 1):
			var py: int = int(e.y) + dy - B.WORLD_Y0
			if py < 0 or py >= B.WORLD_H:
				continue
			for dx in range(-1, int(e.w) + 1):
				var px: int = int(e.x) + dx - B.WORLD_X0
				if px < 0 or px >= B.WORLD_W:
					continue
				var inside: bool = dx >= 0 and dy >= 0 and dx < int(e.w) and dy < int(e.h)
				var i: int = py * B.WORLD_W + px
				data[i] = maxi(data[i], v if inside else ring)
	return data

## Slitaget i en ruta är högsta värdet för byggnaden och grannarnas kant.
## Svagaste mitt (120) är starkare än kraftigaste kant (114).
static func patch_wear(data: PackedByteArray, g: Grid, changes: Array) -> void:
	var idx := g.index()
	for c in changes:
		var area := Rect2i(c[1], c[2], c[3], c[4]).grow(1)
		area = area.intersection(Rect2i(B.WORLD_X0, B.WORLD_Y0, B.WORLD_W, B.WORLD_H))
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var center = idx.get(Vector2i(x, y))
				var v := 0
				if center != null:
					v = WEAR.get(center.kind, 255)
				else:
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							var e = idx.get(Vector2i(x + dx, y + dy))
							if e != null:
								v = maxi(v, WEAR.get(e.kind, 255))
					v = v * 45 / 100
				data[(y - B.WORLD_Y0) * B.WORLD_W + (x - B.WORLD_X0)] = v

func _update_wear(dt: float) -> void:
	# rutnätet syns tydligt bara när det behövs: med ett byggverktyg i handen
	var want := 0.14 if tool.kind != "select" else 0.035
	if absf(grid_now - want) > 0.001:
		grid_now = move_toward(grid_now, want, dt * 0.5)
		ground_mat.set_shader_parameter("grid_k", grid_now)
	wear_t -= dt
	var id: int = s.world.get_instance_id()
	if (id == wear_world and wear_rev == s.world.rev) or wear_t > 0.0 or wear_tex == null:
		return
	var changes = s.world.changes_since(wear_rev) if id == wear_world else null
	if changes == null:
		wear_data = wear_bytes(s.world.entities)
	else:
		patch_wear(wear_data, s.world, changes)
	wear_rev = s.world.rev
	wear_world = id
	wear_t = 0.5
	wear_tex.update(Image.create_from_data(B.WORLD_W, B.WORLD_H, false, Image.FORMAT_R8, wear_data))

func _build_ground() -> void:
	var root := Node3D.new()
	add_child(root)
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = GROUND_SHADER
	tracks.setup(ground_mat)
	ground_mat.set_shader_parameter("mask", _ground_mask())
	ground_mat.set_shader_parameter("world_size", Vector2(B.WORLD_W, B.WORLD_H))
	ground_mat.set_shader_parameter("world_origin", Vector2(B.WORLD_X0, B.WORLD_Y0))
	ground_mat.set_shader_parameter("snow", Vector3(B.ICE_FIELD.x, B.ICE_FIELD.y, B.SNOW_R))
	wear_tex = ImageTexture.create_from_image(Image.create(B.WORLD_W, B.WORLD_H, false, Image.FORMAT_R8))
	ground_mat.set_shader_parameter("wear", wear_tex)
	wear_world = 0
	var plane := PlaneMesh.new()
	plane.size = Vector2(B.WORLD_W + 400, B.WORLD_H + 400)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = ground_mat
	mi.position = Vector3(B.WORLD_X0 + B.WORLD_W / 2.0, 0, B.WORLD_Y0 + B.WORLD_H / 2.0)
	root.add_child(mi)
	# Malmen ritas i grupper per trakt (48 × 48 rutor), sort och variant, så att bara fälten i bild ritas.
	var groups := {}
	for c in s.ore:
		var variant := "a" if Game.hash01(c.x, c.y, 12) < 0.5 else "b"
		var key := "%s_%s:%d:%d" % [s.ore[c], variant, floori(c.x / 48.0), floori(c.y / 48.0)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(c)
	for key in groups:
		var cells: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Models.mesh_of("malm_" + str(key).get_slice(":", 0))
		mm.instance_count = cells.size()
		for i in cells.size():
			var c: Vector2i = cells[i]
			var h := Game.hash01(c.x, c.y, 9)
			var h2 := Game.hash01(c.x, c.y, 10)
			# rikare rutor har större stenar
			var rich: float = clampf(float(s.ore_cap.get(c, 150)) / 1500.0, 0.0, 1.0)
			# Bryt upp rutmönstret även där grannrutorna är lika rika.
			var vein := Game.hash01(c.x, c.y, 31)
			var spread := Vector3(0.82 + 0.25 * vein, 0.67 + h2 * 0.61, 1.08 - 0.23 * vein)
			var b := Basis(Vector3.UP, h * TAU).scaled_local(spread * (0.92 + h * 0.24 + rich * 0.47))
			var tr := Transform3D(b, Vector3(c.x + 0.5 + (vein - 0.5) * 0.39, 0, c.y + 0.5 + (h2 - 0.5) * 0.35))
			ore_rocks[c] = [mm, i, tr]
			mm.set_instance_transform(i, _ore_tr(c))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		root.add_child(mmi)
	root.add_child(_garage())

## Den öppna långsidan ger fri sikt över bänken. Stolpar och markeringar
## delar ett enda nät och ligger på samma sida om linjen som tidigare.
func _garage() -> MeshInstance3D:
	const S = Models.Shapes
	var base := Node3D.new()
	var steel := S._mat(Color("607588"), 0.0, 0.52, 0.35)
	var dark := S._mat(Color("24384b"))
	var orange := S._mat(Color("ef741e"))
	var yellow := S._mat(Color("edba36"))
	var white := S._mat(Color("ecf2ee"))
	var light := S._mat(Color("a0edff"), 0.6)
	var g := B.GARAGE
	var left := float(g.position.x)
	var mid := left + g.size.x * 0.5
	var right := float(g.end.x)
	var z := float(g.position.y)
	var end := float(g.end.y)
	var wb := Vector2(B.WORKBENCH_POS) + Vector2(2.5, 2.0)
	S.garage_floor(base, Vector3(wb.x, 0, wb.y), Vector3(mid, 0, end), g.size.x)
	S._part(base, S._box(0.12, 0.02, g.size.y), yellow, Vector3(left, 0.01, (z + end) / 2))
	for row in [z, end]:
		S._part(base, S._box(g.size.x, 0.02, 0.12), yellow, Vector3(mid, 0.01, row))
	for edge in [left, right]:
		S._part(base, S._box(0.51, 0.067, 0.51), dark, Vector3(edge, 0.034, end))
		S._part(base, S._cyl(0.05, 0.22, 0.6, 12), orange, Vector3(edge, 0.36, end))
		S._part(base, S._cyl(0.096, 0.133, 0.115, 12), white, Vector3(edge, 0.45, end))
	for offset in [2, 10]:
		S._part(base, S._box(0.12, 0.02, 4), yellow, Vector3(right, 0.01, z + offset))
	# Låt plåten sluta där gångvägarna börjar. Portarnas trösklar ligger
	# i marknivå och den sammanhängande balken går över båda öppningarna.
	var back := B.GARAGE_WALLS[0].position.y + 0.5
	for wall: Rect2i in B.GARAGE_WALLS:
		var center := wall.position.x + wall.size.x * 0.5
		S._part(base, S._box(wall.size.x, 1.4, 0.2), steel, Vector3(center, 0.7, back))
		S._part(base, S._box(wall.size.x, 0.2, 0.32), dark, Vector3(center, 1.44, back))
		for x in range(wall.position.x + 1, wall.end.x, 2):
			S._part(base, S._box(1.03, 0.75, 0.12), dark, Vector3(x, 0.83, back + 0.11))
			for j in 3:
				S._part(base, S._box(0.85, 0.075, 0.077), steel, Vector3(x, 0.63 + j * 0.19, back + 0.19))
	for x in [left + 0.2, mid, right - 0.2]:
		S._part(base, S._box(0.32, 3.2, 0.32), dark, Vector3(x, 1.6, back))
		S._part(base, S._box(0.48, 0.46, 0.46), steel, Vector3(x, 0.23, back))
		S._part(base, S._box(0.35, 0.22, 0.35), yellow, Vector3(x, 0.64, back))
	S._part(base, S._box(g.size.x, 0.28, 0.62), dark, Vector3(mid, 3, back))
	S._part(base, S._box(g.size.x - 0.4, 0.09, 0.07), yellow, Vector3(mid, 3.09, back + 0.316))
	for i in range(1, B.GARAGE_WALLS.size()):
		var a: float = B.GARAGE_WALLS[i-1].end.x
		var b: float = B.GARAGE_WALLS[i].position.x
		var center := (a + b) * 0.5
		S._part(base, S._box(b - a, 0.105, 0.09), light, Vector3(center, 2.935, back + 0.326))
		S._part(base, S._box(b - a, 0.028, 1.12), steel, Vector3(center, 0.012, back))
		for side in [-1, 1]:
			S._part(base, S._box(0.17, 1.02, 0.19), steel, Vector3(center + side * 2.88, 2.56, back), Vector3(0, 0, side * 0.81))
			var jamb: float = center + side * ((b - a) * 0.5 + 0.1)
			S._part(base, S._box(0.2, 1.6, 0.37), dark, Vector3(jamb, 0.8, back))
			for j in 3:
				S._part(base, S._box(0.21, 0.15, 0.39), yellow, Vector3(jamb, 0.24 + j * 0.42, back))
			S._part(base, S._box(0.23, 0.09, 0.4), light, Vector3(jamb, 1.61, back))
			S._part(base, S._box(0.085, 0.018, 1.09), yellow, Vector3(jamb - side * 0.25, 0.032, back))
	var facade := MeshInstance3D.new()
	facade.mesh = Models.one_surface(S.merged(base))
	Workshop.fit(facade, "garage")
	facade.get_node("Fittings").position = Vector3(mid, 0, back)
	base.free()
	return facade

func _build_decor() -> void:
	_build_mountains()
	scenery = Scenery.new()
	add_child(scenery)
	scenery.bind_tracks(tracks)
	scenery.reset(s)
	_build_landmarks()
	var trees := []
	for i in 12000:
		# skog i ett brett bälte runt världen
		var x := B.WORLD_X0 - 40 + Game.hash01(i, 1, 21) * (B.WORLD_W + 80)
		var y := B.WORLD_Y0 - 40 + Game.hash01(i, 2, 21) * (B.WORLD_H + 80)
		if x > B.WORLD_X0 - 1 and y > B.WORLD_Y0 - 1 and x < B.WORLD_X1 + 1 and y < B.WORLD_Y1 + 1:
			continue
		trees.append(Vector2(x, y))
	# inga träd på vägen eller på uppskjutningsplatsen
	var pad := Vector2(RESEARCH_PAD.x, RESEARCH_PAD.z)
	trees = trees.filter(func(v): return not (v.x > 55.0 and absf(v.y - ROAD_Z) < 5.0) and v.distance_squared_to(pad) > 81.0 and not Rect2(56, ROAD_Z, 20, 13).has_point(v) and not Rect2(56, 2, 13, 11).has_point(v))
	# var tredje träd i skogen är en björk
	var birches := []
	var pines := []
	for i in trees.size():
		if Game.hash01(i, 3, 24) < 0.34:
			birches.append(trees[i])
		else:
			pines.append(trees[i])
	trees = pines
	_build_props()
	# skogsbältet runt världen: granar av två slag och björkar
	var firs := []
	var firs_b := []
	for i in trees.size():
		if i % 5 < 3:
			firs.append(trees[i])
		else:
			firs_b.append(trees[i])
	for pair in [["trad_gran_a", firs], ["trad_gran_b", firs_b], ["trad_bjork_a", birches]]:
		var pts: Array = pair[1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Models.mesh_of(pair[0])
		mm.instance_count = pts.size()
		for i in pts.size():
			var h := Game.hash01(i, 7, 23)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3.ONE * (0.8 + h * 0.9)), Vector3(pts[i].x, 0, pts[i].y)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		add_child(mmi)

func _prop(model: String, pos: Vector3, yaw := 0.0, sc := 1.0) -> Node3D:
	var n := Models.inst(model)
	Models.one(n)
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * sc
	add_child(n)
	if model == "lamp_post":
		# lyktan tänds när det blir natt
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 3.0, -0.7)
		lamp.omni_range = 11.0
		lamp.light_color = Color("ffd9a0")
		lamp.light_energy = 0.0
		lamp.visible = false
		n.add_child(lamp)
		night_lights.append([lamp, 2.6])
	var cc := Vector2i(floori(pos.x), floori(pos.z))
	if B.in_world(cc.x, cc.y):
		if not prop_cells.has(cc):
			prop_cells[cc] = []
		prop_cells[cc].append(n)
	return n

## Föremål runt garaget och lastkajen, vägen till uppskjutningsplatsen och staketet längs östra kanten.
func _build_props() -> void:
	var g := B.GARAGE
	# lagerhyllor och gods väster om garaget
	for z in [9.6, 12.2, 14.8]:
		_prop("shelf", Vector3(g.position.x - 0.8, 0, z), PI / 2)
	_prop("pallet", Vector3(g.position.x - 1.3, 0, 17.2), 0.2)
	_prop("pallet", Vector3(g.position.x - 1.2, 0, 18.6), -0.1)
	_prop("crate", Vector3(g.position.x - 2.6, 0, 17.0), 0.3)
	_prop("crate", Vector3(g.position.x - 2.5, 0, 17.9), -0.2)
	_prop("crate", Vector3(g.position.x - 2.55, 0.6, 17.4), 0.6, 0.85)
	_prop("barrel", Vector3(g.position.x - 2.4, 0, 19.3))
	_prop("barrel", Vector3(g.position.x - 1.7, 0, 19.7))
	_prop("barrel", Vector3(g.position.x - 2.3, 0, 20.0), 1.0)
	# lyktstolpar i garagets hörn, armen in mot plattan
	_prop("lamp_post", Vector3(g.position.x, 0, g.position.y), -PI / 4)
	_prop("lamp_post", Vector3(g.end.x, 0, g.position.y), -3 * PI / 4)
	_prop("lamp_post", Vector3(g.position.x, 0, g.end.y), PI / 4)
	_prop("lamp_post", Vector3(g.end.x, 0, g.end.y), 3 * PI / 4)
	# vägen från lastkajen österut till uppskjutningsplatsen
	var road_z := ROAD_Z
	var x0: float = B.DELIVERY.end.x + 0.4
	var x1 := 150.0
	var asphalt := Models.Shapes._matx(Color("3c4047"), "rock", 0.96)
	asphalt.uv1_world_triplanar = true
	asphalt.normal_scale = 0.23
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("d8d8d0")
	var yellow := StandardMaterial3D.new()
	yellow.albedo_color = Color("d9b13a")
	var road := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(x1 - x0, 0.04, ROAD_HALF_WIDTH * 2.0)
	road.mesh = rm
	road.material_override = asphalt
	road.position = Vector3((x0 + x1) / 2.0, 0.02, road_z)
	add_child(road)
	# Vändyta söder om infarten. Kantlinjer och lyktor följer den nya ytterkanten.
	var apron_start := float(B.WORLD_X1) + 0.45
	var apron_end := 75.0
	var apron := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(apron_end - apron_start, 0.04, 5.0)
	apron.mesh = am
	apron.material_override = asphalt
	apron.position = Vector3((apron_start + apron_end) / 2.0, 0.02, road_z + 5.0)
	add_child(apron)
	var paint := MultiMesh.new()
	paint.transform_format = MultiMesh.TRANSFORM_3D
	var stripe := BoxMesh.new()
	stripe.size = Vector3(1.0, 0.012, 0.12)
	stripe.material = white
	paint.mesh = stripe
	var lines := []
	for side in [-1.0, 1.0]:
		var start: float = x0 if side < 0 else apron_end
		lines.append([start, x1, road_z + side * 2.3])
		# Lämna öppet för vändbågen på den södra sidan.
		lines.append([x0, TURN_X + 1.5 if side < 0 else TURN_X - TURN_RADIUS - 0.53, road_z + side * 1.25])
	lines.append([apron_start, apron_end, road_z + 7.3])
	paint.instance_count = lines.size()
	for i in lines.size():
		var line: Array = lines[i]
		var basis := Basis.from_scale(Vector3(line[1] - line[0], 1, 1))
		paint.set_instance_transform(i, Transform3D(basis, Vector3((line[0] + line[1]) * 0.5, 0.045, line[2])))
	var stripes := MultiMeshInstance3D.new()
	stripes.multimesh = paint
	add_child(stripes)
	# Färdriktning vid infarten, i vändfickan och på väg ut.
	var arrows := MultiMesh.new()
	arrows.transform_format = MultiMesh.TRANSFORM_3D
	arrows.mesh = stripe
	var signs := [[Vector2(73.0,road_z - 0.78),0.31],[Vector2(TURN_X + 1.14,road_z + TURN_RADIUS * 2.0),0.0],[Vector2(71.0,road_z + 1.1),PI]]
	arrows.instance_count = 3 * signs.size()
	for i in signs.size():
		var p: Vector2 = signs[i][0]
		var base := Transform3D(Basis(Vector3.UP,signs[i][1]), Vector3(p.x,0.046,p.y))
		arrows.set_instance_transform(i*3,base.scaled_local(Vector3(1.38,1,1.65)))
		for j in 2:
			var side := 2*j-1
			var tip := Transform3D(Basis(Vector3.UP,-0.66*side),Vector3(-0.49,0,side*0.21))
			arrows.set_instance_transform(i*3+j+1,base * tip.scaled_local(Vector3(0.74,1,1.65)))
	var markings := MultiMeshInstance3D.new()
	markings.multimesh = arrows
	add_child(markings)
	var dash := MultiMesh.new()
	dash.transform_format = MultiMesh.TRANSFORM_3D
	var dm := BoxMesh.new()
	dm.size = Vector3(1.3, 0.045, 0.14)
	dm.material = yellow
	dash.mesh = dm
	var nd := int((x1 - apron_end) / 3.0)
	dash.instance_count = nd
	for i in nd:
		dash.set_instance_transform(i, Transform3D(Basis(), Vector3(apron_end + 1.5 + i * 3.0, 0.023, road_z)))
	var dmi := MultiMeshInstance3D.new()
	dmi.multimesh = dash
	add_child(dmi)
	# Målade spärrfält vid kajen och korta ledstreck i vändfickan.
	# Använd samma cirkel som lastbilen så att strecken visar dess verkliga väg.
	var guides := MultiMesh.new()
	guides.transform_format = MultiMesh.TRANSFORM_3D
	var bar := BoxMesh.new()
	bar.size = Vector3(1.0, 0.008, 1.0)
	bar.material = yellow
	guides.mesh = bar
	const ARC_MARKS := 10
	const SIDE_MARKS := 6
	guides.instance_count = ARC_MARKS + 2 * SIDE_MARKS
	for i in ARC_MARKS:
		var angle := PI * (i + 0.5) / ARC_MARKS
		var point := _turn_point(angle)
		guides.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -angle).scaled_local(Vector3(0.39, 1, 0.093)), Vector3(point.x, 0.049, point.y)))
	for i in 2:
		var sign_z := 2 * i - 1
		var stripe_basis := Basis(Vector3.UP, sign_z * 0.6).scaled_local(Vector3(0.145, 1, 0.83))
		for j in SIDE_MARKS:
			var p := Vector3(x0 + 0.32 + j * 0.46, 0.05, road_z + sign_z * 1.77)
			guides.set_instance_transform(ARC_MARKS + SIDE_MARKS * i + j, Transform3D(stripe_basis, p))
	var safety := MultiMeshInstance3D.new()
	safety.multimesh = guides
	safety.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(safety)
	# lyktstolpar längs vägen
	for i in 6:
		var lx := 58.0 + i * 7.0
		_prop("lamp_post", Vector3(lx, 0, road_z - 3.0), -PI / 2)
		_prop("lamp_post", Vector3(lx + 3.5, 0, road_z + (8.0 if lx + 3.5 < apron_end else 3.0)), PI / 2)
	# gods och en truck vid lastkajen, utanför den byggbara världen
	var ex: float = B.WORLD_X1 + 1.0
	_prop("forklift", Vector3(ex + 1.2, 0, road_z + 9.6), -0.6)
	_prop("pallet", Vector3(ex + 0.4, 0, road_z - 4.4), 0.1)
	_prop("pallet", Vector3(ex + 1.8, 0, road_z - 4.6), -0.3)
	_prop("crate", Vector3(ex + 3.2, 0, road_z - 4.3), 0.4)
	_prop("crate", Vector3(ex + 3.3, 0.6, road_z - 4.3), 0.9, 0.8)
	_prop("crate", Vector3(ex + 4.1, 0, road_z - 4.9), -0.2)
	_prop("barrel", Vector3(ex + 0.5, 0, road_z + 10.6))
	_prop("barrel", Vector3(ex + 1.2, 0, road_z + 11.0))
	_prop("barrel", Vector3(ex + 3.0, 0, road_z + 9.4))
	_prop("shelf", Vector3(ex + 3.4, 0, road_z + 11.2))
	# staket längs östra kanten, med öppning för vägen
	var fence := MultiMesh.new()
	fence.transform_format = MultiMesh.TRANSFORM_3D
	fence.mesh = Models.mesh_of("fence")
	var spots := []
	var fz := float(B.WORLD_Y0) + 1.0
	while fz < B.WORLD_Y1:
		if absf(fz - road_z) > 3.6:
			spots.append(fz)
		fz += 2.0
	fence.instance_count = spots.size()
	for i in spots.size():
		fence.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(B.WORLD_X1 + 0.25, 0, spots[i])))
	var fmi := MultiMeshInstance3D.new()
	fmi.multimesh = fence
	add_child(fmi)

## Verkstaden runt bänkens insida, med golv och varmt ljus ovanför bordet.
func _build_workshop() -> void:
	worktop = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(380, 380)
	worktop.mesh = pm
	worktop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://shaders/worktop.gdshader")
	worktop.material_override = surface
	bench_root.add_child(worktop)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(5, 9, 4)
	lamp.omni_range = 22
	lamp.light_energy = 1.2
	lamp.light_color = Color("ffe8c8")
	lamp.shadow_enabled = true
	bench_root.add_child(lamp)

func _build_mountains() -> void:
	# en ring av låga berg runt världen, med snö på topparna
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector2(B.WORLD_X0 + B.WORLD_W / 2.0, B.WORLD_Y0 + B.WORLD_H / 2.0)
	var segs := 420
	# ringarna följer världens form (en rundad rektangel), så många rutor utanför kanten
	var rings := [[85.0, 0.0], [120.0, 1.7], [165.0, 0.9], [225.0, 0.0]]
	var pts := []
	for i in segs + 1:
		var a := TAU * i / segs
		var row := []
		for rr in rings:
			var hgt: float = rr[1] * (14.0 + 26.0 * Game.hash01(i % segs, 1, 77) + 12.0 * sin(a * 3.0 + 1.3) + 8.0 * sin(a * 7.0))
			var hx: float = B.WORLD_W / 2.0 + rr[0]
			var hy: float = B.WORLD_H / 2.0 + rr[0] * 0.8
			var rad: float = 1.0 / pow(pow(absf(cos(a)) / hx, 4.0) + pow(absf(sin(a)) / hy, 4.0), 0.25)
			row.append(Vector3(c.x + cos(a) * rad, max(0.0, hgt), c.y + sin(a) * rad))
		pts.append(row)
	for i in segs:
		for k in rings.size() - 1:
			var q := [pts[i][k], pts[i + 1][k], pts[i + 1][k + 1], pts[i][k + 1]]
			for tri in [[0, 2, 1], [0, 3, 2]]:
				for j in tri:
					var v: Vector3 = q[j]
					var col := Color("4d6b3c").lerp(Color("6f7370"), clampf(v.y / 30.0, 0, 1))
					if v.y > 44.0:
						col = Color("eef2f5")
					st.set_color(col)
					st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## En malmsten kan annars sticka upp genom bandet och skymma lasten.
## När bandet rivs ska samma fyndighet med kvarvarande mängd synas igen.
func _cover_ore(c: Vector2i, part) -> void:
	var hidden: bool = part != null and part.kind in ["belt", "bridge", "splitter", "sorter", "instance"]
	if hidden == _covered_ore.has(c) or not ore_rocks.has(c):
		return
	var rk: Array = ore_rocks[c]
	if hidden:
		_covered_ore[c] = true
		rock_hits.erase(c)
		rk[0].set_instance_transform(rk[1], rk[2].scaled_local(Vector3.ZERO))
	else:
		_covered_ore.erase(c)
		rk[0].set_instance_transform(rk[1], _ore_tr(c))

## Dölj gräs och malm under det som står i världen (när världen ändras).
func _update_grass(dt: float, motion: Vector3) -> void:
	# I ×4 hinner skåplastbilen över elva rutor på en femtedels sekund.
	# Förbered mark framför bilen även när vägen svänger eller vi backar.
	var ahead := Vector2.ZERO
	if s.in_car and dt > 0.0:
		ahead = (Vector2(motion.x, motion.z) * (0.2 / dt)).limit_length(16.0)
	scenery.update(world_view.view_rect if view == "floor" else Rect2(), ahead)
	if grass_rev == s.world.rev:
		return
	var changes = s.world.changes_since(grass_rev)
	grass_rev = s.world.rev
	var idx: Dictionary = s.world.index()
	if changes == null:
		for c in _covered_ore.keys():
			_cover_ore(c, idx.get(c))
		for c in idx:
			if ore_rocks.has(c):
				_cover_ore(c, idx[c])
	else:
		# Även hallens inre rutor ska täckas och återställas vid rivning.
		for change in changes:
			for y in range(change[2], change[2] + change[4]):
				for x in range(change[1], change[1] + change[3]):
					var c := Vector2i(x, y)
					if ore_rocks.has(c):
						_cover_ore(c, idx.get(c))
	for cc in prop_cells:
		var free: bool = not idx.has(cc)
		for n in prop_cells[cc]:
			n.visible = free

## Samma fäste för tornet, startplattan och raketen. Gången slutar vid vägrenen.
func _build_research_pad() -> void:
	var site := Models.inst("launch_site")
	Models.one(site)
	site.name = "ResearchPad"
	site.position = RESEARCH_PAD
	site.rotation.y = PI / 2
	add_child(site)
	const S = Models.Shapes
	var details := Node3D.new()
	var deck = S._mat(Color("414f63"), 0.0, 0.65, 0.25)
	var ink = S._mat(Color("172536"))
	var steel = S._mat(Color("8ca0af"))
	var yellow = S._mat(Color("ffb637"))
	var lamp = S._mat(Color("86ebff"), 0.75)
	# Den gula kanten lämnas synlig runt metallplattan.
	S._part(details, S._cyl(4.86, 4.86, 0.05, 64), deck, Vector3(0, 0.425, 0))
	S._part(details, S._cyl(2.42, 2.42, 0.02, 48), steel, Vector3(0, 0.46, 0))
	S._part(details, S._cyl(2.28, 2.28, 0.02, 48), ink, Vector3(0, 0.47, 0))
	for i in 24:
		var a := i * TAU / 24
		var pivot := Basis(Vector3.UP, a)
		S._part(details, S._box(0.82, 0.018, 0.12), yellow if i % 3 else lamp, pivot * Vector3(0, 0.46, 4.54), Vector3(0, a, 0))
		if i % 6 != 0:
			S._part(details, S._box(0.08, 0.012, 1.35), ink, pivot * Vector3(0, 0.46, 3.32), Vector3(0, a, 0))
	var path := ROAD_Z - ROAD_HALF_WIDTH - RESEARCH_PAD.z
	S._part(details, S._box(3.2, 0.04, path - 4.5), deck, Vector3(0, 0.02, (4.5 + path) * 0.5))
	for side in [-1, 1]:
		S._stripes(details, yellow, ink, Vector3(1.46 * side, 0.05, 5.05), Vector3(1.46 * side, 0.05, path), 13, 0.02, 0.2)
	for i in 4:
		S._part(details, S._box(2.48, 0.12, 0.34), steel if i % 2 == 0 else deck, Vector3(0, 0.38 - i * 0.095, 5.02 + i * 0.33))
	var base := MeshInstance3D.new()
	base.mesh = Models.one_surface(S.merged(details))
	details.free()
	base.position = RESEARCH_PAD
	add_child(base)

func _build_landmarks() -> void:
	_build_research_pad()
	rocket = Models.inst("rocket")
	Models.one(rocket)
	rocket.position = rocket_home
	add_child(rocket)
	rocket_fx = CPUParticles3D.new()
	rocket_fx.amount = 160
	rocket_fx.lifetime = 2.2
	rocket_fx.direction = Vector3(0, -1, 0)
	rocket_fx.spread = 18
	rocket_fx.initial_velocity_min = 10
	rocket_fx.initial_velocity_max = 16
	rocket_fx.gravity = Vector3(0, 2, 0)
	rocket_fx.scale_amount_min = 3
	rocket_fx.scale_amount_max = 7
	var q := QuadMesh.new()
	q.size = Vector2(0.4, 0.4)
	var qm := StandardMaterial3D.new()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.albedo_texture = GridView.plume()
	qm.vertex_color_use_as_albedo = true
	q.material = qm
	rocket_fx.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.4, 1))
	g.set_color(1, Color(0.85, 0.85, 0.85, 0))
	g.add_point(0.15, Color(1.0, 0.5, 0.2, 0.9))
	rocket_fx.color_ramp = g
	rocket_fx.emitting = false
	rocket_fx.position = Vector3(0, 0.2, 0)
	rocket.add_child(rocket_fx)
	var dish := Models.inst("dish")
	Models.one(dish)
	dish.position = Vector3(63, 0, 30)
	add_child(dish)
	radar_head = dish.find_child("Head", true, false)
	# lastbilen vid lastkajen
	truck = Workshop.model("truck")
	Models.one(truck)
	for axle in ["FrontAxle", "RearAxle"]:
		truck_axles.append(truck.find_child(axle, true, false))
	# Bakgaveln ska nå gummistoppen utan att hjulen skär ner i asfalten.
	truck_home = Vector3(B.DELIVERY.end.x + DOCK_REAR + 0.10, 0.04, ROAD_Z)
	truck.position = truck_home
	truck.rotation.y = -PI / 2 # hytten österut, släpet mot lastkajen
	add_child(truck)

func launch_rocket() -> void:
	if rocket_state.phase != "idle":
		return
	rocket_state = {"phase": "countdown", "t": 0.0}

## Den ankommande bilen kör framåt, lämnar körfältet på vändytan och
## stannar med bakgaveln mot porten. Endast sista raksträckan är backning.
const TURN_X := 60.9
const TURN_RADIUS := 2.6
const INBOUND_TIME := 4.0
const TURN_TIME := 2.2
const SHIFT_TIME := 0.35
const REVERSE_TIME := 2.4

func _dock_pose(pos: Vector3, yaw_to: float, backing := false) -> void:
	var roll := truck.position.distance_to(pos) / DOCK_WHEEL_RADIUS
	for axle in truck_axles:
		axle.rotate_x(roll if backing else -roll)
	truck.position = pos
	truck.rotation.y = yaw_to

static func _turn_point(angle: float) -> Vector2:
	return Vector2(TURN_X - sin(angle) * TURN_RADIUS, ROAD_Z + TURN_RADIUS * (1.0 + cos(angle)))

func _dock_arrival(t: float) -> void:
	if t < INBOUND_TIME:
		var left := INBOUND_TIME - t
		var distance := 3.7 * left + 2.5 * left * left
		var across := 2.0 * TURN_RADIUS + 1.1
		var u := clampf(distance / 14.0, 0.0, 1.0)
		var z := ROAD_Z + 2.0 * TURN_RADIUS - across * smoothstep(0.0, 1.0, u)
		var slope := across * 6.0 * u * (1.0 - u) / 14.0
		_dock_pose(Vector3(TURN_X + distance, truck_home.y, z), PI / 2 + atan(slope))
	elif t < INBOUND_TIME + TURN_TIME:
		var u := (t - INBOUND_TIME) / TURN_TIME
		var angle := PI * (u + u * u * (1.0 - u))
		var point := _turn_point(angle)
		_dock_pose(Vector3(point.x, truck_home.y, point.y), PI / 2 - angle)
	else:
		var k := smoothstep(0.0, REVERSE_TIME, t - INBOUND_TIME - TURN_TIME - SHIFT_TIME)
		_dock_pose(Vector3(lerpf(TURN_X, truck_home.x, k), truck_home.y, ROAD_Z), -PI / 2, true)

func _animate_landmarks(dt: float) -> void:
	if s.expedition_open() and not s.loaded():
		if lander == null:
			lander = Lander.new()
			lander.position = Lander.SITE
			add_child(lander)
		lander.visible = true
		lander.sync(s)
	elif lander != null:
		lander.visible = false
	if radar_head:
		radar_head.rotate_object_local(Vector3.UP, dt * 0.15)
	# raketen: nedräkning, uppskjutning, ny raket rullas fram
	var rs: Dictionary = rocket_state
	rs.t += dt
	match rs.phase:
		"countdown":
			rocket_fx.emitting = rs.t > 1.2
			rocket.position = rocket_home + Vector3(randf_range(-0.03, 0.03), 0, randf_range(-0.03, 0.03))
			if rs.t > 2.5:
				rocket_state = {"phase": "flight", "t": 0.0}
				audio.play_at("launch", rocket.position, 2.0)
		"flight":
			rocket.position = rocket_home + Vector3(rs.t * rs.t * 0.6, rs.t * rs.t * 5.0, 0)
			rocket.rotation.z = -min(0.35, rs.t * 0.03)
			if rs.t > 9.0:
				rocket_fx.emitting = false
				rocket.visible = false
				rocket_state = {"phase": "away", "t": 0.0}
		"away":
			if rs.t > 12.0:
				rocket.position = rocket_home
				rocket.rotation = Vector3.ZERO
				rocket.visible = true
				rocket_state = {"phase": "idle", "t": 0.0}
	# lastbilen kör iväg med var tjugonde leverans och kommer tillbaka
	# lastkajen letas upp bara när världen har ändrats: att gå igenom alla byggnader varje bild kostar i en stor fabrik
	var dkey := "%d:%d" % [s.get_instance_id(), s.world.rev]
	if dkey != dock_key:
		dock_key = dkey
		dock_ent = null
		for e in s.world.entities:
			if e.kind == "sink" and e.role == "store":
				dock_ent = e
	var dock = dock_ent
	var total := 0
	if dock != null:
		for k in dock.counts:
			total += dock.counts[k]
	var ts: Dictionary = truck_state
	ts.t += dt
	match ts.phase:
		"parked":
			if total - ts.count >= 20:
				ts.count = total
				ts.phase = "leaving"
				ts.t = 0.0
				audio.play_at("truck", truck.position, -2.0)
		"leaving":
			var distance: float = ts.t * ts.t * 2.5
			var u := clampf(distance / 10.0, 0.0, 1.0)
			var pos := truck_home + Vector3(distance, 0, 1.1 * smoothstep(0.0, 1.0, u))
			_dock_pose(pos, -PI / 2 - atan(0.66 * u * (1.0 - u)))
			if distance >= 60.0:
				ts.phase = "away"
				ts.t = 0.0
				truck.visible = false
		"away":
			if ts.t > 1.0:
				ts.phase = "arriving"
				ts.t = 0.0
				_dock_arrival(0.0)
				truck.visible = true
		"arriving":
			_dock_arrival(ts.t)
			if ts.t >= INBOUND_TIME + TURN_TIME + SHIFT_TIME + REVERSE_TIME:
				ts.phase = "parked"
				ts.t = 0.0

# ---------- bänkens bord ----------

func _rebuild_bench_table() -> void:
	var fr: Vector2i = s.bench.frame
	var key := str(fr)
	if key != bench_key:
		bench_key = key
		if bench_table:
			bench_table.queue_free()
		bench_table = Node3D.new()
		bench_root.add_child(bench_table)
		var board := MeshInstance3D.new()
		board.mesh = Models.Shapes.bench_board(fr)
		bench_table.add_child(board)
		Models.Shapes._part(board, GridView.FactoryCase.bench_rim(fr), null, Vector3.ZERO)
		var half := Vector2(fr) / 2.0
		worktop.position = Vector3(half.x, -0.42, half.y)
		worktop.material_override.set_shader_parameter("board_half", half + Vector2(1.39, 1.39))
		for side in [-1, 1]:
			var kit := Models.Shapes.fitting("plan_sheet" if side < 0 else "square")
			kit.mesh = Models.one_surface(kit.mesh)
			kit.position = Vector3(-4.75 if side < 0 else fr.x + 2.95, -0.42, fr.y * (0.72 if side < 0 else 0.41))
			kit.rotation.y = -0.16 if side < 0 else 0.13
			bench_table.add_child(kit)
		_hint_root = null
		_hint_rev = -1
	var rev: int = s.bench.grid.rev if motor_hints else -1
	if _hint_rev == rev:
		return
	_hint_rev = rev
	if _hint_root:
		_hint_root.queue_free()
		_hint_root = null
	if motor_hints:
		_hint_root = Node3D.new()
		bench_table.add_child(_hint_root)
		Hud.EngineeringPanel.draw_hints(_hint_root, s.bench.grid)

## Röda blinkande plattor under portar som skulle hamna på samma ruta på lådan.
var clash_root: Node3D = null
var clash_key := ""
var clash_mat: StandardMaterial3D = null

func _update_port_clash() -> void:
	var bad: Array = s.clashing_ports()
	var key := str(bad.map(func(p): return Grid.port_id(p))) + str(s.bench.frame)
	if key != clash_key:
		clash_key = key
		if clash_root != null:
			clash_root.queue_free()
		clash_root = Node3D.new()
		bench_root.add_child(clash_root)
		if clash_mat == null:
			clash_mat = StandardMaterial3D.new()
			clash_mat.albedo_color = Color(1.0, 0.25, 0.2, 0.5)
			clash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			clash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			clash_mat.emission_enabled = true
			clash_mat.emission = Color("ff4a3a")
		for p in bad:
			var cell: Vector2i = Grid.bench_port_cell(p, s.bench.frame)
			var c := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(1.04, 1.0, 1.04) # en röd låda runt hela porten, så att den syns över modellen
			c.mesh = cb
			c.material_override = clash_mat
			c.position = Vector3(cell.x + 0.5, 0.5, cell.y + 0.5)
			clash_root.add_child(c)
	if clash_mat != null and not bad.is_empty():
		clash_mat.emission_energy_multiplier = 0.6 + 1.6 * absf(sin(Time.get_ticks_msec() / 260.0))

# Den fasta verkstaden och portarna sitter i GridView. Bara vid projektbyte
# byts modellen på vridbordet. Mätaren skalas utan att bygga om geometrin.
var workshop_turntable: Node3D
var workshop_meter: MeshInstance3D
var workshop_sign: Label3D
var workshop_status := -1
var workshop_last_tick := -1

func _show_invention(r) -> void:
	var p := Grid.storage_center(s.workbench())
	var at := Vector3(p.x, 0, p.y)
	workshop_sign = world_view._label(B.t("Invention workshop (F)"), at + Vector3(0, 2.67, -1.42), 40)
	wb_markers.add_child(workshop_sign)
	workshop_status = -1
	workshop_last_tick = -1
	workshop_turntable = Node3D.new()
	workshop_turntable.position = at + Vector3.UP * 1.505
	wb_markers.add_child(workshop_turntable)
	# När inget projekt pågår står en modell av den första containern kvar.
	var model: Node3D = Models.icons.workshop_model(r.icon if r != null else "tool:copy")
	workshop_turntable.add_child(model)
	var box := AABB()
	var first := true
	var local := workshop_turntable.global_transform.affine_inverse()
	for part in model.find_children("*", "MeshInstance3D", true, false):
		var bounds: AABB = local * part.global_transform * part.get_aabb()
		box = bounds if first else box.merge(bounds)
		first = false
	var k := minf(1.25 / maxf(box.size.y, 0.01), 1.8 / maxf(Vector2(box.size.x, box.size.z).length(), 0.01))
	model.scale *= k
	model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
	workshop_turntable.rotation.y = 0.6
	const S = Models.Shapes
	workshop_meter = S._part(wb_markers, S._box(2.42, 0.024, 0.17), S._mat(Color("44e9ae"), 0.55), at + Vector3(0, 1.34, 1.56))
	workshop_meter.visible = false

func _update_invention() -> void:
	var key: String = "workshop/" + s.research_active
	if wb_key != key:
		wb_key = key
		for c in wb_markers.get_children():
			c.queue_free()
		_show_invention(B.research_def(s.research_active))
	if s.research_active.is_empty() or focus.distance_squared_to(workshop_turntable.position) > 85.0 * 85.0:
		return
	workshop_turntable.rotation.y = fmod((s.tick_n + anim_frac) * 0.7 / B.TPS, TAU)
	if workshop_last_tick == s.tick_n and not paused:
		return
	workshop_last_tick = s.tick_n
	var r = B.research_def(s.research_active)
	if r == null:
		return
	var missing: bool = s.workshop_needs_parts()
	var progress: float = s.research_progress()
	var status := int(progress * 100) * 2 + int(missing)
	if status == workshop_status:
		return
	workshop_status = status
	workshop_meter.visible = progress > 0
	workshop_meter.scale.x = maxf(progress, 0.001)
	workshop_meter.position.x = workshop_turntable.position.x - (1.0 - progress) * 1.21
	workshop_sign.text = B.t("Invention workshop (F)") + "\n" + B.t(r.name) + "  ·  %d %%" % int(progress * 100)
	workshop_sign.modulate = Color("ffcd81") if missing else Color("94ffde")

## Markeringar för bänkens luckor på arbetsbänken i världen (bänkfasen).
func _rebuild_wb_markers() -> void:
	if s.research_open():
		_update_invention()
		return
	var key := "%s:%s:%s:%d" % [s.phase, str(s.bench.ports), str(s.bench.frame), s.item_stamp()]
	if key == wb_key:
		return
	wb_key = key
	for c in wb_markers.get_children():
		c.queue_free()
	if s.phase != "bench":
		return
	for p in s.workbench_ports():
		if p.dir != "in" or not s.item_catalog().has(p.item):
			continue
		var out := Vector3(DX[p.outward], 0, DY[p.outward])
		var c := Vector3(p.ax + 0.5, 0, p.ay + 0.5)
		var gate := Models.Shapes.cargo_gate(p.item, false)
		gate.position = c + out * 0.5
		gate.rotation.y = GridView.rot_y(p.outward)
		gate.mesh = Models.one_surface(gate.mesh)
		wb_markers.add_child(gate)
		var l := Label3D.new()
		l.text = B.t("%s in") % B.item_name(p.item)
		l.font_size = 36
		l.fixed_size = true
		l.pixel_size = 0.00041
		l.outline_size = 12
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = c + out * 1.92 + Vector3(0, 0.82, 0)
		wb_markers.add_child(l)

## Numrerade markeringar i världen för en sysslas steg: en platta och en skylt per plats,
## så att panelen kan säga VILKET lager och VILKEN odlingsbädd som menas.
func show_chore_markers(steps: Array) -> void:
	var key := str(steps) + "|" + view + "|" + chore_labels
	if key == chore_markers_key:
		return
	chore_markers_key = key
	for c in chore_markers.get_children():
		c.queue_free()
	if view == "bench" or chore_labels == "av":
		return
	var per_tile := {}
	for i in steps.size():
		var st: Dictionary = steps[i]
		var c2: Vector2i = st.c
		var pos := Vector3(c2.x + 0.5, 0, c2.y + 0.5)
		var tile := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.95, 0.06, 0.95)
		tile.mesh = bm
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(1.0, 0.82, 0.3, 0.24)
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.no_depth_test = false
		tm.render_priority = 4
		tile.material_override = tm
		tile.position = pos + Vector3(0, 0.06, 0)
		chore_markers.add_child(tile)
		var l := Label3D.new()
		l.text = "%d · %s" % [i + 1, s.step_text(st)] if chore_labels == "text" else str(i + 1)
		l.font_size = 40
		l.fixed_size = true # lika stor på skärmen oavsett zoom
		l.pixel_size = 0.00045
		l.outline_size = 14
		l.modulate = Color(1.0, 0.85, 0.3)
		l.outline_modulate = Color(0.05, 0.06, 0.08)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.render_priority = 7
		l.outline_render_priority = 6
		# skyltar på samma ruta staplas på höjden så att de inte täcker varandra
		var nth: int = per_tile.get(c2, 0)
		per_tile[c2] = nth + 1
		l.offset = Vector2(0, nth * 56)
		l.position = pos + Vector3(0, 1.4, 0)
		chore_markers.add_child(l)

func hide_chore_markers() -> void:
	show_chore_markers([])

# ---------- gubben ----------

var pick: Node3D
var cutter: Node3D
var beam: MeshInstance3D
var beam_light: OmniLight3D
var beam_sparks: CPUParticles3D
var beam_blend := 0.0 # 0 = hacka (nära), 1 = malmskärare (på avstånd)
var pack_base := Vector3.ZERO
var pack_kick := 0.0 # ryggsäcken rycker till när en malmbit landar
var load_item := ""
var chunks := [] # malmbitar på väg till ryggsäcken
var rock_hits := {} # ruta -> tid sedan slaget, för stenens skakning
const PICK_RANGE := 1.9
var anim_frac := 0.0
var anim_t := 0.0
var move_blend := 0.0
var mine_blend := 0.0
var gesture := 0.0 # byggrörelse: 1 -> 0
var look_yaw := 0.0
var look_target := 0.0
var next_look := 0.0
var turn_lean := 0.0
var last_step_i := 0

## Samma varma arbetsljus som pannlampan. Ett kort sken för en lärling,
## en mjuk ljuskägla för fordon. Inga extra skuggkartor.
func crew_lamp(parent: Node3D, front := 0.0) -> void:
	var light: Light3D
	if front > 0.0:
		var beam := SpotLight3D.new()
		beam.spot_range = 7.5 if front < 2.0 else 10.0
		beam.spot_angle = 33.0
		beam.spot_angle_attenuation = 0.85
		beam.rotation_degrees.x = -17.0
		beam.position = Vector3(0, 0.77, -front)
		light = beam
	else:
		var pool := OmniLight3D.new()
		pool.omni_range = 2.95
		pool.position = Vector3(0, 1.89, -0.46)
		light = pool
	light.light_color = Color("ffdfa6")
	light.light_specular = 0.14
	light.distance_fade_enabled = true
	light.distance_fade_begin = 32.0
	light.distance_fade_length = 20.0
	light.visible = false
	parent.add_child(light)
	var pair := [light, 5.6 if front > 0.0 else 0.87]
	night_lights.append(pair)
	light.tree_exiting.connect(func(): night_lights.erase(pair), CONNECT_ONE_SHOT)

func _setup_player() -> void:
	player_node = Models.inst("player")
	# pannlampan: ett litet sken runt gubben på natten
	var head_lamp := OmniLight3D.new()
	head_lamp.position = Vector3(0, 1.7, 0)
	head_lamp.omni_range = 8.0
	head_lamp.light_color = Color("ffe6c0")
	head_lamp.light_energy = 0.0
	head_lamp.visible = false
	player_node.add_child(head_lamp)
	night_lights.append([head_lamp, 1.5])
	add_child(player_node)
	for nm in ["Hips", "Torso", "LegL", "LegR", "ShinL", "ShinR", "ArmL", "ArmR", "ForeL", "ForeR", "Head", "Pack", "PackLoad", "Antenna"]:
		player_parts[nm] = player_node.find_child(nm, true, false)
	if player_parts.Pack:
		pack_base = player_parts.Pack.position
	# hacka (nära malmen) och malmskärare (på avstånd) i höger hand; de syns bara när han bryter
	var hand: Node3D = player_parts.ForeR if player_parts.ForeR else player_parts.ArmR
	if hand:
		var grip := Vector3(0, -0.24, 0) if player_parts.ForeR else Vector3(0, -0.47, 0)
		pick = Models.inst("pickaxe")
		pick.position = grip
		pick.visible = false
		hand.add_child(pick)
		cutter = Models.inst("cutter")
		cutter.position = grip
		cutter.visible = false
		hand.add_child(cutter)
	# skärarens stråle, glöd och gnistor vid träffen
	var bm := CylinderMesh.new()
	bm.top_radius = 0.028
	bm.bottom_radius = 0.028
	bm.height = 1.0
	bm.radial_segments = 8
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(1.0, 0.72, 0.3)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.6, 0.2)
	bmat.emission_energy_multiplier = 5.0
	bm.material = bmat
	beam = MeshInstance3D.new()
	beam.mesh = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visible = false
	add_child(beam)
	beam_light = OmniLight3D.new()
	beam_light.light_color = Color(1.0, 0.65, 0.3)
	beam_light.omni_range = 3.0
	beam_light.light_energy = 0.0
	add_child(beam_light)
	beam_sparks = CPUParticles3D.new()
	beam_sparks.amount = 22
	beam_sparks.lifetime = 0.4
	beam_sparks.direction = Vector3(0, 1, 0)
	beam_sparks.spread = 75
	beam_sparks.initial_velocity_min = 1.5
	beam_sparks.initial_velocity_max = 4.5
	beam_sparks.gravity = Vector3(0, -9, 0)
	var sq := BoxMesh.new()
	sq.size = Vector3(0.035, 0.035, 0.035)
	sq.material = bmat
	beam_sparks.mesh = sq
	beam_sparks.emitting = false
	add_child(beam_sparks)
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(0, 1.3, -0.25)
	lamp.rotation_degrees = Vector3(-25, 0, 0)
	lamp.spot_range = 7.0
	lamp.spot_angle = 28
	lamp.light_energy = 1.4
	lamp.light_color = Color("fff2c0")
	player_node.add_child(lamp)

func _player_pos() -> Vector3:
	return Vector3(s.player.x, 0, s.player.y)

static func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)

static func _ease_in(x: float) -> float:
	return pow(clampf(x, 0.0, 1.0), 2.2)

func _rx(nm: String, v: float) -> void:
	if player_parts.get(nm):
		player_parts[nm].rotation.x = v

func _bed_box(size: Vector3, pos: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.8
	mi.material_override = m
	mi.position = pos
	return mi

const HITCH := B.HITCH
const TRAILER_L := B.TRAILER_L
const TRAILER_MAX := B.TRAILER_MAX
var trailer_axle := Vector2.INF

## Släpet hänger i dragkroken och följer efter: det viker sig i svängarna och åt fel håll när bilen backar.
func _update_trailer_pose() -> void:
	if truck_bed == null or not truck_bed.visible:
		return
	trailer_axle = _place_trailer(truck_bed, car_node, trailer_axle)
	s.car["axle"] = trailer_axle

## Samma släprörelse för egna och andra förares bilar. Dragkroken
## följer den utjämnade bilpositionen även mellan nätuppdateringarna.
func _place_trailer(trailer: Node3D, vehicle: Node3D, axle: Vector2) -> Vector2:
	var bz: Vector3 = vehicle.global_transform.basis.z
	var back := Vector2(bz.x, bz.z).normalized()
	var hp: Vector3 = vehicle.global_transform * Vector3(0, 0, HITCH)
	var h := Vector2(hp.x, hp.z)
	if axle == Vector2.INF or axle.distance_to(h) > TRAILER_L + 2.0:
		axle = h + back.rotated(deg_to_rad(float(args.get("slap", 0)))) * TRAILER_L
	var d := Grid.trailer_dir(h, axle, back, TRAILER_MAX)
	trailer.global_position = Vector3(h.x, 0, h.y)
	trailer.global_rotation = Vector3(0, atan2(d.x, d.y), 0)
	var next := h + d * TRAILER_L
	var roll := (next - axle).dot(d)
	if absf(roll) > 0.00001:
		trailer.get_node("Axle").rotate_x(roll / TRAILER_RADIUS)
	return next

## Halkskydd, spännen, reflexer och bakljus bakas ihop med underredet.
func _finish_trailer(bed: Node3D) -> void:
	var steel := Color("778a9a")
	var deck := Color("384657")
	var dark := Color("182130")
	var yellow := Color("ffc24a")
	for i in B.TRUCK_SLOTS:
		var x := 0.4 * (2 * (i % 2) - 1)
		var z := -0.82 + 0.55 * (i / 2)
		bed.add_child(_bed_box(Vector3(0.75, 0.025, 0.503), Vector3(x, 0.631, z), deck))
		for j in 4:
			bed.add_child(_bed_box(Vector3(0.54, 0.018, 0.038), Vector3(x, 0.649, z + (j-1.5)*0.111), dark))
	for side in [-1, 1]:
		bed.add_child(_bed_box(Vector3(0.13, 0.062, 2.32), Vector3(side * 0.849, 0.912, 0), steel))
		bed.add_child(_bed_box(Vector3(0.25, 0.117, 0.06), Vector3(side * 0.61, 0.774, 1.21), Color("ff3825")))
		bed.add_child(_bed_box(Vector3(0.12, 0.127, 0.06), Vector3(side * 0.393, 0.774, 1.21), yellow))
		for k in 5:
			bed.add_child(_bed_box(Vector3(0.187, 0.32, 0.095), Vector3(side * 0.854, 0.802, -1.08 + k*0.54), dark))
			bed.add_child(_bed_box(Vector3(0.11, 0.022, 0.078), Vector3(side * 0.854, 0.969, -1.08 + k*0.54), yellow))
	for i in 16:
		bed.add_child(_bed_box(Vector3(0.1, 0.04, 0.11), Vector3(-0.75 + i*0.1, 0.92, 1.146), dark if i % 2 else yellow))
	var mesh := MeshInstance3D.new()
	mesh.mesh = Models.one_surface(Models.Shapes.merged(bed))
	for part in bed.get_children():
		part.free()
	bed.add_child(mesh)

const TRAILER_RADIUS := 0.34

## Båda hjulen sitter i ett gemensamt nät med centrum på den simulerade axeln.
static func _trailer_wheels() -> MeshInstance3D:
	const S = Models.Shapes
	var parts := Node3D.new()
	var rubber := S._mat(Color("1c1f24"))
	var steel := S._mat(Color("8da1b3"), 0, 0.41, 0.4)
	var amber := S._mat(Color("f29423"))
	var across := Vector3(0, 0, PI / 2)
	S._part(parts, S._cyl(0.07, 0.07, 1.86, 8), rubber, Vector3.ZERO, across)
	for side in [-1.0, 1.0]:
		S._part(parts, S._cyl(TRAILER_RADIUS, TRAILER_RADIUS, 0.26, 18), rubber, Vector3(side * 0.918, 0, 0), across)
		S._part(parts, S._cyl(0.21, 0.21, 0.049, 14), steel, Vector3(side * 1.045, 0, 0), across)
		S._part(parts, S._cyl(0.088, 0.088, 0.056, 10), amber, Vector3(side * 1.075, 0, 0), across)
		S._bolts(parts, rubber, Vector3(side * 1.072, 0, 0), 0.151, 6, 0.04, 0)
	var wheels := MeshInstance3D.new()
	wheels.name = "Axle"
	wheels.mesh = Models.one_surface(S.merged(parts))
	wheels.position = Vector3(0, TRAILER_RADIUS, TRAILER_L)
	parts.free()
	return wheels

## Parkeringen och det rörliga ekipaget delar samma underrede.
func _new_trailer() -> Node3D:
	if _trailer_template != null:
		return _trailer_template.duplicate()
	var trailer := Node3D.new()
	var bed := Node3D.new() # allt på släpet ligger bakom dragkroken, som är släpets nollpunkt
	bed.position = Vector3(0, 0, TRAILER_L - 0.25)
	trailer.add_child(bed)
	var steel := Color("4a5562")
	bed.add_child(_bed_box(Vector3(1.7, 0.14, 2.3), Vector3(0, 0.55, 0), Color("c9701f")))
	trailer.add_child(_trailer_wheels())
	var hitch_z := -bed.position.z
	bed.add_child(_bed_box(Vector3(0.16, 0.12, 0.85), Vector3(0, 0.5, hitch_z + 0.4), steel))
	bed.add_child(_bed_box(Vector3(0.22, 0.2, 0.22), Vector3(0, 0.5, hitch_z), steel))
	for sx in [-0.85, 0.85]:
		bed.add_child(_bed_box(Vector3(0.08, 0.3, 2.3), Vector3(sx, 0.75, 0), steel))
		bed.add_child(_bed_box(Vector3(0.27, 0.065, 0.86), Vector3(sx * 1.1, 0.747, 0.25), steel))
		var brace := _bed_box(Vector3(0.072, 0.085, 0.98), Vector3(sx * 0.34, 0.5, hitch_z + 0.528), steel)
		brace.rotation.y = signf(sx) * 0.632
		bed.add_child(brace)
	bed.add_child(_bed_box(Vector3(1.7, 0.3, 0.08), Vector3(0, 0.75, 1.15), steel))
	_finish_trailer(bed)
	var crates := Node3D.new()
	crates.name = "Crates"
	bed.add_child(crates)
	_trailer_template = trailer
	return trailer.duplicate()

func _update_truck_bed() -> void:
	var b = s.bed()
	if b == null or Game.is_box(b):
		if truck_bed:
			truck_bed.visible = false
		return
	if truck_bed == null:
		truck_bed = _new_trailer()
		add_child(truck_bed)
	truck_bed.visible = true
	var key: int = hash(b.inv)
	if key == truck_bed_key:
		return
	truck_bed_key = key
	_set_crates(truck_bed, b)

func _set_crates(trailer: Node3D, b: Dictionary) -> void:
	var cr: Node3D = trailer.find_child("Crates", true, false)
	for c in cr.get_children():
		c.queue_free()
	var stacks: Array = Grid.inv_stacks(b)
	for i in mini(stacks.size(), B.TRUCK_SLOTS):
		var hgt: float = 0.22 + 0.4 * float(stacks[i][1]) / B.STACK
		var px: float = -0.4 + 0.8 * (i % 2)
		var pz: float = -0.82 + 0.55 * (i / 2)
		cr.add_child(_bed_box(Vector3(0.66, hgt, 0.46), Vector3(px, 0.65 + hgt / 2.0, pz), B.item_color(stacks[i][0])))
		cr.add_child(_bed_box(Vector3(0.69, 0.03, 0.48), Vector3(px, 0.65 + hgt, pz), Color("283545")))
		var cargo := MeshInstance3D.new()
		cargo.mesh = Models.one_surface(Models.cargo_mesh("item_" + str(stacks[i][0])))
		cargo.position = Vector3(px, 0.667 + hgt, pz)
		cr.add_child(cargo)

func clear_parking(nodes: Dictionary) -> void:
	for node in nodes.values():
		node.visible = false
		node.queue_free()
	nodes.clear()

static func vehicle_model(cargo) -> Node3D:
	return BoxTruck.build() if Game.is_box(cargo) else Workshop.model("car")

## En stillastående bil kräver ingen animering. Uppdatera bara vid byte,
## köp och återanslutning. Den aktiva bilens modell återanvänds.
func update_parking(nodes: Dictionary, fleet: Array, current: int, owner) -> void:
	if nodes.has(current):
		nodes[current].visible = false
	for i in fleet.size():
		var no := i + 1
		if no == current:
			continue
		var parked: Dictionary = fleet[i]
		var cargo = s.beds.get(Game.bed_key(owner, no))
		var n: Node3D = nodes.get(no)
		if cargo != null and cargo.has("driver_id"):
			if n != null:
				n.hide()
			continue
		if n != null and n.has_meta("box_truck") != Game.is_box(cargo):
			n.hide()
			n.queue_free()
			n = null
		if n == null:
			n = vehicle_model(cargo)
			var driver := n.find_child("Driver", true, false)
			if driver:
				driver.visible = false
			add_child(n)
			nodes[no] = n
			var plate := Label3D.new()
			plate.text = str(no) if is_same(owner, s.garage) else "%s · %d" % [str(owner) if owner is String else net.host_name, no]
			plate.font_size = 44
			plate.outline_size = 14
			plate.pixel_size = 0.008
			plate.modulate = Color("ffcb73")
			plate.position.y = 3.38 if Game.is_box(cargo) else 2.2
			plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			plate.visibility_range_end = 48.0
			n.add_child(plate)
		n.visible = true
		n.position = Vector3(parked.x, 0, parked.y)
		n.rotation.y = parked.dir
		var trailer := _attached_bed(n, cargo)
		if cargo != null:
			FieldRig.sync(n if Game.is_box(cargo) else trailer, s, Game.bed_key(owner, no), Game.is_box(cargo))
		if trailer == null:
			continue
		trailer.position = Vector3(0, 0, HITCH)
		trailer.rotation.y = 0.0
		if parked.has("axle"):
			var h := Vector2(trailer.global_position.x, trailer.global_position.z)
			var d: Vector2 = parked.axle - h
			trailer.rotation.y = atan2(d.x, d.y) - parked.dir

func _attached_bed(n: Node3D, cargo) -> Node3D:
	var trailer: Node3D = n.get_node_or_null("Trailer")
	if cargo == null or Game.is_box(cargo):
		if trailer:
			trailer.visible = false
		return null
	if trailer == null:
		trailer = _new_trailer()
		trailer.name = "Trailer"
		n.add_child(trailer)
	trailer.visible = true
	var key := hash(cargo.inv)
	if trailer.get_meta("cargo_key", -1) != key:
		trailer.set_meta("cargo_key", key)
		_set_crates(trailer, cargo)
	return trailer

func update_remote_trailer(r: Dictionary) -> void:
	var cargo = s.beds.get(r.bed_key)
	var trailer := _attached_bed(r.car_node, cargo)
	if cargo != null:
		FieldRig.sync(r.car_node if Game.is_box(cargo) else trailer, s, r.bed_key, Game.is_box(cargo))
	if trailer != null:
		r.axle = _place_trailer(trailer, r.car_node, r.axle)

## Bilen: står där gubben lämnade den, eller följer gubben när han kör. Hjulen snurrar med farten,
## framhjulen styr mot körriktningen, karossen gungar och det dammar om bakhjulen på gräs.
func _update_car(dt: float) -> void:
	if s.car == null:
		if car_node:
			car_node.visible = false
		if truck_bed:
			truck_bed.visible = false
		player_node.visible = true
		return
	var box := Game.is_box(s.bed())
	if car_node != null and car_node.has_meta("box_truck") != box:
		night_lights = night_lights.filter(func(pair): return is_instance_valid(pair[0]) and pair[0].get_parent() != car_node)
		car_node.hide()
		car_node.queue_free()
		car_node = null
		car_lights.clear()
		_active_vehicle = 0
	if car_node == null:
		car_node = vehicle_model(s.bed())
		add_child(car_node)
		# strålkastare som tänds på natten
		var beam := SpotLight3D.new()
		beam.position = Vector3(0, 0.95, -2.91) if box else Vector3(0, 0.9, -1.1)
		beam.rotation_degrees = Vector3(-12, 0, 0)
		beam.spot_range = 26.0
		beam.spot_angle = 34.0
		beam.light_color = Color("fff2d0")
		beam.light_energy = 0.0
		beam.visible = false
		car_node.add_child(beam)
		night_lights.append([beam, 7.0])
		for nm in ["Body", "Driver", "SteerL", "SteerR"] + BoxTruck.WHEELS:
			car_parts[nm] = car_node.find_child(nm, true, false)
		car_body_base = car_parts.Body.position
		car_facing = s.car.dir
		car_last = Vector3(s.car.x, 0, s.car.y)
		car_hint = world_view._label(B.t("G: get in"), Vector3(0, 3.48 if box else 2.3, 0), 40)
		car_hint.no_depth_test = true
		car_node.add_child(car_hint)
		for sx in [-0.4, 0.4]:
			var sl := SpotLight3D.new()
			sl.position = Vector3(sx * 1.94, 0.73, -2.9) if box else Vector3(sx, 0.66, -1.35)
			sl.rotation_degrees = Vector3(-8, 0, 0)
			sl.spot_range = 14.0
			sl.spot_angle = 32.0
			sl.light_energy = 2.2
			sl.light_color = Color("fff0d0")
			car_node.add_child(sl)
			car_lights.append(sl)
	var moved_station := not is_same(_station_bed, s.fieldwork.get("bed"))
	if _active_vehicle != s.car_no or _fleet_size != s.cars.size() or moved_station:
		_active_vehicle = s.car_no
		_fleet_size = s.cars.size()
		car_last = Vector3(s.car.x, 0, s.car.y)
		trailer_axle = s.car.get("axle", Vector2.INF)
		update_parking(parking, s.cars, s.car_no, s.garage)
		car_hint.text = (s.vehicle_name(s.car_no) + "  ·  " if _fleet_size > 1 or box else "") + B.t("G: get in")
	car_node.visible = s.auto_truck(s.car_no) == null
	_update_truck_bed()
	if moved_station or _station_bed != null:
		_station_bed = s.fieldwork.get("bed")
		FieldRig.sync(car_node if box else truck_bed, s, Game.bed_key(s.garage, s.car_no), box)
	if not car_node.visible:
		player_node.visible = true
		return
	var pos := Vector3(s.car.x, 0, s.car.y)
	car_node.position = pos
	var steer: float = s.car.get("steer", 0.0) * B.CAR_STEER_MAX
	var cv: float = s.car.get("v", 0.0) if s.in_car else 0.0
	var moved := (pos - car_last).length() * (-1.0 if cv < 0.0 else 1.0) # backar den snurrar hjulen bakåt
	car_last = pos
	car_facing = s.car.dir
	car_node.rotation.y = car_facing
	_update_trailer_pose()
	var top: float = B.BOX_SPEED if box else float(s.fx("car_speed", B.CAR_SPEED))
	var frac := clampf(absf(moved) / maxf(dt, 0.001) / top, 0.0, 1.0)
	for nm in BoxTruck.WHEELS:
		var w: Node3D = car_parts[nm]
		if w and box:
			w.rotate_object_local(Vector3.RIGHT, moved / BoxTruck.RADIUS * (1.0 if nm.ends_with("L") else -1.0))
		elif w:
			w.rotate_object_local(Vector3.UP, -moved / 0.3)
	for nm in ["SteerL", "SteerR"]:
		var st: Node3D = car_parts[nm]
		if st:
			st.rotation.y = lerp_angle(st.rotation.y, steer, min(1.0, dt * 10.0))
	var body: Node3D = car_parts.Body
	if body:
		body.position = car_body_base + Vector3(0, 0.014 * sin(anim_t * 19.0) * frac + 0.006 * sin(anim_t * 31.0) * frac, 0)
		body.rotation.z = lerp(body.rotation.z, -steer * 0.09 * frac, min(1.0, dt * 8.0))
		body.rotation.x = lerp(body.rotation.x, 0.02 * frac, min(1.0, dt * 4.0))
	if car_parts.Driver:
		car_parts.Driver.visible = s.in_car
	for sl in car_lights:
		sl.visible = s.in_car
	car_hint.visible = not s.in_car and s.near_car() and view == "floor"
	player_node.visible = not s.in_car
	car_dust_t -= dt
	if frac > 0.3 and car_dust_t <= 0.0 and not B.GARAGE.has_point(Vector2i(floori(s.car.x), floori(s.car.y))):
		car_dust_t = 0.07
		for sx in [-0.66, 0.66]:
			var off := Vector3(sx, 0.08, 2.04 if box else 0.95).rotated(Vector3.UP, car_facing)
			_spawn_particles(pos + off, Color(0.6, 0.54, 0.42), 3)

## Gubbens rörelser: gång med knän och armbågar, viktförskjutning, andning, blickar, hackslag i takt
## med brytningen och en byggrörelse. Allt blandas mjukt mellan lägena.
func _update_player(dt: float, dir: Vector2, walked: float) -> void:
	player_node.position = _player_pos()
	var walking := walked > 0.0 and dir != Vector2.ZERO and view == "floor"
	var mining_now: bool = s.mining != null and not walking
	anim_t += dt
	move_blend = move_toward(move_blend, 1.0 if walking else 0.0, dt * speed * 6.0)
	mine_blend = move_toward(mine_blend, 1.0 if mining_now else 0.0, dt * 7.0)
	gesture = maxf(0.0, gesture - dt * 2.8)
	var old_facing := facing
	if walking:
		facing = lerp_angle(facing, atan2(-dir.x, -dir.y), minf(1.0, dt * speed * 12.0))
		# Samma steglängd vid snabbspolning och när vi glider längs en vägg.
		walk_phase += walked * 10.5 / B.PLAYER_SPEED
		var si := floori(walk_phase / PI)
		if si != last_step_i:
			last_step_i = si
			var cell := Vector2i(floori(s.player.x), floori(s.player.y))
			var concrete := B.GARAGE.has_point(cell)
			audio.play("step_concrete" if concrete else "step_grass", -14.0)
			if not concrete:
				var side := 0.12 if si % 2 == 0 else -0.12
				var off := Vector3(side, 0, 0).rotated(Vector3.UP, facing)
				_spawn_particles(player_node.position + off + Vector3(0, 0.05, 0), Color(0.55, 0.5, 0.38), 4)
	elif s.mining != null:
		var c: Vector2i = s.mining.cell
		var d: Vector2 = Vector2(c.x + 0.5, c.y + 0.5) - s.player
		facing = lerp_angle(facing, atan2(-d.x, -d.y), min(1.0, dt * 12.0))
	player_node.rotation.y = facing
	var turn := wrapf(facing - old_facing, -PI, PI) / maxf(dt, 0.001)
	turn_lean = lerp(turn_lean, clampf(turn * 0.035, -0.22, 0.22) * move_blend, min(1.0, dt * 8.0))

	var w := move_blend
	var m := mine_blend
	var idle := (1.0 - w) * (1.0 - m)
	var sn := sin(walk_phase)
	var cs := cos(walk_phase)
	var br := sin(anim_t * 2.1) # andning
	var sway := sin(anim_t * 0.7) # viktförskjutning när han står still

	# blickar när han står still
	if anim_t > next_look:
		next_look = anim_t + randf_range(1.6, 4.2)
		look_target = randf_range(-0.7, 0.7) if randf() < 0.65 else 0.0
	look_yaw = lerp(look_yaw, look_target * idle, min(1.0, dt * 3.5))

	# hackslaget följer brytningens takt: lyft långsamt, slå snabbt, träff när malmen lossnar
	var mt := 0.0
	if s.mining != null:
		mt = clampf((float(s.mining.prog) + anim_frac) / float(s.mine_ticks()), 0.0, 1.0)
	var lift := _ease_out(mt / 0.62) if mt < 0.62 else 1.0 - _ease_in((mt - 0.62) / 0.38)
	var swing := lerpf(0.55, 2.75, lift) # axelvinkel: framåt-ner -> över huvudet
	# nära malmen slår han med hackan, längre bort siktar han med malmskäraren
	var mine_dist := 0.0
	var mine_target := Vector3.ZERO
	if s.mining != null:
		var mc: Vector2i = s.mining.cell
		mine_target = Vector3(mc.x + 0.5, 0.3, mc.y + 0.5)
		mine_dist = Vector2(mc.x + 0.5, mc.y + 0.5).distance_to(s.player)
		beam_blend = move_toward(beam_blend, 1.0 if mine_dist > PICK_RANGE else 0.0, dt * 8.0)
	var bb := beam_blend
	var aim := PI / 2.0 - atan2(0.95, maxf(0.6, mine_dist)) # armens vinkel mot malmen på marken
	var pulse := sin(anim_t * 38.0) * 0.012 + sin(mt * TAU * 2.0) * 0.03
	_animate_chunks(dt)
	_animate_rocks(dt)

	# höfter: studs och gung
	var hips: Node3D = player_parts.get("Hips")
	if hips:
		var bob := (1.0 - absf(cs)) * 0.055 * w - 0.03 * w
		var crouch := (1.0 - lift) * 0.06 * m * (1.0 - bb) + 0.035 * m * bb
		hips.position.y = 0.52 * 1.0 + bob - crouch + br * 0.004 * idle
		hips.rotation.z = sn * 0.06 * w + sway * 0.03 * idle - turn_lean
		hips.rotation.y = sn * 0.12 * w
	# ben och knän
	var kneeL := 0.08 + 0.75 * maxf(0.0, cs)
	var kneeR := 0.08 + 0.75 * maxf(0.0, -cs)
	var strike := (1.0 - lift) * (1.0 - bb)
	_rx("LegL", (sn * 0.62 + 0.1) * w + (0.14 + 0.2 * strike) * m + (sway * 0.04) * idle)
	_rx("LegR", (-sn * 0.62 + 0.1) * w - 0.16 * m - (sway * 0.04) * idle)
	_rx("ShinL", -kneeL * w - (0.2 + 0.3 * strike) * m - 0.05 * idle)
	_rx("ShinR", -kneeR * w - 0.14 * m - 0.05 * idle)
	# bredbent ställning när han bryter
	if player_parts.get("LegL"):
		player_parts.LegL.rotation.z = -0.2 * m
		player_parts.LegR.rotation.z = 0.2 * m
	# överkropp: lutar framåt i gång, kastar sig in i slaget, andas
	var torso: Node3D = player_parts.get("Torso")
	if torso:
		torso.rotation.x = -0.14 * w + lerpf(lerpf(-0.45, 0.12, lift), -0.12 + pulse, bb) * m + br * 0.025 * idle - 0.25 * gesture
		# kroppen vrids bakåt i uppsvinget och följer med i slaget
		torso.rotation.y = -sn * 0.2 * w + look_yaw * 0.35 + lerpf((lift - 0.3) * 0.5, -0.18, bb) * m
		torso.rotation.z = turn_lean * 0.5
	# armar: pendlar mot benen, båda händerna på hackan vid brytning
	var armL := (-sn * 0.55 + 0.05) * w + 0.04 * br * idle
	var armR := (sn * 0.55 + 0.05) * w - 0.04 * br * idle
	_rx("ArmL", lerpf(armL, lerpf(swing - 0.15, aim - 0.25 + pulse, bb), m))
	_rx("ArmR", lerpf(armR, lerpf(swing, aim + 0.12 + pulse, bb), m) + 1.3 * gesture)
	_rx("ForeL", lerpf(0.25 + 0.35 * maxf(0.0, -sn) * w + 0.12 * idle, lerpf(0.35, 0.55, bb), m))
	_rx("ForeR", lerpf(0.25 + 0.35 * maxf(0.0, sn) * w + 0.12 * idle, lerpf(0.25, 0.1, bb), m) + 0.2 * gesture)
	if player_parts.get("ArmL"):
		player_parts.ArmL.rotation.z = lerpf(-0.06, lerpf(0.32, 0.5, bb), m) # händerna möts på skaftet
		player_parts.ArmR.rotation.z = lerpf(0.06, lerpf(-0.22, -0.1, bb), m)
	# huvudet: håller blicken stadig, tittar runt, följer slaget
	var head: Node3D = player_parts.get("Head")
	if head:
		head.rotation.y = look_yaw * 0.65 + sn * 0.2 * w
		head.rotation.x = 0.1 * w - lerpf(0.3 * (1.0 - lift), 0.18, bb) * m + 0.03 * br * idle
	if pick:
		pick.visible = m > 0.3 and bb < 0.5
	if cutter:
		cutter.visible = m > 0.3 and bb >= 0.5
	# strålen från skärarens mynning till malmen
	var beaming: bool = cutter != null and cutter.visible and s.mining != null and m > 0.85
	beam.visible = beaming
	beam_sparks.emitting = beaming
	if beaming:
		var muzzle: Vector3 = cutter.global_transform * Vector3(0, -0.5, -0.02)
		var d := mine_target - muzzle
		var blen := d.length()
		var y := d / maxf(blen, 0.001)
		var x := y.cross(Vector3.UP).normalized()
		var z := x.cross(y)
		var wide := 1.0 + 0.5 * sin(anim_t * 47.0) + 0.3 * sin(anim_t * 31.0)
		beam.global_transform = Transform3D(Basis(x * wide, y * blen, z * wide), muzzle + d * 0.5)
		beam_sparks.global_position = mine_target
		beam_light.global_position = mine_target + Vector3(0, 0.4, 0)
		beam_light.light_energy = 2.2 + 0.8 * sin(anim_t * 43.0)
	else:
		beam_light.light_energy = 0.0
	# ryggsäcken gungar och rycker till, antennen svajar
	var pack_n: Node3D = player_parts.get("Pack")
	if pack_n:
		pack_kick = maxf(0.0, pack_kick - dt * 3.5)
		pack_n.rotation.x = 0.07 * absf(cs) * w + 0.12 * strike * m + 0.2 * pack_kick
		pack_n.position = pack_base + Vector3(0, -0.014 * absf(sn) * w - 0.025 * pack_kick, 0)
	var ant: Node3D = player_parts.get("Antenna")
	if ant:
		ant.rotation.x = sin(walk_phase * 2.0) * 0.22 * w + (lift - 0.5) * 0.5 * m * (1.0 - bb) + sin(anim_t * 16.0) * 0.3 * pack_kick + sin(anim_t * 1.7) * 0.03
		ant.rotation.z = cos(walk_phase) * 0.12 * w
	# malmen han bär syns överst i ryggsäcken
	var ld: Node3D = player_parts.get("PackLoad")
	if ld:
		var total := 0
		var best := ""
		var best_n := 0
		for it in B.RAW:
			var n: int = int(s.store.get(it, 0))
			total += n
			if n > best_n:
				best_n = n
				best = it
		ld.visible = total > 0
		ld.scale = Vector3.ONE * (0.5 + 0.8 * clampf(total / 80.0, 0.0, 1.0))
		if best != load_item and best != "":
			load_item = best
			Models.tint(ld, Color("2a2c33") if best == "kol" else B.item_color(best), false)

## En malmbit flyger i en båge från stenen till ryggsäcken.
func _fly_chunk(item: String, from: Vector3) -> void:
	var key := "item_" + item
	var n: Node3D = Models.inst(key if Models.has(key) else "item")
	n.position = from
	add_child(n)
	chunks.append({"n": n, "t": 0.0, "from": from, "spin": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))})

func _animate_chunks(dt: float) -> void:
	for ch in chunks.duplicate():
		ch.t += dt / 0.5
		var n: Node3D = ch.n
		if ch.t >= 1.0:
			n.queue_free()
			chunks.erase(ch)
			pack_kick = 1.0
			continue
		var target: Vector3 = player_node.position + Vector3(0, 1.1, 0) + Vector3(0, 0, 0.26).rotated(Vector3.UP, facing)
		var k: float = ch.t
		n.position = ch.from.lerp(target, k) + Vector3(0, sin(k * PI) * 1.25, 0)
		n.rotation += ch.spin * dt
		n.scale = Vector3.ONE * lerpf(1.5, 0.6, k)

## Stenen trycks ihop och skakar av slaget, och krymper i takt med att rutan töms.
func _hit_rock(c: Vector2i) -> void:
	rock_hits[c] = 0.0

func _animate_rocks(dt: float) -> void:
	for c in rock_hits.keys():
		var rk = ore_rocks.get(c)
		if rk == null or s.ore_left(c.x, c.y) <= 0:
			rock_hits.erase(c)
			continue
		rock_hits[c] += dt / 0.22
		var k: float = minf(rock_hits[c], 1.0)
		var sq := sin(k * PI)
		var f: float = clampf(float(s.ore_left(c.x, c.y)) / maxf(1.0, float(s.ore_cap.get(c, 1))), 0.0, 1.0)
		var shrink := 0.6 + 0.4 * f
		var tr: Transform3D = rk[2]
		var b := tr.basis.scaled(Vector3(shrink * (1.0 + 0.12 * sq), shrink * (1.0 - 0.25 * sq), shrink * (1.0 + 0.12 * sq)))
		b = b.rotated(Vector3.RIGHT, sin(k * PI * 3.0) * 0.1 * (1.0 - k))
		rk[0].set_instance_transform(rk[1], Transform3D(b, tr.origin))
		if k >= 1.0:
			rock_hits.erase(c)

## Gnistor och ett dammoln vid ett slag.
func _spawn_impact(pos: Vector3) -> void:
	var sp := CPUParticles3D.new()
	sp.one_shot = true
	sp.amount = 10
	sp.lifetime = 0.35
	sp.explosiveness = 1.0
	sp.direction = Vector3(0, 1, 0)
	sp.spread = 80
	sp.initial_velocity_min = 3.0
	sp.initial_velocity_max = 6.5
	sp.gravity = Vector3(0, -12, 0)
	var sm := BoxMesh.new()
	sm.size = Vector3(0.03, 0.03, 0.09)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(1.0, 0.9, 0.55)
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.8, 0.4)
	smat.emission_energy_multiplier = 4.0
	sm.material = smat
	sp.mesh = sm
	sp.position = pos
	add_child(sp)
	sp.emitting = true
	get_tree().create_timer(0.8).timeout.connect(sp.queue_free)
	var du := CPUParticles3D.new()
	du.one_shot = true
	du.amount = 9
	du.lifetime = 0.9
	du.explosiveness = 0.9
	du.direction = Vector3(0, 1, 0)
	du.spread = 85
	du.initial_velocity_min = 0.4
	du.initial_velocity_max = 1.2
	du.gravity = Vector3(0, 0.5, 0)
	du.scale_amount_min = 1.2
	du.scale_amount_max = 2.6
	var q := SphereMesh.new()
	q.radius = 0.11
	q.height = 0.22
	q.radial_segments = 8
	q.rings = 4
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.66, 0.6, 0.5, 0.32)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.vertex_color_use_as_albedo = true
	q.material = dm
	du.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	du.color_ramp = g
	du.position = pos
	add_child(du)
	du.emitting = true
	get_tree().create_timer(1.4).timeout.connect(du.queue_free)

## Kort byggrörelse (anropas när något byggs eller rivs i världen).
func player_gesture() -> void:
	if view == "floor":
		gesture = 1.0

func _spawn_particles(pos: Vector3, col: Color, amount := 14) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.7
	p.explosiveness = 0.95
	p.direction = Vector3(0, 1, 0)
	p.spread = 60
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -9, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.08, 0.08)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	bm.material = m
	p.mesh = bm
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

# ---------- ljud (audio.gd) ----------

func _setup_sounds() -> void:
	audio = Audio.new()
	audio.main = self
	audio.silent = args.has("shot") or args.has("selftest") or args.has("mute")
	add_child(audio)

func play(nm: String, db := -6.0) -> void:
	audio.play(nm, db)

func _show_landing() -> void:
	if s.flight == null or not s.first_landing.is_empty() or s.flight.get_instance_id() == _seen_landing:
		return
	if hud.menu_visible() or _typing() or hud.motor_test != null:
		return
	_seen_landing = s.flight.get_instance_id()
	hud.show_expedition(true)

func _handle_events() -> void:
	for ev in s.events:
		match ev.kind:
			"van_arrived":
				if is_same(ev.owner, s.garage):
					hud.push_message(B.t("Supply van here! Click it or open Backpack → Supply van (Q)."))
			"robot_mined":
				var rc: Vector2i = ev.cell
				_spawn_particles(Vector3(rc.x + 0.5, 0.35, rc.y + 0.5), B.item_color(ev.item), 5)
			"robot_built":
				play("build", -6.0)
			"bed_tended":
				var bd: Vector2i = ev.cell
				var bed_at := Vector3(bd.x + 1.5, 0.6, bd.y + 1.5)
				if int(ev.get("cut", 0)) > 0:
					if not ev.get("robot", false) and ev.get("own", true):
						hud.notice.harvested(bd)
					_spawn_particles(bed_at + Vector3(0, 0.6, 0), B.item_color("savbark"), 10)
					_spawn_particles(bed_at + Vector3(0, 1.0, 0), Color(0.55, 0.8, 0.3), 12)
					audio.play_at("chop", bed_at, -9.0)
				if int(ev.get("planted", 0)) + int(ev.get("mulch", 0)) > 0:
					_spawn_particles(bed_at, Color(0.3, 0.22, 0.15), 8)
			"robot_built_site":
				var bc: Vector2i = ev.cell
				_spawn_particles(Vector3(bc.x + 0.5, 0.4, bc.y + 0.5), Color(0.6, 0.9, 1.0), 8)
				play("build", -12.0)
			"mined":
				if teach != null and ev.get("own", true):
					_teach_mine(ev.cell)
				var c: Vector2i = ev.cell
				var hit := Vector3(c.x + 0.5, 0.35, c.y + 0.5)
				_spawn_particles(hit, B.item_color(ev.item), 12)
				_spawn_particles(hit, Color(0.42, 0.38, 0.33), 7) # stenflisor
				_spawn_impact(hit)
				_fly_chunk(ev.item, hit)
				_hit_rock(c)
				audio.play_at("mine", Vector3(c.x + 0.5, 0.3, c.y + 0.5), -4.0)
			"chopped":
				var tc: Vector2i = ev.cell
				var bark_at := Vector3(tc.x + 0.5, 0.5, tc.y + 0.5)
				_spawn_particles(bark_at, Color(0.82, 0.68, 0.45), 9) # flis
				scenery.shake_tree(tc)
				audio.play_at("chop", bark_at, -3.0)
			"tree_fell":
				var fc: Vector2i = ev.cell
				var impact: bool = ev.get("impact", false)
				if not impact and teach != null and ev.get("own", true) and not ev.get("robot", false):
					_teach_chop(fc)
				var fell_at := Vector3(fc.x + 0.5, 0.4, fc.y + 0.5)
				_spawn_particles(fell_at, Color(0.82, 0.68, 0.45), 14)
				_spawn_particles(fell_at + Vector3(0, 1.2, 0), Color(0.35, 0.55, 0.25), 18) # löv och barr
				scenery.tree_changed(fc, ev.get("from"))
				if not impact:
					audio.play_at("chop", fell_at, -3.0)
				audio.play_at("treefall", fell_at, -5.0 if impact else -2.0)
				if not impact and ev.get("from") == s.player:
					hud.push_message(B.t("+%d wood") % int(ev.n))
			"tree_grew":
				scenery.tree_changed(ev.cell)
			"crafted":
				play("load", -12.0)
			"new_seam":
				for cell in ev.cells:
					if ore_rocks.has(cell) and not _covered_ore.has(cell):
						var rock = ore_rocks[cell]
						rock[0].set_instance_transform(rock[1], _ore_tr(cell))
				hud._map_game_id = -1
				hud._map_fields_key = ""
			"ore_out":
				hud.ore_depleted(ev.cell)
				# rutan är tom: stenen försvinner
				var rk = ore_rocks.get(ev.cell)
				if rk != null:
					rk[0].set_instance_transform(rk[1], rk[2].scaled_local(Vector3.ZERO))
			"drill_empty":
				if advisor_on:
					hud.notice.drill_empty(ev.id)
				else:
					hud.push_message(B.t("No more %s under this drill. Move it to fresh ore.") % B.item_name(ev.item).to_lower())
				play("error", -8.0)
			"prototype":
				if tool.get("prototype") == ev.project:
					set_tool({"kind":"select"})
				if ev.get("own", true) and view == "floor":
					selected_id = ev.id
					hud.refresh_context()
			"research_done":
				play("order", -3.0)
			"build", "copy_placed":
				if ev.get("own", true):
					audio.play_at("build", _hover_world(), -4.0)
					player_gesture()
				elif ev.get("data", {}).get("view", "floor") == "floor":
					audio.play_at("build", Vector3(ev.at.x, 0.5, ev.at.y), -6.0) # någon annan bygger
			"remove", "copy_removed":
				if ev.get("own", true):
					audio.play_at("remove", _hover_world(), -6.0)
					player_gesture()
				elif ev.get("data", {}).get("view", "floor") == "floor":
					audio.play_at("remove", Vector3(ev.at.x, 0.5, ev.at.y), -8.0)
			"seal":
				play("seal", -3.0)
				if ev.data.get("first", false):
					hud.first_note(ev)
			"first_motor", "first_board", "first_chore", "first_wave":
				hud.first_note(ev)
				if ev.kind in ["first_motor", "first_board"] and view == "floor":
					var line = s.world.find_id(ev.id)
					if line != null:
						_spawn_particles(Vector3(line.x + line.w * 0.5, 1.8, line.y + line.h * 0.5), Color("ffcd84"), 16)
			"ten_more_plates", "industry_done":
				play("order", -2.0)
				audio.play_jingle()
			"launch":
				play("launch", -9.0)
			"order_done":
				play("order", -2.0)
				audio.play_jingle()
				# Forskningsraketerna hör till de tidiga beställningarna.
				if not s.expedition_open():
					launch_rocket()
			"upgrade":
				var e = s.world.find_id(ev.data.get("id", -1))
				if e != null:
					var pos := Vector3(e.x + e.w / 2.0, 2.2, e.y + e.h / 2.0)
					_spawn_particles(pos, Color("8fd8ff"), 30)
					audio.play_at("upgrade", pos, -2.0)
			"load":
				if ev.get("own", true):
					play("load", -6.0)
			"say":
				hud.push_message(ev.text)
	s.events.clear()

# ---------- spöke och markering ----------

func _setup_ghost() -> void:
	ghost_ok = StandardMaterial3D.new()
	ghost_ok.albedo_color = Color(0.29, 0.95, 0.72, 0.45)
	ghost_ok.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_ok.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_bad = ghost_ok.duplicate()
	ghost_bad.albedo_color = Color(1.0, 0.23, 0.16, 0.68)
	ghost_bad.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	ghost_bad.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	hover_box = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 0.04, 1)
	hover_box.mesh = bm
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(1, 1, 1, 0.25)
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hover_box.material_override = hm
	add_child(hover_box)
	ghost_arrow = Models.inst("arrow")
	Models.tint(ghost_arrow, Color(1, 0.95, 0.4))
	ghost_arrow.scale = Vector3(2.0, 1, 2.0)
	add_child(ghost_arrow)
	ghost_ports = Node3D.new()
	add_child(ghost_ports)
	build_frame = _outline(Color("52f8be"))
	selected_frame = _outline(Color("6adfff"))

func _outline(color: Color) -> MeshInstance3D:
	var frame := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	frame.material_override = mat
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.visible = false
	frame.scale.y = 0.3
	add_child(frame)
	return frame

func _footprint(frame: MeshInstance3D, at: Vector3, sz: Vector2i) -> void:
	if frame.get_meta("size", Vector2i.ZERO) != sz:
		frame.mesh = GridView._ring_mesh(sz.x - 0.06, sz.y - 0.06, 0.055)
		frame.set_meta("size", sz)
	frame.visible = true
	frame.position = at + Vector3.UP * 0.055

## In- och utgångar på spökbilden: en ruta på marken där bandet ska ligga, en pil i varornas riktning
## och en skylt med varan och IN eller UT. Byggs om när verktyget eller rotationen ändras.
func _rebuild_ghost_ports(sz: Vector2i) -> void:
	var key := "%s:%s:%d:%s" % [tool.kind, str(tool.get("module_id", tool.get("mtype", ""))), rot, view]
	if tool.get("far_outlet", false):
		key += "|far"
	if tool.kind in ["central", "lager"]:
		key += ghost_key
	if key == ghost_ports_key:
		return
	ghost_ports_key = key
	for c in ghost_ports.get_children():
		c.queue_free()
	var marks := []
	if tool.kind == "copy":
		var m = s.get_module(tool.module_id)
		if m == null:
			return
		var v = m.versions[-1]
		for p in Grid.box_ports(v.frame, v.ports, rot):
			var used := false
			var item = p.item
			for f in (v.card.inputs if p.dir == "in" else v.card.outputs):
				if f.port == p.id:
					used = true
					item = f.item
			if used:
				marks.append({"cx": p.cx, "cy": p.cy, "outward": p.outward, "dir": p.dir, "item": item})
	elif tool.kind in ["central", "lager"]:
		var receiving := GridView.inlets(ghost).y
		for lane in sz.x:
			if receiving & (1 << lane):
				continue
			var c: Vector2i = Grid.hub_exit({"x": 0, "y": 0, "rot": rot}, lane) if sz.x == 2 else Planner.STEP[rot]
			marks.append({"cx": c.x - DX[rot], "cy": c.y - DY[rot], "outward": rot, "dir": "out", "item": "", "lane": "AB"[lane] if sz.x == 2 else B.t("OUT")})
		for gate in storage_gates:
			if gate.inlet:
				var point: Vector2 = gate.at - Vector2(hover) - Vector2(Planner.STEP[gate.dir]) * 0.5
				marks.append({"cx": floori(point.x), "cy": floori(point.y), "outward": gate.dir, "dir": "in", "item": ""})
	elif tool.kind in ["machine", "drill"]:
		var c := Grid.machine_output_cell({"x": 0, "y": 0, "w": sz.x, "h": sz.y, "rot": rot, "far_outlet": tool.get("far_outlet", false)})
		marks.append({"cx": c.x - DX[rot], "cy": c.y - DY[rot], "outward": rot, "dir": "out", "item": ""})
	var side_n := {}
	for mk in marks:
		var is_in: bool = mk.dir == "in"
		var col: Color = Color("4fc8ff") if is_in else Color("ffb040")
		var out := Vector3(DX[mk.outward], 0, DY[mk.outward])
		var cell := Vector3(mk.cx + 0.5, 0, mk.cy + 0.5) + out # rutan utanför, där bandet ska ligga
		var tile := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.92, 0.05, 0.92)
		tile.mesh = bm
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(col.r, col.g, col.b, 0.6)
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.no_depth_test = true # syns också bakom spökbilden
		tm.render_priority = 4
		tile.material_override = tm
		tile.position = cell + Vector3(0, 0.05, 0)
		ghost_ports.add_child(tile)
		# platt pil på rutan, i varornas riktning
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v2 in [Vector2(0, -0.42), Vector2(0.34, 0.02), Vector2(-0.34, 0.02), Vector2(-0.13, 0.02), Vector2(0.13, 0.02), Vector2(0.13, 0.4), Vector2(-0.13, 0.02), Vector2(0.13, 0.4), Vector2(-0.13, 0.4)]:
			st.add_vertex(Vector3(v2.x, 0, v2.y))
		var ar := MeshInstance3D.new()
		ar.mesh = st.commit()
		var am := StandardMaterial3D.new()
		am.albedo_color = Color.WHITE
		am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		am.cull_mode = BaseMaterial3D.CULL_DISABLED
		am.no_depth_test = true
		am.render_priority = 5
		ar.material_override = am
		ar.position = cell + Vector3(0, 0.1, 0)
		ar.rotation.y = GridView.rot_y(Grid.opposite(mk.outward) if is_in else mk.outward)
		ghost_ports.add_child(ar)
		var l := Label3D.new()
		var nm: String = B.item_name(mk.item) + " " if mk.item != "" else ""
		l.text = mk.get("lane", nm + (B.t("IN") if is_in else B.t("OUT")))
		l.font_size = 48
		l.fixed_size = true # lika stor på skärmen oavsett zoom
		l.pixel_size = 0.0004
		l.outline_size = 16
		l.modulate = col
		l.outline_modulate = Color(0.05, 0.06, 0.08)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.render_priority = 7
		l.outline_render_priority = 6
		# skyltar på samma sida staplas på höjden så att de inte täcker varandra
		var nth: int = side_n.get(mk.outward, 0)
		side_n[mk.outward] = nth + 1
		l.offset = Vector2(0, 40 + nth * 62)
		l.position = cell + out * 0.3 + Vector3(0, 0.5, 0)
		ghost_ports.add_child(l)

func _hover_world() -> Vector3:
	if hover == null:
		return focus
	return _view_origin() + Vector3(hover.x + 0.5, 0.3, hover.y + 0.5)

func _view_origin() -> Vector3:
	return BENCH_ORIGIN if view == "bench" else Vector3.ZERO

func _ghost_model(t: Dictionary) -> String:
	match t.kind:
		"belt", "bridge", "splitter", "sorter", "drill", "rela", "odling", "central": return t.kind
		"vatska": return t.vt
		"power": return "power_" + t.ptype
		"machine": return t.mtype
		"copy": return "hall" if s != null and s.module_level(t.get("module_id", "")) >= 2 else "container"
		"inport": return "hatch"
		"outport", "lager": return "store"
		"matare": return "matare"
	return ""

func _placement_model(t: Dictionary, model: String) -> Node3D:
	if t.kind == "copy":
		var m = s.get_module(t.module_id)
		if m != null:
			var v: Dictionary = m.versions[-1]
			return GridView.FactoryCase.body(model == "hall", v.card.outputs, Grid.box_size(v.frame))
	return Workshop.model(model) if model != "" else Node3D.new()

## Samma rörböjar i den vridna mallen som på de väntande byggplatserna.
func _pipe_cells(parts: Array) -> Dictionary:
	var cells := {}
	for q in parts:
		if Grid.has_pipe_port(q.t):
			var sz := Vector2i(q.w, q.h) if q.has("w") else Game.tool_size(q.t, q.rot, s)
			for y in sz.y:
				for x in sz.x:
					cells[Vector2i(q.x + x, q.y + y)] = q
	return cells

## En del av en mall som genomskinlig modell, med mitten i origo.
func _part_ghost(q: Dictionary, ports: Dictionary, placed := false) -> Node3D:
	var pt: Dictionary = q.t
	var prot: int = q.rot
	if pt.get("vt") == "ror":
		var mask := 0
		for d in 4:
			var cell := Vector2i(q.x + DX[d], q.y + DY[d])
			var other = ports.get(cell)
			if other == null and placed:
				other = s.world.at(cell.x, cell.y)
			if other == null:
				continue
			var part: Dictionary = other.get("t", other)
			if part.get("vt") == "rorbro":
				var opposite := Vector2i(q.x - DX[d], q.y - DY[d])
				var far = ports.get(opposite)
				if far == null and placed:
					far = s.world.at(opposite.x, opposite.y)
				if far != null and far.get("t", far).get("vt") == "rorbro":
					continue
			if Grid.has_pipe_port(part) and (part.get("vt") != "ventil" or other.rot % 2 == d % 2):
				mask |= 1 << d
		return Models.Shapes.pipe(mask)
	var model := _ghost_model(pt)
	var n := _placement_model(pt, model)
	n.rotation.y = GridView.rot_y(prot) if Game.turns_with_tool(pt) else 0.0
	if pt.kind == "drill":
		n.add_child(GridView.drill_spout(prot, pt.get("far_outlet", false)))
	return n

## Ritningsstämpeln: området som dras ut, mallen i handen och byggplatserna som väntar.
func _update_mall() -> void:
	if mark_box == null:
		mark_box = MeshInstance3D.new()
		mark_box.mesh = BoxMesh.new()
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.5, 0.85, 1.0, 0.28)
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mark_box.material_override = mm
		add_child(mark_box)
		site_mat = StandardMaterial3D.new()
		site_mat.albedo_color = Color("237dc496")
		site_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		site_mat.emission_enabled = true
		site_mat.emission = Color("124273")
		site_root = Node3D.new()
		add_child(site_root)
	if tool.kind != "mall" or view != "floor":
		mark = null
	if mark != null and hover != null and mouse_down:
		mark.b = hover
	mark_box.visible = mark != null
	if mark != null:
		var ax: int = mini(mark.a.x, mark.b.x)
		var ay: int = mini(mark.a.y, mark.b.y)
		var w: int = absi(mark.a.x - mark.b.x) + 1
		var h: int = absi(mark.a.y - mark.b.y) + 1
		mark_box.scale = Vector3(w, 0.5, h)
		mark_box.position = Vector3(ax + w / 2.0, 0.27, ay + h / 2.0)
	# mallen i handen
	var tm = s.template_by_id(tool.get("tid", "")) if tool.kind == "stamp" else null
	var turns: int = tool.get("turns", 0)
	var gkey: String = "%d:%s:%d:%d" % [s.get_instance_id(), tm.id, tm.parts.size(), turns] if tm != null else ""
	if gkey != stamp_ghost_key:
		stamp_ghost_key = gkey
		stamp_fit_key.clear()
		stamp_shape = {}
		if stamp_ghost:
			stamp_ghost.queue_free()
			stamp_ghost = null
		if tm != null:
			stamp_ghost = Node3D.new()
			stamp_shape = s.turned_template(tm, turns)
			var arrows := Node3D.new()
			var ports := _pipe_cells(stamp_shape.parts)
			for q in stamp_shape.parts:
				var sz := Game.tool_size(q.t, int(q.rot), s)
				var n := _part_ghost(q, ports)
				n.position = Vector3(int(q.x) + sz.x / 2.0, 0.02, int(q.y) + sz.y / 2.0)
				stamp_ghost.add_child(n)
				if q.t.kind in ["belt", "splitter", "sorter"]:
					var arrow := ghost_arrow.duplicate() as Node3D
					arrow.visible = true
					arrow.position = n.position + Vector3.UP * 0.48
					arrow.rotation.y = n.rotation.y
					arrow.scale = Vector3(1.35, 1, 1.35)
					arrows.add_child(arrow)
			stamp_ghost.add_child(arrows)
			add_child(stamp_ghost)
	if stamp_ghost:
		stamp_ghost.visible = hover != null and view == "floor"
		if stamp_ghost.visible:
			stamp_ghost.position = Vector3(hover.x, 0, hover.y)
			var key := [hover, s.world.rev, s.tick_n / 5, s.player, s.next_site_id, s.sites.size(), s.site_rev]
			if key != stamp_fit_key:
				stamp_fit_key = key
				var fit: Array = s.stamp_layout(stamp_shape, hover.x, hover.y).parts
				stamp_fit_count = fit.size()
				var placed := {}
				for part in fit:
					placed[Vector2i(part.x, part.y) - hover] = true
				for i in stamp_shape.parts.size():
					var part: Dictionary = stamp_shape.parts[i]
					var n := stamp_ghost.get_child(i)
					var mat := ghost_ok if fit.size() == tm.parts.size() else (site_mat if placed.has(Vector2i(part.x, part.y)) else ghost_bad)
					if n.get_meta("tint", 0) != mat.get_instance_id():
						Models.set_override(n, mat)
						n.set_meta("tint", mat.get_instance_id())
	# byggplatserna
	var skey := "%d:%d:%d:%d" % [s.get_instance_id(), s.next_site_id, s.sites.size(), s.site_rev]
	if skey != site_key:
		site_key = skey
		for c in site_root.get_children():
			c.queue_free()
		var ports := _pipe_cells(s.sites)
		for q in s.sites:
			var n := _part_ghost(q, ports, true)
			n.position = Vector3(q.x + q.w / 2.0, 0.02, q.y + q.h / 2.0)
			Models.set_override(n, site_mat)
			site_root.add_child(n)
	site_root.visible = view == "floor"

## Samma modell och kontroller som vid bygget. Markera själva skarvarna även när
## sockeln döljs av maskinen. En påbörjad ledning kan förlängas direkt från ett rör.
func _pipe_preview(e: Dictionary, links: Array) -> void:
	var grid: Grid = s.grid_of(view)
	var under = grid.at(e.x, e.y)
	if e.get("vt") == "ror" and under != null and Grid.has_pipe_port(under):
		build_hint = B.t("Drag from here to extend the pipe")
		ghost.visible = false
		return
	var issue: String = s.prepare_fluid(e, links) if e.kind == "vatska" else ""
	if not grid.is_free(e.x, e.y, e.w, e.h):
		issue = B.t("Occupied.")
	elif view == "bench":
		if not s.in_bounds(view, e.x, e.y, e.w, e.h):
			issue = B.t("Outside the frame.")
	elif s.in_car:
		issue = B.t("Get out of the car to build (G).")
	elif Game.SOLID.has(e.kind) and s.covers_player(e.x, e.y, e.w, e.h):
		issue = B.t("Your character is in the way.")
	elif not s.in_reach(e.x, e.y, e.w, e.h):
		issue = B.t("Too far away – go closer.")
	elif issue == "":
		issue = Game.ground_error(e.x, e.y, e.w, e.h)
	if issue != "":
		build_error = true
		build_hint = issue
	elif build_error:
		return # behåll materialbeskedet från placeringskontrollen
	elif e.get("vt") == "ror" and grid.pipe_under_bridge(e.x, e.y):
		build_hint = B.t("Under the bridge  ·  Separate pipes")
		if e.fk != "":
			build_hint += "  ·  " + B.fluid_name(e.fk)
	elif e.get("vt") == "rorbro" and not links.any(func(l): return l.span):
		build_hint = B.t("Place the other bridge two tiles away")
	elif e.get("vt") == "ventil" and links.size() < 2:
		build_hint = B.t("Connect the two ends · R to rotate")
	elif links.is_empty():
		build_hint = B.t("Drag to lay pipe") if e.get("vt") == "ror" else B.t("No pipe connected")
	else:
		var fluids := []
		for link in links:
			var fk: String = link.other.get("fk", "")
			if fk != "" and not fluids.has(fk):
				fluids.append(fk)
		build_hint = B.t("Connections: %d") % links.size()
		for fk in fluids:
			build_hint += "  ·  " + B.fluid_name(fk)

func _show_inlet(e) -> bool:
	return view == "floor" and e != null and ((e.kind == "sink" and e.role == "depot") or (e.kind == "workbench" and s.research_open()))

## Samma blå port vid pekning, Ctrl-drag och färdigt band.
## Förhandsvisningen är fristående från rutnätet och följer sista bandrutan.
func _preview_inlet(cell: Vector2i, direction: int, depot: Dictionary) -> void:
	if inlet_preview == null:
		inlet_preview = MeshInstance3D.new()
		inlet_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inlet_preview.transparency = 0.24
		add_child(inlet_preview)
	var kind := "hub_in" if depot.has("hub") else "store_in"
	if inlet_preview.get_meta("kind", "") != kind:
		var bay := Models.Shapes.fitting(kind)
		inlet_preview.mesh = Models.one_surface(bay.mesh)
		inlet_preview.set_meta("kind", kind)
		bay.free()
	inlet_preview.position = GridView.cell_center(cell.x, cell.y) + Vector3(DX[direction], 0, DY[direction]) * 0.5
	inlet_preview.rotation.y = GridView.rot_y(Grid.opposite(direction))
	inlet_preview.visible = true

func _blocks_road(t: Dictionary) -> bool:
	return t.kind in ["copy","lager","central","drill","power","rela","odling"] or (t.kind == "vatska" and B.FLUID_PARTS[t.vt].get("machine", false))

func _warn_road(area: Rect2i) -> void:
	if s.lines.is_empty() and s.couriers.is_empty():
		return
	var now := Time.get_ticks_msec()
	if area != _road_area or now >= _road_check:
		_road_area = area
		_road_check = now + 400
		_road_hint = Game.Road.risk(s, area)
	if not _road_hint.is_empty():
		build_risk = true
		build_hint = _road_hint if build_hint.is_empty() else build_hint + " · " + _road_hint
		build_frame.material_override.albedo_color = Color("ffb448")

func _update_ghost() -> void:
	var o := _view_origin()
	build_frame.visible = false
	build_hint = ""
	build_contacts.clear()
	preview_power = false
	build_error = false
	build_risk = false
	var g = s.grid_of(view)
	var sk := Vector3i(g.get_instance_id(), g.rev, selected_id if tool.kind == "select" else -1)
	if sk != _selection_key:
		_selection_key = sk
		selected_frame.visible = false
		var selected = g.find_id(sk.z) if sk.z >= 0 else null
		if selected != null:
			_footprint(selected_frame, o + Vector3(selected.x + selected.w * 0.5, 0, selected.y + selected.h * 0.5), Vector2i(selected.w, selected.h))
	hover_box.visible = hover != null
	if hover != null:
		hover_box.position = o + Vector3(hover.x + 0.5, 0.03, hover.y + 0.5)
	if _manual_cell != null and hover != _manual_cell:
		_manual_cell = null
	if inlet_preview != null:
		inlet_preview.visible = false
	if view == "floor" and tool.kind == "belt" and hover != null and drag != null and drag.kind == "plan":
		var plan: Dictionary = drag.plan
		if plan.error == "" and not plan.cells.is_empty():
			var cell: Vector2i = plan.cells[-1]
			var d: int = plan.dirs[-1]
			var target = g.at(cell.x + DX[d], cell.y + DY[d])
			if _show_inlet(target):
				_preview_inlet(cell, d, target)
	if tool.kind == "stamp" and hover != null and view == "floor" and not stamp_shape.is_empty():
		var extent := Vector2i(stamp_shape.w, stamp_shape.h)
		var mid := Vector3(hover.x + extent.x * 0.5, 0, hover.y + extent.y * 0.5)
		_footprint(build_frame, mid, extent)
		var full: bool = stamp_fit_count == stamp_shape.parts.size()
		build_error = stamp_fit_count == 0
		build_frame.material_override.albedo_color = Color("49efac") if full else (Color("ff6356") if build_error else Color("50c3ff"))
		if not full:
			build_hint = B.t("%d of %d parts fit") % [stamp_fit_count, stamp_shape.parts.size()]
		if not build_error and stamp_shape.parts.any(func(q): return _blocks_road(q.t)):
			_warn_road(Rect2i(hover, extent))
	var model := _ghost_model(tool)
	var show_wind: bool = view == "floor" and tool.get("ptype") == "vind" and hover != null and drag == null and s.tool_unlocked(tool)
	if show_wind:
		if wind_overlay == null:
			wind_overlay = WindOverlay.new()
			add_child(wind_overlay)
		wind_overlay.show_at(s, hover)
	elif wind_overlay != null:
		wind_overlay.visible = false
	if model == "" or hover == null or drag != null:
		if ghost:
			ghost.visible = false
		ghost_arrow.visible = false
		ghost_ports.visible = false
		if ghost_reach:
			ghost_reach.visible = false
		if ghost_relay_ring:
			ghost_relay_ring.visible = false
		return
	var key := model + str(tool.get("module_id", ""))
	if tool.kind == "copy":
		var m = s.get_module(tool.module_id)
		if m != null:
			key += "|%d:%d" % [s.get_instance_id(), m.versions.size()]
	var sz := Game.tool_size(tool, rot, s)
	var storage: bool = view == "floor" and tool.kind in ["lager", "central"]
	if storage:
		# Samma väggar och portar kan flyttas utan att bygga om spöket.
		var state := [g.get_instance_id(), g.rev, hover, rot, sz]
		if state != _storage_hover:
			_storage_hover = state
			_storage_part = Grid.make_sink(hover.x, hover.y, rot, "depot")
			if tool.kind == "central":
				_storage_part.hub = 0
				_storage_part.w = sz.x
				_storage_part.h = sz.y
			storage_gates = GridView.belt_gates(g, _storage_part, s)
			_storage_layout = "|%d" % rot
			for gate in storage_gates:
				_storage_layout += "|%s:%s" % [gate.fitting, gate.at - Vector2(hover)]
		key += _storage_layout
	var plumbing: bool = Grid.has_pipe_port(tool)
	var part: Dictionary
	var links := []
	if plumbing:
		part = Grid.make_fluid(tool.vt, hover.x, hover.y, rot) if tool.kind == "vatska" else Grid.make_power(tool.ptype, hover.x, hover.y, rot)
		links = g.fluid_links(part)
		key += "|%d:%s:%d:%d" % [g.get_instance_id(), hover, g.rev, rot]
	if ghost_key != key:
		if ghost:
			ghost.queue_free()
		ghost = GridView.pipe_model(part, links, true) if plumbing else _placement_model(tool, model)
		if storage:
			ghost.rotation.y = GridView.rot_y(rot)
			GridView.mount_gates(ghost, _storage_part, storage_gates)
		elif plumbing:
			GridView.mount_gates(ghost, part, GridView.belt_gates(g, part))
			for link in links:
				if link.span:
					continue
				var d: int = link.dir
				var pos := GridView._local_contact(part, link.at)
				if link.other.w > 1:
					GridView._mount(ghost, "tank" if link.other.get("vt") == "tank" else "socket", pos, Grid.opposite(d))
				elif link.other.get("vt") != "ventil":
					GridView._mount(ghost, "arm", pos + Models.Shapes.PIPE_DIR[d] * 0.5, Grid.opposite(d))
		for mi in ghost.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.material_override:
				mi.set_meta("original", mi.material_override)
		add_child(ghost)
		ghost_key = key
	ghost.visible = true
	ghost.position = o + Vector3(hover.x + sz.x / 2.0, 0.02, hover.y + sz.y / 2.0)
	var direction := belt_heading(hover) if tool.kind == "belt" else rot
	if tool.kind in ["inport", "outport"]:
		var edge = s.port_at_cell(hover.x, hover.y)
		direction = (Grid.opposite(edge.edge) if tool.kind == "inport" else edge.edge) if edge != null else 0
		ghost.rotation.y = GridView.rot_y(direction) if tool.kind == "inport" else 0.0
	else:
		ghost.rotation.y = GridView.rot_y(direction) if Game.turns_with_tool(tool) else 0.0
	var remote_site: bool = _remote_site_tool(tool, hover) or as_site(tool, Input.is_key_pressed(KEY_SHIFT))
	var valid: bool
	if remote_site:
		var issue: String = s.site_error(tool, hover.x, hover.y, rot)
		valid = issue.is_empty()
		build_error = not valid
		build_hint = B.t("Apprentice builds") if valid else issue
		if tool.get("vt") == "ror" and _pipe_start(hover, true) != null:
			ghost.visible = false
			build_error = false
			build_hint = B.t("Drag from here to extend the pipe")
	else:
		var current = g.at(hover.x, hover.y) if view == "bench" and tool.kind == "belt" else null
		if current != null and current.kind == "belt":
			valid = true
			build_hint = B.t("Click to set the belt direction · R to rotate")
		else:
			valid = _fits_at(hover)
		if valid and current == null and s._pays_on(view):
			var cost: Dictionary = s.tool_cost(tool)
			if not s.can_pay(cost):
				valid = false
				build_error = true
				build_hint = B.missing_text(s.payment_missing(cost))
	if tool.has("prototype") and valid:
		build_hint = B.t("Place prototype · free")
		var base = g.at(hover.x, hover.y)
		if tool.prototype == "borr1" and base != null and base.kind == "drill":
			ghost.visible = false
			hover_box.visible = false
			_footprint(build_frame, o + Vector3(base.x + 1, 0, base.y + 1), sz)
			build_frame.material_override.albedo_color = Color("ffb448")
			build_hint = B.t("Fit Drill II · keep the existing connections")
	if view == "floor" and valid and not remote_site and _blocks_road(tool) and s.covers_pack(hover.x,hover.y,sz.x,sz.y):
		valid = false
		build_error = true
		build_hint = B.t("The supply van is in the way. Call it from a clear spot.")
	if tool.kind == "belt" and valid and not remote_site:
		var step: Vector2i = Planner.STEP[direction]
		var dest = g.at(hover.x + step.x, hover.y + step.y)
		if dest != null and view == "floor" and (dest.kind == "sink" or (dest.kind == "belt" and dest.rot != Grid.opposite(direction)) or (dest.kind == "instance" and Grid.instance_ports(dest, s).any(func(p): return p.dir == "in" and p.outward == Grid.opposite(direction) and Vector2i(p.ax, p.ay) == hover + step))):
			build_contacts.append(Vector3(hover.x + 0.5 + step.x * 0.5, 0.32, hover.y + 0.5 + step.y * 0.5))
		if _show_inlet(dest):
			_preview_inlet(hover, direction, dest)
			build_hint = B.t("Workshop input · R to rotate") if dest.kind == "workbench" else B.t("Storage input · R to rotate")
		elif direction != rot:
			build_hint = B.t("Auto-aligned · R to adjust")
	if plumbing:
		if not remote_site:
			_pipe_preview(part, links)
			valid = valid and not build_error
		if valid and ghost.visible:
			for link in links:
				var y := 0.49
				if link.span:
					y = 1.42 if link.dir % 2 else 1.82
				build_contacts.append(o + Vector3(link.at.x, y, link.at.y))
	if view == "floor" and tool.kind == "power":
		if not s.tool_unlocked(tool):
			build_error = true
			build_hint = s.tool_lock_reason(tool)
		elif valid and tool.ptype in ["vind", "sol"]:
			var info: String = s.wind.wind_info(s, hover) if show_wind else Game.Energy.solar_status(s.tick_n)
			build_hint = info if build_hint.is_empty() else info + "\n" + build_hint
		if valid and ghost.visible and not build_error and not s.lunar:
			var pm = hud.map_panel.power
			var link: String = pm.preview(s, hover, sz)
			preview_power = not pm.contacts.is_empty() or not pm.near_miss.is_empty()
			build_risk = build_risk or not pm.near_miss.is_empty() or link == B.t("Separate grid")
			if not link.is_empty():
				build_hint = link if build_hint.is_empty() else build_hint + "\n" + link
	if ghost.visible:
		hover_box.visible = false
		_footprint(build_frame, ghost.position, sz)
		build_frame.material_override.albedo_color = (Color("319df5") if remote_site else Color("49efac")) if valid else Color("ff6356")
		if valid and view == "floor" and _blocks_road(tool):
			_warn_road(Rect2i(hover, sz))
		var mat := ghost_ok if valid else ghost_bad
		if ghost.get_meta("tint", 0) != mat.get_instance_id():
			# Behåll material, form och ljus på den byggbara modellen. Ramen anger status.
			for mi in ghost.find_children("*", "MeshInstance3D", true, false):
				mi.transparency = 0.32 if mat == ghost_ok else 0.0
				mi.material_override = (mi.get_meta("original") if mi.has_meta("original") else null) if mat == ghost_ok else mat
			ghost.set_meta("tint", mat.get_instance_id())
	# riktningspil: åt vilket håll varorna går eller kommer ut
	ghost_arrow.visible = ghost.visible and (inlet_preview == null or not inlet_preview.visible) and (not (tool.kind in ["bridge", "copy", "machine", "drill", "lager", "central", "power", "rela", "odling", "vatska"]) or (tool.kind == "vatska" and tool.vt == "ventil"))
	# el: visa ytan som stolpen eller kraftverket försörjer
	if ghost_reach == null:
		ghost_reach = MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(1, 0.04, 1)
		ghost_reach.mesh = rb
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(1.0, 0.86, 0.25, 0.22)
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.no_depth_test = true
		ghost_reach.material_override = rm
		add_child(ghost_reach)
	ghost_reach.visible = tool.kind == "power" and drag == null
	if ghost_reach.visible:
		ghost_reach.material_override.albedo_color = Color(1.0, 0.94, 0.55, 0.09) if show_wind else Color(1.0, 0.86, 0.25, 0.22)
		ghost_reach.position = o + Vector3(hover.x + sz.x / 2.0, 0.06, hover.y + sz.y / 2.0)
		ghost_reach.scale = Vector3(sz.x + 2 * B.POWER_REACH, 1, sz.y + 2 * B.POWER_REACH)
	# fältrelä: visa hela 40-rutors täckningsringen på marken innan man ställer ut det
	if ghost_relay_ring == null:
		ghost_relay_ring = _make_circle_ring(B.RELAY_RADIUS, Color(0.24, 0.88, 1.0, 0.45), 0.36)
		add_child(ghost_relay_ring)
	ghost_relay_ring.visible = view == "floor" and tool.kind == "rela" and drag == null
	if ghost_relay_ring.visible:
		ghost_relay_ring.position = o + Vector3(hover.x + sz.x / 2.0, 0.09, hover.y + sz.y / 2.0)
	_rebuild_ghost_ports(sz)
	ghost_ports.visible = ghost.visible
	ghost_ports.position = o + Vector3(hover.x, 0, hover.y)
	var r := direction
	var ap := o + Vector3(hover.x + sz.x / 2.0, 0.0, hover.y + sz.y / 2.0)
	var fwd := Vector3(DX[r], 0, DY[r])
	var half := (sz.y if r % 2 == 0 else sz.x) / 2.0
	if tool.kind in ["belt", "splitter", "sorter", "inport", "outport"]:
		ghost_arrow.position = ap + Vector3(0, 0.8, 0)
	else:
		ghost_arrow.position = ap + fwd * (half + 0.4) + Vector3(0, 0.3, 0)
	ghost_arrow.rotation.y = GridView.rot_y(r)

func _fits_at(c: Vector2i) -> bool:
	var t := tool
	var sz := Game.tool_size(t, rot, s)
	if t.kind in ["inport", "outport"]:
		return s.phase == "floor" and s.port_at_cell(c.x, c.y) != null
	if t.has("prototype"):
		if view != "floor" or s.in_car or not s.tool_unlocked(t):
			return false
		var base = s.world.at(c.x, c.y)
		if t.prototype == "borr1" and base != null and base.kind == "drill":
			return s.in_reach(base.x, base.y, base.w, base.h)
	if not s.tool_unlocked(t) or not s.in_bounds(view, c.x, c.y, sz.x, sz.y):
		return false
	if view == "bench":
		var hall: bool = s.bench_level() >= 2
		if t.kind == "copy" and (not hall or s.module_level(t.module_id) >= s.bench_level()):
			return false
		if t.kind == "machine" and hall != B.MACHINES[t.mtype].get("hall_only", false):
			return false
		if t.kind in ["odling", "vatska"] and not s.allows_process(t):
			return false
	if view == "floor" and (s.in_car or not s.in_reach(c.x, c.y, sz.x, sz.y) or (Game.SOLID.has(t.kind) and s.covers_player(c.x, c.y, sz.x, sz.y))):
		return false
	var g = s.grid_of(view)
	var under = g.at(c.x, c.y)
	if t.kind == "bridge" and under != null and under.kind == "belt":
		return true
	if not g.is_free(c.x, c.y, sz.x, sz.y):
		return false
	if t.kind == "drill":
		var any := false
		for dy in 2:
			for dx in 2:
				if s.ore_at(c.x + dx, c.y + dy) != null:
					any = true
		if not any:
			return false
	return true

static func _make_circle_ring(radius: float, col: Color, thick := 0.34, segs := 96) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r0 := maxf(0.1, radius - thick * 0.5)
	var r1 := radius + thick * 0.5
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p00 := Vector3(cos(a0) * r0, 0.0, sin(a0) * r0)
		var p01 := Vector3(cos(a0) * r1, 0.0, sin(a0) * r1)
		var p10 := Vector3(cos(a1) * r0, 0.0, sin(a1) * r0)
		var p11 := Vector3(cos(a1) * r1, 0.0, sin(a1) * r1)
		for v in [p00, p01, p11, p00, p11, p10]:
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# Lärlingarnas avstånd mellan två lager räknas från mitten av båda husen.
# Låt både kartorna och markringen följa markören redan vid utplacering.
func haul_center():
	if view != "floor" or s.phase != "floor" or s.in_car:
		return null
	if tool.kind in ["lager", "central"] and hover != null:
		return Vector2(hover) + Vector2.ONE * (1.0 if tool.kind=="central" else 0.5)
	if selected_id < 0 or tool.kind != "select":
		return null
	var e = s.world.find_id(selected_id)
	if e == null or e.get("role","") != "depot":
		return null
	return Grid.storage_center(e)

func _update_haul_ring() -> void:
	var center = haul_center()
	if center == null:
		if haul_ring:
			haul_ring.hide()
		return
	if haul_ring == null:
		haul_ring = _make_circle_ring(B.HAUL_RANGE, Color("a4f575d9"), 0.32, 192)
		add_child(haul_ring)
	haul_ring.position = Vector3(center.x, 0.11, center.y)
	haul_ring.show()

## Ritar fältreläernas 40-rutors täckningsringar i 3D i fjärrvy, med reläverktyg eller valt relä.
func _update_relay_rings() -> void:
	if relay_rings_root == null:
		relay_rings_root = Node3D.new()
		add_child(relay_rings_root)
	var sel = s.world.find_id(selected_id) if selected_id >= 0 and view == "floor" else null
	var show: bool = view == "floor" and (is_remote() or tool.kind == "rela" or (sel != null and sel.kind == "rela"))
	relay_rings_root.visible = show
	if not show:
		return
	var rlist: Array = s.relays()
	var parts := ["%d" % s.get_instance_id()]
	for e in rlist:
		parts.append("%d:%d:%d:%d" % [e.id, e.x, e.y, 1 if s.relay_online(e) else 0])
	var k := "|".join(parts)
	if k == relay_rings_key:
		return
	relay_rings_key = k
	for c in relay_rings_root.get_children():
		c.queue_free()
	for e in rlist:
		var on: bool = s.relay_online(e)
		var ring := _make_circle_ring(B.RELAY_RADIUS, Color(0.24, 0.88, 1.0, 0.52) if on else Color(1.0, 0.42, 0.26, 0.45), 0.36)
		ring.position = Vector3(e.x + e.w / 2.0, 0.08, e.y + e.h / 2.0)
		relay_rings_root.add_child(ring)

# ---------- elledningar ----------

## Var ledningen fäster på en stolpe, ett kraftverk, en borr eller en container.
func _wire_point(e: Dictionary) -> Vector3:
	var c := Vector3(e.x + e.w / 2.0, 0, e.y + e.h / 2.0)
	return c + _wire_offset(e).rotated(Vector3.UP, GridView.rot_y(e.rot))

func _wire_offset(e: Dictionary) -> Vector3:
	if e.kind == "workbench":
		return GridView.GARAGE_LUG + Vector3.UP * 0.33
	if e.kind == "power":
		match e.ptype:
			"pole": return Vector3(0, 2.95, 0)
			"vind": return Vector3(0.45, 0.85, 0.45)
			"kolkraft": return Vector3(0.72, 1.68, -0.75)
			"vedpanna": return Vector3(0.55, 0.62, -0.55)
			"sol": return Vector3(0.5, 0.45, 0.5)
			"batteribank": return GridView.TERMINALS.laddare + Vector3.UP * 0.33
			"biokraft": return GridView.TERMINALS.power_biokraft + Vector3.UP * 0.33
	if e.kind == "vatska":
		return GridView.TERMINALS[e.vt] + Vector3.UP * 0.33
	if e.kind == "drill":
		return Vector3(0, 1.5, 0)
	if e.kind == "rela":
		return Vector3(0.56, 1.05, -0.42)
	return Vector3(0, 2.3, 0)

## Ledningarna ritas om när näten har ändrats: svarta mellan stolpar och kraftverk, kopparfärgade ner till
## borrar och containrar. Varje ledning hänger lite.
func _update_wires() -> void:
	var key := "%d:%d" % [s.get_instance_id(), s.power_rev]
	if key == wires_key:
		return
	wires_key = key
	# Låt ledningar i resten av världen behålla sitt nät av trianglar.
	var groups := {}
	for l in s.power_links:
		var a := _wire_point(l[0])
		var sink: Dictionary = l[1]
		var b: Vector3
		if sink.kind == "instance":
			b = GridView.FactoryCase.wire_contact(sink, a, s.module_level(sink.module_id) >= 2, insyn.has(sink.id))
		else:
			b = _wire_point(sink)
		var block := Vector2i(floori(a.x) >> 5, floori(a.z) >> 5)
		if not groups.has(block):
			groups[block] = []
		groups[block].append([a, b, l[2]])
	for block in wire_chunks.keys():
		if not groups.has(block):
			wire_chunks[block].node.queue_free()
			wire_chunks.erase(block)
	for block in groups:
		var entry = wire_chunks.get(block)
		if entry == null:
			var node := MeshInstance3D.new()
			if wire_material == null:
				wire_material = StandardMaterial3D.new()
				wire_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				wire_material.vertex_color_use_as_albedo = true
				wire_material.cull_mode = BaseMaterial3D.CULL_DISABLED
			node.material_override = wire_material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			entry = {"node":node, "lines":[]}
			wire_chunks[block] = entry
		if entry.lines != groups[block]:
			entry.lines = groups[block]
			entry.node.mesh = _wire_mesh(entry.lines)

static func _wire_mesh(lines: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l in lines:
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		var col := Color("512e1a") if l[2] else Color("101722")
		var w := 0.016 if l[2] else 0.022
		var along := (b - a)
		var side := Vector3(along.z, 0, -along.x).normalized() * w
		if side == Vector3.ZERO:
			side = Vector3(w, 0, 0)
		var up := Vector3(0, w, 0)
		var sag := minf(0.55, along.length() * 0.055)
		var prev := a
		var n := 8
		for i in range(1, n + 1):
			var f := float(i) / n
			var q := a.lerp(b, f) - Vector3(0, sag * 4.0 * f * (1.0 - f), 0)
			for off in [up, side]:
				st.set_color(col)
				for v in [prev - off, prev + off, q + off, prev - off, q + off, q - off]:
					st.add_vertex(v)
			prev = q
	return st.commit()

# ---------- insyn ----------

func toggle_insyn(e: Dictionary) -> void:
	if insyn.has(e.id):
		_close_insyn(e.id)
	else:
		var v = s.get_version(e.module_id, e.version)
		if v == null or not is_same(s.world.find_id(e.id), e):
			return
		var inside := InstanceView.new(s.world, e, v, s)
		insyn[e.id] = inside
		wires_key = ""
		add_child(inside)
		if world_view.nodes.has(e.id) and not world_view.far_view:
			inside.lift_cover(world_view.nodes[e.id])
		s.log_event("insyn", {"module": e.module_id})
		if hud.flow_id >= 0:
			hud.end_flow()
		if tool.kind == "select":
			selected_id = e.id
			selected_robot = -1
			selected_carrier = -1
	hud.refresh_context()

func _close_insyn(id: int) -> void:
	var inside: InstanceView = insyn.get(id)
	if inside != null:
		inside.detach()
		inside.hide()
		inside.queue_free()
		insyn.erase(id)
		wires_key = ""

func _clear_insyn() -> void:
	for id in insyn.keys():
		_close_insyn(id)

func _tick_insyn() -> void:
	if insyn.is_empty():
		return
	for id in insyn.keys():
		var inside: InstanceView = insyn[id]
		if not inside.matches(s.world.find_id(id)):
			_close_insyn(id)
		else:
			inside.advance(s)

func _render_insyn(frac: float) -> void:
	if insyn.is_empty():
		return
	for id in insyn.keys():
		var inside: InstanceView = insyn[id]
		var e = s.world.find_id(id)
		if not inside.matches(e): # även när man river under paus
			_close_insyn(id)
			continue
		inside.visible = view == "floor" and (not world_view.view_rect.has_area() or world_view.view_rect.intersects(Rect2(e.x, e.y, e.w, e.h)))
		if inside.visible:
			inside.render(frac, halted(), id == selected_id)

# ---------- kamera ----------

## Följ ett mål som rör sig mellan bildens början och slut. Med enbart
## slutläget i lerp växlar avståndet till bilen med bildtiden, även på rak väg.
static func _follow_player(eye: Vector3, target: Vector3, motion: Vector3, dt: float) -> Vector3:
	var x := 13.0 * dt
	if x <= 0.00001:
		return eye
	var decay := exp(-x)
	var weight := 1.0 - decay
	return eye.lerp(target, weight) - motion * (weight / x - decay)

func _update_camera(dt: float, player_motion := Vector3.INF) -> void:
	var response := 1.0 - exp(-13.0 * dt)
	var follow := false
	yaw = lerp_angle(yaw, yaw_target, response)
	zoom = lerpf(zoom, zoom_target, response)
	# Från nära håll kan lerp stanna precis under gränsen för översiktsvyn.
	# Samma zoom ska ge samma skyltar oavsett vilket håll man kom ifrån.
	if is_equal_approx(zoom, zoom_target):
		zoom = zoom_target
	var target: Vector3
	var z := zoom
	var shift := Vector2.ZERO
	if view == "bench":
		var fr: Vector2i = s.bench.frame
		target = BENCH_ORIGIN + Vector3(fr.x / 2.0, 0, fr.y / 2.0)
		# Håll samtliga portar inom den fria ytan, även när bordet är vridet.
		var vp := get_viewport().get_visible_rect().size
		var room: Rect2 = hud.bench_space()
		var lens := vp.y * 0.5 / tan(deg_to_rad(camera.fov) * 0.5)
		var dist := 0.0
		var half := Vector2(fr) * 0.5 + Vector2(1.55, 1.55)
		var axis := Vector2(15, 11.5).normalized()
		for corner in [Vector2.ONE, Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]:
			var pt: Vector2 = (half * corner).rotated(yaw)
			var need := maxf(absf(pt.x) / room.size.x, absf(pt.y) * axis.x / room.size.y)
			dist = maxf(dist, need * 2.0 * lens + pt.y * axis.y)
		z = zoom * dist / Vector2(15, 11.5).length()
		shift = (vp * 0.5 - room.get_center()) * (zoom * dist / lens)
	else:
		if remote_cam != null:
			target = Vector3(remote_cam.x, 0, remote_cam.y)
		elif hud.flow_focus != null:
			target = hud.flow_focus
		elif not issue_focus.is_empty():
			if issue_focus.has("carrier"):
				var c = s.carrier_by_id(issue_focus.carrier)
				if c == null:
					stop_watch()
				else:
					issue_focus.pos = Vector3(c.x, 0, c.y)
			if issue_focus.has("pack") or issue_focus.has("courier"):
				var v = s.pack_van() if issue_focus.has("pack") else Game.Distribution.vehicle(s,issue_focus.courier)
				if v == null:
					stop_watch()
				else:
					issue_focus.pos = Vector3(v.pos.x, deliveries.flight_height(v), v.pos.y)
			target = issue_focus.get("pos", _player_pos())
			if is_same(issue_focus.get("id"), "pad"):
				target.y = 0.78
				z = maxf(z, 1.24 if hud.streamlined() else 1.47)
		else:
			target = _player_pos()
			var wr = s.robot_by_id(watch_robot) if watch_robot >= 0 else null
			if wr != null:
				target = Vector3(wr.x, 0, wr.y)
			else:
				watch_robot = -1
				follow = true
	if view == "bench":
		focus = target
	elif follow and player_motion.is_finite():
		focus = _follow_player(focus, target, player_motion, dt * speed)
	else:
		focus = focus.lerp(target, 1.0 - exp(-10.0 * dt * (speed if follow else 1)))
	car_zoom = lerp(car_zoom, 1.3 if (s.in_car and view == "floor") else 1.0, min(1.0, dt * 2.5)) # längre sikt i bilen
	var off := Vector3(0, 15.0, 11.5).rotated(Vector3.UP, yaw) * z * (1.0 if view == "bench" else car_zoom)
	camera.position = focus + off
	if view == "bench":
		camera.look_at(focus, Vector3.UP)
		camera.position += camera.basis * Vector3(shift.x, -shift.y - 0.55, 0)
	else:
		camera.look_at(focus + Vector3(0, 0.6, 0), Vector3.UP)
	# Med 38° synfält ligger bortre markkanten omkring 1,4 gånger
	# fokusavståndet bort. Lämna extra plats för skuggans uttoning.
	sun.directional_shadow_max_distance = maxf(18.0, off.length() * 1.65 + 2.0)
	if cam_attr:
		var dist := off.length()
		cam_attr.dof_blur_far_distance = dist + 10.0
		cam_attr.dof_blur_near_distance = max(1.0, dist - 9.0)

## Rutorna på marken som kameran ser, med marginal. Tom om kameran ser över horisonten.
func _view_rect() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	var r := Rect2()
	ground_corners.clear()
	for p in [Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]:
		var o := camera.project_ray_origin(p)
		var d := camera.project_ray_normal(p)
		if d.y > -0.01:
			return Rect2()
		var h := o - d * (o.y / d.y)
		if ground_corners.is_empty():
			r = Rect2(h.x, h.z, 0, 0)
		else:
			r = r.expand(Vector2(h.x, h.z))
		ground_corners.append(Vector2(h.x, h.z))
	return r.grow(3.0)

func rotate_camera(steps: int) -> void:
	yaw_target += steps * PI / 4

func _cell_under_mouse(pickup := false):
	var mp := get_viewport().get_mouse_position()
	var o := camera.project_ray_origin(mp)
	var d := camera.project_ray_normal(mp)
	if abs(d.y) < 0.0001:
		return null
	var t := -o.y / d.y
	if t < 0:
		return null
	var p := o + d * t - _view_origin()
	if pickup and tool.kind == "select" and teach == null and (view == "floor" or s.phase == "bench"):
		var active = world_view if view == "floor" else bench_view
		var hit = active.pickup_cell(p, d, anim_frac)
		if hit != null:
			return hit
	var c := Vector2i(floori(p.x), floori(p.z))
	if view == "floor" and not B.in_world(c.x, c.y):
		return null
	if view == "bench":
		var fr: Vector2i = s.bench.frame
		if c.x < -1 or c.y < -1 or c.x > fr.x or c.y > fr.y:
			return null
	return c

## WASD i kamerans riktning.
func _move_dir() -> Vector2:
	var d := Vector2.ZERO
	if args.get("demo", "") == "ga":
		return Vector2(1, 0) # demoläget gå: gubben går österut
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): d.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): d.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): d.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): d.x += 1
	if d == Vector2.ZERO:
		return d
	var v := Vector3(d.x, 0, d.y).rotated(Vector3.UP, yaw)
	return Vector2(v.x, v.z)

## Bilens reglage: x är ratten (1 = vänster), y är gasen (1 = framåt, -1 = back).
func _car_input() -> Vector2:
	if args.get("demo", "") == "bil":
		# demoläget bil: kör rakt fram, svänger vänster, höger och backar till sist
		var f := frame_n % 420
		if f > 340:
			return Vector2(1, -1)
		return Vector2(1.0 if (f > 90 and f < 150) else (-1.0 if (f > 210 and f < 270) else 0.0), 1)
	var d := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): d.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): d.y -= 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): d.x += 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): d.x -= 1
	return d

# ---------- vyer ----------

func _enter_bench(force := false) -> void:
	if not force and s.phase == "bench" and not s.near_workbench():
		err(B.t("Walk up to the workbench in the garage first."))
		return
	if view != "bench":
		hud.end_flow()
		stop_watch()
		floor_zoom = zoom_target
		zoom = bench_zoom
		zoom_target = zoom
	view = "bench"
	selected_id = -1
	s.set_mining(null)
	if tool.has("prototype") or tool.kind in ["drill", "power", "mall", "stamp", "rela", "odling", "lager", "central", "matare", "vatska"] or (tool.kind == "copy" and s.bench_level() < 2):
		tool = {"kind": "select"}
	play("enter", -8.0)
	hud.refresh_all()

func _leave_bench() -> void:
	bench_zoom = zoom_target
	zoom = floor_zoom
	zoom_target = zoom
	focus = _player_pos()
	view = "floor"
	selected_id = -1
	if tool.kind in ["machine", "inport", "outport"]:
		tool = {"kind": "select"}
	play("enter", -10.0)
	hud.refresh_all()

func toggle_bench(from_tab := false) -> void:
	cancel_pointer()
	if view == "bench":
		_leave_bench()
	elif from_tab:
		if s.phase == "floor":
			_enter_bench(true)
		else:
			err(B.t("The drawing board opens after the first sealing. Go to the bench and press E."))
	elif s.near_workbench() or s.phase == "floor":
		_enter_bench(true)
	else:
		guide_to_bench()
		err(B.t("Walk up to the workbench in the garage first."))

func guide_to_bench() -> void:
	var wb: Dictionary = s.workbench()
	hud.map_panel.guide_to(Vector2(wb.x + wb.w * 0.5, wb.y + wb.h * 0.5))

func set_tool(t: Dictionary) -> void:
	if not s.tool_unlocked(t):
		err(s.tool_lock_reason(t))
		return
	if drag != null and drag.kind in ["plan", "pickup"]:
		cancel_pointer()
	_manual_cell = null
	tool = t
	if t.kind != "select":
		hud.show_help(false)
	if t.kind == "vatska" and not B.FLUID_PARTS[t.vt].get("own", false):
		fluid_part = t.vt
	hud.refresh_tools()
	hud.refresh_context()

## G kliver alltid i närmaste bil. Köp är en egen, medveten handling.
func buy_vehicle(box := false) -> void:
	if car_pending or view != "floor":
		return
	if s.in_car:
		err(B.t("Get out of the car to build (G)."))
		return
	if not s.has_unlock("bil"):
		err(B.t("Research the Car first (F)."))
		return
	pending_spot = s.car_spot(box)
	if pending_spot == null:
		err(B.t("The box truck needs more open ground. Move away from buildings and parked vehicles.") if box else B.t(Game.NO_CAR_SPOT))
		return
	car_pending = net.active
	if box:
		act("buy_box_truck", [s.cars.size() + 1])
	else:
		act("buy_car")

func car_button() -> void:
	if s.car == null and not s.has_unlock("bil"):
		err(B.t("Research the Car first (F)."))
		return
	hud.show_map(true)
	if s.car != null:
		hud.focus_vehicle(s.car_no)
	hud._update_map()

func fit_flatbed(no: int) -> void:
	if car_pending or view != "floor" or is_remote():
		return
	if no < 1 or no > s.cars.size() or s.car_distance(no) > Game.CAR_REACH or (s.in_car and no != s.car_no):
		err(B.t("Walk up to the car first."))
		return
	s.car_no = no
	car_pending = net.active
	act("buy_truck")

func buy_line_truck(line_id: int) -> void:
	if car_pending:
		return
	car_pending = net.active
	act("buy_box_for_line", [line_id, s.cars.size() + 1])

func switch_car(no := 0) -> void:
	if car_pending:
		return
	if s.in_car and route_rec != null:
		err(B.t("Finish or cancel the recording before getting out."))
		return
	if not s.in_car:
		var auto = s.auto_truck(no if no > 0 else s.car_no)
		if auto != null:
			hud.show_lines(auto.line)
			return
	var r = s.toggle_car(no, Vector2(sin(yaw), cos(yaw)))
	err(r)
	if r == null:
		# Ett tidigare lager ska inte dra tillbaka kartan när vi kliver ur vid nästa stopp.
		if view == "floor" and selected_id >= 0:
			var selected = s.world.find_id(selected_id)
			if selected != null and selected.get("role", "") == "depot":
				selected_id = -1
		play("enter", -8.0)
		hud.refresh_all()

func err(m) -> void:
	if m == null or m == "":
		return
	hud.push_error(m)
	play("error", -10.0)

# ---------- inmatning ----------

## Ctrl-drag är en förhandsvisning, så Esc, högerklick och fönsterbyte är billiga avbrott.
func start_plan(c: Vector2i) -> void:
	drag = {"kind": "plan", "start": c, "key": [], "plan": {}}
	plan_to(c)

func plan_to(c: Vector2i, force := false) -> void:
	var grid = s.grid_of(view)
	var key := [grid.get_instance_id(), grid.rev, c, rot, s.tick_n / 5, s.player, is_remote(), s.next_site_id, s.sites.size(), s.site_rev]
	if force or drag.key != key:
		drag.key = key
		var planned := _remote_site_tool(tool, drag.start) or _remote_site_tool(tool, c)
		drag.plan = Planner.plan(s, view, tool, drag.start, c, rot, planned)

func finish_plan(c) -> void:
	if c == null or not Planner.supports(tool):
		cancel_pointer()
		return
	plan_to(c, true)
	var plan: Dictionary = drag.plan
	drag = null
	mouse_down = false
	if plan.error != "":
		err(plan.error)
		return
	undo_gesture += 1
	for i in plan.cells.size():
		var p: Vector2i = plan.cells[i]
		if plan.sites:
			act("place_site", [tool, p.x, p.y, plan.dirs[i]])
		else:
			do_build(view, tool, p.x, p.y, plan.dirs[i])
	if tool.kind == "belt":
		rot = plan.dirs[-1]
		hud.refresh_tool_hint()

func belt_heading(c: Vector2i) -> int:
	var grid = s.grid_of(view)
	# På bänken ska pilen över ett befintligt band motsvara klickets riktning.
	if view == "bench":
		var part = grid.at(c.x, c.y)
		if (part != null and part.kind == "belt") or hud.flow_overlay.guided_belt(c):
			return rot
	if c == _manual_cell:
		return rot
	var key := [grid.get_instance_id(), grid.rev, c, rot]
	if key != _snap_key:
		_snap_key = key
		_snap_dir = Planner.snap(s, view, c, rot)
	return _snap_dir

## En mall har en egen vinkel. Verktyget man byggde med före
## markeringen får inte vrida den sparade originalritningen.
func turn_tool(step: int) -> void:
	if not Game.turns_with_tool(tool) or (drag != null and drag.kind == "plan"):
		return
	if tool.kind == "stamp":
		tool.turns = posmod(int(tool.get("turns", 0)) + step, 4)
		hud.refresh_context()
	else:
		if tool.kind == "belt" and hover != null:
			rot = belt_heading(hover)
			_manual_cell = hover
		var next := posmod(rot + step, 4)
		tool = Game.turned_tool(tool, rot, next)
		rot = next
	hud.refresh_tool_hint()

func pick_tool(c) -> void:
	if c == null:
		return
	var e = s.grid_of(view).at(c.x, c.y)
	var back = _restore_cmd(view, e)
	if back == null or back.op not in ["build", "place_site"]:
		err(B.t("Point at a building or a belt to copy its tool."))
		return
	var t: Dictionary = back.a[1 if back.op == "build" else 0].duplicate()
	if not s.tool_unlocked(t):
		err(s.tool_lock_reason(t))
		return
	rot = int(e.get("rot", 0))
	set_tool(t)
	_manual_cell = c
	play("click", -12.0)

func _unhandled_input(ev: InputEvent) -> void:
	if preview != null:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		_key(ev)
	elif hud.window_visible() or hud.menu_visible():
		return
	elif ev is InputEventMouseButton:
		_mouse_button(ev)
	elif ev is InputEventMouseMotion and mid_drag:
		yaw_target -= ev.relative.x * 0.008
		yaw = yaw_target

## Ett drag eller en pågående brytning får inte överleva ett fönsterbyte.
func cancel_pointer() -> void:
	mouse_down = false
	mid_drag = false
	drag = null
	mark = null
	s.set_mining(null)

## När musen släpps över en panel får världen ingen _unhandled_input.
## Avsluta draget här så att marken inte byggs eller rivs när musen kommer tillbaka.
func _input(ev: InputEvent) -> void:
	if is_instance_valid(_seal_view) and (ev is InputEventMouseButton or ev is InputEventKey) and ev.pressed:
		_dismiss_seal() # samma tryck går vidare till spelet
	if hud != null and preview == null and hud.tool_picker != null and hud.tool_picker.intercept(ev):
		get_viewport().set_input_as_handled()
		return
	if preview != null and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		resolve_preview("cancel")
		return
	# Även när ett sökfält har fokus ska Esc stänga det aktuella fönstret.
	if ev is InputEventKey and ev.pressed and not ev.echo and preview == null and hud != null:
		var close: bool = ev.keycode == KEY_ESCAPE and (hud.window_visible() or hud.menu_visible())
		var search: bool = ev.ctrl_pressed and ev.keycode == KEY_F and _can_search()
		if close or search:
			_key(ev)
			get_viewport().set_input_as_handled()
			return
	if ev is InputEventMouseButton and not ev.pressed and get_viewport().gui_get_hovered_control() != null:
		if ev.button_index == MOUSE_BUTTON_LEFT and mouse_down:
			mouse_down = false
			drag = null
			mark = null
			s.set_mining(null)
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			drag = null
		elif ev.button_index == MOUSE_BUTTON_MIDDLE:
			mid_drag = false

func _key(ev: InputEventKey) -> void:
	var k := ev.keycode
	if k == KEY_ESCAPE and hud.menu_visible():
		hud.show_menu(false)
		return
	if k == KEY_SPACE and hud.motor_test != null:
		hud.motor_test.toggle()
		return
	if k == KEY_ESCAPE and hud.window_visible():
		if hud.distribution_panel.visible and hud.delivery_page != null and hud.delivery_page.selector != null:
			hud.delivery_page.close_picker()
			return
		if hud.storage_panel.visible and hud.storage_panel.cancel_name():
			return
		hud.close_window()
		return
	if k == KEY_ESCAPE and hud.notice.visible and hud.notice.kind == "dock":
		hud.notice.dismiss()
		return
	if k == KEY_F and ev.ctrl_pressed and _can_search():
		hud.focus_search()
		return
	if _typing():
		return
	# Kortkommandon byter sida utan att påverka verktyg eller markering i fabriken.
	if hud.page_shortcut(k) or hud.menu_visible():
		return
	if hud.window_visible() and k != KEY_SPACE:
		return
	if drag != null and drag.kind == "pickup" and k == KEY_ESCAPE:
		cancel_pointer()
		return
	if drag != null and drag.kind == "plan":
		if k == KEY_ESCAPE:
			cancel_pointer()
		return
	if k == KEY_C and not ev.ctrl_pressed:
		pick_tool(hover)
		return
	if k == KEY_F2:
		hud.toggle_compact()
		return
	if k == KEY_V and not ev.ctrl_pressed:
		hud.toggle_flow()
		return
	if (k >= KEY_1 and k <= KEY_9) or k == KEY_0:
		var i: int = 9 if k == KEY_0 else k - KEY_1
		hud.tool_picker.activate(i)
		return
	if k in [KEY_Z, KEY_Y] and ev.ctrl_pressed:
		if drag == null:
			undo_remove(k == KEY_Y or ev.shift_pressed)
		return
	match k:
		KEY_R:
			turn_tool(-1 if ev.shift_pressed else 1)
		KEY_Z:
			rotate_camera(-1)
		KEY_X:
			rotate_camera(1)
		KEY_N:
			yaw_target = round(yaw_target / TAU) * TAU
		KEY_E:
			toggle_bench()
		KEY_TAB:
			toggle_bench(true)
		KEY_ESCAPE:
			if hud.flow_id >= 0:
				hud.end_flow()
			elif view == "floor" and tool.kind == "select" and insyn.has(selected_id):
				_close_insyn(selected_id)
				hud.refresh_context()
			elif watch_robot >= 0 or not issue_focus.is_empty():
				stop_watch()
			elif tool.kind != "select":
				set_tool({"kind": "select"})
			elif is_remote():
				stop_remote()
			elif view == "bench":
				_leave_bench()
			elif not hud.map_panel.destination.is_empty():
				hud.map_panel.clear_guide()
			else:
				hud.show_menu(true)
		KEY_SPACE:
			toggle_pause()
		KEY_I:
			if view == "floor":
				var e = s.world.at(hover.x, hover.y) if hover != null else null
				if e == null or e.kind != "instance":
					e = s.world.find_id(selected_id) if selected_id >= 0 else null
				if e != null and e.kind == "instance":
					toggle_insyn(e)
		KEY_G:
			if view == "floor":
				switch_car()
		KEY_DELETE:
			if selected_id >= 0:
				var e = s.grid_of(view).find_id(selected_id)
				if e != null:
					do_remove(view, e.x, e.y)
					selected_id = -1

func _mouse_button(ev: InputEventMouseButton) -> void:
	match ev.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if not ev.pressed:
				return
			if ev.shift_pressed:
				if drag == null and not _typing():
					hud.tool_picker.step(-1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
			elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom_target = clamp(zoom_target * 0.9, 0.35, 3.6)
			else:
				zoom_target = clamp(zoom_target * 1.1, 0.35, 3.6)
		MOUSE_BUTTON_MIDDLE:
			mid_drag = ev.pressed
		MOUSE_BUTTON_LEFT:
			mouse_down = ev.pressed
			if ev.pressed:
				if _pick_road_vehicle():
					mouse_down = false
					return
				var c = _cell_under_mouse(true)
				if c != null:
					if ev.ctrl_pressed and Planner.supports(tool) and not tool.get("site", false):
						start_plan(c)
					else:
						left_press(c)
			elif drag != null and drag.kind == "plan":
				finish_plan(_cell_under_mouse())
			else:
				drag = null
				s.set_mining(null)
				if mark != null:
					finish_mark()
		MOUSE_BUTTON_RIGHT:
			if ev.pressed and drag != null and drag.kind in ["plan", "pickup"]:
				cancel_pointer()
				return
			if ev.pressed:
				var c = _cell_under_mouse()
				if c != null and view == "floor" and s.world.at(c.x, c.y) == null and s.site_at(c.x, c.y) != null:
					act("remove_site", [c.x, c.y]) # högerklick på en byggplats tar bort den
				elif c != null:
					do_remove(view, c.x, c.y)
					drag = {"kind": "remove", "last": c}
			else:
				drag = null

## Släpper markeringen: området sparas som en mall.
func finish_mark() -> void:
	if mark == null:
		return
	var a: Vector2i = mark.a
	var b: Vector2i = mark.b
	mark = null
	act("save_template", [a.x, a.y, b.x, b.y, ""])

## Med Shift+klick vid spelaren. Band och bandbro har egna dragkommandon.
const SITE_KINDS := ["copy", "drill", "power", "lager", "central", "splitter", "sorter", "rela", "odling", "vatska", "matare"]

## Sant om klicket ska lägga en byggplats åt en lärling i stället för att bygga direkt:
## verktyget kommer från "Lärling bygger", eller Shift hålls nere.
func as_site(t: Dictionary, shift: bool) -> bool:
	if view != "floor" or t.has("prototype"):
		return false
	return t.get("site", false) or (shift and t.kind in SITE_KINDS and s.has_unlock("robot"))

func can_plan_remote(t: Dictionary) -> bool:
	return not t.has("prototype") and Game.site_kind(t.kind)

## I fjärrvyn väljer man alltid lärlingsbygge, även när gubben råkar vara nära.
## I vanlig vy används reläet först utanför den egna räckvidden.
func _remote_site_tool(t: Dictionary, c: Vector2i) -> bool:
	if view != "floor" or not can_plan_remote(t):
		return false
	if is_remote():
		return true
	var sz := Game.tool_size(t, rot, s)
	if s.in_reach(c.x, c.y, sz.x, sz.y):
		return false
	return s.in_relay(c.x, c.y, sz.x, sz.y) or s.relay_dark_covering(c.x, c.y, sz.x, sz.y) != null

## En rörsträcka kan börja i en färdig maskin eller i dess ritning vid utposten.
func _pipe_start(c: Vector2i, planned: bool):
	var e = s.grid_of(view).at(c.x, c.y)
	if e != null and Grid.has_pipe_port(e):
		return e
	if planned:
		var q = s.site_at(c.x, c.y)
		if q != null and Grid.has_pipe_port(q.t):
			return q
	return null

## Vänsterklick på en ruta i aktiv vy (används också av självtestet).
func _fill_hatch(hatch: Dictionary) -> void:
	if not s.item_catalog().has(hatch.item):
		err(B.t("Explore or research to identify this hatch."))
		return
	if s.store.get(hatch.item, 0) < 1:
		err(B.t("The backpack has no %s. Mine ore in the world first.") % B.item_name(hatch.item).to_lower())
	act("load_hatch", [hatch.x, hatch.y])

## Lastbilens tak kan ligga flera rutor från mittpunkten på marken i
## kameravyn. Skär strålen mot karossen innan bandet under bilen prövas.
func _pick_road_vehicle() -> bool:
	if view != "floor" or tool.kind != "select" or teach != null or route_rec != null:
		return false
	var mp := get_viewport().get_mouse_position()
	var o := camera.project_ray_origin(mp) - _view_origin()
	var ray := camera.project_ray_normal(mp)
	var picked = null
	var nearest := INF
	var candidates: Array = s.couriers + s.carriers
	var pack = s.pack_van()
	if pack != null:
		candidates.append(pack)
	for v in candidates:
		var box: bool = v.has("truck") or v.get("kind") == "box"
		if not box and (not v.has("pos") or v.kind == "air"):
			continue
		var point := Vector2(v.x, v.y) if v.has("truck") else Vector2(v.pos)
		var rot := Basis(Vector3.UP, -v.dir)
		var size := Vector3(2 * B.BOX_HALF_WIDTH, 2.85, 2 * B.BOX_HALF_LENGTH) if box else Vector3(1.7, 1.65, 2.55)
		var bounds := AABB(Vector3(-size.x * 0.5, 0, -size.z * 0.5), size)
		var start := rot * (o - Vector3(point.x, 0.0, point.y))
		var hit = bounds.intersects_ray(start, rot * ray)
		if hit != null and start.distance_squared_to(hit) < nearest:
			nearest = start.distance_squared_to(hit)
			picked = v
	if picked == null:
		return false
	selected_robot = -1
	selected_carrier = -1
	selected_id = -1
	if picked.has("truck"):
		selected_carrier = picked.id
		hud.refresh_context()
		if picked.state in ["blocked", "detour"]:
			hud.show_lines(picked.line, picked.id)
	elif picked.kind == "pack":
		hud.show_pack()
	else:
		hud.show_distribution(true, picked.home, false, picked.id)
	return true

func left_press(c: Vector2i) -> void:
	undo_gesture += 1
	var t := tool
	if view == "floor" and t.kind == "mall":
		mark = {"a": c, "b": c}
		return
	if view == "floor" and t.kind == "stamp":
		act("stamp", [t.tid, c.x, c.y, int(t.get("turns", 0))])
		return
	var remote := _remote_site_tool(t, c)
	var planned := remote or as_site(t, Input.is_key_pressed(KEY_SHIFT))
	if t.get("vt") == "ror":
		drag = {"kind": "pipe", "last": c, "planned": planned}
		var start = _pipe_start(c, planned)
		if start != null:
			drag["start" if start.has("kind") else "start_site"] = start.id
			return
	if planned:
		if remote and t.kind == "belt":
			var sq = s.site_at(c.x, c.y)
			var exb = s.world.at(c.x, c.y)
			if sq != null and sq.t.kind == "belt":
				act("set_site_rot", [c.x, c.y, rot])
			elif exb != null and exb.kind == "belt":
				do_rot(view, c.x, c.y, rot)
			elif exb == null or exb.kind != "bridge":
				act("place_site", [{"kind": "belt"}, c.x, c.y, rot])
			drag = {"kind": "site_belt", "last": c}
		else:
			var rst := t.duplicate(true)
			rst.erase("site")
			act("place_site", [rst, c.x, c.y, rot])
		return
	if view == "floor" and t.kind == "select" and teach == null and s.world.at(c.x, c.y) == null and s.site_at(c.x, c.y) != null:
		act("build_site", [c.x, c.y]) # ett klick på en byggplats bygger den ur ryggsäcken
		return
	# en lucka på bänken fylls med ett klick oavsett vilket verktyg som är valt
	if view == "bench" and t.kind != "select" and t.kind != "inport" and t.kind != "outport":
		var he = s.grid_of(view).at(c.x, c.y)
		if he != null and he.kind == "source" and he.role == "hatch":
			_fill_hatch(he)
			selected_id = he.id
			hud.refresh_context()
			return
		# på ritbordet väljs en port med ett klick oavsett verktyg, så att varan kan bytas i panelen
		if he != null and s.phase == "floor" and (he.kind == "source" or he.kind == "sink"):
			selected_id = he.id
			selected_robot = -1
			hud.refresh_context()
			return
	match t.kind:
		"select":
			var g = s.grid_of(view)
			var e = g.at(c.x, c.y)
			selected_robot = -1
			selected_carrier = -1
			if view == "floor" and teach == null:
				if e != null and e.kind == "sink" and e.role == "depot" and route_rec == null:
					selected_id = e.id
					hud.show_storage()
					hud.refresh_context()
					return
				if e != null and e.kind == "sink" and e.role == "store" and s.is_dock(e):
					if not s.first_landing.is_empty():
						hud.show_industry(true)
					elif s.expedition_open():
						hud.show_expedition(true)
					else:
						hud.notice.open_dock()
					return
				if e == null or e.kind != "sink":
					var pack = s.pack_van()
					if pack != null:
						var offset: Vector2 = (Vector2(c) + Vector2(0.5,0.5) - pack.pos).rotated(pack.dir)
						if absf(offset.x) < 0.91 and absf(offset.y) < 1.4:
							hud.show_pack()
							return
					for v in s.couriers:
						var p: Vector2 = v.pos
						var hit := Vector2(c) + Vector2(0.5,0.5)
						var d := (hit - p).rotated(v.dir)
						if absf(d.x) < 1.05 and absf(d.y) < (2.8 if v.kind == "box" else 1.35):
							hud.show_distribution(true, v.home, false, v.id)
							return
				for cb in s.carriers:
					var at := Vector2(c.x + 0.5, c.y + 0.5)
					if (Game._box_distance(cb, at) < 1.35 if cb.has("truck") else Vector2(cb.x, cb.y).distance_to(at) < 1.0):
						selected_carrier = int(cb.id)
						selected_id = -1
						hud.refresh_context()
						if cb.has("truck") and cb.state in ["blocked", "detour"]:
							hud.show_lines(cb.line, cb.id)
						return
				for rb in s.robots:
					if floori(rb.x) == c.x and floori(rb.y) == c.y:
						selected_robot = int(rb.id)
						selected_id = -1
						hud.refresh_context()
						return
			if e != null and e.has("prototype") and teach == null:
				selected_id = e.id # klicka för att följa provet utan att lyfta av provplåten
			elif e != null and e.kind in ["belt", "bridge"] and teach == null and (view == "floor" or s.phase == "bench"):
				selected_id = e.id
				drag = {"kind": "pickup", "last": c, "next": 0}
				_pick_belt(c)
			elif view == "floor":
				if e == null and (s.ore_at(c.x, c.y) != null or s.tree_at(c.x, c.y) != ""):
					err(s.set_mining(c))
				elif e != null:
					selected_id = e.id
					if e.kind == "workbench" and s.research_open() and teach == null:
						if s.research_active.is_empty():
							hud.show_research(true)
						else:
							hud._focus_research(s.research_active)
					elif e.kind == "workbench" and s.phase == "bench" and s.near_workbench():
						toggle_bench()
					elif e.kind == "power" and e.ptype == "batteribank":
						act("fluid_take" if not e.get("out", {}).is_empty() else "load_coal", [c.x, c.y])
					elif e.kind == "power" and e.ptype in B.BURNERS:
						act("load_coal", [c.x, c.y]) # ett klick lägger i kol eller ved ur ryggsäcken
					elif e.kind == "source" and e.role == "feeder":
						act("load_feeder", [c.x, c.y]) # ett klick lägger i kristall ur ryggsäcken
					elif e.kind == "odling":
						act("tend", [c.x, c.y]) # ett klick skördar det mogna och planterar skott ur ryggsäcken
					elif e.kind == "vatska" and not e.get("out", {}).is_empty():
						act("fluid_take", [c.x, c.y]) # ett klick tar det färdiga
					elif e.kind == "vatska" and not B.FLUID_PARTS[e.vt].get("solid", {}).is_empty() and int(s.store.get(B.FLUID_PARTS[e.vt].solid.keys()[0], 0)) > 0:
						act("fluid_load", [c.x, c.y]) # ett klick lägger i råvara ur ryggsäcken
					elif e.kind == "sink" and e.role == "depot" and teach != null:
						_teach_feed(c.x, c.y) # under en visning: här ska lärlingen lasta av
				else:
					selected_id = -1
			else:
				if e != null and e.kind == "source" and e.role == "hatch":
					_fill_hatch(e)
				elif e != null and e.kind == "machine" and s.phase == "bench" and int(e.out) > 0:
					act("take_output", [c.x, c.y]) # ett klick plockar det färdiga ur maskinen
				selected_id = e.id if e != null else -1
		"belt":
			var g = s.grid_of(view)
			var ex = g.at(c.x, c.y)
			if ex != null and ex.kind == "belt":
				do_rot(view, c.x, c.y, rot)
			elif ex == null or ex.kind != "bridge":
				do_build(view, t, c.x, c.y, belt_heading(c))
			drag = {"kind": "build", "last": c}
		"inport":
			act("place_port", [c.x, c.y, "in", inport_item])
		"outport":
			act("place_port", [c.x, c.y, "out", null])
		"robot":
			act("buy_robot", [c.x, c.y])
		_:
			do_build(view, t, c.x, c.y, rot)
	hud.refresh_context()

## Ett klick tar en vara. Vid fortsatt tryck går det att vänta in nästa
## eller föra musen längs bandet. Håll kvar samma spår på en bandbro.
func _pick_belt(cell: Vector2i) -> void:
	var now := Time.get_ticks_msec()
	# En ny ruta vid ett avsiktligt svep behöver ingen repetitionspaus.
	# En ny träff under en stilla pekare kan däremot bero på bandets rörelse.
	var pointer := get_viewport().get_mouse_position()
	if _pickup_pending or (now < drag.next and (drag.last == cell or pointer.distance_squared_to(drag.pointer) < 36.0)):
		return
	var e = s.grid_of(view).at(cell.x, cell.y)
	if e == null or e.kind not in ["belt", "bridge"]:
		return
	if drag.last != cell:
		drag.last = cell
		drag.erase("lane")
	var lane: int = drag.get("lane", Grid.pickup_lane(e))
	var item := Grid.belt_item(e, lane)
	if item == "":
		return
	drag.lane = lane
	drag.pointer = pointer
	drag.next = now + (300 if drag.next == 0 else 100)
	if view == "floor":
		_pickup_from = world_view.cargo_position(e, lane, anim_frac)
	_pickup_pending = net.active
	act("take_belt", [view, cell, lane, item])

## Dra band ruta för ruta; tvärs över ett band mitt i en linje blir det en bandbro.
func drag_to(cell: Vector2i) -> void:
	if drag != null and drag.kind == "pickup":
		_pick_belt(cell)
		return
	if drag != null and drag.kind == "plan":
		plan_to(cell)
		return
	var start_rot := rot
	while drag != null and drag.last != cell:
		var last: Vector2i = drag.last
		var nxt := last
		if nxt.x != cell.x:
			nxt.x += signi(cell.x - nxt.x)
		else:
			nxt.y += signi(cell.y - nxt.y)
		if drag.kind == "remove":
			if view == "floor" and s.world.at(nxt.x, nxt.y) == null and s.site_at(nxt.x, nxt.y) != null:
				act("remove_site", [nxt.x, nxt.y])
			else:
				do_remove(view, nxt.x, nxt.y)
			drag.last = nxt
			continue
		if drag.kind == "pipe":
			var grid = s.grid_of(view)
			var hit = grid.at(nxt.x, nxt.y)
			# Man kan börja mitt på maskinen och dra ut genom vilken av dess sidor som helst.
			if hit != null and hit.id == drag.get("start", -1):
				drag.last = nxt
				continue
			var prev = grid.at(last.x, last.y)
			if prev != null and prev.get("vt") == "ventil" and (prev.rot % 2 == 0) != (nxt.x == last.x):
				drag = null
				err(B.t("Start at either end of the valve."))
				return
			if hit != null and not Grid.fluid_member(hit):
				drag = null # gå inte tvärs igenom en maskin eller ett band
				return
			if hit == null:
				var pipe := {"kind": "vatska", "vt": "ror"}
				if drag.planned:
					var plan = s.site_at(nxt.x, nxt.y)
					if plan == null:
						act("place_site", [pipe, nxt.x, nxt.y, 0])
					elif plan.id != drag.get("start_site", -1) and not Grid.fluid_member(plan.t):
						drag = null
						return
				else:
					do_build(view, pipe, nxt.x, nxt.y, 0)
				if drag == null: # bygget nekades
					return
			drag.last = nxt
			continue
		var d := nxt - last
		var dir := 1 if d.x > 0 else (3 if d.x < 0 else (2 if d.y > 0 else 0))
		if drag.kind == "site_belt":
			if s.site_at(last.x, last.y) != null:
				act("set_site_rot", [last.x, last.y, dir])
			else:
				do_rot(view, last.x, last.y, dir)
			var exs = s.world.at(nxt.x, nxt.y)
			var sqs = s.site_at(nxt.x, nxt.y)
			var mid_s: bool = exs != null and exs.kind == "belt" and int(exs.rot) % 2 != dir % 2 \
				and s.world.at(exs.x - DX[exs.rot], exs.y - DY[exs.rot]) != null
			if mid_s and sqs == null and s.tool_unlocked({"kind": "bridge"}):
				act("place_site", [{"kind": "bridge"}, nxt.x, nxt.y, dir])
				if drag == null:
					return
			elif sqs != null and sqs.t.kind == "belt":
				act("set_site_rot", [nxt.x, nxt.y, dir])
			elif exs != null and exs.kind == "belt":
				do_rot(view, nxt.x, nxt.y, dir)
			elif exs == null and sqs == null:
				act("place_site", [{"kind": "belt"}, nxt.x, nxt.y, dir])
				if drag == null:
					return
			rot = dir
			drag.last = nxt
			continue
		do_rot(view, last.x, last.y, dir)
		var g = s.grid_of(view)
		var ex = g.at(nxt.x, nxt.y)
		var mid_line: bool = ex != null and ex.kind == "belt" and int(ex.rot) % 2 != dir % 2 \
			and g.at(ex.x - DX[ex.rot], ex.y - DY[ex.rot]) != null
		if mid_line and s.tool_unlocked({"kind": "bridge"}):
			do_build(view, {"kind": "bridge"}, nxt.x, nxt.y, dir)
			if drag == null: # bygget nekades
				return
		elif ex != null and ex.kind == "belt":
			do_rot(view, nxt.x, nxt.y, dir)
		elif ex == null:
			var inside: bool = view == "floor" or s.in_bounds("bench", nxt.x, nxt.y, 1, 1)
			if inside:
				do_build(view, {"kind": "belt"}, nxt.x, nxt.y, dir)
				if drag == null: # bygget nekades
					return
		rot = dir
		drag.last = nxt
	if rot != start_rot:
		hud.refresh_tool_hint()

# ---------- försegling (anropas från HUD) ----------

## Testkör bara kopior av ritningarna. Den vanliga fabriken fortsätter under provet.
func do_seal() -> void:
	if preview != null:
		return
	_seal_name = hud.design_name().left(40)
	if net.active and s.bench.editing == null:
		act("seal", [_seal_name])
		return
	var start: Dictionary = s.begin_seal()
	if start.has("error"):
		err(start.error)
		return
	cancel_pointer()
	get_viewport().gui_release_focus()
	_seal_job = start.job
	preview = {"measuring": true}
	hud.measure_preview()
	_seal_thread = Thread.new()
	if _seal_thread.start(_seal_job.run) != OK:
		_seal_thread = null
		_seal_job.run()
		_finish_seal()

func _cancel_seal() -> void:
	if _seal_thread != null:
		_seal_job.cancel()
		_seal_thread.wait_to_finish()
		_seal_thread = null
	_seal_job = null

func _finish_seal() -> void:
	if _seal_thread != null:
		_seal_thread.wait_to_finish()
		_seal_thread = null
	var job = _seal_job
	_seal_job = null
	preview = null
	hud.hide_preview()
	_done({"op":"seal", "a":[_seal_name]}, s.seal(_seal_name, job))

func _dismiss_seal() -> void:
	if is_instance_valid(_seal_view):
		_seal_view.hide()
		_seal_view.queue_free()
	_seal_view = null

func _show_seal(module_id: String) -> void:
	if view != "bench":
		return
	_dismiss_seal()
	_seal_view = SealView.new()
	hud.add_child(_seal_view)
	_seal_view.present(s.get_module(module_id), s, hud.bench_space())

func _sealed(r: Dictionary) -> void:
	if r.has("module_id"):
		_show_seal(r.module_id)
	if r.has("report"):
		hud.context_scroll.scroll_vertical = 0
		hud.refresh_all()
		return
	if r.has("engineering"):
		if view == "bench":
			_leave_bench()
		set_tool({"kind":"copy", "module_id":r.module_id})
		hud.push_message(B.t("Passed · %s motors/min. Motor pair unlocked. Your new container is in the library (B).") % Hud.MotorPlan.pace(s.engineering.rate))
		return
	if r.has("error"):
		err(r.error)
		return
	if r.has("preview"):
		preview = r.preview
		_preview_rev = s.world.rev
		hud.show_preview(preview)
		return
	var rem: Array = r.get("removed", [])
	if rem.size() > 0:
		hud.push_message(B.t("Ports without flow stay on the drawing (%d inactive).") % rem.size())
	if view == "bench" and s.free_copies > 0:
		_leave_bench() # första förseglingen: ut i världen med containern
	tool = {"kind": "copy", "module_id": r.module_id}
	hud.refresh_all()

func _refresh_preview() -> bool:
	if preview == null or _seal_job != null or _preview_rev == s.world.rev:
		return false
	_preview_rev = s.world.rev
	if preview.stamp != Game.SealPlan.signature(s):
		# En annan spelare kan ha redigerat utkastet. Beslutet kontrolleras på nytt av värden.
		return false
	var fresh: Dictionary = s.price_preview(preview.module_id, preview.next, preview.stamp, preview.removed, preview.halls)
	if fresh == preview:
		return false
	preview = fresh
	hud.show_preview(preview)
	return true

func resolve_preview(choice: String) -> void:
	if preview == null:
		return
	if _seal_job != null:
		_cancel_seal()
	elif choice == "cancel":
		s.log_event("reseal", {"module": preview.module_id, "choice": "cancel", "copies": preview.copies})
	elif choice == "update" and _refresh_preview():
		return
	elif net.active:
		# Skicka bara beslutet. Alla deltagare kontrollerar samma utkast och räknar själva.
		act("confirm_reseal", [choice, preview.stamp])
	elif preview.stamp != Game.SealPlan.signature(s):
		err(B.t("The design or research changed. Seal again to run a new test."))
	else:
		s.apply_reseal(preview, choice)
		_done({"op": "reseal", "a": [choice]}, null)
	preview = null
	hud.hide_preview()
	hud.refresh_all()

# ---------- loop ----------

## Mätning med --prof: hur skripttiden i varje bild fördelar sig på delarna.
var _pf_t := 0
var _pf_sum := {}
var _pf_max := {}
func _pf(name: String) -> void:
	if not args.has("prof") or frame_n <= 60:
		return
	var now := Time.get_ticks_usec()
	_pf_sum[name] = int(_pf_sum.get(name, 0)) + now - _pf_t
	_pf_max[name] = maxi(int(_pf_max.get(name, 0)), now - _pf_t)
	_pf_t = now

func _process(dt: float) -> void:
	var proc_t0 := Time.get_ticks_usec()
	_pf_t = proc_t0
	frame_n += 1
	if frame_n == 60:
		sim_ticks0 = s.tick_n
	if frame_n > 60:
		# bildtider för --shot: den längsta bilden och hur många som tog över 20 ms
		slow_max = maxf(slow_max, dt)
		if dt > 0.020:
			slow_n += 1
	if args.has("selftest"):
		# Manuset anger bildnummer. Ge det samma simuleringstid även vid hög bildtakt.
		dt = 1.0 / 60.0
		_selftest(frame_n)
	if _seal_thread != null:
		if _seal_thread.is_alive():
			hud.measure_progress(_seal_job.progress())
		else:
			_finish_seal()
	elif preview != null:
		_refresh_preview()
	var world_input: bool = preview == null and not _typing() and not hud.menu_visible() and not hud.window_visible()
	var dir := _move_dir() if view == "floor" and world_input else Vector2.ZERO
	if dir != Vector2.ZERO and not is_remote():
		if hud.flow_id >= 0:
			hud.end_flow()
		stop_watch() # återvänd till spelaren vid rörelse
	if is_remote() and view == "floor" and dir != Vector2.ZERO:
		# i fjärrvy panorerar WASD kameran över utposten medan gubben står kvar
		var pan := dir.normalized() * 24.0 * zoom * dt
		remote_cam = Vector2(clampf(remote_cam.x + pan.x, B.WORLD_X0 + 2.0, B.WORLD_X1 - 2.0), clampf(remote_cam.y + pan.y, B.WORLD_Y0 + 2.0, B.WORLD_Y1 - 2.0))
		dir = Vector2.ZERO
	var player_motion := Vector3.ZERO
	var player_start := _player_pos()
	if args.has("glid"):
		# för mätning: gubben glider så här många rutor i sekunden, t.ex. --glid=-16,0 (bilens fart västerut)
		var gv: PackedStringArray = str(args.glid).split(",")
		s.player += Vector2(float(gv[0]), float(gv[1])) * dt
	var walked := 0.0
	var world_dt := 0.0
	if not halted():
		# Speltidsstatistiken mäter verklig tid. Rörelse och fabrik följer samma klocka.
		# Månfilmen behåller normalt tempo även efter snabbspolning.
		var film: bool = s.flight != null and s.first_landing.is_empty() and hud.expedition_panel.visible
		world_dt = dt * (1 if film else speed)
		s.play_ms += dt * 1000.0
		if s.in_car:
			var ci := _car_input() if view == "floor" and world_input and not is_remote() else Vector2.ZERO
			if dispatch_exit == Vector2.INF:
				s.drive_car(ci.y, ci.x, world_dt)
		else:
			var start: Vector2 = s.player
			s.move_player(dir, world_dt)
			walked = start.distance_to(s.player)
			s.select_nearest_car()
		player_motion = _player_pos() - player_start
		if net.active and not net.is_host:
			# gästen kör stegen när de kommer från värden
			acc = minf(acc + dt, 1.0 / B.TPS)
			for st in net.take_steps():
				_run_cmds(st.cmds)
				s.tick()
				_tick_insyn()
				net.verify(st)
				_send_outbox()
				acc = 0.0
		else:
			acc += world_dt
			var steps := 0
			var sim_t0 := Time.get_ticks_usec()
			# Simuleringen får en tidsbudget per bild. Räcker den inte (stor fabrik på ×2 eller ×4) går spelet
			# hellre lite långsammare än begärt än att bilden hackar: det som inte hanns med släpps.
			var budget: bool = not args.has("selftest")
			while acc >= 1.0 / B.TPS and steps < 40:
				if budget and steps > 0 and Time.get_ticks_usec() - sim_t0 > SIM_BUDGET_USEC:
					acc = minf(acc, 1.0 / B.TPS)
					sim_cut += 1
					break
				var cmds: Array = net.take_cmds() if net.is_host else []
				_run_cmds(cmds)
				s.tick()
				_tick_insyn()
				if net.is_host:
					net.sent_step(cmds)
					_send_outbox()
				acc -= 1.0 / B.TPS
				steps += 1
			if frame_n > 60:
				sim_sum += (Time.get_ticks_usec() - sim_t0) / 1000000.0
	_pf("sim")
	# Markören, terrängen och det som animeras ska utgå från samma kamerabild.
	_update_camera(dt, player_motion)
	_pf("camera")
	hover = _cell_under_mouse(true) if world_input and get_viewport().gui_get_hovered_control() == null else null
	if args.has("hover") and world_input:
		# för skärmbilder: håll muspekaren på en ruta, t.ex. --hover=24,18
		var hxy: PackedStringArray = str(args.hover).split(",")
		hover = Vector2i(int(hxy[0]), int(hxy[1]))
	if drag != null and hover != null:
		drag_to(hover)
	if mouse_down and drag == null and tool.kind == "select" and view == "floor" and hover != null and s.world.at(hover.x, hover.y) == null and (s.ore_at(hover.x, hover.y) != null or s.tree_at(hover.x, hover.y) != ""):
		s.set_mining(hover)
	_handle_events()
	_show_landing()
	_pf("events")
	_rebuild_bench_table()
	_update_port_clash()
	_rebuild_wb_markers()
	_pf("bench")
	world_view.show_arrows = tool.kind != "select" and view == "floor" and (drag == null or drag.kind != "plan")
	world_view.hide_port_names = hud.streamlined() or (drag != null and drag.kind == "plan")
	bench_view.show_arrows = view == "bench"
	bench_view.hide_recipes = view == "bench" and tool.kind in ["belt", "bridge", "splitter", "sorter"]
	world_view.sync()
	bench_view.sync()
	_pf("sync")
	var frac: float = clampf(acc * B.TPS, 0.0, 1.0) if not halted() else 0.0
	world_view.view_rect = _view_rect()
	world_view.ground_corners = ground_corners
	world_view.far_view = zoom >= GridView.FAR_ZOOM and view == "floor"
	bench_view.far_view = view == "bench" and s.bench_level() >= 2 and zoom > 0.66
	var motion_dt := 0.0 if halted() else dt
	# Kameran hoppar mellan två åtskilda platser. Båda simuleringarna
	# fortsätter, men bara den synliga vyn behöver placera ut varorna.
	if view == "bench":
		bench_view.animate(motion_dt, frac)
	else:
		world_view.animate(motion_dt, frac)
	_pf("animate")
	_render_insyn(frac)
	_update_grass(dt, player_motion)
	_pf("grass")
	_update_wear(dt)
	tracks.update(s, world_dt, world_view.view_rect if view == "floor" else Rect2())
	_pf("wear")
	daylight.update(s.tick_n, view == "bench")
	var on := daylight.night > 0.03
	for nl in night_lights:
		if is_instance_valid(nl[0]):
			var lamp: Light3D = nl[0]
			if lamp.visible != on:
				lamp.visible = on
			if on and not is_equal_approx(lamp.light_energy, nl[1] * daylight.night):
				lamp.light_energy = nl[1] * daylight.night
	_animate_landmarks(dt)
	audio.update(dt)
	_pf("light+audio")
	anim_frac = frac
	_update_player(dt, dir, walked)
	_update_car(world_dt)
	_pf("player+car")
	_update_wires()
	_pf("wires")
	_update_robots(dt)
	_pf("robots")
	_update_carriers(dt)
	deliveries.update(self,dt)
	_pf("carriers")
	_update_mall()
	_update_ghost()
	_update_relay_rings()
	_update_haul_ring()
	_pf("ghost+rings")
	hud.update(dt)
	_pf("hud")
	net.update(dt)
	if frame_n > 60:
		var pt: float = (Time.get_ticks_usec() - proc_t0) / 1000000.0
		proc_sum += pt
		proc_max = maxf(proc_max, pt)
	_autosave(dt, proc_t0)
	if args.has("klicka") and frame_n == 30:
		# Sök i hela katalogen även om genvägen ligger på en annan rad.
		for p in hud.palette():
			if p.label.begins_with(str(args.klicka)):
				set_tool(p.tool)
				print("KLICK: ", p.label, " -> verktyg ", tool)
				break
	if args.get("demo") == "insyn" and frame_n == 5:
		toggle_insyn(s.world.at(38, 19))
		toggle_insyn(s.world.at(38, 12))
	elif args.has("insyn") and frame_n == 5:
		# för skärmbilder: öppna insynen i den första hallen, eller i den första containern
		var pick = null
		for e in s.world.entities:
			if e.kind == "instance" and (pick == null or s.module_level(e.module_id) > s.module_level(pick.module_id)):
				pick = e
		if pick != null:
			toggle_insyn(pick)
	if frame_n == 42 and (args.get("demo") == "behov" or (args.has("shot") and args.has("wishes"))) and not hud.window_visible():
		hud.show_storage()
	if args.has("shot") and frame_n == int(args.get("frames", "90")):
		print("PRESTANDA: %d bilder/s, %d ritanrop, %d trianglar" % [Performance.get_monitor(Performance.TIME_FPS), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		print("FÖNSTER: %s" % hud.open_window())
		print("BILDTID: längsta %.1f ms, %d av %d bilder över 20 ms" % [slow_max * 1000.0, slow_n, frame_n - 60])
		print("FART: %.1f steg per bild, budgeten tog slut i %d bilder" % [float(s.tick_n - sim_ticks0) / maxi(1, frame_n - 60), sim_cut])
		print("SKRIPTTID: snitt %.1f ms per bild (därav simulering %.1f ms), längst %.1f ms" % [proc_sum * 1000.0 / maxi(1, frame_n - 60), sim_sum * 1000.0 / maxi(1, frame_n - 60), proc_max * 1000.0])
		for k in _pf_sum:
			print("DEL %-12s snitt %.2f ms, längst %.1f ms" % [k, _pf_sum[k] / 1000.0 / maxi(1, frame_n - 60), _pf_max[k] / 1000.0])
		var img := get_viewport().get_texture().get_image()
		img.save_png(args.shot)
		print("skärmbild: ", args.shot)
		if net.active:
			print(net.stats())
		get_tree().quit()

## Det reglerna själva vill skicka i nätspel (färdiga hackslag).
func _send_outbox() -> void:
	if s.outbox.is_empty():
		return
	var out: Array = s.outbox
	s.outbox = []
	for c in out:
		act(c.op, c.a)

# ---------- självtest (--selftest): spelar början och kör spelets egna funktioner utan mus ----------

var selftest_log := []

func _st(msg: String, ok: bool) -> void:
	selftest_log.append(("ok   " if ok else "FEL  ") + msg)

func _test_hall_picker() -> void:
	var count: int = s.library.size()
	for i in 20:
		var m: Dictionary = s.get_module("m1").duplicate(true)
		m.id = "test%d" % i
		m.name = "Sensor XYZ" if i < 2 else "Test %d" % i
		s.library.append(m)
	hud.refresh_context()
	var picker = hud.hall_picker
	_st("hallen får ett rutnät med produktikoner", picker.grid.columns == 2 and picker.buttons.size() >= 20 and picker.buttons.test0.get_child(0).texture != null)
	hud.focus_search()
	var query: String = B.item_name(s.get_module("m1").versions[-1].card.outputs[0].item)
	picker.search.text = query
	picker.search.text_changed.emit(query)
	_st("sökningen hittar även varan", picker.buttons.test0.visible and picker.buttons.test19.visible)
	picker.search.text = "xyz"
	picker.search.text_changed.emit("xyz")
	_st("namnvarianter kan särskiljas efter filtrering", picker.buttons.test0.visible and picker.buttons.test1.visible and not picker.buttons.test2.visible and picker.buttons.test0.tooltip_text != picker.buttons.test1.tooltip_text)
	picker.buttons.test1.pressed.emit()
	_st("valet markeras utan att bygga om listan", tool.module_id == "test1" and hud.hall_picker == picker and picker.buttons.test1.button_pressed and picker.search.text == "xyz")
	picker.search.text = "zzzzzz"
	picker.search.text_changed.emit("zzzzzz")
	_st("tomt sökresultat får en ledtråd", picker.empty.visible)
	s.library.resize(count)
	hud.refresh_context()
	hud.hall_picker.buttons.m1.pressed.emit()

func _test_library_picker() -> void:
	hud.lib_tab = "container"
	hud.show_library(true)
	var p = hud.lib_picker
	hud.focus_search()
	var product := B.item_name(s.get_module("m1").versions[-1].card.outputs[0].item)
	p.search.text = product
	p.search.text_changed.emit(product)
	_st("biblioteket söker på produkt och visar en vald ritning", p.search.has_focus() and p.buttons.m1.visible and hud._lib_details.find_child("DesignPlan", true, false) != null)
	p.buttons.m1.pressed.emit()
	hud.lib_box.find_child("LibraryTab_hall", true, false).pressed.emit()
	var halls = hud.lib_picker
	var id: String = s.library[-1].id
	_st("hallar har egna ikoner och eget sökfält", halls.buttons.has(id) and not halls.buttons.has("m1") and halls.search.text == "" and halls.buttons[id].get_child(0).texture != null)
	halls.search.text = "zzzzzz"
	halls.search.text_changed.emit("zzzzzz")
	_st("ingen träff döljer byggval för föregående ritning", halls.empty.visible and hud._lib_details.get_child_count() == 0)
	halls.search.text = "provhall"
	halls.search.text_changed.emit("provhall")
	_st("sökningen väljer hallen utan att skapa nya rutor", halls == hud.lib_picker and halls.buttons[id].button_pressed)
	hud.lib_box.find_child("LibraryTab_container", true, false).pressed.emit()
	_st("flikbyte återställer sökning och val", hud.lib_picker.search.text == product and hud.lib_picker.active == "m1")
	hud.lib_box.find_child("LibraryTab_build", true, false).pressed.emit()
	var catalog = hud.lib_picker
	catalog.search.text = B.t("Aluminium refinery")
	catalog.search.text_changed.emit(catalog.search.text)
	_st("byggkatalogen hittar även låsta maskiner", catalog.active == "vatska_raffinaderi" and catalog.buttons.vatska_raffinaderi.get_child(0).texture != null)
	catalog.find_child("BuildAvailable", true, false).pressed.emit()
	_st("byggkatalogen filtrerar efter upplåsning", catalog.buttons.vatska_raffinaderi.visible == s.has_unlock("aluminium"))
	catalog.search.text = ""
	catalog.search.text_changed.emit("")
	catalog.find_child("BuildCategory", true, false).item_selected.emit(1)
	_st("maskinfilter visar pressen och döljer band", catalog.buttons.machine_press.visible and not catalog.buttons.belt.visible)
	hud.lib_box.find_child("LibraryTab_container", true, false).pressed.emit()
	_st("katalogfilter påverkar inte containrarna", hud.lib_picker.search.text == product and hud.lib_picker.active == "m1")
	hud.close_window()

func _test_truck_stops() -> void:
	var start: Vector2 = s.player
	var first: Dictionary = s.world.add(Grid.make_sink(-150, 100, 1, "depot"))
	var second: Dictionary = s.world.add(Grid.make_sink(-150, 106, 1, "depot"))
	first.inv = {"metall":7}
	second.inv = {"metall":7}
	s.player = Grid.storage_center(first) + Vector2.RIGHT
	hud.refresh_context()
	var slot: Button = hud._truck_stock.grid.get_child(0)
	var unload: Button = hud._box_ui.cells.motor
	s.player = Vector2(-158, 100)
	hud.refresh_context()
	_st("ute på vägen visas ryggsäcken och inga lastknappar för lagret", hud._truck_stop == null and hud._truck_stock.bag.visible and not hud._truck_stock.transfer.visible)
	s.player = Grid.storage_center(second) + Vector2.RIGHT
	hud.refresh_context()
	_st("lagerpanelen kommer tillbaka utan ryggsäck", hud._truck_stock.transfer.visible and not hud._truck_stock.bag.visible)
	_st("lastpanelen behåller platserna när bilen byter lager", is_same(slot, hud._truck_stock.grid.get_child(0)) and is_same(unload, hud._box_ui.cells.motor))
	slot.pressed.emit()
	hud.refresh_context()
	_st("samma saldo i nästa lager lastas från rätt plats", first.inv == {"metall":7} and second.inv.is_empty() and slot.disabled and not slot.get_child(0).visible)
	unload.pressed.emit()
	hud.refresh_context()
	_st("skåpets knapp lossar vid det nya stoppet", second.inv == {"motor":20} and not slot.disabled and slot.get_child(0).text == "20")
	s.in_car = false
	hud.refresh_context()
	_st("lastknapparna är undanlagda när föraren kliver ur", not slot.is_visible_in_tree() and hud._truck_stop == null)
	s.in_car = true
	hud.refresh_context()
	_st("samma lastknapp fungerar efter ny påstigning", is_same(slot, hud._truck_stock.grid.get_child(0)) and hud._truck_stop == second and hud._truck_stock.transfer.visible)
	s.truck_load(second.x, second.y, "motor", 20)
	s.truck_unload(second.x, second.y, "metall", 7)
	s.world.remove(second.id)
	s.world.remove(first.id)
	s.player = start
	hud.refresh_context()

func _test_minimap_walk() -> void:
	var start: Vector2 = s.player
	var depot: int = selected_id
	s.player.x -= 2
	_update_camera(1)
	hud._update_mini_content(0.016)
	_st("gång släpper kartans lagerfokus utan att stänga lagret", not hud._mini_haul and selected_id == depot and hud._mini_view.get_center().is_equal_approx(s.player))
	var perspective := zoom_target
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	hud.mini_rect.gui_input.emit(wheel)
	_st("mushjulet ändrar bara minikartan", mini_zoom == Hud.MINI_DEFAULT + 1 and zoom_target == perspective and hud._mini_view.size.x == 168 and not hud._mini_haul)
	for i in [3, 2, 1, 0]:
		if i == 3:
			hud._mini_out.pressed.emit()
		else:
			hud._mini_in.pressed.emit()
		var before: Rect2 = hud._mini_view
		s.player.x -= 1
		_update_camera(1)
		hud._update_mini_content(0.016)
		_st("östra kartkanten rullar vid gång i zoomläge %d" % i, hud._mini_view.position.x < before.position.x - 0.9 and hud._mini_view.size == Vector2(Hud.MINI_SIZES[i]))
	hud._mini_out.pressed.emit()
	s.player = start
	_update_camera(1)

func _test_full_route() -> void:
	adopt(Demo.build("lastrutt"))
	start_route()
	act("truck_load", [38, 30, "stal", 20])
	s.player = Vector2(42.4, 44.5)
	s.car.y = s.player.y
	act("truck_unload", [38, 43, "", 0])
	var recording := route_steps()
	var waiting := {"state":"wait_load", "route":recording, "step":0}
	_st("lastningsstoppet visar vilken vara fordonet väntar på", carrier_status(waiting) == B.t("waiting for %s") % B.item_name("stal").to_lower())
	var stock: Dictionary = s.store
	s.store = {"plat": 26, "motor": 5}
	hud.refresh_context()
	_st("en obetald bärare visar varje brist och linjen kan sparas", hud._route_need != null and hud._route_need.visible
		and hud._route_need.text.contains(B.missing_text({"plat":4, "motor":1})) and hud.context_box.find_child("SaveRoute", true, false) != null)
	s.store = stock
	s.buy_carrier(recording)
	for i in B.CARRIER_MAX - 1:
		s.buy_for_line(1)
	hud.refresh_context()
	var panel = hud.context_box
	var before: Dictionary = s.store.duplicate()
	_st("full flotta erbjuder linje utan fordonsköp", panel.find_child("SaveRoute", true, false) != null and panel.find_child("BuildRouteCarrier", true, false) == null)
	panel.find_child("ManageFleet", true, false).pressed.emit()
	hud.line_page.find_child("ScrapCarrier1", true, false).pressed.emit()
	_st("skrotning under inspelning kräver bekräftelse", hud.confirm.visible and s.carriers.size() == B.CARRIER_MAX)
	hud.confirm.hide()
	hud.confirm.canceled.emit()
	hud.close_window()
	_st("avbruten skrotning behåller inspelning och last", route_steps() == recording and before == s.store)
	panel.find_child("SaveRoute", true, false).pressed.emit()
	var id: int = hud.line_page.line.id
	_st("spara linje öppnar rätt tomma linje", route_rec == null and id != 1 and s.line_members(id).is_empty() and s.store == before)
	hud.line_page.find_child("MoveCarrierHere", true, false).item_selected.emit(1)
	hud.confirm.hide()
	hud.confirm.confirmed.emit()
	_st("en bärare kan flyttas utan köp när alla platser används", s.line_members(id).size() == 1 and s.carriers.size() == B.CARRIER_MAX and s.store == before)
	hud.close_window()

func _test_wind_map() -> void:
	var factory = Demo.floor_phase(false)
	factory.unlocks.erase("vind")
	factory.power_kit = Game.STARTER_POWER.duplicate()
	factory.player = Vector2(29, 20)
	adopt(factory)
	var turbine := {"kind": "power", "ptype": "vind"}
	set_tool(turbine)
	hover = Vector2i(26, 16)
	_update_ghost()
	_st("vindkartan visar öppen mark och effekten", wind_overlay != null and wind_overlay.visible and build_hint.contains("40 kW"))
	s.build("floor", turbine, 26, 16, 0)
	hud.update(0.01)
	hover = Vector2i(30, 16)
	_update_ghost()
	_st("stolpar och verk ser snurran även före nästa simuleringstick", preview_power and hud.map_panel.power.contacts.has(s.world.at(26, 16)))
	_st("vindskugga räknar även tappet hos grannen", build_hint.contains("20 kW") and build_hint.contains(B.t("Net change %+d kW") % 0))
	s.build("floor", turbine, 26, 24, 0)
	hud.update(0.01)
	_update_ghost()
	_st("två startverk följs av hänvisning till forskning", not wind_overlay.visible and build_error and build_hint.contains(B.t("Wind power")) and not preview_power)
	s.remove_at("floor", 26, 16)
	hud.update(0.01)
	_update_ghost()
	_st("rivning ger direkt tillbaka startsnurran", wind_overlay.visible and s.starter_count(turbine) == 1)
	set_tool({"kind": "select"})
	_update_ghost()
	_st("vindkartan försvinner med verktyget", not wind_overlay.visible and not preview_power)

func _test_preflight() -> void:
	hud.close_window()
	adopt(Demo.finale(true))
	var page = hud.expedition_panel
	hud.show_expedition(true)
	_st("lastningen visar återstående tid före automatisk avfärd", page.clock.text == B.t("%s left") % "2:00" and page.body.visible and hud.frame.visible and s.flight == null)
	for it in B.EXPEDITION:
		s.payload[it] = range(s.payload_goal(it))
	s.store.stal = 510
	s.flow_hold = B.LOAD_TICKS - 1
	s.tick_n += 4
	page.refresh()
	_st("alla tre köerna räcker före sista steget", page.title.text == B.t("All cargo received") and page.next_orders.visible and page.clock.text == B.t("%s left") % "0:01")
	var before: String = s.to_text()
	page.next_orders.pressed.emit()
	var book = hud.industry_panel
	var steel = book._stocks.filter(func(field): return field.item == "stal")
	_st("förhandstitt med lager och ryggsäck utan att ta uppdraget", book.visible and book.find_child("Accept1", true, false) == null
			and book.find_child("Recipe_drivcell", true, false) != null and steel.size() == 1
			and steel[0].label.text.contains(B.t("Backpack %d") % 510) and steel[0].label.text.contains("✓") and before == s.to_text())
	book.find_child("BackToCargo", true, false).pressed.emit()
	_st("tillbaka till lasten och F4 öppnar samma förhandstitt", page.visible and hud.page_shortcut(KEY_F4) and book.visible)
	s.tick()
	_show_landing()
	_st("månlandningen tar över från förhandstitten", page.visible and not book.visible and page.finale.visible and not hud.page_shortcut(KEY_F4))
	hud.close_window()

func _test_steady_production() -> void:
	adopt(Demo.build("navigator"))
	hud._update_texts()
	var panel = hud.production_panel
	var base = panel.base
	_st("en navigator visar första delen som saknas", hud.step_kind == "set" and hud.step_target == "laser" and hud.step_text.text.count("0/1") == 1 and hud.step_text.text.count("1/1") == 2)
	hud.step_button.pressed.emit()
	_st("delmålet öppnar laserns recept", hud.book_visible() and hud.book_item == "laser")
	hud.close_window()
	s.store.merge({"laser":1, "sensor":1, "tryckkarl":1}, true)
	hud._update_texts()
	_st("en komplett sats öppnar navigatorn", hud.step_target == "navigator" and not hud.step_text.text.contains("0/1"))
	var notice = hud.notice
	notice._sync_world()
	s.production.repeats = {"wafer":true}
	notice._offer()
	_st("andra omgången erbjuder frivillig basproduktion", notice.kind == "repeat" and notice.item == "wafer")
	notice.link.pressed.emit()
	_st("rådet leder till rätt vara utan dolda recept", panel.visible and base.visible and base.item == "wafer" and base.rows.has("stal") and not base.rows.has("manlandare"))
	panel.search.text = "xyz"
	panel.search.text_changed.emit("xyz")
	_st("inget sökresultat visar inga gamla lagerregler", base.item == "" and base.stores.is_empty())
	panel.open_base("navigator")
	var depot = s.world.at(48,17)
	var mid: String = s.world.at(42,16).module_id
	var count: int = s.containers().size()
	var unit = s.world.at(42,16)
	_st("basproduktion visar kapacitet och verkliga inportar", base.chain.line_id == unit.id and base.chain.capacity > 0 and not base.chain.inputs.is_empty())
	var chain = base.chain
	panel.refresh(true)
	_st("salduppdatering bygger inte om matningen", is_same(chain, base.chain))
	base.body.find_child("TraceBelts", true, false).pressed.emit()
	_st("följ banden går till exakt rätt kopia", not hud.window_visible() and hud.flow_id == unit.id)
	hud.end_flow()
	panel.open_base("navigator", unit.id)
	_st("följer utgången till rätt lager utan att välja råvarulagren", base.stores.keys() == [depot.id] and not depot.has("fill_to"))
	if base.stores.has(depot.id):
		base.stores[depot.id].pick.item_selected.emit(1)
		_st("valet ändrar bara påfyllningen", depot.fill_to.navigator == 20 and depot.per_min == 4 and base.stores[depot.id].count.text == "0 / 20")
		base.stores[depot.id].pick.item_selected.emit(0)
		_st("målet kan tas bort igen", not depot.has("fill_to"))
	base.body.find_child("Design_" + mid, true, false).pressed.emit()
	_st("rätt ritning i biblioteket", hud.library_visible() and hud.lib_picker.active == mid)
	hud.close_window()
	panel.open_base("navigator")
	base.body.find_child("Place_" + mid, true, false).pressed.emit()
	_st("ställ ut väljer ritningen utan kostnad eller automatbygge", tool.kind == "copy" and tool.module_id == mid and s.containers().size() == count and not hud.window_visible())
	set_tool({"kind":"select"})
	s.order_idx = 7
	hud._update_texts()
	_st("lastens första minut leder till expeditionen", hud.step_kind == "cargo" and hud.step_text.text.contains(B.t("Minute %d · Still needed") % 1))
	hud.step_button.pressed.emit()
	_st("lastklick öppnar expeditionen", hud.expedition_panel.visible)
	hud.close_window()
	_test_stock_watch(depot)

func _test_stock_watch(depot: Dictionary) -> void:
	selected_id = depot.id
	hud.show_storage()
	var page = hud.storage_panel
	var watch = hud.stock_watch
	var before: int = s.checksum()
	page.find_child("TrackStock", true, false).pressed.emit()
	var row = page.watch_editor.get_child(1)
	var choice: OptionButton = row.get_child(0)
	for idx in choice.item_count:
		if choice.get_item_text(idx) == B.item_name("plat"):
			choice.select(idx)
			choice.item_selected.emit(idx)
	var n := int(depot.inv.get("plat", 0))
	row.get_child(1).value = n + 2
	row.get_child(2).pressed.emit()
	_st("lokal bevakning ändrar inga lagerregler", not hud.window_visible() and watch.visible and watch.item == "plat" and watch.target == n + 2 and s.checksum() == before)
	var advice := advisor_on
	set_advisor(false)
	hud._fit_factory_panel(720)
	_st("lagerbevakning finns kvar utan råd ovanför kundorder", watch.is_visible_in_tree() and hud.monitoring.is_ancestor_of(watch) and not hud.advisor.visible)
	Grid.inv_add(depot, "plat", 1)
	watch.refresh()
	_st("bevakningen följer bara valt saldo", not watch.notified and watch.bar.value == n + 1)
	hud._fit_factory_panel(350)
	_st("på låg skärm visar genvägen varan och saldot", watch.shortcut.is_visible_in_tree() and not watch.is_visible_in_tree() and watch.shortcut.icon == watch.jump.icon and watch.shortcut.text == "%d/%d" % [n + 1, n + 2])
	Grid.inv_add(depot, "plat", 1)
	watch.refresh()
	_st("lagerbesked vid uppnått mål", watch.notified and watch.jump.text.contains(B.t("Target reached")) and watch.shortcut.text == "%d/%d" % [n + 2, n + 2])
	var log_size: int = hud.msg_log.size()
	Grid.inv_add(depot, "plat", 1)
	var origin: Vector2 = s.player
	watch.shortcut.pressed.emit()
	_st("genvägen till lagret fungerar med råden avstängda", selected_id == depot.id and not issue_focus.is_empty())
	stop_watch()
	hud._fit_factory_panel(720)
	watch.jump.pressed.emit()
	_st("visa lagret utan att flytta spelaren eller upprepa beskedet", selected_id == depot.id and not issue_focus.is_empty() and origin == s.player and hud.msg_log.size() == log_size)
	stop_watch()
	s.world.remove(depot.id)
	watch.refresh()
	hud._fit_factory_panel(350)
	_st("rivning avslutar bevakningen", not watch.visible and watch.target == 0 and not watch.shortcut.is_visible_in_tree())
	set_advisor(advice)

func _test_optics() -> void:
	adopt(Demo.floor_phase())
	s.order_idx = 6
	s.unlocks.append_array(["kol", "kristall", "smaltverk", "slipverk", "sol", "recipe:tryckkarl", "recipe:laser", "ugn", "recipe:kretskort", "recipe:sensor"])
	s.store = {"laser":2, "sensor":5, "kretskort":10}
	hud._update_texts()
	_st("beställningen leder till delarna före navigatorforskningen", hud.step_kind == "recipe" and hud.step_target == "navigator")
	hud.step_button.pressed.emit()
	var plan = hud.optics_plan
	_st("optikplanen visar båda serierna och det gemensamma kortbehovet", hud.book_item == "navigator" and plan.cells.laser.amount.text == "2/10" and plan.supplies.kretskort.text.contains("10 / 13"))
	var before: int = s.checksum()
	plan.supplies.kretskort.pressed.emit()
	var base = hud.production_panel.base
	_st("kretskorten leder vidare till båda kända monteringarna", base.visible and base.item == "kretskort" and base.find_child("Next_laser", true, false) != null and base.find_child("Next_sensor", true, false) != null)
	hud.show_book(true, "navigator")
	s.store.sensor = 10
	hud._refresh_recipe_plan()
	_st("en färdig serie kräver inga fler wafers", not plan.supplies.wafer.visible and plan.supplies.kretskort.text.contains("10 / 8"))
	s.store.sensor = 5
	plan.project.pressed.emit()
	_st("forskningsknappen väljer Navigator utan att starta eller dra material", hud.research_visible() and hud.research_sel == "navigator" and s.checksum() == before)
	hud.close_window()
	s.store.sensor = 10
	s.store.laser = 10
	hud._update_texts()
	_st("med alla delar går beställningen direkt till forskning", hud.step_kind == "research" and hud.step_target == "navigator")

func _test_order_pace() -> void:
	_test_optics()
	adopt(Demo.build("navigator"))
	hud._update_texts()
	var plan = hud.assembly_plan
	_st("materialet till slutmontering syns utan uppdragstext", plan.strip.visible and plan.counters.sondmodul.text == "20/20" and plan.counters.navigator.text == "0/10")
	plan.counters.navigator.pressed.emit()
	_st("navigatorns plan visar bristen på linser", hud.book_item == "navigator" and plan.locate.visible and plan.hint.text.to_lower().contains(B.item_name("lins").to_lower()))
	plan.locate.pressed.emit()
	_st("genvägen till stoppet markerar linsbandets lucka", not hud.window_visible() and issue_focus.get("pos") == Vector3(32.5, 0, 12.5))
	stop_watch()
	s.build("floor", {"kind":"belt"}, 32, 12, 1)
	for i in 106 * B.TPS:
		s.tick()
	hud._update_texts()
	_st("sidokundens mätare förklarar nästa leverans", hud.side_orders.get_parsed_text().contains(B.t("Due at dock in %d s") % s.flow_forecast(s.current_side_order(), s.side_hold).seconds))
	plan.counters.navigator.pressed.emit()
	_st("reparerad linje visar lagret och rätt inställd takt", not plan.locate.visible and plan.warehouse.text == B.t("Show storage") and plan.stock.text.contains("4/min"))
	_st("leverans och tillverkning visas separat", plan.dock.text.contains("4/4") and plan.amounts.navigator.amount.text == "6/4" and not plan.set_rate.visible)
	var buffer = s.world.at(48, 17)
	s.lager_rate(48, 17, 0)
	plan.refresh(hud)
	_st("rätt kajtakt kan väljas när lagret ger full fart", plan.set_rate.visible)
	Grid.inv_add(buffer, "trad", 1)
	plan.set_rate.pressed.emit()
	_st("ny vara i lagret mellan visning och klick stoppar ändringen", buffer.per_min == 0 and not plan.set_rate.visible)
	buffer.inv.erase("trad")
	s.tick_n += B.TPS
	plan.refresh(hud)
	plan.set_rate.pressed.emit()
	_st("dosering i planen ändrar rätt lager med ett klick", buffer.per_min == 4 and not plan.set_rate.visible and plan.stock.text.contains("4/min"))
	plan.warehouse.pressed.emit()
	_st("visa lagret markerar rätt byggnad", selected_id == s.world.at(48, 17).id and not hud.window_visible())
	stop_watch()
	s.order_idx = 5
	s.flow_buckets.sondmodul = []
	s.flow_buckets.sondmodul.resize(60)
	s.flow_buckets.sondmodul.fill(0)
	s.flow_buckets.sondmodul[0] = 1
	s.flow_buckets.sondmodul[12] = 5
	s.flow_hold = 3 * B.TICKS_PER_MIN - 1
	s.tick_n = B.TPS - 1
	hud._update_texts()
	_st("en enda sekund kvar och en modul behövs", hud.order_label.get_parsed_text().contains(B.t("Due at dock in %d s") % 1))
	s.tick()
	hud._update_texts()
	_st("omstarten förklarar fallet till fem utan att avrunda upp tiden", hud.order_label.get_parsed_text().contains(B.t("Timer reset after %s at %d/%d") % ["2:59", 5, 6]))
	s.unlocks.erase("recipe:navigator")
	hud._update_texts()
	_st("endast upplåsta produkter visas i räknaren", not plan.counters.navigator.visible and plan.counters.sondmodul.visible)
	plan.counters.sondmodul.pressed.emit()
	_st("spara moduler utan att avslöja nästa recept", plan.stock.text.contains("20/20") and not plan.stock.text.contains(B.item_name("navigator")))
	plan.warehouse.pressed.emit()
	_st("välj lager väljer verktyget utan att bygga", tool.kind == "lager" and not hud.window_visible())
	s.unlocks.append("slutmontering")
	hud._update_texts()
	_st("färdig forskning tar bort behovet från panelen", not plan.strip.visible)

func _test_motor_sandbox() -> void:
	adopt(Demo.floor_phase())
	hud._update_texts()
	hud.step_button.pressed.emit()
	var plan = hud.motor_plan
	_st("motorordern visar ett enda tips med frivilliga exempel", hud.book_visible() and hud.book_item == "motor"
		and plan.heading.text.contains("45") and not plan.status.text.contains("138") and not plan.details.visible)
	plan.toggle.pressed.emit()
	hud.update(0.2)
	_st("uträkningarna finns kvar efter uppdatering", plan.details.visible and plan.copies.text.contains("48/min") and plan.storage.text.contains("138"))
	plan.toggle.pressed.emit()
	var original: String = s.to_text()
	var old_pause := paused
	hud.book_right.find_child("TryMotors", true, false).pressed.emit()
	var test = hud.motor_test
	_st("sandlådan öppnar en färdig linje utan att starta den", test != null and not test.running and test.lines == 1 and test.less.disabled and halted())
	if test == null:
		hud.close_window()
		return
	var world_speed := speed
	test.find_child("Speed1", true, false).pressed.emit()
	test.run.pressed.emit()
	test._process(0.05)
	_st("provet kan följas i normal takt utan att ändra spelets fart", test.test_speed == 1 and speed == world_speed)
	test.find_child("Speed6", true, false).pressed.emit()
	test.run.pressed.emit()
	var frozen: int = test.stage.grid.transport_tick()
	test._process(0.1)
	_st("paus stoppar även ett prov före första motorn", not test.running and test.stage.grid.transport_tick() == frozen and test.run.text == B.t("Resume"))
	for i in range(1, 5):
		if i > 1:
			test.more.pressed.emit()
		test.run.pressed.emit()
		for j in 145:
			test._process(0.1)
		_st("antal provlinjer %d ger rätt antal vid utporten" % i, test.finished and test.output == 12 * i and test.elapsed == B.TICKS_PER_MIN)
	_st("fyra provlinjer räcker till kajens takt", test.more.disabled and test.output > Hud.MotorPlan.ORDER.amount)
	test.less.pressed.emit()
	_st("ändra antalet nollställer mätningen", test.lines == 3 and not test.started and test.output == 0)
	test.back.pressed.emit()
	_st("sandlådan lämnar hela sparläget och pausvalet orörda", s.to_text() == original and paused == old_pause and hud.motor_test == null and hud.book_details.is_visible_in_tree() and not plan.details.visible)
	hud.close_window()
	adopt(Demo.build("motorstart"))
	_enter_bench(true)
	hud._update_texts()
	var board = s.bench.grid
	hud.step_button.pressed.emit()
	_st("första motorbeställningen öppnar sandlådan direkt från bänken", hud.step_button.visible and hud.motor_test != null and hud.motor_test._order_id == 3)
	hud.show_map(true)
	_st("sidbyte avslutar provet och behåller den egna bänken", hud.motor_test == null and hud.page_speed.visible and view == "bench" and s.bench.grid == board)
	hud.close_window()
	_leave_bench()

func _test_engineering() -> void:
	adopt(Demo.floor_phase())
	hud.show_book(true, "motor")
	hud.update(0.01)
	var link = hud.book_right.find_child("EngineeringChallenge", true, false)
	if link:
		link.pressed.emit()
	var run = hud.context_box.find_child("TestMotorLine", true, false)
	_st("motorreceptet öppnar provet på ritbordet", view == "bench" and Game.Engineering.active(s) and run != null)
	if run == null:
		hud.close_window()
		return
	run.pressed.emit()
	if _seal_job != null: _finish_seal()
	var score = hud.context_box.find_child("MotorScore", true, false)
	var advice = hud.context_box.find_child("MotorAdvice", true, false)
	_st("omprovet visar både 20/24 och trådbehovet", score != null and score.text.contains("20/24") and advice != null and advice.text.contains("72"))
	hud.context_box.find_child("ResetChallenge", true, false).pressed.emit()
	_st("återställ kräver bekräftelse", hud.confirm.visible and s.engineering.has("report"))
	hud.confirm.hide()
	hud._confirm_cb.call()
	_st("återställt prov saknar gammalt mätvärde", not s.engineering.has("report") and Game.Engineering.active(s))
	hud.context_box.find_child("BuildHints", true, false).pressed.emit()
	_rebuild_bench_table()
	hud.context_box.find_child("HintTool", true, false).pressed.emit()
	left_press(Vector2i(1, 5))
	cancel_pointer()
	hud.refresh_context()
	_st("byggtips placerar ett dragverk via vanliga verktyget", motor_hints and s.bench.grid.at(1, 5) != null)
	hud.context_box.find_child("PauseChallenge", true, false).pressed.emit()
	_st("paus återställer vanliga ritbordet", not Game.Engineering.active(s) and not motor_hints and s.bench.frame == Vector2i(10, 8))
	hud.show_research(true)
	hud.update(0.01)
	var resume = hud.research_box.find_child("EngineeringChallenge", true, false)
	if resume:
		resume.pressed.emit()
	_st("återuppta från forskning med dragverket kvar", Game.Engineering.active(s) and s.bench.grid.at(1, 5) != null)
	if not Game.Engineering.active(s):
		hud.close_window()
		return
	for p in [[2,5,1], [3,5,1], [4,5,0], [4,4,0], [4,3,0]]:
		act("build", ["bench", {"kind":"belt"}, p[0], p[1], p[2]])
	do_seal()
	if _seal_job != null: _finish_seal()
	_st("godkänt prov väljer den nya containern ute i världen", view == "floor" and tool.get("module_id") == "m2" and s.engineering.get("rate") == 24)
	_st("Motorpar går att välja efter provet", hud._recipe_options().any(func(r): return r[0] == "motor_par"))

func _test_fieldwork() -> void:
	adopt(Demo.build("faltforskning"))
	hud.refresh_context()
	_st("provstationen är åtkomlig vid ratten", hud.field_vehicle != null and hud.field_vehicle.action.visible)
	if hud.field_vehicle == null:
		return
	hud.field_vehicle.action.pressed.emit()
	for i in 50:
		s.tick()
	hud._focus_research("aluminium")
	hud.update(0.01)
	_st("F visar borrningen och väntar med prototypen", hud.field_project != null and hud.field_project.meter.value == 10 and hud.research_detail.find_child("OpenPrototype", true, false) == null)
	hud.close_window()
	for i in 50:
		s.tick()
	s.player = B.PLAYER_START
	s.car.x = s.player.x
	s.car.y = s.player.y
	hud.refresh_context()
	hud.field_vehicle.action.pressed.emit()
	hud._focus_research("aluminium")
	hud.update(0.01)
	var place = hud.research_detail.find_child("OpenPrototype", true, false)
	_st("föraren får veta att man behöver kliva ur bilen", place != null and place.disabled and place.text.contains("(G)"))
	hud.close_window()
	switch_car()
	hud._focus_research("aluminium")
	hud.update(0.01)
	place = hud.research_detail.find_child("OpenPrototype", true, false)
	if place != null and not place.disabled:
		place.pressed.emit()
	_st("efter hemkomsten går det att välja raffinaderiet", tool.get("prototype") == "aluminium" and tool.get("vt") == "raffinaderi" and not hud.research_visible())
	hud.close_window()

func _test_apprentice_ideas() -> void:
	adopt(Demo.build("ideer"))
	hud.show_robots(true)
	var panel = hud.rob_panel.idea_panel
	_st("idéerna visar upphov och pågående arbete", panel.visible and panel.cards.robot2.progress.text.contains("20/20") and panel.cards.sele.progress.text.contains("3/3") and panel.cards.mall.progress.text.contains("0/5"))
	panel.cards.mall.button.pressed.emit()
	hud.update(0.01)
	_st("en idé på väg är frivillig och kan inte användas i förväg", hud.idea_progress != null and hud.idea_progress.text.contains("0/5") and hud.research_detail.find_child("ApplyIdea", true, false) == null)
	hud.show_robots(true)
	panel.cards.robot2.button.pressed.emit()
	hud.update(0.01)
	var use = hud.research_detail.find_child("ApplyIdea", true, false)
	_st("idén öppnar rätt projekt med besparingen i delar", hud.research_sel == "robot2" and use != null and use.text.contains("6") and use.text.contains("2"))
	if use != null:
		use.pressed.emit()
	hud.update(0.01)
	_st("valt pris på kortet och inget nytt erbjudande", s.ideas.robot2.used and hud.research_cards.robot2.tooltip_text.contains("24") and hud.research_detail.find_child("ApplyIdea", true, false) == null)
	s.start_research("robot2")
	hud.update(0.01)
	hud.workshop_deliver.pressed.emit()
	hud.update(0.01)
	_st("leveransknappen och mätaren använder samma pris", s.workshop == {"motor":24, "kretskort":8} and hud.research_paid_label.text.contains("24/24") and hud.research_paid_label.text.contains("8/8"))
	hud.close_window()
	for i in 200:
		s.tick()
		if s.robots[0].experience.has("mall"):
			break
	selected_robot = 1
	hud.refresh_context()
	_st("lärlingens egen räknare visar första färdiga bygget", hud._robot_readout.text.contains("1/5"))
	var chip = hud.context_box.find_child("Idea_sele", true, false)
	if chip != null:
		chip.pressed.emit()
	hud.update(0.01)
	_st("genvägen hos lärlingen öppnar förslaget även när förkunskapen saknas", chip != null and hud.research_sel == "sele" and hud.research_detail.find_child("ApplyIdea", true, false) != null)
	hud.close_window()
	selected_robot = -1

func _test_tool_unlocks() -> void:
	var factory = Demo.floor_phase()
	factory.unlocks.erase("bridge")
	factory.unlocks.erase("lager")
	adopt(factory)
	var option = hud._recipe_picker("motor", func(_r): pass)
	var recipes: Array = hud._recipe_options()
	var icons_ok: bool = option.item_count == recipes.size() and option.selected >= 0
	for i in recipes.size():
		var item: String = B.RECIPES[recipes[i][0]].output
		icons_ok = icons_ok and option.get_item_icon(i) == hud.item_icon(item)
	_st("receptväljaren visar varuikoner även för alternativa recept", icons_ok)
	option.free()
	var picker = hud.tool_picker
	var slots: Array = picker.slots.map(func(p): return p.id)
	var depot := slots.find("@store")
	var bridge := slots.find("@belt")
	_st("tre byggrader, tio fasta platser med band och fördelning", slots.size() == 10 and picker.slots[bridge].options.size() == 2 and picker.slots[2].id == "@split")
	picker._toggle_group(bridge)
	_st("bron visas låst i bandgruppen", picker.list.get_child(1).disabled)
	picker.hide()
	_st("lager är låst före forskningen", hud.tools_box.get_child(depot).disabled)
	hud.show_research(true)
	s.start_research("bro")
	s.queue_research("lager")
	hud.update(0.01)
	_st("visa verkstad finns på avstånd", hud.workshop_locate.visible and not hud.workshop_deliver.visible)
	var before: Vector2 = s.player
	hud.workshop_locate.pressed.emit()
	_st("visa verkstad flyttar endast kameran", issue_focus.get("id") == s.workbench().id and s.player == before and not s.near_workbench())
	left_press(B.WORKBENCH_POS + Vector2i(2, 1))
	_st("klick på verkstaden visar aktiv forskning", hud.research_visible() and hud.research_sel == "bro")
	stop_watch()
	s.player = B.PLAYER_START
	hud.update(0.01)
	_st("inlämning finns vid garaget", hud.workshop_deliver.visible and not hud.workshop_deliver.disabled)
	hud.workshop_deliver.pressed.emit()
	hud.update(0.01)
	_st("leveransknappen lämnar rätt mängd", s.workshop.get("plat") == 40 and hud.workshop_deliver.disabled)
	for i in 200:
		s.tick()
	hud.update(0.01)
	_st("verkstaden inväntar provet före Lager", s.research_state("bro") == "trial" and not s.has_unlock("bridge") and s.research_queue == ["lager"])
	hud._focus_research("lager")
	var waiting = hud.research_detail.find_child("ShowPrerequisite", true, false)
	if waiting != null:
		waiting.pressed.emit()
	_st("kön visar rätt prov när en förutsättning saknas", waiting != null and hud.research_sel == "bro")
	var place = hud.research_detail.find_child("OpenPrototype", true, false)
	_st("prototypen kan hämtas direkt i trädet", place != null)
	if place != null:
		place.pressed.emit()
		_st("provet går att placera i världen", tool.get("prototype") == "bro" and not hud.research_visible())
		left_press(Vector2i(15, 18))
		_handle_events()
		s.build("floor", {"kind":"belt"}, 16, 18, 1)
		s.build("floor", {"kind":"belt"}, 15, 19, 2)
		hud.refresh_context()
		var send = hud.context_box.find_child("SendTestPlates", true, false)
		_st("ett klick väljer bron och visar provknappen", send != null and selected_id == s.trials.bro.unit)
		if send != null:
			send.pressed.emit()
		for i in 30:
			s.tick()
		hud.show_research(true)
		hud.update(0.01)
	_st("bandbron öppnas efter provet medan lager forskas fram", s.tool_unlocked(picker.slots[bridge].options[1].tool) and hud.tools_box.get_child(depot).disabled and s.research_active == "lager")
	_st("leveransraden följer nästa projekt", hud.workshop_project == "lager" and not hud.workshop_deliver.disabled)
	hud.workshop_deliver.pressed.emit()
	for i in 150:
		s.tick()
	hud.update(0.01)
	hud.show_research(false)
	var button: Button = hud.tools_box.get_child(depot)
	_st("köad lagerforskning ersätter låst med byggkostnaden", not button.disabled and not button.text.contains(B.t("locked")) and button.tooltip_text.contains(B.cost_label(s.tool_cost({"kind": "lager"}))))
	hud.update(0.31)
	_st("verktygsraden återanvänds när ingen ny rättighet tillkommit", hud.tools_box.get_child(depot) == button)
	button.pressed.emit()
	_st("lager kan väljas direkt efter forskningen", tool.kind == "lager")
	picker._toggle_group(depot)
	var more = picker.list.find_child("WarehouseResearch", true, false)
	_st("lagergruppen kan visa återstående forskning före centrallagret", more != null and not more.disabled and more.tooltip_text.contains(B.t("Freight vehicles")))
	if more != null:
		more.pressed.emit()
		_st("länken öppnar Godsfordon utan att starta det", hud.research_visible() and hud.research_sel == "lastbil" and s.research_active == "")
		hud._focus_research("lager")
		var jump = hud.research_detail.find_child("WarehouseReward", true, false)
		if jump != null:
			jump.pressed.emit()
		_st("färdigt lager leder till Godsfordon i en annan gren", jump != null and hud.research_sel == "lastbil")
	s.finish_research("lastbil")
	hud.update(0.01)
	hud.show_research(false)
	_st("centrallager finns i lagergruppen utan att något flyttas", picker.slots.map(func(p): return p.id) == slots and picker.slots[depot].options.any(func(p): return p.tool.kind == "central") and tool.kind == "lager")
	hud._focus_research("lastbil")
	var reward = hud.research_detail.find_child("WarehouseReward", true, false)
	if reward != null:
		reward.pressed.emit()
	_st("båda projekten låser upp val av centrallager utan att bygga det", reward != null and not hud.research_visible() and tool.kind == "central" and not s.depots().any(func(d): return d.has("hub")))
	_st("lagergruppen ligger över minikartan", picker.get_index() > hud.mini_panel.get_index())
	picker.activate(1)
	picker.activate(1)
	_st("samma tangent öppnar bandgruppen", picker.visible and not picker.editing and not picker.list.get_child(1).disabled)
	picker.list.get_child(1).pressed.emit()
	_st("gruppen minns bandbro", tool.kind == "bridge" and not picker.visible and picker.slots[1].choice.tool.kind == "bridge")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.shift_pressed = true
	var before_zoom := zoom_target
	_unhandled_input(wheel)
	_st("skift och hjul byter rad utan zoom eller verktygsbyte", tool_rows.index("floor") == 1 and zoom_target == before_zoom and tool.kind == "bridge")
	hud.show_research(true)
	_unhandled_input(wheel)
	_st("forskningen behåller sitt hjul", tool_rows.index("floor") == 1 and zoom_target == before_zoom)
	hud.show_research(false)
	picker.open_editor(1,1)
	picker.assign("lager")
	picker.activate(1)
	_st("egen genväg på rad två", tool.kind == "lager" and tool_rows.rows.floor[0][1] == "@belt" and tool_rows.rows.hall[1][1] == "belt")
	picker.open_editor(1)
	picker._reset()
	picker.step(2)
	_st("återställ plats och växla förbi sista raden", tool_rows.rows.floor[1][1] == "belt" and tool_rows.index("floor") == 0)
	adopt(Game.new_game())
	var buttons = hud.tools_box
	_st("två verktyg och nästa upplåsning ute vid garaget", picker.garage and buttons.get_child_count() == 10 and buttons.get_children().filter(func(b): return b.visible).size() == 3 and buttons.get_child(2).tooltip_text.contains(B.t("Drill")))
	s.order_count = 6
	var old_select = buttons.get_child(0)
	hud.update(0.35)
	_st("plåträkningen ändrar inte knapparna", picker.next_count.text.begins_with("6/10") and buttons.get_child(0) == old_select)
	picker.reveal.pressed.emit()
	_st("visa alla tar fram tio platser", not picker.garage and buttons.get_children().all(func(b): return b.visible))
	picker.reveal.pressed.emit()
	picker.step(1)
	_st("rad två lämnas i fred under bänkfasen", not picker.garage and not picker.reveal.visible)
	picker.step(-1)
	tool_rows.assign("floor", 3, "belt")
	hud.refresh_tools()
	_st("ett eget val på rad ett tar företräde", not picker.garage and picker.slots[3].id == "belt")
	tool_rows.reset("floor", 3)
	hud.refresh_tools()
	_enter_bench(true)
	_st("bänken har en press och ett dragverk utan dubbel maskinmeny", picker.garage and buttons.get_child(3).visible and buttons.get_child(4).visible and not buttons.get_child(6).visible)
	picker.activate(3)
	_st("fyran väljer pressen", tool.get("mtype") == "press")
	_leave_bench()
	s.order_count = s.current_order().amount
	s._tick_orders()
	hud.update(0.01)
	_st("första ordern låser upp borren direkt", buttons.get_child(3).visible and not buttons.get_child(3).disabled)
	picker.activate(3)
	_st("fyran väljer borren på marken och visar nästa två verktyg", tool.kind == "drill" and buttons.get_child(2).tooltip_text.contains(B.t("Assembler")))
	s.order_count = s.current_order().amount
	s._tick_orders()
	hud.update(0.01)
	_st("efter tråden är delaren valbar och förseglingen nästa mål", not buttons.get_child(2).disabled and buttons.get_child(4).tooltip_text.contains(B.t("Sealing")))

func _test_first_drill() -> void:
	var picker = hud.tool_picker
	var shortcut = hud.drill_button
	tool_rows.switch("floor", 1)
	tool_rows.switch("bench", 2)
	adopt(_fresh_game())
	_st("nytt spel börjar med startverktygen på rad ett", picker.garage and picker.buttons[0].button_pressed and not shortcut.visible)
	_enter_bench(true)
	_st("starten på bänken har också första raden", picker.garage and picker.buttons[0].button_pressed)
	_leave_bench()
	picker.switch_to(1)
	var old_world = s
	adopt(old_world)
	_st("en omladdning behåller aktiv rad", picker.buttons[1].button_pressed)
	_enter_bench(true)
	s.store.plat = 10
	s.order_count = s.current_order().amount
	s._tick_orders()
	hud.refresh_all()
	_st("bänken erbjuder vägen ut och visar trådbrist, inte pressens tangent", shortcut.visible and shortcut.text.contains(B.t("Go outside and select drill")) and shortcut.text.contains(B.missing_text({"trad":4})) and not shortcut.text.contains(B.t("Key %d") % 4))
	_leave_bench()
	picker.buttons[0].mouse_entered.emit()
	_st("rad två visar rätt genväg efter upplåsning", picker.buttons[1].button_pressed and picker.buttons[0].tooltip_text.contains(B.t("Drill")) and shortcut.text.contains(B.t("Row %d") % 1) and shortcut.text.contains(B.t("Key %d") % 4))
	s.store.trad = 4
	_enter_bench(true)
	var stock = s.store.duplicate()
	shortcut.pressed.emit()
	_st("ett klick väljer borren ute i världen utan att bygga", view == "floor" and tool.kind == "drill" and picker.buttons[0].button_pressed and hud.tools_box.get_child(3).button_pressed and not shortcut.visible and s.store == stock and not s.has_drill())
	set_tool({"kind":"select"})
	tool_rows.assign("floor", 3, "")
	picker.switch_to(2)
	tool_rows.assign("floor", 9, "drill")
	picker.switch_to(1)
	_st("flyttad borr visar den egna raden och tangenten", shortcut.text.contains(B.t("Row %d") % 3) and shortcut.text.contains(B.t("Key %d") % 0))
	shortcut.pressed.emit()
	_st("genvägen följer den egna raden", tool.kind == "drill" and picker.buttons[2].button_pressed and hud.tools_box.get_child(9).button_pressed)
	tool_rows.reset("floor", 9)
	set_tool({"kind":"select"})
	_st("utan genväg visas inget felaktigt radnummer", shortcut.text == B.t("Select drill"))
	shortcut.pressed.emit()
	_st("utan genväg går borren att välja utan att skriva över en plats", tool.kind == "drill" and not tool_rows.rows.floor[2].has("drill"))
	set_tool({"kind":"select"})
	s.world.add(Grid.make_drill(23, 14, 1, "metall"))
	hud._update_texts()
	_st("hjälpen försvinner med första utplacerade borren", not shortcut.visible)
	picker.switch_to(0)
	tool_rows.reset("floor", 3)

func _test_garage_advice() -> void:
	adopt(Demo.build("motorstopp"))
	_enter_bench()
	hud._update_texts()
	var guide = hud.advisor
	var bend := Vector2i(5, 1)
	var before: Dictionary = s.store.duplicate()
	guide.action.pressed.emit()
	_st("visa stopp väljer band och riktning utan att bygga", tool.kind == "belt" and hud.flow_overlay.guided_belt(bend) and belt_heading(bend) == 2 and s.bench.grid.at(5,1).rot == 1)
	left_press(bend)
	cancel_pointer()
	hud.flow_overlay.refresh(0.0)
	_st("ett klick vrider plåtbandet gratis och släcker markeringen", s.store == before and s.bench.grid.at(5,1).rot == 2 and not hud.flow_overlay.guided_belt(bend))
	undo_remove()
	_st("den utpekade vridningen går att ångra", s.bench.grid.at(5,1).rot == 1)
	var fixed := daylight.fixed
	daylight.fixed = 0.81
	daylight.update(s.tick_n, true)
	_st("arbetsbelysningen håller även vid midnatt", daylight.night == 0.0 and daylight.time_of(s.tick_n) == 0.81)
	daylight.update(s.tick_n)
	_st("utanför bänken är det fortfarande natt", daylight.night > 0.95)
	daylight.fixed = fixed
	_leave_bench()
	set_tool({"kind":"select"})

func _test_return_panel() -> void:
	adopt(Game.new_game())
	hud.show_menu(true)
	_st("en ny värld får ingen återblick", hud.menu_page.find_child("ReturnPanel", true, false) == null)
	hud.show_menu(false)
	var factory = Demo.probe_line()
	factory.start_research("band1")
	factory.store.motor = 42
	var line = factory.world.at(42, 16)
	line.flow.status = "starve"
	line.flow.reason = "servo"
	line.flow.why = ["starve", "servo"]
	line.flow.util = 0.0
	factory.tick_n += 10
	adopt(Game.from_text(factory.to_text()))
	return_stamp = 1700000000
	var before: String = s.to_text()
	hud.show_menu(true)
	var panel = hud.menu_page.find_child("ReturnPanel", true, false)
	_st("återblicken pausar en inläst fabrik utan att ändra sparningen", halted() and s.to_text() == before and panel != null and panel.find_child("Greeting", true, false).text == B.t("Welcome back"))
	var jump = panel.find_child("IssueAction", true, false)
	_st("återblicken visar uppdrag, driftstopp och pågående forskning", jump != null and panel.find_child("GoalAction", true, false) != null and panel.find_child("ProjectAction", true, false) != null)
	if jump != null:
		jump.pressed.emit()
		_st("visa stopp leder till rätt linje utan att flytta spelaren", not hud.menu_visible() and issue_focus.get("id") == line.id and not is_remote() and s.player == factory.player)
	stop_watch()
	set_advisor(false)
	hud.show_menu(true)
	panel = hud.menu_page.find_child("ReturnPanel", true, false)
	_st("Min fabrik visar sakuppgifter utan råd efter återkomsten", panel.find_child("Greeting", true, false).text == B.t("My factory") and panel.find_child("Tip", true, false) == null and panel.find_child("IssueAction", true, false) != null)
	panel.find_child("ProjectAction", true, false).pressed.emit()
	_st("från översikten till aktiv forskning", not hud.menu_visible() and hud.research_visible() and hud.research_sel == "band1")
	hud.close_window()
	set_advisor(true)

func _test_advisor() -> void:
	hud.compact = false
	_test_return_panel()
	_test_garage_advice()
	adopt(Game.new_game())
	var guide = hud.advisor
	_st("rådgivaren är på från start", advisor_on and guide.visible and guide.tip.target == "metall")
	var orders = hud.order_scroll.get_parent()
	var top = hud.factory_panel
	_st("rådgivaren och bevakningen ligger tillsammans ovanför orderpanelen", top.get_parent() == hud.right_col and top.get_index() < orders.get_index() and top.is_ancestor_of(guide) and top.is_ancestor_of(hud.monitoring))
	_st("kundernas beställningar står intill varandra före delmålen", hud.side_orders.get_parent() == hud.order_label.get_parent() and hud.side_orders.get_index() == hud.order_label.get_index() + 1 and hud.step_button.get_index() > hud.side_orders.get_index())
	guide.fit_space(true)
	_st("låg skärm ger orderpanelen plats", guide.folded and not guide.message.visible and not guide.extras.visible and guide.visible)
	guide.heading.pressed.emit()
	guide.fit_space(true)
	_st("spelaren kan fälla ut rådgivaren även på en låg skärm", not guide.folded and guide.message.visible and guide.action.visible)
	guide.heading.pressed.emit()
	_st("fäll ihop utan att pausa rådet eller gömma kunderna", advisor_on and guide.folded and not guide.message.visible and not guide.quiet(guide.tip) and orders.visible)
	guide.heading.pressed.emit()
	guide.later.pressed.emit()
	_st("pausa bara ett råd, andra ämnen får visas", advisor_on and guide.visible and not guide.message.visible and not guide.action.visible and guide.later.text == B.t("Show tip") and not guide.quiet({"target":"koppar","action":"Map"}))
	guide.later.pressed.emit()
	_st("det pausade rådet kan hämtas tillbaka", guide.message.visible and guide.action.visible)
	guide.action.pressed.emit()
	_st("rådet öppnar kartan med metall markerad", hud.map_visible() and hud.map_panel.ore == "metall" and hud.map_panel.resources.metall.button_pressed)
	hud._update_map()
	_st("kartan i garaget visar bara kända fyndigheter", hud.map_panel.resources.metall.visible and hud.map_panel.resources.koppar.visible and not hud.map_panel.resources.litium.visible)
	_st("första kartan är inzoomad och visar utforskad andel", hud.map_zoom and hud.map_panel.meter.value > 0 and hud.map_panel.meter.value < 2)
	var region := Rect2(hud.map_region(s))
	var rect := Rect2(0, 0, 640, 528)
	var metal = hud.map_fields(s).filter(func(field): return field.item == "metall")[0]
	var point: Vector2 = (metal.at - region.position) / region.size * rect.size
	var field: Dictionary = hud._field_at(s, point, region, rect)
	_st("känd malm ligger under sin ikon", field.get("at") == metal.at)
	hud.map_panel.highlight_ore("koppar")
	_st("bortfiltrerad metall har ingen osynlig träffyta", hud._field_at(s, point, region, rect).is_empty())
	var origin: Vector2 = s.player
	hud.map_panel.guide_to(metal.at, metal.item)
	_st("vägvisning lämnar kartan men ger ingen fjärrbyggnad", not hud.map_visible() and hud.map_panel.destination.item == "metall" and not is_remote() and s.player == origin)
	s.player = metal.at
	hud.map_panel.update_guide()
	_st("framme vid fältet slocknar pilen", hud.map_panel.destination.is_empty())
	guide_to_bench()
	s.player = Vector2(12.5, 17.0)
	hud.map_panel.update_guide()
	_st("vägen hem tar slut vid arbetsbänken", hud.map_panel.destination.is_empty())
	s.player = origin
	hud.show_map(true)
	var surveyed: int = s.exploration.count
	var frozen := Vector2(-6, -165)
	hud.map_panel.highlight_ore("is")
	hud.map_focus = frozen
	hud._update_map()
	var crop := Rect2i(-16, -175, 20, 20)
	var before: Image = hud._map_image(s, 1, "", crop)
	var far_color := before.get_pixel(10, 10)
	_st("zoom och råvaruval avslöjar inte ett okänt isfält", surveyed == s.exploration.count and hud.map_fields(s).all(func(f): return f.item != "is") and hud.map_panel.field_hint.text.contains(B.t("No known deposits yet")))
	_st("kartfilter ger ingen sökhjälp för resurser utanför varulistan", not hud.map_panel.bearing_button.visible)
	var start_at: Vector2 = s.player
	s.player = frozen
	hud._update_map()
	var after: Image = hud._map_image(s, 1, "", crop)
	_st("ett besök visar fältet i både översikt och minikartans utsnitt", hud.map_fields(s).any(func(f): return f.item == "is") and after.get_pixel(10,10) != far_color and hud.map_panel.field_hint.text.contains(B.t("One known deposit")))
	s.player = start_at
	hud.map_focus = null
	hud._update_map()
	_st("området består när spelaren återvänder till garaget", s.exploration.known(frozen) and s.exploration.count > surveyed)
	hud.show_map(false)
	hud.map_panel.highlight_ore("")
	hud.show_research(true)
	_st("en framtida forskningsgren visar varken produkt eller recept", not hud.research_cards.sond.text.contains(B.item_name("sondmodul")) and not hud.research_cards.sond.tooltip_text.contains(B.t(B.research_def("sond").text)))
	hud.show_book(true, "metall")
	_st("receptlistan och varuväljaren visar bara fyra kända varor", hud.book_rows.size() == 4 and hud._item_options().size() == 4 and not hud.book_rows.has("manlandare"))
	hud.book_search.text = B.item_name("litium")
	hud._update_book()
	_st("sökning kan inte avslöja litium före fyndet", hud.book_empty.visible and hud.book_right.get_child_count() == 0)
	s._take_ore(s.ore.find_key("litium"))
	hud._update_book()
	_st("samma sökning får träff direkt när litium hittas", hud.book_item == "litium" and not hud.book_empty.visible and not hud.book_rows.has("batteri"))
	hud.book_search.text = ""
	hud.show_book(false)
	guide.dismiss.pressed.emit()
	_st("stäng rådgivaren direkt på kortet", not advisor_on and not guide.visible)
	hud._update_trouble(1.0)
	_st("inga råd eller bevakningar lämnar hela ytan åt order", hud._fit_factory_panel(700) == 700 and not top.visible)
	hud.show_menu(true, "installningar")
	var toggle: CheckBox = hud.menu_page.find_child("AdvisorToggle", true, false)
	_st("inställningarna visar att rådgivaren är av", toggle != null and not toggle.button_pressed)
	if toggle != null:
		toggle.button_pressed = true
	hud.show_menu(false)
	_st("slå på rådgivaren igen utan att starta om", advisor_on and guide.visible)
	var factory = Demo.floor_phase()
	factory.order_idx = 3
	factory.unlocks.erase("bridge")
	factory.unlocks.erase("lager")
	factory.tick()
	adopt(factory)
	var original: Dictionary = s.store.duplicate()
	guide.action.pressed.emit()
	_st("råd öppnar rätt projekt utan att starta forskning eller ta material", hud.research_visible() and hud.research_sel == "bro" and s.research_active == "" and s.store == original)
	hud.show_research(false)
	s.order_idx = 4
	hud._update_texts()
	_st("en enda genväg när projektraden redan är synlig", hud.step_button.visible and guide.tip.target == "ugn" and not guide.action.visible)
	s.unlocks.append_array(["ugn", "recipe:kretskort", "recipe:ram"])
	s.store.wafer = 1
	hud._update_texts()
	_st("samma vara har separata mål för recept och matning", hud.step_target == "kretskort" and guide.tip.action == "Steady production" and guide.action.visible)
	guide.action.pressed.emit()
	var base = hud.production_panel.base
	_st("rådgivaren öppnar en plan utan att placera något", hud.production_panel.visible and base.item == "kretskort" and base.chain.line_id < 0 and base.chain.inputs.size() == 2 and s.store.wafer == 1)
	hud.close_window()
	s.order_idx = B.ORDERS.size() - 1
	if not s.has_unlock("frostviken"):
		s.unlocks.append("frostviken")
	hud._update_texts()
	guide.action.pressed.emit()
	hud._update_map()
	var panel = hud.map_panel
	_st("en isorder utan kända fält har ett eget vägval", hud.map_visible() and panel.ore == "is" and panel.bearing_button.visible and not s.exploration.known(frozen))
	var tiles: int = s.exploration.count
	panel.bearing_button.pressed.emit()
	_st("kompassen anger bara ungefärlig riktning i okänd terräng", not hud.window_visible() and panel._searching and panel.destination.get("item") == "is" and s.exploration.count == tiles and not is_remote())
	s.player = frozen + Vector2(0, 8)
	s.exploration.update(s)
	panel.update_guide()
	_st("när isfältet upptäcks går kompassen över till avstånd", not panel._searching and panel._distance > 0 and not panel.destination.is_empty())
	panel.clear_guide()
	s.player = frozen + Vector2(0.5, 0.5)
	var found := Hud.Advisor.suggest(s, "floor")
	_st("framme vid isen handlar rådet om transport till kajen", found.action == "Expedition" and found.target == "is")
	var was_hover = hover
	hover = Vector2i(frozen)
	s.in_car = true
	_st("vid isfältet ber både klick och infotext föraren att kliva ur", hud._inspect().contains(s.set_mining(hover)) and hud._inspect().contains("(G)"))
	s.in_car = false
	_st("till fots går det att bryta is", hud._inspect().contains(B.t("Hold the left mouse button to mine")) and s.set_mining(hover) == "")
	s.set_mining(null)
	hover = was_hover
	s.player = start_at

func _test_advisor_notices() -> void:
	var factory = Demo.floor_phase()
	factory.order_idx = 4
	factory.tick()
	adopt(factory)
	var p := B.DELIVERY.position
	var panel = hud.notice
	var before: Vector2 = s.player
	var belt: Dictionary = s.world.at(p.x - 1, p.y)
	belt.item = "motor"
	belt.prog = Grid.belt_step
	var waiting: Vector3 = world_view.cargo_position(belt, -1, 0)
	_st("väntande motor går att se och plocka upp framför luckan", is_equal_approx(waiting.x, p.x - 0.5))
	panel.refresh(1.0)
	_st("en obeställd motor väntar framför kajen", panel.visible and panel.kind == "extra" and panel.item == "motor")
	panel.locate.pressed.emit()
	_st("Visa kajen flyttar bara kameran", issue_focus.get("id") == s.world.at(p.x, p.y).id and s.player == before)
	stop_watch()
	panel.dismiss()
	set_advisor(false)
	hud.dock_button.pressed.emit()
	_st("kajen visar efterfrågan även utan rådgivare", panel.visible and panel.kind == "dock" and panel.message.text.contains(B.item_name("kretskort")))
	_st("kajen visar varan som blockerar bandet", panel.message.text.contains(B.item_name("motor")) and belt.item == "motor")
	panel.close.pressed.emit()
	set_advisor(true)
	panel.refresh(12.5)
	_st("samma överskott ger inget nytt råd", not panel.visible)
	var drill: Dictionary = s.world.at(29, 9)
	s._empty_drill(drill)
	panel.drill_empty(drill.id)
	panel.refresh(1.0)
	_st("borrvarningen känner igen malmen", panel.kind == "drill" and panel.visible and panel.title.text.contains(B.item_name(drill.item).to_lower()))
	panel.link.pressed.emit()
	_st("Visa borr går direkt till rätt borr", issue_focus.get("id") == drill.id and not panel.visible and s.player == before)
	stop_watch()
	s.unlocks.append_array(["kol", "smaltverk"])
	panel.refresh(13.0)
	_st("smältverket öppnar ett frivilligt stålråd", panel.visible and panel.kind == "steel")
	panel.link.pressed.emit()
	_st("stålrådet går till stållinjens matning", hud.production_panel.visible and hud.production_panel.base.item == "stal" and hud.production_panel.base.chain.inputs.size() == 2)
	hud.close_window()
	panel.refresh(17.0)
	_st("stålrådet upprepas inte", not panel.visible)
	s.unlocks.append_array(["odling", "skordare"])
	var bed := Vector2i(-140, 102)
	s.world.add(Grid.make_bed(bed.x, bed.y))
	s.events.append({"kind":"bed_tended", "cell":bed, "cut":1, "robot":true})
	s.events.append({"kind":"bed_tended", "cell":bed, "cut":1})
	_handle_events()
	_st("en handskörd och en lärlingsskörd räcker inte för skördarrådet", not panel._offer_harvester(s))
	s.events.append({"kind":"bed_tended", "cell":bed, "cut":1})
	_handle_events()
	_st("upprepad handskörd ger ett skördarråd", panel._offer_harvester(s) and panel.kind == "harvest")
	panel.link.pressed.emit()
	_st("skördarrådet väljer verktyget utan att bygga", tool.get("vt") == "skordare" and not panel.visible)
	set_tool({"kind":"select"})
	adopt(Demo.floor_phase())
	s.unlocks.append_array(["odling","skordare"])
	s.world.add(Grid.make_bed(bed.x, bed.y))
	s.world.add(Grid.make_fluid("skordare", bed.x - 2, bed.y, 0))
	panel.harvested(bed)
	panel.harvested(bed)
	_st("inget skördarråd om bädden redan har en skördare", not panel._offer_harvester(s))

func _test_power_map() -> void:
	var tools = Demo.floor_phase()
	tools.unlocks.append("barare")
	tools.store = {"plat":100, "trad":40, "motor":90, "stal":20, "kretskort":20}
	adopt(tools)
	var pref := advisor_on
	advisor_on = true
	var coach = hud.advisor
	coach.refresh()
	_st("flera råd kan visas och bläddras samtidigt", coach.visible and coach.projects.size() > 1 and coach.more.visible and coach.van_link.visible)
	if coach.projects.size() > 1:
		var old_id: String = coach.project_id
		coach.more.pressed.emit()
		coach.research_link.pressed.emit()
		_st("forskningsrådet öppnar rätt projekt utan att starta det", hud.research_visible() and hud.research_sel == coach.project_id and hud.research_sel != old_id and tools.research_active == "")
		hud.close_window()
		coach.van_link.pressed.emit()
		_st("packbilsrådet öppnar inköp utan att köpa", hud.pack_page.visible and tools.pack_van() == null)
		hud.close_window()
	advisor_on = pref
	var factory = Game.new_game()
	factory.phase = "floor"
	factory.order_idx = 3
	factory.unlocks.append("floor")
	var west := Grid.make_power("pole", 22, 12)
	var east := Grid.make_power("pole", 37, 12)
	var drill := Grid.make_drill(35, 10, 0, "metall")
	var alone := Grid.make_drill(45, 10, 0, "metall")
	for e in [west, east, drill, alone]:
		factory.world.add(e)
	factory._tick_power()
	adopt(factory)
	var pm = hud.map_panel.power
	var pos: Vector2 = s.player
	var start: String = s.to_text()
	hud.power_stats.pressed.emit()
	var overview = hud.power_panel
	_st("elöversikten visar även otillgänglig effekt", overview.visible and overview.rows.has("drill") and overview.rows.drill.number.text == "0 / 40" and overview._metrics[3].text == "40 kW")
	overview.rows.drill.btn.pressed.emit()
	overview.periods[600].pressed.emit()
	_st("elgrafen kan följa en förbrukare", overview.selected == "drill" and overview.period == 600 and overview.chart.series == [0,1])
	overview._tabs[1].pressed.emit()
	_st("en källa kan granskas separat", overview.rows.has("source/garage") and overview.selected == "")
	overview.networks[-1].pressed.emit()
	_st("från elöversikten till frånkopplad maskin", pm.selected == pm.DARK and pm.target == alone.id)
	hud.page_shortcut(KEY_F3)
	hud.page_shortcut(KEY_F3)
	_st("F3 stänger utan att ändra fabriken", not hud.window_visible() and s.to_text() == start)
	pm.clear()
	hud.power_link.pressed.emit()
	_st("elraden öppnar nätet med underskott", hud.map_visible() and pm.visible and pm.selected == east.net and pm.rows.size() == 3)
	_st("separata nät visar behov och ledig effekt", pm.rows[west.net].balance.text == "+240 kW" and pm.rows[east.net].balance.text == "-20 kW" and pm.projection.text.contains("+220 kW"))
	_st("förhandsvisningen varnar för nytt nät", pm.preview(s, Vector2i(49, 12), Vector2i.ONE) == B.t("Separate grid"))
	_st("sista diagonala rutan når stolpen", pm.preview(s, Vector2i(46, 21), Vector2i.ONE) == B.t("Connects to grid %d") % 2 and pm.contacts == [east] and pm.near_miss.is_empty())
	_st("en ruta utanför ger bara avståndsbesked", pm.preview(s, Vector2i(47, 12), Vector2i.ONE) == B.t("1 tile out of wire reach") and pm.contacts.is_empty() and pm.near_miss == east)
	_st("storleken räknas vid en snurras högra kant", pm.preview(s, Vector2i(27, 21), Vector2i(2, 2)) != "" and pm.contacts.has(east))
	_st("placerad stolpe skulle koppla ihop båda näten", pm.preview(s, Vector2i(29, 12), Vector2i.ONE) == B.t("Joins grids %s") % "1, 2" and pm.cables.size() == 2)
	pm.rows[pm.DARK].btn.pressed.emit()
	_st("maskin utan ledning ligger utanför näten", pm.target == alone.id and pm.members[pm.DARK].size() == 1)
	pm.jump.pressed.emit()
	_st("Visa platsen flyttar bara kameran", not hud.map_visible() and issue_focus.get("id") == alone.id and s.player == pos and s.to_text() == start)
	stop_watch()
	hud.show_map(true)
	hud._update_map()
	_st("M öppnar den vanliga kartan efter elkartan", not pm.visible and hud.map_panel.power_btn.visible)
	hud.map_panel.power_btn.pressed.emit()
	pm.select_group(east.net)
	s.world.add(Grid.make_power("pole", 29, 12))
	s._tick_power()
	hud._update_map()
	_st("kartans val följer med vid sammankoppling", pm.selected == west.net and pm.rows.size() == 2 and pm.target == east.id and pm.projection.text.contains("+200 kW"))
	_st("samma ruta visar nu bara ett nät", pm.preview(s, Vector2i(29, 12), Vector2i.ONE) == B.t("Connects to grid %d") % 1)
	s._empty_drill(alone)
	s._tick_power()
	hud._update_map()
	_st("tom borr syns inte bland frånkopplade maskiner", pm.rows.size() == 1 and not pm.projection.visible)
	hud.map_panel.power_btn.pressed.emit()
	hud.close_window()

func _test_dock_receipts() -> void:
	_test_power_map()
	_test_advisor_notices()
	var factory = Demo.floor_phase()
	factory.order_idx = B.ORDERS.size() - 1
	var dock := B.DELIVERY.position
	for it in B.EXPEDITION:
		for i in (2 if it == "drivcell" else factory.payload_goal(it)):
			factory.world.offer(factory, dock.x, dock.y, it, 1)
	for i in 21 * B.TPS:
		factory.tick()
	factory.world.offer(factory, dock.x, dock.y, "is", 1)
	for i in B.TPS:
		factory.tick()
	# Närmaste lagret har lovat bort allt. Bara nästa kan hjälpa kajen.
	var reserved := Grid.make_sink(48, 23, 0, "depot")
	reserved.inv = {"drivcell": 40}
	reserved.want = {"drivcell": 40}
	factory.world.add(reserved)
	var spare := Grid.make_sink(48, 27, 0, "depot")
	spare.inv = {"drivcell": 35}
	factory.world.add(spare)
	adopt(factory)
	hover = dock
	hud._update_texts()
	var order: String = hud.order_label.get_parsed_text()
	var info: String = hud.inspector.get_parsed_text()
	_st("orderraden visar mottaget även vid paus", order.contains("50/50") and order.contains("2/30") and order.contains("20/20"))
	_st("kajen skiljer is i kö från brist på drivceller", info.contains(B.t("%d queued") % 46) and info.contains(B.t("%d needed") % 28))
	hud.show_expedition(true)
	var page = hud.expedition_panel
	var ice = page.rows["is"]
	_st("lastkortet visar alla 50 is, fyra ombord och 46 i kö", ice.count.text == "50 / 50" and ice.bar.value == 50 and ice.buffer.text == B.t("%d on board · %d queued") % [4, 46])
	_st("extra is redovisas och klockan väntar på drivceller", ice.rate.text == B.t("Delivered  %.0f/min") % 1 and page.clock.text == B.t("%s left") % "4:40" and page.rows.drivcell.bar.value == 2)
	_st("bara ledigt lager föreslås vid en brist", page.action.text == B.t("Show storage") and page.stock_id == spare.id)
	_st("bränsleraden räknar bort lagrets skyddade drivceller", page.rows.drivcell.detail.text == B.t("%d available in storage. Send to the dock.") % 35)
	var previous: Vector2 = s.player
	page.action.pressed.emit()
	_st("Visa lager pekar ut förrådet utan att flytta spelaren", not hud.window_visible() and selected_id == spare.id and s.player == previous)
	stop_watch()
	hud.show_expedition(true)
	spare.inv.clear()
	page.action.pressed.emit()
	_st("ett tömt lager försvinner från förslaget även mellan uppdateringar", hud.window_visible() and page.stock_id < 0 and page.action.text != B.t("Show storage"))
	page.rows.drivcell.recipe.pressed.emit()
	_st("expeditionen leder till odling före första skörden", hud.research_sel == "odling" and hud.research_panel.visible)
	s.unlocks.append_array(["savskott", "odling", "plantskola"])
	hud.show_expedition(true)
	page.rows.drivcell.recipe.pressed.emit()
	_st("expeditionen visar återplantering före vätskor", hud.book_visible() and hud.book_item == "savskott")
	s.unlocks.append("vatska")
	hud.show_expedition(true)
	page.rows.drivcell.recipe.pressed.emit()
	_st("expeditionen visar bränslelinjen efter vätskor", hud.book_visible() and hud.book_item == "drivcell" and page.rows.drivcell.recipe.text == B.t("Fuel line"))
	if not s.has_unlock("frostviken"):
		s.unlocks.append("frostviken")
	s.ice_idx = 2
	s.ice_count = 0
	hud.show_expedition(true)
	_st("kajen visar de 28 drivceller som går till landaren först", page.rows.drivcell.detail.text == hud.FrostPlan.priority(s, "drivcell") and page.rows.drivcell.detail.text.contains("28"))
	page.rows.drivcell.recipe.pressed.emit()
	_st("boken skiljer de båda fasta leveranserna från bufferten för taktordern", hud.frost_plan.panel.is_visible_in_tree()
		and hud.frost_plan.hint.text.contains("58") and hud.frost_plan.hint.text.contains("26"))
	s.payload.drivcell = range(30)
	s.ice_idx = 3
	hud._refresh_recipe_plan()
	_st("bränslevyn byter till minutmålet medan den är öppen", hud.frost_plan.status.text.contains("0/6") and hud.frost_plan.hint.text.contains("26"))
	s.unlocks.append_array(["recipe:kraftmodul", "splitter", "montering"])
	hud.show_expedition(true)
	page.rows.kraftmodul.recipe.pressed.emit()
	_st("före batterilogistik syns forskning utan provknapp", hud.book_item == "kraftmodul" and hud.book_right.find_child("ChargePlan",true,false) != null
		and hud.book_right.find_child("Try_kraftmodul",true,false) == null)
	s.unlocks.append_array(B.research_def("batteri").unlocks)
	s.payload.kraftmodul = range(5)
	hud._update_book()
	_st("ritning, laddare och återstående moduler är åtkomliga från expeditionen", hud.book_right.find_child("Try_kraftmodul",true,false) != null
		and hud.charge_plan.status.text.contains("5/20") and hud.charge_plan.supplies.aluminium.text.contains("/ 30"))
	s.store.laddat = 5
	s.store.batteri = 2
	hud._refresh_recipe_plan()
	_st("lösa batterier får ett eget råd och ersätter sju nytillverkade", hud.charge_plan.use_stock.is_visible_in_tree()
		and hud.charge_plan.use_stock.text.contains("7") and hud.charge_plan.supplies.litium.text.contains("/ 8"))
	var charger := hud.book_right.find_child("Part_vatska_laddare",true,false) as Button
	if charger:
		charger.pressed.emit()
	_st("laddaren öppnar rätt byggkort", charger != null and hud.library_visible() and hud.lib_picker.active == "vatska_laddare")
	hud.close_window()
	hover = null

func _test_pack_van() -> void:
	adopt(Demo.freight_yard())
	s.leave_car(Vector2(50.5,35.5))
	s.discoveries.plat = true
	s.world.at(38,30).inv = {"plat":62}
	s.world.at(38,43).inv = {}
	hud.show_bag(true)
	hud.pack_toggle.pressed.emit()
	var page = hud.pack_page
	_st("Q öppnar packbilen med synlig byggkostnad", page.is_visible_in_tree() and page.purchase.visible and not page.buy.disabled and page.cost_rows.size() == Game.PackVan.COST.size())
	page.buy.pressed.emit()
	var v = s.pack_van()
	_st("fordonet byggs i packvyn", v != null and page.needs.visible and page.empty.visible)
	if v == null:
		return
	for i in page.picker.item_count:
		if page.picker.get_item_text(i) == B.item_name("plat"):
			page.picker.item_selected.emit(i)
			break
	_st("varuvalet ger ett stående behov", v.want.get("plat") == B.STACK and page.rows.has("plat"))
	if not page.rows.has("plat"):
		return
	var row: Dictionary = page.rows.plat
	row.plus.pressed.emit()
	_st("ändra antal med bibehållen rad", row.field == page.rows.plat.field and v.want.plat == B.STACK * 2 and row.gap.text == str(B.STACK * 2))
	row.field.text = "35"
	row.field.focus_exited.emit()
	page.pause.pressed.emit()
	_st("exakt mål och paus", v.want.plat == 35 and v.paused)
	page.pause.pressed.emit()
	for i in 240:
		s.tick()
		if v.state == "ready":
			break
	page.refresh(true)
	_st("packbilen visar lasten i bilen", row.stock.text == "35" and not row.take.disabled and page.title.text == Game.PackVan.state_text(v))
	s.store.plat = 0
	row.take.pressed.emit()
	_st("en bunt lämnar resten i bilen", s.store.plat == 20 and v.carry.plat == 15 and row.gap.text == "20")
	page.take.pressed.emit()
	_st("Ta allt behåller behovet", s.store.plat == 35 and v.carry.is_empty() and v.want.plat == 35)
	page.summon.pressed.emit()
	follow_pack()
	_update_camera(0.1)
	_st("kameran följer packbilen", v.called and issue_focus.has("pack") and not hud.window_visible())
	stop_watch()
	left_press(Vector2i(v.pos.floor()))
	_st("klick på bilen öppnar dess behov", page.is_visible_in_tree() and page.needs.visible)
	hud.bag_toggle.pressed.emit()
	_st("tillbaka till ryggsäcken", hud.bag_body.visible and not page.visible)
	hud.close_window()
	hud.show_map(true)
	hud.map_panel.update_vehicles(s)
	hud.map_panel.pack_row.btn.pressed.emit()
	_st("kartans knapp leder till samma packbil", page.is_visible_in_tree())
	hud.close_window()

func _test_dock_turn() -> void:
	_dock_arrival(0)
	var forward := true
	var safe := true
	var reverse := 0.0
	for i in range(1,181):
		var t := i / 20.0
		var prev := truck.position
		_dock_arrival(t)
		var step := truck.position - prev
		var facing_at := -truck.transform.basis.z
		if t <= INBOUND_TIME + TURN_TIME:
			forward = forward and step.dot(facing_at) >= -0.001
		else:
			reverse += step.length()
		for x in [-1.0,1.0]:
			for z in [-2.25,2.1]:
				var corner := truck.transform * Vector3(x,0,z)
				safe = safe and (absf(corner.z - ROAD_Z) <= ROAD_HALF_WIDTH or (corner.x > B.WORLD_X1 + 0.4 and corner.x < 75 and corner.z < ROAD_Z + 7.5))
	_st("kajbilen anländer med hytten först och vänder på asfalt", forward and safe)
	_st("kort backning efter vändning ställer bakgaveln mot lastkajen", reverse < 5 and reverse > 0 and truck.position.is_equal_approx(truck_home) and is_equal_approx(truck.rotation.y,-PI/2))

func _test_board_and_road() -> void:
	adopt(Demo.freight_yard())
	s.leave_car(Vector2(43, 35))
	s.save_line([{"k":"load", "p":Vector2(42.4,31.5), "c":Vector2i(38,30), "items":[]},
		{"k":"unload", "p":Vector2(42.4,44.5), "c":Vector2i(38,43), "items":[]}])
	hover = Vector2i(42, 37)
	set_tool({"kind":"lager"})
	_update_ghost()
	_st("gul byggvarning visar linjen men hindrar inte placering", build_risk and not build_error and build_hint.contains(B.t("Line %d") % s.lines[0].id))
	set_tool({"kind":"belt"})
	_update_ghost()
	_st("band påverkar inte vägen", not build_risk)
	hover = null
	adopt(Demo.floor_phase())
	s.unlocks.append_array(["recipe:batteri", "batteri", "hall"])
	s.discoveries["batteri"] = true
	toggle_bench(true)
	act("new_design")
	act("place_port", [-1,3,"in","koppar"])
	s.build("bench", {"kind":"machine","mtype":"montering","recipe":"motor"},5,3,1)
	var e = s.bench.grid.at(5,3)
	selected_id = e.id
	set_tool({"kind":"select"})
	bench_view.sync()
	var pick = hud.context_box.find_children("*","OptionButton",true,false).back()
	for i in pick.item_count:
		if pick.get_item_text(i).begins_with(B.item_name("batteri")):
			pick.select(i)
			pick.item_selected.emit(i)
			break
	bench_view.sync()
	_st("receptväljaren byter även skylten över monteringen", e.recipe == "batteri" and bench_view.nodes[e.id].get_children().any(
		func(n): return n is Sprite3D and n.texture == Models.icons.recipe_board("batteri")))
	selected_id = s.bench.grid.at(-1,3).id
	hud.refresh_context()
	var table = hud.context_box.find_child("PortItems", true, false)
	var copper = table.get_node("PortItem_koppar")
	var battery = table.get_node("PortItem_batteri")
	_st("inporten visar namn, större ikoner och aktiv vara i två kolumner", table.columns == 2 and copper.button_pressed and copper.text == B.item_name("koppar") and copper.icon != null and copper.get_theme_constant("icon_max_width") >= 32)
	hud.port_search.text = "batt"
	hud.port_search.text_changed.emit("batt")
	_st("inportens sökfält filtrerar på varunamn", not copper.visible and battery.visible)
	battery.pressed.emit()
	_st("inporten byter vara och behåller sökningen", s.bench.grid.at(-1,3).item == "batteri" and hud.port_search.text == "batt" and hud.context_box.find_child("PortItem_batteri", true, false).button_pressed)

func _test_pipe_crossing() -> void:
	adopt(Demo.build("rorkorsning"))
	var tank = s.world.entities.filter(func(e): return e.get("vt") == "tank").front()
	var mid := Vector2i(tank.x, tank.y + 4)
	do_remove("floor", mid.x, mid.y)
	set_tool({"kind":"vatska", "vt":"ror"})
	hover = mid
	_update_ghost()
	_st("under bron visas endast det nedre rörets två fästen", not build_error and build_contacts.size() == 2
		and build_hint.contains(B.t("Under the bridge  ·  Separate pipes")) and build_hint.contains(B.fluid_name("naring")))
	var before: int = s.store.plat
	left_press(mid + Vector2i.UP)
	drag_to(mid + Vector2i.DOWN)
	drag = null
	s._fluid_sync()
	var lower = s.world.at(mid.x, mid.y)
	var upper = s.world.at(mid.x + 1, mid.y)
	_st("vanligt drag under bron kostar en plåt och kopplar bara ihop näringsrören", s.store.plat == before - 1
		and lower != null and lower.fk == "naring" and upper.fk == "vatten" and lower.fnet != upper.fnet and s.fluid_nets.size() == 2)
	do_remove("floor", mid.x + 1, mid.y)
	undo_remove()
	s._fluid_sync()
	_st("ångra den rivna pelaren återställer bron och båda näten", s.fluid_nets.size() == 2 and s.world.pipe_under_bridge(mid.x, mid.y))
	set_tool({"kind":"select"})

func _test_aluminium_plan() -> void:
	adopt(Demo.build("utpost"))
	hud._update_texts()
	_st("Bergslagets aluminium går att klicka på", hud.side_orders.text.contains("[url=aluminium]") and hud.side_orders.mouse_filter != Control.MOUSE_FILTER_IGNORE)
	hud.side_orders.meta_clicked.emit("aluminium")
	var plan = hud.aluminium_plan
	_st("genvägen visar gruva och båda leveranserna", hud.book_visible() and hud.book_item == "aluminium" and plan.panel.is_visible_in_tree()
		and plan.capacity.text.contains("100 kW") and plan.hint.text.contains("68") and plan.hint.text.contains("46"))
	plan.stores.pressed.emit()
	_st("lagerknappen markerar aluminium på kartan", hud.map_visible() and hud.map_item == "aluminium")
	hud.show_book(true, "bauxit")
	var depot = s.world.at(52, 23)
	Grid.inv_add(depot, "aluminium", 50)
	hud._refresh_recipe_plan()
	_st("bauxit visar samma kajlager och reglage", plan.dock.text.contains("50") and plan.speed.visible)
	Grid.inv_add(depot, "stal", 1)
	plan.speed.pressed.emit()
	_st("nytt gods före klick skyddar blandat lager", depot.per_min == 12 and not plan.speed.visible)
	Grid.inv_add(depot, "stal", -1)
	hud._refresh_recipe_plan()
	plan.speed.pressed.emit()
	_st("ett klick väljer full fart för rätt lager", depot.per_min == 0 and not plan.speed.visible)
	for i in 30 * B.TPS:
		s.tick()
	hud._refresh_recipe_plan()
	_st("samma öppna plan byter till den pågående takten", plan.heading.text.contains("12/12") and plan.progress.value > 0 and plan.road.text.contains(str(s.carriers[0].carry.aluminium)))
	plan.road.pressed.emit()
	_st("linjeknappen väljer aluminiumtransporten", hud.library_visible() and hud.lib_tab == "linje" and hud.line_id == s.carriers[0].line)
	hud.close_window()

func _test_liquid_book() -> void:
	adopt(Game.new_game())
	hud.show_book(true, "naring")
	_st("receptboken i garaget visar inga vätskor", not hud.book_rows.has("naring") and not hud.book_liquids.get_parent().visible)
	hud.close_window()
	adopt(Demo.fluid_setup()[0])
	hud.show_book(true, "vatten")
	_st("Vätskor ger tre sidor före fraktionering", hud.book_liquids.button_pressed and hud.liquid_book.pages.size() == 3
		and hud.book_item == "vatten" and not hud.book_empty.visible and not hud.book_rows.has("naring"))
	s.unlocks.append("fraktion")
	hud.book_search.text = B.fluid_name("naring").to_upper()
	hud._update_book()
	var pages = hud.liquid_book.pages
	var post_card = hud.book_right.find_child("Liquid_post", true, false)
	_st("näring har två källor och leder till bevattnaren", pages.size() == 5 and hud.book_item == "naring"
		and pages.naring.sources.size() == 2 and pages.naring.uses[0].vt == "post" and post_card != null)
	var drops := {}
	for f in B.FLUIDS:
		var icon = hud.book_rows[f].icon
		if icon != null and icon == hud.item_icon(f):
			drops[icon] = true
	_st("varje vätska har en egen återanvänd ikon", drops.size() == B.FLUIDS.size())
	hud.book_search.text = B.t(B.FLUID_PARTS.post.name)
	hud._update_book()
	_st("sökning på bevattnaren hittar vatten och näring", hud.book_rows.vatten.visible and hud.book_rows.naring.visible and not hud.book_rows.rasav.visible)
	hud.book_search.clear()
	hud.show_book(true, "biodrivmedel")
	var solid = hud.book_right.find_child("Ingredient_tryckkarl", true, false)
	if solid != null:
		solid.pressed.emit()
	_st("tappverkets tryckkärl leder tillbaka till fasta varor", hud.book_item == "tryckkarl" and hud.book_all.button_pressed)
	hud.show_book(true, "drivcell")
	_st("bränslelinjen går inte att kopiera före tryckkärl", hud.book_right.find_child("Try_tappverk", true, false) == null)
	s.unlocks.append("recipe:tryckkarl")
	s.new_design()
	hud.show_book(true, "drivcell")
	var sap = hud.book_right.find_child("Ingredient_rasav", true, false)
	if sap != null:
		sap.pressed.emit()
	_st("råsav i bränslelinjen leder till vätskesidan", hud.book_item == "rasav" and hud.book_rows.rasav.button_pressed)
	hud.show_book(true, "savbark")
	var branch = hud.book_right.find_child("Part_splitter", true, false)
	if branch != null:
		branch.pressed.emit()
	_st("delaren i skissen öppnar rätt byggkort", hud.library_visible() and hud.lib_tab == "build" and hud.lib_picker.active == "splitter")
	hud.show_book(true, "savbark")
	var nursery = hud.book_right.find_child("Try_plantskola", true, false)
	var stock_before: Dictionary = s.store.duplicate()
	if nursery != null:
		nursery.pressed.emit()
	_st("plantskolan öppnas på ritbordet utan att förbruka något", view == "bench" and s.store == stock_before
		and s.bench.grid.entities.any(func(e): return e.get("mtype") == "plantskola"))
	hud.show_book(true, "drivcell")
	var fuel = hud.book_right.find_child("Try_tappverk", true, false)
	if fuel != null:
		fuel.pressed.emit()
	_st("bränslelinjen kräver bekräftelse före byte av utkast", hud.confirm.visible and s.bench.frame == Vector2i(4,4))
	if hud.confirm.visible:
		hud.confirm.hide()
		hud.confirm.confirmed.emit()
	_st("godkänt byte ger separata ingångar för bark och kärl", not hud.book_visible() and s.bench.ports.size() == 3
		and s.bench.grid.entities.any(func(e): return e.get("vt") == "tappverk") and s.store == stock_before)
	hud.close_window()
	var scene := Demo.fraction_setup()
	adopt(scene[0])
	var o: Vector2i = scene[1]
	s._rebuild_fluids()
	selected_id = s.world.at(o.x + 7, o.y + 3).id
	hud.refresh_context()
	_st("K på ett märkt näringsrör visar näring", hud.page_shortcut(KEY_K) and hud.book_item == "naring" and hud.book_liquids.button_pressed)
	hud.close_window()
	var post: Dictionary = s.world.at(o.x + 9, o.y + 3)
	var net: Dictionary = s.nets_at(post)[0]
	selected_id = post.id
	hud.refresh_context()
	var waiting: bool = hud._fluid_readout.text.contains(B.t("Waiting for %s") % B.fluid_name("naring").to_lower())
	net.amount = 3
	post.st = "work"
	hud._update_fluid_readout()
	_st("bevattnaren skiljer tomt näringsrör från dubbel tillväxt", waiting and hud._fluid_readout.text.contains(B.t("Nutrient  ·  Double growth")))
	var link = hud.context_box.find_child("LiquidRecipes", true, false)
	if link != null:
		link.pressed.emit()
	post_card = hud.book_right.find_child("Liquid_post", true, false)
	var before: Dictionary = s.store.duplicate()
	if hud.book_visible() and post_card != null:
		post_card.find_child("ChooseBuilding", true, false).pressed.emit()
	_st("från bevattnaren till rätt recept och placeringsverktyg utan kostnad", link != null and not hud.window_visible()
		and tool == {"kind":"vatska", "vt":"post"} and before == s.store)
	hud.show_production(true)
	var panel = hud.production_panel
	panel._rows.naring.button.pressed.emit()
	_st("produktionen visar samma näringsikon som receptboken", panel._image.texture == hud.item_icon("naring"))
	var can_open: bool = panel._recipe.visible
	panel._recipe.pressed.emit()
	_st("produktionens vätskerad öppnar rätt recept", can_open and hud.book_visible() and hud.book_item == "naring")
	var bridge = hud.book_right.find_child("Choose_rorbro", true, false)
	if bridge != null:
		bridge.pressed.emit()
	_st("rörbron kan väljas direkt i receptet", not hud.window_visible() and tool == {"kind":"vatska","vt":"rorbro"})
	hud.close_window()

func _test_belt_pickup() -> void:
	adopt(Game.new_game())
	var cell := Vector2i(16, 18)
	var belt: Dictionary = s.world.add(Grid.make_belt(cell.x, cell.y, 1))
	s.world.offer(s, cell.x, cell.y, "kol", 1)
	hover = cell
	_st("bandets tips visar plock med vänsterknappen", hud._inspect().contains(B.t("Click to pick up. Hold for more.")))
	mouse_down = true
	left_press(cell)
	hud._update_hint()
	_st("vänsterklick tar en kol med kvittens och behåller bandet", belt.item == null and s.store.get("kol") == 1 and belt.rot == 1
		and hud.hint_panel.visible and hud.hint_text.text.contains(B.item_name("kol")) and undo.is_empty())
	s.world.offer(s, cell.x, cell.y, "koppar", 1)
	drag_to(cell)
	_st("ett snabbt klick tar bara en vara", belt.item == "koppar")
	var next := cell + Vector2i.RIGHT
	var other: Dictionary = s.world.add(Grid.make_belt(next.x, next.y, 1))
	s.world.offer(s, next.x, next.y, "metall", 1)
	drag_to(next)
	var protected: bool = other.item == "metall"
	drag.pointer -= Vector2(32, 0)
	drag_to(next)
	_st("ett svep tar från nästa ruta direkt men en stilla pekare väntar", protected and other.item == null and s.store.get("metall") == 1)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	_mouse_button(release)
	_st("släpp avslutar plocket", drag == null and not mouse_down)
	mouse_down = true
	left_press(cell)
	_mouse_button(release)
	mouse_down = true
	left_press(cell)
	_st("ett tomt band kan invänta nästa vara", drag != null and hud._inspect().contains(B.t("Hold left to catch the next item.")))
	s.world.offer(s, cell.x, cell.y, "trad", 1)
	drag_to(cell)
	_st("fortsatt tryck tar varan när den kommer", s.store.get("trad") == 1 and belt.item == null)
	if drag != null:
		drag.next = 0
		s.world.offer(s, cell.x, cell.y, "kol", 1)
		drag_to(cell)
	_st("nästa vara kan plockas utan ett nytt klick", s.store.get("kol") == 2 and belt.item == null)
	set_tool({"kind": "belt"})
	_st("byte av verktyg avslutar plocket", drag == null and not mouse_down)
	s.world.offer(s, cell.x, cell.y, "metall", 1)
	left_press(cell)
	_st("bandverktyget behåller lasten när det vrider bandet", belt.item == "metall" and s.store.get("metall") == 1)
	cancel_pointer()
	set_tool({"kind": "select"})
	_enter_bench()
	s.bench.grid.offer(s, 3, 1, "plat", 1)
	hover = Vector2i(3, 1)
	left_press(hover)
	_st("plock fungerar också på arbetsbänken", s.store.get("plat") == 1 and s.order_count == 1)
	cancel_pointer()
	s.phase = "floor"
	s.bench.grid.offer(s, 3, 1, "plat", 1)
	left_press(hover)
	_st("ritbordet informerar om provvaror och behåller dem", drag == null and s.bench.grid.at(3, 1).item == "plat"
		and s.store.get("plat") == 1 and hud._inspect().contains(B.t("Items on the drawing board are for testing only.")))
	hover = null
	adopt(Game.new_game())

func _test_storage_peek(home: Dictionary) -> void:
	var peek = hud.storage_peek
	hover = Vector2i(home.x, home.y)
	hud._update_hint()
	peek.refresh(0.03)
	_st("en snabb passage över lagret ger ingen miniruta", not peek.visible)
	hover += Vector2i.ONE
	peek.refresh(0.17)
	_st("alla delar av centrallagret delar miniruta, saldo och behov", peek.visible and is_same(peek.depot, home)
		and peek.stock.size() == 5 and peek.needs.size() == 3 and peek.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud._inspect().is_empty())
	var screen := Vector2(1280,720)
	var pointer := Vector2(620,410)
	var box := Rect2(peek._place(pointer, screen), peek.size)
	_st("minirutan lämnar plats för klick precis ovanför pekaren", box.end.y == pointer.y - 14 and box.get_center().x == pointer.x)
	var inside := true
	for edge in [Vector2(1,1), Vector2(1279,1), Vector2(1,719), Vector2(1279,719)]:
		box = Rect2(peek._place(edge, screen), peek.size)
		inside = inside and Rect2(Vector2.ZERO, screen).encloses(box) and not box.has_point(edge)
	_st("minirutan ryms i alla fyra hörn utan att täcka pekaren", inside)
	home.inv.stal = 480
	peek.refresh(0.17)
	_st("inleverans visas direkt och uppfyllt behov lämnar plats åt brister", peek.stock.has("stal") and peek.needs.back() == "stal")
	home.inv.erase("stal")
	hover = Vector2i(26,64)
	peek.refresh(0.20)
	_st("ett vanligt lager visar sina egna varor och behov", peek.visible and peek.stock == ["ram"] and peek.needs == ["plat"])
	hover = null
	peek.refresh(0.01)
	_st("minirutan stängs direkt när pekaren lämnar lagret", not peek.visible)
	hover = Vector2i(home.x, home.y)
	peek.refresh(0.2)

func _test_depot_picker(p, home: Dictionary) -> void:
	p.hover = s.world.at(26,64).id
	hud.storage_peek.refresh(0.2)
	_st("distributionskartan visar behoven före val av mål", hud.storage_peek.visible and hud.storage_peek.needs == ["plat"] and p.dest == 0)
	p.find_child("Home", true, false).pressed.emit()
	hud.storage_peek.refresh(0.01)
	_st("jämförelselistan döljer minirutan", not hud.storage_peek.visible)
	p.hover = 0
	_st("utgångslagret går också att välja med innehåll och behov", p.selector.rows.size() == s.depots().size() and p.selector.rows.has(home.id))
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	_key(esc)
	_st("Esc från lagerlistan behåller kartan och förbindelsen", p.selector == null and p.editing and p.home == home.id and hud.distribution_panel.visible)
	p.find_child("OtherStorage", true, false).pressed.emit()
	var comparison = p.selector
	var depot: Dictionary = s.world.at(26, 64)
	var row: Dictionary = comparison.rows[depot.id]
	var wish: Label = row.items[0].get_child(0).get_child(1)
	_st("motlager visar varunamn och önskemål utan att erbjuda det egna lagret", comparison.rows.size() == s.depots().size() - 1
		and not comparison.rows.has(home.id) and row.node.visible and wish.text.contains(B.item_name("plat")) and wish.text.contains("0/280") and wish.text.begins_with("→"))
	comparison.search.text = B.item_name("litium").to_upper()
	comparison._filter(true)
	_st("varusökningen hittar det lager som har litium", not row.node.visible and comparison.rows[s.world.at(4,27).id].node.visible)
	comparison.search.text = "26, 64"
	comparison.matches.button_pressed = true
	comparison._filter(true)
	_st("koordinater och matchande varor väljer ingen väg i förväg", row.node.visible and row.match and p.dest == 0 and p.request.is_empty())
	var limits: Dictionary = depot.get("minimum", {})
	depot.minimum = {"ram":120}
	depot.inv.plat = 280
	comparison._refresh()
	var plate_stock: Label = row.items[1].get_child(0).get_child(1)
	var frame_stock: Label = row.items[1].get_child(1).get_child(1)
	_st("hela behov och reserver skyddas, matchningen uppdateras åt båda håll", not row.node.visible and not row.match and comparison.empty.visible
		and plate_stock.text.ends_with("0/280") and frame_stock.text.ends_with("0/120") and wish.text.ends_with("280/280"))
	if limits.is_empty():
		depot.erase("minimum")
	else:
		depot.minimum = limits
	depot.inv.erase("plat")
	comparison._refresh()
	_st("samma rad kommer tillbaka när varor kan levereras igen", row.node.visible and row.match and not comparison.empty.visible)
	comparison.find_child("ChooseDepot_" + str(depot.id), true, false).pressed.emit()
	_st("valet stänger listan och räknar väg till valt lager", p.selector == null and p.home == home.id and p.dest == depot.id and not p.request.is_empty())
	p.dest = 0
	p._plan()
	p._rebuild()

func _test_delivery_click() -> void:
	var truck = Game.Distribution.vehicle(s, 3)
	hud.show_distribution(true, truck.home, true)
	var p = hud.delivery_page
	p.kind = truck.kind
	p.dest = truck.legs[0].id
	p.path = truck.legs[0].path.duplicate()
	p._rebuild()
	var before: Dictionary = s.store.duplicate()
	var count: int = s.couriers.size()
	# Riktigt tryck och släpp utan beroende av skärmstorlek eller rullningsläge.
	var view := SubViewport.new()
	view.size = Vector2i(320, 48)
	add_child(view)
	p.start.reparent(view, false)
	p.start.position = Vector2.ZERO
	p.start.size = view.size
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = Vector2(view.size) / 2
		click.pressed = down
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		view.push_input(click, true)
		if down:
			p._update_values()
	view.queue_free()
	_st("Bygg och starta tål en saldouppdatering mitt i klicket och tar betalt en gång",
		not p.editing and s.couriers.size() == count + 1 and s.couriers[-1].kind == "box"
		and s.store == Grid.add_cost(before, B.BOX_COST, -1))

func _test_storage_traffic(home: Dictionary) -> void:
	var p = hud.storage_panel
	_st("fyra kopplade fordon syns direkt på hemmalagret, ett med två stopp",
		p.vehicles.size() == 4 and p.traffic.text == B.t("Active vehicles  %d/%d") % [0,4])
	var original: Dictionary = s.couriers[0]
	var van := original.duplicate(true)
	s.couriers[0] = van
	van.index = 0
	van.to = van.legs[0].id
	van.state = "out"
	van.carry = {"plat":40}
	van.booking = {"ram":20}
	var first = s.world.at(26,64)
	selected_id = first.id
	hud.show_storage()
	var row: Dictionary = p.vehicles[van.id]
	_st("mottagaren ser bara sitt fordon, riktning, last och bokad retur",
		p.vehicles.size() == 1 and p.traffic.text == B.t("Active vehicles  %d/%d") % [1,1]
		and row.route.text == B.t("From %s") % Game.Distribution.title(home)
		and row.cargo.text == "40 " + B.item_name("plat") and row.button.tooltip_text.contains(B.t("Booked for return")))
	van.state = "blocked"
	p.refresh(hud, first, true)
	_st("blockerad väg varnas i lagerhuvudet utan att fordonsknappen flyttas",
		p.traffic.text.contains(B.t("%d stopped") % 1) and row.state.text == B.t("Route blocked")
		and row.button == p.vehicles[van.id].button)
	van.state = "return"
	van.to = home.id
	van.carry = {"ram":20}
	van.booking = {}
	p.refresh(hud, first, true)
	_st("returlasten går från samma stopp till hemmalagret",
		row.route.text == B.t("To %s") % Game.Distribution.title(home) and row.cargo.text == "20 " + B.item_name("ram"))
	selected_id = van.legs[1].id
	hud.show_storage()
	row = p.vehicles[van.id]
	_st("en tur med det första lagret räknas inte hos det andra",
		p.traffic.text == B.t("Active vehicles  %d/%d") % [0,1] and row.state.text == B.t("Serving another stop") and not row.cargo.visible)
	row.button.pressed.emit()
	_st("fordonsraden öppnar rätt rutt från kundlagret", hud.distribution_panel.visible and hud.delivery_page.selected_vehicle == van.id and hud.delivery_page.home == home.id)
	van.legs.pop_back()
	hud.show_storage()
	_st("borttagen förbindelse försvinner även vid paus", p.vehicles.is_empty() and not p.fleet.visible and p.traffic.text == B.t("No distribution links"))
	s.couriers[0] = original
	selected_id = home.id
	hud.show_storage()

func _test_distribution() -> void:
	adopt(Demo.distribution())
	s.unlocks.erase("barare")
	hud.refresh_all()
	hud.show_library(true)
	_st("distribution väntar på forskningen Bäraren", not hud.distribution_btn.visible and not hud.page_tabs[hud.distribution_panel].visible
		and not hud.page_shortcut(KEY_U) and hud.library_visible())
	s.unlocks.append("barare")
	hud.refresh_all()
	hud.show_library(true)
	_st("distribution finns i toppraden och i översikten, biblioteket har kvar Linjer", hud.distribution_btn.visible and hud.page_tabs[hud.distribution_panel].visible
		and hud.lib_box.find_child("LibraryTab_distribution", true, false) == null and hud.lib_box.find_child("LibraryTab_linje", true, false) != null)
	hud.close_window()
	hud.distribution_btn.pressed.emit()
	_st("toppraden öppnar distribution direkt med rätt rubrik", hud.open_window() == "distribution" and hud.page_title.text == B.t("Distribution")
		and hud.page_tabs[hud.distribution_panel].button_pressed and not hud.library_visible())
	var new_link: Button = hud.delivery_page.find_child("NewLink", true, false)
	_st("Skapa förbindelse har en egen ikon på distributionskartan", new_link != null and new_link.icon == hud.ui_icon("transport_link"))
	hud.page_shortcut(KEY_B)
	_st("B går tillbaka till biblioteket", hud.library_visible() and not hud.distribution_panel.visible)
	hud.page_tabs[hud.distribution_panel].pressed.emit()
	_st("sidomenyn och U öppnar och stänger samma sida", hud.distribution_panel.visible and hud.page_shortcut(KEY_U) and not hud.window_visible())
	var a = s.world.at(24,44)
	_test_storage_peek(a)
	left_press(Vector2i(24,44))
	_st("ett klick öppnar samma lager och ersätter minirutan", hud.storage_panel.visible and hud.storage_panel.depot.id == a.id and not hud.storage_peek.visible)
	_test_storage_traffic(a)
	var keep = hud.storage_panel.find_child("Keep_stal", true, false)
	if keep != null:
		keep.item_selected.emit(0)
	_st("lagret kan skicka vidare hela påfyllningen", a.get("keep", {}).get("stal") == 0 and a.want.stal == 480)
	hud.show_distribution(true, a.id)
	var other = hud.delivery_page.find_child("Keep_stal", true, false)
	_st("samma gräns syns i distribution", other != null and other.text == "0")
	if other != null:
		other.item_selected.emit(other.item_count - 1)
	_st("hela målet kan skyddas igen från distribution", not a.has("keep") and Game.haul_limit(a,"stal") == 480)
	hud.close_window()
	left_press(Vector2i(24,44))
	hover = null
	var open: Button = hud.storage_panel.find_child("CreateLink",true,false)
	_st("samma ikon för Skapa förbindelse direkt från ett centrallager", open != null and open.icon == hud.ui_icon("transport_link"))
	if open != null:
		open.pressed.emit()
		var p = hud.delivery_page
		_st("kartvalet börjar vid rätt lager och visar fyra fordon", p != null and p.editing and p.home == a.id and p.find_child("Type_air",true,false) != null)
		_test_depot_picker(p, a)
		var bag: Dictionary = s.store
		var stock: Dictionary = a.inv
		s.store = {"plat":20, "motor":2}
		a.inv = {"plat":3}
		p.find_child("Type_moped",true,false).pressed.emit()
		p.dest = s.world.at(48,44).id
		p.path = s.couriers[1].legs[0].path.duplicate()
		p._preview()
		_st("flakmopeden visar saldon, alla brister och räknar närlager", p.costs.plat.text == "23/22" and p.costs.motor.text == "2/4" and p.start.disabled and p.status.text.contains(B.item_name("motor") + " × 2") and p.status.text.contains(B.item_name("kretskort") + " × 1"))
		s.store.motor = 4
		s.store.kretskort = 1
		p._update_values()
		_st("byggknappen öppnas direkt när rätt material finns", not p.start.disabled and p.costs.motor.text == "4/4" and p.costs.kretskort.text == "1/1")
		s.store = bag
		a.inv = stock
		hud.page_shortcut(KEY_T)
		hud.page_shortcut(KEY_U)
		_st("sidbyte bevarar en påbörjad förbindelse", hud.open_window() == "distribution" and hud.delivery_page == p and p.home == a.id and p.editing)
		p._exit_editor()
		p.map.size = Vector2(1400, 360)
		var bounds := Rect2(Vector2.ZERO, p.map.size)
		_st("Visa alla rymmer varje lager även på en bred karta", s.depots().all(func(d): return bounds.has_point(p._pixel(Grid.storage_center(d)))))
		p._zoom(0.5)
		var zoomed: float = p.span
		p.map.size = Vector2(550, 420)
		_st("egen kartzoom behålls när fönstret ändras", is_equal_approx(p.span, zoomed))
		hud.page_shortcut(KEY_B)
		hud.page_shortcut(KEY_U)
		_st("vald depå och egen zoom följer med tillbaka från biblioteket", hud.delivery_page == p and p.home == a.id and is_equal_approx(p.span, zoomed))
		_st("lagrets tabell visar samtliga behov och fordonskort",p.amounts.size() == 3 and p.statuses.size() == 4)
		p.find_child("Supply_van",true,false).pressed.emit()
		_st("leveransvalet ändrar bara detta lager",not Game.Distribution.enabled(a,"van") and Game.Distribution.enabled(s.world.at(26,64),"van"))
	follow_courier(2)
	_st("följknappen visar flakmopeden och lämnar spelaren på plats",issue_focus.get("courier",0) == 2 and not hud.window_visible() and s.player == Vector2(28.5,46.5))
	stop_watch()
	hud.show_distribution(true, s.world.at(26,64).id)
	_st("en direktlänk väljer det andra lagret", hud.delivery_page.home == s.world.at(26,64).id and not hud.delivery_page.editing)
	hud.close_window()
	var moped = Game.Distribution.vehicle(s, 2)
	moped.state = "blocked"
	moped.waiting = s.tick_n - 5 * B.TPS
	hud.advisor.open_tip(Hud.Advisor.route_tip(s))
	_st("vägrådet öppnar rätt förbindelse utan att ändra rutten", hud.open_window() == "distribution" and hud.delivery_page.selected_vehicle == 2 and hud.delivery_page.home == moped.home and moped.state == "blocked")
	_test_delivery_click()
	var vehicle = Game.Distribution.vehicle(s, 2)
	var page = hud.delivery_page
	for i in Game.Distribution.MAX_FLEET - s.couriers.size():
		s.store = Game.Distribution.VEHICLES[vehicle.kind].cost.duplicate()
		s.distribution_link(vehicle.home, vehicle.legs[0].id, vehicle.kind, 0, vehicle.legs[0].path)
	_st("provfabriken kan fylla alla 24 platser", s.couriers.size() == 24)
	page._edit(0)
	_st("full distribution syns innan målval och visar hur man lägger till stopp", page.start.disabled and page.status.text.contains(B.t("+ Stop"))
		and page.body.get_children().any(func(node): return node is Label and node.text.contains("24/24")))
	page._edit(vehicle.id)
	_st("befintligt fordon kan välja nytt mål trots full fordonspark", page.status.text == B.t("Choose a second storage to see the route."))
	adopt(Game.new_game())
	_st("byte av spel släpper den gamla distributionskartan", hud.delivery_page == null and not hud.window_visible() and not hud.distribution_btn.visible)

func _selftest(f: int) -> void:
	match f:
		5:
			s.player = Vector2(27.5, 13.5)
			s.set_mining(Vector2i(27, 9))
		60:
			s.set_mining(null)
			_st("brytning ger metall", s.store.get("metall", 0) > 0)
			s.store["metall"] = s.store.get("metall", 0) + 12
			s.player = Vector2(12.5, 17.5)
		70:
			toggle_bench()
			_st("E vid bänken öppnar bänken", view == "bench")
		80:
			if is_equal_approx(zoom, 1.0):
				var visible_ports := true
				for port in s.bench.grid.entities:
					if port.kind in ["source", "sink"]:
						var pt := camera.unproject_position(BENCH_ORIGIN + Vector3(port.x + 0.5, 0, port.y + 0.5))
						visible_ports = visible_ports and hud.bench_space().has_point(pt)
				_st("alla bänkens luckor syns mellan panelerna", visible_ports)
			var h = s.bench.grid.entities.filter(func(e): return e.kind == "source" and e.item == "metall")[0]
			left_press(Vector2i(h.x, h.y))
			_st("klick på luckan lägger i metall", h.stock >= 10)
		90:
			rotate_camera(1)
			for i in 400:
				s.tick()
		200:
			_st("plåt kommer till ryggsäcken", s.store.get("plat", 0) > 0)
			_leave_bench()
			s.unlocks.append_array(["drill", "montering", "recipe:motor", "splitter", "floor", "bridge", "lager"])
			s.store = {"plat": 200, "trad": 100}
			s.player = Vector2(26.5, 14.5)
			set_tool({"kind": "drill"})
			rot = 1
			left_press(Vector2i(26, 10))
			_st("borr på malm", s.world.at(26, 10) != null and s.world.at(26, 10).kind == "drill")
			set_tool({"kind": "belt"})
			left_press(Vector2i(28, 10))
			drag_to(Vector2i(31, 10))
			drag_to(Vector2i(31, 14))
			drag = null
			var corner = s.world.at(31, 10)
			_st("dragna band svänger i en böj", corner != null and s.world.belt_shape(corner, s) != 0)
			drag = {"kind": "build", "last": Vector2i(29, 7)}
			s.build("floor", {"kind": "belt"}, 29, 7, 2)
			drag_to(Vector2i(29, 13))
			drag = null
			_st("korsande band ger bandbro", s.world.at(29, 10) != null and s.world.at(29, 10).kind == "bridge")
		230:
			_st("bandets böj ritas", world_view.shapes.values().has(1) or world_view.shapes.values().has(-1))
			var shot_dir: String = args.get("stdir", "")
			if shot_dir != "":
				get_viewport().get_texture().get_image().save_png(shot_dir + "/selftest-band.png")
		260:
			Demo.load_bench(s)
			for e in s.bench.grid.entities:
				if e.kind == "source":
					e.stock = 40
			s.order_idx = 3
			_enter_bench(true)
			do_seal()
			if _seal_job != null: _finish_seal()
			_st("första förseglingen ger en container att ställa ut", s.phase == "floor" and tool.kind == "copy")
			_st("förseglingen visar ritningen utan att fånga klick", is_instance_valid(_seal_view) and _seal_view.mouse_filter == Control.MOUSE_FILTER_IGNORE)
			_handle_events()
			_st("notisen väntar på att lådan ska vikas ihop", hud._first_notes.any(func(n): return n.kind == "seal" and n.product == "motor"))
			var held := _placement_model(tool, _ghost_model(tool))
			_st("placeringsmodellen visar samma produkt som förseglingen", held.has_node("Lid/Badge_motor"))
			held.free()
			var press := InputEventMouseButton.new()
			press.button_index = MOUSE_BUTTON_LEFT
			press.pressed = true
			_input(press)
			_st("första klicket stänger förseglingen och behåller byggverktyget", _seal_view == null and tool.kind == "copy")
			s.player = Vector2(36.5, 18.5)
			left_press(Vector2i(38, 12))
			var inst = s.world.at(38, 12)
			_st("containern står i världen", inst != null and inst.kind == "instance")
			if inst != null:
				toggle_insyn(inst)
				_st("insyn öppnas", insyn.size() == 1)
				_st("insyn har en gemensam botten och portkant", insyn.has(inst.id) and insyn[inst.id].get_node("Tray").mesh.get_surface_count() == 1)
		290:
			var placed = s.world.at(38, 12)
			var body: Node3D = world_view.nodes.get(placed.id) if placed else null
			var signs := body.get_children().filter(func(n): return n.is_in_group("near_sign")) if body else []
			var expected := [Models.icons.port_board("metall", "in"), Models.icons.port_board("koppar", "in"), Models.icons.port_board("motor", "out")]
			for sign in signs:
				if sign is Sprite3D and sign.no_depth_test and sign.pixel_size * sign.texture.get_width() <= 1.0:
					expected.erase(sign.texture)
			_st("portskyltar ryms på varsitt band och visar metall in, koppar in och motor ut", signs.size() == 3 and expected.is_empty())
			var shot_dir: String = args.get("stdir", "")
			if shot_dir != "":
				get_viewport().get_texture().get_image().save_png(shot_dir + "/selftest-insyn.png")
		300:
			toggle_bench(true)
			_st("Tab öppnar ritbordet", view == "bench")
			hud.open_module("m1")
			var ports_in = s.bench.grid.entities.filter(func(e): return e.kind == "source")
			if not ports_in.is_empty():
				var pc := Vector2i(ports_in[0].x, ports_in[0].y)
				var was: String = ports_in[0].item
				set_tool({"kind": "belt"})
				left_press(pc)
				_st("ett klick väljer inporten på ritbordet", selected_id == ports_in[0].id)
				act("place_port", [pc.x, pc.y, "in", "kisel"])
				var np = s.bench.grid.at(pc.x, pc.y)
				_st("inporten byter vara och är fortfarande vald", np != null and np.item == "kisel" and selected_id == np.id)
				if args.get("stshot", "") == "port":
					get_viewport().get_texture().get_image().save_png(args.get("stdir", ".") + "/port_vald.png")
				act("place_port", [pc.x, pc.y, "in", was])
				selected_id = -1
			else:
				_st("ritbordet har en inport", false)
			do_seal()
			_st("provkörning visar förlopp", _seal_job != null and hud.preview_panel.visible and hud._measure_bar != null)
			resolve_preview("cancel")
			_st("avbrutet prov lämnar ritningen orörd", preview == null and _seal_thread == null and not hud.preview_panel.visible and s.get_module("m1").versions.size() == 1)
			do_seal()
			if _seal_job != null: _finish_seal()
			_st("omförsegling visar förhandsvisning", preview != null and hud.preview_panel.visible and hud._measure_bar == null)
		330:
			var shot_dir: String = args.get("stdir", "")
			if shot_dir != "":
				get_viewport().get_texture().get_image().save_png(shot_dir + "/selftest-forhandsvisning.png")
		340:
			resolve_preview("update")
			_st("uppdatera alla startar vågen", s.get_module("m1").versions.size() == 2)
			_leave_bench()
			set_tool({"kind":"select"})
			var copies: Array = s.containers()
			if not copies.is_empty():
				selected_id = copies[-1].id
				hud.refresh_context()
				_st("vald kopia har egna uppgifter om uppdateringen", hud.context_box.has_node("CopyUpdate") and hud.context_box.get_node("CopyUpdate").chosen == selected_id)
				hud.show_updates("m1", selected_id)
				var tracker = hud.lib_box.get_node_or_null("UpgradeList")
				_st("uppdateringar i biblioteket öppnar rätt kopia", tracker != null and tracker.chosen == selected_id and tracker.rows.size() == copies.size())
				if tracker != null:
					tracker.filter.pressed.emit()
					_st("filtrera uppdateringar utan att förlora raden", tracker.pending_only and tracker.rows.has(selected_id))
				hud.close_window()
				hud.lib_tab = "alla"
				selected_id = -1
			else:
				_st("en kopia finns i uppdateringsvyn", false)
			s.player = Vector2(36.5, 18.5)
			set_tool({"kind": "belt"})
		350:
			set_tool({"kind": "lager"})
			left_press(Vector2i(36, 22))
			var lg = s.world.at(36, 22)
			_st("lagret går att ställa ut", lg != null and lg.kind == "sink" and lg.role == "depot")
			undo_gesture += 1
			do_remove("floor", 36, 22)
			var gone: bool = s.world.at(36, 22) == null
			undo_remove()
			_st("Ctrl+Z ställer tillbaka det rivna", gone and s.world.at(36, 22) != null)
			undo_gesture += 1
			do_remove("floor", 38, 12)
			var gone2: bool = s.world.at(38, 12) == null
			undo_remove()
			_st("Ctrl+Z ställer tillbaka en riven container", gone2 and s.world.at(38, 12) != null and s.world.at(38, 12).kind == "instance")
			set_tool({"kind": "belt"})
		360:
			# lärlingen: ställ ut, visa en syssla för hand, se den arbeta
			s.unlocks.append("robot")
			s.store = Grid.add_cost(s.store, B.ROBOT_COST)
			s.player = Vector2(27.5, 13.5)
			set_tool({"kind": "robot"})
			left_press(Vector2i(27, 15))
			_st("lärlingen ställs ut med verktyget", s.robots.size() == 1)
			set_tool({"kind": "select"})
			left_press(Vector2i(27, 15))
			_st("ett klick väljer lärlingen", selected_robot == 1)
			start_teach(1)
			s.set_mining(Vector2i(27, 12))
			for i in 30:
				s.tick()
		385:
			s.set_mining(null)
			_st("det jag bryter medan den tittar blir steg", teach != null and teach.steps.size() == 1 and teach.steps[0].n >= 1)
			finish_teach()
			_st("Klar ger lärlingen sysslan", teach == null and s.chores.size() == 1 and s.robots[0].chore == "s1")
			_handle_events()
			_st("lärlingens nya syssla bekräftas med rätt råvara", hud._first_notes.any(func(n): return n.kind == "first_chore" and n.product == "metall"))
			var pause_job = hud.context_box.find_child("PauseChore", true, false)
			if pause_job:
				pause_job.pressed.emit()
			var resume_job = hud.context_box.find_child("ResumeChore", true, false)
			_st("en ensam lärling kan bygga tills vidare", resume_job != null and s.robots[0].get("paused_chore") == "s1")
			if resume_job:
				resume_job.pressed.emit()
			_st("återgå startar om samma syssla", s.robots[0].chore == "s1" and not s.robots[0].has("paused_chore"))
			s.store["metall"] = 0
			s.player = Vector2(36.5, 18.5)
			for i in 200:
				s.tick()
			_st("lärlingen bryter själv och bär det", Game.carried(s.robots[0]) > 0 and int(s.store.get("metall", 0)) == 0 and robot_nodes.has(1))
			watch(1)
			hud.refresh_context()
			_st("Följ visar rätt lärling med last och arbetssteg", selected_robot == 1 and watch_robot == 1 and hud._robot_readout != null and hud._robot_readout.text.contains(B.t("Load %d/%d") % [Game.carried(s.robots[0]), s.robot_carry_max()]))
			stop_watch()
			# lagret: välj det, lägg i och ta ur
			s.player = Vector2(36.5, 20.5)
			s.store["motor"] = int(s.store.get("motor", 0)) + 5
			var m0: int = s.store.motor
			set_tool({"kind": "select"})
			left_press(Vector2i(36, 22))
			var lg2 = s.world.at(36, 22)
			_st("ett klick väljer lagret", lg2 != null and selected_id == lg2.id)
			act("lager_put", [36, 22, "motor", 0])
			_st("jag lägger motorer i lagret", lg2 != null and int(lg2.get("inv", {}).get("motor", 0)) == m0 and int(s.store.motor) == 0)
			act("lager_take", [36, 22, "", 0])
			_st("jag tar ur lagret", int(s.store.motor) == m0)
			start_teach(1)
			left_press(Vector2i(36, 22))
			_st("klicket på lagret blir ett steg i sysslan", teach != null and teach.steps.size() == 1 and teach.steps[0].k == "feed")
			cancel_teach()
			# mataren: ställ ut, fyll på med ett klick, och visa lärlingen att bära dit
			s.unlocks.append("matare")
			s.store = Grid.add_cost(s.store, {"plat": 8, "motor": 1, "kristall": 3})
			s.player = Vector2(27.5, 16.5)
			set_tool({"kind": "matare"})
			left_press(Vector2i(27, 18))
			var fe = s.world.at(27, 18)
			_st("mataren ställs ut med verktyget", fe != null and fe.kind == "source" and fe.role == "feeder")
			set_tool({"kind": "select"})
			left_press(Vector2i(27, 18))
			_st("ett klick fyller mataren ur ryggsäcken", fe != null and fe.stock == 3 and int(s.store.get("kristall", 0)) == 0)
			start_teach(1)
			left_press(Vector2i(27, 18))
			_st("klicket på mataren blir ett steg i sysslan", teach != null and teach.steps.size() == 1 and teach.steps[0].k == "feed")
			cancel_teach()
			hud.refresh_tools()
			# lastbilen: flaket byggs, lastas ur ryggsäcken och lossas i ett lager
			for u in ["bil", "lastbil"]:
				if not s.has_unlock(u):
					s.unlocks.append(u)
			s.store = Grid.add_cost(Grid.add_cost(s.store, B.TRUCK_COST), {"plat": 46})
			if s.car == null:
				s.store = Grid.add_cost(s.store, B.CAR_COST)
				s.player = Vector2(30.5, 31.5)
				s.build_car()
			if s.car != null:
				act("buy_truck", [])
				_st("flaket byggs på bilen", s.has_truck())
				if not s.in_car:
					s.player = Vector2(s.car.x + 1.6, s.car.y)
					s.toggle_car()
				act("truck_put", ["plat", 20])
				_update_car(0.016)
				_st("en bunt ur ryggsäcken ligger på flaket och syns som en låda", s.in_car and int(s.bed().inv.get("plat", 0)) == 20
					and truck_bed != null and truck_bed.find_child("Crates", true, false).get_child_count() >= 1)
				var cp := Vector2i(floori(s.car.x), floori(s.car.y) + 2)
				s.in_car = false
				var keep_pos: Vector2 = s.player
				s.player = Vector2(cp.x + 0.5, cp.y + 2.0)
				s.build("floor", {"kind": "lager"}, cp.x, cp.y, 0, false)
				s.player = keep_pos
				s.in_car = true
				var tl = s.world.at(cp.x, cp.y)
				if tl != null and tl.kind == "sink":
					_st("lagret intill hittas från förarplatsen", s.truck_depot() == tl)
					hud.refresh_context()
					var crate: Button = hud._flat_ui.grid.get_child(0)
					var tip := crate.tooltip_text
					s.player = Vector2(-158, 100)
					hud.refresh_context()
					_st("flakets knapp beskriver ryggsäcken utom räckhåll", hud._truck_stop == null and crate.tooltip_text != tip)
					s.player = keep_pos
					hud.refresh_context()
					_st("samma flakknapp växlar tillbaka till lagret", is_same(crate, hud._flat_ui.grid.get_child(0)) and crate.tooltip_text == tip)
					crate.pressed.emit()
					_st("flaket lossas i lagret", int(tl.inv.get("plat", 0)) == 20 and Grid.inv_total(s.bed()) == 0)
					hud.refresh_context()
					# bäraren: rutten spelas in från lastbilen, och bäraren byggs av den
					s.unlocks.append("barare")
					s.store = Grid.add_cost(s.store, B.CARRIER_COST)
					start_route(-1)
					_st("inspelningen börjar från lastbilen", route_rec != null)
					act("truck_load", [cp.x, cp.y, "plat", 20])
					_st("det jag lastar blir ett stopp i rutten", route_rec.steps.size() == 1 and route_rec.steps[0].k == "load" and route_rec.steps[0].items == ["plat"])
					s.player += Vector2(3.5, 0)
					_route_sample()
					_st("vägen jag kör blir en vägpunkt", route_rec.steps.size() == 2 and route_rec.steps[1].k == "go")
					s.player -= Vector2(3.5, 0)
					act("truck_unload", [cp.x, cp.y, "", 0])
					hud.refresh_context()
					finish_route()
					_st("Klar bygger en bärare med rutten", route_rec == null and s.carriers.size() == 1 and s.carriers[0].route.size() == 3 and selected_carrier == 1)
					_update_carriers(0.016)
					hud.refresh_context()
					_st("bäraren ritas i världen och rutten på marken", carrier_nodes.has(1) and route_root != null and route_root.get_child_count() >= 3)
					act("scrap_carrier", [1])
					_update_carriers(0.016)
					_st("skrotad bärare försvinner", s.carriers.is_empty() and carrier_nodes.is_empty())
				s.toggle_car()
			# ritningsstämpeln: dra ut ett område, stämpla det, bygg en plats själv
			s.unlocks.append("mall")
			set_tool({"kind": "mall"})
			left_press(Vector2i(29, 9))
			mark.b = Vector2i(34, 10)
			finish_mark()
			_st("ett utdraget område blir en mall, och stämpeln hamnar i handen", s.templates.size() == 1 and tool.kind == "stamp")
			var turn_key := InputEventKey.new()
			turn_key.keycode = KEY_R
			turn_key.pressed = true
			var first_rot := rot
			var original_template: Dictionary = s.templates[0].duplicate(true)
			_key(turn_key)
			_update_mall()
			_st("R vrider den markerade mallen och visar de nya måtten", tool.get("turns") == 1 and stamp_shape.get("w") == original_template.h and stamp_shape.get("h") == original_template.w and hud.turn_buttons.visible)
			turn_key.shift_pressed = true
			_key(turn_key)
			_st("Skift+R vrider tillbaka utan att ändra det enskilda verktyget", tool.get("turns") == 0 and rot == first_rot)
			hud.turn_buttons.get_child(1).pressed.emit()
			_st("pilen moturs ger ett kvarts varv åt vänster", tool.get("turns") == 3)
			hud.turn_buttons.get_child(0).pressed.emit()
			_update_mall()
			_st("pilen medurs återställer förhandsvisningen och originalet är orört", stamp_shape == original_template and s.templates[0] == original_template)
			var sp = Demo.stamp_spot(s, "t1", Vector2i(36, 16))
			if sp != null:
				s.player = Vector2(sp.x + 3.0, sp.y + 3.5)
				left_press(sp)
				_st("ett klick stämplar mallen som byggplatser", s.sites.size() == s.templates[0].parts.size())
				_update_mall()
				_st("byggplatserna ritas i världen", site_root.get_child_count() >= s.sites.size())
				s.store = Grid.add_cost(s.store, {"plat": 20, "trad": 10})
				set_tool({"kind": "select"})
				var n_sites: int = s.sites.size()
				left_press(sp)
				_st("ett klick på en byggplats bygger den ur ryggsäcken", s.sites.size() == n_sites - 1 and s.world.at(sp.x, sp.y) != null)
				act("clear_sites", [])
				_st("byggplatserna går att ta bort", s.sites.is_empty())
			# hallen: ett tomt hallutkast, en container ur verktygsraden, och försegling
			s.unlocks.append("hall")
			if view != "bench":
				toggle_bench(true)
			act("new_hall", [])
			_st("Ny hall ger en större ram", s.bench_level() == 2 and s.bench.frame == B.HALL_START)
			_st("hallens verktygsrad har containrar men inga maskiner", hud.palette().any(func(q): return q.tool.kind == "copy")
				and not hud.palette().any(func(q): return q.tool.kind == "machine"))
			_test_hall_picker()
			left_press(Vector2i(3, 1))
			var hc = s.bench.grid.at(3, 1)
			_st("containern ställs i hallen med verktyget", hc != null and hc.kind == "instance")
			Demo.hall_draft(s)
			act("seal", ["Provhall"])
			_st("hallen förseglas och hamnar i biblioteket", s.library.size() >= 2 and s.module_level(s.library[-1].id) == 2 and s.library[-1].name == "Provhall")
			_test_library_picker()
			act("new_design", [])
			_st("Nytt utkast ger ett vanligt ritbord igen", s.bench_level() == 1 and s.bench.frame == Vector2i(B.BENCH_W, B.BENCH_H))
			toggle_bench(true)
			set_tool({"kind": "belt"})
		390:
			# huvudmenyn: Esc öppnar den när inget annat finns att stänga, och spelet står still
			set_tool({"kind": "select"})
			if view == "bench":
				_leave_bench()
			var esc := InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			_key(esc)
			_st("Esc öppnar huvudmenyn", hud.menu_visible() and halted())
			for pg in ["ladda", "spara", "installningar"]:
				hud.show_menu(true, pg)
			_key(esc)
			_st("Esc stänger huvudmenyn", not hud.menu_visible() and not halted())
			_st("namn på sparningar blir filnamn", save_name("  Min: fabrik/2?  ") == "Min. fabrik2")
			if args.has("save"):
				# bara med --save=fil, så att provet aldrig skriver bland de riktiga sparningarna
				var n_lib: int = s.library.size()
				s.play_ms = 120000.0
				_st("spara med namn", save_as("Prov ett") == null and list_saves().any(func(q): return q.name == "Prov ett"))
				new_game()
				_st("nytt spel börjar om", s.library.is_empty() and s.tick_n == 0)
				_st("nytt spel lägger undan det gamla", list_saves().any(func(q): return q.name.begins_with("Auto ")))
				hud.show_menu(true, "ladda")
				for row in hud.menu_saves.get_child(0).get_children():
					if row.get_child(0).text == "Prov ett":
						row.get_child(2).pressed.emit()
						break
				_st("ladda ger spelet tillbaka", s.library.size() == n_lib and return_stamp > 0)
				var welcome = hud.menu_page.find_child("Greeting", true, false)
				_st("namngiven sparning öppnar pausad återblick", hud.menu_visible() and halted() and welcome != null and welcome.text == B.t("Welcome back"))
				hud.show_menu(false)
				delete_save(saves_dir().path_join("Prov ett.sav"))
				_st("ta bort en sparning", not list_saves().any(func(q): return q.name == "Prov ett"))
			# språkbytet prövas utan att valet sparas
			var lang0: String = B.lang
			var seal0: String = B.t("Seal the bench")
			set_language("sv" if lang0 == "en" else "en", false)
			var swapped: bool = hud != null and hud.menu_visible() and B.lang != lang0 and B.t("Seal the bench") != seal0
			set_language(lang0, false)
			hud.show_menu(false)
			_st("språket byts direkt och rutorna byggs om", swapped and B.lang == lang0 and B.t("Seal the bench") == seal0)
			# fältreläet: bygg relä + el långt bort, hoppa dit i fjärrvy, lägg byggplats på distans, tillbaka med Esc
			s.unlocks.append_array(["rela", "vind"])
			s.store = Grid.add_cost(s.store, {"plat": 40, "stal": 20, "kretskort": 20, "trad": 40, "motor": 10})
			var rcx: int = int(B.ICE_FIELD.x) + 4
			var rcy: int = int(B.ICE_FIELD.y) + 9
			s.build("floor", {"kind": "rela"}, rcx, rcy, 0, false)
			s.build("floor", {"kind": "power", "ptype": "vind"}, rcx + 3, rcy, 0, false)
			s.tick()
			enter_remote(Vector2(rcx + 1.0, rcy + 1.0))
			_update_relay_rings()
			hud.update(0.016)
			_st("fjärrvyn hoppar till fältreläet och ritar täckningsringen", is_remote() and relay_rings_root != null and relay_rings_root.visible and relay_rings_root.get_child_count() >= 1 and hud.watch_btn.visible)
			set_tool({"kind": "belt"})
			left_press(Vector2i(rcx - 2, rcy))
			_st("klick i fjärrvy lägger byggplats långt från gubben", s.site_at(rcx - 2, rcy) != null)
			drag = null
			s.unlocks.append_array(["vatska", "aluminium"])
			var ref_at := Vector2i(rcx - 3, rcy + 4)
			var stock_before: Dictionary = s.store.duplicate()
			set_tool({"kind": "vatska", "vt": "raffinaderi"})
			hover = ref_at
			_update_ghost()
			_st("raffinaderiet inom reläet visar lärlingsbygge i stället för avståndsfel", not build_error and build_hint == B.t("Apprentice builds") and ghost.visible)
			left_press(ref_at)
			var refinery_site = s.site_at(ref_at.x + 2, ref_at.y + 2)
			_st("fjärrklick lägger en byggplats för hela raffinaderiet", refinery_site != null and refinery_site.t.vt == "raffinaderi" and s.store == stock_before)
			set_tool({"kind": "vatska", "vt": "ror"})
			var pipe_button = hud.tools_box.get_child(0)
			left_press(ref_at + Vector2i.ONE)
			drag_to(ref_at + Vector2i(5, 1))
			drag_to(ref_at + Vector2i(5, 1))
			_st("ett rördrag behåller verktygsradens knappar", is_same(pipe_button, hud.tools_box.get_child(0)))
			drag = null
			var last_pipe = s.site_at(ref_at.x + 5, ref_at.y + 1)
			_st("rör kan dras från en väntande maskin utan att ta ur ryggsäcken", last_pipe != null and last_pipe.t.vt == "ror" and s.store == stock_before)
			var test_keys: Array = s.unlocks.duplicate()
			s.unlocks.append_array(["lastbil", "odling", "matare", "sol", "biokraft", "batteribank", "skordare", "batteri", "fraktion"])
			var available: Array = hud.palette().map(func(p): return p.tool)
			var floor_tools: Array = available.filter(func(t): return t.kind not in ["select", "robot"])
			for vt in B.FLUID_PARTS:
				var liquid_tool := {"kind": "vatska", "vt": vt}
				if hud.tool_opens_menu(liquid_tool):
					floor_tools.append(liquid_tool)
			for m in s.library:
				floor_tools.append({"kind": "copy", "module_id": m.id})
			_st("alla byggverktyg i golvmenyn, rörmenyn och biblioteket kan fjärrplaneras", floor_tools.all(
				func(t): return _remote_site_tool(t, ref_at) and _ghost_model(t) != ""))
			_st("menyerna täcker alla upplåsta byggdelar", B.LOGISTICS_COST.keys().all(func(k): return available.any(func(t): return t.kind == k))
				and B.POWER.keys().all(func(k): return available.has({"kind": "power", "ptype": k}))
				and B.FLUID_PARTS.keys().all(func(k): return floor_tools.has({"kind": "vatska", "vt": k})))
			var home_pos: Vector2 = s.player
			s.player = Vector2(ref_at)
			var near_pos := ref_at + Vector2i(-2, 0)
			set_tool({"kind": "matare"})
			left_press(near_pos)
			_st("även nära spelaren ger fjärrvyn byggplatser och använder lagren", s.site_at(near_pos.x, near_pos.y) != null
				and s.world.at(near_pos.x, near_pos.y) == null and s.store == stock_before)
			s.player = home_pos
			var tank_at := ref_at + Vector2i(8, 1)
			set_tool({"kind": "vatska", "vt": "tank"})
			left_press(tank_at)
			set_tool({"kind": "vatska", "vt": "ror"})
			start_plan(ref_at + Vector2i(5, 1))
			plan_to(tank_at)
			_st("Ctrl-drag fäster i rörets och tankens ritningar", drag.plan.sites and drag.plan.error == "" and drag.plan.cells.size() == 2)
			finish_plan(tank_at)
			var end_pipe = s.site_at(tank_at.x - 1, tank_at.y)
			_st("Ctrl-drag med rör gör byggplatser utan att ta ur ryggsäcken", end_pipe != null and end_pipe.t.vt == "ror" and s.store == stock_before)
			var store_at := ref_at + Vector2i(6, 5)
			set_tool({"kind": "central"})
			left_press(store_at)
			set_tool({"kind": "belt"})
			start_plan(store_at + Vector2i(-4, 0))
			finish_plan(store_at)
			var end_belt = s.site_at(store_at.x - 1, store_at.y)
			_st("Ctrl-drag med band går in i ett planerat centrallager", end_belt != null and end_belt.t.kind == "belt" and end_belt.rot == 1 and s.store == stock_before)
			s.unlocks = test_keys
			_key(esc)
			_key(esc)
			_st("Esc i fjärrvy lägger undan verktyget och tar kameran hem", not is_remote() and tool.kind == "select")
		391:
			var ev := InputEventKey.new()
			ev.keycode = KEY_Q
			mouse_down = true
			mid_drag = true
			drag = {"kind": "build", "last": Vector2i.ZERO}
			_key(ev)
			_st("Q avslutar ett drag och öppnar bara ryggsäcken", hud.open_window() == "ryggsäck" and not mouse_down and not mid_drag and drag == null)
			var original_rot := rot
			ev.keycode = KEY_R
			_key(ev)
			ev.keycode = KEY_2
			_key(ev)
			_st("ett öppet fönster skyddar byggverktyget", rot == original_rot and tool.kind == "select")
			ev.keycode = KEY_F
			ev.ctrl_pressed = true
			_key(ev)
			_st("Ctrl+F byter till recept och sätter fokus i sökrutan", hud.open_window() == "recept" and _typing() and hud.book_list.get_child_count() > 5)
			hud.book_search.text = B.item_name("trad").to_upper()
			hud._update_book()
			_st("recept går att söka på översatt namn", hud.book_item == "trad")
		392:
			var ev := InputEventKey.new()
			ev.keycode = KEY_ESCAPE
			_key(ev)
			_st("Esc stänger sökrutan utan att öppna menyn", not hud.window_visible() and not _typing() and not hud.menu_visible())
			ev.keycode = KEY_F1
			_key(ev)
			_st("F1 visar hjälpen", hud.open_window() == "hjälp")
			ev.keycode = KEY_ESCAPE
			_key(ev)
			_st("Esc stänger hjälpen och återgår till fabriken", not hud.window_visible() and not hud.menu_visible())
		393:
			hud.show_book(true, "manlandare")
			_st("ett direktval avslöjar inte ett låst recept", hud.book_item != "manlandare" and not hud.book_rows.has("manlandare"))
			hud.show_book(true, "plat")
			_st("ett känt direktval visar plåt även efter en annan sökning", hud.book_item == "plat" and hud.book_search.text.is_empty())
			hud.book_search.text = "zzzzzz"
			hud._update_book()
		394:
			_st("en tom träfflista visar ingen gammal produkt", hud.book_right.get_child_count() == 0)
			hud.close_window()
		395:
			if not saving:
				adopt(Demo.build("rorbro"))
				var pump = s.world.entities.filter(func(e): return e.get("vt") == "pump").front()
				if pump == null:
					_st("pump i rördemot", false)
					return
				var o := Vector2i(pump.x, pump.y)
				set_tool({"kind": "vatska", "vt": "ror"})
				hover = o + Vector2i(4, 2)
				_update_ghost()
				_st("rörförhandsvisningen visar båda fästena", not build_error and build_contacts.size() == 2 and s.world.at(hover.x, hover.y) == null)
				left_press(o + Vector2i(0, 4))
				drag_to(o + Vector2i(3, 4))
				drag_to(o + Vector2i(3, 5))
				drag = null
				var end = o + Vector2i(3, 5)
				var pipe = s.world.at(end.x, end.y)
				_st("drag från maskinens inre förlänger ett befintligt rör", pipe != null and pipe.get("vt") == "ror" and pipe.fk == "rasav")
				if pipe != null:
					do_remove("floor", end.x, end.y)
					var gone: bool = s.world.at(end.x, end.y) == null
					undo_remove()
					_st("rivning och ångra återställer kopplingen", gone and s.world.at(end.x, end.y) != null and s.world.at(end.x, end.y).fk == "rasav")
				set_tool({"kind": "vatska", "vt": "pump"})
				hover = o + Vector2i(9, 6)
				_update_ghost()
				_st("pumpen får byggfel på land", build_error and build_hint == B.t("The water pump must stand at the edge of a lake."))
				set_tool({"kind": "select"})
		396:
			if not saving:
				adopt(Demo.build("produktion"))
				var shortcut := InputEventKey.new()
				shortcut.keycode = KEY_T
				_key(shortcut)
				var panel = hud.production_panel
				_st("T öppnar produktionsöversikten med uppmätta varor", panel.visible and panel._rows.has("koppar") and panel._rows.has("motor"))
				panel._periods[2].pressed.emit()
				_st("tio minuter visar uppmätt takt", panel.period == 600 and panel.report.elapsed == 156 and panel._result.text.ends_with("/min"))
				panel._periods[3].pressed.emit()
				panel._rows.motor.button.pressed.emit()
				_st("totalt visar antal och ackumulerad kurva", panel.period == 0 and panel.report.rows.motor.rates == s.production.totals().motor and panel._result.text.ends_with(B.t(" units")) and panel._chart.values[-1].x == panel.report.rows.motor.rates.x)
				panel._rows.rasav.button.pressed.emit()
				_st("totala vätskor visas i liter", panel._result.text.ends_with(" L") and panel._scope.text.contains(B.t("Total since the start")))
				panel._periods[1].pressed.emit()
				panel._filters[1].pressed.emit()
				_st("bristfiltret hittar ett lokalt stopp även under fem minuter", panel.period == 300 and panel.report.elapsed == 156 and panel._rows.has("koppar") and not panel._rows.has("vatten"))
				panel._filters[0].pressed.emit()
				shortcut.keycode = KEY_F
				shortcut.ctrl_pressed = true
				_key(shortcut)
				panel.search.text = B.item_name("koppar").to_upper()
				panel.search.text_changed.emit(panel.search.text)
				_st("Ctrl+F söker i produktionslistan på spelets språk", panel.search.has_focus() and panel._rows.keys() == ["koppar"])
				panel._rows.koppar.button.pressed.emit()
				var previous: Vector2 = s.player
				panel._locate.pressed.emit()
				_st("Visa stopp i översikten visar rätt bandruta utan att flytta spelaren", not hud.window_visible() and issue_focus.get("pos") == Vector3(37.5, 0, 22.5) and previous == s.player)
				hud.update(0.2)
				_st("den utpekade bandluckan markeras redan före ordinarie varning", hud.flow_overlay._gaps.size() == 1 and hud.flow_overlay._gaps[0].cell == Vector2i(37, 22))
				stop_watch()
				adopt(Demo.build("fel"))
				world_view.set_alert_mode("symbol")
				hud._update_trouble(1.0)
				hud._fit_factory_panel(350)
				_st("hopfälld bevakning visar driftstoppen", hud.monitor_stops.is_visible_in_tree() and hud.monitor_stops.text == B.t("Stops (%d)") % s.troubles().size())
				hud.monitor_stops.pressed.emit()
				_st("driftstopp i kortversionen öppnar kartan", hud.map_visible())
				hud.close_window()
				hud.monitor_heading.pressed.emit()
				hud._fit_factory_panel(350)
				_st("utfälld bevakning samlar karta, stopp och skyltval", hud.trouble_btn.is_visible_in_tree() and hud.issue_btn.is_visible_in_tree() and hud.alert_btn.is_visible_in_tree() and not hud.monitor_stops.is_visible_in_tree())
				_st("driftkontrollerna ligger utanför kundernas beställningar", [hud.trouble_btn, hud.issue_btn, hud.alert_btn].all(func(b): return hud.monitoring.is_ancestor_of(b)))
				hud.alert_btn.pressed.emit()
				hud._update_trouble(1.0)
				_st("skyltknappen växlar läge i världen", world_view.alert_mode == "text" and hud.alert_btn.text == B.t("Signs in the world: text"))
				world_view.set_alert_mode("symbol")
				hud._monitor_chosen = false
				var before: Vector2 = s.player
				hud.issue_btn.pressed.emit()
				hud.update(0.2)
				_st("visa stopp centrerar på bandluckan utan att flytta spelaren", issue_focus.get("pos") == Vector3(35.5, 0, 18.5) and before == s.player and not is_remote() and hud.watch_btn.visible)
				_st("en enda bandlucka ritas och lagret släpper igenom klick", hud.flow_overlay._gaps.size() == 1 and hud.flow_overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE)
				var id = issue_focus.get("id")
				hud.issue_btn.pressed.emit()
				_st("nästa stopp växlar mål", id != issue_focus.get("id"))
				var esc := InputEventKey.new()
				esc.keycode = KEY_ESCAPE
				_key(esc)
				_st("Esc lämnar stoppvyn utan att öppna menyn", issue_focus.is_empty() and not hud.menu_visible())
				world_view.set_alert_mode("av")
				hud.update(0.2)
				_st("av döljer statuslagret", not hud.flow_overlay.visible)
				world_view.set_alert_mode("symbol")
				Demo.line(s, [Vector2i(35, 19), Vector2i(35, 17)])
				hud.update(0.01)
				_st("en lagad bandlucka släcks samma bild", hud.flow_overlay.visible and hud.flow_overlay._gaps.is_empty())
				hud.show_research(true)
				var tree = hud.research_scroll
				hud.research_cards[B.RESEARCH[1].id].pressed.emit()
				_st("ett nytt forskningsval behåller trädet och uppdaterar detaljerna", hud.research_scroll == tree and hud.research_displayed == B.RESEARCH[1].id)
				hud.close_window()
		397:
			if not saving:
				var key := InputEventKey.new()
				selected_id = s.containers().front().id
				key.keycode = KEY_V
				var old_zoom := zoom_target
				_key(key)
				_st("V visar vald linjes tre flöden", hud.flow_id == selected_id and hud.routing.graph.branches.size() == 3 and not hud.order_scroll.get_parent().visible)
				hud._fit_factory_panel(720)
				_st("flödesvyn döljer även fabriksrutan", not hud.factory_panel.visible)
				key.keycode = KEY_ESCAPE
				_key(key)
				_st("Esc återställer zoom och paneler", hud.flow_id < 0 and zoom_target == old_zoom and hud.order_scroll.get_parent().visible)
				hover = null
				key.keycode = KEY_I
				_key(key)
				_st("I på vald kopia visar tre portar med egna räknare", insyn.has(selected_id) and hud._inside_rows.size() == 3)
				key.keycode = KEY_V
				_key(key)
				_st("V visar flödet utan att stänga insynen", hud.flow_id == selected_id and insyn.has(selected_id))
				key.keycode = KEY_ESCAPE
				_key(key)
				_st("Esc återgår till samma insyn", hud.flow_id < 0 and hud._inside_rows.size() == 3)
				_key(key)
				_st("Esc stänger insyn och mätning", insyn.is_empty() and s.world.meters.is_empty() and not hud.menu_visible())
				key.keycode = KEY_F2
				_key(key)
				_st("kompakt vy behåller verktygen men döljer beställning och minikarta", hud.compact and not hud.mini_panel.visible and hud.tools_box.is_visible_in_tree() and not hud.tools_info.is_visible_in_tree())
				_key(key)
				hover = Vector2i(35, 18)
				key.keycode = KEY_C
				_key(key)
				_st("C tar upp verktyg med rätt riktning", tool.kind == "belt" and rot == 0)
				var first := Vector2i(36, 18)
				var last := Vector2i(40, 17)
				var before: int = s.store.plat
				start_plan(first)
				plan_to(last)
				key.keycode = KEY_ESCAPE
				_key(key)
				_st("Esc avbryter draget utan att lägga något", drag == null and s.store.plat == before and s.world.at(first.x, first.y) == null)
				start_plan(first)
				finish_plan(last)
				var built: bool = s.world.at(first.x, first.y) != null and s.world.at(last.x, last.y) != null
				_st("planen bygger hela vägen för angivet pris", built and s.store.plat == before - 6)
				key.ctrl_pressed = true
				key.keycode = KEY_Z
				_key(key)
				_st("Ctrl+Z återställer hela draget och priset", s.world.at(first.x, first.y) == null and s.world.at(last.x, last.y) == null and s.store.plat == before)
				key.keycode = KEY_Y
				_key(key)
				_st("Ctrl+Y bygger om hela draget", s.world.at(first.x, first.y) != null and s.world.at(last.x, last.y) != null and s.store.plat == before - 6)
				s.world.offer(null, 37, 18, "koppar", 1)
				undo_gesture += 1
				do_build("floor", {"kind": "bridge"}, 37, 18, 2)
				var crossing: bool = s.world.at(37, 18).kind == "bridge"
				undo_remove()
				var line = s.world.at(37, 18)
				_st("ångrad bro bevarar band, vara och kostnad", crossing and line != null and line.kind == "belt" and line.rot == 1 and line.item == "koppar" and s.store.plat == before - 6)
				undo_remove(true)
				_st("bron går att göra om på rätt band", s.world.at(37, 18).kind == "bridge" and s.world.at(37, 18).lanes[1].item == "koppar")
				undo_remove()
				undo_remove()
				_st("tidigare drag kan ångras efter en korsning", s.world.at(37, 18) == null and s.store.plat == before)
				undo_remove(true)
				undo_remove(true)
				_st("gör om både draget och korsningen", s.world.at(37, 18).kind == "bridge" and s.store.plat == before - 9)
				s.player = Vector2(36.5, 24.5)
				s.free_copies = 1
				var bag: Dictionary = s.store.duplicate()
				undo_gesture += 1
				do_build("floor", {"kind": "copy", "module_id": s.containers().front().module_id}, 38, 24, 0)
				var used: bool = s.free_copies == 0 and s.world.at(38, 24) != null
				undo_remove()
				_st("ångrad gratiscontainer ger bara kopian tillbaka", used and s.free_copies == 1 and s.store == bag and s.world.at(38, 24) == null)
				undo_remove(true)
				_st("gör om förbrukar gratiskopian en gång", s.free_copies == 0 and s.world.at(38, 24) != null and s.store == bag)
		398:
			if not saving:
				var transport = Demo.build("transport")
				transport.events.clear()
				adopt(transport)
				var refine := {"kind": "vatska", "vt": "raffinaderi"}
				hud.tool_picker.switch_to(2)
				var button = hud.tools_box.get_node("RefineryTool")
				_st("raffinaderiet har en egen ikon och fullständigt namn", button.icon != null and button.tooltip_text.begins_with(B.t("Aluminium refinery")))
				button.pressed.emit()
				_st("raffinaderiet ersätter inte rörverktyget", tool == refine and fluid_part != "raffinaderi" and hud.tools_box.get_node("RefineryTool").button_pressed)
				set_tool({"kind": "vatska", "vt": "ror"})
				hud.tool_picker.switch_to(0)
				_st("även rörmenyn har kvar raffinaderiet", hud.context_box.find_children("*", "Button", true, false).any(func(b): return b.text == B.t("Aluminium refinery")))
				toggle_bench(true)
				var draft = s.bench.grid
				hud.show_book(true, "bauxit")
				hud.book_search.text = B.t("Refinery").to_lower()
				hud.book_search.text_changed.emit(hud.book_search.text)
				_st("maskinens namn hittar aluminium i receptboken", hud.book_item == "aluminium" and hud.book_rows.aluminium.visible)
				hud.book_right.find_child("RefineryAction", true, false).pressed.emit()
				_st("receptet väljer placering på marken och behåller ritningen", view == "floor" and tool == refine and is_same(draft, s.bench.grid) and not hud.window_visible())
				set_tool({"kind": "select"})
				hud.book_search.text = ""
				hud.show_map(true)
				hud._update_map()
				hud.map_lines.pressed.emit()
				var lp = hud.line_page
				_st("kartan öppnar linjebiblioteket med fyra numrerade stopp", hud.library_visible() and lp != null and lp.stops.size() == 4 and lp.vehicles.size() == 1)
				lp.stops[1].button.pressed.emit()
				var picks: Array = lp._config.find_children("*", "OptionButton", true, false)
				_st("terminalen öppnas från ett stopp med filter, mål och reserv", lp.active == 1 and picks.size() == 3 and picks[0].text == B.item_name("laddat"))
				if picks.size() == 3:
					var item_menu: PopupMenu = picks[0].get_popup()
					_st("terminalens öppna lista begränsar varuikonerna till knappens 22 pixlar", item_menu.get_item_icon(1) != null and item_menu.get_theme_constant("icon_max_width") == 22 and picks[0].get_theme_constant("icon_max_width") == 22 and item_menu.max_size.y <= 500)
					picks[1].item_selected.emit(2)
					_st("ett ändrat mål påverkar rätt terminal", s.world.at(-498, -162).terminal.goal == 2 and s.world.at(-481, -161).terminal.goal == 4)
				hud.show_lines(2)
				lp = hud.line_page
				_st("två fordon visar varsin last och ankomst på samma linje", lp.vehicles.size() == 2 and not lp.vehicles[0].eta.text.is_empty() and not lp.vehicles[1].eta.text.is_empty())
				var before: Vector2 = s.player
				hud.show_freight_stop(Vector2i(-513, -163))
				_st("visa terminal ändrar inte spelarens position", s.player == before and selected_id == s.world.at(-513, -163).id and not is_remote())
				stop_watch()
				hud.show_production(true)
				var panel = hud.production_panel
				panel._rows.aluminium.button.pressed.emit()
				_st("aluminium har en genväg till frakten", panel._freight.visible)
				panel._freight.pressed.emit()
				_st("Följ last hittar fordonet med aluminium", not hud.window_visible() and selected_carrier == 3 and issue_focus.get("carrier") == 3 and s.player == before)
				stop_watch()
				hud.show_lines(1)
				s.toggle_car()
				record_line(1)
				_st("Biblioteket kan starta ominspelning för en hel linje", route_rec != null and route_rec.get("line") == 1 and not hud.window_visible())
				cancel_route()
				s.toggle_car()
				hud.close_window()
		399:
			if not saving:
				_st("orderboken är låst före månlandningen", not hud.page_shortcut(KEY_F4))
				_st("expeditionen är dold före månlandarordern", not hud.page_shortcut(KEY_O) and not hud.expedition_btn.visible)
				var factory = Demo.build("expedition")
				factory.events.clear()
				adopt(factory)
				var prev: Vector2 = s.player
				var page = hud.expedition_panel
				_st("O öppnar Jordens sista order", hud.page_shortcut(KEY_O) and page.visible and page.rows.size() == 3)
				_st("lastfacken visar verklig last och paustid", page.model.bins.kraftmodul.visible_instance_count == s.aboard("kraftmodul") and page.model.bins["is"].visible_instance_count == s.aboard("is") and page.clock.text == B.t("%s left") % "3:00" and page.action.visible)
				page.action.pressed.emit()
				_st("stoppet visar den saknade rutan på batteribandet", not hud.window_visible() and issue_focus.get("pos") == Vector3(38.5, 0, 30.5) and issue_focus.get("input") == "laddat" and s.player == prev)
				stop_watch()
				left_press(Vector2i(52, 16))
				_st("klick på lastkajen visar lasten", page.visible)
				page.production("kraftmodul")
				var pp = hud.production_panel
				_st("kraftmodulen är en brist även när allt står still", pp.visible and pp.selected == "kraftmodul" and pp.report.rows.kraftmodul.shortage() and pp._locate.visible)
				pp._locate.pressed.emit()
				_st("produktionsöversikten hittar samma bandlucka", not hud.window_visible() and issue_focus.get("pos") == Vector3(38.5, 0, 30.5))
				hud.show_expedition(true)
				page.location.pressed.emit()
				var tower := Models.find_mesh(get_node("ResearchPad"))
				var pad := tower.global_transform * tower.get_aabb()
				var lunar_pad := Lander.hull.get_aabb()
				lunar_pad.position += Lander.SITE
				_st("raket och torn står på egen platta intill landaren och utanför hela leveransvägen", pad.end.z < truck_home.z - ROAD_HALF_WIDTH and not pad.intersects(lunar_pad) and pad.has_point(rocket_home))
				_st("Visa landare byter kamera utan att flytta spelaren", is_same(issue_focus.get("id"), "pad") and prev == s.player and not is_remote())
				hud.flow_overlay.refresh(1.0)
				hud.show_expedition(true)
				page.rows["is"].follow.pressed.emit()
				_st("Följ last visar isbäraren medan monteringen står still", selected_carrier == 2 and issue_focus.get("carrier") == 2 and not hud.window_visible())
				hud.flow_overlay.refresh(1.0)
				stop_watch()
				hud.show_book(true, "kraftmodul")
				_st("receptet kan öppnas i boken", hud.book_item == "kraftmodul" and hud.recipe_known("kraftmodul"))
				hud.close_window()
				hud.show_expedition(true)
				page.action.pressed.emit()
				var build_key := InputEventKey.new()
				build_key.keycode = KEY_2
				rot = 1
				_key(build_key)
				left_press(Vector2i(38, 30))
				cancel_pointer()
				var fixed = s.world.at(38, 30)
				_st("2 och ett klick på stoppet bygger ett band åt höger", fixed != null and fixed.kind == "belt" and fixed.rot == 1)
				for i in 22 * B.TPS:
					s.tick()
				hud.show_expedition(true)
				_st("lastningen fortsätter när bandet är lagat", not page.action.visible and page.timeline.value > 120 * B.TPS)
				hud.close_window()
		400:
			if not saving:
				var garage_demo = Demo.fleet()
				garage_demo._take_ore(garage_demo.ore.find_key("litium"))
				garage_demo.events.clear()
				adopt(garage_demo)
				_update_car(0.016)
				hud.top_bar.get_node("VehiclesButton").pressed.emit()
				hud._update_map()
				var mp = hud.map_panel
				_st("kartan har en ikon för funnet litium och en knapp per bil", mp.vehicles.size() == 4 and mp.resources.litium.visible and mp.resources.litium.icon != null)
				mp.resources.litium.pressed.emit()
				_st("klick på litium isolerar fyndigheterna", mp.ore == "litium")
				mp.resources.litium.pressed.emit()
				mp.vehicles[3].btn.pressed.emit()
				hud._update_map()
				_st("en bil vid utposten kan lokaliseras men inte köras på distans", hud.map_zoom and hud.map_region(s).has_point(Vector2i(-492,-164)) and not mp.board.visible and not s.in_car)
				mp.vehicles[2].btn.pressed.emit()
				hud._update_map()
				mp.board.pressed.emit()
				_update_car(0.016)
				_st("bil 2 väljs direkt och släpet stannar vid bil 1", s.in_car and s.car_no == 2 and not s.has_truck() and parking[1].has_node("Trailer") and not truck_bed.visible)
				var driver_hint := B.t("W · Accelerate    A / D · Steer    S · Brake and reverse    G · Get out    M · Map")
				_st("föraren ser bilens reglage på verktygsraden", hud.tools_info.text == driver_hint)
				switch_car()
				_st("till fots återkommer verktygstipsen", hud.tools_info.text != driver_hint)
				s.player = Vector2(26.5, 30.5)
				var gkey := InputEventKey.new()
				gkey.keycode = KEY_G
				_key(gkey)
				_update_car(0.016)
				_st("G återgår till närmaste lastbil med lasten kvar", s.in_car and s.car_no == 1 and s.bed().inv.motor == 24 and truck_bed.visible)
				_key(gkey)
				s.player = Vector2(26.5, 30.5)
				buy_vehicle()
				_st("en ny bil betalas och får ett nytt nummer", s.cars.size() == 5 and s.car_no == 5 and s.store.plat == 130)
				hud.top_bar.get_node("VehiclesButton").pressed.emit()
				_st("Bil visar byggen och flak för den valda bilen", mp.fit.visible and mp.buy.visible and mp.buy_box.visible and mp.board.visible)
				mp.fit.pressed.emit()
				hud.confirm.hide()
				hud.confirm.confirmed.emit()
				hud._update_map()
				_st("flaket hamnar på rätt bil och kan inte köpas igen", s.vehicle_bed(5) != null and not mp.fit.visible and s.vehicle_bed(2) == null)
				hud.close_window()
				hud.show_robots(true)
		403:
			if not saving:
				var roster = hud.rob_panel
				var previous_width: float = roster.scroll.size.x
				roster.scroll.size.x = 1600
				_st("två kolumner för lärlingar i breda fönster", roster.list.columns == 2)
				roster.scroll.size.x = 950
				_st("en kolumn för lärlingar i smala fönster", roster.list.columns == 1)
				roster.scroll.size.x = previous_width
				roster.scroll.scroll_vertical = 330
		406:
			if not saving:
				var panel = hud.rob_panel
				var card = panel.cards[8]
				var pos: int = card.panel.get_index()
				var scroll: int = panel.scroll.scroll_vertical
				s.robots[19].state = "nomat"
				panel.refresh(0.0)
				_st("ett nytt stopp flyttar varken knappen, raden eller rullningen", (scroll > 0 or panel.list.size.y <= panel.scroll.size.y) and scroll == panel.scroll.scroll_vertical and card.panel.get_index() == pos and is_same(card.go, panel.cards[8].go))
				panel.filters[3].pressed.emit()
				s.robots[19].state = "idle"
				s.robots[0].state = "wait"
				panel.refresh(0.0)
				_st("problemfiltret håller urvalet tills man uppdaterar", panel.cards[20].panel.visible and not panel.cards[1].panel.visible and not panel.refresh_btn.disabled)
				panel.refresh_btn.pressed.emit()
				_st("uppdatera byter till aktuella problem", not panel.cards[20].panel.visible and panel.cards[1].panel.visible)
				panel.filters[0].pressed.emit()
				hud.focus_search()
				panel.search.text = "8"
				panel.search.text_changed.emit("8")
				_st("sökningen träffar exakt lärling 8", panel.search.has_focus() and panel.cards[8].panel.visible and not panel.cards[18].panel.visible)
				panel.search.release_focus()
				card.go.pressed.emit()
				_st("Visa följer rätt lärling efter filtrering", watch_robot == 8 and selected_robot == 8 and not hud.window_visible())
				stop_watch()
		408:
			if not saving:
				var hub_demo = Demo.warehouse()
				hub_demo.events.clear()
				adopt(hub_demo)
				var depot = s.world.at(41, 29)
				left_press(Vector2i(41,29))
				_st("klick på centrallager öppnar ett eget fönster", hud.open_window() == "lager" and hud.page_tabs[hud.storage_panel].visible)
				_update_haul_ring()
				_st("behov markerar 60 rutor från centrallagrets mitt", haul_ring != null and haul_ring.visible and haul_center() == Vector2(42,30) and hud._mini_region().size.y > 2 * B.HAUL_RANGE)
				_st("lagret visar behov, innehåll och ryggsäck samtidigt", hud.storage_panel.find_child("Wishes", true, false) != null and not hud.storage_panel.bag.cells.is_empty())
				_st("ett centrallager visar alla fem varuslag som summor", hud.storage_panel.stock.cells.size() == 5 and hud.storage_panel.bar.max_value == 100)
				var filter = hud.storage_panel.find_child("ApprenticeFilter", true, false)
				filter.item_selected.emit(1)
				_st("centrallagret kan stänga enbart lärlingarnas inleveranser", depot.get("drop_filter") == "off" and depot.terminal.item == "stal" and depot.lanes[0].item == "motor")
				hud.storage_panel.find_child("ApprenticeFilter", true, false).item_selected.emit(0)
				var add_min = hud.storage_panel.find_child("AddMinimum", true, false)
				if add_min:
					for idx in add_min.item_count:
						if add_min.get_item_text(idx) == B.item_name("plat"):
							add_min.item_selected.emit(idx)
							break
				var minimum = hud.storage_panel.find_child("Minimum_plat", true, false)
				_st("lägsta saldo kan läggas till utan att påverka terminalen", minimum != null and depot.get("minimum", {}).get("plat") == B.STACK and depot.terminal.item == "stal")
				if minimum:
					minimum.item_selected.emit(0)
				_st("skyddet kan tas bort igen", not depot.has("minimum"))
				var first = hud.storage_panel.find_child("Gate0", true, false)
				Grid.inv_add(depot, "plat", 1)
				hud.refresh_context()
				_st("en ankomst uppdaterar antalet och behåller väljaren", is_same(first, hud.storage_panel.find_child("Gate0", true, false)) and hud.storage_panel.stock.cells.plat.get_child(0).text == str(depot.inv.plat))
				Grid._meter(depot.lanes[0])
				hud.refresh_context()
				_st("utmatningens nedräkning bygger inte om lagerfönstret", is_same(first, hud.storage_panel.find_child("Gate0", true, false)))
				first.item_selected.emit(1)
				_st("stäng port A och behåll vara och takt på B", depot.lanes[0].item == "off" and depot.lanes[1].item == "plat" and depot.lanes[1].per_min == 30)
				var rate = hud.storage_panel.find_child("Rate1", true, false)
				rate.item_selected.emit(B.DEPOT_RATES.find(6))
				_st("uppdragstiden visar sista sekunden ända till målet", hud._rate_text(B.ORDERS[3], 2 * B.TICKS_PER_MIN - 1, true).contains("0:01") and hud._rate_text(B.ORDERS[3], 0, false).contains("2:00"))
				_st("port B kan gå med egen takt", depot.lanes[1].per_min == 6 and depot.lanes[0].per_min == 60)
				act("lager_want", [depot.x, depot.y, "plat", B.STACK])
				var wish = hud.storage_panel.find_child("Wish_plat", true, false)
				wish.item_selected.emit(wish.item_count - 1)
				_st("välj 2 000 direkt i lärlingarnas önskemål", depot.want.plat == B.HUB_CAP)
				Grid.inv_add(depot, "plat", 1)
				hud.refresh_context()
				_st("antalet vid önskemålet följer inleveranser", hud.storage_panel.wishes.plat.amount.text == str(depot.inv.plat))
				var edit = hud.storage_panel.find_child("HubName", true, false)
				edit.text = " Sundby "
				edit.text_submitted.emit(edit.text)
				_st("eget namn behåller lagernumret", depot.get("title", "") == "Sundby" and Grid.hub_title(depot) == "1 · Sundby")
				var range_btn = hud.storage_panel.find_child("HaulRange", true, false)
				range_btn.pressed.emit()
				_st("knappen vid behov öppnar rätt område på stora kartan", hud.map_visible() and hud.map_zoom and hud.map_focus == Grid.storage_center(depot))
				var mp = hud.map_panel
				var west = s.world.at(-170, 52)
				_st("kartan visar tre centrallager", mp.hubs.size() == 3 and mp.hubs[depot.id].text.contains("Sundby") and mp.stock_buttons.plat.visible)
				mp.hubs[west.id].pressed.emit()
				hud._update_map()
				_st("västra lagret får en egen lista och rätt kartutsnitt", hud.map_zoom and hud.map_region(s).has_point(Vector2i(-170, 52)) and mp.stock_buttons.aluminium.visible and not mp.stock_buttons.plat.visible)
				mp.hub_tab.pressed.emit()
				hud._update_map()
				_st("visa alla återställer totalen och hela kartan", mp.hub_id == 0 and not hud.map_zoom and mp.stock_buttons.plat.visible)
				hud.show_map(false)
		409:
			if not saving:
				var depot: Dictionary = s.world.at(41, 29)
				var before: Array = depot.lanes.duplicate(true)
				s.set_rot("floor", 42, 31, 0)
				world_view.sync()
				left_press(Vector2i(41,29))
				_st("inmatning på A visar ingång och utmatningen på B är kvar", GridView.inlets(world_view.nodes[depot.id]) == Vector2i(2, 1) and hud.storage_panel.find_child("Gate0", true, false) == null and hud.storage_panel.find_child("Gate1", true, false) != null)
				s.set_rot("floor", 42, 31, 2)
				world_view.sync()
				hud.refresh_context()
				_st("vänd tillbaka för att få samma utmatning på A", hud.storage_panel.find_child("Gate0", true, false) != null and depot.lanes == before)
				hud.close_window()
				set_tool({"kind": "belt"})
				hover = Vector2i(40, 30)
				rot = 0
				_update_ghost()
				_update_haul_ring()
				_st("bandverktyget döljer räckvidd och återställer minikartan", not haul_ring.visible and hud._mini_region().size == Vector2(Hud.MINI_SIZES[Hud.MINI_DEFAULT]))
				_st("peka med bandet för en blå port utan att bygga", inlet_preview != null and inlet_preview.visible and not ghost_arrow.visible and inlet_preview.position.is_equal_approx(Vector3(41, 0, 30.5)) and s.world.at(40, 30) == null)
				_manual_cell = hover
				_update_ghost()
				_st("manuell vridning visar bandpilen igen", inlet_preview != null and not inlet_preview.visible and ghost_arrow.visible)
				start_plan(Vector2i(38, 30))
				hover = Vector2i(41, 30)
				plan_to(hover)
				_update_ghost()
				_st("Ctrl-drag visar porten i förväg", inlet_preview != null and inlet_preview.visible and s.world.at(40, 30) == null)
				cancel_pointer()
				set_tool({"kind": "central"})
				s.world.remove(depot.id)
				hover = Vector2i(41, 29)
				rot = 2
				_update_ghost()
				_st("ett lager över fördragna band visar en ingång och A och B", GridView.inlets(ghost) == Vector2i(1, 0) and storage_gates.size() == 3 and not inlet_preview.visible)
				rot = 3
				_update_ghost()
				_st("vridet lager visar inte en utpil över en ingång", GridView.inlets(ghost) == Vector2i(1, 2))
				set_tool({"kind": "lager"})
				hover = Vector2i(41, 29)
				_update_ghost()
				_update_haul_ring()
				_st("vanligt lager förhandsvisas från mitten av en ruta", haul_center()==Vector2(41.5,29.5) and haul_ring.visible)
				_st("litet lager visar samma ingång", GridView.inlets(ghost) == Vector2i(1, 1) and not ghost_arrow.visible)
				set_tool({"kind": "select"})
		410:
			if not saving:
				var yard = Demo.freight_yard()
				yard.events.clear()
				adopt(yard)
				switch_car()
				left_press(Vector2i(38, 30))
				hud._update_mini_content(0.016)
				_st("till fots visar minikartan det valda lagrets räckvidd", hud._mini_haul and haul_center() == Vector2(39, 31))
				hud.show_map(true)
				hud.close_window()
				_test_minimap_walk()
				switch_car(2)
				_test_truck_stops()
				_update_camera(2) # kameran får följa med från platsen intill bilen
				hud._update_mini_content(0.016)
				_st("skåplastbilen frigör minikartan även intill världens kant", s.in_car and selected_id == -1 and not hud._mini_haul and hud._mini_view.get_center().is_equal_approx(s.player))
				left_press(Vector2i(38, 30))
				_update_haul_ring()
				_st("lagerklick från hytten låser inte kartan", selected_id >= 0 and haul_center() == null and not haul_ring.visible and hud.storage_panel.visible)
				hud.close_window()
				_update_car(0.016)
				_st("skåplastbilen har sex hjul, inget släp och en parkerad flakbil", car_node.has_meta("box_truck") and BoxTruck.WHEELS.all(func(k): return car_parts[k] != null) and (truck_bed == null or not truck_bed.visible) and parking[1].has_node("Trailer"))
				_st("alla sex hjul delar nät", car_parts.WheelFL.mesh == car_parts.WheelRR.mesh and car_parts.Body.mesh.get_surface_count() == 1)
				var button: Button = hud._box_ui.cells.motor
				button.pressed.emit()
				_st("en bunt flyttas utan att skåpets ikoner byts ut", is_same(button, hud._box_ui.cells.motor) and button.get_child(0).text == "100" and s.bed().inv.motor == 100)
				hud._hub_ui.cells.motor.pressed.emit()
				_st("ett klick hos centrallagret lastar tillbaka samma bunt", is_same(button, hud._box_ui.cells.motor) and s.bed().inv.motor == 120)
				start_route()
				act("truck_load", [38, 30, "motor", B.STACK])
				_st("föraren kan spela in ett stopp från skåplastbilen", route_rec != null and route_steps().size() == 1 and route_steps()[0].k == "load" and s.bed().inv.motor == 140)
				switch_car()
				_st("inspelning hindrar byte även från skåplastbil", s.in_car)
				cancel_route()
				switch_car()
				hud.show_map(true)
				hud._update_map()
				var mp = hud.map_panel
				_st("kartan skiljer på flak och skåp med ikon, nummer och last", mp.vehicles[1].title.text == B.t("Flatbed %d") % 1 and mp.vehicles[2].title.text == B.t("Box truck %d") % 2 and mp.vehicles[2].cargo.text == "15/24" and mp.vehicles[1].cargo.text == "4/8" and mp.vehicles[1].icon.texture != mp.vehicles[2].icon.texture)
				_st("skåplastbilen har en separat byggknapp", mp.buy_box.visible and not mp.buy_box.disabled)
				s.player = Vector2(26.5, 33.5)
				var plate: int = s.store.plat
				s.store.plat = 4
				set_tool({"kind":"lager"})
				hover = Vector2i(25, 30)
				_update_ghost()
				_st("på byggplatsen syns bara det som saknas", build_error and build_hint == B.missing_text({"plat":2}))
				set_tool({"kind":"select"})
				s.store.plat = B.BOX_COST.plat - 7
				mp.buy_box.mouse_entered.emit()
				_st("fordonsknappen visar bara återstående plåt", mp.buy_box.tooltip_text.ends_with(B.missing_text({"plat":7})))
				mp.buy_box.pressed.emit()
				_st("köpet visar saldo och brist innan man bekräftar", hud.confirm.get_ok_button().disabled and hud._offer_rows.plat.gap.text == "7"
					and hud._offer_rows.plat.have.text == str(s.store.plat) and hud._offer_rows.motor.gap.text == "–")
				s.store.plat = plate
				hud._refresh_offer()
				_st("leverans öppnar köpknappen i samma fönster", not hud.confirm.get_ok_button().disabled and hud._offer_rows.plat.gap.text == "–")
				_st("inköpet visar fordon och kostnad före betalning", hud.confirm.visible and hud._offer.visible and s.store.plat == plate)
				hud.confirm.hide()
				hud.confirm.confirmed.emit()
				hud.close_window()
				_update_car(0.016)
				_st("nytt skåp behåller både full last och flak på övriga fordon", s.cars.size() == 3 and s.car_no == 3 and s.store.plat == plate - B.BOX_COST.plat and s.vehicle_bed(2).inv.motor == 140 and parking[2].has_meta("box_truck") and not parking[2].has_node("Trailer") and s.bed().inv.is_empty())
				s.player = Vector2(s.cars[0].x + 1.0, s.cars[0].y + 1.2)
				switch_car(1)
				_update_car(0.016)
				_st("vid fordonsbyte återkommer flakbilens släp och ursprungliga last", s.in_car and s.car_no == 1 and not car_node.has_meta("box_truck") and truck_bed.visible and s.bed().inv.motor == 40)
		411:
			if not saving:
				adopt(Demo.build("lastrutt"))
				s._take_ore(s.ore.find_key("bauxit"))
				hud._update_mini_content(0.016)
				var start_view: Rect2 = hud._mini_view
				var terrain_key: Array = hud._mini_key
				hud.show_book(true, "bauxit")
				hud.book_right.find_child("RefineryAction", true, false).pressed.emit()
				_st("bauxit leder till vätskeforskning innan raffinaderiet är upplåst", hud.research_visible() and hud.research_sel == "vatskor")
				hud.close_window()
				var panel = hud.context_box
				panel.find_child("RecordRoute", true, false).pressed.emit()
				act("truck_load", [38, 30, "stal", 0])
				_st("enbart lastning ger ingen körknapp", route_steps().size() == 1 and panel.find_child("DispatchTruck", true, false) == null)
				for i in 200:
					s.drive_car(1.0, 0.0, 1.0 / 60)
					_route_sample()
					if s.player.y >= 44.25:
						break
				s.car.v = 0.0
				_update_camera(0.2)
				hud._update_mini_content(0.016)
				_st("minikartan rullar under körning utan att bygga ny terräng", hud._mini_view.position.y > start_view.position.y + 8.0 and hud._mini_view.get_center().is_equal_approx(Vector2(focus.x, focus.z)) and is_same(terrain_key, hud._mini_key))
				left_press(Vector2i(38, 30))
				act("truck_unload", [38, 43, "", 0])
				_st("inspelad väg har riktning även mellan stoppen", route_steps().size() > 2 and route_steps().all(func(st): return st.has("dir")))
				panel.find_child("DispatchTruck", true, false).pressed.emit()
				_update_camera(1.0)
				hud._update_mini_content(0.016)
				_st("efter överlämning följer kartan föraren till fots utan lagrets ring", not s.in_car and not hud._mini_haul and is_equal_approx(hud._mini_view.get_center().y, s.player.y))
				_update_car(0.016)
				_update_carriers(0.016)
				_st("bara en modell av bilen på linjen, föraren står utanför", route_rec == null and not s.in_car and not car_node.visible and carrier_nodes[1].n.has_meta("box_truck") and carrier_nodes[1].wheels.size() == 6 and player_node.visible)
				hud.show_map(true)
				hud.focus_vehicle(2)
				hud._update_map()
				_st("kartan visar linjen vid skåpet", hud.map_panel.vehicles[2].status.text.begins_with(B.t("Line %d") % 1))
				hud.map_panel.board.pressed.emit()
				_st("fordonet öppnar rätt linje", hud.line_page != null and hud.line_page.line.id == 1)
				hud.line_page.select_stop(0)
				var info = hud.line_page.find_child("TerminalHelp", true, false)
				_st("terminalhjälp finns även under Linjer", info != null and info.get_child(0).text == B.t("Terminal") and info.tooltip_text.contains(B.t("All items")))
				hud.line_page.find_child("ParkTruck", true, false).pressed.emit()
				hud.close_window()
				_update_car(0.016)
				_update_carriers(0.016)
				_st("parkering lämnar linjen kvar och ger tillbaka samma bil", s.lines.size() == 1 and s.carriers.is_empty() and car_node.visible and carrier_nodes.is_empty() and s.near_car())
				switch_car(2)
				hud.show_lines(1)
				hud.line_page.find_child("JoinTruck", true, false).pressed.emit()
				_st("skåpet kan starta på sparad linje", not s.in_car and s.auto_truck(2) != null and s.lines.size() == 1)
				act("park_truck", [2])
				hud.show_lines(1)
				var build_box = hud.line_page.find_child("BuildLineTruck", true, false)
				var before_buy: Dictionary = s.store.duplicate()
				build_box.pressed.emit()
				_st("bygg skåplastbil visar pris före betalning", not build_box.disabled and hud.confirm.visible and s.store == before_buy)
				hud.confirm.hide()
				hud.confirm.confirmed.emit()
				_st("linjen får en ny bil utan att byta spelarens fordon", s.cars.size() == 3 and s.auto_truck(3) != null and s.car_no == 2 and s.store == Grid.add_cost(before_buy, B.BOX_COST, -1))
				if s.auto_truck(3) != null:
					act("park_truck", [s.auto_truck(3).id])
				hud.close_window()
				left_press(Vector2i(38, 43))
				panel = hud.storage_panel
				act("set_terminal", [38, 43, "stal", 100, 20])
				hud.refresh_context()
				info = panel.find_child("TerminalHelp", true, false)
				var storage_pick: OptionButton = info.get_parent().get_child(1)
				_st("lagerpanelen har samma kompakta varulista och behåller stålfiltret", storage_pick.text == B.item_name("stal") and storage_pick.get_popup().get_theme_constant("icon_max_width") == 22 and storage_pick.get_item_icon(0) == null)
				var target = panel.find_child("TerminalTarget", true, false)
				var reserve = panel.find_child("TerminalReserve", true, false)
				_st("terminalens rubrik, mål och reserv förklaras vid hovring", info.get_child(0).get_combined_minimum_size().x > 40 and info.get_child(0).tooltip_text == info.tooltip_text and storage_pick.tooltip_text.begins_with(info.tooltip_text)
					and target != null and target.get_child(0).tooltip_text.contains("100") and target.get_child(1).tooltip_text == target.get_child(0).tooltip_text
					and reserve != null and reserve.get_child(0).tooltip_text.contains("40") and reserve.get_child(0).tooltip_text == reserve.get_child(1).tooltip_text)
				var badge: Button = panel.find_child("ApprenticeHelp", true, false).get_node("HelpButton")
				badge.mouse_entered.emit()
				_st("frågetecknet visar lärlingsfiltret direkt", hud.help_card.visible and hud.help_card.heading.text == B.t("Apprentices drop off") and not hud.help_card.body.text.is_empty())
				badge.pressed.emit()
				badge.mouse_exited.emit()
				_st("klick håller hjälpen kvar", hud.help_card.visible and hud.help_card.pinned)
				badge.pressed.emit()
				_st("nytt klick stänger hjälpen", not hud.help_card.visible)
				info.get_node("HelpButton").pressed.emit()
				_st("terminalen får sin egen förklaring", hud.help_card.visible and hud.help_card.body.text == info.tooltip_text)
				hud.help_card.dismiss()
				var drop: OptionButton = panel.find_child("ApprenticeFilter", true, false)
				_st("lärlingarnas varulista är öppen från början och har egen hjälp", drop.text == B.t("All items") and drop.tooltip_text != storage_pick.tooltip_text and drop.get_item_icon(1) == null)
				for i in range(2, drop.item_count):
					if drop.get_item_text(i) == B.item_name("plat"):
						drop.item_selected.emit(i)
						break
				var storage = s.world.at(38, 43)
				_st("lärlingsfiltret sparar varan och lämnar terminalens värden i fred", storage.get("drop_filter") == "plat" and storage.terminal == {"item": "stal", "goal": 100, "reserve": 20} and panel.find_child("ApprenticeFilter", true, false).text == B.item_name("plat"))
				hud.close_window()
		412:
			if not saving:
				hud.close_window()
				_test_full_route()
				adopt(Demo.finale())
				s.tick()
				_show_landing()
				var mission = hud.expedition_panel.finale
				_st("automatisk månfilm utan meny", mission != null and mission.visible and not hud.frame.visible and mission.stage.flight == s.flight and mission.stage.ship.mesh != null)
				for i in 200:
					s._tick_flight()
				mission.refresh()
				_st("månbygget är igång", not mission.result.visible and mission.captions.visible and s.flight.approach == 0)
				_st("filmen visar vald lärling, ritning och verklig byggplåt", mission.materials.visible and mission.builder.text.contains("Gryning")
						and mission.builder.text.contains(B.t("Apprentice %d") % s.flight.plan.pilot)
						and mission.progress.value == mini(s.flight.plan.cost, s.flight.plates(0)) and mission.progress.max_value == s.flight.plan.cost)
				var initial_pause := paused
				mission.playback.pressed.emit()
				mission.refresh()
				_st("paus fungerar även i månfilmen", paused != initial_pause and (mission.playback.text == B.t("Paused")) == paused)
				mission.playback.pressed.emit()
				hud.close_window()
				_show_landing()
				_st("filmen kan stängas utan att öppnas på nytt", not hud.window_visible() and hud.frame.visible)
				for i in 1000:
					s._tick_flight()
				hud.show_expedition(true)
				_st("målgång med hela resans statistik", mission.result.visible and not mission.captions.visible and not s.journey.is_empty() and s.flight.plates(1) == 10)
				_st("målgången förklarar vägen vidare", not mission.playback.visible and mission.orders.text.contains("F4") and not mission.next_step.text.is_empty())
				mission.primary.pressed.emit()
				_st("fortsätt bygga stänger fönstret", not hud.window_visible() and hud.frame.visible)
				hud._update_texts()
				_st("målgång visas med en väg tillbaka", hud.order_label.text.contains(B.t("You completed Skala 3D!")) and hud.step_text.text.contains(B.t("Your journey")))
				hud.show_expedition(true)
				mission.orders.pressed.emit()
				var page = hud.industry_panel
				_st("orderboken syns från målgången", page.visible and hud.frame.visible)
				s.world.at(52, 24).inv.drivcell = 35
				page.find_child("Accept2", true, false).pressed.emit()
				page.refresh()
				hud._update_texts()
				_st("aktuell industrileverans vid kajen", s.dock_wants("is") and hud.order_label.text.contains("200"))
				var cell_stores = page.find_child("Stores_drivcell", true, false)
				_st("förbered nästa leverans bredvid aktuell vara", cell_stores != null and not cell_stores.disabled and page._stocks.size() == 1 and page._stocks[0].need == 30)
				cell_stores.pressed.emit()
				_st("nästa varas lager på kartan utan att byta leverans", hud.map_visible() and hud.map_item == "drivcell" and s.dock_wants("is"))
				hud.show_industry(true)
				page.find_child("PreviewLevel", true, false).pressed.emit()
				page.refresh()
				_st("förhandstitt utan att byta projekt", s.dock_wants("is") and page.find_child("Accept0", true, false) == null)
				page.find_child("CurrentProject", true, false).pressed.emit()
				page.refresh()
				page.find_child("PauseProject", true, false).pressed.emit()
				page.refresh()
				_st("fritt bygge pausar kajen", not s.dock_wants("is") and s.industry.runs.has(2))
				_st("F4 stänger och öppnar orderboken", hud.page_shortcut(KEY_F4) and not hud.window_visible() and hud.page_shortcut(KEY_F4) and page.visible)
				hud.close_window()
		414:
			if not saving:
				_test_motor_sandbox()
				var early = Demo.floor_phase()
				early.order_idx = 5
				early.unlocks.append_array(B.research_def("ugn").unlocks)
				early.store.kretskort = 20
				adopt(early)
				hud._update_texts()
				_st("sondordern visar nästa projekt och hur mycket som finns", hud.step_button.visible and hud.step_text.text.contains("20/20"))
				hud.step_button.pressed.emit()
				_st("genvägen öppnar Sensor utan att betala eller ändra kön", hud.research_visible() and hud.research_displayed == "sensor" and s.research_active.is_empty() and s.store.kretskort == 20)
				hud.close_window()
				s.unlocks.append_array(B.research_def("sensor").unlocks)
				s.unlocks.append_array(B.research_def("servo").unlocks)
				s.store.sensor = 10
				s.store.servo = 9
				hud._update_texts()
				hud.step_button.pressed.emit()
				var plan = hud.probe_plan
				_st("båda forskningsdelarna syns före receptet", hud.book_visible() and plan.research and plan.cells.size() == 2 and plan.cells.servo.amount.text == "9/10" and plan.cells.sensor.amount.text == "10/10")
				var before_plan: int = s.world.rev
				plan.cells.servo.button.pressed.emit()
				_st("servokortet öppnar basproduktion utan att bygga", hud.production_panel.visible and hud.production_panel.base.item == "servo" and s.world.rev == before_plan)
				hud.close_window()
				s.store.servo += 1
				hud._update_texts()
				hud.step_button.pressed.emit()
				_st("färdiga delar leder till Sondmodul utan automatisk inlämning", hud.research_visible() and hud.research_displayed == "sond" and s.store.servo == 10 and s.research_active == "")
				hud.close_window()
				s.unlocks.append_array(B.research_def("sond").unlocks)
				s.store.ram = 6
				hud.show_book(true, "sondmodul")
				_st("den första minuten behöver fler servon än forskningen", not plan.research and plan.cells.servo.amount.text == "10/12" and plan.cells.ram.amount.text == "6/6" and plan.cells.sondmodul.amount.text == "0/6")
				hud.close_window()
				adopt(Demo.probe_line())
				hud._update_texts()
				_st("servotakten markeras även med infällt uppdrag", hud.step_button.visible and hud.step_text.text.contains("10/12"))
				hud.step_button.pressed.emit()
				_st("sondlinjen öppnar rätt recept och visar verklig takt", hud.book_visible() and hud.book_item == "sondmodul" and plan.cells.servo.amount.text == "10/12" and plan.cells.sondmodul.amount.text == "5/6")
				if is_instance_valid(plan.edit) and plan.edit.visible:
					plan.edit.pressed.emit()
					_st("servoritningen öppnas utan att byta recept", view == "bench" and s.bench.editing == "m3" and s.bench.grid.at(4, 3).recipe == "servo")
					_st("servolinjens namn följer språket och behåller den sparade nyckeln", hud.name_edit.text == B.tname("Servo line") and hud.design_name() == "Servo line")
					var upgrade = hud.context_box.get_children().filter(func(c): return c is Button and c.text.contains(B.recipe_name("servo_par")))
					_st("en enda servomontering får ett direktval", upgrade.size() == 1)
					if not upgrade.is_empty():
						upgrade[0].pressed.emit()
						_st("servopar ändrar bara utkastet", s.bench.grid.at(4, 3).recipe == "servo_par" and s.get_module("m3").versions.size() == 1)
						do_seal()
						if _seal_job != null: _finish_seal()
						_st("förhandsvisningen visar 10 till 20 servon", preview != null and preview.rates[0].before == 10.0 and preview.rates[0].after == 20.0)
						resolve_preview("update")
						_st("uppdatera alla ger kopian den nya ritningen", s.get_module("m3").versions.size() == 2)
				else:
					_st("ett tomt ritbord kan öppna servolinjen", false)
				_leave_bench()
				hud.show_book(true, "sondmodul")
				_st("knappen föreslår inte samma uppgradering två gånger", not plan.edit.visible)
				hud.close_window()
		416:
			_test_advisor()
			_test_wind_map()
			_test_tool_unlocks()
			_test_first_drill()
			_test_steady_production()
			_test_order_pace()
			_test_preflight()
			_test_engineering()
			_test_fieldwork()
			_test_apprentice_ideas()
			_test_dock_receipts()
			_test_distribution()
			_test_aluminium_plan()
			_test_liquid_book()
			_test_pipe_crossing()
			_test_belt_pickup()
			_test_board_and_road()
			_test_pack_van()
			_test_dock_turn()
			for l in selftest_log:
				print("SJÄLVTEST ", l)
			print("SJÄLVTEST klart: %d fel" % selftest_log.filter(func(x): return x.begins_with("FEL")).size())
			if not args.has("shot"):
				get_tree().quit()
