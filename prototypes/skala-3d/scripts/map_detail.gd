extends Control
## Närbilden ritas i fönstrets upplösning. Geometrin ligger kvar i Godots
## ritlista när bara spelaren och fordonen flyttar sig.
const B = preload("res://scripts/sim/balance.gd")
const GridView = preload("res://scripts/grid_view.gd")
const INK := Color("102333")
const GOLD := Color("ffbf53")
const DIRECTIONS := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const COLORS := {
	"instance": Color("4c9fdd"), "drill": GOLD, "power": Color("ffe07b"),
	"sink": Color("dde5df"), "workbench": Color("c69152"), "source": Color("c9d5de"),
	"odling": Color("9aca60"), "vatska": Color("69bbdf"), "rela": Color("66cece"),
	"sorter": Color("67c8c0"), "splitter": Color("a5c3cc"), "bridge": Color("ecc276"),
}

var game
var infrastructure_only := false
var area := Rect2i()
var _key := []
var _tiles := []
var _step := Vector2.ONE

func _ready() -> void:
	# En stängd karta ska inte hålla kvar ett spel som lästs ut ur minnet.
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			game = null
			_tiles.clear()
			_key = [])

func update_plan(s, region: Rect2i, details: Array) -> void:
	if game != s or area != region or _key != details:
		if game != s or area != region or _key.is_empty() or _key[0] != details[0]:
			_tiles.clear()
			for e in s.world.entities:
				if region.intersects(Rect2i(e.x, e.y, e.w, e.h)):
					_tiles.append(e)
		game = s
		area = region
		_key = details
		queue_redraw()

func _at(p: Vector2) -> Vector2:
	return (p - Vector2(area.position)) * _step

## Samma mjuka cirkel i olika storlekar och färger. Godot kan
## rita många markörer i följd med samma textur i ett enda anrop.
var _disc: GradientTexture2D

func dot(layer: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if _disc == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.82, 0.98])
		ramp.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
		_disc = GradientTexture2D.new()
		_disc.width = 64
		_disc.height = 64
		_disc.gradient = ramp
		_disc.fill = GradientTexture2D.FILL_RADIAL
		_disc.fill_from = Vector2(0.5, 0.5)
		_disc.fill_to = Vector2(1.0, 0.5)
	var half := Vector2.ONE * (radius / 0.9)
	layer.draw_texture_rect(_disc, Rect2(center - half, 2.0 * half), false, color)

func _draw() -> void:
	if not game or area.size.x == 0:
		return
	_step = size / Vector2(area.size)
	var unit := _step.x
	# Tunna rutlinjer ger en skala utan att täcka skog, sjöar eller malm.
	if unit >= 4:
		for x in range(area.position.x, area.end.x):
			if posmod(x, 10) == 0:
				var p := Vector2((x - area.position.x) * unit, 0)
				draw_line(p, p + Vector2(0, size.y), Color("c4e7ef13"))
		for y in range(area.position.y, area.end.y):
			if posmod(y, 10) == 0:
				var p := Vector2(0, (y - area.position.y) * _step.y)
				draw_line(p, p + Vector2(size.x, 0), Color("c4e7ef13"))
	# Separata linjer för band och rör. Räkna inte ett rör som en hel byggnad.
	var rails := PackedVector2Array()
	var pipes := PackedVector2Array()
	for e in _tiles:
		if e.kind == "belt" or (e.kind == "vatska" and e.vt == "ror"):
			var center := _at(Vector2(e.x + 0.5, e.y + 0.5))
			var line := rails if e.kind == "belt" else pipes
			if e.kind == "belt":
				var d: Vector2 = DIRECTIONS[e.rot] * _step
				line.append(center - d * 0.36)
				line.append(center + d * 0.68)
			else:
				for d in DIRECTIONS:
					var other = game.world.at(e.x + int(d.x), e.y + int(d.y))
					if other != null and other.kind == "vatska":
						line.append(center)
						line.append(center + d * _step * 0.6)
				draw_circle(center, maxf(1, unit * 0.28), COLORS.vatska)
	if not rails.is_empty():
		draw_multiline(rails, Color("192534"), maxf(1.7, unit * 0.86))
		draw_multiline(rails, Color("566271"), maxf(1, unit * 0.33))
	if not pipes.is_empty():
		draw_multiline(pipes, Color("7fcae8"), maxf(1, unit * 0.55))
	for e in _tiles:
		if e.kind == "belt" or (e.kind == "vatska" and e.vt == "ror"):
			continue
		var r := Rect2(_at(Vector2(e.x, e.y)), Vector2(e.w, e.h) * _step)
		var c: Color = COLORS.get(e.kind, Color("7f98a2"))
		var p := r.get_center()
		if e.kind == "drill":
			dot(self, p, unit * 0.94, INK)
			dot(self, p, unit * 0.72, c)
			dot(self, p, unit * 0.32, INK)
		else:
			draw_rect(r, INK)
			draw_rect(r.grow(-minf(1.3, unit * 0.14)), c)
			if r.size.x >= 14 and r.size.y >= 11:
				draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 1.5)), c.lightened(0.55))
				draw_rect(Rect2(r.position + Vector2(2, r.size.y - 4), Vector2(r.size.x - 4, 2)), c.darkened(0.35))
			if e.kind == "instance" and minf(r.size.x, r.size.y) > 18:
				var version = game.get_version(e.module_id, e.version)
				if version != null and not version.card.outputs.is_empty():
					var side := minf(26, minf(r.size.x, r.size.y) - 5)
					var icon: Texture2D = preload("res://scripts/models.gd").icons.item_icon(version.card.outputs[0].item)
					draw_texture_rect(icon, Rect2(p - Vector2.ONE * side / 2, Vector2.ONE * side), false)
	if infrastructure_only:
		return
	for e in game.relays():
		var p := _at(Vector2(e.x + e.w * 0.5, e.y + e.h * 0.5))
		var radius := unit * B.RELAY_RADIUS
		var online: bool = game.relay_online(e)
		var color := Color("6bdfcf") if online else Color("ff8865")
		if online:
			draw_arc(p, radius, 0, TAU, 160, Color("0d283490"), 4.0, true)
			draw_arc(p, radius, 0, TAU, 160, Color(color, 0.86), 1.8, true)
		else:
			for i in 48:
				draw_arc(p, radius, TAU * i / 48, TAU * (i + 0.6) / 48, 5, color, 1.8, true)
		draw_circle(p, 8, INK, true, -1, true)
		draw_circle(p, 6, color, true, -1, true)
		draw_circle(p, 3, Color.WHITE, true, -1, true)
	var visible_area := Rect2(Vector2.ZERO, size).grow(7.0)
	for t in game.troubles():
		var p := _at(Vector2(t.x, t.y))
		if visible_area.has_point(p):
			dot(self, p, 6.5, INK)
			dot(self, p, 5, GridView.trouble_color(t.kind))
