extends Node2D

const Model = preload("res://stage_model.gd")
const Arena = preload("res://arena.gd")
const Glyph = preload("res://instrument_glyph.gd")
const TitleBackdrop = preload("res://title_backdrop.gd")
const ImpactAudio = preload("res://impact_audio.gd")
const Tutorial = preload("res://tutorial.gd")
const ChapterTransition = preload("res://chapter_transition.gd")
const Escort = preload("res://escort_run.gd")
const CHEST_UI = preload("res://assets/chest-interface.png")
const OPERA_UI = preload("res://assets/opera-ui.png")
const TITLE_WORDMARK = preload("res://assets/title-wordmark.png")
const BEAM_ART := Rect2(19, 136, 1547, 158)
const PLAQUE_ART := Rect2(309, 415, 966, 174)
const BASE_ART := Rect2(20, 703, 1546, 194)
const VERMILION_ART := Rect2(65, 108, 786, 266)
const JADE_ART := Rect2(920, 108, 787, 266)
const PLAYBILL_ART := Rect2(73, 435, 1627, 413)
const SIZE := Vector2(1250, 780)
const STAGE_AT := Vector2(73, 72)
const STAGE_SIZE := Vector2(960, 560)
const STAGE_SCALE := 1.15
const PAPER := Color("#f5e8d0")
const GOLD := Color("#f2c48b")
const DIM := Color("#c2ad92")
const COPPER := Color("#b48961")
const DARK_COPPER := Color("#473125")
const INK := Color("#3b2a21")
const VERMILION := Color("#862f25")
const FOLD := Color("#ab8055a6")
const PLAYBILL_TONE := Color(0.95, 0.94, 0.93)
const STORY_TITLE := "第一关 · 戏箱初开"
const CHAPTER_TWO_TITLE := "第二关 · 林间送箱"

enum Mode { TRIAL, STORY }
enum ChapterView { NONE, TRANSITION }

var model := Model.new()
var arena := Arena.new()
var hud := Control.new()
var font_main: Font
var font_title: Font
var cover := Control.new()
var cover_copy := Control.new()
var cover_shade: ColorRect
var title_backdrop := TitleBackdrop.new()
var chapter_transition := ChapterTransition.new()
var chapter_caption := Control.new()
var chapter_view := ChapterView.NONE
var chapter_suspended := false
var chapter_audio: AudioStreamPlayer
var escort_audio: AudioStreamPlayer
var _seal_paper := _atlas_piece(OPERA_UI, VERMILION_ART)
var _jade_paper := _atlas_piece(OPERA_UI, JADE_ART)
var _playbill_paper := _atlas_piece(OPERA_UI, PLAYBILL_ART)
var settings_sound: Button
var settings_display: Button
var settings_path := "user://settings.cfg"
var _windowed_size := Vector2i(SIZE)
var wave_heading: Label
var wave_counter: Label
var lamp_label: Label
var score_label: Label
var feedback_label: Label
var hints: Label
var lesson_sign: Panel
var lesson_heading: Label
var lesson_instruction: Label
var sound_button: Button
var transfer: Array[Button] = []
var transfer_faces: Array[Control] = []
var transfer_wood: Array[TextureRect] = []
var transfer_titles: Array[Label] = []
var transfer_progress: Array[ColorRect] = []
var drum := AudioStreamPlayer.new()
var action_audio: Array[AudioStreamPlayer] = []
var echo_audio: AudioStreamPlayer
var lamp_audio: AudioStreamPlayer
var impact_audio := ImpactAudio.new()
var muted := false
var paused := false
var showing_settings := false
var fullscreen := false
var confirming_exit := false
var story_intro := false
var mode := Mode.TRIAL
var tutorial: Tutorial
var accumulator := 0.0
var last_tick_usec := 0
var feedback := ""
var feedback_end := 0.0
var last_lamp_audio := -1.0
var starting_view := Model.State.READY
var rail_phase := 0.0
var meter_time := 0.0

func _ready() -> void:
	_load_settings()
	font_main = load("res://assets/text.woff2") if ResourceLoader.exists("res://assets/text.woff2") else ThemeDB.fallback_font
	font_title = load("res://assets/title.woff2") if ResourceLoader.exists("res://assets/title.woff2") else font_main
	arena.position = STAGE_AT
	arena.scale = Vector2.ONE * STAGE_SCALE
	arena.model = model
	arena.ui_font = font_main
	add_child(arena)
	add_child(hud)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_chest_hud)
	_build_hud()
	chapter_transition.stage_at = STAGE_AT
	chapter_transition.stage_scale = STAGE_SCALE
	chapter_transition.hide()
	hud.add_child(chapter_transition)
	hud.move_child(chapter_transition, cover.get_index())
	_build_chapter_caption()
	_build_audio()
	get_window().focus_exited.connect(_lose_focus)
	get_window().focus_entered.connect(_gain_focus)
	_redraw_cover()
	_update_hud()
	queue_redraw()

func _atlas_piece(image: Texture2D, region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = image
	texture.region = region
	texture.filter_clip = true
	return texture

func _paper_skin(texture: Texture2D, tone: Color, pressed := false) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = texture
	box.modulate_color = tone
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, 12.0)
		box.set_content_margin(side, 0.0)
	if pressed:
		box.expand_margin_top = -2.0
		box.expand_margin_bottom = 2.0
		box.content_margin_top = 4.0
	return box

func _rect(parent: Control, area: Rect2, fill: Color) -> ColorRect:
	var node := ColorRect.new()
	node.position = area.position
	node.size = area.size
	node.color = fill
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

func _paper_sheet(parent: Control, area: Rect2) -> Panel:
	var node := Panel.new()
	node.position = area.position
	node.size = area.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel", _paper_skin(_playbill_paper, PLAYBILL_TONE))
	parent.add_child(node)
	return node

func _label(parent: Control, value: String, area: Rect2, height: int, tint := PAPER, centered := false, serif := false) -> Label:
	var node := Label.new()
	node.text = value
	node.position = area.position
	node.size = area.size
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_font_override("font", font_title if serif else font_main)
	node.add_theme_font_size_override("font_size", height)
	node.add_theme_color_override("font_color", tint)
	parent.add_child(node)
	return node

func _button(parent: Control, value: String, area: Rect2, callback: Callable, on_paper := false) -> Button:
	var node := Button.new()
	node.text = value
	node.position = area.position
	node.size = area.size
	node.focus_mode = Control.FOCUS_NONE
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_font_override("font", font_title)
	node.add_theme_font_size_override("font_size", 17)
	node.add_theme_color_override("font_color", INK if on_paper else PAPER)
	node.add_theme_color_override("font_hover_color", Color("#a0442c") if on_paper else GOLD)
	node.add_theme_color_override("font_pressed_color", Color("#703623") if on_paper else Color("#ffe9b0"))
	var empty := StyleBoxEmpty.new()
	for style in ["normal", "hover", "pressed", "focus"]:
		node.add_theme_stylebox_override(style, empty)
	node.pressed.connect(callback)
	parent.add_child(node)
	return node

func _wood(parent: Control, area: Rect2) -> TextureRect:
	var wood := TextureRect.new()
	wood.texture = _atlas_piece(CHEST_UI, PLAQUE_ART)
	wood.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wood.position = area.position
	wood.size = area.size
	wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(wood)
	return wood

func _glyph(parent: Control, index: int, at: Vector2, tint: Color) -> void:
	var node := Glyph.new()
	node.instrument = index
	node.tint = tint
	node.position = at
	node.size = Vector2(46, 46)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)

func _build_hud() -> void:
	sound_button = _button(hud, _sound_text(), Rect2(976, 3, 98, 34), _toggle_sound)
	_button(hud, "暂停", Rect2(1082, 3, 83, 34), _pause)
	wave_heading = _label(hud, "", Rect2(115, 46, 235, 36), 21, PAPER, false, true)
	wave_counter = _label(hud, "", Rect2(350, 47, 40, 33), 14, DIM, true)
	lamp_label = _label(hud, "", Rect2(839, 49, 156, 29), 17, PAPER, false, true)
	score_label = _label(hud, "", Rect2(1007, 48, 131, 32), 16, PAPER, false, true)
	feedback_label = _label(hud, "", Rect2(728, 70, 90, 17), 12, GOLD, true)
	hints = _label(hud, "", Rect2(240, 236, 770, 28), 18, PAPER, true, true)
	hints.add_theme_color_override("font_shadow_color", Color("#091510"))
	hints.add_theme_constant_override("shadow_offset_y", 2)
	lesson_sign = _paper_sheet(hud, Rect2(391, 104, 468, 68))
	lesson_sign.hide()
	lesson_heading = _label(lesson_sign, "", Rect2(13, 7, 442, 25), 15, VERMILION, true, true)
	_rect(lesson_sign, Rect2(28, 32, 412, 1), Color("#a56c4055"))
	lesson_instruction = _label(lesson_sign, "", Rect2(12, 34, 444, 26), 18, INK, true)
	_build_instrument_plaques()
	hud.add_child(cover)
	cover.size = SIZE
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover_shade = _rect(cover, Rect2(Vector2.ZERO, SIZE), Color("#0c1512db"))
	title_backdrop.size = SIZE
	cover.add_child(title_backdrop)
	cover.add_child(cover_copy)
	cover_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _build_instrument_plaques() -> void:
	for i in range(3):
		var data := model.instrument(i)
		var at := Vector2(230 + 300 * i, 728)
		var card := _button(hud, data.title, Rect2(at, Vector2(190, 48)), _equip.bind(i))
		card.self_modulate = Color.TRANSPARENT
		transfer.append(card)
		var face := Control.new()
		face.size = card.size
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.draw.connect(_draw_rank_studs.bind(face, i))
		card.add_child(face)
		transfer_faces.append(face)
		var wood := _wood(face, Rect2(Vector2.ZERO, card.size))
		wood.show_behind_parent = true
		transfer_wood.append(wood)
		_glyph(face, i, Vector2(11, 0), data.tint)
		transfer_titles.append(_label(face, data.title, Rect2(77, 2, 58, 39), 22, PAPER, false, true))
		_label(face, str(i + 1), Rect2(54, 5, 20, 34), 14, DIM, true)
		_rect(face, Rect2(77, 39, 71, 1.5), DARK_COPPER)
		transfer_progress.append(_rect(face, Rect2(77, 39, 0, 1.5), GOLD))

func _draw_rank_studs(face: Control, index: int) -> void:
	for level in range(2):
		_stud(face, Vector2(146 + 13 * level, 22), 3.4, level < model.levels[index])

func _clip(path: String, db := 0.0, polyphony := 3) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load("res://assets/" + path + ".wav")
	player.volume_db = db
	player.max_polyphony = polyphony
	add_child(player)
	return player

func _build_audio() -> void:
	var track: AudioStreamWAV = load("res://assets/backing.wav")
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	track.loop_begin = 0
	track.loop_end = 661500
	drum.stream = track
	drum.volume_db = -4.0
	add_child(drum)
	for pair in [["pipa", -1.0], ["suona", -3.0], ["bells", -2.0]]:
		action_audio.append(_clip(pair[0], pair[1]))
	echo_audio = _clip("bells", -10.0)
	lamp_audio = _clip("impact", -8.0, 2)
	chapter_audio = _clip("chapter-transition", -3.0, 1)
	escort_audio = _clip("wood-chain", -7.0, 1)
	add_child(impact_audio)

func _drum_resume() -> void:
	if muted or paused or showing_settings:
		return
	var delay := clampf(AudioServer.get_time_to_next_mix() + AudioServer.get_output_latency(), 0.0, 0.16)
	drum.play(fposmod(model.phase + accumulator + delay, 15.0))

func _stop_audio() -> void:
	drum.stop()
	chapter_audio.stop()
	for player in action_audio + [echo_audio, lamp_audio, escort_audio]:
		player.stop()
	impact_audio.stop()

func _toggle_sound() -> void:
	muted = not muted
	sound_button.text = _sound_text()
	if is_instance_valid(settings_sound):
		settings_sound.text = _sound_text()
	if muted:
		_stop_audio()
	elif _live():
		_drum_resume()
	_save_settings()

func _sound_text() -> String:
	return "声音关" if muted else "声音开"

func _display_text() -> String:
	return "全屏模式" if fullscreen else "窗口模式"

func _toggle_fullscreen() -> void:
	_set_fullscreen(not fullscreen)
	settings_display.text = _display_text()
	_save_settings()

func _set_fullscreen(enabled: bool) -> void:
	var window := get_window()
	if enabled:
		_windowed_size = window.size
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		window.size = _windowed_size
	fullscreen = enabled

func _load_settings() -> void:
	var config := ConfigFile.new()
	if settings_path.is_empty() or config.load(settings_path) != OK:
		return
	var saved_mute: Variant = config.get_value("audio", "muted", false)
	var saved_fullscreen: Variant = config.get_value("display", "fullscreen", false)
	muted = saved_mute is bool and saved_mute
	if saved_fullscreen is bool and saved_fullscreen:
		_set_fullscreen(true)

func _save_settings() -> void:
	if settings_path.is_empty():
		return
	var config := ConfigFile.new()
	config.set_value("audio", "muted", muted)
	config.set_value("display", "fullscreen", fullscreen)
	if config.save(settings_path) != OK:
		push_warning("Could not save the local game settings.")

func _live() -> bool:
	return chapter_view == ChapterView.NONE and not paused and not showing_settings and model.state in [Model.State.PREPARE, Model.State.FIGHT]

func _reset_clock() -> void:
	accumulator = 0.0
	last_tick_usec = Time.get_ticks_usec()

func _new_round() -> void:
	_reset_run()
	mode = Mode.TRIAL
	model.begin()
	_begin_run()

func _reset_run(keep_transition := false) -> void:
	if not keep_transition:
		_stop_audio()
	if model.escort != null:
		arena.use_forest(false)
		arena.position = STAGE_AT
		arena.scale = Vector2.ONE * STAGE_SCALE
	if chapter_view != ChapterView.NONE and not keep_transition:
		_clear_chapter()
		arena.position = STAGE_AT
		arena.scale = Vector2.ONE * STAGE_SCALE
	model = Model.new()
	arena.model = model
	arena.clear_effects()
	arena.attack_pose = null
	arena.show_cursor = false
	feedback = ""
	last_lamp_audio = -1.0
	paused = false
	showing_settings = false
	confirming_exit = false
	story_intro = false
	tutorial = null

func _begin_run() -> void:
	starting_view = model.state
	_reset_clock()
	meter_time = model.phase
	arena.beat_clock = meter_time
	rail_phase = fposmod(meter_time / Model.BEAT + 0.5, 1.0)
	if _live():
		_drum_resume()
	_redraw_cover()
	_update_hud()
	arena.acting = _live()
	arena.queue_redraw()

func _open_story() -> void:
	_reset_run()
	mode = Mode.STORY
	story_intro = true
	_begin_run()

func _start_tutorial() -> void:
	story_intro = false
	tutorial = Tutorial.new()
	tutorial.begin(model)
	_begin_run()

func _start_story_battle() -> void:
	_reset_run()
	mode = Mode.STORY
	model.start_battle(Tutorial.battle_waves())
	_begin_run()

func _start_escort(from_bridge: bool) -> void:
	_prepare_escort(from_bridge)
	_begin_run()

func _prepare_escort(from_bridge: bool, keep_transition := false) -> void:
	_reset_run(keep_transition)
	mode = Mode.STORY
	model.start_escort(from_bridge)
	arena.use_forest(true)
	arena.transform = Transform2D.IDENTITY
	arena.acting = false

func _return_menu() -> void:
	_reset_run()
	_begin_run()

func _retry_result() -> void:
	if mode == Mode.TRIAL:
		_new_round()
	elif model.escort != null:
		_start_escort(model.state == Model.State.LOST and model.escort.checkpoint)
	elif model.state == Model.State.LOST:
		_start_story_battle()
	else:
		_open_story()

func _next_chapter() -> void:
	if chapter_view != ChapterView.NONE or mode != Mode.STORY or model.escort != null or starting_view != Model.State.WON:
		return
	_stop_audio()
	chapter_view = ChapterView.TRANSITION
	for child in cover_copy.get_children():
		if child is Button:
			child.disabled = true
	chapter_transition.seek(0.0)
	chapter_transition.modulate.a = 0.0
	chapter_caption.modulate.a = 0.0
	chapter_transition.show()
	if not muted:
		chapter_audio.stream_paused = false
		chapter_audio.play()

func _set_chapter_hud_visibility(opacity: float) -> void:
	hud.self_modulate.a = opacity
	for child in hud.get_children():
		if child is Control and child != cover:
			child.modulate.a = opacity

func _clear_chapter() -> void:
	chapter_view = ChapterView.NONE
	chapter_suspended = false
	chapter_transition.hide()
	_set_chapter_hud_visibility(1.0)
	cover.modulate.a = 1.0
	cover_copy.scale = Vector2.ONE
	arena.scenery_fold = 0.0
	arena.lamp_light = 1.0
	arena.show()
	queue_redraw()

func _finish_chapter() -> void:
	if model.escort == null:
		_prepare_escort(false, true)
	chapter_audio.stop()
	_clear_chapter()
	_begin_run()

func _advance_chapter(delta: float) -> void:
	if chapter_suspended:
		return
	chapter_transition.seek(chapter_transition.elapsed + delta)
	var time := chapter_transition.elapsed
	var handoff := smoothstep(ChapterTransition.HANDOFF_START, ChapterTransition.END, time)
	chapter_transition.modulate.a = smoothstep(ChapterTransition.FOLD_END, 0.56, time) * (1.0 - handoff)
	chapter_caption.modulate.a = smoothstep(ChapterTransition.TITLE_START, 3.48, time)
	var paper := smoothstep(0.0, 0.38, time)
	cover.modulate.a = 1.0 - paper
	cover_copy.pivot_offset = STAGE_SIZE * 0.5
	cover_copy.scale = Vector2(1.0 - paper * 0.035, 1.0 - paper * 0.24)
	arena.scenery_fold = smoothstep(0.0, ChapterTransition.FOLD_END, time)
	arena.lamp_light = lerpf(1.0, 0.08, smoothstep(0.08, ChapterTransition.CLOSE_END, time))
	if time >= ChapterTransition.LEAP_START and model.escort == null:
		_prepare_escort(false, true)
		chapter_transition.landing_foot = arena.projection.to_screen(model.position)
		_update_hud()
	var hud_reveal := smoothstep(3.62, ChapterTransition.END, time)
	_set_chapter_hud_visibility(1.0 - arena.scenery_fold + hud_reveal)
	if time >= ChapterTransition.HANDOFF_START:
		arena.show()
		arena.queue_redraw()
	elif time >= ChapterTransition.REVEAL_START:
		arena.hide()
	else:
		arena.transform = chapter_transition.chest_transform()
		arena.queue_redraw()
		queue_redraw()
	if time >= ChapterTransition.END:
		_finish_chapter()

func _set_exit_confirmation(value: bool) -> void:
	confirming_exit = value
	_redraw_cover()

func _select_upgrade(index: int) -> void:
	if not model.choose(index):
		return
	feedback = ""
	arena.clear_effects()
	model.events.clear()
	_arena_state_changed()
	_reset_clock()
	_drum_resume()

func _equip(index: int) -> void:
	if not _live():
		return
	if model.equipped != index:
		arena.attack_pose = null
	model.equipped = index
	_update_hud()

func _lose_focus() -> void:
	if chapter_view == ChapterView.TRANSITION:
		chapter_suspended = true
		if chapter_audio.playing:
			chapter_audio.stream_paused = true
	elif _live():
		_pause()

func _gain_focus() -> void:
	if chapter_view == ChapterView.TRANSITION and chapter_suspended:
		chapter_audio.stream_paused = false
		chapter_suspended = false

func _pause() -> void:
	if model.state not in [Model.State.PREPARE, Model.State.FIGHT]:
		return
	paused = not paused
	_stop_audio()
	_reset_clock()
	if not paused:
		_drum_resume()
	_redraw_cover()
	_update_hud()

func _toggle_settings() -> void:
	showing_settings = not showing_settings
	_redraw_cover(not showing_settings)

func _redraw_cover(focus_settings := false) -> void:
	settings_sound = null
	settings_display = null
	for child in cover_copy.get_children():
		cover_copy.remove_child(child)
		child.queue_free()
	var main_menu := model.state == Model.State.READY and not story_intro
	title_backdrop.visible = main_menu
	title_backdrop.track_pointer = main_menu and not showing_settings
	cover_copy.position = Vector2.ZERO if main_menu else (SIZE - STAGE_SIZE) * 0.5
	cover_copy.size = SIZE if main_menu else STAGE_SIZE
	cover_shade.color = Color("#101a16") if main_menu else Color("#09110ed2")
	if showing_settings:
		cover.show()
		_settings_cover()
		return
	if main_menu:
		cover.show()
		_title_cover(focus_settings)
		return
	if story_intro:
		cover.show()
		_story_intro_cover()
		return
	match starting_view:
		Model.State.CHOOSE:
			cover.show()
			_upgrade_cover()
		Model.State.WON, Model.State.LOST:
			cover.show()
			_result_cover()
		_:
			cover.visible = paused
			if paused:
				_pause_cover(focus_settings)

func _story_intro_cover() -> void:
	_paper_sheet(cover_copy, Rect2(152, 100, 656, 355))
	_fold_corner(cover_copy, Vector2(804, 104), 23.0, FOLD)
	var seal := Panel.new()
	seal.position = Vector2(443, 129)
	seal.size = Vector2(74, 30)
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.add_theme_stylebox_override("panel", _paper_skin(_seal_paper, Color("#f0d9b8")))
	cover_copy.add_child(seal)
	_label(seal, "第一关", Rect2(0, 0, 74, 30), 16, PAPER, true, true)
	_label(cover_copy, "戏箱初开", Rect2(172, 164, 616, 70), 49, INK, true, true)
	_rect(cover_copy, Rect2(345, 242, 270, 1), Color("#98523c69"))
	_label(cover_copy, "今晚开箱试演，纸妖从折页里钻了出来。\n用乐器把它们赶出台，守住台心三盏灯。", Rect2(175, 255, 610, 76), 22, INK, true)
	var start := _menu_button(cover_copy, "开始练习", Rect2(381, 349, 198, 53), _start_tutorial)
	_focus_menu_button.call_deferred(start)

func _build_chapter_caption() -> void:
	chapter_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chapter_transition.add_child(chapter_caption)
	var heading := _label(chapter_caption, CHAPTER_TWO_TITLE, Rect2(104, 232, 500, 82), 48, PAPER, false, true)
	heading.add_theme_color_override("font_shadow_color", Color("#0c080a"))
	heading.add_theme_constant_override("shadow_offset_y", 4)
	_label(chapter_caption, "护送旅人到镇门", Rect2(110, 319, 300, 30), 20, GOLD)

func _pause_cover(focus_settings: bool) -> void:
	_label(cover_copy, "结束本局？" if confirming_exit else "已暂停", Rect2(268, 130, 424, 83), 48, PAPER, true, true)
	if confirming_exit:
		var cancel := _menu_button(cover_copy, "取消", Rect2(278, 268, 186, 50), _set_exit_confirmation.bind(false))
		_menu_button(cover_copy, "结束本局", Rect2(496, 268, 186, 50), _return_menu)
		_focus_menu_button.call_deferred(cancel)
		return
	var resume := _menu_button(cover_copy, "继续", Rect2(384, 235, 192, 50), _pause)
	var settings := _menu_button(cover_copy, "设置", Rect2(384, 297, 192, 50), _toggle_settings)
	var leave := _menu_button(cover_copy, "返回主菜单", Rect2(384, 359, 192, 50), _set_exit_confirmation.bind(true))
	_link_menu_focus([resume, settings, leave])
	_focus_menu_button.call_deferred(settings if focus_settings else resume)

func _menu_button(parent: Control, value: String, area: Rect2, callback: Callable) -> Button:
	var node := _button(parent, value, area, callback)
	node.focus_mode = Control.FOCUS_ALL
	node.add_theme_font_size_override("font_size", 22)
	var press_tone := Color(0.83, 0.80, 0.77)
	var jade := _paper_skin(_jade_paper, Color.WHITE)
	var seal_hover := _paper_skin(_seal_paper, Color(1.18, 1.14, 1.10))
	var jade_press := _paper_skin(_jade_paper, press_tone, true)
	var seal_press := _paper_skin(_seal_paper, press_tone, true)
	node.add_theme_stylebox_override("normal", jade)
	var update_highlight := func() -> void:
		var selected := node.has_focus()
		node.add_theme_stylebox_override("hover", seal_hover if selected else jade)
		node.add_theme_stylebox_override("hover_pressed", seal_press if selected else jade_press)
		# Godot also uses this style for a momentary mouse press.
		node.add_theme_stylebox_override("pressed", seal_press if selected and node.is_hovered() else jade_press)
	node.focus_entered.connect(update_highlight)
	node.focus_exited.connect(update_highlight)
	node.mouse_entered.connect(update_highlight)
	node.mouse_exited.connect(update_highlight)
	node.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask == 0 \
				and node.is_hovered() and not node.disabled and not node.has_focus():
			node.grab_focus())
	update_highlight.call()
	var focus := StyleBoxFlat.new()
	focus.set_corner_radius_all(6)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = COPPER
	node.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, PAPER)
	return node

func _title_cover(focus_settings: bool) -> void:
	_label(cover_copy, "锦衣 Studio「文脉新生」", Rect2(81, 94, 407, 43), 16, Color("#e6c5a3"))
	var title := TextureRect.new()
	title.name = "TitleWordmark"
	title.texture = TITLE_WORDMARK
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.position = Vector2(71, 197)
	title.size = Vector2(449, 150)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_copy.add_child(title)
	_label(cover_copy, "踩准鼓点，把纸怪推出戏台。\n用琵琶、唢呐和编钟守住三盏灯。", Rect2(81, 362, 495, 78), 21, Color("#dfd2b9"))
	var start := _menu_button(cover_copy, "剧情模式", Rect2(81, 460, 246, 48), _open_story)
	var trial := _menu_button(cover_copy, "守台试炼", Rect2(81, 515, 246, 48), _new_round)
	var settings := _menu_button(cover_copy, "设置", Rect2(81, 570, 246, 48), _toggle_settings)
	_link_menu_focus([start, trial, settings])
	_focus_menu_button.call_deferred(settings if focus_settings else start)

func _link_menu_focus(actions: Array[Button]) -> void:
	for index in range(actions.size()):
		var previous := actions[posmod(index - 1, actions.size())].get_path()
		var next := actions[(index + 1) % actions.size()].get_path()
		actions[index].focus_previous = previous
		actions[index].focus_next = next
		actions[index].focus_neighbor_top = previous
		actions[index].focus_neighbor_bottom = next

func _focus_menu_button(button: Variant) -> void:
	if is_instance_valid(button) and button is Button and button.is_visible_in_tree():
		button.grab_focus()

func _result_cover() -> void:
	var won := model.state == Model.State.WON
	var story := mode == Mode.STORY
	var second := model.escort != null
	var accent := VERMILION if won else Color("#6c402d")
	_paper_sheet(cover_copy, Rect2(134, 85, 692, 378))
	_fold_corner(cover_copy, Vector2(822, 89), 23.0, FOLD)
	var title := ("护送成功" if won else "旅人遇险") if second else ("守台成功" if won else "灯火全灭")
	_label(cover_copy, title, Rect2(155, 107, 650, 79), 46, INK, true, true)
	if story and won:
		var line := "旅人拎着戏箱，平安进了镇。" if second else "纸妖退回戏箱，这一场守住了。"
		_label(cover_copy, line, Rect2(160, 177, 640, 29), 19, INK, true)
	elif second and model.escort.checkpoint:
		_label(cover_copy, "可从溪桥后的石灯旁继续。", Rect2(160, 177, 640, 29), 19, INK, true)
	_rect(cover_copy, Rect2(197, 211, 566, 1.0), Color("#97513971"))
	var rate := roundi(100.0 * model.clean_notes / maxi(1, model.notes))
	var stats := [["灯火", "%d/3" % model.lamps], ["踩拍率", "%d%%" % rate], ["合奏", str(model.ensembles)], ["最大连撞", str(model.best_chain)]]
	if second:
		stats = [["护符", "%d/3" % model.escort.charms], ["踩拍率", "%d%%" % rate],
			["拦下袭击", str(model.escort.interrupted)], ["护圈挡伤", str(model.escort.shields_used)]]
	for index in range(stats.size()):
		var area := Rect2(166 + index * 160, 229, 148, 100)
		_label(cover_copy, stats[index][1], Rect2(area.position + Vector2(0, 10), Vector2(148, 52)), 30, accent, true, true)
		_label(cover_copy, stats[index][0], Rect2(area.position + Vector2(0, 65), Vector2(148, 24)), 15, INK, true, true)
	var retry_text := ("重玩第一关" if won else "重试实战") if story else "再来一局"
	if second:
		retry_text = "重玩第二关" if won else ("从桥后重试" if model.escort.checkpoint else "重试第二关")
	if story and won and not second:
		var next := _menu_button(cover_copy, "下一关", Rect2(390, 350, 180, 51), _next_chapter)
		_menu_button(cover_copy, retry_text, Rect2(205, 350, 170, 51), _retry_result)
		_menu_button(cover_copy, "返回主菜单", Rect2(585, 350, 170, 51), _return_menu)
		_focus_menu_button.call_deferred(next)
		return
	var retry := _menu_button(cover_copy, retry_text, Rect2(279, 359, 192, 51), _retry_result)
	_menu_button(cover_copy, "返回主菜单", Rect2(489, 359, 192, 51), _return_menu)
	_focus_menu_button.call_deferred(retry)

func _fold_corner(parent: Control, top_right: Vector2, width: float, tint: Color) -> void:
	var fold := Polygon2D.new()
	fold.polygon = PackedVector2Array([top_right, top_right + Vector2(-width, 0), top_right + Vector2(0, width)])
	fold.color = tint
	parent.add_child(fold)

func _upgrade_cover() -> void:
	_label(cover_copy, "挑一张强化", Rect2(10, 78, 940, 74), 48, PAPER, true, true)
	_label(cover_copy, "选定后四拍开战。", Rect2(10, 160, 940, 34), 16, DIM, true)
	for index in range(3):
		var data := model.instrument(index)
		var rank := model.levels[index]
		var tint: Color = VERMILION if rank == 2 else data.tint.darkened(0.68)
		var card := _button(cover_copy, "", Rect2(60 + index * 292, 217, 256, 244), _select_upgrade.bind(index))
		card.add_theme_stylebox_override("normal", _paper_skin(_playbill_paper, PLAYBILL_TONE))
		card.add_theme_stylebox_override("hover", _paper_skin(_playbill_paper, Color(1.07, 1.05, 1.01)))
		card.add_theme_stylebox_override("pressed", _paper_skin(_playbill_paper, Color(0.87, 0.83, 0.80)))
		var featured: String = data.upgrade_titles[rank] if rank < 2 else "护灯"
		var explain: String = data.upgrade_descriptions[rank] if rank < 2 else "补一盏灯。满灯时抵挡下一次熄灯。"
		var header: String = "%s · %d阶" % [data.title, rank + 1] if rank < 2 else "%s已满阶" % data.title
		_fold_corner(card, Vector2(252, 4), 20.0, FOLD)
		_label(card, str(index + 1), Rect2(19, 16, 25, 27), 17, VERMILION, true, true)
		_glyph(card, index, Vector2(105, 24), tint)
		_label(card, header, Rect2(8, 76, 240, 26), 15, INK, true)
		_label(card, featured, Rect2(8, 101, 240, 52), 32, tint, true, true)
		var detail := _label(card, "", Rect2(21, 153, 214, 62), 16, INK, true)
		detail.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		detail.text = explain

func _settings_cover() -> void:
	var body := Control.new()
	body.position = (cover_copy.size - STAGE_SIZE) * 0.5
	body.size = STAGE_SIZE
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_copy.add_child(body)
	_paper_sheet(body, Rect2(240, 101, 480, 360))
	_fold_corner(body, Vector2(716, 105), 24.0, FOLD)
	_label(body, "设置", Rect2(240, 128, 480, 62), 39, INK, true, true)
	_rect(body, Rect2(294, 194, 372, 1.0), Color("#97513971"))
	settings_sound = _menu_button(body, _sound_text(), Rect2(377, 218, 206, 48), _toggle_sound)
	settings_display = _menu_button(body, _display_text(), Rect2(377, 278, 206, 48), _toggle_fullscreen)
	var back := _menu_button(body, "返回", Rect2(377, 368, 206, 48), _toggle_settings)
	_link_menu_focus([settings_sound, settings_display, back])
	_focus_menu_button.call_deferred(settings_sound)

func _update_hud() -> void:
	var wave_info := model.wave_data()
	var learning := tutorial != null
	var second := model.escort != null
	wave_heading.visible = not story_intro
	wave_heading.text = CHAPTER_TWO_TITLE if second else STORY_TITLE if learning else wave_info.title
	wave_counter.visible = not story_intro and not learning and not second
	wave_counter.text = "%d/%d" % [model.wave + 1, model.wave_count()]
	lamp_label.text = "灯火  %d/3%s" % [model.lamps, "  ·  护灯" if model.shield else ""]
	score_label.text = "分数  %04d" % model.score
	if second:
		lamp_label.text = "护符  %d/3%s" % [model.escort.charms, "  ·  护圈" if model.time < model.escort.shield_until else ""]
		score_label.text = "行程  %d%%" % floori(100.0 * model.escort.traveler.x / Escort.GATE)
	lamp_label.visible = not story_intro and not learning and not model.practicing
	score_label.visible = not story_intro and not learning and not model.practicing
	hints.text = wave_info.hint
	var live := _live()
	hints.visible = live and not learning and not second and model.state == Model.State.PREPARE and not hints.text.is_empty()
	lesson_sign.visible = live and (learning or second)
	if lesson_sign.visible and learning:
		lesson_heading.text = "%d/%d · %s" % [tutorial.step + 1, Tutorial.STEPS.size(), Tutorial.STEP_TITLES[tutorial.step]]
		lesson_instruction.text = Tutorial.STEPS[tutorial.step]
	elif lesson_sign.visible and second:
		_update_escort_sign()
	arena.show_practice_marker = live and learning and tutorial.step == Tutorial.Step.MOVE
	for index in range(transfer.size()):
		var card := transfer[index]
		var selected := model.equipped == index
		var face := transfer_faces[index]
		face.position.y = (-4.0 if selected else 0.0) + (2.0 if card.is_pressed() else 0.0)
		var finish := Color(0.93, 0.83, 0.74) if selected else Color(0.69, 0.63, 0.58)
		transfer_wood[index].modulate = finish.lightened(0.09) if card.is_hovered() else finish
		transfer_titles[index].modulate = GOLD if selected else Color("#e1cfb7")
		face.queue_redraw()
		var value := clampf((model.ready_at[index] - model.time) / model.cooldown(index), 0.0, 1.0)
		transfer_progress[index].size.x = 71.0 * value
	feedback_label.text = feedback if model.time < feedback_end else ""
	hud.queue_redraw()

func _update_escort_sign() -> void:
	var escort := model.escort
	var x := escort.traveler.x
	lesson_heading.text = "松径" if x < Escort.BRIDGE_START else ("溪桥" if x < Escort.CHECKPOINT else "镇外")
	if not escort.blocked.is_empty():
		lesson_instruction.text = escort.blocked
	elif model.time < escort.checkpoint_at + 1.8:
		lesson_instruction.text = "已过溪桥，可从石灯旁重试。"
	elif model.state == Model.State.PREPARE:
		lesson_instruction.text = "护送旅人进镇。踩拍敲钟可为他挡伤。"
	else:
		lesson_instruction.text = "旅人正在赶路 · 留意落点与前路"
		for threat in escort.threats.values():
			if threat.motion == Escort.Motion.WARN and threat.kind == Escort.Kind.CROW:
				lesson_instruction.text = "纸鸦将俯冲 · 出招打断或踩拍敲钟"
				break
			if threat.motion == Escort.Motion.WARN and threat.kind == Escort.Kind.BADGER:
				lesson_instruction.text = "纸獾蓄势 · 用唢呐或踩拍出招打断"
		if escort.knot_owner != 0:
			lesson_instruction.text = "前方有藤索 · 瞄准绳结出招"

func _arena_state_changed() -> void:
	starting_view = model.state
	if model.state in [Model.State.CHOOSE, Model.State.WON, Model.State.LOST]:
		_stop_audio()
	_redraw_cover()

func _process(delta: float) -> void:
	if chapter_view != ChapterView.NONE:
		if chapter_view == ChapterView.TRANSITION:
			_advance_chapter(delta)
		return
	var was_live := _live()
	if was_live:
		if delta > 0.13:
			_drum_resume()
		last_tick_usec = Time.get_ticks_usec()
		accumulator += minf(delta, 0.10)
		var horizontal := int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		var vertical := int(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
		while accumulator >= Model.STEP and _live():
			model.tick(Model.STEP, Vector2(horizontal, vertical))
			accumulator -= Model.STEP
		arena.follow_traveler()
		arena.cursor = arena.aim_point(arena.get_local_mouse_position())
		arena.show_cursor = arena.projection.field.has_point(arena.cursor)
		if arena.show_cursor and arena.cursor.distance_to(model.position) > 1.0:
			model.aim = model.position.direction_to(arena.cursor)
	var ending_wave := starting_view != model.state and model.state in [Model.State.CHOOSE, Model.State.WON, Model.State.LOST]
	if ending_wave and drum.playing:
		drum.stop()
	if was_live or (ending_wave and not showing_settings):
		var landing := arena.update_effects(delta)
		if not muted:
			var events: Array[Dictionary] = []
			if was_live:
				events = model.events
			impact_audio.play_frame(events, landing, delta)
	if was_live:
		if tutorial != null:
			tutorial.observe(model)
		for event in model.events:
			arena.push_event(event)
			if event.kind in ["escort_cut", "escort_guard", "escort_block", "escort_hurt", "escort_brace", "escort_interrupt", "escort_checkpoint"]:
				_escort_feedback(event.kind)
			if not muted:
				if event.kind == "echo":
					echo_audio.play()
				elif event.kind in ["lamp", "shield"] and model.time > last_lamp_audio + 0.10:
					last_lamp_audio = model.time
					lamp_audio.play()
		model.events.clear()
		if tutorial != null:
			var previous_step := tutorial.step
			if tutorial.update(model):
				_start_story_battle()
			elif tutorial.step != previous_step:
				feedback = ""
	if model.state != starting_view and (not ending_wave or not arena.has_falling()):
		_arena_state_changed()
	arena.acting = _live()
	meter_time = model.phase + accumulator
	arena.beat_clock = meter_time
	rail_phase = fposmod(meter_time / Model.BEAT + 0.5, 1.0)
	_update_hud()
	queue_redraw()
	arena.queue_redraw()

func _escort_feedback(kind: String) -> void:
	match kind:
		"escort_guard":
			feedback = "护圈"
			escort_audio.pitch_scale = 1.45
		"escort_block":
			feedback = "挡住"
			escort_audio.pitch_scale = 1.23
		"escort_hurt":
			feedback = "护符碎裂"
			escort_audio.pitch_scale = 0.62
		"escort_brace":
			feedback = "蓄势抗推"
			escort_audio.pitch_scale = 0.73
		"escort_checkpoint":
			feedback = "已过桥"
			escort_audio.pitch_scale = 1.63
		"escort_cut":
			feedback = "藤索已断"
			escort_audio.pitch_scale = 1.23
		"escort_interrupt":
			feedback = "打断"
			escort_audio.pitch_scale = 0.98
	feedback_end = model.time + 0.57
	if not muted:
		escort_audio.play()

func _attack(direction: Vector2) -> void:
	var late := clampf((Time.get_ticks_usec() - last_tick_usec) / 1000000.0, 0.0, 0.025)
	var shot := model.cast(direction, accumulator + late)
	if shot == null:
		return
	arena.attack_pose = shot
	arena.queue_redraw()
	if not muted:
		action_audio[shot.instrument].play()
	feedback = "合奏！" if shot.ensemble else "踩准" if shot.on_beat else ""
	feedback_end = model.time + 0.57

func _input(event: InputEvent) -> void:
	if chapter_view == ChapterView.TRANSITION:
		if not chapter_suspended and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			_finish_chapter()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key == KEY_ESCAPE:
			if showing_settings:
				_toggle_settings()
			elif confirming_exit:
				_set_exit_confirmation(false)
			elif story_intro:
				_return_menu()
			else:
				_pause()
			get_viewport().set_input_as_handled()
		elif not showing_settings and key in [KEY_1, KEY_2, KEY_3]:
			var index := key - KEY_1
			if model.state == Model.State.CHOOSE and starting_view == model.state:
				_select_upgrade(index)
			else:
				_equip(index)
		elif key == KEY_SPACE and _live():
			_attack(model.aim)

func _unhandled_input(event: InputEvent) -> void:
	if _live() and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local := (arena.make_input_local(event) as InputEventMouseButton).position
		var world := arena.aim_point(local)
		var on_stage := arena.projection.field.has_point(world) if model.escort != null else Rect2(Vector2.ZERO, STAGE_SIZE).has_point(local)
		if on_stage:
			_attack(world - model.position)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#0c1612"))
	if chapter_view == ChapterView.TRANSITION:
		draw_set_transform_matrix(chapter_transition.chest_camera())
	draw_texture_rect_region(CHEST_UI, Rect2(73, 710, 1104, 69), BASE_ART, Color(0.62, 0.55, 0.48))
	draw_set_transform(Vector2.ZERO)

func _draw_chest_hud() -> void:
	hud.draw_texture_rect_region(CHEST_UI, Rect2(73, 37, 1104, 54), BEAM_ART, Color(0.78, 0.72, 0.66))
	var start := Vector2(415, 64)
	var length := 290.0
	var midpoint := start + Vector2(length * 0.5, 0)
	var wing := Model.WINDOW / Model.BEAT * length
	var on_beat := _live() and Model.beat_near(meter_time)
	hud.draw_line(start, start + Vector2(length, 0), Color("#180f0c"), 2.0, true)
	hud.draw_line(midpoint - Vector2(wing, 0), midpoint + Vector2(wing, 0), Color("#d5a267") if on_beat else Color("#795635"), 2.0, true)
	for tick in range(9):
		var mark := start + Vector2(length * tick / 8.0, 0)
		var height := 8.0 if tick == 4 else 4.5
		hud.draw_line(mark - Vector2(0, height), mark + Vector2(0, height), GOLD if tick == 4 else COPPER, 1.15, true)
	var bead := start + Vector2(rail_phase * length, 0)
	if on_beat:
		hud.draw_circle(bead, 10.0, Color("#ffcc7647"), true, -1.0, true)
	_stud(hud, bead, 5.2, on_beat)
	var just_ensemble := feedback == "合奏！" and model.time < feedback_end
	for index in range(3):
		_stud(hud, Vector2(751 + 21 * index, 62), 4.4, index < model.combo or just_ensemble)

func _stud(canvas: CanvasItem, at: Vector2, radius: float, lit: bool) -> void:
	canvas.draw_circle(at + Vector2(0, 1.3), radius + 1.0, Color("#190f0a"), true, -1.0, true)
	canvas.draw_circle(at, radius, GOLD if lit else COPPER.darkened(0.48), true, -1.0, true)
	canvas.draw_circle(at - Vector2(0.9, 1.2), radius * 0.42, Color("#fff4ba") if lit else COPPER.darkened(0.25), true, -1.0, true)
