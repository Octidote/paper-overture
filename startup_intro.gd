extends Control

const CURTAIN := preload("res://assets/chapter-cutscene-curtain.png")
const DURATION := 1.60
const OPEN_START := 0.28
const OPEN_END := 1.05
const DARK := Color("#0b120f")

var elapsed := 0.0

func seek(seconds: float) -> void:
	elapsed = clampf(seconds, 0.0, DURATION)
	queue_redraw()

func menu_opacity() -> float:
	return smoothstep(OPEN_END, DURATION - 0.06, elapsed)

func _draw() -> void:
	if elapsed >= OPEN_END:
		return
	var veil := 1.0 - smoothstep(OPEN_START, 0.90, elapsed)
	draw_rect(Rect2(Vector2.ZERO, size), Color(DARK, veil))
	var span: Vector2 = CURTAIN.get_size() * (size.x * 1.73 / CURTAIN.get_width())
	var opening := smoothstep(OPEN_START, OPEN_END, elapsed)
	var at := Vector2(-70.0, -140.0).lerp(Vector2(-span.x, -span.y * 0.70), opening)
	var sheet := Rect2(at, span)
	draw_texture_rect(CURTAIN, sheet, false, Color("#ca9a84"))
	_draw_reflection(sheet)

func _draw_reflection(sheet: Rect2) -> void:
	var opacity := smoothstep(0.0, 0.09, elapsed) * (1.0 - smoothstep(0.18, 0.49, elapsed))
	if opacity <= 0.0:
		return
	var center := lerpf(0.12, 0.68, smoothstep(0.02, 0.54, elapsed))
	var warm := Color("#ffe3ad")
	for side: float in [-1.0, 1.0]:
		var edge := center + side * 0.12
		var uvs := PackedVector2Array([Vector2(center, 0), Vector2(edge, 0), Vector2(edge, 1), Vector2(center, 1)])
		var points := PackedVector2Array()
		for uv in uvs:
			points.append(sheet.position + uv * sheet.size)
		draw_polygon(points, PackedColorArray([Color(warm, opacity * 0.55), Color(warm, 0),
			Color(warm, 0), Color(warm, opacity * 0.55)]), uvs, CURTAIN)
