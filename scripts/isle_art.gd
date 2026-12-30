extends RefCounted
## L'aspetto delle isole (solo visivo: fisica e validatore vedono ancora le scatole del livello).
## Il calcolo dura qualche secondo: si fa una volta con `tools/bake_dress.gd` e finisce in levels/dress.bin; il gioco lo legge e basta.
## Se il file manca o il livello e' cambiato si ricalcola al volo (e art_test avvisa).
## Si calcola: 1) una mappa del suolo con le ombre di contatto e i sentieri, 2) coste irregolari attorno a ogni isola,
## 3) prato fitto, cespugli e fiori, un MultiMesh per isola. Nulla si calcola durante il gioco.

const MeshKit := preload("res://scripts/mesh_kit.gd")
const LevelData := preload("res://scripts/level_data.gd")
const GrassShader := preload("res://shaders/grass.gdshader")
const RECT := Rect2(-32.0, -46.0, 64.0, 282.0)   # x, z del mondo coperto dalla mappa
const SEA_Z := 135.0
const PAPER_Z := 74.0                             # dal Margine in giu' e' carta: niente erba
## Quanto l'erba si e' ripresa ogni zona (0 = niente). Il colore e' quello della patina della zona.
const WILD := {"": 0.7, "serra": 0.76, "plaza": 0.6, "city": 0.54, "bells": 0.36, "locks": 0.34, "lights": 0.3, "cistern": 0.36, "obs": 0.34, "vault": 0.3, "tower": 0.3}
const IVY := ["", "serra", "plaza", "city", "bells", "cistern"]
const PPM := 8.0                                  # punti per metro
const CH := 3                                     # R = ombra di contatto, G = erba o sentiero, B = quanto muro c'e' attorno
const GREEN := ["grass", "moor"]
const COAST := ["grass", "moor", "sand", "salt", "pale"]
const PETALS := [Color(0.98, 0.94, 0.86), Color(1.0, 0.78, 0.32), Color(0.78, 0.62, 0.98), Color(1.0, 0.55, 0.5)]

const BAKED := "res://levels/dress.bin"
const VERSION := 4   ## da alzare quando cambia questo file: invalida dress.bin

var data := {"coasts": [], "groups": []}      ## cio' che si salva: coste (vertici, normali) e gruppi di istanze
var ground: ImageTexture
var nodes: Array[MultiMeshInstance3D] = []   ## chi va piegato quando passa il robot
var _w := int(RECT.size.x * PPM)
var _h := int(RECT.size.y * PPM)
var _px := PackedByteArray()
var clear: Array[Rect2] = []   ## qui niente erba (tappeti)
var _noise := FastNoiseLite.new()


## L'impronta dei dati da cui dipende l'aspetto.
static func stamp() -> String:
	return ("%d|" % VERSION + FileAccess.get_file_as_string("res://levels/slice.json").replace("\r", "") + FileAccess.get_file_as_string("res://levels/story.json").replace("\r", "")).md5_text()


func load_baked() -> bool:
	var f := FileAccess.open_compressed(BAKED, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	var v: Variant = f.get_var()
	if not (v is Dictionary) or str((v as Dictionary).get("stamp", "")) != stamp() or (v["px"] as PackedByteArray).size() != _px.size():
		return false
	data = v
	_px = v["px"]
	_make_ground()
	return true


func save_baked(path := BAKED) -> bool:
	data["stamp"] = stamp()
	data["px"] = _px
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	f.store_var(data)
	f.close()
	return true


func _make_ground() -> void:
	ground = ImageTexture.create_from_image(Image.create_from_data(_w, _h, false, Image.FORMAT_RGB8, _px))


## Costruisce i nodi da `data`.
func raise(parent: Node3D, mats: Dictionary, noise: Texture2D, paint: Material) -> void:
	for c: Dictionary in data["coasts"]:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = c["v"]
		arrays[Mesh.ARRAY_NORMAL] = c["n"]
		var uv2 := PackedVector2Array()
		uv2.resize((c["v"] as PackedVector3Array).size())
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.name = c["name"]
		mi.mesh = m
		mi.material_override = mats[c["mat"]]
		parent.add_child(mi)
	var meshes := {"tuft": _tuft_mesh(), "bush": _bush_mesh(), "flower": _flower_mesh(), "ivy": _ivy_mesh(), "card": _card_mesh()}
	for g: Dictionary in data["groups"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = g["colors"]
		mm.mesh = meshes[g["mesh"]]
		mm.instance_count = g["count"]
		mm.buffer = g["buffer"]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if g["shadow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g["mesh"] == "tuft":
			var gm := ShaderMaterial.new()
			gm.shader = GrassShader
			gm.set_shader_parameter("tint", g["tint"])
			gm.set_shader_parameter("noise_tex", noise)
			gm.set_shader_parameter("paths", g["paths"])
			setup(gm)
			mi.material_override = gm
			nodes.append(mi)
		else:
			mi.material_override = paint
		parent.add_child(mi)


func _init() -> void:
	_px.resize(_w * _h * CH)
	_noise.seed = 7
	_noise.frequency = 0.16


## `level` = dati del livello; `things` = [posizione, raggio] delle cose posate a terra che non hanno un solido (santuari, forzieri).
func bake(level: Dictionary, things: Array) -> void:
	for sd: Dictionary in level["solids"]:
		if str(sd["mat"]) not in ["prop", "rock", "wall", "stone"] and not str(sd["id"]).begins_with("city_vterr") or float(sd["max"][1]) < 0.15:
			continue
		_stamp(Vector2(sd["min"][0], sd["min"][2]), Vector2(sd["max"][0], sd["max"][2]), 0.0, 0.75, 0.85, not str(sd["id"]).begins_with("city_vterr"))
	for t: Array in things:
		var p := Vector2(t[0].x, t[0].z)
		_stamp(p, p, float(t[1]), 0.6, 0.8)
	_overgrow(level)
	_corners(level)
	for way: Array in level.get("paths", []):
		for i in range(way.size() - 1):
			_segment(Vector2(way[i][0], way[i][1]), Vector2(way[i + 1][0], way[i + 1][1]), 0.55)
	_make_ground()


static func _zone(level: Dictionary, x: float, z: float) -> String:
	for q: Dictionary in level.get("zones", []):
		if x >= float(q["min"][0]) and x <= float(q["max"][0]) and z >= float(q["min"][1]) and z <= float(q["max"][1]):
			return str(q["id"])
	return ""


## Pavimenti all'aperto delle zone vecchie: i solidi larghi con la faccia calpestabile.
static func _floors(level: Dictionary) -> Array:
	return (level["solids"] as Array).filter(func(sd: Dictionary) -> bool:
		return str(sd["mat"]) in ["ground", "stone"] and float(sd["min"][2]) < PAPER_Z and float(sd["max"][1]) <= 2.1 and float(sd["max"][1]) > -0.1 \
			and minf(float(sd["max"][0]) - float(sd["min"][0]), float(sd["max"][2]) - float(sd["min"][2])) >= 3.0)


## Dove l'erba ha rotto il pavimento: chiazze di rumore, piu' facili lungo i muri.
func _overgrow(level: Dictionary) -> void:
	for sd: Dictionary in _floors(level):
		for iz in range(maxi(0, int((float(sd["min"][2]) - RECT.position.y) * PPM)), mini(_h, int((float(sd["max"][2]) - RECT.position.y) * PPM))):
			for ix in range(maxi(0, int((float(sd["min"][0]) - RECT.position.x) * PPM)), mini(_w, int((float(sd["max"][0]) - RECT.position.x) * PPM))):
				var p := RECT.position + Vector2(ix + 0.5, iz + 0.5) / PPM
				var wild := float(WILD.get(_zone(level, p.x, p.y), 0.0))
				if wild > 0.0 and not clear.any(func(r: Rect2) -> bool: return r.has_point(p)):
					var shade := _px[(iz * _w + ix) * CH] / 255.0
					_put(1, ix, iz, clampf((_noise.get_noise_2d(p.x * 0.9, p.y * 0.9) + 0.45 * shade - 0.72 + wild) * 2.6, 0.0, 1.0))


## Ombra di contatto attorno al rettangolo lo-hi (raggio `r` di pieno, `soft` metri di sfumatura).
func _stamp(lo: Vector2, hi: Vector2, r: float, soft: float, top: float, foot := true) -> void:
	var m := r + soft
	for iz in range(maxi(0, int((lo.y - m - RECT.position.y) * PPM)), mini(_h, int((hi.y + m - RECT.position.y) * PPM) + 1)):
		for ix in range(maxi(0, int((lo.x - m - RECT.position.x) * PPM)), mini(_w, int((hi.x + m - RECT.position.x) * PPM) + 1)):
			var p := RECT.position + Vector2(ix + 0.5, iz + 0.5) / PPM
			var d := Vector2(maxf(maxf(lo.x - p.x, p.x - hi.x), 0.0), maxf(maxf(lo.y - p.y, p.y - hi.y), 0.0)).length()
			if d <= 0.0 and not foot:
				continue
			if d <= 0.0 and minf(minf(p.x - lo.x, hi.x - p.x), minf(p.y - lo.y, hi.y - p.y)) > 0.4:
				continue   # il piano di sopra non e' in ombra: solo il piede
			var k := 1.0 - clampf((d - r) / soft, 0.0, 1.0)
			_shade(ix, iz, (0.55 * k * k + 0.45 * pow(k, 5.0)) * top)   # un alone largo e, a contatto, una riga scura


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
	var i := (iz * _w + ix) * CH + ch
	_px[i] = maxi(_px[i], int(clampf(v, 0.0, 1.0) * 255.0))


## Come _put, ma due ombre vicine si sommano: fra due casse, o fra la cassa e il muro, e' piu' buio.
func _shade(ix: int, iz: int, v: float) -> void:
	var i := (iz * _w + ix) * CH
	_px[i] = int(255.0 * (1.0 - (1.0 - _px[i] / 255.0) * (1.0 - clampf(v, 0.0, 1.0))))


## Canale B: i solidi alti, sfocati di circa mezzo metro (tre medie mobili di fila = una campana). Negli shader dice dove
## due muri si incontrano (piu' buio) e dove uno spigolo sporge (piu' chiaro).
func _corners(level: Dictionary) -> void:
	var a := PackedFloat32Array()
	a.resize(_w * _h)
	for sd: Dictionary in level["solids"]:
		if str(sd["mat"]) in ["ground", "void", "inlay"] or float(sd["max"][1]) < 1.0 or float(sd["min"][1]) > 0.6 or not bool(sd.get("collide", true)):
			continue
		for iz in range(maxi(0, roundi((float(sd["min"][2]) - RECT.position.y) * PPM)), mini(_h, roundi((float(sd["max"][2]) - RECT.position.y) * PPM))):
			for ix in range(maxi(0, roundi((float(sd["min"][0]) - RECT.position.x) * PPM)), mini(_w, roundi((float(sd["max"][0]) - RECT.position.x) * PPM))):
				a[iz * _w + ix] = 1.0
	const R := 3
	for pass_i in range(3):
		for axis in range(2):
			var b := PackedFloat32Array()
			b.resize(a.size())
			var n := _w if axis == 0 else _h
			var lines := _h if axis == 0 else _w
			var step := 1 if axis == 0 else _w
			var jump := _w if axis == 0 else 1
			for l in range(lines):
				var at := l * jump
				var sum := 0.0
				for i in range(-R, n):
					if i + R < n:
						sum += a[at + (i + R) * step]
					if i - R - 1 >= 0:
						sum -= a[at + (i - R - 1) * step]
					if i >= 0:
						b[at + i * step] = sum / (2.0 * R + 1.0)
			a = b
	for i in range(a.size()):
		_px[i * CH + 2] = int(clampf(a[i], 0.0, 1.0) * 255.0)


func _read(ch: int, x: float, z: float) -> float:
	var ix := int((x - RECT.position.x) * PPM)
	var iz := int((z - RECT.position.y) * PPM)
	if ix < 0 or iz < 0 or ix >= _w or iz >= _h:
		return 0.0
	return _px[(iz * _w + ix) * CH + ch] / 255.0


func setup(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("ground_map", ground)
	mat.set_shader_parameter("ground_rect", Vector4(RECT.position.x, RECT.position.y, RECT.size.x, RECT.size.y))


## `clear` = rettangoli da lasciare puliti (enigmi); `calm` = centri dei guardiani: li' i segni a terra devono vedersi.
func dress(level: Dictionary, clear: Array[Rect2], calm: Array[Vector2]) -> void:
	var steps: Array[Rect2] = []   # sotto terrazze e rampe non cresce niente
	for sd: Dictionary in level["solids"]:
		if str(sd["id"]).begins_with("city_vterr"):
			steps.append(Rect2(sd["min"][0], sd["min"][2], float(sd["max"][0]) - float(sd["min"][0]), float(sd["max"][2]) - float(sd["min"][2])))
	for wd: Dictionary in level["wedges"]:
		if str(wd["id"]).begins_with("city_vramp"):
			var a := Vector2(wd["start"][0], wd["start"][2])
			var b := Vector2(wd["end"][0], wd["end"][2])
			var side := Vector2.ONE * float(wd["width"]) * 0.5 * (Vector2(0, 1) if a.y == b.y else Vector2(1, 0))
			steps.append(Rect2(a - side, Vector2.ZERO).expand(a + side).expand(b - side).expand(b + side))
	for sd: Dictionary in level["solids"]:
		var raised := str(sd["id"]).begins_with("city_vterr")
		if str(sd["id"]).begins_with("city_paper"):
			_sketch(sd, level, clear)
			continue
		if not (raised or str(sd["id"]).begins_with("city_visle")) or str(sd["mat"]) not in COAST:
			continue
		var lo := Vector2(sd["min"][0], sd["min"][2])
		var hi := Vector2(sd["max"][0], sd["max"][2])
		var key := str(sd["mat"])
		var arrays := _coast(lo, hi, _bank(float(sd["max"][1])) if raised else CLIFF, float(sd["max"][1])).surface_get_arrays(0)
		(data["coasts"] as Array).append({"name": "Coast_" + str(sd["id"]), "mat": key, "v": arrays[Mesh.ARRAY_VERTEX], "n": arrays[Mesh.ARRAY_NORMAL]})
		if key in GREEN:
			_plant(lo, hi, key, level, clear if raised else clear + steps, calm, float(sd["max"][1]))


## Prato fra le lastre, cespugli negli angoli ed edera sui muri delle zone vecchie.
func dress_ruins(level: Dictionary, clear: Array[Rect2], patina: Callable) -> void:
	var blockers: Array = (level["solids"] as Array).filter(func(sd: Dictionary) -> bool: return float(sd["min"][2]) < PAPER_Z and float(sd["max"][1]) > 0.1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var grass := {}
	var bush := {}
	for sd: Dictionary in _floors(level):
		var lo := Vector2(sd["min"][0], sd["min"][2])
		var hi := Vector2(sd["max"][0], sd["max"][2])
		var y := float(sd["max"][1])
		var room := Rect2(lo, hi - lo)
		var over: Array[Rect2] = []
		for b: Dictionary in blockers:
			if float(b["min"][1]) < y + 1.0 and float(b["max"][1]) > y + 0.05:
				var r := Rect2(float(b["min"][0]), float(b["min"][2]), float(b["max"][0]) - float(b["min"][0]), float(b["max"][2]) - float(b["min"][2]))
				if r.intersects(room):
					over.append(r.grow(0.06))
		var x := lo.x + 0.1
		while x < hi.x:
			var z := lo.y + 0.1
			while z < hi.y:
				var p := Vector2(x + rng.randf_range(-0.12, 0.12), z + rng.randf_range(-0.12, 0.12))
				z += 0.26
				var turf := _read(1, p.x, p.y)
				if turf < 0.5 or rng.randf() > 0.5 + turf * 0.4 or not room.has_point(p):
					continue
				if over.any(func(r: Rect2) -> bool: return r.has_point(p)) or clear.any(func(r: Rect2) -> bool: return r.has_point(p)):
					continue
				var id := _zone(level, p.x, p.y)
				var key := "%s|%d|%d" % [id, floori(p.x / 20.0), floori(p.y / 20.0)]
				if not grass.has(key):
					grass[key] = [] as Array[Transform3D]
					bush[key] = [] as Array[Transform3D]
				var turn := Basis(Vector3.UP, rng.randf() * TAU)
				(grass[key] as Array[Transform3D]).append(Transform3D(turn * Basis.from_scale(Vector3(1.0, rng.randf_range(0.6, 1.0) * (0.55 + 0.6 * turf), 1.0)), Vector3(p.x, y - 0.01, p.y)))
				var shade := _read(0, p.x, p.y)
				if turf > 0.9 and shade > 0.25 and shade < 0.6 and rng.randf() < 0.07:
					(bush[key] as Array[Transform3D]).append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.5, 0.85)), Vector3(p.x, y, p.y)))
			x += 0.26
	for key: String in grass:
		var tint: Color = patina.call(key.get_slice("|", 0))
		_multi("tuft", grass[key], [], false, Color(minf(1.0, tint.r * 1.1), minf(1.0, tint.g * 1.1), minf(1.0, tint.b * 1.1)), 0.0)
		if not (bush[key] as Array).is_empty():
			var leaf := Color(0.75, 0.82, 0.75).lerp(Color(tint.r, tint.g, tint.b) * 1.9, 0.45)
			_multi("bush", bush[key], [leaf, leaf.lightened(0.12), leaf.darkened(0.1)], true)
	_climb(level, patina, rng)


## Edera: grappoli di foglie che scendono dalla cima dei muri, solo sulle facce rivolte alla camera (+x e +z).
func _climb(level: Dictionary, patina: Callable, rng: RandomNumberGenerator) -> void:
	var by_zone := {}
	for sd: Dictionary in level["solids"]:
		if (str(sd["mat"]) != "wall" and not str(sd["id"]).begins_with("city_vterr")) or float(sd["max"][2]) > PAPER_Z:
			continue
		var lo := LevelData.v3(sd["min"])
		var hi := LevelData.v3(sd["max"])
		var along_x := hi.x - lo.x > hi.z - lo.z
		var length := hi.x - lo.x if along_x else hi.z - lo.z
		var s := 0.0
		while s < length:
			s += 0.24
			var at := Vector3(lo.x + s, 0, hi.z + 0.02) if along_x else Vector3(hi.x + 0.02, 0, lo.z + s)
			var id := _zone(level, at.x + (0.0 if along_x else 0.4), at.z + (0.4 if along_x else 0.0))
			if id not in IVY:
				continue
			var reach := _noise.get_noise_2d(at.x * 1.3 + 40.0, at.z * 1.3) - 0.02
			if reach <= 0.0:
				continue
			var down := minf(reach * 7.0, hi.y + 0.1)
			var y := hi.y + 0.05
			while y > hi.y - down:
				if rng.randf() < 0.82:
					var face := Basis.IDENTITY if along_x else Basis(Vector3.UP, PI * 0.5)
					if not by_zone.has(id):
						by_zone[id] = [] as Array[Transform3D]
					(by_zone[id] as Array[Transform3D]).append(Transform3D((face * Basis(Vector3.BACK, rng.randf() * TAU)).scaled(Vector3.ONE * rng.randf_range(0.75, 1.3)), Vector3(at.x, y, at.z) + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1), 0.0)))
				y -= 0.21
	for id: String in by_zone:
		var tint: Color = patina.call(id)
		var leaf := Color(0.9, 0.95, 0.85).lerp(Color(tint.r, tint.g, tint.b) * 1.8, 0.5)
		_multi("ivy", by_zone[id], [leaf, leaf.darkened(0.12), leaf.lightened(0.1)], false)


static func _ivy_mesh() -> ArrayMesh:
	var k := MeshKit.new()
	for i in range(5):
		var a := TAU * i / 5.0 + 0.4 * i
		var c := Vector3(cos(a) * 0.1, sin(a) * 0.1, 0.035 + 0.015 * (i % 3))
		var tone := Color(0.3, 0.48, 0.24).lightened(0.09 * (i % 3))
		var n := Vector3(cos(a) * 0.45, sin(a) * 0.45 + 0.35, 1.0).normalized()
		var tip := c + Vector3(cos(a), sin(a), 0.1) * 0.1
		var side := Vector3(-sin(a), cos(a), 0) * 0.065
		var back := c - Vector3(cos(a), sin(a), 0) * 0.05
		k.smooth_tri(back, c + side, tip, n, n, n, tone)
		k.smooth_tri(back, tip, c - side, n, n, n, tone)
	return k.mesh()


## Il profilo del fianco: (sporgenza, quota sotto il bordo).
const CLIFF := [Vector2(0.0, 0.0), Vector2(0.16, -0.025), Vector2(0.34, -0.12), Vector2(0.44, -0.34), Vector2(0.38, -0.7), Vector2(0.52, -1.15), Vector2(0.72, -2.2)]
const SHEETS := [Vector2(0.0, 0.0), Vector2(0.1, -0.02), Vector2(0.12, -0.12), Vector2(0.3, -0.15), Vector2(0.3, -0.34), Vector2(0.12, -0.4), Vector2(0.2, -1.6)]


## Il fianco di una terrazza alta `h`: zolla d'erba in cima, roccia, piede che si allarga nel prato.
static func _bank(h: float) -> Array:
	return [Vector2(0.0, 0.0), Vector2(0.09, -0.02), Vector2(0.19, -0.1), Vector2(0.2, -0.26), Vector2(0.13, -h * 0.5), Vector2(0.22, -h + 0.12), Vector2(0.34, -h - 0.06)]


## Le isole di carta: fogli strappati uno sull'altro e un prato disegnato e ritagliato.
func _sketch(sd: Dictionary, level: Dictionary, clear: Array[Rect2]) -> void:
	var lo := Vector2(sd["min"][0], sd["min"][2])
	var hi := Vector2(sd["max"][0], sd["max"][2])
	var arrays := _coast(lo, hi, SHEETS).surface_get_arrays(0)
	(data["coasts"] as Array).append({"name": "Coast_" + str(sd["id"]), "mat": "paper", "v": arrays[Mesh.ARRAY_VERTEX], "n": arrays[Mesh.ARRAY_NORMAL]})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(lo))
	var draw: Array[Rect2] = []
	for s: Dictionary in level["props"]["strokes"]:
		var pitch := float(s["pitch"])
		draw.append(Rect2(float(s["origin"][0]) - pitch * 0.6, float(s["origin"][1]) - pitch * 0.6, pitch * (str(s["rows"][0]).length() + 0.2), pitch * ((s["rows"] as Array).size() + 0.2)))
	var card: Array[Transform3D] = []
	var flower: Array[Transform3D] = []
	for i in range(int((hi.x - lo.x) * (hi.y - lo.y) * 5.0)):
		var p := Vector2(rng.randf_range(lo.x + 0.2, hi.x - 0.2), rng.randf_range(lo.y + 0.2, hi.y - 0.2))
		var lush := _noise.get_noise_2d(p.x * 1.4, p.y * 1.4)
		if _read(0, p.x, p.y) > 0.4 or draw.any(func(r: Rect2) -> bool: return r.has_point(p)) or clear.any(func(r: Rect2) -> bool: return r.has_point(p)):
			continue
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		if lush > 0.06 and rng.randf() < 0.75:
			card.append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.75, 1.25)), Vector3(p.x, 0.0, p.y)))
		elif lush < -0.22 and rng.randf() < 0.12:
			flower.append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.9, 1.4)), Vector3(p.x, 0.0, p.y)))
	if not card.is_empty():
		_multi("card", card, [Color(1, 1, 1), Color(0.9, 0.95, 0.88)], true)
	if not flower.is_empty():
		_multi("flower", flower, [Color(1, 1, 1)], true)


## Erba ritagliata: un foglietto dentellato, piegato a V.
static func _card_mesh() -> ArrayMesh:
	var k := MeshKit.new()
	for s: float in [-1.0, 1.0]:
		var n := Vector3(0.2 * s, 0.9, 0.4)
		for i in range(3):
			var a := Vector3(0.09 * i * s, 0, 0.03 * i)
			var b := Vector3(0.09 * (i + 1) * s, 0, 0.03 * (i + 1))
			k.smooth_tri(a, b, (a + b) * 0.5 + Vector3(0.03 * s, 0.32 - 0.07 * i, 0.0), n, n, n, Color(0.97, 0.96, 0.92))
			k.smooth_tri(b, a, (a + b) * 0.5 + Vector3(0.03 * s, 0.32 - 0.07 * i, 0.0), -n, -n, n, Color(0.97, 0.96, 0.92))
	return k.mesh()


## Il giro dell'isola: angoli tondi, bordo che scende morbido, roccia che sporge e rientra.
func _coast(lo: Vector2, hi: Vector2, prof: Array, y := 0.0) -> ArrayMesh:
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
	var pts: Array[Vector3] = []
	var n := ring.size()
	for r in range(prof.size()):
		for i in range(n):
			var c: Vector2 = ring[i][0]
			var out: Vector2 = ring[i][1]
			var k := 1.0 + 0.75 * _noise.get_noise_2d(c.x * 3.2 + out.x * 2.0, c.y * 3.2 + out.y * 2.0)
			if r >= 4:
				k += 0.6 * _noise.get_noise_3d(c.x * 7.0, r * 9.0, c.y * 7.0)
			pts.append(Vector3(c.x + out.x * prof[r].x * k, y + prof[r].y, c.y + out.y * prof[r].x * k))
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


func _plant(lo: Vector2, hi: Vector2, key: String, level: Dictionary, clear: Array[Rect2], calm: Array[Vector2], y := 0.0) -> void:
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
			grass.append(Transform3D(turn * Basis.from_scale(Vector3(1.0, tall, 1.0)), Vector3(p.x, y - 0.01, p.y)))
			if quiet or way > 0.02:
				continue
			if lush > 0.42 and near < 0.35 and edge > 0.25 and edge < 1.4 and rng.randf() < 0.13:
				bush.append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.65, 1.15)), Vector3(p.x, y, p.y)))
			elif _noise.get_noise_2d(p.x * 2.4 + 90.0, p.y * 2.4) > 0.22 and rng.randf() < 0.3:
				flower.append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), Vector3(p.x, y, p.y)))
		x += step
	var c: Array = level["materials"][key]
	_multi("tuft", grass, [], false, Color(float(c[0]), float(c[1]), float(c[2])), 1.0)
	if not bush.is_empty():
		_multi("bush", bush, [Color(0.95, 1.0, 0.9), Color(1.1, 1.06, 0.8), Color(0.85, 0.98, 0.95)], true)
	if not flower.is_empty():
		_multi("flower", flower, PETALS, false)


## Un gruppo di istanze, gia' nel formato del MultiMesh (12 numeri di posa, piu' 4 di colore).
func _multi(mesh: String, xf: Array[Transform3D], tints: Array, shadow: bool, tint := Color.WHITE, paths := 0.0) -> void:
	var buf := PackedFloat32Array()
	for t: Transform3D in xf:
		var b := t.basis
		var o := t.origin
		buf.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z])
		if not tints.is_empty():   # i fiori vicini hanno lo stesso colore: macchie, non coriandoli
			var c: Color = tints[posmod(int(floor(o.x / 3.0)) * 3 + int(floor(o.z / 3.0)) * 5, tints.size())]
			buf.append_array([c.r, c.g, c.b, 1.0])
	(data["groups"] as Array).append({"mesh": mesh, "count": xf.size(), "buffer": buf, "colors": not tints.is_empty(), "shadow": shadow, "tint": tint, "paths": paths})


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
