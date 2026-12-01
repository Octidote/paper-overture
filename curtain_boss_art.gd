extends RefCounted

const Run = preload("res://curtain_boss.gd")
const Model = preload("res://stage_model.gd")
const StageProjection = preload("res://stage_projection.gd")
const ForestView = preload("res://forest_projection.gd")
const ForestArt = preload("res://forest_art.gd")
const RehearsalArt = preload("res://rehearsal_art.gd")
const SleeveArt = preload("res://boss_sleeve_art.gd")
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
const MASK_LANDING := Vector2(WAIST.x + 154, 235)
const ROBE_REGION := Rect2(0, 135, 618, 365)
const ROBE_PIVOT := Vector2(274, 433)
const HEAD_REGION := Rect2(656, 4, 469, 497)
const HEAD_PIVOT := Vector2(864, 348)
const FACE_CENTER := Vector2(848, 268)
const FACE_PAPER_EDGE := [Vector2(795, 235), Vector2(795, 252), Vector2(798, 270),
	Vector2(802, 289), Vector2(809, 307), Vector2(818, 324), Vector2(826, 335)]
const ARM_REGIONS := [Rect2(610, 500, 577, 383), Rect2(630, 883, 616, 361)]
const ARM_PIVOTS := [Vector2(1082, 578), Vector2(725, 956)]
const CUFFS := [Vector2(754, 686), Vector2(1060, 982)]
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
var hands: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var cloth_angles: Array[float] = [0.0, 0.0]
var face := Vector2.ZERO
var bow := 0.0
var player_clearance := Vector2.ZERO
var stage_vertices := PackedVector2Array()
var stage_uv := PackedVector2Array()
var stage_indices := PackedInt32Array()
var mask_landing := _stage_point(MASK_LANDING)
var traveler_seat := _stage_point(Vector2(328, 718))
var drummer_seat := _stage_point(Vector2(944, 717))

func _init(target: Node2D, projection: StageProjection, font: Font) -> void:
	canvas = target
	view = projection
	traveler = ForestArt.new(canvas, paper_people)
	drummer = RehearsalArt.new(canvas, paper_people, font)
	sleeve_art = SleeveArt.new(canvas)
	_build_stage_mesh()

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

func paint(run: Run, fraction: float) -> void:
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), stage_indices, stage_vertices,
		PackedColorArray(), stage_uv, PackedInt32Array(), PackedFloat32Array(), STAGE.get_rid())
	for index in range(8):
		var at := _stage_point(Vector2(284 + 97.0 * index, 123))
		var lit := run.phase in [
			Run.Phase.REVEAL, Run.Phase.AWAIT_CHALLENGE, Run.Phase.READY, Run.Phase.MASK,
		] and index % 3 == 0
		var cord := 28.0 if index >= 2 and index <= 5 else 42.0
		_lantern(at, 1.0, lit, run.time, cord)
	var fade := 1.0
	if run.phase == Run.Phase.CODA:
		fade = 1.0 - smoothstep(0.0, Run.DEFEAT_TIME, run.age)
	elif run.phase == Run.Phase.WON:
		fade = 0.0

	var sample := run.time + fraction
	var attack_age := sample - run.attack_at
	bow = _bow_amount(run, sample)
	_pose(run, sample, attack_age)
	if run.fighting() and run.outcome == Run.Outcome.PENDING:
		if run.attack == Run.Attack.SWEEP:
			_sweep_forecast(run, attack_age)
		elif run.action == Run.Action.WINDUP and attack_age >= Run.PAPER_LOCK:
			_paper_forecast(run, attack_age)
	if fade > 0.0:
		_sleeves(run, fade)
		var brace := 1 - run.active_side if run.phase == Run.Phase.SLEEVES else 1
		_body(fade, bow * 117.0, bow, brace)
	_companions(run)

func foreground(run: Run) -> void:
	var fade := 1.0 - smoothstep(0.0, Run.DEFEAT_TIME, run.age) if run.phase == Run.Phase.CODA else 1.0
	if run.phase == Run.Phase.WON:
		fade = 0.0
	_face(run, fade)
	if run.fighting() and run.attack == Run.Attack.PAPER:
		if run.action == Run.Action.WINDUP:
			var set := smoothstep(0.04, 0.24, run.time - run.attack_at)
			for lane in range(-1, 2):
				var heading := run.paper_direction(lane)
				_paper_cut(hands[1] + Vector2(lane * 8, -4) * set, heading.angle() - PI / 2.0,
					lane * 0.45, set * 0.78)
		for paper in run.papers:
			var at := view.to_screen(paper.at(run.time))
			var heading := at.direction_to(view.to_screen(paper.at(run.time + 0.02)))
			_paper_cut(at, heading.angle(), (run.time - paper.launch) * 15.0 + paper.lane * 0.78, 1.0)
	for burst in run.bursts:
		_shards(view.to_screen(burst.at), clampf((run.time - burst.stamp) / Run.SHARD_TIME, 0.0, 1.0), Color("#e87351"), 5)
	var impact := run.time - run.last_impact
	if impact < 0.38:
		var tone := GOLD if run.on_beat_hit else (WHITE if run.impact_was_mask else RED_EDGE)
		_shards(view.to_screen(run.impact_point), impact / 0.38, tone)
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


func _bow_amount(run: Run, sample: float) -> float:
	if not run.fighting() or run.outcome == Run.Outcome.HURT:
		return 0.0
	match run.action:
		Run.Action.RECOVER:
			return smoothstep(0.0, Run.RECOVER_TIME, sample - run.action_at)
		Run.Action.OPEN:
			return 1.0
		Run.Action.STAGGER:
			var extra := Model.BEAT if run.on_beat_hit and not run.one_round else 0.0
			return 1.0 - smoothstep(0.16, 0.39 + extra, sample - run.last_impact)
	return 0.0

func _pose(run: Run, sample: float, attack_age: float) -> void:
	player_clearance = view.to_screen(run.position) - Vector2(0, 19)
	var cloth_turn := 0.15
	var load := 0.0
	var tilt := sin(sample * 2.8) * 0.026
	var center := WAIST
	var reaching := -1
	var wrist := Vector2.ZERO
	if run.fighting():
		if run.attack == Run.Attack.SWEEP:
			var turn := smoothstep(Run.SWEEP_WINDUP, Run.SWEEP_END, attack_age)
			load = smoothstep(0.12, Run.SWEEP_WINDUP - 0.03, attack_age)
			load *= 1.0 - smoothstep(Run.SWEEP_END, Run.SWEEP_END + Run.RECOVER_TIME, attack_age)
			cloth_turn = lerpf(0.33, 0.94, turn)
			tilt += lerpf(0.12, -0.29, turn) * load
			center += Vector2(lerpf(-6.0, 17.0, turn), 3.0) * load
			reaching = 0
			wrist = view.to_screen(Run.sleeve_point(attack_age)) - Vector2(0, 8) - SleeveArt.hem_offset(-1.0, cloth_turn)
		else:
			load = smoothstep(0.12, Run.PAPER_WINDUP - 0.01, attack_age)
			load *= 1.0 - smoothstep(Run.PAPER_WINDUP + 0.02, Run.PAPER_WINDUP + 0.30, attack_age)
			tilt += (0.20 + run.paper_aim.x * 0.17) * load
			center += Vector2(4.0 + run.paper_aim.x * 16.0, 9.0) * load
			cloth_turn = 0.23 - run.paper_aim.x * 0.28
			reaching = 1
			wrist = view.to_screen(Run.PAPER_ORIGIN)
	const BOW_TILT := -0.16
	const BOW_FACE := 0.09
	const BOW_SCALE := Vector2(1.0, 0.70)
	var since_impact := sample - run.last_impact
	var recoil := sin(PI * smoothstep(0.0, 0.35, since_impact)) * (21.0 if run.on_beat_hit else 11.0)
	if run.on_beat_hit and not run.one_round:
		recoil += 6.0 * sin(PI * smoothstep(0.27, 0.37 + Model.BEAT, since_impact))
	var resting_root := view.to_screen(Run.MASK_POINT) - (NECK * BOW_SCALE).rotated(BOW_TILT) - FACE_OFFSET.rotated(BOW_FACE)
	center = center.lerp(resting_root, bow) - Vector2(0, recoil)
	tilt = lerpf(tilt, BOW_TILT, bow)
	puppet = Transform2D(tilt, Vector2.ONE.lerp(BOW_SCALE, bow), 0.0, center)
	var weight := load * (1.0 - bow)
	if reaching >= 0 and weight > 0.0:
		var shoulder := _shoulder(reaching)
		var offset := _arm_offset(reaching)
		var angle := shoulder.direction_to(wrist).angle() - offset.angle()
		puppet.origin += (wrist - (shoulder + offset.rotated(angle))) * weight
	var brace := 1 - run.active_side if run.phase == Run.Phase.SLEEVES else 1
	for index in range(2):
		var shoulder := _shoulder(index)
		var offset := _arm_offset(index)
		var angle := tilt * 0.66
		var foreshortening := 1.0
		cloth_angles[index] = 0.16
		if index == reaching:
			var needed := shoulder.direction_to(wrist).angle() - offset.angle()
			angle = lerp_angle(angle, needed, weight)
			cloth_angles[index] = lerpf(cloth_angles[index], cloth_turn, weight)
		if index == brace and bow > 0.0:
			var rail := Vector2(704 if brace == 1 else 546, RAIL_TOP + STAGE_DROP - 1)
			angle = lerp_angle(angle, shoulder.direction_to(rail).angle() - offset.angle(), bow)
			foreshortening = lerpf(1.0, shoulder.distance_to(rail) / offset.length(), bow)
			cloth_angles[index] = lerpf(cloth_angles[index], 0.54, bow)
		elif bow > 0.0:
			var loose := (shoulder + offset.rotated(0.61 if index == 0 else -0.16))
			var cuff := view.to_screen(run.weak_point()) if run.phase == Run.Phase.SLEEVES else loose
			angle = lerp_angle(angle, shoulder.direction_to(cuff).angle() - offset.angle(), bow)
			foreshortening = lerpf(1.0, shoulder.distance_to(cuff) / offset.length(), bow)
			cloth_angles[index] = lerpf(cloth_angles[index], -0.32, bow)
		var axis := offset.angle()
		arms[index] = Transform2D(angle + axis, Vector2(foreshortening, 1.0), 0.0, shoulder) * Transform2D(-axis, Vector2.ZERO)
		hands[index] = arms[index] * offset
	head = Transform2D(lerpf(tilt * 0.56 + run.paper_aim.x * 0.13 * load, BOW_FACE, bow) - recoil * 0.011, puppet * NECK)
	face = head * FACE_OFFSET

func _shoulder(index: int) -> Vector2:
	return puppet * ((SHOULDERS[index] - ROBE_PIVOT) * ROBE_SCALE)

func _arm_offset(index: int) -> Vector2:
	return (CUFFS[index] - ARM_PIVOTS[index]) * ARM_SCALE

func _sweep_forecast(run: Run, attack_age: float) -> void:
	if run.action not in [Run.Action.WINDUP, Run.Action.STRIKE, Run.Action.RECOVER, Run.Action.CHANGE]:
		return
	var fade := 1.0 - smoothstep(Run.SWEEP_END, Run.SWEEP_END + 0.16, attack_age)
	if fade <= 0.0:
		return
	var hazard := PackedVector2Array()
	for index in range(11):
		var angle := PI * (0.5 + index / 10.0)
		hazard.append(Run.SWEEP_START + Vector2.from_angle(angle) * Run.SLEEVE_RADIUS)
	for index in range(11):
		var angle := PI * (-0.5 + index / 10.0)
		hazard.append(Run.SWEEP_FINISH + Vector2.from_angle(angle) * Run.SLEEVE_RADIUS)
	var area := _floor_points(hazard)
	var opacity := smoothstep(0.0, 0.22, attack_age) * fade
	canvas.draw_colored_polygon(area, Color(INK_RED, opacity * 0.27))
	area.append(area[0])
	canvas.draw_polyline(area, Color(RED_EDGE, opacity * 0.64), 2.1, true)
	if attack_age >= Run.SWEEP_WINDUP and attack_age <= Run.SWEEP_END:
		var spot := Run.sleeve_point(attack_age)
		var contact := PackedVector2Array()
		for index in range(24):
			contact.append(spot + Vector2.from_angle(TAU * index / 24.0) * Run.SLEEVE_RADIUS)
		canvas.draw_colored_polygon(_floor_points(contact), Color(INK_RED, 0.64))

func _paper_forecast(run: Run, attack_age: float) -> void:
	var opacity := smoothstep(Run.PAPER_LOCK, Run.PAPER_LOCK + 0.08, attack_age)
	for lane in range(-1, 2):
		var direction := run.paper_direction(lane)
		var origin := Run.PAPER_ORIGIN
		var length := minf(196.0, Run.paper_distance(direction))
		for segment in range(3):
			var from := 12.0 + 60.0 * segment
			if from >= length:
				break
			var start := view.to_screen(origin + direction * from)
			var end := view.to_screen(origin + direction * minf(length, from + 44.0))
			canvas.draw_line(start, end, Color(RED_EDGE, opacity * (0.88 - 0.18 * segment)), 2.0 - 0.26 * segment, true)

func _paper_cut(at: Vector2, angle: float, spin: float, opacity: float) -> void:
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
	canvas.draw_set_transform(Vector2.ZERO)


func _body(fade: float, overhang: float, brace: float, brace_side: int) -> void:
	_arm_piece(0, fade, brace if brace_side == 0 else 0.0)
	_draw_robe(fade, overhang)
	_arm_piece(1, fade, brace if brace_side == 1 else 0.0)
	if brace > 0.50:
		_plant_hand(hands[brace_side], smoothstep(0.50, 1.0, brace) * fade, brace_side)
	_piece(HEAD_REGION, HEAD_PIVOT, HEAD_SCALE, head, fade)

func _arm_piece(side: int, fade: float, brace: float) -> void:
	var source: Rect2 = ARM_REGIONS[side]
	if brace > 0.0:
		if side == 0:
			var right := source.end.x
			source.position.x = lerpf(source.position.x, 747.0, brace)
			source.size.x = right - source.position.x
		else:
			source.size.x = lerpf(source.size.x, 443.0, brace)
	_piece(source, ARM_PIVOTS[side], ARM_SCALE, arms[side], fade)

func _plant_hand(wrist: Vector2, opacity: float, side: int) -> void:
	var sign_x := 1.0 if side == 1 else -1.0
	canvas.draw_set_transform(wrist, 0.0, Vector2(sign_x, 1.0))
	var palm := PackedVector2Array([Vector2(-4, -1), Vector2(14, -3), Vector2(21, 1),
		Vector2(23, 14), Vector2(19, 15), Vector2(14, 9), Vector2(14, 16),
		Vector2(10, 17), Vector2(7, 9), Vector2(6, 14), Vector2(2, 13), Vector2(-1, 6)])
	canvas.draw_line(Vector2(-5, 12), Vector2(24, 13), Color(0.20, 0.08, 0.03, opacity * 0.64), 4.3, true)
	canvas.draw_colored_polygon(palm, Color(Color("#edc895"), opacity))
	canvas.draw_line(Vector2(9, 2), Vector2(13, 7), Color(Color("#956248"), opacity * 0.66), 1.0, true)
	canvas.draw_set_transform(Vector2.ZERO)

func _draw_robe(fade: float, overhang: float) -> void:
	var extent := Rect2((ROBE_REGION.position - ROBE_PIVOT) * ROBE_SCALE, ROBE_REGION.size * ROBE_SCALE)
	var outline := PackedVector2Array([puppet * extent.position,
		puppet * Vector2(extent.end.x, extent.position.y), puppet * extent.end,
		puppet * Vector2(extent.position.x, extent.end.y)])
	# Only the robe sits behind the railing. The arms and animated cuffs can pass in front.
	var rail_y := RAIL_TOP + STAGE_DROP + overhang
	var above_rail := PackedVector2Array([Vector2.ZERO, Vector2(SIZE.x, 0),
		Vector2(SIZE.x, rail_y), Vector2(0, rail_y)])
	var clipped := Geometry2D.intersect_polygons(outline, above_rail)
	if clipped.is_empty():
		return
	var vertices := clipped[0]
	var inverse := puppet.affine_inverse()
	var uv := PackedVector2Array()
	for point in vertices:
		uv.append(((inverse * point) / ROBE_SCALE + ROBE_PIVOT) / PUPPET.get_size())
	canvas.draw_polygon(vertices, PackedColorArray([Color(1, 1, 1, fade)]), uv, PUPPET)

func _piece(source: Rect2, pivot: Vector2, scale: float, pose: Transform2D, fade: float) -> void:
	var extent := Rect2((source.position - pivot) * scale, source.size * scale)
	_draw_cutout(PUPPET, source, extent, pose, Color(1, 1, 1, fade))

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
	if run.folds >= Run.MASK_FOLDS and run.phase != Run.Phase.MASK:
		var drop := smoothstep(0.06, Run.UNMASK_TIME - 0.09, run.age) if run.phase == Run.Phase.UNMASK else 1.0
		_draw_empty_face_edge(fade * smoothstep(0.10, 0.44, drop))
		var at := face.lerp(mask_landing, drop) + Vector2(0, -58.0 * sin(drop * PI))
		var tone := Color.WHITE.lerp(Color("#746659"), drop)
		_draw_mask(at, MASK_SIZE * lerpf(1.0, 0.48, drop), lerpf(head.get_rotation(), 0.70, drop), tone)
		if run.vulnerable(run.time):
			_draw_cuff(hands[run.active_side])
		return
	if run.vulnerable(run.time):
		_glow(face, Vector2(53, 42), Color(0.96, 0.64, 0.32, 0.38))
	var angle := head.get_rotation()
	_draw_mask(face, MASK_SIZE * lerpf(1.0, 1.12, bow), angle, Color(1.0, 1.0, 1.0, fade))
	for index in range(run.folds):
		var crease := head * (FACE_OFFSET + Vector2(4.0 - 3.0 * index, -7.0 + index * 7.0))
		var line := PackedVector2Array([crease + Vector2(-12, -9), crease + Vector2(-6, 1), crease,
			crease + Vector2(5, 7), crease + Vector2(9, 8)])
		canvas.draw_polyline(line, Color(0.42, 0.19, 0.12, fade), 1.5, true)

func _draw_cuff(at: Vector2) -> void:
	_glow(at, Vector2(41, 33), Color(0.98, 0.59, 0.23, 0.49))
	var edge := PackedVector2Array([at + Vector2(-14, 0), at + Vector2(-9, -10), at + Vector2(9, -10),
		at + Vector2(14, 0), at + Vector2(9, 10), at + Vector2(-9, 10)])
	canvas.draw_colored_polygon(edge, Color("#76381f"))
	edge.append(edge[0])
	canvas.draw_polyline(edge, GOLD, 2.0, true)
	canvas.draw_circle(at, 3.2, WHITE, true, -1.0, true)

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
		sleeve_art.paint(hands[side], sign_x, cloth_angles[side], fade, run.sleeve_left(side))

func _companions(run: Run) -> void:
	var strike := 0.0
	if run.fighting():
		var beat_age := fposmod(run.time, Model.BEAT)
		strike = 1.0 - smoothstep(0.0, 0.17, beat_age)
	traveler.rehearsal_wayfarer(paper_people.to_world(traveler_seat), 0.0, true, strike, 0.0, 1.0, false)
	drummer.drummer(paper_people.to_world(drummer_seat), 0.0, strike, 0.0, -1.0, true)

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
