extends Node3D
## Decorado de la habitación (parte 1): suelo de tarima, alfombra, rodapiés, estantería con libros,
## sillón, planta, cuadros de hormigas, cortinas, radiador, lámpara de techo, puerta, cajas de pedidos
## y un reloj de pared que marca la hora del juego. Solo es aspecto; los muebles grandes chocan.
## La habitación mide 5 × 5 m (paredes en ±2.5) y el escritorio está contra la pared del fondo (z = -2.1).

const Tex := preload("res://scripts/tex.gd")

var _rng := RandomNumberGenerator.new()
var _hour_hand := Node3D.new()
var _min_hand := Node3D.new()
var boxes := Node3D.new() # cajas de la entrada: se quitan cuando llega la mesa de cruces
const LAB_POS := Vector3(-0.05, 0, 2.12) # donde estaban las cajas, de cara a la habitación


func build() -> void:
	_rng.seed = 5
	_floor()
	_rug()
	_skirting()
	_bookcase(Vector3(-2.3, 0, -0.6))
	_armchair(Vector3(1.75, 0, 1.4))
	_side_table(Vector3(2.15, 0, 0.6))
	_plant(Vector3(-2.1, 0, 2.05))
	_plant(Vector3(1.25, 0, -2.2), 0.8)
	_curtains(-1.4)
	_radiator(Vector3(-1.4, 0, -2.42))
	_pendant(Vector3(0, 2.65, 0.5))
	_door(Vector3(0.9, 0, 2.5))
	_boxes(Vector3(-0.05, 0, 2.15)) # entre la puerta y el sitio de la mesa grande
	_pictures()
	_clock(Vector3(2.49, 1.9, -1.2))
	_desk_props()


func _process(_delta: float) -> void:
	var h := GameState.hour
	_hour_hand.rotation.z = -fmod(h, 12.0) / 12.0 * TAU # giran sobre el eje de la esfera, en sentido horario
	_min_hand.rotation.z = -fmod(h, 1.0) * TAU


# ---------------------------------------------------------------- piezas

func _floor() -> void:
	var img := Image.create(256, 256, false, Image.FORMAT_RGB8)
	var bump := Image.create(256, 256, false, Image.FORMAT_RGB8)
	for y in 256:
		var plank := y / 32 # tablas de 32 px; cada una con su tono y sus juntas desplazadas
		var tone := 0.88 + fmod(plank * 0.37, 0.2)
		var joint := (plank * 97) % 256
		for x in 256:
			var ring := sin(x * 0.09 + plank * 3.0 + sin(x * 0.013 + y * 0.05) * 4.0 + Tex.noise(x / 256.0, y / 256.0, 16, plank) * 3.0)
			var c := Color(0.55, 0.37, 0.22) * (tone + 0.06 * ring)
			var hgt := 0.6 + 0.08 * ring
			if y % 32 == 0 or x == joint: # junta entre tablas, hundida
				c = c.darkened(0.45)
				hgt = 0.0
			img.set_pixel(x, y, c)
			bump.set_pixel(x, y, Color(hgt, hgt, hgt))
	img.generate_mipmaps()
	bump.bump_map_to_normal_map(5.0)
	bump.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.normal_enabled = true
	mat.normal_texture = ImageTexture.create_from_image(bump)
	mat.clearcoat_enabled = true # tarima barnizada
	mat.clearcoat = 0.3
	mat.uv1_scale = Vector3(2.5, 2.5, 1)
	mat.roughness = 0.55
	var q := PlaneMesh.new()
	q.size = Vector2(4.98, 4.98)
	_mesh(q, mat, Vector3(0, 0.001, 0))


func _rug() -> void:
	var img := Image.create(128, 192, false, Image.FORMAT_RGB8)
	for y in 192:
		for x in 128:
			var edge := mini(mini(x, 127 - x), mini(y, 191 - y))
			var c := Color(0.55, 0.16, 0.12)
			if edge < 10:
				c = Color(0.82, 0.68, 0.45)
			elif edge < 16 or (edge > 28 and edge < 32):
				c = Color(0.25, 0.12, 0.08)
			elif (x / 16 + y / 16) % 2 == 0 and edge > 36:
				c = Color(0.62, 0.22, 0.15)
			var knot := 0.85 + 0.15 * (sin(x * 1.6) * sin(y * 1.6)) # nudos del tejido
			img.set_pixel(x, y, c * knot)
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.normal_enabled = true
	mat.normal_texture = Tex.fabric().normal_texture # trama de hilos
	mat.uv1_scale = Vector3.ONE
	mat.roughness = 1.0
	var q := PlaneMesh.new()
	q.size = Vector2(1.8, 2.6)
	_mesh(q, mat, Vector3(0.1, 0.006, 0.6))


func _skirting() -> void:
	var c := Color(0.95, 0.93, 0.88)
	for z in [-2.49, 2.49]:
		_box(Vector3(0, 0.05, z), Vector3(5, 0.1, 0.02), c)
	for x in [-2.49, 2.49]:
		_box(Vector3(x, 0.05, 0), Vector3(0.02, 0.1, 5), c)


func _bookcase(p: Vector3) -> void:
	var wood := Color(0.36, 0.23, 0.13)
	_box(p + Vector3(-0.16, 0.9, 0), Vector3(0.04, 1.8, 1.0), _wood(wood.darkened(0.25))) # trasera
	_solid(p + Vector3(0, 0.9, 0), Vector3(0.36, 1.8, 1.0)) # todo el mueble choca
	for side in [-0.49, 0.49]:
		_box(p + Vector3(0.02, 0.9, side), Vector3(0.36, 1.8, 0.03), _wood(wood))
	var books := [Color(0.6, 0.15, 0.12), Color(0.15, 0.3, 0.5), Color(0.2, 0.42, 0.22), Color(0.75, 0.6, 0.25),
		Color(0.4, 0.2, 0.4), Color(0.85, 0.82, 0.7), Color(0.1, 0.1, 0.12)]
	for i in 5:
		var y := 0.02 + i * 0.42
		_box(p + Vector3(0.02, y, 0), Vector3(0.36, 0.03, 0.96), _wood(wood))
		if i == 4:
			break
		var z := -0.45
		while z < 0.42: # una fila de libros de alturas y grosores distintos, con algún hueco
			var t := _rng.randf_range(0.025, 0.06)
			var h := _rng.randf_range(0.22, 0.34)
			if _rng.randf() < 0.1:
				z += 0.08
				continue
			if i == 2 and z > 0.1 and z < 0.3: # en esta balda, un tarro con hormigas de cristal
				_jar(p + Vector3(0.05, y + 0.015, 0.2))
				z = 0.32
				continue
			_box(p + Vector3(0.04, y + 0.015 + h / 2.0, z + t / 2.0), Vector3(0.24, h, t), books[_rng.randi() % books.size()])
			z += t + 0.004


func _jar(p: Vector3) -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.8, 0.9, 0.95, 0.3)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	var c := CylinderMesh.new()
	c.top_radius = 0.06; c.bottom_radius = 0.06; c.height = 0.18
	_mesh(c, glass, p + Vector3(0, 0.09, 0))
	var soil := CylinderMesh.new()
	soil.top_radius = 0.057; soil.bottom_radius = 0.057; soil.height = 0.08
	_mesh(soil, _plain(Color(0.4, 0.28, 0.16)), p + Vector3(0, 0.04, 0))
	_box(p + Vector3(0, 0.19, 0), Vector3(0.12, 0.02, 0.12), Color(0.6, 0.45, 0.25))


func _armchair(p: Vector3) -> void:
	var fabric := Color(0.33, 0.45, 0.38)
	_box(p + Vector3(0, 0.22, 0), Vector3(0.8, 0.24, 0.8), _fabric(fabric.darkened(0.15)), true) # base (choca)
	_box(p + Vector3(0, 0.38, 0.03), Vector3(0.62, 0.1, 0.7), _fabric(fabric)) # cojín
	_box(p + Vector3(0, 0.65, 0.34), Vector3(0.8, 0.65, 0.14), _fabric(fabric)) # respaldo
	for x in [-0.36, 0.36]:
		_box(p + Vector3(x, 0.47, 0), Vector3(0.12, 0.3, 0.8), _fabric(fabric.darkened(0.05)))
	for dx in [-0.33, 0.33]:
		for dz in [-0.33, 0.33]:
			_box(p + Vector3(dx, 0.05, dz), Vector3(0.05, 0.1, 0.05), Color(0.2, 0.13, 0.08))
	_box(p + Vector3(-0.1, 0.5, 0.2), Vector3(0.3, 0.25, 0.1), _fabric(Color(0.85, 0.75, 0.5))) # cojín suelto


func _side_table(p: Vector3) -> void:
	var wood := Color(0.45, 0.3, 0.18)
	_box(p + Vector3(0, 0.5, 0), Vector3(0.45, 0.03, 0.45), _wood(wood), true)
	_box(p + Vector3(0, 0.25, 0), Vector3(0.05, 0.5, 0.05), _wood(wood))
	_box(p + Vector3(0, 0.02, 0), Vector3(0.3, 0.04, 0.3), _wood(wood))
	var mug := CylinderMesh.new()
	mug.top_radius = 0.04; mug.bottom_radius = 0.035; mug.height = 0.09
	_mesh(mug, _plain(Color(0.9, 0.88, 0.82)), p + Vector3(0.08, 0.56, 0.05))
	_box(p + Vector3(-0.06, 0.53, -0.05), Vector3(0.2, 0.03, 0.27), Color(0.2, 0.35, 0.25)) # libro de campo
	_label(p + Vector3(-0.06, 0.546, -0.05), "Hormigas\nde Canarias", 0.0006, 0.0, Color(0.95, 0.9, 0.7), true)


func _plant(p: Vector3, s := 1.0) -> void:
	var pot := CylinderMesh.new()
	pot.top_radius = 0.17 * s; pot.bottom_radius = 0.13 * s; pot.height = 0.32 * s
	var body := StaticBody3D.new()
	body.position = p + Vector3(0, 0.16 * s, 0)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.17 * s; shape.height = 0.32 * s
	col.shape = shape
	body.add_child(col)
	add_child(body)
	_mesh(pot, _plain(Color(0.72, 0.38, 0.22)), p + Vector3(0, 0.16 * s, 0))
	var leaf := _plain(Color(0.2, 0.45, 0.18))
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 14: # hojas alargadas que salen en abanico
		var q := QuadMesh.new()
		q.size = Vector2(0.09, _rng.randf_range(0.45, 0.75)) * s
		var m := _mesh(q, leaf, Vector3.ZERO)
		var a := i * 2.4
		m.rotation = Vector3(_rng.randf_range(0.2, 0.55), a, 0)
		m.position = p + Vector3(0, 0.3 * s, 0) + Basis.from_euler(m.rotation) * Vector3(0, q.size.y / 2.0, 0)


func _curtains(x: float) -> void:
	var cloth := _plain(Color(0.78, 0.62, 0.42))
	_box(Vector3(x, 2.1, -2.44), Vector3(1.9, 0.025, 0.025), Color(0.25, 0.2, 0.15)) # barra
	for side in [-1, 1]:
		for k in 5: # pliegues
			var px: float = x + side * (0.72 + k * 0.05)
			_mesh_box(Vector3(px, 1.45, -2.42 + (k % 2) * 0.02), Vector3(0.06, 1.3, 0.02), cloth)


func _radiator(p: Vector3) -> void:
	var white := Color(0.93, 0.93, 0.9)
	for k in 12:
		_box(p + Vector3(-0.42 + k * 0.077, 0.45, 0), Vector3(0.05, 0.55, 0.08), white)
	_box(p + Vector3(0, 0.2, 0), Vector3(0.95, 0.04, 0.06), white)
	_box(p + Vector3(0, 0.72, 0), Vector3(0.95, 0.03, 0.06), white)


func _pendant(p: Vector3) -> void:
	_box(p + Vector3(0, -0.25, 0), Vector3(0.01, 0.5, 0.01), Color(0.1, 0.1, 0.1))
	var shade := CylinderMesh.new()
	shade.top_radius = 0.08; shade.bottom_radius = 0.24; shade.height = 0.2
	var mat := _plain(Color(0.9, 0.8, 0.6))
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.6)
	mat.emission_energy_multiplier = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(shade, mat, p + Vector3(0, -0.58, 0))


## Puerta abierta hacia dentro (bisagra a la izquierda) para poder entrar y salir andando.
func _door(p: Vector3) -> void:
	var wood := Color(0.62, 0.45, 0.3)
	var trim := Color(0.95, 0.93, 0.88)
	for x in [-0.5, 0.5]: # marco
		_box(p + Vector3(x, 1.05, -0.01), Vector3(0.1, 2.1, 0.03), trim)
	_box(p + Vector3(0, 2.13, -0.01), Vector3(1.1, 0.08, 0.03), trim)
	var hinge := Node3D.new()
	hinge.position = p + Vector3(-0.45, 0, -0.03)
	hinge.rotation.y = PI / 2.0 * 0.92 # casi del todo abierta, pegada a la pared
	add_child(hinge)
	_mesh_box(Vector3(0.45, 1.02, 0), Vector3(0.88, 2.04, 0.04), _wood(wood)).reparent(hinge, false)
	for y in [0.5, 1.45]: # cuarterones por las dos caras
		for z in [-0.022, 0.022]:
			_mesh_box(Vector3(0.45, y, z), Vector3(0.6, 0.6, 0.006), _wood(wood.darkened(0.12))).reparent(hinge, false)
	_mesh_box(Vector3(0.8, 1.0, 0.05), Vector3(0.12, 0.025, 0.04), _plain(Color(0.75, 0.65, 0.3))).reparent(hinge, false)


func _boxes(p: Vector3) -> void:
	var before := get_child_count()
	var card := Color(0.72, 0.55, 0.35)
	_box(p + Vector3(0, 0.15, 0), Vector3(0.5, 0.3, 0.4), card, true)
	_box(p + Vector3(0.05, 0.4, 0.02), Vector3(0.36, 0.2, 0.3), card.lightened(0.06), true)
	_box(p + Vector3(0, 0.15, 0), Vector3(0.52, 0.04, 0.42), Color(0.85, 0.8, 0.6)) # cinta
	_label(p + Vector3(0.26, 0.17, 0), "HORMITIENDA", 0.0011, PI / 2.0, Color(0.3, 0.18, 0.08))
	_label(p + Vector3(0.235, 0.42, 0.02), "FRÁGIL", 0.0012, PI / 2.0, Color(0.6, 0.1, 0.08))
	add_child(boxes)
	for ch in get_children().slice(before):
		if ch != boxes:
			ch.reparent(boxes)


## Cuadros con láminas de hormigas dibujadas en la pared derecha y en la de la puerta.
func _pictures() -> void:
	_picture(Vector3(2.49, 1.55, 0.1), -PI / 2.0, Vector2(0.55, 0.42), "Lasius niger", Color(0.12, 0.1, 0.08))
	_picture(Vector3(2.49, 1.6, 0.85), -PI / 2.0, Vector2(0.4, 0.55), "Messor barbarus", Color(0.45, 0.12, 0.06))
	_picture(Vector3(-0.6, 1.6, 2.49), PI, Vector2(0.7, 0.5), "Formica rufa", Color(0.55, 0.25, 0.1))
	_picture(Vector3(-2.49, 1.65, 1.3), PI / 2.0, Vector2(0.45, 0.45), "Tetramorium", Color(0.3, 0.2, 0.12))


func _picture(p: Vector3, yaw: float, size: Vector2, title: String, ant: Color) -> void:
	var holder := Node3D.new()
	holder.position = p
	holder.rotation.y = yaw
	add_child(holder)
	var frame := BoxMesh.new()
	frame.size = Vector3(size.x + 0.06, size.y + 0.06, 0.03)
	_mesh(frame, _plain(Color(0.3, 0.2, 0.1)), Vector3(0, 0, 0.0), holder)
	var q := QuadMesh.new()
	q.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _ant_plate(ant)
	mat.roughness = 0.8
	_mesh(q, mat, Vector3(0, 0, 0.017), holder)
	var l := Label3D.new()
	l.text = title
	l.font_size = 48
	l.pixel_size = 0.0011
	l.modulate = Color(0.25, 0.18, 0.1)
	l.outline_size = 0
	l.position = Vector3(0, -size.y / 2.0 + 0.04, 0.019)
	holder.add_child(l)


## Lámina de papel antiguo con una hormiga vista desde arriba.
func _ant_plate(ant: Color) -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var n := 0.04 * sin(x * 0.7 + y * 0.3) * sin(y * 0.5)
			img.set_pixel(x, y, Color(0.93, 0.87, 0.72) * (1.0 + n))
	for leg in 3: # patas a cada lado
		var y0 := 50 + leg * 10
		for t in 30:
			for side in [-1, 1]:
				var x: int = 64 + side * (6 + t)
				var y := y0 + int((t - 15) * (0.6 if leg == 2 else (-0.6 if leg == 0 else 0.0))) + t / 4
				img.set_pixel(clampi(x, 0, 127), clampi(y, 0, 127), ant)
	for part in [[64, 30, 11], [64, 52, 8], [64, 82, 17]]: # cabeza, tórax, gáster
		_disc(img, part[0], part[1], part[2], ant)
	for side in [-1, 1]: # antenas
		for t in 20:
			img.set_pixel(64 + side * (4 + t / 2), 22 - t, ant)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if Vector2(x - cx, (y - cy) * 0.8).length() <= r: # un poco alargado
				img.set_pixel(clampi(x, 0, 127), clampi(y, 0, 127), c.lightened(0.15 if x < cx - r / 3 else 0.0))


## Reloj de pared con la hora del juego.
func _clock(p: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = p
	holder.rotation.y = -PI / 2.0
	add_child(holder)
	var face := CylinderMesh.new()
	face.top_radius = 0.17; face.bottom_radius = 0.17; face.height = 0.03
	var m := _mesh(face, _plain(Color(0.97, 0.95, 0.9)), Vector3.ZERO, holder)
	m.rotation.x = PI / 2.0
	var rim := TorusMesh.new()
	rim.inner_radius = 0.165; rim.outer_radius = 0.19
	var r := _mesh(rim, _plain(Color(0.3, 0.2, 0.1)), Vector3.ZERO, holder)
	r.rotation.x = PI / 2.0
	for i in 12:
		var a := i / 12.0 * TAU
		var tick := BoxMesh.new()
		tick.size = Vector3(0.008, 0.025 if i % 3 == 0 else 0.012, 0.005)
		var t := _mesh(tick, _plain(Color(0.15, 0.1, 0.08)), Vector3(sin(a), cos(a), 0) * 0.14 + Vector3(0, 0, 0.017), holder)
		t.rotation.z = -a
	for hand in [[_hour_hand, 0.08, 0.012], [_min_hand, 0.13, 0.007]]:
		hand[0].position = Vector3(0, 0, 0.02)
		holder.add_child(hand[0])
		var hb := BoxMesh.new()
		hb.size = Vector3(hand[2], hand[1], 0.004)
		_mesh(hb, _plain(Color(0.1, 0.08, 0.06)), Vector3(0, hand[1] / 2.0, 0), hand[0])


func _desk_props() -> void:
	# cuaderno de notas, lupa y una jarra con pinceles y pinzas a la derecha del estante
	_box(Vector3(0.62, 0.757, -1.9), Vector3(0.18, 0.015, 0.24), Color(0.85, 0.8, 0.6))
	_box(Vector3(0.62, 0.765, -1.9), Vector3(0.16, 0.002, 0.22), Color(0.97, 0.96, 0.92))
	var cup := CylinderMesh.new()
	cup.top_radius = 0.035; cup.bottom_radius = 0.035; cup.height = 0.1
	_mesh(cup, _plain(Color(0.25, 0.35, 0.5)), Vector3(0.78, 0.8, -2.3))
	for k in 3:
		var tool := _mesh_box(Vector3(0.775 + k * 0.006, 0.88, -2.3 + (k - 1) * 0.01), Vector3(0.004, 0.16, 0.004),
			_plain([Color(0.7, 0.7, 0.72), Color(0.6, 0.4, 0.2), Color(0.8, 0.2, 0.15)][k]))
		tool.rotation.z = (k - 1) * 0.15
	var lens := CylinderMesh.new()
	lens.top_radius = 0.04; lens.bottom_radius = 0.04; lens.height = 0.006
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.95, 1.0, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh(lens, glass, Vector3(-0.7, 0.76, -1.85))
	_box(Vector3(-0.62, 0.758, -1.83), Vector3(0.1, 0.012, 0.018), Color(0.2, 0.12, 0.06))


# ---------------------------------------------------------------- muebles de la tienda (parte 2)

## Monta un mueble comprado (ver data/furniture.gd) y lo devuelve.
func furniture(f: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.position = f.pos
	n.rotation.y = f.yaw
	add_child(n)
	var w: float = f.width
	var d: float = f.depth
	var h: float = f.height
	var wood: Color = f.wood
	var body := StaticBody3D.new() # todo el mueble choca
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, h + (0.4 if f.id == "vitrina" else 0.0), d)
	col.shape = shape
	col.position.y = shape.size.y / 2.0
	body.add_child(col)
	n.add_child(body)
	if f.id == "vitrina":
		_box_in(n, Vector3(0, h / 2.0, 0), Vector3(w, h, d), _wood(wood)) # mueble cerrado
		for x in [-w / 4.0, w / 4.0]: # puertas con tirador
			_box_in(n, Vector3(x, h / 2.0, d / 2.0 + 0.005), Vector3(w / 2.0 - 0.02, h - 0.06, 0.01), _wood(wood.lightened(0.12)))
			_box_in(n, Vector3(x * 0.2, h / 2.0, d / 2.0 + 0.015), Vector3(0.015, 0.12, 0.015), Color(0.75, 0.75, 0.78))
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.75, 0.88, 0.95, 0.18)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = 0.05
		glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		var g := BoxMesh.new()
		g.size = Vector3(w, 0.38, d)
		_mesh(g, glass, Vector3(0, h + 0.19, 0), n)
		_box_in(n, Vector3(0, h + 0.39, 0), Vector3(w + 0.02, 0.02, d + 0.02), _wood(wood)) # techo con luz cálida
		var led := _plain(Color(1.0, 0.75, 0.5))
		led.emission_enabled = true
		led.emission = Color(1.0, 0.6, 0.35)
		led.emission_energy_multiplier = 0.8
		var strip := BoxMesh.new()
		strip.size = Vector3(w - 0.1, 0.008, 0.02)
		_mesh(strip, led, Vector3(0, h + 0.375, -d / 2.0 + 0.04), n)
		var screen := Label3D.new() # termostato
		screen.text = "%d °C" % int(f.temp)
		screen.font_size = 48
		screen.pixel_size = 0.0009
		screen.modulate = Color(0.4, 1.0, 0.5)
		screen.outline_size = 0
		screen.position = Vector3(w / 2.0 - 0.09, h - 0.07, d / 2.0 + 0.012)
		n.add_child(screen)
		_box_in(n, Vector3(w / 2.0 - 0.09, h - 0.07, d / 2.0 + 0.008), Vector3(0.1, 0.05, 0.005), Color(0.05, 0.05, 0.06))
	else:
		var thick := 0.05 if f.id == "mesa_grande" else 0.035
		_box_in(n, Vector3(0, h - thick / 2.0, 0), Vector3(w, thick, d), _wood(wood))
		for x in [-w / 2.0 + 0.04, w / 2.0 - 0.04]:
			for z in [-d / 2.0 + 0.04, d / 2.0 - 0.04]:
				_box_in(n, Vector3(x, (h - thick) / 2.0, z), Vector3(0.05, h - thick, 0.05), _wood(wood.darkened(0.15)))
		if f.id == "mesa_grande": # cajón y travesaño
			_box_in(n, Vector3(0, h - 0.11, d / 2.0 - 0.01), Vector3(0.5, 0.1, 0.02), _wood(wood.lightened(0.1)))
			_box_in(n, Vector3(0, h - 0.11, d / 2.0 + 0.002), Vector3(0.1, 0.015, 0.015), Color(0.7, 0.6, 0.3))
			_box_in(n, Vector3(0, 0.15, 0), Vector3(w - 0.1, 0.03, 0.03), _wood(wood.darkened(0.15)))
		else: # balda baja con un par de cajas de material
			_box_in(n, Vector3(0, 0.18, 0), Vector3(w - 0.06, 0.02, d - 0.06), _wood(wood))
			_box_in(n, Vector3(-0.25, 0.26, 0), Vector3(0.22, 0.14, 0.2), Color(0.72, 0.55, 0.35))
			_box_in(n, Vector3(0.2, 0.24, 0.02), Vector3(0.18, 0.1, 0.25), Color(0.85, 0.85, 0.9))
	for k in f.slots: # calzos bajo cada tubo, como en el escritorio
		var x: float = (k - (f.slots - 1) / 2.0) * 0.2
		for dx in [-0.06, 0.06]:
			_box_in(n, Vector3(x + dx, h + 0.005, 0.15), Vector3(0.012, 0.01, 0.03), Color(0.65, 0.5, 0.33))
	return n


func _box_in(parent: Node, pos: Vector3, size: Vector3, c) -> void:
	var b := BoxMesh.new()
	b.size = size
	_mesh(b, c if c is Material else _plain(c), pos, parent)


# ---------------------------------------------------------------- ayudas

func _label(p: Vector3, text: String, px: float, yaw: float, c: Color, flat := false) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = px
	l.modulate = c
	l.outline_size = 0
	l.position = p
	l.rotation.y = yaw
	if flat:
		l.rotation.x = -PI / 2.0
	add_child(l)


func _wood(c: Color) -> StandardMaterial3D:
	return Tex.tinted(Tex.wood_neutral(), c)


func _fabric(c: Color) -> StandardMaterial3D:
	return Tex.tinted(Tex.fabric(), c, 1.1)


func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


func _mesh(mesh: Mesh, mat: Material, pos: Vector3, parent: Node = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m


func _mesh_box(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, mat, pos)


## c: un color (material liso) o un material ya hecho (madera, tela...).
func _box(pos: Vector3, size: Vector3, c, solid := false) -> void:
	_mesh_box(pos, size, c if c is Material else _plain(c))
	if solid:
		_solid(pos, size)


## Caja invisible con la que choca el jugador.
func _solid(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)


## Mesa de cruces (fase 2 de los cruces): banco de laboratorio con microscopio, incubadora con luz de
## estado (meta "glow": material, "light": luz), gradilla con dos tubos y cuaderno. Frente hacia la habitación.
func lab() -> Node3D:
	var n := Node3D.new()
	n.position = LAB_POS
	n.rotation.y = PI
	add_child(n)
	var w := 0.8
	var d := 0.45
	var h := 0.82
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, h + 0.3, d)
	col.shape = shape
	col.position.y = shape.size.y / 2.0
	body.add_child(col)
	n.add_child(body)
	var wood := _wood(Color(0.3, 0.22, 0.16))
	var metal := _plain(Color(0.75, 0.76, 0.78))
	var dark := _plain(Color(0.12, 0.12, 0.13))
	var white := _plain(Color(0.92, 0.92, 0.9))
	_box_in(n, Vector3(0, h - 0.02, 0), Vector3(w, 0.04, d), wood) # tablero
	_box_in(n, Vector3(0, h + 0.003, 0), Vector3(w - 0.04, 0.006, d - 0.04), _plain(Color(0.85, 0.87, 0.85))) # superficie de laboratorio
	for x in [-w / 2.0 + 0.04, w / 2.0 - 0.04]:
		for z in [-d / 2.0 + 0.04, d / 2.0 - 0.04]:
			_box_in(n, Vector3(x, (h - 0.04) / 2.0, z), Vector3(0.04, h - 0.04, 0.04), wood)
	_box_in(n, Vector3(0, 0.25, 0), Vector3(w - 0.08, 0.02, d - 0.08), wood) # balda de abajo
	_box_in(n, Vector3(0.15, 0.3, 0), Vector3(0.3, 0.08, 0.25), _plain(Color(0.25, 0.35, 0.5))) # cajas de placas
	var top := h + 0.006
	# microscopio
	var m := Node3D.new()
	m.position = Vector3(-0.24, top, -0.02)
	n.add_child(m)
	_box_in(m, Vector3(0, 0.015, 0), Vector3(0.13, 0.03, 0.17), dark)
	_box_in(m, Vector3(0, 0.13, -0.06), Vector3(0.035, 0.22, 0.04), dark)
	_box_in(m, Vector3(0, 0.1, 0.0), Vector3(0.1, 0.012, 0.09), dark) # platina
	_box_in(m, Vector3(0, 0.107, 0.0), Vector3(0.07, 0.003, 0.025), _plain(Color(0.8, 0.9, 1.0))) # portaobjetos
	var tube := CylinderMesh.new()
	tube.top_radius = 0.017; tube.bottom_radius = 0.014; tube.height = 0.14
	var t := _mesh(tube, white, Vector3(0, 0.2, -0.015), m)
	t.rotation.x = 0.35
	var eye := CylinderMesh.new()
	eye.top_radius = 0.011; eye.bottom_radius = 0.011; eye.height = 0.04
	_mesh(eye, dark, Vector3(0, 0.285, -0.045), m).rotation.x = 0.35
	var obj := CylinderMesh.new()
	obj.top_radius = 0.009; obj.bottom_radius = 0.006; obj.height = 0.03
	_mesh(obj, metal, Vector3(0, 0.125, 0.005), m)
	# incubadora con puerta de cristal y luz de estado
	var inc := Node3D.new()
	inc.position = Vector3(0.2, top, -0.03)
	n.add_child(inc)
	_box_in(inc, Vector3(0, 0.13, -0.01), Vector3(0.3, 0.26, 0.26), white)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.85, 0.95, 0.3)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	_box_in(inc, Vector3(0, 0.13, 0.125), Vector3(0.24, 0.2, 0.006), glass)
	_box_in(inc, Vector3(0.105, 0.13, 0.133), Vector3(0.012, 0.08, 0.012), metal) # tirador
	var petri := CylinderMesh.new()
	petri.top_radius = 0.035; petri.bottom_radius = 0.035; petri.height = 0.012
	_mesh(petri, _plain(Color(0.85, 0.8, 0.6)), Vector3(0, 0.07, 0.03), inc)
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.albedo_color = Color(0.2, 0.2, 0.2)
	_box_in(inc, Vector3(-0.08, 0.245, 0.122), Vector3(0.08, 0.018, 0.006), glow) # piloto
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0.13, 0.0)
	light.omni_range = 0.45
	light.light_energy = 0.0
	inc.add_child(light)
	n.set_meta("glow", glow)
	n.set_meta("light", light)
	# gradilla con dos tubos con líquido de colores y cuaderno
	_box_in(n, Vector3(-0.02, top + 0.03, 0.14), Vector3(0.14, 0.012, 0.05), wood)
	for k in 2:
		var x := -0.06 + k * 0.08
		var vial := CylinderMesh.new()
		vial.top_radius = 0.009; vial.bottom_radius = 0.009; vial.height = 0.1
		_mesh(vial, glass, Vector3(x, top + 0.05, 0.14), n)
		var liquid := CylinderMesh.new()
		liquid.top_radius = 0.0075; liquid.bottom_radius = 0.0075; liquid.height = 0.04
		_mesh(liquid, _plain([Color(0.95, 0.6, 0.1), Color(0.2, 0.45, 0.95)][k]), Vector3(x, top + 0.02, 0.14), n)
	_box_in(n, Vector3(0.0, top + 0.005, -0.12), Vector3(0.16, 0.01, 0.12), _plain(Color(0.55, 0.15, 0.12))) # cuaderno
	return n


## Trofeo del final de los cruces: una reina de Formica prismatica bajo una campana de cristal, sobre la
## incubadora de la mesa de cruces, con una placa dorada.
func trophy(lab_node: Node3D) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(0.2, 0.826 + 0.26, -0.03) # encima de la incubadora
	lab_node.add_child(n)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.78, 0.3)
	gold.metallic = 0.9
	gold.roughness = 0.25
	_box_in(n, Vector3(0, 0.015, 0), Vector3(0.13, 0.03, 0.13), _wood(Color(0.2, 0.12, 0.07)))
	_box_in(n, Vector3(0, 0.016, 0.066), Vector3(0.08, 0.016, 0.003), gold) # placa
	var ant: Node3D = preload("res://scenes/ant/ant.gd").new().setup(GameState.species("formica_prismatica"), "reina", Vector3(0, 0.03, 0), 0.0)
	ant.scale_factor = 5.0 # una reina de 4,5 cm: se ve bien bajo la campana
	n.add_child(ant)
	ant.set_process(false) # quieta, como en un museo
	ant.rotation.y = 0.7
	var dome := SphereMesh.new()
	dome.radius = 0.058
	dome.height = 0.058 # semiesfera: alto = radio
	dome.is_hemisphere = true
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.92, 1.0, 0.18)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.03
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(dome, glass, Vector3(0, 0.03, 0), n)
	return n
