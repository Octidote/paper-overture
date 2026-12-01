extends RefCounted

const VOLUME_KEYS := ["master", "music", "effects", "beat"]
const BUSES: Array[StringName] = [&"Master", &"Music", &"Effects", &"Beat"]
const FRAME_LIMITS := [0, 30, 60, 120]
const ACTIONS := ["up", "left", "down", "right", "attack", "pipa", "suona", "bells"]
const DEFAULT_KEYS := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_1, KEY_2, KEY_3]
const RESERVED_KEYS := [KEY_NONE, KEY_ESCAPE, KEY_TAB, KEY_BACKTAB, KEY_ENTER, KEY_KP_ENTER,
	KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]

var volumes: Array[int] = [100, 100, 100, 100]
var keys: Array[int] = []
var frame_limit := 0
var vsync := true

func _init() -> void:
	keys.assign(DEFAULT_KEYS)

func load_from(config: ConfigFile) -> void:
	for index in range(VOLUME_KEYS.size()):
		var key: String = VOLUME_KEYS[index]
		var default_level := volumes[1] if key == "beat" else 100
		var volume: Variant = config.get_value("audio", key, default_level)
		if volume is int:
			volumes[index] = clampi(volume, 0, 100)
	var limit: Variant = config.get_value("display", "frame_limit", 0)
	frame_limit = int(limit) if limit in FRAME_LIMITS else 0
	var saved_vsync: Variant = config.get_value("display", "vsync", true)
	vsync = saved_vsync if saved_vsync is bool else true
	var saved: Array[int] = []
	for index in range(ACTIONS.size()):
		var key: Variant = config.get_value("controls", ACTIONS[index], DEFAULT_KEYS[index])
		if not key is int or key in RESERVED_KEYS or key in saved or OS.get_keycode_string(key).is_empty():
			return
		saved.append(key)
	keys = saved

func write_to(config: ConfigFile) -> void:
	for index in range(VOLUME_KEYS.size()):
		config.set_value("audio", VOLUME_KEYS[index], volumes[index])
	config.set_value("display", "frame_limit", frame_limit)
	config.set_value("display", "vsync", vsync)
	for index in range(ACTIONS.size()):
		config.set_value("controls", ACTIONS[index], keys[index])

func apply_audio(muted: bool) -> void:
	for index in range(BUSES.size()):
		var bus := AudioServer.get_bus_index(BUSES[index])
		if bus < 0:
			bus = AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(bus, BUSES[index])
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, volumes[index] / 100.0)))
		AudioServer.set_bus_mute(bus, volumes[index] == 0 or (index == 0 and muted))

func apply_display() -> void:
	Engine.max_fps = frame_limit
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

func movement() -> Vector2:
	var horizontal := int(_held(3, KEY_RIGHT)) - int(_held(1, KEY_LEFT))
	var vertical := int(_held(2, KEY_DOWN)) - int(_held(0, KEY_UP))
	return Vector2(horizontal, vertical)

func _held(index: int, alternative: int) -> bool:
	return Input.is_physical_key_pressed(keys[index]) or Input.is_physical_key_pressed(alternative)

func key_label(index: int) -> String:
	return "空格" if keys[index] == KEY_SPACE else OS.get_keycode_string(keys[index])
