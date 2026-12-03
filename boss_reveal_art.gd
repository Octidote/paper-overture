extends RefCounted

const Run = preload("res://curtain_boss.gd")
const WEAVE = preload("res://assets/boss-weave.png")
const SIZE := Vector2(1250, 780)
const CENTER := SIZE.x * 0.5
const REACH_AT := 0.11
const GRIP_AT := 0.29
const WHITE_AT := 0.54
const GRIP_ROWS := [206.0, 216.0]
const ROWS := [0.0, 60.0, 132.0, 176.0, 206.0, 216.0, 252.0, 296.0,
	364.0, 446.0, 526.0, 603.0, 683.0, 736.0, SIZE.y]
const COLUMNS := 14
const SILK := Color("#a46b62")
const SKIN := Color("#e3be8e")

static var _indices := _mesh_indices()
static var _parked: Array[Dictionary] = []

static func arm_weight(age: float) -> float:
	return smoothstep(REACH_AT, GRIP_AT, age)

static func grip(side: int, age: float) -> Vector2:
	var y: float = GRIP_ROWS[side]
	return Vector2(_edge_x(side, y, age), y)

static func wrist(side: int, age: float, rest: Vector2) -> Vector2:
	var taken := grip(side, minf(age, Run.CURTAIN_RELEASE_TIME))
	taken += Vector2(9.0 if side == 0 else -9.0, 10.0)
	return rest.lerp(taken, arm_weight(age)).lerp(rail_wrist(side), rail_weight(age))

static func rail_wrist(side: int) -> Vector2:
	return Vector2(CENTER - 92.0 if side == 0 else CENTER + 92.0, 244.0)

static func rail_weight(age: float) -> float:
	return smoothstep(Run.CURTAIN_RELEASE_TIME, 1.40, age)

static func mask_light(age: float) -> float:
	return smoothstep(GRIP_AT, 0.49, age) * (1.0 - smoothstep(0.87, 1.18, age))

static func _settle(age: float) -> float:
	var travel := clampf(inverse_lerp(Run.CURTAIN_RELEASE_TIME, 1.39, age), 0.0, 1.0)
	return 1.0 - pow(1.0 - travel, 2.35)

static func _bundle_width(y: float) -> float:
	var tie := 1.0 - smoothstep(25.0, 310.0, absf(y - 526.0))
	return 53.0 - tie * 26.0 + 2.0 * sin(y * 0.023)

static func _edge_x(side: int, y: float, age: float) -> float:
	var narrow := smoothstep(GRIP_AT, WHITE_AT, age)
	var pull := smoothstep(Run.CURTAIN_PULL_TIME, Run.CURTAIN_RELEASE_TIME, age)
	var upper := 1.0 - smoothstep(221.0, 347.0, y)
	var lead := lerpf(38.0, 31.0, smoothstep(0.0, 205.0, 205.0 - y))
	var gap := narrow * upper * lead + pull * lerpf(41.0, 76.0, upper)
	var after_release := clampf(inverse_lerp(Run.CURTAIN_RELEASE_TIME, 1.39, age), 0.0, 1.0)
	var trailing := sin(PI * after_release) * smoothstep(210.0, 700.0, y) * 105.0
	var width := lerpf(CENTER + 1.0 - gap, _bundle_width(y), _settle(age)) + trailing
	return width if side == 0 else SIZE.x - width

static func _mesh_indices() -> PackedInt32Array:
	var indices := PackedInt32Array()
	var stride := COLUMNS + 1
	for row in range(ROWS.size() - 1):
		for column in range(COLUMNS):
			var i := row * stride + column
			indices.append_array([i, i + 1, i + stride, i + 1, i + stride + 1, i + stride])
	return indices

static func _panel(side: int, age: float, opacity: float) -> Dictionary:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var hem := PackedVector2Array()
	var fold := lerpf(0.19, 0.62, smoothstep(GRIP_AT, 1.18, age))
	var on_pull := sin(PI * smoothstep(Run.CURTAIN_PULL_TIME, 1.26, age))
	var outer := 0.0 if side == 0 else SIZE.x
	for y: float in ROWS:
		var inner := _edge_x(side, y, age)
		hem.append(Vector2(inner, y))
		for column in range(COLUMNS + 1):
			var u := float(column) / COLUMNS
			var rib := sin(float(column) * PI * 0.5)
			var bend := u + 0.17 * fold * rib * u * (1.0 - u)
			var dart := sin(y * 0.014) * sin(u * PI) * on_pull * 27.0
			var x := lerpf(outer, inner, bend)
			vertices.append(Vector2(x, y + dart * sin(y / SIZE.y * PI)))
			uv.append(Vector2(u * 0.5 if side == 0 else 1.0 - u * 0.5, y / SIZE.y))
			var light := 1.0 - fold * (0.54 - 0.46 * rib)
			var gleam := maxf(0.0, rib) * on_pull * (1.0 - absf(u - 0.64)) * 0.14
			colors.append(Color(SILK.r * (light + gleam), SILK.g * (light + gleam * 0.67),
				SILK.b * (light + gleam * 0.38), opacity))
	return {"vertices": vertices, "colors": colors, "uv": uv, "hem": hem}

static func curtain(canvas: Node2D, age: float, opacity := 1.0) -> void:
	if age >= Run.INTRO_TIME and _parked.is_empty():
		for side in range(2):
			_parked.append(_panel(side, Run.INTRO_TIME, 1.0))
	for side in range(2):
		var panel: Dictionary = _parked[side] if age >= Run.INTRO_TIME else _panel(side, age, opacity)
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), _indices, panel.vertices,
			panel.colors, panel.uv, PackedInt32Array(), PackedFloat32Array(), WEAVE.get_rid())
		canvas.draw_polyline(panel.hem, Color(Color("#3b1b18"), opacity), 6.0, true)
		canvas.draw_polyline(panel.hem, Color(Color("#b68355"), opacity), 1.6, true)
		var tied := smoothstep(1.23, 1.40, age) * opacity
		if tied > 0.0:
			_tie(canvas, side, tied)

static func _tie(canvas: Node2D, side: int, opacity: float) -> void:
	var outer := 0.0 if side == 0 else SIZE.x
	var inc := 1.0 if side == 0 else -1.0
	var cord := PackedVector2Array([Vector2(outer, 518), Vector2(outer + inc * 11, 526),
		Vector2(outer + inc * 23, 529), Vector2(outer + inc * 19, 541), Vector2(outer + inc * 21, 551)])
	canvas.draw_polyline(cord, Color(Color("#3d2318"), opacity), 4.0, true)
	canvas.draw_polyline(cord, Color(Color("#b88851"), opacity), 1.5, true)

static func down_normal(axis: Vector2) -> Vector2:
	var down := axis.orthogonal()
	if down.y < 0.0:
		down = -down
	return down

static func elbow(shoulder: Vector2, cuff: Vector2) -> Vector2:
	var reach := shoulder.distance_to(cuff) * 0.5
	return shoulder.lerp(cuff, 0.5) + down_normal(shoulder.direction_to(cuff)) * sqrt(maxf(0.0, 38.0 * 38.0 - reach * reach))

static func draw_palm(canvas: Node2D, side: int, joint: Vector2, cuff: Vector2, resting: float, opacity: float, tone: Color) -> void:
	var axis := joint.direction_to(cuff)
	var rim := axis.orthogonal() * 8.5
	canvas.draw_line(cuff - rim, cuff + rim, Color(Color("#ab7044") * tone, opacity), 4.2, true)
	canvas.draw_line(cuff - rim, cuff + rim, Color(Color("#d0a765") * tone, opacity), 1.4, true)
	var toward := -1.0 if side == 0 else 1.0
	var palm := PackedVector2Array()
	for point: Vector2 in [Vector2(-4, 3), Vector2(3, 4), Vector2(9, -4),
		Vector2(8, -9), Vector2(3, -8), Vector2(-3, -1)]:
		palm.append(cuff + Vector2(point.x * toward, point.y).rotated(toward * 0.63 * resting))
	canvas.draw_colored_polygon(palm, Color(SKIN * tone, opacity))

static func fingers(canvas: Node2D, age: float) -> void:
	if age >= Run.CURTAIN_RELEASE_TIME:
		return
	var opacity := smoothstep(REACH_AT, 0.24, age)
	if opacity <= 0.0:
		return
	for side in range(2):
		var center := grip(side, age)
		var toward := -1.0 if side == 0 else 1.0
		for index in range(4):
			var joint := center + Vector2(toward * 1.2, -6.5 + float(index) * 3.9)
			var length := [7.0, 9.3, 8.5, 5.7][index] as float
			var tip := joint + Vector2(toward * length, 1.2 + opacity * 0.8)
			var line := PackedVector2Array([joint - Vector2(toward * 1.8, -1.0),
				joint + Vector2(toward * 3.2, -1.0), tip])
			canvas.draw_polyline(line, Color(Color("#693921"), opacity), 4.7, true)
			canvas.draw_polyline(line, Color(SKIN, opacity), 2.9, true)
