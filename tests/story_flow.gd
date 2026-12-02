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
var capture_dir := "res://build"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
	_check_lift_motion()
	_check_subtitle_art()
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
	_check(is_equal_approx(game.instrument(0).width, 22.0) and is_equal_approx(game.cooldown(2), 0.90),
		"The chapter one tutorial uses the story profile")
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
	_ticks(8)
	var cooldown_left := clampf((game.ready_at[2] - game.time) / 0.90, 0.0, 1.0)
	_check(cooldown_left > 0.0 and is_equal_approx(stage.transfer_progress[2].size.x, 71.0 * cooldown_left),
		"The instrument HUD displays the story bell cooldown")
	_ticks(77)
	_check(stage.tutorial == null and stage.model.lamps == 3 and stage.model.wave_count() == 2, "Bells complete training and light all three lamps")
	_check(not stage.lesson_sign.visible and stage.wave_counter.visible and stage.score_label.visible,
		"Combat hides the practice sign and restores regular stats")
	_check(stage.model.wave_data().spawns.size() == 13, "Story uses the first four spawn groups")

	_ticks(265)
	stage.model.spawn(Model.LAMP, 0)
	_ticks(1)
	_check(stage.model.lamps == 2, "One contact leaves two lamps burning")
	if capture:
		await _checkpoint("one-lamp-out")
	for index in range(2):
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
	_click(_button("无尽模式"))
	_key(KEY_2)
	_key(KEY_ENTER)
	_check(stage.mode == Stage.Mode.ENDLESS and stage.endless != null, "Mouse opens the independent endless map")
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
		print("PASS story entrances, five lessons, retries, two waves, chapter transition and endless entry. Audio driver: ", AudioServer.get_driver_name())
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
	_check(not stage.wave_heading.visible, "The old chapter heading is hidden at the start of the cutscene")
	_check(stage.chapter_audio.playing == sound, "The opening cue respects the sound setting")
	_check(is_equal_approx(stage.chapter_audio.stream.get_length(), Transition.END), "Box and curtain cues match the opening shot")
	_ticks(15)
	_click(next)
	_key(KEY_3)
	_key(KEY_SPACE)
	var stamp := stage.chapter_transition.elapsed
	stage._lose_focus()
	_ticks(20)
	_check(stage.chapter_transition.elapsed == stamp and stage.chapter_suspended, "The opening freezes on focus loss")
	_check(not sound or stage.chapter_audio.stream_paused, "The opening audio freezes on focus loss")
	stage._gain_focus()
	_ticks(1)
	_check(stage.chapter_transition.elapsed > stamp and not stage.chapter_audio.stream_paused, "Focus gain resumes the opening")
	var preview: Model
	if skip:
		_key(KEY_ESCAPE)
	elif "--skip-curtain" in OS.get_cmdline_user_args():
		stage._process(Transition.REVEAL_START - stage.chapter_transition.elapsed)
		_check(not stage.chapter_dialogue.visible, "The curtain can be skipped during the box sequence")
		_key(KEY_ESCAPE)
	else:
		await _reach_dialogue()
		if skip_dialogue:
			_key(KEY_ESCAPE)
		else:
			await _read_dialogue()
			if stage.chapter_view == Stage.ChapterView.TRANSITION:
				stage._process(0.15)
				_check(stage.model.escort == null, "The forest model waits until the foreground pine covers the cut")
				await _checkpoint("pine-entering")
				stage._process(0.43)
				preview = stage.model
				_check_handoff(preview)
				await _checkpoint("handoff-forest")
				if late_skip:
					stage._lose_focus()
					_ticks(20)
					_key(KEY_ESCAPE)
					_check(is_equal_approx(stage.chapter_dialogue.age, 0.58) and stage.chapter_suspended,
						"Focus loss freezes the forest handoff and blocks skip input")
					stage._gain_focus()
					_key(KEY_ESCAPE)
				elif real_time:
					var started := Time.get_ticks_msec()
					stage.set_process(true)
					while stage.chapter_view == Stage.ChapterView.TRANSITION and Time.get_ticks_msec() - started < 1600:
						await process_frame
					stage.set_process(false)
					_check(Time.get_ticks_msec() - started < 900, "The forest handoff finishes in real time")
				else:
					stage._process(Dialogue.FOREST_WIPE_END + 0.12 - stage.chapter_dialogue.age)
					_check(stage.model.position == preview.escort.traveler + Vector2(-68, 45)
						and not stage.wave_heading.visible and stage.model.phase == 0.0,
						"The musician is already in the starting position as the HUD begins to fade in")
					await _checkpoint("handoff-hud")
					stage._process(0.12)
					_check(not stage._live() and not stage.wave_heading.visible and stage.model.phase == 0.0,
						"The forest stands still while the game HUD fades in")
					stage._process(Dialogue.HANDOFF_TIME + 0.01 - stage.chapter_dialogue.age)
	_check(stage.chapter_view == Stage.ChapterView.NONE and not stage.chapter_audio.playing
		and not stage.chapter_dialogue.visible
		and stage.model.escort != null and stage.model.escort.traveler.x == 0.0 and stage.model.state == Model.State.PREPARE
		and stage.model.phase < Model.BEAT and stage.model.position == stage.model.escort.traveler + Vector2(-68, 45),
		"Cutscene finish and skip both start the escort with the same count-in")
	_check(preview == null or stage.model == preview, "The forest model stays in place when the ceremony ends")
	_check([game.position, game.phase, game.notes, game.equipped, game.lamps] == before, "The cutscene leaves the completed battle frozen")
	await _checkpoint("escort-start")

func _reach_dialogue() -> void:
	if real_time:
		var started := Time.get_ticks_msec()
		stage.set_process(true)
		while not stage.chapter_dialogue.visible and Time.get_ticks_msec() - started < 4550:
			await process_frame
		stage.set_process(false)
	else:
		for checkpoint in [[0.2, "folding"], [1.19, "lid-lowering"], [1.54, "lid-closed"],
				[1.89, "curtain-entering"], [2.08, "curtain-cut"], [2.37, "curtain-opening"],
				[2.61, "case-rising"], [2.72, "case-grip-closed"], [2.88, "case-lifting"],
				[3.13, "case-carried"]]:
			stage._process(float(checkpoint[0]) - stage.chapter_transition.elapsed)
			await _checkpoint(checkpoint[1])
		stage._process(Transition.END + 0.01 - stage.chapter_transition.elapsed)
	_check(stage.chapter_dialogue.visible and stage.chapter_dialogue.shot == Dialogue.Shot.TRAVELER_LINE
		and stage.model.escort == null and not stage.chapter_audio.playing
		and not stage.wave_heading.visible and stage.chapter_transition.elapsed == Transition.END,
		"The first subtitle starts over the held case without starting the escort")

func _read_dialogue() -> void:
	var dialogue := stage.chapter_dialogue
	_key(KEY_ENTER)
	_check(dialogue.shot == Dialogue.Shot.TRAVELER_LINE, "The held activation cannot skip the first subtitle")
	stage._process(0.10)
	var age := dialogue.age
	stage._lose_focus()
	stage._process(1.0)
	_click_at(Vector2(550, 430))
	_key(KEY_ESCAPE)
	_check(dialogue.age == age and dialogue.shot == Dialogue.Shot.TRAVELER_LINE,
		"Focus loss freezes dialogue and input")
	stage._gain_focus()
	stage._process(1.0)
	_check(dialogue.shot == Dialogue.Shot.TRAVELER_LINE and stage.chapter_transition.elapsed == Transition.END,
		"The first subtitle waits for the reader")
	await _checkpoint("dialogue-traveler")
	_click_at(Vector2(550, 430))
	_key(KEY_ENTER)
	_check(dialogue.shot == Dialogue.Shot.MOON_FLIGHT and dialogue.age == 0.0 and stage.chapter_audio.playing == sound,
		"Clicking once starts the wing cue and blocks duplicate advancement")
	stage._process(0.41)
	var wing_age := dialogue.age
	stage._lose_focus()
	stage._process(1.0)
	_check(dialogue.age == wing_age and (not sound or stage.chapter_audio.stream_paused),
		"The wing motion and sound stop together on focus loss")
	stage._gain_focus()
	await _checkpoint("moon-climax")
	if "--skip-crow" in OS.get_cmdline_user_args():
		_key(KEY_ESCAPE)
		return
	stage._process(0.42)
	_click_at(Vector2(550, 430))
	_check(dialogue.shot == Dialogue.Shot.MOON_FLIGHT, "The wing shot blocks clicks throughout the cut")
	await _checkpoint("moon-cleared")
	stage._process(Dialogue.CROW_TIME)
	stage._process(0.30)
	_check(dialogue.shot == Dialogue.Shot.MUSICIAN_LINE, "The moon cut settles on the musician's subtitle")
	await _checkpoint("dialogue-musician")
	_key(KEY_ENTER)
	_check(dialogue.shot == Dialogue.Shot.TOWN_REVEAL and stage.chapter_audio.playing == sound,
		"Enter starts the town reveal and its own cue")
	stage._process(Dialogue.REFLECTION_START)
	await _checkpoint("town-clasp")
	stage._process(0.18)
	await _checkpoint("town-reflection")
	stage._process(Dialogue.TOWN_TIME)
	stage._process(0.30)
	_check(dialogue.shot == Dialogue.Shot.TOWN_LINE, "The wide town shot holds the last line")
	await _checkpoint("dialogue-destination")
	_click_at(Vector2(550, 430))
	_key(KEY_ENTER)
	_check(dialogue.shot == Dialogue.Shot.FOREST_HANDOFF and dialogue.age == 0.0 and stage.model.escort == null,
		"The last line starts a single forest handoff")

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
	cut.seek(Transition.END)
	var swinging := cut._lift_pose()
	var swing_grip: Vector2 = swinging.base + cut._case_point(Transition.CASE_GRIP, swinging.lean).rotated(swinging.swing)
	_check(not is_zero_approx(swinging.swing) and swing_grip.is_equal_approx(swinging.hand),
		"The swinging handle stays fixed at the grip point")
	var plate: Rect2 = swinging.plate
	var view := cut._lift_view(swinging)
	var projected_case_bottom: Vector2 = view * (swinging.base + cut._case_point(front_foot, swinging.lean).rotated(swinging.swing))
	_check((view * plate.position).length() < 0.1
		and (view * Vector2(plate.end.x, plate.position.y)).distance_to(Vector2(Transition.SIZE.x, 0.0)) < 0.1
		and projected_case_bottom.y < Transition.SIZE.y - 30.0, "The held pose keeps the full hat and case in the frame")
	cut.clasp_push = 1.0
	var clasp: Vector2 = swinging.base + cut._case_point(Transition.CASE_CLASP, swinging.lean).rotated(swinging.swing)
	_check((cut._lift_view(swinging) * clasp).is_equal_approx(Transition.CLASP_LIGHT), "The clasp reaches the match-cut anchor")
	cut.free()

func _check_subtitle_art() -> void:
	for cue in Dialogue.LINES:
		for line: String in cue:
			for index in range(line.length()):
				_check(Dialogue.SUBTITLE_FONT.has_char(line.unicode_at(index)), "The offline subtitle font contains " + line[index])
	var dialogue := Dialogue.new()
	var view := dialogue._town_framing(Dialogue.REFLECTION_START)
	_check((view.position + view.size * Dialogue.REFLECTION_FOCUS).is_equal_approx(Transition.CLASP_LIGHT),
		"The water reflection begins at the same anchor as the clasp")
	dialogue.free()

func _check_handoff(preview: Model) -> void:
	_check(stage.arena.visible and stage.chapter_transition.visible and not stage.arena.acting
		and stage.chapter_transition.forest_ready and not stage.wave_heading.visible,
		"The forest is ready behind the pine wipe with no chapter caption")
	_check(preview.escort != null and preview.escort.traveler.x == 0.0 and preview.phase == 0.0
		and preview.position == preview.escort.traveler + Vector2(-68, 45),
		"Both characters are at their real starting positions before the count-in")
	var equipped := preview.equipped
	_key(KEY_3)
	_key(KEY_SPACE)
	_click_at(Vector2(600, 400))
	_check(preview.equipped == equipped and preview.notes == 0 and not stage._live(), "Gameplay input waits until the blend ends")

func _play_battle() -> void:
	var game := stage.model
	_check(is_equal_approx(game.instrument(2).reach, 170.0), "The story battle loads the same profile after the tutorial")
	var wave := 0
	var beat := 0
	var captured := {}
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
			if capture:
				var art_checkpoint := ""
				if game.state == Model.State.PREPARE and game.phase >= 1.15:
					art_checkpoint = "wave-%d-scenery" % (wave + 1)
				elif wave == 1 and game.state == Model.State.FIGHT and game.incoming(0.66).size() >= 4:
					art_checkpoint = "wave-2-warning"
				if not art_checkpoint.is_empty() and not captured.has(art_checkpoint):
					captured[art_checkpoint] = true
					await _checkpoint(art_checkpoint)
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
		var file := capture_dir.path_join("story-%s-%s.jpg" % [viewport, name])
		_check(frame.save_jpg(file, 0.94) == OK, "Captured " + name)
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
