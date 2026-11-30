extends SceneTree

const Stage = preload("res://stage.gd")
const Model = preload("res://stage_model.gd")
const Run = preload("res://endless_run.gd")
const Scene = preload("res://stage.tscn")
var failures := 0
var capture := "--capture" in OS.get_cmdline_user_args()

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	_pressure()
	_capacity()
	_first_build()
	_long_run()
	var path := "user://endless-flow-%d.cfg" % OS.get_process_id()
	var stage := _new_stage(path)
	await process_frame
	_click(_button(stage.cover_copy, "无尽模式"))
	var run := stage.endless
	if run == null:
		_check(false, "Title button opens the endless map")
		quit(1)
		return
	_check(run.position == Run.START and run.unlocked == PackedByteArray([0, 1, 0]) and run.stamina == 5,
		"The starting run opens at the lantern town with one instrument")
	_check(stage.transfer[0].disabled and not stage.transfer[1].disabled and stage.transfer[2].disabled,
		"The fight HUD marks the unowned instruments")
	await _frame("town")
	stage._process(0.10)
	stage._pause()
	var stopped := run.phase
	stage._process(3.0)
	_check(run.phase == stopped and run.survival == 0.0, "Pause and count-in grant no survival time")
	stage._pause()
	for step in range(22):
		stage._process(0.1)
	run.monsters.clear()
	run._spawn_at = 500.0
	run.phase = Model.PREP + 2.0 * Model.BEAT
	run.spawn(run.position + Vector2(82, 0), 0)
	run._auto_cast()
	_check(run.shots.size() == 1 and run.notes == 0, "Suona automatically aims at a nearby enemy")
	stage._reset_clock()
	_click_at(Vector2(800, 420))
	_check(run.shots.size() == 2 and run.notes == 1 and run.shots[1].on_beat, "Mouse aim and a timed shot work during auto cooldown")
	_click_at(Vector2(800, 420))
	_check(run.notes == 1 and run.manual_ready_at > run.time + Model.BEAT, "Manual cooldown rejects a repeat click")
	for step in range(8):
		stage._process(0.1)
	_check(run.clears == 1 and run.drops.size() == 1 and run.drops[0].value == 1, "Defeating a paper demon produces experience")
	run.position = run.drops[0].position
	run._drop(run.position, 16)
	run.spawn(run.position + Vector2(300, 100), 2)
	stage._process(0.03)
	var phase := run.phase
	var survivor := run.monsters[0].position
	_check(run.state == Model.State.CHOOSE and stage.cover.visible and run.experience == 17, "Picking up enough experience opens the card chooser")
	stage._process(0.9)
	_check(run.phase == phase and run.monsters[0].position == survivor, "Upgrade choice freezes enemies and the beat")
	await _frame("upgrade")
	_key(KEY_1)
	_check(run.unlocked[0] == 1 and run.level == 2 and run.experience == 12 and run.state == Model.State.CHOOSE,
		"Extra experience carries across one choice and opens the earned follow-up")
	_key(KEY_3)
	_check(run.unlocked == PackedByteArray([1, 1, 1]) and run.experience == 4 and run.state == Model.State.FIGHT
		and run.phase == phase and run.monsters[0].position == survivor, "The third instrument unlocks and play resumes on the same tick")
	run.auto_ready_at.fill(0.0)
	var target := run.spawn(run.position + Vector2(61, 0), 2)
	var before := run.shots.size()
	run._auto_cast()
	_check(run.shots.size() == before + 3 and run.notes == 1, "All three unlocked instruments play independently")
	target.health = 0.0
	run.shots.clear()
	run.monsters.clear()
	run.position = Run.FOREST
	stage._process(0.0)
	_check(stage.endless_area.text == "松径", "Camera reaches the forest route")
	await _frame("forest")
	run.position = Run.THEATRE
	stage._process(0.0)
	_check(stage.endless_area.text == "野外戏台", "Camera reaches the open-air theatre")
	await _frame("theatre")
	stage._lose_focus()
	var survival := run.survival
	stage._process(1.0)
	_check(stage.paused and run.survival == survival, "Focus loss stops the survival timer")
	stage._pause()
	run.auto_ready_at.fill(INF)
	run.stamina = 2
	run.spawn(run.position, 0)
	run.spawn(run.position, 0)
	stage._process(0.025)
	_check(run.stamina == 1, "Simultaneous contact costs one stamina")
	var safe_until := run.safe_until
	run.spawn(run.position, 0)
	stage._process(0.1)
	_check(run.stamina == 1 and run.safe_until == safe_until, "Contact protection lasts a second")
	run.time = safe_until
	run.spawn(run.position, 0)
	stage._process(0.025)
	_check(run.state == Model.State.LOST and stage.cover.visible and stage.best_endless_clears == run.clears, "The final hit opens and saves the result")
	await _frame("result")
	var best := stage.best_survival
	_click(_button(stage.cover_copy, "再来一局"))
	_check(stage.endless != run and stage.endless.position == Run.START and stage.endless.level == 1
		and stage.endless.drops.is_empty() and stage.best_survival == best, "Restart resets the map and preserves the record")
	stage.free()
	await process_frame
	var reopened := _new_stage(path)
	_check(reopened.best_survival == best and best > 0 and reopened.best_endless_clears == run.clears,
		"The same best run is loaded after recreating the title")
	reopened.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if failures == 0:
		print("PASS endless: chapters stay separate, three districts, auto and manual, upgrades, contact, caps and save.")
	quit(1 if failures else 0)

func _pressure() -> void:
	var run := Run.new()
	run._random.seed = 812
	run.begin(false)
	for elapsed: float in [0.35, 30.0, 60.0, 180.0]:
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
		_check(sides.size() == (2 if elapsed >= 90.0 else 1), "Late crowds flank from two sides")
	run.monsters.clear()
	var leader := run.spawn(Run.START + Vector2(30, 0), 0)
	var second := run.spawn(leader.position + Vector2(17, 0), 2)
	second.health = 5
	var chain := Model.Chain.new()
	run._push(leader, Vector2.RIGHT, 500.0, chain, Color.WHITE)
	run._resolve_chain_hits()
	run._resolve_chain_hits()
	_check(second.health == 4.0 and run.best_chain == 1, "A flying defeated enemy can still damage the next enemy only once")

func _capacity() -> void:
	var run := Run.new()
	run.survival = 390.0
	for index in range(100):
		run._spawn_group()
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

func _long_run() -> void:
	var run := Run.new()
	run._random.seed = 120
	run.safe_until = INF
	run.begin(false)
	var route := [Vector2(670, 750), Vector2(940, 2070), Vector2(2970, 1900), Vector2(2800, 640)]
	var point := 0
	var peak := 0
	for tick in range(ceil(215.0 / Model.STEP)):
		if run.position.distance_to(route[point]) < 14.0:
			point = (point + 1) % route.size()
		run.tick(Model.STEP, run.position.direction_to(route[point]))
		if run.state == Model.State.CHOOSE:
			run.choose(run.choices % 3)
		peak = maxi(peak, run.monsters.size())
	_check(run.survival >= 214.0 and peak <= Run.MAX_ENEMIES and run.drops.size() <= Run.MAX_DROPS,
		"Fixed-step battle and drops stay bounded over a long run")
	print("Endless long run: ", snappedf(run.survival, 0.1), " seconds, peak ", peak, ", ", run.clears, " defeated")

func _first_build() -> void:
	var run := Run.new()
	run._random.seed = 716
	run.begin()
	for tick in range(ceili(92.0 / Model.STEP)):
		if run.state == Model.State.LOST or run.level >= 3:
			break
		if run.state == Model.State.CHOOSE:
			run.choose(0 if run.level == 1 else 2)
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
			move = toward if distance > 120.0 * 120.0 else (-toward if distance < 56.0 * 56.0 else Vector2.ZERO)
			if distance < 190.0 * 190.0 and Model.beat_near(run.phase):
				run.cast(toward)
		var drop_at := INF
		for drop in run.drops:
			var span := run.position.distance_squared_to(drop.position)
			if span < drop_at and (closest == null or distance > 69.0 * 69.0):
				drop_at = span
				move = run.position.direction_to(drop.position)
		run.tick(Model.STEP, move)
	_check(run.level >= 3 and run.stamina > 0 and run.unlocked == PackedByteArray([1, 1, 1]),
		"An ordinary opening can unlock all three instruments through combat and pickups")
	print("Endless opening: ", snappedf(run.survival, 0.1), " seconds to level ", run.level, ", ", run.stamina, " stamina left")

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
	var path := "res://build/endless-%dx%d-%s.jpg" % [image.get_width(), image.get_height(), label]
	_check(image.save_jpg(path, 0.93) == OK, "Capture " + label)

func _check(valid: bool, detail: String) -> void:
	if not valid:
		failures += 1
		push_error(detail)
