shader_type canvas_item;
// Fondo psicodélico en capas, heredero de los fondos de batalla pero propio:
// patrón -> distorsión por filas -> ciclo de paleta, cuantizado a 4 colores.
// Dos capas se suman antes de cuantizar, así nunca sale de la paleta.

uniform vec4 c0 : source_color;
uniform vec4 c1 : source_color;
uniform vec4 c2 : source_color;
uniform vec4 c3 : source_color;
// 0 rombos, 1 anillos, 2 rayas, 3 tablero, 4 ondas, 5 espiral, 6 plasma,
// 7 túnel, 8 rayos, 9 cuadrados concéntricos, 10 zigzag, 11 lunares,
// 12 panal, 13 remolino, 14 cuadrícula ondulada
uniform int pattern_a = 0;
uniform int pattern_b = 1;
uniform float scale_a = 32.0;
uniform float scale_b = 48.0;
uniform float speed = 1.0;
uniform float amplitude = 6.0;   // píxeles de distorsión por fila
uniform float frequency = 0.08;
// 0 horizontal, 1 entrelazada, 2 vertical, 3 bamboleo (dos ejes),
// 4 remolino desde el centro, 5 entrelazada vertical
uniform int distortion = 0;
uniform float layer_mix = 0.5;
uniform float wave = 0.0;        // 0..1 onda de transición (entrada a combate)
uniform vec2 resolution = vec2(640.0, 360.0);
uniform vec2 parallax = vec2(0.0);   // desplazamiento en píxeles (ratón)
// tiempo que lleva el script (no TIME): así se puede frenar o parar el fondo
// y no crece sin límite (en móvil los números grandes pierden precisión)
uniform float t_now = 0.0;
uniform float amp_scale = 1.0;       // 1 normal, menos = fondo más tranquilo
uniform float dim = 0.3;             // atenuado hacia la tinta del fondo
uniform vec4 dim_color : source_color = vec4(0.078, 0.043, 0.122, 1.0);

float pattern(int kind, highp vec2 p, float s, float t) {
	vec2 cell = mod(p, s) - s * 0.5;
	if (kind == 0) return (abs(cell.x) + abs(cell.y)) / s;
	if (kind == 1) return length(p - resolution * 0.5) / s;
	if (kind == 2) return (p.x + p.y) / s;
	// tablero: 0 o 0,5 -> dos bandas separadas (solo, antes salía liso)
	if (kind == 3) return mod(floor(p.x / s) + floor(p.y / s), 2.0) * 0.5;
	if (kind == 4) return (sin(p.x / s * 6.2831) + sin(p.y / s * 6.2831)) * 0.5;
	highp vec2 c = p - resolution * 0.5;
	highp float r = length(c);
	// atan(0, 0) no está definido y algunas GPU de móvil devuelven basura
	highp float a = r < 0.5 ? 0.0 : atan(c.y, c.x) / 6.2831;
	if (kind == 5) return r / s + a * 3.0;
	if (kind == 6) return (sin(p.x / s * 3.0 + t) + sin(p.y / s * 2.3 - t * 0.7) + sin((p.x + p.y) / s * 1.7 + t * 0.5) + sin(r / s * 2.5)) * 0.6;
	if (kind == 7) return s * 4.0 / max(r, 1.0) + a * 2.0;
	if (kind == 8) return a * floor(s / 2.0);
	if (kind == 9) return max(abs(c.x), abs(c.y)) / s;
	if (kind == 10) return (p.y + abs(mod(p.x, s * 2.0) - s)) / s;
	if (kind == 11) return length(cell) / s * 2.0 + floor(p.x / s) * 0.5;
	if (kind == 12) {
		vec2 q = vec2(p.x + mod(floor(p.y / s), 2.0) * s * 0.5, p.y);
		vec2 hc = mod(q, s) - s * 0.5;
		return max(abs(hc.x) * 0.866 + abs(hc.y) * 0.5, abs(hc.y)) / s * 2.0;
	}
	if (kind == 13) return r / s + sin(a * 6.2831 * 3.0 + r / s) * 0.5;
	return (sin(p.x / s * 6.2831 + sin(p.y / s * 3.0) * 2.0) + sin(p.y / s * 6.2831)) * 0.5;
}

vec2 distort(highp vec2 px, float t) {
	highp float line = px.y;
	float amp = amplitude * amp_scale;
	float shift = floor((amp + wave * 40.0 * max(amp_scale, 0.25)) * sin(line * (frequency + wave * 0.2) + t * 2.0));
	if (distortion == 1) {
		shift *= mod(line, 2.0) < 1.0 ? 1.0 : -1.0;
		return px + vec2(shift, 0.0);
	}
	if (distortion == 2) {
		return px + vec2(0.0, shift);
	}
	if (distortion == 3) {
		float s2 = floor((amp + wave * 40.0) * cos(px.x * frequency * 0.8 - t * 1.6));
		return px + vec2(shift, s2);
	}
	if (distortion == 4) {
		vec2 c = px - resolution * 0.5;
		float ang = (amp * 0.012 + wave * 0.6) * sin(length(c) * frequency * 0.5 - t);
		return resolution * 0.5 + floor(mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * c);
	}
	if (distortion == 5) {
		float s3 = floor((amp + wave * 40.0) * sin(px.x * (frequency + wave * 0.2) + t * 2.0));
		s3 *= mod(px.x, 2.0) < 1.0 ? 1.0 : -1.0;
		return px + vec2(0.0, s3);
	}
	return px + vec2(shift, 0.0);
}

void fragment() {
	highp vec2 px = floor(UV * resolution - parallax);
	highp float t = t_now;
	vec2 pa = distort(px, t);
	vec2 pb = distort(px.yx, -t * 0.7).yx;
	highp float va = pattern(pattern_a, pa, scale_a, t) * 4.0 - t * 3.0;
	highp float vb = pattern(pattern_b, pb, scale_b, t) * 4.0 + t * 2.0;
	// las capas se suman antes de cuantizar: interferencias psicodélicas
	// sin ruido y sin salir de los 4 colores
	float band = floor(mod(va + vb * layer_mix, 4.0));
	vec4 col = band < 1.0 ? c0 : band < 2.0 ? c1 : band < 3.0 ? c2 : c3;
	// destello blanco en la cresta de la transición
	if (wave > 0.8 && mod(px.y + floor(t * 60.0), 4.0) < 1.0) col = mix(col, vec4(1.0, 0.95, 0.85, 1.0), (wave - 0.8) * 5.0);
	COLOR = vec4(mix(col.rgb, dim_color.rgb, dim), 1.0);
}
