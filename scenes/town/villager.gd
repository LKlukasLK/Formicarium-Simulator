extends Node3D
## Vecino del pueblo: muñeco hecho de piezas que pasea por su ruta, se para a ratos y
## por la noche se mete en casa (desaparece). Choca con el jugador.

const Tex := preload("res://scripts/tex.gd")
const SPEED := 1.1

var who: Dictionary # nombre, papel, colores y ruta (ver town.gd)
var head := Node3D.new() # punto al que se apunta para saber quién es
var talking := false # mientras hablas con él se queda quieto mirándote
var _route: PackedVector3Array
var _next := 1
var _pause := 0.0
var _t := 0.0
var _legs: Array = []
var _arms: Array = []
var _body := AnimatableBody3D.new()
var _rng := RandomNumberGenerator.new()


func setup(data: Dictionary) -> Node3D:
	who = data
	_route = data.route
	position = _route[0]
	_rng.seed = hash(data.name)
	return self


func _ready() -> void:
	var skin: Color = who.skin
	var shirt: Color = who.shirt
	var pants: Color = who.pants
	var s: float = who.get("height", 1.0)
	scale = Vector3.ONE * s
	for side in [-1, 1]: # piernas y brazos cuelgan de un pivote para poder balancearlos al andar
		var hip := Node3D.new()
		hip.position = Vector3(0, 0.9, 0.1 * side)
		add_child(hip)
		_part(hip, CapsuleMesh.new(), Vector3(0, -0.45, 0), Vector3(0.075, 0.9, 0), pants)
		_part(hip, BoxMesh.new(), Vector3(0.05, -0.88, 0), Vector3(0.24, 0.07, 0.1), Color(0.15, 0.12, 0.1)) # zapato
		_legs.append(hip)
		var shoulder := Node3D.new()
		shoulder.position = Vector3(0, 1.42, 0.22 * side)
		add_child(shoulder)
		_part(shoulder, CapsuleMesh.new(), Vector3(0, -0.3, 0), Vector3(0.06, 0.62, 0), shirt)
		_part(shoulder, SphereMesh.new(), Vector3(0, -0.62, 0), Vector3(0.055, 0.11, 0), skin, false) # mano
		_arms.append(shoulder)
	_part(self, CapsuleMesh.new(), Vector3(0, 1.2, 0), Vector3(0.2, 0.68, 0), shirt) # cuerpo
	if who.get("skirt", false):
		var skirt := CylinderMesh.new()
		skirt.top_radius = 0.2
		skirt.bottom_radius = 0.3
		skirt.height = 0.5
		_part(self, skirt, Vector3(0, 0.75, 0), Vector3.ZERO, pants)
	_part(self, SphereMesh.new(), Vector3(0, 1.68, 0), Vector3(0.13, 0.28, 0), skin, false) # cabeza
	_part(self, SphereMesh.new(), Vector3(-0.02, 1.73, 0), Vector3(0.137, 0.22, 0), who.hair, false) # pelo
	for side in [-1, 1]: # ojos
		_part(self, SphereMesh.new(), Vector3(0.12, 1.7, 0.045 * side), Vector3(0.016, 0.032, 0), Color(0.05, 0.05, 0.05), false)
	if who.get("hat", false): # sombrero de paja
		var brim := CylinderMesh.new()
		brim.top_radius = 0.26
		brim.bottom_radius = 0.26
		brim.height = 0.02
		_part(self, brim, Vector3(0, 1.82, 0), Vector3.ZERO, Color(0.85, 0.75, 0.45))
		var crown := CylinderMesh.new()
		crown.top_radius = 0.12
		crown.bottom_radius = 0.14
		crown.height = 0.12
		_part(self, crown, Vector3(0, 1.88, 0), Vector3.ZERO, Color(0.85, 0.75, 0.45))
	head.position = Vector3(0, 1.65, 0)
	add_child(head)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.75
	col.shape = cap
	col.position.y = 0.88
	_body.add_child(col)
	add_child(_body)


## Pieza del muñeco. size: (radio, alto) para cápsulas y esferas, o tamaño de la caja; Vector3.ZERO = ya configurada.
func _part(parent: Node3D, mesh: PrimitiveMesh, pos: Vector3, size: Vector3, color: Color, cloth := true) -> void:
	if mesh is CapsuleMesh:
		mesh.radius = size.x
		mesh.height = size.y
	elif mesh is SphereMesh:
		mesh.radius = size.x
		mesh.height = size.y
	elif mesh is BoxMesh:
		mesh.size = size
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Tex.tinted(Tex.fabric(), color, 1.1) if cloth else _skin(color)
	m.position = pos
	parent.add_child(m)


func _skin(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	return m


## De día pasea; de noche (de 22 a 7 h) está en casa.
func _physics_process(delta: float) -> void:
	var awake := GameState.hour >= 7.0 and GameState.hour < 22.0
	visible = awake
	_body.process_mode = Node.PROCESS_MODE_INHERIT if awake else Node.PROCESS_MODE_DISABLED
	if not awake or _route.size() < 2 or GameState.paused:
		return
	if talking:
		_swing(0.0)
		return
	if _pause > 0.0:
		_pause -= delta
		_swing(0.0)
		return
	var to := _route[_next] - position
	to.y = 0.0
	var step := SPEED * delta
	if to.length() <= step:
		position = Vector3(_route[_next].x, position.y, _route[_next].z)
		_next = (_next + 1) % _route.size()
		if _rng.randf() < 0.3: # se para a mirar algo
			_pause = _rng.randf_range(2.0, 6.0)
		return
	position += to.normalized() * step
	rotation.y = atan2(-to.z, to.x) # el muñeco mira hacia +X
	_t += delta * 6.0
	_swing(sin(_t) * 0.5)


## Se gira hacia un punto (el jugador, al hablarle).
func face(p: Vector3) -> void:
	var to := p - global_position
	rotation.y = atan2(-to.z, to.x)


func _swing(a: float) -> void:
	for i in 2:
		_legs[i].rotation.z = a * (1 if i == 0 else -1)
		_arms[i].rotation.z = -a * 0.8 * (1 if i == 0 else -1)
