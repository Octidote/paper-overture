extends Node

enum Hit { NONE, ECHO, PAPER, BEAT, ENSEMBLE }

const PAPER = preload("res://assets/paper-hit.wav")
const BEAT = preload("res://assets/paper-beat.wav")
const WOOD = preload("res://assets/wood-chain.wav")
const DROP = preload("res://assets/chest-drop.wav")

var _contact := AudioStreamPlayer.new()
var _chain := AudioStreamPlayer.new()
var _drop := AudioStreamPlayer.new()
var _clock := 0.0
var _last_hit := -1.0
var _last_rank := Hit.NONE
var _last_force := 0.0
var _last_chain := -1.0
var _last_chain_count := 0
var _last_drop := -1.0
var _last_drop_weight := 0.0

func _ready() -> void:
	_chain.stream = WOOD
	_chain.volume_db = -6.0
	_drop.stream = DROP
	for voice in [_contact, _chain, _drop]:
		voice.bus = &"Effects"
		add_child(voice)

func stop() -> void:
	for voice in [_contact, _chain, _drop]:
		voice.stop()
	_last_hit = -1.0
	_last_rank = Hit.NONE
	_last_force = 0.0
	_last_chain = -1.0
	_last_chain_count = 0
	_last_drop = -1.0
	_last_drop_weight = 0.0

func play_frame(events: Array[Dictionary], landing: float, delta: float) -> void:
	_clock += delta
	var rank := Hit.NONE
	var force := 0.0
	var chain_count := 0
	for event in events:
		if event.kind == "hit" and event.direct:
			var priority := _priority(event)
			if priority > rank or (priority == rank and event.force > force):
				rank = priority
				force = event.force
		elif event.kind == "chain":
			chain_count = maxi(chain_count, event.count)
	var stronger := rank > _last_rank or (rank == _last_rank and force > _last_force * 1.12)
	if rank != Hit.NONE and (_clock >= _last_hit + 0.055 or stronger):
		_play_hit(rank, force)
		_last_rank = rank
		_last_force = force
		_last_hit = _clock
	if chain_count > 0 and (_clock >= _last_chain + 0.058 or chain_count > _last_chain_count):
		_chain.pitch_scale = 0.94 + 0.12 * mini(chain_count - 1, 5)
		_chain.play()
		_last_chain = _clock
		_last_chain_count = chain_count
	if landing > 0.0 and (_clock >= _last_drop + 0.064 or landing > _last_drop_weight):
		_drop.volume_db = lerpf(-11.0, -4.0, landing)
		_drop.pitch_scale = lerpf(1.15, 0.88, landing)
		_drop.play()
		_last_drop = _clock
		_last_drop_weight = landing

func _priority(hit: Dictionary) -> Hit:
	if hit.first_ensemble:
		return Hit.ENSEMBLE
	if hit.echo:
		return Hit.ECHO
	return Hit.BEAT if hit.on_beat and not hit.ensemble else Hit.PAPER

func _play_hit(rank: Hit, force: float) -> void:
	_contact.stop()
	_contact.stream = BEAT if rank >= Hit.BEAT else PAPER
	_contact.volume_db = lerpf(-9.0, -4.0, clampf(force / 1100.0, 0.0, 1.0))
	_contact.pitch_scale = 1.0
	if rank == Hit.ENSEMBLE:
		_contact.volume_db += 2.5
		_contact.pitch_scale = 0.85
	elif rank == Hit.ECHO:
		_contact.volume_db -= 6.0
		_contact.pitch_scale = 1.13
	_contact.play()
