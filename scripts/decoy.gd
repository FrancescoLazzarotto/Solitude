extends StaticBody3D
## La Sagoma: un doppio di carta del robot. I nemici comuni la scambiano per lui finche' non si strappa; i guardiani no.
## Tiene premute le lastre (grid_puzzle.gd, tipo "duo"). Per i nemici e' un bersaglio come il robot, quindi ne ha gli stessi metodi.
## Livelli (forzieri delle lastre): 1 dura di piu' e regge tre colpi, 2 se ne reggono due in piedi, 3 strappandosi schizza inchiostro.

signal torn(pos: Vector3)

const MeshKit := preload("res://scripts/mesh_kit.gd")
const LURE_RANGE := 9.0
const LIFE := 5.0
const LIFE_LONG := 8.0
const LINGER := 6.0   ## strappata, resta (invisibile) finche' i colpi gia' partiti contro di lei non sono spenti

var host: Node3D
var level := 0
var hp := 1
var dead := false
var _t := 0.0
var _look := 0.0
var _shake := 0.0
var _model: Node3D
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("decoys")
	collision_layer = 0   # ne' il robot ne' i nemici ci sbattono: e' un foglio
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.1
	cs.shape = shape
	cs.position.y = 0.55
	add_child(cs)
	hp = 3 if level >= 1 else 1
	_model = Node3D.new()
	add_child(_model)
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.albedo_color = Color(0.92, 0.9, 0.82)
	_mat.roughness = 0.9
	_mat.emission_enabled = true
	_mat.emission = Color(0.5, 0.75, 0.8)
	_mat.emission_energy_multiplier = 0.25
	var mi := MeshInstance3D.new()
	mi.mesh = Fx.cached_mesh("decoy", _paper)
	mi.material_override = _mat
	_model.add_child(mi)
	_model.rotation_degrees.y = 45.0   # di fronte alla camera
	_model.scale = Vector3(1.0, 0.05, 1.0)
	create_tween().tween_property(_model, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Fx.burst(global_position + Vector3(0, 0.6, 0), Color(0.95, 0.92, 0.85), 14, 0.7)
	Audio.play(&"page_open", global_position, 2.0, 0.8)


## Un foglio ritagliato: il contorno d'inchiostro dietro, la carta davanti, la fessura degli occhi e una piega a terra.
static func _paper() -> Mesh:
	var k := MeshKit.new(true)
	var ink := Color(0.1, 0.1, 0.16)
	for s: Array in [[0.05, -0.012, ink], [0.0, 0.012, Color.WHITE]]:
		var e: float = s[0]
		k.box(Vector3(0.52 + e * 2.0, 0.44 + e, 0.02), 0.0, Vector3(0, 0.36, s[1]), s[2])
		k.box(Vector3(0.7 + e * 2.0, 0.48 + e * 2.0, 0.02), 0.0, Vector3(0, 0.86, s[1]), s[2])
		k.box(Vector3(0.52 + e * 2.0, 0.6 + e * 2.0, 0.02), 0.0, Vector3(0, 0.86, s[1]), s[2])
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(0.16 + e * 2.0, 0.3 + e, 0.02), 0.0, Vector3(0.34 * sx, 0.42, s[1]), s[2], Basis(Vector3.BACK, 0.35 * sx))
			k.box(Vector3(0.18 + e * 2.0, 0.16, 0.02), 0.0, Vector3(0.14 * sx, 0.08, s[1]), s[2])
	k.box(Vector3(0.46, 0.2, 0.012), 0.0, Vector3(0, 0.86, 0.026), ink)
	for sx: float in [-0.1, 0.1]:
		k.box(Vector3(0.07, 0.1, 0.012), 0.0, Vector3(sx, 0.86, 0.034), Color(0.45, 1.3, 1.25))
	for i in range(3):   # tratteggio a matita
		k.box(Vector3(0.22, 0.018, 0.012), 0.0, Vector3(0.06, 0.3 + 0.07 * i, 0.026), Color(0.55, 0.55, 0.6), Basis(Vector3.BACK, 0.6))
	k.box(Vector3(0.6, 0.015, 0.3), 0.0, Vector3(0, 0.01, 0.12), Color(0.85, 0.85, 0.85))
	return k.mesh()


func life() -> float:
	return LIFE_LONG if level >= 1 else LIFE


func is_dead() -> bool:
	return dead


## Come player.take_damage: true se il colpo e' andato a segno (i proiettili si fermano).
func take_damage(amount: int, _from: Vector3) -> bool:
	if dead or amount <= 0:
		return false
	hp -= 1
	_shake = 0.35
	Fx.burst(global_position + Vector3(0, 0.7, 0), Color(0.95, 0.92, 0.85), 12, 0.9)
	Audio.play(&"page_close", global_position, 0.0, 1.3)
	if hp <= 0:
		tear()
	return true


func tear() -> void:
	if dead:
		return
	dead = true
	_t = 0.0
	remove_from_group("decoys")
	Fx.burst(global_position + Vector3(0, 0.6, 0), Color(0.95, 0.92, 0.85), 22, 1.2)
	Audio.play(&"page_close", global_position, 3.0, 0.8)
	var tw := create_tween()
	tw.tween_property(_model, "scale", Vector3(1.2, 0.02, 1.2), 0.18)
	tw.tween_callback(func() -> void: _model.visible = false)
	if host != null:
		for e in host.enemies:
			e.forget(self)
	torn.emit(global_position)


func _physics_process(delta: float) -> void:
	_t += delta
	if dead:
		if _t > LINGER:
			queue_free()
		return
	_shake = maxf(0.0, _shake - delta)
	var left := life() - _t
	_model.rotation.z = sin(_t * 2.6) * 0.05 + sin(_t * 46.0) * 0.25 * _shake
	if left < 1.2:   # sta per cedere: trema
		_model.rotation.z += sin(_t * 30.0) * 0.06
	if left <= 0.0:
		tear()
		return
	_look -= delta
	if _look <= 0.0 and host != null:
		_look = 0.25
		for e in host.enemies:
			e.lure(self, LURE_RANGE)
