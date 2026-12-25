extends Node3D
## Un personaggio con cui parlare: modello procedurale (tre stili), respiro, sguardo che segue il robot vicino.
## I dialoghi stanno in levels/story.json: vale il primo della lista le cui condizioni sono vere (`pick`).

const MeshKit := preload("res://scripts/mesh_kit.gd")
const LevelArt := preload("res://scripts/level_art.gd")
const HEAD_Y := {"compass": 0.86, "scribe": 0.95, "miner": 0.92, "level": 0.86, "drop": 0.62, "lamp": 1.18, "bell": 0.95, "cast": 0.86, "citizen": 0.92, "note": 0.7, "ghost": 0.95}

var data: Dictionary
var target: Node3D

var _head: Node3D
var _t := 0.0
var _yaw := 0.0
var _body: MeshInstance3D
var _walk: Array[Vector3] = []   ## chi passeggia va avanti e indietro fra questi punti; si ferma quando il robot si avvicina
var _leg := 0
var _pause := 0.0
var _mark: MeshInstance3D
const WALK_SPEED := 0.9


## Sceglie il dialogo. `ctx`: {keys, notes, opened, flags} (liste di stringhe).
static func pick(dialogs: Array, ctx: Dictionary) -> Dictionary:
	for d: Dictionary in dialogs:
		if bool(d.get("once", false)) and str(d["id"]) in ctx["flags"]:
			continue
		if (ctx["notes"] as Array).size() < int(d.get("min_notes", 0)):
			continue
		if _count_in(d.get("keys", []), ctx["keys"]) == (d.get("keys", []) as Array).size() \
				and _count_in(d.get("notes", []), ctx["notes"]) == (d.get("notes", []) as Array).size() \
				and _count_in(d.get("not_opened", []), ctx["opened"]) == 0 \
				and _count_in(d.get("flags", []), ctx["flags"]) == (d.get("flags", []) as Array).size() \
				and _count_in(d.get("not_flags", []), ctx["flags"]) == 0:
			return d
	return {}


static func _count_in(wanted: Array, have: Array) -> int:
	var n := 0
	for x: Variant in wanted:
		if str(x) in have:
			n += 1
	return n


func _ready() -> void:
	_yaw = deg_to_rad(float(data["yaw"]))
	var c: Array = data["color"]
	var mat := LevelArt.painted(Color(float(c[0]), float(c[1]), float(c[2])))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.7, 1.0, 0.95)
	glow.emission_enabled = true
	glow.emission = Color(0.6, 1.0, 0.9)
	glow.emission_energy_multiplier = 1.8
	for w: Array in data.get("walk", []):
		_walk.append(Vector3(float(w[0]), 0.0, float(w[1])))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.42
	shape.height = 1.3
	cs.shape = shape
	cs.position.y = 0.65
	body.add_child(cs)
	if _walk.is_empty():
		add_child(body)
	else:   # chi si muove non e' un ostacolo: non puo' chiudere un passaggio
		body.free()
	_head = Node3D.new()
	_head.rotation.y = _yaw
	add_child(_head)
	var b := MeshKit.new()   # corpo
	var h := MeshKit.new()   # testa
	var e := MeshKit.new()   # occhi e luci
	var dark := Color(0.4, 0.4, 0.45)
	match str(data.get("style", "")):
		"compass":   # una bussola su un treppiede: quadrante inclinato e ago
			var tilt := Basis(Vector3.RIGHT, -0.75)
			for i in range(3):
				var r := Basis(Vector3.UP, TAU * i / 3.0)
				b.frustum(0.06, 0.05, 0.62, 5, r * Vector3(0.34, 0, 0), dark, r * Basis(Vector3.BACK, 0.45))
			b.frustum(0.2, 0.26, 0.3, 8, Vector3(0, 0.5, 0))
			h.frustum(0.42, 0.46, 0.14, 12, Vector3(0, 0.02, 0.06), Color.WHITE, tilt)
			h.frustum(0.36, 0.36, 0.03, 12, Vector3(0, 0.13, -0.04), Color(0.55, 0.6, 0.8), tilt)
			e.box(Vector3(0.07, 0.05, 0.5), 0.02, Vector3(0, 0.2, -0.08), Color.WHITE, tilt)
			for sx: float in [-0.16, 0.16]:
				e.frustum(0.05, 0.05, 0.04, 8, Vector3(sx, 0.13, -0.2), Color.WHITE, tilt)
		"scribe":   # uno scriba: tonaca a campana, cappuccio, libro aperto
			b.frustum(0.46, 0.22, 0.95, 8)
			b.frustum(0.24, 0.3, 0.1, 8, Vector3(0, 0.88, 0), dark)
			h.frustum(0.24, 0.27, 0.2, 7, Vector3(0, 0.12, 0), Color(1.1, 1.1, 1.1))
			h.frustum(0.3, 0.04, 0.42, 7, Vector3(0, 0.28, 0.04), dark, Basis(Vector3.RIGHT, 0.25))
			h.box(Vector3(0.5, 0.05, 0.34), 0.02, Vector3(0, -0.22, -0.42), Color(1.5, 1.6, 1.0), Basis(Vector3.RIGHT, 0.5))
			for sx: float in [-0.09, 0.09]:
				e.box(Vector3(0.08, 0.08, 0.06), 0.02, Vector3(sx, 0.21, -0.24))
		"level":   # una livella da muratore: corpo a botte, testa lunga con la bolla
			b.box(Vector3(0.56, 0.5, 0.46), 0.12, Vector3(0, 0.42, 0))
			for sx: float in [-0.17, 0.17]:
				b.frustum(0.09, 0.07, 0.2, 6, Vector3(sx, 0, 0), dark)
			h.box(Vector3(1.02, 0.24, 0.26), 0.05)
			h.frustum(0.2, 0.15, 0.12, 8, Vector3(0, 0.12, 0), Color(1.6, 0.9, 0.3))
			e.box(Vector3(0.34, 0.1, 0.08), 0.03, Vector3(0, 0.01, -0.13))
			for sx: float in [-0.36, 0.36]:
				e.box(Vector3(0.07, 0.07, 0.06), 0.02, Vector3(sx, 0.02, -0.13))
		"drop":   # una goccia con gli stivali
			for sx: float in [-0.14, 0.14]:
				b.box(Vector3(0.18, 0.2, 0.28), 0.05, Vector3(sx, 0.1, -0.03), Color(1.6, 1.0, 0.3))
			b.frustum(0.2, 0.36, 0.22, 10, Vector3(0, 0.2, 0))
			h.frustum(0.36, 0.33, 0.14, 10, Vector3(0, -0.2, 0))
			h.frustum(0.33, 0.14, 0.32, 10, Vector3(0, -0.06, 0), Color(1.15, 1.15, 1.15))
			h.frustum(0.14, 0.0, 0.26, 10, Vector3(0, 0.26, 0), Color(1.3, 1.3, 1.3))
			for sx: float in [-0.12, 0.12]:
				e.box(Vector3(0.08, 0.1, 0.06), 0.02, Vector3(sx, 0.03, -0.28))
		"lamp":   # un lampione che cammina
			b.frustum(0.34, 0.26, 0.12, 8, Vector3.ZERO, dark)
			b.frustum(0.08, 0.06, 0.95, 6, Vector3(0, 0.12, 0), dark)
			b.frustum(0.2, 0.24, 0.12, 6, Vector3(0, 0.95, 0))
			for i in range(4):
				var r := Basis(Vector3.UP, TAU * (i + 0.5) / 4.0)
				h.box(Vector3(0.05, 0.42, 0.05), 0.01, r * Vector3(0.24, 0.1, 0), dark)
			h.frustum(0.36, 0.05, 0.24, 6, Vector3(0, 0.3, 0))
			e.frustum(0.13, 0.18, 0.16, 6, Vector3(0, -0.06, 0))
			e.frustum(0.18, 0.0, 0.2, 6, Vector3(0, 0.1, 0))
		"bell":   # una campana col cappello a punta
			b.frustum(0.5, 0.42, 0.12, 12, Vector3(0, 0.1, 0), Color(1.25, 1.25, 1.2))
			b.frustum(0.42, 0.26, 0.6, 12, Vector3(0, 0.22, 0))
			b.frustum(0.12, 0.1, 0.14, 8, Vector3.ZERO, dark)
			h.frustum(0.2, 0.24, 0.24, 8, Vector3(0, -0.12, 0), Color(1.2, 1.1, 1.0))
			h.frustum(0.34, 0.3, 0.05, 10, Vector3(0, 0.12, 0), dark)
			h.frustum(0.22, 0.0, 0.5, 8, Vector3(0, 0.16, 0.02), dark, Basis(Vector3.RIGHT, 0.35))
			for sx: float in [-0.09, 0.09]:
				e.box(Vector3(0.07, 0.08, 0.05), 0.02, Vector3(sx, 0.0, -0.21))
		"cast", "ghost":   # la sagoma del Cartografo: di gesso crepato, o di sola luce
			b.frustum(0.2, 0.33, 0.24, 10, Vector3(0, 0.1, 0))
			b.frustum(0.33, 0.24, 0.32, 10, Vector3(0, 0.34, 0))
			for sx: float in [-1.0, 1.0]:
				b.frustum(0.11, 0.08, 0.14, 6, Vector3(0.34 * sx, 0.5 if sx > 0.0 else 0.4, 0), Color(0.85, 0.85, 0.85))
				b.box(Vector3(0.2, 0.12, 0.3), 0.05, Vector3(0.15 * sx, 0.06, -0.04), Color(0.8, 0.8, 0.8))
			h.frustum(0.16, 0.27, 0.14, 10, Vector3(0, -0.18, 0))
			h.frustum(0.27, 0.12, 0.2, 10, Vector3(0, -0.04, 0))
			h.frustum(0.02, 0.02, 0.2, 4, Vector3(0, 0.15, 0), Color(0.7, 0.7, 0.7))
			e.box(Vector3(0.34, 0.08, 0.1), 0.03, Vector3(0, -0.03, -0.22))
		"note":   # un foglietto piegato che cammina
			for sx: float in [-0.11, 0.11]:
				b.box(Vector3(0.05, 0.34, 0.05), 0.01, Vector3(sx, 0.17, 0), dark)
				b.box(Vector3(0.1, 0.05, 0.18), 0.02, Vector3(sx, 0.03, -0.05), dark)
			h.box(Vector3(0.62, 0.74, 0.03), 0.0, Vector3(0, -0.02, 0))
			h.box(Vector3(0.22, 0.03, 0.22), 0.0, Vector3(0.2, 0.34, -0.09), Color(0.85, 0.82, 0.74), Basis(Vector3.RIGHT, 0.7))
			for i in range(3):
				h.box(Vector3(0.4 - 0.08 * i, 0.025, 0.012), 0.0, Vector3(-0.03 - 0.03 * i, -0.12 - 0.09 * i, -0.02), Color(0.3, 0.32, 0.45))
			for sx: float in [-0.12, 0.12]:
				e.box(Vector3(0.07, 0.1, 0.03), 0.015, Vector3(sx, 0.12, -0.03))
		"citizen":   # un abitante: mantella morbida, braccia, viso chiaro col naso, cappello e un oggetto suo
			var who := int(data.get("hat", 0)) % 4
			var cloth: Color = mat.albedo_color   # tinge solo i vestiti: il viso e gli oggetti hanno i loro colori
			mat.albedo_color = Color.WHITE
			dark = cloth.darkened(0.55).lerp(Color(0.16, 0.13, 0.2), 0.4)
			var cold := cloth * Color(0.72, 0.74, 0.9)
			var warm := cloth.lightened(0.1)
			var skin := Color(0.93, 0.76, 0.6)
			var scarf := Color(0.86, 0.5, 0.26) if cloth.b > cloth.r else Color(0.3, 0.52, 0.6)
			for sx: float in [-0.12, 0.12]:
				b.blob(0.11, Vector3(sx, 0.07, -0.04), dark, dark, 0.7, 0.0, 0, 8)
			b.lathe(PackedVector2Array([Vector2(0.0, 0.1), Vector2(0.33, 0.1), Vector2(0.35, 0.16), Vector2(0.29, 0.36), Vector2(0.21, 0.58), Vector2(0.15, 0.7), Vector2(0.0, 0.74)]), 12, Vector3.ZERO, cold, warm, Basis.IDENTITY, 0.03, who * 7)
			b.lathe(PackedVector2Array([Vector2(0.12, 0.62), Vector2(0.21, 0.63), Vector2(0.22, 0.69), Vector2(0.14, 0.76)]), 10, Vector3.ZERO, scarf.darkened(0.2), scarf)   # sciarpa
			for sx: float in [-1.0, 1.0]:   # maniche e mani
				var arm := Basis(Vector3.BACK, 0.5 * sx) * Basis(Vector3.RIGHT, -0.55)
				b.lathe(PackedVector2Array([Vector2(0.0, -0.32), Vector2(0.085, -0.3), Vector2(0.07, -0.14), Vector2(0.05, 0.0), Vector2(0.0, 0.03)]), 8, Vector3(0.17 * sx, 0.62, 0.0), cold, warm, arm)
				b.blob(0.055, Vector3(0.17 * sx, 0.62, 0) + arm * Vector3(0, -0.34, 0), skin, skin, 1.0, 0.0, 0, 7)
			var held := Vector3(0.3, 0.36, -0.2)
			match int(absf(float(data["pos"][0]) * 7.0 + float(data["pos"][2]) * 3.0)) % 4:
				0:   # un cesto
					b.lathe(PackedVector2Array([Vector2(0.0, -0.12), Vector2(0.1, -0.12), Vector2(0.15, 0.02), Vector2(0.12, 0.03), Vector2(0.0, 0.0)]), 9, held, Color(0.75, 0.52, 0.3), Color(0.95, 0.69, 0.41))
					for i in range(3):
						b.blob(0.05, held + Vector3(0.06 * sin(i * 2.1), 0.03, 0.06 * cos(i * 2.1)), Color(0.95, 0.38, 0.25), Color(0.95, 0.42, 0.26), 1.0, 0.0, 0, 7)
				1:   # un bastone da passeggio
					b.frustum(0.022, 0.028, 0.86, 6, Vector3(held.x, 0.0, held.z), Color(0.7, 0.46, 0.28))
					b.blob(0.05, Vector3(held.x, 0.87, held.z), Color(0.95, 0.68, 0.34), Color(0.95, 0.71, 0.36), 1.0, 0.0, 0, 7)
				2:   # un libro
					b.box(Vector3(0.2, 0.05, 0.26), 0.01, held + Vector3(0, -0.02, -0.02), Color(0.95, 0.48, 0.36), Basis(Vector3.RIGHT, 0.35))
					b.box(Vector3(0.17, 0.035, 0.24), 0.0, held + Vector3(0.012, -0.018, -0.03), Color(0.95, 0.92, 0.81), Basis(Vector3.RIGHT, 0.35))
				3:   # una lanterna
					b.frustum(0.05, 0.05, 0.03, 7, held + Vector3(0, -0.2, 0), dark)
					b.frustum(0.05, 0.01, 0.06, 7, held + Vector3(0, -0.04, 0), dark)
			h.blob(0.23, Vector3(0, 0.02, 0), dark.lightened(0.12), dark.lightened(0.2), 0.92, 0.0, 0, 12)
			h.blob(0.19, Vector3(0, 0.0, -0.065), skin.darkened(0.08), skin, 0.86, 0.0, 0, 12)   # il viso
			h.blob(0.042, Vector3(0, -0.02, -0.26), Color(0.88, 0.58, 0.46), Color(0.95, 0.66, 0.52), 0.9, 0.0, 0, 8)
			match who:
				0:   # tesa larga
					h.lathe(PackedVector2Array([Vector2(0.0, 0.12), Vector2(0.4, 0.09), Vector2(0.41, 0.115), Vector2(0.22, 0.15), Vector2(0.19, 0.33), Vector2(0.12, 0.38), Vector2(0.0, 0.38)]), 14, Vector3.ZERO, dark, dark.lightened(0.18), Basis(Vector3.RIGHT, 0.12))
					h.lathe(PackedVector2Array([Vector2(0.215, 0.15), Vector2(0.225, 0.17), Vector2(0.21, 0.21)]), 14, Vector3.ZERO, Color(0.95, 0.65, 0.3), Color(0.95, 0.65, 0.3), Basis(Vector3.RIGHT, 0.12))
				1:   # berretto a punta che ricade
					h.lathe(PackedVector2Array([Vector2(0.0, 0.06), Vector2(0.25, 0.06), Vector2(0.255, 0.13), Vector2(0.2, 0.24), Vector2(0.1, 0.42), Vector2(0.0, 0.52)]), 12, Vector3.ZERO, dark, dark.lightened(0.25), Basis(Vector3.RIGHT, 0.32))
					h.blob(0.06, Vector3(0, 0.46, 0.2), Color(0.95, 0.92, 0.83), Color(0.95, 0.92, 0.84), 1.0, 0.0, 0, 8)
				2:   # berretto da marinaio
					h.lathe(PackedVector2Array([Vector2(0.0, 0.08), Vector2(0.24, 0.08), Vector2(0.25, 0.14), Vector2(0.29, 0.24), Vector2(0.24, 0.29), Vector2(0.0, 0.3)]), 13, Vector3(0, 0.0, 0.02), dark, dark.lightened(0.15), Basis(Vector3.RIGHT, 0.1))
					h.box(Vector3(0.3, 0.025, 0.14), 0.01, Vector3(0, 0.1, -0.22), dark.darkened(0.3), Basis(Vector3.RIGHT, 0.25))
				3:   # fazzoletto annodato
					h.lathe(PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.262, 0.05), Vector2(0.22, 0.18), Vector2(0.12, 0.25), Vector2(0.0, 0.27)]), 12, Vector3(0, 0.0, 0.03), Color(0.95, 0.91, 0.84), Color(0.95, 0.92, 0.85))
					h.box(Vector3(0.2, 0.06, 0.08), 0.02, Vector3(0, 0.02, 0.27), Color(0.95, 0.91, 0.84))
			for sx: float in [-0.085, 0.085]:   # occhi scuri: un abitante non e' una macchina
				h.blob(0.028, Vector3(sx, 0.035, -0.236), Color(0.12, 0.12, 0.16), Color(0.12, 0.12, 0.16), 1.35, 0.0, 0, 7)
			if int(absf(float(data["pos"][0]) * 7.0 + float(data["pos"][2]) * 3.0)) % 4 == 3:
				e.frustum(0.04, 0.045, 0.13, 7, Vector3(0.3, -0.75, -0.2), Color(0.95, 0.59, 0.3))
			else:
				e.box(Vector3(0.001, 0.001, 0.001), 0.0)
		_:   # il minatore: tozzo, casco con lampada, grosse zampe da scavo
			var forward := Basis(Vector3.RIGHT, -PI * 0.5)
			b.box(Vector3(0.72, 0.62, 0.6), 0.16, Vector3(0, 0.42, 0))
			for sx: float in [-1.0, 1.0]:
				b.frustum(0.2, 0.08, 0.34, 5, Vector3(0.46 * sx, 0.36, -0.12), dark, Basis(Vector3.RIGHT, -2.2))
				b.box(Vector3(0.22, 0.12, 0.32), 0.04, Vector3(0.2 * sx, 0.06, -0.04), dark)
			h.box(Vector3(0.46, 0.34, 0.42), 0.12)
			h.frustum(0.32, 0.18, 0.16, 8, Vector3(0, 0.14, 0), Color(2.3, 1.2, 0.35))
			h.frustum(0.09, 0.03, 0.22, 6, Vector3(0, -0.06, -0.18), Color(1.3, 1.1, 1.1), forward)
			e.frustum(0.08, 0.06, 0.06, 8, Vector3(0, 0.22, -0.24), Color.WHITE, forward)
			for sx: float in [-0.13, 0.13]:
				e.box(Vector3(0.07, 0.07, 0.05), 0.02, Vector3(sx, 0.05, -0.21))
	if str(data.get("style", "")) == "ghost":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = 0.45
		mat.emission_enabled = true
		mat.emission = Color(0.4, 0.6, 0.7)
	_body = _mesh(self, b.mesh(), mat)
	_body.rotation.y = _yaw
	_mesh(_head, h.mesh(), mat)
	_mesh(_head, e.mesh(), glow)
	set_mark(false)   # si crea subito: un materiale nuovo a gioco avviato costa uno scatto


## La storia lo porta altrove (lo spostamento non si vede: succede quando il robot e' lontano o al caricamento).
func move_to(pos: Vector3, yaw_degrees: float) -> void:
	position = pos
	_yaw = deg_to_rad(yaw_degrees)
	_body.rotation.y = _yaw


## Il segno sopra la testa: questo personaggio ha qualcosa di nuovo da dire o da chiedere.
func set_mark(on: bool) -> void:
	if _mark == null:
		var k := MeshKit.new()
		k.frustum(0.0, 0.13, 0.16, 4)
		k.frustum(0.13, 0.0, 0.3, 4, Vector3(0, 0.16, 0))
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.85, 0.35)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.75, 0.25)
		m.emission_energy_multiplier = 1.8
		_mark = _mesh(self, k.mesh(), m)
		_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.visible = on


func _process(delta: float) -> void:
	_t += delta
	if _mark != null and _mark.visible:
		_mark.position.y = 1.75 + sin(_t * 3.0) * 0.07
		_mark.rotation.y = _t * 1.6
	_head.position.y = float(HEAD_Y.get(str(data.get("style", "")), 0.92)) + sin(_t * 1.8 + _yaw) * 0.025
	var near := target != null and target.global_position.distance_to(global_position) < 2.4
	if not _walk.is_empty() and not near:
		_stroll(delta)
	var want := _yaw + sin(_t * 0.6) * 0.25
	if target != null:
		var d := target.global_position - global_position
		d.y = 0.0
		if d.length() < 5.0 and d.length() > 0.1:
			want = atan2(-d.x, -d.z)
	_head.rotation.y = lerp_angle(_head.rotation.y, want, 1.0 - exp(-5.0 * delta))


func _mesh(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.visibility_range_end = 30.0
	parent.add_child(mi)
	return mi


func _stroll(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		return
	var to := _walk[_leg] - position
	to.y = 0.0
	if to.length() < 0.1:
		_leg = (_leg + 1) % _walk.size()
		_pause = 1.5 + 2.5 * absf(sin(_t * 7.3))
		return
	position += to.normalized() * minf(WALK_SPEED * delta, to.length())
	_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * delta))
	_body.rotation.y = _yaw
	_body.position.y = absf(sin(_t * 6.0)) * 0.04
