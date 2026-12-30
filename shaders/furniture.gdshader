shader_type spatial;
// Arredi: colore dei vertici, un filo di luce sui bordi, e lo stesso varco a retino dei muri quando coprono il robot.
// COLOR.a = materia (mesh_kit.gd, MATTER): 1 = liscio, 0.9 = legno, 0.8 = assi accostate, 0.7 = pietra, 0.6 = metallo. UV = la vena (lungo, attraverso), in metri.

#include "res://shaders/relief.gdshaderinc"

#include "res://shaders/drawn.gdshaderinc"
uniform vec3 hero = vec3(0.0, -1000.0, 0.0);

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 wpos;

float bayer(vec2 px) {
	ivec2 q = ivec2(px) & ivec2(3);
	int m = ((q.x ^ q.y) & 1) * 8 + (q.y & 1) * 4 + (((q.x ^ q.y) >> 1) & 1) * 2 + ((q.y >> 1) & 1);
	return (float(m) + 0.5) / 16.0;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (!IN_SHADOW_PASS && hero.y > -100.0 && wpos.y > hero.y + 0.8) {
		vec3 hv = (VIEW_MATRIX * vec4(hero + vec3(0.0, 0.6, 0.0), 1.0)).xyz;
		if (VERTEX.z > hv.z + 0.7) {
			float apart = length(VERTEX.xy / VERTEX.z - hv.xy / hv.z) * -hv.z;
			if (smoothstep(1.0, 2.3, apart) < bayer(FRAGCOORD.xy) - 0.1) {
				discard;
			}
		}
	}
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	float rough = 0.85;
	float shine = 0.25;
	float h = 0.0;
	float ridge = 0.0;   // pendenza attraverso le assi
	float fw = max(fwidth(UV.x), fwidth(UV.y));
	float near = 1.0 - smoothstep(0.03, 0.07, fw);
	if (COLOR.a < 0.95) {
		if (COLOR.a > 0.75) {   // legno
			float grain = texture(noise_tex, vec2(UV.x * 0.09, UV.y * 1.3)).r;
			col *= 0.74 + 0.5 * smoothstep(0.15, 0.8, grain);
			h = grain * 0.002;
			if (COLOR.a < 0.85) {
				float run = UV.y / 0.17;
				float lot = fract(sin(floor(run) * 91.7) * 437.5);
				float gap = min(fract(run), 1.0 - fract(run)) * 0.17;
				col *= mix(0.86, 1.14, lot) * (1.0 - 0.6 * (1.0 - smoothstep(0.004, 0.014 + fw, gap)));
				ridge = (fract(run) < 0.5 ? 1.0 : -1.0) * 0.55 * smoothstep(0.035, 0.0, gap) * near;
			}
			h *= near;
		} else if (COLOR.a > 0.65) {   // pietra
			vec2 q = vec2(wpos.x + wpos.z * 0.7, wpos.y + wpos.z * 0.6 - wpos.x * 0.3);
			float a = texture(noise_tex, q * 0.17).r;
			float b = texture(noise_tex, q * 0.6 + 0.4).r;
			col *= 0.86 + 0.26 * smoothstep(0.4, 0.55, a);
			h = (a * 0.045 + b * 0.006) * near;
		} else {   // metallo
			rough = 0.42;
			shine = 0.5;
			col *= 0.88 + 0.24 * texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y) * 0.3).r;
		}
		vec3 flat_n = NORMAL;
		NORMAL = relief(flat_n, VERTEX, h);
		if (ridge != 0.0) {
			NORMAL = normalize(NORMAL - clamp(uphill(flat_n, VERTEX, UV.y), vec3(-1.0), vec3(1.0)) * ridge);
		}
		col *= relief_light(flat_n, NORMAL, VIEW_MATRIX);
	}
	// Un po' di buio dove tocca terra, freddo come le altre ombre.
	ALBEDO = col * mix(vec3(0.5, 0.54, 0.64), vec3(1.0), smoothstep(-0.05, 0.42, wpos.y));
	if (wpos.z > 74.6 && wpos.z < 130.0) {   // sul Margine le cose sono schizzi: carta e tratteggio, piu' fitto dove il colore era scuro
		float lum = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));
		float stripe = abs(fract((wpos.x + wpos.z * 0.6 + wpos.y * 1.4) * 5.0) - 0.5) * 2.0;
		float hatch = smoothstep(lum * 1.5 - 0.12, lum * 1.5 + 0.12, stripe);
		ALBEDO = mix(vec3(0.8, 0.77, 0.7), vec3(0.11, 0.11, 0.17), hatch * 0.8);
	} else {
		ALBEDO = undrawn(ALBEDO, wpos, texture(noise_tex, wpos.xz * 0.21).r);
	}
	ROUGHNESS = rough;
	SPECULAR = shine;
	RIM = 0.25;
	RIM_TINT = 0.4;
}
