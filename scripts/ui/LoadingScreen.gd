class_name LoadingScreen
extends CanvasLayer
## Tela de carregamento com progresso real da geração do mundo.

const TIPS := [
	"Árvores podem ser derrubadas com as mãos, mas ferramentas vão acelerar muito o trabalho.",
	"Galhos e pedras pequenas ficam no chão das florestas e praias.",
	"Plantas fibrosas fornecem fibra para cordas e amarrações.",
	"A mesma Seed sempre gera a mesma ilha. Compartilhe a sua!",
	"Lagos de água doce ficam no interior da ilha.",
	"Samambaias e arbustos crescem à sombra dos bosques e dão fibras.",
	"Pinheiros dominam as partes altas da ilha; carvalhos e faias, os vales.",
]

var _bar: ProgressBar
var _status: Label


func _ready() -> void:
	layer = 50
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	add_child(root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.09, 0.09)
	root.add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 14)
	root.add_child(box)
	var title := UITheme.label("LOST ISLAND", 40, UITheme.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_status = UITheme.label("Preparando...", 18)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)
	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.custom_minimum_size = Vector2(560, 22)
	box.add_child(_bar)
	var tip := UITheme.label("Dica: " + str(TIPS[randi() % TIPS.size()]), 15, UITheme.MUTED)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(560, 0)
	box.add_child(tip)


func set_progress(value: float, text: String) -> void:
	if _bar == null:
		return
	_bar.value = clampf(value, 0.0, 1.0) * 100.0
	_status.text = text
