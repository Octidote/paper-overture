extends SceneTree

const Scene = preload("res://stage.tscn")
const Stage = preload("res://stage.gd")
const Boss = preload("res://curtain_boss.gd")
const Finale = preload("res://boss_finale.gd")
const Model = preload("res://stage_model.gd")

var stage: Stage
var run: Boss
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	stage = Scene.instantiate() as Stage
	stage.settings_path = ""
	stage.progress_path = "user://boss-qa-%d.cfg" % OS.get_process_id()
	var old_progress := ConfigFile.new()
	old_progress.set_value("story", "cleared_chapters", [1, 2, 3])
	old_progress.set_value("story", "tea_demo_seen", true)
	_check(old_progress.save(stage.progress_path) == OK, "Legacy progress fixture is available")
	root.add_child(stage)
	root.focus_exited.disconnect(stage._lose_focus)
	root.focus_entered.disconnect(stage._gain_focus)
	stage.set_process(false)
	if "--sound" not in OS.get_cmdline_user_args():
		stage._toggle_sound()
	await process_frame
	_key(KEY_ENTER)
	await process_frame
	_check(stage.showing_chapters and stage._chapter_cards.size() == 4, "All four chapters are available")
	await _frame("selection")
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	_check(stage._chapter_pick == 3 and stage._chapter_cards[3].has_focus(), "The final card is reachable by row and column")
	_key(KEY_ENTER)
	run = stage.boss
	_check(run != null and run.phase == Boss.Phase.REVEAL and run.position == Boss.START
		and stage._chapter_cleared == [1, 2, 3], "Direct entry starts the common reveal without clearing the fight")
	if run == null:
		quit(1)
		return
	_tick(0.36, Vector2.RIGHT)
	_click_at(Vector2(225, 438))
	_check(run.position == Boss.START and run.return_age < 0.0, "Reveal blocks walking and attacks")
	await _frame("reveal")
	_wait_phase(Boss.Phase.READY)
	_tick(0.2, Vector2.RIGHT)
	_check(run.position.x > Boss.START.x and stage.boss_hint.visible, "Walking and the first-sweep cue precede combat")
	await _frame("ready")
	_wait_phase(Boss.Phase.MASK)
	_at_age(Boss.LOCK_TIME * 0.7, Vector2.LEFT)
	_check(run.target == run.position, "The first sleeve shadow tracks movement")
	_at_age(Boss.LOCK_TIME + 0.025)
	var target := run.target
	var sidestep := run.sleeve_origin().direction_to(target).orthogonal()
	_tick(0.49, sidestep)
	_check(run.target == target and not run.in_shadow(), "The locked strip stays in place and can be sidestepped")
	_check(run.sleeve_origin().y == Model.FIELD.position.y, "The first sleeve starts at the upper edge of the stage")
	var probe := run.sleeve_shadow()[0]
	_check(stage.arena.projection.to_world(stage.arena.projection.to_screen(probe)).distance_to(probe) < 0.03,
		"The rendered floor strip uses the same projection as the collision")
	_at_age(Boss.CONTACT)
	_click_at(Vector2(225, 438))
	_at_age(Boss.CONTACT + Model.WINDOW + 0.04)
	_check(run.stamina == 3 and run.return_age < 0.0, "Dodge avoids both damage and a return")
	await _frame("miss-follow-through")
	_next_sweep()
	for health in [2, 1, 0]:
		_at_age(Boss.CONTACT - Model.WINDOW - 0.045)
		_key(KEY_SPACE)
		_check(run.return_age < 0.0, "An early press does not return the sleeve")
		_at_age(Boss.CONTACT + Model.WINDOW + 0.043)
		if health > 0:
			_tick(0.24)
		_check(run.stamina == health, "Missing in the strip costs exactly one stamina")
		if health > 0:
			_next_sweep()
	_check(run.phase == Boss.Phase.LOST and _button("重试本关") != null, "Three hits lead to a replayable loss")
	_click(_button("重试本关"))
	run = stage.boss
	_check(run.position == Boss.START and run.stamina == 3 and run.folds == 0, "Retry starts with a fresh boss")
	_wait_phase(Boss.Phase.MASK)
	stage.preferences.keys[4] = KEY_J

	for instrument in range(3):
		_key(stage.preferences.keys[instrument + 5])
		_at_age(Boss.CONTACT - Model.WINDOW - 0.03)
		_check(not run.can_parry(run.age) and run.can_parry(Boss.CONTACT - Model.WINDOW)
			and run.can_parry(Boss.CONTACT + Model.WINDOW)
			and not run.can_parry(Boss.CONTACT + Model.WINDOW + 0.01), "The white cuff and input share the timing interval")
		_at_age(Boss.CONTACT + Model.STEP)
		if instrument == 0:
			await _frame("white-cuff")
			var before := run.age
			stage._lose_focus()
			stage._process(0.27)
			_click_at(Vector2(225, 445))
			_check(stage.paused and run.age == before and run.return_age < 0.0, "Focus loss freezes the current attack and input")
			_key(KEY_ESCAPE)
		_parry(instrument != 1)
		_check(run.settled and run.return_instrument == instrument and not stage.boss_hint.visible,
			"An accepted action remembers its instrument and dismisses the cue")
		if instrument == 0:
			await _frame("fold-stop")
			_tick(0.24)
			await _frame("sleeve-return")
		_tick(Boss.RETURN_IMPACT + 0.02 - run.return_age)
		if instrument == 0:
			await _frame("impact-recoil")
		_check(run.folds == instrument + 1 and run.stamina == 3,
			"Each counter opens one fold and protects the player during the same attack")
		if instrument < 2:
			_next_sweep()
	_check(run.phase == Boss.Phase.UNMASK, "The third return starts the mask drop")
	_tick(0.30)
	await _frame("mask-falling")
	_wait_phase(Boss.Phase.SLEEVES)
	var initial := run.active_side
	await _frame("unmasked")
	_at_age(Boss.LOCK_TIME + 0.02)
	_tick(0.53, -run.sleeve_origin().direction_to(run.target).orthogonal())
	_at_age(Boss.CONTACT + Model.WINDOW + 0.03)
	_check(run.stamina == 3, "Walking out of the second phase also avoids the strike")
	_next_sweep()
	_check(run.active_side != initial, "Two intact sleeves alternate on consecutive rounds")
	var torn := run.active_side
	run.position = Vector2(480, 158)
	_at_age(Boss.LOCK_TIME)
	await _frame("upper-edge-clearance")
	_at_age(Boss.CONTACT)
	await _frame("upper-edge-white-cuff")
	_parry(true)
	_tick(Boss.RETURN_IMPACT + 0.02)
	_check(not run.sleeve_left(torn) and run.sleeve_left(initial), "Only the active side tears")
	_next_sweep()
	_check(run.active_side == initial, "Only the surviving sleeve returns")
	await _frame("last-sleeve")
	_at_age(Boss.CONTACT)
	_parry(false)
	_wait_phase(Boss.Phase.CODA)
	_check(run.stamina == 3 and run.remaining_sleeves == 0 and not stage.boss_finale.visible,
		"The fifth counter settles before the finale begins")
	_wait_phase(Boss.Phase.WON)
	_check(stage.model.state == Model.State.WON and stage._chapter_cleared == [1, 2, 3, 4],
		"Defeating the boss records chapter four")
	var restored := ConfigFile.new()
	_check(restored.load(stage.progress_path) == OK and restored.get_value("story", "cleared_chapters") == [1, 2, 3, 4]
		and restored.get_value("story", "tea_demo_seen") == true, "The fourth clear preserves the existing save fields")
	await _check_finale()
	await _frame("victory")
	_click(_button("返回选关"))
	_check(stage.showing_chapters and stage._chapter_pick == 3 and stage.boss == null and stage.arena.boss == null
		and not stage.boss_finale.visible and is_equal_approx(stage.hud.self_modulate.a, 1.0),
		"Returning to chapter select resets the arena")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(stage.progress_path))
	stage.free()
	run = null
	if failures == 0:
		print("PASS final boss: reveal, strip, instruments, two sleeves, full troupe finale, bow, pause and save.")
	quit(1 if failures else 0)

func _check_finale() -> void:
	var ending := stage.boss_finale
	_check(stage.chapter_view == Stage.ChapterView.FINALE and ending.visible and not stage.cover.visible,
		"The ending starts automatically and hides the result menu")
	stage._process(Finale.MUSIC_AT + 0.12)
	var audible := "--sound" in OS.get_cmdline_user_args()
	_check(stage.chapter_audio.stream == Stage.FINALE_AUDIO and stage.chapter_audio.playing == audible,
		"The final arrangement begins once and respects mute")
	_key(KEY_ENTER)
	_click_at(Vector2(500, 496))
	var held := ending.age
	stage._lose_focus()
	stage._process(2.0)
	_check(stage.chapter_suspended and ending.age == held and (not audible or stage.chapter_audio.stream_paused),
		"The ending and its soundtrack freeze together on focus loss")
	stage._gain_focus()
	_check(not stage.chapter_suspended and not stage.chapter_audio.stream_paused, "Focus resumes the same ending")
	stage._process(2.0)
	await _frame("finale-performance")
	stage._process(Finale.BOW_AT + 0.45 - ending.age)
	_check(ending.age >= Finale.BOW_AT and not stage.cover.visible, "The troupe bows before results")
	await _frame("finale-bow")
	stage._process(Finale.END + 0.01 - ending.age)
	_check(stage.chapter_view == Stage.ChapterView.NONE and stage.cover.visible and ending.age == Finale.END,
		"The result menu opens on the closed curtain")

func _tick(duration: float, direction := Vector2.ZERO) -> void:
	for index in range(maxi(0, ceili(duration / Model.STEP))):
		run.tick(Model.STEP, direction)
		stage._process_boss(0.0)

func _at_age(wanted: float, direction := Vector2.ZERO) -> void:
	var phase := run.phase
	for index in range(620):
		if run.age >= wanted or run.phase != phase:
			return
		_tick(Model.STEP, direction)
	_check(false, "The clock reaches the target beat")

func _wait_phase(wanted: Boss.Phase) -> void:
	for index in range(950):
		if run.phase == wanted:
			return
		_tick(Model.STEP)
	_check(false, "The expected fight phase is reached")

func _next_sweep() -> void:
	for index in range(600):
		if run.fighting() and run.age < Model.STEP:
			return
		_tick(Model.STEP)
	_check(false, "The next attack begins")

func _parry(mouse: bool) -> void:
	stage._reset_clock()
	if mouse:
		_click_at(Vector2(217, 437))
	else:
		_key(KEY_J)

func _button(caption: String) -> Button:
	for child in stage.cover_copy.get_children():
		if child is Button and child.text == caption:
			return child
	_check(false, "Missing button: " + caption)
	return null

func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)

func _click(button: Button) -> void:
	if button != null:
		_click_at(button.get_global_transform_with_canvas() * (button.size * 0.5))

func _click_at(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		root.push_input(event, true)

func _frame(label: String) -> void:
	if not capture:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var path := "res://build/boss-%dx%d-%s.jpg" % [shot.get_width(), shot.get_height(), label]
	_check(shot.save_jpg(path, 0.94) == OK, "Save frame " + label)

func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)
