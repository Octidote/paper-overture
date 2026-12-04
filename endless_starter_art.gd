extends Control

const CHEST = preload("res://assets/chest-stage.jpg")
const CURTAINS = preload("res://assets/rehearsal-curtains.png")
const INSTRUMENT_ART: Array[Texture2D] = [
	preload("res://assets/starter-pipa.png"),
	preload("res://assets/starter-suona.png"),
	preload("res://assets/starter-bells.png"),
]
const ART_BOUNDS := [Rect2(425, 143, 391, 337), Rect2(411, 158, 420, 309), Rect2(408, 172, 429, 284)]
const PREVIEW_TIME := 0.65
const DEMO_CENTER := Vector2(785, 557)
const GROUND_Y := 0.43
const BRASS := Color("#8a6746")
const GOLD := Color("#e8c47d")

var instrument_index := 1
var age := PREVIEW_TIME
var _instrument: Resource

func show_instrument(index: int, data: Resource, animate: bool) -> void:
	instrument_index = index
	_instrument = data
	age = 0.0 if animate else PREVIEW_TIME
	set_process(animate)
	queue_redraw()

func _process(delta: float) -> void:
	age = minf(PREVIEW_TIME, age + delta)
	queue_redraw()
	if age >= PREVIEW_TIME:
		set_process(false)

func _draw() -> void:
	_draw_stage()
	if _instrument == null:
		return
	var art := INSTRUMENT_ART[instrument_index]
	var bounds: Rect2 = ART_BOUNDS[instrument_index]
	var factor := minf(bounds.size.x / art.get_width(), bounds.size.y / art.get_height())
	var fitted := art.get_size() * factor
	var lift := 4.0 * (1.0 - smoothstep(0.0, 0.22, age))
	draw_texture_rect(art, Rect2(bounds.get_center() - fitted * 0.5 + Vector2(0, lift), fitted), false)
	_draw_preview()

func _draw_stage() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0b120f"))
	var frame := Rect2(45, 41, 1160, 698)
	draw_texture_rect_region(CHEST, frame, Rect2(183, 46, 1310, 151), Color("#a5b2a5"))
	draw_rect(frame, Color("#0715105e"))
	draw_rect(Rect2(49, 67, 1152, 620), Color("#81734b70"), false, 1.0)
	_draw_drapes()
	draw_texture_rect_region(CHEST, Rect2(45, 41, 1160, 28), Rect2(139, 0, 1396, 39), Color("#d0b293"))
	draw_texture_rect_region(CHEST, Rect2(45, 694, 1160, 45), Rect2(112, 646, 1444, 111), Color("#d0b293"))
	draw_rect(frame, Color("#664b34"), false, 2.0)
	for x in [49.0, 1201.0]:
		draw_line(Vector2(x, 68), Vector2(x, 693), Color("#5a442f"), 4.5, true)
		draw_line(Vector2(x, 68), Vector2(x, 693), Color("#a2754d"), 1.0, true)
		for y in [64.0, 698.0]:
			_corner(Vector2(x, y))
	draw_line(Vector2(383, 146), Vector2(383, 641), Color("#926d495e"), 1.5, true)
	if _instrument != null:
		draw_line(Vector2(868, 210), Vector2(1127, 210), Color("#73735675"), 1.0, true)
		paint_preview_surface(self, Rect2(426, 493, 719, 126))

static func paint_preview_surface(canvas: CanvasItem, area: Rect2) -> void:
	canvas.draw_texture_rect_region(CHEST, area, Rect2(310, 260, 1090, 319), Color("#65736b"))
	canvas.draw_rect(area, Color("#07151076"))
	for y in [area.position.y, area.end.y]:
		canvas.draw_line(Vector2(area.position.x + 1.0, y), Vector2(area.end.x - 2.0, y),
			Color("#ab83555f"), 1.0, true)

func _draw_drapes() -> void:
	var texture_size := CURTAINS.get_size()
	var tone := Color("#b6a199c3")
	draw_texture_rect_region(CURTAINS, Rect2(52, 56, 1146, 142), Rect2(0, 0, texture_size.x, 285), tone)
	draw_polygon(PackedVector2Array([Vector2(52, 198), Vector2(1198, 198), Vector2(1198, 252), Vector2(52, 252)]),
		PackedColorArray([tone, tone, Color(tone, 0.0), Color(tone, 0.0)]),
		PackedVector2Array([Vector2(0, 285.0 / texture_size.y), Vector2(1, 285.0 / texture_size.y),
			Vector2(1, 398.0 / texture_size.y), Vector2(0, 398.0 / texture_size.y)]), CURTAINS)

func _corner(at: Vector2) -> void:
	draw_rect(Rect2(at - Vector2(3, 12), Vector2(6, 24)), BRASS)
	draw_circle(at, 2.3, GOLD.darkened(0.16), true, -1.0, true)

func _draw_preview() -> void:
	var reach: float = _instrument.reach * 0.96
	var color: Color = _instrument.tint
	var progress := clampf(age / 0.45, 0.0, 1.0)
	var settle := smoothstep(0.43, PREVIEW_TIME, age)
	var lane := DEMO_CENTER - Vector2(reach * 0.5, 0)
	match _instrument.form:
		"line":
			_draw_straight(lane, reach, color, progress)
			_draw_source(lane, color)
			for fraction in [0.46, 0.75]:
				var hit := _impact_progress(progress, fraction, settle)
				var target := lane + Vector2(reach * fraction + hit * 22.0, 0)
				_draw_target(target, color, hit)
		"cone":
			_draw_fan(lane, reach, color, progress)
			_draw_source(lane, color)
			for offset: Vector2 in [Vector2(0.53, -0.22), Vector2(0.67, 0.0), Vector2(0.58, 0.24)]:
				var hit := _impact_progress(progress, offset.x, settle)
				var at := lane + Vector2(reach * offset.x + hit * 27.0, reach * offset.y * GROUND_Y + signf(offset.y) * hit * 8.0)
				_draw_target(at, color, hit)
		"ring":
			_draw_around(reach, color, progress)
			_draw_source(DEMO_CENTER, color)
			for direction: float in [-0.42, 1.26, 3.36]:
				var hit := _impact_progress(progress, 0.63, settle)
				var point := Vector2.from_angle(direction) * (reach * 0.63 + hit * 24.0)
				_draw_target(DEMO_CENTER + Vector2(point.x, point.y * GROUND_Y), color, hit)

func _impact_progress(progress: float, hit_at: float, settle: float) -> float:
	return smoothstep(hit_at, minf(1.0, hit_at + 0.25), progress) * (1.0 - settle)

func _draw_straight(origin: Vector2, reach: float, color: Color, progress: float) -> void:
	var start := origin + Vector2(6, 0)
	var end := origin + Vector2(reach, 0)
	draw_colored_polygon(PackedVector2Array([start - Vector2(0, 9), end - Vector2(0, 9),
		end + Vector2(0, 9), start + Vector2(0, 9)]), Color(color, 0.14))
	for y in [-9.0, 9.0]:
		draw_dashed_line(start + Vector2(0, y), end + Vector2(0, y), Color(color, 0.64), 1.3, 9.0, true, true)
	var distance := reach * progress
	for edge: float in [-1.0, 1.0]:
		var points := PackedVector2Array()
		for sample in range(15):
			var fraction := sample / 14.0
			var pleat := sin(fraction * TAU * 2.0) * 4.0 + sin(fraction * PI) * 4.0 * edge
			points.append(start + Vector2((distance - 6.0) * fraction, pleat))
		if distance > 7.0:
			draw_polyline(points, Color(color, 0.7), 1.7, true)

func _draw_fan(origin: Vector2, reach: float, color: Color, progress: float) -> void:
	var angle: float = _instrument.angle
	var sector := PackedVector2Array([origin])
	for index in range(21):
		sector.append(_on_ground(origin, reach, lerpf(-angle, angle, index / 20.0)))
	draw_colored_polygon(sector, Color(color, 0.15))
	for edge in [-angle, angle]:
		draw_line(origin, _on_ground(origin, reach, edge), Color(color, 0.75), 1.8, true)
	for pleat in range(9):
		var a := lerpf(-angle, angle, pleat / 8.0)
		draw_line(_on_ground(origin, 18.0, a), _on_ground(origin, reach * progress, a), Color(color, 0.33), 1.3, true)
	_arc(origin, reach, -angle, angle, Color(color, 0.72), 1.7)
	_arc(origin, reach * progress, -angle, angle, color, 2.6)

func _draw_around(reach: float, color: Color, progress: float) -> void:
	_arc(DEMO_CENTER, reach, 0.0, TAU, Color(color, 0.73), 1.9)
	_arc(DEMO_CENTER, reach * progress, 0.0, TAU, color, 2.8)
	_arc(DEMO_CENTER, reach * progress * 0.76, 0.0, TAU, Color(color, 0.55), 1.7)
	for sector in range(14):
		var a := TAU * sector / 14.0
		draw_line(_on_ground(DEMO_CENTER, reach - 8.0, a), _on_ground(DEMO_CENTER, reach + 2.0, a), Color(color, 0.64), 1.4, true)

func _arc(origin: Vector2, radius: float, first: float, last: float, color: Color, width: float) -> void:
	if radius < 2.0:
		return
	var outline := PackedVector2Array()
	for index in range(45):
		outline.append(_on_ground(origin, radius, lerpf(first, last, index / 44.0)))
	draw_polyline(outline, color, width, true)

func _on_ground(origin: Vector2, radius: float, angle: float) -> Vector2:
	var point := Vector2.from_angle(angle) * radius
	return origin + Vector2(point.x, point.y * GROUND_Y)

func _draw_source(at: Vector2, tint: Color) -> void:
	draw_circle(at, 11, Color("#142018"), true, -1.0, true)
	draw_circle(at, 8, Color(tint, 0.75), false, 1.6, true)
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -5), at + Vector2(5, 0),
		at + Vector2(0, 5), at + Vector2(-5, 0)]), GOLD)

func _draw_target(at: Vector2, tint: Color, hit: float) -> void:
	var mask := PackedVector2Array()
	for point: Vector2 in [Vector2(-10, -5), Vector2(-8, -13), Vector2(-3, -8), Vector2(3, -8),
			Vector2(8, -13), Vector2(10, -5), Vector2(8, 6), Vector2(0, 9), Vector2(-8, 6)]:
		mask.append(at + point.rotated(hit * 0.45))
	draw_colored_polygon(mask, Color("#bc694b").lerp(tint, hit * 0.62))
	mask.append(mask[0])
	draw_polyline(mask, Color("#e6bb83"), 1.3, true)
	for side in [-1.0, 1.0]:
		draw_line(at + Vector2(side * 5.3, -3.0), at + Vector2(side * 2.1, -1.0), Color("#3e271f"), 1.7, true)
