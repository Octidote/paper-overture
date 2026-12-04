extends SceneTree

const SCENE = preload("res://stage.tscn")
const Model = preload("res://stage_model.gd")

func _initialize() -> void:
	call_deferred("_check_scene")

func _check_scene() -> void:
	var stage = SCENE.instantiate()
	var config_path := OS.get_temp_dir().path_join("paper-overture-settings-%d.cfg" % OS.get_process_id())
	stage.settings_path = config_path
	stage.endless_record_path = ""
	root.add_child(stage)
	stage.set_process(false)
	await process_frame
	if stage.muted or stage.fullscreen or not _focus_is("剧情模式") or _button(stage.cover_copy, "玩法说明") != null:
		_fail("The title did not focus Story.")
		return
	if not _check_title_motion(stage.title_backdrop):
		return
	if not _check_menu_hover(stage):
		return
	_key(KEY_TAB)
	if not _focus_is("无尽模式"):
		_fail("Tab did not reach the endless entry.")
		return
	_key(KEY_TAB)
	if not _focus_is("自定义模式"):
		_fail("Tab did not reach custom music mode.")
		return
	_key(KEY_TAB)
	if not _focus_is("设置"):
		_fail("Tab did not reach Settings.")
		return
	_key(KEY_ENTER)
	await process_frame
	if not stage.showing_settings or stage.title_backdrop.track_pointer or not _focus_is("声音开"):
		_fail("Enter did not open Settings and focus the sound control.")
		return
	_key_event(KEY_SPACE, true)
	var sound := root.gui_get_focus_owner() as Button
	var keyboard_press := sound.get_theme_stylebox("pressed") as StyleBoxTexture
	if sound.get_draw_mode() != BaseButton.DRAW_PRESSED or keyboard_press.texture != stage._jade_paper:
		_fail("Keyboard activation away from the pointer did not use the non-hover press state.")
		return
	_key_event(KEY_SPACE, false)
	if not stage.muted or not _focus_is("声音关") or stage.sound_button.text != "声音关":
		_fail("Space did not mute audio while keeping the same focus.")
		return
	_click(root.gui_get_focus_owner() as Button)
	if stage.muted or not _focus_is("声音开"):
		_fail("The sound button did not restore audio.")
		return
	_move_pointer(Vector2(10, 10))
	if sound.get_draw_mode() != BaseButton.DRAW_NORMAL:
		_fail("The clicked button retained the hover state after the pointer left.")
		return
	var music := stage.cover_copy.find_child("MusicVolume", true, false) as HSlider
	var effects := stage.cover_copy.find_child("EffectsVolume", true, false) as HSlider
	var beat := stage.cover_copy.find_child("BeatVolume", true, false) as HSlider
	var music_bus := AudioServer.get_bus_index(&"Music")
	var effects_bus := AudioServer.get_bus_index(&"Effects")
	var beat_bus := AudioServer.get_bus_index(&"Beat")
	music.value = 0
	if not AudioServer.is_bus_mute(music_bus) or AudioServer.is_bus_mute(beat_bus):
		_fail("Muting the soundtrack must leave rhythm cues enabled.")
		return
	music.value = 40
	effects.value = 0
	beat.value = 0
	if not is_equal_approx(AudioServer.get_bus_volume_db(music_bus), linear_to_db(0.4)) \
			or not AudioServer.is_bus_mute(effects_bus) or not AudioServer.is_bus_mute(beat_bus) \
			or AudioServer.is_bus_mute(music_bus):
		_fail("Music, effects and rhythm cues must have independent levels.")
		return
	effects.value = 65
	beat.value = 55
	_click(_button(stage.cover_copy.get_child(0), "显示"))
	await process_frame
	var picker := stage._fps_choice as OptionButton
	if picker.item_count != 4 or picker.selected != 0:
		_fail("The display settings should offer all four caps, starting at unlimited.")
		return
	picker.select(2)
	picker.item_selected.emit(2)
	_click(stage.cover_copy.find_child("Vsync", true, false) as Button)
	if Engine.max_fps != 60 or stage.preferences.vsync:
		_fail("The frame cap and VSync changes must apply immediately.")
		return
	if DisplayServer.get_name() != "headless":
		var window_size := root.size
		_click(stage.settings_display)
		await create_timer(0.15).timeout
		var saved := ConfigFile.new()
		if root.mode != Window.MODE_FULLSCREEN or stage.settings_display.text != "全屏模式" \
				or saved.load(config_path) != OK or saved.get_value("display", "fullscreen", false) != true:
			_fail("Selecting fullscreen did not apply and save the new display mode.")
			return
		_click(stage.settings_display)
		await create_timer(0.15).timeout
		if root.mode != Window.MODE_WINDOWED or root.size != window_size or stage.settings_display.text != "窗口模式":
			_fail("Returning to windowed mode did not restore the original window size.")
			return
	_click(_button(stage.cover_copy.get_child(0), "操作"))
	await process_frame
	_click(stage._key_buttons[5])
	_key(KEY_A)
	if stage.preferences.keys[5] != KEY_1 or stage._capture_key != 5 or not stage._key_status.text.contains("已分配"):
		_fail("An occupied key should keep the binding prompt open.")
		return
	_key(KEY_ESCAPE)
	if not stage.showing_settings or stage._capture_key != -1:
		_fail("Esc should cancel recording a key without closing Settings.")
		return
	_click(stage._key_buttons[5])
	_key(KEY_F)
	_click(_button(stage.cover_copy.get_child(0), "恢复本页默认"))
	if stage.preferences.keys[5] != KEY_1 or stage.preferences.volumes[1] != 40 or Engine.max_fps != 60:
		_fail("Reset must restore only the current settings page.")
		return
	await process_frame
	_click(stage._key_buttons[5])
	_key(KEY_F)
	if stage.transfer_keys[0].text != "F":
		_fail("The instrument plaque should display the new shortcut.")
		return
	_key(KEY_ESCAPE)
	await process_frame
	if stage.showing_settings or not stage.title_backdrop.track_pointer or not _focus_is("设置"):
		_fail("Esc did not return to the title's Settings button.")
		return
	_key(KEY_ENTER)
	await process_frame
	_click(_button(stage.cover_copy.get_child(0), "返回"))
	await process_frame
	if stage.showing_settings or not _focus_is("设置"):
		_fail("The Back button did not return to Settings on the title.")
		return
	_key(KEY_TAB)
	_key(KEY_TAB)
	_key(KEY_ENTER)
	await process_frame
	if not stage._choosing_starter or stage.endless != null:
		_fail("The title should open the starter picker without starting combat.")
		return
	_key(KEY_LEFT)
	if get_root().gui_get_focus_owner() != stage.cover_copy.get_node_or_null("EndlessStarter0"):
		_fail("The starter picker did not follow arrow focus.")
		return
	_key(KEY_3)
	_key(KEY_F)
	if stage._starter_index != 0 or stage.endless != null:
		_fail("A rebound instrument key should change the preview only.")
		return
	var bells_card := stage.cover_copy.get_node("EndlessStarter2") as Button
	var suona_card := stage.cover_copy.get_node("EndlessStarter1") as Button
	_move_pointer(_button_center(bells_card))
	_move_pointer(_button_center(suona_card))
	if stage._starter_index != 1 or not stage._starter_outlines[1].visible or stage._starter_outlines[2].visible \
			or not suona_card.has_focus() or (suona_card.get_theme_stylebox("hover") as StyleBoxTexture).texture != stage._seal_paper:
		_fail("Hover should move the preview, red finish and outline together.")
		return
	_move_pointer(Vector2(780, 640))
	if stage._starter_index != 1 or stage.endless != null:
		_fail("Leaving a plaque should keep its selection without committing.")
		return
	var repeat := InputEventKey.new()
	repeat.keycode = KEY_ENTER
	repeat.physical_keycode = KEY_ENTER
	repeat.pressed = true
	repeat.echo = true
	root.push_input(repeat, true)
	if stage.endless != null:
		_fail("Holding Enter opened a run through key repeat.")
		return
	_key(KEY_TAB)
	_key(KEY_TAB)
	_key(KEY_TAB)
	if not stage._starter_back.has_focus():
		_fail("Tab must reach the return action.")
		return
	_key(KEY_ENTER)
	if stage._choosing_starter or stage.endless != null:
		_fail("Enter on the return action launched the game.")
		return
	_click(_button(stage.cover_copy, "无尽模式"))
	await process_frame
	_key(KEY_ESCAPE)
	if stage._choosing_starter or stage.endless != null:
		_fail("Esc should cancel starter selection.")
		return
	_click(_button(stage.cover_copy, "无尽模式"))
	await process_frame
	_key(KEY_LEFT)
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	if stage.model.state != Model.State.PREPARE or stage.cover.visible or stage.endless == null:
		_fail("Starting a round failed to show the playable scene.")
		return
	if stage.title_backdrop.is_processing():
		_fail("Title motion kept processing after entering endless mode.")
		return
	stage.model.tick(Model.PREP)
	stage._arena_state_changed()
	_key(KEY_F)
	if stage.model.equipped != 1 or stage.model.notes != 0:
		_fail("The locked pipa should not equip or fire via a rebound key.")
		return
	await create_timer(0.10).timeout
	stage._pause()
	if not stage.cover.visible or not stage.paused or stage.drum.playing:
		_fail("Pausing did not freeze the round and stop the backing track.")
		return
	_click(stage.transfer[2])
	if stage.model.equipped != 1 or stage.model.notes != 0:
		_fail("A paused click passed through to the battle HUD.")
		return
	_click(_button(stage.cover_copy, "设置"))
	await process_frame
	if not stage.showing_settings or not stage.paused or not _focus_is("声音开"):
		_fail("Settings should be available from Pause without resuming play.")
		return
	_key(KEY_3)
	_key(KEY_ESCAPE)
	await process_frame
	if stage.showing_settings or not stage.paused or not _focus_is("设置") or stage.model.equipped != 1:
		_fail("Closing Settings should return to Pause without applying combat input.")
		return
	await create_timer(0.10).timeout
	stage._pause()
	await create_timer(0.10).timeout
	_click(stage.sound_button)
	if not stage.muted or stage.drum.playing:
		_fail("Muted mode retained audible playback.")
		return
	stage.endless.experience = stage.endless.needed()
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
	if stage.endless.unlocked[0] == 0 or stage.endless.level != 2 or stage.model.state != Model.State.FIGHT or stage.cover.visible:
		_fail("Clicking an endless card did not resume combat.")
		return
	_key(KEY_F)
	if stage.model.equipped != 0 or stage.model.notes != 0:
		_fail("The unlocked pipa did not equip via the rebound key.")
		return
	stage.endless.experience = stage.endless.needed()
	stage.model.state = Model.State.CHOOSE
	stage._arena_state_changed()
	_key(KEY_F)
	await process_frame
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	if stage.endless.branch_name(0) != "回弦" or stage.endless.ranks[0] != 1 or stage.model.state != Model.State.FIGHT:
		_fail("Keyboard confirmation did not lock the highlighted pipa branch.")
		return
	stage.model.state = Model.State.LOST
	stage._arena_state_changed()
	for node in stage.cover_copy.get_children():
		if node is Button and node.text == "再来一局":
			_click(node)
			break
	if not stage._choosing_starter or stage._starter_index != 1 or stage.endless != null:
		_fail("Replay should preview the previous starting instrument.")
		return
	_key(KEY_ENTER)
	if stage.endless.level != 1 or stage.endless.unlocked != PackedByteArray([0, 1, 0]) or stage.endless.stamina != 5:
		_fail("Restart did not reset the round.")
		return
	options.clear()
	stage.queue_free()
	await process_frame
	if not await _check_saved_preferences(config_path):
		return
	await create_timer(0.12).timeout
	print("PASS scene flow: hover, keyboard focus, settings and restart persistence, pause isolation, battle and upgrades")
	quit()

func _check_saved_preferences(config_path: String) -> bool:
	var saved := ConfigFile.new()
	if saved.load(config_path) != OK or not saved.get_value("audio", "muted", false):
		_fail("The battle sound shortcut should save the same mute setting.")
		return false
	var native := DisplayServer.get_name() != "headless"
	if native:
		saved.set_value("display", "fullscreen", true)
		if saved.save(config_path) != OK:
			_fail("Could not write the test display preference.")
			return false
	var stage = SCENE.instantiate()
	stage.settings_path = config_path
	root.add_child(stage)
	await create_timer(0.15).timeout
	var restored: bool = stage.muted and stage.sound_button.text == "声音关" \
		and stage.preferences.volumes == [100, 40, 65, 55] and Engine.max_fps == 60 \
		and not stage.preferences.vsync and stage.preferences.keys[5] == KEY_F \
		and (not native or stage.fullscreen and root.mode == Window.MODE_FULLSCREEN)
	stage.queue_free()
	await process_frame
	DirAccess.remove_absolute(config_path)
	if not restored:
		_fail("Sound and display mode should be restored on startup.")
	return restored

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

func _check_menu_hover(stage) -> bool:
	var story := root.gui_get_focus_owner() as Button
	var settings := _button(stage.cover_copy, "设置")
	for button: Button in [story, settings]:
		var normal := button.get_theme_stylebox("normal") as StyleBoxTexture
		var focus := button.get_theme_stylebox("focus") as StyleBoxFlat
		if normal.texture != stage._jade_paper or focus.draw_center:
			_fail("The normal fill should stay jade beneath an outline-only focus style.")
			return false
	var off_buttons := Vector2(10, 10)
	var story_center := _button_center(story)
	var settings_center := _button_center(settings)
	_move_pointer(off_buttons)
	if story.get_draw_mode() != BaseButton.DRAW_NORMAL:
		_fail("Initial focus should use the normal fill.")
		return false
	_move_pointer(story_center)
	if story.get_draw_mode() != BaseButton.DRAW_HOVER:
		_fail("The focused story entry should highlight when the pointer moves over it.")
		return false
	_move_pointer(settings_center)
	var settings_hover := settings.get_theme_stylebox("hover") as StyleBoxTexture
	if story.has_focus() or story.get_draw_mode() != BaseButton.DRAW_NORMAL \
			or not settings.has_focus() or settings.get_draw_mode() != BaseButton.DRAW_HOVER or settings_hover.texture != stage._seal_paper:
		_fail("Copper focus and red hover should follow the pointer to the same button.")
		return false
	_key(KEY_TAB)
	var previous_hover := settings.get_theme_stylebox("hover") as StyleBoxTexture
	if not story.has_focus() or not settings.is_hovered() or previous_hover.texture != stage._jade_paper:
		_fail("Tab should take focus and remove red from the old button under the pointer.")
		return false
	_key(KEY_DOWN)
	if not _focus_is("无尽模式"):
		_fail("Arrow key navigation should work with the pointer parked on another button.")
		return false
	_move_pointer(settings_center + Vector2(1, 0))
	if not settings.has_focus():
		_fail("Moving inside the same button should restore its focus.")
		return false
	_pointer_button(settings_center, true)
	var press_style := "hover_pressed" if settings.get_draw_mode() == BaseButton.DRAW_HOVER_PRESSED else "pressed"
	var mouse_press := settings.get_theme_stylebox(press_style) as StyleBoxTexture
	if not settings.is_pressed() or mouse_press.texture != stage._seal_paper:
		_fail("Pressing inside the button should use the hover press state.")
		return false
	_move_pointer(off_buttons, MOUSE_BUTTON_MASK_LEFT)
	var outside_press := settings.get_theme_stylebox("pressed") as StyleBoxTexture
	if not settings.has_focus() or settings.get_draw_mode() in [BaseButton.DRAW_HOVER, BaseButton.DRAW_HOVER_PRESSED] \
			or outside_press.texture != stage._jade_paper:
		_fail("Dragging outside should remove the red while keeping the last selected button.")
		return false
	_pointer_button(off_buttons, false)
	if stage.showing_settings:
		_fail("Releasing outside the button should cancel the click.")
		return false
	story.grab_focus()
	return true

func _button(parent: Control, caption: String) -> Button:
	for child in parent.get_children():
		if child is Button and child.text == caption:
			return child
	return null

func _button_center(button: Button) -> Vector2:
	return button.get_global_transform_with_canvas() * (button.size * 0.5)

func _move_pointer(position: Vector2, mask := 0) -> void:
	var pointer := InputEventMouseMotion.new()
	pointer.position = position
	pointer.global_position = position
	pointer.button_mask = mask
	root.push_input(pointer, true)

func _pointer_button(position: Vector2, down: bool) -> void:
	var pointer := InputEventMouseButton.new()
	pointer.position = position
	pointer.global_position = position
	pointer.button_index = MOUSE_BUTTON_LEFT
	pointer.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	pointer.pressed = down
	root.push_input(pointer, true)

func _click(button: Button) -> void:
	var center := _button_center(button)
	_pointer_button(center, true)
	_pointer_button(center, false)

func _focus_is(value: String) -> bool:
	var button := root.gui_get_focus_owner() as Button
	return button != null and button.text == value

func _key(code: Key) -> void:
	_key_event(code, true)
	_key_event(code, false)

func _key_event(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event, true)

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
