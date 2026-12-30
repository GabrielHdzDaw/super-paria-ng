shader_type spatial;
render_mode ambient_light_disabled, diffuse_lambert;

uniform vec2 extent;
uniform vec3 enamel : source_color = vec3(0.13, 0.63, 0.71);
// Altura de la cara de arriba: media altura del bloque.
uniform float top = 3.0;
varying vec3 local;

void vertex() {
	local = VERTEX;
	VERTEX.y -= (top - VERTEX.z) * 0.82;
}

void fragment() {
	vec2 p = extent - abs(local.xy);
	float dist = min(p.x, p.y);
	if (p.x + p.y < 3.0) { discard; }
	vec3 ink = vec3(0.043, 0.022, 0.093);
	vec3 brass = vec3(0.90, 0.55, 0.19);
	vec3 color = ink;
	float gloss = 0.0;
	if (local.z < top - 0.01) {
		float drop = (top - local.z) * 3.0 / top;
		color = drop < 4.0 ? vec3(0.27, 0.095, 0.14) : ink;
		if (drop > 1.7 && drop < 3.0) { color = brass * 0.65; }
	} else if (dist < 8.0) {
		// Perfil lacado con dos filetes de latón y remaches en las esquinas.
		vec2 axis = p.x < p.y ? vec2(sign(local.x), 0.0) : vec2(0.0, sign(local.y));
		float slope = dist < 3.0 ? 0.85 : (dist > 5.0 ? -0.85 : 0.0);
		NORMAL = normalize(vec3(axis * slope, 1.0));
		color = vec3(0.22, 0.12, 0.35);
		if (dist < 1.0 || dist > 7.0) { color = ink; }
		if ((dist >= 1.0 && dist < 3.0) || (dist >= 6.0 && dist < 7.0)) {
			color = brass;
			gloss = 0.8;
		}
		if (p.x + p.y < 16.0) {
			float jewel = dot(abs(p - 5.0), vec2(1.0));
			color = jewel < 3.0 ? enamel : (jewel < 4.0 ? ink : brass);
			gloss = 0.9;
		}
	} else {
		float grain = mod(floor(local.x) + floor(local.y), 4.0);
		color = mix(ink, vec3(0.14, 0.075, 0.21), 0.64 + 0.08 * grain);
	}
	ALBEDO = color;
	EMISSION = color * 0.45;
	SPECULAR = 0.38 * gloss;
	ROUGHNESS = 0.86 - 0.50 * gloss;
}
