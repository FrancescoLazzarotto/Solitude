extends Node3D
## Le cose che rendono ogni scontro un po' diverso: effetti dei timbri, barili, agguati, ritagli di mappa e tesori.
## Il Main lo crea dopo il robot e i nemici. Lo stato sta nel salvataggio: timbri addosso, e i flag sc_<id> / tr_<id>.

const Stamps := preload("res://scripts/stamps.gd")
const Extras := preload("res://scripts/extras.gd")
const BarrelScript := preload("res://scripts/barrel.gd")
const Lang := preload("res://scripts/lang.gd")

const PUDDLE_LIFE := 2.2
const PUDDLE_R := 0.75
const ECHO_SPEED := 15.0
const ECHO_RANGE := 5.5
const WAVE_R := 3.4
const FUSE_R := 2.3
const SEEK_R := 11.0

var game: Node3D
var worn: Array[String] = []
var kept: Array[String] = []      ## timbri portati dalla partita precedente (Partita+)
var barrels: Array[Node3D] = []

var _scraps: Dictionary = {}      ## id -> {node, it, dig}
var _puddles: Array[Dictionary] = []
var _echoes: Array[Dictionary] = []
var _streak := 0
var _streak_hits := 0
var _chimed := {}
var _seek_t := 0.0
var _puddle_mesh: Mesh
var _ink_mat: StandardMaterial3D
var _echo_mat: StandardMaterial3D


func setup(with_world: bool) -> void:
	var p: CharacterBody3D = game.player
	p.parry_done.connect(_on_parry)
	p.finisher_swung.connect(_on_finisher)
	p.dodged.connect(_on_dodged)
	p.rolled.connect(_on_rolled)
	_ink_mat = StandardMaterial3D.new()
	_ink_mat.albedo_color = Color(0.13, 0.1, 0.26)
	_ink_mat.roughness = 0.25
	var disc := CylinderMesh.new()
	disc.top_radius = PUDDLE_R
	disc.bottom_radius = PUDDLE_R * 1.08
	disc.height = 0.03
	disc.radial_segments = 14
	_puddle_mesh = disc
	_echo_mat = StandardMaterial3D.new()
	_echo_mat.albedo_color = Color(0.55, 0.95, 1.0, 0.85)
	_echo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_echo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_echo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not with_world:
		return
	for at: Vector3 in Extras.BARRELS:
		var b := Node3D.new()
		b.set_script(BarrelScript)
		b.player = p
		b.position = at
		add_child(b)
		b.exploded.connect(func(pos: Vector3) -> void: game._explode(pos, false))
		barrels.append(b)
	for a: Array in Extras.AMBUSHES:
		for e: CharacterBody3D in game.enemies:
			if e.kind == a[1] and Vector2(e.spawn_position.x - a[2], e.spawn_position.z - a[3]).length() < 0.4:
				e.ambush = a[0]
				e.fold()
	for t: Dictionary in Extras.TREASURES:
		_build_scrap(t)


# --- Timbri -----------------------------------------------------------------

func dug() -> Array[String]:
	var out: Array[String] = []
	for t: Dictionary in Extras.TREASURES:
		if ("tr_" + str(t["id"])) in game.flags:
			out.append(t["id"])
	return out


func owned() -> Array[String]:
	var out := Stamps.owned(game.chests_opened, dug())
	for id: String in kept:
		if id not in out:
			out.append(id)
	return out


func slots() -> int:
	return Stamps.slots(game.keys)


func wear(list: Array) -> void:
	worn.clear()
	var have := owned()
	for id: Variant in list:
		if id is String and id in have and id not in worn and worn.size() < slots():
			worn.append(id)
	game.player.stamps = worn.duplicate()


## Appena trovato: se c'e' posto va subito addosso. Ritorna le righe da aggiungere al messaggio (vuoto se non c'era un timbro).
func found(source: String) -> String:
	var s := Stamps.given_by(source)
	if s.is_empty():
		return ""
	var text := Lang.t("TIMBRO: %s.") % Lang.t(str(s[1])) + " " + Lang.t(str(s[2]))
	if worn.size() < slots() and s[0] not in worn:
		wear(worn + [s[0]])
		if owned().size() == 1:
			text += "\n" + Lang.t("Lo porti già addosso. I timbri si cambiano dal menu di pausa.")
	else:
		text += "\n" + Lang.t("Non hai più posto addosso: scegli quali portare dal menu di pausa.")
	return text


func _foes_near(pos: Vector3, r: float) -> Array:
	return game.enemies.filter(func(e: Node3D) -> bool: return e.alive and e.global_position.distance_to(pos) < r)


func _on_parry(_from: Vector3) -> void:
	if "wave" not in worn:
		return
	var at: Vector3 = game.player.global_position
	Fx.burst(at + Vector3(0, 0.4, 0), Color(0.45, 0.8, 1.0), 40, 2.0)
	Audio.play(&"boom", at, -8.0, 1.7)
	for e: CharacterBody3D in _foes_near(at, WAVE_R):
		if e.kind in e.BOSSES:
			continue
		e.stun(1.3)
		var away: Vector3 = e.global_position - at
		away.y = 0.0
		e.velocity = away.normalized() * 8.0


func _on_dodged(_from: Vector3) -> void:
	if "fuse" not in worn:
		return
	var at: Vector3 = game.player.global_position
	get_tree().create_timer(0.35).timeout.connect(func() -> void:
		Fx.flash(at + Vector3(0, 0.4, 0), FUSE_R)
		Fx.burst(at + Vector3(0, 0.4, 0), Color(1.0, 0.65, 0.3), 30, 1.8)
		Fx.add_trauma(0.3)
		Audio.play(&"boom", at, -3.0, 1.3)
		for e: CharacterBody3D in _foes_near(at, FUSE_R + 0.3):
			e.take_damage(2, at, true))


func _on_rolled(pos: Vector3) -> void:
	if "trail" not in worn or not game.player.is_on_floor():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _puddle_mesh
	mi.material_override = _ink_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos + Vector3(0, 0.03, 0)
	mi.scale = Vector3(0.2, 1, 0.2)
	create_tween().tween_property(mi, "scale", Vector3.ONE, 0.15)
	_puddles.append({"node": mi, "t": PUDDLE_LIFE})


func _on_finisher(dir: Vector3) -> void:
	if "echo" not in worn:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(12):   # una mezzaluna
		var pts: Array[Vector3] = []
		for q: Array in [[i, 1.0], [i + 1, 1.0], [i + 1, 0.0], [i, 0.0]]:
			var a := deg_to_rad(lerpf(-65.0, 65.0, q[0] / 12.0))
			var thick := 0.3 * cos(a * 1.35)
			var r := 1.15 - (thick if q[1] == 0.0 else 0.0)
			pts.append(Vector3(sin(a) * r, 0.0, -cos(a) * r + 0.7))
		for j: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(pts[j])
	var mi := MeshInstance3D.new()
	mi.mesh = Fx.cached_mesh("echo_crescent", func() -> Mesh: return st.commit())
	mi.material_override = _echo_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = game.player.global_position + dir * 1.6 + Vector3(0, 0.6, 0)
	mi.rotation.y = atan2(-dir.x, -dir.z)
	_echoes.append({"node": mi, "dir": dir, "left": ECHO_RANGE, "hit": []})


func on_defeated(_e: CharacterBody3D) -> void:
	var p: CharacterBody3D = game.player
	if p.hits_taken != _streak_hits:
		_streak_hits = p.hits_taken
		_streak = 0
	_streak += 1
	if "thirst" in worn and _streak % 3 == 0 and p.hp < p.max_hp and not p.is_dead():
		p.hp += 1
		Fx.burst(p.global_position + Vector3(0, 0.9, 0), Color(0.6, 1.0, 0.45), 18, 0.7)
		Audio.play(&"heal", p.global_position, -6.0, 1.3)
		game._sync_hud()


func _physics_process(delta: float) -> void:
	var p: CharacterBody3D = game.player
	for i in range(_puddles.size() - 1, -1, -1):
		var d := _puddles[i]
		d["t"] -= delta
		var node: MeshInstance3D = d["node"]
		if d["t"] <= 0.0:
			node.queue_free()
			_puddles.remove_at(i)
			continue
		if d["t"] < 0.4:
			node.scale = Vector3(d["t"] / 0.4, 1, d["t"] / 0.4)
		for e: CharacterBody3D in _foes_near(node.global_position, PUDDLE_R + 0.35):
			var now: float = game.play_time
			if float(e.get_meta("inked", -9.0)) + (2.4 if e.kind in e.BOSSES else 1.2) < now:
				e.set_meta("inked", now)
				e.take_damage(1, node.global_position)
	for i in range(_echoes.size() - 1, -1, -1):
		var d := _echoes[i]
		var node: MeshInstance3D = d["node"]
		var step := ECHO_SPEED * delta
		var from := node.global_position
		var q := PhysicsRayQueryParameters3D.create(from, from + d["dir"] * (step + 0.4))
		var ex: Array[RID] = [p.get_rid()]
		for e: CharacterBody3D in game.enemies:
			ex.append(e.get_rid())
		q.exclude = ex
		d["left"] -= step
		if d["left"] <= 0.0 or not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			node.queue_free()
			_echoes.remove_at(i)
			continue
		node.global_position += d["dir"] * step
		for e: CharacterBody3D in game.enemies:
			if e.alive and e not in d["hit"]:
				var off: Vector3 = e.global_position - node.global_position
				if absf(off.y) < 1.6 and Vector2(off.x, off.z).length() < 1.25 and e.global_position.distance_to(p.global_position) > 2.5:   # chi e' vicino il colpo l'ha gia' preso
					d["hit"].append(e)
					e.take_damage(1, p.global_position)
					Audio.play(&"hit_enemy", e.global_position, -4.0, 1.3)
	for b in barrels:
		if b.live and b.global_position.distance_squared_to(p.global_position) < 200.0:
			b.nudge(delta)
			for s: Node3D in get_tree().get_nodes_in_group("projectiles"):
				if s.global_position.distance_to(b.global_position + Vector3(0, 0.6, 0)) < 0.75:
					b.explode()
					s.queue_free()
					break
	_seek_t -= delta
	if _seek_t <= 0.0:
		_seek_t = 0.4
		if "seeker" in worn:
			_seek()


## Un rintocco (e qualche scintilla da quella parte) la prima volta che si passa vicino a qualcosa di non trovato.
func _seek() -> void:
	var at: Vector3 = game.player.global_position
	var things := {}
	for id: String in game.chest_its:
		if id not in game.chests_opened:
			things["c_" + id] = (game.chest_its[id] as Node3D).global_position
	for id: String in game._notes:
		if id not in game.notes_found:
			things["n_" + id] = LevelV3(game._notes[id]["data"]["pos"])
	for t: Dictionary in Extras.TREASURES:
		if ("sc_" + str(t["id"])) not in game.flags:
			things["s_" + str(t["id"])] = t["scrap"]
	for k: String in things:
		var to: Vector3 = things[k] - at
		if absf(to.y) > 4.0 or to.length() > SEEK_R or _chimed.has(k):
			continue
		_chimed[k] = true
		to.y = 0.0
		Audio.play(&"blip", null, -2.0, 1.6)
		for i in range(4):
			Fx.burst(at + to.normalized() * (0.8 + 0.7 * i) + Vector3(0, 0.7, 0), Color(1.0, 0.75, 0.4), 6, 0.3)
		return


static func LevelV3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


# --- Ritagli e tesori -------------------------------------------------------

func _build_scrap(t: Dictionary) -> void:
	var id := str(t["id"])
	var root := Node3D.new()
	root.position = t["scrap"]
	add_child(root)
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.93, 0.82, 0.58)
	paper.emission_enabled = true
	paper.emission = Color(0.9, 0.7, 0.35)
	paper.emission_energy_multiplier = 0.5
	paper.roughness = 0.9
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.75, 0.15, 0.12)
	for part: Array in [[Vector3(0.8, 0.03, 0.62), paper, 0.0, 0.0], [Vector3(0.4, 0.034, 0.07), ink, 45.0, 0.004], [Vector3(0.4, 0.034, 0.07), ink, -45.0, 0.004]]:
		var box := BoxMesh.new()
		box.size = part[0]
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = part[1]
		mi.position.y = 0.05 + part[3]
		mi.rotation_degrees.y = 20.0 + part[2]
		root.add_child(mi)
	var it: Node3D = game._make_interactable(root, Vector3.ZERO, "Raccogli il ritaglio", 1.7, take_scrap.bind(id))
	var spot := Node3D.new()
	spot.position = t["at"]
	add_child(spot)
	var dig: Node3D = game._make_interactable(spot, Vector3.ZERO, "Scava", 1.5, dig_up.bind(id))
	_scraps[id] = {"node": root, "it": it, "dig": dig}
	sync()


## Riallinea ritagli e punti da scavare ai flag (all'inizio e dopo un caricamento).
func sync() -> void:
	for id: String in _scraps:
		var got: bool = ("sc_" + id) in game.flags
		var done: bool = ("tr_" + id) in game.flags
		_scraps[id]["node"].visible = not got
		_scraps[id]["it"].set("enabled", not got)
		_scraps[id]["dig"].set("enabled", got and not done)
	if "tr_sea" in game.flags:
		game.player.set_scarf(Color(1.0, 0.74, 0.2))


func take_scrap(id: String) -> void:
	if ("sc_" + id) in game.flags:
		return
	game.flags.append("sc_" + id)
	sync()
	Audio.play(&"page_open", game.player.global_position)
	game.hud.toast("UN RITAGLIO DI MAPPA.\nQualcuno ha segnato un punto con una croce, ma non ha scritto dove.", 6.0)
	game._autosave()
	game.map_view.open.call_deferred(id)


func dig_up(id: String) -> void:
	if ("tr_" + id) in game.flags:
		return
	var t := Extras.treasure(id)
	game.flags.append("tr_" + id)
	sync()
	game._apply_bonus(t["bonus"])
	var at: Vector3 = t["at"]
	Fx.burst(at + Vector3(0, 0.3, 0), Color(0.6, 0.45, 0.3), 30, 1.2)
	Fx.burst(at + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.4), 30, 1.0)
	Fx.add_trauma(0.3)
	Audio.play(&"chest_open", at)
	Audio.play(&"item_get", null, -3.0)
	var words := Lang.t(str(t["text"])) if str(t["text"]) != "" else ""
	var stamp := found("treasure:" + id)
	game.hud.toast(words + ("\n" if words != "" and stamp != "" else "") + stamp, 6.5)
	game._sync_hud()
	game._autosave()


## Per la mappa: i ritagli trovati, dal piu' vecchio.
func scrap_list() -> Array:
	var out: Array = []
	for f: String in game.flags:
		if f.begins_with("sc_"):
			var t := Extras.treasure(f.substr(3)).duplicate()
			t["done"] = ("tr_" + str(t["id"])) in game.flags
			out.append(t)
	return out


# --- Riposo e salvataggio ---------------------------------------------------

func rest() -> void:
	for b in barrels:
		b.reset()


func save_into(d: Dictionary) -> void:
	d["stamps"] = worn.duplicate()
	d["stamps_kept"] = kept.duplicate()
	d["perfects"] = game.player.perfects


func load_from(d: Dictionary) -> void:
	kept.clear()
	for id: Variant in game._list(d, "stamps_kept"):
		if id is String and not Stamps.find(id).is_empty() and id not in kept:
			kept.append(id)
	if d.get("stamps") is Array:
		wear(d["stamps"])
	else:   # partita di prima dei timbri: quelli gia' guadagnati vanno addosso finche' c'e' posto
		wear(owned())
	sync()
