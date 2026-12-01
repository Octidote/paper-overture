extends Control

const Run = preload("res://town_rehearsal.gd")
const Model = preload("res://stage_model.gd")
const Glyph = preload("res://instrument_glyph.gd")
const LACQUER = preload("res://assets/rehearsal-lacquer.png")
const LACQUER_REGION := Rect2(9, 109, 2164, 500)
const GOLD := Color("#edbd78")
const IVORY := Color("#ffedc3")
const EDGE := Color("#a37649")
const CAPTIONS := ["板", "鼓", "休", "接", "回"]
const INSTRUMENT_EDGE := [Color("#8db8a1"), Color("#eab371"), Color("#c6b5e4")]
const STAMP_TIME := 0.33
const APPROACH_TIME := 0.35
const SEAL_SHAPE := [Vector2(-33, -38), Vector2(33, -38), Vector2(38, -33), Vector2(38, 33),
	Vector2(33, 38), Vector2(-33, 38), Vector2(-38, 33), Vector2(-38, -33)]
const LANTERN := [Vector2(-23, -36), Vector2(23, -36), Vector2(38, -25), Vector2(41, 19),
	Vector2(34, 31), Vector2(23, 36), Vector2(-23, 36), Vector2(-34, 31), Vector2(-41, 19), Vector2(-38, -25)]

var title_font: Font
var main_font: Font
var _run: Run
var _phase_offset := 0.0
var _key := ""

func present(run: Run, phase_offset: float, input_key: String) -> void:
	_run = run
	_phase_offset = phase_offset
	_key = input_key
	show()
	queue_redraw()

func _draw() -> void:
	if _run == null or not _run.is_playing():
		return
	var count_in := _run.state == Run.State.COUNT_IN
	var finale := _run.is_finale()
	var beats := [Run.Voice.CLAPPER, Run.Voice.CLAPPER, Run.Voice.CLAPPER, Run.Voice.CLAPPER] if count_in else _run.chart()
	var elapsed := _run.clock + _phase_offset
	var active := Run.beat_slot(elapsed, beats.size())
	var upcoming := _run.next_open_beat(elapsed)
	if _run.state == Run.State.WALK_RESPONSE:
		_draw_walk_score(beats, elapsed, active, upcoming)
		return
	var gap := 116.0 if beats.size() == 8 else 144.0
	var first := (size.x - gap * (beats.size() - 1)) * 0.5
	var row := Vector2(first, 140)
	var last := row + Vector2(gap * (beats.size() - 1), 0)
	if finale:
		_draw_finale_banner()
	else:
		draw_texture_rect_region(LACQUER, Rect2(Vector2.ZERO, size), LACQUER_REGION)
	var rail_width := 2.0 if finale else 3.0
	draw_line(row, last, Color("#805134") if finale else Color("#a16f40"), rail_width, true)
	var cursor := fposmod(elapsed / Model.BEAT, float(beats.size()))
	if elapsed >= 0.0 and cursor <= float(beats.size() - 1):
		var at := Vector2(first + gap * cursor, 82)
		_polygon(at, PackedVector2Array([Vector2(0, -7), Vector2(6, 0), Vector2(0, 7), Vector2(-6, 0)]), GOLD)
	var stamp_age := _run.time - _run.stamped_at
	var just_stamped := _run.state == Run.State.RESPONSE and _run.stamped_slot >= 0 and stamp_age < STAMP_TIME
	if not finale and just_stamped:
		_draw_stamp_impact(row + Vector2(_run.stamped_slot * gap, 0), stamp_age)
	for slot in range(beats.size()):
		var mark := row + Vector2(slot * gap, 0)
		var voice: int = beats[slot] if count_in else _run.picks.get(slot, beats[slot])
		var ready := slot == active
		var demo_target := _run.state == Run.State.DEMO and voice == Run.Voice.OPEN
		if demo_target:
			voice = Run.Voice.CLAPPER
		if upcoming >= 0 and slot == upcoming % beats.size():
			_draw_approach(mark, upcoming * Model.BEAT - elapsed, 48.0, 21.0)
		if finale:
			_draw_lantern(mark, voice, ready or (just_stamped and slot == _run.stamped_slot))
		else:
			var age := stamp_age if _run.state == Run.State.RESPONSE and slot == _run.stamped_slot else INF
			_draw_token(mark, voice, ready, age)
		if demo_target:
			_center_text("下一遍轮到你", mark + Vector2(0, 73), main_font, 21, GOLD)
	_draw_heading()

func _draw_approach(at: Vector2, before_beat: float, rim: float, travel: float) -> void:
	if before_beat <= Model.WINDOW or before_beat > APPROACH_TIME:
		return
	var approach := inverse_lerp(APPROACH_TIME, Model.WINDOW, before_beat)
	draw_arc(at, rim + travel * (1.0 - approach), 0, TAU, 48,
		Color(GOLD, lerpf(0.32, 0.95, approach)), 2.1, true)

func _draw_walk_score(beats: Array, elapsed: float, active: int, upcoming: int) -> void:
	draw_texture_rect_region(LACQUER, Rect2(Vector2.ZERO, size), LACQUER_REGION)
	var heading: String = Run.NAMES[_run.stop]
	if _run.stop == Run.Venue.STONE_LAMP and _run.position.distance_to(Run.VENUES[Run.Venue.STAGE]) <= Run.JOIN_RADIUS:
		heading = "灯棚前 · 接完这段"
	_center_text("%s  ·  %d/%d" % [heading, _run.picks.size(), beats.count(Run.Voice.OPEN)],
		Vector2(size.x * 0.5, 31), title_font, 24, GOLD)
	var gap := 62.0
	var row := Vector2((size.x - gap * (beats.size() - 1)) * 0.5, 63.0)
	draw_line(row, row + Vector2(gap * (beats.size() - 1), 0), EDGE, 2.0, true)
	var current := posmod(floori(elapsed / Model.BEAT), beats.size()) if elapsed >= 0.0 else -1
	for slot in range(beats.size()):
		var at := row + Vector2(gap * slot, 0)
		var voice: int = _run.picks.get(slot, beats[slot])
		var open := voice == Run.Voice.OPEN
		var ready := slot == active
		var rim := GOLD if open else EDGE
		var face := Color("#3d2a21")
		if voice <= Run.Voice.BELLS:
			face = Color("#863e30")
			rim = INSTRUMENT_EDGE[voice]
		elif voice == Run.Voice.REST:
			face = Color("#342f27")
		elif voice == Run.Voice.ECHO:
			face = Color("#25493f")
			rim = Color("#87b4a0")
		if upcoming >= 0 and slot == upcoming % beats.size():
			_draw_approach(at, upcoming * Model.BEAT - elapsed, 23.0, 9.0)
		if ready:
			draw_arc(at, 23.0, 0, TAU, 36, Color(GOLD, 0.78), 1.7, true)
			face = GOLD if open else face.lightened(0.24)
		draw_circle(at, 19, rim, true, -1, true)
		draw_circle(at, 17, face, true, -1, true)
		if voice <= Run.Voice.BELLS:
			Glyph.paint(self, voice, at, 0.70)
		else:
			_center_text(CAPTIONS[voice - Run.Voice.CLAPPER], at + Vector2(0, 7), main_font, 20,
				Color("#362417") if ready and open else IVORY)
		if slot == current:
			_polygon(at + Vector2(0, 25), PackedVector2Array([Vector2(0, -3), Vector2(4, 0),
				Vector2(0, 3), Vector2(-4, 0)]), GOLD)
	var hint := "金圈合拢时点左键，或按 %s" % _key
	if elapsed < 0.0:
		hint = "第 1 拍回放上一段的音" if _run.stop == Run.Venue.STONE_LAMP else "跟着同伴起拍"
	elif _run.time < _run.message_until:
		hint = _run.message
	_center_text(hint, Vector2(size.x * 0.5, 105), main_font, 19, IVORY)

func _draw_heading() -> void:
	var heading := ""
	var hint := ""
	match _run.state:
		Run.State.DEMO:
			heading = "先听旅人"
			hint = "听最后一拍落在哪里。"
		Run.State.RESPONSE:
			heading = "给空拍接一个音"
			hint = "「接」亮起时，点左键或按 %s。" % _key
			match _run.stop:
				Run.Venue.TEA:
					heading = "轮到你"
					hint = "金圈合拢时，点左键或按 %s。" % _key
				Run.Venue.STAGE:
					heading = "灯下合拍"
			if _run.time < _run.message_until:
				hint = _run.message
		Run.State.COUNT_IN:
			heading = "四拍起奏"
			hint = "跟着旅人的拍板数四拍。"
		Run.State.OUTRO:
			heading = "尾奏"
	var head_width := title_font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
	var inner := (size.x - head_width) * 0.5 - 27.0
	for side: float in [-1.0, 1.0]:
		var middle := Vector2(size.x * 0.5, 50)
		draw_line(middle + Vector2(side * inner * 0.61, 0), middle + Vector2(side * (size.x * 0.5 - 96), 0), EDGE, 1.0, true)
	_center_text(heading, Vector2(size.x * 0.5, 63), title_font, 42, GOLD)
	_center_text(hint, Vector2(size.x * 0.5, 244), main_font, 26, IVORY)

func _draw_token(at: Vector2, voice: int, ready: bool, stamp_age: float) -> void:
	if voice <= Run.Voice.BELLS:
		_draw_seal(at, voice, ready, stamp_age)
		return
	var rim := Color("#bb8759")
	var face := Color("#59372b")
	var ink := IVORY
	match voice:
		Run.Voice.DRUM:
			face = Color("#713129")
		Run.Voice.REST:
			face = Color("#34302c")
			rim = Color("#615549")
			ink = Color("#b6a892")
		Run.Voice.OPEN:
			face = Color("#2a2119")
			rim = GOLD
		Run.Voice.ECHO:
			face = Color("#25493f")
			rim = Color("#87b4a0")
	if ready:
		draw_arc(at, 48.0, 0, TAU, 48, Color(GOLD, 0.62), 2.6, true)
		face = Color("#c48443") if voice == Run.Voice.OPEN else face.lightened(0.24)
		if voice == Run.Voice.OPEN:
			ink = Color("#291b12")
	draw_circle(at + Vector2(0, 4), 43, Color("#070504a8"), true, -1, true)
	draw_circle(at, 41, rim, true, -1, true)
	draw_circle(at, 37.5, face, true, -1, true)
	draw_arc(at, 36.0, PI, TAU, 32, Color(rim, 0.58), 1.4, true)
	if voice == Run.Voice.OPEN:
		draw_arc(at, 33.5, 0, TAU, 40, Color(rim, 0.50), 1.0, true)
	_center_text(CAPTIONS[voice - Run.Voice.CLAPPER], at + Vector2(0, 13), main_font, 36, ink)

func _draw_seal(at: Vector2, voice: int, ready: bool, age: float) -> void:
	var land := 1.0 - smoothstep(0.0, 0.15, age)
	var fall := 1.0 - smoothstep(0.0, 0.064, age)
	var scale_factor := 1.0 + 0.30 * land
	var mark := at + Vector2(0, -16.0 * fall)
	var seal := PackedVector2Array(SEAL_SHAPE)
	_polygon(mark + Vector2(0, 5), seal, Color("#0b0706b0"), scale_factor)
	_polygon(mark, seal, Color("#df9a62") if ready or land > 0.0 else Color("#b66a49"), scale_factor)
	_polygon(mark, seal, Color("#a83e2f") if ready or land > 0.0 else Color("#793125"), scale_factor * 0.92)
	_polygon(mark, seal, Color("#873329") if ready or land > 0.0 else Color("#682a22"), scale_factor * 0.80)
	for side: float in [-1.0, 1.0]:
		for height: float in [-1.0, 1.0]:
			var corner := mark + Vector2(side, height) * 29.0 * scale_factor
			var curl := PackedVector2Array([corner - Vector2(side * 11, 0), corner,
				corner - Vector2(0, height * 10), corner - Vector2(side * 6, height * 10), corner - Vector2(side * 6, height * 5)])
			draw_polyline(curl, Color("#d09364"), 1.3, true)
	draw_line(mark + Vector2(-8, 26), mark + Vector2(8, 26), INSTRUMENT_EDGE[voice], 2.5, true)
	Glyph.paint(self, voice, mark, 1.10 * scale_factor)

func _draw_stamp_impact(at: Vector2, age: float) -> void:
	var phase := clampf(age / STAMP_TIME, 0.0, 1.0)
	var alpha := 1.0 - smoothstep(0.14, 1.0, phase)
	draw_circle(at, 55.0 + 9.0 * phase, Color(GOLD, 0.14 * alpha), true, -1, true)
	for index in range(12):
		var heading := Vector2.from_angle(TAU * (index + 0.14) / 12.0)
		var reach := lerpf(42.0, 83.0 - float(index % 4) * 5.4, ease(phase, 0.40))
		var perpendicular := heading.orthogonal()
		var base := at + heading * reach
		var trail := PackedVector2Array([at + heading * 38.0, at + heading * (reach * 0.77) + perpendicular * 2.8, base])
		draw_polyline(trail, Color(GOLD, alpha * 0.82), 1.6, true)
		var shard := PackedVector2Array([base + heading * 6.0, base + perpendicular * 3.3, base - heading * 4.5, base - perpendicular * 2.1])
		draw_colored_polygon(shard, Color(GOLD if index % 3 != 0 else Color("#c15839"), alpha))

func _draw_finale_banner() -> void:
	var edge := PackedVector2Array([Vector2(18, 12), Vector2(size.x - 18, 12), Vector2(size.x - 2, 30),
		Vector2(size.x - 2, size.y - 28), Vector2(size.x * 0.5, size.y - 3), Vector2(2, size.y - 28), Vector2(2, 30)])
	draw_colored_polygon(edge, Color("#20120eeb"))
	edge.append(edge[0])
	draw_polyline(edge, Color("#b87347"), 2.0, true)
	draw_line(Vector2(52, 12), Vector2(size.x - 52, 12), Color("#d69156"), 2.0, true)
	for side: float in [-1.0, 1.0]:
		var corner := Vector2(size.x * 0.5 + side * (size.x * 0.5 - 31), 14)
		draw_line(corner, corner + Vector2(0, 228), Color("#76352b"), 4.0, true)

func _draw_lantern(at: Vector2, voice: int, ready: bool) -> void:
	var rest := voice == Run.Voice.REST
	var lit := ready and not rest
	var shell := Color("#57463b") if rest else Color("#9c5034")
	var paper := Color("#48372e") if rest else Color("#683424")
	if voice == Run.Voice.OPEN:
		shell = GOLD
		paper = Color("#352218")
	if lit:
		for ring in range(3, 0, -1):
			draw_circle(at, 43.0 + ring * 3.0, Color(0.98, 0.52, 0.17, 0.055), true, -1, true)
		shell = Color("#ffd677")
		paper = Color("#e39a4c")
	_polygon(at, PackedVector2Array(LANTERN), shell)
	_polygon(at, PackedVector2Array(LANTERN), paper, 0.90)
	if ready:
		draw_arc(at, 46.0, 0.0, TAU, 48, Color(GOLD, 0.42), 1.4, true)
	for side: float in [-1.0, 1.0]:
		var rib := PackedVector2Array([at + Vector2(side * 22, -28), at + Vector2(side * 28, -13),
			at + Vector2(side * 29, 10), at + Vector2(side * 22, 28)])
		draw_polyline(rib, Color(shell, 0.72), 1.4, true)
	draw_line(at + Vector2(-18, -42), at + Vector2(18, -42), shell, 4.0, true)
	draw_line(at + Vector2(-18, 39), at + Vector2(18, 39), shell, 4.0, true)
	draw_line(at + Vector2(0, 42), at + Vector2(0, 51), shell, 2.2, true)
	_polygon(at + Vector2(0, 52), PackedVector2Array([Vector2(-2, -2), Vector2(2, -2), Vector2(4, 9), Vector2(-4, 9)]), shell)
	if voice <= Run.Voice.BELLS:
		Glyph.paint(self, voice, at, 1.10)
	else:
		_center_text(CAPTIONS[voice - Run.Voice.CLAPPER], at + Vector2(0, 13), main_font, 36,
			Color("#40241a") if lit else Color("#baa387") if rest else IVORY)

func _polygon(origin: Vector2, outline: PackedVector2Array, color: Color, scale_factor := 1.0) -> void:
	var shape := PackedVector2Array()
	for point in outline:
		shape.append(origin + point * scale_factor)
	draw_colored_polygon(shape, color)

func _center_text(content: String, at: Vector2, font: Font, text_size: int, color: Color) -> void:
	var width := font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	draw_string(font, at - Vector2(width * 0.5, 0), content, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, color)
