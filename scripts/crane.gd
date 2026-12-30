extends Node3D
## Grinza, la gru di carta che accompagna il robot nei Fogli. A ogni foglio le si apre una piega (`opened` da 0 a 4):
## coda, un'ala, l'altra; alla fine e' solo un foglio.

const Paper := preload("res://scripts/paper_kit.gd")
const MARKS: Array[Color] = [Color(0.36, 0.62, 0.24), Color(0.95, 0.68, 0.25), Color(0.25, 0.55, 0.78), Color(0.88, 0.36, 0.32)]

var target: Node3D
var opened := 0
var perch := false            ## posata: non segue nessuno
var marks := false            ## ripiegata: ogni piega ha tenuto il colore del foglio in cui si era aperta (vedi folds.gd, _remember)
var _t := 0.0
var _wings: Array[Node3D] = []
var _body: Node3D
var _vel := Vector3.ZERO


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	shape(opened)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func shape(n: int) -> void:
	opened = n
	_wings.clear()
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	var white := Color(0.92, 0.89, 0.8)
	var shade := Color(0.6, 0.62, 0.74)
	var red := Color(0.86, 0.36, 0.28)
	if n >= 4:
		_piece([[Vector3(-0.45, 0, -0.45), Vector3(0.45, 0, -0.45), Vector3(0.45, 0, 0.45), Vector3(-0.45, 0, 0.45)]], [white], _body)
		return
	# Il corpo guarda verso -z.
	var tints: Array[Color] = [shade, shade, shade, shade]   # corpo, ala destra, ala sinistra, coda
	if marks:
		tints.assign(MARKS)
	_piece([
		[Vector3(0, 0.0, -0.2), Vector3(0.1, 0.14, 0), Vector3(0, 0.02, 0.2)], [Vector3(0, 0.0, -0.2), Vector3(-0.1, 0.14, 0), Vector3(0, 0.02, 0.2)],
		[Vector3(0, 0.0, -0.2), Vector3(0.1, 0.14, 0), Vector3(-0.1, 0.14, 0)],
		[Vector3(0, 0.02, -0.12), Vector3(0.03, 0.1, -0.1), Vector3(0, 0.42, -0.36)], [Vector3(0, 0.02, -0.12), Vector3(-0.03, 0.1, -0.1), Vector3(0, 0.42, -0.36)],
		[Vector3(0, 0.42, -0.36), Vector3(0.0, 0.34, -0.31), Vector3(0, 0.33, -0.52)],
	], [white if not marks else tints[0], tints[0], white, white, shade, red], _body)
	if n < 1:
		_piece([[Vector3(0, 0.02, 0.1), Vector3(0.035, 0.1, 0.1), Vector3(0, 0.36, 0.5)], [Vector3(0, 0.02, 0.1), Vector3(-0.035, 0.1, 0.1), Vector3(0, 0.36, 0.5)]], [white if not marks else tints[3], tints[3]], _body)
	else:   # la coda aperta: una falda che pende
		_piece([[Vector3(-0.14, 0.06, 0.12), Vector3(0.14, 0.06, 0.12), Vector3(0.17, -0.06, 0.5), Vector3(-0.17, -0.06, 0.5)]], [white], _body)
	for side: float in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(0.06 * side, 0.12, 0)
		_body.add_child(w)
		_wings.append(w)
		var is_open := n >= (2 if side < 0.0 else 3)
		if is_open:
			_piece([[Vector3(0, 0, -0.24), Vector3(0.52 * side, -0.02, -0.26), Vector3(0.54 * side, -0.05, 0.26), Vector3(0, 0, 0.24)]], [white], w)
		else:
			_piece([[Vector3(0, 0, -0.17), Vector3(0.62 * side, 0.1, 0.06), Vector3(0, 0.0, 0.0)], [Vector3(0, 0, 0.0), Vector3(0.62 * side, 0.1, 0.06), Vector3(0, 0, 0.17)]], [white, tints[2] if side < 0.0 else tints[1]], w)


func _piece(faces: Array, cols: Array, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Paper.facets(faces, cols)
	mi.material_override = Paper.card_material()
	parent.add_child(mi)


func _process(delta: float) -> void:
	_t += delta
	for i in range(_wings.size()):
		var s := -1.0 if i == 0 else 1.0
		_wings[i].rotation.z = s * ((0.25 + 0.5 * sin(_t * 7.0)) if not perch else (0.55 + 0.05 * sin(_t * 1.6)))
	if perch or target == null:
		return
	var at := target.global_position
	var want := at + Vector3(-0.9, 1.75 + 0.14 * sin(_t * 2.1), -0.7) + Vector3(sin(_t * 0.7), 0, cos(_t * 0.9)) * 0.25
	if global_position.distance_to(want) > 14.0:
		global_position = want
	var before := global_position
	global_position = global_position.lerp(want, 1.0 - exp(-3.2 * delta))
	_vel = _vel.lerp((global_position - before) / maxf(delta, 0.001), 1.0 - exp(-5.0 * delta))
	var look := _vel if _vel.length() > 0.5 else at - global_position
	look.y = 0.0
	if look.length() > 0.05:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-look.x, -look.z), 1.0 - exp(-4.0 * delta))
