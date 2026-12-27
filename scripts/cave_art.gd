extends RefCounted
## L'aspetto delle stanze attorno al cortile: Gallerie, Fucina, Cisterna, Archivio, Osservatorio, Serra, Camera dei segni
## (solo visivo, mai collisione).
## Qui i materiali (cave.gdshader) e le poche cose scolpite: roccia viva sulle pareti e nella voragine, binari, la lava nel fossato,
## catene e bocca del forno, i rivoli che ancora gocciolano. Tutto cio' che sporge resta entro una spanna dal muro.

const MeshKit := preload("res://scripts/mesh_kit.gd")
const CaveShader := preload("res://shaders/cave.gdshader")
const LavaShader := preload("res://shaders/lava.gdshader")
const KIND := {"mine": 0, "forge": 1, "cistern": 2, "hall": 3, "obs": 4, "serra": 5, "vault": 6}
const MATS := ["ground", "stone", "wall"]
const MOAT := Rect2(16.0, -40.0, 14.0, 2.0)          ## il fossato della Fucina
const LAVA_Y := -1.15
## x, z e raggio del disegno a terra: mosaico, passatoia (x e mezza larghezza), carta del cielo, labirinto.
const MEDALLION := {"cistern": Vector3(-18.0, 0.0, 3.6), "hall": Vector3(2.0, 0.0, 0.95), "obs": Vector3(-18.0, -24.0, 8.2), "vault": Vector3(0.0, 18.5, 5.6)}
const DRIPS := [Vector2(-27.45, 5.4), Vector2(-15.7, -7.45)]
## Pareti di roccia delle Gallerie: da, a, quota bassa, quota alta (la normale e' a destra di chi va da `da` a `a`).
const ROCKS := [
	[Vector2(10.5, -24.0), Vector2(30.0, -24.0), 0.0, 4.9], [Vector2(16.5, -24.0), Vector2(20.5, -24.0), -4.4, 0.0],
	[Vector2(16.5, -6.0), Vector2(16.5, -24.0), -4.0, -0.04], [Vector2(20.5, -11.5), Vector2(25.0, -11.5), 0.0, 1.8],
	[Vector2(27.0, -11.5), Vector2(29.5, -11.5), 0.0, 1.8],
]
const WOOD := Color(0.5, 0.33, 0.2)
const IRON := Color(0.3, 0.27, 0.28)


static func material(zone: String, tint: Color, noise: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CaveShader
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("kind", KIND[zone])
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("lava", Vector4(MOAT.position.x, MOAT.position.y, MOAT.end.x, MOAT.end.y))
	m.set_shader_parameter("medallion", MEDALLION.get(zone, Vector3.ZERO))
	m.set_shader_parameter("drip_a", DRIPS[0])
	m.set_shader_parameter("drip_b", DRIPS[1])
	return m


## `mats` = zona -> materiale; `paint` = colori dei vertici; `glow` = materiale luminoso (Callable(colore, energia)).
static func build(parent: Node3D, mats: Dictionary, noise: Texture2D, paint: Material, glow: Callable, far: float) -> void:
	var root := Node3D.new()
	root.name = "CaveArt"
	parent.add_child(root)
	_add(root, "Rocks", _rocks(), mats["mine"], far)
	_add(root, "Rails", _rails(), paint, far)
	_add(root, "ForgeIron", _forge_iron(), paint, far)
	_add(root, "Spouts", _spouts(), paint, far)
	_add(root, "Lava", _quad(Vector3(MOAT.position.x, LAVA_Y, MOAT.end.y), Vector3(MOAT.size.x, 0, 0), Vector3(0, 0, -MOAT.size.y)), _flow(0, noise), far)
	_add(root, "LavaFall", _quad(Vector3(16.12, LAVA_Y, -38.5), Vector3(0, 0, -1.0), Vector3(0, 3.6, 0)), _flow(1, noise), far)
	_add(root, "KilnFire", _quad(Vector3(24.2, 0.35, -43.93), Vector3(1.6, 0, 0), Vector3(0, 1.3, 0)), _flow(1, noise), far)
	var water := _flow(2, noise)
	_add(root, "Drip1", _quad(Vector3(-27.62, 0.02, 5.55), Vector3(0, 0, -0.3), Vector3(0, 2.2, 0)), water, far)
	_add(root, "Drip2", _quad(Vector3(-15.85, 0.02, -7.62), Vector3(0.3, 0, 0), Vector3(0, 2.2, 0)), water, far)
	_add(root, "Library", _library(), paint, far)
	_add(root, "Gems", _gems(), glow.call(Color(1.0, 0.42, 0.78), 0.75), far)


static func _add(root: Node3D, id: String, mesh: Mesh, mat: Material, far: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = mesh
	mi.material_override = mat
	mi.visibility_range_end = far
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader == LavaShader:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _flow(kind: int, noise: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LavaShader
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("noise_tex", noise)
	return m


static func _quad(o: Vector3, u: Vector3, v: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in [[o, 0, 1], [o + v, 0, 0], [o + u + v, 1, 0], [o, 0, 1], [o + u + v, 1, 0], [o + u, 1, 1]]:
		st.set_normal(u.cross(v).normalized())
		st.set_uv(Vector2(q[1], q[2]))
		st.add_vertex(q[0])
	return st.commit()


## Roccia a facce: una griglia spinta in fuori dal rumore, ferma sui bordi. Normali piatte, come sassi tagliati.
static func _rocks() -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.42
	noise.fractal_octaves = 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Array in ROCKS:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var dir := (b - a).normalized()
		var out := Vector2(-dir.y, dir.x)
		var nx := maxi(2, int(a.distance_to(b) / 0.5))
		var ny := maxi(2, int((float(r[3]) - float(r[2])) / 0.5))
		var pts: Array[Vector3] = []
		for iy in range(ny + 1):
			for ix in range(nx + 1):
				var jx := 0.16 * noise.get_noise_2d(ix * 9.1 + a.x, iy * 7.3) if ix > 0 and ix < nx else 0.0
				var at := a.lerp(b, float(ix) / nx) + dir * jx
				var y := lerpf(r[2], r[3], float(iy) / ny)
				var k := clampf(0.17 + 0.42 * noise.get_noise_3d(at.x * 1.6, y * 1.9, at.y * 1.6), 0.02, 0.36)
				if ix == 0 or ix == nx or iy == ny:
					k = 0.01
				elif iy == 0:
					k = maxf(k, 0.2)   # il piede si allarga
				pts.append(Vector3(at.x + out.x * k, y, at.y + out.y * k))
		for iy in range(ny):
			for ix in range(nx):
				var i := iy * (nx + 1) + ix
				var j := i + nx + 1
				var tris := [[i, j, j + 1], [i, j + 1, i + 1]] if (ix + iy) % 2 == 0 else [[i, j, i + 1], [i + 1, j, j + 1]]
				for t: Array in tris:
					var n := (pts[t[2]] - pts[t[0]]).cross(pts[t[1]] - pts[t[0]]).normalized()
					var vs := [t[0], t[1], t[2]]
					if n.dot(Vector3(out.x, 0, out.y)) < 0.0:
						n = -n
						vs = [t[0], t[2], t[1]]
					for v: int in vs:
						st.set_normal(n)
						st.set_color(Color(0.5, 0.34, 0.47, 0.42))
						st.set_uv(Vector2.ZERO)
						st.set_uv2(Vector2.ZERO)
						st.add_vertex(pts[v])
	return st.commit()


## I binari dei carrelli: traversine consumate e due rotaie, piatti a terra.
static func _rails() -> ArrayMesh:
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for t: Array in [[15.375, -20.0, -6.4], [28.875, -23.6, -12.3]]:
		var z: float = t[1]
		while z < t[2]:
			if rng.randf() > 0.08:   # qualche traversina manca
				k.box(Vector3(0.95 + rng.randf_range(-0.08, 0.08), 0.05, 0.16), 0.015, Vector3(t[0], 0.02, z), WOOD.darkened(rng.randf_range(0.0, 0.3)), Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)))
			z += 0.52
		for s: float in [-0.27, 0.27]:
			k.box(Vector3(0.06, 0.07, t[2] - t[1]), 0.015, Vector3(t[0] + s, 0.07, (t[1] + t[2]) * 0.5), Color(0.55, 0.5, 0.52))
	return k.mesh()


## Cristalli che spuntano dalla roccia della voragine e della parete nord.
static func _gems() -> ArrayMesh:
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var spots: Array = []
	for z: float in [-22.3, -16.4, -13.1, -8.2]:
		spots.append([Vector3(16.6, rng.randf_range(-1.9, -0.7), z), Vector3(1, 0.7, 0)])
	for x: float in [12.2, 18.4, 22.6, 25.9]:
		spots.append([Vector3(x, rng.randf_range(1.7, 3.3), -23.85), Vector3(0, 0.6, 1)])
	for s: Array in spots:
		for i in range(4):
			var d := ((s[1] as Vector3) + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.4, 0.6), rng.randf_range(-0.6, 0.6))).normalized()
			k.shard(rng.randf_range(0.05, 0.1), rng.randf_range(0.25, 0.55), (s[0] as Vector3) + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12)),
				Color(1.0, rng.randf_range(0.7, 1.0), 1.0), Basis(Quaternion(Vector3.UP, d)))
	return k.mesh()


## Ferro della Fucina: costole coi bulloni sui muri alti, catene, la cornice del grande forno e la bocca da cui cola la lava.
static func _forge_iron() -> ArrayMesh:
	var k := MeshKit.new()
	for x: float in [17.2, 20.0, 22.8, 27.4, 29.6]:
		k.box(Vector3(0.3, 4.6, 0.14), 0.03, Vector3(x, 2.3, -43.95), IRON)
		for y: float in [0.5, 1.7, 2.9, 4.1]:
			k.box(Vector3(0.1, 0.1, 0.08), 0.02, Vector3(x, y, -43.86), IRON.lightened(0.3))
	for y: float in [3.45]:
		k.box(Vector3(13.8, 0.26, 0.16), 0.03, Vector3(23.0, y, -43.93), IRON.darkened(0.15))
		k.box(Vector3(0.16, 0.26, 10.2), 0.03, Vector3(16.07, y, -38.9), IRON.darkened(0.15))
	for z: float in [-42.6, -40.6, -37.0, -34.6]:
		k.box(Vector3(0.14, 4.6, 0.3), 0.03, Vector3(16.05, 2.3, z), IRON)
	# Il forno nel muro nord: stipiti, architrave, grata.
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.36, 1.9, 0.22), 0.05, Vector3(25.0 + s, 0.95, -43.9), Color(0.42, 0.3, 0.26))
	k.box(Vector3(2.7, 0.4, 0.26), 0.06, Vector3(25.0, 1.95, -43.88), Color(0.46, 0.33, 0.28))
	k.box(Vector3(2.0, 0.34, 0.2), 0.04, Vector3(25.0, 0.17, -43.9), Color(0.42, 0.3, 0.26))
	for i in range(5):
		k.box(Vector3(0.07, 1.4, 0.07), 0.01, Vector3(24.4 + 0.3 * i, 1.05, -43.86), IRON.darkened(0.3))
	# La bocca della colata nel muro ovest.
	k.box(Vector3(0.34, 0.3, 1.5), 0.05, Vector3(16.12, 2.62, -39.0), Color(0.46, 0.33, 0.28))
	for s: float in [-0.66, 0.66]:
		k.box(Vector3(0.28, 0.9, 0.2), 0.05, Vector3(16.1, 2.1, -39.0 + s), Color(0.42, 0.3, 0.26))
	# Catene: maglie a croce, con un gancio in fondo.
	for c: Array in [[Vector3(18.6, 3.4, -43.78), 9], [Vector3(21.4, 3.4, -43.78), 6], [Vector3(28.5, 3.4, -43.78), 8], [Vector3(16.24, 3.4, -41.6), 7], [Vector3(16.24, 3.4, -35.8), 9]]:
		var at: Vector3 = c[0]
		for i in range(int(c[1])):
			k.box(Vector3(0.1, 0.17, 0.035) if i % 2 == 0 else Vector3(0.035, 0.17, 0.1), 0.015, at + Vector3(0, -0.14 * i, 0), Color(0.42, 0.38, 0.38))
		k.box(Vector3(0.2, 0.06, 0.06), 0.02, at + Vector3(0.04, -0.14 * int(c[1]), 0), Color(0.5, 0.45, 0.44))
	return k.mesh()


## Archivio: vecchie mappe incorniciate sopra la boiserie e la scala appoggiata allo scaffale lungo.
static func _library() -> ArrayMesh:
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var frame := Color(0.72, 0.52, 0.26)
	for z: float in [-23.4, -28.0, -32.4, -36.6]:
		var w := rng.randf_range(1.3, 1.9)
		var h := rng.randf_range(0.9, 1.2)
		var at := Vector3(-5.95, 3.25, z)
		k.box(Vector3(0.08, h + 0.18, w + 0.18), 0.03, at, frame)
		k.box(Vector3(0.06, h, w), 0.01, at + Vector3(0.03, 0, 0), Color(0.86, 0.79, 0.62))
		for i in range(7):   # terre, mai finite
			var q := Vector3(0.065, rng.randf_range(-h, h) * 0.34, rng.randf_range(-w, w) * 0.36)
			k.box(Vector3(0.012, rng.randf_range(0.1, 0.32), rng.randf_range(0.14, 0.45)), 0.004, at + q, [Color(0.45, 0.6, 0.45), Color(0.42, 0.55, 0.66), Color(0.7, 0.5, 0.36)][i % 3], Basis(Vector3.RIGHT, rng.randf_range(-0.6, 0.6)))
	var lean := Basis(Vector3.BACK, 0.2)
	for s: float in [-0.24, 0.24]:
		k.box(Vector3(0.07, 2.5, 0.07), 0.02, Vector3(-5.02, 1.2, -41.0 + s) , WOOD.lightened(0.12), lean)
	for i in range(7):
		k.box(Vector3(0.06, 0.05, 0.5), 0.015, Vector3(-4.83 - 0.068 * i, 0.25 + 0.33 * i, -41.0), WOOD.lightened(0.2))
	return k.mesh()


## Le bocche di pietra da cui l'acqua, ogni tanto, arriva ancora.
static func _spouts() -> ArrayMesh:
	var k := MeshKit.new()
	var stone := Color(0.56, 0.64, 0.64)
	k.box(Vector3(0.36, 0.4, 0.62), 0.07, Vector3(-27.84, 2.42, 5.4), stone)
	k.box(Vector3(0.34, 0.1, 0.36), 0.03, Vector3(-27.72, 2.2, 5.4), stone.darkened(0.25))
	k.box(Vector3(0.62, 0.4, 0.36), 0.07, Vector3(-15.7, 2.42, -7.84), stone)
	k.box(Vector3(0.36, 0.1, 0.34), 0.03, Vector3(-15.7, 2.2, -7.72), stone.darkened(0.25))
	return k.mesh()
