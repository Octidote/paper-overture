extends Control

const Boss = preload("res://curtain_boss.gd")
const BossArt = preload("res://curtain_boss_art.gd")
const FLOOR = preload("res://assets/boss-stage.png")
const MASK = preload("res://assets/boss-mask.png")
const BROCADE = preload("res://assets/boss-weave.png")
const FLOOR_CROP := Rect2(320, 324, 610, 176)
const PAPER := Color("#ffdfa5")
const INK := Color("#261b16")
const RED := Color("#b74331")
const RED_EDGE := Color("#ef9b73")
const JADE := Color("#73baa0")
const TITLES := ["躲开水袖", "躲开飞纸", "看到亮边再反击"]
const INSTRUCTIONS := [
	"红影定住后，走出红影。",
	"横移穿过空隙。也可以用音浪打散飞纸。",
	"亮边出现时，瞄准面具或铜扣，点左键或按 %s 出招。",
]

var page := 0
var caption_font: Font

static func draw_binding(sheet: Control) -> void:
	var height := sheet.size.y
	for side in [1.0, -1.0]:
		var edge_x := 1.5 if side > 0.0 else sheet.size.x - 1.5
		var hem := PackedVector2Array()
		var edge := PackedVector2Array()
		var uv := PackedVector2Array()
		for index in range(25):
			var t := index / 24.0
			var y := lerpf(6.0, height - 6.0, t)
			var width := 23.5 + 6.0 * sin(t * TAU * 2.0 + (0.0 if side > 0.0 else 0.85))
			width += 21.0 * (1.0 - smoothstep(0.0, 0.15, t))
			width += 14.0 * smoothstep(0.89, 1.0, t)
			hem.append(Vector2(edge_x + side * width, y))
			edge.append(Vector2(edge_x + side * (3.0 if index in [0, 24] else 0.0), y))
			uv.append(Vector2(lerpf(0.33, 0.54, t), 0.81))
		var band := hem.duplicate()
		for index in range(edge.size() - 1, -1, -1):
			band.append(edge[index])
			uv.append(Vector2(lerpf(0.33, 0.54, index / 24.0), 0.50))
		var seam_shadow := PackedVector2Array()
		var stitch := PackedVector2Array()
		for point in hem:
			seam_shadow.append(point + Vector2(side * 2.2, 0))
			stitch.append(point - Vector2(side * 4.2, 0))
		sheet.draw_polyline(seam_shadow, Color("#502c1c9e"), 4.0, true)
		sheet.draw_polygon(band, PackedColorArray([Color("#e8b298")]), uv, BROCADE)
		sheet.draw_polyline(hem, Color("#ac754c"), 1.4, true)
		sheet.draw_polyline(stitch, Color("#e1ae6b"), 1.2, true)
		if side > 0.0:
			var seal := Vector2(91, 51)
			var thread := PackedVector2Array([stitch[1], Vector2(51, 26), Vector2(62, 34), seal + Vector2(-19, -5)])
			sheet.draw_polyline(thread, Color("#8d573b"), 2.4, true)
			sheet.draw_polyline(thread, Color("#d7a66d"), 1.15, true)
			_draw_face_relief(sheet, seal)

static func _draw_face_relief(sheet: Control, at: Vector2) -> void:
	var outline := PackedVector2Array()
	var hollow := PackedVector2Array()
	for point: Vector2 in BossArt.MASK_EDGE:
		var offset := (point - Vector2(0.5, 0.5)) * Vector2(63, 64)
		outline.append(at + offset)
		hollow.append(at + offset * Vector2(0.65, 0.78) + Vector2(-1, 0))
	sheet.draw_colored_polygon(outline, Color("#e9c898"))
	sheet.draw_colored_polygon(hollow, Color("#937050"))
	outline.append(outline[0])
	hollow.append(hollow[0])
	sheet.draw_polyline(outline, Color("#826044"), 2.4, true)
	sheet.draw_polyline(hollow, Color("#ffe1ad"), 1.1, true)
	sheet.draw_polyline(PackedVector2Array([outline[0], outline[1], outline[2], outline[3]]),
		Color("#ffdfa8"), 2.1, true)
	sheet.draw_polyline(PackedVector2Array([at + Vector2(3, -22), at + Vector2(7, -10), at + Vector2(15, -4)]),
		Color("#6d4b36"), 1.3, true)

func _draw() -> void:
	var board := Rect2(Vector2.ZERO, size)
	draw_rect(board.grow(4), Color("#493025"))
	draw_texture_rect_region(FLOOR, board, FLOOR_CROP, Color("#acb7a8"))
	draw_rect(board, Color("#121e18"), false, 2.0)
	draw_rect(board.grow(-6), Color("#d3a36a6e"), false, 1.0)
	match page:
		0: _sweep()
		1: _papers()
		2: _counter()

func _sweep() -> void:
	var center := Vector2(size.x * 0.5, 56)
	var scale_by := Vector2(1.95, 1.02)
	var sweep := PackedVector2Array()
	for index in range(21):
		var angle := lerpf(-Boss.SWEEP_HALF_ANGLE, Boss.SWEEP_HALF_ANGLE, index / 20.0)
		sweep.append(center + Vector2.DOWN.rotated(angle) * (Boss.SWEEP_REACH + Boss.SLEEVE_RADIUS) * scale_by)
	var end_axis := Vector2.DOWN.rotated(Boss.SWEEP_HALF_ANGLE)
	for index in range(1, 11):
		var local := end_axis * Boss.SWEEP_REACH + end_axis.rotated(PI * index / 10.0) * Boss.SLEEVE_RADIUS
		sweep.append(center + local * scale_by)
	for index in range(19, -1, -1):
		var angle := lerpf(-Boss.SWEEP_HALF_ANGLE, Boss.SWEEP_HALF_ANGLE, index / 20.0)
		sweep.append(center + Vector2.DOWN.rotated(angle) * (Boss.SWEEP_REACH - Boss.SLEEVE_RADIUS) * scale_by)
	var start_axis := Vector2.DOWN.rotated(-Boss.SWEEP_HALF_ANGLE)
	for index in range(1, 10):
		var local := start_axis * Boss.SWEEP_REACH + start_axis.rotated(PI * (1.0 + index / 10.0)) * Boss.SLEEVE_RADIUS
		sweep.append(center + local * scale_by)
	draw_colored_polygon(sweep, Color(RED, 0.50))
	sweep.append(sweep[0])
	draw_polyline(sweep, RED_EDGE, 2.4, true)
	_mask(center, Vector2(40, 50))
	var start := center + Vector2(-18, 125)
	var safe := center + Vector2(115, 222)
	_player(start, 0.38)
	_arrow(start + Vector2(16, 5), safe - Vector2(23, 14), PAPER, 5.0)
	_player(safe)

func _papers() -> void:
	var origin := Vector2(size.x * 0.46, 51)
	for lane in range(-1, 2):
		var path := Vector2.DOWN.rotated(-Boss.PAPER_SPREAD * lane) * Vector2(1.76, 1.0)
		_arrow(origin + path * 27.0, origin + path * 244.0, Color(RED_EDGE, 0.78), 2.4)
		var at := origin + path * (132.0 + 25.0 * absf(lane))
		var side := path.normalized().orthogonal()
		var blade := PackedVector2Array([at - path * 18.0 + side * 10.0, at - path * 12.0 - side * 10.0,
			at + path * 18.0 - side * 7.0, at + path * 13.0 + side * 11.0])
		draw_colored_polygon(blade, RED)
		blade.append(blade[0])
		draw_polyline(blade, RED_EDGE, 2.0, true)
		draw_line(blade[0], blade[2], Color("#ffbc91"), 1.8, true)
	_mask(origin, Vector2(37, 46))
	var start := origin + Vector2(0, 195)
	var safe := start + Vector2(75, 0)
	_player(start, 0.38)
	_arrow(start + Vector2(13, 6), safe + Vector2(-8, 6), PAPER, 5.0)
	_player(safe)

func _counter() -> void:
	var height := 140.0
	var closed := Vector2(size.x / 6.0, height)
	var mask_at := Vector2(size.x * 0.5, height)
	var cuff := Vector2(size.x * (5.0 / 6.0), height)
	var mask_size := Vector2(86, 109)
	_mask(closed, mask_size, Color("#c6aaa0"))
	var fold := PackedVector2Array([closed + Vector2(-71, 12), closed + Vector2(-55, -36),
		closed + Vector2(53, -9), closed + Vector2(68, 7), closed + Vector2(47, 46),
		closed + Vector2(-42, 27)])
	draw_colored_polygon(fold, Color("#9a3c2e"))
	fold.append(fold[0])
	draw_polyline(fold, Color("#cb805b"), 2.5, true)
	draw_polyline(PackedVector2Array([closed + Vector2(-49, -16), closed + Vector2(-20, -9),
		closed + Vector2(12, 17), closed + Vector2(53, 24)]), Color("#702e25"), 3.0, true)
	_arrow(closed + Vector2(101, 0), mask_at + Vector2(-92, 0), PAPER, 3.6)
	_mask(mask_at, mask_size)
	var rim := PackedVector2Array()
	for point: Vector2 in BossArt.MASK_EDGE:
		rim.append(mask_at + (point - Vector2(0.5, 0.5)) * mask_size)
	rim.append(rim[0])
	_lit_edge(rim)
	draw_line(Vector2(size.x * 0.667, 72), Vector2(size.x * 0.667, 232), Color("#dcad6d44"), 1.0)
	var sleeve := PackedVector2Array([cuff + Vector2(-66, -23), cuff + Vector2(-25, -39),
		cuff + Vector2(45, -29), cuff + Vector2(71, -10), cuff + Vector2(58, 37), cuff + Vector2(-48, 30)])
	draw_colored_polygon(sleeve, RED.darkened(0.25))
	var clasp := PackedVector2Array()
	for point: Vector2 in BossArt.CUFF_EDGE:
		clasp.append(cuff + point * 3.05)
	draw_colored_polygon(clasp, Color("#76381f"))
	clasp.append(clasp[0])
	_lit_edge(clasp)
	draw_circle(cuff, 8.0, PAPER, true, -1, true)
	_caption("护袖挡住", closed.x)
	_caption("先打面具", mask_at.x)
	_caption("再打铜扣", cuff.x)

func _lit_edge(edge: PackedVector2Array) -> void:
	draw_polyline(edge, Color("#ffd08032"), 14.0, true)
	draw_polyline(edge, Color("#48281d"), 7.0, true)
	draw_polyline(edge, Color("#fff5da"), 3.5, true)

func _caption(line: String, x: float) -> void:
	draw_string(caption_font, Vector2(x - 90.0, 264), line, HORIZONTAL_ALIGNMENT_CENTER, 180, 25, PAPER)

func _mask(at: Vector2, extent: Vector2, tone := Color.WHITE) -> void:
	draw_texture_rect(MASK, Rect2(at - extent * 0.5, extent), false, tone)

func _arrow(from: Vector2, to: Vector2, tone: Color, width: float) -> void:
	var axis := from.direction_to(to)
	var head := to - axis * maxf(11.0, width * 3.7)
	var side := axis.orthogonal() * maxf(4.0, width * 1.7)
	draw_line(from, head, Color(INK, tone.a), width + 3.2, true)
	draw_line(from, head, tone, width, true)
	draw_colored_polygon(PackedVector2Array([to, head + side, head - side]), tone)

func _player(at: Vector2, opacity := 1.0) -> void:
	draw_circle(at, 14.5, Color(INK, opacity * 0.72), true, -1, true)
	var robe := PackedVector2Array([at + Vector2(-8, -22), at + Vector2(5, -23),
		at + Vector2(12, -6), at + Vector2(5, 1), at + Vector2(-13, -3)])
	draw_colored_polygon(robe, Color(JADE, opacity))
	robe.append(robe[0])
	draw_polyline(robe, Color(INK, opacity), 2.4, true)
	draw_circle(at + Vector2(0, -29), 8.7, Color(INK, opacity), true, -1, true)
	draw_circle(at + Vector2(2.4, -27), 5.6, Color(PAPER, opacity), true, -1, true)
	draw_line(at + Vector2(2, -15), at + Vector2(12, -23), Color(PAPER, opacity), 4.6, true)
