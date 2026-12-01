extends SceneTree

const Scene = preload("res://stage.tscn")
const Stage = preload("res://stage.gd")
const Boss = preload("res://curtain_boss.gd")
const HealthBar = preload("res://boss_health_bar.gd")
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
	_check(old_progress.save(stage.progress_path) == OK, "Save the legacy progress fixture")
	root.add_child(stage)
	root.focus_exited.disconnect(stage._lose_focus)
	root.focus_entered.disconnect(stage._gain_focus)
	stage.set_process(false)
	if "--sound" not in OS.get_cmdline_user_args():
		stage._toggle_sound()
	await process_frame
	_key(KEY_ENTER)
	await process_frame
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	run = stage.boss
	_check(run != null and run.phase == Boss.Phase.REVEAL and not run.one_round, "Chapter four opens the full fight")
	if run == null:
		quit(1)
		return
	_tick(0.33, Vector2.RIGHT)
	_aim(Boss.MASK_POINT)
	_check(run.position == Boss.START and run.model.shots.is_empty(), "Reveal blocks moving and playing")
	await _frame("reveal")
	_wait_phase(Boss.Phase.MASK)
	_tick(Boss.SWEEP_WINDUP * 0.8)
	_check(run.stamina == 3 and run.attack == Boss.Attack.SWEEP, "Standing in the warning is safe during windup")
	_tick(Boss.SWEEP_TIME + 0.27)
	_check(run.stamina == 2, "The moving sleeve hits once when it crosses the stationary player")
	_wait_phase(Boss.Phase.LOST, 18.0)
	_check(run.stamina == 0 and _button("重试本关") != null, "Three hits open the retry sheet")
	_click(_button("重试本关"))
	run = stage.boss
	_check(run.position == Boss.START and run.stamina == 3, "Retry resets the fight")
	await _check_clearance()
	_exercise_contacts()
	var instrument := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--instrument="):
			instrument = int(arg.get_slice("=", 1))
	await _route(instrument)
	_check(stage.model.state == Model.State.WON and stage._chapter_cleared == [1, 2, 3, 4], "Victory records chapter four")
	var restored := ConfigFile.new()
	_check(restored.load(stage.progress_path) == OK and restored.get_value("story", "cleared_chapters") == [1, 2, 3, 4]
		and restored.get_value("story", "tea_demo_seen"), "The clear preserves older save fields")
	await _check_finale()
	_click(_button("返回选关"))
	_check(stage.showing_chapters and stage._chapter_pick == 3 and stage.boss == null, "Results return to the fourth card")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(stage.progress_path))
	stage.free()
	run = null
	if failures == 0:
		print("PASS final boss: instrument %d, both attacks, wave interception, live weak points, outro and save." % instrument)
	quit(1 if failures else 0)

func _check_clearance() -> void:
	_wait_phase(Boss.Phase.MASK)
	_go_to(Vector2(400, 268))
	_tick(maxf(0.0, run.attack_at + Boss.SWEEP_WINDUP + 0.20 - run.time))
	_go_to(Vector2(400, 237))
	_check(run.time < run.attack_at + Boss.SWEEP_END + 0.04 and run.stamina == 3,
		"The trailing end of the warning is safe while the sleeve finishes on the right")
	_tick(0.45)
	_check(run.stamina == 3, "Re-entering the lane behind the sleeve takes no damage")
	stage._start_boss()
	run = stage.boss

func _exercise_contacts() -> void:
	for instrument in range(3):
		var model := Model.new()
		model.state = Model.State.FIGHT
		model.equipped = instrument
		var test := Boss.new(model, false, true)
		test.one_round = false
		test.position = Vector2(580, 279)
		test._begin_attack(Boss.Attack.PAPER, 0.0)
		_model_tick(test, Boss.PAPER_WINDUP + [0.32, 0.20, 0.37][instrument])
		_check(test.papers.size() == 3, "Three papers are spawned and advance along their trajectories")
		var center := test.papers[1].at(test.time)
		_check(is_equal_approx(center.y, Boss.PAPER_ORIGIN.y + Boss.PAPER_SPEED * (test.time - test.papers[1].launch)),
			"The center paper retains its locked straight direction")
		test.fire(Vector2.UP, 0.0)
		_model_tick(test, test.time + 0.18)
		_check(not test.bursts.is_empty() and test.stamina == 3, "Instrument %d intercepts the incoming center paper" % instrument)
		if instrument == 1:
			_check(test.papers.size() < 2, "A single suona fan cuts multiple papers")
		_model_tick(test, test.time + 1.4)
	_exercise_simultaneous_contacts()
	var model := Model.new()
	model.state = Model.State.FIGHT
	model.equipped = 0
	var test := Boss.new(model, false, true)
	test.position = Vector2(480, 269)
	var open := Boss.SWEEP_END + Boss.RECOVER_TIME
	var distance := test.position.distance_to(Boss.MASK_POINT) - Boss.WEAK_RADIUS
	_model_tick(test, open - distance / model.instrument(0).wave_speed + 0.012)
	test.fire(Vector2.UP, 0.0)
	_check(not test.vulnerable(test.time), "The aimed shot is launched before opening")
	_model_tick(test, open + 0.08)
	_check(test.health_remaining() == 4 and test.last_impact >= open, "A pre-fired wave hits only when it arrives during the opening")

func _exercise_simultaneous_contacts() -> void:
	var bell := Model.new()
	bell.state = Model.State.FIGHT
	bell.equipped = 2
	var defence := Boss.new(bell, false, true)
	defence.position = Vector2(580, 274)
	defence._begin_attack(Boss.Attack.PAPER, 0.0)
	_model_tick(defence, Boss.PAPER_WINDUP + 0.05)
	var paper := Boss.FlyingPaper.new()
	paper.direction = Vector2.DOWN
	paper.launch = defence.time - (defence.position.y - Boss.PAPER_ORIGIN.y - 20.0) / Boss.PAPER_SPEED
	paper.exit_at = defence.time + 0.5
	defence.papers.assign([paper])
	defence.fire(Vector2.UP, 0.0)
	defence.tick(Model.STEP)
	_check(defence.papers.is_empty() and defence.bursts.size() == 1 and defence.stamina == 3,
		"An intercept wins when both the bell front and the paper can contact in the same step")

	var strings := Model.new()
	strings.state = Model.State.FIGHT
	strings.equipped = 0
	var offence := Boss.new(strings, false, true)
	offence.one_round = false
	offence.position = Vector2(480, 277)
	_model_tick(offence, Boss.SWEEP_END + Boss.RECOVER_TIME + 0.1)
	var first := offence.fire(Vector2.UP, 0.0)
	var second := strings._make_shot(0, first.origin, first.direction, false, false)
	strings.shots.append(second)
	offence._launch_times[second.id] = offence.time
	_model_tick(offence, offence.time + 0.2)
	_check(offence.folds == 1 and offence.health_remaining() == 4, "Two simultaneous waves spend one opening")

func _model_tick(test: Boss, wanted: float) -> void:
	while test.time < wanted and test.phase not in [Boss.Phase.WON, Boss.Phase.LOST]:
		test.tick(Model.STEP)

func _route(instrument: int) -> void:
	_wait_phase(Boss.Phase.MASK)
	_key(stage.preferences.keys[instrument + 5])
	var expected := [Boss.Attack.SWEEP, Boss.Attack.PAPER, Boss.Attack.SWEEP, Boss.Attack.SWEEP, Boss.Attack.SWEEP]
	if instrument == 2:
		expected[4] = Boss.Attack.PAPER
	for hit in range(5):
		_check(run.attack == expected[hit], "Correct first attack for opening %d" % hit)
		await _defend_to_open(hit)
		if hit == 3 and instrument == 2:
			_tick(run._weak_close - run.time + Model.STEP)
			_check(run.attack == Boss.Attack.PAPER, "The next dual-sleeve round starts with paper after a missed opening")
			await _defend_to_open(hit)
		var point := run.weak_point()
		var offset := [Vector2(-96, 268), Vector2(56, 169), Vector2(8, 130)][instrument] as Vector2
		_go_to(point + offset)
		_check(run.vulnerable(run.time), "Instrument %d can reach the opening in time" % instrument)
		if hit == 0:
			var clock := run.time
			stage._lose_focus()
			stage._process(0.32)
			_check(run.time == clock and stage.paused, "Loss of focus freezes the exposed mask")
			stage._gain_focus()
			_key(KEY_ESCAPE)
		var next_beat := ceilf(run.time / Model.BEAT) * Model.BEAT
		_tick(next_beat - run.time + (0.018 if hit % 2 == 0 else 0.19))
		_aim(point)
		_check(run.health_remaining() == 5 - hit, "The input alone cannot damage the boss")
		_tick(0.29)
		_check(run.health_remaining() == 4 - hit and run.on_beat_hit == (hit % 2 == 0), "The wave reaches live target %d" % hit)
		_check(stage.boss_health_bar._remaining == run.health_remaining(), "Health UI changes when the wave hits")
		await _frame("impact-%d" % hit)
		var stagger := run.last_impact + Boss.STAGGER_TIME + (Model.BEAT if hit % 2 == 0 else 0.0)
		_tick(maxf(0.0, stagger - run.time - 0.018))
		_check(run.action == Boss.Action.STAGGER, "The next attack respects the stagger length")
		_tick(0.045)
		if hit == 2:
			_check(run.phase == Boss.Phase.UNMASK, "Three cracks take off the mask")
			await _frame("mask-drop")
			_wait_phase(Boss.Phase.SLEEVES)
		if hit == 3:
			_check(run.sleeve_left(0) == (instrument != 2) and run.sleeve_left(1) == (instrument == 2),
				"Only the cuff that ends the current combination is torn")
	_wait_phase(Boss.Phase.WON)

func _defend_to_open(hit: int) -> void:
	var handled := -INF
	for step in range(850):
		if run.vulnerable(run.time) or not run.fighting():
			return
		if run.action == Boss.Action.WINDUP and run.attack_at != handled:
			handled = run.attack_at
			if run.attack == Boss.Attack.SWEEP:
				_go_to(Vector2(480, 274))
				_tick(maxf(0.0, run.attack_at + Boss.SWEEP_WINDUP + 0.15 - run.time))
				await _frame("sweep-%d" % hit)
			else:
				_go_to(Vector2(480, 274))
				_tick(maxf(0.0, run.attack_at + Boss.PAPER_LOCK + 0.025 - run.time))
				await _frame("paper-lock-%d" % hit)
				var aim := run.paper_aim
				var offset := run.position - Boss.PAPER_ORIGIN
				var middle := Boss.PAPER_ORIGIN + aim * offset.length()
				_go_to(Boss.PAPER_ORIGIN + (middle - Boss.PAPER_ORIGIN).rotated(Boss.PAPER_SPREAD * 0.5))
				_tick(maxf(0.0, run.attack_at + Boss.PAPER_WINDUP + 0.001 - run.time))
				await _frame("paper-release-%d" % hit)
				if capture:
					var muzzle := stage.arena.projection.to_screen(Boss.PAPER_ORIGIN)
					_check(stage.arena._boss_art.hands[1].distance_to(muzzle) < 0.2, "The releasing wrist matches the projectile origin")
				_tick(maxf(0.0, run.attack_at + Boss.PAPER_WINDUP + 0.21 - run.time))
				_check(run.paper_aim == aim and run.papers.size() == 3, "All three papers preserve the lock")
				await _frame("paper-flight-%d" % hit)
		_tick(Model.STEP)
	_check(false, "A recovered attack exposes a target")

func _go_to(at: Vector2) -> void:
	for step in range(500):
		var offset := at - run.position
		if offset.length() < 0.02:
			return
		_tick(Model.STEP, (offset / (Model.STEP * Model.PLAYER_SPEED)).limit_length())

func _aim(at: Vector2) -> void:
	stage._reset_clock()
	var local := stage.arena.projection.to_screen(at)
	_click_at(stage.arena.get_global_transform_with_canvas() * local)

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

func _wait_phase(wanted: Boss.Phase, limit := 5.0) -> void:
	for index in range(ceili(limit / Model.STEP)):
		if run.phase == wanted:
			return
		_tick(Model.STEP)
	_check(false, "Reached phase %d" % wanted)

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
	var path := "res://build/boss-combat-qa/%dx%d-%s.jpg" % [shot.get_width(), shot.get_height(), label]
	_check(shot.save_jpg(path, 0.94) == OK, "Save frame " + label)

func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)
