extends SceneTree

const Model = preload("res://stage_model.gd")
const Stage = preload("res://stage.gd")
const Tutorial = preload("res://tutorial.gd")

var stage: Stage
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()
var sound := "--sound" in OS.get_cmdline_user_args()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	stage = Stage.new()
	root.add_child(stage)
	stage.set_process(false)
	stage._toggle_sound()
	await _checkpoint("menu")
	_click(_button("剧情模式"))
	_check(stage.story_intro and not stage._live(), "Mouse opens the story playbill")
	await _checkpoint("intro")
	_key(KEY_ESCAPE)
	await process_frame
	_key(KEY_ENTER)
	await process_frame
	_check(stage.story_intro, "Keyboard opens story from the menu")
	_key(KEY_ENTER)
	await _checkpoint("move")
	var game := stage.model
	_check(game.practicing and stage.tutorial.step == Tutorial.Step.MOVE and stage.arena.show_practice_marker, "First lesson shows the movement marker")

	stage._lose_focus()
	var paused_at := game.time
	_ticks(12)
	_check(stage.paused and game.time == paused_at, "Losing focus freezes the active lesson")
	_click(_button("返回主菜单"))
	_check(stage.confirming_exit and stage.paused, "Quitting a run asks for confirmation")
	_key(KEY_ESCAPE)
	_check(not stage.confirming_exit and stage.paused, "Cancel keeps the active lesson")
	_click(_button("继续"))
	for count in range(100):
		game.tick(Model.STEP, game.position.direction_to(Tutorial.MARKER) if game.position.distance_to(Tutorial.MARKER) > 3.0 else Vector2.ZERO)
		_ticks(1)
		if stage.tutorial.step == Tutorial.Step.AIM:
			break
	_check(stage.tutorial.step == Tutorial.Step.AIM, "Moving to the marker starts aiming")
	if stage.tutorial.target_ids.is_empty():
		quit(1)
		return
	await _checkpoint("aim")

	var first_target := stage.tutorial.target_ids[0]
	_shoot(Vector2(545, 330))
	_ticks(160)
	_check(stage.tutorial.step == Tutorial.Step.AIM and stage.tutorial.target_ids[0] == first_target, "A miss remains on the same input")
	_shoot(game.monsters[0].position)
	_ticks(180)
	_check(stage.tutorial.step == Tutorial.Step.BEAT, "Suona sends the practice target out")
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
	await _checkpoint("pipa")

	_shoot(game.monsters[0].position)
	_ticks(200)
	_check(stage.tutorial.step == Tutorial.Step.PIPA, "The wrong instrument cannot complete the line lesson")
	_key(KEY_1)
	_shoot(game.monsters[0].position)
	_ticks(85)
	_check(stage.tutorial.step == Tutorial.Step.BELLS, "One pipa shot hits both targets")
	await _checkpoint("bells")
	_click(stage.transfer[2])
	_shoot(game.monsters[0].position)
	_ticks(85)
	_check(stage.tutorial == null and stage.model.lamps == 3 and stage.model.wave_count() == 2, "Bells complete training and light all three lamps")
	_check(stage.model.wave_data().spawns.size() == 13, "Story uses the first four spawn groups")

	_ticks(265)
	for index in range(3):
		stage.model.spawn(Model.LAMP, 0)
	_ticks(1)
	_check(stage.model.state == Model.State.LOST and _button("重试实战") != null, "Losing all lamps offers a battle retry")
	await _checkpoint("failure")
	_click(_button("重试实战"))
	_check(stage.tutorial == null and stage.model.lamps == 3 and stage.model.state == Model.State.PREPARE, "Retry skips training and resets lamps")
	if sound:
		stage._toggle_sound()
	await _checkpoint("battle")
	await _play_battle()
	_check(stage.model.state == Model.State.WON and stage.model.choices == 1 and stage.cover.visible, "Won both waves, chose once, and opened the result")
	_check(_button("重玩第一关") != null, "The story result can replay the level")
	await _checkpoint("result")
	_click(_button("返回主菜单"))
	await _checkpoint("returned")
	_click(_button("守台试炼"))
	_check(stage.mode == Stage.Mode.TRIAL and stage.model.wave_count() == 5, "Mouse still opens all five trial waves")
	await create_timer(0.12).timeout
	stage._pause()
	_click(_button("返回主菜单"))
	_click(_button("结束本局"))
	_check(stage.model.state == Model.State.READY and not stage.paused, "Confirmed exit returns to the menu")
	stage._stop_audio()
	await create_timer(0.12).timeout
	stage.queue_free()
	await process_frame
	if failures == 0:
		print("PASS story entrances, five lessons, retries, focus pause, two waves and return to trial. Audio driver: ", AudioServer.get_driver_name())
	quit(1 if failures else 0)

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
