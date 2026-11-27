extends SceneTree

const Stage = preload("res://stage.gd")
const Model = preload("res://stage_model.gd")
const Chapter = preload("res://chapter_two.gd")
const SCENE = preload("res://stage.tscn")

var stage: Stage
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()
var sound := "--sound" in OS.get_cmdline_user_args()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_check_interactions()
	stage = SCENE.instantiate() as Stage
	root.add_child(stage)
	stage.set_process(false)
	if not sound:
		stage._toggle_sound()
	stage._open_story()
	stage.story_intro = false
	stage.model.state = Model.State.WON
	stage._arena_state_changed()
	_click_button("下一关")
	_key(KEY_ESCAPE)
	await process_frame
	_check(stage.chapter_view == Stage.ChapterView.PREVIEW and _button("入场").has_focus(), "Reveal focuses Enter Stage")
	await _frame("entry")
	_key(KEY_ENTER)
	var practice := stage.model
	_check(practice.practicing and practice.chapter.side == -1 and practice.monsters[0].sheltered, "Practice starts left with one right-side shadow")
	await _frame("practice")

	_wait_shot(1, false)
	_shoot(Chapter.AXIS)
	_ticks(26)
	_check(practice.chapter.side == -1 and stage.feedback == "偏拍", "Offbeat axis contact cannot turn the screen")
	_wait_shot(1, true)
	_shoot(Chapter.AXIS + Vector2(40, 0))
	_ticks(28)
	_check(practice.chapter.side == -1, "The suona fan edge cannot turn the screen")
	practice.position = Vector2(829, 251)
	_wait_shot(0, true)
	_shoot(Chapter.PRACTICE_SHADOW)
	_ticks(50)
	_check(practice.monsters[0].sheltered and practice.monsters[0].velocity == Vector2.ZERO, "Direct sound leaves a concealed shadow in place")
	practice.position = Chapter.START
	_wait_shot(0, false)
	_shoot(Chapter.INLET)
	_ticks(56)
	_check(practice.monsters[0].sheltered, "Borrowing along the empty left route misses the right shadow")
	_wait_shot(0, true)
	_shoot(Chapter.AXIS)
	_check(practice.chapter.side == -1, "The axis waits for the traveling shot")
	_ticks(26)
	_check(practice.chapter.side == 1 and stage.feedback == "已换向", "An on-beat axis hit turns the screen")
	await _frame("right-route")
	_wait_shot(0, false)
	_shoot(Chapter.INLET)
	_ticks(31)
	_check(practice.shots.any(func(note: Model.Shot) -> bool: return note.borrowed and note.direction == Vector2.RIGHT and not note.on_beat),
		"Offbeat borrowing still launches the selected route")
	await _frame("borrow")
	var held := practice.time
	stage._lose_focus()
	_ticks(20)
	_check(stage.paused and practice.time == held, "Focus loss freezes the fight and the borrowed shot")
	_click_button("继续")
	for index in range(320):
		if stage.model != practice:
			break
		_ticks(1)
	_check(stage.model.state == Model.State.PREPARE and stage.model.lamps == 3 and stage.model.chapter.side == 1,
		"Borrowed ejection opens a fresh four-beat battle with three lamps")
	await _frame("count-in")
	_ticks(267)
	for index in range(3):
		stage.model.spawn(Model.LAMP, 0)
	_ticks(2)
	_check(stage.model.state == Model.State.LOST and _button("重试第二关") != null, "Three lamp losses bring up the chapter retry")
	await _frame("defeat")
	_click_button("重试第二关")
	_check(stage.model.state == Model.State.PREPARE and stage.model.lamps == 3 and not stage.model.chapter.training,
		"Retry starts directly at the chapter count-in")
	await _play_battle(true)
	_check(_button("重玩第二关") != null and _button("下一关") == null, "Victory has chapter replay and no third-chapter action")
	await _frame("victory")
	_click_button("重玩第二关")
	_check(stage.model.practicing and stage.model.chapter.side == -1, "Replay returns to practice")
	stage._start_chapter_two(false)
	await _play_battle(false)
	_click_button("返回主菜单")
	_check(stage.model.chapter == null and not stage.arena._theatre and stage.model.state == Model.State.READY, "Returning restores the original stage and menu")
	if failures == 0:
		print("PASS chapter two: axis, both borrow routes, concealment, switched paper, lamp defense, loss, retry and two full clears")
	stage._stop_audio()
	await create_timer(0.1).timeout
	quit(1 if failures else 0)

func _play_battle(early: bool) -> void:
	var game := stage.model
	_ticks(260)
	_wait_shot(0, true)
	_shoot(Chapter.AXIS)
	_ticks(20)
	_check(game.chapter.side == -1, "Left-facing borrow is available during the real battle")
	_wait_shot(0, true)
	_shoot(Chapter.INLET)
	_ticks(120)
	_check(game.chapter.shadows_cleared(game.monsters) == 2, "A pipa borrow pierces and ejects both aligned left shadows")
	if early:
		_wait_shot(0, true)
		_shoot(Chapter.AXIS)
		_ticks(22)
	_check(game.chapter.side == (1 if early else -1), "The screen is set ahead of the next hideout")
	await _defend_until(15)
	_home()
	if early:
		await _defend_until(16)
		_check(game.chapter.moving_entered and game.chapter.shadow_side == 1, "Moving shadows first appear on the right")
	else:
		await _defend_until(22)
		_check(game.chapter.warning_side(game.phase, Model.PREP, Model.BEAT) == -1 and game.chapter.warning_active(game.monsters),
			"Left hideout flashes exactly two beats before the switch")
		await _frame("warning")
		await _defend_until(24)
		_check(game.chapter.shadow_side == -1 and game.chapter.side == -1, "Papercuts switch into the pre-aligned left route")
		await _frame("switched")
	_home()
	_wait_shot(1, true)
	_shoot(Chapter.INLET)
	_ticks(110)
	_check(game.chapter.shadows_cleared(game.monsters) == 4, "Suona borrowed along the correct route clears the moving pair")
	_check(early == (game.chapter.shadow_side == 1), "The chosen attack succeeds on the intended side of the switch")
	await _defend_until(105)
	for index in range(100):
		if stage.cover.visible:
			break
		_ticks(1)
	_check(game.state == Model.State.WON and game.lamps > 0 and game.choices == 0, "The continuous fight clears with a lamp left and no upgrade stop")
	print("CHAPTER 2 ", "early" if early else "prepared", " plan: ",
		snappedf(game.phase - Model.PREP, 0.1), " seconds, ", game.lamps, " lamps, ", game.clears, " ejections")

func _check_interactions() -> void:
	var game := Model.new()
	game.chapter = Chapter.new()
	game.chapter.begin_practice(game)
	game.chapter.side = 1
	var lead := game.spawn(Vector2(760, 134), 0)
	var rear := game.spawn(Vector2(800, 134), 2)
	var shot := game.cast(game.position.direction_to(Chapter.INLET))
	var latched := false
	var outgoing: Model.Shot
	for index in range(72):
		game.tick(Model.STEP)
		for event in game.events:
			if event.kind == "screen_borrow":
				latched = event.side == 1
				game.chapter.side = -1
		game.events.clear()
		for note in game.shots:
			if note.borrowed:
				outgoing = note
	_check(latched and outgoing != null and outgoing.direction == Vector2.RIGHT and outgoing.id == shot.id and game.notes == 1,
		"The exit is latched at the inlet, preserving the shot and its stats")
	_check(outgoing != null and outgoing.hits.has(lead.id) and game.best_chain > 0 and outgoing.chain.contacts.has(rear.id),
		"A borrowed suona shot transfers a real chain collision")
	var defender := Model.new()
	defender.chapter = Chapter.new()
	defender.chapter.begin_battle(defender)
	defender.begin(false)
	defender.equipped = 2
	defender.position = Vector2(480, 243)
	var attacker := defender.spawn(Vector2(480, 326), 0)
	var bells := defender.cast(Vector2.DOWN)
	for index in range(16):
		defender.tick(Model.STEP)
	_check(bells != null and bells.device == Chapter.Device.NONE and bells.hits.has(attacker.id)
		and attacker.velocity.y > 0.0 and defender.lamps == 3, "Bells defend the lamps without activating screen hardware")

func _defend_until(beat: int) -> void:
	var game := stage.model
	var target_time := Model.PREP + beat * Model.BEAT
	var ticks := 0
	while game.state == Model.State.FIGHT and game.phase + 0.000001 < target_time:
		var threat: Model.Monster
		var closest := INF
		for monster in game.monsters:
			var distance := monster.position.distance_to(Model.LAMP)
			if not monster.sheltered and monster.velocity.length() < 94.0 and distance < closest:
				threat = monster
				closest = distance
		if threat != null:
			var desired := threat.position.move_toward(Model.LAMP, 83.0)
			game.position = game.position.move_toward(desired, Model.PLAYER_SPEED * Model.STEP)
			var outward := Model.LAMP.direction_to(threat.position)
			var distance := game.position.distance_to(threat.position)
			if outward.dot(game.position.direction_to(threat.position)) > 0.70 and Model.beat_near(game.phase):
				var instrument := 2 if distance < 130.0 and closest < 153.0 else 1
				if distance < (145.0 if instrument == 2 else 200.0) and _ready_shot(instrument):
					stage._equip(instrument)
					_shoot(threat.position)
		_ticks(1)
		ticks += 1
		if ticks % 160 == 0:
			await process_frame

func _home() -> void:
	for index in range(220):
		var game := stage.model
		if game.position.distance_to(Chapter.START) < 2.0:
			break
		game.position = game.position.move_toward(Chapter.START, Model.PLAYER_SPEED * Model.STEP)
		_ticks(1)

func _wait_shot(instrument: int, on_beat: bool) -> void:
	stage._equip(instrument)
	for index in range(240):
		var game := stage.model
		var beat := roundi(game.phase / Model.BEAT)
		var distance := absf(game.phase - beat * Model.BEAT)
		var rhythm := distance < 0.025 and beat != game.last_good_beat if on_beat else distance > 0.14
		if rhythm and _ready_shot(instrument):
			return
		_ticks(1)
	_check(false, "Timed out finding a playable note")

func _ready_shot(instrument: int) -> bool:
	var game := stage.model
	return game.state == Model.State.FIGHT and game.time >= game.ready_at[instrument] and game.time >= game.last_fire + 0.22

func _ticks(count: int) -> void:
	for index in range(count):
		stage._process(Model.STEP)

func _shoot(at: Vector2) -> void:
	stage._reset_clock()
	_click(stage.arena.get_global_transform_with_canvas() * stage.arena.projection.to_screen(at))

func _button(text: String) -> Button:
	for child in stage.cover_copy.get_children():
		if child is Button and child.text == text:
			return child
	return null

func _click_button(text: String) -> void:
	var button := _button(text)
	_check(button != null, "Expected button " + text)
	if button != null:
		_click(button.get_global_transform_with_canvas() * (button.size * 0.5))

func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)

func _frame(name: String) -> void:
	await process_frame
	if capture:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var output := "res://build/chapter-two-%dx%d-%s.jpg" % [image.get_width(), image.get_height(), name]
		_check(image.save_jpg(output, 0.94) == OK, "Save capture " + name)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
