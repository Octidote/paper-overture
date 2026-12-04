extends Node2D

const Model = preload("res://stage_model.gd")
const StageProjection = preload("res://stage_projection.gd")
const PaperWaves = preload("res://paper_waves.gd")
const Tutorial = preload("res://tutorial.gd")
const Escort = preload("res://escort_run.gd")
const ForestProjection = preload("res://forest_projection.gd")
const ForestArt = preload("res://forest_art.gd")
const TownStreet = preload("res://town_street.gd")
const Rehearsal = preload("res://town_rehearsal.gd")
const RehearsalArt = preload("res://rehearsal_art.gd")
const CurtainBoss = preload("res://curtain_boss.gd")
const CurtainBossArt = preload("res://curtain_boss_art.gd")
const EndlessRun = preload("res://endless_run.gd")
const EndlessMap = preload("res://endless_map.gd")
const EndlessImpactArt = preload("res://endless_impact_art.gd")
const PaperEnemies = preload("res://paper_enemies.gd")
const REHEARSAL_FOOT_Y := 638.0
const REHEARSAL_STAGE_Y := 702.0
const GOLD := Color("#f9cf89")
const ATTACK_POSE_TIME := 0.21
const REACTION_TIME := 0.12
const LANDING_TIME := 0.22
const MASK_LIFT := Vector2(0, 11)
const LANTERN_GLASS_SCALE := Vector2(0.83, 0.83)
const LANTERN_CORE := [Vector2(0, -13), Vector2(6, -1), Vector2(0, 9), Vector2(-6, -1)]
const MAX_CHAIN_CONTACTS := 18
const CHEST = preload("res://assets/chest-stage.jpg")
const PAPER_SHEET = preload("res://assets/chest-scenery.png")
const PAPER_HILLS := Rect2(493, 177, 503, 199)
const FLOOR_PAPER := Color("#303b31")
const SCENERY := [
	{"source": Rect2(120, 77, 300, 353), "foot": Vector2(233, 83), "size": Vector2(57, 67),
		"tint": Color("#bcad84"), "alpha": 0.87, "wave": -1, "delay": 0.04},
	{"source": PAPER_HILLS, "foot": Vector2(507, 89), "size": Vector2(552, 76),
		"tint": Color("#67899f"), "alpha": 0.58, "wave": -1, "delay": 0.16, "mirrored": true},
	{"source": PAPER_HILLS, "foot": Vector2(452, 103), "size": Vector2(398, 67),
		"tint": Color("#b3ad86"), "alpha": 0.88, "wave": 0, "delay": 0.12, "grounded": true},
	{"source": Rect2(65, 494, 378, 488), "foot": Vector2(89, 196), "size": Vector2(72, 126),
		"tint": Color("#c8b395"), "alpha": 0.88, "wave": 0, "delay": 0.44, "edge": StageProjection.Edge.LEFT},
	{"source": Rect2(1026, 101, 484, 313), "foot": Vector2(739, 103), "size": Vector2(171, 78),
		"tint": Color("#b6aa88"), "alpha": 0.88, "wave": 1, "delay": 0.29,
		"edge": StageProjection.Edge.RIGHT, "grounded": true},
]

var model: Model
var projection := StageProjection.new()
var _chest_light := _make_chest_light()
var _chest_light_uvs := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
var _paper_waves := PaperWaves.new(self, projection)
var _forest_view: ForestProjection
var _forest: ForestArt
var _town_street: TownStreet
var rehearsal: Rehearsal
var _rehearsal_art: RehearsalArt
var _rehearsal_hits := PackedFloat64Array([-10.0, -10.0])
var boss: CurtainBoss
var boss_fraction := 0.0
var _boss_art: CurtainBossArt
var endless: EndlessRun
var _endless_map: EndlessMap
var _endless_impacts := EndlessImpactArt.new(self)
var attack_pose: Model.Shot
var ui_font: Font
var effects: Array[Dictionary] = []
var _chain_contacts: Array[Dictionary] = []
var _hit_reactions: Dictionary[int, Dictionary] = {}
var _escort_hurt: Dictionary = {}
var _step_phase := 0.0
var _step_weight := 0.0
var acting := false
var cursor := Vector2.ZERO
var show_cursor := false
var show_practice_marker := false
var beat_clock := 0.0
var scenery_fold := 0.0
var lamp_light := 1.0

func use_boss(run: CurtainBoss) -> void:
	boss = run
	boss_fraction = 0.0
	if run == null:
		projection = StageProjection.new()
		_boss_art = null
	else:
		projection = CurtainBossArt.stage_projection()
		_boss_art = CurtainBossArt.new(self, projection, ui_font)
	_paper_waves = PaperWaves.new(self, projection)

func use_endless(run: EndlessRun) -> void:
	endless = run
	if run == null:
		_endless_map = null
		projection = StageProjection.new()
		texture_repeat = CanvasItem.TEXTURE_REPEAT_PARENT_NODE
	else:
		var view := ForestProjection.new()
		view.field = EndlessRun.WORLD
		projection = view
		texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
		_endless_map = EndlessMap.new(self, view)
		_endless_map.follow(run)
	_paper_waves = PaperWaves.new(self, projection, run != null)

func use_forest(enabled: bool) -> void:
	if _town_street != null:
		remove_child(_town_street)
		_town_street.queue_free()
		_town_street = null
	if enabled:
		texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
		_forest_view = ForestProjection.new()
		_forest = ForestArt.new(self, _forest_view)
		projection = _forest_view
		if rehearsal != null:
			_rehearsal_art = RehearsalArt.new(self, _forest_view, ui_font)
			_rehearsal_hits.fill(-10.0)
		follow_traveler()
	else:
		texture_repeat = CanvasItem.TEXTURE_REPEAT_PARENT_NODE
		_forest = null
		_forest_view = null
		_rehearsal_art = null
		projection = StageProjection.new()
	_paper_waves = PaperWaves.new(self, projection)

func follow_traveler(delta := 0.0) -> void:
	if endless != null:
		_endless_map.follow(endless)
		return
	if _forest_view == null:
		return
	if rehearsal == null:
		_forest_view.follow(model.escort.traveler)
	else:
		var on_stage := rehearsal.is_finale() and rehearsal.state != Rehearsal.State.STREET
		var center := rehearsal.position + Vector2(-85 if on_stage else 116, 0)
		var playing := rehearsal.is_playing()
		if playing:
			var subject_y := rehearsal.destination().y if on_stage else rehearsal.position.y
			var screen_y := REHEARSAL_STAGE_Y if on_stage else REHEARSAL_FOOT_Y
			center.y = subject_y - (screen_y - ForestProjection.VIEW_AT.y) / ForestProjection.STRETCH.y
		var follow_speed := 12.0 if playing else 7.0
		_forest_view.center = _forest_view.center.lerp(center, 1.0 - exp(-follow_speed * delta)) if delta > 0.0 else center
	if _town_street == null and _forest_view.center.x >= Escort.GATE - 1000.0:
		_town_street = TownStreet.new()
		_town_street.rehearsal_layout = rehearsal != null
		add_child(_town_street)
	if _town_street != null:
		_town_street.follow(_forest_view)

func aim_point(at: Vector2) -> Vector2:
	if boss != null and _boss_art != null and boss.fighting():
		var anchor := _boss_art.aim_anchor(boss, boss.time + boss_fraction)
		var radius := 22.0 if boss.phase == CurtainBoss.Phase.MASK else 16.0
		if anchor.distance_squared_to(at) <= radius * radius:
			return boss.weak_point()
	return projection.to_world(at)

func animate_rehearsal_notes(delta: float) -> void:
	if attack_pose != null:
		attack_pose.age += delta
		if attack_pose.age >= ATTACK_POSE_TIME:
			attack_pose = null
	for note in rehearsal.notes:
		if note.x <= Rehearsal.Voice.BELLS:
			attack_pose = Model.Shot.new()
			attack_pose.instrument = note.x
			attack_pose.direction = rehearsal.direction
			attack_pose.on_beat = true
		else:
			_rehearsal_hits[note.x - Rehearsal.Voice.CLAPPER] = rehearsal.time

func push_event(event: Dictionary) -> void:
	if event.kind in ["echo", "endless_tide", "endless_charge_warn"]:
		return
	if event.kind == "chain":
		if endless != null and event.has("direction"):
			if _chain_contacts.size() >= MAX_CHAIN_CONTACTS:
				_chain_contacts.pop_front()
			_chain_contacts.append({"position": event.position, "direction": event.direction, "age": 0.0})
		for index in range(effects.size() - 1, -1, -1):
			if effects[index].kind == "chain" and effects[index].chain == event.chain:
				effects.remove_at(index)
				break
	elif event.kind == "hit":
		_hit_reactions[event.monster_id] = event
	elif event.kind == "escort_hurt":
		_escort_hurt = event
	event.age = 0.0
	event.limit = 0.60 if event.kind in ["out", "chain", "shield", "lamp", "endless_lantern_burst"] else 0.32
	if endless != null:
		match event.kind:
			"endless_shield_break":
				event.limit = EndlessImpactArt.SHIELD_TIME
			"endless_lantern_burst":
				event.limit = EndlessImpactArt.LANTERN_TIME
				event.age = maxf(0.0, model.time - float(event.time))
	if effects.size() >= 100:
		effects.pop_front()
	effects.append(event)

func escort_hurt_strength() -> float:
	if _escort_hurt.is_empty():
		return 0.0
	return 1.0 - smoothstep(0.025, 0.20, float(_escort_hurt.age))

func holds_escort_result() -> bool:
	return not _escort_hurt.is_empty() and _escort_hurt.charms_after == 0 and _escort_hurt.age < 0.24

func clear_effects() -> void:
	effects.clear()
	_chain_contacts.clear()
	_hit_reactions.clear()
	_escort_hurt = {}
	_step_phase = 0.0
	_step_weight = 0.0

func animate_footwork(previous: Vector2, delta: float) -> void:
	if delta <= 0.0:
		return
	var travel := previous.distance_to(model.position)
	var moving := travel > 0.01
	_step_phase = fposmod(_step_phase + travel * 0.079, TAU)
	_step_weight = move_toward(_step_weight, 1.0 if moving else 0.0, delta * 14.0)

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
		if endless != null and effect.kind == "endless_lantern_burst":
			effect.age = maxf(0.0, model.time - float(effect.time))
		else:
			effect.age += delta
		if effect.kind == "out" and previous_age < LANDING_TIME and effect.age >= LANDING_TIME:
			landing = maxf(landing, 1.0 if effect.enemy == 2 else 0.45 if effect.enemy == 1 else 0.67)
		if effect.age >= effect.limit:
			effects.remove_at(index)
	for index in range(_chain_contacts.size() - 1, -1, -1):
		var contact := _chain_contacts[index]
		contact.age += delta
		if contact.age >= EndlessImpactArt.CHAIN_TIME:
			_chain_contacts.remove_at(index)
	return landing

func has_falling() -> bool:
	return effects.any(func(effect: Dictionary) -> bool: return effect.kind == "out")

func paper(color: Color, points: Array) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)

func arc_ring(at: Vector2, r: float, color: Color, thickness := 1.5) -> void:
	if r > 1.0:
		draw_arc(at, r, 0.0, TAU, 64, color, thickness, true)

func _floor_line(a: Vector2, b: Vector2, tint: Color, thickness: float) -> void:
	var pair := StageProjection.clip_floor_segment(a, b, projection.field)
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

static func _make_chest_light() -> GradientTexture2D:
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.30, 0.66, 1.0])
	falloff.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.67), Color(1, 1, 1, 0.22), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = falloff
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture

func _chest_glow(center: Vector2, size: Vector2, tint: Color) -> void:
	draw_texture_rect(_chest_light, Rect2(center - size * 0.5, size), false, tint)

func _draw_chest_floor() -> void:
	var field := projection.field
	var inset := field.grow(-65.0)
	var inside := PackedVector2Array([inset.position, Vector2(inset.end.x, inset.position.y),
		inset.end, Vector2(inset.position.x, inset.end.y)])
	for index in range(inside.size()):
		inside[index] = projection.to_screen(inside[index])
	var wash := Color(FLOOR_PAPER, 0.34)
	var clear := Color(FLOOR_PAPER, 0.0)
	draw_colored_polygon(inside, wash)
	for index in range(inside.size()):
		var next := (index + 1) % inside.size()
		draw_polygon(PackedVector2Array([projection.rim[index], projection.rim[next], inside[next], inside[index]]),
			PackedColorArray([clear, clear, wash, wash]))

func _draw_scenery(incoming: PackedVector2Array) -> void:
	var rear_light := 1.0 - scenery_fold
	_chest_glow(Vector2(485, 52), Vector2(785, 141), Color(0.035, 0.154, 0.166, 0.51 * rear_light))
	_chest_glow(Vector2(226, 51), Vector2(157, 109), Color(0.08, 0.22, 0.24, 0.36 * rear_light))
	var edges: Dictionary = {}
	for target in incoming:
		edges[StageProjection.near_edge(target)] = true
	for prop: Dictionary in SCENERY:
		var wave: int = prop.wave
		if wave >= 0 and (model.practicing or model.state == Model.State.READY or model.wave < wave):
			continue
		var delay: float = prop.delay
		var opening := 1.0
		if model.wave == wave and model.state == Model.State.PREPARE:
			opening = smoothstep(delay, delay + 0.69, model.phase)
		var packing := smoothstep(delay * 0.52, 1.0, scenery_fold)
		var alpha: float = prop.alpha * opening * (1.0 - packing)
		if alpha <= 0.001:
			continue
		var rise := lerpf(0.15, 1.0, opening) * lerpf(1.0, 0.045, packing)
		var edge: int = prop.get("edge", -1)
		var warning := edges.has(edge)
		var bend := packing * (-0.17 if prop.foot.x < 480.0 else 0.17)
		if edge != -1:
			bend += sin(model.time * (22.0 if warning else 2.1) + delay * 9.0) * (0.043 if warning else 0.008)
		var foot: Vector2 = prop.foot
		var sizes: Vector2 = prop.size
		if prop.get("grounded", false):
			_chest_glow(foot + Vector2(0.0, 0.5), Vector2(sizes.x * 1.15, 14.0),
				Color(0.025, 0.040, 0.036, alpha * 0.76))
		var facing := -1.0 if prop.get("mirrored", false) else 1.0
		var bounds := Rect2(Vector2(-sizes.x * 0.5, -sizes.y), sizes)
		draw_set_transform(foot, bend, Vector2(facing, rise))
		draw_texture_rect_region(PAPER_SHEET, Rect2(bounds.position + Vector2(2, 2), sizes), prop.source,
			Color(0.075, 0.102, 0.093, alpha * 0.65))
		var tone: Color = prop.tint
		draw_texture_rect_region(PAPER_SHEET, bounds, prop.source, Color(tone.lightened(0.12) if warning else tone, alpha))
		draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if endless != null:
		_draw_endless()
		return
	if boss != null:
		_boss_art.paint(boss, boss_fraction)
		for shot in model.shots:
			_paper_waves.draw(shot)
		if _boss_art.in_front_of(model.position):
			_draw_player()
			_boss_art.draw_boss(boss)
		else:
			_boss_art.draw_boss(boss)
			_draw_player()
		_boss_art.foreground(boss)
		if show_cursor:
			draw_cross(get_local_mouse_position(), Color("#ffdfa1bc"))
		return
	if rehearsal != null:
		_draw_rehearsal()
		return
	if _forest != null:
		_draw_escort()
		return
	# The floor is enlarged vertically while the rim and chest well keep separate depth.
	_chest_band(0, 98, 0, 203)
	_chest_band(98, 372, 203, 443)
	_chest_band(523, 37, 766, 175)
	if model == null:
		_chest_band(470, 53, 646, 120)
		return
	_draw_chest_floor()
	var incoming := model.incoming(0.66)
	for effect in effects:
		if effect.kind == "out" and StageProjection.near_edge(effect.position) == StageProjection.Edge.REAR:
			_draw_effect(effect)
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
	var actors: Array[Dictionary] = [{"foot": model.position, "kind": "player"}]
	for monster in model.monsters:
		actors.append({"foot": monster.position, "kind": "monster", "unit": monster})
	for index in range(3):
		actors.append({"foot": _lamp_position(index), "kind": "lamp", "index": index})
	_draw_depth_group(actors, _draw_chest_actor)
	_chest_band(470, 53, 646, 120)
	for effect in effects:
		if effect.kind != "out" or StageProjection.near_edge(effect.position) != StageProjection.Edge.REAR:
			_draw_effect(effect)
	_draw_play_prompt(Vector2(480, 128))

func _draw_chest_actor(actor: Dictionary) -> void:
	match actor.kind:
		"player": _draw_player()
		"monster": _draw_monster(actor.unit)
		"lamp": _draw_lamp(actor.index)

func _draw_escort() -> void:
	var escort := model.escort
	_forest.paint(model.time, _town_street)
	for shot in model.shots:
		if not shot.lantern_burst:
			_paper_waves.draw(shot)
	var badger := escort.active_badger
	if badger != null:
		var start := badger.start if badger.rush == PaperEnemies.Rush.WARN else Vector2(badger.unit.position)
		_draw_rush_warning(start, badger.target, badger.until, Escort.RUSH_CLEARANCE)
	var actors: Array[Dictionary] = [{"foot": model.position, "kind": "player"},
		{"foot": escort.traveler, "kind": "traveler"}]
	for threat in escort.threats.values():
		actors.append({"foot": threat.unit.position, "kind": "threat", "threat": threat})
	_draw_depth_group(actors, _draw_escort_actor.bind(escort), _town_street)
	for effect in effects:
		_draw_effect(effect)
	_forest.foreground()
	_draw_play_prompt(projection.to_screen(escort.traveler) - Vector2(0, 145))

func _draw_endless() -> void:
	_endless_map.paint(endless.time)
	_draw_endless_mark()
	var view := _endless_map.visible
	var crowded := model.monsters.size() >= 24 or model.shots.filter(
		func(shot: Model.Shot) -> bool: return not shot.lantern_burst and shot.is_propagating()).size() >= 5
	var burst_view := view.grow(PaperEnemies.LANTERN_RADIUS + 22.0)
	for effect in effects:
		if effect.kind == "endless_lantern_burst" and burst_view.has_point(effect.position):
			_endless_impacts.lantern_ground(projection, effect.position, effect.age, crowded)
	var subjects := PackedVector2Array([model.position])
	for drop in endless.drops:
		if not view.grow(30.0).has_point(drop.position):
			continue
		subjects.append(drop.position)
		var at := projection.to_screen(drop.position) - Vector2(0, 5.0 + sin(endless.time * 5.0 + drop.position.x) * 2.0)
		var reach := 6.0 + minf(float(drop.value), 9.0) * 0.35
		draw_circle(at, reach + 3.0, Color("#17291dc7"), true, -1.0, true)
		paper(Color("#79d4b4") if drop.value > 1 else Color("#eac67e"),
			[at + Vector2(0, -reach), at + Vector2(reach * 0.76, 0),
			at + Vector2(0, reach), at - Vector2(reach * 0.76, 0)])
		draw_line(at - Vector2(0, 3), at, Color("#f9ecb8"), 1.1, true)
	for shot: EndlessRun.EndlessShot in model.shots:
		if shot.wave == EndlessRun.Wave.RETURN_IN:
			_draw_return_path(shot)
		if not shot.lantern_burst:
			_paper_waves.draw(shot, crowded)
	var badger := endless.active_badger
	if badger != null:
		var start := badger.rush_from if badger.rush == PaperEnemies.Rush.WARN else badger.position
		_draw_rush_warning(start, badger.rush_to, badger.rush_until, 22.0)
	var actors := _endless_map.props_in_view()
	actors.append({"foot": model.position, "kind": "player"})
	for monster in model.monsters:
		if view.grow(65.0).has_point(monster.position):
			subjects.append(monster.position)
			actors.append({"foot": monster.position, "kind": "monster", "unit": monster})
	_draw_depth_group(actors, _draw_endless_actor.bind(subjects))
	var effect_view := view.grow(110.0)
	for contact in _chain_contacts:
		if effect_view.has_point(contact.position):
			_endless_impacts.chain_contact(projection, contact.position, contact.direction, contact.age, crowded)
	for effect in effects:
		var visible := burst_view if effect.kind == "endless_lantern_burst" else effect_view
		if visible.has_point(effect.position):
			_draw_effect(effect, crowded)
	_draw_endless_edges(view)
	_draw_play_prompt(projection.to_screen(model.position) - Vector2(0, 86))

func _draw_rush_warning(start: Vector2, finish: Vector2, until: float, half_width: float) -> void:
	if start.distance_squared_to(finish) < 1.0:
		return
	var forward := start.direction_to(finish)
	var wing := forward.orthogonal() * half_width
	var shape := [start + wing, finish + wing, finish - wing, start - wing]
	var screen: Array[Vector2] = []
	for vertex: Vector2 in shape:
		screen.append(projection.to_screen(vertex))
	paper(Color("#781f165a"), screen)
	for side in [-1.0, 1.0]:
		_floor_line(start + wing * side, finish + wing * side, Color("#4e251fea"), 5.0)
		_floor_line(start + wing * side, finish + wing * side, Color("#ff995d"), 2.2)
	var fill := 1.0 - clampf((until - model.time) / PaperEnemies.RUSH_WARNING, 0.0, 1.0)
	for distance in range(25, int(start.distance_to(finish)), 38):
		var tip := start + forward * distance
		var base := tip - forward * 12.0
		var tone := GOLD if distance < fill * start.distance_to(finish) else Color("#c55335")
		_floor_line(base + wing * 0.40, tip, tone, 2.8)
		_floor_line(base - wing * 0.40, tip, tone, 2.8)

func _draw_endless_mark() -> void:
	var mark := endless.bell_mark
	if mark != null:
		var beat_nearby := 1.0 - clampf((mark.beat_at - endless.rhythm_time()) / endless.beat_duration(), 0.0, 1.0)
		var strength := 0.35 + 0.63 * pow(beat_nearby, 3.0)
		var center := mark.source.origin
		var radius := mark.source.range_px * 0.82
		_floor_arc(center, radius, 0.0, TAU, 0.0, Color(0.23, 0.15, 0.28, strength), 3.5)
		for chime in range(8):
			var angle := chime * TAU / 8.0
			_floor_arc(center, radius, angle, angle + 0.55, 0.0, Color(0.97, 0.76, 0.92, strength), 1.8)
		var at := projection.to_screen(center)
		for note in range(mark.remaining):
			draw_circle(at + Vector2((note * 2 - mark.remaining + 1) * 6.0, 0), 3.5, Color("#422c40"))
			draw_circle(at + Vector2((note * 2 - mark.remaining + 1) * 6.0, 0), 2.4, GOLD)
	if endless.retreat_protected:
		_floor_arc(model.position, 23.0, 0.0, TAU, 0.0, Color("#f4d290"), 2.4)

func _draw_return_path(shot: EndlessRun.EndlessShot) -> void:
	var remaining := shot.range_px - shot.travel
	if remaining < 7.0:
		return
	var tip := shot.origin + shot.direction * shot.travel
	for distance in range(0, int(remaining), 26):
		var begin := tip + shot.direction * distance
		var end := tip + shot.direction * minf(distance + 11.0, remaining)
		_floor_line(begin, end, Color("#154c42b4"), 3.4)
		_floor_line(begin, end, Color("#91e7c3d8"), 1.2)
	var head := tip + shot.direction * remaining
	var wing := shot.direction.orthogonal() * 7.0
	_floor_line(head - shot.direction * 12.0 + wing, head, Color("#256655db"), 2.0)
	_floor_line(head - shot.direction * 12.0 - wing, head, Color("#256655db"), 2.0)

func _draw_endless_actor(actor: Dictionary, subjects: PackedVector2Array) -> void:
	match actor.kind:
		"player": _draw_player()
		"monster": _draw_monster(actor.unit, actor.unit if actor.unit.kind >= PaperEnemies.Kind.LANTERN else null)
		"prop": _endless_map.paint_prop(actor, subjects)

func _draw_endless_edges(view: Rect2) -> void:
	var rim := Rect2(58, 117, 1134, 575)
	var arrows := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0])
	for monster in model.monsters:
		if monster.health <= 0.0 or view.has_point(monster.position) or not view.grow(155.0).has_point(monster.position):
			continue
		var projected := projection.to_screen(monster.position)
		var direction := (projected - EndlessRun.VIEW_SIZE * 0.5).normalized()
		var sector := posmod(roundi(direction.angle() * 8.0 / TAU), 8)
		if arrows[sector] == 1:
			continue
		arrows[sector] = 1
		var at := projected.clamp(rim.position, rim.end)
		var wing := direction.orthogonal() * 7.0
		paper(Color("#311c16df"), [at + direction * 13, at - direction * 9 + wing, at - direction * 9 - wing])
		paper(Color("#f4a16a"), [at + direction * 8, at - direction * 6 + wing * 0.65, at - direction * 6 - wing * 0.65])

func _draw_depth_group(actors: Array[Dictionary], paint: Callable, town: TownStreet = null) -> void:
	actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.foot.y < b.foot.y)
	var foreground: Array[Dictionary] = []
	var draw_gate := town != null and town.gate_in_view()
	for actor in actors:
		if draw_gate and not TownStreet.behind_gate(actor.foot):
			foreground.append(actor)
		else:
			paint.call(actor)
	if draw_gate and foreground.size() < actors.size():
		draw_texture_rect(town.gate_texture(), Rect2(Vector2.ZERO, Vector2(TownStreet.FRAME)), false)
	for actor in foreground:
		paint.call(actor)

func _draw_escort_actor(actor: Dictionary, escort: Escort) -> void:
	match actor.kind:
		"player": _draw_player()
		"traveler":
			var hurt := escort_hurt_strength()
			var recoil := Vector2.ZERO
			if hurt > 0.0:
				recoil = _escort_impact_axis(_escort_hurt) * (11.0 * hurt) - Vector2(0, 2.0 * hurt)
			_forest.traveler(escort, model.time, acting and model.state == Model.State.FIGHT and escort.blocked.is_empty(),
				recoil, hurt)
		"threat": _draw_monster(actor.threat.unit, actor.threat)

func _draw_rehearsal() -> void:
	_forest.paint(rehearsal.time, _town_street)
	if rehearsal.is_playing():
		draw_rect(Rect2(Vector2.ZERO, Vector2(TownStreet.FRAME)), Color("#0a090b3a"))
	_rehearsal_art.paint(rehearsal)
	var actors: Array[Dictionary] = [{"foot": model.position, "kind": -1},
		{"foot": rehearsal.companions[0], "kind": 0}, {"foot": rehearsal.companions[1], "kind": 1}]
	_draw_depth_group(actors, _draw_rehearsal_actor, _town_street)
	_forest.foreground()
	_rehearsal_art.draw_curtains(rehearsal, Vector2(TownStreet.FRAME))
	var handoff := rehearsal.curtain_handoff()
	if handoff > 0.0:
		CurtainBossArt.RevealArt.curtain(self, 0.0, handoff)

func _draw_rehearsal_actor(actor: Dictionary) -> void:
	var index: int = actor.kind
	if index < 0:
		_draw_player()
		return
	var playing := rehearsal.state != Rehearsal.State.STREET
	var stride := sin(rehearsal.time * 15.4 + index) if rehearsal.companion_moving[index] else 0.0
	var strike := 1.0 - smoothstep(0.0, 0.23, rehearsal.time - _rehearsal_hits[index])
	if index == 0:
		_forest.rehearsal_wayfarer(actor.foot, stride, playing, strike, rehearsal.bow, rehearsal.faces[index])
	else:
		_rehearsal_art.drummer(actor.foot, stride, strike, rehearsal.bow, rehearsal.faces[index], playing or not rehearsal.recruited)

func _draw_play_prompt(center: Vector2) -> void:
	if acting and model.state == Model.State.PREPARE and ui_font != null:
		var left := maxi(1, ceili((model.prepare_time() - model.phase) / model.beat_duration()))
		var origin := center + Vector2(-23, 13)
		draw_string(ui_font, origin + Vector2(1, 2), str(left), HORIZONTAL_ALIGNMENT_CENTER, 46, 41, Color("#172019"))
		draw_string(ui_font, origin, str(left), HORIZONTAL_ALIGNMENT_CENTER, 46, 41, GOLD)
	if acting and show_cursor:
		var screen_cursor := projection.to_screen(cursor)
		if endless != null:
			arc_ring(screen_cursor, 7.0, Color("#39281b92"), 2.6)
		arc_ring(screen_cursor, 7.0, Color("#ffdfa1bc"), 1.0)
		draw_cross(screen_cursor, Color("#ffdfa188"))

func draw_cross(at: Vector2, tint: Color) -> void:
	draw_line(at + Vector2(-4, 0), at + Vector2(4, 0), tint)
	draw_line(at + Vector2(0, -4), at + Vector2(0, 4), tint)

func _lamp_position(index: int) -> Vector2:
	if index == 1:
		return Model.LAMP + Vector2(0, -12)
	return Model.LAMP + Vector2((index - 1) * 23, 12)

func _draw_lamp_ground() -> void:
	_floor_disc(Model.LAMP, 43.0, Color("#674e2828"))
	_floor_arc(Model.LAMP, 43.0, 0, TAU, 0, Color("#b490545f"), 1.4)
	_floor_arc(Model.LAMP, 37.0, 0, TAU, 0, Color("#b4905445"), 1.0)
	if model.shield:
		_floor_arc(Model.LAMP, 49.0 + sin(model.phase * 6.0) * 2.0, 0, TAU, 0, Color("#91e9c7cd"), 2.4)
	for index in range(model.lamps):
		var anchor := _lamp_position(index)
		var radius := 57.0 * lerpf(0.45, 1.0, lamp_light)
		var bounds := Rect2(anchor - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
		var corners := PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y),
			bounds.end, Vector2(bounds.position.x, bounds.end.y)])
		for point in range(corners.size()):
			corners[point] = projection.to_screen(corners[point])
		var warmth := (0.29 + sin(model.phase * 11.0 + index) * 0.018) * lamp_light
		draw_polygon(corners, PackedColorArray([Color(1.0, 0.60, 0.23, warmth)]), _chest_light_uvs, _chest_light)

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
		var flicker := 1.0 + sin(model.phase * 11.0 + index) * 0.07
		_chest_glow(flame, Vector2(51.0, 53.0) * spread * flicker, Color(1.0, 0.58, 0.21, 0.52 * lamp_light))
		paper(Color(1.0, 0.94, 0.71, lamp_light), [flame + Vector2(-4, 4) * spread,
			flame + Vector2(-2, -4) * spread, flame + Vector2(1, -10) * spread, flame + Vector2(5, 3) * spread])
	draw_set_transform(Vector2.ZERO)

func _draw_monster(monster: Model.Monster, special = null) -> void:
	var pushed := monster.velocity.length() > 100.0
	var scale_factor := projection.scale_at(monster.position) * _mask_scale(monster.kind)
	if pushed:
		for index in range(1, 4):
			var length := minf(monster.velocity.length() * 0.035, 29.0)
			var after_image := monster.position - monster.velocity.normalized() * length * index * 0.55
			if projection.field.has_point(after_image):
				draw_circle(projection.to_screen(after_image), monster.radius * scale_factor * (1.0 - index * 0.13), Color(0.97, 0.55, 0.36, 0.17 / index))
	var tilt := clampf(monster.velocity.x / 685.0, -0.55, 0.55) if pushed else sin(model.time * 12.0 + monster.id) * 0.09
	var at := projection.to_screen(monster.position)
	draw_set_transform(at, 0, Vector2(1.0, 0.44) * scale_factor)
	draw_circle(Vector2.ZERO, 16.0, Color("#080f0bb9"))
	var anchor := at - MASK_LIFT * scale_factor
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
	if special != null:
		_draw_paper_enemy(monster, special, at, anchor, flash, rim)
	else:
		_draw_mask(monster.kind, flash, 1.0, rim)
	draw_set_transform(Vector2.ZERO)

func _draw_paper_enemy(enemy: Model.Monster, special, foot: Vector2, anchor: Vector2, flash: float, rim: Color) -> void:
	match enemy.kind:
		PaperEnemies.Kind.LANTERN:
			var lit: bool = special.fuse_at < INF
			var glass := Color("#ff9d45") if lit else Color("#b55431")
			var shell := [Vector2(-10, -19), Vector2(10, -19), Vector2(19, -9), Vector2(19, 7),
				Vector2(9, 18), Vector2(-9, 18), Vector2(-19, 7), Vector2(-19, -9)]
			if lit:
				var pulse := 1.0 - clampf((special.fuse_at - model.time) / PaperEnemies.LANTERN_FUSE, 0.0, 1.0)
				draw_circle(Vector2(0, -4), 25.0 + pulse * 9.0, Color("#ef964c69"), true, -1.0, true)
			paper(Color("#4a261f"), shell)
			draw_set_transform(anchor, 0.0, LANTERN_GLASS_SCALE)
			paper(glass.lerp(rim, flash), shell)
			draw_line(Vector2(-12, -15), Vector2(-12, 13), Color("#6f3629"), 2.4, true)
			draw_line(Vector2(12, -15), Vector2(12, 13), Color("#6f3629"), 2.4, true)
			paper(Color("#fff2aa") if lit else Color("#e6b271"), LANTERN_CORE)
			draw_line(Vector2(-4, 18), Vector2(-4, 25), Color("#8d422d"), 2.0)
			draw_line(Vector2(4, 18), Vector2(4, 25), Color("#8d422d"), 2.0)
		PaperEnemies.Kind.SHIELD:
			_draw_mask(2, flash, 1.0, rim)
			if special.shield_intact:
				var direction := foot.direction_to(projection.to_screen(enemy.position + Vector2(special.facing) * 26.0))
				draw_set_transform_matrix(_shield_pose(foot, direction))
				paper(Color("#173327"), [Vector2(-17, -17), Vector2(17, -17), Vector2(20, 13),
					Vector2(0, 23), Vector2(-20, 13)])
				paper(Color("#639072"), [Vector2(-13, -13), Vector2(13, -13), Vector2(16, 11),
					Vector2(0, 18), Vector2(-16, 11)])
				paper(GOLD, [Vector2(0, -10), Vector2(9, 1), Vector2(0, 12), Vector2(-9, 1)])
				draw_circle(Vector2.ZERO, 4.4, Color("#294938"), true, -1.0, true)
		PaperEnemies.Kind.BADGER:
			var direction := foot.direction_to(projection.to_screen(enemy.position + Vector2(special.facing) * 20.0))
			var crouch: bool = special.rush == PaperEnemies.Rush.WARN
			var racing: bool = special.rush == PaperEnemies.Rush.CHARGE
			var scale := Vector2(1.06, 0.65) if crouch else Vector2(1.18, 0.82) if racing else Vector2.ONE
			draw_set_transform(anchor, direction.angle(), scale)
			ForestArt.draw_badger(self, crouch or racing, enemy.stun > 0.0)

static func _shield_pose(foot: Vector2, screen_facing: Vector2) -> Transform2D:
	return Transform2D(screen_facing.x * 0.21, foot + screen_facing * 17.0 - Vector2(0, 10))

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
	if boss != null:
		scale_factor *= 1.27
	var pose := attack_pose
	var equipped := pose.instrument if (rehearsal != null or boss != null or endless != null) and pose != null else model.equipped
	var bow := rehearsal.bow if rehearsal != null else 0.0
	var stride := sin(_step_phase) * _step_weight
	var direction: Vector2 = pose.direction if pose != null else model.aim
	var heading := feet.direction_to(projection.to_screen(model.position + direction * 32.0))
	var progress := 1.0 if pose == null else clampf(pose.age / ATTACK_POSE_TIME, 0.0, 1.0)
	var release := 0.0 if pose == null else sin(PI * 0.36 + progress * PI * 0.64)
	var data := model.instrument(equipped)
	var tint: Color = data.tint
	draw_set_transform(feet, 0, Vector2(1.0, 0.46) * scale_factor)
	draw_circle(Vector2.ZERO, 23.0, Color("#071711c2"))
	draw_set_transform(Vector2.ZERO)
	if boss == null:
		_floor_arc(model.position, 20.0, 0, TAU, 0, Color(tint, 0.72), 1.5)
	if acting:
		var beat := model.beat_index(beat_clock)
		var next := model.beat_at(beat)
		var until := (next if next >= beat_clock else model.beat_at(beat + 1)) - beat_clock
		if model.beat_is_near(beat_clock):
			_floor_arc(model.position, 27.0, 0, TAU, 0, GOLD, 2.2)
		elif until < 0.24:
			_floor_arc(model.position, 27.0 + until * 54.0, 0, TAU, 0, Color("#ecc08083"), 1.5)
	var side := -1.0 if heading.x < 0.0 else 1.0
	var facing := Vector2(side, 1.0) * scale_factor
	_draw_musician_hem(feet, facing, stride)
	var lean := release * 5.0 if equipped == 1 else release * 2.0
	var torso := feet + (Vector2(side * bow * 3.0, -12.0 - absf(stride) * 1.8 + bow * 5.0)
		+ heading * lean) * scale_factor
	if equipped == 2:
		torso.y += 3.0 * release * smoothstep(0.08, 0.24, progress) * scale_factor
	var body := Transform2D(side * (release * 0.10 + bow * 0.27), facing, 0.0, torso)
	var back_shoulder := body * Vector2(-9, -5)
	var front_shoulder := body * Vector2(5, -6)
	draw_set_transform_matrix(body)
	_draw_musician_jacket(stride, release)
	var instrument_angle := heading.angle()
	var timed := pose != null and pose.on_beat
	match equipped:
		0:
			instrument_angle -= side * (0.61 - 0.48 * release)
			var pipa := Transform2D(instrument_angle, Vector2(1.0, side) * scale_factor, 0.0, body * Vector2(7, -2))
			var to_pipa := pipa.affine_inverse()
			draw_set_transform_matrix(pipa)
			_draw_pipa(progress, release, timed, to_pipa * back_shoulder, to_pipa * front_shoulder)
		1:
			instrument_angle += side * (-0.27 * release + 0.20 * sin(release * PI))
			var horn_scale := Vector2(1.0, side) * scale_factor
			var mouth := body * Vector2(9, -12)
			var horn_at := mouth + Vector2(4, 0).rotated(instrument_angle) * scale_factor
			var horn := Transform2D(instrument_angle, horn_scale, 0.0, horn_at)
			var to_horn := horn.affine_inverse()
			draw_set_transform_matrix(horn)
			_musician_sleeve(to_horn * back_shoulder, Vector2(4, 2))
			paper(Color("#512c24"), [Vector2(-4, -2), Vector2(14, -3), Vector2(24, -9), Vector2(27, 0), Vector2(24, 8), Vector2(14, 3), Vector2(-4, 2)])
			paper(Color("#c58245"), [Vector2(2, -1), Vector2(15, -2), Vector2(23, -7), Vector2(23, 6), Vector2(15, 2), Vector2(2, 1)])
			paper(Color("#f4d094"), [Vector2(20, -6), Vector2(24, -9), Vector2(27, -6), Vector2(27, 5), Vector2(24, 8), Vector2(21, 5)])
			paper(Color("#90483a"), [Vector2(24, -5), Vector2(26, 0), Vector2(24, 5), Vector2(22, 0)])
			_musician_sleeve(to_horn * front_shoulder, Vector2(12, 2))
			if pose != null and pose.age < 0.079:
				var breath := 1.0 - pose.age / 0.079
				if pose.form == "cone":
					_paper_waves.draw_suona_breath(breath)
				else:
					var bright := GOLD if timed else Color("#f5b975")
					draw_polyline(PackedVector2Array([Vector2(28, -6), Vector2(31, -4), Vector2(33, 0), Vector2(31, 4), Vector2(28, 6)]), Color(bright, breath), 1.6, true)
		2:
			var bells := Transform2D(0.0, facing, 0.0, body * Vector2(10, 2))
			draw_set_transform_matrix(bells)
			_draw_bells(progress, release, timed, bells.affine_inverse() * front_shoulder)
	draw_set_transform(Vector2.ZERO)

func _draw_musician_hem(feet: Vector2, facing: Vector2, stride: float) -> void:
	draw_set_transform(feet, 0.0, facing)
	for leg: float in [-1.0, 1.0]:
		var boot := Vector2(leg * (5.5 + stride * 3.4), -maxf(leg * stride, 0.0) * 3.0)
		draw_line(Vector2(leg * 4.0, -11), boot, Color("#172824"), 4.0, true)
		draw_line(boot - Vector2(2, 0), boot + Vector2(3.2, 0), Color("#192621"), 2.8, true)
	var swish := stride * 3.0
	paper(Color("#102e29"), [Vector2(-10, -20), Vector2(10, -20), Vector2(16, -5),
		Vector2(7 + swish, -2), Vector2(-2, -5), Vector2(-15 + swish, -1), Vector2(-17, -5)])
	paper(Color("#3c775f"), [Vector2(-7, -17), Vector2(8, -17), Vector2(13, -6),
		Vector2(7 + swish, -4), Vector2(-1, -7), Vector2(-13 + swish, -3)])
	paper(Color("#81a982"), [Vector2(-8, -16), Vector2(-2, -14), Vector2(-5, -8), Vector2(-13 + swish, -4)])
	draw_polyline(PackedVector2Array([Vector2(-12 + swish, -4), Vector2(-3, -7), Vector2(7 + swish, -4), Vector2(12, -6)]),
		Color("#d0ac76"), 1.15, true)

func _draw_musician_jacket(stride: float, release: float) -> void:
	paper(Color("#132f2a"), [Vector2(-13, -7), Vector2(-5, -13), Vector2(4, -12),
		Vector2(12, -8), Vector2(13, 1), Vector2(9, 6), Vector2(-10, 6), Vector2(-15, 1)])
	paper(Color("#286352"), [Vector2(-11, -6), Vector2(-4, -11), Vector2(4, -10),
		Vector2(10, -6), Vector2(11, 3), Vector2(6, 7), Vector2(-9, 5)])
	paper(Color("#6b9f79"), [Vector2(-10, -6), Vector2(-6, -10), Vector2(1, -5), Vector2(-3, 4), Vector2(-10, 3)])
	draw_polyline(PackedVector2Array([Vector2(-5, -10), Vector2(5, -5), Vector2(0, 2)]), Color("#e4cb91"), 1.4, true)
	paper(Color("#a94d37"), [Vector2(-9, 1), Vector2(10, 2), Vector2(9, 5), Vector2(1, 5),
		Vector2(-5 + stride * 3.0 - release * 2.0, 12), Vector2(-8, 10), Vector2(-3, 4), Vector2(-10, 4)])
	paper(Color("#cd7651"), [Vector2(-5, 2), Vector2(9, 2), Vector2(7, 3.5), Vector2(-5, 3.5)])
	paper(Color("#172823"), [Vector2(-8, -11), Vector2(-8, -24), Vector2(-4, -27),
		Vector2(-1, -32), Vector2(3, -30), Vector2(4, -26), Vector2(9, -21), Vector2(8, -11), Vector2(2, -7)])
	paper(Color("#efd2a7"), [Vector2(-2, -20), Vector2(6, -21), Vector2(8, -17),
		Vector2(10, -14), Vector2(8, -12), Vector2(6, -9), Vector2(1, -9), Vector2(-3, -14)])
	draw_line(Vector2(4, -17), Vector2(7, -17), Color("#4d3b28"), 1.2, true)
	draw_line(Vector2(-7, -23), Vector2(6, -24), Color("#c49a6c"), 1.5, true)
	draw_line(Vector2(-6, -24), Vector2(-3, -26), Color("#d9b982"), 1.1, true)

func _musician_sleeve(shoulder: Vector2, grip: Vector2) -> void:
	var edge := shoulder.direction_to(grip).orthogonal()
	var fold := shoulder.lerp(grip, 0.48)
	paper(Color("#173c32"), [shoulder - edge * 4, fold - edge * 4.5, grip - edge * 2,
		grip + edge * 2.1, fold + edge * 6.5, shoulder + edge * 4.2])
	paper(Color("#509072"), [shoulder - edge * 2, fold - edge * 2.8,
		grip - edge * 0.8, fold + edge * 3.4, shoulder + edge * 1.5])
	draw_line(grip - edge * 2.6, grip + edge * 2.6, Color("#d6b684"), 1.35, true)
	draw_circle(grip, 2.2, Color("#efd0a2"), true, -1, true)

func _draw_pipa(progress: float, release: float, timed: bool, back: Vector2, front: Vector2) -> void:
	_musician_sleeve(back, Vector2(13, 1))
	paper(Color("#393227"), [Vector2(-12, 0), Vector2(-9, -7), Vector2(-2, -9), Vector2(6, -5), Vector2(12, -3), Vector2(25, -3), Vector2(28, 0), Vector2(25, 3), Vector2(12, 3), Vector2(6, 5), Vector2(-2, 9), Vector2(-9, 7)])
	paper(Color("#c9965e"), [Vector2(-10, 0), Vector2(-7, -6), Vector2(-1, -7), Vector2(6, -4), Vector2(12, -2), Vector2(18, -2), Vector2(18, 2), Vector2(12, 2), Vector2(6, 4), Vector2(-1, 7), Vector2(-7, 6)])
	draw_line(Vector2(-6, -2), Vector2(23, -1), Color("#f5dfb5"), 1.0, true)
	draw_line(Vector2(-6, 2), Vector2(23, 1), Color("#f5dfb5"), 1.0, true)
	for x in [12.0, 16.0, 20.0, 24.0]:
		draw_line(Vector2(x, -2.8), Vector2(x, 2.8), Color("#a3523b"), 1.0, true)
	var sweep := smoothstep(0.0, 0.34, progress) - smoothstep(0.52, 1.0, progress) * 0.52
	var hand := Vector2(1.0 + 3.0 * release, lerpf(-8.0, 8.0, sweep) * release + 3.0 * (1.0 - release))
	draw_circle(Vector2(13, 1), 2.0, Color("#edd4a2"), true, -1, true)
	_musician_sleeve(front, hand)
	if release > 0.0 and progress < 0.48:
		var light := GOLD if timed else Color("#a5e4c0")
		draw_line(hand + Vector2(4, -6), hand + Vector2(6, 3), Color(light, 1.0 - progress / 0.48), 1.35, true)

func _draw_bells(progress: float, release: float, timed: bool, shoulder: Vector2) -> void:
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
	_musician_sleeve(shoulder, hand)
	draw_line(hand, hammer, Color("#684733"), 1.75, true)
	draw_circle(hammer, 2.35, GOLD if timed else Color("#d4a877"))

func _draw_effect(effect: Dictionary, crowded := false) -> void:
	var fraction: float = effect.age / effect.limit
	var world: Vector2 = effect.position
	var at := projection.to_screen(world)
	var tint := Color(GOLD, 0.9 * (1.0 - fraction))
	match effect.kind:
		"endless_lantern_burst":
			if endless != null:
				var glass_at := at - MASK_LIFT * projection.scale_at(world)
				var core := glass_at + (LANTERN_CORE[0] + LANTERN_CORE[2]) * 0.5 * LANTERN_GLASS_SCALE
				_endless_impacts.lantern_debris(projection, world, core, effect.age, crowded)
			else:
				_draw_lantern_burst(world, fraction)
		"endless_lantern_lit":
			arc_ring(at - Vector2(0, 12), 12.0 + 19.0 * fraction, Color(1.0, 0.66, 0.24, 1.0 - fraction), 2.5)
		"endless_shield_break", "endless_charge_stop":
			var heading: Vector2 = effect.direction
			if endless != null and effect.kind == "endless_shield_break":
				var facing := at.direction_to(projection.to_screen(world + heading * 26.0))
				_endless_impacts.shield_break(_shield_pose(at, facing), facing, effect.age, crowded)
				return
			var visual := at.direction_to(projection.to_screen(world + heading * 20.0))
			var pigment := Color("#a6d7ad") if effect.kind == "endless_shield_break" else Color("#f6a16b")
			_draw_torn_paper(at, visual, fraction, pigment, true, true, 11)
		"endless_clear":
			var vector: Vector2 = effect.direction
			_draw_torn_paper(at, Vector2(vector.x, vector.y * 0.78).normalized(), fraction, Color("#f1d59a"), false, true, 9)
		"endless_hurt":
			arc_ring(at, 15.0 + 42.0 * fraction, Color(1.0, 0.38, 0.24, 1.0 - fraction), 3.0)
		"escort_guard", "escort_checkpoint":
			var color := Color("#9ce7c4") if effect.kind == "escort_guard" else GOLD
			arc_ring(at, 14.0 + 27.0 * fraction, Color(color, 1.0 - fraction), 2.8)
		"escort_hurt", "escort_block":
			_draw_escort_contact(effect, at, fraction)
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
			_paper_waves.draw_impact(at, heading, fraction, effect.age, effect, crowded)
		"out":
			_draw_fall(world, effect.direction, int(effect.enemy), float(effect.age))

func _escort_impact_axis(effect: Dictionary) -> Vector2:
	var world: Vector2 = effect.position
	var direction: Vector2 = effect.direction
	return projection.to_screen(world).direction_to(projection.to_screen(world + direction * 24.0))

func _draw_escort_contact(effect: Dictionary, foot: Vector2, life: float) -> void:
	var heading := _escort_impact_axis(effect)
	var contact := (projection.to_screen(effect.contact) - foot).limit_length(9.0)
	var fade := 1.0 - smoothstep(0.18, 1.0, life)
	var fling := 1.0 - (1.0 - life) * (1.0 - life)
	if effect.kind == "escort_block":
		var ellipse := Vector2(1.0, 0.55)
		var toward := -heading
		var angle := (toward / ellipse).angle()
		var edge := foot + Vector2.from_angle(angle) * ellipse * 34.0 + contact * 0.24
		for side: float in [-1.0, 1.0]:
			var broken := PackedVector2Array()
			var slip := toward * (9.0 * fling) + heading.orthogonal() * (side * 7.0 * fling)
			for index in range(7):
				var arc := angle + side * (0.16 + 0.63 * index / 6.0)
				broken.append(foot + Vector2.from_angle(arc) * ellipse * 34.0 + slip)
			draw_polyline(broken, Color(0.05, 0.23, 0.19, fade), 6.0, true)
			draw_polyline(broken, Color(Color("#99dfca"), fade), 3.2, true)
		_escort_flakes(edge - Vector2(0, 2), toward, fling, fade, Color("#a5ebd2"), 5)
		return
	var at := foot + contact - heading * 9.0 - Vector2(0, 20)
	var tangent := heading.orthogonal()
	var reach := (22.0 if effect.attacker == PaperEnemies.Kind.BADGER else 18.0) + 6.0 * fling
	var crease := PackedVector2Array([at - tangent * reach - heading * 6.0,
		at - tangent * 6.0 + heading * 5.0, at, at + tangent * 6.0 + heading * 4.0,
		at + tangent * reach - heading * 7.0])
	draw_polyline(crease, Color(0.25, 0.07, 0.045, fade), 7.0, true)
	draw_polyline(crease, Color(Color("#ff9769"), fade), 3.5, true)
	_escort_flakes(at, heading, fling, fade, Color("#e6704e"), 8)

func _escort_flakes(at: Vector2, axis: Vector2, fling: float, fade: float, ink: Color, count: int) -> void:
	for index in range(count):
		var ray := axis.rotated(lerpf(-0.86, 0.86, float(index) / (count - 1)))
		var point := at + ray * (7.0 + fling * (20.0 + 7.0 * (index % 3)))
		var edge := ray.orthogonal() * (2.0 + index % 2)
		paper(Color(ink, fade), [point + ray * 5.0, point + edge, point - ray * 2.0, point - edge])
		draw_line(point - ray * 2.0, point + ray * 4.0, Color(Color("#ffdec0"), fade * 0.66), 1.0, true)

func _draw_lantern_burst(origin: Vector2, fraction: float) -> void:
	var fade := 1.0 - fraction
	var radius := minf(PaperEnemies.LANTERN_RADIUS, fraction * 0.60 * PaperEnemies.LANTERN_WAVE_SPEED)
	if radius < 2.0:
		return
	_floor_disc(origin, radius * 0.86, Color(0.80, 0.31, 0.12, 0.17 * fade))
	for sector in range(14):
		var angle := sector * TAU / 14.0
		var heading := Vector2.from_angle(angle)
		_floor_arc(origin, radius, angle, angle + 0.33, 0.0, Color(0.36, 0.12, 0.08, fade), 7.4)
		_floor_arc(origin, radius, angle, angle + 0.29, 0.0, Color(1.0, 0.69, 0.31, fade), 3.5)
		var base := origin + heading * radius
		var wing := heading.orthogonal() * (7.0 + 4.0 * fade)
		paper(Color(1.0, 0.48, 0.21, fade), [
			projection.to_screen(base - wing), projection.to_screen(base + heading * (18.0 + 10.0 * fade)),
			projection.to_screen(base + wing), projection.to_screen(base - heading * 13.0)])
	_floor_arc(origin, radius * 0.69, 0.0, TAU, 0.0, Color(1.0, 0.85, 0.53, fade * 0.70), 2.5)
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
	tucked = tucked.clamp(Vector2(16, 16), Vector2(944, 542))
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
	var fade := 1.0 - smoothstep(0.20, 1.0, life)
	var crest := GOLD if on_beat else Color("#f7e0b6")
	var total := pieces + (4 if ensemble else 2 if on_beat else 0)
	for index in range(total):
		var ray := heading.rotated(lerpf(-0.88, 0.88, float(index) / (total - 1)))
		var length := (7.0 + fling * (26.0 + (index % 4) * 8.0)) * (1.18 if ensemble else 1.0)
		var point := pivot + ray * length + Vector2(0, life * life * 9.0)
		var edge := ray.rotated(life * (4.0 if index % 2 == 0 else -4.0))
		var fold := edge.orthogonal() * (1.6 + (index % 3) * 0.8) * cos(life * 5.0 + index)
		var tip := point + edge * (3.5 + float(index % 3))
		var notch := point - edge * 2.0
		if fold.length_squared() > 0.01:
			paper(Color(tint.lerp(crest, 0.63), fade), [tip, point + fold, notch, point - fold])
			paper(Color(tint.darkened(0.18), fade * 0.78), [tip, notch, point - fold])
		draw_line(tip, notch, Color(crest, fade * 0.62), 0.8, true)
	if life < 0.38:
		var flash := 1.0 - life / 0.38
		draw_line(pivot - heading * 3.0, pivot + heading * (11.0 if ensemble else 7.0), Color(crest, flash), 2.0, true)
