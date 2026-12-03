extends SubViewport

const Escort = preload("res://escort_run.gd")
const Gate = preload("res://town_gate.gd")
const Rehearsal = preload("res://town_rehearsal.gd")
const ForestProjection = preload("res://forest_projection.gd")
const MATERIAL = preload("res://town_material.gdshader")
const GRAIN = preload("res://assets/escort-terrain.png")
const SIGN_FONT = preload("res://assets/title.woff2")
const FRAME := Vector2i(1250, 780)
const GATE_LAYER := 2

enum House { HOME, TEA, INN }

var footprints: Array[PackedVector2Array] = []
var porch_lights: Array[Vector2] = []
var rehearsal_layout := false
var _camera := Camera3D.new()
var _foreground := SubViewport.new()
var _foreground_camera := Camera3D.new()
var _view_center := Vector2.INF
var _unit_box := BoxMesh.new()
var _box_builders: Dictionary[Material, SurfaceTool] = {}
var _gate_mesh := false
var _wood: Material
var _shadowed_wood: Material
var _roof_tile: Material
var _stone: Material
var _plaster: Material
var _door: Material
var _light: Material
var _brass: Material
var _slate: Material
var _old_tiles: Material
var _old_wall: Material
var _dim_window: Material
var _canvas_cloth: Material
var _red_cloth: Material
var _red_fold: Material

static func origin() -> Vector2:
	return Escort.gate_origin()

static func behind_gate(foot: Vector2) -> bool:
	return Gate.local_point(foot, origin()).y < 0.0

func gate_texture() -> ViewportTexture:
	return _foreground.get_texture()

func gate_in_view() -> bool:
	return absf(_view_center.x) < 930.0

func _ready() -> void:
	size = FRAME
	transparent_bg = true
	own_world_3d = true
	gui_disable_input = true
	render_target_update_mode = UPDATE_DISABLED
	msaa_3d = MSAA_2X
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.size = FRAME.y
	_camera.far = 3000.0
	add_child(_camera)
	_camera.make_current()
	_foreground.size = FRAME
	_foreground.transparent_bg = true
	_foreground.gui_disable_input = true
	_foreground.msaa_3d = msaa_3d
	_foreground.render_target_update_mode = UPDATE_DISABLED
	add_child(_foreground)
	_foreground.world_3d = find_world_3d()
	_foreground_camera.projection = _camera.projection
	_foreground_camera.keep_aspect = _camera.keep_aspect
	_foreground_camera.size = _camera.size
	_foreground_camera.far = _camera.far
	_foreground_camera.cull_mask = GATE_LAYER
	_foreground.add_child(_foreground_camera)
	_foreground_camera.make_current()
	_wood = _paper_material(Color("#854d39"), 1)
	_shadowed_wood = _paper_material(Color("#483b30"), 1)
	_roof_tile = _paper_material(Color("#50534a"), 2)
	_stone = _paper_material(Color("#80785d"), 3)
	_plaster = _paper_material(Color("#ad8e63"), 0)
	_door = _paper_material(Color("#393328"), 1)
	_light = _paper_material(Color("#d0944a"), 4)
	_brass = _paper_material(Color("#bd985f"), 1)
	_slate = _paper_material(Color("#495653"), 5)
	_old_tiles = _paper_material(Color("#59605b"), 5)
	_old_wall = _paper_material(Color("#8a806b"), 0)
	_dim_window = _paper_material(Color("#735c43"), 4)
	_canvas_cloth = _paper_material(Color("#c3a070"), 0)
	_red_cloth = _paper_material(Color("#aa4d37"), 0)
	_red_fold = _paper_material(Color("#773829"), 0)
	_build()
	_flush_boxes()

func _flush_boxes() -> void:
	var solids := _group(Vector2.ZERO, 0.0)
	for material in _box_builders:
		_mesh(solids, _box_builders[material].commit(), material)
	_box_builders.clear()

func follow(view: ForestProjection) -> void:
	var center := view.to_world(Vector2(FRAME) * 0.5) - origin()
	if center.is_equal_approx(_view_center):
		return
	_view_center = center
	var target := Vector3(center.x, 0.0, center.y)
	var rise := ForestProjection.STRETCH.y
	_camera.position = target + Vector3(0.0, rise, sqrt(1.0 - rise * rise)) * 1300.0
	_camera.look_at(target)
	if gate_in_view():
		_foreground_camera.transform = _camera.transform
		_foreground.render_target_update_mode = UPDATE_ONCE
	render_target_update_mode = UPDATE_ONCE

func _paper_material(tone: Color, pattern: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = MATERIAL
	material.set_shader_parameter("paper_color", tone)
	material.set_shader_parameter("surface", pattern)
	material.set_shader_parameter("grain", GRAIN)
	return material

func _build() -> void:
	var gate := _group(Vector2.ZERO, Gate.YAW)
	_gate_mesh = true
	for side: float in [-1.0, 1.0]:
		var pillar := Vector2(side * Gate.PILLAR_X, Gate.PILLAR.get_center().y)
		_base(gate, pillar, Gate.PILLAR.size, 12.0)
		_box(gate, Vector3(pillar.x, 82, pillar.y), Vector3(22, 142, 24), _wood)
		_box(gate, Vector3(pillar.x, 148, pillar.y), Vector3(34, 13, 35), _shadowed_wood)
		_box(gate, Vector3(pillar.x, 157, pillar.y), Vector3(43, 8, 44), _wood)
		_hanging_lamp(gate, Vector3(pillar.x * 0.81, 112, 25))
	_box(gate, Vector3(0, 145, 0), Vector3(227, 14, 44), _wood)
	_box(gate, Vector3(0, 162, 0), Vector3(219, 20, 53), _shadowed_wood)
	_box(gate, Vector3(0, 160, 29), Vector3(109, 22, 5), _brass)
	_box(gate, Vector3(0, 160, 32), Vector3(102, 15, 4), _wood)
	_roof(gate, 260.0, 83.0, 176.0, 35.0)
	for side: float in [-1.0, 1.0]:
		var wing := side * Gate.WING_X
		_base(gate, Vector2(wing, 0), Gate.WING.size, 11.0)
		_box(gate, Vector3(wing, 31, 0), Vector3(171, 45, 34), _plaster)
		_roof(gate, 177, 49, 55, 13, wing)
		_box(gate, Vector3(side * Gate.END_X, 36, 0), Vector3(Gate.END_POST.size.x, 65, Gate.END_POST.size.y), _stone)
	_flush_boxes()
	_gate_mesh = false
	_base(gate, Vector2(0, 25), Vector2(158, 11), 2.0)

	_house(Vector2(232, -114), 149.0, 96.0, 75.0, 0.0, House.TEA)
	_house(Vector2(382, -132), 133.0, 99.0, 61.0, 0.0)
	_house(Vector2(505, -125), 111.0, 79.0, 55.0, 0.0)
	_house(Vector2(656, -205), 136.0, 79.0, 67.0, -0.12)
	_house(Vector2(760, -205), 94.0, 67.0, 51.0, 0.0)
	var court := Vector2(0, 157.0) if rehearsal_layout else Vector2.ZERO
	_house(Vector2(361, 255) + court, 183.0, 103.0, 123.0, PI + 0.26,
		House.HOME if rehearsal_layout else House.INN)
	_house(Vector2(529, 247) + court, 143.0, 88.0, 66.0, PI)
	_house(Vector2(654, 249) + court, 107.0, 79.0, 55.0, PI)
	if rehearsal_layout:
		_build_rehearsal_street()

func _build_rehearsal_street() -> void:
	var facades := [Vector4(970, 145, 87, 119), Vector4(1140, 164, 107, 78),
		Vector4(1300, 124, 79, 63), Vector4(1495, 143, 98, 79), Vector4(1660, 138, 92, 63),
		Vector4(1828, 145, 93, 86), Vector4(2055, 139, 92, 74), Vector4(2212, 133, 96, 66),
		Vector4(2470, 163, 103, 89), Vector4(2600, 108, 80, 60), Vector4(2800, 157, 90, 89)]
	for index in range(facades.size()):
		var shape: Vector4 = facades[index]
		var near := index in [1, 3, 5, 7, 10]
		var street_y := Rehearsal.street_y(Escort.GATE + shape.x)
		var y := street_y + 295.0 if near else street_y - 148.0
		_house(Vector2(shape.x, y), shape.y, shape.z, shape.w, PI if near else 0.0,
			House.INN if index == 0 else House.HOME)
	_build_lantern_square()

func _build_lantern_square() -> void:
	var stage: Vector2 = Rehearsal.VENUES[Rehearsal.Venue.STAGE] - origin()
	_square_eaves(stage + Vector2(-237, -151), 112.0, 75.0, -0.10, [-32.0, 32.0], [9.0])
	_square_eaves(stage + Vector2(284, -112), 156.0, 88.0, 0.13, [-56.0, 0.0, 56.0], [-31.0, 34.0])
	var landing := _group(stage, 0.0)
	_base(landing, Vector2(0, 86), Vector2(164, 31), 7.0)
	_base(landing, Vector2(0, 74), Vector2(126, 25), 15.0)
	_box(landing, Vector3(0, 14.0, 86.5), Vector3(127, 2.0, 3.0), _old_wall)
	_box(landing, Vector3(0, 6.0, 101.5), Vector3(165, 2.0, 3.2), _old_wall)
	for x: float in [-43.0, -12.0, 33.0]:
		_box(landing, Vector3(x, 7.02, 95.0), Vector3(1.4, 0.05, 11.0), _shadowed_wood)
	for x: float in [-29.0, 24.0]:
		_box(landing, Vector3(x, 15.02, 79.8), Vector3(1.4, 0.05, 11.0), _shadowed_wood)

func _square_eaves(at: Vector2, width: float, height: float, yaw: float, posts: Array[float], lamps: Array[float]) -> void:
	var porch := _group(at, yaw)
	_base(porch, Vector2(0, 0), Vector2(width - 7, 61), 6.0)
	_box(porch, Vector3(0, 14, -24), Vector3(width - 14, 16, 9), _stone)
	_box(porch, Vector3(0, height - 9, 20), Vector3(width - 9, 10, 9), _shadowed_wood)
	_box(porch, Vector3(0, height - 5, -20), Vector3(width - 9, 9, 8), _wood)
	for x in posts:
		for z: float in [-18.0, 20.0]:
			_box(porch, Vector3(x, 8.5, z), Vector3(16, 9, 15), _stone)
			_box(porch, Vector3(x, (height + 10.0) * 0.5, z), Vector3(8, height - 17, 8), _wood)
			_box(porch, Vector3(x, height - 16.0, z), Vector3(15, 6, 12), _shadowed_wood)
	_roof(porch, width, 68.0, height, 19.0, 0.0, 0.0, _slate)
	for x in lamps:
		var y := height - 29.0
		_box(porch, Vector3(x, height - 12.0, 25), Vector3(2, 19, 2), _shadowed_wood)
		_hanging_lamp(porch, Vector3(x, y, 25), 1.38)
		_porch_pool(porch, Vector3(x, 0, 47))

func _group(at: Vector2, yaw: float) -> Node3D:
	var group := Node3D.new()
	add_child(group)
	group.position = Vector3(at.x, 0, at.y)
	group.rotation.y = yaw
	return group

func _mesh(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.layers = GATE_LAYER if _gate_mesh else 1
	piece.position = at
	parent.add_child(piece)
	return piece

func _box(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material) -> void:
	# Batch frames, walls and steps by surface instead of rendering each timber separately.
	if not _box_builders.has(material):
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		_box_builders[material] = builder
	var placement := parent.global_transform * Transform3D(Basis.from_scale(dimensions), at)
	_box_builders[material].append_from(_unit_box, 0, placement)

func _base(parent: Node3D, at: Vector2, dimensions: Vector2, height: float) -> void:
	_box(parent, Vector3(at.x, height * 0.5, at.y), Vector3(dimensions.x, height, dimensions.y), _stone)
	var footprint := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var point := at + dimensions * corner * 0.5
		var world := parent.transform * Vector3(point.x, 0, point.y)
		footprint.append(Vector2(world.x, world.z) + origin())
	footprints.append(footprint)

func _house(at: Vector2, width: float, depth: float, wall_height: float, yaw: float, style: House = House.HOME) -> void:
	var house := _group(at, yaw)
	var front := depth * 0.5
	var wall := _old_wall if style == House.HOME else _plaster
	var timber := _shadowed_wood if style == House.HOME else _wood
	_base(house, Vector2.ZERO, Vector2(width + 11, depth + 10), 10.0)
	_base(house, Vector2(0, front + 11), Vector2(61, 20), 5.0)
	if style == House.TEA:
		var wing := width * 0.19
		for side: float in [-1.0, 1.0]:
			_box(house, Vector3(side * (width - wing) * 0.5, wall_height * 0.5 + 5.0, 0),
				Vector3(wing, wall_height - 10.0, depth), wall)
		_box(house, Vector3(0, wall_height * 0.5 + 5.0, -front + 6.0),
			Vector3(width - wing, wall_height - 10.0, 12), wall)
		_tea_shop(house, width, front)
	else:
		_box(house, Vector3(0, wall_height * 0.5 + 5.0, 0), Vector3(width, wall_height - 10.0, depth), wall)
		_door_frame(house, front)
	for side: float in [-1.0, 1.0]:
		for face: float in [-1.0, 1.0]:
			_box(house, Vector3(side * (width * 0.5 - 3.5), wall_height * 0.5 + 5, face * (front - 3)),
				Vector3(8, wall_height - 10, 8), timber)
		if style == House.HOME:
			_window(house, side * width * 0.27, 34, front + 1.5, 24, 25, 0.0,
				_dim_window if side < 0.0 else _door)
			_window(house, side * width * 0.25, 33, front + 1.5, 21, 22, PI,
				_dim_window if side > 0.0 else _door)
	_box(house, Vector3(0, wall_height - 5, 0), Vector3(width + 7, 11, depth + 8), _shadowed_wood)
	var tall := wall_height > 100.0
	var tile := _slate if style != House.HOME or posmod(roundi(at.x), 3) == 0 else _old_tiles
	var rise := 37.0 if tall else 20.0 + float(posmod(roundi(at.x), 5)) * 2.0
	if style == House.INN:
		_inn(house, width, depth, wall_height, yaw)
	_gables(house, width, depth, wall_height, rise)
	var overhang := 15.0 if style == House.HOME else 19.0
	_roof(house, width + overhang, depth + 28.0, wall_height, rise, 0.0, 0.0, tile)

func _door_frame(house: Node3D, front: float) -> void:
	_box(house, Vector3(0, 33, front + 1.1), Vector3(32, 48, 3), _door)
	_box(house, Vector3(0, 54, front + 2.8), Vector3(41, 7, 5), _wood)
	for side: float in [-1.0, 1.0]:
		_box(house, Vector3(side * 17, 34, front + 3), Vector3(5, 48, 5), _wood)

func _tea_shop(house: Node3D, width: float, front: float) -> void:
	var counter_width := width * 0.65
	_box(house, Vector3(0, 34, front - 19), Vector3(counter_width, 50, 5), _door)
	for shelf: float in [28.0, 42.0]:
		_box(house, Vector3(0, shelf, front - 10), Vector3(counter_width - 9, 3, 17), _wood)
	_box(house, Vector3(0, 19, front + 13), Vector3(counter_width - 7, 18, 15), _shadowed_wood)
	_box(house, Vector3(0, 30, front + 13), Vector3(counter_width + 9, 5, 21), _wood)
	_box(house, Vector3(0, 33, front + 23), Vector3(counter_width + 7, 1.8, 2), _brass)
	for offset: float in [-21.0, -7.0, 13.0]:
		_teapot(house, Vector3(offset, 37, front + 17))
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for panel in range(6):
		var left := -58.0 + panel * 116.0 / 6.0
		var right := left + 116.0 / 6.0
		var hem_left := 57.0 + cos(panel * 2.4) * 1.6
		var hem_right := 57.0 + cos((panel + 1) * 2.4) * 1.6
		var a := Vector3(left, 72, front - 1)
		var b := Vector3(right, 72, front - 1)
		var c := Vector3(right, hem_right, front + 25)
		var d := Vector3(left, hem_left, front + 25)
		_quad(cloth, [a, b, c, d], Vector3(0, 0.82, 0.57))
		_quad(cloth, [d, c, c - Vector3(0, 5, 0), d - Vector3(0, 5, 0)], Vector3.BACK)
	_mesh(house, cloth.commit(), _canvas_cloth)
	for side: float in [-1.0, 1.0]:
		_box(house, Vector3(side * 56, 30, front + 21), Vector3(4, 55, 4), _wood)
	_hanging_lamp(house, Vector3(47, 45, front + 24), 1.23)
	_sign(house, Vector3(-40, 45, front + 25.5), "茶", 0.0)
	_porch_pool(house, Vector3(21, 0, front + 30))

func _teapot(house: Node3D, at: Vector3) -> void:
	var pot := CylinderMesh.new()
	pot.top_radius = 3.7
	pot.bottom_radius = 4.3
	pot.height = 6.1
	pot.radial_segments = 8
	_mesh(house, pot, _brass, at)
	_box(house, at + Vector3(0, 3.5, 0), Vector3(4.2, 1.7, 4.1), _canvas_cloth)
	_box(house, at + Vector3(4.7, 0.8, 0), Vector3(3.8, 2.1, 2), _brass)
	_box(house, at + Vector3(-4.5, 0.4, 0), Vector3(1.2, 4.5, 3.4), _shadowed_wood)

func _inn(house: Node3D, width: float, depth: float, wall_height: float, yaw: float) -> void:
	var facade := Node3D.new()
	house.add_child(facade)
	if cos(yaw) < 0.0:
		facade.rotation.y = PI
	var front := depth * 0.5
	if facade.rotation.y != 0.0:
		_door_frame(facade, front)
	_box(house, Vector3(0, wall_height * 0.58, 0), Vector3(width + 7, 7, depth + 6), _wood)
	var upper := wall_height - 26.0
	_window(facade, -width * 0.25, upper, front + 2.0, 37, 23, 0.0, _light)
	_window(facade, width * 0.24, upper, front + 2.0, 34, 22, 0.0, _dim_window)
	for side: float in [-1.0, 1.0]:
		_window(facade, side * width * 0.31, 34, front + 1.5, 25, 25, 0.0, _dim_window)
		_box(facade, Vector3(side * (width * 0.39), 33, front + 12), Vector3(7, 54, 7), _wood)
		_hanging_lamp(facade, Vector3(side * width * 0.30, 50, front + 25), 1.25)
	_roof(facade, width + 16.0, 40.0, 64.0, 11.0, 0.0, front + 11.0, _slate)
	_sign(facade, Vector3(0, 59, front + 30.5), "客棧", 0.0)
	var curtain := SurfaceTool.new()
	curtain.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var x := side * 34.0
		_quad(curtain, [Vector3(0, 49, front + 15), Vector3(x, 51, front + 14),
			Vector3(x, 32, front + 17), Vector3(side * 9, 36, front + 19)], Vector3.BACK)
	_mesh(facade, curtain.commit(), _red_cloth)
	for side: float in [-1.0, 1.0]:
		_box(facade, Vector3(side * 26, 44, front + 17.5), Vector3(3, 13, 2), _red_fold)
		_porch_pool(facade, Vector3(side * width * 0.27, 0, front + 35))

func _porch_pool(house: Node3D, local_at: Vector3) -> void:
	var world := house.to_global(local_at)
	porch_lights.append(Vector2(world.x, world.z) + origin())

func _window(parent: Node3D, across: float, height: float, forward: float, width: float, tall: float, yaw: float, glass: Material) -> void:
	var face := Node3D.new()
	parent.add_child(face)
	face.position = Vector3(across, height, forward).rotated(Vector3.UP, yaw)
	face.rotation.y = yaw
	_box(face, Vector3.ZERO, Vector3(width + 6, tall + 6, 5), _shadowed_wood)
	_box(face, Vector3(0, 0, 2.7), Vector3(width, tall, 2.0), glass)
	for bar: float in [-0.25, 0.0, 0.25]:
		_box(face, Vector3(width * bar, 0, 4), Vector3(1.8, tall, 1.5), _wood)
	_box(face, Vector3(0, tall * 0.24, 4), Vector3(width, 2.3, 1.5), _wood)

func _hanging_lamp(parent: Node3D, at: Vector3, scale_factor := 1.0) -> void:
	var mesh := CylinderMesh.new()
	mesh.height = 14.0 * scale_factor
	mesh.top_radius = 5.0 * scale_factor
	mesh.bottom_radius = 4.4 * scale_factor
	mesh.radial_segments = 8
	_mesh(parent, mesh, _light, at)
	_box(parent, at + Vector3(0, 9 * scale_factor, 0), Vector3(3, 7, 3), _shadowed_wood)

func _sign(parent: Node3D, at: Vector3, caption: String, yaw: float) -> void:
	_box(parent, at, Vector3(35, 15, 5), _shadowed_wood)
	var label := Label3D.new()
	label.font = SIGN_FONT
	label.font_size = 36
	label.pixel_size = 0.32
	label.outline_size = 0
	label.modulate = Color("#d0a771")
	label.position = at + Vector3(0, 0, 3.1).rotated(Vector3.UP, yaw)
	label.rotation.y = yaw
	parent.add_child(label)

func _roof(parent: Node3D, width: float, depth: float, eaves: float, rise: float, x := 0.0, z := 0.0, tile: Material = null) -> void:
	var tile_material := _roof_tile if tile == null else tile
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cuts := [-1.0, -0.78, -0.45, -0.17, 0.0, 0.17, 0.45, 0.78, 1.0]
	var ends := [-1.0, -0.79, 0.79, 1.0]
	for row in range(cuts.size() - 1):
		for column in range(ends.size() - 1):
			var a := _roof_point(ends[column], cuts[row], width, depth, rise)
			var b := _roof_point(ends[column + 1], cuts[row], width, depth, rise)
			var c := _roof_point(ends[column + 1], cuts[row + 1], width, depth, rise)
			var d := _roof_point(ends[column], cuts[row + 1], width, depth, rise)
			_quad(tool, [a, b, c, d], (d - a).cross(b - a).normalized())
	_mesh(parent, tool.commit(), tile_material, Vector3(x, eaves, z))
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var thickness := Vector3(0, -4, 0)
	for side: float in [-1.0, 1.0]:
		for column in range(ends.size() - 1):
			var a := _roof_point(ends[column], side, width, depth, rise)
			var b := _roof_point(ends[column + 1], side, width, depth, rise)
			_quad(trim, [a, b, b + thickness, a + thickness], Vector3(0, 0, side))
		for row in range(cuts.size() - 1):
			var a := _roof_point(side, cuts[row], width, depth, rise)
			var b := _roof_point(side, cuts[row + 1], width, depth, rise)
			_quad(trim, [a, b, b + thickness, a + thickness], Vector3(side, 0, 0))
		var tip := Vector3(x + side * (width * 0.5 - 2), eaves + rise + 5, z)
		_box(parent, tip, Vector3(7, 11, 7), tile_material)
	_mesh(parent, trim.commit(), _shadowed_wood, Vector3(x, eaves, z))
	_box(parent, Vector3(x, eaves + rise + 1, z), Vector3(width - 5, 6, 8), tile_material)

func _gables(parent: Node3D, width: float, depth: float, eaves: float, rise: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var x := side * width * 0.5
		for index in range(6):
			var z0 := depth * (float(index) / 6.0 - 0.5)
			var z1 := z0 + depth / 6.0
			var y0 := rise * (1.0 - pow(absf(z0) / (depth * 0.5 + 15.0), 0.72))
			var y1 := rise * (1.0 - pow(absf(z1) / (depth * 0.5 + 15.0), 0.72))
			_quad(tool, [Vector3(x, eaves + y0, z0), Vector3(x, eaves + y1, z1),
				Vector3(x, eaves - 0.5, z1), Vector3(x, eaves - 0.5, z0)], Vector3(side, 0, 0))
	_mesh(parent, tool.commit(), _wood)

func _roof_point(x: float, z: float, width: float, depth: float, rise: float) -> Vector3:
	var slant := clampf(absf(z), 0.0, 1.0)
	var height := rise * (1.0 - pow(slant, 0.72))
	height += 16.0 * pow(absf(x), 8.0) * pow(slant, 2.5)
	return Vector3(x * width * 0.5, height, z * depth * 0.5)

func _quad(tool: SurfaceTool, points: Array[Vector3], normal: Vector3) -> void:
	for index in [0, 1, 2, 0, 2, 3]:
		var point := points[index]
		tool.set_normal(normal)
		tool.set_uv(Vector2(point.x / 9.0, point.z / 8.0))
		tool.add_vertex(point)
