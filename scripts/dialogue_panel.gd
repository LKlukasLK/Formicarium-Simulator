extends PanelContainer
## Conversación con un vecino (mercado de colonias, fase 2): ficha de papel abajo, con su nombre,
## a qué se dedica, la amistad en corazones, lo que dice y qué le puedes contestar.

const UiTheme := preload("res://scripts/ui_theme.gd")
const Dialogues := preload("res://data/dialogues.gd")
const Requests := preload("res://data/requests.gd")

signal closed

var npc # el vecino con el que hablas (villager.gd)
var _name := Label.new()
var _hearts := Label.new()
var _text := Label.new()
var _options := HBoxContainer.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	visible = false
	_rng.randomize()
	add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, 10, 18, UiTheme.WOOD, 2))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_bottom = -24
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	var head := HBoxContainer.new()
	_name.add_theme_font_size_override("font_size", 20)
	head.add_child(_name)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	_hearts.add_theme_color_override("font_color", Color(0.75, 0.2, 0.2))
	_hearts.add_theme_font_size_override("font_size", 18)
	head.add_child(_hearts)
	col.add_child(head)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(620, 60)
	_text.add_theme_font_size_override("font_size", 17)
	col.add_child(_text)
	_options.add_theme_constant_override("separation", 8)
	col.add_child(_options)


## Empieza a hablar con un vecino.
func open(villager) -> void:
	npc = villager
	npc.talking = true
	var who: String = npc.who.name
	var lines: Dictionary = Dialogues.LINES[who]
	var first := GameState.friendship(who) == 0
	var gift := GameState.talk(who)
	var hello: String = lines.intro if first else _pick(lines.hello)
	_show(hello + ("\n\n" + gift if gift != "" else ""))
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if npc:
		npc.talking = false
	visible = false
	closed.emit()


func _show(text: String) -> void:
	var who: String = npc.who.name
	var lvl := GameState.friendship(who)
	_name.text = "%s  ·  %s" % [who, npc.who.role]
	_hearts.text = "♥".repeat(lvl) + "♡".repeat(Dialogues.MAX_FRIEND - lvl)
	_text.text = text
	for ch in _options.get_children():
		_options.remove_child(ch)
		ch.queue_free()
	var lines: Dictionary = Dialogues.LINES[who]
	_option("[1] Háblame de hormigas", func(): _show(_pick(lines.ants)))
	var live := Dialogues.live(who, GameState)
	_option("[2] ¿Qué hay de nuevo?", func(): _show(live if live != "" and _rng.randf() < 0.7 else _pick(lines.chat)))
	var mine: Array = range(GameState.requests.size()).filter(func(i): return GameState.requests[i].who == who)
	if not mine.is_empty(): # encargo suyo aceptado: entregar o recordatorio
		_option("[3] Tu encargo", _request.bind(mine[0]))
	elif GameState.offers.any(func(o): return o.who == who):
		_option("[3] ¿Necesitas algo?", func(): _show("%s\n\nLo he dejado apuntado en el tablón de la plaza." %
			GameState.offers.filter(func(o): return o.who == who)[0].text))
	_option("[Esc] Adiós", close)
	reset_size()


func _request(i: int) -> void:
	var r: Dictionary = GameState.requests[i]
	var sp: String = GameState.species(r.species).name
	if Requests.source(GameState, r).is_empty():
		var left := int(r.due) - GameState.abs_day()
		_show("Sigo esperando %s. Te quedan %d días." % ["la reina de %s" % sp if r.kind == "reina"
			else "la colonia de %s con %d obreras" % [sp, int(r.workers)], left])
		return
	var money: float = r.money
	var rep: int = r.rep
	GameState.deliver_request(i)
	Sfx.play("exito")
	_show("¡Justo lo que quería! Toma, %.0f €. Ya se corre la voz: +%d de reputación." % [money, rep])


func _option(text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	_options.add_child(b)


## Atajos de teclado: 1 y 2 eligen, Esc o E se despide.
func key(code: Key) -> void:
	var buttons := _options.get_children()
	match code:
		KEY_1: buttons[0].pressed.emit()
		KEY_2: buttons[1].pressed.emit()
		KEY_3:
			for b in buttons:
				if b.text.begins_with("[3]"):
					b.pressed.emit()
		KEY_ESCAPE, KEY_E: close()


func _pick(list: Array) -> String:
	return list[_rng.randi() % list.size()]
