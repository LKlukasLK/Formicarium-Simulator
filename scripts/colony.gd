extends RefCounted
## Simulación de una colonia en tubo de ensayo (fase de fundación). Funciones puras sobre un Dictionary
## que se guarda tal cual en la partida.
## Estrés, azúcar y proteína van de 0 (bien) a 1 (fatal).

const SPECIES := preload("res://data/species.gd").SPECIES
const Bugs := preload("res://data/bugs.gd")
const STAGES := ["huevo", "larva", "pupa"]
const WATER_DAYS := {"poca": 25.0, "media": 60.0, "mucha": 90.0} # días que dura el agua a 22 °C
const LAYING_DAYS := 12.0 # la primera puesta se reparte en unos 12 días
const DRY_DEATH_HOURS := 96.0
const CAPACITY := {"tubo_16": 25, "tubo_20": 40, "yeso": 300, "acrilico": 500, "colgante": 400, "puentes": 800} # obreras que caben
const NEST_WATER := {"yeso": 10.0, "acrilico": 30.0, "colgante": 20.0, "puentes": 15.0} # días que dura la humedad del hormiguero
# Parte 3: el colgante tiene trasera de corcho (oscuro, poca luz); el de puentes tiene módulos separados
# por puentes, así que la colonia se reparte y se calma antes.
const LIGHT_STRESS := {"acrilico": 0.2, "colgante": 0.5} # cuánto les molesta el flexo (1 = como un tubo)
const DARK_NESTS := ["acrilico", "colgante"] # se mudan igual de rápido con el flexo encendido
const CALM := {"puentes": 1.6} # lo rápido que se les pasa el estrés (1 = normal)
const WATER_NAMES := {"tubo": "Agua", "yeso": "Yeso húmedo", "acrilico": "Torre", "colgante": "Esponja", "puentes": "Módulos húmedos"}
const WATER_ACTIONS := {"yeso": "Humedecer el yeso", "acrilico": "Rellenar la torre de agua",
	"colgante": "Mojar la esponja del colgante", "puentes": "Humedecer los módulos"}
const ALATES_FROM := 60 # obreras necesarias para criar alados
const ALATES_LIFE := 30 # días que esperan dentro antes de morir si no los sueltas
const HIBERNATION_TEMP := 8.0 # cuarto frío
const HIBERNATION_DAYS := 60.0 # mínimo para que la reina ponga a tope la temporada siguiente
const NEST_NAMES := {"tubo": "tubo de ensayo", "yeso": "hormiguero de yeso", "acrilico": "hormiguero de acrílico",
	"colgante": "hormiguero colgante", "puentes": "hormiguero con puentes"}


static func species(id: String) -> Dictionary:
	return preload("res://data/hybrids.gd").as_species(id) # reales e híbridas


static func new_tube(slot: int, tube_id: String, water: String, cotton: String) -> Dictionary:
	return {"slot": slot, "tube": tube_id, "water": water, "cotton": cotton,
		"water_left": WATER_DAYS[water], "water_total": WATER_DAYS[water], "mold": 0.0, "dry_hours": 0.0,
		"species": "", "queen": "", "fertile": false, "age_h": 0.0, "lay_acc": 0.0, "laid": 0,
		"brood": [], "workers": 0, "warned": [],
		"stress": 0.0, "sugar": 0.0, "protein": 0.0, "leftover": -1.0, "covered": false,
		"mites": false, "mite_acc": 0.0, "eat_acc": 0.0, "die_acc": 0.0,
		"home": "tubo", "moving": "", "move_p": 0.0, "nest_water": 0.0, "nest_water_total": 0.0,
		"majors": 0, "major_acc": 0.0, "waste": 0.0, "hibernating": false, "hib_days": 0.0, "fertility": 1.0,
		"alates": 0, "alates_day": -1000,
		"bugs": [], "bug_acc": 0.0, "dish": -1.0, "hunted": 0} # bichos sueltos en la zona de forrajeo y días de agua del bebedero (-1 = sin él)


## Añade los campos de la fase 7 a tubos de partidas anteriores.
static func upgrade(c: Dictionary) -> void:
	var fresh := new_tube(0, "tubo_16", "media", "apretado")
	for k in fresh:
		if not c.has(k):
			c[k] = fresh[k]
	for b in c.bugs: # cazados en partidas de antes de que se comieran: ya están comidos
		b.merge({"food": 0.0, "rot": 0.0})


## Moho por día según cómo se montó el tubo: lo ideal es agua media y algodón apretado.
static func mold_rate(c: Dictionary) -> float:
	if c.home != "tubo":
		return 0.01 if c.leftover > 2.0 else 0.0 # la comida va en la zona de forrajeo, lejos del nido
	var r := (0.01 if c.water == "mucha" else 0.0) + (0.03 if c.cotton == "flojo" else 0.0)
	if c.leftover > 2.0:
		r += 0.04 # restos de comida podridos
	return r


static func capacity(c: Dictionary) -> int:
	return CAPACITY[c.tube if c.home == "tubo" else c.home]


static func population(c: Dictionary) -> int:
	return c.workers + c.brood.size()


## Velocidad de desarrollo de la cría: 0 por debajo de 12 °C, 1 a 25 °C, máximo 1.3.
static func dev_rate(temp: float) -> float:
	return clampf((temp - 12.0) / 13.0, 0.0, 1.3)


static func count(c: Dictionary, stage: String) -> int:
	return c.brood.filter(func(b): return b.s == stage).size()


## Avanza la colonia `hours` horas a temperatura `temp`. Devuelve los avisos para el jugador.
static func step(c: Dictionary, hours: float, temp: float, lamp_on := false, month := 0, today := 0) -> Array:
	var ev := []
	if c.queen != "viva":
		return ev
	var sp := species(c.species)
	var sp_name: String = sp.name
	var fx: Dictionary = sp.get("effect", {}) # ventajas de las híbridas (data/hybrids.gd)
	c.age_h += hours

	# agua: con calor se evapora antes
	# con el bebedero lleno beben de él y el nido se seca más despacio
	c.water_left = maxf(0.0, c.water_left - hours / 24.0 * maxf(0.5, temp / 22.0) * (0.6 if c.dish > 0.0 else 1.0))
	if c.dish > 0.0:
		c.dish = maxf(0.0, c.dish - hours / 24.0 * maxf(0.5, temp / 22.0))
		if c.dish == 0.0:
			_warn(c, ev, "bebedero", "El bebedero de %s se ha quedado sin agua. Rellénalo." % sp_name)
	if c.water_left <= 0.0:
		c.dry_hours += hours
		_warn(c, ev, "seco", ("¡El tubo de %s se ha quedado sin agua! Múdala a un tubo nuevo." if c.home == "tubo"
			else "¡El hormiguero de %s está seco! Humedécelo.") % sp_name)
		c.brood = c.brood.filter(func(b): return b.s != "huevo") # los huevos se secan
		if c.dry_hours >= DRY_DEATH_HOURS:
			return _die(c, ev, "La reina de %s ha muerto deshidratada." % sp_name)

	# moho
	c.mold = minf(1.0, c.mold + hours / 24.0 * mold_rate(c) * fx.get("mold", 1.0))
	if c.mold >= 0.3:
		_warn(c, ev, "moho", "Sale moho en el algodón del tubo de %s. Múdala antes de que se extienda." % sp_name)
	if c.mold >= 1.0:
		return _die(c, ev, "El moho ha matado a la reina de %s." % sp_name)

	var days := hours / 24.0
	# estrés: la luz del flexo en un tubo destapado y los ácaros lo suben; con calma baja solo
	if c.hibernating:
		lamp_on = false # están en el cuarto frío
		if temp < 12.0:
			c.hib_days += days
	elif fx.get("cold_free", false) and month in [11, 12, 1, 2]:
		c.hib_days += days # aguantan el frío: les vale el invierno en el estante
	if temp > 30.0:
		c.stress += 0.4 * days # neto +0.25/día después de la calma
		_warn(c, ev, "calor", "Hace demasiado calor para %s (%.0f °C). Apaga la manta térmica [M]." % [sp_name, temp])
	elif temp < 28.0:
		c.warned.erase("calor")
	if lamp_on and not c.covered and not fx.get("no_light", false):
		c.stress += 0.3 * days * LIGHT_STRESS.get(c.home, 1.0) # el film rojo del acrílico: no ven esa luz
	if c.mites:
		c.stress += 0.05 * days
	c.stress = clampf(c.stress - 0.15 * days * CALM.get(c.home, 1.0) * fx.get("calm", 1.0), 0.0, 1.0)
	if c.stress > 0.6:
		c.eat_acc += (c.stress - 0.6) * 3.0 * days
		if count(c, "huevo") > 0:
			_warn(c, ev, "come", "La reina de %s está estresada y se come los huevos. Tapa el tubo y déjala tranquila." % sp_name)
	elif c.stress < 0.4:
		c.warned.erase("come")

	# espacio: si el nido se queda pequeño, se agobian
	if population(c) > capacity(c) * 0.8:
		c.stress = minf(1.0, c.stress + 0.1 * days)
		_warn(c, ev, "pequeno", "El %s de %s se queda pequeño (%d/%d). ¡Toca mudarla a un hormiguero!" % [
			NEST_NAMES[c.home], sp_name, c.workers, capacity(c)])

	# mudanza al hormiguero: van pasando poco a poco si el nuevo nido es oscuro y húmedo
	if c.moving != "":
		c.nest_water = maxf(0.0, c.nest_water - days * maxf(0.5, temp / 22.0))
		var dark: bool = not lamp_on or c.moving in DARK_NESTS
		var tube_bad: bool = c.water_left < 5.0 or c.mold > 0.3 or population(c) > capacity(c) * 0.8
		c.move_p += days * (0.1 * (1.0 if dark else 0.3) * (1.0 if c.nest_water > 0.0 else 0.1) + (0.15 if tube_bad else 0.0))
		if c.move_p >= 1.0:
			c.home = c.moving
			c.moving = ""
			c.water_left = c.nest_water
			c.water_total = c.nest_water_total
			c.mold = 0.0
			c.mites = false
			c.mite_acc = 0.0
			c.leftover = -1.0
			c.dry_hours = 0.0
			c.warned = c.warned.filter(func(w): return w not in ["seco", "moho", "acaros", "pequeno"])
			ev.append("¡La colonia de %s se ha mudado al %s!" % [sp_name, NEST_NAMES[c.home]])

	# comida: la reina claustral no come; con obreras hace falta azúcar, y proteína si hay larvas
	if c.workers > 0 and not c.hibernating: # en hibernación apenas comen
		c.sugar = minf(1.0, c.sugar + 0.1 * days)
		if count(c, "larva") > 0:
			c.protein = minf(1.0, c.protein + 0.1 * days)
		if c.sugar >= 1.0:
			c.die_acc += 0.5 * days * fx.get("hardy", 1.0)
			while c.die_acc >= 1.0 and c.workers > 0:
				c.die_acc -= 1.0
				c.workers -= 1
				c.majors = mini(c.majors, c.workers)
				c.waste += 1.0
				_warn(c, ev, "hambre", "Las obreras de %s se mueren de hambre. ¡Dales miel!" % sp_name)
	if c.leftover >= 0.0:
		c.leftover += days

	# ácaros: aparecen con restos podridos o moho, y se comen huevos
	if (c.leftover > 2.0 or rotten_bugs(c) or c.mold > 0.2 or c.waste > 8.0) and not fx.get("no_mites", false):
		# las obreras mayores y los soldados defienden el nido
		c.mite_acc += 0.05 * days * (0.5 if c.majors > 0 else 1.0)
		if c.mite_acc >= 1.0 and not c.mites:
			c.mites = true
			_warn(c, ev, "acaros", "Hay ácaros en el tubo de %s. Solo se quitan mudándola a un tubo limpio." % sp_name)
	if c.mites:
		c.eat_acc += 0.3 * days
	while c.eat_acc >= 1.0: # huevos perdidos por estrés o por ácaros
		c.eat_acc -= 1.0
		_remove_one(c, "huevo")

	_hunt(c, days, ev, sp_name)

	# alados: una colonia grande los cría en su época de vuelo, una vez al año
	if month > 0 and month in sp.months and c.workers >= ALATES_FROM and today - c.alates_day > 300 and not c.hibernating:
		c.alates = mini(20, c.workers / 10)
		c.alates_day = today
		ev.append("¡La colonia de %s ha criado %d alados! Suéltalos en el jardín para su vuelo nupcial." % [sp_name, c.alates])
	elif c.alates > 0 and today - c.alates_day > ALATES_LIFE:
		c.alates = 0
		ev.append("Los alados de %s han muerto sin volar." % sp_name)

	var r := dev_rate(temp)
	# puesta: la primera tanda la pone sola (claustral); después, más huevos cuantas más obreras
	# haya y si comen proteína, hasta el máximo de la especie y lo que quepa en el nido
	var per_day := 0.0
	if c.fertile and c.age_h >= 48.0:
		if c.workers == 0 and c.laid < sp.batch:
			per_day = sp.batch / LAYING_DAYS
		elif c.workers > 0 and c.protein < 0.7 and population(c) < capacity(c):
			# equilibrio: ~100-150 obreras de Lasius al primer año, como en la realidad
			per_day = clampf(c.workers * 0.05, 0.5, sp.batch / 6.0) * c.fertility
	if per_day > 0.0:
		c.lay_acc += per_day / 24.0 * hours * minf(r, 1.0)
		while c.lay_acc >= 1.0 and not (c.workers == 0 and c.laid >= sp.batch):
			c.lay_acc -= 1.0
			c.laid += 1
			c.brood.append({"s": "huevo", "p": 0.0})
			_warn(c, ev, "huevo", "¡La reina de %s ha puesto su primer huevo!" % sp_name)
	if not c.fertile and c.age_h >= 20.0 * 24.0:
		_warn(c, ev, "esteril", "La reina de %s no pone huevos: no estaba fecundada." % sp_name)

	# cría: cada etapa dura brood[i] días a 25 °C
	var starving_larvae: bool = c.workers > 0 and c.protein >= 0.7
	if starving_larvae:
		_warn(c, ev, "proteina", "Las larvas de %s no crecen: les falta proteína (grillos%s)." % [
			sp_name, " o semillas" if eats_seeds(c) else ""])
	for b in c.brood.duplicate():
		var i := STAGES.find(b.s)
		var slow := 0.2 if b.s == "larva" and starving_larvae else 1.0
		b.p += r * slow * hours / (24.0 * sp.brood[i]) * fx.get("brood", 1.0)
		if b.p >= 1.0:
			if i == 2:
				c.brood.erase(b)
				c.workers += 1
				_warn(c, ev, "obrera", "¡Ha nacido la primera obrera de %s!" % sp_name)
				# castas: con la colonia ya grande, una parte de las nuevas salen mayores o soldados
				var poly: Dictionary = sp.poly
				if not poly.is_empty() and c.workers >= poly.from:
					c.major_acc += poly.frac
					if c.major_acc >= 1.0:
						c.major_acc -= 1.0
						c.majors += 1
						_warn(c, ev, "mayor", "¡Ha nacido %s de %s!" % [
							"el primer soldado" if poly.caste == "soldado" else "la primera obrera mayor", sp_name])
			else:
				b.s = STAGES[i + 1]
				b.p = 0.0
	return ev


## Bichos vivos de la zona de forrajeo: las obreras los cazan (las mayores y soldados cuentan doble) y la
## araña mata obreras mientras vive. Los cazados quedan muertos en la arena hasta que se limpia.
static func _hunt(c: Dictionary, days: float, ev: Array, sp_name: String) -> void:
	for b in c.bugs:
		if b.dead: # se lo comen poco a poco: cuenta como proteína; lo que sobra se acaba pudriendo
			b.rot += days
			if b.food > 0.0 and c.workers > 0 and not c.hibernating:
				var bite := minf(b.food, days * Bugs.EAT_PER_DAY)
				b.food -= bite
				c.protein = maxf(0.0, c.protein - bite)
			continue
		var d: Dictionary = Bugs.BUGS[b.k]
		if c.workers > 0 and not c.hibernating:
			b.hp -= days * minf(c.workers + c.majors, 12.0) * 0.25
		if d.bite > 0.0 and c.workers > 0:
			c.bug_acc += days * d.bite
			while c.bug_acc >= 1.0 and c.workers > 0:
				c.bug_acc -= 1.0
				c.workers -= 1
				c.majors = mini(c.majors, c.workers)
				c.waste += 1.0
				_warn(c, ev, "arana", "¡%s está matando obreras de %s!" % [d.a.capitalize(), sp_name])
		if b.hp <= 0.0:
			b.dead = true
			b.food = d.food
			c.hunted += 1
			ev.append("Las obreras de %s han cazado %s." % [sp_name, d.a])
	if not c.bugs.any(func(b): return not b.dead and Bugs.BUGS[b.k].bite > 0.0):
		c.warned.erase("arana")


## Suelta un bicho vivo en la zona de forrajeo. Devuelve "" o por qué no se puede.
static func add_bug(c: Dictionary, kind: String) -> String:
	if c.get("queen", "") != "viva":
		return "No hay colonia"
	if c.home == "tubo" or c.moving != "":
		return "Los bichos van en la zona de forrajeo: primero muda la colonia a un hormiguero"
	if c.bugs.filter(func(b): return not b.dead).size() >= Bugs.MAX_LIVE:
		return "Ya hay %d bichos vivos sueltos: espera a que los cacen" % Bugs.MAX_LIVE
	c.bugs.append({"k": kind, "hp": Bugs.BUGS[kind].hp, "dead": false, "food": 0.0, "rot": 0.0})
	return ""


## ¿Hay algún bicho cazado pudriéndose en la arena? Atrae ácaros, como los restos de grillo.
static func rotten_bugs(c: Dictionary) -> bool:
	return c.bugs.any(func(b): return b.dead and b.rot > Bugs.ROT_DAYS)


## Pone o rellena el bebedero de la zona de forrajeo.
static func fill_dish(c: Dictionary) -> String:
	if c.get("queen", "") != "viva":
		return "No hay colonia"
	if c.home == "tubo" or c.moving != "":
		return "El bebedero va en la zona de forrajeo de un hormiguero"
	c.dish = Bugs.DISH_DAYS
	c.warned.erase("bebedero")
	return ""


## Bichos sueltos, para la vista de observación: "Sueltos: grillo vivo, araña · Cazados: mosca".
static func bugs_text(c: Dictionary) -> String:
	var t := ""
	for dead in [false, true]:
		var names: Array = c.bugs.filter(func(b): return b.dead == dead).map(func(b): return Bugs.BUGS[b.k].name.to_lower() \
			+ ("" if not dead else " (podrido)" if b.rot > Bugs.ROT_DAYS else " (comiéndoselo)" if b.food > 0.0 else " (restos)"))
		if not names.is_empty():
			t += (" · " if t != "" else "") + ("Cazados: " if dead else "Sueltos: ") + ", ".join(names)
	if c.dish >= 0.0:
		t += (" · " if t != "" else "") + "Bebedero: %d días de agua" % int(ceil(c.dish))
	return t


static func _remove_one(c: Dictionary, stage: String) -> void:
	for b in c.brood:
		if b.s == stage:
			c.brood.erase(b)
			return


## ¿Le interesan las semillas? (Messor y las híbridas granívoras)
static func eats_seeds(c: Dictionary) -> bool:
	return c.species == "messor_barbarus" or species(c.species).get("effect", {}).get("seeds", false)


## Dar de comer. Devuelve "" o por qué no se puede.
static func feed(c: Dictionary, food: String) -> String:
	if c.get("queen", "") != "viva":
		return "No hay colonia"
	if c.workers == 0:
		return "La reina es claustral: no come hasta que nazcan las primeras obreras"
	match food:
		"miel":
			c.sugar = 0.0
		"grillos":
			c.protein = 0.0
			c.leftover = 0.0 # se lo comen en un par de días; luego hay que retirar los restos
			c.waste += 1.0 # cáscaras que las basureras sacan fuera
		"semillas":
			if not eats_seeds(c):
				return "A esta especie no le interesan las semillas"
			c.protein = 0.0
	c.stress = minf(1.0, c.stress + 0.05) # abrir el tubo molesta un poco
	return ""


## Conecta el tubo a un hormiguero nuevo para que se vayan mudando.
static func connect_nest(c: Dictionary, nest: String) -> String:
	if c.get("queen", "") != "viva":
		return "No hay colonia"
	if c.home != "tubo" or c.moving != "":
		return "Ya está en un hormiguero"
	c.moving = nest
	c.move_p = 0.0
	c.nest_water = NEST_WATER[nest]
	c.nest_water_total = NEST_WATER[nest]
	return ""


## Humedecer el yeso o rellenar la torre de agua del acrílico.
static func water_nest(c: Dictionary) -> String:
	if c.moving != "":
		c.nest_water = c.nest_water_total
	elif c.home != "tubo":
		c.water_left = c.water_total
		c.dry_hours = 0.0
		c.warned.erase("seco")
	else:
		return "El tubo no se rellena: múdala a un tubo nuevo"
	return ""


## Fin del invierno (1 de marzo): si la especie necesita hibernar y no lo hizo, la reina pone menos este año.
static func end_winter(c: Dictionary) -> Array:
	var ev := []
	var sp := species(c.species)
	if c.queen == "viva" and sp.hibernate and c.age_h >= 24.0 * 60.0:
		if c.hib_days >= HIBERNATION_DAYS:
			c.fertility = 1.0
			ev.append("La reina de %s ha hibernado bien: este año pondrá a tope." % sp.name)
		else:
			c.fertility = 0.5
			ev.append("La reina de %s no ha hibernado (%d de %d días en frío): este año pondrá la mitad." % [
				sp.name, int(c.hib_days), int(HIBERNATION_DAYS)])
	c.hib_days = 0.0
	return ev


static func clean(c: Dictionary) -> void:
	c.leftover = -1.0
	c.waste = 0.0
	c.bugs = c.bugs.filter(func(b): return not b.dead) # también se retiran los bichos cazados
	c.stress = minf(1.0, c.stress + 0.1)


## Humedad aproximada dentro del tubo.
static func humidity(c: Dictionary) -> int:
	return 75 if c.water_left > 5.0 else (50 if c.water_left > 0.0 else 25)


static func _warn(c: Dictionary, ev: Array, key: String, text: String) -> void:
	if key not in c.warned:
		c.warned.append(key)
		ev.append(text)


static func _die(c: Dictionary, ev: Array, text: String) -> Array:
	c.queen = "muerta"
	ev.append(text)
	return ev


## Resumen del tubo. Sin lupa se ve lo grueso; con lupa (inspect), todo.
static func summary(c: Dictionary, inspect := true) -> String:
	if c.queen == "":
		return "Tubo vacío · agua %s, algodón %s" % [c.water, c.cotton]
	var sp := species(c.species)
	if c.queen == "muerta":
		return "%s · la reina ha muerto" % sp.name
	var visible := []
	if c.mold >= 0.3:
		visible.append("moho")
	if c.water_left <= 5.0:
		visible.append("poca agua")
	if c.leftover > 2.0 or rotten_bugs(c):
		visible.append("restos podridos")
	if c.covered:
		visible.append("tapado")
	if c.hibernating:
		visible.append("hibernando")
	if c.alates > 0:
		visible.append("%d alados" % c.alates)
	var extra := (" · " + ", ".join(visible)) if not visible.is_empty() else ""
	if not inspect or c.covered:
		var brood := "con cría" if not c.brood.is_empty() else "sin cría"
		return "%s · %s · obreras: %s%s" % [sp.name, brood, str(c.workers) if c.workers < 5 else "unas %d" % (c.workers / 5 * 5), extra]
	var majors := ""
	if c.majors > 0:
		majors = " (%d %s)" % [c.majors, "soldados" if sp.poly.caste == "soldado" else "mayores"]
	return "%s · huevos %d · larvas %d · pupas %d · obreras %d/%d%s%s" % [
		sp.name, count(c, "huevo"), count(c, "larva"), count(c, "pupa"), c.workers, capacity(c), majors, extra]


static func health(c: Dictionary) -> String:
	var water: String = WATER_NAMES[c.home]
	var t := "%s: %d días · Moho: %d%% · Estrés: %d%%" % [water, int(c.water_left), int(c.mold * 100), int(c.stress * 100)]
	if c.moving != "":
		t += " · Mudanza: %d%% (hormiguero: %d días de agua)" % [int(c.move_p * 100), int(c.nest_water)]
	if c.workers > 0:
		t += " · Azúcar: %s · Proteína: %s" % [_need(c.sugar), _need(c.protein)]
	if c.waste > 8.0:
		t += " · basura"
	if c.mites:
		t += " · ¡ÁCAROS!"
	if species(c.species).hibernate:
		t += " · Frío: %d/%d días" % [int(c.hib_days), int(HIBERNATION_DAYS)]
	if c.fertility < 1.0:
		t += " · puesta a la mitad"
	return t


static func _need(v: float) -> String:
	return "bien" if v < 0.4 else ("algo de hambre" if v < 0.7 else "¡hambre!")
