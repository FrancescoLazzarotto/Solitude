extends Node3D
## Bomba a orologeria: un breve lancio ad arco, rimbalza a terra, lampeggia sempre piu' in fretta e scoppia.
## Lo scoppio lo gestisce chi la crea (segnale `exploded`): danni ai nemici, muri crepati, robot troppo vicino.

signal exploded(pos: Vector3)

const FUSE := 1.1
const GRAVITY := 22.0
const RADIUS := 0.2
const HOSTILE_RADIUS := 1.7   ## portata delle bombe lanciate dai nemici

var velocity := Vector3.ZERO
var exclude: Array[RID] = []
var landing := Vector3.INF   ## bombe nemiche: dove cadra' (un cerchio rosso lo mostra)

var _t := 0.0
var _mat: StandardMaterial3D
var _body: MeshInstance3D   ## presi in prestito da Fx, restituiti quando la bomba sparisce
var _disc: MeshInstance3D


func _ready() -> void:
	add_to_group("bombs")
	_body = Fx.borrow("bomb")
	_mat = _body.material_override
	_mat.emission_energy_multiplier = 0.0
	_follow()
	Audio.play(&"fuse", global_position, -2.0)
	if landing != Vector3.INF:
		_disc = Fx.borrow("disc")
		_disc.global_position = landing + Vector3(0, 0.06, 0)
		_disc.scale = Vector3(HOSTILE_RADIUS, 1.0, HOSTILE_RADIUS)


func _exit_tree() -> void:
	Fx.give_back("bomb", _body)
	Fx.give_back("disc", _disc)
	_body = null
	_disc = null


func _follow() -> void:
	_body.global_position = global_position
	_body.scale = scale


func _process(_delta: float) -> void:
	_follow()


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
