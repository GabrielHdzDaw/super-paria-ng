shader_type canvas_item;
// Postproceso final: bloom (resplandor de lo brillante) y filtro CRT.
// Cada efecto tiene su intensidad de 0 a 1, regulable en Opciones.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float bloom = 0.5;      // 0..1
uniform float crt = 0.0;        // 0..1
uniform float threshold = 0.78;

vec3 bright(vec2 uv) {
	vec3 c = texture(screen_tex, uv).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	return c * smoothstep(threshold, 1.0, l);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	float edge = dot(d, d) * 4.0;
	vec3 col;
	if (crt > 0.0) {
		vec2 px = SCREEN_PIXEL_SIZE * 1.0 * crt * edge;
		col.r = texture(screen_tex, uv + px).r;
		col.g = texture(screen_tex, uv).g;
		col.b = texture(screen_tex, uv - px).b;
	} else {
		col = texture(screen_tex, uv).rgb;
	}
	if (bloom > 0.0) {
		// dos anillos de muestras alrededor; radio en píxeles de la pantalla real
		vec2 unit = SCREEN_PIXEL_SIZE * max(1.0, 1.0 / (SCREEN_PIXEL_SIZE.y * 360.0));
		vec3 acc = vec3(0.0);
		float wsum = 0.0;
		for (int ring = 1; ring <= 3; ring++) {
			float r = 1.5 + float(ring) * 2.2;
			float w = 1.0 / float(ring);
			for (int i = 0; i < 10; i++) {
				float a = float(i) * 0.6283 + float(ring) * 0.31;
				acc += bright(uv + vec2(cos(a), sin(a)) * r * unit) * w;
				wsum += w;
			}
		}
		// sobre todo halo alrededor de lo brillante; lo brillante en sí apenas se quema
		vec3 halo = max(acc / wsum - bright(uv) * 0.75, vec3(0.0));
		col += (halo * 0.75 + acc / wsum * 0.08) * bloom;
	}
	if (crt > 0.0) {
		float line = mod(floor(FRAGCOORD.y), 2.0) < 1.0 ? 1.0 : 1.0 - 0.10 * crt;
		col *= line;
		col *= 1.0 - 0.12 * crt * edge * edge;
	}
	COLOR = vec4(col, 1.0);
}
