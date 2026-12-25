extends SubViewportContainer
## Il Cartografo che cammina su un piccolo pianeta: sfondo 3D del menu iniziale, con sfondo trasparente.
## Usa il modello vero del robot e gli arredi del gioco; tutto il pianeta e' una mesh sola piu' una per le luci.

const PlayerScript := preload("res://scripts/player.gd")
const Furniture := preload("res://scripts/furniture.gd")
const MeshKit := preload("res://scripts/mesh_kit.gd")
const LevelArt := preload("res://scripts/level_art.gd")
const R := 3.0
const SPIN := 0.16   # radianti al secondo
## [tipo, gradi lungo il cammino, scostamento laterale, rotazione, colore, misura]
const THINGS := [
	["house", 28, -1.3, 20, [0.72, 0.5, 0.44], [2.0, 1.9, 1.4]], ["lamp", 8, -0.75, 0, null, null], ["tree", 52, 1.0, 0, null, null], ["tree", 62, -0.9, 0, [0.36, 0.5, 0.2], null],
	["stall", 84, -1.1, 10, [0.75, 0.32, 0.28], null], ["lamp", 100, 0.8, 0, null, null], ["column", 116, -1.0, 0, null, null], ["fountain", 140, -1.5, 0, null, null],
	["telescope", 164, 0.95, 120, null, null], ["globe", 174, -0.95, 0, null, null], ["house", 200, -1.35, -15, [0.46, 0.58, 0.68], [2.2, 2.1, 1.4]], ["lamp", 222, 0.8, 0, null, null],
	["bench", 236, -0.9, 0, null, null], ["tree", 252, 1.05, 0, null, null], ["statue", 268, -0.95, 0, null, null], ["easel", 286, 0.95, 150, null, null], ["house", 312, -1.3, 10, [0.76, 0.58, 0.32], [1.9, 1.8, 1.4]],
	["cart", 336, 1.0, 40, null, null], ["tree", 346, -0.95, 0, [0.3, 0.5, 0.24], null],
]

var _view: SubViewport
var _planet: Node3D
var _robot: CharacterBody3D
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	_view = SubViewport.new()
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.52, 0.68)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 38.0, 0.0)
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 24.0
	_view.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.position = Vector3(1.6, 4.7, 11.0)
	_view.add_child(cam)
	cam.look_at(Vector3(0.0, 2.2, 0.0))
	cam.h_offset = -2.3   # il pianeta sta a destra, le voci del menu a sinistra

	_planet = Node3D.new()
	_view.add_child(_planet)
	_build_planet()
	_robot = CharacterBody3D.new()
	_robot.set_script(PlayerScript)
	_view.add_child(_robot)
	_robot.set_physics_process(false)
	_robot.position = Vector3(0, R, 0.0)
	_robot._visual.rotation.y = deg_to_rad(-90.0)   # cammina verso destra


func _build_planet() -> void:
	var ground := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = R
	ball.height = R * 2.0
	ball.radial_segments = 40
	ball.rings = 20
	ground.mesh = ball
	ground.material_override = LevelArt.painted(Color(0.33, 0.44, 0.33), 0.95)
	_planet.add_child(ground)
	var s := MeshKit.new()
	var g := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(44):   # il sentiero
		var a := TAU * i / 44.0
		s.base = _pose(a, rng.randf_range(-0.1, 0.1), rng.randf_range(-0.2, 0.2), R - 0.03)
		s.box(Vector3(0.36, 0.1, rng.randf_range(0.6, 0.85)), 0.03, Vector3.ZERO, Color(0.6, 0.6, 0.62).darkened(rng.randf_range(0.0, 0.18)))
	for i in range(70):   # erba e sassi sparsi
		var side := rng.randf_range(0.7, 2.4) * (1.0 if rng.randf() < 0.5 else -1.0)
		s.base = _pose(rng.randf() * TAU, side, rng.randf() * TAU, R - 0.02)
		if i % 4 == 0:
			s.box(Vector3.ONE * rng.randf_range(0.12, 0.26), 0.04, Vector3.ZERO, Color(0.5, 0.52, 0.56))
		else:
			for k in range(4):
				s.frustum(0.05, 0.0, rng.randf_range(0.14, 0.3), 4, Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)), Color(0.24, 0.46, 0.24).lightened(rng.randf() * 0.15), Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), 0.35))
	for th: Array in THINGS:
		var pose := _pose(deg_to_rad(th[1]), th[2], deg_to_rad(th[3]), R - 0.04)
		s.base = pose
		g.base = pose
		var it := {}
		if th[4] != null:
			it["color"] = th[4]
		if th[5] != null:
			it["size"] = th[5]
		Furniture._draw(th[0], s, g, it, rng)
	for part: Array in [[s, LevelArt.painted(Color.WHITE, 0.85)], [g, _glow()]]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0].mesh()
		mi.material_override = part[1]
		_planet.add_child(mi)


func _glow() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.emission_enabled = true
	m.emission = Color(1.0, 0.72, 0.38)
	m.emission_energy_multiplier = 1.3
	return m


## Un punto sulla superficie: `a` lungo il sentiero, `side` metri di lato (verso la camera), con la base che guarda in fuori.
static func _pose(a: float, side: float, yaw: float, r: float) -> Transform3D:
	var up := Vector3(sin(a), cos(a), side / R).normalized()
	var x := Vector3(cos(a), -sin(a), 0.0)
	var z := x.cross(up).normalized()
	x = up.cross(z).normalized()
	return Transform3D(Basis(x, up, z) * Basis(Vector3.UP, yaw), up * r)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_planet.rotation.z = _t * SPIN
	# Il passo del robot, con le sue vere articolazioni.
	var ph := _t * 5.0
	for i in range(2):
		var sgn := 1.0 if i == 0 else -1.0
		_robot._feet[i].position = Vector3(-0.14 * sgn, -0.52 + maxf(0.0, cos(ph) * sgn) * 0.09, -0.04 - sin(ph) * 0.15 * sgn)
	_robot._hand.position = Vector3(-0.4, -0.12, -0.04 + sin(ph) * 0.13)
	_robot._rig.position.y = 0.55 + absf(cos(ph)) * 0.035
	_robot._rig.rotation = Vector3(-0.07, 0.0, sin(ph) * 0.035)
