extends RefCounted

const RULES = preload("res://data/demo.tres")
const Escort = preload("res://escort_run.gd")
const PaperEnemies = preload("res://paper_enemies.gd")
const BEAT := 60.0 / 112.0
const WINDOW := 0.100
const STEP := 1.0 / 120.0
const PREP := 4.0 * BEAT
const WAVE_TAIL := 0.30
const ECHO_TAIL := 0.20
const FIELD := Rect2(48, 37, 864, 486)
const LAMP := Vector2(480, 270)
const LAMP_RADIUS := 32.0
const PLAYER_SPEED := 225.0

enum State { READY, PREPARE, FIGHT, CHOOSE, WON, LOST }

class Monster:
	var id := 0
	var kind := 0
	var position := Vector2.ZERO
	var velocity := Vector2.ZERO
	var radius := 12.0
	var speed := 59.0
	var inertia := 1.0
	var stun := 0.0
	var chain: Chain
	var health := 1.0
	var vanish_at := INF

class Chain:
	var contacts: Dictionary = {}
	var count := 0
	var transfer := 0.84
	var damage := 1.0

class Shot:
	var id := 0
	var instrument := 0
	var origin := Vector2.ZERO
	var direction := Vector2.RIGHT
	var tint := Color.WHITE
	var form := "line"
	var range_px := 0.0
	var speed := 0.0
	var force := 0.0
	var travel := 0.0
	var width := 0.0
	var half_angle := 0.0
	var age := 0.0
	var on_beat := false
	var ensemble := false
	var echo := false
	var guarded_traveler := false
	var hits: Dictionary = {}
	var chain: Chain
	var damage := 1.0
	var nearest_first := false
	var lantern_burst := false

	func travel_time() -> float:
		return range_px / speed

	func is_propagating() -> bool:
		return age < travel_time()

	func is_expired() -> bool:
		var tail := 0.18 if lantern_burst else ECHO_TAIL if echo else WAVE_TAIL
		return age > travel_time() + tail

var state: State = State.READY
var time := 0.0
var phase := 0.0
var wave := 0
var position := Vector2(480, 362)
var aim := Vector2.UP
var equipped := 1
var levels := PackedInt32Array([0, 0, 0])
var ready_at := PackedFloat64Array([0.0, 0.0, 0.0])
var lamps := 3
var shield := false
var combo := 0
var ensembles := 0
var clears := 0
var score := 0
var best_chain := 0
var choices := 0
var clean_notes := 0
var notes := 0
var last_fire := -1.0
var last_good_beat := -1
var monsters: Array[Monster] = []
var shots: Array[Shot] = []
var events: Array[Dictionary] = []
var practicing := false
var escort: Escort
var _instruments: Array[Resource] = RULES.instruments
var _waves: Array[Resource] = RULES.waves
var _echoes: Array[Dictionary] = []
var _spawn_index := 0
var _next_id := 0
var _next_shot_id := 0

func _init(story_combat := false) -> void:
	if story_combat:
		_instruments = RULES.instruments.duplicate()
		var pipa := _instruments[0].duplicate()
		pipa.width = 22.0
		_instruments[0] = pipa
		var bells := _instruments[2].duplicate()
		bells.reach = 170.0
		bells.wave_speed = 1050.0
		bells.cooldown = 0.90
		_instruments[2] = bells

static func beat_near(value: float) -> bool:
	return absf(value - roundf(value / BEAT) * BEAT) <= WINDOW + 0.000001

func beat_duration() -> float:
	return BEAT

func prepare_time() -> float:
	return 4.0 * beat_duration()

func rhythm_time(fraction := 0.0) -> float:
	return phase + fraction

func beat_index(at: float) -> int:
	return roundi(at / BEAT)

func beat_at(index: int) -> float:
	return index * BEAT

func beat_is_near(at: float) -> bool:
	return absf(at - beat_at(beat_index(at))) <= WINDOW + 0.000001

func beat_ruler(at: float) -> float:
	return fposmod(at / BEAT + 0.5, 1.0)

func begin(count_in := true) -> void:
	phase = 0.0 if count_in else prepare_time()
	_spawn_index = 0
	combo = 0
	last_good_beat = -1
	state = State.PREPARE if count_in else State.FIGHT

func start_practice() -> void:
	practicing = true
	lamps = 0
	begin(false)

func start_battle(waves: Array[Resource]) -> void:
	_waves = waves
	practicing = false
	lamps = 3
	begin()

func start_escort(from_bridge: bool) -> void:
	escort = Escort.new(from_bridge)
	position = escort.traveler + Vector2(-68, 45)
	aim = Vector2.RIGHT
	begin()

func wave_count() -> int:
	return _waves.size()

func instrument(index: int) -> Resource:
	return _instruments[index]

func wave_data() -> Resource:
	return _waves[wave]

func incoming(horizon: float) -> PackedVector2Array:
	var positions := PackedVector2Array()
	if escort != null or practicing or (state != State.FIGHT and state != State.PREPARE):
		return positions
	var entries: PackedVector4Array = wave_data().spawns
	for index in range(_spawn_index, entries.size()):
		if entries[index].w - (phase - PREP) > horizon:
			break
		positions.append(Vector2(entries[index].x, entries[index].y))
	return positions

func choose(index: int) -> bool:
	if state != State.CHOOSE or index < 0 or index >= levels.size():
		return false
	if levels[index] < 2:
		levels[index] += 1
	elif lamps < 3:
		lamps += 1
	else:
		shield = true
	choices += 1
	wave += 1
	begin()
	return true

func cooldown(index: int) -> float:
	var data := instrument(index)
	return data.upgrade_values[0] if index == 2 and levels[index] > 0 else data.cooldown

func spawn(where: Vector2, kind: int) -> Monster:
	var monster := _new_monster()
	_next_id += 1
	monster.id = _next_id
	monster.kind = kind
	monster.position = where
	if kind == 1:
		monster.speed = 89.0
		monster.radius = 10.0
		monster.inertia = 0.9
	elif kind == 2:
		monster.speed = 44.0
		monster.radius = 19.0
		monster.inertia = 0.60
	monsters.append(monster)
	events.append({"kind": "spawn", "position": where, "enemy": kind})
	return monster

func _new_monster() -> Monster:
	return Monster.new()

func cast(direction: Vector2, fraction := 0.0) -> Shot:
	var stamp := time + fraction
	if state != State.FIGHT or stamp + 0.000001 < ready_at[equipped] or stamp + 0.000001 < last_fire + 0.21:
		return null
	ready_at[equipped] = stamp + cooldown(equipped)
	last_fire = stamp
	return _timed_shot(direction, stamp, fraction)

func _timed_shot(direction: Vector2, stamp: float, fraction: float) -> Shot:
	if direction.length_squared() > 0.01:
		aim = direction.normalized()
	var rhythm := rhythm_time(fraction)
	var index := beat_index(rhythm)
	var hit_beat := absf(rhythm - beat_at(index)) <= WINDOW + 0.000001 and index != last_good_beat
	var ensemble := false
	notes += 1
	if hit_beat:
		last_good_beat = index
		clean_notes += 1
		combo += 1
		if combo == 3:
			combo = 0
			ensembles += 1
			ensemble = true
	else:
		combo = 0
	var result := _make_shot(equipped, position, aim, hit_beat, ensemble)
	shots.append(result)
	if equipped == 2 and levels[2] == 2 and hit_beat:
		_echoes.append({"at": stamp + float(instrument(2).upgrade_values[1]), "shot": result})
	return result

func _make_shot(index: int, start: Vector2, direction: Vector2, timed: bool, ensemble: bool) -> Shot:
	var data := instrument(index)
	var shot := _new_shot()
	_next_shot_id += 1
	shot.id = _next_shot_id
	shot.instrument = index
	shot.origin = start
	shot.direction = direction
	shot.tint = data.tint
	shot.form = data.form
	shot.range_px = data.reach * (1.32 if ensemble else 1.10 if timed else 1.0)
	shot.force = data.force * (2.12 if ensemble else 1.53 if timed else 1.0)
	shot.speed = data.wave_speed
	shot.width = data.width * (1.30 if index == 0 and levels[0] == 2 else 1.0)
	shot.half_angle = data.angle * (1.20 if index == 1 and levels[1] == 2 else 1.0)
	shot.on_beat = timed
	shot.ensemble = ensemble
	shot.chain = Chain.new()
	if index == 1 and levels[1] > 0:
		shot.chain.transfer = data.upgrade_values[0]
	if escort != null:
		shot.damage = 3.0 if ensemble else 2.0 if timed else 1.0
		shot.chain.damage = shot.damage
	return shot

func _lantern_burst(at: Vector2) -> Shot:
	var blast := _make_shot(2, at, Vector2.RIGHT, false, false)
	blast.lantern_burst = true
	blast.range_px = PaperEnemies.LANTERN_RADIUS
	blast.speed = PaperEnemies.LANTERN_WAVE_SPEED
	blast.damage = PaperEnemies.LANTERN_DAMAGE
	blast.force = PaperEnemies.LANTERN_FORCE
	blast.echo = true
	blast.chain = null
	return blast

func _new_shot() -> Shot:
	return Shot.new()

static func contains(shot: Shot, monster: Monster) -> bool:
	return reaches(shot, monster.position, monster.radius)

static func reaches(shot: Shot, point: Vector2, radius: float) -> bool:
	return shot.origin.distance_to(point) <= shot.travel + radius and covers_direction(shot, point, radius)

static func covers_direction(shot: Shot, point: Vector2, radius: float) -> bool:
	if shot.form == "ring":
		return true
	var offset := point - shot.origin
	var along := offset.dot(shot.direction)
	if along < -radius:
		return false
	var across := absf(shot.direction.cross(offset))
	var width := shot.width if shot.form == "line" else tan(shot.half_angle) * along + 12.0
	return across <= width * (1.27 if shot.ensemble else 1.0) + radius

func _push(monster: Monster, direction: Vector2, force: float, chain: Chain, tint: Color, shot: Shot = null) -> bool:
	var heading := direction.normalized()
	if escort != null:
		force = escort.hit_force(self, monster, heading, force, chain, shot)
		if force < 0.0:
			return false
	monster.velocity = heading * force * monster.inertia
	monster.stun = 0.34
	monster.chain = chain
	events.append({
		"kind": "hit", "position": monster.position, "tint": tint, "direction": heading, "time": time,
		"monster_id": monster.id, "instrument": shot.instrument if shot != null else -1,
		"shot_id": shot.id if shot != null else 0,
		"direct": shot != null, "on_beat": shot != null and shot.on_beat, "ensemble": shot != null and shot.ensemble,
		"first_ensemble": shot != null and shot.ensemble and shot.hits.size() == 1, "echo": shot != null and shot.echo,
		"force": monster.velocity.length(),
	})
	return true

func _advance_shots(dt: float) -> void:
	while not _echoes.is_empty() and time >= _echoes[0].at:
		var base: Shot = _echoes.pop_front().shot
		var echo := _make_shot(2, base.origin, base.direction, false, false)
		echo.range_px = base.range_px * 0.70
		echo.force = base.force * 0.40
		echo.damage = base.damage * 0.65
		echo.chain = base.chain
		echo.echo = true
		shots.append(echo)
		events.append({"kind": "echo", "position": base.origin})
	for shot in shots:
		if not _advance_shot(shot, dt):
			continue
		if escort != null and shot.instrument == 2 and shot.on_beat and not shot.guarded_traveler and reaches(shot, escort.traveler, 15.0):
			shot.guarded_traveler = true
			escort.shield(self)
		var targets: Array[Monster] = []
		for monster in monsters:
			if monster.health > 0.0 and not shot.hits.has(monster.id) and contains(shot, monster):
				targets.append(monster)
		if (shot.nearest_first or (shot.instrument == 0 and levels[0] > 0)) and targets.size() > 1:
			targets.sort_custom(func(a: Monster, b: Monster) -> bool:
				var distance_a := a.position.distance_squared_to(shot.origin)
				var distance_b := b.position.distance_squared_to(shot.origin)
				return a.id < b.id if is_equal_approx(distance_a, distance_b) else distance_a < distance_b)
		for monster in targets:
			var force := shot.force
			if shot.instrument == 0 and levels[0] > 0 and not shot.hits.is_empty():
				force *= 1.0 + float(instrument(0).upgrade_values[0])
			shot.hits[monster.id] = true
			var direction := shot.direction
			if shot.form == "ring" and not monster.position.is_equal_approx(shot.origin):
				direction = shot.origin.direction_to(monster.position)
			_push(monster, direction, force, shot.chain, shot.tint, shot)
	for index in range(shots.size() - 1, -1, -1):
		if shots[index].is_expired():
			shots.remove_at(index)

func _advance_shot(shot: Shot, dt: float) -> bool:
	var propagate := shot.is_propagating()
	shot.age += dt
	shot.travel = minf(shot.range_px, shot.age * shot.speed)
	return propagate

func _advance_monsters(dt: float) -> void:
	_move_monsters(dt, LAMP)
	_resolve_chain_hits()
	if escort != null:
		escort.finish(self)
		return
	var survivors: Array[Monster] = []
	for monster in monsters:
		if not FIELD.has_point(monster.position):
			clears += 1
			score += 20 if monster.kind == 2 else 10
			events.append({"kind": "out", "position": monster.position, "direction": monster.velocity.normalized(), "enemy": monster.kind, "monster_id": monster.id})
		elif monster.position.distance_to(LAMP) < LAMP_RADIUS + monster.radius * 0.5:
			if shield:
				shield = false
				events.append({"kind": "shield", "position": LAMP})
			elif lamps > 0:
				lamps -= 1
				events.append({"kind": "lamp", "position": LAMP})
		else:
			survivors.append(monster)
	monsters = survivors
	if lamps == 0 and not practicing:
		state = State.LOST

func _move_monsters(dt: float, target: Vector2) -> void:
	for monster in monsters:
		monster.stun = maxf(0.0, monster.stun - dt)
		var walk := _monster_walk(monster, target, dt)
		var next_position := monster.position + (monster.velocity + walk) * dt
		monster.position = escort.threat_motion(monster, next_position) if escort != null else next_position
		monster.velocity *= exp(-2.95 * dt)

func _monster_walk(monster: Monster, target: Vector2, _dt: float) -> Vector2:
	if escort != null:
		return escort.walk(self, monster, _dt)
	if monster.stun <= 0.0 and monster.health > 0.0:
		return monster.position.direction_to(target) * monster.speed
	return Vector2.ZERO

func _resolve_chain_hits() -> void:
	for leader in monsters:
		var speed := leader.velocity.length()
		if speed < PaperEnemies.CARRY_SPEED or leader.chain == null:
			continue
		for other in monsters:
			if other == leader or other.health <= 0.0 or leader.chain.contacts.has(other.id):
				continue
			var offset := other.position - leader.position
			if (
				offset.length() > leader.radius + other.radius + 4.0
				or leader.velocity.dot(offset) <= 0.0
				or other.velocity.length() > speed * 0.72
			):
				continue
			var direction := leader.velocity + offset * 5.0
			if not _push(other, direction, speed * leader.chain.transfer, leader.chain, Color("#ffe5a4")):
				leader.chain.contacts[other.id] = true
				continue
			leader.chain.contacts[leader.id] = true
			leader.chain.contacts[other.id] = true
			leader.chain.count += 1
			best_chain = maxi(best_chain, leader.chain.count)
			score += 5
			leader.velocity *= 0.78
			events.append({"kind": "chain", "position": other.position, "direction": direction.normalized(),
				"count": leader.chain.count, "chain": leader.chain})

func tick(dt: float, move := Vector2.ZERO) -> void:
	if state != State.FIGHT and state != State.PREPARE:
		return
	time += dt
	phase += dt
	var next_position := position + move.limit_length() * PLAYER_SPEED * dt
	var walkable := FIELD.grow(-12.0)
	position = escort.walkable(next_position, position) if escort != null else next_position.clamp(walkable.position, walkable.end)
	if state == State.PREPARE:
		if phase < PREP:
			return
		state = State.FIGHT
	if escort != null:
		escort.step(self, dt)
		_advance_shots(dt)
		_advance_monsters(dt)
		if escort.charms == 0 or escort.traveler.x >= Escort.GATE:
			state = State.LOST if escort.charms == 0 else State.WON
			shots.clear()
		return
	if practicing:
		_advance_shots(dt)
		_advance_monsters(dt)
		return
	var entries: PackedVector4Array = wave_data().spawns
	while _spawn_index < entries.size() and phase - PREP + 0.000001 >= entries[_spawn_index].w:
		var entry := entries[_spawn_index]
		spawn(Vector2(entry.x, entry.y), int(entry.z))
		_spawn_index += 1
	_advance_shots(dt)
	_advance_monsters(dt)
	if state == State.FIGHT and monsters.is_empty() and _spawn_index == entries.size():
		state = State.WON if wave == wave_count() - 1 else State.CHOOSE
		_echoes.clear()
		shots.clear()
