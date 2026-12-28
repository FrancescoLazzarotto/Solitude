extends RefCounted
## Aspetto del mondo (solo grafica, mai collisione): patine delle zone, modanature dei pilastri, libri, cancelli,
## santuari. La geometria di gioco resta quella dei dati del livello, l'unica che conoscono la fisica e il validatore.

const MeshKit := preload("res://scripts/mesh_kit.gd")
const PaperShader := preload("res://shaders/paper.gdshader")
const StoneShader := preload("res://shaders/stone.gdshader")
const EarthShader := preload("res://shaders/earth.gdshader")
## Materiali dell'Arcipelago: tipo di superficie per earth.gdshader.
const EARTH := {"grass": 0, "sand": 0, "moor": 0, "salt": 1, "dock": 2, "wreck": 2, "rock": 3, "pale": 3}

## Patina per zona (rgb = colore, a = quantita'): muschio nel cortile, umidita' nella cisterna, fuliggine nella fucina...
const PATINA := {
	"": Color(0.37, 0.52, 0.28, 0.55),
	"serra": Color(0.34, 0.52, 0.27, 0.8),
	"cistern": Color(0.24, 0.47, 0.42, 0.8),
	"forge": Color(0.24, 0.17, 0.15, 0.85),
	"hall": Color(0.42, 0.36, 0.55, 0.45),
	"obs": Color(0.3, 0.44, 0.48, 0.5),
	"city": Color(0.42, 0.49, 0.3, 0.5),
	"plaza": Color(0.4, 0.51, 0.3, 0.5),
	"locks": Color(0.2, 0.46, 0.5, 0.75),
	"lights": Color(0.46, 0.5, 0.28, 0.55),
	"bells": Color(0.4, 0.47, 0.4, 0.5),
	"works": Color(0.5, 0.3, 0.26, 0.7),
	"tower": Color(0.36, 0.38, 0.6, 0.45),
	"mine": Color(0.5, 0.34, 0.47, 0.42),
	"vault": Color(0.5, 0.53, 0.3, 0.6),
}
const BOOK_COLORS: Array[Color] = [
	Color(0.5, 0.2, 0.2), Color(0.2, 0.3, 0.48), Color(0.24, 0.4, 0.3), Color(0.6, 0.48, 0.26), Color(0.36, 0.24, 0.42), Color(0.7, 0.64, 0.52),
]


static func patina(zone: String) -> Color:
	return PATINA.get(zone, PATINA[""])


## Rumore morbido ripetibile (16 celle per lato), con i valori ben distesi tra 0 e 1. Si crea una volta per livello.
static func noise_texture() -> ImageTexture:
	const SIZE := 128
	const CELLS := 16
	var rng := RandomNumberGenerator.new()
	rng.seed = 20
	var grid := PackedFloat32Array()
	for i in range(CELLS * CELLS):
		grid.append(rng.randf())
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	for y in range(SIZE):
		for x in range(SIZE):
			var fx := float(x) * CELLS / SIZE
			var fy := float(y) * CELLS / SIZE
			var ix := int(fx)
			var iy := int(fy)
			var tx := smoothstep(0.0, 1.0, fx - ix)
			var ty := smoothstep(0.0, 1.0, fy - iy)
			var jx := (ix + 1) % CELLS
			var jy := (iy + 1) % CELLS
			var top := lerpf(grid[iy * CELLS + ix], grid[iy * CELLS + jx], tx)
			var bottom := lerpf(grid[jy * CELLS + ix], grid[jy * CELLS + jx], tx)
			var v := lerpf(top, bottom, ty)
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func stone_material(tint: Color, noise: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = StoneShader
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("noise_tex", noise)
	return m


static func earth_material(key: String, tint: Color, noise: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = EarthShader
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("kind", EARTH[key])
	m.set_shader_parameter("noise_tex", noise)
	return m


static func paper_material(tint: Color, noise: Texture2D, outline := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PaperShader
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("outline", outline)
	return m


## Scatole decorative (solo visive) da aggiungere a un pilastro: zoccolo, collarino e capitello.
static func pillar_trim(lo: Vector3, hi: Vector3) -> Array:
	var o := func(d: float) -> Vector3: return Vector3(d, 0.0, d)
	return [
		[Vector3(lo.x, lo.y, lo.z) - o.call(0.12), Vector3(hi.x, lo.y + 0.22, hi.z) + o.call(0.12)],
		[Vector3(lo.x, hi.y - 0.5, lo.z) - o.call(0.05), Vector3(hi.x, hi.y - 0.4, hi.z) + o.call(0.05)],
		[Vector3(lo.x, hi.y - 0.22, lo.z) - o.call(0.12), Vector3(hi.x, hi.y + 0.02, hi.z) + o.call(0.12)],
	]


## Libri sugli scaffali dell'archivio: tre file sul fianco rivolto alla sala e qualche pila in cima. Un solo MultiMesh.
static func books(shelves: Array) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	for s: Array in shelves:
		var lo: Vector3 = s[0]
		var hi: Vector3 = s[1]
		var faces_east: bool = s[2]
		var x := hi.x if faces_east else lo.x
		var dir := 1.0 if faces_east else -1.0
		for row in range(3):
			var z := lo.z + 0.2
			while z < hi.z - 0.25:
				var w := rng.randf_range(0.08, 0.17)
				if rng.randf() < 0.12:   # un vuoto: qualcuno ha preso un libro
					z += rng.randf_range(0.15, 0.4)
					continue
				var h := rng.randf_range(0.32, 0.5)
				var b := Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05)) * Basis.from_scale(Vector3(0.2, h, w * 0.92))
				xfs.append(Transform3D(b, Vector3(x + dir * 0.06, lo.y + 0.14 + 0.68 * row + h * 0.5, z + w * 0.5)))
				cols.append(BOOK_COLORS[rng.randi() % BOOK_COLORS.size()] * rng.randf_range(0.75, 1.15))
				z += w
		var zt := lo.z + 0.5
		while zt < hi.z - 0.4:
			var y := hi.y
			for i in range(rng.randi_range(0, 4)):
				var t := rng.randf_range(0.06, 0.12)
				var b := Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)) * Basis.from_scale(Vector3(0.36, t, 0.27))
				xfs.append(Transform3D(b, Vector3((lo.x + hi.x) * 0.5, y + t * 0.5, zt)))
				cols.append(BOOK_COLORS[rng.randi() % BOOK_COLORS.size()])
				y += t
			zt += rng.randf_range(0.6, 1.1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, Color(cols[i], 1.0))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Books"
	mi.multimesh = mm
	mi.material_override = painted(Color.WHITE)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Materiale opaco che usa i colori dei vertici (mesh di MeshKit).
static func painted(tint: Color, rough := 0.75) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.4
	return m


## Cancello: lastra rientrata, sbarre verticali e due traverse. `size` = ingombro della collisione, centro nell'origine.
static func gate_mesh(size: Vector3) -> ArrayMesh:
	var k := MeshKit.new()
	var along_x := size.x >= size.z
	var w := size.x if along_x else size.z
	var t := size.z if along_x else size.x
	var v := func(a: float, y: float, th: float) -> Vector3: return Vector3(a, y, th) if along_x else Vector3(th, y, a)
	k.box(v.call(w, size.y, t * 0.4), 0.02, Vector3.ZERO, Color(0.62, 0.62, 0.62))
	var n := maxi(3, int(round(w / 0.55)))
	for i in range(n):
		var a := -w * 0.5 + w * (float(i) + 0.5) / float(n)
		k.box(v.call(0.2, size.y, t), 0.05, v.call(a, 0.0, 0.0))
	for y: float in [-size.y * 0.5 + 0.2, size.y * 0.5 - 0.14]:
		k.box(v.call(w, 0.28, t * 1.06), 0.05, v.call(0.0, y, 0.0), Color(0.8, 0.8, 0.8))
	return k.mesh()


## Serratura luminosa del cancello: una losanga che sporge da entrambi i lati.
static func gate_lock_mesh(size: Vector3) -> ArrayMesh:
	var k := MeshKit.new()
	var along_x := size.x >= size.z
	var t := (size.z if along_x else size.x) + 0.16
	k.box(Vector3(0.52, 0.52, t) if along_x else Vector3(t, 0.52, 0.52), 0.06, Vector3.ZERO, Color.WHITE,
		Basis(Vector3.BACK if along_x else Vector3.RIGHT, PI * 0.25))
	return k.mesh()


## Santuario: due gradini ottagonali, un obelisco rastremato e quattro artigli che tengono la sfera.
static func shrine_mesh() -> ArrayMesh:
	var k := MeshKit.new()
	k.frustum(0.98, 0.9, 0.16, 8, Vector3.ZERO, Color(0.72, 0.74, 0.8))
	k.frustum(0.72, 0.66, 0.16, 8, Vector3(0, 0.16, 0), Color(0.85, 0.87, 0.92))
	k.frustum(0.42, 0.27, 1.15, 6, Vector3(0, 0.32, 0))
	k.frustum(0.3, 0.38, 0.14, 6, Vector3(0, 1.47, 0), Color(0.8, 0.82, 0.88))
	for i in range(4):
		var b := Basis(Vector3.UP, TAU * i / 4.0)
		k.frustum(0.07, 0.015, 0.42, 4, Vector3(0, 1.56, 0) + b * Vector3(0.3, 0, 0), Color(0.8, 0.82, 0.88), b * Basis(Vector3.BACK, -0.12))
	return k.mesh()


## Stele: lastra smussata su uno zoccolo, con una cimasa piu' larga.
static func slab_mesh(size: Vector3, base_grow := 0.2) -> ArrayMesh:
	var k := MeshKit.new()
	k.box(size, 0.07, Vector3(0, size.y * 0.5, 0))
	k.box(Vector3(size.x + base_grow * 2.0, 0.2, size.z + base_grow * 2.0), 0.05, Vector3(0, 0.1, 0), Color(0.78, 0.78, 0.84))
	k.box(Vector3(size.x + 0.12, 0.14, size.z + 0.12), 0.05, Vector3(0, size.y - 0.02, 0), Color(0.85, 0.85, 0.9))
	return k.mesh()


## Ponte: assi separate da fessure, lungo il lato piu' lungo. `size` = ingombro della collisione, centro nell'origine.
static func bridge_mesh(size: Vector3, span_z: bool) -> ArrayMesh:
	var k := MeshKit.new()
	var length := size.z if span_z else size.x
	var n := maxi(2, int(round(length / 0.42)))
	var step := length / float(n)
	for i in range(n):
		var a := -length * 0.5 + step * (float(i) + 0.5)
		var inset := 0.08 * float(i % 2)
		if span_z:
			k.box(Vector3(size.x - inset, size.y, step - 0.07), 0.03, Vector3(0, 0, a))
		else:
			k.box(Vector3(step - 0.07, size.y, size.z - inset), 0.03, Vector3(a, 0, 0))
	return k.mesh()


## Muro crepato: pietre sconnesse, sporgenti a caso, con fessure scure in mezzo. Sta dentro la collisione (piu' un dito).
static func cracked_wall_mesh(size: Vector3) -> ArrayMesh:
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var along_x := size.x >= size.z
	var w := size.x if along_x else size.z
	var t := size.z if along_x else size.x
	k.box(Vector3(w, size.y, t * 0.7) if along_x else Vector3(t * 0.7, size.y, w), 0.02, Vector3.ZERO, Color(0.2, 0.18, 0.2))
	var rows := maxi(2, int(round(size.y / 0.42)))
	var rh := size.y / float(rows)
	for r in range(rows):
		var x := -w * 0.5
		while x < w * 0.5 - 0.12:
			var bw := minf(rng.randf_range(0.35, 0.7), w * 0.5 - x)
			var y := -size.y * 0.5 + rh * (float(r) + 0.5)
			var th := t * rng.randf_range(0.9, 1.15)
			var shade := rng.randf_range(0.75, 1.25)
			var tilt := Basis(Vector3.BACK if along_x else Vector3.RIGHT, rng.randf_range(-0.07, 0.07))
			if along_x:
				k.box(Vector3(bw - 0.06, rh - 0.05, th), 0.05, Vector3(x + bw * 0.5, y, 0), Color(shade, shade, shade), tilt)
			else:
				k.box(Vector3(th, rh - 0.05, bw - 0.06), 0.05, Vector3(0, y, x + bw * 0.5), Color(shade, shade, shade), tilt)
			x += bw
	return k.mesh()


static func box_faces(st: SurfaceTool, a: Vector3, b: Vector3, patina: Color, edges: bool) -> void:
	## 12 triangoli di una scatola, con normali per faccia; in Godot la faccia frontale e' oraria.
	## Colore = patina della zona; UV/UV2 = posizione e misura della faccia in metri (spigoli consumati, vedi stone.gdshader).
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var c := (lo + hi) * 0.5
	var v: Array[Vector3] = []
	for i in range(8):
		v.append(Vector3(hi.x if (i & 1) != 0 else lo.x, hi.y if (i & 2) != 0 else lo.y, hi.z if (i & 4) != 0 else lo.z))
	# Facce come quadrilateri di indici (vertice = bit x, bit y, bit z).
	var quads := [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]
	for q: Array in quads:
		for tri: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
			var p0: Vector3 = v[tri[0]]
			var p1: Vector3 = v[tri[1]]
			var p2: Vector3 = v[tri[2]]
			var cross := (p1 - p0).cross(p2 - p0)
			var outward := (p0 + p1 + p2) / 3.0 - c
			if cross.dot(outward) > 0.0:
				var tmp := p1
				p1 = p2
				p2 = tmp
				cross = -cross
			var n := -cross.normalized()
			var axis := n.abs().max_axis_index()
			var u := (axis + 1) % 3
			var w := (axis + 2) % 3
			for pt: Vector3 in [p0, p1, p2]:
				st.set_normal(n)
				st.set_color(patina)
				st.set_uv(Vector2(pt[u] - lo[u], pt[w] - lo[w]))
				st.set_uv2(Vector2(hi[u] - lo[u], hi[w] - lo[w]) if edges else Vector2.ZERO)
				st.add_vertex(pt)
