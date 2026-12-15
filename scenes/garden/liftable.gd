extends Node3D
## Piedra o maceta que se puede levantar. Debajo, en la fase 3, podrá haber hormigas.

var kind := "Piedra" # "Piedra" o "Maceta"
var size := 0.25
var lifted := false
var body := Node3D.new() # la parte que se aparta al levantarla
var nest = null # especie con nido debajo, o null
var hidden: Array = [] # reinas escondidas debajo (solo se ven al levantarla)
var workers: Array = [] # obreras del nido, mientras está levantada

const Ant := preload("res://scenes/ant/ant.gd")
const Tex := preload("res://scripts/tex.gd")


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(position) # cada piedra con su forma, siempre la misma
	if kind == "Piedra":
		size = rng.randf_range(0.15, 0.4)
		var m := MeshInstance3D.new()
		m.mesh = Tex.rock(rng.randi(), size, rng.randf_range(0.4, 0.6))
		var mat: StandardMaterial3D = Tex.stone().duplicate()
		mat.vertex_color_use_as_albedo = true # musgo por arriba
		mat.albedo_color = Color.WHITE.darkened(rng.randf_range(-0.1, 0.15))
		m.material_override = mat
		m.scale = Vector3(1.0, 1.0, rng.randf_range(0.7, 1.0))
		body.rotation.y = rng.randf() * TAU
		body.add_child(m)
	else:
		size = 0.25
		var pot := MeshInstance3D.new()
		pot.mesh = Tex.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.18, 0.02),
			Vector2(0.225, 0.26), Vector2(0.255, 0.265), Vector2(0.26, 0.32), Vector2(0.23, 0.325), Vector2(0.22, 0.3)]))
		pot.material_override = Tex.terracotta()
		body.add_child(pot)
		var soil := CylinderMesh.new()
		soil.top_radius = 0.22
		soil.bottom_radius = 0.22
		soil.height = 0.01
		var sm := MeshInstance3D.new()
		sm.mesh = soil
		sm.material_override = Tex.soil()
		sm.position.y = 0.3
		body.add_child(sm)
		var leaf_mat := StandardMaterial3D.new() # planta crasa: hojas gordas que salen del centro
		leaf_mat.albedo_color = Color(0.3, 0.5, 0.28)
		leaf_mat.roughness = 0.5
		for i in 9:
			var leaf := CapsuleMesh.new()
			leaf.radius = 0.03
			leaf.height = rng.randf_range(0.16, 0.24)
			var lm := MeshInstance3D.new()
			lm.mesh = leaf
			lm.material_override = leaf_mat
			var a := TAU * i / 9.0 + rng.randf() * 0.3
			var tilt := 0.35 + (i % 3) * 0.25
			lm.basis = Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, tilt)
			lm.position = Vector3(0, 0.3, 0) + lm.basis * Vector3(0, leaf.height / 2.0, 0)
			body.add_child(lm)
	add_child(body)
	# hueco de tierra húmeda (queda tapado hasta que levantas el objeto)
	var hole := CylinderMesh.new()
	hole.top_radius = size * 0.95
	hole.bottom_radius = size * 0.95
	hole.height = 0.01
	var hole_mi := _mesh(hole, Color(0.16, 0.1, 0.05), -0.006) # justo por encima de todas las capas del suelo
	hole_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hole_mi)


func _mesh(mesh: Mesh, color: Color, y := 0.0, offset := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	mesh.material = mat
	m.mesh = mesh
	m.position = offset + Vector3(0, y, 0)
	return m


func toggle(temp := 20.0) -> void:
	lifted = not lifted
	# levantada = apartada a un lado y volcada, para ver el hueco
	body.position = Vector3(size * 2.2, size * 0.5, 0) if lifted else Vector3.ZERO
	body.rotation.z = 1.4 if lifted else 0.0
	for a in hidden:
		a.visible = lifted
	if lifted and nest:
		# con frío las obreras están metidas en el nido; con calor salen muchas más
		for i in (2 if temp < 8.0 else mini(5 + int(temp / 4.0), 14)):
			var w := Ant.new().setup(nest, "obrera", Vector3.ZERO, size * 0.7)
			add_child(w)
			workers.append(w)
	elif not lifted:
		for w in workers:
			w.queue_free()
		workers.clear()


## Una reina recién fecundada busca refugio debajo.
func hide_ant(a: Node3D) -> void:
	a.home = Vector3.ZERO
	a.position = Vector3.ZERO
	a.radius = size * 0.6
	a.visible = lifted
	add_child(a)
	hidden.append(a)
