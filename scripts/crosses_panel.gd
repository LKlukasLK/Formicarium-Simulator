extends Control
## Árbol de cruces (K): las 10 especies híbridas, qué hay que cruzar para cada una, lo difícil que es
## y cuántos puntos de cría cuesta. Una especie no se desvela hasta que conoces a sus dos padres.

const UiTheme := preload("res://scripts/ui_theme.gd")
const HYBRIDS := preload("res://data/hybrids.gd")

var title := Label.new()
var grid := GridContainer.new()
var info := Label.new()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.paper(self)
	title.position = Vector2(30, 12)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	add_child(title)
	info.position = Vector2(30, 44)
	info.custom_minimum_size = Vector2(1090, 0)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", UiTheme.MUTED)
	add_child(info)
	grid.position = Vector2(30, 86)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	add_child(grid)


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()


func refresh() -> void:
	var g := GameState
	title.text = "Árbol de cruces   ·   Puntos de cría: %d   ·   %d/%d especies   ·   [K] cerrar" % [
		g.breed_points, g.hybrids_bred.size(), HYBRIDS.HYBRIDS.size()]
	info.text = ("Cruzando dos especies nace otra que no existe en la naturaleza. Cada cruce gasta puntos de cría: " +
		"ganas %d por vender una colonia común (%d poco común, %d rara) y 1-3 por cada encargo del tablón. " +
		"Una especie se desvela cuando conoces a sus dos padres. Los cruces se hacen en la mesa de cruces de casa (se compra en la tienda).") % [
		HYBRIDS.POINTS_SALE["Común"], HYBRIDS.POINTS_SALE["Poco común"], HYBRIDS.POINTS_SALE["Rara"]]
	for ch in grid.get_children():
		grid.remove_child(ch)
		ch.queue_free()
	for h in HYBRIDS.HYBRIDS:
		grid.add_child(_card(h))


func _card(h: Dictionary) -> PanelContainer:
	var g := GameState
	var known := g.recipe_known(h)
	var bred: bool = h.id in g.hybrids_bred
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, 8, 8, UiTheme.GOOD if bred else UiTheme.WOOD, 2 if bred else 1))
	p.custom_minimum_size = Vector2(541, 92)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var pic := AntPicture.new()
	pic.set_ant(h, known)
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	var top := HBoxContainer.new()
	top.add_child(_label(h.name if known else "Especie desconocida", 250, 16, UiTheme.TEXT if known else UiTheme.MUTED))
	top.add_child(_label("Dificultad %s" % HYBRIDS.stars(h.stars), 0, 13, UiTheme.ACCENT))
	col.add_child(top)
	var parents: Array = h.parents.map(func(id): return g.any_species_name(id) if g.knows_species(id) else "???")
	col.add_child(_label("%s  ×  %s" % parents, 420, 13, UiTheme.TEXT))
	col.add_child(_label(h.perk if known else "Conoce a las dos especies padre para desvelarla.", 420, 12, UiTheme.MUTED))
	var cost := "Conseguida" if bred else "%d puntos de cría" % h.cost
	col.add_child(_label(cost, 0, 13, UiTheme.GOOD if bred or g.breed_points >= h.cost else UiTheme.WARN))
	row.add_child(col)
	p.add_child(row)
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


## Hormiga vista desde arriba con sus colores (cabeza, tórax, gáster), brillo y halo si brilla de noche.
## Si aún no se conoce, una silueta gris.
class AntPicture extends Control:
	var _h := {}
	var _known := false

	func set_ant(h: Dictionary, known: bool) -> void:
		_h = h
		_known = known
		custom_minimum_size = Vector2(96, 76)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _draw() -> void:
		var grey := Color(0.45, 0.4, 0.34)
		var cols: Array = _h.colors if _known else [grey, grey, grey]
		var c := Vector2(48, 38)
		if _known and _h.glow != null:
			for i in 4: # halo
				draw_circle(c, 34.0 - i * 6.0, Color(_h.glow, 0.08 + i * 0.05))
		var dark := Color(0.12, 0.09, 0.07) if _known else grey.darkened(0.2)
		for side in [-1.0, 1.0]: # patas y antenas
			for k in 3:
				var base := c + Vector2(-6.0 + k * 6.0, 0)
				draw_polyline([base, base + Vector2(-4.0 + k * 4.0, side * 12.0), base + Vector2(-8.0 + k * 9.0, side * 20.0)], dark, 1.6, true)
			draw_polyline([c + Vector2(22, side * 2.0), c + Vector2(30, side * 7.0), c + Vector2(37, side * 4.0)], dark, 1.4, true)
		_ellipse(c + Vector2(-17, 0), Vector2(14, 10), cols[2]) # gáster
		_ellipse(c + Vector2(4, 0), Vector2(8, 5), cols[1]) # tórax
		_ellipse(c + Vector2(19, 0), Vector2(7, 6.5), cols[0]) # cabeza
		if _known: # brillo: reflejos blancos
			var a := 0.15 + 0.45 * float(_h.shine)
			for pt in [[Vector2(-20, -4), 5.0], [Vector2(3, -2), 2.5], [Vector2(18, -2.5), 2.5]]:
				_ellipse(c + pt[0], Vector2(pt[1], pt[1] * 0.6), Color(1, 1, 1, a))

	func _ellipse(pos: Vector2, r: Vector2, col: Color) -> void:
		draw_set_transform(pos, 0.0, Vector2(1.0, r.y / r.x))
		draw_circle(Vector2.ZERO, r.x, col)
		draw_set_transform(Vector2.ZERO)
