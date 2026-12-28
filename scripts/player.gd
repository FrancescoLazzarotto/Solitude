extends CharacterBody3D
## Il piccolo robot: movimento, rotolo, attacco con la spada, vita e stamina.

signal died
signal fell
signal stats_changed
signal hit_landed
signal parry_done(from_pos: Vector3)
signal finisher_swung(dir: Vector3)   ## il terzo colpo della catena e' partito
signal dodged(from_pos: Vector3)       ## schivata perfetta
signal rolled(pos: Vector3)            ## un pezzo di rotolo (per la scia d'inchiostro)
signal tool_requested(tool: String)   ## il robot usa lo strumento in mano (bombe o rampino): ci pensa Main

enum State { MOVE, ATTACK, ROLL, HURT, DEAD, DRINK, CHARGE, PARRY, GRAPPLE }

const Settings := preload("res://scripts/settings.gd")
const Stamps := preload("res://scripts/stamps.gd")
const SlashShader := preload("res://shaders/slash.gdshader")
const MeshKit := preload("res://scripts/mesh_kit.gd")

# ---------------------------------------------------------------------------
# VALORI DI "FEELING": cambiali per modificare la sensazione di gioco.
# ---------------------------------------------------------------------------
const WALK_SPEED := 5.0
const ACCEL := 42.0
const FRICTION := 55.0
const GRAVITY := 25.0

const ROLL_SPEED := 9.5
const ROLL_TIME := 0.42
const ROLL_IFRAMES := 0.30         ## secondi di invulnerabilità all'inizio del rotolo
const ROLL_COST := 25.0

const ATTACK_COST := 18.0
const ATTACK_TIME := 0.42
const ATTACK_HIT_TIME := 0.12      ## istante del colpo dentro l'animazione
const ATTACK_LUNGE_SPEED := 3.5
const ATTACK_RANGE := 2.2
const ATTACK_ARC_DOT := 0.3        ## 1.0 = solo davanti, 0 = semicerchio
const ATTACK_DAMAGE := 1
const ATTACK_CHAIN_TIME := 0.30    ## da qui si può concatenare un altro attacco
const ATTACK_CANCEL_TIME := 0.20   ## da qui si può annullare l'attacco con un rotolo
const AIM_ASSIST_RANGE := 3.2

## Colpo caricato: tenendo premuto dopo un fendente ci si carica; al rilascio parte un colpo che rompe la corazza.
const CHARGE_TIME := 0.5
const CHARGE_MOVE_FACTOR := 0.35
const HEAVY_COST := 30.0
const HEAVY_TIME := 0.55
const HEAVY_RANGE := 2.7
const HEAVY_ARC_DOT := -0.1
const HEAVY_DAMAGE := 3
const HEAVY_LUNGE_SPEED := 7.0

## Catena: due fendenti e una chiusura larga. Se ci si ferma, si ricomincia dal primo.
const COMBO_KEEP := 0.55           ## secondi di pausa concessi tra un colpo e l'altro
const FINISH_DAMAGE := 2
const FINISH_TIME := 0.5
const FINISH_CHAIN_TIME := 0.42
const FINISH_RANGE := 2.6
const FINISH_ARC_DOT := -0.1
const FINISH_LUNGE_SPEED := 6.0

## Affondo: attaccando durante il rotolo se ne esce con una stoccata lunga e stretta. Vale come primo colpo della catena.
const THRUST_FROM := 0.24          ## da qui il rotolo si puo' trasformare in affondo
const THRUST_RANGE := 2.9
const THRUST_ARC_DOT := 0.72
const THRUST_LUNGE_SPEED := 11.0

## Risposta: subito dopo una parata, il colpo salta addosso a chi e' rimasto scoperto e vale come una chiusura.
const RIPOSTE_WINDOW := 1.1
const RIPOSTE_REACH := 5.0
const RIPOSTE_SPEED := 15.0

## Schivata perfetta: rotolare quando il colpo sta gia' arrivando. Il tempo rallenta, il fiato torna, il colpo dopo fa male.
const PERFECT_WINDOW := 0.16
const PERFECT_SLOW := 0.3          ## secondi veri di rallentatore
const FOCUS_TIME := 1.6

const PARRY_WINDOW := 0.2          ## la parata riesce se il colpo arriva entro questo tempo dalla pressione
const PARRY_TIME := 0.45           ## durata totale: chi sbaglia resta scoperto
const PARRY_COST := 12.0
const PARRY_REWARD := 25.0         ## stamina resa da una parata riuscita
const GRAPPLE_SPEED := 17.0

const STAMINA_REGEN := 40.0
const STAMINA_REGEN_DELAY := 0.7
const INPUT_BUFFER := 0.15

const HURT_TIME := 0.25
const HURT_INVULN := 0.9
const KNOCKBACK := 7.0
const HIT_STOP := 0.06

const CAMERA_YAW := deg_to_rad(45.0)   ## deve coincidere con la camera del Main
const FALL_Y := -2.5
const SAFE_SAMPLE_INTERVAL := 0.1
const SAFE_HISTORY := 8
const SWORD_REST := Vector3(-50.0, 15.0, 0.0)
const FLASK_HEAL := 2               ## cuori curati da una fiaschetta
const DRINK_TIME := 0.7            ## tempo in cui si e' vulnerabili mentre si beve
const DRINK_MOVE_FACTOR := 0.3     ## si puo' camminare piano mentre si beve
const STEP_DISTANCE := 1.9         ## metri percorsi tra un passo e il successivo
const RIG_Y := 0.55                ## quota del perno del corpo
const STEP_SOUNDS: Array[StringName] = [&"step", &"step2", &"step3", &"step4"]

var max_hp := 4
var hp := 4
var max_stamina := 100.0
var flasks := 3
var max_flasks := 3
var stamina := 100.0
var state: State = State.MOVE
var tools: Array[String] = []      ## strumenti trovati, nell'ordine ("bombs", "hook")
var tool_index := 0
var bombs := 3
var max_bombs := 3
var charge_ready := false          ## il colpo caricato e' al massimo
var heavy := false                 ## l'attacco in corso e' quello caricato
var combo := 0                     ## colpo della catena in corso: 0, 1, 2 (2 = chiusura)
var move := &""                    ## "" fendente, &"finish" chiusura, &"thrust" affondo, &"riposte" risposta
var stamps: Array[String] = []     ## timbri portati addosso (stamps.gd)
var perfects := 0                  ## schivate perfette, per le statistiche
var finishers := 0
var facing := Vector3(1.0, 0.0, 1.0).normalized()
var wind := Vector3.ZERO           ## spinta del vento (m/s): la decide il Main; rotolando non si sente

var _state_time := 0.0
var _invuln_time := 0.0
var _stamina_delay := 0.0
var _buffer_action := &""
var _buffer_time := 0.0
var _roll_dir := Vector3.ZERO
var _hit_done := false
var _combo_t := 0.0                ## quanto resta per continuare la catena
var _riposte_t := 0.0
var _riposte_to: Node3D
var _focus_t := 0.0                ## il prossimo colpo a segno fa un danno in piu'
var _perfect_done := false
var _ink_dist := 0.0
var _slow_until := 0               ## ms veri: fin quando il tempo resta rallentato
var _swing_flip := false
var _safe_history: Array[Vector3] = []
var _safe_timer := 0.0
var _step_dist := 0.0
var _step_index := 0

var _visual: Node3D
var _rig: Node3D
var _sword_pivot: Node3D
var _light: OmniLight3D
var daylight := 0.0:              ## all'aperto, di giorno, la lucina del robot quasi non si vede
	set(v):
		if v != daylight:
			daylight = v
			if _light != null:
				_light.light_energy = (2.4 if _lantern_on else 1.2) * (1.0 - 0.75 * daylight)
var _lantern_on := false
var _feet: Array[MeshInstance3D] = []
var _tails: Array[MeshInstance3D] = []   ## code della sciarpa: [prima, punta, prima, punta]
var _hand: MeshInstance3D          ## mano libera (l'altra regge la spada)
var _slash: MeshInstance3D
var _slash_mat: ShaderMaterial
var _slash_tween: Tween
var _walk_phase := 0.0
var _walk_blend := 0.0             ## 0 = fermo, 1 = passo pieno
var _idle_t := 0.0
var _squash := 0.0                 ## molla di schiacciamento (atterraggi, colpi): >0 basso e largo
var _squash_v := 0.0
var _was_airborne := false
var _attack_held := false          ## attacco mai rilasciato da quando e' partito il fendente
var _parried := false
var stubborn_used := false         ## il timbro del testardo vale una volta per riposo
var hits_taken := 0   ## colpi subiti e parati: servono a obiettivi e statistiche
var parries := 0
var _grapple_from := Vector3.ZERO
var _grapple_to := Vector3.ZERO
var _grapple_time := 0.0
var _rope: MeshInstance3D
var _rope_end := Vector3.ZERO
var _rope_t := 0.0
var _blade_mat: StandardMaterial3D
var _scarf_mat: StandardMaterial3D
var _shield: MeshInstance3D
var _body_mat: StandardMaterial3D
var _swing_tween: Tween
var _flash_tween: Tween


func _ready() -> void:
	floor_snap_length = 0.4
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.1
	col.shape = shape
	col.position.y = 0.55
	add_child(col)

	_visual = Node3D.new()
	_visual.rotation.y = atan2(-facing.x, -facing.z)
	add_child(_visual)
	_rig = Node3D.new()
	_rig.position.y = RIG_Y
	_visual.add_child(_rig)

	_body_mat = _material(Color(0.74, 0.77, 0.82), 0.0)
	_body_mat.vertex_color_use_as_albedo = true
	var dark_mat := _material(Color(0.18, 0.2, 0.25), 0.0)
	var glow_mat := _material(Color(0.3, 0.9, 1.0), 2.0)

	# Proporzioni da giocattolo: testone, corpo a pera, due occhi tondi in una maschera scura.
	# Le mesh sono disegnate con i piedi a y=0 e poi abbassate di RIG_Y.
	var down := Vector3(0.0, -RIG_Y, 0.0)
	_add_mesh(_rig, Fx.cached_mesh("robot_body", func() -> Mesh:
		var k := MeshKit.new(true)
		k.lathe(PackedVector2Array([Vector2(0, 0.1), Vector2(0.17, 0.11), Vector2(0.27, 0.19), Vector2(0.31, 0.32), Vector2(0.27, 0.48), Vector2(0.19, 0.6), Vector2(0, 0.64)]), 18)
		k.lathe(PackedVector2Array([Vector2(0, 0.62), Vector2(0.2, 0.635), Vector2(0.31, 0.71), Vector2(0.35, 0.84), Vector2(0.33, 0.98), Vector2(0.24, 1.1), Vector2(0.11, 1.155), Vector2(0, 1.165)]), 20)
		return k.mesh()), _body_mat, down)
	_add_mesh(_rig, Fx.cached_mesh("robot_dark", func() -> Mesh:
		var k := MeshKit.new(true)
		k.box(Vector3(0.46, 0.25, 0.16), 0.11, Vector3(0, 0.9, -0.265), Color.WHITE, Basis(Vector3.RIGHT, 0.22))   # maschera, appena rivolta in su: la camera guarda dall'alto
		k.frustum(0.022, 0.018, 0.2, 6, Vector3(0.0, 1.15, 0.0), Color.WHITE, Basis(Vector3.RIGHT, 0.18))
		for sx: float in [-1.0, 1.0]:
			k.frustum(0.1, 0.08, 0.07, 10, Vector3(0.33 * sx, 0.86, 0.0), Color(1.3, 1.3, 1.3), Basis(Vector3.BACK, -PI * 0.5 * sx))
			k.blob(0.1, Vector3(0.29 * sx, 0.52, 0.0))
		return k.mesh()), dark_mat, down)
	_add_mesh(_rig, Fx.cached_mesh("robot_glow", func() -> Mesh:
		var k := MeshKit.new()
		for sx: float in [-0.1, 0.1]:
			k.lathe(PackedVector2Array([Vector2(0, -0.075), Vector2(0.036, -0.055), Vector2(0.048, 0), Vector2(0.036, 0.055), Vector2(0, 0.075)]), 16, Vector3(sx, 0.915, -0.335))
		k.blob(0.06, Vector3(0.0, 1.37, 0.04))
		return k.mesh()), glow_mat, down)

	_build_details(dark_mat, glow_mat)

	# Spada: il perno è la "mano", la lama punta verso -Z.
	_sword_pivot = Node3D.new()
	_sword_pivot.position = Vector3(0.38, -0.05, -0.1)
	_sword_pivot.rotation_degrees = SWORD_REST
	_rig.add_child(_sword_pivot)
	var blade: Mesh = Fx.cached_mesh("robot_blade", func() -> Mesh:
		var k := MeshKit.new()
		var lay := Basis(Vector3.RIGHT, -PI * 0.5)
		k.lathe(PackedVector2Array([Vector2(0, -0.42), Vector2(0.05, -0.41), Vector2(0.062, -0.2), Vector2(0.066, 0.16), Vector2(0.045, 0.34), Vector2(0, 0.46)]), 10, Vector3.ZERO, Color.WHITE, Color.WHITE, lay, 0.0, 0, 0.55)
		return k.mesh())
	_blade_mat = _material(Color(0.8, 0.95, 1.0), 1.2)
	_add_mesh(_sword_pivot, blade, _blade_mat, Vector3(0.0, 0.0, -0.5))
	var hilt: Mesh = Fx.cached_mesh("robot_hilt", func() -> Mesh:
		var k := MeshKit.new(true)
		k.box(Vector3(0.24, 0.08, 0.08), 0.04)
		k.blob(0.085, Vector3(0, 0, 0.06))   # la mano che la regge
		return k.mesh())
	_add_mesh(_sword_pivot, hilt, dark_mat, Vector3(0.0, 0.0, -0.08))

	_build_slash()
	_build_tools()

	_light = OmniLight3D.new()
	_light.light_color = Color(0.5, 0.9, 1.0)
	_light.light_energy = 1.2
	_light.omni_range = 5.0
	_light.position.y = 1.2
	add_child(_light)


## Dettagli che raccontano il mestiere: un rotolo di carta sulla schiena (e' il Cartografo), una cintura luminosa,
## due piedoni e una sciarpa rossa che vola quando corre (e lo fa trovare subito con gli occhi).
func _build_details(dark_mat: StandardMaterial3D, glow_mat: StandardMaterial3D) -> void:
	var paper := _material(Color(0.93, 0.86, 0.68), 0.0)
	var scroll := CylinderMesh.new()
	scroll.top_radius = 0.075
	scroll.bottom_radius = 0.075
	scroll.height = 0.5
	var tube := _add_mesh(_rig, scroll, paper, Vector3(0.0, -0.08, 0.33))
	tube.rotation_degrees = Vector3(0.0, 0.0, 62.0)   # in diagonale, come uno zaino da viaggio
	var cap := CylinderMesh.new()
	cap.top_radius = 0.085
	cap.bottom_radius = 0.085
	cap.height = 0.04
	for sgn in [-1.0, 1.0]:
		var c := _add_mesh(tube, cap, dark_mat, Vector3(0.0, 0.25 * sgn, 0.0))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Cintura luminosa (anello sottile attorno al busto).
	var belt := TorusMesh.new()
	belt.inner_radius = 0.278
	belt.outer_radius = 0.318
	var b := _add_mesh(_rig, belt, glow_mat, Vector3(0.0, -0.2, 0.0))
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var scarf_mat := _material(Color(0.86, 0.26, 0.2), 0.0)
	_scarf_mat = scarf_mat
	scarf_mat.vertex_color_use_as_albedo = true
	scarf_mat.roughness = 0.9
	_add_mesh(_rig, Fx.cached_mesh("robot_scarf", func() -> Mesh:
		var k := MeshKit.new()
		k.lathe(PackedVector2Array([Vector2(0.1, -0.03), Vector2(0.27, -0.015), Vector2(0.33, 0.04), Vector2(0.3, 0.11), Vector2(0.1, 0.13)]), 16, Vector3.ZERO, Color(0.8, 0.8, 0.8), Color(1.1, 1.1, 1.1), Basis.IDENTITY, 0.05, 3)
		k.blob(0.085, Vector3(-0.13, 0.05, 0.28))
		return k.mesh()), scarf_mat, Vector3(0.0, 0.0, 0.0))
	for i in range(2):   # due code, ognuna di due pezzi: il secondo segue il primo in ritardo
		var up: Node3D = _rig
		for j in range(2):
			var tail := _add_mesh(up, Fx.cached_mesh("robot_tail_%d" % j, func() -> Mesh:
				var k := MeshKit.new(true)
				k.round_kit = true
				k.box(Vector3(0.13 + 0.03 * j, 0.03, 0.25), 0.014, Vector3(0, 0, 0.12), Color(1.25, 1.25, 1.25) if j == 0 else Color(1.1, 1.1, 1.1))
				return k.mesh()), scarf_mat, Vector3(-0.17 + 0.1 * i, 0.06, 0.29) if j == 0 else Vector3(0, 0, 0.22))
			_tails.append(tail)
			up = tail
	for sgn in [-1.0, 1.0]:
		var foot := _sphere(0.125)
		var fm := _add_mesh(_rig, foot, dark_mat, Vector3(0.14 * sgn, -0.52, -0.04))
		fm.scale = Vector3(1.0, 0.55, 1.4)
		_feet.append(fm)
	_hand = _add_mesh(_rig, _sphere(0.085), dark_mat, Vector3(-0.4, -0.12, -0.04))


## Scia della spada: un arco orizzontale davanti al robot; lo shader ne accende solo il tratto appena percorso.
func _build_slash() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	for i in range(n):
		for q: Array in [[i, 0], [i, 1], [i + 1, 1], [i, 0], [i + 1, 1], [i + 1, 0]]:
			var k := float(q[0]) / float(n)
			var a := deg_to_rad(lerpf(-95.0, 95.0, k))
			var r := 0.75 if q[1] == 0 else 1.75
			st.set_uv(Vector2(k, float(q[1])))
			st.add_vertex(Vector3(sin(a) * r, 0.0, -cos(a) * r))
	_slash_mat = ShaderMaterial.new()
	_slash_mat.shader = SlashShader
	_slash = MeshInstance3D.new()
	_slash.mesh = st.commit()
	_slash.material_override = _slash_mat
	_slash.position.y = 0.55
	_slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slash.visible = false
	_visual.add_child(_slash)


## Fune del rampino e scudo di luce della parata (nascosti finche' non servono).
func _build_tools() -> void:
	var rope := BoxMesh.new()
	rope.size = Vector3(0.05, 0.05, 1.0)
	_rope = _add_mesh(self, rope, _material(Color(0.55, 1.0, 0.75), 1.5), Vector3.ZERO)
	_rope.top_level = true
	_rope.visible = false
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rope.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var arc := TorusMesh.new()
	arc.inner_radius = 0.5
	arc.outer_radius = 0.6
	arc.rings = 20
	arc.ring_segments = 5
	_shield = _add_mesh(_visual, arc, _material(Color(0.6, 0.95, 1.0), 2.0), Vector3(0.0, 0.65, -0.55))
	_shield.rotation_degrees.x = 90.0
	_shield.visible = false
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Ciclo fisico ----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		velocity.z = move_toward(velocity.z, 0.0, FRICTION * delta)
		_apply_gravity(delta)
		move_and_slide()
		return

	_state_time += delta
	_invuln_time = maxf(0.0, _invuln_time - delta)
	_buffer_time = maxf(0.0, _buffer_time - delta)
	_riposte_t = maxf(0.0, _riposte_t - delta)
	_focus_t = maxf(0.0, _focus_t - delta)
	if state != State.ATTACK:
		_combo_t = maxf(0.0, _combo_t - delta)
	_read_input_buffer()
	_regen_stamina(delta)
	if not Input.is_action_pressed("attack"):
		_attack_held = false
	if state == State.GRAPPLE:
		_tick_grapple()
		_update_visual(delta)
		return

	match state:
		State.MOVE:
			_tick_move(delta)
		State.ATTACK:
			_tick_attack(delta)
		State.ROLL:
			_tick_roll(delta)
		State.HURT:
			_tick_hurt(delta)
		State.DRINK:
			_tick_drink(delta)
		State.CHARGE:
			_tick_charge(delta)
		State.PARRY:
			_tick_parry(delta)

	_apply_gravity(delta)
	if wind != Vector3.ZERO and state != State.ROLL:
		move_and_collide(wind * delta)
	move_and_slide()
	_track_safe_position(delta)
	if global_position.y < FALL_Y:
		fell.emit()
	_update_visual(delta)


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = maxf(velocity.y, -1.0)
	else:
		velocity.y -= GRAVITY * delta


func _move_input() -> Vector3:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# Ruota secondo la camera, così "su" va verso l'alto dello schermo.
	return Vector3(v.x, 0.0, v.y).rotated(Vector3.UP, CAMERA_YAW)


func _read_input_buffer() -> void:
	if Input.is_action_just_pressed("attack"):
		_buffer_action = &"attack"
		_buffer_time = INPUT_BUFFER
	elif Input.is_action_just_pressed("heal"):
		_buffer_action = &"heal"
		_buffer_time = INPUT_BUFFER
	elif Input.is_action_just_pressed("roll"):
		_buffer_action = &"roll"
		_buffer_time = INPUT_BUFFER
	elif InputMap.has_action("parry") and Input.is_action_just_pressed("parry"):
		_buffer_action = &"parry"
		_buffer_time = INPUT_BUFFER
	elif InputMap.has_action("tool") and Input.is_action_just_pressed("tool"):
		_buffer_action = &"tool"
		_buffer_time = INPUT_BUFFER
	elif InputMap.has_action("tool_next") and Input.is_action_just_pressed("tool_next"):
		next_tool()


func _regen_stamina(delta: float) -> void:
	if stamina < max_stamina and bool(Settings.get_value("endless_stamina")):
		stamina = max_stamina
		stats_changed.emit()
		return
	if _stamina_delay > 0.0:
		_stamina_delay -= delta
		return
	if stamina < max_stamina:
		stamina = minf(max_stamina, stamina + STAMINA_REGEN * delta)
		stats_changed.emit()


# --- Stati -----------------------------------------------------------------

func _tick_move(delta: float) -> void:
	var dir := _move_input()
	var moving := dir.length_squared() > 0.01
	var target := dir * WALK_SPEED
	var rate := ACCEL if moving else FRICTION
	velocity.x = move_toward(velocity.x, target.x, rate * delta)
	velocity.z = move_toward(velocity.z, target.z, rate * delta)
	if moving:
		facing = dir.normalized()
		_footsteps(delta)
	if _buffer_time > 0.0 and _buffer_action == &"heal":
		_start_drink()
	elif _buffer_time > 0.0 and _buffer_action == &"tool":
		_buffer_time = 0.0
		if current_tool() != "":
			tool_requested.emit(current_tool())
	elif _buffer_time > 0.0 and stamina > 0.0:
		if _buffer_action == &"roll":
			_start_roll()
		elif _buffer_action == &"attack":
			_start_attack()
		elif _buffer_action == &"parry":
			_start_parry()


func _footsteps(delta: float) -> void:
	if not is_on_floor():
		return
	_step_dist += Vector2(velocity.x, velocity.z).length() * delta
	if _step_dist >= STEP_DISTANCE:
		_step_dist = 0.0
		_step_index = (_step_index + 1) % STEP_SOUNDS.size()
		Audio.play(STEP_SOUNDS[_step_index], global_position, -4.0)


func _start_roll() -> void:
	_buffer_time = 0.0
	stamina = maxf(0.0, stamina - ROLL_COST)
	_stamina_delay = STAMINA_REGEN_DELAY
	var dir := _move_input()
	if dir.length_squared() < 0.01:
		dir = facing
	_roll_dir = dir.normalized()
	facing = _roll_dir
	state = State.ROLL
	_perfect_done = false
	_ink_dist = 0.0
	_state_time = 0.0
	Fx.burst(global_position + Vector3(0, 0.1, 0), Color(0.75, 0.75, 0.7, 0.55), 8, 0.45)   # sbuffo di polvere
	Audio.play(&"roll", global_position)
	stats_changed.emit()


func _tick_roll(_delta: float) -> void:
	var t := clampf(_state_time / ROLL_TIME, 0.0, 1.0)
	var speed := ROLL_SPEED * lerpf(1.0, 0.45, t)
	velocity.x = _roll_dir.x * speed
	velocity.z = _roll_dir.z * speed
	_ink_dist -= speed * _delta
	if _ink_dist <= 0.0:
		_ink_dist = 0.9
		rolled.emit(global_position)
	if _state_time >= THRUST_FROM and _buffer_time > 0.0 and _buffer_action == &"attack" and stamina > 0.0:
		_start_attack(&"thrust")
		return
	if _state_time >= ROLL_TIME:
		state = State.MOVE
		_state_time = 0.0


func has_stamp(id: String) -> bool:
	return id in stamps


func _start_attack(kind := &"") -> void:
	_buffer_time = 0.0
	stamina = maxf(0.0, stamina - ATTACK_COST)
	combo = (combo + 1) % 3 if _combo_t > 0.0 else 0
	if _riposte_t > 0.0 and _find_exposed() != null:
		kind = &"riposte"
		combo = 2   # dopo, la catena ricomincia
	elif kind == &"thrust":
		combo = 0
	elif combo == 2:
		kind = &"finish"
	move = kind
	_combo_t = COMBO_KEEP
	_riposte_t = 0.0
	_stamina_delay = STAMINA_REGEN_DELAY
	var dir := _move_input()
	if dir.length_squared() > 0.01:
		facing = dir.normalized()
	_assist_aim()
	state = State.ATTACK
	heavy = false
	_attack_held = true
	_state_time = 0.0
	_hit_done = false
	_swing_flip = not _swing_flip
	_play_swing()
	match move:
		&"finish", &"riposte":
			finishers += 1
			Audio.play(&"heavy", global_position, -4.0, 1.25)
			if move == &"finish":
				finisher_swung.emit(facing)
		&"thrust":
			Audio.play(&"swing", global_position, 0.0, 1.35)
		_:
			Audio.play(&"swing2" if _swing_flip else &"swing", global_position, 0.0, 1.0 + 0.08 * combo)
	stats_changed.emit()


## Il nemico scoperto da una parata, se e' a portata di salto.
func _find_exposed() -> Node3D:
	var best := RIPOSTE_REACH
	_riposte_to = null
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		if not bool(n.get("alive")) or not bool(n.get("_exposed")):
			continue
		var d := (n as Node3D).global_position.distance_to(global_position)
		if d < best:
			best = d
			_riposte_to = n
	return _riposte_to


## Durata, portata e spinta del colpo in corso.
func _attack_time() -> float:
	return HEAVY_TIME if heavy else (FINISH_TIME if move in [&"finish", &"riposte"] else ATTACK_TIME)


func _attack_lunge() -> float:
	if heavy:
		return HEAVY_LUNGE_SPEED
	match move:
		&"finish": return FINISH_LUNGE_SPEED
		&"thrust": return THRUST_LUNGE_SPEED
		&"riposte":
			if is_instance_valid(_riposte_to):   # salta addosso, e si ferma a un passo
				var to := _riposte_to.global_position - global_position
				to.y = 0.0
				if to.length() < 1.3:
					return 0.0
				facing = to.normalized()
			return RIPOSTE_SPEED
	return ATTACK_LUNGE_SPEED


func _tick_attack(delta: float) -> void:
	var leap := move == &"riposte" and not heavy
	var lunge := _attack_lunge() if _state_time < (0.26 if leap else 0.15) else 0.0
	var rate := ACCEL * (8.0 if leap else 3.0)
	velocity.x = move_toward(velocity.x, facing.x * lunge, rate * delta)
	velocity.z = move_toward(velocity.z, facing.z * lunge, rate * delta)

	var landed := _state_time >= ATTACK_HIT_TIME
	if leap and is_instance_valid(_riposte_to):   # colpisce quando arriva (o comunque alla fine del salto)
		landed = landed and (_riposte_to.global_position.distance_to(global_position) < 1.7 or _state_time >= 0.28)
	if not _hit_done and landed:
		_hit_done = true
		_do_hit()

	if _buffer_time > 0.0 and stamina > 0.0:
		if _buffer_action == &"roll" and _state_time > ATTACK_CANCEL_TIME:
			_start_roll()
			return
		if _buffer_action == &"parry" and _state_time > ATTACK_CANCEL_TIME and not heavy:
			_start_parry()
			return
		if _buffer_action == &"attack" and _state_time > (FINISH_CHAIN_TIME if move in [&"finish", &"riposte"] else ATTACK_CHAIN_TIME) and not heavy:
			_start_attack()
			return
	if _state_time >= _attack_time():
		if move in [&"finish", &"riposte"]:
			_combo_t = 0.0
		state = State.CHARGE if (_attack_held and not heavy and stamina > 0.0) else State.MOVE
		heavy = false
		charge_ready = false
		_state_time = 0.0


## Si cammina piano con la spada indietro; al rilascio parte il colpo (se la carica e' piena), altrimenti si annulla.
func _tick_charge(delta: float) -> void:
	var dir := _move_input()
	if dir.length_squared() > 0.01:
		facing = dir.normalized()
	var target := dir * WALK_SPEED * CHARGE_MOVE_FACTOR
	velocity.x = move_toward(velocity.x, target.x, ACCEL * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCEL * delta)
	_stamina_delay = maxf(_stamina_delay, 0.1)
	if not charge_ready and _state_time >= charge_time():
		charge_ready = true
		Audio.play(&"charged", global_position)
		Fx.burst(global_position + Vector3(0, 0.9, 0), Color(0.6, 0.95, 1.0), 14, 0.6)
	if _buffer_time > 0.0 and stamina > 0.0 and _buffer_action in [&"roll", &"parry"]:
		charge_ready = false
		if _buffer_action == &"roll":
			_start_roll()
		else:
			_start_parry()
		return
	if not Input.is_action_pressed("attack"):
		if charge_ready:
			_start_heavy()
		else:
			state = State.MOVE
			_state_time = 0.0


func charge_time() -> float:
	return CHARGE_TIME * (0.45 if has_stamp("patience") else 1.0)


func _start_heavy() -> void:
	move = &""
	_combo_t = 0.0
	charge_ready = false
	stamina = maxf(0.0, stamina - HEAVY_COST)
	_stamina_delay = STAMINA_REGEN_DELAY
	_assist_aim()
	state = State.ATTACK
	heavy = true
	_attack_held = false
	_state_time = 0.0
	_hit_done = false
	_swing_flip = not _swing_flip
	_play_swing()
	Audio.play(&"heavy", global_position)
	stats_changed.emit()


func _start_parry() -> void:
	_buffer_time = 0.0
	stamina = maxf(0.0, stamina - PARRY_COST)
	_stamina_delay = STAMINA_REGEN_DELAY
	state = State.PARRY
	_parried = false
	_state_time = 0.0
	Audio.play(&"swing", global_position, -6.0, 1.5)
	stats_changed.emit()


func _tick_parry(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
	velocity.z = move_toward(velocity.z, 0.0, FRICTION * delta)
	if _state_time >= PARRY_TIME:
		state = State.MOVE
		_state_time = 0.0


## Chi attacca lo chiede prima di colpire: true = colpo parato (e l'attaccante ne paga le conseguenze).
func try_parry(from_pos: Vector3) -> bool:
	if state != State.PARRY or _state_time > PARRY_WINDOW:
		return false
	var to := from_pos - global_position
	to.y = 0.0
	if to.length_squared() > 0.001:
		facing = to.normalized()
	_parried = true
	parries += 1
	_riposte_t = RIPOSTE_WINDOW
	parry_done.emit(from_pos)
	_invuln_time = maxf(_invuln_time, 0.35)
	stamina = minf(max_stamina, stamina + PARRY_REWARD)
	state = State.MOVE   # subito liberi di punire
	_state_time = 0.0
	Audio.play(&"parry", global_position)
	Fx.burst(global_position + facing * 0.6 + Vector3(0, 0.8, 0), Color(0.75, 0.95, 1.0), 24, 1.3)
	Fx.add_trauma(0.35)
	_hit_stop(HIT_STOP * 1.6)
	stats_changed.emit()
	return true


# --- Strumenti --------------------------------------------------------------

func current_tool() -> String:
	return "" if tools.is_empty() else tools[tool_index % tools.size()]


func add_tool(id: String) -> void:
	if id not in tools:
		tools.append(id)
		tool_index = tools.size() - 1   # l'ultimo trovato va subito in mano
		stats_changed.emit()


func next_tool() -> void:
	if tools.size() > 1:
		tool_index = (tool_index + 1) % tools.size()
		Audio.play(&"blip", null, -10.0)
		stats_changed.emit()


func add_max_bombs(amount: int) -> void:
	max_bombs += amount
	bombs = max_bombs
	stats_changed.emit()


## Volo col rampino fino a `to`: niente gravita' ne' ostacoli (la portata degli anelli la controlla chi lo lancia).
func start_grapple(to: Vector3) -> void:
	state = State.GRAPPLE
	_state_time = 0.0
	_buffer_time = 0.0
	_grapple_from = global_position
	_grapple_to = to
	_grapple_time = maxf(0.15, _grapple_from.distance_to(to) / GRAPPLE_SPEED)
	var d := to - global_position
	d.y = 0.0
	if d.length_squared() > 0.001:
		facing = d.normalized()
	velocity = Vector3.ZERO
	_invuln_time = maxf(_invuln_time, _grapple_time)
	show_rope(to + Vector3(0, 0.6, 0), _grapple_time)


func _tick_grapple() -> void:
	var t := clampf(_state_time / _grapple_time, 0.0, 1.0)
	global_position = _grapple_from.lerp(_grapple_to, t) + Vector3(0, sin(t * PI) * 0.7, 0)
	if t >= 1.0:
		velocity = Vector3.ZERO
		state = State.MOVE
		_state_time = 0.0
		_squash_v += 5.0
		_safe_history.clear()
		_safe_history.append(_grapple_to)


func show_rope(end: Vector3, seconds: float) -> void:
	_rope_end = end
	_rope_t = seconds


func _update_rope(delta: float) -> void:
	_rope_t -= delta
	_rope.visible = _rope_t > 0.0
	if not _rope.visible:
		return
	var a := global_position + Vector3(0, 0.6, 0)
	var len := a.distance_to(_rope_end)
	if len < 0.1:
		_rope.visible = false
		return
	var up := Vector3.UP if absf((_rope_end - a).normalized().y) < 0.95 else Vector3.RIGHT
	_rope.global_transform = Transform3D(Basis.looking_at(_rope_end - a, up) * Basis.from_scale(Vector3(1, 1, len)), (a + _rope_end) * 0.5)


func _start_drink() -> void:
	_buffer_time = 0.0
	if flasks <= 0 or hp >= max_hp:
		return
	state = State.DRINK
	_state_time = 0.0
	Audio.play(&"drink", global_position, 0.0, 1.35 if has_stamp("sip") else 1.0)
	stats_changed.emit()


func _tick_drink(delta: float) -> void:
	# Si cammina piano e si e' vulnerabili: bere in mezzo a un combattimento e' una scommessa.
	var dir := _move_input()
	var target := dir * WALK_SPEED * (1.0 if has_stamp("sip") else DRINK_MOVE_FACTOR)
	velocity.x = move_toward(velocity.x, target.x, ACCEL * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCEL * delta)
	if _state_time >= DRINK_TIME * (0.55 if has_stamp("sip") else 1.0):
		flasks -= 1
		hp = mini(max_hp, hp + FLASK_HEAL)
		Audio.play(&"heal", global_position, -3.0)
		Fx.burst(global_position + Vector3(0, 0.9, 0), Color(0.5, 1.0, 0.6), 16, 0.7)
		state = State.MOVE
		_state_time = 0.0
		stats_changed.emit()


func _tick_hurt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, FRICTION * 0.5 * delta)
	velocity.z = move_toward(velocity.z, 0.0, FRICTION * 0.5 * delta)
	if _state_time >= HURT_TIME:
		state = State.MOVE
		_state_time = 0.0


func _assist_aim() -> void:
	var best := AIM_ASSIST_RANGE
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		if not n.get("alive"):
			continue
		var to: Vector3 = (n as Node3D).global_position - global_position
		to.y = 0.0
		var dist := to.length()
		if dist < best and dist > 0.01 and facing.dot(to / dist) > 0.2:
			best = dist
			facing = to / dist


func _do_hit() -> void:
	var hit_any := false
	var strong := move in [&"finish", &"riposte"]
	var reach := HEAVY_RANGE if heavy else (FINISH_RANGE if strong else (THRUST_RANGE if move == &"thrust" else ATTACK_RANGE))
	var arc := HEAVY_ARC_DOT if heavy else (FINISH_ARC_DOT if strong else (THRUST_ARC_DOT if move == &"thrust" else ATTACK_ARC_DOT))
	var damage := HEAVY_DAMAGE if heavy else (FINISH_DAMAGE if strong else ATTACK_DAMAGE)
	if has_stamp("glass"):
		damage += 1
	if move == &"thrust" and has_stamp("dance"):
		damage += 1
	if _focus_t > 0.0:
		damage += 1
	for n: Node in get_tree().get_nodes_in_group("props_hit"):   # barili e simili: rotolano via
		n.call("struck", global_position, facing, reach)
	for n: Node in get_tree().get_nodes_in_group("enemies"):
		if not n.get("alive"):
			continue
		var d: Vector3 = (n as Node3D).global_position - global_position
		var dy := d.y
		d.y = 0.0
		var dist := d.length()
		if dist > reach or absf(dy) > 1.6:
			continue
		if dist > 0.4 and facing.dot(d / dist) < arc:
			continue
		if heavy:
			n.call("take_damage", damage, global_position, true)
		else:
			n.call("take_damage", damage, global_position)
		Audio.play(&"hit_enemy", (n as Node3D).global_position)
		hit_any = true
	if hit_any:
		if _focus_t > 0.0:
			_focus_t = 0.0
			Fx.burst(global_position + facing * 1.2 + Vector3(0, 0.8, 0), Color(0.75, 0.6, 1.0), 20, 1.4)
		if strong:
			Fx.add_trauma(0.18)
		hit_landed.emit()
		_hit_stop(HIT_STOP * (1.8 if heavy else (1.6 if strong else 1.0)))


## Rallenta il mondo per `duration` secondi veri. Se ne parte un altro nel frattempo vince quello che finisce dopo.
func _hit_stop(duration: float, scale := 0.08) -> void:
	var until := Time.get_ticks_msec() + int(duration * 1000.0)
	_slow_until = maxi(_slow_until, until)
	Engine.time_scale = scale
	await get_tree().create_timer(duration, true, false, true).timeout
	if until >= _slow_until:
		Engine.time_scale = Settings.game_speed()


## Il colpo e' arrivato mentre il rotolo era appena partito.
func _perfect_dodge(from_pos: Vector3) -> void:
	_perfect_done = true
	perfects += 1
	stamina = minf(max_stamina, stamina + ROLL_COST + 15.0)
	_stamina_delay = 0.0
	_focus_t = FOCUS_TIME
	Audio.play(&"charged", global_position, -2.0, 1.3)
	Fx.burst(global_position + Vector3(0, 0.7, 0), Color(0.75, 0.6, 1.0), 26, 1.1)
	_hit_stop(PERFECT_SLOW, 0.3)
	dodged.emit(from_pos)
	stats_changed.emit()


# --- Danni, vita, stamina --------------------------------------------------

func is_invulnerable() -> bool:
	return _invuln_time > 0.0 or state == State.GRAPPLE or (state == State.ROLL and _state_time < ROLL_IFRAMES)


func is_dead() -> bool:
	return state == State.DEAD


func take_damage(amount: int, from_pos: Vector3) -> bool:
	if state == State.ROLL and not _perfect_done and _state_time < PERFECT_WINDOW * (1.7 if has_stamp("light") else 1.0):
		_perfect_dodge(from_pos)
	if state == State.DEAD or is_invulnerable() or bool(Settings.get_value("invincible")):
		return false
	if has_stamp("glass"):
		amount += 1
	amount = mini(amount, Settings.damage_cap())   # facile: nessun colpo toglie piu' di un cuore
	hp = maxi(0, hp - amount)
	hits_taken += 1
	if hp <= 0 and has_stamp("stubborn") and not stubborn_used:
		stubborn_used = true
		hp = 1
		Fx.burst(global_position + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.4), 30, 1.4)
		Audio.play(&"heal", global_position)
	_combo_t = 0.0
	_focus_t = 0.0
	var away := global_position - from_pos
	away.y = 0.0
	if away.length_squared() < 0.001:
		away = -facing
	velocity = away.normalized() * KNOCKBACK
	_invuln_time = HURT_INVULN
	_flash()
	Audio.play(&"hit_player", global_position)
	Fx.burst(global_position + Vector3(0, 0.8, 0), Color(1.0, 0.3, 0.3), 16)
	Fx.add_trauma(0.5)
	stats_changed.emit()
	if hp <= 0:
		_die()
		return true
	state = State.HURT
	heavy = false
	charge_ready = false
	_state_time = 0.0
	return true


func _die() -> void:
	state = State.DEAD
	Audio.play(&"death", global_position)
	_rig.rotation.x = 0.0
	var tw := create_tween()
	tw.tween_property(_rig, "rotation_degrees:z", 90.0, 0.35)
	died.emit()


func revive(pos: Vector3) -> void:
	hp = max_hp
	stamina = max_stamina
	state = State.MOVE
	heavy = false
	charge_ready = false
	_state_time = 0.0
	_invuln_time = 1.0
	_rig.rotation = Vector3.ZERO
	_rig.scale = Vector3.ONE
	_rig.position.y = RIG_Y
	teleport_to(pos)
	stats_changed.emit()


func teleport_to(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	# Il punto di arrivo è sicuro per definizione: serve se cadi subito dopo.
	_safe_history.clear()
	_safe_history.append(pos)
	reset_physics_interpolation()


func heal_full() -> void:
	hp = max_hp
	flasks = max_flasks
	bombs = max_bombs
	stubborn_used = false
	stamina = max_stamina
	stats_changed.emit()


func add_max_hp(amount: int) -> void:
	max_hp += amount
	hp = max_hp
	stats_changed.emit()


func add_max_flasks(amount: int) -> void:
	max_flasks += amount
	flasks = max_flasks
	stats_changed.emit()


func add_max_stamina(amount: float) -> void:
	max_stamina += amount
	stamina = max_stamina
	stats_changed.emit()


## Come `fall_recover`, ma in un punto deciso da chi chiama (il bordo di un enigma, non l'ultima crosta calpestata).
func fall_recover_at(pos: Vector3) -> void:
	_safe_history.clear()
	fall_recover(pos)


func fall_recover(fallback: Vector3) -> void:
	## Caduto nel vuoto: perdi 1 di vita e torni sull'ultimo punto sicuro.
	hp = maxi(0, hp - 1)
	hits_taken += 1
	Audio.play(&"fall", global_position)
	stats_changed.emit()
	if hp <= 0:
		velocity = Vector3.ZERO
		_die()
		return
	teleport_to(get_safe_position(fallback))
	_invuln_time = 1.0


func set_scarf(color: Color) -> void:
	_scarf_mat.albedo_color = color


func set_lantern(on: bool) -> void:
	_light.light_color = Color(1.0, 0.85, 0.55) if on else Color(0.5, 0.9, 1.0)
	_lantern_on = on
	_light.light_energy = (2.4 if on else 1.2) * (1.0 - 0.75 * daylight)
	_light.omni_range = 9.0 if on else 5.0


# --- Punto sicuro per i salvataggi dalla caduta -----------------------------

func get_safe_position(fallback: Vector3) -> Vector3:
	if _safe_history.is_empty():
		return fallback
	return _safe_history[0]


func _track_safe_position(delta: float) -> void:
	_safe_timer -= delta
	if _safe_timer > 0.0 or not is_on_floor():
		return
	_safe_timer = SAFE_SAMPLE_INTERVAL
	if not _has_ground_around(global_position):
		return
	_safe_history.append(global_position)
	if _safe_history.size() > SAFE_HISTORY:
		_safe_history.pop_front()


func _has_ground_around(pos: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	for off: Vector3 in [Vector3(0.7, 0, 0), Vector3(-0.7, 0, 0), Vector3(0, 0, 0.7), Vector3(0, 0, -0.7)]:
		var q := PhysicsRayQueryParameters3D.create(pos + off + Vector3.UP * 0.5, pos + off + Vector3.DOWN * 1.2)
		q.exclude = [get_rid()]
		if space.intersect_ray(q).is_empty():
			return false
	return true


# --- Aspetto ---------------------------------------------------------------

func _update_visual(delta: float) -> void:
	_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-facing.x, -facing.z), 1.0 - exp(-18.0 * delta))
	_animate(delta)
	_update_rope(delta)
	_shield.visible = state == State.PARRY and _state_time <= PARRY_WINDOW
	_blade_mat.emission_energy_multiplier = 1.2 if _focus_t <= 0.0 and _riposte_t <= 0.0 else 4.0 + 1.5 * sin(_idle_t * 26.0)
	_blade_mat.emission = Color(0.75, 0.55, 1.0) if _focus_t > 0.0 else (Color(1.0, 0.85, 0.45) if _riposte_t > 0.0 else Color(0.8, 0.95, 1.0))
	if state == State.CHARGE:
		var k := clampf(_state_time / charge_time(), 0.0, 1.0)
		_blade_mat.emission_energy_multiplier = 5.0 + 2.0 * sin(_idle_t * 24.0) if charge_ready else lerpf(1.2, 3.5, k)
		if _swing_tween == null or not _swing_tween.is_valid():
			_sword_pivot.rotation_degrees = _sword_pivot.rotation_degrees.lerp(Vector3(10.0, -130.0, 0.0), 1.0 - exp(-14.0 * delta))
	elif state == State.MOVE and (_swing_tween == null or not _swing_tween.is_valid()):
		_sword_pivot.rotation_degrees = _sword_pivot.rotation_degrees.lerp(SWORD_REST, 1.0 - exp(-14.0 * delta))
	_visual.visible = _invuln_time <= 0.0 or state == State.ROLL or int(_invuln_time * 16.0) % 2 == 0


## Passo, respiro, inclinazione e molla: tutto procedurale e solo sul modello (la fisica non ne sa nulla).
func _animate(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var walking := speed > 0.4 and is_on_floor() and state != State.ROLL
	_walk_blend = move_toward(_walk_blend, clampf(speed / WALK_SPEED, 0.0, 1.0) if walking else 0.0, delta * 7.0)
	_walk_phase = fmod(_walk_phase + speed * delta * PI / STEP_DISTANCE * 2.0, TAU)
	_idle_t += delta

	if is_on_floor():
		if _was_airborne:
			_squash_v += 5.0
		_was_airborne = false
	elif velocity.y < -3.0:
		_was_airborne = true
	_squash_v += (-_squash * 260.0 - _squash_v * 18.0) * delta
	_squash = clampf(_squash + _squash_v * delta, -0.3, 0.3)

	var swing := sin(_walk_phase)
	for i in range(_feet.size()):
		var s := swing if i == 0 else -swing
		var lift := maxf(0.0, cos(_walk_phase) * (1.0 if i == 0 else -1.0))
		_feet[i].position = Vector3(-0.14 if i == 0 else 0.14, -0.52 + lift * 0.13 * _walk_blend, -0.04 - s * 0.2 * _walk_blend)
	for i in range(_tails.size()):
		var lag := 0.0 if i % 2 == 0 else 0.9
		var wave := sin(Time.get_ticks_msec() * 0.001 * lerpf(1.6, 11.0, _walk_blend) - lag + i * 0.6)
		var hang := lerpf(1.15 if i % 2 == 0 else 0.2, 0.25 if i % 2 == 0 else -0.12, _walk_blend)
		_tails[i].rotation = Vector3(hang + wave * lerpf(0.05, 0.2, _walk_blend), wave * 0.12 - (0.14 if i < 2 else -0.1), 0.0)
	_hand.position = Vector3(-0.4, -0.12 + absf(swing) * 0.04 * _walk_blend, -0.04 + swing * 0.18 * _walk_blend)

	var breath := sin(_idle_t * 2.4) * 0.012 * (1.0 - _walk_blend)
	if state == State.ROLL:
		var t := clampf(_state_time / ROLL_TIME, 0.0, 1.0)
		_rig.rotation = Vector3(-TAU * t, 0.0, 0.0)
		_rig.position.y = RIG_Y - 0.1 * sin(t * PI)
		_rig.scale = Vector3.ONE * (1.0 - 0.14 * sin(t * PI))   # si raccoglie mentre rotola
		return
	_rig.position.y = RIG_Y + absf(cos(_walk_phase)) * 0.05 * _walk_blend + breath
	_rig.scale = Vector3(1.0 + _squash * 0.5, 1.0 - _squash + breath, 1.0 + _squash * 0.5)
	var lean := -0.13 * _walk_blend
	if state == State.DRINK:
		lean = 0.32 * sin(clampf(_state_time / DRINK_TIME, 0.0, 1.0) * PI)   # testa all'indietro
	elif state == State.HURT:
		lean = 0.3
	elif state == State.CHARGE:
		lean = 0.12
	elif state == State.PARRY:
		lean = -0.1
	elif state == State.ATTACK:
		lean = (-0.4 if heavy or move != &"" else -0.2) * (1.0 - clampf(_state_time / _attack_time(), 0.0, 1.0))
	var k := 1.0 - exp(-16.0 * delta)
	_rig.rotation.x = lerp_angle(_rig.rotation.x, lean, k)
	_rig.rotation.z = lerpf(_rig.rotation.z, swing * 0.045 * _walk_blend, k)


func _play_slash() -> void:
	if _slash_tween != null and _slash_tween.is_valid():
		_slash_tween.kill()
	_slash.visible = true
	var strong := move in [&"finish", &"riposte"]
	_slash.scale = Vector3.ONE * (1.45 if heavy else (1.4 if strong else 1.0))
	if move == &"thrust" and not heavy:   # stretta e lunga
		_slash.scale = Vector3(0.45, 1.0, 1.6)
	_slash_mat.set_shader_parameter("color", Color(1.0, 0.85, 0.45) if heavy or move == &"riposte" else (Color(0.85, 1.0, 1.0) if strong else Color(0.45, 0.85, 1.0)))
	_slash_mat.set_shader_parameter("reverse", _swing_flip)
	_slash_mat.set_shader_parameter("fade", 1.0)
	_slash_tween = create_tween()
	_slash_tween.tween_method(func(v: float) -> void: _slash_mat.set_shader_parameter("progress", v), 0.0, 1.0, 0.16) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slash_tween.tween_method(func(v: float) -> void: _slash_mat.set_shader_parameter("fade", v), 1.0, 0.0, 0.14)
	_slash_tween.tween_callback(func() -> void: _slash.visible = false)


func _play_swing() -> void:
	_play_slash()
	if _swing_tween != null and _swing_tween.is_valid():
		_swing_tween.kill()
	if move == &"thrust" and not heavy:
		_sword_pivot.rotation_degrees = Vector3(0.0, 0.0, 0.0)
		_swing_tween = create_tween()
		_swing_tween.tween_property(_sword_pivot, "position:z", -0.55, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_swing_tween.tween_property(_sword_pivot, "position:z", -0.1, 0.18)
		_swing_tween.tween_property(_sword_pivot, "rotation_degrees", SWORD_REST, 0.12)
		return
	_sword_pivot.position.z = -0.1
	if move in [&"finish", &"riposte"] and not heavy:   # un giro intero: la chiusura si riconosce dalla sagoma
		var a := 85.0 if not _swing_flip else -85.0
		_sword_pivot.rotation_degrees = Vector3(0.0, a, 0.0)
		_swing_tween = create_tween()
		_swing_tween.tween_property(_sword_pivot, "rotation_degrees", Vector3(0.0, a - signf(a) * 360.0, 0.0), 0.26) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_swing_tween.tween_property(_sword_pivot, "rotation_degrees", Vector3(SWORD_REST.x, SWORD_REST.y - signf(a) * 0.0, 0.0), 0.2).from(Vector3(0.0, a, 0.0))
		return
	var from := -85.0 if _swing_flip else 85.0
	_sword_pivot.rotation_degrees = Vector3(0.0, from, 0.0)
	_swing_tween = create_tween()
	_swing_tween.tween_property(_sword_pivot, "rotation_degrees", Vector3(0.0, -from, 0.0), 0.16) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_swing_tween.tween_property(_sword_pivot, "rotation_degrees", SWORD_REST, 0.22)


func _flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_body_mat.albedo_color = Color(1.0, 0.35, 0.3)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_body_mat, "albedo_color", Color(0.78, 0.8, 0.84), 0.3)


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _sphere(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	return m


func _material(color: Color, emission_energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	m.rim_enabled = true   # bordo di luce: il robot si stacca dallo sfondo scuro
	m.rim = 0.55
	m.rim_tint = 0.6
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission_energy
	return m
