extends SceneTree
## I Fogli: piegare, disegni che combaciano, inchiostro che si stampa, nemici schiacciati, le Forbici, salvataggio, santuari che si toccano.
## Il robot cammina davvero (input simulati, fisica vera).   godot --headless --fixed-fps 60 --path . --script tests/folds_test.gd -- --carto-test

const Bot := preload("res://tests/bot.gd")
var fails := 0
var main: Node
var p: CharacterBody3D
var f: Node3D
var bot: RefCounted


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func phys(n: int) -> void:
	for i in range(n):
		await physics_frame
		Engine.time_scale = 1.0


## Cammina verso il punto (x, z) della striscia `i`. Ritorna true se ci arriva.
func walk(i: int, x: float, z: float, secs := 6.0) -> bool:
	for t in range(int(secs * 60.0)):
		await phys(1)
		bot.release_all()
		var to: Vector3 = f.world(i, x, z) - p.global_position
		to.y = 0.0
		if to.length() < 0.35:
			return true
		bot.steer(to.normalized())
	bot.release_all()
	return false


func fold(i: int) -> bool:
	bot.release_all()
	var ok: bool = f.fold(i)
	for t in range(150):
		await phys(1)
		if f.folding < 0.0 and p.is_physics_processing():
			break
	return ok


func press(action: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await phys(2)


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.scenes_auto = false
	root.add_child(main)
	await phys(5)
	p = main.player
	f = main.folds
	bot = Bot.new(self, main, 1)
	for e in main.enemies:
		e.set_physics_process(false)
	var n_enemies: int = main.enemies.size()

	print("=== PORTE ===")
	check("all'inizio si vede solo la prima porta", f._doors[0]["node"].visible and not f._doors[1]["node"].visible and not f._doors[3]["it"].enabled)
	for s: Dictionary in f.Data.SHEETS:
		p.teleport_to(s["door"] + Vector3(0.9, 0.05, 1.1))
		await phys(20)
		check("davanti alla porta %s si sta in piedi" % s["id"], p.is_on_floor() and p.global_position.distance_to(s["door"]) < 1.9, str(p.global_position))
	p.teleport_to(main._shrine_pos + Vector3(0, 0.05, 1.5))
	await phys(5)
	await press("toggle_map")
	check("nel mondo il tasto mappa apre la mappa", main.map_view.visible and not f.viewing)
	main.map_view.close()

	print("=== PRIMO FOGLIO ===")
	f.build("fold1")
	await phys(20)
	check("si comincia sulla prima striscia", f.strip_at(p.global_position) == 0 and p.is_on_floor())
	var hp: int = p.hp
	check("senza piegare non si passa", not await walk(2, 1.0, 0.0, 4.0))
	check("chi cade torna sul foglio e perde un cuore", f.strip_at(p.global_position) == 0 and p.hp < hp and f.active())
	p.heal_full()
	await walk(0, 4.0, 0.0)
	bot.release_all()
	await phys(10)
	await press("toggle_map")
	check("il tasto mappa alza lo sguardo", f.viewing and not main.map_view.visible)
	await phys(50)
	check("e il robot sta fermo", not p.is_physics_processing())
	check("di partenza e' scelta la striscia accanto", f.pick == 1)
	await press("move_right")
	check("i comandi di movimento cambiano striscia", f.pick == 2)
	await press("move_left")
	var before := p.global_position
	await press("interact")
	await phys(100)
	check("interagisci piega", f.folded == 1 and f.folding < 0.0 and not f.viewing)
	check("il robot non si e' spostato", p.global_position.distance_to(before) < 0.05)
	check("e riprende il controllo", p.is_physics_processing() and not f.busy())
	check("ora si cammina dall'altra parte", await walk(2, 3.5, 0.0))
	check("la striscia sotto i piedi non si piega", not f.can_fold(2))
	check("ne' i bordi del foglio", not f.can_fold(0) and not f.can_fold(4))
	await fold(3)
	check("piegarne un'altra riapre la prima", f.folded == 3 and absf(f.width(1) - 6.0) < 0.01)
	check("si arriva alla pagina in fondo", await walk(4, 4.3, 0.5))
	await phys(5)
	check("e il gioco la propone", main._nearest != null and str(main._nearest.prompt).begins_with("Segui"))
	await press("interact")
	await phys(150)
	check("fuori, con la chiave", not f.active() and "fold1" in main.keys and p.global_position.distance_to(f.Data.SHEETS[0]["door"]) < 3.0, str(p.global_position))
	check("si vede la seconda porta", f._doors[1]["node"].visible and not f._doors[2]["node"].visible)

	print("=== SECONDO FOGLIO ===")
	f.build("fold2")
	await phys(20)
	var max_hp: int = p.max_hp
	check("il muro ferma", not await walk(2, 2.0, 0.0, 4.0))
	await walk(0, 3.4, 0.0)
	await fold(2)
	check("piegando la terza, la stella e' intera e disegna un forziere", f._halves[1]["done"] and f._chest != null)
	await phys(50)
	await walk(0, 4.0, 2.4)
	f._chest.interact()
	check("dentro c'e' un cuore, una volta sola", p.max_hp == max_hp + 1 and "fold_star" in main.flags)
	check("la porta e' ancora chiusa", "ring" not in f.opened_gates)
	await walk(0, 3.4, 0.0)
	await fold(1)
	check("piegando la seconda, il cerchio apre la porta", f._halves[0]["done"] and "ring" in f.opened_gates)
	await phys(60)
	check("si passa", await walk(2, 3.0, 0.0))
	await fold(3)
	check("e con la quarta piegata si arriva in fondo", await walk(2, 5.5, 0.0) and await walk(4, 4.0, 0.4))

	print("=== TERZO FOGLIO ===")
	f.build("fold3")
	await phys(20)
	for e in f._foes:
		e.set_physics_process(false)
	check("tre nemici sul foglio", f._foes.size() == 3 and main.enemies.size() == n_enemies + 3)
	await walk(0, 4.5, -2.5)
	check("mezzo ponte non basta", not await walk(1, 7.4, -3.8, 4.0))
	p.heal_full()
	await walk(0, 4.5, -2.5)
	await fold(1)
	check("la porta e' chiusa anche a foglio piegato", not await walk(2, 3.0, -2.5, 3.0))
	await walk(0, 4.5, -2.5)
	await fold(1)
	check("riaprendo, l'inchiostro e' anche di la'", f.strips[1]["printed"] and f.folded == -1)
	check("si arriva alla leva", await walk(1, 6.0, -2.5) and await walk(1, 7.3, -3.6))
	f._levers["tide"].interact()
	await phys(60)
	check("la leva apre la porta", "tide" in f.opened_gates)
	check("si passa di la'", await walk(1, 7.3, -2.5) and await walk(2, 2.0, -2.5))
	for e in f._foes:
		e.set_physics_process(true)
	await fold(3)
	check("chi sta sulla piega resta schiacciato", f._foes.all(func(e: Node) -> bool: return not e.alive), str(f._foes.map(func(e: Node) -> Array: return [e.kind, e.alive, e.hp, f.local(e.global_position).x - f.strips[3]["x"]])))
	check("e si arriva in fondo", await walk(4, 4.0, 0.4))
	f.clear()
	check("uscendo, i nemici del foglio spariscono", main.enemies.size() == n_enemies)

	print("=== LE FORBICI ===")
	for skill: int in range(3):
		f.build("fold4")
		await phys(10)
		p.heal_full()
		p.max_hp = 40
		p.hp = 40
		var sh: Node3D = f.shears
		if skill == 0:
			var at0: Vector3 = sh.global_position
			sh.struck(at0 + Vector3(1, 0, 0), Vector3(-1, 0, 0), 2.0)
			check("la spada non le graffia", sh.hp == sh.max_hp)
			var was: int = sh.strip
			await fold(was)
			check("se non tagliano, saltano via", sh.catches == 0 and sh.strip != was)
		var t := 0
		var side := 1 if skill != 1 else -1
		var caught := 0
		while is_instance_valid(sh) and sh.state != sh.State.DEAD and t < 60 * 180:
			t += 1
			caught = sh.catches
			await phys(1)
			bot.release_all()
			if f.busy() or not p.is_physics_processing():
				continue
			var hero: int = f.strip_at(p.global_position)
			if sh.state in [sh.State.AIM, sh.State.CUT]:
				if hero == sh.strip:
					var go := hero + side if f.has_land(hero + side) and hero + side <= 6 else hero - side
					bot.steer((f.world(go, 2.5, 0.0) - p.global_position).normalized())
				elif sh._t > 0.25 or sh.state == sh.State.CUT:
					f.fold(sh.strip)
			elif sh.state == sh.State.STUN:
				var to: Vector3 = sh.global_position - p.global_position
				to.y = 0.0
				if to.length() > 1.6:
					bot.steer(to.normalized())
				else:
					bot.steer(to.normalized() * 0.01)
					p.facing = to.normalized()
					bot._frame += 1
					bot.tap("attack")
			else:
				if hero in [0, 6]:
					bot.steer((f.world(3, 2.5, 0.0) - p.global_position).normalized())
		bot.release_all()
		check("le Forbici si battono (%d)" % skill, not is_instance_valid(sh) or sh.state == sh.State.DEAD, "%.0f s, %d colpi presi, %d prese" % [t / 60.0, 40 - p.hp, caught])
	await phys(400)
	check("Grinza diventa il ponte", f._bridge != null and not f.crane.visible)
	if f.folded >= 0:
		await fold(f.folded)
	await walk(6, 2.5, 0.0, 25.0)
	check("e ci si cammina sopra", await walk(7, 4.5, 0.0) and await walk(8, 4.4, 0.4))
	await phys(5)
	await press("interact")
	await phys(150)
	check("fuori con la quarta chiave, e Grinza ripiegata nel cortile", "fold4" in main.keys and f._back.visible)

	print("=== MORIRE IN UN FOGLIO ===")
	f.build("fold1")
	await phys(5)
	await walk(0, 4.0, 0.0)
	await fold(1)
	p.take_damage(999, p.global_position + Vector3(1, 0, 0))
	await phys(200)
	check("si ricomincia dal foglio, non dal santuario", f.active() and f.folded == -1 and not p.is_dead() and f.strip_at(p.global_position) == 0)
	f.clear()

	print("=== SANTUARI CHE SI TOCCANO ===")
	p.teleport_to(main._shrines["shrine"]["spawn"])
	main.use_shrine("shrine")
	check("con un solo santuario non c'e' niente da piegare", main._fold_targets().is_empty())
	main.flags.append("sh_hall")
	main.flags.append("sh_city_plaza")
	var ts: Array = main._fold_targets()
	check("si scelgono solo quelli in cui si e' riposato", ts.size() == 2 and ts[0]["id"] == "hall" and ts[1]["id"] == "city_plaza")
	await press("toggle_map")
	check("la mappa chiede quale", main.map_view.visible and main.map_view._folds.size() == 2)
	await press("move_down")
	await press("interact")
	await phys(140)
	check("e ci porta li'", main.checkpoint_id == "city_plaza" and p.global_position.distance_to(main._shrines["city_plaza"]["spawn"]) < 1.0 and not main.map_view.visible, main.checkpoint_id)
	p.teleport_to(Vector3(0, 0.05, 0))
	check("lontano da un santuario la mappa e' solo una mappa", main._fold_targets().is_empty())

	print("=== SALVATAGGIO ===")
	var d: Dictionary = JSON.parse_string(JSON.stringify(main.get_save_data()))
	main.free()
	main = load("res://scenes/main.tscn").instantiate()
	main.scenes_auto = false
	root.add_child(main)
	await phys(5)
	main.apply_save_data(d)
	check("chiavi e santuari restano", "fold4" in main.keys and "fold_star" in main.flags and "sh_hall" in main.flags)
	check("le porte pure", main.folds._doors[1]["node"].visible and main.folds._back.visible)
	main.folds.build("fold4")
	await phys(5)
	check("le Forbici non tornano e il ponte c'e' gia'", main.folds.shears == null and main.folds._bridge != null)
	f = main.folds
	p = main.player
	bot = Bot.new(self, main, 1)
	print("=== IL SEGRETO DI GRINZA ===")
	for i: int in [3, 2, 1, 4]:   # dalla prima aperta all'ultima: non e' cosi' che si ripiega
		await fold(i)
	check("nell'ordine sbagliato non succede niente", "fold_name" not in main.flags)
	for i: int in [4, 1, 2, 3]:
		await fold(i)
	check("rifacendo le pieghe dall'ultima alla prima, Grinza ricorda", "fold_name" in main.flags)
	check("e gli obiettivi lo sanno", load("res://scripts/profile.gd").earned(main.trophy_state()).has("crane"))
	main.folds.clear()
	print("FALLITI: %d" % fails)
	quit(1 if fails > 0 else 0)
