extends SceneTree

const Model = preload("res://stage_model.gd")
const Run = preload("res://endless_run.gd")
const Song = preload("res://custom_song.gd")
const Scene = preload("res://stage.tscn")
const SAMPLE_RATE := 16000
var failures := 0
var capture_dir := ""

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
	call_deferred("_verify")

func _verify() -> void:
	var path := "user://自选节拍-%d.wav" % OS.get_process_id()
	var silent := "user://silent-%d.wav" % OS.get_process_id()
	_fixture(path, 96.0, 0.23)
	_fixture(silent, 0.0, 0.0)
	var absolute := ProjectSettings.globalize_path(path)
	var result := Song.analyse(absolute)
	var track := result.get("track") as Song.Track
	if track == null:
		push_error("The local WAV did not load: %s" % result)
		quit(1)
		return
	print("WAV beat analysis: ", track.bpm, " BPM, first beat ", track.beats[0], " seconds, ", track.beats.size(), " beats")
	_check(track.automatic and absf(track.bpm - 96.0) < 1.0 and absf(track.beats[0] - 0.23) < 0.065,
		"Local audio yields its own tempo and phase")
	var quiet := Song.analyse(ProjectSettings.globalize_path(silent)).get("track") as Song.Track
	_check(quiet != null and not quiet.automatic, "A silent recording offers manual timing")
	_check(Song.analyse(absolute + ".missing").has("error"), "Unreadable music reports an error")
	_check(is_equal_approx(track.beat_at(track.beats.size()), track.duration + track.beats[0]),
		"A looping song keeps globally increasing beat numbers")
	for path_override in OS.get_cmdline_user_args():
		if path_override.begins_with("--audio="):
			var encoded := Song.analyse(path_override.trim_prefix("--audio=")).get("track") as Song.Track
			_check(encoded != null and encoded.automatic and absf(encoded.bpm - 96.0) < 1.0,
				"Compressed audio also yields the source tempo")
	_clocked_gameplay(track)
	await _stage_flow(absolute, ProjectSettings.globalize_path(silent))
	DirAccess.remove_absolute(absolute)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(silent))
	if failures == 0:
		print("PASS custom songs: detection, manual timing, audition, pause, audio clock, bell echo, retry and normal endless")
	quit(0 if failures == 0 else 1)

func _fixture(path: String, bpm: float, offset: float) -> void:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	var data := PackedByteArray()
	data.resize(SAMPLE_RATE * 12 * 2)
	if bpm > 0.0:
		var period := 60.0 / bpm
		for index in range(data.size() / 2):
			var at := float(index) / SAMPLE_RATE
			if at < offset:
				continue
			var envelope := fposmod(at - offset, period)
			if envelope < 0.08:
				var pulse := sin(envelope * TAU * 135.0) * exp(-envelope * 75.0)
				data.encode_s16(index * 2, roundi(pulse * 24000.0))
	wav.data = data
	_check(wav.save_to_wav(path) == OK, "Write generated local test audio")

func _clocked_gameplay(track: Song.Track) -> void:
	var run := Run.new(2)
	run.custom_song = track
	run.begin(false)
	run.branches[2] = 0
	run.ranks[2] = 2
	var last := track.beats.size() - 1
	run.song_time = track.beat_at(last) + 0.04
	var shot := run.cast(Vector2.RIGHT)
	_check(shot != null and shot.on_beat and run.bell_mark != null, "A strike keys to the music rather than survival time")
	if run.bell_mark == null:
		return
	_check(is_equal_approx(run.bell_mark.beat_at, track.beat_at(last + 1)), "A bell echo targets the first beat of the next loop")
	run.song_time = track.beat_at(last + 1)
	run.tick(Model.STEP)
	_check(run.bell_mark != null and run.bell_mark.remaining == 1 and is_equal_approx(run.bell_mark.beat_at, track.beat_at(last + 2)),
		"The second echo uses the next song beat")
	run.song_time = track.beat_at(last + 2)
	run.tick(Model.STEP)
	_check(run.bell_mark == null, "Both scheduled echoes finish")
	run.time += 2.0
	run.song_time += 0.18
	shot = run.cast(Vector2.RIGHT)
	_check(shot != null and not shot.on_beat, "An off-beat cast remains a normal attack")

func _stage_flow(path: String, silent: String) -> void:
	var stage = Scene.instantiate()
	stage.settings_path = ""
	stage.progress_path = ""
	stage.endless_record_path = ""
	root.add_child(stage)
	stage.set_process(false)
	root.focus_entered.disconnect(stage._gain_focus)
	root.focus_exited.disconnect(stage._lose_focus)
	stage._open_custom_setup()
	await process_frame
	var initial := root.gui_get_focus_owner() as Button
	_check(initial != null and initial.text == "选择音乐", "The song picker focuses the first available action")
	_tab()
	var back := root.gui_get_focus_owner() as Button
	_check(back != null and back.text == "返回主菜单", "Tab skips unavailable calibration controls without a track")
	await _frame("song-empty")
	stage._start_song_analysis(silent)
	await _finish_import(stage)
	_check(stage._custom_selection != null and not stage._custom_ready, "Low confidence requires a manual beat")
	stage._custom_bpm.get_line_edit().text = "90"
	stage._custom_offset.get_line_edit().text = "120"
	stage._apply_custom_beat()
	_check(stage._custom_ready and is_equal_approx(stage._custom_selection.beat_at(0), 0.12),
		"Manual tempo and first-beat offset are applied together")
	stage._start_song_analysis(path)
	await _finish_import(stage)
	_check(stage._custom_ready and stage._custom_selection.automatic, "Import replaces the previous track with its detected beat")
	stage._custom_preview.grab_focus()
	_tab()
	_check(root.gui_get_focus_owner() == stage._custom_bpm.get_line_edit(), "Tab from audition reaches BPM")
	_tab()
	_check(root.gui_get_focus_owner() == stage._custom_offset.get_line_edit(), "Tab from BPM reaches first-beat offset")
	stage._custom_preview.grab_focus()
	stage._preview_song()
	_check(stage.custom_music.track == stage._custom_selection and stage.custom_music.playing, "The selected song can be auditioned")
	if not capture_dir.is_empty():
		await create_timer(stage._custom_selection.beats[0] + 0.03).timeout
		stage._process(0.0)
	await _frame("song-setup")
	stage._confirm_custom_song()
	_check(stage._choosing_starter and not stage.custom_music.playing, "Choosing an instrument stops the audition")
	stage._leave_endless_picker()
	_check(stage._custom_selecting and stage._custom_ready, "Backing out of the picker keeps the selected track")
	stage._confirm_custom_song()
	stage._new_round(1)
	var run: Run = stage.endless
	_check(run.custom_song != null and absf(run.prepare_time() - 2.5) < 0.05, "Four count-in beats use the song tempo")
	for index in range(31):
		stage._process(0.10)
	_check(run.state == Model.State.FIGHT and stage.custom_music.playing and not stage.drum.playing,
		"The track starts in combat without the fixed drum loop")
	await create_timer(0.32).timeout
	stage._process(0.0)
	var before := run.song_time
	_check(before > 0.04 and is_equal_approx(stage.meter_time, before), "The on-screen ruler reads the audible clock")
	await _frame("song-fight")
	stage._lose_focus()
	await create_timer(0.12).timeout
	stage._process(0.0)
	_check(stage.paused and stage.custom_music.stream_paused and run.song_time == before, "Focus loss freezes playback and timing")
	stage._gain_focus()
	stage._pause()
	await create_timer(0.18).timeout
	stage._process(0.0)
	_check(run.song_time > before, "Accessing the fight again resumes the song clock")
	stage._toggle_sound()
	_check(stage.custom_music.playing and not stage.custom_music.stream_paused, "Muting leaves the musical clock running")
	run.experience = run.needed()
	run.state = Model.State.CHOOSE
	stage._arena_state_changed()
	stage._process(0.0)
	_check(stage.custom_music.stream_paused, "An upgrade pauses the selected song")
	stage._select_upgrade(0)
	stage._process(0.0)
	_check(run.state == Model.State.FIGHT and not stage.custom_music.stream_paused, "Choosing an upgrade resumes the selected song")
	stage.custom_music.seek(run.custom_song.duration - 0.42)
	await create_timer(0.14).timeout
	stage._process(0.0)
	_check(run.song_time > run.custom_song.duration - 1.0, "The clock reaches the end of the selected song")
	await create_timer(0.48).timeout
	stage._process(0.0)
	_check(run.song_time > run.custom_song.duration and stage.custom_music.playing, "Looping does not send the clock back to the first beat")
	run.survival = 99.0
	run.state = Model.State.LOST
	stage._arena_state_changed()
	stage._process(0.0)
	_check(stage.best_survival == 0 and not stage.custom_music.playing, "Custom results do not enter the regular leaderboard")
	stage._retry_result()
	_check(stage._pending_song == run.custom_song and stage._choosing_starter, "Retry retains the song")
	stage._open_endless_picker()
	stage._new_round(1)
	_check(stage.endless.custom_song == null and stage.endless.beat_duration() == Model.BEAT,
		"Regular endless keeps its existing rhythm and music")
	stage.free()
	await create_timer(0.12).timeout

func _finish_import(stage) -> void:
	while stage._custom_analysis != null:
		stage._poll_custom_analysis()
		await create_timer(0.015).timeout

func _tab() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_TAB
		event.physical_keycode = KEY_TAB
		event.pressed = pressed
		root.push_input(event, true)

func _frame(label: String) -> void:
	if capture_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_jpg(capture_dir.path_join("custom-%s.jpg" % label), 0.93) == OK, "Capture the custom mode")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
