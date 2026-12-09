shader_type canvas_item;
// Fondo psicodélico PLACEHOLDER (paso 4 lo sustituye por uno definitivo).
// Idea heredada de los fondos de batalla: patrón -> distorsión por filas ->
// ciclo de paleta. Cuantizado a la paleta del juego.

uniform vec4 c0 : source_color = vec4(0.078, 0.043, 0.122, 1.0); // ink
uniform vec4 c1 : source_color = vec4(0.149, 0.071, 0.212, 1.0); // night
uniform vec4 c2 : source_color = vec4(0.263, 0.094, 0.353, 1.0); // plum
uniform vec4 c3 : source_color = vec4(0.431, 0.184, 0.541, 1.0); // violet
uniform float speed = 1.0;
uniform float amplitude = 6.0;   // píxeles de distorsión horizontal
uniform float frequency = 0.08;  // ondas por fila
uniform vec2 resolution = vec2(640.0, 360.0);

void fragment() {
	vec2 px = floor(UV * resolution);
	float t = TIME * speed;
	// distorsión por filas (cada línea se desplaza en x)
	float row_shift = floor(amplitude * sin(px.y * frequency + t * 2.0));
	vec2 p = px + vec2(row_shift, 0.0);
	// patrón: rombos concéntricos
	vec2 cell = mod(p, 32.0) - 16.0;
	float d = abs(cell.x) + abs(cell.y);
	float band = floor(mod(d / 4.0 - t * 3.0, 4.0)); // ciclo de paleta
	vec4 col = band < 1.0 ? c0 : band < 2.0 ? c1 : band < 3.0 ? c2 : c3;
	COLOR = col;
}
