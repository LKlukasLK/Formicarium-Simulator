extends SceneTree
# Ejecutar: godot --headless -s res://tests/test_game_state.gd

func _init() -> void:
	var G = load("res://autoload/game_state.gd")
	var g = G.new()
	g.world_seed = 1234
	g.save_path = "user://test_partida.json"
	g._ready()

	# Calendario
	assert(g.month() == 4 and g.day_of_month() == 15, "día 105 = 15 abril")
	g.day = 1; assert(g.month() == 1 and g.day_of_month() == 1)
	g.day = 365; assert(g.month() == 12 and g.day_of_month() == 31)
	g.day = 105; g._roll_weather()

	# Mismo mundo + mismo día = mismo tiempo
	var w = g.weather; var t = g.base_temp
	g._roll_weather()
	assert(g.weather == w and g.base_temp == t, "tiempo determinista")

	# Avanzar un año entero cambia de año y vuelve al mismo día
	for i in 365 * 4:
		g._process(g.seconds_per_day / 4.0)
	assert(g.year == 2 and g.day == 105, "avance de un año: año %d día %d" % [g.year, g.day])

	# Lluvia más frecuente en invierno que en verano (año entero de muestras)
	var rain := {"Invierno": 0, "Verano": 0}
	for d in range(1, 366):
		g.day = d; g._roll_weather()
		if g.weather == G.Weather.LLUVIA and rain.has(g.season()):
			rain[g.season()] += 1
	assert(rain["Invierno"] > rain["Verano"], str(rain))

	# Guardar y cargar
	g.day = 200; g.hour = 13.5; g.save_game()
	g.day = 1; g.hour = 0.0
	assert(g.load_game() and g.day == 200 and g.hour == 13.5, "save/load")

	print("OK ", rain)
	g.free()
	quit()
