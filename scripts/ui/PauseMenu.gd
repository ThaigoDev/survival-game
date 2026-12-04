class_name PauseMenu
extends CanvasLayer
## Menu de pausa: continuar, salvar, configurações, ver/copiar a Seed e voltar ao menu.

var world: GameWorld
var _main_box: VBoxContainer
var _settings: SettingsPanel
var _status: Label


func setup(p_world: GameWorld) -> void:
	world = p_world
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.04, 0.6)
	root.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(420, 0)
	root.add_child(panel)
	var holder := VBoxContainer.new()
	panel.add_child(holder)

	_main_box = VBoxContainer.new()
	_main_box.add_theme_constant_override("separation", 10)
	holder.add_child(_main_box)
	_main_box.add_child(UITheme.label("Pausado", 30, UITheme.ACCENT))
	_main_box.add_child(UITheme.label(world.world_name, 18))

	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	_main_box.add_child(seed_row)
	var seed_label := UITheme.label("Seed: %d" % world.world_seed, 16, UITheme.MUTED)
	seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(seed_label)
	var copy_btn := UITheme.button("Copiar Seed")
	copy_btn.pressed.connect(_copy_seed)
	seed_row.add_child(copy_btn)

	var resume := UITheme.button("Continuar")
	resume.pressed.connect(close)
	_main_box.add_child(resume)
	var save_btn := UITheme.button("Salvar jogo")
	save_btn.pressed.connect(_save)
	_main_box.add_child(save_btn)
	var settings_btn := UITheme.button("Configurações")
	settings_btn.pressed.connect(_show_settings)
	_main_box.add_child(settings_btn)
	var menu_btn := UITheme.button("Salvar e voltar ao menu")
	menu_btn.pressed.connect(_save_and_exit)
	_main_box.add_child(menu_btn)
	_status = UITheme.label("", 14, UITheme.LEAF)
	_main_box.add_child(_status)

	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.closed.connect(_hide_settings)
	holder.add_child(_settings)


func open() -> void:
	visible = true
	_status.text = ""
	_hide_settings()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		if _settings.visible:
			_hide_settings()
		else:
			close()
		get_viewport().set_input_as_handled()


func _show_settings() -> void:
	_main_box.visible = false
	_settings.visible = true


func _hide_settings() -> void:
	_settings.visible = false
	_main_box.visible = true


func _copy_seed() -> void:
	DisplayServer.clipboard_set(str(world.world_seed))
	_status.text = "Seed copiada para a área de transferência."


func _save() -> void:
	if world.save_game():
		_status.text = "Jogo salvo."
	else:
		_status.text = "Não foi possível salvar."


func _save_and_exit() -> void:
	world.save_game()
	get_tree().paused = false
	GameState.go_to_main_menu()
