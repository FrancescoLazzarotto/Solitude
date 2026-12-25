extends Node3D
## Disegno a un solo tratto: si cammina su ogni casella una volta, passando solo tra caselle vicine, partendo dal segno
## pieno. L'inchiostro segue i piedi del robot; uno sbaglio lo asciuga e si ricomincia. La logica (`step`) e' pura.

signal solved

const MeshKit := preload("res://scripts/mesh_kit.gd")
const REACH := 0.56   ## quanto vicino al centro bisogna passare per "toccare" una casella
const INK := Color(0.12, 0.11, 0.16)

var player: Node3D
var is_solved := false
var path: Array[Vector2i] = []
var cells: Dictionary = {}     ## Vector2i -> materiale del segno
var start := Vector2i.ZERO

var _pitch := 1.5
var _last := Vector2i(-99, -99)
var _line: MeshInstance3D
var _im := ImmediateMesh.new()
var _dry := 0.0


static func parse(rows: Array) -> Dictionary:
	var out := {"cells": [], "start": Vector2i.ZERO}
	for y in range(rows.size()):
		for x in range(str(rows[y]).length()):
			var ch := str(rows[y])[x]
			if ch == ".":
				continue
			out["cells"].append(Vector2i(x, y))
			if ch == "S":
				out["start"] = Vector2i(x, y)
	return out


## Una soluzione (o vuoto). Serve ai test e al bot.
static func solve(rows: Array) -> Array[Vector2i]:
	var p := parse(rows)
	var trail: Array[Vector2i] = [p["start"]]
	return trail if _walk(trail, p["cells"]) else ([] as Array[Vector2i])


static func _walk(trail: Array[Vector2i], all: Array) -> bool:
	if trail.size() == all.size():
		return true
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		var q: Vector2i = trail.back() + d
		if q in all and q not in trail:
			trail.append(q)
			if _walk(trail, all):
				return true
			trail.pop_back()
	return false


func setup(data: Dictionary) -> void:
	_pitch = float(data["pitch"])
	position = Vector3(float(data["origin"][0]), 0.0, float(data["origin"][1]))
	var p := parse(data["rows"])
	start = p["start"]
	var ring := MeshKit.new()
	for i in range(4):
		var b := Basis(Vector3.UP, PI * 0.5 * i)
		ring.box(Vector3(1.02, 0.02, 0.07), 0.0, b * Vector3(0, 0, 0.5), Color.WHITE, b)
	var ring_mesh := ring.mesh()
	var dot := MeshKit.new()
	dot.frustum(0.24, 0.24, 0.025, 12)
	var dot_mesh := dot.mesh()
	for c: Vector2i in p["cells"]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.5, 0.52, 0.6)
		cells[c] = m
		_piece(ring_mesh, m, spot(c) + Vector3(0, 0.02, 0))
		if c == start:
			_piece(dot_mesh, m, spot(c) + Vector3(0, 0.02, 0))
			m.albedo_color = Color(0.2, 0.35, 0.75)
	_line = MeshInstance3D.new()
	_line.mesh = _im
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = INK
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line.material_override = lm
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)


func spot(c: Vector2i) -> Vector3:
	return Vector3(c.x * _pitch, 0.0, c.y * _pitch)


func _piece(mesh: Mesh, mat: Material, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = 34.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Il robot tocca la casella `c`. Ritorna "ok", "wrong" (tutto da capo), "done" o "" (niente di nuovo).
func step(c: Vector2i) -> String:
	if is_solved or not cells.has(c) or (not path.is_empty() and path.back() == c):
		return ""
	if path.is_empty():
		if c != start:
			return ""
		path.append(c)
		return "ok"
	var d: Vector2i = c - path.back()
	if c in path or absi(d.x) + absi(d.y) != 1:
		path.clear()
		if c == start:
			path.append(c)
		return "wrong"
	path.append(c)
	if path.size() == cells.size():
		is_solved = true
		return "done"
	return "ok"


func set_solved(rows: Array) -> void:
	is_solved = true
	path = solve(rows)
	_paint()


func _physics_process(_delta: float) -> void:
	if is_solved or player == null:
		return
	var at := player.global_position - global_position
	if absf(at.y) > 0.6:
		return
	var c := Vector2i(roundi(at.x / _pitch), roundi(at.z / _pitch))
	if Vector2(at.x, at.z).distance_to(Vector2(c.x, c.y) * _pitch) > REACH:
		return
	if c == _last:
		return
	_last = c
	match step(c):
		"ok":
			Audio.play(&"talk", player.global_position, -6.0, 0.8 + 0.05 * path.size())
			_paint()
		"wrong":
			Audio.play(&"page_close", player.global_position)
			_paint()
		"done":
			Audio.play(&"charged", player.global_position)
			Fx.burst(player.global_position + Vector3(0, 0.4, 0), INK.lightened(0.3), 24, 1.0)
			_paint()
			solved.emit()


## Ridisegna le caselle e il tratto (un nastro di inchiostro largo mezza spanna, un po' irregolare).
func _paint() -> void:
	for c: Vector2i in cells:
		(cells[c] as StandardMaterial3D).albedo_color = INK if c in path else (Color(0.2, 0.35, 0.75) if c == start else Color(0.5, 0.52, 0.6))
	_im.clear_surfaces()
	if path.size() < 2:
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(path.size() - 1):
		var a := spot(path[i])
		var b := spot(path[i + 1])
		var side := (b - a).normalized().cross(Vector3.UP) * (0.13 + 0.03 * sin(i * 2.3))
		var ext := (b - a).normalized() * 0.12
		var y := Vector3(0, 0.055, 0)
		for v: Vector3 in [a - side - ext, b - side + ext, b + side + ext, a - side - ext, b + side + ext, a + side - ext]:
			_im.surface_add_vertex(v + y)
	_im.surface_end()
