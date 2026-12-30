// Rilievo finto dalla sola "quota" di un disegno procedurale: la normale si piega dove la quota cambia (Mikkelsen 2010),
// cosi' lastre, assi e mattoni prendono la luce sugli spigoli senza un triangolo in piu'.

// Verso il sole, nel mondo: anche in ombra i bordi conservano un filo di chiaroscuro.
const vec3 KEY = vec3(-0.32, 0.77, 0.56);

vec3 relief(vec3 n, vec3 vpos, float h) {
	vec3 px = dFdx(vpos);
	vec3 py = dFdy(vpos);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	vec2 slope = clamp(vec2(dFdx(h), dFdy(h)), vec2(-0.008), vec2(0.008));   // ai bordi delle celle la quota salta: niente aghi di luce
	vec3 g = sign(det) * (slope.x * r1 + slope.y * r2);
	float most = 0.8 * abs(det);   // facce quasi di taglio: mai piu' storta di cosi'
	float len = length(g);
	return normalize(max(abs(det), 1e-9) * n - g * (len > most ? most / max(len, 1e-9) : 1.0));
}

// Da che parte cresce `q` sulla superficie (per superfici senza assi noti: gli arredi ruotati).
vec3 uphill(vec3 n, vec3 vpos, float q) {
	vec3 px = dFdx(vpos);
	vec3 py = dFdy(vpos);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	return sign(det) * (dFdx(q) * r1 + dFdy(q) * r2) / max(abs(det), 1e-9);
}

// Le parti nette (bordi di lastre, assi, mattoni) hanno invece una pendenza esatta, che non scaletta: `s` = quanto sale la
// quota lungo gli assi del disegno (sui piani x e z del mondo; sui muri il lato lungo e la verticale).
vec3 tilted(vec3 n, vec3 wn, vec2 s, mat4 view) {
	vec3 an = abs(wn);
	vec3 u = an.y > 0.6 || an.z >= an.x ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 v = an.y > 0.6 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	return normalize(n - (view * vec4(u * s.x + v * s.y, 0.0)).xyz);
}

// Pendenza ai bordi di una casella `size` in cui siamo a `f` dall'angolo: sale di `high` in `w` metri.
vec2 rim(vec2 f, vec2 size, float w, float high) {
	return (smoothstep(vec2(w), vec2(0.0), f) - smoothstep(vec2(w), vec2(0.0), size - f)) * high * 1.6 / w;
}

float relief_light(vec3 before, vec3 after, mat4 view) {
	return clamp(1.0 + 0.75 * dot(after - before, (view * vec4(KEY, 0.0)).xyz), 0.62, 1.4);
}

// Angoli: B = quanto muro c'e' attorno (0.5 su una parete dritta, di piu' negli angoli interni, di meno sugli spigoli).
float corner_shade(sampler2D ground, vec4 rect, vec3 pos, vec3 n) {
	float b = texture(ground, (pos.xz + n.xz * 0.05 - rect.xy) / rect.zw).b;
	return mix(1.0, 0.5, smoothstep(0.5, 0.8, b)) * mix(1.0, 1.14, smoothstep(0.42, 0.26, b));
}
