shader_type spatial;
// Arredi: colore dei vertici, un filo di luce sui bordi, e lo stesso varco a retino dei muri quando coprono il robot.

uniform vec3 hero = vec3(0.0, -1000.0, 0.0);

varying vec3 wpos;

float bayer(vec2 px) {
	ivec2 q = ivec2(px) & ivec2(3);
	int m = ((q.x ^ q.y) & 1) * 8 + (q.y & 1) * 4 + (((q.x ^ q.y) >> 1) & 1) * 2 + ((q.y >> 1) & 1);
	return (float(m) + 0.5) / 16.0;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (!IN_SHADOW_PASS && hero.y > -100.0 && wpos.y > hero.y + 0.8) {
		vec3 hv = (VIEW_MATRIX * vec4(hero + vec3(0.0, 0.6, 0.0), 1.0)).xyz;
		if (VERTEX.z > hv.z + 0.7) {
			float apart = length(VERTEX.xy / VERTEX.z - hv.xy / hv.z) * -hv.z;
			if (smoothstep(1.0, 2.3, apart) < bayer(FRAGCOORD.xy) - 0.1) {
				discard;
			}
		}
	}
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(0.72, 1.0, smoothstep(0.0, 0.5, wpos.y));   // un po' di buio dove tocca terra
	if (wpos.z > 74.6 && wpos.z < 130.0) {   // sul Margine le cose sono schizzi: carta e tratteggio, piu' fitto dove il colore era scuro
		float lum = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));
		float stripe = abs(fract((wpos.x + wpos.z * 0.6 + wpos.y * 1.4) * 5.0) - 0.5) * 2.0;
		float hatch = smoothstep(lum * 1.5 - 0.12, lum * 1.5 + 0.12, stripe);
		ALBEDO = mix(vec3(0.8, 0.77, 0.7), vec3(0.11, 0.11, 0.17), hatch * 0.8);
	}
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	RIM = 0.25;
	RIM_TINT = 0.4;
}
