extends Node
# Ejecutar: godot --headless res://tests/test_colony.tscn

const Colony := preload("res://scripts/colony.gd")


## Simula días de una colonia de `sp` a `temp` °C y devuelve [colonia, avisos].
func sim(sp: String, temp: float, days: int, water := "media", cotton := "apretado", fertile := true) -> Array:
	var c := Colony.new_tube(0, "tubo_16", water, cotton)
	c.species = sp; c.queen = "viva"; c.fertile = fertile
	var ev := []
	for h in days * 24:
		ev.append_array(Colony.step(c, 1.0, temp))
	return [c, ev]


func first_day(sp: String, temp: float, text: String, days := 200) -> int:
	var c := Colony.new_tube(0, "tubo_16", "mucha", "apretado")
	c.species = sp; c.queen = "viva"; c.fertile = true
	for h in days * 24:
		for e in Colony.step(c, 1.0, temp):
			if text in e:
				return h / 24
	return -1


func _ready() -> void:
	# Ciclo de cría de Lasius niger a 25 °C: huevo ~2 días, obrera ~6 semanas
	var egg := first_day("lasius_niger", 25.0, "primer huevo")
	var worker := first_day("lasius_niger", 25.0, "primera obrera")
	print("Lasius a 25 °C: primer huevo día %d, primera obrera día %d" % [egg, worker])
	assert(egg >= 2 and egg <= 3 and worker >= 40 and worker <= 46)
	var w20 := first_day("lasius_niger", 20.0, "primera obrera")
	print("Lasius a 20 °C: primera obrera día %d" % w20)
	assert(w20 > worker + 15, "con menos calor, más lento")
	assert(first_day("lasius_niger", 11.0, "primer huevo", 30) == -1, "con frío no hay puesta")

	var r := sim("lasius_niger", 25.0, 52, "mucha") # antes de que el hambre las afecte
	var c: Dictionary = r[0]
	assert(c.laid >= 15 and c.workers > 5, "la primera puesta da obreras: %d" % c.workers)
	print(Colony.summary(c))

	# Montaje malo
	r = sim("lasius_niger", 22.0, 40, "media", "flojo")
	assert(r[0].queen == "muerta" and r[1].any(func(e): return "moho" in e), "algodón flojo: moho")
	r = sim("lasius_niger", 22.0, 40, "poca")
	assert(r[0].queen == "muerta" and r[1].any(func(e): return "sin agua" in e), "poca agua: se seca")
	r = sim("lasius_niger", 22.0, 40, "media", "apretado")
	assert(r[0].queen == "viva" and r[0].mold == 0.0, "bien montado aguanta")
	r = sim("lasius_niger", 25.0, 25, "media", "apretado", false)
	assert(r[0].laid == 0 and r[1].any(func(e): return "no estaba fecundada" in e), "reina sin fecundar")
	var warns: int = r[1].filter(func(e): return "no estaba fecundada" in e).size()
	assert(warns == 1, "cada aviso una sola vez")

	# Tubos en GameState: materiales, reina, mudanza, guardado
	var g := GameState
	g.save_path = "user://test_partida.json"
	g.time_scale = 0.0
	g.colonies.clear(); g.captured.clear(); g.inventory = {"tubo_16": 2, "algodon": 1, "agua": 1}
	assert(g.setup_tube(0, "tubo_20", "media", "apretado") != "", "sin tubo de 20")
	assert(g.setup_tube(0, "tubo_16", "media", "apretado") == "")
	assert(g.inventory.get("tubo_16") == 1 and not g.has_item("algodon") and g.has_item("agua"), "gasta tubo y algodón")
	assert(g.setup_tube(0, "tubo_16", "media", "apretado") != "", "hueco ocupado")
	g.captured = [{"species": "lasius_niger", "caste": "macho", "day": 1}, {"species": "lasius_niger", "caste": "reina", "day": 1}]
	assert(g.insert_queen(0, 0) != "", "un macho no funda")
	assert(g.insert_queen(0, 1) == "" and g.captured.size() == 1 and g.colony_at(0).fertile)
	var col := g.colony_at(0)
	col.mold = 0.5; col.water_left = 3.0; col.warned.append("moho")
	assert(g.rehouse(0, "tubo_16", "media", "apretado") != "", "sin algodón no se puede mudar")
	g.inventory["algodon"] = 1
	assert(g.rehouse(0, "tubo_16", "media", "apretado") == "" and col.mold == 0.0 and col.water_left == 60.0 and "moho" not in col.warned)
	var heard := []
	g.colony_event.connect(func(t): heard.append(t))
	g.tick_colonies(72.0)
	assert(heard.size() == 1 and "primer huevo" in heard[0], "avisos por señal: %s" % str(heard))
	g.save_game(); g.colonies.clear(); g.load_game()
	assert(g.colony_at(0).species == "lasius_niger" and g.colony_at(0).laid > 0, "se guardan los tubos")

	# Casa
	var house = load("res://scenes/house/house.tscn").instantiate()
	add_child(house)
	house._process(0.0)
	assert(house.tubes[0].get_child_count() > 4, "tubo dibujado con reina y huevos")
	house.open_slot(0)
	assert(house.panel.visible)
	print("OK colonia y casa")
	get_tree().quit()
