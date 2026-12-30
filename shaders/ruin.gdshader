shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Le rovine nell'abisso (depth_art.gd): non prendono luce, sfumano nella nebbia. COLOR.a < 0.5 = una finestra ancora accesa.

uniform vec3 mist : source_color = vec3(0.1, 0.16, 0.24);
uniform vec3 tone : source_color = vec3(0.3, 0.36, 0.45);
uniform vec3 glint : source_color = vec3(0.5, 0.8, 0.9);

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

void fragment() {
	float lit = 0.5 + 0.5 * max(0.0, dot(normalize(wn), vec3(-0.32, 0.77, 0.56)));
	float up = smoothstep(-12.6, -3.6, wpos.y);
	vec3 col = mix(mist, tone * COLOR.rgb * lit, up * 0.85);
	if (COLOR.a < 0.5) {
		col = mix(mist, glint * 1.3, 0.35 + 0.65 * up);
	}
	ALBEDO = col;
}
