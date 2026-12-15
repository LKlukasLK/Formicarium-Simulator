extends RefCounted
## Bichos vivos que se sueltan en la zona de forrajeo de un hormiguero para ver cómo los cazan.
## hp: lo que aguantan (4 obreras le quitan 1 al día) · bite: obreras que mata al día mientras vive
## speed: m/s · hop: da saltos · size: largo, alto y ancho del cuerpo (m) · legs: patas por lado.

const BUGS := {
	"grillo_vivo": {"name": "Grillo vivo", "a": "un grillo", "hp": 3.0, "bite": 0.0, "speed": 0.012, "hop": true,
		"size": Vector3(0.014, 0.005, 0.005), "color": Color(0.32, 0.22, 0.12), "legs": 3, "antennae": 0.014},
	"cochinilla": {"name": "Cochinilla", "a": "una cochinilla", "hp": 5.0, "bite": 0.0, "speed": 0.005, "hop": false,
		"size": Vector3(0.009, 0.003, 0.006), "color": Color(0.45, 0.45, 0.48), "legs": 7, "antennae": 0.004},
	"tenebrio": {"name": "Gusano de la harina", "a": "un gusano de la harina", "hp": 2.0, "bite": 0.0, "speed": 0.003, "hop": false,
		"size": Vector3(0.016, 0.003, 0.003), "color": Color(0.8, 0.6, 0.3), "legs": 3, "antennae": 0.0},
	"mosca": {"name": "Mosca", "a": "una mosca", "hp": 1.0, "bite": 0.0, "speed": 0.02, "hop": true,
		"size": Vector3(0.007, 0.003, 0.003), "color": Color(0.12, 0.12, 0.14), "legs": 3, "antennae": 0.0},
	"arana": {"name": "Araña", "a": "una araña", "hp": 4.0, "bite": 1.0, "speed": 0.015, "hop": false,
		"size": Vector3(0.006, 0.004, 0.005), "color": Color(0.2, 0.15, 0.1), "legs": 4, "antennae": 0.0},
}
const MAX_LIVE := 4 # bichos vivos a la vez en una zona de forrajeo
const DISH_DAYS := 7.0 # días que dura el agua del bebedero a 22 °C
