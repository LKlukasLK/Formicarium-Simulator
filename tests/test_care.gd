extends Node
# Ejecutar: godot --headless res://tests/test_care.tscn

const Colony := preload("res://scripts/colony.gd")


func col(workers := 0, larvae := 0, eggs := 0) -> Dictionary:
	var c := Colony.new_tube(0, "tubo_16", "media", "apretado")
	c.species = "lasius_niger"; c.queen = "viva"; c.fertile = true; c.laid = 15; c.workers = workers
	for i in larvae: c.brood.append({"s": "larva", "p": 0.0})
	for i in eggs: c.brood.append({"s": "huevo", "p": 0.0})
	return c


func run(c: Dictionary, days: float, lamp := false, temp := 22.0) -> Array:
	var ev := []
	for h in int(days * 24): ev.append_array(Colony.step(c, 1.0, temp, lamp))
	return ev


func _ready() -> void:
	# Fundación claustral: sin obreras no tienen hambre ni aceptan comida
	var c := col()
	run(c, 10)
	assert(c.sugar == 0.0 and c.protein == 0.0)
	assert(Colony.feed(c, "miel") != "", "la reina claustral no come")

	# Con obreras: hambre de azúcar → mueren obreras; la miel lo arregla
	c = col(6)
	var ev := run(c, 16)
	assert(c.workers < 6 and ev.any(func(e): return "hambre" in e), "sin azúcar mueren: %d" % c.workers)
	assert(Colony.feed(c, "miel") == "" and c.sugar == 0.0)

	# Sin proteína las larvas casi no crecen
	var fed := col(3, 1); var hungry := col(3, 1)
	hungry.protein = 1.0
	for d in 6:
		Colony.feed(fed, "grillos"); Colony.clean(fed); Colony.feed(fed, "miel"); Colony.feed(hungry, "miel")
		run(fed, 1, false, 25.0); run(hungry, 1, false, 25.0)
	assert(fed.brood[0].p > hungry.brood[0].p * 3.0, "proteína: %.2f vs %.2f" % [fed.brood[0].p, hungry.brood[0].p])
	assert(Colony.feed(fed, "semillas") != "", "Lasius no come semillas")

	# Restos de grillo sin retirar: moho y luego ácaros
	c = col(4)
	Colony.feed(c, "grillos")
	ev = run(c, 25)
	assert(c.mold > 0.5 and c.mites, "restos podridos: moho %.2f, ácaros %s" % [c.mold, c.mites])
	assert(ev.any(func(e): return "ácaros" in e))

	# Estrés: flexo encendido con el tubo destapado → se come los huevos; tapado, no
	var open := col(0, 0, 10); var covered := col(0, 0, 10)
	covered.covered = true
	ev = run(open, 8, true); run(covered, 8, true)
	assert(open.stress > 0.6 and Colony.count(open, "huevo") < 10, "estrés %.2f, huevos %d" % [open.stress, Colony.count(open, "huevo")])
	assert(ev.any(func(e): return "se come los huevos" in e))
	assert(covered.stress == 0.0 and Colony.count(covered, "huevo") == 10, "tapado está tranquila")
	run(open, 7)
	assert(open.stress < 0.1, "a oscuras se calma")

	# GameState: tomas de comida, mudanza quita ácaros, partidas viejas
	var g := GameState
	g.save_path = "user://test_partida.json"
	g.time_scale = 0.0
	g.inventory = {"tubo_16": 1, "algodon": 1, "agua": 1}; g.orders = [{"id": "miel", "arrives": g.abs_day()}]
	g.deliver_due()
	assert(g.inventory.miel == 5, "la miel trae 5 tomas")
	g.colonies = [col(4)]
	assert(g.feed(0, "miel") == "" and g.inventory.miel == 4)
	assert(g.feed(0, "grillos") != "", "sin grillos")
	g.colonies[0].mites = true; g.colonies[0].leftover = 5.0
	assert(g.rehouse(0, "tubo_16", "media", "apretado") == "" and not g.colonies[0].mites and g.colonies[0].leftover == -1.0)
	var old := {"slot": 1, "tube": "tubo_16", "water": "media", "cotton": "apretado", "water_left": 30.0, "water_total": 60.0,
		"mold": 0.0, "dry_hours": 0.0, "species": "lasius_niger", "queen": "viva", "fertile": true, "age_h": 10.0,
		"lay_acc": 0.0, "laid": 0, "brood": [], "workers": 0, "warned": []}
	Colony.upgrade(old)
	assert(old.stress == 0.0 and old.covered == false)
	Colony.step(old, 1.0, 22.0) # no debe fallar con una partida de la fase 6
	print("OK cuidados")
	get_tree().quit()
