extends SceneTree

const Scene = preload("res://stage.tscn")
const Stage = preload("res://stage.gd")
const Boss = preload("res://curtain_boss.gd")
const Model = preload("res://stage_model.gd")
const Sleeve = preload("res://boss_sleeve_art.gd")
const OPEN_AT := Boss.SWEEP_END + Boss.RECOVER_TIME
const CLOSE_AT := OPEN_AT + Boss.OPEN_TIME

var stage: Stage
var run: Boss
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	stage = Scene.instantiate() as Stage
	stage.settings_path = ""
	stage.progress_path = ""
	root.add_child(stage)
	root.focus_exited.disconnect(stage._lose_focus)
	root.focus_entered.disconnect(stage._gain_focus)
	stage.set_process(false)
	if "--sound" not in OS.get_cmdline_user_args():
		stage._toggle_sound()
	await process_frame
	_key(KEY_ENTER)
	await process_frame
	_check(not _button("单轮试打").visible, "The trial button is hidden for other chapters")
	_key(KEY_RIGHT)
	_key(KEY_DOWN)
	await _frame("chapter-select")
	_check(_button("单轮试打").visible, "Chapter four offers the trial")
	_key(KEY_TAB)
	_key(KEY_TAB)
	_check(root.gui_get_focus_owner() == _button("单轮试打"), "Tab reaches the trial button")
	_key(KEY_ENTER)
	run = stage.boss
	if run == null:
		quit(1)
		return
	_check(run.position == Boss.START and stage.boss_hint.text == "躲开横扫", "The practice begins at the same marked spot")
	_at(0.72)
	await _frame("windup")
	_at(Boss.SWEEP_WINDUP + 0.24)
	_check(run.outcome == Boss.Outcome.HURT and run.stamina == 2 and run.health_remaining() == 5,
		"The moving sleeve hits a stationary player once")
	_at(OPEN_AT + 0.36)
	_check(_has_label("被水袖扫中") and stage.model.state == Model.State.LOST, "A hit has its own retry screen")
	_retry()
	_at(0.25, Vector2.DOWN)
	_equip(0)
	_at(Boss.SWEEP_WINDUP + 0.14)
	await _frame("sweep")
	if capture:
		var art := stage.arena._boss_art
		var hem := art.hands[0] + Sleeve.hem_offset(-1.0, art.cloth_angles[0])
		var footprint := stage.arena.projection.to_screen(Boss.sleeve_point(run.age))
		_check(hem.distance_to(footprint - Vector2(0, 8)) < 0.1, "The sleeve hem is synchronized with its footprint")
	_at(Boss.SWEEP_END - 0.14)
	_aim(Boss.MASK_POINT)
	_check(stage.model.shots.size() == 1, "An early press still creates a real wave")
	_at(OPEN_AT + 0.14)
	_check(run.outcome == Boss.Outcome.PENDING and stage.boss_hint.text == "瞄准面具", "A wave that already passed the mask cannot hit when it opens")
	await _frame("opening")
	if capture:
		_check(stage.arena._boss_art.face.distance_to(stage.arena.projection.to_screen(Boss.MASK_POINT)) < 0.1,
			"The revealed artwork and the target share a point")
	var before := run.age
	stage._lose_focus()
	stage._process(0.27)
	_check(stage.paused and run.age == before, "Focus loss freezes the exposed mask")
	stage._gain_focus()
	_key(KEY_ESCAPE)
	_aim(run.position + Vector2(180, 22))
	_at(OPEN_AT + 0.72)
	_check(run.outcome == Boss.Outcome.PENDING, "A wave aimed away from the mask misses")
	_aim(Boss.MASK_POINT)
	_check(run.health_remaining() == 5, "Health stays full until the sound wave reaches the mask")
	_at(OPEN_AT + 0.89)
	_check(run.outcome == Boss.Outcome.HIT and not run.on_beat_hit and run.health_remaining() == 4,
		"An off-beat aimed pipa wave cracks the mask only on contact")
	await _frame("impact")
	_at(OPEN_AT + 1.31)
	_check(_has_label("打中面具") and not stage._chapter_cleared.has(4), "Practice success does not clear the chapter")
	await _frame("result")
	_retry()
	_at(0.25, Vector2.DOWN)
	_at(0.22 + run.age, Vector2.RIGHT)
	_equip(1)
	_at(4.0 * Model.BEAT)
	stage.preferences.keys[4] = KEY_J
	stage.model.aim = run.position.direction_to(Boss.MASK_POINT)
	_key(KEY_J)
	_at(4.0 * Model.BEAT + 0.22)
	_check(run.outcome == Boss.Outcome.HIT and run.on_beat_hit, "The timed suona cone hits from the side via the custom key")
	_at(4.0 * Model.BEAT + 0.7)
	_retry()
	_at(0.62, Vector2.DOWN)
	_equip(2)
	_at(OPEN_AT + 0.04)
	_aim(Boss.MASK_POINT)
	_at(OPEN_AT + 0.40)
	_check(run.outcome == Boss.Outcome.PENDING, "Bells outside their normal range cannot hit the mask")
	_at(run.age + 0.57, Vector2.UP)
	_at(OPEN_AT + 1.14)
	_aim(run.position + Vector2(180, 22))
	_at(OPEN_AT + 1.38)
	_check(run.outcome == Boss.Outcome.HIT, "The nearer bell ring hits regardless of aim")
	_at(OPEN_AT + 1.94)
	_retry()
	_at(0.26, Vector2.DOWN)
	_at(CLOSE_AT + 0.45)
	_check(run.outcome == Boss.Outcome.TIMEOUT and _has_label("错过破绽"), "Waiting safely gets the timeout result")
	_check(not stage._chapter_cleared.has(4) and not stage.boss_finale.visible, "Boss outcomes keep the existing story flow")
	_click(_button("返回选关"))
	_check(stage.showing_chapters and stage._chapter_pick == 3 and stage.boss == null, "Return goes to the fourth card")
	_click(_button("开始关卡"))
	_check(stage.boss != null and not stage.boss.one_round and stage.boss.phase == Boss.Phase.REVEAL, "Normal chapter entry still reveals the full boss")
	stage.free()
	if failures == 0:
		print("PASS boss trial: entry, sweep, focus freeze, early shot, aim, range, three instruments, timeout, retry and normal entry.")
	quit(1 if failures else 0)

func _at(wanted: float, motion := Vector2.ZERO) -> void:
	while run.age < wanted and run.phase not in [Boss.Phase.LOST, Boss.Phase.WON]:
		run.tick(Model.STEP, motion)
		stage._process_boss(0.0)

func _retry() -> void:
	_click(_button("再试一次"))
	run = stage.boss
	_check(run.age == 0.0 and run.position == Boss.START and run.outcome == Boss.Outcome.PENDING,
		"Retry restores the beginning of the trial")

func _equip(index: int) -> void:
	_key(stage.preferences.keys[index + 5])

func _aim(world: Vector2) -> void:
	stage._reset_clock()
	_click_at(stage.arena.get_global_transform_with_canvas() * stage.arena.projection.to_screen(world))

func _key(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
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

func _button(caption: String) -> Button:
	for child in stage.cover_copy.get_children():
		if child is Button and child.text == caption:
			return child
	_check(false, "Missing button " + caption)
	return null

func _has_label(caption: String) -> bool:
	for child in stage.cover_copy.get_children():
		if child is Label and child.text == caption:
			return true
	return false

func _frame(label: String) -> void:
	if not capture:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	_check(frame.save_jpg("res://build/boss-combat-qa/%dx%d-%s.jpg" % [frame.get_width(), frame.get_height(), label], 0.92) == OK,
		"Saved trial frame")

func _check(valid: bool, message: String) -> void:
	if not valid:
		failures += 1
		push_error(message)
