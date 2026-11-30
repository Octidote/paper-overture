extends SceneTree

const Model = preload("res://stage_model.gd")
const Stage = preload("res://stage.gd")
const StageProjection = preload("res://stage_projection.gd")

var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var map := StageProjection.new()
	var field := Model.FIELD
	var corners := [field.position, Vector2(field.end.x, field.position.y), field.end, Vector2(field.position.x, field.end.y)]
	var rim := [StageProjection.REAR_LEFT, StageProjection.REAR_RIGHT, StageProjection.FRONT_RIGHT, StageProjection.FRONT_LEFT]
	for index in range(corners.size()):
		_check(map.to_screen(corners[index]).distance_to(rim[index]) < 0.002, "Floor corner %d" % index)
	for x in range(9):
		for y in range(9):
			var point := field.position + field.size * Vector2(x, y) / 8.0
			_check(map.to_world(map.to_screen(point)).distance_to(point) < 0.002, "Projection round trip at %s" % point)

	var scene := Stage.new()
	scene.settings_path = ""
	root.add_child(scene)
	scene.set_process(false)
	scene._toggle_sound()
	for index in range(3):
		scene._start_story_battle()
		var model := scene.model
		model.tick(Model.PREP)
		model.equipped = index
		model.position = Vector2(field.position.x + 69.0, 336.0)
		var direction := Vector2(-0.82, -0.57).normalized()
		var target := model.position + direction * 48.0
		var monster := model.spawn(target, 0)
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = scene.arena.get_global_transform_with_canvas() * map.to_screen(target)
		scene._unhandled_input(press)
		_check(model.shots.size() == 1 and model.aim.distance_to(direction) < 0.002, "Projected mouse aim for instrument %d" % index)
		var shot := scene.arena.attack_pose
		_check(shot != null and model.shots.has(shot), "Accepted input immediately starts the corresponding pose")
		if shot != null:
			scene._pause()
			scene._process(0.10)
			_check(is_zero_approx(shot.age), "Pausing freezes the pose and wave together")
			scene._pause()
			scene._process(Model.STEP * 1.1)
			_check(shot.age > 0.0, "The pose and wave clock advance together after resume")
			scene._equip((index + 1) % 3)
			_check(scene.arena.attack_pose == null and shot.instrument == index and shot.direction.distance_to(direction) < 0.002,
				"Switching clears the held pose and preserves the travelling wave")
		for step in range(9):
			model.tick(Model.STEP)
		_check(monster.velocity.length() > 100.0, "Projected aim hits target with instrument %d" % index)
		_check(model.events.any(func(event: Dictionary) -> bool: return event.kind == "hit" and event.direct and event.on_beat),
			"Direct hits supply their timing to the paper effects")

	var model := Model.new()
	model.begin()
	model.tick(Model.PREP)
	var exits := [
		[Vector2(field.position.x + 1.0, 240.0), Vector2.LEFT],
		[Vector2(field.end.x - 1.0, 240.0), Vector2.RIGHT],
		[Vector2(480.0, field.position.y + 1.0), Vector2.UP],
		[Vector2(480.0, field.end.y - 1.0), Vector2.DOWN],
	]
	for index in range(exits.size()):
		var at: Vector2 = exits[index][0]
		var direction: Vector2 = exits[index][1]
		var clipped := StageProjection.clip_floor_segment(at, at + direction * 50.0)
		_check(clipped.size() == 2 and clipped[1].distance_to(at + direction) < 0.002, "Clip at edge %d" % index)
		var monster := model.spawn(at, index % 3)
		monster.velocity = direction * 420.0
		monster.stun = 0.1
		model.tick(Model.STEP)
		var event: Dictionary = model.events.back()
		_check(not model.monsters.has(monster) and model.clears == index + 1, "Immediate ejection across edge %d" % index)
		_check(event.kind == "out" and event.enemy == monster.kind and StageProjection.near_edge(event.position) == index, "Fall data for edge %d" % index)
		scene.arena.push_event(event)
	scene.arena.update_effects(0.20)
	scene.starting_view = Model.State.FIGHT
	scene.model.state = Model.State.CHOOSE
	scene._toggle_sound()
	_check(not scene.muted, "Wave transition is tested with audio on")
	scene._process(0.01)
	_check(not scene.cover.visible, "The last fall stays visible before the choice cards")
	scene._process(0.03)
	_check(scene.impact_audio._last_drop >= 0.0, "The last monster still sounds as it reaches the box")
	await create_timer(0.27).timeout
	scene._process(0.25)
	_check(scene.arena.has_falling(), "Fall is still visible at half a second")
	scene._process(0.13)
	_check(not scene.arena.has_falling(), "Fall effects expire")
	_check(scene.cover.visible and scene.starting_view == Model.State.CHOOSE, "Choice cards open after the fall")
	scene.queue_free()
	await process_frame
	await create_timer(0.12).timeout
	if not failed:
		print("PASS projection, three mouse attacks, pose pause / resume and swap, direct hit cues, four ejection edges")
	quit(1 if failed else 0)

func _check(condition: bool, reason: String) -> void:
	if not condition:
		failed = true
		push_error(reason)
