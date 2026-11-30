extends RefCounted

const Escort = preload("res://escort_run.gd")
const ForestProjection = preload("res://forest_projection.gd")
const PROPS = preload("res://assets/escort-props.png")
const TERRAIN = preload("res://assets/escort-terrain.png")
const TownStreet = preload("res://town_street.gd")
const Rehearsal = preload("res://town_rehearsal.gd")
const CHEST = preload("res://assets/chest-stage.jpg")
const SIZE := Vector2(1250, 780)
const PINE := Rect2(16, 6, 701, 486)
const SHRUB := Rect2(9, 611, 708, 354)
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

func paint(time: float, town: TownStreet) -> void:
	var first := _view.center.x - 760.0
	var last := _view.center.x + 900.0
	var rehearsal_layout := town != null and town.rehearsal_layout
	_paint_material(PackedVector2Array([Vector2.ZERO, Vector2(SIZE.x, 0), SIZE, Vector2(0, SIZE.y)]), 0, Color("#7f9a88"))
	var trail_end := minf(last, Escort.GATE + 24.0) if rehearsal_layout else last
	if trail_end > first:
		_band(first, trail_end, 97.0, Color(0.64, 0.73, 0.69, 0.27), 1)
		_band(first, trail_end, 78.0, Color(0.68, 0.74, 0.68, 0.68), 1)
		_band(first, trail_end, 62.0, Color("#b1b4a0"), 1)
	if last > Escort.BRIDGE_START - 112.0 and first < Escort.BRIDGE_END + 112.0:
		_bridge(time)
	_props(first, last, false)
	if last > Escort.GATE - 278.0:
		_town_ground(TownStreet.origin(), rehearsal_layout)
		if town != null:
			_town(town)
	for x in [Escort.CHECKPOINT, Escort.GATE - 164.0]:
		_lantern(_view.to_screen(Vector2(x, Escort.trail_y(x) - 78.0)), time)
	if rehearsal_layout:
		for x in range(4770, 7550, 229):
			if x > first and x < last:
				_lantern(_view.to_screen(Vector2(x, Rehearsal.street_y(x) - 73.0)), time)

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
	_paint_surface(points, material, PackedColorArray([tint]), drift)

func _paint_surface(points: PackedVector2Array, material: int, colors: PackedColorArray, drift := Vector2.ZERO) -> void:
	var uv := PackedVector2Array()
	var tile := Vector2(300, 255) if material == 3 else Vector2(720, 580)
	for point in points:
		uv.append((_view.to_world(point) + drift) / tile)
	_canvas.draw_polygon(points, colors, uv, _materials[material])

func _ribbon(a: PackedVector2Array, b: PackedVector2Array, material: int, from: Color, to: Color, drift := Vector2.ZERO) -> void:
	# One strip spans both edges. Colors blend across the width over the world-space texture.
	var points := a.duplicate()
	var reverse_edge := b.duplicate()
	reverse_edge.reverse()
	points.append_array(reverse_edge)
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(from)
	for index in range(a.size(), colors.size()):
		colors[index] = to
	_paint_surface(points, material, colors, drift)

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

func _town(town: TownStreet) -> void:
	for footprint in town.footprints:
		var shadow := PackedVector2Array()
		for point in footprint:
			shadow.append(_view.to_screen(point + Vector2(5, 8)))
		_canvas.draw_polygon(shadow, PackedColorArray([Color("#121a1650"), Color("#121a1640"),
			Color("#121a162c"), Color("#121a1640")]))
	_canvas.draw_texture_rect(town.get_texture(), Rect2(Vector2.ZERO, SIZE), false)

func _town_ground(gate: Vector2, rehearsal_layout: bool) -> void:
	var north := PackedVector2Array()
	var south := PackedVector2Array()
	var outside_north := PackedVector2Array()
	var outside_south := PackedVector2Array()
	var gutter_colors := PackedColorArray()
	var paving_colors := PackedColorArray()
	for index in range(85 if rehearsal_layout else 33):
		var dx := -264.0 + index * 41.0
		var x := gate.x + dx
		var y := Rehearsal.street_y(x) if rehearsal_layout and x > gate.x else Escort.trail_y(x)
		var half := lerpf(63.0, 114.0, smoothstep(-48.0, 242.0, dx)) + 7.0 * sin(index * 1.73)
		# The south row opens onto a wider forecourt carved out of the same street.
		var court := smoothstep(139.0, 292.0, dx) * (1.0 - smoothstep(630.0, 840.0, dx))
		var square := smoothstep(490.0, 1030.0, dx) * (1.0 - smoothstep(1360.0, 1700.0, dx))
		var last_square := smoothstep(2490.0, 2740.0, dx) * (1.0 - smoothstep(3090.0, 3190.0, dx))
		var south_y := y + half + (maxf(333.0 * court, maxf(210.0 * square, 244.0 * last_square)) if rehearsal_layout else 187.0 * court)
		north.append(_view.to_screen(Vector2(x, y - half)))
		south.append(_view.to_screen(Vector2(x, south_y)))
		outside_north.append(_view.to_screen(Vector2(x, y - half - 34.0)))
		outside_south.append(_view.to_screen(Vector2(x, south_y + 36.0 + 24.0 * court)))
		var opacity := smoothstep(-264.0, -100.0, dx)
		if rehearsal_layout:
			opacity *= 1.0 - smoothstep(3070.0, 3180.0, dx)
		paving_colors.append(Color(0.74, 0.79, 0.65, opacity))
		gutter_colors.append(Color(0.65, 0.73, 0.60, 0.0))
	for pair in [[outside_north, north], [outside_south, south]]:
		var inner: PackedVector2Array = pair[1].duplicate()
		inner.reverse()
		var edge: PackedVector2Array = pair[0].duplicate()
		edge.append_array(inner)
		var edge_colors := gutter_colors.duplicate()
		var reversed_colors := paving_colors.duplicate()
		reversed_colors.reverse()
		edge_colors.append_array(reversed_colors)
		_paint_surface(edge, 3, edge_colors)
	south.reverse()
	north.append_array(south)
	var reverse_paving := paving_colors.duplicate()
	reverse_paving.reverse()
	paving_colors.append_array(reverse_paving)
	_paint_surface(north, 3, paving_colors)

func _bridge(time: float) -> void:
	var origin: Vector2 = _view.to_screen(Vector2(Escort.BRIDGE_START, 6.0))
	var end: Vector2 = _view.to_screen(Vector2(Escort.BRIDGE_END, 6.0))
	var width := end.x - origin.x
	_river(time)
	_bridge_approach(origin, -1.0)
	_bridge_approach(end, 1.0)
	var deck := Rect2(origin.x, origin.y - 48, width, 96)
	var shadow := Rect2(deck.position + Vector2(0, 8), deck.size + Vector2(0, 10))
	_canvas.draw_rect(shadow, Color("#17231f70"))
	_canvas.draw_rect(deck.grow(3), Color("#302b21"))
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

func _bank_x(y: float, side: float) -> float:
	var bridge_edge := Escort.BRIDGE_START + 24.0 if side < 0.0 else Escort.BRIDGE_END - 24.0
	var bank := smoothstep(62.0, 200.0, absf(y - 6.0))
	return bridge_edge + bank * (31.0 * sin(y * 0.0081 + side * 0.75) + 15.0 * sin(y * 0.0202 - side))

func _shore_edge(side: float, offset: float) -> PackedVector2Array:
	var edge := PackedVector2Array()
	var first := floori((_view.to_world(Vector2.ZERO).y - 48.0) / 26.0)
	var last := ceili((_view.to_world(SIZE).y + 48.0) / 26.0)
	for index in range(first, last + 1):
		var y := index * 26.0
		var fringe := 1.0 + sin(y * 0.021 + side) * 0.20
		edge.append(_view.to_screen(Vector2(_bank_x(y, side) + side * offset * fringe, y)))
	return edge

func _river(time: float) -> void:
	var drift := Vector2(0, -time * 18.0)
	var deep := Color("#829fa4")
	_ribbon(_shore_edge(-1.0, 0.0), _shore_edge(1.0, 0.0), 2, deep, deep, drift)
	for side: float in [-1.0, 1.0]:
		var wet := _shore_edge(side, 11.0)
		_ribbon(_shore_edge(side, 62.0), wet, 1, Color("#7f886800"), Color("#77765cd8"))
		_ribbon(wet, _shore_edge(side, -15.0), 1, Color("#77765cd8"), Color("#555d4b00"))
		var shallows := _shore_edge(side, -18.0)
		var shallow_color := Color("#9aa9938c")
		_ribbon(_shore_edge(side, 7.0), shallows, 2, Color("#8f9e7b00"), shallow_color, drift)
		_ribbon(shallows, _shore_edge(side, -79.0), 2, shallow_color, Color("#829fa400"), drift)
		_shore_details(side)
	for index in range(25):
		var y := -660.0 + fposmod(index * 93.4 + time * (18.0 + index % 4), 1320.0)
		var x := lerpf(_bank_x(y, -1), _bank_x(y, 1), 0.10 + fposmod(index * 0.217, 0.77))
		var at := _view.to_screen(Vector2(x, y))
		_canvas.draw_line(at, at + Vector2(13.0 + index % 6 * 4.0, 5), Color("#a1b6ab46"), 1.2, true)

func _shore_details(side: float) -> void:
	for index in range(10):
		var y := -545.0 + index * 121.0 + side * 21.0 + 30.0 * sin(index * 1.67 + side)
		if absf(y - 6.0) < 94.0:
			continue
		var bank := _bank_x(y, side)
		var edge := _view.to_screen(Vector2(bank + side * 19.0, y))
		if index % 3 != 1:
			var land := _view.to_screen(Vector2(bank + side * 42.0, y - 8.0))
			_prop(SHRUB, land, Vector2(73, 36), Color("#aeb88a"))
		for rock in range(1 + (index * 5) % 3):
			var at := edge + Vector2(side * (rock * 11.0 - 9.0), rock * 8.0 - 3.0)
			var size := 0.63 + 0.43 * absf(sin(index * 1.23 + rock * 2.1 + side))
			_canvas.draw_set_transform(at, 0.25 * sin(index + rock), Vector2.ONE * size)
			_canvas.draw_colored_polygon(PackedVector2Array([Vector2(-10, 3), Vector2(-7, -5),
				Vector2(2, -8), Vector2(11, -3), Vector2(9, 4)]), Color("#384238"))
			_canvas.draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(-4, -6),
				Vector2(3, -7), Vector2(9, -3), Vector2(5, 2)]), Color("#6f755b"))
			_canvas.draw_set_transform(Vector2.ZERO)
		if index % 2 == 0:
			for reed in range(4):
				var foot := edge + Vector2(side * (5.0 + reed * 3.0), 10.0)
				var tip := foot + Vector2((reed - 1.5) * 4.0, -12.0 - (reed * 7) % 12)
				_canvas.draw_line(foot, tip, Color("#7b8053"), 1.7, true)

func _bridge_approach(at: Vector2, side: float) -> void:
	var footprint := PackedVector2Array([at + Vector2(side * 57, -38), at + Vector2(side * 36, -47),
		at + Vector2(-side * 16, -53), at + Vector2(-side * 16, 59),
		at + Vector2(side * 31, 53), at + Vector2(side * 59, 39)])
	var colors := PackedColorArray([Color("#817b6500"), Color("#9c9473b9"), Color("#afa888"),
		Color("#69674f"), Color("#928870ac"), Color("#817b6500")])
	_paint_surface(footprint, 3, colors)
	var base := at + Vector2(-side * 11, 47)
	_canvas.draw_line(base - Vector2(16, 0), base + Vector2(16, 0), Color("#b0a07c"), 4.4, true)
	_canvas.draw_line(base - Vector2(15, -5), base + Vector2(15, 5), Color("#564d3d"), 2.8, true)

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

func rehearsal_wayfarer(world: Vector2, stride: float, playing: bool, strike: float, bow: float,
		facing: float, marching: bool) -> void:
	var foot := _view.to_screen(world)
	var scale_factor := _view.scale_at(world)
	_canvas.draw_set_transform(foot, 0, Vector2(1, 0.46) * scale_factor)
	_canvas.draw_circle(Vector2.ZERO, 23.0, Color("#071711c2"), true, -1, true)
	_canvas.draw_set_transform(Vector2.ZERO)
	if playing:
		draw_case(_canvas, foot + Vector2(-25, -10) * scale_factor, 0.105 * scale_factor)
	_wayfarer(foot, scale_factor, stride, 0.0, playing, strike, bow, facing, marching)

func _wayfarer(foot: Vector2, scale_factor: float, stride: float, flash: float,
		playing := false, strike := 0.0, bow := 0.0, facing := 1.0, marching := false) -> void:
	var ink := Color("#2a2421")
	var hurt := Color("#ffb390")
	var robe := Color("#a96132").lerp(hurt, flash)
	var fold := Color("#cd8a4b").lerp(hurt, flash)
	var orientation := Vector2(facing, 1.0) * scale_factor
	_canvas.draw_set_transform(foot, 0, orientation)
	for side in [-1.0, 1.0]:
		var boot := Vector2(side * (6.0 + stride * 2.9), -1.6 - maxf(0, side * stride) * 2.0)
		_canvas.draw_line(Vector2(side * 4.0, -11.0), boot, Color("#373637"), 4.6, true)
		_canvas.draw_line(boot - Vector2(2, 0), boot + Vector2(3.4, 0), ink, 3.2, true)
	var body := foot + Vector2(facing * bow * 3.0, bow * 6.0 - absf(stride) * 1.2) * scale_factor
	_canvas.draw_set_transform(body, 0, orientation)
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
	if playing:
		var opening := (1.0 - strike) * 5.0
		_canvas.draw_line(Vector2(3, -23), Vector2(12, -17), skin, 4.0, true)
		_canvas.draw_line(Vector2(-9, -19), Vector2(7 - opening, -13), skin, 4.0, true)
		_canvas.draw_line(Vector2(10, -22), Vector2(16, -11), Color("#693628"), 4.5, true)
		_canvas.draw_line(Vector2(7 - opening, -20), Vector2(12 - opening, -11), Color("#c18b55"), 3.5, true)
		_canvas.draw_set_transform(Vector2.ZERO)
		return
	var hand := Vector2(16, -17 + stride * 1.5)
	_canvas.draw_line(Vector2(5, -23), hand, Color("#dbc396").lerp(hurt, flash), 5.0, true)
	if marching:
		var grip := Vector2(-15, -19 - 3 * strike)
		_canvas.draw_line(Vector2(-7, -21), grip, skin, 3.5, true)
		_canvas.draw_line(grip, grip + Vector2(-4, -10), Color("#895b38"), 3.5, true)
		_canvas.draw_line(grip, grip + Vector2(-2 + (1.0 - strike) * 4, -11), Color("#e2ac6e"), 1.8, true)
	draw_case(_canvas, body + (hand + Vector2(0.8, 0)) * orientation, 0.105 * scale_factor, facing * stride * 0.16)
	_canvas.draw_circle(body + hand * orientation, 2.3 * scale_factor, skin, true, -1, true)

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

func warnings(escort: Escort, time: float) -> void:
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
