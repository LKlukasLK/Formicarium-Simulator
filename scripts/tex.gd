extends RefCounted
## Texturas y mallas generadas para el jardín y la casa (fase 2): cada material lleva color y relieve
## (normal map sacado de un mapa de alturas), así la luz del sol marca juntas, vetas y grano.
## Todo se genera una vez y se guarda en caché.

static var _cache := {}


## Material con relieve a partir de una función que da [color, altura 0-1] para cada píxel (u, v en 0-1).
static func make(key: String, size: int, pixel: Callable, bump := 4.0, roughness := 0.9) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var albedo := Image.create(size, size, false, Image.FORMAT_RGB8)
	var height := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var r: Array = pixel.call(float(x) / size, float(y) / size)
			albedo.set_pixel(x, y, r[0])
			var h: float = r[1]
			height.set_pixel(x, y, Color(h, h, h))
	height.bump_map_to_normal_map(bump)
	albedo.generate_mipmaps()
	height.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(albedo)
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(height)
	m.roughness = roughness
	_cache[key] = m
	return m


## Ruido de valor suave que se repite (para que las texturas no tengan costuras).
static func noise(u: float, v: float, cells: int, seed: int) -> float:
	var x := u * cells
	var y := v * cells
	var x0 := int(floor(x))
	var y0 := int(floor(y))
	var fx := x - x0
	var fy := y - y0
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := _h(posmod(x0, cells), posmod(y0, cells), seed)
	var b := _h(posmod(x0 + 1, cells), posmod(y0, cells), seed)
	var c := _h(posmod(x0, cells), posmod(y0 + 1, cells), seed)
	var d := _h(posmod(x0 + 1, cells), posmod(y0 + 1, cells), seed)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


## Ruido fractal: varias capas de noise() cada vez más finas.
static func fbm(u: float, v: float, cells: int, seed: int, octaves := 4) -> float:
	var t := 0.0
	var amp := 0.5
	for o in octaves:
		t += noise(u, v, cells << o, seed + o * 17) * amp
		amp *= 0.5
	return t / (1.0 - pow(0.5, octaves))


static func _h(x: int, y: int, seed: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed * 2147483647) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n & 0xffff) / 65535.0


# ---------------------------------------------------------------- materiales

static func bricks() -> StandardMaterial3D:
	var m := make("ladrillo", 256, func(u, v):
		var rows := 12.0
		var row := floorf(v * rows)
		var uu := fposmod(u * 5.0 + (0.5 if int(row) % 2 == 1 else 0.0), 1.0)
		var vv := fposmod(v * rows, 1.0)
		var brick := floorf(u * 5.0 + (0.5 if int(row) % 2 == 1 else 0.0)) + row * 7.0
		var edge := minf(minf(uu, 1.0 - uu) * 5.0, minf(vv, 1.0 - vv) * 2.4) # distancia al borde
		var g := fbm(u, v, 8, 3, 3)
		if edge < 0.06: # junta de mortero, hundida
			return [Color(0.66, 0.63, 0.57) * (0.85 + g * 0.3), 0.1 + g * 0.1]
		var tone := _h(int(brick), 1, 9)
		var c := Color(0.62, 0.3, 0.2).lerp(Color(0.48, 0.22, 0.16), tone).lerp(Color(0.7, 0.45, 0.32), g * 0.35)
		return [c * (0.9 + _h(int(u * 256), int(v * 256), 5) * 0.12), 0.75 + g * 0.2 + minf(edge, 0.15)], 6.0, 0.95)
	m.uv1_triplanar = true
	return m


static func stone() -> StandardMaterial3D:
	return make("piedra", 256, func(u, v):
		var g := fbm(u, v, 4, 11, 5)
		var speck := _h(int(u * 256), int(v * 256), 2)
		var c := Color(0.42, 0.41, 0.39).lerp(Color(0.6, 0.58, 0.54), g)
		if speck > 0.93:
			c = c.lightened(0.25)
		elif speck < 0.06:
			c = c.darkened(0.35)
		return [c, g + speck * 0.08], 5.0, 0.9)


static func terracotta() -> StandardMaterial3D:
	return make("barro", 128, func(u, v):
		var g := fbm(u, v, 4, 5, 4)
		var stain := smoothstep(0.62, 0.8, fbm(u, v * 0.5, 2, 9, 3)) # manchas de cal y humedad
		var c := Color(0.68, 0.33, 0.18).lerp(Color(0.78, 0.45, 0.28), g).lerp(Color(0.8, 0.75, 0.65), stain * 0.5)
		return [c, g * 0.5], 2.0, 0.85)


static func wood(key: String, base: Color) -> StandardMaterial3D:
	var m := make("madera_" + key, 256, func(u, v):
		var ring := sin((u * 9.0 + fbm(u, v, 4, 7, 3) * 2.5) * TAU) * 0.5 + 0.5 # vetas a lo largo de v
		var g := fbm(u * 0.2, v, 8, 13, 3)
		var c := base.darkened(0.2 * ring).lightened(g * 0.12)
		var knot := Vector2(fposmod(u - 0.3, 1.0) - 0.5, (fposmod(v - 0.6, 1.0) - 0.5) * 0.4).length()
		if knot < 0.018:
			c = c.darkened(0.4)
		return [c, 0.5 + ring * 0.3 - (0.3 if knot < 0.018 else 0.0)], 3.0, 0.85)
	m.uv1_triplanar = true
	return m


static func soil() -> StandardMaterial3D:
	var m := make("tierra", 256, func(u, v):
		var g := fbm(u, v, 8, 21, 5)
		var clod := smoothstep(0.55, 0.75, fbm(u, v, 16, 4, 2)) # terrones
		var c := Color(0.19, 0.12, 0.07).lerp(Color(0.34, 0.23, 0.14), g).lerp(Color(0.42, 0.3, 0.19), clod * 0.6)
		return [c, g * 0.6 + clod * 0.4], 8.0, 1.0)
	m.uv1_triplanar = true
	return m


## Baldosa de piedra con el borde biselado; una textura por baldosa (uv de 0 a 1).
static func paving() -> StandardMaterial3D:
	return make("baldosa", 256, func(u, v):
		var edge := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
		var bevel := smoothstep(0.0, 0.035, edge)
		var g := fbm(u, v, 4, 31, 5)
		var speck := _h(int(u * 256), int(v * 256), 8)
		var c := Color(0.4, 0.38, 0.34).lerp(Color(0.52, 0.5, 0.45), g)
		if speck > 0.95:
			c = c.darkened(0.25)
		var dirt := smoothstep(0.03, 0.0, edge) * 0.35 # suciedad en el borde
		return [c.darkened(dirt), bevel * (0.85 + g * 0.15)], 6.0, 0.85)


static func bark() -> StandardMaterial3D:
	var m := make("corteza", 256, func(u, v):
		var fissure := absf(sin((u * 14.0 + fbm(u, v * 0.25, 4, 3, 3) * 3.0) * PI)) # grietas verticales
		var g := fbm(u, v, 8, 6, 4)
		var c := Color(0.2, 0.15, 0.11).lerp(Color(0.38, 0.31, 0.24), fissure * 0.7 + g * 0.3)
		if g > 0.68:
			c = c.lerp(Color(0.35, 0.42, 0.2), 0.4) # liquen
		return [c, fissure * 0.8 + g * 0.2], 7.0, 1.0)
	m.uv1_scale = Vector3(2, 3, 1)
	return m


static func galvanized(tint: Color) -> StandardMaterial3D:
	var m := make("metal_%s" % tint.to_html(), 128, func(u, v):
		var g := fbm(u, v, 8, 41, 4)
		return [tint.lerp(tint.lightened(0.25), g), g * 0.2], 1.0, 0.45)
	m.metallic = 0.6
	m.uv1_triplanar = true
	return m


static func iron() -> StandardMaterial3D:
	var m := make("hierro", 64, func(u, v):
		var g := fbm(u, v, 4, 2, 3)
		return [Color(0.08, 0.08, 0.08).lerp(Color(0.2, 0.17, 0.14), g * 0.6), g * 0.3], 2.0, 0.55)
	m.metallic = 0.7
	m.uv1_triplanar = true
	return m


# ---------------------------------------------------------------- mallas

## Malla de revolución: un perfil [radio, altura] que gira alrededor del eje Y (macetas, regadera...).
static func lathe(profile: PackedVector2Array, segments := 24) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		for k in profile.size() - 1:
			var p0 := profile[k]
			var p1 := profile[k + 1]
			var v0 := float(k) / (profile.size() - 1)
			var v1 := float(k + 1) / (profile.size() - 1)
			var q := [Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x), Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x),
				Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x), Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)]
			var uv := [Vector2(float(i) / segments, v0), Vector2(float(i + 1) / segments, v0),
				Vector2(float(i + 1) / segments, v1), Vector2(float(i) / segments, v1)]
			for t in [0, 1, 2, 0, 2, 3]: # caras hacia fuera: al revés solo se veía el interior y la pieza parecía cortada
				st.set_uv(uv[t] * Vector2(3, 1))
				st.add_vertex(q[t])
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## Roca irregular: una esfera deformada con ruido, aplastada; musgo (color de vértice) en la cara de arriba.
static func rock(seed: int, radius: float, flat: float) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	var bumps := {} # los vértices de la costura de la esfera deben moverse igual
	for i in verts.size():
		var p := verts[i]
		var key := Vector3i(p * 1000.0)
		if not bumps.has(key):
			var d := p.normalized()
			bumps[key] = 1.0 + (fbm(d.x * 0.5 + 0.5, d.z * 0.5 + 0.5 + d.y * 0.3, 2, seed, 3) - 0.5) * 0.55
		var s: float = bumps[key]
		var q := p * s
		q.y = q.y * flat if q.y > 0.0 else q.y * 0.25 # casi plana por abajo (asienta en el suelo)
		verts[i] = q
		var up := clampf((p.normalized().y - 0.35) * 2.0, 0.0, 1.0) * clampf(fbm(p.x * 3.0 + 0.5, p.z * 3.0 + 0.5, 2, seed + 5, 2) * 1.6 - 0.4, 0.0, 1.0)
		colors.append(Color.WHITE.lerp(Color(0.45, 0.6, 0.25), up)) # musgo
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var tmp := ArrayMesh.new()
	tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(tmp, 0)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


# ---------------------------------------------------------------- casa (fase 3)
# Texturas neutras (casi blancas): el color lo pone albedo_color con tinted().

## Copia de un material neutro teñida de un color (barato: comparte la textura).
static func tinted(base: StandardMaterial3D, c: Color, boost := 1.25) -> StandardMaterial3D:
	var key := "%d/%s/%.2f" % [base.get_instance_id(), c.to_html(), boost]
	if _cache.has(key):
		return _cache[key]
	var m: StandardMaterial3D = base.duplicate()
	_cache[key] = m
	m.albedo_color = Color(minf(c.r * boost, 1.0), minf(c.g * boost, 1.0), minf(c.b * boost, 1.0), c.a)
	return m


static func wood_neutral() -> StandardMaterial3D:
	var m := wood("neutra", Color(0.82, 0.8, 0.78))
	m.uv1_scale = Vector3.ONE * 3.0 # vetas finas, de mueble
	return m


## Tela de tapicería: trama de hilos cruzados.
static func fabric() -> StandardMaterial3D:
	var m := make("tela", 128, func(u, v):
		var warp := sin(u * 128.0 * PI) * 0.5 + 0.5
		var weft := sin(v * 128.0 * PI) * 0.5 + 0.5
		var over := warp if int(u * 64.0 + v * 64.0) % 2 == 0 else weft
		var g := fbm(u, v, 4, 51, 3)
		return [Color.WHITE * (0.75 + over * 0.2 + g * 0.08), over], 2.5, 1.0)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 4.0
	return m


## Yeso de hormiguero: blanco con poros.
static func plaster() -> StandardMaterial3D:
	var m := make("yeso", 128, func(u, v):
		var g := fbm(u, v, 8, 61, 4)
		var pore := _h(int(u * 128), int(v * 128), 3) > 0.94
		return [Color.WHITE * (0.82 + g * 0.18) * (0.75 if pore else 1.0), g * 0.4 + (0.0 if pore else 0.5)], 3.0, 0.95)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 12.0 # piezas pequeñas: textura fina
	return m


## Arena y tierra fina de las cámaras y la zona de forrajeo: granitos de colores.
static func sand() -> StandardMaterial3D:
	var m := make("arena", 128, func(u, v):
		var grain := _h(int(u * 128), int(v * 128), 71)
		var g := fbm(u, v, 8, 72, 3)
		var c := Color(0.86, 0.8, 0.68).darkened(grain * 0.35).lerp(Color(0.6, 0.45, 0.3), 0.25 if grain > 0.9 else 0.0)
		return [c * (0.95 + g * 0.1), grain * 0.6 + g * 0.4], 4.0, 1.0)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 20.0
	return m


static func cork() -> StandardMaterial3D:
	var m := make("corcho", 128, func(u, v):
		var grain := _h(int(u * 128), int(v * 128), 81)
		var g := fbm(u, v, 16, 82, 3)
		return [Color(0.62, 0.45, 0.28).darkened(grain * 0.45).lightened(g * 0.1), 1.0 - grain * 0.7], 5.0, 1.0)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 10.0
	return m


## Cartón ondulado de las fundas y tapas.
static func cardboard() -> StandardMaterial3D:
	var m := make("carton", 128, func(u, v):
		var flute := sin(u * 24.0 * TAU) * 0.5 + 0.5
		var g := fbm(u, v, 4, 91, 3)
		return [Color(0.62, 0.45, 0.28).lightened(g * 0.12) * (0.92 + flute * 0.08), flute * 0.5], 2.0, 0.95)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 20.0
	return m


## Algodón: fibras esponjosas. Neutro para teñirlo (verdoso si tiene moho).
static func cotton() -> StandardMaterial3D:
	var m := make("algodon", 128, func(u, v):
		var g := fbm(u, v, 8, 101, 5)
		var fiber := absf(sin((u * 30.0 + g * 6.0) * PI)) # hebras
		return [Color.WHITE * (0.85 + g * 0.15), g * 0.7 + fiber * 0.3], 6.0, 1.0)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 60.0
	return m


## Quitina de hormiga: brillo duro con una capa de laca (clearcoat).
static func chitin(c: Color) -> StandardMaterial3D:
	var key := "quitina_" + c.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.3
	m.metallic_specular = 0.7
	m.clearcoat_enabled = true
	m.clearcoat = 0.6
	m.clearcoat_roughness = 0.15
	m.rim_enabled = true # contorno algo más claro: se distingue la silueta de una hormiga negra
	m.rim = 0.25
	m.rim_tint = 0.3
	_cache[key] = m
	return m


## Quitina de las híbridas: shine = brillo metálico (0-1), glow = color con el que brillan de noche
## (o null), prism = iridiscente (el color cambia con el ángulo y con el tiempo, como una pompa).
static func chitin_fx(c: Color, shine: float, glow, prism: bool) -> Material:
	var key := "quitina_fx_%s_%.2f_%s_%s" % [c.to_html(), shine, str(glow), prism]
	if _cache.has(key):
		return _cache[key]
	var m: Material
	if prism:
		var sm := ShaderMaterial.new()
		sm.shader = _prism_shader()
		sm.set_shader_parameter("base", c)
		m = sm
	else:
		var std: StandardMaterial3D = chitin(c).duplicate()
		std.metallic = shine * 0.85
		std.roughness = lerpf(0.3, 0.1, shine)
		if glow != null:
			std.emission_enabled = true
			std.emission = glow
			std.emission_energy_multiplier = 0.6
		m = std
	_cache[key] = m
	return m


static func _prism_shader() -> Shader:
	if _cache.has("shader_prisma"):
		return _cache["shader_prisma"]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform vec3 base : source_color;
vec3 hue(float h) { return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0); }
void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0); // de canto cambia más el color
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 rainbow = hue(fract(edge * 1.2 + TIME * 0.08 + (wp.x + wp.z) * 6.0));
	ALBEDO = mix(base, rainbow, 0.5 + 0.3 * edge);
	METALLIC = 0.55;
	ROUGHNESS = 0.18;
	EMISSION = rainbow * 0.2; // brilla un poco en la oscuridad
}
"""
	_cache["shader_prisma"] = sh
	return sh


# ---------------------------------------------------------------- pueblo

## Adoquines de piedra redondeados, con juntas de tierra.
static func cobbles() -> StandardMaterial3D:
	var m := make("adoquin", 256, func(u, v):
		var rows := 8.0
		var row := floorf(v * rows)
		var uu := fposmod(u * 6.0 + (0.5 if int(row) % 2 == 1 else 0.0), 1.0)
		var vv := fposmod(v * rows, 1.0)
		var stone := floorf(u * 6.0 + (0.5 if int(row) % 2 == 1 else 0.0)) + row * 13.0
		var dome := sin(uu * PI) * sin(vv * PI) # piedra abombada
		var g := fbm(u, v, 8, 111, 3)
		if dome < 0.18:
			return [Color(0.22, 0.2, 0.17) * (0.8 + g * 0.4), 0.0]
		var tone := _h(int(stone), 4, 113)
		var c := Color(0.42, 0.4, 0.37).lerp(Color(0.58, 0.55, 0.5), tone).lerp(Color(0.5, 0.45, 0.38), g * 0.4)
		return [c, 0.3 + dome * 0.7], 6.0, 0.85)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.6
	return m


## Pared encalada, neutra para teñirla (casas blancas, ocres, azules...).
static func whitewash() -> StandardMaterial3D:
	var m := make("cal", 128, func(u, v):
		var g := fbm(u, v, 4, 121, 5)
		var stain := smoothstep(0.65, 0.85, fbm(u * 0.5, v, 2, 122, 3)) * smoothstep(0.4, 1.0, v) # churretes abajo
		return [Color.WHITE * (0.92 + g * 0.08) * (1.0 - stain * 0.12), g], 3.0, 0.95)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.5
	return m


static func roof_tiles() -> StandardMaterial3D:
	var m := make("tejas", 128, func(u, v):
		var col := fposmod(u * 8.0, 1.0)
		var row := fposmod(v * 8.0 + (0.5 if int(u * 8.0) % 2 == 1 else 0.0), 1.0)
		var curve := sin(col * PI)
		var c := Color(0.58, 0.24, 0.12) * (0.6 + 0.45 * curve) * (0.85 + 0.15 * row)
		if row < 0.12:
			c = c.darkened(0.45)
		return [c, curve * (0.4 + 0.6 * row)], 5.0, 0.8)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.9
	return m
