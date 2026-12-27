shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Lava della Fucina (kind 0: nel fossato; 1: che cade dal muro) e i rivoli della Cisterna (kind 2). Coordinate mondo.

uniform int kind = 0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = kind == 0 ? wpos.xz * 0.5 + vec2(-TIME * 0.12, 0.0) : vec2((wpos.x + wpos.z) * 0.9, wpos.y * 0.3 + TIME * (kind == 1 ? 0.35 : 1.1));
	float a = texture(noise_tex, p * 0.12).r;
	float b = texture(noise_tex, p * 0.31 + vec2(a * 0.2, TIME * 0.01)).r;
	if (kind == 2) {
		vec3 water = mix(vec3(0.12, 0.42, 0.48), vec3(0.75, 0.95, 0.95), smoothstep(0.45, 0.65, b));
		ALBEDO = water;
		ALPHA = 0.75 * (1.0 - smoothstep(0.25, 0.5, abs(UV.x - 0.5) + 0.1 * a));
	} else {
		float hot = a * 0.6 + b * 0.5;
		vec3 col = mix(vec3(0.16, 0.02, 0.01), vec3(0.85, 0.13, 0.02), smoothstep(0.4, 0.5, hot));   // crosta, arancio, giallo: tinte piatte
		col = mix(col, vec3(1.0, 0.42, 0.06), smoothstep(0.56, 0.61, hot));
		col = mix(col, vec3(1.0, 0.8, 0.35), smoothstep(0.7, 0.75, hot));
		ALBEDO = col * (kind == 1 ? 1.15 : 1.0);
	}
}
