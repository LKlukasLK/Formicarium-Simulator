extends Control
## Diario de misiones (J): barra de progreso y una ficha por misión.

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
	col.add_child(list)


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()


func refresh() -> void:
	var g := GameState
	title.text = "Diario de misiones   %d/%d   ·   [J] cerrar" % [g.missions_done.size(), MISSIONS.MISSIONS.size()]
	bar.max_value = MISSIONS.MISSIONS.size()
	bar.value = g.missions_done.size()
	for ch in list.get_children():
		ch.queue_free()
	var next_shown := false
	for m in MISSIONS.MISSIONS:
		var done: bool = m.id in g.missions_done
		var current := not done and not next_shown # la siguiente misión, destacada y con su pista
		next_shown = next_shown or current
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
		card.add_child(row)
		list.add_child(card)


func text() -> String:
	var t := ""
	for m in MISSIONS.MISSIONS:
		t += "%s %s\n" % ["[x]" if m.id in GameState.missions_done else "[ ]", m.text]
	return t
