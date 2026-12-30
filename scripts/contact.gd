extends MultiMeshInstance3D
## L'ombra di contatto sotto chi si muove: robot, nemici, abitanti, barili. Quella delle cose ferme e' gia' dipinta nel
## suolo (isle_art.gd). Una sola draw call: un MultiMesh di quadrati a terra, aggiornato ogni fotogramma.

const ContactShader := preload("res://shaders/contact.gdshader")
const MAX := 48
const NEAR := 20.0

var main: Node


func _ready() -> void:
	name = "Contact"
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var m := ShaderMaterial.new()
	m.shader = ContactShader
	material_override = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	custom_aabb = AABB(Vector3(-500, -20, -500), Vector3(1000, 60, 1000))


func _process(_delta: float) -> void:
	var p: Node3D = main.player
	if p == null:
		return
	var here := p.global_position
	var n := _put(0, p, 0.95, 0.85 if p.is_on_floor() else 0.25)
	for e: Node3D in main.enemies:
		if n >= MAX:
			break
		if is_instance_valid(e) and e.is_inside_tree() and e.alive and e._model.visible and e.global_position.distance_squared_to(here) < NEAR * NEAR:
			n = _put(n, e, 1.9 if e.kind in e.BOSSES else 1.0, 0.8)
	for s: Dictionary in main._npcs.values():
		var who := s["node"] as Node3D
		if n < MAX and who.visible and who.global_position.distance_squared_to(here) < NEAR * NEAR:
			n = _put(n, who, 0.95, 0.8)
	if main.perks != null:
		for b: Variant in main.perks.barrels:
			if n < MAX and is_instance_valid(b) and (b as Node3D).visible and (b as Node3D).global_position.distance_squared_to(here) < NEAR * NEAR:
				n = _put(n, b, 0.9, 0.8)
	multimesh.visible_instance_count = n


func _put(i: int, who: Node3D, r: float, k: float) -> int:
	var at := who.get_global_transform_interpolated().origin
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(r, 1.0, r)), Vector3(at.x, at.y + 0.03, at.z)))
	multimesh.set_instance_color(i, Color(1, 1, 1, k))
	return i + 1
