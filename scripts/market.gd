extends Control
## Puesto de colonias de Rosa en la plaza. Vender (fase 3): cuánto te dan por cada colonia y por qué;
## hay que confirmar, una colonia vendida no vuelve. Comprar y Subasta (fase 5): colonias de otros
## criadores y la subasta de los sábados contra los vecinos.

const UiTheme := preload("res://scripts/ui_theme.gd")
const Colony := preload("res://scripts/colony.gd")

var title := Label.new()
var tabs := HBoxContainer.new()
var list := VBoxContainer.new()
var side := VBoxContainer.new()
var message := Label.new()
var _confirm := -1 # hueco (o lote) pendiente de confirmar
var _tab := "vender"


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.paper(self)
	title.position = Vector2(30, 14)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	add_child(title)
	tabs.position = Vector2(30, 52)
	tabs.add_theme_constant_override("separation", 6)
	add_child(tabs)
	list.position = Vector2(30, 96)
	list.add_theme_constant_override("separation", 4)
	add_child(list)
	side.position = Vector2(810, 96)
	side.custom_minimum_size = Vector2(310, 0)
	add_child(side)
	message.position = Vector2(30, get_viewport_rect().size.y - 34)
	message.add_theme_color_override("font_color", UiTheme.ACCENT)
	add_child(message)


func open() -> void:
	visible = true
	_confirm = -1
	_tab = "vender"
	message.text = ""
	GameState.refresh_stock()
	GameState.refresh_auction()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()


func close() -> void:
	visible = false


func refresh() -> void:
	var g := GameState
	title.text = "Puesto de colonias de Rosa  ·  Hoy es %s  ·  Saldo: %.2f €   [Esc] cerrar" % [g.weekday_name(), g.money]
	for ch in list.get_children() + side.get_children() + tabs.get_children():
		ch.get_parent().remove_child(ch)
		ch.queue_free()
	for t in [["vender", "Tus colonias"], ["comprar", "Colonias a la venta"], ["subasta", "Subasta del sábado" + ("  ·  ¡HOY!" if g.auction_live() else "")]]:
		var tb := Button.new()
		tb.text = t[1]
		tb.toggle_mode = true
		tb.button_pressed = _tab == t[0]
		tb.custom_minimum_size = Vector2(190, 0)
		tb.pressed.connect(_show_tab.bind(t[0]))
		tabs.add_child(tb)
	match _tab:
		"comprar": _buy_tab()
		"subasta": _auction_tab()
		_: _sell_tab()
	side.add_child(_label("\n" + ("Abierto hasta las %d h." % g.MARKET_HOURS[1] if g.market_open()
		else "Cerrado. Rosa abre de %d a %d h." % g.MARKET_HOURS), 330, 14, UiTheme.MUTED if g.market_open() else UiTheme.WARN))


func _show_tab(tab: String) -> void:
	_tab = tab
	_confirm = -1
	message.text = ""
	refresh()


func _sell_tab() -> void:
	var g := GameState
	var selling := g.colonies.filter(func(c): return c.queen != "")
	if selling.is_empty():
		list.add_child(_label("No tienes colonias para vender. Cría alguna en casa y vuelve.", 0, 16, UiTheme.MUTED))
	for c in selling:
		var p := g.colony_price(c)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info := VBoxContainer.new()
		info.add_child(_label("%s  ·  hueco %d  ·  %s" % [g.species(c.species).name, int(c.slot) + 1, Colony.NEST_NAMES[c.home]], 430, 16, UiTheme.TEXT))
		var detail := "reina viva · %d obreras · %d en cría · salud %d %% · demanda %s" % [c.workers, c.brood.size(),
			int(p.get("health", 0.0) * 100), g.ECON.demand_label(g.demand_of(c.species))] \
			if not p.get("queenless", false) else "sin reina: solo quedan %d obreras" % c.workers
		info.add_child(_label(detail, 430, 13, UiTheme.MUTED))
		row.add_child(info)
		row.add_child(_label("%.2f €" % p.total, 90, 18, UiTheme.GOOD))
		var b := Button.new()
		var slot := int(c.slot)
		b.text = "¿Seguro? Confirmar" if _confirm == slot else "Vender"
		b.custom_minimum_size = Vector2(170, 0)
		b.disabled = not g.market_open() or c.moving != ""
		b.pressed.connect(_sell.bind(slot))
		row.add_child(b)
		list.add_child(_card(row))
	side.add_child(_label("CÓMO SE PONE EL PRECIO", 0, 15, UiTheme.ACCENT))
	for t in ["Especie: las raras valen mucho más.", "Obreras: cuantas más, mejor.", "Cría: huevos, larvas y pupas suman.",
			"Hormiguero: una colonia ya instalada vale más (el hormiguero te lo quedas).",
			"Salud: el estrés, el moho, los ácaros y el hambre bajan el precio.",
			"Demanda: fuera de su época de vuelo se paga más; si vendes muchas de la misma especie, baja."]:
		side.add_child(_label("·  " + t, 310, 13, UiTheme.TEXT))
	side.add_child(_label("\nDEMANDA HOY", 0, 15, UiTheme.ACCENT))
	for sp in g.SPECIES:
		var d := g.demand_of(sp.id)
		side.add_child(_label("%s: %s (×%.2f)" % [sp.name, g.ECON.demand_label(d), d], 310, 13,
			UiTheme.GOOD if d >= 1.15 else (UiTheme.WARN if d <= 0.85 else UiTheme.TEXT)))


## Colonias de otros criadores: llegan en su propio tubo al primer hueco libre de casa.
func _buy_tab() -> void:
	var g := GameState
	if g.stock.is_empty():
		list.add_child(_label("A Rosa no le quedan colonias. Trae más cada 3 días.", 0, 16, UiTheme.MUTED))
	for i in g.stock.size():
		var lot: Dictionary = g.stock[i]
		var sp: Dictionary = g.species(lot.species)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info := VBoxContainer.new()
		info.add_child(_label("%s  ·  %s" % [sp.name, sp.rarity], 430, 16, UiTheme.TEXT))
		info.add_child(_label("reina fecundada · %d obreras · %d en cría · de %s" % [lot.workers, lot.brood, lot.seller], 430, 13, UiTheme.MUTED))
		row.add_child(info)
		row.add_child(_label("%.2f €" % g.buy_price(lot), 90, 18, UiTheme.WARN))
		var need := int(g.ECON.REP_NEEDED[sp.rarity])
		var b := Button.new()
		b.text = ("Reputación %d" % need) if g.reputation < need else ("¿Seguro? Confirmar" if _confirm == i else "Comprar")
		b.custom_minimum_size = Vector2(170, 0)
		b.disabled = not g.market_open() or g.reputation < need
		b.pressed.connect(_buy.bind(i))
		row.add_child(b)
		list.add_child(_card(row))
	side.add_child(_label("COMPRAR COLONIAS", 0, 15, UiTheme.ACCENT))
	for t in ["Llegan en un tubo grande a tu primer hueco libre de casa, ya con obreras.",
			"Cuestan algo más de lo que te darían por venderlas.", "Rosa trae colonias nuevas cada 3 días.",
			"Las poco comunes y las raras solo se las vende a criadores con fama (reputación %d y %d). Cumple encargos para subirla." % [
				g.ECON.REP_NEEDED["Poco común"], g.ECON.REP_NEEDED["Rara"]], "Tu reputación: %d" % g.reputation]:
		side.add_child(_label("·  " + t, 310, 13, UiTheme.TEXT))
	var free := g.free_slot()
	side.add_child(_label("\n" + ("Hueco libre en casa: el %d." % (free + 1) if free >= 0 else "No tienes huecos libres en casa."), 310, 14,
		UiTheme.MUTED if free >= 0 else UiTheme.WARN))


## Subasta del sábado: pujas contra los vecinos, que tienen un tope que no ves.
func _auction_tab() -> void:
	var g := GameState
	var a: Dictionary = g.auction
	var sp: Dictionary = g.species(a.species)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(_label("Lote de la semana: %s  ·  %s" % [sp.name, sp.rarity], 740, 18, UiTheme.TEXT))
	box.add_child(_label("Reina fecundada con %d obreras y %d en cría. En el mercado vale unos %.0f €." % [a.workers, a.brood, g.lot_value(a)], 740, 14, UiTheme.MUTED))
	var leader: String = a.leader
	var state := ""
	if a.get("won", false):
		state = "¡Adjudicada! Es tuya por %.0f €. Ya está en tu casa." % a.bid
	elif a.done:
		state = ("Se la llevó %s por %.0f €." % [leader, a.bid]) if leader not in ["", "tú"] else "La subasta de esta semana ha terminado."
	elif leader == "":
		state = "Precio de salida: %.0f €. Nadie ha pujado todavía." % a.bid
	else:
		state = "Puja más alta: %.0f € de %s." % [a.bid, leader]
	box.add_child(_label(state, 740, 16, UiTheme.GOOD if a.get("won", false) else UiTheme.ACCENT))
	if g.auction_live():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var mine := float(a.bid) + g.ECON.bid_step(float(a.bid)) if leader != "" else float(a.bid)
		var b := Button.new()
		b.text = "Pujar %.0f €" % mine
		b.custom_minimum_size = Vector2(200, 0)
		b.pressed.connect(_bid)
		row.add_child(b)
		var q := Button.new()
		q.text = "Retirarme"
		q.custom_minimum_size = Vector2(150, 0)
		q.pressed.connect(_leave)
		row.add_child(q)
		box.add_child(row)
	elif not a.done:
		var days := int(a.day) - g.abs_day()
		box.add_child(_label("Se puja el sábado " + ("(hoy), de %d a %d h." % g.MARKET_HOURS if days == 0 else
			("(mañana)." if days == 1 else "(dentro de %d días)." % days)), 740, 14, UiTheme.MUTED))
	list.add_child(_card(box))
	side.add_child(_label("CÓMO FUNCIONA", 0, 15, UiTheme.ACCENT))
	for t in ["Cada semana Rosa subasta una colonia poco común o rara, grande y sana.",
			"Se puja los sábados mientras el puesto está abierto.", "Pujan %s; cada uno tiene un tope que no ves." % ", ".join(g.ECON.RIVALS),
			"Si nadie supera tu puja, te la llevas: la pagas entonces y llega a tu primer hueco libre.",
			"Si te retiras o se acaba el sábado, se la lleva quien iba ganando."]:
		side.add_child(_label("·  " + t, 310, 13, UiTheme.TEXT))


func _sell(slot: int) -> void:
	if _confirm != slot: # primer clic: pide confirmación
		_confirm = slot
		refresh()
		return
	var c := GameState.colony_at(slot)
	var price: float = GameState.colony_price(c).total
	var sp_name: String = GameState.species(c.species).name
	var err := GameState.sell_colony(slot)
	_confirm = -1
	message.text = err if err != "" else "Vendida la colonia de %s por %.2f €. «La cuidaré bien», dice Rosa." % [sp_name, price]
	if err == "":
		Sfx.play("exito")
	refresh()


func _buy(i: int) -> void:
	if _confirm != i:
		_confirm = i
		refresh()
		return
	var lot: Dictionary = GameState.stock[i]
	var sp_name: String = GameState.species(lot.species).name
	var price := GameState.buy_price(lot)
	var slot := GameState.free_slot()
	var err := GameState.buy_colony(i)
	_confirm = -1
	message.text = err if err != "" else "Compraste la colonia de %s por %.2f €. Ya está en tu casa, en el hueco %d." % [sp_name, price, slot + 1]
	if err == "":
		Sfx.play("exito")
	refresh()


func _bid() -> void:
	var g := GameState
	var err := g.bid_auction()
	if err != "":
		message.text = err
	elif g.auction.get("won", false):
		message.text = "«A la una, a las dos... ¡adjudicada!» La colonia es tuya."
		Sfx.play("exito")
	else:
		message.text = "%s sube a %.0f €." % [g.auction.leader, g.auction.bid]
	refresh()


func _leave() -> void:
	GameState.leave_auction()
	message.text = "Te retiras. «Otra vez será», dice Rosa."
	refresh()


func _card(content: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, 8, 10, UiTheme.WOOD, 1))
	p.custom_minimum_size = Vector2(760, 0)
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
