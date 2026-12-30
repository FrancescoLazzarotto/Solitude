shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// Ombra di contatto sotto chi si muove (contact.gd): un alone largo e un cuore scuro. COLOR.a (istanza) = quanto e' vicino a terra.

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float k = 1.0 - clamp(d, 0.0, 1.0);
	k = k * k * (3.0 - 2.0 * k);
	ALBEDO = vec3(0.02, 0.03, 0.07);
	ALPHA = k * COLOR.a * 0.8;
}
