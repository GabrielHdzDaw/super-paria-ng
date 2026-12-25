shader_type spatial;
render_mode ambient_light_disabled;

uniform sampler2D stamp : source_color, filter_nearest, repeat_disable;
varying vec3 point;
varying float cap;

void vertex() {
	point = VERTEX;
	cap = NORMAL.y;
}

void fragment() {
	vec3 gold = vec3(1.0, 0.60, 0.11);
	if (abs(cap) > 0.5) {
		vec4 paint = texture(stamp, point.xz / 16.0 + 0.5);
		ALBEDO = mix(gold, paint.rgb, paint.a);
	} else {
		float ridges = step(0.0, sin(atan(point.z, point.x) * 12.0));
		ALBEDO = gold * (0.48 + 0.45 * ridges);
	}
	EMISSION = ALBEDO * 0.55;
	ROUGHNESS = 0.34;
	SPECULAR = 0.55;
}
