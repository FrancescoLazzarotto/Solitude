extends Node3D
## I Fogli (fold_data.gd): strisce di carta sospese nel buio. Il tasto mappa alza la telecamera finche' il mondo diventa la
## mappa; da li' si sceglie una striscia e la si piega: si chiude come un libro e le due vicine si toccano.
## La striscia su cui sta il robot non si muove mai: sono le altre a scorrere verso di lui.
## Un foglio alla volta e' costruito; fuori dai Fogli questo nodo tiene solo le porte.

signal sheet_done(id: String)

const Data := preload("res://scripts/fold_data.gd")
const Paper := preload("res://scripts/paper_kit.gd")
const MeshKit := preload("res://scripts/mesh_kit.gd")
const LevelArt := preload("res://scripts/level_art.gd")
const Crane := preload("res://scripts/crane.gd")
const Shears := preload("res://scripts/shears.gd")
const Lang := preload("res://scripts/lang.gd")
const Bindings := preload("res://scripts/bindings.gd")
const SheetShader := preload("res://shaders/sheet.gdshader")

const HOME := Vector3(220.0, 0.0, 0.0)   ## lontano da tutto: la mappa e il validatore non ne sanno nulla
const ZONE := {"id": "fold", "min": [120.0, -80.0], "max": [320.0, 80.0], "ambient": [0.66, 0.66, 0.78], "sun": [1.0, 0.94, 0.82], "fog": [0.05, 0.055, 0.12]}
const THICK := 0.35
const FOLD_SECS := 0.95
const WALL_H := 1.7
const REGROW := 13.0          ## secondi prima che una striscia tagliata si ridisegni
const VIEW_SPEED := 2.6
const VIEW_PITCH := 74.0

var game: Node                ## main.gd
var sheet: Dictionary = {}    ## foglio in cui si e' ({}: nel mondo)
var strips: Array[Dictionary] = []
var folded := -1              ## una mano sola: una piega alla volta
var folding := -1.0           ## >= 0: si sta piegando (secondi)
var viewing := false
var view := 0.0               ## 0 = gioco, 1 = mappa
var pick := 1
var crane: Node3D
var shears: Node3D
var opened_gates: Array[String] = []
var folds_made := 0

var _root: Node3D
var _depth := 10.0
var _from: Array[float] = []
var _to: Array[float] = []
var _hero_strip := 0
var _crushed := false
var _riders: Array = []       ## [chi, striscia, quanto dentro (0-1)]: deciso quando la piega comincia
var _foes: Array = []
var _gates := {}
var _levers := {}
var _halves: Array[Dictionary] = []
var _chest: Node3D
var _cursor: Node3D
var _cursor_mats: Array[StandardMaterial3D] = []
var _doors: Array[Dictionary] = []
var _frozen: Array = []
var _ink_mat: ShaderMaterial
var _line_mat: StandardMaterial3D
var _gold: StandardMaterial3D
var _path_mat: StandardMaterial3D
var _busy_travel := false
var _bridge: Node3D
var _nav_t := 0.0
var _stood := Vector3.ZERO    ## ultimo punto di terra ferma sotto i piedi
var _back: Node3D             ## Grinza ripiegata, nel cortile, a storia finita
var _back_it: Node3D
var _said: Array[String] = []
var _order := 0                ## pieghe giuste di fila (il segreto di Grinza)


func setup(p_game: Node) -> void:
	game = p_game
	(game._level["zones"] as Array).append(ZONE)
	_ink_mat = _paper_mat(3.0)
	_ink_mat.set_shader_parameter("wet", 1.0)
	_line_mat = StandardMaterial3D.new()
	_line_mat.albedo_color = Color(0.14, 0.17, 0.28)
	_line_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gold = StandardMaterial3D.new()
	_gold.albedo_color = Color(1.0, 0.82, 0.4)
	_gold.emission_enabled = true
	_gold.emission = Color(1.0, 0.75, 0.3)
	_gold.emission_energy_multiplier = 0.7
	_path_mat = StandardMaterial3D.new()
	_path_mat.albedo_color = Color(0.62, 0.16, 0.12)
	_path_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	for s: Dictionary in Data.SHEETS:
		var page := _page(self, s["door"], 0.0)
		var it: Node3D = game._make_interactable(page, Vector3.ZERO, "Entra nel foglio", 1.9, enter.bind(str(s["id"])))
		_doors.append({"id": str(s["id"]), "node": page, "it": it, "needs": str(s["needs"])})
	_back = Crane.new()
	_back.perch = true
	_back.marks = true
	_back.scale = Vector3.ONE * 1.7
	_back.position = Vector3(-2.2, 0.75, 3.6)
	add_child(_back)
	_back_it = game._make_interactable(_back, Vector3(0, -0.7, 0), "Parla con Grinza", 1.9, func() -> void: say("friend" if "fold_name" in game.flags else "back", false))
	refresh()


## Quali porte si vedono: ogni foglio si trova dopo aver finito quello prima.
func refresh() -> void:
	for d: Dictionary in _doors:
		var on: bool = d["needs"] == "" or game.keys.has(d["needs"])
		(d["node"] as Node3D).visible = on
		d["it"].enabled = on
	var home: bool = game.keys.has("fold4")
	_back.visible = home
	_back_it.enabled = home


func active() -> bool:
	return not sheet.is_empty()


## Vero mentre comanda la mappa: il robot e' fermo e i tasti scelgono la striscia.
func busy() -> bool:
	return viewing or view > 0.02 or folding >= 0.0 or _busy_travel


func prompt() -> String:
	if not viewing or folding >= 0.0:
		return ""
	if can_fold(pick):
		return "[%s] %s" % [game._interact_label(), Lang.t("Piega") if pick != folded else Lang.t("Riapri")]
	if pick == strip_at(game.player.global_position):
		return Lang.t("Ci sei sopra tu")
	if bool(strips[pick]["torn"]):
		return Lang.t("Lo strappo è troppo largo")
	return Lang.t("Il bordo del foglio non si piega")


# --- Entrare e uscire ------------------------------------------------------

func enter(id: String) -> void:
	if _busy_travel or game._dying or game._travelling:
		return
	_busy_travel = true
	Audio.play(&"page_open", game.player.global_position, 2.0, 0.7)
	await game.hud.fade(1.0, 0.45)
	build(id)
	await game.hud.fade(0.0, 0.6)
	_busy_travel = false
	game.hud.show_zone(Lang.t(str(sheet["name"])))
	await get_tree().create_timer(0.9).timeout
	if active() and sheet["id"] == id:
		say(str(sheet["arrive"]))
		if id == "fold1" and "hint" not in _said:
			_said.append("hint")
			game.hud.toast(Lang.t("[%s] guarda il foglio dall'alto e scegli cosa piegare.") % _key(), 7.0)


func _key() -> String:
	if game.tips.device == "pad":
		return "Back"
	var k := Bindings.current_label("toggle_map")
	return k if k != "" else "M"


## Costruisce il foglio e ci mette il robot (senza dissolvenze: lo usano anche i test).
func build(id: String) -> void:
	clear()
	sheet = Data.by_id(id)
	_depth = float(sheet["depth"])
	_root = Node3D.new()
	_root.position = HOME
	_root.rotation.y = PI * 0.5   # si cammina verso l'alto a destra dello schermo
	add_child(_root)
	for i in range((sheet["strips"] as Array).size()):
		_build_strip(i, sheet["strips"][i])
	for h: Dictionary in sheet["halves"]:
		_build_half(h)
	_build_cursor()
	_place(0, 0.0)
	crane = Crane.new()
	crane.opened = Data.SHEETS.find(sheet)
	crane.target = game.player
	crane.scale = Vector3.ONE * 1.35
	add_child(crane)
	var at := hero_spot()
	game.player.teleport_to(at)
	_stood = at
	crane.global_position = at + Vector3(-1.2, 2.0, -1.2)
	for i in range(strips.size()):
		for it: Array in sheet["strips"][i]["items"]:
			if it[0] == "foe":
				_foes.append(game._spawn_enemy(world(i, float(it[2]), float(it[3])), str(it[1])))
	if sheet.has("boss") and not game.keys.has(id):
		shears = Shears.new()
		shears.sheet = self
		shears.home = int(sheet["boss"])
		add_child(shears)
	elif sheet.has("boss"):
		_open_bridge(true)
	game._snap_camera()
	pick = 1


func clear() -> void:
	viewing = false
	view = 0.0
	folding = -1.0
	folded = -1
	_thaw()
	for e: Node in _foes:
		game.enemies.erase(e)
		e.queue_free()
	_foes.clear()
	for n: Variant in [_root, crane, shears]:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_root = null
	crane = null
	shears = null
	_bridge = null
	_chest = null
	_cursor = null
	strips.clear()
	_halves.clear()
	_gates.clear()
	_levers.clear()
	opened_gates.clear()
	sheet = {}


## Esce dal foglio, davanti alla porta da cui si era entrati. `done`: si e' arrivati in fondo.
func leave(done: bool) -> void:
	if _busy_travel or not active():
		return
	_busy_travel = true
	var id := str(sheet["id"])
	var door: Vector3 = sheet["door"]
	Audio.play(&"page_close", game.player.global_position, 2.0, 0.7)
	await game.hud.fade(1.0, 0.45)
	clear()
	game.player.teleport_to(door + Vector3(0.9, 0.05, 1.1))
	game._snap_camera()
	if done:
		_reward(id)
	await game.hud.fade(0.0, 0.6)
	_busy_travel = false


func _reward(id: String) -> void:
	if game.keys.has(id):
		return
	game.grant_key(id)
	Audio.play(&"item_get", null, -2.0)
	match id:
		"fold1":
			game.hud.toast(Lang.t("Hai imparato a PIEGARE.\nRiposa a un santuario e apri la mappa: puoi farne toccare un altro in cui hai già riposato."), 8.0)
		"fold2":
			game.hud.toast(Lang.t("Una fiaschetta era rimasta fra due pagine: fiaschette massime +1."), 6.0)
			game.player.add_max_flasks(1)
		"fold3":
			game.hud.toast(Lang.t("Le mani ricordano il mestiere: stamina massima +20."), 6.0)
			game.player.add_max_stamina(20.0)
		"fold4":
			game.hud.toast(Lang.t("Hai ripiegato Grinza. Una piega in più, dove prima c'era il tuo nome: salute massima +1."), 8.0)
			game.player.add_max_hp(1)
	game._sync_hud()
	refresh()
	game._autosave()
	sheet_done.emit(id)


## Caduto nel buio fra le strisce: si torna dove si stava (mai dall'altra parte: cadere non deve essere una scorciatoia).
func recover() -> void:
	game.player.fall_recover_at(nearest_land(_stood))
	game._snap_camera()
	if "fell" not in _said:
		_said.append("fell")
		game.hud.toast(Lang.t("Grinza ti ha ripreso per la sciarpa."), 3.0)


## Dopo una caduta mortale il foglio ricomincia da capo (non il mondo).
func restart() -> void:
	var id := str(sheet["id"])
	game.player.revive(HOME)
	build(id)


func hero_spot() -> Vector3:
	return world(0, float(sheet["hero"][0]), float(sheet["hero"][1]))


func say(id: String, once := true) -> void:
	if (once and id in _said) or not Data.TALK.has(id) or not game.scenes_auto:
		return
	_said.append(id)
	game._choice_handler = Callable()
	game.dialogue.start("Grinza", Color(0.95, 0.72, 0.6), Data.TALK[id], 1.35)


# --- Geometria -------------------------------------------------------------

func world(i: int, x: float, z: float, y := 0.05) -> Vector3:
	return _root.global_transform * Vector3(float(strips[i]["x"]) + x, y, z)


func local(pos: Vector3) -> Vector3:
	return _root.global_transform.affine_inverse() * pos


func strip_at(pos: Vector3) -> int:
	var x := local(pos).x
	var best := 0
	for i in range(strips.size()):
		if width(i) > 0.05 and x >= float(strips[i]["x"]):
			best = i
	return best


func width(i: int) -> float:
	return float(strips[i]["w"]) * cos(float(strips[i]["ang"]))


func has_land(i: int) -> bool:
	return bool(strips[i]["land"]) and not bool(strips[i]["gone"]) and i != folded


func nearest_land(pos: Vector3) -> Vector3:
	var l := local(pos)
	var best := 0
	var dist := INF
	for i in range(strips.size()):
		if has_land(i):
			var d := absf(float(strips[i]["x"]) + float(strips[i]["w"]) * 0.5 - l.x)
			if d < dist:
				dist = d
				best = i
	return world(best, float(strips[best]["w"]) * 0.5, clampf(l.z, -_depth * 0.5 + 2.0, _depth * 0.5 - 2.0))


func _paper_mat(s: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SheetShader
	m.set_shader_parameter("noise_tex", game._noise)
	m.set_shader_parameter("seed", s)
	return m


func _build_strip(i: int, d: Dictionary) -> void:
	var node := Node3D.new()
	_root.add_child(node)
	var rec := {"w": float(d["w"]), "node": node, "ang": 0.0, "x": 0.0, "land": false, "torn": bool(d.get("torn", false)), "gone": false, "t": 0.0,
		"halves": [], "stand": [], "shapes": [], "ink": [], "printed": false, "mat": _paper_mat(float(i) + Data.SHEETS.find(sheet) * 9.0), "tint": d["tint"]}
	for side in range(2):   # 0: incernierata alla vicina di sinistra, 1: a quella di destra
		var h := Node3D.new()
		node.add_child(h)
		rec["halves"].append(h)
		var stand := Node3D.new()
		h.add_child(stand)
		rec["stand"].append(stand)
	strips.append(rec)
	var half := float(d["w"]) * 0.5
	var cards: Array[SurfaceTool] = [SurfaceTool.new(), SurfaceTool.new()]
	var count := [0, 0]
	for st in cards:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for it: Array in d["items"]:
		match str(it[0]):
			"land":
				rec["land"] = true
				_slab(rec, 0.0, rec["w"], -_depth * 0.5, _depth * 0.5, rec["mat"])
				_trail(rec, i)
			"slab":
				_slab(rec, it[1], it[2], it[3], it[4], rec["mat"])
			"ink":
				rec["ink"].append(it)
				_slab(rec, it[1], it[2], it[3], it[4], _ink_mat)
			"wall":
				_wall(rec, float(it[1]), float(it[2]), float(it[3]))
			"gate":
				_gates[str(it[1])] = _wall(rec, float(it[2]), float(it[3]), float(it[4]), true)
			"lever":
				_lever(rec, str(it[1]), float(it[2]), float(it[3]))
			"page":
				var side := 0 if float(it[2]) < half else 1
				var page := _page(rec["stand"][side], Vector3(_in_half(rec, side, float(it[2])), 0, float(it[3])), PI * 0.5)
				var out := str(it[1]) == "out"
				game._make_interactable(page, Vector3.ZERO, "Segui il foglio fino in fondo" if out else "Torna indietro", 1.8, _on_page.bind(out))
			"pine", "hill", "house", "flag":
				var side := 0 if float(it[1]) < half else 1
				var at := Vector3(_in_half(rec, side, float(it[1])), 0, float(it[2]))
				Paper.popup(cards[side], str(it[0]), at, float(it[3]))
				count[side] += 1
				if str(it[0]) != "flag":
					_solid(rec, side, game._box_collision(Vector3(0.7, 1.4, 0.7) * float(it[3]), at + Vector3(0, 0.7 * float(it[3]), 0)))
	for side in range(2):
		if count[side] > 0:
			var mi := MeshInstance3D.new()
			mi.mesh = cards[side].commit()
			mi.material_override = Paper.card_material()
			rec["stand"][side].add_child(mi)


## La x di un punto della striscia vista dalla sua meta' (quella destra ha la cerniera, cioe' lo zero, sul lato destro).
func _in_half(rec: Dictionary, side: int, x: float) -> float:
	return x if side == 0 else x - float(rec["w"])


func _solid(rec: Dictionary, side: int, cs: CollisionShape3D) -> void:
	var body := StaticBody3D.new()
	body.add_child(cs)
	rec["halves"][side].add_child(body)
	rec["shapes"].append(cs)


## Il sentiero tratteggiato delle mappe del tesoro: passa per il centro di ogni bordo, cosi' combacia comunque si pieghi.
func _trail(rec: Dictionary, i: int) -> void:
	var w := float(rec["w"])
	for side in range(2):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := int(round(w / 0.62))
		for k in range(n):
			var x := (k + 0.28) * w / n
			if (x < w * 0.5) != (side == 0):
				continue
			var line := PackedVector2Array()
			for e: float in [x, x + 0.34]:
				line.append(Vector2(_in_half(rec, side, e), 0.9 * sin(PI * e / w) * (1.0 if i % 2 == 0 else -1.0)))
			Paper.ribbon(st, line, 0.11, -99.0, 99.0, 0.015)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _path_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rec["halves"][side].add_child(mi)


## Un pezzo di terra; se attraversa la piega diventa due pezzi, uno per meta'.
func _slab(rec: Dictionary, x0: float, x1: float, z0: float, z1: float, mat: Material) -> Array:
	var made: Array = []
	var half := float(rec["w"]) * 0.5
	for side in range(2):
		var a := maxf(x0, 0.0 if side == 0 else half)
		var b := minf(x1, half if side == 0 else float(rec["w"]))
		if b - a < 0.01:
			continue
		var lo := Vector3(_in_half(rec, side, a), -THICK, z0)
		var hi := Vector3(_in_half(rec, side, b), 0.0, z1)
		var mi := MeshInstance3D.new()
		mi.mesh = _slab_mesh(lo, hi, a, float(rec["w"]), x0, x1, rec["tint"])
		mi.material_override = mat
		rec["halves"][side].add_child(mi)
		_solid(rec, side, game._box_collision(hi - lo, (lo + hi) * 0.5))
		made.append(mi)
	return made


## UV in metri sulla striscia; UV2 = distanza dal bordo del pezzo e dalla piega (la faccia sopra e' a quadretti, cosi' e' giusta ovunque).
func _slab_mesh(lo: Vector3, hi: Vector3, u0: float, w: float, x0: float, x1: float, tint: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := maxi(1, int(ceilf((hi.x - lo.x) / 0.5)))
	var nz := maxi(1, int(ceilf((hi.z - lo.z) / 0.5)))
	var add := func(p: Vector3, n: Vector3) -> void:
		var u := u0 + p.x - lo.x
		var top := n.y > 0.5
		st.set_normal(n)
		st.set_color(tint)
		st.set_uv(Vector2(u, p.z if top else p.y))
		st.set_uv2(Vector2(minf(minf(u - x0, x1 - u), minf(p.z - lo.z, hi.z - p.z)) if top else 0.0, absf(u - w * 0.5)))
		st.add_vertex(p)
	for ix in range(nx):
		for iz in range(nz):
			var xa := lerpf(lo.x, hi.x, float(ix) / nx)
			var xb := lerpf(lo.x, hi.x, float(ix + 1) / nx)
			var za := lerpf(lo.z, hi.z, float(iz) / nz)
			var zb := lerpf(lo.z, hi.z, float(iz + 1) / nz)
			var q := [Vector3(xa, 0, za), Vector3(xb, 0, za), Vector3(xb, 0, zb), Vector3(xa, 0, zb)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				add.call(q[k], Vector3.UP)
	var sides := [
		[Vector3(lo.x, 0, hi.z), Vector3(hi.x, 0, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z), Vector3.BACK],
		[Vector3(hi.x, 0, lo.z), Vector3(lo.x, 0, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3.FORWARD],
		[Vector3(hi.x, 0, hi.z), Vector3(hi.x, 0, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3.RIGHT],
		[Vector3(lo.x, 0, lo.z), Vector3(lo.x, 0, hi.z), Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, lo.y, lo.z), Vector3.LEFT],
		[Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, lo.y, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3.DOWN]]
	for s: Array in sides:
		for k: int in [0, 1, 2, 0, 2, 3]:
			add.call(s[k], s[4])
	return st.commit()


## Muro di carta lungo la striscia: un foglio in piedi con il bordo a merli. Ritorna {node, shape}.
func _wall(rec: Dictionary, x: float, z0: float, z1: float, gate := false) -> Dictionary:
	var side := 0 if x < float(rec["w"]) * 0.5 else 1
	var lx := _in_half(rec, side, x)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# La sagoma sta nel piano (x, y) e viene girata: la sua x diventa la z della striscia.
	var pts := PackedVector2Array([Vector2(z0, 0), Vector2(z1, 0), Vector2(z1, WALL_H)])
	if not gate:
		var n := maxi(2, int(round((z1 - z0) / 0.5)))
		for i in range(n - 1, 0, -1):
			var z := lerpf(z0, z1, float(i) / n)
			var odd := i % 2 == 1
			pts.append(Vector2(z, WALL_H - (0.22 if odd else 0.0)))
			pts.append(Vector2(z, WALL_H - (0.0 if odd else 0.22)))
	pts.append(Vector2(z0, pts[pts.size() - 1].y))
	var col := Color(0.62, 0.64, 0.74) if not gate else Color(0.85, 0.42, 0.34)
	for off: float in ([-0.09, 0.09] if not gate else [0.0]):
		Paper.cutout(st, pts, col, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(lx + off, 0, 0)), 0.06)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Paper.card_material()
	rec["stand"][side].add_child(mi)
	var cs: CollisionShape3D = game._box_collision(Vector3(0.36, 2.6, z1 - z0), Vector3(lx, 1.3, (z0 + z1) * 0.5))
	_solid(rec, side, cs)
	return {"node": mi, "shape": cs}


func _lever(rec: Dictionary, id: String, x: float, z: float) -> void:
	var side := 0 if x < float(rec["w"]) * 0.5 else 1
	var root := Node3D.new()
	root.position = Vector3(_in_half(rec, side, x), 0, z)
	rec["stand"][side].add_child(root)
	var k := MeshKit.new()
	k.frustum(0.34, 0.26, 0.3, 8, Vector3(0, 0.0, 0), Color(0.5, 0.52, 0.62))
	game._mesh(root, k.mesh(), LevelArt.painted(Color.WHITE), Vector3.ZERO)
	var arm := Node3D.new()
	arm.position.y = 0.25
	arm.rotation.x = 0.6
	root.add_child(arm)
	var a := MeshKit.new()
	a.box(Vector3(0.09, 0.9, 0.09), 0.02, Vector3(0, 0.45, 0), Color(0.45, 0.32, 0.26))
	a.blob(0.15, Vector3(0, 0.95, 0), Color(0.8, 0.3, 0.25), Color(1.0, 0.5, 0.4))
	game._mesh(arm, a.mesh(), LevelArt.painted(Color.WHITE), Vector3.ZERO)
	var it: Node3D = game._make_interactable(root, Vector3.ZERO, "Tira la leva", 1.5, Callable())
	it.on_interact = func() -> void:
		it.enabled = false
		Audio.play(&"lever", it.global_position)
		create_tween().tween_property(arm, "rotation:x", -0.6, 0.3).set_trans(Tween.TRANS_BACK)
		open_gate(id)
	_levers[id] = it


## Un foglio di mappa in piedi, con un angolo che manca: e' da li' che viene Grinza.
func _page(parent: Node3D, pos: Vector3, yaw: float) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var face := Transform3D(Basis(Vector3.UP, PI * 0.25 - yaw), Vector3.ZERO)   # verso la telecamera, comunque sia girato il foglio
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Paper.cutout(st, PackedVector2Array([Vector2(-0.7, 0.25), Vector2(0.7, 0.25), Vector2(0.7, 1.9), Vector2(0.28, 2.35), Vector2(-0.7, 2.35)]), Color(0.7, 0.8, 0.86), face, 0.07)
	for l: Array in [[-0.48, 0.48, 0.75], [-0.48, 0.2, 1.1], [-0.3, 0.48, 1.45], [-0.48, 0.05, 1.8]]:   # segni di una mappa
		Paper._flat(st, PackedVector2Array([Vector2(l[0], l[2]), Vector2(l[1], l[2] + 0.1), Vector2(l[1], l[2] + 0.14), Vector2(l[0], l[2] + 0.04)]), Color(0.2, 0.25, 0.4), face, 0.03)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Paper.card_material()
	root.add_child(mi)
	var tw := root.create_tween().set_loops()
	tw.tween_property(mi, "position:y", 0.12, 2.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(mi, "position:y", 0.0, 2.0).set_trans(Tween.TRANS_SINE)
	return root


## Le due meta' di un disegno, una per bordo.
func _build_half(h: Dictionary) -> void:
	var rec := {"data": h, "done": false, "meshes": []}
	for side: Array in [["a", 1], ["b", 0]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for line: PackedVector2Array in Paper.figure(str(h["kind"]), float(h["r"])):
			Paper.ribbon(st, line, 0.13, -99.0 if side[1] == 1 else 0.0, 0.0 if side[1] == 1 else 99.0)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _line_mat
		mi.position.z = float(h["z"])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strips[int(h[side[0]])]["halves"][side[1]].add_child(mi)
		rec["meshes"].append(mi)
	_halves.append(rec)


func _build_cursor() -> void:
	_cursor = Node3D.new()
	_root.add_child(_cursor)
	_cursor_mats.clear()
	for i in range(5):   # quattro lati e la piega di mezzo
		var mi := MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cursor.add_child(mi)
		_cursor_mats.append(m)
	_cursor.visible = false


func _draw_cursor() -> void:
	_cursor.visible = viewing and folding < 0.0
	if not _cursor.visible:
		return
	var is_shut := pick == folded
	var x0 := float(strips[pick]["x"]) - (0.35 if is_shut else 0.0)
	var w := width(pick) if not is_shut else 0.7
	var ok := can_fold(pick)
	var c := (Color(1.0, 0.78, 0.3) if ok else Color(0.95, 0.35, 0.3)) * (0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.006))
	var d := _depth * 0.5 + 0.12
	var boxes := [[x0, 0.0, 0.16, d * 2.0], [x0 + w, 0.0, 0.16, d * 2.0], [x0 + w * 0.5, -d, w, 0.16], [x0 + w * 0.5, d, w, 0.16], [x0 + w * 0.5, 0.0, 0.07, d * 2.0]]
	for i in range(5):
		var mi := _cursor.get_child(i) as MeshInstance3D
		mi.position = Vector3(boxes[i][0], 0.12, boxes[i][1])
		mi.scale = Vector3(boxes[i][2], 0.05, boxes[i][3])
		_cursor_mats[i].albedo_color = c
	(_cursor.get_child(4) as Node3D).visible = ok and not is_shut


# --- Piegare ---------------------------------------------------------------

func can_fold(i: int) -> bool:
	if i <= 0 or i >= strips.size() - 1 or folding >= 0.0 or bool(strips[i]["torn"]):
		return false
	return i == folded or i != strip_at(game.player.global_position)


## Piega la striscia `i` (o la riapre, se e' gia' chiusa). Quella piegata prima si riapre da sola.
func fold(i: int) -> bool:
	if not can_fold(i):
		return false
	_hero_strip = strip_at(game.player.global_position)
	var next := -1 if i == folded else i
	if shears != null and next >= 0:
		shears.on_fold(i)   # se non sta tagliando, salta via
	_from.clear()
	_to.clear()
	for k in range(strips.size()):
		_from.append(float(strips[k]["ang"]))
		_to.append(PI * 0.5 if k == next else 0.0)
		if _from[k] != _to[k]:
			_set_solid(k, false)
			_show_strip(k, true)
	_riders.clear()
	for e: Node3D in _foes:
		if e.alive:
			var at := strip_at(e.global_position)
			_riders.append([e, at, (local(e.global_position).x - float(strips[at]["x"])) / maxf(0.01, width(at))])
	folded = next
	folding = 0.0
	_crushed = false
	folds_made += 1
	_freeze()
	Audio.play(&"page_open", game.player.global_position, 2.0, 0.55)
	return true


func _set_solid(i: int, on: bool) -> void:
	for cs: CollisionShape3D in strips[i]["shapes"]:
		if not cs.has_meta("open"):
			cs.disabled = not on


func _show_strip(i: int, on: bool) -> void:
	for s: Node3D in strips[i]["stand"]:
		s.visible = on


## Mette ogni striscia al suo posto; quella `anchor` resta con il lato sinistro in `at`.
func _place(anchor: int, at: float) -> void:
	var x := at
	for i in range(anchor, strips.size()):
		strips[i]["x"] = x
		x += width(i)
	x = at
	for i in range(anchor - 1, -1, -1):
		x -= width(i)
		strips[i]["x"] = x
	for s: Dictionary in strips:
		var ang: float = s["ang"]
		(s["node"] as Node3D).position.x = s["x"]
		s["halves"][0].rotation.z = -ang
		s["halves"][1].position.x = float(s["w"]) * cos(ang)
		s["halves"][1].rotation.z = ang
		for st: Node3D in s["stand"]:
			st.scale.y = maxf(0.04, cos(ang))


func _tick_fold(delta: float) -> void:
	folding += delta
	var k := smoothstep(0.0, 1.0, clampf(folding / FOLD_SECS, 0.0, 1.0))
	var still := float(strips[_hero_strip]["x"])
	var shears_x := float(strips[shears.strip]["x"]) if shears != null else 0.0
	for i in range(strips.size()):
		strips[i]["ang"] = lerpf(_from[i], _to[i], k)
	_place(_hero_strip, still)
	for r: Array in _riders:
		var l := local(r[0].global_position)
		l.x = float(strips[r[1]]["x"]) + float(r[2]) * width(r[1])
		r[0].global_position = _root.global_transform * l
	if shears != null:
		shears.global_position += _root.global_basis.x * (float(strips[shears.strip]["x"]) - shears_x)
	if folded >= 0 and not _crushed and k > 0.55:
		_crushed = true
		_crush(folded)
	if folding < FOLD_SECS:
		return
	folding = -1.0
	for i in range(strips.size()):
		_set_solid(i, i != folded and not bool(strips[i]["gone"]))
		_show_strip(i, i != folded)
	Fx.add_trauma(0.22)
	Audio.play(&"page_close", game.player.global_position, 3.0, 0.6)
	game.player._safe_history.clear()
	game.player._safe_history.append(game.player.global_position)
	if folded >= 0:
		_print(folded)
		_match_halves()
		_remember(folded)
	viewing = false


## Il segreto dell'ultimo foglio: Grinza ripiegata porta quattro colori; rifare le pieghe in quell'ordine, dall'ultima che si era
## aperta alla prima (corpo, ala destra, ala sinistra, coda = verde, sabbia, blu, rosa), le ridà la memoria.
func _remember(i: int) -> void:
	if sheet["id"] != "fold4" or not game.keys.has("fold4") or "fold_name" in game.flags:
		return
	var order: Array[Color] = [Data.GREEN, Data.SAND, Data.BLUE, Data.ROSE]
	var tint: Color = strips[i]["tint"]
	_order = _order + 1 if tint == order[_order] else (1 if tint == order[0] else 0)
	if _order > 1:
		Audio.play(&"blip", null, -2.0, 0.8 + 0.15 * _order)
	if _order < 4:
		return
	_order = 0
	game.flags.append("fold_name")
	Audio.play(&"item_get", null, -2.0)
	Fx.burst(game.player.global_position + Vector3(0, 1.4, 0), Color(1.0, 0.9, 0.6), 40, 1.5)
	refresh()
	game._autosave()
	say("name")


## Chi stava sulla striscia resta fra le due meta'.
func _crush(i: int) -> void:
	for r: Array in _riders:
		var e: Node3D = r[0]
		if e.alive and r[1] == i:
			e.take_damage(999, e.global_position + Vector3(0, 0, 1), true)
	if shears != null:
		shears.on_crushed(i)


## L'inchiostro fresco si stampa a specchio sull'altra meta'.
func _print(i: int) -> void:
	var s: Dictionary = strips[i]
	if s["printed"] or (s["ink"] as Array).is_empty():
		return
	s["printed"] = true
	var w := float(s["w"])
	for it: Array in s["ink"]:
		_slab(s, w - float(it[2]), w - float(it[1]), it[3], it[4], _ink_mat)
	_set_solid(i, false)
	Fx.burst(world(i, 0.0, 0.0, 0.3), Color(0.2, 0.3, 0.7), 30, 1.4)
	Audio.play(&"heal", null, -4.0, 0.7)
	game.hud.toast(Lang.t("Splat. L'inchiostro si è stampato sull'altra metà del foglio."), 4.0)


## Un disegno che si completa diventa vero.
func _match_halves() -> void:
	for h: Dictionary in _halves:
		var a := int(h["data"]["a"])
		if h["done"] or folded != a + 1:
			continue
		h["done"] = true
		for m: MeshInstance3D in h["meshes"]:
			m.material_override = _gold
		var at := world(int(h["data"]["b"]), 0.0, float(h["data"]["z"]))
		Fx.burst(at + Vector3(0, 0.4, 0), Color(1.0, 0.85, 0.45), 40, 1.6)
		Audio.play(&"bridge_reveal", at)
		game.hud.toast(Lang.t(str(h["data"]["text"])), 5.0)
		if h["data"].has("opens"):
			open_gate(str(h["data"]["opens"]))
		if h["data"].has("chest"):
			_draw_chest(h["data"]["chest"])


func open_gate(id: String) -> void:
	if id in opened_gates or not _gates.has(id):
		return
	opened_gates.append(id)
	var node: Node3D = _gates[id]["node"]
	var shape: CollisionShape3D = _gates[id]["shape"]
	shape.set_meta("open", true)
	shape.set_deferred("disabled", true)
	Audio.play(&"gate_open", node.global_position)
	var tw := node.create_tween()
	tw.tween_property(node, "scale:y", 0.02, 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(node.hide)


## Il forziere segreto della stella: una volta sola per partita.
func _draw_chest(at: Array) -> void:
	if "fold_star" in game.flags:
		return
	var rec: Dictionary = strips[int(at[0])]
	var side := 0 if float(at[1]) < float(rec["w"]) * 0.5 else 1
	var root := Node3D.new()
	root.position = Vector3(_in_half(rec, side, float(at[1])), 0, float(at[2]))
	rec["stand"][side].add_child(root)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y: float in [0.0, PI * 0.5]:
		Paper.cutout(st, PackedVector2Array([Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(0.5, 0.5), Vector2(0.3, 0.75), Vector2(-0.3, 0.75), Vector2(-0.5, 0.5)]), Color(0.85, 0.62, 0.28), Transform3D(Basis(Vector3.UP, y + PI * 0.25), Vector3.ZERO))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Paper.card_material()
	root.add_child(mi)
	root.scale = Vector3(1, 0.02, 1)
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.burst(root.global_position + Vector3(0, 0.5, 0), Color(1.0, 0.85, 0.45), 30, 1.4)
	_chest = game._make_interactable(root, Vector3.ZERO, "Apri il forziere disegnato", 1.7, Callable())
	_chest.on_interact = func() -> void:
		_chest.enabled = false
		game.flags.append("fold_star")
		game.player.add_max_hp(1)
		game._sync_hud()
		Audio.play(&"chest_open", root.global_position)
		Audio.play(&"item_get", null, -3.0)
		root.create_tween().tween_property(root, "scale:y", 0.02, 0.5)
		game.hud.toast(Lang.t("Dentro c'era un cuore di carta, piegato con cura: salute massima +1."), 6.0)
		game._autosave()


# --- Lo strappo finale ------------------------------------------------------

## Le Forbici sono cadute: Grinza si apre del tutto e diventa il ponte.
func boss_down() -> void:
	shears = null
	for i in range(strips.size()):
		restore_strip(i)
	await get_tree().create_timer(1.6).timeout
	if not active():
		return
	say("f4_open")
	while game.dialogue.is_open():
		await get_tree().process_frame
	_open_bridge(false)


func _open_bridge(instant: bool) -> void:
	if not active() or _bridge != null:
		return
	var s: Dictionary = strips[strips.size() - 2]
	_bridge = Node3D.new()
	_bridge.position = Vector3(float(s["w"]) * 0.5, 0.0, 0)
	(s["node"] as Node3D).add_child(_bridge)
	var w := float(s["w"]) + 0.6
	var faces: Array = []
	var cols: Array = []
	for k in range(8):   # il foglio aperto, con i segni delle pieghe
		var a := -w * 0.5 + w * k / 8.0
		var ya := 0.03 + 0.07 * float(k % 2)
		var yb := 0.03 + 0.07 * float((k + 1) % 2)
		faces.append([Vector3(a, ya, -1.3), Vector3(a + w / 8.0, yb, -1.3), Vector3(a + w / 8.0, yb, 1.3), Vector3(a, ya, 1.3)])
		cols.append(Color(0.8, 0.77, 0.68) if k % 2 == 0 else Color(0.7, 0.68, 0.64))
	var mi := MeshInstance3D.new()
	mi.mesh = Paper.facets(faces, cols)
	mi.material_override = Paper.card_material()
	_bridge.add_child(mi)
	var st := SurfaceTool.new()   # la lettera: righe di una scrittura minuta, da una sponda all'altra
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(5):
		var line := PackedVector2Array()
		var end := w * (0.42 if row < 4 else 0.1)
		var x := -w * 0.42
		while x < end:
			line.append(Vector2(x, -0.8 + row * 0.4 + 0.075 * sin(x * 17.0 + row) * (0.4 + 0.6 * absf(sin(x * 3.1 + row * 2.0)))))
			x += 0.07
		Paper.ribbon(st, line, 0.035, -99.0, 99.0, 0.115)
	var ink := MeshInstance3D.new()
	ink.mesh = st.commit()
	ink.material_override = _line_mat
	mi.add_child(ink)
	var body := StaticBody3D.new()
	body.add_child(game._box_collision(Vector3(w, 0.4, 2.6), Vector3(0, -0.17, 0)))
	_bridge.add_child(body)
	if instant:
		crane.visible = false
		return
	Audio.play(&"bridge_reveal", _bridge.global_position, 2.0, 0.8)
	crane.perch = true
	crane.shape(4)
	var tw := crane.create_tween()
	tw.tween_property(crane, "global_position", _bridge.global_position + Vector3(0, 0.8, 0), 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(crane.hide)
	mi.scale = Vector3(0.02, 1, 0.3)
	var open := mi.create_tween()
	open.tween_interval(1.2)
	open.tween_property(mi, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_page(out: bool) -> void:
	if not out:
		leave(false)
		return
	if shears != null:
		return
	say(str(sheet["leave"]))
	while game.dialogue.is_open():
		await get_tree().process_frame
	leave(true)


# --- Le Forbici tagliano ----------------------------------------------------

## La striscia cade. Si ridisegna dopo un po' (o quando le Forbici sono sconfitte).
func cut_strip(i: int) -> void:
	if strips[i]["gone"] or i == folded:
		return
	strips[i]["gone"] = true
	strips[i]["t"] = REGROW
	_set_solid(i, false)
	var node: Node3D = strips[i]["node"]
	var tw := node.create_tween()
	tw.tween_property(node, "position:y", -16.0, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(node, "rotation:x", 0.5, 1.3)
	tw.tween_callback(node.hide)


func restore_strip(i: int) -> void:
	if not strips[i]["gone"]:
		return
	strips[i]["gone"] = false
	var node: Node3D = strips[i]["node"]
	node.show()
	node.rotation.x = 0.0
	node.position.y = -5.0
	node.create_tween().tween_property(node, "position:y", 0.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.9).timeout
	if is_instance_valid(node) and i < strips.size() and strips[i]["node"] == node and i != folded and folding < 0.0:
		_set_solid(i, true)


# --- La vista dall'alto -----------------------------------------------------

func open_view() -> bool:
	if not active() or viewing or folding >= 0.0 or _busy_travel or game.player.is_dead() or not game.player.is_on_floor():
		return false
	viewing = true
	if not can_fold(pick):
		pick = clampi(strip_at(game.player.global_position) + 1, 1, strips.size() - 2)
	_freeze()
	Audio.play(&"page_open", null, -6.0)
	return true


func close_view() -> void:
	viewing = false
	Audio.play(&"page_close", null, -8.0)


func _freeze() -> void:
	for n: Variant in [game.player, shears] + _foes + get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(n) and n.is_physics_processing():
			n.set_physics_process(false)
			_frozen.append(n)


func _thaw() -> void:
	for n: Variant in _frozen:
		if is_instance_valid(n):
			n.set_physics_process(true)
	_frozen.clear()


## Fra la telecamera di gioco e quella a picco sul foglio (la chiama main.gd dopo aver messo la sua).
func aim(camera: Camera3D) -> void:
	if view <= 0.0 or _root == null:
		camera.basis = game._cam_basis
		return
	var k := smoothstep(0.0, 1.0, view)
	var x0 := float(strips[0]["x"])
	var last := strips.size() - 1
	var wide := float(strips[last]["x"]) + width(last) - x0
	var mid := _root.global_transform * Vector3(x0 + wide * 0.5, 0, 0.6)
	var top := _root.global_basis * Basis(Vector3.RIGHT, deg_to_rad(-VIEW_PITCH))
	var size := get_viewport().get_visible_rect().size
	var t := tan(deg_to_rad(camera.fov) * 0.5)
	var dist := maxf((wide + 3.0) * 0.5 / (t * size.x / size.y), (_depth + 4.0) * 0.5 / t)
	camera.global_position = camera.global_position.lerp(mid + top.z * dist, k)
	camera.basis = Basis(Quaternion(game._cam_basis).slerp(Quaternion(top.orthonormalized()), k))


func _process(delta: float) -> void:
	_nav_t = maxf(0.0, _nav_t - delta)
	if not active():
		return
	view = move_toward(view, 1.0 if viewing else 0.0, delta * VIEW_SPEED)
	_draw_cursor()
	if not viewing and folding < 0.0 and view < 0.35 and not _frozen.is_empty():
		_thaw()


func _physics_process(delta: float) -> void:
	if not active():
		return
	if folding >= 0.0:
		_tick_fold(delta)
		return
	if viewing:
		return
	if game.player.is_on_floor() and has_land(strip_at(game.player.global_position)):
		_stood = game.player.global_position
	for i in range(strips.size()):
		if strips[i]["gone"]:
			strips[i]["t"] = float(strips[i]["t"]) - delta
			if strips[i]["t"] <= 0.0:
				restore_strip(i)


func unfold_now() -> void:
	if folded >= 0:
		fold(folded)


## La striscia sotto il puntatore (mouse o dito); -1 = fuori dal foglio.
func strip_under(point: Vector2) -> int:
	var cam: Camera3D = game.camera
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(cam.project_ray_origin(point), cam.project_ray_normal(point))
	if hit == null:
		return -1
	var l := local(hit)
	if absf(l.z) > _depth * 0.5 + 1.0:
		return -1
	if folded >= 0 and absf(l.x - float(strips[folded]["x"])) < 0.6:
		return folded
	for i in range(strips.size()):
		if i != folded and l.x >= float(strips[i]["x"]) and l.x < float(strips[i]["x"]) + width(i):
			return i
	return -1


func confirm() -> void:
	if not fold(pick):
		Audio.play(&"parry", null, -12.0, 0.5)
		Fx.add_trauma(0.08)


func _move_pick(step: int) -> void:
	_nav_t = 0.14
	pick = clampi(pick + step, 0, strips.size() - 1)
	Audio.play(&"blip", null, -12.0)


func _input(event: InputEvent) -> void:
	if not active() or get_tree().paused:   # dialoghi, taccuino e pausa fermano il gioco
		return
	if event.is_action("toggle_map"):
		if event.is_action_pressed("toggle_map") and not event.is_echo():
			if viewing and folding < 0.0:
				close_view()
			else:
				open_view()
		get_viewport().set_input_as_handled()
		return
	if not busy():
		return
	if viewing and folding < 0.0 and view > 0.4:
		if event is InputEventJoypadMotion and _nav_t > 0.0:
			pass   # la levetta manda molti eventi: uno scatto alla volta
		elif event.is_action_pressed("move_left") or event.is_action_pressed("move_up"):
			_move_pick(-1)
		elif event.is_action_pressed("move_right") or event.is_action_pressed("move_down"):
			_move_pick(1)
		elif event.is_action_pressed("ui_cancel"):
			close_view()
		elif event is InputEventMouseMotion:
			var over := strip_under((event as InputEventMouseMotion).position)
			if over >= 0:
				pick = over
		elif (event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.is_pressed()):
			var at := strip_under(event.position)
			if at >= 0:
				pick = at
				confirm()
		elif event.is_action_pressed("interact") or event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"):
			confirm()
	if event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):   # i rilasci passano: nessun tasto deve restare premuto
		get_viewport().set_input_as_handled()
