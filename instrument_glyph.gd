extends RefCounted

const FACE := Color("#e2bb7d")
const LIT_EDGE := Color("#f4d69f")
const BEVEL := Color("#a36c3c")
const CUT := Color("#70482b")
const SHADOW := Color("#322418")

static func paint(canvas: CanvasItem, instrument: int, center: Vector2, scale_factor := 1.0) -> void:
	var glyph_scale := Vector2.ONE * scale_factor
	match instrument:
		0:
			canvas.draw_set_transform(center, 0.63, glyph_scale)
			_draw_pipa(canvas)
		1:
			canvas.draw_set_transform(center, -0.26, glyph_scale)
			_draw_suona(canvas)
		2:
			canvas.draw_set_transform(center, 0.0, glyph_scale)
			_draw_bells(canvas)
	canvas.draw_set_transform(Vector2.ZERO)

static func _relief(canvas: CanvasItem, shape: PackedVector2Array) -> void:
	var edge := shape.duplicate()
	edge.append(shape[0])
	canvas.draw_polyline(edge, SHADOW, 2.2, true)
	canvas.draw_colored_polygon(shape, FACE)

static func _draw_pipa(canvas: CanvasItem) -> void:
	_relief(canvas, PackedVector2Array([
		Vector2(-2.6, -18), Vector2(1.4, -18.5), Vector2(3.1, -16.7),
		Vector2(2.5, -5), Vector2(4.4, -1), Vector2(7.8, 3.1), Vector2(9.8, 7.4),
		Vector2(9.4, 11.4), Vector2(6, 14.8), Vector2(0, 16), Vector2(-6, 14.8),
		Vector2(-9.4, 11.4), Vector2(-9.8, 7.4), Vector2(-7.8, 3.1),
		Vector2(-4.4, -1), Vector2(-2.5, -5)]))
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(2.5, -5), Vector2(4.4, -1), Vector2(7.8, 3.1), Vector2(9.8, 7.4),
		Vector2(9.4, 11.4), Vector2(6, 14.8), Vector2(0, 16), Vector2(-6, 14.8),
		Vector2(0, 13.7), Vector2(5.5, 11.4), Vector2(7, 8), Vector2(6, 4.6)]), BEVEL)
	canvas.draw_polyline(PackedVector2Array([
		Vector2(-7.5, 9), Vector2(-7, 6), Vector2(-4, 2), Vector2(-2.8, -0.4)]), LIT_EDGE, 1.15, true)
	canvas.draw_line(Vector2(-4.6, -14.6), Vector2(3.9, -14.6), BEVEL, 1.8, true)
	canvas.draw_line(Vector2(-3.8, -11.4), Vector2(4.6, -11.4), BEVEL, 1.8, true)
	canvas.draw_line(Vector2(-0.8, -14), Vector2(-1.5, 10), CUT, 1.1, true)
	canvas.draw_line(Vector2(0.8, -14), Vector2(1.5, 10), CUT, 1.1, true)
	canvas.draw_line(Vector2(-4, 10), Vector2(4, 10), CUT, 1.7, true)

static func _draw_suona(canvas: CanvasItem) -> void:
	_relief(canvas, PackedVector2Array([
		Vector2(-17, -1.5), Vector2(-14, -1.6), Vector2(-11.6, -3),
		Vector2(-4, -3.2), Vector2(4.4, -4.2), Vector2(10, -6.1), Vector2(15.6, -10),
		Vector2(17.7, -8), Vector2(18.8, 0), Vector2(17.7, 8), Vector2(15.6, 10),
		Vector2(10, 6.1), Vector2(4.4, 4.2), Vector2(-4, 3), Vector2(-11.6, 2),
		Vector2(-14, 0.8), Vector2(-17, 0.6)]))
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(-13, 0.2), Vector2(5, 1.3), Vector2(11, 3), Vector2(15.6, 7.6),
		Vector2(15.6, 10), Vector2(10, 6.1), Vector2(4.4, 4.2), Vector2(-11.6, 2)]), BEVEL)
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(15.6, -8), Vector2(17, -5.8), Vector2(17.8, 0), Vector2(17, 5.8),
		Vector2(15.6, 8), Vector2(14.3, 5.8), Vector2(13.8, 0), Vector2(14.3, -5.8)]), CUT)
	canvas.draw_polyline(PackedVector2Array([
		Vector2(15.6, -9), Vector2(13.4, -5.7), Vector2(12.9, 0),
		Vector2(13.4, 5.7), Vector2(15.6, 9)]), LIT_EDGE, 1.5, true)
	canvas.draw_polyline(PackedVector2Array([
		Vector2(-12.2, -1.8), Vector2(4, -3), Vector2(9.6, -4.9)]), LIT_EDGE, 1.1, true)
	for x: float in [-9.0, -4.6, -0.2]:
		canvas.draw_circle(Vector2(x, -0.3), 1.04, CUT, true, -1.0, true)

static func _draw_bells(canvas: CanvasItem) -> void:
	for side: float in [-1.0, 1.0]:
		canvas.draw_line(Vector2(side * 15, -10), Vector2(side * 15.7, 10), SHADOW, 3.9, true)
		canvas.draw_line(Vector2(side * 15, -10), Vector2(side * 15.7, 10), BEVEL, 2.5, true)
		canvas.draw_line(Vector2(side * 12.8, 11), Vector2(side * 18.4, 11), FACE, 2.1, true)
	_draw_bell(canvas, Vector2(-9, 0), 3.2, 7.0)
	_draw_bell(canvas, Vector2(0, -0.5), 4.1, 11.3)
	_draw_bell(canvas, Vector2(9, -0.4), 3.5, 8.7)
	_relief(canvas, PackedVector2Array([
		Vector2(-19, -13.6), Vector2(-15.7, -12), Vector2(15.7, -12), Vector2(19, -13.6),
		Vector2(18, -9.7), Vector2(15, -8.5), Vector2(-15, -8.5), Vector2(-18, -9.7)]))
	canvas.draw_line(Vector2(-14.5, -11.5), Vector2(14.5, -11.5), LIT_EDGE, 1.0, true)

static func _draw_bell(canvas: CanvasItem, at: Vector2, half_width: float, depth: float) -> void:
	canvas.draw_line(Vector2(at.x, -9), at + Vector2(0, 1), BEVEL, 1.8, true)
	_relief(canvas, PackedVector2Array([
		at + Vector2(-half_width * 0.52, -3), at + Vector2(half_width * 0.52, -3),
		at + Vector2(half_width * 0.72, depth * 0.42), at + Vector2(half_width, depth - 1),
		at + Vector2(half_width * 0.65, depth), at + Vector2(-half_width * 0.65, depth),
		at + Vector2(-half_width, depth - 1), at + Vector2(-half_width * 0.72, depth * 0.42)]))
	canvas.draw_line(at + Vector2(-half_width * 0.63, depth - 1.2),
		at + Vector2(half_width * 0.63, depth - 1.2), CUT, 1.3, true)
	canvas.draw_line(at + Vector2(-half_width * 0.28, -1.3),
		at + Vector2(-half_width * 0.48, depth - 2.7), LIT_EDGE, 1.1, true)
