shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Scia della spada. UV.x = angolo lungo l'arco (0..1), UV.y = dal centro verso l'esterno.

uniform vec3 color : source_color = vec3(0.45, 0.85, 1.0);
uniform float progress = 0.0;   // dove si trova la lama (0..1)
uniform float fade = 1.0;
uniform bool reverse = false;

void fragment() {
	float x = reverse ? 1.0 - UV.x : UV.x;
	float behind = progress - x;
	float tail = step(0.0, behind) * (1.0 - smoothstep(0.0, 0.75, behind));
	float rim = smoothstep(0.0, 0.85, UV.y) * (1.0 - smoothstep(0.92, 1.0, UV.y));
	ALBEDO = color * tail * rim * fade * 1.3;
	FOG = vec4(0.0);
}
