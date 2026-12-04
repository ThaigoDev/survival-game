class_name SettingsPanel
extends VBoxContainer
## Painel de configurações reutilizado no menu principal e no menu de pausa.
## Altera GameState.settings, salva em user://settings.cfg e aplica na hora.

signal closed

var _values: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(UITheme.label("Configurações", 26, UITheme.ACCENT))
	_add_option("quality", "Qualidade gráfica", ["Baixa (PCs fracos)", "Média (recomendada)", "Alta"])
	_add_slider("mouse_sensitivity", "Sensibilidade do mouse", 0.03, 0.4, 0.01, "%.2f")
	_add_slider("fov", "Campo de visão (FOV)", 60.0, 100.0, 1.0, "%d°")
	_add_slider("view_distance", "Distância de visão", 150.0, 450.0, 10.0, "%d m")
	_add_check("shadows", "Sombras (desligue em PCs mais fracos)")
	_add_check("invert_y", "Inverter eixo vertical do mouse")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var back := UITheme.button("Voltar", 140)
	back.pressed.connect(func() -> void: closed.emit())
	row.add_child(back)


func _add_slider(key: String, title: String, min_v: float, max_v: float, step: float, fmt: String) -> void:
	var label := UITheme.label("", 16)
	add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.custom_minimum_size = Vector2(360, 24)
	slider.value = float(GameState.settings[key])
	label.text = "%s: %s" % [title, fmt % slider.value]
	slider.value_changed.connect(func(v: float) -> void:
		label.text = "%s: %s" % [title, fmt % v]
		GameState.settings[key] = v
		GameState.save_settings()
	)
	add_child(slider)


func _add_check(key: String, title: String) -> void:
	var check := CheckBox.new()
	check.text = title
	check.button_pressed = bool(GameState.settings[key])
	check.toggled.connect(func(on: bool) -> void:
		GameState.settings[key] = on
		GameState.save_settings()
	)
	add_child(check)


func _add_option(key: String, title: String, options: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	row.add_child(UITheme.label(title + ":", 16))
	var opt := OptionButton.new()
	for o in options:
		opt.add_item(str(o))
	opt.selected = clampi(int(GameState.settings.get(key, 1)), 0, options.size() - 1)
	opt.item_selected.connect(func(index: int) -> void:
		GameState.settings[key] = index
		GameState.save_settings()
	)
	row.add_child(opt)
