extends RefCounted
## Encargos de los criadores (mercado de colonias, fase 4). Cada criador pide cosas a su manera:
##   kind "reina": una reina sin alas de una especie, de tus botes · "colonia": una colonia con N obreras
## Las especies y el tamaño dependen de tu reputación: al principio solo comunes y pequeñas.
## Las reinas solo se piden de especies que vuelan este mes o el siguiente (que se puedan conseguir).

const TITLES := [[0, "Aficionado"], [15, "Criador"], [40, "Criador experto"], [100, "Maestro mirmecólogo"]]
const RARITY_REP := {"Común": 0, "Poco común": 15, "Rara": 40} # reputación para que te pidan esa especie
const MAX_ACTIVE := 3

const TEMPLATES := [
	{"who": "Don Ramón", "kind": "colonia", "workers": [30, 90], "days": 25,
		"text": "Quiero una colonia de %s con al menos %d obreras. Y sana, que yo lo noto."},
	{"who": "Aurelio", "kind": "reina", "days": 18,
		"text": "Me falta una reina sin alas de %s para mi colección. ¿Me la buscas?"},
	{"who": "Aurelio", "kind": "colonia", "workers": [15, 40], "days": 30,
		"text": "Un amigo de Icod quiere empezar. Llévame una colonia de %s con %d obreras, no más complicada."},
	{"who": "Lucía", "kind": "reina", "days": 14,
		"text": "Para la tesis necesito una reina de %s. ¡Viva y sin alas, por favor!"},
	{"who": "Lucía", "kind": "colonia", "workers": [20, 60], "days": 28,
		"text": "Quiero estudiar el reparto de tareas en %s. Me vendría genial una colonia de %d obreras."},
	{"who": "Tomás", "kind": "colonia", "workers": [10, 35], "days": 21,
		"text": "Un cliente de la tienda busca una colonia de %s de unas %d obreras para empezar. Te la pago bien."},
]


# Encargos de híbridas (cruces, fase 4): cuando ya has criado alguna, los coleccionistas te la piden.
const HYBRID_CHANCE := 0.6 # probabilidad de que el tablón traiga uno
const HYBRID_TEMPLATES := [
	{"who": "Don Ramón", "text": "Dicen que crías hormigas que no existen. Te pago lo que pidas por una colonia de %s con %d obreras."},
	{"who": "Lucía", "text": "¡Una %s! Mi directora no se lo cree. Tráeme una colonia de %d obreras para la tesis."},
	{"who": "Tomás", "text": "Un coleccionista de Madrid quiere una colonia de %s con %d obreras. Paga muy bien."},
]


static func title(rep: int) -> String:
	var t: String = TITLES[0][1]
	for row in TITLES:
		if rep >= row[0]:
			t = row[1]
	return t


## Ofertas nuevas en el tablón (las del día: siempre las mismas para el mismo mundo y día).
static func make_offers(g, n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([g.world_seed, g.abs_day(), "encargos"])
	var allowed: Array = g.SPECIES.filter(func(sp): return g.reputation >= RARITY_REP.get(sp.rarity, 0))
	var out := []
	var tries := 0
	while out.size() < n and tries < 40:
		tries += 1
		var t: Dictionary = TEMPLATES[rng.randi() % TEMPLATES.size()]
		var pool := allowed
		if t.kind == "reina": # que vuelen este mes o el siguiente
			var m: int = g.month()
			pool = allowed.filter(func(sp): return m in sp.months or (m % 12) + 1 in sp.months)
		if pool.is_empty():
			continue
		var sp: Dictionary = pool[rng.randi() % pool.size()]
		if out.any(func(o): return o.who == t.who and o.kind == t.kind): # variedad: un encargo de cada tipo por criador
			continue
		var r := {"who": t.who, "kind": t.kind, "species": sp.id, "days": t.days}
		var base: float = g.RARITY_VALUE.get(sp.rarity, 12.0)
		if t.kind == "colonia":
			var grow: float = 1.0 + g.reputation / 60.0 # con más fama, piden colonias más grandes
			r.workers = int(rng.randi_range(t.workers[0], t.workers[1]) * grow / 5.0) * 5
			r.text = t.text % [sp.name, r.workers]
			r.money = snappedf((base + r.workers * base / 40.0) * 1.6, 0.5) # más que en el mercado
			r.rep = 5 + r.workers / 20
		else:
			r.workers = 0
			r.text = t.text % sp.name
			r.money = snappedf(base * 1.3, 0.5)
			r.rep = 3
		r.text = r.text.replace("..", ".") # "Camponotus sp." al final de frase
		out.append(r)
	if not g.hybrids_bred.is_empty() and rng.randf() < HYBRID_CHANCE:
		var t: Dictionary = HYBRID_TEMPLATES[rng.randi() % HYBRID_TEMPLATES.size()]
		if not out.any(func(o): return o.who == t.who and o.kind == "colonia"):
			var id: String = g.hybrids_bred[rng.randi() % g.hybrids_bred.size()]
			var w := rng.randi_range(2, 6) * 5
			var base: float = g.RARITY_VALUE["Híbrida"]
			if out.size() >= n: # en el tablón caben n: la híbrida sustituye a la última
				out.pop_back()
			out.push_front({"who": t.who, "kind": "colonia", "hybrid": true, "species": id, "days": 40, "workers": w,
				"text": t.text % [g.species(id).name, w], "money": snappedf((base + w * base / 40.0) * 1.8, 0.5),
				"rep": 12 + w / 10}) # mucha fama y 6+ puntos de cría
	return out


## Lo que tienes para cumplir un encargo: {"capture": índice en los botes} o {"slot": hueco}, o {}.
static func source(g, r: Dictionary) -> Dictionary:
	if r.kind == "reina":
		for i in g.captured.size():
			if g.captured[i].species == r.species and g.captured[i].caste == "reina":
				return {"capture": i}
		return {}
	var best := {}
	for c in g.colonies:
		if c.species == r.species and c.queen == "viva" and c.moving == "" and c.workers >= r.workers:
			if best.is_empty() or c.workers < best.workers: # entrega la más pequeña que valga
				best = c
	return {} if best.is_empty() else {"slot": int(best.slot)}
