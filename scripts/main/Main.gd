extends Node
## Raiz do jogo: alterna entre o menu principal e a cena do mundo.

const MainMenuScript := preload("res://scripts/ui/MainMenu.gd")
const WorldScript := preload("res://scripts/world/World.gd")

var _current: Node = null


func _ready() -> void:
	GameState.main_menu_requested.connect(show_main_menu)
	GameState.world_requested.connect(start_world)
	show_main_menu()


func show_main_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_swap(MainMenuScript.new())


func start_world() -> void:
	get_tree().paused = false
	_swap(WorldScript.new())


func _swap(next: Node) -> void:
	if _current != null and is_instance_valid(_current):
		_current.queue_free()
	_current = next
	add_child(next)
