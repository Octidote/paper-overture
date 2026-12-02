extends SceneTree

const SCENE = preload("res://stage.tscn")
const Soundtrack = preload("res://soundtrack.gd")
const Model = preload("res://stage_model.gd")
const Boss = preload("res://curtain_boss.gd")
const Settings = preload("res://player_settings.gd")

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var stage = SCENE.instantiate()
	stage.settings_path = ""
	stage.progress_path = ""
	stage.endless_record_path = ""
	root.add_child(stage)
	stage.set_process(false)
	var music: AudioStreamPlayer = stage.soundtrack
	_step(stage)
	_check_track(stage, Soundtrack.Cue.TITLE, 33.0, -4.0)
	await _check_loop(music)
	stage._toggle_settings()
	_step(stage)
	_check(stage.soundtrack.cue == Soundtrack.Cue.TITLE, "Settings continues title music")
	stage._toggle_settings()
	stage._open_endless_picker()
	_step(stage)
	_check(stage.soundtrack.cue == Soundtrack.Cue.TITLE, "Endless picker continues title music")
	stage._new_round(1)
	stage._sync_soundtrack()
	stage.soundtrack.advance(0.10)
	_check(stage.soundtrack.cue == Soundtrack.Cue.TITLE and music.volume_db < -4, "Old track fades out before new track starts")
	_step(stage)
	_check_track(stage, Soundtrack.Cue.ENDLESS, 33.72, -7.0)
	_check(stage.drum.stream.resource_path.ends_with("/arena-beat.wav") and stage.drum.bus == &"Beat", "Endless uses a separate drum cue")
	await _check_loop(music)
	music.seek(6.0)
	await create_timer(0.08).timeout
	stage.endless.state = Model.State.CHOOSE
	_step(stage)
	await create_timer(0.08).timeout
	var before_upgrade := music.get_playback_position()
	await create_timer(0.12).timeout
	_check(music.stream_paused and is_equal_approx(music.get_playback_position(), before_upgrade), "An upgrade freezes the endless track")
	stage.endless.state = Model.State.FIGHT
	_step(stage)
	await create_timer(0.08).timeout
	_check(music.playing and not music.stream_paused and absf(music.get_playback_position() - 6.0) < 0.8, "Endless resumes the same position")
	stage._toggle_sound()
	_check(music.stream_paused and AudioServer.is_bus_mute(0), "Global mute freezes the stream")
	stage._toggle_sound()
	_check(not music.stream_paused and not AudioServer.is_bus_mute(0), "Unmute resumes the stream")
	stage._lose_focus()
	_check(stage.paused and music.stream_paused, "Window blur pauses gameplay and music")
	stage._gain_focus()
	_check(stage.paused and music.stream_paused, "Refocusing leaves the game paused")
	stage._pause()
	_check(not music.stream_paused and stage.soundtrack.cue == Soundtrack.Cue.ENDLESS, "Resuming restores the same music")
	stage._return_menu()
	stage._start_story_battle()
	_step(stage)
	_check(not music.playing and stage.drum.stream.resource_path.ends_with("/backing.wav"), "Chapter one retains its original beat")
	stage.model.state = Model.State.WON
	stage.starting_view = Model.State.WON
	stage._next_chapter()
	_step(stage)
	_check(not music.playing, "The handoff uses just the chapter cues")
	stage._finish_chapter()
	_step(stage)
	_check_track(stage, Soundtrack.Cue.FOREST, 34.68, -7.0)
	await _check_loop(music)
	music.seek(6.0)
	await create_timer(0.14).timeout
	_check(music.get_playback_position() > 5.0, "Escort playback is past the opening before retry")
	stage._start_escort(true)
	_step(stage)
	await create_timer(0.14).timeout
	_check(stage.model.escort.checkpoint and music.get_playback_position() < 1.0, "Bridge retry restarts the forest track")
	stage._start_rehearsal()
	_step(stage)
	_check(not music.playing and not stage.drum.playing, "Chapter three owns its performance audio")
	_check_instrument_voices(stage)
	stage._start_boss(true)
	_check(not stage.rehearsal_audio._notes[0].playing and not stage.rehearsal_audio._music[0].playing,
		"Leaving the rehearsal stops its accompaniment and instrument tails")
	_step(stage)
	_check(not music.playing, "Reveal starts without battle music")
	stage.boss.tick(Boss.INTRO_TIME + 0.01, Vector2.ZERO)
	_step(stage)
	_check(stage.boss.phase == Boss.Phase.AWAIT_CHALLENGE and not music.playing, "Boss waits for confirmation")
	stage._accept_boss_challenge()
	_step(stage)
	_check(stage._boss_guide_page == 0 and not music.playing and not stage.boss_drum.playing,
		"The illustrated guide has no battle soundtrack or count-in")
	stage._finish_boss_guide()
	_step(stage)
	_check_track(stage, Soundtrack.Cue.BOSS, 36.26, -7.0)
	_check(stage.boss_clapper.bus == &"Beat" and stage.boss_drum.bus == &"Beat" and stage.boss_snap.bus == &"Effects",
		"Boss timing cues and the parry effect have independent buses")
	await _check_loop(music)
	_check_boss_foley(stage)
	stage._begin_boss_finale()
	_step(stage)
	_check(not music.playing, "Finale owns its soundtrack")
	stage._return_menu()
	_step(stage)
	_check_track(stage, Soundtrack.Cue.TITLE, 33.0, -4.0)
	stage._toggle_sound()
	stage._start_escort(false)
	_step(stage)
	_check(stage.soundtrack.cue == Soundtrack.Cue.NONE, "A muted scene change clears the old track")
	stage._toggle_sound()
	_step(stage)
	_check_track(stage, Soundtrack.Cue.FOREST, 34.68, -7.0)
	var old := ConfigFile.new()
	old.set_value("audio", "music", 35)
	old.set_value("audio", "effects", 75)
	var settings := Settings.new()
	settings.load_from(old)
	_check(settings.volumes == [100, 35, 75, 35], "Old settings preserve the former rhythm level")
	if failures == 0:
		print("PASS soundtrack flow, Vorbis playback loops, and independent mix")
	await create_timer(0.08).timeout
	stage._stop_audio()
	music.stop()
	await create_timer(0.18).timeout
	stage.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _check_boss_foley(stage: Node) -> void:
	var cues := [stage.boss_land, stage.boss_step, stage.boss_sweep, stage.boss_paper]
	for player in cues:
		_check(player.stream != null and player.bus == &"Effects", "Boss attack and step cues use the effects bus")
	stage.boss.events.append(Vector2i(Boss.Cue.LAND, 0))
	stage.boss.events.append(Vector2i(Boss.Cue.FOOTSTEP, 1))
	stage.boss.events.append(Vector2i(Boss.Cue.CLAPPER, Boss.Attack.SWEEP))
	stage._play_boss_events()
	_check(stage.boss_land.playing and stage.boss_step.playing and stage.boss_sweep.playing
		and stage.boss_clapper.playing and not stage.boss_paper.playing, "Landing, steps and the sweep use distinct cues")
	stage.boss.events.append(Vector2i(Boss.Cue.CLAPPER, Boss.Attack.PAPER))
	stage._play_boss_events()
	_check(stage.boss_paper.playing, "The paper throw layers a crisp cue on the clapper beat")
	stage._lose_focus()
	for player in cues:
		_check(player.stream_paused, "All the Boss effects pause on focus loss")
	stage._gain_focus()
	stage._pause()
	stage._toggle_sound()
	for player in cues:
		_check(not player.playing, "All the Boss effects stop when muted")
	stage.boss.events.append(Vector2i(Boss.Cue.CLAPPER, Boss.Attack.PAPER))
	stage._play_boss_events()
	_check(not stage.boss_paper.playing, "A muted throw starts no playback")
	stage._toggle_sound()

func _check_instrument_voices(stage: Node) -> void:
	var instruments = stage.instrument_audio
	instruments._random.seed = 231208
	for index in range(3):
		var action = instruments._action[index]
		instruments.play_action(index, false, false)
		instruments.play_action(index, false, false)
		_check(action._players[0].playing and action._players[1].playing
			and action._players[0].stream != action._players[1].stream, "Repeated attacks alternate without cutting tails")
		instruments.play_action(index, true, false)
		_check(action._players[2].stream.resource_path.contains("-beat-"), "Timed attacks select the accent")
		instruments.play_action(index, true, true)
		_check(action._players[0].stream.resource_path.contains("-ensemble-"), "Ensemble accents stay within the voice limit")
		_check_take_cycles(action, 4)
	var band = stage.rehearsal_audio
	var run = stage.rehearsal
	run.position = run.destination()
	_check(run.interact(), "The first venue starts the phrase clock")
	run.tick(Model.BEAT, Vector2.ZERO)
	stage._play_rehearsal_notes(0.0)
	_check(band._music[0].playing and band._music[0].bus == &"Music"
		and band._music[0].stream.resource_path.ends_with("/tea.wav"),
		"The first chart beat starts the tea house backing on the music bus")
	_check(band._beats[0].playing and band._beats[0].bus == &"Beat", "The clapper uses the separate beat bus")
	band.play_note(Vector2i(0, 62))
	band.play_note(Vector2i(1, 67))
	band.play_note(Vector2i(2, 65))
	var note = band._notes[0]
	_check(note.playing and note.bus == &"Effects" and is_equal_approx(note.pitch_scale, 1.0)
		and note.stream.resource_path.ends_with("/pipa-62.wav")
		and band._notes[1].stream.resource_path.ends_with("/suona-67.wav")
		and band._notes[2].stream.resource_path.ends_with("/bells-65.wav"),
		"Each pitch loads its own sample and overlapping notes keep their tails")
	band.play_phrase(0, 0.0)
	_check(band._music[0].playing and band._music[1].playing,
		"The next cycle can start over the previous backing tail")
	stage._pause()
	_check(note.stream_paused and band._music[0].stream_paused and band._beats[0].stream_paused,
		"Pausing freezes all three rehearsal stems")
	stage._pause()
	_check(not note.stream_paused and not band._music[0].stream_paused, "Resuming releases the same stems")
	stage._lose_focus()
	_check(stage.paused and note.stream_paused and band._music[0].stream_paused, "Losing focus pauses the phrase")
	stage._gain_focus()
	stage._pause()
	stage._toggle_sound()
	_check(AudioServer.is_bus_mute(0) and band._music[0].playing and not instruments._action[0]._players[0].playing,
		"Mute silences the active phrase without resetting its position")
	stage._toggle_sound()
	_check(not AudioServer.is_bus_mute(0) and band._music[0].playing,
		"Unmuting keeps the same active accompaniment")
	var bells = instruments._action[2]
	var previous: int = bells._last_take
	instruments.play_bell_echo()
	_check(bells._last_take == previous and instruments._echo.playing and is_equal_approx(instruments._echo.volume_db, -10.0),
		"The softer bell echo plays independently of the next attack draw")

func _check_take_cycles(voice, previous_draws: int) -> void:
	var previous: int = voice._last_take
	var take_count: int = voice.TAKE_COUNT
	for index in range(posmod(-previous_draws, take_count)):
		var take: int = voice._draw_take()
		_check(take != previous, "The current bag does not repeat its previous take")
		previous = take
	var orders: Dictionary = {}
	for cycle in range(8):
		var takes: Array[int] = []
		for index in range(take_count):
			var take: int = voice._draw_take()
			_check(take != previous and take not in takes, "Each bag uses all three phrases without repeats at a boundary")
			takes.append(take)
			previous = take
		orders[str(takes)] = true
	_check(orders.size() >= 3, "Subsequent bags shuffle rather than repeat a fixed order")

func _step(stage: Node) -> void:
	stage._sync_soundtrack()
	stage.soundtrack.advance(0.30)
	stage.soundtrack.advance(0.35)

func _check_track(stage: Node, cue: int, seconds: float, gain: float) -> void:
	var music: AudioStreamPlayer = stage.soundtrack
	var track := music.stream as AudioStreamOggVorbis
	_check(stage.soundtrack.cue == cue and music.playing and track != null and track.loop
		and absf(track.get_length() - seconds) < 0.1 and is_equal_approx(music.volume_db, gain), "Expected looping track and playback gain for cue %d" % cue)

func _check_loop(music: AudioStreamPlayer) -> void:
	if music.stream == null:
		return
	await create_timer(0.05).timeout
	music.seek(music.stream.get_length() - 0.08)
	await create_timer(0.25).timeout
	_check(music.playing and music.get_playback_position() < 1.0, "Vorbis stream loops across its endpoint")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
