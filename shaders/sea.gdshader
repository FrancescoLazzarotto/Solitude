shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Il mare dell'Arcipelago: un piano che segue il robot. Le onde si arricciano vicino alle isole (rettangoli in `isles`, i piu' vicini).

uniform vec3 deep : source_color = vec3(0.05, 0.16, 0.24);
uniform vec3 shallow : source_color = vec3(0.16, 0.42, 0.46);
uniform vec3 light : source_color = vec3(1.0, 0.86, 0.7);
uniform float blank = 0.0;      // vicino al Bianco il mare perde colore
uniform vec4 isles[8];          // x0, z0, x1, z1
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float a = texture(noise_tex, p * 0.031 + vec2(TIME * 0.011, TIME * 0.007)).r;
	float b = texture(noise_tex, p * 0.058 + vec2(-TIME * 0.013, TIME * 0.009) + a * 0.11).r;
	float shore = 30.0;
	for (int i = 0; i < 8; i++) {
		vec2 c = (isles[i].xy + isles[i].zw) * 0.5;
		vec2 q = abs(p - c) - (isles[i].zw - isles[i].xy) * 0.5;
		shore = min(shore, length(max(q, 0.0)) + min(max(q.x, q.y), 0.0));
	}
	shore -= 0.42;   // la costa sporge dal rettangolo dell'isola (isle_art.gd)
	float near = 1.0 - smoothstep(0.0, 5.5, shore + (a - 0.5) * 2.2);
	vec3 col = mix(deep, shallow, near * 0.8 + 0.25 * smoothstep(0.35, 0.8, a));
	// Creste: dove due rumori che scorrono si incontrano.
	float crest = 1.0 - smoothstep(0.0, 0.035, abs(a - b));
	col += light * crest * 0.13;
	float glitter = smoothstep(0.7, 0.86, b) * smoothstep(0.55, 0.8, a);
	col += light * glitter * 0.45;
	// Risacca: due linee di schiuma che si avvicinano e si allontanano dalla riva.
	float wave = shore - 0.45 - 0.35 * sin(TIME * 0.9 + a * 5.0);
	float foam = (1.0 - smoothstep(0.0, 0.16, abs(wave))) * 0.8 + (1.0 - smoothstep(0.0, 0.1, abs(wave - 0.8))) * 0.4;
	foam += 1.0 - smoothstep(0.0, 0.2, abs(shore + (b - 0.5) * 0.25));
	foam *= smoothstep(-0.35, -0.05, shore);   // sotto i pontili l'acqua resta acqua
	col = mix(col, vec3(0.88, 0.92, 0.9), clamp(foam, 0.0, 1.0) * smoothstep(0.25, 0.5, b + 0.12));
	float grey = dot(col, vec3(0.3, 0.6, 0.1));
	col = mix(col, vec3(0.72, 0.73, 0.76) + (grey - 0.3) * 0.35, blank);
	ALBEDO = col;
}
