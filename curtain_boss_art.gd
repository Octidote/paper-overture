extends RefCounted

const Run = preload("res://curtain_boss.gd")
const Model = preload("res://stage_model.gd")
const StageProjection = preload("res://stage_projection.gd")
const ForestView = preload("res://forest_projection.gd")
const ForestArt = preload("res://forest_art.gd")
const RehearsalArt = preload("res://rehearsal_art.gd")
const SleeveArt = preload("res://boss_sleeve_art.gd")
const RevealArt = preload("res://boss_reveal_art.gd")
const STAGE = preload("res://assets/boss-stage.png")
const PUPPET = preload("res://assets/boss-front-puppet.png")
const MASK = preload("res://assets/boss-mask.png")
const WEAVE = preload("res://assets/boss-weave.png")

const SIZE := Vector2(1250, 780)
const STAGE_DROP := 36.0
const WAIST := Vector2(625, 219 + STAGE_DROP)
const RAIL_TOP := 214.0
const HEADER_TOP_Y := 37.0
const UPPER_WALL_Y := 90.0
const LOWERED_STAGE_START_Y := 100.0
const FLOOR_REAR_Y := 247.0
const SOURCE_FLOOR_FRONT_Y := 576.0
const FLOOR_FRONT_Y := 523.0
const FORECOURT_Y := 650.0
const FLOOR_WIDTH_SCALE := 0.88
const SIDE_BORDER := 60.0
const PUPPET_SCALE := 1.04
const MASK_SIZE := Vector2(39, 49) * PUPPET_SCALE
const CUFF_EDGE := [Vector2(-14, 0), Vector2(-9, -10), Vector2(9, -10),
	Vector2(14, 0), Vector2(9, 10), Vector2(-9, 10)]
const MASK_EDGE := [Vector2(0.49, 0.060), Vector2(0.66, 0.082), Vector2(0.783, 0.173),
	Vector2(0.838, 0.31), Vector2(0.814, 0.47), Vector2(0.715, 0.67),
	Vector2(0.610, 0.798), Vector2(0.495, 0.89), Vector2(0.381, 0.798),
	Vector2(0.277, 0.66), Vector2(0.185, 0.49), Vector2(0.133, 0.35),
	Vector2(0.156, 0.225), Vector2(0.258, 0.127), Vector2(0.378, 0.074)]
const MASK_RELEASE_TIME := 0.16
const MASK_REST_SCALE := Vector2(0.96, 0.26)
const ROBE_TOP := 135.0
const WAIST_SEAM := 520.0
const ROBE_WIDTH := 618.0
const ROBE_COLUMNS := 11
const SKIRT_ROWS := [WAIST_SEAM, 580.0, 650.0, 730.0, 815.0, 900.0, 990.0, 1080.0, 1177.0]
const SKIRT_FOLLOW := [1.0, 0.89, 0.76, 0.61, 0.45, 0.30, 0.16, 0.06, 0.0]
const BOOTS := [Rect2(135, 1171, 136, 51), Rect2(360, 1171, 119, 63)]
const BOOT_PIVOTS := [Vector2(204, 1214), Vector2(418, 1230)]
const FLOOR_SCALE := 0.82
const ANKLE_DROP := (1214.0 - 433.0) * 0.220 * PUPPET_SCALE
const ROBE_PIVOT := Vector2(274, 433)
const HEAD_REGION := Rect2(656, 4, 469, 497)
const HEAD_PIVOT := Vector2(864, 348)
const FACE_CENTER := Vector2(848, 268)
const FACE_PAPER_EDGE := [Vector2(795, 235), Vector2(795, 252), Vector2(798, 270),
	Vector2(802, 289), Vector2(809, 307), Vector2(818, 324), Vector2(826, 335)]
const ARM_REGIONS := [Rect2(610, 500, 577, 383), Rect2(630, 883, 616, 361)]
const ARM_PIVOTS := [Vector2(1082, 578), Vector2(725, 956)]
const CUFFS := [Vector2(754, 686), Vector2(1060, 982)]
const REVEAL_ARM_ROWS := [-0.28, 0.0, 0.25, 0.5, 0.75, 1.02]
const ROBE_SCALE := 0.220 * PUPPET_SCALE
const HEAD_SCALE := 0.194 * PUPPET_SCALE
const ARM_SCALE := 0.224 * PUPPET_SCALE
const SHOULDERS := [Vector2(186, 267), Vector2(421, 252)]
const NECK := (Vector2(289, 198) - ROBE_PIVOT) * ROBE_SCALE
const FACE_OFFSET := (FACE_CENTER - HEAD_PIVOT) * HEAD_SCALE
const GOLD := Color("#ffd080")
const WHITE := Color("#fff5da")
const INK_RED := Color("#c23e2b")
const RED_EDGE := Color("#f18f5b")

var canvas: Node2D
var view: StageProjection
var paper_people := ForestView.new()
var traveler: ForestArt
var drummer: RehearsalArt
var sleeve_art: SleeveArt
var halo := _halo_texture()
var puppet: Transform2D
var head: Transform2D
var arms: Array[Transform2D] = [Transform2D.IDENTITY, Transform2D.IDENTITY]
var reveal_arm_bands: Array[Array] = []
var hands: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var cloth_angles: Array[float] = [0.0, 0.0]
var face := Vector2.ZERO
var reveal_age := -1.0
var rail_hands := 0.0
var bow := 0.0
var size_scale := 1.0
var stage_presence := 0.0
var ground_feet := Vector2.ZERO
var lifted_feet := Vector2.ZERO
var step_axis := Vector2.RIGHT
var step_cycle := 0.0
var step_amount := 0.0
var skirt := Transform2D.IDENTITY
var upper_robe: RobeMesh
var lower_robe: RobeMesh
var player_clearance := Vector2.ZERO
var stage_vertices := PackedVector2Array()
var stage_uv := PackedVector2Array()
var stage_indices := PackedInt32Array()
var ambient := Color.WHITE
var key_center := Vector2.ZERO
var key_radii := Vector2.ONE
var key_strength := 0.0
var key_tone := Color.WHITE
var mask_release := Transform2D.IDENTITY
var traveler_seat := _stage_point(Vector2(328, 718))
var drummer_seat := _stage_point(Vector2(944, 717))

class RobeMesh:
	var local_points := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()

func _init(target: Node2D, projection: StageProjection, font: Font) -> void:
	canvas = target
	view = projection
	traveler = ForestArt.new(canvas, paper_people)
	drummer = RehearsalArt.new(canvas, paper_people, font)
	sleeve_art = SleeveArt.new(canvas)
	_build_stage_mesh()
	_build_reveal_arms()
	var upper_rows: Array[float] = []
	for row in range(9):
		upper_rows.append(lerpf(ROBE_TOP, WAIST_SEAM, row / 8.0))
	upper_robe = _build_robe_mesh(upper_rows)
	lower_robe = _build_robe_mesh(SKIRT_ROWS)

static func stage_projection() -> StageProjection:
	return StageProjection.new(_stage_point(Vector2(167, FLOOR_REAR_Y)),
		_stage_point(Vector2(1079, FLOOR_REAR_Y)), _stage_point(Vector2(1190, SOURCE_FLOOR_FRONT_Y)),
		_stage_point(Vector2(61, SOURCE_FLOOR_FRONT_Y)))

static func _stage_point(source: Vector2) -> Vector2:
	var taper := smoothstep(UPPER_WALL_Y, RAIL_TOP, source.y)
	var width_scale := lerpf(1.0, FLOOR_WIDTH_SCALE, taper)
	var center_x := SIZE.x * 0.5
	var inset := center_x + (SIDE_BORDER - center_x) * width_scale
	var x := center_x + (source.x - center_x) * width_scale
	# Stretch the dark side walls to keep the entire backdrop filled.
	if source.x < SIDE_BORDER:
		x = source.x * inset / SIDE_BORDER
	elif source.x > SIZE.x - SIDE_BORDER:
		x = SIZE.x - (SIZE.x - source.x) * inset / SIDE_BORDER
	var y := source.y
	if y > SOURCE_FLOOR_FRONT_Y:
		y = remap(y, SOURCE_FLOOR_FRONT_Y, SIZE.y, FLOOR_FRONT_Y, SIZE.y)
	elif y > FLOOR_REAR_Y:
		y = remap(y, FLOOR_REAR_Y, SOURCE_FLOOR_FRONT_Y, FLOOR_REAR_Y, FLOOR_FRONT_Y)
	if y >= LOWERED_STAGE_START_Y and y <= FLOOR_FRONT_Y:
		y += STAGE_DROP
	elif y > HEADER_TOP_Y and y < LOWERED_STAGE_START_Y:
		y = remap(y, HEADER_TOP_Y, LOWERED_STAGE_START_Y, HEADER_TOP_Y, LOWERED_STAGE_START_Y + STAGE_DROP)
	elif y > FLOOR_FRONT_Y and y < FORECOURT_Y:
		y = remap(y, FLOOR_FRONT_Y, FORECOURT_Y, FLOOR_FRONT_Y + STAGE_DROP, FORECOURT_Y)
	return Vector2(x, y)

func _build_stage_mesh() -> void:
	var columns := [0.0, SIDE_BORDER, SIZE.x - SIDE_BORDER, SIZE.x]
	var rows := [0.0, HEADER_TOP_Y, UPPER_WALL_Y, LOWERED_STAGE_START_Y]
	# Spread the taper above the railing so the rails and posts below it keep their shape.
	for step in range(1, 12):
		rows.append(lerpf(UPPER_WALL_Y, RAIL_TOP, step / 12.0))
	# Place a mesh row where the lowered front apron rejoins the spectator seats.
	var forecourt_source_y := remap(FORECOURT_Y, FLOOR_FRONT_Y, SIZE.y, SOURCE_FLOOR_FRONT_Y, SIZE.y)
	rows.append_array([RAIL_TOP, FLOOR_REAR_Y, SOURCE_FLOOR_FRONT_Y, forecourt_source_y, SIZE.y])
	rows.sort()
	for row in range(rows.size()):
		for column in range(columns.size()):
			var source := Vector2(columns[column], rows[row])
			stage_vertices.append(_stage_point(source))
			stage_uv.append(source / SIZE)
			if row < rows.size() - 1 and column < columns.size() - 1:
				var index := row * columns.size() + column
				var below := index + columns.size()
				stage_indices.append_array([index, index + 1, below, index + 1, below + 1, below])

func _build_robe_mesh(rows: Array) -> RobeMesh:
	var mesh := RobeMesh.new()
	var texture_size := PUPPET.get_size()
	for row in range(rows.size()):
		for column in range(ROBE_COLUMNS):
			var source := Vector2(ROBE_WIDTH * column / (ROBE_COLUMNS - 1), rows[row])
			mesh.local_points.append((source - ROBE_PIVOT) * ROBE_SCALE)
			mesh.uv.append(source / texture_size)
			if row < rows.size() - 1 and column < ROBE_COLUMNS - 1:
				var at := row * ROBE_COLUMNS + column
				var below := at + ROBE_COLUMNS
				mesh.indices.append_array([at, at + 1, below, at + 1, below + 1, below])
	return mesh

func paint(run: Run, fraction: float) -> void:
	var sample := run.time + fraction
	var attack_age := sample - run.attack_at
	reveal_age = minf(run.age + fraction, Run.INTRO_TIME) if run.phase == Run.Phase.REVEAL else -1.0
	rail_hands = 1.0 if run.phase in [Run.Phase.AWAIT_CHALLENGE, Run.Phase.READY] else 0.0
	if run.fighting() and run.action == Run.Action.ENTER:
		rail_hands = 1.0 - smoothstep(0.0, 0.15, attack_age)
	bow = _bow_amount(run, sample)
	var mask_age := run.time - run.unmask_at
	if mask_age >= MASK_RELEASE_TIME and mask_age < Run.MASK_LAND_TIME:
		var release_at := run.unmask_at + MASK_RELEASE_TIME
		_pose(run, release_at, release_at - run.attack_at)
		mask_release = _peeling_mask(_mask_drop_side(run), MASK_RELEASE_TIME)
	_pose(run, sample, attack_age)
	_paint_stage_light(run, attack_age)
	_draw_mask_on_stage(run, mask_age)
	if stage_presence > 0.0:
		_draw_foot_shadow(run, sample)
	if run.fighting():
		if run.attack == Run.Attack.SWEEP:
			_sweep_forecast(run, attack_age)
			if run.action == Run.Action.STRIKE:
				_sweep_trail(run, attack_age)
		elif run.action == Run.Action.WINDUP and attack_age >= Run.PAPER_LOCK:
			_paper_forecast(run, attack_age)
	_companions(run)

func _paint_stage_light(run: Run, attack_age: float) -> void:
	var backdrop := Color("#daddd6")
	var source := Vector2(SIZE.x * 0.5 - 39.0, 99)
	var beam := Color("#d6b487")
	var wash := 0.0
	var open_weight := run.weak_edge_strength()
	ambient = Color("#d0c9bc")
	key_tone = Color("#fff3de")
	key_center = face
	key_radii = Vector2(52, 53)
	key_strength = 0.0

	if reveal_age >= 0.0:
		var fill := smoothstep(0.92, 1.40, reveal_age)
		backdrop = Color("#465459").lerp(backdrop, fill)
		ambient = Color("#243038").lerp(ambient, fill)
		key_tone = Color("#f7f7ff").lerp(key_tone, fill)
		key_strength = maxf(RevealArt.mask_light(reveal_age), 0.48 * fill)
		key_radii = Vector2(43, 46).lerp(Vector2(99, 82), fill)
		wash = 0.18 * key_strength
	elif open_weight > 0.0:
		var buckle := run.phase == Run.Phase.SLEEVES
		ambient = Color("#b9b2a6")
		key_center = hands[run.active_side] if buckle else face
		key_radii = Vector2(46, 39) if buckle else Vector2(52, 50)
		key_tone = Color("#ffe0a2") if buckle else Color("#fff9ed")
		beam = Color("#eec483") if buckle else Color("#d8d8bb")
		source.x = lerpf(SIZE.x * 0.5, key_center.x, 0.58) - 21.0
		key_strength = lerpf(0.68, 1.0, open_weight)
		wash = 0.25 * key_strength
	elif run.fighting() and run.action in [Run.Action.WINDUP, Run.Action.STRIKE, Run.Action.RECOVER]:
		var sweep := run.attack == Run.Attack.SWEEP
		var side := 0 if sweep else 1
		var windup := Run.SWEEP_WINDUP if sweep else Run.PAPER_WINDUP
		var linger := 1.0
		if run.action == Run.Action.RECOVER:
			linger = 1.0 - smoothstep(0.0, Run.RECOVER_TIME, run.time - run.action_at)
		elif run.action == Run.Action.STRIKE:
			linger = lerpf(1.0, 0.38, smoothstep(windup, windup + 0.27, attack_age))
		key_strength = smoothstep(-0.02, windup * 0.47, attack_age) * linger
		key_center = arms[side].origin.lerp(hands[side], 0.64)
		key_radii = Vector2(127, 84) if sweep else Vector2(112, 79)
		source = _stage_point(Vector2(259 if sweep else 986, 100))
		beam = Color("#dca779")
		key_tone = Color("#fff0d5")
		ambient = ambient.lerp(Color("#777d83"), key_strength * 0.72)
		wash = 0.26 * key_strength

	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), stage_indices, stage_vertices,
		PackedColorArray([backdrop]), stage_uv, PackedInt32Array(), PackedFloat32Array(), STAGE.get_rid())
	if wash > 0.0:
		var spread := 0.47 if open_weight > 0.0 else 0.68
		_light_beam(source, key_center, key_radii.x * spread, Color(beam, wash))
		_glow(key_center, key_radii * 1.26, Color(beam, wash * 0.84))
		if stage_presence > 0.5 and run.fighting():
			var landing := Vector2(key_center.x, ground_feet.y + 7)
			_glow(landing, Vector2(key_radii.x * 1.14, 30), Color(beam, wash * 0.77))
	for index in range(8):
		var at := _stage_point(Vector2(284 + 97.0 * index, 123))
		var lit := run.phase in [Run.Phase.REVEAL, Run.Phase.AWAIT_CHALLENGE, Run.Phase.READY, Run.Phase.MASK] and index % 3 == 0
		var level := 1.0 if lit else 0.0
		if reveal_age >= 0.0:
			var lift := 0.98 + 0.025 * index
			level *= smoothstep(lift, lift + 0.23, reveal_age)
		var cord := 28.0 if index >= 2 and index <= 5 else 42.0
		_lantern(at, 1.0, level, run.time, cord)

func _light_beam(source: Vector2, target: Vector2, width: float, tone: Color) -> void:
	var axis := source.direction_to(target).orthogonal()
	var transparent := Color(tone, 0.0)
	var core := Color(tone, tone.a * 0.43)
	for side: float in [-1.0, 1.0]:
		var edge := axis * side
		var points := PackedVector2Array([source, source + edge * width * 0.13,
			target + edge * width, target])
		canvas.draw_polygon(points, PackedColorArray([core, transparent, transparent, tone]))

func _key_at(at: Vector2) -> float:
	var distance := ((at - key_center) / key_radii).length()
	return key_strength * (1.0 - smoothstep(0.12, 1.0, distance))

func _puppet_tone(at: Vector2) -> Color:
	return ambient.lerp(key_tone, _key_at(at))

func draw_boss(run: Run) -> void:
	var fade := 1.0
	if run.phase == Run.Phase.CODA:
		fade = 1.0 - smoothstep(0.0, Run.DEFEAT_TIME, run.age)
	elif run.phase == Run.Phase.WON:
		fade = 0.0
	if fade > 0.0:
		if stage_presence > 0.0:
			_draw_boots(fade * stage_presence)
			_draw_robe_mesh(lower_robe, fade * stage_presence, true)
		_sleeves(run, fade)
		_body(fade)
	_face(run, fade)

func in_front_of(player: Vector2) -> bool:
	return stage_presence > 0.50 and ground_feet.y > view.to_screen(player).y

func aim_anchor(run: Run, stamp: float) -> Vector2:
	bow = _bow_amount(run, stamp)
	_pose(run, stamp, stamp - run.attack_at)
	return hands[run.active_side] if run.phase == Run.Phase.SLEEVES else face

func _draw_foot_shadow(run: Run, sample: float) -> void:
	var lift := ground_feet.distance_to(lifted_feet)
	var landing := sample - run.landed_at
	canvas.draw_set_transform(ground_feet, 0.0, Vector2(1.0, 0.31))
	canvas.draw_circle(Vector2.ZERO, lerpf(42.0, 36.0, clampf(lift / 30.0, 0.0, 1.0)),
		Color(0.04, 0.08, 0.07, stage_presence * 0.74), true, -1.0, true)
	canvas.draw_set_transform(Vector2.ZERO)
	if landing >= 0.0 and landing < 0.27:
		_landing_dust(view.to_screen(Run.LANDING), landing)

func _landing_dust(at: Vector2, age: float) -> void:
	var travel := 1.0 - pow(1.0 - clampf(age / 0.27, 0.0, 1.0), 2.0)
	var alpha := 1.0 - smoothstep(0.06, 0.27, age)
	canvas.draw_set_transform(at, 0.0, Vector2(1.0, 0.23))
	canvas.draw_arc(Vector2.ZERO, 38.0 + 40.0 * travel, 0.16, PI - 0.16, 24,
		Color(0.69, 0.57, 0.42, 0.68 * alpha), 1.8, true)
	canvas.draw_set_transform(Vector2.ZERO)
	for index in range(10):
		var side := -1.0 if index % 2 == 0 else 1.0
		var grain := float(index) / 9.0
		var point := at + Vector2(side * (17.0 + (46.0 + grain * 38.0) * travel),
			(6.0 + grain * 10.0) * travel - 5.5 * sin(travel * PI))
		var chip := PackedVector2Array([point + Vector2(-5, 1), point + Vector2(-1, -2),
			point + Vector2(5, -1), point + Vector2(2, 2)])
		canvas.draw_colored_polygon(chip, Color(0.77, 0.61, 0.43, alpha * lerpf(0.75, 0.34, grain)))

func _draw_boots(fade: float) -> void:
	for index in range(2):
		var side := -1.0 if index == 0 else 1.0
		var cycle := fposmod(step_cycle + float(index) * 0.5, 1.0)
		var swing := inverse_lerp(0.56, 1.0, cycle) if cycle > 0.56 else 0.0
		var stride := lerpf(12.0, -12.0, cycle / 0.56) if cycle <= 0.56 else lerpf(-12.0, 12.0, swing)
		var stride_offset := step_axis * stride * step_amount
		var height := sin(swing * PI) * 7.0 * step_amount
		var at := lifted_feet + Vector2(side * 22.0 * size_scale, float(index) * 2.0) + stride_offset - Vector2(0, height)
		_piece(BOOTS[index], BOOT_PIVOTS[index], ROBE_SCALE, Transform2D(side * 0.09,
			Vector2.ONE * size_scale, 0.0, at), fade)

func foreground(run: Run) -> void:
	if run.fighting() and run.attack == Run.Attack.PAPER:
		if run.action == Run.Action.WINDUP:
			var set := smoothstep(0.04, 0.24, run.time - run.attack_at)
			var direction := view.to_screen(run.paper_origin).direction_to(view.to_screen(run.paper_origin + run.paper_aim * 28.0))
			for lane in range(-1, 2):
				var packet := hands[1] - direction * (2.0 - lane * 1.8) + direction.orthogonal() * lane * 2.8
				_paper_cut(packet, direction.angle() + lane * 0.075, lane * 0.35 + 0.86, set * 0.85)
		for paper in run.papers:
			var at := view.to_screen(paper.at(run.time))
			var heading := at.direction_to(view.to_screen(paper.at(run.time + 0.02)))
			var travel := run.time - paper.launch
			var glint := 1.0 - smoothstep(0.045, 0.19, travel)
			_paper_cut(at, heading.angle(), travel * 15.0 + paper.lane * 0.60, 1.0, glint)
	for burst in run.bursts:
		_shards(view.to_screen(burst.at), clampf((run.time - burst.stamp) / Run.SHARD_TIME, 0.0, 1.0), Color("#e87351"), 5)
	if run.fighting() and run.time - run.guard_at < Run.GUARD_FEEDBACK_TIME:
		_guard_contact(run)
	var impact := run.time - run.last_impact
	if impact < 0.38:
		var tone := GOLD if run.on_beat_hit else (WHITE if run.impact_was_mask else RED_EDGE)
		var contact := view.to_screen(run.impact_point)
		var target := face if run.impact_was_mask else hands[run.active_side]
		var gleam := 1.0 - smoothstep(0.04, 0.23, impact)
		if gleam > 0.0:
			var middle := contact.lerp(target, 0.56) + Vector2(-13, -6)
			var ridge := PackedVector2Array([contact, middle, target, middle + Vector2(15, 4)])
			canvas.draw_colored_polygon(ridge, Color(tone, gleam * 0.35))
			canvas.draw_polyline(PackedVector2Array([contact, middle, target]), Color(tone, gleam * 0.79), 2.0, true)
		_shards(target, impact / 0.38, tone, 6 if run.impact_was_mask else 8)
		if not run.impact_was_mask:
			var flight := Vector2(-21 if run.active_side == 0 else 21, -15) * smoothstep(0.0, 0.28, impact)
			_cuff_shape(target + flight, Color(tone, gleam), Color(Color("#653424"), gleam * 0.75))
	var hurt := 1.0 - smoothstep(0.0, 0.33, run.time - run.last_hurt)
	if hurt > 0.0:
		_shards(view.to_screen(run.position) - Vector2(0, 7), 1.0 - hurt, Color("#ee9770"))
	if reveal_age >= 0.0:
		RevealArt.curtain(canvas, reveal_age)
		RevealArt.fingers(canvas, reveal_age)
	else:
		RevealArt.curtain(canvas, Run.INTRO_TIME)

func _guard_contact(run: Run) -> void:
	var progress := clampf((run.time - run.guard_at) / Run.GUARD_FEEDBACK_TIME, 0.0, 1.0)
	var at := view.to_screen(run.guard_point)
	var ink := Color("#d3a07f")
	var ease_out := smoothstep(0.0, 1.0, progress)
	var opacity := 1.0 - smoothstep(0.17, 1.0, progress)
	var edge := PackedVector2Array([at + Vector2(-18 - 8 * ease_out, 4),
		at + Vector2(-7, -5), at, at + Vector2(8, -6), at + Vector2(20 + 8 * ease_out, 1)])
	canvas.draw_colored_polygon(PackedVector2Array([edge[0], edge[1], edge[3], edge[4],
		at + Vector2(3, 5)]), Color(Color("#4f2e25"), opacity))
	canvas.draw_polyline(edge, Color(ink, opacity), 2.5, true)
	for direction in [-1.0, 1.0]:
		var chip := at + Vector2(direction * (12.0 + ease_out * 22.0), 3.0 - sin(ease_out * PI) * 7.0)
		canvas.draw_colored_polygon(PackedVector2Array([chip + Vector2(-5, 0), chip + Vector2(2, -3),
			chip + Vector2(6, 1), chip + Vector2(-1, 3)]), Color(ink, opacity * 0.75))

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


func _bow_amount(run: Run, sample: float) -> float:
	if not run.fighting():
		return 0.0
	match run.action:
		Run.Action.RECOVER:
			return smoothstep(0.0, Run.RECOVER_TIME, sample - run.action_at)
		Run.Action.OPEN:
			return 1.0
		Run.Action.STAGGER:
			var extra := Model.BEAT if run.on_beat_hit else 0.0
			return 1.0 - smoothstep(0.16, 0.39 + extra, sample - run.last_impact)
	return 0.0


func _pose(run: Run, sample: float, attack_age: float) -> void:
	player_clearance = view.to_screen(run.position) - Vector2(0, 19)
	var entering := run.fighting() and run.action == Run.Action.ENTER
	var entry := clampf((sample - run.action_at) / Run.ENTRY_TIME, 0.0, 1.0) if entering else 1.0
	var onstage := run.landed_at < INF or entering
	stage_presence = smoothstep(0.16, 0.54, entry) if onstage else 0.0
	var crossing := sin(entry * PI) if entering else 0.0
	size_scale = lerpf(1.0, FLOOR_SCALE, smoothstep(0.0, 0.45, entry)) - crossing * 0.058 if onstage else 1.0
	var foot := Run.ENTRY_FROM.lerp(Run.LANDING, smoothstep(0.0, 1.0, entry)) if entering else run.foot_at(sample)
	ground_feet = view.to_screen(foot)
	lifted_feet = ground_feet - Vector2(0, crossing * 13.0)
	var motion := run.boss_motion if not entering else Vector2.DOWN
	step_amount = clampf(motion.length(), 0.0, 1.0)
	if entering:
		step_amount *= 1.0 - smoothstep(0.72, 1.0, entry)
	step_axis = ground_feet.direction_to(view.to_screen(foot + motion.normalized() * 20.0))
	if step_axis == Vector2.ZERO:
		step_axis = Vector2.RIGHT
	step_cycle = run.boss_stride / Run.STRIDE_DISTANCE if not entering else entry
	var sway := sin(step_cycle * TAU) * step_amount
	var stage_root := lifted_feet - Vector2(0, ANKLE_DROP * size_scale)
	var center := WAIST.lerp(stage_root, smoothstep(0.0, 0.62, entry)) if onstage else WAIST
	var stance := smoothstep(0.0, 0.6, entry) if entering else 1.0
	skirt = Transform2D(0.04 * sway, Vector2.ONE * size_scale, 0.0, center + Vector2(sway * 2.8, 0))

	var landing := sample - run.landed_at
	var plant := smoothstep(0.0, 0.044, landing) * (1.0 - smoothstep(0.065, 0.19, landing))
	center.y += 11.0 * plant
	step_amount *= 1.0 - 0.72 * plant
	var load := 0.0
	var tilt := sin(sample * 2.8) * 0.026 + sway * 0.022
	var reaching := -1
	var target := Vector2.ZERO
	var look := clampf(view.to_screen(run.position).x - ground_feet.x, -165.0, 165.0) / 165.0
	if run.fighting() and run.action in [Run.Action.WINDUP, Run.Action.STRIKE, Run.Action.CHANGE, Run.Action.RECOVER]:
		if run.attack == Run.Attack.SWEEP:
			var turn := smoothstep(Run.SWEEP_WINDUP, Run.SWEEP_END, attack_age)
			load = smoothstep(0.06, Run.SWEEP_LOCK, attack_age)
			load *= 1.0 - smoothstep(Run.SWEEP_END, Run.SWEEP_END + Run.RECOVER_TIME, attack_age)
			tilt += lerpf(0.22, -0.26, turn) * load * -run.sweep_order + run.sweep_direction.x * load * 0.11
			center += Vector2(run.sweep_direction.x * 13.0, 46.0) * load
			var brace := smoothstep(Run.SWEEP_LOCK, Run.SWEEP_LOCK + 0.19, attack_age)
			brace *= 1.0 - smoothstep(Run.SWEEP_WINDUP + 0.08, Run.SWEEP_END, attack_age)
			tilt -= run.sweep_order * brace * 0.13
			center.y += 10.0 * brace
			reaching = 0
			target = view.to_screen(run.sleeve_point(attack_age)) - Vector2(0, 8)
		else:
			load = smoothstep(0.10, Run.PAPER_WINDUP - 0.02, attack_age)
			load *= 1.0 - smoothstep(Run.PAPER_WINDUP + 0.02, Run.PAPER_WINDUP + 0.29, attack_age)
			tilt += (0.06 + run.paper_aim.x * 0.22) * load
			center += Vector2(run.paper_aim.x * 10.0, 25.0) * load
			var flick := sin(PI * smoothstep(Run.PAPER_WINDUP - 0.06, Run.PAPER_WINDUP + 0.19, attack_age))
			tilt += 0.11 * flick
			center += Vector2(run.paper_aim.x * 6.0, -5.0) * flick
			reaching = 1
			target = view.to_screen(run.paper_origin)
	var since_impact := sample - run.last_impact
	var recoil := sin(PI * smoothstep(0.0, 0.35, since_impact)) * (21.0 if run.on_beat_hit else 11.0)
	if run.on_beat_hit:
		recoil += 6.0 * sin(PI * smoothstep(0.27, 0.37 + Model.BEAT, since_impact))
	var tuck := (1.0 - stance) * 0.22
	center += Vector2(look * bow * 8.0, bow * 9.0 - recoil)
	tilt -= bow * look * 0.12
	if reveal_age >= 0.0:
		var effort := sin(PI * smoothstep(Run.CURTAIN_PULL_TIME, 1.17, reveal_age))
		center.y += 8.0 * effort
		tilt += 0.035 * effort
	puppet = Transform2D(tilt, Vector2(size_scale, size_scale * (1.0 - 0.07 * bow - 0.10 * load - 0.046 * plant)), 0.0, center)

	var weight := load * (1.0 - bow)
	var sleeves_open := smoothstep(0.45, 0.94, bow)
	for index in range(2):
		var side := -1.0 if index == 0 else 1.0
		var shoulder: Vector2 = puppet * ((SHOULDERS[index] - ROBE_PIVOT) * ROBE_SCALE)
		var offset: Vector2 = (CUFFS[index] - ARM_PIVOTS[index]) * ARM_SCALE
		var axis := offset.angle()
		var angle := tilt * 0.7 + (0.16 * bow + tuck) * -side
		angle += side * sleeves_open * (0.29 if run.phase == Run.Phase.MASK else 0.17)
		if index == run.guard_side:
			angle -= side * 0.20 * sin(PI * clampf((sample - run.guard_at) / Run.GUARD_FEEDBACK_TIME, 0.0, 1.0))
		var stretch := 1.0
		cloth_angles[index] = lerpf(0.27 + 0.075 * sway, -0.03 if index == run.active_side else 0.50, bow)
		cloth_angles[index] -= sleeves_open * (0.36 if run.phase == Run.Phase.MASK else 0.27)
		if index == reaching and weight > 0.0:
			var wrist := target
			if run.attack == Run.Attack.SWEEP:
				var reach_axis := shoulder.direction_to(target)
				var mirrored := Vector2(reach_axis.x * side, reach_axis.y)
				var cloth_turn := mirrored.angle() - SleeveArt.hem_offset(1.0, 0.0).angle()
				cloth_angles[index] = lerp_angle(cloth_angles[index], cloth_turn, weight)
				wrist -= SleeveArt.hem_offset(side, cloth_angles[index]) * size_scale
			var at_rest := shoulder + offset.rotated(angle) * size_scale
			var blended := at_rest.lerp(wrist, weight)
			angle = shoulder.direction_to(blended).angle() - axis
			stretch = shoulder.distance_to(blended) / (offset.length() * size_scale)
		arms[index] = Transform2D(angle + axis, Vector2(stretch, 1.0) * size_scale, 0.0, shoulder) * Transform2D(-axis, Vector2.ZERO)
		hands[index] = arms[index] * offset
	head = Transform2D(tilt * 0.58 + look * (0.14 + 0.13 * load) + 0.09 * bow - recoil * 0.011,
		Vector2.ONE * size_scale, 0.0, puppet * NECK)
	face = head * FACE_OFFSET


func _sweep_trail(run: Run, attack_age: float) -> void:
	var stop := 1.0 - smoothstep(Run.SWEEP_END - 0.055, Run.SWEEP_END, attack_age)
	for index in range(7):
		var end := maxf(Run.SWEEP_WINDUP, attack_age - (index + 1) * 0.016)
		var start := minf(Run.SWEEP_END, attack_age - index * 0.016)
		if start <= end:
			break
		var a := run.sleeve_point(start)
		var b := run.sleeve_point(end)
		var width := lerpf(17.0, 4.0, float(index) / 6.0)
		var outer := run.sweep_origin.direction_to(a) * width
		var inner := run.sweep_origin.direction_to(b) * width * 0.88
		var ribbon := _floor_points(PackedVector2Array([a + outer, b + inner, b - inner, a - outer]))
		var fade := stop * (1.0 - float(index) / 8.0)
		canvas.draw_colored_polygon(ribbon, Color(Color("#922b24"), fade * 0.54))
		canvas.draw_line(ribbon[0], ribbon[1], Color(Color("#e69a68"), fade * 0.74), 1.5, true)

func _sweep_forecast(run: Run, attack_age: float) -> void:
	if run.action not in [Run.Action.WINDUP, Run.Action.STRIKE, Run.Action.RECOVER, Run.Action.CHANGE]:
		return
	var fade := 1.0 - smoothstep(Run.SWEEP_END, Run.SWEEP_END + 0.16, attack_age)
	if fade <= 0.0:
		return
	var hazard := PackedVector2Array()
	for index in range(19):
		var point := run.sweep_at(index / 18.0)
		hazard.append(point + run.sweep_origin.direction_to(point) * Run.SLEEVE_RADIUS)
	var end := run.sweep_at(1.0)
	var end_normal := run.sweep_origin.direction_to(end)
	for index in range(1, 11):
		hazard.append(end + end_normal.rotated(run.sweep_order * PI * index / 10.0) * Run.SLEEVE_RADIUS)
	for index in range(17, -1, -1):
		var point := run.sweep_at(index / 18.0)
		hazard.append(point - run.sweep_origin.direction_to(point) * Run.SLEEVE_RADIUS)
	var start := run.sweep_at(0.0)
	var start_normal := run.sweep_origin.direction_to(start)
	for index in range(1, 10):
		hazard.append(start + start_normal.rotated(run.sweep_order * PI * (1.0 + index / 10.0)) * Run.SLEEVE_RADIUS)
	var area := _floor_points(hazard)
	var alpha := fade * smoothstep(0.0, 0.21, attack_age)
	canvas.draw_colored_polygon(area, Color(INK_RED, alpha * (0.30 if run.sweep_locked else 0.14)))
	area.append(area[0])
	canvas.draw_polyline(area, Color(RED_EDGE, alpha * (0.80 if run.sweep_locked else 0.41)), 2.1, true)
	if attack_age >= Run.SWEEP_WINDUP and attack_age <= Run.SWEEP_END:
		var spot := run.sleeve_point(attack_age)
		var contact := PackedVector2Array()
		for index in range(24):
			contact.append(spot + Vector2.from_angle(TAU * index / 24.0) * Run.SLEEVE_RADIUS)
		canvas.draw_colored_polygon(_floor_points(contact), Color(INK_RED, 0.60))

func _paper_forecast(run: Run, attack_age: float) -> void:
	var opacity := smoothstep(Run.PAPER_LOCK, Run.PAPER_LOCK + 0.08, attack_age)
	for lane in range(-1, 2):
		var direction := run.paper_direction(lane)
		var origin := run.paper_origin
		var length := minf(196.0, run.paper_distance(direction))
		for segment in range(3):
			var from := 12.0 + 60.0 * segment
			if from >= length:
				break
			var start := view.to_screen(origin + direction * from)
			var end := view.to_screen(origin + direction * minf(length, from + 44.0))
			canvas.draw_line(start, end, Color(RED_EDGE, opacity * (0.88 - 0.18 * segment)), 2.0 - 0.26 * segment, true)

func _paper_cut(at: Vector2, angle: float, spin: float, opacity: float, launch_glint := 0.0) -> void:
	if opacity <= 0.01:
		return
	var face_turn := cos(spin)
	canvas.draw_set_transform(at, angle, Vector2(1.0, 0.48 + absf(face_turn) * 0.52))
	var shape := PackedVector2Array([Vector2(-12, -7), Vector2(8, -7), Vector2(15, -2),
		Vector2(8, 7), Vector2(-10, 8), Vector2(-6, 0)])
	canvas.draw_colored_polygon(shape, Color(Color("#ce5940") if face_turn >= 0 else Color("#943126"), opacity))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(8, -7), Vector2(15, -2), Vector2(7, 2)]),
		Color(Color("#fabc83"), opacity * 0.83))
	canvas.draw_polyline(PackedVector2Array([shape[0], shape[1], shape[2], shape[3]]),
		Color(Color("#ffdb9c"), 0.85 * opacity), 1.1, true)
	if launch_glint > 0.0:
		canvas.draw_line(shape[0] + Vector2(-9, 0), shape[1], Color(Color("#ffd69f"), launch_glint * 0.83), 1.8, true)
	canvas.draw_set_transform(Vector2.ZERO)



func _body(fade: float) -> void:
	_draw_arm(0, fade)
	_draw_robe(fade)
	_draw_arm(1, fade)
	_piece(HEAD_REGION, HEAD_PIVOT, HEAD_SCALE, head, fade)

func _draw_arm(index: int, fade: float) -> void:
	var grip := RevealArt.arm_weight(reveal_age) if reveal_age >= 0.0 else rail_hands
	if grip < 1.0:
		_piece(ARM_REGIONS[index], ARM_PIVOTS[index], ARM_SCALE, arms[index], fade * (1.0 - grip))
	if grip > 0.0:
		var shoulder: Vector2 = puppet * ((SHOULDERS[index] - ROBE_PIVOT) * ROBE_SCALE)
		var resting := RevealArt.rail_weight(reveal_age) if reveal_age >= 0.0 else rail_hands
		_draw_reveal_arm(index, shoulder, _presentation_wrist(index), resting, fade * grip)

func _presentation_wrist(index: int) -> Vector2:
	if reveal_age >= 0.0:
		return RevealArt.wrist(index, reveal_age, hands[index])
	return hands[index].lerp(RevealArt.rail_wrist(index), rail_hands)

func _build_reveal_arms() -> void:
	var texture_size := PUPPET.get_size()
	for index in range(2):
		var source: Rect2 = ARM_REGIONS[index]
		var origin: Vector2 = ARM_PIVOTS[index]
		var axis: Vector2 = CUFFS[index] - origin
		var forward := axis.normalized()
		var down := RevealArt.down_normal(forward)
		var crop := PackedVector2Array([source.position, Vector2(source.end.x, source.position.y),
			source.end, Vector2(source.position.x, source.end.y)])
		var bands: Array[Dictionary] = []
		for row in range(REVEAL_ARM_ROWS.size() - 1):
			var a: Vector2 = origin + axis * REVEAL_ARM_ROWS[row]
			var b: Vector2 = origin + axis * REVEAL_ARM_ROWS[row + 1]
			var cross := down * 420.0
			var strip := PackedVector2Array([a - cross, b - cross, b + cross, a + cross])
			for polygon in Geometry2D.intersect_polygons(crop, strip):
				var profile := PackedVector2Array()
				var uv := PackedVector2Array()
				for point in polygon:
					var delta := point - origin
					profile.append(Vector2(delta.dot(forward) / axis.length(), delta.dot(down) * ARM_SCALE))
					uv.append(point / texture_size)
				var triangles := Geometry2D.triangulate_polygon(polygon)
				if not triangles.is_empty():
					bands.append({"profile": profile, "uv": uv, "triangles": triangles})
		reveal_arm_bands.append(bands)

func _draw_reveal_arm(index: int, shoulder: Vector2, wrist: Vector2, resting: float, fade: float) -> void:
	var joint := RevealArt.elbow(shoulder, wrist)
	var upper := RevealArt.down_normal(shoulder.direction_to(joint))
	var lower := RevealArt.down_normal(joint.direction_to(wrist))
	for band: Dictionary in reveal_arm_bands[index]:
		var mesh := PackedVector2Array()
		var colors := PackedColorArray()
		for point: Vector2 in band.profile:
			var lengthwise := shoulder.lerp(joint, 2.0 * point.x) if point.x < 0.5 \
				else joint.lerp(wrist, 2.0 * point.x - 1.0)
			var across := upper.lerp(lower, smoothstep(0.25, 0.75, point.x)).normalized()
			var at := lengthwise + across * point.y * size_scale * 0.80
			mesh.append(at)
			colors.append(Color(_puppet_tone(at), fade))
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), band.triangles, mesh,
			colors, band.uv, PackedInt32Array(), PackedFloat32Array(), PUPPET.get_rid())
	RevealArt.draw_palm(canvas, index, joint, wrist, resting, fade, _puppet_tone(wrist))

func _draw_robe_mesh(mesh: RobeMesh, fade: float, lower: bool) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for index in range(mesh.local_points.size()):
		var local := mesh.local_points[index]
		var at := puppet * local
		if lower and index >= ROBE_COLUMNS:
			# The first row follows the same waist vertices as the upper robe.
			# Ease into the planted pose by the hem, where the boots stay anchored.
			@warning_ignore("integer_division")
			var row := index / ROBE_COLUMNS
			at = (skirt * local).lerp(at, SKIRT_FOLLOW[row])
		points.append(at)
		colors.append(Color(_puppet_tone(at), fade * _visibility(at)))
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), mesh.indices, points,
		colors, mesh.uv, PackedInt32Array(), PackedFloat32Array(), PUPPET.get_rid())

func _draw_robe(fade: float) -> void:
	if stage_presence >= 0.99:
		_draw_robe_mesh(upper_robe, fade, false)
		return
	var source := Rect2(0, ROBE_TOP, ROBE_WIDTH, WAIST_SEAM - ROBE_TOP)
	var extent := Rect2((source.position - ROBE_PIVOT) * ROBE_SCALE, source.size * ROBE_SCALE)
	var outline := PackedVector2Array([puppet * extent.position,
		puppet * Vector2(extent.end.x, extent.position.y), puppet * extent.end,
		puppet * Vector2(extent.position.x, extent.end.y)])
	# Only the robe sits behind the railing. The arms and animated cuffs can pass in front.
	var rail_y := lerpf(RAIL_TOP + STAGE_DROP, SIZE.y, stage_presence)
	var above_rail := PackedVector2Array([Vector2.ZERO, Vector2(SIZE.x, 0),
		Vector2(SIZE.x, rail_y), Vector2(0, rail_y)])
	var clipped := Geometry2D.intersect_polygons(outline, above_rail)
	if clipped.is_empty():
		return
	var vertices := clipped[0]
	var inverse := puppet.affine_inverse()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for point in vertices:
		uv.append(((inverse * point) / ROBE_SCALE + ROBE_PIVOT) / PUPPET.get_size())
		colors.append(Color(_puppet_tone(point), fade))
	canvas.draw_polygon(vertices, colors, uv, PUPPET)

func _piece(source: Rect2, pivot: Vector2, scale: float, pose: Transform2D, fade: float) -> void:
	var extent := Rect2((source.position - pivot) * scale, source.size * scale)
	_draw_cutout(PUPPET, source, extent, pose, Color(_puppet_tone(pose.origin), fade))

func _visibility(at: Vector2) -> float:
	return lerpf(0.21, 1.0, smoothstep(19.0, 65.0, at.distance_to(player_clearance)))

func _draw_cutout(texture: Texture2D, source: Rect2, extent: Rect2, pose: Transform2D, tone: Color) -> void:
	if not extent.grow(66.0).has_point(pose.affine_inverse() * player_clearance):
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
		for x in range(GRID + 1):
			var fraction := Vector2(x, y) / GRID
			var at := pose * (extent.position + extent.size * fraction)
			points.append(at)
			uv.append((source.position + source.size * fraction) / texture.get_size())
			colors.append(Color(tone, tone.a * _visibility(at)))
			if x < GRID and y < GRID:
				var i := y * (GRID + 1) + x
				indices.append_array([i, i + 1, i + GRID + 1, i + 1, i + GRID + 2, i + GRID + 1])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colors,
		uv, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())


func _face(run: Run, fade: float) -> void:
	var exposure := run.weak_edge_strength()
	var rim_width := lerpf(1.3, 4.0, exposure * exposure)
	if run.folds >= Run.MASK_FOLDS and run.phase != Run.Phase.MASK:
		var elapsed := run.time - run.unmask_at
		var empty_edge := smoothstep(0.025, 0.31, elapsed)
		if run.phase == Run.Phase.UNMASK:
			_glow(face + Vector2(11.0 * _mask_drop_side(run), 2), Vector2(34, 38),
				Color(0.95, 0.60, 0.25, empty_edge * (1.0 - smoothstep(0.32, 0.60, elapsed)) * 0.32))
		_draw_empty_face_edge(fade * empty_edge)
		if elapsed >= 0.0 and elapsed < MASK_RELEASE_TIME:
			_draw_loose_mask(_peeling_mask(_mask_drop_side(run), elapsed), Color.WHITE, 1.0)
		elif elapsed < Run.MASK_LAND_TIME and elapsed >= MASK_RELEASE_TIME:
			_draw_flying_mask(run, elapsed)
		if exposure > 0.0:
			var cuff := hands[run.active_side]
			_glow(cuff, Vector2(35, 29), Color(0.98, 0.59, 0.23, exposure * 0.36))
			var copper := Color("#77391e").lerp(Color("#cd8650"), exposure * 0.65)
			_cuff_shape(cuff, Color(GOLD.lerp(WHITE, exposure * exposure), exposure),
				copper, rim_width)
		return
	var angle := head.get_rotation()
	var extent := MASK_SIZE * lerpf(1.0, 1.12, bow)
	if exposure > 0.0:
		_glow(face, Vector2(40, 37), Color(0.96, 0.72, 0.41, exposure * 0.28))
	var face_tone := _puppet_tone(face)
	if run.fighting() and run.action in [Run.Action.WINDUP, Run.Action.STRIKE]:
		face_tone = face_tone.lerp(ambient, key_strength * 0.49)
	_draw_mask(face, extent, angle, Color(face_tone.lerp(WHITE, exposure), fade))
	if exposure > 0.0:
		var rim := PackedVector2Array()
		for point: Vector2 in MASK_EDGE:
			rim.append(face + ((point - Vector2(0.5, 0.5)) * (extent + Vector2(2, 2))).rotated(angle))
		rim.append(rim[0])
		canvas.draw_polyline(rim, Color("#4b281b"), rim_width + 2.4, true)
		canvas.draw_polyline(rim, Color(WHITE, exposure), rim_width, true)
	_draw_mask_creases(Transform2D(angle, face), run.folds, fade, run.time - run.last_impact)

func _draw_mask_creases(pose: Transform2D, folds: int, fade: float, impact_age := INF) -> void:
	for index in range(folds):
		var crease := Vector2(4.0 - 3.0 * index, -7.0 + index * 7.0)
		var line := PackedVector2Array([pose * (crease + Vector2(-12, -9)), pose * (crease + Vector2(-6, 1)),
			pose * crease, pose * (crease + Vector2(5, 7)), pose * (crease + Vector2(9, 8))])
		canvas.draw_polyline(line, Color(0.42, 0.19, 0.12, fade), 1.5, true)
		if index == folds - 1 and impact_age < 0.30:
			var flare := 1.0 - smoothstep(0.08, 0.30, impact_age)
			var flap := PackedVector2Array([line[0], line[1], line[2], line[3], pose * (crease + Vector2(10, -9) * flare)])
			canvas.draw_colored_polygon(flap, Color(WHITE, flare * 0.86))
			canvas.draw_polyline(line, Color("#54291f"), 2.0, true)

func _mask_drop_side(run: Run) -> float:
	return 1.0 if run.unmask_feet.x <= view.field.get_center().x else -1.0

func _mask_landing(run: Run) -> Vector2:
	var safe_floor := view.field.grow(-32.0)
	var landing := run.unmask_feet + Vector2(112.0 * _mask_drop_side(run), 18.0)
	return view.to_screen(landing.clamp(safe_floor.position, safe_floor.end))

func _peeling_mask(side: float, elapsed: float) -> Transform2D:
	var fold := smoothstep(0.0, MASK_RELEASE_TIME, elapsed)
	var pin := Vector2(-side * 11.0, -10.0)
	var flap := Transform2D(side * 0.22 * fold, Vector2(lerpf(1.0, 0.76, fold), 1.0),
		-side * 0.21 * fold, Vector2.ZERO)
	flap.origin = pin - flap * pin
	return Transform2D(head.get_rotation(), face) * flap

func _draw_flying_mask(run: Run, elapsed: float) -> void:
	var side := _mask_drop_side(run)
	var falling := inverse_lerp(MASK_RELEASE_TIME, Run.MASK_LAND_TIME, elapsed)
	var flip := cos(PI * falling)
	var face_width := maxf(0.13, absf(flip))
	var scale := mask_release.get_scale().lerp(MASK_REST_SCALE, smoothstep(0.48, 1.0, falling))
	scale.x *= face_width if flip >= 0.0 else -face_width
	var landing := _mask_landing(run)
	var at := mask_release.origin.lerp(landing, falling)
	at.y = lerpf(mask_release.origin.y, landing.y, falling * falling)
	var turn := lerp_angle(mask_release.get_rotation(), side * 0.18, falling) + side * 0.72 * sin(PI * falling)
	var pose := Transform2D(turn, scale, mask_release.get_skew() * (1.0 - falling), at)
	var back := smoothstep(0.45, 0.70, falling)
	_draw_loose_mask(pose, Color.WHITE.lerp(Color("#ad9275"), back), 1.0 - back)

func _draw_mask_on_stage(run: Run, elapsed: float) -> void:
	if elapsed < MASK_RELEASE_TIME:
		return
	var travel := clampf(inverse_lerp(MASK_RELEASE_TIME, Run.MASK_LAND_TIME, elapsed), 0.0, 1.0)
	var landing := _mask_landing(run)
	var shadow := view.to_screen(run.unmask_feet).lerp(landing, travel)
	canvas.draw_set_transform(shadow, 0.0, Vector2(1.0, 0.36))
	canvas.draw_circle(Vector2.ZERO, lerpf(17.0, 23.0, travel), Color(0.03, 0.06, 0.04, lerpf(0.16, 0.54, travel)),
		true, -1.0, true)
	canvas.draw_set_transform(Vector2.ZERO)
	if elapsed >= Run.MASK_LAND_TIME:
		var settle := clampf(inverse_lerp(Run.MASK_LAND_TIME, Run.UNMASK_TIME, elapsed), 0.0, 1.0)
		var bounce := 8.0 * sin(PI * settle) * (1.0 - settle)
		var side := _mask_drop_side(run)
		var pose := Transform2D(side * (0.18 - 0.048 * bounce), MASK_REST_SCALE * Vector2(-1, 1),
			0.0, landing - Vector2(0, bounce))
		_draw_loose_mask(pose, Color("#ad9275"), 0.0)

func _draw_loose_mask(pose: Transform2D, tone: Color, cracks: float) -> void:
	_draw_cutout(MASK, Rect2(Vector2.ZERO, MASK.get_size()), Rect2(-MASK_SIZE * 0.5, MASK_SIZE), pose, tone)
	if cracks > 0.01:
		_draw_mask_creases(pose, Run.MASK_FOLDS, cracks)

func _cuff_shape(at: Vector2, edge_color: Color, fill: Color, width := 2.3) -> void:
	var edge := PackedVector2Array()
	for point: Vector2 in CUFF_EDGE:
		edge.append(at + point)
	canvas.draw_colored_polygon(edge, fill)
	edge.append(edge[0])
	canvas.draw_polyline(edge, Color("#4b281b").lerp(Color.TRANSPARENT, 1.0 - edge_color.a), width + 2.3, true)
	canvas.draw_polyline(edge, edge_color, width, true)
	canvas.draw_circle(at, 3.2, Color(WHITE, edge_color.a), true, -1.0, true)

func _draw_empty_face_edge(fade: float) -> void:
	# The atlas already contains the dark opening. Trace only its inner paper edge.
	var edge := PackedVector2Array()
	for point: Vector2 in FACE_PAPER_EDGE:
		edge.append(head * ((point - HEAD_PIVOT) * HEAD_SCALE))
	canvas.draw_polyline(edge, Color(0.98, 0.49, 0.19, fade * 0.30), 3.4, true)
	canvas.draw_polyline(edge, Color(1.0, 0.78, 0.43, fade * 0.85), 1.25, true)

func _draw_mask(at: Vector2, extent: Vector2, angle: float, tone: Color) -> void:
	_draw_cutout(MASK, Rect2(Vector2.ZERO, MASK.get_size()),
		Rect2(-extent * 0.5, extent), Transform2D(angle, at), tone)


func _floor_points(world: PackedVector2Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in world:
		points.append(view.to_screen(point))
	return points

func _sleeves(run: Run, fade: float) -> void:
	for side in range(2):
		var sign_x := -1.0 if side == 0 else 1.0
		var pose := RevealArt.arm_weight(reveal_age) if reveal_age >= 0.0 else rail_hands
		var angle := lerpf(cloth_angles[side], 0.42, pose)
		var wrist := _presentation_wrist(side)
		var crease := wrist + SleeveArt.hem_offset(sign_x, angle) * size_scale * 0.42
		sleeve_art.paint(wrist, sign_x, angle, fade, run.sleeve_left(side), size_scale,
			_puppet_tone(crease), _key_at(crease))

func _companions(run: Run) -> void:
	var strike := 0.0
	if run.fighting():
		var beat_age := fposmod(run.time, Model.BEAT)
		strike = 1.0 - smoothstep(0.0, 0.17, beat_age)
	traveler.rehearsal_wayfarer(paper_people.to_world(traveler_seat), 0.0, true, strike, 0.0, 1.0)
	drummer.drummer(paper_people.to_world(drummer_seat), 0.0, strike, 0.0, -1.0, true)

func _lantern(at: Vector2, scale: float, level: float, time: float, cord := 42.0) -> void:
	var light := 0.96 + sin(time * 2.8 + at.x) * 0.04
	if level > 0.0:
		_glow(at, Vector2(77, 67) * scale, Color(1.0, 0.47, 0.15, light * level * 0.46))
	var frame := Color("#67483d").lerp(Color("#ce7d36"), level)
	var shade := Color("#3d342c").lerp(Color("#ffc55d"), level)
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

func _shards(at: Vector2, travel: float, color: Color, count := 10) -> void:
	var alpha := 1.0 - smoothstep(0.36, 1.0, travel)
	for index in range(count):
		var angle := TAU * index / count + 0.22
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
