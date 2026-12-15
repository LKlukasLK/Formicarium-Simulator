extends Control
## Tienda online (T): comprar material, ver pedidos en camino y vender reinas.

const Encyclopedia := preload("res://scripts/encyclopedia.gd")
const UiTheme := preload("res://scripts/ui_theme.gd")

var catalog := VBoxContainer.new()
var side := VBoxContainer.new()
var title := Label.new()
var message := Label.new()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.paper(self)
	title.position = Vector2(30, 14)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	add_child(title)
	catalog.add_theme_constant_override("separation", 3)
	var scroll := ScrollContainer.new() # el catálogo no cabe en pantalla: rueda del ratón para ver el resto
	scroll.position = Vector2(30, 56)
	scroll.custom_minimum_size = Vector2(740, get_viewport_rect().size.y - 56 - 40)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(catalog)
	add_child(scroll)
	side.position = Vector2(790, 56)
	side.custom_minimum_size = Vector2(340, 0)
	add_child(side)
	message.position = Vector2(30, get_viewport_rect().size.y - 34)
	message.add_theme_color_override("font_color", UiTheme.WARN)
	add_child(message)
	GameState.order_arrived.connect(_on_order_arrived)


func _on_order_arrived(_names: Array) -> void:
	if visible:
		refresh()


func toggle() -> void:
	visible = not visible
	message.text = ""
	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		refresh()


func refresh() -> void:
	var g := GameState
	title.text = "Hormitienda online  ·  Saldo: %.2f €   [T] cerrar" % g.money
	for c in catalog.get_children() + side.get_children():
		c.queue_free()
	for it in g.SHOP:
		var row := HBoxContainer.new()
		row.add_child(_label(it.name, 240, 15, UiTheme.TEXT))
		row.add_child(_label("%.2f €" % it.price, 70, 15, UiTheme.ACCENT))
		row.add_child(_label("%d días" % it.days, 55, 13, UiTheme.MUTED))
		row.add_child(_label(it.desc, 220, 12, UiTheme.MUTED))
		var b := Button.new()
		b.text = "Pronto" if it.get("coming", false) else "Comprar"
		b.disabled = it.get("coming", false) or g.money < it.price
		b.custom_minimum_size = Vector2(110, 0)
		b.pressed.connect(_buy.bind(it.id))
		row.add_child(b)
		catalog.add_child(_card(row))

	side.add_child(_label("EN CAMINO", 0, 15, UiTheme.ACCENT))
	if g.orders.is_empty():
		side.add_child(_label("  Nada", 0, 13, UiTheme.MUTED))
	for o in g.orders:
		var left := int(o.arrives) - g.abs_day()
		side.add_child(_label("  %s · llega en %d día%s" % [g.item(o.id).name, left, "" if left == 1 else "s"], 0, 13, UiTheme.TEXT))
	side.add_child(_label("\nTIENES", 0, 15, UiTheme.ACCENT))
	if g.inventory.is_empty():
		side.add_child(_label("  Nada todavía", 0, 13, UiTheme.MUTED))
	for id in g.inventory:
		side.add_child(_label("  %d × %s" % [int(g.inventory[id]), g.item(id).name], 0, 13, UiTheme.TEXT))
	side.add_child(_label("\nVENDER REINAS (de tus botes)", 0, 15, UiTheme.ACCENT))
	if g.captured.is_empty():
		side.add_child(_label("  No llevas hormigas", 0, 13, UiTheme.MUTED))
	for i in g.captured.size():
		var c: Dictionary = g.captured[i]
		var price := g.sell_price(c)
		var row := HBoxContainer.new()
		row.add_child(_label("%s · %s" % [g.species(c.species).name, Encyclopedia.caste_name(c.caste)], 210, 13, UiTheme.TEXT))
		var b := Button.new()
		b.text = "Vender %.0f €" % price if price > 0.0 else "No se vende"
		b.disabled = price <= 0.0
		b.pressed.connect(_sell.bind(i))
		row.add_child(b)
		side.add_child(row)


func _buy(id: String) -> void:
	var err := GameState.buy(id)
	message.text = err if err != "" else "Pedido hecho: %s (llega en %d días)" % [GameState.item(id).name, GameState.item(id).days]
	refresh()


func _sell(i: int) -> void:
	var p := GameState.sell_capture(i)
	message.text = "Vendida por %.2f €" % p
	refresh()


func _card(content: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, 8, 4, UiTheme.BORDER))
	p.add_child(content)
	return p


func _label(text: String, width: float, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(width, 0)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.clip_text = width > 0
	return l
