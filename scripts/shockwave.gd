extends Node3D
## Onda d'urto a terra: un anello che si allarga. Si attraversa rotolando nel momento giusto, si para, o si resta fuori portata.

const SPEED := 6.5
const START := 0.8
const THICKNESS := 0.45

var target: Node3D
var damage := 1
var reach := 7.5
var color := Color(0.6, 0.85, 1.0)

var _r := START
var _done := false
var _ring: MeshInstance3D
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("shockwaves")
	_ring = MeshInstance3D.new()
	_ring.mesh = Fx.cached_mesh("shockwave", func() -> Mesh:
		var t := TorusMesh.new()
		t.inner_radius = 0.93
		t.outer_radius = 1.0
		t.rings = 48
		t.ring_segments = 5
		return t)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.albedo_color = color
	_ring.material_override = _mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_resize()


func radius() -> float:
	return _r


func _resize() -> void:
	_ring.scale = Vector3(_r, 3.0, _r)
	_mat.albedo_color.a = 0.9 * (1.0 - smoothstep(reach * 0.6, reach, _r))


func _physics_process(delta: float) -> void:
	_r += SPEED * delta
	if _r >= reach:
		queue_free()
		return
	_resize()
	if _done or target == null or bool(target.call("is_dead")):
		return
	var d := target.global_position - global_position
	if absf(d.y) > 1.0:
		return
	d.y = 0.0
	if absf(d.length() - _r) < THICKNESS:
		if target.has_method("try_parry") and bool(target.call("try_parry", global_position)):
			_done = true
		elif bool(target.call("take_damage", damage, global_position)):
			_done = true   # un'onda colpisce una volta sola; chi la attraversa rotolando non viene colpito
