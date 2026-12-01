extends Node

class Voice:
	const TAKE_COUNT := 3

	var _clips: Array[AudioStream] = []
	var _players: Array[AudioStreamPlayer] = []
	var _takes: Array[int] = []
	var _last_take := -1
	var _next := 0
	var _random: RandomNumberGenerator

	func _init(parent: Node, names: PackedStringArray, level_db: float, random: RandomNumberGenerator) -> void:
		_random = random
		for name in names:
			_clips.append(load("res://assets/" + name + ".wav") as AudioStream)
		for index in range(3):
			var player := AudioStreamPlayer.new()
			player.bus = &"Effects"
			player.volume_db = level_db
			parent.add_child(player)
			_players.append(player)

	func _draw_take() -> int:
		if _takes.is_empty():
			_takes.assign(range(TAKE_COUNT))
			for index in range(TAKE_COUNT - 1, 0, -1):
				var swap := _random.randi_range(0, index)
				var take := _takes[index]
				_takes[index] = _takes[swap]
				_takes[swap] = take
			if _takes[-1] == _last_take:
				var swap := _random.randi_range(0, TAKE_COUNT - 2)
				_takes[-1] = _takes[swap]
				_takes[swap] = _last_take
		_last_take = _takes.pop_back()
		return _last_take

	func play(layer: int, pitch: float) -> void:
		var selected := _next
		for offset in range(_players.size()):
			var index := (_next + offset) % _players.size()
			if not _players[index].playing:
				selected = index
				break
		_next = (selected + 1) % _players.size()
		var player := _players[selected]
		player.stream = _clips[layer * TAKE_COUNT + _draw_take()]
		player.pitch_scale = pitch
		player.play()

	func set_paused(paused: bool) -> void:
		for player in _players:
			player.stream_paused = paused

	func stop() -> void:
		for player in _players:
			player.stop()
			player.stream_paused = false
		_next = 0

var _action: Array[Voice] = []
var _rehearsal: Array[Voice] = []
var _random := RandomNumberGenerator.new()
var _echo := AudioStreamPlayer.new()

func _ready() -> void:
	_random.randomize()
	var action_levels := [-3.0, -6.0, -5.5]
	var rehearsal_levels := [-2.0, -7.0, -6.0]
	var names := ["pipa", "suona", "bells"]
	for index in range(names.size()):
		var name: String = names[index]
		var attacks := PackedStringArray([name, name + "-plain-b", name + "-plain-c"])
		for accent in ["beat", "ensemble"]:
			for take in ["a", "b", "c"]:
				attacks.append("%s-%s-%s" % [name, accent, take])
		_action.append(Voice.new(self, attacks, action_levels[index], _random))
		var rehearsal := "rehearsal-" + name
		_rehearsal.append(Voice.new(self, PackedStringArray([rehearsal, rehearsal + "-b",
			rehearsal + "-c"]), rehearsal_levels[index], _random))
	_echo.stream = load("res://assets/bells-echo.wav") as AudioStream
	_echo.bus = &"Effects"
	_echo.volume_db = -10.0
	add_child(_echo)

func play_action(instrument: int, on_beat: bool, ensemble: bool) -> void:
	var layer := 2 if ensemble else 1 if on_beat else 0
	_action[instrument].play(layer, 1.0)

func play_note(instrument: int, semitones: int) -> void:
	_rehearsal[instrument].play(0, pow(2.0, semitones / 12.0))

func play_bell_echo() -> void:
	_echo.play()

func set_paused(paused: bool) -> void:
	for voice in _action + _rehearsal:
		voice.set_paused(paused)
	_echo.stream_paused = paused

func stop() -> void:
	for voice in _action + _rehearsal:
		voice.stop()
	_echo.stop()
	_echo.stream_paused = false
