extends RefCounted
## Tutorial guiado de la partida nueva: cada paso se completa solo al hacerlo.
## Los pasos con "flag" los marca la escena con GameState.tut(flag).

const STEPS := [
	{"id": "andar", "text": "Muévete por el jardín",
		"hint": "Haz clic para mirar con el ratón y anda con [W][A][S][D]."},
	{"id": "lupa", "text": "Mira de cerca con la lupa",
		"hint": "Agáchate con [C] y acerca la lupa con la rueda del ratón o [Z]."},
	{"id": "levantar", "text": "Levanta una piedra",
		"hint": "Apunta a una piedra o maceta y pulsa [E]: debajo puede haber un nido."},
	{"id": "captura", "text": "Captura la reina marcada",
		"hint": "Sigue la flecha amarilla: es una reina sin alas. Acércate, pulsa [F] y luego [Espacio] cuando la marca esté en la zona verde."},
	{"id": "enciclopedia", "text": "Mira tus botes y la enciclopedia",
		"hint": "Pulsa [Tab]: verás qué has capturado y en qué época vuela cada reina."},
	{"id": "compra", "text": "Pide un tubo, algodón y agua",
		"hint": "Abre la tienda con [T] y compra un tubo de ensayo, algodón hidrófilo y agua."},
	{"id": "velocidad", "text": "Acelera el tiempo",
		"hint": "El pedido tarda unos días: pulsa [+] para que pase el tiempo más rápido ([-] lo frena)."},
	{"id": "casa", "text": "Entra en casa",
		"hint": "La casa está en el lado este del jardín: entra andando por la puerta."},
	{"id": "tubo", "text": "Monta el tubo en el estante",
		"hint": "Cuando llegue el pedido, apunta a un hueco libre del estante y pulsa [E]."},
	{"id": "diario", "text": "Abre el diario de misiones",
		"hint": "Pulsa [J] en el jardín: desde ahora el diario te dice qué hacer (lo siguiente: una reina)."},
]


static func is_done(id: String, g) -> bool:
	match id:
		"captura": return g.stats.captures >= 1
		"compra": return g.stats.tubes >= 1 or (_got(g, ["tubo_16", "tubo_20"]) and _got(g, ["algodon"]) and _got(g, ["agua"]))
		"velocidad": return g.time_scale > 1.0 or g.stats.tubes >= 1
		"tubo": return g.stats.tubes >= 1
	return id in g.tut_flags


## ¿Tienes o has pedido alguno de estos artículos?
static func _got(g, ids: Array) -> bool:
	return ids.any(func(id): return g.has_item(id) or g.orders.any(func(o): return o.id == id))
