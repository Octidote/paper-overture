extends Node

# Cue order follows TownRehearsal.Venue, then the lantern count-in and outro.
const PHRASES := [
	preload("res://assets/rehearsal/tea.wav"),
	preload("res://assets/rehearsal/inn.wav"),
	preload("res://assets/rehearsal/alley.wav"),
	preload("res://assets/rehearsal/stone-lamp.wav"),
	preload("res://assets/rehearsal/lantern-stage.wav"),
	preload("res://assets/rehearsal/count-in.wav"),
	preload("res://assets/rehearsal/lantern-outro.wav"),
]
const PERCUSSION := [
	preload("res://assets/rehearsal/clapper.wav"),
	preload("res://assets/rehearsal/drum.wav"),
]
const PITCHES := [60, 62, 65, 67]
const NOTES := [
	[preload("res://assets/rehearsal/pipa-60.wav"), preload("res://assets/rehearsal/pipa-62.wav"),
		preload("res://assets/rehearsal/pipa-65.wav"), preload("res://assets/rehearsal/pipa-67.wav")],
	[preload("res://assets/rehearsal/suona-60.wav"), preload("res://assets/rehearsal/suona-62.wav"),
		preload("res://assets/rehearsal/suona-65.wav"), preload("res://assets/rehearsal/suona-67.wav")],
	[preload("res://assets/rehearsal/bells-60.wav"), preload("res://assets/rehearsal/bells-62.wav"),
		preload("res://assets/rehearsal/bells-65.wav"), preload("res://assets/rehearsal/bells-67.wav")],
]
const Run = preload("res://town_rehearsal.gd")

var _music: Array[AudioStreamPlayer] = []
var _beats: Array[AudioStreamPlayer] = []
var _notes: Array[AudioStreamPlayer] = []

func _ready() -> void:
	_music = _voices(&"Music", 3)
	_beats = _voices(&"Beat", 2)
	_notes = _voices(&"Effects", 6)

func _voices(bus: StringName, count: int) -> Array[AudioStreamPlayer]:
	var voices: Array[AudioStreamPlayer] = []
	for index in range(count):
		var voice := AudioStreamPlayer.new()
		voice.bus = bus
		add_child(voice)
		voices.append(voice)
	return voices

func play_phrase(cue: int, offset: float) -> void:
	_play(_music, PHRASES[cue], maxf(0.0, offset))

func play_note(note: Vector2i) -> void:
	if note.x <= Run.Voice.BELLS:
		var pitch := PITCHES.find(note.y)
		if pitch >= 0:
			_play(_notes, NOTES[note.x][pitch])
	elif note.x <= Run.Voice.DRUM:
		_play(_beats, PERCUSSION[note.x - Run.Voice.CLAPPER])

func _play(voices: Array[AudioStreamPlayer], clip: AudioStream, offset := 0.0) -> void:
	var selected := voices[0]
	for voice in voices:
		if not voice.playing:
			selected = voice
			break
		if voice.get_playback_position() > selected.get_playback_position():
			selected = voice
	selected.stream = clip
	selected.play(offset)

func set_paused(paused: bool) -> void:
	for voice in _music + _beats + _notes:
		voice.stream_paused = paused

func stop() -> void:
	for voice in _music + _beats + _notes:
		voice.stop()
		voice.stream_paused = false
