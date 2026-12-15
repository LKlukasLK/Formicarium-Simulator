extends Node
# Ejecutar: godot --headless res://tests/test_shop.tscn


func _ready() -> void:
	var g := GameState
	g.save_path = "user://test_partida.json"
	g.time_scale = 0.0
	g.money = g.START_MONEY; g.inventory.clear(); g.orders.clear(); g.captured.clear(); g.discovered.clear(); g.botes_max = 5
	g.year = 1; g.day = 100; g.hour = 10.0

	# Kit básico con el dinero inicial
	for id in ["tubo_16", "algodon", "agua"]:
		assert(g.buy(id) == "", id)
	assert(is_equal_approx(g.money, 35.0), "40 - 5 = 35")
	assert(g.buy("hormiguero_yeso") == "" and is_equal_approx(g.money, 5.0), "hormiguero ya a la venta")
	assert(g.buy("nada") != "")
	g.money = 1.0
	assert(g.buy("manta") == "No tienes dinero suficiente" and g.money == 1.0, "sin dinero no compra")
	g.money = 100.0

	# Entrega a los 2 días
	var arrived := []
	g.order_arrived.connect(func(n): arrived.append_array(n))
	g._next_day()
	assert(g.inventory.is_empty(), "al día siguiente aún no")
	g._next_day()
	assert(g.has_item("tubo_16") and g.has_item("algodon") and g.orders.size() == 1, "a los 2 días llega (el hormiguero tarda 4)")
	assert(arrived.size() == 3, "aviso de llegada")

	# Mejoras
	g.buy("pack_botes"); g.buy("lupa_pro")
	assert(g.min_fov() == 12.0)
	g._next_day(); g._next_day()
	assert(g.botes_max == 10 and g.min_fov() == 6.0, "pack de botes y lupa 10×")

	# Recompensa por descubrir y venta de reinas
	var m := g.money
	g.add_capture("crematogaster_scutellaris", "reina")
	assert(g.last_reward == 25.0 and is_equal_approx(g.money, m + 25.0), "especie rara: 25 €")
	g.add_capture("crematogaster_scutellaris", "macho")
	assert(g.last_reward == 0.0, "solo la primera vez")
	assert(g.sell_capture(1) == 0.0 and g.captured.size() == 2, "machos no se venden")
	m = g.money
	assert(g.sell_capture(0) == 40.0 and is_equal_approx(g.money, m + 40.0), "reina rara: 8 × 5")

	# Guardar y cargar
	g.buy("miel")
	g.save_game()
	var saved_money := g.money
	g.money = 0.0; g.inventory.clear(); g.orders.clear(); g.botes_max = 5
	g.load_game()
	assert(is_equal_approx(g.money, saved_money) and g.has_item("lupa_pro") and g.orders.size() == 1 and g.botes_max == 10)

	# Pantalla de la tienda
	var garden = load("res://scenes/garden/garden.tscn").instantiate()
	add_child(garden)
	garden.shop.toggle()
	assert(garden.shop.catalog.get_child_count() == g.SHOP.size())
	print("OK tienda")
	get_tree().quit()
