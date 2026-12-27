shader_type canvas_item;
// Versión para móvil de crt.gdshader: el mismo bloom y el mismo CRT, pero el
// halo sale de los mipmaps de la pantalla (la GPU ya los desenfoca al
// copiarla) en vez de 30 lecturas sueltas a resolución nativa. Son 5 lecturas
// por píxel, la mayoría en texturas de 1/16 o 1/64 del tamaño: mucho menos
// ancho de banda, que es lo que limita a las GPU de móvil.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float bloom = 0.5;      // 0..1
uniform float crt = 0.0;        // 0..1
uniform float threshold = 0.78;

// el desenfoque diluye lo brillante (en el borde de una carta clara queda
// a medias): el umbral es más bajo y suave para que el halo tenga más o menos
// la misma fuerza que en PC
vec3 bright(vec3 c) {
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	return c * smoothstep(threshold - 0.36, threshold + 0.12, l) * 1.25;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	float edge = dot(d, d) * 4.0;
	vec3 col;
	if (crt > 0.0) {
		vec2 px = SCREEN_PIXEL_SIZE * 1.0 * crt * edge;
		col.r = textureLod(screen_tex, uv + px, 0.0).r;
		col.g = textureLod(screen_tex, uv, 0.0).g;
		col.b = textureLod(screen_tex, uv - px, 0.0).b;
	} else {
		col = textureLod(screen_tex, uv, 0.0).rgb;
	}
	if (bloom > 0.0) {
		// píxeles de pantalla por píxel del juego (3 en un móvil 1080p): el
		// radio del halo es el mismo en píxeles del juego que en PC (4-8 px)
		float unit = max(1.0, 1.0 / (SCREEN_PIXEL_SIZE.y * 360.0));
		float base = log2(unit);
		vec2 o = SCREEN_PIXEL_SIZE * unit * 3.0;
		vec3 near = textureLod(screen_tex, uv, base + 1.5).rgb;
		vec3 far = (textureLod(screen_tex, uv + vec2(o.x, o.y), base + 2.5).rgb
			+ textureLod(screen_tex, uv + vec2(-o.x, o.y), base + 2.5).rgb
			+ textureLod(screen_tex, uv + vec2(o.x, -o.y), base + 2.5).rgb
			+ textureLod(screen_tex, uv - o, base + 2.5).rgb) * 0.25;
		vec3 acc = bright(near) * 0.55 + bright(far) * 0.45;
		vec3 here = bright(col) / 1.25;
		vec3 halo = max(acc - here * 0.75, vec3(0.0));
		col += (halo * 0.75 + acc * 0.08) * bloom;
	}
	if (crt > 0.0) {
		float line = mod(floor(FRAGCOORD.y), 2.0) < 1.0 ? 1.0 : 1.0 - 0.10 * crt;
		col *= line;
		col *= 1.0 - 0.12 * crt * edge * edge;
	}
	COLOR = vec4(col, 1.0);
}
