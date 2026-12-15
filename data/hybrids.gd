extends RefCounted
## Especies híbridas (no existen en la vida real): se consiguen cruzando dos especies en la mesa de cruces.
## Cada cruce cuesta puntos de cría (se ganan vendiendo colonias y cumpliendo encargos del pueblo).
##   parents: las dos especies que hay que cruzar (reales o híbridas) · stars: dificultad 1-5
##   cost: puntos de cría · colors: [cabeza, tórax, gáster] · shine: brillo metálico 0-1
##   glow: color con el que brillan en la oscuridad (o null) · prism: iridiscente (arcoíris)
##   perk: qué tienen de especial, en palabras · effect: lo que hace en la simulación (ver colony.gd):
##     calm ×calma · seeds comen semillas · brood ×velocidad de la cría · hardy ×muertes por hambre
##     mold ×moho · summer_value ×precio en verano · cold_free hibernan en el estante · no_mites sin ácaros
##     no_light el flexo no les molesta · value ×precio · poly_from: de qué especie saca sus soldados

const REAL := preload("res://data/species.gd").SPECIES
const POINTS_SALE := {"Común": 1, "Poco común": 2, "Rara": 4, "Híbrida": 6} # por vender una colonia con reina
const POINTS_REQUEST_DIV := 2 # un encargo da su reputación / 2 (mínimo 1)

# Mesa de cruces (fase 2)
const CHANCE := [0.9, 0.75, 0.6, 0.45, 0.3] # probabilidad de que salga bien, por estrellas (1-5)
const PARENT_WORKERS := 15 # cada colonia padre necesita al menos estas obreras
const SAMPLE := 5 # obreras que se lleva la mesa de cada padre
const REFUND := 0.5 # si sale mal, te devuelven la mitad de los puntos


## Días que tarda un cruce: más cuanto más difícil.
static func days(h: Dictionary) -> int:
	return 2 + int(h.stars)


const HYBRIDS := [
	# 1.ª generación: dos especies reales
	{"id": "tetralasius_cobaltus", "effect": {"calm": 2.0}, "name": "Tetralasius cobaltus", "parents": ["lasius_niger", "tetramorium"],
		"stars": 1, "cost": 6, "shine": 0.6, "glow": null,
		"colors": [Color(0.1, 0.22, 0.65), Color(0.14, 0.3, 0.8), Color(0.06, 0.14, 0.5)],
		"desc": "Azul cobalto de punta a punta. Tranquila como la Lasius y peleona como la Tetramorium.",
		"perk": "Colonias grandes y muy resistentes al estrés."},
	{"id": "messidole_rubina", "effect": {"seeds": true}, "poly_from": "pheidole_pallidula", "name": "Messidole rubina", "parents": ["messor_barbarus", "pheidole_pallidula"],
		"stars": 1, "cost": 8, "shine": 0.5, "glow": null,
		"colors": [Color(0.95, 0.72, 0.15), Color(0.7, 0.05, 0.12), Color(0.55, 0.03, 0.1)],
		"desc": "Rojo rubí con la cabeza dorada. Guarda semillas y tiene soldados cabezones.",
		"perk": "Come semillas y cría soldados."},
	{"id": "lasidole_menta", "effect": {"brood": 1.35}, "name": "Lasidole menta", "parents": ["lasius_niger", "pheidole_pallidula"],
		"stars": 2, "cost": 10, "shine": 0.2, "glow": null,
		"colors": [Color(0.45, 0.9, 0.7), Color(0.55, 0.95, 0.78), Color(0.35, 0.8, 0.62)],
		"desc": "Verde menta casi translúcido: a contraluz se le ve la comida dentro del gáster.",
		"perk": "La cría se desarrolla más rápido."},
	{"id": "camponius_violaceus", "effect": {"hardy": 0.3}, "name": "Camponius violaceus", "parents": ["camponotus", "lasius_niger"],
		"stars": 2, "cost": 12, "shine": 0.7, "glow": null,
		"colors": [Color(0.35, 0.1, 0.55), Color(0.5, 0.18, 0.75), Color(0.28, 0.06, 0.45)],
		"desc": "Violeta con reflejos metálicos. Grande como la Camponotus pero mucho más dócil.",
		"perk": "Obreras grandes que viven mucho."},
	{"id": "crematomorium_ambar", "effect": {"mold": 0.15}, "name": "Crematomorium ámbar", "parents": ["crematogaster_scutellaris", "tetramorium"],
		"stars": 3, "cost": 16, "shine": 0.8, "glow": null,
		"colors": [Color(0.95, 0.55, 0.1), Color(1.0, 0.65, 0.15), Color(0.08, 0.05, 0.03)],
		"desc": "Ámbar brillante con el gáster negro en forma de corazón, que levanta cuando se asusta.",
		"perk": "Casi nunca le sale moho al tubo."},
	{"id": "messonotus_solaris", "effect": {"summer_value": 2.0}, "name": "Messonotus solaris", "parents": ["camponotus", "messor_barbarus"],
		"stars": 3, "cost": 18, "shine": 0.9, "glow": null,
		"colors": [Color(1.0, 0.75, 0.1), Color(1.0, 0.55, 0.05), Color(0.95, 0.4, 0.02)],
		"desc": "Dorada y naranja como un atardecer. Solo sale a buscar comida cuando hay sol.",
		"perk": "Su colonia vale el doble en verano."},
	# 2.ª generación: hacen falta híbridos
	{"id": "aquaformica_glacialis", "effect": {"cold_free": true}, "name": "Aquaformica glacialis", "parents": ["tetralasius_cobaltus", "lasidole_menta"],
		"stars": 3, "cost": 22, "shine": 0.5, "glow": Color(0.5, 0.85, 1.0),
		"colors": [Color(0.75, 0.92, 1.0), Color(0.55, 0.82, 1.0), Color(0.9, 0.97, 1.0)],
		"desc": "Azul hielo y blanca. De noche brilla un poco, como la escarcha con la luna.",
		"perk": "Aguanta el frío: hiberna sin cuarto frío."},
	{"id": "pyrocrema_infernalis", "effect": {"no_mites": true}, "name": "Pyrocrema infernalis", "parents": ["messidole_rubina", "crematogaster_scutellaris"],
		"stars": 4, "cost": 28, "shine": 0.6, "glow": Color(1.0, 0.35, 0.05),
		"colors": [Color(0.15, 0.02, 0.02), Color(0.9, 0.15, 0.02), Color(1.0, 0.4, 0.0)],
		"desc": "Negra con el gáster de color brasa, que brilla en la oscuridad. Muy agresiva.",
		"perk": "Los ácaros no se le acercan."},
	{"id": "noctiformica_aurora", "effect": {"no_light": true}, "name": "Noctiformica aurora", "parents": ["camponius_violaceus", "messonotus_solaris"],
		"stars": 4, "cost": 32, "shine": 1.0, "glow": Color(0.4, 1.0, 0.6),
		"colors": [Color(0.05, 0.05, 0.12), Color(0.3, 0.1, 0.6), Color(0.1, 0.75, 0.45)],
		"desc": "Negra con reflejos de aurora boreal: violeta en el tórax y verde en el gáster.",
		"perk": "Solo trabaja de noche; de día no le molesta la luz."},
	{"id": "formica_prismatica", "effect": {"value": 3.0}, "prism": true, "name": "Formica prismatica", "parents": ["aquaformica_glacialis", "noctiformica_aurora"],
		"stars": 5, "cost": 45, "shine": 1.0, "glow": Color(1.0, 1.0, 1.0),
		"colors": [Color(1.0, 0.3, 0.5), Color(0.3, 0.9, 1.0), Color(1.0, 0.95, 0.3)],
		"desc": "La hormiga arcoíris. Cada parte de su cuerpo descompone la luz en colores. Nadie ha criado una.",
		"perk": "La especie más valiosa del juego."},
]


static func of(id: String) -> Dictionary:
	for h in HYBRIDS:
		if h.id == id:
			return h
	return {}


## Estrellas de dificultad en texto.
static func stars(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(5 - n)


## Ficha de especie de un híbrido, con los mismos campos que las reales (data/species.gd) para que se
## críe como cualquier otra: hereda la crianza de su primer padre y no vuela al jardín (meses vacíos).
static func as_species(id: String) -> Dictionary:
	for sp in REAL:
		if sp.id == id:
			return sp
	var h := of(id)
	if h.is_empty():
		return {}
	var sp: Dictionary = as_species(h.parents[0]).duplicate()
	sp.merge({"id": id, "name": h.name, "rarity": "Híbrida", "colors": h.colors, "desc": h.desc,
		"months": [], "zones": [], "base": 0.0, "effect": h.effect, "shine": h.shine, "glow": h.glow,
		"prism": h.get("prism", false)}, true)
	if h.has("poly_from"):
		sp.poly = as_species(h.poly_from).poly
	return sp
