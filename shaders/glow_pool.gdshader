shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
// Pozza di luce a terra sotto i bracieri: finta, ma non consuma una delle 8 luci per oggetto del renderer Mobile.

uniform vec3 color : source_color = vec3(1.0, 0.5, 0.18);

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(max(0.0, 1.0 - d), 2.0);
	ALBEDO = color * a * (0.42 + 0.05 * sin(TIME * 8.0) + 0.04 * sin(TIME * 13.7));
	FOG = vec4(0.0);
}
