extends Node
# Ejecutar: godot --headless res://tests/test_progress.tscn

const Colony := preload("res://scripts/colony.gd")


func _ready() -> void:
	var g := GameState
	g.save_path = "user://test_partida.json"
	g.new_game()
	g.time_scale = 0.0
	assert(g.money == g.START_MONEY and g.colonies.is_empty() and g.missions_done.is_empty())
	assert(g.objective().begins_with("Captura tu primera hormiga"), "el primer objetivo es el tutorial")

	# Misiones: se cobran una sola vez y el objetivo avanza
	var heard := []
	g.mission_done.connect(func(t): heard.append(t))
	g.add_capture("lasius_niger", "reina")
	g.check_missions(); g.check_missions()
	assert(g.missions_done == ["captura", "reina"] and heard.size() == 2)
	assert(is_equal_approx(g.money, g.START_MONEY + 5.0 + 10.0), "5 de especie nueva + 5 + 5 de misiones")
	assert(g.objective().begins_with("Compra un tubo"))

	# Elegir en el diario qué misión sale en pantalla; se guarda y, al cumplirla, vuelve a la siguiente
	g.tracked = "vender"
	assert(g.objective().begins_with("Vende una colonia"), "sale la misión elegida")
	g.save_game(); g.tracked = ""; g.load_game()
	assert(g.objective_id() == "vender", "la misión elegida se guarda")
	g.missions_done.append("vender")
	assert(g.objective().begins_with("Compra un tubo"), "cumplida la elegida, sale la siguiente sin hacer")
	g.missions_done.erase("vender"); g.tracked = ""

	# Balda extra
	g.inventory = {"tubo_16": 2, "algodon": 2, "agua": 1}
	assert(g.slot_list().size() == 6 and g.setup_tube(8, "tubo_16", "media", "apretado") != "")
	g.inventory["estante_extra"] = 1
	assert(g.slot_list().size() == 12 and g.setup_tube(8, "tubo_16", "media", "apretado") == "")

	# Muebles (parte 2): huecos propios, se compran una vez y la vitrina tiene su temperatura
	const F := preload("res://data/furniture.gd")
	assert(F.total_slots() == g.MAX_SLOTS)
	var first := F.first_slot("vitrina")
	assert(not g.has_slot(first) and g.setup_tube(first, "tubo_16", "media", "apretado") == "Ese hueco no existe")
	g.money = 500.0
	assert(g.buy("vitrina") == "" and g.buy("vitrina") != "", "solo se compra una vez")
	g.inventory["vitrina"] = 1
	assert(g.slot_list().size() == 16 and F.of_slot(first + 3).id == "vitrina" and F.of_slot(first + 4).is_empty())
	assert(g.slot_temp(first) == 26.0 and g.slot_temp(0) == g.house_temp())
	g.manta_on = true; g.inventory["manta"] = 1
	g.inventory["mesa_auxiliar"] = 1
	assert(is_equal_approx(g.slot_temp(F.first_slot("mesa_auxiliar")), g.house_temp() - 5.0), "la manta solo calienta el escritorio")
	assert(F.slot_transform(F.first_slot("mesa_auxiliar")).basis.z.x < -0.9, "la mesa de la pared derecha mira hacia el centro")
	g.inventory.erase("vitrina"); g.inventory.erase("mesa_auxiliar"); g.inventory.erase("manta")
	g.orders.clear(); g.money = g.START_MONEY + 15.0

	# Alados: una colonia grande en su época los cría; soltarlos cierra el ciclo
	var c := Colony.new_tube(0, "tubo_20", "media", "apretado")
	c.species = "lasius_niger"; c.queen = "viva"; c.fertile = true; c.workers = 70; c.laid = 15
	c.home = "yeso"; c.water_left = 999.0; c.water_total = 999.0
	var ev := Colony.step(c, 1.0, 22.0, false, 7, 500)
	assert(c.alates == 7 and ev[0].contains("alados"), "70 obreras → 7 alados")
	Colony.step(c, 1.0, 22.0, false, 7, 501)
	assert(c.alates == 7, "una vez por temporada")
	ev = Colony.step(c, 1.0, 22.0, false, 8, 540)
	assert(c.alates == 0 and ev.any(func(e): return "sin volar" in e), "si no los sueltas, mueren")
	c.alates = 5; c.alates_day = g.abs_day(); c.slot = 1
	g.colonies.append(c)
	assert(g.release_alates(1) == "" and g.flight_boost.lasius_niger == g.abs_day() + 1 and g.stats.flights == 1)
	g.check_missions()
	assert("vuelo" in g.missions_done)

	# Guardar y cargar la progresión
	g.save_game()
	var saved := g.missions_done.duplicate()
	g.new_game()
	g.load_game()
	assert(g.missions_done == saved and g.stats.flights == 1 and g.has_item("estante_extra"))

	# Equilibrio: un año cuidando bien una reina de Lasius capturada en julio
	var col := Colony.new_tube(0, "tubo_16", "media", "apretado")
	col.species = "lasius_niger"; col.queen = "viva"; col.fertile = true
	var day_of_year := 186
	var first_worker := -1
	var moved := false
	for d in 365:
		var m := _month(day_of_year)
		col.hibernating = m in [12, 1, 2]
		if d % 3 == 0 and not col.hibernating:
			Colony.feed(col, "miel"); Colony.feed(col, "grillos"); Colony.clean(col)
		if col.home == "tubo" and col.water_left < 10.0:
			col.water_left = col.water_total # mudanza a tubo nuevo
		if not moved and col.workers >= 20:
			Colony.connect_nest(col, "yeso"); moved = true
		if col.home != "tubo" or col.moving != "":
			Colony.water_nest(col)
		for h in 24:
			Colony.step(col, 1.0, 8.0 if col.hibernating else 23.0, false, m, d)
		if col.workers > 0 and first_worker < 0:
			first_worker = d
		day_of_year = day_of_year % 365 + 1
		if day_of_year == 60:
			Colony.end_winter(col)
	print("Un año de Lasius bien cuidada: primera obrera el día %d, %d obreras, en %s, alados %d, fertilidad %.1f" % [
		first_worker, col.workers, col.home, col.alates, col.fertility])
	assert(col.queen == "viva" and col.home == "yeso" and col.fertility == 1.0)
	assert(first_worker > 30 and first_worker < 70, "primera obrera en 1-2 meses")
	assert(col.workers >= 60 and col.workers <= 300, "al año, entre 60 y 300 obreras")

	# Menú y sonido
	var menu = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	Sfx.play("exito"); Sfx.set_ambience(true, false)
	assert(Sfx.rain.playing and not Sfx.birds.playing)

	# Introducción y tutorial guiado
	menu._new()
	for k in menu.INTRO.size() - 1:
		menu._next_page()
	assert(menu.page == menu.INTRO.size() - 1)
	g.new_game(); g.tutorial = 0
	var said := []
	g.mission_done.connect(func(t): said.append(t))
	g.check_tutorial()
	assert(g.tutorial == 0, "no avanza sin hacer nada")
	g.tut("andar"); g.tut("lupa"); g.check_tutorial()
	assert(g.tutorial == 2 and said.size() == 2, "dos pasos, dos avisos")
	g.save_game(); g.tutorial = 7; g.load_game()
	assert(g.tutorial == 2 and "lupa" in g.tut_flags, "se guarda")
	g.tut("levantar"); g.add_capture("lasius_niger", "obrera"); g.tut("enciclopedia")
	for id in ["tubo_16", "algodon", "agua"]:
		g.buy(id)
	g.time_scale = 5.0
	g.check_tutorial()
	assert(g.tutorial == 7, "hasta 've a casa'")
	g.tut("casa"); g.stats.tubes = 1; g.tut("diario"); g.check_tutorial()
	assert(g.tutorial == -1 and said[-1].begins_with("¡Tutorial completado"))
	var n: int = g.tut_flags.size()
	g.tut("nuevo")
	assert(g.tut_flags.size() == n, "sin tutorial no apunta nada")
	# Mercado (fase 3): precio por especie, obreras, salud y hormiguero; venta solo con el puesto abierto
	var Col = preload("res://scripts/colony.gd")
	var mk := func(sp: String, w: int) -> Dictionary:
		var k := Col.new_tube(0, "tubo_16", "media", "apretado")
		k.species = sp; k.queen = "viva"; k.workers = w; k.sugar = 0.5
		return k
	var common: Dictionary = mk.call("lasius_niger", 30)
	assert(g.colony_price(mk.call("crematogaster_scutellaris", 30)).total > g.colony_price(common).total, "las raras valen más")
	assert(g.colony_price(mk.call("lasius_niger", 90)).total > g.colony_price(common).total, "más obreras, más precio")
	var sick: Dictionary = mk.call("lasius_niger", 30)
	sick.mold = 0.8; sick.mites = true
	assert(g.colony_price(sick).total < g.colony_price(common).total * 0.6, "enferma vale menos")
	var nested: Dictionary = mk.call("lasius_niger", 30)
	nested.home = "yeso"
	assert(g.colony_price(nested).total > g.colony_price(common).total, "instalada en hormiguero vale más")
	g.colonies = [nested]
	g.hour = 22.0
	assert(g.sell_colony(0).begins_with("El mercado está cerrado"))
	g.hour = 11.0
	var m0: float = g.money
	var yeso: int = int(g.inventory.get("hormiguero_yeso", 0))
	var price: float = g.colony_price(nested).total
	g.check_missions() # que no cuenten aquí otras misiones pendientes de antes
	m0 = g.money
	assert(g.sell_colony(0) == "" and g.colonies.is_empty() and is_equal_approx(g.money, m0 + price + 10.0), "cobras, más 10 € de la misión")
	assert(int(g.inventory.get("hormiguero_yeso", 0)) == yeso + 1 and "vender" in g.missions_done, "el hormiguero te lo quedas")
	# Encargos (fase 4)
	var R = preload("res://data/requests.gd")
	g.reputation = 0; g.requests = []; g.offers_day = -1
	g.refresh_offers()
	assert(not g.offers.is_empty() and g.offers.all(func(o): return g.species(o.species).rarity == "Común"), "al principio solo comunes")
	var first_offers: Array = g.offers.duplicate(true)
	g.refresh_offers()
	assert(g.offers == first_offers, "no cambian hasta dentro de 3 días")
	var q_req := {"who": "Aurelio", "kind": "reina", "species": "lasius_niger", "days": 10, "workers": 0, "text": "x", "money": 15.0, "rep": 3}
	var c_req := {"who": "Don Ramón", "kind": "colonia", "species": "lasius_niger", "days": 10, "workers": 30, "text": "x", "money": 50.0, "rep": 6}
	g.offers = [q_req, c_req, q_req.duplicate(), c_req.duplicate()]
	assert(g.accept_request(0) == "" and g.accept_request(0) == "" and g.accept_request(0) == "")
	assert(g.accept_request(0).begins_with("Ya tienes 3"), "máximo 3 a la vez")
	assert(g.deliver_request(0).begins_with("No llevas"), "sin reina no se entrega")
	g.captured = [{"species": "lasius_niger", "caste": "reina", "day": 1}]
	var m1: float = g.money
	g.check_missions()
	m1 = g.money
	assert(g.deliver_request(0) == "" and g.captured.is_empty() and g.reputation == 3 and is_equal_approx(g.money, m1 + 15.0 + 15.0), "reina entregada (+misión)")
	var big: Dictionary = mk.call("lasius_niger", 40)
	big.home = "yeso"
	g.colonies = [big]
	var yeso2: int = int(g.inventory.get("hormiguero_yeso", 0))
	assert(R.source(g, g.requests[0]).has("slot") and g.deliver_request(0) == "" and g.colonies.is_empty(), "colonia entregada")
	assert(g.reputation == 9 and int(g.inventory.get("hormiguero_yeso", 0)) == yeso2 + 1)
	g.requests[0].due = g.abs_day() - 1
	g._requests_day()
	assert(g.requests.is_empty() and g.reputation == 7, "plazo pasado: se pierde y −2")
	g.reputation = 50
	g.offers_day = -100
	var seen := {}
	for d in 30: # con fama alta ya piden especies raras
		g.offers_day = -100; g.day += 1
		g.refresh_offers()
		for o in g.offers:
			seen[g.species(o.species).rarity] = true
	assert(seen.has("Rara") or seen.has("Poco común"), "con fama piden especies más raras")
	assert(R.title(50) == "Criador experto")
	g.save_game(); g.reputation = 0; g.load_game()
	assert(g.reputation == 50, "la reputación se guarda")
	# Economía viva (fase 5): demanda, comprar colonias y subasta del sábado
	g.colonies = []; g.money = 1000.0; g.reputation = 0; g.demand = {}; g.hour = 11.0
	g.day = 105 # abril: Lasius niger vuela en verano, así que ahora escasea y se paga más
	assert(is_equal_approx(g.demand_of("lasius_niger"), g.ECON.DEMAND_OFF_SEASON), "fuera de temporada, demanda alta")
	var lasius: Dictionary = mk.call("lasius_niger", 30)
	var p_high: float = g.colony_price(lasius).total
	g.colonies = [lasius]
	assert(g.sell_colony(0) == "")
	assert(is_equal_approx(g.demand_of("lasius_niger"), g.ECON.DEMAND_OFF_SEASON - g.ECON.SALE_DROP), "vender la hunde")
	assert(g.colony_price(mk.call("lasius_niger", 30)).total < p_high, "con menos demanda pagan menos")
	var before: float = g.demand_of("lasius_niger")
	g._economy_day()
	assert(g.demand_of("lasius_niger") > before - 0.05, "luego se recupera poco a poco")
	g.stock_day = -1; g.refresh_stock()
	assert(g.stock.size() == g.ECON.STOCK_SIZE)
	g.stock = [{"species": "crematogaster_scutellaris", "workers": 12, "brood": 5, "seller": "Tomás"},
		{"species": "lasius_niger", "workers": 20, "brood": 6, "seller": "Lucía"}]
	assert(g.buy_colony(0).begins_with("Es una especie rara"), "las raras piden fama")
	var cost: float = g.buy_price(g.stock[1])
	assert(cost > g.lot_value(g.stock[1]), "comprar cuesta más que vender")
	g.check_missions(); var m_buy: float = g.money
	var done0: Array = g.missions_done.duplicate()
	assert(g.buy_colony(1) == "" and g.colonies.size() == 1, "comprada")
	var bought: Dictionary = g.colonies[0]
	assert(bought.queen == "viva" and bought.fertile and bought.workers == 20 and bought.brood.size() == 6 and int(bought.slot) == 0, "llega con obreras al hueco libre")
	var rewards := 0.0 # la colonia comprada puede cumplir otras misiones (trae huevos)
	for m in preload("res://data/missions.gd").MISSIONS:
		if m.id in g.missions_done and m.id not in done0:
			rewards += m.reward
	assert(is_equal_approx(g.money, m_buy - cost + rewards) and "comprar" in g.missions_done, "pagas, y misión cumplida")
	g.auction = {}; g.day = 105; g.refresh_auction()
	assert(g.weekday_name() == "domingo" and not g.auction_live() and g.bid_auction().begins_with("La subasta es los sábados"))
	g.day = int(g.auction.day)
	assert(g.weekday_name() == "sábado" and g.auction_live(), "el sábado se puja")
	g.auction.rivals = [60.0, 0.0, 0.0] # Don Ramón pagaría hasta 60 €
	g.auction.bid = 40.0; g.auction.leader = ""
	assert(g.bid_auction() == "" and g.auction.leader == "Don Ramón" and g.auction.bid > 40.0, "Don Ramón te supera")
	while g.auction.leader != "tú":
		assert(g.bid_auction() == "")
	assert(g.auction.won and g.auction.bid <= 60.0 + g.ECON.bid_step(60.0) and g.colonies.size() == 2, "al final te la llevas")
	assert(g.stats.auctions == 1 and "subasta" in g.missions_done)
	var w0: int = g.auction.week
	g.refresh_auction()
	assert(g.auction.week == w0 and g.auction.done, "no se repite esa semana")
	g.save_game(); g.auction = {}; g.demand = {}
	assert(g.load_game() and g.auction.won and g.demand.has("lasius_niger"), "se guarda")
	# Cruces (fase 1): puntos de cría por vender y por encargos; las recetas se desvelan al conocer a los padres
	var H = preload("res://data/hybrids.gd")
	g.breed_points = 0; g.hybrids_bred = []; g.hour = 11.0
	var rare: Dictionary = mk.call("crematogaster_scutellaris", 20)
	var orphan: Dictionary = mk.call("lasius_niger", 10)
	rare.slot = 7; orphan.slot = 8; orphan.queen = "muerta"
	g.colonies = [rare, orphan]
	assert(g.sell_colony(7) == "" and g.breed_points == H.POINTS_SALE["Rara"], "vender una rara da 4")
	assert(g.sell_colony(8) == "" and g.breed_points == H.POINTS_SALE["Rara"], "sin reina no da puntos")
	g.requests = [{"who": "Lucía", "species": "lasius_niger", "kind": "reina", "money": 5, "rep": 3, "due": g.abs_day() + 5, "days": 5}]
	g.captured = [{"species": "lasius_niger", "caste": "reina", "day": g.abs_day()}]
	assert(g.deliver_request(0) == "" and g.breed_points == H.POINTS_SALE["Rara"] + 1, "un encargo da puntos")
	var cobalt: Dictionary = H.of("tetralasius_cobaltus")
	g.discovered = {"lasius_niger": ["reina"]}
	assert(not g.recipe_known(cobalt), "falta conocer la Tetramorium")
	g.discovered["tetramorium"] = ["obrera"]
	assert(g.recipe_known(cobalt) and not g.recipe_known(H.of("aquaformica_glacialis")), "los de 2.ª generación piden híbridos")
	assert(H.HYBRIDS.size() == 10 and H.HYBRIDS.all(func(h): return h.parents.all(func(id): return not g.species(id).is_empty() or not H.of(id).is_empty())), "10 especies con padres que existen")
	g.save_game(); g.breed_points = 0
	assert(g.load_game() and g.breed_points == H.POINTS_SALE["Rara"] + 1, "los puntos se guardan")
	# Mesa de cruces (cruces, fase 2): requisitos, cruce que tarda días, sale bien o mal y la reina va a un tubo
	g.inventory.erase("mesa_cruces"); g.cross = {}; g.breed_points = 20
	g.discovered = {"lasius_niger": ["reina"], "tetramorium": ["obrera"]}
	assert(g.cross_problem(cobalt).begins_with("Necesitas la mesa"))
	g.inventory["mesa_cruces"] = 1
	var la: Dictionary = mk.call("lasius_niger", 30)
	var te: Dictionary = mk.call("tetramorium", 10)
	la.slot = 0; te.slot = 1
	g.colonies = [la, te]
	assert(g.cross_problem(cobalt).begins_with("Te falta una colonia de Tetramorium"), "padres con pocas obreras no valen")
	te.workers = 20
	g.breed_points = 3
	assert(g.cross_problem(cobalt).begins_with("Te faltan 3 puntos"))
	var outcomes := {}
	for attempt in 40: # la suerte depende del día en que empiezas: prueba hasta ver los dos resultados
		g.cross = {}; g.breed_points = 6; la.workers = 30; te.workers = 20
		g.day = 120 + attempt
		assert(g.start_cross("tetralasius_cobaltus") == "" and g.breed_points == 0 and la.workers == 25, "gasta puntos y muestra")
		assert(g.start_cross("tetralasius_cobaltus").begins_with("La mesa ya está ocupada"))
		g._cross_day()
		assert(not g.cross.get("ready", false) and not g.cross.is_empty(), "tarda días")
		g.day += H.days(cobalt)
		g._cross_day()
		var ok: bool = g.cross.get("ready", false)
		if not ok:
			assert(g.cross.is_empty() and g.breed_points == 3, "si falla, devuelven la mitad")
		outcomes[ok] = true
		if outcomes.size() == 2:
			break
	assert(outcomes.size() == 2, "a veces sale y a veces no")
	if not g.cross.get("ready", false): # deja una reina lista para meterla
		g.hybrids_bred.append("tetralasius_cobaltus")
		g.cross = {"id": "tetralasius_cobaltus", "start": g.abs_day(), "days": 3, "ready": true}
	assert("tetralasius_cobaltus" in g.hybrids_bred)
	assert(g.place_hybrid(0).begins_with("Necesitas un tubo"), "el hueco 0 ya tiene colonia")
	g.colonies.append(Col.new_tube(2, "tubo_16", "media", "apretado"))
	assert(g.empty_tubes() == [2] and g.place_hybrid(2) == "" and g.cross.is_empty())
	var hyb: Dictionary = g.colony_at(2)
	assert(hyb.queen == "viva" and g.species(hyb.species).name == "Tetralasius cobaltus" and g.species(hyb.species).rarity == "Híbrida")
	for i in 30:
		Col.step(hyb, 24.0, 25.0)
	assert(hyb.queen == "viva" and hyb.laid > 0, "la híbrida pone huevos como las demás")
	assert(g.colony_price(hyb).total > 0.0 and g.species("lasius_niger").rarity == "Común")
	# Híbridas en el mundo (cruces, fase 3): cada ventaja hace algo de verdad
	var twin := func(sp: String) -> Dictionary:
		var k := Col.new_tube(0, "tubo_20", "media", "apretado")
		k.species = sp; k.queen = "viva"; k.fertile = true; k.workers = 20; k.age_h = 24.0 * 70.0
		return k
	var calm_h: Dictionary = twin.call("tetralasius_cobaltus"); var calm_n: Dictionary = twin.call("lasius_niger")
	calm_h.stress = 0.8; calm_n.stress = 0.8
	Col.step(calm_h, 48.0, 22.0); Col.step(calm_n, 48.0, 22.0)
	assert(calm_h.stress < calm_n.stress, "Tetralasius se calma antes")
	var dark_h: Dictionary = twin.call("noctiformica_aurora"); var dark_n: Dictionary = twin.call("camponotus")
	Col.step(dark_h, 24.0, 22.0, true); Col.step(dark_n, 24.0, 22.0, true)
	assert(dark_h.stress == 0.0 and dark_n.stress > 0.0, "a Noctiformica no le molesta el flexo")
	var mold_h: Dictionary = twin.call("crematomorium_ambar"); var mold_n: Dictionary = twin.call("crematogaster_scutellaris")
	for k in [mold_h, mold_n]:
		k.cotton = "flojo"; k.sugar = 0.0
		Col.step(k, 24.0 * 5, 22.0)
	assert(mold_h.mold < mold_n.mold * 0.5, "al Crematomorium casi no le sale moho")
	var mite_h: Dictionary = twin.call("pyrocrema_infernalis"); var mite_n: Dictionary = twin.call("messor_barbarus")
	for k in [mite_h, mite_n]:
		k.leftover = 5.0
		for i in 40:
			Col.step(k, 24.0, 22.0)
			k.sugar = 0.0; k.protein = 0.0
	assert(not mite_h.mites and mite_n.mites, "a Pyrocrema no le salen ácaros")
	var fast_h: Dictionary = twin.call("lasidole_menta"); var fast_n: Dictionary = twin.call("lasius_niger")
	for k in [fast_h, fast_n]:
		k.brood = [{"s": "huevo", "p": 0.0}]
		Col.step(k, 24.0 * 5, 25.0)
	assert(fast_h.brood[0].p > fast_n.brood[0].p * 1.2, "la cría de Lasidole va más rápido")
	var hardy_h: Dictionary = twin.call("camponius_violaceus"); var hardy_n: Dictionary = twin.call("camponotus")
	for k in [hardy_h, hardy_n]:
		k.sugar = 1.0
		Col.step(k, 24.0 * 10, 22.0)
	assert(hardy_h.workers > hardy_n.workers, "Camponius aguanta más el hambre")
	var seed_h: Dictionary = twin.call("messidole_rubina")
	assert(Col.feed(seed_h, "semillas") == "" and Col.feed(twin.call("lasius_niger"), "semillas") != "", "Messidole come semillas")
	assert(g.species("messidole_rubina").poly.caste == "soldado", "y cría soldados")
	var cold_h: Dictionary = twin.call("aquaformica_glacialis")
	Col.step(cold_h, 24.0 * 10, 18.0, false, 12)
	assert(cold_h.hib_days >= 9.9, "Aquaformica hiberna en el estante")
	g.day = 105; g.demand = {}
	var prism_p: float = g.colony_price(twin.call("formica_prismatica")).total
	var cobalt_p: float = g.colony_price(twin.call("tetralasius_cobaltus")).total
	assert(prism_p > cobalt_p * 2.5, "la prismática vale mucho más")
	var sol_spring: float = g.colony_price(twin.call("messonotus_solaris")).total
	g.day = 200 # julio
	assert(g.colony_price(twin.call("messonotus_solaris")).total > sol_spring * 1.6, "Messonotus vale el doble en verano")
	var Tex = preload("res://scripts/tex.gd")
	var pr: Dictionary = g.species("formica_prismatica")
	assert(Tex.chitin_fx(pr.colors[0], pr.shine, pr.glow, pr.prism) is ShaderMaterial, "la prismática es iridiscente")
	var gl: Dictionary = g.species("aquaformica_glacialis")
	assert((Tex.chitin_fx(gl.colors[0], gl.shine, gl.glow, gl.prism) as StandardMaterial3D).emission_enabled, "la glacialis brilla de noche")
	# Economía y final de los cruces (fase 4)
	var R2 = preload("res://data/requests.gd")
	g.hybrids_bred = []; g.offers_day = -1; g.requests = []
	var saw_hybrid := false
	for k in 30:
		g.day = 130 + k; g.offers_day = -1; g.refresh_offers()
		saw_hybrid = saw_hybrid or g.offers.any(func(o): return o.get("hybrid", false))
	assert(not saw_hybrid, "sin híbridas criadas no te piden ninguna")
	g.hybrids_bred = ["tetralasius_cobaltus"]
	var hyb_offer := {}
	for k in 30:
		g.day = 130 + k; g.offers_day = -1; g.refresh_offers()
		for o in g.offers:
			if o.get("hybrid", false):
				hyb_offer = o
	assert(not hyb_offer.is_empty() and hyb_offer.species == "tetralasius_cobaltus" and hyb_offer.money > 150.0, "con híbridas, los coleccionistas te las piden")
	var hc: Dictionary = twin.call("tetralasius_cobaltus")
	hc.workers = int(hyb_offer.workers) + 5; hc.slot = 3
	g.colonies = [hc]
	var r_hyb: Dictionary = hyb_offer.duplicate(); r_hyb.due = g.abs_day() + 10
	g.requests = [r_hyb]
	var pts0: int = g.breed_points
	assert(g.deliver_request(0) == "" and g.colonies.is_empty() and g.breed_points >= pts0 + 6, "entregarla da mucho")
	g.demand["tetralasius_cobaltus"] = 0.6
	g._economy_day()
	assert(g.demand_of("tetralasius_cobaltus") > 0.6, "la demanda de las híbridas también se recupera")
	var weeks_hyb := 0
	for wk in 40:
		g.auction = {}; g.day = 1 + wk * 7; g.refresh_auction()
		if g.auction.species == "tetralasius_cobaltus":
			weeks_hyb += 1
	assert(weeks_hyb > 3 and weeks_hyb < 30, "a veces se subasta una híbrida que conoces: %d" % weeks_hyb)
	g.hybrids_bred = []; g.missions_done.erase("hibrido"); g.missions_done.erase("prismatica")
	var won := [0]
	var on_won := func(): won[0] += 1
	g.game_won.connect(on_won)
	var got := false
	for k in 40: # la prismática sale el 30 % de las veces
		g.cross = {"id": "formica_prismatica", "start": 300 + k, "days": 7}
		g.day = 300 + k + 7
		g._cross_day()
		if g.cross.get("ready", false):
			got = true
			break
	assert(got and won[0] == 1 and "prismatica" in g.missions_done and "hibrido" in g.missions_done, "criar la prismática es el final")
	g.cross = {"id": "formica_prismatica", "start": 300, "days": 7, "ready": false}
	g.hybrids_bred = ["formica_prismatica"]
	g.game_won.disconnect(on_won)
	print("OK progresión")
	get_tree().quit()


func _month(doy: int) -> int:
	var days := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	for m in 12:
		if doy <= days[m]:
			return m + 1
		doy -= days[m]
	return 12
