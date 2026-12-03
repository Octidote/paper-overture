extends Control

const Glyph = preload("res://instrument_glyph.gd")
const INK := [Color("#243e47"), Color("#63332b"), Color("#29443a"), Color("#574d3c")]
const PIGMENT := [Color("#426772"), Color("#a04b37"), Color("#477765"), Color("#796849")]
const BRASS := Color("#dcb680")

enum Layout { UNLOCK, ROUTES, RANK, GENERAL, BRANCH }

var layout := Layout.UNLOCK
var instrument := 0
var branch := 0
var paper: Texture2D

func _draw() -> void:
	var ink: Color = INK[instrument]
	var pigment: Color = PIGMENT[instrument]
	var branch_card := layout == Layout.BRANCH
	var header := Rect2(9, 9, size.x - 18.0, 123 if branch_card else 108)
	var right := header.end.x
	var bottom := header.end.y
	_ink_band(ink).draw(get_canvas_item(), header)
	draw_line(Vector2(16, bottom - 5), Vector2(right - 8, bottom - 5), Color(BRASS, 0.45), 1.0, true)
	_cut([Vector2(right - 19, 9), Vector2(right, 9), Vector2(right, 28)], Color(BRASS, 0.67))
	if branch_card:
		Glyph.paint(self, instrument, Vector2(56, 58), 1.65)
		draw_line(Vector2(100, 28), Vector2(100, 111), Color(BRASS, 0.39), 1.0, true)
		_motif(instrument, branch, Vector2(size.x - 75, 71), 1.14, BRASS, Color("#fbdfab"))
		_band_rule(244.0, pigment)
		return
	if layout == Layout.GENERAL:
		_folded_paper(Vector2(size.x * 0.5, 52))
	else:
		Glyph.paint(self, instrument, Vector2(size.x * 0.5, 53), 1.95)
	_band_rule(178.0, pigment)
	match layout:
		Layout.ROUTES:
			var cell_width := (size.x - 49.0) * 0.5
			for index in range(2):
				var cell := Rect2(19.0 + index * (cell_width + 11.0), 190, cell_width, 114)
				draw_rect(cell, Color(pigment, 0.11))
				draw_rect(cell.grow(-1.0), Color(pigment, 0.44), false, 1.0)
				_motif(instrument, index, cell.get_center() - Vector2(0, 17), 1.04, pigment, ink)
		Layout.RANK:
			_motif(instrument, branch, Vector2(size.x * 0.5, 212), 0.96, pigment, ink)

func _ink_band(ink: Color) -> StyleBoxTexture:
	var band := StyleBoxTexture.new()
	band.texture = paper
	band.modulate_color = ink
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		band.set_texture_margin(side, 12.0)
	return band

func _band_rule(y: float, pigment: Color) -> void:
	var center := Vector2(size.x * 0.5, y)
	draw_line(Vector2(23, y), center - Vector2(7, 0), Color(pigment, 0.50), 1.0, true)
	draw_line(center + Vector2(7, 0), Vector2(size.x - 23, y), Color(pigment, 0.50), 1.0, true)
	_cut([center - Vector2(0, 3), center + Vector2(4, 0), center + Vector2(0, 3),
		center - Vector2(4, 0)], Color(pigment, 0.70))

func _folded_paper(at: Vector2) -> void:
	draw_set_transform(at, -0.17, Vector2.ONE)
	_cut([Vector2(-19, -14), Vector2(16, -14), Vector2(22, 13), Vector2(-14, 13)], Color("#96714f"))
	_cut([Vector2(-21, -10), Vector2(12, -10), Vector2(21, 16), Vector2(-14, 16)], Color("#e3c18f"))
	_cut([Vector2(12, -10), Vector2(8, 1), Vector2(16, 2)], Color("#99704b"))
	_line([Vector2(-13, -3), Vector2(4, -3)], Color("#8c674c"), 1.5)
	_line([Vector2(-8, 3), Vector2(2, 3)], Color("#8c674c"), 1.5)
	draw_set_transform(Vector2.ZERO)

func _motif(index: int, route: int, at: Vector2, magnification: float, tone: Color, edge: Color) -> void:
	draw_set_transform(at, 0.0, Vector2.ONE * magnification)
	match index:
		0:
			if route == 0:
				for x in [-20, 4, 26]:
					_flake(Vector2(x, -x * 0.22), 6.0, tone)
				_line([Vector2(-42, 11), Vector2(-13, 5), Vector2(40, -9)], edge, 2.0)
				_line([Vector2(30, -13), Vector2(40, -9), Vector2(32, -3)], edge, 1.8)
			else:
				_line([Vector2(-39, 3), Vector2(-13, -10), Vector2(10, -16), Vector2(30, -12),
					Vector2(38, -4), Vector2(34, 6), Vector2(21, 13), Vector2(-5, 14), Vector2(-28, 12)], edge, 2.2)
				_line([Vector2(-18, 6), Vector2(-28, 12), Vector2(-19, 18)], edge, 1.8)
				_flake(Vector2(-5, -1), 5.0, tone)
		1:
			if route == 0:
				for i in range(3):
					var x := -29.0 + i * 21.0
					var span := 7.0 + i * 4.0
					_cut([Vector2(x, -span), Vector2(x + 15, 0), Vector2(x, span),
						Vector2(x + 4, 0)], tone.lerp(edge, i * 0.22))
				_flake(Vector2(32, -12), 4.0, edge)
				_flake(Vector2(37, 11), 5.0, edge)
			else:
				_cut([Vector2(-10, 5), Vector2(16, -16), Vector2(38, -13), Vector2(30, 1),
					Vector2(34, 9), Vector2(14, 11)], Color(tone, 0.62))
				_line([Vector2(24, -9), Vector2(-8, 4), Vector2(-23, 12), Vector2(-39, 9)], edge, 2.3)
				_line([Vector2(-30, 5), Vector2(-39, 9), Vector2(-32, 17)], edge, 1.6)
		2:
			if route == 0:
				_flake(Vector2.ZERO, 5.0, edge)
				_clock_ring(Vector2.ZERO, 14.0, tone)
				_clock_ring(Vector2.ZERO, 31.0, edge)
			else:
				_clock_ring(Vector2(-24, 10), 11.0, Color(tone, 0.56))
				_clock_ring(Vector2(-6, 2), 15.0, tone)
				_clock_ring(Vector2(17, -7), 20.0, edge)
				_flake(Vector2(18, -7), 4.0, edge)
	draw_set_transform(Vector2.ZERO)

func _clock_ring(origin: Vector2, radius: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in range(17):
		var ray := Vector2.from_angle(TAU * i / 16.0)
		points.append(origin + ray * radius * Vector2(1.0, 0.53))
	draw_polyline(points, tint, 1.8, true)

func _flake(center: Vector2, radius: float, tint: Color) -> void:
	_cut([center + Vector2(0, -radius), center + Vector2(radius, -radius * 0.38),
		center + Vector2(radius * 0.6, radius), center + Vector2(-radius * 0.65, radius * 0.55)], tint)

func _cut(points: Array, tone: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), tone)

func _line(points: Array, tone: Color, width: float) -> void:
	draw_polyline(PackedVector2Array(points), tone, width, true)
