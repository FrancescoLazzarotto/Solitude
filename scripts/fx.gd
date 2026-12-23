extends Node
## Effetti visivi di impatto (autoload "Fx"): scintille e scuotimento della camera.
## Poche CPUParticles3D riusate a rotazione: nessuna allocazione durante il gioco.

const Settings := preload("res://scripts/settings.gd")
const POOL_SIZE := 8
const TRAUMA_DECAY := 1.8          ## quanto in fretta passa lo scuotimento (1/s)
const SHAKE_AMPLITUDE := 0.32      ## metri di spostamento massimo della camera

## Contatori per i test.
var stats: Dictionary = {}
## 0..1: l'ampiezza dello scuotimento e' trauma^2.
var trauma := 0.0

## Mesh costruite una volta sola e condivise (es. i corpi dei nemici, uguali per tipo).
var _mesh_cache := {}
var _pool: Array[CPUParticles3D] = []
var _idx := 0
var _time := 0.0


func _ready() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	for i in range(POOL_SIZE):
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 1.0
		p.lifetime = 0.55
		p.amount = 16
		p.direction = Vector3.UP
		p.spread = 180.0
		p.initial_velocity_min = 1.5
		p.initial_velocity_max = 4.0
		p.gravity = Vector3(0, -9.0, 0)
		p.mesh = mesh
		p.material_override = mat
		p.color_ramp = ramp
		add_child(p)
		_pool.append(p)


## Scintille in `pos`. `amount` particelle del colore dato.
func burst(pos: Vector3, color: Color, amount := 14, speed := 1.0) -> void:
	stats["burst"] = int(stats.get("burst", 0)) + 1
	var p := _pool[_idx]
	_idx = (_idx + 1) % POOL_SIZE
	p.emitting = false
	p.amount = amount
	p.color = color
	p.initial_velocity_min = 1.5 * speed
	p.initial_velocity_max = 4.0 * speed
	p.global_position = pos
	p.restart()
	p.emitting = true


## Lampo di un'esplosione: una sfera di luce che si allarga e svanisce.
func flash(pos: Vector3, radius: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = cached_mesh("flash", func() -> Mesh:
		var m := SphereMesh.new()
		m.radius = 1.0
		m.height = 2.0
		m.radial_segments = 20
		m.rings = 10
		return m)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.7, 0.35, 0.85)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * radius * 0.3
	var tw := create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.chain().tween_callback(mi.queue_free)


## Aggiunge "trauma" (0..1) allo scuotimento della camera.
func add_trauma(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)


func _process(delta: float) -> void:
	_time += delta
	trauma = maxf(0.0, trauma - TRAUMA_DECAY * delta)


## Spostamento da sommare alla posizione della camera.
func shake_offset() -> Vector3:
	if trauma <= 0.0:
		return Vector3.ZERO
	var a := trauma * trauma * SHAKE_AMPLITUDE * float(Settings.get_value("shake"))   # opzione: 0 = camera ferma (accessibilita')
	return Vector3(sin(_time * 53.0), sin(_time * 71.0 + 1.3), sin(_time * 47.0 + 2.1)) * a


func cached_mesh(key: String, make: Callable) -> Mesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = make.call()
	return _mesh_cache[key]
