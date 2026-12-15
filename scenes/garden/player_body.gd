extends Node3D
## Cuerpo del jugador en primera persona, hecho de mallas continuas (como los personajes de otros juegos):
## cada brazo con su mano es una sola pieza (dedos juntos y pulgar), y torso + piernas + zapatos otra,
## que se rehace al andar para doblar caderas y rodillas. La mano derecha empuña la lupa.
## Con la lupa puesta las manos se apartan, y agachado no se dibuja el cuerpo (la cámara quedaría dentro).

const Tex := preload("res://scripts/tex.gd")
const SKIN := Color(0.7, 0.49, 0.37)
const SHIRT := Color(0.24, 0.4, 0.56)
const JEANS := Color(0.17, 0.22, 0.36)
const BELT := Color(0.24, 0.15, 0.08)
const SHOE := Color(0.33, 0.2, 0.11)
const SEG := 14 # lados de cada anillo

var arms := Node3D.new() # va dentro de la cámara
var _right := MeshInstance3D.new()
var _left := MeshInstance3D.new()
var _body := MeshInstance3D.new()
var _mat := StandardMaterial3D.new()
var _pose := Vector4(INF, 0, 0, 0) # piernas con las que se hizo la malla del cuerpo
var _t := 0.0
var _breath := 0.0


## cam: la cámara del jugador (los brazos se cuelgan de ella para seguir la mirada).
func build(cam: Camera3D) -> void:
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true # los colores de arriba están en sRGB
	_mat.roughness = 0.85
	cam.add_child(arms)
	for arm in [_right, _left]:
		arm.material_override = _mat
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # las manos no echan sombras raras
		arms.add_child(arm)
	var fist := [[-1.35, -1.5, -1.0], [-1.35, -1.5, -1.0], [-1.4, -1.5, -1.0], [-1.45, -1.5, -1.0]]
	_right.mesh = _arm_mesh(1, fist, true) # puño cerrado sobre el mango
	_left.mesh = _arm_mesh(-1, [[-0.2, -0.3, -0.2], [-0.25, -0.35, -0.2], [-0.3, -0.4, -0.25], [-0.38, -0.48, -0.3]], false) # relajada
	_right.position = Vector3(0.23, -0.24, -0.4)
	_right.rotation = Vector3(0.25, 0.3, -1.05) # pulgar arriba: la lupa sale por encima del puño
	_left.position = Vector3(-0.27, -0.29, -0.38)
	_left.rotation = Vector3(0.1, -0.35, -0.25)
	_lupa(_right)
	_body.material_override = _mat
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY # no se ve el cuerpo, solo las manos; la sombra sí queda
	add_child(_body)
	_rebuild_body(0.0, 0.0, -0.05, -0.05)


## Cada fotograma: balanceo al andar, respiración quieto, manos fuera con la lupa y cuerpo oculto agachado.
func update(delta: float, speed: float, eye_height: float, zoomed: bool) -> void:
	_t += delta * speed * 3.2
	_breath += delta
	var walk := clampf(speed / 3.0, 0.0, 1.0)
	var swing := sin(_t) * 0.45 * walk
	# la rodilla se dobla al llevar la pierna atrás
	_rebuild_body(swing, -swing, -maxf(0.0, -swing) * 1.4 - 0.05, -maxf(0.0, swing) * 1.4 - 0.05)
	arms.position = Vector3(cos(_t * 0.5) * 0.008, -absf(sin(_t * 0.5)) * 0.012, 0) * clampf(speed, 0.0, 1.0) # vaivén
	arms.position.y += sin(_breath * 1.6) * 0.003 * (1.0 - walk) # respiración
	arms.position.y -= 0.35 if zoomed else 0.0 # con la lupa, las manos bajan fuera de la vista
	_left.rotation.x = 0.1 + sin(_t) * 0.06 * walk
	_body.visible = eye_height > 1.2


# --- brazos -----------------------------------------------------------------

## Dedos (índice a meñique): largo de las 3 falanges, dónde está el nudillo (z) y grosor.
const FINGERS := [[0.044, 0.026, 0.021, -0.088, 0.0092], [0.048, 0.029, 0.022, -0.091, 0.0095],
	[0.045, 0.027, 0.021, -0.089, 0.009], [0.036, 0.021, 0.018, -0.083, 0.0078]]
const NAIL := Color(0.76, 0.55, 0.49)


## Antebrazo remangado, palma y dedos en una sola malla (los dedos nacen dentro de la palma, sin juntas).
## curls: por dedo, giro de cada falange (negativo = hacia la palma).
func _arm_mesh(side: int, curls: Array, fist: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sweep(st, [ # [centro, ancho, grosor, color]  (z+ = hacia el codo)
		[Vector3(0, 0, 0.36), 0.05, 0.05, SHIRT], [Vector3(0, 0, 0.2), 0.05, 0.048, SHIRT],
		[Vector3(0, 0, 0.165), 0.056, 0.053, SHIRT], [Vector3(0, 0, 0.14), 0.055, 0.052, SHIRT], # manga remangada
		[Vector3(0, 0, 0.134), 0.04, 0.037, SKIN], [Vector3(0, 0, 0.06), 0.036, 0.032, SKIN],
		[Vector3(0, 0, 0.0), 0.03, 0.024, SKIN], # muñeca
		[Vector3(0, 0.002, -0.04), 0.042, 0.02, SKIN], [Vector3(0, 0.003, -0.075), 0.046, 0.019, SKIN], # palma
		[Vector3(0, 0.003, -0.088), 0.043, 0.016, SKIN], [Vector3(0, 0.002, -0.095), 0.028, 0.011, SKIN],
		[Vector3(0, 0.002, -0.098), 0.01, 0.005, SKIN]], Vector3.RIGHT)
	var s := float(side)
	for f in FINGERS.size():
		var d: Array = FINGERS[f]
		var x := s * (-0.028 + f * 0.0185)
		var yaw := 0.0 if fist else (1.5 - f) * 0.045 * s # mano abierta: dedos un poco en abanico
		_sweep(st, _finger(Vector3(x, 0.004, d[3]), d, curls[f], yaw), Vector3.RIGHT)
	# pulgar: metacarpo dentro de la palma, 2 falanges y uña
	var th := [Vector3(-0.02 * s, -0.008, -0.03), Vector3(-0.045 * s, -0.018, -0.055), Vector3(-0.043 * s, -0.035, -0.078),
		Vector3(-0.03 * s, -0.047, -0.088), Vector3(-0.016 * s, -0.051, -0.092)] if fist else \
		[Vector3(-0.02 * s, -0.004, -0.025), Vector3(-0.043 * s, -0.008, -0.045), Vector3(-0.053 * s, -0.011, -0.063),
		Vector3(-0.057 * s, -0.012, -0.077), Vector3(-0.058 * s, -0.012, -0.085)] # relajado: al lado del índice
	var nail_dir := Vector3(0, -0.6, -0.8) if fist else Vector3(-0.4 * s, 0.9, 0).normalized() # hacia dónde mira la uña
	var tr := []
	for k in th.size():
		var rad: float = [0.016, 0.0125, 0.0108, 0.0096, 0.0078][k]
		var ring := [th[k], rad, rad * 0.88, SKIN]
		if k >= 3:
			ring.append(nail_dir)
		tr.append(ring)
	var tip: Vector3 = th[4] + (th[4] - th[3]).normalized() * 0.006
	tr.append([tip, 0.0055, 0.005, SKIN, nail_dir])
	_sweep(st, tr, Vector3.UP)
	return st.commit()


## Anillos de un dedo: base escondida en la palma, nudillo, 3 falanges con articulaciones algo más
## gruesas y punta redondeada con uña. knuckle: dónde nace; d: medidas de FINGERS; c: giro de cada falange.
func _finger(knuckle: Vector3, d: Array, c: Array, yaw: float) -> Array:
	var r0: float = d[4]
	var basis := Basis(Vector3.UP, yaw)
	var rings := [[knuckle + Vector3(0, -0.002, 0.026), r0 * 1.1, r0, SKIN], [knuckle, r0 * 1.15, r0 * 1.05, SKIN]] # nudillo
	var p := knuckle
	var a := 0.0
	for k in 3:
		a += c[k]
		var dir := basis * Vector3(0, sin(a), -cos(a))
		var back := basis * Vector3(0, cos(a), sin(a)) # dorso del dedo
		var r := r0 * (1.0 - 0.09 * k)
		var len: float = d[k]
		var nail: Variant = back if k == 2 else null
		var mid := [p + dir * len * 0.5, r * 1.02, r * 0.92, SKIN]
		if nail != null:
			mid.append(nail)
		rings.append(mid)
		p += dir * len
		if k < 2:
			rings.append([p, r * 1.06, r * 0.98, SKIN]) # articulación
		else: # punta redondeada
			rings.append([p, r * 0.98, r * 0.88, SKIN, nail])
			rings.append([p + dir * r * 0.55, r * 0.78, r * 0.7, SKIN, nail])
			rings.append([p + dir * r * 0.9, r * 0.38, r * 0.34, SKIN])
	return rings


## Lupa empuñada: el mango atraviesa el puño y la lente queda encima.
func _lupa(hand: Node3D) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(0.0, -0.026, -0.08) # dentro del hueco del puño
	holder.rotation = Vector3(0.0, 0.0, PI / 2.0) # mango hacia el lado del pulgar
	hand.add_child(holder)
	var wood: StandardMaterial3D = Tex.tinted(Tex.wood_neutral(), Color(0.45, 0.27, 0.14))
	_part(holder, Tex.lathe(PackedVector2Array([Vector2(0, -0.05), Vector2(0.012, -0.05), Vector2(0.015, -0.035),
		Vector2(0.013, 0.02), Vector2(0.015, 0.05), Vector2(0.01, 0.065), Vector2(0, 0.066)]), 20), Vector3.ZERO, wood)
	var brass: StandardMaterial3D = Tex.galvanized(Color(0.78, 0.62, 0.26))
	var ferrule := CylinderMesh.new()
	ferrule.top_radius = 0.009
	ferrule.bottom_radius = 0.011
	ferrule.height = 0.025
	_part(holder, ferrule, Vector3(0, 0.075, 0), brass)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.046
	ring.outer_radius = 0.054
	_part(holder, ring, Vector3(0, 0.138, 0), brass).rotation.x = PI / 2.0
	var glass := CylinderMesh.new()
	glass.top_radius = 0.047
	glass.bottom_radius = 0.047
	glass.height = 0.005
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.8, 0.9, 1.0, 0.22)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.02
	gm.metallic_specular = 1.0
	_part(holder, glass, Vector3(0, 0.138, 0), gm).rotation.x = PI / 2.0


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


# --- torso y piernas --------------------------------------------------------

## Rehace la malla del cuerpo si las piernas se han movido (hip_*: giro de cadera; knee_*: de rodilla).
func _rebuild_body(hip_l: float, hip_r: float, knee_l: float, knee_r: float) -> void:
	var pose := Vector4(hip_l, hip_r, knee_l, knee_r)
	if _pose.x != INF and (pose - _pose).length() < 0.01: # quieto: no hace falta rehacerla
		return
	_pose = pose
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := func(y: float) -> Vector3: return Vector3(0, y, 0.2)
	_sweep(st, [ # [centro, ancho, fondo, color] de la entrepierna a los hombros
		[c.call(0.6), 0.1, 0.07, JEANS], [c.call(0.63), 0.158, 0.105, JEANS], [c.call(0.72), 0.162, 0.11, JEANS], [c.call(0.79), 0.163, 0.113, JEANS],
		[c.call(0.795), 0.166, 0.116, BELT], [c.call(0.835), 0.166, 0.116, BELT], [c.call(0.84), 0.165, 0.115, SHIRT],
		[c.call(0.95), 0.167, 0.118, SHIRT], [c.call(1.1), 0.164, 0.12, SHIRT], [c.call(1.24), 0.155, 0.118, SHIRT], # no más ancho
		[c.call(1.32), 0.14, 0.1, SHIRT], # que la barriga: si no, el pecho asoma por los lados al mirar abajo
		[c.call(1.37), 0.09, 0.07, SHIRT], [c.call(1.38), 0.02, 0.02, SHIRT]], Vector3.RIGHT)
	for leg in [[-1.0, hip_l, knee_l], [1.0, hip_r, knee_r]]:
		_leg(st, leg[0], leg[1], leg[2])
	_body.mesh = st.commit()


## Pierna con zapato: cadera (dentro del torso), rodilla, tobillo y pie hacia delante.
func _leg(st: SurfaceTool, side: float, hip: float, knee: float) -> void:
	var h := Vector3(0.076 * side, 0.8, 0.2) # dentro del torso: de pie, el muslo no asoma por los lados ni por delante
	var d1 := Vector3(0, -cos(hip), -sin(hip))
	var b := hip + knee
	var d2 := Vector3(0, -cos(b), -sin(b))
	var f := Vector3(0.08 * side, sin(b), -cos(b)).normalized() # punta un poco hacia fuera
	var k := h + d1 * 0.34
	var an := k + d2 * 0.33
	_sweep(st, [[h, 0.07, 0.07, JEANS], [h + d1 * 0.12, 0.072, 0.072, JEANS], [h + d1 * 0.24, 0.066, 0.066, JEANS],
		[k, 0.062, 0.062, JEANS], [k + d2 * 0.14, 0.058, 0.058, JEANS], [k + d2 * 0.28, 0.055, 0.055, JEANS],
		[an, 0.06, 0.06, JEANS], [an + d2 * 0.006, 0.052, 0.052, SHOE], # bajo del pantalón y zapato
		[an + d2 * 0.07, 0.055, 0.05, SHOE], [an + d2 * 0.085 + f * 0.07, 0.052, 0.04, SHOE],
		[an + d2 * 0.09 + f * 0.15, 0.045, 0.032, SHOE], [an + d2 * 0.088 + f * 0.2, 0.03, 0.022, SHOE],
		[an + d2 * 0.085 + f * 0.215, 0.008, 0.008, SHOE]], Vector3.RIGHT)


# --- malla continua ---------------------------------------------------------

## Tubo liso que pasa por los anillos dados ([centro, semiancho, semigrosor, color]) y cerrado por los extremos.
## El marco de cada anillo se transporta a lo largo del camino (side_hint fija hacia dónde va el "ancho").
func _sweep(st: SurfaceTool, rings: Array, side_hint: Vector3) -> void:
	var n := rings.size()
	var frames := []
	var side := side_hint
	for i in n:
		var t: Vector3 = (rings[mini(i + 1, n - 1)][0] - rings[maxi(i - 1, 0)][0]).normalized()
		side = (side - t * side.dot(t)).normalized()
		frames.append([t, side, side.cross(t)])
	var pts := []
	var nrm := []
	for i in n:
		var rg: Array = rings[i]
		var fr: Array = frames[i]
		var ring_p := []
		var ring_n := []
		for s in SEG:
			var ang := TAU * s / SEG
			var rx := maxf(rg[1], 0.001)
			var ry := maxf(rg[2], 0.001)
			ring_p.append(rg[0] + fr[1] * cos(ang) * rx + fr[2] * sin(ang) * ry)
			ring_n.append((fr[1] * cos(ang) / rx + fr[2] * sin(ang) / ry).normalized())
		pts.append(ring_p)
		nrm.append(ring_n)
	for i in n - 1:
		for s in SEG:
			var s1 := (s + 1) % SEG
			var q := [[i, s], [i, s1], [i + 1, s1], [i + 1, s]]
			for v in [0, 1, 2, 0, 2, 3]: # caras hacia fuera
				var ix: Array = q[v]
				st.set_color(_vcol(rings[ix[0]], nrm[ix[0]][ix[1]]))
				st.set_normal(nrm[ix[0]][ix[1]])
				st.add_vertex(pts[ix[0]][ix[1]])
	for end in [0, n - 1]: # tapas
		var tn: Vector3 = frames[end][0] * (-1.0 if end == 0 else 1.0)
		for s in SEG:
			var tri := [rings[end][0], pts[end][s], pts[end][(s + 1) % SEG]]
			if end != 0:
				tri = [tri[0], tri[2], tri[1]]
			for p in tri:
				st.set_color(rings[end][3])
				st.set_normal(tn)
				st.add_vertex(p)


## Color de un vértice: el del anillo, o el de la uña si el anillo la lleva ([4] = hacia dónde mira) y el vértice da a ese lado.
func _vcol(ring: Array, n: Vector3) -> Color:
	if ring.size() > 4 and n.dot(ring[4]) > 0.5:
		return NAIL
	return ring[3]
