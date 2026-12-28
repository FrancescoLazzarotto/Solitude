extends Node3D
## Barile di polvere da mappe: colpito rotola via lungo il fendente e scoppia contro il primo nemico, muro o barile (o a
## miccia finita). Fa male a tutti, robot compreso. Al santuario torna al suo posto. Non e' un ostacolo: camminandoci
## contro lo si spinge piano, cosi' si puo' preparare la trappola.

signal exploded(pos: Vector3)

const MeshKit := preload("res://scripts/mesh_kit.gd")
const RADIUS := 0.42
const SPEED := 10.5
const FUSE := 0.85
const PUSH := 0.75   ## distanza a cui chi cammina lo sposta

var player: Node3D
var home := Vector3.ZERO
var live := true
var _dir := Vector3.ZERO
var _t := -1.0       ## >= 0: sta rotolando
var _model: Node3D
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("props_hit")
	add_to_group("barrels")
	home = global_position
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.75
	_mat.emission = Color(1.0, 0.35, 0.1)
	_mat.emission_energy_multiplier = 0.0
	_mat.emission_enabled = true
	_model = Node3D.new()
	_model.position.y = 0.45
	add_child(_model)
	var mi := MeshInstance3D.new()
	mi.mesh = Fx.cached_mesh("barrel", _shape)
	mi.material_override = _mat
	mi.visibility_range_end = 30.0
	_model.add_child(mi)
	set_physics_process(false)


static func _shape() -> Mesh:
	var k := MeshKit.new(true)
	var wood := Color(0.62, 0.24, 0.16)
	k.lathe(PackedVector2Array([Vector2(0, -0.44), Vector2(0.29, -0.44), Vector2(0.37, -0.2), Vector2(0.39, 0.0), Vector2(0.37, 0.2), Vector2(0.29, 0.44), Vector2(0, 0.44)]), 14, Vector3.ZERO, wood * 0.8, wood * 1.2)
	for y: float in [-0.27, 0.27]:
		k.lathe(PackedVector2Array([Vector2(0.33, -0.045), Vector2(0.385, -0.045), Vector2(0.385, 0.045), Vector2(0.33, 0.045)]), 14, Vector3(0, y, 0), Color(0.2, 0.2, 0.24), Color(0.3, 0.3, 0.34))
	k.blob(0.1, Vector3(0, 0.45, 0), Color(1.0, 0.75, 0.3), Color(1.0, 0.85, 0.45))   # il tappo, chiaro: si riconosce da lontano
	return k.mesh()


## Un fendente che arriva fin qui lo fa partire.
func struck(from: Vector3, facing: Vector3, reach: float) -> void:
	if not live or _t >= 0.0:
		return
	var d := global_position - from
	if absf(d.y) > 1.6:
		return
	d.y = 0.0
	if d.length() > reach or (d.length() > 0.5 and facing.dot(d.normalized()) < 0.2):
		return
	launch(facing.lerp(d.normalized(), 0.35).normalized())


func launch(dir: Vector3) -> void:
	_dir = dir
	_t = 0.0
	_mat.emission_energy_multiplier = 1.0
	set_physics_process(true)
	Audio.play(&"fuse", global_position, -2.0, 1.2)
	Audio.play(&"hit_enemy", global_position, -3.0, 0.6)


func explode() -> void:
	if not live:
		return
	live = false
	_t = -1.0
	visible = false
	set_physics_process(false)
	exploded.emit(global_position + Vector3(0, 0.4, 0))


func reset() -> void:
	live = true
	_t = -1.0
	visible = true
	global_position = home
	_model.rotation = Vector3.ZERO
	_mat.emission_energy_multiplier = 0.0
	set_physics_process(false)


## Chiamato dal Main per i barili vicini al robot: camminandoci contro si sposta, se dietro c'e' posto.
func nudge(delta: float) -> void:
	if not live or _t >= 0.0:
		return
	var d := global_position - player.global_position
	if absf(d.y) > 1.0:
		return
	d.y = 0.0
	if d.length() < PUSH and d.length() > 0.01:
		var step := d.normalized() * minf(PUSH - d.length(), 3.0 * delta)
		if _free(d.normalized(), step.length()):
			global_position += step


func _free(dir: Vector3, step: float) -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 0.45, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (RADIUS + step))
	q.exclude = _living()
	if not space.intersect_ray(q).is_empty():
		return false
	var at := global_position + dir * (step + 0.2)
	var f := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.4, 0), at + Vector3(0, -0.5, 0))
	f.exclude = q.exclude
	return not space.intersect_ray(f).is_empty()


func _living() -> Array[RID]:
	var out: Array[RID] = [player.get_rid()]
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		out.append((e as CollisionObject3D).get_rid())
	return out


func _physics_process(delta: float) -> void:
	_t += delta
	_mat.emission_energy_multiplier = 1.0 + 1.5 * absf(sin(_t * lerpf(10.0, 34.0, _t / FUSE)))
	for e: Node in get_tree().get_nodes_in_group("enemies"):
		if bool(e.get("alive")) and not bool(e.call("submerged")) and (e as Node3D).global_position.distance_to(global_position) < RADIUS + 0.65:
			explode()
			return
	for b: Node3D in get_tree().get_nodes_in_group("barrels"):
		if b != self and bool(b.get("live")) and b.global_position.distance_to(global_position) < RADIUS * 2.0:
			explode()
			return
	var step := SPEED * lerpf(1.0, 0.5, _t / FUSE) * delta
	if _t >= FUSE or not _free(_dir, step):
		explode()
		return
	global_position += _dir * step
	# Sdraiato, gira attorno al proprio asse nella direzione in cui corre.
	var axis := Vector3.UP.cross(_dir).normalized()
	_model.basis = Basis(axis, _t * SPEED / RADIUS * 0.8) * Basis(_dir, PI * 0.5)
