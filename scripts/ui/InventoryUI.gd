class_name InventoryUI
extends CanvasLayer
## Janela de inventário: grade de slots, detalhes do item (com botão Usar) e a lista
## de fabricação. Clique num item para selecioná-lo; clique em outro slot para mover.

var world: GameWorld
var _slots: Array[SlotView] = []
var _selected := -1
var _detail_icon: ItemIcon
var _detail_name: Label
var _detail_desc: Label
var _detail_count: Label
var _summary: Label
var _use_btn: Button
var _recipes_box: VBoxContainer


func setup(p_world: GameWorld) -> void:
	world = p_world
	layer = 5
	visible = false

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.45)
	root.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var header := HBoxContainer.new()
	vb.add_child(header)
	header.add_child(UITheme.label("Inventário", 26, UITheme.ACCENT))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close_btn := UITheme.button("Fechar  [Tab]")
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	vb.add_child(body)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)
	left.add_child(UITheme.label("Barra de atalhos (1–6)", 14, UITheme.MUTED))
	var grid := GridContainer.new()
	grid.columns = Inventory.HOTBAR_SIZE
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for i in Inventory.SIZE:
		if i == Inventory.HOTBAR_SIZE:
			left.add_child(grid)
			left.add_child(UITheme.label("Mochila", 14, UITheme.MUTED))
			grid = GridContainer.new()
			grid.columns = Inventory.HOTBAR_SIZE
			grid.add_theme_constant_override("h_separation", 6)
			grid.add_theme_constant_override("v_separation", 6)
		var slot := SlotView.new(i, 68.0, i < Inventory.HOTBAR_SIZE)
		slot.pressed.connect(_on_slot_pressed.bind(i))
		grid.add_child(slot)
		_slots.append(slot)
	left.add_child(grid)

	var detail := PanelContainer.new()
	detail.custom_minimum_size = Vector2(260, 0)
	detail.add_theme_stylebox_override("panel", UITheme.box(Color(0.06, 0.08, 0.06, 0.85), 10, UITheme.SLOT_BORDER, 1, 14))
	body.add_child(detail)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	detail.add_child(dv)
	_detail_icon = ItemIcon.new()
	_detail_icon.custom_minimum_size = Vector2(96, 96)
	_detail_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dv.add_child(_detail_icon)
	_detail_name = UITheme.label("", 20, UITheme.ACCENT)
	_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(_detail_name)
	_detail_count = UITheme.label("", 15, UITheme.MUTED)
	_detail_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(_detail_count)
	_detail_desc = UITheme.label("", 15)
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.custom_minimum_size = Vector2(230, 0)
	dv.add_child(_detail_desc)
	var dspacer := Control.new()
	dspacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(dspacer)
	_use_btn = UITheme.button("Usar")
	_use_btn.visible = false
	_use_btn.pressed.connect(_on_use_pressed)
	dv.add_child(_use_btn)
	_summary = UITheme.label("", 14, UITheme.MUTED)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size = Vector2(230, 0)
	dv.add_child(_summary)

	# fabricação
	var craft := PanelContainer.new()
	craft.custom_minimum_size = Vector2(330, 0)
	craft.add_theme_stylebox_override("panel", UITheme.box(Color(0.06, 0.08, 0.06, 0.85), 10, UITheme.SLOT_BORDER, 1, 14))
	body.add_child(craft)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	craft.add_child(cv)
	cv.add_child(UITheme.label("Fabricação", 20, UITheme.ACCENT))
	_recipes_box = VBoxContainer.new()
	_recipes_box.add_theme_constant_override("separation", 6)
	cv.add_child(_recipes_box)

	world.inventory.changed.connect(_refresh)
	_refresh()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	visible = true
	_selected = -1
	_refresh()
	world.set_player_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false
	_selected = -1
	world.set_player_input(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	# Tab/Esc também fecham quando a janela está aberta (o mundo trata o resto)
	if visible and (event.is_action_pressed("inventory") or event.is_action_pressed("pause")):
		close()
		get_viewport().set_input_as_handled()


func _on_slot_pressed(index: int) -> void:
	if _selected == -1:
		if not world.inventory.get_slot(index).is_empty():
			_selected = index
	elif _selected == index:
		_selected = -1
	else:
		world.inventory.move(_selected, index)
		_selected = index if not world.inventory.get_slot(index).is_empty() else -1
	_refresh()


func _refresh() -> void:
	for i in _slots.size():
		_slots[i].set_item(world.inventory.get_slot(i))
		_slots[i].set_selected(i == _selected)
	var slot := world.inventory.get_slot(_selected) if _selected >= 0 else {}
	if slot.is_empty():
		_detail_icon.item_id = ""
		_detail_name.text = "Nenhum item selecionado"
		_detail_count.text = ""
		_detail_desc.text = "Clique em um item para ver detalhes. Clique em outro slot para movê-lo."
	else:
		var id := str(slot["id"])
		_detail_icon.item_id = id
		_detail_name.text = ItemDB.display_name(id)
		_detail_count.text = "Quantidade: %d   (total: %d)" % [int(slot["count"]), world.inventory.count_of(id)]
		var desc := ItemDB.description(id)
		var fx := ItemDB.food_summary(id)
		if fx != "":
			desc += "\n\nEfeito: " + fx
		if slot.has("dur"):
			desc += "\n\nDurabilidade: %d / %d" % [int(slot["dur"]), ItemDB.max_durability(id)]
		_detail_desc.text = desc
	var used := 0
	for s in world.inventory.slots:
		if s != null:
			used += 1
	_summary.text = "Slots ocupados: %d / %d" % [used, Inventory.SIZE]
	var sel_kind := ItemDB.kind(str(slot.get("id", ""))) if not slot.is_empty() else ""
	_use_btn.visible = sel_kind == "food"
	_use_btn.text = "Comer"
	if visible:
		_refresh_recipes()


func _refresh_recipes() -> void:
	for c in _recipes_box.get_children():
		c.queue_free()
	for recipe in RecipeDB.RECIPES:
		var r: Dictionary = recipe
		var item := str(r["item"])
		var ok := RecipeDB.can_craft(r, world.inventory)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_recipes_box.add_child(row)
		var icon := ItemIcon.new()
		icon.custom_minimum_size = Vector2(40, 40)
		icon.item_id = item
		row.add_child(icon)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var title := "%s%s" % [ItemDB.display_name(item), " x%d" % int(r["count"]) if int(r["count"]) > 1 else ""]
		info.add_child(UITheme.label(title, 15, UITheme.TEXT if ok else UITheme.MUTED))
		var needs := UITheme.label(RecipeDB.needs_text(r, world.inventory), 12, UITheme.LEAF if ok else UITheme.MUTED)
		needs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		needs.custom_minimum_size = Vector2(180, 0)
		info.add_child(needs)
		var btn := UITheme.button("Fabricar")
		btn.disabled = not ok
		btn.pressed.connect(_on_craft.bind(r))
		row.add_child(btn)


func _on_craft(recipe: Dictionary) -> void:
	if RecipeDB.craft(recipe, world.inventory):
		world.hud.toast("Fabricado: %s" % ItemDB.display_name(str(recipe["item"])))
	else:
		world.hud.toast("Faltam materiais ou espaço no inventário.", true)


func _on_use_pressed() -> void:
	if _selected < 0:
		return
	var slot := world.inventory.get_slot(_selected)
	if slot.is_empty():
		return
	var id := str(slot["id"])
	if ItemDB.kind(id) == "food":
		world.survival.consume(ItemDB.get_item(id)["food"])
		world.inventory.remove_at(_selected, 1)
		world.hud.toast("Você comeu: %s  (%s)" % [ItemDB.display_name(id), ItemDB.food_summary(id)])
		if world.inventory.get_slot(_selected).is_empty():
			_selected = -1
		_refresh()
