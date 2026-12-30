extends Node3D
## La profondita' della scena (solo visivo): rovine che spuntano dall'abisso, due veli di nebbia bassa, isolotti al largo,
## raggi di luce. Tutto e' calcolato una volta all'avvio; raggi e nebbia spariscono quando la qualita' e' ridotta al minimo.

const MeshKit := preload("res://scripts/mesh_kit.gd")
const RuinShader := preload("res://shaders/ruin.gdshader")
const MistShader := preload("res://shaders/mist.gdshader")
const ShaftShader := preload("res://shaders/shaft.gdshader")
const CELL := 24.0
const FAR := 52.0

## Dove cade la luce: [x, z, larghezza, lunghezza, tinta (rgb), forza]. Quota 0.
const GOLD := Color(1.0, 0.85, 0.55)
const LILAC := Color(0.75, 0.68, 1.0)
const GREEN := Color(0.85, 1.0, 0.6)
const AQUA := Color(0.55, 0.9, 1.0)
const SHAFTS := [
	[-3.0, 1.5, 3.2, 9.0, GOLD, 0.2], [4.6, 5.4, 2.4, 8.0, GOLD, 0.16], [2.4, -8.0, 2.6, 9.0, GOLD, 0.16],
	[-2.5, -25.5, 2.4, 9.0, LILAC, 0.24], [4.5, -30.5, 3.0, 9.0, LILAC, 0.24], [-1.5, -35.0, 2.2, 9.0, LILAC, 0.2],
	[14.5, 1.0, 2.6, 9.0, GREEN, 0.26], [19.5, 5.5, 3.4, 9.5, GREEN, 0.26], [24.0, -1.0, 2.4, 9.0, GREEN, 0.22],
	[-19.0, 0.5, 3.4, 9.0, AQUA, 0.2], [-24.5, -4.0, 2.2, 8.0, AQUA, 0.16], [-18.0, -24.0, 3.0, 10.0, Color(0.6, 0.72, 1.0), 0.2],
	[0.0, 18.5, 3.0, 9.0, GOLD, 0.2], [18.5, -14.0, 3.2, 11.0, Color(1.0, 0.65, 0.9), 0.18], [26.0, -19.0, 2.4, 9.0, Color(1.0, 0.65, 0.9), 0.16],
	[-6.0, 32.0, 2.6, 9.0, GOLD, 0.18], [-9.0, 45.0, 3.4, 10.0, GOLD, 0.2], [5.0, 41.0, 3.0, 9.0, GOLD, 0.18],
	[-20.0, 38.0, 3.0, 9.0, AQUA, 0.18], [-21.0, 55.0, 2.6, 9.0, AQUA, 0.18], [20.0, 36.0, 3.0, 9.0, GOLD, 0.2], [22.0, 52.0, 2.6, 9.0, GOLD, 0.18],
	[-8.0, 60.0, 3.0, 9.0, LILAC, 0.2], [-20.0, 68.0, 2.6, 9.0, LILAC, 0.18], [9.0, 56.0, 2.6, 9.0, Color(1.0, 0.75, 0.6), 0.18],
	[-22.5, 141.0, 3.2, 10.0, GREEN, 0.2], [-17.0, 150.0, 2.6, 10.0, GREEN, 0.2], [-23.0, 158.0, 3.0, 10.0, GREEN, 0.2], [-18.0, 166.0, 2.6, 10.0, GREEN, 0.18], [-24.0, 173.5, 3.2, 10.0, GREEN, 0.2],
	[16.0, 199.0, 2.8, 10.0, AQUA, 0.14], [23.0, 212.0, 3.0, 10.0, AQUA, 0.14],
]

var _ruin_mat: ShaderMaterial
var _mists: Array[MeshInstance3D] = []
var _ruins: Node3D
var _shafts: MultiMeshInstance3D


## `isles` = rettangoli (x0, z0, x1, z1) delle isole vere; `paint` = il materiale degli arredi.
func build(noise: Texture2D, isles: Array[Vector4], paint: Material, sea_y: float) -> void:
	name = "Depth"
	_ruin_mat = ShaderMaterial.new()
	_ruin_mat.shader = RuinShader
	_ruins = Node3D.new()
	add_child(_ruins)
	_build_ruins()
	for q: Array in [[-3.4, 0.5, 1.0], [-7.5, 0.75, 0.6]]:
		var plane := PlaneMesh.new()
		plane.size = Vector2(110, 110)
		var m := ShaderMaterial.new()
		m.shader = MistShader
		m.set_shader_parameter("noise_tex", noise)
		m.set_shader_parameter("strength", q[1])
		m.set_shader_parameter("drift", q[2])
		var mi := _node(self, plane, m, 0.0)
		mi.position.y = q[0]
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_mists.append(mi)
	_build_islets(isles, paint, sea_y)
	_build_shafts(noise)


func _node(parent: Node3D, mesh: Mesh, mat: Material, far: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.visibility_range_end = far
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Ogni fotogramma, dai colori della zona (main.gd, _update_tint).
func follow(at: Vector3, at_sea: bool, mist: Color, tone: Color, glint: Color) -> void:
	_ruins.visible = not at_sea
	for m in _mists:
		m.visible = not at_sea and _shafts.visible
		m.global_position = Vector3(at.x, m.global_position.y, at.z)
		(m.material_override as ShaderMaterial).set_shader_parameter("mist", mist)
	if not at_sea:
		_ruin_mat.set_shader_parameter("mist", mist)
		_ruin_mat.set_shader_parameter("tone", tone)
		_ruin_mat.set_shader_parameter("glint", glint)


func set_lean(on: bool) -> void:
	_shafts.visible = not on


## Un mondo piu' vecchio sotto il mondo: torri, archi e zolle con un pezzo di pavimento ancora attaccato.
func _build_ruins() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var cells := {}
	var z := -66.0
	while z < 128.0:
		var x := -58.0
		while x < 60.0:
			var at := Vector3(x + rng.randf_range(-3.0, 3.0), 0, z + rng.randf_range(-3.0, 3.0))
			x += 8.5
			if rng.randf() > 0.72:
				continue
			var key := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
			if not cells.has(key):
				cells[key] = MeshKit.new()
			_ruin(cells[key], at, rng)
		z += 8.5
	for key: Vector2i in cells:
		_node(_ruins, (cells[key] as RefCounted).mesh(), _ruin_mat, FAR + CELL)


func _ruin(k: RefCounted, at: Vector3, rng: RandomNumberGenerator) -> void:
	const FLOOR := -13.4
	k.base = Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.07, 0.07)), Vector3(at.x, FLOOR, at.z))
	var tone := Color.WHITE * rng.randf_range(0.75, 1.0)
	tone.a = 1.0
	var lamp := Color(1, 1, 1, 0.0)
	match rng.randi() % 5:
		0, 1:   # una torre, con la cima rotta
			var r := rng.randf_range(1.0, 1.7)
			var h := rng.randf_range(4.5, 8.6)
			k.lathe(PackedVector2Array([Vector2(r * 1.25, 0.0), Vector2(r, h * 0.4), Vector2(r * 0.9, h * 0.86), Vector2(r * 1.12, h * 0.9), Vector2(r * 1.12, h), Vector2(r * 0.85, h), Vector2(r * 0.8, h - 0.8), Vector2(0.0, h - 0.9)]), 10, Vector3.ZERO, tone.darkened(0.2), tone)
			for i in range(5):
				if rng.randf() < 0.65:
					var b := Basis(Vector3.UP, TAU * i / 5.0)
					k.box(Vector3(0.5, rng.randf_range(0.4, 1.1), 0.3), 0.05, b * Vector3(0, h + 0.2, r), tone, b)
			for i in range(2):
				var b := Basis(Vector3.UP, rng.randf() * TAU)
				k.box(Vector3(0.28, 0.6, 0.1), 0.0, b * Vector3(0, h * rng.randf_range(0.55, 0.8), r * 0.95), lamp, b)
		2:   # un arco
			var h := rng.randf_range(4.0, 7.0)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(0.9, h, 0.9), 0.1, Vector3(1.7 * s, h * 0.5, 0), tone.darkened(0.1))
				k.box(Vector3(1.2, 0.35, 1.2), 0.08, Vector3(1.7 * s, h, 0), tone)
			for i in range(7):
				var a := PI * (i + 0.5) / 7.0
				if i != 4 or rng.randf() < 0.5:
					k.box(Vector3(0.62, 0.8, 0.8), 0.08, Vector3(cos(a) * 1.7, h + 0.2 + sin(a) * 1.5, 0), tone, Basis(Vector3.BACK, a - PI * 0.5))
		3:   # una zolla sospesa: roccia sotto, qualche lastra e una colonna sopra
			var r := rng.randf_range(1.6, 2.7)
			var y := rng.randf_range(4.5, 7.6)
			k.lathe(PackedVector2Array([Vector2(0.0, -r * 1.3), Vector2(r * 0.35, -r * 0.8), Vector2(r * 0.8, -r * 0.3), Vector2(r, -0.05), Vector2(r * 0.93, 0.1), Vector2(0.0, 0.12)]), 11, Vector3(0, y, 0), tone.darkened(0.45), tone, Basis.IDENTITY, 0.14, rng.randi() % 90)
			for i in range(3):
				k.box(Vector3(r * 0.5, 0.14, r * 0.5), 0.05, Vector3(rng.randf_range(-0.5, 0.5) * r, y + 0.16, rng.randf_range(-0.5, 0.5) * r), tone.lightened(0.1))
			k.frustum(0.24, 0.2, rng.randf_range(0.8, 2.0), 9, Vector3(r * 0.3, y + 0.15, -r * 0.3), tone.lightened(0.1))
			k.box(Vector3(0.16, 0.2, 0.16), 0.0, Vector3(-r * 0.35, y + 0.3, r * 0.2), lamp)
		4:   # case crollate: muri a gradoni
			for i in range(3):
				var h := rng.randf_range(2.0, 5.6)
				var p := Vector3(rng.randf_range(-1.6, 1.6), h * 0.5, rng.randf_range(-1.6, 1.6))
				k.box(Vector3(rng.randf_range(1.2, 2.4), h, rng.randf_range(1.0, 2.0)), 0.08, p, tone.darkened(0.12 * i))
				if i == 0:
					k.box(Vector3(0.35, 0.5, 2.1), 0.0, p + Vector3(0, h * 0.25, 0), lamp)


## Scogli e isolotti dove il robot non arriva: il mare continua.
func _build_islets(isles: Array[Vector4], paint: Material, sea_y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var leaf := Color(0.42, 0.58, 0.28)
	var z := 128.0
	while z < 250.0:
		var x := -50.0
		while x < 52.0:
			var p := Vector2(x + rng.randf_range(-2.5, 2.5), z + rng.randf_range(-2.5, 2.5))
			x += 8.0
			var gap := 99.0
			for r: Vector4 in isles:
				gap = minf(gap, Vector2(maxf(maxf(r.x - p.x, p.x - r.z), 0.0), maxf(maxf(r.y - p.y, p.y - r.w), 0.0)).length())
			if gap < 4.2 or rng.randf() > 0.62:
				continue
			var k := MeshKit.new()
			k.matters = true
			k.base = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, sea_y - 0.5, p.y))
			var big := gap > 5.5 and rng.randf() < 0.55
			if big:   # una zolla verde con qualche abete o un segnale
				var r := rng.randf_range(1.5, 2.3)
				k.lathe(PackedVector2Array([Vector2(r * 1.18, 0.0), Vector2(r * 1.08, 0.5), Vector2(r * 1.12, 0.9), Vector2(r * 0.98, 1.25)]), 18, Vector3.ZERO, Color(0.42, 0.34, 0.28), Color(0.66, 0.55, 0.43), Basis.IDENTITY, 0.12, 7)
				k.lathe(PackedVector2Array([Vector2(r * 1.0, 1.22), Vector2(r * 0.9, 1.36), Vector2(r * 0.5, 1.44), Vector2(0.0, 1.48)]), 18, Vector3.ZERO, leaf.darkened(0.2), leaf.lightened(0.08), Basis.IDENTITY, 0.12, 7)
				for i in range(rng.randi_range(1, 3)):
					var a := rng.randf() * TAU
					var at := Vector3(sin(a), 0, cos(a)) * r * 0.5 + Vector3(0, 1.35, 0)
					var s := rng.randf_range(0.7, 1.05)
					k.frustum(0.09, 0.07, 0.5 * s, 7, at, Color(0.28, 0.2, 0.15))
					for j in range(4):
						var q := (0.72 - 0.16 * j) * s
						k.lathe(PackedVector2Array([Vector2(q * 0.55, 0.08), Vector2(q, 0.0), Vector2(q * 0.55, 0.3 * s), Vector2(0.0, 0.62 * s)]), 10, at + Vector3(0, (0.3 + 0.36 * j) * s, 0), Color(0.1, 0.28, 0.24).lightened(0.03 * j), Color(0.28, 0.5, 0.3), Basis(Vector3.UP, j), 0.06, j)
				k.boulder(r * 0.42, Vector3(r * 0.85, 0.25, -r * 0.5), Color(0.46, 0.46, 0.5), rng.randi(), 1.1, 0.6)
			else:
				for i in range(rng.randi_range(2, 3)):
					var a := rng.randf() * TAU
					k.boulder(rng.randf_range(0.5, 1.0), Vector3(sin(a), 0.0, cos(a)) * 0.9 * i, Color(0.42, 0.43, 0.48), rng.randi(), rng.randf_range(0.8, 1.25), 0.4, Color(0.3, 0.42, 0.3))
			var mi := _node(self, k.mesh(), paint, 44.0)
			mi.name = "Islet"
			mi.set_meta("islet", Vector4(p.x - 1.4, p.y - 1.4, p.x + 1.4, p.y + 1.4))
		z += 8.0


func _build_shafts(noise: Texture2D) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = ShaftShader
	m.set_shader_parameter("noise_tex", noise)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = SHAFTS.size()
	for i in range(SHAFTS.size()):
		var s: Array = SHAFTS[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s[2], s[3], 1.0)), Vector3(s[0], 0.05, s[1])))
		mm.set_instance_color(i, Color(s[4], s[5]))
	_shafts = MultiMeshInstance3D.new()
	_shafts.name = "Shafts"
	_shafts.multimesh = mm
	_shafts.material_override = m
	_shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shafts.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 30, 320))
	add_child(_shafts)
