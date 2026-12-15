extends Control
## Tablón de encargos de la plaza (fase 4): lo que piden los criadores y tus encargos aceptados.
## Se entregan en persona: hablando con quien te lo pidió.

const UiTheme := preload("res://scripts/ui_theme.gd")
const Requests := preload("res://data/requests.gd")

var title := Label.new()
var offers_col := VBoxContainer.new()
var mine_col := VBoxContainer.new()
var message := Label.new()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.paper(self)
	title.position = Vector2(30, 14)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	add_child(title)
	offers_col.position = Vector2(30, 56)
	offers_col.add_theme_constant_override("separation", 6)
	add_child(offers_col)
	mine_col.position = Vector2(600, 56)
	mine_col.add_theme_constant_override("separation", 6)
	add_child(mine_col)
	message.position = Vector2(30, get_viewport_rect().size.y - 34)
	message.add_theme_color_override("font_color", UiTheme.ACCENT)
	add_child(message)


func open() -> void:
	GameState.refresh_offers()
	visible = true
	message.text = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()


func close() -> void:
	visible = false


func refresh() -> void:
	var g := GameState
	title.text = "Tablón de encargos  ·  Reputación %d (%s)   [Esc] cerrar" % [g.reputation, Requests.title(g.reputation)]
	for ch in offers_col.get_children() + mine_col.get_children():
		ch.get_parent().remove_child(ch)
		ch.queue_free()
	offers_col.add_child(_label("SE BUSCA", 0, 16, UiTheme.ACCENT))
	if g.offers.is_empty():
		offers_col.add_child(_label("No hay encargos nuevos. Vuelve en unos días.", 540, 14, UiTheme.MUTED))
	for i in g.offers.size():
		var o: Dictionary = g.offers[i]
		var col := VBoxContainer.new()
		col.add_child(_label("«%s»" % o.text, 520, 15, UiTheme.TEXT))
		col.add_child(_label("%s  ·  plazo %d días  ·  %.0f € y +%d de reputación" % [o.who, int(o.days), o.money, int(o.rep)], 520, 13, UiTheme.MUTED))
		var b := Button.new()
		b.text = "Aceptar"
		b.disabled = g.requests.size() >= Requests.MAX_ACTIVE
		b.pressed.connect(_accept.bind(i))
		col.add_child(b)
		offers_col.add_child(_card(col, 540))
	mine_col.add_child(_label("TUS ENCARGOS (%d/%d)" % [g.requests.size(), Requests.MAX_ACTIVE], 0, 16, UiTheme.ACCENT))
	if g.requests.is_empty():
		mine_col.add_child(_label("Ninguno todavía. Acepta alguno del tablón.", 500, 14, UiTheme.MUTED))
	for r in g.requests:
		var col := VBoxContainer.new()
		var what: String = "reina sin alas de %s" % g.species(r.species).name if r.kind == "reina" \
			else "colonia de %s con %d obreras" % [g.species(r.species).name, int(r.workers)]
		col.add_child(_label("%s: %s" % [r.who, what], 490, 15, UiTheme.TEXT))
		var ready := not Requests.source(g, r).is_empty()
		col.add_child(_label("✔ Ya lo tienes: llévaselo a %s" % r.who if ready else "Todavía no lo tienes", 490, 14, UiTheme.GOOD if ready else UiTheme.WARN))
		col.add_child(_label("Quedan %d días  ·  %.0f € y +%d de reputación" % [int(r.due) - g.abs_day(), r.money, int(r.rep)], 490, 13, UiTheme.MUTED))
		mine_col.add_child(_card(col, 510))


func _accept(i: int) -> void:
	var err := GameState.accept_request(i)
	message.text = err if err != "" else "Encargo aceptado. Cuando lo tengas, habla con quien te lo pidió."
	refresh()


func _card(content: Control, width: float) -> PanelContainer:
	var p := PanelContainer.new()
	var st := UiTheme.box(UiTheme.CARD, 6, 10, UiTheme.WOOD, 1)
	st.border_width_top = 4 # como una nota clavada en el tablón
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(width, 0)
	p.add_child(content)
	return p


func _label(text: String, width: float, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if width > 0.0:
		l.custom_minimum_size = Vector2(width, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
