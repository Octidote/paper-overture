extends "res://stage_model.gd"

const CustomSong = preload("res://custom_song.gd")

const ForestView = preload("res://forest_projection.gd")
const WORLD := Rect2(0, 0, 3600, 2600)
const VIEW_SIZE := Vector2(1250, 780)
const START := Vector2(1810, 1305)
const FOREST := Vector2(820, 740)
const THEATRE := Vector2(2900, 1880)
const MAX_ENEMIES := 72
const MAX_DROPS := 160
const MAX_STAMINA := 5
const FIRST_UPGRADE_XP := 9
const PICKUP_MAX := 144.0
const HASTE_MIN := 0.45
const LOOT := [1, 2, 3, 3, 3, 3]
const HEALTH := PaperEnemies.HEALTH
const LANTERN_FUSE := PaperEnemies.LANTERN_FUSE
const LATE_START := 180.0
const TIDE_DURATION := 10.0
const TIDE_BEATS := [0.0, 2.5, 5.0]
const INWARD := [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]
const STEP_BACK_TIME := 0.14
const STEP_BACK_DISTANCE := 72.0
const WALK_CHARGE := 140.0
const WALK_RING_RADIUS := 92.0
const WALK_RING_TIME := 0.48
const BRANCH_NAMES := [["贯弦", "回弦"], ["冲台", "踏风"], ["定钟", "行钟"]]
const INSTRUMENT_HINTS := ["远处穿透一列纸妖。", "朝前吹出扇形强音。", "震开身边的纸妖。"]
const BRANCH_DESCRIPTIONS := [
	[["第二次命中延长射程。", "第三次命中向前再扫一道宽弦。"],
		["音浪到头折向你当时的位置，回程伤害为去程的六成。", "同一只纸妖被来回打中时，回程造成全额伤害。"]],
	[["第一只纸妖飞得更猛，撞到后排时传递 95% 推力。", "同一串连撞的第二个撞点震开一圈。"],
		["朝追兵瞄准，后退时踩准出招，乐师会快撤一步。", "快撤期间挡一次接触。"]],
	[["踩准留下钟纹，下一拍在原地回响。", "钟纹连续回响两拍。"],
		["手持编钟走动蓄力，下一击变成随身钟圈。", "钟圈震开三只纸妖，收钟时再震一次。"]]
]

enum Wave { NORMAL, PIERCE, RETURN_OUT, RETURN_IN, WALK, SECONDARY }
const Kind = PaperEnemies.Kind
const Rush = PaperEnemies.Rush
enum Tide { LANTERNS, SHIELDS, CHARGE, MIXED }

class EndlessShot extends Shot:
	var wave := Wave.NORMAL
	var rank := 0
	var followup := false
	var outbound_hits: Dictionary = {}

class ImpactChain extends Chain:
	var main_shot_hits: Dictionary
	var burst_origin := Vector2.INF

class PaperEnemy extends Monster:
	var fuse_at := INF
	var shield_intact := false
	var facing := Vector2.RIGHT
	var formation_leader: PaperEnemy
	var formation_offset := Vector2.ZERO
	var rush := Rush.HUNT
	var rush_until := 0.0
	var rush_from := Vector2.ZERO
	var rush_to := Vector2.ZERO
	var rush_ready_at := 0.0

class BellMark:
	var source: EndlessShot
	var beat_at := 0.0
	var remaining := 0

class Drop:
	var position: Vector2
	var value: int
	var attracted := false

	func _init(at: Vector2, amount: int) -> void:
		position = at
		value = amount

var unlocked := PackedByteArray([0, 0, 0])
var branches := PackedInt32Array([-1, -1, -1])
var ranks := PackedInt32Array([0, 0, 0])
var drops: Array[Drop] = []
var stamina := MAX_STAMINA
var safe_until := -1.0
var survival := 0.0
var experience := 0
var level := 1
var damage_scale := 1.0
var cooldown_scale := 1.0
var pickup_range := 54.0
var bell_charge := 0.0
var bell_mark: BellMark
var active_badger: PaperEnemy
var custom_song: CustomSong.Track
var song_time := 0.0
var tide := -1
var retreat_left := 0.0
var retreat_protected := false
var _retreat_direction := Vector2.ZERO
var _guarded_monster := -1
var _followups: Array[EndlessShot] = []
var _bursts: Array[ImpactChain] = []
var _spawn_at := 0.35
var _batch := 0
var _last_side := -1
var _intro := 0
var _tide_cycle := 0
var _tide_batch := 0
var _tide_side := 0
var _random := RandomNumberGenerator.new()

func _init(starting_instrument := 1) -> void:
	position = START
	equipped = starting_instrument
	unlocked[equipped] = 1
	_random.randomize()

func camera_center() -> Vector2:
	return position.clamp(ForestView.VIEW_AT / ForestView.STRETCH,
		WORLD.end - (VIEW_SIZE - ForestView.VIEW_AT) / ForestView.STRETCH)

func view_rect() -> Rect2:
	return Rect2(camera_center() - ForestView.VIEW_AT / ForestView.STRETCH, VIEW_SIZE / ForestView.STRETCH)

func current_area() -> String:
	if position.x < 1340.0:
		return "松径"
	if position.x > 2450.0:
		return "野外戏台"
	return "灯镇"

func needed() -> int:
	return FIRST_UPGRADE_XP + (level - 1) * 3

func needs_branch(index: int) -> bool:
	return index in [0, 1, 2] and unlocked[index] != 0 and ranks[index] == 0

func branch_name(index: int) -> String:
	return BRANCH_NAMES[index][branches[index]] if branches[index] >= 0 else ""

func upgrade_title(index: int) -> String:
	if unlocked[index] == 0:
		return "解锁%s" % instrument(index).title
	if ranks[index] < 2:
		return "选择流派" if ranks[index] == 0 else branch_name(index) + " · 二阶"
	if index == 1 and cooldown_scale > HASTE_MIN:
		return "快拍"
	if index == 2 and pickup_range < PICKUP_MAX:
		return "广拾"
	return "强音"

func upgrade_detail(index: int) -> String:
	if unlocked[index] == 0:
		return INSTRUMENT_HINTS[index]
	if ranks[index] == 0:
		return " / ".join(BRANCH_NAMES[index])
	if ranks[index] == 1:
		return BRANCH_DESCRIPTIONS[index][branches[index]][1]
	if index == 1 and cooldown_scale > HASTE_MIN:
		return "乐器冷却缩短 8%。"
	if index == 2 and pickup_range < PICKUP_MAX:
		return "经验拾取范围增加 24。"
	return "音浪伤害提高 10%。"

func upgrade_header(index: int) -> String:
	var title: String = instrument(index).title
	if unlocked[index] == 0:
		return "新增乐器"
	return title if ranks[index] < 2 else "通用强化"

func choose(index: int) -> bool:
	if not _can_upgrade(index) or needs_branch(index):
		return false
	if unlocked[index] == 0:
		unlocked[index] = 1
	elif ranks[index] == 1:
		ranks[index] = 2
	elif index == 1 and cooldown_scale > HASTE_MIN:
		cooldown_scale = maxf(HASTE_MIN, cooldown_scale * 0.92)
	elif index == 2 and pickup_range < PICKUP_MAX:
		pickup_range = minf(PICKUP_MAX, pickup_range + 24.0)
	else:
		damage_scale += 0.10
	_finish_upgrade()
	return true

func choose_branch(index: int, branch: int) -> bool:
	if not _can_upgrade(index) or not needs_branch(index) or branch not in [0, 1]:
		return false
	branches[index] = branch
	ranks[index] = 1
	_finish_upgrade()
	return true

func _can_upgrade(index: int) -> bool:
	return state == State.CHOOSE and index in [0, 1, 2] and experience >= needed()

func _finish_upgrade() -> void:
	experience -= needed()
	level += 1
	choices += 1
	state = State.CHOOSE if experience >= needed() else State.FIGHT

func cooldown(index: int) -> float:
	return super.cooldown(index) * cooldown_scale

func beat_duration() -> float:
	return super.beat_duration() if custom_song == null else 60.0 / custom_song.bpm

func rhythm_time(fraction := 0.0) -> float:
	if custom_song == null:
		return super.rhythm_time(fraction)
	return phase + fraction - prepare_time() if state == State.PREPARE else song_time

func beat_index(at: float) -> int:
	if custom_song == null:
		return super.beat_index(at)
	if state == State.PREPARE:
		return roundi((at - custom_song.beats[0]) / beat_duration())
	return custom_song.nearest_beat(at)

func beat_at(index: int) -> float:
	if custom_song == null:
		return super.beat_at(index)
	if state == State.PREPARE:
		return custom_song.beats[0] + index * beat_duration()
	return custom_song.beat_at(index)

func beat_ruler(at: float) -> float:
	if custom_song == null:
		return super.beat_ruler(at)
	if state == State.PREPARE:
		return fposmod((at - custom_song.beats[0]) / beat_duration() + 0.5, 1.0)
	return custom_song.ruler(at)

func cast(direction: Vector2, fraction := 0.0) -> Shot:
	return cast_moving(direction, fraction, Vector2.ZERO)

func cast_moving(direction: Vector2, fraction: float, movement: Vector2) -> Shot:
	if unlocked[equipped] == 0:
		return null
	var shot := super.cast(direction, fraction) as EndlessShot
	if shot == null:
		return null
	shot.damage = damage_scale * (3.0 if shot.ensemble else 2.0 if shot.on_beat else 1.0)
	shot.chain.damage = shot.damage
	shot.rank = ranks[equipped]
	if shot.rank == 0:
		return shot
	match equipped:
		0:
			shot.wave = Wave.PIERCE if branches[0] == 0 else Wave.RETURN_OUT
			shot.nearest_first = shot.wave == Wave.PIERCE
		1:
			if branches[1] == 0:
				shot.nearest_first = true
				shot.force *= 1.25
				shot.chain.transfer = 0.95
				if shot.rank == 2:
					var chain := ImpactChain.new()
					chain.transfer = shot.chain.transfer
					chain.main_shot_hits = shot.hits
					chain.damage = shot.damage
					shot.chain = chain
			elif shot.on_beat and movement.normalized().dot(shot.direction) <= -0.5:
				_retreat_direction = movement.normalized()
				retreat_left = STEP_BACK_TIME
				retreat_protected = shot.rank == 2
				_guarded_monster = -1
		2:
			if branches[2] == 0 and shot.on_beat:
				_ring_mark(rhythm_time(fraction))
				bell_mark = BellMark.new()
				bell_mark.source = shot
				bell_mark.beat_at = beat_at(last_good_beat + 1)
				bell_mark.remaining = shot.rank
			elif branches[2] == 1 and bell_charge >= WALK_CHARGE:
				bell_charge = 0.0
				shot.wave = Wave.WALK
				shot.range_px = WALK_RING_RADIUS
				shot.speed = WALK_RING_RADIUS / WALK_RING_TIME
	return shot

func _new_shot() -> Shot:
	return EndlessShot.new()

func tick(dt: float, move := Vector2.ZERO) -> void:
	if state not in [State.PREPARE, State.FIGHT]:
		return
	time += dt
	phase += dt
	_walk(move, dt)
	var preparation := prepare_time()
	if state == State.PREPARE:
		if phase < preparation:
			return
		state = State.FIGHT
	survival = maxf(0.0, phase - preparation)
	if survival >= _spawn_at:
		_spawn_group()
	_ring_mark(rhythm_time())
	_advance_shots(dt)
	_finish_waves()
	_move_monsters(dt, position)
	_release_lanterns()
	_resolve_chain_hits()
	_release_bursts()
	_finish_units()
	if retreat_left <= 0.0:
		retreat_protected = false
	_collect(dt)
	if stamina == 0:
		state = State.LOST
	elif experience >= needed():
		state = State.CHOOSE

func incoming(_horizon: float) -> PackedVector2Array:
	return PackedVector2Array()

func _new_monster() -> Monster:
	return PaperEnemy.new()

func spawn(where: Vector2, kind: int) -> Monster:
	var monster := super.spawn(where, kind) as PaperEnemy
	monster.health = HEALTH[kind]
	monster.facing = where.direction_to(position)
	if monster.facing == Vector2.ZERO:
		monster.facing = Vector2.RIGHT
	match kind:
		Kind.LANTERN:
			monster.radius = 17.0
		Kind.SHIELD:
			monster.radius = 18.0
			monster.speed = 52.0
			monster.inertia = 0.83
			monster.shield_intact = true
		Kind.BADGER:
			monster.radius = 16.0
			monster.speed = 67.0
			monster.inertia = 0.83
	return monster

func _walk(move: Vector2, dt: float) -> void:
	var before := position
	var stride := move.limit_length() * PLAYER_SPEED * dt
	var retreating := retreat_left > 0.0
	if retreating:
		var duration := minf(dt, retreat_left)
		stride = _retreat_direction * (STEP_BACK_DISTANCE / STEP_BACK_TIME * duration)
		retreat_left -= duration
	var walkable := WORLD.grow(-22.0)
	position = (position + stride).clamp(walkable.position, walkable.end)
	var moved := before.distance_to(position)
	if retreating and moved < 0.10:
		retreat_left = 0.0
		retreat_protected = false
	elif not retreating and state == State.FIGHT and equipped == 2 and branches[2] == 1:
		bell_charge = minf(WALK_CHARGE, bell_charge + moved)

func _push(monster: Monster, direction: Vector2, force: float, chain: Chain, tint: Color, shot: Shot = null) -> bool:
	if monster.health <= 0.0:
		return false
	var enemy := monster as PaperEnemy
	var wave := shot as EndlessShot
	if wave != null and wave.instrument == 1 and wave.nearest_first and wave.hits.size() > 1:
		force /= 1.25
	var damage := shot.damage if shot != null else (maxf(1.0, chain.damage * 0.75) if chain != null else 1.0)
	if wave != null and wave.wave == Wave.RETURN_IN and wave.rank == 2 and wave.outbound_hits.has(monster.id):
		damage /= 0.60
	var from_blast := shot != null and shot.lantern_burst
	if enemy.shield_intact:
		if shot == null or from_blast or not PaperEnemies.front_hit(direction, enemy.facing):
			enemy.shield_intact = false
			events.append({"kind": "endless_shield_break", "position": enemy.position, "direction": enemy.facing})
		else:
			force *= PaperEnemies.SHIELD_FORCE
			damage *= PaperEnemies.SHIELD_DAMAGE
	elif enemy.formation_leader != null and enemy.formation_leader.shield_intact and shot != null and not from_blast:
		if PaperEnemies.front_hit(direction, enemy.formation_leader.facing):
			force *= 0.50
			damage *= 0.55
	var charging := enemy.kind == Kind.BADGER and enemy.rush in [Rush.WARN, Rush.CHARGE]
	if charging:
		if PaperEnemies.stops_rush(shot):
			_stop_rush(enemy)
			events.append({"kind": "endless_charge_stop", "position": enemy.position, "direction": direction})
		else:
			force = 0.0
	if not super._push(monster, direction, force, chain, tint, shot):
		return false
	var lights := enemy.kind == Kind.LANTERN and PaperEnemies.lights_lantern(shot, chain)
	if lights and enemy.fuse_at == INF:
		enemy.fuse_at = time + LANTERN_FUSE
		events.append({"kind": "endless_lantern_lit", "position": enemy.position})
	if enemy.fuse_at == INF:
		monster.health -= damage
		if monster.health <= 0.0:
			monster.vanish_at = time + (PaperEnemies.CARRY_TIME if monster.velocity.length() >= PaperEnemies.CARRY_SPEED else 0.13)
			if enemy == active_badger:
				active_badger = null
	if wave != null and wave.wave == Wave.PIERCE:
		if wave.hits.size() == 2:
			wave.range_px += 120.0
		elif wave.rank == 2 and wave.hits.size() == 3:
			var wider := _secondary(wave, monster.position + wave.direction * monster.radius, wave.direction, 125.0, 0.75)
			wider.width = 46.0
			wider.hits = wave.hits
			_followups.append(wider)
	elif shot == null and chain is ImpactChain and chain.count == 1 and chain.burst_origin == Vector2.INF:
		chain.burst_origin = monster.position
		_bursts.append(chain)
	return true

func _release_lanterns() -> void:
	for enemy: PaperEnemy in monsters:
		if time < enemy.fuse_at:
			continue
		enemy.fuse_at = INF
		enemy.health = 0.0
		enemy.vanish_at = time
		var at := enemy.position.clamp(WORLD.position, WORLD.end - Vector2.ONE)
		shots.append(_lantern_burst(at))
		events.append({"kind": "endless_lantern_burst", "position": at, "time": time})

func _monster_walk(monster: Monster, target: Vector2, dt: float) -> Vector2:
	var enemy := monster as PaperEnemy
	if enemy.health <= 0.0 or enemy.fuse_at < INF:
		return Vector2.ZERO
	if enemy.kind == Kind.BADGER:
		return _badger_walk(enemy, target, dt)
	if enemy.formation_leader != null:
		var leader := enemy.formation_leader
		if leader.health <= 0.0 or leader.fuse_at < INF or (leader.kind == Kind.SHIELD and not leader.shield_intact):
			enemy.formation_leader = null
		else:
			target = leader.position + enemy.formation_offset
			if enemy.stun <= 0.0:
				return ((target - enemy.position) / dt).limit_length(enemy.speed)
	return super._monster_walk(monster, target, dt)

func _badger_walk(enemy: PaperEnemy, target: Vector2, dt: float) -> Vector2:
	match enemy.rush:
		Rush.WARN:
			if time >= enemy.rush_until:
				enemy.rush = Rush.CHARGE
				enemy.stun = 0.0
			else:
				return Vector2.ZERO
		Rush.RECOVER:
			if time < enemy.rush_until:
				return Vector2.ZERO
			enemy.rush = Rush.HUNT
	if enemy.rush == Rush.CHARGE:
		var step := enemy.rush_to - enemy.position
		if step.length_squared() <= 1.0:
			_stop_rush(enemy)
			return Vector2.ZERO
		return (step / dt).limit_length(PaperEnemies.RUSH_SPEED)
	if active_badger == null and time >= enemy.rush_ready_at and enemy.stun <= 0.0 \
			and enemy.position.distance_squared_to(target) <= 248.0 * 248.0 and view_rect().grow(-24.0).has_point(enemy.position):
		active_badger = enemy
		enemy.rush = Rush.WARN
		enemy.rush_until = time + PaperEnemies.RUSH_WARNING
		enemy.velocity = Vector2.ZERO
		enemy.rush_from = enemy.position
		enemy.facing = enemy.position.direction_to(target)
		if enemy.facing == Vector2.ZERO:
			enemy.facing = Vector2.RIGHT
		var bounds := WORLD.grow(-14.0)
		enemy.rush_to = (enemy.position + enemy.facing * 290.0).clamp(bounds.position, bounds.end)
		events.append({"kind": "endless_charge_warn", "position": enemy.position})
		return Vector2.ZERO
	return super._monster_walk(enemy, target, dt)

func _stop_rush(enemy: PaperEnemy) -> void:
	enemy.rush = Rush.RECOVER
	enemy.rush_until = time + PaperEnemies.RUSH_RECOVERY
	enemy.rush_ready_at = time + PaperEnemies.RUSH_WIND_DOWN
	active_badger = null

func _advance_shot(shot: Shot, dt: float) -> bool:
	var wave := shot as EndlessShot
	if wave != null and wave.wave == Wave.WALK and shot.age < WALK_RING_TIME:
		shot.origin = position
		shot.age += dt
		shot.travel = WALK_RING_RADIUS
		return true
	return super._advance_shot(shot, dt)

func _finish_waves() -> void:
	for shot: EndlessShot in shots:
		if shot.wave not in [Wave.RETURN_OUT, Wave.WALK] or shot.followup or shot.age < shot.range_px / shot.speed:
			continue
		shot.followup = true
		match shot.wave:
			Wave.RETURN_OUT:
				var end := (shot.origin + shot.direction * shot.range_px).clamp(WORLD.position, WORLD.end)
				var reach := end.distance_to(position)
				if reach < 2.0:
					continue
				var reverse := _secondary(shot, end, end.direction_to(position), reach, 0.60)
				reverse.wave = Wave.RETURN_IN
				reverse.outbound_hits = shot.hits.duplicate()
				reverse.force = shot.force * 0.55
				_followups.append(reverse)
			Wave.WALK:
				if shot.rank == 2 and shot.hits.size() >= 3:
					var tail := _secondary(shot, shot.origin, shot.direction, 145.0, 0.65)
					tail.hits = shot.hits
					_followups.append(tail)
	shots.append_array(_followups)
	_followups.clear()

func _secondary(source: EndlessShot, origin: Vector2, direction: Vector2, reach: float, strength: float) -> EndlessShot:
	var wave := _make_shot(source.instrument, origin, direction, false, false) as EndlessShot
	wave.wave = Wave.SECONDARY
	wave.rank = source.rank
	wave.range_px = reach
	wave.damage = source.damage * strength
	wave.force = source.force * strength
	wave.echo = true
	wave.chain = null
	return wave

func _ring_mark(at_phase: float) -> void:
	while bell_mark != null and at_phase + 0.000001 >= bell_mark.beat_at:
		var source := bell_mark.source
		shots.append(_secondary(source, source.origin, source.direction, source.range_px * 0.82, 0.65))
		events.append({"kind": "echo", "position": source.origin})
		bell_mark.remaining -= 1
		bell_mark.beat_at = beat_at(beat_index(bell_mark.beat_at) + 1)
		if bell_mark.remaining == 0:
			bell_mark = null

func _release_bursts() -> void:
	for chain in _bursts:
		var ring := _make_shot(1, chain.burst_origin, Vector2.RIGHT, false, false) as EndlessShot
		ring.wave = Wave.SECONDARY
		ring.form = "ring"
		ring.range_px = 75.0
		ring.damage = chain.damage * 0.55
		ring.force *= 0.64
		ring.echo = true
		ring.chain = null
		ring.hits = chain.main_shot_hits
		ring.hits.merge(chain.contacts)
		shots.append(ring)
	_bursts.clear()

func _spawn_group() -> void:
	var visible := view_rect()
	var sides := _spawn_sides(visible)
	if survival >= LATE_START:
		_spawn_tide(visible, sides)
		return
	var pace := minf(1.0, survival / 210.0)
	_spawn_at = minf(LATE_START, survival + lerpf(3.70, 1.55, pace))
	var main := _next_side(sides)
	var intro := mini(3, maxi(0, floori((survival - 60.0) / 30.0)))
	if intro > _intro:
		if monsters.size() < MAX_ENEMIES:
			_spawn_formation(intro - 1, visible, main, true)
			_intro = intro
	elif intro > 0 and _batch % 4 == 0:
		_spawn_formation(intro - 1, visible, main, true)
	else:
		var flank := _opposite_side(main, sides) if survival >= 90.0 else main
		var count := mini(3 + floori(survival / 42.0), 9)
		for slot in range(mini(count, MAX_ENEMIES - monsters.size())):
			var side := flank if slot * 2 >= count else main
			var kind := Kind.PAPER
			if survival >= 30.0 and slot % 3 == 1:
				kind = Kind.BIRD
			if survival >= 60.0 and (slot + _batch) % 5 == 0:
				kind = Kind.HEAVY
			_spawn_unit(_offscreen(visible, side, slot), kind)
	_batch += 1

func _spawn_sides(visible: Rect2) -> Array[int]:
	var sides: Array[int] = []
	var room := [visible.position.x, WORLD.end.x - visible.end.x,
		visible.position.y, WORLD.end.y - visible.end.y]
	for side in range(room.size()):
		if room[side] >= 92.0:
			sides.append(side)
	return sides

func _next_side(sides: Array[int]) -> int:
	var main: int = sides[_random.randi_range(0, sides.size() - 1)]
	if sides.size() > 1 and main == _last_side:
		main = sides[(sides.find(main) + 1) % sides.size()]
	_last_side = main
	return main

func _opposite_side(side: int, sides: Array[int]) -> int:
	return (side ^ 1) if (side ^ 1) in sides else sides[(sides.find(side) + 1) % sides.size()]

func _spawn_tide(visible: Rect2, sides: Array[int]) -> void:
	# Clock jumps in tests or a late frame should take the current wave, never replay stale groups.
	var cycle := floori((survival - LATE_START) / TIDE_DURATION)
	if cycle > _tide_cycle:
		_tide_cycle = cycle
		_tide_batch = 0
	if _tide_batch == 0:
		tide = _tide_cycle % Tide.size()
		_tide_side = _next_side(sides)
		_spawn_formation(tide, visible, _tide_side)
		events.append({"kind": "endless_tide", "position": position, "tide": tide})
	else:
		var side := _opposite_side(_tide_side, sides)
		if _tide_batch == 2 and sides.size() > 2:
			side = sides[(sides.find(side) + 1) % sides.size()]
		for slot in range(mini(6, MAX_ENEMIES - monsters.size())):
			var kind := Kind.HEAVY if slot == 4 else Kind.BIRD if slot in [1, 3] else Kind.PAPER
			_spawn_unit(_offscreen(visible, side, slot), kind)
	_tide_batch += 1
	if _tide_batch >= TIDE_BEATS.size():
		_tide_cycle += 1
		_tide_batch = 0
	_spawn_at = LATE_START + _tide_cycle * TIDE_DURATION + TIDE_BEATS[_tide_batch]
	_spawn_at = maxf(survival + STEP, _spawn_at)

func _spawn_formation(theme: int, visible: Rect2, side: int, introduction := false) -> void:
	var forward: Vector2 = INWARD[side]
	var across := forward.orthogonal()
	# Give a formation room to keep its actual layout, including at the corners of the map.
	var middle := _offscreen(visible, side, 2)
	if side < 2:
		middle.y = clampf(middle.y, 105.0, WORLD.end.y - 105.0)
	else:
		middle.x = clampf(middle.x, 105.0, WORLD.end.x - 105.0)
	var leaders: Array[PaperEnemy] = []
	if theme in [Tide.LANTERNS, Tide.MIXED]:
		var lantern_position := middle + forward * (26.0 if theme == Tide.LANTERNS else -4.0)
		var lantern := _spawn_unit(lantern_position, Kind.LANTERN)
		if lantern != null:
			leaders.append(lantern)
	if theme in [Tide.SHIELDS, Tide.MIXED]:
		for offset in [-29.0, 29.0]:
			var shield := _spawn_unit(middle + forward * 30.0 + across * offset, Kind.SHIELD)
			if shield != null:
				shield.facing = forward
				leaders.append(shield)
	if theme == Tide.CHARGE:
		_spawn_unit(middle + forward * 26.0 + across * 80.0, Kind.BADGER)
	var count := 6 if introduction else 12
	count = mini(count - leaders.size() - int(theme == Tide.CHARGE), MAX_ENEMIES - monsters.size())
	for slot in range(count):
		var along := 33.0 + floorf(slot / 4.0) * 25.0
		var lateral := (slot % 4 - 1.5) * 24.0
		var at := middle - forward * along + across * lateral
		var kind := Kind.HEAVY if slot == 7 else Kind.BIRD if slot in [3, 6] else Kind.PAPER
		var follower := _spawn_unit(at, kind)
		if not leaders.is_empty():
			var leader := leaders[slot % leaders.size()]
			follower.formation_leader = leader
			follower.formation_offset = follower.position - leader.position

func _spawn_unit(at: Vector2, kind: int) -> PaperEnemy:
	if monsters.size() >= MAX_ENEMIES:
		return null
	var bounds := WORLD.grow(-14.0)
	var monster := spawn(at.clamp(bounds.position, bounds.end), kind) as PaperEnemy
	monster.speed *= 1.14 + minf(1.0, survival / 210.0) * 0.61
	return monster

func _offscreen(visible: Rect2, side: int, slot: int) -> Vector2:
	var across := float(slot % 5 - 2) * 34.0 + _random.randf_range(-125.0, 125.0)
	var depth := _random.randf_range(49.0, 76.0)
	var at: Vector2
	match side:
		0: at = Vector2(visible.position.x - depth, position.y + across)
		1: at = Vector2(visible.end.x + depth, position.y + across)
		2: at = Vector2(position.x + across, visible.position.y - depth)
		_: at = Vector2(position.x + across, visible.end.y + depth)
	return at.clamp(Vector2(14, 14), WORLD.end - Vector2(14, 14))

func _finish_units() -> void:
	var retain := view_rect().grow(370.0)
	var survivors: Array[Monster] = []
	for monster: PaperEnemy in monsters:
		if monster.health <= 0.0:
			if time >= monster.vanish_at:
				clears += 1
				_drop(monster.position, LOOT[monster.kind])
				events.append({"kind": "endless_clear", "position": monster.position,
					"direction": monster.velocity.normalized(), "enemy": monster.kind})
			else:
				survivors.append(monster)
			continue
		if monster.fuse_at < INF:
			survivors.append(monster)
			continue
		if not retain.has_point(monster.position):
			if active_badger == monster:
				active_badger = null
			monster.health = 0.0
			continue
		var reach := monster.radius + 11.0
		var already_guarded := retreat_left > 0.0 and monster.id == _guarded_monster
		if not already_guarded and time >= safe_until and position.distance_squared_to(monster.position) <= reach * reach:
			monster.velocity = position.direction_to(monster.position) * 190.0
			if retreat_protected:
				retreat_protected = false
				_guarded_monster = monster.id
				events.append({"kind": "shield", "position": position})
			else:
				stamina -= 1
				safe_until = time + 1.0
				events.append({"kind": "endless_hurt", "position": position})
		survivors.append(monster)
	monsters = survivors

func _drop(at: Vector2, amount: int) -> void:
	at = at.clamp(Vector2.ZERO, WORLD.end - Vector2.ONE)
	var nearest: Drop
	var distance := INF
	for drop in drops:
		var current := at.distance_squared_to(drop.position)
		if current < distance:
			nearest = drop
			distance = current
	if nearest != null and (distance <= 29.0 * 29.0 or drops.size() >= MAX_DROPS):
		nearest.value += amount
	else:
		drops.append(Drop.new(at, amount))

func _collect(dt: float) -> void:
	for index in range(drops.size() - 1, -1, -1):
		var drop := drops[index]
		if position.distance_squared_to(drop.position) <= pickup_range * pickup_range:
			drop.attracted = true
		if not drop.attracted:
			continue
		drop.position = drop.position.move_toward(position, 490.0 * dt)
		if drop.position.distance_squared_to(position) < 15.0 * 15.0:
			experience += drop.value
			drops.remove_at(index)
