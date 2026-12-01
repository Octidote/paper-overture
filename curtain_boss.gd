extends RefCounted

const Model = preload("res://stage_model.gd")

enum Phase { REVEAL, AWAIT_CHALLENGE, READY, MASK, UNMASK, SLEEVES, CODA, WON, LOST }
enum Attack { SWEEP, PAPER }
enum Action { WINDUP, STRIKE, CHANGE, RECOVER, OPEN, STAGGER }
enum Outcome { PENDING, HIT, HURT, TIMEOUT }
enum Cue { DRUM, CLAPPER, SNAP, HURT, CURTAIN, PAPER_BREAK, GRAZE }

const INTRO_TIME := 1.06
const READY_TIME := 2.0 * Model.BEAT
const MASK_FOLDS := 3
const SLEEVE_COUNT := 2
const MAX_HEALTH := MASK_FOLDS + SLEEVE_COUNT
const UNMASK_TIME := 0.79
const DEFEAT_TIME := 0.88
const START := Vector2(480, 215)
const PLAY_AREA := Rect2(67, 152, 826, 349)
const SWEEP_WINDUP := 2.0 * Model.BEAT
const SWEEP_TIME := 0.35
const SWEEP_END := SWEEP_WINDUP + SWEEP_TIME
const SWEEP_START := Vector2(367, 194)
const SWEEP_FINISH := Vector2(593, 194)
const SLEEVE_RADIUS := 49.0
const PAPER_ORIGIN := Vector2(580, 72)
const PAPER_LOCK := 0.50
const PAPER_WINDUP := 0.80
const PAPER_SPREAD := deg_to_rad(22.0)
const PAPER_SPEED := 480.0
const PAPER_RADIUS := 9.0
const PLAYER_RADIUS := 10.0
const MASK_POINT := Vector2(480, 62)
const CUFF_POINTS := [Vector2(368, 76), Vector2(580, 72)]
const WEAK_RADIUS := 25.0
const RECOVER_TIME := 0.24
const OPEN_TIME := 2.0
const CHANGE_TIME := 0.30
const STAGGER_TIME := 0.40
const HURT_GRACE := 0.65
const SHARD_TIME := 0.32

class FlyingPaper:
	var direction := Vector2.ZERO
	var launch := 0.0
	var exit_at := 0.0
	var lane := 0

	func at(stamp: float) -> Vector2:
		return PAPER_ORIGIN + direction * PAPER_SPEED * maxf(0.0, stamp - launch)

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
var on_beat_hit := false
var outcome := Outcome.PENDING
var outcome_at := -INF
var position := START
var direction := Vector2.UP
var moving := false
var stamina := 3
var folds := 0
var remaining_sleeves := (1 << SLEEVE_COUNT) - 1
var active_side := 0
var paper_aim := Vector2.DOWN
var papers: Array[FlyingPaper] = []
var bursts: Array[PaperBurst] = []
var events: Array[Vector2i] = []
var one_round: bool
var model: Model

var _confirm_after_reveal: bool
var _next_attack := Attack.SWEEP
var _followup := false
var _use_followup := false
var _attack_hurt := false
var _weak_open := INF
var _weak_close := INF
var _stagger_end := INF
var _launch_times: Dictionary[int, float] = {}

func _init(battle: Model, confirm_after_reveal := false, single := false) -> void:
	model = battle
	_confirm_after_reveal = confirm_after_reveal
	one_round = single
	if one_round:
		_enter(Phase.MASK)
		_begin_round(0.0)
		events.append(Vector2i(Cue.DRUM, 0))
	else:
		events.append(Vector2i(Cue.CURTAIN, 0))

func accept_challenge() -> bool:
	if phase != Phase.AWAIT_CHALLENGE:
		return false
	_enter(Phase.READY)
	events.append(Vector2i(Cue.DRUM, 0))
	return true

func fighting() -> bool:
	return phase in [Phase.MASK, Phase.SLEEVES]

func can_move() -> bool:
	return outcome == Outcome.PENDING and (phase == Phase.READY or fighting())

func sleeve_left(side: int) -> bool:
	return (remaining_sleeves & (1 << side)) != 0

func health_remaining() -> int:
	return MASK_FOLDS - folds + int(sleeve_left(0)) + int(sleeve_left(1))

func weak_point() -> Vector2:
	return CUFF_POINTS[active_side] if phase == Phase.SLEEVES else MASK_POINT

func vulnerable(stamp: float) -> bool:
	return fighting() and outcome == Outcome.PENDING and action in [Action.RECOVER, Action.OPEN] \
		and stamp >= _weak_open and stamp < _weak_close

func hint() -> String:
	if not can_move() or (folds > 0 and not one_round):
		return ""
	if vulnerable(time):
		return "瞄准面具"
	if fighting() and action in [Action.WINDUP, Action.STRIKE]:
		return "躲开横扫" if attack == Attack.SWEEP else "躲开飞纸"
	return ""

static func sleeve_point(sample: float) -> Vector2:
	return SWEEP_START.lerp(SWEEP_FINISH, smoothstep(SWEEP_WINDUP, SWEEP_END, sample))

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
	var previous := time
	time += dt
	age += dt
	model.time = time
	model.phase = time
	if (phase == Phase.READY or fighting()) and outcome == Outcome.PENDING \
			and floori(previous / Model.BEAT) != floori(time / Model.BEAT):
		events.append(Vector2i(Cue.DRUM, 0))
	var old_position := position
	if can_move():
		position = (position + movement.limit_length() * Model.PLAYER_SPEED * dt).clamp(PLAY_AREA.position, PLAY_AREA.end)
	model.position = position
	moving = position != old_position
	_advance_phase()
	if fighting() and outcome == Outcome.PENDING:
		_advance_attack(previous, old_position)
	_advance_waves(previous)
	_advance_papers(previous, old_position)
	if fighting() and outcome == Outcome.PENDING and action == Action.STRIKE and attack == Attack.PAPER and papers.is_empty():
		_end_attack(time)
	if fighting() and action == Action.OPEN and time >= _weak_close:
		if one_round:
			_end_trial(Outcome.TIMEOUT, _weak_close)
		else:
			_begin_round(_weak_close)
	if fighting() and action == Action.STAGGER and not one_round and time >= _stagger_end:
		if folds == MASK_FOLDS and phase == Phase.MASK:
			_enter(Phase.UNMASK)
		elif remaining_sleeves == 0:
			_enter(Phase.CODA)
		else:
			_begin_round(_stagger_end)
	if one_round and outcome != Outcome.PENDING and time - outcome_at >= 0.40:
		_enter(Phase.WON if outcome == Outcome.HIT else Phase.LOST)
	while not bursts.is_empty() and time - bursts[0].stamp > SHARD_TIME:
		bursts.pop_front()

func _advance_phase() -> void:
	match phase:
		Phase.REVEAL:
			if age >= INTRO_TIME:
				_enter(Phase.AWAIT_CHALLENGE if _confirm_after_reveal else Phase.READY)
		Phase.READY:
			if age >= READY_TIME:
				_enter(Phase.MASK)
				_begin_round(time)
		Phase.UNMASK:
			if age >= UNMASK_TIME:
				_enter(Phase.SLEEVES)
				_next_attack = Attack.SWEEP
				_begin_round(time)
		Phase.CODA:
			if age >= DEFEAT_TIME:
				_enter(Phase.WON)

func _advance_attack(previous: float, old_position: Vector2) -> void:
	if action == Action.CHANGE and time >= action_at + CHANGE_TIME:
		_begin_attack(Attack.PAPER if attack == Attack.SWEEP else Attack.SWEEP, action_at + CHANGE_TIME)
	if action == Action.RECOVER and time >= _weak_open:
		_set_action(Action.OPEN, _weak_open)
	if action not in [Action.WINDUP, Action.STRIKE]:
		return
	if attack == Attack.SWEEP:
		var strike_start := attack_at + SWEEP_WINDUP
		var strike_end := attack_at + SWEEP_END
		if time >= strike_start and action == Action.WINDUP:
			_set_action(Action.STRIKE, strike_start)
			events.append(Vector2i(Cue.CLAPPER, 0))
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
		if time >= strike_end and outcome == Outcome.PENDING and fighting():
			_end_attack(strike_end)
	elif action == Action.WINDUP:
		var lock_at := attack_at + PAPER_LOCK
		if previous < lock_at:
			var point := old_position.lerp(position, clampf((lock_at - previous) / (time - previous), 0.0, 1.0))
			paper_aim = PAPER_ORIGIN.direction_to(point)
		var launch := attack_at + PAPER_WINDUP
		if time >= launch:
			_set_action(Action.STRIKE, launch)
			events.append(Vector2i(Cue.CLAPPER, 0))
			for lane in range(-1, 2):
				var paper := FlyingPaper.new()
				paper.direction = paper_direction(lane)
				paper.launch = launch
				paper.exit_at = launch + paper_distance(paper.direction) / PAPER_SPEED
				paper.lane = lane
				papers.append(paper)

func paper_direction(lane: int) -> Vector2:
	return paper_aim.rotated(PAPER_SPREAD * lane)

static func paper_distance(heading: Vector2) -> float:
	var distance := INF
	for axis in range(2):
		if not is_zero_approx(heading[axis]):
			var edge := Model.FIELD.end[axis] if heading[axis] > 0.0 else Model.FIELD.position[axis]
			distance = minf(distance, (edge - PAPER_ORIGIN[axis]) / heading[axis])
	return distance

func _advance_waves(previous: float) -> void:
	for shot in model.shots:
		var start := maxf(previous, _launch_times[shot.id])
		if start >= time:
			continue
		var launch_until := minf(time, start + (shot.range_px - shot.travel) / shot.speed)
		if launch_until > start:
			_intercept_papers(shot, start, launch_until)
			if fighting() and outcome == Outcome.PENDING and action != Action.STAGGER:
				var point := weak_point()
				var contact := _wave_contact(shot, start, start, launch_until, point, point, WEAK_RADIUS)
				if contact < INF:
					if vulnerable(contact):
						_hit(shot, contact, point)
						shot.range_px = minf(shot.range_px, shot.travel + (contact - start) * shot.speed)
					else:
						events.append(Vector2i(Cue.GRAZE, 0))
		model._advance_shot(shot, time - start)
	for index in range(model.shots.size() - 1, -1, -1):
		var shot := model.shots[index]
		if shot.age > shot.range_px / shot.speed + 0.18:
			_launch_times.erase(shot.id)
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
	if one_round:
		_end_trial(Outcome.HURT, stamp)
	elif stamina == 0:
		_enter(Phase.LOST)

func _hit(shot: Model.Shot, stamp: float, point: Vector2) -> void:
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
	if one_round:
		_end_trial(Outcome.HIT, stamp)

func _end_trial(result: Outcome, stamp: float) -> void:
	outcome = result
	outcome_at = stamp
	moving = false

func _begin_round(stamp: float) -> void:
	var first := _next_attack
	_use_followup = phase == Phase.SLEEVES and remaining_sleeves == (1 << SLEEVE_COUNT) - 1
	_followup = false
	if phase == Phase.SLEEVES and not _use_followup:
		first = Attack.SWEEP if sleeve_left(0) else Attack.PAPER
	_next_attack = Attack.PAPER if first == Attack.SWEEP else Attack.SWEEP
	_begin_attack(first, stamp)

func _begin_attack(next: Attack, stamp: float) -> void:
	attack = next
	attack_at = stamp
	active_side = 0 if attack == Attack.SWEEP else 1
	_attack_hurt = false
	_weak_open = INF
	_weak_close = INF
	paper_aim = PAPER_ORIGIN.direction_to(position)
	_set_action(Action.WINDUP, stamp)

func _end_attack(stamp: float) -> void:
	if _use_followup and not _followup:
		_followup = true
		_set_action(Action.CHANGE, stamp)
	else:
		_weak_open = stamp + RECOVER_TIME
		_weak_close = _weak_open + OPEN_TIME
		_set_action(Action.RECOVER, stamp)

func _set_action(next: Action, stamp: float) -> void:
	action = next
	action_at = stamp

func _enter(next: Phase) -> void:
	phase = next
	age = 0.0
	if phase == Phase.LOST or phase == Phase.CODA:
		papers.clear()
