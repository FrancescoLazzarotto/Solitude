shader_type spatial;
// Il Margine: carta. Fibre, quadretti a matita, bordo ripassato a china e fianchi tratteggiati come un disegno.
// UV/UV2: posizione e misura della faccia in metri (vedi _add_box_faces).

uniform vec3 tint : source_color = vec3(0.87, 0.81, 0.69);
uniform vec3 ink : source_color = vec3(0.13, 0.12, 0.16);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float outline = 1.0;   // 0 = lastre dell'arena: solo una matita leggera tra l'una e l'altra
uniform float fade = 0.0;      // la Gomma: 0 intera, 1 cancellata

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 col = tint;
	float n = texture(noise_tex, wpos.xz * 0.09).r;
	if (abs(wnrm.y) > 0.6) {
		float fw = max(fwidth(wpos.x), fwidth(wpos.z));
		col *= 0.93 + 0.1 * n + 0.04 * (texture(noise_tex, wpos.xz * vec2(1.7, 0.35)).r - 0.5);
		vec2 g = abs(fract(wpos.xz) - 0.5);
		float grid = smoothstep(0.5 - fw * 1.4, 0.5, max(g.x, g.y));
		col = mix(col, vec3(0.45, 0.55, 0.68), grid * 0.28);
		vec2 e = min(UV, UV2 - UV);
		float wob = (texture(noise_tex, wpos.xz * 0.35).r - 0.5) * 0.1;
		float d = min(e.x, e.y) + wob;
		float line = 1.0 - smoothstep(0.05, 0.08 + fw, abs(d - 0.16));
		float second = 1.0 - smoothstep(0.012, 0.03 + fw, abs(d - 0.36 + wob));
		col = mix(col, ink, (line * 0.85 + second * 0.4) * outline);
		col = mix(col, ink, (1.0 - smoothstep(0.0, 0.03 + fw, min(e.x, e.y))) * 0.35 * (1.0 - outline));
	} else {
		float along = abs(wnrm.x) > abs(wnrm.z) ? wpos.z : wpos.x;
		float h = abs(fract((along + wpos.y * 0.8) * 3.2 + n * 0.5) - 0.5) * 2.0;
		col = mix(ink, tint * 0.7, smoothstep(0.25, 0.6, h));
		col *= mix(0.35, 1.0, smoothstep(-1.5, 0.0, wpos.y));
	}
	if (fade > 0.0) {
		float k = texture(noise_tex, wpos.xz * 0.6).r;
		if (k < fade * 1.05) {
			discard;
		}
		col = mix(col, vec3(1.0, 0.93, 0.9), smoothstep(fade + 0.12, fade, k));
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
