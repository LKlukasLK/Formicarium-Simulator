extends Node3D
## Una hormiga: se dibuja con formas simples y camina al azar alrededor de su casa.

const Tex := preload("res://scripts/tex.gd")

# shortcut: hormigas al doble de su tamaño real para que se encuentren; bajar a 1.0 si con la lupa basta
const VISUAL_SCALE := 2.0

var species: Dictionary
var caste := "obrera" # "reina" (sin alas, fecundada), "reina_alada", "macho", "obrera", "mayor" o "soldado"
var home := Vector3.ZERO # en coordenadas del padre
var radius := 1.0
var scale_factor := VISUAL_SCALE # dentro de los tubos van a tamaño real (1.0)
var bounds_z := INF # dentro de un tubo: no puede salirse a los lados
var expires_at := INF # en horas de juego (GameState.total_hours)
var length := 0.01
var heading := 0.0
var _pause := 0.0
var spooked := 0 # veces que intentaste capturarla y fallaste
var path := PackedVector3Array() # ruta de ida y vuelta (rastro de feromonas); vacía = paseo libre
var carry_color := Color.TRANSPARENT # lo que trae de vuelta (comida o basura)
var prey: Node3D # bicho de la zona de forrajeo al que persigue; muerto, se queda rondándolo
var _pi := 0
var _pdir := 1
var _carry: MeshInstance3D
var _flee := 0.0 # segundos que le quedan huyendo
# Forrajeo libre en la zona de forrajeo (ver forage): "salir" → "buscar" → "volver" → "entrar" → "salir"…
var arena: Node3D # el hueco del nido (tube_view): rejilla de feromonas y comida
var mode := ""
var _route := PackedVector3Array() # del nido a la puerta de la arena
var _search := 0.0 # segundos buscando sin encontrar nada
var _rng := RandomNumberGenerator.new()


func setup(sp: Dictionary, c: String, home_: Vector3, radius_: float, expires := INF) -> Node3D:
	species = sp
	caste = c
	home = home_
	position = home_
	radius = radius_
	expires_at = expires
	return self


func _ready() -> void:
	_rng.randomize()
	heading = _rng.randf() * TAU
	if caste in ["mayor", "soldado"]:
		length = species.poly.size * scale_factor
	else:
		length = species.sizes["reina" if caste.begins_with("reina") else caste] * scale_factor
	_build()
	if not path.is_empty():
		position = path[_pi]
		_pdir = -1 if _pi == path.size() - 1 else 1
		_pi += _pdir


## Hace que vaya y vuelva por una ruta, trayendo algo de vuelta (rastro de feromonas).
func follow(route: PackedVector3Array, carry: Color, start := 0) -> void:
	path = route
	carry_color = carry
	_pi = clampi(start, 0, route.size() - 1)


func _process(delta: float) -> void:
	if _flee > 0.0:
		_flee -= delta
		position += Vector3(cos(heading), 0.0, -sin(heading)) * length * 10.0 * delta
		return
	if _pause > 0.0:
		_pause -= delta
		return
	if prey != null:
		_hunt(delta)
		return
	if mode != "":
		_forage(delta)
		return
	if not path.is_empty():
		_walk_path(delta)
		return
	if _rng.randf() < delta * 0.4:
		_pause = _rng.randf_range(0.3, 1.5) # se para a "oler"
	heading += _rng.randf_range(-3.0, 3.0) * delta
	var to_home := home - position
	to_home.y = 0.0
	if to_home.length() > radius:
		heading = atan2(-to_home.z, to_home.x) # vuelve hacia casa
	var speed := length * (3.0 if caste == "obrera" else 1.8)
	position += Vector3(cos(heading), 0.0, -sin(heading)) * speed * delta
	position.z = clampf(position.z, home.z - bounds_z, home.z + bounds_z)
	rotation.y = heading


func _walk_path(delta: float) -> void:
	var target := path[_pi]
	var to := target - position
	var step := length * 2.5 * delta
	if to.length() <= step:
		position = target
		if _pi == path.size() - 1 or _pi == 0:
			_pdir = -1 if _pi == path.size() - 1 else 1
			_pause = _rng.randf_range(0.5, 1.5) # coge la comida / deja la carga
			if _carry:
				_carry.visible = _pdir == -1 # vuelve cargada
		_pi += _pdir
		return
	position += to.normalized() * step
	if Vector2(to.x, to.z).length() > 0.0001: # subiendo en vertical no cambia de rumbo
		heading = atan2(-to.z, to.x)
	rotation.y = heading
	rotation.z = atan2(to.y, Vector2(to.x, to.z).length()) # se inclina en las cuestas y los puentes


## Forrajera de verdad: sale por `route` a la arena, busca al azar oliendo las feromonas, y al
## encontrar comida vuelve a la puerta marcando el camino. Así el rastro sale solo de lo que hacen.
func forage(arena_: Node3D, route: PackedVector3Array, in_arena: bool, start := 0) -> void:
	arena = arena_
	_route = route
	carry_color = Color(1, 1, 1) # crea la carga; el color se pone al cogerla
	if in_arena:
		mode = "buscar"
		position = route[-1] + Vector3(_rng.randf_range(-0.03, 0.0), 0, _rng.randf_range(0.0, 0.03))
	else:
		mode = "salir"
		_pi = clampi(start, 0, route.size() - 1)
		position = route[_pi]


func _forage(delta: float) -> void:
	var speed := length * 2.5
	match mode:
		"salir", "entrar":
			var last := _route.size() - 1 if mode == "salir" else 0
			var to := _route[_pi] - position
			if to.length() <= speed * delta:
				position = _route[_pi]
				if _pi == last:
					if mode == "salir":
						mode = "buscar"
						_search = 0.0
						heading = PI + _rng.randf_range(-0.8, 0.8) # entra en la arena mirando hacia dentro
					else:
						mode = "salir"
						_pause = _rng.randf_range(1.0, 3.0) # deja la comida dentro
						if _carry:
							_carry.visible = false
				else:
					_pi += 1 if mode == "salir" else -1
				return
			position += to.normalized() * speed * delta
			if Vector2(to.x, to.z).length() > 0.0001:
				heading = atan2(-to.z, to.x)
			rotation.z = atan2(to.y, Vector2(to.x, to.z).length())
		"buscar":
			_search += delta
			var food: Array = arena.food_near(position, 0.008)
			if not food.is_empty():
				var to: Vector3 = food[0] - position
				to.y = 0.0
				if to.length() < length:
					mode = "volver" # la coge
					_pause = _rng.randf_range(0.5, 1.2)
					if _carry:
						_carry.visible = true
						_carry.material_override = _mat(food[1])
					return
				heading = atan2(-to.z, to.x)
			elif _search > 30.0:
				mode = "volver" # se rinde y vuelve sin nada
				return
			else:
				_smell(delta)
			_step_in_arena(speed * delta)
		"volver":
			var to: Vector3 = _route[-1] - position
			to.y = 0.0
			if to.length() < length:
				mode = "entrar"
				_pi = _route.size() - 1
				return
			heading = atan2(-to.z, to.x) + _rng.randf_range(-0.4, 0.4)
			if _carry and _carry.visible:
				arena.pher_add(position, delta * 3.0)
			_step_in_arena(speed * delta)
	rotation.y = heading


## Paseo al azar, pero con tres "sensores" delante: tira hacia el lado que más huele a feromona.
func _smell(delta: float) -> void:
	if _rng.randf() < delta * 0.3:
		_pause = _rng.randf_range(0.3, 1.0)
	heading += _rng.randf_range(-2.5, 2.5) * delta
	var best := 0.05
	var turn := 0.0
	for a in [-0.6, 0.0, 0.6]:
		var h: float = heading + a
		var v: float = arena.pher_at(position + Vector3(cos(h), 0, -sin(h)) * length * 2.5)
		if v > best:
			best = v
			turn = a
	heading += turn * minf(1.0, delta * 8.0)


func _step_in_arena(step: float) -> void:
	var next := position + Vector3(cos(heading), 0.0, -sin(heading)) * step
	var r: Rect2 = arena.ARENA.grow(-length)
	if not r.has_point(Vector2(next.x, next.z)):
		heading += PI + _rng.randf_range(-0.6, 0.6) # choca con el cristal y da la vuelta
	# la puerta está pegada al cristal: la metemos dentro en vez de dejarla atascada
	position = Vector3(clampf(next.x, r.position.x, r.end.x), next.y, clampf(next.z, r.position.y, r.end.y))
	rotation.z = 0.0


## Va a por el bicho y, al alcanzarlo, le da vueltas mordiéndolo. Si muere, se queda alrededor.
func _hunt(delta: float) -> void:
	if not is_instance_valid(prey):
		prey = null
		return
	if prey.dead:
		home = prey.position
		radius = length * 1.5
		prey = null
		return
	var to := prey.position - position
	to.y = 0.0
	if to.length() > length * 0.9:
		heading = atan2(-to.z, to.x)
		position += to.normalized() * length * 3.5 * delta
	else:
		heading += _rng.randf_range(-8.0, 8.0) * delta # forcejea pegada al bicho
	rotation.y = heading


## Se asusta: corre en línea recta un rato y se aleja de su sitio.
func flee(from: Vector3) -> void:
	spooked += 1
	var away := position - from
	heading = atan2(-away.z, away.x) + _rng.randf_range(-0.5, 0.5)
	_flee = 1.5
	_pause = 0.0
	radius *= 2.0


func _build() -> void:
	var L := length
	var cols: Array = species.colors
	if caste == "macho": # los machos suelen ser más oscuros
		cols = cols.map(func(c): return c.darkened(0.5))
	var gaster_r := L * (0.22 if caste.begins_with("reina") else 0.17)
	var h := gaster_r # altura del cuerpo: el gáster toca el suelo
	_ellipsoid(gaster_r, Vector3(1.3, 0.9, 1.0), Vector3(-0.27 * L, h, 0), cols[2], true)
	_ellipsoid(L * 0.05, Vector3.ONE, Vector3(-0.08 * L, h, 0), cols[1]) # pecíolo
	_ellipsoid(L * 0.1, Vector3(1.6, 1.0, 0.9), Vector3(0.08 * L, h * 1.05, 0), cols[1]) # tórax
	var head: float = species.poly.head if caste in ["mayor", "soldado"] else 1.0 # mayores y soldados: cabezones
	_ellipsoid(L * 0.11 * head, Vector3(1.1, 0.9, 1.0), Vector3((0.33 + 0.05 * (head - 1.0)) * L, h, 0), cols[0]) # cabeza
	var leg_col: Color = cols[1].darkened(0.3)
	var head_pos := Vector3((0.33 + 0.05 * (head - 1.0)) * L, h, 0)
	var head_r := L * 0.11 * head
	for side in [-1, 1]:
		for a in [40.0, 90.0, 140.0]: # patas: fémur hacia arriba y fuera, tibia hasta el suelo
			var yaw: float = deg_to_rad(a) * side
			var knee: Vector3 = _stick(Vector3(0.08 * L, h, 0), yaw, L * 0.26, 0.6, leg_col, L * 0.03)
			_stick(knee, yaw + deg_to_rad(12.0 if a < 90.0 else -12.0) * side, L * 0.34, -1.0, leg_col, L * 0.022)
		# antenas acodadas (lo que distingue a una hormiga de otros insectos): escapo largo y funículo
		var elbow: Vector3 = _stick(head_pos + Vector3(head_r * 0.7, head_r * 0.4, 0), deg_to_rad(-35.0) * side, L * 0.2, 0.55, leg_col, L * 0.02)
		_stick(elbow, deg_to_rad(-12.0) * side, L * 0.24, -0.35, leg_col, L * 0.016)
		_stick(head_pos + Vector3(head_r * 0.9, -head_r * 0.25, head_r * 0.3 * side), deg_to_rad(-25.0) * side, # hacia delante y hacia dentro
			L * 0.09, -0.15, cols[0].darkened(0.4), L * 0.025) # mandíbula
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = head_r * 0.28
		es.height = head_r * 0.4
		es.radial_segments = 8
		es.rings = 4
		eye.mesh = es
		eye.material_override = _mat(Color(0.03, 0.03, 0.03))
		eye.position = head_pos + Vector3(head_r * 0.25, head_r * 0.35, head_r * 0.85 * side)
		add_child(eye)
	if carry_color.a > 0.0: # carga entre las mandíbulas
		_carry = MeshInstance3D.new()
		var cs := SphereMesh.new()
		cs.radius = L * 0.09
		cs.height = L * 0.18
		cs.material = _mat(carry_color)
		_carry.mesh = cs
		_carry.position = Vector3(0.5 * L, h, 0)
		_carry.visible = false
		add_child(_carry)
	if caste in ["reina_alada", "macho"]:
		for side in [-1, 1]:
			var wing := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(L * 0.8, L * 0.28)
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.7, 0.72, 0.78, 0.55) # alas ahumadas, que se vean sobre suelo claro
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			q.material = m
			wing.mesh = q
			wing.position = Vector3(-0.3 * L, h * 1.7, 0.1 * L * side)
			wing.rotation = Vector3(-PI / 2, 0.15 * side, 0)
			add_child(wing)


func _ellipsoid(r: float, s: Vector3, pos: Vector3, color: Color, gaster := false) -> void:
	var m := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = r
	sphere.height = r * 2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	sphere.material = _body_mat(color, gaster)
	m.mesh = sphere
	m.scale = s
	m.position = pos
	add_child(m)


## Palito que sale de `from` girado `yaw` en horizontal y `pitch` en vertical (patas, antenas y
## mandíbulas). Devuelve dónde acaba, para encadenar el siguiente tramo.
func _stick(from: Vector3, yaw: float, long: float, pitch: float, color: Color, thick := -1.0) -> Vector3:
	var dir := Vector3(cos(yaw), 0, sin(yaw)).rotated(Vector3(-sin(yaw), 0, cos(yaw)), pitch).normalized()
	var w := long * 0.06 if thick < 0.0 else thick
	var m := MeshInstance3D.new()
	var b := CapsuleMesh.new() # redondeado: las articulaciones no se ven como cajas
	b.radius = w / 2.0
	b.height = long + w
	b.radial_segments = 6
	b.rings = 1
	m.mesh = b
	m.material_override = _mat(color)
	m.position = from + dir * long / 2.0
	m.basis = _basis_x(dir) * Basis(Vector3.BACK, PI / 2.0) # la cápsula va en Y: la tumbamos sobre X
	add_child(m)
	return from + dir * long


func _basis_x(x: Vector3) -> Basis:
	var z := x.cross(Vector3.UP)
	if z.length() < 0.01:
		z = Vector3.BACK
	z = z.normalized()
	return Basis(x, z.cross(x).normalized(), z)


func _mat(color: Color) -> StandardMaterial3D:
	return Tex.chitin(color) # compartido por color: muchas hormigas, pocos materiales


## Cabeza, tórax y gáster: las híbridas tienen brillo metálico o arcoíris; las que brillan de noche,
## solo en el gáster (data/hybrids.gd).
func _body_mat(color: Color, gaster: bool) -> Material:
	if not species.has("shine"):
		return _mat(color)
	return Tex.chitin_fx(color, species.shine, species.glow if gaster else null, species.prism)
