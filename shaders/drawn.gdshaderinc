// Il mondo si disegna dove si passa: cio' che la mappa non conosce ancora e' carta e china (drawn.gd tiene aggiornata la griglia).
global uniform sampler2D drawn_map : filter_linear, repeat_disable;
global uniform vec4 drawn_rect;   // x, z minimi; larghezza, profondita' (0 = tutto disegnato)

float drawn_at(vec2 p) {
	if (drawn_rect.z <= 0.0) {
		return 1.0;
	}
	vec2 uv = (p - drawn_rect.xy) / drawn_rect.zw;
	if (min(uv.x, uv.y) < 0.0 || max(uv.x, uv.y) > 1.0) {
		return 1.0;
	}
	return textureLod(drawn_map, uv, 0.0).r;
}

// Schizzo a china: la carta, e un tratteggio tanto piu' fitto quanto piu' il colore era scuro.
vec3 sketch(vec3 col, vec3 w) {
	float lum = sqrt(dot(col, vec3(0.3, 0.55, 0.15)));
	float stripe = abs(fract((w.x - w.z * 0.7 + w.y * 1.3) * 2.6) - 0.5) * 2.0;
	float soft = fwidth(stripe) + 0.08;
	float hatch = 1.0 - smoothstep(0.62 - lum * 1.25 - soft, 0.62 - lum * 1.25 + soft, stripe);
	vec3 paper = vec3(0.62, 0.585, 0.5) * (0.5 + 0.75 * lum);
	return mix(paper, vec3(0.1, 0.12, 0.22), hatch * 0.55);
}

vec3 undrawn(vec3 col, vec3 w, float grain) {
	float d = drawn_at(w.xz);
	if (d > 0.995) {
		return col;
	}
	d += (grain - 0.5) * 0.55 * (1.0 - abs(d * 2.0 - 1.0));
	float k = smoothstep(0.42, 0.56, d);
	float wet = smoothstep(0.3, 0.44, d) * (1.0 - smoothstep(0.5, 0.72, d));   // l'orlo dell'acquerello, ancora bagnato
	return mix(sketch(col, w), col, k) * (1.0 - 0.4 * wet);
}
