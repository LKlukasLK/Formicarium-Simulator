extends RefCounted
## Cielo del jardín: degradado de atmósfera, atardeceres, sol con halo, nubes que se mueven con el
## viento, estrellas y luna de noche. Las nubes y su color siguen al tiempo que hace.

const SHADER := """
shader_type sky;

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0); // hacia el sol (puede estar bajo el horizonte)
uniform float cover : hint_range(0.0, 1.0) = 0.3; // cuánto cielo tapan las nubes
uniform float storm : hint_range(0.0, 1.0) = 0.0; // nubes de lluvia, grises y bajas
uniform float drift = 0.0; // avance de las nubes (lo suma el juego con el viento)
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	float horizon = pow(1.0 - h, 4.0);
	float mu = dot(d, sun_dir);
	float sun_up = smoothstep(-0.12, 0.05, sun_dir.y);
	float sunset = clamp(1.0 - abs(sun_dir.y) * 3.5, 0.0, 1.0) * sun_up;
	float day = smoothstep(-0.18, 0.2, sun_dir.y); // el cielo se aclara antes de que salga el sol

	// atmósfera: azul intenso arriba, pálido en el horizonte; de noche, azul muy oscuro
	vec3 col = mix(mix(vec3(0.004, 0.008, 0.025), vec3(0.03, 0.05, 0.1), horizon),
		mix(vec3(0.12, 0.33, 0.75), vec3(0.62, 0.78, 0.95), horizon), day);
	// atardecer: naranja junto al sol y rosado en el resto del horizonte
	vec3 dusk = mix(vec3(0.95, 0.5, 0.45), vec3(1.0, 0.45, 0.12), pow(max(mu, 0.0), 3.0));
	col = mix(col, dusk, sunset * horizon * (0.45 + 0.55 * pow(max(mu, 0.0), 2.0)));
	// días cubiertos: el cielo se vuelve gris
	vec3 grey = mix(vec3(0.02, 0.025, 0.035), mix(vec3(0.62, 0.66, 0.7), vec3(0.4, 0.42, 0.46), storm), day);
	col = mix(col, grey, clamp(cover * cover * 0.7 + storm * 0.3, 0.0, 1.0));
	// halo y disco del sol
	float clear = 1.0 - storm * 0.8;
	col += vec3(1.0, 0.8, 0.55) * pow(max(mu, 0.0), 48.0) * 0.5 * sun_up * clear;
	col += vec3(1.0, 0.95, 0.85) * smoothstep(0.99988, 0.99994, mu) * 18.0 * sun_up * clear;

	float night = 1.0 - smoothstep(-0.2, 0.02, sun_dir.y); // estrellas solo cuando el sol ya se ha puesto
	if (d.y > 0.0 && night > 0.01) {
		// estrellas que titilan un poco
		vec3 cell = floor(d * 420.0);
		float s = hash(cell);
		float twinkle = 0.6 + 0.4 * sin(TIME * 3.0 + s * 60.0);
		col += vec3(0.9, 0.93, 1.0) * step(0.9975, s) * twinkle * night * smoothstep(0.0, 0.25, d.y) * (1.0 - cover);
		// luna, al otro lado del sol, con su halo
		float m = dot(d, -sun_dir);
		col += vec3(0.95, 0.93, 0.85) * smoothstep(0.99975, 0.99985, m) * 1.6 * night;
		col += vec3(0.35, 0.4, 0.55) * pow(max(m, 0.0), 300.0) * 0.4 * night;
	}

	// nubes: ruido proyectado en un techo plano que avanza con el viento
	if (d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.12) * 0.22;
		vec2 w = vec2(1.0, 0.35) * drift;
		float n = texture(noise, uv + w).r * 0.55 + texture(noise, uv * 2.3 + w * 1.6 + 0.37).r * 0.3
			+ texture(noise, uv * 5.7 + w * 2.4 - 0.21).r * 0.15;
		float dens = smoothstep(0.92 - cover * 0.75, 1.15 - cover * 0.7, n);
		dens *= smoothstep(0.0, 0.1, d.y); // se pierden en la bruma del horizonte
		float thick = smoothstep(0.55, 1.0, n + cover * 0.25);
		vec3 lit = mix(vec3(1.0, 0.98, 0.95), vec3(1.0, 0.6, 0.35), sunset * 0.8);
		vec3 shade = mix(vec3(0.6, 0.64, 0.72), vec3(0.32, 0.34, 0.38), storm);
		shade = mix(shade, vec3(0.55, 0.35, 0.4), sunset * 0.5);
		vec3 cc = mix(lit, shade, clamp(thick * 0.85 + storm * 0.5, 0.0, 1.0));
		cc += vec3(1.0, 0.85, 0.6) * pow(max(mu, 0.0), 10.0) * (1.0 - thick) * 0.6 * sun_up; // borde plateado
		cc *= mix(0.04, 1.0, day);
		col = mix(col, cc, dens * (0.75 + 0.25 * cover));
	}
	// por debajo del horizonte, una bruma lisa (casi nunca se ve: están los setos y el muro)
	if (d.y < 0.0) {
		col = mix(col, mix(vec3(0.02, 0.03, 0.05), vec3(0.55, 0.62, 0.68), day) * (1.0 - storm * 0.4), smoothstep(0.0, -0.08, d.y));
	}
	COLOR = col;
}
"""

const COVER := {"soleado": 0.4, "calor": 0.12, "nublado": 0.88, "lluvia": 0.97, "viento": 0.5}

var material := ShaderMaterial.new()
var _cover := -1.0
var _storm := 0.0
var _drift := 0.0


func make() -> Sky:
	var shader := Shader.new()
	shader.code = SHADER
	material.shader = shader
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.generate_mipmaps = true
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.008
	fn.fractal_octaves = 5
	fn.seed = 11
	tex.noise = fn
	material.set_shader_parameter("noise", tex)
	var sky := Sky.new()
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_64 # el cielo solo da reflejos suaves; la luz ambiente es un color
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	return sky


## Cada fotograma: posición del sol, luz del día y nubes según el tiempo (cambian poco a poco).
func update(sun_dir: Vector3, weather: String, wind: float, delta: float) -> void:
	var target: float = COVER.get(weather, 0.3)
	var k := 1.0 if _cover < 0.0 else clampf(delta * 0.3, 0.0, 1.0)
	_cover = lerpf(maxf(_cover, 0.0), target, k)
	_storm = lerpf(_storm, 1.0 if weather == "lluvia" else 0.0, k)
	_drift += delta * 0.004 * wind
	material.set_shader_parameter("sun_dir", sun_dir)
	material.set_shader_parameter("cover", _cover)
	material.set_shader_parameter("storm", _storm)
	material.set_shader_parameter("drift", _drift)
