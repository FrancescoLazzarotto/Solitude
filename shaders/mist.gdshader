shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, fog_disabled;
// Un velo di nebbia bassa fra le stanze e l'abisso: un piano che segue il robot, i pavimenti lo coprono.

uniform vec3 mist : source_color = vec3(0.1, 0.16, 0.24);
uniform float strength = 0.6;
uniform float drift = 1.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float a = texture(noise_tex, p * 0.011 + vec2(TIME * 0.004, TIME * 0.0025) * drift).r;
	float b = texture(noise_tex, p * 0.027 - vec2(TIME * 0.003, -TIME * 0.005) * drift + a * 0.1).r;
	ALBEDO = mist;
	ALPHA = strength * smoothstep(0.38, 0.85, a * 0.6 + b * 0.5);
}
