shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, ambient_light_disabled;

// Cada carta ocupa una celda del mismo atlas. La cara visible la dibuja
// CardView, incluidas las marcas permitidas en el dorso y las ediciones.
uniform sampler2D faces : source_color, filter_nearest, repeat_disable;
uniform vec4 cell;
uniform vec2 card_size;
uniform vec4 tint : source_color = vec4(1.0);
uniform float lift = 0.0;
uniform bool panel = false;
uniform bool octagon = false;
uniform vec3 enamel : source_color;
varying vec3 paper;
varying float side;

void vertex() {
	paper = VERTEX;
	side = NORMAL.z;
	// El canto inferior sobresale detrás de la cara, incluso en vista cenital.
	VERTEX.y -= (1.0 - abs(VERTEX.z + 1.5) / 3.0) * 1.6;
}

void fragment() {
	vec2 p = vec2(paper.x, -paper.y);
	if (side < -0.5) { p.x = -p.x; }
	vec2 inset = card_size * 0.5 - abs(p);
	if (inset.x + inset.y < (octagon ? 10.0 : (panel ? 7.0 : 1.7))) { discard; }
	vec2 uv = clamp(p / card_size + 0.5, 0.5 / card_size, 1.0 - 0.5 / card_size);
	vec4 paint = texture(faces, cell.xy + uv * cell.zw);
	float edge = min(inset.x, inset.y);
	vec3 color = paint.rgb;
	if (abs(side) < 0.5) {
		// Capas de cartón prensado.
		color = mix(vec3(0.27, 0.14, 0.22), vec3(0.86, 0.63, 0.40), step(0.0, sin(paper.z * 5.0)));
	} else {
		if (panel) {
			float border = min(edge, (inset.x + inset.y - 7.0) * 0.707);
			vec3 base = vec3(0.06, 0.035, 0.115) + enamel * (0.18 - uv.y * 0.13);
			if (uv.y > 0.69) { base *= 0.53; }
			if (border < 4.0) { base = enamel * (border < 2.0 ? 0.95 : 0.38); }
			if (border < 1.0) { base = vec3(0.08, 0.04, 0.1); }
			color = paint.rgb + base * (1.0 - paint.a);
		} else if (paint.a < 0.06) { discard; }
		float bevel = 1.0 - smoothstep(0.0, 2.2, edge);
		vec2 rim = sign(vec2(p.x, -p.y)) * (1.0 - smoothstep(vec2(0.0), vec2(2.2), inset));
		NORMAL = normalize(NORMAL + vec3(rim * 0.55, 0.0));
		color += vec3(0.16, 0.11, 0.05) * bevel * (0.25 + lift);
		float gleam = 1.0 - smoothstep(0.015, 0.16, abs(uv.x + uv.y * 0.45 - 0.71 - NORMAL.x * 2.0));
		color += vec3(0.18, 0.16, 0.12) * gleam * lift;
	}
	ALBEDO = color * tint.rgb;
	EMISSION = ALBEDO * 0.48;
	ROUGHNESS = 0.62 - lift * 0.21;
	SPECULAR = 0.06 + lift * 0.08;
	// Tramado en las salidas de mesa. Mantiene el búfer de profundidad opaco.
	if (tint.a < fract(dot(floor(FRAGCOORD.xy), vec2(0.75488, 0.56984)))) { discard; }
}
