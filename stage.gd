extends Node2D

const Model = preload("res://stage_model.gd")
const Arena = preload("res://arena.gd")
const Glyph = preload("res://instrument_glyph.gd")
const TitleBackdrop = preload("res://title_backdrop.gd")
const ImpactAudio = preload("res://impact_audio.gd")
const CHEST_UI = preload("res://assets/chest-interface.png")
const BEAM_ART := Rect2(19, 136, 1547, 158)
const PLAQUE_ART := Rect2(309, 415, 966, 174)
const BASE_ART := Rect2(20, 703, 1546, 194)
const SIZE := Vector2(1250, 780)
const STAGE_AT := Vector2(73, 72)
const STAGE_SIZE := Vector2(960, 560)
const STAGE_SCALE := 1.15
const PAPER := Color("#f5e8d0")
const GOLD := Color("#f2c48b")
const DIM := Color("#c2ad92")
const COPPER := Color("#9f6a45")
const DARK_COPPER := Color("#4c3325")
const INK := Color("#382821")

var model := Model.new()
var arena := Arena.new()
var hud := Control.new()
var font_main: Font
var font_title: Font
var cover := Control.new()
var cover_copy := Control.new()
var cover_shade: ColorRect
var title_backdrop := TitleBackdrop.new()
var menu_sound: Button
var wave_heading: Label
var wave_counter: Label
var lamp_label: Label
var score_label: Label
var feedback_label: Label
var hints: Label
var sound_button: Button
var transfer: Array[Button] = []
var transfer_faces: Array[Control] = []
var transfer_titles: Array[Label] = []
var transfer_progress: Array[ColorRect] = []
var drum := AudioStreamPlayer.new()
var action_audio: Array[AudioStreamPlayer] = []
var echo_audio: AudioStreamPlayer
var lamp_audio: AudioStreamPlayer
var impact_audio := ImpactAudio.new()
var muted := false
var paused := false
var showing_guide := false
var accumulator := 0.0
var last_tick_usec := 0
var feedback := ""
var feedback_end := 0.0
var last_lamp_audio := -1.0
var starting_view := Model.State.READY
var rail_phase := 0.0
var meter_time := 0.0

func _ready() -> void:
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
	_build_audio()
	get_window().focus_exited.connect(_lose_focus)
	_redraw_cover()
	_update_hud()
	queue_redraw()

func _paper_skin(fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(2)
	box.shadow_color = Color("#08090696")
	box.shadow_size = 7
	box.shadow_offset = Vector2(1, 5)
	return box

func _rect(parent: Control, area: Rect2, fill: Color) -> ColorRect:
	var node := ColorRect.new()
	node.position = area.position
	node.size = area.size
	node.color = fill
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node

func _paper_sheet(parent: Control, area: Rect2, fill: Color) -> Panel:
	var node := Panel.new()
	node.position = area.position
	node.size = area.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_stylebox_override("panel", _paper_skin(fill))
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
	var texture := AtlasTexture.new()
	texture.atlas = CHEST_UI
	texture.region = PLAQUE_ART
	texture.filter_clip = true
	var wood := TextureRect.new()
	wood.texture = texture
	wood.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wood.position = area.position
	wood.size = area.size
	wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(wood)
	return wood

func _plaque_button(parent: Control, value: String, area: Rect2, callback: Callable) -> Button:
	var button := _button(parent, value, area, callback)
	button.self_modulate = Color.TRANSPARENT
	var wood := _wood(button, Rect2(Vector2.ZERO, area.size))
	var lettering := _label(button, value, Rect2(Vector2.ZERO, area.size), 24, PAPER, true, true)
	button.mouse_entered.connect(func() -> void:
		wood.modulate = Color(1.21, 1.13, 0.97)
		lettering.modulate = GOLD)
	button.mouse_exited.connect(func() -> void:
		wood.modulate = Color.WHITE
		lettering.modulate = Color.WHITE)
	button.button_down.connect(func() -> void:
		wood.position.y = 2.0
		lettering.position.y = 2.0)
	button.button_up.connect(func() -> void:
		wood.position.y = 0.0
		lettering.position.y = 0.0)
	return button

func _glyph(parent: Control, index: int, at: Vector2, tint: Color) -> void:
	var node := Glyph.new()
	node.instrument = index
	node.tint = tint
	node.position = at
	node.size = Vector2(46, 46)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)

func _build_hud() -> void:
	sound_button = _button(hud, "声音开", Rect2(976, 3, 98, 34), _toggle_sound)
	_button(hud, "暂停", Rect2(1082, 3, 83, 34), _pause)
	wave_heading = _label(hud, "", Rect2(115, 46, 235, 36), 21, PAPER, false, true)
	wave_counter = _label(hud, "", Rect2(350, 47, 40, 33), 14, DIM, true)
	lamp_label = _label(hud, "", Rect2(839, 49, 156, 29), 17, PAPER, false, true)
	score_label = _label(hud, "", Rect2(1007, 48, 131, 32), 16, PAPER, false, true)
	feedback_label = _label(hud, "", Rect2(728, 70, 90, 17), 12, GOLD, true)
	hints = _label(hud, "", Rect2(240, 236, 770, 28), 18, PAPER, true, true)
	hints.add_theme_color_override("font_shadow_color", Color("#091510"))
	hints.add_theme_constant_override("shadow_offset_y", 2)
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
		_wood(face, Rect2(Vector2.ZERO, card.size)).show_behind_parent = true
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
	add_child(impact_audio)

func _drum_resume() -> void:
	if muted or paused or showing_guide:
		return
	var delay := clampf(AudioServer.get_time_to_next_mix() + AudioServer.get_output_latency(), 0.0, 0.16)
	drum.play(fposmod(model.phase + accumulator + delay, 15.0))

func _stop_audio() -> void:
	drum.stop()
	for player in action_audio + [echo_audio, lamp_audio]:
		player.stop()
	impact_audio.stop()

func _toggle_sound() -> void:
	muted = not muted
	var text := "声音关" if muted else "声音开"
	sound_button.text = text
	if is_instance_valid(menu_sound):
		menu_sound.text = text
	if muted:
		_stop_audio()
	elif _live():
		_drum_resume()

func _live() -> bool:
	return not paused and not showing_guide and model.state in [Model.State.PREPARE, Model.State.FIGHT]

func _reset_clock() -> void:
	accumulator = 0.0
	last_tick_usec = Time.get_ticks_usec()

func _new_round() -> void:
	model = Model.new()
	arena.model = model
	arena.clear_effects()
	arena.attack_pose = null
	feedback = ""
	last_lamp_audio = -1.0
	paused = false
	showing_guide = false
	_stop_audio()
	model.begin()
	starting_view = model.state
	_reset_clock()
	_drum_resume()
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
	if _live():
		_pause()

func _pause() -> void:
	if model.state not in [Model.State.PREPARE, Model.State.FIGHT]:
		return
	paused = not paused
	_stop_audio()
	_reset_clock()
	if not paused:
		_drum_resume()
	_redraw_cover()

func _toggle_guide() -> void:
	showing_guide = not showing_guide
	if showing_guide:
		_stop_audio()
	else:
		_reset_clock()
		if _live():
			_drum_resume()
	_redraw_cover(not showing_guide and model.state == Model.State.READY)

func _redraw_cover(focus_guide := false) -> void:
	menu_sound = null
	for child in cover_copy.get_children():
		cover_copy.remove_child(child)
		child.queue_free()
	var main_menu := model.state == Model.State.READY
	title_backdrop.visible = main_menu
	title_backdrop.track_pointer = main_menu and not showing_guide
	cover_copy.position = Vector2.ZERO if main_menu else (SIZE - STAGE_SIZE) * 0.5
	cover_copy.size = SIZE if main_menu else STAGE_SIZE
	cover_shade.color = Color("#101a16") if main_menu else Color("#09110ed2")
	if main_menu:
		cover.show()
		if not showing_guide:
			_title_cover(focus_guide)
			return
	if showing_guide:
		cover.show()
		_guide_cover()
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
				_label(cover_copy, "歇一拍", Rect2(268, 130, 424, 83), 54, PAPER, true, true)
				_label(cover_copy, "WASD 走位　·　左键出招　·　1–3 切换乐器", Rect2(240, 221, 480, 31), 16, DIM, true)
				_plaque_button(cover_copy, "继续", Rect2(391, 281, 178, 50), _pause)
				_button(cover_copy, "玩法说明", Rect2(360, 348, 120, 38), _toggle_guide)
				menu_sound = _button(cover_copy, "声音关" if muted else "声音开", Rect2(480, 348, 120, 38), _toggle_sound)

func _menu_button(parent: Control, value: String, area: Rect2, callback: Callable, primary := false) -> Button:
	var node := _button(parent, value, area, callback)
	node.focus_mode = Control.FOCUS_ALL
	node.add_theme_font_override("font", font_main)
	node.add_theme_font_size_override("font_size", 20)
	var normal := Color("#eac690") if primary else Color("#23332c")
	var hover := Color("#f5d7a4") if primary else Color("#31473c")
	var pressed := Color("#d7aa6f") if primary else Color("#192a23")
	for style in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(7)
		box.bg_color = normal if style == "normal" else hover if style == "hover" else pressed
		node.add_theme_stylebox_override(style, box)
	var focus := StyleBoxFlat.new()
	focus.set_corner_radius_all(9)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(3.0)
	focus.border_color = GOLD
	node.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, INK if primary else PAPER)
	return node

func _title_cover(focus_guide: bool) -> void:
	_label(cover_copy, "锦衣 Studio「文脉新生」", Rect2(81, 94, 407, 43), 16, Color("#e6c5a3"))
	var title := _label(cover_copy, "一曲退百妖", Rect2(76, 217, 590, 132), 88, PAPER, false, true)
	title.add_theme_color_override("font_shadow_color", Color("#09130ed7"))
	title.add_theme_constant_override("shadow_offset_y", 5)
	_label(cover_copy, "踩准鼓点，把纸怪推出戏台。\n用琵琶、唢呐和编钟守住三盏灯。", Rect2(81, 362, 495, 78), 21, Color("#dfd2b9"))
	var start := _menu_button(cover_copy, "开始游戏", Rect2(81, 467, 246, 50), _new_round, true)
	var guide := _menu_button(cover_copy, "玩法说明", Rect2(81, 528, 246, 50), _toggle_guide)
	menu_sound = _menu_button(cover_copy, "声音关" if muted else "声音开", Rect2(81, 589, 246, 50), _toggle_sound)
	var actions: Array[Button] = [start, guide, menu_sound]
	for index in range(actions.size()):
		var previous := actions[posmod(index - 1, actions.size())].get_path()
		var next := actions[(index + 1) % actions.size()].get_path()
		actions[index].focus_previous = previous
		actions[index].focus_next = next
		actions[index].focus_neighbor_top = previous
		actions[index].focus_neighbor_bottom = next
	var first_focus := guide if focus_guide else start
	_focus_menu_button.call_deferred(first_focus)
	_label(cover_copy, "WASD  走位       左键  出招       1–3  切换乐器", Rect2(81, 699, 388, 32), 13, DIM)

func _focus_menu_button(button: Button) -> void:
	if is_instance_valid(button) and button.is_visible_in_tree():
		button.grab_focus()

func _result_cover() -> void:
	var won := model.state == Model.State.WON
	var accent := Color("#885831") if won else Color("#923e2b")
	var paper_tone := Color("#d9c19a")
	_paper_sheet(cover_copy, Rect2(134, 85, 692, 378), paper_tone)
	_fold_corner(cover_copy, Vector2(826, 85), 26.0, paper_tone.darkened(0.19))
	_label(cover_copy, "此曲退百妖" if won else "灯火已尽", Rect2(155, 116, 650, 90), 50, INK, true, true)
	var rate := roundi(100.0 * model.clean_notes / maxi(1, model.notes))
	var stats := [["灯火", "%d/3" % model.lamps], ["踩拍率", "%d%%" % rate], ["合奏", str(model.ensembles)], ["最大连撞", str(model.best_chain)]]
	for index in range(stats.size()):
		var area := Rect2(166 + index * 160, 229, 148, 100)
		_label(cover_copy, stats[index][1], Rect2(area.position + Vector2(0, 10), Vector2(148, 52)), 30, accent, true, true)
		_label(cover_copy, stats[index][0], Rect2(area.position + Vector2(0, 65), Vector2(148, 24)), 15, INK, true, true)
	_plaque_button(cover_copy, "再来一局", Rect2(384, 359, 192, 53), _new_round)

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
		var tint: Color = Color("#8d572b") if rank == 2 else data.tint.darkened(0.65)
		var paper_tone := Color("#d6bc91")
		var card := _button(cover_copy, "", Rect2(60 + index * 292, 217, 256, 244), _select_upgrade.bind(index))
		card.add_theme_stylebox_override("normal", _paper_skin(paper_tone))
		card.add_theme_stylebox_override("hover", _paper_skin(paper_tone.lightened(0.19)))
		card.add_theme_stylebox_override("pressed", _paper_skin(paper_tone.darkened(0.10)))
		var featured: String = data.upgrade_titles[rank] if rank < 2 else "护灯"
		var explain: String = data.upgrade_descriptions[rank] if rank < 2 else "补一盏灯。满灯时抵挡下一次熄灯。"
		var header: String = "%s · %d阶" % [data.title, rank + 1] if rank < 2 else "%s已满阶" % data.title
		_fold_corner(card, Vector2(256, 0), 27.0, paper_tone.darkened(0.20))
		_label(card, str(index + 1), Rect2(19, 16, 25, 27), 17, INK, true, true)
		_glyph(card, index, Vector2(105, 24), tint)
		_label(card, header, Rect2(8, 76, 240, 26), 15, INK, true)
		_label(card, featured, Rect2(8, 101, 240, 52), 32, tint, true, true)
		var detail := _label(card, "", Rect2(21, 153, 214, 62), 16, INK, true)
		detail.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		detail.text = explain

func _guide_cover() -> void:
	var body := Control.new()
	body.position = (cover_copy.size - STAGE_SIZE) * 0.5
	body.size = STAGE_SIZE
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_copy.add_child(body)
	var paper_tone := Color("#d8c09a")
	_paper_sheet(body, Rect2(100, 37, 760, 484), paper_tone)
	_fold_corner(body, Vector2(860, 37), 29.0, paper_tone.darkened(0.19))
	_label(body, "玩法与制作说明", Rect2(100, 54, 760, 68), 37, INK, true, true)
	var text := "WASD 走位，鼠标左键出招，1–3 或点击木牌切乐器。\n朝外推纸怪，并用连撞把它们送下戏台。\n箱盖铜珠亮起时出招更强，连续三次踩准触发合奏。\n前四波清场后按 1–3 或点击折页选强化。守住灯火，清完五波。"
	_label(body, text, Rect2(121, 137, 718, 126), 18, INK, true)
	_label(body, "Codex 辅助开发、音色合成与关卡测试，ImageGen 生成戏箱、木牌、剪纸纹样与主菜单插画。\n角色、纸怪与音浪由程序绘制，演奏音色为原创合成。", Rect2(114, 278, 732, 62), 14, INK, true)
	var sources := [
		["浦东派琵琶", "https://www.ihchina.cn/project_details/12689/"],
		["于都唢呐", "https://www.ihchina.cn/project_details/12511/"],
		["曾侯乙编钟", "https://www.hbww.org.cn/zgzb/p/4695.html"],
	]
	for index in range(sources.size()):
		var source: Array = sources[index]
		_button(body, source[0], Rect2(201 + index * 187, 348, 173, 38), OS.shell_open.bind(source[1]), true)
	if model.state == Model.State.READY:
		var back := _menu_button(body, "返回", Rect2(402, 423, 156, 48), _toggle_guide, true)
		_focus_menu_button.call_deferred(back)
	else:
		_plaque_button(body, "返回", Rect2(402, 423, 156, 48), _toggle_guide)

func _update_hud() -> void:
	var wave_info := model.wave_data()
	wave_heading.text = wave_info.title
	wave_counter.text = "%d/%d" % [model.wave + 1, Model.RULES.waves.size()]
	lamp_label.text = "灯火  %d/3%s" % [model.lamps, "  ·  护灯" if model.shield else ""]
	score_label.text = "分数  %04d" % model.score
	hints.text = wave_info.hint
	hints.visible = _live() and model.state == Model.State.PREPARE
	for index in range(transfer.size()):
		var card := transfer[index]
		var selected := model.equipped == index
		var face := transfer_faces[index]
		face.position.y = (-4.0 if selected else 0.0) + (2.0 if card.is_pressed() else 0.0)
		var finish := Color(1.16, 1.06, 0.94) if selected else Color(0.85, 0.78, 0.71)
		face.modulate = finish.lightened(0.12) if card.is_hovered() else finish
		transfer_titles[index].modulate = GOLD if selected else Color.WHITE
		face.queue_redraw()
		var value := clampf((model.ready_at[index] - model.time) / model.cooldown(index), 0.0, 1.0)
		transfer_progress[index].size.x = 71.0 * value
	feedback_label.text = feedback if model.time < feedback_end else ""
	hud.queue_redraw()

func _arena_state_changed() -> void:
	starting_view = model.state
	if model.state in [Model.State.CHOOSE, Model.State.WON, Model.State.LOST]:
		_stop_audio()
	_redraw_cover()

func _process(delta: float) -> void:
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
		arena.cursor = arena.projection.to_world(arena.get_local_mouse_position())
		arena.show_cursor = Model.FIELD.has_point(arena.cursor)
		if arena.show_cursor and arena.cursor.distance_to(model.position) > 1.0:
			model.aim = model.position.direction_to(arena.cursor)
	var ending_wave := starting_view != model.state and model.state in [Model.State.CHOOSE, Model.State.WON, Model.State.LOST]
	if ending_wave and drum.playing:
		drum.stop()
	if was_live or (ending_wave and not showing_guide):
		var landing := arena.update_effects(delta)
		if not muted:
			var events: Array[Dictionary] = []
			if was_live:
				events = model.events
			impact_audio.play_frame(events, landing, delta)
	if was_live:
		for event in model.events:
			arena.push_event(event)
			if not muted:
				if event.kind == "echo":
					echo_audio.play()
				elif event.kind in ["lamp", "shield"] and model.time > last_lamp_audio + 0.10:
					last_lamp_audio = model.time
					lamp_audio.play()
		model.events.clear()
	if model.state != starting_view and (not ending_wave or not arena.has_falling()):
		_arena_state_changed()
	arena.acting = _live()
	meter_time = model.phase + accumulator
	arena.beat_clock = meter_time
	rail_phase = fposmod(meter_time / Model.BEAT + 0.5, 1.0)
	_update_hud()
	queue_redraw()
	arena.queue_redraw()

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
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if key == KEY_ESCAPE:
			if showing_guide:
				_toggle_guide()
			else:
				_pause()
			get_viewport().set_input_as_handled()
		elif not showing_guide and key in [KEY_1, KEY_2, KEY_3]:
			var index := key - KEY_1
			if model.state == Model.State.CHOOSE and starting_view == model.state:
				_select_upgrade(index)
			else:
				_equip(index)
		elif not showing_guide and key == KEY_SPACE and _live():
			_attack(model.aim)
		elif not showing_guide and key == KEY_ENTER:
			if paused:
				_pause()
			elif starting_view == model.state and model.state in [Model.State.WON, Model.State.LOST]:
				_new_round()

func _unhandled_input(event: InputEvent) -> void:
	if _live() and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local := (arena.make_input_local(event) as InputEventMouseButton).position
		if Rect2(Vector2.ZERO, STAGE_SIZE).has_point(local):
			_attack(arena.projection.to_world(local) - model.position)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#0c1612"))
	draw_texture_rect_region(CHEST_UI, Rect2(73, 710, 1104, 69), BASE_ART, Color(0.69, 0.58, 0.49))

func _draw_chest_hud() -> void:
	hud.draw_texture_rect_region(CHEST_UI, Rect2(73, 37, 1104, 54), BEAM_ART)
	var start := Vector2(415, 64)
	var length := 290.0
	var midpoint := start + Vector2(length * 0.5, 0)
	var wing := Model.WINDOW / Model.BEAT * length
	var on_beat := _live() and Model.beat_near(meter_time)
	hud.draw_line(start, start + Vector2(length, 0), Color("#180f0c"), 2.0, true)
	hud.draw_line(midpoint - Vector2(wing, 0), midpoint + Vector2(wing, 0), Color("#b88247") if on_beat else Color("#734f31"), 2.0, true)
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
	canvas.draw_circle(at, radius, GOLD if lit else COPPER.darkened(0.38), true, -1.0, true)
	canvas.draw_circle(at - Vector2(0.9, 1.2), radius * 0.42, Color("#fff4ba") if lit else COPPER, true, -1.0, true)
