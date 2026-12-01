extends SceneTree
## Controlli touch: stick virtuale (dove tocchi, zona morta, forza progressiva), pulsanti, multitocco e
## la regola "i tocchi emulati come mouse non fanno attaccare". Eventi simulati: nessun dispositivo reale.

const TouchControls := preload("res://scripts/touch_controls.gd")

var fails := 0
var main: Node
var p: CharacterBody3D
var tc: Control


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func phys(n: int) -> void:
	for i in range(n):
		await physics_frame


## Le posizioni dei test sono quelle del viewport di gioco (1280x720). In headless la finestra e' 64x64 e il
## contenuto viene scalato: l'evento va espresso in coordinate finestra, il viewport lo riporta a quelle di gioco.
func win(pos: Vector2) -> Vector2:
	return root.get_final_transform() * pos


func touch(index: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = win(pos)
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func drag(index: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = win(pos)
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func strength(a: StringName) -> float:
	return Input.get_action_strength(a)


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(5)
	p = main.player
	for e in main.enemies:
		e.set_physics_process(false)
	check("lanciato con --carto-touch: l'overlay c'e'", TouchControls.wanted() and main.touch_controls != null)
	tc = main.touch_controls
	await phys(2)
	tc.size = Vector2(1280, 720)   # in headless la finestra e' 64x64

	print("=== STICK VIRTUALE ===")
	touch(0, Vector2(200, 500), true)
	check("un tocco a sinistra avvia lo stick (dove tocchi)", tc._stick_id == 0 and tc._stick_origin.distance_to(Vector2(200, 500)) < 0.01)
	drag(0, Vector2(200 + 9, 500))
	await phys(1)
	check("dentro la zona morta: nessun movimento", strength(&"move_right") == 0.0 and tc.stick_vector == Vector2.ZERO)
	drag(0, Vector2(200 + 90, 500))
	await phys(1)
	check("a fondo corsa: forza 1 a destra", absf(strength(&"move_right") - 1.0) < 0.01 and strength(&"move_left") == 0.0, str(strength(&"move_right")))
	drag(0, Vector2(200 + 54, 500))
	await phys(1)
	var mid := strength(&"move_right")
	check("a meta' corsa: forza intermedia e progressiva (niente scatto)", mid > 0.3 and mid < 0.7, "%.2f" % mid)
	drag(0, Vector2(200 - 90, 500))
	await phys(1)
	check("verso sinistra: left=1 e right torna 0", absf(strength(&"move_left") - 1.0) < 0.01 and strength(&"move_right") == 0.0)
	drag(0, Vector2(200, 500 - 400))
	await phys(1)
	check("oltre il raggio la forza resta 1 (limitata)", absf(strength(&"move_up") - 1.0) < 0.01)
	touch(0, Vector2(200, 500), false)
	await phys(1)
	check("rilasciare azzera tutto", strength(&"move_up") == 0.0 and strength(&"move_left") == 0.0 and tc._stick_id == -1)

	print("=== IL ROBOT SI MUOVE CON LO STICK ===")
	p.teleport_to(Vector3(0, 0.05, 4.0))
	await phys(3)
	var start := p.global_position
	touch(0, Vector2(200, 500), true)
	drag(0, Vector2(290, 500))
	await phys(30)
	var d := p.global_position - start
	var right := Vector3(cos(deg_to_rad(45.0)), 0.0, -sin(deg_to_rad(45.0)))
	check("stick a destra: il robot va a destra sullo schermo", d.length() > 1.0 and d.normalized().dot(right) > 0.95, str(d))
	touch(0, Vector2(290, 500), false)
	await phys(15)

	print("=== ZONE ===")
	touch(2, Vector2(100, 60), true)
	check("un tocco in alto a sinistra non avvia lo stick", tc._stick_id == -1)
	touch(2, Vector2(100, 60), false)
	touch(3, Vector2(900, 500), true)
	check("un tocco nella meta' destra (fuori dai pulsanti) non avvia lo stick", tc._stick_id == -1)
	touch(3, Vector2(900, 500), false)

	print("=== PULSANTI ===")
	var attack: Dictionary = TouchControls.BUTTONS[0]
	var ac: Vector2 = tc.button_center(attack)
	touch(1, ac, true)
	check("il pulsante Colpo preme 'attack'", Input.is_action_pressed(&"attack"))
	touch(1, ac, false)
	check("e lo rilascia", not Input.is_action_pressed(&"attack"))
	await phys(40)

	print("=== MULTITOCCO ===")
	p.teleport_to(Vector3(0, 0.05, 4.0))
	p.state = p.State.MOVE
	touch(0, Vector2(200, 500), true)
	drag(0, Vector2(290, 500))
	touch(1, ac, true)
	await phys(3)
	check("camminare e colpire insieme: stick attivo e 'attack' premuto", strength(&"move_right") > 0.9 and Input.is_action_pressed(&"attack"))
	check("il robot sta attaccando", p.state == p.State.ATTACK)
	touch(1, ac, false)
	check("lasciare Colpo non ferma lo stick", strength(&"move_right") > 0.9)
	touch(0, Vector2(290, 500), false)
	await phys(40)

	print("=== release_all ===")
	touch(0, Vector2(200, 500), true)
	drag(0, Vector2(290, 500))
	touch(1, ac, true)
	tc.release_all()
	Input.flush_buffered_events()
	check("release_all non lascia nulla premuto", strength(&"move_right") == 0.0 and not Input.is_action_pressed(&"attack"))
	touch(0, Vector2(200, 500), false)
	touch(1, ac, false)

	print("=== SU TOUCH IL MOUSE NON E' MAPPATO SULL'ATTACCO ===")
	var emulated := InputEventMouseButton.new()
	emulated.button_index = MOUSE_BUTTON_LEFT
	emulated.pressed = true
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	Input.parse_input_event(emulated)
	Input.flush_buffered_events()
	check("un clic emulato da un tocco non fa scattare 'attack'", not Input.is_action_pressed(&"attack"))
	emulated.pressed = false
	Input.parse_input_event(emulated)
	Input.flush_buffered_events()
	var has_mouse := false
	for ev in InputMap.action_get_events(&"attack"):
		has_mouse = has_mouse or ev is InputEventMouseButton
	check("'attack' non ha il mouse tra i suoi eventi (restano J e il pad)", not has_mouse)

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
