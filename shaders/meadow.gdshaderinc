// Il colore del prato, condiviso fra il terreno e i fili d'erba: cosi' l'erba nasce dal suo stesso colore.
// `ground_map` (calcolata al caricamento da isle_art.gd): R = ombra di contatto sotto le cose, G = sentiero.

// Le nuvole passano sull'Arcipelago (z > 135): ombre larghe che scorrono su terra e mare insieme.
float cloud_shade(sampler2D noise, vec3 pos, float time) {
	if (pos.z < 135.0) {
		return 1.0;
	}
	float n = textureLod(noise, pos.xz * 0.0046 + vec2(0.0036, 0.0021) * time, 0.0).r;
	return mix(1.0, 0.74, smoothstep(0.54, 0.7, n));
}

vec3 meadow_color(vec3 tint, vec2 p, sampler2D noise) {
	float broad = textureLod(noise, p * 0.023, 0.0).r;
	float fine = textureLod(noise, p * 0.16 + 0.3, 0.0).r;
	float n = broad + (fine - 0.5) * 0.16;
	// Tre tinte piatte dai bordi morbidi, invece di una macchia sfocata.
	vec3 col = tint * vec3(0.74, 0.86, 0.84);
	col = mix(col, tint, smoothstep(0.40, 0.45, n));
	col = mix(col, tint * vec3(1.3, 1.16, 0.8), smoothstep(0.58, 0.62, n));
	return col;
}

// Sentiero di terra battuta e ombra fredda dove qualcosa poggia. `g` = lettura di ground_map.
vec3 ground_touch(vec3 col, vec2 p, sampler2D noise, vec2 g) {
	float fine = textureLod(noise, p * 0.21 + 0.7, 0.0).r;
	float w = g.g + (fine - 0.5) * 0.35;
	col = mix(col, col * 0.8, smoothstep(0.25, 0.4, w));
	vec3 dirt = vec3(0.46, 0.35, 0.21) * (0.93 + 0.14 * smoothstep(0.45, 0.55, fine));
	col = mix(col, dirt, smoothstep(0.42, 0.5, w));
	return col * mix(vec3(1.0), vec3(0.36, 0.44, 0.6), g.r);
}
