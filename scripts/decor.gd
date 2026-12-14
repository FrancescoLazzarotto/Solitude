extends RefCounted
## Decorazioni senza collisione (cristalli, piante, bracieri), definite nei dati del livello (`decor`).
## Tutte le istanze con lo stesso aspetto stanno in un solo MultiMesh: poche draw call, nessun costo di fisica.
## Non contano per la progressione e il validatore Rust le ignora.

## Per ogni tipo: i pezzi che lo compongono. `color` nullo = colore dell'istanza; `emit` = intensita' del bagliore.
const KINDS := {
	"crystal": [{"size": Vector3(0.28, 1.1, 0.28), "y": 0.55, "emit": 1.1, "color": null, "tilt": 0.18}],
	"plant": [{"size": Vector3(0.42, 0.75, 0.42), "y": 0.37, "emit": 0.0, "color": null, "tilt": 0.12}],
	"brazier": [
		{"size": Vector3(0.5, 0.6, 0.5), "y": 0.3, "emit": 0.0, "color": Color(0.2, 0.18, 0.19), "tilt": 0.0},
		{"size": Vector3(0.34, 0.3, 0.34), "y": 0.75, "emit": 2.4, "color": Color(1.0, 0.55, 0.22), "tilt": 0.0},
	],
}
const MAX_GROUPS := 16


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
			var key := "%s/%d/%s" % [kind, pi, pcol.to_html(false)]
			if not groups.has(key):
				groups[key] = {"part": part, "color": pcol, "xf": []}
			var tilt := float(part["tilt"])
			var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt * sin(pos.x * 3.1 + pos.z * 1.7)) * Basis.from_scale(Vector3(sc, sc, sc))
			var origin := pos + Vector3(0, float(part["y"]) * sc, 0)
			(groups[key]["xf"] as Array).append(Transform3D(basis, origin))
	var out: Array[MultiMeshInstance3D] = []
	for key: String in groups.keys():
		if out.size() >= MAX_GROUPS:
			break
		var g: Dictionary = groups[key]
		var part: Dictionary = g["part"]
		var xf: Array = g["xf"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var box := BoxMesh.new()
		box.size = part["size"]
		mm.mesh = box
		mm.instance_count = xf.size()
		for i in range(xf.size()):
			mm.set_instance_transform(i, xf[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = make_mat.call(g["color"], float(part["emit"]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "Decor_" + key.replace("/", "_").replace("#", "")
		parent.add_child(mi)
		out.append(mi)
	return out
