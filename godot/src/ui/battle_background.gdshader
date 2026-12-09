shader_type canvas_item;
// Fondo psicodélico en capas, heredero de los fondos de batalla pero propio:
// patrón -> distorsión por filas -> ciclo de paleta, cuantizado a 4 colores.
// Dos capas se suman antes de cuantizar, así nunca sale de la paleta.

uniform vec4 c0 : source_color;
uniform vec4 c1 : source_color;
uniform vec4 c2 : source_color;
uniform vec4 c3 : source_color;
uniform int pattern_a = 0;   // 0 rombos, 1 anillos, 2 rayas, 3 tablero, 4 ondas
uniform int pattern_b = 1;
uniform float scale_a = 32.0;
uniform float scale_b = 48.0;
uniform float speed = 1.0;
uniform float amplitude = 6.0;   // píxeles de distorsión por fila
uniform float frequency = 0.08;
uniform int distortion = 0;      // 0 horizontal, 1 entrelazada, 2 vertical
uniform float layer_mix = 0.5;
uniform float wave = 0.0;        // 0..1 onda de transición (entrada a combate)
uniform vec2 resolution = vec2(640.0, 360.0);
uniform vec2 parallax = vec2(0.0);   // desplazamiento en píxeles (ratón)

float pattern(int kind, vec2 p, float s, float t) {
	vec2 cell = mod(p, s) - s * 0.5;
	if (kind == 0) return (abs(cell.x) + abs(cell.y)) / s;
	if (kind == 1) return length(p - resolution * 0.5) / s;
	if (kind == 2) return (p.x + p.y) / s;
	if (kind == 3) return floor(p.x / s) + floor(p.y / s);
	return (sin(p.x / s * 6.2831) + sin(p.y / s * 6.2831)) * 0.5;
}

vec2 distort(vec2 px, float t) {
	float line = px.y;
	float shift = floor((amplitude + wave * 40.0) * sin(line * (frequency + wave * 0.2) + t * 2.0));
	if (distortion == 1) {
		shift *= mod(line, 2.0) < 1.0 ? 1.0 : -1.0;
		return px + vec2(shift, 0.0);
	}
	if (distortion == 2) {
		return px + vec2(0.0, shift);
	}
	return px + vec2(shift, 0.0);
}

void fragment() {
	vec2 px = floor(UV * resolution - parallax);
	float t = TIME * speed;
	vec2 pa = distort(px, t);
	vec2 pb = distort(px.yx, -t * 0.7).yx;
	float va = pattern(pattern_a, pa, scale_a, t) * 4.0 - t * 3.0;
	float vb = pattern(pattern_b, pb, scale_b, t) * 4.0 + t * 2.0;
	// las capas se suman antes de cuantizar: interferencias psicodélicas
	// sin ruido y sin salir de los 4 colores
	float band = floor(mod(va + vb * layer_mix, 4.0));
	vec4 col = band < 1.0 ? c0 : band < 2.0 ? c1 : band < 3.0 ? c2 : c3;
	// destello blanco en la cresta de la transición
	if (wave > 0.8 && mod(px.y + floor(t * 60.0), 4.0) < 1.0) col = mix(col, vec4(1.0, 0.95, 0.85, 1.0), (wave - 0.8) * 5.0);
	COLOR = col;
}
