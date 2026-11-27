extends Control

var instrument := 0
var tint := Color.WHITE

func _draw() -> void:
	var center := size * 0.5
	draw_set_transform(center)
	match instrument:
		0:
			draw_set_transform(center, 0.58)
			draw_colored_polygon(PackedVector2Array([Vector2(-7, 8), Vector2(-7, 2), Vector2(-4, -2), Vector2(-2, -6), Vector2(-2, -15), Vector2(2, -15), Vector2(2, -6), Vector2(4, -2), Vector2(7, 2), Vector2(7, 8), Vector2(4, 12), Vector2(-4, 12)]), tint)
			for x in [-1.5, 1.5]:
				draw_line(Vector2(x, -13), Vector2(x, 8), Color("#214039"), 1.0, true)
		1:
			draw_set_transform(center, -0.52)
			var horn := PackedVector2Array([Vector2(-15, -2), Vector2(-4, -3), Vector2(5, -4), Vector2(14, -10), Vector2(14, 10), Vector2(5, 4), Vector2(-4, 3), Vector2(-15, 2)])
			draw_colored_polygon(horn, tint)
			draw_line(Vector2(13, -8), Vector2(13, 8), Color("#5d3b2d"), 1.4, true)
			for x in [-8, -3, 2]:
				draw_circle(Vector2(x, 0), 0.85, Color("#5d3b2d"))
		2:
			draw_line(Vector2(-13, -9), Vector2(13, -9), tint, 2.0, true)
			draw_line(Vector2(-13, -9), Vector2(-13, 11), tint, 1.4, true)
			draw_line(Vector2(13, -9), Vector2(13, 11), tint, 1.4, true)
			for x in [-8, 0, 8]:
				var depth := 7.0 if x == 0 else 5.0
				draw_line(Vector2(x, -9), Vector2(x, -4), tint, 1.0, true)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 2, -5), Vector2(x + 2, -5), Vector2(x + 4, depth), Vector2(x - 4, depth)]), tint)
	draw_set_transform(Vector2.ZERO)
