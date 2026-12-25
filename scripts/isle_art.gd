extends RefCounted
## L'aspetto delle isole (solo visivo: fisica e validatore vedono ancora le scatole del livello).
## Al caricamento: 1) una mappa del suolo con le ombre di contatto e i sentieri, 2) coste irregolari attorno a ogni isola,
## 3) prato fitto, cespugli e fiori, un MultiMesh per isola. Nulla si calcola durante il gioco.

const MeshKit := preload("res://scripts/mesh_kit.gd")
const GrassShader := preload("res://shaders/grass.gdshader")
const RECT := Rect2(-32.0, 144.0, 64.0, 92.0)   # x, z del mondo coperto dalla mappa
const PPM := 6.0                                  # punti per metro
const GREEN := ["grass", "moor"]
const COAST := ["grass", "moor", "sand", "salt", "pale"]
const PETALS := [Color(0.98, 0.94, 0.86), Color(1.0, 0.78, 0.32), Color(0.78, 0.62, 0.98), Color(1.0, 0.55, 0.5)]

var ground: ImageTexture
var nodes: Array[MultiMeshInstance3D] = []   ## chi va piegato quando passa il robot
var _w := int(RECT.size.x * PPM)
var _h := int(RECT.size.y * PPM)
var _px := PackedByteArray()
var _noise := FastNoiseLite.new()


func _init() -> void:
	_px.resize(_w * _h * 2)
	_noise.seed = 7
	_noise.frequency = 0.16


## `level` = dati del livello; `things` = [posizione, raggio] delle cose posate a terra che non hanno un solido (santuari, forzieri).
func bake(level: Dictionary, things: Array) -> void:
	for sd: Dictionary in level["solids"]:
		if str(sd["mat"]) not in ["prop", "rock"] or float(sd["min"][2]) < RECT.position.y or float(sd["max"][1]) < 0.15:
			continue
		_stamp(0, Vector2(sd["min"][0], sd["min"][2]), Vector2(sd["max"][0], sd["max"][2]), 0.0, 0.75, 0.85)
	for t: Array in things:
		var p := Vector2(t[0].x, t[0].z)
		if p.y > RECT.position.y:
			_stamp(0, p, p, float(t[1]), 0.6, 0.8)
	for way: Array in level.get("paths", []):
		for i in range(way.size() - 1):
			_segment(Vector2(way[i][0], way[i][1]), Vector2(way[i + 1][0], way[i + 1][1]), 0.55)
	ground = ImageTexture.create_from_image(Image.create_from_data(_w, _h, false, Image.FORMAT_RG8, _px))


## Sfuma nel canale `ch` attorno al rettangolo lo-hi (raggio `r` di pieno, `soft` metri di sfumatura).
func _stamp(ch: int, lo: Vector2, hi: Vector2, r: float, soft: float, top: float) -> void:
	var m := r + soft
	for iz in range(maxi(0, int((lo.y - m - RECT.position.y) * PPM)), mini(_h, int((hi.y + m - RECT.position.y) * PPM) + 1)):
		for ix in range(maxi(0, int((lo.x - m - RECT.position.x) * PPM)), mini(_w, int((hi.x + m - RECT.position.x) * PPM) + 1)):
			var p := RECT.position + Vector2(ix + 0.5, iz + 0.5) / PPM
			var d := Vector2(maxf(maxf(lo.x - p.x, p.x - hi.x), 0.0), maxf(maxf(lo.y - p.y, p.y - hi.y), 0.0)).length()
			var k := 1.0 - clampf((d - r) / soft, 0.0, 1.0)
			_put(ch, ix, iz, k * k * top)


func _segment(a: Vector2, b: Vector2, r: float) -> void:
	var lo := a.min(b)
	var hi := a.max(b)
	var m := r + 0.7
	for iz in range(maxi(0, int((lo.y - m - RECT.position.y) * PPM)), mini(_h, int((hi.y + m - RECT.position.y) * PPM) + 1)):
		for ix in range(maxi(0, int((lo.x - m - RECT.position.x) * PPM)), mini(_w, int((hi.x + m - RECT.position.x) * PPM) + 1)):
			var p := RECT.position + Vector2(ix + 0.5, iz + 0.5) / PPM
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
			_put(1, ix, iz, 1.0 - clampf((d - r + 0.35) / 0.7, 0.0, 1.0))


func _put(ch: int, ix: int, iz: int, v: float) -> void:
	var i := (iz * _w + ix) * 2 + ch
	_px[i] = maxi(_px[i], int(clampf(v, 0.0, 1.0) * 255.0))


func _read(ch: int, x: float, z: float) -> float:
	var ix := int((x - RECT.position.x) * PPM)
	var iz := int((z - RECT.position.y) * PPM)
	if ix < 0 or iz < 0 or ix >= _w or iz >= _h:
		return 0.0
	return _px[(iz * _w + ix) * 2 + ch] / 255.0


func setup(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("ground_map", ground)
	mat.set_shader_parameter("ground_rect", Vector4(RECT.position.x, RECT.position.y, RECT.size.x, RECT.size.y))


## `clear` = rettangoli da lasciare puliti (enigmi); `calm` = centri dei guardiani: li' i segni a terra devono vedersi.
func dress(parent: Node3D, level: Dictionary, mats: Dictionary, noise: Texture2D, paint: Material, clear: Array[Rect2], calm: Array[Vector2]) -> void:
	for sd: Dictionary in level["solids"]:
		if not str(sd["id"]).begins_with("city_visle") or str(sd["mat"]) not in COAST:
			continue
		var lo := Vector2(sd["min"][0], sd["min"][2])
		var hi := Vector2(sd["max"][0], sd["max"][2])
		var key := str(sd["mat"])
		var coast := MeshInstance3D.new()
		coast.name = "Coast_" + str(sd["id"])
		coast.mesh = _coast(lo, hi)
		coast.material_override = mats[key]
		parent.add_child(coast)
		if key in GREEN:
			_plant(parent, lo, hi, key, level, noise, paint, clear, calm)


## Il giro dell'isola: angoli tondi, bordo che scende morbido, roccia che sporge e rientra.
func _coast(lo: Vector2, hi: Vector2) -> ArrayMesh:
	var ring: Array = []   # [punto, normale, sporgenza]
	var sides := [[Vector2(lo.x, lo.y), Vector2(hi.x, lo.y), Vector2(0, -1)], [Vector2(hi.x, lo.y), Vector2(hi.x, hi.y), Vector2(1, 0)],
		[Vector2(hi.x, hi.y), Vector2(lo.x, hi.y), Vector2(0, 1)], [Vector2(lo.x, hi.y), Vector2(lo.x, lo.y), Vector2(-1, 0)]]
	for si in range(4):
		var s: Array = sides[si]
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var steps := maxi(2, int(a.distance_to(b) / 0.45))
		for i in range(steps + 1):
			ring.append([a.lerp(b, float(i) / steps), s[2]])
		var next: Vector2 = sides[(si + 1) % 4][2]
		for i in range(1, 4):
			ring.append([b, (s[2] as Vector2).slerp(next, i / 4.0)])
	var prof := [Vector2(0.0, 0.0), Vector2(0.16, -0.025), Vector2(0.34, -0.12), Vector2(0.44, -0.34), Vector2(0.38, -0.7), Vector2(0.52, -1.15), Vector2(0.72, -2.2)]
	var pts: Array[Vector3] = []
	var n := ring.size()
	for r in range(prof.size()):
		for i in range(n):
			var c: Vector2 = ring[i][0]
			var out: Vector2 = ring[i][1]
			var k := 1.0 + 0.75 * _noise.get_noise_2d(c.x * 3.2 + out.x * 2.0, c.y * 3.2 + out.y * 2.0)
			if r >= 4:
				k += 0.6 * _noise.get_noise_3d(c.x * 7.0, r * 9.0, c.y * 7.0)
			pts.append(Vector3(c.x + out.x * prof[r].x * k, prof[r].y, c.y + out.y * prof[r].x * k))
	var nrm: Array[Vector3] = []
	nrm.resize(pts.size())
	nrm.fill(Vector3.ZERO)
	var idx := PackedInt32Array()
	for r in range(prof.size() - 1):
		for i in range(n):
			var j := (i + 1) % n
			for t: Array in [[r * n + i, r * n + j, (r + 1) * n + j], [r * n + i, (r + 1) * n + j, (r + 1) * n + i]]:
				var f := (pts[t[2]] - pts[t[0]]).cross(pts[t[1]] - pts[t[0]])
				var o: Vector2 = ring[i][1]
				if f.dot(Vector3(o.x, 0.6, o.y)) < 0.0:
					f = -f
					t = [t[0], t[2], t[1]]
				for v: int in t:
					nrm[v] += f
					idx.append(v)
	for i in range(n):
		nrm[i] = Vector3.UP   # si salda al prato senza una riga
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: int in idx:
		st.set_normal(nrm[v].normalized())
		st.set_color(Color.WHITE)
		st.set_uv2(Vector2.ZERO)
		st.add_vertex(pts[v])
	return st.commit()


func _plant(parent: Node3D, lo: Vector2, hi: Vector2, key: String, level: Dictionary, noise: Texture2D, paint: Material, clear: Array[Rect2], calm: Array[Vector2]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(lo))
	var grass: Array[Transform3D] = []
	var bush: Array[Transform3D] = []
	var flower: Array[Transform3D] = []
	var step := 0.25
	var x := lo.x - 0.05
	while x < hi.x + 0.05:
		var z := lo.y - 0.05
		while z < hi.y + 0.05:
			var p := Vector2(x + rng.randf_range(-0.12, 0.12), z + rng.randf_range(-0.12, 0.12))
			z += step
			if clear.any(func(r: Rect2) -> bool: return r.has_point(p)):
				continue
			var way := _read(1, p.x, p.y)
			var near := _read(0, p.x, p.y)
			if way > 0.3 or near > 0.72:
				continue
			var edge := minf(minf(p.x - lo.x, hi.x - p.x), minf(p.y - lo.y, hi.y - p.y))
			var lush := _noise.get_noise_2d(p.x * 1.6, p.y * 1.6) + 0.35 * near + (0.25 if edge < 0.9 else 0.0)
			var quiet := calm.any(func(c: Vector2) -> bool: return c.distance_to(p) < 6.5)
			if quiet and edge > 1.2:
				lush = minf(lush, -0.3)
			if rng.randf() > 0.62 + lush * 1.6:
				continue
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			var tall := rng.randf_range(0.7, 1.05) * (0.8 + 0.6 * clampf(lush, -0.4, 0.7))
			grass.append(Transform3D(turn * Basis.from_scale(Vector3(1.0, tall, 1.0)), Vector3(p.x, -0.01, p.y)))
			if quiet or way > 0.02:
				continue
			if lush > 0.42 and near < 0.35 and edge > 0.25 and edge < 1.4 and rng.randf() < 0.13:
				bush.append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.65, 1.15)), Vector3(p.x, 0.0, p.y)))
			elif _noise.get_noise_2d(p.x * 2.4 + 90.0, p.y * 2.4) > 0.22 and rng.randf() < 0.3:
				flower.append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), Vector3(p.x, 0.0, p.y)))
		x += step
	var gm := ShaderMaterial.new()
	gm.shader = GrassShader
	var c: Array = level["materials"][key]
	gm.set_shader_parameter("tint", Color(float(c[0]), float(c[1]), float(c[2])))
	gm.set_shader_parameter("noise_tex", noise)
	setup(gm)
	nodes.append(_multi(parent, _tuft_mesh(), grass, gm, [], false))
	if not bush.is_empty():
		_multi(parent, _bush_mesh(), bush, paint, [Color(0.95, 1.0, 0.9), Color(1.1, 1.06, 0.8), Color(0.85, 0.98, 0.95)], true)
	if not flower.is_empty():
		_multi(parent, _flower_mesh(), flower, paint, PETALS, false)


func _multi(parent: Node3D, mesh: Mesh, xf: Array[Transform3D], mat: Material, tints: Array, shadow: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not tints.is_empty()
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in range(xf.size()):
		mm.set_instance_transform(i, xf[i])
		if not tints.is_empty():   # i fiori vicini hanno lo stesso colore: macchie, non coriandoli
			var o := xf[i].origin
			mm.set_instance_color(i, tints[posmod(int(floor(o.x / 3.0)) * 3 + int(floor(o.z / 3.0)) * 5, tints.size())])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Cinque fili larghi: visti dall'alto fanno prato, non spaghetti.
static func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(5):
		var a := TAU * i / 5.0 + 0.3 * i
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.05
		var root := out * 0.06
		var tip := out * (0.15 + 0.03 * (i % 3)) + Vector3(0, 0.24 + 0.06 * (i % 2), 0)
		for v: Array in [[root - side, 0.0], [root + side, 0.0], [tip, 1.0]]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(v[1], v[1], v[1]))
			st.add_vertex(v[0])
	return st.commit()


static func _bush_mesh() -> ArrayMesh:
	var k := MeshKit.new()
	var lo := Color(0.2, 0.38, 0.25)
	var hi := Color(0.52, 0.7, 0.34)
	k.blob(0.4, Vector3(0, 0.24, 0), lo, hi, 0.85, 0.1, 3)
	k.blob(0.28, Vector3(0.34, 0.16, 0.1), lo, hi.darkened(0.06), 0.85, 0.1, 8)
	k.blob(0.24, Vector3(-0.26, 0.14, 0.22), lo, hi.darkened(0.03), 0.85, 0.1, 5)
	return k.mesh()


static func _flower_mesh() -> ArrayMesh:
	var k := MeshKit.new()
	for q: Vector3 in [Vector3(0, 0.27, 0), Vector3(0.13, 0.2, 0.06), Vector3(-0.08, 0.18, 0.12)]:
		k.frustum(0.055, 0.075, 0.035, 5, q)
		k.frustum(0.025, 0.015, 0.02, 5, q + Vector3(0, 0.035, 0), Color(1.0, 0.8, 0.35))
	return k.mesh()
