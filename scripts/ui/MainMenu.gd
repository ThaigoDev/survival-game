extends Control
## Menu principal: novo mundo (com Seed e pré-visualização da ilha), continuar,
## carregar, configurações e sair.

var _content: PanelContainer
var _continue_btn: Button
var _pages: Dictionary = {}

# página "Novo mundo"
var _name_edit: LineEdit
var _seed_edit: LineEdit
var _seed_info: Label
var _preview: TextureRect
var _preview_info: Label
var _preview_timer: Timer

# página "Carregar"
var _load_list: VBoxContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.get_theme()

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var grad := Gradient.new()
	grad.set_color(0, Color(0.10, 0.27, 0.32))
	grad.set_color(1, Color(0.04, 0.07, 0.07))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.0, 0.0)
	gtex.fill_to = Vector2(0.0, 1.0)
	bg.texture = gtex
	add_child(bg)

	var layout := HBoxContainer.new()
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 70
	layout.offset_right = -70
	layout.offset_top = 60
	layout.offset_bottom = -60
	layout.add_theme_constant_override("separation", 50)
	add_child(layout)

	# coluna da esquerda: título e botões
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	left.add_theme_constant_override("separation", 12)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(left)
	left.add_child(UITheme.label("LOST ISLAND", 54, UITheme.ACCENT))
	left.add_child(UITheme.label("Sobreviva. Explore. Construa.", 18, UITheme.MUTED))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	left.add_child(gap)

	var new_btn := UITheme.button("Novo mundo", 300)
	new_btn.pressed.connect(_show_page.bind("new"))
	left.add_child(new_btn)
	_continue_btn = UITheme.button("Continuar", 300)
	_continue_btn.pressed.connect(_on_continue)
	left.add_child(_continue_btn)
	var load_btn := UITheme.button("Carregar mundo", 300)
	load_btn.pressed.connect(_show_page.bind("load"))
	left.add_child(load_btn)
	var settings_btn := UITheme.button("Configurações", 300)
	settings_btn.pressed.connect(_show_page.bind("settings"))
	left.add_child(settings_btn)
	var quit_btn := UITheme.button("Sair", 300)
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	left.add_child(quit_btn)
	var version := UITheme.label("Fase 1 — protótipo jogável  •  Godot 4", 13, UITheme.MUTED)
	left.add_child(version)

	# área da direita: páginas
	_content = PanelContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_content.visible = false
	layout.add_child(_content)

	_pages["new"] = _build_new_world_page()
	_pages["load"] = _build_load_page()
	var settings := SettingsPanel.new()
	settings.closed.connect(_hide_pages)
	_pages["settings"] = settings
	for key in _pages:
		var page: Control = _pages[key]
		page.visible = false
		_content.add_child(page)

	_preview_timer = Timer.new()
	_preview_timer.one_shot = true
	_preview_timer.wait_time = 0.35
	_preview_timer.timeout.connect(_update_preview)
	add_child(_preview_timer)

	_refresh_continue()


# --- Navegação ------------------------------------------------------------------

func _show_page(key: String) -> void:
	_content.visible = true
	for k in _pages:
		(_pages[k] as Control).visible = (k == key)
	if key == "new":
		_name_edit.text = "Ilha %d" % (SaveSystem.list_saves().size() + 1)
		_seed_edit.text = str(SeedUtil.random_seed())
		_update_preview()
	elif key == "load":
		_rebuild_load_list()


func _hide_pages() -> void:
	_content.visible = false


func _refresh_continue() -> void:
	var latest := SaveSystem.latest()
	_continue_btn.disabled = latest.is_empty()
	_continue_btn.tooltip_text = "" if latest.is_empty() else "Continuar em: %s" % str(latest.get("name", ""))


func _on_continue() -> void:
	var latest := SaveSystem.latest()
	if not latest.is_empty():
		GameState.load_saved_world(latest)


# --- Novo mundo -------------------------------------------------------------------

func _build_new_world_page() -> Control:
	var page := HBoxContainer.new()
	page.add_theme_constant_override("separation", 26)

	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 10)
	form.custom_minimum_size = Vector2(360, 0)
	page.add_child(form)
	form.add_child(UITheme.label("Novo mundo", 26, UITheme.ACCENT))

	form.add_child(UITheme.label("Nome do mundo", 15, UITheme.MUTED))
	_name_edit = LineEdit.new()
	_name_edit.max_length = 32
	form.add_child(_name_edit)

	form.add_child(UITheme.label("Seed (número ou qualquer texto)", 15, UITheme.MUTED))
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	form.add_child(seed_row)
	_seed_edit = LineEdit.new()
	_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_edit.placeholder_text = "vazio = aleatória"
	_seed_edit.text_changed.connect(func(_t: String) -> void: _preview_timer.start())
	seed_row.add_child(_seed_edit)
	var random_btn := UITheme.button("Aleatória")
	random_btn.pressed.connect(_on_random_seed)
	seed_row.add_child(random_btn)
	_seed_info = UITheme.label("", 14, UITheme.MUTED)
	form.add_child(_seed_info)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	form.add_child(spacer)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	form.add_child(buttons)
	var create := UITheme.button("Criar mundo", 180)
	create.pressed.connect(_on_create)
	buttons.add_child(create)
	var back := UITheme.button("Voltar", 120)
	back.pressed.connect(_hide_pages)
	buttons.add_child(back)

	var preview_box := VBoxContainer.new()
	preview_box.add_theme_constant_override("separation", 8)
	page.add_child(preview_box)
	preview_box.add_child(UITheme.label("Pré-visualização da ilha", 15, UITheme.MUTED))
	_preview = TextureRect.new()
	_preview.custom_minimum_size = Vector2(280, 280)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	preview_box.add_child(_preview)
	_preview_info = UITheme.label("", 14, UITheme.MUTED)
	_preview_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_info.custom_minimum_size = Vector2(280, 0)
	preview_box.add_child(_preview_info)
	return page


func _current_seed() -> int:
	var t := _seed_edit.text.strip_edges()
	if t.is_empty():
		return -1
	return SeedUtil.parse(t)


func _on_random_seed() -> void:
	_seed_edit.text = str(SeedUtil.random_seed())
	_update_preview()


func _update_preview() -> void:
	var s := _current_seed()
	if s < 0:
		_seed_info.text = "Uma Seed aleatória será sorteada ao criar."
		_preview.texture = null
		_preview_info.text = ""
		return
	var t := _seed_edit.text.strip_edges()
	_seed_info.text = "Seed numérica: %d" % s if not t.is_valid_int() else ""
	var gen := WorldGenerator.new()
	gen.setup(s)
	_preview.texture = ImageTexture.create_from_image(gen.make_preview(150))
	var lakes := gen.lakes.size()
	_preview_info.text = "Ilha de ~%d m de diâmetro  •  %d montanha(s)  •  %d lago(s)" % [
		int(gen.island_radius * 1.36), gen.mountains.size(), lakes]


func _on_create() -> void:
	var s := _current_seed()
	if s < 0:
		s = SeedUtil.random_seed()
	var world_name := _name_edit.text.strip_edges()
	if world_name.is_empty():
		world_name = "Ilha sem nome"
	GameState.start_new_world(world_name, s)


# --- Carregar ---------------------------------------------------------------------

func _build_load_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.add_child(UITheme.label("Carregar mundo", 26, UITheme.ACCENT))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_load_list = VBoxContainer.new()
	_load_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_load_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_load_list)
	var back := UITheme.button("Voltar", 120)
	back.pressed.connect(_hide_pages)
	page.add_child(back)
	return page


func _rebuild_load_list() -> void:
	for c in _load_list.get_children():
		c.queue_free()
	var saves := SaveSystem.list_saves()
	if saves.is_empty():
		_load_list.add_child(UITheme.label("Nenhum mundo salvo ainda. Crie um em \"Novo mundo\".", 16, UITheme.MUTED))
		return
	for save in saves:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.box(Color(0.06, 0.08, 0.06, 0.85), 8, UITheme.SLOT_BORDER, 1, 12))
		_load_list.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)
		info.add_child(UITheme.label(str(save.get("name", "Ilha")), 19))
		var details := "Seed %d  •  %s jogados  •  salvo em %s" % [
			int(save.get("seed", 0)), _format_duration(float(save.get("play_time", 0.0))),
			_format_date(float(save.get("saved_at", 0.0)))]
		info.add_child(UITheme.label(details, 13, UITheme.MUTED))
		var play := UITheme.button("Jogar", 90)
		play.pressed.connect(GameState.load_saved_world.bind(save))
		hb.add_child(play)
		var del := UITheme.button("Excluir", 90)
		del.pressed.connect(_on_delete_pressed.bind(del, str(save.get("id", ""))))
		hb.add_child(del)


func _on_delete_pressed(btn: Button, id: String) -> void:
	# confirmação em dois cliques para evitar exclusões acidentais
	if btn.text != "Confirmar?":
		btn.text = "Confirmar?"
		return
	SaveSystem.delete_world(id)
	_rebuild_load_list()
	_refresh_continue()


static func _format_duration(seconds: float) -> String:
	var mins := int(seconds / 60.0)
	if mins < 60:
		return "%d min" % mins
	return "%dh%02d" % [mins / 60, mins % 60]


static func _format_date(unix: float) -> String:
	if unix <= 0.0:
		return "-"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(int(unix) + bias)
	return "%02d/%02d/%04d %02d:%02d" % [d["day"], d["month"], d["year"], d["hour"], d["minute"]]
