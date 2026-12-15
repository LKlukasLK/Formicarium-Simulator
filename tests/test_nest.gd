extends Node
# Ejecutar: godot --headless res://tests/test_nest.tscn

const Colony := preload("res://scripts/colony.gd")
const Bug := preload("res://scenes/ant/bug.gd")
const Ant := preload("res://scenes/ant/ant.gd")


func col(workers: int, tube := "tubo_16") -> Dictionary:
	var c := Colony.new_tube(0, tube, "media", "apretado")
	c.species = "lasius_niger"; c.queen = "viva"; c.fertile = true; c.laid = 15; c.workers = workers; c.age_h = 1000.0
	return c


## Simula días dando de comer cada día, como haría un buen cuidador.
func care(c: Dictionary, days: int, lamp := false, temp := 25.0) -> Array:
	var ev := []
	for d in days:
		Colony.feed(c, "miel"); Colony.feed(c, "grillos"); Colony.clean(c)
		c.stress = 0.0
		if c.home != "tubo" or c.moving != "":
			Colony.water_nest(c)
		for h in 24: ev.append_array(Colony.step(c, 1.0, temp, lamp))
	return ev


func _ready() -> void:
	# Con comida la colonia sigue creciendo más allá de la primera puesta
	var c := col(5, "tubo_20")
	c.water_left = 1000.0
	var ev := care(c, 90)
	print("tubo de 20 mm tras 90 días: %d obreras (+%d de cría)" % [c.workers, c.brood.size()])
	assert(c.laid > 30 and c.workers > 20, "crece")
	assert(Colony.population(c) <= Colony.capacity(c), "no pasa de lo que cabe")
	assert(ev.any(func(e): return "se queda pequeño" in e), "avisa de que el tubo es pequeño")

	# Sin proteína la reina no pone más
	c = col(5)
	c.protein = 1.0
	for h in 24 * 10: Colony.step(c, 1.0, 25.0)
	assert(c.laid == 15, "sin proteína no hay puesta")

	# Mudanza: oscuro y húmedo, más rápida que con luz
	var dark := col(10); var lit := col(10)
	assert(Colony.connect_nest(dark, "yeso") == "" and Colony.connect_nest(lit, "yeso") == "")
	assert(Colony.connect_nest(dark, "yeso") != "", "no se conecta dos veces")
	var days_dark := 0
	while dark.home == "tubo" and days_dark < 60:
		care(dark, 1); days_dark += 1
	var days_lit := 0
	while lit.home == "tubo" and days_lit < 60:
		care(lit, 1, true); days_lit += 1
	print("mudanza al yeso: %d días a oscuras, %d con el flexo" % [days_dark, days_lit])
	assert(dark.home == "yeso" and days_dark <= 12 and days_lit > days_dark, "con luz tardan más")
	assert(dark.water_total == 10.0 and dark.mold == 0.0, "en el hormiguero, agua y moho nuevos")

	# El yeso se seca en ~10 días si no lo humedeces
	c = col(10)
	Colony.connect_nest(c, "yeso"); c.move_p = 0.99
	ev = []
	for h in 24 * 13: ev.append_array(Colony.step(c, 1.0, 22.0))
	assert(c.home == "yeso" and c.water_left == 0.0 and ev.any(func(e): return "Humedécelo" in e))
	assert(Colony.water_nest(c) == "" and c.water_left == 10.0)

	# Capacidad y film rojo del acrílico
	c = col(10); Colony.connect_nest(c, "acrilico"); c.move_p = 0.99
	for h in 24: Colony.step(c, 1.0, 22.0)
	assert(Colony.capacity(c) == 500)
	var red := c; var tube := col(10)
	red.stress = 0.0; tube.stress = 0.0
	for h in 24 * 3:
		Colony.step(red, 1.0, 22.0, true); Colony.step(tube, 1.0, 22.0, true)
	assert(red.stress == 0.0 and tube.stress > 0.3, "el film rojo protege de la luz")

	# GameState: hay que tener el hormiguero
	var g := GameState
	g.time_scale = 0.0
	g.inventory = {"agua": 1}
	g.colonies = [col(10)]
	assert(g.connect_nest(0, "yeso") != "")
	g.inventory["hormiguero_yeso"] = 1
	assert(g.connect_nest(0, "yeso") == "" and not g.has_item("hormiguero_yeso"))
	assert(g.buy("hormiguero_acrilico") != "Próximamente")

	# Dibujo: tubo conectado y hormiguero
	var house = load("res://scenes/house/house.tscn").instantiate()
	add_child(house)
	house._process(0.0)
	var during: int = house.tubes[0].get_child_count()
	g.colonies[0].move_p = 0.99
	g.tick_colonies(24.0)
	house._process(0.0)
	assert(g.colonies[0].home == "yeso" and during > 10 and house.tubes[0].get_child_count() > 10)

	# Parte 3: hormiguero colgante y con puentes
	for kind in ["colgante", "puentes"]:
		var k := col(10); assert(Colony.connect_nest(k, kind) == "")
		k.move_p = 0.99
		Colony.step(k, 24.0, 22.0)
		assert(k.home == kind and Colony.capacity(k) == {"colgante": 400, "puentes": 800}[kind])
		assert(Colony.health(k) != "" and Colony.WATER_ACTIONS.has(kind) and g.NESTS.has(kind))
		assert(g.item(g.NESTS[kind]).price > 0.0, "se vende en la tienda")
	var hang := col(10); hang.home = "colgante"; hang.water_left = 99.0; hang.water_total = 99.0
	var plain := col(10)
	for h in 24 * 2:
		Colony.step(hang, 1.0, 22.0, true); Colony.step(plain, 1.0, 22.0, true)
	assert(hang.stress < plain.stress, "la trasera de corcho: la luz molesta menos")
	var br := col(10); br.home = "puentes"; br.water_left = 99.0; br.water_total = 99.0
	var yeso := col(10); yeso.home = "yeso"; yeso.water_left = 99.0; yeso.water_total = 99.0
	br.stress = 0.8; yeso.stress = 0.8
	Colony.step(br, 24.0, 22.0); Colony.step(yeso, 24.0, 22.0)
	assert(br.stress < yeso.stress, "con puentes se calman antes")
	for kind in ["colgante", "puentes"]: # se dibujan, con hormigas, también mudándose
		var k2 := col(12); k2.slot = 1; Colony.connect_nest(k2, kind)
		g.colonies = [k2]
		house._process(0.0)
		var moving: int = house.tubes[1].get_child_count()
		k2.move_p = 0.99; g.tick_colonies(24.0); house._process(0.0)
		assert(k2.home == kind and moving > 20 and house.tubes[1].get_child_count() > 20, kind)
	# Bichos vivos en la zona de forrajeo: solo en hormigueros, las obreras los cazan y la araña mata obreras
	var bare := col(10)
	assert(Colony.add_bug(bare, "grillo_vivo") != "", "en un tubo no hay zona de forrajeo")
	var hunt := col(10); hunt.home = "yeso"; hunt.water_left = 99.0; hunt.water_total = 99.0
	assert(Colony.add_bug(hunt, "grillo_vivo") == "" and Colony.add_bug(hunt, "arana") == "")
	for h in 24 * 3:
		Colony.step(hunt, 1.0, 22.0)
	assert(hunt.bugs.all(func(b): return b.dead), "a los 3 días los han cazado a los dos")
	assert(hunt.workers < 10 and hunt.workers >= 8, "la araña ha matado alguna obrera: %d" % hunt.workers)
	# Fase 3: lo cazado se lo comen (cuenta como proteína), y lo que queda se pudre si no se limpia
	var eat := col(10); eat.home = "yeso"; eat.water_left = 99.0; eat.water_total = 99.0
	eat.brood = [{"s": "larva", "p": 0.1}]; eat.protein = 0.8
	Colony.add_bug(eat, "grillo_vivo")
	for h in 24 * 3:
		Colony.step(eat, 1.0, 22.0)
	assert(eat.bugs[0].dead and eat.hunted == 1 and eat.protein < 0.5, "el grillo les quita el hambre: %f" % eat.protein)
	assert(g.MISSIONS.is_done("cazar", {"colonies": [eat]}), "misión de cazar")
	for h in 24 * 4:
		Colony.step(eat, 1.0, 22.0)
	assert(eat.bugs[0].food == 0.0 and Colony.rotten_bugs(eat) and "restos podridos" in Colony.summary(eat))
	assert("(podrido)" in Colony.bugs_text(eat))
	Colony.clean(eat)
	assert(not Colony.rotten_bugs(eat))
	var old := {"bugs": [{"k": "mosca", "hp": 0.0, "dead": true}]} # partida de antes de la fase 3
	Colony.upgrade(old)
	assert(old.bugs[0].food == 0.0 and old.hunted == 0)
	for k in 4: Colony.add_bug(hunt, "mosca")
	assert(Colony.add_bug(hunt, "mosca") != "", "como mucho 4 vivos a la vez")
	Colony.clean(hunt)
	assert(hunt.bugs.size() == 4, "limpiar retira solo los cazados")
	# Bebedero: el hormiguero se seca más despacio mientras tiene agua
	var dish := col(10); dish.home = "yeso"; dish.water_left = 10.0; dish.water_total = 10.0
	var dry := col(10); dry.home = "yeso"; dry.water_left = 10.0; dry.water_total = 10.0
	assert(Colony.fill_dish(dish) == "" and Colony.fill_dish(bare) != "")
	Colony.step(dish, 24.0 * 5, 22.0); Colony.step(dry, 24.0 * 5, 22.0)
	assert(dish.water_left > dry.water_left and dish.dish > 0.0, "con bebedero dura más el agua del nido")
	# En la casa: se compran, se sueltan desde el menú y se dibujan
	g.colonies = [hunt]; hunt.slot = 1
	g.inventory = {"tenebrio": 1, "bebedero": 1}
	hunt.bugs = []
	assert(g.release_bug(1, "tenebrio") == "" and not g.has_item("tenebrio"))
	assert(g.fill_dish(1) == "" and not g.has_item("bebedero") and g.fill_dish(1) == "", "poner gasta el bebedero; rellenar no")
	assert(g.item("arana").price > 0.0 and g.item("bebedero").price > 0.0)
	house._process(0.0)
	assert(house.tubes[1].get_children().any(func(n): return n is Bug), "el gusano se dibuja")
	var stored: Dictionary = JSON.parse_string(JSON.stringify(hunt)) # se guarda en la partida tal cual
	Colony.upgrade(stored)
	assert(stored.bugs.size() == 1 and stored.dish > 0.0)
	# Rastro de verdad: las que encuentran comida vuelven marcando, y el rastro queda entre comida y puerta
	var trail := col(30); trail.home = "yeso"; trail.slot = 1; trail.sugar = 0.0; trail.leftover = -1.0
	trail.water_left = 99.0; trail.water_total = 99.0; trail.hibernating = false
	g.colonies = [trail]
	house._process(0.0)
	var view = house.tubes[1]
	var foragers: Array = view.get_children().filter(func(n): return n is Ant and n.mode != "")
	assert(foragers.size() >= 3, "salen a buscar: %d" % foragers.size())
	var found := 0
	for t in 600: # 5 minutos de juego a pasos de medio segundo
		for w in foragers:
			w._process(0.5)
			if w.mode == "volver" and w._carry.visible: found += 1
		view._process(0.5)
	var on_line := 0.0
	var off_line := 0.0
	var sugar := Vector3(-0.03, 0, 0.01)
	for k in 10: # a lo largo de la recta azúcar → puerta frente a la esquina contraria
		var p: Vector3 = sugar.lerp(view.ARENA_DOOR, (k + 2) / 13.0)
		on_line += view.pher_at(p) + view.pher_at(p + Vector3(0.002, 0, 0)) + view.pher_at(p - Vector3(0, 0, 0.002))
		off_line += view.pher_at(Vector3(0.05 - k * 0.003, 0, 0.028)) * 3.0
	assert(found > 0, "alguna encuentra el azúcar")
	assert(on_line > 0.2 and on_line > off_line * 3.0, "rastro: %f en la recta, %f fuera" % [on_line, off_line])
	print("OK hormiguero")
	get_tree().quit()
