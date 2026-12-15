extends RefCounted
## Economía viva del mercado (fase 5): demanda que sube y baja, colonias de otros criadores a la venta
## y subasta de los sábados. Los números se pueden ajustar sin tocar el código.

const WEEKDAYS := ["lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo"]
const AUCTION_DAY := 5 # sábado

# Demanda por especie (multiplica el precio): fuera de su época de vuelo escasean y se pagan más;
# en plena época hay reinas por todas partes. Cada venta de la misma especie la hunde un poco.
const DEMAND_MIN := 0.6
const DEMAND_MAX := 1.5
const DEMAND_OFF_SEASON := 1.25
const DEMAND_IN_SEASON := 0.85
const SALE_DROP := 0.12 # lo que baja por cada colonia que vendes de esa especie
const RECOVERY := 0.15 # cada día vuelve un 15 % hacia lo normal de la estación

# Colonias a la venta en el puesto de Rosa (se renuevan cada 3 días)
const STOCK_SIZE := 3
const STOCK_DAYS := 3
const MARKUP := 1.35 # comprar cuesta más de lo que te darían al vender
const REP_NEEDED := {"Común": 0, "Poco común": 5, "Rara": 15} # Rosa reserva las buenas para criadores con fama
const SELLERS := ["un criador de La Orotava", "Tomás", "Don Ramón", "una tienda de Santa Cruz", "Lucía", "un aficionado de La Laguna"]

# Subasta del sábado: una colonia buena; pujan vecinos con un tope secreto
const RIVALS := ["Don Ramón", "Aurelio", "Tomás"]
const AUCTION_HYBRID := 0.35 # si ya has criado alguna híbrida, a veces se subasta una
const AUCTION_START := 0.8 # la puja empieza en el 80 % de lo que vale
const RIVAL_MAX := [0.85, 1.55] # cada rival pagaría como mucho entre el 85 % y el 155 % de lo que vale


## Qué paso subir en cada puja: el 10 % de la puja actual, mínimo 2 €.
static func bid_step(bid: float) -> float:
	return maxf(2.0, snappedf(bid * 0.1, 1.0))


## Demanda en palabras, para el puesto.
static func demand_label(d: float) -> String:
	if d >= 1.15:
		return "alta"
	if d <= 0.85:
		return "baja"
	return "normal"
