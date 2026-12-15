extends Node3D
## Bicho vivo de la zona de forrajeo (grillo, cochinilla, gusano de la harina, mosca o araña): anda al azar
## dentro de la arena moviendo las patas, el grillo y la mosca dan saltos y el gusano ondula. Muerto queda
## patas arriba. Las medidas de los modelos van en milímetros (MM) y miran hacia +X.

const BUGS := preload("res://data/bugs.gd").BUGS
const Tex := preload("res://scripts/tex.gd")
const MM := 0.001

var kind := ""
var dead := false
var rotten := false # cazado hace días y sin limpiar: oscuro y verdoso
var area := Rect2() # en x/z del padre
var floor_y := 0.0
var heading := 0.0
var _pause := 0.0
var _hop := 0.0 # tiempo que le queda en el aire
var _walk := 0.0 # fase del paso
var _legs := [] # [pivote de la cadera, fase]: se balancean al andar
var _segs := [] # segmentos del gusano: ondulan
var _wings := [] # [pivote, lado]: la mosca las bate al saltar
var _rng := RandomNumberGenerator.new()
static var _wing_tex: ImageTexture


func setup(kind_: String, area_: Rect2, floor_y_: float, dead_: bool, seed_: int) -> Node3D:
	kind = kind_
	var sz: Vector3 = BUGS[kind].size
	area = area_.grow(-maxf(sz.x * 0.5, sz.z * (2.7 if kind == "arana" else 1.5))) # que las patas no atraviesen el cristal
	floor_y = floor_y_
	dead = dead_
	_rng.seed = seed_
	position = Vector3(_rng.randf_range(area.position.x, area.end.x), floor_y, _rng.randf_range(area.position.y, area.end.y))
	heading = _rng.randf() * TAU
	rotation.y = heading
	return self


func _ready() -> void:
	match kind:
		"grillo_vivo": _cricket()
		"cochinilla": _woodlouse()
		"tenebrio": _mealworm()
		"mosca": _fly()
		"arana": _spider()
	if dead: # patas arriba
		rotation.z = PI
		position.y = floor_y + BUGS[kind].size.y * 1.2


func _process(delta: float) -> void:
	if dead:
		return
	var d: Dictionary = BUGS[kind]
	if _hop > 0.0:
		_hop -= delta
		position.y = floor_y + sin(clampf(_hop / 0.4, 0.0, 1.0) * PI) * 0.012
		_move(d.speed * 3.0 * delta)
		_animate(delta, true, true)
		return
	position.y = floor_y
	if _pause > 0.0:
		_pause -= delta
		_animate(delta, false)
		return
	if _rng.randf() < delta * 0.5:
		_pause = _rng.randf_range(0.4, 2.0)
	elif d.hop and _rng.randf() < delta * 0.25:
		_hop = 0.4
	heading += _rng.randf_range(-2.5, 2.5) * delta
	_move(d.speed * delta)
	_animate(delta, true)


func _move(step: float) -> void:
	var p := position + Vector3(cos(heading), 0, -sin(heading)) * step
	if not area.has_point(Vector2(p.x, p.z)): # choca con el cristal: da media vuelta
		heading += PI + _rng.randf_range(-0.6, 0.6)
		return
	position.x = p.x
	position.z = p.z
	rotation.y = heading


## Patas en trípode alterno, el gusano ondula y la mosca bate las alas en el aire.
func _animate(delta: float, moving: bool, flying := false) -> void:
	if moving:
		_walk += delta * BUGS[kind].speed / 0.0015 # más deprisa cuanto más rápido anda
	for l in _legs:
		var target: float = sin(_walk + l[1]) * 0.35 if moving and not flying else 0.0
		l[0].rotation.y = lerpf(l[0].rotation.y, target, minf(1.0, delta * 20.0))
	for i in _segs.size():
		_segs[i].position.z = sin(_walk * 0.7 - i * 0.6) * 0.3 * MM
	for w in _wings:
		var flap := sin(Time.get_ticks_msec() * 0.12) * 0.7 + 0.5 if flying else 0.0
		w[0].rotation.x = -w[1] * (0.25 + flap) # en reposo, algo levantadas


# ---------------------------------------------------------------- modelos

## Grillo: cabeza redonda, pronoto, alas plegadas sobre el abdomen, patas de atrás gruesas para saltar,
## antenas largas y dos cercos detrás.
func _cricket() -> void:
	var body := Color(0.2, 0.13, 0.07)
	var wing := Color(0.32, 0.22, 0.12)
	var leg := Color(0.28, 0.18, 0.09)
	_ell(Vector3(-2.0, 2.2, 0), Vector3(3.6, 1.6, 2.0), body) # abdomen
	_ell(Vector3(2.2, 2.6, 0), Vector3(1.6, 1.5, 1.9), body.darkened(0.15)) # pronoto
	_ell(Vector3(4.3, 2.5, 0), Vector3(1.6, 1.7, 1.7), body.darkened(0.3)) # cabeza
	_ell(Vector3(5.5, 1.6, 0), Vector3(0.5, 0.6, 0.8), leg) # boca
	for s in [-1, 1]:
		_ell(Vector3(4.8, 3.2, s * 1.25), Vector3(0.55, 0.6, 0.45), Color(0.05, 0.04, 0.03)) # ojos
		_ell(Vector3(-0.9, 3.5, s * 0.6), Vector3(4.2, 0.35, 1.3), wing) # alas plegadas
		_chain(self, Vector3(-5.4, 2.4, s * 0.4), [Vector3(-8.6, 3.0, s * 1.6)], [0.2, 0.06], leg) # cercos
		_chain(self, Vector3(5.3, 3.4, s * 0.6), [Vector3(8.0, 4.6, s * 2.0), Vector3(12.0, 4.8, s * 4.0),
			Vector3(16.0, 4.0, s * 6.5)], [0.1, 0.08, 0.06, 0.04], leg) # antenas
		_leg(Vector3(3.0, 1.6, s * 1.0), [Vector3(3.8, 2.6, s * 3.0), Vector3(5.4, 0, s * 3.8)], [0.35, 0.25, 0.12], leg, 0, s)
		_leg(Vector3(1.6, 1.5, s * 1.1), [Vector3(1.0, 2.6, s * 3.4), Vector3(0.2, 0, s * 4.6)], [0.35, 0.25, 0.12], leg, 1, s)
		_leg(Vector3(0.4, 1.6, s * 1.2), [Vector3(-4.2, 4.6, s * 3.0), Vector3(-7.5, 0.4, s * 3.6), Vector3(-8.6, 0, s * 3.9)],
			[0.9, 0.45, 0.2, 0.12], leg, 2, s) # patas saltadoras: fémur gordo hacia arriba


## Cochinilla: caparazón abombado de placas que se solapan, cabeza pequeña con antenas acodadas,
## dos urópodos detrás y siete pares de patitas casi escondidas.
func _woodlouse() -> void:
	var shell := Color(0.38, 0.38, 0.41)
	for i in 10:
		var x := lerpf(3.6, -3.8, i / 9.0)
		var p := sqrt(maxf(0.0, 1.0 - pow((x + 0.1) / 4.6, 2.0)))
		_ell(Vector3(x, 0.7 + i * 0.02, 0), Vector3(1.05, 1.5 * p + 0.25, 2.9 * p + 0.35), shell.lightened(0.08 if i % 2 == 0 else 0.0)) # se solapan como tejas
	_ell(Vector3(4.3, 0.7, 0), Vector3(0.8, 0.7, 1.4), shell.darkened(0.25)) # cabeza
	for s in [-1, 1]:
		_ell(Vector3(4.5, 1.0, s * 1.1), Vector3(0.25, 0.25, 0.2), Color(0.03, 0.03, 0.03)) # ojos
		_chain(self, Vector3(4.9, 0.8, s * 0.8), [Vector3(6.0, 1.4, s * 1.8), Vector3(7.2, 1.2, s * 2.8), Vector3(8.0, 0.6, s * 3.0)],
			[0.2, 0.17, 0.12, 0.07], shell.darkened(0.3)) # antenas
		_chain(self, Vector3(-4.3, 0.4, s * 0.7), [Vector3(-5.3, 0.3, s * 1.1)], [0.28, 0.12], shell.darkened(0.2)) # urópodos
		for i in 7:
			var x := lerpf(3.0, -3.0, i / 6.0)
			_leg(Vector3(x, 0.3, s * 1.6), [Vector3(x + 0.2, 0.5, s * 2.5), Vector3(x + 0.4, 0, s * 3.0)], [0.15, 0.12, 0.08],
				shell.darkened(0.3), i % 2, s)


## Gusano de la harina: trece segmentos dorados con anillos oscuros, cabeza parda, tres pares de patitas
## delante y dos pinchitos en la cola. Ondula al avanzar.
func _mealworm() -> void:
	var gold := Color(0.78, 0.55, 0.24)
	var band := Color(0.52, 0.33, 0.13)
	var h := 1.2
	for i in 13:
		var seg := Node3D.new()
		seg.position = Vector3(6.6 - i * 1.15, h, 0) * MM
		add_child(seg)
		_segs.append(seg)
		var r := 1.2 * (1.0 - maxf(0, i - 9) * 0.14)
		_ell(Vector3.ZERO, Vector3(0.68, r, r), gold.lightened(0.05 * (i % 2)), seg)
		_ell(Vector3(-0.58, 0, 0), Vector3(0.3, r * 0.94, r * 0.94), band, seg) # anillo oscuro en la junta
		if i < 3:
			for s in [-1, 1]:
				_chain(seg, Vector3(0, -0.8, s * 0.6), [Vector3(0.2, -1.0, s * 1.1), Vector3(0.3, -h, s * 1.3)], [0.14, 0.11, 0.07], band)
		if i == 12:
			for s in [-1, 1]:
				_chain(seg, Vector3(-0.6, 0.3, s * 0.3), [Vector3(-1.3, 0.8, s * 0.5)], [0.15, 0.05], band) # urogonfos
	var head := Node3D.new()
	head.position = Vector3(7.6, h, 0) * MM
	add_child(head)
	_segs.push_front(head)
	_ell(Vector3.ZERO, Vector3(0.8, 0.95, 1.05), Color(0.48, 0.28, 0.1), head)
	for s in [-1, 1]:
		_ell(Vector3(0.75, -0.3, s * 0.3), Vector3(0.25, 0.2, 0.2), Color(0.2, 0.1, 0.04), head) # mandíbulas


## Mosca: ojos compuestos rojos, tórax gris con rayas, abdomen moteado, alas transparentes con venas
## y patas negras. Al saltar bate las alas.
func _fly() -> void:
	var grey := Color(0.36, 0.36, 0.38)
	var black := Color(0.06, 0.06, 0.07)
	_ell(Vector3(0.6, 2.3, 0), Vector3(1.5, 1.35, 1.3), grey) # tórax
	for z in [-0.55, 0.0, 0.55]:
		_ell(Vector3(0.5, 3.42, z), Vector3(1.0, 0.18, 0.16), black) # rayas
	_ell(Vector3(-2.0, 2.0, 0), Vector3(2.0, 1.2, 1.35), Color(0.48, 0.42, 0.3)) # abdomen
	for x in [-1.2, -2.6]:
		_ell(Vector3(x, 2.75, 0), Vector3(0.55, 0.5, 1.0), Color(0.22, 0.2, 0.16)) # manchas
	_ell(Vector3(2.4, 2.4, 0), Vector3(0.75, 1.2, 1.2), Color(0.55, 0.5, 0.42)) # cara
	_chain(self, Vector3(2.8, 1.5, 0), [Vector3(3.2, 0.5, 0)], [0.2, 0.28], black) # trompa
	for s in [-1, 1]:
		_ell(Vector3(2.6, 2.75, s * 0.85), Vector3(0.62, 0.95, 0.62), Color(0.5, 0.08, 0.05)) # ojos compuestos
		_wing(Vector3(0.6, 3.5, s * 0.5), s)
		_leg(Vector3(1.6, 1.4, s * 0.6), [Vector3(2.6, 2.7, s * 2.2), Vector3(3.6, 0, s * 3.0)], [0.2, 0.14, 0.08], black, 0, s)
		_leg(Vector3(0.6, 1.3, s * 0.7), [Vector3(0.5, 2.8, s * 2.7), Vector3(0.2, 0, s * 3.6)], [0.2, 0.14, 0.08], black, 1, s)
		_leg(Vector3(-0.3, 1.4, s * 0.6), [Vector3(-1.8, 2.7, s * 2.4), Vector3(-3.4, 0, s * 3.2)], [0.2, 0.14, 0.08], black, 2, s)


## Araña: cefalotórax con una banda clara, abdomen grande con marca dorsal, ojos brillantes delante,
## quelíceros, pedipalpos y ocho patas de tres tramos con las rodillas altas.
func _spider() -> void:
	var brown := Color(0.24, 0.17, 0.11)
	var light := Color(0.55, 0.43, 0.29)
	_ell(Vector3(1.3, 2.4, 0), Vector3(1.7, 1.0, 1.4), brown) # cefalotórax
	_ell(Vector3(1.2, 3.0, 0), Vector3(1.45, 0.45, 0.38), light) # banda (asoma como una raya del caparazón)
	_ell(Vector3(-0.6, 2.4, 0), Vector3(0.5, 0.45, 0.45), brown.darkened(0.3)) # pedicelo
	_ell(Vector3(-2.6, 2.8, 0), Vector3(2.4, 1.6, 1.8), brown.darkened(0.1)) # abdomen
	_ell(Vector3(-2.3, 3.9, 0), Vector3(1.5, 0.55, 0.42), light) # marca dorsal
	for k in 3: # chevrones
		for s in [-1, 1]:
			_ell(Vector3(-3.3 - k * 0.6, 3.75 - k * 0.3, s * 0.6), Vector3(0.28, 0.4, 0.38), light.darkened(0.15))
	for e in [[2.85, 2.9, 0.32, 0.24], [2.75, 3.1, 0.75, 0.15], [2.45, 3.3, 0.45, 0.17], [2.6, 3.05, 0.0, 0.0]]:
		for s in [-1, 1]:
			if e[3] > 0.0:
				_ell(Vector3(e[0], e[1], s * e[2]), Vector3.ONE * e[3], Color(0.02, 0.02, 0.02)) # ojos
	for s in [-1, 1]:
		_ell(Vector3(2.9, 1.8, s * 0.32), Vector3(0.45, 0.65, 0.3), brown.darkened(0.4)) # quelíceros
		_chain(self, Vector3(2.8, 2.0, s * 0.5), [Vector3(3.6, 2.7, s * 1.2), Vector3(4.4, 1.2, s * 1.4)], [0.25, 0.2, 0.15], brown) # pedipalpos
		var angles := [35.0, 75.0, 110.0, 150.0]
		var reach := [1.15, 1.0, 0.9, 1.1]
		for i in 4:
			var a := deg_to_rad(angles[i])
			var dir := Vector3(cos(a), 0, sin(a) * s)
			var hip := Vector3(1.3, 2.3, 0) + dir * 1.2
			var r: float = reach[i]
			_leg(hip, [hip + dir * 3.5 * r + Vector3(0, 3.0, 0), hip + dir * 7.5 * r + Vector3(0, 1.2, 0),
				Vector3(hip.x, 0, hip.z) + dir * 10.0 * r], [0.36, 0.28, 0.18, 0.09], brown, i, s, light)


# ---------------------------------------------------------------- piezas

## Elipsoide en `pos` (mm) con semiejes `r` (mm).
func _ell(pos: Vector3, r: Vector3, color: Color, parent: Node3D = self) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 14
	sphere.rings = 7
	var m := MeshInstance3D.new()
	m.mesh = sphere
	m.material_override = Tex.chitin(color.darkened(0.55).lerp(Color(0.3, 0.33, 0.2), 0.3) if rotten else color)
	m.scale = r * MM
	m.position = pos * MM
	parent.add_child(m)


## Tramos cónicos desde `start` pasando por `pts` (mm), con un radio en cada punto y bolitas en las juntas.
func _chain(parent: Node3D, start: Vector3, pts: Array, radii: Array, color: Color, joint := Color.TRANSPARENT) -> void:
	var a := start
	for i in pts.size():
		var b: Vector3 = pts[i]
		var cyl := CylinderMesh.new()
		cyl.bottom_radius = radii[i] * MM
		cyl.top_radius = radii[i + 1] * MM
		cyl.height = a.distance_to(b) * MM
		cyl.radial_segments = 6
		cyl.rings = 1
		var m := MeshInstance3D.new()
		m.mesh = cyl
		m.material_override = Tex.chitin(color.darkened(0.55).lerp(Color(0.3, 0.33, 0.2), 0.3) if rotten else color)
		m.position = (a + b) / 2.0 * MM
		m.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
		parent.add_child(m)
		if i < pts.size() - 1:
			_ell(b, Vector3.ONE * radii[i + 1] * 1.15, joint if joint.a > 0.0 else color, parent) # junta
		a = b


## Pata que cuelga de un pivote en la cadera, para balancearla al andar. `pair`: 0 delante, 1 medio, 2 detrás...
## Trípode alterno: la de delante y la de detrás de un lado van con la del medio del otro.
func _leg(hip: Vector3, pts: Array, radii: Array, color: Color, pair: int, side: int, joint := Color.TRANSPARENT) -> void:
	var pivot := Node3D.new()
	pivot.position = hip * MM
	add_child(pivot)
	_chain(pivot, Vector3.ZERO, pts.map(func(p): return p - hip), radii, color, joint)
	_legs.append([pivot, PI * float((pair + (1 if side > 0 else 0)) % 2)])


## Ala de mosca: rombo transparente con venas, enganchada al tórax y echada hacia atrás.
func _wing(root: Vector3, side: int) -> void:
	if _wing_tex == null:
		var img := Image.create(128, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 128:
				var u := x / 127.0
				var v := (y - 24.0) / 24.0
				if v * v + pow(u * 2.0 - 1.0, 2.0) * 0.9 < 1.0 - u * 0.15: # silueta ovalada, más estrecha en la raíz
					var vein := absf(v - (u - 0.5) * 0.6) < 0.035 or absf(v + 0.35 - u * 0.2) < 0.03 or absf(v - 0.45 + u * 0.1) < 0.03
					img.set_pixel(x, y, Color(0.25, 0.22, 0.2, 0.6) if vein else Color(0.82, 0.86, 0.95, 0.38))
				else:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
		_wing_tex = ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _wing_tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.2
	var pivot := Node3D.new()
	pivot.position = root * MM
	pivot.rotation.y = side * 0.45 # en V hacia atrás
	add_child(pivot)
	var q := QuadMesh.new()
	q.size = Vector2(6.0, 2.6) * MM
	var m := MeshInstance3D.new()
	m.mesh = q
	m.material_override = mat
	m.rotation = Vector3(-PI / 2.0, 0, 0)
	pivot.rotation.x = -side * 0.25 # algo levantadas, en tejadillo
	m.position = Vector3(-3.0, 0.1, side * 0.5) * MM
	pivot.add_child(m)
	_wings.append([pivot, side])
