class_name GameHUD
extends CanvasLayer
## HUD: mira, indicador de interação, barra de atalhos, atributos de sobrevivência,
## mensagens, efeito subaquático, aviso de dano e tela de morte.

var selected_slot := 0
var world: GameWorld

var _root: Control
var _prompt: Label
var _hotbar_slots: Array[SlotView] = []
var _selected_name: Label
var _toasts: VBoxContainer
var _underwater: ColorRect
var _help: Label
var _location: Label
var _location_timer := 0.0
var _location_show := 0.0
var _name_show := 0.0
var _bars: Dictionary = {}
var _warning: Label
var _damage: ColorRect
var _death: Control


func setup(p_world: GameWorld) -> void:
	world = p_world
	layer = 1
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.get_theme()
	add_child(_root)

	_underwater = ColorRect.new()
	_underwater.set_anchors_preset(Control.PRESET_FULL_RECT)
	_underwater.color = Color(0.04, 0.28, 0.42, 0.5)
	_underwater.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_underwater.visible = false
	_root.add_child(_underwater)

	var crosshair := ColorRect.new()
	crosshair.color = Color(1, 1, 1, 0.6)
	crosshair.size = Vector2(3, 3)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = -crosshair.size * 0.5
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(crosshair)

	_prompt = UITheme.label("", 15)
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.position = Vector2(-300, 26)
	_prompt.size = Vector2(600, 30)
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_prompt.add_theme_constant_override("outline_size", 5)
	_root.add_child(_prompt)

	# barra de atalhos
	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -18
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bottom)
	_selected_name = UITheme.label("", 14, UITheme.TEXT)
	_selected_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selected_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_selected_name.add_theme_constant_override("outline_size", 4)
	bottom.add_child(_selected_name)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(bar)
	for i in Inventory.HOTBAR_SIZE:
		var slot := SlotView.new(i, 46.0, true, true)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(slot)
		_hotbar_slots.append(slot)

	# mensagens
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_toasts.position = Vector2(24, -40)
	_toasts.custom_minimum_size = Vector2(420, 0)
	_toasts.add_theme_constant_override("separation", 4)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toasts)

	# local atual (bioma) no topo
	_location = UITheme.label("", 14, UITheme.MUTED)
	_location.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_location.offset_left = -624
	_location.offset_right = -24
	_location.offset_top = 48
	_location.offset_bottom = 72
	_location.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_location.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_location.add_theme_constant_override("outline_size", 4)
	_root.add_child(_location)

	_build_survival_panel()
	_build_damage_and_death()

	_help = UITheme.label("WASD mover  •  Shift correr  •  E / Clique coletar, golpear, beber  •  F / Botão direito usar item  •  Tab inventário e fabricação  •  Esc menu", 15, UITheme.MUTED)
	_help.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help.position = Vector2(-500, 14)
	_help.size = Vector2(1000, 24)
	_help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_help.add_theme_constant_override("outline_size", 4)
	_root.add_child(_help)
	var help_tween := create_tween()
	help_tween.tween_interval(18.0)
	help_tween.tween_property(_help, "modulate:a", 0.0, 2.0)

	world.inventory.changed.connect(refresh_hotbar)
	world.player.interaction.prompt_changed.connect(_on_prompt_changed)
	refresh_hotbar()


func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	_underwater.visible = world.player.underwater
	var sv := world.survival
	(_bars["health"] as StatBar).set_value(sv.health)
	(_bars["hunger"] as StatBar).set_value(sv.hunger)
	(_bars["thirst"] as StatBar).set_value(sv.thirst)
	(_bars["energy"] as StatBar).set_value(sv.energy)
	(_bars["temperature"] as StatBar).set_value(sv.temperature)
	_fade_bar("energy", sv.energy < 98.0, delta)
	_fade_bar("temperature", sv.temperature < 38.0 or sv.temperature > 62.0, delta)
	_warning.text = sv.warning
	_location_timer -= delta
	if _location_timer <= 0.0:
		_location_timer = 0.5
		var p := world.player.global_position
		var b := world.generator.biome_at(p.x, p.z)
		var place: String = WorldGenerator.BIOME_NAMES[b]
		if world.player.swimming:
			place = "Nadando — " + ("lago" if world.generator.is_in_lake(p.x, p.z) else "mar")
		# o nome do lugar só aparece por alguns segundos quando muda
		if place != _location.text:
			_location.text = place
			_location_show = 3.0
	_location_show -= delta
	_location.modulate.a = clampf(_location_show, 0.0, 1.0)
	_name_show -= delta
	_selected_name.modulate.a = clampf(_name_show, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	for i in Inventory.HOTBAR_SIZE:
		if event.is_action_pressed("hotbar_%d" % (i + 1)):
			select_slot(i)
			return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_slot((selected_slot + 1) % Inventory.HOTBAR_SIZE)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			select_slot((selected_slot + Inventory.HOTBAR_SIZE - 1) % Inventory.HOTBAR_SIZE)


func select_slot(index: int) -> void:
	selected_slot = clampi(index, 0, Inventory.HOTBAR_SIZE - 1)
	refresh_hotbar()


func refresh_hotbar() -> void:
	for i in _hotbar_slots.size():
		_hotbar_slots[i].set_item(world.inventory.get_slot(i))
		_hotbar_slots[i].set_selected(i == selected_slot)
	var slot := world.inventory.get_slot(selected_slot)
	var new_name := "" if slot.is_empty() else ItemDB.display_name(str(slot["id"]))
	if new_name != _selected_name.text:
		_name_show = 2.0
	_selected_name.text = new_name


func _on_prompt_changed(text: String) -> void:
	_prompt.text = text


func toast(text: String, warning: bool = false) -> void:
	var l := UITheme.label(text, 14, UITheme.DANGER if warning else UITheme.TEXT)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	_toasts.add_child(l)
	while _toasts.get_child_count() > 7:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)


# --- Sobrevivência ---------------------------------------------------------------

func _build_survival_panel() -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	vb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	vb.offset_left = 22
	vb.offset_bottom = -22
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.modulate = Color(1, 1, 1, 0.9)
	_root.add_child(vb)
	_warning = UITheme.label("", 13, UITheme.DANGER)
	_warning.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_warning.add_theme_constant_override("outline_size", 3)
	vb.add_child(_warning)
	var defs := [
		["health", Color(0.86, 0.24, 0.24)],
		["hunger", Color(0.90, 0.58, 0.20)],
		["thirst", Color(0.30, 0.62, 0.95)],
		["energy", Color(0.95, 0.85, 0.30)],
		["temperature", Color(0.95, 0.95, 0.95)],
	]
	for d in defs:
		var bar := StatBar.new(str(d[0]), d[1])
		vb.add_child(bar)
		_bars[str(d[0])] = bar


func _build_damage_and_death() -> void:
	_damage = ColorRect.new()
	_damage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage.color = Color(0.8, 0.0, 0.0, 0.0)
	_damage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_damage)

	_death = ColorRect.new()
	(_death as ColorRect).color = Color(0.12, 0.0, 0.0, 0.75)
	_death.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death.visible = false
	_root.add_child(_death)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 16)
	_death.add_child(box)
	var title := UITheme.label("Você morreu", 44, UITheme.DANGER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := UITheme.label("Fique de olho na fome, na sede e na temperatura.", 17, UITheme.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var btn := UITheme.button("Acordar na praia", 260)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func() -> void: world.revive_player())
	box.add_child(btn)


func _fade_bar(key: String, wanted: bool, delta: float) -> void:
	var bar: StatBar = _bars[key]
	bar.modulate.a = move_toward(bar.modulate.a, 1.0 if wanted else 0.0, delta * 2.5)
	bar.visible = bar.modulate.a > 0.01


func flash_damage() -> void:
	_damage.color.a = 0.35
	var tw := create_tween()
	tw.tween_property(_damage, "color:a", 0.0, 0.5)


func show_death(on: bool) -> void:
	_death.visible = on
	if on:
		_death.mouse_filter = Control.MOUSE_FILTER_STOP
