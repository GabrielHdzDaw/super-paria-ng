shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform vec2 card_size;
uniform float lift = 0.0;
uniform float opacity = 1.0;

void fragment() {
	vec2 d = abs((UV - 0.5) * (card_size + 20.0)) - card_size * 0.5 + 2.0;
	float dist = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - 2.0;
	ALBEDO = vec3(0.012, 0.005, 0.035);
	ALPHA = (1.0 - smoothstep(-1.0, 2.0 + lift * 6.0, dist)) * opacity * (0.72 - lift * 0.28);
}
