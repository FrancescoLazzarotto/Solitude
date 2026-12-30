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
	if str(data.get("style", "")) not in ["citizen", "ghost"]:
		b.tint = mat.albedo_color
		h.tint = mat.albedo_color
		mat.albedo_color = Color.WHITE
	match str(data.get("style", "")):
		"compass":   # una bussola su un treppiede: quadrante inclinato e ago
			var tilt := Basis(Vector3.RIGHT, -0.75)
			for i in range(3):
				var r := Basis(Vector3.UP, TAU * i / 3.0)
				b.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.06, 0.01), Vector2(0.05, 0.06), Vector2(0.032, 0.35), Vector2(0.045, 0.62), Vector2(0.0, 0.64)]), 9, r * Vector3(0.36, 0, 0), dark, dark.lightened(0.15), r * Basis(Vector3.BACK, 0.45))
			b.lathe(PackedVector2Array([Vector2(0.0, 0.42), Vector2(0.1, 0.44), Vector2(0.2, 0.54), Vector2(0.24, 0.68), Vector2(0.18, 0.8), Vector2(0.0, 0.84)]), 16, Vector3.ZERO, Color(0.72, 0.72, 0.78), Color.WHITE)
			h.lathe(PackedVector2Array([Vector2(0.0, -0.09), Vector2(0.26, -0.07), Vector2(0.42, 0.02), Vector2(0.47, 0.1), Vector2(0.46, 0.17), Vector2(0.41, 0.19), Vector2(0.37, 0.15), Vector2(0.0, 0.14)]), 24, Vector3(0, 0.02, 0.06), Color(0.7, 0.7, 0.75), Color(1.1, 1.08, 1.0), tilt)
			h.frustum(0.355, 0.355, 0.012, 24, Vector3(0, 0.02, 0.06) + tilt * Vector3(0, 0.142, 0), Color(0.5, 0.56, 0.8), tilt)
			for i in range(8):   # le tacche del quadrante
				var turn := tilt * Basis(Vector3.UP, TAU * i / 8.0)
				h.box(Vector3(0.025 if i % 2 == 1 else 0.04, 0.014, 0.05 if i % 2 == 1 else 0.09), 0.005, Vector3(0, 0.02, 0.06) + turn * Vector3(0, 0.158, -0.29), Color(1.25, 1.2, 1.05), turn)
			h.blob(0.06, Vector3(0, 0.02, 0.06) + tilt * Vector3(0, 0.12, 0.5), Color(0.9, 0.9, 0.9), Color(1.2, 1.15, 1.0), 1.0, 0.0, 0, 10)   # l'anello per appenderla
			e.box(Vector3(0.06, 0.03, 0.4), 0.014, Vector3(0, 0.17, 0.0), Color.WHITE, tilt * Basis(Vector3.UP, 0.35))
			for sx: float in [-0.15, 0.15]:
				e.frustum(0.05, 0.05, 0.03, 12, Vector3(sx, 0.115, -0.15), Color.WHITE, tilt)
		"scribe":   # uno scriba: tonaca morbida, colletto, cappuccio che ricade, libro aperto fra le mani
			for sx: float in [-0.13, 0.13]:
				b.blob(0.11, Vector3(sx, 0.06, -0.24), dark, dark.lightened(0.08), 0.6, 0.0, 0, 9)
			b.lathe(PackedVector2Array([Vector2(0.0, 0.03), Vector2(0.4, 0.03), Vector2(0.44, 0.09), Vector2(0.39, 0.3), Vector2(0.29, 0.62), Vector2(0.22, 0.84), Vector2(0.0, 0.9)]), 18, Vector3.ZERO, Color(0.55, 0.55, 0.66), Color(1.08, 1.05, 1.05), Basis.IDENTITY, 0.045, 4)
			b.lathe(PackedVector2Array([Vector2(0.4, 0.07), Vector2(0.452, 0.085), Vector2(0.44, 0.15), Vector2(0.4, 0.16)]), 18, Vector3.ZERO, Color(1.35, 1.2, 0.6), Color(1.45, 1.3, 0.7), Basis.IDENTITY, 0.045, 4)   # l'orlo dorato
			b.lathe(PackedVector2Array([Vector2(0.14, 0.78), Vector2(0.27, 0.79), Vector2(0.29, 0.86), Vector2(0.17, 0.94)]), 14, Vector3.ZERO, dark, dark.lightened(0.18))
			for sx: float in [-1.0, 1.0]:   # maniche larghe verso il libro
				var arm := Basis(Vector3.BACK, 0.35 * sx) * Basis(Vector3.RIGHT, 0.95)
				b.lathe(PackedVector2Array([Vector2(0.0, -0.4), Vector2(0.12, -0.38), Vector2(0.1, -0.2), Vector2(0.06, 0.0), Vector2(0.0, 0.03)]), 11, Vector3(0.22 * sx, 0.74, 0.0), Color(0.72, 0.72, 0.82), Color.WHITE, arm)
				b.blob(0.055, Vector3(0.22 * sx, 0.74, 0) + arm * Vector3(0, -0.42, 0), dark.lightened(0.3), dark.lightened(0.4), 1.0, 0.0, 0, 8)
			var open_ := Basis(Vector3.RIGHT, -0.45)
			for sx: float in [-1.0, 1.0]:
				b.box(Vector3(0.23, 0.03, 0.3), 0.012, Vector3(0.112 * sx, 0.6, -0.42), Color(0.75, 0.32, 0.3), open_ * Basis(Vector3.BACK, 0.16 * sx))
				b.box(Vector3(0.2, 0.03, 0.26), 0.012, Vector3(0.106 * sx, 0.622, -0.415), Color(1.7, 1.62, 1.3), open_ * Basis(Vector3.BACK, 0.16 * sx))
			h.blob(0.25, Vector3(0, 0.16, 0.03), Color(0.8, 0.8, 0.88), Color(1.12, 1.1, 1.08), 0.98, 0.0, 0, 16)
			h.blob(0.185, Vector3(0, 0.14, -0.085), Color(0.13, 0.12, 0.2), Color(0.17, 0.16, 0.26), 0.95, 0.0, 0, 14)   # il buio nel cappuccio
			h.lathe(PackedVector2Array([Vector2(0.24, 0.0), Vector2(0.26, 0.06), Vector2(0.2, 0.2), Vector2(0.1, 0.36), Vector2(0.03, 0.47), Vector2(0.0, 0.48)]), 14, Vector3(0, 0.2, 0.05), Color(0.95, 0.95, 1.0), Color(1.12, 1.08, 1.05), Basis(Vector3.RIGHT, 0.5))
			for sx: float in [-0.075, 0.075]:
				e.blob(0.042, Vector3(sx, 0.16, -0.245), Color.WHITE, Color.WHITE, 1.25, 0.0, 0, 9)
		"level":   # una livella da muratore: corpo a botte, testa lunga con la bolla
			b.lathe(PackedVector2Array([Vector2(0.0, 0.14), Vector2(0.2, 0.15), Vector2(0.3, 0.26), Vector2(0.32, 0.42), Vector2(0.26, 0.6), Vector2(0.16, 0.68), Vector2(0.0, 0.7)]), 16, Vector3.ZERO, Color(0.7, 0.7, 0.75), Color(1.05, 1.05, 1.0))
			b.lathe(PackedVector2Array([Vector2(0.28, 0.33), Vector2(0.335, 0.34), Vector2(0.335, 0.4), Vector2(0.28, 0.41)]), 16, Vector3.ZERO, dark, dark.lightened(0.1))   # il cinturone
			b.box(Vector3(0.12, 0.1, 0.05), 0.02, Vector3(0, 0.37, -0.33), Color(1.5, 1.3, 0.6))
			for sx: float in [-1.0, 1.0]:
				b.box(Vector3(0.17, 0.14, 0.26), 0.055, Vector3(0.15 * sx, 0.07, -0.04), dark)
				b.lathe(PackedVector2Array([Vector2(0.0, -0.28), Vector2(0.07, -0.26), Vector2(0.055, -0.1), Vector2(0.045, 0.0), Vector2(0.0, 0.03)]), 9, Vector3(0.29 * sx, 0.55, 0.0), dark, Color.WHITE, Basis(Vector3.BACK, 0.35 * sx))
			h.box(Vector3(1.04, 0.24, 0.27), 0.085)
			for sx: float in [-1.0, 1.0]:
				h.box(Vector3(0.09, 0.27, 0.3), 0.04, Vector3(0.49 * sx, 0, 0), dark.lightened(0.15))
			h.box(Vector3(0.42, 0.15, 0.04), 0.018, Vector3(0, 0.01, -0.125), dark)
			h.lathe(PackedVector2Array([Vector2(0.27, 0.0), Vector2(0.28, 0.025), Vector2(0.2, 0.05), Vector2(0.17, 0.12), Vector2(0.1, 0.17), Vector2(0.0, 0.18)]), 16, Vector3(0, 0.11, 0), Color(1.4, 0.8, 0.28), Color(1.75, 1.05, 0.38))   # il casco
			e.box(Vector3(0.34, 0.1, 0.06), 0.03, Vector3(0, 0.01, -0.135))
			for sx: float in [-0.34, 0.34]:
				e.blob(0.042, Vector3(sx, 0.02, -0.13), Color.WHITE, Color.WHITE, 1.2, 0.0, 0, 9)
		"drop":   # una goccia con gli stivali
			for sx: float in [-0.14, 0.14]:
				b.box(Vector3(0.18, 0.11, 0.28), 0.05, Vector3(sx, 0.055, -0.04), Color(1.5, 0.9, 0.28))
				b.lathe(PackedVector2Array([Vector2(0.07, 0.05), Vector2(0.085, 0.2), Vector2(0.1, 0.23), Vector2(0.0, 0.24)]), 10, Vector3(sx, 0, 0.02), Color(1.5, 0.9, 0.28), Color(1.75, 1.15, 0.4))
			b.blob(0.1, Vector3(0, 0.3, 0), Color.WHITE, Color.WHITE, 0.6, 0.0, 0, 10)
			h.lathe(PackedVector2Array([Vector2(0.0, -0.36), Vector2(0.2, -0.33), Vector2(0.33, -0.22), Vector2(0.37, -0.06), Vector2(0.33, 0.1), Vector2(0.22, 0.26), Vector2(0.11, 0.4), Vector2(0.04, 0.5), Vector2(0.0, 0.54)]), 20, Vector3.ZERO, Color(0.75, 0.8, 0.95), Color(1.3, 1.3, 1.3))
			h.blob(0.07, Vector3(-0.17, 0.1, -0.24), Color(1.6, 1.6, 1.6), Color(1.8, 1.8, 1.8), 1.4, 0.0, 0, 9)   # il riflesso
			for sx: float in [-1.0, 1.0]:
				h.blob(0.075, Vector3(0.36 * sx, -0.12, -0.04), Color(0.95, 0.95, 1.0), Color(1.1, 1.1, 1.1), 1.3, 0.0, 0, 9)
				e.blob(0.048, Vector3(0.12 * sx, -0.02, -0.335), Color.WHITE, Color.WHITE, 1.35, 0.0, 0, 9)
		"lamp":   # un lampione che cammina
			b.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.33, 0.0), Vector2(0.35, 0.05), Vector2(0.27, 0.11), Vector2(0.12, 0.17), Vector2(0.07, 0.26), Vector2(0.055, 0.6), Vector2(0.075, 0.66), Vector2(0.055, 0.72), Vector2(0.05, 0.92), Vector2(0.0, 0.95)]), 16, Vector3.ZERO, dark, dark.lightened(0.2))
			b.lathe(PackedVector2Array([Vector2(0.05, 0.86), Vector2(0.18, 0.93), Vector2(0.25, 1.02), Vector2(0.24, 1.07), Vector2(0.0, 1.07)]), 14, Vector3.ZERO, Color(0.8, 0.8, 0.85), Color(1.05, 1.05, 1.0))
			for sx: float in [-1.0, 1.0]:   # le braccia: due ganci
				b.lathe(PackedVector2Array([Vector2(0.0, -0.26), Vector2(0.05, -0.24), Vector2(0.03, -0.1), Vector2(0.03, 0.0), Vector2(0.0, 0.02)]), 8, Vector3(0.05 * sx, 0.74, 0.0), dark.lightened(0.25), dark, Basis(Vector3.BACK, 0.9 * sx))
			for i in range(4):
				var r := Basis(Vector3.UP, TAU * (i + 0.5) / 4.0)
				h.box(Vector3(0.05, 0.44, 0.05), 0.018, r * Vector3(0.24, 0.1, 0), dark, r)
			h.lathe(PackedVector2Array([Vector2(0.0, 0.3), Vector2(0.36, 0.29), Vector2(0.38, 0.33), Vector2(0.24, 0.42), Vector2(0.1, 0.5), Vector2(0.05, 0.56), Vector2(0.0, 0.57)]), 16, Vector3.ZERO, Color(0.8, 0.8, 0.85), Color(1.1, 1.08, 1.0))
			h.blob(0.05, Vector3(0, 0.6, 0), Color(1.2, 1.1, 0.8), Color(1.4, 1.25, 0.9), 1.0, 0.0, 0, 9)
			e.lathe(PackedVector2Array([Vector2(0.0, -0.08), Vector2(0.13, -0.06), Vector2(0.18, 0.06), Vector2(0.13, 0.18), Vector2(0.04, 0.29), Vector2(0.0, 0.31)]), 14, Vector3.ZERO)
		"bell":   # una campana col cappello a punta
			for sx: float in [-0.15, 0.15]:
				b.blob(0.1, Vector3(sx, 0.05, -0.06), dark, dark.lightened(0.1), 0.6, 0.0, 0, 9)
			b.lathe(PackedVector2Array([Vector2(0.0, 0.1), Vector2(0.44, 0.09), Vector2(0.51, 0.12), Vector2(0.49, 0.19), Vector2(0.39, 0.3), Vector2(0.32, 0.5), Vector2(0.27, 0.7), Vector2(0.17, 0.82), Vector2(0.0, 0.85)]), 22, Vector3.ZERO, Color(0.75, 0.75, 0.78), Color(1.1, 1.1, 1.05))
			for y: Vector2 in [Vector2(0.24, 0.45), Vector2(0.56, 0.31)]:   # le fasce fuse
				b.lathe(PackedVector2Array([Vector2(y.y - 0.02, y.x - 0.025), Vector2(y.y + 0.012, y.x - 0.02), Vector2(y.y + 0.006, y.x + 0.02), Vector2(y.y - 0.03, y.x + 0.025)]), 22, Vector3.ZERO, Color(1.3, 1.25, 1.1), Color(1.4, 1.35, 1.15))
			h.blob(0.22, Vector3(0, 0.0, 0), Color(0.95, 0.88, 0.82), Color(1.25, 1.15, 1.05), 0.95, 0.0, 0, 16)
			h.lathe(PackedVector2Array([Vector2(0.0, 0.09), Vector2(0.36, 0.07), Vector2(0.38, 0.1), Vector2(0.24, 0.15), Vector2(0.17, 0.3), Vector2(0.08, 0.48), Vector2(0.02, 0.6), Vector2(0.0, 0.61)]), 18, Vector3(0, 0, 0.01), dark, dark.lightened(0.2), Basis(Vector3.RIGHT, 0.16))
			h.lathe(PackedVector2Array([Vector2(0.2, 0.13), Vector2(0.235, 0.15), Vector2(0.2, 0.2)]), 18, Vector3(0, 0, 0.01), Color(1.5, 1.2, 0.5), Color(1.5, 1.2, 0.5), Basis(Vector3.RIGHT, 0.16))
			h.blob(0.05, Vector3(0, -0.08, -0.215), Color(0.9, 0.75, 0.65), Color(1.1, 0.9, 0.78), 0.9, 0.0, 0, 9)
			for sx: float in [-0.085, 0.085]:
				e.blob(0.036, Vector3(sx, 0.0, -0.205), Color.WHITE, Color.WHITE, 1.3, 0.0, 0, 9)
		"cast", "ghost":   # la sagoma del Cartografo: di gesso crepato, o di sola luce
			b.lathe(PackedVector2Array([Vector2(0.0, 0.1), Vector2(0.22, 0.12), Vector2(0.31, 0.22), Vector2(0.32, 0.36), Vector2(0.25, 0.54), Vector2(0.15, 0.64), Vector2(0.0, 0.66)]), 18, Vector3.ZERO, Color(0.72, 0.72, 0.76), Color(1.02, 1.02, 1.0))
			for sx: float in [-1.0, 1.0]:
				b.blob(0.11, Vector3(0.33 * sx, 0.5 if sx > 0.0 else 0.4, 0), Color(0.7, 0.7, 0.74), Color(0.92, 0.92, 0.92), 1.1, 0.0, 0, 10)
				b.box(Vector3(0.2, 0.13, 0.3), 0.055, Vector3(0.15 * sx, 0.065, -0.04), Color(0.8, 0.8, 0.8))
			h.lathe(PackedVector2Array([Vector2(0.0, -0.24), Vector2(0.18, -0.22), Vector2(0.29, -0.12), Vector2(0.31, 0.0), Vector2(0.27, 0.12), Vector2(0.15, 0.21), Vector2(0.0, 0.24)]), 20, Vector3.ZERO, Color(0.8, 0.8, 0.84), Color(1.08, 1.08, 1.05))
			h.box(Vector3(0.42, 0.18, 0.1), 0.05, Vector3(0, -0.02, -0.27), Color(0.32, 0.32, 0.38))
			h.frustum(0.022, 0.018, 0.16, 8, Vector3(0, 0.22, 0), Color(0.7, 0.7, 0.7))
			h.blob(0.045, Vector3(0, 0.4, 0), Color(0.85, 0.85, 0.85), Color.WHITE, 1.0, 0.0, 0, 9)
			for i in range(3):   # la crepa
				h.box(Vector3(0.016, 0.1, 0.02), 0.004, Vector3(0.14 + 0.03 * (i % 2), 0.17 - 0.07 * i, -0.2 - 0.03 * i), Color(0.35, 0.34, 0.4), Basis(Vector3.BACK, 0.6 - 1.1 * (i % 2)))
			for sx: float in [-0.1, 0.1]:
				e.box(Vector3(0.09, 0.09, 0.05), 0.025, Vector3(sx, -0.02, -0.31))
		"note":   # un foglietto piegato che cammina
			for sx: float in [-0.11, 0.11]:
				b.frustum(0.024, 0.024, 0.32, 8, Vector3(sx, 0.03, 0), dark)
				b.box(Vector3(0.11, 0.06, 0.19), 0.028, Vector3(sx, 0.03, -0.05), dark)
			h.box(Vector3(0.62, 0.74, 0.035), 0.012, Vector3(0, -0.02, 0))
			h.box(Vector3(0.22, 0.03, 0.22), 0.012, Vector3(0.2, 0.34, -0.09), Color(0.85, 0.82, 0.74), Basis(Vector3.RIGHT, 0.7))
			for i in range(3):
				h.box(Vector3(0.4 - 0.08 * i, 0.025, 0.012), 0.004, Vector3(-0.03 - 0.03 * i, -0.12 - 0.09 * i, -0.022), Color(0.3, 0.32, 0.45))
			for sx: float in [-1.0, 1.0]:
				h.box(Vector3(0.16, 0.035, 0.03), 0.014, Vector3(0.36 * sx, -0.1, 0), dark, Basis(Vector3.BACK, 0.7 * sx))
				e.blob(0.042, Vector3(0.12 * sx, 0.12, -0.03), Color.WHITE, Color.WHITE, 1.35, 0.0, 0, 9)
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
			b.lathe(PackedVector2Array([Vector2(0.0, 0.1), Vector2(0.27, 0.11), Vector2(0.38, 0.24), Vector2(0.4, 0.42), Vector2(0.33, 0.62), Vector2(0.2, 0.73), Vector2(0.0, 0.76)]), 18, Vector3.ZERO, Color(0.65, 0.65, 0.7), Color(1.08, 1.05, 1.0))
			b.blob(0.27, Vector3(0, 0.36, -0.17), Color(1.0, 0.95, 0.88), Color(1.3, 1.2, 1.08), 0.95, 0.0, 0, 14)   # la pancia chiara
			for sx: float in [-1.0, 1.0]:
				b.lathe(PackedVector2Array([Vector2(0.0, -0.08), Vector2(0.09, -0.06), Vector2(0.12, 0.08), Vector2(0.15, 0.22), Vector2(0.12, 0.33), Vector2(0.0, 0.36)]), 11, Vector3(0.42 * sx, 0.46, 0.0), Color.WHITE, dark, Basis(Vector3.RIGHT, -2.3))
				for i in range(3):   # unghioni
					b.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.032, 0.01), Vector2(0.024, 0.08), Vector2(0.0, 0.14)]), 7, Vector3((0.36 + 0.06 * i) * sx, 0.24, -0.26), Color(1.5, 1.4, 1.2), Color(1.7, 1.6, 1.4), Basis(Vector3.RIGHT, -2.5))
				b.box(Vector3(0.22, 0.13, 0.32), 0.055, Vector3(0.18 * sx, 0.065, -0.06), dark)
			h.blob(0.25, Vector3(0, 0.0, 0), Color(0.85, 0.85, 0.88), Color(1.05, 1.05, 1.02), 0.88, 0.0, 0, 16)
			h.lathe(PackedVector2Array([Vector2(0.0, 0.11), Vector2(0.29, 0.1), Vector2(0.31, 0.13), Vector2(0.25, 0.17), Vector2(0.2, 0.27), Vector2(0.1, 0.33), Vector2(0.0, 0.34)]), 18, Vector3.ZERO, Color(1.9, 0.95, 0.28), Color(2.3, 1.25, 0.4))
			h.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.12, 0.0), Vector2(0.1, 0.1), Vector2(0.05, 0.19), Vector2(0.0, 0.2)]), 12, Vector3(0, -0.07, -0.16), Color(1.1, 1.0, 1.0), Color(1.25, 1.05, 1.05), forward)
			h.blob(0.05, Vector3(0, -0.055, -0.36), Color(1.3, 0.75, 0.75), Color(1.5, 0.9, 0.9), 0.9, 0.0, 0, 9)
			h.frustum(0.09, 0.08, 0.06, 12, Vector3(0, 0.2, -0.19), dark, forward)
			e.frustum(0.065, 0.055, 0.03, 12, Vector3(0, 0.2, -0.24), Color.WHITE, forward)
			for sx: float in [-0.12, 0.12]:
				e.blob(0.038, Vector3(sx, 0.045, -0.22), Color.WHITE, Color.WHITE, 1.2, 0.0, 0, 9)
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
