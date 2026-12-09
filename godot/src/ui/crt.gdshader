shader_type canvas_item;
// Filtro CRT opcional: líneas de barrido suaves, viñeta y un pelín de
// separación de color en los bordes. Se dibuja encima de todo.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float scanline = 0.10;
uniform float vignette = 0.35;
uniform float aberration = 1.0; // píxeles en el borde

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	float edge = dot(d, d) * 4.0;
	vec2 px = SCREEN_PIXEL_SIZE * aberration * edge;
	vec3 col;
	col.r = texture(screen_tex, uv + px).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - px).b;
	float line = mod(floor(FRAGCOORD.y), 2.0) < 1.0 ? 1.0 : 1.0 - scanline;
	col *= line;
	col *= 1.0 - vignette * edge * edge;
	COLOR = vec4(col, 1.0);
}
