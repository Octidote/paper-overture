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
const STONE := Color("#b5b6b3")
const MIST := Color("#f5ebd7")
const ROAD := Color("#d9d7d1")

var canvas: Node2D
var view: View
var visible := Rect2()
var _sheets: Array[Texture2D] = []
var _roads: Array[PackedVector2Array] = []
var _props: Array[Dictionary] = []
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
	_add(BUILDINGS, SHOP, Run.START + Vector2(-352, -126), 252.0)
	_add(BUILDINGS, INN, Run.START + Vector2(-84, -205), 294.0)
	_add(BUILDINGS, TOWER, Run.START + Vector2(163, -203), 152.0)
	_add(BUILDINGS, SHOP, Run.START + Vector2(377, -123), 214.0)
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
			_add(PROPS, PINES[variant] if tree else ROCKS[variant], at, width)
			if tree and rng.randf() < 0.40:
				_add(PROPS, ROCKS[1], at + Vector2(width * 0.28, 19), 65.0)
	for index in range(8):
		var segment := float(index) / 7.0
		var at := Vector2(84, lerpf(153.0, 2440.0, segment))
		_add(PROPS, ROCKS[index % 2], at, 132.0 + 28.0 * sin(index * 2.1))

func _add(texture: Texture2D, source: Rect2, at: Vector2, width: float, lamp := false) -> void:
	var size := Vector2(width, width * source.size.y / source.size.x)
	_props.append({"foot": at, "kind": "prop", "size": size, "texture": texture, "source": source, "lamp": lamp})

func follow(run: Run) -> void:
	view.center = run.camera_center()
	visible = run.view_rect()

func paint() -> void:
	_surface(PackedVector2Array([visible.position, Vector2(visible.end.x, visible.position.y),
		visible.end, Vector2(visible.position.x, visible.end.y)]), 0, PackedColorArray([Color("#eeeef1")]), Vector2(765, 639))
	var near := visible.grow(225.0)
	_ridges(near)
	if near.has_point(Run.FOREST):
		_pool(Run.FOREST + Vector2(-160, -185), Vector2(1150, 800), Color("#6877732a"))
	for road in _roads:
		for index in range(1, road.size()):
			var start := road[index - 1]
			var finish := road[index]
			if not near.has_point(start) and not near.has_point(finish):
				continue
			var before := road[maxi(0, index - 2)].direction_to(finish).orthogonal()
			var after := start.direction_to(road[mini(road.size() - 1, index + 1)]).orthogonal()
			_paint_road(start, finish, before, after)
	if near.intersects(COURT):
		_paving(Run.START + Vector2(2, -17), Vector2(445, 335))
	if near.grow(175.0).has_point(Run.THEATRE):
		_paving(Run.THEATRE + Vector2(0, -35), Vector2(289, 210))
		_pool(Run.THEATRE + Vector2(0, -54), Vector2(545, 317), Color("#c6a26428"))
	_border()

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

func paint_prop(prop: Dictionary, subjects: PackedVector2Array, time: float) -> void:
	var foot: Vector2 = prop.foot
	var size: Vector2 = prop.size
	var at := view.to_screen(foot)
	var blocked := occluded_points(prop, subjects)
	var shade := 0.36 if blocked.is_empty() else 0.19
	_pool(foot - Vector2(0, 3), Vector2(size.x * 0.87, minf(36.0, size.y * 0.19)), Color(0.32, 0.25, 0.19, shade))
	if prop.lamp:
		var pulse := 0.22 + 0.035 * sin(time * 2.8 + foot.x)
		_pool(foot + Vector2(8, -10), Vector2(112, 72), Color(0.96, 0.65, 0.32, pulse))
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
	var inner := Color(ROAD, 0.76)
	var clear := Color(ROAD, 0.0)
	var tile := Vector2(586, 443)
	_surface(PackedVector2Array([start + before * a, finish + after * b,
		finish - after * b, start - before * a]), 1, PackedColorArray([inner]), tile)
	for side: float in [-1.0, 1.0]:
		_surface(PackedVector2Array([start + before * a * side, finish + after * b * side,
			finish + after * (b + 43) * side, start + before * (a + 43) * side]),
			1, PackedColorArray([inner, inner, clear, clear]), tile)

func _paving(center: Vector2, radius: Vector2) -> void:
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for index in range(29):
		var angle := index * TAU / 28.0
		var offset := Vector2.from_angle(angle) * (1.0 + 0.12 * sin(angle * 3.0) + 0.044 * sin(angle * 7.0))
		inner.append(center + offset * (radius - Vector2(31, 31)))
		outer.append(center + offset * radius)
	var shade := Color(STONE, 0.95)
	var soft := Color(STONE, 0.0)
	var stone_tile := Vector2(462, 347)
	_surface(inner.slice(0, 28), 2, PackedColorArray([shade]), stone_tile)
	for index in range(28):
		_surface(PackedVector2Array([inner[index], inner[index + 1], outer[index + 1], outer[index]]),
			2, PackedColorArray([shade, shade, soft, soft]), stone_tile)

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
