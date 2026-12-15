extends Control
## Minijuego de captura: un marcador va y viene por una barra; pulsa Espacio dentro de la zona verde.
## Fallar una vez asusta a la hormiga (huye); fallar dos veces, se escapa.

signal finished(ant: Node3D, result: String) # "ok", "fail" (huye) o "escape"

const BAR := Vector2(420, 26)

var ant: Node3D = null
var marker := 0.0 # 0..1 a lo largo de la barra
var zone_center := 0.5
var zone_width := 0.2
var speed := 1.0 # recorridos por segundo
var _dir := 1.0
var _rng := RandomNumberGenerator.new()


## Ancho de la zona verde (fracción de la barra). Con lupa y agachado es más fácil.
static func window_width(caste: String, fov: float, crouched: bool) -> float:
	var w := 0.16
	if fov <= 30.0:
		w *= 1.5
	if crouched:
		w *= 1.3
	if caste == "obrera":
		w *= 0.7 # pequeñas y nerviosas
	return minf(w, 0.6)


## Las obreras corren más que las reinas (las reinas van cargadas tras el vuelo).
static func marker_speed(caste: String, spooked: int) -> float:
	var s: float = {"reina": 0.9, "reina_alada": 1.0, "macho": 1.1, "obrera": 1.4}[caste]
	return s * (1.0 + 0.4 * spooked) # si ya la asustaste, más difícil


static func is_hit(m: float, center: float, width: float) -> bool:
	return absf(m - center) <= width / 2.0


func _ready() -> void:
	_rng.randomize()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func start(a: Node3D, fov: float, crouched: bool) -> void:
	ant = a
	ant.set_process(false) # se queda quieta mientras le acercas el bote
	zone_width = window_width(a.caste, fov, crouched)
	zone_center = _rng.randf_range(zone_width / 2.0, 1.0 - zone_width / 2.0)
	speed = marker_speed(a.caste, a.spooked)
	marker = 0.0
	_dir = 1.0
	visible = true


func active() -> bool:
	return visible


## Se llama al pulsar Espacio.
func try_hit() -> void:
	var a := ant
	var result := "ok" if is_hit(marker, zone_center, zone_width) else ("escape" if a.spooked >= 1 else "fail")
	cancel()
	finished.emit(a, result)


func cancel() -> void:
	if is_instance_valid(ant):
		ant.set_process(true)
	ant = null
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(ant):
		cancel()
		return
	marker += _dir * speed * delta
	if marker > 1.0 or marker < 0.0:
		_dir = -_dir
		marker = clampf(marker, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	var origin := Vector2((vp.x - BAR.x) / 2.0, vp.y * 0.62)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.96, 0.92, 0.83, 0.95)
	panel.set_border_width_all(2)
	panel.border_color = Color(0.47, 0.31, 0.17)
	panel.set_corner_radius_all(10)
	draw_style_box(panel, Rect2(origin - Vector2(14, 40), BAR + Vector2(28, 58)))
	draw_string(get_theme_default_font(), origin + Vector2(0, -12), "ESPACIO  cerrar el bote en la zona verde      Q  cancelar",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.27, 0.17, 0.08))
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.78, 0.68, 0.53)
	track.set_corner_radius_all(6)
	draw_style_box(track, Rect2(origin, BAR))
	var zone := StyleBoxFlat.new()
	zone.bg_color = Color(0.3, 0.58, 0.22)
	zone.set_corner_radius_all(6)
	draw_style_box(zone, Rect2(origin + Vector2((zone_center - zone_width / 2.0) * BAR.x, 0), Vector2(zone_width * BAR.x, BAR.y)))
	var x := origin.x + marker * BAR.x
	draw_rect(Rect2(x - 3, origin.y - 5, 6, BAR.y + 10), Color(0.27, 0.17, 0.08))
