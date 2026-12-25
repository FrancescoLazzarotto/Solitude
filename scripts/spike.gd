extends Node3D
## Uno spuntone che esce da terra (rovi, sale, vuoto): un cerchio rosso avverte, poi colpisce chi c'e' sopra.

const RADIUS := 1.05

var target: Node3D
var delay := 0.8
var color := Color(0.5, 0.9, 0.4)
var _t := 0.0
var _disc: MeshInstance3D


func _ready() -> void:
	add_to_group("spikes")
	_disc = Fx.borrow("disc")
	_disc.global_position = global_position + Vector3(0, 0.07, 0)
	_disc.scale = Vector3(0.1, 1.0, 0.1)


func _exit_tree() -> void:
	Fx.give_back("disc", _disc)
	_disc = null


func _physics_process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / delay, 0.0, 1.0)
	_disc.scale = Vector3(RADIUS * k, 1.0, RADIUS * k)
	if _t < delay:
		return
	Fx.burst(global_position + Vector3(0, 0.3, 0), color, 16, 1.4)
	Audio.play(&"enemy_hurt", global_position, -6.0, 0.6)
	if target != null and not bool(target.call("is_dead")):
		var d := target.global_position - global_position
		if absf(d.y) < 1.2 and Vector2(d.x, d.z).length() < RADIUS + 0.15:
			target.call("take_damage", 1, global_position)
	queue_free()
