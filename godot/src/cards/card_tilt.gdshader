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

// Ediciones (cartas y comodines). Técnica de las cartas holográficas: un
// degradado arcoíris que se consulta con una coordenada diagonal desplazada
// por la inclinación (al mover la carta "se mueve" el color), con máscara
// por luminosidad para que el foil quede en las zonas claras, destellos con
// ruido y todo cuantizado a píxeles y bandas para que siga siendo pixel art.
//   0 nada · 1 holo · 2 fantasma · 3 dorado (Marcada / comodín Dorado)
uniform int edition = 0;
// 0 = el foil va en lo claro (cartas); 1 = también en lo oscuro (comodines)
uniform float foil_dark = 0.0;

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

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 hue(float h) {
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}

vec4 apply_edition(vec4 col) {
	vec2 px = floor(local_pos);
	vec2 uvn = px / rect_size;
	float tilt = rot_y * 0.04 - rot_x * 0.03;
	float lum = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	if (edition == 1) {
		// holo: bandas de arcoíris en diagonal que se desplazan con la inclinación
		float mask = max(smoothstep(0.3, 0.75, lum), foil_dark * 0.75);
		float band = (uvn.x * 0.7 + uvn.y * 1.1) * 1.6 + tilt + TIME * 0.12;
		band = floor(band * 7.0) / 7.0;
		vec3 rainbow = hue(fract(band));
		vec3 lit = col.rgb * (0.55 + rainbow * 0.6) + rainbow * (0.12 + foil_dark * 0.3 * (1.0 - lum));
		col.rgb = mix(col.rgb, lit, 0.65 * mask);
		// destellos que parpadean en píxeles sueltos
		float sp = hash2(px);
		if (sp > 0.965 && mask > 0.4 && sin(TIME * 5.0 + sp * 60.0) > 0.75) {
			col.rgb = vec3(1.0);
		}
	} else if (edition == 2) {
		// fantasma: velo frío, líneas que suben y transparencia que respira
		float scan = mod(px.y + floor(TIME * 14.0), 5.0) < 1.0 ? 0.18 : 0.0;
		col.rgb = mix(col.rgb, vec3(0.77, 0.94, 1.0), 0.28 + scan);
		float wave = sin(px.y * 0.5 - TIME * 3.0) * 0.5 + 0.5;
		col.a *= 0.68 + 0.14 * wave;
	} else if (edition == 3) {
		// dorado: tinte de oro en el marco y una franja de brillo que cruza
		float edge = min(min(px.x, rect_size.x - 1.0 - px.x), min(px.y, rect_size.y - 1.0 - px.y));
		if (edge < 3.0) {
			col.rgb = mix(col.rgb, vec3(1.0, 0.8, 0.3) * (0.7 + lum * 0.5), 0.6);
		}
		float sweep = fract(TIME * 0.4) * 2.4 - 0.7 + tilt * 0.2;
		float d = abs((uvn.x + uvn.y) * 0.5 - sweep);
		if (d < 0.035) {
			col.rgb = mix(col.rgb, vec3(1.0, 0.96, 0.75), 0.7);
		} else if (d < 0.06) {
			col.rgb = mix(col.rgb, vec3(1.0, 0.85, 0.45), 0.35);
		}
	}
	return col;
}

void fragment() {
	vec4 col = COLOR;
	if (edition > 0 && col.a > 0.0) {
		col = apply_edition(col);
	}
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
