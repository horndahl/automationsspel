extends RefCounted
## Tillfälligt ritspår för en enda vara. Delare har ingen egen bandtid i
## simuleringen. Dela nästa bands tid mellan växeln och bandet, utan att
## ändra när mottagaren får sin vara eller gissa vilken utgång som blir ledig.
const Grid = preload("res://scripts/sim/grid.gd")
const Bridge = preload("res://scripts/belt_bridge.gd")

class Leg:
	var start: Vector3
	var hub: Vector3
	var end: Vector3
	var yaw_in: float
	var yaw_out: float
	var offset: float
	var length: float

	func pose(distance: float) -> Transform3D:
		var t := clampf((distance - offset) / length, 0.0, 1.0)
		if start.y != end.y:
			var tx := Bridge.half_pose(end.y > start.y, t)
			var align := Basis(Vector3.UP, yaw_out)
			tx.origin = (start + end) * 0.5 * Vector3(1, 0, 1) + align * tx.origin
			tx.basis = Basis(Vector3.UP, lerp_angle(yaw_in, yaw_out, t)) * tx.basis
			return tx
		var pos := start.lerp(end, t)
		if yaw_in != yaw_out and start != hub:
			# Avrunda hörnet men behåll rätt tangent vid båda skarvarna.
			pos = start.lerp(hub, t).lerp(hub.lerp(end, t), t)
		return Transform3D(Basis(Vector3.UP, lerp_angle(yaw_in, yaw_out, t)), pos)

var item: String
var legs: Array[Leg] = []
var length := 0.0
var traveled := 0.0
var tick: int
var direction: int

func _init(part: Dictionary, now: int, waiting := false, high := false) -> void:
	item = part.item
	tick = now
	enter(part)
	if high:
		legs[0].start.y = Bridge.DECK_Y
	if waiting:
		traveled = length

func enter(part: Dictionary) -> void:
	var leg := Leg.new()
	leg.hub = Vector3(part.x + 0.5, Bridge.FLOOR_Y, part.y + 0.5)
	leg.end = leg.hub
	leg.start = leg.hub - Vector3(Grid.DX[part.rot], 0, Grid.DY[part.rot]) * 0.5
	leg.yaw_in = -part.rot * PI / 2.0
	leg.yaw_out = leg.yaw_in
	leg.offset = length
	leg.length = 0.5
	length += leg.length
	legs.append(leg)

# I väntan på besked rullar varan till mitten. Vid kö stannar den där.
func distance_at(now: float) -> float:
	var speed := maxf(2.0, length - traveled) / maxf(Grid.belt_step - 1, 1.0)
	return minf(length, traveled + maxf(now - tick, 0.0) * speed)

func leave(dir: int, height: float, now: int) -> void:
	direction = dir
	traveled = distance_at(now)
	tick = now
	# Även en sluten slinga av enbart delare ska ha ett begränsat ritspår.
	while legs.size() > 1 and traveled >= legs[1].offset:
		legs.pop_front()
	var leg := legs[-1]
	# Behåll det som redan visats, även om det blev en hel kö före svängen.
	if height == Bridge.DECK_Y or is_equal_approx(leg.start.y, Bridge.DECK_Y):
		var ramp := Leg.new()
		ramp.start = leg.hub
		ramp.hub = leg.hub
		ramp.offset = length
		ramp.yaw_in = leg.yaw_in
		legs.append(ramp)
		leg = ramp
	elif traveled > leg.offset:
		leg.start = leg.pose(traveled).origin
		leg.offset = traveled
	leg.end = leg.hub + Vector3(Grid.DX[dir], 0, Grid.DY[dir]) * 0.5
	leg.end.y = height
	leg.yaw_out = -dir * PI / 2.0
	leg.length = length - leg.offset + 0.5
	length += 0.5

func pose(distance: float) -> Transform3D:
	for leg in legs:
		if distance <= leg.offset + leg.length:
			return leg.pose(distance)
	return legs[-1].pose(length)

## Negativt avstånd betyder att varan ännu är i förgreningen.
func belt_progress(t: float) -> float:
	return lerpf(traveled - length, 1.0, t)
