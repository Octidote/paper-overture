extends RefCounted

enum Device { NONE, AXIS, INLET }

const AXIS := Vector2(480, 176)
const INLET := Vector2(394, 218)
const START := Vector2(480, 359)
const WALK_TOP := 232.0
const BORROW_DELAY := 0.12
const SWITCH_ENTRY := 16
const SWITCH_PERIOD := 8
const SWITCH_WARNING := 2
const LEFT := Vector2(65, 318)
const RIGHT := Vector2(895, 318)
const FRONT := Vector2(480, 506)
const FIXED_SHADOWS := [Vector2(147, 123), Vector2(212, 123)]
const MOVING_SHADOWS := [Vector2(133, 146), Vector2(191, 146)]
const PRACTICE_SHADOW := Vector2(829, 134)

var side := -1
var shadow_side := 1
var next_switch := SWITCH_ENTRY + SWITCH_PERIOD
var moving_ids: Array[int] = []
var shadow_ids: Array[int] = []
var moving_entered := false
var turned_at := -1.0
var training := true
var practice_clear_at := INF
var _borrowed: Array[Dictionary] = []

static func waves(beat: float) -> Array[Resource]:
	var wave = preload("res://data/wave.gd").new()
	wave.title = "第二关 · 隔屏闻声"
	wave.hint = "守住三盏灯，把屏后的纸妖借音推出台。"
	wave.spawns = PackedVector4Array([
		Vector4(LEFT.x, LEFT.y, 0, 0), Vector4(RIGHT.x, RIGHT.y, 0, 8 * beat),
		Vector4(FRONT.x, FRONT.y, 0, 16 * beat), Vector4(LEFT.x, LEFT.y, 0, 28 * beat),
		Vector4(RIGHT.x, RIGHT.y, 0, 36 * beat), Vector4(LEFT.x, LEFT.y, 0, 44 * beat),
		Vector4(RIGHT.x, RIGHT.y, 0, 44 * beat), Vector4(RIGHT.x, RIGHT.y, 0, 56 * beat),
		Vector4(FRONT.x, FRONT.y, 0, 72 * beat),
	])
	return [wave]

static func exit_point(direction: int) -> Vector2:
	return Vector2(480 + 196 * direction, 134)

static func shadow_point(point: Vector2, direction: int) -> Vector2:
	return point if direction < 0 else Vector2(960 - point.x, point.y)

static func route(direction: int) -> PackedVector2Array:
	var outlet := exit_point(direction)
	return PackedVector2Array([INLET, Vector2(480, 205), Vector2(outlet.x, 184), outlet])

static func pickup(origin: Vector2, direction: Vector2, reach: float) -> Vector2:
	var axis_offset := AXIS - origin
	var inlet_offset := INLET - origin
	var axis_dist := axis_offset.dot(direction)
	var inlet_dist := inlet_offset.dot(direction)
	var hits_axis := axis_dist > 0.0 and axis_dist <= reach and absf(direction.cross(axis_offset)) <= 18.0
	var hits_inlet := inlet_dist > 0.0 and inlet_dist <= reach and absf(direction.cross(inlet_offset)) <= 23.0
	if hits_axis and (not hits_inlet or axis_dist <= inlet_dist):
		return Vector2(Device.AXIS, axis_dist)
	if hits_inlet:
		return Vector2(Device.INLET, inlet_dist)
	return Vector2.ZERO

func begin_practice(game) -> void:
	game.position = START
	game.start_practice()
	_spawn_shadow(game, PRACTICE_SHADOW)

func begin_battle(game) -> void:
	training = false
	side = 1
	game.position = START
	game.start_battle(waves(game.BEAT))
	for point in FIXED_SHADOWS:
		_spawn_shadow(game, point)

func _spawn_shadow(game, point: Vector2) -> int:
	var monster = game.spawn(point, 0)
	monster.sheltered = true
	shadow_ids.append(monster.id)
	return monster.id

func warning_side(phase: float, prep: float, beat: float) -> int:
	if not moving_entered or phase - prep + 0.000001 < (next_switch - SWITCH_WARNING) * beat:
		return 0
	return -shadow_side

func shadows_cleared(monsters: Array) -> int:
	var count := shadow_ids.size()
	for monster in monsters:
		if shadow_ids.has(monster.id):
			count -= 1
	return count

func advance(game) -> void:
	while not _borrowed.is_empty() and game.time + 0.000001 >= _borrowed[0].at:
		var route_info: Dictionary = _borrowed.pop_front()
		game.launch_borrow(route_info.shot, exit_point(route_info.side), Vector2(route_info.side, 0))
	if training:
		return
	var phase: float = game.phase - game.PREP + 0.000001
	if not moving_entered and phase >= SWITCH_ENTRY * game.BEAT:
		moving_entered = true
		for point in MOVING_SHADOWS:
			moving_ids.append(_spawn_shadow(game, shadow_point(point, shadow_side)))
	if phase < next_switch * game.BEAT:
		return
	shadow_side = -shadow_side
	next_switch += SWITCH_PERIOD
	for monster in game.monsters:
		var index := moving_ids.find(monster.id)
		if index < 0 or not monster.sheltered:
			continue
		var previous: Vector2 = monster.position
		monster.position = shadow_point(MOVING_SHADOWS[index], shadow_side)
		game.events.append({"kind": "screen_swap", "position": monster.position, "from": previous})

func warning_active(monsters: Array) -> bool:
	for monster in monsters:
		if monster.sheltered and moving_ids.has(monster.id):
			return true
	return false

func after_contacts(game) -> void:
	if training and game.monsters.is_empty() and practice_clear_at == INF:
		practice_clear_at = game.time + 0.66

func contact(game, shot) -> void:
	if shot.device == Device.AXIS:
		if shot.on_beat:
			side = -side
			turned_at = game.time
		game.events.append({"kind": "screen_turn" if shot.on_beat else "screen_miss", "position": AXIS, "side": side})
	elif shot.device == Device.INLET:
		_borrowed.append({"at": game.time + BORROW_DELAY, "shot": shot, "side": side})
		game.events.append({"kind": "screen_borrow", "position": INLET, "side": side})
