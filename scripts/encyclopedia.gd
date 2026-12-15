extends Control
## Enciclopedia y botes (Tab). Las especies se desbloquean al capturar una. [H] cambia a la página
## de las especies híbridas (las de la mesa de cruces).

const SPECIES := preload("res://data/species.gd").SPECIES
const UiTheme := preload("res://scripts/ui_theme.gd")
const HYBRIDS := preload("res://data/hybrids.gd")
const CASTE_NAMES := {"reina": "reina sin alas", "reina_alada": "reina con alas", "macho": "macho", "obrera": "obrera"}
const CASTE_INFO := {
	"reina": "Reina sin alas: se las quitó tras el vuelo nupcial, casi seguro está fecundada. ¡Sirve para fundar una colonia!",
	"reina_alada": "Reina con alas: tórax grande y alas. Puede que aún no esté fecundada.",
	"macho": "Macho: pequeño, con alas y cabeza diminuta. Vive pocos días y no sirve para criar.",
	"obrera": "Obrera: sin alas y pequeña. Sola no puede fundar una colonia.",
}

var label := Label.new()
var cards := GridContainer.new() # fichas de especies en 2 columnas
var hybrids_page := false


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.paper(self)
	label.position = Vector2(40, 24)
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", UiTheme.ACCENT)
	add_child(label)
	cards.columns = 2
	cards.position = Vector2(40, 200)
	cards.add_theme_constant_override("h_separation", 30)
	cards.add_theme_constant_override("v_separation", 10)
	add_child(cards)


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()


static func species_by_id(id: String) -> Dictionary:
	for sp in SPECIES:
		if sp.id == id:
			return sp
	return {}


static func caste_name(caste: String) -> String:
	return CASTE_NAMES[caste]


## "reina sin alas" → "Reina sin alas"
static func caste_title(caste: String) -> String:
	var n: String = CASTE_NAMES[caste]
	return n[0].to_upper() + n.substr(1)


func flip_page() -> void:
	hybrids_page = not hybrids_page
	refresh()


func refresh() -> void:
	var g := GameState
	for ch in cards.get_children():
		cards.remove_child(ch)
		ch.queue_free()
	if hybrids_page:
		label.text = "ESPECIES HÍBRIDAS (%d/%d conseguidas)   [H] especies del jardín   [Tab] cerrar" % [g.hybrids_bred.size(), HYBRIDS.HYBRIDS.size()]
		for h in HYBRIDS.HYBRIDS:
			_add_card(hybrid_card(h), h.id in g.hybrids_bred, h.colors[1] if g.recipe_known(h) else UiTheme.WOOD)
	else:
		label.text = bottles_text() + "   ·   [H] especies híbridas"
		for sp in SPECIES:
			_add_card(card(sp), g.discovered.has(sp.id), UiTheme.WOOD)
	cards.position.y = label.position.y + label.get_line_count() * label.get_line_height() + 14


## known: las que faltan salen apagadas. border: las híbridas llevan el color de su especie.
func _add_card(text: String, known: bool, border: Color) -> void:
	var card_box := PanelContainer.new()
	card_box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, 10, 8 if hybrids_page else 10, border, 2))
	var c := Label.new()
	c.custom_minimum_size = Vector2((get_viewport_rect().size.x - 150) / 2.0, 0)
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_theme_font_size_override("font_size", 12 if hybrids_page else 13)
	c.text = text
	card_box.add_child(c)
	card_box.modulate = Color.WHITE if known else Color(1, 1, 1, 0.5)
	cards.add_child(card_box)


func hybrid_card(h: Dictionary) -> String:
	var g := GameState
	if not g.recipe_known(h):
		return "???  ·  Híbrida  ·  %s\nConoce a sus dos especies padre para desvelarla." % HYBRIDS.stars(h.stars)
	var head := "%s  ·  Híbrida  ·  %s\nPadres: %s × %s\nEspecial: %s" % [h.name, HYBRIDS.stars(h.stars),
		g.any_species_name(h.parents[0]), g.any_species_name(h.parents[1]), h.perk]
	if h.id not in g.hybrids_bred:
		return head + "\nAún no la has criado: crúzalas en la mesa de cruces."
	return head + "\n" + h.desc


func text() -> String:
	var t := bottles_text()
	for sp in SPECIES:
		t += "\n" + card(sp)
	return t


func bottles_text() -> String:
	var g := GameState
	var t := "BOTES (%d/%d ocupados)   [1-%d] soltar   [Tab] cerrar\n" % [g.captured.size(), g.botes_max, mini(g.botes_max, 9)]
	if g.captured.is_empty():
		t += "   Vacíos. Busca hormigas y pulsa [F] para capturarlas.\n"
	for i in g.captured.size():
		var c: Dictionary = g.captured[i]
		t += "   %d. %s · %s\n" % [i + 1, species_by_id(c.species).name, caste_name(c.caste)]
	t += "\nENCICLOPEDIA (%d/%d especies)" % [g.discovered.size(), SPECIES.size()]
	return t


func card(sp: Dictionary) -> String:
	var g := GameState
	if not g.discovered.has(sp.id):
		return "???  ·  %s\nCaptura una para descubrirla." % sp.rarity
	var months: Array = sp.months.map(func(m): return g.MONTH_NAMES[m - 1])
	var castes := "obreras iguales" if sp.poly.is_empty() else ("obreras y soldados" if sp.poly.caste == "soldado" else "obreras menores y mayores")
	return "%s  ·  %s\n%s\nVuelo nupcial: %s, de %d a %d h, %d–%d °C\nSuele caer en: %s\nReina %.0f mm · obrera %.1f mm · %s · %s\nVisto: %s" % [
		sp.name, sp.rarity, sp.desc, ", ".join(months), sp.hours[0], sp.hours[1], sp.temp[0], sp.temp[1],
		", ".join(sp.zones), sp.sizes.reina * 1000.0, sp.sizes.obrera * 1000.0, castes,
		"hiberna en invierno" if sp.hibernate else "no necesita hibernar",
		", ".join(g.discovered[sp.id].map(func(c): return CASTE_NAMES[c]))]
