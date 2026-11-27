extends RefCounted

const PAPER = preload("res://assets/chest-scenery.png")
var _canvas: Node2D

func _init(canvas: Node2D) -> void:
	_canvas = canvas

func draw(at: Vector2, light: float, turn: float, view := Transform2D.IDENTITY, show_rotary := true) -> void:
	var spread := absf(turn)
	var points: Array[Vector2] = [
		Vector2(-241 + 30 * spread, 16 + 8 * turn),
		Vector2(-163 + 17 * spread, -13 + 5 * turn),
		Vector2(-86 + 9 * spread, 9 + 2 * turn),
		Vector2.ZERO,
		Vector2(83 - 12 * spread, 8 - 2 * turn),
		Vector2(162 - 23 * spread, -12 - 5 * turn),
		Vector2(240 - 34 * spread, 15 - 8 * turn),
	]
	var height := Vector2(0, 226)
	for index in range(points.size()):
		if not show_rotary:
			points[index].x *= 1.0 + turn * (0.13 if index < 3 else -0.13)
		points[index] += at + Vector2(0, 154)
	_canvas.draw_set_transform_matrix(view * Transform2D(0.0, Vector2(1, 0.17), 0.0, at + Vector2(0, 154)))
	for ring in range(5, 0, -1):
		_canvas.draw_circle(Vector2.ZERO, 242.0 + ring * 8.0, Color(0.013, 0.012, 0.02, light * 0.08), true, -1, true)
	_canvas.draw_set_transform_matrix(view)
	for index in range(points.size() - 1):
		var a := points[index] - height
		var b := points[index + 1] - height
		var panel := PackedVector2Array([a, b, points[index + 1], points[index]])
		var source := Rect2(111 + index * 46, 579, 46, 370)
		var extent := PAPER.get_size()
		var uv := PackedVector2Array([source.position / extent, Vector2(source.end.x, source.position.y) / extent,
			source.end / extent, Vector2(source.position.x, source.end.y) / extent])
		_canvas.draw_colored_polygon(panel, Color(0.21, 0.083, 0.064, light))
		var face_light := 0.84 + (0.09 if index % 2 == 0 else -0.11) + turn * (-0.09 if index < 3 else 0.09)
		_canvas.draw_polygon(panel, PackedColorArray([Color(0.90, 0.55, 0.34, light * face_light)]), uv, PAPER)
		panel.append(a)
		_canvas.draw_polyline(panel, Color(0.126, 0.081, 0.065, light), 9.0, true)
		_canvas.draw_polyline(panel, Color(0.80, 0.53, 0.29, light), 1.2, true)
		for level in [0.12, 0.88]:
			var pin := a.lerp(points[index], level)
			_canvas.draw_line(pin - Vector2(3, 6), pin + Vector2(3, 6), Color(0.84, 0.54, 0.26, light), 4.0, true)
	if show_rotary:
		draw_rotary(at, light, turn)

func draw_rotary(at: Vector2, light: float, turn: float) -> void:
	_canvas.draw_circle(at, 16.0, Color(0.18, 0.093, 0.049, light), true, -1, true)
	_canvas.draw_circle(at, 13.0, Color(0.67, 0.35, 0.15, light), true, -1, true)
	_canvas.draw_arc(at, 12.0, -2.9, -0.30, 24, Color(0.99, 0.73, 0.42, light), 1.9, true)
	var arm := Vector2.from_angle(lerpf(-0.9, 0.35, turn)) * 8.0
	_canvas.draw_line(at - arm, at + arm, Color(0.30, 0.15, 0.07, light), 2.5, true)
	_canvas.draw_circle(at, 3.0, Color(0.99, 0.71, 0.40, light), true, -1, true)
