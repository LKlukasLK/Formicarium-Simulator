extends Control
## Menú principal: papel kraft con hormigas paseando y un panel de madera y crema.

const UiTheme := preload("res://scripts/ui_theme.gd")
const AntCrawl := preload("res://scripts/ant_crawl.gd")
const Icon := preload("res://scripts/ui_icon.gd")

var ants := AntCrawl.new()
var card := PanelContainer.new()
var box := VBoxContainer.new()
var page := 0

const INTRO := [
	["Una nueva afición", "Desde pequeño te han fascinado las hormigas. Este año, por fin, vas a criar tus propias colonias en casa."],
	["El vuelo nupcial", "En su época, sobre todo tras un día de lluvia, las reinas salen a volar. Después se arrancan las alas y buscan dónde fundar: bajo piedras, junto al muro o entre las baldosas. Ahí tienes que buscarlas."],
	["El tubo de ensayo", "En casa, cada reina va a un tubo de ensayo con agua y algodón. A oscuras y sin molestias pondrá sus primeros huevos y criará sola a sus primeras obreras."],
	["Tu jardín te espera", "Empiezas con %d € para la tienda y un jardín lleno de vida. ¿Quieres que te guíe en los primeros pasos?"],
]


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Hud.set_game(false)
	Sfx.set_ambience(false, true)
	UiTheme.paper(self)
	ants.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ants)

	var st := UiTheme.box(UiTheme.CARD, 18, 30, UiTheme.WOOD, 3)
	st.shadow_color = Color(0.3, 0.2, 0.1, 0.35)
	st.shadow_size = 14
	card.add_theme_stylebox_override("panel", st)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(card)
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)
	_main_menu()


func _main_menu() -> void:
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(Icon.new("hormiga", 54.0))
	var title := Label.new()
	title.text = "Criar Hormigas"
	title.add_theme_font_size_override("font_size", 52)
	head.add_child(title)
	box.add_child(head)
	var sub := Label.new()
	sub.text = "Busca reinas en el jardín, funda colonias\ny cuídalas hasta su propio vuelo nupcial"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", UiTheme.MUTED)
	box.add_child(sub)
	box.add_child(HSeparator.new())

	var has_save := FileAccess.file_exists(GameState.save_path)
	_button(box, "Continuar", _continue, not has_save)
	_button(box, "Nueva partida", _new)
	_button(box, "Salir", func(): get_tree().quit())
	var keys := Label.new()
	keys.text = "Se guarda solo cada día · Esc pausa · F1 controles"
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.add_theme_font_size_override("font_size", 13)
	keys.add_theme_color_override("font_color", UiTheme.MUTED)
	box.add_child(keys)


func _process(_delta: float) -> void:
	ants.avoid = Rect2(card.position, card.size) # las hormigas rodean el panel


func _button(box: Control, text: String, action: Callable, disabled := false) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.custom_minimum_size = Vector2(340, 48)
	b.add_theme_font_size_override("font_size", 21)
	b.pressed.connect(action)
	box.add_child(b)


func _continue() -> void:
	if GameState.load_game():
		_play()


func _new() -> void:
	GameState.new_game()
	_show_intro(0)


## Introducción por páginas en la misma tarjeta del menú.
func _show_intro(i: int) -> void:
	page = i
	for c in box.get_children():
		box.remove_child(c) # quitar ya, no al final del frame, para que la tarjeta se recoloque
		c.queue_free()
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(Icon.new("hormiga", 40.0))
	var title := Label.new()
	title.text = INTRO[i][0]
	title.add_theme_font_size_override("font_size", 36)
	head.add_child(title)
	box.add_child(head)
	var body := Label.new()
	body.text = INTRO[i][1] % int(GameState.START_MONEY) if i == INTRO.size() - 1 else INTRO[i][1]
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(480, 130)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 18)
	box.add_child(body)
	var dots := Label.new()
	dots.text = " ".join(range(INTRO.size()).map(func(k): return "●" if k == i else "○"))
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dots.add_theme_color_override("font_color", UiTheme.ACCENT)
	box.add_child(dots)
	if i < INTRO.size() - 1:
		_button(box, "Siguiente", _next_page)
		_button(box, "Saltar introducción", _last_page)
	else:
		_button(box, "Empezar con tutorial", _start_tutorial)
		_button(box, "Jugar sin tutorial", _play)
	card.reset_size() # la tarjeta se ajusta al nuevo contenido


func _next_page() -> void:
	_show_intro(page + 1)


func _last_page() -> void:
	_show_intro(INTRO.size() - 1)


func _start_tutorial() -> void:
	GameState.tutorial = 0
	_play()


func _play() -> void:
	GameState.autosave = true
	get_tree().change_scene_to_file("res://scenes/garden/garden.tscn")
