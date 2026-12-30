extends Node3D
## Le Forbici: camminano sulle punte, scelgono la striscia dov'e' il robot e la tagliano via.
## Le lame deviano la spada. L'unico modo di fermarle e' piegare la striscia mentre tagliano: restano stordite, e allora si colpiscono.
## Se non stanno tagliando, quando il foglio si piega saltano via.

const MeshKit := preload("res://scripts/mesh_kit.gd")
const LevelArt := preload("res://scripts/level_art.gd")
const Settings := preload("res://scripts/settings.gd")
const Lang := preload("res://scripts/lang.gd")

enum State { WALK, AIM, CUT, REST, CAUGHT, STUN, DEAD }

const HP := 24
const SPEED := 3.1
const AIM_SECS := 1.35
const CUT_SECS := 0.75
const REST_SECS := 1.1
const STUN_SECS := 2.8
const CRUSH := 3
const GRIP := Color(0.78, 0.28, 0.24)

var sheet: Node3D             ## folds.gd
var home := 5
var strip := 5
var state: State = State.WALK
var max_hp := HP
var hp := HP
var catches := 0
var _t := 0.0
var _anim := 0.0
var _blades: Array[Node3D] = []
var _rig: Node3D
var _line: MeshInstance3D
var _line_mat: StandardMaterial3D
var _steel: StandardMaterial3D
var _hit_robot := false
var _told := false


func _ready() -> void:
	add_to_group("props_hit")
	max_hp = Settings.enemy_hp(HP)
	hp = max_hp
	_rig = Node3D.new()
	add_child(_rig)
	_steel = LevelArt.painted(Color(0.74, 0.79, 0.88), 0.3)
	_steel.metallic = 0.5
	_steel.emission_enabled = true
	_steel.emission = Color(1.0, 0.5, 0.4)
	_steel.emission_energy_multiplier = 0.0
	var grip := LevelArt.painted(Color.WHITE, 0.5)
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position.y = 1.75
		_rig.add_child(pivot)
		_blades.append(pivot)
		var k := MeshKit.new()
		k.crisp = true
		k.box(Vector3(0.26, 1.0, 0.07), 0.02, Vector3(0.05 * side, -0.45, 0.045 * side), Color(0.95, 0.97, 1.0))
		k.shard(0.17, 0.85, Vector3(0.05 * side, -0.9, 0.045 * side), Color(0.85, 0.9, 1.0), Basis(Vector3.RIGHT, PI))
		_add(pivot, k.mesh(), _steel)
		var h := MeshKit.new()
		h.box(Vector3(0.16, 0.6, 0.12), 0.03, Vector3(-0.06 * side, 0.3, 0.045 * side), GRIP)
		_add(pivot, h.mesh(), grip)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.2
		ring.outer_radius = 0.33
		ring.rings = 24
		ring.ring_segments = 8
		var plain := StandardMaterial3D.new()
		plain.albedo_color = GRIP
		var mi := _add(pivot, ring, plain)
		mi.position = Vector3(-0.14 * side, 0.86, 0.045 * side)
		mi.rotation.x = PI * 0.5
	var bolt := MeshKit.new()
	bolt.blob(0.14, Vector3.ZERO, Color(0.9, 0.75, 0.4), Color(1.0, 0.9, 0.55))
	_add(_rig, bolt.mesh(), grip).position.y = 1.75
	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_mat.albedo_color = Color(1.0, 0.2, 0.15, 0.0)
	_line = _add(self, BoxMesh.new(), _line_mat)
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.top_level = true
	_line.visible = false
	strip = home
	rotation.y = PI * 0.25   # di faccia alla telecamera, sempre: le lame si leggono solo cosi'
	global_position = _mid(0.0)


func _add(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _enter(s: State) -> void:
	state = s
	_t = 0.0
	_line.visible = s == State.AIM or s == State.CUT


## Il punto a meta' della propria striscia, alla profondita' `z`.
func _mid(z: float) -> Vector3:
	return sheet.world(strip, float(sheet.strips[strip]["w"]) * 0.5, z, 0.0)


func _cuttable(i: int) -> bool:
	return i > 0 and i < sheet.strips.size() - 3 and sheet.has_land(i)


## La striscia buona piu' vicina a `i`.
func _next_to(i: int) -> int:
	for d: int in [1, -1, 2, -2, 3, -3, 4, -4, 5, -5]:
		if _cuttable(i + d):
			return i + d
	return clampi(i, 0, 6)


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_t += delta
	_anim += delta
	var p: Node3D = sheet.game.player
	var l: Vector3 = sheet.local(global_position)
	var edge: float = sheet._depth * 0.5 - 0.8
	var angry := hp <= max_hp / 2
	match state:
		State.WALK:
			var hero: int = sheet.strip_at(p.global_position)
			var goal := hero if _cuttable(hero) else _next_to(hero)
			var to := _mid(-edge)
			if goal != strip:
				to = sheet.world(goal, float(sheet.strips[goal]["w"]) * 0.5, clampf(l.z, -edge, edge), 0.0)
			var d := to - global_position
			d.y = 0.0
			if goal == strip and d.length() < 0.3 and _t > 0.9:
				_enter(State.AIM)
				Audio.play(&"enemy_windup", global_position, 3.0, 0.7)
				return
			if d.length() > 0.02:
				global_position += d.normalized() * minf(d.length(), SPEED * (1.25 if angry else 1.0) * delta)
			strip = sheet.strip_at(global_position)
			_rig.position.y = 0.12 * absf(sin(_anim * 7.0))
			_open(0.16 + 0.2 * absf(sin(_anim * 7.0)))
			_touch(p, 1.0)
		State.AIM:
			var k := clampf(_t / (AIM_SECS * (0.8 if angry else 1.0)), 0.0, 1.0)
			_open(0.2 + 0.45 * k)
			_rig.position.y = lerpf(_rig.position.y, 0.0, 0.2)
			_show_line(k)
			if k >= 1.0:
				_hit_robot = false
				_enter(State.CUT)
				Audio.play(&"heavy", global_position, 2.0, 1.4)
		State.CUT:
			var k := clampf(_t / CUT_SECS, 0.0, 1.0)
			_show_line(1.0)
			global_position = _mid(lerpf(-edge, edge, k))
			_open(0.1 + 0.45 * absf(cos(k * PI * 3.0)))
			_touch(p, 1.15)
			if k >= 1.0:
				var was := strip
				strip = _next_to(strip)
				global_position = _mid(edge)
				_enter(State.REST)
				Fx.add_trauma(0.4)
				Audio.play(&"boom", global_position, -4.0, 1.4)
				sheet.cut_strip(was)
		State.REST:
			_open(0.12)
			_rig.rotation.z = 0.05 * sin(_anim * 20.0) * (1.0 - _t / REST_SECS)
			if _t > REST_SECS * (0.4 if angry else 1.0):
				_rig.rotation.z = 0.0
				_enter(State.WALK)
		State.CAUGHT:
			if _t > 0.7 and sheet.folding < 0.0:
				_enter(State.STUN)
				visible = true
				if sheet.folded == strip:
					sheet.unfold_now()   # la carta non ce la fa a tenerle: si riapre, con loro stese in mezzo
		State.STUN:
			_rig.rotation.z = lerpf(_rig.rotation.z, 1.25, 0.15)
			_rig.position.y = 0.25
			_open(0.5 + 0.06 * sin(_anim * 9.0))
			global_position = _mid(clampf(l.z, -edge, edge))
			if _t > STUN_SECS:
				_rig.rotation.z = 0.0
				_rig.position.y = 0.0
				_enter(State.WALK)


func _open(a: float) -> void:
	_blades[0].rotation.z = -a
	_blades[1].rotation.z = a


func _show_line(k: float) -> void:
	var w := float(sheet.strips[strip]["w"])
	_line.global_transform = Transform3D(sheet._root.global_basis, _mid(0.0) + Vector3(0, 0.06, 0))
	_line.scale = Vector3(lerpf(w, 0.35, k), 0.03, sheet._depth)
	_line_mat.albedo_color.a = 0.2 + 0.5 * k


func _touch(p: Node3D, r: float) -> void:
	var d := p.global_position - global_position
	d.y = 0.0
	if d.length() < r and not _hit_robot and not p.is_dead():
		if p.take_damage(1, global_position):
			_hit_robot = state == State.CUT


## Il foglio si sta piegando sulla striscia `i`: chi taglia e' troppo occupato e resta in mezzo, altrimenti salta via.
func on_fold(i: int) -> void:
	if i != strip or state != State.WALK:
		return
	var hero: int = sheet.strip_at(sheet.game.player.global_position)
	for d: int in [1, -1, 2, -2, 3, -3]:
		if i + d >= 0 and i + d <= 6 and i + d != hero and sheet.has_land(i + d):
			strip = i + d
			break
	global_position = _mid(sheet.local(global_position).z)
	Audio.play(&"roll", global_position, 3.0, 0.7)
	if not _told:
		_told = true
		sheet.game.hud.toast(Lang.t("Le Forbici sono saltate via. Vanno sorprese mentre tagliano."), 4.0)


func on_crushed(i: int) -> void:
	if i != strip or state in [State.DEAD, State.STUN]:
		return
	catches += 1
	visible = false
	_enter(State.CAUGHT)
	Audio.play(&"boom", global_position, 0.0, 0.8)
	Fx.add_trauma(0.5)
	_hurt(CRUSH)


## La spada (gruppo "props_hit", come i barili).
func struck(from: Vector3, facing: Vector3, reach: float) -> void:
	if state in [State.DEAD, State.CAUGHT]:
		return
	var d := global_position - from
	d.y = 0.0
	if d.length() > reach + 0.5 or (d.length() > 0.6 and facing.dot(d.normalized()) < 0.2):
		return
	if state != State.STUN:
		Fx.burst(global_position + Vector3(0, 1.0, 0), Color(0.8, 0.9, 1.0), 12, 1.0)
		Audio.play(&"parry", global_position, -5.0, 0.8)
		return
	var p: Node3D = sheet.game.player
	Audio.play(&"hit_enemy", global_position)
	Fx.burst(global_position + Vector3(0, 0.5, 0), Color(1.0, 0.75, 0.4), 16, 1.2)
	Fx.add_trauma(0.2)
	p._hit_stop(0.07)
	_hurt(3 if p.heavy else (2 if p.move == &"finish" else 1))


func _hurt(n: int) -> void:
	hp = maxi(0, hp - n)
	create_tween().tween_property(_steel, "emission_energy_multiplier", 0.0, 0.25).from(1.5)
	if hp > 0:
		return
	_enter(State.DEAD)
	visible = true
	remove_from_group("props_hit")
	Audio.play(&"enemy_die", global_position, 3.0, 0.6)
	Fx.add_trauma(0.6)
	var tw := create_tween()   # le due lame si separano e cadono ognuna per conto suo
	tw.tween_property(_blades[0], "rotation:z", -1.5, 0.5).set_trans(Tween.TRANS_BOUNCE)
	tw.parallel().tween_property(_blades[1], "rotation:z", 1.5, 0.5).set_trans(Tween.TRANS_BOUNCE)
	tw.parallel().tween_property(_rig, "position:y", -1.4, 0.5).set_trans(Tween.TRANS_BOUNCE)
	tw.tween_interval(0.8)
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.4)
	tw.tween_callback(queue_free)
	sheet.game.kills += 1
	sheet.boss_down()


func ratio() -> float:
	return float(hp) / float(max_hp)
