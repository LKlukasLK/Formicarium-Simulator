extends Node3D
## Casa: una habitación con escritorio y estante de tubos de ensayo. Está dentro del jardín (garden.gd
## la coloca y le pasa el jugador), así que se entra andando por la puerta, sin cambiar de escena.
## Coordenadas locales: la habitación va de -2.5 a 2.5 en x y z; la puerta está en la pared +z.

const TubeView := preload("res://scenes/house/tube_view.gd")
const HouseDecor := preload("res://scenes/house/house_decor.gd")
const Furniture := preload("res://data/furniture.gd")
const Colony := preload("res://scripts/colony.gd")
const Encyclopedia := preload("res://scripts/encyclopedia.gd")
const Tex := preload("res://scripts/tex.gd")

const DESK_Y := 0.75
const TUBE_Y := DESK_Y + 0.035
const TUBE_Z := -1.95
const SHELF2_Y := DESK_Y + 0.42 # balda extra sobre el escritorio
const SHELF2_Z := -2.27
const REACH := 1.5
const AIM_ANGLE := 0.22 # generoso: los huecos están a 20 cm y gana el más cercano a la mirilla
const TUBES := [["tubo_16", "16 mm"], ["tubo_20", "20 mm"]]
const HALF := 2.5 # media habitación (interior)
const HEIGHT := 2.7
const WALL := 0.1
const DOOR := Rect2(0.45, 0.0, 0.9, 2.1) # hueco de la puerta en la pared +z (x, y, ancho, alto)
const WINDOW := Rect2(-2.0, 1.2, 1.2, 0.8) # hueco de la ventana en la pared -z
const ROOF_ANGLE := 0.55 # rad, unos 31°
const EAVE := 0.4 # lo que sobresale el tejado

var player # lo pone el jardín
var tubes: Array = [] # TubeView por hueco
var panel := PanelContainer.new()
var shelf2 := Node3D.new()
var decor := HouseDecor.new()
var furniture := {} # id → mueble ya montado en la habitación
var lab: Node3D # mesa de cruces, cuando llega
var trophy: Node3D # la prismática bajo campana, al acabar los cruces
const HYBRIDS := preload("res://data/hybrids.gd")
const Bugs := preload("res://data/bugs.gd")
var lamp: SpotLight3D
var _setup := {"tube": "tubo_16", "water": "media", "cotton": "apretado"}
var obs_cam := Camera3D.new() # vista de observación [V]
var obs_slot := -1
var _orbit := Vector3.ZERO # giro, inclinación, distancia de la vista de observación
var _on_arena := false # Espacio: la vista se centra en la zona de forrajeo en vez de en el nido


func _ready() -> void:
	_build_room()
	_build_outside()
	for i in GameState.MAX_SLOTS:
		var t := TubeView.new()
		t.transform = slot_xform(i)
		add_child(t)
		tubes.append(t)
	obs_cam.near = 0.005 # el tubo mide 15 cm: hay que poder acercarse mucho
	obs_cam.fov = 45.0
	add_child(obs_cam)
	var ui := CanvasLayer.new()
	add_child(ui)
	panel.visible = false
	ui.add_child(panel)


## ¿Está este punto (del mundo) dentro de la habitación?
func contains(world: Vector3) -> bool:
	var p := to_local(world)
	return absf(p.x) < HALF and absf(p.z) < HALF and p.y < HEIGHT

## Dónde va el tubo de un hueco y hacia dónde mira (los muebles de la parte 2 están girados).
static func slot_xform(i: int) -> Transform3D:
	if i >= Furniture.FIRST_SLOT:
		return Furniture.slot_transform(i)
	return Transform3D(Basis(), slot_position(i))


static func slot_position(i: int) -> Vector3:
	if i >= 6:
		return Vector3(-0.5 + (i - 6) * 0.2, SHELF2_Y + 0.035, SHELF2_Z)
	return Vector3(-0.5 + i * 0.2, TUBE_Y, TUBE_Z)


func _build_room() -> void:
	lamp = SpotLight3D.new() # flexo: foco hacia el estante
	lamp.position = Vector3(0.1, 1.42, -1.75)
	lamp.rotation.x = -PI / 2.0
	lamp.light_color = Color(1.0, 0.93, 0.82)
	lamp.light_energy = 1.3 # más no deja ver los tubos de cerca: todo sale quemado
	lamp.spot_range = 2.0
	lamp.spot_angle = 50.0
	lamp.shadow_enabled = true
	add_child(lamp)
	var room := OmniLight3D.new()
	room.position = Vector3(0, 2.4, 0.5)
	room.light_energy = 0.35
	room.omni_range = 6.0
	add_child(room)

	_box(Vector3(0, -0.05, 0), Vector3(5, 0.1, 5), Color(0.55, 0.38, 0.24), true) # suelo de madera
	_box(Vector3(0, HEIGHT, 0), Vector3(5, 0.1, 5), Color(0.9, 0.9, 0.88), true) # techo
	# paredes con dos caras (dentro pintura, fuera revoco) y huecos para la puerta y la ventana
	_wall(Vector3(0, 0, -1), WINDOW)
	_wall(Vector3(0, 0, 1), DOOR)
	_wall(Vector3(-1, 0, 0), Rect2())
	_wall(Vector3(1, 0, 0), Rect2())
	# ventana de cristal de verdad: se ve el jardín
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.85, 0.95, 0.12)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 0.9
	var g := BoxMesh.new()
	g.size = Vector3(WINDOW.size.x, WINDOW.size.y, 0.01)
	g.material = glass
	var gm := MeshInstance3D.new()
	gm.mesh = g
	gm.position = Vector3(WINDOW.get_center().x, WINDOW.get_center().y, -HALF - WALL / 2.0)
	add_child(gm)
	var frame := Color(0.96, 0.96, 0.94)
	var wc := gm.position
	_box(wc, Vector3(WINDOW.size.x, 0.04, 0.05), frame, false) # parteluz y travesaño
	_box(wc, Vector3(0.04, WINDOW.size.y, 0.05), frame, false)
	for dy in [-1, 1]:
		_box(wc + Vector3(0, dy * (WINDOW.size.y / 2.0 + 0.02), 0), Vector3(WINDOW.size.x + 0.08, 0.04, WALL + 0.02), frame, false)
	for dx in [-1, 1]:
		_box(wc + Vector3(dx * (WINDOW.size.x / 2.0 + 0.02), 0, 0), Vector3(0.04, WINDOW.size.y + 0.08, WALL + 0.02), frame, false)
	_box(Vector3(wc.x, WINDOW.position.y - 0.03, -HALF + 0.06), Vector3(WINDOW.size.x + 0.16, 0.03, 0.14), frame, false) # alféizar
	# escritorio y estante para tubos
	var wood := Color(0.42, 0.28, 0.17)
	_box(Vector3(0, DESK_Y - 0.02, -2.1), Vector3(1.8, 0.04, 0.7), wood, true, self, true)
	for x in [-0.85, 0.85]:
		_box(Vector3(x, (DESK_Y - 0.04) / 2.0, -2.1), Vector3(0.05, DESK_Y - 0.04, 0.65), wood, true, self, true)
	_box(Vector3(0.05, DESK_Y + 0.008, TUBE_Z), Vector3(1.3, 0.016, 0.06), Color(0.75, 0.6, 0.42), false, self, true)
	# balda extra (se ve cuando la compras)
	add_child(shelf2)
	_box(Vector3(0.05, SHELF2_Y - 0.01, -2.33), Vector3(1.3, 0.02, 0.34), wood, false, shelf2, true)
	for x in [-0.55, 0.65]:
		_box(Vector3(x, SHELF2_Y - 0.08, -2.47), Vector3(0.02, 0.14, 0.04), Color(0.3, 0.3, 0.3), false, shelf2)
	for i in range(6, Furniture.FIRST_SLOT):
		var p2 := slot_position(i)
		for dx in [-0.06, 0.06]:
			_box(Vector3(p2.x + dx, SHELF2_Y + 0.007, SHELF2_Z), Vector3(0.012, 0.01, 0.03), Color(0.65, 0.5, 0.33), false, shelf2)
	for i in 6:
		var p := slot_position(i)
		for dx in [-0.06, 0.06]: # calzos bajo cada extremo del tubo
			_box(Vector3(p.x + dx, DESK_Y + 0.021, TUBE_Z), Vector3(0.012, 0.01, 0.03), Color(0.65, 0.5, 0.33), false)
	# flexo
	_box(Vector3(0.1, DESK_Y + 0.35, -2.3), Vector3(0.02, 0.7, 0.02), Color(0.2, 0.2, 0.2), false)
	_box(Vector3(0.1, 1.47, -1.95), Vector3(0.12, 0.05, 0.7), Color(0.2, 0.2, 0.2), false)
	add_child(decor)
	decor.build()


## Pared de la cara n (vector hacia fuera) con un hueco opcional (en x/y locales para las paredes ±z).
## Cada trozo: choque, cara de dentro pintada, cara de fuera revocada y zócalo de piedra abajo.
func _wall(n: Vector3, hole: Rect2) -> void:
	var along_x := n.z != 0.0
	var u_max := HALF + WALL if along_x else HALF # las paredes ±z tapan también las esquinas
	var pieces: Array = [Rect2(-u_max, 0, u_max * 2.0, HEIGHT)]
	if hole.has_area():
		pieces = [Rect2(-u_max, 0, hole.position.x + u_max, HEIGHT), Rect2(hole.end.x, 0, u_max - hole.end.x, HEIGHT),
			Rect2(hole.position.x, hole.end.y, hole.size.x, HEIGHT - hole.end.y)]
		if hole.position.y > 0.0:
			pieces.append(Rect2(hole.position.x, 0, hole.size.x, hole.position.y))
	var mid := n * (HALF + WALL / 2.0)
	for r in pieces:
		var c: Vector2 = r.get_center()
		var pos: Vector3 = mid + (Vector3(c.x, c.y, 0) if along_x else Vector3(0, c.y, c.x))
		var size: Vector3 = Vector3(r.size.x, r.size.y, WALL) if along_x else Vector3(WALL, r.size.y, r.size.x)
		var thin: Vector3 = Vector3(r.size.x, r.size.y, WALL / 2.0) if along_x else Vector3(WALL / 2.0, r.size.y, r.size.x)
		_solid(pos, size)
		_mesh_box(pos - n * WALL / 4.0, thin, _paint())
		_mesh_box(pos + n * WALL / 4.0, thin, _plaster())
		if r.position.y == 0.0: # zócalo
			var h := 0.35
			var zs: Vector3 = Vector3(r.size.x, h, 0.03) if along_x else Vector3(0.03, h, r.size.x)
			_mesh_box(Vector3(pos.x, h / 2.0, pos.z) + n * (WALL / 2.0 + 0.012), zs, _stone())


## Fuera: acera, escalón, marco de la puerta, farol, número, alféizar, tejado de tejas y chimenea.
func _build_outside() -> void:
	var out := HALF + WALL
	var stone := _stone()
	for side in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]: # acera alrededor
		var along_x: bool = side.z != 0.0
		var size := Vector3(out * 2.0 + 0.8, 0.03, 0.4) if along_x else Vector3(0.4, 0.03, out * 2.0)
		_mesh_box(side * (out + 0.2) + Vector3(0, 0.012, 0), size, _paving())
	_box(Vector3(DOOR.get_center().x, 0.04, out + 0.3), Vector3(1.3, 0.08, 0.6), Color(0.62, 0.6, 0.56), false) # escalón: sin choque, 10 cm de borde frenan al jugador como una pared
	_box(Vector3(DOOR.get_center().x, 0.085, out + 0.3), Vector3(0.75, 0.012, 0.45), Color(0.42, 0.3, 0.18), false) # felpudo
	var trim := Color(0.95, 0.95, 0.92)
	var dz := out + 0.01
	for x in [DOOR.position.x - 0.05, DOOR.end.x + 0.05]: # marco de la puerta por fuera
		_box(Vector3(x, DOOR.size.y / 2.0, dz), Vector3(0.1, DOOR.size.y + 0.1, 0.03), trim, false)
	_box(Vector3(DOOR.get_center().x, DOOR.end.y + 0.05, dz), Vector3(DOOR.size.x + 0.2, 0.1, 0.03), trim, false)
	_mesh_box(Vector3(DOOR.end.x + 0.35, 2.0, out + 0.06), Vector3(0.12, 0.2, 0.1), _plain(Color(0.12, 0.12, 0.12)))
	var bulb := _plain(Color(1.0, 0.85, 0.55))
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.75, 0.4)
	_mesh_box(Vector3(DOOR.end.x + 0.35, 1.98, out + 0.115), Vector3(0.08, 0.12, 0.01), bulb)
	porch_light = OmniLight3D.new()
	porch_light.position = Vector3(DOOR.end.x + 0.35, 1.95, out + 0.35)
	porch_light.light_color = Color(1.0, 0.78, 0.5)
	porch_light.light_energy = 1.2
	porch_light.omni_range = 4.0
	add_child(porch_light)
	var plate := Label3D.new()
	plate.text = "7"
	plate.font_size = 64
	plate.pixel_size = 0.002
	plate.modulate = Color(0.2, 0.15, 0.1)
	plate.outline_size = 0
	plate.position = Vector3(DOOR.position.x - 0.35, 1.7, out + 0.02)
	add_child(plate)
	_box(Vector3(WINDOW.get_center().x, WINDOW.position.y - 0.04, -out - 0.06), Vector3(WINDOW.size.x + 0.2, 0.04, 0.14), trim, false)
	# tejado a dos aguas: la cumbrera va a lo largo de x
	var half := out + EAVE
	var top := HEIGHT + 0.05
	var slope := half / cos(ROOF_ANGLE)
	var tiles := _tiles()
	for sgn in [-1.0, 1.0]:
		var m := _mesh_box(Vector3(0, top + half / 2.0 * tan(ROOF_ANGLE) + 0.05, sgn * half / 2.0),
			Vector3(out * 2.0 + 0.6, 0.08, slope), tiles)
		m.rotation.x = sgn * ROOF_ANGLE
		var fascia := _mesh_box(Vector3(0, top - 0.02, sgn * half), Vector3(out * 2.0 + 0.6, 0.12, 0.03), _plain(trim))
		fascia.rotation.x = sgn * ROOF_ANGLE
	var ridge := CylinderMesh.new()
	ridge.top_radius = 0.08
	ridge.bottom_radius = 0.08
	ridge.height = out * 2.0 + 0.6
	var rm := MeshInstance3D.new()
	rm.mesh = ridge
	rm.material_override = _plain(Color(0.55, 0.22, 0.12))
	rm.rotation.z = PI / 2.0
	rm.position = Vector3(0, top + half * tan(ROOF_ANGLE) + 0.06, 0)
	add_child(rm)
	var attic := PrismMesh.new() # los hastiales: el triángulo de pared bajo el tejado
	var h := half * tan(ROOF_ANGLE) - 0.02
	attic.size = Vector3(out * 2.0, h, out * 2.0)
	var am := MeshInstance3D.new()
	am.mesh = attic
	am.material_override = _plaster()
	am.rotation.y = PI / 2.0
	am.position = Vector3(0, top + h / 2.0, 0)
	add_child(am)
	_mesh_box(Vector3(-1.5, top + 1.75, -1.0), Vector3(0.5, 1.5, 0.5), _plaster()) # chimenea
	_mesh_box(Vector3(-1.5, top + 2.52, -1.0), Vector3(0.6, 0.06, 0.6), _stone())


# ---------------------------------------------------------------- materiales

static var _mats := {}


func _paint() -> StandardMaterial3D:
	return _textured("pintura", Color(0.88, 0.85, 0.78), 0.03, 3.0)


func _plaster() -> StandardMaterial3D:
	return _textured("revoco", Color(0.93, 0.89, 0.8), 0.08, 1.5)


func _stone() -> StandardMaterial3D:
	return _textured("piedra", Color(0.5, 0.48, 0.45), 0.18, 1.0)


func _paving() -> StandardMaterial3D:
	return _textured("acera", Color(0.5, 0.48, 0.45), 0.12, 2.0)


## Material con grano de ruido (para que las paredes no parezcan de plástico liso).
func _textured(key: String, base: Color, grain: float, scale: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	for y in 128:
		for x in 128:
			var n := rng.randf_range(-1, 1) * 0.5 + sin(x * 0.21 + sin(y * 0.13) * 2.0) * 0.25 + sin(y * 0.17 + x * 0.05) * 0.25
			img.set_pixel(x, y, base * (1.0 + n * grain))
	var bump := img.duplicate() # relieve a partir del mismo grano: el revoco se nota rugoso con luz rasante
	bump.bump_map_to_normal_map(grain * 30.0)
	bump.generate_mipmaps()
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(bump)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 0.9
	_mats[key] = m
	return m


## Tejas árabes: filas de tejas curvas con sombra entre ellas.
func _tiles() -> StandardMaterial3D:
	if _mats.has("tejas"):
		return _mats["tejas"]
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var col := x % 16
			var row := (y + (8 if (x / 16) % 2 == 1 else 0)) % 16
			var curve := sin(col / 16.0 * PI) # teja redondeada
			var c := Color(0.58, 0.22, 0.1) * (0.6 + 0.45 * curve) * (0.85 + 0.15 * row / 16.0)
			if row < 2:
				c = c.darkened(0.45) # sombra del solape
			img.set_pixel(x, y, c * (0.95 + 0.1 * fmod(sin(x * 12.9 + y * 78.2) * 43758.5, 1.0)))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.9 # tejas de unos 18 cm
	m.roughness = 0.8
	_mats["tejas"] = m
	return m


func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


func _mesh_box(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var m := MeshInstance3D.new()
	m.mesh = b
	m.material_override = mat
	m.position = pos
	add_child(m)
	return m


func _solid(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)


func _box(pos: Vector3, size: Vector3, color: Color, solid: bool, parent: Node = self, wood := false) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	var mat := Tex.tinted(Tex.wood_neutral(), color) if wood else StandardMaterial3D.new()
	if not wood:
		mat.albedo_color = color
		mat.roughness = 0.85
	b.material = mat
	m.mesh = b
	if solid:
		var body := StaticBody3D.new()
		body.position = pos
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		body.add_child(m)
		parent.add_child(body)
	else:
		m.position = pos
		parent.add_child(m)


var porch_light: OmniLight3D


func _process(_delta: float) -> void:
	for i in tubes.size():
		tubes[i].refresh(GameState.colony_at(i))
	shelf2.visible = GameState.has_item("estante_extra")
	for f in Furniture.ITEMS: # los muebles aparecen cuando llega el pedido
		if GameState.has_item(f.id) and not furniture.has(f.id):
			furniture[f.id] = decor.furniture(f)
	lamp.visible = GameState.lamp_on
	if GameState.has_item("mesa_cruces") and lab == null: # llega en las cajas de la entrada
		decor.boxes.queue_free()
		lab = decor.lab()
	if lab:
		_lab_light()
		if trophy == null and "formica_prismatica" in GameState.hybrids_bred:
			trophy = decor.trophy(lab)
	porch_light.visible = GameState.hour < 7.0 or GameState.hour > 19.5 # el farol de la puerta, de noche


## Estado y aviso del HUD cuando estás dentro (lo llama el jardín).
func update_hud(delta: float, menu_open: bool) -> void:
	if observing():
		_update_observation(delta)
		return
	var status := "Casa · estante %s%s · flexo %s" % [temp_text(),
		(" · manta %s" % ("puesta" if GameState.manta_on else "quitada")) if GameState.has_item("manta") else "",
		"encendido" if GameState.lamp_on else "apagado"]
	var prompt := ""
	var s := aimed_slot()
	if aiming_lab() and not menu_open:
		prompt = "Mesa de cruces · %s   [E] Abrir" % _lab_state()
	elif s >= 0 and not menu_open:
		var c := GameState.colony_at(s)
		var lupa := inspecting()
		if c.is_empty():
			var f := Furniture.of_slot(s)
			prompt = "%sHueco %d libre   [E] Montar un tubo" % [(f.name + " · ") if not f.is_empty() else "", s + 1]
		elif c.queen == "":
			prompt = "%s   [E] Meter una reina" % Colony.summary(c)
		else:
			prompt = "%s   [E] Cuidar   [V] Observar" % Colony.summary(c, lupa)
			if lupa and not c.covered:
				GameState.disturb(s, delta) # mirar de cerca las molesta
				status += "\n" + Colony.health(c) + (" · HR %d %%" % Colony.humidity(c) if GameState.has_item("termohigro") else "")
	Hud.set_status(status)
	Hud.set_prompt(prompt)


## Teclas de la casa (las llama el jardín si estás dentro). Devuelve si la ha usado.
func handle_key(key: Key) -> bool:
	match key:
		KEY_L: GameState.lamp_on = not GameState.lamp_on
		KEY_M:
			if GameState.has_item("manta"):
				GameState.manta_on = not GameState.manta_on
				show_toast("Manta térmica " + ("puesta" if GameState.manta_on else "quitada"))
		KEY_E:
			var s := aimed_slot()
			if aiming_lab():
				show_lab()
			elif s >= 0:
				open_slot(s)
			else:
				show_toast("Acércate al escritorio y apunta con la mirilla a un hueco del estante", "aviso")
		KEY_V:
			var s := aimed_slot()
			if s >= 0 and GameState.colony_at(s).get("queen", "") != "":
				observe(s)
			else:
				show_toast("Apunta a un tubo u hormiguero con reina para observarlo", "aviso")
		_: return false
	return true


# ---------------------------------------------------------------- vista de observación [V]

## Encuadre de cada tipo: [punto a mirar (en el hueco), giro, inclinación, distancia].
static func observe_frame(c: Dictionary, arena := false) -> Array:
	if arena and has_arena(c): # de cerca sobre la zona de forrajeo: bichos, bebedero y cazadoras
		return [Vector3(0, -0.008, 0), 0.0, 0.85, 0.16]
	var nest_mid := Vector3(0, TubeView.DESK, TubeView.NEST_Z / 2.0) # hormiguero y zona de forrajeo a la vez
	if c.home == "tubo":
		if c.moving != "": # mudanza: tubo y hormiguero
			return [nest_mid, 0.0, 0.9, 0.32]
		return [Vector3.ZERO, 0.0, 0.3, 0.2] # de lado, a lo largo del tubo
	match c.home:
		"colgante": # de frente al panel, con la zona de forrajeo abajo
			return [Vector3(0, TubeView.HANG_Y0 + TubeView.HANG_SIZE.y * 0.3, TubeView.HANG_Z / 2.0), 0.0, 0.3, 0.5]
		"puentes": # desde arriba, los dos módulos y los puentes
			return [nest_mid, 0.0, 1.3, 0.48]
	return [nest_mid, 0.0, 1.3, 0.42] # yeso y acrílico: casi desde arriba


## Solo los hormigueros ya mudados tienen zona de forrajeo (donde estaba el tubo).
static func has_arena(c: Dictionary) -> bool:
	return c.home != "tubo" and c.moving == ""


func observing() -> bool:
	return obs_slot >= 0


func observe(s: int) -> void:
	var f := observe_frame(GameState.colony_at(s))
	obs_slot = s
	_on_arena = false
	_orbit = Vector3(f[1], f[2], f[3])
	_place_obs_cam()
	obs_cam.make_current()
	Hud.crosshair.visible = false # la mirilla taparía el centro de la vista
	Hud.set_prompt("")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func stop_observing() -> void:
	obs_slot = -1
	player.cam.make_current()
	Hud.crosshair.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Ratón: arrastrar gira alrededor, rueda acerca y aleja. V o Esc salen.
func observe_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_V, KEY_ESCAPE]:
		stop_observing()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE \
			and has_arena(GameState.colony_at(obs_slot)):
		_on_arena = not _on_arena
		var f := observe_frame(GameState.colony_at(obs_slot), _on_arena)
		_orbit = Vector3(f[1], f[2], f[3])
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_orbit.x = clampf(_orbit.x - event.relative.x * 0.006, -1.3, 1.3)
		_orbit.y = clampf(_orbit.y + event.relative.y * 0.006, 0.05, 1.5)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_orbit.z = maxf(0.06, _orbit.z / 1.12)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_orbit.z = minf(0.7, _orbit.z * 1.12)
	else:
		return
	_place_obs_cam()


func _place_obs_cam() -> void:
	var t: Node3D = tubes[obs_slot]
	var target: Vector3 = t.to_global(observe_frame(GameState.colony_at(obs_slot), _on_arena)[0])
	var off := Basis.from_euler(Vector3(-_orbit.y, _orbit.x, 0)) * Vector3(0, 0, _orbit.z) # la cara de delante mira a +z
	obs_cam.global_position = target + t.global_basis * off
	obs_cam.look_at(target, Vector3.UP)


func _update_observation(delta: float) -> void:
	var c := GameState.colony_at(obs_slot)
	if c.is_empty() or c.queen == "":
		stop_observing()
		return
	GameState.disturb(obs_slot, delta) # como con la lupa: mirar de cerca las molesta (salvo con cartón)
	Hud.set_status("Observando · arrastra para girar · rueda para acercar%s · V o Esc para salir\n" % (
		(" · Espacio: " + ("ver el nido" if _on_arena else "ver la zona de forrajeo")) if has_arena(c) else "")
		+ Colony.summary(c, true) + "\n" + Colony.health(c) + ("\n" + Colony.bugs_text(c) if Colony.bugs_text(c) != "" else ""))


## Con lupa (zoom) se ve todo el detalle del tubo, pero las estresa.
func inspecting() -> bool:
	return player.cam.fov <= 30.0


## Sin termohigrómetro solo te haces una idea.
func temp_text() -> String:
	var t := GameState.house_temp()
	if GameState.has_item("termohigro"):
		return "a %.1f °C" % t
	return "templado" if t >= 22.0 else ("fresco" if t >= 17.0 else "frío")


## Hueco del estante al que apuntas, o -1.
func aimed_slot() -> int:
	var eye: Vector3 = player.cam.global_position
	var fwd: Vector3 = player.eye_forward()
	var best := -1
	var best_a := AIM_ANGLE
	for i in GameState.slot_list():
		var points: Array = [tubes[i].global_position]
		var c := GameState.colony_at(i)
		if not c.is_empty() and (c.home != "tubo" or c.moving != ""): # el hormiguero está detrás del tubo
			points.append(tubes[i].to_global(Vector3(0, TubeView.DESK, TubeView.NEST_Z)))
		for p in points:
			var to: Vector3 = p - eye
			if to.length() <= REACH and fwd.angle_to(to) < best_a:
				best = i
				best_a = fwd.angle_to(to)
	return best


## ¿Apuntas a la mesa de cruces? (gana a los huecos: está aparte, junto a la puerta)
func aiming_lab() -> bool:
	if lab == null or player == null:
		return false
	var to: Vector3 = lab.to_global(Vector3(0, 0.95, 0)) - player.cam.global_position
	return to.length() <= REACH + 0.5 and player.eye_forward().angle_to(to) < 0.3


func _lab_state() -> String:
	var g := GameState
	if g.cross.is_empty():
		return "libre"
	if g.cross.get("ready", false):
		return "¡reina híbrida lista!"
	var d := g.cross_days_left()
	return "cruzando (%s)" % ("termina mañana" if d <= 1 else "faltan %d días" % d)


## Piloto e interior de la incubadora: apagado libre, ámbar cruzando, verde con la reina lista.
func _lab_light() -> void:
	var g := GameState
	var col := Color(0.2, 0.2, 0.2)
	var energy := 0.0
	if g.cross.get("ready", false):
		col = Color(0.3, 1.0, 0.45)
		energy = 0.8
	elif not g.cross.is_empty():
		col = Color(1.0, 0.6, 0.15)
		energy = 0.6 + 0.2 * sin(Time.get_ticks_msec() / 400.0) # late
	var glow: StandardMaterial3D = lab.get_meta("glow")
	glow.emission = col
	glow.emission_energy_multiplier = 2.0 if energy > 0.0 else 0.0
	var light: OmniLight3D = lab.get_meta("light")
	light.light_color = col
	light.light_energy = energy


## Menú de la mesa: meter la reina híbrida, ver el cruce en marcha o elegir uno nuevo.
func show_lab() -> void:
	var g := GameState
	var rows := [["Mesa de cruces · puntos de cría: %d" % g.breed_points, null]]
	if g.cross.get("ready", false):
		var h := HYBRIDS.of(g.cross.id)
		rows.append(["Ha nacido una reina de %s, ya fecundada. ¿En qué tubo vacío la metes?" % h.name, null])
		var empty := g.empty_tubes()
		for slot in empty:
			rows.append(["Meterla en el tubo vacío del hueco %d" % (slot + 1), func():
				var err := g.place_hybrid(slot)
				show_toast(err if err != "" else "Reina de %s dentro. Pondrá huevos en un par de días." % h.name)
				close_panel()])
		if empty.is_empty():
			rows.append(["No tienes ningún tubo vacío: monta uno en el estante y vuelve. La reina espera en la incubadora.", null])
	elif not g.cross.is_empty():
		var h := HYBRIDS.of(g.cross.id)
		rows.append(["Cruzando %s × %s → %s. %s. Probabilidad de que salga bien: %d %%." % [g.any_species_name(h.parents[0]),
			g.any_species_name(h.parents[1]), h.name, _lab_state().capitalize(), int(HYBRIDS.CHANCE[int(h.stars) - 1] * 100)], null])
	else:
		rows.append(["Elige un cruce. Cada padre necesita una colonia con %d obreras o más (la mesa se lleva %d de cada una)." % [
			HYBRIDS.PARENT_WORKERS, HYBRIDS.SAMPLE], null])
		var hidden := 0
		for h in HYBRIDS.HYBRIDS:
			if not g.recipe_known(h):
				hidden += 1
				continue
			var label := "%s × %s → %s\n%d puntos · %s · sale bien el %d %% · tarda %d días" % [g.any_species_name(h.parents[0]),
				g.any_species_name(h.parents[1]), h.name, h.cost, HYBRIDS.stars(h.stars), int(HYBRIDS.CHANCE[int(h.stars) - 1] * 100), HYBRIDS.days(h)]
			var problem := g.cross_problem(h)
			if problem != "":
				rows.append([label + "\n" + problem, null])
			else:
				rows.append(["Cruzar " + label, func():
					var err := g.start_cross(h.id)
					show_toast(err if err != "" else "Cruce en marcha. Vuelve en %d días." % HYBRIDS.days(h))
					show_lab()])
		if hidden > 0:
			rows.append(["Hay %d cruces que aún no conoces: captura más especies (mira el árbol con [K])." % hidden, null])
	rows.append(["Cerrar", close_panel])
	_open_panel(rows)


## Abre el menú que toca según lo que haya en el hueco.
func open_slot(s: int) -> void:
	var c := GameState.colony_at(s)
	if c.is_empty():
		show_setup(s, false)
	elif c.queen == "":
		show_queens(s)
	else:
		show_colony(s)


func show_setup(s: int, rehouse: bool) -> void:
	var g := GameState
	var rows := []
	rows.append(["Mudar la colonia a un tubo nuevo" if rehouse else "Montar un tubo de ensayo · hueco %d" % (s + 1), null])
	rows.append(["Tienes: %s" % _materials_text(), null])
	rows.append(["Tubo:", null])
	for t in TUBES:
		rows.append([_choice(t[1] + (" (tienes %d)" % int(g.inventory.get(t[0], 0))), _setup.tube == t[0]),
			func(): _setup.tube = t[0]; show_setup(s, rehouse)])
	rows.append(["Agua (lo ideal: media):", null])
	for w in ["poca", "media", "mucha"]:
		rows.append([_choice(w.capitalize(), _setup.water == w), func(): _setup.water = w; show_setup(s, rehouse)])
	rows.append(["Algodón (lo ideal: apretado):", null])
	for ct in ["flojo", "apretado"]:
		rows.append([_choice(ct.capitalize(), _setup.cotton == ct), func(): _setup.cotton = ct; show_setup(s, rehouse)])
	rows.append(["Mudar" if rehouse else "Montar", func():
		var err: String = g.rehouse(s, _setup.tube, _setup.water, _setup.cotton) if rehouse \
			else g.setup_tube(s, _setup.tube, _setup.water, _setup.cotton)
		g.check_missions()
		show_toast(err if err != "" else ("Colonia mudada a un tubo limpio" if rehouse else "Tubo montado. Ahora mete una reina."))
		if err == "":
			close_panel()])
	rows.append(["Cancelar", close_panel])
	_open_panel(rows)


func show_queens(s: int) -> void:
	var g := GameState
	var rows := [["¿Qué reina metes en el tubo %d?" % (s + 1), null]]
	var any := false
	for i in g.captured.size():
		var cap: Dictionary = g.captured[i]
		if cap.caste in ["reina", "reina_alada"]:
			any = true
			rows.append(["%s · %s" % [g.species(cap.species).name, Encyclopedia.caste_name(cap.caste)], func():
				var err := g.insert_queen(s, i)
				g.check_missions()
				show_toast(err if err != "" else "Reina dentro. Déjala tranquila: pondrá huevos en un par de días.")
				close_panel()])
	if not any:
		rows.append(["No llevas ninguna reina en los botes. Búscalas en el jardín.", null])
	rows.append(["Cancelar", close_panel])
	_open_panel(rows)


func show_colony(s: int) -> void:
	var g := GameState
	var c := g.colony_at(s)
	var sp := Colony.species(c.species)
	var rows := [[Colony.summary(c, true), null]]
	if c.queen == "viva":
		rows.append([Colony.health(c), null])
		rows.append(["Edad de la colonia: %d días · cría a %d%% de velocidad" % [int(c.age_h / 24.0),
			int(Colony.dev_rate(g.slot_temp(s)) * 100)], null])
		var foods := [["miel", "Dar miel (azúcar)"], ["grillos", "Dar un grillo (proteína)"]]
		if Colony.eats_seeds(c):
			foods.append(["semillas", "Dar semillas (proteína)"])
		for f in foods:
			rows.append(["%s · te quedan %d" % [f[1], int(g.inventory.get(f[0], 0))], func():
				var err := g.feed(s, f[0])
				show_toast(err if err != "" else "Les has dado de comer")
				show_colony(s)])
		if c.home != "tubo" and c.moving == "": # zona de forrajeo: bichos vivos y bebedero
			for k in Bugs.BUGS:
				var n := int(g.inventory.get(k, 0))
				if n > 0:
					rows.append(["Soltar %s en la zona de forrajeo (tienes %d)" % [Bugs.BUGS[k].a, n], func():
						var err := g.release_bug(s, k)
						show_toast(err if err != "" else "Suelto en la zona de forrajeo. Pulsa [V] para ver cómo lo cazan.")
						show_colony(s)])
			if c.dish >= 0.0:
				rows.append(["Rellenar el bebedero (le queda agua para %d días)" % int(ceil(c.dish)), func():
					g.fill_dish(s)
					show_toast("Bebedero lleno")
					show_colony(s)])
			elif g.has_item("bebedero"):
				rows.append(["Poner el bebedero en la zona de forrajeo (el hormiguero se secará más despacio)", func():
					var err := g.fill_dish(s)
					show_toast(err if err != "" else "Bebedero puesto")
					show_colony(s)])
		if c.leftover >= 0.0 or c.bugs.any(func(b): return b.dead):
			rows.append(["Retirar los restos de comida (las molesta un poco)" if c.home == "tubo"
				else "Limpiar la zona de forrajeo", func():
				g.clean_leftovers(s)
				show_colony(s)])
		var what := "el tubo" if c.home == "tubo" else "el hormiguero"
		rows.append(["Quitar el cartón" if c.covered else "Tapar %s con cartón (sin luz se estresan menos)" % what, func():
			g.toggle_cover(s)
			show_colony(s)])
		if c.moving != "":
			rows.append(["Mudanza al %s: %d %%. Van más rápido con el flexo apagado y el hormiguero húmedo." % [
				Colony.NEST_NAMES[c.moving], int(c.move_p * 100)], null])
		if c.moving != "" or c.home != "tubo":
			rows.append([Colony.WATER_ACTIONS[c.moving if c.moving != "" else c.home], func():
				var err := g.water_nest(s)
				show_toast(err if err != "" else "Hormiguero húmedo otra vez")
				show_colony(s)])
		if c.alates > 0:
			rows.append(["Soltar los %d alados en el jardín (vuelo nupcial)" % c.alates, func():
				g.release_alates(s)
				g.check_missions()
				show_toast("¡Han volado! Mañana caerán reinas de %s en el jardín." % sp.name)
				show_colony(s)])
		if sp.hibernate or c.hibernating:
			rows.append(["Sacar del cuarto frío" if c.hibernating else "Llevar al cuarto frío a hibernar (8 °C, oct–mar)", func():
				var err := g.toggle_hibernation(s)
				show_toast(err if err != "" else ("A hibernar. No comen ni crecen hasta que vuelvan." if c.hibernating
					else "De vuelta al estante"))
				show_colony(s)])
		if c.home == "tubo" and c.moving == "":
			for nest in g.NESTS:
				var n := int(g.inventory.get(g.NESTS[nest], 0))
				if n > 0:
					rows.append(["Conectar a un %s (tienes %d)" % [Colony.NEST_NAMES[nest], n], func():
						var err := g.connect_nest(s, nest)
						show_toast(err if err != "" else "Conectado. Se irán mudando solas en unos días.")
						show_colony(s)])
			rows.append(["Mudar a un tubo nuevo (quita moho y ácaros)", func(): show_setup(s, true)])
	else:
		rows.append(["Vaciar el tubo", func(): g.clear_slot(s); close_panel()])
	rows.append(["Cerrar", close_panel])
	_open_panel(rows)


func _choice(text: String, selected: bool) -> String:
	return ("● " if selected else "○ ") + text


func _materials_text() -> String:
	var g := GameState
	return "tubo 16 mm ×%d · tubo 20 mm ×%d · algodón ×%d · agua %s" % [int(g.inventory.get("tubo_16", 0)),
		int(g.inventory.get("tubo_20", 0)), int(g.inventory.get("algodon", 0)), "sí" if g.has_item("agua") else "no"]


## Panel centrado: cada fila es [texto, acción]; sin acción es un texto, con acción un botón.
func _open_panel(rows: Array) -> void:
	for ch in panel.get_children():
		ch.queue_free()
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(520, 0)
	panel.add_child(box)
	for r in rows:
		if r[1] == null:
			var l := Label.new()
			l.text = r[0]
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(520, 0) # sin ancho fijo, una etiqueta con ajuste de línea mide una letra de ancho
			box.add_child(l)
		else:
			var b := Button.new()
			b.text = r[0]
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.pressed.connect(r[1])
			box.add_child(b)
	panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var vp := get_viewport().get_visible_rect().size
	panel.reset_size()
	panel.position = (vp - panel.get_combined_minimum_size()) / 2.0


func close_panel() -> void:
	panel.visible = false


func show_toast(msg: String, kind := "info") -> void:
	Hud.toast(msg, kind)
