shader_type spatial;
render_mode unshaded, shadows_disabled;
// Fiamma stilizzata: un cono che trema, giallo alla base e arancio in punta.

uniform vec3 color : source_color = vec3(1.0, 0.5, 0.18);

varying float height;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	height = clamp(VERTEX.y / 0.7, 0.0, 1.0);
	float t = TIME * 7.0 + o.x * 3.0 + o.z * 5.0;
	VERTEX.x += sin(t + VERTEX.y * 7.0) * 0.09 * height;
	VERTEX.z += cos(t * 0.8 + VERTEX.y * 6.0) * 0.09 * height;
	VERTEX.y *= 1.0 + 0.16 * sin(t * 1.3);
}

void fragment() {
	ALBEDO = mix(vec3(1.0, 0.72, 0.3), color, smoothstep(0.1, 0.8, height)) * mix(1.7, 1.1, height);
}
