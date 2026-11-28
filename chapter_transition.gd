extends Node2D

const CHEST = preload("res://assets/chest-stage.jpg")
const LIFT = preload("res://assets/escort-lift.png")
const SIZE := Vector2(1250, 780)
const FOLD_END := 0.42
const CLOSE_END := 1.48
const LOCK_END := 1.66
const PUSH_START := 1.72
const MATCH_START := 2.00
const REVEAL_START := 2.08
const MATCH_END := 2.24
const STAND_START := 2.32
const STAND_END := 2.70
const GRIP_SETTLE := 2.74
const PICKUP_END := 3.10
const DIALOGUE_AT := 3.12
const LEAP_START := 3.15
const TITLE_START := 3.17
const HANDOFF_START := 3.45
const END := 3.85
const BRASS := Color("#dfae6c")
const DARK := Color("#080a0e")
const REAR := Vector2(480, 98)
const FRONT := Vector2(480, 471)
const CLASP_REFLECTION := FRONT + Vector2(0, 26.5)

const MATCH_ZOOM := 2.45
const CHEST_SOURCE := Vector2(1672, 941)
const CASE_LENGTH := 194.0
const CASE_WIDTH := 78.0
const CASE_DEPTH := 38.0
const CASE_GRIP := Vector3(0, CASE_LENGTH + 28.0, 14)
const CASE_CLASP := Vector3(-19, CASE_LENGTH * 0.5, 0)
const GROUND_DEPTH := Vector2(-0.86, -0.24)
const LIFT_HAND := Vector2(875, 600)
const GRIP_FINGERS: Array[Vector2] = [
	Vector2(854, 615), Vector2(858, 598), Vector2(862, 589), Vector2(867, 585),
	Vector2(873, 583), Vector2(878, 587), Vector2(883, 583), Vector2(890, 584),
	Vector2(895, 588), Vector2(899, 589), Vector2(901, 599), Vector2(901, 612),
	Vector2(896, 620), Vector2(887, 626), Vector2(873, 628), Vector2(861, 624),
]


var stage_at := Vector2.ZERO
var stage_scale := 1.0
var elapsed := 0.0
var landing_foot := Vector2.ZERO

func seek(seconds: float) -> void:
	elapsed = clampf(seconds, 0.0, END)
	queue_redraw()

func chest_camera() -> Transform2D:
	var push := smoothstep(PUSH_START, REVEAL_START, elapsed)
	var clasp := stage_at + CLASP_REFLECTION * stage_scale
	return _camera(clasp, clasp.lerp(SIZE * 0.5, push), lerpf(1.0, MATCH_ZOOM, push))

func chest_transform() -> Transform2D:
	return chest_camera() * Transform2D(0.0, Vector2.ONE * stage_scale, 0.0, stage_at)

func _camera(subject: Vector2, target: Vector2, zoom: float) -> Transform2D:
	return Transform2D(0.0, Vector2.ONE * zoom, 0.0, target - subject * zoom)

func _draw() -> void:
	if elapsed >= FOLD_END and elapsed < REVEAL_START:
		_draw_chest()
	if elapsed >= MATCH_START:
		_draw_lift()
	elif elapsed >= LOCK_END:
		_draw_match_light(chest_transform() * CLASP_REFLECTION)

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

func _draw_lift() -> void:
	var light := smoothstep(MATCH_START, 2.43, elapsed)
	var pose := _lift_pose()
	var plate: Rect2 = pose.plate
	var clasp: Vector2 = pose.base + _case_point(CASE_CLASP, pose.lean).rotated(pose.swing)
	# Keep the two clasps aligned at the cut, then pull back to the traveler.
	var pull := smoothstep(REVEAL_START, 2.60, elapsed)
	var zoom := lerpf(2.55, 1.0, pull)
	var focus := (chest_transform() * CLASP_REFLECTION).lerp(clasp, pull)
	var view := _camera(clasp, focus, zoom)
	if elapsed >= REVEAL_START:
		draw_rect(Rect2(Vector2.ZERO, SIZE), DARK)
	draw_texture_rect(LIFT, Rect2(view * plate.position, plate.size * zoom), false, Color(1, 1, 1, light))
	var shadow_alpha: float = light * (1.0 - pose.lift)
	if shadow_alpha > 0.0:
		var reach := CASE_LENGTH * sin(pose.lean)
		var sole := CASE_DEPTH * cos(pose.lean)
		var shadow_center: Vector2 = pose.ground + GROUND_DEPTH * (reach - sole) * 0.5
		var span := CASE_WIDTH * 0.56 + (reach + sole) * GROUND_DEPTH.length() * 0.49
		var shadow_angle := GROUND_DEPTH.angle() + PI
		draw_set_transform_matrix(view * Transform2D(shadow_angle, Vector2(span + 5.0, 13), 0.0, shadow_center))
		draw_circle(Vector2.ZERO, 1.0, Color(0.045, 0.036, 0.038, 0.27 * shadow_alpha), true, -1.0, true)
		draw_set_transform_matrix(view * Transform2D(shadow_angle, Vector2(span, 8), 0.0, shadow_center))
		draw_circle(Vector2.ZERO, 1.0, Color(0.033, 0.031, 0.031, 0.55 * shadow_alpha), true, -1.0, true)
		draw_set_transform_matrix(view * Transform2D(0.0, Vector2(CASE_WIDTH * 0.52, 4), 0.0, pose.ground))
		draw_circle(Vector2.ZERO, 1.0, Color(0.031, 0.026, 0.027, 0.58 * shadow_alpha), true, -1.0, true)
	draw_set_transform_matrix(view * Transform2D(pose.swing, pose.base))
	_draw_case(pose.lean, light)
	draw_set_transform(Vector2.ZERO)
	if elapsed >= 2.60:
		_draw_gripping_fingers(plate, view)
	if elapsed < MATCH_END:
		_draw_match_light(focus)
	if elapsed >= LEAP_START:
		var lip := Vector3(-CASE_WIDTH * 0.5, CASE_LENGTH - 30.0, 0)
		_draw_paper_leap(view * (pose.base + _case_point(lip, pose.lean).rotated(pose.swing)))

func _lift_pose() -> Dictionary:
	var lean := PI * 0.5 * (1.0 - smoothstep(STAND_START, STAND_END, elapsed))
	var lift := smoothstep(GRIP_SETTLE, PICKUP_END, elapsed)
	var step := smoothstep(3.17, END, elapsed)
	var swing := 0.043 * sin(smoothstep(3.04, 3.55, elapsed) * TAU)
	var inset := Vector2(47, 55)
	var plate := Rect2(-inset, SIZE + inset * 2)
	var fist_on_plate := plate.size * LIFT_HAND / LIFT.get_size()
	var ground := plate.position + fist_on_plate + Vector2(0, 38) - _case_point(CASE_GRIP, 0.0)
	plate.position += Vector2(-21.0 * step, 38.0 * (1.0 - lift))
	var hand := plate.position + fist_on_plate
	# Roll around the short edge on the ground, then pivot around the grip in the hand.
	var base := ground if elapsed < STAND_END else hand - _case_point(CASE_GRIP, lean).rotated(swing)
	return {"plate": plate, "hand": hand, "ground": ground, "base": base, "lean": lean, "lift": lift, "swing": swing}

func _draw_gripping_fingers(plate: Rect2, view: Transform2D) -> void:
	# Sample the same illustration over the handle, where the curled fingers face the camera.
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var source_size := LIFT.get_size()
	for finger in GRIP_FINGERS:
		var uv := finger / source_size
		uvs.append(uv)
		points.append(view * (plate.position + plate.size * uv))
	draw_polygon(points, PackedColorArray([Color.WHITE]), uvs, LIFT)

func _case_point(point: Vector3, lean: float) -> Vector2:
	# The lower rear short edge stays at the origin for the entire tilt.
	var depth_and_height := Vector2(point.z - CASE_DEPTH, point.y).rotated(-lean)
	return Vector2(point.x, -depth_and_height.y) + GROUND_DEPTH * depth_and_height.x

func _case_points(points: Array[Vector3], lean: float) -> PackedVector2Array:
	var projected := PackedVector2Array()
	for point in points:
		projected.append(_case_point(point, lean))
	return projected

func _draw_case(lean: float, opacity: float) -> void:
	var foot_left := Vector3(-CASE_WIDTH * 0.5, 0, 0)
	var foot_right := Vector3(CASE_WIDTH * 0.5, 0, 0)
	var length := Vector3(0, CASE_LENGTH, 0)
	var left := foot_left + length
	var right := foot_right + length
	var depth := Vector3(0, 0, CASE_DEPTH)
	var side := _case_points([foot_left + depth, left + depth, left, foot_left], lean)
	var front := _case_points([foot_left, left, right, foot_right], lean)
	_textured_quad(side, CHEST, Rect2(309, 246, 320, 154), CHEST_SOURCE, Color(Color("#8a6458"), opacity))
	var end_depth: float = (_case_point(depth, lean) - _case_point(Vector3.ZERO, lean)).y
	var outlines: Array[PackedVector2Array] = [side, front]
	if absf(end_depth) > 0.5:
		var end_offset := length if end_depth < 0.0 else Vector3.ZERO
		var end_face := _case_points([foot_left + end_offset, foot_right + end_offset,
			foot_right + end_offset + depth, foot_left + end_offset + depth], lean)
		_textured_quad(end_face, CHEST, Rect2(267, 239, 1140, 145), CHEST_SOURCE, Color(Color("#c6a78a"), opacity))
		outlines.append(end_face)
	_textured_quad(front, CHEST, Rect2(82, 648, 1510, 120), CHEST_SOURCE, Color(Color("#dec3a0"), opacity))
	for edge in outlines:
		var outline: PackedVector2Array = edge.duplicate()
		outline.append(outline[0])
		draw_polyline(outline, Color(Color("#302422"), opacity), 2.8, true)
	draw_line(front[0].lerp(front[3], 0.22), front[1].lerp(front[2], 0.22), Color(BRASS, opacity), 2.1, true)
	var handle := _case_points([CASE_GRIP + Vector3(-27, -28, 0), CASE_GRIP + Vector3(-24, -7, 0),
		CASE_GRIP + Vector3(-14, 0, 0), CASE_GRIP + Vector3(14, 0, 0),
		CASE_GRIP + Vector3(24, -7, 0), CASE_GRIP + Vector3(27, -28, 0)], lean)
	draw_polyline(handle, Color(Color("#241914"), opacity), 7.5, true)
	draw_polyline(handle, Color(BRASS, opacity), 2.7, true)
	var lock := _case_points([CASE_CLASP + Vector3(-10, 8, 0), CASE_CLASP + Vector3(9, 8, 0),
		CASE_CLASP + Vector3(9, -8, 0), CASE_CLASP + Vector3(-10, -8, 0)], lean)
	draw_colored_polygon(lock, Color(BRASS, opacity))
	draw_circle(_case_point(CASE_CLASP, lean), 2.6, Color(Color("#3c291e"), opacity), true, -1.0, true)

func _draw_match_light(at: Vector2) -> void:
	var shine := smoothstep(LOCK_END, 1.83, elapsed) * (1.0 - smoothstep(REVEAL_START, MATCH_END, elapsed))
	draw_circle(at, 13.0, Color(BRASS, 0.11 * shine), true, -1.0, true)
	draw_circle(at, 4.5, Color(BRASS, 0.72 * shine), true, -1.0, true)

func _draw_paper_leap(source_foot: Vector2) -> void:
	var glide := smoothstep(LEAP_START, 3.73, elapsed)
	if glide <= 0.0:
		return
	var foot := _leap_foot(source_foot, glide)
	var angle := lerpf(-0.30, 0.0, glide)
	var scale_at_foot := lerpf(1.0, 0.82, glide)
	var trail := PackedVector2Array()
	for index in range(22):
		var progress := float(index) / 21.0 * glide
		trail.append(_leap_foot(source_foot, progress) - Vector2(0, 16))
	draw_polyline(trail, Color(0.98, 0.60, 0.33, 0.22), 12.0, true)
	draw_polyline(trail, Color("#edc487"), 1.8, true)
	draw_set_transform(foot - Vector2(0, 21).rotated(angle) * scale_at_foot, angle, Vector2.ONE * scale_at_foot)
	draw_colored_polygon(PackedVector2Array([Vector2(-18, 17), Vector2(-12, -7), Vector2(7, -11),
		Vector2(12, 2), Vector2(20, 18), Vector2(1, 21)]), Color("#3b8a80"))
	draw_line(Vector2(-12, 16), Vector2(14, 17), Color("#c9a875"), 2.3, true)
	draw_circle(Vector2(0, -13), 7.0, Color("#dbc49d"), true, -1, true)
	draw_line(Vector2(-9, -18), Vector2(8, -19), Color("#242523"), 5.0, true)
	draw_set_transform(Vector2.ZERO)

func _leap_foot(source_foot: Vector2, progress: float) -> Vector2:
	return source_foot.lerp(landing_foot, progress) - Vector2(0, 112.0 * sin(progress * PI))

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
