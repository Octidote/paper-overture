extends RefCounted

const Run = preload("res://endless_run.gd")
const View = preload("res://forest_projection.gd")
const Town = preload("res://town_street.gd")
const Theatre = preload("res://rehearsal_art.gd")
const TERRAIN = preload("res://assets/escort-terrain.png")
const PROPS = preload("res://assets/escort-props.png")
const PINE := Rect2(16, 6, 701, 486)
const SHRUB := Rect2(9, 611, 708, 354)
const INK := Color("#19291f")
const GOLD := Color("#ebbf73")
const COURT := Rect2(1340, 890, 945, 825)

var canvas: Node2D
var view: View
var town: Town
var theatre: Theatre
var visible := Rect2()
var _sheets: Array[Texture2D] = []
var _roads: Array[PackedVector2Array] = []
var _props: Array[Dictionary] = []
var _glow := GradientTexture2D.new()

func _init(target: Node2D, projection: View, font: Font, town_scene: Town) -> void:
	canvas = target
	view = projection
	town = town_scene
	theatre = Theatre.new(canvas, view, font)
	var source := TERRAIN.get_image()
	var half := source.get_size() / 2
	for tile in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE]:
		var cut := Rect2i(half * tile + Vector2i(2, 2), half - Vector2i(4, 4))
		_sheets.append(ImageTexture.create_from_image(source.get_region(cut)))
	_roads.append(_path([Vector2(0, 510), Run.FOREST, Vector2(1330, 992), Run.START,
		Vector2(2350, 1520), Run.THEATRE, Vector2(3600, 2070)]))
	_roads.append(_path([Vector2(2290, 0), Vector2(2220, 630), Run.START, Vector2(1580, 1870), Vector2(1220, 2600)]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 71831
	for y in range(135, 2600, 235):
		for x in range(130, 3600, 246):
			var at := Vector2(x, y) + Vector2(rng.randf_range(-86, 86), rng.randf_range(-82, 82))
			if COURT.grow(52.0).has_point(at) or at.distance_to(Run.THEATRE) < 322.0 or _on_road(at):
				continue
			var tree := x < 1250 or rng.randf() < 0.48
			var size := (Vector2(250, 179) if tree else Vector2(144, 72)) * rng.randf_range(0.76, 1.13)
			_props.append({"foot": at, "kind": "prop", "size": size, "source": PINE if tree else SHRUB})
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	_glow.gradient = ramp
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)

func follow(run: Run) -> void:
	view.center = run.camera_center()
	visible = run.view_rect()
	if visible.intersects(COURT.grow(225.0)):
		town.follow(view)

func paint(run: Run) -> void:
	_surface(PackedVector2Array([visible.position, Vector2(visible.end.x, visible.position.y),
		visible.end, Vector2(visible.position.x, visible.end.y)]), 0, Color("#9fa693"), Vector2(660, 547))
	for road in _roads:
		for index in range(1, road.size()):
			var start := road[index - 1]
			var finish := road[index]
			if not visible.grow(125).has_point(start) and not visible.grow(125).has_point(finish):
				continue
			var before := road[maxi(0, index - 2)].direction_to(finish).orthogonal()
			var after := start.direction_to(road[mini(road.size() - 1, index + 1)]).orthogonal()
			_strip(start, finish, before, after, 99.0, Color("#787f6c59"))
			_strip(start, finish, before, after, 76.0, Color("#a3ad94bc"))
	if visible.intersects(COURT.grow(225.0)):
		_paving(Run.START, Vector2(454, 385), Color("#9b9b78bb"))
		_paving(Run.START, Vector2(423, 355), Color("#a7a58a"))
		canvas.draw_texture_rect(town.get_texture(), Rect2(Vector2.ZERO, Run.VIEW_SIZE), false)
		for x: float in [-350.0, -170.0, 170.0, 350.0]:
			_lamp(Run.START + Vector2(x, -132.0), run.time)
	if visible.grow(320.0).has_point(Run.THEATRE):
		_paving(Run.THEATRE, Vector2(278, 213), Color("#9d9475b9"))
		theatre.paint_stage(view.to_screen(Run.THEATRE), 8, run.time, 0.38, "野外戏台")
	if visible.grow(140.0).has_point(Run.FOREST):
		for offset in [Vector2(-125, -62), Vector2(121, 66)]:
			_lamp(Run.FOREST + offset, run.time)
	_border()

func props_in_view() -> Array[Dictionary]:
	var window := visible.grow(235.0)
	return _props.filter(func(prop: Dictionary) -> bool: return window.has_point(prop.foot))

func paint_prop(prop: Dictionary, player: Vector2) -> void:
	var foot := view.to_screen(prop.foot)
	var visual: Vector2 = prop.size
	var area := Rect2(foot - Vector2(visual.x / 2.0, visual.y), visual)
	var tint := Color("#ded0aa")
	if prop.foot.y >= player.y and area.grow(11.0).has_point(view.to_screen(player) - Vector2(0, 16)):
		tint.a = 0.26
	canvas.draw_texture_rect_region(PROPS, area, prop.source, tint)

func _path(points: Array[Vector2]) -> PackedVector2Array:
	var curve := Curve2D.new()
	curve.bake_interval = 52.0
	for index in range(points.size()):
		var tangent := (points[mini(points.size() - 1, index + 1)] - points[maxi(0, index - 1)]) * 0.18
		curve.add_point(points[index], -tangent, tangent)
	return curve.get_baked_points()

func _on_road(at: Vector2) -> bool:
	for road in _roads:
		for point in road:
			if at.distance_squared_to(point) < 139.0 * 139.0:
				return true
	return false

func _strip(start: Vector2, finish: Vector2, before: Vector2, after: Vector2, width: float, tint: Color) -> void:
	_surface(PackedVector2Array([start + before * width, finish + after * width, finish - after * width,
		start - before * width]), 1, tint, Vector2(543, 446))

func _paving(center: Vector2, radius: Vector2, tint: Color) -> void:
	var outline := PackedVector2Array()
	for index in range(24):
		var angle := index * TAU / 24.0
		outline.append(center + Vector2.from_angle(angle) * radius * (1.0 + 0.023 * sin(index * 2.7)))
	_surface(outline, 2, tint, Vector2(294, 259))

func _surface(points: PackedVector2Array, material: int, tint: Color, tile: Vector2) -> void:
	var screen := PackedVector2Array()
	var uv := PackedVector2Array()
	for point in points:
		screen.append(view.to_screen(point))
		uv.append(point / tile)
	canvas.draw_polygon(screen, PackedColorArray([tint]), uv, _sheets[material])

func _lamp(world: Vector2, time: float) -> void:
	var foot := view.to_screen(world)
	var top := foot - Vector2(0, 47)
	var size := Vector2(130, 98)
	canvas.draw_texture_rect(_glow, Rect2(top - size / 2.0, size), false,
		Color(1.0, 0.58, 0.18, 0.19 + 0.045 * sin(time * 3.0 + world.x)))
	canvas.draw_line(foot, top - Vector2(0, 12), INK, 4.0, true)
	canvas.draw_line(foot + Vector2(1, 0), top - Vector2(-1, 12), Color("#875a34"), 1.2, true)
	canvas.draw_rect(Rect2(top - Vector2(7, 8), Vector2(14, 16)), Color("#3f2d21"))
	canvas.draw_rect(Rect2(top - Vector2(5, 6), Vector2(10, 12)), GOLD)
	canvas.draw_line(top - Vector2(0, 7), top + Vector2(0, 7), Color("#bc7c3b"), 1.1, true)

func _border() -> void:
	var lines := [[Vector2(16, 16), Vector2(Run.WORLD.end.x - 16, 16)],
		[Vector2(16, Run.WORLD.end.y - 16), Run.WORLD.end - Vector2(16, 16)],
		[Vector2(16, 16), Vector2(16, Run.WORLD.end.y - 16)],
		[Vector2(Run.WORLD.end.x - 16, 16), Run.WORLD.end - Vector2(16, 16)]]
	for edge in lines:
		canvas.draw_line(view.to_screen(edge[0]), view.to_screen(edge[1]), Color("#17291feb"), 25.0, true)
		canvas.draw_line(view.to_screen(edge[0]), view.to_screen(edge[1]), Color("#7f83552e"), 2.0, true)
