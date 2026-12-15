extends Node
# Ejecutar: godot --headless res://tests/test_garden.tscn

func _ready() -> void:
	var g = load("res://scenes/garden/garden.gd").new()
	assert(g.zone_at(Vector2(20, 15)) == "Césped")
	assert(g.zone_at(Vector2(6, 20)) == "Tierra")
	assert(g.zone_at(Vector2(30, 8)) == "Baldosas")
	assert(g.zone_at(Vector2(20, 1)) == "Base del muro")
	assert(g.zone_at(Vector2(-1, 5)) == "Fuera")

	# Apuntar: ojo a 1.6 m, piedra 1.5 m delante en el suelo
	var L = load("res://scenes/garden/liftable.gd")
	var a = L.new(); a.position = Vector3(0, 0, -1.5)
	var b = L.new(); b.position = Vector3(1.5, 0, 0)
	add_child(a); add_child(b)
	g.liftables = [a, b]
	var eye := Vector3(0, 1.6, 0)
	var look_a: Vector3 = (a.position - eye).normalized()
	assert(g.target_liftable(eye, look_a) == a, "apunto a la piedra a")
	assert(g.target_liftable(eye, Vector3.UP) == null, "mirando al cielo, nada")
	assert(g.target_liftable(Vector3(0, 1.6, 10), look_a) == null, "fuera de alcance")
	a.toggle(); assert(a.lifted and a.body.rotation.z > 1.0)
	a.toggle(); assert(not a.lifted and a.body.position == Vector3.ZERO)

	print("OK jardín")
	g.free()
	get_tree().quit()
