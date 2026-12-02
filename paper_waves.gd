extends RefCounted

const Model = preload("res://stage_model.gd")
const StageProjection = preload("res://stage_projection.gd")
const PAPER := Color("#eedcb3")
const JADE := Color("#82a99a")
const VERMILION := Color("#cc6946")
const RED_INK := Color("#783623")
const RING_INK := Color("#659792")
const INK := Color("#193b39")
const OPENING_TIME := 0.07
const CROWDED_TAIL := 0.22
const WASH_DEPTH_STEPS := 6
const WASH_SWEEP_STEPS := 18

static var _bristles: Texture2D
static var _suona_wash: Texture2D
static var _wash_triangles := PackedInt32Array()

var _canvas: Node2D
var _projection: StageProjection
var _floor: PackedVector2Array
var _light_ground: bool

func _init(canvas: Node2D, projection: StageProjection, light_ground := false) -> void:
	_canvas = canvas
	_projection = projection
	_light_ground = light_ground
	var field := projection.field
	_floor = PackedVector2Array([field.position, Vector2(field.end.x, field.position.y), field.end, Vector2(field.position.x, field.end.y)])
	if _bristles == null:
		_bristles = _make_bristles()
	if _suona_wash == null:
		_suona_wash = _make_suona_wash()
	if _wash_triangles.is_empty():
		for row in range(WASH_DEPTH_STEPS):
			for column in range(WASH_SWEEP_STEPS):
				var a := row * (WASH_SWEEP_STEPS + 1) + column
				var b := a + WASH_SWEEP_STEPS + 1
				_wash_triangles.append_array(PackedInt32Array([a, b, b + 1, a, b + 1, a + 1]))

static func _make_bristles() -> ImageTexture:
	const WIDTH := 192
	const HEIGHT := 36
	var image := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	var noise := RandomNumberGenerator.new()
	noise.seed = 7813
	for row in range(HEIGHT):
		var edge := absf(2.0 * (row + 0.5) / HEIGHT - 1.0)
		var pigment := noise.randf_range(0.86, 1.0)
		if row % 7 in [1, 4]:
			pigment *= noise.randf_range(0.18, 0.54)
		var drag := noise.randf_range(0.025, 0.20) + edge * 0.13
		var tip := noise.randf_range(0.91, 1.048) - edge * 0.10
		var grain_phase := noise.randf_range(0.0, TAU)
		for column in range(WIDTH):
			var distance := float(column) / (WIDTH - 1)
			var grain := noise.randf_range(0.80, 1.0) * (0.90 + 0.10 * sin(distance * 38.0 + grain_phase))
			var alpha := smoothstep(drag, drag + 0.19, distance) * (1.0 - smoothstep(tip - 0.06, tip, distance))
			var fray := 1.0 - smoothstep(0.71, 1.0, edge + (1.0 - distance) * 0.22)
			image.set_pixel(column, row, Color(1.0, 1.0, 1.0, alpha * pigment * grain * fray))
	return ImageTexture.create_from_image(image)

static func _make_suona_wash() -> ImageTexture:
	const WIDTH := 256
	const HEIGHT := 128
	const BRICK := Color("#c03923")
	const DARK := Color("#812312")
	const OCHRE := Color("#df753c")
	var image := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 5947
	noise.frequency = 0.039
	var grain := RandomNumberGenerator.new()
	grain.seed = 8653
	for row in range(HEIGHT):
		var side := absf(2.0 * float(row) / (HEIGHT - 1) - 1.0)
		var contour := noise.get_noise_2d(31.0, row * 1.9)
		var front := 0.988 - side * side * 0.046 + contour * 0.042
		for column in range(WIDTH):
			var distance := float(column) / (WIDTH - 1)
			var cloud := noise.get_noise_2d(column * 0.70, row * 0.92)
			var fiber := noise.get_noise_2d(column * 0.22 + 430.0, row * 7.8)
			var ripple := (grain.randf() - 0.5) * 0.68 + fiber * 0.71
			var boundary := side + cloud * 0.08 + ripple * 0.038
			var wing := 1.0 - smoothstep(0.56, 0.985, boundary)
			var leading_edge := front + ripple * 0.040
			var feather := 1.0 - smoothstep(leading_edge - 0.039, leading_edge + 0.004, distance)
			var body := smoothstep(0.025, 0.68, distance) * wing * feather
			var sediment := clampf(0.88 + cloud * 0.33 + ripple * 0.45, 0.54, 1.0)
			var crest := smoothstep(front - 0.132, front - 0.031, distance) * (1.0 - side * 0.23)
			var pigment := DARK.lerp(BRICK, clampf(0.85 + cloud * 0.34 + ripple * 0.27, 0.20, 1.0))
			pigment = pigment.lerp(OCHRE, crest * (0.65 + ripple * 0.25))
			image.set_pixel(column, row, Color(pigment, 0.85 * body * sediment))
	return ImageTexture.create_from_image(image)

func draw(shot: Model.Shot, crowded := false) -> void:
	var spent := maxf(0.0, shot.age - shot.travel_time())
	var linger := Model.ECHO_TAIL if shot.echo else CROWDED_TAIL if crowded else Model.WAVE_TAIL
	var opacity := 1.0 - smoothstep(linger * 0.27, linger, spent)
	if opacity <= 0.0:
		return
	if not shot.echo and shot.form != "cone" and shot.age < OPENING_TIME:
		_cast(shot)
	if shot.travel < 3.0:
		return
	var trail := opacity * (0.56 if crowded else 1.0)
	var front := opacity * (1.0 - 0.44 * smoothstep(0.018, linger * 0.37, spent))
	match shot.form:
		"line": _pipa(shot, trail, front)
		"cone": _suona(shot, trail, front)
		"ring": _ring(shot, trail, front, crowded)

func _cast(shot: Model.Shot) -> void:
	var strength := 1.0 - smoothstep(0.014, OPENING_TIME, shot.age)
	var tip: Color = PAPER if shot.on_beat else [JADE, VERMILION, RING_INK][shot.instrument]
	var direction := shot.direction
	if shot.form == "ring":
		_arc_stroke(shot.origin, 17.0, -PI * 0.20, PI * 0.80, 6.0, Color(tip, 0.77 * strength))
		return
	var wing := direction.orthogonal() * (3.0 if shot.instrument == 0 else 6.0)
	var start := shot.origin + direction * 7.0
	var finish := start + direction * (16.0 + 7.0 * (1.0 - strength))
	_stroke(start - wing, finish, 1.7, 2.7, Color(tip, 0.86 * strength))
	_stroke(start + wing, finish - direction * 3.0, 1.3, 1.9, Color(tip, 0.69 * strength))

func draw_suona_breath(strength: float) -> void:
	var finish := Vector2(43.0 + (1.0 - strength) * 5.0, 0.0)
	_stroke(Vector2(25, 0), finish, 2.6, 5.8, Color("#ba5631", strength * 0.81), false)

func _pipa(shot: Model.Shot, trail: float, front: float) -> void:
	var radius := shot.travel
	var axis := shot.direction
	var normal := axis.orthogonal()
	var origin := shot.origin
	var width := minf(shot.width * (1.27 if shot.ensemble else 1.0), radius * 0.81)
	var heel := origin + axis * maxf(radius * 0.06, radius - 223.0)
	var point := origin + axis * radius
	var ink := Color("#326452") if _light_ground else JADE
	var dry_tip := Color("#4a634e") if _light_ground else Color("#d3d2b4")
	var crest := PAPER if shot.on_beat else dry_tip
	var volume := 0.75 if shot.echo else 1.0
	_stroke(heel, point, width * 0.24, width * 0.43, Color(INK if _light_ground else JADE, trail * 0.91 * volume))
	for side: float in [-1.0, 1.0]:
		var offset := width * side * 0.82
		var edge_distance := sqrt(radius * radius - offset * offset)
		var bristle := origin + axis * edge_distance + normal * offset
		var knot := bristle.lerp(point, 0.34) - axis * minf(radius * 0.18, 18.0)
		_stroke(heel + normal * offset * 0.19, bristle, width * 0.07, width * 0.22, Color(ink, trail * 0.91 * volume))
		_stroke(knot, point, width * 0.23, width * 0.063, Color(crest, front * 0.98 * volume))
		if shot.ensemble:
			_stroke(heel + normal * offset * 0.41, bristle - axis * minf(13.0, radius * 0.20),
				width * 0.065, width * 0.12, Color(JADE, trail * 0.73))
	var tip_start := origin + axis * maxf(radius * 0.30, radius - 86.0)
	_stroke(tip_start, point, width * 0.31, width * 0.115, Color(crest, front * volume))

func _suona(shot: Model.Shot, trail: float, front: float) -> void:
	var radius := shot.travel
	var origin := shot.origin
	var facing := shot.direction.angle()
	var boost := 1.27 if shot.ensemble else 1.0
	var angle := _cone_arc_angle(radius, shot.half_angle, boost)
	var ground_tint := Color("#c7aa94") if _light_ground else Color.WHITE
	_draw_suona_wash(origin, facing, radius, shot.half_angle, boost,
		Color(ground_tint, trail * (1.0 if shot.ensemble else 0.86)))
	if shot.ensemble and radius > 14.0:
		_arc_stroke(origin, radius * 0.955, facing - angle * 0.68, angle * 1.32,
			minf(radius * 0.12, 20.0), Color(Color("#d5703e"), front * 0.31))
	if shot.on_beat and radius > 9.0:
		_arc_stroke(origin, radius * 0.962, facing - angle * 0.31, angle * 0.61,
			minf(radius * 0.10, 6.0 if shot.ensemble else 4.5), Color(PAPER, front * 0.82))

func _draw_suona_wash(origin: Vector2, facing: float, radius: float, half_angle: float, boost: float, tint: Color) -> void:
	if tint.a < 0.01:
		return
	var field := _projection.field
	var outline := PackedVector2Array()
	var uv := PackedVector2Array()
	var fully_inside := true
	for row in range(WASH_DEPTH_STEPS + 1):
		var depth := lerpf(0.015, 1.0, float(row) / WASH_DEPTH_STEPS)
		var distance := radius * depth
		var angle := _cone_arc_angle(distance, half_angle, boost)
		for column in range(WASH_SWEEP_STEPS + 1):
			var across := float(column) / WASH_SWEEP_STEPS
			var point := origin + Vector2.from_angle(facing + lerpf(-angle, angle, across)) * distance
			outline.append(point)
			uv.append(Vector2(depth, across))
			fully_inside = fully_inside and field.has_point(point)
	if fully_inside:
		var colors := PackedColorArray()
		colors.resize(outline.size())
		colors.fill(tint)
		RenderingServer.canvas_item_add_triangle_array(_canvas.get_canvas_item(), _wash_triangles,
			_projected(outline), colors, uv, PackedInt32Array(), PackedFloat32Array(), _suona_wash.get_rid())
		return
	# The same polar coordinates are sampled when the stage rim cuts across a cell.
	var texture_coords := func(point: Vector2) -> Vector2:
		var offset := point - origin
		var distance := maxf(0.001, offset.length())
		var angle := _cone_arc_angle(distance, half_angle, boost)
		return Vector2(clampf(distance / radius, 0.0, 1.0),
			clampf(0.5 + wrapf(offset.angle() - facing, -PI, PI) / (2.0 * angle), 0.0, 1.0))
	for row in range(WASH_DEPTH_STEPS):
		for column in range(WASH_SWEEP_STEPS):
			var a := row * (WASH_SWEEP_STEPS + 1) + column
			var b := a + WASH_SWEEP_STEPS + 1
			var cell := PackedVector2Array([outline[a], outline[b], outline[b + 1], outline[a + 1]])
			var cell_uv := PackedVector2Array([uv[a], uv[b], uv[b + 1], uv[a + 1]])
			_patch(cell, cell_uv, tint, texture_coords, _suona_wash)

func _ring(shot: Model.Shot, trail: float, front: float, crowded: bool) -> void:
	var radius := shot.travel
	var origin := shot.origin
	var suona := shot.instrument == 1
	var pigment := (RED_INK if _light_ground else VERMILION) if suona else (INK if _light_ground else RING_INK)
	var rim := pigment.lightened(0.23) if suona else (Color("#53816b") if _light_ground else Color("#c9ccb1"))
	var highlight := PAPER if shot.on_beat else rim
	var outer := minf(radius * 0.25, 6.5 if shot.echo else 15.5)
	var strength := 0.57 if shot.echo else 1.0
	var count := 5
	var sweep := TAU / count
	var rotation := -PI * 0.64 + radius * 0.002
	for index in range(count):
		var start := rotation + sweep * index
		var flipped := index % 2 == 1
		_arc_stroke(origin, radius, start, sweep * 1.09, outer, Color(pigment, strength * front), flipped)
		_arc_stroke(origin, radius - outer * 0.08, start + sweep * 0.13, sweep * 0.80,
			outer * 0.66, Color(highlight, strength * front * (0.98 if shot.on_beat else 0.83)), flipped)
		if shot.echo or (crowded and index % 2 == 1):
			continue
		var inset := radius - minf(radius * 0.29, 21.0 if shot.ensemble else 15.0)
		if inset > 3.0:
			_arc_stroke(origin, inset, start - sweep * 0.08, sweep * (0.73 if shot.ensemble else 0.55),
				outer * 0.62, Color(pigment.lightened(0.19), trail * (0.89 if shot.ensemble else 0.70)), not flipped)

func draw_impact(at: Vector2, heading: Vector2, life: float, age: float, hit: Dictionary, crowded: bool) -> void:
	var place := at - Vector2(0, 8)
	var side := heading.orthogonal()
	if heading.is_zero_approx():
		return
	var accent: bool = hit.first_ensemble
	var pigment: Color = hit.tint.lerp(Color("#ad5f3f") if not hit.direct else INK, 0.61 if _light_ground else 0.36)
	var light := PAPER if hit.on_beat else pigment.lerp(PAPER, 0.65)
	var crack_time := 0.145 if accent else 0.125
	if age < crack_time:
		var progress := age / crack_time
		var alpha := 1.0 - smoothstep(0.16, 1.0, progress)
		var span := (10.0 + progress * 6.0) * (1.31 if accent else 0.72 if hit.echo else 1.0)
		var first := place - side * span
		var crease := place - side * (span * 0.30) + heading * (span * 0.39)
		var notch := place - heading * (span * 0.20)
		var fold := place + side * (span * 0.38) + heading * (span * 0.38)
		var last := place + side * span
		var path := PackedVector2Array([first, crease, notch, fold, last]) if hit.direct \
			else PackedVector2Array([first.lerp(place, 0.36), fold, last.lerp(place, 0.43)])
		_canvas.draw_polyline(path, Color("#2a2720", alpha * 0.94), 4.5 if accent else 3.6, true)
		_canvas.draw_polyline(path, Color(light, alpha), 2.3 if accent else 1.55, true)
		_stroke(notch - heading * span, fold, 1.7, 3.7 if accent else 2.6, Color(pigment, alpha * 0.91), false)
	var count := 9 if accent else 4 if crowded or hit.echo else 6
	var fade := (1.0 - smoothstep(0.22, 0.96, life)) * (0.65 if crowded and not accent else 0.96)
	var fling := 1.0 - pow(1.0 - life, 2.4)
	for index in range(count):
		var ray := heading.rotated(lerpf(-0.97, 0.97, float(index) / (count - 1)))
		var distance := 5.0 + fling * (27.0 + (index % 4) * 7.0) * (1.13 if accent else 1.0)
		var chip := place + ray * distance + Vector2(0, life * life * 10.0)
		var span := (8.0 + 2.0 * float(index % 3)) * (1.15 if accent else 1.0)
		var turn := ray.rotated(life * (2.8 if index % 2 == 0 else -2.8))
		_stroke(chip - turn * span, chip, 2.0, 2.9, Color(pigment.lerp(light, 0.53 if index % 3 == 0 else 0.12), fade), false)

func _cone_arc_angle(radius: float, half_angle: float, boost: float) -> float:
	# The game's cone checks its width along the forward axis.
	var slope := tan(half_angle) * boost
	return minf(PI * 0.5, atan(slope) + asin(minf(1.0, 12.0 * boost / (radius * sqrt(1.0 + slope * slope)))))

func _stroke(start: Vector2, finish: Vector2, heel: float, tip: float, tint: Color, world := true) -> void:
	var length := start.distance_to(finish)
	if length < 0.5 or tint.a < 0.01:
		return
	var direction := (finish - start) / length
	var normal := direction.orthogonal()
	var path := PackedVector2Array([start - normal * heel, finish - normal * tip, finish + normal * tip, start + normal * heel])
	var uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	if not world:
		_canvas.draw_polygon(path, PackedColorArray([tint]), uv, _bristles)
		return
	_patch(path, uv, tint, func(point: Vector2) -> Vector2:
		var offset := point - start
		var along := clampf(offset.dot(direction) / length, 0.0, 1.0)
		var wide := lerpf(heel, tip, along)
		return Vector2(along, clampf(0.5 + offset.dot(normal) / (wide * 2.0), 0.0, 1.0)))

func _arc_stroke(origin: Vector2, radius: float, start: float, sweep: float, width: float, tint: Color, flipped := false) -> void:
	if radius < 2.0 or width < 0.5 or tint.a < 0.01:
		return
	var count := maxi(2, ceili(sweep * maxf(radius, 96.0) / 18.0))
	var path := PackedVector2Array()
	var uv := PackedVector2Array()
	for index in range(count + 1):
		var turn := float(index) / count
		path.append(origin + Vector2.from_angle(start + sweep * turn) * radius)
		uv.append(Vector2(1.0 - turn if flipped else turn, 0.0))
	for index in range(count, -1, -1):
		var turn := float(index) / count
		path.append(origin + Vector2.from_angle(start + sweep * turn) * (radius - width))
		uv.append(Vector2(1.0 - turn if flipped else turn, 1.0))
	_patch(path, uv, tint, func(point: Vector2) -> Vector2:
		var delta := point - origin
		var turn := clampf(wrapf(delta.angle() - start, -PI, PI) / sweep, 0.0, 1.0)
		return Vector2(1.0 - turn if flipped else turn, clampf((radius - delta.length()) / width, 0.0, 1.0)))

func _patch(path: PackedVector2Array, uv: PackedVector2Array, tint: Color, uv_at: Callable, texture: Texture2D = null) -> void:
	var pigment := _bristles if texture == null else texture
	var colors := PackedColorArray([tint])
	for point in path:
		if _projection.field.has_point(point):
			continue
		for clipped in Geometry2D.intersect_polygons(path, _floor):
			var projected := _projected(clipped)
			if Geometry2D.triangulate_polygon(projected).is_empty():
				continue
			var clipped_uv := PackedVector2Array()
			for vertex in clipped:
				clipped_uv.append(uv_at.call(vertex))
			_canvas.draw_polygon(projected, colors, clipped_uv, pigment)
		return
	_canvas.draw_polygon(_projected(path), colors, uv, pigment)

func _projected(path: PackedVector2Array) -> PackedVector2Array:
	var transformed := PackedVector2Array()
	for point in path:
		transformed.append(_projection.to_screen(point))
	return transformed
