extends AudioStreamPlayer

const CustomSong = preload("res://custom_song.gd")

var track: CustomSong.Track
var _raw_time := 0.0
var _loop_start := 0.0
var _audible := 0.0
var _latency := 0.0

func _ready() -> void:
	bus = &"Music"
	volume_db = -6.0

func start_track(next_track: CustomSong.Track) -> void:
	clear_track()
	track = next_track
	stream = track.stream
	_latency = AudioServer.get_output_latency()
	play()

func clear_track() -> void:
	stop()
	stream_paused = false
	stream = null
	track = null
	_raw_time = 0.0
	_loop_start = 0.0
	_audible = 0.0

func audible_time() -> float:
	if track == null or stream_paused or not playing:
		return _audible
	var raw := get_playback_position()
	if raw < _raw_time - track.duration * 0.5:
		_loop_start += track.duration
	_raw_time = raw
	_audible = maxf(_audible, _loop_start + raw + AudioServer.get_time_since_last_mix() - _latency)
	return _audible
