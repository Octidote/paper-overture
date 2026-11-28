extends Node2D

const FOREST = preload("res://assets/chapter-dialogue-forest.png")
const MUSICIAN = preload("res://assets/chapter-dialogue-musician.png")
const TRAVELER = preload("res://assets/chapter-dialogue-traveler.png")
const SIZE := Vector2(1250, 780)
const FADE_TIME := 0.25
const PAGE_DELAY := 0.16
const LINES := [
	["旅人", "镇上今晚有戏，我正要回去。这箱我替你捎上。"],
	["乐师", "林里还有纸妖。你提箱往前走，我来挡。"],
	["旅人", "好。过了溪桥，就到镇门。"],
]
const PANEL := [
	Vector2(127, 583), Vector2(1123, 583), Vector2(1140, 601),
	Vector2(1140, 722), Vector2(1122, 739), Vector2(128, 739),
	Vector2(110, 722), Vector2(110, 602),
]

var title_font: Font
var body_font: Font
var page := 0
var opacity := 0.0
var _closing := false
var _page_time := 0.0
var _traveler_focus := 1.0

func begin() -> void:
	page = 0
	opacity = 0.0
	_closing = false
	_page_time = 0.0
	_traveler_focus = 1.0
	show()
	queue_redraw()

func advance_line() -> void:
	if not visible or _closing or opacity < 1.0 or _page_time < PAGE_DELAY:
		return
	if page == LINES.size() - 1:
		_closing = true
	else:
		page += 1
		_page_time = 0.0
	queue_redraw()

func tick(delta: float) -> bool:
	_page_time += delta
	opacity = move_toward(opacity, 0.0 if _closing else 1.0, delta / FADE_TIME)
	_traveler_focus = move_toward(_traveler_focus, 0.0 if page == 1 else 1.0, delta / 0.22)
	if _closing and opacity <= 0.0:
		hide()
		return true
	queue_redraw()
	return false

func _draw() -> void:
	var ink := smoothstep(0.0, 1.0, opacity)
	if ink <= 0.0:
		return
	var forest_size := Vector2(1300, 810)
	var forest_scale := maxf(forest_size.x / FOREST.get_width(), forest_size.y / FOREST.get_height())
	var backdrop := FOREST.get_size() * forest_scale
	draw_texture_rect(FOREST, Rect2((SIZE - backdrop) * 0.5, backdrop), false, Color(1.0, 1.0, 1.0, ink))
	var focus := smoothstep(0.0, 1.0, _traveler_focus)
	_draw_portrait(MUSICIAN, 338.0, 1.0, 1.0 - focus, ink)
	_draw_portrait(TRAVELER, 914.0, -1.0, focus, ink)
	var shade := Color(0.025, 0.05, 0.045, ink * 0.78)
	draw_polygon(PackedVector2Array([Vector2(0, 527), Vector2(SIZE.x, 527), SIZE, Vector2(0, SIZE.y)]),
		PackedColorArray([Color(shade, 0.0), Color(shade, 0.0), shade, shade]))
	var rim := PackedVector2Array(PANEL)
	draw_colored_polygon(rim, Color(Color("#151c18"), 0.95 * ink))
	rim.append(PANEL[0])
	draw_polyline(rim, Color(Color("#b88c55"), ink * 0.87), 2.0, true)
	draw_line(Vector2(161, 633), Vector2(1090, 633), Color(Color("#bb955e"), ink * 0.36), 1.0, true)
	draw_string(title_font, Vector2(160, 621), LINES[page][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 30,
		Color(Color("#f1c984"), ink))
	draw_string(body_font, Vector2(160, 675), LINES[page][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 31,
		Color(Color("#f6e7c9"), ink))
	var prompt := "左键 / Enter  继续"
	var prompt_width := body_font.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(body_font, Vector2(1090 - prompt_width, 716), prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17,
		Color(Color("#debc8a"), ink))

func _draw_portrait(texture: Texture2D, center: float, inward: float, focus: float, ink: float) -> void:
	var height := lerpf(682.0, 698.0, focus)
	var size := texture.get_size() * height / texture.get_height()
	var at := Vector2(center - size.x * 0.5 + inward * 12.0 * focus, 794.0 - size.y - 6.0 * focus)
	var light := lerpf(0.65, 1.0, focus)
	draw_texture_rect(texture, Rect2(at, size), false, Color(light, light, light, ink))
