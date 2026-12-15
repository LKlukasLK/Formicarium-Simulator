extends Node3D
## Decorado del jardín: texturas, hierba con viento, flores, setos, árboles, muebles y detalles que
## cambian con la estación. Solo es aspecto: las colisiones y las zonas siguen en garden.gd.

const SIZE := Vector2(40, 30)

# Hierba: matas de briznas recortadas de una textura; oscuras en la base, claras en la punta,
# y la punta se mece con el viento. La normal apunta hacia arriba para que se iluminen como un césped.
const GRASS_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D blades : source_color, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);
uniform float wind = 1.0;
void vertex() {
	float t = 1.0 - UV.y; // 0 en la base, 1 en la punta
	float ph = float(INSTANCE_ID) * 0.37;
	VERTEX.x += sin(TIME * 1.6 + ph) * 0.03 * t * t * wind;
	VERTEX.z += cos(TIME * 1.3 + ph) * 0.02 * t * t * wind;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec4 tex = texture(blades, UV);
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz; // también en la cara de atrás: si no, sale negra
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = COLOR.rgb * tex.rgb * mix(0.4, 1.15, 1.0 - UV.y) * tint;
	ROUGHNESS = 0.9;
}
"""
# Por estación: color del césped, flores [margaritas, dientes de león, amapolas], hojas caídas,
# fracción de hojas en los árboles y su tono.
const SEASONS := {
	"Primavera": [Color(1.0, 1.0, 1.0), [400, 220, 120], 40, 1.0, Color(1.1, 1.15, 0.95)],
	"Verano": [Color(1.12, 1.02, 0.72), [140, 90, 160], 120, 1.0, Color(0.95, 1.0, 0.9)],
	"Otoño": [Color(1.0, 0.92, 0.72), [40, 70, 0], 700, 0.7, Color(3.6, 1.7, 0.3)],
	"Invierno": [Color(0.85, 0.95, 0.85), [12, 20, 0], 300, 0.03, Color(2.6, 1.4, 0.6)],
}
const TREES := [Vector3(36.5, 0, 26.5), Vector3(2.5, 0, 9.0)]
const Tex := preload("res://scripts/tex.gd")
# Perfil de maceta de barro (radio, altura): base, cuerpo que se abre, borde grueso y el interior.
const POT_PROFILE := [Vector2(0.0, 0.0), Vector2(0.19, 0.0), Vector2(0.2, 0.02), Vector2(0.255, 0.31),
	Vector2(0.29, 0.315), Vector2(0.295, 0.39), Vector2(0.26, 0.395), Vector2(0.245, 0.37)]

var grass_mat := ShaderMaterial.new()
var lawn_mat: StandardMaterial3D
var flowers: Array = [] # MultiMesh por tipo de flor
var leaves: MultiMesh
var tree_leaves: Array = [] # [MultiMesh, material] por árbol (cambian con la estación)
var _cluster_tex: ImageTexture
var _season := ""
var _rng := RandomNumberGenerator.new()
var _path_stones: Array = [] # sin hierba encima de las piedras del camino


## zone_at: la función del jardín que dice en qué zona está un punto.
func build(zones: Array, zone_at: Callable, nests: Array) -> void:
	_rng.seed = 11
	var shader := Shader.new()
	shader.code = GRASS_SHADER
	grass_mat.shader = shader
	_ground(zones)
	_tiles(zones[2][1])
	_wall()
	_hedges()
	_bancal(zones[1][1])
	for p in TREES:
		_tree(p)
	_bush(Vector3(1.4, 0, 1.6), 0.8)
	_bush(Vector3(38.4, 0, 1.5), 0.9)
	_bush(Vector3(19.0, 0, 28.8), 0.7)
	_bench(Vector3(30.5, 0, 14.0))
	_watering_can(Vector3(35.6, 0.01, 11.6))
	_patio_pot(Vector3(24.6, 0.01, 12.4), Color(0.85, 0.1, 0.15))
	_patio_pot(Vector3(36.4, 0.01, 4.6), Color(0.95, 0.4, 0.6))
	_stepping_stones(Vector2(23.6, 9.0), Vector2(15.6, 21.0))
	_grass(zone_at)
	_flowers(zone_at)
	_leaves()
	for n in nests:
		_ant_mound(n)
	update_season(GameState.season())


func update_season(season: String) -> void:
	if season == _season:
		return
	_season = season
	var s: Array = SEASONS[season]
	grass_mat.set_shader_parameter("tint", Vector3(s[0].r, s[0].g, s[0].b))
	lawn_mat.albedo_color = s[0]
	for i in flowers.size():
		flowers[i].visible_instance_count = mini(s[1][i], flowers[i].instance_count)
	leaves.visible_instance_count = mini(s[2], leaves.instance_count)
	for t in tree_leaves: # los árboles amarillean en otoño y se quedan casi desnudos en invierno
		t[0].visible_instance_count = int(t[0].instance_count * s[3])
		t[1].albedo_color = s[4]


## Más viento cuando el tiempo es de viento o lluvia.
func set_wind(strength: float) -> void:
	grass_mat.set_shader_parameter("wind", strength)


# ---------------------------------------------------------------- suelos

func _ground(zones: Array) -> void:
	var outer := PlaneMesh.new() # tierra con mantillo bajo los setos, fuera del césped
	outer.size = SIZE + Vector2(6, 6)
	var om := MeshInstance3D.new()
	om.mesh = outer
	om.material_override = _textured([Color(0.12, 0.08, 0.05), Color(0.22, 0.15, 0.09)], 0.3, 2.0)
	om.position = Vector3(SIZE.x / 2.0, -0.003, SIZE.y / 2.0)
	add_child(om)
	lawn_mat = _textured([Color(0.07, 0.16, 0.03), Color(0.14, 0.27, 0.06)], 1.2, 2.0) # entre matas: base de hierba corta
	var mats := {
		"Césped": lawn_mat,
		"Tierra": Tex.soil(),
		"Baldosas": _plain(Color(0.17, 0.2, 0.13)), # las juntas, con musgo: las baldosas van encima
		"Base del muro": _textured([Color(0.08, 0.14, 0.05), Color(0.18, 0.2, 0.09)], 0.12, 3.0),
		"Casa": _textured([Color(0.12, 0.08, 0.05), Color(0.22, 0.15, 0.09)], 0.3, 2.0), # tierra alrededor de la acera
	}
	for i in zones.size():
		var r: Rect2 = zones[i][1]
		var plane := PlaneMesh.new()
		plane.size = r.size
		var m := MeshInstance3D.new()
		m.mesh = plane
		m.material_override = mats[zones[i][0]]
		m.position = Vector3(r.get_center().x, 0.003 * i, r.get_center().y)
		add_child(m)


## Baldosas de piedra una a una (cada una con su tono), con bisel y juntas con algo de musgo.
func _tiles(r: Rect2) -> void:
	var tile := PlaneMesh.new()
	tile.size = Vector2(0.72, 0.72)
	var mm := _multimesh(tile, true)
	var xs := int(r.size.x / 0.75)
	var zs := int(r.size.y / 0.75)
	mm.instance_count = xs * zs
	for i in xs:
		for j in zs:
			var k := i * zs + j
			var p := Vector3(r.position.x + 0.375 + i * 0.75, 0.014, r.position.y + 0.375 + j * 0.75)
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, PI / 2.0 * (_rng.randi() % 4)), p)) # giradas: no se repite el dibujo
			mm.set_instance_color(k, Color.WHITE.darkened(_rng.randf_range(-0.06, 0.16)))
	var mat: StandardMaterial3D = Tex.paving().duplicate()
	mat.vertex_color_use_as_albedo = true
	_add_mm(mm, mat, true)


# ---------------------------------------------------------------- muro, setos, árboles

func _wall() -> void:
	var bricks: StandardMaterial3D = Tex.bricks().duplicate()
	bricks.uv1_scale = Vector3.ONE * 1.1 # 12 hiladas cada 90 cm, como ladrillos de verdad
	_box(Vector3(SIZE.x / 2, 1.0, -0.15), Vector3(SIZE.x, 2.0, 0.3), bricks)
	# albardilla de piedras sueltas y pilastras cada 8 m
	var cap := BoxMesh.new()
	cap.size = Vector3(0.58, 0.09, 0.42)
	var mm := _multimesh(cap, true)
	mm.instance_count = int(SIZE.x / 0.6)
	for k in mm.instance_count:
		mm.set_instance_transform(k, Transform3D(Basis(), Vector3(0.3 + k * 0.6, 2.045, -0.15)))
		mm.set_instance_color(k, Color.WHITE.darkened(_rng.randf_range(0.0, 0.2)))
	var stone: StandardMaterial3D = Tex.stone().duplicate()
	stone.vertex_color_use_as_albedo = true
	_add_mm(mm, stone, true)
	for x in range(4, int(SIZE.x), 8):
		_box(Vector3(x, 1.05, -0.12), Vector3(0.5, 2.1, 0.42), bricks)
		_box(Vector3(x, 2.17, -0.12), Vector3(0.6, 0.1, 0.52), Tex.stone())
		_box(Vector3(x, 2.25, -0.12), Vector3(0.4, 0.06, 0.4), Tex.stone())
	# hiedra en algunos tramos del muro
	var leaf := QuadMesh.new()
	leaf.size = Vector2(0.11, 0.11)
	mm = _multimesh(leaf, true)
	mm.instance_count = 1500
	for k in mm.instance_count:
		var center := Vector2([4.0, 13.0, 27.0][k % 3], 0.4)
		var p := center + Vector2(_rng.randfn(0.0, 1.3), absf(_rng.randfn(0.0, 0.7)))
		var b := Basis(Vector3.BACK, _rng.randf() * TAU)
		mm.set_instance_transform(k, Transform3D(b, Vector3(p.x, clampf(p.y, 0.05, 1.95), 0.005 + _rng.randf() * 0.01)))
		mm.set_instance_color(k, Color(0.12, 0.3, 0.1).lightened(_rng.randf_range(-0.05, 0.15)))
	_add_mm(mm, _leaf_material(), false)


## Setos podados: núcleo oscuro cubierto de racimos de hojas en las caras que se ven.
func _hedges() -> void:
	var core := _plain(Color(0.07, 0.14, 0.05))
	# [centro, tamaño, normal de la cara interior]
	var parts := [
		# seto sur en dos tramos, con el hueco de la cancela al pueblo (x 21.2-22.8), y hojas por las dos caras
		[Vector3(10.2, 0.7, SIZE.y + 0.4), Vector3(22.0, 1.4, 0.8), Vector3.FORWARD],
		[Vector3(31.8, 0.7, SIZE.y + 0.4), Vector3(18.0, 1.4, 0.8), Vector3.FORWARD],
		[Vector3(10.2, 0.7, SIZE.y + 0.4), Vector3(22.0, 1.4, 0.8), Vector3.BACK],
		[Vector3(31.8, 0.7, SIZE.y + 0.4), Vector3(18.0, 1.4, 0.8), Vector3.BACK],
		[Vector3(-0.4, 0.7, SIZE.y / 2), Vector3(0.8, 1.4, SIZE.y), Vector3.RIGHT],
		[Vector3(SIZE.x + 0.4, 0.7, SIZE.y / 2), Vector3(0.8, 1.4, SIZE.y), Vector3.LEFT],
	]
	var cards := [] # [posición, normal]
	for part in parts:
		var c: Vector3 = part[0]
		var size: Vector3 = part[1]
		var n: Vector3 = part[2]
		_box(c, size - Vector3(0.2, 0.1, 0.2), core) # metido hacia dentro: las hojas lo tapan
		var along := Vector3(absf(n.z), 0, absf(n.x)) # dirección a lo largo del seto
		var length: float = size.x if n.z != 0.0 else size.z
		for k in int(length * 1.4 * 45.0): # cara interior, en dos capas para que no se vea el núcleo
			var p := c + along * _rng.randf_range(-0.5, 0.5) * length + Vector3(0, _rng.randf_range(-0.7, 0.68), 0) \
				+ n * (0.4 + _rng.randf_range(-0.12, 0.06))
			cards.append([p, n])
		for k in int(length * 0.8 * 40.0): # cara de arriba
			var depth: Vector3 = n * _rng.randf_range(-0.4, 0.4)
			cards.append([c + along * _rng.randf_range(-0.5, 0.5) * length + depth + Vector3(0, 0.7 + _rng.randf_range(-0.03, 0.05), 0), Vector3.UP])
	var mm := _multimesh(_card(0.38), true)
	mm.instance_count = cards.size()
	for i in cards.size():
		var nrm: Vector3 = cards[i][1]
		mm.set_instance_transform(i, Transform3D(_facing(nrm, 0.45).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.2)), cards[i][0]))
		var top: bool = cards[i][1] == Vector3.UP
		mm.set_instance_color(i, Color(0.17, 0.33, 0.1).lightened(_rng.randf_range(-0.1, 0.14) + (0.08 if top else 0.0)))
	_add_mm(mm, _cluster_material(), true)


## Árbol con ramas que se van dividiendo y copa de racimos de hojas.
func _tree(p: Vector3) -> void:
	var tips := []
	var lean := Vector3(_rng.randf_range(-0.12, 0.12), 1, _rng.randf_range(-0.12, 0.12)).normalized()
	_branches(tips, p, lean, 1.3, 0.2, 4, Tex.bark())
	for k in 5: # raíces que asoman alrededor del tronco
		var a := k * TAU / 5.0 + _rng.randf() * 0.5
		var d := Vector3(cos(a), 0, sin(a))
		_segment(p + Vector3(0, 0.12, 0), p + d * _rng.randf_range(0.45, 0.7) + Vector3(0, -0.03, 0), 0.08, 0.02, Tex.bark())
	var cards := []
	for t in tips:
		for k in 16:
			cards.append(t + Vector3(_rng.randfn(0, 0.35), _rng.randfn(0, 0.25), _rng.randfn(0, 0.35)))
	cards.shuffle() # así, al quitar hojas en invierno se quitan de todas partes
	var top := -INF
	var bottom := INF
	for c in cards:
		top = maxf(top, c.y)
		bottom = minf(bottom, c.y)
	var mm := _multimesh(_card(0.6), true)
	mm.instance_count = cards.size()
	for i in cards.size():
		var c: Vector3 = cards[i]
		var b := Basis(Quaternion.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)))
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * _rng.randf_range(0.7, 1.2)), c))
		# por dentro y por abajo la copa está en sombra
		var outer := clampf(Vector2(c.x - p.x, c.z - p.z).length() / 2.2, 0.0, 1.0)
		var shade := clampf(0.45 + 0.35 * (c.y - bottom) / maxf(0.1, top - bottom) + 0.3 * outer, 0.45, 1.1)
		mm.set_instance_color(i, Color(0.16, 0.3, 0.09).lightened(_rng.randf_range(-0.08, 0.1)) * shade)
	var mat := _cluster_material()
	tree_leaves.append([mm, mat])
	_add_mm(mm, mat, true)
	var body := StaticBody3D.new() # se choca con el tronco
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.22
	shape.height = 2.4
	col.shape = shape
	body.add_child(col)
	body.position = p + Vector3(0, 1.2, 0)
	add_child(body)


## Ramas recursivas: cada una se abre en 2-3 más cortas y finas; las puntas guardan dónde van las hojas.
func _branches(tips: Array, start: Vector3, dir: Vector3, length: float, radius: float, depth: int, bark: Material) -> void:
	var end := start + dir * length
	_segment(start, end, radius, radius * 0.68, bark)
	if depth <= 1:
		tips.append(end)
	if depth == 0:
		return
	for i in (2 if depth == 4 else 3):
		var axis := dir.cross(Vector3(_rng.randf() - 0.5, _rng.randf() - 0.5, _rng.randf() - 0.5)).normalized()
		var nd := (dir.rotated(axis, _rng.randf_range(0.4, 0.85)) + Vector3.UP * 0.2).normalized() # tienden hacia la luz
		var l := length * (_rng.randf_range(0.7, 0.9) if depth == 4 else _rng.randf_range(0.6, 0.78))
		_branches(tips, end - dir * 0.02, nd, l, radius * 0.68, depth - 1, bark)


func _segment(a: Vector3, b: Vector3, r0: float, r1: float, mat: Material) -> void:
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = r0
	cyl.top_radius = r1
	cyl.height = a.distance_to(b)
	cyl.radial_segments = 8
	cyl.rings = 1
	var m := _mesh(cyl, mat, (a + b) / 2.0)
	m.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))


## Arbusto redondo suelto.
func _bush(p: Vector3, r: float) -> void:
	var core := SphereMesh.new()
	core.radius = r * 0.6 # pequeño y dentro de las hojas: si no, se ve una bola lisa
	core.height = r * 1.1
	_mesh(core, _plain(Color(0.08, 0.15, 0.05)), p + Vector3(0, r * 0.6, 0))
	var mm := _multimesh(_card(0.4), true)
	mm.instance_count = int(r * r * 600)
	for i in mm.instance_count:
		var d := Vector3(_rng.randfn(0, 1), absf(_rng.randfn(0, 0.8)) + 0.1, _rng.randfn(0, 1)).normalized()
		var c := p + Vector3(0, r * 0.5, 0) + d * Vector3(r, r * 0.85, r) * sqrt(_rng.randf_range(0.35, 1.1)) # capas: más hojas fuera que dentro
		mm.set_instance_transform(i, Transform3D(_facing(d, 0.8).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.1)), c))
		mm.set_instance_color(i, Color(0.17, 0.34, 0.1).lightened(_rng.randf_range(-0.08, 0.14)) * clampf(0.7 + d.y * 0.5, 0.65, 1.15))
	_add_mm(mm, _cluster_material(), true)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r * 0.8
	shape.height = r * 1.5
	col.shape = shape
	body.add_child(col)
	body.position = p + Vector3(0, r * 0.75, 0)
	add_child(body)


## Orientación de un racimo que mira hacia `n`, con algo de desorden.
func _facing(n: Vector3, jitter: float) -> Basis:
	var d := (n + Vector3(_rng.randfn(0, jitter), _rng.randfn(0, jitter), _rng.randfn(0, jitter))).normalized()
	var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.BACK
	var b := Basis.looking_at(-d, up) # looking_at apunta -Z; la cara del QuadMesh es +Z
	return b * Basis(Vector3.BACK, _rng.randf() * TAU)


func _card(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	return q


## Textura de racimo: muchas hojitas ovaladas superpuestas, con transparencia alrededor.
func _cluster_material() -> StandardMaterial3D:
	if _cluster_tex == null:
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 21
		for k in 70:
			var c := Vector2(rng.randfn(64, 24), rng.randfn(64, 24)).clamp(Vector2(10, 10), Vector2(118, 118))
			var ang := rng.randf() * TAU
			var leaf_len := rng.randf_range(9.0, 15.0)
			var wid := leaf_len * 0.42
			var shade := rng.randf_range(0.6, 1.0)
			for y in range(int(c.y - leaf_len), int(c.y + leaf_len) + 1):
				for x in range(int(c.x - leaf_len), int(c.x + leaf_len) + 1):
					if x < 0 or y < 0 or x > 127 or y > 127:
						continue
					var d := Vector2(x, y) - c
					var u := d.rotated(-ang)
					var e := (u.x / leaf_len) ** 2 + (u.y / wid) ** 2
					if e <= 1.0:
						var vein := absf(u.y) < 0.8
						var g := shade * (0.85 if vein else 1.0) * (1.0 - 0.25 * e) # borde algo más oscuro
						img.set_pixel(x, y, Color(g, g, g, 1.0))
		img.generate_mipmaps()
		_cluster_tex = ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _cluster_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.85
	return m


# ---------------------------------------------------------------- muebles y detalles

func _bench(p: Vector3) -> void:
	var wood: StandardMaterial3D = Tex.wood("banco", Color(0.5, 0.33, 0.19)).duplicate()
	wood.uv1_scale = Vector3(0.6, 0.6, 0.6)
	for k in 4: # tablas del asiento, con una rendija entre ellas
		_box(p + Vector3(0, 0.45, -0.17 + k * 0.105), Vector3(1.6, 0.035, 0.09), wood)
	for k in 3: # respaldo inclinado
		var m := _mesh_box(p + Vector3(0, 0.6 + k * 0.12, 0.2 + k * 0.025), Vector3(1.6, 0.085, 0.025), wood)
		m.rotation.x = -0.2
	var iron := Tex.iron()
	for x in [-0.72, 0.72]: # costados de hierro fundido: pata delantera, pata trasera que sube al respaldo y brazo
		_mesh_box(p + Vector3(x, 0.22, -0.18), Vector3(0.045, 0.44, 0.045), iron)
		var back := _mesh_box(p + Vector3(x, 0.45, 0.2), Vector3(0.045, 0.92, 0.045), iron)
		back.rotation.x = -0.2
		_mesh_box(p + Vector3(x, 0.42, 0.0), Vector3(0.04, 0.04, 0.44), iron) # travesaño bajo el asiento
		_mesh_box(p + Vector3(x, 0.66, -0.02), Vector3(0.05, 0.035, 0.46), iron) # brazo
		var scroll := TorusMesh.new() # voluta del brazo
		scroll.inner_radius = 0.035
		scroll.outer_radius = 0.055
		var sm := _mesh(scroll, iron, p + Vector3(x, 0.62, -0.25))
		sm.rotation.z = PI / 2.0
		for foot in [-0.18, 0.28]:
			_mesh_box(p + Vector3(x, 0.012, foot), Vector3(0.08, 0.024, 0.1), iron)


func _watering_can(p: Vector3) -> void:
	var metal := Tex.galvanized(Color(0.2, 0.42, 0.3))
	var body := Tex.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.125, 0.0), Vector2(0.13, 0.01),
		Vector2(0.125, 0.24), Vector2(0.1, 0.27), Vector2(0.06, 0.285), Vector2(0.065, 0.3), Vector2(0.0, 0.3)]))
	_mesh(body, metal, p)
	var spout := CylinderMesh.new()
	spout.top_radius = 0.014
	spout.bottom_radius = 0.026
	spout.height = 0.36
	var s := _mesh(spout, metal, p + Vector3(0.21, 0.17, 0))
	s.rotation.z = -1.0
	var rose := Tex.lathe(PackedVector2Array([Vector2(0.012, 0.0), Vector2(0.04, 0.035), Vector2(0.042, 0.04), Vector2(0.0, 0.04)]), 16)
	var r := _mesh(rose, metal, p + Vector3(0.355, 0.265, 0)) # alcachofa
	r.rotation.z = -1.0
	var handle := TorusMesh.new()
	handle.inner_radius = 0.1
	handle.outer_radius = 0.118
	var h := _mesh(handle, metal, p + Vector3(-0.03, 0.27, 0))
	h.rotation.x = PI / 2.0
	var side := TorusMesh.new() # asa trasera
	side.inner_radius = 0.06
	side.outer_radius = 0.075
	var sh := _mesh(side, metal, p + Vector3(-0.13, 0.15, 0))
	sh.rotation.x = PI / 2.0


## Maceta de barro con borde, tierra y un geranio de hojas redondas y flores en ramillete.
func _patio_pot(p: Vector3, flower: Color) -> void:
	_mesh(Tex.lathe(PackedVector2Array(POT_PROFILE)), Tex.terracotta(), p)
	var soil := CylinderMesh.new()
	soil.top_radius = 0.26
	soil.bottom_radius = 0.26
	soil.height = 0.01
	_mesh(soil, Tex.soil(), p + Vector3(0, 0.37, 0))
	var mm := _multimesh(_card(0.22), true)
	mm.instance_count = 40
	for k in mm.instance_count:
		var d := Vector3(_rng.randfn(0, 1), absf(_rng.randfn(0, 0.6)) + 0.3, _rng.randfn(0, 1)).normalized()
		mm.set_instance_transform(k, Transform3D(_facing(d, 0.6), p + Vector3(0, 0.45, 0) + d * Vector3(0.2, 0.15, 0.2)))
		mm.set_instance_color(k, Color(0.16, 0.36, 0.11).lightened(_rng.randf_range(-0.08, 0.12)))
	_add_mm(mm, _cluster_material(), true)
	for k in 5:
		var a := k * TAU / 5.0 + _rng.randf()
		var c := p + Vector3(cos(a) * 0.13, 0.6 + _rng.randf() * 0.06, sin(a) * 0.13)
		for j in 7: # ramillete de florecitas
			var f := SphereMesh.new()
			f.radius = 0.022
			f.height = 0.03
			_mesh(f, _plain(flower.lightened(_rng.randf_range(-0.1, 0.15))), c + Vector3(_rng.randfn(0, 0.03), _rng.randfn(0, 0.012), _rng.randfn(0, 0.03)))


func _stepping_stones(from: Vector2, to: Vector2) -> void:
	var stone := Tex.stone()
	var n := int(from.distance_to(to) / 0.8)
	for k in n + 1:
		var q := from.lerp(to, float(k) / n) + Vector2(_rng.randf_range(-0.15, 0.15), _rng.randf_range(-0.15, 0.15))
		_path_stones.append(q)
		var d := CylinderMesh.new()
		d.top_radius = _rng.randf_range(0.22, 0.3)
		d.bottom_radius = d.top_radius + 0.02
		d.height = 0.04
		_mesh(d, stone, Vector3(q.x, 0.012, q.y))


func _bancal(r: Rect2) -> void:
	var wood: StandardMaterial3D = Tex.wood("bancal", Color(0.4, 0.27, 0.16)).duplicate()
	wood.uv1_scale = Vector3(0.5, 0.5, 0.5)
	for side in [[Vector3(r.get_center().x, 0.0, r.position.y), Vector3(r.size.x + 0.1, 0, 0.06)],
			[Vector3(r.get_center().x, 0.0, r.end.y), Vector3(r.size.x + 0.1, 0, 0.06)],
			[Vector3(r.position.x, 0.0, r.get_center().y), Vector3(0.06, 0, r.size.y)],
			[Vector3(r.end.x, 0.0, r.get_center().y), Vector3(0.06, 0, r.size.y)]]:
		for k in 2: # dos tablas apiladas
			_box(side[0] + Vector3(0, 0.035 + k * 0.072, 0), side[1] + Vector3(0, 0.068, 0), wood)
	for c in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]: # estacas de las esquinas
		_box(Vector3(c.x, 0.1, c.y), Vector3(0.08, 0.2, 0.08), wood)
	# lechugas: rosetas de hojas rizadas, las de dentro más claras y cerradas
	var lq := QuadMesh.new()
	lq.size = Vector2(0.2, 0.26)
	lq.center_offset = Vector3(0, 0.13, 0) # la hoja nace del centro de la lechuga
	var mm := _multimesh(lq, true)
	var plants := []
	for x in range(int(r.position.x) + 1, int(r.end.x), 2):
		for z in range(int(r.position.y) + 1, int(r.end.y), 3):
			plants.append(Vector3(x, 0.01, z))
	mm.instance_count = plants.size() * 14
	var k := 0
	for pl in plants:
		for j in 14:
			var inner := j >= 9
			var a := j * 2.39996 + _rng.randf() * 0.3
			var tilt := _rng.randf_range(0.25, 0.55) if inner else _rng.randf_range(0.9, 1.25) # abiertas fuera, cerradas dentro
			var s := _rng.randf_range(0.55, 0.75) if inner else _rng.randf_range(0.85, 1.15)
			var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -tilt)
			mm.set_instance_transform(k, Transform3D(b.scaled(Vector3.ONE * s), pl))
			mm.set_instance_color(k, Color(0.42, 0.68, 0.22) if inner else Color(0.2, 0.45, 0.12).lightened(_rng.randf_range(-0.05, 0.1)))
			k += 1
	_add_mm(mm, _lettuce_material(), true)
	# piedrecitas en la tierra
	var peb := SphereMesh.new()
	peb.radius = 0.02
	peb.height = 0.025
	mm = _multimesh(peb, true)
	mm.instance_count = 500
	for i in mm.instance_count:
		var p := Vector3(r.position.x + _rng.randf() * r.size.x, 0.006, r.position.y + _rng.randf() * r.size.y)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * _rng.randf_range(0.5, 1.6)), p))
		mm.set_instance_color(i, Color(0.5, 0.48, 0.44).darkened(_rng.randf_range(0.0, 0.4)))
	var pm := _plain(Color.WHITE)
	pm.vertex_color_use_as_albedo = true
	_add_mm(mm, pm, false)


## Hoja de lechuga: óvalo con el borde ondulado, nervio central claro y transparencia alrededor.
func _lettuce_material() -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var u := (x - 32.0) / 32.0
			var v := 1.0 - y / 63.0 # 0 abajo (tallo), 1 arriba
			var w := sin(v * PI) * 0.85 + 0.15 * sin(v * 40.0) * v # borde rizado
			if absf(u) > w or v < 0.02:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var vein := 1.25 if absf(u) < 0.06 else (1.08 if fposmod(absf(u) * 6.0 - v * 3.0, 1.0) < 0.12 else 1.0)
			var g := (0.75 + 0.3 * absf(u) / maxf(w, 0.01)) * vein
			img.set_pixel(x, y, Color(g, g, g, 1.0))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.6
	return m


## Montoncito de tierra fina con un agujero: la entrada de un nido (pista para el jugador).
func _ant_mound(p: Vector3) -> void:
	var off := Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(0.3, 0.6))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.015
	cone.bottom_radius = 0.09
	cone.height = 0.025
	_mesh(cone, _plain(Color(0.45, 0.33, 0.2)), p + off + Vector3(0, 0.012, 0))
	var hole := CylinderMesh.new()
	hole.top_radius = 0.008
	hole.bottom_radius = 0.008
	hole.height = 0.002
	_mesh(hole, _plain(Color(0.05, 0.03, 0.02)), p + off + Vector3(0, 0.025, 0))


# ---------------------------------------------------------------- hierba, flores, hojas

func _grass(zone_at: Callable) -> void:
	grass_mat.set_shader_parameter("blades", _blade_texture())
	var mm := _multimesh(_cross_quad(0.22, 0.13), true) # césped segado: unos 10 cm
	var pts := []
	while pts.size() < 50000:
		var q := Vector2(_rng.randf() * SIZE.x, _rng.randf() * SIZE.y)
		if zone_at.call(q) in ["Césped", "Base del muro"] and not _path_stones.any(func(p): return p.distance_to(q) < 0.32):
			pts.append(q)
	mm.instance_count = pts.size()
	for i in pts.size():
		var h := _rng.randf_range(0.7, 1.3) if zone_at.call(pts[i]) == "Césped" else _rng.randf_range(1.2, 2.2) # junto al muro no llega el cortacésped
		var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15))
		b = b.scaled(Vector3(_rng.randf_range(0.8, 1.2), h, 1.0))
		mm.set_instance_transform(i, Transform3D(b, Vector3(pts[i].x, 0.0, pts[i].y)))
		# manchas: unas zonas algo más claras o secas que otras
		var patch := sin(pts[i].x * 0.4) * cos(pts[i].y * 0.35) * 0.08
		mm.set_instance_color(i, Color(0.2, 0.44, 0.1).lightened(patch + _rng.randf_range(-0.07, 0.07)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = grass_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Dos planos cruzados con la base en el suelo: una mata de hierba se ve igual desde cualquier lado.
func _cross_quad(w: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for dir in [Vector3(w / 2.0, 0, 0), Vector3(0, 0, w / 2.0)]:
		var c := [[-dir, Vector2(0, 1)], [dir, Vector2(1, 1)], [dir + Vector3(0, h, 0), Vector2(1, 0)], [-dir + Vector3(0, h, 0), Vector2(0, 0)]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(c[k][1])
			st.add_vertex(c[k][0])
	return st.commit()


## Textura de una mata: briznas finas que se afinan hacia la punta, unas más altas e inclinadas que otras.
func _blade_texture() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for k in 55:
		var x0 := rng.randf_range(8.0, 120.0)
		var top := rng.randf_range(5.0, 70.0)
		var lean := rng.randf_range(-22.0, 22.0)
		var g := rng.randf_range(0.7, 1.15)
		var col := Color(g * rng.randf_range(0.85, 1.05), g, g * rng.randf_range(0.75, 0.95), 1.0)
		for y in range(int(top), 128):
			var t := (127.0 - y) / (127.0 - top) # 0 abajo, 1 en la punta
			var cx := x0 + lean * pow(t, 1.6)
			var half := 2.2 * (1.0 - t) + 0.35
			for x in range(int(cx - half), int(cx + half) + 1):
				if x >= 0 and x < 128:
					img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _flowers(zone_at: Callable) -> void:
	for kind in [_daisy(), _dandelion(), _poppy()]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kind
		mm.instance_count = 450
		var k := 0
		while k < mm.instance_count:
			var p := Vector2(_rng.randf() * SIZE.x, _rng.randf() * SIZE.y)
			if zone_at.call(p) != "Césped":
				continue
			var s := _rng.randf_range(0.8, 1.2)
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, 0, p.y)))
			k += 1
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		flowers.append(mm)


func _leaves() -> void:
	var leaf := QuadMesh.new()
	leaf.size = Vector2(0.08, 0.08)
	leaves = _multimesh(leaf, true)
	leaves.instance_count = 700
	for k in leaves.instance_count:
		var t: Vector3 = TREES[k % TREES.size()]
		var p := Vector3(t.x + _rng.randfn(0, 2.0), 0.015, t.z + _rng.randfn(0, 2.0))
		p.x = clampf(p.x, 0.2, SIZE.x - 0.2)
		p.z = clampf(p.z, maxf(0.2, 23.0 if p.x > 32.5 else 0.2), SIZE.y - 0.2) # no dentro de la casa (z 16.5-22.5)
		var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI / 2.0)
		leaves.set_instance_transform(k, Transform3D(b, p))
		leaves.set_instance_color(k, [Color(0.6, 0.35, 0.1), Color(0.75, 0.55, 0.15), Color(0.45, 0.25, 0.1)][k % 3])
	_add_mm(leaves, _leaf_material(), false)


## Flor hecha de piezas, cada una con su color (una superficie por pieza).
func _flower_mesh(parts: Array) -> ArrayMesh:
	var am := ArrayMesh.new()
	for part in parts: # [malla, transformación, color]
		var st := SurfaceTool.new()
		st.append_from(part[0], 0, part[1])
		st.set_material(_plain(part[2]))
		st.commit(am)
	return am


func _daisy() -> ArrayMesh:
	var parts := [[_stem(0.12), Transform3D(Basis(), Vector3(0, 0.06, 0)), Color(0.2, 0.45, 0.15)]]
	var petal := SphereMesh.new()
	petal.radius = 0.012
	petal.height = 0.006
	for k in 10:
		var a := k * TAU / 10.0
		parts.append([petal, Transform3D(Basis(Vector3.UP, -a) * Basis.from_scale(Vector3(1.8, 1, 0.7)), Vector3(cos(a) * 0.018, 0.122, sin(a) * 0.018)), Color(0.97, 0.97, 0.95)])
	var c := SphereMesh.new()
	c.radius = 0.009
	c.height = 0.008
	parts.append([c, Transform3D(Basis(), Vector3(0, 0.124, 0)), Color(1.0, 0.8, 0.1)])
	return _flower_mesh(parts)


func _dandelion() -> ArrayMesh:
	var head := SphereMesh.new()
	head.radius = 0.018
	head.height = 0.02
	return _flower_mesh([[_stem(0.09), Transform3D(Basis(), Vector3(0, 0.045, 0)), Color(0.25, 0.45, 0.15)],
		[head, Transform3D(Basis(), Vector3(0, 0.095, 0)), Color(1.0, 0.82, 0.05)]])


func _poppy() -> ArrayMesh:
	var cup := SphereMesh.new()
	cup.radius = 0.025
	cup.height = 0.03
	cup.is_hemisphere = true
	var c := SphereMesh.new()
	c.radius = 0.007
	c.height = 0.01
	return _flower_mesh([[_stem(0.22), Transform3D(Basis(), Vector3(0, 0.11, 0)), Color(0.25, 0.45, 0.15)],
		[cup, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 0.235, 0)), Color(0.85, 0.1, 0.08)],
		[c, Transform3D(Basis(), Vector3(0, 0.226, 0)), Color(0.1, 0.08, 0.05)]])


func _stem(h: float) -> CylinderMesh:
	var s := CylinderMesh.new()
	s.top_radius = 0.0015
	s.bottom_radius = 0.002
	s.height = h
	s.radial_segments = 4
	return s


# ---------------------------------------------------------------- utilidades

## Material con textura de ruido entre dos colores; tile = metros por repetición (0 = sin escalar).
func _textured(cols: Array, freq: float, tile: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.frequency = freq * 0.05
	noise.seed = _rng.randi()
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.width = 256
	tex.height = 256
	var grad := Gradient.new()
	grad.colors = PackedColorArray(cols)
	tex.color_ramp = grad
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.95
	if tile > 0.0:
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE / tile
	return m


func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


## Material de hoja: el color viene de cada instancia y la forma de una textura con transparencia.
func _leaf_material() -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var u := (x - 15.5) / 15.5
			var v := (y - 15.5) / 15.5
			var w := 0.75 * (1.0 - absf(v)) * (1.0 + 0.4 * v) # hoja ovalada y con punta
			var inside := absf(u) < w and absf(v) < 0.95
			var vein := absf(u) < 0.06 or absf(u + v * 0.3) < 0.03
			img.set_pixel(x, y, Color(0.75, 0.75, 0.75, 1) if inside and vein else (Color(1, 1, 1, 1) if inside else Color(0, 0, 0, 0)))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.8
	return m


## Ladrillos de 25×8 cm con juntas de mortero, para 1 m × 1 m de muro.
func _brick_texture() -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var rows := 12
	var rh := 256.0 / rows
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mortar := Color(0.72, 0.69, 0.63)
	for row in rows:
		var shift := 32 if row % 2 == 1 else 0
		for b in 5:
			var col := Color(0.6, 0.33, 0.24).darkened(rng.randf_range(-0.1, 0.25))
			for y in range(int(row * rh), int((row + 1) * rh)):
				for x in range(b * 64 - shift, (b + 1) * 64 - shift):
					var xx := posmod(x, 256)
					var edge := y - int(row * rh) < 2 or x - (b * 64 - shift) < 3
					img.set_pixel(xx, y, mortar if edge else col.darkened(rng.randf() * 0.08))
	img.generate_mipmaps() # sin esto, de lejos salen rayas (moiré)
	return ImageTexture.create_from_image(img)


func _multimesh(mesh: Mesh, colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	return mm


func _add_mm(mm: MultiMesh, mat: Material, shadows: bool) -> void:
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	add_child(m)
	return m


func _box(pos: Vector3, size: Vector3, mat: Material) -> void:
	_mesh_box(pos, size, mat)


func _mesh_box(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, mat, pos)
