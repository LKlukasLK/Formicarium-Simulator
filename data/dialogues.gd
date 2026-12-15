extends RefCounted
## Lo que dice cada vecino (mercado de colonias, fase 2). Cada uno tiene su carácter:
##   intro: la primera vez que hablas con él · hello: saludos · ants: lo que sabe de hormigas
##   chat: charla del día a día · gift: regalo al llegar a ese nivel de amistad (una sola vez)
## La amistad sube un punto el primer rato que hablas con alguien cada día (máximo 5).
## Las frases que dependen de la partida están en live().

const MAX_FRIEND := 5
const LINES := {
	"Doña Carmen": {
		"intro": "¡Ay, el vecino nuevo de la casa del jardín! Yo soy Carmen. Si necesitas algo, aquí estoy, que llevo setenta años en esta calle.",
		"hello": ["¡Buenas, mi niño!", "¿Otra vez por aquí? Así me gusta, que se vea gente.", "Ay, qué calor hace hoy… o qué fresco, ya ni sé."],
		"ants": ["A mí las hormigas me entran en la cocina por la ventana. Con un poco de canela se van, ¿sabes?",
			"Mi marido, que en paz descanse, decía que donde hay hormigas negras hay tierra buena.",
			"Tú no me traigas hormigas a casa, ¿eh? Que te conozco."],
		"chat": ["El cartero hoy ha vuelto a llegar tarde. Ese Paco…", "En la plaza ponen mercado los domingos. Bueno, ponían.",
			"Mi nieta estudia en La Laguna. Algún día te la presento."],
		"gift": {"level": 2, "money": 5.0, "text": "Toma, cinco euritos para tus bichos. No le digas nada a nadie."},
	},
	"Paco": {
		"intro": "¡Hombre, el del jardín grande! Soy Paco, el cartero. Todos tus paquetes de la Hormitienda pasan por mis manos.",
		"hello": ["¡Qué hay!", "Ando liado, que hoy hay mucho reparto.", "¡Buenas! ¿Esperas algo?"],
		"ants": ["Una vez se me abrió un paquete de hormigas en la furgoneta. No te digo más.",
			"Los tubos de ensayo los mando bien envueltos, tranquilo, que no se rompe ninguno."],
		"chat": ["Dicen que en el monte hay hormigas que no se ven por aquí abajo.", "El bar de Marta tiene el mejor barraquito del pueblo."],
		"gift": {"level": 3, "item": "tubo_20", "qty": 1, "text": "Esto sobró de un reparto y nadie lo reclamó. Un tubo de 20 mm, para ti."},
	},
	"Lucía": {
		"intro": "Hola, soy Lucía. Hago la tesis sobre hormigas de Canarias. ¡Qué bien que alguien más del pueblo las críe!",
		"hello": ["¡Hola! ¿Has visto algún vuelo nupcial?", "Ey, ¿qué tal tus colonias?", "¡Hola! Justo estaba apuntando cosas."],
		"ants": ["Las reinas se arrancan las alas con las patas después de aparearse. Por eso una reina sin alas casi seguro está fecundada.",
			"La reina de Lasius niger puede vivir casi treinta años. Más que muchos perros.",
			"Las obreras más viejas son las que salen a buscar comida: es el trabajo más peligroso.",
			"Las Messor guardan semillas en el nido y las mastican para hacer 'pan de hormiga' para las larvas.",
			"Con temperatura alta, entre 25 y 28 °C, la cría crece mucho más rápido."],
		"chat": ["Esta semana he contado 300 nidos en un barranco. Me duele la espalda.", "Si ves una especie rara, avísame, ¿vale?"],
		"gift": {"level": 3, "item": "grillos", "qty": 3, "text": "Me sobraron grillos del laboratorio. Para tus colonias, que necesitan proteína."},
	},
	"Don Ramón": {
		"intro": "Ramón, para servirle. Crío hormigas desde antes de que usted naciera. A ver qué tal lo hace usted.",
		"hello": ["Buenas.", "Hum. Usted otra vez.", "¿Viene a aprender algo o a hacerme perder el tiempo?"],
		"ants": ["El algodón, bien apretado. Si queda flojo, el agua se escapa y la reina se ahoga.",
			"No mire tanto a sus hormigas con la lupa. Las estresa. Tápelas con cartón y déjelas en paz.",
			"El moho aparece cuando se pudre la comida. Retire los restos de grillo a tiempo.",
			"Cuando la colonia no quepa en el tubo, pásela a un hormiguero. Pero no antes, que se pierden."],
		"chat": ["En mis tiempos no había tiendas de hormigas. Se cazaban en el campo y punto.", "Tengo una colonia de Camponotus con más de mil obreras. Ya la verá."],
		"gift": {"level": 4, "item": "hormiguero_yeso", "qty": 1, "text": "Tenga. Un hormiguero de yeso que hice yo. No lo estropee."},
	},
	"Marta": {
		"intro": "¡Bienvenido! Soy Marta, la del Bar La Hormiga. El nombre ya estaba cuando lo compré, ¿eh? No me mires así.",
		"hello": ["¡Buenas! ¿Un cafecito?", "¡Hola, guapo! ¿Qué te pongo?", "¡Pasa, pasa, que hoy hay croquetas!"],
		"ants": ["En el bar no quiero ni una hormiga. Bueno, salvo las del letrero.",
			"Una vez se me escapó una gota de miel en la terraza y en cinco minutos había un camino de hormigas hasta la calle."],
		"chat": ["Don Ramón viene todas las mañanas y siempre pide lo mismo y siempre se queja.", "Esta noche hay partido. Se llenará el bar."],
		"gift": {"level": 2, "item": "miel", "qty": 2, "text": "Toma, miel de palma de La Gomera. Para ti o para tus hormigas, tú verás."},
	},
	"Tomás": {
		"intro": "¡Hola! Soy Tomás, de la Hormitienda. Seguro que ya me has comprado algo por internet.",
		"hello": ["¡Hola! ¿Necesitas algo de la tienda?", "¡Buenas! Hoy ha llegado género nuevo.", "¡Hey! ¿Qué tal ese tubo?"],
		"ants": ["Para empezar, mejor tubo de 16 mm con agua media. Si la reina es grande, el de 20.",
			"Los hormigueros de yeso hay que mojarlos cada diez días o así. El acrílico aguanta mucho más.",
			"La vitrina climatizada es cara, pero la cría crece rapidísimo a 26 grados."],
		"chat": ["Estoy pensando en poner puestos en la plaza para que la gente venda sus colonias.", "Don Ramón me tiene manía porque vendo hormigueros de acrílico."],
		"gift": {"level": 2, "item": "algodon", "qty": 1, "text": "Toma, un paquete de algodón. Regalo de la casa, cliente fiel."},
	},
	"Aurelio": {
		"intro": "Aurelio. Cuarenta años criando hormigas, y todavía me sorprenden. ¿Tú también te has picado?",
		"hello": ["¡Hola, muchacho!", "¿Qué tal van esas reinas?", "Siéntate un rato conmigo si quieres."],
		"ants": ["La mejor hora para buscar reinas es el día después de llover, cuando el suelo está blando.",
			"Las reinas se esconden debajo de piedras y macetas. Levanta todo lo que veas.",
			"Mi primera colonia fue de Messor. La tuve diecinueve años. Cuando se murió la reina lloré, no me da vergüenza.",
			"Las Lasius hibernan. Si no pasan frío en invierno, al año siguiente se debilitan."],
		"chat": ["Ese Ramón y yo empezamos juntos. Ahora no nos hablamos, por un hormiguero. Cosas de viejos.", "Algún día te enseño mi colección de reinas."],
		"gift": {"level": 3, "item": "termohigro", "qty": 1, "text": "Toma este termohigrómetro. Yo ya tengo tres. Así sabrás la temperatura de verdad."},
	},
}


## Frases que dependen de cómo va tu partida. Devuelve "" si no tiene nada que decir.
static func live(name: String, g) -> String:
	match name:
		"Paco":
			if not g.orders.is_empty():
				var days: int = int(g.orders[0].arrives) - g.abs_day()
				return "Tu paquete de %s llega %s. Lo llevo yo mismo." % [g.item(g.orders[0].id).name,
					"mañana" if days <= 1 else "en %d días" % days]
		"Lucía":
			var now: Array = []
			for sp in g.SPECIES:
				if g.month() in sp.months:
					now.append(sp.name)
			if now.is_empty():
				return "Este mes no vuela ninguna especie de las de por aquí. Aprovecha para cuidar tus colonias."
			return "Este mes vuelan: %s. Búscalas el día después de llover." % ", ".join(now)
		"Don Ramón":
			var best := {}
			for c in g.colonies:
				if c.queen == "viva" and (best.is_empty() or c.workers > best.workers):
					best = c
			if best.is_empty():
				return "¿Todavía no tiene ninguna colonia? Pues ya está tardando."
			if best.workers < 20:
				return "He oído que tiene una colonia de %s con %d obreras. Poca cosa todavía." % [g.species(best.species).name, best.workers]
			return "Esa colonia suya de %s con %d obreras… no está mal. No está nada mal." % [g.species(best.species).name, best.workers]
		"Tomás":
			if g.colonies.is_empty():
				return "Para empezar necesitas un tubo de ensayo, algodón y agua. Lo tienes todo en la tienda [T]."
	return ""
