extends SceneTree

const Stage = preload("res://stage.gd")
const Model = preload("res://stage_model.gd")
const Run = preload("res://endless_run.gd")
const MapArt = preload("res://endless_map.gd")
const Scene = preload("res://stage.tscn")
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()
var capture_dir := "res://build"

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			capture_dir = argument.trim_prefix("--capture-dir=")
	call_deferred("_verify")

func _verify() -> void:
	_pressure()
	_capacity()
	_manual_timing()
	_first_build()
	_long_run()
	var path := "user://endless-flow-%d.cfg" % OS.get_process_id()
	var stage := _new_stage(path)
	await process_frame
	_click(_button(stage.cover_copy, "无尽模式"))
	_check(stage._choosing_starter and stage.endless == null and stage._starter_index == 1,
		"Opening the picker previews the suona without starting the clock")
	await _frame("starter")
	_key(KEY_1)
	_check(stage._starter_index == 0 and stage.endless == null, "Shortcut selects pipa without committing")
	_check(is_zero_approx(stage._starter_preview.age), "A change plays the range animation")
	if capture:
		await _frame("starter-pipa")
	_key(KEY_3)
	_check(stage._starter_index == 2 and stage._starter_preview.instrument_index == 2
		and stage._starter_cooldown.text.contains("1.04") and stage._starter_branches.text.contains("行钟"),
		"The bell preview shows the configured stats and both branch names")
	if capture:
		await _frame("starter-bells")
	stage._starter_preview._process(0.65)
	_check(not stage._starter_preview.is_processing() and stage.model.time == 0.0 and not stage.drum.playing,
		"The silent demonstration settles without advancing combat")
	_key(KEY_2)
	_click(_button(stage.cover_copy, "开始无尽"))
	var run := stage.endless
	if run == null:
		_check(false, "Title button opens the endless map")
		quit(1)
		return
	_check(run.position == Run.START and run.unlocked == PackedByteArray([0, 1, 0]) and run.stamina == 5,
		"The starting run opens at the lantern town with one instrument")
	_check(stage.transfer[0].disabled and not stage.transfer[1].disabled and stage.transfer[2].disabled,
		"The fight HUD marks the unowned instruments")
	_check(stage.endless_header.visible and not stage.wave_heading.visible
		and stage.endless_area.text == "灯镇" and stage.endless_time.text == "00:00"
		and stage.endless_stamina.text == "气力  5 / 5", "Endless starts with the dedicated status and five stamina")
	var landscape := stage.arena._endless_map
	for prop in landscape.props_in_view():
		if prop.texture != MapArt.BUILDINGS:
			continue
		var foot: Vector2 = prop.foot
		_check(landscape.occluded_points(prop, PackedVector2Array([foot + Vector2(0, -60)])).size() == 1,
			"A roof ahead of a nearby actor fades")
		_check(landscape.occluded_points(prop, PackedVector2Array([foot + Vector2(0, 60)])).is_empty(),
			"A roof behind the actor keeps its full opacity")
		break
	await _frame("town")
	stage._process(0.10)
	stage._pause()
	stage._process(0.0)
	var stopped := run.phase
	var paused_rail := stage.rail_phase
	stage._process(3.0)
	_check(run.phase == stopped and run.survival == 0.0 and stage.rail_phase == paused_rail,
		"Pause freezes the displayed beat and does not grant survival time")
	stage._pause()
	for step in range(22):
		stage._process(0.1)
	run.monsters.clear()
	run._spawn_at = 500.0
	var approaching := run.spawn(run.position + Vector2(82, 0), 0)
	stage._process(0.1)
	_check(run.shots.is_empty() and run.notes == 0 and approaching.position.distance_to(run.position) < 82.0,
		"An approaching enemy never causes an automatic shot")
	run.phase = Model.PREP + 2.0 * Model.BEAT
	stage._reset_clock()
	_mouse_at(Vector2(800, 420), true)
	_check(run.shots.size() == 1 and run.notes == 1 and run.shots[0].on_beat, "A timed mouse press fires one aimed shot")
	_check(is_equal_approx(run.cooldown(1), 0.48) and run.ready_at[1] > run.time + 0.47,
		"Suona uses its own base cooldown")
	for step in range(8):
		stage._process(0.1)
	_mouse_at(Vector2(800, 420), false)
	_check(run.notes == 1, "Holding the mouse across a cooldown does not fire again")
	_check(run.clears == 1 and run.drops.size() == 1 and run.drops[0].value == 1, "Defeating a paper demon produces experience")
	run.position = run.drops[0].position
	var first_cost := run.needed()
	var second_cost := first_cost + 3
	var total_xp := first_cost + second_cost + 4
	run._drop(run.position, total_xp - 1)
	run.spawn(run.position + Vector2(300, 100), 2)
	stage._process(0.03)
	var phase := run.phase
	var survivor := run.monsters[0].position
	var upgrade_rail := stage.rail_phase
	_check(run.state == Model.State.CHOOSE and stage.cover.visible and run.experience == total_xp,
		"Picking up enough experience opens the card chooser")
	stage._process(0.9)
	_check(run.phase == phase and run.monsters[0].position == survivor and stage.rail_phase == upgrade_rail,
		"Upgrade choice freezes enemies and the displayed beat")
	await _frame("upgrade")
	_key(KEY_2)
	_check(stage._branch_picker == 1 and run.experience == total_xp and run.level == 1, "Looking at a branch spends nothing")
	await _frame("branch")
	_key(KEY_ESCAPE)
	_check(stage._branch_picker < 0 and run.experience == total_xp and run.phase == phase, "Returning to the three cards restores the choice")
	_key(KEY_1)
	_check(run.unlocked[0] == 1 and run.level == 2 and run.experience == second_cost + 4 and run.state == Model.State.CHOOSE,
		"Extra experience carries across one choice and opens the earned follow-up")
	_key(KEY_3)
	_check(run.unlocked == PackedByteArray([1, 1, 1]) and run.experience == 4 and run.state == Model.State.FIGHT
		and run.phase == phase and run.monsters[0].position == survivor, "The third instrument unlocks and play resumes on the same tick")
	stage.preferences.keys[4] = KEY_J
	_key(KEY_3)
	stage._reset_clock()
	_key(KEY_J)
	_check(run.notes == 2 and run.shots.back().instrument == 2, "The rebound attack key fires the selected instrument")
	var bells_ready := run.ready_at[2]
	_key(KEY_1)
	_key(KEY_J)
	_check(run.notes == 2, "Changing instruments cannot bypass the shared minimum interval")
	for step in range(3):
		stage._process(0.08)
	stage._reset_clock()
	_key(KEY_J)
	_check(run.notes == 3 and run.shots.back().instrument == 0 and run.ready_at[2] == bells_ready,
		"Pipa can fire while bells are cooling without changing their deadline")
	_key(KEY_3)
	for step in range(3):
		stage._process(0.08)
	stage._reset_clock()
	_key(KEY_J)
	_check(run.notes == 3 and run.ready_at[2] == bells_ready, "Returning to bells preserves their pending cooldown")
	run.shots.clear()
	run.monsters.clear()
	_walk_to(stage, Run.FOREST)
	_check(stage.endless_area.text == "松径", "Camera reaches the forest route")
	await _frame("forest")
	if capture:
		await _capture_crowd(stage, run, "forest-crowd")
	_walk_to(stage, Run.THEATRE)
	_check(stage.endless_area.text == "野外戏台", "Camera reaches the open-air theatre")
	await _frame("theatre")
	if capture:
		await _capture_map_pressure(stage, run)
	stage._lose_focus()
	stage._process(0.0)
	var survival := run.survival
	var unfocused_rail := stage.rail_phase
	stage._process(1.0)
	_check(stage.paused and run.survival == survival and stage.rail_phase == unfocused_rail,
		"Focus loss stops the survival timer and displayed beat")
	stage._pause()
	run.stamina = 2
	run.spawn(run.position, 0)
	run.spawn(run.position, 0)
	stage._process(0.025)
	_check(run.stamina == 1 and stage.endless_stamina.text == "气力  1 / 5",
		"Simultaneous contact costs one stamina and updates the status")
	var safe_until := run.safe_until
	run.spawn(run.position, 0)
	stage._process(0.1)
	_check(run.stamina == 1 and run.safe_until == safe_until, "Contact protection lasts a second")
	run.time = safe_until
	run.spawn(run.position, 0)
	stage._process(0.025)
	_check(run.state == Model.State.LOST and stage.cover.visible and stage.best_endless_clears == run.clears, "The final hit opens and saves the result")
	var replay := _button(stage.cover_copy, "再来一局")
	_check(replay != null and replay.is_visible_in_tree() and not replay.disabled
		and not stage.endless_header.visible and not stage.transfer[1].visible,
		"The result immediately offers replay and clears the combat display")
	var final_phase := run.phase
	var final_position := run.position
	var final_camera := stage.arena.projection.to_screen(final_position)
	stage._process(0.4)
	_check(run.phase == final_phase and run.position == final_position
		and stage.arena.projection.to_screen(final_position) == final_camera, "The result holds the final battlefield frame")
	await _frame("result")
	var best := stage.best_survival
	_click(replay)
	_check(stage._choosing_starter and stage.endless == null and stage._starter_index == 1,
		"Replay remembers the starting instrument, even after equipping another during the run")
	_key(KEY_1)
	_key(KEY_ENTER)
	_check(stage.endless != run and stage.endless.position == Run.START and stage.endless.level == 1
		and stage.endless.unlocked == PackedByteArray([1, 0, 0]) and stage.endless.drops.is_empty()
		and stage.best_survival == best, "Restart starts with the new instrument and preserves the record")
	stage.free()
	await process_frame
	var reopened := _new_stage(path)
	_check(reopened.best_survival == best and best > 0 and reopened.best_endless_clears == run.clears,
		"The same best run is loaded after recreating the title")
	await _verify_upgrade_cards(reopened)
	await _verify_hud_beat(reopened)
	await _verify_result_keyboard(reopened)
	reopened.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if failures == 0:
		print("PASS endless: three districts, manual attack and swapping, upgrades, contact, caps and save.")
	quit(1 if failures else 0)

func _verify_upgrade_cards(stage: Stage) -> void:
	stage._open_endless_picker()
	stage._new_round(1)
	stage.preferences.keys[5] = KEY_F
	var run := stage.endless
	run.begin(false)
	run.unlocked = PackedByteArray([1, 1, 1])
	var keys := [KEY_F, KEY_2, KEY_3]
	for index in range(3):
		_show_upgrade(stage)
		await process_frame
		var upgrade := stage.cover_copy.get_node("EndlessUpgrade%d" % index) as Button
		if index == 0:
			var point := upgrade.get_global_transform_with_canvas() * (upgrade.size * 0.5)
			var motion := InputEventMouseMotion.new()
			motion.position = point
			motion.global_position = point
			motion.relative = Vector2(-20, 4)
			root.push_input(motion, true)
			await process_frame
			_check(upgrade.has_focus(), "The paper rim follows the hovered upgrade")
		_key(keys[index])
		await process_frame
		_check(stage._branch_picker == index and run.ranks[index] == 0, "The instrument shortcut still opens its two branches")
		var second := stage.cover_copy.get_node("EndlessBranch1") as Button
		for card in [stage.cover_copy.get_node("EndlessBranch0"), second]:
			for line in card.get_children():
				if line is Label:
					_check(line.get_visible_line_count() == line.get_line_count()
						and Rect2(Vector2.ZERO, card.size).encloses(line.get_rect()), "Each branch description fits on its paper")
		_key(KEY_RIGHT)
		_check(second.has_focus(), "The same paper rim follows keyboard choice")
		await _frame("branch-%d" % index)
		_key(KEY_ENTER)
		_check(run.branches[index] == 1 and run.ranks[index] == 1, "Confirming commits the indicated branch")
	_show_upgrade(stage)
	await _frame("second-rank")
	for index in range(3):
		if index != 0:
			_show_upgrade(stage)
		_click(stage.cover_copy.get_node("EndlessUpgrade%d" % index))
		_check(run.ranks[index] == 2, "Clicking a rank card upgrades its existing branch")
	_show_upgrade(stage)
	await _frame("general")
	_key(KEY_F)
	_check(run.state == Model.State.FIGHT and is_equal_approx(run.damage_scale, 1.10),
		"The first universal card remains selectable on the instrument shortcut")

func _verify_hud_beat(stage: Stage) -> void:
	var run := stage.endless
	for beat in range(1, 4):
		run.time += Model.BEAT
		run.phase = Model.PREP + Model.BEAT * beat
		stage._reset_clock()
		_click_at(Vector2(140, 40))
		stage._process(0.0)
		var expected := "合奏！" if beat == 3 else "踩准"
		_check(stage.endless_feedback.text == expected, "Mouse input passes through the status sign and shows the timed cue")
	_check(stage.muted and run.notes == 3 and run.ensembles == 1, "A muted run can still trigger the three-beat ensemble")
	await _frame("ensemble-hud")
	stage._open_story()
	_check(not stage.endless_header.visible, "The endless header disappears when entering story mode")

func _verify_result_keyboard(stage: Stage) -> void:
	stage._open_endless_picker()
	stage._new_round(1)
	var run := stage.endless
	run.begin(false)
	run.stamina = 0
	run.survival = 12.3
	run.clears = 8
	run.state = Model.State.LOST
	stage._arena_state_changed()
	stage._update_hud()
	await process_frame
	var replay := _button(stage.cover_copy, "再来一局")
	var back := _button(stage.cover_copy, "返回主菜单")
	_check(replay != null and replay.has_focus(), "Keyboard focus begins on replay")
	_key(KEY_TAB)
	_check(back != null and back.has_focus(), "Tab reaches the return action on the result sheet")
	_key(KEY_ENTER)
	_check(stage.endless == null and stage.model.state == Model.State.READY,
		"Keyboard confirmation returns to the main menu")

func _show_upgrade(stage: Stage) -> void:
	stage.endless.experience = stage.endless.needed()
	stage.endless.state = Model.State.CHOOSE
	stage._arena_state_changed()

func _pressure() -> void:
	var run := Run.new()
	run._random.seed = 812
	run.begin(false)
	for elapsed: float in [0.35, 30.0, 60.0, 85.0]:
		run.survival = elapsed
		run.monsters.clear()
		run._batch = 0
		run._spawn_group()
		var sides: Dictionary = {}
		var window := run.view_rect()
		for monster in run.monsters:
			_check(Run.WORLD.has_point(monster.position) and not window.has_point(monster.position), "Each spawn starts outside the current view")
			var at := monster.position
			sides[0 if at.x < window.position.x else 1 if at.x > window.end.x else 2 if at.y < window.position.y else 3] = true
		_check(run.monsters.any(func(enemy: Model.Monster) -> bool: return enemy.kind == 1) == (elapsed >= 30.0), "Paper birds enter after 30 seconds")
		_check(run.monsters.any(func(enemy: Model.Monster) -> bool: return enemy.kind == 2) == (elapsed >= 60.0), "Heavy enemies enter after 60 seconds")
		_check(sides.size() == 1, "Early enemies enter in groups from one side")
	run.monsters.clear()
	var leader := run.spawn(Run.START + Vector2(30, 0), 0)
	var second := run.spawn(leader.position + Vector2(17, 0), 2)
	second.health = 5
	var chain := Model.Chain.new()
	run._push(leader, Vector2.RIGHT, 500.0, chain, Color.WHITE)
	run._resolve_chain_hits()
	run._resolve_chain_hits()
	_check(second.health == 4.0 and run.best_chain == 1, "A flying defeated enemy can still damage the next enemy only once")

func _walk_to(stage: Stage, destination: Vector2) -> void:
	var run := stage.endless
	for step in range(2000):
		if run.position.distance_to(destination) <= 3.0:
			break
		run.tick(Model.STEP, run.position.direction_to(destination))
	stage._process(0.0)
	_check(run.position.distance_to(destination) <= 3.0
		and stage.arena.projection.to_world(stage.arena.projection.to_screen(run.position)).distance_to(run.position) < 0.01,
		"The map and aim follow a walked route without changing world position")

func _capture_map_pressure(stage: Stage, run: Run) -> void:
	await _capture_crowd(stage, run, "crowd")
	_walk_to(stage, Vector2(3310, 23))
	await _frame("mist-edge")
	_walk_to(stage, Run.THEATRE)

func _capture_crowd(stage: Stage, run: Run, label: String) -> void:
	var center := run.position
	for index in range(48):
		var angle := index * 2.39996
		var distance := 95.0 + index * 6.1
		run.spawn(center + Vector2.from_angle(angle) * distance, index % 3)
		if index % 4 == 0:
			run._drop(center + Vector2.from_angle(angle + 0.17) * (distance + 21.0), 1 + index % 3)
	var window := run.view_rect()
	run.spawn(Vector2(window.position.x - 47.0, center.y), 1)
	stage._reset_clock()
	stage._attack(Vector2(0.62, -0.78))
	stage._process(0.095)
	await _frame(label)
	run.monsters.clear()
	run.drops.clear()
	run.shots.clear()

func _capacity() -> void:
	var run := Run.new()
	run.survival = 390.0
	for index in range(100):
		run._spawn_group()
		run.survival = run._spawn_at
	_check(run.monsters.size() == Run.MAX_ENEMIES, "The late spawn queue respects the live enemy cap")
	run.position = Vector2(45, 45)
	run.monsters.clear()
	run.spawn(Run.WORLD.end - Vector2(45, 45), 0)
	run._finish_units()
	_check(run.monsters.is_empty() and run.drops.is_empty() and run.clears == 0, "A distant live enemy is recycled without a reward")
	for index in range(350):
		run._drop(Vector2(45 + (index % 30) * 113, 45 + floori(index / 30.0) * 127), 2)
	var stored := 0
	for drop in run.drops:
		stored += drop.value
	_check(run.drops.size() == Run.MAX_DROPS and stored == 700, "Merging capped drops preserves all experience")

func _manual_timing() -> void:
	var run := Run.new()
	run.begin(false)
	_check(is_equal_approx(run.cooldown(0), 0.32) and is_equal_approx(run.cooldown(1), 0.48)
		and is_equal_approx(run.cooldown(2), 1.04), "Each instrument has the intended base cooldown")
	for beat in range(3):
		var note := run.cast(Vector2.RIGHT)
		_check(note != null and note.on_beat and note.damage == (3.0 if beat == 2 else 2.0),
			"Three accurate manual presses build up to ensemble damage")
		run.tick(Model.BEAT)
	run.tick(0.14)
	var normal := run.cast(Vector2.RIGHT)
	_check(normal != null and not normal.on_beat and normal.damage == 1.0, "An off-beat press still attacks")
	run.unlocked[2] = 1
	run.ranks[2] = 2
	run.branches[2] = 0
	run.ranks[1] = 2
	run.branches[1] = 0
	run.experience = run.needed()
	run.state = Model.State.CHOOSE
	_check(run.choose(1) and is_equal_approx(run.cooldown(1), 0.48 * 0.92),
		"Quick Beat shortens manual cooldown")
	run.tick(Model.BEAT)
	run.phase = roundf(run.phase / Model.BEAT) * Model.BEAT
	run.equipped = 2
	var bells := run.cast(Vector2.RIGHT)
	_check(bells != null and bells.on_beat and is_equal_approx(run.cooldown(2), 1.04 * 0.92),
		"Bells keep their own base cooldown and accept a timed manual shot")
	run.tick(Model.BEAT)
	_check(run.events.any(func(event: Dictionary) -> bool: return event.kind == "echo"),
		"A manually timed bell strike creates its earned echo")

func _long_run() -> void:
	for route_branch in range(2):
		_stress_build(route_branch)

func _stress_build(route_branch: int) -> void:
	var run := Run.new()
	run._random.seed = 120
	run.safe_until = INF
	run.begin(false)
	for index in range(3):
		run.unlocked[index] = 1
		run.branches[index] = route_branch
		run.ranks[index] = 2
	var route := [Vector2(670, 750), Vector2(940, 2070), Vector2(2970, 1900), Vector2(2800, 640)]
	var point := 0
	var peak := 0
	var peak_waves := 0
	var played := [0, 0, 0]
	for tick in range(ceil(215.0 / Model.STEP)):
		if run.position.distance_to(route[point]) < 14.0:
			point = (point + 1) % route.size()
		run.equipped = floori(run.survival / 6.0) % 3
		var move := run.position.direction_to(route[point])
		if tick % 6 == 0 and Model.beat_near(run.phase):
			var reach: float = [300.0, 190.0, 105.0][run.equipped]
			for monster in run.monsters:
				if monster.health > 0 and run.position.distance_to(monster.position) <= reach:
					if run.cast_moving(run.position.direction_to(monster.position), 0.0, move) != null:
						played[run.equipped] += 1
					break
		run.tick(Model.STEP, move)
		if run.state == Model.State.CHOOSE:
			run.choose(run.choices % 3)
		peak = maxi(peak, run.monsters.size())
		peak_waves = maxi(peak_waves, run.shots.size())
	_check(run.survival >= 214.0 and peak <= Run.MAX_ENEMIES and run.drops.size() <= Run.MAX_DROPS,
		"Fixed-step battle and drops stay bounded over a long run")
	_check(peak_waves <= 16 and played.all(func(count: int) -> bool: return count > 1),
		"The three equipped branches produce bounded waves over a long run")
	print("Endless long run ", route_branch + 1, ": ", snappedf(run.survival, 0.1), " seconds, ",
		peak, " enemies, ", peak_waves, " waves at peak, ", played, " casts")

func _first_build() -> void:
	for instrument in range(3):
		_try_opening(instrument)

func _try_opening(instrument: int) -> void:
	var run := Run.new(instrument)
	run._random.seed = 716
	run.begin()
	for tick in range(ceili(37.5 / Model.STEP)):
		if run.state == Model.State.LOST or run.level >= 2:
			break
		if run.state == Model.State.CHOOSE:
			_check(run.choose_branch(instrument, 0), "The first upgrade can take the starting instrument's branch")
			break
		var closest: Model.Monster
		var distance := INF
		for monster in run.monsters:
			var span := run.position.distance_squared_to(monster.position)
			if monster.health > 0.0 and span < distance:
				closest = monster
				distance = span
		var move := Vector2.ZERO
		if closest != null:
			var toward := run.position.direction_to(closest.position)
			var reach: float = [310.0, 190.0, 125.0][instrument]
			move = -toward if distance < 56.0 * 56.0 else Vector2.ZERO
			if distance < reach * reach and Model.beat_near(run.phase):
				run.cast(toward)
		var drop_at := INF
		for drop in run.drops:
			var span := run.position.distance_squared_to(drop.position)
			if span < drop_at and (closest == null or distance > 69.0 * 69.0):
				drop_at = span
				move = run.position.direction_to(drop.position)
		run.tick(Model.STEP, move)
	_check(run.level == 2 and run.ranks[instrument] == 1 and run.survival >= 15.0 and run.survival <= 35.0,
		"Opening %d reaches its first branch between 15 and 35 seconds" % instrument)
	print("Endless opening ", run.instrument(instrument).title, ": ", snappedf(run.survival, 0.1),
		" seconds to level ", run.level, ", ", run.stamina, " stamina left")

func _new_stage(record: String) -> Stage:
	var stage := Scene.instantiate() as Stage
	stage.settings_path = ""
	stage.progress_path = ""
	stage.endless_record_path = record
	root.add_child(stage)
	stage.set_process(false)
	root.focus_exited.disconnect(stage._lose_focus)
	root.focus_entered.disconnect(stage._gain_focus)
	if not stage.muted:
		stage._toggle_sound()
	return stage

func _button(container: Control, caption: String) -> Button:
	for child in container.get_children():
		if child is Button and child.text == caption:
			return child
	_check(false, "Missing button: " + caption)
	return null

func _click(button: Button) -> void:
	if button != null:
		_click_at(button.get_global_transform_with_canvas() * (button.size * 0.5))

func _click_at(at: Vector2) -> void:
	for down in [true, false]:
		_mouse_at(at, down)

func _mouse_at(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event, true)

func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)

func _frame(label: String) -> void:
	if not capture:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := capture_dir.path_join("endless-%dx%d-%s.jpg" % [image.get_width(), image.get_height(), label])
	_check(image.save_jpg(path, 0.93) == OK, "Capture " + label)

func _check(valid: bool, detail: String) -> void:
	if not valid:
		failures += 1
		push_error(detail)
