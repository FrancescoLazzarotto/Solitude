extends Node3D
## Enigmi a griglia dell'Arcipelago (`props.grids`, generati e risolti da tools/puzzles.py):
##  - push:  massi da spingere sulle basi (solo in avanti: non si tirano); una stele li rimette a posto
##  - lamps: lanterne; toccarne una cambia anche le quattro vicine
##  - path:  crosta di sale; dal bordo si vede brillare il sentiero buono, poi va ricordato: il resto si spezza
##  - duo:   lastre da tenere premute tutte insieme: il robot ne copre una, le altre toccano alle Sagome (o a chi ci cammina sopra)
## La logica (`push`, `touch`, `tread`) non dipende dall'aspetto: i test la chiamano direttamente.

signal solved

const MeshKit := preload("res://scripts/mesh_kit.gd")
const Settings := preload("res://scripts/settings.gd")
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const SHOW_STEP := 0.22    ## secondi tra una casella e la successiva mentre il sentiero si mostra
const SHOW_PAUSE := 2.4
const CRUST_HOLD := 0.22   ## quanto regge una crosta falsa
const CRUST_BACK := 3.5
const RESET_DIST := 15.0
const PLATE_R := 0.95

var data: Dictionary
var kind := ""
var player: Node3D
var is_solved := false
var size := Vector2i.ZERO
var blocks: Array[Vector2i] = []       ## massi, nell'ordine
var goals: Array[Vector2i] = []
var rocks: Array[Vector2i] = []
var lit: Dictionary = {}               ## Vector2i -> bool
var route: Array[Vector2i] = []
var plates: Array[Vector2i] = []
var pressed: Dictionary = {}           ## Vector2i -> bool
var its: Array[Node3D] = []            ## interattivi (nello stesso ordine di blocks o di lit)

var _host: Node3D
var _pitch := 1.5
var _start: Array[Vector2i] = []
var _bodies: Array[StaticBody3D] = []
var _goal_mats: Dictionary = {}
var _slabs: Dictionary = {}
var _lamp_mats: Dictionary = {}
var _tiles: Dictionary = {}            ## Vector2i -> {body, col, mat, t}
var _busy := 0.0
var _show_t := 0.0
var _reset_it: Node3D


func setup(d: Dictionary, host: Node3D) -> void:
	data = d
	_host = host
	kind = str(d["kind"])
	_pitch = float(d["pitch"])
	position = Vector3(float(d["origin"][0]), 0.0, float(d["origin"][1]))
	var rows: Array = d["rows"]
	size = Vector2i(str(rows[0]).length(), rows.size())
	for y in range(size.y):
		for x in range(size.x):
			var c := Vector2i(x, y)
			var ch := str(rows[y])[x]
			match kind:
				"push":
					if ch in ["B", "X"]:
						_start.append(c)
					if ch in ["o", "X"]:
						goals.append(c)
					if ch == "#":
						rocks.append(c)
				"duo":
					if ch == "P":
						plates.append(c)
				"lamps":
					if ch != ".":
						lit[c] = ch == "o"
	if kind == "path":
		for c: Array in d["solution"]:
			route.append(Vector2i(int(c[0]), int(c[1])))
	match kind:
		"push": _build_push()
		"lamps": _build_lamps()
		"path": _build_path()
		"duo": _build_duo()


func spot(c: Vector2i) -> Vector3:
	return Vector3(c.x * _pitch, 0.0, c.y * _pitch)


func center() -> Vector3:
	return global_position + Vector3((size.x - 1) * _pitch * 0.5, 0.0, (size.y - 1) * _pitch * 0.5)


func _finish() -> void:
	if is_solved:
		return
	is_solved = true
	_lock()
	Audio.play(&"charged", center())
	Fx.add_trauma(0.2)
	Fx.burst(center() + Vector3(0, 0.8, 0), Color(1.0, 0.9, 0.55), 30, 1.3)
	solved.emit()


## Gia' risolto (salvataggio, o la chiave arriva da altrove).
func set_solved() -> void:
	is_solved = true
	match kind:
		"push":
			for i in range(blocks.size()):
				blocks[i] = goals[i]
				_bodies[i].position = spot(goals[i])
			_paint_goals()
		"lamps":
			for c: Vector2i in lit:
				lit[c] = true
			_paint_lamps()
		"path":
			for c: Vector2i in _tiles:
				_mend(_tiles[c])
		"duo":
			for c: Vector2i in plates:
				pressed[c] = true
			_paint_plates()
	_lock()


func _lock() -> void:
	for it: Node3D in its:
		it.set("enabled", false)
	if _reset_it != null:
		_reset_it.set("enabled", false)


# --- Massi ---------------------------------------------------------------------------------------------------

func _build_push() -> void:
	var pad := MeshKit.new()
	var r := _pitch * 0.44
	for i in range(4):
		var b := Basis(Vector3.UP, PI * 0.5 * i)
		pad.box(Vector3(r * 2.0, 0.03, 0.09), 0.0, b * Vector3(0, 0, r), Color.WHITE, b)
	pad.frustum(0.2, 0.2, 0.03, 4)
	var pad_mesh := pad.mesh()
	for g: Vector2i in goals:
		var m := _glow(Color(1.0, 0.8, 0.4), 0.5)
		_goal_mats[g] = m
		_piece(self, pad_mesh, m, spot(g) + Vector3(0, 0.02, 0))
	var stone := preload("res://scripts/level_art.gd").painted(Color(0.5, 0.5, 0.53))
	var rock := MeshKit.new()
	rock.boulder(r * 1.05, Vector3.ZERO, Color(0.95, 0.96, 0.98), 5, 0.98, 0.9, Color(0.62, 0.82, 0.42))
	rock.boulder(r * 0.34, Vector3(r * 0.72, 0, r * 0.55), Color(0.9, 0.9, 0.94), 11)
	var rock_mesh := rock.mesh()
	for c: Vector2i in rocks:
		var body := _solid_box(Vector3(r * 1.9, 1.1, r * 1.9), spot(c))
		_piece(body, rock_mesh, stone, Vector3.ZERO, true).rotation.y = c.x * 1.7 + c.y
	var boulder := MeshKit.new()   # masso squadrato con un anello inciso: si capisce che si muove
	boulder.box(Vector3(r * 1.9, 1.0, r * 1.9), 0.14, Vector3(0, 0.5, 0), Color(1.25, 1.15, 0.95))
	boulder.box(Vector3(r * 1.94, 0.12, r * 1.94), 0.03, Vector3(0, 0.62, 0), Color(1.9, 1.5, 0.8))
	var boulder_mesh := boulder.mesh()
	for i in range(_start.size()):
		blocks.append(_start[i])
		var body := _solid_box(Vector3(r * 1.9, 1.1, r * 1.9), spot(_start[i]))
		_piece(body, boulder_mesh, stone, Vector3.ZERO, true)
		_bodies.append(body)
		its.append(_host.call("_make_interactable", body, Vector3.ZERO, "Spingi il masso", _pitch * 0.5 + 0.85, _push_from_player.bind(i)))
	var post := MeshKit.new()   # la stele che rimette tutto a posto
	post.box(Vector3(0.34, 1.0, 0.22), 0.05, Vector3(0, 0.5, 0))
	post.frustum(0.14, 0.14, 0.1, 10, Vector3(0, 0.75, 0.1), Color(1.8, 1.5, 0.8), Basis(Vector3.RIGHT, PI * 0.5))
	var at := Vector3(-_pitch * 0.5 - 0.75, 0, -_pitch * 0.5 - 0.35)
	_piece(self, post.mesh(), stone, at, true)
	_reset_it = _host.call("_make_interactable", self, at, "Rimetti i massi al loro posto", 1.1, reset)
	_paint_goals()


func _push_from_player(i: int) -> void:
	var d := _bodies[i].global_position - player.global_position
	var step := Vector2i(int(signf(d.x)), 0) if absf(d.x) > absf(d.z) else Vector2i(0, int(signf(d.z)))
	if not push(i, step):
		Audio.play(&"page_close", _bodies[i].global_position, -4.0)
		Fx.add_trauma(0.08)


func _free(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y and c not in rocks and c not in blocks


func push(i: int, step: Vector2i, instant := false) -> bool:
	if is_solved or (_busy > 0.0 and not instant) or step not in DIRS or not _free(blocks[i] + step):
		return false
	blocks[i] += step
	if instant:
		_bodies[i].position = spot(blocks[i])
	else:
		_busy = 0.34
		create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(_bodies[i], "position", spot(blocks[i]), 0.3).set_trans(Tween.TRANS_SINE)
		Audio.play(&"gate_open", _bodies[i].global_position, -8.0, 1.6)
	_paint_goals()
	if goals.all(func(g: Vector2i) -> bool: return g in blocks):
		_finish()
	return true


func reset() -> void:
	if is_solved or kind != "push" or _busy > 0.0:
		return
	for i in range(blocks.size()):
		blocks[i] = _start[i]
		_bodies[i].position = spot(_start[i])
	# Il robot potrebbe trovarsi proprio dove torna un masso: lo si sposta accanto alla stele.
	if player != null and Rect2(global_position.x - _pitch * 0.5, global_position.z - _pitch * 0.5, size.x * _pitch, size.y * _pitch).has_point(Vector2(player.global_position.x, player.global_position.z)):
		player.call("teleport_to", Vector3(float(data["pos"][0]), 0.05, float(data["pos"][2])))
	Audio.play(&"mirror", center(), -3.0, 0.7)
	_paint_goals()


func _paint_goals() -> void:
	for g: Vector2i in _goal_mats:
		(_goal_mats[g] as StandardMaterial3D).emission_energy_multiplier = 2.6 if g in blocks else 0.5


# --- Lanterne --------------------------------------------------------------------------------------------------

func _build_lamps() -> void:
	var iron := preload("res://scripts/level_art.gd").painted(Color(0.34, 0.33, 0.36))
	var post := MeshKit.new()
	post.frustum(0.24, 0.16, 0.14, 8)
	post.frustum(0.06, 0.05, 0.75, 6, Vector3(0, 0.12, 0))
	post.frustum(0.17, 0.17, 0.05, 6, Vector3(0, 0.86, 0), Color(1.6, 1.4, 0.9))
	post.frustum(0.2, 0.03, 0.16, 6, Vector3(0, 1.2, 0), Color(1.6, 1.4, 0.9))
	var post_mesh := post.mesh()
	var glass := MeshKit.new()
	glass.frustum(0.13, 0.15, 0.3, 6, Vector3(0, 0.9, 0))
	var halo := MeshKit.new()
	halo.frustum(0.55, 0.55, 0.015, 16)
	var link := MeshKit.new()   # corde a terra tra lanterne vicine: dicono chi tocca chi
	link.box(Vector3(_pitch, 0.02, 0.05), 0.0, Vector3(_pitch * 0.5, 0.012, 0))
	var link_mesh := link.mesh()
	for c: Vector2i in lit:
		var m := _glow(Color(1.0, 0.8, 0.42), 0.0)
		_lamp_mats[c] = m
		var body := _solid_box(Vector3(0.36, 1.2, 0.36), spot(c))
		_piece(body, post_mesh, iron, Vector3.ZERO, true)
		_piece(body, glass.mesh(), m, Vector3.ZERO)
		_piece(body, halo.mesh(), m, Vector3(0, 0.01, 0))
		if lit.has(c + Vector2i(1, 0)):
			_piece(self, link_mesh, iron, spot(c))
		if lit.has(c + Vector2i(0, 1)):
			_piece(self, link_mesh, iron, spot(c)).rotation.y = -PI * 0.5
		its.append(_host.call("_make_interactable", body, Vector3.ZERO, "Tocca la lanterna", 1.05, touch.bind(c)))
	_paint_lamps()


func touch(c: Vector2i) -> void:
	if is_solved or not lit.has(c):
		return
	for q: Vector2i in [c, c + DIRS[0], c + DIRS[1], c + DIRS[2], c + DIRS[3]]:
		if lit.has(q):
			lit[q] = not lit[q]
	Audio.play(&"mirror", global_position + spot(c), -3.0, 1.3)
	_paint_lamps()
	if lit.values().all(func(on: bool) -> bool: return on):
		_finish()


func _paint_lamps() -> void:
	for c: Vector2i in _lamp_mats:
		var m := _lamp_mats[c] as StandardMaterial3D
		m.emission_energy_multiplier = 2.4 if lit[c] else 0.0
		m.albedo_color = Color(1.0, 0.8, 0.42) if lit[c] else Color(0.16, 0.18, 0.24)


# --- Lastre ----------------------------------------------------------------------------------------------------------

func _build_duo() -> void:
	var stone := preload("res://scripts/level_art.gd").painted(Color(0.42, 0.42, 0.47))
	var rim := MeshKit.new()
	rim.frustum(PLATE_R + 0.12, PLATE_R + 0.04, 0.05, 20)
	var slab := MeshKit.new()
	slab.frustum(PLATE_R - 0.06, PLATE_R - 0.12, 0.06, 20, Vector3(0, 0.03, 0))
	for sx: float in [-1.0, 1.0]:   # due impronte
		slab.box(Vector3(0.2, 0.014, 0.36), 0.0, Vector3(0.17 * sx, 0.1, 0), Color(0.35, 0.35, 0.4))
	var rim_mesh := rim.mesh()
	var slab_mesh := slab.mesh()
	for c: Vector2i in plates:
		pressed[c] = false
		var m := _glow(Color(0.55, 0.95, 0.95), 0.25)
		_goal_mats[c] = m
		_piece(self, rim_mesh, m, spot(c) + Vector3(0, 0.005, 0))
		_slabs[c] = _piece(self, slab_mesh, stone, spot(c))


## Chi preme? Il robot, le Sagome, e chiunque altro ci cammini sopra.
func _tick_duo() -> void:
	var feet: Array[Vector3] = [player.global_position]
	for n: Node in get_tree().get_nodes_in_group("decoys"):
		feet.append((n as Node3D).global_position)
	for e: Node3D in _host.get("enemies"):
		if e.alive and e.kind not in e.FLYERS:
			feet.append(e.global_position)
	press(feet)


## Aggiorna le lastre con i piedi di chi c'e'; ritorna quante sono premute.
func press(feet: Array[Vector3]) -> int:
	var down := 0
	var changed := false
	for c: Vector2i in plates:
		var at := global_position + spot(c)
		var on := feet.any(func(f: Vector3) -> bool: return Vector2(f.x - at.x, f.z - at.z).length() < PLATE_R and absf(f.y - at.y) < 0.6)
		down += int(on)
		if on != pressed[c]:
			pressed[c] = on
			changed = true
			Audio.play(&"lever" if on else &"page_close", at, -8.0, 1.4)
	if changed:
		_paint_plates()
	if down == plates.size():
		_finish()
	return down


func _paint_plates() -> void:
	for c: Vector2i in plates:
		(_goal_mats[c] as StandardMaterial3D).emission_energy_multiplier = 2.4 if pressed[c] else 0.25
		(_slabs[c] as Node3D).position.y = -0.035 if pressed[c] else 0.0


# --- Sentiero sul sale --------------------------------------------------------------------------------------------

func _build_path() -> void:
	for y in range(size.y):
		for x in range(size.x):
			var c := Vector2i(x, y)
			var body := _solid_box(Vector3(_pitch, 0.4, _pitch), spot(c), -0.4)
			var k := MeshKit.new()
			var edge := _pitch - 0.05
			k.box(Vector3(edge, 0.22, edge), 0.05, Vector3(0, -0.11, 0))
			for i in range(3):
				var a := (c.x * 7 + c.y * 13 + i * 5) * 1.3
				k.box(Vector3(0.5, 0.012, 0.03), 0.0, Vector3(sin(a) * 0.3, 0.003, cos(a) * 0.3), Color(0.72, 0.66, 0.7), Basis(Vector3.UP, a * 2.0))
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.74, 0.71, 0.75)
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.6
			m.emission_enabled = true
			m.emission = Color(1.0, 0.75, 0.5)
			m.emission_energy_multiplier = 0.0
			_piece(body, k.mesh(), m, Vector3.ZERO)
			_tiles[c] = {"body": body, "col": body.get_child(0), "mat": m, "t": 0.0, "on": 0.0}


func _physics_process(delta: float) -> void:
	_busy = maxf(0.0, _busy - delta)
	if player == null:
		return
	if kind == "push" and not is_solved and blocks != _start and player.global_position.distance_to(center()) > RESET_DIST:
		reset()
	if kind == "path":
		_tick_path(delta)
	elif kind == "duo" and not is_solved and player.global_position.distance_to(center()) < 24.0:
		_tick_duo()


func _tick_path(delta: float) -> void:
	for c: Vector2i in _tiles:
		var tl: Dictionary = _tiles[c]
		if tl["t"] > 0.0:
			tl["t"] = float(tl["t"]) - delta
			(tl["body"] as Node3D).position.y -= delta * 5.0
			if tl["t"] <= CRUST_BACK - 0.5:
				(tl["body"] as Node3D).visible = false
			if tl["t"] <= 0.0:
				_mend(tl)
	if is_solved:
		return
	var at := player.global_position - global_position
	var c := Vector2i(roundi(at.x / _pitch), roundi(at.z / _pitch))
	if _tiles.has(c) and absf(at.y) < 0.4 and bool(player.call("is_on_floor")):
		tread(c, delta)
	# Fermi sul bordo di partenza: il sentiero si mostra, casella dopo casella.
	var watching := at.z < -_pitch * 0.5 and at.z > -_pitch * 0.5 - 3.0 and at.x > -_pitch * 1.5 and at.x < size.x * _pitch + _pitch * 0.5
	var help := bool(Settings.get_value("puzzle_help")) and at.length() < 30.0   # aiuto: il sentiero resta acceso
	_show_t = fmod(_show_t + delta, SHOW_STEP * route.size() + SHOW_PAUSE) if watching else 0.0
	for i in range(route.size()):
		var since := _show_t - SHOW_STEP * i
		(_tiles[route[i]]["mat"] as StandardMaterial3D).emission_energy_multiplier = 0.9 if help else maxf(0.0, 1.0 - since / 0.75) * 1.1 if watching and since > 0.0 else 0.0


## Il robot poggia il piede su una casella per `delta` secondi. Ritorna true se la casella cede.
func tread(c: Vector2i, delta: float) -> bool:
	var tl: Dictionary = _tiles[c]
	if is_solved or tl["t"] > 0.0:
		return false
	if c in route:
		if c == route.back():
			_finish()
		return false
	tl["on"] = float(tl["on"]) + delta
	if tl["on"] < CRUST_HOLD:
		return false
	tl["on"] = 0.0
	tl["t"] = CRUST_BACK
	(tl["col"] as CollisionShape3D).set_deferred("disabled", true)
	Audio.play(&"page_close", global_position + spot(c), 2.0, 0.6)
	Fx.burst(global_position + spot(c), Color(0.95, 0.9, 0.92), 14, 0.8)
	return true


func _mend(tl: Dictionary) -> void:
	tl["t"] = 0.0
	tl["on"] = 0.0
	(tl["body"] as Node3D).position.y = -0.0
	(tl["body"] as Node3D).visible = true
	(tl["col"] as CollisionShape3D).set_deferred("disabled", false)
	(tl["mat"] as StandardMaterial3D).emission_energy_multiplier = 0.0


## Il robot e' caduto dentro questo enigma? Allora riparte dal bordo, non da una crosta che potrebbe non esserci piu'.
func owns(pos: Vector3) -> bool:
	if kind != "path" or is_solved:
		return false
	return Rect2(global_position.x - _pitch * 1.5, global_position.z - _pitch * 0.5, (size.x + 2) * _pitch, size.y * _pitch).has_point(Vector2(pos.x, pos.z))


func entry() -> Vector3:
	return Vector3(float(data["pos"][0]), 0.05, float(data["pos"][2]))


# --- Pezzi ----------------------------------------------------------------------------------------------------------

func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _solid_box(dim: Vector3, at: Vector3, base := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dim
	cs.shape = shape
	cs.position.y = base + dim.y * 0.5
	body.add_child(cs)
	body.position = at
	add_child(body)
	return body


func _piece(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = 32.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
