shader_type canvas_item;
// Fondos neblinosos y degradados para el menú: capas de niebla que se mueven
// despacio sobre un degradado de 4 colores, con un tramado suave para que
// encaje con el pixel art.
//   style 0: niebla en capas (bancos que cruzan de lado)
//   style 1: aurora (cortinas de luz onduladas)
//   style 2: manchas de color que se funden (lámpara de lava)
//   style 3: nebulosa con estrellas
//   style 4: rayos de luz entre la bruma (desde arriba)
//   style 5: degradado radial que respira, con motas flotando

uniform vec4 c0 : source_color = vec4(0.05, 0.04, 0.1, 1.0);
uniform vec4 c1 : source_color = vec4(0.2, 0.1, 0.3, 1.0);
uniform vec4 c2 : source_color = vec4(0.5, 0.3, 0.6, 1.0);
uniform vec4 c3 : source_color = vec4(0.9, 0.8, 1.0, 1.0);
uniform int style = 0;
uniform float time = 0.0;
uniform float seed = 0.0;
uniform vec2 resolution = vec2(640.0, 360.0);
uniform float pixel = 2.0;     // tamaño del "píxel" del tramado
uniform float alpha = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 13.7) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

vec3 ramp(float t) {
	t = clamp(t, 0.0, 1.0);
	if (t < 0.333) return mix(c0.rgb, c1.rgb, t / 0.333);
	if (t < 0.666) return mix(c1.rgb, c2.rgb, (t - 0.333) / 0.333);
	return mix(c2.rgb, c3.rgb, (t - 0.666) / 0.334);
}

// tramado ordenado 4x4: da textura pixelada a los degradados
float bayer(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return float(m[q.y * 4 + q.x]) / 16.0 - 0.5;
}

void fragment() {
	vec2 px = floor(UV * resolution / pixel);
	vec2 uv = px * pixel / resolution;
	vec2 p = vec2(uv.x * resolution.x / resolution.y, uv.y);
	float t = time;
	float v = 0.0;
	float glow = 0.0;
	if (style == 0) {
		// niebla en capas
		float base = 1.0 - uv.y * 0.85;
		float l1 = fbm(p * 2.0 + vec2(t * 0.05, 0.0));
		float l2 = fbm(p * 3.5 + vec2(-t * 0.08, t * 0.01) + 5.0);
		float l3 = fbm(p * 1.2 + vec2(t * 0.02, -t * 0.01) + 11.0);
		v = base * 0.45 + l1 * 0.35 + l2 * 0.2 * smoothstep(0.2, 1.0, uv.y) + l3 * 0.15;
	} else if (style == 1) {
		// aurora
		float a = 0.0;
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float y = 0.3 + 0.12 * fi + 0.08 * sin(p.x * (1.5 + fi) + t * (0.3 + 0.1 * fi) + fi * 2.0) + 0.05 * fbm(vec2(p.x * 2.0 + t * 0.1, fi));
			float band = exp(-pow((uv.y - y) * (9.0 + fi * 3.0), 2.0));
			a += band * (0.6 - fi * 0.12) * (0.6 + 0.4 * fbm(vec2(p.x * 6.0 - t * 0.3, fi * 3.0)));
		}
		v = 0.15 + uv.y * 0.15 + a * 0.75;
		glow = a * 0.25;
	} else if (style == 2) {
		// manchas de color que se funden
		float m = 0.0;
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			vec2 c = vec2(0.5 + 0.55 * sin(t * (0.11 + fi * 0.03) + fi * 1.7 + seed), 0.5 + 0.38 * cos(t * (0.09 + fi * 0.025) + fi * 2.3)) * vec2(resolution.x / resolution.y, 1.0);
			m += 0.06 / (0.02 + dot(p - c, p - c));
		}
		v = clamp(m * 0.11, 0.0, 1.0) * 0.85 + fbm(p * 2.0 + t * 0.03) * 0.15;
	} else if (style == 3) {
		// nebulosa con estrellas
		vec2 q = vec2(fbm(p * 1.5 + t * 0.02), fbm(p * 1.5 - t * 0.015 + 3.0));
		float n = fbm(p * 2.0 + q * 1.8);
		v = n * n * 1.3;
		float s = hash(floor(px / 1.0));
		float tw = 0.5 + 0.5 * sin(t * 2.0 + s * 40.0);
		glow = step(0.997, s) * tw * 0.9;
	} else if (style == 4) {
		// rayos de luz entre la bruma
		float rays = 0.0;
		for (int i = 0; i < 4; i++) {
			float fi = float(i);
			float x = 0.15 + fi * 0.25 + 0.04 * sin(t * 0.2 + fi);
			float d = abs((uv.x - x) - (uv.y) * 0.35);
			rays += smoothstep(0.07, 0.0, d) * (0.5 + 0.5 * sin(t * 0.5 + fi * 2.0));
		}
		float fog = fbm(p * 2.5 + vec2(t * 0.04, 0.0));
		v = (1.0 - uv.y) * 0.35 + fog * 0.35 + rays * 0.35 * (1.0 - uv.y * 0.6);
		glow = rays * 0.08;
	} else {
		// degradado radial que respira, con motas
		vec2 c = vec2(0.5 * resolution.x / resolution.y, 0.45);
		float r = length(p - c);
		v = 1.0 - r * (1.1 + 0.1 * sin(t * 0.6));
		v += fbm(p * 3.0 + t * 0.05) * 0.2;
		float mote = hash(floor(px + vec2(0.0, floor(t * 6.0))));
		glow = step(0.997, mote) * 0.5;
	}
	v += bayer(px) * 0.06;
	vec3 col = ramp(v) + c3.rgb * glow;
	COLOR = vec4(col, alpha);
}
