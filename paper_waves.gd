extends RefCounted

const Model = preload("res://stage_model.gd")
const StageProjection = preload("res://stage_projection.gd")
const STENCILS = preload("res://assets/attack-papercuts.png")
const GOLD := Color("#ffe1a0")
const RICE := Color("#f5c58b")
const CINNABAR := Color("#df4d34")
const JADE := Color("#56c3a3")
const BRONZE := Color("#aa81b6")
const FAN_REEDS := 8
const STENCIL_REGIONS := [
	Rect2(46, 235, 628, 274),
	Rect2(750, 197, 681, 334),
	Rect2(1510, 250, 618, 248),
]

var _canvas: Node2D
var _projection: StageProjection
var _floor: PackedVector2Array
var _ink_edge: bool

func _init(canvas: Node2D, projection: StageProjection, ink_edge := false) -> void:
	_canvas = canvas
	_projection = projection
	_ink_edge = ink_edge
	var field := projection.field
	_floor = PackedVector2Array([field.position, Vector2(field.end.x, field.position.y), field.end, Vector2(field.position.x, field.end.y)])

func draw(shot: Model.Shot) -> void:
	if shot.travel < 3.0:
		return
	match shot.form:
		"line": _pipa(shot)
		"cone": _suona(shot)
		"ring": _bells(shot)

func _pipa(shot: Model.Shot) -> void:
	var radius := shot.travel
	var opacity := _wave_opacity(shot)
	var origin := shot.origin
	var axis := shot.direction
	var normal := axis.orthogonal()
	var spread := minf(shot.width * (1.27 if shot.ensemble else 1.0), radius * 0.82)
	var settling := smoothstep(shot.range_px / shot.speed, shot.range_px / shot.speed + 0.18, shot.age)
	spread *= lerpf(1.0, 0.29, settling)
	var crest := _accent(shot, Color("#b6f0ce"))
	var tail := origin + axis * radius * 0.15
	var lead := origin + axis * radius
	for side in [-1.0, 1.0]:
		var offset: float = spread * side
		var edge := origin + axis * sqrt(radius * radius - offset * offset) + normal * offset
		var crease := origin + axis * radius * 0.62 + normal * offset * 0.62
		_fill([tail, crease, edge, lead, origin + axis * radius * 0.66], Color(JADE, opacity * (0.53 if side > 0 else 0.37)))
		_fill([crease, edge, lead], Color(crest, opacity * 0.36))
		_line(tail, crease, Color(crest, opacity * 0.57), 1.1)
		_line(crease, edge, Color(crest, opacity * 0.76), 1.3)
		_line(edge, lead, Color(crest, opacity), 1.9)
		if shot.ensemble and radius > 24.0:
			var heel := origin + axis * radius * 0.28
			var tip := origin + axis * radius * 0.94
			_fill([heel, origin + axis * radius * 0.70 + normal * offset * 0.45, tip, origin + axis * radius * 0.67 + normal * offset * 0.18], Color(GOLD, opacity * 0.55))
	_line(tail, lead, Color(crest, opacity * 0.91), 2.6 if shot.ensemble else 1.7)
	if radius > 68.0:
		_stencil(0, origin + axis * radius * 0.78, axis, Vector2(29.0, spread * 0.7), Color(crest, opacity * 0.69))

func _suona(shot: Model.Shot) -> void:
	var radius := shot.travel
	var opacity := _wave_opacity(shot)
	var hinge := shot.origin
	var facing := shot.direction.angle()
	var angle := _cone_arc_angle(radius, shot.half_angle, 1.27 if shot.ensemble else 1.0)
	var panel_width := 2.0 * angle / FAN_REEDS
	var unfolded := smoothstep(0.005, 0.074, shot.age)
	var crest := _accent(shot, RICE)
	var rib := Color(Color("#ffd5a0"), opacity * 0.53)
	var scallop := minf(6.0, radius * 0.060)
	var inside := radius * 0.18
	for index in range(FAN_REEDS):
		var a := facing - angle + index * panel_width
		var b := a + panel_width
		var middle := (a + b) * 0.5
		var root := hinge + Vector2.from_angle(a) * inside
		var peel := smoothstep(0.02, 0.17, shot.age - shot.range_px / shot.speed) * (3.0 + (index % 3) * 3.0)
		var upper := hinge + Vector2.from_angle(a) * (radius - scallop - peel)
		var tip := hinge + Vector2.from_angle(middle) * (radius - peel)
		var lower := hinge + Vector2.from_angle(b) * (radius - scallop - peel)
		var next_root := hinge + Vector2.from_angle(b) * inside
		var fold := 1.0 - smoothstep(0.0, 0.08, shot.age - absi(index * 2 - 7) * 0.002)
		var color := CINNABAR if index % 2 == 0 else Color("#e8a263")
		_fill([root, upper, tip, lower, next_root], Color(color, opacity * (0.46 + fold * 0.18)))
		_fill([root, tip, lower, next_root], Color(Color("#542122"), opacity * 0.21))
		var hem := minf(radius * 0.25, 16.0 + 6.0 * unfolded)
		var inner_upper := upper.lerp(root, hem / maxf(radius - inside, 1.0))
		var inner_lower := lower.lerp(next_root, hem / maxf(radius - inside, 1.0))
		var inner_tip := tip - Vector2.from_angle(middle) * (hem * 0.68)
		_fill([upper, tip, lower, inner_lower, inner_tip, inner_upper], Color(color.lerp(crest, 0.52), opacity * 0.65))
		_line(root, upper, rib, 1.15)
		_line(upper, tip, Color(crest, opacity * 0.94), 1.8 if not shot.ensemble else 2.6)
		_line(tip, lower, Color(crest, opacity * 0.94), 1.8 if not shot.ensemble else 2.6)
		if radius > 51.0 and index in [0, 2, 5, 7]:
			var tangent := Vector2.from_angle(middle + PI * 0.5)
			var motif_center := hinge + Vector2.from_angle(middle) * (radius - hem * 1.23)
			_stencil(1, motif_center, tangent, Vector2(minf(38.0, radius * panel_width * 0.89), hem), Color(crest, opacity * 0.71))
		if shot.ensemble and radius > 18.0:
			_gilt_fold(hinge, radius, a, b, opacity)

func _bells(shot: Model.Shot) -> void:
	var radius := shot.travel
	var opacity := _wave_opacity(shot) * (0.53 if shot.echo else 1.0)
	var crest := _accent(shot, Color("#dab9dc"))
	var origin := shot.origin
	var count := 12
	var step := TAU / count
	var band := minf(radius * 0.32, 8.0 if shot.echo else 20.0)
	var inner := radius - band
	for index in range(count):
		var angle := index * step
		var a := Vector2.from_angle(angle - step * 0.47)
		var b := Vector2.from_angle(angle + step * 0.47)
		var outward := Vector2.from_angle(angle)
		var top := origin + a * inner
		var bottom := origin + b * inner
		var corner_a := origin + a * (radius - band * 0.23)
		var corner_b := origin + b * (radius - band * 0.23)
		var tip := origin + outward * radius
		var throat := origin + outward * (inner - band * 0.12)
		_fill([top, corner_a, tip, corner_b, bottom, throat], Color(BRONZE, opacity * (0.56 if index % 2 == 0 else 0.44)))
		_fill([top, corner_a, tip, throat], Color(crest, opacity * 0.26))
		_line(corner_a, tip, Color(crest, opacity * 0.93), 1.2 if shot.echo else 2.1)
		_line(tip, corner_b, Color(crest, opacity * 0.93), 1.2 if shot.echo else 2.1)
		if not shot.echo and radius > 46.0 and index % 2 == 0:
			_stencil(2, origin + outward * (radius - band * 0.68), outward.orthogonal(), Vector2(minf(32.0, radius * 0.30), band * 0.72), Color(crest, opacity * 0.72))
		if shot.ensemble:
			_gilt_fold(origin, inner, angle - step * 0.43, angle + step * 0.43, opacity)

func _gilt_fold(origin: Vector2, radius: float, a: float, b: float, opacity: float) -> void:
	var middle := (a + b) * 0.5
	var wing := Vector2.from_angle(middle)
	var top := origin + Vector2.from_angle(a) * radius * 0.66
	var bottom := origin + Vector2.from_angle(b) * radius * 0.66
	var crest := origin + wing * radius * 0.81
	var notch := origin + wing * radius * 0.60
	_fill([top, crest, bottom, notch], Color(GOLD, opacity * 0.37))
	_line(top, crest, Color(GOLD, opacity * 0.79), 1.2)
	_line(crest, bottom, Color(GOLD, opacity * 0.79), 1.2)

func _accent(shot: Model.Shot, regular: Color) -> Color:
	var flare := 1.0 - smoothstep(0.09, 0.21, shot.age)
	return regular.lerp(GOLD, flare) if shot.on_beat else regular

func _wave_opacity(shot: Model.Shot) -> float:
	var stopping := shot.range_px / shot.speed
	return 1.0 - smoothstep(stopping, stopping + 0.18, shot.age)

func _cone_arc_angle(radius: float, half_angle: float, boost: float) -> float:
	# Width in Model.contains is measured along the forward axis.
	var slope := tan(half_angle) * boost
	return minf(PI * 0.5, atan(slope) + asin(minf(1.0, 12.0 * boost / (radius * sqrt(1.0 + slope * slope)))))

func _fill(points: Array[Vector2], color: Color) -> void:
	var path := PackedVector2Array(points)
	var fully_inside := points.all(func(point: Vector2) -> bool: return _projection.field.has_point(point))
	if fully_inside:
		_canvas.draw_colored_polygon(_projected(path), color)
		return
	for clipped in Geometry2D.intersect_polygons(path, _floor):
		var projected := _projected(clipped)
		# A grazing wave can clip down to a zero-area sliver at a corner.
		if not Geometry2D.triangulate_polygon(projected).is_empty():
			_canvas.draw_colored_polygon(projected, color)

func _projected(path: PackedVector2Array) -> PackedVector2Array:
	var transformed := PackedVector2Array()
	for point in path:
		transformed.append(_projection.to_screen(point))
	return transformed

func _line(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var segment := StageProjection.clip_floor_segment(a, b, _projection.field)
	if segment.size() == 2 and not segment[0].is_equal_approx(segment[1]):
		var start := _projection.to_screen(segment[0])
		var finish := _projection.to_screen(segment[1])
		if _ink_edge and width >= 1.65:
			_canvas.draw_line(start, finish, Color(0.20, 0.17, 0.15, color.a * 0.58), width + 1.7, true)
		_canvas.draw_line(start, finish, color, width, true)

func _stencil(index: int, center: Vector2, tangent: Vector2, size: Vector2, color: Color) -> void:
	var x := tangent * size.x * 0.5
	var y := tangent.orthogonal() * size.y * 0.5
	var corners := PackedVector2Array([center - x - y, center + x - y, center + x + y, center - x + y])
	for point in corners:
		if not _projection.field.has_point(point):
			return
	var source: Rect2 = STENCIL_REGIONS[index]
	var uv_start := source.position / STENCILS.get_size()
	var uv_end := source.end / STENCILS.get_size()
	var uv := PackedVector2Array([uv_start, Vector2(uv_end.x, uv_start.y), uv_end, Vector2(uv_start.x, uv_end.y)])
	_canvas.draw_polygon(_projected(corners), PackedColorArray([color]), uv, STENCILS)
