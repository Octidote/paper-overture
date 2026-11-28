extends SceneTree

const Model = preload("res://stage_model.gd")
const Stage = preload("res://stage.gd")
const Tutorial = preload("res://tutorial.gd")
const SCENE = preload("res://stage.tscn")
const Transition = preload("res://chapter_transition.gd")
const Dialogue = preload("res://chapter_dialogue.gd")

var stage: Stage
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()
var sound := "--sound" in OS.get_cmdline_user_args()
var skip := "--skip-transition" in OS.get_cmdline_user_args()
var skip_dialogue := "--skip-dialogue" in OS.get_cmdline_user_args()
var late_skip := "--late-skip-transition" in OS.get_cmdline_user_args()
var real_time := "--real-time" in OS.get_cmdline_user_args()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_check_lift_motion()
	stage = SCENE.instantiate() as Stage
	stage.settings_path = "user://story-qa-%d.cfg" % OS.get_process_id()
	stage.progress_path = "user://progress-qa-%d.cfg" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	stage._toggle_sound()
	await _checkpoint("menu")
	if capture:
		var backdrop := stage.title_backdrop
		backdrop.set_process(false)
		backdrop._move_layers(Vector2(0, backdrop.size.y - 1.0), true, 1.0)
		await _checkpoint("menu-parallax-left")
		backdrop._move_layers(Vector2(backdrop.size.x - 1.0, 0), true, 1.0)
		await _checkpoint("menu-parallax-right")
		backdrop._move_layers(Vector2.ZERO, false, 1.0)
		backdrop.set_process(true)
	await _check_chapter_menu()
	_check(not stage.wave_heading.visible and not stage.wave_counter.visible and not stage.score_label.visible
		and not stage.lesson_sign.visible, "The opening playbill hides combat stats and the practice sign")
	await _checkpoint("intro")
	_key(KEY_ESCAPE)
	await process_frame
	_key(KEY_ENTER)
	await process_frame
	_check(stage.showing_chapters and stage._chapter_cards[0].has_focus(), "Keyboard opens the chapter menu")
	_key(KEY_ENTER)
	await process_frame
	_check(stage.story_intro, "Keyboard opens the first chapter playbill")
	_key(KEY_ENTER)
	await _checkpoint("move")
	var game := stage.model
	_check(game.practicing and stage.tutorial.step == Tutorial.Step.MOVE and stage.arena.show_practice_marker, "First lesson shows the movement marker")
	_check_lesson_sign(Tutorial.Step.MOVE)

	stage._lose_focus()
	var paused_at := game.time
	_ticks(12)
	_check(stage.paused and game.time == paused_at, "Losing focus freezes the active lesson")
	_check(not stage.lesson_sign.visible, "The sign is hidden while the pause cover is up")
	_click(_button("返回主菜单"))
	_check(stage.confirming_exit and stage.paused, "Quitting a run asks for confirmation")
	_key(KEY_ESCAPE)
	_check(not stage.confirming_exit and stage.paused, "Cancel keeps the active lesson")
	_click(_button("继续"))
	_check_lesson_sign(Tutorial.Step.MOVE)
	for count in range(100):
		game.tick(Model.STEP, game.position.direction_to(Tutorial.MARKER) if game.position.distance_to(Tutorial.MARKER) > 3.0 else Vector2.ZERO)
		_ticks(1)
		if stage.tutorial.step == Tutorial.Step.AIM:
			break
	_check(stage.tutorial.step == Tutorial.Step.AIM, "Moving to the marker starts aiming")
	_check_lesson_sign(Tutorial.Step.AIM)
	if stage.tutorial.target_ids.is_empty():
		quit(1)
		return
	await _checkpoint("aim")

	var first_target := stage.tutorial.target_ids[0]
	_shoot(Vector2(545, 330))
	_ticks(160)
	_check(stage.tutorial.step == Tutorial.Step.AIM and stage.tutorial.target_ids[0] == first_target, "A miss remains on the same input")
	_check_lesson_sign(Tutorial.Step.AIM)
	_shoot(game.monsters[0].position)
	_ticks(180)
	_check(stage.tutorial.step == Tutorial.Step.BEAT, "Suona sends the practice target out")
	_check_lesson_sign(Tutorial.Step.BEAT)
	await _checkpoint("beat")

	game.phase = 8 * Model.BEAT + 0.22
	var missed_beat := stage.tutorial.target_ids[0]
	_shoot(game.monsters[0].position)
	_ticks(190)
	_check(stage.tutorial.step == Tutorial.Step.BEAT and stage.tutorial.target_ids[0] != missed_beat, "Offbeat hits restore the target")
	game.phase = 12 * Model.BEAT
	_shoot(game.monsters[0].position)
	_ticks(74)
	_check(stage.muted and stage.tutorial.step == Tutorial.Step.PIPA, "A genuine beat hit advances while muted")
	_check_lesson_sign(Tutorial.Step.PIPA)
	await _checkpoint("pipa")

	_shoot(game.monsters[0].position)
	_ticks(200)
	_check(stage.tutorial.step == Tutorial.Step.PIPA, "The wrong instrument cannot complete the line lesson")
	_key(KEY_1)
	_shoot(game.monsters[0].position)
	_ticks(85)
	_check(stage.tutorial.step == Tutorial.Step.BELLS, "One pipa shot hits both targets")
	_check_lesson_sign(Tutorial.Step.BELLS)
	await _checkpoint("bells")
	_click(stage.transfer[2])
	_shoot(game.monsters[0].position)
	_ticks(85)
	_check(stage.tutorial == null and stage.model.lamps == 3 and stage.model.wave_count() == 2, "Bells complete training and light all three lamps")
	_check(not stage.lesson_sign.visible and stage.wave_counter.visible and stage.score_label.visible,
		"Combat hides the practice sign and restores regular stats")
	_check(stage.model.wave_data().spawns.size() == 13, "Story uses the first four spawn groups")

	_ticks(265)
	for index in range(3):
		stage.model.spawn(Model.LAMP, 0)
	_ticks(1)
	_check(stage.model.state == Model.State.LOST and _button("重试实战") != null, "Losing all lamps offers a battle retry")
	_check(_button("下一关") == null, "A defeat cannot enter the next chapter")
	_check(not FileAccess.file_exists(stage.progress_path), "A defeat does not save chapter completion")
	await _checkpoint("failure")
	_click(_button("重试实战"))
	_check(stage.tutorial == null and stage.model.lamps == 3 and stage.model.state == Model.State.PREPARE, "Retry skips training and resets lamps")
	if sound:
		stage._toggle_sound()
	await _checkpoint("battle")
	await _play_battle()
	_check(stage.model.state == Model.State.WON and stage.model.choices == 1 and stage.cover.visible, "Won both waves, chose once, and opened the result")
	_check(_button("重玩第一关") != null, "The story result can replay the level")
	stage._chapter_cleared.clear()
	stage._load_story_progress()
	_check(stage._chapter_cleared == [1], "Chapter completion is persisted and does not clear chapter two")
	await _checkpoint("result")
	await _play_transition()
	_check(stage.model.escort != null and stage.model.state == Model.State.PREPARE, "Completing chapter one leads to the escort count-in")
	_ticks(265)
	_check(stage.model.state == Model.State.FIGHT and stage.model.escort.traveler.x > 0.0 and not stage.lesson_sign.visible,
		"The traveler moves after the count-in and the quiet path has no instruction sign")
	_key(KEY_ESCAPE)
	_click(_button("返回主菜单"))
	_click(_button("结束本局"))
	await _checkpoint("returned")
	_check(stage.chapter_view == Stage.ChapterView.NONE and not stage.chapter_transition.visible and stage.arena.visible and stage.model.escort == null,
		"Returning clears the cutscene and restores the arena")
	_check(stage.arena.position == Stage.STAGE_AT and stage.arena.scale == Vector2.ONE * Stage.STAGE_SCALE
		and stage.arena.lamp_light == 1.0, "Returning restores the normal camera and lamp lighting")
	_click(_button("守台试炼"))
	_check(stage.mode == Stage.Mode.TRIAL and stage.model.wave_count() == 5, "Mouse still opens all five trial waves")
	await create_timer(0.12).timeout
	stage._pause()
	_click(_button("返回主菜单"))
	_click(_button("结束本局"))
	_check(stage.model.state == Model.State.READY and not stage.paused, "Confirmed exit returns to the menu")
	stage._stop_audio()
	await create_timer(0.12).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(stage.progress_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(stage.settings_path))
	stage.queue_free()
	await process_frame
	if failures == 0:
		print("PASS story entrances, five lessons, retries, two waves, chapter transition and return to trial. Audio driver: ", AudioServer.get_driver_name())
	quit(1 if failures else 0)

func _check_chapter_menu() -> void:
	_click(_button("剧情模式"))
	await _checkpoint("chapter-select")
	_check(stage.showing_chapters and stage._chapter_cards[0].has_focus(), "Story opens chapter selection")
	_key(KEY_TAB)
	_check(stage._chapter_cards[1].has_focus() and stage._chapter_pick == 1, "Tab moves to Chapter Two")
	_click(_button("返回"))
	await process_frame
	_check(not stage.showing_chapters and _button("剧情模式").has_focus(), "Back returns focus to Story")
	_key(KEY_ENTER)
	await process_frame
	_key(KEY_ESCAPE)
	await process_frame
	_check(not stage.showing_chapters and _button("剧情模式").has_focus(), "Esc returns to the title")
	_key(KEY_ENTER)
	await process_frame
	_key(KEY_LEFT)
	_key(KEY_RIGHT)
	_check(stage._chapter_cards[1].has_focus(), "Right selects Chapter Two on a fresh game")
	_key(KEY_ENTER)
	_check(stage.model.escort != null and stage.model.escort.traveler.x == 0.0 and stage.model.phase == 0.0
		and stage.model.state == Model.State.PREPARE and stage.chapter_view == Stage.ChapterView.NONE,
		"Selecting Chapter Two enters the forest count-in directly")
	await _checkpoint("chapter-two-direct")
	_key(KEY_ESCAPE)
	_click(_button("返回主菜单"))
	_click(_button("结束本局"))
	await process_frame
	_click(_button("剧情模式"))
	_click(stage._chapter_cards[0])
	_check(stage.showing_chapters and not stage.story_intro and stage._chapter_pick == 0, "A mouse click selects a card without starting")
	_click(_button("开始关卡"))
	_check(stage.story_intro and not stage._live(), "Mouse opens the first chapter playbill from the selector")

func _check_lesson_sign(step: int) -> void:
	var heading := "%d/%d · %s" % [step + 1, Tutorial.STEPS.size(), Tutorial.STEP_TITLES[step]]
	_check(stage.lesson_sign.visible and not stage.hints.visible and not stage.wave_counter.visible,
		"Practice shows one sign and leaves the arena clear")
	_check(stage.lesson_heading.text == heading and stage.lesson_instruction.text == Tutorial.STEPS[step],
		"The sign describes the current lesson")
	for label in [stage.lesson_heading, stage.lesson_instruction]:
		_check(label.get_rect().end.x <= stage.lesson_sign.size.x - 10.0 and label.get_rect().end.y <= stage.lesson_sign.size.y,
			"Both lines fit on the practice sign")

func _play_transition() -> void:
	var game := stage.model
	var before := [game.position, game.phase, game.notes, game.equipped, game.lamps]
	var next := _button("下一关")
	_check(next != null and next.has_focus(), "Story victory focuses Next Chapter")
	if sound:
		_key(KEY_ENTER)
	else:
		_click(next)
	_check(stage.chapter_view == Stage.ChapterView.TRANSITION and not stage._live(), "Next Chapter starts the cutscene once")
	_check(stage.chapter_audio.playing == sound, "The cutscene respects the sound setting")
	_check(is_equal_approx(stage.chapter_audio.stream.get_length(), Transition.END), "Music and picture share the cutscene length")
	_ticks(15)
	_click(next)
	_key(KEY_3)
	_key(KEY_SPACE)
	_check(stage.chapter_transition.elapsed > 0.0 and not stage.chapter_suspended, "Repeated input cannot restart the cutscene")
	var stamp := stage.chapter_transition.elapsed
	stage._lose_focus()
	_ticks(20)
	_check(stage.chapter_transition.elapsed == stamp and stage.chapter_suspended, "The cutscene freezes on focus loss")
	_check(not sound or stage.chapter_audio.stream_paused, "The cutscene audio freezes on focus loss")
	stage._gain_focus()
	_ticks(1)
	_check(stage.chapter_transition.elapsed > stamp and not stage.chapter_audio.stream_paused, "Focus gain resumes the cutscene")
	var preview: Model
	if skip:
		_key(KEY_ESCAPE)
	else:
		await _reach_dialogue()
		if skip_dialogue:
			stage._process(Dialogue.FADE_TIME + 0.02)
			_check(stage.chapter_dialogue.visible and stage.chapter_dialogue.page == 0, "Esc can skip an open dialogue page")
			_key(KEY_ESCAPE)
		else:
			await _read_dialogue()
			if late_skip:
				stage._process(3.62 - stage.chapter_transition.elapsed)
				preview = stage.model
				_check_handoff(preview)
				stage._lose_focus()
				_ticks(20)
				_key(KEY_ESCAPE)
				_check(is_equal_approx(stage.chapter_transition.elapsed, 3.62) and stage.chapter_suspended,
					"The scene blend and skip both wait while focus is lost")
				_check(not sound or stage.chapter_audio.stream_paused, "Audio waits for focus during the scene blend")
				stage._gain_focus()
				_key(KEY_ESCAPE)
			elif real_time:
				var started := Time.get_ticks_msec()
				stage.set_process(true)
				while stage.chapter_view == Stage.ChapterView.TRANSITION and Time.get_ticks_msec() - started < 1700:
					await process_frame
				stage.set_process(false)
				var seconds := (Time.get_ticks_msec() - started) / 1000.0
				_check(absf(seconds - (Transition.END - Transition.DIALOGUE_AT)) <= 0.25,
					"The live handoff resumes from the same pose")
			else:
				for checkpoint in [[3.23, "case-grip-swing"], [3.44, "handoff-jump"], [3.62, "handoff-mid"],
						[3.78, "handoff-land"], [Transition.END + 0.01, "chapter-finished"]]:
					stage._process(float(checkpoint[0]) - stage.chapter_transition.elapsed)
					if checkpoint[1] == "handoff-jump":
						_check(stage.chapter_caption.modulate.a > 0.0, "The chapter title appears during the landing")
					elif checkpoint[1] == "handoff-mid":
						preview = stage.model
						_check_handoff(preview)
					await _checkpoint(checkpoint[1])
	_check(stage.chapter_view == Stage.ChapterView.NONE and not stage.chapter_audio.playing
		and not stage.chapter_dialogue.visible
		and stage.model.escort != null and stage.model.escort.traveler.x == 0.0 and stage.model.state == Model.State.PREPARE
		and stage.model.phase < Model.BEAT and stage.model.position == stage.model.escort.traveler + Vector2(-68, 45),
		"Cutscene finish and skip both start the escort with the same count-in")
	_check(preview == null or stage.model == preview, "The forest model stays in place when the blend ends")
	_check([game.position, game.phase, game.notes, game.equipped, game.lamps] == before, "The cutscene leaves the completed battle frozen")
	await _checkpoint("escort-start")

func _reach_dialogue() -> void:
	if real_time:
		var started := Time.get_ticks_msec()
		stage.set_process(true)
		while not stage.chapter_dialogue.visible and Time.get_ticks_msec() - started < 4500:
			await process_frame
		stage.set_process(false)
	else:
		for checkpoint in [[0.2, "folding"], [0.95, "lid-edge"], [1.19, "lid-lowering"],
				[1.51, "lid-closed"], [1.88, "match-push"], [2.06, "handoff-box-clasp"],
				[2.14, "handoff-small-clasp"], [2.32, "case-long-grounded"], [2.48, "case-long-rising"],
				[2.64, "case-grip-approach"], [2.72, "case-grip-closed"], [2.88, "case-grip-lifting"],
				[3.11, "case-long-carried"]]:
			stage._process(float(checkpoint[0]) - stage.chapter_transition.elapsed)
			await _checkpoint(checkpoint[1])
		stage._process(Transition.DIALOGUE_AT + 0.01 - stage.chapter_transition.elapsed)
	_check(stage.chapter_dialogue.visible and stage.chapter_dialogue.page == 0 and stage.model.escort == null
		and stage.chapter_caption.modulate.a == 0.0 and stage.chapter_transition.elapsed == Transition.DIALOGUE_AT,
		"Portraits start after the pickup and before the player leap or chapter title")

func _read_dialogue() -> void:
	var dialogue := stage.chapter_dialogue
	stage._process(Dialogue.FADE_TIME * 0.5)
	_key(KEY_ENTER)
	_check(dialogue.page == 0, "An early press cannot skip the first page during its fade")
	var ink := dialogue.opacity
	stage._lose_focus()
	stage._process(1.0)
	_click_at(Vector2(550, 430))
	_key(KEY_ESCAPE)
	_check(dialogue.visible and dialogue.opacity == ink and dialogue.page == 0
		and stage.chapter_transition.elapsed == Transition.DIALOGUE_AT, "Focus loss freezes the dialogue animation and input")
	stage._gain_focus()
	_check(not sound or stage.chapter_audio.stream_paused, "Focus gain keeps the action audio paused while reading")
	stage._process(1.0)
	_check(dialogue.opacity == 1.0 and dialogue.page == 0 and stage.chapter_transition.elapsed == Transition.DIALOGUE_AT,
		"The first line waits for the reader")
	await _checkpoint("dialogue-traveler")
	_click_at(Vector2(550, 430))
	_key(KEY_ENTER)
	_check(dialogue.page == 1, "A mouse click turns one page even if Enter follows immediately")
	stage._process(0.25)
	await _checkpoint("dialogue-musician")
	_key(KEY_ENTER)
	_check(dialogue.page == 2, "Enter reveals the third line")
	stage._process(0.25)
	await _checkpoint("dialogue-destination")
	_click_at(Vector2(550, 430))
	stage._process(Dialogue.FADE_TIME * 0.5)
	_check(dialogue.visible and dialogue.opacity < 1.0 and stage.chapter_transition.elapsed == Transition.DIALOGUE_AT,
		"The portraits fade out over the same held suitcase shot")
	stage._process(Dialogue.FADE_TIME)
	_check(not dialogue.visible and not stage.chapter_audio.stream_paused and stage.chapter_transition.elapsed == Transition.DIALOGUE_AT,
		"The scene and audio resume from the held pose after the third line")

func _check_lift_motion() -> void:
	var cut := Transition.new()
	cut.seek(Transition.STAND_START)
	var grounded := cut._lift_pose()
	cut.seek(2.51)
	var rising := cut._lift_pose()
	cut.seek(Transition.STAND_END)
	var upright := cut._lift_pose()
	_check(is_equal_approx(grounded.lean, PI / 2.0) and rising.lean < grounded.lean and rising.lean > 0.0
		and grounded.base == rising.base and rising.base.is_equal_approx(upright.base),
		"The case rotates a quarter turn around a planted bottom edge")
	var lower := Vector3(0, 0, Transition.CASE_DEPTH)
	var upper := lower + Vector3(0, Transition.CASE_LENGTH, 0)
	var flat_edge := cut._case_point(upper, grounded.lean) - cut._case_point(lower, grounded.lean)
	var upright_edge := cut._case_point(upper, upright.lean) - cut._case_point(lower, upright.lean)
	var upper_right := upper + Vector3(Transition.CASE_WIDTH, 0, 0)
	var short_edge := cut._case_point(upper_right, upright.lean) - cut._case_point(upper, upright.lean)
	_check(absf(flat_edge.x) > 3.0 * absf(flat_edge.y) and upright_edge.is_equal_approx(Vector2(0, -194))
		and short_edge.is_equal_approx(Vector2(78, 0)), "The long edge turns vertical and the upright face is 78 by 194")
	_check((upright.base + cut._case_point(Transition.CASE_GRIP, 0.0)).is_equal_approx(upright.hand),
		"The grip meets the hand before the case leaves the ground")
	cut.seek(lerpf(Transition.STAND_END, Transition.GRIP_SETTLE, 0.5))
	var gripped := cut._lift_pose()
	_check(gripped.lift == 0.0 and gripped.base.is_equal_approx(gripped.ground),
		"The case sits on the ground for the grip before pickup starts")
	cut.seek(Transition.PICKUP_END)
	var carried := cut._lift_pose()
	_check(carried.base.y < upright.base.y and carried.ground == grounded.ground and carried.lift == 1.0
		and (carried.base + cut._case_point(Transition.CASE_GRIP, carried.lean).rotated(carried.swing)).is_equal_approx(carried.hand),
		"The case lifts away from its ground shadow and swings around the grip")
	var front_foot := Vector3(Transition.CASE_WIDTH * 0.5, 0, 0)
	var carried_foot: Vector2 = carried.base + cut._case_point(front_foot, carried.lean).rotated(carried.swing)
	_check(carried_foot.y < Transition.SIZE.y - 20.0, "The carried case stays fully inside the frame")
	cut.seek(3.23)
	var swinging := cut._lift_pose()
	var swing_grip: Vector2 = swinging.base + cut._case_point(Transition.CASE_GRIP, swinging.lean).rotated(swinging.swing)
	_check(not is_zero_approx(swinging.swing) and swing_grip.is_equal_approx(swinging.hand),
		"The swinging handle stays fixed at the grip point")
	cut.free()

func _check_handoff(preview: Model) -> void:
	_check(stage.arena.visible and stage.chapter_transition.visible and not stage.arena.acting
		and stage.chapter_transition.modulate.a > 0.0 and stage.chapter_transition.modulate.a < 1.0,
		"The live forest draws beneath the fading cutscene without a count-in yet")
	_check(preview.escort != null and preview.escort.traveler.x == 0.0 and preview.phase == 0.0
		and stage.chapter_transition.landing_foot.is_equal_approx(stage.arena.projection.to_screen(preview.position)),
		"The paper leap points at the frozen player's starting foot position")
	var equipped := preview.equipped
	_key(KEY_3)
	_key(KEY_SPACE)
	_click_at(Vector2(600, 400))
	_check(preview.equipped == equipped and preview.notes == 0 and not stage._live(), "Gameplay input waits until the blend ends")

func _play_battle() -> void:
	var game := stage.model
	var wave := 0
	var beat := 0
	for batch in range(1500):
		if game.state in [Model.State.WON, Model.State.LOST]:
			break
		for frame in range(8):
			if game.state == Model.State.CHOOSE and stage.cover.visible:
				_check(game.wave_data().spawns.size() == 13, "Only one interval after the first story wave")
				await _checkpoint("upgrade")
				_key(KEY_2)
				_check(game.wave == 1 and game.wave_data().spawns.size() == 20, "Second story wave uses five spawn groups")
			if game.wave != wave:
				wave = game.wave
				beat = 0
			var nearest: Model.Monster
			var distance := INF
			for monster in game.monsters:
				var to_lamp := monster.position.distance_to(Model.LAMP)
				if monster.velocity.length() < 92.0 and to_lamp < distance:
					nearest = monster
					distance = to_lamp
			if nearest != null and stage._live():
				var desired := nearest.position.move_toward(Model.LAMP, 85.0)
				var walk := (desired - game.position) / maxf(13.0, desired.distance_to(game.position))
				game.position += walk.limit_length() * Model.PLAYER_SPEED * Model.STEP
				if game.phase + 0.000001 >= beat * Model.BEAT:
					var aim := game.position.direction_to(nearest.position)
					if aim.dot(Model.LAMP.direction_to(nearest.position)) > 0.5:
						var instrument := 1 if game.position.distance_to(nearest.position) < 192.0 else 0
						stage._equip(instrument)
						_shoot(nearest.position)
					beat += 1
			elif game.phase + 0.000001 >= beat * Model.BEAT:
				beat += 1
			_ticks(1)
		await process_frame
	for index in range(80):
		if stage.cover.visible:
			break
		_ticks(1)
		await process_frame

func _checkpoint(name: String) -> void:
	await process_frame
	if capture:
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		var viewport := "%dx%d" % [frame.get_width(), frame.get_height()]
		_check(frame.save_jpg("res://build/story-%s-%s.jpg" % [viewport, name], 0.94) == OK, "Captured " + name)
		print("CAPTURE ", name, " ", viewport)

func _ticks(count: int) -> void:
	for index in range(count):
		stage._process(Model.STEP)

func _shoot(at: Vector2) -> void:
	stage._reset_clock()
	_click_at(stage.arena.get_global_transform_with_canvas() * stage.arena.projection.to_screen(at))

func _button(value: String) -> Button:
	for child in stage.cover_copy.get_children():
		if child is Button and child.text == value:
			return child
	return null

func _click(button: Button) -> void:
	_check(button != null, "Button exists")
	if button != null:
		_click_at(button.get_global_transform_with_canvas() * (button.size * 0.5))

func _click_at(point: Vector2) -> void:
	for down in [true, false]:
		var pointer := InputEventMouseButton.new()
		pointer.position = point
		pointer.global_position = point
		pointer.button_index = MOUSE_BUTTON_LEFT
		pointer.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		pointer.pressed = down
		root.push_input(pointer, true)

func _key(code: Key) -> void:
	for down in [true, false]:
		var input := InputEventKey.new()
		input.keycode = code
		input.physical_keycode = code
		input.pressed = down
		root.push_input(input, true)

func _check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
