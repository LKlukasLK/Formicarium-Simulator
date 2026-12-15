extends Control
## Final de los cruces: sale una vez, al criar por primera vez la Formica prismatica. Resume la partida
## y deja seguir jugando.

const UiTheme := preload("res://scripts/ui_theme.gd")
const REQUESTS := preload("res://data/requests.gd")
const START_DAY := 105 # la partida nueva empieza el 15 de abril del año 1

var text := Label.new()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.paper(self)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	var title := Label.new()
	title.text = "¡Has criado la Formica prismatica!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	col.add_child(title)
	text.custom_minimum_size = Vector2(720, 0)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 17)
	text.add_theme_color_override("font_color", UiTheme.TEXT)
	col.add_child(text)


func open() -> void:
	var g := GameState
	text.text = ("La hormiga arcoíris, la que nadie había criado nunca, vive ahora en tu casa.\n" +
		"Su reina, bajo una campana de cristal, preside tu mesa de cruces.\n\n" +
		"%d días de juego · %d/%d especies del jardín · %d/%d especies híbridas\n" +
		"%d colonias vendidas · %d encargos cumplidos · %d subastas ganadas\n" +
		"Reputación %d (%s) · %.2f € en el bolsillo\n\n" +
		"Puedes seguir jugando: completa el árbol, sube tu fama y llena la casa de hormigueros.\n\n[Enter] seguir") % [
		g.abs_day() - START_DAY + 1, g.discovered.size(), g.SPECIES.size(), g.hybrids_bred.size(), g.HYBRIDS.HYBRIDS.size(),
		g.stats.sold, g.stats.requests, g.stats.auctions, g.reputation, REQUESTS.title(g.reputation), g.money]
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play("exito")


func close() -> void:
	visible = false
