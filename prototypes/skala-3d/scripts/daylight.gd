extends Node
## Dygnet: solen går upp, står högt, går ner i varmt ljus, och natten är blå med måne och stjärnor.
## Ljus och solpaneler följer samma klocka även när spelaren väljer fast belysning.
## Tiden räknas ur spelets tick, så den följer med i sparningen och är densamma för alla i ett nätspel.

const Energy = preload("res://scripts/sim/energy.gd")
const DAY_TICKS := Energy.DAY_TICKS
const START := Energy.START
const DUSK := Energy.DUSK
const STILL := 0.33 # tiden som visas när dygnet är avstängt: som spelet alltid har sett ut
const SETTINGS := "user://skala3d_bild.cfg"

var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var enabled := true
var fixed := -1.0 # --tid=0..1 låser tiden (för skärmbilder)
var night := 0.0 # 0 på dagen, 1 mitt i natten: styr lampor och strålkastare
var t_now := 0.0
var _applied := -1.0

func _ready() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		enabled = cf.get_value("bild", "dygn", true)

func set_enabled(on: bool) -> void:
	enabled = on
	var cf := ConfigFile.new()
	cf.set_value("bild", "dygn", on)
	cf.save(SETTINGS)

## Tiden på dygnet, 0..1: 0 är soluppgång, DUSK är solnedgång.
func time_of(tick_n: int) -> float:
	if fixed >= 0.0:
		return fixed
	if not enabled:
		return STILL
	return Energy.time_of(tick_n)

static func _ss(a: float, b: float, x: float) -> float:
	var k := clampf((x - a) / (b - a), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)

## Hur mycket natt det är vid tiden t (0..1), och hur varmt ljuset är (1 vid soluppgång och solnedgång).
static func night_at(t: float) -> float:
	return _ss(DUSK - 0.03, DUSK + 0.04, t) - _ss(0.96, 1.0, t)

static func warm_at(t: float) -> float:
	if t >= DUSK:
		return 1.0
	var k := 1.0 - sin(PI * t / DUSK)
	return k * k

func update(tick_n: int, work_light := false) -> void:
	# Bänken och ritbordet har en egen arbetsbelysning. Bara bilden byter ljus.
	var t := STILL if work_light else time_of(tick_n)
	if _applied >= 0.0 and absf(t - _applied) < 0.001:
		return # ljuset ställs om ungefär en gång i sekunden, inte varje bild
	_applied = t
	t_now = t
	night = night_at(t)
	var warm := warm_at(t)
	# Låt sidoljuset falla in över modellen före skymningen. Lämna
	# arbetsbänken neutral så att receptens färger är lätta att läsa.
	var golden := 0.0 if work_light else sin(PI * warm)
	var is_day := t < DUSK
	# skarven mellan sol och måne göms i en kort stund med nästan inget riktat ljus
	var seam := minf(minf(absf(t - DUSK), t), 1.0 - t)
	var dip := _ss(0.0, 0.025, seam)
	if is_day:
		var k := t / DUSK
		sun.rotation_degrees = Vector3(-(12.0 + 50.0 * sin(PI * k) - 6.0 * golden), lerpf(-105.0, 40.0, k), 0)
		sun.light_color = Color("fff1dc").lerp(Color("ff9654"), warm + 0.14 * golden)
		sun.light_energy = lerpf(1.1, 0.8, warm) * dip
	else:
		var k := (t - DUSK) / (1.0 - DUSK)
		sun.rotation_degrees = Vector3(-(38.0 + 14.0 * sin(PI * k)), lerpf(60.0, 150.0, k), 0)
		sun.light_color = Color("a9c0ff")
		sun.light_energy = 0.42 * dip
	sun.shadow_opacity = lerpf(0.35, 1.0 - 0.28 * night, dip)
	# himlen: blå på dagen, rosa och orange vid horisonten i skymning och gryning, mörkblå på natten
	var top := Color(0.24, 0.43, 0.72).lerp(Color(0.26, 0.3, 0.56), warm * (1.0 - night)).lerp(Color(0.015, 0.03, 0.09), night)
	var hor := Color(0.72, 0.82, 0.90).lerp(Color(0.98, 0.62, 0.42), warm * (1.0 - night)).lerp(Color(0.07, 0.11, 0.22), night)
	sky_mat.set_shader_parameter("top_color", top)
	sky_mat.set_shader_parameter("horizon_color", hor)
	sky_mat.set_shader_parameter("ground_color", Color(0.32, 0.36, 0.30).lerp(Color(0.04, 0.06, 0.1), night))
	sky_mat.set_shader_parameter("night", night)
	# på natten är himlen mörk, så dess ljus förstärks: natten ska vara blå, inte svart
	env.ambient_light_energy = lerpf(0.42 + golden * 0.07, 3.8, night)
	# Behåll teckningen i mörka plåtar och gummi i månskenet.
	env.adjustment_contrast = lerpf(1.07, 0.985, night)
	env.fog_light_color = Color("c4d4e4").lerp(Color(0.95, 0.7, 0.55), warm * (1.0 - night) * 0.7).lerp(Color(0.05, 0.08, 0.16), night)
	env.fog_density = lerpf(0.0007, 0.0013, maxf(night, warm * 0.6))
	env.glow_intensity = lerpf(0.5, 0.95, night)
	env.adjustment_saturation = lerpf(1.18, 1.05, night)
