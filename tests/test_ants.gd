extends Node
# Ejecutar: godot --headless res://tests/test_ants.tscn

const S := preload("res://scripts/ant_spawner.gd")
const W := preload("res://autoload/game_state.gd").Weather


func _ready() -> void:
	var lasius: Dictionary = S.SPECIES[0]
	var messor: Dictionary = S.SPECIES[1]
	var peak := S.queen_rate(lasius, 7, 18.0, W.SOLEADO, 24.0, false)
	assert(peak == lasius.base, "julio, 18h, 24°C: tasa máxima")
	assert(S.queen_rate(lasius, 7, 18.0, W.SOLEADO, 24.0, true) == peak * 3.0, "tras lluvia, el triple")
	assert(S.queen_rate(lasius, 1, 18.0, W.SOLEADO, 24.0, true) == 0.0, "en enero no vuela")
	assert(S.queen_rate(lasius, 7, 18.0, W.LLUVIA, 24.0, true) == 0.0, "lloviendo no vuela")
	assert(S.queen_rate(lasius, 7, 9.0, W.SOLEADO, 24.0, false) < peak * 0.2, "fuera de hora, poco")
	assert(S.queen_rate(lasius, 5, 18.0, W.SOLEADO, 24.0, false) < peak * 0.2, "mes de al lado, poco")
	assert(S.queen_rate(lasius, 7, 18.0, W.SOLEADO, 10.0, false) == 0.0, "con frío, nada")
	assert(S.in_hours(1.0, [22, 3]) and not S.in_hours(12.0, [22, 3]), "ventana nocturna")
	assert(S.worker_rate(12.0, W.SOLEADO, 5.0) == 0.0, "invierno frío: sin obreras")
	assert(S.is_flight_day(7, W.SOLEADO, 26.0, true) and not S.is_flight_day(1, W.SOLEADO, 12.0, true))

	var rng := RandomNumberGenerator.new(); rng.seed = 1
	var total := 0
	for i in 2000: total += S.roll_count(rng, 2.3)
	assert(absf(total / 2000.0 - 2.3) < 0.1, "roll_count ≈ tasa")
	var on_soil := 0
	for i in 1000: on_soil += int(S.pick_species_for_zone(rng, "Tierra") == messor)
	assert(on_soil > 250, "Messor domina en la tierra: %d/1000" % on_soil)

	# Jardín completo: julio tras lluvia a media tarde → aparecen reinas; enero lloviendo → ninguna
	GameState.world_seed = 1234
	GameState.day = 186; GameState.hour = 17.0; GameState._roll_weather()
	GameState.weather = W.SOLEADO; GameState.rained_yesterday = true; GameState.base_temp = 24.0
	GameState.time_scale = 0.0
	var garden = load("res://scenes/garden/garden.tscn").instantiate()
	add_child(garden)
	for l in garden.liftables:
		for a in l.hidden: a.free()
		l.hidden.clear()
	for a in garden.ants: a.free()
	garden.ants.clear()
	for i in 3: garden.spawn_hour()
	var hidden := 0
	for l in garden.liftables: hidden += l.hidden.size()
	var queens: int = garden.ants.filter(func(a): return a.caste != "obrera").size() + hidden
	assert(queens > 10, "verano tras lluvia: %d reinas" % queens)
	print("verano: %d en superficie, %d escondidas bajo piedras" % [garden.ants.size(), hidden])

	for a in garden.ants: a.free()
	garden.ants.clear()
	GameState.day = 10; GameState._roll_weather(); GameState.weather = W.LLUVIA
	for i in 5: garden.spawn_hour()
	assert(garden.ants.size() == 0, "invierno con lluvia: ninguna")

	# Piedra con nido: al levantarla salen obreras; al soltarla se van
	var stone = garden.liftables[0]
	stone.nest = messor
	if stone.lifted: stone.toggle()
	stone.toggle(20.0)
	assert(stone.workers.size() == 10, "obreras a 20 °C")
	stone.toggle()
	assert(stone.workers.size() == 0)
	stone.toggle(3.0)
	assert(stone.workers.size() == 2, "con frío, pocas")

	print("OK hormigas")
	get_tree().quit()
