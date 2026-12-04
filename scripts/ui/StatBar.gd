class_name StatBar
extends Control
## Barra de atributo com ícone desenhado (coração, comida, gota, raio, termômetro).
## Pisca quando o valor está crítico.

var kind := "health"
var value := 100.0
var max_value := 100.0
var fill_color := Color(0.85, 0.25, 0.25)
var _blink := 0.0


func _init(p_kind: String = "health", color: Color = Color.WHITE) -> void:
	kind = p_kind
	fill_color = color
	custom_minimum_size = Vector2(150, 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_value(v: float) -> void:
	value = clampf(v, 0.0, max_value)
	queue_redraw()


func _process(delta: float) -> void:
	if _critical():
		_blink += delta
		queue_redraw()


func _critical() -> bool:
	if kind == "temperature":
		return value < 28.0 or value > 82.0
	return value < 20.0


func _draw() -> void:
	_draw_icon(Vector2(7, 7), 5.5)
	var bar := Rect2(18, 5, size.x - 18, 4)
	draw_rect(bar, Color(0.0, 0.0, 0.0, 0.35))
	var col := fill_color
	if _critical():
		col = col.lerp(Color(1, 1, 1), 0.35 * (0.5 + 0.5 * sin(_blink * 8.0)))
	if kind == "temperature":
		# termômetro: marcador numa escala frio (azul) -> quente (laranja)
		var grad_l := Color(0.35, 0.6, 1.0)
		var grad_r := Color(1.0, 0.45, 0.15)
		for i in 20:
			var t := i / 20.0
			draw_rect(Rect2(bar.position.x + bar.size.x * t, bar.position.y, bar.size.x / 20.0 + 0.5, bar.size.y), grad_l.lerp(grad_r, t) * Color(1, 1, 1, 0.55))
		var x := bar.position.x + bar.size.x * value / max_value
		draw_rect(Rect2(x - 1.5, bar.position.y - 3, 3, bar.size.y + 6), Color(1, 1, 1, 0.95))
	else:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * value / max_value, bar.size.y)), col)


func _draw_icon(c: Vector2, r: float) -> void:
	var col := fill_color.lightened(0.15)
	match kind:
		"health":
			draw_circle(c + Vector2(-r * 0.42, -r * 0.2), r * 0.5, col)
			draw_circle(c + Vector2(r * 0.42, -r * 0.2), r * 0.5, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.9, -r * 0.05), c + Vector2(r * 0.9, -r * 0.05), c + Vector2(0, r * 0.95)]), col)
		"hunger":
			draw_circle(c + Vector2(-r * 0.15, -r * 0.15), r * 0.62, col)
			draw_line(c + Vector2(r * 0.2, r * 0.2), c + Vector2(r * 0.85, r * 0.85), Color(0.95, 0.9, 0.8), 3.0)
		"thirst":
			draw_circle(c + Vector2(0, r * 0.25), r * 0.6, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, r * 0.1), c + Vector2(r * 0.55, r * 0.1), c + Vector2(0, -r)]), col)
		"energy":
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.2, -r), c + Vector2(-r * 0.6, r * 0.15), c + Vector2(-r * 0.05, r * 0.15),
				c + Vector2(-r * 0.25, r), c + Vector2(r * 0.6, -r * 0.2), c + Vector2(r * 0.05, -r * 0.2)]), col)
		"temperature":
			draw_line(c + Vector2(0, -r), c + Vector2(0, r * 0.3), Color(0.95, 0.95, 0.95), 4.0)
			draw_circle(c + Vector2(0, r * 0.55), r * 0.42, Color(1.0, 0.45, 0.3))
