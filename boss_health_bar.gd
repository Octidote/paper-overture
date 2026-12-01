extends Control

const Boss = preload("res://curtain_boss.gd")
const WEAVE = preload("res://assets/boss-weave.png")
const STRIP_SIZE := Vector2(440, 16)
const ROLL_TIME := 0.20
const SEGMENT_WIDTH := STRIP_SIZE.x / Boss.MAX_HEALTH

var _remaining := Boss.MAX_HEALTH
var _roll := 1.0

func update_health(remaining: int, since_impact: float) -> void:
	var roll := minf(since_impact / ROLL_TIME, 1.0) if since_impact >= 0.0 else 1.0
	if _remaining == remaining and _roll == roll:
		return
	_remaining = remaining
	_roll = roll
	queue_redraw()

func _draw() -> void:
	_draw_ribbon(STRIP_SIZE.x, false)
	var filled := SEGMENT_WIDTH * _remaining
	var carry := 1.0 - smoothstep(0.0, 1.0, _roll)
	var edge := filled + SEGMENT_WIDTH * carry
	if filled > 0.0:
		_draw_ribbon(filled, true)
	if edge - filled >= 0.5:
		_draw_ribbon(edge, true, filled, 0.36 * carry)
	for index in range(1, Boss.MAX_HEALTH):
		var x := SEGMENT_WIDTH * index
		var center := Vector2(x, _ribbon_center(x))
		var phase_boundary := index == Boss.SLEEVE_COUNT
		var seam := Vector2(0, 4.0 if phase_boundary else 2.4)
		var tint := Color("#f5bd87a8") if x <= filled else Color("#b188768c")
		draw_line(center - seam, center + seam, tint, 1.25 if phase_boundary else 1.0, true)
	if _remaining > 0 or _roll < 1.0:
		_draw_curl(clampf(edge, 8.0, STRIP_SIZE.x - 6.0), carry if _remaining == 0 else 1.0)

func _ribbon_center(x: float) -> float:
	var u := x / STRIP_SIZE.x
	return STRIP_SIZE.y * 0.5 + 1.15 * sin(TAU * u + 0.5) + 0.55 * sin(TAU * u * 2.0 + 0.8)

func _ribbon_half_height(x: float) -> float:
	var edge_distance := minf(x, STRIP_SIZE.x - x)
	return lerpf(4.0, 6.3, smoothstep(0.0, 20.0, edge_distance))

func _draw_ribbon(end: float, filled: bool, start := 0.0, opacity := 1.0) -> void:
	var points := PackedVector2Array()
	var top_edge := PackedVector2Array()
	var uv := PackedVector2Array()
	var tone := PackedColorArray()
	var steps := maxi(3, ceili((end - start) / 18.0))
	for side in range(2):
		var upper := side == 0
		var grain := Color(1.0, 0.88, 0.79, 0.68) if upper else Color(0.74, 0.55, 0.50, 0.73)
		if not filled:
			grain = Color(0.52, 0.39, 0.43, 0.42)
		grain.a *= opacity
		for step in range(steps + 1):
			var fraction := float(step if upper else steps - step) / steps
			var x := lerpf(start, end, fraction)
			var y := _ribbon_center(x) + _ribbon_half_height(x) * (-1.0 if upper else 1.0)
			var at := Vector2(x, y)
			points.append(at)
			uv.append(Vector2(lerpf(0.04, 0.96, x / STRIP_SIZE.x), 0.42 if upper else 0.57))
			tone.append(grain)
			if upper:
				top_edge.append(at)
	var base := Color("#bb412f") if filled else Color("#482932")
	var edge := Color("#d07b548f") if filled else Color("#94665b60")
	draw_colored_polygon(points, Color(base, opacity))
	draw_polygon(points, tone, uv, WEAVE)
	draw_polyline(top_edge, Color(edge, edge.a * opacity), 0.9, true)

func _draw_curl(x: float, alpha: float) -> void:
	if alpha <= 0.0:
		return
	draw_set_transform(Vector2(x, _ribbon_center(x)))
	var fold := PackedVector2Array([Vector2(-13, -5.5), Vector2(-5, -7), Vector2(1, -7.5),
		Vector2(5, -4.5), Vector2(6, -0.5), Vector2(4, 3), Vector2(0, 5), Vector2(-7, 5.5),
		Vector2(-4, 2), Vector2(-4, -1.5), Vector2(-7, -3.5)])
	var colors := PackedColorArray()
	for point in fold:
		var tint := Color("#d36a43").lerp(Color("#86271f"), smoothstep(-7.5, 5.5, point.y))
		tint.a = alpha
		colors.append(tint)
	draw_polygon(fold, colors)
	draw_colored_polygon(PackedVector2Array([Vector2(-4, 3), Vector2(-2, -0.5), Vector2(1.5, -1.5),
		Vector2(4, 0.2), Vector2(2, 2.6), Vector2(-1, 3.5)]), Color(0.29, 0.055, 0.06, alpha))
	draw_polyline(PackedVector2Array([fold[0], fold[1], fold[2], fold[3], fold[4]]), Color(0.94, 0.56, 0.35, alpha * 0.64), 1.0, true)
	draw_set_transform(Vector2.ZERO)
