extends Node2D

const Model = preload("res://stage_model.gd")
const StageProjection = preload("res://stage_projection.gd")
const PaperWaves = preload("res://paper_waves.gd")
const Tutorial = preload("res://tutorial.gd")
const ChapterTwo = preload("res://chapter_two.gd")
const FoldingScreen = preload("res://folding_screen.gd")
const GOLD := Color("#f9cf89")
const ATTACK_POSE_TIME := 0.21
const REACTION_TIME := 0.12
const LANDING_TIME := 0.22
const CHEST = preload("res://assets/chest-stage.jpg")
const PAPER_SHEET = preload("res://assets/chest-scenery.png")
const THEATRE = preload("res://assets/chapter-two-stage.png")
const THEATRE_SIZE := Vector2(1250, 780)
const SCENERY := [
	{"source": Rect2(120, 77, 300, 353), "foot": Vector2(235, 91), "size": Vector2(56, 73), "wave": 0, "edge": StageProjection.Edge.REAR, "delay": 0.11},
	{"source": Rect2(493, 177, 503, 199), "foot": Vector2(497, 106), "size": Vector2(473, 86), "wave": 1, "edge": StageProjection.Edge.REAR, "delay": 0.18},
	{"source": Rect2(1026, 101, 484, 313), "foot": Vector2(538, 105), "size": Vector2(177, 77), "wave": 3, "edge": StageProjection.Edge.REAR, "delay": 0.26},
	{"source": Rect2(65, 494, 378, 488), "foot": Vector2(79, 209), "size": Vector2(91, 150), "wave": 1, "edge": StageProjection.Edge.LEFT, "delay": 0.45},
	{"source": Rect2(541, 494, 381, 488), "foot": Vector2(880, 212), "size": Vector2(93, 153), "wave": 2, "edge": StageProjection.Edge.RIGHT, "delay": 0.31},
	{"source": Rect2(952, 643, 577, 214), "foot": Vector2(487, 555), "size": Vector2(230, 31), "wave": 4, "edge": StageProjection.Edge.FRONT, "delay": 0.33},
]

var model: Model
var projection := StageProjection.new()
var _paper_waves := PaperWaves.new(self, projection)
var _folding_screen := FoldingScreen.new(self)
var _theatre := false
var attack_pose: Model.Shot
var ui_font: Font
var effects: Array[Dictionary] = []
var _hit_reactions: Dictionary[int, Dictionary] = {}
var acting := false
var cursor := Vector2.ZERO
var show_cursor := false
var show_practice_marker := false
var beat_clock := 0.0
var scenery_fold := 0.0
var lamp_light := 1.0

func use_theatre(enabled: bool) -> void:
	if _theatre == enabled:
		return
	_theatre = enabled
	projection = StageProjection.new(Vector2(226, 422), Vector2(1024, 422), Vector2(1124, 677), Vector2(126, 677)) if enabled else StageProjection.new()
	_paper_waves = PaperWaves.new(self, projection)

func push_event(event: Dictionary) -> void:
	if event.kind == "echo":
		return
	if event.kind == "chain":
		for index in range(effects.size() - 1, -1, -1):
			if effects[index].kind == "chain" and effects[index].chain == event.chain:
				effects.remove_at(index)
				break
	elif event.kind == "hit":
		_hit_reactions[event.monster_id] = event
	event.age = 0.0
	event.limit = 0.60 if event.kind in ["out", "chain", "shield", "lamp"] else 0.32
	if effects.size() >= 100:
		effects.pop_front()
	effects.append(event)

func clear_effects() -> void:
	effects.clear()
	_hit_reactions.clear()

func update_effects(delta: float) -> float:
	if attack_pose != null and (attack_pose.age >= ATTACK_POSE_TIME or not model.shots.has(attack_pose)):
		attack_pose = null
	for monster_id in _hit_reactions.keys():
		if model.time - float(_hit_reactions[monster_id].time) >= REACTION_TIME:
			_hit_reactions.erase(monster_id)
	var landing := 0.0
	for index in range(effects.size() - 1, -1, -1):
		var effect := effects[index]
		var previous_age: float = effect.age
		effect.age += delta
		if effect.kind == "out" and previous_age < LANDING_TIME and effect.age >= LANDING_TIME:
			landing = maxf(landing, 1.0 if effect.enemy == 2 else 0.45 if effect.enemy == 1 else 0.67)
		if effect.age >= effect.limit:
			effects.remove_at(index)
	return landing

func has_falling() -> bool:
	return effects.any(func(effect: Dictionary) -> bool: return effect.kind == "out")

func paper(color: Color, points: Array) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)

func arc_ring(at: Vector2, r: float, color: Color, thickness := 1.5) -> void:
	if r > 1.0:
		draw_arc(at, r, 0.0, TAU, 64, color, thickness, true)

func _floor_line(a: Vector2, b: Vector2, tint: Color, thickness: float) -> void:
	var pair := StageProjection.clip_floor_segment(a, b)
	if pair.size() == 2:
		draw_line(projection.to_screen(pair[0]), projection.to_screen(pair[1]), tint, thickness, true)

func _floor_arc(center: Vector2, radius: float, first: float, last: float, direction: float, tint: Color, width: float) -> void:
	var steps := 36 if last - first > PI else 20
	var previous := center + Vector2.from_angle(direction + first) * radius
	for index in range(1, steps + 1):
		var angle := direction + lerpf(first, last, float(index) / steps)
		var next := center + Vector2.from_angle(angle) * radius
		_floor_line(previous, next, tint, width)
		previous = next

func _floor_disc(center: Vector2, radius: float, tint: Color) -> void:
	var outline := PackedVector2Array()
	for index in range(32):
		outline.append(projection.to_screen(center + Vector2.from_angle(TAU * index / 32.0) * radius))
	draw_colored_polygon(outline, tint)

func _chest_band(top: float, height: float, source_y: float, source_height: float) -> void:
	draw_texture_rect_region(CHEST, Rect2(0, top, 960, height), Rect2(0, source_y, 1672, source_height))

func _draw_scenery(incoming: PackedVector2Array) -> void:
	var warnings: Dictionary = {}
	for target in incoming:
		var at := projection.to_screen(target)
		var edge := StageProjection.near_edge(target)
		var closest := 0
		var best := INF
		for index in range(SCENERY.size()):
			var prop: Dictionary = SCENERY[index]
			var distance := at.distance_to(prop.foot) + (0.0 if prop.edge == edge else 220.0)
			if distance < best:
				best = distance
				closest = index
		warnings[closest] = true
	for index in range(SCENERY.size()):
		var prop: Dictionary = SCENERY[index]
		var entrance := 0.16
		var alpha := 0.55
		if model.wave >= int(prop.wave):
			entrance = 1.0
			alpha = 0.90
			if model.wave == int(prop.wave) and model.phase < Model.PREP:
				var phase := clampf((model.phase - float(prop.delay)) / 0.63, 0.0, 1.0)
				entrance = lerpf(0.16, 1.0, ease(phase, 0.38))
				alpha = lerpf(0.55, 0.90, phase)
		var warning := warnings.has(index)
		var bend := sin(model.time * (24.0 if warning else 1.8) + float(prop.delay) * 9.0) * (0.065 if warning else 0.009)
		var packing := smoothstep(float(prop.delay) * 0.30, 1.0, scenery_fold)
		entrance *= lerpf(1.0, 0.035, packing)
		alpha *= 1.0 - packing
		bend += packing * (-0.28 if index % 2 == 0 else 0.28)
		var sizes: Vector2 = prop.size
		draw_set_transform(prop.foot, bend, Vector2(lerpf(0.78, 1.0, entrance), entrance))
		var tone := Color(1.05, 0.95, 0.80, alpha + 0.10) if warning else Color(0.94, 0.93, 0.85, alpha)
		draw_texture_rect_region(PAPER_SHEET, Rect2(Vector2(-sizes.x * 0.5, -sizes.y), sizes), prop.source, tone)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	# The floor is enlarged vertically while the rim and chest well keep separate depth.
	if _theatre:
		draw_texture_rect(THEATRE, Rect2(Vector2.ZERO, THEATRE_SIZE), false)
	else:
		_chest_band(0, 98, 0, 203)
		_chest_band(98, 372, 203, 443)
		_chest_band(523, 37, 766, 175)
	if model == null:
		if not _theatre:
			_chest_band(470, 53, 646, 120)
		return
	var incoming := model.incoming(0.66)
	for effect in effects:
		if effect.kind == "out" and StageProjection.near_edge(effect.position) == StageProjection.Edge.REAR:
			_draw_effect(effect)
	if _theatre:
		draw_polyline(projection.rim, Color("#f4c77a86"), 1.1, true)
		_draw_screen_mechanism()
	else:
		_draw_scenery(incoming)
		draw_polyline(projection.rim, Color("#f4c77a9d"), 1.1, true)
	_draw_lamp_ground()
	if show_practice_marker:
		_floor_disc(Tutorial.MARKER, Tutorial.MARKER_RADIUS, Color("#edcb7038"))
		_floor_arc(Tutorial.MARKER, Tutorial.MARKER_RADIUS, 0.0, TAU, 0.0, GOLD, 2.2)
	for shot in model.shots:
		_paper_waves.draw(shot)
	for point in incoming:
		var intensity := 0.58 + 0.24 * sin(model.phase * 16.0)
		var position := projection.to_screen(point)
		_floor_arc(point, 24.0, 0, TAU, 0, Color(0.98, 0.45, 0.26, intensity), 2.0)
		draw_cross(position, Color(1.0, 0.84, 0.53, intensity))
	var actors: Array[Dictionary] = [{"ground": model.position, "kind": "player"}]
	for monster in model.monsters:
		actors.append({"ground": monster.position, "kind": "monster", "monster": monster})
	for index in range(3):
		actors.append({"ground": _lamp_position(index), "kind": "lamp", "index": index})
	actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.ground.y < b.ground.y)
	for actor in actors:
		match actor.kind:
			"player": _draw_player()
			"monster": _draw_monster(actor.monster)
			"lamp": _draw_lamp(actor.index)
	if not _theatre:
		_chest_band(470, 53, 646, 120)
	for effect in effects:
		if effect.kind != "out" or StageProjection.near_edge(effect.position) != StageProjection.Edge.REAR:
			_draw_effect(effect)
	if acting and model.state == Model.State.PREPARE and ui_font != null:
		var left := maxi(1, ceili((Model.PREP - model.phase) / Model.BEAT))
		var center := Vector2(625, 278) if _theatre else Vector2(480, 102)
		var origin := center + Vector2(-23, 13)
		draw_string(ui_font, origin + Vector2(1, 2), str(left), HORIZONTAL_ALIGNMENT_CENTER, 46, 41, Color("#172019"))
		draw_string(ui_font, origin, str(left), HORIZONTAL_ALIGNMENT_CENTER, 46, 41, GOLD)
	if acting and show_cursor:
		var screen_cursor := projection.to_screen(cursor)
		arc_ring(screen_cursor, 7.0, Color("#ffdfa1bc"), 1.0)
		draw_cross(screen_cursor, Color("#ffdfa188"))

func _draw_screen_mechanism() -> void:
	var chapter := model.chapter
	var mount := projection.to_screen(ChapterTwo.AXIS)
	var inlet := projection.to_screen(ChapterTwo.INLET)
	var blend := smoothstep(chapter.turned_at, chapter.turned_at + 0.24, model.time)
	var turn := lerpf(-chapter.side, chapter.side, blend)
	_folding_screen.draw(Vector2.ZERO, 1.0, turn,
		Transform2D(0.0, Vector2.ONE * 0.77, 0.0, mount - Vector2(0, 123)), false)
	draw_set_transform(Vector2.ZERO)
	var active := Color("#f6ce82")
	var route := ChapterTwo.route(chapter.side)
	for index in range(route.size() - 1):
		var a := projection.to_screen(route[index])
		var b := projection.to_screen(route[index + 1])
		var segment := a.distance_to(b)
		for dash in range(0, maxi(1, int(segment)), 12):
			draw_line(a.move_toward(b, dash), a.move_toward(b, dash + 6.0), Color(active, 0.39), 1.8, true)
	for side in [-1, 1]:
		var point := projection.to_screen(ChapterTwo.exit_point(side))
		var tint := active if side == chapter.side else Color("#78614a")
		paper(tint, [point + Vector2(-7 * side, -6), point + Vector2(6 * side, 0), point + Vector2(-7 * side, 6)])
	var can_turn := Model.beat_near(beat_clock) and acting
	var target := Vector2.ZERO
	if show_cursor and acting and model.equipped < 2:
		var reach: float = model.instrument(model.equipped).reach
		target = ChapterTwo.pickup(model.position, model.position.direction_to(cursor), reach * (1.10 if can_turn else 1.0))
	_folding_screen.draw_rotary(mount, 1.0, turn)
	draw_arc(mount, 20.0, 0, TAU, 32, active if can_turn else Color("#a96e43"), 2.6 if target.x == ChapterTwo.Device.AXIS else 1.2, true)
	var seal := [inlet + Vector2(0, -16), inlet + Vector2(18, 0), inlet + Vector2(0, 16), inlet + Vector2(-18, 0)]
	paper(Color("#602a27"), seal)
	seal.append(seal[0])
	draw_polyline(PackedVector2Array(seal), active, 2.8 if target.x == ChapterTwo.Device.INLET else 1.6, true)
	draw_arc(inlet + Vector2(0, 2), 6.0, -2.7, 0.3, 15, Color("#ffdca0"), 1.3, true)
	draw_line(inlet + Vector2(4, 1), inlet + Vector2(3, -7), active, 1.2, true)
	_draw_theatre_label(mount + Vector2(42, 6), "铜轴", active)
	_draw_theatre_label(inlet + Vector2(0, 31), "接音符", active)
	var warning := chapter.warning_side(model.phase, Model.PREP, Model.BEAT)
	if warning != 0 and chapter.warning_active(model.monsters):
		var pulse := 0.48 + 0.38 * sin(model.phase / Model.BEAT * TAU)
		for point in ChapterTwo.MOVING_SHADOWS:
			_floor_arc(ChapterTwo.shadow_point(point, warning), 24, 0, TAU, 0, Color(1.0, 0.68, 0.39, pulse), 2.4)

func _draw_theatre_label(at: Vector2, value: String, tint: Color) -> void:
	if ui_font == null:
		return
	var left := at + Vector2(-44, 0)
	draw_string_outline(ui_font, left, value, HORIZONTAL_ALIGNMENT_CENTER, 88, 15, 5, Color("#1c1815"))
	draw_string(ui_font, left, value, HORIZONTAL_ALIGNMENT_CENTER, 88, 15, tint)

func draw_cross(at: Vector2, tint: Color) -> void:
	draw_line(at + Vector2(-4, 0), at + Vector2(4, 0), tint)
	draw_line(at + Vector2(0, -4), at + Vector2(0, 4), tint)

func _lamp_position(index: int) -> Vector2:
	if index == 1:
		return Model.LAMP + Vector2(0, -12)
	return Model.LAMP + Vector2((index - 1) * 23, 12)

func _draw_lamp_ground() -> void:
	_floor_disc(Model.LAMP, 43.0, Color("#a165333e"))
	_floor_arc(Model.LAMP, 43.0, 0, TAU, 0, Color("#d7a8638a"), 1.7)
	_floor_arc(Model.LAMP, 37.0, 0, TAU, 0, Color("#d7a86365"), 1.0)
	if model.shield:
		_floor_arc(Model.LAMP, 49.0 + sin(model.phase * 6.0) * 2.0, 0, TAU, 0, Color("#91e9c7cd"), 2.4)
	for index in range(model.lamps):
		var anchor := _lamp_position(index)
		for radius in range(83, 23, -13):
			_floor_disc(anchor, float(radius) * lerpf(0.45, 1.0, lamp_light), Color(1.0, 0.52, 0.12, 0.031 * lamp_light))

func _draw_lamp(index: int) -> void:
	var anchor := projection.to_screen(_lamp_position(index))
	var lit := index < model.lamps
	var stand := Color("#edba69") if lit else Color("#6a6c55")
	draw_set_transform(anchor)
	draw_circle(Vector2(0, 1), 9.4, Color("#1a140aa3"))
	draw_line(Vector2(0, -5), Vector2(0, 4), Color("#906445"), 3)
	paper(stand, [Vector2(-10, -10), Vector2(10, -10), Vector2(7, -5), Vector2(-7, -5)])
	draw_arc(Vector2(0, -10), 9.5, 0, PI, 16, stand, 1.4, true)
	if lit:
		var flame := Vector2(0, -17)
		var spread := lerpf(0.45, 1.0, lamp_light)
		draw_circle(flame, 17.5 * spread, Color(1.0, 0.62, 0.22, 0.16 * lamp_light))
		draw_circle(flame, (10.5 + sin(model.phase * 11.0 + index) * 1.5) * spread, Color(1.0, 0.62, 0.24, 0.39 * lamp_light))
		paper(Color(1.0, 0.94, 0.71, lamp_light), [flame + Vector2(-4, 4) * spread,
			flame + Vector2(-2, -4) * spread, flame + Vector2(1, -10) * spread, flame + Vector2(5, 3) * spread])
	draw_set_transform(Vector2.ZERO)

func _draw_monster(monster: Model.Monster) -> void:
	if monster.sheltered:
		var feet := projection.to_screen(monster.position)
		_floor_arc(monster.position, 20.0, 0, TAU, 0, Color("#cf986a91"), 1.8)
		draw_set_transform(feet - Vector2(0, 14))
		var shadow := [Vector2(-16, 7), Vector2(-18, -11), Vector2(-11, -22), Vector2(-3, -14),
			Vector2(5, -15), Vector2(13, -22), Vector2(19, -9), Vector2(15, 8), Vector2(1, 15)]
		paper(Color("#251924"), shadow)
		draw_polyline(PackedVector2Array(shadow + [shadow[0]]), Color("#c08972"), 1.5, true)
		draw_line(Vector2(-10, -5), Vector2(-3, -2), Color("#ffaa69"), 2.0, true)
		draw_line(Vector2(4, -2), Vector2(11, -5), Color("#ffaa69"), 2.0, true)
		draw_set_transform(Vector2.ZERO)
		return
	var pushed := monster.velocity.length() > 100.0
	var scale_factor := projection.scale_at(monster.position) * _mask_scale(monster.kind)
	if pushed:
		for index in range(1, 4):
			var length := minf(monster.velocity.length() * 0.035, 29.0)
			var after_image := monster.position - monster.velocity.normalized() * length * index * 0.55
			if Model.FIELD.has_point(after_image):
				draw_circle(projection.to_screen(after_image), monster.radius * scale_factor * (1.0 - index * 0.13), Color(0.97, 0.55, 0.36, 0.17 / index))
	var tilt := clampf(monster.velocity.x / 685.0, -0.55, 0.55) if pushed else sin(model.time * 12.0 + monster.id) * 0.09
	var at := projection.to_screen(monster.position)
	draw_set_transform(at, 0, Vector2(1.0, 0.44) * scale_factor)
	draw_circle(Vector2.ZERO, 16.0, Color("#080f0bb9"))
	var anchor := at - Vector2(0, 11) * scale_factor
	var reaction := _hit_reactions.get(monster.id, {}) as Dictionary
	var mask_transform := Transform2D(tilt, Vector2.ONE * scale_factor, 0, anchor)
	var flash := 0.0
	var rim := Color("#fff1ba")
	if not reaction.is_empty():
		var age := maxf(0.0, model.time - float(reaction.time))
		var force_scale := _reaction_strength(reaction)
		var bend := _paper_bend(age) * force_scale
		var direction: Vector2 = reaction.direction
		var heading := at.angle_to_point(projection.to_screen(monster.position + direction * 24.0))
		var scale := Vector2(1.0 + bend, 1.0 - bend * 0.61) * scale_factor
		mask_transform = Transform2D(heading, scale, 0, anchor) * Transform2D(tilt - heading, Vector2.ZERO)
		flash = (1.0 - smoothstep(0.005, 0.065, age)) * minf(1.0, force_scale * 2.8)
		if reaction.on_beat:
			rim = GOLD
	draw_set_transform_matrix(mask_transform)
	_draw_mask(monster.kind, flash, 1.0, rim)
	draw_set_transform(Vector2.ZERO)

static func _paper_bend(age: float) -> float:
	var squash := 1.0 - smoothstep(0.009, 0.033, age)
	var stretch := smoothstep(0.027, 0.054, age) * (1.0 - smoothstep(0.061, REACTION_TIME, age))
	return stretch * 0.69 - squash

func _reaction_strength(hit: Dictionary) -> float:
	if hit.first_ensemble:
		return 0.47
	if hit.echo:
		return 0.17
	if not hit.direct:
		return 0.33
	return 0.37 if hit.on_beat else 0.28

func _mask_scale(kind: int) -> float:
	return 1.48 if kind == 2 else 0.91 if kind == 1 else 1.0

func _draw_mask(kind: int, flash: float, opacity: float, rim := Color("#fff1ba")) -> void:
	var skin := Color("#e6a55e") if kind == 2 else Color("#f6ae87") if kind == 1 else Color("#ef7857")
	skin = skin.lerp(rim, flash)
	skin.a = opacity
	var ink := Color(Color("#4c2926"), opacity)
	var edge := Color(ink.lerp(rim, 0.65 * flash), opacity)
	var lining := Color(Color("#f2c88c").lerp(rim, flash * 0.64), opacity)
	if kind == 1:
		paper(edge, [Vector2(-23, -9), Vector2(-5, -4), Vector2(0, -13), Vector2(5, -4), Vector2(23, -9), Vector2(11, 14), Vector2(-11, 14)])
		paper(skin, [Vector2(-19, -6), Vector2(-6, -1), Vector2(0, -11), Vector2(6, -1), Vector2(19, -6), Vector2(9, 11), Vector2(-9, 11)])
	else:
		paper(edge, [Vector2(-16, 12), Vector2(-17, -3), Vector2(-13, -17), Vector2(-4, -9), Vector2(6, -10), Vector2(14, -17), Vector2(17, -3), Vector2(17, 12), Vector2(8, 18), Vector2(-9, 18)])
		paper(skin, [Vector2(-13, 10), Vector2(-14, -2), Vector2(-12, -13), Vector2(-4, -7), Vector2(6, -8), Vector2(13, -13), Vector2(14, -2), Vector2(13, 10), Vector2(8, 14), Vector2(-8, 14)])
		if kind == 2:
			draw_rect(Rect2(-10, 6, 20, 5), lining, false, 1.3)
	paper(lining, [Vector2(-8, -6), Vector2(0, -2), Vector2(8, -6), Vector2(8, 3), Vector2(0, 8), Vector2(-8, 3)])
	paper(ink, [Vector2(-11, -3), Vector2(-2, -1), Vector2(-6, 3), Vector2(-10, 2)])
	paper(ink, [Vector2(11, -3), Vector2(2, -1), Vector2(6, 3), Vector2(10, 2)])

func _draw_player() -> void:
	var feet := projection.to_screen(model.position)
	var scale_factor := projection.scale_at(model.position)
	var at := feet - Vector2(0, 12) * scale_factor
	var pose := attack_pose
	var direction: Vector2 = pose.direction if pose != null else model.aim
	var heading := feet.direction_to(projection.to_screen(model.position + direction * 32.0))
	var progress := 1.0 if pose == null else clampf(pose.age / ATTACK_POSE_TIME, 0.0, 1.0)
	var release := 0.0 if pose == null else sin(PI * 0.36 + progress * PI * 0.64)
	var data := model.instrument(model.equipped)
	var tint: Color = data.tint
	draw_set_transform(feet, 0, Vector2(1.0, 0.46) * scale_factor)
	draw_circle(Vector2.ZERO, 23.0, Color("#071711c2"))
	draw_set_transform(Vector2.ZERO)
	_floor_arc(model.position, 20.0, 0, TAU, 0, Color(tint, 0.72), 1.5)
	if acting:
		var until := ceilf(beat_clock / Model.BEAT) * Model.BEAT - beat_clock
		if Model.beat_near(beat_clock):
			_floor_arc(model.position, 27.0, 0, TAU, 0, GOLD, 2.2)
		elif until < 0.24:
			_floor_arc(model.position, 27.0 + until * 54.0, 0, TAU, 0, Color("#ecc08083"), 1.5)
	var side := -1.0 if heading.x < 0.0 else 1.0
	var lean := release * 5.0 if model.equipped == 1 else release * 2.0
	var torso := at + heading * lean * scale_factor
	if model.equipped == 2:
		torso.y += 3.0 * release * smoothstep(0.08, 0.24, progress) * scale_factor
	draw_set_transform(torso, side * release * 0.12, Vector2(side, 1.0) * scale_factor)
	paper(Color("#112b23"), [Vector2(-11, -4), Vector2(7, -4), Vector2(15, 13), Vector2(5, 17), Vector2(-16, 13)])
	paper(Color("#3e876d"), [Vector2(-9, -7), Vector2(5, -8), Vector2(10, 7), Vector2(13, 11), Vector2(4, 14), Vector2(-15, 10)])
	paper(Color("#70b08b"), [Vector2(-8, -6), Vector2(2, -7), Vector2(6, 5), Vector2(-1, 10), Vector2(-10, 8)])
	draw_polyline(PackedVector2Array([Vector2(-11, 9), Vector2(1, 12), Vector2(10, 10)]), Color("#e6c486"), 1.1, true)
	paper(Color("#192820"), [Vector2(-7, -13), Vector2(-8, -23), Vector2(-2, -24), Vector2(0, -29), Vector2(4, -24), Vector2(9, -21), Vector2(9, -11), Vector2(4, -7), Vector2(-4, -9)])
	paper(Color("#f3d0a1"), [Vector2(-2, -19), Vector2(7, -20), Vector2(11, -14), Vector2(7, -10), Vector2(1, -9), Vector2(-3, -13)])
	draw_line(Vector2(5, -16), Vector2(8, -16), Color("#43352c"), 1.2, true)
	draw_line(Vector2(-6, -22), Vector2(6, -23), Color("#ddb17e"), 1.2, true)
	var pivot := torso + Vector2(side * 5.0, -12.0) * scale_factor + heading * (5.0 + 2.0 * release) * scale_factor
	var instrument_angle := heading.angle()
	match model.equipped:
		0:
			instrument_angle -= side * (0.61 - 0.48 * release)
			draw_set_transform(pivot + Vector2(0, 9) * scale_factor, instrument_angle, Vector2(1.0, side) * scale_factor)
			_draw_pipa(progress, release, pose != null and pose.on_beat)
		1:
			instrument_angle += side * (-0.27 * release + 0.20 * sin(release * PI))
			draw_set_transform(pivot, instrument_angle, Vector2(1.0, side) * scale_factor)
			paper(Color("#164a3b"), [Vector2(-12, 8), Vector2(-7, 0), Vector2(7, 2), Vector2(9, 6), Vector2(-4, 11)])
			paper(Color("#512c24"), [Vector2(-4, -2), Vector2(14, -3), Vector2(24, -9), Vector2(27, 0), Vector2(24, 8), Vector2(14, 3), Vector2(-4, 2)])
			paper(Color("#c58245"), [Vector2(2, -1), Vector2(15, -2), Vector2(23, -7), Vector2(23, 6), Vector2(15, 2), Vector2(2, 1)])
			paper(Color("#f4d094"), [Vector2(20, -6), Vector2(24, -9), Vector2(27, -6), Vector2(27, 5), Vector2(24, 8), Vector2(21, 5)])
			paper(Color("#90483a"), [Vector2(24, -5), Vector2(26, 0), Vector2(24, 5), Vector2(22, 0)])
			draw_circle(Vector2(8, 2), 2.2, Color("#eed1a7"))
			if pose != null and pose.age < 0.079:
				var breath := 1.0 - pose.age / 0.079
				var bright := GOLD if pose.on_beat else Color("#f5b975")
				draw_polyline(PackedVector2Array([Vector2(28, -6), Vector2(31, -4), Vector2(33, 0), Vector2(31, 4), Vector2(28, 6)]), Color(bright, breath), 1.6, true)
		2:
			draw_set_transform(torso + Vector2(side * 10.0, 2.0) * scale_factor, 0, Vector2(side, 1.0) * scale_factor)
			_draw_bells(progress, release, pose != null and pose.on_beat)
	draw_set_transform(Vector2.ZERO)

func _draw_pipa(progress: float, release: float, timed: bool) -> void:
	paper(Color("#393227"), [Vector2(-12, 0), Vector2(-9, -7), Vector2(-2, -9), Vector2(6, -5), Vector2(12, -3), Vector2(25, -3), Vector2(28, 0), Vector2(25, 3), Vector2(12, 3), Vector2(6, 5), Vector2(-2, 9), Vector2(-9, 7)])
	paper(Color("#c9965e"), [Vector2(-10, 0), Vector2(-7, -6), Vector2(-1, -7), Vector2(6, -4), Vector2(12, -2), Vector2(18, -2), Vector2(18, 2), Vector2(12, 2), Vector2(6, 4), Vector2(-1, 7), Vector2(-7, 6)])
	draw_line(Vector2(-6, -2), Vector2(23, -1), Color("#f5dfb5"), 1.0, true)
	draw_line(Vector2(-6, 2), Vector2(23, 1), Color("#f5dfb5"), 1.0, true)
	for x in [12.0, 16.0, 20.0, 24.0]:
		draw_line(Vector2(x, -2.8), Vector2(x, 2.8), Color("#a3523b"), 1.0, true)
	var sweep := smoothstep(0.0, 0.34, progress) - smoothstep(0.52, 1.0, progress) * 0.52
	var hand := Vector2(1.0 + 3.0 * release, lerpf(-8.0, 8.0, sweep) * release + 3.0 * (1.0 - release))
	paper(Color("#438367"), [Vector2(-10, 9), Vector2(-7, 4), hand + Vector2(-1, -3), hand + Vector2(1, 2), Vector2(-3, 12)])
	draw_circle(hand, 2.3, Color("#edd4a2"))
	draw_circle(Vector2(11, 1), 2.0, Color("#edd4a2"))
	if release > 0.0 and progress < 0.48:
		var light := GOLD if timed else Color("#a5e4c0")
		draw_line(hand + Vector2(4, -6), hand + Vector2(6, 3), Color(light, 1.0 - progress / 0.48), 1.35, true)

func _draw_bells(progress: float, release: float, timed: bool) -> void:
	var frame := Color("#a57952")
	var rail := 1.3 * release * sin(TAU * progress * 2.0)
	draw_line(Vector2(2, 8), Vector2(2, -9 + rail), frame, 2.0, true)
	draw_line(Vector2(29, 8), Vector2(29, -9 - rail), frame, 2.0, true)
	draw_line(Vector2(0, -10 + rail), Vector2(31, -10 - rail), Color("#d3a777"), 2.4, true)
	for index in range(3):
		var x := 7.0 + 8.0 * index
		var shift := release * sin(progress * TAU * 2.0 + index * 0.60) * 2.6
		var skirt := 3.1 + index * 0.75
		draw_line(Vector2(x, -10), Vector2(x + shift, -4), frame, 1.0, true)
		paper(Color("#c3a0ae"), [Vector2(x + shift - 1.8, -6), Vector2(x + shift + 1.8, -6), Vector2(x + shift + skirt, 3), Vector2(x + shift, 5), Vector2(x + shift - skirt, 3)])
		draw_line(Vector2(x + shift - skirt, 3), Vector2(x + shift + skirt, 3), Color("#f2d5ac"), 1.05, true)
	var stroke := smoothstep(0.02, 0.21, progress) - smoothstep(0.30, 0.80, progress) * 0.72
	var hammer := Vector2(5.0 + 7.0 * release, -18.0 + 20.0 * stroke * release)
	var hand := Vector2(-3, -1) + Vector2(release * 5.0, -4.0 * release)
	draw_line(hand, hammer, Color("#684733"), 1.75, true)
	draw_circle(hand, 2.35, Color("#eed1a7"))
	draw_circle(hammer, 2.35, GOLD if timed else Color("#d4a877"))

func _draw_effect(effect: Dictionary) -> void:
	var fraction: float = effect.age / effect.limit
	var world: Vector2 = effect.position
	var at := projection.to_screen(world)
	var tint := Color(GOLD, 0.9 * (1.0 - fraction))
	match effect.kind:
		"screen_turn", "screen_miss":
			var color := GOLD if effect.kind == "screen_turn" else Color("#9b715e")
			arc_ring(at, 18.0 + 26.0 * fraction, Color(color, 1.0 - fraction), 2.5)
		"screen_borrow":
			var points := ChapterTwo.route(effect.side)
			var progress := clampf(float(effect.age) / ChapterTwo.BORROW_DELAY, 0.0, 1.0) * (points.size() - 1)
			for index in range(mini(ceili(progress), points.size() - 1)):
				var a := projection.to_screen(points[index])
				var b := projection.to_screen(points[index].lerp(points[index + 1], minf(progress - index, 1.0)))
				draw_line(a, b, Color(1.0, 0.56, 0.22, 0.27 * (1.0 - fraction)), 9.0, true)
				draw_line(a, b, Color(GOLD, 1.0 - fraction), 2.8, true)
		"screen_swap":
			var from := projection.to_screen(effect.from)
			_draw_torn_paper(from, from.direction_to(at), fraction, Color("#ae8c9b"), false, false, 4)
			arc_ring(at, 13.0 + fraction * 20.0, Color("#e9ba847e").lerp(Color.TRANSPARENT, fraction), 1.8)
		"chain":
			if ui_font != null:
				var label := "%d 连撞" % effect.count
				var font_size := 18 + roundi(5.0 * (1.0 - smoothstep(0.0, 0.25, fraction)))
				var text_at := at + Vector2(-20, -22 - fraction * 22)
				draw_string_outline(ui_font, text_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(0.10, 0.08, 0.05, tint.a))
				draw_string(ui_font, text_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)
		"lamp", "shield", "spawn":
			if effect.kind == "lamp":
				tint = Color(Color("#ff866e"), tint.a)
			elif effect.kind == "shield":
				tint = Color(Color("#92e8c4"), tint.a)
			_floor_arc(world, 8.0 + fraction * (31.0 if effect.kind == "spawn" else 68.0), 0, TAU, 0, tint, 2.0)
		"hit":
			var direction: Vector2 = effect.direction
			var heading := at.direction_to(projection.to_screen(world + direction * 16.0))
			var pieces := 5 if effect.echo else 7 if effect.direct else 6
			_draw_torn_paper(at, heading, fraction, effect.tint, effect.on_beat, effect.first_ensemble, pieces)
			if float(effect.age) < 0.075:
				_draw_contact_mark(at - Vector2(0, 8), heading, float(effect.age) / 0.075, effect)
		"out":
			_draw_fall(world, effect.direction, int(effect.enemy), float(effect.age))

func _draw_contact_mark(at: Vector2, heading: Vector2, life: float, hit: Dictionary) -> void:
	var span := (12.0 + life * 7.0) * (1.33 if hit.first_ensemble else 1.0)
	var shine := Color(GOLD if hit.on_beat or not hit.direct else Color("#fff0cc"), 1.0 - life)
	var normal := heading.orthogonal()
	if not hit.direct:
		var angle := heading.angle()
		draw_arc(at, span, angle - 0.83, angle + 0.83, 12, shine, 2.4, true)
		return
	var crack := PackedVector2Array([
		at - normal * span, at - normal * span * 0.33 + heading * 5.0,
		at - heading * 3.0, at + normal * span * 0.46 + heading * 6.0, at + normal * span,
	])
	draw_polyline(crack, Color(0.23, 0.13, 0.085, shine.a), 5.0 if hit.first_ensemble else 3.8, true)
	draw_polyline(crack, shine, 3.0 if hit.first_ensemble else 1.9, true)

func _draw_fall(world: Vector2, direction: Vector2, kind: int, age: float) -> void:
	var edge := StageProjection.near_edge(world)
	var impact := projection.to_screen(world.clamp(Model.FIELD.position, Model.FIELD.end))
	var outward := impact.direction_to(projection.to_screen(world + direction * 36.0))
	var travel := minf(1.0, age / LANDING_TIME)
	var turn := -1.0 if outward.x < 0.0 else 1.0
	var tucked := impact + outward * (12.0 + 33.0 * travel)
	match edge:
		StageProjection.Edge.LEFT, StageProjection.Edge.RIGHT:
			tucked = impact + Vector2(-1.0 if edge == StageProjection.Edge.LEFT else 1.0, outward.y * 0.28) * (17.0 + 33.0 * travel)
			tucked.y += 25.0 * travel * travel
		StageProjection.Edge.REAR:
			tucked.y = impact.y - 15.0 - 15.0 * sin(PI * travel) + 12.0 * travel * travel
		StageProjection.Edge.FRONT:
			tucked.y = impact.y + 14.0 + 71.0 * travel * travel
	var extent := THEATRE_SIZE if _theatre else Vector2(960, 560)
	tucked = tucked.clamp(Vector2(16, 16), extent - Vector2(16, 18))
	if age < LANDING_TIME:
		var turn_scale := _mask_scale(kind) * lerpf(1.0, 0.58, travel)
		var fold := cos(travel * 4.7) * 0.86 + 0.14
		draw_set_transform(tucked, turn * travel * 4.4, Vector2(fold, 1.0) * turn_scale)
		_draw_mask(kind, 0.0, 1.0 - 0.32 * smoothstep(0.78, 1.0, travel))
		draw_set_transform(Vector2.ZERO)
	else:
		var dissolve := clampf((age - LANDING_TIME) / 0.32, 0.0, 1.0)
		_draw_box_scraps(tucked, 14 if kind == 2 else 10, dissolve)

func _draw_box_scraps(at: Vector2, count: int, life: float) -> void:
	var pop := 1.0 - pow(1.0 - life, 2)
	for index in range(count):
		var spread := Vector2.from_angle(index * 2.399) * (5.0 + pop * (12.0 + index * 1.1))
		var point := at + spread * Vector2(1.0, 0.44) + Vector2(0, 4.0 * pop + life * life * 17.0)
		var piece := 1.6 + (1.0 - life) * (1.8 + (index % 3) * 0.8)
		paper(Color(Color("#e9a36f"), 0.92 * (1.0 - life)), [point, point + Vector2(piece, -piece * 0.45), point + Vector2(piece * 1.3, piece), point + Vector2(-piece * 0.35, piece * 0.6)])

func _draw_torn_paper(at: Vector2, heading: Vector2, life: float, tint: Color, on_beat: bool, ensemble: bool, pieces := 6) -> void:
	var pivot := at + Vector2(0, -8)
	var fling := 1.0 - pow(1.0 - life, 2.0)
	var fade := 1.0 - smoothstep(0.28, 1.0, life)
	var crest := GOLD if on_beat else Color("#f7e0b6")
	var total := pieces + (4 if ensemble else 2 if on_beat else 0)
	for index in range(total):
		var ray := heading.rotated(lerpf(-1.1, 1.1, float(index) / (total - 1)))
		var length := (9.0 + fling * (29.0 + (index % 4) * 7.0)) * (1.15 if ensemble else 1.0)
		var point := pivot + ray * length + Vector2(0, life * life * 9.0)
		var edge := ray.rotated(life * (4.0 if index % 2 == 0 else -4.0))
		var fold := edge.orthogonal() * (1.6 + (index % 3) * 0.8) * cos(life * 5.0 + index)
		var tip := point + edge * (3.5 + float(index % 3))
		var notch := point - edge * 2.0
		if fold.length_squared() > 0.01:
			paper(Color(tint.lerp(crest, 0.73), fade), [tip, point + fold, notch, point - fold])
		draw_line(tip, notch, Color(crest, fade * 0.75), 0.8, true)
	if life < 0.38:
		var flash := 1.0 - life / 0.38
		draw_line(pivot - heading * 3.0, pivot + heading * (11.0 if ensemble else 7.0), Color(crest, flash), 2.0, true)
