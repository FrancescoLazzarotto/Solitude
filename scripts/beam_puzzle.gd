extends Node3D
## Enigma del raggio: un cristallo emette luce, quattro specchi girevoli la deviano, un cristallo spento la aspetta.
## Ogni specchio ha 4 posizioni (45 gradi l'una): 0 "/", 1 lungo z, 2 "\", 3 lungo x. Di taglio la luce passa.
## La logica (`trace`) e' pura e non dipende dalla scena: i test la giocano per esteso.

signal solved

const MeshKit := preload("res://scripts/mesh_kit.gd")
const LevelArt := preload("res://scripts/level_art.gd")
const HEIGHT := 0.95
const MAX_BOUNCES := 12
const COLOR := Color(1.0, 0.85, 0.95)

var states: Array[int] = []
var is_solved := false
var center := Vector3.ZERO   ## punto medio degli specchi
var extent := 5.0            ## quanto si allontanano dal centro (per nascondere tutto quando e' fuori schermo)

var _data: Dictionary
var _solids: Array = []
var _heads: Array[Node3D] = []
var _beams: Array[MeshInstance3D] = []
var _beam_mat: StandardMaterial3D
var _receiver_mat: StandardMaterial3D
var _light: OmniLight3D


static func _xz(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[2]))


## Direzione dopo uno specchio (x a destra, z in basso); ZERO = la luce si ferma li'.
static func bounce(dir: Vector2i, state: int) -> Vector2i:
	match state:
		0: return Vector2i(-dir.y, -dir.x)
		2: return Vector2i(dir.y, dir.x)
		1: return dir if dir.x == 0 else Vector2i.ZERO
		_: return dir if dir.y == 0 else Vector2i.ZERO


## Segue la luce. Ritorna {points: Array[Vector2], hit: bool} (hit = ha raggiunto il cristallo).
static func trace(data: Dictionary, solids: Array, st: Array[int]) -> Dictionary:
	var pos := _xz(data["emitter"]["pos"])
	var d: Array = data["emitter"]["dir"]
	var dir := Vector2i(int(d[0]), int(d[1]))
	var goal := _xz(data["receiver"])
	var points: Array[Vector2] = [pos]
	for i in range(MAX_BOUNCES):
		var best := 60.0
		var kind := -1   # -1 muro, -2 cristallo, altrimenti indice dello specchio
		for m in range(st.size()):
			var t := _along(pos, dir, _xz(data["mirrors"][m]["pos"]))
			if t < best:
				best = t
				kind = m
		var g := _along(pos, dir, goal)
		if g < best:
			best = g
			kind = -2
		for s: Array in solids:
			var t := _wall(pos, dir, s[0], s[1])
			if t < best:
				best = t
				kind = -1
		pos += Vector2(dir) * best
		points.append(pos)
		if kind == -2:
			return {"points": points, "hit": true}
		if kind == -1:
			break
		dir = bounce(dir, st[kind])
		if dir == Vector2i.ZERO:
			break
	return {"points": points, "hit": false}


## Distanza lungo il raggio fino al punto `c`, se sta davanti e sulla linea; INF altrimenti.
static func _along(pos: Vector2, dir: Vector2i, c: Vector2) -> float:
	var rel := c - pos
	var t := rel.dot(Vector2(dir))
	return t if t > 0.05 and absf(rel.cross(Vector2(dir))) < 0.3 else INF


static func _wall(pos: Vector2, dir: Vector2i, lo: Vector3, hi: Vector3) -> float:
	if lo.y > HEIGHT or hi.y < HEIGHT:
		return INF
	var a := Vector2(lo.x, lo.z)
	var b := Vector2(hi.x, hi.z)
	var ax := 0 if dir.x != 0 else 1
	var other := 1 - ax
	if pos[other] <= a[other] or pos[other] >= b[other]:
		return INF
	var near := a[ax] if dir[ax] > 0 else b[ax]
	var t := (near - pos[ax]) * float(dir[ax])
	return t if t > 0.0 else INF


static func solid_boxes(solids: Array) -> Array:
	var out := []
	for s: Dictionary in solids:
		if bool(s.get("collide", true)):
			out.append([_v3(s["min"]), _v3(s["max"])])
	return out


func setup(data: Dictionary, solids: Array) -> void:
	_data = data
	_solids = solid_boxes(solids)
	var tint := COLOR
	if data.has("color"):
		tint = Color(float(data["color"][0]), float(data["color"][1]), float(data["color"][2]))
	_beam_mat = _glow(tint.lerp(Color.WHITE, 0.3), 1.6)
	var gem := tint if data.has("color") else Color(1.0, 0.5, 0.8)
	var stone := LevelArt.painted(Color(0.5, 0.44, 0.52))
	_crystal(data["emitter"]["pos"], _glow(gem, 1.6), stone)
	_receiver_mat = _glow(gem, 0.1)
	_crystal(data["receiver"], _receiver_mat, stone)
	_light = OmniLight3D.new()
	_light.light_color = gem
	_light.omni_range = 6.0
	_light.light_energy = 2.2
	_light.position = _v3(data["receiver"]) + Vector3(0, 1.4, -0.4)
	_light.visible = false
	add_child(_light)

	var base := MeshKit.new()
	base.frustum(0.46, 0.4, 0.14, 8, Vector3.ZERO, Color(0.8, 0.8, 0.85))
	base.frustum(0.16, 0.12, 0.42, 6, Vector3(0, 0.14, 0))
	var base_mesh := base.mesh()
	var frame := MeshKit.new()
	for y: float in [-0.42, 0.42]:
		frame.box(Vector3(1.02, 0.1, 0.16), 0.03, Vector3(0, y, 0), Color(1.3, 1.1, 0.8))
	for x: float in [-0.48, 0.48]:
		frame.box(Vector3(0.1, 0.92, 0.16), 0.03, Vector3(x, 0, 0), Color(1.3, 1.1, 0.8))
	var frame_mesh := frame.mesh()
	var glass := BoxMesh.new()
	glass.size = Vector3(0.88, 0.78, 0.05)
	var glass_mat := _glow(Color(0.75, 0.88, 1.0), 0.45)
	for m: Dictionary in data["mirrors"]:
		center += _v3(m["pos"]) / float((data["mirrors"] as Array).size())
		var root := Node3D.new()
		root.position = _v3(m["pos"])
		add_child(root)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.42
		shape.height = 1.4
		cs.shape = shape
		cs.position.y = 0.7
		body.add_child(cs)
		root.add_child(body)
		_mesh(root, base_mesh, stone)
		var head := Node3D.new()
		head.position.y = HEIGHT + 0.02
		root.add_child(head)
		_mesh(head, frame_mesh, stone)
		_mesh(head, glass, glass_mat)
		_heads.append(head)
		states.append(int(m["start"]))
		head.rotation.y = _angle(states.back())
	for m: Dictionary in data["mirrors"]:
		extent = maxf(extent, center.distance_to(_v3(m["pos"])))
	_refresh()


static func _angle(state: int) -> float:
	return deg_to_rad(45.0 * float(state + 1))


## Gira lo specchio `i` di un ottavo di giro.
func turn(i: int) -> void:
	if is_solved or i < 0 or i >= states.size():
		return
	states[i] = (states[i] + 1) % 4
	var head := _heads[i]
	var to := _angle(states[i])
	# Sempre nello stesso verso: si parte dalla posa precedente, un ottavo di giro indietro.
	head.rotation.y = to - PI * 0.25
	create_tween().tween_property(head, "rotation:y", to, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.play(&"mirror", head.global_position)
	if _refresh():
		is_solved = true
		solved.emit()


## Salvataggio con l'enigma gia' risolto: specchi nella posizione giusta.
func set_solved() -> void:
	is_solved = true
	for i in range(states.size()):
		states[i] = int(_data["mirrors"][i]["solution"])
		_heads[i].rotation.y = _angle(states[i])
	_refresh()


func _refresh() -> bool:
	var r := trace(_data, _solids, states)
	var pts: Array[Vector2] = r["points"]
	while _beams.size() < pts.size() - 1:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.07, 1.0)
		_beams.append(_mesh(self, bm, _beam_mat))
	for i in range(_beams.size()):
		_beams[i].visible = i < pts.size() - 1
		if _beams[i].visible:
			var a := Vector3(pts[i].x, HEIGHT, pts[i].y)
			var b := Vector3(pts[i + 1].x, HEIGHT, pts[i + 1].y)
			_beams[i].transform = Transform3D(Basis.looking_at(b - a) * Basis.from_scale(Vector3(1, 1, a.distance_to(b))), (a + b) * 0.5)
	var hit: bool = r["hit"]
	_receiver_mat.emission_energy_multiplier = 2.2 if hit else 0.1
	_light.visible = hit
	return hit


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _crystal(pos: Array, mat: Material, stone: Material) -> void:
	var root := Node3D.new()
	root.position = _v3(pos)
	add_child(root)
	var k := MeshKit.new()
	k.frustum(0.4, 0.3, 0.5, 6)
	_mesh(root, k.mesh(), stone)
	var c := MeshKit.new()
	c.frustum(0.0, 0.22, 0.4, 6, Vector3(0, 0.5, 0))
	c.frustum(0.22, 0.0, 0.5, 6, Vector3(0, 0.9, 0))
	_mesh(root, c.mesh(), mat)


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _mesh(parent: Node3D, mesh: Mesh, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.visibility_range_end = 34.0
	if mat.emission_enabled:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
