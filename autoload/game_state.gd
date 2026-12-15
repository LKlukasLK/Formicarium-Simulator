extends Node
## Estado del juego: fecha, tiempo atmosférico, colección, dinero, tienda y guardado.

signal day_changed(day: int)
signal order_arrived(names: Array) # pedidos de la tienda que llegan hoy
signal colony_event(text: String) # avisos de los tubos (primer huevo, moho...)
signal mission_done(text: String)
signal game_won # has criado la Formica prismatica (final de los cruces)

enum Weather { SOLEADO, NUBLADO, LLUVIA, VIENTO, CALOR }
const WEATHER_NAMES := ["Soleado", "Nublado", "Lluvia", "Viento", "Calor"]
const MONTH_NAMES := ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio",
	"agosto", "septiembre", "octubre", "noviembre", "diciembre"]
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
# Por mes: [temperatura media °C, probabilidad de lluvia]
const CLIMATE := [[10, 0.35], [11, 0.30], [14, 0.30], [16, 0.30], [20, 0.20], [24, 0.10],
	[27, 0.05], [27, 0.05], [23, 0.15], [18, 0.30], [13, 0.35], [10, 0.40]]
var save_path := "user://partida.json" # las pruebas usan otro archivo

var seconds_per_day := 600.0 # 1 día de juego = 10 minutos reales
var time_scale := 1.0
var paused := false
var autosave := false # lo enciende el menú al empezar a jugar (las pruebas no guardan)
var world_seed := 0
var year := 1
var day := 105 # día del año (1-365); 105 = 15 de abril
var hour := 8.0

var weather: Weather
var base_temp: float
var humidity: float
var rained_yesterday := false

# Colección (fase 4)
var botes_max := 5 # botes de captura que llevas (el pack de la tienda suma 5)
var captured: Array = [] # [{"species": id, "caste": casta, "day": día total}]
var discovered: Dictionary = {} # id de especie → castas vistas al capturar
var last_reward := 0.0 # dinero ganado en la última captura (por descubrir especie)

# Dinero y tienda (fase 5)
const SHOP := preload("res://data/shop.gd").CATALOG
const SPECIES := preload("res://data/species.gd").SPECIES
const START_MONEY := 40.0
const RARITY_MULT := {"Común": 1.0, "Poco común": 2.0, "Rara": 5.0, "Híbrida": 10.0}
var money := START_MONEY
var inventory: Dictionary = {} # id de artículo → cantidad
var orders: Array = [] # [{"id": artículo, "arrives": día total de llegada}]

# Tubos en casa (fase 6)
const Colony := preload("res://scripts/colony.gd")
const FURNITURE := preload("res://data/furniture.gd")
const MAX_SLOTS := 26 # 6 en el estante + 6 en la balda extra + los muebles (ver data/furniture.gd)
var colonies: Array = [] # un Dictionary por tubo montado (ver colony.gd)
var _last_tick := 0 # última hora de juego simulada
var lamp_on := true # flexo del escritorio: estresa a los tubos destapados
var manta_on := true # manta térmica (si la tienes): +5 °C
const FOOD := ["miel", "grillos", "semillas"] # cada compra trae 5 tomas

# Progresión (fase 10)
const MISSIONS := preload("res://data/missions.gd")
const TUT := preload("res://data/tutorial.gd")
const TUTORIAL := TUT.STEPS
var tutorial := -1 # paso del tutorial guiado; -1 = sin tutorial o terminado
const DIALOGUES := preload("res://data/dialogues.gd")
var friends := {} # vecino → {"level": amistad 0-5, "day": último día que subió, "gift": regalo ya dado}
const REQUESTS := preload("res://data/requests.gd")
var reputation := 0 # fama de criador: sube al cumplir encargos, baja si se te pasa el plazo
var requests: Array = [] # encargos aceptados: los de REQUESTS.make_offers + "due" (día límite)
var offers: Array = [] # encargos en el tablón de la plaza
var offers_day := -1 # día en que se pusieron (se renuevan cada 3 días)
var tut_flags: Array = [] # cosas que ya has hecho en el tutorial (ver data/tutorial.gd)
const ECON := preload("res://data/economy.gd")
var demand := {} # especie → lo que piden los compradores (baja si vendes mucho la misma especie)
var stock: Array = [] # colonias de otros criadores a la venta en el puesto de Rosa
var stock_day := -1
var auction := {} # subasta de la semana (ver refresh_auction)
const HYBRIDS := preload("res://data/hybrids.gd")
var breed_points := 0 # puntos de cría: para cruzar especies (se ganan vendiendo y con encargos)
var hybrids_bred: Array = [] # especies híbridas que ya has conseguido criar
var cross := {} # cruce en la mesa: {"id", "start", "days"}; "ready" cuando la reina híbrida ya ha nacido
var stats := {"captures": 0, "queens": 0, "tubes": 0, "hib_ok": 0, "flights": 0, "sold": 0, "requests": 0, "bought": 0, "auctions": 0}
var missions_done: Array = []
var tracked := "" # misión elegida en el diario [J] para verla en pantalla; "" = la siguiente sin hacer
var flight_boost: Dictionary = {} # especie → día total en que caen las reinas de tus alados


func _ready() -> void:
	if world_seed == 0:
		world_seed = randi()
	_roll_weather()
	_last_tick = int(total_hours())


func _process(delta: float) -> void:
	check_tutorial()
	if paused:
		return
	hour += delta * time_scale * 24.0 / seconds_per_day
	while hour >= 24.0:
		hour -= 24.0
		_next_day()
	# los tubos avanzan hora a hora estés donde estés
	while _last_tick < int(total_hours()):
		_last_tick += 1
		tick_colonies(1.0)
		check_missions()


## Partida nueva desde cero.
func new_game() -> void:
	world_seed = randi()
	year = 1; day = 105; hour = 8.0; time_scale = 1.0; paused = false
	rained_yesterday = false
	captured = []; discovered = {}; botes_max = 5
	money = START_MONEY; inventory = {}; orders = []
	colonies = []; lamp_on = true; manta_on = true
	stats = {"captures": 0, "queens": 0, "tubes": 0, "hib_ok": 0, "flights": 0, "sold": 0, "requests": 0, "bought": 0, "auctions": 0}
	missions_done = []; flight_boost = {}; tracked = ""
	tutorial = -1; tut_flags = [] # el menú lo enciende si eliges jugar con tutorial
	friends = {}
	reputation = 0; requests = []; offers = []; offers_day = -1
	demand = {}; stock = []; stock_day = -1; auction = {}
	breed_points = 0; hybrids_bred = []; cross = {}
	_roll_weather()
	_last_tick = int(total_hours())


## ¿Puedes usar este hueco? El escritorio siempre; la balda y los muebles, si los tienes.
func has_slot(slot: int) -> bool:
	if slot >= 0 and slot < 6:
		return true
	if slot >= 6 and slot < FURNITURE.FIRST_SLOT:
		return has_item("estante_extra")
	var f := FURNITURE.of_slot(slot)
	return not f.is_empty() and has_item(f.id)


## Todos los huecos que puedes usar.
func slot_list() -> Array:
	return range(MAX_SLOTS).filter(has_slot)


## Temperatura de un hueco: la vitrina tiene la suya; la manta solo calienta el escritorio y la balda.
func slot_temp(slot: int) -> float:
	var f := FURNITURE.of_slot(slot)
	if f.has("temp"):
		return f.temp
	return house_temp() - (5.0 if not f.is_empty() and manta_active() else 0.0)


## Cobra las misiones recién cumplidas.
func check_missions() -> void:
	for m in MISSIONS.MISSIONS:
		if m.id not in missions_done and MISSIONS.is_done(m.id, self):
			missions_done.append(m.id)
			money += m.reward
			mission_done.emit("Misión cumplida: %s (+%d €)" % [m.text, m.reward])


## Hablas con un vecino: la amistad sube 1 la primera vez de cada día (hasta 5) y, al llegar al nivel
## de su regalo, te lo da (una vez). Devuelve el texto del regalo, o "".
func talk(who: String) -> String:
	var f: Dictionary = friends.get(who, {"level": 0, "day": -1, "gift": false})
	if int(f.day) != abs_day():
		f.day = abs_day()
		f.level = mini(int(f.level) + 1, DIALOGUES.MAX_FRIEND)
	friends[who] = f
	var gift: Dictionary = DIALOGUES.LINES.get(who, {}).get("gift", {})
	if gift.is_empty() or f.gift or int(f.level) < int(gift.level):
		return ""
	f.gift = true
	if gift.has("money"):
		money += float(gift.money)
	else:
		inventory[gift.item] = int(inventory.get(gift.item, 0)) + int(gift.qty)
	return gift.text


func friendship(who: String) -> int:
	return int(friends.get(who, {}).get("level", 0))


## Marca algo hecho en el tutorial (andar, lupa...).
func tut(flag: String) -> void:
	if tutorial >= 0 and flag not in tut_flags:
		tut_flags.append(flag)


## Avanza el tutorial por cada paso ya cumplido.
func check_tutorial() -> void:
	while tutorial >= 0 and TUT.is_done(TUTORIAL[tutorial].id, self):
		tutorial += 1
		if tutorial >= TUTORIAL.size():
			tutorial = -1
			mission_done.emit("¡Tutorial completado! Sigue el objetivo del diario [J]")
		else:
			mission_done.emit("Tutorial: ¡bien hecho! Siguiente paso: %s" % TUTORIAL[tutorial].text)


## Misión que sale en pantalla: la elegida en el diario si sigue sin hacer; si no, la primera sin hacer.
func objective_id() -> String:
	if tracked != "" and tracked not in missions_done:
		return tracked
	for m in MISSIONS.MISSIONS:
		if m.id not in missions_done:
			return m.id
	return ""


## Objetivo actual con su pista.
func objective() -> String:
	var id := objective_id()
	for m in MISSIONS.MISSIONS:
		if m.id == id:
			return "%s — %s" % [m.text, m.hint]
	return "¡Has completado todas las misiones!"

func tick_colonies(hours: float) -> void:
	for c in colonies:
		var t := Colony.HIBERNATION_TEMP if c.hibernating else slot_temp(int(c.slot))
		var lit := lamp_on and int(c.slot) < FURNITURE.FIRST_SLOT # el flexo solo alumbra el escritorio
		for e in Colony.step(c, hours, t, lit, month(), abs_day()):
			colony_event.emit(e)


## Temperatura del estante: la casa sigue un poco a la de fuera, hora a hora; la manta suma 5 °C.
func house_temp() -> float:
	return 20.0 + (temperature() - 18.0) * 0.3 + (5.0 if manta_active() else 0.0)


func manta_active() -> bool:
	return manta_on and has_item("manta")


## Llevar al cuarto frío (de octubre a marzo) o traerla de vuelta.
func toggle_hibernation(slot: int) -> String:
	var c := colony_at(slot)
	if c.get("queen", "") != "viva":
		return "No hay colonia"
	if not c.hibernating and month() not in [10, 11, 12, 1, 2, 3]:
		return "Solo se hiberna de octubre a marzo"
	c.hibernating = not c.hibernating
	return ""


func colony_at(slot: int) -> Dictionary:
	for c in colonies:
		if int(c.slot) == slot:
			return c
	return {}


func _use(id: String) -> void:
	inventory[id] = int(inventory.get(id, 0)) - 1
	if inventory[id] <= 0:
		inventory.erase(id)


## Monta un tubo en un hueco del estante. Gasta un tubo y algodón; el agua (garrafa) no se gasta.
func setup_tube(slot: int, tube_id: String, water: String, cotton: String) -> String:
	if not colony_at(slot).is_empty():
		return "Ese hueco ya tiene un tubo"
	var err := _check_materials(tube_id)
	if err != "":
		return err
	if not has_slot(slot):
		return "Ese hueco no existe"
	_use(tube_id)
	_use("algodon")
	colonies.append(Colony.new_tube(slot, tube_id, water, cotton))
	stats.tubes += 1
	return ""


func _check_materials(tube_id: String) -> String:
	for id in [tube_id, "algodon", "agua"]:
		for o in orders:
			if o.id == id and not has_item(id):
				var days := int(o.arrives) - abs_day()
				return "Tu pedido de %s aún no ha llegado (llega %s). Pulsa [+] para que pase el tiempo más rápido." % [
					item(id).name, "mañana" if days <= 1 else "en %d días" % days]
	if not has_item(tube_id):
		return "No tienes ese tubo (cómpralo en la tienda)"
	if not has_item("algodon"):
		return "Te falta algodón"
	if not has_item("agua"):
		return "Te falta agua"
	return ""


## Mete una reina de los botes en un tubo vacío.
func insert_queen(slot: int, capture_i: int) -> String:
	var c := colony_at(slot)
	if c.is_empty() or c.queen != "":
		return "Necesitas un tubo vacío"
	if capture_i < 0 or capture_i >= captured.size():
		return "No llevas esa hormiga"
	var cap: Dictionary = captured[capture_i]
	if cap.caste not in ["reina", "reina_alada"]:
		return "Solo una reina puede fundar una colonia"
	c.species = cap.species
	c.queen = "viva"
	# sin alas = ya se apareó; con alas, puede que no
	c.fertile = cap.caste == "reina" or randf() < 0.4
	captured.remove_at(capture_i)
	return ""


## Pasa la colonia a un tubo nuevo: agua llena y algodón limpio.
func rehouse(slot: int, tube_id: String, water: String, cotton: String) -> String:
	var c := colony_at(slot)
	if c.is_empty() or c.queen != "viva":
		return "No hay colonia que mudar"
	var err := _check_materials(tube_id)
	if err != "":
		return err
	_use(tube_id)
	_use("algodon")
	var fresh := Colony.new_tube(slot, tube_id, water, cotton)
	for k in ["tube", "water", "cotton", "water_left", "water_total", "mold", "dry_hours", "leftover", "mites", "mite_acc"]:
		c[k] = fresh[k]
	c.warned = c.warned.filter(func(w): return w not in ["seco", "moho", "acaros"])
	c.stress = minf(1.0, c.stress + 0.3) # la mudanza las altera
	return ""


## Dar de comer a un tubo; gasta una toma.
func feed(slot: int, food: String) -> String:
	if not has_item(food):
		return "No te queda %s (cómprala en la tienda)" % item(food).name.to_lower()
	var err := Colony.feed(colony_at(slot), food)
	if err == "":
		_use(food)
	return err


const NESTS := {"yeso": "hormiguero_yeso", "acrilico": "hormiguero_acrilico",
	"colgante": "hormiguero_colgante", "puentes": "hormiguero_puentes"}


## Conecta el tubo a un hormiguero que tengas; se gasta el hormiguero.
func connect_nest(slot: int, nest: String) -> String:
	if not has_item(NESTS[nest]):
		return "No tienes ese hormiguero (cómpralo en la tienda)"
	var err := Colony.connect_nest(colony_at(slot), nest)
	if err == "":
		_use(NESTS[nest])
	return err


func water_nest(slot: int) -> String:
	if not has_item("agua"):
		return "Te falta agua"
	return Colony.water_nest(colony_at(slot))


## Suelta los alados de una colonia en el jardín: mañana caen reinas de su especie (cierra el ciclo).
func release_alates(slot: int) -> String:
	var c := colony_at(slot)
	if c.is_empty() or c.alates <= 0:
		return "No hay alados que soltar"
	c.alates = 0
	stats.flights += 1
	flight_boost[c.species] = abs_day() + 1
	return ""


## Suelta un bicho vivo comprado en la zona de forrajeo del hormiguero.
func release_bug(slot: int, kind: String) -> String:
	if not has_item(kind):
		return "No te queda: %s (cómpralo en la tienda)" % item(kind).name.to_lower()
	var err := Colony.add_bug(colony_at(slot), kind)
	if err == "":
		_use(kind)
	return err


## Pone el bebedero (gasta uno) o rellena el que ya hay (gratis).
func fill_dish(slot: int) -> String:
	var c := colony_at(slot)
	var new: bool = c.get("dish", -1.0) < 0.0
	if new and not has_item("bebedero"):
		return "No tienes bebedero (cómpralo en la tienda)"
	var err := Colony.fill_dish(c)
	if err == "" and new:
		_use("bebedero")
	return err


func clean_leftovers(slot: int) -> void:
	Colony.clean(colony_at(slot))


func toggle_cover(slot: int) -> void:
	var c := colony_at(slot)
	c.covered = not c.covered


## Mirar un tubo de cerca con la lupa lo estresa (por segundos reales).
func disturb(slot: int, seconds: float) -> void:
	var c := colony_at(slot)
	if c.get("queen", "") == "viva" and not c.covered:
		c.stress = minf(1.0, c.stress + seconds * 0.004)


# ---------------------------------------------------------------- mercado (fase 3)

const RARITY_VALUE := {"Común": 12.0, "Poco común": 30.0, "Rara": 70.0, "Híbrida": 120.0} # lo que vale una reina sana con su cría
const MARKET_HOURS := [8.0, 20.0] # el puesto de Rosa abre de 8 a 20 h


## Cuánto te pagan por una colonia, y por qué: especie, obreras, cría, hormiguero, salud y el día.
func colony_price(c: Dictionary) -> Dictionary:
	var sp := species(c.species)
	if sp.is_empty():
		return {"total": 0.0}
	if c.queen != "viva": # sin reina solo quedan obreras que se irán muriendo
		return {"total": snappedf(c.workers * 0.1, 0.5), "queenless": true}
	var base: float = RARITY_VALUE.get(sp.rarity, 12.0)
	var p := {"base": base, "workers": c.workers * base / 40.0,
		"brood": base * 0.1 * minf(c.brood.size(), 10) / 10.0,
		"nest": item(NESTS[c.home]).price * 0.25 if NESTS.has(c.home) else 0.0}
	var health: float = 1.0 - 0.5 * c.stress - 0.6 * c.mold - (0.3 if c.mites else 0.0) - (0.15 if c.sugar >= 1.0 and c.workers > 0 else 0.0)
	p.health = clampf(health, 0.25, 1.0)
	var r := RandomNumberGenerator.new() # cada día los compradores están algo más o menos animados
	r.seed = hash([abs_day(), c.species])
	p.demand = demand_of(c.species) * r.randf_range(0.95, 1.05)
	var fx: Dictionary = sp.get("effect", {}) # híbridas: algunas valen más (siempre o en verano)
	p.special = float(fx.get("value", 1.0)) * (float(fx.get("summer_value", 1.0)) if season() == "Verano" else 1.0)
	p.total = snappedf((p.base + p.workers + p.brood + p.nest) * p.health * p.demand * p.special, 0.5)
	return p


# ---------------------------------------------------------------- encargos (fase 4)

## El tablón se renueva cada 3 días (sin repetir lo que ya has aceptado).
func refresh_offers() -> void:
	if offers_day >= 0 and abs_day() - offers_day < 3:
		return
	offers_day = abs_day()
	offers = REQUESTS.make_offers(self, 4).filter(func(o): return not requests.any(
		func(r): return r.who == o.who and r.species == o.species))


func accept_request(i: int) -> String:
	if i < 0 or i >= offers.size():
		return "Ese encargo ya no está"
	if requests.size() >= REQUESTS.MAX_ACTIVE:
		return "Ya tienes %d encargos a la vez. Cumple alguno primero." % REQUESTS.MAX_ACTIVE
	var r: Dictionary = offers[i].duplicate()
	r.due = abs_day() + int(r.days)
	requests.append(r)
	offers.remove_at(i)
	return ""


## Entregas lo que te pidió un vecino: cobras, ganas reputación y se lleva la reina o la colonia.
func deliver_request(i: int) -> String:
	var r: Dictionary = requests[i]
	var src: Dictionary = REQUESTS.source(self, r)
	if src.is_empty():
		return "Todavía no tienes lo que te pidió" if r.kind != "reina" else "No llevas ninguna reina sin alas de esa especie en los botes"
	if src.has("capture"):
		captured.remove_at(src.capture)
	else:
		var c := colony_at(src.slot)
		if NESTS.has(c.home): # el hormiguero te lo quedas
			inventory[NESTS[c.home]] = int(inventory.get(NESTS[c.home], 0)) + 1
		colonies.erase(c)
	money += float(r.money)
	reputation += int(r.rep)
	_earn_points(maxi(1, int(r.rep) / HYBRIDS.POINTS_REQUEST_DIV), "por el encargo")
	stats.requests += 1
	requests.remove_at(i)
	check_missions()
	return ""


## Cada día: los encargos que se pasan de plazo se pierden (y un poco de fama).
func _requests_day() -> void:
	for r in requests.duplicate():
		if abs_day() > int(r.due):
			requests.erase(r)
			reputation = maxi(reputation - 2, 0)
			colony_event.emit("Se te pasó el plazo del encargo de %s (−2 de reputación)" % r.who)


func market_open() -> bool:
	return hour >= MARKET_HOURS[0] and hour < MARKET_HOURS[1]


## Vende la colonia de un hueco: cobras, el hueco queda libre y el hormiguero vuelve a tu inventario
## (se vende la colonia, no el material). Devuelve un error o "".
func sell_colony(slot: int) -> String:
	var c := colony_at(slot)
	if c.is_empty() or c.queen == "":
		return "Ahí no hay ninguna colonia"
	if not market_open():
		return "El mercado está cerrado (abre de %d a %d h)" % MARKET_HOURS
	if c.moving != "":
		return "Espera a que terminen la mudanza"
	money += colony_price(c).total
	if c.queen == "viva":
		_earn_points(int(HYBRIDS.POINTS_SALE.get(species(c.species).get("rarity", "Común"), 1)), "por la venta")
	demand[c.species] = maxf(ECON.DEMAND_MIN, demand_of(c.species) - ECON.SALE_DROP)
	if NESTS.has(c.home):
		inventory[NESTS[c.home]] = int(inventory.get(NESTS[c.home], 0)) + 1
	colonies.erase(c)
	stats.sold += 1
	check_missions()
	return ""


# ---------------------------------------------------------------- economía viva (fase 5)

func weekday() -> int:
	return (abs_day() - 1) % 7


func weekday_name() -> String:
	return ECON.WEEKDAYS[weekday()]


## Demanda normal de una especie en esta época del año.
func _demand_target(sp_id: String) -> float:
	return ECON.DEMAND_IN_SEASON if month() in species(sp_id).get("months", []) else ECON.DEMAND_OFF_SEASON


func demand_of(sp_id: String) -> float:
	return float(demand.get(sp_id, _demand_target(sp_id)))


## Cada día: la demanda vuelve poco a poco a lo normal de la estación, con algo de azar; los sábados, aviso de subasta.
func _economy_day() -> void:
	var r := RandomNumberGenerator.new()
	for id in SPECIES.map(func(sp): return sp.id) + HYBRIDS.HYBRIDS.map(func(h): return h.id):
		r.seed = hash([world_seed, abs_day(), id])
		var d := lerpf(demand_of(id), _demand_target(id), ECON.RECOVERY) + r.randf_range(-0.04, 0.04)
		demand[id] = clampf(d, ECON.DEMAND_MIN, ECON.DEMAND_MAX)
	if auction.get("day", -1) != -1 and abs_day() > int(auction.day) and not auction.get("done", false):
		auction.done = true # nadie la cerró: se la queda quien iba ganando
	if weekday() == ECON.AUCTION_DAY:
		colony_event.emit("Hoy es sábado: subasta de colonias en el puesto de Rosa (de %d a %d h)" % MARKET_HOURS)


## Primer hueco libre de casa (para meter una colonia comprada), o -1.
func free_slot() -> int:
	for slot in slot_list():
		if colony_at(slot).is_empty():
			return slot
	return -1


## Colonia de verdad a partir de un lote del mercado: tubo grande, reina fecundada, obreras, cría y recién comida.
func _lot_colony(lot: Dictionary, slot: int) -> Dictionary:
	var c := Colony.new_tube(slot, "tubo_20", "media", "apretado")
	c.species = lot.species; c.queen = "viva"; c.fertile = true
	c.workers = int(lot.workers); c.age_h = 24.0 * 60.0
	c.laid = int(species(lot.species).batch) + c.workers # la primera puesta ya pasó
	c.sugar = 0.2; c.protein = 0.2
	for i in int(lot.brood):
		c.brood.append({"s": Colony.STAGES[i % 3], "p": 0.3})
	return c


## Lo que vale un lote ahora (con la demanda de hoy), como si lo vendieras tú.
func lot_value(lot: Dictionary) -> float:
	return colony_price(_lot_colony(lot, -1)).total


func buy_price(lot: Dictionary) -> float:
	return snappedf(lot_value(lot) * ECON.MARKUP, 0.5)


## Rosa renueva sus colonias cada 3 días: casi siempre comunes, a veces mejores.
func refresh_stock() -> void:
	if stock_day >= 0 and abs_day() - stock_day < ECON.STOCK_DAYS:
		return
	stock_day = abs_day()
	stock = []
	var r := RandomNumberGenerator.new()
	r.seed = hash([world_seed, abs_day(), "stock"])
	for i in ECON.STOCK_SIZE:
		var roll := r.randf()
		var rarity := "Rara" if roll < 0.12 else ("Poco común" if roll < 0.4 else "Común")
		var pool := SPECIES.filter(func(sp): return sp.rarity == rarity)
		var sp: Dictionary = pool[r.randi() % pool.size()]
		stock.append({"species": sp.id, "workers": r.randi_range(6, 20) if rarity == "Rara" else r.randi_range(10, 45),
			"brood": r.randi_range(3, 10), "seller": ECON.SELLERS[r.randi() % ECON.SELLERS.size()]})


## Compras una colonia del puesto: la pagas y llega a tu primer hueco libre en su propio tubo.
func buy_colony(i: int) -> String:
	if i < 0 or i >= stock.size():
		return "Esa colonia ya no está"
	var lot: Dictionary = stock[i]
	var sp := species(lot.species)
	if not market_open():
		return "El mercado está cerrado (abre de %d a %d h)" % MARKET_HOURS
	if reputation < int(ECON.REP_NEEDED[sp.rarity]):
		return "Es una especie %s: Rosa solo se la vende a criadores con %d de reputación (tienes %d)" % [
			sp.rarity.to_lower(), ECON.REP_NEEDED[sp.rarity], reputation]
	var price := buy_price(lot)
	if money < price:
		return "No tienes dinero suficiente"
	var slot := free_slot()
	if slot < 0:
		return "No tienes ningún hueco libre en casa para ponerla"
	money -= price
	colonies.append(_lot_colony(lot, slot))
	stock.remove_at(i)
	stats.bought += 1
	check_missions()
	return ""


## La subasta de la semana: una colonia poco común o rara, grande. Se prepara al empezar cada semana
## y se puja el sábado. Los rivales tienen un tope secreto (fijo para esa semana: no vale reabrir).
func refresh_auction() -> void:
	var week := (abs_day() - 1) / 7
	if int(auction.get("week", -1)) == week:
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash([world_seed, week, "subasta"])
	var pool := SPECIES.filter(func(sp): return sp.rarity != "Común")
	var sp_id: String = pool[r.randi() % pool.size()].id
	if not hybrids_bred.is_empty() and r.randf() < ECON.AUCTION_HYBRID: # una híbrida que ya conoces
		sp_id = hybrids_bred[r.randi() % hybrids_bred.size()]
	auction = {"week": week, "day": week * 7 + 1 + ECON.AUCTION_DAY, "species": sp_id,
		"workers": r.randi_range(30, 70), "brood": r.randi_range(8, 15), "leader": "", "done": false, "won": false}
	auction.bid = snappedf(lot_value(auction) * ECON.AUCTION_START, 1.0)
	auction.rivals = []
	for who in ECON.RIVALS:
		auction.rivals.append(snappedf(lot_value(auction) * r.randf_range(ECON.RIVAL_MAX[0], ECON.RIVAL_MAX[1]), 1.0))


func auction_live() -> bool:
	return abs_day() == int(auction.get("day", -1)) and market_open() and not auction.get("done", false)


## Pujas: subes un paso. Si algún vecino está dispuesto a pagar más, te supera; si no, te la llevas.
func bid_auction() -> String:
	if not auction_live():
		return "La subasta es los sábados de %d a %d h" % MARKET_HOURS
	var mine := float(auction.bid) + ECON.bid_step(float(auction.bid)) if auction.leader != "" else float(auction.bid)
	if money < mine:
		return "No tienes %.0f € para pujar" % mine
	if free_slot() < 0:
		return "No tienes ningún hueco libre en casa para la colonia"
	var best := -1
	for i in auction.rivals.size():
		if float(auction.rivals[i]) >= mine + ECON.bid_step(mine) and (best < 0 or auction.rivals[i] > auction.rivals[best]):
			best = i
	if best >= 0: # te supera quien más dispuesto está, solo lo justo
		auction.bid = mine + ECON.bid_step(mine)
		auction.leader = ECON.RIVALS[best]
		return ""
	auction.bid = mine # nadie sube más: ¡adjudicada!
	auction.leader = "tú"
	auction.done = true
	auction.won = true
	money -= mine
	colonies.append(_lot_colony(auction, free_slot()))
	stats.auctions += 1
	check_missions()
	return ""


## Te retiras: se la lleva quien iba ganando.
func leave_auction() -> void:
	if auction_live():
		auction.done = true


# ---------------------------------------------------------------- cruces (fase 1: puntos y árbol)

func _earn_points(n: int, why: String) -> void:
	breed_points += n
	colony_event.emit("+%d %s de cría %s" % [n, "punto" if n == 1 else "puntos", why])


## ¿Conoces esta especie? Las reales, si la has capturado; las híbridas, si ya la has criado.
func knows_species(id: String) -> bool:
	return discovered.has(id) or id in hybrids_bred


## Nombre de cualquier especie, real o híbrida.
func any_species_name(id: String) -> String:
	var sp := species(id)
	return sp.name if not sp.is_empty() else str(HYBRIDS.of(id).get("name", "???"))


## Un cruce se descubre (se ve qué especie sale) cuando conoces a los dos padres.
func recipe_known(h: Dictionary) -> bool:
	return h.parents.all(knows_species)


# ---------------------------------------------------------------- mesa de cruces (fase 2)

## Colonias que pueden hacer de padre de una especie: reina viva, sin mudanza y con obreras de sobra.
func cross_parent(sp_id: String) -> int:
	for c in colonies:
		if c.species == sp_id and c.queen == "viva" and c.moving == "" and int(c.workers) >= HYBRIDS.PARENT_WORKERS:
			return int(c.slot)
	return -1


## Por qué no puedes hacer este cruce ahora mismo ("" si puedes).
func cross_problem(h: Dictionary) -> String:
	if not has_item("mesa_cruces"):
		return "Necesitas la mesa de cruces (en la tienda)"
	if not cross.is_empty():
		return "La mesa ya está ocupada con otro cruce"
	if not recipe_known(h):
		return "Aún no conoces a las dos especies padre"
	for id in h.parents:
		if cross_parent(id) < 0:
			return "Te falta una colonia de %s con %d obreras o más" % [any_species_name(id), HYBRIDS.PARENT_WORKERS]
	if breed_points < int(h.cost):
		return "Te faltan %d puntos de cría" % (int(h.cost) - breed_points)
	return ""


## Empieza un cruce: gasta los puntos y una muestra de obreras de cada padre; tarda unos días.
func start_cross(id: String) -> String:
	var h := HYBRIDS.of(id)
	if h.is_empty():
		return "Ese cruce no existe"
	var err := cross_problem(h)
	if err != "":
		return err
	for p in h.parents:
		var c := colony_at(cross_parent(p))
		c.workers -= HYBRIDS.SAMPLE
		c.stress = minf(1.0, c.stress + 0.2)
	breed_points -= int(h.cost)
	cross = {"id": id, "start": abs_day(), "days": HYBRIDS.days(h)}
	return ""


## Días que le quedan al cruce en marcha.
func cross_days_left() -> int:
	return maxi(0, int(cross.start) + int(cross.days) - abs_day()) if not cross.is_empty() else 0


## Cada día: cuando el cruce termina, sale bien o mal según su dificultad (fijo por partida: no vale recargar).
func _cross_day() -> void:
	if cross.is_empty() or cross.get("ready", false) or cross_days_left() > 0:
		return
	var h := HYBRIDS.of(cross.id)
	var r := RandomNumberGenerator.new()
	r.seed = hash([world_seed, int(cross.start), cross.id])
	if r.randf() < HYBRIDS.CHANCE[int(h.stars) - 1]:
		cross.ready = true
		var first: bool = cross.id not in hybrids_bred
		if first:
			hybrids_bred.append(cross.id)
		check_missions()
		if first and cross.id == "formica_prismatica":
			game_won.emit()
		colony_event.emit("¡El cruce ha salido bien! Ha nacido una reina de %s. Métela en un tubo vacío desde la mesa de cruces." % h.name)
	else:
		var back := int(int(h.cost) * HYBRIDS.REFUND)
		breed_points += back
		cross = {}
		colony_event.emit("El cruce de %s no ha salido. Te devuelven %d puntos de cría." % [h.name, back])


## Tubos montados y vacíos donde meter la reina híbrida.
func empty_tubes() -> Array:
	return colonies.filter(func(c): return c.queen == "").map(func(c): return int(c.slot))


## Mete la reina híbrida en un tubo vacío: ya está fecundada y empieza a poner.
func place_hybrid(slot: int) -> String:
	if not cross.get("ready", false):
		return "No hay ninguna reina híbrida esperando"
	var c := colony_at(slot)
	if c.is_empty() or c.queen != "":
		return "Necesitas un tubo montado y vacío"
	c.species = cross.id
	c.queen = "viva"
	c.fertile = true
	cross = {}
	check_missions()
	return ""


func clear_slot(slot: int) -> void:
	colonies.erase(colony_at(slot))


func _next_day() -> void:
	rained_yesterday = weather == Weather.LLUVIA
	day += 1
	if day > 365:
		day = 1
		year += 1
	_roll_weather()
	day_changed.emit(day)
	deliver_due()
	_requests_day()
	_economy_day()
	_cross_day()
	if day == 60: # 1 de marzo: se acaba el invierno
		for c in colonies:
			for e in Colony.end_winter(c):
				if "a tope" in e:
					stats.hib_ok += 1
				colony_event.emit(e)
	check_missions()
	if autosave:
		save_game()


func _roll_weather() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, year, day]) # mismo mundo y día → mismo tiempo
	var c: Array = CLIMATE[month() - 1]
	base_temp = c[0] + rng.randf_range(-3.0, 3.0)
	if rng.randf() < c[1]:
		weather = Weather.LLUVIA
	else:
		var r := rng.randf()
		if r < 0.25:
			weather = Weather.NUBLADO
		elif r < 0.40:
			weather = Weather.VIENTO
		elif base_temp >= 26.0:
			weather = Weather.CALOR
		else:
			weather = Weather.SOLEADO
	var base_hum: float = [55.0, 70.0, 90.0, 45.0, 35.0][weather]
	humidity = clampf(base_hum + rng.randf_range(-10.0, 10.0) + (10.0 if rained_yesterday else 0.0), 10.0, 100.0)


## Temperatura actual: máxima a las 15:00, mínima a las 3:00.
func temperature() -> float:
	var t := base_temp + 4.0 * sin((hour - 9.0) / 24.0 * TAU)
	return t - 3.0 if weather == Weather.LLUVIA else t


func abs_day() -> int:
	return (year - 1) * 365 + day


## Horas de juego desde el inicio; sirve para medir cuánto vive algo.
func total_hours() -> float:
	return ((year - 1) * 365 + day) * 24.0 + hour


func month() -> int:
	var d := day
	for m in 12:
		if d <= MONTH_DAYS[m]:
			return m + 1
		d -= MONTH_DAYS[m]
	return 12


func day_of_month() -> int:
	var d := day
	for m in month() - 1:
		d -= MONTH_DAYS[m]
	return d


func season() -> String:
	match month():
		3, 4, 5: return "Primavera"
		6, 7, 8: return "Verano"
		9, 10, 11: return "Otoño"
		_: return "Invierno"


func is_night() -> bool:
	return hour < 7.0 or hour >= 20.0


## Mete una hormiga en un bote. Devuelve false si no quedan botes.
func add_capture(species_id: String, caste: String) -> bool:
	if captured.size() >= botes_max:
		return false
	captured.append({"species": species_id, "caste": caste, "day": abs_day()})
	stats.captures += 1
	if caste == "reina":
		stats.queens += 1
	# recompensa por descubrir una especie nueva: 5 € × rareza
	last_reward = 0.0 if discovered.has(species_id) else 5.0 * RARITY_MULT[species(species_id).rarity]
	money += last_reward
	var seen: Array = discovered.get(species_id, [])
	if caste not in seen:
		seen.append(caste)
	discovered[species_id] = seen
	return true


func release(i: int) -> void:
	if i >= 0 and i < captured.size():
		captured.remove_at(i)


func species(id: String) -> Dictionary:
	return HYBRIDS.as_species(id) # reales e híbridas


func item(id: String) -> Dictionary:
	for it in SHOP:
		if it.id == id:
			return it
	return {}


## Compra un artículo: paga ahora y llega en unos días. Devuelve "" o el motivo del error.
func buy(id: String) -> String:
	var it := item(id)
	if it.is_empty():
		return "Ese artículo no existe"
	if it.get("coming", false):
		return "Próximamente"
	if it.get("unique", false) and (has_item(id) or orders.any(func(o): return o.id == id)):
		return "Ya lo tienes (o está de camino)"
	if money < it.price:
		return "No tienes dinero suficiente"
	money -= it.price
	orders.append({"id": id, "arrives": abs_day() + it.days})
	return ""


## Entrega los pedidos que ya tocan. Devuelve sus nombres.
func deliver_due() -> Array:
	var arrived := []
	for o in orders.duplicate():
		if int(o.arrives) <= abs_day():
			orders.erase(o)
			inventory[o.id] = int(inventory.get(o.id, 0)) + (5 if o.id in FOOD else 1)
			if o.id == "pack_botes":
				botes_max += 5
			arrived.append(item(o.id).name)
	if not arrived.is_empty():
		order_arrived.emit(arrived)
	return arrived


func has_item(id: String) -> bool:
	return int(inventory.get(id, 0)) > 0


## Campo de visión mínimo de la lupa del jardín (menos = más zoom).
func min_fov() -> float:
	return 6.0 if has_item("lupa_pro") else 12.0


## Precio de venta de una hormiga capturada: solo se venden reinas.
func sell_price(c: Dictionary) -> float:
	var base: float = {"reina": 8.0, "reina_alada": 3.0}.get(c.caste, 0.0)
	return base * RARITY_MULT[species(c.species).rarity]


func sell_capture(i: int) -> float:
	if i < 0 or i >= captured.size():
		return 0.0
	var p := sell_price(captured[i])
	if p > 0.0:
		money += p
		captured.remove_at(i)
	return p


# Escribe en un .tmp y luego lo renombra: si el juego se cierra a medias, la partida anterior sigue intacta.
func save_game() -> bool:
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("No se pudo guardar: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify({"seed": world_seed, "year": year, "day": day,
		"hour": hour, "rained_yesterday": rained_yesterday,
		"captured": captured, "discovered": discovered,
		"money": money, "inventory": inventory, "orders": orders, "botes_max": botes_max,
		"colonies": colonies, "lamp_on": lamp_on, "manta_on": manta_on,
		"stats": stats, "missions_done": missions_done, "flight_boost": flight_boost,
		"tutorial": tutorial, "tut_flags": tut_flags, "tracked": tracked, "friends": friends,
		"reputation": reputation, "requests": requests, "offers": offers, "offers_day": offers_day,
		"demand": demand, "stock": stock, "stock_day": stock_day, "auction": auction,
		"breed_points": breed_points, "hybrids_bred": hybrids_bred, "cross": cross}))
	f.close()
	return DirAccess.rename_absolute(tmp, save_path) == OK


func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(data) != TYPE_DICTIONARY:
		return false # archivo corrupto: no tocamos la partida actual
	world_seed = int(data.seed)
	year = int(data.year)
	day = int(data.day)
	hour = float(data.hour)
	rained_yesterday = bool(data.rained_yesterday)
	captured = data.get("captured", []) # partidas de la fase 1-3 no lo tienen
	discovered = data.get("discovered", {})
	money = float(data.get("money", START_MONEY))
	inventory = data.get("inventory", {})
	orders = data.get("orders", [])
	botes_max = int(data.get("botes_max", 5))
	colonies = data.get("colonies", [])
	lamp_on = bool(data.get("lamp_on", true))
	manta_on = bool(data.get("manta_on", true))
	var st: Dictionary = data.get("stats", {})
	for k in stats:
		stats[k] = int(st.get(k, 0))
	missions_done = data.get("missions_done", [])
	flight_boost = data.get("flight_boost", {})
	tutorial = int(data.get("tutorial", -1))
	friends = data.get("friends", {})
	reputation = int(data.get("reputation", 0))
	requests = data.get("requests", [])
	offers = data.get("offers", [])
	offers_day = int(data.get("offers_day", -1))
	demand = data.get("demand", {})
	stock = data.get("stock", [])
	stock_day = int(data.get("stock_day", -1))
	auction = data.get("auction", {})
	breed_points = int(data.get("breed_points", 0))
	hybrids_bred = data.get("hybrids_bred", [])
	cross = data.get("cross", {})
	tut_flags = data.get("tut_flags", [])
	tracked = str(data.get("tracked", ""))
	for c in colonies:
		Colony.upgrade(c)
		c.slot = int(c.slot) # JSON guarda los números como decimales
		c.laid = int(c.laid)
		c.workers = int(c.workers)
		c.majors = int(c.majors)
		c.alates = int(c.alates)
	_roll_weather()
	_last_tick = int(total_hours())
	return true
