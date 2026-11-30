extends RefCounted

const Run = preload("res://town_rehearsal.gd")
const Model = preload("res://stage_model.gd")
const View = preload("res://forest_projection.gd")
const CURTAINS = preload("res://assets/rehearsal-curtains.png")
const INK := Color("#352820")
const GOLD := Color("#f6ce8d")
const RED := Color("#9e4330")

var canvas: Node2D
var view: View
var font: Font

func _init(target: Node2D, projection: View, sign_font: Font) -> void:
	canvas = target
	view = projection
	font = sign_font

func paint(run: Run) -> void:
	_street_landmarks(run.time)
	paint_stage(view.to_screen(Run.VENUES[Run.Venue.STAGE]), run.lanterns, run.time, _stage_light(run), "街口灯棚")
	if run.state == Run.State.STREET:
		_waypoint(run)

func paint_stage(feet: Vector2, lit: int, time: float, light: float, caption: String) -> void:
	var riser := PackedVector2Array([feet + Vector2(-132, -41), feet + Vector2(121, -41),
		feet + Vector2(151, 56), feet + Vector2(-154, 56)])
	var under := PackedVector2Array([riser[3], riser[2], riser[2] + Vector2(0, 12), riser[3] + Vector2(0, 12)])
	canvas.draw_colored_polygon(under, Color("#55342b"))
	canvas.draw_colored_polygon(riser, Color("#80654a"))
	for i in range(9):
		var weight := float(i) / 8.0
		var left := riser[0].lerp(riser[3], weight)
		var right := riser[1].lerp(riser[2], weight)
		canvas.draw_line(left, right, Color("#51372a"), 1.1, true)
		canvas.draw_line(left + Vector2(1, 2), right + Vector2(-1, 2), Color("#a48358"), 1.0, true)
	var carpet := PackedVector2Array([feet + Vector2(-73, -15), feet + Vector2(76, -15),
		feet + Vector2(85, 43), feet + Vector2(-83, 43)])
	canvas.draw_colored_polygon(carpet, Color("#6f3e33"))
	canvas.draw_polyline(PackedVector2Array([carpet[0], carpet[1], carpet[2], carpet[3], carpet[0]]), Color("#bd9360"), 1.4, true)
	canvas.draw_line(riser[3], riser[2], Color("#c59765"), 2.0, true)
	var bar := feet + Vector2(0, -150)
	for side: float in [-1.0, 1.0]:
		var upright := Vector2(side * 145.0, 0)
		canvas.draw_line(feet + upright + Vector2(0, 2), bar + upright + Vector2(0, 4), INK, 8.0, true)
		canvas.draw_line(feet + upright + Vector2(2, 1), bar + upright, Color("#a2764c"), 2.0, true)
		canvas.draw_circle(bar + upright, 5.0, GOLD, true, -1, true)
	_shape(bar, Color("#773731"), [Vector2(-157, -6), Vector2(157, -6), Vector2(152, 16),
		Vector2(103, 27), Vector2(51, 21), Vector2(0, 28), Vector2(-51, 21), Vector2(-102, 27), Vector2(-152, 16)])
	canvas.draw_line(bar + Vector2(-157, -6), bar + Vector2(157, -6), Color("#c29a60"), 2.0, true)
	if light > 0.0:
		_spotlights(feet, light)
	for index in range(8):
		var x := 35.5 * (index - 3.5)
		_lantern(bar + Vector2(x, 26 + 2 * sin(index * 1.9)), index < lit, time)
	_label(bar + Vector2(0, -12), caption, Color("#f1d8a6"), 15)

func draw_curtains(run: Run, frame: Vector2) -> void:
	if not run.is_finale():
		return
	var reveal := 0.0
	match run.state:
		Run.State.COUNT_IN:
			reveal = smoothstep(-Model.BEAT, 0.36, run.clock)
		Run.State.RESPONSE, Run.State.OUTRO:
			reveal = 1.0
		Run.State.BOW:
			reveal = 1.0 - smoothstep(0.0, 0.48, run.clock)
	if reveal <= 0.0:
		return
	var art := CURTAINS.get_size()
	var slide := (1.0 - reveal) * 120.0
	var half_frame := Vector2(frame.x * 0.5, frame.y)
	var half_art := Vector2(art.x * 0.5, art.y)
	var tint := Color(1.0, 1.0, 1.0, reveal)
	canvas.draw_texture_rect_region(CURTAINS, Rect2(Vector2(-slide, 0), half_frame), Rect2(Vector2.ZERO, half_art), tint)
	canvas.draw_texture_rect_region(CURTAINS, Rect2(Vector2(half_frame.x + slide, 0), half_frame),
		Rect2(Vector2(half_art.x, 0), half_art), tint)

func _stage_light(run: Run) -> float:
	if not run.is_finale():
		return 0.0
	if run.state == Run.State.COUNT_IN:
		return 0.46 * smoothstep(-Model.BEAT, 1.0, run.clock)
	if run.is_playing():
		var beat := fposmod(run.clock, Model.BEAT)
		return 0.55 + 0.16 * run.lanterns / 8.0 + 0.26 * (1.0 - smoothstep(0.0, 0.38, beat))
	if run.state == Run.State.BOW:
		return 0.8 * (1.0 - smoothstep(0.35, Run.BOW_TIME, run.clock))
	return 0.0

func _street_landmarks(time: float) -> void:
	var flag := view.to_screen(Run.VENUES[Run.Venue.ALLEY] + Vector2(-57, -40))
	if flag.x > -75.0 and flag.x < 1325.0:
		_landmark_shadow(flag, 19.0)
		canvas.draw_line(flag, flag + Vector2(0, -81), INK, 5.0, true)
		canvas.draw_line(flag + Vector2(1, 0), flag + Vector2(1, -82), Color("#a58358"), 1.4, true)
		canvas.draw_circle(flag + Vector2(0, -82), 3.0, GOLD, true, -1, true)
		canvas.draw_line(flag + Vector2(-6, -73), flag + Vector2(38, -73), INK, 4.0, true)
		var sway := sin(time * 2.6) * 2.0
		_shape(flag, RED, [Vector2(4, -72), Vector2(36, -72), Vector2(37 + sway, -36),
			Vector2(21 + sway, -43), Vector2(5 + sway, -36)])
		canvas.draw_line(flag + Vector2(8, -69), flag + Vector2(32, -69), GOLD, 1.0, true)
		_label(flag + Vector2(20 + 0.5 * sway, -50), "酒", GOLD, 17)
	var lamp := view.to_screen(Run.VENUES[Run.Venue.STONE_LAMP] + Vector2(64, -46))
	if lamp.x > -75.0 and lamp.x < 1325.0:
		_landmark_shadow(lamp, 24.0)
		_shape(lamp, Color("#474941"), [Vector2(-19, -4), Vector2(-13, -11), Vector2(13, -11),
			Vector2(20, -5), Vector2(17, 2), Vector2(-17, 2)])
		_shape(lamp, Color("#77735e"), [Vector2(-9, -10), Vector2(-6, -37), Vector2(6, -37), Vector2(9, -10)])
		canvas.draw_line(lamp + Vector2(-4, -34), lamp + Vector2(-5, -13), Color("#a69a78"), 1.7, true)
		canvas.draw_rect(Rect2(lamp + Vector2(-13, -57), Vector2(26, 23)), INK)
		for ring in range(3, 0, -1):
			canvas.draw_circle(lamp + Vector2(0, -46), 12.0 + 5.0 * ring, Color(1.0, 0.53, 0.2, 0.04), true, -1, true)
		canvas.draw_rect(Rect2(lamp + Vector2(-8, -54), Vector2(16, 16)), Color("#efbc72"))
		canvas.draw_line(lamp + Vector2(0, -54), lamp + Vector2(0, -38), Color("#9c6641"), 1.8, true)
		_shape(lamp, Color("#737260"), [Vector2(-19, -56), Vector2(-13, -60), Vector2(-5, -67),
			Vector2(5, -67), Vector2(13, -60), Vector2(19, -56)])
		canvas.draw_line(lamp + Vector2(-18, -56), lamp + Vector2(18, -56), Color("#a69a78"), 1.4, true)

func _landmark_shadow(at: Vector2, radius: float) -> void:
	canvas.draw_set_transform(at, 0.0, Vector2(1.0, 0.36))
	canvas.draw_circle(Vector2.ZERO, radius, Color("#1c261d8c"), true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)

func _spotlights(feet: Vector2, weight: float) -> void:
	for side: float in [-1.0, 1.0]:
		var lantern := feet + Vector2(side * 89, -112)
		var target := feet + Vector2(side * 35, 32)
		var beam := PackedVector2Array([lantern + Vector2(-7, 0), lantern + Vector2(7, 0),
			target + Vector2(59, 7), target + Vector2(-59, 7)])
		var tint := Color(1.0, 0.68, 0.31, 0.24 * weight)
		var haze := Color(1.0, 0.56, 0.19, 0.11 * weight)
		canvas.draw_polygon(beam, PackedColorArray([tint, tint, haze, haze]))
		var core := PackedVector2Array([lantern + Vector2(-4, 0), lantern + Vector2(4, 0),
			target + Vector2(25, 0), target + Vector2(-25, 0)])
		canvas.draw_polygon(core, PackedColorArray([tint, tint, haze, haze]))
		canvas.draw_set_transform(target, 0.0, Vector2(1.0, 0.35))
		for halo in range(3, 0, -1):
			canvas.draw_circle(Vector2.ZERO, 29.0 + halo * 12.0, Color(1, 0.64, 0.29, weight * 0.08), true, -1, true)
		canvas.draw_set_transform(Vector2.ZERO)

func _waypoint(run: Run) -> void:
	var at := view.to_screen(run.street_marker())
	var pulse := sin(run.time * 4.0) * 1.8
	if at.x > 1160.0 or at.x < 100.0:
		var right := at.x > 1160.0
		var sign := Vector2(1160 if right else 90, 300)
		canvas.draw_rect(Rect2(sign - Vector2(47, 18), Vector2(94, 32)), Color("#2f2923e9"))
		canvas.draw_rect(Rect2(sign - Vector2(47, 18), Vector2(94, 32)), Color("#bf9867"), false, 1.0)
		var name: String = Run.NAMES[run.stop]
		_label(sign + Vector2(0, 4), name + " →" if right else "← " + name, GOLD, 18)
		return
	canvas.draw_set_transform(at, 0.0, Vector2(1.0, 0.55))
	canvas.draw_arc(Vector2.ZERO, 21.5 + pulse, 0.0, TAU, 32, Color("#f8cc859f"), 2.0, true)
	canvas.draw_set_transform(Vector2.ZERO)
	var plaque := at + Vector2(0, -49 + pulse)
	canvas.draw_rect(Rect2(plaque - Vector2(35, 15), Vector2(70, 26)), Color("#2f2923e9"))
	canvas.draw_rect(Rect2(plaque - Vector2(35, 15), Vector2(70, 26)), Color("#bf9867"), false, 1.0)
	_label(plaque + Vector2(0, 3), Run.NAMES[run.stop], GOLD, 16)

func _lantern(at: Vector2, lit: bool, time: float) -> void:
	var tone := Color("#833d31")
	if lit:
		var glow := 0.035 + 0.01 * sin(time * 4.4 + at.x)
		for ring in range(4, 0, -1):
			canvas.draw_circle(at + Vector2(0, 11), 10.0 + 7 * ring, Color(1, 0.55, 0.22, glow), true, -1.0, true)
		tone = Color("#de7950")
	canvas.draw_line(at - Vector2(0, 4), at + Vector2(0, 24), Color("#c1965c"), 1.5, true)
	_shape(at, tone, [Vector2(-7, 2), Vector2(7, 2), Vector2(10, 8), Vector2(7, 17), Vector2(-7, 17), Vector2(-10, 8)])
	for rib: float in [-3.5, 3.5]:
		canvas.draw_line(at + Vector2(rib, 4), at + Vector2(rib, 15), Color("#ad6544") if not lit else GOLD, 1, true)
	canvas.draw_line(at + Vector2(-6, 0), at + Vector2(6, 0), Color("#ba945d"), 2, true)
	canvas.draw_line(at + Vector2(-6, 18), at + Vector2(6, 18), Color("#ba945d"), 2, true)

func drummer(world: Vector2, stride: float, strike: float, bow: float, facing: float, on_stand: bool) -> void:
	var foot := view.to_screen(world)
	var scale := view.scale_at(world)
	canvas.draw_set_transform(foot, 0.0, Vector2(1.0, 0.45) * scale)
	canvas.draw_circle(Vector2.ZERO, 23, Color("#0c1915a8"), true, -1, true)
	canvas.draw_set_transform(foot, facing * bow * 0.15, Vector2(facing, 1.0) * scale)
	var rise := absf(stride) * 1.6
	for side: float in [-1.0, 1.0]:
		canvas.draw_line(Vector2(side * 6, -11), Vector2(side * 9 + side * stride * 4, -2), INK, 5.0, true)
	_shape(Vector2(0, -rise), INK, [Vector2(-13, -30), Vector2(10, -30), Vector2(16, -9), Vector2(8, -4), Vector2(-13, -6), Vector2(-17, -10)])
	_shape(Vector2(0, -rise), Color("#4d596a"), [Vector2(-11, -29), Vector2(8, -28), Vector2(13, -9), Vector2(6, -6), Vector2(-13, -8), Vector2(-15, -11)])
	_shape(Vector2(0, -rise), Color("#7c8190"), [Vector2(-11, -28), Vector2(0, -27), Vector2(5, -17), Vector2(-11, -11)])
	_shape(Vector2(0, -rise + bow * 4), Color("#e8bc91"), [Vector2(-7, -39), Vector2(8, -40), Vector2(13, -29), Vector2(6, -23), Vector2(-4, -27)])
	_shape(Vector2(0, -rise + bow * 4), INK, [Vector2(-10, -37), Vector2(-10, -42), Vector2(-2, -47), Vector2(8, -45), Vector2(13, -39)])
	canvas.draw_line(Vector2(-9, -39 - rise + bow * 4), Vector2(12, -38 - rise + bow * 4), Color("#ac523b"), 2.7, true)
	var drum_at := Vector2(17, -11 if on_stand else -15 - stride * 2.0)
	if on_stand:
		for side: float in [-1.0, 1.0]:
			canvas.draw_line(drum_at + Vector2(side * 7, 0), Vector2(drum_at.x + side * 12, 5), INK, 3, true)
	_shape(drum_at, Color("#81372c"), [Vector2(-15, -11), Vector2(15, -11), Vector2(13, -2), Vector2(7, 2), Vector2(-7, 2), Vector2(-13, -2)])
	var skin := PackedVector2Array([drum_at + Vector2(-15, -11), drum_at + Vector2(-9, -16), drum_at + Vector2(10, -16),
		drum_at + Vector2(15, -11), drum_at + Vector2(8, -7), drum_at + Vector2(-8, -7)])
	canvas.draw_colored_polygon(skin, Color("#eed5a2") if strike > 0.08 else Color("#cda579"))
	for stud: int in [-8, 0, 8]:
		canvas.draw_circle(drum_at + Vector2(stud, -6), 1.2, GOLD, true, -1, true)
	for hand: float in [-1.0, 1.0]:
		var grip := Vector2(7 + 9 * hand, -23 - 9 * (1.0 - strike) + 3 * hand)
		canvas.draw_line(Vector2(3 + 5 * hand, -25), grip, Color("#d3ad86"), 3.6, true)
		canvas.draw_line(grip, grip + Vector2(12, -7 + 18 * strike), Color("#e6bb79"), 1.8, true)
	canvas.draw_set_transform(Vector2.ZERO)

func _shape(origin: Vector2, tone: Color, points: Array[Vector2]) -> void:
	var geometry := PackedVector2Array()
	for point in points:
		geometry.append(origin + point)
	canvas.draw_colored_polygon(geometry, tone)

func _label(at: Vector2, caption: String, tone: Color, size: int) -> void:
	if font == null:
		return
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	canvas.draw_string(font, at - Vector2(width * 0.5, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tone)
