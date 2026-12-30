shader_type spatial;
// Le stanze attorno al cortile, ognuna con la sua materia. kind 0 = Gallerie: terra battuta e roccia con vene di cristallo;
// 1 = Fucina: basalto spaccato, col calore che filtra vicino alla lava; 2 = Cisterna: piastrelle bagnate, pozze, archi ciechi.
// 3 = Archivio: parquet, boiserie, passatoia; 4 = Osservatorio: marmo blu e una carta del cielo; 5 = Serra: mattoni e vetrata;
// 6 = Camera dei segni: arenaria e un labirinto d'oro. `medallion` e' il centro del disegno anche per 4 e 6.
// Stesse convenzioni di stone.gdshader: UV/UV2 = posizione e misura della faccia (UV2 = 0: pavimento o roccia scolpita).

#include "res://shaders/meadow.gdshaderinc"
#include "res://shaders/relief.gdshaderinc"

#include "res://shaders/drawn.gdshaderinc"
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
vec3 cells(vec2 g, out vec2 rise) {
	vec2 ip = floor(g);
	vec2 f = fract(g);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	vec2 r1 = vec2(1.0);
	vec2 r2 = vec2(1.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 r = o + vec2(hash(ip + o + 3.1), hash(ip + o + 7.7)) * 0.8 + 0.1 - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; r2 = r1; d1 = d; r1 = r; id = hash(ip + o + 21.3); } else if (d < d2) { d2 = d; r2 = r; }
		}
	}
	rise = normalize(r1) - normalize(r2);   // da che parte ci si allontana dal bordo
	return vec3(sqrt(d1), sqrt(d2) - sqrt(d1), id);
}

// Mattoni sfalsati: x = distanza dalla fuga, y = sorte del mattone, zw = pendenza del bordo (vedi rim).
vec4 bricks(vec2 p, vec2 size) {
	vec2 cell = p / size;
	cell.x += 0.5 * mod(floor(cell.y), 2.0);
	vec2 f = fract(cell) * size;
	return vec4(min(min(f.x, size.x - f.x), min(f.y, size.y - f.y)), hash(floor(cell) + 5.0), rim(f, size, min(0.09, size.y * 0.2), 0.025));
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}

vec2 star_of(vec2 c) {
	return (c + 0.2 + 0.6 * vec2(hash(c + 3.3), hash(c + 9.1))) * 1.9;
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
	float h = fine * 0.02 + broad * 0.05;   // la quota del disegno: la legge relief()
	vec2 s = vec2(0.0);                      // e la pendenza esatta dei bordi: la legge tilted()
	vec2 rise;

	if (kind == 0) {
		vec3 earth = vec3(0.25, 0.18, 0.17);
		vec3 rock = vec3(0.24, 0.2, 0.27);
		if (is_floor && wpos.y < 0.5) {
			float n = broad + (fine - 0.5) * 0.2;
			col = earth * mix(0.72, 1.0, smoothstep(0.4, 0.45, n));
			col = mix(col, earth * vec3(1.34, 1.24, 1.18), smoothstep(0.58, 0.63, n));
			// Sassi mezzo sepolti: uno ogni tanto, con un filo d'ombra attorno.
			vec3 c = cells(p * 1.5 + (fine - 0.5) * 0.5, rise);
			float r = 0.08 + 0.26 * fract(c.z * 7.3);
			float here = step(0.66, c.z) * step(0.5, texture(noise_tex, p * 0.06 + 0.4).r);   // a manciate, non a pois
			col *= 1.0 - 0.4 * here * (1.0 - smoothstep(r, r + 0.12, c.x));
			col = mix(col, rock * (0.95 + 0.4 * fract(c.z * 31.0)), here * (1.0 - smoothstep(r - 0.03, r + fw, c.x)));
			h = n * 0.09 + fine * 0.03 + here * 0.07 * (1.0 - smoothstep(0.0, r + 0.02, c.x));
		} else {
			float wob = texture(noise_tex, vec2(p.x * 0.05, wpos.y * 0.08)).r;
			float layer = fract(wpos.y * 0.9 + wob * 2.4);
			col = rock * (0.72 + 0.4 * smoothstep(0.1, 0.45, layer) * (1.0 - smoothstep(0.88, 1.0, layer)) + 0.35 * broad);
			col = mix(col, earth * 1.1, smoothstep(0.55, 0.7, fine) * 0.35);
			h = 0.05 * smoothstep(0.0, 0.3, layer) * (1.0 - smoothstep(0.8, 1.0, layer)) + 0.05 * fine;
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
			vec3 c = cells(p * 0.72 + (fine - 0.5) * 0.12, rise);
			col = basalt * mix(0.95, 1.55, c.z) * (0.86 + 0.28 * smoothstep(0.42, 0.52, fine));
			float crack = 1.0 - smoothstep(0.025, 0.06 + fw, c.y);
			col = mix(col, col * 1.35, (1.0 - smoothstep(0.06, 0.16, c.y)) * (1.0 - crack));   // spigolo levigato
			col = mix(col, vec3(0.03, 0.02, 0.02), crack);
			s = rise * 0.4 * smoothstep(0.24, 0.0, c.y) + (vec2(c.z, fract(c.z * 7.0)) - 0.5) * 0.1;
			h = fine * 0.02;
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
			s = rim(f + (fine - 0.5) * 0.04, size, 0.12, 0.05);
			h = fine * 0.03;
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
	} else if (kind == 3) {
		vec3 wood = vec3(0.2, 0.105, 0.062);
		vec3 plaster = vec3(0.17, 0.14, 0.25);
		if (is_floor && wpos.y < 0.5) {
			float lane = p.x / 0.62;
			float side = mod(floor(lane), 2.0) * 2.0 - 1.0;
			float run = (p.y + side * (fract(lane) - 0.5) * 0.62) / 0.2;
			float lot = hash(vec2(floor(lane) + 31.0, floor(run) + 200.0));
			float grain = texture(noise_tex, vec2(run * 0.23 + lot * 5.0, lane * 0.11)).r;
			col = wood * mix(0.9, 1.5, lot) * (0.88 + 0.24 * smoothstep(0.2, 0.75, grain));
			float gap = min(min(fract(run), 1.0 - fract(run)) * 0.2, min(fract(lane), 1.0 - fract(lane)) * 0.62);
			s = vec2(side, 1.0) * (rim(vec2(fract(run) * 0.2), vec2(0.2), 0.04, 0.006).x + (lot - 0.5) * 0.1);
			h = broad * 0.03;
			col *= 1.0 - 0.55 * (1.0 - smoothstep(0.004, 0.016 + fw, gap));
			rough = mix(0.42, 0.7, smoothstep(0.45, 0.6, broad));   // cera, consumata dove si passa
			shine = 0.35;
			// La passatoia, dal portone alla rampa.
			float w = abs(p.x - medallion.x);
			if (w < medallion.z && p.y < -23.9) {
				vec3 cloth = vec3(0.17, 0.035, 0.09) * (0.9 + 0.2 * step(0.5, fract(p.y * 9.0)));
				float rhomb = abs(w) / 0.55 + abs(fract(p.y / 1.5) - 0.5) * 1.5 / 0.55;
				cloth = mix(cloth, vec3(0.5, 0.33, 0.12), 1.0 - smoothstep(0.0, 0.05 + fw * 2.0, abs(rhomb - 0.8)));
				cloth = mix(cloth, vec3(0.5, 0.33, 0.12), 1.0 - smoothstep(0.03, 0.03 + fw, abs(w - medallion.z + 0.17)));
				col = mix(cloth, cloth * 0.6, smoothstep(0.62, 0.75, fine));
				col *= mix(0.6, 1.0, smoothstep(0.0, 0.05, medallion.z - w));
				rough = 0.95;
				shine = 0.05;
				s = vec2(-sign(p.x - medallion.x) * 0.5 * smoothstep(0.08, 0.0, medallion.z - w), 0.0);
				h = fine * 0.03;
			}
		} else if (!is_floor && wpos.y < 2.2 && wpos.y > -0.05 && !(abs(p.x) < 100.0 && an.z > an.x && wpos.z < -39.0)) {
			// Boiserie: specchiature di legno con una cornice in cima (gli scaffali sono dello stesso legno).
			vec2 q = vec2(mod(p.x, 1.1) - 0.55, wpos.y - 1.12);
			float box = max(abs(q.x) - 0.4, abs(q.y) - 0.78);
			col = wood * (1.1 + 0.35 * texture(noise_tex, vec2(p.x * 0.6, wpos.y * 0.05)).r);
			col *= mix(1.0, 0.72, 1.0 - smoothstep(-fw, fw, box));
			col = mix(col, wood * 2.1, (1.0 - smoothstep(0.02, 0.03 + fw, abs(box))) * (0.45 + 0.55 * step(0.0, q.y)));
			col = mix(col, wood * 2.4, smoothstep(2.03, 2.05, wpos.y));
			vec2 k = abs(q) - vec2(0.4, 0.78);
			float in_rim = 1.0 - smoothstep(0.0, 0.05, abs(box + 0.02));
			s = in_rim * 0.7 * (k.x > k.y ? vec2(sign(q.x), 0.0) : vec2(0.0, sign(q.y)));   // lo specchio sta indietro
			h = 0.0;
		} else {
			vec4 b = bricks(p, vec2(1.3, 0.6));
			col = plaster * mix(0.9, 1.12, b.y * smoothstep(0.5, 0.6, broad)) * (0.92 + 0.16 * smoothstep(0.42, 0.52, fine));
			col *= 1.0 - 0.35 * (1.0 - smoothstep(0.012, 0.03 + fw, b.x)) * smoothstep(0.5, 0.6, broad);
			s = b.zw * smoothstep(0.45, 0.6, broad);
			h = fine * 0.015;
			if (is_floor) {
				col = vec3(0.3, 0.27, 0.38) * mix(0.92, 1.08, hash(floor(p) + 3.0));
				vec2 f = abs(fract(p) - 0.5);
				col *= 1.0 - 0.35 * smoothstep(0.478, 0.49, max(f.x, f.y));
				s = rim(fract(p), vec2(1.0), 0.08, 0.025) + (vec2(hash(floor(p)), hash(floor(p) + 4.0)) - 0.5) * 0.06;
				h = fine * 0.015;
			} else if (wpos.y > 2.2) {   // damasco a losanghe, appena piu' chiaro
				vec2 d = abs(fract(vec2(p.x, wpos.y) * vec2(1.25, 0.9)) - 0.5);
				col = mix(col, plaster * 1.7, (1.0 - smoothstep(0.02, 0.03 + fw * 2.0, abs(d.x + d.y - 0.32))) * 0.6);
			}
		}
	} else if (kind == 4) {
		vec3 marble = vec3(0.1, 0.12, 0.185);
		vec3 gold = vec3(0.6, 0.42, 0.16);
		if (is_floor && wpos.y < 0.6) {
			vec2 q = p / 1.15;   // esagoni
			vec2 s6 = vec2(1.0, 1.7320508);
			vec4 hc = floor(vec4(q, q - vec2(0.5, 1.0)) / s6.xyxy) + 0.5;
			vec4 near_ = vec4(q - hc.xy * s6, q - (hc.zw + 0.5) * s6);
			vec4 hx = dot(near_.xy, near_.xy) < dot(near_.zw, near_.zw) ? vec4(near_.xy, hc.xy) : vec4(near_.zw, hc.zw + 9.73);
			vec2 a = abs(hx.xy);
			float edge = 0.5 - max(dot(a, s6 * 0.5), a.x);
			float veins = abs(texture(noise_tex, p * 0.05 + texture(noise_tex, p * 0.11).r * 0.08).r - 0.5);
			col = marble * mix(0.85, 1.55, hash(hx.zw)) + vec3(0.09, 0.11, 0.17) * (1.0 - smoothstep(0.0, 0.03, veins)) * 0.6;
			col *= 1.0 - 0.5 * (1.0 - smoothstep(0.006, 0.02 + fw, edge));
			vec2 facing = dot(a, s6 * 0.5) > a.x ? s6 * 0.5 * sign(hx.xy) : vec2(sign(hx.x), 0.0);
			s = -facing * 0.45 * smoothstep(0.07, 0.0, edge) + (vec2(hash(hx.zw + 1.0), hash(hx.zw + 2.0)) - 0.5) * 0.08;
			h = 0.0;
			// La carta: orbite graduate attorno alla pedana, stelle e costellazioni.
			vec2 m = p - medallion.xy;
			float r = length(m);
			float line = 1.0;
			for (int i = 0; i < 3; i++) {
				line = min(line, abs(r - (5.0 + 1.55 * float(i))));
			}
			float ang = atan(m.y, m.x);
			float tick = r > 4.72 && r < 5.0 ? abs(fract(ang * 36.0 / 6.2831853) - 0.5) * 6.2831853 * r / 36.0 : 1.0;
			float ink = 1.0 - smoothstep(0.016, 0.024 + fw, min(line, tick));
			vec2 g = floor(p / 1.9);
			float link = 1.0;
			float spark = 0.0;
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 c = g + vec2(float(x), float(y));
					vec2 at = star_of(c);
					if (hash(c + 5.5) > 0.35) {
						float d = length(p - at);
						float big = 0.05 + 0.06 * hash(c + 1.7);
						vec2 k = abs(p - at);
						float cross_ = min(k.x, k.y) * 6.0 + max(k.x, k.y);
						spark = max(spark, (1.0 - smoothstep(big, big + 0.02 + fw, min(d, cross_ * 0.45))) * (0.7 + 0.3 * sin(TIME * (0.6 + hash(c)) + 40.0 * hash(c + 2.0))));
						if (hash(c + 8.8) > 0.45) {
							link = min(link, segment(p, at, star_of(c + vec2(1.0, 0.0))));
						} else if (hash(c + 4.4) > 0.4) {
							link = min(link, segment(p, at, star_of(c + vec2(0.0, 1.0))));
						}
					}
				}
			}
			float old = smoothstep(0.72, 0.6, texture(noise_tex, p * 0.08 + 0.4).r);   // dove la foglia d'oro e' caduta
			col = mix(col, gold, max(ink * 0.9, (1.0 - smoothstep(0.008, 0.016 + fw, link)) * 0.45) * old);
			col = mix(col, vec3(0.75, 0.8, 0.95), spark);
			glow = vec3(0.35, 0.5, 0.95) * spark * 0.55 + gold * ink * old * 0.12;
			rough = 0.3;
			shine = 0.45;
		} else {
			vec4 b = bricks(p, vec2(1.2, 0.6));
			col = marble * mix(1.25, 1.6, b.y) * (0.9 + 0.2 * smoothstep(0.42, 0.52, fine));
			col *= 1.0 - 0.4 * (1.0 - smoothstep(0.012, 0.03 + fw, b.x)) * smoothstep(0.42, 0.55, broad);
			s = b.zw * smoothstep(0.4, 0.55, broad);
			h = fine * 0.015;
			if (!is_floor && wpos.y > 1.35) {   // stelle dipinte
				vec2 c = floor(p / 0.55);
				vec2 k = abs(fract(p / 0.55) - 0.3 - 0.4 * vec2(hash(c), hash(c + 6.0)));
				float spot = step(0.7, hash(c + 2.0)) * (1.0 - smoothstep(0.05, 0.08 + fw * 2.0, min(k.x, k.y) * 5.0 + max(k.x, k.y)));
				col = mix(col, gold * 1.2, spot);
				glow = gold * spot * 0.35;
			}
			if (!is_floor) {
				float band = min(abs(wpos.y - 1.2), abs(wpos.y - 1.35));
				col = mix(col, gold, 1.0 - smoothstep(0.018, 0.03 + fw, band));
			}
		}
		col = mix(col, COLOR.rgb * COLOR.rgb * (0.7 + 0.6 * fine), COLOR.a * 0.35 * smoothstep(0.66, 0.8, broad));
	} else if (kind == 5) {
		vec3 clay = vec3(0.4, 0.2, 0.13);
		vec3 frame = vec3(0.5, 0.56, 0.5);
		if (is_floor && wpos.y < 0.5) {
			float lane = p.x / 0.36;
			float side = mod(floor(lane), 2.0) * 2.0 - 1.0;
			float run = (p.y + side * (fract(lane) - 0.5) * 0.36) / 0.17;
			float lot = hash(vec2(floor(lane) + 31.0, floor(run) + 200.0));
			float gap = min(min(fract(run), 1.0 - fract(run)) * 0.17, min(fract(lane), 1.0 - fract(lane)) * 0.36);
			col = clay * mix(0.85, 1.3, lot) * (0.88 + 0.24 * smoothstep(0.42, 0.52, fine));
			col = mix(col, vec3(0.42, 0.36, 0.28), smoothstep(0.86, 0.9, lot) * 0.5);
			col = mix(col, vec3(0.13, 0.13, 0.07), (1.0 - smoothstep(0.006, 0.02 + fw, gap)) * 0.75);
			s = vec2(side, 1.0) * (rim(vec2(fract(run) * 0.17), vec2(0.17), 0.05, 0.01).x + (lot - 0.5) * 0.14);
			h = broad * 0.05;
			col = mix(col, vec3(0.2, 0.15, 0.085), smoothstep(0.56, 0.62, broad + (fine - 0.5) * 0.15) * 0.85);   // terra dove i mattoni mancano
		} else if (!is_floor && wpos.y > 0.9 && an.z > an.x && UV2.x > 4.0) {
			// La vetrata: campate con arco, vetri vecchi che lasciano passare il verde.
			vec2 q = vec2(mod(p.x, 1.5) - 0.75, wpos.y);
			float arch = q.y < 3.6 ? abs(q.x) - 0.66 : length(q - vec2(0.0, 3.6)) - 0.66;
			vec2 pane = vec2(mod(p.x, 0.5), mod(wpos.y, 0.62));
			float bar = min(min(pane.x, 0.5 - pane.x), min(pane.y, 0.62 - pane.y));
			float lot = hash(vec2(floor(p.x / 0.5), floor(wpos.y / 0.62)));
			vec3 glass = mix(vec3(0.13, 0.34, 0.25), vec3(0.42, 0.68, 0.48), 0.25 + 0.5 * lot + 0.35 * smoothstep(1.0, 4.5, wpos.y));
			float streak = smoothstep(0.42, 0.5, fract((p.x + wpos.y) * 0.4 + lot * 0.3)) * (1.0 - smoothstep(0.56, 0.6, fract((p.x + wpos.y) * 0.4 + lot * 0.3)));
			glass += 0.16 * streak;
			glass = mix(glass, vec3(0.05, 0.09, 0.08), step(0.93, lot));   // qualche vetro manca
			float is_glass = (1.0 - smoothstep(-fw, fw, arch)) * smoothstep(0.02, 0.03 + fw, bar);
			col = mix(frame * 0.62, glass, is_glass);
			col = mix(col, frame, (1.0 - smoothstep(0.04, 0.05 + fw, abs(arch - 0.03))));
			glow = glass * is_glass * 0.24;
			h = 0.0;
			rough = mix(0.8, 0.25, is_glass);
			shine = 0.4;
		} else {
			vec4 b = bricks(p, vec2(0.7, 0.32));
			col = mix(clay * 1.05, frame * 0.72, step(0.62, wpos.y)) * mix(0.85, 1.2, b.y) * (0.9 + 0.2 * smoothstep(0.42, 0.52, fine));
			col *= 1.0 - 0.4 * (1.0 - smoothstep(0.012, 0.028 + fw, b.x));
			s = b.zw;
			h = fine * 0.015;
		}
		col = mix(col, COLOR.rgb * COLOR.rgb * (0.7 + 0.6 * fine), COLOR.a * (is_floor ? 0.25 : 0.75) * smoothstep(0.55, 0.72, broad) * step(rough, 0.85 + float(is_floor)));
	} else if (kind == 6) {
		vec3 sand = vec3(0.42, 0.33, 0.2);
		vec3 gold = vec3(0.75, 0.5, 0.14);
		if (is_floor && wpos.y < 0.6) {
			vec2 f = abs(fract(p / 1.5) - 0.5) * 1.5;
			col = sand * mix(0.88, 1.12, hash(floor(p / 1.5) + 7.0)) * (0.9 + 0.2 * smoothstep(0.42, 0.5, fine));
			col *= 1.0 - 0.45 * smoothstep(0.73, 0.74, max(f.x, f.y));
			s = rim(fract(p / 1.5) * 1.5 + (fine - 0.5) * 0.05, vec2(1.5), 0.11, 0.035) + (vec2(hash(floor(p / 1.5)), hash(floor(p / 1.5) + 4.0)) - 0.5) * 0.06;
			h = fine * 0.03 + broad * 0.04;
			vec2 m = p - medallion.xy;
			float r = length(m);
			// Il labirinto: anelli interrotti e qualche parete tra l'uno e l'altro.
			float ring = floor((r - 2.75) / 0.55 + 0.5);
			float ang = atan(m.y, m.x) / 6.2831853 + 0.5;
			if (!block && r < medallion.z && ring >= 0.0) {
				float gate = hash(vec2(ring, 3.0));
				float open = abs(fract(ang - gate + 0.5) - 0.5) * 6.2831853 * r;
				float wall = open < 0.45 ? 1.0 : abs(r - 2.75 - ring * 0.55);
				float cell_r = floor((r - 2.75) / 0.55);
				float spoke = hash(vec2(cell_r, 11.0));
				wall = min(wall, abs(fract(ang - spoke + 0.5) - 0.5) * 6.2831853 * r);
				float line = 1.0 - smoothstep(0.045, 0.055 + fw, wall);
				col = mix(col, vec3(0.2, 0.14, 0.08), (1.0 - smoothstep(0.045, 0.11, wall)) * 0.6);
				col = mix(col, gold, line);
				glow = gold * line * (0.12 + 0.3 * pow(0.5 + 0.5 * sin(TIME * 0.7 - r * 2.2), 6.0));   // una luce che cammina verso il centro
				rough = mix(0.85, 0.35, line);
			}
		} else {
			vec4 b = bricks(p, vec2(1.6, 0.75));
			col = sand * mix(0.8, 1.0, b.y) * (0.9 + 0.2 * smoothstep(0.42, 0.52, fine));
			col *= 1.0 - 0.5 * (1.0 - smoothstep(0.015, 0.035 + fw, b.x));
			s = b.zw * 1.6;
			h = fine * 0.03;
			if (!is_floor) {   // il fregio: anello, triangolo, rombo, e da capo
				vec2 q = vec2(mod(p.x, 0.9) - 0.45, wpos.y - 1.75);
				float which = mod(floor(p.x / 0.9), 3.0);
				float shape = which < 0.5 ? length(q) - 0.2 : (which < 1.5 ? max(abs(q.x) * 0.87 + q.y * 0.5, -q.y) - 0.13 : (abs(q.x) + abs(q.y)) * 0.707 - 0.18);
				float band = max(abs(q.y) - 0.42, 0.0) > 0.0 ? 1.0 : 0.0;
				col = mix(col * 0.72, col, band);
				col = mix(col, gold, (1.0 - smoothstep(0.028, 0.038 + fw, abs(shape))) * (1.0 - band));
				s = mix(vec2(0.0, sign(q.y) * 0.8 * (1.0 - smoothstep(0.0, 0.07, abs(abs(q.y) - 0.42)))), s, band);
				col = mix(col, gold * 0.8, 1.0 - smoothstep(0.02, 0.03 + fw, abs(abs(q.y) - 0.42)));
			}
		}
		col = mix(col, COLOR.rgb * COLOR.rgb * (0.7 + 0.6 * fine), COLOR.a * 0.35 * smoothstep(0.62, 0.8, broad));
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
			s = block || length(p - medallion.xy) > medallion.z ? rim(fract(q) * 0.5, vec2(0.5), 0.05, 0.013) + (vec2(lot, fract(lot * 7.0)) - 0.5) * 0.07 : vec2(0.0);
			h = broad * 0.03;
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
				s *= 1.0 - pool;
				h = mix(h, ripple * 0.02, pool);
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
			s = rim(f + (fine - 0.5) * 0.03, size, 0.08, 0.028) * smoothstep(0.38, 0.55, broad);
			h = fine * 0.02;
			if (!is_floor) {
				if (UV2.x > 6.0 || UV2.y > 6.0) {   // solo i muri lunghi: archi ciechi, una campata ogni tre metri
					vec2 b = vec2(mod(p.x + 1.0, 3.0) - 1.5, wpos.y);
					float shape = b.y < 2.1 ? abs(b.x) - 1.05 : length(b - vec2(0.0, 2.1)) - 1.05;
					float inside = 1.0 - smoothstep(-fw, fw, shape);
					float rim = 1.0 - smoothstep(0.17, 0.17 + fw * 2.0, abs(shape - 0.1));
					col = mix(col, col * vec3(0.5, 0.58, 0.64) * mix(0.8, 1.25, smoothstep(-0.9, 0.9, b.x)), inside);
					col = mix(col, tile * 1.35, rim * step(0.0, shape));
					s = mix(s, vec2(0.0), inside);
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
		if (kind == 2 || kind >= 4) {
			float grime = texture(noise_tex, wpos.xz * 0.21 + 0.7).r;
			float w = touch.g + (grime - 0.5) * 0.4;
			col = mix(col, meadow_color(COLOR.rgb * COLOR.rgb * 1.25, wpos.xz, noise_tex), smoothstep(0.42, 0.48, w));
			rough = mix(rough, 0.92, smoothstep(0.42, 0.48, w));
			s *= 1.0 - smoothstep(0.4, 0.5, w);
			h *= 1.0 - smoothstep(0.3, 0.5, w);
		}
		col *= mix(vec3(1.0), vec3(0.4, 0.46, 0.62), touch.r);
	}
	if (block) {
		vec2 e = min(UV, UV2 - UV);
		float worn = 1.0 - smoothstep(0.015, 0.05 + fw, min(e.x, e.y) + 0.05 * fine - 0.02);
		col = mix(col, col * 1.9 + 0.03, worn * 0.6);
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
	EMISSION = glow * smoothstep(0.4, 0.8, drawn_at(wpos.xz));
	ROUGHNESS = rough;
	SPECULAR = shine;
}
