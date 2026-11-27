extends RefCounted

const YAW := -PI * 0.19
const PILLAR_X := 91.0
const WING_X := 190.0
const END_X := 273.0

const PILLAR := Rect2(-18.5, -20.5, 37, 43)
const WING := Rect2(-88, -21, 176, 42)
const END_POST := Rect2(-6.5, -22, 13, 44)
const FOOTPRINTS := [PILLAR, WING, END_POST]
const OFFSETS := [PILLAR_X, WING_X, END_X]
const EDGE_SLOP := 0.025

static func local_point(point: Vector2, origin: Vector2) -> Vector2:
	return (point - origin).rotated(YAW)

static func slide(from: Vector2, to: Vector2, origin: Vector2, radius: float) -> Vector2:
	if minf(from.x, to.x) > origin.x + 340.0 or maxf(from.x, to.x) < origin.x - 340.0:
		return to
	var at := local_point(from, origin)
	var goal := local_point(to, origin)
	var walls: Array[Rect2] = []
	for index in range(FOOTPRINTS.size()):
		for side: float in [-1.0, 1.0]:
			var wall: Rect2 = FOOTPRINTS[index].grow(radius)
			wall.position.x += OFFSETS[index] * side
			walls.append(wall)
	for axis in [0, 1]:
		var cross: int = 1 - axis
		var edge := goal[axis]
		for wall in walls:
			if at[cross] <= wall.position[cross] + EDGE_SLOP or at[cross] >= wall.end[cross] - EDGE_SLOP:
				continue
			if at[axis] <= wall.position[axis] + EDGE_SLOP and edge > wall.position[axis]:
				edge = wall.position[axis]
			elif at[axis] >= wall.end[axis] - EDGE_SLOP and edge < wall.end[axis]:
				edge = wall.end[axis]
		at[axis] = edge
	return origin + at.rotated(-YAW)
