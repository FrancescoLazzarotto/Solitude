extends SceneTree
## Comandi: ogni azione ha tasto E pulsante del pad; lo stick muove il robot nella direzione giusta sullo schermo
## (camera ruotata di 45 gradi), la zona morta ignora il drift e i pulsanti fanno le stesse cose dei tasti.
## NB: prova gli EVENTI di input simulati; un pad vero non e' stato collegato.

var fails := 0
var main: Node
var p: CharacterBody3D


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func phys(n: int) -> void:
	for i in range(n):
		await physics_frame


func has_event(action: StringName, type: String) -> bool:
	for ev in InputMap.action_get_events(action):
		if type == "key" and ev is InputEventKey:
			return true
		if type == "button" and ev is InputEventJoypadButton:
			return true
		if type == "axis" and ev is InputEventJoypadMotion:
			return true
	return false


func joy_axis(axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)
	Input.flush_buffered_events()   # senza, con tanti passi di fisica per frame un tocco breve puo' perdersi: il test era instabile


func joy_button(button: JoyButton, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()   # senza, con tanti passi di fisica per frame un tocco breve puo' perdersi: il test era instabile


func reset_player() -> void:
	p.teleport_to(Vector3(0, 0.05, 4.0))
	p.hp = p.max_hp
	p.stamina = p.max_stamina
	p.state = p.State.MOVE
	p._invuln_time = 0.0
	p._state_time = 0.0
	p.velocity = Vector3.ZERO
	p.flasks = p.max_flasks
	p.facing = Vector3(0, 0, -1)


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(5)
	p = main.player
	for e in main.enemies:
		e.set_physics_process(false)

	print("=== MAPPATURA ===")
	for a: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		check("%s: tastiera E levetta" % a, has_event(a, "key") and has_event(a, "axis"))
	for a: StringName in [&"interact", &"attack", &"roll", &"heal", &"toggle_notebook"]:
		check("%s: tastiera E pulsante del pad" % a, has_event(a, "key") and has_event(a, "button"))

	print("=== STICK ===")
	reset_player()
	var start := p.global_position
	joy_axis(JOY_AXIS_LEFT_X, 1.0)
	await phys(30)
	var d := p.global_position - start
	var right := Vector3(cos(deg_to_rad(45.0)), 0.0, -sin(deg_to_rad(45.0)))
	check("stick a destra: il robot va verso la DESTRA dello schermo", d.length() > 1.0 and d.normalized().dot(right) > 0.95, "spostamento %s" % str(d))
	joy_axis(JOY_AXIS_LEFT_X, 0.0)
	await phys(20)
	reset_player()
	start = p.global_position
	joy_axis(JOY_AXIS_LEFT_Y, -1.0)
	await phys(30)
	d = p.global_position - start
	var up := Vector3(-sin(deg_to_rad(45.0)), 0.0, -cos(deg_to_rad(45.0)))
	check("stick in su: il robot va verso l'ALTO dello schermo", d.length() > 1.0 and d.normalized().dot(up) > 0.95, "spostamento %s" % str(d))
	joy_axis(JOY_AXIS_LEFT_Y, 0.0)
	await phys(20)
	reset_player()
	start = p.global_position
	joy_axis(JOY_AXIS_LEFT_X, 0.2)
	joy_axis(JOY_AXIS_LEFT_Y, -0.15)
	await phys(30)
	var drift := Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length()   # in orizzontale: la caduta dal punto di teletrasporto non conta
	check("il drift sotto la zona morta non muove il robot", drift < 0.02, "%.4f m" % drift)
	joy_axis(JOY_AXIS_LEFT_X, 0.0)
	joy_axis(JOY_AXIS_LEFT_Y, 0.0)
	await phys(5)

	print("=== PULSANTI ===")
	reset_player()
	joy_button(JOY_BUTTON_X, true)
	await phys(3)
	var attacking: bool = p.state == p.State.ATTACK
	joy_button(JOY_BUTTON_X, false)
	check("X attacca", attacking)
	await phys(40)
	reset_player()
	joy_axis(JOY_AXIS_LEFT_X, 1.0)
	await phys(4)
	joy_button(JOY_BUTTON_B, true)
	await phys(3)
	var rolling: bool = p.state == p.State.ROLL
	joy_button(JOY_BUTTON_B, false)
	joy_axis(JOY_AXIS_LEFT_X, 0.0)
	check("B rotola", rolling)
	await phys(40)
	reset_player()
	p.hp = 1
	joy_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await phys(3)
	var drinking: bool = p.state == p.State.DRINK
	joy_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	check("RB beve la fiaschetta", drinking)
	await phys(60)
	reset_player()
	var notebook_before: bool = main.notebook.visible
	joy_button(JOY_BUTTON_Y, true)
	await phys(2)
	joy_button(JOY_BUTTON_Y, false)
	var opened: bool = main.notebook.visible
	await phys(2)
	joy_button(JOY_BUTTON_Y, true)
	await phys(2)
	joy_button(JOY_BUTTON_Y, false)
	check("Y apre e richiude il taccuino", not notebook_before and opened and not main.notebook.visible)
	await phys(3)
	# A = interagisci: vicino al santuario il robot riposa (checkpoint/messaggio).
	reset_player()
	p.teleport_to(Vector3(0, 0.05, 7.5))
	await phys(3)
	var near: Node3D = main._nearest
	joy_button(JOY_BUTTON_A, true)
	await phys(2)
	joy_button(JOY_BUTTON_A, false)
	check("A interagisce con l'oggetto piu' vicino (il santuario)", near == main.shrine_it and main.hud._toast.modulate.a > 0.5)

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
