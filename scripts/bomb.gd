extends Node3D
## Bomba a orologeria: un breve lancio ad arco, rimbalza a terra, lampeggia sempre piu' in fretta e scoppia.
## Lo scoppio lo gestisce chi la crea (segnale `exploded`): danni ai nemici, muri crepati, robot troppo vicino.

signal exploded(pos: Vector3)

const MeshKit := preload("res://scripts/mesh_kit.gd")
const FUSE := 1.1
const GRAVITY := 22.0
const RADIUS := 0.2

var velocity := Vector3.ZERO
var exclude: Array[RID] = []

var _t := 0.0
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("bombs")
	var body := MeshInstance3D.new()
	body.mesh = Fx.cached_mesh("bomb", func() -> Mesh:
		var k := MeshKit.new()
		k.frustum(0.12, RADIUS, 0.12, 8, Vector3(0, -0.2, 0))
		k.frustum(RADIUS, RADIUS, 0.14, 8, Vector3(0, -0.08, 0), Color(1.4, 1.3, 1.2))
		k.frustum(RADIUS, 0.1, 0.12, 8, Vector3(0, 0.06, 0))
		k.frustum(0.05, 0.05, 0.09, 6, Vector3(0, 0.18, 0), Color(2.0, 1.6, 0.9))
		return k.mesh())
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.24, 0.25, 0.3)
	_mat.vertex_color_use_as_albedo = true
	_mat.emission_enabled = true
	_mat.emission = Color(1.0, 0.35, 0.15)
	_mat.emission_energy_multiplier = 0.0
	body.material_override = _mat
	add_child(body)
	Audio.play(&"fuse", global_position, -2.0)


func _physics_process(delta: float) -> void:
	_t += delta
	# Lampeggio: da 3 a 14 volte al secondo.
	var k := clampf(_t / FUSE, 0.0, 1.0)
	_mat.emission_energy_multiplier = 1.8 if fmod(_t * lerpf(3.0, 9.0, k), 1.0) < 0.5 else 0.0
	scale = Vector3.ONE * (1.0 + 0.25 * k * k)
	if _t >= FUSE or global_position.y < -3.0:
		exploded.emit(global_position)
		queue_free()
		return
	velocity.y -= GRAVITY * delta
	var to := global_position + velocity * delta
	var dir := velocity.normalized() * RADIUS
	var q := PhysicsRayQueryParameters3D.create(global_position, to + dir)
	q.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = to
		return
	var n: Vector3 = hit["normal"]
	global_position = (hit["position"] as Vector3) + n * RADIUS
	velocity = velocity.bounce(n) * 0.35
	if n.y > 0.7:   # a terra: rotola poco e si ferma
		velocity.x *= 0.5
		velocity.z *= 0.5
		if absf(velocity.y) < 1.0:
			velocity.y = 0.0
