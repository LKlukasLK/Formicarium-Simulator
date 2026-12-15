extends Node3D
## Dibuja un hueco del estante a partir de su colonia: tubo de ensayo, mudanza (tubo conectado a un
## hormiguero) o hormiguero con su zona de forrajeo. El origen es el centro del tubo; el tubo va a lo
## largo del eje X (agua a la izquierda) y el hormiguero queda detrás, tumbado sobre la mesa.

const Ant := preload("res://scenes/ant/ant.gd")
const Tex := preload("res://scripts/tex.gd")
const Colony := preload("res://scripts/colony.gd")
const Bug := preload("res://scenes/ant/bug.gd")
const Bugs := preload("res://data/bugs.gd")
const L := 0.15 # largo del tubo (m)
const WATER_LEN := {"poca": 0.03, "media": 0.045, "mucha": 0.08}
const PLUG := 0.015
const DESK := -0.035 # altura de la mesa respecto al centro del tubo
const NEST_Z := -0.17 # el hormiguero va detrás del tubo
const NEST_SIZE := Vector3(0.16, 0.015, 0.12)
const NEST_TOP := DESK + 0.015
const CARVE := 0.006 # profundidad de las cámaras excavadas
const NEST_FLOOR := NEST_TOP - CARVE * 0.92 + 0.0004 # suelo de las cámaras: por aquí andan
const GAL := 0.0035 # radio de las galerías
# galerías entre cámaras (índices) y la salida hacia la zona de forrajeo
const LINKS := [[0, 1], [1, 2], [3, 0]]
const NEST_EXIT := Vector2(0.05, 0.052) # (x, z) respecto al centro del hormiguero
const TOWER := Vector2(-0.066, 0.046) # torre de agua del acrílico / tapón de hidratación del yeso
# cámaras del hormiguero: [x, z, ancho, fondo] respecto a su centro
const CHAMBERS := [[-0.045, -0.028, 0.045, 0.032], [0.02, -0.03, 0.05, 0.034],
	[0.045, 0.025, 0.04, 0.03], [-0.035, 0.027, 0.055, 0.03]]
const MAX_SHOWN := 30 # obreras dibujadas como mucho (el resto se cuenta, no se dibuja)
# Hormiguero colgante (parte 3): panel vertical colgado de un soporte detrás del tubo. Las cámaras son
# [x, altura del suelo desde abajo del panel, ancho, alto]; las hormigas andan por el suelo de cada cámara.
const HANG_Z := -0.2
const HANG_Y0 := DESK + 0.04 # parte de abajo del panel
const HANG_SIZE := Vector3(0.16, 0.22, 0.012)
const HANG_FRONT := HANG_Z + 0.003 # plano por el que andan: a media profundidad de las cámaras excavadas
const HANG_CH := [[-0.035, 0.02, 0.07, 0.03], [0.035, 0.065, 0.06, 0.028], [-0.03, 0.11, 0.06, 0.028],
	[0.03, 0.16, 0.06, 0.03]]
const HANG_EXIT := Vector3(0.072, HANG_Y0 + 0.008, HANG_FRONT) # salida hacia la zona de forrajeo
# Hormiguero con puentes (parte 3): dos módulos tumbados unidos por un puente, y otro puente hasta la arena.
const MOD_SIZE := Vector3(0.075, 0.015, 0.1)
const MODS := [Vector3(-0.05, 0, NEST_Z), Vector3(0.055, 0, NEST_Z - 0.01)] # centros (x, -, z)
const MOD_CH := [[0.0, -0.025, 0.05, 0.03], [0.0, 0.022, 0.045, 0.03]] # cámaras respecto al centro del módulo
const ARENA_TOP := Vector3(0.05, 0.014, -0.035) # borde de la pared de atrás de la arena

var _sig := ""
var _rng := RandomNumberGenerator.new()
# Rastro de feromonas de la zona de forrajeo: rejilla de celdas de 2 mm que dejan las que vuelven con comida
# y que se evapora sola. Sigue ahí aunque se vuelva a dibujar el hueco.
const ARENA := Rect2(-0.068, -0.033, 0.136, 0.066) # x/z de la arena por dentro del cristal
const ARENA_DOOR := Vector3(0.05, -0.0077, -0.03) # por aquí entra el tubito del nido
const CELL := 0.002
const PHER_LIFE := 60.0 # segundos: en ese tiempo un rastro sin repasar baja a un tercio
var _pher := PackedFloat32Array()
var _foods := [] # [posición, color]: comida que hay en la arena para las que buscan
var _trail: MultiMesh
var _trail_t := 0.0


## Vuelve a dibujar solo si algo visible ha cambiado.
func refresh(c: Dictionary) -> void:
	var sig := "" if c.is_empty() else str([c.tube, c.water, int(c.water_left / 3.0), snappedf(c.mold, 0.1), c.queen,
		Colony.count(c, "huevo"), Colony.count(c, "larva"), Colony.count(c, "pupa"), mini(c.workers, MAX_SHOWN),
		c.covered, c.mites, c.leftover >= 0.0, c.leftover > 2.0, c.workers > 0 and c.sugar < 0.3,
		c.home, c.moving, int(c.move_p * 5.0), mini(c.majors, 10), int(minf(c.waste, 12.0) / 3.0), c.hibernating,
		mini(c.alates, 8), c.bugs.map(func(b): return [b.k, b.dead, ceili(b.food * 4.0), b.rot > Bugs.ROT_DAYS]), c.dish > 0.0, c.dish >= 0.0])
	if sig == _sig:
		return
	_sig = sig
	_foods = []
	for ch in get_children():
		ch.queue_free()
	if c.is_empty():
		return
	_rng.seed = int(c.slot) * 7 + 1
	var sp := Colony.species(c.species) if c.queen != "" else {}
	var shown := mini(c.workers, MAX_SHOWN)
	if c.home == "tubo":
		var in_nest := int(shown * c.move_p) if c.moving != "" else 0
		_build_tube(c, sp, shown - in_nest, c.move_p < 0.5)
		if c.moving != "":
			_build_nest(c, c.moving, sp, in_nest, false, c.move_p >= 0.5)
			_cyl_z(0.003, NEST_Z + NEST_SIZE.z / 2.0, -0.012, Vector3(L / 2.0 - 0.01, DESK + 0.01, 0)) # tubito de conexión
	else:
		_build_nest(c, c.home, sp, shown, true, true)
		_build_arena(c, sp)
	for i in mini(c.alates, 8): # alados esperando su vuelo: reinas y machos con alas
		var spot := Vector3(CHAMBERS[1][0], NEST_FLOOR, NEST_Z + CHAMBERS[1][1]) if c.home != "tubo" else Vector3(0.02, -0.008 + 0.0004, 0)
		var al := Ant.new().setup(sp, "reina_alada" if i % 2 == 0 else "macho", spot, 0.02 if c.home != "tubo" else 0.03)
		al.scale_factor = 1.0
		al.bounds_z = INF if c.home != "tubo" else 0.003
		add_child(al)
	if c.hibernating: # en el cuarto frío: escarcha y todas quietas
		_box(Vector3(0, 0, -0.08), Vector3(0.19, 0.08, 0.3), Color(0.75, 0.88, 1.0, 0.35), true)
		for ch in get_children():
			if ch is Ant:
				ch.set_process(false)


func _build_tube(c: Dictionary, sp: Dictionary, workers: int, with_brood: bool) -> void:
	var r := 0.008 if c.tube == "tubo_16" else 0.01 # radio interior
	var x0 := -L / 2.0
	var glass := Color(0.85, 0.92, 0.95, 0.18)
	_cyl(r + 0.0008, L - r, x0 + r + (L - r) / 2.0, glass, true) # vidrio
	var bottom := SphereMesh.new() # fondo redondeado del tubo
	bottom.radius = r + 0.0008
	bottom.height = (r + 0.0008) * 2.0
	bottom.is_hemisphere = true
	bottom.material = _mat(glass, true)
	var bm := MeshInstance3D.new()
	bm.mesh = bottom
	bm.rotation.z = PI / 2.0 # la cúpula mira hacia -X
	bm.position.x = x0 + r
	add_child(bm)
	var lip := TorusMesh.new() # borde engrosado de la boca
	lip.inner_radius = r + 0.0004
	lip.outer_radius = r + 0.0018
	lip.material = _mat(Color(0.85, 0.92, 0.95, 0.35), true)
	var lm := MeshInstance3D.new()
	lm.mesh = lip
	lm.rotation.z = PI / 2.0
	lm.position.x = x0 + L
	add_child(lm)
	var wl: float = WATER_LEN[c.water]
	var now_wl: float = wl * clampf(c.water_left / c.water_total, 0.0, 1.0)
	if now_wl > 0.001:
		_cyl(r * 0.95, now_wl, x0 + now_wl / 2.0, Color(0.55, 0.75, 0.95, 0.4), true) # agua
	var cotton := Color(0.95, 0.95, 0.92).lerp(Color(0.4, 0.5, 0.3), c.mold) # el moho lo pone verdoso
	_cyl(r * 0.97, PLUG, x0 + wl + PLUG / 2.0, cotton, false, Tex.cotton()) # algodón del agua
	if c.moving == "":
		_cyl(r * 0.97, 0.012, x0 + L - 0.006, Color(0.95, 0.95, 0.92), false, Tex.cotton()) # algodón de la entrada
	var a0 := x0 + wl + PLUG
	var b0 := x0 + L - 0.012
	if c.covered:
		_cyl(r + 0.002, b0 - a0, (a0 + b0) / 2.0, Color.WHITE, false, Tex.cardboard()) # funda de cartón
	if c.queen == "":
		return
	var floor_y := -r + 0.0004
	var fy := -r + 0.0015
	if c.workers > 0 and c.sugar < 0.3: # gota de miel junto a la entrada
		_blob(0.0015, Vector3(1.5, 0.6, 1.2), Vector3(b0 - 0.006, fy - 0.0008, 0), Color(0.85, 0.55, 0.1))
	if c.leftover >= 0.0: # trocito de grillo; se oscurece al pudrirse
		_blob(0.002, Vector3(1.8, 0.8, 1), Vector3(b0 - 0.014, fy - 0.0005, r * 0.3),
			Color(0.2, 0.15, 0.08) if c.leftover > 2.0 else Color(0.5, 0.35, 0.15))
	if c.mites:
		for i in 40:
			_blob(0.00025, Vector3.ONE, Vector3(_rng.randf_range(a0, b0), -r + 0.0004, _rng.randf_range(-r, r) * 0.5), Color.WHITE)
	var nest := Vector3(a0 + 0.012, floor_y, 0) # la reina y la cría, junto al algodón húmedo
	_queen(c, sp, nest, 0.012, r * 0.3, -r + 0.004)
	if with_brood:
		_brood(c, sp, nest, Vector2(0.007, r * 0.4))
	# tareas en el tubo: niñeras junto a la cría, forrajeras hasta la comida de la entrada, basureras
	var food: bool = c.workers > 0 and not c.hibernating and (c.sugar < 0.3 or c.leftover >= 0.0)
	var route := PackedVector3Array([nest + Vector3(0.01, 0, 0), Vector3(b0 - 0.008, floor_y, 0)])
	var tasks := _tasks(c, workers, food)
	if c.waste > 0.0: # montoncito de basura junto al algodón de la entrada
		for i in mini(int(c.waste), 10):
			_blob(0.0009, Vector3(1.3, 0.7, 1), Vector3(b0 - 0.002 - _rng.randf() * 0.004, floor_y + 0.0004, _rng.randf_range(-r, r) * 0.4), Color(0.25, 0.18, 0.1))
	for i in workers:
		var caste := _caste(c, sp, i, workers)
		match tasks[i]:
			"cria": _worker(sp, nest, 0.006, r * 0.3, caste)
			"forrajear", "basura": _worker(sp, nest, 0.0, r * 0.3, caste, route, Color(0.85, 0.55, 0.1) if tasks[i] == "forrajear" else Color(0.25, 0.18, 0.1))
			_: _worker(sp, Vector3((a0 + b0) / 2.0, floor_y, 0), (b0 - a0) / 2.0, r * 0.4, caste)


## Hormiguero tumbado detrás del tubo, con cámaras excavadas y cristal encima.
func _build_nest(c: Dictionary, kind: String, sp: Dictionary, workers: int, with_queen: bool, with_brood: bool) -> void:
	if kind == "colgante":
		_build_hanging(c, sp, workers, with_queen, with_brood)
		return
	if kind == "puentes":
		_build_bridges(c, sp, workers, with_queen, with_brood)
		return
	var water: float = c.water_left / c.water_total if c.home == kind else c.nest_water / c.nest_water_total
	var acr := kind == "acrilico"
	# yeso: blanco que se oscurece con la humedad · acrílico: relleno de arena compactada (tipo ytong)
	var body := Color(0.95, 0.94, 0.91).lerp(Color(0.74, 0.74, 0.72), clampf(water, 0.0, 1.0)) if not acr \
		else Color(0.86, 0.78, 0.62).lerp(Color(0.7, 0.6, 0.46), clampf(water, 0.0, 1.0))
	var shapes := CHAMBERS.map(func(ch): return [Vector2(ch[0], ch[1]), Vector2(ch[2], ch[3]) / 2.0])
	var links := LINKS.map(func(l): return [Vector2(CHAMBERS[l[0]][0], CHAMBERS[l[0]][1]), Vector2(CHAMBERS[l[1]][0], CHAMBERS[l[1]][1])])
	links.append([Vector2(CHAMBERS[2][0], CHAMBERS[2][1]), NEST_EXIT])
	_carved(Transform3D(Basis(), Vector3(0, NEST_TOP, NEST_Z)), Vector2(NEST_SIZE.x, NEST_SIZE.z), NEST_SIZE.y, shapes, links, body,
		Color(0.55, 0.42, 0.3) if not acr else Color(0.6, 0.48, 0.34), Tex.plaster() if not acr else Tex.sand())
	_lid(Vector3(0, NEST_TOP, NEST_Z), Vector2(NEST_SIZE.x, NEST_SIZE.z), acr and c.home == "acrilico", c.covered and c.home == kind)
	_port(Vector3(NEST_EXIT.x, NEST_TOP - CARVE / 2.0, NEST_Z + NEST_SIZE.z / 2.0))
	var tw := Vector3(TOWER.x, NEST_TOP, NEST_Z + TOWER.y)
	if acr: # torre de agua: tubo de metacrilato con agua y algodón abajo
		_cyl_y(0.007, 0.03, tw + Vector3(0, 0.015, 0), Color(0.85, 0.92, 0.95, 0.25), true)
		_cyl_y(0.0062, 0.026 * clampf(water, 0.05, 1.0), tw + Vector3(0, 0.013 * clampf(water, 0.05, 1.0), 0), Color(0.55, 0.75, 0.95, 0.5), true)
		_cyl_y(0.0075, 0.003, tw + Vector3(0, 0.0315, 0), Color(0.15, 0.15, 0.17), false) # tapón
	else: # tapón de goma del agujero de hidratación
		_cyl_y(0.005, 0.003, tw + Vector3(0, 0.0015, 0), Color(0.18, 0.18, 0.2), false)
	if c.queen == "" or sp.is_empty():
		return
	var y := NEST_FLOOR
	var main: Array = CHAMBERS[0]
	var home := Vector3(main[0], y, NEST_Z + main[1])
	if with_queen:
		_queen(c, sp, home, minf(main[2], main[3]) / 2.0, INF, y + 0.004)
	if with_brood:
		_brood(c, sp, home, Vector2(main[2] * 0.35, main[3] * 0.35))
	var in_home: bool = c.home == kind
	var food: bool = in_home and not c.hibernating and c.workers > 0 and (c.sugar < 0.3 or c.leftover >= 0.0)
	var tasks := _tasks(c, workers, food, in_home)
	for i in workers:
		var caste := _caste(c, sp, i, workers)
		var ch: Array = CHAMBERS[i % CHAMBERS.size()]
		match tasks[i]:
			"cria": _worker(sp, home, minf(main[2], main[3]) * 0.3, INF, caste)
			"forrajear", "explorar": _forager(sp, caste, _arena_route(ARENA_DOOR))
			"basura": _worker(sp, home, 0.0, INF, caste, _arena_route(BIN), Color(0.25, 0.18, 0.1))
			_: _worker(sp, Vector3(ch[0], y, NEST_Z + ch[1]), minf(ch[2], ch[3]) / 2.0, INF, caste)


const BIN := Vector3(-0.055, -0.0077, 0.022) # basurero: esquina de la zona de forrajeo
const DISH := Vector3(-0.045, -0.0077, -0.017) # bebedero, al otro lado de la entrada


## Reparto de tareas según lo que necesita la colonia.
func _tasks(c: Dictionary, n: int, food: bool, arena := true) -> Array:
	var t := []
	var nurses := int(n * 0.35) if not c.brood.is_empty() else 0
	var foragers := maxi(1, int(n * 0.2)) if food else (mini(2, n / 4) if arena and c.home != "tubo" else 0)
	var cleaners := (2 if c.waste > 5.0 else 1) if c.waste > 0.0 else 0
	for i in n:
		if i < nurses:
			t.append("cria")
		elif i < nurses + foragers:
			t.append("forrajear" if food else "explorar")
		elif i < nurses + foragers + cleaners:
			t.append("basura")
		else:
			t.append("descanso")
	return t


## Las últimas de la lista son las mayores o soldados, en la misma proporción que en la colonia.
func _caste(c: Dictionary, sp: Dictionary, i: int, shown: int) -> String:
	if c.majors == 0 or sp.poly.is_empty():
		return "obrera"
	var big := maxi(1, int(round(float(shown) * c.majors / maxf(1.0, c.workers))))
	return sp.poly.caste if i >= shown - big else "obrera"


func _food_spot(c: Dictionary) -> Vector3:
	return Vector3(-0.03, -0.0077, 0.01) if c.sugar < 0.3 else Vector3(0.02, -0.0077, -0.01)


## Del nido a un punto de la zona de forrajeo pasando por el tubito de conexión.
## De la cámara de la reina a la comida, siguiendo las galerías excavadas (0 → 1 → 2 → salida).
func _arena_route(to: Vector3) -> PackedVector3Array:
	var tube_y := DESK + 0.008
	var pts := PackedVector3Array()
	for i in [0, 1, 2]:
		pts.append(Vector3(CHAMBERS[i][0], NEST_FLOOR, NEST_Z + CHAMBERS[i][1]))
	return pts + PackedVector3Array([Vector3(NEST_EXIT.x, NEST_FLOOR, NEST_Z + NEST_EXIT.y),
		Vector3(0.05, tube_y, NEST_Z + 0.062), Vector3(0.05, tube_y, -0.036), ARENA_DOOR]) \
		+ (PackedVector3Array([to]) if to != ARENA_DOOR else PackedVector3Array())


## Zona de forrajeo donde estaba el tubo: arena, paredes de cristal, comida, basurero y rastro.
func _build_arena(c: Dictionary, sp: Dictionary) -> void:
	var size := Vector3(0.14, 0.022, 0.07)
	var floor_y := -0.008
	_box(Vector3(0, floor_y - 0.001, 0), Vector3(size.x, 0.002, size.z), Color.WHITE, false, Tex.sand()) # arena
	_box(Vector3(0, floor_y + size.y / 2.0, 0), size, Color(0.9, 0.95, 1.0, 0.12), true) # paredes
	if c.home == "colgante": # bajada del panel y tubito por la mesa
		_box(Vector3(HANG_EXIT.x, (HANG_EXIT.y + DESK) / 2.0, HANG_Z + 0.012), Vector3(0.006, HANG_EXIT.y - DESK, 0.006), Color(0.85, 0.92, 0.95, 0.35), true)
		_cyl_z(0.003, HANG_Z + 0.012, -size.z / 2.0, Vector3(0.05, DESK + 0.01, 0))
	elif c.home != "puentes": # el de puentes llega por su propio puente
		_cyl_z(0.003, NEST_Z + NEST_SIZE.z / 2.0, -size.z / 2.0, Vector3(0.05, DESK + 0.01, 0)) # tubito al nido
	if c.dish >= 0.0: # bebedero: tapón con agua
		_cyl_y(0.008, 0.004, DISH + Vector3(0, 0.002, 0), Color(0.9, 0.9, 0.92), false)
		if c.dish > 0.0:
			_cyl_y(0.0068, 0.0005, DISH + Vector3(0, 0.0038, 0), Color(0.55, 0.75, 0.95, 0.6), true)
	var bugs := []
	for i in c.bugs.size(): # bichos sueltos: andan por la arena; los cazados, patas arriba
		var b: Dictionary = c.bugs[i]
		var bug := Bug.new().setup(b.k, Rect2(-0.062, -0.028, 0.124, 0.056), floor_y, b.dead, int(c.slot) * 31 + i)
		if b.dead: # mengua según se lo comen; podrido, se queda oscuro
			bug.scale = Vector3.ONE * (0.5 + 0.5 * b.food / Bugs.BUGS[b.k].food)
			bug.rotten = b.rot > Bugs.ROT_DAYS
		add_child(bug)
		bugs.append(bug)
	if c.queen != "viva":
		return
	if c.workers > 0 and not c.hibernating:
		var free := mini(c.workers, MAX_SHOWN)
		for bug in bugs: # cazadoras: hasta 3 por bicho, salen por la entrada de la arena
			for k in mini(3, free):
				var w := Ant.new().setup(sp, _caste(c, sp, k, 3), Vector3(0.05, -0.0077, -0.03), 0.004)
				w.scale_factor = 1.0
				w.position += Vector3(_rng.randf_range(-0.01, 0.01), 0, _rng.randf_range(0.0, 0.01))
				w.prey = bug
				add_child(w)
			free -= 3
		if c.dish > 0.0: # un par bebiendo
			for k in mini(2, c.workers):
				_worker(sp, DISH + Vector3(0, 0.0003, 0), 0.009, INF)
	if c.workers > 0 and c.sugar < 0.3:
		_blob(0.003, Vector3(1.4, 0.5, 1.2), Vector3(-0.03, floor_y + 0.001, 0.01), Color(0.85, 0.55, 0.1))
		_foods.append([Vector3(-0.03, ARENA_DOOR.y, 0.01), Color(0.85, 0.55, 0.1)])
	if c.leftover >= 0.0:
		var rot: Color = Color(0.2, 0.15, 0.08) if c.leftover > 2.0 else Color(0.5, 0.35, 0.15)
		_blob(0.004, Vector3(1.8, 0.8, 1), Vector3(0.02, floor_y + 0.002, -0.01), rot)
		_foods.append([Vector3(0.02, ARENA_DOOR.y, -0.01), rot])
	for i in bugs.size(): # los cazados también, mientras quede algo que comer: se llevan trocitos
		var bug: Node3D = bugs[i]
		if c.bugs[i].dead and c.bugs[i].food > 0.0:
			_foods.append([Vector3(bug.position.x, ARENA_DOOR.y, bug.position.z), Color(0.35, 0.25, 0.15)])
	for i in mini(int(c.waste), 14): # basurero
		_blob(0.0015, Vector3(1.3, 0.7, 1), BIN + Vector3(_rng.randf_range(-0.006, 0.006), 0.0008, _rng.randf_range(-0.006, 0.006)),
			Color(0.25, 0.18, 0.1))
	_build_trail(floor_y)


## Hormiguero colgante: soporte metálico, trasera de corcho, relleno con cámaras y cristal delante.
func _build_hanging(c: Dictionary, sp: Dictionary, workers: int, with_queen: bool, with_brood: bool) -> void:
	var metal := Color(0.25, 0.25, 0.27)
	var top := HANG_Y0 + HANG_SIZE.y
	_box(Vector3(0, DESK + 0.003, HANG_Z), Vector3(0.21, 0.006, 0.07), metal, false) # base
	for x in [-0.1, 0.1]:
		_box(Vector3(x, (DESK + top + 0.03) / 2.0, HANG_Z - 0.01), Vector3(0.006, top + 0.03 - DESK, 0.006), metal, false)
	_box(Vector3(0, top + 0.03, HANG_Z - 0.01), Vector3(0.206, 0.006, 0.006), metal, false) # travesaño
	for x in [-0.06, 0.06]: # cadenitas
		_box(Vector3(x, top + 0.015, HANG_Z - 0.005), Vector3(0.002, 0.03, 0.002), Color(0.7, 0.7, 0.72), false)
	var mid := Vector3(0, HANG_Y0 + HANG_SIZE.y / 2.0, HANG_Z)
	var water: float = c.water_left / c.water_total if c.home == "colgante" else c.nest_water / c.nest_water_total
	_box(mid - Vector3(0, 0, 0.008), Vector3(HANG_SIZE.x + 0.01, HANG_SIZE.y + 0.01, 0.004), Color.WHITE, false, Tex.cork()) # corcho
	# relleno de yeso con las cámaras excavadas hacia dentro (la cara de delante mira a +z)
	var face := Vector3(0, mid.y, HANG_Z + HANG_SIZE.z / 2.0)
	var to_v := func(y: float) -> float: return face.y - y # en la losa, v crece hacia abajo
	var shapes := HANG_CH.map(func(ch): return [Vector2(ch[0], to_v.call(HANG_Y0 + ch[1] + ch[3] / 2.0)), Vector2(ch[2], ch[3]) / 2.0])
	var links := []
	for k in range(1, HANG_CH.size()): # galerías en diagonal, a ras del suelo de cada cámara
		links.append([Vector2(HANG_CH[k - 1][0], to_v.call(HANG_Y0 + HANG_CH[k - 1][1] + GAL)), Vector2(HANG_CH[k][0], to_v.call(HANG_Y0 + HANG_CH[k][1] + GAL))])
	links.append([Vector2(HANG_CH[0][0], to_v.call(HANG_Y0 + HANG_CH[0][1] + GAL)), Vector2(HANG_EXIT.x, to_v.call(HANG_EXIT.y))])
	_carved(Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), face), Vector2(HANG_SIZE.x, HANG_SIZE.y), HANG_SIZE.z,
		shapes, links, Color(0.95, 0.92, 0.86).lerp(Color(0.72, 0.66, 0.58), clampf(water, 0.0, 1.0)), Color(0.55, 0.42, 0.3), Tex.plaster())
	_box(Vector3(-0.065, HANG_Y0 + 0.2, face.z + 0.0002), Vector3(0.022, 0.022, 0.0004), Color(0.95, 0.8, 0.3), false) # esponja
	for sx in [-1, 1]: # marco de aluminio alrededor del cristal
		_box(Vector3(sx * (HANG_SIZE.x / 2.0 + 0.002), mid.y, face.z + 0.002), Vector3(0.004, HANG_SIZE.y + 0.008, 0.006), Color(0.7, 0.72, 0.75), false)
	for sy in [-1, 1]:
		_box(Vector3(0, mid.y + sy * (HANG_SIZE.y / 2.0 + 0.002), face.z + 0.002), Vector3(HANG_SIZE.x + 0.008, 0.004, 0.006), Color(0.7, 0.72, 0.75), false)
	_box(mid + Vector3(0, 0, 0.0085), Vector3(HANG_SIZE.x, HANG_SIZE.y, 0.001), Color(0.9, 0.95, 1.0, 0.12), true) # cristal
	if c.covered and c.home == "colgante":
		_box(mid + Vector3(0, 0, 0.011), Vector3(HANG_SIZE.x + 0.01, HANG_SIZE.y + 0.01, 0.002), Color.WHITE, false, Tex.cardboard())
	if c.queen == "" or sp.is_empty():
		return
	var floors := HANG_CH.map(func(ch): return Vector3(ch[0], HANG_Y0 + ch[1] + 0.0006, HANG_FRONT))
	var main: Array = HANG_CH[0]
	if with_queen:
		_queen(c, sp, floors[0], main[2] * 0.3, 0.0, floors[0].y)
	if with_brood:
		_brood(c, sp, floors[0], Vector2(main[2] * 0.35, 0.0015))
	var climb := PackedVector3Array(floors) # sube de cámara en cámara
	var out := PackedVector3Array([floors[0], HANG_EXIT, Vector3(HANG_EXIT.x, DESK + 0.008, HANG_Z + 0.012),
		Vector3(0.05, DESK + 0.008, -0.036), Vector3(0.05, -0.0077, -0.03)])
	var in_home: bool = c.home == "colgante"
	var food: bool = in_home and not c.hibernating and c.workers > 0 and (c.sugar < 0.3 or c.leftover >= 0.0)
	var tasks := _tasks(c, workers, food, in_home)
	for i in workers:
		var caste := _caste(c, sp, i, workers)
		var ch: Array = HANG_CH[i % HANG_CH.size()]
		match tasks[i]:
			"cria": _worker(sp, floors[0], main[2] * 0.3, 0.0, caste)
			"forrajear", "explorar": _forager(sp, caste, out)
			"basura": _worker(sp, floors[0], 0.0, 0.0, caste, out + PackedVector3Array([BIN]), Color(0.25, 0.18, 0.1))
			_:
				if i % 4 == 3: # unas cuantas suben y bajan por las galerías
					_worker(sp, floors[0], 0.0, 0.0, caste, climb)
				else:
					_worker(sp, floors[i % floors.size()], ch[2] * 0.4, 0.0, caste)


## Hormiguero con puentes: dos módulos de yeso con cristal, un puente entre ellos y otro hasta la arena.
func _build_bridges(c: Dictionary, sp: Dictionary, workers: int, with_queen: bool, with_brood: bool) -> void:
	var water: float = c.water_left / c.water_total if c.home == "puentes" else c.nest_water / c.nest_water_total
	var body := Color(0.94, 0.9, 0.82).lerp(Color(0.72, 0.68, 0.6), clampf(water, 0.0, 1.0))
	var floors := []
	var a: Vector3 = MODS[0]
	var b: Vector3 = MODS[1]
	var half := MOD_SIZE.x / 2.0 - 0.004 # las galerías llegan casi al canto, donde empieza el puente
	# salidas de cada módulo (x, z locales): A hacia la derecha; B por la izquierda y por delante
	var exits := [[Vector2(half, 0)], [Vector2(-half, 0), Vector2(0, MOD_SIZE.z / 2.0 - 0.004)]]
	for k in MODS.size():
		var m: Vector3 = MODS[k]
		var shapes := MOD_CH.map(func(ch): return [Vector2(ch[0], ch[1]), Vector2(ch[2], ch[3]) / 2.0])
		var links := [[Vector2(MOD_CH[0][0], MOD_CH[0][1]), Vector2(MOD_CH[1][0], MOD_CH[1][1])]]
		for e in exits[k]:
			links.append([Vector2.ZERO, e])
		_carved(Transform3D(Basis(), Vector3(m.x, NEST_TOP, m.z)), Vector2(MOD_SIZE.x, MOD_SIZE.z), MOD_SIZE.y, shapes, links,
			body, Color(0.55, 0.42, 0.3), Tex.plaster())
		_lid(Vector3(m.x, NEST_TOP, m.z), Vector2(MOD_SIZE.x, MOD_SIZE.z), false, c.covered and c.home == "puentes")
		for ch in MOD_CH:
			floors.append(Vector3(m.x + ch[0], NEST_FLOOR, m.z + ch[1]))
	var bridge1 := _arc(Vector3(a.x + MOD_SIZE.x / 2.0, NEST_TOP + 0.0006, a.z), Vector3(b.x - MOD_SIZE.x / 2.0, NEST_TOP + 0.0006, b.z), 0.02, 12)
	var bridge2 := _arc(Vector3(b.x, NEST_TOP + 0.0006, b.z + MOD_SIZE.z / 2.0), ARENA_TOP, 0.025, 24)
	for br in [bridge1, bridge2]:
		_bridge(br)
	if c.queen == "" or sp.is_empty():
		return
	var main: Array = MOD_CH[0]
	if with_queen:
		_queen(c, sp, floors[0], main[2] * 0.3, INF, floors[0].y + 0.004)
	if with_brood:
		_brood(c, sp, floors[0], Vector2(main[2] * 0.35, main[3] * 0.35))
	# de un módulo al otro por las galerías: cámara → centro → salida → puente → entrada → centro
	var cross := PackedVector3Array([floors[0], Vector3(a.x, NEST_FLOOR, a.z), Vector3(a.x + half, NEST_FLOOR, a.z)]) + bridge1 \
		+ PackedVector3Array([Vector3(b.x - half, NEST_FLOOR, b.z), Vector3(b.x, NEST_FLOOR, b.z)])
	var out := cross + PackedVector3Array([Vector3(b.x, NEST_FLOOR, b.z + MOD_SIZE.z / 2.0 - 0.004)]) + bridge2 \
		+ PackedVector3Array([Vector3(0.05, -0.0077, -0.03)])
	cross.append(floors[2])
	var in_home: bool = c.home == "puentes"
	var food: bool = in_home and not c.hibernating and c.workers > 0 and (c.sugar < 0.3 or c.leftover >= 0.0)
	var tasks := _tasks(c, workers, food, in_home)
	for i in workers:
		var caste := _caste(c, sp, i, workers)
		var ch: Array = MOD_CH[i % MOD_CH.size()]
		match tasks[i]:
			"cria": _worker(sp, floors[0], main[2] * 0.3, INF, caste)
			"forrajear", "explorar": _forager(sp, caste, out)
			"basura": _worker(sp, floors[0], 0.0, INF, caste, out + PackedVector3Array([BIN]), Color(0.25, 0.18, 0.1))
			_:
				if i % 4 == 3: # van y vienen por el puente entre módulos
					_worker(sp, floors[0], 0.0, INF, caste, cross)
				else:
					_worker(sp, floors[i % floors.size()], minf(ch[2], ch[3]) * 0.4, INF, caste)


## Puntos de un puente en arco de a a b, con la altura extra h en el centro.
func _arc(a: Vector3, b: Vector3, h: float, n: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for k in n:
		var t := k / float(n - 1)
		pts.append(a.lerp(b, t) + Vector3(0, sin(t * PI) * h, 0))
	return pts


## Tablero de madera a lo largo de los puntos, con barandillas cada pocos tramos.
func _bridge(pts: PackedVector3Array) -> void:
	for k in pts.size():
		_box(pts[k] - Vector3(0, 0.0012, 0), Vector3(0.008, 0.0016, 0.008), Color(0.6, 0.42, 0.25), false, Tex.wood_neutral())
		if k % 3 == 0:
			for side in [-0.0045, 0.0045]:
				var dir := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
				var off: Vector3 = dir.cross(Vector3.UP).normalized() * side
				_box(pts[k] + off + Vector3(0, 0.003, 0), Vector3(0.0012, 0.006, 0.0012), Color(0.45, 0.3, 0.18), false)


func _queen(c: Dictionary, sp: Dictionary, home: Vector3, radius: float, bz: float, dead_y: float) -> void:
	var q := Ant.new().setup(sp, "reina", home, radius)
	q.bounds_z = bz
	q.scale_factor = 1.0 # dentro de los nidos, a tamaño real
	add_child(q)
	if c.queen == "muerta":
		q.set_process(false)
		q.rotation.z = PI # patas arriba
		q.position.y = dead_y


## Forrajera o exploradora: sale por `route` (del nido a la puerta de la arena) y busca comida libremente.
## La mitad empiezan ya en la arena, buscando; las otras, en un punto del camino.
func _forager(sp: Dictionary, caste: String, route: PackedVector3Array) -> void:
	var w := Ant.new().setup(sp, caste, ARENA_DOOR, 0.0)
	w.scale_factor = 1.0
	w.forage(self, route, _rng.randf() < 0.5, _rng.randi() % route.size())
	add_child(w)


# ---------------------------------------------------------------- feromonas

func _cell(p: Vector3) -> int:
	var x := int((p.x - ARENA.position.x) / CELL)
	var z := int((p.z - ARENA.position.y) / CELL)
	var w := int(ARENA.size.x / CELL)
	if x < 0 or z < 0 or x >= w or z >= int(ARENA.size.y / CELL):
		return -1
	return z * w + x


## Las que vuelven con comida marcan el suelo por donde pasan.
func pher_add(p: Vector3, amount: float) -> void:
	if _pher.is_empty():
		_pher.resize(int(ARENA.size.x / CELL) * int(ARENA.size.y / CELL))
	var i := _cell(p)
	if i >= 0:
		_pher[i] = minf(_pher[i] + amount, 4.0)


func pher_at(p: Vector3) -> float:
	var i := _cell(p)
	return _pher[i] if i >= 0 and not _pher.is_empty() else 0.0


## Comida que se ve desde `p` (la más cercana a menos de `r`), o [].
func food_near(p: Vector3, r: float) -> Array:
	var best := []
	for f in _foods:
		var d := Vector2(f[0].x - p.x, f[0].z - p.z).length()
		if d < r:
			r = d
			best = f
	return best


func _build_trail(floor_y: float) -> void:
	_trail = MultiMesh.new()
	_trail.transform_format = MultiMesh.TRANSFORM_3D
	_trail.use_colors = true
	var q := BoxMesh.new()
	q.size = Vector3(CELL, 0.0002, CELL)
	_trail.mesh = q
	_trail.instance_count = int(ARENA.size.x / CELL) * int(ARENA.size.y / CELL)
	_trail.visible_instance_count = 0
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _trail
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.position.y = floor_y + 0.0003
	add_child(mmi)


## Cada cuarto de segundo: el rastro se evapora y se dibuja (más intenso, más morado).
func _process(delta: float) -> void:
	_trail_t += delta
	if _pher.is_empty() or _trail_t < 0.25:
		return
	var fade := exp(-_trail_t / PHER_LIFE)
	_trail_t = 0.0
	var w := int(ARENA.size.x / CELL)
	var n := 0
	var draw := _trail != null and is_instance_valid(_trail)
	for i in _pher.size():
		_pher[i] *= fade
		if draw and _pher[i] > 0.05:
			var pos := Vector3(ARENA.position.x + (i % w + 0.5) * CELL, 0, ARENA.position.y + (i / w + 0.5) * CELL)
			_trail.set_instance_transform(n, Transform3D(Basis(), pos))
			_trail.set_instance_color(n, Color(0.55, 0.2, 0.85, clampf(_pher[i] * 0.5, 0.3, 0.85)))
			n += 1
	if draw:
		_trail.visible_instance_count = n


func _worker(sp: Dictionary, home: Vector3, radius: float, bz: float, caste := "obrera",
		route := PackedVector3Array(), carry := Color.TRANSPARENT) -> void:
	var w := Ant.new().setup(sp, caste, home, radius)
	w.bounds_z = bz
	w.scale_factor = 1.0
	w.position += Vector3(_rng.randf_range(-radius, radius), 0, _rng.randf_range(-radius, radius) * 0.5)
	if not route.is_empty():
		w.follow(route, carry, _rng.randi() % route.size()) # cada una empieza en un punto distinto del camino
	add_child(w)


func _brood(c: Dictionary, sp: Dictionary, around: Vector3, spread: Vector2) -> void:
	var looks := {
		"huevo": [0.0007, Vector3(1.4, 1, 1), Color(0.97, 0.96, 0.9)],
		"larva": [0.0014, Vector3(1.5, 1, 1), Color(0.95, 0.93, 0.85)],
		"pupa": [0.0019, Vector3(1.7, 1, 1), Color(0.85, 0.72, 0.5) if sp.cocoon else Color(0.96, 0.94, 0.86)],
	}
	for st in looks:
		for i in mini(Colony.count(c, st), 40):
			var lk: Array = looks[st]
			var p := around + Vector3(_rng.randf_range(-spread.x, spread.x * 0.8), lk[0], _rng.randf_range(-spread.y, spread.y))
			_blob(lk[0], lk[1], p, lk[2])


## Losa de hormiguero con cámaras y galerías excavadas de verdad: una malla de alturas cuya cara de arriba
## baja en las cámaras (fondo redondeado y bordes algo irregulares), más los costados. xf: centro de la cara
## de arriba; su Y local es "hacia fuera". shapes: [centro, medio tamaño] de cámaras redondeadas;
## links: [a, b] galerías. Coordenadas (x, z) locales. El fondo de las cámaras es de tierra (soil).
func _carved(xf: Transform3D, size: Vector2, thick: float, shapes: Array, links: Array, body: Color, soil: Color, base: StandardMaterial3D) -> void:
	var step := 0.002
	var nx := int(size.x / step) + 1
	var nz := int(size.y / step) + 1
	var seed := int(absf(xf.origin.x * 1000.0)) # el mismo dibujo siempre
	var hts := PackedFloat32Array()
	var cols := PackedColorArray()
	for j in nz:
		for i in nx:
			var p := Vector2(-size.x / 2.0 + size.x * i / (nx - 1), -size.y / 2.0 + size.y * j / (nz - 1))
			var d := INF
			for sh in shapes: # caja redondeada
				var q: Vector2 = (p - sh[0]).abs() - sh[1] + Vector2.ONE * minf(sh[1].x, sh[1].y) * 0.8
				d = minf(d, q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - minf(sh[1].x, sh[1].y) * 0.8)
			for l in links: # cápsula
				var ab: Vector2 = l[1] - l[0]
				var t := clampf((p - l[0]).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
				d = minf(d, (p - l[0] - ab * t).length() - GAL)
			d += (Tex.noise(p.x * 8.0 + 0.5, p.y * 8.0 + 0.5, 8, seed) - 0.5) * 0.003 # bordes irregulares, excavados a mano
			var cav := smoothstep(0.0008, -0.0025, d) # 0 fuera, 1 dentro
			hts.append(-CARVE * cav * (0.92 + 0.08 * smoothstep(0.0, -0.01, d))) # fondo casi plano, algo más hondo en el centro
			cols.append(body.lerp(soil, smoothstep(0.3, 0.9, cav)).darkened(0.25 * smoothstep(0.0, 0.5, cav) * (1.0 - cav)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz - 1:
		for i in nx - 1:
			for k in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]: # sentido horario visto desde arriba (cara visible)
				var ii: int = i + k[0]
				var jj: int = j + k[1]
				st.set_color(cols[jj * nx + ii])
				st.add_vertex(Vector3(-size.x / 2.0 + size.x * ii / (nx - 1), hts[jj * nx + ii], -size.y / 2.0 + size.y * jj / (nz - 1)))
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = _vcolor(base)
	m.transform = xf
	add_child(m)
	# cuerpo de la losa por debajo del fondo de las cámaras, y cuatro cantos finos que cierran los lados
	var solid := Tex.tinted(base, body, 1.0)
	var low := thick - CARVE - 0.0005 # su cara de arriba, justo por debajo del fondo más hondo
	var parts := [[Vector3(0, -thick + low / 2.0, 0), Vector3(size.x, low, size.y)]]
	for sgn in [-1.0, 1.0]:
		parts.append([Vector3(0, -CARVE / 2.0, sgn * (size.y / 2.0 - 0.0003)), Vector3(size.x, CARVE + 0.0002, 0.0006)])
		parts.append([Vector3(sgn * (size.x / 2.0 - 0.0003), -CARVE / 2.0, 0), Vector3(0.0006, CARVE + 0.0002, size.y)])
	for part in parts:
		var bm := BoxMesh.new()
		bm.size = part[1]
		var pm := MeshInstance3D.new()
		pm.mesh = bm
		pm.material_override = solid
		pm.transform = xf * Transform3D(Basis(), part[0])
		add_child(pm)


static var _vmats := {}


func _vcolor(base: StandardMaterial3D) -> StandardMaterial3D:
	if not _vmats.has(base):
		var m: StandardMaterial3D = base.duplicate()
		m.vertex_color_use_as_albedo = true
		_vmats[base] = m
	return _vmats[base]


## Tapa de cristal (o de metacrilato con film rojo) con marco y cuatro tornillos; con cartón si está tapado.
func _lid(top: Vector3, size: Vector2, red: bool, covered: bool) -> void:
	_box(top + Vector3(0, 0.0012, 0), Vector3(size.x, 0.002, size.y), Color(0.9, 0.95, 1.0, 0.1), true)
	if red: # el film rojo: ellas no ven esa luz y tú sí ves dentro
		_box(top + Vector3(0, 0.0024, 0), Vector3(size.x - 0.01, 0.0004, size.y - 0.01), Color(0.85, 0.1, 0.1, 0.25), true)
	var frame := Color(0.2, 0.2, 0.22)
	for sz in [-1, 1]:
		_box(top + Vector3(0, 0.0014, sz * (size.y / 2.0 - 0.002)), Vector3(size.x, 0.0026, 0.004), frame, false)
	for sx in [-1, 1]:
		_box(top + Vector3(sx * (size.x / 2.0 - 0.002), 0.0014, 0), Vector3(0.004, 0.0026, size.y), frame, false)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_cyl_y(0.0016, 0.0012, top + Vector3(sx * (size.x / 2.0 - 0.002), 0.0032, sz * (size.y / 2.0 - 0.002)), Color(0.7, 0.7, 0.72), false)
	if covered:
		_box(top + Vector3(0, 0.004, 0), Vector3(size.x * 1.02, 0.0015, size.y * 1.02), Color.WHITE, false, Tex.cardboard()) # tapa


## Boquilla de entrada en el canto del hormiguero, donde se conecta el tubito.
func _port(at: Vector3) -> void:
	_cyl_z(0.0045, at.z - 0.001, at.z + 0.004, at)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.003
	ring.outer_radius = 0.0048
	ring.material = _mat(Color(0.2, 0.2, 0.22), false)
	var m := MeshInstance3D.new()
	m.mesh = ring
	m.rotation.x = PI / 2.0
	m.position = Vector3(at.x, at.y, at.z + 0.0005)
	add_child(m)


## Cilindro de pie (torres, tapones, tornillos).
func _cyl_y(radius: float, height: float, at: Vector3, color: Color, transparent: bool) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	cm.material = _mat(color, transparent)
	var m := MeshInstance3D.new()
	m.mesh = cm
	m.position = at
	add_child(m)


func _cyl(radius: float, length: float, x: float, color: Color, transparent: bool, tex: StandardMaterial3D = null) -> void:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 24
	cm.material = Tex.tinted(tex, color, 1.0) if tex else _mat(color, transparent)
	m.mesh = cm
	m.rotation.z = PI / 2.0 # cilindro tumbado a lo largo de X
	m.position.x = x
	add_child(m)


## Tubito transparente a lo largo de Z, de z0 a z1.
func _cyl_z(radius: float, z0: float, z1: float, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = absf(z1 - z0)
	cm.material = _mat(Color(0.85, 0.92, 0.95, 0.35), true)
	m.mesh = cm
	m.rotation.x = PI / 2.0
	m.position = Vector3(at.x, at.y, (z0 + z1) / 2.0)
	add_child(m)


func _box(pos: Vector3, size: Vector3, color: Color, transparent: bool, tex: StandardMaterial3D = null) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = Tex.tinted(tex, color, 1.0) if tex else _mat(color, transparent)
	m.mesh = b
	m.position = pos
	add_child(m)


func _blob(r: float, s: Vector3, p: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	sm.material = _mat(color, false)
	m.mesh = sm
	m.scale = s
	m.position = p
	add_child(m)


## Materiales compartidos por color. Lo transparente es vidrio o acrílico: liso, con brillo y el borde
## más visible (rim), como el canto de un cristal.
static var _mats := {}


func _mat(color: Color, transparent: bool) -> StandardMaterial3D:
	var key := color.to_html() + ("t" if transparent else "")
	if _mats.has(key):
		return _mats[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.04 if transparent else 0.8
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.metallic_specular = 1.0
		mat.rim_enabled = true
		mat.rim = 0.6
		mat.rim_tint = 0.2
	_mats[key] = mat
	return mat
