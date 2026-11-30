extends Node2D

const FOREST = preload("res://assets/chapter-dialogue-forest.png")
const MUSICIAN = preload("res://assets/chapter-dialogue-musician.png")
const MOON = preload("res://assets/chapter-cutscene-moon.png")
const CROW = preload("res://assets/chapter-cutscene-crow.png")
const TOWN = preload("res://assets/chapter-cutscene-town.png")
const PINE = preload("res://assets/chapter-cutscene-pine.png")
const SUBTITLE_FONT = preload("res://assets/cutscene-subtitle.woff2")
const CLASP_LIGHT := preload("res://chapter_transition.gd").CLASP_LIGHT

enum Shot { TRAVELER_LINE, MOON_FLIGHT, MUSICIAN_LINE, TOWN_REVEAL, TOWN_LINE, FOREST_HANDOFF }

const SIZE := Vector2(1250, 780)
const PAGE_DELAY := 0.26
const CROW_TIME := 1.10
const WING_CLEAR := 0.74
const TOWN_TIME := 1.30
const REFLECTION_START := 0.25
const TOWN_PULL_START := 0.43
const REFLECTION_FOCUS := Vector2(0.50, 0.79)
const FOREST_CUT := 0.27
const FOREST_WIPE_END := 0.59
const HANDOFF_TIME := FOREST_WIPE_END + 0.35
const TOWN_LIGHTS: Array[Vector2] = [
	Vector2(0.292, 0.562), Vector2(0.396, 0.517), Vector2(0.587, 0.502),
	Vector2(0.712, 0.551), Vector2(0.628, 0.452),
]
const LINES := [
	["旅人", "镇上还等着开戏。", "这箱，我来提。"],
	["乐师", "你只管往前。", "林里的响动，我来应。"],
	["旅人", "石桥那头，", "便是满街灯火。"],
]

var body_font: Font
var shot := Shot.TRAVELER_LINE
var age := 0.0

func begin() -> void:
	show()
	_enter_shot(Shot.TRAVELER_LINE)

func advance_line() -> bool:
	if not visible or age < PAGE_DELAY:
		return false
	match shot:
		Shot.TRAVELER_LINE:
			_enter_shot(Shot.MOON_FLIGHT)
		Shot.MUSICIAN_LINE:
			_enter_shot(Shot.TOWN_REVEAL)
		Shot.TOWN_LINE:
			_enter_shot(Shot.FOREST_HANDOFF)
		_:
			return false
	return true

func tick(delta: float) -> void:
	age += delta
	if shot == Shot.MOON_FLIGHT and age >= CROW_TIME:
		_enter_shot(Shot.MUSICIAN_LINE)
	elif shot == Shot.TOWN_REVEAL and age >= TOWN_TIME:
		_enter_shot(Shot.TOWN_LINE)
	queue_redraw()

func _enter_shot(next: Shot) -> void:
	shot = next
	age = 0.0
	queue_redraw()

func _draw() -> void:
	match shot:
		Shot.TRAVELER_LINE:
			_subtitles(0, 112.0)
		Shot.MOON_FLIGHT:
			_moon_flight(age)
		Shot.MUSICIAN_LINE:
			_musician(1.0)
			_subtitles(1, 756.0)
		Shot.TOWN_REVEAL:
			_town_reveal(age)
		Shot.TOWN_LINE:
			_town(1.0, TOWN_TIME + age)
			_subtitles(2, 112.0)
		Shot.FOREST_HANDOFF:
			_forest_wipe(age)

func _moon_flight(time: float) -> void:
	var reveal := smoothstep(0.0, 0.17, time)
	_plate(MOON, Vector2(0.62, 0.43), 1.09 - 0.07 * reveal, reveal)
	var sweep := smoothstep(0.13, WING_CLEAR, time)
	var wing_shadow := smoothstep(0.19, 0.38, time) * (1.0 - smoothstep(0.42, 0.67, time))
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.02, 0.038, 0.065, 0.20 * wing_shadow))
	if time >= 0.13 and time <= WING_CLEAR:
		var approach := sin(PI * sweep)
		var span := lerpf(710.0, 1360.0, approach)
		var wing := sin(sweep * TAU * 1.65)
		var bounds := CROW.get_size() * span / CROW.get_width()
		bounds.y *= 0.92 + 0.13 * wing
		var center := Vector2(lerpf(-425.0, 1730.0, sweep), 376.0 - 176.0 * sweep - 22.0 * wing)
		draw_set_transform(center, lerpf(0.17, -0.10, sweep))
		draw_texture_rect(CROW, Rect2(-bounds * 0.5, bounds), false)
		draw_set_transform(Vector2.ZERO)
	_paper_flecks(time)
	if time >= 0.93:
		_musician(smoothstep(0.93, CROW_TIME, time))

func _paper_flecks(time: float) -> void:
	var gone := 1.0 - smoothstep(0.67, WING_CLEAR, time)
	if gone <= 0.0:
		return
	for index in range(8):
		var delay := 0.29 + 0.025 * index
		var drift := clampf((time - delay) / 0.34, 0.0, 1.0)
		if drift <= 0.0 or drift >= 1.0:
			continue
		var at := Vector2(240.0 + 93.0 * index + drift * 135.0, 275.0 + (index % 3) * 26.0 + 120.0 * drift * drift)
		var torn := PackedVector2Array([Vector2(-12, 2), Vector2(-4, -4), Vector2(12, -2), Vector2(4, 4), Vector2(-5, 5)])
		draw_set_transform(at, index * 1.3 + drift * 2.7, Vector2.ONE * (0.65 + 0.12 * (index % 3)))
		draw_colored_polygon(torn, Color(Color("#d4ad72") if index % 3 == 0 else Color("#2b282b"), sin(PI * drift) * gone))
	draw_set_transform(Vector2.ZERO)

func _musician(opacity: float) -> void:
	_plate(FOREST, Vector2(0.48, 0.54), 1.17, opacity)
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.02, 0.05, 0.065, opacity * 0.33))
	var size := MUSICIAN.get_size() * 1.01 * SIZE.y / MUSICIAN.get_height()
	draw_texture_rect(MUSICIAN, Rect2(Vector2(123, 26), size), false, Color(0.99, 0.93, 0.83, opacity))

func _town_reveal(time: float) -> void:
	if time < 0.20:
		_musician(1.0 - smoothstep(0.02, 0.20, time))
	var glow := smoothstep(0.16, REFLECTION_START, time) * (1.0 - smoothstep(0.29, 0.44, time))
	if time >= REFLECTION_START:
		_town(smoothstep(REFLECTION_START, 0.37, time), time)
	draw_circle(CLASP_LIGHT, 26.0, Color(1.0, 0.63, 0.23, 0.15 * glow), true, -1, true)
	draw_circle(CLASP_LIGHT, 4.4, Color(1.0, 0.86, 0.52, 0.72 * glow), true, -1, true)

func _town_framing(time: float) -> Rect2:
	var open := smoothstep(TOWN_PULL_START, TOWN_TIME, time)
	var focus := REFLECTION_FOCUS.lerp(Vector2(0.50, 0.50), open)
	return _camera_frame(TOWN, focus, lerpf(2.52, 1.025, open), CLASP_LIGHT.lerp(SIZE * 0.5, open))

func _town(opacity: float, time: float) -> void:
	var open := smoothstep(TOWN_PULL_START, TOWN_TIME, time)
	var view := _town_framing(time)
	draw_texture_rect(TOWN, view, false, Color(1.0, 1.0, 1.0, opacity))
	for index in range(TOWN_LIGHTS.size()):
		var at := view.position + view.size * TOWN_LIGHTS[index]
		var breath := 0.042 + 0.016 * sin(time * 3.1 + index * 1.2)
		draw_circle(at, 19.0, Color(1.0, 0.59, 0.23, breath * opacity * open), true, -1, true)
		draw_circle(at, 9.0, Color(1.0, 0.71, 0.36, breath * opacity * open), true, -1, true)

func _forest_wipe(time: float) -> void:
	if time < FOREST_CUT:
		_town(1.0, TOWN_TIME)
	var obscured := smoothstep(0.09, FOREST_CUT - 0.02, time) * (1.0 - smoothstep(FOREST_CUT + 0.025, 0.50, time))
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.036, 0.067, 0.061, obscured))
	if time < FOREST_WIPE_END:
		var sweep := smoothstep(0.0, FOREST_WIPE_END, time)
		var span := Vector2(2600, 1390)
		var at := Vector2(lerpf(-span.x, SIZE.x + 10.0, sweep), lerpf(-420.0, -198.0, sweep))
		draw_texture_rect(PINE, Rect2(at, span), false)

func _plate(texture: Texture2D, focus: Vector2, zoom: float, opacity: float) -> void:
	draw_texture_rect(texture, _camera_frame(texture, focus, zoom, SIZE * 0.5), false, Color(1.0, 1.0, 1.0, opacity))

static func _camera_frame(texture: Texture2D, focus: Vector2, zoom: float, anchor: Vector2) -> Rect2:
	var cover := maxf(SIZE.x / texture.get_width(), SIZE.y / texture.get_height())
	var extent := texture.get_size() * cover * zoom
	# Permit a pan toward the focal point while keeping every frame covered by the plate.
	var origin := (anchor - extent * focus).clamp(SIZE - extent, Vector2.ZERO)
	return Rect2(origin, extent)

func _subtitles(line: int, at_x: float) -> void:
	draw_subtitles(self, body_font, LINES[line], at_x, smoothstep(0.03, 0.22, age))

static func draw_subtitles(canvas: CanvasItem, prompt_font: Font, line: Array, at_x: float, opacity: float, face: Font = SUBTITLE_FONT) -> void:
	var dark := Color(0.025, 0.036, 0.042, 0.74 * opacity)
	canvas.draw_polygon(PackedVector2Array([Vector2(0, 499), Vector2(SIZE.x, 499), SIZE, Vector2(0, SIZE.y)]),
		PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), dark, dark]))
	var ivory := Color(Color("#f3e6cc"), opacity)
	draw_word(canvas, line[0], Vector2(at_x, 603), 22, face, Color(Color("#dcb988"), opacity))
	draw_word(canvas, line[1], Vector2(at_x, 650), 34, face, ivory)
	draw_word(canvas, line[2], Vector2(at_x, 699), 34, face, ivory)
	var prompt := "左键 / Enter  继续"
	var prompt_width := prompt_font.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_word(canvas, prompt, Vector2(1156 - prompt_width, 747), 18, prompt_font, Color(Color("#e8d4b4"), opacity))

static func draw_word(canvas: CanvasItem, line: String, baseline: Vector2, size: int, face: Font, tone: Color) -> void:
	canvas.draw_string(face, baseline + Vector2(1, 2), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.02, 0.03, 0.03, tone.a * 0.88))
	canvas.draw_string(face, baseline, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tone)
