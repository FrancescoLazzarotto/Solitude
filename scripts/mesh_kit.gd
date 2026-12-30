extends RefCounted
## Piccolo costruttore di mesh procedurali "low poly": scatole smussate, tronchi di cono, sfere, ciuffi d'erba.
## Tutto finisce in UNA mesh con i colori nei vertici (una draw call per oggetto, qualunque sia il dettaglio).
## Il colore dei vertici moltiplica quello del materiale (vertex_color_use_as_albedo).

var _st := SurfaceTool.new()
var base := Transform3D.IDENTITY   ## posa applicata a tutto cio' che si aggiunge (per comporre piu' oggetti in una mesh)
var faces := 0
var crisp := false       ## spigoli vivi (cristalli, gemme): altrimenti le facce sfumano una nell'altra sullo smusso
var tint := Color.WHITE  ## moltiplica ogni colore (nei vertici: i colori oltre 1 non si perdono, vedi npc.gd)
var matters := false     ## arredi: nell'alfa del colore la materia (vedi MATTER), nelle UV la vena del legno; le legge furniture.gdshader
var planks := false      ## le prossime scatole di legno sono fatte d'assi accostate
var stave := 0.0         ## nei solidi torniti: quanto cambia la tinta da uno spicchio all'altro (doghe)
var round_kit := false   ## pezzi arrotondati e lisci (robot e nemici): le stesse chiamate, ma niente spigoli vivi


func _init(p_round := false) -> void:
	round_kit = p_round
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func mesh() -> ArrayMesh:
	return _st.commit()


const MATTER := {"wood": 0.9, "planks": 0.8, "stone": 0.7, "metal": 0.6}


## La materia si riconosce dalla tinta: i colori degli arredi sono pochi (furniture.gd).
func _stuff(col: Color) -> Color:
	if tint != Color.WHITE:
		col = Color(minf(1.0, col.r * tint.r), minf(1.0, col.g * tint.g), minf(1.0, col.b * tint.b), col.a)
	if not matters:
		return col
	var a := 1.0
	if col.h > 0.025 and col.h < 0.105 and col.s > 0.28 and col.v < 0.62:
		a = MATTER["planks"] if planks else MATTER["wood"]
	elif col.s < 0.2 and col.v < 0.36 or (col.h > 0.08 and col.h < 0.12 and col.s > 0.55):
		a = MATTER["metal"]
	elif col.s < 0.14 and col.v < 0.85:
		a = MATTER["stone"]
	return Color(col.r, col.g, col.b, a)


## Come `poly`, ma ogni vertice ha la sua normale (locale): lo smusso diventa uno spigolo tondo senza un triangolo in piu'.
func _soft_poly(pts: PackedVector3Array, nrm: PackedVector3Array, uvs: PackedVector2Array, xf: Transform3D, col: Color) -> void:
	faces += 1
	var out := nrm[0] + nrm[1] + nrm[2]
	var flip := (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(out) > 0.0
	for i in range(1, pts.size() - 1):
		for k: int in ([0, i + 1, i] if flip else [0, i, i + 1]):
			_st.set_normal((xf.basis * nrm[k]).normalized())
			_st.set_color(col)
			_st.set_uv(uvs[k])
			_st.add_vertex(xf * pts[k])


## Poligono convesso piano, orientato verso l'esterno rispetto a `center` (coordinate locali, prima di `xf`).
func poly(pts: PackedVector3Array, center: Vector3, xf: Transform3D, col: Color) -> void:
	var n := (pts[1] - pts[0]).cross(pts[2] - pts[0])
	if n.length_squared() < 1e-12:
		return
	xf = base * xf
	faces += 1
	n = n.normalized()
	if n.dot(pts[0] - center) < 0.0:
		n = -n
		pts.reverse()
	var wn := (xf.basis * n).normalized()
	for i in range(1, pts.size() - 1):
		# In Godot la faccia frontale e' in senso orario: ordine rovesciato rispetto alla normale.
		for p: Vector3 in [pts[0], pts[i + 1], pts[i]]:
			_st.set_normal(wn)
			_st.set_color(_stuff(col))
			_st.set_uv(Vector2(p.x, p.z))
			_st.add_vertex(xf * p)


## Scatola con gli spigoli smussati di `c` metri (gli spigoli prendono luce: e' cio' che toglie l'aspetto "cubo").
func box(size: Vector3, c: float, pos := Vector3.ZERO, col := Color.WHITE, basis := Basis.IDENTITY) -> void:
	if round_kit:
		_round_box(size, c, pos, col, basis)
		return
	if not crisp and c > 0.0:
		_soft_box(size, c, pos, col, basis)
		return
	var xf := Transform3D(basis, pos)
	var h := size * 0.5
	c = clampf(c, 0.0, minf(h.x, minf(h.y, h.z)) * 0.95)
	var i := h - Vector3(c, c, c)
	for a in range(3):
		var b := (a + 1) % 3
		var d := (a + 2) % 3
		for sa: float in [-1.0, 1.0]:
			var face := PackedVector3Array()
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[a] = sa * h[a]
				p[b] = s.x * i[b]
				p[d] = s.y * i[d]
				face.append(p)
			poly(face, Vector3.ZERO, xf, col)
			if c <= 0.0:
				continue
			for sb: float in [-1.0, 1.0]:   # smusso tra la faccia a e la faccia b, lungo d
				var p0 := Vector3.ZERO
				p0[a] = sa * h[a]
				p0[b] = sb * i[b]
				var p1 := Vector3.ZERO
				p1[a] = sa * i[a]
				p1[b] = sb * h[b]
				var lo := Vector3.ZERO
				lo[d] = -i[d]
				poly(PackedVector3Array([p0 + lo, p1 + lo, p1 - lo, p0 - lo]), Vector3.ZERO, xf, col)
	if c > 0.0:
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					poly(PackedVector3Array([
						Vector3(sx * h.x, sy * i.y, sz * i.z), Vector3(sx * i.x, sy * h.y, sz * i.z), Vector3(sx * i.x, sy * i.y, sz * h.z)
					]), Vector3.ZERO, xf, col)


## La scatola di sempre, stessi 44 triangoli: le normali girano sullo smusso, che e' anche piu' chiaro (l'usura sta li').
func _soft_box(size: Vector3, c: float, pos: Vector3, col: Color, basis: Basis) -> void:
	var xf := base * Transform3D(basis, pos)
	var h := size * 0.5
	c = clampf(c * 1.25, 0.0, minf(h.x, minf(h.y, h.z)) * 0.9)
	var i := h - Vector3(c, c, c)
	var tone := _stuff(col)
	var worn := Color(minf(1.0, tone.r * 1.14 + 0.012), minf(1.0, tone.g * 1.14 + 0.012), minf(1.0, tone.b * 1.14 + 0.012), tone.a)
	var along := size.max_axis_index()   # la vena corre lungo il lato piu' lungo
	var off := Vector2(pos.x * 3.7 + pos.y * 5.1, pos.z * 4.3 + pos.y * 2.9)
	var uv := func(p: Vector3, a: int) -> Vector2:
		if a == along:
			return Vector2(p[(a + 1) % 3] * 0.3, p[(a + 2) % 3]) + off   # la testa dell'asse
		return Vector2(p[along], p[3 - a - along]) + off
	for a in range(3):
		var b := (a + 1) % 3
		var d := (a + 2) % 3
		for sa: float in [-1.0, 1.0]:
			var na := Vector3.ZERO
			na[a] = sa
			var pts := PackedVector3Array()
			var uvs := PackedVector2Array()
			for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[a] = sa * h[a]
				p[b] = s.x * i[b]
				p[d] = s.y * i[d]
				pts.append(p)
				uvs.append(uv.call(p, a))
			_soft_poly(pts, PackedVector3Array([na, na, na, na]), uvs, xf, tone)
			for sb: float in [-1.0, 1.0]:
				var nb := Vector3.ZERO
				nb[b] = sb
				var p0 := Vector3.ZERO
				p0[a] = sa * h[a]
				p0[b] = sb * i[b]
				var p1 := Vector3.ZERO
				p1[a] = sa * i[a]
				p1[b] = sb * h[b]
				var lo := Vector3.ZERO
				lo[d] = -i[d]
				_soft_poly(PackedVector3Array([p0 + lo, p1 + lo, p1 - lo, p0 - lo]), PackedVector3Array([na, nb, nb, na]),
					PackedVector2Array([uv.call(p0 + lo, a), uv.call(p1 + lo, a), uv.call(p1 - lo, a), uv.call(p0 - lo, a)]), xf, worn)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_soft_poly(PackedVector3Array([Vector3(sx * h.x, sy * i.y, sz * i.z), Vector3(sx * i.x, sy * h.y, sz * i.z), Vector3(sx * i.x, sy * i.y, sz * h.z)]),
					PackedVector3Array([Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)]), PackedVector2Array([off, off, off]), xf, worn)


## Tronco di cono (o cono, con r1 = 0) con `sides` lati, asse Y locale, da y=0 a y=height.
func frustum(r0: float, r1: float, height: float, sides: int, pos := Vector3.ZERO, col := Color.WHITE, basis := Basis.IDENTITY) -> void:
	if round_kit:
		_round_frustum(r0, r1, height, sides, pos, col, basis)
		return
	if not crisp and sides >= 6:
		_soft_frustum(r0, r1, height, sides, pos, col, basis)
		return
	var xf := Transform3D(basis, pos)
	var mid := Vector3(0, height * 0.5, 0)
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for i in range(sides):
		var a := TAU * (float(i) + 0.5) / float(sides)
		var d := Vector3(cos(a), 0.0, sin(a))
		bottom.append(d * r0)
		top.append(d * r1 + Vector3(0, height, 0))
	for i in range(sides):
		var j := (i + 1) % sides
		if r1 <= 0.0001:
			poly(PackedVector3Array([bottom[i], bottom[j], top[i]]), mid, xf, col)
		elif r0 <= 0.0001:
			poly(PackedVector3Array([bottom[i], top[j], top[i]]), mid, xf, col)
		else:
			poly(PackedVector3Array([bottom[i], bottom[j], top[j], top[i]]), mid, xf, col)
	if r0 > 0.0001:
		poly(bottom, mid, xf, col)
	if r1 > 0.0001:
		poly(top, mid, xf, col)


## Tornito: tondo davvero, col bordo appena smussato.
func _soft_frustum(r0: float, r1: float, height: float, sides: int, pos: Vector3, col: Color, basis: Basis) -> void:
	var big := maxf(r0, r1)
	var prof := PackedVector2Array([Vector2.ZERO])
	if big < 0.09 or height < 0.03:
		prof.append_array([Vector2(r0 * 0.97, 0.0), Vector2(r0, height * 0.06), Vector2(r1, height * 0.94), Vector2(r1 * 0.97, height)])
	else:
		var lip := minf(0.035, minf(height * 0.25, big * 0.2))
		var k := lip / height
		if r0 > lip:
			prof.append_array([Vector2(r0 - lip, 0.0), Vector2(r0 - lip * 0.25, lip * 0.25)])
		prof.append(Vector2(lerpf(r0, r1, k), lip))
		prof.append(Vector2(lerpf(r0, r1, 1.0 - k), height - lip))
		if r1 > lip:
			prof.append_array([Vector2(r1 - lip * 0.25, height - lip * 0.25), Vector2(r1 - lip, height)])
	prof.append(Vector2(0.0, height))
	lathe(prof, maxi(sides, 20 if big > 0.5 else (14 if big > 0.2 else (10 if big > 0.08 else 7))), pos, col, col, basis)


## Un masso: una palla tagliata da piani a caso, coi tagli smussati. `moss` = quanto verde sta sulle facce che guardano in su.
func boulder(r: float, pos: Vector3, col: Color, seed_value: int, tall := 1.0, moss := 0.0, moss_col := Color(0.36, 0.48, 0.24)) -> void:
	const RINGS := 11
	const SIDES := 16
	faces += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cuts: Array[Plane] = [Plane(Vector3(rng.randf_range(-0.25, 0.25), 1.0, rng.randf_range(-0.25, 0.25)).normalized(), rng.randf_range(0.66, 0.86))]
	for i in range(8):
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 8.0
		cuts.append(Plane(Vector3(cos(a), rng.randf_range(-0.1, 0.75), sin(a)).normalized(), rng.randf_range(0.62, 0.9)))
	var squash := Vector3(rng.randf_range(0.9, 1.15), tall, rng.randf_range(0.85, 1.05))
	var xf := base * Transform3D(Basis(Vector3.UP, rng.randf() * TAU), pos)
	var pts: Array[Vector3] = []
	for j in range(RINGS + 1):
		var t := lerpf(-0.32, 0.5, float(j) / RINGS) * PI
		for i in range(SIDES):
			var a := TAU * i / SIDES
			var p := Vector3(cos(t) * cos(a), sin(t), cos(t) * sin(a))
			for c: Plane in cuts:
				var over := c.distance_to(p)
				if over > 0.0:
					p -= c.normal * over * 0.94
			pts.append(Vector3(p.x, p.y + 0.55, p.z) * squash * r)
	var nrm: Array[Vector3] = []
	nrm.resize(pts.size())
	nrm.fill(Vector3.ZERO)
	var tris := PackedInt32Array()
	for j in range(RINGS):
		for i in range(SIDES):
			var k := (i + 1) % SIDES
			var q := [j * SIDES + i, j * SIDES + k, (j + 1) * SIDES + k, (j + 1) * SIDES + i]
			for t: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				var n := (pts[t[2]] - pts[t[0]]).cross(pts[t[1]] - pts[t[0]])
				if n.length_squared() < 1e-14:
					continue
				for v: int in t:
					nrm[v] += n
					tris.append(v)
	var tone := _stuff(col)
	for v: int in tris:
		var n := nrm[v].normalized() if nrm[v].length_squared() > 1e-12 else Vector3.UP
		var k := lerpf(0.6, 1.08, smoothstep(0.0, r * 0.9, pts[v].y))
		var c := Color(tone.r * k, tone.g * k, tone.b * k, tone.a)
		if moss > 0.0:
			var wet := moss * smoothstep(0.72, 0.95, n.y + 0.12 * sin(pts[v].x * 9.0 / r + seed_value) + 0.1 * sin(pts[v].z * 11.0 / r))
			c = Color(lerpf(c.r, moss_col.r, wet), lerpf(c.g, moss_col.g, wet), lerpf(c.b, moss_col.b, wet), c.a)
		_st.set_normal((xf.basis * n).normalized())
		_st.set_color(c)
		_st.set_uv(Vector2(pts[v].x, pts[v].z))
		_st.add_vertex(xf * pts[v])


## Piu' scuro verso terra: un'ombra di contatto finta, dipinta nei vertici.
static func _grounded(col: Color, y: float) -> Color:
	var k := lerpf(0.66, 1.06, smoothstep(0.0, 0.95, y))
	return Color(col.r * k, col.g * k, col.b * k, col.a)


## Scatola con spigoli e angoli tondi: un cubo "gonfiato" in cui ogni ottavo di sfera sta in un angolo.
func _round_box(size: Vector3, c: float, pos: Vector3, col: Color, basis: Basis) -> void:
	var h := size * 0.5
	var least := minf(h.x, minf(h.y, h.z))
	c = clampf(maxf(c * 1.7, least * 0.5), 0.0, least * 0.98)
	var inner := h - Vector3(c, c, c)
	var xf := base * Transform3D(basis, pos)
	faces += 1
	var ts: Array = [[-1.0, -1.0], [0.0, -1.0], [0.0, 1.0], [1.0, 1.0]]
	if c > 0.08:
		ts = [[-1.0, -1.0], [-0.42, -1.0], [0.0, -1.0], [0.0, 1.0], [0.42, 1.0], [1.0, 1.0]]
	var m := ts.size()
	for a in range(3):
		var b := (a + 1) % 3
		var d := (a + 2) % 3
		for sa: float in [-1.0, 1.0]:
			var ps := PackedVector3Array()
			var ns := PackedVector3Array()
			for u: Array in ts:
				for v: Array in ts:
					var dir := Vector3.ZERO
					dir[a] = sa
					dir[b] = u[0]
					dir[d] = v[0]
					dir = dir.normalized()
					var at := dir * c
					at[a] += sa * inner[a]
					at[b] += float(u[1]) * inner[b]
					at[d] += float(v[1]) * inner[d]
					ps.append(xf * at)
					ns.append((xf.basis * dir).normalized())
			for i in range(m - 1):
				for j in range(m - 1):
					var q := [i * m + j, (i + 1) * m + j, (i + 1) * m + j + 1, i * m + j + 1]
					for t: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
						if (ps[t[1]] - ps[t[0]]).cross(ps[t[2]] - ps[t[0]]).dot(ns[t[0]]) > 0.0:
							t = [t[0], t[2], t[1]]
						for k: int in t:
							_st.set_normal(ns[k])
							_st.set_uv(Vector2.ZERO)
							_st.set_color(_grounded(col, ps[k].y))
							_st.add_vertex(ps[k])


## Tronco di cono tornito: bordi stondati, punte smussate.
func _round_frustum(r0: float, r1: float, height: float, sides: int, pos: Vector3, col: Color, basis: Basis) -> void:
	var big := maxf(r0, r1)
	var lip := minf(minf(0.07, height * 0.32), big * 0.35)
	var prof := PackedVector2Array()
	var a0 := maxf(r0, big * 0.12)
	var a1 := maxf(r1, big * 0.12)
	prof.append(Vector2(0, 0))
	prof.append(Vector2(maxf(0.0, a0 - lip), 0))
	prof.append(Vector2(a0 - lip * 0.25, lip * 0.3))
	prof.append(Vector2(lerpf(a0, a1, lip / height), lip))
	prof.append(Vector2(lerpf(a0, a1, 1.0 - lip / height), height - lip))
	prof.append(Vector2(a1 - minf(lip, a1) * 0.25, height - lip * 0.3))
	prof.append(Vector2(maxf(0.0, a1 - lip), height))
	prof.append(Vector2(0, height))
	lathe(prof, 16 if big > 0.25 else (10 if big > 0.08 else 6), pos, col, col, basis)


## Scheggia di cristallo: prisma esagonale che si allarga appena e finisce a punta.
func shard(r: float, height: float, pos := Vector3.ZERO, col := Color.WHITE, basis := Basis.IDENTITY) -> void:
	var body := height * 0.7
	var was := crisp
	crisp = true
	frustum(r * 0.8, r, body, 6, pos, col, basis)
	frustum(r, 0.0, height - body, 6, pos + basis * Vector3(0, body, 0), col, basis)
	crisp = was


## Ciuffo di foglie: lame piegate verso l'esterno. Colore del vertice: r = altezza (0 base, 1 punta), per vento e sfumatura.
func tuft(blades: int, height: float, spread: float, width: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in range(blades):
		var a := TAU * float(i) / float(blades) + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x)
		var h := height * rng.randf_range(0.65, 1.1)
		var s := spread * rng.randf_range(0.5, 1.15)
		var base := out * 0.05
		var mid := out * s * 0.45 + Vector3(0, h * 0.65, 0)
		var tip := out * s + Vector3(0, h, 0)
		var w := width * rng.randf_range(0.8, 1.2)
		var quad := [base - side * w * 0.35, base + side * w * 0.35, mid + side * w * 0.5, mid - side * w * 0.5]
		var ks := [0.0, 0.0, 0.65, 0.65]
		# La normale punta in su (e un poco in fuori): la luce resta morbida, senza lame nere.
		var n := (Vector3.UP + out * 0.5).normalized()
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			for k: int in t:
				_leaf_vertex(quad[k], ks[k], n)
		_leaf_vertex(quad[3], 0.65, n)
		_leaf_vertex(quad[2], 0.65, n)
		_leaf_vertex(tip, 1.0, n)


func _leaf_vertex(p: Vector3, k: float, n: Vector3) -> void:
	_st.set_normal(n)
	_st.set_uv(Vector2.ZERO)
	_st.set_color(Color(k, k, k))
	_st.add_vertex(p)


## Solido di rotazione con normali morbide: `profile` = punti (raggio, quota) dal basso in alto. `lo`/`hi` = colore in basso e in alto.
## `wobble` gonfia e sgonfia la superficie (chiome, cespugli); `squash` schiaccia in z.
func lathe(profile: PackedVector2Array, sides: int, pos := Vector3.ZERO, lo := Color.WHITE, hi := Color.WHITE, basis := Basis.IDENTITY, wobble := 0.0, seed_value := 0, squash := 1.0) -> void:
	var xf := base * Transform3D(basis, pos)
	faces += 1
	var pts: Array[Vector3] = []
	var y0 := profile[0].y
	var span := maxf(0.001, profile[profile.size() - 1].y - y0)
	var ph := float(seed_value % 97) * 1.7
	for r in range(profile.size()):
		for i in range(sides):
			var a := TAU * i / float(sides)
			var k := 1.0 + wobble * (sin(a * 3.0 + ph + profile[r].y * 5.0) * 0.6 + sin(a * 5.0 - ph * 1.3 + profile[r].y * 9.0) * 0.4)
			pts.append(Vector3(cos(a) * profile[r].x * k, profile[r].y, sin(a) * profile[r].x * k * squash))
	var nrm: Array[Vector3] = []
	nrm.resize(pts.size())
	nrm.fill(Vector3.ZERO)
	var tris := PackedInt32Array()
	var slice := PackedInt32Array()   # a quale spicchio appartiene ogni vertice
	for r in range(profile.size() - 1):
		for i in range(sides):
			var j := (i + 1) % sides
			var q := [r * sides + i, r * sides + j, (r + 1) * sides + j, (r + 1) * sides + i]
			for t: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				var n := (pts[t[2]] - pts[t[0]]).cross(pts[t[1]] - pts[t[0]])
				if n.length_squared() < 1e-14:
					continue
				for v: int in t:
					nrm[v] += n
					tris.append(v)
					slice.append(i)
	for at in range(tris.size()):
		var i := tris[at]
		var p := pts[i]
		var n := nrm[i].normalized() if nrm[i].length_squared() > 1e-12 else Vector3.UP
		_st.set_normal((xf.basis * n).normalized())
		var tone := lo.lerp(hi, clampf((p.y - y0) / span, 0.0, 1.0))
		if stave > 0.0:
			var k := 1.0 + stave * (fposmod(sin(slice[at] * 12.9 + ph) * 437.5, 1.0) * 2.0 - 1.0)
			tone = Color(tone.r * k, tone.g * k, tone.b * k, tone.a)
		_st.set_color(_grounded(tone, (xf * p).y) if round_kit else _stuff(tone))
		var turn := i % sides
		if turn == 0 and slice[at] == sides - 1:
			turn = sides   # l'ultimo spicchio non torna indietro
		_st.set_uv(Vector2(p.y, TAU * 0.3 * turn / sides))
		_st.add_vertex(xf * p)


## Palla morbida (chioma, cespuglio, testa), schiacciata di `flat` in altezza.
func blob(r: float, pos := Vector3.ZERO, lo := Color.WHITE, hi := Color.WHITE, flat := 1.0, wobble := 0.0, seed_value := 0, sides := 10) -> void:
	var prof := PackedVector2Array()
	for i in range(7):
		var a := -PI * 0.5 + PI * i / 6.0
		prof.append(Vector2(maxf(0.0, cos(a)) * r, sin(a) * r * flat))
	lathe(prof, sides, pos, lo, hi, Basis.IDENTITY, wobble, seed_value)


## Triangolo con le sue normali, orientato verso di esse.
func smooth_tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color) -> void:
	var v := [[a, na], [b, nb], [c, nc]]
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		v = [v[0], v[2], v[1]]
	for q: Array in v:
		_st.set_normal(q[1])
		_st.set_uv(Vector2.ZERO)
		_st.set_color(col)
		_st.add_vertex(q[0])
