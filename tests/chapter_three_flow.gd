extends SceneTree

const Scene = preload("res://stage.tscn")
const Stage = preload("res://stage.gd")
const Run = preload("res://town_rehearsal.gd")
const PavilionArt = preload("res://rehearsal_art.gd")
const Model = preload("res://stage_model.gd")
const Boss = preload("res://curtain_boss.gd")

var stage: Stage
var run: Run
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()
var sound := "--sound" in OS.get_cmdline_user_args()
var capture_dir := "res://build"

func _initialize() -> void:
	call_deferred("_check_chapter")

func _check_chapter() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
	stage = Scene.instantiate() as Stage
	stage.settings_path = ""
	stage.progress_path = "user://rehearsal-qa-%d.cfg" % OS.get_process_id()
	var history := ConfigFile.new()
	history.set_value("story", "cleared_chapters", [1, 2])
	history.set_value("story", "test_preserved_value", 7)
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
	_walk_to(Run.VENUES[Run.Venue.TEA])
	_key(KEY_ENTER)
	_until(2.0 * Model.BEAT)
	_check(run.state == Run.State.DEMO, "The first listening round is underway")
	_wait_for(Run.State.RESPONSE, 180)
	_key(KEY_ESCAPE)
	_click(_find_button(stage.cover_copy, "返回主菜单"))
	_click(_find_button(stage.cover_copy, "结束本局"))
	_check(stage.rehearsal == null and not stage._tea_demo_seen, "Leaving midway through the demo does not mark it complete")
	var interrupted := ConfigFile.new()
	_check(interrupted.load(stage.progress_path) == OK and not interrupted.get_value("story", "tea_demo_seen", false),
		"An interrupted demo does not set the saved flag")
	stage._start_rehearsal()
	run = stage.rehearsal
	stage.preferences.keys[4] = KEY_J
	stage.preferences.keys[5] = KEY_F
	var mixed := await _play_arrangement([2, 1, 0], true)
	_check(stage._chapter_cleared == [1, 2, 3], "The completed performance saves chapter three at reveal")
	var restored := ConfigFile.new()
	_check(restored.load(stage.progress_path) == OK and restored.get_value("story", "cleared_chapters") == [1, 2, 3]
		and restored.get_value("story", "tea_demo_seen", false)
		and restored.get_value("story", "test_preserved_value", 0) == 7, "Persist the clear and demo flag alongside existing progress")
	await _check_boss_reveal(true)
	_click(_find_button(stage.cover_copy, "重玩第三关"))
	run = stage.rehearsal
	_check(stage.boss == null and not run.recruited and run.lanterns == 0 and run.picks.is_empty() and run.tea_demo_seen,
		"Replay resets the gathering and remembers the completed demo")
	for beat in [0, 2, 5]:
		_check(run.outro_note(beat).x < 0, "Replay clears all three notes from the earlier venues")
	_reveal_from_bow()
	await _check_boss_reveal(false)
	_key(KEY_ESCAPE)
	_check(stage.boss == null and stage.model.state == Model.State.READY and stage._chapter_cleared == [1, 2, 3],
		"Declining with Escape returns to the title and retains the chapter-three clear")
	_check(restored.load(stage.progress_path) == OK and restored.get_value("story", "cleared_chapters") == [1, 2, 3],
		"Declining never records chapter four")
	_reveal_from_bow()
	await _check_boss_reveal(false)
	_click(_find_button(stage.cover_copy, "返回主菜单"))
	_check(stage.boss == null and stage.model.state == Model.State.READY, "The confirmation's return button declines the fight")
	_reveal_from_bow()
	await _check_boss_reveal(false)
	_click(_find_button(stage.cover_copy, "挑战空面伶"))
	_check(stage.boss.phase == Boss.Phase.AWAIT_CHALLENGE and stage._boss_guide_page == 0,
		"The first story challenge opens the illustrated guide")
	_click(_find_button(stage.cover_copy, "跳过教学"))
	_check(stage.boss.phase == Boss.Phase.READY and stage.boss.position == Boss.START and stage.boss.age == 0.0,
		"Skipping the first guide starts a fresh count-in without replaying the reveal")
	stage._start_rehearsal()
	run = stage.rehearsal
	var alternate := await _play_arrangement([0, 2, 1], false)
	_check(mixed != alternate and mixed.size() == 10 and alternate.size() == 10,
		"The earlier instruments change the outro while the live finale picks stay the same")
	await _check_boss_reveal(false)
	if "--through-boss" in OS.get_cmdline_user_args() and stage.boss != null:
		_key(KEY_ENTER)
		var final_fight := stage.boss
		_check(final_fight.phase == Boss.Phase.READY and final_fight.age == 0.0, "Enter confirms the focused challenge")
		for index in range(floori(Boss.READY_TIME / Model.STEP)):
			stage._process_boss(Model.STEP)
		_check(final_fight.phase == Boss.Phase.READY, "The first sweep waits the full two beats after confirmation")
		stage._process_boss(Model.STEP)
		_check(final_fight.phase == Boss.Phase.MASK and final_fight.action == Boss.Action.ENTER,
			"The entrance begins after the two-beat count-in")
		_key(stage.preferences.keys[5])
		var dodge_at := -INF
		var stand := Boss.START
		for index in range(5400):
			if final_fight.attack == Boss.Attack.PAPER and final_fight.action == Boss.Action.WINDUP \
					and final_fight.time >= final_fight.attack_at + Boss.PAPER_LOCK and dodge_at != final_fight.attack_at:
				dodge_at = final_fight.attack_at
				var origin := final_fight.paper_origin
				var distance := maxf(115.0, final_fight.position.distance_to(origin))
				stand = origin + final_fight.paper_aim.rotated(Boss.PAPER_SPREAD * 0.5) * distance
				if not Boss.PLAY_AREA.has_point(stand):
					stand = origin + final_fight.paper_aim.rotated(-Boss.PAPER_SPREAD * 0.5) * distance
			elif final_fight.attack == Boss.Attack.SWEEP and final_fight.sweep_locked and final_fight.action == Boss.Action.WINDUP \
					and dodge_at != final_fight.attack_at:
				dodge_at = final_fight.attack_at
				stand = final_fight.sweep_origin + final_fight.sweep_direction * 176.0
				if not Boss.PLAY_AREA.has_point(stand):
					for side: float in [-1.0, 1.0]:
						var flank := final_fight.sweep_origin + final_fight.sweep_direction.rotated(side * 1.9) * 128.0
						if Boss.PLAY_AREA.has_point(flank):
							stand = flank
							break
			stand = stand.clamp(Boss.PLAY_AREA.position, Boss.PLAY_AREA.end)
			if final_fight.vulnerable(final_fight.time):
				stage._reset_clock()
				stage.model.aim = final_fight.position.direction_to(final_fight.weak_point())
				_key(stage.preferences.keys[4])
			var movement := ((stand - final_fight.position) / (Model.PLAYER_SPEED * Model.STEP)).limit_length()
			final_fight.tick(Model.STEP, movement)
			stage._process_boss(0.0)
			if final_fight.phase == Boss.Phase.WON:
				break
		_check(stage._chapter_cleared == [1, 2, 3, 4] and stage.model.state == Model.State.WON,
			"The chapter-three challenge leads through the complete boss fight")
		_check(stage.chapter_view == Stage.ChapterView.FINALE and not stage.cover.visible, "Victory leads to the ending automatically")
		_key(KEY_ESCAPE)
		_check(stage.chapter_view == Stage.ChapterView.NONE and stage.cover.visible and stage._chapter_cleared == [1, 2, 3, 4],
			"Skipping the ending keeps the final clear and opens the result")
		_click(_find_button(stage.cover_copy, "返回选关"))
		_click(_find_button(stage.cover_copy, "返回"))
	else:
		_click(_find_button(stage.cover_copy, "返回主菜单"))
	_check(stage.rehearsal == null and stage.arena.rehearsal == null and stage.model.state == Model.State.READY, "Result returns to the normal title")
	var progress_path := stage.progress_path
	restored.set_value("story", "cleared_chapters", [1, 2])
	var legacy := ConfigFile.new()
	legacy.set_value("story", "cleared_chapters", [1, 2, 3])
	for progress in [restored, legacy]:
		stage.free()
		_check(progress.save(progress_path) == OK, "Create the progress fixture for a fresh launch")
		stage = Scene.instantiate() as Stage
		stage.settings_path = ""
		stage.progress_path = progress_path
		root.add_child(stage)
		stage.set_process(false)
		stage._start_rehearsal()
		run = stage.rehearsal
		_walk_to(Run.VENUES[Run.Venue.TEA])
		_key(KEY_ENTER)
		_check(run.state == Run.State.RESPONSE, "A demo flag or a legacy chapter-three clear skips the demo after launch")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(progress_path))
	if failures == 0:
		print("PASS chapter three: two finales, automatic reveal, frozen confirmation and chapter save. Driver: ", AudioServer.get_driver_name())
	quit(1 if failures else 0)

func _reveal_from_bow() -> void:
	stage._start_rehearsal()
	run = stage.rehearsal
	run.state = Run.State.BOW
	run.lanterns = 8
	run.clock = Run.BOW_TIME
	_tick(Vector2.ZERO)

func _check_boss_reveal(check_inputs: bool) -> void:
	var reveal := stage.boss
	_check(reveal != null and reveal.phase == Boss.Phase.REVEAL and reveal.position == Boss.START
		and stage.rehearsal == null and not stage.cover.visible and not stage.rehearsal_panel.visible,
		"The bow automatically starts a clean boss reveal")
	if reveal == null:
		return
	if check_inputs:
		await _frame("boss-curtain-closed")
		stage._process_boss(0.1)
		_click_at(Vector2(450, 538))
		_key(KEY_ENTER)
		_check(reveal.phase == Boss.Phase.REVEAL and not stage.cover.visible, "Clicks and Enter cannot skip the reveal")
		var paused_at := reveal.age
		stage._lose_focus()
		stage._process_boss(0.1)
		_check(stage.paused and reveal.age == paused_at and not stage.boss_wipe.playing,
			"Losing focus before the pull freezes the closed reveal without firing the curtain cue")
		stage._gain_focus()
		_click(_find_button(stage.cover_copy, "继续"))
		stage._process_boss(0.1)
		_check(not stage.paused and reveal.age > paused_at and reveal.phase == Boss.Phase.REVEAL, "Continue resumes the same reveal")
		for index in range(3):
			stage._process_boss(0.1)
		await _frame("boss-curtain-opening")
		for index in range(ceili(Boss.CURTAIN_PULL_TIME / Model.STEP) + 1):
			if reveal.age >= Boss.CURTAIN_PULL_TIME:
				break
			stage._process_boss(Model.STEP)
		_check(not sound or stage.boss_wipe.playing, "The curtain sounds when the performer pulls outward")
		paused_at = reveal.age
		stage._lose_focus()
		stage._process_boss(0.1)
		_check(stage.paused and reveal.age == paused_at and (not sound or stage.boss_wipe.stream_paused),
			"Losing focus during the pull freezes the cue and the hands")
		stage._gain_focus()
		_click(_find_button(stage.cover_copy, "继续"))
	for index in range(ceili(Boss.INTRO_TIME / 0.1) + 1):
		stage._process_boss(0.1)
	_check(reveal.phase == Boss.Phase.AWAIT_CHALLENGE and stage.cover.visible, "The question appears after the curtain clears")
	if not check_inputs:
		await process_frame
		return
	await _frame("boss-challenge")
	var at := reveal.time
	var attack := stage.preferences.keys[4]
	var held_enter := InputEventKey.new()
	held_enter.keycode = KEY_ENTER
	held_enter.physical_keycode = KEY_ENTER
	held_enter.pressed = true
	held_enter.echo = true
	root.push_input(held_enter, true)
	_click_at(Vector2(840, 570))
	_key(attack)
	for index in range(100):
		reveal.tick(0.1, Vector2.RIGHT)
		stage._process_boss(0.1)
	_check(reveal.phase == Boss.Phase.AWAIT_CHALLENGE and reveal.time == at and reveal.age == 0.0
		and reveal.position == Boss.START and reveal.stamina == 3 and reveal.folds == 0,
		"After ten seconds, movement, attack and repeated Enter still leave the fight untouched")

func _play_arrangement(reprise_voices: Array[int], check_inputs: bool) -> Array[Vector2i]:
	var voices := [0, 1, 2]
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
		_check(run.state == Run.State.DEMO and run.clock == start_clock and run.picks.is_empty(),
			"Left-click starts the first demo without filling a note")
		await _frame("tea-demo-first")
		var heard: Array[Vector2i] = []
		for index in range(480):
			run.tick(Model.STEP, Vector2.ZERO)
			if run.state == Run.State.DEMO:
				heard.append_array(run.notes)
			stage._process_rehearsal(0.0)
			if run.state == Run.State.RESPONSE:
				break
		var clap := Vector2i(Run.Voice.CLAPPER, 0)
		_check(heard == [clap, clap, clap] and run.state == Run.State.RESPONSE and run.clock < Model.STEP
			and not run.tea_demo_seen and not stage._tea_demo_seen,
			"The traveler demonstrates the three hits once, then leaves the fourth beat to the player")
	else:
		_key(KEY_ENTER)
		_check(run.state == Run.State.RESPONSE and run.clock == -Model.BEAT, "Replaying the tea house immediately opens the live score")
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
		_check(run.next_open_beat(run.clock) == 3 and Run.beat_slot(run.clock, 4) < 0,
			"The preview ring can identify the upcoming note before it accepts input")
		await _frame("tea-response-approach")
		_click_chart_space(Vector2(-42, 140))
		_check(run.picks.is_empty() and run.stamped_slot == -1 and run.message == "等「接」亮起", "An offbeat click outside the chart cannot stamp a note")
		_until(4.0 * Model.BEAT + 0.025)
		_check(run.state == Run.State.RESPONSE and run.picks.is_empty() and not run.tea_demo_seen,
			"A missed first attempt continues with another live phrase")
	_key(KEY_F)
	_until((7.0 if check_inputs else 3.0) * Model.BEAT - 0.075)
	_check(Run.beat_slot(run.clock, 4) == 3, "The target enters its shared visual and input window")
	if check_inputs:
		_click(stage.rehearsal_panel)
	else:
		_key(KEY_J)
	_check(run.picks.get(3) == 0, "A chart click or the remapped key plays pipa inside the early window")
	if check_inputs:
		var demo_progress := ConfigFile.new()
		_check(demo_progress.load(stage.progress_path) == OK and demo_progress.get_value("story", "tea_demo_seen", false)
			and demo_progress.get_value("story", "cleared_chapters") == [1, 2],
			"The first accepted note saves the tutorial without clearing the chapter")
	_wait_for(Run.State.STREET, 170)
	_check(run.stop == 1 and not run.recruited, "The tea house teaches the cue and does not recruit a member")
	_walk_to(Vector2(4810, 80))
	_walk_to(Vector2(5120, 14))
	_walk_to(Run.VENUES[1])
	_check(run.companions[0].distance_to(run.position) < 123.0, "The traveler follows the corner through the street")
	if check_inputs:
		await _frame("inn-street")
		_click_at(Vector2(610, 380))
	else:
		_key(KEY_ENTER)
	_check(run.state == Run.State.RESPONSE and run.clock == -Model.BEAT, "The inn starts directly in live response")
	_until(0.0)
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
		_until(9.0 * Model.BEAT - 2.0 * Model.STEP)
		for index in range(6):
			run.tick(Model.STEP, Vector2.ZERO)
			_check(run.notes.is_empty(), "An already stamped player note stays silent in the retry")
			stage._process_rehearsal(0.0)
	_until((15.0 if check_inputs else 7.0) * Model.BEAT)
	_choose(reprise_voices[0])
	if check_inputs:
		_click_chart_space(Vector2(chart.size.x * 0.5, chart.size.y + 80))
		_check(run.picks.get(7) == reprise_voices[0], "A timed click below the chart counts")
	else:
		_key(KEY_J)
	_wait_for(Run.State.STREET, 170)
	_check(run.recruited and run.stop == Run.Venue.ALLEY and run.picks.is_empty(), "The drummer joins once after the inn phrase")
	_start_station_phrase(check_inputs)
	_check(run.chart().find(Run.Voice.OPEN) == 1 and run.chart()[2] == Run.Voice.OPEN,
		"The alley gives the player two consecutive beats")
	_fill(1, reprise_voices[1], check_inputs)
	_fill(2, voices[2], check_inputs)
	_check(run.picks.get(1) == reprise_voices[1] and run.picks.get(2) == voices[2],
		"Both consecutive alley beats accept input")
	if check_inputs:
		await _frame("alley-score")
	_fill(5, voices[2], check_inputs)
	_fill(7, voices[0], check_inputs)
	_wait_for(Run.State.STREET, 170)
	_check(run.stop == Run.Venue.STONE_LAMP and run.picks.is_empty(), "The alley leads to the stone lamp with no filled slots carried over")
	var alley_mark := run.position
	_tick(Vector2.RIGHT)
	_check(run.position.x > alley_mark.x and run.moving and not stage.rehearsal_panel.visible,
		"Street movement resumes and the score closes after the alley")
	_start_station_phrase(check_inputs)
	var echo_notes: Array[Vector2i] = []
	for index in range(80):
		run.tick(Model.STEP, Vector2.ZERO)
		echo_notes.append_array(run.notes)
		stage._process_rehearsal(0.0)
		if not echo_notes.is_empty():
			break
	_check(echo_notes == [Vector2i(reprise_voices[1], 65)], "The stone lamp echoes the exact alley timbre and pitch")
	if check_inputs:
		await _frame("street-echo")
	_fill(1, voices[0], check_inputs)
	_fill(3, voices[2], check_inputs)
	_fill(5, reprise_voices[2], check_inputs)
	if check_inputs:
		var mark := run.position
		_until(8.0 * Model.BEAT + 0.18)
		_check(run.state == Run.State.RESPONSE and run.picks.size() == 3 and run.position == mark,
			"A missed stone lamp beat keeps the filled slots and the same standing mark")
		var before := run.clock
		stage._lose_focus()
		stage._process(0.25)
		_click_at(Vector2(225, 348))
		_check(stage.paused and run.clock == before and run.picks.size() == 3,
			"Losing focus freezes the stone lamp phrase and prevents input")
		_key(KEY_ESCAPE)
		await _frame("stone-lamp-retry")
		_fill(15, voices[1], true)
		_check(run.picks.get(7) == voices[1], "The remaining beat can be filled in the next cycle")
	else:
		_fill(7, voices[1], false)
	_wait_for(Run.State.STREET, 170)
	_check(run.stop == Run.Venue.STAGE and run.picks.is_empty() and not run.can_interact(),
		"The finale is available after walking from the stone lamp to the stage")
	_walk_to(Vector2(7120, Run.street_y(7120) + 28.0))
	_walk_to(Run.VENUES[Run.Venue.STAGE])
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
	var opening_notes: Array[Vector2i] = []
	var light_steps: Array[int] = []
	for index in range(340):
		run.tick(Model.STEP, Vector2.ZERO)
		opening_notes.append_array(run.notes)
		var count_in_note := run.state == Run.State.COUNT_IN and not run.notes.is_empty()
		if count_in_note:
			light_steps.append(run.lanterns)
		stage._process_rehearsal(0.0)
		if capture and check_inputs and count_in_note and run.lanterns == 3:
			await _frame("pavilion-count-in")
		if index == 0:
			var floor_y := stage.arena.projection.to_screen(run.destination()).y
			var roof := PavilionArt.PAVILION_BOUNDS.position.y
			var apron := PavilionArt.PAVILION_BOUNDS.end.y
			_check(floor_y + roof > chart.end.y and floor_y + apron < Stage.SIZE.y,
				"The lantern canopy and the entire platform fit below the chart")
		if run.state == Run.State.RESPONSE:
			break
	var clap := Vector2i(Run.Voice.CLAPPER, 0)
	var drum := Vector2i(Run.Voice.DRUM, 0)
	_check(opening_notes == [clap, clap, clap, clap, drum] and light_steps == [1, 2, 3, 4]
		and run.state == Run.State.RESPONSE and run.clock < Model.STEP, "Four pickup beats light four lanterns and lead straight into the live score")
	_check(run.state == Run.State.RESPONSE and run.lanterns == 4 and stage.transfer[0].visible
		and stage.transfer[0].get_rect().end.y < chart.position.y, "The final response exposes the instrument plaques above the score")
	if check_inputs:
		await _frame("performance-chart")
		_until(Model.BEAT)
		_click(stage.transfer[voices[2]])
		_check(stage.model.equipped == voices[2] and run.picks.is_empty() and run.lanterns == 4,
			"A finale plaque click only switches instruments even on an open beat")
	_fill(1, voices[2], check_inputs)
	_check(run.lanterns == 5, "The first live response lights lantern five")
	_fill(3, voices[1], check_inputs)
	_check(run.lanterns == 6, "The second live response lights lantern six")
	if check_inputs:
		_until(8.0 * Model.BEAT + 0.2)
		_check(run.state == Run.State.RESPONSE and run.picks.size() == 2 and run.lanterns == 6,
			"Missing the last live response keeps the first two lights and lets the player retry")
	_fill(15 if check_inputs else 7, voices[0], check_inputs)
	_check(run.lanterns == 7 and run.state == Run.State.RESPONSE, "The last live response leaves one light for the outro")
	if check_inputs:
		_check(stage._chapter_cleared == [1, 2], "The chapter is not saved before the outro and bow")
	var outro: Array[Vector2i] = []
	var outro_beats: Array[int] = []
	var last_lantern_at := -1.0
	var saw_lit_bow := false
	var curtain_covered_stage := false
	var checked_outro_pause := false
	for index in range(880):
		run.tick(Model.STEP, Vector2.ZERO)
		if run.state == Run.State.OUTRO:
			var beat := roundi(run.clock / Model.BEAT)
			var played := not run.notes.is_empty()
			for _note in run.notes:
				outro_beats.append(beat)
			outro.append_array(run.notes)
			if run.lanterns == 8 and last_lantern_at < 0.0:
				last_lantern_at = run.clock
			if check_inputs and not checked_outro_pause and run.clock >= 0.28:
				checked_outro_pause = true
				stage._lose_focus()
				var paused_clock := run.clock
				stage._process(0.40)
				_check(stage.paused and run.clock == paused_clock and run.lanterns == 7,
					"Focus loss between reprise notes freezes the outro")
				_key(KEY_ESCAPE)
			if capture and check_inputs and played and beat in [0, 2, 5]:
				stage._process_rehearsal(0.0)
				await _frame("reprise-beat-%d" % (beat + 1))
		elif run.state == Run.State.BOW:
			_check(stage.boss == null and stage.arena.boss == null, "The venue remains on the town stage throughout the bow")
			if capture and check_inputs and run.clock >= Run.BOW_TIME * 0.5 and run.clock < Run.BOW_TIME * 0.5 + Model.STEP:
				stage._process_rehearsal(0.0)
				await _frame("mid-bow")
			if not saw_lit_bow and run.clock >= Run.BOW_TIME - 0.25:
				saw_lit_bow = run.lanterns == 8 and run.curtain_handoff() == 0.0
			if capture and check_inputs and saw_lit_bow and run.clock < Run.BOW_TIME - 0.25 + Model.STEP:
				stage._process_rehearsal(0.0)
				await _frame("late-bow-before-curtain")
			if not curtain_covered_stage and run.curtain_handoff() >= 1.0:
				curtain_covered_stage = true
				if capture and check_inputs:
					stage._process_rehearsal(0.0)
					await _frame("curtain-covered-before-reveal")
		stage._process_rehearsal(0.0)
		if run.state == Run.State.BOW and run.clock < Model.STEP:
			_check(not stage.rehearsal_panel.visible, "The score is hidden for the bow")
			if capture and check_inputs:
				await _frame("lit-stage")
		if run.state == Run.State.WON:
			break
	var expected := [drum, Vector2i(reprise_voices[0], 62), Vector2i(voices[2], 65),
		clap, Vector2i(reprise_voices[1], 65), Vector2i(voices[1], 67), drum,
		Vector2i(reprise_voices[2], 60), clap, Vector2i(voices[0], 62)]
	_check(outro == expected and outro_beats == [0, 0, 1, 2, 2, 3, 4, 5, 6, 7],
		"The outro interleaves the three earlier pitches and instruments at the planned beats")
	_check(run.outro_note(0) == expected[1] and run.outro_note(2) == expected[4] and run.outro_note(5) == expected[7],
		"The score uses the same reprises as the note events")
	_check(absf(last_lantern_at - 7.0 * Model.BEAT) < 2.0 * Model.STEP, "The eighth lantern lights on the last beat")
	_check(run.state == Run.State.WON and run.lanterns == 8 and saw_lit_bow,
		"The trio bows with all eight lights before the full-screen curtain appears")
	_check(curtain_covered_stage, "The curtain covers the old stage before the reveal starts")
	print("REHEARSAL reprise ", reprise_voices, ": ", snappedf(run.time, 0.1), " simulated seconds")
	return outro

func _start_station_phrase(use_mouse: bool) -> void:
	var venue := run.destination()
	_walk_to(venue - Vector2(Run.JOIN_RADIUS + 24.0, 0))
	if use_mouse:
		_click_at(Vector2(610, 380))
	else:
		_key(KEY_ENTER)
	_check(run.state == Run.State.STREET and not run.can_interact(), "A distant input does not start the phrase")
	_walk_to(venue)
	for index in range(12):
		_tick(Vector2.ZERO)
	_check(run.state == Run.State.STREET and run.can_interact() and not stage.rehearsal_panel.visible
		and stage.lesson_instruction.text == "左键开始演奏", "Arriving at the station waits for explicit input")
	if use_mouse:
		_click_at(Vector2(610, 380))
	else:
		_key(KEY_ENTER)
	_check(run.state == Run.State.RESPONSE and run.clock == -Model.BEAT,
		"The station starts directly in response with the usual lead-in")
	_check(stage.rehearsal_panel.visible and stage.rehearsal_panel.get_rect() == Rect2(95, 250, 1060, 280)
		and stage.transfer[0].visible, "The station uses the centered score and playable instruments")
	# Stop just before beat one so the stone lamp test can observe the echo.
	_until(-0.28)
	var mark := venue + Vector2(0, 31)
	_hold_forward(true)
	for index in range(20):
		stage._process(Model.STEP)
	_hold_forward(false)
	_check(run.position == mark and not run.moving, "Holding a movement key keeps the player on the playing mark")

func _hold_forward(pressed: bool) -> void:
	var direction := InputEventKey.new()
	direction.keycode = KEY_D
	direction.physical_keycode = KEY_D
	direction.pressed = pressed
	Input.parse_input_event(direction)
	Input.flush_buffered_events()

func _fill(beat: int, voice: int, use_mouse: bool) -> void:
	_until(beat * Model.BEAT)
	_choose(voice)
	if use_mouse:
		_click_chart_space(Vector2(-42, 140))
	else:
		_key(KEY_J)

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
	var path := capture_dir.path_join("rehearsal-%dx%d-%s.jpg" % [picture.get_width(), picture.get_height(), caption])
	_check(picture.save_jpg(path, 0.92) == OK, "Save capture " + caption)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
