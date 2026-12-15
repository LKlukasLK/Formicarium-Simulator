extends Node3D
## Bicho vivo de la zona de forrajeo (grillo, cochinilla, gusano de la harina, mosca o araña): anda al azar
## dentro de la arena, el grillo y la mosca dan saltos. Muerto queda patas arriba.

const BUGS := preload("res://data/bugs.gd").BUGS
const Tex := preload("res://scripts/tex.gd")

var kind := ""
var dead := false
var area := Rect2() # en x/z del padre
var floor_y := 0.0
var heading := 0.0
var _pause := 0.0
var _hop := 0.0 # tiempo que le queda en el aire
var _rng := RandomNumberGenerator.new()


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
	_build()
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
		return
	position.y = floor_y
	if _pause > 0.0:
		_pause -= delta
		return
	if _rng.randf() < delta * 0.5:
		_pause = _rng.randf_range(0.4, 2.0)
	elif d.hop and _rng.randf() < delta * 0.25:
		_hop = 0.4
	heading += _rng.randf_range(-2.5, 2.5) * delta
	_move(d.speed * delta)


func _move(step: float) -> void:
	var p := position + Vector3(cos(heading), 0, -sin(heading)) * step
	if not area.has_point(Vector2(p.x, p.z)): # choca con el cristal: da media vuelta
		heading += PI + _rng.randf_range(-0.6, 0.6)
		return
	position.x = p.x
	position.z = p.z
	rotation.y = heading


func _build() -> void:
	var d: Dictionary = BUGS[kind]
	var s: Vector3 = d.size
	var col: Color = d.color
	var h := s.y * 0.6 # el cuerpo va un poco levantado sobre las patas
	match kind:
		"arana": # abdomen grande detrás y cefalotórax delante
			_blob(Vector3(-s.x * 0.35, h, 0), Vector3(s.x * 0.45, s.y * 0.5, s.z * 0.45), col)
			_blob(Vector3(s.x * 0.25, h * 0.9, 0), Vector3(s.x * 0.3, s.y * 0.35, s.z * 0.32), col.darkened(0.2))
		"tenebrio", "cochinilla": # cuerpo segmentado
			var n := 5 if kind == "tenebrio" else 6
			for i in n:
				var x := (float(i) / (n - 1) - 0.5) * s.x * 0.85
				var shrink := 1.0 - absf(float(i) / (n - 1) - 0.5) * (0.4 if kind == "cochinilla" else 0.15)
				_blob(Vector3(x, h, 0), Vector3(s.x / n * 0.75, s.y * 0.5 * shrink, s.z * 0.5 * shrink), col.lightened(0.06 * (i % 2)))
		_: # grillo y mosca: abdomen, tórax y cabeza
			_blob(Vector3(-s.x * 0.2, h, 0), Vector3(s.x * 0.35, s.y * 0.45, s.z * 0.45), col)
			_blob(Vector3(s.x * 0.2, h * 1.05, 0), Vector3(s.x * 0.18, s.y * 0.45, s.z * 0.45), col.darkened(0.15))
			_blob(Vector3(s.x * 0.4, h, 0), Vector3(s.x * 0.12, s.y * 0.38, s.z * 0.4), col.darkened(0.25))
	var legs: int = d.legs
	var leg_len := s.z * (2.2 if kind == "arana" else (0.5 if kind == "cochinilla" else 1.0))
	for side in [-1, 1]:
		for i in legs:
			var x := (float(i) / maxf(1.0, legs - 1) - 0.5) * s.x * (0.5 if kind == "arana" else 0.6) + (s.x * 0.2 if kind == "arana" else 0.0)
			var foot := Vector3(x + (x * 0.6 if kind == "arana" else 0.0), 0.0, side * (s.z * 0.5 + leg_len))
			if kind == "grillo_vivo" and i == legs - 1:
				foot.x -= s.x * 0.45 # las patas de atrás, largas, para saltar
			var lift: float = {"arana": 0.8, "cochinilla": -0.2, "tenebrio": -0.2}.get(kind, 0.3) # bajo el caparazón, las patas no asoman
			var knee := Vector3((x + foot.x) / 2.0, h + s.y * lift, (side * s.z * 0.5 + foot.z) / 2.0)
			_stick(Vector3(x, h, side * s.z * 0.3), knee, col.darkened(0.3), s.z * 0.08)
			_stick(knee, foot, col.darkened(0.3), s.z * 0.06)
	if d.antennae > 0.0:
		for side in [-1, 1]:
			_stick(Vector3(s.x * 0.45, h * 1.1, side * s.z * 0.1),
				Vector3(s.x * 0.45 + d.antennae, h * 1.6, side * d.antennae * 0.4), col.darkened(0.3), s.z * 0.04)
	if kind == "mosca":
		var wing := StandardMaterial3D.new()
		wing.albedo_color = Color(0.85, 0.88, 0.95, 0.4)
		wing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wing.cull_mode = BaseMaterial3D.CULL_DISABLED
		for side in [-1, 1]:
			var q := QuadMesh.new()
			q.size = Vector2(s.x * 0.8, s.z * 0.9)
			var m := MeshInstance3D.new()
			m.mesh = q
			m.material_override = wing
			m.position = Vector3(-s.x * 0.15, h + s.y * 0.5, side * s.z * 0.45)
			m.rotation = Vector3(-PI / 2.0, side * 0.35, 0)
			add_child(m)


func _blob(pos: Vector3, radii: Vector3, color: Color) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	var m := MeshInstance3D.new()
	m.mesh = sphere
	m.material_override = Tex.chitin(color)
	m.scale = radii
	m.position = pos
	add_child(m)


func _stick(a: Vector3, b: Vector3, color: Color, thick: float) -> void:
	var cap := CapsuleMesh.new()
	cap.radius = thick / 2.0
	cap.height = a.distance_to(b) + thick
	cap.radial_segments = 6
	cap.rings = 1
	var m := MeshInstance3D.new()
	m.mesh = cap
	m.material_override = Tex.chitin(color)
	m.position = (a + b) / 2.0
	m.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	add_child(m)
