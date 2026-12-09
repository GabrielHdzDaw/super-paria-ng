shader_type canvas_item;
// Cortinillas entre pantallas. Cada tipo define un orden f (0..1) en que se
// cubre cada píxel: se cubre donde f < progress. Una franja de color de
// acento marca el borde. Los bordes van en bloques de 4 px.

uniform float progress = 0.0;
uniform int kind = 0;          // 0 barrido, 1 círculo, 2 rombos, 3 persianas, 4 disolución
uniform bool leaving = false;  // fase de salida: la dirección continúa
uniform vec2 center = vec2(320.0, 180.0);
uniform vec2 size = vec2(640.0, 360.0);
uniform vec4 ink : source_color = vec4(0.1, 0.06, 0.15, 1.0);
uniform vec4 accent : source_color = vec4(0.9, 0.3, 0.6, 1.0);
uniform float band = 0.04;

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = floor(UV * size / 4.0) * 4.0 + 2.0;
	if (leaving && kind != 1) {
		p = size - p;
	}
	float f = 0.0;
	if (kind == 0) {
		f = p.y / size.y;
	} else if (kind == 1) {
		float far = 0.0;
		far = max(far, length(center));
		far = max(far, length(center - vec2(size.x, 0.0)));
		far = max(far, length(center - vec2(0.0, size.y)));
		far = max(far, length(center - size));
		f = 1.0 - length(p - center) / far;
	} else if (kind == 2) {
		float cell = 32.0;
		vec2 l = mod(p, cell) - cell * 0.5;
		float dm = (abs(l.x) + abs(l.y)) / cell;
		f = (p.x + p.y) / (size.x + size.y) * 0.55 + dm * 0.45;
	} else if (kind == 3) {
		f = mod(p.y, 24.0) / 24.0 * 0.6 + p.x / size.x * 0.4;
	} else {
		vec2 c = floor(p / 16.0);
		f = hash(c) * 0.75 + (1.0 - p.y / size.y) * 0.25;
	}
	float pr = progress * (1.0 + band);
	if (f < pr - band) {
		COLOR = ink;
	} else if (f < pr) {
		COLOR = accent;
	} else {
		COLOR = vec4(0.0);
	}
}
