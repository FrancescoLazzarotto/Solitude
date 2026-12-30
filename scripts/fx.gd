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
var _free := {}   ## tipo -> pezzi visivi pronti da prestare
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
	var mi := borrow("flash")
	var mat := mi.material_override as StandardMaterial3D
	mat.albedo_color = Color(1.0, 0.7, 0.35, 0.85)
	mi.global_position = pos
	mi.scale = Vector3.ONE * radius * 0.3
	var tw := create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.chain().tween_callback(give_back.bind("flash", mi))


## Chi e' fatto di carta finisce appallottolato: una pallina che salta, rotola e resta un attimo a terra. `away` = da che parte.
func wad(pos: Vector3, color: Color, size: float, away: Vector3) -> void:
	var mi := borrow("wad")
	(mi.material_override as StandardMaterial3D).albedo_color = color.lerp(Color(0.93, 0.89, 0.8), 0.6)
	mi.scale = Vector3.ONE * size * 1.5
	mi.global_position = pos + Vector3(0, size * 1.6, 0)
	mi.rotation = Vector3(pos.x, pos.z, 0.0)
	var axis := Vector3.UP.cross(away) if away.length() > 0.1 else Vector3.RIGHT
	var from := mi.position
	var turn := mi.basis.orthonormalized()
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var hop := absf(sin(minf(t, 1.0) * PI * 1.5 + PI * 0.5)) * (1.0 - t) * size * 1.2   # cade, rimbalza, si ferma
		mi.position = Vector3(from.x + away.x * t * 0.9, pos.y + size * 0.85 + hop, from.z + away.z * t * 0.9)
		mi.basis = (Basis(axis.normalized(), t * 5.0) * turn).scaled(Vector3.ONE * size * lerpf(1.5, 1.0, minf(1.0, t * 4.0))), 0.0, 1.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(1.1)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.25)
	tw.tween_callback(give_back.bind("wad", mi))


func _wad_mesh() -> ArrayMesh:
	var ico := SphereMesh.new()
	ico.radius = 1.0
	ico.height = 2.0
	ico.radial_segments = 9
	ico.rings = 5
	var a := ico.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, idx.size(), 3):
		var p: Array[Vector3] = []
		for k in range(3):
			var q := v[idx[i + k]].snapped(Vector3.ONE * 0.001)
			p.append(q * (0.86 + 0.2 * sin(q.x * 9.1 + q.y * 14.3 + q.z * 6.7)))   # grinze: stesso punto, stesso scarto
		var n := (p[2] - p[0]).cross(p[1] - p[0])
		if n.length() < 0.0001:
			continue
		var shade := 0.82 + 0.18 * absf(sin(i * 2.7))
		for q: Vector3 in p:
			st.set_normal(n.normalized())
			st.set_color(Color(shade, shade, shade))
			st.add_vertex(q)
	return st.commit()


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


## Pezzi visivi riusati (lampi, onde, cerchi a terra, bombe, proiettili). Creare o duplicare un materiale durante il gioco
## costa 60-150 ms (Godot ricompila lo shader): qui ognuno si crea una volta e poi si presta e si riprende.
func borrow(key: String) -> MeshInstance3D:
	var free: Array = _free.get_or_add(key, [])
	var mi: MeshInstance3D = _make_piece(key) if free.is_empty() else free.pop_back()
	mi.visible = true
	return mi


func give_back(key: String, mi: MeshInstance3D) -> void:
	if mi == null or not is_instance_valid(mi) or not is_inside_tree():
		return
	mi.visible = false
	(_free.get_or_add(key, []) as Array).append(mi)


func _make_piece(key: String) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	var mi := MeshInstance3D.new()
	match key:
		"flash", "wave", "disc":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			if key == "disc":
				var cm := CylinderMesh.new()
				cm.top_radius = 1.0
				cm.bottom_radius = 1.0
				cm.height = 0.02
				mi.mesh = cm
				m.albedo_color = Color(1.0, 0.25, 0.15, 0.3)
			else:
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				if key == "wave":
					var t := TorusMesh.new()
					t.inner_radius = 0.93
					t.outer_radius = 1.0
					t.rings = 48
					t.ring_segments = 5
					mi.mesh = t
				else:
					var sp := SphereMesh.new()
					sp.radius = 1.0
					sp.height = 2.0
					sp.radial_segments = 20
					sp.rings = 10
					mi.mesh = sp
		"bomb":
			var k: RefCounted = load("res://scripts/mesh_kit.gd").new()
			k.frustum(0.12, 0.2, 0.12, 8, Vector3(0, -0.2, 0))
			k.frustum(0.2, 0.2, 0.14, 8, Vector3(0, -0.08, 0), Color(1.4, 1.3, 1.2))
			k.frustum(0.2, 0.1, 0.12, 8, Vector3(0, 0.06, 0))
			k.frustum(0.05, 0.05, 0.09, 6, Vector3(0, 0.18, 0), Color(2.0, 1.6, 0.9))
			mi.mesh = k.mesh()
			m.albedo_color = Color(0.24, 0.25, 0.3)
			m.vertex_color_use_as_albedo = true
			m.emission_enabled = true
			m.emission = Color(1.0, 0.35, 0.15)
		"shot":
			var sp := SphereMesh.new()
			sp.radius = 0.16
			sp.height = 0.32
			sp.radial_segments = 10
			sp.rings = 5
			mi.mesh = sp
			m.emission_enabled = true
			m.emission_energy_multiplier = 3.5
		"wad":
			mi.mesh = _wad_mesh()
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.95
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	return mi


## Prepara in anticipo i pezzi di un combattimento (all'avvio, dietro la dissolvenza dal nero).
func warm_up() -> void:
	for entry: Array in [["flash", 3], ["wave", 4], ["disc", 5], ["bomb", 5], ["shot", 16], ["wad", 4]]:
		var got: Array = []
		for i in range(entry[1]):
			got.append(borrow(entry[0]))
		for mi: MeshInstance3D in got:
			give_back(entry[0], mi)


func cached_mesh(key: String, make: Callable) -> Mesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = make.call()
	return _mesh_cache[key]
