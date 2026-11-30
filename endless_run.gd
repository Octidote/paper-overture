extends "res://stage_model.gd"

const ForestView = preload("res://forest_projection.gd")
const WORLD := Rect2(0, 0, 3600, 2600)
const VIEW_SIZE := Vector2(1250, 780)
const START := Vector2(1810, 1305)
const FOREST := Vector2(820, 740)
const THEATRE := Vector2(2900, 1880)
const MAX_ENEMIES := 72
const MAX_DROPS := 160
const MAX_STAMINA := 5
const MANUAL_COOLDOWN := 2.0 * BEAT
const PICKUP_MAX := 144.0
const HASTE_MIN := 0.45
const LOOT := [1, 2, 3]

class Drop:
	var position: Vector2
	var value: int
	var attracted := false

	func _init(at: Vector2, amount: int) -> void:
		position = at
		value = amount

var unlocked := PackedByteArray([0, 1, 0])
var auto_ready_at := PackedFloat64Array([0, 0, 0])
var drops: Array[Drop] = []
var stamina := MAX_STAMINA
var safe_until := -1.0
var survival := 0.0
var experience := 0
var level := 1
var damage_scale := 1.0
var auto_interval_scale := 1.0
var pickup_range := 54.0
var manual_ready_at := 0.0
var _spawn_at := 0.35
var _batch := 0
var _last_side := -1
var _random := RandomNumberGenerator.new()

func _init() -> void:
	position = START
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
	return 5 + (level - 1) * 3

func upgrade_title(index: int) -> String:
	var data := instrument(index)
	if unlocked[index] == 0:
		return "解锁%s" % data.title
	if levels[index] < 2:
		return data.upgrade_titles[levels[index]]
	if index == 1 and auto_interval_scale > HASTE_MIN:
		return "快拍"
	if index == 2 and pickup_range < PICKUP_MAX:
		return "广拾"
	return "强音"

func upgrade_detail(index: int) -> String:
	if unlocked[index] == 0:
		return ["开出穿透直线。", "向近处纸妖吹出扇形。", "纸妖近身时震开一圈。"][index]
	if levels[index] < 2:
		return [["第二个目标起，击退提高 35%。", "音浪宽度增加 30%。"],
			["连撞传递 95% 的冲力。", "扇形角度增加 20%。"],
			["自动出招间隔缩至 0.77 秒。", "手动踩准后追加一道回响。"]][index][levels[index]]
	if index == 1 and auto_interval_scale > HASTE_MIN:
		return "自动出招间隔减少 8%。"
	if index == 2 and pickup_range < PICKUP_MAX:
		return "经验拾取范围增加 24。"
	return "音浪伤害提高 10%。"

func upgrade_header(index: int) -> String:
	var title: String = instrument(index).title
	if unlocked[index] == 0:
		return "新增乐器"
	return "%s · %d阶" % [title, levels[index] + 1] if levels[index] < 2 else "通用强化"

func choose(index: int) -> bool:
	if state != State.CHOOSE or not index in [0, 1, 2] or experience < needed():
		return false
	experience -= needed()
	level += 1
	choices += 1
	if unlocked[index] == 0:
		unlocked[index] = 1
	elif levels[index] < 2:
		levels[index] += 1
	elif index == 1 and auto_interval_scale > HASTE_MIN:
		auto_interval_scale = maxf(HASTE_MIN, auto_interval_scale * 0.92)
	elif index == 2 and pickup_range < PICKUP_MAX:
		pickup_range = minf(PICKUP_MAX, pickup_range + 24.0)
	else:
		damage_scale += 0.10
	state = State.CHOOSE if experience >= needed() else State.FIGHT
	return true

func cast(direction: Vector2, fraction := 0.0) -> Shot:
	var stamp := time + fraction
	if state != State.FIGHT or unlocked[equipped] == 0 or stamp + 0.000001 < manual_ready_at:
		return null
	manual_ready_at = stamp + MANUAL_COOLDOWN
	var shot := _timed_shot(direction, stamp, fraction)
	shot.damage = damage_scale * (3.0 if shot.ensemble else 2.0 if shot.on_beat else 1.0)
	return shot

func tick(dt: float, move := Vector2.ZERO) -> void:
	if state not in [State.PREPARE, State.FIGHT]:
		return
	time += dt
	phase += dt
	var walkable := WORLD.grow(-22.0)
	position = (position + move.limit_length() * PLAYER_SPEED * dt).clamp(walkable.position, walkable.end)
	if state == State.PREPARE:
		if phase < PREP:
			return
		state = State.FIGHT
	survival = maxf(0.0, phase - PREP)
	if survival >= _spawn_at:
		_spawn_group()
	_auto_cast()
	_advance_shots(dt)
	_move_monsters(dt, position)
	_resolve_chain_hits()
	_finish_units()
	_collect(dt)
	if stamina == 0:
		state = State.LOST
	elif experience >= needed():
		state = State.CHOOSE

func incoming(_horizon: float) -> PackedVector2Array:
	return PackedVector2Array()

func _auto_cast() -> void:
	for index in range(unlocked.size()):
		if unlocked[index] == 0 or time < auto_ready_at[index]:
			continue
		var data := instrument(index)
		var target: Monster
		var best_distance: float = data.reach * data.reach
		for monster in monsters:
			var distance := position.distance_squared_to(monster.position)
			if monster.health > 0.0 and distance < best_distance:
				best_distance = distance
				target = monster
		if target == null:
			continue
		var direction := position.direction_to(target.position)
		var shot := _make_shot(index, position, aim if direction.is_zero_approx() else direction, false, false)
		shot.damage = damage_scale
		shots.append(shot)
		auto_ready_at[index] = time + cooldown(index) * auto_interval_scale
		events.append({"kind": "auto_note", "shot": shot})

func _push(monster: Monster, direction: Vector2, force: float, chain: Chain, tint: Color, shot: Shot = null) -> bool:
	if monster.health <= 0.0 or not super._push(monster, direction, force, chain, tint, shot):
		return false
	monster.health -= shot.damage if shot != null else 1.0
	if monster.health <= 0.0:
		monster.vanish_at = time + 0.13
	return true

func _spawn_group() -> void:
	var pace := minf(1.0, survival / 210.0)
	_spawn_at = survival + lerpf(3.70, 1.55, pace)
	var count := mini(3 + floori(survival / 42.0), 9)
	var visible := view_rect()
	var sides: Array[int] = []
	var room := [visible.position.x, WORLD.end.x - visible.end.x,
		visible.position.y, WORLD.end.y - visible.end.y]
	for side in range(room.size()):
		if room[side] >= 92.0:
			sides.append(side)
	var main: int = sides[_random.randi_range(0, sides.size() - 1)]
	if sides.size() > 1 and main == _last_side:
		main = sides[(sides.find(main) + 1) % sides.size()]
	var flank := main
	if survival >= 90.0 and sides.size() > 1:
		flank = (main ^ 1) if (main ^ 1) in sides else sides[(sides.find(main) + 1) % sides.size()]
	_last_side = main
	for slot in range(mini(count, MAX_ENEMIES - monsters.size())):
		var side := flank if slot * 2 >= count else main
		var at := _offscreen(visible, side, slot)
		var kind := 0
		if survival >= 30.0 and slot % 3 == 1:
			kind = 1
		if survival >= 60.0 and (slot + _batch) % 5 == 0:
			kind = 2
		var monster := spawn(at, kind)
		monster.health = [1.0, 2.0, 5.0][kind] + minf(8.0, floorf(maxf(0.0, survival - 90.0) / 55.0))
		monster.speed *= 1.14 + pace * 0.61
	_batch += 1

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
	for monster in monsters:
		if monster.health <= 0.0:
			if time >= monster.vanish_at:
				clears += 1
				_drop(monster.position, LOOT[monster.kind])
				events.append({"kind": "endless_clear", "position": monster.position,
					"direction": monster.velocity.normalized(), "enemy": monster.kind})
			else:
				survivors.append(monster)
			continue
		if not retain.has_point(monster.position):
			continue
		var reach := monster.radius + 11.0
		if time >= safe_until and position.distance_squared_to(monster.position) <= reach * reach:
			stamina -= 1
			safe_until = time + 1.0
			monster.velocity = position.direction_to(monster.position) * 190.0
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
