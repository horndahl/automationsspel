extends Node
## Ljud: effekter (med varianter och läge i världen), miljöljud, maskinbrum och bandskrammel som följer
## det kameran tittar på, och bakgrundsmusik. Ljudnivåerna sparas i user://skala3d_ljud.cfg.

const B = preload("res://scripts/sim/balance.gd")
const SETTINGS := "user://skala3d_ljud.cfg"
const BUSES := ["Musik", "Effekter", "Miljö"]

var main
var silent := false
var streams := {} # namn -> [AudioStream, ...] (varianter)
var players := []
var players3d := []
var loops := {} # namn -> AudioStreamPlayer
var vol := {"Musik": 0.55, "Effekter": 0.85, "Miljö": 0.7}
var muted := false
var hum_level := 0.0
var belt_level := 0.0

func _ready() -> void:
	_setup_buses()
	_load_settings()
	var dir := DirAccess.open("res://sounds")
	if dir:
		for f in dir.get_files():
			if not f.ends_with(".wav"):
				continue
			var nm := f.get_basename()
			var base := nm.rstrip("0123456789")
			var st = load("res://sounds/" + f)
			if st == null:
				continue
			if not streams.has(base):
				streams[base] = []
			streams[base].append(st)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Effekter"
		add_child(p)
		players.append(p)
	for i in 10:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Effekter"
		p.unit_size = 9.0
		p.max_distance = 90.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		main.add_child.call_deferred(p)
		players3d.append(p)
	for spec in [["music", "Musik", 0.0], ["ambient", "Miljö", -4.0], ["hum", "Miljö", -80.0], ["beltloop", "Miljö", -80.0]]:
		if not streams.has(spec[0]):
			continue
		var st: AudioStream = streams[spec[0]][0]
		# loopen sätts i importinställningarna (.wav.import: edit/loop_mode=2); reserv om den saknas
		if st is AudioStreamWAV and st.loop_mode == AudioStreamWAV.LOOP_DISABLED and st.data.size() > 0:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = st.data.size() / 2 # 16 bitar mono
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = spec[1]
		p.volume_db = spec[2]
		add_child(p)
		loops[spec[0]] = p
		if not silent:
			p.play()

func _setup_buses() -> void:
	for nm in BUSES:
		if AudioServer.get_bus_index(nm) >= 0:
			continue
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, nm)
		AudioServer.set_bus_send(i, "Master")
		if nm == "Effekter":
			var rv := AudioEffectReverb.new()
			rv.room_size = 0.35
			rv.damping = 0.6
			rv.wet = 0.12
			rv.dry = 1.0
			AudioServer.add_bus_effect(i, rv)
		if nm == "Musik":
			var lp := AudioEffectLowPassFilter.new()
			lp.cutoff_hz = 9000
			AudioServer.add_bus_effect(i, lp)
	_apply_volumes()

func _apply_volumes() -> void:
	for nm in BUSES:
		var i := AudioServer.get_bus_index(nm)
		if i < 0:
			continue
		var v: float = vol.get(nm, 0.7)
		AudioServer.set_bus_mute(i, muted or v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(max(v, 0.001)))

func set_volume(bus: String, v: float) -> void:
	vol[bus] = clampf(v, 0.0, 1.0)
	_apply_volumes()
	_save_settings()

func toggle_mute() -> void:
	muted = not muted
	_apply_volumes()
	_save_settings()

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		for nm in BUSES:
			vol[nm] = cf.get_value("ljud", nm, vol[nm])
		muted = cf.get_value("ljud", "tyst", false)
	_apply_volumes()

func _save_settings() -> void:
	var cf := ConfigFile.new()
	for nm in BUSES:
		cf.set_value("ljud", nm, vol[nm])
	cf.set_value("ljud", "tyst", muted)
	cf.save(SETTINGS)

func _pick(nm: String):
	if not streams.has(nm):
		return null
	var arr: Array = streams[nm]
	return arr[randi() % arr.size()]

func play(nm: String, db := -6.0) -> void:
	if silent:
		return
	var st = _pick(nm)
	if st == null:
		return
	for p in players:
		if not p.playing:
			p.stream = st
			p.volume_db = db
			p.pitch_scale = randf_range(0.94, 1.06)
			p.play()
			return

## Ljud från en plats i världen (hörs från rätt håll och tystnar på avstånd).
func play_at(nm: String, pos: Vector3, db := -4.0) -> void:
	if silent:
		return
	if main.view == "bench":
		play(nm, db - 2.0)
		return
	var st = _pick(nm)
	if st == null:
		return
	for p in players3d:
		if not p.is_inside_tree():
			continue
		if not p.playing:
			p.stream = st
			p.volume_db = db
			p.pitch_scale = randf_range(0.94, 1.06)
			p.global_position = pos
			p.play()
			return

## Maskinbrum och bandskrammel efter hur mycket som arbetar nära det kameran tittar på.
func update(dt: float) -> void:
	if silent:
		return
	var s = main.s
	var grid = s.grid_of(main.view)
	var center: Vector3 = main.focus - main._view_origin()
	var radius := 16.0 if main.view == "floor" else 30.0
	var work := 0.0
	var belts := 0
	for e in grid.entities:
		var d := Vector2(e.x + e.w / 2.0 - center.x, e.y + e.h / 2.0 - center.z).length()
		if d > radius:
			continue
		var fall := 1.0 - d / radius
		match e.kind:
			"machine":
				if e.status == "work":
					work += 1.0 * fall
			"drill":
				work += e.util * 0.8 * fall
			"instance":
				if e.flow.status == "work":
					work += 2.0 * fall
			"belt":
				if e.item != null:
					belts += 1
	hum_level = lerp(hum_level, clampf(work / 5.0, 0.0, 1.0), min(1.0, dt * 2.0))
	belt_level = lerp(belt_level, clampf(belts / 18.0, 0.0, 1.0), min(1.0, dt * 2.0))
	if loops.has("hum"):
		loops.hum.volume_db = linear_to_db(max(0.0005, hum_level * 0.6))
	if loops.has("beltloop"):
		loops.beltloop.volume_db = linear_to_db(max(0.0005, belt_level * 0.45))
	if loops.has("ambient"):
		loops.ambient.volume_db = -4.0 if main.view == "floor" else -14.0
