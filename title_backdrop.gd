extends Control

const CURTAINS := "res://assets/title-curtains.png"
const PERFORMER := "res://assets/title-performer.png"
const ORIGINAL := "res://assets/title-scene.jpg"
const CURTAIN_TRAVEL := Vector2(6.0, 4.0)
const FIGURE_TRAVEL := Vector2(16.0, 10.0)
const OVERSCAN := 1.06
const RESPONSE := 9.0

var track_pointer := false
var _curtains: TextureRect
var _figure: TextureRect
var _art_origin := Vector2.ZERO
var _offset := Vector2.ZERO
var _pointer_inside := true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	var curtains := _title_texture(CURTAINS)
	var performer := _title_texture(PERFORMER)
	if curtains != null and performer != null and curtains.get_size() == performer.get_size():
		var artwork_size := size * OVERSCAN
		_art_origin = (size - artwork_size) * 0.5
		_curtains = _add_layer(curtains, _art_origin, artwork_size)
		_figure = _add_layer(performer, _art_origin, artwork_size)
	else:
		var still := _title_texture(ORIGINAL)
		if still != null:
			_add_layer(still, Vector2.ZERO, size)

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.36, 0.61, 1.0])
	gradient.colors = PackedColorArray([Color("#0a1510e8"), Color("#101914c9"), Color("#10191429"), Color("#0c151012")])
	var shade := GradientTexture2D.new()
	shade.gradient = gradient
	shade.fill_from = Vector2(0, 0.5)
	shade.fill_to = Vector2(1, 0.5)
	_add_layer(shade, Vector2.ZERO, size).stretch_mode = TextureRect.STRETCH_SCALE

	get_window().mouse_entered.connect(func() -> void: _pointer_inside = true)
	get_window().mouse_exited.connect(func() -> void: _pointer_inside = false)
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()

func _title_texture(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null

func _add_layer(texture: Texture2D, origin: Vector2, extent: Vector2) -> TextureRect:
	var layer := TextureRect.new()
	layer.texture = texture
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	layer.position = origin
	layer.size = extent
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer

func _process(delta: float) -> void:
	var following := track_pointer and _pointer_inside and get_window().has_focus()
	_move_layers(get_local_mouse_position(), following, delta)

func _sync_visibility() -> void:
	var active := _figure != null and is_visible_in_tree()
	set_process(active)
	if not active and _figure != null:
		_move_layers(Vector2.ZERO, false, 1.0)

func _move_layers(pointer: Vector2, following: bool, delta: float) -> void:
	var target := Vector2.ZERO
	if following and Rect2(Vector2.ZERO, size).has_point(pointer):
		target = pointer / size * 2.0 - Vector2.ONE
	_offset = _offset.lerp(target, 1.0 - exp(-delta * RESPONSE))
	if _offset.distance_squared_to(target) < 0.000001:
		_offset = target
	_curtains.position = _art_origin + _offset * CURTAIN_TRAVEL
	_figure.position = _art_origin + _offset * FIGURE_TRAVEL
