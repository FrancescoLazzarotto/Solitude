extends RefCounted
## Decorazioni senza collisione (cristalli, piante, fiori, macerie, bracieri), definite nei dati del livello (`decor`).
## Tutte le istanze con lo stesso aspetto stanno in un solo MultiMesh: poche draw call, nessun costo di fisica.
## Non contano per la progressione e il validatore Rust le ignora.

const MeshKit := preload("res://scripts/mesh_kit.gd")
const FoliageShader := preload("res://shaders/foliage.gdshader")
const FlameShader := preload("res://shaders/flame.gdshader")
const GlowShader := preload("res://shaders/glow_pool.gdshader")

## Per ogni tipo: i pezzi che lo compongono. `color` nullo = colore dell'istanza; `emit` = intensita' del bagliore;
## `y` = quota del pezzo; `shader` = materiale speciale (foglie, fiamma, pozza di luce).
const KINDS := {
	"crystal": [{"mesh": "crystal", "y": 0.0, "emit": 0.4, "color": null, "tilt": 0.1}],
	"plant": [{"mesh": "tuft", "y": 0.0, "emit": 0.0, "color": null, "tilt": 0.0, "shader": "foliage"}],
	"flower": [
		{"mesh": "stems", "y": 0.0, "emit": 0.0, "color": Color(0.2, 0.42, 0.16), "tilt": 0.0, "shader": "foliage"},
		{"mesh": "buds", "y": 0.0, "emit": 0.9, "color": null, "tilt": 0.0},
	],
	"rubble": [{"mesh": "rubble", "y": 0.0, "emit": 0.0, "color": null, "tilt": 0.0}],
	"brazier": [
		{"mesh": "bowl", "y": 0.0, "emit": 0.0, "color": Color(0.26, 0.23, 0.24), "tilt": 0.0},
		{"mesh": "flame", "y": 0.68, "emit": 0.0, "color": Color(1.0, 0.42, 0.12), "tilt": 0.0, "shader": "flame"},
		{"mesh": "pool", "y": 0.05, "emit": 0.0, "color": Color(1.0, 0.45, 0.16), "tilt": 0.0, "shader": "glow"},
	],
}
const MAX_GROUPS := 96
const REGION := 34.0   # le istanze si dividono in riquadri di 34 m: quelli fuori dall'inquadratura non si disegnano


static func _mesh_for(id: String) -> Mesh:
	if id == "pool":
		var q := PlaneMesh.new()
		q.size = Vector2(5.0, 5.0)
		return q
	var k := MeshKit.new()
	match id:
		"crystal":
			k.shard(0.15, 1.15)
			k.shard(0.1, 0.72, Vector3(0.17, 0, 0.05), Color(0.85, 0.85, 0.85), Basis(Vector3.BACK, -0.4))
			k.shard(0.085, 0.55, Vector3(-0.13, 0, 0.11), Color(0.85, 0.85, 0.85), Basis(Vector3(0.7, 0, 0.7).normalized(), 0.45))
		"tuft":
			k.tuft(16, 0.46, 0.46, 0.17, 3)
			k.tuft(8, 0.62, 0.22, 0.14, 11)
		"stems":
			k.tuft(7, 0.5, 0.3, 0.09, 5)
		"buds":
			for p: Vector3 in [Vector3(0.05, 0.6, 0.02), Vector3(-0.17, 0.45, 0.1), Vector3(0.14, 0.4, -0.16)]:
				k.frustum(0.03, 0.09, 0.08, 5, p)
				k.frustum(0.09, 0.0, 0.1, 5, p + Vector3(0, 0.08, 0))
		"rubble":
			k.box(Vector3(0.5, 0.3, 0.38), 0.07, Vector3(0, 0.12, 0), Color.WHITE, Basis(Vector3(0.3, 1, 0.2).normalized(), 0.5))
			k.box(Vector3(0.3, 0.22, 0.26), 0.05, Vector3(0.38, 0.09, 0.14), Color(0.85, 0.85, 0.85), Basis(Vector3(0.8, 0.4, 0.1).normalized(), 0.6))
			k.box(Vector3(0.2, 0.14, 0.2), 0.04, Vector3(-0.28, 0.06, 0.28), Color(0.9, 0.9, 0.9), Basis(Vector3.UP, 1.1))
			k.box(Vector3(0.12, 0.1, 0.13), 0.03, Vector3(0.12, 0.04, 0.42), Color(0.8, 0.8, 0.8), Basis(Vector3.UP, 0.3))
		"bowl":
			k.frustum(0.24, 0.16, 0.1, 8)
			k.frustum(0.08, 0.07, 0.42, 6, Vector3(0, 0.1, 0))
			k.frustum(0.12, 0.32, 0.18, 8, Vector3(0, 0.5, 0))
			k.frustum(0.35, 0.33, 0.05, 8, Vector3(0, 0.66, 0), Color(1.5, 1.3, 1.1))
		"flame":
			k.frustum(0.14, 0.23, 0.14, 7)
			k.frustum(0.23, 0.0, 0.52, 7, Vector3(0, 0.14, 0))
	return k.mesh()


static func _material_for(part: Dictionary, color: Color, make_mat: Callable) -> Material:
	var shader: Shader = null
	match str(part.get("shader", "")):
		"foliage": shader = FoliageShader
		"flame": shader = FlameShader
		"glow": shader = GlowShader
	if shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("color", color)
		return sm
	var m: Material = make_mat.call(color, float(part["emit"]))
	if m is StandardMaterial3D:
		(m as StandardMaterial3D).vertex_color_use_as_albedo = true   # le sfumature dei pezzi stanno nei vertici
	return m


## Scala di un elemento, limitata (un valore assurdo nel file non crea giganti).
static func scale_of(d: Dictionary) -> float:
	var v: Variant = d.get("scale", 1.0)
	return clampf(float(v), 0.3, 3.0) if (v is float or v is int) and is_finite(float(v)) else 1.0


static func known_kinds() -> Array:
	return KINDS.keys()


## Costruisce le decorazioni sotto `parent`. Ritorna i nodi MultiMeshInstance3D creati. `make_mat` crea un materiale (colore, bagliore).
static func build(parent: Node3D, items: Array, make_mat: Callable) -> Array[MultiMeshInstance3D]:
	# Raggruppa per (tipo, pezzo, colore).
	var groups := {}
	for it: Variant in items:
		if not (it is Dictionary) or not KINDS.has(str((it as Dictionary).get("kind", ""))):
			continue
		var d: Dictionary = it
		var pos_a: Variant = d.get("pos", null)
		if not (pos_a is Array) or (pos_a as Array).size() != 3:
			continue
		var pos := Vector3(float(pos_a[0]), float(pos_a[1]), float(pos_a[2]))
		var col := Color(0.6, 0.6, 0.6)
		var ca: Variant = d.get("color", null)
		if ca is Array and (ca as Array).size() >= 3:
			col = Color(float(ca[0]), float(ca[1]), float(ca[2]))
		var yaw := deg_to_rad(float(d.get("yaw", 0.0)))
		var sc := scale_of(d)
		var kind: String = d["kind"]
		var parts: Array = KINDS[kind]
		for pi in range(parts.size()):
			var part: Dictionary = parts[pi]
			var pcol: Color = part["color"] if part["color"] != null else col
			var key := "%s/%d/%s/%d_%d" % [kind, pi, pcol.to_html(false), floori((pos.x + 29.0) / REGION), floori((pos.z + 45.0) / REGION)]
			if not groups.has(key):
				groups[key] = {"part": part, "color": pcol, "xf": []}
			var tilt := float(part["tilt"])
			var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt * sin(pos.x * 3.1 + pos.z * 1.7)) * Basis.from_scale(Vector3(sc, sc, sc))
			var origin := pos + Vector3(0, float(part["y"]) * sc, 0)
			(groups[key]["xf"] as Array).append(Transform3D(basis, origin))
	var out: Array[MultiMeshInstance3D] = []
	var meshes := {}
	for key: String in groups.keys():
		if out.size() >= MAX_GROUPS:
			break
		var g: Dictionary = groups[key]
		var part: Dictionary = g["part"]
		var xf: Array = g["xf"]
		var mesh_id: String = part["mesh"]
		if not meshes.has(mesh_id):
			meshes[mesh_id] = _mesh_for(mesh_id)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[mesh_id]
		mm.instance_count = xf.size()
		for i in range(xf.size()):
			mm.set_instance_transform(i, xf[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _material_for(part, g["color"], make_mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "Decor_" + key.replace("/", "_").replace("#", "")
		parent.add_child(mi)
		out.append(mi)
	return out


## Il robot piega l'erba in cui cammina.
static func set_walker(nodes: Array[MultiMeshInstance3D], pos: Vector3) -> void:
	for mi in nodes:
		var m := mi.material_override as ShaderMaterial
		if m != null and m.shader != FlameShader and m.shader != GlowShader:
			m.set_shader_parameter("walker", pos)
