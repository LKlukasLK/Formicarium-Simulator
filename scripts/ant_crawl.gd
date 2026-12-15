extends Control
## Hormigas dibujadas que pasean por la pantalla moviendo las patas y rodean `avoid` (el panel del menú).

const COUNT := 16

var avoid := Rect2() # zona por la que no pasan (en coordenadas de este Control)
var ants: Array = [] # {pos, heading, speed, phase, size, crumb}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if ants.is_empty() and size.x > 0.0:
		for i in COUNT:
			ants.append({"pos": _free_spot(), "heading": _rng.randf() * TAU, "speed": _rng.randf_range(40.0, 75.0),
				"phase": _rng.randf() * TAU, "size": _rng.randf_range(0.8, 1.25), "crumb": _rng.randf() < 0.3})
	var grown := avoid.grow(26.0)
	for a in ants:
		a.heading += _rng.randf_range(-2.2, 2.2) * delta # paseo al azar
		var ahead: Vector2 = a.pos + Vector2.from_angle(a.heading) * 30.0
		if grown.has_point(ahead): # el panel está delante: gira hacia fuera
			a.heading = lerp_angle(a.heading, (a.pos - avoid.get_center()).angle(), 4.0 * delta)
		a.pos += Vector2.from_angle(a.heading) * a.speed * delta
		a.phase += a.speed * delta * 0.25
		# al salir por un borde, entran por el contrario
		a.pos.x = fposmod(a.pos.x + 30.0, size.x + 60.0) - 30.0
		a.pos.y = fposmod(a.pos.y + 30.0, size.y + 60.0) - 30.0
	queue_redraw()


func _free_spot() -> Vector2:
	for i in 50:
		var p := Vector2(_rng.randf() * size.x, _rng.randf() * size.y)
		if not avoid.grow(40.0).has_point(p):
			return p
	return Vector2.ZERO


func _draw() -> void:
	for a in ants:
		_draw_ant(a.pos, a.heading, a.phase, a.size, a.crumb)


func _draw_ant(p: Vector2, heading: float, phase: float, s: float, crumb: bool) -> void:
	var body := Color(0.18, 0.11, 0.06)
	var leg := Color(0.22, 0.14, 0.08)
	draw_set_transform(p, heading, Vector2.ONE * s)
	# patas: trípode alterno (1ª y 3ª de un lado con la 2ª del otro)
	for i in 3:
		var x := 2.0 - i * 5.0
		for side in [-1, 1]:
			var swing := sin(phase + i * PI + (PI if side > 0 else 0.0)) * 3.5
			var knee := Vector2(x + swing * 0.4, side * 6.0)
			var foot := Vector2(x + swing - 3.0 + i * 1.5, side * 11.0)
			draw_polyline(PackedVector2Array([Vector2(x, side * 1.5), knee, foot]), leg, 1.4, true)
	# antenas
	for side in [-1, 1]:
		var tip := Vector2(16.0, side * (6.0 + sin(phase * 0.7) * 1.5))
		draw_polyline(PackedVector2Array([Vector2(10, side * 1.5), Vector2(13, side * 4.0), tip]), leg, 1.2, true)
	_ellipse(Vector2(-9, 0), Vector2(6.5, 5.0), body) # gáster
	_ellipse(Vector2(-2.5, 0), Vector2(1.8, 1.6), body) # pecíolo
	_ellipse(Vector2(2.5, 0), Vector2(4.5, 2.8), body) # tórax
	_ellipse(Vector2(9.5, 0), Vector2(3.6, 3.3), body) # cabeza
	draw_circle(Vector2(-10.5, -2.0), 1.4, Color(1, 1, 1, 0.18)) # brillo
	if crumb: # miguita en las mandíbulas
		draw_circle(Vector2(15.5, 0), 3.0, Color(0.95, 0.85, 0.55))
	draw_set_transform(Vector2.ZERO)


func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 14:
		var t := k * TAU / 14.0
		pts.append(c + Vector2(cos(t) * r.x, sin(t) * r.y))
	draw_colored_polygon(pts, col)
