extends RefCounted

const Run = preload("res://curtain_boss.gd")
const Model = preload("res://stage_model.gd")
const StageProjection = preload("res://stage_projection.gd")
const ForestView = preload("res://forest_projection.gd")
const ForestArt = preload("res://forest_art.gd")
const RehearsalArt = preload("res://rehearsal_art.gd")
const STAGE = preload("res://assets/boss-stage.png")
const PUPPET = preload("res://assets/boss-front-puppet.png")
const MASK = preload("res://assets/boss-mask.png")
const WEAVE = preload("res://assets/boss-weave.png")

const SIZE := Vector2(1250, 780)
const HEM := Vector2(625, 452)
const PUPPET_SCALE := 1.25
const MASK_SIZE := Vector2(39, 49) * PUPPET_SCALE
const MASK_LANDING := Vector2(823, 444)
const ROBE_REGION := Rect2(0, 135, 618, 1109)
const ROBE_PIVOT := Vector2(315, 1228)
const HEAD_REGION := Rect2(656, 4, 469, 497)
const HEAD_PIVOT := Vector2(864, 348)
const FACE_CENTER := Vector2(848, 268)
const ARM_REGIONS := [Rect2(610, 500, 577, 383), Rect2(630, 883, 616, 361)]
const ARM_PIVOTS := [Vector2(1082, 578), Vector2(725, 956)]
const CUFFS := [Vector2(754, 686), Vector2(1060, 982)]
const ROBE_SCALE := 0.220 * PUPPET_SCALE
const HEAD_SCALE := 0.194 * PUPPET_SCALE
const ARM_SCALE := 0.224 * PUPPET_SCALE
const GOLD := Color("#ffd080")
const WHITE := Color("#fff5da")

var canvas: Node2D
var view: StageProjection
var paper_people := ForestView.new()
var traveler: ForestArt
var drummer: RehearsalArt
var halo := _halo_texture()
var puppet: Transform2D
var head: Transform2D
var arms: Array[Transform2D] = [Transform2D.IDENTITY, Transform2D.IDENTITY]
var hands: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var face := Vector2.ZERO
var player_clearance := Vector2.ZERO
var hem_sway := 0.0

func _init(target: Node2D, projection: StageProjection, font: Font) -> void:
	canvas = target
	view = projection
	traveler = ForestArt.new(canvas, paper_people)
	drummer = RehearsalArt.new(canvas, paper_people, font)

func paint(run: Run, fraction: float) -> void:
	canvas.draw_texture_rect(STAGE, Rect2(Vector2.ZERO, SIZE), false)
	var lights := run.lanterns
	for index in range(8):
		var at := Vector2(284 + 97.0 * index, 123)
		var lit := index < lights or (run.phase in [
			Run.Phase.REVEAL, Run.Phase.AWAIT_CHALLENGE, Run.Phase.READY, Run.Phase.MASK,
		] and index % 3 == 0)
		_lantern(at, 1.0, lit, run.time)
	var fade := 1.0
	if run.phase == Run.Phase.CODA:
		fade = 1.0 - smoothstep(0.0, 0.85, run.age)
	elif run.phase == Run.Phase.WON:
		fade = 0.0
	var sample := run.age + fraction
	_pose(run, sample)
	if fade > 0.0:
		_glow(HEM + Vector2(0, -4), Vector2(134, 24) * PUPPET_SCALE, Color(0.012, 0.012, 0.012, 0.7 * fade))
		_body(fade)
		_face(run, fade)
	elif run.folds == 3:
		_draw_mask(MASK_LANDING, MASK_SIZE * 0.48, 0.70, Color("#746659"))
	if run.fighting() and not run.settled:
		_forecast(run, sample)
	if fade > 0.0:
		_sleeves(run, sample, fade)
	_companions(run)

func foreground(run: Run) -> void:
	if run.return_age >= Run.RETURN_IMPACT and run.return_age < Run.RETURN_IMPACT + 0.32:
		var at := face if run.folds < 3 or run.phase == Run.Phase.UNMASK else hands[run.active_side]
		_shards(at, (run.return_age - Run.RETURN_IMPACT) / 0.32,
			WHITE if run.folds < 3 or run.phase == Run.Phase.UNMASK else Color("#b6412d"))
	var hurt := 1.0 - smoothstep(0.0, 0.33, run.time - run.last_hurt)
	if hurt > 0.0:
		_shards(view.to_screen(run.position) - Vector2(0, 7), 1.0 - hurt, Color("#ee9770"))
	if run.phase == Run.Phase.REVEAL:
		curtains(canvas, smoothstep(0.10, Run.INTRO_TIME, run.age))

static func curtains(target: Node2D, opening: float, opacity := 1.0) -> void:
	var half := SIZE.x * 0.5
	var art := WEAVE.get_size()
	for side in range(2):
		var x := -half * opening if side == 0 else half + half * opening
		var panel := Rect2(x, 0, half, SIZE.y)
		target.draw_texture_rect_region(WEAVE, panel, Rect2(art.x * side * 0.5, 0, art.x * 0.5, art.y),
			Color(Color("#8d5752"), opacity))
		var inner := panel.end.x if side == 0 else panel.position.x
		var hem := PackedVector2Array([Vector2(inner, -2), Vector2(inner - 16, 180),
			Vector2(inner + 5, 394), Vector2(inner - 12, 589), Vector2(inner, SIZE.y + 2)])
		target.draw_polyline(hem, Color(Color("#4b1e18"), opacity), 11.0, true)
		target.draw_polyline(hem, Color(Color("#b2704c"), opacity), 2.5, true)

func _pose(run: Run, sample: float) -> void:
	var focus := view.to_screen(run.target if run.fighting() else run.position)
	player_clearance = view.to_screen(run.position) - Vector2(0, 19)
	var side := -1.0 if run.active_side == 0 else 1.0
	var look := clampf((focus.x - HEM.x) / 500.0, -1.0, 0.30)
	var loading := 0.0
	var strike := 0.0
	var follow := 0.0
	if run.fighting():
		loading = smoothstep(0.05, Run.LOCK_TIME, sample) * (1.0 - smoothstep(Run.LOCK_TIME, Run.LOCK_TIME + 0.46, sample))
		strike = smoothstep(Run.LOCK_TIME + 0.12, Run.WHITE_EDGE, sample) * (1.0 - smoothstep(
			Run.CONTACT + Model.WINDOW + 0.065, Run.CONTACT + 0.76, sample))
		follow = smoothstep(Run.CONTACT - 0.13, Run.CONTACT + 0.06, sample) * strike
	var recoil := 0.0
	var head_recoil := 0.0
	if run.return_age >= 0.0:
		loading = 0.0
		strike *= 1.0 - smoothstep(Run.FREEZE, Run.RETURN_IMPACT - 0.05, run.return_age)
		follow *= strike
		recoil = smoothstep(Run.RETURN_IMPACT - 0.085, Run.RETURN_IMPACT + 0.055, run.return_age)
		recoil *= 1.0 - smoothstep(Run.RETURN_IMPACT + 0.14, Run.RETURN_IMPACT + 0.47, run.return_age)
		head_recoil = smoothstep(Run.RETURN_IMPACT - 0.03, Run.RETURN_IMPACT + 0.11, run.return_age)
		head_recoil *= 1.0 - smoothstep(Run.RETURN_IMPACT + 0.20, Run.RETURN_IMPACT + 0.52, run.return_age)
	var breath := sin(run.time * 2.75) * 0.014
	var lean := breath + side * 0.065 * loading - 0.148 * strike - side * 0.21 * recoil
	hem_sway = side * (11.0 * follow - 20.0 * head_recoil)
	puppet = Transform2D(lean, HEM)
	head = Transform2D(lean + look * 0.15 - 0.15 * follow - side * 0.14 * head_recoil,
		puppet * ((Vector2(289, 198) - ROBE_PIVOT) * ROBE_SCALE))
	face = head * ((FACE_CENTER - HEAD_PIVOT) * HEAD_SCALE)
	var shoulders := [Vector2(186, 267), Vector2(421, 252)]
	for index in range(2):
		var outward := -1.0 if index == 0 else 1.0
		var swing := 0.0
		if index == run.active_side:
			swing = -outward * (0.42 * loading + 0.52 * strike - 0.78 * follow - 0.61 * recoil)
		else:
			swing = outward * (0.12 * strike + 0.26 * recoil)
		arms[index] = Transform2D(lean + swing + 0.04 * outward + breath * 1.65,
			puppet * ((shoulders[index] - ROBE_PIVOT) * ROBE_SCALE))
		hands[index] = arms[index] * ((CUFFS[index] - ARM_PIVOTS[index]) * ARM_SCALE)

func _body(fade: float) -> void:
	_piece(ARM_REGIONS[0], ARM_PIVOTS[0], ARM_SCALE, arms[0], fade)
	_piece(ROBE_REGION, ROBE_PIVOT, ROBE_SCALE, puppet, fade, hem_sway)
	_piece(ARM_REGIONS[1], ARM_PIVOTS[1], ARM_SCALE, arms[1], fade)
	_piece(HEAD_REGION, HEAD_PIVOT, HEAD_SCALE, head, fade)

func _piece(source: Rect2, pivot: Vector2, scale: float, pose: Transform2D, fade: float, sway := 0.0) -> void:
	var extent := Rect2((source.position - pivot) * scale, source.size * scale)
	_draw_cutout(PUPPET, source, extent, pose, Color(1, 1, 1, fade), sway)

func _visibility(at: Vector2) -> float:
	return lerpf(0.21, 1.0, smoothstep(19.0, 65.0, at.distance_to(player_clearance)))

func _draw_cutout(texture: Texture2D, source: Rect2, extent: Rect2, pose: Transform2D, tone: Color, sway := 0.0) -> void:
	var overlap := extent.grow(66.0 + absf(sway)).has_point(pose.affine_inverse() * player_clearance)
	if not overlap and absf(sway) < 0.05:
		canvas.draw_set_transform_matrix(pose)
		canvas.draw_texture_rect_region(texture, extent, source, tone)
		canvas.draw_set_transform(Vector2.ZERO)
		return
	# Keep the foreground art opaque outside the patch around the musician.
	const GRID := 10
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for y in range(GRID + 1):
		var skirt := smoothstep(-167.0, -28.0, extent.position.y + extent.size.y * float(y) / GRID)
		for x in range(GRID + 1):
			var fraction := Vector2(x, y) / GRID
			var pleat := Vector2(sway * skirt * (fraction.x - 0.5) * 2.0,
				-absf(sway) * skirt * absf(fraction.x - 0.5) * 0.42)
			var at := pose * (extent.position + extent.size * fraction + pleat)
			points.append(at)
			uv.append((source.position + source.size * fraction) / texture.get_size())
			colors.append(Color(tone, tone.a * (_visibility(at) if overlap else 1.0)))
			if x < GRID and y < GRID:
				var i := y * (GRID + 1) + x
				indices.append_array([i, i + 1, i + GRID + 1, i + 1, i + GRID + 2, i + GRID + 1])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colors,
		uv, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())

func _face(run: Run, fade: float) -> void:
	if run.folds == 3:
		_lantern(face, 0.59 * PUPPET_SCALE, true, run.time, 21.0)
		var drop := smoothstep(0.06, Run.UNMASK_TIME - 0.09, run.age) if run.phase == Run.Phase.UNMASK else 1.0
		var at := face.lerp(MASK_LANDING, drop) + Vector2(0, -58.0 * sin(drop * PI))
		var tone := Color.WHITE.lerp(Color("#746659"), drop)
		_draw_mask(at, MASK_SIZE * lerpf(1.0, 0.48, drop), lerpf(head.get_rotation(), 0.70, drop), tone)
		return
	var fold := float(run.folds)
	var flick := 1.0 - smoothstep(0.0, 0.19, absf(run.return_age - Run.RETURN_IMPACT))
	var angle := head.get_rotation()
	_draw_mask(face + Vector2(fold * 3.0, -fold * 1.5).rotated(angle) * PUPPET_SCALE, MASK_SIZE,
		angle + fold * 0.11 + flick * 0.07, Color(1.0, 1.0, 1.0, fade))
	for index in range(run.folds):
		var at := face + Vector2(6 + index * 2.0, 1 - index * 7.0).rotated(angle) * PUPPET_SCALE
		canvas.draw_polyline(PackedVector2Array([at - Vector2(6, 2).rotated(angle) * PUPPET_SCALE, at, at + Vector2(9, 4).rotated(angle) * PUPPET_SCALE]),
			Color(0.34, 0.18, 0.11, _visibility(at) * fade * 0.77), 1.2, true)

func _draw_mask(at: Vector2, extent: Vector2, angle: float, tone: Color) -> void:
	_draw_cutout(MASK, Rect2(Vector2.ZERO, MASK.get_size()),
		Rect2(-extent * 0.5, extent), Transform2D(angle, at), tone)

func _forecast(run: Run, sample: float) -> void:
	var floor := PackedVector2Array()
	for point in run.sleeve_shadow():
		floor.append(view.to_screen(point))
	if floor.size() < 3:
		return
	var locked := smoothstep(Run.LOCK_TIME - 0.07, Run.LOCK_TIME + 0.10, sample)
	var pulse := 0.5 + 0.5 * sin(sample * TAU / Model.BEAT)
	canvas.draw_colored_polygon(floor, Color(0.65, 0.12, 0.10, 0.23 + 0.18 * locked + 0.045 * pulse))
	floor.append(floor[0])
	canvas.draw_polyline(floor, Color(0.92, 0.35, 0.24, 0.44 + 0.28 * locked), 2.0, true)
	if locked > 0.0:
		var end := view.to_screen(run.target)
		var along := view.to_screen(run.sleeve_origin()).direction_to(end)
		var cross := along.orthogonal() * 21.0
		canvas.draw_polyline(PackedVector2Array([end + cross - along * 6.0, end,
			end - cross - along * 6.0]), Color(0.91, 0.45, 0.32, locked * 0.58), 2.0, true)

func _sleeves(run: Run, sample: float, fade: float) -> void:
	var returning := run.return_age >= 0.0 and run.return_age < Run.RETURN_IMPACT + 0.16
	for side in range(2):
		var hand := hands[side]
		var sign_x := -1.0 if side == 0 else 1.0
		if side == run.active_side and returning:
			_returning_sleeve(run, hand, sign_x)
		elif run.sleeve_left(side):
			var tail := hand + Vector2(44.0 * sign_x, 122) * PUPPET_SCALE
			if side == run.active_side and run.fighting():
				_attack_sleeve(run, hand, sample, tail, fade)
			else:
				_ribbon(hand, hand + Vector2(26.0 * sign_x, 70), tail + Vector2(-45.0 * sign_x, -10),
					tail, 23 * PUPPET_SCALE, 23 * PUPPET_SCALE, fade * 0.9)
		else:
			var remnant := hand + Vector2(10.0 * sign_x, 24)
			_ribbon(hand, hand + Vector2(1, 9), remnant - Vector2(0, 4), remnant, 14 * PUPPET_SCALE, 7, fade * 0.78)

func _attack_sleeve(run: Run, hand: Vector2, sample: float, resting: Vector2, fade: float) -> void:
	var travel := smoothstep(Run.LOCK_TIME, Run.WHITE_EDGE, sample)
	var tip := view.to_screen(run.impact_tip())
	var release := Run.CONTACT + Model.WINDOW
	var strike := smoothstep(release, release + 0.065, sample)
	var retreat := smoothstep(release + 0.065, Run.CONTACT + 0.68, sample)
	var at := resting.lerp(tip.lerp(view.to_screen(run.target), strike), travel * (1.0 - retreat))
	var side := -1.0 if run.active_side == 0 else 1.0
	var control := hand.lerp(at, 0.71) + Vector2(side * 28, -30 * travel)
	var follow_through := hand + Vector2(side * 40, lerpf(65.0, 52.0, travel))
	_ribbon(hand, follow_through, control, at, 20 * PUPPET_SCALE, 20 + 14 * travel, fade)
	var forming := smoothstep(Run.WHITE_EDGE, Run.CONTACT - Model.WINDOW, sample)
	var folded := 1.0 if run.can_parry(sample) else forming * 0.32 * (1.0 - retreat)
	if not run.settled and folded > 0.01:
		_fold(at, control.direction_to(at), folded, false)

func _returning_sleeve(run: Run, hand: Vector2, side: float) -> void:
	var time := run.return_age
	var end := face if run.folds < 3 or run.phase == Run.Phase.UNMASK else hand
	var catch_at := view.to_screen(run.impact_tip())
	var across := clampf((time - Run.FREEZE) / (Run.RETURN_IMPACT - Run.FREEZE), 0.0, 1.0)
	var reverse := smoothstep(0.0, 1.0, across)
	var sway := sin(reverse * PI)
	var at := catch_at.lerp(end, reverse) + Vector2(side * 118, -112) * sway
	var c1 := hand + Vector2(side * (28 + sway * 76), -22 - sway * 67)
	var c2 := hand.lerp(at, 0.76) + Vector2(side * (24 + sway * 70), -34 - sway * 48)
	var fade := 1.0 - smoothstep(Run.RETURN_IMPACT + 0.026, Run.RETURN_IMPACT + 0.16, time)
	_ribbon(hand, c1, c2, at, 30 * PUPPET_SCALE, 35 - reverse * 15.0, fade, true)
	if across < 0.85:
		_fold(at, c2.direction_to(at), fade * (1.0 - across * 0.65), true)
	if time < 0.16:
		var player := view.to_screen(run.return_from) - Vector2(0, 16)
		var color: Color = [Color("#abe0ad"), GOLD, Color("#d8baf4")][run.return_instrument]
		for index in range(3):
			var line := PackedVector2Array()
			for n in range(9):
				var u := float(n) / 8.0
				line.append(player.lerp(at, u) + Vector2(0, sin(u * PI) * (-7 - 5 * index)))
			canvas.draw_polyline(line, Color(color, (1.0 - time / 0.16) * 0.86), 2.0 - index * 0.3, true)

func _ribbon(start: Vector2, c1: Vector2, c2: Vector2, end: Vector2,
		base_width: float, tip_width: float, alpha: float, returning := false) -> void:
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	const SEGMENTS := 23
	for i in range(SEGMENTS + 1):
		var t := float(i) / SEGMENTS
		var tangent := start.bezier_derivative(c1, c2, end, t)
		var normal := tangent.normalized().orthogonal() if tangent.length_squared() > 0.01 else Vector2.RIGHT
		var at := start.bezier_interpolate(c1, c2, end, t)
		var width := lerpf(base_width, tip_width, t) + sin(t * PI) * 12.0
		a.append(at + normal * width)
		b.append(at - normal * width)
	for i in range(SEGMENTS):
		var u := float(i) / SEGMENTS
		var v := float(i + 1) / SEGMENTS
		var light := 0.88 + 0.08 * cos(u * TAU + 0.8)
		var tone := Color(light, light * 0.89, light * 0.85, alpha)
		var colors := PackedColorArray([tone, tone, tone])
		canvas.draw_primitive(PackedVector2Array([a[i], b[i], a[i + 1]]), colors,
			PackedVector2Array([Vector2(u, 0), Vector2(u, 1), Vector2(v, 0)]), WEAVE)
		canvas.draw_primitive(PackedVector2Array([a[i + 1], b[i], b[i + 1]]), colors,
			PackedVector2Array([Vector2(v, 0), Vector2(u, 1), Vector2(v, 1)]), WEAVE)
	var rim := Color(1.0, 0.73, 0.35, alpha * (0.96 if returning else 0.38))
	canvas.draw_polyline(a, rim, 3.2 if returning else 1.2, true)
	canvas.draw_polyline(b, Color(rim, rim.a * 0.66), 1.45, true)

func _fold(at: Vector2, forward: Vector2, amount: float, returning: bool) -> void:
	var across := forward.orthogonal()
	var width := 35.0
	var length := lerpf(8, 43, amount)
	var shape := PackedVector2Array([at - across * width - forward * 10, at + across * width - forward * 10,
		at + across * 24 + forward * length * 0.62, at + across * 7 + forward * length,
		at - across * 27 + forward * length * 0.72])
	var tone := Color("#f0d39c").lerp(WHITE, amount)
	canvas.draw_colored_polygon(shape, tone)
	canvas.draw_polyline(PackedVector2Array([shape[0], shape[1], shape[2], shape[3], shape[4], shape[0]]),
		GOLD if returning else Color("#c19c66"), 1.7, true)
	canvas.draw_line(shape[0], shape[3], Color("#cbab7a"), 1.25, true)

func _companions(run: Run) -> void:
	var bow := run.bow_weight()
	var strike := 0.0
	if run.fighting():
		strike = 1.0 - smoothstep(0.0, 0.17, absf(run.age - Run.CONTACT))
	elif run.phase == Run.Phase.CODA:
		strike = 1.0 - smoothstep(0.0, 0.15, fposmod(run.age, Model.BEAT))
	traveler.rehearsal_wayfarer(paper_people.to_world(Vector2(328, 718)), 0.0, true, strike, bow, 1.0, false)
	drummer.drummer(paper_people.to_world(Vector2(944, 717)), 0.0, strike, bow, -1.0, true)

func _lantern(at: Vector2, scale: float, lit: bool, time: float, cord := 42.0) -> void:
	var light := 0.96 + sin(time * 2.8 + at.x) * 0.04
	if lit:
		_glow(at, Vector2(77, 67) * scale, Color(1.0, 0.47, 0.15, light * 0.46))
	var frame := Color("#ce7d36") if lit else Color("#67483d")
	var shade := Color("#ffc55d") if lit else Color("#3d342c")
	canvas.draw_line(at - Vector2(0, cord) * scale, at - Vector2(0, 17) * scale, frame.darkened(0.28), 1.4, true)
	canvas.draw_set_transform(at, 0.0, Vector2.ONE * scale)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-9, -17), Vector2(9, -17), Vector2(15, -10),
		Vector2(15, 10), Vector2(8, 16), Vector2(-8, 16), Vector2(-15, 10), Vector2(-15, -10)]), frame)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-8, -14), Vector2(8, -14), Vector2(12, -8),
		Vector2(12, 8), Vector2(7, 13), Vector2(-7, 13), Vector2(-12, 8), Vector2(-12, -8)]), shade)
	for rib: float in [-6.0, 0.0, 6.0]:
		canvas.draw_arc(Vector2(rib, 0), 7.0, -1.31, 1.31, 8, frame, 0.8, true)
	canvas.draw_line(Vector2(-8, -17), Vector2(8, -17), frame.lightened(0.3), 1.4, true)
	canvas.draw_line(Vector2(0, 15), Vector2(0, 26), frame, 2.0, true)
	canvas.draw_set_transform(Vector2.ZERO)

func _shards(at: Vector2, travel: float, color: Color) -> void:
	var alpha := 1.0 - smoothstep(0.36, 1.0, travel)
	for index in range(10):
		var angle := TAU * index / 10.0 + 0.22
		var direction := Vector2.from_angle(angle)
		var point := at + direction * (10 + 80.0 * travel)
		canvas.draw_colored_polygon(PackedVector2Array([point + direction * 8, point + direction.orthogonal() * 3,
			point - direction * 5, point - direction.orthogonal() * 2]), Color(color, alpha * 0.88))

func _glow(at: Vector2, radii: Vector2, color: Color) -> void:
	canvas.draw_texture_rect(halo, Rect2(at - radii, radii * 2.0), false, color)

func _halo_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.28, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.43), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
