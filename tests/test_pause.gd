extends Node
# Ejecutar: godot --headless res://tests/test_pause.tscn


func _ready() -> void:
	var g := GameState
	g.save_path = "user://test_partida.json"
	g.new_game()
	var garden = load("res://scenes/garden/garden.tscn").instantiate()
	add_child(garden)
	garden._process(0.0)
	assert(not Hud.pause_open())
	g.paused = false
	Hud.open_pause()
	assert(Hud.pause_open() and g.paused, "abre y para el tiempo")
	garden._process(0.0)
	assert(not garden.player.is_physics_processing(), "el jugador no se mueve con el menú abierto")
	var pm = Hud.pause_menu
	assert(pm.info.text.contains("colonias"), "resumen de la partida")
	pm.close()
	assert(not Hud.pause_open() and not g.paused, "al cerrar vuelve como estaba")
	g.paused = true
	Hud.open_pause(); pm.close()
	assert(g.paused, "si ya estaba en pausa [P], sigue en pausa")
	g.paused = false
	# las hormigas del fondo pasean y no pisan el panel
	Hud.open_pause()
	pm.size = Vector2(1152, 648); pm.ants.size = pm.size
	pm.card.size = Vector2(380, 470); pm.card.position = Vector2(386, 89)
	for i in 300:
		pm._process(0.03); pm.ants._process(0.03)
	assert(pm.ants.ants.size() == pm.ants.COUNT)
	var inside: int = pm.ants.ants.filter(func(a): return pm.ants.avoid.has_point(a.pos)).size()
	assert(inside == 0, "%d hormigas encima del panel" % inside)
	pm.close()
	print("OK menú de pausa")
	get_tree().quit()
