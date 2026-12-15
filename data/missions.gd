extends RefCounted
## Misiones en orden: la primera sin hacer es el "objetivo" que se ve en pantalla (hace de tutorial).

const MISSIONS := [
	{"id": "captura", "text": "Captura tu primera hormiga", "reward": 5,
		"hint": "En el jardín, agáchate [C], usa la lupa y pulsa [F] junto a una hormiga."},
	{"id": "reina", "text": "Captura una reina sin alas", "reward": 5,
		"hint": "Salen tras un día de lluvia en su época de vuelo; mira la enciclopedia [Tab]."},
	{"id": "kit", "text": "Compra un tubo de ensayo", "reward": 5,
		"hint": "Abre la tienda [T] y pide un tubo, algodón y agua."},
	{"id": "tubo", "text": "Monta un tubo en el estante", "reward": 5,
		"hint": "Entra en casa (lado este del jardín), apunta a un hueco libre y pulsa [E]. Agua media y algodón apretado."},
	{"id": "fundar", "text": "Mete una reina en un tubo", "reward": 5,
		"hint": "Apunta al tubo montado y pulsa [E]."},
	{"id": "huevo", "text": "Consigue el primer huevo", "reward": 5,
		"hint": "Tápala con cartón y apaga el flexo [L]: tranquila, pondrá en un par de días."},
	{"id": "obrera", "text": "Consigue la primera obrera", "reward": 10,
		"hint": "Tarda unas 6 semanas: sube la velocidad del tiempo [+]."},
	{"id": "especies3", "text": "Descubre 3 especies", "reward": 15,
		"hint": "Cada especie vuela en una época distinta del año."},
	{"id": "colonia25", "text": "Ten una colonia de 25 obreras", "reward": 15,
		"hint": "Dales miel y grillos para que la reina siga poniendo."},
	{"id": "vender", "text": "Vende una colonia en el mercado", "reward": 10,
		"hint": "En la plaza del pueblo (sal por la cancela del seto sur), habla con Rosa en su puesto."},
	{"id": "encargo", "text": "Cumple un encargo de un criador", "reward": 15,
		"hint": "Mira el tablón de encargos de la plaza [E], acepta uno y entrégaselo a quien te lo pidió."},
	{"id": "comprar", "text": "Compra una colonia a otro criador", "reward": 10,
		"hint": "Rosa vende colonias de otros criadores en su puesto de la plaza (pestaña Comprar)."},
	{"id": "subasta", "text": "Gana una subasta del sábado", "reward": 25,
		"hint": "Los sábados de 8 a 20 h Rosa subasta una colonia rara. Puja más que los vecinos."},
	{"id": "hormiguero", "text": "Muda una colonia a un hormiguero", "reward": 20,
		"hint": "Compra un hormiguero y conéctalo desde el menú del tubo."},
	{"id": "cazar", "text": "Mira cómo tu colonia caza un bicho", "reward": 15,
		"hint": "Compra un grillo vivo o una cochinilla, suéltalo en la zona de forrajeo y obsérvalo con [V]."},
	{"id": "hibernar", "text": "Haz que una colonia hiberne bien", "reward": 20,
		"hint": "De octubre a marzo, 60 días en el cuarto frío."},
	{"id": "colonia100", "text": "Ten una colonia de 100 obreras", "reward": 30,
		"hint": "Hormiguero, comida, sin estrés y, si su especie lo necesita, hibernación."},
	{"id": "enciclopedia", "text": "Completa la enciclopedia", "reward": 50,
		"hint": "Las raras caen junto al muro en otoño."},
	{"id": "vuelo", "text": "Suelta los alados de tu colonia", "reward": 50,
		"hint": "Una colonia de 60+ obreras cría alados en su época de vuelo."},
	{"id": "hibrido", "text": "Cría tu primera especie híbrida", "reward": 25,
		"hint": "Compra la mesa de cruces, junta puntos de cría vendiendo y con encargos, y cruza dos especies [K]."},
	{"id": "hibridos5", "text": "Cría 5 especies híbridas", "reward": 60,
		"hint": "Las de 2.ª generación necesitan híbridas como padres: mira el árbol de cruces [K]."},
	{"id": "prismatica", "text": "Cría la Formica prismatica", "reward": 150,
		"hint": "La hormiga arcoíris: cruza Aquaformica glacialis con Noctiformica aurora."},
]


static func is_done(id: String, g) -> bool:
	var cols: Array = g.colonies
	match id:
		"captura": return g.stats.captures >= 1
		"reina": return g.stats.queens >= 1
		"kit": return g.has_item("tubo_16") or g.has_item("tubo_20") or g.stats.tubes >= 1
		"tubo": return g.stats.tubes >= 1
		"fundar": return cols.any(func(c): return c.queen != "")
		"huevo": return cols.any(func(c): return c.laid > 0)
		"obrera": return cols.any(func(c): return c.workers > 0)
		"especies3": return g.discovered.size() >= 3
		"colonia25": return cols.any(func(c): return c.workers >= 25)
		"hormiguero": return cols.any(func(c): return c.home != "tubo")
		"vender": return g.stats.sold >= 1
		"encargo": return g.stats.requests >= 1
		"comprar": return g.stats.bought >= 1
		"subasta": return g.stats.auctions >= 1
		"hibernar": return g.stats.hib_ok >= 1
		"cazar": return cols.any(func(c): return c.get("hunted", 0) >= 1)
		"colonia100": return cols.any(func(c): return c.workers >= 100)
		"enciclopedia": return g.discovered.size() >= g.SPECIES.size()
		"vuelo": return g.stats.flights >= 1
		"hibrido": return g.hybrids_bred.size() >= 1
		"hibridos5": return g.hybrids_bred.size() >= 5
		"prismatica": return "formica_prismatica" in g.hybrids_bred
	return false
