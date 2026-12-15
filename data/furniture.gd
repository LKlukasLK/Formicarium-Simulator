extends RefCounted
## Muebles para colonias que se compran en la tienda (parte 2). Cada uno añade huecos para tubos u
## hormigueros. Los huecos 0-5 son del escritorio y 6-11 de la balda extra; los de los muebles van
## después, en el orden de esta lista.
## pos: centro del mueble en el suelo · yaw: hacia dónde mira su frente (0 = +Z, hacia el centro
## de la casa desde el fondo) · width/depth/height en metros · temp: °C fijos (vitrina climatizada).

const FIRST_SLOT := 12
const SPACING := 0.2 # entre tubos, como en el escritorio
const FRONT := 0.15 # los tubos van delante; el hormiguero detrás

const ITEMS := [
	{"id": "mesa_auxiliar", "name": "Mesa auxiliar", "slots": 4, "pos": Vector3(2.2, 0, -1.3), "yaw": -PI / 2.0,
		"width": 1.0, "depth": 0.6, "height": 0.72, "wood": Color(0.62, 0.45, 0.28)},
	{"id": "mesa_grande", "name": "Mesa de trabajo grande", "slots": 6, "pos": Vector3(-1.1, 0, 2.15), "yaw": PI,
		"width": 1.4, "depth": 0.6, "height": 0.75, "wood": Color(0.32, 0.2, 0.12)},
	{"id": "vitrina", "name": "Vitrina climatizada", "slots": 4, "pos": Vector3(-2.15, 0, 0.6), "yaw": PI / 2.0,
		"width": 0.9, "depth": 0.6, "height": 0.7, "wood": Color(0.2, 0.2, 0.22), "temp": 26.0},
]


static func total_slots() -> int:
	var n := FIRST_SLOT
	for f in ITEMS:
		n += f.slots
	return n


## Mueble al que pertenece un hueco (o {} si es del escritorio o de la balda).
static func of_slot(slot: int) -> Dictionary:
	var first := FIRST_SLOT
	for f in ITEMS:
		if slot >= first and slot < first + f.slots:
			return f
		first += f.slots
	return {}


## Primer hueco de un mueble.
static func first_slot(id: String) -> int:
	var first := FIRST_SLOT
	for f in ITEMS:
		if f.id == id:
			return first
		first += f.slots
	return -1


## Posición y giro de un hueco de mueble: el tubo va a lo largo del frente, sobre el tablero.
static func slot_transform(slot: int) -> Transform3D:
	var f := of_slot(slot)
	var k := slot - first_slot(f.id)
	var local := Vector3((k - (f.slots - 1) / 2.0) * SPACING, f.height + 0.035, FRONT)
	var b := Basis(Vector3.UP, f.yaw)
	return Transform3D(b, f.pos + b * local)
