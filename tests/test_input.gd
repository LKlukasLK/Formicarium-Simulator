extends Node
# Prueba con teclas y clics de verdad (necesita ventana): xvfb-run godot res://tests/test_input.tscn

func _key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k; e.physical_keycode = k; e.pressed = down
		Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _click(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down
		e.position = p; e.global_position = p
		Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _button(root: Node, prefix: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(prefix):
			return b
	return null


func _ready() -> void:
	var g := GameState
	g.save_path = "user://test_partida.json"
	g.new_game()
	# Pausa con Esc en el jardín
	await get_tree().process_frame
	var garden = load("res://scenes/garden/garden.tscn").instantiate()
	get_tree().root.add_child(garden)
	get_tree().current_scene = garden
	for i in 5: await get_tree().process_frame
	await _key(KEY_ESCAPE)
	assert(Hud.pause_open(), "Esc abre la pausa")
	await _click(_button(Hud.pause_menu, "Continuar"))
	assert(not Hud.pause_open(), "Continuar cierra")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	assert(not Hud.pause_open(), "Esc abre y Esc cierra")
	# Montar un tubo en casa con E y clic
	g.inventory = {}
	g.orders = [{"id": "tubo_16", "arrives": g.abs_day() + 2}]
	assert(g.setup_tube(0, "tubo_16", "media", "apretado").begins_with("Tu pedido de Tubo"), "avisa de que el pedido no ha llegado")
	g.orders = []
	g.inventory = {"tubo_16": 1, "algodon": 1, "agua": 1}
	# La casa está en el mismo jardín: se entra andando por la puerta
	var house = garden.house
	var p = garden.player
	assert(p.cam.current, "al empezar se ve por los ojos del jugador, no por la cámara de observación")
	var door_out: Vector3 = house.to_global(Vector3(0.9, 0, 4.5)) # antes del escalón
	var d: Vector3 = house.to_global(Vector3(0.9, 0, 1.0)) - door_out
	p.position = door_out
	p.rotation.y = atan2(-d.x, -d.z)
	await get_tree().physics_frame
	assert(not house.contains(p.global_position))
	var w := InputEventKey.new()
	w.keycode = KEY_W; w.physical_keycode = KEY_W; w.pressed = true
	Input.parse_input_event(w)
	for i in 75: await get_tree().physics_frame
	w.pressed = false
	Input.parse_input_event(w)
	assert(house.contains(p.global_position), "se entra andando por la puerta")
	assert(get_tree().current_scene == garden, "sin cambiar de escena")
	var t: Vector3 = house.tubes[0].global_position
	p.position = t + house.global_basis.z * 0.6
	p.position.y = house.global_position.y
	p.rotation.y = house.rotation.y
	await get_tree().physics_frame
	p.cam.rotation.x = -atan2(p.cam.global_position.y - t.y, 0.6)
	await get_tree().process_frame
	assert(house.aimed_slot() == 0, "apunta al hueco 1")
	await _key(KEY_E)
	assert(house.panel.visible, "E abre el menú del hueco")
	await _click(_button(house.panel, "○ Mucha"))
	await _click(_button(house.panel, "○ Media"))
	var vp := get_viewport().get_visible_rect()
	var mount := _button(house.panel, "Montar")
	assert(vp.encloses(mount.get_global_rect()), "tras elegir opciones, Montar sigue en pantalla")
	await _click(mount)
	assert(g.colonies.size() == 1, "clic en Montar monta el tubo")
	# Meter la reina
	g.add_capture("lasius_niger", "reina")
	await _key(KEY_E)
	await _click(_button(house.panel, "Lasius"))
	assert(g.colonies[0].queen == "viva", "clic en la reina la mete en el tubo")
	# Vista de observación: V con la mirilla en el tubo, V otra vez para volver
	await _key(KEY_V)
	assert(house.observing() and house.obs_cam.current, "V abre la vista de observación")
	var watch_from: Vector3 = p.global_position
	await _key(KEY_W)
	assert(p.global_position.is_equal_approx(watch_from), "observando, el jugador no anda")
	await _key(KEY_V)
	assert(not house.observing() and p.cam.current, "V vuelve a la vista normal")
	# Mesa de cruces (cruces, fase 2): llega a casa, se apunta y E abre su menú
	g.inventory["mesa_cruces"] = 1
	await get_tree().process_frame
	assert(house.lab != null, "la mesa aparece al llegar el pedido")
	p.position = house.lab.to_global(Vector3(0, 0, 1.0))
	p.position.y = house.global_position.y
	await get_tree().physics_frame
	p.cam.look_at(house.lab.to_global(Vector3(0, 0.95, 0)))
	await get_tree().process_frame
	assert(house.aiming_lab(), "apuntas a la mesa")
	await _key(KEY_E)
	assert(house.panel.visible and _button(house.panel, "Cerrar") != null, "E abre la mesa de cruces")
	await _click(_button(house.panel, "Cerrar"))
	assert(not house.panel.visible)
	g.hybrids_bred.append("formica_prismatica")
	await get_tree().process_frame
	assert(house.trophy != null, "al criar la prismática, trofeo en la mesa")
	g.game_won.emit()
	assert(garden.ending.visible and garden.ending.text.text.contains("especies híbridas"), "pantalla final")
	await _key(KEY_ENTER)
	assert(not garden.ending.visible, "Enter para seguir jugando")
	g.hybrids_bred.erase("formica_prismatica")
	await _key(KEY_ESCAPE)
	assert(Hud.pause_open(), "Esc abre la pausa en casa")
	await _key(KEY_ESCAPE)
	# Al pueblo por la cancela del seto sur, andando
	var town = garden.town
	p.position = Vector3(town.GATE_X, 0, 28.5)
	p.rotation.y = PI # mirando a +z
	p.cam.rotation.x = 0.0
	await get_tree().physics_frame
	var w2 := InputEventKey.new()
	w2.keycode = KEY_W; w2.physical_keycode = KEY_W; w2.pressed = true
	Input.parse_input_event(w2)
	for i in 110: await get_tree().physics_frame
	w2.pressed = false
	Input.parse_input_event(w2)
	assert(town.area_at(p.global_position) == "Calle del Jardín", "se sale al pueblo por la cancela: %s" % p.global_position)
	await get_tree().process_frame
	assert(Hud.status.text.begins_with("Pueblo"), "el estado dice que estás en el pueblo")
	# Vecinos: pasean de día, en casa de noche, y se sabe quién es al mirarlo
	g.hour = 12.0
	var npc = town.villagers[0]
	var before: Vector3 = npc.position
	for i in 30: await get_tree().physics_frame
	assert(npc.visible and npc.position.distance_to(before) > 0.1, "de día pasea")
	p.position = npc.global_position + Vector3(-2.0, 0, 0)
	p.cam.position.y = 1.6
	await get_tree().physics_frame
	p.cam.look_at(npc.head.global_position)
	garden._process(0.0)
	assert(Hud._prompt.begins_with(npc.who.name), "al mirarlo sale su nombre: %s" % Hud._prompt)
	# Hablar (fase 2): E abre la conversación, 1 y 2 eligen, Esc se despide
	assert(npc.who.name == "Doña Carmen" and g.friendship("Doña Carmen") == 0)
	await _key(KEY_E)
	var dlg = garden.dialogue
	assert(dlg.visible and npc.talking, "E abre la conversación y se para")
	assert(dlg._text.text.begins_with("¡Ay, el vecino nuevo"), "la primera vez se presenta")
	assert(g.friendship("Doña Carmen") == 1)
	await _key(KEY_1)
	assert(dlg._text.text in g.DIALOGUES.LINES["Doña Carmen"].ants, "1: habla de hormigas")
	await _key(KEY_ESCAPE)
	assert(not dlg.visible and not npc.talking and not Hud.pause_open(), "Esc se despide (sin abrir la pausa)")
	dlg.open(npc); dlg.close()
	assert(g.friendship("Doña Carmen") == 1, "el mismo día no sube más")
	var cash: float = g.money
	g.day += 1
	dlg.open(npc)
	assert(g.friendship("Doña Carmen") == 2 and is_equal_approx(g.money, cash + 5.0) and "cinco euritos" in dlg._text.text, "regalo a nivel 2")
	dlg.close()
	g.day += 1
	dlg.open(npc); dlg.close()
	assert(is_equal_approx(g.money, cash + 5.0), "el regalo solo una vez")
	g.save_game(); g.friends = {}; g.load_game()
	assert(g.friendship("Doña Carmen") == 3, "la amistad se guarda")
	# Mercado (fase 3): Rosa, E abre el puesto, Vender y confirmar con clics
	var K := preload("res://scripts/colony.gd")
	var col := K.new_tube(2, "tubo_16", "media", "apretado")
	col.species = "lasius_niger"; col.queen = "viva"; col.workers = 40; col.sugar = 0.5
	g.colonies = [col]
	var rosa = town.villagers.filter(func(v): return v.who.name == "Rosa")[0]
	p.position = rosa.global_position + Vector3(0, 0, -2.2)
	await get_tree().physics_frame
	p.cam.look_at(rosa.head.global_position)
	garden._process(0.0)
	assert(Hud._prompt.ends_with("Mercado de colonias"), "Rosa vende: %s" % Hud._prompt)
	await _key(KEY_E)
	assert(garden.market.visible, "E abre el puesto")
	var money0: float = g.money
	var price: float = g.colony_price(col).total
	await _click(_button(garden.market, "Vender"))
	assert(g.colonies.size() == 1 and _button(garden.market, "¿Seguro?") != null, "primero pide confirmar")
	await _click(_button(garden.market, "¿Seguro?"))
	assert(g.colonies.is_empty() and g.money >= money0 + price, "vendida")
	# Economía viva (fase 5): pestaña de colonias a la venta, comprar con confirmación; pestaña de subasta
	g.stock = [{"species": "lasius_niger", "workers": 15, "brood": 4, "seller": "Lucía"}]; g.stock_day = g.abs_day()
	await _click(_button(garden.market, "Colonias a la venta"))
	await _click(_button(garden.market, "Comprar"))
	await _click(_button(garden.market, "¿Seguro?"))
	assert(g.colonies.size() == 1 and g.colonies[0].species == "lasius_niger" and g.stock.is_empty(), "comprada con clics")
	await _click(_button(garden.market, "Subasta del sábado"))
	assert(garden.market.list.get_child_count() == 1, "se ve el lote de la semana")
	await _key(KEY_ESCAPE)
	assert(not garden.market.visible and not Hud.pause_open(), "Esc cierra el puesto")
	await _key(KEY_K)
	assert(garden.crosses.visible and garden.crosses.grid.get_child_count() == 10, "K abre el árbol de cruces")
	await _key(KEY_ESCAPE)
	assert(not garden.crosses.visible and not Hud.pause_open(), "Esc lo cierra")
	await _key(KEY_TAB)
	await _key(KEY_H)
	assert(garden.encyclopedia.visible and garden.encyclopedia.hybrids_page and garden.encyclopedia.cards.get_child_count() == 10, "H: página de híbridas")
	await _key(KEY_H)
	assert(not garden.encyclopedia.hybrids_page)
	await _key(KEY_TAB)
	assert(not garden.encyclopedia.visible)
	# Encargos (fase 4): tablón con E y clic en Aceptar; se entrega hablando con quien lo pidió ([3])
	g.requests = []
	g.offers = [{"who": "Aurelio", "kind": "reina", "species": "lasius_niger", "days": 10, "workers": 0, "text": "Una reina, porfa", "money": 15.0, "rep": 3}]
	g.offers_day = g.abs_day()
	p.position = town.board.global_position + Vector3(0, 0, -2.0)
	p.position.y = 0.0
	await get_tree().physics_frame
	p.cam.look_at(town.board.global_position)
	garden._process(0.0)
	assert(Hud._prompt.ends_with("Ver encargos"), "tablón: %s" % Hud._prompt)
	await _key(KEY_E)
	assert(garden.board.visible, "E abre el tablón")
	await _click(_button(garden.board, "Aceptar"))
	assert(g.requests.size() == 1 and g.offers.is_empty(), "aceptado")
	await _key(KEY_ESCAPE)
	assert(not garden.board.visible)
	g.add_capture("lasius_niger", "reina")
	var aurelio = town.villagers.filter(func(v): return v.who.name == "Aurelio")[0]
	garden.dialogue.open(aurelio)
	var rep0: int = g.reputation
	await _key(KEY_3)
	assert(g.requests.is_empty() and g.reputation == rep0 + 3 and "Justo lo que quería" in garden.dialogue._text.text, "entregado hablando")
	garden.dialogue.close()
	g.hour = 23.0
	for i in 2: await get_tree().physics_frame # la señal llega antes de que los nodos procesen el paso
	assert(not npc.visible, "de noche está en casa (hora %.1f, %s)" % [g.hour, npc.is_physics_processing()])
	g.hour = 12.0
	print("OK entrada real")
	get_tree().quit()
