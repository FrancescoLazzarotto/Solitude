shader_type spatial;
// Pietra procedurale in coordinate mondo: lastre irregolari sui piani, mattoni sfalsati sui muri, sporco e muschio.
// COLOR (dai dati della zona): rgb = colore della patina, a = quanta. UV/UV2: posizione e misura della faccia in
// metri, per consumare gli spigoli (UV2 = 0: faccia senza spigoli, come il pavimento).

#include "res://shaders/meadow.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"

#include "res://shaders/drawn.gdshaderinc"
uniform sampler2D ground_map : filter_linear, repeat_disable, hint_default_black;   // R = ombra di contatto, G = erba che si riprende il pavimento
uniform vec4 ground_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 tint : source_color = vec3(0.6);
uniform vec3 hero = vec3(0.0, -1000.0, 0.0);   // il robot: cio' che lo copre alla camera si apre in un retino

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) {
	p = fract(p * vec2(0.1231, 0.4567));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y * 95.43);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// Soglia ordinata 4x4 (Bayer): trasparenza "a retino", senza ordinamento ne' fusione.
float bayer(vec2 px) {
	ivec2 q = ivec2(px) & ivec2(3);
	int m = ((q.x ^ q.y) & 1) * 8 + (q.y & 1) * 4 + (((q.x ^ q.y) >> 1) & 1) * 2 + ((q.y >> 1) & 1);
	return (float(m) + 0.5) / 16.0;
}

void fragment() {
	if (!IN_SHADOW_PASS && hero.y > -100.0 && wpos.y > hero.y + 0.8) {
		vec3 hv = (VIEW_MATRIX * vec4(hero + vec3(0.0, 0.6, 0.0), 1.0)).xyz;
		if (VERTEX.z > hv.z + 0.7) {
			float apart = length(VERTEX.xy / VERTEX.z - hv.xy / hv.z) * -hv.z;   // distanza a schermo, in metri attorno al robot
			if (smoothstep(1.0, 2.3, apart) < bayer(FRAGCOORD.xy) - 0.1) {
				discard;
			}
		}
	}
	vec3 an = abs(wnrm);
	bool is_floor = an.y > 0.6;
	vec2 p;
	vec2 size;
	vec2 cell;
	if (is_floor) {
		p = wpos.xz;
		// Ogni riquadro di 2 m e' una lastra intera, due mezze o quattro quarti.
		float h = hash(floor(p * 0.5) + 41.0);
		size = h < 0.3 ? vec2(2.0) : (h < 0.55 ? vec2(1.0, 2.0) : (h < 0.8 ? vec2(2.0, 1.0) : vec2(1.0)));
		cell = p / size;
	} else {
		p = vec2(an.x > an.z ? wpos.z : wpos.x, wpos.y);
		size = vec2(1.1, 0.5);
		cell = p / size;
		cell.x += 0.5 * mod(floor(cell.y), 2.0);
	}
	vec2 f = fract(cell) * size;
	float chip = texture(noise_tex, p * 0.31 + 0.11).r;
	float d = (chip - 0.5) * 0.05 + min(min(f.x, size.x - f.x), min(f.y, size.y - f.y));
	vec2 fwv = fwidth(p);
	float fw = max(fwv.x, fwv.y);
	float grout = 1.0 - smoothstep(0.018, 0.03 + fw * 1.5, d);
	float bevel = 1.0 - smoothstep(0.03, 0.16, d);
	float slab = hash(floor(cell) * size + 0.37);
	float n = texture(noise_tex, p * 0.034).r * 0.6 + texture(noise_tex, p * 0.143 + 0.37).r * 0.4;

	// Le fughe si leggono solo a tratti: il resto e' pietra liscia, a tinte piatte.
	float broad = texture(noise_tex, p * (is_floor ? 0.045 : 0.09) + 0.13).r;
	float shown = is_floor ? mix(0.35, 1.0, smoothstep(0.4, 0.6, broad)) : smoothstep(0.52, 0.62, broad);
	vec3 col = tint * mix(1.0, mix(0.9, 1.07, slab), shown) * (0.94 + 0.1 * smoothstep(0.45, 0.52, n));
	col *= 1.0 - 0.1 * bevel * shown;
	// Quota: spigoli stondati, ogni lastra appena storta a modo suo, la faccia mossa dagli anni.
	vec2 lean = vec2(slab, hash(floor(cell) + 9.1)) - 0.5;
	vec2 s = (rim(f + (chip - 0.5) * 0.04, size, 0.1, 0.03) + lean * 0.05 * smoothstep(0.0, 0.05, d)) * shown;
	float h = n * 0.05 + chip * 0.008;
	col = mix(col, col * vec3(0.52, 0.55, 0.64), grout * shown);

	// Patina della zona: parte dalle fughe e dal piede dei muri.
	float low = is_floor ? 0.0 : 0.22 * (1.0 - smoothstep(0.0, 1.8, wpos.y));
	float patina = COLOR.a * smoothstep(0.5, 0.78, n + grout * 0.16 + bevel * 0.08 + low);
	col = mix(col, COLOR.rgb * COLOR.rgb * (0.7 + 0.6 * n), patina * (is_floor ? 0.35 : 0.5));

	if (!is_floor) {
		col *= mix(vec3(0.5, 0.54, 0.68), vec3(1.0), min(1.0, smoothstep(-0.05, 1.1, wpos.y) + step(wpos.y, -0.05)));   // ombra di contatto alla base
		col *= 1.0 + 0.14 * smoothstep(1.0, 4.5, wpos.y);
		col *= mix(0.08, 1.0, smoothstep(-4.5, -0.1, wpos.y));                          // il vuoto inghiotte la luce
	}
	if (is_floor) {
		vec2 touch = texture(ground_map, (wpos.xz - ground_rect.xy) / ground_rect.zw).rg;
		float fine = texture(noise_tex, wpos.xz * 0.21 + 0.7).r;
		float w = touch.g + (fine - 0.5) * 0.4 + grout * 0.12 * step(0.05, touch.g);
		vec3 turf = meadow_color(COLOR.rgb * COLOR.rgb * 1.25, wpos.xz, noise_tex);
		col *= 1.0 - 0.25 * smoothstep(0.24, 0.42, w);
		col = mix(col, turf, smoothstep(0.42, 0.48, w));
		s *= 1.0 - smoothstep(0.4, 0.5, w);
		h *= 1.0 - smoothstep(0.3, 0.5, w);
		col *= mix(vec3(1.0), vec3(0.4, 0.46, 0.62), touch.r);
	}
	if (UV2.x > 0.0) {
		vec2 e = min(UV, UV2 - UV);
		float worn = 1.0 - smoothstep(0.015, 0.05 + fw, min(e.x, e.y) + 0.05 * n - 0.02);
		col = mix(col, tint * 1.5, worn * 0.55);
		vec2 es = rim(UV, UV2, 0.1, 0.05);
		s += is_floor || an.x > an.z ? es.yx : es;
	}
	if (!is_floor && wpos.y > -0.05) {
		col *= corner_shade(ground_map, ground_rect, wpos, wnrm);
	}
	vec3 flat_n = NORMAL;
	float sharp = 1.0 - smoothstep(0.03, 0.07, fw);   // da lontano il disegno si spiana
	NORMAL = tilted(relief(flat_n, VERTEX, h * sharp), wnrm, s * sharp, VIEW_MATRIX);
	col *= relief_light(flat_n, NORMAL, VIEW_MATRIX);
	ALBEDO = undrawn(col, wpos, texture(noise_tex, wpos.xz * 0.21).r);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
