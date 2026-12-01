extends AudioStreamPlayer

enum Cue { NONE, TITLE, FOREST, ENDLESS, BOSS }

const TRACKS := {
	Cue.TITLE: preload("res://assets/music/open-the-chest-loop.ogg"),
	Cue.FOREST: preload("res://assets/music/pine-trail-loop.ogg"),
	Cue.ENDLESS: preload("res://assets/music/ink-roaming-loop.ogg"),
	Cue.BOSS: preload("res://assets/music/faceless-performer-loop.ogg"),
}
const FADE_OUT := 0.25
const FADE_IN := 0.35

var cue := Cue.NONE
var _requested := Cue.NONE
var _suspended := false
var _fade := 0.0

func _ready() -> void:
	bus = &"Music"
	for track: AudioStreamOggVorbis in TRACKS.values():
		track.loop = true
		track.loop_offset = 0.0

func route(next: Cue, suspended: bool) -> void:
	_requested = next
	if _suspended != suspended:
		_suspended = suspended
		stream_paused = suspended
	if suspended and cue != Cue.NONE and cue != next:
		_clear_track()

func restart_if_playing(track: Cue) -> void:
	if cue == track:
		_clear_track()

func advance(delta: float) -> void:
	if _suspended:
		return
	if cue != _requested:
		if cue != Cue.NONE:
			_fade = move_toward(_fade, 0.0, delta / FADE_OUT)
			_apply_gain()
			if _fade > 0.0:
				return
			_clear_track()
		if _requested != Cue.NONE:
			cue = _requested
			stream = TRACKS[cue]
			_apply_gain()
			play()
			return
	if cue != Cue.NONE and _fade < 1.0:
		_fade = move_toward(_fade, 1.0, delta / FADE_IN)
		_apply_gain()

func _apply_gain() -> void:
	var base_db := -4.0 if cue == Cue.TITLE else -7.0
	volume_db = base_db + linear_to_db(maxf(0.0001, _fade))

func _clear_track() -> void:
	stop()
	stream = null
	cue = Cue.NONE
	_fade = 0.0
