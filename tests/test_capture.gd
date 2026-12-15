extends Node
# Ejecutar: godot --headless res://tests/test_capture.tscn

const C := preload("res://scripts/capture.gd")
const Ant := preload("res://scenes/ant/ant.gd")
const SPECIES := preload("res://data/species.gd").SPECIES


func _ready() -> void:
	# Minijuego
	assert(C.window_width("reina", 20.0, true) > C.window_width("obrera", 75.0, false) * 2.0, "lupa+agachado ayuda")
	assert(C.marker_speed("obrera", 0) > C.marker_speed("reina", 0), "obreras más rápidas")
	assert(C.marker_speed("reina", 1) > C.marker_speed("reina", 0), "asustada, más difícil")
	assert(C.is_hit(0.5, 0.5, 0.1) and C.is_hit(0.54, 0.5, 0.1) and not C.is_hit(0.6, 0.5, 0.1))

	# Botes y enciclopedia
	var g := GameState
	g.save_path = "user://test_partida.json"
	g.captured.clear(); g.discovered.clear()
	for i in 5: assert(g.add_capture("lasius_niger", "reina"))
	assert(not g.add_capture("lasius_niger", "macho"), "sin botes libres")
	assert(g.discovered == {"lasius_niger": ["reina"]})
	g.release(0); assert(g.captured.size() == 4)
	g.add_capture("messor_barbarus", "obrera")
	g.save_game(); g.captured.clear(); g.discovered.clear(); g.load_game()
	assert(g.captured.size() == 5 and g.captured[4].species == "messor_barbarus", "se guarda la colección")
	assert(g.discovered.has("messor_barbarus"))
	g.captured.clear(); g.discovered.clear()

	# Captura en el jardín
	var garden = load("res://scenes/garden/garden.tscn").instantiate()
	add_child(garden)
	g.time_scale = 0.0
	var queen := _ant(garden, "reina")
	assert(garden.describe_ant(queen, 1.0, 75.0).begins_with("Hay una hormiga"), "de lejos no se identifica")
	assert(garden.describe_ant(queen, 0.4, 20.0) == "Reina sin alas · especie desconocida")
	garden.capture.start(queen, 20.0, true)
	garden.capture.marker = garden.capture.zone_center
	garden.capture.try_hit()
	assert(g.captured.size() == 1 and g.captured[0].caste == "reina", "capturada")
	assert(queen not in garden.ants and queen.is_queued_for_deletion())
	assert(garden.describe_ant(_ant(garden, "reina"), 0.4, 20.0) == "Reina sin alas · Lasius niger", "ya conocida")

	var w := _ant(garden, "obrera")
	garden.capture.start(w, 75.0, false)
	garden.capture.marker = fposmod(garden.capture.zone_center + 0.5, 1.0)
	garden.capture.try_hit()
	assert(w.spooked == 1 and w in garden.ants, "primer fallo: huye")
	garden.capture.start(w, 75.0, false)
	garden.capture.marker = fposmod(garden.capture.zone_center + 0.5, 1.0)
	garden.capture.try_hit()
	assert(w not in garden.ants and g.captured.size() == 1, "segundo fallo: se escapa")

	# Ficha de identificación: con lupa, apuntando a una especie ya capturada
	for x in garden.ants.duplicate():
		garden.remove_ant(x)
	var q := _ant(garden, "reina")
	q.set_process(false)
	var pl = garden.player
	pl.set_physics_process(false)
	pl.position = Vector3(20, 0, 16.4)
	pl.cam.position.y = 0.3
	pl.cam.fov = 20.0
	pl.cam.look_at(q.global_position)
	garden._process(0.0)
	assert(Hud.id_card.visible and Hud._id_key == "lasius_niger/reina", "ficha visible")
	var texts := Hud.id_rows.find_children("*", "Label", true, false).map(func(l): return l.text)
	assert(texts.has("Lasius niger") and texts.any(func(t): return t.begins_with("✔")), "nombre y veredicto")
	pl.cam.fov = 75.0
	garden._process(0.0)
	assert(not Hud.id_card.visible, "sin lupa no hay ficha")
	g.discovered.erase("lasius_niger")
	pl.cam.fov = 20.0
	garden._process(0.0)
	assert(not Hud.id_card.visible, "especie sin capturar: sin ficha")
	# Tutorial: reina marcada solo la primera vez
	assert(g.TUTORIAL[garden.TUTORIAL_CAPTURE].id == "captura")
	g.tutorial = garden.TUTORIAL_CAPTURE
	g.tut_flags = []
	garden._process(0.016)
	var gq: Node3D = garden.guide_queen
	assert(gq != null and gq.caste == "reina" and gq in garden.ants and garden.guide_marker.visible, "reina marcada con flecha")
	garden.capture.start(gq, 20.0, true)
	garden.capture.marker = garden.capture.zone_center
	garden.capture.try_hit()
	garden._process(0.016)
	assert("reina_marcada" in g.tut_flags and garden.guide_queen == null and not garden.guide_marker.visible, "capturada: se quita")
	garden._process(0.016)
	assert(garden.guide_queen == null, "no vuelve a salir")
	g.tutorial = -1
	print("OK captura y enciclopedia")
	print(garden.encyclopedia.text())
	get_tree().quit()


func _ant(garden, caste: String) -> Node3D:
	var a := Ant.new().setup(SPECIES[0], caste, Vector3(20, 0.012, 16), 1.0)
	garden.add_child(a)
	garden.ants.append(a)
	return a
