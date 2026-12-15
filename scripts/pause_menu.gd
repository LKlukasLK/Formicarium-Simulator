extends Control
## Menú de pausa (Esc): fondo de papel marrón claro con hormigas paseando y el panel en el centro.

const AntCrawl := preload("res://scripts/ant_crawl.gd")
const Icon := preload("res://scripts/ui_icon.gd")
const UiTheme := preload("res://scripts/ui_theme.gd")
const CARD := UiTheme.CARD
const INK := UiTheme.INK
const WOOD := UiTheme.WOOD

signal resumed

var ants := AntCrawl.new()
var card := PanelContainer.new()
var info := Label.new()
var message := Label.new()
var controls := Label.new()
var _was_paused := false


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.paper(self)
	ants.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ants)
	_build_card()


func open() -> void:
	if visible:
		return
	_was_paused = GameState.paused
	GameState.paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	message.text = ""
	controls.visible = false
	_refresh_info()
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	GameState.paused = _was_paused
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	resumed.emit()


func _process(_delta: float) -> void:
	if visible: # el panel puede cambiar de tamaño (controles): las hormigas lo rodean
		ants.avoid = Rect2(card.position, card.size)


func _build_card() -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = CARD
	st.set_corner_radius_all(16)
	st.set_border_width_all(3)
	st.border_color = WOOD
	st.set_content_margin_all(20)
	st.shadow_color = Color(0.3, 0.2, 0.1, 0.35)
	st.shadow_size = 12
	card.add_theme_stylebox_override("panel", st)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	card.add_child(col)

	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	var ico := Icon.new("hormiga", 40.0)
	head.add_child(ico)
	var title := Label.new()
	title.text = "Pausa"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", INK)
	head.add_child(title)
	col.add_child(head)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", INK.lightened(0.25))
	col.add_child(info)
	col.add_child(HSeparator.new())

	_button(col, "Continuar", close)
	_button(col, "Guardar partida", func():
		message.text = "Partida guardada" if GameState.save_game() else "No se pudo guardar la partida")
	_button(col, "Cargar partida", func():
		message.text = "Partida cargada" if GameState.load_game() else "No hay partida guardada"
		_refresh_info())
	_button(col, "Controles", func(): controls.visible = not controls.visible)
	_button(col, "Menú principal (se guarda)", func():
		GameState.save_game()
		visible = false
		GameState.paused = false
		Hud.set_game(false)
		get_tree().change_scene_to_file("res://scenes/menu.tscn"))
	_button(col, "Salir del juego (se guarda)", func():
		GameState.save_game()
		get_tree().quit())

	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_color_override("font_color", UiTheme.GOOD)
	col.add_child(message)
	controls.text = Hud.controls_label.text
	controls.add_theme_font_size_override("font_size", 13)
	controls.add_theme_color_override("font_color", INK)
	controls.visible = false
	col.add_child(controls)
	var hint := Label.new()
	hint.text = "Esc  volver al juego"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", INK.lightened(0.4))
	col.add_child(hint)


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new() # el estilo de madera viene del tema común
	b.text = text
	b.custom_minimum_size = Vector2(320, 38)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(action)
	parent.add_child(b)


func _refresh_info() -> void:
	var g := GameState
	var workers := 0
	for c in g.colonies:
		workers += int(c.workers)
	info.text = "%d de %s, año %d  ·  %.2f €\n%d colonias · %d obreras · %d/%d especies · %d/%d misiones" % [
		g.day_of_month(), g.MONTH_NAMES[g.month() - 1], g.year, g.money, g.colonies.size(), workers,
		g.discovered.size(), g.SPECIES.size(), g.missions_done.size(), g.MISSIONS.MISSIONS.size()]
	controls.text = Hud.controls_label.text
