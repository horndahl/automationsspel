extends MeshInstance3D
## En enda yta för vindkartan. Varje texel visar utfallet för ett torn
## med mitten i motsvarande korsning i byggnätet.
const B = preload("res://scripts/sim/balance.gd")
const R := 14
const WIDTH := 2 * R + 1
var _image := Image.create_empty(WIDTH, WIDTH, false, Image.FORMAT_RGBA8)
var _texture: ImageTexture
var _key := Vector3i(-1, -1, -1)
var _center := Vector2i.ZERO
var _colors := {}

func _init() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(WIDTH, WIDTH)
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_texture = ImageTexture.create_from_image(_image)
	mat.albedo_texture = _texture
	material_override = mat

func show_at(s, cell: Vector2i) -> void:
	visible = true
	var key := Vector3i(s.world.get_instance_id(), s.world.power_rev, s.exploration.revision)
	if key == _key and cell.distance_squared_to(_center) < 16:
		return
	if _key != key or _colors.size() > 4096:
		_colors.clear()
	_key = key
	_center = cell
	position = Vector3(cell.x + 1, 0.045, cell.y + 1)
	_image.fill(Color.TRANSPARENT)
	for y in range(-R, R + 1):
		for x in range(-R, R + 1):
			var delta := Vector2i(x, y)
			if delta.length_squared() >= R * R:
				continue
			var p := cell + delta
			if not _colors.has(p):
				_colors[p] = _color(s, p)
			var tint: Color = _colors[p]
			tint.a *= 1.0 - smoothstep(R - 5, R, delta.length())
			_image.set_pixel(x + R, y + R, tint)
	_texture.update(_image)

## Överlappande delar i nästa utsnitt återanvänder mark- och vindprovet.
func _color(s, p: Vector2i) -> Color:
	if not s.exploration.known(Vector2(p + Vector2i.ONE)) or s.ground_error(p.x, p.y, 2, 2) != "":
		return Color.TRANSPARENT
	var kw: int = s.wind.preview(s, p, false).kw
	if kw < 25:
		return Color("bd603470")
	if kw < 40:
		return Color("efae3770")
	return Color("63ab5048") if kw == 40 else Color("57a9ed70")
