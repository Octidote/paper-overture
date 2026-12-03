extends SceneTree

const Scene = preload("res://stage.tscn")
const Stage = preload("res://stage.gd")
const Boss = preload("res://curtain_boss.gd")
const HealthBar = preload("res://boss_health_bar.gd")
const Finale = preload("res://boss_finale.gd")
const Model = preload("res://stage_model.gd")
const Sleeve = preload("res://boss_sleeve_art.gd")

var stage: Stage
var run: Boss
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()
var capture_dir := "res://build/boss-cues-audio-qa"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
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
	_key(KEY_LEFT)
	_check(stage._chapter_pick == 3, "The arrow keys reach the final chapter")
	var start := _button("开始关卡")
	var back := _button("返回")
	var action_count := 0
	for child in stage.cover_copy.get_children():
		if child is Button and child not in stage._chapter_cards:
			action_count += 1
	_check(action_count == 2, "The chapter picker only offers start and back")
	_click_at(stage.cover_copy.get_global_transform_with_canvas() * Vector2(715, 623))
	_check(stage.showing_chapters and stage.boss == null, "The former trial button area is inert")
	await _frame("chapter-select")
	_key(KEY_TAB)
	_check(root.gui_get_focus_owner() == start, "Tab from the final card reaches Start")
	_key(KEY_TAB)
	_check(root.gui_get_focus_owner() == back, "Tab from Start goes directly to Back")
	_key(KEY_TAB)
	_check(root.gui_get_focus_owner() == stage._chapter_cards[0], "Tab then wraps to the first card")
	if "--mouse-entry" in OS.get_cmdline_user_args():
		_click(stage._chapter_cards[3])
		_click(start)
	else:
		_key(KEY_UP)
		_key(KEY_TAB)
		_key(KEY_ENTER)
	run = stage.boss
	_check(run != null and run.phase == Boss.Phase.REVEAL, "Chapter four opens the full fight")
	if run == null:
		quit(1)
		return
	_check(is_equal_approx(run.model.instrument(2).reach, 170.0) and is_equal_approx(run.model.cooldown(2), 0.90),
		"The final chapter uses the story instrument profile")
	_tick(0.33, Vector2.RIGHT)
	_aim(run.weak_point())
	_check(run.position == Boss.START and run.model.shots.is_empty(), "Reveal blocks moving and playing")
	await _frame("reveal")
	if capture:
		_tick(0.59 - run.age)
		await _frame("white-mask")
		_tick(1.21 - run.age)
		await _frame("reveal-body")
	await _check_guide()
	_wait_phase(Boss.Phase.MASK)
	_check(run.position == Boss.START and run.action == Boss.Action.ENTER, "The main encounter starts behind the rail")
	_tick(Boss.ENTRY_TIME * 0.64)
	_check(run.landed_at == INF and run.stamina == 3 and not run.vulnerable(run.time),
		"The rail crossing causes no damage and leaves the guard closed")
	await _frame("step-over")
	_wait_action(Boss.Action.WINDUP)
	_check(run.landed_at < INF and run.boss_feet.y >= Boss.LANDING.y, "The boss lands before winding up")
	await _frame("landed")
	_tick(Boss.SWEEP_WINDUP * 0.8)
	_check(run.stamina == 3 and run.attack == Boss.Attack.SWEEP, "Standing in the warning is safe during windup")
	await _frame("sweep-windup")
	_tick(Boss.SWEEP_TIME + 0.27)
	_check(run.stamina == 2, "The moving sleeve hits once when it crosses the stationary player")
	_wait_phase(Boss.Phase.LOST, 18.0)
	_check(run.stamina == 0 and _button("重试本关") != null, "Three hits open the retry sheet")
	_click(_button("重试本关"))
	run = stage.boss
	_check(run.position == Boss.START and run.stamina == 3, "Retry resets the fight")
	_check(run.unmask_at == INF, "A fresh fight has no mask prop on the floor")
	_check(not stage._boss_guide_auto and stage._boss_guide_page < 0, "Retry goes straight to the normal reveal")
	await _check_clearance()
	_exercise_contacts()
	_exercise_switching_after_intercept()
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
	stage._stop_audio()
	stage.soundtrack.stop()
	await create_timer(0.10).timeout
	stage.free()
	run = null
	if failures == 0:
		print("PASS final boss: instrument %d, both attacks, wave interception, live weak points, outro and save." % instrument)
	quit(1 if failures else 0)


func _check_guide() -> void:
	for step in range(ceili(Boss.INTRO_TIME / Model.STEP) + 1):
		if run.phase == Boss.Phase.AWAIT_CHALLENGE:
			break
		stage._process_boss(Model.STEP)
	_check(stage._boss_guide_page == 0 and not stage._boss_guide_seen, "A legacy save opens the guide after a direct reveal")
	await process_frame
	await _frame("guide-sweep")
	var frozen := run.time
	var key := stage.preferences.keys[4]
	_key(key)
	_click_at(Vector2(625, 390))
	_tick(0.6, Vector2.RIGHT)
	_check(run.time == frozen and run.position == Boss.START and run.model.shots.is_empty()
		and run.stamina == 3 and run.health_remaining() == 5 and stage._boss_guide_page == 0,
		"The guide ignores movement, play, and clicks on the diagram")
	if "--skip-guide-key" in OS.get_cmdline_user_args():
		_key(KEY_ESCAPE)
	elif "--skip-guide-button" in OS.get_cmdline_user_args():
		_click(_button("跳过教学"))
	else:
		var next := _button("下一页")
		stage._lose_focus()
		_click(next)
		_key(KEY_ESCAPE)
		_check(stage._boss_guide_page == 0 and run.phase == Boss.Phase.AWAIT_CHALLENGE, "An unfocused window cannot advance or skip")
		stage._gain_focus()
		_click_at(next.get_global_transform_with_canvas() * (next.size * 0.5), true)
		_check(stage._boss_guide_page == 0, "Double clicks are ignored on the guide")
		_click(next)
		await process_frame
		_check(stage._boss_guide_page == 1, "Mouse advances one guide page")
		await _frame("guide-papers")
		_click(_button("上一页"))
		await process_frame
		_check(stage._boss_guide_page == 0, "Previous returns to the first guide page")
		_key(KEY_ENTER)
		await process_frame
		_check(stage._boss_guide_page == 1, "Enter advances the focused button")
		var held := InputEventKey.new()
		held.keycode = KEY_ENTER
		held.physical_keycode = KEY_ENTER
		held.pressed = true
		held.echo = true
		root.push_input(held, true)
		_check(stage._boss_guide_page == 1, "Holding Enter does not turn another page")
		stage.preferences.keys[4] = KEY_J
		_key(KEY_ENTER)
		await process_frame
		_check(stage._boss_guide_page == 2 and not stage._boss_guide_seen, "Entering the last page still cannot start the fight")
		var found_binding := false
		for child in stage.cover_copy.get_children():
			if child is Label and child.text.contains("或按 J"):
				found_binding = true
		_check(found_binding, "The counter page names the remapped attack key")
		await _frame("guide-counter")
		_key(KEY_TAB)
		_check(root.gui_get_focus_owner() == _button("跳过教学"), "Tab reaches the skip button")
		_button("开始挑战").grab_focus()
		_key(KEY_ENTER)
		stage.preferences.keys[4] = key
	_check(stage._boss_guide_seen and stage._boss_guide_page < 0 and run.phase == Boss.Phase.READY
		and run.position == Boss.START and run.age == 0.0 and run.time == frozen, "Guide exit starts the same fresh two-beat count-in")
	var saved := ConfigFile.new()
	_check(saved.load(stage.progress_path) == OK and saved.get_value("story", "boss_guide_seen", false)
		and saved.get_value("story", "cleared_chapters") == [1, 2, 3], "The guide is remembered without recording a boss clear")


func _check_clearance() -> void:
	_wait_phase(Boss.Phase.MASK)
	_go_to(Vector2(415, 335))
	_wait_action(Boss.Action.WINDUP)
	_tick(0.025)
	var left := run.sweep_direction
	_go_to(Vector2(534, 335))
	_tick(maxf(0.0, run.attack_at + Boss.SWEEP_LOCK + 0.015 - run.time))
	_check(run.sweep_locked and left.x < -0.15 and run.sweep_direction.x > 0.05, "Before lock the target moves the sweep to either side")
	var origin := run.sweep_origin
	var direction := run.sweep_direction
	var end := run.sweep_at(1.0)
	_go_to(_safe_sweep_spot())
	_tick(maxf(0.0, run.attack_at + Boss.SWEEP_WINDUP + 0.13 - run.time))
	_check(run.sweep_origin == origin and run.sweep_direction == direction and run.sweep_at(1.0) == end,
		"After lock neither the boss feet nor the sweep follow the player")
	await _frame("sweep")
	if capture:
		var art := stage.arena._boss_art
		var hem := art.hands[0] + Sleeve.hem_offset(-1.0, art.cloth_angles[0]) * art.size_scale
		var footprint := stage.arena.projection.to_screen(run.sleeve_point(run.time - run.attack_at))
		_check(hem.distance_to(footprint - Vector2(0, 8)) < 0.25, "The sleeve hem follows the actual strike")
		var ground := stage.arena.projection.to_screen(run.foot_at(run.time))
		_check(art.stage_presence == 1.0 and art.lifted_feet.distance_to(ground) < 0.1,
			"The full actor and its collision anchor share the same ground point")
	var before_guard := run.time
	stage._equip(0)
	_aim_raised()
	_tick(0.13)
	_check(run.guard_at > before_guard and run.weak_edge_strength() == 0.0 and run.health_remaining() == 5,
		"A wave that reaches the closed guard makes contact without opening or damage")
	await _frame("sleeve-guard")
	_tick(0.25)
	_check(run.stamina == 3, "Moving through the nearest safe route avoids the sweep")
	_wait_action(Boss.Action.OPEN)
	_check(run.weak_edge_strength() > 0.0, "The mask lights up during its live window")
	_tick(run._weak_close - run.time + Model.STEP)
	_check(run.phase == Boss.Phase.MASK and run.attack == Boss.Attack.PAPER and run.health_remaining() == 5,
		"A missed opening starts the next attack in the same fight")
	_check(run.weak_edge_strength() == 0.0, "The visible edge switches off at the end of the window")
	stage._start_boss()
	run = stage.boss

func _safe_sweep_spot() -> Vector2:
	var best := Vector2.ZERO
	var nearest := INF
	for radius: float in [0.0, 62.0, 92.0, 123.0, 155.0]:
		for index in range(16):
			var at := (run.position + Vector2.from_angle(TAU * index / 16.0) * radius).clamp(Boss.PLAY_AREA.position, Boss.PLAY_AREA.end)
			if at.distance_to(run.sweep_origin) < 67.0 or at.distance_to(run.position) >= nearest:
				continue
			var clear := true
			for step in range(17):
				if at.distance_to(run.sweep_at(step / 16.0)) < Boss.SLEEVE_RADIUS + 8.0:
					clear = false
					break
			if clear:
				best = at
				nearest = at.distance_to(run.position)
	_check(nearest < INF, "There is a nearby escape path after the lock")
	return best if nearest < INF else run.position

func _exercise_contacts() -> void:
	for instrument in range(3):
		var model := Model.new(true)
		model.state = Model.State.FIGHT
		model.equipped = instrument
		var test := Boss.new(model)
		test._enter(Boss.Phase.MASK)
		test._begin_attack(Boss.Attack.PAPER, 0.0)
		test.position = test.paper_origin + Vector2(0, 207)
		_model_tick(test, Boss.PAPER_WINDUP + [0.32, 0.20, 0.37][instrument])
		_check(test.papers.size() == 3, "Three papers are spawned and advance along their trajectories")
		var center := test.papers[1].at(test.time)
		_check(is_equal_approx(center.y, test.paper_origin.y + Boss.PAPER_SPEED * (test.time - test.papers[1].launch)),
			"The center paper retains its locked straight direction")
		test.fire(Vector2.UP, 0.0)
		_model_tick(test, test.time + 0.18)
		_check(not test.bursts.is_empty() and test.stamina == 3, "Instrument %d intercepts the incoming center paper" % instrument)
		if instrument == 1:
			_check(test.papers.size() < 2, "A single suona fan cuts multiple papers")
		_model_tick(test, test.time + 1.4)
	_exercise_simultaneous_contacts()
	var model := Model.new(true)
	model.state = Model.State.FIGHT
	model.equipped = 0
	var test := Boss.new(model)
	test.position = Vector2(480, 495)
	_model_wait(test, Boss.Action.RECOVER)
	var open := test._weak_open
	var distance := test.position.distance_to(test.weak_point(open + 0.02)) - Boss.WEAK_RADIUS
	_model_tick(test, open - distance / model.instrument(0).wave_speed + 0.017)
	test.fire(test.position.direction_to(test.weak_point(open + 0.02)), 0.0)
	_check(not test.vulnerable(test.time), "The aimed shot is launched before opening")
	_model_tick(test, open + 0.16)
	_check(test.health_remaining() == 4 and test.last_impact >= open, "A pre-fired wave hits only when it arrives during the moving opening")
	_check(test.weak_edge_strength() == 0.0, "A confirmed hit removes the exposed edge in the same step")
	_exercise_guard_feedback()
	_exercise_misses()
	var corner := Boss.new(Model.new())
	for at in [Boss.BOSS_AREA.position, Boss.BOSS_AREA.end]:
		corner.boss_feet = at
		corner.position = Boss.BOSS_AREA.get_center()
		corner._end_attack(1.0)
		var retreat := corner.foot_at(1.0 + Boss.RECOVER_TIME + Boss.OPEN_TIME)
		_check(Boss.BOSS_AREA.grow(0.02).has_point(retreat) and is_equal_approx(at.distance_to(retreat), Boss.RETREAT_DISTANCE),
			"Corner chooses an in-bounds retreat instead of stopping at the edge")

func _exercise_guard_feedback() -> void:
	for outcome in ["guard", "miss", "hit"]:
		var model := Model.new(true)
		model.state = Model.State.FIGHT
		model.equipped = 0
		var fight := Boss.new(model)
		fight._enter(Boss.Phase.MASK)
		fight.position = Vector2(480, 470)
		fight.boss_feet = Vector2(480, 300)
		fight._end_attack(fight.time)
		if outcome != "guard":
			_model_tick(fight, fight._weak_open + Model.STEP)
		var launch := fight.time
		var aim := fight.position.direction_to(fight.weak_point(launch + 0.12))
		var shot := fight.fire(Vector2.DOWN if outcome == "miss" else aim, 0.0)
		_model_tick(fight, launch + 0.18)
		if outcome == "guard":
			_check(fight.guard_at >= launch and fight.guard_at < fight._weak_open and fight.health_remaining() == 5,
				"An early wave records one guard contact and does no damage")
			var target := fight.weak_point(fight.guard_at)
			_check(absf(target.distance_to(fight.guard_point) - Boss.WEAK_RADIUS) < 0.05
				and absf(fight.guard_point.distance_to(shot.origin) - (fight.guard_at - launch) * shot.speed) < 0.05,
				"The guard crease lies on the contact circle and the wave front")
			_check(fight.events.count(Vector2i(Boss.Cue.GRAZE, fight.guard_side)) == 1,
				"A guard contact plays one dull cue")
		elif outcome == "miss":
			_check(fight.guard_at == -INF and fight.last_impact == -INF and fight.vulnerable(fight.time),
				"A misdirected wave leaves the opening and contact feedback untouched")
		else:
			_check(fight.guard_at == -INF and fight.health_remaining() == 4 and fight.weak_edge_strength() == 0.0,
				"A properly aimed wave closes the opening and cracks the mask")


func _exercise_misses() -> void:
	for beyond_range in [false, true]:
		var model := Model.new(true)
		model.state = Model.State.FIGHT
		model.equipped = 2 if beyond_range else 0
		var fight := Boss.new(model)
		fight.position = Vector2(480, 495)
		_model_wait(fight, Boss.Action.OPEN)
		fight.fire(Vector2.DOWN, 0.0)
		_model_tick(fight, fight.time + 0.32)
		_check(fight.guard_at == -INF and fight.health_remaining() == 5,
			"An out-of-range or misdirected wave produces no boss contact")

func _exercise_switching_after_intercept() -> void:
	var model := Model.new(true)
	model.state = Model.State.FIGHT
	model.equipped = 2
	var fight := Boss.new(model)
	fight._enter(Boss.Phase.MASK)
	fight.boss_feet = Vector2(480, 296)
	fight.position = fight.boss_feet + Boss.PAPER_OFFSET + Vector2(0, 218)
	fight._begin_attack(Boss.Attack.PAPER, 0.0)
	_model_tick(fight, Boss.PAPER_WINDUP + 0.36)
	_check(fight.papers.size() == 3, "The mixed counter starts with three incoming papers")
	var bell := fight.fire(Vector2.UP, 0.0)
	_check(bell != null and bell.instrument == 2, "The player defends with the bell first")
	_model_wait(fight, Boss.Action.RECOVER)
	_check(fight.papers.is_empty() and fight.bursts.size() == 3 and fight.stamina == 3,
		"One close bell wave intercepts all three papers and opens the recovery")
	model.equipped = 0
	_model_tick(fight, maxf(fight._weak_open, model.last_fire + 0.21))
	var target := fight.weak_point(fight.time + 0.12)
	_check(fight.position.distance_to(target) > bell.range_px + Boss.WEAK_RADIUS,
		"The retreating mask is out of reach of the bell")
	var pipa := fight.fire(fight.position.direction_to(target), 0.0)
	_check(pipa != null and fight.time < model.ready_at[2], "The pipa can answer while the bell cools down")
	_model_tick(fight, fight.time + 0.26)
	_check(fight.health_remaining() == Boss.MAX_HEALTH - 1, "The pipa lands one counter during the same retreat")

func _exercise_simultaneous_contacts() -> void:
	var bell := Model.new(true)
	bell.state = Model.State.FIGHT
	bell.equipped = 2
	var defence := Boss.new(bell)
	defence._enter(Boss.Phase.MASK)
	defence._begin_attack(Boss.Attack.PAPER, 0.0)
	defence.position = defence.paper_origin + Vector2(0, 202)
	_model_tick(defence, Boss.PAPER_WINDUP + 0.05)
	var paper := Boss.FlyingPaper.new()
	paper.direction = Vector2.DOWN
	paper.origin = defence.paper_origin
	paper.launch = defence.time - (defence.position.y - paper.origin.y - 20.0) / Boss.PAPER_SPEED
	paper.exit_at = defence.time + 0.5
	defence.papers.assign([paper])
	defence.fire(Vector2.UP, 0.0)
	defence.tick(Model.STEP)
	_check(defence.papers.is_empty() and defence.bursts.size() == 1 and defence.stamina == 3,
		"An intercept wins when both the bell front and the paper can contact in the same step")

	var strings := Model.new(true)
	strings.state = Model.State.FIGHT
	strings.equipped = 0
	var offence := Boss.new(strings)
	offence.position = Vector2(480, 495)
	_model_wait(offence, Boss.Action.OPEN)
	var first := offence.fire(offence.position.direction_to(offence.weak_point(offence.time + 0.15)), 0.0)
	var second := strings._make_shot(0, first.origin, first.direction, false, false)
	strings.shots.append(second)
	offence._launch_times[second.id] = offence.time
	_model_tick(offence, offence.time + 0.2)
	_check(offence.folds == 1 and offence.health_remaining() == 4, "Two simultaneous waves spend one opening")

func _model_wait(test: Boss, wanted: Boss.Action) -> void:
	for index in range(960):
		if test.action == wanted:
			return
		test.tick(Model.STEP)
	_check(false, "The model reaches action %d" % wanted)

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
		var opening_edge := run.weak_edge_strength()
		var hint := "瞄准面具" if hit == 0 else ("瞄准铜扣" if hit == 3 else "")
		_check(opening_edge > 0.95 and run.hint() == hint, "Each opening flashes and teaches its target once")
		if hit in [0, 3, 4]:
			await _frame("opening-flash-%d" % hit)
		var first_target := run.weak_point()
		_tick(0.13)
		_check(run.weak_point().distance_to(first_target) > 4.0, "A vulnerable target travels with the retreat")
		_check(run.weak_edge_strength() > 0.0 and run.weak_edge_strength() < opening_edge,
			"The early flash settles into the rim while the retreat is still vulnerable")
		for step in range(115):
			var delta := run.weak_point(run.time + 0.14) - run.position
			if delta.length() <= [252.0, 168.0, 116.0][instrument]:
				break
			_tick(Model.STEP, delta.normalized())
		_check(run.vulnerable(run.time), "Instrument %d can chase the opening in time" % instrument)
		if hit == 0 or hit >= 3:
			await _frame("exposed-%d" % hit)
		if hit == 0:
			var clock := run.time
			var feet := run.boss_feet
			var exposure := run.weak_edge_strength()
			stage._lose_focus()
			stage._process(0.32)
			_check(run.time == clock and run.boss_feet == feet and run.weak_edge_strength() == exposure and stage.paused,
				"Focus loss freezes the retreat and its cue")
			stage._gain_focus()
			_key(KEY_ESCAPE)
		var next_beat := ceilf(run.time / Model.BEAT) * Model.BEAT
		var cast_at := next_beat + (0.018 if hit % 2 == 0 else 0.19)
		if cast_at < run._weak_close - 0.23 and cast_at - run.time < 0.64:
			_tick(cast_at - run.time)
		var timed := Model.beat_near(run.time)
		_aim_raised()
		_check(run.health_remaining() == 5 - hit, "The input alone cannot damage the boss")
		_tick(0.27)
		_check(run.health_remaining() == 4 - hit and run.on_beat_hit == timed, "The wave reaches the moving target %d" % hit)
		_check(stage.boss_health_bar._remaining == run.health_remaining(), "Health UI changes when the wave hits")
		await _frame("impact-%d" % hit)
		var stagger := run.last_impact + Boss.STAGGER_TIME + (Model.BEAT if timed else 0.0)
		_tick(maxf(0.0, stagger - run.time - 0.018))
		_check(run.action == Boss.Action.STAGGER, "The next attack respects the stagger length")
		_tick(0.045)
		if hit == 2:
			_check(run.phase == Boss.Phase.UNMASK, "Three cracks take off the mask")
			await _check_unmask()
		if hit == 3:
			_check(run.sleeve_left(0) == (instrument != 2) and run.sleeve_left(1) == (instrument == 2),
				"Only the cuff that ends the current combination is torn")
	_wait_phase(Boss.Phase.WON)


func _check_unmask() -> void:
	var art := stage.arena._boss_art
	var started := run.unmask_at
	var feet := run.unmask_feet
	var landing := art._mask_landing(run)
	var world_landing := stage.arena.projection.to_world(landing)
	_check(stage.arena.projection.field.grow(-30.0).has_point(world_landing)
		and absf(world_landing.x - feet.x) > 90.0, "The mask falls to a free side of the stage")
	var times := [0.12, 0.33, 0.50, 0.65]
	var frames := ["mask-peeling", "mask-edge-on", "mask-falling", "mask-landing"]
	var next_frame := 0
	var landing_cues := 0
	for step in range(ceili(Boss.UNMASK_TIME / Model.STEP) + 2):
		run.tick(Model.STEP)
		var contact := run.events.count(Vector2i(Boss.Cue.MASK_LAND, 0))
		landing_cues += contact
		stage._process_boss(0.0)
		var elapsed := run.time - started
		if contact > 0:
			_check(absf(elapsed - Boss.MASK_LAND_TIME) < Model.STEP + 0.0001,
				"The paper tap is queued on the landing step")
			_check(stage.boss_mask_land.playing == not stage.muted, "Mask landing respects the sound switch")
		if next_frame < times.size() and elapsed >= times[next_frame]:
			if next_frame == 1:
				stage._lose_focus()
				stage._process(0.27)
				_check(stage.paused and run.time - started == elapsed and run.phase == Boss.Phase.UNMASK,
					"Focus loss freezes the mask in flight")
				stage._gain_focus()
				_key(KEY_ESCAPE)
			await _frame(frames[next_frame])
			next_frame += 1
		if run.phase == Boss.Phase.SLEEVES:
			break
	_check(landing_cues == 1 and run.phase == Boss.Phase.SLEEVES and run.health_remaining() == 2
		and absf(run.time - started - Boss.UNMASK_TIME) < Model.STEP + 0.0001,
		"The mask lands once and phase two starts on its original beat")
	_check(art._mask_landing(run).is_equal_approx(landing), "The fallen mask stays put when phase two starts")
	await _frame("mask-settled")


func _defend_to_open(hit: int) -> void:
	var handled := -INF
	for step in range(1100):
		if run.vulnerable(run.time) or not run.fighting():
			return
		if run.action == Boss.Action.WINDUP and run.attack_at != handled:
			handled = run.attack_at
			if run.attack == Boss.Attack.SWEEP:
				_tick(maxf(0.0, run.attack_at + Boss.SWEEP_LOCK + 0.012 - run.time))
				_go_to(_safe_sweep_spot())
				_tick(maxf(0.0, run.attack_at + Boss.SWEEP_WINDUP + 0.15 - run.time))
				await _frame("sweep-%d" % hit)
			else:
				var origin := run.paper_origin
				if run.position.distance_to(origin) < 143.0:
					var away := origin.direction_to(run.position)
					if away == Vector2.ZERO:
						away = Vector2.DOWN
					_go_to((origin + away * 145.0).clamp(Boss.PLAY_AREA.position, Boss.PLAY_AREA.end))
				_tick(maxf(0.0, run.attack_at + Boss.PAPER_LOCK + 0.015 - run.time))
				await _frame("paper-lock-%d" % hit)
				var aim := run.paper_aim
				var distance := maxf(112.0, run.position.distance_to(origin))
				var gap := origin + aim.rotated(Boss.PAPER_SPREAD * 0.5) * distance
				if not Boss.PLAY_AREA.grow(0.03).has_point(gap):
					gap = origin + aim.rotated(-Boss.PAPER_SPREAD * 0.5) * distance
				_go_to(gap.clamp(Boss.PLAY_AREA.position, Boss.PLAY_AREA.end))
				_tick(maxf(0.0, run.attack_at + Boss.PAPER_WINDUP + 0.001 - run.time))
				await _frame("paper-release-%d" % hit)
				if capture and run.time - run.attack_at < Boss.PAPER_WINDUP + 0.02:
					var muzzle := stage.arena.projection.to_screen(origin)
					_check(stage.arena._boss_art.hands[1].distance_to(muzzle) < 0.25, "The moving actor releases from the same muzzle")
				_tick(maxf(0.0, run.attack_at + Boss.PAPER_WINDUP + 0.16 - run.time))
				_check(run.paper_aim == aim and run.paper_origin == origin, "Released papers preserve the lock and muzzle")
				await _frame("paper-flight-%d" % hit)
		_tick(Model.STEP)
	_check(false, "A recovered attack exposes a target")

func _aim_raised() -> void:
	stage._reset_clock()
	var arena := stage.arena
	var at := arena._boss_art.aim_anchor(run, run.time)
	_check(arena.aim_point(at).distance_to(run.weak_point()) < 0.05, "Clicking the raised weak point maps to the actual live world target")
	_click_at(arena.get_global_transform_with_canvas() * at)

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

func _wait_action(wanted: Boss.Action) -> void:
	for index in range(820):
		if run.action == wanted:
			return
		_tick(Model.STEP)
	_check(false, "Reached action %d" % wanted)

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

func _click_at(at: Vector2, double := false) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		event.double_click = double and down
		root.push_input(event, true)

func _frame(label: String) -> void:
	if not capture:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var path := capture_dir.path_join("%dx%d-%s.jpg" % [shot.get_width(), shot.get_height(), label])
	_check(shot.save_jpg(path, 0.94) == OK, "Save frame " + label)

func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)
