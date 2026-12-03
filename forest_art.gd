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
const CASE_CLASP := Vector2(0, 46)

var _canvas: Node2D
var _view: ForestProjection
var _materials: Array[Texture2D] = []
var _soft_falloff: GradientTexture2D

func _init(canvas: Node2D, view: ForestProjection) -> void:
	_canvas = canvas
	_view = view
	var sheet := TERRAIN.get_image()
	var half := sheet.get_size() / 2
	for panel in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		_materials.append(ImageTexture.create_from_image(sheet.get_region(Rect2i(panel * half + Vector2i(2, 2), half - Vector2i(4, 4)))))
	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.38), Color(1, 1, 1, 0)])
	falloff.offsets = PackedFloat32Array([0.0, 0.51, 1.0])
	_soft_falloff = GradientTexture2D.new()
	_soft_falloff.gradient = falloff
	_soft_falloff.width = 96
	_soft_falloff.height = 96
	_soft_falloff.fill = GradientTexture2D.FILL_RADIAL
	_soft_falloff.fill_from = Vector2(0.5, 0.5)
	_soft_falloff.fill_to = Vector2(1, 0.5)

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
		# Leave the pavilion's opening clear of the freestanding street lights.
		var edge := floori(Rehearsal.VENUES[Rehearsal.Venue.STAGE].x - 204.0)
		var tea: Vector2 = Rehearsal.VENUES[Rehearsal.Venue.TEA]
		var inn: Vector2 = Rehearsal.VENUES[Rehearsal.Venue.INN]
		for x in range(4770, edge, 229):
			if x <= first or x >= last or absf(x - tea.x) < 70.0 or absf(x - inn.x) < 70.0:
				continue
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
	var glow_size := Vector2(136, 57)
	var view := Rect2(Vector2.ZERO, SIZE)
	for ground in town.porch_lights:
		var glow := Rect2(_view.to_screen(ground) - glow_size * 0.5, glow_size)
		if view.intersects(glow):
			_canvas.draw_texture_rect(_soft_falloff, glow, false, Color("#ffc1766a"))
	_canvas.draw_texture_rect(town.get_texture(), Rect2(Vector2.ZERO, SIZE), false)

func _town_ground(gate: Vector2, rehearsal_layout: bool) -> void:
	var north := PackedVector2Array()
	var south := PackedVector2Array()
	var outside_north := PackedVector2Array()
	var outside_south := PackedVector2Array()
	var gutter_colors := PackedColorArray()
	var paving_colors := PackedColorArray()
	for index in range(94 if rehearsal_layout else 33):
		var dx := -264.0 + index * 41.0
		var x := gate.x + dx
		var y := Rehearsal.street_y(x) if rehearsal_layout and x > gate.x else Escort.trail_y(x)
		var half := lerpf(63.0, 114.0, smoothstep(-48.0, 242.0, dx)) + 7.0 * sin(index * 1.73)
		if rehearsal_layout:
			half *= 1.0 - 0.43 * smoothstep(3200.0, 3520.0, dx)
		# The south row opens onto a wider forecourt carved out of the same street.
		var court := smoothstep(139.0, 292.0, dx) * (1.0 - smoothstep(630.0, 840.0, dx))
		var square := smoothstep(490.0, 1030.0, dx) * (1.0 - smoothstep(1360.0, 1700.0, dx))
		var last_square := smoothstep(2490.0, 2740.0, dx) * (1.0 - smoothstep(3120.0, 3470.0, dx))
		var south_y := y + half + (maxf(333.0 * court, maxf(210.0 * square, 244.0 * last_square)) if rehearsal_layout else 187.0 * court)
		north.append(_view.to_screen(Vector2(x, y - half)))
		south.append(_view.to_screen(Vector2(x, south_y)))
		outside_north.append(_view.to_screen(Vector2(x, y - half - 34.0)))
		outside_south.append(_view.to_screen(Vector2(x, south_y + 36.0 + 24.0 * court)))
		var opacity := smoothstep(-264.0, -100.0, dx)
		if rehearsal_layout:
			opacity *= 1.0 - smoothstep(3210.0, 3510.0, dx)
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
	var deck := Rect2(origin.x, origin.y - 48, end.x - origin.x, 96)
	_river(time)
	_bridge_shadow(deck)
	for fraction: float in [0.27, 0.73]:
		var at := Vector2(lerpf(deck.position.x, deck.end.x, fraction), deck.end.y)
		_bridge_pier(at, time + fraction * 2.0)
	_bridge_approach(origin, -1.0)
	_bridge_approach(end, 1.0)
	_bridge_deck(deck)

func _bridge_shadow(deck: Rect2) -> void:
	var front := deck.end.y
	var left := deck.position.x + 5.0
	var right := deck.end.x - 5.0
	_canvas.draw_texture_rect(_soft_falloff,
		Rect2(left - 26, front - 49, deck.size.x + 72, 132), false, Color("#0e2225b9"))
	_canvas.draw_polygon(PackedVector2Array([Vector2(left, front - 9), Vector2(right, front - 9),
		Vector2(right - 12, front + 64), Vector2(left + 18, front + 64)]),
		PackedColorArray([Color("#102326c9"), Color("#102326c9"), Color("#10232600"), Color("#10232600")]))

func _bridge_pier(at: Vector2, time: float) -> void:
	var foot := at + Vector2(2, 42)
	_canvas.draw_texture_rect(_soft_falloff, Rect2(foot - Vector2(46, 14), Vector2(92, 31)),
		false, Color("#0d2527a6"))
	_stone_face(at, [Vector2(-23, 4), Vector2(22, 4), Vector2(24, 36),
		Vector2(9, 44), Vector2(-19, 41), Vector2(-26, 35)], Color("#817e65"))
	_stone_face(at, [Vector2(8, 5), Vector2(22, 4), Vector2(24, 36), Vector2(9, 44), Vector2(7, 22)],
		Color("#575f50"))
	_canvas.draw_polyline(PackedVector2Array([at + Vector2(-24, 20), at + Vector2(-9, 23),
		at + Vector2(8, 22), at + Vector2(23, 18)]), Color("#383e33"), 1.7, true)
	_canvas.draw_line(at + Vector2(-8, 23), at + Vector2(-9, 41), Color("#393e35"), 1.4, true)
	_canvas.draw_line(at + Vector2(-19, 27), at + Vector2(-11, 28), Color("#a2a27f83"), 2.0, true)
	var ripple := foot + Vector2(-26, sin(time * 2.2) * 1.2)
	_canvas.draw_polyline(PackedVector2Array([ripple, ripple + Vector2(12, 4), ripple + Vector2(29, 6),
		ripple + Vector2(44, 4), ripple + Vector2(55, 0)]), Color("#b1bfa972"), 1.3, true)

func _bridge_deck(deck: Rect2) -> void:
	var left := deck.position.x
	var right := deck.end.x
	var front := deck.end.y
	# The near beam has a visible face below the walking surface.
	_canvas.draw_rect(Rect2(left - 2, front - 3, deck.size.x + 4, 18), Color("#281f18"))
	_canvas.draw_texture_rect_region(CHEST, Rect2(left, front - 1, deck.size.x, 11),
		Rect2(338, 362, 997, 43), Color("#a4866c"))
	_canvas.draw_line(Vector2(left, front + 13), Vector2(right, front + 13), Color("#151e1a"), 3.0, true)
	_canvas.draw_rect(deck.grow(2), Color("#33291f"))
	_canvas.draw_texture_rect_region(CHEST, deck, Rect2(338, 362, 997, 205), Color("#f5c99b"))
	for index in range(17):
		var x := left + (index + 1) * deck.size.x / 18.0 + sin(index * 2.21) * 2.3
		_canvas.draw_line(Vector2(x, deck.position.y), Vector2(x, front), Color("#322a206c"), 1.55, true)
		_canvas.draw_line(Vector2(x + 1.7, deck.position.y + 4), Vector2(x + 1.7, front - 4),
			Color("#c1905131"), 1.0, true)
	_bridge_rail(deck.position.x, deck.size.x, deck.position.y + 1, 15.0, Color("#9d805a"), false)
	_bridge_rail(deck.position.x, deck.size.x, front - 1, 11.0, Color("#b28d5e"), true)

func _bridge_rail(left: float, width: float, edge: float, height: float, wood: Color, near: bool) -> void:
	var top := edge - height
	_canvas.draw_line(Vector2(left, top + 1), Vector2(left + width, top + 1), Color("#3c2d21"), 4.5, true)
	_canvas.draw_line(Vector2(left, top), Vector2(left + width, top), wood, 1.7, true)
	for index in range(7):
		var at := Vector2(left + index * width / 6.0, edge)
		_canvas.draw_line(at + Vector2(0, 5 if near else 1), at - Vector2(0, height), Color("#3f3023"), 6.4, true)
		_canvas.draw_line(at - Vector2(1, 0), at - Vector2(1, height), wood, 2.1, true)
		_canvas.draw_line(at - Vector2(3.7, height), at + Vector2(3.7, -height), Color("#c39b68"), 2.0, true)

func _bank_x(y: float, side: float) -> float:
	var bridge_edge := Escort.BRIDGE_START + 24.0 if side < 0.0 else Escort.BRIDGE_END - 24.0
	var free := smoothstep(62.0, 150.0, absf(y - 6.0))
	var cove := 39.0 * sin(y * 0.0068 + side * 1.16) + 19.0 * sin(y * 0.0164 - side)
	var shelves := 10.0 * sin(y * 0.034 + side * 2.0)
	return bridge_edge + free * (cove + shelves)

func _shore_edge(side: float, offset: float) -> PackedVector2Array:
	var edge := PackedVector2Array()
	var first := floori((_view.to_world(Vector2.ZERO).y - 48.0) / 26.0)
	var last := ceili((_view.to_world(SIZE).y + 48.0) / 26.0)
	for index in range(first, last + 1):
		var y := index * 26.0
		var fringe := 1.0 + sin(y * 0.015 + side) * 0.26 + sin(y * 0.039 - side * 2.0) * 0.14
		edge.append(_view.to_screen(Vector2(_bank_x(y, side) + side * offset * fringe, y)))
	return edge

func _river(time: float) -> void:
	var drift := Vector2(0, -time * 18.0)
	var deep := Color("#829fa4")
	_ribbon(_shore_edge(-1.0, 0.0), _shore_edge(1.0, 0.0), 2, deep, deep, drift)
	for side: float in [-1.0, 1.0]:
		var gravel := _shore_edge(side, 14.0)
		var wet := _shore_edge(side, -4.0)
		_ribbon(_shore_edge(side, 86.0), gravel, 1, Color("#777e6100"), Color("#8b8d70a0"))
		_ribbon(gravel, wet, 3, Color("#89836970"), Color("#827e68a0"))
		_ribbon(wet, _shore_edge(side, -27.0), 1, Color("#787d649e"), Color("#67776100"))
		var shallows := _shore_edge(side, -33.0)
		var shallow_color := Color("#9fb8a6c2")
		_ribbon(_shore_edge(side, 27.0), shallows, 2, Color("#a2b3a400"), shallow_color, drift)
		_ribbon(shallows, _shore_edge(side, -111.0), 2, shallow_color, Color("#829fa400"), drift)
		_shore_details(side, time)
	for index in range(25):
		var y := -660.0 + fposmod(index * 93.4 + time * (18.0 + index % 4), 1320.0)
		var x := lerpf(_bank_x(y, -1), _bank_x(y, 1), 0.10 + fposmod(index * 0.217, 0.77))
		var at := _view.to_screen(Vector2(x, y))
		_canvas.draw_line(at, at + Vector2(13.0 + index % 6 * 4.0, 5), Color("#a1b6ab32"), 1.05, true)

func _shore_details(side: float, time: float) -> void:
	for index in range(12):
		var y := -636.0 + index * 112.0 + side * 31.0 + 44.0 * sin(index * 1.67 + side)
		if absf(y - 6.0) < 104.0:
			continue
		var bank := _bank_x(y, side)
		var edge := _view.to_screen(Vector2(bank + side * 9.0, y))
		if index % 3 != 1:
			var land := _view.to_screen(Vector2(bank + side * (39.0 + index % 4 * 7.0), y - 8.0))
			var size := 0.76 + 0.16 * (index % 4)
			_prop(SHRUB, land, Vector2(76, 39) * size, Color("#aeb88a"))
		for rock in range(1 + (index * 5) % 4):
			var spread := sin(index * 2.9 + rock * 0.79 + side)
			var across := side * (rock * 12.0 - 14.0 + spread * 12.0)
			var at := edge + Vector2(across, rock * 7.0 + spread * 12.0)
			var size := 0.46 + 0.68 * absf(sin(index * 1.23 + rock * 2.1 + side))
			_shore_rock(at, size, 0.50 * sin(index + rock), side * across < 0.0)
		if index % 3 == 0:
			var water := edge + Vector2(-side * 25.0, 7 + sin(time * 1.8 + index) * 1.4)
			_canvas.draw_polyline(PackedVector2Array([water + Vector2(-side * 13, -4), water,
				water + Vector2(side * 10, -2)]), Color("#a0afa159"), 1.1, true)
		if index % 2 == 0:
			_shore_reeds(edge + Vector2(side * 11, 9), side, index)

func _shore_rock(at: Vector2, size: float, tilt: float, submerged: bool) -> void:
	_canvas.draw_set_transform(at, tilt, Vector2.ONE * size)
	_paper(Color("#283b32"), [Vector2(-13, 3), Vector2(-9, -5), Vector2(2, -9),
		Vector2(12, -5), Vector2(14, 2), Vector2(5, 6), Vector2(-8, 6)])
	_paper(Color("#536859") if submerged else Color("#7b8061"), [Vector2(-11, 1), Vector2(-7, -5),
		Vector2(3, -8), Vector2(11, -4), Vector2(7, 1), Vector2(-3, 3)])
	_paper(Color("#6d8172") if submerged else Color("#9b9b71"), [Vector2(-8, -1), Vector2(-4, -5),
		Vector2(3, -7), Vector2(5, -5), Vector2(-3, -2)])
	_canvas.draw_set_transform(Vector2.ZERO)

func _shore_reeds(at: Vector2, side: float, cluster: int) -> void:
	for index in range(5):
		var base := at + Vector2(side * (index * 2.8 - 4.0), index % 3 * 2)
		var tip := base + Vector2((index - 2) * 4.6, -11.0 - (index * 7 + cluster) % 15)
		var bend := base.lerp(tip, 0.52) + Vector2(side * 1.8, 0)
		var color := Color("#979069") if index % 2 == 0 else Color("#606c4a")
		_canvas.draw_polyline(PackedVector2Array([base, bend, tip]), color, 1.35, true)

func _bridge_approach(at: Vector2, side: float) -> void:
	# The stone apron continues the footpath while the abutment drops to the creek below it.
	var threshold := at + Vector2(-side * 22, 0)
	var outer := at + Vector2(side * 31, 0)
	var front := Vector2(0, 48)
	_stone_face(threshold, [Vector2(0, 47), Vector2(side * 56, 45), Vector2(side * 55, 66),
		Vector2(side * 38, 80), Vector2(side * 15, 85), Vector2(0, 75)], Color("#5d6050"))
	_stone_face(threshold, [Vector2(0, 49), Vector2(side * 14, 53), Vector2(side * 17, 78),
		Vector2(side * 15, 85), Vector2(0, 75)], Color("#434b43"))
	_canvas.draw_polyline(PackedVector2Array([threshold + Vector2(0, 66), threshold + Vector2(side * 16, 72),
		threshold + Vector2(side * 39, 68), threshold + Vector2(side * 55, 61)]), Color("#333d34"), 1.8, true)
	_canvas.draw_line(threshold + Vector2(side * 32, 70), threshold + Vector2(side * 34, 81),
		Color("#364238"), 1.4, true)
	var apron := PackedVector2Array([outer + Vector2(side * 62, -28), outer + Vector2(side * 36, -43),
		threshold + Vector2(0, -52), threshold + Vector2(0, 52),
		outer + Vector2(side * 13, 50), outer + Vector2(side * 58, 34)])
	_paint_surface(apron, 3, PackedColorArray([Color("#a49a7500"), Color("#aaa0828a"), Color("#b7a487"),
		Color("#95866a"), Color("#9b9375db"), Color("#a69a7700")]))
	_stone_face(at, [Vector2(-side * 7, -52), Vector2(side * 42, -48), Vector2(side * 45, 49),
		Vector2(-side * 7, 54)], Color("#aba082"))
	_stone_face(at, [Vector2(-side * 9, -49), Vector2(side * 21, -46), Vector2(side * 23, 50),
		Vector2(-side * 9, 52)], Color("#c0aa86"))
	_canvas.draw_line(at + Vector2(side * 22, -46), at + Vector2(side * 23, 49), Color("#645b48"), 2.2, true)
	_canvas.draw_line(at + Vector2(side * 24, -45), at + Vector2(side * 25, 48), Color("#cbba906e"), 1.4, true)
	_canvas.draw_line(at + Vector2(side * 21, -1), at + Vector2(side * 43, 2), Color("#7169579e"), 1.5, true)
	_canvas.draw_line(at + Vector2(0, 13), at + Vector2(side * 23, 9), Color("#72644f8d"), 1.4, true)
	_canvas.draw_line(threshold + front, outer + front, Color("#aa997787"), 2.0, true)
	_shore_rock(at + Vector2(side * 46, 55), 0.89, side * 0.22, false)
	_shore_rock(at + Vector2(-side * 22, 84), 0.69, side * 0.33, true)
	_shore_reeds(at + Vector2(side * 38, 67), side, 3)

func _stone_face(at: Vector2, corners: Array[Vector2], tint: Color) -> void:
	var points := PackedVector2Array()
	for corner in corners:
		points.append(at + corner)
	_paint_material(points, 3, tint)

func _lantern(at: Vector2, time: float) -> void:
	if at.x < -75.0 or at.x > SIZE.x + 75.0:
		return
	_canvas.draw_line(at, at - Vector2(0, 59), Color("#795740"), 5.0, true)
	var light := at - Vector2(0, 53)
	for ring in range(5, 0, -1):
		_canvas.draw_circle(light, 9.0 + ring * 7.0, Color(0.98, 0.60, 0.25, 0.025), true, -1, true)
	_canvas.draw_circle(light, 8.0 + sin(time * 4.8) * 0.4, GOLD, true, -1, true)

func traveler(escort: Escort, time: float, moving: bool, recoil: Vector2, hurt: float) -> void:
	var foot: Vector2 = _view.to_screen(escort.traveler)
	var scale_factor := _view.scale_at(escort.traveler)
	var stride := sin(time * 15.4) * (1.0 - 0.8 * hurt) if moving else 0.0
	_canvas.draw_set_transform(foot, 0, Vector2(1, 0.46) * scale_factor)
	_canvas.draw_circle(Vector2.ZERO, 23.0, Color("#071711c2"), true, -1, true)
	_canvas.draw_set_transform(Vector2.ZERO)
	if time < escort.shield_until:
		_oval(foot, 36.0, Color.TRANSPARENT, Color("#9de7c6"))
	_wayfarer(foot, scale_factor, stride, 0.52 * hurt, recoil)

func rehearsal_wayfarer(world: Vector2, stride: float, playing: bool, strike: float, bow: float, facing: float) -> void:
	var foot := _view.to_screen(world)
	var scale_factor := _view.scale_at(world)
	_canvas.draw_set_transform(foot, 0, Vector2(1, 0.46) * scale_factor)
	_canvas.draw_circle(Vector2.ZERO, 23.0, Color("#071711c2"), true, -1, true)
	_canvas.draw_set_transform(Vector2.ZERO)
	if playing:
		draw_case(_canvas, foot + Vector2(-25, -10) * scale_factor, 0.105 * scale_factor)
	_wayfarer(foot, scale_factor, stride, 0.0, Vector2.ZERO, playing, strike, bow, facing)

func _wayfarer(foot: Vector2, scale_factor: float, stride: float, flash: float, recoil: Vector2,
		playing := false, strike := 0.0, bow := 0.0, facing := 1.0) -> void:
	var ink := Color("#2a2421")
	var hurt := Color("#ffb390")
	var robe := Color("#a86138").lerp(hurt, flash)
	var fold := Color("#dc9b54").lerp(hurt, flash)
	var edge := Color("#ebc389").lerp(hurt, flash)
	var orientation := Vector2(facing, 1.0) * scale_factor
	_canvas.draw_set_transform(foot, 0, orientation)
	for side: float in [-1.0, 1.0]:
		var boot := Vector2(side * (6.0 + stride * 2.9), -maxf(0, side * stride) * 2.6)
		_canvas.draw_line(Vector2(side * 4.0, -11.0), boot, Color("#373637"), 4.6, true)
		_canvas.draw_line(boot - Vector2(2, 0), boot + Vector2(3.4, 0), ink, 3.2, true)
	var hem := stride * 3.4
	_paper(ink, [Vector2(-10, -20), Vector2(8, -19), Vector2(13, -8), Vector2(6 + hem, -4),
		Vector2(-4, -7), Vector2(-14 + hem, -5), Vector2(-17, -9)])
	_paper(robe, [Vector2(-8, -19), Vector2(6, -18), Vector2(11, -9),
		Vector2(6 + hem, -6), Vector2(-4, -9), Vector2(-13 + hem, -7), Vector2(-15, -9)])
	_paper(fold, [Vector2(-7, -17), Vector2(-1, -15), Vector2(-5, -10), Vector2(-13 + hem, -8)])
	_canvas.draw_line(Vector2(-12 + hem, -8), Vector2(-4, -10), edge, 1.0, true)
	var shoulder_dip := bow * 4.0 - absf(stride) * 1.4
	var at := foot + recoil + Vector2(facing * bow * 3.0, shoulder_dip) * scale_factor
	var body := Transform2D(facing * bow * 0.19, orientation, 0.0, at)
	_canvas.draw_set_transform_matrix(body)
	_paper(ink, [Vector2(-13, -25), Vector2(-6, -29), Vector2(6, -27), Vector2(11, -23),
		Vector2(10, -14), Vector2(2, -12), Vector2(-12, -15), Vector2(-15, -20)])
	_paper(robe, [Vector2(-11, -25), Vector2(-5, -27), Vector2(5, -26), Vector2(9, -23),
		Vector2(8, -15), Vector2(-11, -16), Vector2(-13, -20)])
	_paper(fold, [Vector2(-11, -24), Vector2(-5, -27), Vector2(4, -22), Vector2(-2, -16), Vector2(-12, -18)])
	_canvas.draw_polyline(PackedVector2Array([Vector2(-5, -26), Vector2(4, -22), Vector2(-2, -16)]), edge, 1.3, true)
	_canvas.draw_line(Vector2(-10, -16), Vector2(8, -14), Color("#623d35").lerp(robe, flash), 2.5, true)
	var skin := Color("#efd0a2").lerp(hurt, flash)
	_paper(ink, [Vector2(-6, -38), Vector2(9, -37), Vector2(13, -30), Vector2(7, -24),
		Vector2(2, -23), Vector2(-6, -28)])
	_paper(skin, [Vector2(0, -35), Vector2(8, -35), Vector2(12, -30), Vector2(7, -27),
		Vector2(2, -27), Vector2(-2, -30)])
	_canvas.draw_line(Vector2(5, -32), Vector2(9, -32), ink, 1.2, true)
	_paper(ink, [Vector2(-20, -35), Vector2(-7, -45), Vector2(0, -48),
		Vector2(7, -46), Vector2(21, -37), Vector2(12, -34), Vector2(-8, -33)])
	_paper(Color("#bb8a4f").lerp(hurt, flash), [Vector2(-18, -36), Vector2(-6, -44), Vector2(0, -46),
		Vector2(6, -44), Vector2(18, -37), Vector2(10, -36), Vector2(-8, -35)])
	_paper(fold, [Vector2(-16, -36), Vector2(-1, -46), Vector2(4, -44), Vector2(-3, -36)])
	_canvas.draw_line(Vector2(-16, -36), Vector2(16, -37), edge, 1.35, true)
	if playing:
		var opening := (1.0 - strike) * 6.0
		var inner := Vector2(14 - opening, -15 - opening * 0.4)
		var outer := Vector2(17, -14)
		_rolled_sleeve(Vector2(5, -24), outer, robe, edge, skin)
		_rolled_sleeve(Vector2(-10, -22), inner, fold, edge, skin)
		_canvas.draw_line(outer - Vector2(4, 9), outer + Vector2(2, 4), Color("#663527"), 4.2, true)
		_canvas.draw_line(inner - Vector2(4 + opening * 0.5, 9), inner + Vector2(2, 4), Color("#bf8e58"), 3.0, true)
		_canvas.draw_circle(outer, 2.1, skin, true, -1, true)
		_canvas.draw_circle(inner, 2.1, skin, true, -1, true)
		_canvas.draw_set_transform(Vector2.ZERO)
		return
	var hand := Vector2(16 + stride * 1.1, -17 + stride * 1.9)
	_rolled_sleeve(Vector2(5, -24), hand, fold, edge, skin)
	var handle := body * hand
	draw_case(_canvas, handle, 0.105 * scale_factor, facing * stride * 0.17)
	_canvas.draw_circle(handle, 2.45 * scale_factor, skin, true, -1, true)

func _rolled_sleeve(shoulder: Vector2, hand: Vector2, cloth: Color, edge: Color, skin: Color) -> void:
	var normal := shoulder.direction_to(hand).orthogonal()
	var cuff := shoulder.lerp(hand, 0.76)
	_paper(cloth, [shoulder - normal * 3.1, cuff - normal * 2.6, cuff + normal * 3.1, shoulder + normal * 4.1])
	_canvas.draw_line(cuff - normal * 2.7, cuff + normal * 3.3, edge, 1.3, true)
	_canvas.draw_line(cuff, hand, skin, 3.4, true)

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

func _oval(at: Vector2, radius: float, fill: Color, rim: Color) -> void:
	_canvas.draw_set_transform(at, 0, Vector2(1, 0.78))
	_canvas.draw_circle(Vector2.ZERO, radius, fill, true, -1, true)
	_canvas.draw_arc(Vector2.ZERO, radius, 0, TAU, 32, rim, 2.0, true)
	_canvas.draw_set_transform(Vector2.ZERO)

static func draw_badger(canvas: Node2D, marked: bool, stunned: bool) -> void:
	var shape := PackedVector2Array([Vector2(-24, 10), Vector2(-21, -6), Vector2(-13, -15), Vector2(8, -16),
		Vector2(21, -7), Vector2(28, 1), Vector2(16, 11), Vector2(2, 13), Vector2(-12, 9)])
	var pigment := Color("#ed9a5f")
	canvas.draw_colored_polygon(shape, pigment.lightened(0.28) if stunned else pigment)
	shape.append(shape[0])
	canvas.draw_polyline(shape, GOLD if marked else Color("#392c2a"), 2.4, true)
	canvas.draw_polyline(PackedVector2Array([Vector2(-14, -10), Vector2(4, -7), Vector2(18, 1)]), Color("#743d31"), 4.0, true)
	canvas.draw_circle(Vector2(21, 2), 3.8, Color("#45312a"), true, -1, true)
	canvas.draw_line(Vector2(-10, -3), Vector2(-3, -1), Color("#3d2926"), 2.7, true)
	canvas.draw_line(Vector2(4, -1), Vector2(11, -4), Color("#ffdeb2"), 2.3, true)
