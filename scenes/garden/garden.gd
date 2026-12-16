extends Node3D
## Jardín 3D en primera persona: zonas, objetos levantables, sol, noche, lluvia y hormigas.

const Player := preload("res://scenes/garden/player.gd")
const Liftable := preload("res://scenes/garden/liftable.gd")
const Decor := preload("res://scenes/garden/decor.gd")
const Ant := preload("res://scenes/ant/ant.gd")
const Spawner := preload("res://scripts/ant_spawner.gd")
const Capture := preload("res://scripts/capture.gd")
const Encyclopedia := preload("res://scripts/encyclopedia.gd")
const Shop := preload("res://scripts/shop.gd")
const MissionsPanel := preload("res://scripts/missions_panel.gd")
const CrossesPanel := preload("res://scripts/crosses_panel.gd")
const EndingPanel := preload("res://scripts/ending_panel.gd")
const House := preload("res://scenes/house/house.gd")
const Town := preload("res://scenes/town/town.gd")
const DialoguePanel := preload("res://scripts/dialogue_panel.gd")
const Market := preload("res://scripts/market.gd")
const RequestsPanel := preload("res://scripts/requests_panel.gd")

const SIZE := Vector2(40, 30) # metros (x, z); el muro está en z = 0
const REACH := 2.5 # distancia máxima para levantar algo (m)
const AIM_ANGLE := 0.35 # tolerancia al apuntar (rad)
const ANT_REACH := 1.5
const ANT_AIM_ANGLE := 0.12
const CAPTURE_REACH := 1.2 # hay que estar cerca para acercar el bote
const CONTROLS := """Clic  mirar con el ratón       Esc  menú de pausa
WASD  andar       C  agacharse       Rueda / Z X  lupa
E  levantar piedras y macetas · en casa: montar tubo, meter reina o cuidar · V  observar de cerca
F  capturar una hormiga       L  flexo       M  manta térmica
Tab  enciclopedia y botes       T  tienda       J  misiones (elegir objetivo)       O  ocultar objetivo       K  cruces
P  pausa       + / -  velocidad del tiempo       F5  guardar       F9  cargar"""
# La casa está en el jardín, en el lado este, con la puerta mirando al jardín (hacia -x).
const HOUSE_POS := Vector3(36.0, 0.02, 19.5) # 2 cm por encima del suelo del jardín: sin parpadeos con el césped
const HOUSE_YAW := -PI / 2.0
const SPAWN := Vector3(20, 0, 17)
const TUTORIAL_CAPTURE := 3 # paso del tutorial "Captura la reina marcada" (data/tutorial.gd)
const MAX_SURFACE_ANTS := 40
const NEST_CHANCE := 0.45 # probabilidad de que una piedra o maceta tenga nido debajo
# Zonas en el suelo (x, z, ancho, fondo). Si se solapan, gana la última.
const ZONES := [
	["Césped", Rect2(0, 0, 40, 30), Color(0.2, 0.34, 0.12)],
	["Tierra", Rect2(3, 18, 12, 8), Color(0.36, 0.25, 0.15)],
	["Baldosas", Rect2(24, 4, 13, 9), Color(0.5, 0.47, 0.42)],
	["Base del muro", Rect2(0, 0, 40, 1.5), Color(0.2, 0.3, 0.12)],
	["Casa", Rect2(33.0, 16.5, 6.0, 6.0), Color(0.45, 0.43, 0.4)], # sin hierba ni hormigas sueltas
]
const OBJECTS := [
	["Piedra", Vector2(5, 20)], ["Piedra", Vector2(8, 22.5)], ["Piedra", Vector2(11, 19.5)],
	["Piedra", Vector2(6.5, 24.5)], ["Piedra", Vector2(13, 25)], ["Piedra", Vector2(18, 12)],
	["Piedra", Vector2(21, 24)], ["Piedra", Vector2(4, 0.8)], ["Piedra", Vector2(16, 0.7)],
	["Piedra", Vector2(31, 0.9)], ["Piedra", Vector2(19.5, 15.5)],
	["Maceta", Vector2(25, 5)], ["Maceta", Vector2(26.2, 5)], ["Maceta", Vector2(36, 12)],
	["Maceta", Vector2(30, 12)],
]

var player
var liftables: Array = []
var sun: DirectionalLight3D
var env: Environment
var sky := preload("res://scenes/garden/sky.gd").new()
var decor := Decor.new()
var rain: CPUParticles3D
var capture: Control
var encyclopedia: Control
var shop: Control
var missions: Control
var crosses := CrossesPanel.new()
var ending := EndingPanel.new()
var ants: Array = [] # hormigas sueltas por el jardín
var house := House.new()
var town := Town.new()
var dialogue := DialoguePanel.new()
var market := Market.new()
var board := RequestsPanel.new()
var guide_queen: Node3D = null # reina marcada del tutorial (solo la primera vez, hasta que la capturas)
var guide_marker := Node3D.new()
const GUIDE_SPOT := Vector3(23.0, 0.012, 14.5) # a unos pasos de donde apareces, en el césped
var _last_hour := -1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_build_world()
	player = Player.new()
	player.position = SPAWN
	add_child(player)
	player.cam.make_current() # la cámara de observación de la casa entra antes y se quedaría como activa
	house.player = player
	_build_rain()
	_build_ui()
	_build_guide_marker()
	_rng.randomize()
	_last_hour = int(GameState.total_hours()) - 1 # la primera hora se genera al empezar


func _build_world() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky.make()
	env.fog_sky_affect = 0.0 # la bruma del horizonte ya la pinta el cielo
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0 # sombras más nítidas (las paredes de la casa no dejan pasar luz)
	add_child(sun)
	house.position = HOUSE_POS
	house.rotation.y = HOUSE_YAW
	add_child(house)

	# colisiones: suelo, muro al norte y setos en los otros lados (el aspecto lo pone decor.gd)
	_static_box(Vector3(SIZE.x / 2, -0.5, SIZE.y / 2), Vector3(SIZE.x, 1, SIZE.y), null)
	_static_box(Vector3(SIZE.x / 2, 1.0, -0.15), Vector3(SIZE.x, 2.0, 0.3), null)
	_static_box(Vector3(10.2, 0.7, SIZE.y + 0.4), Vector3(22.0, 1.4, 0.8), null) # seto sur, con la cancela al pueblo
	_static_box(Vector3(31.8, 0.7, SIZE.y + 0.4), Vector3(18.0, 1.4, 0.8), null)
	_static_box(Vector3(-0.4, 0.7, SIZE.y / 2), Vector3(0.8, 1.4, SIZE.y), null)
	_static_box(Vector3(SIZE.x + 0.4, 0.7, SIZE.y / 2), Vector3(0.8, 1.4, SIZE.y), null)
	for o in OBJECTS:
		var l := Liftable.new()
		l.kind = o[0]
		l.position = Vector3(o[1].x, 0.02, o[1].y)
		add_child(l)
		liftables.append(l)
	var nest_rng := RandomNumberGenerator.new()
	nest_rng.seed = hash([GameState.world_seed, "nidos"]) # mismos nidos en cada partida del mismo mundo
	for l in liftables:
		if nest_rng.randf() < NEST_CHANCE:
			l.nest = Spawner.pick_species_for_zone(nest_rng, zone_at(Vector2(l.position.x, l.position.z)))
	add_child(decor)
	var nests := liftables.filter(func(x): return x.nest != null).map(func(x): return x.position)
	decor.build(ZONES, zone_at, nests)
	add_child(town)
	town.build(decor)


func _build_rain() -> void:
	rain = CPUParticles3D.new()
	var drop := BoxMesh.new()
	drop.size = Vector3(0.01, 0.35, 0.01)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.8, 0.85, 0.95, 0.45)
	drop.material = mat
	rain.mesh = drop
	rain.amount = 2500
	rain.lifetime = 0.7
	rain.position.y = 7.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(9, 0.1, 9)
	rain.direction = Vector3.DOWN
	rain.spread = 3.0
	rain.gravity = Vector3.ZERO
	rain.initial_velocity_min = 11.0
	rain.initial_velocity_max = 13.0
	player.add_child(rain) # la lluvia sigue al jugador


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	Hud.set_controls(CONTROLS)
	capture = Capture.new()
	capture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capture.finished.connect(_on_capture_finished)
	ui.add_child(capture)
	encyclopedia = Encyclopedia.new()
	ui.add_child(encyclopedia)
	shop = Shop.new()
	ui.add_child(shop)
	GameState.order_arrived.connect(_on_order_arrived) # método, no lambda: se desconecta solo al cambiar de escena
	GameState.colony_event.connect(_on_alert)
	GameState.mission_done.connect(_on_mission)
	missions = MissionsPanel.new()
	ui.add_child(missions)
	ui.add_child(dialogue)
	ui.add_child(market)
	ui.add_child(board)
	ui.add_child(crosses)
	ui.add_child(ending)
	GameState.game_won.connect(ending.open)


func _process(delta: float) -> void:
	var menu_open: bool = encyclopedia.visible or shop.visible or missions.visible or crosses.visible or ending.visible or house.panel.visible \
		or dialogue.visible or market.visible or board.visible or Hud.pause_open()
	var inside := house.contains(player.global_position)
	player.set_physics_process(not capture.active() and not menu_open and not house.observing())
	Hud.set_game(not menu_open or Hud.pause_open())
	Hud.set_magnifier(player.cam.fov <= 30.0)
	if player.cam.fov <= 30.0:
		GameState.tut("lupa")
	if player.position.distance_to(SPAWN) > 3.0:
		GameState.tut("andar")
	var w: int = GameState.weather
	var dull := w == GameState.Weather.LLUVIA or w == GameState.Weather.NUBLADO
	# el sol sale a las 6, está arriba a las 13 y se pone a las 20
	var elev := sin((GameState.hour - 6.0) / 14.0 * PI)
	var day := clampf(elev * 2.0 + 0.15, 0.0, 1.0)
	sun.rotation = Vector3(-clampf(elev, 0.08, 1.0) * 1.35, (GameState.hour - 13.0) / 7.0 * 1.2, 0)
	sun.light_energy = clampf(elev * 2.0, 0.0, 1.0) * (0.25 if dull else 0.8)
	env.ambient_light_color = Color(0.22, 0.27, 0.42).lerp(Color(0.75, 0.8, 0.85), day)
	env.ambient_light_energy = lerpf(0.7, 0.3, day) + (0.15 if dull else 0.0) # de noche, algo de luz de luna
	if inside: # dentro, luz cálida de casa en vez de la del cielo
		env.ambient_light_color = Color(0.85, 0.8, 0.75)
		env.ambient_light_energy = 0.3
	var windy := w in [GameState.Weather.VIENTO, GameState.Weather.LLUVIA]
	sky.update(Basis.from_euler(Vector3(-elev * 1.35, sun.rotation.y, 0)).z,
		GameState.Weather.keys()[w].to_lower(), 3.0 if windy else 1.0, delta)
	sun.light_color = Color(1.0, 0.72, 0.5).lerp(Color(1.0, 0.97, 0.92), clampf(elev * 3.0, 0.0, 1.0)) # luz cálida al atardecer
	env.fog_enabled = true # un poco de bruma siempre da profundidad
	env.fog_density = 0.04 if w == GameState.Weather.LLUVIA else (0.012 if dull else 0.004)
	decor.update_season(GameState.season())
	decor.set_wind(2.5 if windy else 1.0)
	env.fog_light_color = Color(0.55, 0.58, 0.62) * day
	rain.emitting = w == GameState.Weather.LLUVIA and not inside # dentro no llueve
	Sfx.set_ambience(w == GameState.Weather.LLUVIA, day > 0.5 and not dull and not inside)

	var now := int(GameState.total_hours())
	_last_hour = maxi(_last_hour, now - 48) # tras un salto grande de tiempo, solo simula 2 días
	while _last_hour < now:
		_last_hour += 1
		spawn_hour()

	if inside:
		Hud.set_id_card({}, "")
		GameState.tut("casa")
		house.update_hud(delta, menu_open)
		return
	_update_guide(delta)
	var here := Vector2(player.position.x, player.position.z)
	var status := "Jardín · %s" % zone_at(here)
	var street := town.area_at(player.position)
	if street != "":
		status = "Pueblo · %s" % street
	if Spawner.is_flight_day(GameState.month(), w, GameState.base_temp + 4.0, GameState.rained_yesterday):
		status += "\nHuele a tierra mojada… buen día para vuelos nupciales"
	Hud.set_status(status)
	var prompt := ""
	var id_ant = null
	var eye: Vector3 = player.cam.global_position
	var l = target_liftable(eye, player.eye_forward())
	if l:
		prompt = "[E] %s %s" % ["Soltar" if l.lifted else "Levantar", l.kind.to_lower()]
	else:
		var person = aimed_villager()
		var a = target_node(visible_ants(), eye, player.eye_forward(), ANT_REACH, ANT_AIM_ANGLE)
		if aiming_board():
			prompt = "Tablón de encargos   [E] Ver encargos"
		elif person:
			prompt = "%s  ·  %s   [E] %s" % [person.who.name, person.who.role,
				"Mercado de colonias" if person.who.get("market", false) else "Hablar"]
		elif a:
			prompt = describe_ant(a, eye.distance_to(a.global_position), player.cam.fov)
			if eye.distance_to(a.global_position) <= CAPTURE_REACH:
				prompt += "   [F] Capturar"
			if player.cam.fov <= 30.0 and GameState.discovered.has(a.species.id): # con lupa y especie ya capturada
				id_ant = a
	Hud.set_prompt("" if capture.active() else prompt)
	if id_ant and not capture.active() and not menu_open:
		Hud.set_id_card(id_ant.species, id_ant.caste)
	else:
		Hud.set_id_card({}, "")


func _unhandled_input(event: InputEvent) -> void:
	if Hud.pause_open():
		return # el menú de pausa se encarga
	if house.observing():
		house.observe_input(event)
		return
	if event is InputEventMouseButton and event.pressed and not house.panel.visible and not dialogue.visible and not market.visible and not board.visible:
		match event.button_index:
			MOUSE_BUTTON_LEFT: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			MOUSE_BUTTON_WHEEL_UP: player.zoom_by(1.15)
			MOUSE_BUTTON_WHEEL_DOWN: player.zoom_by(1.0 / 1.15)
	elif event is InputEventKey and event.pressed and not event.echo:
		if house.panel.visible:
			if event.keycode == KEY_ESCAPE:
				house.close_panel()
			return
		if dialogue.visible:
			dialogue.key(event.keycode)
			return
		if market.visible or board.visible:
			if event.keycode in [KEY_ESCAPE, KEY_E]:
				market.close()
				board.close()
			return
		if capture.active():
			if event.keycode == KEY_SPACE:
				capture.try_hit()
			elif event.keycode == KEY_Q:
				capture.cancel()
			return
		if shop.visible:
			if event.keycode in [KEY_T, KEY_ESCAPE]:
				shop.toggle()
			return
		if missions.visible:
			if event.keycode in [KEY_J, KEY_ESCAPE]:
				missions.toggle()
			return
		if ending.visible:
			if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_E]:
				ending.close()
			return
		if crosses.visible:
			if event.keycode in [KEY_K, KEY_ESCAPE]:
				crosses.toggle()
			return
		if encyclopedia.visible:
			if event.keycode == KEY_TAB:
				encyclopedia.toggle()
			elif event.keycode == KEY_H:
				encyclopedia.flip_page()
			elif event.keycode >= KEY_1 and event.keycode < KEY_1 + mini(GameState.botes_max, 9):
				GameState.release(event.keycode - KEY_1)
				encyclopedia.refresh()
			return
		match event.keycode:
			KEY_TAB:
				encyclopedia.toggle()
				GameState.tut("enciclopedia")
			KEY_T: shop.toggle()
			KEY_J:
				missions.toggle()
				GameState.tut("diario")
			KEY_K: crosses.toggle()
			KEY_F: _start_capture()
			KEY_ESCAPE: Hud.open_pause()
			KEY_Z: player.zoom_by(1.3)
			KEY_X: player.zoom_by(1.0 / 1.3)
			KEY_E, KEY_L, KEY_M, KEY_V:
				if house.contains(player.global_position):
					house.handle_key(event.keycode)
					return
				if event.keycode != KEY_E:
					return
				var npc = aimed_villager()
				if aiming_board():
					board.open()
					return
				if npc and npc.who.get("market", false):
					market.open()
					return
				if npc:
					npc.face(player.global_position)
					dialogue.open(npc)
					return
				var l = target_liftable(player.cam.global_position, player.eye_forward())
				if l:
					l.toggle(GameState.temperature())
					GameState.tut("levantar")


func zone_at(p: Vector2) -> String:
	for i in range(ZONES.size() - 1, -1, -1):
		if ZONES[i][1].has_point(p):
			return ZONES[i][0]
	return "Fuera"


## El objeto al que apuntas con la mirilla, si está a tu alcance.
func target_liftable(origin: Vector3, forward: Vector3):
	return target_node(liftables, origin, forward, REACH, AIM_ANGLE)


## El nodo más centrado en la mirilla dentro de `reach` metros y `max_angle` radianes.
func target_node(nodes: Array, origin: Vector3, forward: Vector3, reach: float, max_angle: float):
	var best = null
	var best_angle := max_angle
	for n in nodes:
		var to: Vector3 = n.global_position - origin
		if to.length() > reach:
			continue
		var a := forward.angle_to(to)
		if a < best_angle:
			best = n
			best_angle = a
	return best


## Lo que ves de una hormiga: de lejos solo que está; con lupa o muy cerca, su casta,
## y la especie solo si ya la tienes en la enciclopedia.
func describe_ant(a: Node3D, dist: float, fov: float) -> String:
	if fov > 30.0 and dist > 0.6:
		return "Hay una hormiga ahí (agáchate y usa la lupa)"
	var sp_name: String = a.species.name if GameState.discovered.has(a.species.id) else "especie desconocida"
	return "%s · %s" % [Encyclopedia.caste_title(a.caste), sp_name]


func _start_capture() -> void:
	var eye: Vector3 = player.cam.global_position
	var a = target_node(visible_ants(), eye, player.eye_forward(), CAPTURE_REACH, ANT_AIM_ANGLE)
	if a == null:
		return
	if GameState.captured.size() >= GameState.botes_max:
		show_toast("No te quedan botes vacíos (suelta alguno en [Tab])")
		return
	capture.start(a, player.cam.fov, player.cam.position.y < 1.0)


func _on_capture_finished(a: Node3D, result: String) -> void:
	match result:
		"ok":
			Sfx.play("exito")
			GameState.add_capture(a.species.id, a.caste)
			GameState.check_missions()
			var msg := "¡Capturada! %s de %s" % [Encyclopedia.caste_title(a.caste), a.species.name]
			if GameState.last_reward > 0.0:
				msg += "\n¡Especie nueva! +%.0f €" % GameState.last_reward
			show_toast(msg, "exito")
			if a == guide_queen:
				GameState.tut("reina_marcada") # ya no vuelve a salir
			remove_ant(a)
		"fail":
			Sfx.play("fallo")
			a.flee(a.get_parent().to_local(player.global_position))
			show_toast("¡Se ha asustado y huye!", "aviso")
		"escape":
			Sfx.play("fallo")
			show_toast("Se ha escapado por una grieta…", "aviso")
			remove_ant(a)


func aiming_board() -> bool:
	return target_node([town.board], player.cam.global_position, player.eye_forward(), 3.5, 0.35) != null


## El vecino al que miras (a 4 m como mucho), o null.
func aimed_villager():
	var heads := town.villagers.filter(func(v): return v.visible).map(func(v): return v.head)
	var h = target_node(heads, player.cam.global_position, player.eye_forward(), 4.0, 0.2)
	return h.get_parent() if h else null


## Tutorial: una reina sin alas fácil de encontrar, con una flecha encima. Sale en el paso de capturar
## y se queda hasta que la capturas; si se escapa, sale otra. Después, nunca más.
func _update_guide(delta: float) -> void:
	if guide_queen and guide_queen not in ants:
		guide_queen = null # se escapó (o la capturaste)
	var step := TUTORIAL_CAPTURE
	var wanted: bool = GameState.tutorial >= step and "reina_marcada" not in GameState.tut_flags
	if wanted and guide_queen == null:
		guide_queen = Ant.new().setup(GameState.species("lasius_niger"), "reina", GUIDE_SPOT, 0.3, 1e12)
		add_child(guide_queen)
		ants.append(guide_queen)
	guide_marker.visible = guide_queen != null
	if guide_queen:
		guide_marker.global_position = guide_queen.global_position
		var arrow: Node3D = guide_marker.get_child(0)
		arrow.position.y = 0.55 + sin(Time.get_ticks_msec() / 250.0) * 0.08 # la flecha sube y baja
		arrow.rotate_y(delta * 2.0)


func _build_guide_marker() -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.8, 0.15)
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.no_depth_test = true # se ve aunque la tape la hierba
	var cone := CylinderMesh.new() # flecha apuntando hacia abajo
	cone.top_radius = 0.09
	cone.bottom_radius = 0.0
	cone.height = 0.2
	cone.material = gold
	var arrow := MeshInstance3D.new()
	arrow.mesh = cone
	guide_marker.add_child(arrow)
	var ring := TorusMesh.new() # círculo en el suelo alrededor de la reina
	ring.inner_radius = 0.16
	ring.outer_radius = 0.19
	ring.material = gold
	var rm := MeshInstance3D.new()
	rm.mesh = ring
	rm.position.y = 0.01
	guide_marker.add_child(rm)
	var label := Label3D.new()
	label.text = "Reina"
	label.font_size = 48
	label.pixel_size = 0.0025
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1.0, 0.85, 0.3)
	label.outline_size = 12
	label.position.y = 0.85
	guide_marker.add_child(label)
	guide_marker.visible = false
	add_child(guide_marker)


func remove_ant(a: Node3D) -> void:
	ants.erase(a)
	for l in liftables:
		l.hidden.erase(a)
		l.workers.erase(a)
	a.queue_free()


func _on_order_arrived(names: Array) -> void:
	_on_alert("Ha llegado tu pedido: " + ", ".join(names))


func _on_alert(text: String) -> void:
	Sfx.play("aviso")
	show_toast(text, "aviso")


func _on_mission(text: String) -> void:
	Sfx.play("exito")
	show_toast(text, "exito")


func show_toast(msg: String, kind := "info") -> void:
	Hud.toast(msg, kind)


func visible_ants() -> Array:
	var list := ants.duplicate()
	for l in liftables:
		if l.lifted:
			list.append_array(l.hidden)
			list.append_array(l.workers)
	return list


## Una hora de juego: aterrizan reinas y machos, salen obreras y se van las que cumplen su tiempo.
func spawn_hour() -> void:
	var g := GameState
	var t := g.temperature()
	var now := g.total_hours()
	for sp in Spawner.SPECIES:
		var rate := Spawner.queen_rate(sp, g.month(), g.hour, g.weather, t, g.rained_yesterday)
		if int(g.flight_boost.get(sp.id, -1)) == g.abs_day() and g.weather != g.Weather.LLUVIA:
			rate += sp.base * 0.5 # hoy caen las reinas de los alados que soltaste
		for i in Spawner.roll_count(_rng, rate):
			var r := _rng.randf()
			if r < 0.25:
				# reina recién fecundada que se esconde bajo una piedra o maceta (aguanta días ahí)
				_hide_under_stone(Ant.new().setup(sp, "reina", Vector3.ZERO, 0.1, now + 120.0), sp)
			else:
				_spawn_surface(sp, "reina" if r < 0.65 else ("reina_alada" if r < 0.85 else "macho"), now + 3.0)
	for i in Spawner.roll_count(_rng, Spawner.worker_rate(g.hour, g.weather, t)):
		var nests := liftables.filter(func(x): return x.nest != null)
		if nests.size() > 0:
			var home = nests[_rng.randi() % nests.size()]
			_spawn_at(home.nest, "obrera", Vector2(home.position.x, home.position.z) + _rand_offset(2.0), now + 1.0)
	_expire(now)


func _spawn_surface(sp: Dictionary, caste: String, expires: float) -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, SIZE)
	if _rng.randf() < 0.8:
		rect = _zone_rect(sp.zones[_rng.randi() % sp.zones.size()])
	_spawn_at(sp, caste, rect.position + Vector2(_rng.randf() * rect.size.x, _rng.randf() * rect.size.y), expires)


func _spawn_at(sp: Dictionary, caste: String, p: Vector2, expires: float) -> void:
	if ants.size() >= MAX_SURFACE_ANTS:
		return
	p = p.clamp(Vector2(0.5, 0.5), SIZE - Vector2(0.5, 0.5))
	if zone_at(p) == "Casa":
		return
	var a := Ant.new().setup(sp, caste, Vector3(p.x, 0.012, p.y), 1.5, expires)
	add_child(a)
	ants.append(a)


func _hide_under_stone(a: Node3D, sp: Dictionary) -> void:
	var good := liftables.filter(func(x): return zone_at(Vector2(x.position.x, x.position.z)) in sp.zones)
	var pool := good if good.size() > 0 else liftables
	pool[_rng.randi() % pool.size()].hide_ant(a)


func _expire(now: float) -> void:
	for a in ants.filter(func(x): return x.expires_at <= now):
		ants.erase(a)
		a.queue_free()
	for l in liftables:
		for a in l.hidden.filter(func(x): return x.expires_at <= now):
			l.hidden.erase(a)
			a.queue_free()


func _zone_rect(zone: String) -> Rect2:
	for z in ZONES:
		if z[0] == zone:
			return z[1]
	return Rect2(Vector2.ZERO, SIZE)


func _rand_offset(r: float) -> Vector2:
	return Vector2(_rng.randf_range(-r, r), _rng.randf_range(-r, r))


func _mesh(mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	mesh.material = mat
	m.mesh = mesh
	m.position = pos
	return m


func _box(pos: Vector3, size: Vector3, color: Color) -> void:
	var b := BoxMesh.new()
	b.size = size
	add_child(_mesh(b, color, pos))


## Caja con colisión; con color null solo colisiona (el suelo se pinta con las zonas).
func _static_box(pos: Vector3, size: Vector3, color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	if color != null:
		var b := BoxMesh.new()
		b.size = size
		body.add_child(_mesh(b, color, Vector3.ZERO))
	add_child(body)
