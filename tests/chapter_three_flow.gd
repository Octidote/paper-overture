extends SceneTree

const Scene = preload("res://stage.tscn")
const Stage = preload("res://stage.gd")
const Run = preload("res://town_rehearsal.gd")
const Model = preload("res://stage_model.gd")

var stage: Stage
var run: Run
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()
var sound := "--sound" in OS.get_cmdline_user_args()

func _initialize() -> void:
	call_deferred("_check_chapter")

func _check_chapter() -> void:
	stage = Scene.instantiate() as Stage
	stage.settings_path = ""
	stage.progress_path = "user://rehearsal-qa-%d.cfg" % OS.get_process_id()
	var history := ConfigFile.new()
	history.set_value("story", "cleared_chapters", [1, 2])
	_check(history.save(stage.progress_path) == OK, "Write the prior version's chapter history")
	root.add_child(stage)
	root.focus_exited.disconnect(stage._lose_focus)
	root.focus_entered.disconnect(stage._gain_focus)
	stage.set_process(false)
	if not sound:
		stage._toggle_sound()
	await process_frame
	_key(KEY_ENTER)
	await process_frame
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_check(stage._chapter_pick == 2 and stage._chapter_cards[2].has_focus(), "Keyboard can select chapter three")
	_check(stage._chapter_cleared == [1, 2], "The original chapters retain their clear flags")
	await _frame("select")
	_key(KEY_ENTER)
	run = stage.rehearsal
	if run == null:
		_check(false, "The chapter card must enter the town directly")
		quit(1)
		return
	_check(run.position == Run.START and run.stop == 0 and not run.recruited and stage.model.monsters.is_empty(), "The player starts inside the gate with the traveler")
	_click_at(Vector2(610, 380))
	_key(KEY_ENTER)
	_check(run.state == Run.State.STREET, "Neither mouse nor keyboard can start from outside the venue")
	await _frame("starting-street")
	stage.preferences.keys[4] = KEY_J
	stage.preferences.keys[5] = KEY_F
	var mixed := await _play_arrangement([0, 1, 2], true)
	_check(stage.model.state == Model.State.WON and stage._chapter_cleared == [1, 2, 3], "The completed performance saves chapter three")
	var restored := ConfigFile.new()
	_check(restored.load(stage.progress_path) == OK and restored.get_value("story", "cleared_chapters") == [1, 2, 3], "Persist the new completion with the old ones")
	await _frame("result")
	_click(_find_button(stage.cover_copy, "重玩第三关"))
	run = stage.rehearsal
	_check(not run.recruited and run.lanterns == 0 and run.picks.is_empty(), "Replay resets the gathering and arrangement")
	var pipa := await _play_arrangement([0, 0, 0], false)
	_check(mixed != pipa and mixed.size() == 14 and pipa.size() == 14, "Both performances work and sound different")
	_click(_find_button(stage.cover_copy, "返回主菜单"))
	_check(stage.rehearsal == null and stage.arena.rehearsal == null and stage.model.state == Model.State.READY, "Result returns to the normal title")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(stage.progress_path))
	if failures == 0:
		print("PASS chapter three: centered score, clicks inside and outside, isolated controls, two arrangements, pause and finale. Driver: ", AudioServer.get_driver_name())
	quit(1 if failures else 0)

func _play_arrangement(voices: Array[int], check_inputs: bool) -> Array[Vector2i]:
	_walk_to(Run.VENUES[0])
	if check_inputs:
		_check(stage.lesson_instruction.text == "左键开始演奏", "The venue explains direct left-click interaction")
		var muted_before := stage.muted
		_click(stage.sound_button)
		_check(run.state == Run.State.STREET and stage.muted != muted_before, "The sound control does not start the phrase")
		_click(stage.sound_button)
		_click(_find_button(stage.hud, "暂停"))
		_click_at(Vector2(227, 340))
		_check(run.state == Run.State.STREET and stage.paused, "Pause consumes clicks rather than starting the venue")
		_click(_find_button(stage.cover_copy, "继续"))
		_click(stage.lesson_sign)
		var start_clock := run.clock
		_click(stage.rehearsal_panel)
		_check(run.state == Run.State.DEMO and run.clock == start_clock and run.picks.is_empty(), "Left-click starts the demo once without filling a note")
	else:
		_key(KEY_ENTER)
		_check(run.state == Run.State.DEMO, "Enter still starts the demo")
	_wait_for(Run.State.RESPONSE, 640)
	if check_inputs:
		_key(KEY_J)
		_check(run.picks.is_empty() and run.message == "给同伴留一拍", "A clapper beat cannot be overwritten")
		stage._lose_focus()
		var before := run.clock
		stage._process(0.16)
		_click_at(Vector2(227, 340))
		_check(stage.paused and run.clock == before and run.picks.is_empty(), "Focus loss freezes the musical clock and input")
		_key(KEY_ESCAPE)
		_check(not stage.paused, "Esc resumes the same phrase")
		_until(3.0 * Model.BEAT - 0.16)
		_click_chart_space(Vector2(-42, 140))
		_check(run.picks.is_empty() and run.stamped_slot == -1 and run.message == "等「接」亮起", "An offbeat click outside the chart cannot stamp a note")
	_key(KEY_F)
	_until(3.0 * Model.BEAT - 0.075)
	if check_inputs:
		_click(stage.rehearsal_panel)
	else:
		_key(KEY_J)
	_check(run.picks.get(3) == 0, "A chart click or the remapped key plays pipa inside the early window")
	_wait_for(Run.State.STREET, 170)
	_check(run.stop == 1 and not run.recruited, "The tea house teaches the cue and does not recruit a member")
	_walk_to(Vector2(4810, 80))
	_walk_to(Vector2(5120, 14))
	_walk_to(Run.VENUES[1])
	_check(run.companions[0].distance_to(run.position) < 123.0, "The traveler follows the corner through the street")
	if check_inputs:
		_click_at(Vector2(610, 380))
	else:
		_key(KEY_ENTER)
	_wait_for(Run.State.RESPONSE, 800)
	var chart := stage.rehearsal_panel.get_rect()
	_check(stage.rehearsal_panel.visible and chart == Rect2(95, 250, 1060, 280), "The eight-beat chart is enlarged and centered")
	var foot := stage.arena.projection.to_screen(run.position)
	_check(foot.y > chart.end.y + 70 and foot.y < 700, "The musicians fit below the chart and above the plaques")
	_until(Model.BEAT)
	if check_inputs:
		_choose(1)
		_click(stage.transfer[voices[0]])
		_check(stage.model.equipped == voices[0] and run.picks.is_empty(), "Clicking an instrument plaque only changes instruments")
		_click_chart_space(Vector2(-42, 140))
	else:
		_choose(voices[0])
		_click(stage.rehearsal_panel)
	_check(run.picks.get(1) == voices[0], "A timed click on the chart or to its left records the selected timbre")
	_check(run.stamped_slot == 1 and run.stamped_at == run.time, "A valid input starts the stamp on the accepted beat")
	if check_inputs:
		for index in range(8):
			_tick(Vector2.ZERO)
		await _frame("lacquer-strike")
	if check_inputs:
		_until(3.0 * Model.BEAT)
		_click(stage.rehearsal_panel)
		_check(run.picks.size() == 1 and run.message == "这一拍休止", "A marked rest must stay silent")
	_until(5.0 * Model.BEAT + 0.055)
	_choose(voices[1])
	if check_inputs:
		_click_chart_space(Vector2(chart.size.x + 42, 140))
		_check(run.picks.get(5) == voices[1], "A timed click to the right of the chart counts")
	else:
		_key(KEY_J)
	if check_inputs:
		_until(8.0 * Model.BEAT + 0.2)
		_check(run.picks.size() == 2 and not run.recruited, "Missing the last beat keeps the recorded notes for another cycle")
		await _frame("partly-filled")
	_until((15.0 if check_inputs else 7.0) * Model.BEAT)
	_choose(voices[2])
	if check_inputs:
		_click_chart_space(Vector2(chart.size.x * 0.5, chart.size.y + 80))
		_check(run.picks.get(7) == voices[2], "A timed click below the chart counts")
	else:
		_key(KEY_J)
	_wait_for(Run.State.STREET, 170)
	_check(run.recruited and run.stop == 2 and run.picks.size() == 3, "Only the drummer joins after filling the eight-beat phrase")
	for x in [5830.0, 6260.0, 6720.0, 7120.0]:
		_walk_to(Vector2(x, Run.street_y(x) + 28.0))
	_walk_to(Run.VENUES[2])
	for index in range(90):
		_tick(Vector2.ZERO)
	var gap: float = run.companions[0].distance_to(run.companions[1])
	_check(gap > 27.0 and gap < 72.0, "The troupe closes up at a stop with separate foot positions")
	if check_inputs:
		await _frame("three-traveling")
		_click_at(Vector2(610, 380))
	else:
		_key(KEY_ENTER)
	_check(run.state == Run.State.COUNT_IN, "The lamp venue begins the four-beat count-in")
	_check(stage.rehearsal_panel.get_rect() == chart, "The finale uses the same centered chart")
	var floor_before := stage.arena.projection.to_screen(run.destination()).y
	stage.arena.follow_traveler(Model.STEP)
	var eased_floor := stage.arena.projection.to_screen(run.destination()).y
	_check(eased_floor > floor_before and eased_floor < 650, "Starting the finale eases the camera toward the stage composition")
	var performance: Array[Vector2i] = []
	var pickup := 0
	var captured_performance := false
	for index in range(1660):
		var previous := run.state
		run.tick(Model.STEP, Vector2.ZERO)
		if run.state == Run.State.PERFORMANCE:
			performance.append_array(run.notes)
		elif run.state == Run.State.COUNT_IN:
			pickup += run.notes.size()
		stage._process_rehearsal(0.0)
		if index == 0:
			var floor_y := stage.arena.projection.to_screen(run.destination()).y
			_check(floor_y - 162 > chart.end.y and floor_y + 68 < Stage.SIZE.y,
				"The lantern canopy and the entire platform fit below the chart")
		if capture and check_inputs and index % 40 == 0:
			await process_frame
		if capture and check_inputs and run.state == Run.State.PERFORMANCE and run.lanterns == 7 and not captured_performance:
			captured_performance = true
			await _frame("performance-chart")
		if run.state == Run.State.BOW and previous != Run.State.BOW:
			_check(not stage.rehearsal_panel.visible, "The score is hidden for the bow")
			if capture and check_inputs:
				await _frame("lit-stage")
		if run.state == Run.State.WON:
			break
	var phrase: Array[Vector2i] = [Vector2i(Run.Voice.DRUM, 0), Vector2i(voices[0], 1), Vector2i(Run.Voice.CLAPPER, 2),
		Vector2i(Run.Voice.DRUM, 4), Vector2i(voices[1], 5), Vector2i(Run.Voice.CLAPPER, 6), Vector2i(voices[2], 7)]
	_check(pickup == 4 and performance == phrase + phrase, "The band plays the arranged phrase twice after four pickup beats")
	_check(run.state == Run.State.WON and run.lanterns == 8, "Only the completed performance and bow win the chapter")
	print("REHEARSAL ", voices, ": ", snappedf(run.time, 0.1), " simulated seconds")
	return performance

func _choose(voice: int) -> void:
	_key(stage.preferences.keys[voice + 5])

func _walk_to(target: Vector2) -> void:
	for index in range(1700):
		if run.position.distance_to(target) <= 7.0:
			return
		_tick(run.position.direction_to(target))
	_check(false, "The street route should reach %s" % target)

func _until(target: float) -> void:
	for index in range(1900):
		if run.clock >= target:
			return
		_tick(Vector2.ZERO)
	_check(false, "The musical clock should reach %s" % target)

func _wait_for(target: Run.State, limit: int) -> void:
	for index in range(limit):
		if run.state == target:
			return
		_tick(Vector2.ZERO)
	_check(false, "The rehearsal should reach state %s" % target)

func _tick(movement: Vector2) -> void:
	run.tick(Model.STEP, movement)
	stage._process_rehearsal(0.0)

func _find_button(container: Control, caption: String) -> Button:
	for child in container.get_children():
		if child is Button and child.text == caption:
			return child
	_check(false, "Missing button " + caption)
	return null

func _key(code: Key) -> void:
	for down in [true, false]:
		var input := InputEventKey.new()
		input.keycode = code
		input.physical_keycode = code
		input.pressed = down
		root.push_input(input, true)

func _click(control: Control) -> void:
	if control != null:
		_click_at(control.get_global_transform_with_canvas() * (control.size * 0.5))

func _click_chart_space(at: Vector2) -> void:
	_click_at(stage.rehearsal_panel.get_global_transform_with_canvas() * at)

func _click_at(at: Vector2) -> void:
	for down in [true, false]:
		var input := InputEventMouseButton.new()
		input.position = at
		input.global_position = at
		input.button_index = MOUSE_BUTTON_LEFT
		input.pressed = down
		root.push_input(input, true)

func _frame(caption: String) -> void:
	if not capture:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var path := "res://build/rehearsal-%dx%d-%s.jpg" % [picture.get_width(), picture.get_height(), caption]
	_check(picture.save_jpg(path, 0.92) == OK, "Save capture " + caption)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
