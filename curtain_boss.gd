extends RefCounted

const Model = preload("res://stage_model.gd")

enum Phase { REVEAL, AWAIT_CHALLENGE, READY, MASK, UNMASK, SLEEVES, CODA, WON, LOST }
enum Cue { DRUM, CLAPPER, INSTRUMENT, SNAP, HURT, CURTAIN }

const INTRO_TIME := 1.06
const READY_TIME := 2.0 * Model.BEAT
const ROUND_TIME := 8.0 * Model.BEAT
const LOCK_TIME := 2.0 * Model.BEAT
const CONTACT := 5.0 * Model.BEAT
const WHITE_EDGE := CONTACT - Model.WINDOW - 0.20
const FREEZE := 0.064
const RETURN_IMPACT := 0.45
const UNMASK_TIME := 0.79
const CODA_TIME := 8.0 * Model.BEAT
const START := Vector2(650, 415)
const PLAY_AREA := Rect2(67, 152, 826, 349)
const HALF_WIDTH := 62.0
const FLOOR := [Vector2(48, 37), Vector2(912, 37), Vector2(912, 523), Vector2(48, 523)]
const SLEEVE_ORIGINS := [Vector2(363, Model.FIELD.position.y), Vector2(583, Model.FIELD.position.y)]

var phase := Phase.REVEAL
var age := 0.0
var time := 0.0
var position := START
var direction := START.direction_to(SLEEVE_ORIGINS[0])
var moving := false
var stamina := 3
var folds := 0
var remaining_sleeves := 3
var lanterns := 0
var active_side := 0
var target := START
var return_from := START
var return_age := -1.0
var return_instrument := 1
var settled := false
var last_hurt := -INF
var events: Array[Vector2i] = [Vector2i(Cue.CURTAIN, 0)]
var _next_side := 0
var _confirm_after_reveal: bool

func _init(confirm_after_reveal := false) -> void:
	_confirm_after_reveal = confirm_after_reveal

func accept_challenge() -> bool:
	if phase != Phase.AWAIT_CHALLENGE:
		return false
	_enter(Phase.READY)
	return true

func fighting() -> bool:
	return phase in [Phase.MASK, Phase.SLEEVES]

func can_move() -> bool:
	return phase == Phase.READY or fighting()

func bow_weight() -> float:
	return sin(smoothstep(CODA_TIME - 0.47, CODA_TIME, age) * PI) if phase == Phase.CODA else 0.0

func sleeve_left(side: int) -> bool:
	return (remaining_sleeves & (1 << side)) != 0

func sleeve_origin() -> Vector2:
	return SLEEVE_ORIGINS[active_side]

func impact_tip() -> Vector2:
	var gap := minf(88.0, target.distance_to(sleeve_origin()) * 0.66)
	return target.move_toward(sleeve_origin(), gap)

func sleeve_shadow() -> PackedVector2Array:
	var start := sleeve_origin()
	var axis := start.direction_to(target)
	var rim := axis.orthogonal() * HALF_WIDTH
	var end := target + axis * 88.0
	var strip := PackedVector2Array([start + rim, start - rim, end - rim, end + rim])
	var clipped := Geometry2D.intersect_polygons(strip, PackedVector2Array(FLOOR))
	return clipped[0] if not clipped.is_empty() else PackedVector2Array()

func in_shadow() -> bool:
	return Geometry2D.is_point_in_polygon(position, sleeve_shadow())

func can_parry(sample: float) -> bool:
	return fighting() and not settled and absf(sample - CONTACT) <= Model.WINDOW + 0.000001

func press(instrument: int, fraction := 0.0) -> bool:
	if not can_parry(age + fraction) or not in_shadow():
		return false
	settled = true
	return_age = 0.0
	return_from = position
	return_instrument = instrument
	events.append(Vector2i(Cue.INSTRUMENT, instrument))
	return true

func tick(dt: float, movement := Vector2.ZERO) -> void:
	if phase in [Phase.AWAIT_CHALLENGE, Phase.WON, Phase.LOST]:
		return
	time += dt
	var previous := age
	age += dt
	if return_age >= 0.0:
		return_age += dt
	if can_move():
		_move(dt, movement)
	else:
		moving = false
	match phase:
		Phase.REVEAL:
			if age >= INTRO_TIME:
				_enter(Phase.AWAIT_CHALLENGE if _confirm_after_reveal else Phase.READY)
		Phase.READY:
			if age >= READY_TIME:
				_enter(Phase.MASK)
				_begin_sweep()
		Phase.MASK, Phase.SLEEVES:
			_sweep(previous, dt)
		Phase.UNMASK:
			if age >= UNMASK_TIME:
				_enter(Phase.SLEEVES)
				_begin_sweep()
		Phase.CODA:
			_coda(previous)

func _move(dt: float, movement: Vector2) -> void:
	var next := (position + movement.limit_length() * Model.PLAYER_SPEED * dt).clamp(PLAY_AREA.position, PLAY_AREA.end)
	moving = not next.is_equal_approx(position)
	position = next
	direction = position.direction_to(sleeve_origin())

func _sweep(previous: float, dt: float) -> void:
	if previous < LOCK_TIME:
		target = position
	if previous < 3.0 * Model.BEAT and age >= 3.0 * Model.BEAT:
		events.append(Vector2i(Cue.DRUM, 0))
	if previous < CONTACT and age >= CONTACT:
		events.append(Vector2i(Cue.CLAPPER, 0))
	if not settled and age > CONTACT + Model.WINDOW + 0.000001:
		settled = true
		if in_shadow():
			last_hurt = time
			stamina -= 1
			events.append(Vector2i(Cue.HURT, 0))
			if stamina == 0:
				_enter(Phase.LOST)
				return
	if return_age >= RETURN_IMPACT and return_age - dt < RETURN_IMPACT:
		_resolve_parry()
		if not fighting():
			return
	if age >= ROUND_TIME:
		_begin_sweep()

func _resolve_parry() -> void:
	events.append(Vector2i(Cue.SNAP, 0))
	if phase == Phase.MASK:
		folds += 1
		if folds == 3:
			_enter(Phase.UNMASK)
	else:
		remaining_sleeves &= ~(1 << active_side)
		if remaining_sleeves == 0:
			_enter(Phase.CODA)
			_coda(-Model.STEP)

func _coda(previous: float) -> void:
	while lanterns < 8 and age >= lanterns * Model.BEAT:
		var notes := [Vector2i(Cue.DRUM, 0), Vector2i(Cue.CLAPPER, 0),
			Vector2i(Cue.INSTRUMENT, return_instrument), Vector2i(Cue.CLAPPER, 0)]
		events.append(notes[lanterns % notes.size()])
		lanterns += 1
		if lanterns == 8:
			events.append(Vector2i(Cue.DRUM, 0))
			events.append(Vector2i(Cue.INSTRUMENT, return_instrument))
	if previous < CODA_TIME and age >= CODA_TIME:
		_enter(Phase.WON)

func _begin_sweep() -> void:
	age = 0.0
	return_age = -1.0
	settled = false
	if phase == Phase.SLEEVES:
		active_side = _next_side if sleeve_left(_next_side) else 1 - _next_side
		_next_side = 1 - active_side
	target = position
	events.append(Vector2i(Cue.DRUM, 0))

func _enter(next: Phase) -> void:
	phase = next
	age = 0.0
