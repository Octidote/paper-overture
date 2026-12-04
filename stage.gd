extends Node2D

const Model = preload("res://stage_model.gd")
const Arena = preload("res://arena.gd")
const TitleBackdrop = preload("res://title_backdrop.gd")
const StartupIntro = preload("res://startup_intro.gd")
const ImpactAudio = preload("res://impact_audio.gd")
const InstrumentAudio = preload("res://instrument_audio.gd")
const Tutorial = preload("res://tutorial.gd")
const ChapterTransition = preload("res://chapter_transition.gd")
const ChapterDialogue = preload("res://chapter_dialogue.gd")
const TownCutscene = preload("res://town_cutscene.gd")
const BossFinale = preload("res://boss_finale.gd")
const CHAPTER_OPEN_AUDIO = preload("res://assets/chapter-transition.wav")
const CHAPTER_WING_AUDIO = preload("res://assets/chapter-wing.wav")
const CHAPTER_TOWN_AUDIO = preload("res://assets/chapter-town.wav")
const TOWN_CLAPPER_AUDIO = preload("res://assets/rehearsal-clapper.wav")
const TOWN_CHEST_AUDIO = preload("res://assets/chest-drop.wav")
const FINALE_AUDIO = preload("res://assets/boss-finale.wav")
const Escort = preload("res://escort_run.gd")
const Rehearsal = preload("res://town_rehearsal.gd")
const RehearsalAudio = preload("res://rehearsal_audio.gd")
const RehearsalScore = preload("res://rehearsal_score.gd")
const Glyph = preload("res://instrument_glyph.gd")
const CurtainBoss = preload("res://curtain_boss.gd")
const BossGuide = preload("res://boss_guide.gd")
const BossHealthBar = preload("res://boss_health_bar.gd")
const EndlessRun = preload("res://endless_run.gd")
const EndlessStarterArt = preload("res://endless_starter_art.gd")
const EndlessUpgradeArt = preload("res://endless_upgrade_art.gd")
const PlayerSettings = preload("res://player_settings.gd")
const Soundtrack = preload("res://soundtrack.gd")
const CustomSong = preload("res://custom_song.gd")
const CustomMusic = preload("res://custom_music.gd")
const STORY_BEAT = preload("res://assets/backing.wav")
const ARENA_BEAT = preload("res://assets/arena-beat.wav")
const CHEST_UI = preload("res://assets/chest-interface.png")
const OPERA_UI = preload("res://assets/opera-ui.png")
const TITLE_WORDMARK = preload("res://assets/title-wordmark.png")
const CHAPTER_SCROLL = preload("res://assets/chapter-scroll-signs.png")
const CHAPTER_SCROLL_WITHOUT_BANNERS = preload("res://assets/chapter-scroll-tall.png")
const CHAPTER_SCROLL_HEADING = preload("res://assets/chapter-scroll-heading.png")
const CHAPTER_SCROLL_HEADING_CROP := Rect2(90, 65, 1976, 551)
const CHAPTER_SCROLL_SHADER = preload("res://chapter_scroll.gdshader")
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
const ENDLESS_PROGRESS_SIGN := Rect2(68, 24, 226, 58)
const ENDLESS_BEAT_SIGN := Rect2(456, 37, 368, 33)
const ENDLESS_STAMINA_SIGN := Rect2(927, 37, 248, 47)
const ENDLESS_EXPERIENCE_TRACK := Rect2(83, 74, 195, 2.5)
const STORY_TITLE := "第一关 · 戏箱初开"
const CHAPTER_TWO_TITLE := "第二关 · 林间送箱"
const CHAPTER_THREE_TITLE := "第三关 · 街巷接奏"
const BOSS_TITLE := "第四关 · 空面伶"
const BOSS_HEALTH_AT := Vector2(405, 100)
const CHAPTER_TITLES := [STORY_TITLE, CHAPTER_TWO_TITLE, CHAPTER_THREE_TITLE, BOSS_TITLE]
const CHAPTER_SCROLL_EDGES := [67.0, 349.0, 623.0, 911.0, 1184.0]
const CHAPTER_SCROLL_RECT := Rect2(16, 74, 1218, 574)
const CHAPTER_SCROLL_HITS_Y := 128.0
const CHAPTER_INSCRIPTIONS := [
	{"rect": Rect2(154, 398, 91, 31), "size": 21, "step": 0.0, "ink": Color("#211509"), "shade": Color("#ddb47759"),
		"cleared": Vector2(169, 435), "selected": Vector2(241, 434)},
	{"rect": Rect2(385, 396, 34, 108), "size": 23, "step": 23.0, "ink": Color("#f3cb8e"), "shade": Color("#30231a"),
		"cleared": Vector2(350, 513), "selected": Vector2(427, 467)},
	{"rect": Rect2(654, 335, 37, 94), "size": 21, "step": 20.5, "ink": Color("#f5d7a0"), "shade": Color("#171a15"),
		"cleared": Vector2(626, 446), "selected": Vector2(702, 426)},
	{"rect": Rect2(1109, 171, 42, 90), "size": 22, "step": 24.0, "light_x": 1056.0,
		"ink": Color("#f8dfb3"), "shade": Color("#272c24"),
		"cleared": Vector2(1035, 178), "selected": Vector2(1115, 262)},
]
const CHAPTER_GOALS := ["学会三件乐器，守住戏台灯火。", "过松径与溪桥，护送旅人进镇。",
	"接齐五站的空拍，完成灯棚合奏。", "躲过水袖和飞纸，用音浪击中破绽。"]
const REHEARSAL_CHART_SIZE := Vector2(1060, 280)
const INSTRUMENT_ROW_Y := 728.0
const FINALE_INSTRUMENT_ROW_Y := 166.0
const ESCORT_FEEDBACK_ORDER := ["escort_checkpoint", "escort_guard", "escort_block", "escort_hurt"]

enum Mode { ENDLESS, STORY }
enum ChapterView { NONE, TRANSITION, TOWN, FINALE }

class InstrumentGlyph extends Control:
	var instrument := 0

	func _draw() -> void:
		Glyph.paint(self, instrument, size * 0.5)


var model := Model.new()
var arena := Arena.new()
var hud := Control.new()
var font_main: Font
var font_title: Font
var cover := Control.new()
var cover_copy := Control.new()
var cover_shade: ColorRect
var title_backdrop := TitleBackdrop.new()
static var _startup_played := false
var _startup_intro := StartupIntro.new()
var _startup_clapper: AudioStreamPlayer
var _startup_skip_key := KEY_NONE
var _startup_skip_mouse := false
var _title_story_button: Button
var chapter_transition := ChapterTransition.new()
var chapter_dialogue := ChapterDialogue.new()
var town_cutscene := TownCutscene.new()
var boss_finale := BossFinale.new()
var chapter_skip: Label
var chapter_view := ChapterView.NONE
var chapter_suspended := false
var chapter_audio: AudioStreamPlayer
var escort_audio: AudioStreamPlayer
var escort_hurt_audio: AudioStreamPlayer
var escort_block_audio: AudioStreamPlayer
var rehearsal: Rehearsal
var boss: CurtainBoss
var endless: EndlessRun
var custom_music := CustomMusic.new()
var _custom_selecting := false
var _custom_selection: CustomSong.Track
var _pending_song: CustomSong.Track
var _custom_ready := false
var _custom_status := ""
var _custom_analysis: Thread
var _custom_picker: FileDialog
var _custom_dialog_open := false
var _custom_bpm: SpinBox
var _custom_offset: SpinBox
var _custom_preview: Button
var _custom_ruler: Control
var boss_snap: AudioStreamPlayer
var boss_wipe: AudioStreamPlayer
var boss_drum: AudioStreamPlayer
var boss_clapper: AudioStreamPlayer
var boss_land: AudioStreamPlayer
var boss_step: AudioStreamPlayer
var boss_sweep: AudioStreamPlayer
var boss_paper: AudioStreamPlayer
var boss_mask_land: AudioStreamPlayer
var rehearsal_audio := RehearsalAudio.new()
var rehearsal_panel: RehearsalScore
var _seal_paper := _atlas_piece(OPERA_UI, VERMILION_ART)
var _jade_paper := _atlas_piece(OPERA_UI, JADE_ART)
var _playbill_paper := _atlas_piece(OPERA_UI, PLAYBILL_ART)
var _endless_controls_skin := _paper_skin(_jade_paper, Color(0.60, 0.62, 0.55))
var settings_sound: Button
var settings_display: Button
var settings_path := "user://settings.cfg"
var progress_path := "user://story_progress.cfg"
var endless_record_path := "user://endless_record.cfg"
var best_survival := 0
var best_endless_clears := 0
var preferences := PlayerSettings.new()
var _settings_page := 0
var _capture_key := -1
var _key_buttons: Array[Button] = []
var _key_status: Label
var _fps_choice: OptionButton
var _chapter_pick := 0
var _chapter_cards: Array[Button] = []
var _chapter_tags: Array[Panel] = []
var _chapter_scroll_material: ShaderMaterial
var _chapter_selection: Panel
var _chapter_goal: Label
var _chapter_cleared: Array[int] = []
var _tea_demo_seen := false
var _boss_guide_seen := false
var _boss_guide_auto := false
var _boss_guide_page := -1
var _windowed_size := Vector2i(SIZE)
var wave_heading: Label
var wave_counter: Label
var lamp_label: Label
var score_label: Label
var feedback_label: Label
var hints: Label
var boss_hint: Label
var boss_health_bar := BossHealthBar.new()
var endless_experience: Label
var endless_area: Label
var endless_header := Control.new()
var endless_time: Label
var endless_stamina: Label
var endless_score: Label
var endless_feedback: Label
var lesson_sign: Panel
var lesson_heading: Label
var lesson_instruction: Label
var sound_button: Button
var pause_button: Button
var transfer: Array[Button] = []
var transfer_faces: Array[Control] = []
var transfer_wood: Array[TextureRect] = []
var transfer_titles: Array[Label] = []
var transfer_branches: Array[Label] = []
var transfer_keys: Array[Label] = []
var transfer_progress: Array[ColorRect] = []
var bell_charge_fill: ColorRect
var _choosing_starter := false
var _starter_index := 1
var _last_starter_index := 1
var _starter_plaques: Array[Button] = []
var _starter_outlines: Array[Panel] = []
var _starter_preview: EndlessStarterArt
var _starter_title: Label
var _starter_role: Label
var _starter_cooldown: Label
var _starter_branches: Label
var _starter_back: Button
var _branch_picker := -1
var drum := AudioStreamPlayer.new()
var soundtrack := Soundtrack.new()
var _soundtrack_unfocused := false
var instrument_audio := InstrumentAudio.new()
var boss_open_audio: AudioStreamPlayer
var boss_guard_audio: AudioStreamPlayer
var lamp_audio: AudioStreamPlayer
var impact_audio := ImpactAudio.new()
var muted := false
var paused := false
var showing_settings := false
var fullscreen := false
var confirming_exit := false
var story_intro := false
var showing_chapters := false
var mode := Mode.ENDLESS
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
	_load_story_progress()
	_load_endless_record()
	font_main = load("res://assets/text.woff2") if ResourceLoader.exists("res://assets/text.woff2") else ThemeDB.fallback_font
	font_title = load("res://assets/title.woff2") if ResourceLoader.exists("res://assets/title.woff2") else font_main
	font_main.fallbacks = [
		preload("res://assets/rehearsal-guide-sans.ttf"),
		preload("res://assets/boss-guide-sans.ttf"),
	]
	if font_title != font_main:
		font_title.fallbacks = [
			preload("res://assets/rehearsal-guide-serif.ttf"),
			preload("res://assets/boss-guide-serif.ttf"),
		]
	arena.position = STAGE_AT
	arena.scale = Vector2.ONE * STAGE_SCALE
	arena.model = model
	arena.ui_font = font_main
	add_child(arena)
	add_child(hud)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.theme = _tooltip_theme()
	hud.draw.connect(_draw_chest_hud)
	_build_hud()
	_startup_intro.size = SIZE
	_startup_intro.mouse_filter = Control.MOUSE_FILTER_STOP
	_startup_intro.hide()
	hud.add_child(_startup_intro)
	chapter_transition.stage_at = STAGE_AT
	chapter_transition.stage_scale = STAGE_SCALE
	chapter_transition.hide()
	hud.add_child(chapter_transition)
	hud.move_child(chapter_transition, cover.get_index())
	_build_chapter_overlay()
	town_cutscene.body_font = font_main
	town_cutscene.hide()
	hud.add_child(town_cutscene)
	hud.move_child(town_cutscene, cover.get_index())
	boss_finale.body_font = font_main
	boss_finale.hide()
	hud.add_child(boss_finale)
	hud.move_child(boss_finale, cover.get_index())
	_build_audio()
	_build_custom_picker()
	_sync_soundtrack()
	get_window().focus_exited.connect(_lose_focus)
	get_window().focus_entered.connect(_gain_focus)
	_redraw_cover()
	_update_hud()
	queue_redraw()
	_play_startup_if_main_scene.call_deferred()

func _play_startup_if_main_scene() -> void:
	if _startup_played or get_tree().current_scene != self:
		return
	_startup_played = true
	_startup_intro.seek(0.0)
	_startup_intro.show()
	cover_copy.modulate.a = 0.0
	title_backdrop.track_pointer = false
	_sync_soundtrack()

func _advance_startup(delta: float) -> void:
	if _soundtrack_unfocused:
		return
	var previous := _startup_intro.elapsed
	_startup_intro.seek(previous + minf(delta, 0.10))
	if previous < StartupIntro.OPEN_START and _startup_intro.elapsed >= StartupIntro.OPEN_START and not muted:
		_startup_clapper.play()
	cover_copy.modulate.a = _startup_intro.menu_opacity()
	if _startup_intro.elapsed >= StartupIntro.DURATION:
		_finish_startup()

func _finish_startup() -> void:
	_startup_intro.hide()
	_startup_clapper.stop()
	_startup_clapper.stream_paused = false
	cover_copy.modulate.a = 1.0
	title_backdrop.track_pointer = true
	_focus_menu_button(_title_story_button)
	_sync_soundtrack()

func _consume_startup_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if _startup_skip_key != KEY_NONE and key == _startup_skip_key:
			if not event.pressed:
				_startup_skip_key = KEY_NONE
			return true
		if _startup_intro.visible and not _soundtrack_unfocused and event.pressed and not event.echo \
				and key in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
			_startup_skip_key = key
			_finish_startup()
			return true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if _startup_skip_mouse:
			if not event.pressed:
				_startup_skip_mouse = false
			return true
		if _startup_intro.visible and not _soundtrack_unfocused and event.pressed:
			_startup_skip_mouse = true
			_finish_startup()
			return true
	return _startup_intro.visible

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

func _glyph(parent: Control, index: int, at: Vector2) -> void:
	var node := InstrumentGlyph.new()
	node.instrument = index
	node.position = at
	node.size = Vector2(46, 46)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)

func _build_hud() -> void:
	sound_button = _button(hud, _sound_text(), Rect2(976, 3, 98, 34), _toggle_sound)
	pause_button = _button(hud, "暂停", Rect2(1082, 3, 83, 34), _pause)
	wave_heading = _label(hud, "", Rect2(115, 46, 235, 36), 21, PAPER, false, true)
	wave_counter = _label(hud, "", Rect2(350, 47, 40, 33), 14, DIM, true)
	lamp_label = _label(hud, "", Rect2(839, 49, 156, 29), 17, PAPER, false, true)
	score_label = _label(hud, "", Rect2(1007, 48, 131, 32), 16, PAPER, false, true)
	feedback_label = _label(hud, "", Rect2(728, 70, 90, 17), 12, GOLD, true)
	hints = _label(hud, "", Rect2(240, 236, 770, 28), 18, PAPER, true, true)
	hints.add_theme_color_override("font_shadow_color", Color("#091510"))
	hints.add_theme_constant_override("shadow_offset_y", 2)
	boss_hint = _label(hud, "躲开横扫", Rect2(349, 48, 552, 33), 20, GOLD, true)
	boss_hint.hide()
	boss_health_bar.position = BOSS_HEALTH_AT
	boss_health_bar.size = BossHealthBar.STRIP_SIZE
	boss_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_health_bar.hide()
	hud.add_child(boss_health_bar)
	_build_endless_header()
	lesson_sign = _paper_sheet(hud, Rect2(391, 104, 468, 68))
	lesson_sign.hide()
	lesson_heading = _label(lesson_sign, "", Rect2(13, 7, 442, 25), 15, VERMILION, true, true)
	_rect(lesson_sign, Rect2(28, 32, 412, 1), Color("#a56c4055"))
	lesson_instruction = _label(lesson_sign, "", Rect2(12, 34, 444, 26), 18, INK, true)
	rehearsal_panel = RehearsalScore.new()
	rehearsal_panel.position = (SIZE - REHEARSAL_CHART_SIZE) * 0.5
	rehearsal_panel.size = REHEARSAL_CHART_SIZE
	rehearsal_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rehearsal_panel.title_font = font_title
	rehearsal_panel.main_font = font_main
	rehearsal_panel.hide()
	hud.add_child(rehearsal_panel)
	_build_instrument_plaques()
	hud.add_child(cover)
	cover.size = SIZE
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover_shade = _rect(cover, Rect2(Vector2.ZERO, SIZE), Color("#0c1512db"))
	title_backdrop.size = SIZE
	cover.add_child(title_backdrop)
	cover.add_child(cover_copy)
	cover_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _build_endless_header() -> void:
	endless_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(endless_header)
	endless_area = _label(endless_header, "", Rect2(82, 25, 111, 24), 20, PAPER, false, true)
	endless_time = _label(endless_header, "", Rect2(195, 25, 84, 24), 19, PAPER)
	endless_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	endless_experience = _label(endless_header, "", Rect2(82, 49, 203, 21), 17, PAPER)
	endless_stamina = _label(endless_header, "", Rect2(942, 41, 120, 24), 21, PAPER, false, true)
	endless_score = _label(endless_header, "", Rect2(946, 58, 213, 20), 16, DIM)
	endless_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	endless_feedback = _label(endless_header, "", Rect2(555, 72, 140, 23), 18, GOLD, true, true)
	endless_feedback.add_theme_color_override("font_outline_color", Color("#27190ff2"))
	endless_feedback.add_theme_constant_override("outline_size", 4)

func _build_instrument_plaques() -> void:
	for i in range(3):
		var data := model.instrument(i)
		var at := Vector2(230 + 300 * i, INSTRUMENT_ROW_Y)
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
		_glyph(face, i, Vector2(11, 0))
		transfer_titles.append(_label(face, data.title, Rect2(77, 2, 58, 39), 22, PAPER, false, true))
		transfer_branches.append(_label(face, "", Rect2(77, 24, 62, 15), 12, GOLD))
		var key := _label(face, preferences.key_label(i + 5), Rect2(50, 5, 25, 34), 14, DIM, true)
		key.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		transfer_keys.append(key)
		_rect(face, Rect2(77, 39, 71, 1.5), DARK_COPPER)
		transfer_progress.append(_rect(face, Rect2(77, 39, 0, 1.5), GOLD))
		if i == 2:
			bell_charge_fill = _rect(face, Rect2(77, 43, 0, 2), Color("#d9b2ef"))

func _draw_rank_studs(face: Control, index: int) -> void:
	var rank := endless.ranks[index] if endless != null else model.levels[index]
	for level in range(2):
		_stud(face, Vector2(146 + 13 * level, 22), 3.4, level < rank)

func _clip(path: String, db := 0.0, polyphony := 3, bus := &"Effects") -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load("res://assets/" + path + ".wav")
	player.volume_db = db
	player.max_polyphony = polyphony
	player.bus = bus
	add_child(player)
	return player

func _build_audio() -> void:
	for track: AudioStreamWAV in [STORY_BEAT, ARENA_BEAT]:
		track.loop_mode = AudioStreamWAV.LOOP_FORWARD
		track.loop_begin = 0
		track.loop_end = 661500
	drum.volume_db = -4.0
	drum.bus = &"Beat"
	add_child(drum)
	add_child(soundtrack)
	add_child(instrument_audio)
	add_child(rehearsal_audio)
	_startup_clapper = _clip("rehearsal-clapper", -9.0, 1)
	lamp_audio = _clip("impact", -8.0, 2)
	chapter_audio = _clip("chapter-transition", -3.0, 1)
	escort_audio = _clip("wood-chain", -7.0, 1)
	escort_hurt_audio = _clip("paper-hit", -4.0, 1)
	escort_block_audio = _clip("endless-shield", -9.0, 1)
	boss_snap = _clip("paper-beat", -2.0, 1)
	boss_wipe = _clip("chapter-wing", -8.0, 1)
	boss_drum = _clip("rehearsal-drum", -6.0, 2, &"Beat")
	boss_clapper = _clip("rehearsal-clapper", -9.0, 2, &"Beat")
	boss_land = _clip("boss-land", -8.0, 1)
	boss_step = _clip("boss-step", -15.0, 1)
	boss_sweep = _clip("boss-sweep", -11.0, 1)
	boss_paper = _clip("boss-paper", -12.0, 1)
	boss_mask_land = _clip("boss-step", -18.0, 1)
	boss_mask_land.pitch_scale = 1.22
	boss_open_audio = _clip("boss-sleeve-open", -7.0, 1)
	boss_guard_audio = _clip("boss-sleeve-block", -5.0, 1)
	add_child(impact_audio)

func _soundtrack_cue() -> Soundtrack.Cue:
	if _startup_intro.visible:
		return Soundtrack.Cue.NONE
	if _custom_selecting or (endless != null and endless.custom_song != null):
		return Soundtrack.Cue.NONE
	if chapter_view != ChapterView.NONE or rehearsal != null:
		return Soundtrack.Cue.NONE
	if boss != null:
		if boss.phase in [CurtainBoss.Phase.READY, CurtainBoss.Phase.MASK, CurtainBoss.Phase.UNMASK,
				CurtainBoss.Phase.SLEEVES, CurtainBoss.Phase.CODA]:
			return Soundtrack.Cue.BOSS
		return Soundtrack.Cue.NONE
	if model.state in [Model.State.PREPARE, Model.State.FIGHT, Model.State.CHOOSE]:
		if endless != null:
			return Soundtrack.Cue.ENDLESS
		if model.escort != null:
			return Soundtrack.Cue.FOREST
	if model.state == Model.State.READY and not story_intro:
		return Soundtrack.Cue.TITLE
	return Soundtrack.Cue.NONE

func _sync_soundtrack() -> void:
	var upgrading := endless != null and model.state == Model.State.CHOOSE
	soundtrack.route(_soundtrack_cue(), paused or muted or _soundtrack_unfocused or upgrading)
	_sync_custom_playback()

func _drum_resume() -> void:
	if muted or paused or showing_settings or rehearsal != null or boss != null \
			or (endless != null and endless.custom_song != null):
		return
	var track: AudioStreamWAV = ARENA_BEAT if endless != null or model.escort != null else STORY_BEAT
	if drum.stream != track:
		drum.stream = track
	var delay := clampf(AudioServer.get_time_to_next_mix() + AudioServer.get_output_latency(), 0.0, 0.16)
	drum.play(fposmod(model.phase + accumulator + delay, 15.0))

func _stop_audio(keep_rehearsal := false, keep_escort_contacts := false) -> void:
	drum.stop()
	chapter_audio.stop()
	instrument_audio.stop()
	if not keep_rehearsal:
		rehearsal_audio.stop()
	if not keep_escort_contacts:
		for voice in [escort_hurt_audio, escort_block_audio]:
			voice.stop()
			voice.stream_paused = false
	for player in [lamp_audio, escort_audio, boss_snap, boss_wipe,
			boss_drum, boss_clapper, boss_land, boss_step, boss_sweep, boss_paper, boss_mask_land, boss_open_audio, boss_guard_audio]:
		player.stop()
		player.stream_paused = false
	impact_audio.stop()

func _toggle_sound() -> void:
	muted = not muted
	preferences.apply_audio(muted)
	sound_button.text = _sound_text()
	if is_instance_valid(settings_sound):
		settings_sound.text = _sound_text()
	if muted:
		_stop_audio(rehearsal != null)
	elif _live():
		_drum_resume()
	_sync_soundtrack()
	_save_settings()

func _sound_text() -> String:
	return "声音关" if muted else "声音开"

func _build_custom_picker() -> void:
	add_child(custom_music)
	_custom_picker = FileDialog.new()
	_custom_picker.title = "选择本地音乐"
	_custom_picker.access = FileDialog.ACCESS_FILESYSTEM
	_custom_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_custom_picker.use_native_dialog = true
	_custom_picker.filters = PackedStringArray(["*.mp3, *.wav, *.ogg ; 音乐文件"])
	_custom_picker.file_selected.connect(_start_song_analysis)
	_custom_picker.canceled.connect(func() -> void: _custom_dialog_open = false)
	add_child(_custom_picker)

func _open_custom_setup() -> void:
	_reset_run()
	_custom_selecting = true
	_begin_run()

func _browse_song() -> void:
	_custom_dialog_open = true
	_custom_picker.popup_centered_ratio(0.72)

func _start_song_analysis(path: String) -> void:
	_custom_dialog_open = false
	if not _custom_selecting or _custom_analysis != null:
		return
	custom_music.clear_track()
	_custom_status = "正在分析拍点…"
	_custom_analysis = Thread.new()
	if _custom_analysis.start(CustomSong.analyse.bind(path)) != OK:
		_custom_analysis = null
		_custom_status = "无法开始分析，请重新选曲。"
	_redraw_cover()

func _poll_custom_analysis() -> void:
	if _custom_analysis == null or _custom_analysis.is_alive():
		return
	var result: Variant = _custom_analysis.wait_to_finish()
	_custom_analysis = null
	if not result is Dictionary:
		_custom_status = "无法分析这段音乐，请重新选曲。"
	elif result.has("error"):
		_custom_status = result.error
	else:
		_custom_selection = result.track
		_custom_ready = _custom_selection.automatic
		_custom_status = "已识别拍点，试听时可看铜珠。" if _custom_ready else "节拍不够明显，请填写并应用手动节拍。"
	if _custom_selecting:
		_redraw_cover()

func _exit_tree() -> void:
	if _custom_analysis != null:
		_custom_analysis.wait_to_finish()

func _apply_custom_beat() -> void:
	if _custom_selection == null or _custom_analysis != null:
		return
	_custom_bpm.apply()
	_custom_offset.apply()
	_custom_selection.apply_manual(_custom_bpm.value, _custom_offset.value * 0.001)
	_custom_ready = true
	_custom_status = "已应用手动节拍。"
	_redraw_cover()

func _preview_song() -> void:
	if _custom_selection == null:
		return
	if custom_music.playing:
		custom_music.clear_track()
		_custom_preview.text = "试听"
	else:
		soundtrack.restart_if_playing(Soundtrack.Cue.TITLE)
		custom_music.start_track(_custom_selection)
		_custom_preview.text = "停止试听"

func _confirm_custom_song() -> void:
	if _custom_ready and _custom_analysis == null:
		_open_endless_picker(1, _custom_selection)

func _sync_custom_playback() -> void:
	if _custom_selecting:
		custom_music.stream_paused = _soundtrack_unfocused or _custom_dialog_open
		if is_instance_valid(_custom_ruler):
			_custom_ruler.queue_redraw()
		return
	if endless == null or endless.custom_song == null:
		return
	if model.state == Model.State.LOST:
		if custom_music.track != null:
			custom_music.clear_track()
		return
	var playing_song := model.state == Model.State.FIGHT and _live() and not _soundtrack_unfocused
	if playing_song and custom_music.track == null:
		custom_music.start_track(endless.custom_song)
	custom_music.stream_paused = not playing_song

func _update_song_time() -> void:
	if endless != null and endless.custom_song != null and model.state == Model.State.FIGHT:
		endless.song_time = custom_music.audible_time()

func _display_text() -> String:
	return "全屏模式" if fullscreen else "窗口模式"

func _toggle_fullscreen() -> void:
	_set_fullscreen(not fullscreen)
	settings_display.text = _display_text()
	_save_settings()

func _set_fullscreen(enabled: bool) -> void:
	if enabled == fullscreen:
		return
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
	if not settings_path.is_empty() and config.load(settings_path) == OK:
		preferences.load_from(config)
		var saved_mute: Variant = config.get_value("audio", "muted", false)
		var saved_fullscreen: Variant = config.get_value("display", "fullscreen", false)
		muted = saved_mute is bool and saved_mute
		if saved_fullscreen is bool and saved_fullscreen:
			_set_fullscreen(true)
	preferences.apply_audio(muted)
	preferences.apply_display()

func _save_settings() -> void:
	if settings_path.is_empty():
		return
	var config := ConfigFile.new()
	config.set_value("audio", "muted", muted)
	config.set_value("display", "fullscreen", fullscreen)
	preferences.write_to(config)
	if config.save(settings_path) != OK:
		push_warning("Could not save the local game settings.")

func _load_story_progress() -> void:
	var config := ConfigFile.new()
	if progress_path.is_empty() or config.load(progress_path) != OK:
		return
	var cleared: Variant = config.get_value("story", "cleared_chapters", [])
	if cleared is Array:
		for chapter in range(1, CHAPTER_TITLES.size() + 1):
			if chapter in cleared:
				_chapter_cleared.append(chapter)
	_tea_demo_seen = 3 in _chapter_cleared or config.get_value("story", "tea_demo_seen", false) == true
	_boss_guide_seen = config.get_value("story", "boss_guide_seen", false) == true

func _record_story_clear() -> void:
	if mode != Mode.STORY or model.state != Model.State.WON:
		return
	var chapter := 4 if boss != null else 3 if rehearsal != null else 2 if model.escort != null else 1
	if chapter in _chapter_cleared:
		return
	_chapter_cleared.append(chapter)
	_save_story_progress()

func _save_story_progress() -> void:
	if progress_path.is_empty():
		return
	var config := ConfigFile.new()
	config.load(progress_path)
	config.set_value("story", "cleared_chapters", _chapter_cleared)
	config.set_value("story", "tea_demo_seen", _tea_demo_seen)
	config.set_value("story", "boss_guide_seen", _boss_guide_seen)
	if config.save(progress_path) != OK:
		push_warning("Could not save the local story progress.")

func _load_endless_record() -> void:
	var config := ConfigFile.new()
	if endless_record_path.is_empty() or config.load(endless_record_path) != OK:
		return
	var elapsed: Variant = config.get_value("record", "tenths", 0)
	var defeated: Variant = config.get_value("record", "clears", 0)
	if elapsed is int and defeated is int:
		best_survival = maxi(0, elapsed)
		best_endless_clears = maxi(0, defeated)

func _record_endless_clear() -> void:
	var elapsed := floori(endless.survival * 10.0)
	if elapsed < best_survival or (elapsed == best_survival and endless.clears <= best_endless_clears):
		return
	best_survival = elapsed
	best_endless_clears = endless.clears
	if endless_record_path.is_empty():
		return
	var config := ConfigFile.new()
	config.set_value("record", "tenths", best_survival)
	config.set_value("record", "clears", best_endless_clears)
	if config.save(endless_record_path) != OK:
		push_warning("Could not save the endless record.")

static func _elapsed(tenths: int, precise := false) -> String:
	var whole := floori(tenths / 10.0)
	var caption := "%02d:%02d" % [floori(whole / 60.0), whole % 60]
	return caption + ".%d" % (tenths % 10) if precise else caption

func _live() -> bool:
	return chapter_view == ChapterView.NONE and not paused and not showing_settings \
		and not _awaiting_boss_challenge() and model.state in [Model.State.PREPARE, Model.State.FIGHT]

func _awaiting_boss_challenge() -> bool:
	return boss != null and boss.phase == CurtainBoss.Phase.AWAIT_CHALLENGE

func _reset_clock() -> void:
	accumulator = 0.0
	last_tick_usec = Time.get_ticks_usec()

func _open_endless_picker(initial := 1, song: CustomSong.Track = null) -> void:
	_reset_run()
	_starter_index = initial
	_pending_song = song
	_choosing_starter = true
	_begin_run()

func _new_round(instrument_index: int) -> void:
	if not _choosing_starter or instrument_index not in [0, 1, 2]:
		return
	_last_starter_index = instrument_index
	var song := _pending_song
	_reset_run()
	mode = Mode.ENDLESS
	endless = EndlessRun.new(instrument_index)
	endless.custom_song = song
	model = endless
	arena.model = model
	arena.use_endless(endless)
	arena.transform = Transform2D.IDENTITY
	model.begin()
	_begin_run()

func _reset_run(keep_transition := false, story_combat := false) -> void:
	_choosing_starter = false
	_custom_selecting = false
	_pending_song = null
	custom_music.clear_track()
	_branch_picker = -1
	_boss_guide_auto = false
	_boss_guide_page = -1
	if not keep_transition:
		_stop_audio()
		if boss_finale.visible:
			boss_finale.hide()
			_set_chapter_hud_visibility(1.0)
	if model.escort != null or rehearsal != null:
		rehearsal = null
		arena.rehearsal = null
		arena.use_forest(false)
		arena.position = STAGE_AT
		arena.scale = Vector2.ONE * STAGE_SCALE
	if boss != null:
		boss = null
		arena.use_boss(null)
		arena.position = STAGE_AT
		arena.scale = Vector2.ONE * STAGE_SCALE
	if endless != null:
		endless = null
		arena.use_endless(null)
		arena.position = STAGE_AT
		arena.scale = Vector2.ONE * STAGE_SCALE
	if chapter_view != ChapterView.NONE and not keep_transition:
		_clear_chapter()
		arena.position = STAGE_AT
		arena.scale = Vector2.ONE * STAGE_SCALE
	model = Model.new(story_combat)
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
	showing_chapters = false
	tutorial = null

func _begin_run() -> void:
	starting_view = model.state
	_reset_clock()
	meter_time = model.rhythm_time()
	arena.beat_clock = meter_time
	rail_phase = model.beat_ruler(meter_time)
	if _live():
		_drum_resume()
	_sync_soundtrack()
	_redraw_cover()
	_update_hud()
	arena.acting = _live() and rehearsal == null and boss == null
	arena.queue_redraw()

func _open_story() -> void:
	_reset_run(false, true)
	mode = Mode.STORY
	story_intro = true
	_begin_run()

func _toggle_chapters() -> void:
	showing_chapters = not showing_chapters
	_redraw_cover()

func _start_selected_chapter() -> void:
	if not showing_chapters:
		return
	match _chapter_pick:
		0: _open_story()
		1: _start_escort(false)
		2: _start_rehearsal()
		3: _start_boss()

func _start_tutorial() -> void:
	story_intro = false
	tutorial = Tutorial.new()
	tutorial.begin(model)
	_begin_run()

func _start_story_battle() -> void:
	_reset_run(false, true)
	mode = Mode.STORY
	model.start_battle(Tutorial.battle_waves())
	_begin_run()

func _start_escort(from_bridge: bool) -> void:
	_prepare_escort(from_bridge)
	soundtrack.restart_if_playing(Soundtrack.Cue.FOREST)
	_begin_run()

func _prepare_escort(from_bridge: bool, keep_transition := false) -> void:
	_reset_run(keep_transition, true)
	mode = Mode.STORY
	model.start_escort(from_bridge)
	arena.use_forest(true)
	arena.transform = Transform2D.IDENTITY
	arena.acting = false

func _start_rehearsal() -> void:
	_prepare_rehearsal()
	_begin_run()

func _prepare_rehearsal(keep_transition := false) -> void:
	_reset_run(keep_transition)
	mode = Mode.STORY
	rehearsal = Rehearsal.new(_tea_demo_seen)
	rehearsal.phrase_started.connect(rehearsal_audio.play_phrase)
	model.state = Model.State.FIGHT
	model.position = rehearsal.position
	model.aim = rehearsal.direction
	arena.rehearsal = rehearsal
	arena.use_forest(true)
	arena.transform = Transform2D.IDENTITY
	arena.acting = false

func _interact_rehearsal() -> void:
	if rehearsal != null and _live() and rehearsal.interact():
		_reset_clock()
		_update_hud()

func _start_boss(confirm_after_reveal := false) -> void:
	_reset_run(false, true)
	mode = Mode.STORY
	model.state = Model.State.FIGHT
	_boss_guide_auto = not confirm_after_reveal and not _boss_guide_seen
	boss = CurtainBoss.new(model, confirm_after_reveal or _boss_guide_auto)
	model.position = boss.position
	model.aim = boss.direction
	arena.transform = Transform2D.IDENTITY
	arena.use_boss(boss)
	_begin_run()

func _accept_boss_challenge() -> void:
	if not _awaiting_boss_challenge() or _boss_guide_page >= 0 or _soundtrack_unfocused:
		return
	if not _boss_guide_seen:
		_show_boss_guide_page(0)
		return
	_begin_boss_fight()

func _show_boss_guide_page(page: int) -> void:
	_boss_guide_page = page
	_reset_clock()
	_redraw_cover()

func _finish_boss_guide() -> void:
	if _boss_guide_page < 0 or not _awaiting_boss_challenge() or _soundtrack_unfocused:
		return
	_boss_guide_page = -1
	_boss_guide_seen = true
	_save_story_progress()
	_begin_boss_fight()

func _begin_boss_fight() -> void:
	if boss == null or not boss.accept_challenge():
		return
	_reset_clock()
	_sync_soundtrack()
	arena.boss_fraction = 0.0
	_redraw_cover()
	_update_hud()

func _return_chapters() -> void:
	_reset_run()
	_chapter_pick = 3
	showing_chapters = true
	_begin_run()

func _return_menu() -> void:
	_reset_run()
	_begin_run()

func _retry_result() -> void:
	if endless != null:
		_open_endless_picker(_last_starter_index, endless.custom_song)
	elif boss != null:
		_start_boss()
	elif rehearsal != null:
		_start_rehearsal()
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
	_lock_chapter_cover()
	chapter_transition.seek(0.0)
	chapter_transition.clasp_push = 0.0
	chapter_transition.forest_ready = false
	chapter_transition.modulate.a = 0.0
	chapter_skip.modulate.a = 0.0
	chapter_dialogue.hide()
	chapter_transition.show()
	_play_chapter_cue(CHAPTER_OPEN_AUDIO)

func _lock_chapter_cover() -> void:
	wave_heading.hide()
	for child in cover_copy.get_children():
		if child is Button:
			child.disabled = true

func _start_town_cutscene() -> void:
	if chapter_view != ChapterView.NONE or mode != Mode.STORY or model.escort == null or model.state != Model.State.WON:
		return
	_stop_audio()
	chapter_view = ChapterView.TOWN
	_lock_chapter_cover()
	town_cutscene.begin()

func _play_chapter_cue(cue: AudioStream, volume_db := -3.0) -> void:
	chapter_audio.stop()
	chapter_audio.stream_paused = false
	chapter_audio.stream = cue
	chapter_audio.volume_db = volume_db
	if not muted:
		chapter_audio.play()

func _advance_chapter_line() -> void:
	if chapter_view == ChapterView.TOWN:
		town_cutscene.advance_line()
		return
	if not chapter_dialogue.advance_line():
		return
	match chapter_dialogue.shot:
		ChapterDialogue.Shot.MOON_FLIGHT:
			_play_chapter_cue(CHAPTER_WING_AUDIO)
		ChapterDialogue.Shot.TOWN_REVEAL:
			_play_chapter_cue(CHAPTER_TOWN_AUDIO)

func _set_chapter_hud_visibility(opacity: float) -> void:
	hud.self_modulate.a = opacity
	for child in hud.get_children():
		if child is Control and child != cover:
			child.modulate.a = opacity

func _clear_chapter() -> void:
	chapter_view = ChapterView.NONE
	chapter_suspended = false
	chapter_dialogue.hide()
	chapter_transition.hide()
	town_cutscene.hide()
	_set_chapter_hud_visibility(1.0)
	cover.modulate.a = 1.0
	cover_copy.scale = Vector2.ONE
	arena.scenery_fold = 0.0
	arena.lamp_light = 1.0
	arena.show()
	queue_redraw()

func _finish_chapter() -> void:
	if chapter_view == ChapterView.FINALE:
		_finish_boss_finale()
		return
	if chapter_view == ChapterView.TOWN:
		if rehearsal == null:
			_prepare_rehearsal(true)
		arena.transform = Transform2D.IDENTITY
	elif model.escort == null:
		_prepare_escort(false, true)
	chapter_audio.stop()
	_clear_chapter()
	_begin_run()

func _advance_chapter(delta: float) -> void:
	if chapter_suspended:
		return
	if chapter_view == ChapterView.FINALE:
		if boss_finale.tick(delta):
			_play_chapter_cue(FINALE_AUDIO, -2.0)
		if boss_finale.age >= BossFinale.END:
			_finish_boss_finale()
		return
	if chapter_view == ChapterView.TOWN:
		_advance_town_cutscene(delta)
		return
	if chapter_dialogue.visible:
		chapter_dialogue.tick(delta)
		match chapter_dialogue.shot:
			ChapterDialogue.Shot.TOWN_REVEAL:
				chapter_transition.clasp_push = smoothstep(0.0, ChapterDialogue.REFLECTION_START - 0.03, chapter_dialogue.age)
				chapter_transition.queue_redraw()
			ChapterDialogue.Shot.FOREST_HANDOFF:
				_advance_forest_handoff(chapter_dialogue.age)
		return
	chapter_transition.seek(chapter_transition.elapsed + delta)
	var time := chapter_transition.elapsed
	chapter_transition.modulate.a = smoothstep(ChapterTransition.FOLD_END, 0.56, time)
	chapter_skip.modulate.a = smoothstep(0.56, 0.82, time)
	var paper := smoothstep(0.0, 0.38, time)
	cover.modulate.a = 1.0 - paper
	cover_copy.pivot_offset = STAGE_SIZE * 0.5
	cover_copy.scale = Vector2(1.0 - paper * 0.035, 1.0 - paper * 0.24)
	arena.scenery_fold = smoothstep(0.0, ChapterTransition.FOLD_END, time)
	arena.lamp_light = lerpf(1.0, 0.08, smoothstep(0.08, ChapterTransition.CLOSE_END, time))
	_set_chapter_hud_visibility(1.0 - arena.scenery_fold)
	if time >= ChapterTransition.REVEAL_START:
		arena.hide()
	else:
		arena.transform = chapter_transition.chest_transform()
		arena.queue_redraw()
		queue_redraw()
	if time >= ChapterTransition.END:
		chapter_audio.stop()
		chapter_dialogue.begin()

func _advance_town_cutscene(delta: float) -> void:
	var cues := town_cutscene.tick(delta)
	if cues & TownCutscene.Cue.CLAPPER:
		_play_chapter_cue(TOWN_CLAPPER_AUDIO, -9.0)
	elif cues & TownCutscene.Cue.CHEST:
		_play_chapter_cue(TOWN_CHEST_AUDIO, -13.0)
	var time := town_cutscene.age
	match town_cutscene.shot:
		TownCutscene.Shot.ARRIVAL:
			var reveal := smoothstep(0.0, 0.28, time)
			cover.modulate.a = 1.0 - reveal
			_set_chapter_hud_visibility(1.0 - reveal)
		TownCutscene.Shot.HANDOFF:
			if time >= TownCutscene.STREET_CUT and rehearsal == null:
				_prepare_rehearsal(true)
				_update_hud()
				wave_heading.hide()
			if time >= TownCutscene.HANDOFF_END:
				_finish_chapter()
			else:
				_set_chapter_hud_visibility(smoothstep(TownCutscene.STREET_REST - 0.04, TownCutscene.HANDOFF_END, time))
		_:
			cover.modulate.a = 0.0
			_set_chapter_hud_visibility(0.0)

func _advance_forest_handoff(time: float) -> void:
	if time < ChapterDialogue.FOREST_CUT:
		return
	if model.escort == null:
		_prepare_escort(false, true)
		chapter_transition.forest_ready = true
		arena.show()
		_update_hud()
		wave_heading.hide()
		chapter_transition.queue_redraw()
		arena.queue_redraw()
		queue_redraw()
	var reveal := smoothstep(ChapterDialogue.FOREST_WIPE_END, ChapterDialogue.HANDOFF_TIME, time)
	chapter_skip.modulate.a = 1.0 - reveal
	_set_chapter_hud_visibility(reveal)
	if time >= ChapterDialogue.HANDOFF_TIME:
		_finish_chapter()

func _set_exit_confirmation(value: bool) -> void:
	confirming_exit = value
	_redraw_cover()

func _select_upgrade(index: int) -> void:
	if _branch_picker >= 0:
		return
	if endless != null and endless.state == Model.State.CHOOSE and endless.needs_branch(index):
		_branch_picker = index
		_redraw_cover()
		return
	if not model.choose(index):
		return
	_resume_after_upgrade()

func _select_endless_branch(branch: int) -> void:
	if endless == null or not endless.choose_branch(_branch_picker, branch):
		return
	_branch_picker = -1
	_resume_after_upgrade()

func _back_from_branch() -> void:
	_branch_picker = -1
	_redraw_cover()

func _resume_after_upgrade() -> void:
	if endless == null:
		feedback = ""
		arena.clear_effects()
		model.events.clear()
	_arena_state_changed()
	_reset_clock()
	if _live():
		_drum_resume()

func _equip(index: int) -> void:
	if not _live() or (boss != null and not boss.can_move()):
		return
	if endless != null and endless.unlocked[index] == 0:
		return
	if model.equipped != index:
		arena.attack_pose = null
	model.equipped = index
	_update_hud()

func _lose_focus() -> void:
	_soundtrack_unfocused = true
	if _startup_intro.visible:
		_startup_clapper.stream_paused = true
	_sync_soundtrack()
	_end_rebind()
	if chapter_view != ChapterView.NONE:
		chapter_suspended = true
		if chapter_audio.playing:
			chapter_audio.stream_paused = true
	elif _live():
		_pause()
	elif arena.holds_escort_result():
		_pause_escort_contacts(true)

func _gain_focus() -> void:
	_soundtrack_unfocused = false
	if _startup_intro.visible:
		_startup_clapper.stream_paused = false
	if _startup_skip_key != KEY_NONE and not Input.is_physical_key_pressed(_startup_skip_key):
		_startup_skip_key = KEY_NONE
	if _startup_skip_mouse and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_startup_skip_mouse = false
	_sync_soundtrack()
	if chapter_view != ChapterView.NONE and chapter_suspended:
		chapter_suspended = false
		chapter_audio.stream_paused = false
	elif arena.holds_escort_result():
		_pause_escort_contacts(false)

func _pause_escort_contacts(value: bool) -> void:
	escort_hurt_audio.stream_paused = value
	escort_block_audio.stream_paused = value

func _pause() -> void:
	if _awaiting_boss_challenge() or model.state not in [Model.State.PREPARE, Model.State.FIGHT]:
		return
	paused = not paused
	_sync_soundtrack()
	if boss != null:
		instrument_audio.set_paused(paused)
		for voice in [boss_snap, boss_wipe, lamp_audio, boss_drum, boss_clapper, boss_land,
				boss_step, boss_sweep, boss_paper, boss_mask_land, boss_open_audio, boss_guard_audio]:
			voice.stream_paused = paused
	elif model.escort != null:
		_stop_audio(false, true)
		_pause_escort_contacts(paused)
	elif rehearsal == null:
		_stop_audio()
	else:
		rehearsal_audio.set_paused(paused)
	_reset_clock()
	if not paused:
		_drum_resume()
	_redraw_cover()
	_update_hud()

func _toggle_settings() -> void:
	showing_settings = not showing_settings
	_settings_page = 0
	_capture_key = -1
	_redraw_cover(not showing_settings)

func _redraw_cover(focus_settings := false) -> void:
	settings_sound = null
	settings_display = null
	_chapter_cards.clear()
	_chapter_tags.clear()
	_chapter_scroll_material = null
	_chapter_selection = null
	_chapter_goal = null
	_key_buttons.clear()
	_key_status = null
	_fps_choice = null
	_starter_plaques.clear()
	_starter_outlines.clear()
	_starter_preview = null
	_starter_back = null
	_custom_ruler = null
	for child in cover_copy.get_children():
		cover_copy.remove_child(child)
		child.queue_free()
	var main_menu := model.state == Model.State.READY and not story_intro and not _choosing_starter
	title_backdrop.visible = main_menu and not _custom_selecting
	title_backdrop.track_pointer = main_menu and not showing_settings and not showing_chapters and not _custom_selecting
	var full_cover := main_menu or _choosing_starter
	cover_copy.position = Vector2.ZERO if full_cover else (SIZE - STAGE_SIZE) * 0.5
	cover_copy.size = SIZE if full_cover else STAGE_SIZE
	cover_shade.color = Color("#101a16") if main_menu else Color("#09110e46") if _awaiting_boss_challenge() else Color("#09110ed2")
	if boss_finale.visible:
		cover_shade.color = Color("#17070870")
	if showing_settings:
		cover.show()
		_settings_cover()
		return
	if showing_chapters:
		cover.show()
		_chapter_select_cover()
		return
	if _choosing_starter:
		cover.show()
		_endless_starter_cover()
		return
	if _custom_selecting:
		cover.show()
		_custom_song_cover()
		return
	if main_menu:
		cover.show()
		_title_cover(focus_settings)
		return
	if story_intro:
		cover.show()
		_story_intro_cover()
		return
	if _awaiting_boss_challenge():
		cover.show()
		if _boss_guide_page >= 0:
			_boss_guide_cover()
		else:
			_boss_challenge_cover()
		return
	match starting_view:
		Model.State.CHOOSE:
			cover.show()
			if _branch_picker >= 0:
				_endless_branch_cover()
			else:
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
	_label(cover_copy, "练习三种乐器，守住台心三盏灯。", Rect2(175, 260, 610, 62), 22, INK, true)
	var start := _menu_button(cover_copy, "开始练习", Rect2(381, 349, 198, 53), _start_tutorial)
	_focus_menu_button.call_deferred(start)

func _chapter_select_cover() -> void:
	var scroll := _rect(cover_copy, Rect2(Vector2.ZERO, SIZE), Color("#142822"))
	_chapter_scroll_material = ShaderMaterial.new()
	_chapter_scroll_material.shader = CHAPTER_SCROLL_SHADER
	_chapter_scroll_material.set_shader_parameter("panorama", CHAPTER_SCROLL)
	_chapter_scroll_material.set_shader_parameter("panorama_without_banners", CHAPTER_SCROLL_WITHOUT_BANNERS)
	_chapter_scroll_material.set_shader_parameter("canvas_size", SIZE)
	_chapter_scroll_material.set_shader_parameter("scroll_rect", Vector4(CHAPTER_SCROLL_RECT.position.x,
		CHAPTER_SCROLL_RECT.position.y, CHAPTER_SCROLL_RECT.size.x, CHAPTER_SCROLL_RECT.size.y))
	scroll.material = _chapter_scroll_material
	var title := TextureRect.new()
	title.name = "ScrollHeading"
	title.accessibility_name = "剧情选关"
	title.texture = _atlas_piece(CHAPTER_SCROLL_HEADING, CHAPTER_SCROLL_HEADING_CROP)
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.position = Vector2(484, 12)
	title.size = Vector2(282, 79)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_copy.add_child(title)
	_rect(cover_copy, Rect2(352, 54, 110, 1), Color("#b4896185"))
	_rect(cover_copy, Rect2(788, 54, 110, 1), Color("#b4896185"))
	for index in range(CHAPTER_TITLES.size()):
		var left: float = CHAPTER_SCROLL_EDGES[index]
		var width: float = CHAPTER_SCROLL_EDGES[index + 1] - left
		var area := Rect2(left, CHAPTER_SCROLL_HITS_Y, width, 426)
		var card := _button(cover_copy, "", area, _pick_chapter.bind(index))
		card.name = "ChapterCard%d" % (index + 1)
		card.focus_mode = Control.FOCUS_ALL
		card.tooltip_text = CHAPTER_TITLES[index]
		card.focus_entered.connect(_pick_chapter.bind(index))
		card.mouse_entered.connect(_shade_chapter_tag.bind(index))
		card.mouse_exited.connect(_shade_chapter_tag.bind(index))
		var inscription: Dictionary = CHAPTER_INSCRIPTIONS[index]
		var tag := _chapter_lettering(card, CHAPTER_TITLES[index].get_slice(" · ", 1), inscription)
		if _chapter_cleared.has(index + 1):
			var stamp_at: Vector2 = inscription.cleared
			var cleared := _chapter_seal(card, "已通关", Rect2(stamp_at - card.position, Vector2(67, 27)), 16)
			cleared.name = "ClearedSeal"
			cleared.rotation = -0.10
		_chapter_cards.append(card)
		_chapter_tags.append(tag)
	_chapter_selection = _chapter_seal(cover_copy, "选", Rect2(0, 0, 31, 31), 22)
	_chapter_selection.name = "SelectedChapterSeal"
	_chapter_selection.rotation = 0.09
	_chapter_goal = _label(cover_copy, "", Rect2(235, 556, 780, 49), 25, INK, true, true)
	var back := _menu_button(cover_copy, "返回", Rect2(388, 649, 198, 52), _toggle_chapters)
	var start := _menu_button(cover_copy, "开始关卡", Rect2(620, 649, 242, 52), _start_selected_chapter)
	var navigation: Array[Control] = []
	navigation.append_array(_chapter_cards)
	navigation.append_array([start, back])
	_link_menu_focus(navigation)
	_pick_chapter(_chapter_pick)
	_focus_menu_button.call_deferred(_chapter_cards[_chapter_pick])

func _pick_chapter(index: int) -> void:
	_chapter_pick = index
	var inscription: Dictionary = CHAPTER_INSCRIPTIONS[index]
	var engraving: Rect2 = inscription.rect
	var scene_x: float = inscription.get("light_x", engraving.get_center().x)
	_chapter_selection.position = inscription.selected
	_chapter_scroll_material.set_shader_parameter("selected_x",
		(scene_x - CHAPTER_SCROLL_RECT.position.x) / CHAPTER_SCROLL_RECT.size.x)
	_chapter_goal.text = CHAPTER_GOALS[index]
	for current in range(_chapter_cards.size()):
		_shade_chapter_tag(current)

func _shade_chapter_tag(index: int) -> void:
	if index >= _chapter_tags.size():
		return
	var bright := index == _chapter_pick or _chapter_cards[index].is_hovered()
	_chapter_tags[index].modulate = Color.WHITE if bright else Color("#f1e7d5")

func _chapter_lettering(card: Button, caption: String, inscription: Dictionary) -> Panel:
	var area: Rect2 = inscription.rect
	var field := Panel.new()
	field.name = "ChapterTag"
	field.position = area.position - card.position
	field.size = area.size
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	card.add_child(field)
	var step: float = inscription.step
	if step == 0.0:
		_chapter_ink(field, caption, Rect2(Vector2.ZERO, area.size), inscription)
	else:
		var glyphs := caption.split("")
		var row_height: float = inscription.size + 10.0
		var first_row := (area.size.y - row_height - step * (glyphs.size() - 1)) * 0.5
		for row in range(glyphs.size()):
			var line := Rect2(0, first_row + step * row, area.size.x, row_height)
			_chapter_ink(field, glyphs[row], line, inscription)
	return field

func _chapter_ink(parent: Control, caption: String, area: Rect2, inscription: Dictionary) -> void:
	var lettering := _label(parent, caption, area, int(inscription.size), inscription.ink, true, true)
	lettering.add_theme_color_override("font_shadow_color", inscription.shade)
	lettering.add_theme_constant_override("shadow_offset_x", 0)
	lettering.add_theme_constant_override("shadow_offset_y", 1)

func _chapter_seal(parent: Control, caption: String, area: Rect2, height: int) -> Panel:
	var seal := Panel.new()
	seal.position = area.position
	seal.size = area.size
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.add_theme_stylebox_override("panel", _flat_box(Color("#8a3225"), Color("#ecb278"), 1))
	parent.add_child(seal)
	_label(seal, caption, Rect2(Vector2.ZERO, area.size), height, PAPER, true, true)
	return seal

func _flat_box(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(4)
	return box

func _tooltip_theme() -> Theme:
	var skin := Theme.new()
	var panel := _flat_box(Color("#1c3128"), COPPER.darkened(0.14), 1)
	panel.set_content_margin(SIDE_LEFT, 12)
	panel.set_content_margin(SIDE_RIGHT, 12)
	panel.set_content_margin(SIDE_TOP, 6)
	panel.set_content_margin(SIDE_BOTTOM, 6)
	skin.set_stylebox(&"panel", &"TooltipPanel", panel)
	skin.set_font(&"font", &"TooltipLabel", font_title)
	skin.set_font_size(&"font_size", &"TooltipLabel", 20)
	skin.set_color(&"font_color", &"TooltipLabel", PAPER)
	return skin

func _build_chapter_overlay() -> void:
	chapter_dialogue.body_font = font_main
	chapter_dialogue.hide()
	chapter_transition.add_child(chapter_dialogue)
	var skip_hint := Control.new()
	skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chapter_transition.add_child(skip_hint)
	chapter_skip = _label(skip_hint, "Esc  跳过", Rect2(36, 24, 112, 34), 19, PAPER)
	chapter_skip.add_theme_color_override("font_shadow_color", Color("#101612"))
	chapter_skip.add_theme_constant_override("shadow_offset_y", 2)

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
	_style_menu_button(node)
	return node

func _style_menu_button(node: Button) -> void:
	node.focus_mode = Control.FOCUS_ALL
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_font_override("font", font_title)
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
	_focus_follows_pointer(node)
	update_highlight.call()
	var focus := StyleBoxFlat.new()
	focus.set_corner_radius_all(6)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = COPPER
	node.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, PAPER)

func _focus_follows_pointer(node: Button) -> void:
	node.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask == 0 \
				and node.is_hovered() and not node.disabled and not node.has_focus():
			node.grab_focus())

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
	var start := _menu_button(cover_copy, "剧情模式", Rect2(81, 390, 246, 48), _toggle_chapters)
	_title_story_button = start
	var trial := _menu_button(cover_copy, "无尽模式", Rect2(81, 445, 246, 48), _open_endless_picker)
	var custom := _menu_button(cover_copy, "自定义模式", Rect2(81, 500, 246, 48), _open_custom_setup)
	var settings := _menu_button(cover_copy, "设置", Rect2(81, 555, 246, 48), _toggle_settings)
	_link_menu_focus([start, trial, custom, settings])
	_focus_menu_button.call_deferred(settings if focus_settings else start)

func _custom_song_cover() -> void:
	var backdrop := EndlessStarterArt.new()
	backdrop.size = SIZE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_copy.add_child(backdrop)
	_label(cover_copy, "自定义模式", Rect2(116, 129, 248, 66), 39, PAPER, false, true)
	_label(cover_copy, "跟着自己的音乐打无尽", Rect2(118, 199, 240, 32), 17, DIM)
	var choose := _menu_button(cover_copy, "选择音乐", Rect2(116, 251, 240, 53), _browse_song)
	_custom_preview = _menu_button(cover_copy, "停止试听" if custom_music.playing else "试听",
		Rect2(116, 319, 240, 53), _preview_song)
	_label(cover_copy, "MP3 / WAV / OGG", Rect2(118, 388, 238, 31), 17, DIM)

	var has_track := _custom_selection != null
	var title := _custom_selection.title if has_track else "尚未选曲"
	var track_label := _label(cover_copy, "", Rect2(426, 136, 718, 66), 43, PAPER, false, true)
	track_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	track_label.text = title
	_rect(cover_copy, Rect2(426, 210, 718, 1), Color("#ab83555f"))
	_label(cover_copy, _custom_status, Rect2(426, 225, 718, 34), 19, DIM)
	_custom_ruler = Control.new()
	_custom_ruler.position = Vector2(426, 280)
	_custom_ruler.size = Vector2(719, 126)
	_custom_ruler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_copy.add_child(_custom_ruler)
	_custom_ruler.draw.connect(_draw_custom_preview_ruler.bind(_custom_ruler))
	_label(cover_copy, "拍点预览", Rect2(449, 296, 188, 34), 21, PAPER, false, true)

	_label(cover_copy, "每分钟拍数", Rect2(426, 440, 206, 29), 18, DIM)
	_label(cover_copy, "首拍位置（毫秒）", Rect2(657, 440, 207, 29), 18, DIM)
	_custom_bpm = _custom_number(Rect2(426, 478, 206, 49), CustomSong.MIN_BPM, CustomSong.MAX_BPM,
		0.1, _custom_selection.bpm if has_track else 112.0)
	_custom_offset = _custom_number(Rect2(657, 478, 207, 49), -5000.0, 5000.0, 1.0,
		_custom_selection.offset * 1000.0 if has_track else 0.0)
	var apply := _menu_button(cover_copy, "应用手动节拍", Rect2(891, 478, 253, 49), _apply_custom_beat)
	var confirm := _menu_button(cover_copy, "开始选乐器", Rect2(859, 635, 285, 49), _confirm_custom_song)
	confirm.add_theme_font_size_override("font_size", 25)
	var back := _menu_button(cover_copy, "返回主菜单", Rect2(116, 635, 190, 49), _return_menu)
	var busy := _custom_analysis != null
	choose.disabled = busy
	_custom_preview.disabled = busy or not has_track
	_custom_bpm.editable = has_track and not busy
	_custom_offset.editable = _custom_bpm.editable
	apply.disabled = not _custom_bpm.editable
	confirm.disabled = busy or not _custom_ready
	var actions: Array[Control] = []
	if not busy:
		actions.append(choose)
		if has_track:
			actions.append_array([_custom_preview, _custom_bpm.get_line_edit(), _custom_offset.get_line_edit(), apply])
		if _custom_ready:
			actions.append(confirm)
	actions.append(back)
	_link_menu_focus(actions)
	_focus_menu_button.call_deferred(back if busy else confirm if _custom_ready else choose)

func _custom_number(area: Rect2, low: float, high: float, step: float, value: float) -> SpinBox:
	var field := SpinBox.new()
	field.position = area.position
	field.size = area.size
	field.min_value = low
	field.max_value = high
	field.step = step
	field.value = value
	var edit := field.get_line_edit()
	edit.add_theme_font_override("font", font_main)
	edit.add_theme_font_size_override("font_size", 22)
	edit.add_theme_color_override("font_color", PAPER)
	edit.add_theme_color_override("font_uneditable_color", Color("#a69c86"))
	edit.add_theme_color_override("caret_color", GOLD)
	var paper := _paper_skin(_jade_paper, Color("#dbcfba"))
	paper.content_margin_left = 15.0
	paper.content_margin_right = 12.0
	edit.add_theme_stylebox_override("normal", paper)
	var dim := paper.duplicate() as StyleBoxTexture
	dim.modulate_color = Color("#968c7d")
	edit.add_theme_stylebox_override("read_only", dim)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = COPPER
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(5)
	edit.add_theme_stylebox_override("focus", focus)
	var steppers := StyleBoxFlat.new()
	steppers.bg_color = Color("#253027")
	for direction in ["up", "down"]:
		field.add_theme_stylebox_override(direction + "_background", steppers)
		field.add_theme_color_override(direction + "_icon_modulate", GOLD)
		field.add_theme_color_override(direction + "_hover_icon_modulate", PAPER)
		field.add_theme_color_override(direction + "_disabled_icon_modulate", Color("#746653"))
	cover_copy.add_child(field)
	return field

func _draw_custom_preview_ruler(canvas: Control) -> void:
	EndlessStarterArt.paint_preview_surface(canvas, Rect2(Vector2.ZERO, canvas.size))
	var phase := 0.5
	var lit := false
	var window := Model.WINDOW / Model.BEAT
	if _custom_ready:
		window = Model.WINDOW * _custom_selection.bpm / 60.0
	if _custom_ready and custom_music.playing and not custom_music.stream_paused:
		var time := custom_music.audible_time()
		phase = _custom_selection.ruler(time)
		lit = absf(time - _custom_selection.beat_at(_custom_selection.nearest_beat(time))) <= Model.WINDOW
	_draw_beat_track(canvas, Vector2(27, 75), 664.0, window, phase, lit)

func _link_menu_focus(actions: Array[Control]) -> void:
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
	if boss != null:
		_boss_result_cover()
		return
	if endless != null:
		_endless_result_cover()
		return
	var won := model.state == Model.State.WON
	var story := mode == Mode.STORY
	var second := model.escort != null
	var accent := VERMILION if won else Color("#6c402d")
	_paper_sheet(cover_copy, Rect2(134, 85, 692, 378))
	_fold_corner(cover_copy, Vector2(822, 89), 23.0, FOLD)
	var title := ("护送成功" if won else "旅人遇险") if second else ("守台成功" if won else "灯火全灭")
	_label(cover_copy, title, Rect2(155, 107, 650, 79), 46, INK, true, true)
	if not won and second and model.escort.checkpoint:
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
	if story and won:
		var next_action := _start_town_cutscene if second else _next_chapter
		var next := _menu_button(cover_copy, "下一关", Rect2(390, 350, 180, 51), next_action)
		_menu_button(cover_copy, retry_text, Rect2(205, 350, 170, 51), _retry_result)
		_menu_button(cover_copy, "返回主菜单", Rect2(585, 350, 170, 51), _return_menu)
		_focus_menu_button.call_deferred(next)
		return
	var retry := _menu_button(cover_copy, retry_text, Rect2(279, 359, 192, 51), _retry_result)
	_menu_button(cover_copy, "返回主菜单", Rect2(489, 359, 192, 51), _return_menu)
	_focus_menu_button.call_deferred(retry)

func _endless_result_cover() -> void:
	cover_copy.position = Vector2.ZERO
	cover_copy.size = SIZE
	cover_shade.color = Color("#14211929")
	var folio := Control.new()
	folio.position = Vector2(65, 151)
	folio.size = Vector2(448, 482)
	folio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_copy.add_child(folio)
	folio.draw.connect(_draw_endless_folds.bind(folio))
	var leaf := _paper_sheet(folio, Rect2(9, 0, 406, 468))
	_label(leaf, "气力耗尽", Rect2(34, 30, 338, 64), 48, INK, false, true)
	_rect(leaf, Rect2(35, 109, 337, 1), Color("#9751398c"))

	var survived := _elapsed(floori(endless.survival * 10.0), true)
	_label(leaf, "存活", Rect2(35, 130, 188, 30), 22, INK, false, true)
	_label(leaf, survived, Rect2(35, 163, 196, 62), 44, VERMILION, false, true)
	_rect(leaf, Rect2(238, 135, 1, 78), Color("#97513966"))
	_label(leaf, "击退", Rect2(261, 130, 106, 30), 22, INK, false, true)
	_label(leaf, str(endless.clears), Rect2(261, 163, 106, 62), 44, VERMILION, false, true)

	_rect(leaf, Rect2(34, 253, 339, 92), Color("#663e231a"))
	_rect(leaf, Rect2(34, 253, 339, 1), Color("#97513970"))
	_rect(leaf, Rect2(34, 344, 339, 1), Color("#97513970"))
	if endless.custom_song == null:
		var seal := _paper_sheet(leaf, Rect2(47, 267, 63, 63))
		seal.add_theme_stylebox_override("panel", _paper_skin(_seal_paper, Color("#e5c9b0")))
		_label(seal, "最佳", Rect2(1, 5, 61, 24), 19, PAPER, true, true)
		_label(seal, "纪录", Rect2(1, 31, 61, 24), 19, PAPER, true, true)
		_label(leaf, _elapsed(best_survival, true), Rect2(128, 266, 166, 34), 25, INK, false, true)
		_label(leaf, "击退 %d" % best_endless_clears, Rect2(128, 300, 220, 30), 19, INK)
	else:
		_label(leaf, "本局曲目", Rect2(49, 261, 300, 28), 18, VERMILION, false, true)
		var track := _label(leaf, "", Rect2(49, 295, 306, 31), 22, INK)
		track.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		track.text = endless.custom_song.title

	var at := folio.position + leaf.position + Vector2(35, 386)
	var replay := _menu_button(cover_copy, "再来一局", Rect2(at, Vector2(162, 49)), _retry_result)
	var back := _menu_button(cover_copy, "返回主菜单", Rect2(at + Vector2(176, 0), Vector2(162, 49)), _return_menu)
	_link_menu_focus([replay, back])
	_focus_menu_button.call_deferred(replay)

func _draw_endless_folds(folio: Control) -> void:
	var outline := PackedVector2Array([Vector2(6, 6), Vector2(411, 8), Vector2(444, 29),
		Vector2(444, 449), Vector2(412, 476), Vector2(6, 472)])
	var shadow := PackedVector2Array()
	for corner in outline:
		shadow.append(corner + Vector2(6, 8))
	folio.draw_colored_polygon(shadow, Color("#221a133f"))
	folio.draw_colored_polygon(outline, Color("#906747"))
	var fold := PackedVector2Array([Vector2(402, 4), Vector2(441, 27), Vector2(439, 447), Vector2(400, 472)])
	var print_size := OPERA_UI.get_size()
	var paper_uv := PackedVector2Array([PLAYBILL_ART.position / print_size,
		Vector2(PLAYBILL_ART.end.x, PLAYBILL_ART.position.y) / print_size, PLAYBILL_ART.end / print_size,
		Vector2(PLAYBILL_ART.position.x, PLAYBILL_ART.end.y) / print_size])
	folio.draw_polygon(fold, PackedColorArray([Color("#94724f"), Color("#ccb489"),
		Color("#b1956d"), Color("#8b6949")]), paper_uv, OPERA_UI)
	folio.draw_polyline(PackedVector2Array([Vector2(421, 16), Vector2(421, 460), Vector2(411, 469)]),
		Color("#edcfa371"), 1.2, true)

func _boss_challenge_cover() -> void:
	_paper_sheet(cover_copy, Rect2(-55, 53, 320, 348))
	_fold_corner(cover_copy, Vector2(261, 57), 23.0, FOLD)
	_label(cover_copy, "演奏完成", Rect2(-45, 95, 300, 70), 46, INK, true, true)
	_rect(cover_copy, Rect2(-31, 182, 272, 1), Color("#97513971"))
	_label(cover_copy, "是否挑战空面伶？", Rect2(-45, 192, 300, 39), 21, INK, true)
	var challenge := _menu_button(cover_copy, "挑战空面伶", Rect2(9, 242, 192, 51), _accept_boss_challenge)
	var replay := _menu_button(cover_copy, "重玩第三关", Rect2(-42, 309, 140, 51), _start_rehearsal)
	var back := _menu_button(cover_copy, "返回主菜单", Rect2(112, 309, 140, 51), _return_menu)
	_link_menu_focus([challenge, replay, back])
	_focus_menu_button.call_deferred(challenge)

func _boss_guide_cover() -> void:
	var page := _boss_guide_page
	var sheet := _paper_sheet(cover_copy, Rect2(25, 8, 910, 544))
	sheet.draw.connect(BossGuide.draw_binding.bind(sheet))
	_label(cover_copy, BossGuide.TITLES[page], Rect2(155, 29, 650, 62), 42, INK, true, true)
	_label(cover_copy, "%d / %d" % [page + 1, BossGuide.TITLES.size()], Rect2(790, 43, 105, 25),
		20, Color("#74533c"), true)
	var board := BossGuide.new()
	board.page = page
	board.caption_font = font_main
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.position = Vector2(62, 102)
	board.size = Vector2(836, 312)
	cover_copy.add_child(board)
	var last := page == BossGuide.TITLES.size() - 1
	var instruction: String = BossGuide.INSTRUCTIONS[page]
	if last:
		instruction = instruction % preferences.key_label(4)
	_label(cover_copy, instruction, Rect2(62, 426, 836, 51), 25, INK, true)
	var skip := _menu_button(cover_copy, "跳过教学", Rect2(62, 486, 160, 47), _finish_boss_guide)
	var actions: Array[Control] = [skip]
	if page > 0:
		var previous := _menu_button(cover_copy, "上一页", Rect2(551, 486, 148, 47),
			_show_boss_guide_page.bind(page - 1))
		actions.append(previous)
	var next_action := _finish_boss_guide if last else _show_boss_guide_page.bind(page + 1)
	var next := _menu_button(cover_copy, "开始挑战" if last else "下一页", Rect2(718, 486, 180, 47), next_action)
	actions.append(next)
	_link_menu_focus(actions)
	_focus_menu_button.call_deferred(next)

func _boss_result_cover() -> void:
	var won := model.state == Model.State.WON
	_paper_sheet(cover_copy, Rect2(134, 85, 692, 378))
	_fold_corner(cover_copy, Vector2(822, 89), 23.0, FOLD)
	var title := "终场谢幕" if won else "气力耗尽"
	_label(cover_copy, title, Rect2(155, 129, 650, 70), 49, INK, true, true)
	_rect(cover_copy, Rect2(197, 216, 566, 1), Color("#97513971"))
	var count := CurtainBoss.MAX_HEALTH - boss.health_remaining()
	_label(cover_copy, "击中破绽  %d / 5" % count, Rect2(155, 230, 650, 47), 22, INK, true)
	var replay := _menu_button(cover_copy, "重玩本关" if won else "重试本关", Rect2(279, 315, 192, 51), _retry_result)
	var back := _menu_button(cover_copy, "返回选关", Rect2(489, 315, 192, 51), _return_chapters)
	_link_menu_focus([replay, back])
	_focus_menu_button.call_deferred(replay)

func _fold_corner(parent: Control, top_right: Vector2, width: float, tint: Color) -> void:
	var fold := Polygon2D.new()
	fold.polygon = PackedVector2Array([top_right, top_right + Vector2(-width, 0), top_right + Vector2(0, width)])
	fold.color = tint
	parent.add_child(fold)

func _paper_choice(area: Rect2, action: Callable) -> Button:
	var card := _button(cover_copy, "", area, action)
	card.add_theme_stylebox_override("normal", _paper_skin(_playbill_paper, PLAYBILL_TONE))
	card.add_theme_stylebox_override("hover", _paper_skin(_playbill_paper, Color(1.07, 1.05, 1.01)))
	card.add_theme_stylebox_override("pressed", _paper_skin(_playbill_paper, Color(0.87, 0.83, 0.80)))
	return card

func _focus_endless_choices(choices: Array[Control], initial: int) -> void:
	var rim := StyleBoxFlat.new()
	rim.draw_center = false
	rim.set_border_width_all(3)
	rim.set_corner_radius_all(3)
	rim.border_color = Color("#c45338")
	_link_menu_focus(choices)
	for index in range(choices.size()):
		var card := choices[index]
		card.focus_mode = Control.FOCUS_ALL
		card.add_theme_stylebox_override("focus", rim)
		card.focus_neighbor_left = choices[posmod(index - 1, choices.size())].get_path()
		card.focus_neighbor_right = choices[(index + 1) % choices.size()].get_path()
	_focus_menu_button.call_deferred(choices[initial])

func _endless_starter_cover() -> void:
	_starter_preview = EndlessStarterArt.new()
	_starter_preview.size = SIZE
	_starter_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_copy.add_child(_starter_preview)
	_label(cover_copy, "选一件乐器", Rect2(116, 129, 248, 66), 39, PAPER, false, true)
	_label(cover_copy, "其余乐器可在本局解锁", Rect2(118, 200, 244, 24), 16, DIM)
	_starter_title = _label(cover_copy, "", Rect2(869, 139, 255, 63), 53, PAPER, false, true)
	_starter_role = _label(cover_copy, "", Rect2(872, 232, 251, 40), 21, PAPER)
	_starter_cooldown = _label(cover_copy, "", Rect2(872, 290, 251, 32), 17, DIM)
	_starter_branches = _label(cover_copy, "", Rect2(872, 365, 251, 36), 21, GOLD, false, true)
	var options: Array[Control] = []
	var rim := StyleBoxFlat.new()
	rim.draw_center = false
	rim.border_color = GOLD
	rim.set_border_width_all(2)
	rim.set_corner_radius_all(6)
	for index in range(3):
		var data := model.instrument(index)
		var card := _menu_button(cover_copy, "", Rect2(116, 249 + index * 98, 240, 76), _select_starter.bind(index))
		card.name = "EndlessStarter%d" % index
		card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var key := _label(card, preferences.key_label(index + 5), Rect2(14, 18, 37, 40), 16, DIM, true)
		key.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_glyph(card, index, Vector2(51, 15))
		_label(card, data.title, Rect2(115, 7, 106, 62), 30, PAPER, false, true)
		var outline := Panel.new()
		outline.size = card.size
		outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outline.add_theme_stylebox_override("panel", rim)
		card.add_child(outline)
		_starter_outlines.append(outline)
		_starter_plaques.append(card)
		card.focus_entered.connect(_select_starter.bind(index))
		options.append(card)
	var start := _menu_button(cover_copy, "开始无尽", Rect2(859, 635, 285, 49), _confirm_starter)
	start.add_theme_font_size_override("font_size", 25)
	var back_text := "返回选曲" if _pending_song != null else "返回主菜单"
	_starter_back = _menu_button(cover_copy, back_text, Rect2(116, 635, 190, 49), _leave_endless_picker)
	options.append_array([start, _starter_back])
	_link_menu_focus(options)
	_refresh_starter(false)
	_focus_menu_button.call_deferred(_starter_plaques[_starter_index])

func _select_starter(index: int) -> void:
	if _starter_preview == null or index == _starter_index:
		return
	_starter_index = index
	_refresh_starter(true)

func _refresh_starter(animate: bool) -> void:
	var data := model.instrument(_starter_index)
	_starter_title.text = data.title
	_starter_role.text = EndlessRun.INSTRUMENT_HINTS[_starter_index]
	_starter_cooldown.text = "基础冷却  %.2f 秒" % data.cooldown
	_starter_branches.text = "  ·  ".join(EndlessRun.BRANCH_NAMES[_starter_index])
	_starter_preview.show_instrument(_starter_index, data, animate)
	for index in range(_starter_outlines.size()):
		_starter_outlines[index].visible = index == _starter_index

func _confirm_starter() -> void:
	_new_round(_starter_index)

func _leave_endless_picker() -> void:
	if _pending_song != null:
		_open_custom_setup()
	else:
		_return_menu()

func _starter_navigation(event: InputEventKey) -> bool:
	if not event.pressed:
		return false
	var key := event.physical_keycode
	if key in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		if not event.echo:
			if key == KEY_ESCAPE or (_starter_back != null and _starter_back.has_focus()):
				_leave_endless_picker()
			else:
				_confirm_starter()
		return true
	var choice := preferences.keys.find(key) - 5
	if key in [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]:
		choice = posmod(_starter_index + (-1 if key in [KEY_LEFT, KEY_UP] else 1), 3)
	if choice not in [0, 1, 2]:
		return false
	if not event.echo and choice < _starter_plaques.size():
		_starter_plaques[choice].grab_focus()
		_select_starter(choice)
	return true

func _endless_branch_cover() -> void:
	var index := _branch_picker
	var data := model.instrument(index)
	_label(cover_copy, "选择流派", Rect2(10, 39, 940, 64), 44, PAPER, true, true)
	_label(cover_copy, "这件乐器本局可选一条路线。", Rect2(10, 106, 940, 30), 18, DIM, true)
	var options: Array[Control] = []
	for branch in range(2):
		var card := _endless_card(Rect2(99 + branch * 402, 144, 360, 342),
			_select_endless_branch.bind(branch), EndlessUpgradeArt.Layout.BRANCH, index, branch)
		card.name = "EndlessBranch%d" % branch
		_label(card, data.title, Rect2(19, 91, 74, 29), 21, PAPER, true, true)
		_label(card, EndlessRun.BRANCH_NAMES[index][branch], Rect2(119, 40, 130, 58), 40, PAPER, false, true)
		for rank in range(2):
			var y := 145 + rank * 103
			_label(card, ["入门", "二阶"][rank], Rect2(20, y, 50, 87), 19, VERMILION, true, true)
			var detail := _label(card, "", Rect2(86, y, 249, 87), 20, INK)
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detail.text = EndlessRun.BRANCH_DESCRIPTIONS[index][branch][rank]
		options.append(card)
	options.append(_menu_button(cover_copy, "返回强化", Rect2(384, 502, 192, 46), _back_from_branch))
	_focus_endless_choices(options, 0)

func _endless_card(area: Rect2, action: Callable, layout: EndlessUpgradeArt.Layout, instrument: int, branch := 0) -> Button:
	var card := _paper_choice(area, action)
	var art := EndlessUpgradeArt.new()
	art.layout = layout
	art.instrument = instrument
	art.branch = branch
	art.paper = _playbill_paper
	art.size = area.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(art)
	_focus_follows_pointer(card)
	return card

func _endless_upgrade_cover() -> void:
	_label(cover_copy, "挑一张强化", Rect2(10, 39, 940, 72), 48, PAPER, true, true)
	var options: Array[Control] = []
	for index in range(3):
		var layout := EndlessUpgradeArt.Layout.UNLOCK
		if endless.unlocked[index] != 0:
			match endless.ranks[index]:
				0: layout = EndlessUpgradeArt.Layout.ROUTES
				1: layout = EndlessUpgradeArt.Layout.RANK
				2: layout = EndlessUpgradeArt.Layout.GENERAL
		var general := layout == EndlessUpgradeArt.Layout.GENERAL
		var card := _endless_card(Rect2(26 + index * 312, 146, 284, 330),
			_select_upgrade.bind(index), layout, 3 if general else index, endless.branches[index])
		card.name = "EndlessUpgrade%d" % index
		var heading: String = model.instrument(index).title if layout == EndlessUpgradeArt.Layout.UNLOCK \
			else endless.upgrade_header(index)
		_label(card, heading, Rect2(22, 79, 240, 29), 24, PAPER, true, true)
		_label(card, preferences.key_label(index + 5), Rect2(15, 16, 72, 29), 18, GOLD, true)
		var featured := "解锁乐器" if layout == EndlessUpgradeArt.Layout.UNLOCK else endless.upgrade_title(index)
		_label(card, featured, Rect2(12, 125, 260, 47), 34, INK, true, true)
		if layout == EndlessUpgradeArt.Layout.ROUTES:
			for route in range(2):
				_label(card, EndlessRun.BRANCH_NAMES[index][route],
					Rect2(19 + route * 128.5, 251, 117.5, 44), 25, INK, true, true)
		else:
			var detail_area := Rect2(24, 229, 236, 83) if layout == EndlessUpgradeArt.Layout.RANK else Rect2(24, 196, 236, 110)
			var detail := _label(card, "", detail_area, 20, INK, true)
			detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			detail.text = endless.upgrade_detail(index)
		options.append(card)
	_focus_endless_choices(options, model.equipped)

func _upgrade_cover() -> void:
	if endless != null:
		_endless_upgrade_cover()
		return
	_label(cover_copy, "挑一张强化", Rect2(10, 78, 940, 74), 48, PAPER, true, true)
	_label(cover_copy, "选定后四拍开战。", Rect2(10, 160, 940, 34), 16, DIM, true)
	for index in range(3):
		var data := model.instrument(index)
		var rank := model.levels[index]
		var tint: Color = VERMILION if rank == 2 else data.tint.darkened(0.68)
		var card := _paper_choice(Rect2(60 + index * 292, 217, 256, 244), _select_upgrade.bind(index))
		var featured: String = data.upgrade_titles[rank] if rank < 2 else "护灯"
		var explain: String = data.upgrade_descriptions[rank] if rank < 2 else "补一盏灯。满灯时抵挡下一次熄灯。"
		var header: String = "%s · %d阶" % [data.title, rank + 1] if rank < 2 else "%s已满阶" % data.title
		_fold_corner(card, Vector2(252, 4), 20.0, FOLD)
		_label(card, preferences.key_label(index + 5), Rect2(10, 16, 66, 27), 17, VERMILION, true, true)
		_glyph(card, index, Vector2(105, 24))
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
	_paper_sheet(body, Rect2(95, 25, 770, 510))
	_fold_corner(body, Vector2(861, 29), 26.0, FOLD)
	_label(body, "设置", Rect2(141, 43, 242, 57), 40, INK, false, true)
	var controls: Array[Control] = []
	for index in range(3):
		var tab := _menu_button(body, ["音频", "显示", "操作"][index], Rect2(143 + 226 * index, 111, 222, 44), _show_settings_page.bind(index))
		controls.append(tab)
		if index == _settings_page:
			_rect(body, Rect2(tab.position.x + 31, 160, 160, 3), VERMILION)
	_rect(body, Rect2(144, 168, 672, 1), Color("#97513971"))
	var first: Control
	match _settings_page:
		0:
			settings_sound = _menu_button(body, _sound_text(), Rect2(643, 187, 171, 42), _toggle_sound)
			first = settings_sound
			controls.append(settings_sound)
			_label(body, "游戏声音", Rect2(147, 186, 180, 43), 22, INK, false, true)
			for index in range(PlayerSettings.VOLUME_KEYS.size()):
				controls.append(_volume_slider(body, index, 237 + 49 * index))
		1:
			_label(body, "显示模式", Rect2(147, 194, 270, 44), 22, INK, false, true)
			settings_display = _menu_button(body, _display_text(), Rect2(643, 194, 171, 44), _toggle_fullscreen)
			first = settings_display
			_label(body, "帧率上限", Rect2(147, 261, 270, 44), 22, INK, false, true)
			_fps_choice = _frame_limit_picker(body)
			_label(body, "垂直同步", Rect2(147, 328, 270, 44), 22, INK, false, true)
			var vsync_button := _menu_button(body, _vsync_text(), Rect2(643, 328, 171, 44), _toggle_vsync)
			vsync_button.name = "Vsync"
			controls.append_array([settings_display, _fps_choice, vsync_button])
			_label(body, "要让帧率高于显示器刷新率，请关闭垂直同步。", Rect2(147, 393, 655, 31), 16, INK)
		2:
			controls.append_array(_key_controls(body))
			first = _key_buttons[0]
	_rect(body, Rect2(144, 446, 672, 1), Color("#97513971"))
	var restore := _menu_button(body, "恢复本页默认", Rect2(144, 464, 190, 43), _reset_settings_page)
	var back := _menu_button(body, "返回", Rect2(660, 464, 155, 43), _toggle_settings)
	controls.append_array([restore, back])
	_link_menu_focus(controls)
	_focus_menu_button.call_deferred(first)

func _show_settings_page(index: int) -> void:
	if _settings_page == index:
		return
	_capture_key = -1
	_settings_page = index
	_redraw_cover()

func _volume_slider(parent: Control, index: int, y: float) -> HSlider:
	var caption: String = ["总音量", "背景音乐", "音效", "节拍提示"][index]
	_label(parent, caption, Rect2(147, y, 187, 42), 22, INK, false, true)
	var value := _label(parent, "%d%%" % preferences.volumes[index], Rect2(743, y, 71, 42), 19, INK, true)
	var slider := HSlider.new()
	slider.name = ["MasterVolume", "MusicVolume", "EffectsVolume", "BeatVolume"][index]
	slider.position = Vector2(367, y + 8)
	slider.size = Vector2(362, 26)
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = preferences.volumes[index]
	slider.tooltip_text = caption
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var track := _flat_box(Color("#755e454d"), Color("#795840"), 1)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	slider.add_theme_stylebox_override("slider", track)
	var fill := _flat_box(Color("#537662"), Color("#537662"), 1)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.value_changed.connect(func(level: float) -> void:
		preferences.volumes[index] = roundi(level)
		value.text = "%d%%" % preferences.volumes[index]
		preferences.apply_audio(muted)
		_save_settings())
	parent.add_child(slider)
	return slider

func _frame_limit_picker(parent: Control) -> OptionButton:
	var picker := OptionButton.new()
	picker.name = "FrameLimit"
	picker.position = Vector2(643, 261)
	picker.size = Vector2(171, 44)
	picker.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_menu_button(picker)
	picker.add_theme_font_size_override("font_size", 20)
	picker.add_theme_constant_override("arrow_margin", 12)
	picker.add_theme_constant_override("modulate_arrow", 1)
	for limit in PlayerSettings.FRAME_LIMITS:
		picker.add_item("不限" if limit == 0 else "%d FPS" % limit)
	picker.selected = PlayerSettings.FRAME_LIMITS.find(preferences.frame_limit)
	picker.item_selected.connect(func(index: int) -> void:
		preferences.frame_limit = PlayerSettings.FRAME_LIMITS[index]
		preferences.apply_display()
		_save_settings())
	var popup := picker.get_popup()
	popup.add_theme_font_override("font", font_main)
	popup.add_theme_font_size_override("font_size", 19)
	var base := _flat_box(Color("#2c4136"), COPPER, 1)
	for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		base.set_content_margin(edge, 7)
	popup.add_theme_stylebox_override("panel", base)
	popup.add_theme_stylebox_override("hover", _flat_box(VERMILION, COPPER, 1))
	popup.add_theme_color_override("font_color", PAPER)
	popup.add_theme_color_override("font_hover_color", GOLD)
	parent.add_child(picker)
	return picker

func _vsync_text() -> String:
	return "开启" if preferences.vsync else "关闭"

func _toggle_vsync() -> void:
	preferences.vsync = not preferences.vsync
	var button := cover_copy.find_child("Vsync", true, false) as Button
	button.text = _vsync_text()
	preferences.apply_display()
	_save_settings()

func _key_controls(parent: Control) -> Array[Button]:
	var captions := ["向上移动", "向左移动", "向下移动", "向右移动", "键盘出招", "切换琵琶", "切换唢呐", "切换编钟"]
	for index in range(captions.size()):
		var x := 147.0 if index < 4 else 494.0
		var y := 185.0 + (index % 4) * 51.0
		_label(parent, captions[index], Rect2(x, y, 175, 39), 20, INK, false, true)
		var binding := _menu_button(parent, preferences.key_label(index), Rect2(x + 181, y, 135, 39), _begin_rebind.bind(index))
		binding.name = "Binding%d" % index
		binding.add_theme_font_size_override("font_size", 19)
		_key_buttons.append(binding)
	_key_status = _label(parent, "方向键移动 · 左键出招 · Esc 暂停", Rect2(147, 398, 660, 29), 16, INK)
	return _key_buttons

func _reset_settings_page() -> void:
	match _settings_page:
		0:
			preferences.volumes.assign(PlayerSettings.new().volumes)
			if muted:
				_toggle_sound()
			preferences.apply_audio(muted)
		1:
			_set_fullscreen(false)
			preferences.frame_limit = 0
			preferences.vsync = true
			preferences.apply_display()
		2:
			_capture_key = -1
			preferences.keys.assign(PlayerSettings.DEFAULT_KEYS)
			_sync_instrument_keys()
	_save_settings()
	_redraw_cover()

func _begin_rebind(index: int) -> void:
	_end_rebind()
	_capture_key = index
	_key_buttons[index].text = "等待输入"
	_key_status.text = "按下新键，或按 Esc 取消。"

func _end_rebind() -> void:
	if _capture_key < 0:
		return
	_key_buttons[_capture_key].text = preferences.key_label(_capture_key)
	_capture_key = -1
	_key_status.text = "方向键移动 · 左键出招 · Esc 暂停"

func _accept_rebind(event: InputEventKey) -> void:
	var key := event.physical_keycode
	if key == KEY_ESCAPE:
		_end_rebind()
	elif key in PlayerSettings.RESERVED_KEYS or event.alt_pressed or event.ctrl_pressed or event.meta_pressed or event.shift_pressed:
		_key_status.text = "此键有固定用途，请按另一个键。"
	elif preferences.keys.has(key) and preferences.keys[_capture_key] != key:
		_key_status.text = "%s 已分配给其他操作，请按另一个键。" % OS.get_keycode_string(key)
	else:
		preferences.keys[_capture_key] = key
		_end_rebind()
		_sync_instrument_keys()
		_save_settings()

func _sync_instrument_keys() -> void:
	for index in range(transfer_keys.size()):
		transfer_keys[index].text = preferences.key_label(index + 5)

func _update_hud() -> void:
	var wave_info := model.wave_data()
	var in_endless := endless != null
	var endless_result := in_endless and starting_view == Model.State.LOST
	var learning := tutorial != null
	var second := model.escort != null
	var third := rehearsal != null
	var fourth := boss != null
	sound_button.visible = not _choosing_starter and not endless_result
	pause_button.visible = not _choosing_starter and not endless_result and not _awaiting_boss_challenge()
	wave_heading.visible = not in_endless and not _choosing_starter and not story_intro \
		and (not fourth or boss.phase != CurtainBoss.Phase.REVEAL)
	wave_heading.text = BOSS_TITLE if fourth else CHAPTER_THREE_TITLE if third else CHAPTER_TWO_TITLE if second else STORY_TITLE if mode == Mode.STORY else "无尽模式"
	var bow_hud_opacity := 1.0 - rehearsal.curtain_handoff() if third else 1.0
	wave_heading.modulate.a = bow_hud_opacity
	lamp_label.modulate.a = bow_hud_opacity
	wave_counter.visible = not in_endless and not _choosing_starter and not story_intro \
		and not learning and not second and not third and not fourth
	wave_counter.text = "%d/%d" % [model.wave + 1, model.wave_count()]
	lamp_label.text = "灯火  %d/3%s" % [model.lamps, "  ·  护灯" if model.shield else ""]
	lamp_label.self_modulate = Color.WHITE
	score_label.text = "分数  %04d" % model.score
	if second:
		lamp_label.text = "护符  %d/3%s" % [model.escort.charms, "  ·  护圈" if model.time < model.escort.shield_until else ""]
		lamp_label.self_modulate = Color.WHITE.lerp(Color("#ff9c76"), arena.escort_hurt_strength())
		score_label.text = "行程  %d%%" % floori(100.0 * model.escort.traveler.x / Escort.GATE)
	lamp_label.visible = not in_endless and not _choosing_starter and not story_intro and not learning and not model.practicing
	score_label.visible = lamp_label.visible
	if third:
		lamp_label.text = "戏班  %d 人" % (3 if rehearsal.recruited else 2)
		score_label.hide()
	if fourth:
		lamp_label.text = "气力  %d / 3" % boss.stamina
		lamp_label.visible = boss.can_move()
		score_label.hide()
	boss_health_bar.visible = _boss_health_visible()
	if boss_health_bar.visible:
		boss_health_bar.update_health(boss.health_remaining(), boss.time - boss.last_impact)
	hints.text = "左键瞄准出招，踩准鼓点可打出强音。" if endless != null else wave_info.hint
	var live := _live()
	boss_hint.text = boss.hint() if fourth else ""
	boss_hint.visible = live and not boss_hint.text.is_empty()
	hints.visible = live and not learning and not second and model.state == Model.State.PREPARE and not hints.text.is_empty()
	var streets := live and third and rehearsal.state == Rehearsal.State.STREET
	lesson_sign.visible = live and (learning or second or streets)
	if lesson_sign.visible and learning:
		lesson_heading.text = "%d/%d · %s" % [tutorial.step + 1, Tutorial.STEPS.size(), Tutorial.STEP_TITLES[tutorial.step]]
		lesson_instruction.text = _lesson_instruction()
	elif lesson_sign.visible and second:
		_update_escort_sign()
	elif streets:
		var venue: String = Rehearsal.NAMES[rehearsal.stop]
		var nearby := rehearsal.can_interact()
		lesson_heading.text = venue if nearby else "下一演奏点"
		lesson_instruction.text = "左键开始演奏" if nearby else venue
	_update_rehearsal_ui(live and third)
	arena.show_practice_marker = live and learning and tutorial.step == Tutorial.Step.MOVE
	var finale := third and rehearsal.is_finale() and not streets
	var choosing_instrument := live and third and (streets or rehearsal.state == Rehearsal.State.DEMO or rehearsal.accepts_notes())
	if finale:
		choosing_instrument = live and rehearsal.state == Rehearsal.State.RESPONSE
	for index in range(transfer.size()):
		var card := transfer[index]
		card.visible = not _choosing_starter and not endless_result \
			and ((not third or choosing_instrument) if not fourth else (live and boss.can_move()))
		card.disabled = endless != null and endless.unlocked[index] == 0
		card.modulate.a = 0.48 if card.disabled else 1.0
		card.position.y = FINALE_INSTRUMENT_ROW_Y if finale else INSTRUMENT_ROW_Y
		var selected := model.equipped == index
		var face := transfer_faces[index]
		face.position.y = (-4.0 if selected else 0.0) + (2.0 if card.is_pressed() else 0.0)
		var finish := Color(0.93, 0.83, 0.74) if selected else Color(0.69, 0.63, 0.58)
		transfer_wood[index].modulate = finish.lightened(0.09) if card.is_hovered() else finish
		transfer_titles[index].modulate = GOLD if selected else Color("#e1cfb7")
		var branch := endless.branch_name(index) if endless != null else ""
		transfer_branches[index].text = branch
		transfer_titles[index].position.y = 2 if branch.is_empty() else -4
		face.queue_redraw()
		var value := clampf((model.ready_at[index] - model.time) / model.cooldown(index), 0.0, 1.0)
		transfer_progress[index].size.x = 71.0 * value
	bell_charge_fill.size.x = (endless.bell_charge / EndlessRun.WALK_CHARGE * 71.0
		if endless != null and endless.branches[2] == 1 else 0.0)
	if endless != null and endless.bell_charge >= EndlessRun.WALK_CHARGE:
		bell_charge_fill.color = GOLD
	else:
		bell_charge_fill.color = Color("#d9b2ef")
	var current_feedback := feedback if model.time < feedback_end else ""
	feedback_label.visible = not in_endless
	feedback_label.text = current_feedback
	endless_header.visible = in_endless and not endless_result
	if in_endless:
		endless_area.text = endless.current_area()
		endless_time.text = _elapsed(floori(endless.survival * 10.0))
		endless_experience.text = "%d 级    经验 %d / %d" % [endless.level, endless.experience, endless.needed()]
		endless_stamina.text = "气力  %d / %d" % [endless.stamina, EndlessRun.MAX_STAMINA]
		endless_score.text = "击退  %d" % endless.clears
		endless_feedback.text = current_feedback
	hud.queue_redraw()

func _update_rehearsal_ui(active: bool) -> void:
	if active and rehearsal.is_playing():
		rehearsal_panel.present(rehearsal, accumulator, preferences.key_label(4))
	else:
		rehearsal_panel.hide()

func _lesson_instruction() -> String:
	match tutorial.step:
		Tutorial.Step.MOVE:
			var movement: Array[String] = []
			for index in range(4):
				movement.append(preferences.key_label(index))
			var keys := "WASD" if movement == ["W", "A", "S", "D"] else "/".join(movement)
			return "用 %s 或方向键走进台面圆圈。" % keys
		Tutorial.Step.PIPA:
			return "按 %s 或点琵琶木牌，让一道音浪穿过两只纸怪。" % preferences.key_label(5)
		Tutorial.Step.BELLS:
			return "按 %s 或点编钟木牌，一次敲中左右两只纸怪。" % preferences.key_label(7)
	return Tutorial.STEPS[tutorial.step]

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
	elif escort.active_badger != null:
		lesson_instruction.text = "纸獾横冲 · 用唢呐或踩拍出招打断"
	else:
		lesson_instruction.text = ""
		for threat in escort.threats.values():
			if threat.unit.health <= 0.0 or escort.traveler.distance_squared_to(threat.unit.position) > 245.0 * 245.0:
				continue
			if threat.kind == Escort.Kind.LANTERN and threat.fuse_at == INF:
				lesson_instruction.text = "灯妖 · 踩准鼓点点燃灯芯"
				break
			if threat.shield_intact:
				lesson_instruction.text = "盾妖 · 绕到侧后方出招"
	lesson_sign.visible = not lesson_instruction.text.is_empty()

func _arena_state_changed() -> void:
	_record_story_clear()
	if endless != null and endless.custom_song == null and model.state == Model.State.LOST:
		_record_endless_clear()
	starting_view = model.state
	if model.state in [Model.State.CHOOSE, Model.State.WON, Model.State.LOST]:
		_stop_audio()
	_redraw_cover()

func _process(delta: float) -> void:
	if _startup_intro.visible:
		_advance_startup(delta)
		return
	_poll_custom_analysis()
	_sync_soundtrack()
	soundtrack.advance(delta)
	if chapter_view != ChapterView.NONE:
		_advance_chapter(delta)
		return
	if boss != null:
		_process_boss(delta)
		return
	if rehearsal != null:
		_process_rehearsal(delta)
		return
	var was_live := _live()
	if was_live:
		_update_song_time()
		if delta > 0.13:
			_drum_resume()
		last_tick_usec = Time.get_ticks_usec()
		accumulator += minf(delta, 0.10)
		var movement := preferences.movement()
		var previous_position := model.position
		var available_time := accumulator
		while accumulator >= Model.STEP and _live():
			model.tick(Model.STEP, movement)
			accumulator -= Model.STEP
		arena.animate_footwork(previous_position, available_time - accumulator)
		arena.follow_traveler()
		arena.cursor = arena.aim_point(arena.get_local_mouse_position())
		arena.show_cursor = arena.projection.field.has_point(arena.cursor)
		if arena.show_cursor and arena.cursor.distance_to(model.position) > 1.0:
			model.aim = model.position.direction_to(arena.cursor)
	var ending_wave := starting_view != model.state and model.state in [Model.State.CHOOSE, Model.State.WON, Model.State.LOST]
	if ending_wave and drum.playing:
		drum.stop()
	var waiting_for_focus := _soundtrack_unfocused and arena.holds_escort_result()
	if was_live or (ending_wave and not showing_settings and not waiting_for_focus):
		var landing := arena.update_effects(delta)
		if not muted:
			var events: Array[Dictionary] = []
			if was_live:
				events = model.events
			impact_audio.play_frame(events, landing, delta)
	if was_live:
		if tutorial != null:
			tutorial.observe(model)
		var escort_cue := -1
		for event in model.events:
			arena.push_event(event)
			escort_cue = maxi(escort_cue, ESCORT_FEEDBACK_ORDER.find(event.kind))
			if not muted:
				if event.kind == "echo":
					instrument_audio.play_bell_echo()
				elif event.kind in ["lamp", "shield", "endless_hurt"] and model.time > last_lamp_audio + 0.10:
					last_lamp_audio = model.time
					lamp_audio.play()
		if escort_cue >= 0:
			_escort_feedback(ESCORT_FEEDBACK_ORDER[escort_cue])
		model.events.clear()
		if tutorial != null:
			var previous_step := tutorial.step
			if tutorial.update(model):
				_start_story_battle()
			elif tutorial.step != previous_step:
				feedback = ""
	if model.state != starting_view and (not ending_wave or not (arena.has_falling() or arena.holds_escort_result())):
		_arena_state_changed()
		_sync_custom_playback()
	arena.acting = _live()
	meter_time = model.rhythm_time(accumulator if endless == null or _live() else 0.0)
	arena.beat_clock = meter_time
	rail_phase = model.beat_ruler(meter_time)
	_update_hud()
	queue_redraw()
	arena.queue_redraw()

func _process_boss(delta: float) -> void:
	if not _live():
		return
	last_tick_usec = Time.get_ticks_usec()
	accumulator += minf(delta, 0.10)
	var movement := preferences.movement()
	var previous_position := model.position
	var available_time := accumulator
	while accumulator >= Model.STEP and boss.phase not in [
		CurtainBoss.Phase.AWAIT_CHALLENGE, CurtainBoss.Phase.WON, CurtainBoss.Phase.LOST,
	]:
		boss.tick(Model.STEP, movement)
		accumulator -= Model.STEP
	model.position = boss.position
	model.time = boss.time
	arena.animate_footwork(previous_position, available_time - accumulator)
	arena.cursor = arena.aim_point(arena.get_local_mouse_position())
	arena.show_cursor = boss.can_move() and arena.projection.field.has_point(arena.cursor)
	if arena.show_cursor and arena.cursor.distance_squared_to(model.position) > 1.0:
		model.aim = model.position.direction_to(arena.cursor)
	arena.boss_fraction = accumulator
	if arena.attack_pose != null:
		arena.attack_pose.age += delta
		if arena.attack_pose.age >= Arena.ATTACK_POSE_TIME:
			arena.attack_pose = null
	_play_boss_events()
	if _awaiting_boss_challenge():
		if _boss_guide_auto:
			_boss_guide_auto = false
			_boss_guide_page = 0
		_reset_clock()
		arena.boss_fraction = 0.0
		_redraw_cover()
	elif boss.phase == CurtainBoss.Phase.WON:
		_begin_boss_finale()
		return
	elif boss.phase == CurtainBoss.Phase.LOST:
		model.state = Model.State.LOST
		_arena_state_changed()
	_update_hud()
	arena.queue_redraw()

func _begin_boss_finale() -> void:
	model.state = Model.State.WON
	_record_story_clear()
	chapter_view = ChapterView.FINALE
	boss_health_bar.hide()
	cover.hide()
	_set_chapter_hud_visibility(0.0)
	boss_finale.begin()
	arena.queue_redraw()

func _finish_boss_finale() -> void:
	boss_finale.finish()
	_clear_chapter()
	_set_chapter_hud_visibility(0.0)
	_arena_state_changed()

func _play_boss_events() -> void:
	var paper_sound := false
	var snapped := false
	var guarded := false
	var opened := false
	for event in boss.events:
		if muted:
			continue
		match event.x:
			CurtainBoss.Cue.DRUM:
				boss_drum.play()
			CurtainBoss.Cue.CLAPPER:
				boss_clapper.play()
				if event.y == CurtainBoss.Attack.SWEEP:
					boss_sweep.play()
				else:
					boss_paper.play()
			CurtainBoss.Cue.LAND:
				boss_land.play()
			CurtainBoss.Cue.MASK_LAND:
				boss_mask_land.play()
			CurtainBoss.Cue.FOOTSTEP:
				boss_step.pitch_scale = 0.94 if event.y == 0 else 1.06
				boss_step.play()
			CurtainBoss.Cue.SWEEP_LOCK:
				boss_wipe.play()
			CurtainBoss.Cue.SNAP:
				snapped = true
				boss_snap.volume_db = -2.0
				boss_snap.pitch_scale = 0.78 if event.y == 1 else 1.0
				boss_snap.play()
			CurtainBoss.Cue.PAPER_BREAK:
				paper_sound = true
			CurtainBoss.Cue.GRAZE:
				guarded = true
			CurtainBoss.Cue.OPENING:
				opened = true
			CurtainBoss.Cue.HURT:
				lamp_audio.play()
			CurtainBoss.Cue.CURTAIN:
				boss_wipe.play()
	if paper_sound and not boss_snap.playing:
		boss_snap.volume_db = -13.0
		boss_snap.pitch_scale = 1.41
		boss_snap.play()
	if not snapped:
		if guarded:
			boss_guard_audio.play()
		elif opened:
			boss_open_audio.play()
	boss.events.clear()

func _process_rehearsal(delta: float) -> void:
	if not _live():
		return
	last_tick_usec = Time.get_ticks_usec()
	accumulator += minf(delta, 0.10)
	var movement := preferences.movement()
	var previous_position := model.position
	var available_time := accumulator
	while accumulator >= Model.STEP and rehearsal.state != Rehearsal.State.WON:
		rehearsal.tick(Model.STEP, movement)
		accumulator -= Model.STEP
	model.position = rehearsal.position
	model.time = rehearsal.time
	model.aim = rehearsal.direction
	arena.animate_footwork(previous_position, available_time - accumulator)
	arena.beat_clock = rehearsal.clock + accumulator
	arena.acting = rehearsal.is_playing() and rehearsal.clock >= 0.0
	arena.follow_traveler(delta)
	_play_rehearsal_notes(delta)
	if rehearsal.state == Rehearsal.State.WON:
		model.state = Model.State.WON
		_record_story_clear()
		_start_boss(true)
		return
	_update_hud()
	queue_redraw()
	arena.queue_redraw()

func _play_rehearsal_notes(delta: float) -> void:
	arena.animate_rehearsal_notes(delta)
	for note in rehearsal.notes:
		rehearsal_audio.play_note(note)
	rehearsal.notes.clear()

func _escort_feedback(kind: String) -> void:
	var voice := escort_audio
	match kind:
		"escort_guard":
			feedback = "护圈"
			escort_audio.pitch_scale = 1.45
		"escort_block":
			feedback = "挡住"
			voice = escort_block_audio
		"escort_hurt":
			feedback = "护符碎裂"
			voice = escort_hurt_audio
		"escort_checkpoint":
			feedback = "已过桥"
			escort_audio.pitch_scale = 1.63
	feedback_end = model.time + 0.57
	if not muted:
		voice.play()

func _attack(direction: Vector2) -> void:
	var late := clampf((Time.get_ticks_usec() - last_tick_usec) / 1000000.0, 0.0, 0.025)
	_update_song_time()
	var shot: Model.Shot
	if boss != null:
		shot = boss.fire(direction, accumulator + late)
	elif rehearsal != null:
		rehearsal.press(model.equipped, accumulator + late)
		if rehearsal.tea_demo_seen and not _tea_demo_seen:
			_tea_demo_seen = true
			_save_story_progress()
		_play_rehearsal_notes(0.0)
		_update_rehearsal_ui(_live())
		return
	else:
		shot = (endless.cast_moving(direction, accumulator + late, preferences.movement())
			if endless != null else model.cast(direction, accumulator + late))
	if shot == null:
		return
	arena.attack_pose = shot
	arena.queue_redraw()
	if not muted:
		instrument_audio.play_action(shot.instrument, shot.on_beat, shot.ensemble)
	feedback = "合奏！" if shot.ensemble else "踩准" if shot.on_beat else ""
	feedback_end = model.time + 0.57

func _input(event: InputEvent) -> void:
	if _consume_startup_input(event):
		get_viewport().set_input_as_handled()
		return
	if _custom_selecting:
		if not _custom_dialog_open and event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			_return_menu()
			get_viewport().set_input_as_handled()
		return
	if chapter_view != ChapterView.NONE:
		if not chapter_suspended:
			if event is InputEventKey and event.pressed and not event.echo:
				if event.physical_keycode == KEY_ESCAPE:
					_finish_chapter()
				elif chapter_view != ChapterView.FINALE and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
					_advance_chapter_line()
			elif chapter_view != ChapterView.FINALE and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_advance_chapter_line()
		get_viewport().set_input_as_handled()
		return
	if _boss_guide_page >= 0:
		if _soundtrack_unfocused or (event is InputEventMouseButton and event.double_click) \
				or (event is InputEventKey and event.physical_keycode == KEY_SPACE):
			get_viewport().set_input_as_handled()
			return
	if _awaiting_boss_challenge() and event is InputEventKey and event.echo \
			and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		return
	if _choosing_starter and event is InputEventKey and _starter_navigation(event):
		get_viewport().set_input_as_handled()
		return
	if (_choosing_starter or (endless != null and model.state == Model.State.CHOOSE)) \
			and event is InputEventKey and event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode
		if showing_settings and _capture_key >= 0:
			_accept_rebind(event)
			get_viewport().set_input_as_handled()
			return
		if showing_chapters and _chapter_navigation(key):
			get_viewport().set_input_as_handled()
			return
		if key == KEY_ESCAPE:
			if showing_settings:
				if is_instance_valid(_fps_choice) and _fps_choice.get_popup().visible:
					return
				_toggle_settings()
			elif showing_chapters:
				_toggle_chapters()
			elif confirming_exit:
				_set_exit_confirmation(false)
			elif story_intro:
				_return_menu()
			elif _branch_picker >= 0:
				_back_from_branch()
			elif _boss_guide_page >= 0:
				_finish_boss_guide()
			elif _awaiting_boss_challenge():
				_return_menu()
			else:
				_pause()
			get_viewport().set_input_as_handled()
		elif rehearsal != null and _live() and key in [KEY_ENTER, KEY_KP_ENTER] and rehearsal.can_interact():
			_interact_rehearsal()
			get_viewport().set_input_as_handled()
		elif not showing_settings and preferences.keys.find(key) >= 5:
			var index := preferences.keys.find(key) - 5
			if _branch_picker >= 0:
				pass
			elif model.state == Model.State.CHOOSE and starting_view == model.state:
				_select_upgrade(index)
			else:
				_equip(index)
		elif key == preferences.keys[4] and _live():
			_attack(model.aim)
			get_viewport().set_input_as_handled()

func _chapter_navigation(key: int) -> bool:
	if key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		var offset := -1 if key in [KEY_LEFT, KEY_UP] else 1
		_pick_chapter(posmod(_chapter_pick + offset, _chapter_cards.size()))
		_chapter_cards[_chapter_pick].grab_focus()
		return true
	if key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] and _chapter_cards.has(get_viewport().gui_get_focus_owner()):
		_start_selected_chapter()
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if _live() and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if rehearsal != null:
			if rehearsal.state == Rehearsal.State.STREET:
				_interact_rehearsal()
			elif rehearsal.accepts_notes():
				# GUI controls handle their clicks first. A rehearsal note only uses timing.
				_attack(model.aim)
			return
		var local := (arena.make_input_local(event) as InputEventMouseButton).position
		var world := arena.aim_point(local)
		var on_stage := arena.projection.field.has_point(world) if model.escort != null or boss != null \
			else Rect2(Vector2.ZERO, SIZE if endless != null else STAGE_SIZE).has_point(local)
		if on_stage:
			_attack(world - model.position)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#0c1612"))
	if boss != null:
		return
	if chapter_view == ChapterView.TRANSITION and not chapter_transition.forest_ready:
		draw_set_transform_matrix(chapter_transition.chest_camera())
	draw_texture_rect_region(CHEST_UI, Rect2(73, 710, 1104, 69), BASE_ART, Color(0.62, 0.55, 0.48))
	draw_set_transform(Vector2.ZERO)

func _draw_chest_hud() -> void:
	if _choosing_starter or (boss != null and boss.phase == CurtainBoss.Phase.REVEAL):
		return
	if endless != null:
		if endless_header.visible:
			_draw_endless_hud()
		return
	var alpha := 1.0 - rehearsal.curtain_handoff() if rehearsal != null else 1.0
	hud.draw_texture_rect_region(CHEST_UI, Rect2(73, 37, 1104, 54), BEAM_ART, Color(0.78, 0.72, 0.66, alpha))
	if boss != null:
		_stud(hud, Vector2(439.0, 64.0), 5.2, _live() and Model.beat_near(boss.time + accumulator))
		return
	if rehearsal != null:
		return
	_draw_beat_ruler(Vector2(415, 64), 290.0, Vector2(751, 62), 21.0)

func _draw_endless_hud() -> void:
	var tone := Color("#a09982")
	for sign in [ENDLESS_PROGRESS_SIGN, ENDLESS_BEAT_SIGN, ENDLESS_STAMINA_SIGN]:
		hud.draw_texture_rect_region(CHEST_UI, sign, BEAM_ART, tone)
	hud.draw_style_box(_endless_controls_skin, Rect2(972, 4, 193, 31))
	hud.draw_rect(ENDLESS_EXPERIENCE_TRACK, Color("#17130e"))
	var fill := ENDLESS_EXPERIENCE_TRACK
	fill.size.x *= clampf(endless.experience / float(endless.needed()), 0.0, 1.0)
	hud.draw_rect(fill, GOLD)
	_draw_beat_ruler(Vector2(484, 53), 282.0, Vector2(784, 53), 13.0)
	for index in range(EndlessRun.MAX_STAMINA):
		var head := Vector2(1065.0 + index * 21.0, 53.0)
		if index < endless.stamina:
			_stud(hud, head, 5.5, true)
		else:
			hud.draw_circle(head, 5.6, Color("#21170f"), true, -1.0, true)
			hud.draw_circle(head, 5.6, Color("#946846"), false, 1.5, true)

func _draw_beat_ruler(start: Vector2, length: float, combo_at: Vector2, combo_spacing: float) -> void:
	var on_beat := _live() and model.beat_is_near(meter_time)
	_draw_beat_track(hud, start, length, Model.WINDOW / model.beat_duration(), rail_phase, on_beat)
	var just_ensemble := feedback == "合奏！" and model.time < feedback_end
	for index in range(3):
		_stud(hud, combo_at + Vector2(combo_spacing * index, 0), 4.4, index < model.combo or just_ensemble)

func _draw_beat_track(canvas: CanvasItem, start: Vector2, length: float, window: float, phase: float, lit: bool) -> void:
	var midpoint := start + Vector2(length * 0.5, 0)
	var wing := window * length
	canvas.draw_line(start, start + Vector2(length, 0), Color("#180f0c"), 2.0, true)
	canvas.draw_line(midpoint - Vector2(wing, 0), midpoint + Vector2(wing, 0), Color("#d5a267") if lit else Color("#795635"), 2.0, true)
	for tick in range(9):
		var mark := start + Vector2(length * tick / 8.0, 0)
		var height := 8.0 if tick == 4 else 4.5
		canvas.draw_line(mark - Vector2(0, height), mark + Vector2(0, height), GOLD if tick == 4 else COPPER, 1.15, true)
	var bead := start + Vector2(phase * length, 0)
	if lit:
		canvas.draw_circle(bead, 10.0, Color("#ffcc7647"), true, -1.0, true)
	_stud(canvas, bead, 5.2, lit)

func _boss_health_visible() -> bool:
	return boss != null and boss.phase in [CurtainBoss.Phase.READY, CurtainBoss.Phase.MASK,
		CurtainBoss.Phase.UNMASK, CurtainBoss.Phase.SLEEVES, CurtainBoss.Phase.CODA]

func _stud(canvas: CanvasItem, at: Vector2, radius: float, lit: bool) -> void:
	canvas.draw_circle(at + Vector2(0, 1.3), radius + 1.0, Color("#190f0a"), true, -1.0, true)
	canvas.draw_circle(at, radius, GOLD if lit else COPPER.darkened(0.48), true, -1.0, true)
	canvas.draw_circle(at - Vector2(0.9, 1.2), radius * 0.42, Color("#fff4ba") if lit else COPPER.darkened(0.25), true, -1.0, true)
