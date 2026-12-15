extends Node
# Ejecutar: godot --headless res://tests/test_sim.tscn

const Colony := preload("res://scripts/colony.gd")
const Ant := preload("res://scenes/ant/ant.gd")


func col(sp: String, workers: int, tube := "tubo_20") -> Dictionary:
	var c := Colony.new_tube(0, tube, "media", "apretado")
	c.species = sp; c.queen = "viva"; c.fertile = true; c.laid = 15; c.workers = workers; c.age_h = 24.0 * 100.0
	c.home = "yeso"; c.water_left = 1000.0; c.water_total = 1000.0
	return c


func care(c: Dictionary, days: int, temp := 25.0) -> Array:
	var ev := []
	for d in days:
		Colony.feed(c, "miel"); Colony.feed(c, "grillos"); Colony.clean(c); c.stress = 0.0
		for h in 24: ev.append_array(Colony.step(c, 1.0, temp))
	return ev


func _ready() -> void:
	# Castas: Messor saca obreras mayores cuando pasa de 30; Lasius no tiene
	var m := col("messor_barbarus", 25)
	var ev := care(m, 60)
	print("Messor: %d obreras, %d mayores" % [m.workers, m.majors])
	assert(m.majors > 0 and m.majors < m.workers * 0.3 and ev.any(func(e): return "obrera mayor" in e))
	var l := col("lasius_niger", 25)
	care(l, 60)
	assert(l.majors == 0, "Lasius no tiene castas")
	var p := col("pheidole_pallidula", 20)
	ev = care(p, 70)
	assert(p.majors > 0 and ev.any(func(e): return "soldado" in e), "Pheidole saca soldados")

	# Hibernación: sin frío, la reina pone la mitad; con 60 días a 8 °C, a tope
	var warm := col("lasius_niger", 10); var cold := col("lasius_niger", 10)
	cold.hibernating = true
	for h in 24 * 70:
		Colony.step(warm, 1.0, 22.0); Colony.step(cold, 1.0, Colony.HIBERNATION_TEMP)
	assert(cold.sugar == 0.0 and warm.sugar > 0.9, "hibernando no comen")
	assert(Colony.end_winter(warm)[0].contains("la mitad") and warm.fertility == 0.5)
	assert(Colony.end_winter(cold)[0].contains("a tope") and cold.fertility == 1.0)
	var messor := col("messor_barbarus", 10)
	assert(Colony.end_winter(messor).is_empty() and messor.fertility == 1.0, "Messor no necesita hibernar")
	var full := col("lasius_niger", 40); var half := col("lasius_niger", 40)
	half.fertility = 0.5
	care(full, 20); care(half, 20)
	assert(full.laid - 15 > (half.laid - 15) * 1.5, "con la mitad de fertilidad pone menos: %d vs %d" % [full.laid, half.laid])

	# Calor y basura
	var hot := col("lasius_niger", 5)
	ev = []
	for h in 48: ev.append_array(Colony.step(hot, 1.0, 31.0))
	assert(hot.stress > 0.2 and ev.any(func(e): return "demasiado calor" in e))
	var dirty := col("lasius_niger", 5)
	for i in 10: Colony.feed(dirty, "grillos")
	assert(dirty.waste == 10.0)
	Colony.clean(dirty)
	assert(dirty.waste == 0.0)

	# GameState: la casa sigue a la temperatura de fuera; manta; cuarto frío solo de oct a mar; 1 de marzo
	var g := GameState
	g.time_scale = 0.0
	g.inventory = {"manta": 1}; g.manta_on = true
	g.base_temp = 18.0; g.weather = g.Weather.SOLEADO
	g.hour = 4.0; var night := g.house_temp()
	g.hour = 15.0; var afternoon := g.house_temp()
	assert(afternoon > night, "por la tarde hace más calor en casa")
	g.manta_on = false
	assert(is_equal_approx(g.house_temp(), afternoon - 5.0))
	g.colonies = [col("lasius_niger", 10)]
	g.day = 200
	assert(g.toggle_hibernation(0) != "", "en julio no se hiberna")
	g.day = 340
	assert(g.toggle_hibernation(0) == "" and g.colonies[0].hibernating)
	var heard := []
	g.colony_event.connect(func(t): heard.append(t))
	g.day = 59; g._next_day()
	assert(heard.any(func(t): return "no ha hibernado" in t), "aviso el 1 de marzo")

	# Hormigas: siguen la ruta y vuelven cargadas
	var sp: Dictionary = Colony.species("messor_barbarus")
	var a := Ant.new().setup(sp, "obrera", Vector3.ZERO, 0.0)
	a.follow(PackedVector3Array([Vector3.ZERO, Vector3(0.02, 0, 0)]), Color.ORANGE)
	add_child(a)
	a._rng.seed = 1
	for i in 400:
		a._process(0.05)
		if a._carry.visible: break
	assert(a._carry.visible and a._pdir == -1, "vuelve cargada")
	var major := Ant.new().setup(sp, "mayor", Vector3.ZERO, 0.0)
	add_child(major)
	assert(major.length > a.length * 1.5, "la mayor es más grande")

	# Dibujo en el hormiguero con tareas
	var house = load("res://scenes/house/house.tscn").instantiate()
	add_child(house)
	var c := col("messor_barbarus", 40)
	c.majors = 8; c.waste = 6.0; c.sugar = 0.0; c.slot = 0
	c.brood = [{"s": "larva", "p": 0.1}]
	g.colonies = [c]
	house._process(0.0)
	var on_route: int = house.tubes[0].get_children().filter(func(n): return n is Ant and (not n.path.is_empty() or n.mode != "")).size()
	var bigs: int = house.tubes[0].get_children().filter(func(n): return n is Ant and n.caste == "mayor").size()
	assert(on_route >= 8 and bigs >= 5, "forrajeras/basureras: %d, mayores: %d" % [on_route, bigs])
	print("OK simulación")
	get_tree().quit()
