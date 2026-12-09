shader_type canvas_item;
// Tilt 3D con brillo, igual que CardTilt de la versión Angular:
//   transform: perspective(600px) rotateX(tiltX) rotateY(tiltY) scale(1.05)
//   glare: radial-gradient(circle at x% y%, rgba(255,255,255,.8) 0%, transparent 65%)
//          con opacidad = distancia al centro * 0.45
// Se proyecta cada vértice en el espacio local de la carta, así sirve para
// todo lo que dibuja la carta (cara, pips, figuras, insignias).

uniform vec2 rect_size = vec2(48.0, 64.0);
uniform float rot_x = 0.0;       // grados
uniform float rot_y = 0.0;       // grados
uniform float perspective = 277.0; // 600 px CSS escalados al tamaño de la carta
uniform float card_scale = 1.0;
uniform vec2 glare_pos = vec2(0.5);  // 0..1 en la carta
uniform float glare_opacity = 0.0;
uniform float glare_steps = 4.0;     // bandas para que el brillo sea pixel art

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
	vec2 c = rect_size * 0.5;
	vec3 p = vec3((VERTEX - c) * card_scale, 0.0);
	float ry = radians(rot_y);
	float rx = radians(rot_x);
	// rotateY (CSS): x' = x cos + z sin ; z' = -x sin + z cos
	p = vec3(p.x * cos(ry) + p.z * sin(ry), p.y, -p.x * sin(ry) + p.z * cos(ry));
	// rotateX (CSS): y' = y cos - z sin ; z' = y sin + z cos
	p = vec3(p.x, p.y * cos(rx) - p.z * sin(rx), p.y * sin(rx) + p.z * cos(rx));
	float k = perspective / (perspective - p.z);
	VERTEX = c + p.xy * k;
}

void fragment() {
	vec4 col = COLOR;
	if (glare_opacity > 0.0 && col.a > 0.0) {
		vec2 g = glare_pos * rect_size;
		// radio "farthest-corner" del radial-gradient de CSS
		float r = 0.0;
		r = max(r, distance(g, vec2(0.0)));
		r = max(r, distance(g, vec2(rect_size.x, 0.0)));
		r = max(r, distance(g, vec2(0.0, rect_size.y)));
		r = max(r, distance(g, rect_size));
		float t = distance(local_pos, g) / r;
		float a = 0.8 * clamp(1.0 - t / 0.65, 0.0, 1.0);
		a = ceil(a * glare_steps) / glare_steps;
		col.rgb = mix(col.rgb, vec3(1.0), a * glare_opacity);
	}
	COLOR = col;
}
