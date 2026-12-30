shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Il mare dell'Arcipelago: un piano che segue il robot. Verso le isole (rettangoli in `isles`, i piu' vicini) il fondo sale:
// si vede la sabbia, poi la risacca, un orlo irregolare che va e viene.

#include "res://shaders/meadow.gdshaderinc"

#include "res://shaders/drawn.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.05, 0.16, 0.24);
uniform vec3 shallow : source_color = vec3(0.13, 0.46, 0.5);
uniform vec3 bed : source_color = vec3(0.62, 0.66, 0.5);      // la sabbia vista attraverso un palmo d'acqua
uniform vec3 light : source_color = vec3(1.0, 0.86, 0.7);
uniform float blank = 0.0;      // vicino al Bianco il mare perde colore
uniform vec4 isles[8];          // x0, z0, x1, z1
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float a = texture(noise_tex, p * 0.031 + vec2(TIME * 0.011, TIME * 0.007)).r;
	float b = texture(noise_tex, p * 0.058 + vec2(-TIME * 0.013, TIME * 0.009) + a * 0.11).r;
	float still = texture(noise_tex, p * 0.037 + 0.21).r;   // la forma del fondale non si muove
	float fine = texture(noise_tex, p * 0.13 + vec2(TIME * 0.008, -TIME * 0.006)).r;
	// Distanza dalla costa piu' vicina; le isole vicine si fondono (minimo morbido) e non lasciano pieghe.
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 c = (isles[i].xy + isles[i].zw) * 0.5;
		vec2 q = abs(p - c) - (isles[i].zw - isles[i].xy) * 0.5;
		sum += exp(-2.2 * (length(max(q, 0.0)) + min(max(q.x, q.y), 0.0)));
	}
	float shore = -log(max(sum, 1e-6)) / 2.2 - 0.42;   // la costa sporge dal rettangolo dell'isola (isle_art.gd)
	float reach = shore + (still - 0.5) * 2.0;
	vec3 col = mix(deep, shallow, (1.0 - smoothstep(0.4, 6.5, reach)) * 0.85 + 0.16 * smoothstep(0.35, 0.8, a));
	float ledge = 1.0 - smoothstep(0.1, 1.9, reach);
	col = mix(col, bed * mix(0.82, 1.06, fine), ledge * 0.55);
	// La rete di luce sul fondo basso; al largo solo qualche cresta.
	float web = 1.0 - smoothstep(0.0, 0.05, abs(a - b));
	col += light * web * mix(0.035, 0.16, 1.0 - smoothstep(0.6, 4.5, reach));
	col += light * smoothstep(0.7, 0.86, b) * smoothstep(0.55, 0.8, a) * 0.1;   // luccichio
	// Risacca: l'orlo respira, si sfrangia, e lascia un velo dietro di se'.
	float tide = 0.3 + 0.26 * sin(TIME * 0.8 + still * 9.0);
	float fray = (fine - 0.5) * 0.7 + (b - 0.5) * 0.4;
	float edge = shore - tide + fray;
	float foam = (1.0 - smoothstep(0.0, 0.1, abs(edge))) * smoothstep(0.3, 0.5, fine + 0.12);
	foam = max(foam, (1.0 - smoothstep(0.02, 0.2, shore + fray * 0.35)) * 0.9);
	foam = max(foam, 0.3 * (1.0 - smoothstep(-0.25, 0.05, edge)) * smoothstep(0.46, 0.56, b));
	float far_wave = shore - 1.7 - 0.5 * sin(TIME * 0.45 + still * 7.0) + fray * 1.2;   // un'onda che arriva, spezzata
	foam = max(foam, (1.0 - smoothstep(0.0, 0.07, abs(far_wave))) * smoothstep(0.55, 0.68, still) * 0.55);
	foam *= smoothstep(-0.4, -0.08, shore);   // sotto i pontili l'acqua resta acqua
	col = mix(col, vec3(0.9, 0.95, 0.93), clamp(foam, 0.0, 1.0) * 0.9);
	col *= cloud_shade(noise_tex, wpos, TIME);
	float grey = dot(col, vec3(0.3, 0.6, 0.1));
	col = mix(col, vec3(0.72, 0.73, 0.76) + (grey - 0.3) * 0.35, blank);
	ALBEDO = undrawn(col, wpos, texture(noise_tex, wpos.xz * 0.21).r);
}
