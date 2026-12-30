shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Acqua delle Chiuse: due strati di onde larghe, schiuma ai bordi (UV in 0..1 sulla vasca).

#include "res://shaders/drawn.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.04, 0.2, 0.28);
uniform vec3 light : source_color = vec3(0.25, 0.7, 0.8);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float a = sin(p.x * 1.7 + TIME * 0.9 + sin(p.y * 1.3 + TIME * 0.5) * 1.4);
	float b = sin(p.y * 2.1 - TIME * 0.7 + sin(p.x * 1.1 - TIME * 0.4) * 1.6);
	float crest = smoothstep(0.75, 0.98, a * 0.5 + b * 0.5 + 0.25);
	vec2 e = min(UV, 1.0 - UV) * vec2(4.0, 12.0);
	float foam = 1.0 - smoothstep(0.05, 0.28, min(e.x, e.y) + 0.05 * a);
	ALBEDO = mix(deep, light, clamp(0.22 + 0.16 * (a + b) * 0.5 + crest * 0.5 + foam * 0.7, 0.0, 1.0));
	ALBEDO = undrawn(ALBEDO, wpos, 0.5 + 0.2 * a);
	EMISSION = light * (crest * 0.18 + foam * 0.12) * drawn_at(wpos.xz);
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
}
