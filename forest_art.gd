extends RefCounted

const Escort = preload("res://escort_run.gd")
const ForestProjection = preload("res://forest_projection.gd")
const PROPS = preload("res://assets/escort-props.png")
const TERRAIN = preload("res://assets/escort-terrain.png")
const TOWN = preload("res://assets/escort-town.png")
const CHEST = preload("res://assets/chest-stage.jpg")
const SIZE := Vector2(1250, 780)
const PINE := Rect2(16, 6, 701, 486)
const SHRUB := Rect2(9, 611, 708, 354)
const GATE := Rect2(787, 2, 741, 493)
const TEAHOUSE := Rect2(55, 166, 606, 494)
const INN := Rect2(780, 29, 600, 646)
const ROOFLINE := Rect2(1480, 407, 680, 203)
const GOLD := Color("#f8ca80")
const DANGER := Color("#f08b66")
const CASE_CLASP := Vector2(0, 46)

var _canvas: Node2D
var _view: ForestProjection
var _materials: Array[Texture2D] = []

func _init(canvas: Node2D, view: ForestProjection) -> void:
	_canvas = canvas
	_view = view
	var sheet := TERRAIN.get_image()
	var half := sheet.get_size() / 2
	for panel in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		_materials.append(ImageTexture.create_from_image(sheet.get_region(Rect2i(panel * half + Vector2i(2, 2), half - Vector2i(4, 4)))))

func paint(escort: Escort, time: float) -> void:
	var first := _view.center.x - 760.0
	var last := _view.center.x + 900.0
	_paint_material(PackedVector2Array([Vector2.ZERO, Vector2(SIZE.x, 0), SIZE, Vector2(0, SIZE.y)]), 0, Color("#7f9a88"))
	_band(first, last, 97.0, Color(0.64, 0.73, 0.69, 0.27), 1)
	_band(first, last, 78.0, Color(0.68, 0.74, 0.68, 0.68), 1)
	_band(first, last, 62.0, Color("#b1b4a0"), 1)
	if last > Escort.GATE - 192.0:
		_band(maxf(first, Escort.GATE - 172.0), last, 73.0, Color("#a3ab95"), 3)
	if last > Escort.BRIDGE_START and first < Escort.BRIDGE_END:
		_bridge(time)
	_props(first, last, false)
	if absf(_view.center.x - Escort.GATE) < 900.0:
		_town(time)
		var at := _view.to_screen(Vector2(Escort.GATE + 34.0, Escort.trail_y(Escort.GATE) + 75.0))
		_prop(GATE, at, Vector2(398, 265))
	for x in [Escort.CHECKPOINT, Escort.GATE - 117.0, Escort.GATE + 375.0]:
		_lantern(_view.to_screen(Vector2(x, Escort.trail_y(x) - 78.0)), time)
	_warnings(escort, time)

func foreground() -> void:
	_props(_view.center.x - 760.0, _view.center.x + 900.0, true)

func _band(first: float, last: float, half: float, color: Color, material: int) -> void:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in range(ceili((last + 56 - first) / 56.0) + 1):
		var x := first + i * 56.0
		var y := Escort.trail_y(x)
		var edge := sin(x * 0.062) * 6.0
		top.append(_view.to_screen(Vector2(x, y - half + edge)))
		bottom.append(_view.to_screen(Vector2(x, y + half - edge)))
	bottom.reverse()
	top.append_array(bottom)
	_paint_material(top, material, color)

func _paint_material(points: PackedVector2Array, material: int, tint: Color, drift := Vector2.ZERO) -> void:
	var uv := PackedVector2Array()
	for point in points:
		uv.append((_view.to_world(point) + drift) / Vector2(720, 580))
	_canvas.draw_polygon(points, PackedColorArray([tint]), uv, _materials[material])

func _props(first: float, last: float, near: bool) -> void:
	for index in range(floori(first / 218.0), ceili(last / 218.0)):
		var x := index * 218.0 + sin(index * 1.32) * 71.0
		if (x > Escort.BRIDGE_START - 88.0 and x < Escort.BRIDGE_END + 80.0) or x > Escort.GATE - 190.0:
			continue
		var offset := (274.0 if near else -187.0) + (35.0 * sin(index * 2.37))
		var at: Vector2 = _view.to_screen(Vector2(x, Escort.trail_y(x) + offset))
		var size := 0.82 + 0.21 * sin(index * 1.91)
		if near or index % 3 == 1:
			_prop(SHRUB, at, Vector2(205, 102) * size, Color("#e4d7b5"))
		else:
			_prop(PINE, at, Vector2(315, 218) * size, Color("#c2c5a1"))
		if near and index % 3 == 0:
			var nearer := _view.to_screen(Vector2(x - 27.0, Escort.trail_y(x) + 501.0))
			_prop(PINE, nearer, Vector2(350, 247) * size, Color("#a1ae9c"))

func _prop(source: Rect2, foot: Vector2, size: Vector2, tint := Color.WHITE) -> void:
	_canvas.draw_texture_rect_region(PROPS, Rect2(foot - Vector2(size.x * 0.5, size.y), size), source, tint)

func _town(time: float) -> void:
	var gate := Vector2(Escort.GATE, Escort.trail_y(Escort.GATE))
	var lane := PackedVector2Array([Vector2(254, 56), Vector2(296, 55), Vector2(296, 150),
		Vector2(294, 260), Vector2(317, 307), Vector2(377, 322), Vector2(458, 327),
		Vector2(455, 357), Vector2(377, 354), Vector2(296, 338), Vector2(261, 291),
		Vector2(260, 233), Vector2(264, 146)])
	for index in range(lane.size()):
		lane[index] = _view.to_screen(gate + lane[index])
	_paint_material(lane, 3, Color("#8c9882"))
	var roofs := _view.to_screen(gate + Vector2(579, -219))
	_town_prop(ROOFLINE, roofs, Vector2(343, 102), Color("#b5b7a3"))
	var tea := _view.to_screen(gate + Vector2(269, -92))
	var inn := _view.to_screen(gate + Vector2(424, 311))
	_shop_landing(tea, 0.94, time)
	_shop_landing(inn, 1.08, time + 2.2)
	_town_prop(TEAHOUSE, tea, Vector2(217, 177), Color("#f0e3ca"))
	_town_prop(INN, inn, Vector2(205, 221), Color("#e8d8ba"))

func _town_prop(source: Rect2, foot: Vector2, size: Vector2, tone: Color) -> void:
	_canvas.draw_texture_rect_region(TOWN, Rect2(foot - Vector2(size.x * 0.5, size.y), size), source, tone)

func _shop_landing(foot: Vector2, size: float, time: float) -> void:
	var apron := PackedVector2Array([Vector2(-88, -20), Vector2(82, -23), Vector2(103, 17), Vector2(-77, 27)])
	for index in range(apron.size()):
		apron[index] = foot + apron[index] * size
	_paint_material(apron, 3, Color("#879479cc"))
	_canvas.draw_set_transform(foot + Vector2(4, 9), 0, Vector2.ONE * size * Vector2(1, 0.39))
	_canvas.draw_circle(Vector2.ZERO, 89.0, Color("#171c1930"), true, -1, true)
	_canvas.draw_circle(Vector2.ZERO, 74.0, Color("#171c193c"), true, -1, true)
	for ring in range(4, 0, -1):
		var light := 0.029 + 0.007 * sin(time * 3.7)
		_canvas.draw_circle(Vector2(-18, 31), 16.0 + ring * 9.0, Color(1.0, 0.59, 0.29, light), true, -1, true)
	_canvas.draw_set_transform(Vector2.ZERO)

func _bridge(time: float) -> void:
	var origin: Vector2 = _view.to_screen(Vector2(Escort.BRIDGE_START, 6.0))
	var end: Vector2 = _view.to_screen(Vector2(Escort.BRIDGE_END, 6.0))
	var width := end.x - origin.x
	var banks := PackedVector2Array()
	var other := PackedVector2Array()
	for index in range(14):
		var y := 60.0 * index
		var bend := 9.0 * sin(index * 0.78)
		banks.append(Vector2(origin.x + 23.0 + bend, y))
		other.append(Vector2(end.x - 23.0 + bend, y))
	other.reverse()
	banks.append_array(other)
	_paint_material(banks, 2, Color("#9eb8b7"), Vector2(0, -time * 24.0))
	for index in range(25):
		var x := origin.x + 35.0 + fposmod(index * 69.3, width - 84.0)
		var y := fposmod(index * 93.4 + time * (13.0 + index % 4), SIZE.y)
		_canvas.draw_line(Vector2(x, y), Vector2(x + 13.0 + index % 6 * 4.0, y + 5), Color("#91a9984f"), 1.4, true)
	var deck := Rect2(origin.x, origin.y - 48, width, 96)
	_canvas.draw_rect(deck.grow(5), Color("#1b241f"))
	_canvas.draw_texture_rect_region(CHEST, deck, Rect2(338, 362, 997, 205), Color("#ebc49b"))
	for index in range(15):
		var x := origin.x + (index + 1) * width / 16.0
		_canvas.draw_line(Vector2(x, deck.position.y), Vector2(x, deck.end.y), Color("#202821ad"), 2.1, true)
	for rail in [deck.position.y + 1, deck.end.y - 2]:
		_canvas.draw_line(Vector2(origin.x, rail), Vector2(end.x, rail), Color("#a98a5c"), 3.0, true)
		for index in range(7):
			var at := Vector2(origin.x + index * width / 6.0, rail)
			_canvas.draw_line(at, at - Vector2(0, 15), Color("#392b20"), 6.0, true)
			_canvas.draw_circle(at - Vector2(0, 15), 3.5, Color("#d8a661"), true, -1, true)

func _lantern(at: Vector2, time: float) -> void:
	if at.x < -75.0 or at.x > SIZE.x + 75.0:
		return
	_canvas.draw_line(at, at - Vector2(0, 59), Color("#795740"), 5.0, true)
	var light := at - Vector2(0, 53)
	for ring in range(5, 0, -1):
		_canvas.draw_circle(light, 9.0 + ring * 7.0, Color(0.98, 0.60, 0.25, 0.025), true, -1, true)
	_canvas.draw_circle(light, 8.0 + sin(time * 4.8) * 0.4, GOLD, true, -1, true)

func traveler(escort: Escort, time: float, moving: bool) -> void:
	var foot: Vector2 = _view.to_screen(escort.traveler)
	var scale_factor := _view.scale_at(escort.traveler)
	var stride := sin(time * 15.4) if moving else 0.0
	_canvas.draw_set_transform(foot, 0, Vector2(1, 0.46) * scale_factor)
	_canvas.draw_circle(Vector2.ZERO, 23.0, Color("#071711c2"), true, -1, true)
	_canvas.draw_set_transform(Vector2.ZERO)
	if time < escort.shield_until:
		_oval(foot, 36.0, Color.TRANSPARENT, Color("#9de7c6"))
	var flash := 0.63 if time < escort.protected_until and int(time * 21.0) % 2 == 0 else 0.0
	_wayfarer(foot, scale_factor, stride, flash)

func _wayfarer(foot: Vector2, scale_factor: float, stride: float, flash: float) -> void:
	var ink := Color("#2a2421")
	var hurt := Color("#ffb390")
	var robe := Color("#a96132").lerp(hurt, flash)
	var fold := Color("#cd8a4b").lerp(hurt, flash)
	_canvas.draw_set_transform(foot, 0, Vector2.ONE * scale_factor)
	for side in [-1.0, 1.0]:
		var boot := Vector2(side * (6.0 + stride * 2.9), -1.6 - maxf(0, side * stride) * 2.0)
		_canvas.draw_line(Vector2(side * 4.0, -11.0), boot, Color("#373637"), 4.6, true)
		_canvas.draw_line(boot - Vector2(2, 0), boot + Vector2(3.4, 0), ink, 3.2, true)
	var body := foot - Vector2(0, absf(stride) * 1.2 * scale_factor)
	_canvas.draw_set_transform(body, 0, Vector2.ONE * scale_factor)
	var hem := stride * 2.0
	_paper(ink, [Vector2(-11, -27), Vector2(6, -26), Vector2(13, -9),
		Vector2(6 + hem, -4), Vector2(-4, -7), Vector2(-14 + hem, -5), Vector2(-16, -11)])
	_paper(robe, [Vector2(-9, -26), Vector2(5, -25), Vector2(11, -10),
		Vector2(5 + hem, -6), Vector2(-4, -9), Vector2(-13 + hem, -7), Vector2(-14, -11)])
	_paper(fold, [Vector2(-9, -25), Vector2(-1, -22), Vector2(3, -17), Vector2(-3, -11), Vector2(-12, -10)])
	_canvas.draw_line(Vector2(-9, -17), Vector2(8, -14), Color("#694335"), 2.0, true)
	var skin := Color("#efd0a2").lerp(hurt, flash)
	_paper(ink, [Vector2(-5, -38), Vector2(9, -36), Vector2(10, -29), Vector2(4, -23), Vector2(-6, -28)])
	_paper(skin, [Vector2(1, -35), Vector2(9, -34), Vector2(13, -30), Vector2(8, -26), Vector2(3, -26), Vector2(-1, -30)])
	_canvas.draw_line(Vector2(6.2, -32), Vector2(9.7, -32), ink, 1.2, true)
	_paper(ink, [Vector2(-16, -34), Vector2(-5, -42), Vector2(3, -43), Vector2(19, -37), Vector2(13, -33)])
	_paper(Color("#c29254").lerp(hurt, flash), [Vector2(-13, -35), Vector2(-4, -41), Vector2(3, -42),
		Vector2(16, -37), Vector2(11, -35)])
	_canvas.draw_line(Vector2(-12, -35), Vector2(14, -36), Color("#e2bb78"), 1.2, true)
	var hand := Vector2(16, -17 + stride * 1.5)
	_canvas.draw_line(Vector2(5, -23), hand, Color("#dbc396").lerp(hurt, flash), 5.0, true)
	draw_case(_canvas, body + (hand + Vector2(0.8, 0)) * scale_factor, 0.105 * scale_factor, stride * 0.16)
	_canvas.draw_circle(body + hand * scale_factor, 2.3 * scale_factor, skin, true, -1, true)

func _paper(tone: Color, points: Array[Vector2]) -> void:
	_canvas.draw_colored_polygon(PackedVector2Array(points), tone)

static func draw_case(canvas: Node2D, handle: Vector2, size: float, swing := 0.0, opacity := 1.0) -> void:
	canvas.draw_set_transform(handle, swing, Vector2.ONE * size)
	var tint := Color(1.0, 1.0, 1.0, opacity)
	canvas.draw_polyline(PackedVector2Array([Vector2(-27, 26), Vector2(-24, 7), Vector2(-15, 0),
		Vector2(15, 0), Vector2(24, 7), Vector2(27, 26)]), Color("#241914") * tint, 7.5, true)
	canvas.draw_polyline(PackedVector2Array([Vector2(-27, 26), Vector2(-24, 7), Vector2(-15, 0),
		Vector2(15, 0), Vector2(24, 7), Vector2(27, 26)]), Color("#b17c4b") * tint, 3.1, true)
	var body := Rect2(-97, 24, 194, 78)
	canvas.draw_rect(body.grow(4), Color("#291e19") * tint)
	canvas.draw_texture_rect_region(CHEST, body, Rect2(82, 648, 1510, 120), Color("#dec3a0") * tint)
	canvas.draw_line(body.position + Vector2(0, 17), Vector2(body.end.x, 41), Color("#e5ab6a") * tint, 2.7, true)
	canvas.draw_rect(Rect2(-8, 35, 16, 19), Color("#c4965d") * tint)
	canvas.draw_circle(CASE_CLASP, 2.6, Color("#3c291e") * tint, true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)

func _warnings(escort: Escort, time: float) -> void:
	for threat in escort.threats.values():
		if threat.motion not in [Escort.Motion.WARN, Escort.Motion.ATTACK]:
			continue
		var end: Vector2 = _view.to_screen(threat.target)
		if threat.kind == Escort.Kind.CROW:
			_oval(end, 45, Color(DANGER, 0.16), DANGER)
		elif threat.kind == Escort.Kind.BADGER:
			var start: Vector2 = _view.to_screen(threat.start)
			_canvas.draw_line(start, end, Color(DANGER, 0.20), 36.0, true)
			_canvas.draw_line(start, end, DANGER, 1.6, true)
			var forward := start.direction_to(end)
			_canvas.draw_colored_polygon(PackedVector2Array([end, end - forward * 17.0 + forward.orthogonal() * 7.0,
				end - forward * 17.0 - forward.orthogonal() * 7.0]), DANGER)
		elif threat.motion == Escort.Motion.WARN:
			_oval(end, 22, Color(GOLD, 0.1), Color(GOLD, 0.6))
	if escort.knot_owner != 0:
		var knot: Vector2 = _view.to_screen(escort.knot)
		var a: Vector2 = _view.to_screen(escort.knot - Vector2(0, 74))
		var b: Vector2 = _view.to_screen(escort.knot + Vector2(0, 74))
		_canvas.draw_polyline(PackedVector2Array([a, knot + Vector2(-6, -23), knot + Vector2(5, 17), b]), Color("#172b22"), 12.0, true)
		_canvas.draw_polyline(PackedVector2Array([a, knot + Vector2(-6, -23), knot + Vector2(5, 17), b]), Color("#a3bc72"), 4.6, true)
		_canvas.draw_circle(knot, 10.0 + sin(time * 7) * 1.5, Color("#d8bf78"), false, 2.8, true)
		_canvas.draw_circle(knot, 5.5, Color("#ead69b"), true, -1, true)

func _oval(at: Vector2, radius: float, fill: Color, rim: Color) -> void:
	_canvas.draw_set_transform(at, 0, Vector2(1, 0.78))
	_canvas.draw_circle(Vector2.ZERO, radius, fill, true, -1, true)
	_canvas.draw_arc(Vector2.ZERO, radius, 0, TAU, 32, rim, 2.0, true)
	_canvas.draw_set_transform(Vector2.ZERO)

func crow_at(threat: Escort.Threat, time: float) -> Vector2:
	var height := 36.0 + sin(time * 16.0 + threat.unit.id) * 5.0
	if threat.motion == Escort.Motion.ATTACK:
		height *= clampf((threat.until - time) / 0.16, 0, 1)
	return _view.to_screen(threat.unit.position) - Vector2(0, height)

func enemy(threat: Escort.Threat, time: float) -> void:
	var foot: Vector2 = _view.to_screen(threat.unit.position)
	var eye := Color("#ffdeb2")
	_oval(foot, 16, Color("#121d1ba4"), Color.TRANSPARENT)
	var stunned: bool = threat.motion == Escort.Motion.FLEE and threat.unit.stun > 0.0
	var marked := threat.motion == Escort.Motion.WARN
	var anchor := crow_at(threat, time) if threat.kind == Escort.Kind.CROW else foot - Vector2(0, 15)
	var rise := 8.0 * sin(time * 20.0 + threat.unit.id)
	var turn := 0.18 if stunned else 0.0
	if threat.kind == Escort.Kind.BADGER and threat.motion == Escort.Motion.ATTACK:
		turn = _view.to_screen(threat.start).angle_to_point(_view.to_screen(threat.target))
	_canvas.draw_set_transform(anchor, turn, Vector2.ONE)
	var shape := PackedVector2Array()
	var pigment := Color("#d59767")
	match threat.kind:
		Escort.Kind.CROW:
			pigment = Color("#9aa6d0")
			shape = PackedVector2Array([Vector2(-29, -8 - rise), Vector2(-11, -4), Vector2(-6, -11), Vector2(4, -12),
				Vector2(13, -5), Vector2(28, -11 - rise), Vector2(21, 3), Vector2(10, 9), Vector2(0, 16), Vector2(-11, 6), Vector2(-24, 3)])
		Escort.Kind.BADGER:
			pigment = Color("#ed9a5f")
			shape = PackedVector2Array([Vector2(-24, 10), Vector2(-21, -6), Vector2(-13, -15), Vector2(8, -16),
				Vector2(21, -7), Vector2(28, 1), Vector2(16, 11), Vector2(2, 13), Vector2(-12, 9)])
		Escort.Kind.APE:
			pigment = Color("#b9ba78")
			shape = PackedVector2Array([Vector2(-21, 13), Vector2(-26, 1), Vector2(-22, -12), Vector2(-11, -10),
				Vector2(-8, -21), Vector2(8, -21), Vector2(13, -12), Vector2(22, -13), Vector2(25, 2),
				Vector2(16, 13), Vector2(7, 19), Vector2(-9, 18)])
	_canvas.draw_colored_polygon(shape, pigment.lightened(0.28) if stunned else pigment)
	shape.append(shape[0])
	_canvas.draw_polyline(shape, GOLD if marked else Color("#392c2a"), 2.4, true)
	match threat.kind:
		Escort.Kind.CROW:
			_canvas.draw_polyline(PackedVector2Array([Vector2(-23, -5 - rise), Vector2(-10, 3), Vector2(0, 7),
				Vector2(10, 3), Vector2(22, -7 - rise)]), Color("#4d5574"), 2.2, true)
			_canvas.draw_colored_polygon(PackedVector2Array([Vector2(-4, 4), Vector2(5, 4), Vector2(0, 10)]), GOLD)
		Escort.Kind.BADGER:
			_canvas.draw_polyline(PackedVector2Array([Vector2(-14, -10), Vector2(4, -7), Vector2(18, 1)]), Color("#743d31"), 4.0, true)
			_canvas.draw_circle(Vector2(21, 2), 3.8, Color("#45312a"), true, -1, true)
		Escort.Kind.APE:
			for x in [-20, 19]:
				_canvas.draw_circle(Vector2(x, -5), 4.1, Color("#758153"), false, 2.1, true)
			_canvas.draw_arc(Vector2(0, 6), 6.0, 0, PI, 14, Color("#6c6746"), 2.0, true)
	_canvas.draw_line(Vector2(-10, -3), Vector2(-3, -1), Color("#3d2926"), 2.7, true)
	_canvas.draw_line(Vector2(4, -1), Vector2(11, -4), eye, 2.3, true)
	_canvas.draw_set_transform(Vector2.ZERO)
