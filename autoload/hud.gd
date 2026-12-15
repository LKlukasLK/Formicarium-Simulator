extends CanvasLayer
## HUD del juego (jardín y casa). Las escenas solo le dicen qué mostrar:
##   set_status(texto)  · abajo a la izquierda (zona, temperatura del estante, salud del tubo...)
##   set_prompt(texto)  · bajo la mirilla; las teclas entre corchetes se dibujan como teclas: "[E] Levantar"
##   toast(texto, tipo) · notificación arriba a la derecha ("info", "exito" o "aviso")
##   set_magnifier(bool) · círculo de la lupa
##   set_controls(texto) · lo que sale con F1

const UiTheme := preload("res://scripts/ui_theme.gd")
const Icon := preload("res://scripts/ui_icon.gd")
const PauseMenu := preload("res://scripts/pause_menu.gd")
const Encyclopedia := preload("res://scripts/encyclopedia.gd")
const TOAST_SECONDS := 5.0
const MAGNIFIER_SHADER := """
shader_type canvas_item;
uniform float radius = 0.4;
void fragment() {
	vec2 p = UV - 0.5;
	p.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x; // círculo redondo en cualquier pantalla
	float d = length(p);
	float outside = smoothstep(radius, radius + 0.006, d);
	float rim = smoothstep(radius - 0.014, radius, d) * (1.0 - outside);
	COLOR = vec4(mix(vec3(0.0), vec3(0.25, 0.18, 0.08), rim), max(outside * 0.9, rim));
}
"""

var root := Control.new()
var weather_icon := Icon.new("sol", 40.0)
var clock := Label.new()
var date := Label.new()
var weather := Label.new()
var objective_title := Label.new()
var objective_text := Label.new()
var objective_hint := Label.new()
var objective_card := PanelContainer.new() # se oculta y se muestra con O
var money := Label.new()
var bottles := Label.new()
var points := Label.new() # puntos de cría
var speed := Label.new()
var speed_icon := Icon.new("reloj", 22.0)
var status := Label.new()
var status_box := PanelContainer.new()
var prompt_box := PanelContainer.new()
var prompt_row := HBoxContainer.new()
var toasts := VBoxContainer.new()
var magnifier := ColorRect.new()
var controls := PanelContainer.new()
var controls_label := Label.new()
var crosshair := Control.new()
var pause_menu: Control
var id_card := PanelContainer.new() # ficha de identificación al mirar con lupa una especie ya capturada
var id_rows := VBoxContainer.new()
var _id_key := ""
var _prompt := "-"
var _aiming := false


func _ready() -> void:
	layer = 1
	# El tema de la ventana no llega a los controles dentro de un CanvasLayer (HUD, pausa, tienda...):
	# por eso lo fusionamos con el tema por defecto del motor, que vale para todos.
	var theme := UiTheme.make()
	ThemeDB.get_default_theme().merge_with(theme)
	ThemeDB.get_default_theme().default_font_size = theme.default_font_size
	get_tree().root.theme = theme
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_magnifier()
	_build_clock()
	_build_objective()
	_build_pills()
	_build_bottom()
	_build_controls()
	_build_id_card()
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(_draw_crosshair)
	root.add_child(crosshair)
	_ignore_mouse(root)
	pause_menu = PauseMenu.new() # después de _ignore_mouse: sus botones sí reciben el ratón
	root.add_child(pause_menu)
	visible = false


# ---------------------------------------------------------------- API para las escenas

func set_game(on: bool) -> void:
	visible = on


func open_pause() -> void:
	get_viewport().set_input_as_handled() # si no, la misma tecla Esc llega después al Hud y la cierra al momento
	set_prompt("")
	pause_menu.open()


func pause_open() -> bool:
	return pause_menu.visible


func set_status(text: String) -> void:
	status.text = text
	status_box.visible = text != ""


func set_prompt(text: String) -> void:
	if text == _prompt:
		return
	_prompt = text
	_aiming = text != ""
	crosshair.queue_redraw()
	for ch in prompt_row.get_children():
		ch.queue_free()
	prompt_box.visible = _aiming
	# "[E] Levantar piedra" → tecla dibujada + texto
	var re := RegEx.create_from_string("\\[([^\\]]+)\\]")
	var last := 0
	for m in re.search_all(text):
		_prompt_text(text.substr(last, m.get_start() - last))
		_keycap(m.get_string(1))
		last = m.get_end()
	_prompt_text(text.substr(last))


func toast(text: String, kind := "info") -> void:
	var colors := {"info": UiTheme.INFO, "exito": UiTheme.GOOD, "aviso": UiTheme.WARN}
	var p := PanelContainer.new()
	var st := UiTheme.box(UiTheme.CARD, 8, 10)
	st.border_width_left = 5
	st.border_color = colors.get(kind, UiTheme.INFO)
	p.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(330, 0)
	l.add_theme_font_size_override("font_size", 15)
	p.add_child(l)
	p.set_meta("age", 0.0)
	toasts.add_child(p)
	_ignore_mouse(p)
	while toasts.get_child_count() > 5:
		toasts.get_child(0).free()


## Ficha de una hormiga: especie (ya capturada antes), casta, tamaño real y si sirve para criar.
## Con sp vacío se oculta.
func set_id_card(sp: Dictionary, caste: String) -> void:
	var key: String = "" if sp.is_empty() else sp.id + "/" + caste
	if key == _id_key:
		return
	_id_key = key
	id_card.visible = key != ""
	for ch in id_rows.get_children():
		id_rows.remove_child(ch) # quitar ya: si no, la ficha se mide con las líneas viejas
		ch.queue_free()
	if key == "":
		return
	_id_label("FICHA DE IDENTIFICACIÓN", 11, UiTheme.ACCENT)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	for c in sp.colors: # colores de cabeza, tórax y gáster
		var dot := ColorRect.new()
		dot.color = c
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(dot)
	var title := Label.new()
	title.text = sp.name
	title.add_theme_font_size_override("font_size", 20)
	head.add_child(title)
	id_rows.add_child(head)
	var size_m: float = sp.sizes.get("reina" if caste == "reina_alada" else caste, sp.sizes.obrera)
	_id_label("%s  ·  %.1f mm  ·  %s" % [Encyclopedia.caste_title(caste) if Encyclopedia.CASTE_NAMES.has(caste) else caste, size_m * 1000.0, sp.rarity], 14, UiTheme.TEXT)
	_id_label(Encyclopedia.CASTE_INFO.get(caste, ""), 13, UiTheme.MUTED)
	var months: Array = sp.months.map(func(m): return GameState.MONTH_NAMES[m - 1])
	_id_label("Vuelo nupcial: %s, de %d a %d h" % [", ".join(months), sp.hours[0], sp.hours[1]], 13, UiTheme.TEXT)
	var verdict: Array = {"reina": ["✔ Sirve para fundar una colonia", UiTheme.GOOD],
		"reina_alada": ["? Puede que no esté fecundada", UiTheme.WARN]}.get(caste, ["✘ No sirve para criar", UiTheme.MUTED])
	_id_label(verdict[0], 14, verdict[1])
	id_card.reset_size()
	id_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 40) # a la derecha de la lupa


func _id_label(text: String, font_size: int, color: Color) -> void:
	if text == "":
		return
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(270, 0)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	id_rows.add_child(l)


func _build_id_card() -> void:
	var st := UiTheme.box(UiTheme.CARD, 6, 12, UiTheme.WOOD, 2)
	st.border_width_left = 6 # como una etiqueta de museo
	id_card.add_theme_stylebox_override("panel", st)
	id_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	id_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	id_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	id_card.offset_right = -40
	id_rows.add_theme_constant_override("separation", 4)
	id_card.add_child(id_rows)
	id_card.visible = false
	root.add_child(id_card)


func set_magnifier(on: bool) -> void:
	magnifier.visible = on


func set_controls(text: String) -> void:
	controls_label.text = text


# ---------------------------------------------------------------- cada fotograma

func _process(delta: float) -> void:
	if not visible:
		return
	var g := GameState
	clock.text = "%02d:%02d" % [int(g.hour), int(fmod(g.hour, 1.0) * 60.0)]
	date.text = "%s · %s %d de %s · año %d" % [g.season(), g.weekday_name(), g.day_of_month(), g.MONTH_NAMES[g.month() - 1], g.year]
	weather.text = "%s · %.1f °C · %d %%%s" % [g.WEATHER_NAMES[g.weather], g.temperature(), int(g.humidity),
		" · llovió ayer" if g.rained_yesterday else ""]
	weather_icon.kind = _weather_icon()
	var obj := g.objective().split(" — ")
	objective_title.text = "OBJETIVO   ·   [J] elegir   ·   [O] ocultar"
	if g.tutorial >= 0:
		var step: Dictionary = g.TUTORIAL[g.tutorial]
		obj = PackedStringArray([step.text, step.hint])
		objective_title.text = "TUTORIAL   ·   paso %d de %d" % [g.tutorial + 1, g.TUTORIAL.size()]
	objective_text.text = obj[0]
	objective_hint.text = obj[1] if obj.size() > 1 else ""
	money.text = "%.2f €" % g.money
	bottles.text = "%d/%d" % [g.captured.size(), g.botes_max]
	points.text = str(g.breed_points)
	speed.text = "PAUSA" if g.paused else "x%d" % int(g.time_scale)
	speed_icon.kind = "pausa" if g.paused else "reloj"
	for t in toasts.get_children(): # se desvanecen al final
		var age: float = t.get_meta("age") + delta
		t.set_meta("age", age)
		t.modulate.a = clampf((TOAST_SECONDS - age) / 0.6, 0.0, 1.0)
		if age > TOAST_SECONDS:
			t.queue_free()


func _weather_icon() -> String:
	var g := GameState
	match g.weather:
		g.Weather.LLUVIA: return "lluvia"
		g.Weather.NUBLADO: return "nube"
		g.Weather.VIENTO: return "viento"
	if g.is_night():
		return "luna"
	return "calor" if g.weather == g.Weather.CALOR else "sol"


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if pause_menu.visible:
		if event.keycode == KEY_ESCAPE:
			pause_menu.close()
		return
	match event.keycode:
		KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
			GameState.time_scale = minf(GameState.time_scale * 2.0, 1024.0)
		KEY_MINUS, KEY_KP_SUBTRACT:
			GameState.time_scale = maxf(GameState.time_scale / 2.0, 1.0)
		KEY_P:
			GameState.paused = not GameState.paused
		KEY_F1:
			controls.visible = not controls.visible
		KEY_O:
			objective_card.visible = not objective_card.visible
		KEY_F5:
			if GameState.save_game():
				toast("Partida guardada", "exito")
			else:
				toast("No se pudo guardar la partida", "aviso")
		KEY_F9:
			if GameState.load_game():
				toast("Partida cargada", "exito")
			else:
				toast("No hay partida guardada", "aviso")


# ---------------------------------------------------------------- construcción

func _build_clock() -> void:
	var card := PanelContainer.new()
	card.position = Vector2(16, 14)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	row.add_child(weather_icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	clock.add_theme_font_size_override("font_size", 28)
	col.add_child(clock)
	date.add_theme_font_size_override("font_size", 14)
	date.add_theme_color_override("font_color", UiTheme.MUTED)
	col.add_child(date)
	weather.add_theme_font_size_override("font_size", 14)
	col.add_child(weather)
	root.add_child(card)


func _build_objective() -> void:
	var card := objective_card
	card.position = Vector2(16, 124)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	card.add_child(col)
	objective_title.add_theme_font_size_override("font_size", 12)
	objective_title.add_theme_color_override("font_color", UiTheme.ACCENT)
	col.add_child(objective_title)
	objective_text.add_theme_font_size_override("font_size", 16)
	col.add_child(objective_text)
	objective_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_hint.custom_minimum_size = Vector2(330, 0)
	objective_hint.add_theme_font_size_override("font_size", 13)
	objective_hint.add_theme_color_override("font_color", UiTheme.MUTED)
	col.add_child(objective_hint)
	root.add_child(card)


func _build_pills() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.position.y = 14
	row.offset_right = -16
	for pill in [[Icon.new("moneda", 22.0), money], [Icon.new("adn", 22.0), points], [Icon.new("bote", 22.0), bottles], [speed_icon, speed]]:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG, 16, 8))
		var h := HBoxContainer.new()
		h.add_child(pill[0])
		pill[1].add_theme_font_size_override("font_size", 17)
		h.add_child(pill[1])
		p.add_child(h)
		row.add_child(p)
	root.add_child(row)
	toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toasts.offset_top = 66
	toasts.offset_right = -16
	toasts.add_theme_constant_override("separation", 6)
	root.add_child(toasts)


func _build_bottom() -> void:
	status_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	status_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	status_box.offset_left = 16
	status_box.offset_bottom = -16
	status.add_theme_font_size_override("font_size", 14)
	status_box.add_child(status)
	root.add_child(status_box)
	prompt_box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG, 18, 8))
	prompt_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_box.offset_top = 40
	prompt_row.add_theme_constant_override("separation", 6)
	prompt_box.add_child(prompt_row)
	prompt_box.visible = false
	root.add_child(prompt_box)
	var help := PanelContainer.new()
	help.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.BG, 12, 6))
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	help.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.offset_right = -16
	help.offset_bottom = -16
	var hl := Label.new()
	hl.text = "F1  controles"
	hl.add_theme_font_size_override("font_size", 13)
	hl.add_theme_color_override("font_color", UiTheme.MUTED)
	help.add_child(hl)
	root.add_child(help)


func _build_controls() -> void:
	controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	controls.grow_horizontal = Control.GROW_DIRECTION_BOTH
	controls.grow_vertical = Control.GROW_DIRECTION_BOTH
	controls.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, 12, 20))
	var col := VBoxContainer.new()
	var title := Label.new()
	title.text = "CONTROLES   ·   F1 cerrar"
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	col.add_child(title)
	col.add_child(controls_label)
	controls.add_child(col)
	controls.visible = false
	root.add_child(controls)


func _build_magnifier() -> void:
	var sh := Shader.new()
	sh.code = MAGNIFIER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	magnifier.material = mat
	magnifier.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	magnifier.visible = false
	root.add_child(magnifier)


func _prompt_text(t: String) -> void:
	t = t.strip_edges()
	if t == "":
		return
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 16)
	prompt_row.add_child(l)


func _keycap(k: String) -> void:
	var p := PanelContainer.new()
	var st := UiTheme.wood(UiTheme.WOOD, 5) # tecla de madera
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = k.to_upper() if k.length() <= 3 else k
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", UiTheme.LIGHT)
	p.add_child(l)
	prompt_row.add_child(p)


func _draw_crosshair() -> void:
	var c := crosshair.size / 2.0
	if _aiming: # anillo cuando hay algo con lo que interactuar (con contorno: se ve sobre fondos claros)
		crosshair.draw_arc(c, 9.0, 0, TAU, 32, Color(0.2, 0.12, 0.05, 0.6), 4.0, true)
		crosshair.draw_arc(c, 9.0, 0, TAU, 32, UiTheme.LIGHT, 2.0, true)
	crosshair.draw_circle(c, 3.5, Color(0.2, 0.12, 0.05, 0.6))
	crosshair.draw_circle(c, 2.3, UiTheme.LIGHT)


func _ignore_mouse(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in n.get_children():
		_ignore_mouse(ch)
