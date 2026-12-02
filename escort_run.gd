extends RefCounted

const TownGate = preload("res://town_gate.gd")
const PaperEnemies = preload("res://paper_enemies.gd")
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
const Kind = PaperEnemies.Kind
const Rush = PaperEnemies.Rush
const RUSH_CLEARANCE := 34.0
const WARD_BEATS := 1.5

const ENCOUNTERS := [
	[310.0, Kind.LANTERN, -1.0], [650.0, Kind.BADGER, -1.0], [990.0, Kind.SHIELD, 1.0],
	[1430.0, Kind.LANTERN, -1.0], [1430.0, Kind.SHIELD, -1.0], [2040.0, Kind.BADGER, -1.0],
	[2280.0, Kind.LANTERN, -1.0],
	[2780.0, Kind.SHIELD, -1.0], [3060.0, Kind.LANTERN, 1.0], [3140.0, Kind.BADGER, -1.0],
	[3275.0, Kind.SHIELD, 1.0], [3500.0, Kind.BADGER, 1.0],
	[3900.0, Kind.LANTERN, 1.0], [3900.0, Kind.SHIELD, 1.0], [3960.0, Kind.BADGER, -1.0],
]

class Threat:
	var unit
	var kind: int
	var rush := Rush.HUNT
	var until := 0.0
	var ready_at := 0.0
	var start := Vector2.ZERO
	var target := Vector2.ZERO
	var previous := Vector2.ZERO
	var flank := -1.0
	var facing := Vector2.LEFT
	var struck := false
	var shield_intact := false
	var fuse_at := INF
	var depart_at := INF

var traveler := Vector2.ZERO
var checkpoint := false
var checkpoint_at := -2.0
var charms := 3
var protected_until := -1.0
var shield_until := -1.0
var blocked := ""
var active_badger: Threat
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
	var bounds := FIELD.grow(-unit.radius)
	return TownGate.slide(unit.position, target.clamp(bounds.position, bounds.end), gate_origin(), unit.radius)

func step(game, dt: float) -> void:
	while _next < ENCOUNTERS.size() and traveler.x >= ENCOUNTERS[_next][0]:
		var encounter: Array = ENCOUNTERS[_next]
		_arrive(game, encounter[1], encounter[2])
		_next += 1
	var next_x := minf(GATE, traveler.x + WALK_SPEED * dt)
	var next_step := Vector2(next_x, trail_y(next_x))
	blocked = ""
	if active_badger != null:
		var start := active_badger.start if active_badger.rush == Rush.WARN else Vector2(active_badger.unit.position)
		var here := Geometry2D.get_closest_point_to_segment(traveler, start, active_badger.target)
		var ahead := Geometry2D.get_closest_point_to_segment(next_step, start, active_badger.target)
		if traveler.distance_squared_to(here) >= RUSH_CLEARANCE * RUSH_CLEARANCE \
				and next_step.distance_squared_to(ahead) < RUSH_CLEARANCE * RUSH_CLEARANCE:
			blocked = "纸獾挡路 · 出招打断"
	if blocked.is_empty():
		traveler = next_step
	if not checkpoint and traveler.x >= CHECKPOINT:
		checkpoint = true
		checkpoint_at = game.time
		game.events.append({"kind": "escort_checkpoint", "position": traveler})

func _arrive(game, kind: int, flank: float) -> Threat:
	var threat := Threat.new()
	threat.kind = kind
	threat.flank = flank
	var at := traveler + Vector2(154, flank * 158.0)
	if kind == Kind.LANTERN:
		at = traveler + Vector2(116, flank * 92.0)
	elif kind == Kind.SHIELD:
		at = traveler + Vector2(245, flank * 164.0)
		if traveler.x < BRIDGE_START and _on_bridge(at.x):
			at.x = BRIDGE_START - 28.0
	elif _on_bridge(traveler.x):
		at.x = minf(at.x, BRIDGE_END - 12.0)
		at.y = trail_y(at.x) + flank * 44.0
	threat.unit = game.spawn(at, kind)
	threat.unit.health = PaperEnemies.HEALTH[kind]
	threat.unit.radius = 16.0 if kind == Kind.BADGER else 18.0 if kind == Kind.SHIELD else 17.0
	threat.unit.inertia = 0.83 if kind != Kind.LANTERN else 1.0
	threat.unit.speed = 73.0 if kind == Kind.BADGER else 68.0 if kind == Kind.SHIELD else 76.0
	threat.facing = at.direction_to(traveler)
	threat.shield_intact = kind == Kind.SHIELD
	threat.ready_at = game.time + 0.45
	threats[threat.unit.id] = threat
	return threat

static func _on_bridge(x: float) -> bool:
	return x >= BRIDGE_START and x <= BRIDGE_END

func walk(game, monster, dt: float) -> Vector2:
	var threat := threats.get(monster.id) as Threat
	if threat == null or monster.health <= 0.0 or threat.fuse_at < INF:
		return Vector2.ZERO
	threat.previous = monster.position
	if threat.depart_at < INF:
		return Vector2(-72.0, threat.flank * 120.0) if monster.stun <= 0.0 else Vector2.ZERO
	if threat.kind == Kind.BADGER:
		return _rush(game, threat, dt)
	if monster.stun > 0.0:
		return Vector2.ZERO
	return Vector2(monster.position).direction_to(traveler) * float(monster.speed)

func _rush(game, threat: Threat, dt: float) -> Vector2:
	var at: Vector2 = threat.unit.position
	if threat.rush == Rush.WARN:
		if game.time < threat.until:
			return Vector2.ZERO
		threat.rush = Rush.CHARGE
		threat.unit.stun = 0.0
		threat.until = game.time + at.distance_to(threat.target) / PaperEnemies.RUSH_SPEED
	if threat.rush == Rush.CHARGE:
		return ((threat.target - at) / dt).limit_length(PaperEnemies.RUSH_SPEED)
	if threat.rush == Rush.RECOVER:
		if game.time < threat.until:
			return Vector2.ZERO
		threat.rush = Rush.HUNT
	if active_badger == null and threat.unit.stun <= 0.0 and game.time >= threat.ready_at \
			and at.distance_squared_to(traveler) <= 248.0 * 248.0:
		active_badger = threat
		threat.rush = Rush.WARN
		threat.until = game.time + PaperEnemies.RUSH_WARNING
		threat.struck = false
		threat.unit.velocity = Vector2.ZERO
		threat.start = at
		var ahead := minf(GATE, traveler.x + 86.0)
		var width := 146.0
		if _on_bridge(at.x) and _on_bridge(traveler.x) and absf(at.y - trail_y(at.x)) <= 56.0:
			ahead = minf(BRIDGE_END - 12.0, traveler.x + 61.0)
			width = 44.0
		var across := Vector2(ahead, trail_y(ahead) - threat.flank * width)
		threat.target = threat_motion(threat.unit, at + (across - at).limit_length(290.0))
		threat.facing = at.direction_to(threat.target)
		game.events.append({"kind": "endless_charge_warn", "position": at})
		return Vector2.ZERO
	if threat.unit.stun > 0.0:
		return Vector2.ZERO
	return at.direction_to(traveler) * float(threat.unit.speed)

func hit_force(game, monster, heading: Vector2, force: float, chain, shot) -> float:
	var threat := threats.get(monster.id) as Threat
	if threat == null:
		return force
	if monster.health <= 0.0:
		return -1.0
	var damage := float(shot.damage) if shot != null else (maxf(1.0, chain.damage * 0.75) if chain != null else 1.0)
	if threat.shield_intact:
		if shot == null or shot.lantern_burst or not PaperEnemies.front_hit(heading, threat.facing):
			threat.shield_intact = false
			game.events.append({"kind": "endless_shield_break", "position": monster.position, "direction": threat.facing})
		else:
			force *= PaperEnemies.SHIELD_FORCE
			damage *= PaperEnemies.SHIELD_DAMAGE
	if threat == active_badger:
		if PaperEnemies.stops_rush(shot):
			_stop_rush(game.time, threat)
			interrupted += 1
			game.events.append({"kind": "endless_charge_stop", "position": monster.position, "direction": heading})
		else:
			force = 0.0
	if threat.kind == Kind.LANTERN and threat.fuse_at == INF and PaperEnemies.lights_lantern(shot, chain):
		threat.fuse_at = game.time + PaperEnemies.LANTERN_FUSE
		game.events.append({"kind": "endless_lantern_lit", "position": monster.position})
	if threat.fuse_at == INF:
		monster.health -= damage
		if monster.health <= 0.0:
			monster.vanish_at = game.time + (PaperEnemies.CARRY_TIME if force * monster.inertia >= PaperEnemies.CARRY_SPEED else 0.13)
			if threat == active_badger:
				_stop_rush(game.time, threat)
	return force

func _stop_rush(time: float, threat: Threat) -> void:
	threat.rush = Rush.RECOVER
	threat.until = time + PaperEnemies.RUSH_RECOVERY
	threat.ready_at = time + PaperEnemies.RUSH_WIND_DOWN
	active_badger = null

func shield(game) -> void:
	shield_until = game.time + game.BEAT * WARD_BEATS
	game.events.append({"kind": "escort_guard", "position": traveler})

func _hurt(game, contact: Vector2, direction: Vector2, attacker: int) -> void:
	if game.time < protected_until:
		return
	var outcome := "escort_block"
	if game.time < shield_until:
		shield_until = -1.0
		shields_used += 1
	else:
		charms -= 1
		protected_until = game.time + 0.88
		outcome = "escort_hurt"
	game.events.append({"kind": outcome, "position": traveler, "contact": contact,
		"direction": Vector2.RIGHT if direction == Vector2.ZERO else direction.normalized(),
		"attacker": attacker, "charms_after": charms})

func finish(game) -> void:
	for id in threats.keys():
		var threat := threats[id]
		var at: Vector2 = threat.unit.position
		if threat.fuse_at < INF:
			if game.time >= threat.fuse_at:
				game.shots.append(game._lantern_burst(at))
				game.events.append({"kind": "endless_lantern_burst", "position": at})
				_remove(game, threat, true)
			continue
		if threat.unit.health <= 0.0:
			if game.time >= threat.unit.vanish_at:
				_remove(game, threat, true)
			continue
		if threat.rush == Rush.CHARGE:
			var path := Geometry2D.get_closest_point_to_segment(traveler, threat.previous, at)
			if not threat.struck and path.distance_squared_to(traveler) < RUSH_CLEARANCE * RUSH_CLEARANCE:
				var heading := threat.previous.direction_to(at)
				_hurt(game, path, threat.facing if heading == Vector2.ZERO else heading, Kind.BADGER)
				threat.struck = true
			if game.time >= threat.until or at.distance_squared_to(threat.target) < 1.0:
				_stop_rush(game.time, threat)
		elif threat.kind != Kind.BADGER and threat.depart_at == INF and threat.unit.stun <= 0.0 \
				and at.distance_squared_to(traveler) < 30.0 * 30.0:
			_hurt(game, at, at.direction_to(traveler), threat.kind)
			threat.depart_at = game.time + 0.65
		if game.time >= threat.depart_at or at.x < traveler.x - 475.0:
			_remove(game, threat, false)

func _remove(game, threat: Threat, defeated: bool) -> void:
	if active_badger == threat:
		active_badger = null
	if defeated:
		var velocity: Vector2 = threat.unit.velocity
		game.clears += 1
		game.events.append({"kind": "endless_clear", "position": threat.unit.position,
			"direction": velocity.normalized(), "enemy": threat.kind})
	game.monsters.erase(threat.unit)
	threats.erase(threat.unit.id)
