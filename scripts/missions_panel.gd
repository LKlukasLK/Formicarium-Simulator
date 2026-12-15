extends Control
## Diario de misiones (J): barra de progreso y una ficha por misión; [Seguir] elige la que sale en pantalla.

const MISSIONS := preload("res://data/missions.gd")
const UiTheme := preload("res://scripts/ui_theme.gd")
var title := Label.new()
var bar := ProgressBar.new()
var list := VBoxContainer.new()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.paper(self)
	var col := VBoxContainer.new()
	col.position = Vector2(40, 22)
	col.custom_minimum_size = Vector2(get_viewport_rect().size.x - 80, 0)
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	col.add_child(title)
	bar.custom_minimum_size = Vector2(0, 14)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", UiTheme.box(Color(0.78, 0.68, 0.53), 6, 0, UiTheme.BORDER, 0))
	bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.GOOD, 6, 0))
	col.add_child(bar)
	list.add_theme_constant_override("separation", 3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new() # 21 misiones no caben: rueda del ratón para ver el resto
	scroll.custom_minimum_size = Vector2(0, get_viewport_rect().size.y - 110)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(list)
	col.add_child(scroll)


func toggle() -> void:
	visible = not visible
	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE # para pulsar [Seguir]
		refresh()


func refresh() -> void:
	var g := GameState
	title.text = "Diario de misiones   %d/%d   ·   [Seguir] la pones en pantalla   ·   [J] cerrar" % [g.missions_done.size(), MISSIONS.MISSIONS.size()]
	bar.max_value = MISSIONS.MISSIONS.size()
	bar.value = g.missions_done.size()
	for ch in list.get_children():
		ch.queue_free()
	var shown := g.objective_id()
	for m in MISSIONS.MISSIONS:
		var done: bool = m.id in g.missions_done
		var current: bool = m.id == shown # la que sale en pantalla, destacada y con su pista
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, 8, 4,
			UiTheme.ACCENT if current else UiTheme.BORDER, 2 if current else 1))
		var row := HBoxContainer.new()
		var mark := Label.new()
		mark.text = "✓" if done else "•"
		mark.custom_minimum_size = Vector2(22, 0)
		mark.add_theme_color_override("font_color", UiTheme.GOOD if done else UiTheme.MUTED)
		row.add_child(mark)
		var txt := Label.new()
		txt.text = m.text + ("\n" + m.hint if current else "")
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt.add_theme_font_size_override("font_size", 14)
		if done:
			txt.add_theme_color_override("font_color", UiTheme.MUTED)
		row.add_child(txt)
		var reward := Label.new()
		reward.text = "%d €" % m.reward
		reward.add_theme_color_override("font_color", UiTheme.ACCENT)
		row.add_child(reward)
		if current:
			var on := Label.new()
			on.text = "En pantalla"
			on.add_theme_color_override("font_color", UiTheme.GOOD)
			row.add_child(on)
		elif not done:
			var follow := Button.new()
			follow.text = "Seguir"
			follow.pressed.connect(func(): g.tracked = m.id; refresh())
			row.add_child(follow)
		card.add_child(row)
		list.add_child(card)


func text() -> String:
	var t := ""
	for m in MISSIONS.MISSIONS:
		t += "%s %s\n" % ["[x]" if m.id in GameState.missions_done else "[ ]", m.text]
	return t
