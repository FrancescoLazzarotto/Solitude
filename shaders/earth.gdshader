shader_type spatial;
// Terra dell'Arcipelago, il mondo vero: niente lastre ne' fughe. kind 0 = prato/sabbia, 1 = sale crepato, 2 = assi di legno, 3 = roccia.

uniform vec3 tint : source_color = vec3(0.5);
uniform int kind = 0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) {
	p = fract(p * vec2(0.1231, 0.4567));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y * 95.43);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	bool top = wnrm.y > 0.6;
	vec2 p = wpos.xz;
	float broad = texture(noise_tex, p * 0.021).r;
	float fine = texture(noise_tex, p * 0.19 + 0.3).r;
	vec3 col = tint;
	if (top) {
		if (kind == 0) {
			// Chiazze d'erba piu' chiara e piu' scura, e fili corti.
			float blade = texture(noise_tex, vec2(p.x * 0.9, p.y * 0.32)).r;
			col *= 0.72 + 0.42 * smoothstep(0.3, 0.7, broad) + 0.2 * (blade - 0.5);
			col = mix(col, col * vec3(1.25, 1.12, 0.62), smoothstep(0.62, 0.85, fine) * 0.5);
			float worn = smoothstep(0.64, 0.8, texture(noise_tex, p * 0.047 + 0.61).r);
			col = mix(col, vec3(0.36, 0.27, 0.16), worn * 0.55);
		} else if (kind == 1) {
			// Poligoni di sale: il bordo di ogni cella e' un cordolo bianco.
			vec2 g = p * 0.62;
			vec2 ip = floor(g);
			vec2 f = fract(g);
			float d1 = 8.0;
			float d2 = 8.0;
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 o = vec2(float(x), float(y));
					vec2 r = o + vec2(hash(ip + o), hash(ip + o + 7.7)) * 0.8 + 0.1 - f;
					float d = dot(r, r);
					if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
				}
			}
			float ridge = 1.0 - smoothstep(0.02, 0.14, sqrt(d2) - sqrt(d1));
			col *= 0.8 + 0.18 * broad;
			col = mix(col, vec3(0.94, 0.86, 0.86), ridge * 0.6);
			col = mix(col, col * vec3(1.05, 0.82, 0.84), smoothstep(0.45, 0.8, broad) * 0.6);
		} else if (kind == 2) {
			float row = floor(p.y / 0.42);
			float f = fract(p.y / 0.42);
			float joint = fract((p.x + hash(vec2(row, 3.0)) * 3.0) / 3.0);
			col *= 0.74 + 0.4 * hash(vec2(row, floor((p.x + hash(vec2(row, 3.0)) * 3.0) / 3.0)));
			col *= 0.85 + 0.3 * texture(noise_tex, vec2(p.x * 0.05, p.y * 0.9)).r;
			float gap = max(1.0 - smoothstep(0.03, 0.09, min(f, 1.0 - f)), 1.0 - smoothstep(0.004, 0.012, min(joint, 1.0 - joint)));
			col *= 1.0 - 0.6 * gap;
		} else {
			col *= 0.75 + 0.5 * broad;
			col = mix(col, vec3(0.2, 0.28, 0.14), smoothstep(0.6, 0.8, fine) * 0.5);
		}
		// L'orlo della scogliera: terra chiara dove il prato finisce.
		if (UV2.x > 0.0 && kind != 2) {
			vec2 e = min(UV, UV2 - UV);
			float lip = 1.0 - smoothstep(0.05, 0.4, min(e.x, e.y) + (fine - 0.5) * 0.3);
			col = mix(col, vec3(0.5, 0.42, 0.3), lip * (kind == 0 ? 0.7 : 0.25));
		}
	} else {
		// Fianchi: strati di roccia, piu' scuri e bagnati verso il mare.
		float along = abs(wnrm.x) > abs(wnrm.z) ? wpos.z : wpos.x;
		float wob = texture(noise_tex, vec2(along * 0.06, wpos.y * 0.1)).r;
		float layer = fract(wpos.y * 1.5 + wob * 1.6);
		vec3 stone = kind == 2 ? tint * 0.7 : mix(vec3(0.3, 0.25, 0.2), tint * 0.6, 0.35);
		if (kind == 3) {
			stone = tint * 0.8;
		}
		col = stone * (0.7 + 0.45 * smoothstep(0.1, 0.5, layer) * (1.0 - smoothstep(0.85, 1.0, layer)) + 0.25 * wob);
		float wet = 1.0 - smoothstep(-1.45, -0.9, wpos.y + wob * 0.25);
		col = mix(col, col * vec3(0.4, 0.52, 0.56), wet);
		if (kind == 0) {   // il prato trabocca dal bordo
			col = mix(tint * 0.75, col, smoothstep(0.08, 0.2, -wpos.y - wob * 0.18));
		}
	}
	ALBEDO = col;
	ROUGHNESS = kind == 1 ? 0.55 : 0.92;
	SPECULAR = kind == 1 ? 0.4 : 0.15;
}
