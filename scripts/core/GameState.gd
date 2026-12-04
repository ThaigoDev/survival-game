extends Node
## Autoload global: configurações, mapa de controles e navegação entre telas.

signal settings_changed
signal main_menu_requested
signal world_requested

const SETTINGS_PATH := "user://settings.cfg"

var settings: Dictionary = {
	"mouse_sensitivity": 0.12,
	"fov": 75.0,
	"view_distance": 260.0,
	"shadows": true,
	"quality": 1,  # 0 = baixa, 1 = média, 2 = alta
	"invert_y": false,
}

## Mundo que a próxima cena World deve abrir.
## Campos: id, name, seed, save (Dictionary vazio = mundo novo).
var pending_world: Dictionary = {}


func _ready() -> void:
	_setup_input_map()
	load_settings()


# --- Navegação -------------------------------------------------------------

func start_new_world(world_name: String, world_seed: int) -> void:
	var stamp := int(Time.get_unix_time_from_system())
	pending_world = {
		"id": "%d_%d" % [stamp, world_seed],
		"name": world_name,
		"seed": world_seed,
		"save": {},
	}
	world_requested.emit()


func load_saved_world(save: Dictionary) -> void:
	pending_world = {
		"id": str(save.get("id", "")),
		"name": str(save.get("name", "Ilha")),
		"seed": int(save.get("seed", 0)),
		"save": save,
	}
	world_requested.emit()


func go_to_main_menu() -> void:
	main_menu_requested.emit()


# --- Configurações ---------------------------------------------------------

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for key in settings.keys():
		settings[key] = cfg.get_value("settings", key, settings[key])


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in settings.keys():
		cfg.set_value("settings", key, settings[key])
	cfg.save(SETTINGS_PATH)
	settings_changed.emit()


# --- Controles -------------------------------------------------------------

func _setup_input_map() -> void:
	_add_keys("move_forward", [KEY_W, KEY_UP])
	_add_keys("move_back", [KEY_S, KEY_DOWN])
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("jump", [KEY_SPACE])
	_add_keys("sprint", [KEY_SHIFT])
	_add_keys("dive", [KEY_CTRL, KEY_C])
	_add_keys("interact", [KEY_E])
	_add_mouse("interact", MOUSE_BUTTON_LEFT)
	_add_keys("use_item", [KEY_F])
	_add_mouse("use_item", MOUSE_BUTTON_RIGHT)
	_add_keys("rotate_item", [KEY_R])
	_add_keys("inventory", [KEY_TAB, KEY_I])
	_add_keys("pause", [KEY_ESCAPE])
	var number_keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
	for i in number_keys.size():
		_add_keys("hotbar_%d" % (i + 1), [number_keys[i]])


func _add_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
