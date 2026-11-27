extends RefCounted

const Model = preload("res://stage_model.gd")
const REAR_LEFT := Vector2(143, 107)
const REAR_RIGHT := Vector2(815, 107)
const FRONT_RIGHT := Vector2(892, 462)
const FRONT_LEFT := Vector2(67, 462)

enum Edge { LEFT, RIGHT, REAR, FRONT }

var _project: Basis
var _unproject: Basis
var rim: PackedVector2Array
var field := Model.FIELD

func _init(a := REAR_LEFT, b := REAR_RIGHT, c := FRONT_RIGHT, d := FRONT_LEFT) -> void:
	# A projective map keeps straight attack paths straight on the trapezoid.
	rim = PackedVector2Array([a, b, c, d, a])
	var edge1 := b - c
	var edge2 := d - c
	var remainder := a - b + c - d
	var determinant := edge1.cross(edge2)
	var g := remainder.cross(edge2) / determinant
	var h := edge1.cross(remainder) / determinant
	var x := b - a + b * g
	var y := d - a + d * h
	_project = Basis(Vector3(x.x, x.y, g), Vector3(y.x, y.y, h), Vector3(a.x, a.y, 1.0))
	_unproject = _project.inverse()

func to_screen(world: Vector2) -> Vector2:
	var unit := (world - Model.FIELD.position) / Model.FIELD.size
	var projected := _project * Vector3(unit.x, unit.y, 1.0)
	return Vector2(projected.x, projected.y) / projected.z

func to_world(screen: Vector2) -> Vector2:
	var unit := _unproject * Vector3(screen.x, screen.y, 1.0)
	return Model.FIELD.position + Vector2(unit.x, unit.y) / unit.z * Model.FIELD.size

func scale_at(world: Vector2) -> float:
	return lerpf(0.84, 1.12, clampf((world.y - Model.FIELD.position.y) / Model.FIELD.size.y, 0.0, 1.0))

static func near_edge(world: Vector2) -> Edge:
	var distances := [
		world.x - Model.FIELD.position.x, Model.FIELD.end.x - world.x,
		world.y - Model.FIELD.position.y, Model.FIELD.end.y - world.y,
	]
	var nearest := 0
	for index in range(1, distances.size()):
		if distances[index] < distances[nearest]:
			nearest = index
	return nearest as Edge

static func clip_floor_segment(from: Vector2, to: Vector2, bounds := Model.FIELD) -> PackedVector2Array:
	var delta := to - from
	var start := 0.0
	var finish := 1.0
	for axis in range(2):
		var low := bounds.position[axis]
		var high := bounds.end[axis]
		if is_zero_approx(delta[axis]):
			if from[axis] < low or from[axis] > high:
				return PackedVector2Array()
			continue
		var a := (low - from[axis]) / delta[axis]
		var b := (high - from[axis]) / delta[axis]
		start = maxf(start, minf(a, b))
		finish = minf(finish, maxf(a, b))
		if start > finish:
			return PackedVector2Array()
	return PackedVector2Array([from + delta * start, from + delta * finish])
