extends RefCounted
## Especies del juego. Datos aproximados de vuelos nupciales en jardines del sur de Europa;
## se pueden ajustar sin tocar el código.
##   months: meses de vuelo nupcial · hours: [desde, hasta) (puede cruzar medianoche)
##   temp: rango ideal °C · zones: zonas del jardín donde suelen caer · base: reinas/hora en el mejor caso
##   sizes: longitud real en metros · colors: [cabeza, tórax, gáster] · desc: texto de la enciclopedia
##   brood: días a 25 °C de [huevo, larva, pupa] · batch: huevos de la primera puesta · cocoon: pupas con capullo
##   hibernate: necesita invierno en frío · poly: casta grande (obreras mayores o soldados): qué fracción
##   de las obreras nuevas, a partir de cuántas obreras, tamaño en m y cuánto más grande la cabeza

const SPECIES := [
	{"id": "lasius_niger", "hibernate": true, "poly": {}, "brood": [12, 14, 14], "batch": 15, "cocoon": true, "desc": "La hormiga negra de jardín. Muy resistente y perfecta para empezar: colonias grandes y tranquilas.",
		"name": "Lasius niger", "rarity": "Común",
		"months": [6, 7, 8], "hours": [16, 21], "temp": [19, 28], "zones": ["Césped", "Baldosas"], "base": 8.0,
		"sizes": {"reina": 0.009, "obrera": 0.004, "macho": 0.0045},
		"colors": [Color(0.12, 0.09, 0.07), Color(0.18, 0.13, 0.09), Color(0.1, 0.08, 0.06)]},
	{"id": "messor_barbarus", "hibernate": false, "poly": {"caste": "mayor", "frac": 0.2, "from": 30, "size": 0.012, "head": 1.7}, "brood": [12, 16, 16], "batch": 20, "cocoon": false, "desc": "Hormiga granívora: guarda semillas en el nido. Las obreras grandes tienen la cabeza roja y enorme.",
		"name": "Messor barbarus", "rarity": "Común",
		"months": [10, 11], "hours": [10, 15], "temp": [15, 24], "zones": ["Tierra", "Base del muro"], "base": 5.0,
		"sizes": {"reina": 0.015, "obrera": 0.007, "macho": 0.009},
		"colors": [Color(0.55, 0.12, 0.08), Color(0.08, 0.06, 0.05), Color(0.06, 0.05, 0.05)]},
	{"id": "pheidole_pallidula", "hibernate": false, "poly": {"caste": "soldado", "frac": 0.12, "from": 15, "size": 0.0045, "head": 2.3}, "brood": [10, 12, 10], "batch": 15, "cocoon": false, "desc": "Pequeña y rápida, con soldados de cabeza gigante para partir semillas. Vuela al anochecer.",
		"name": "Pheidole pallidula", "rarity": "Común",
		"months": [7, 8], "hours": [19, 23], "temp": [22, 30], "zones": ["Baldosas", "Tierra"], "base": 6.0,
		"sizes": {"reina": 0.007, "obrera": 0.0025, "macho": 0.005},
		"colors": [Color(0.55, 0.35, 0.18), Color(0.6, 0.4, 0.2), Color(0.45, 0.28, 0.15)]},
	{"id": "tetramorium", "hibernate": true, "poly": {}, "brood": [10, 14, 12], "batch": 15, "cocoon": false, "desc": "La hormiga de las baldosas. Pequeña y peleona, crea colonias muy numerosas.",
		"name": "Tetramorium sp.", "rarity": "Común",
		"months": [6, 7], "hours": [8, 12], "temp": [20, 28], "zones": ["Baldosas", "Césped"], "base": 4.0,
		"sizes": {"reina": 0.007, "obrera": 0.003, "macho": 0.006},
		"colors": [Color(0.22, 0.13, 0.08), Color(0.25, 0.15, 0.09), Color(0.12, 0.08, 0.06)]},
	{"id": "camponotus", "hibernate": true, "poly": {"caste": "mayor", "frac": 0.25, "from": 25, "size": 0.014, "head": 1.6}, "brood": [15, 20, 20], "batch": 10, "cocoon": true, "desc": "Hormiga carpintera, de las más grandes. Crece despacio, pero las obreras son espectaculares.",
		"name": "Camponotus sp.", "rarity": "Poco común",
		"months": [5, 6], "hours": [18, 22], "temp": [18, 26], "zones": ["Base del muro", "Césped"], "base": 2.0,
		"sizes": {"reina": 0.016, "obrera": 0.009, "macho": 0.009},
		"colors": [Color(0.1, 0.08, 0.07), Color(0.45, 0.15, 0.1), Color(0.08, 0.07, 0.06)]},
	{"id": "crematogaster_scutellaris", "hibernate": true, "poly": {}, "brood": [12, 14, 14], "batch": 15, "cocoon": false, "desc": "Cabeza roja y gáster negro en forma de corazón que levanta cuando se asusta. Anida en madera.",
		"name": "Crematogaster scutellaris", "rarity": "Rara",
		"months": [9, 10], "hours": [11, 16], "temp": [20, 28], "zones": ["Base del muro"], "base": 1.0,
		"sizes": {"reina": 0.01, "obrera": 0.0045, "macho": 0.005},
		"colors": [Color(0.6, 0.15, 0.1), Color(0.5, 0.13, 0.09), Color(0.07, 0.06, 0.05)]},
]
