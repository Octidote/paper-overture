extends RefCounted

const Enemies = preload("res://paper_enemies.gd")
const StageProjection = preload("res://stage_projection.gd")
const CHAIN_TIME := 0.25
const SHIELD_TIME := 0.36
const LANTERN_TIME := 0.42
const INK := Color("#342928")
const GOLD := Color("#f8d590")
const CREAM := Color("#fff0cb")
const SHIELD_EDGE := Color("#173327")
const SHIELD := Color("#639072")
const SHIELD_GOLD := Color("#f9cf89")
const EMBER := Color("#f17c43")
const SHIELD_CRACK := [Vector2(4, -17), Vector2(0, -10), Vector2(3, -5),
	Vector2(-2, -1), Vector2(1, 5), Vector2(0, 12), Vector2(-3, 17), Vector2(0, 23)]
const SHIELD_LEFT := [Vector2(-20, 13), Vector2(-17, -17)]
const SHIELD_RIGHT := [Vector2(17, -17), Vector2(20, 13)]

var canvas: Node2D

func _init(target: Node2D) -> void:
	canvas = target

func chain_contact(view: StageProjection, at: Vector2, direction: Vector2, age: float, crowded: bool) -> void:
	var heading := _axis(view, at, direction)
	var pivot := view.to_screen(at) - Vector2(0, 9)
	var fade := 1.0 - smoothstep(0.06, CHAIN_TIME, age)
	var flash := 1.0 - smoothstep(0.015, 0.08, age)
	if flash > 0.0:
		var wing := heading.orthogonal()
		var split := PackedVector2Array([pivot - wing * 12.0 - heading * 3.0,
			pivot - wing * 4.0 + heading * 3.0, pivot + wing * 3.0 - heading * 4.0,
			pivot + wing * 10.0 + heading * 3.0])
		canvas.draw_polyline(split, Color(INK, flash * 0.85), 4.2, true)
		canvas.draw_polyline(split, Color(CREAM, flash), 1.7, true)
	var drift := ease(age / CHAIN_TIME, 0.48)
	var count := 3 if crowded else 6
	for index in range(count):
		var ray := heading.rotated(lerpf(-0.7, 0.7, float(index) / (count - 1)))
		var step := 18.0 + (index % 3) * 9.0
		var point := pivot + ray * (3.0 + drift * step) + Vector2(0, drift * drift * 9.0)
		_leaf(point, ray, 4.0 + (index % 3) * 1.6, age * 12.0 + index, GOLD, fade)

func shield_break(pose: Transform2D, forward: Vector2, age: float, crowded: bool) -> void:
	var life := age / SHIELD_TIME
	var fade := 1.0 - smoothstep(0.20, 1.0, life)
	var seam := 1.0 - smoothstep(0.025, 0.08, age)
	var release := ease(clampf((age - 0.04) / (SHIELD_TIME - 0.04), 0.0, 1.0), 0.56)
	_shield_piece(pose, SHIELD_CRACK + SHIELD_LEFT, -1.0, forward, release, fade, seam)
	var reversed_crack := SHIELD_CRACK.duplicate()
	reversed_crack.reverse()
	_shield_piece(pose, reversed_crack + SHIELD_RIGHT, 1.0, forward, release, fade, seam)
	if age < 0.04:
		return
	for index in range(2 if crowded else 4):
		var ray := Vector2.UP.rotated(-1.3 + index * 0.9)
		var point := pose.origin + ray * (6.0 + release * (16.0 + index * 5.0))
		_leaf(point, ray, 4.5, life * 7.0 + index, GOLD, fade * 0.85)

func _shield_piece(pose: Transform2D, outline: Array, side: float, forward: Vector2,
		release: float, fade: float, seam: float) -> void:
	var shift := Vector2(side * 32.0, -15.0 + side * 4.0) * release
	shift += forward * (release * 9.0) + Vector2(0, release * release * 24.0)
	var piece := pose * Transform2D(side * release * 0.94, Vector2.ZERO)
	piece.origin += shift
	var points := PackedVector2Array()
	for point: Vector2 in outline:
		points.append(piece * point)
	canvas.draw_colored_polygon(points, Color(SHIELD.lerp(CREAM, seam * 0.16), fade))
	var edge := points.duplicate()
	edge.append(points[0])
	canvas.draw_polyline(edge, Color(SHIELD_EDGE, fade), 3.4, true)
	var emblem := PackedVector2Array()
	for point: Vector2 in SHIELD_CRACK.slice(1, 6):
		emblem.append(piece * point)
	emblem.append(piece * Vector2(side * 9.0, 1.0))
	canvas.draw_colored_polygon(emblem, Color(SHIELD_GOLD, fade))
	canvas.draw_circle(piece * Vector2(side * 4.3, 0.5), 1.9, Color("#294938", fade), true, -1.0, true)
	canvas.draw_polyline(points.slice(0, SHIELD_CRACK.size()), Color(GOLD.lerp(CREAM, seam), fade), 1.35 + seam * 1.35, true)

func lantern_ground(view: StageProjection, at: Vector2, age: float, crowded: bool) -> void:
	var radius := minf(Enemies.LANTERN_RADIUS, age * Enemies.LANTERN_WAVE_SPEED)
	if radius < 2.0:
		return
	var fade := 1.0 - smoothstep(0.05, 0.29, age)
	if fade <= 0.0:
		return
	var sectors := 10 if crowded else 14
	var field := view.field.grow(0.5)
	for index in range(sectors):
		var angle := TAU * index / sectors
		var end_angle := TAU * (index + 1) / sectors
		var base := at + Vector2.from_angle(angle) * (radius * 0.91)
		var tip := at + Vector2.from_angle(lerpf(angle, end_angle, 0.59)) * radius
		var heel := at + Vector2.from_angle(end_angle) * (radius * 0.91)
		var back := at + Vector2.from_angle(lerpf(angle, end_angle, 0.34)) * (radius * 0.76)
		if field.has_point(tip) and field.has_point(base) and field.has_point(heel) and field.has_point(back):
			canvas.draw_colored_polygon(PackedVector2Array([view.to_screen(base), view.to_screen(tip),
				view.to_screen(heel), view.to_screen(back)]), Color(EMBER.darkened(0.35), fade * 0.48))
		_floor_edge(view, base, tip, Color(EMBER.lerp(GOLD, 0.58), fade * 0.92), 2.75)
		_floor_edge(view, tip, heel, Color(EMBER, fade * 0.65), 1.6)

func lantern_debris(view: StageProjection, at: Vector2, core: Vector2, age: float, crowded: bool) -> void:
	var flash := 1.0 - smoothstep(0.02, 0.095, age)
	if flash > 0.0:
		_leaf(core, Vector2.UP, 13.0 + age * 95.0, 0.0, GOLD, flash)
		canvas.draw_line(core - Vector2(0, 12), core + Vector2(0, 9), Color(CREAM, flash), 2.7, true)
	var life := age / LANTERN_TIME
	var fade := smoothstep(0.005, 0.05, age) * (1.0 - smoothstep(0.17, LANTERN_TIME, age))
	var count := 8 if crowded else 14
	for index in range(count):
		var angle := index * TAU / count + 0.14 * sin(index * 3.6)
		var ray := Vector2.from_angle(angle)
		var travel := minf(age * Enemies.LANTERN_WAVE_SPEED, ease(life, 0.40) * (88.0 + (index % 4) * 18.0))
		var point := at + ray * travel
		if view.field.has_point(point):
			var lift := 7.0 + sin(life * PI) * (12.0 + (index % 3) * 8.0)
			_leaf(view.to_screen(point) - Vector2(0, lift), _axis(view, point, ray),
				5.0 + (index % 3) * 2.2, age * 13.0 + index, EMBER.lerp(GOLD, (index % 3) * 0.36), fade)

func _axis(view: StageProjection, at: Vector2, direction: Vector2) -> Vector2:
	return view.to_screen(at).direction_to(view.to_screen(at + direction * 26.0))

func _floor_edge(view: StageProjection, a: Vector2, b: Vector2, tint: Color, width: float) -> void:
	var edge := StageProjection.clip_floor_segment(a, b, view.field)
	if edge.size() == 2:
		canvas.draw_line(view.to_screen(edge[0]), view.to_screen(edge[1]), tint, width, true)

func _leaf(point: Vector2, heading: Vector2, length: float, flip: float, tint: Color, fade: float) -> void:
	var spine := heading.rotated(sin(flip) * 0.72)
	var wing := spine.orthogonal() * length * (0.13 + 0.25 * absf(cos(flip)))
	var tip := point + spine * length
	var heel := point - spine * length * 0.58
	canvas.draw_colored_polygon(PackedVector2Array([tip, point + wing, heel, point - wing]), Color(tint, fade))
	canvas.draw_colored_polygon(PackedVector2Array([tip, heel, point - wing]), Color(tint.darkened(0.29), fade))
