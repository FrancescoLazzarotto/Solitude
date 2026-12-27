shader_type spatial;
// Le tre stanze sotto la mappa, ognuna con la sua materia. kind 0 = Gallerie: terra battuta e roccia con vene di cristallo;
// 1 = Fucina: basalto spaccato, col calore che filtra vicino alla lava; 2 = Cisterna: piastrelle bagnate, pozze, archi ciechi.
// Stesse convenzioni di stone.gdshader: UV/UV2 = posizione e misura della faccia (UV2 = 0: pavimento o roccia scolpita).

#include "res://shaders/meadow.gdshaderinc"

uniform sampler2D ground_map : filter_linear, repeat_disable, hint_default_black;
uniform vec4 ground_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 tint : source_color = vec3(0.6);
uniform vec3 hero = vec3(0.0, -1000.0, 0.0);
uniform int kind = 0;
uniform vec4 lava = vec4(0.0);        // kind 1: rettangolo della colata (x0, z0, x1, z1)
uniform vec3 medallion = vec3(0.0);   // kind 2: centro (x, z) e raggio del mosaico
uniform vec2 drip_a = vec2(1000.0);   // kind 2: dove cade l'acqua
uniform vec2 drip_b = vec2(1000.0);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) {
	p = fract(p * vec2(0.1231, 0.4567));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y * 95.43);
}

float bayer(vec2 px) {
	ivec2 q = ivec2(px) & ivec2(3);
	int m = ((q.x ^ q.y) & 1) * 8 + (q.y & 1) * 4 + (((q.x ^ q.y) >> 1) & 1) * 2 + ((q.y >> 1) & 1);
	return (float(m) + 0.5) / 16.0;
}

// Celle irregolari: x = distanza dal centro, y = distanza dal bordo, z = sorte della cella.
vec3 cells(vec2 g) {
	vec2 ip = floor(g);
	vec2 f = fract(g);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 r = o + vec2(hash(ip + o + 3.1), hash(ip + o + 7.7)) * 0.8 + 0.1 - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; id = hash(ip + o + 21.3); } else if (d < d2) { d2 = d; }
		}
	}
	return vec3(sqrt(d1), sqrt(d2) - sqrt(d1), id);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	if (!IN_SHADOW_PASS && hero.y > -100.0 && wpos.y > hero.y + 0.8) {   // vedi stone.gdshader
		vec3 hv = (VIEW_MATRIX * vec4(hero + vec3(0.0, 0.6, 0.0), 1.0)).xyz;
		if (VERTEX.z > hv.z + 0.7) {
			float apart = length(VERTEX.xy / VERTEX.z - hv.xy / hv.z) * -hv.z;
			if (smoothstep(1.0, 2.3, apart) < bayer(FRAGCOORD.xy) - 0.1) {
				discard;
			}
		}
	}
	vec3 an = abs(wnrm);
	bool is_floor = wnrm.y > 0.75;
	bool block = UV2.x > 0.0;                  // un solido con gli spigoli: muro, pilastro, pedana
	vec2 p = is_floor ? wpos.xz : vec2(an.x > an.z ? wpos.z : wpos.x, wpos.y);
	float broad = texture(noise_tex, p * 0.03 + 0.13).r;
	float fine = texture(noise_tex, p * 0.19 + 0.3).r;
	float fw = max(fwidth(p.x), fwidth(p.y));
	vec3 col = tint;
	vec3 glow = vec3(0.0);
	float rough = 0.92;
	float shine = 0.15;

	if (kind == 0) {
		vec3 earth = vec3(0.25, 0.18, 0.17);
		vec3 rock = vec3(0.24, 0.2, 0.27);
		if (is_floor && wpos.y < 0.5) {
			float n = broad + (fine - 0.5) * 0.2;
			col = earth * mix(0.72, 1.0, smoothstep(0.4, 0.45, n));
			col = mix(col, earth * vec3(1.34, 1.24, 1.18), smoothstep(0.58, 0.63, n));
			// Sassi mezzo sepolti: uno ogni tanto, con un filo d'ombra attorno.
			vec3 c = cells(p * 1.5 + (fine - 0.5) * 0.5);
			float r = 0.08 + 0.26 * fract(c.z * 7.3);
			float here = step(0.66, c.z) * step(0.5, texture(noise_tex, p * 0.06 + 0.4).r);   // a manciate, non a pois
			col *= 1.0 - 0.4 * here * (1.0 - smoothstep(r, r + 0.12, c.x));
			col = mix(col, rock * (0.95 + 0.4 * fract(c.z * 31.0)), here * (1.0 - smoothstep(r - 0.03, r + fw, c.x)));
		} else {
			float wob = texture(noise_tex, vec2(p.x * 0.05, wpos.y * 0.08)).r;
			float layer = fract(wpos.y * 0.9 + wob * 2.4);
			col = rock * (0.72 + 0.4 * smoothstep(0.1, 0.45, layer) * (1.0 - smoothstep(0.88, 1.0, layer)) + 0.35 * broad);
			col = mix(col, earth * 1.1, smoothstep(0.55, 0.7, fine) * 0.35);
			if (is_floor) {
				col *= 1.35;
			} else {
				// Vene di cristallo: sottili, solo dove il rumore si incrocia.
				float v = abs(texture(noise_tex, p * 0.045 + 0.55).r - 0.5);
				float vein = (1.0 - smoothstep(0.008, 0.02 + fw * 0.05, v)) * smoothstep(0.5, 0.66, broad);
				col = mix(col, vec3(0.75, 0.2, 0.5), vein);
				glow = vec3(0.9, 0.18, 0.55) * vein * (0.55 + 0.25 * sin(TIME * 0.8 + p.x));
			}
		}
	} else if (kind == 1) {
		vec3 basalt = vec3(0.105, 0.096, 0.108);
		vec2 away = max(max(lava.xy - wpos.xz, wpos.xz - lava.zw), vec2(0.0));
		float heat = 1.0 - smoothstep(0.0, 2.6, length(away));
		float pulse = 0.8 + 0.2 * sin(TIME * 1.1 + wpos.x * 0.7 + wpos.z * 0.4);
		if (is_floor && wpos.y < 0.5) {
			vec3 c = cells(p * 0.72 + (fine - 0.5) * 0.12);
			col = basalt * mix(0.95, 1.55, c.z) * (0.86 + 0.28 * smoothstep(0.42, 0.52, fine));
			float crack = 1.0 - smoothstep(0.025, 0.06 + fw, c.y);
			col = mix(col, col * 1.35, (1.0 - smoothstep(0.06, 0.16, c.y)) * (1.0 - crack));   // spigolo levigato
			col = mix(col, vec3(0.03, 0.02, 0.02), crack);
			float alive = max(heat, smoothstep(0.7, 0.8, broad) * 0.3);
			glow = vec3(1.0, 0.25, 0.04) * crack * alive * 1.3 * pulse;
			col = mix(col, vec3(0.24, 0.22, 0.23), smoothstep(0.62, 0.72, texture(noise_tex, p * 0.075 + 0.6).r) * 0.35 * (1.0 - crack));   // cenere
			glow += vec3(0.5, 0.1, 0.02) * heat * heat * 0.1;
		} else {
			vec2 size = vec2(1.7, 0.85);
			vec2 cell = p / size;
			cell.x += 0.5 * mod(floor(cell.y), 2.0);
			vec2 f = fract(cell) * size;
			float d = min(min(f.x, size.x - f.x), min(f.y, size.y - f.y));
			col = basalt * mix(1.15, 1.7, hash(floor(cell) + 5.0)) * (0.86 + 0.3 * smoothstep(0.45, 0.52, fine));
			if (is_floor) {
				col *= 1.25;
			} else {
				float gap = 1.0 - smoothstep(0.025, 0.05 + fw, d);
				col *= 1.0 - 0.6 * gap;
				col *= mix(1.0, 0.62, smoothstep(1.2, 4.6, wpos.y + broad));               // la fuliggine sta in alto
				float below = 1.0 - smoothstep(-1.6, 0.6, wpos.y);
				glow = vec3(1.0, 0.24, 0.04) * (heat * (1.0 - smoothstep(-1.2, 2.6, wpos.y)) * (0.16 + 0.5 * gap) + 0.5 * heat * below) * pulse;
			}
		}
	} else {
		vec3 tile = vec3(0.3, 0.4, 0.42);
		if (is_floor && wpos.y < 0.6) {
			vec2 q = p / 0.5;
			vec2 f = abs(fract(q) - 0.5) * 0.5;
			float gap = smoothstep(0.226 - fw, 0.24, max(f.x, f.y));
			float lot = hash(floor(q) + 11.0);
			col = tile * mix(0.86, 1.1, lot);
			col = mix(col, vec3(0.13, 0.36, 0.38), step(0.86, lot) * 0.7);
			vec2 m = p - medallion.xy;
			float r = length(m);
			if (!block && r < medallion.z) {
				// Il mosaico: anelli di tessere, onde bianche sul verde acqua, una rosa al centro.
				float ring = floor(r / 0.3);
				float n = max(6.0, floor(ring * 6.2831 / 1.15) * 1.0);
				float a = atan(m.y, m.x) / 6.2831 + 0.5;
				float seat = a * n + 0.5 * mod(ring, 2.0);
				float wave = r + 0.24 * sin(a * 6.2831 * 12.0) - medallion.z * 0.68;
				float star = r - medallion.z * (0.2 + 0.13 * abs(cos(a * 6.2831 * 4.0)));
				vec3 sea = mix(vec3(0.07, 0.25, 0.3), vec3(0.1, 0.36, 0.38), hash(vec2(ring, floor(seat))));
				col = mix(sea, vec3(0.62, 0.66, 0.6), 1.0 - smoothstep(0.12, 0.12 + fw, abs(wave)));
				col = mix(col, vec3(0.62, 0.45, 0.2), 1.0 - smoothstep(0.0, fw, star));
				col = mix(col, vec3(0.55, 0.6, 0.56), smoothstep(medallion.z - 0.26, medallion.z - 0.25, r));
				gap = max(smoothstep(0.42, 0.47, abs(fract(r / 0.3) - 0.5)), smoothstep(0.455, 0.48, abs(fract(seat) - 0.5)));
				gap *= 0.8;
				col = mix(col, tile * 0.95, smoothstep(0.6, 0.68, texture(noise_tex, p * 0.09 + 0.2).r) * 0.75);   // dove le tessere mancano
			}
			col *= 1.0 - 0.45 * gap;
			// Pozze: scure e lucide, col bordo umido; i cerchi partono da dove gocciola.
			float da = min(length(p - drip_a), length(p - drip_b));
			float low = texture(noise_tex, p * 0.041 + 0.77).r + (fine - 0.5) * 0.08 + 0.4 * (1.0 - smoothstep(0.5, 1.9, da));
			if (wpos.y < 0.2) {
				float damp = smoothstep(0.5, 0.62, low);
				float pool = smoothstep(0.625, 0.64, low);
				col *= 1.0 - 0.32 * damp;
				float t = TIME * 1.3;
				float ripple = sin(da * 11.0 - t * 5.0) * exp(-da * 0.9) + 0.12 * sin(p.x * 3.0 + t) * sin(p.y * 2.6 - t * 0.8);
				vec3 water = mix(vec3(0.02, 0.12, 0.16), vec3(0.16, 0.42, 0.46), smoothstep(-0.2, 0.9, ripple));
				col = mix(col, mix(col * 0.55, water, 0.7), pool);
				col += vec3(0.16, 0.26, 0.26) * pool * (1.0 - smoothstep(0.0, 0.018, low - 0.632));   // il pelo dell'acqua sul bordo
				glow = vec3(0.05, 0.2, 0.22) * pool * smoothstep(0.5, 0.95, ripple);
				rough = mix(mix(0.8, 0.45, damp), 0.08, pool);
				shine = mix(0.2, 0.6, pool);
			}
		} else {
			vec2 size = vec2(0.9, 0.45);
			vec2 cell = p / size;
			cell.x += 0.5 * mod(floor(cell.y), 2.0);
			vec2 f = fract(cell) * size;
			float d = min(min(f.x, size.x - f.x), min(f.y, size.y - f.y));
			float gap = (1.0 - smoothstep(0.012, 0.03 + fw, d)) * smoothstep(0.42, 0.55, broad);
			col = tile * mix(0.78, 0.98, hash(floor(cell) + 2.0)) * (1.0 - 0.4 * gap);
			if (!is_floor) {
				if (UV2.x > 6.0 || UV2.y > 6.0) {   // solo i muri lunghi: archi ciechi, una campata ogni tre metri
					vec2 b = vec2(mod(p.x + 1.0, 3.0) - 1.5, wpos.y);
					float shape = b.y < 2.1 ? abs(b.x) - 1.05 : length(b - vec2(0.0, 2.1)) - 1.05;
					float inside = 1.0 - smoothstep(-fw, fw, shape);
					float rim = 1.0 - smoothstep(0.17, 0.17 + fw * 2.0, abs(shape - 0.1));
					col = mix(col, col * vec3(0.5, 0.58, 0.64) * mix(0.8, 1.25, smoothstep(-0.9, 0.9, b.x)), inside);
					col = mix(col, tile * 1.35, rim * step(0.0, shape));
				}
				// Fin dove arrivava l'acqua: righe di calcare, sotto e' tutto alga.
				float y = wpos.y + (fine - 0.5) * 0.12;
				float drowned = 1.0 - smoothstep(1.45, 1.55, y);
				col = mix(col, col * vec3(0.55, 0.85, 0.72), drowned * (0.55 + 0.45 * broad));
				for (int i = 0; i < 3; i++) {
					float line = 1.55 - 0.42 * float(i);
					col = mix(col, vec3(0.55, 0.62, 0.58), (1.0 - smoothstep(0.02, 0.045 + fw, abs(y - line))) * (0.55 - 0.13 * float(i)));
				}
				col *= 1.0 - 0.3 * smoothstep(0.6, 0.75, texture(noise_tex, vec2(p.x * 0.3, wpos.y * 0.02)).r);   // colature
			}
		}
		// Muschio del colore della zona.
		col = mix(col, COLOR.rgb * COLOR.rgb * (0.7 + 0.6 * fine), COLOR.a * 0.4 * smoothstep(0.62, 0.8, broad) * (is_floor ? 0.4 : 1.0));
	}

	if (!is_floor) {
		col *= mix(vec3(0.5, 0.54, 0.68), vec3(1.0), min(1.0, smoothstep(-0.05, 1.1, wpos.y) + step(wpos.y, -0.05)));
		col *= mix(0.1, 1.0, smoothstep(-4.5, -0.1, wpos.y));
	} else {
		vec2 touch = texture(ground_map, (wpos.xz - ground_rect.xy) / ground_rect.zw).rg;
		if (kind == 2) {
			float grime = texture(noise_tex, wpos.xz * 0.21 + 0.7).r;
			float w = touch.g + (grime - 0.5) * 0.4;
			col = mix(col, meadow_color(COLOR.rgb * COLOR.rgb * 1.25, wpos.xz, noise_tex), smoothstep(0.42, 0.48, w));
			rough = mix(rough, 0.92, smoothstep(0.42, 0.48, w));
		}
		col *= mix(vec3(1.0), vec3(0.4, 0.46, 0.62), touch.r);
	}
	if (block) {
		vec2 e = min(UV, UV2 - UV);
		float worn = 1.0 - smoothstep(0.015, 0.05 + fw, min(e.x, e.y) + 0.05 * fine - 0.02);
		col = mix(col, col * 1.9 + 0.03, worn * 0.6);
	}
	ALBEDO = col;
	EMISSION = glow;
	ROUGHNESS = rough;
	SPECULAR = shine;
}
