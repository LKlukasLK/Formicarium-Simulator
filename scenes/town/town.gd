extends Node3D
## El pueblo, al sur del jardín (mercado de colonias, fase 1): se sale por la cancela del seto sur.
## Una calle de este a oeste, la calle Mayor hacia el sur y la plaza con su fuente, la iglesia,
## la Hormitienda, el bar y casas canarias. Por las calles pasean los vecinos.
## Todo en coordenadas del mundo (el jardín va de x 0-40, z 0-30).

const Tex := preload("res://scripts/tex.gd")
const Villager := preload("res://scenes/town/villager.gd")

const GATE_X := 22.0 # cancela del seto sur del jardín (hueco de 1.6 m)
const BOUNDS := Rect2(-12, 30.8, 64, 65) # todo el pueblo
# Zonas por las que se anda (x, z, ancho, fondo) y su nombre, para el estado del HUD.
const AREAS := [
	["Calle del Jardín", Rect2(-12, 30.0, 64, 8.0)], # desde la cancela
	["Calle Mayor", Rect2(16, 38, 8, 22)],
	["Plaza", Rect2(8, 60, 24, 20)],
]
const FOUNTAIN := Vector3(20, 0, 70)
# Edificios: [x, z, ancho, fondo, alto, color de la cal, lado de la fachada (normal), tejado, letrero]
const BUILDINGS := [
	[-16, 30.8, 4, 7.2, 6.5, Color(0.92, 0.8, 0.55), Vector3.RIGHT, "tejas", ""], # cierran los dos extremos de la calle
	[52, 30.8, 4, 7.2, 6.0, Color(0.95, 0.93, 0.88), Vector3.LEFT, "tejas", ""],
	[-12, 38, 9, 8, 5.5, Color(0.95, 0.93, 0.88), Vector3.FORWARD, "azotea", ""],
	[-3, 38, 10, 8, 6.5, Color(0.93, 0.78, 0.45), Vector3.FORWARD, "tejas", ""],
	[7, 38, 9, 8, 5.0, Color(0.95, 0.93, 0.88), Vector3.FORWARD, "azotea", ""],
	[24, 38, 9, 8, 6.0, Color(0.7, 0.82, 0.92), Vector3.FORWARD, "tejas", ""],
	[33, 38, 10, 8, 5.5, Color(0.95, 0.93, 0.88), Vector3.FORWARD, "azotea", ""],
	[43, 38, 9, 8, 6.5, Color(0.92, 0.7, 0.62), Vector3.FORWARD, "tejas", ""],
	[8, 46, 8, 14, 6.0, Color(0.95, 0.93, 0.88), Vector3.RIGHT, "tejas", ""],
	[24, 46, 8, 14, 5.5, Color(0.9, 0.85, 0.6), Vector3.LEFT, "azotea", ""],
	[-2, 60, 10, 10, 5.5, Color(0.95, 0.93, 0.88), Vector3.RIGHT, "tejas", "HORMITIENDA"],
	[-2, 70, 10, 10, 6.0, Color(0.85, 0.55, 0.3), Vector3.RIGHT, "azotea", "BAR LA HORMIGA"],
	[32, 60, 10, 10, 7.0, Color(0.95, 0.93, 0.88), Vector3.LEFT, "tejas", "AYUNTAMIENTO"],
	[32, 70, 10, 10, 5.5, Color(0.7, 0.85, 0.75), Vector3.LEFT, "azotea", ""],
	[8, 80, 4, 12, 6.0, Color(0.95, 0.93, 0.88), Vector3.FORWARD, "azotea", ""],
	[28, 80, 4, 12, 6.0, Color(0.95, 0.93, 0.88), Vector3.FORWARD, "azotea", ""],
]
const CHURCH := Rect2(12, 80, 16, 12)
const MARKET := Vector3(14, 0, 78.9) # puesto de colonias de Rosa, delante de la iglesia (mira a la plaza)
const BOARD := Vector3(17.2, 0, 79.6) # tablón de encargos, al lado del puesto
# Vecinos: nombre, papel, ropa, y su ruta (se repite en bucle). La altura y = 0.
const VILLAGERS := [
	{"name": "Doña Carmen", "role": "vecina de toda la vida", "skin": Color(0.88, 0.7, 0.58), "shirt": Color(0.35, 0.2, 0.35),
		"pants": Color(0.2, 0.18, 0.22), "hair": Color(0.85, 0.85, 0.85), "skirt": true, "height": 0.93,
		"route": [Vector3(-8, 0, 33), Vector3(48, 0, 33), Vector3(48, 0, 36), Vector3(-8, 0, 36)]},
	{"name": "Paco", "role": "cartero", "skin": Color(0.8, 0.6, 0.45), "shirt": Color(0.85, 0.7, 0.2),
		"pants": Color(0.2, 0.25, 0.4), "hair": Color(0.15, 0.1, 0.08),
		"route": [Vector3(20, 0, 36), Vector3(20, 0, 58), Vector3(12, 0, 63), Vector3(12, 0, 77), Vector3(28, 0, 77),
			Vector3(28, 0, 63), Vector3(20, 0, 58)]},
	{"name": "Lucía", "role": "bióloga, estudia insectos", "skin": Color(0.9, 0.75, 0.62), "shirt": Color(0.3, 0.55, 0.35),
		"pants": Color(0.45, 0.38, 0.3), "hair": Color(0.4, 0.22, 0.1), "hat": true,
		"route": [Vector3(14, 0, 70), Vector3(17, 0, 65), Vector3(23, 0, 65), Vector3(26, 0, 70), Vector3(23, 0, 75), Vector3(17, 0, 75)]},
	{"name": "Don Ramón", "role": "criador de hormigas", "skin": Color(0.78, 0.6, 0.48), "shirt": Color(0.9, 0.9, 0.88),
		"pants": Color(0.3, 0.3, 0.32), "hair": Color(0.7, 0.7, 0.7), "hat": true, "height": 0.97,
		"route": [Vector3(29.5, 0, 63.5), Vector3(29.5, 0, 76.5), Vector3(28.5, 0, 76.5), Vector3(28.5, 0, 63.5)]},
	{"name": "Marta", "role": "dueña del bar", "skin": Color(0.72, 0.52, 0.4), "shirt": Color(0.75, 0.2, 0.2),
		"pants": Color(0.15, 0.15, 0.18), "hair": Color(0.08, 0.06, 0.05), "skirt": true,
		"route": [Vector3(9.5, 0, 75), Vector3(9.5, 0, 65), Vector3(11, 0, 65), Vector3(11, 0, 75)]},
	{"name": "Tomás", "role": "dependiente de la Hormitienda", "skin": Color(0.85, 0.66, 0.52), "shirt": Color(0.25, 0.4, 0.6),
		"pants": Color(0.35, 0.3, 0.25), "hair": Color(0.3, 0.2, 0.1),
		"route": [Vector3(10, 0, 62), Vector3(18, 0, 62), Vector3(18, 0, 50), Vector3(18, 0, 62)]},
	{"name": "Rosa", "role": "puesto de colonias", "market": true, "skin": Color(0.86, 0.66, 0.52),
		"shirt": Color(0.9, 0.85, 0.7), "pants": Color(0.35, 0.25, 0.3), "hair": Color(0.25, 0.15, 0.08), "skirt": true,
		"route": [MARKET + Vector3(0, 0, 0.75)]}, # detrás del mostrador, sin moverse
	{"name": "Aurelio", "role": "jubilado, lleva 40 años con hormigas", "skin": Color(0.82, 0.64, 0.5), "shirt": Color(0.55, 0.45, 0.3),
		"pants": Color(0.25, 0.22, 0.2), "hair": Color(0.9, 0.9, 0.9), "height": 0.95,
		"route": [Vector3(40, 0, 35), Vector3(28, 0, 35), Vector3(22, 0, 34), Vector3(28, 0, 35)]},
]

var villagers: Array = []
var board := Node3D.new() # punto al que apuntar para ver el tablón
var lamps: Array = [] # luces de las farolas (se encienden de noche)
var _rng := RandomNumberGenerator.new()


## decor: el decorado del jardín, para reutilizar sus árboles, bancos y macetas.
func build(decor) -> void:
	_rng.seed = 77
	_ground()
	for b in BUILDINGS:
		_building(Rect2(b[0], b[1], b[2], b[3]), b[4], b[5], b[6], b[7], b[8])
	_church()
	_fountain()
	_stall(MARKET, "COLONIAS", true)
	_stall(Vector3(26, 0, 78.9), "FRUTAS", false)
	_board(BOARD)
	_walls()
	for p in [Vector3(9.5, 0, 61.5), Vector3(30.5, 0, 61.5), Vector3(9.5, 0, 78.5), Vector3(30.5, 0, 78.5)]:
		decor._tree(p)
	for p in [Vector3(20, 0, 64.2), Vector3(20, 0, 76.2)]:
		decor._bench(p)
	for p in [Vector3(16.5, 0.01, 37.2), Vector3(23.5, 0.01, 37.2), Vector3(-1.5, 0.01, 59.4), Vector3(31.5, 0.01, 59.4)]:
		decor._patio_pot(p, [Color(0.85, 0.1, 0.15), Color(0.95, 0.4, 0.6)][_rng.randi() % 2])
	for p in [Vector3(-6, 0, 37.4), Vector3(8, 0, 37.4), Vector3(32, 0, 37.4), Vector3(46, 0, 37.4),
			Vector3(16.4, 0, 48), Vector3(23.6, 0, 48), Vector3(8.4, 0, 70), Vector3(31.6, 0, 70)]:
		_lamp(p)
	for v in VILLAGERS:
		var data: Dictionary = v.duplicate()
		data.route = PackedVector3Array(v.route)
		var npc := Villager.new().setup(data)
		add_child(npc)
		villagers.append(npc)
		if data.route.size() == 1: # los que no pasean miran a la plaza
			npc.face(FOUNTAIN)


func _process(_delta: float) -> void:
	var night := GameState.hour < 7.5 or GameState.hour > 19.8
	for l in lamps:
		l.visible = night


## Nombre de la calle o la plaza donde estás, o "" si no estás en el pueblo.
func area_at(p: Vector3) -> String:
	for a in AREAS:
		if a[1].has_point(Vector2(p.x, p.z)):
			return a[0]
	return ""


# ---------------------------------------------------------------- piezas

func _ground() -> void:
	_solid(Vector3(BOUNDS.get_center().x, -0.5, BOUNDS.get_center().y), Vector3(BOUNDS.size.x, 1, BOUNDS.size.y))
	var g := PlaneMesh.new()
	g.size = BOUNDS.size
	_mesh(g, Tex.cobbles(), Vector3(BOUNDS.get_center().x, 0.004, BOUNDS.get_center().y))
	var plaza := PlaneMesh.new() # la plaza, de baldosas de piedra grandes
	plaza.size = Vector2(24, 20)
	var pm: StandardMaterial3D = Tex.paving().duplicate()
	pm.uv1_scale = Vector3(24, 20, 1) / 1.2
	_mesh(plaza, pm, Vector3(20, 0.008, 70))
	for z in [31.0, 37.6]: # bordillos de la calle
		_box(Vector3(20, 0.06, z), Vector3(64, 0.12, 0.15), Tex.stone())


## Casa canaria: paredes encaladas, zócalo de piedra, puerta y ventanas de madera en la fachada,
## algún balcón, y tejado de tejas o azotea con pretil.
func _building(r: Rect2, h: float, wall: Color, face: Vector3, roof: String, sign: String) -> void:
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var size := Vector3(r.size.x, h, r.size.y)
	_solid(c + Vector3(0, h / 2.0, 0), size)
	_box(c + Vector3(0, h / 2.0, 0), size, Tex.tinted(Tex.whitewash(), wall, 1.0))
	_box(c + Vector3(0, 0.3, 0), size + Vector3(0.06, -h + 0.6, 0.06), Tex.stone()) # zócalo
	var along := Vector3(absf(face.z), 0, absf(face.x)) # a lo largo de la fachada
	var width: float = r.size.x if face.z != 0.0 else r.size.y
	var front := c + face * ((r.size.y if face.z != 0.0 else r.size.x) / 2.0 + 0.02)
	var yaw := atan2(face.x, face.z)
	var wood := Tex.tinted(Tex.wood_neutral(), [Color(0.25, 0.4, 0.2), Color(0.4, 0.25, 0.12), Color(0.2, 0.35, 0.5)][_rng.randi() % 3])
	var floors := int(h / 3.0)
	var slots := maxi(2, int(width / 3.0))
	var door_k := slots / 2
	for k in slots:
		var off := (k - (slots - 1) / 2.0) * (width / slots)
		for f in floors:
			var p := front + along * off + Vector3(0, 1.0 + f * 3.0, 0)
			if f == 0 and k == door_k: # puerta con marco de piedra
				_panel(front + along * off + Vector3(0, 1.1, 0), yaw, Vector2(1.2, 2.2), wood, 0.06)
				_panel(front + along * off + Vector3(0, 1.15, 0), yaw, Vector2(1.45, 2.4), Tex.stone(), 0.03)
				continue
			_panel(p + Vector3(0, 0.4, 0), yaw, Vector2(1.0, 1.3), _glass(), 0.03) # cristal
			for side in [-1, 1]: # contraventanas abiertas
				_panel(p + Vector3(0, 0.4, 0) + along * side * 0.78, yaw, Vector2(0.5, 1.3), wood, 0.05)
			_panel(p + Vector3(0, -0.3, 0), yaw, Vector2(1.2, 0.08), Tex.stone(), 0.12) # alféizar
			if f == 1 and k % 2 == 0: # balcón canario de madera
				_panel(p + Vector3(0, -0.25, 0), yaw, Vector2(1.6, 0.08), wood, 0.9)
				for b in 9:
					_panel(p + Vector3(0, 0.15, 0) + face * 0.88 + along * (b - 4) * 0.19, yaw, Vector2(0.04, 0.8), wood, 0.04)
				_panel(p + Vector3(0, 0.57, 0) + face * 0.88, yaw, Vector2(1.6, 0.06), wood, 0.06)
	if roof == "tejas":
		var long_x := r.size.x >= r.size.y # cumbrera a lo largo del lado más largo
		var span: float = r.size.y if long_x else r.size.x
		var rise := span / 2.0 * tan(0.5)
		for sgn in [-1.0, 1.0]:
			var m := _box(c + Vector3(0, h + rise / 2.0, 0) + (Vector3(0, 0, sgn * span / 4.0) if long_x else Vector3(sgn * span / 4.0, 0, 0)),
				Vector3(r.size.x + 0.4, 0.1, span / 2.0 / cos(0.5) + 0.3) if long_x else Vector3(span / 2.0 / cos(0.5) + 0.3, 0.1, r.size.y + 0.4), Tex.roof_tiles())
			if long_x:
				m.rotation.x = sgn * 0.5
			else:
				m.rotation.z = -sgn * 0.5
		var gable := PrismMesh.new()
		gable.size = Vector3(span, rise, r.size.x if long_x else r.size.y)
		var gm := _mesh(gable, Tex.tinted(Tex.whitewash(), wall, 1.0), c + Vector3(0, h + rise / 2.0, 0))
		gm.rotation.y = PI / 2.0 if long_x else 0.0
	else: # azotea con pretil y un depósito de agua
		for sgn in [-1.0, 1.0]:
			_box(c + Vector3(0, h + 0.3, sgn * r.size.y / 2.0), Vector3(r.size.x, 0.6, 0.2), Tex.tinted(Tex.whitewash(), wall, 1.0))
			_box(c + Vector3(sgn * r.size.x / 2.0, h + 0.3, 0), Vector3(0.2, 0.6, r.size.y), Tex.tinted(Tex.whitewash(), wall, 1.0))
		var tank := CylinderMesh.new()
		tank.top_radius = 0.6
		tank.bottom_radius = 0.6
		tank.height = 1.2
		_mesh(tank, _plain(Color(0.2, 0.2, 0.22)), c + Vector3(r.size.x * 0.25, h + 0.6, r.size.y * 0.2))
	if sign != "":
		var l := Label3D.new()
		l.text = sign
		l.font_size = 96
		l.pixel_size = 0.006
		l.modulate = Color(0.3, 0.18, 0.08)
		l.outline_size = 0
		l.position = front + Vector3(0, 2.75, 0) + face * 0.06
		l.rotation.y = yaw
		add_child(l)
		_panel(front + Vector3(0, 2.75, 0), yaw, Vector2(sign.length() * 0.42 + 0.6, 0.8), Tex.tinted(Tex.wood_neutral(), Color(0.85, 0.75, 0.55)), 0.04)


func _church() -> void:
	var r := CHURCH
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var white := Tex.tinted(Tex.whitewash(), Color(0.97, 0.96, 0.92), 1.0)
	_solid(c + Vector3(0, 4.5, 0), Vector3(r.size.x, 9, r.size.y))
	_box(c + Vector3(0, 4.5, 0), Vector3(r.size.x, 9, r.size.y), white)
	_box(c + Vector3(0, 0.4, 0), Vector3(r.size.x + 0.06, 0.8, r.size.y + 0.06), Tex.stone())
	var front := Vector3(c.x, 0, r.position.y - 0.02) # la fachada mira a la plaza (-z)
	_panel(front + Vector3(0, 2.0, 0), PI, Vector2(2.2, 4.0), Tex.tinted(Tex.wood_neutral(), Color(0.35, 0.2, 0.1)), 0.08)
	_panel(front + Vector3(0, 2.1, 0), PI, Vector2(3.0, 4.4), Tex.stone(), 0.04)
	var rose := CylinderMesh.new() # rosetón
	rose.top_radius = 1.0
	rose.bottom_radius = 1.0
	rose.height = 0.1
	var rm := _mesh(rose, _glass(), front + Vector3(0, 6.3, -0.03))
	rm.rotation.x = PI / 2.0
	var tower := Vector3(r.end.x - 2.0, 0, r.position.y + 2.0) # campanario
	_solid(tower + Vector3(0, 7.5, 0), Vector3(4, 15, 4))
	_box(tower + Vector3(0, 7.5, 0), Vector3(4, 15, 4), white)
	for side in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]: # huecos de las campanas
		_panel(tower + Vector3(0, 12.5, 0) + side * 2.02, atan2(side.x, side.z), Vector2(1.4, 2.2), _plain(Color(0.08, 0.07, 0.06)), 0.02)
	var cap := PrismMesh.new()
	cap.size = Vector3(4.4, 2.5, 4.4)
	_mesh(cap, Tex.roof_tiles(), tower + Vector3(0, 16.25, 0))
	var bell := CylinderMesh.new()
	bell.top_radius = 0.3
	bell.bottom_radius = 0.6
	bell.height = 0.9
	_mesh(bell, Tex.galvanized(Color(0.55, 0.45, 0.2)), tower + Vector3(0, 12.6, 0))


## Fuente de piedra en el centro de la plaza, con agua que cae.
func _fountain() -> void:
	var p := FOUNTAIN
	_solid(p + Vector3(0, 0.35, 0), Vector3(4.6, 0.7, 4.6))
	_mesh(Tex.lathe(PackedVector2Array([Vector2(0, 0), Vector2(2.4, 0), Vector2(2.4, 0.6), Vector2(2.55, 0.7),
		Vector2(2.2, 0.72), Vector2(2.15, 0.35), Vector2(0, 0.35)]), 40), Tex.stone(), p)
	var water := CylinderMesh.new()
	water.top_radius = 2.15
	water.bottom_radius = 2.15
	water.height = 0.02
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.3, 0.5, 0.6, 0.75)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.05
	wm.metallic_specular = 1.0
	_mesh(water, wm, p + Vector3(0, 0.6, 0))
	_mesh(Tex.lathe(PackedVector2Array([Vector2(0.35, 0), Vector2(0.25, 0.4), Vector2(0.2, 1.5), Vector2(0.9, 1.6),
		Vector2(0.95, 1.75), Vector2(0.2, 1.8), Vector2(0.12, 2.2), Vector2(0, 2.3)]), 24), Tex.stone(), p + Vector3(0, 0.35, 0))
	var jet := CPUParticles3D.new() # chorros que caen de la taza
	var drop := SphereMesh.new()
	drop.radius = 0.025
	drop.height = 0.05
	drop.material = wm
	jet.mesh = drop
	jet.amount = 120
	jet.lifetime = 0.8
	jet.position = p + Vector3(0, 2.1, 0)
	jet.direction = Vector3.UP
	jet.spread = 60.0
	jet.initial_velocity_min = 0.6
	jet.initial_velocity_max = 1.0
	jet.gravity = Vector3(0, -6, 0)
	add_child(jet)


## Muros bajos de piedra que cierran el pueblo por donde no hay casas.
func _walls() -> void:
	var wall := Tex.stone()
	for seg in [[Vector3(-12, 0, 30.8), Vector3(-0.8, 0, 30.8)], [Vector3(40.8, 0, 30.8), Vector3(52, 0, 30.8)]]:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var size := Vector3(maxf(absf(b.x - a.x), 0.4), 1.2, maxf(absf(b.z - a.z), 0.4))
		_solid((a + b) / 2.0 + Vector3(0, 0.6, 0), size)
		_box((a + b) / 2.0 + Vector3(0, 0.6, 0), size, wall)
	# cancela abierta entre el jardín y el pueblo, con sus pilares y un letrero
	for x in [GATE_X - 0.9, GATE_X + 0.9]:
		_solid(Vector3(x, 0.8, 30.4), Vector3(0.4, 1.6, 0.5))
		_box(Vector3(x, 0.8, 30.4), Vector3(0.4, 1.6, 0.5), Tex.stone())
		_box(Vector3(x, 1.65, 30.4), Vector3(0.5, 0.1, 0.6), Tex.stone())
	_solid(Vector3(GATE_X, -0.5, 30.4), Vector3(2.0, 1.0, 1.4)) # suelo bajo la cancela (entre el jardín y la calle)
	var strip := PlaneMesh.new()
	strip.size = Vector2(1.6, 0.9)
	_mesh(strip, Tex.cobbles(), Vector3(GATE_X, 0.005, 30.4))
	var leaf := _box(Vector3(GATE_X - 0.7, 0.6, 30.95), Vector3(0.05, 1.0, 0.75), Tex.tinted(Tex.wood_neutral(), Color(0.3, 0.45, 0.25)))
	leaf.rotation.y = 0.15
	var l := Label3D.new()
	l.text = "Jardín  ·  Pueblo"
	l.font_size = 64
	l.pixel_size = 0.004
	l.modulate = Color(0.95, 0.9, 0.75)
	l.outline_size = 10
	l.position = Vector3(GATE_X, 1.95, 30.4)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(l)


## Puesto de mercado: mostrador de madera, toldo de rayas, letrero y género encima.
## colonies: hormigueros y tubos a la venta; si no, cajas de fruta.
func _stall(p: Vector3, sign: String, colonies: bool) -> void:
	var wood := Tex.tinted(Tex.wood_neutral(), Color(0.5, 0.33, 0.18))
	_solid(p + Vector3(0, 0.45, 0), Vector3(2.4, 0.9, 0.8))
	_box(p + Vector3(0, 0.45, 0), Vector3(2.4, 0.9, 0.8), wood)
	_box(p + Vector3(0, 0.92, 0), Vector3(2.5, 0.05, 0.9), Tex.tinted(Tex.wood_neutral(), Color(0.65, 0.45, 0.25)))
	for x in [-1.15, 1.15]:
		for z in [-0.4, 0.6]:
			_box(p + Vector3(x, 1.2, z), Vector3(0.07, 2.4, 0.07), wood)
	var stripes := Tex.make("toldo", 64, func(u, _v): # rayas rojas y blancas
		var red := int(u * 8.0) % 2 == 0
		return [Color(0.8, 0.15, 0.12) if red else Color(0.95, 0.93, 0.88), 0.5], 0.5, 1.0)
	stripes.uv1_triplanar = true # rayas de 34 cm, siguiendo el toldo
	stripes.uv1_scale = Vector3.ONE * 0.37
	stripes.cull_mode = BaseMaterial3D.CULL_DISABLED # se ve por arriba y por debajo
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2.7, 1.5)
	var awning := _mesh(sheet, stripes, p + Vector3(0, 2.45, 0.05))
	awning.rotation.x = -0.35 # cae hacia delante (hacia la plaza, -z)
	for k in 9: # flecos del toldo
		_box(p + Vector3(-1.2 + k * 0.3, 2.28, -0.68), Vector3(0.28, 0.14, 0.02), stripes)
	var l := Label3D.new()
	l.text = sign
	l.font_size = 72
	l.pixel_size = 0.005
	l.modulate = Color(0.3, 0.15, 0.05)
	l.outline_size = 0
	l.position = p + Vector3(0, 0.6, -0.43)
	l.rotation.y = PI # el letrero mira a la plaza
	add_child(l)
	_panel(p + Vector3(0, 0.6, -0.4), PI, Vector2(2.0, 0.4), Tex.tinted(Tex.wood_neutral(), Color(0.9, 0.82, 0.6)), 0.02)
	if colonies: # hormigueros de muestra y una gradilla con tubos
		for k in 3:
			_box(p + Vector3(-0.8 + k * 0.45, 0.99, -0.1), Vector3(0.32, 0.08, 0.24), Tex.tinted(Tex.plaster(), Color(0.95, 0.93, 0.88), 1.0))
			_box(p + Vector3(-0.8 + k * 0.45, 1.04, -0.1), Vector3(0.3, 0.01, 0.22), _glass())
		_box(p + Vector3(0.75, 0.98, -0.05), Vector3(0.5, 0.06, 0.12), wood)
		for k in 6:
			var tube := CylinderMesh.new()
			tube.top_radius = 0.012
			tube.bottom_radius = 0.012
			tube.height = 0.16
			_mesh(tube, _glass(), p + Vector3(0.55 + k * 0.08, 1.06, -0.05)) # tubos de pie en la gradilla
	else: # cajas de fruta
		for k in 3:
			var c := p + Vector3(-0.8 + k * 0.8, 1.02, -0.05)
			_box(c, Vector3(0.6, 0.15, 0.4), wood)
			var fruit: Color = [Color(1.0, 0.55, 0.1), Color(0.85, 0.1, 0.1), Color(0.95, 0.85, 0.2)][k]
			for j in 12:
				var f := SphereMesh.new()
				f.radius = 0.045
				f.height = 0.09
				_mesh(f, _plain(fruit), c + Vector3(-0.22 + (j % 6) * 0.088, 0.1, -0.08 + (j / 6) * 0.15))


## Tablón de corcho con tejadillo y notas clavadas: los encargos de los criadores.
func _board(p: Vector3) -> void:
	var wood := Tex.tinted(Tex.wood_neutral(), Color(0.4, 0.26, 0.14))
	for x in [-0.8, 0.8]:
		_box(p + Vector3(x, 1.1, 0), Vector3(0.1, 2.2, 0.1), wood)
	_solid(p + Vector3(0, 1.1, 0), Vector3(1.8, 2.2, 0.2))
	_box(p + Vector3(0, 1.45, 0), Vector3(1.6, 1.1, 0.06), Tex.cork())
	_box(p + Vector3(0, 2.25, 0.05), Vector3(1.9, 0.06, 0.45), Tex.roof_tiles()) # tejadillo
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.96, 0.94, 0.86)
	paper.roughness = 1.0
	for k in 6: # notas clavadas
		var n := _box(p + Vector3(-0.55 + (k % 3) * 0.55 + _rng.randf_range(-0.08, 0.08), 1.7 - (k / 3) * 0.5, -0.04),
			Vector3(0.32, 0.38, 0.005), paper)
		n.rotation.z = _rng.randf_range(-0.12, 0.12)
		_box(n.position + Vector3(0, 0.15, -0.006), Vector3(0.03, 0.03, 0.01), _plain(Color(0.8, 0.1, 0.1))) # chincheta
	var l := Label3D.new()
	l.text = "ENCARGOS"
	l.font_size = 64
	l.pixel_size = 0.004
	l.modulate = Color(0.3, 0.15, 0.05)
	l.outline_size = 0
	l.position = p + Vector3(0, 2.08, -0.05)
	l.rotation.y = PI
	add_child(l)
	board.position = p + Vector3(0, 1.45, -0.05)
	add_child(board)


func _lamp(p: Vector3) -> void:
	var iron := Tex.iron()
	_box(p + Vector3(0, 1.6, 0), Vector3(0.1, 3.2, 0.1), iron)
	_box(p + Vector3(0, 0.15, 0), Vector3(0.3, 0.3, 0.3), iron)
	_box(p + Vector3(0, 3.35, 0), Vector3(0.35, 0.4, 0.35), _glass(true))
	_box(p + Vector3(0, 3.6, 0), Vector3(0.45, 0.08, 0.45), iron)
	var light := OmniLight3D.new()
	light.position = p + Vector3(0, 3.2, 0)
	light.light_color = Color(1.0, 0.78, 0.45)
	light.light_energy = 1.6
	light.omni_range = 9.0
	add_child(light)
	lamps.append(light)


# ---------------------------------------------------------------- ayudas

## Tabla plana pegada a una fachada: centro, giro de la fachada, (ancho, alto) y grosor.
func _panel(p: Vector3, yaw: float, size: Vector2, mat: Material, depth: float) -> void:
	var m := _box(p, Vector3(size.x, size.y, depth), mat)
	m.rotation.y = yaw
	m.position += Vector3(sin(yaw), 0, cos(yaw)) * depth / 2.0


var _glass_mat: StandardMaterial3D
var _lamp_mat: StandardMaterial3D


func _glass(lit := false) -> StandardMaterial3D:
	if lit:
		if _lamp_mat == null:
			_lamp_mat = StandardMaterial3D.new()
			_lamp_mat.albedo_color = Color(1.0, 0.9, 0.65)
			_lamp_mat.emission_enabled = true
			_lamp_mat.emission = Color(1.0, 0.75, 0.4)
			_lamp_mat.emission_energy_multiplier = 0.6
		return _lamp_mat
	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
		_glass_mat.albedo_color = Color(0.25, 0.32, 0.38)
		_glass_mat.roughness = 0.05
		_glass_mat.metallic = 0.4
	return _glass_mat


func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


func _mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	add_child(m)
	return m


func _box(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, mat, pos)


func _solid(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)
