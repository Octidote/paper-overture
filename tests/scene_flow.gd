extends SceneTree

const SCENE = preload("res://stage.tscn")
const Model = preload("res://stage_model.gd")

func _initialize() -> void:
	call_deferred("_check_scene")

func _check_scene() -> void:
	var stage = SCENE.instantiate()
	root.add_child(stage)
	stage.set_process(false)
	await process_frame
	if not _focus_is("剧情模式"):
		_fail("The title did not focus Story.")
		return
	if not _check_title_motion(stage.title_backdrop):
		return
	_key(KEY_TAB)
	if not _focus_is("守台试炼"):
		_fail("Tab did not reach the trial entry.")
		return
	_key(KEY_TAB)
	if not _focus_is("玩法说明"):
		_fail("Tab did not reach the title guide.")
		return
	_key(KEY_ENTER)
	await process_frame
	if not stage.showing_guide or stage.title_backdrop.track_pointer or not _focus_is("返回"):
		_fail("Enter did not open the guide and pause the portrait tracking.")
		return
	_key(KEY_SPACE)
	await process_frame
	if stage.showing_guide or not stage.title_backdrop.track_pointer or not _focus_is("玩法说明"):
		_fail("Space did not return to the same menu item.")
		return
	_key(KEY_TAB)
	_key(KEY_SPACE)
	if not stage.muted or not _focus_is("声音关"):
		_fail("Space did not mute audio while keeping the same focus.")
		return
	_click(root.gui_get_focus_owner() as Button)
	if stage.muted or not _focus_is("声音开"):
		_fail("The sound button did not restore audio.")
		return
	_key(KEY_TAB)
	_key(KEY_TAB)
	_key(KEY_ENTER)
	if stage.model.state != Model.State.PREPARE or stage.cover.visible or stage.model.wave_count() != 5:
		_fail("Starting a round failed to show the playable scene.")
		return
	if stage.title_backdrop.is_processing():
		_fail("Title motion kept processing after entering the trial.")
		return
	stage.model.tick(Model.PREP)
	stage._arena_state_changed()
	_click(stage.transfer[0])
	if stage.model.equipped != 0 or stage.model.notes != 0:
		_fail("The plaque did not equip the instrument or also fired an attack.")
		return
	await create_timer(0.10).timeout
	stage._pause()
	if not stage.cover.visible or not stage.paused or stage.drum.playing:
		_fail("Pausing did not freeze the round and stop the backing track.")
		return
	_click(stage.transfer[2])
	if stage.model.equipped != 0 or stage.model.notes != 0:
		_fail("A paused click passed through to the battle HUD.")
		return
	await create_timer(0.10).timeout
	stage._pause()
	await create_timer(0.10).timeout
	stage._toggle_sound()
	if not stage.muted or stage.drum.playing:
		_fail("Muted mode retained audible playback.")
		return
	stage.model.state = Model.State.CHOOSE
	stage._arena_state_changed()
	var options: Array[Button] = []
	for node in stage.cover_copy.get_children():
		if node is Button:
			options.append(node)
	if options.size() != 3 or not stage.cover.visible:
		_fail("The interval did not create a three-card chooser.")
		return
	_click(options[0])
	if stage.model.levels[0] != 1 or stage.model.wave != 1 or stage.model.state != Model.State.PREPARE or stage.cover.visible:
		_fail("Clicking a card did not advance to the next count-in.")
		return
	stage.model.state = Model.State.WON
	stage._arena_state_changed()
	for node in stage.cover_copy.get_children():
		if node is Button and node.text == "再来一局":
			_click(node)
			break
	if stage.model.levels[0] != 0 or stage.model.wave != 0 or stage.model.lamps != 3:
		_fail("Restart did not reset the round.")
		return
	options.clear()
	stage.queue_free()
	await process_frame
	await create_timer(0.12).timeout
	print("PASS scene flow: title parallax, keyboard focus and sound, equipment without firing, pause click isolation, choices and restart")
	quit()

func _check_title_motion(backdrop: Control) -> bool:
	var area := Rect2(Vector2.ZERO, backdrop.size)
	var story := root.gui_get_focus_owner() as Button
	var story_start := story.get_global_rect()
	var title := story.get_parent().get_node("TitleWordmark") as TextureRect
	var title_start := title.get_global_rect()
	for y in [0.0, area.size.y / 2.0, area.size.y - 0.01]:
		for x in [0.0, area.size.x / 2.0, area.size.x - 0.01]:
			var point := Vector2(x, y)
			var direction := point / area.size * 2.0 - Vector2.ONE
			backdrop._move_layers(point, true, 1.0)
			var curtain: TextureRect = backdrop._curtains
			var figure: TextureRect = backdrop._figure
			if not curtain.position.is_equal_approx(backdrop._art_origin + direction * Vector2(6, 4)) \
					or not figure.position.is_equal_approx(backdrop._art_origin + direction * Vector2(16, 10)):
				_fail("Both menu layers should follow the pointer at different depths.")
				return false
			if not Rect2(curtain.position, curtain.size).encloses(area) \
					or not Rect2(figure.position, figure.size).encloses(area) or story.get_global_rect() != story_start:
				_fail("Parallax uncovered an edge or moved the button's click target.")
				return false
			if title.get_global_rect() != title_start:
				_fail("The title wordmark should stay fixed above the artwork.")
				return false
	backdrop._move_layers(Vector2.ZERO, false, 1.0)
	if backdrop._curtains.position != backdrop._art_origin or backdrop._figure.position != backdrop._art_origin:
		_fail("Both title layers should settle at the neutral position.")
		return false
	return true

func _click(button: Button) -> void:
	var center := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true, false]:
		var pointer := InputEventMouseButton.new()
		pointer.position = center
		pointer.global_position = center
		pointer.button_index = MOUSE_BUTTON_LEFT
		pointer.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		pointer.pressed = down
		root.push_input(pointer, true)

func _focus_is(value: String) -> bool:
	var button := root.gui_get_focus_owner() as Button
	return button != null and button.text == value

func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
