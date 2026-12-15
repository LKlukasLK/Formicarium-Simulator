extends RefCounted
## Bichos vivos que se sueltan en la zona de forrajeo de un hormiguero para ver cómo los cazan.
## hp: lo que aguantan (4 obreras le quitan 1 al día) · bite: obreras que mata al día mientras vive
## speed: m/s · hop: da saltos · size: largo, alto y ancho del cuerpo (m).
## food: proteína que da al cazarlo (1 = una ración de grillos: quita toda el hambre de proteína).
## Los modelos 3D están en scenes/ant/bug.gd.

const BUGS := {
	"grillo_vivo": {"name": "Grillo vivo", "a": "un grillo", "hp": 3.0, "bite": 0.0, "speed": 0.012, "hop": true, "food": 1.0,
		"size": Vector3(0.014, 0.0045, 0.005)},
	"cochinilla": {"name": "Cochinilla", "a": "una cochinilla", "hp": 5.0, "bite": 0.0, "speed": 0.005, "hop": false, "food": 0.6,
		"size": Vector3(0.009, 0.0026, 0.006)},
	"tenebrio": {"name": "Gusano de la harina", "a": "un gusano de la harina", "hp": 2.0, "bite": 0.0, "speed": 0.003, "hop": false, "food": 0.8,
		"size": Vector3(0.016, 0.0025, 0.003)},
	"mosca": {"name": "Mosca", "a": "una mosca", "hp": 1.0, "bite": 0.0, "speed": 0.02, "hop": true, "food": 0.3,
		"size": Vector3(0.007, 0.0036, 0.003)},
	"arana": {"name": "Araña", "a": "una araña", "hp": 4.0, "bite": 1.0, "speed": 0.015, "hop": false, "food": 0.5,
		"size": Vector3(0.006, 0.0044, 0.005)},
}
const MAX_LIVE := 4 # bichos vivos a la vez en una zona de forrajeo
const EAT_PER_DAY := 0.5 # proteína que sacan al día de un bicho cazado: un grillo les dura 2 días
const ROT_DAYS := 4.0 # días tras cazarlo en que lo que queda se pudre y atrae ácaros si no se limpia
const DISH_DAYS := 7.0 # días que dura el agua del bebedero a 22 °C
