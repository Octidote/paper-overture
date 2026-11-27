extends Node2D

const CHEST = preload("res://assets/chest-stage.jpg")
const THEATRE = preload("res://assets/chapter-two-stage.png")
const FoldingScreen = preload("res://folding_screen.gd")
const SIZE := Vector2(1250, 780)
const FOLD_END := 0.42
const CLOSE_END := 1.48
const LOCK_END := 1.66
const PUSH_START := 1.72
const REVEAL_START := 2.08
const TITLE_START := 2.88
const END := 3.20
const BRASS := Color("#dfae6c")
const DARK := Color("#080a0e")
const REAR := Vector2(480, 98)
const FRONT := Vector2(480, 471)
const CLASP_REFLECTION := FRONT + Vector2(0, 26.5)
const SCREEN_AXIS := Vector2(625, 398)
const MATCH_ZOOM := 2.45
const CHEST_SOURCE := Vector2(1672, 941)
var _folding_screen := FoldingScreen.new(self)

var stage_at := Vector2.ZERO
var stage_scale := 1.0
var elapsed := 0.0

func seek(seconds: float) -> void:
	elapsed = clampf(seconds, 0.0, END)
	queue_redraw()

func chest_camera() -> Transform2D:
	var push := smoothstep(PUSH_START, REVEAL_START, elapsed)
	var clasp := stage_at + CLASP_REFLECTION * stage_scale
	return _camera(clasp, clasp.lerp(SIZE * 0.5, push), lerpf(1.0, MATCH_ZOOM, push))

func chest_transform() -> Transform2D:
	return chest_camera() * Transform2D(0.0, Vector2.ONE * stage_scale, 0.0, stage_at)

func theatre_camera() -> Transform2D:
	var pull := smoothstep(REVEAL_START, 2.58, elapsed)
	return _camera(SCREEN_AXIS, (SIZE * 0.5).lerp(SCREEN_AXIS, pull), lerpf(MATCH_ZOOM, 1.0, pull))

func _camera(subject: Vector2, target: Vector2, zoom: float) -> Transform2D:
	return Transform2D(0.0, Vector2.ONE * zoom, 0.0, target - subject * zoom)

func _draw() -> void:
	if elapsed >= REVEAL_START:
		_draw_theatre()
	elif elapsed >= FOLD_END:
		_draw_chest()

func _draw_chest() -> void:
	var advance := clampf(inverse_lerp(FOLD_END, CLOSE_END, elapsed), 0.0, 1.0)
	var close := advance * advance * (2.0 - advance)
	var angle := lerpf(deg_to_rad(104.0), 0.0, close)
	var open_height := sin(angle)
	var horizontal := cos(angle)
	var thickness := lerpf(8.0, 15.0, close)
	var front := Vector2(REAR.x, REAR.y + (FRONT.y - REAR.y) * horizontal - 370.0 * open_height)
	var front_half := 445.0 / (1.0 + 0.20 * open_height)
	var back_half := 365.0
	var view := chest_transform()
	draw_set_transform_matrix(view)

	# The shadow sits on the floor while the hinged lid moves above it.
	var shadow_strength := smoothstep(0.22, 0.84, close) * 0.70
	var shadow_length := clampf(front.y - REAR.y + open_height * 77.0, 12.0, 373.0)
	for band in range(7):
		var depth := shadow_length * lerpf(0.78, 1.0, float(band + 1) / 7.0)
		var half := lerpf(back_half, 445.0, depth / 373.0)
		var shadow := PackedVector2Array([REAR + Vector2(-back_half, 0), REAR + Vector2(back_half, 0),
			REAR + Vector2(half, depth), REAR + Vector2(-half, depth)])
		draw_colored_polygon(shadow, Color(0.021, 0.027, 0.019, shadow_strength / 7.0))

	var back_left := REAR - Vector2(back_half, 0)
	var back_right := REAR + Vector2(back_half, 0)
	var front_left := front - Vector2(front_half, 0)
	var front_right := front + Vector2(front_half, 0)
	var lid := PackedVector2Array([back_left, back_right, front_right, front_left])
	var projected_height := front.y - REAR.y
	if absf(projected_height) > 1.5:
		var outside := projected_height > 0.0
		var depth := Vector2(0, thickness)
		for side in [[back_left, front_left], [front_right, back_right]]:
			var a: Vector2 = side[0]
			var b: Vector2 = side[1]
			var flank := PackedVector2Array([a, b, b + depth, a + depth])
			_textured_quad(flank, CHEST, Rect2(208, 645, 1010, 30), CHEST_SOURCE, Color("#93604a"))
		var grain := Rect2(267, 234, 1140, 360) if outside else Rect2(192, 55, 1280, 132)
		var tint := Color("#d0ae8c") if outside else Color("#a28d78")
		_textured_quad(lid, CHEST, grain, CHEST_SOURCE, tint)
		_draw_lid_frame(lid, outside)
	var edge := PackedVector2Array([front_left, front_right, front_right + Vector2(0, thickness),
		front_left + Vector2(0, thickness)])
	_textured_quad(edge, CHEST, Rect2(91, 653, 1476, 36), CHEST_SOURCE, Color("#d8a978"))
	draw_line(edge[3], edge[2], Color("#170e0c"), 3.0, true)
	_draw_clasp(front + Vector2(0, thickness * 0.5), close)
	var seam := 1.0 - smoothstep(CLOSE_END, 1.87, elapsed)
	if elapsed >= CLOSE_END and seam > 0.0:
		var span := front_half * lerpf(0.17, 0.98, seam)
		var join := front + Vector2(0, thickness + 1.0)
		draw_line(join - Vector2(span, 0), join + Vector2(span, 0), Color(1.0, 0.49, 0.20, 0.23 * seam), 10.0, true)
		draw_line(join - Vector2(span, 0), join + Vector2(span, 0), Color(1.0, 0.75, 0.40, seam), 1.7, true)
	draw_set_transform(Vector2.ZERO)
	var match_fade := smoothstep(1.83, REVEAL_START, elapsed)
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(DARK, match_fade))
	var shine := 0.32 * smoothstep(LOCK_END, 1.79, elapsed)
	_draw_reflection(view * CLASP_REFLECTION, lerpf(shine, 1.0, match_fade))

func _draw_lid_frame(lid: PackedVector2Array, outside: bool) -> void:
	var trace := lid.duplicate()
	trace.append(lid[0])
	draw_polyline(trace, Color("#2b1915"), 16.0, true)
	draw_polyline(trace, Color("#843e2f") if outside else Color("#62402e"), 10.0, true)
	draw_polyline(trace, BRASS.darkened(0.31), 1.7, true)
	if not outside:
		return
	var trim := PackedVector2Array()
	for uv in [Vector2(0.031, 0.064), Vector2(0.969, 0.064), Vector2(0.969, 0.936),
			Vector2(0.031, 0.936), Vector2(0.031, 0.064)]:
		trim.append(_at(lid, uv.x, uv.y))
	draw_polyline(trim, Color("#bb874e"), 1.25, true)
	var panel := PackedVector2Array()
	for uv in [Vector2(0.22, 0.41), Vector2(0.78, 0.41), Vector2(0.78, 0.67), Vector2(0.22, 0.67)]:
		panel.append(_at(lid, uv.x, uv.y))
	_textured_quad(panel, CHEST, Rect2(399, 678, 874, 62), CHEST_SOURCE, Color("#e9c69a"))
	draw_line(panel[0], panel[1], Color("#b58552"), 1.3, true)
	draw_line(panel[3], panel[2], Color("#9a693f"), 1.3, true)
	for index in range(4):
		var corner := lid[index]
		var along := corner.lerp(lid[(index + 1) % 4], 0.067)
		var across := corner.lerp(lid[posmod(index - 1, 4)], 0.12)
		var metal := PackedVector2Array([corner, along, along + (across - corner) * 0.66,
			across + (along - corner) * 0.67, across])
		var copper_uv := PackedVector2Array([Vector2(109, 653), Vector2(160, 653), Vector2(160, 676),
			Vector2(143, 684), Vector2(109, 684)])
		for point in range(copper_uv.size()):
			copper_uv[point] /= CHEST_SOURCE
		draw_polygon(metal, PackedColorArray([Color("#e1ad74")]), copper_uv, CHEST)
		draw_line(along, corner, BRASS, 1.2, true)
		draw_line(corner, across, BRASS, 1.2, true)
		draw_circle((corner + along + across) / 3.0, 2.7, BRASS.darkened(0.48), true, -1, true)

func _draw_clasp(at: Vector2, closed: float) -> void:
	var buckle := smoothstep(CLOSE_END, LOCK_END, elapsed)
	var hinge := at - Vector2(0, 3)
	var length := lerpf(10.0, 29.0, buckle)
	var shift := sin(buckle * PI) * -8.0
	draw_rect(Rect2(hinge + Vector2(-17, -7), Vector2(34, 10)), Color("#392319"))
	var pin := Rect2(hinge + Vector2(-15, -7), Vector2(30, 6))
	draw_texture_rect_region(CHEST, pin, Rect2(110, 648, 48, 13), Color("#e1ae73"))
	var tip := hinge + Vector2(shift, length)
	var plate := PackedVector2Array([hinge - Vector2(10, 0), hinge + Vector2(10, 0),
		tip + Vector2(10, -4), tip + Vector2(6, 0), tip + Vector2(-6, 0), tip + Vector2(-10, -4)])
	var copper_uv := PackedVector2Array([Vector2(111, 668), Vector2(149, 668), Vector2(149, 700),
		Vector2(142, 707), Vector2(116, 707), Vector2(111, 700)])
	for index in range(copper_uv.size()):
		copper_uv[index] /= CHEST_SOURCE
	draw_polygon(plate, PackedColorArray([Color("#ad774b").lerp(Color("#f4ca8d"), closed * 0.7)]), copper_uv, CHEST)
	plate.append(plate[0])
	draw_polyline(plate, BRASS.lightened(0.12), 1.4, true)
	draw_circle(hinge + Vector2(0, 4), 2.5, Color("#4c3024"), true, -1, true)
	draw_circle(tip + Vector2(0, -7), 2.7, Color("#42291a"), true, -1, true)
	var flash := smoothstep(1.62, LOCK_END, elapsed) * (1.0 - smoothstep(LOCK_END, 1.80, elapsed))
	if flash > 0:
		draw_circle(tip - Vector2(0, 7), 18.0 * flash, Color(1.0, 0.65, 0.28, flash * 0.26), true, -1, true)

func _draw_theatre() -> void:
	var light := smoothstep(REVEAL_START, 2.56, elapsed)
	var turn := smoothstep(2.54, 2.85, elapsed)
	var view := theatre_camera()
	draw_rect(Rect2(Vector2.ZERO, SIZE), DARK)
	draw_set_transform_matrix(view)
	draw_texture_rect(THEATRE, Rect2(Vector2.ZERO, SIZE), false, Color(1.0, 0.98, 0.96, light))
	_draw_screen(SCREEN_AXIS, light, turn, view)
	_draw_side_light()
	_draw_tone(SCREEN_AXIS, smoothstep(2.55, 3.05, elapsed), light, turn)
	draw_set_transform(Vector2.ZERO)
	_draw_reflection(view * SCREEN_AXIS, 1.0 - smoothstep(REVEAL_START, 2.49, elapsed))

func _draw_reflection(at: Vector2, strength: float) -> void:
	if strength <= 0.0:
		return
	for ring in range(6, 0, -1):
		draw_circle(at, float(ring) * 4.6, Color(0.96, 0.61, 0.31, 0.033 * strength), true, -1, true)
	draw_arc(at + Vector2(0, 3), 9.0, -2.67, -0.41, 24, Color(1.0, 0.66, 0.29, strength * 0.72), 3.8, true)
	draw_line(at - Vector2(5, -1), at + Vector2(5, -2), Color(1.0, 0.88, 0.65, strength), 2.2, true)

func _draw_side_light() -> void:
	var amount := smoothstep(2.20, 2.73, elapsed)
	var strength := sin(amount * PI) * 0.15
	if strength <= 0.001:
		return
	var peak := lerpf(179.0, 1050.0, amount)
	var a := Vector2(peak - 410, 239)
	var b := Vector2(peak - 147, 695)
	var c := Vector2(peak + 159, 280)
	var d := Vector2(peak + 427, 725)
	var middle_top := a.lerp(c, 0.63)
	var middle_bottom := b.lerp(d, 0.63)
	var spill := Color(1.0, 0.66, 0.29, 0.0)
	var stations := [Vector2(0.0, 0.0), Vector2(0.30, 1.0), Vector2(0.72, 0.78), Vector2(1.0, 0.0)]
	for index in range(stations.size() - 1):
		var top: Vector2 = stations[index]
		var bottom: Vector2 = stations[index + 1]
		var warm_top := Color(spill, strength * top.y)
		var warm_bottom := Color(spill, strength * bottom.y)
		var center_top := middle_top.lerp(middle_bottom, top.x)
		var center_bottom := middle_top.lerp(middle_bottom, bottom.x)
		draw_polygon(PackedVector2Array([a.lerp(b, top.x), center_top, center_bottom, a.lerp(b, bottom.x)]),
			PackedColorArray([spill, warm_top, warm_bottom, spill]))
		draw_polygon(PackedVector2Array([center_top, c.lerp(d, top.x), c.lerp(d, bottom.x), center_bottom]),
			PackedColorArray([warm_top, spill, spill, warm_bottom]))

func _draw_screen(at: Vector2, light: float, turn: float, view: Transform2D) -> void:
	_draw_paper_shadow(at + Vector2(281 - 34 * turn, 48), light, turn, view)
	_folding_screen.draw(at, light, turn, view)

func _draw_paper_shadow(at: Vector2, light: float, turn: float, view: Transform2D) -> void:
	var shadow := PackedVector2Array([Vector2(-47, 23), Vector2(-50, -11), Vector2(-37, -28),
		Vector2(-30, -46), Vector2(-14, -35), Vector2(4, -46), Vector2(14, -30), Vector2(27, -13),
		Vector2(30, 6), Vector2(18, 32), Vector2(-4, 48), Vector2(-26, 36)])
	var sway := Vector2(10 * turn, -6 * turn)
	draw_set_transform_matrix(view * Transform2D(-0.13 + turn * 0.13, Vector2(1.06, 1.05), 0.0, at + sway))
	draw_colored_polygon(shadow, Color(0.095, 0.041, 0.045, light))
	shadow.append(shadow[0])
	draw_polyline(shadow, Color(0.67, 0.25, 0.16, light * 0.74), 2.0, true)
	for x in [-16, 9]:
		var eye := Vector2(x, -4)
		draw_line(eye - Vector2(5, 2), eye + Vector2(5, 1), Color(0.94, 0.48, 0.24, light * 0.82), 2.4, true)
	draw_set_transform_matrix(view)

func _draw_tone(at: Vector2, travel: float, light: float, turn: float) -> void:
	if travel <= 0.0:
		return
	var begin := at + Vector2(-314, 216)
	var bend := at + Vector2(167, 201)
	var across := at + Vector2(279 - 10 * turn, 173)
	var end := at + Vector2(292 - 24 * turn, 22)
	var trace := PackedVector2Array()
	for index in range(43):
		var t := float(index) / 42.0 * travel
		trace.append(begin.lerp(bend, t / 0.54) if t < 0.54 else bend.bezier_interpolate(
			bend + Vector2(120, 0), across, end, (t - 0.54) / 0.46))
	draw_polyline(trace, Color(1.0, 0.46, 0.21, 0.13 * light), 17.0, true)
	draw_polyline(trace, Color(0.94, 0.64, 0.31, 0.54 * light), 3.2, true)
	draw_polyline(trace, Color(1.0, 0.85, 0.56, 0.86 * light), 1.25, true)
	var head := trace[-1]
	for index in range(4, 0, -1):
		draw_circle(head, index * 4.0, Color(1.0, 0.66, 0.30, 0.075 * light), true, -1, true)
	draw_circle(head, 3.0, Color(1.0, 0.92, 0.68, light), true, -1, true)
	for index in range(2, trace.size(), 3):
		var point := trace[index] + Vector2(sin(index * 4.7) * 5.0, cos(index * 5.7) * 10.0)
		draw_circle(point, 1.0 + index % 3 * 0.4, Color(1.0, 0.72, 0.40, light * 0.52), true, -1, true)

func _at(quad: PackedVector2Array, u: float, v: float) -> Vector2:
	# Use the ends' widths as reciprocal depth so atlas details do not shear.
	var rear_width := quad[0].distance_to(quad[1])
	var front_width := quad[3].distance_to(quad[2])
	var screen_v := v * rear_width / lerpf(front_width, rear_width, v)
	return quad[0].lerp(quad[1], u).lerp(quad[3].lerp(quad[2], u), screen_v)

func _textured_quad(quad: PackedVector2Array, texture: Texture2D, area: Rect2, source: Vector2, tint: Color) -> void:
	var colors := PackedColorArray([tint])
	var top := area.position / source
	var bottom := area.end / source
	for index in range(8):
		var v0 := float(index) / 8.0
		var v1 := float(index + 1) / 8.0
		var strip := PackedVector2Array([_at(quad, 0.0, v0), _at(quad, 1.0, v0),
			_at(quad, 1.0, v1), _at(quad, 0.0, v1)])
		var y0 := lerpf(top.y, bottom.y, v0)
		var y1 := lerpf(top.y, bottom.y, v1)
		var uv := PackedVector2Array([Vector2(top.x, y0), Vector2(bottom.x, y0),
			Vector2(bottom.x, y1), Vector2(top.x, y1)])
		draw_polygon(strip, colors, uv, texture)
