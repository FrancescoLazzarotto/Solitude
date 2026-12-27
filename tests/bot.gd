extends RefCounted
## Un giocatore simulato di livello medio: vede cio' che vede una persona (cariche, proiettili, onde, cerchi a terra),
## reagisce con un certo ritardo e usa fendenti, colpo caricato, rotolo e fiaschette. Niente parata, bombe o rampino.
## Serve a misurare la difficolta', non il divertimento. `lead` = anticipo del rotolo; `slip` = quanto spesso si distrae;
## `greed` = quanto spesso attacca quando dovrebbe aspettare o curarsi.
const SKILLS := {"principiante": [0.1, 0.42, 0.35], "medio": [0.16, 0.12, 0.0], "bravo": [0.18, 0.03, 0.0]}

const CAMERA_YAW := deg_to_rad(45.0)
const ACTIONS := ["move_left", "move_right", "move_up", "move_down", "attack", "roll", "heal"]
const RANGED := ["ring", "rings", "volley", "spiral", "bomb", "bombs", "nova", "erase", "roots", "crown", "gust"]

var tree: SceneTree
var main: Node
var p: CharacterBody3D
var lead := 0.16
var slip := 0.12
var greed := 0.0
var rng := RandomNumberGenerator.new()

var _frame := 0
var _tapped := {}
var _holding := false
var _missed := {}       # minacce che questa volta "non ha visto"


func _init(t: SceneTree, m: Node, seed_value := 1) -> void:
	tree = t
	main = m
	p = m.player
	rng.seed = seed_value


func set_skill(id: String) -> void:
	lead = SKILLS[id][0]
	slip = SKILLS[id][1]
	greed = SKILLS[id][2]


## Un momento di foga: vale per mezzo secondo, non per un fotogramma.
func _greedy() -> bool:
	return greed > 0.0 and float(hash(Vector2i(_frame / 30, int(rng.seed) & 0xffff)) % 1000) < greed * 1000.0


func steer(dir_world: Vector3) -> void:
	var v3 := dir_world.rotated(Vector3.UP, -CAMERA_YAW)
	var v := Vector2(v3.x, v3.z)
	if v.length() > 0.001:
		v = v / maxf(absf(v.x), absf(v.y))
	for a: Array in [["move_right", v.x], ["move_left", -v.x], ["move_down", v.y], ["move_up", -v.y]]:
		if a[1] > 0.0:
			Input.action_press(a[0], a[1])


func tap(action: String) -> void:
	if int(_tapped.get(action, -10)) >= _frame - 1:
		return
	_tapped[action] = _frame
	Input.action_press(action)


func release_all() -> void:
	for a: String in ACTIONS:
		if a != "attack" or not _holding:
			Input.action_release(a)


## True se il bot si accorge di questa minaccia (deciso una volta per minaccia).
func _notices(key: String) -> bool:
	if not _missed.has(key):
		_missed[key] = rng.randf() < slip
	return not _missed[key]


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func can_roll() -> bool:
	return p.stamina > 0.0 and (p.state in [p.State.MOVE, p.State.CHARGE] or (p.state == p.State.ATTACK and p._state_time >= p.ATTACK_CANCEL_TIME and not p.heavy))


## Una minaccia imminente? Se si', reagisce e ritorna true.
func _dodge(foes: Array) -> bool:
	var at := p.global_position
	for w: Node3D in tree.get_nodes_in_group("shockwaves"):
		var d := _flat(at - w.global_position)
		var eta: float = (d.length() - w.radius() - 0.45) / w.SPEED
		if eta > -0.05 and eta < 0.1 and _notices("w%d" % w.get_instance_id()) and can_roll():
			_roll(-d)   # attraverso l'onda
			return true
	for b: Node3D in tree.get_nodes_in_group("bombs"):
		if b.landing != Vector3.INF:
			var d := _flat(at - b.landing)
			if d.length() < b.HOSTILE_RADIUS + 0.5 and _notices("b%d" % b.get_instance_id()):
				_drop_charge()
				steer(d.normalized() if d.length() > 0.1 else Vector3(1, 0, 0))
				return true
	var spikes := tree.get_nodes_in_group("spikes").filter(func(s: Node3D) -> bool: return _flat(at - s.global_position).length() < 1.5 and _notices("k%d" % s.get_instance_id()))
	if not spikes.is_empty():   # spuntoni: verso il punto vicino piu' lontano da tutti i cerchi
		_drop_charge()
		var all := tree.get_nodes_in_group("spikes")
		var go := Vector3.ZERO
		var score := -INF
		for i in range(12):
			var a := TAU * i / 12.0
			var to := at + Vector3(sin(a), 0, cos(a)) * 1.7
			var near := INF
			for s: Node3D in all:
				near = minf(near, _flat(to - s.global_position).length())
			near += minf(0.0, _over_land(to) * 5.0)
			if near > score:
				score = near
				go = to - at
		steer(go.normalized())
		return true
	if p.wind.length() > 3.0 and _over_land(at + p.wind.normalized() * 2.2) < 0.0:   # la raffica porta fuori: contro vento
		_drop_charge()
		steer(-p.wind.normalized())
		return true
	for e: Dictionary in main._erasable:   # il pavimento che sbiadisce: via, verso le lastre intere
		if e["t"] <= 0.0:
			continue
		var off := _flat(at - e["center"])
		if maxf(absf(off.x), absf(off.z)) < 1.9 and _notices("t%d_%d" % [e["body"].get_instance_id(), _frame / 300]):
			_drop_charge()
			var away := Vector3.ZERO
			for q: Dictionary in main._erasable:
				if q["t"] <= 0.0:
					var to := _flat(q["center"] - at)
					if away == Vector3.ZERO or to.length() < away.length():
						away = to
			steer(away.normalized())
			return true
	for s: Node3D in tree.get_nodes_in_group("projectiles"):
		var d := _flat(at - s.global_position)
		if not s.reflected and d.length() < 1.9 and d.normalized().dot(_flat(s.direction).normalized()) > 0.6 and _notices("s%d" % s.get_instance_id()) and can_roll():
			_roll(_flat(s.direction).cross(Vector3.UP))
			return true
	for e: Node3D in foes:
		if e.state != e.State.WINDUP or e.kind == "sentinel" or str(e._pattern) in RANGED:
			continue
		var d := _flat(e.global_position - at)
		if d.length() < float(e._cfg["hit_range"]) + 2.6 and e._t >= float(e._cfg["windup"]) - lead and _notices("e%d_%d" % [e.get_instance_id(), _frame / 45]) and can_roll():
			_roll(d.cross(Vector3.UP))
			return true
	return false


## 0 se sotto `pos` c'e' terra, -1 se no (una persona vede dove finisce l'isola).
func _over_land(pos: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, p.global_position.y + 0.6, pos.z), Vector3(pos.x, p.global_position.y - 1.2, pos.z))
	q.exclude = [p.get_rid()]
	return -1.0 if p.get_world_3d().direct_space_state.intersect_ray(q).is_empty() else 0.0


func _roll(dir: Vector3) -> void:
	_drop_charge()
	if p.global_position.z > 135.0 and _over_land(p.global_position + dir.normalized() * 3.6) < 0.0:   # sulle isole non si rotola in mare
		dir = -dir
	Input.action_release("attack")
	steer(dir.normalized())
	tap("roll")


func _drop_charge() -> void:
	_holding = false


## Un fotogramma di gioco contro `foes`.
func act(foes: Array) -> void:
	_frame += 1
	release_all()
	var alive := foes.filter(func(e: Node) -> bool: return e.alive)
	if alive.is_empty() or bool(p.is_dead()) or _dodge(alive):
		return
	var at := p.global_position
	var target: Node3D = null
	var best := INF
	for e: Node3D in alive:
		var d := _flat(e.global_position - at).length() - (5.0 if e.kind == "mender" else 0.0)
		if d < best:
			best = d
			target = e
	var to := _flat(target.global_position - at)
	var dist := to.length()
	var dir := to.normalized() if dist > 0.01 else Vector3(1, 0, 0)
	var close := alive.any(func(e: Node3D) -> bool: return e.global_position.distance_to(at) < 3.2 and e.state != e.State.RECOVER)
	if p.hp <= maxi(1, p.max_hp / 3) and p.flasks > 0 and p.state == p.State.MOVE and not close:
		tap("heal")
		return
	if p.hp <= maxi(1, p.max_hp / 3) and p.flasks > 0 and close and not _holding and not _greedy():
		steer(-dir)
		return
	var st: int = target.state
	var open: bool = st in [target.State.RECOVER, target.State.STAGGER]
	var guard := bool(target._cfg.get("guard", false)) and not open
	var threatening: bool = st == target.State.WINDUP and not (str(target._pattern) in RANGED)
	var armored := bool(target._cfg.get("armor", false))
	if target.submerged():   # macchia sotto il foglio: si aspetta che esca
		_holding = false
		steer(dir if dist > 3.0 else Vector3.ZERO)
		return
	if _holding:
		# Carica: resta premuto finche' il colpo e' pronto e il bersaglio a tiro.
		if p.state != p.State.CHARGE and p.state != p.State.ATTACK:
			_holding = false
			Input.action_release("attack")
			return
		steer(dir if dist > 1.6 else dir * 0.01)
		if p.charge_ready and dist < 2.5:
			_holding = false
			Input.action_release("attack")
		return
	if (guard or (armored and st == target.State.CHASE)) and p.stamina > 55.0 and dist < 3.4 and p.state == p.State.MOVE and not threatening:
		steer(dir)
		_holding = true
		Input.action_press("attack")
		return
	if guard and dist < 2.4:
		steer(-dir)
		return
	if dist > 1.7:
		if not threatening or dist > 4.5:
			steer(dir)
		return
	if threatening and target._t > 0.2 and not _greedy():
		return   # aspetta di schivare
	if p.stamina > 38.0 and (p.state == p.State.MOVE or p.state == p.State.ATTACK) and not guard:
		steer(dir * 0.01)
		tap("attack")


## Combatte finche' una parte non cade. Ritorna {won, died, lost: cuori persi, secs, left}.
func fight(foes: Array, max_secs := 120.0) -> Dictionary:
	var lost := 0
	var last: int = p.hp
	var frames := 0
	_missed.clear()
	_holding = false
	while frames < int(max_secs * 60.0):
		await tree.physics_frame
		Engine.time_scale = 1.0
		frames += 1
		lost += maxi(0, last - p.hp)
		last = p.hp
		if bool(p.is_dead()) or foes.all(func(e: Node) -> bool: return not e.alive):
			break
		act(foes)
	_holding = false
	release_all()
	Input.action_release("attack")
	for g: String in ["projectiles", "shockwaves", "bombs"]:
		for n: Node in tree.get_nodes_in_group(g):
			n.queue_free()
	var left := 0
	for e in foes:
		left += e.hp if e.alive else 0
	return {"won": left == 0 and not bool(p.is_dead()), "died": bool(p.is_dead()), "lost": lost, "secs": frames / 60.0, "left": left}


## Lascia finire la sequenza di morte del gioco, poi rimette in piedi il robot.
func recover() -> void:
	var guard := 0
	while main._dying and guard < 1200:
		await tree.physics_frame
		guard += 1
	for i in range(10):
		await tree.physics_frame
