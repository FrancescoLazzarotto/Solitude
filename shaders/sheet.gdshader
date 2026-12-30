shader_type spatial;
// La carta dei Fogli: acquerello, quadrettatura, curve di livello a china, bordo bianco dove e' stata tagliata.
// UV = coordinate sulla striscia in metri; UV2 = (distanza dal bordo piu' vicino, distanza dalla piega di mezzo); COLOR = tinta.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float seed = 0.0;
uniform float wet : hint_range(0.0, 1.0) = 0.0;   // inchiostro fresco: scuro e lucido
varying float up;

void vertex() {
	up = step(0.5, NORMAL.y);
}

void fragment() {
	vec2 p = UV + vec2(seed * 7.3, seed * 3.1);
	float a = texture(noise_tex, p * 0.045).r;
	float b = texture(noise_tex, p * 0.19 + 0.4).r;
	float fine = texture(noise_tex, p * 0.9).r;
	vec3 paper = vec3(0.8, 0.745, 0.61) * (0.92 + 0.12 * fine);
	float edge = UV2.x + (b - 0.5) * 0.5;
	float wash = smoothstep(0.22, 0.42, edge);
	float pool = 1.0 - 0.18 * smoothstep(0.75, 0.42, edge) * wash;   // il colore si raccoglie sul bordo della macchia
	vec3 col = mix(paper, COLOR.rgb * COLOR.rgb * pool * (0.68 + 0.4 * a), wash * 0.86);
	vec2 cell = abs(fract(UV + 0.5) - 0.5);
	vec2 fw = fwidth(UV) * 0.8 + 0.006;
	float grid = max(1.0 - smoothstep(0.0, fw.x, cell.x), 1.0 - smoothstep(0.0, fw.y, cell.y));
	col *= 1.0 - 0.1 * grid;
	float h = (a * 0.75 + b * 0.25) * 9.0;
	float line = abs(fract(h) - 0.5) / max(fwidth(h), 0.02);
	col = mix(vec3(0.16, 0.17, 0.24), col, clamp(0.45 + line * 0.35, 0.0, 1.0));
	float dash = step(0.5, fract(UV.y * 1.25));
	col *= 1.0 - 0.38 * dash * (1.0 - smoothstep(0.02, 0.05, UV2.y));   // dove si piega
	float layers = 0.86 + 0.14 * step(0.5, fract(UV.y * 9.0));
	col = mix(vec3(0.8, 0.76, 0.66) * layers, col, up);
	vec3 ink = mix(vec3(0.03, 0.07, 0.24), vec3(0.09, 0.2, 0.52), smoothstep(0.35, 0.65, a));
	ink = mix(vec3(0.3, 0.5, 0.85), ink, smoothstep(0.03, 0.14, UV2.x));   // l'orlo prende luce: si stacca dal buio
	ALBEDO = mix(col, ink, wet);
	ROUGHNESS = mix(0.92, 0.18, wet);
	SPECULAR = mix(0.2, 0.7, wet);
}
