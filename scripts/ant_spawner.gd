extends RefCounted
## Cuántas hormigas aparecen según estación, tiempo, temperatura y hora. Funciones puras.
## Reinas/hora = base × estación × tiempo × temperatura × hora

const GS := preload("res://autoload/game_state.gd")
const SPECIES := preload("res://data/species.gd").SPECIES


static func in_hours(h: float, win: Array) -> bool:
	if win[0] <= win[1]:
		return h >= win[0] and h < win[1]
	return h >= win[0] or h < win[1] # ventana que cruza medianoche


## 1 en sus meses de vuelo, 0.15 en el mes de antes o después, 0 el resto.
static func season_factor(sp: Dictionary, month: int) -> float:
	if month in sp.months:
		return 1.0
	for m in sp.months:
		var d: int = (month - m + 12) % 12
		if d == 1 or d == 11:
			return 0.15
	return 0.0


## Con lluvia no vuelan; con viento casi nada; el día después de llover, el triple.
static func weather_factor(weather: int, rained_yesterday: bool) -> float:
	match weather:
		GS.Weather.LLUVIA:
			return 0.0
		GS.Weather.VIENTO:
			return 0.15
	return (3.0 if rained_yesterday else 1.0) * (0.8 if weather == GS.Weather.NUBLADO else 1.0)


## 1 dentro del rango ideal y baja a 0 a 5 °C de distancia.
static func temp_factor(t: float, r: Array) -> float:
	if t >= r[0] and t <= r[1]:
		return 1.0
	return maxf(0.0, 1.0 - minf(absf(t - r[0]), absf(t - r[1])) / 5.0)


## Reinas por hora de juego que aterrizan en todo el jardín.
static func queen_rate(sp: Dictionary, month: int, hour: float, weather: int, temp: float, rained_yesterday: bool) -> float:
	return sp.base * season_factor(sp, month) * weather_factor(weather, rained_yesterday) \
		* temp_factor(temp, sp.temp) * (1.0 if in_hours(hour, sp.hours) else 0.1)


## Obreras sueltas buscando comida por hora. En invierno o con lluvia, ninguna.
static func worker_rate(hour: float, weather: int, temp: float) -> float:
	if weather == GS.Weather.LLUVIA or temp < 10.0 or temp > 36.0:
		return 0.0
	return 6.0 if hour >= 8.0 and hour < 20.0 else 1.5


## ¿Es buen día para vuelos nupciales? (para avisar al jugador sin decirle la especie)
static func is_flight_day(month: int, weather: int, max_temp: float, rained_yesterday: bool) -> bool:
	if not rained_yesterday or weather == GS.Weather.LLUVIA or weather == GS.Weather.VIENTO:
		return false
	for sp in SPECIES:
		if season_factor(sp, month) == 1.0 and temp_factor(max_temp, sp.temp) > 0.5:
			return true
	return false


## Convierte una tasa en número entero: 2.3 → 2, o 3 el 30 % de las veces.
static func roll_count(rng: RandomNumberGenerator, rate: float) -> int:
	var n := int(rate)
	if rng.randf() < rate - n:
		n += 1
	return n


## Especie de un nido según la zona: las que prefieren esa zona son 10 veces más probables.
static func pick_species_for_zone(rng: RandomNumberGenerator, zone: String) -> Dictionary:
	var weights := []
	var total := 0.0
	for sp in SPECIES:
		var w: float = sp.base * (1.0 if zone in sp.zones else 0.1)
		weights.append(w)
		total += w
	var r := rng.randf() * total
	for i in SPECIES.size():
		r -= weights[i]
		if r <= 0.0:
			return SPECIES[i]
	return SPECIES[-1]
