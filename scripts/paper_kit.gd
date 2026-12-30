extends RefCounted
## Pezzi di carta: sagome da libro pop-up, facce piegate, nastri d'inchiostro.

static var _card: StandardMaterial3D


## Carta colorata nei vertici, visibile da entrambi i lati.
static func card_material() -> StandardMaterial3D:
	if _card == null:
		_card = StandardMaterial3D.new()
		_card.vertex_color_use_as_albedo = true
		_card.vertex_color_is_srgb = true
		_card.cull_mode = BaseMaterial3D.CULL_DISABLED
		_card.roughness = 0.9
	return _card


## Poligoni convessi con spigoli vivi.
static func facets(faces: Array, cols: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in range(faces.size()):
		var pts: Array = faces[f]
		var n: Vector3 = -((pts[1] - pts[0]) as Vector3).cross(pts[2] - pts[0]).normalized()
		if n.y < 0.0:
			n = -n
		for i in range(1, pts.size() - 1):
			for k: int in [0, i, i + 1]:
				st.set_normal(n)
				st.set_color(cols[f])
				st.add_vertex(pts[k])
	return st.commit()


## Una sagoma in piedi: il colore davanti e dietro, un filo di bianco tutto intorno (la carta tagliata con le forbici).
static func cutout(st: SurfaceTool, pts: PackedVector2Array, col: Color, xf: Transform3D, border := 0.05) -> void:
	var rim: Array = Geometry2D.offset_polygon(pts, border)
	if not rim.is_empty():
		_flat(st, rim[0], Color(0.96, 0.94, 0.87), xf, 0.0)
	_flat(st, pts, col, xf, 0.012)
	_flat(st, pts, col, xf, -0.012)


static func _flat(st: SurfaceTool, pts: PackedVector2Array, col: Color, xf: Transform3D, z: float) -> void:
	var idx := Geometry2D.triangulate_polygon(pts)
	var top := 0.01
	for p: Vector2 in pts:
		top = maxf(top, p.y)
	var n := (xf.basis * Vector3(0, 0.55, 1.0)).normalized()
	for i: int in idx:
		st.set_normal(n)
		st.set_color(col * lerpf(0.8, 1.1, clampf(pts[i].y / top, 0.0, 1.0)))
		st.add_vertex(xf * Vector3(pts[i].x, maxf(0.0, pts[i].y), z))


## Sagome gia' pronte: due fogli incrociati, come nei libri che si aprono.
static func popup(st: SurfaceTool, kind: String, pos: Vector3, s: float) -> void:
	var yaws: Array = [PI * 0.25, -PI * 0.25]
	match kind:
		"pine":
			for y: float in yaws:
				var xf := Transform3D(Basis(Vector3.UP, y), pos)
				cutout(st, _pts([[-0.09, 0], [0.09, 0], [0.09, 0.4], [-0.09, 0.4]], s), Color(0.5, 0.34, 0.24), xf, 0.02)
				cutout(st, _pts([[-0.62, 0.35], [0.62, 0.35], [0.34, 0.85], [0.48, 0.85], [0.22, 1.35], [0.32, 1.35], [0, 1.95], [-0.32, 1.35], [-0.22, 1.35], [-0.48, 0.85], [-0.34, 0.85]], s), Color(0.3, 0.52, 0.42), xf)
		"hill":
			for y: float in [-PI * 0.25, -PI * 0.25 + 0.5]:
				var arc := PackedVector2Array()
				for i in range(11):
					var a := PI * i / 10.0
					arc.append(Vector2(cos(a) * 1.1, sin(a) * (0.75 if y < -0.5 else 0.5) + 0.02) * s)
				cutout(st, arc, Color(0.5, 0.6, 0.42) if y < -0.5 else Color(0.68, 0.72, 0.44), Transform3D(Basis(Vector3.UP, y), pos + (Vector3(-0.25, 0, 0.35) if y > -0.5 else Vector3.ZERO)))
		"house":
			for y: float in yaws:
				var xf := Transform3D(Basis(Vector3.UP, y), pos)
				cutout(st, _pts([[-0.55, 0], [0.55, 0], [0.55, 0.85], [0, 0.85], [-0.55, 0.85]], s), Color(0.93, 0.85, 0.66), xf)
				cutout(st, _pts([[-0.75, 0.82], [0.75, 0.82], [0, 1.55]], s), Color(0.78, 0.38, 0.3), xf)
				for z: float in [0.03, -0.03]:
					_flat(st, _pts([[-0.13, 0], [0.13, 0], [0.13, 0.45], [-0.13, 0.45]], s), Color(0.36, 0.28, 0.3), xf, z)
		"flag":
			var xf := Transform3D(Basis(Vector3.UP, -PI * 0.25), pos)
			cutout(st, _pts([[-0.03, 0], [0.03, 0], [0.03, 1.9], [-0.03, 1.9]], s), Color(0.4, 0.34, 0.36), xf, 0.01)
			cutout(st, _pts([[0.03, 1.3], [0.75, 1.58], [0.03, 1.88]], s), Color(0.86, 0.4, 0.32), xf)


static func _pts(list: Array, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in list:
		out.append(Vector2(p[0], p[1]) * s)
	return out


## Nastro piatto lungo una linea (disegni a terra). I punti fuori da [x0, x1] vengono tolti: e' cosi' che un disegno resta a meta'.
static func ribbon(st: SurfaceTool, line: PackedVector2Array, width: float, x0: float, x1: float, y := 0.02) -> void:
	for i in range(line.size() - 1):
		var a := line[i]
		var b := line[i + 1]
		if minf(a.x, b.x) < x0 - 0.001 or maxf(a.x, b.x) > x1 + 0.001:
			continue
		var side := (b - a).normalized().orthogonal() * width * 0.5
		var q := [a - side, a + side, b + side, b - side]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_color(Color.WHITE)
			st.add_vertex(Vector3(clampf(q[k].x, x0, x1), y, q[k].y))


## Le linee di un disegno centrato nell'origine.
static func figure(kind: String, r: float) -> Array:
	var out: Array = []
	var ring := func(rad: float) -> PackedVector2Array:
		var p := PackedVector2Array()
		for i in range(49):
			p.append(Vector2.from_angle(PI * 0.5 + TAU * i / 48.0) * rad)
		return p
	out.append(ring.call(r))
	if kind == "star":
		var star := PackedVector2Array()
		for i in range(17):
			star.append(Vector2.from_angle(PI * 0.5 + TAU * i / 16.0) * (r * 0.86 if i % 2 == 0 else r * 0.36))
		out.append(_fine(star))
	else:
		out.append(ring.call(r * 0.72))
		out.append(_fine(PackedVector2Array([Vector2(0, r * 0.72), Vector2(r * 0.4, 0), Vector2(0, -r * 0.72), Vector2(-r * 0.4, 0), Vector2(0, r * 0.72)])))
	return out


static func _fine(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(line.size() - 1):
		for k in range(6):
			out.append(line[i].lerp(line[i + 1], k / 6.0))
	out.append(line[line.size() - 1])
	return out
