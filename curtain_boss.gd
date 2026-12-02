extends RefCounted

const Model = preload("res://stage_model.gd")

enum Phase { REVEAL, AWAIT_CHALLENGE, READY, MASK, UNMASK, SLEEVES, CODA, WON, LOST }
enum Attack { SWEEP, PAPER }
enum Action { ENTER, APPROACH, WINDUP, STRIKE, CHANGE, RECOVER, OPEN, STAGGER }
enum Cue { DRUM, CLAPPER, SNAP, HURT, CURTAIN, PAPER_BREAK, GRAZE, LAND, SWEEP_LOCK, OPENING, FOOTSTEP, MASK_LAND }

const INTRO_TIME := 1.45
const CURTAIN_PULL_TIME := 0.72
const CURTAIN_RELEASE_TIME := 1.00
const READY_TIME := 2.0 * Model.BEAT
const MASK_FOLDS := 3
const SLEEVE_COUNT := 2
const MAX_HEALTH := MASK_FOLDS + SLEEVE_COUNT
const UNMASK_TIME := 0.79
const MASK_LAND_TIME := 0.58
const DEFEAT_TIME := 0.88
const START := Vector2(480, 335)
const PLAY_AREA := Rect2(67, 152, 826, 349)
const BOSS_AREA := Rect2(210, 199, 540, 161)
const ENTRY_FROM := Vector2(480, 87)
const LANDING := Vector2(480, 199)
const ENTRY_TIME := 0.55
const APPROACH_TIME := 0.60
const APPROACH_RANGE := 120.0
const APPROACH_SPEED := 205.0
const STRIDE_DISTANCE := 48.0
const SWEEP_WINDUP := 2.0 * Model.BEAT
const SWEEP_LOCK := 0.62
const SWEEP_TIME := 0.35
const SWEEP_END := SWEEP_WINDUP + SWEEP_TIME
const SWEEP_REACH := 112.0
const SWEEP_HALF_ANGLE := deg_to_rad(65.0)
const SLEEVE_RADIUS := 49.0
const PAPER_OFFSET := Vector2(42, -24)
const PAPER_LOCK := 0.50
const PAPER_WINDUP := 0.80
const PAPER_SPREAD := deg_to_rad(22.0)
const PAPER_SPEED := 480.0
const PAPER_RADIUS := 9.0
const PLAYER_RADIUS := 10.0
const WEAK_RADIUS := 25.0
const RECOVER_TIME := 0.20
const OPEN_TIME := 1.35
const RETREAT_DISTANCE := 84.0
const CHANGE_TIME := 0.30
const STAGGER_TIME := 0.40
const HURT_GRACE := 0.65
const SHARD_TIME := 0.32
const GUARD_FEEDBACK_TIME := 0.19
const OPENING_FLASH_TIME := 0.20

class FlyingPaper:
	var origin := Vector2.ZERO
	var direction := Vector2.ZERO
	var launch := 0.0
	var exit_at := 0.0
	var lane := 0

	func at(stamp: float) -> Vector2:
		return origin + direction * PAPER_SPEED * maxf(0.0, stamp - launch)

class PaperBurst:
	var at := Vector2.ZERO
	var stamp := 0.0

var phase := Phase.REVEAL
var action := Action.WINDUP
var attack := Attack.SWEEP
var age := 0.0
var time := 0.0
var action_at := 0.0
var attack_at := 0.0
var last_hurt := -INF
var last_impact := -INF
var impact_point := Vector2.ZERO
var impact_was_mask := true
var guard_at := -INF
var guard_point := Vector2.ZERO
var guard_side := 0
var on_beat_hit := false
var position := START
var direction := Vector2.UP
var moving := false
var stamina := 3
var folds := 0
var remaining_sleeves := (1 << SLEEVE_COUNT) - 1
var active_side := 0
var boss_feet := LANDING
var boss_stride := 0.0
var boss_motion := Vector2.ZERO
var landed_at := INF
var unmask_at := INF
var unmask_feet := Vector2.ZERO
var sweep_origin := LANDING
var sweep_direction := Vector2.DOWN
var sweep_locked := false
var sweep_order := 1.0
var paper_origin := LANDING + PAPER_OFFSET
var paper_aim := Vector2.DOWN
var papers: Array[FlyingPaper] = []
var bursts: Array[PaperBurst] = []
var events: Array[Vector2i] = []
var model: Model

var _confirm_after_reveal: bool
var _next_attack := Attack.SWEEP
var _followup := false
var _use_followup := false
var _attack_hurt := false
var _weak_open := INF
var _weak_close := INF
var _stagger_end := INF
var _retreat_at := INF
var _retreat_from := LANDING
var _retreat_to := LANDING
var _retreat_side := 1.0
var _launch_times: Dictionary[int, float] = {}
var _guarded_shots: Dictionary[int, bool] = {}

func _init(battle: Model, confirm_after_reveal := false) -> void:
	model = battle
	_confirm_after_reveal = confirm_after_reveal

func accept_challenge() -> bool:
	if phase != Phase.AWAIT_CHALLENGE:
		return false
	_enter(Phase.READY)
	events.append(Vector2i(Cue.DRUM, 0))
	return true

func fighting() -> bool:
	return phase in [Phase.MASK, Phase.SLEEVES]

func can_move() -> bool:
	return phase == Phase.READY or fighting()

func sleeve_left(side: int) -> bool:
	return (remaining_sleeves & (1 << side)) != 0

func health_remaining() -> int:
	return MASK_FOLDS - folds + int(sleeve_left(0)) + int(sleeve_left(1))

func foot_at(stamp: float) -> Vector2:
	if action in [Action.RECOVER, Action.OPEN]:
		var retreat := clampf((stamp - _retreat_at) / (RECOVER_TIME + OPEN_TIME), 0.0, 1.0)
		return _retreat_from.lerp(_retreat_to, retreat)
	return boss_feet

func weak_point(stamp := -INF) -> Vector2:
	var offset := Vector2(0, -12)
	if phase == Phase.SLEEVES:
		offset = Vector2(34 if active_side == 1 else -34, 4)
	return foot_at(time if stamp == -INF else stamp) + offset

func vulnerable(stamp: float) -> bool:
	return fighting() and action in [Action.RECOVER, Action.OPEN] \
		and stamp >= _weak_open and stamp < _weak_close

func weak_edge_strength() -> float:
	if not vulnerable(time):
		return 0.0
	return lerpf(1.0, 0.63, smoothstep(0.025, OPENING_FLASH_TIME, time - _weak_open))

func hint() -> String:
	if not fighting():
		return ""
	if vulnerable(time):
		if phase == Phase.MASK and folds == 0:
			return "瞄准面具"
		if phase == Phase.SLEEVES and sleeve_left(0) and sleeve_left(1):
			return "瞄准铜扣"
	if phase == Phase.MASK and folds == 0 and action in [Action.ENTER, Action.APPROACH, Action.WINDUP, Action.STRIKE]:
		return "躲开横扫" if attack == Attack.SWEEP else "躲开飞纸"
	return ""

func sleeve_point(sample: float) -> Vector2:
	return sweep_at(smoothstep(SWEEP_WINDUP, SWEEP_END, sample))

func sweep_at(progress: float) -> Vector2:
	var angle := lerpf(-SWEEP_HALF_ANGLE, SWEEP_HALF_ANGLE, progress) * sweep_order
	return sweep_origin + sweep_direction.rotated(angle) * SWEEP_REACH

func fire(aim: Vector2, fraction: float) -> Model.Shot:
	if not can_move():
		return null
	var shot := model.cast(aim, fraction)
	if shot != null:
		_launch_times[shot.id] = time + fraction
	return shot

func tick(dt: float, movement := Vector2.ZERO) -> void:
	if phase in [Phase.AWAIT_CHALLENGE, Phase.WON, Phase.LOST]:
		return
	var previous_age := age
	age += dt
	if phase == Phase.REVEAL:
		if previous_age < CURTAIN_PULL_TIME and age >= CURTAIN_PULL_TIME:
			events.append(Vector2i(Cue.CURTAIN, 0))
		if age >= INTRO_TIME:
			_enter(Phase.AWAIT_CHALLENGE if _confirm_after_reveal else Phase.READY)
			if phase == Phase.READY:
				events.append(Vector2i(Cue.DRUM, 0))
		return
	var previous := time
	time += dt
	model.time = time
	model.phase = time
	if can_move() and floori(previous / Model.BEAT) != floori(time / Model.BEAT):
		events.append(Vector2i(Cue.DRUM, 0))
	var old_position := position
	var old_feet := boss_feet
	var approaching := fighting() and action == Action.APPROACH
	if can_move():
		position = (position + movement.limit_length() * Model.PLAYER_SPEED * dt).clamp(PLAY_AREA.position, PLAY_AREA.end)
	model.position = position
	moving = position != old_position
	_advance_phase(previous_age)
	if fighting():
		_advance_attack(previous, old_position)
	_advance_waves(previous)
	_advance_papers(previous, old_position)
	if fighting() and action == Action.STRIKE and attack == Attack.PAPER and papers.is_empty():
		_end_attack(time)
	if fighting() and action == Action.OPEN and time >= _weak_close:
		boss_feet = foot_at(_weak_close)
		_begin_round(_weak_close)
	if fighting() and action == Action.STAGGER and time >= _stagger_end:
		if folds == MASK_FOLDS and phase == Phase.MASK:
			_enter(Phase.UNMASK)
		elif remaining_sleeves == 0:
			_enter(Phase.CODA)
		else:
			_begin_round(_stagger_end)
	boss_feet = foot_at(time)
	boss_motion = boss_feet - old_feet
	var previous_step := floori(boss_stride / (STRIDE_DISTANCE * 0.5))
	boss_stride += boss_motion.length()
	if approaching and time - landed_at > 0.08:
		var step := floori(boss_stride / (STRIDE_DISTANCE * 0.5))
		if step > previous_step:
			events.append(Vector2i(Cue.FOOTSTEP, step % 2))
	while not bursts.is_empty() and time - bursts[0].stamp > SHARD_TIME:
		bursts.pop_front()

func _advance_phase(previous_age: float) -> void:
	match phase:
		Phase.READY:
			if age >= READY_TIME:
				_enter(Phase.MASK)
				_begin_round(time)
		Phase.UNMASK:
			if previous_age < MASK_LAND_TIME and age >= MASK_LAND_TIME:
				events.append(Vector2i(Cue.MASK_LAND, 0))
			if age >= UNMASK_TIME:
				_enter(Phase.SLEEVES)
				_next_attack = Attack.SWEEP
				_begin_round(time)
		Phase.CODA:
			if age >= DEFEAT_TIME:
				_enter(Phase.WON)

func _advance_attack(previous: float, old_position: Vector2) -> void:
	if action == Action.ENTER and time >= action_at + ENTRY_TIME:
		landed_at = action_at + ENTRY_TIME
		boss_feet = LANDING
		events.append(Vector2i(Cue.LAND, 0))
		_begin_attack(attack, action_at + ENTRY_TIME)
	if action == Action.CHANGE and time >= action_at + CHANGE_TIME:
		_begin_attack(Attack.PAPER if attack == Attack.SWEEP else Attack.SWEEP, action_at + CHANGE_TIME)
	if action == Action.APPROACH:
		var elapsed := minf(time, action_at + APPROACH_TIME) - maxf(previous, action_at)
		if elapsed <= 0.0:
			return
		var stride := minf(APPROACH_SPEED * maxf(elapsed, 0.0), maxf(0.0, boss_feet.distance_to(position) - APPROACH_RANGE))
		var step := boss_feet.move_toward(position, stride).clamp(BOSS_AREA.position, BOSS_AREA.end)
		if time >= action_at + APPROACH_TIME or step.is_equal_approx(boss_feet) or step.distance_to(position) <= APPROACH_RANGE:
			boss_feet = step
			sweep_origin = boss_feet
			attack_at = time
			_set_action(Action.WINDUP, time)
		else:
			boss_feet = step
	if action == Action.RECOVER and time >= _weak_open:
		_set_action(Action.OPEN, _weak_open)
		events.append(Vector2i(Cue.OPENING, 0))
	if action not in [Action.WINDUP, Action.STRIKE]:
		return
	if attack == Attack.SWEEP:
		var lock_at := attack_at + SWEEP_LOCK
		if not sweep_locked:
			var sample := clampf((lock_at - previous) / (time - previous), 0.0, 1.0)
			var facing := sweep_origin.direction_to(old_position.lerp(position, sample))
			if facing != Vector2.ZERO:
				sweep_direction = facing
			if time >= lock_at:
				sweep_locked = true
				events.append(Vector2i(Cue.SWEEP_LOCK, 0))
		var strike_start := attack_at + SWEEP_WINDUP
		var strike_end := attack_at + SWEEP_END
		if time >= strike_start and action == Action.WINDUP:
			_set_action(Action.STRIKE, strike_start)
			events.append(Vector2i(Cue.CLAPPER, Attack.SWEEP))
		var from := maxf(previous, strike_start)
		var to := minf(time, strike_end)
		if from <= to and not _attack_hurt:
			var player_start := old_position.lerp(position, (from - previous) / (time - previous))
			var player_end := old_position.lerp(position, (to - previous) / (time - previous))
			var relative_start := sleeve_point(from - attack_at) - player_start
			var relative_end := sleeve_point(to - attack_at) - player_end
			var contact := _circle_contact(relative_start, relative_end, SLEEVE_RADIUS, SLEEVE_RADIUS, false)
			if contact < INF:
				_hurt(lerpf(from, to, contact))
		if time >= strike_end and fighting():
			_end_attack(strike_end)
	elif action == Action.WINDUP:
		var lock_at := attack_at + PAPER_LOCK
		if previous < lock_at:
			var point := old_position.lerp(position, clampf((lock_at - previous) / (time - previous), 0.0, 1.0))
			var heading := paper_origin.direction_to(point)
			if heading != Vector2.ZERO:
				paper_aim = heading
		var launch := attack_at + PAPER_WINDUP
		if time >= launch:
			_set_action(Action.STRIKE, launch)
			events.append(Vector2i(Cue.CLAPPER, Attack.PAPER))
			for lane in range(-1, 2):
				var paper := FlyingPaper.new()
				paper.origin = paper_origin
				paper.direction = paper_direction(lane)
				paper.launch = launch
				paper.exit_at = launch + paper_distance(paper.direction) / PAPER_SPEED
				paper.lane = lane
				papers.append(paper)

func paper_direction(lane: int) -> Vector2:
	return paper_aim.rotated(PAPER_SPREAD * lane)

func paper_distance(heading: Vector2) -> float:
	return _distance_to_boundary(paper_origin, heading, Model.FIELD)

static func _distance_to_boundary(origin: Vector2, heading: Vector2, bounds: Rect2) -> float:
	var distance := INF
	for axis in range(2):
		if not is_zero_approx(heading[axis]):
			var edge := bounds.end[axis] if heading[axis] > 0.0 else bounds.position[axis]
			distance = minf(distance, (edge - origin[axis]) / heading[axis])
	return distance

func _advance_waves(previous: float) -> void:
	for shot in model.shots:
		var start := maxf(previous, _launch_times[shot.id])
		if start >= time:
			continue
		var launch_until := minf(time, start + (shot.range_px - shot.travel) / shot.speed)
		if launch_until > start:
			_intercept_papers(shot, start, launch_until)
			if fighting() and action != Action.STAGGER:
				var first := weak_point(start)
				var last := weak_point(launch_until)
				var contact := _wave_contact(shot, start, start, launch_until, first, last, WEAK_RADIUS)
				if contact < INF:
					var target := weak_point(contact)
					if vulnerable(contact):
						_hit(shot, contact, target)
						shot.range_px = minf(shot.range_px, shot.travel + (contact - start) * shot.speed)
					elif not _guarded_shots.has(shot.id):
						_guarded_shots[shot.id] = true
						guard_at = contact
						guard_point = target.move_toward(shot.origin, WEAK_RADIUS)
						guard_side = active_side
						if phase == Phase.MASK:
							guard_side = int(shot.origin.x >= boss_feet.x)
						events.append(Vector2i(Cue.GRAZE, guard_side))
		model._advance_shot(shot, time - start)
	for index in range(model.shots.size() - 1, -1, -1):
		var shot := model.shots[index]
		if shot.is_expired():
			_launch_times.erase(shot.id)
			_guarded_shots.erase(shot.id)
			model.shots.remove_at(index)

func _intercept_papers(shot: Model.Shot, wave_start: float, wave_end: float) -> void:
	for index in range(papers.size() - 1, -1, -1):
		var paper := papers[index]
		var from := maxf(wave_start, paper.launch)
		var to := minf(wave_end, paper.exit_at)
		if to < from:
			continue
		var contact := _wave_contact(shot, wave_start, from, to, paper.at(from), paper.at(to), PAPER_RADIUS)
		if contact < INF:
			_break_paper(index, contact)

static func _wave_contact(shot: Model.Shot, wave_start: float, from: float, to: float,
		first: Vector2, last: Vector2, radius: float) -> float:
	var before := shot.travel + (from - wave_start) * shot.speed
	var after := before + (to - from) * shot.speed
	var fraction := _circle_contact(first - shot.origin, last - shot.origin, before + radius, after + radius, true)
	if fraction == INF or not Model.covers_direction(shot, first.lerp(last, fraction), radius):
		return INF
	return lerpf(from, to, fraction)

static func _circle_contact(first: Vector2, last: Vector2, before: float, after: float, leading: bool) -> float:
	# Solve |first + delta * t|² = (before + growth * t)² in this physics step.
	var c := first.length_squared() - before * before
	if c < -0.00001:
		return INF if leading else 0.0
	var delta := last - first
	var growth := after - before
	var a := delta.length_squared() - growth * growth
	var b := 2.0 * (first.dot(delta) - before * growth)
	if absf(a) < 0.000001:
		var t := -c / b if b < 0.0 else INF
		return clampf(t, 0.0, 1.0) if t >= -0.000001 and t <= 1.000001 else INF
	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return INF
	var t := (-b - sqrt(disc)) / (2.0 * a)
	return clampf(t, 0.0, 1.0) if t >= -0.000001 and t <= 1.000001 else INF

func _advance_papers(previous: float, old_position: Vector2) -> void:
	for index in range(papers.size() - 1, -1, -1):
		var paper := papers[index]
		var from := maxf(previous, paper.launch)
		var to := minf(time, paper.exit_at)
		var player_start := old_position.lerp(position, (from - previous) / (time - previous))
		var player_end := old_position.lerp(position, (to - previous) / (time - previous))
		var radius := PAPER_RADIUS + PLAYER_RADIUS
		var contact := _circle_contact(paper.at(from) - player_start, paper.at(to) - player_end, radius, radius, false)
		if contact < INF:
			var stamp := lerpf(from, to, contact)
			_break_paper(index, stamp)
			_hurt(stamp)
			if phase == Phase.LOST:
				return
		elif time >= paper.exit_at:
			papers.remove_at(index)

func _break_paper(index: int, stamp: float) -> void:
	var burst := PaperBurst.new()
	burst.at = papers[index].at(stamp)
	burst.stamp = stamp
	bursts.append(burst)
	papers.remove_at(index)
	events.append(Vector2i(Cue.PAPER_BREAK, 0))

func _hurt(stamp: float) -> void:
	if _attack_hurt or stamina <= 0 or stamp - last_hurt < HURT_GRACE:
		return
	_attack_hurt = true
	stamina -= 1
	last_hurt = stamp
	events.append(Vector2i(Cue.HURT, 0))
	if stamina == 0:
		_enter(Phase.LOST)

func _hit(shot: Model.Shot, stamp: float, point: Vector2) -> void:
	boss_feet = foot_at(stamp)
	last_impact = stamp
	impact_point = point.move_toward(shot.origin, WEAK_RADIUS)
	impact_was_mask = phase == Phase.MASK
	on_beat_hit = shot.on_beat
	events.append(Vector2i(Cue.SNAP, int(on_beat_hit)))
	_set_action(Action.STAGGER, stamp)
	if impact_was_mask:
		folds += 1
	else:
		remaining_sleeves &= ~(1 << active_side)
	_stagger_end = stamp + STAGGER_TIME + (Model.BEAT if on_beat_hit else 0.0)

func _begin_round(stamp: float) -> void:
	var first := _next_attack
	_use_followup = phase == Phase.SLEEVES and remaining_sleeves == (1 << SLEEVE_COUNT) - 1
	_followup = false
	if phase == Phase.SLEEVES and not _use_followup:
		first = Attack.SWEEP if sleeve_left(0) else Attack.PAPER
	_next_attack = Attack.PAPER if first == Attack.SWEEP else Attack.SWEEP
	if landed_at < INF:
		_begin_attack(first, stamp)
	else:
		attack = first
		_set_action(Action.ENTER, stamp)

func _begin_attack(next: Attack, stamp: float) -> void:
	attack = next
	attack_at = stamp
	active_side = 0 if attack == Attack.SWEEP else 1
	_attack_hurt = false
	_weak_open = INF
	_weak_close = INF
	sweep_locked = false
	if attack == Attack.SWEEP:
		sweep_order *= -1.0
		sweep_origin = boss_feet
		sweep_direction = boss_feet.direction_to(position)
		if sweep_direction == Vector2.ZERO:
			sweep_direction = Vector2.DOWN
		_set_action(Action.APPROACH, stamp)
	else:
		paper_origin = boss_feet + PAPER_OFFSET
		paper_aim = paper_origin.direction_to(position)
		if paper_aim == Vector2.ZERO:
			paper_aim = Vector2.DOWN
		_set_action(Action.WINDUP, stamp)

func _end_attack(stamp: float) -> void:
	if _use_followup and not _followup:
		_followup = true
		_set_action(Action.CHANGE, stamp)
	else:
		_start_retreat(stamp)
		_weak_open = stamp + RECOVER_TIME
		_weak_close = _weak_open + OPEN_TIME
		_set_action(Action.RECOVER, stamp)

func _start_retreat(stamp: float) -> void:
	_retreat_at = stamp
	_retreat_from = boss_feet
	var away := position.direction_to(boss_feet)
	if away == Vector2.ZERO:
		away = Vector2.UP
	var preferred := away
	var distance := 0.0
	for offset in [0.25, -0.25, 0.50, -0.50]:
		var step := away.rotated(PI * offset * _retreat_side)
		var space := _distance_to_boundary(boss_feet, step, BOSS_AREA)
		if space > distance:
			preferred = step
			distance = space
		if space >= RETREAT_DISTANCE:
			break
	if distance < RETREAT_DISTANCE:
		preferred = boss_feet.direction_to(BOSS_AREA.get_center())
		distance = _distance_to_boundary(boss_feet, preferred, BOSS_AREA)
	_retreat_to = (boss_feet + preferred * minf(distance, RETREAT_DISTANCE)).clamp(BOSS_AREA.position, BOSS_AREA.end)
	_retreat_side *= -1.0

func _set_action(next: Action, stamp: float) -> void:
	action = next
	action_at = stamp

func _enter(next: Phase) -> void:
	phase = next
	age = 0.0
	if phase == Phase.UNMASK:
		unmask_at = time
		unmask_feet = boss_feet
	if phase == Phase.LOST or phase == Phase.CODA:
		papers.clear()
