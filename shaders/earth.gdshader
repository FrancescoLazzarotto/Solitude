shader_type spatial;
// Terra dell'Arcipelago, il mondo vero: niente lastre ne' fughe. kind 0 = prato/sabbia, 1 = sale crepato, 2 = assi di legno, 3 = roccia.

#include "res://shaders/meadow.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"

#include "res://shaders/drawn.gdshaderinc"
uniform sampler2D ground_map : filter_linear, repeat_disable, hint_default_black;
uniform vec4 ground_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 tint : source_color = vec3(0.5);
uniform vec3 hero = vec3(0.0, -1000.0, 0.0);   // i piedi del robot: le terrazze che lo coprono si aprono (vedi stone.gdshader)
uniform int kind = 0;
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

float bayer(vec2 px) {
	ivec2 q = ivec2(px) & ivec2(3);
	int m = ((q.x ^ q.y) & 1) * 8 + (q.y & 1) * 4 + (((q.x ^ q.y) >> 1) & 1) * 2 + ((q.y >> 1) & 1);
	return (float(m) + 0.5) / 16.0;
}

void fragment() {
	if (!IN_SHADOW_PASS && hero.y > -100.0 && wpos.y > hero.y + 0.6) {
		vec3 hv = (VIEW_MATRIX * vec4(hero + vec3(0.0, 0.6, 0.0), 1.0)).xyz;
		if (VERTEX.z > hv.z + 0.5) {
			float apart = length(VERTEX.xy / VERTEX.z - hv.xy / hv.z) * -hv.z;
			if (smoothstep(1.0, 2.3, apart) < bayer(FRAGCOORD.xy) - 0.1) {
				discard;
			}
		}
	}
	vec3 wn = normalize(wnrm);
	vec2 p = wpos.xz;
	bool top = wn.y > (kind == 0 ? 0.42 + 0.3 * (texture(noise_tex, p * 0.4).r - 0.5) : 0.6);
	float broad = texture(noise_tex, p * 0.021).r;
	float fine = texture(noise_tex, p * 0.19 + 0.3).r;
	vec3 col = tint;
	float fw = max(fwidth(p.x), fwidth(p.y));
	float h = broad * 0.06 + fine * 0.012;   // la quota: la legge relief()
	vec2 s = vec2(0.0);                     // la pendenza dei bordi netti: la legge tilted()
	if (top) {
		if (kind == 0) {
			col = meadow_color(tint, p, noise_tex);
			float dry = smoothstep(0.0, 0.08, tint.r - tint.g);   // sabbia: increspature del vento
			h += dry * 0.012 * sin((p.x * 0.8 + p.y * 0.45) * 13.0 + broad * 22.0) * smoothstep(0.35, 0.6, fine);
		} else if (kind == 1) {
			// Poligoni di sale: il bordo di ogni cella e' un cordolo bianco.
			vec2 g = p * 0.62;
			vec2 ip = floor(g);
			vec2 f = fract(g);
			float d1 = 8.0;
			float d2 = 8.0;
			vec2 r1 = vec2(1.0);
			vec2 r2 = vec2(1.0);
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 o = vec2(float(x), float(y));
					vec2 r = o + vec2(hash(ip + o), hash(ip + o + 7.7)) * 0.8 + 0.1 - f;
					float d = dot(r, r);
					if (d < d1) { d2 = d1; r2 = r1; d1 = d; r1 = r; } else if (d < d2) { d2 = d; r2 = r; }
				}
			}
			float ridge = 1.0 - smoothstep(0.02, 0.14, sqrt(d2) - sqrt(d1));
			col *= 0.8 + 0.18 * broad;
			col = mix(col, vec3(0.94, 0.86, 0.86), ridge * 0.6);
			s = -(normalize(r1) - normalize(r2)) * 0.45 * smoothstep(0.24, 0.02, sqrt(d2) - sqrt(d1));   // il cordolo sporge
			h = fine * 0.02;
			col = mix(col, col * vec3(1.05, 0.82, 0.84), smoothstep(0.45, 0.8, broad) * 0.6);
		} else if (kind == 2) {
			float row = floor(p.y / 0.42);
			float f = fract(p.y / 0.42);
			float joint = fract((p.x + hash(vec2(row, 3.0)) * 3.0) / 3.0);
			col *= 0.74 + 0.4 * hash(vec2(row, floor((p.x + hash(vec2(row, 3.0)) * 3.0) / 3.0)));
			float grain = texture(noise_tex, vec2(p.x * 0.05, p.y * 0.9)).r;
			col *= 0.72 + 0.5 * smoothstep(0.15, 0.8, grain);
			float gap = max(1.0 - smoothstep(0.03, 0.09, min(f, 1.0 - f)), 1.0 - smoothstep(0.004, 0.012, min(joint, 1.0 - joint)));
			col *= 1.0 - 0.6 * gap;
			vec2 lot = vec2(hash(vec2(row, 5.0)), hash(vec2(row, 8.0))) - 0.5;
			s = rim(vec2(joint * 3.0, f * 0.42) + (fine - 0.5) * 0.03, vec2(3.0, 0.42), 0.08, 0.028) + vec2(0.0, lot.x * 0.16);
			h = grain * 0.004;
			// Due chiodi per testa d'asse.
			vec2 nail = vec2(min(joint, 1.0 - joint) * 3.0 - 0.14, abs(f - 0.5) * 0.42 - 0.11);
			float head = 1.0 - smoothstep(0.018, 0.026 + fw, length(nail));
			col = mix(col, vec3(0.1, 0.09, 0.1), head * 0.8);
		} else {
			col *= 0.75 + 0.5 * broad;
			col = mix(col, vec3(0.2, 0.28, 0.14), smoothstep(0.6, 0.8, fine) * 0.5);
			h = broad * 0.12 + fine * 0.05;
		}
		// L'orlo della scogliera: terra chiara dove il prato finisce.
		if (UV2.x > 0.0 && kind == 3) {
			vec2 e = min(UV, UV2 - UV);
			float lip = 1.0 - smoothstep(0.05, 0.4, min(e.x, e.y) + (fine - 0.5) * 0.3);
			col = mix(col, vec3(0.5, 0.42, 0.3), lip * 0.25);
		}
		vec2 touch = texture(ground_map, (p - ground_rect.xy) / ground_rect.zw).rg;
		col = ground_touch(col, p, noise_tex, kind == 0 || kind == 3 ? touch : vec2(touch.r, 0.0));
	} else {
		// Fianchi: strati di roccia, piu' scuri e bagnati verso il mare.
		float along = abs(wn.x) > abs(wn.z) ? wpos.z : wpos.x;
		float wob = texture(noise_tex, vec2(along * 0.06, wpos.y * 0.1)).r;
		float layer = fract(wpos.y * 1.5 + wob * 1.6);
		vec3 stone = kind == 2 ? tint * 0.7 : (kind == 1 ? mix(vec3(0.42, 0.36, 0.36), tint * 0.6, 0.5) : vec3(0.46, 0.36, 0.27));
		if (kind == 3) {
			stone = tint * 0.8;
		}
		col = stone * (0.7 + 0.45 * smoothstep(0.1, 0.5, layer) * (1.0 - smoothstep(0.85, 1.0, layer)) + 0.25 * wob);
		h = 0.12 * texture(noise_tex, vec2(along, wpos.y) * 0.11).r;
		float wet = 1.0 - smoothstep(-1.45, -0.9, wpos.y + wob * 0.25);
		col = mix(col, col * vec3(0.4, 0.52, 0.56), wet);
	}
	if (UV2.x > 0.0 && kind == 2) {
		vec2 es = rim(UV, UV2, 0.08, 0.03);
		s += abs(wn.y) > 0.6 || abs(wn.x) > abs(wn.z) ? es.yx : es;
	}
	vec3 flat_n = NORMAL;
	float sharp = 1.0 - smoothstep(0.03, 0.07, fw);   // da lontano il disegno si spiana
	NORMAL = tilted(relief(flat_n, VERTEX, h * sharp), wnrm, s * sharp, VIEW_MATRIX);
	NORMAL = normalize(mix(flat_n, NORMAL, smoothstep(0.15, 0.4, abs(wn.y - 0.5))));   // sull'orlo fra prato e roccia il disegno cambia: li' niente rilievo
	col *= relief_light(flat_n, NORMAL, VIEW_MATRIX);
	ALBEDO = undrawn(col * cloud_shade(noise_tex, wpos, TIME), wpos, texture(noise_tex, wpos.xz * 0.21).r);
	ROUGHNESS = kind == 1 ? 0.55 : 0.92;
	SPECULAR = kind == 1 ? 0.4 : 0.15;
}
