extends RefCounted

const TownGate = preload("res://town_gate.gd")
const PLAYER_RADIUS := 14.0
const FIELD := Rect2(-535, -440, 5565, 880)
const GATE := 4500.0
const CHECKPOINT := 2540.0
const BRIDGE_START := 1660.0
const BRIDGE_END := 2200.0
const WALK_SPEED := 61.0
const TRACK := [Vector2(0, 42), Vector2(670, -65), Vector2(1300, 35),
	Vector2(1650, 6), Vector2(2200, 6), Vector2(2540, -45),
	Vector2(3200, 59), Vector2(3890, -55), Vector2(GATE, 8)]
enum Kind { CROW = 3, BADGER = 4, APE = 5 }

const ENCOUNTERS := [
	[310.0, Kind.CROW, -1.0], [650.0, Kind.BADGER, -1.0], [990.0, Kind.BADGER, 1.0],
	[1430.0, Kind.APE, -1.0], [1490.0, Kind.CROW, 1.0], [2040.0, Kind.BADGER, -1.0],
	[2280.0, Kind.CROW, -1.0], [2780.0, Kind.CROW, -1.0], [3060.0, Kind.APE, 1.0],
	[3140.0, Kind.BADGER, -1.0], [3275.0, Kind.CROW, -1.0], [3500.0, Kind.BADGER, 1.0],
	[3755.0, Kind.BADGER, -1.0], [3900.0, Kind.CROW, 1.0], [3960.0, Kind.BADGER, -1.0],
]

enum Motion { APPROACH, WARN, ATTACK, FLEE, CHASE }

class Threat:
	var unit
	var kind: int
	var motion := Motion.APPROACH
	var until := 0.0
	var start := Vector2.ZERO
	var target := Vector2.ZERO
	var previous := Vector2.ZERO
	var flank := -1.0
	var struck := false
	var replacement := false
	var rebind_delay := 1.60
	var rebind_at := INF
	var chase_after_rush := false

var traveler := Vector2.ZERO
var checkpoint := false
var checkpoint_at := -2.0
var charms := 3
var protected_until := -1.0
var shield_until := -1.0
var blocked := ""
var knot := Vector2.ZERO
var knot_owner := 0
var interrupted := 0
var shields_used := 0
var threats: Dictionary[int, Threat] = {}
var _next := 0

func _init(from_bridge := false) -> void:
	checkpoint = from_bridge
	var start := CHECKPOINT if from_bridge else 0.0
	traveler = Vector2(start, trail_y(start))
	while _next < ENCOUNTERS.size() and ENCOUNTERS[_next][0] < start:
		_next += 1

static func trail_y(x: float) -> float:
	for index in range(1, TRACK.size()):
		var a: Vector2 = TRACK[index - 1]
		var b: Vector2 = TRACK[index]
		if x <= b.x:
			return lerpf(a.y, b.y, smoothstep(a.x, b.x, x))
	return TRACK[-1].y

static func gate_origin() -> Vector2:
	return Vector2(GATE, trail_y(GATE))

func walkable(point: Vector2, previous := Vector2.INF) -> Vector2:
	point.x = clampf(point.x, maxf(-210.0, traveler.x - 395.0), minf(GATE + 210.0, traveler.x + 490.0))
	var width := 56.0 if point.x > BRIDGE_START + 8.0 and point.x < BRIDGE_END - 8.0 else 220.0
	point.y = clampf(point.y, trail_y(point.x) - width, trail_y(point.x) + width)
	return point if previous == Vector2.INF else TownGate.slide(previous, point, gate_origin(), PLAYER_RADIUS)

func threat_motion(unit, target: Vector2) -> Vector2:
	if unit.kind == Kind.CROW:
		return target
	return TownGate.slide(unit.position, target, gate_origin(), unit.radius)

func step(game, dt: float) -> void:
	while _next < ENCOUNTERS.size() and traveler.x >= ENCOUNTERS[_next][0]:
		var encounter: Array = ENCOUNTERS[_next]
		_arrive(game, encounter[1], encounter[2])
		_next += 1
	var next_x := minf(GATE, traveler.x + WALK_SPEED * dt)
	var next_step := Vector2(next_x, trail_y(next_x))
	blocked = ""
	if knot_owner != 0 and knot.x >= traveler.x - 14.0 and next_x >= knot.x - 51.0:
		blocked = "藤索拦路 · 击断绳结"
	else:
		for threat in threats.values():
			if threat.motion not in [Motion.WARN, Motion.ATTACK]:
				continue
			if threat.kind == Kind.CROW and game.time >= threat.until - 0.20:
				if _entering(traveler, next_step, threat.target, 47.0):
					blocked = "前方有纸鸦 · 打断俯冲"
			elif threat.kind == Kind.BADGER:
				var here := Geometry2D.get_closest_point_to_segment(traveler, threat.start, threat.target)
				var ahead := Geometry2D.get_closest_point_to_segment(next_step, threat.start, threat.target)
				if traveler.distance_squared_to(here) >= 42.0 * 42.0 and next_step.distance_squared_to(ahead) < 42.0 * 42.0:
					blocked = "前方有纸獾 · 击退横冲"
			if not blocked.is_empty():
				break
	if blocked.is_empty():
		traveler = next_step
	if not checkpoint and traveler.x >= CHECKPOINT:
		checkpoint = true
		checkpoint_at = game.time
		game.events.append({"kind": "escort_checkpoint", "position": traveler})

func _entering(from: Vector2, to: Vector2, at: Vector2, radius: float) -> bool:
	return from.distance_squared_to(at) >= radius * radius and to.distance_squared_to(at) < radius * radius

func _arrive(game, kind: int, flank: float) -> void:
	var threat := Threat.new()
	threat.kind = kind
	threat.flank = flank
	threat.chase_after_rush = kind == Kind.BADGER and _next == ENCOUNTERS.size() - 1
	if kind == Kind.APE and checkpoint:
		threat.rebind_delay = 1.25
	var at := Vector2(traveler.x + (224.0 if kind == Kind.APE else 154.0), traveler.y + flank * (117.0 if kind == Kind.CROW else 158.0))
	if kind == Kind.CROW:
		at = Vector2(traveler.x + 155.0, traveler.y - 112.0)
	threat.unit = game.spawn(at, kind)
	threat.unit.radius = 18.0 if kind == Kind.BADGER else 14.0
	threat.unit.inertia = 0.76 if kind == Kind.BADGER else 1.0
	threat.until = game.time + (0.72 if kind == Kind.CROW else 0.56)
	threats[threat.unit.id] = threat

func walk(game, monster) -> Vector2:
	var threat := threats.get(monster.id) as Threat
	if threat == null:
		return Vector2.ZERO
	threat.previous = monster.position
	if threat.motion == Motion.FLEE:
		return Vector2(-44.0, threat.flank * 65.0) if monster.stun <= 0.0 else Vector2.ZERO
	if threat.motion == Motion.CHASE:
		return monster.position.direction_to(traveler - Vector2(67, 0)) * 57.0
	if threat.kind == Kind.CROW:
		return _fly(game, threat)
	if threat.kind == Kind.BADGER:
		return _rush(game, threat)
	_weave(game, threat)
	return Vector2.ZERO

func _fly(game, threat: Threat) -> Vector2:
	if threat.motion == Motion.APPROACH:
		if game.time >= threat.until:
			threat.motion = Motion.WARN
			threat.until = game.time + 1.25
			threat.target = traveler + Vector2(12, 0)
		return threat.unit.position.direction_to(traveler + Vector2(45, -24)) * 143.0
	if threat.motion == Motion.WARN:
		if game.time < threat.until - 0.20:
			threat.target = traveler + Vector2(12, 0)
		if game.time >= threat.until:
			threat.motion = Motion.ATTACK
			threat.until = game.time + 0.16
			threat.start = threat.unit.position
		else:
			var orbit := traveler + Vector2.from_angle(game.time * 4.1) * 54.0
			return threat.unit.position.direction_to(orbit) * 96.0
	if threat.motion == Motion.ATTACK:
		return (threat.target - threat.start) / 0.16
	return Vector2.ZERO

func _rush(game, threat: Threat) -> Vector2:
	if threat.motion == Motion.APPROACH and game.time >= threat.until:
		threat.motion = Motion.WARN
		threat.until = game.time + 0.78
		threat.start = threat.unit.position
		threat.target = Vector2(traveler.x + 81.0, trail_y(traveler.x + 81.0) - threat.flank * 142.0)
	if threat.motion == Motion.WARN and game.time >= threat.until:
		threat.motion = Motion.ATTACK
		threat.until = game.time + 0.59
	if threat.motion == Motion.ATTACK:
		return (threat.target - threat.start) / 0.59
	return Vector2.ZERO

func _weave(game, threat: Threat) -> void:
	if threat.motion == Motion.APPROACH and game.time >= threat.until:
		threat.motion = Motion.WARN
		threat.target = Vector2(traveler.x + 147.0, trail_y(traveler.x + 147.0))
		threat.until = game.time + 0.60
	if threat.motion == Motion.WARN and game.time >= threat.until and knot_owner == 0:
		knot = threat.target
		knot_owner = threat.unit.id
		threat.motion = Motion.ATTACK
		game.events.append({"kind": "escort_knot", "position": knot})
	if threat.motion == Motion.ATTACK and knot_owner != threat.unit.id:
		if game.time >= threat.rebind_at and traveler.distance_to(threat.unit.position) < 315.0 and knot_owner == 0:
			threat.replacement = true
			threat.rebind_at = INF
			threat.motion = Motion.WARN
			threat.until = game.time + 0.57
			threat.target = Vector2(traveler.x + 88.0, trail_y(traveler.x + 88.0))

func can_push(game, monster, shot) -> bool:
	var threat := threats.get(monster.id) as Threat
	if threat == null or threat.motion == Motion.FLEE:
		return true
	if threat.kind == Kind.BADGER and threat.motion in [Motion.WARN, Motion.ATTACK]:
		if shot == null or (shot.instrument != 1 and not shot.on_beat and not shot.ensemble):
			game.events.append({"kind": "escort_brace", "position": monster.position})
			return false
	if threat.motion in [Motion.WARN, Motion.ATTACK] or threat.kind == Kind.CROW:
		interrupted += 1
		game.events.append({"kind": "escort_interrupt", "position": monster.position})
	_flee(game.time, threat)
	return true

func _flee(time: float, threat: Threat) -> void:
	threat.motion = Motion.FLEE
	threat.until = time + 1.35

func hit_knot(game) -> void:
	var owner := threats.get(knot_owner) as Threat
	if owner != null and owner.motion == Motion.ATTACK and not owner.replacement:
		owner.rebind_at = game.time + owner.rebind_delay
	game.events.append({"kind": "escort_cut", "position": knot})
	knot_owner = 0

func shield(game) -> void:
	shield_until = game.time + game.BEAT
	game.events.append({"kind": "escort_guard", "position": traveler})

func _hurt(game) -> void:
	if game.time < protected_until:
		return
	if game.time < shield_until:
		shield_until = -1.0
		shields_used += 1
		game.events.append({"kind": "escort_block", "position": traveler})
		return
	charms -= 1
	protected_until = game.time + 0.88
	game.events.append({"kind": "escort_hurt", "position": traveler})

func finish(game) -> void:
	for id in threats.keys():
		var threat := threats[id]
		if threat.motion == Motion.ATTACK:
			if threat.kind == Kind.CROW and game.time >= threat.until:
				if traveler.distance_squared_to(threat.target) < 47.0 * 47.0:
					_hurt(game)
				_flee(game.time, threat)
			elif threat.kind == Kind.BADGER:
				var path := Geometry2D.get_closest_point_to_segment(traveler, threat.previous, threat.unit.position)
				if not threat.struck and path.distance_squared_to(traveler) <= 34.0 * 34.0:
					_hurt(game)
					threat.struck = true
				if game.time >= threat.until:
					if threat.chase_after_rush:
						threat.motion = Motion.CHASE
					else:
						_flee(game.time, threat)
		var retired: bool = (threat.motion == Motion.FLEE and game.time >= threat.until) or threat.unit.position.x < traveler.x - 475.0
		if retired and id != knot_owner:
			game.monsters.erase(threat.unit)
			threats.erase(id)
