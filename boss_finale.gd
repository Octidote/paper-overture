extends Node2D

const Model = preload("res://stage_model.gd")
const Curtain = preload("res://curtain_boss_art.gd")
const PLAYING = preload("res://assets/boss-finale-performance.png")
const BOWING = preload("res://assets/boss-finale-bow.png")
const SIZE := Vector2(1250, 780)
const COVER_AT := 0.39
const MUSIC_AT := 0.56
const BOW_AT := MUSIC_AT + 16.0 * Model.BEAT + 0.20
const CLOSE_AT := BOW_AT + 1.62
const END := CLOSE_AT + 1.05
const LAMPS := [247.0, 356.0, 464.0, 570.0, 684.0, 796.0, 904.0, 1011.0]
const DRUM_BEATS := [0.0, 2.0, 4.0, 6.0, 7.5, 8.0, 10.0, 12.0, 13.75, 14.0]
const BOARD_BEATS := [1.0, 3.0, 5.0, 5.5, 7.0, 9.0, 11.0, 12.5, 13.0, 13.5, 14.0]
const REED_BEATS := [0.0, 1.0, 2.0, 2.75, 3.5, 4.0, 6.0, 7.0, 8.0, 9.25, 10.0, 11.25, 12.0, 13.0, 14.0]

var body_font: Font
var age := 0.0
var _halo := GradientTexture2D.new()

func _ready() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.28), Color(1.0, 1.0, 1.0, 0.0)])
	_halo.gradient = gradient
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)

func begin() -> void:
	age = 0.0
	show()
	queue_redraw()

func tick(delta: float) -> bool:
	var prior := age
	age = minf(age + delta, END)
	queue_redraw()
	return prior < MUSIC_AT and age >= MUSIC_AT

func finish() -> void:
	age = END
	queue_redraw()

func _draw() -> void:
	if age < COVER_AT:
		Curtain.curtains(self, 1.0 - smoothstep(0.0, COVER_AT, age))
		return
	if age < CLOSE_AT + 0.78:
		_draw_tableau()
	if age < MUSIC_AT + 0.74:
		Curtain.curtains(self, smoothstep(MUSIC_AT - 0.08, MUSIC_AT + 0.74, age))
	elif age >= CLOSE_AT:
		Curtain.curtains(self, 1.0 - smoothstep(CLOSE_AT, CLOSE_AT + 0.78, age))
	if body_font != null and age >= MUSIC_AT + 0.9 and age < CLOSE_AT:
		var tone := Color(1.0, 0.91, 0.75, 0.88 * smoothstep(MUSIC_AT + 0.9, MUSIC_AT + 1.25, age))
		draw_string(body_font, Vector2(1093, 746), "Esc  跳过", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, tone)

func _draw_tableau() -> void:
	var approach := smoothstep(MUSIC_AT + 0.4, BOW_AT - 0.35, age)
	var scale := 1.0 + 0.027 * approach
	var frame := Rect2((SIZE - SIZE * scale) * 0.5, SIZE * scale)
	var bow := smoothstep(BOW_AT - 0.09, BOW_AT + 0.16, age)
	var opening_light := lerpf(0.72, 1.0, smoothstep(MUSIC_AT, MUSIC_AT + 0.71, age))
	draw_texture_rect(PLAYING, frame, false, Color(opening_light, opening_light, opening_light))
	if bow > 0.0:
		draw_texture_rect(BOWING, frame, false, Color(1.0, 1.0, 1.0, bow))
	var beats := (age - MUSIC_AT) / Model.BEAT
	if beats >= 0.0 and beats < 16.0:
		_playing_lights(frame, beats)
	if bow > 0.0:
		var shine := sin(PI * bow) * 0.12
		_light(Vector2(627, 377), Vector2(880, 590), Color(0.96, 0.59, 0.25, shine))

func _playing_lights(frame: Rect2, beats: float) -> void:
	for index in range(LAMPS.size()):
		var pass_at := index * 0.5
		var pulse := 1.0 - smoothstep(0.0, 0.83, beats - pass_at) if beats >= pass_at else 0.0
		var breathe := 0.035 * (sin(beats * 1.6 + index * 0.54) + 1.0)
		_light(_in_frame(frame, Vector2(LAMPS[index], 94)), Vector2(100, 94),
			Color(1.0, 0.61, 0.19, 0.05 + pulse * 0.31 + breathe))
	var drum := _pulse(beats, DRUM_BEATS)
	var clapper := _pulse(beats, BOARD_BEATS)
	var reed := _pulse(beats, REED_BEATS)
	var cadence := smoothstep(13.8, 14.10, beats) * (1.0 - smoothstep(15.1, 16.0, beats))
	_light(_in_frame(frame, Vector2(975, 436)), Vector2(149, 70), Color(1.0, 0.73, 0.36, drum * 0.23))
	_light(_in_frame(frame, Vector2(375, 311)), Vector2(116, 97), Color(1.0, 0.65, 0.27, clapper * 0.21))
	_light(_in_frame(frame, Vector2(504, 247)), Vector2(161, 109), Color(1.0, 0.70, 0.26, 0.07 + cadence * 0.28))
	_paper_arc(_in_frame(frame, Vector2(975, 424)), drum, Vector2(46, 23), -2.82, -0.31)
	_paper_arc(_in_frame(frame, Vector2(367, 306)), clapper, Vector2(31, 37), -2.55, -1.50)
	_paper_arc(_in_frame(frame, Vector2(493, 245)), reed, Vector2(31, 28), 2.68, 3.87)
	for index in range(18):
		var travel := fposmod(beats * 0.19 + index * 0.373, 1.0)
		var at := Vector2(230 + fposmod(index * 127.2, 790.0) + 30.0 * sin(travel * PI), 642.0 - travel * 476.0)
		var offset := Vector2(2.2 if index % 3 == 0 else 1.5, 0.0)
		var tint := Color(1.0, 0.72, 0.39, sin(travel * PI) * (0.33 + cadence * 0.31))
		var point := _in_frame(frame, at)
		draw_colored_polygon(PackedVector2Array([point + offset, point + offset.orthogonal() * 1.4,
			point - offset, point - offset.orthogonal() * 1.4]), tint)

func _pulse(beats: float, attacks: Array) -> float:
	var pulse := 0.0
	for attack: float in attacks:
		var passed := beats - attack
		if passed >= 0.0 and passed <= 0.49:
			pulse = maxf(pulse, 1.0 - smoothstep(0.0, 0.49, passed))
	return pulse

func _paper_arc(at: Vector2, pulse: float, radius: Vector2, first: float, last: float) -> void:
	if pulse <= 0.0:
		return
	var arc := PackedVector2Array()
	for index in range(13):
		var progress := index / 12.0
		var angle := lerpf(first, last, progress)
		arc.append(at + Vector2.from_angle(angle) * (radius + Vector2.ONE * 22.0 * (1.0 - pulse)))
	draw_polyline(arc, Color(1.0, 0.76, 0.37, 0.69 * pulse), 2.2 * pulse, true)

func _in_frame(frame: Rect2, at: Vector2) -> Vector2:
	return frame.position + at * frame.size / SIZE

func _light(at: Vector2, extent: Vector2, tint: Color) -> void:
	if tint.a > 0.0:
		draw_texture_rect(_halo, Rect2(at - extent * 0.5, extent), false, tint)
