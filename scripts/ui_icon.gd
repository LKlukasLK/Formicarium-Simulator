extends Control
## Iconos dibujados con formas (la fuente no trae emojis): tiempo, moneda, bote, lupa...

var kind := "sol":
	set(v):
		if v != kind:
			kind = v
			queue_redraw()


func _init(k := "sol", size_px := 28.0) -> void:
	kind = k
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var s := size.x
	var c := size / 2.0
	match kind:
		"sol", "calor":
			var col := Color(1.0, 0.82, 0.25) if kind == "sol" else Color(1.0, 0.45, 0.2)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8.0)
				draw_line(c + d * s * 0.3, c + d * s * 0.46, col, s * 0.07, true)
			draw_circle(c, s * 0.22, col)
		"luna":
			draw_circle(c, s * 0.3, Color(0.95, 0.85, 0.45)) # luna llena con cráteres
			draw_circle(c + Vector2(-s * 0.08, -s * 0.06), s * 0.06, Color(0.82, 0.7, 0.35))
			draw_circle(c + Vector2(s * 0.1, s * 0.08), s * 0.05, Color(0.82, 0.7, 0.35))
		"nube", "lluvia":
			var col := Color(0.6, 0.65, 0.72) if kind == "nube" else Color(0.45, 0.5, 0.6)
			var y := s * (0.5 if kind == "nube" else 0.42)
			draw_circle(Vector2(s * 0.35, y), s * 0.17, col)
			draw_circle(Vector2(s * 0.55, y - s * 0.07), s * 0.21, col)
			draw_rect(Rect2(s * 0.2, y, s * 0.6, s * 0.16), col)
			draw_circle(Vector2(s * 0.75, y + s * 0.03), s * 0.13, col)
			if kind == "lluvia":
				for i in 3:
					var x := s * (0.32 + i * 0.18)
					draw_line(Vector2(x, s * 0.68), Vector2(x - s * 0.06, s * 0.88), Color(0.2, 0.45, 0.85), s * 0.06, true)
		"viento":
			for i in 3:
				var y := s * (0.3 + i * 0.2)
				var w := s * (0.75 - i * 0.12)
				draw_line(Vector2(s * 0.12, y), Vector2(s * 0.12 + w, y), Color(0.4, 0.5, 0.6), s * 0.07, true)
				draw_arc(Vector2(s * 0.12 + w, y - s * 0.06), s * 0.06, -PI / 2, PI / 2, 8, Color(0.4, 0.5, 0.6), s * 0.06, true)
		"moneda":
			draw_circle(c, s * 0.4, Color(0.85, 0.62, 0.15))
			draw_circle(c, s * 0.32, Color(1.0, 0.8, 0.3))
			draw_string(get_theme_default_font(), c + Vector2(-s * 0.17, s * 0.17), "€", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * 0.5), Color(0.6, 0.4, 0.05))
		"bote":
			draw_rect(Rect2(s * 0.28, s * 0.3, s * 0.44, s * 0.55), Color(0.75, 0.88, 0.95, 0.85))
			draw_rect(Rect2(s * 0.24, s * 0.16, s * 0.52, s * 0.14), Color(0.9, 0.35, 0.25))
			draw_circle(Vector2(s * 0.5, s * 0.66), s * 0.06, Color(0.1, 0.08, 0.06))
		"adn": # puntos de cría: doble hélice
			for i in 7:
				var y := s * (0.14 + i * 0.12)
				var x := sin(i * 0.9) * s * 0.22
				draw_line(Vector2(c.x - x, y), Vector2(c.x + x, y), Color(0.55, 0.45, 0.75), s * 0.05, true)
				draw_circle(Vector2(c.x - x, y), s * 0.07, Color(0.85, 0.3, 0.45))
				draw_circle(Vector2(c.x + x, y), s * 0.07, Color(0.25, 0.55, 0.85))
		"reloj":
			draw_arc(c, s * 0.38, 0, TAU, 24, Color(0.27, 0.17, 0.08), s * 0.07, true)
			draw_line(c, c + Vector2(0, -s * 0.25), Color(0.27, 0.17, 0.08), s * 0.07, true)
			draw_line(c, c + Vector2(s * 0.18, 0), Color(0.27, 0.17, 0.08), s * 0.07, true)
		"pausa":
			draw_rect(Rect2(s * 0.28, s * 0.22, s * 0.14, s * 0.56), Color(0.98, 0.6, 0.25))
			draw_rect(Rect2(s * 0.58, s * 0.22, s * 0.14, s * 0.56), Color(0.98, 0.6, 0.25))
		"hormiga":
			var col := Color(0.27, 0.17, 0.08)
			draw_circle(Vector2(s * 0.28, s * 0.5), s * 0.13, col)
			draw_circle(Vector2(s * 0.5, s * 0.5), s * 0.08, col)
			draw_circle(Vector2(s * 0.68, s * 0.5), s * 0.1, col)
			for i in 3:
				var x := s * (0.42 + i * 0.08)
				draw_line(Vector2(x, s * 0.5), Vector2(x - s * 0.1, s * 0.25), col, s * 0.04, true)
				draw_line(Vector2(x, s * 0.5), Vector2(x - s * 0.1, s * 0.75), col, s * 0.04, true)
