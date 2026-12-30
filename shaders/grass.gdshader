shader_type spatial;
render_mode cull_disabled;
// Il prato: ciuffi bassi, a migliaia, dello stesso colore del terreno alla base e piu' chiari in punta. COLOR.r = altezza lungo il filo.
#include "res://shaders/meadow.gdshaderinc"

#include "res://shaders/drawn.gdshaderinc"
uniform sampler2D ground_map : filter_linear, repeat_disable, hint_default_black;
uniform vec4 ground_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 tint : source_color = vec3(0.4, 0.55, 0.3);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float paths = 1.0;   // 1 = il canale G e' un sentiero (isole), 0 = e' l'erba stessa (rovine)
uniform vec3 walker = vec3(1000.0);

varying vec3 col;
varying float over;   // quota sopra i piedi del robot: l'erba di una terrazza che lo copre si apre con lei

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 root = MODEL_MATRIX[3].xz;
	over = w.y - walker.y;
	float k = COLOR.r * COLOR.r;
	float gust = textureLod(noise_tex, root * 0.03 - vec2(TIME * 0.05, TIME * 0.02), 0.0).r;
	vec3 push = vec3(gust - 0.35, 0.0, (gust - 0.4) * 0.5) * 0.32 * k;
	vec3 away = w - walker;
	away.y = 0.0;
	float dist = length(away);
	float near = (1.0 - smoothstep(0.25, 0.8, dist)) * (1.0 - step(1.5, abs(w.y - walker.y)));
	push += (away / max(dist, 0.05)) * near * 0.2 * k;
	push.y -= near * 0.12 * k;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * push;
	vec2 touch = textureLod(ground_map, (root - ground_rect.xy) / ground_rect.zw, 0.0).rg;
	vec3 base = ground_touch(meadow_color(tint, root, noise_tex), root, noise_tex, vec2(touch.r, touch.g * paths));
	col = base * mix(vec3(0.92), vec3(1.34, 1.26, 1.0), COLOR.r) * (1.0 + (gust - 0.5) * 0.25 * COLOR.r);
	col *= cloud_shade(noise_tex, w, TIME);
	float hue = smoothstep(0.42, 0.56, drawn_at(root) + (textureLod(noise_tex, root * 0.21, 0.0).r - 0.5) * 0.3);
	col = mix(mix(vec3(0.3, 0.29, 0.3), vec3(0.62, 0.585, 0.5), COLOR.r), col, hue);
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
}

void fragment() {
	if (!IN_SHADOW_PASS && over > 0.6 && over < 5.0) {
		vec3 hv = (VIEW_MATRIX * vec4(walker + vec3(0.0, 0.6, 0.0), 1.0)).xyz;
		if (VERTEX.z > hv.z + 0.5 && length(VERTEX.xy / VERTEX.z - hv.xy / hv.z) * -hv.z < 1.7) {
			discard;
		}
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
