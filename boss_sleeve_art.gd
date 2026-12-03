extends RefCounted

const WEAVE = preload("res://assets/boss-weave.png")
const OUTSIDE := [Vector2(-7, -6), Vector2(10, -10), Vector2(26, -5),
	Vector2(47, 5), Vector2(66, 24), Vector2(82, 45), Vector2(91, 64)]
const INSIDE := [Vector2(-7, 10), Vector2(9, 31), Vector2(19, 54),
	Vector2(33, 75), Vector2(52, 89), Vector2(73, 88), Vector2(91, 64)]

var canvas: Node2D

func _init(target: Node2D) -> void:
	canvas = target

func paint(wrist: Vector2, side: float, angle: float, alpha: float, intact: bool, scale: float,
		tone: Color, rim_light: float) -> void:
	if not intact:
		var tear := PackedVector2Array()
		for point: Vector2 in [Vector2(-7, -6), Vector2(20, -2), Vector2(17, 10),
			Vector2(24, 16), Vector2(13, 14), Vector2(13, 23), Vector2(-7, 10)]:
			tear.append(wrist + _offset(point, side, angle) * scale)
		canvas.draw_colored_polygon(tear, Color(Color("#742820") * tone, alpha))
		canvas.draw_polyline(tear, Color(Color("#aa6040") * tone, alpha), 1.4, true)
		return
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var triangles := PackedInt32Array()
	var hem := PackedVector2Array()
	var fold := PackedVector2Array()
	var lower_fold := PackedVector2Array()
	var edge := PackedVector2Array()
	for index in range(OUTSIDE.size()):
		var outside: Vector2 = OUTSIDE[index]
		var inside: Vector2 = INSIDE[index]
		var crease := outside.lerp(inside, 0.28 + 0.17 * sin(index * 0.40))
		points.append_array([wrist + _offset(outside, side, angle) * scale, wrist + _offset(crease, side, angle) * scale,
			wrist + _offset(inside, side, angle) * scale])
		var u := lerpf(0.34, 0.64, float(index) / (OUTSIDE.size() - 1))
		uv.append_array([Vector2(u, 0.04), Vector2(u, 0.41), Vector2(u, 0.96)])
		colors.append_array([Color(Color("#e3bd9c") * tone, alpha), Color(Color("#ffedcc") * tone, alpha),
			Color(Color("#b38778") * tone, alpha)])
		if index in [1, 2, 3, 4, 5]:
			edge.append(points[-3])
		hem.append(points[-1])
		fold.append(points[-2])
		lower_fold.append(wrist + _offset(outside.lerp(inside, 0.76 - 0.12 * sin(index * 0.67)), side, angle) * scale)
		if index < OUTSIDE.size() - 1:
			var a := index * 3
			triangles.append_array([a, a + 1, a + 3, a + 1, a + 4, a + 3,
				a + 1, a + 2, a + 4, a + 2, a + 5, a + 4])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), triangles, points, colors,
		uv, PackedInt32Array(), PackedFloat32Array(), WEAVE.get_rid())
	canvas.draw_polyline(hem, Color(Color("#d17842") * tone, alpha * 0.94), 1.6, true)
	canvas.draw_polyline(lower_fold, Color(0.22, 0.048, 0.03, alpha * 0.32), 3.6, true)
	canvas.draw_polyline(fold, Color(Color("#ffab63") * tone, alpha * (0.31 + 0.23 * rim_light)), 1.6, true)
	if rim_light > 0.01:
		canvas.draw_polyline(edge, Color(1.0, 0.71, 0.42, alpha * rim_light * 0.66), 1.55, true)

static func hem_offset(side: float, angle: float) -> Vector2:
	return _offset(OUTSIDE[-1], side, angle)

static func _offset(point: Vector2, side: float, angle: float) -> Vector2:
	var turned := point.rotated(angle)
	return Vector2(turned.x * side, turned.y)
