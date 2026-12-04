extends SceneTree

const Scene = preload("res://stage.tscn")
const Stage = preload("res://stage.gd")
const Intro = preload("res://startup_intro.gd")
const Music = preload("res://soundtrack.gd")

var failures := 0
var capture_dir := ""

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
	call_deferred("_verify")

func _verify() -> void:
	var stage := _enter()
	await process_frame
	_check(stage._startup_intro.visible and stage.cover_copy.modulate.a == 0.0
		and not stage.title_backdrop.track_pointer, "A main scene starts behind the curtain")
	_check(stage._soundtrack_cue() == Music.Cue.NONE, "The opening keeps the title track at rest")
	_tick(stage, 2)
	await _frame("closed")
	_tick(stage, 1)
	_check(stage._startup_clapper.playing, "The drum board sounds as the curtain starts moving")
	stage._lose_focus()
	var stopped := stage._startup_intro.elapsed
	_tick(stage, 3)
	_check(stage._startup_intro.elapsed == stopped and stage._startup_clapper.stream_paused,
		"Focus loss holds both the curtain and the sound")
	stage._gain_focus()
	_tick(stage, 3)
	_check(stage._startup_intro.elapsed > stopped and not stage._startup_clapper.stream_paused, "Focus resumes the opening")
	await _frame("opening")
	_tick(stage, 7)
	_check(stage._startup_intro.visible and stage.cover_copy.modulate.a > 0.0, "The wordmark fades in before input unlocks")
	_tick(stage, 4)
	_check(not stage._startup_intro.visible and stage.cover_copy.modulate.a == 1.0
		and stage.title_backdrop.track_pointer and stage._title_story_button.has_focus(), "The title is ready after the final frame")
	_check(stage.soundtrack.cue == Music.Cue.TITLE, "The menu soundtrack begins after the reveal")
	await _frame("menu")
	stage._return_menu()
	await process_frame
	_check(not stage._startup_intro.visible, "Returning to the menu does not repeat the opening")
	_free_stage(stage)
	stage = _enter()
	await process_frame
	_check(not stage._startup_intro.visible, "Replacing the main scene in the same process does not play it twice")
	_free_stage(stage)

	Stage._startup_played = false
	stage = _enter(true)
	await process_frame
	_tick(stage, 12)
	_check(stage._startup_intro.visible and not stage._startup_clapper.playing, "The startup respects mute")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(not stage._startup_intro.visible and stage._title_story_button.has_focus(), "Escape skips during the title fade")
	_free_stage(stage)

	Stage._startup_played = false
	stage = _enter()
	await process_frame
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, true, true)
	_key(KEY_ENTER, false)
	_check(not stage._startup_intro.visible and not stage.showing_chapters, "Enter skip consumes press, repeat and release")
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	_check(stage.showing_chapters, "The next keypress opens story normally")
	_free_stage(stage)

	Stage._startup_played = false
	stage = _enter()
	await process_frame
	var button := stage._title_story_button
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	_click(point)
	_check(not stage._startup_intro.visible and not stage.showing_chapters, "A skip click over a hidden button confirms only the skip")
	_click(point)
	_check(stage.showing_chapters, "Clicking after the release confirms the menu button")
	_free_stage(stage)
	await create_timer(0.12).timeout
	if failures == 0:
		print("PASS startup intro: once per launch, timed sound, focus, mute, skip and menu input")
	quit(1 if failures else 0)

func _enter(muted := false) -> Stage:
	var stage := Scene.instantiate() as Stage
	stage.settings_path = ""
	stage.progress_path = ""
	stage.endless_record_path = ""
	stage.muted = muted
	root.add_child(stage)
	current_scene = stage
	stage.set_process(false)
	root.focus_exited.disconnect(stage._lose_focus)
	root.focus_entered.disconnect(stage._gain_focus)
	return stage

func _free_stage(stage: Stage) -> void:
	current_scene = null
	stage.free()

func _tick(stage: Stage, frames: int) -> void:
	for index in range(frames):
		stage._process(0.10)

func _key(code: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	root.push_input(event, true)

func _click(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		root.push_input(event, true)

func _frame(name: String) -> void:
	if capture_dir.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	_check(shot.save_jpg(capture_dir.path_join("startup-%s.jpg" % name), 0.95) == OK, "Capture the startup frame")

func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)
