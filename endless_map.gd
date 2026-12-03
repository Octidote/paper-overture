extends RefCounted

const Run = preload("res://endless_run.gd")
const View = preload("res://forest_projection.gd")
const GROUND = preload("res://assets/endless-ink-ground.png")
const BUILDINGS = preload("res://assets/endless-ink-buildings.png")
const PROPS = preload("res://assets/endless-ink-props.png")
const COURT := Rect2(1303, 878, 1015, 875)
const SHOP := Rect2(70, 80, 477, 468)
const INN := Rect2(591, 88, 635, 455)
const TOWER := Rect2(76, 610, 403, 598)
const THEATRE := Rect2(542, 610, 665, 592)
const PINES := [Rect2(8, 90, 422, 458), Rect2(438, 98, 358, 448)]
const ROCKS := [Rect2(820, 245, 409, 253), Rect2(42, 810, 362, 251)]
const LANTERN := Rect2(528, 688, 179, 452)
const RAIL := Rect2(829, 796, 389, 296)
const TOWN_FRONTAGES := [
	[SHOP, Vector2(-352, -126), 252.0], [INN, Vector2(-84, -205), 294.0],
	[TOWER, Vector2(163, -203), 152.0], [SHOP, Vector2(377, -123), 214.0],
]
const TOWN_PAVING := [
	Vector2(-546, -165), Vector2(-351, -248), Vector2(-116, -268), Vector2(139, -276),
	Vector2(394, -230), Vector2(516, -172), Vector2(540, -65), Vector2(467, 30),
	Vector2(322, 107), Vector2(166, 151), Vector2(-35, 162), Vector2(-211, 163),
	Vector2(-387, 114), Vector2(-515, 21),
]
const SHOP_WALK := [
	Vector2(-510, -24), Vector2(-354, -91), Vector2(-180, -133), Vector2(122, -149),
	Vector2(418, -92), Vector2(501, -30), Vector2(474, 57), Vector2(342, 59),
	Vector2(195, 17), Vector2(25, 5), Vector2(-133, 11), Vector2(-317, 43), Vector2(-486, 83),
]
const FOREST_GROVES := [Vector2(-325, -238), Vector2(206, -257), Vector2(-293, 245), Vector2(277, 286)]
const GROVE_WASH := [
	Vector2(-282, -42), Vector2(-220, -154), Vector2(-84, -217), Vector2(61, -192),
	Vector2(229, -145), Vector2(280, -15), Vector2(226, 92), Vector2(102, 151),
	Vector2(-67, 172), Vector2(-205, 119),
]
const THEATRE_PAVING := [
	Vector2(-244, -157), Vector2(-131, -169), Vector2(84, -165), Vector2(233, -148),
	Vector2(300, -65), Vector2(325, 39), Vector2(288, 110), Vector2(213, 175),
	Vector2(101, 217), Vector2(-40, 223), Vector2(-183, 197), Vector2(-287, 132), Vector2(-323, 24),
]
const MIST := Color("#f5ebd7")
const ROAD := Color("#d9d7d1")

var canvas: Node2D
var view: View
var visible := Rect2()
var _sheets: Array[Texture2D] = []
var _roads: Array[PackedVector2Array] = []
var _props: Array[Dictionary] = []
var _lamps := PackedVector2Array()
var _wash := GradientTexture2D.new()

func _init(target: Node2D, projection: View) -> void:
	canvas = target
	view = projection
	var source := GROUND.get_image()
	var half := source.get_size() / 2
	for tile in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
		var cut := Rect2i(half * tile + Vector2i(3, 3), half - Vector2i(6, 6))
		_sheets.append(ImageTexture.create_from_image(source.get_region(cut)))
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.36, 1.0])
	ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.50), Color(1, 1, 1, 0)])
	_wash.gradient = ramp
	_wash.fill = GradientTexture2D.FILL_RADIAL
	_wash.fill_from = Vector2(0.5, 0.5)
	_wash.fill_to = Vector2(1.0, 0.5)
	_roads.append(_path([Vector2(0, 510), Run.FOREST, Vector2(1330, 992), Run.START,
		Vector2(2350, 1520), Run.THEATRE, Vector2(3600, 2070)]))
	_roads.append(_path([Vector2(2290, 0), Vector2(2220, 630), Run.START, Vector2(1580, 1870), Vector2(1220, 2600)]))
	_place_landmarks()
	_place_woodland()

func _place_landmarks() -> void:
	for front in TOWN_FRONTAGES:
		_add(BUILDINGS, front[0], Run.START + front[1], front[2])
	_add(PROPS, ROCKS[1], Run.START + Vector2(-410, -106), 113.0)
	_add(PROPS, ROCKS[0], Run.START + Vector2(443, 168), 151.0)
	_add(PROPS, PINES[1], Run.START + Vector2(434, -170), 209.0)
	_add(PROPS, RAIL, Run.START + Vector2(335, 297), 156.0)
	_add(PROPS, RAIL, Run.START + Vector2(470, 243), 156.0)
	_add(PROPS, PINES[0], Run.START + Vector2(-402, 237), 189.0)
	_add(BUILDINGS, THEATRE, Run.THEATRE + Vector2(0, -92), 390.0)
	for side: float in [-1.0, 1.0]:
		_add(PROPS, ROCKS[0], Run.THEATRE + Vector2(side * 277.0, -91), 154.0)
		_add(PROPS, RAIL, Run.THEATRE + Vector2(side * 222.0, -16), 132.0)
		_add(PROPS, LANTERN, Run.THEATRE + Vector2(side * 182.0, 24), 43.0, true)
	for at in [Run.START + Vector2(-362, -82), Run.START + Vector2(-201, -153),
			Run.START + Vector2(281, -102), Run.START + Vector2(364, 254),
			Run.FOREST + Vector2(-125, -101), Run.FOREST + Vector2(117, 101)]:
		_add(PROPS, LANTERN, at, 38.0, true)

func _place_woodland() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71831
	for y in range(131, 2600, 271):
		for x in range(125, 3600, 274):
			var at := Vector2(x, y) + Vector2(rng.randf_range(-105, 105), rng.randf_range(-105, 105))
			if COURT.grow(57.0).has_point(at) or at.distance_to(Run.THEATRE) < 325.0 or _on_road(at):
				continue
			var tree := rng.randf() < (0.78 if x < 1340 else 0.28)
			var variant := rng.randi_range(0, 1)
			var width := (240.0 if tree else 132.0) * rng.randf_range(0.62, 1.05)
			var small_rock := tree and rng.randf() < 0.40
			if Rect2(Run.FOREST - Vector2(600, 476), Vector2(1200, 952)).has_point(at):
				continue
			_add(PROPS, PINES[variant] if tree else ROCKS[variant], at, width)
			if small_rock:
				_add(PROPS, ROCKS[1], at + Vector2(width * 0.28, 19), 65.0)
	_place_forest_groves()
	for index in range(8):
		var segment := float(index) / 7.0
		var at := Vector2(84, lerpf(153.0, 2440.0, segment))
		_add(PROPS, ROCKS[index % 2], at, 132.0 + 28.0 * sin(index * 2.1))

func _place_forest_groves() -> void:
	for index in range(FOREST_GROVES.size()):
		var foot: Vector2 = Run.FOREST + FOREST_GROVES[index]
		var outward := -1 if index < 2 else 1
		var across := -1 if index % 2 == 0 else 1
		_add(PROPS, PINES[index % 2], foot + Vector2(-44 * across, 0), 252.0 - index * 9.0)
		_add(PROPS, PINES[1 - index % 2], foot + Vector2(68 * across, 32 * outward), 157.0 + index * 13.0)
		if index == 0 or index == 2:
			_add(PROPS, PINES[0], foot + Vector2(-142 * across, 72 * outward), 181.0)
		_add(PROPS, ROCKS[index % 2], foot + Vector2(73 * across, -51 * outward), 130.0 - index * 12.0)
		_add(PROPS, ROCKS[1], foot + Vector2(118 * across, -32 * outward), 53.0 + index * 5.0)

func _add(texture: Texture2D, source: Rect2, at: Vector2, width: float, lamp := false) -> void:
	var size := Vector2(width, width * source.size.y / source.size.x)
	_props.append({"foot": at, "kind": "prop", "size": size, "texture": texture, "source": source})
	if lamp:
		_lamps.append(at)

func follow(run: Run) -> void:
	view.center = run.camera_center()
	visible = run.view_rect()

func paint(time: float) -> void:
	_surface(PackedVector2Array([visible.position, Vector2(visible.end.x, visible.position.y),
		visible.end, Vector2(visible.position.x, visible.end.y)]), 0, PackedColorArray([Color("#eeeef1")]), Vector2(765, 639))
	var near := visible.grow(225.0)
	_ridges(near)
	for offset: Vector2 in FOREST_GROVES:
		var grove := Run.FOREST + offset
		if near.grow(190.0).has_point(grove):
			_patch(grove, GROVE_WASH, 3, Color("#60787068"), Vector2(740, 516), 0.56)
			_pool(grove + Vector2(5, 21), Vector2(430, 187), Color("#48615b42"))
	for road in _roads:
		for index in range(1, road.size()):
			var start := road[index - 1]
			var finish := road[index]
			if not near.has_point(start) and not near.has_point(finish):
				continue
			var before := road[maxi(0, index - 2)].direction_to(finish).orthogonal()
			var after := start.direction_to(road[mini(road.size() - 1, index + 1)]).orthogonal()
			_paint_road(start, finish, before, after)
	if near.intersects(COURT.grow(90.0)):
		_town_street()
	if near.grow(180.0).has_point(Run.FOREST):
		_forest_verges()
	if near.grow(180.0).has_point(Run.THEATRE):
		_theatre_court()
	for at in _lamps:
		if near.has_point(at):
			var pulse := 0.25 + 0.038 * sin(time * 2.8 + at.x)
			_pool(at + Vector2(9, -5), Vector2(125, 77), Color(0.96, 0.65, 0.32, pulse))
	_border()

func _town_street() -> void:
	_pool(Run.START + Vector2(0, -60), Vector2(1210, 479), Color("#836b513b"))
	_patch(Run.START, TOWN_PAVING, 2, Color("#ccc8bd"), Vector2(484, 402), 0.13)
	_patch(Run.START - Vector2(0, 133), SHOP_WALK, 2, Color("#c1b8a39a"), Vector2(315, 272), 0.18)
	for front in TOWN_FRONTAGES:
		var width: float = front[2]
		var at: Vector2 = Run.START + front[1] - Vector2(width * 0.13, 10)
		if not visible.grow(width * 0.58).has_point(at):
			continue
		_pool(at + Vector2(-7, 21), Vector2(width * 0.87, 70), Color("#62524155"))
		var unit := width * 0.20
		for index in range(3):
			var offset := (index - 1) * unit
			var settle := sin(at.x * 0.019 + index * 2.5)
			_flagstone(at + Vector2(offset, 3 + settle * 2.1), Vector2(unit + 2, 22),
				Color("#d2c9b6").darkened(0.04 * absf(settle)), settle * 4.5)
			_flagstone(at + Vector2(offset + unit * 0.12, 23 + settle * 2.6), Vector2(unit, 18),
				Color("#beb3a0").lightened(0.07 * absf(settle)), -settle * 3.4)
		_pool(at + Vector2(2, 25), Vector2(width * 1.03, 106), Color("#f5b86b60"))
	for edge: Vector2 in [Vector2(-451, 59), Vector2(-316, 104), Vector2(306, 104), Vector2(423, 76)]:
		for index in range(5):
			var at := Run.START + edge + Vector2(index * 17.5, sin(edge.x + index * 0.83) * 6 + index * 2)
			var size := Vector2(20.0 + 5.0 * sin(index * 7.2 + edge.y), 9.5)
			var tone := Color("#a99b85").lerp(Color("#b7ad97"), absf(sin(index + edge.x)))
			_flagstone(at, size, Color(tone, 0.44 + 0.19 * sin(index * 0.65)), sin(index + edge.y) * 1.7)

func _forest_verges() -> void:
	for offset: Vector2 in FOREST_GROVES:
		var outward := signf(offset.y)
		var at := Run.FOREST + offset - Vector2(0, outward * 98)
		if not visible.grow(110.0).has_point(at):
			continue
		for index in range(8):
			var loose := sin(offset.x * 0.01 + index * 2.41)
			var foot := at + Vector2(index * 25.0 - 92.0, outward * (index % 3 * 20.0 + loose * 16.0))
			if index % 3 == 0:
				_flagstone(foot, Vector2(17 + loose * 4, 9.0), Color("#8b938182"), loose * 2.5)
			else:
				for needle in range(3):
					var root := view.to_screen(foot + Vector2(needle * 2.1, sin(index + needle) * 3.0))
					var tip := root + Vector2((needle - 1) * 6 + loose * 4.0, -4.0 - needle * 2.0)
					canvas.draw_line(root, tip, Color("#596c5769"), 1.15, true)

func _theatre_court() -> void:
	var center := Run.THEATRE
	_pool(center + Vector2(13, -1), Vector2(758, 426), Color("#6b75675b"))
	_patch(center, THEATRE_PAVING, 2, Color("#c9b3a1"), Vector2(497, 365), 0.14)
	for side: float in [-1.0, 1.0]:
		var landing := center + Vector2(side * 114.0, -103)
		_flagstone(landing, Vector2(94, 27), Color("#cab9a0d0"), side * 4.2)
		_flagstone(landing + Vector2(side * 3, 20), Vector2(102, 18), Color("#b8aa93af"), side * 2.8)
		_theatre_kerb(center, side)
		_pool(center + Vector2(side * 122, -63), Vector2(294, 130), Color("#efa65b62"))
	_pool(center - Vector2(0, 70), Vector2(450, 141), Color("#f8bc744e"))

func _theatre_kerb(center: Vector2, side: float) -> void:
	for index in range(9):
		var angle := lerpf(0.46, 1.19, index / 9.0)
		var next := lerpf(0.46, 1.19, (index + 0.94) / 9.0)
		var radius := Vector2(side * 305.0, 201.0)
		var first_mark := Vector2.from_angle(angle) * radius
		var second_mark := Vector2.from_angle(next) * radius
		var a := center + first_mark
		var b := center + second_mark
		var cap := PackedVector2Array([a - first_mark.normalized() * 12.0,
			b - second_mark.normalized() * 12.0, b, a])
		var color := Color("#b7aa90b8").lerp(Color("#c1ae93b8"), absf(sin(index * 1.4 + side)))
		_surface(cap, 2, PackedColorArray([color]), Vector2(484, 402))
		canvas.draw_line(view.to_screen(a), view.to_screen(b), Color("#8d796275"), 2.2, true)

func _patch(center: Vector2, outline: Array, material: int, tint: Color, tile: Vector2, feather: float) -> void:
	var inside := PackedVector2Array()
	var edge := PackedVector2Array()
	for offset: Vector2 in outline:
		inside.append(center + offset * (1.0 - feather))
		edge.append(center + offset)
	_surface(inside, material, PackedColorArray([tint]), tile)
	var rim := PackedColorArray([tint, tint, Color(tint, 0), Color(tint, 0)])
	for index in range(outline.size()):
		var next := (index + 1) % outline.size()
		_surface(PackedVector2Array([inside[index], inside[next], edge[next], edge[index]]), material, rim, tile)

func _flagstone(at: Vector2, size: Vector2, tint: Color, slip: float) -> void:
	var half := size * 0.5
	var edge := PackedVector2Array([at + Vector2(-half.x + 4, -half.y),
		at + Vector2(half.x - 2, -half.y + slip), at + Vector2(half.x, half.y - 3),
		at + Vector2(half.x - 5, half.y), at + Vector2(-half.x, half.y - 2)])
	_surface(edge, 2, PackedColorArray([tint]), Vector2(484, 402))
	canvas.draw_line(view.to_screen(edge[3]), view.to_screen(edge[4]), Color(0.33, 0.29, 0.25, tint.a * 0.44), 1.35, true)

func props_in_view() -> Array[Dictionary]:
	var window := visible.grow(420.0)
	return _props.filter(func(prop: Dictionary) -> bool: return window.has_point(prop.foot))

func occluded_points(prop: Dictionary, subjects: PackedVector2Array) -> PackedVector2Array:
	var foot: Vector2 = prop.foot
	var size: Vector2 = prop.size
	var at := view.to_screen(foot)
	var crown := Rect2(at - Vector2(size.x * 0.47, size.y), Vector2(size.x * 0.94, size.y)).grow(7.0)
	var occluded := PackedVector2Array()
	for point in subjects:
		var sample := view.to_screen(point) - Vector2(0, 12)
		if point.y <= foot.y and crown.has_point(sample):
			occluded.append(sample)
	return occluded

func paint_prop(prop: Dictionary, subjects: PackedVector2Array) -> void:
	var foot: Vector2 = prop.foot
	var size: Vector2 = prop.size
	var at := view.to_screen(foot)
	var blocked := occluded_points(prop, subjects)
	var shade := 0.36 if blocked.is_empty() else 0.19
	_pool(foot - Vector2(0, 3), Vector2(size.x * 0.87, minf(36.0, size.y * 0.19)), Color(0.32, 0.25, 0.19, shade))
	var target := Rect2(at - Vector2(size.x * 0.5, size.y), size)
	if blocked.is_empty():
		canvas.draw_texture_rect_region(prop.texture, target, prop.source)
	else:
		_reveal_actors(prop.texture, prop.source, target, blocked)

func _reveal_actors(texture: Texture2D, source: Rect2, target: Rect2, blocked: PackedVector2Array) -> void:
	# Feather a small window onto each subject while leaving the rest of the silhouette intact.
	var columns := maxi(2, ceili(target.size.x / 23.0))
	var rows := maxi(2, ceili(target.size.y / 23.0))
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for y in range(rows + 1):
		for x in range(columns + 1):
			var progress := Vector2(float(x) / columns, float(y) / rows)
			var pixel := target.position + target.size * progress
			var distance := 47.0 * 47.0
			for point in blocked:
				distance = minf(distance, point.distance_squared_to(pixel))
			var alpha := lerpf(0.12, 1.0, smoothstep(15.0 * 15.0, 47.0 * 47.0, distance))
			points.append(pixel)
			uv.append((source.position + source.size * progress) / texture.get_size())
			colors.append(Color(1, 1, 1, alpha))
			if x < columns and y < rows:
				var i := y * (columns + 1) + x
				indices.append_array([i, i + 1, i + columns + 1, i + 1, i + columns + 2, i + columns + 1])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colors, uv,
		PackedInt32Array(), PackedFloat32Array(), texture.get_rid())

func _path(points: Array[Vector2]) -> PackedVector2Array:
	var curve := Curve2D.new()
	curve.bake_interval = 54.0
	for index in range(points.size()):
		var tangent := (points[mini(points.size() - 1, index + 1)] - points[maxi(0, index - 1)]) * 0.18
		curve.add_point(points[index], -tangent, tangent)
	return curve.get_baked_points()

func _on_road(at: Vector2) -> bool:
	for road in _roads:
		for point in road:
			if at.distance_squared_to(point) < 136.0 * 136.0:
				return true
	return false

func _paint_road(start: Vector2, finish: Vector2, before: Vector2, after: Vector2) -> void:
	var a := 79.0 + 9.0 * sin((start.x + start.y) * 0.017)
	var b := 79.0 + 9.0 * sin((finish.x + finish.y) * 0.017)
	var from := _road_tone(start.x)
	var to := _road_tone(finish.x)
	var tile := Vector2(586, 443)
	_surface(PackedVector2Array([start + before * a, finish + after * b,
		finish - after * b, start - before * a]), 1, PackedColorArray([from, to, to, from]), tile)
	for side: float in [-1.0, 1.0]:
		_surface(PackedVector2Array([start + before * a * side, finish + after * b * side,
			finish + after * (b + 43) * side, start + before * (a + 43) * side]),
			1, PackedColorArray([from, to, Color(to, 0), Color(from, 0)]), tile)

func _road_tone(x: float) -> Color:
	var tone := Color("#bac2b6").lerp(ROAD, smoothstep(1040, 1530, x))
	return Color(tone.lerp(Color("#d7c1ab"), smoothstep(2370, 2850, x)), 0.80)

func _surface(points: PackedVector2Array, material: int, colors: PackedColorArray, tile: Vector2) -> void:
	var screen := PackedVector2Array()
	var uv := PackedVector2Array()
	for point in points:
		screen.append(view.to_screen(point))
		uv.append(point / tile)
	canvas.draw_polygon(screen, colors, uv, _sheets[material])

func _pool(world: Vector2, extent: Vector2, tint: Color) -> void:
	var center := view.to_screen(world)
	canvas.draw_texture_rect(_wash, Rect2(center - extent * 0.5, extent), false, tint)

func _ridges(near: Rect2) -> void:
	if near.position.y > 410.0:
		return
	for tier in range(2):
		var base := 218.0 + tier * 124.0
		var ink := Color("#6f807f70")
		if tier == 1:
			ink = Color("#7b888174")
		for index in range(36):
			var x0 := index * 100.0
			var x1 := x0 + 100.0
			if x1 < near.position.x or x0 > near.end.x:
				continue
			var y0 := _ridge_crest(x0, tier)
			var y1 := _ridge_crest(x1, tier)
			_surface(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1), Vector2(x1, base), Vector2(x0, base)]),
				3, PackedColorArray([ink, ink, Color(ink, 0), Color(ink, 0)]), Vector2(645, 443))

func _ridge_crest(x: float, tier: int) -> float:
	var offset := x * 0.006 + tier * 2.31
	return 52.0 + tier * 112.0 + 53.0 * absf(sin(offset)) + 39.0 * absf(sin(offset * 2.21))

func _border() -> void:
	var end := Run.WORLD.end
	var bounds := [[Vector2.ZERO, Vector2(end.x, 0), Vector2.DOWN],
		[Vector2(0, end.y), end, Vector2.UP],
		[Vector2.ZERO, Vector2(0, end.y), Vector2.RIGHT],
		[Vector2(end.x, 0), end, Vector2.LEFT]]
	for edge in bounds:
		var a: Vector2 = edge[0]
		var b: Vector2 = edge[1]
		var inward: Vector2 = edge[2]
		var strip := Rect2(a, b - a + inward * 193.0).abs()
		if not visible.grow(28.0).intersects(strip):
			continue
		_surface(PackedVector2Array([a, b, b + inward * 193.0, a + inward * 193.0]), 3,
			PackedColorArray([Color(MIST, 0.97), Color(MIST, 0.97), Color(MIST, 0.0), Color(MIST, 0.0)]), Vector2(614, 478))
		var line := PackedVector2Array()
		for index in range(77):
			var offset := 16.0 + 5.0 * sin(index * 0.6) + 2.4 * sin(index * 2.3)
			line.append(view.to_screen(a.lerp(b, index / 76.0) + inward * offset))
		canvas.draw_polyline(line, Color("#6e686342"), 2.6, true)
