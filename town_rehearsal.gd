extends RefCounted

const Model = preload("res://stage_model.gd")
const Escort = preload("res://escort_run.gd")
const Gate = preload("res://town_gate.gd")

enum State { STREET, DEMO, RESPONSE, WALK_RESPONSE, COUNT_IN, OUTRO, BOW, WON }
enum Voice { PIPA, SUONA, BELLS, CLAPPER, DRUM, REST, OPEN, ECHO }
enum Venue { TEA, INN, ALLEY, STONE_LAMP, STAGE }

signal phrase_started(cue: int, offset: float)

const START := Vector2(4621, 14)
const STREET_START := 4550.0
const STREET_END := 7525.0
const VENUES := [Vector2(4732, -6), Vector2(5520, 114), Vector2(6150, 20), Vector2(6740, 45), Vector2(7430, 112)]
const STREET_CURVE := [Vector2(4550, 10), Vector2(4900, 16), Vector2(5170, -33),
	Vector2(5520, 52), Vector2(5880, 65), Vector2(6280, -32), Vector2(6750, -7),
	Vector2(7200, 77), Vector2(7525, 79)]
const NAMES := ["茶铺", "客栈", "酒旗巷", "石灯街", "灯棚"]
const CHARTS := [
	[Voice.CLAPPER, Voice.REST, Voice.CLAPPER, Voice.OPEN],
	[Voice.DRUM, Voice.OPEN, Voice.CLAPPER, Voice.REST, Voice.DRUM, Voice.OPEN, Voice.CLAPPER, Voice.OPEN],
	[Voice.DRUM, Voice.OPEN, Voice.OPEN, Voice.CLAPPER, Voice.DRUM, Voice.OPEN, Voice.CLAPPER, Voice.OPEN],
	[Voice.ECHO, Voice.OPEN, Voice.REST, Voice.OPEN, Voice.DRUM, Voice.OPEN, Voice.CLAPPER, Voice.OPEN],
	[Voice.DRUM, Voice.OPEN, Voice.CLAPPER, Voice.OPEN, Voice.DRUM, Voice.REST, Voice.CLAPPER, Voice.OPEN],
]
const PITCHES := [
	[0, 0, 0, 62],
	[0, 65, 0, 0, 0, 67, 0, 62],
	[0, 65, 67, 0, 0, 65, 0, 62],
	[0, 67, 0, 65, 0, 60, 0, 62],
	[0, 65, 0, 67, 0, 0, 0, 62],
]
const COUNT_IN_CUE := 5
const OUTRO_CUE := 6
const ECHO_SLOT := 1
const PICKUP_BEATS := 4
const BOW_TIME := 1.55
const JOIN_RADIUS := 74.0
const WALK_SPEED := 109.0
const WALK_LEAD := 90.0

var state := State.STREET
var stop := Venue.TEA
var time := 0.0
var clock := 0.0
var position := START
var direction := Vector2.RIGHT
var companions := [START + Vector2(31, -11), VENUES[Venue.INN] + Vector2(35, -17)]
var companion_moving := [false, false]
var faces := [1.0, -1.0]
var moving := false
var recruited := false
var lanterns := 0
var tea_demo_seen: bool
var picks: Dictionary[int, int] = {}
# Instrument events carry their MIDI pitch; percussion has no pitch.
var notes: Array[Vector2i] = []
var message := ""
var message_until := 0.0
var stamped_slot := -1
var stamped_at := -INF
var bow := 0.0

var _trail: Array[Vector2] = []
var _idle := 0.0
var _next_beat := 0
var _complete_at := INF
var _alley_echo := Vector2i.ZERO

func _init(demo_seen := false) -> void:
	tea_demo_seen = demo_seen
	_reset_trail()

static func street_y(x: float) -> float:
	for index in range(1, STREET_CURVE.size()):
		var right: Vector2 = STREET_CURVE[index]
		if x <= right.x:
			var left: Vector2 = STREET_CURVE[index - 1]
			return lerpf(left.y, right.y, smoothstep(left.x, right.x, x))
	return STREET_CURVE[-1].y

func destination() -> Vector2:
	return VENUES[stop]

func can_interact() -> bool:
	return state == State.STREET and not is_walk_venue() and position.distance_to(destination()) <= JOIN_RADIUS

func is_walk_venue() -> bool:
	return stop in [Venue.ALLEY, Venue.STONE_LAMP]

func street_marker() -> Vector2:
	if is_walk_venue():
		var start_x: float = VENUES[stop - 1].x + WALK_LEAD
		return Vector2(start_x, street_y(start_x) + 24.0)
	return destination()

func is_finale() -> bool:
	return stop == Venue.STAGE

func curtain_handoff() -> float:
	if state != State.BOW:
		return 0.0
	return smoothstep(BOW_TIME - 0.20, BOW_TIME - 0.05, clock)

func chart() -> Array:
	return CHARTS[stop]

func is_playing() -> bool:
	return is_playing_on_spot() or state == State.WALK_RESPONSE

func is_playing_on_spot() -> bool:
	return state in [State.DEMO, State.RESPONSE, State.COUNT_IN, State.OUTRO]

func accepts_notes() -> bool:
	return state in [State.RESPONSE, State.WALK_RESPONSE]

static func beat_slot(sample: float, length: int) -> int:
	var beat := roundi(sample / Model.BEAT)
	return posmod(beat, length) if beat >= 0 and Model.beat_near(sample) else -1

func next_open_beat(sample: float) -> int:
	if not accepts_notes():
		return -1
	var beats := chart()
	var first := maxi(0, ceili(sample / Model.BEAT))
	for beat in range(first, first + beats.size()):
		var slot := posmod(beat, beats.size())
		if beats[slot] == Voice.OPEN and not picks.has(slot):
			return beat
	return -1

func interact() -> bool:
	if not can_interact():
		return false
	if is_finale():
		_start_phrase(State.COUNT_IN)
	elif stop == Venue.TEA and not tea_demo_seen:
		_start_phrase(State.DEMO)
	else:
		_start_phrase(State.RESPONSE)
	moving = false
	return true

func _start_phrase(next_state: State) -> void:
	state = next_state
	clock = -Model.BEAT
	_next_beat = 0
	_complete_at = INF
	stamped_slot = -1
	message = ""
	message_until = 0.0

func press(instrument: int, fraction: float) -> void:
	if not accepts_notes() or instrument < Voice.PIPA or instrument > Voice.BELLS:
		return
	var sample := clock + fraction
	var beats := chart()
	var slot := beat_slot(sample, beats.size())
	if slot < 0:
		_feedback("等「接」亮起")
	elif beats[slot] != Voice.OPEN:
		_feedback("这一拍休止" if beats[slot] == Voice.REST else "给同伴留一拍")
	elif picks.has(slot):
		_feedback("这一拍已经有音")
	else:
		picks[slot] = instrument
		stamped_slot = slot
		stamped_at = time
		notes.append(Vector2i(instrument, PITCHES[stop][slot]))
		if is_finale():
			lanterns = 4 + picks.size()
		elif stop == Venue.TEA:
			tea_demo_seen = true
		_feedback("接上了")
		if picks.size() == beats.count(Voice.OPEN):
			var beat := roundi(sample / Model.BEAT)
			_complete_at = (beat - slot + beats.size()) * Model.BEAT

func tick(dt: float, movement: Vector2) -> void:
	time += dt
	if state == State.STREET:
		_walk(dt, movement)
		if is_walk_venue() and position.x >= street_marker().x:
			_start_phrase(State.WALK_RESPONSE)
	elif state == State.BOW:
		clock += dt
		bow = sin(PI * clampf(clock / BOW_TIME, 0.0, 1.0))
		if clock >= BOW_TIME:
			state = State.WON
	elif is_playing():
		if state == State.WALK_RESPONSE:
			_walk(dt, movement)
		else:
			_arrange(dt)
		clock += dt
		if accepts_notes() and clock >= _complete_at:
			_finish_response()
		while is_playing() and clock >= _next_beat * Model.BEAT:
			_tick_beat()

func _tick_beat() -> void:
	if state == State.COUNT_IN:
		if _next_beat == PICKUP_BEATS:
			_enter_section(State.RESPONSE, PICKUP_BEATS)
		else:
			if _next_beat == 0:
				phrase_started.emit(COUNT_IN_CUE, clock)
			notes.append(Vector2i(Voice.CLAPPER, 0))
			_next_beat += 1
			lanterns = _next_beat
		return
	var beats := chart()
	if _next_beat == beats.size():
		match state:
			State.DEMO:
				_enter_section(State.RESPONSE, beats.size())
				return
			State.OUTRO:
				_enter_section(State.BOW, beats.size())
				return
	var slot := posmod(_next_beat, beats.size())
	if slot == 0:
		var cue := OUTRO_CUE if state == State.OUTRO else int(stop)
		phrase_started.emit(cue, clock - _next_beat * Model.BEAT)
	var voice: int = beats[slot]
	if voice == Voice.OPEN and state == State.DEMO:
		notes.append(Vector2i(Voice.CLAPPER, 0))
	elif voice == Voice.CLAPPER or voice == Voice.DRUM:
		notes.append(Vector2i(voice, 0))
	elif voice == Voice.ECHO:
		notes.append(_alley_echo)
	elif voice == Voice.OPEN and state == State.OUTRO:
		notes.append(Vector2i(picks[slot], PITCHES[stop][slot]))
	if state == State.OUTRO and slot == beats.size() - 1:
		lanterns = 8
	_next_beat += 1

func _enter_section(next_state: State, count: int) -> void:
	state = next_state
	clock -= count * Model.BEAT
	_next_beat = 0

func _finish_response() -> void:
	if is_finale():
		_enter_section(State.OUTRO, roundi(_complete_at / Model.BEAT))
		return
	if stop == Venue.ALLEY:
		_alley_echo = Vector2i(picks[ECHO_SLOT], PITCHES[Venue.ALLEY][ECHO_SLOT])
	var on_the_road := state == State.WALK_RESPONSE
	var previous := stop
	stop = (stop + 1) as Venue
	state = State.STREET
	picks.clear()
	if previous == Venue.INN:
		recruited = true
	if not on_the_road:
		_reset_trail()

func _feedback(line: String) -> void:
	message = line
	message_until = time + 0.85

func _arrange(dt: float) -> void:
	var at := destination()
	var player_mark := at + Vector2(0, 31)
	position = position.move_toward(player_mark, WALK_SPEED * 2.5 * dt)
	direction = Vector2(1, -0.23)
	_move_companion(0, at + Vector2(-54, 12), dt, 1.0)
	if stop >= Venue.INN:
		_move_companion(1, at + Vector2(54, 11), dt, -1.0)

func _walk(dt: float, movement: Vector2) -> void:
	var next := position + movement.limit_length() * WALK_SPEED * dt
	next.x = clampf(next.x, STREET_START, STREET_END)
	var mid := street_y(next.x)
	var forecourt := smoothstep(4650.0, 4820.0, next.x) * (1.0 - smoothstep(5560.0, 5890.0, next.x))
	var square := smoothstep(7100.0, 7350.0, next.x)
	next.y = clampf(next.y, mid - 44.0, mid + 97.0 + 108.0 * forecourt + 80.0 * square)
	next = Gate.slide(position, next, Escort.gate_origin(), Escort.PLAYER_RADIUS)
	moving = next.distance_squared_to(position) > 0.00001
	if movement != Vector2.ZERO:
		direction = movement.normalized()
	position = next
	_idle = 0.0 if moving else _idle + dt
	if _trail[0].distance_to(position) >= 8.0:
		_trail.push_front(position)
		if _trail.size() > 35:
			_trail.pop_back()
	for index in range(2 if recruited else 1):
		var spacing := (index + 1) * (57.0 if _idle < 0.25 else 42.0)
		_move_companion(index, _follow_mark(spacing), dt, signf(direction.x))

func _follow_mark(distance: float) -> Vector2:
	var newer := position
	for older in _trail:
		var gap := newer.distance_to(older)
		if gap >= distance:
			return newer.move_toward(older, distance)
		distance -= gap
		newer = older
	return newer

func _reset_trail() -> void:
	_trail.clear()
	_trail.append(position)
	for index in range(2 if recruited else 1):
		_trail.append(companions[index])

func _move_companion(index: int, mark: Vector2, dt: float, facing: float) -> void:
	var current: Vector2 = companions[index]
	var next := current.move_toward(mark, WALK_SPEED * 1.32 * dt)
	next = Gate.slide(current, next, Escort.gate_origin(), 11.0)
	companion_moving[index] = next.distance_squared_to(current) > 0.00001
	if absf(next.x - current.x) > 0.08:
		faces[index] = signf(next.x - current.x)
	elif not companion_moving[index] and facing != 0.0:
		faces[index] = facing
	companions[index] = next
