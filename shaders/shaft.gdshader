shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never, fog_disabled, cull_disabled, world_vertex_coords;
// Un raggio di luce: un foglio trasparente lungo la direzione del sole, sempre girato verso la camera (depth_art.gd).
// Istanza: posizione = dove tocca terra, scala x = larghezza, scala y = lunghezza; COLOR = tinta.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying float seed;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 along = normalize(vec3(-0.32, 0.77, 0.56));
	vec3 eye = normalize(CAMERA_POSITION_WORLD - (foot + along * 3.0));
	vec3 side = normalize(cross(along, eye));
	float wide = length(MODEL_MATRIX[0].xyz);
	float high = length(MODEL_MATRIX[1].xyz);
	VERTEX = foot + side * (UV.x - 0.5) * wide * (1.0 - 0.25 * (1.0 - UV.y)) + along * (1.0 - UV.y) * high;
	seed = foot.x * 0.37 + foot.z * 0.21;
}

void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	float v = 1.0 - UV.y;
	float streak = texture(noise_tex, vec2(UV.x * 0.42 + seed, TIME * 0.008 + seed)).r;
	float breath = 0.8 + 0.2 * sin(TIME * 0.35 + seed * 9.0);
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * smoothstep(0.0, 0.45, edge) * smoothstep(0.0, 0.2, v) * (1.0 - smoothstep(0.35, 1.0, v)) * mix(0.12, 1.0, smoothstep(0.32, 0.62, streak)) * breath;
}
