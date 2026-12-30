shader_type spatial;
render_mode cull_disabled;
// Foglie: ondeggiano al vento e si piegano quando passa il robot. COLOR.r = altezza lungo la foglia (0 base, 1 punta).

#include "res://shaders/drawn.gdshaderinc"
uniform vec3 color : source_color = vec3(0.2, 0.4, 0.2);
uniform vec3 walker = vec3(1000.0);   // posizione del robot

varying float hue;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = COLOR.r * COLOR.r;
	vec3 push = vec3(sin(TIME * 1.5 + w.x * 0.9 + w.z * 0.6), 0.0, cos(TIME * 1.2 + w.z * 1.1)) * 0.06 * k;
	vec3 away = w - walker;
	away.y = 0.0;
	float dist = length(away);
	float near = (1.0 - smoothstep(0.3, 1.1, dist)) * (1.0 - step(1.5, abs(w.y - walker.y)));
	push += (away / max(dist, 0.05)) * near * 0.45 * k;
	push.y -= near * 0.25 * k;
	hue = smoothstep(0.42, 0.56, drawn_at(MODEL_MATRIX[3].xz));
	VERTEX += inverse(mat3(MODEL_MATRIX)) * push;
}

void fragment() {
	ALBEDO = mix(mix(vec3(0.14, 0.15, 0.24), vec3(0.62, 0.585, 0.5), COLOR.r), color * mix(0.45, 1.7, COLOR.r), hue);
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	BACKLIGHT = color * 0.35 * hue;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;   // la normale delle foglie guarda sempre in su
	}
}
