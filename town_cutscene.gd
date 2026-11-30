extends Node2D

const Dialogue = preload("res://chapter_dialogue.gd")
const GATE = preload("res://assets/town-cutscene-gate.png")
const TRAVELER = preload("res://assets/town-cutscene-traveler.png")
const TEAHOUSE = preload("res://assets/town-cutscene-teahouse.png")
const PROPS = preload("res://assets/town-cutscene-props.png")
const CLAPPER = preload("res://assets/town-cutscene-clapper-closed.png")
const SUBTITLE_FONT = preload("res://assets/town-cutscene-subtitle.ttf")

enum Shot { ARRIVAL, UNPACK, TRAVELER_LINE, TEA_REVEAL, MUSICIAN_LINE, HANDOFF }
enum Cue { NONE = 0, CHEST = 1, CLAPPER = 2 }

const SIZE := Dialogue.SIZE
const ARRIVAL_END := 0.80
const UNPACK_END := 1.20
const CHEST_CUE := 0.27
const CLAPPER_CUE := 0.56
const TEA_REVEAL_END := 0.32
const STREET_CUT := 0.36
const STREET_REST := 0.69
const HANDOFF_END := 0.81
const CHEST_REGION := Rect2(27, 362, 494, 360)
const CLAPPER_REGION := Rect2(1036, 210, 550, 568)
const CHEST_FLOOR := Vector2(873, 775)
const BOARD_TIP := Vector2(990, 375)
const BOARD_EDGE := Vector2(1061, 480)
const BRASS_CLASP := Vector2(1025, 640)
const STREET_LAMPS := [Vector2(232, 193), Vector2(261, 250), Vector2(297, 280)]
const ARCH := [
	Vector2(-1.0, 1.0), Vector2(-1.0, -0.17), Vector2(-0.92, -0.47),
	Vector2(-0.72, -0.72), Vector2(-0.39, -0.92), Vector2(0.0, -1.0),
	Vector2(0.39, -0.92), Vector2(0.72, -0.72), Vector2(0.92, -0.47),
	Vector2(1.0, -0.17), Vector2(1.0, 1.0),
]
const LINES := [
	["旅人", "箱子放这儿。", "我给你打板。"],
	["乐师", "好。", "听你起拍。"],
]

var body_font: Font
var shot := Shot.ARRIVAL
var age := 0.0
var halo := _make_halo()

func begin() -> void:
	_enter(Shot.ARRIVAL)
	show()

func advance_line() -> void:
	if age < Dialogue.PAGE_DELAY:
		return
	match shot:
		Shot.TRAVELER_LINE:
			_enter(Shot.TEA_REVEAL)
		Shot.MUSICIAN_LINE:
			_enter(Shot.HANDOFF)

func tick(delta: float) -> int:
	var previous := age
	age += delta
	if shot == Shot.ARRIVAL and age >= ARRIVAL_END:
		_enter(Shot.UNPACK, age - ARRIVAL_END)
		previous = -1.0
	var cues: int = Cue.NONE
	if shot == Shot.UNPACK:
		if previous < CHEST_CUE and age >= CHEST_CUE:
			cues |= Cue.CHEST
		if previous < CLAPPER_CUE and age >= CLAPPER_CUE:
			cues |= Cue.CLAPPER
		if age >= UNPACK_END:
			_enter(Shot.TRAVELER_LINE, age - UNPACK_END)
	elif shot == Shot.TEA_REVEAL and age >= TEA_REVEAL_END:
		_enter(Shot.MUSICIAN_LINE, age - TEA_REVEAL_END)
	queue_redraw()
	return cues

func _enter(next: Shot, elapsed := 0.0) -> void:
	shot = next
	age = elapsed
	queue_redraw()

func _draw() -> void:
	match shot:
		Shot.ARRIVAL:
			_arrival(age)
		Shot.UNPACK:
			_unpack(age)
		Shot.TRAVELER_LINE:
			_unpack(UNPACK_END)
			_subtitle(0, 113.0)
		Shot.TEA_REVEAL:
			_tea(age)
		Shot.MUSICIAN_LINE:
			_tea(TEA_REVEAL_END)
			_subtitle(1, 801.0)
		Shot.HANDOFF:
			_handoff(age)
	var skip := smoothstep(0.20, 0.35, age) if shot == Shot.ARRIVAL else 1.0
	if shot == Shot.HANDOFF:
		skip = 1.0 - smoothstep(0.05, STREET_CUT, age)
	Dialogue.draw_word(self, "Esc  跳过", Vector2(36, 47), 19, body_font, Color(0.96, 0.90, 0.81, skip))

func _arrival(time: float) -> void:
	var frame := Dialogue._camera_frame(GATE, Vector2(0.5, 0.5), 1.005, SIZE * 0.5)
	var fade := smoothstep(0.0, 0.23, time)
	draw_texture_rect(GATE, frame, false, Color(1.0, 1.0, 1.0, fade))
	var sweep := smoothstep(0.11, 0.65, time)
	var glow := sin(sweep * PI) * fade
	_lantern(Vector2(423 + 444 * sweep, 692 - 20 * sweep), Vector2(150, 30), glow * 0.31)
	_arch_paper(smoothstep(0.39, 0.73, time))

func _unpack(time: float) -> void:
	var frame := Dialogue._camera_frame(TRAVELER, Vector2(0.57, 0.49), 1.04, SIZE * 0.5)
	draw_texture_rect(TRAVELER, frame, false)
	_street_lights(frame, time - CLAPPER_CUE)
	var art := TRAVELER.get_size()
	draw_texture_rect_region(TRAVELER, Rect2(frame.position.x, 761, frame.size.x, 19),
		Rect2(0, art.y * 0.964, art.x, art.y * 0.036))
	_lantern(Vector2(986, 774), Vector2(189, 9), 0.54, Color("#180d10"))
	_prop(PROPS, CHEST_REGION, Vector2(0.22, 0.98), CHEST_FLOOR, 385.0)
	_prop(CLAPPER, CLAPPER_REGION, Vector2(0.97, 0.91), Vector2(1278, 688), 358.0)
	_chest_dust(time - CHEST_CUE)
	_clapper_lights(time - CLAPPER_CUE)
	_arch_paper(1.0 - smoothstep(0.035, 0.205, time))

func _prop(texture: Texture2D, source: Rect2, pivot: Vector2, at: Vector2, width: float) -> void:
	var extent := source.size * (width / source.size.x)
	draw_texture_rect_region(texture, Rect2(at - extent * pivot, extent), source)

func _chest_dust(time: float) -> void:
	if time <= 0.0 or time >= 0.24:
		return
	var travel := time / 0.24
	var opacity := sin(travel * PI) * 0.72
	for index in range(9):
		var offset := index - 4.0
		var at := Vector2(982 + offset * 27.0, 771 - (index % 3) * 2.0)
		at += Vector2(offset * travel * 16.0, -sin(travel * PI * 0.78) * (4.0 + 2.0 * (index % 3)))
		draw_colored_polygon(PackedVector2Array([at - Vector2(4, 0), at + Vector2(1, -3),
			at + Vector2(6, -1), at + Vector2(2, 2)]), Color(0.81, 0.59, 0.38, opacity))

func _clapper_lights(time: float) -> void:
	if time < 0.0:
		return
	var sweep := smoothstep(0.0, 0.15, time)
	var flash := 1.0 - smoothstep(0.045, 0.22, time)
	var leading := BOARD_TIP.lerp(BOARD_EDGE, sweep)
	var trailing := BOARD_TIP.lerp(BOARD_EDGE, maxf(0.0, sweep - 0.34))
	_lantern(leading, Vector2(82, 75), flash * 0.52)
	draw_line(trailing, leading, Color(1.0, 0.91, 0.66, flash), 2.7, true)
	var brass := smoothstep(0.065, 0.13, time) * (1.0 - smoothstep(0.16, 0.29, time))
	_lantern(BRASS_CLASP, Vector2(51, 36), brass * 0.69)
	draw_line(BRASS_CLASP - Vector2(12, 3), BRASS_CLASP + Vector2(10, -8),
		Color(1.0, 0.88, 0.57, brass * 0.88), 1.8, true)

func _street_lights(frame: Rect2, time: float) -> void:
	for index in range(STREET_LAMPS.size()):
		var lamp: Vector2 = STREET_LAMPS[index] / TRAVELER.get_size()
		var at := frame.position + frame.size * lamp
		var delay := 0.15 + 0.08 * index
		var rise := smoothstep(delay, delay + 0.095, time)
		var radius := 52.0 - 7.0 * index
		_lantern(at, Vector2.ONE * radius * 0.65, (1.0 - rise) * 0.57, Color("#223042"))
		_lantern(at, Vector2.ONE * radius, rise * 0.68)
		_lantern(at + Vector2(24, 73 - 9 * index), Vector2(radius * 0.72, 11), rise * 0.20)

func _tea(time: float) -> void:
	var frame := Dialogue._camera_frame(TEAHOUSE, Vector2(0.53, 0.50), 1.025, SIZE * 0.5)
	draw_texture_rect(TEAHOUSE, frame, false)
	var glow := smoothstep(0.04, TEA_REVEAL_END, time)
	_lantern(frame.position + frame.size * Vector2(0.757, 0.15), Vector2(155, 116), glow * 0.37)
	var edge := frame.position + frame.size * Vector2(0.58, 0.49)
	var shine := edge + Vector2(134, -13) * glow
	var flash := sin(glow * PI)
	draw_line(shine - Vector2(32, -3), shine, Color(1.0, 0.76, 0.43, flash * 0.72), 2.2, true)

func _arch_paper(cover: float) -> void:
	if cover <= 0.0:
		return
	if cover >= 1.0:
		_arch_sheet(PackedVector2Array([Vector2.ZERO, Vector2(SIZE.x, 0), SIZE, Vector2(0, SIZE.y)]))
		return
	var opening := Vector2(824, 720) * (1.0 - cover)
	var center := Vector2(SIZE.x * 0.5, 477)
	var lip := PackedVector2Array()
	for point: Vector2 in ARCH:
		lip.append(center + point * opening)
	var floor_y := lip[0].y
	var sheet := PackedVector2Array([Vector2(-250, floor_y), Vector2(-250, -280),
		Vector2(SIZE.x + 250, -280), Vector2(SIZE.x + 250, floor_y)])
	for index in range(lip.size() - 1, -1, -1):
		sheet.append(lip[index])
	_arch_sheet(sheet)
	if floor_y < SIZE.y:
		_arch_sheet(PackedVector2Array([Vector2(0, floor_y), Vector2(SIZE.x, floor_y), SIZE, Vector2(0, SIZE.y)]))
		lip.append(lip[0])
	var rim := sin(cover * PI)
	draw_polyline(lip, Color(0.03, 0.08, 0.07, rim * 0.92), 10.0, true)
	draw_polyline(lip, Color(0.69, 0.56, 0.36, rim * 0.74), 1.8, true)

func _arch_sheet(outline: PackedVector2Array) -> void:
	_paper(outline, Color("#143733"), TRAVELER, Rect2(40, 510, 680, 390), Vector2.ZERO)

func _handoff(time: float) -> void:
	if time < STREET_CUT:
		_tea(TEA_REVEAL_END)
	var close := smoothstep(0.0, STREET_CUT, time)
	var open := smoothstep(STREET_CUT + 0.022, STREET_REST - 0.02, time)
	var left := lerpf(SIZE.x + 33, -88.0, close) - (SIZE.x + 80.0) * open
	var right := left + SIZE.x + 136.0
	if right <= 0.0:
		return
	var leading := PackedVector2Array([Vector2(left + 30, -18), Vector2(left + 30, 120),
		Vector2(left + 7, 120), Vector2(left + 7, 309), Vector2(left + 22, 309),
		Vector2(left + 22, 509), Vector2(left, 509), Vector2(left, 686),
		Vector2(left + 32, 686), Vector2(left + 32, SIZE.y + 18)])
	var sheet := leading.duplicate()
	sheet.append(Vector2(right, SIZE.y + 18))
	sheet.append(Vector2(right, -18))
	_paper(sheet, Color("#242522"), TEAHOUSE, Rect2(1050, 628, 350, 290), Vector2(left, 0))
	draw_polyline(leading, Color("#826241"), 2.8, true)
	_lattice(left)

func _lattice(left: float) -> void:
	var ink := Color("#141b18")
	var trim := Color("#534635")
	for column in range(3):
		var x := left + 64.0 + column * 138.0
		for row in range(5):
			var y := 4.0 + row * 160.0
			var pane := PackedVector2Array([Vector2(x, y + 30), Vector2(x + 24, y + 30),
				Vector2(x + 24, y + 8), Vector2(x + 87, y + 8), Vector2(x + 87, y + 30),
				Vector2(x + 108, y + 30), Vector2(x + 108, y + 122), Vector2(x + 87, y + 122),
				Vector2(x + 87, y + 144), Vector2(x + 24, y + 144), Vector2(x + 24, y + 122),
				Vector2(x, y + 122), Vector2(x, y + 30)])
			draw_polyline(pane, ink, 8.0, true)
			draw_polyline(pane, trim, 1.25, true)

func _paper(outline: PackedVector2Array, shade: Color, texture: Texture2D, sample: Rect2, origin: Vector2) -> void:
	draw_colored_polygon(outline, shade)
	var uv := PackedVector2Array()
	var art := texture.get_size()
	for point in outline:
		uv.append((sample.position + (point - origin) / SIZE * sample.size) / art)
	draw_polygon(outline, PackedColorArray([Color(0.64, 0.74, 0.67, 0.43)]), uv, texture)

func _make_halo() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.22, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.43), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture

func _lantern(at: Vector2, radii: Vector2, intensity: float, color := Color("#ffb66c")) -> void:
	draw_texture_rect(halo, Rect2(at - radii, radii * 2.0), false, Color(color, intensity))

func _subtitle(index: int, at_x: float) -> void:
	Dialogue.draw_subtitles(self, body_font, LINES[index], at_x, smoothstep(0.03, 0.22, age), SUBTITLE_FONT)
