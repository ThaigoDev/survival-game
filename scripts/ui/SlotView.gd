class_name SlotView
extends Button
## Um slot de item (usado na barra de atalhos e no inventário).

var slot_index := 0
var _icon: ItemIcon
var _count: Label
var _key: Label
var _dur: ColorRect
var _selected := false
var _normal_box: StyleBoxFlat
var _selected_box: StyleBoxFlat


func _init(index: int = 0, slot_size: float = 64.0, show_key: bool = false, minimal: bool = false) -> void:
	slot_index = index
	custom_minimum_size = Vector2(slot_size, slot_size)
	focus_mode = Control.FOCUS_NONE
	if minimal:
		# barra de atalhos do jogo: quase transparente, só o selecionado ganha contorno
		_normal_box = UITheme.box(Color(0.0, 0.0, 0.0, 0.28), 6, Color(1, 1, 1, 0.08), 1, 3)
		_selected_box = UITheme.box(Color(0.0, 0.0, 0.0, 0.4), 6, Color(1, 1, 1, 0.75), 2, 3)
	else:
		_normal_box = UITheme.box(UITheme.SLOT, 8, UITheme.SLOT_BORDER, 1, 4)
		_selected_box = UITheme.box(Color(0.24, 0.21, 0.13, 0.95), 8, UITheme.ACCENT, 2, 4)
	var hover := UITheme.box(Color(0.2, 0.22, 0.16, 0.95), 8, UITheme.ACCENT, 1, 4)
	add_theme_stylebox_override("normal", _normal_box)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", _selected_box)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	_icon = ItemIcon.new()
	_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pad := slot_size * 0.14
	_icon.offset_left = pad
	_icon.offset_top = pad
	_icon.offset_right = -pad
	_icon.offset_bottom = -pad
	add_child(_icon)

	_count = Label.new()
	_count.set_anchors_preset(Control.PRESET_FULL_RECT)
	_count.offset_right = -6
	_count.offset_bottom = -2
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_count.add_theme_font_size_override("font_size", 12 if minimal else 15)
	_count.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_count.add_theme_constant_override("outline_size", 4)
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)

	_dur = ColorRect.new()
	_dur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dur.visible = false
	add_child(_dur)

	if show_key:
		_key = Label.new()
		_key.text = str(index + 1)
		_key.position = Vector2(5, 1)
		_key.add_theme_font_size_override("font_size", 10)
		_key.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
		_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_key)


func set_item(slot: Dictionary) -> void:
	if slot.is_empty():
		_icon.item_id = ""
		_count.text = ""
		_dur.visible = false
		tooltip_text = ""
	else:
		var id := str(slot["id"])
		_icon.item_id = id
		var n := int(slot["count"])
		_count.text = str(n) if n > 1 else ""
		tooltip_text = ItemDB.display_name(id)
		var max_dur := ItemDB.max_durability(id)
		_dur.visible = max_dur > 0 and slot.has("dur")
		if _dur.visible:
			var f := clampf(float(slot["dur"]) / max_dur, 0.0, 1.0)
			_dur.color = Color(0.9, 0.3, 0.2).lerp(Color(0.45, 0.85, 0.3), f)
			_dur.position = Vector2(6, custom_minimum_size.y - 7)
			_dur.size = Vector2((custom_minimum_size.x - 12) * f, 3)


func set_selected(value: bool) -> void:
	_selected = value
	add_theme_stylebox_override("normal", _selected_box if value else _normal_box)
