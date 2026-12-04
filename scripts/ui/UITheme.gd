class_name UITheme
## Identidade visual da interface: tons naturais (madeira escura, areia, folhagem),
## cantos arredondados e elementos discretos. Tudo gerado por código.

const TEXT := Color(0.94, 0.91, 0.83)
const MUTED := Color(0.68, 0.68, 0.60)
const ACCENT := Color(0.90, 0.72, 0.40)
const LEAF := Color(0.46, 0.68, 0.36)
const DANGER := Color(0.92, 0.45, 0.36)
const PANEL := Color(0.09, 0.11, 0.09, 0.92)
const PANEL_BORDER := Color(0.30, 0.33, 0.24)
const SLOT := Color(0.14, 0.16, 0.12, 0.88)
const SLOT_BORDER := Color(0.28, 0.30, 0.22)

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = 18

	t.set_stylebox("normal", "Button", box(Color(0.16, 0.19, 0.14, 0.95), 7, PANEL_BORDER, 1, 10))
	t.set_stylebox("hover", "Button", box(Color(0.22, 0.26, 0.18, 0.98), 7, ACCENT, 1, 10))
	t.set_stylebox("pressed", "Button", box(Color(0.28, 0.24, 0.15, 1.0), 7, ACCENT, 2, 10))
	t.set_stylebox("disabled", "Button", box(Color(0.12, 0.13, 0.11, 0.7), 7, Color(0.2, 0.2, 0.18), 1, 10))
	t.set_stylebox("focus", "Button", box(Color(0, 0, 0, 0), 7, ACCENT, 1, 10))
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", ACCENT)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.42))

	t.set_stylebox("panel", "PanelContainer", box(PANEL, 12, PANEL_BORDER, 1, 18))
	t.set_stylebox("panel", "Panel", box(PANEL, 12, PANEL_BORDER, 1, 18))

	t.set_stylebox("normal", "LineEdit", box(Color(0.06, 0.07, 0.06, 0.95), 6, PANEL_BORDER, 1, 8))
	t.set_stylebox("focus", "LineEdit", box(Color(0.06, 0.07, 0.06, 0.95), 6, ACCENT, 1, 8))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.5, 0.5, 0.46))
	t.set_color("caret_color", "LineEdit", ACCENT)

	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", ACCENT)

	var bar_bg := box(Color(0.06, 0.07, 0.06, 0.9), 5, PANEL_BORDER, 1, 0)
	var bar_fill := box(ACCENT, 5, Color(0, 0, 0, 0), 0, 0)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	t.set_color("font_color", "ProgressBar", TEXT)

	t.set_stylebox("panel", "TooltipPanel", box(PANEL, 6, PANEL_BORDER, 1, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)
	_theme = t
	return t


static func box(color: Color, radius: int, border: Color, border_width: int, padding: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.content_margin_left = padding
	sb.content_margin_right = padding
	sb.content_margin_top = padding * 0.6
	sb.content_margin_bottom = padding * 0.6
	return sb


static func label(text: String, size: int = 18, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, min_width: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 42.0)
	return b
