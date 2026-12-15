extends CharacterBody3D
## Jugador en primera persona. La lupa reduce el campo de visión; con ella vas y giras más despacio.

const SPEED := 3.0
const MOUSE_SENS := 0.0025
const FOV_NORMAL := 75.0
const EYE_STANDING := 1.6
const EYE_CROUCHED := 0.6

var cam := Camera3D.new()
var body := preload("res://scenes/garden/player_body.gd").new() # manos, torso y piernas


func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	col.shape = cap
	col.position.y = 0.85
	add_child(col)
	cam.position.y = EYE_STANDING
	cam.fov = FOV_NORMAL
	cam.near = 0.02 # para poder acercarse mucho al suelo
	add_child(cam)
	add_child(body)
	body.build(cam)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := MOUSE_SENS * cam.fov / FOV_NORMAL
		rotate_y(-event.relative.x * s)
		cam.rotation.x = clampf(cam.rotation.x - event.relative.y * s, -1.5, 1.5)


func _physics_process(delta: float) -> void:
	var input := Vector2(
		int(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
			- int(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		int(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
			- int(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	var crouched := Input.is_physical_key_pressed(KEY_C)
	cam.position.y = move_toward(cam.position.y, EYE_CROUCHED if crouched else EYE_STANDING, 4.0 * delta)
	var speed := SPEED * cam.fov / FOV_NORMAL * (0.4 if crouched else 1.0)
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	body.update(delta, Vector2(velocity.x, velocity.z).length(), cam.position.y, cam.fov <= 30.0)


func zoom_by(factor: float) -> void:
	cam.fov = clampf(cam.fov / factor, GameState.min_fov(), FOV_NORMAL) # la lupa 10× de la tienda deja acercar más


func eye_forward() -> Vector3:
	return -cam.global_transform.basis.z
