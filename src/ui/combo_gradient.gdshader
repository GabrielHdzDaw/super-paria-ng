shader_type canvas_item;
// Relleno de las letras de combo: degradado vertical en bandas de píxel,
// con brillo diagonal que cruza (shine) y tono que gira (iridiscente).

uniform vec4 top : source_color = vec4(1.0);
uniform vec4 bottom : source_color = vec4(1.0);
uniform float height = 16.0;     // alto del glifo en píxeles
uniform float bands = 4.0;       // escalones del degradado (estilo pixel)
uniform float shine = 0.0;       // 1 = franja de brillo que cruza
uniform float iridescent = 0.0;  // 1 = el tono gira con el tiempo
uniform float offset_x = 0.0;    // posición de la letra en la palabra

varying vec2 local;

void vertex() {
	local = VERTEX;
}

vec3 hue(float h) {
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	float t = clamp(local.y / height, 0.0, 1.0);
	t = floor(t * bands) / max(bands - 1.0, 1.0);
	vec3 col = mix(top.rgb, bottom.rgb, clamp(t, 0.0, 1.0));
	if (iridescent > 0.0) {
		vec3 h = hue(fract(TIME * 0.6 + (local.x + offset_x) / 120.0 + t * 0.3));
		col = mix(col, h * 0.6 + 0.4, iridescent * 0.7);
	}
	if (shine > 0.0) {
		float x = local.x + offset_x + local.y * 0.6;
		float p = mod(TIME * 160.0, 420.0) - 60.0;
		if (abs(x - p) < 5.0) {
			col = mix(col, vec3(1.0), 0.85);
		}
	}
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(col, tex.a * COLOR.a);
}
