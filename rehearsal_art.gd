extends RefCounted

const Run = preload("res://town_rehearsal.gd")
const Model = preload("res://stage_model.gd")
const View = preload("res://forest_projection.gd")
const CURTAINS = preload("res://assets/rehearsal-curtains.png")
const PAVILION = preload("res://assets/rehearsal-pavilion.png")
const PAVILION_SOURCE := Rect2(202, 8, 1370, 866)
const PAVILION_BOUNDS := Rect2(-204, -162, 408, 212)
const LANTERN_SPACING := 42.0
const LANTERN_HOOK_Y := -126.0
const INK := Color("#352820")
const GOLD := Color("#f6ce8d")
const RED := Color("#9e4330")

var canvas: Node2D
var view: View
var font: Font
var _soft_light := _make_soft_light()

func _init(target: Node2D, projection: View, sign_font: Font) -> void:
	canvas = target
	view = projection
	font = sign_font

func paint(run: Run) -> void:
	_street_landmarks(run.time)
	_paint_pavilion(view.to_screen(Run.VENUES[Run.Venue.STAGE]), run.lanterns, run.time, _stage_light(run))
	if run.state == Run.State.STREET:
		_waypoint(run)

func _paint_pavilion(feet: Vector2, lit: int, time: float, light: float) -> void:
	var bounds := Rect2(feet + PAVILION_BOUNDS.position, PAVILION_BOUNDS.size)
	if not bounds.grow(48.0).intersects(Rect2(0, 0, 1250, 780)):
		return
	_glow(feet + Vector2(0, 34), Vector2(462, 105), Color(0.04, 0.046, 0.036, 0.72))
	_glow(feet + Vector2(0, 45), Vector2(435, 45), Color(0.04, 0.034, 0.025, 0.60))
	var wood := Color(0.75 + 0.22 * light, 0.71 + 0.24 * light, 0.62 + 0.27 * light)
	canvas.draw_texture_rect_region(PAVILION, bounds, PAVILION_SOURCE, wood)
	if light > 0.0:
		_spotlights(feet, lit, light)
	for index in range(8):
		_lantern(_lantern_hook(feet, index), index < lit, time, light)

static func _make_soft_light() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.26, 0.65, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.74), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture

func _glow(at: Vector2, size: Vector2, tint: Color) -> void:
	canvas.draw_texture_rect(_soft_light, Rect2(at - size * 0.5, size), false, tint)

static func _lantern_hook(feet: Vector2, index: int) -> Vector2:
	return feet + Vector2(LANTERN_SPACING * (index - 3.5), LANTERN_HOOK_Y)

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

func _spotlights(feet: Vector2, lit: int, weight: float) -> void:
	for index in [1, 6]:
		if lit <= index:
			continue
		var lantern := _lantern_hook(feet, index) + Vector2(0, 25)
		var target := feet + Vector2(-66 if index == 1 else 66, 4)
		var beam := Color(1.0, 0.63, 0.25, weight * 0.20)
		var warmth := Color(1.0, 0.69, 0.32, weight * 0.32)
		var clear := Color(warmth, 0)
		for side: float in [-1.0, 1.0]:
			var falloff := PackedVector2Array([lantern, lantern + Vector2(side * 7, 0),
				target + Vector2(side * 64, 0), target])
			canvas.draw_polygon(falloff, PackedColorArray([beam, clear, clear, warmth]))
		_glow(target, Vector2(172, 63), Color(1.0, 0.64, 0.26, weight * 0.50))
	if lit >= 7:
		_glow(feet + Vector2(0, 15), Vector2(233, 51), Color(1.0, 0.72, 0.36, weight * 0.19))

func _waypoint(run: Run) -> void:
	var at := view.to_screen(run.destination())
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

func _lantern(at: Vector2, lit: bool, time: float, light: float) -> void:
	var tone := Color("#67332c")
	var rib := Color("#a06147")
	var rim := Color("#a77a50")
	var intensity := (0.61 + 0.39 * light) * (0.96 + 0.04 * sin(time * 4.4 + at.x))
	if lit:
		_glow(at + Vector2(0, 16), Vector2(65, 71), Color(1.0, 0.51, 0.20, 0.38 * intensity))
		tone = tone.lerp(Color("#ec8d4e"), intensity)
		rib = Color("#f7c382").lerp(Color("#ffdb9a"), intensity)
		rim = Color("#db9a56")
	canvas.draw_line(at - Vector2(0, 2), at + Vector2(0, 35), rim, 1.25, true)
	_shape(at, Color("#41271c"), [Vector2(-6, 4), Vector2(6, 4), Vector2(11, 9),
		Vector2(12, 20), Vector2(7, 27), Vector2(-7, 27), Vector2(-12, 20), Vector2(-11, 9)])
	_shape(at, tone, [Vector2(-6, 6), Vector2(6, 6), Vector2(9, 11),
		Vector2(10, 20), Vector2(6, 25), Vector2(-6, 25), Vector2(-10, 20), Vector2(-9, 11)])
	if lit:
		_glow(at + Vector2(0, 15), Vector2(19, 24), Color(1.0, 0.85, 0.55, 0.70 * intensity))
	for side: float in [-1.0, 1.0]:
		canvas.draw_polyline(PackedVector2Array([at + Vector2(side * 3.0, 7), at + Vector2(side * 6.0, 13),
			at + Vector2(side * 5.5, 20), at + Vector2(side * 3.0, 24)]), rib, 1.0, true)
	canvas.draw_line(at + Vector2(0, 7), at + Vector2(0, 24), Color(rib, 0.70), 0.8, true)
	canvas.draw_line(at + Vector2(-6, 5), at + Vector2(6, 5), rim, 2.0, true)
	canvas.draw_line(at + Vector2(-6, 26), at + Vector2(6, 26), rim, 2.0, true)
	_shape(at, Color("#a2523d") if lit else Color("#703a2c"),
		[Vector2(0, 31), Vector2(2.8, 39), Vector2(-2.8, 39)])

func drummer(world: Vector2, stride: float, strike: float, bow: float, facing: float, on_stand: bool) -> void:
	var foot := view.to_screen(world)
	var scale := view.scale_at(world)
	var orientation := Vector2(facing, 1.0) * scale
	canvas.draw_set_transform(foot, 0.0, Vector2(1.0, 0.45) * scale)
	canvas.draw_circle(Vector2.ZERO, 23, Color("#0c1915a8"), true, -1, true)
	canvas.draw_set_transform(foot, 0.0, orientation)
	for side: float in [-1.0, 1.0]:
		var boot := Vector2(side * (8.0 + stride * 3.4), -maxf(side * stride, 0.0) * 2.7)
		canvas.draw_line(Vector2(side * 6, -12), boot, Color("#242737"), 4.7, true)
		canvas.draw_line(boot - Vector2(2, 0), boot + Vector2(3.3, 0), INK, 3.1, true)
	var hem := stride * 3.0
	_shape(Vector2.ZERO, Color("#28313d"), [Vector2(-14, -20), Vector2(11, -20), Vector2(15, -7),
		Vector2(6 + hem, -4), Vector2(-2, -7), Vector2(-15 + hem, -4), Vector2(-17, -8)])
	_shape(Vector2.ZERO, Color("#535e75"), [Vector2(-11, -18), Vector2(9, -18), Vector2(12, -8),
		Vector2(6 + hem, -6), Vector2(-2, -9), Vector2(-13 + hem, -6)])
	canvas.draw_line(Vector2(-13 + hem, -6), Vector2(-3, -9), Color("#9a9da8"), 1.15, true)
	var at := foot + Vector2(facing * bow * 3.0, bow * 4.0 - absf(stride) * 1.7) * scale
	var body := Transform2D(facing * bow * 0.22, orientation, 0.0, at)
	canvas.draw_set_transform_matrix(body)
	var skin := Color("#e9bd92")
	_shape(Vector2.ZERO, Color("#28313d"), [Vector2(-18, -25), Vector2(-11, -32), Vector2(7, -32),
		Vector2(15, -26), Vector2(13, -19), Vector2(10, -13), Vector2(-14, -14), Vector2(-18, -19)])
	_shape(Vector2.ZERO, Color("#4f5b72"), [Vector2(-15, -25), Vector2(-10, -30), Vector2(6, -30),
		Vector2(13, -25), Vector2(10, -16), Vector2(-13, -16)])
	_shape(Vector2.ZERO, Color("#7d879e"), [Vector2(-14, -25), Vector2(-10, -29), Vector2(1, -25),
		Vector2(-4, -17), Vector2(-12, -18)])
	canvas.draw_polyline(PackedVector2Array([Vector2(-8, -29), Vector2(4, -24), Vector2(-1, -17)]), Color("#b5ada2"), 1.3, true)
	canvas.draw_line(Vector2(-12, -16), Vector2(9, -16), Color("#956952"), 2.2, true)
	_shape(Vector2.ZERO, skin, [Vector2(-6, -39), Vector2(7, -40), Vector2(9, -36),
		Vector2(13, -31), Vector2(6, -25), Vector2(-4, -28)])
	canvas.draw_line(Vector2(5, -34), Vector2(8, -34), Color("#49362e"), 1.1, true)
	_shape(Vector2.ZERO, Color("#232934"), [Vector2(-12, -37), Vector2(-11, -45),
		Vector2(-4, -49), Vector2(6, -47), Vector2(13, -41), Vector2(10, -37), Vector2(-2, -36)])
	_shape(Vector2.ZERO, Color("#485269"), [Vector2(-10, -41), Vector2(-6, -46), Vector2(3, -46),
		Vector2(9, -42), Vector2(-1, -41)])
	canvas.draw_line(Vector2(-10, -39), Vector2(10, -40), Color("#a67961"), 1.75, true)
	_shape(Vector2.ZERO, Color("#3e485f"), [Vector2(-9, -40), Vector2(-15, -34), Vector2(-19 - hem, -34), Vector2(-12, -42)])
	var drum_at := Vector2(17, -10 if on_stand else -16 - stride * 2.0)
	var drum_pose := Transform2D(0.0, orientation, 0.0, foot) if on_stand else body
	canvas.draw_set_transform_matrix(drum_pose)
	_draw_drum(drum_at, strike, on_stand)
	var world_to_body := body.affine_inverse()
	canvas.draw_set_transform_matrix(body)
	for hand: float in [-1.0, 1.0]:
		var shoulder := Vector2(3 + hand * 9, -25)
		var raised := Vector2(22 + 7 * hand, -39 - 5 * hand)
		var contact := world_to_body * (drum_pose * (drum_at + Vector2(hand * 7, -12)))
		var lowered := Vector2(27 + 3 * hand, -24 + 2 * hand)
		var tip := raised.lerp(contact, strike).lerp(lowered, bow)
		if not on_stand:
			tip = Vector2(23 + 7 * hand, -36 - stride * hand * 2.0)
		var grip := tip.lerp(shoulder, 0.45) + Vector2(-2, 4)
		var seam := shoulder.direction_to(grip).orthogonal()
		_shape(Vector2.ZERO, Color("#3d485d"), [shoulder - seam * 4, grip - seam * 2.7, grip + seam * 2.7, shoulder + seam * 4])
		canvas.draw_line(grip - seam * 2.6, grip + seam * 2.6, Color("#a9a3a0"), 1.3, true)
		canvas.draw_line(grip, tip, Color("#c7945b"), 1.75, true)
		canvas.draw_circle(grip, 2.1, skin, true, -1, true)
		canvas.draw_circle(tip, 2.4, Color("#b96448"), true, -1, true)
	canvas.draw_set_transform(Vector2.ZERO)

func _draw_drum(drum_at: Vector2, strike: float, on_stand: bool) -> void:
	if on_stand:
		for side: float in [-1.0, 1.0]:
			canvas.draw_line(drum_at + Vector2(side * 7, 0), Vector2(drum_at.x + side * 12, 5), INK, 3, true)
	_shape(drum_at, Color("#542923"), [Vector2(-16, -11), Vector2(16, -11), Vector2(13, 0), Vector2(7, 3), Vector2(-7, 3), Vector2(-13, 0)])
	_shape(drum_at, Color("#975040"), [Vector2(-14, -9), Vector2(13, -9), Vector2(9, -1), Vector2(-7, 1), Vector2(-12, -2)])
	var drumhead := Color("#c7986a").lerp(Color("#f3d8a5"), strike)
	_shape(drum_at, drumhead, [Vector2(-16, -11), Vector2(-10, -16), Vector2(10, -16),
		Vector2(16, -11), Vector2(8, -7), Vector2(-8, -7)])
	for stud: int in [-8, 0, 8]:
		canvas.draw_circle(drum_at + Vector2(stud, -6), 1.2, GOLD, true, -1, true)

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
