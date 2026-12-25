shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, fog_disabled;
// L'abisso sotto il mondo: due strati di nebbia che scorrono, qualche luce lontana, linee di una mappa mai finita.
// Un solo piano che segue il robot: sostituisce il nero attorno alle stanze.

uniform vec3 deep : source_color = vec3(0.02, 0.03, 0.06);
uniform vec3 mist : source_color = vec3(0.1, 0.16, 0.24);
uniform vec3 glint : source_color = vec3(0.5, 0.8, 0.9);
uniform float lines = 0.25;
uniform float on_paper = 0.0;   // 1 = Margine: le linee sono china blu, non luce
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float a = texture(noise_tex, p * 0.006 + vec2(TIME * 0.0012, TIME * 0.0007)).r;
	float b = texture(noise_tex, p * 0.017 - vec2(TIME * 0.0021, -TIME * 0.0011) + a * 0.12).r;
	float cloud = smoothstep(0.35, 0.85, a * 0.6 + b * 0.5);
	vec3 col = mix(deep, mist, cloud);
	// Curve di livello: dove la nebbia ha la stessa "quota" passa una linea sottile.
	float level = (a * 0.65 + b * 0.35) * 9.0;
	float w = fwidth(level) * 1.2;
	float contour = 1.0 - smoothstep(0.0, w, abs(fract(level) - 0.5));
	col += glint * contour * lines * (0.35 + 0.65 * cloud) * 0.35 * (1.0 - on_paper);
	col = mix(col, vec3(0.1, 0.14, 0.27), contour * 0.55 * on_paper);
	// Luci lontane, rade, che respirano.
	vec2 cell = floor(p * 0.35);
	vec2 f = fract(p * 0.35) - 0.5;
	float r = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float star = step(0.93, r) * (1.0 - smoothstep(0.0, 0.07, length(f - (vec2(r, fract(r * 17.0)) - 0.5) * 0.7)));
	col += glint * star * (0.5 + 0.5 * sin(TIME * (0.5 + r) + r * 40.0)) * 0.9 * (1.0 - on_paper);
	ALBEDO = col;
}
