class_name ItemIcon
extends Control
## Ícone de item desenhado por código (vetorial, leve, sem texturas).

var item_id := "":
	set(value):
		item_id = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if item_id == "":
		return
	var c := size * 0.5
	var s := minf(size.x, size.y)
	var col := ItemDB.color(item_id)
	var dark := col.darkened(0.35)
	var light := col.lightened(0.25)
	match item_id:
		"wood":
			var r := Rect2(c - Vector2(s * 0.34, s * 0.14), Vector2(s * 0.62, s * 0.28))
			draw_rect(r, col)
			draw_line(r.position + Vector2(0, s * 0.09), r.position + Vector2(r.size.x, s * 0.09), dark, 1.5)
			draw_circle(c + Vector2(s * 0.28, 0), s * 0.14, light)
			draw_arc(c + Vector2(s * 0.28, 0), s * 0.08, 0, TAU, 12, dark, 1.5)
		"branch":
			draw_line(c + Vector2(-s * 0.34, s * 0.26), c + Vector2(s * 0.34, -s * 0.26), col, s * 0.08)
			draw_line(c + Vector2(0, 0), c + Vector2(s * 0.08, -s * 0.3), col, s * 0.05)
			draw_circle(c + Vector2(s * 0.1, -s * 0.33), s * 0.06, UITheme.LEAF)
		"stone":
			var pts := PackedVector2Array([
				c + Vector2(-s * 0.32, s * 0.12), c + Vector2(-s * 0.2, -s * 0.18),
				c + Vector2(s * 0.08, -s * 0.26), c + Vector2(s * 0.3, -s * 0.06),
				c + Vector2(s * 0.28, s * 0.2), c + Vector2(-s * 0.05, s * 0.27)])
			draw_colored_polygon(pts, col)
			draw_line(c + Vector2(-s * 0.2, -s * 0.18), c + Vector2(0, s * 0.02), light, 2.0)
		"fiber":
			for k in 5:
				var x := (k - 2) * s * 0.09
				draw_line(c + Vector2(x, s * 0.3), c + Vector2(x * 1.8 + s * 0.04, -s * 0.3), col, 2.0)
			draw_line(c + Vector2(-s * 0.22, s * 0.05), c + Vector2(s * 0.22, s * 0.05), dark, 3.0)
		"leaves":
			var leaf := PackedVector2Array([
				c + Vector2(-s * 0.3, s * 0.28), c + Vector2(-s * 0.2, -s * 0.1),
				c + Vector2(s * 0.3, -s * 0.3), c + Vector2(s * 0.15, s * 0.12)])
			draw_colored_polygon(leaf, col)
			draw_line(c + Vector2(-s * 0.3, s * 0.28), c + Vector2(s * 0.3, -s * 0.3), dark, 1.5)
		"coconut":
			draw_circle(c, s * 0.28, col)
			draw_circle(c + Vector2(-s * 0.08, -s * 0.06), s * 0.04, dark)
			draw_circle(c + Vector2(s * 0.06, -s * 0.08), s * 0.04, dark)
			draw_circle(c + Vector2(0, s * 0.05), s * 0.04, dark)
		"rope":
			for k in 4:
				var y := (k - 1.5) * s * 0.11
				draw_arc(c + Vector2(0, y), s * 0.24, 0.3, PI - 0.3, 10, col, 3.0)
			draw_line(c + Vector2(s * 0.22, s * 0.2), c + Vector2(s * 0.34, s * 0.34), dark, 2.0)
		"berries":
			for p in [Vector2(-0.12, 0.05), Vector2(0.1, 0.08), Vector2(0.0, -0.1), Vector2(0.16, -0.12), Vector2(-0.16, -0.12)]:
				var q: Vector2 = p
				draw_circle(c + q * s, s * 0.1, col)
				draw_circle(c + q * s + Vector2(-s * 0.03, -s * 0.03), s * 0.03, Color(1, 0.7, 0.7))
			draw_line(c + Vector2(0, -s * 0.1), c + Vector2(s * 0.05, -s * 0.32), Color(0.3, 0.5, 0.2), 2.0)
		"mushroom", "mushroom_cooked":
			draw_rect(Rect2(c + Vector2(-s * 0.06, -s * 0.02), Vector2(s * 0.12, s * 0.3)), Color(0.9, 0.86, 0.76) if item_id == "mushroom" else Color(0.7, 0.55, 0.38))
			var cap := PackedVector2Array()
			for k in 13:
				var a := PI + PI * k / 12.0
				cap.append(c + Vector2(cos(a) * s * 0.3, sin(a) * s * 0.2 + s * 0.0))
			draw_colored_polygon(cap, col)
			if item_id == "mushroom_cooked":
				draw_line(c + Vector2(-s * 0.2, -s * 0.06), c + Vector2(s * 0.2, -s * 0.12), Color(0.2, 0.1, 0.05), 2.0)
		"axe_stone", "pickaxe_stone", "spear_stone":
			var wood := Color(0.55, 0.38, 0.22)
			draw_line(c + Vector2(-s * 0.28, s * 0.34), c + Vector2(s * 0.18, -s * 0.3), wood, s * 0.07)
			var h := c + Vector2(s * 0.14, -s * 0.24)
			if item_id == "axe_stone":
				draw_colored_polygon(PackedVector2Array([h + Vector2(-s * 0.06, -s * 0.1), h + Vector2(s * 0.24, -s * 0.06), h + Vector2(s * 0.2, s * 0.14), h + Vector2(-s * 0.02, s * 0.08)]), col)
			elif item_id == "pickaxe_stone":
				draw_line(h + Vector2(-s * 0.26, -s * 0.12), h + Vector2(s * 0.26, s * 0.12), col, s * 0.09)
			else:
				draw_colored_polygon(PackedVector2Array([h + Vector2(-s * 0.05, s * 0.03), h + Vector2(s * 0.14, -s * 0.14), h + Vector2(s * 0.03, s * 0.06)]), col)
			draw_line(h + Vector2(-s * 0.05, s * 0.02), h + Vector2(s * 0.03, -s * 0.05), Color(0.78, 0.66, 0.4), 3.0)
		"campfire":
			for k in 5:
				var a := PI + PI * k / 4.0
				draw_circle(c + Vector2(cos(a) * s * 0.28, s * 0.25), s * 0.07, Color(0.55, 0.55, 0.52))
			draw_line(c + Vector2(-s * 0.2, s * 0.22), c + Vector2(s * 0.1, -s * 0.05), Color(0.5, 0.33, 0.2), 4.0)
			draw_line(c + Vector2(s * 0.2, s * 0.22), c + Vector2(-s * 0.1, -s * 0.05), Color(0.5, 0.33, 0.2), 4.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.12, s * 0.15), c + Vector2(0, -s * 0.32), c + Vector2(s * 0.12, s * 0.15)]), Color(1.0, 0.55, 0.15))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.06, s * 0.15), c + Vector2(0, -s * 0.12), c + Vector2(s * 0.06, s * 0.15)]), Color(1.0, 0.9, 0.4))
		_:
			draw_circle(c, s * 0.3, col)
