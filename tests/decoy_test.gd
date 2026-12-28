extends SceneTree
## La Sagoma, le lastre e i tre nemici che le stanno attorno (Scriba, Medusa, forziere falso).

var fails := 0
var main: Node
var p: CharacterBody3D


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func ticks(n: int) -> void:
	for i in range(n):
		await physics_frame


func put(pos: Vector3) -> void:
	p.teleport_to(pos)
	p.max_hp = 8
	p.hp = p.max_hp
	p.stamina = p.max_stamina
	p.state = p.State.MOVE
	p._invuln_time = 0.0


func tap(action: String) -> void:
	Input.action_press(action)
	await ticks(2)
	Input.action_release(action)
	await ticks(2)


func paper() -> Node3D:
	var all := get_nodes_in_group("decoys")
	return null if all.is_empty() else all.back()


func duo_of(id: String) -> Node3D:
	for st: Dictionary in main._strokes:
		if str(st["data"]["id"]) == id:
			return st["node"]
	return null


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.scenes_auto = false
	root.add_child(main)
	await ticks(4)
	p = main.player
	for e in main.enemies:
		e.set_physics_process(false)

	print("=== LO STRUMENTO ===")
	const HERE := Vector3(-6.0, 0.05, 33.5)   # l'ingresso della citta'
	put(HERE)
	await ticks(5)
	main.open_chest("city_paper")
	check("il forziere di carta la mette in mano", main.keys.has("decoy") and p.current_tool() == "decoy" and main.hud._tool.visible)
	check("l'HUD la chiama per nome", main.hud._tool_text.text == "Sagoma", main.hud._tool_text.text)
	await tap("tool")
	var d := paper()
	check("il tasto dello strumento la lascia dove si sta", d != null and d.global_position.distance_to(p.global_position) < 0.3)
	check("poi il foglio deve asciugare", main.decoys == 0 and not main.place_decoy() and main.hud._tool_icon.modulate.a < 0.5)
	var from := p.global_position
	Input.action_press("move_right")
	await ticks(25)
	Input.action_release("move_right")
	check("non intralcia chi l'ha lasciata", p.global_position.distance_to(from) > 1.2)

	print("=== CHI CI CASCA ===")
	d.tear()
	await ticks(2)
	main.decoys = 1
	var g: CharacterBody3D = main._spawn_enemy(HERE + Vector3(0, 0, -4.0), "guardian")
	put(HERE)
	await ticks(3)
	main.place_decoy()
	d = paper()
	put(HERE + Vector3(-4.0, 0, 0.5))
	await ticks(20)
	check("il guardiano guarda la Sagoma", g.fooled() and g.target == d)
	var hp0: int = p.hp
	for i in range(240):
		await physics_frame
		if d.dead:
			break
	check("la colpisce e la strappa: un colpo basta", d.dead and d.hp == 0 and p.hp == hp0)
	check("e torna a cercare il robot", g.target == p)
	check("si vede sparire", not d.is_in_group("decoys"))
	g.vanish()
	main.decoys = 1
	put(HERE)
	await ticks(2)
	main.place_decoy()
	d = paper()
	var victim: CharacterBody3D = main._spawn_enemy(HERE + Vector3(0, 0, -5.0), "guardian")
	victim.set_physics_process(false)
	victim.lure(d, 9.0)
	victim.take_damage(9, p.global_position)
	check("batterlo mentre la insegue conta", main.fooled == 1 and not victim.alive)
	var chief: CharacterBody3D = main._spawn_enemy(HERE + Vector3(0, 0, -3.0), "dam")
	chief.set_physics_process(false)
	chief.lure(d, 9.0)
	check("un guardiano di sigillo non ci casca", not chief.fooled() and chief.target == p)
	chief.vanish()
	var far: CharacterBody3D = main._spawn_enemy(HERE + Vector3(0, 0, -5.0), "skitter")
	far.set_physics_process(false)
	far.lure(d, 4.0)
	check("fuori portata nemmeno", not far.fooled())
	far.lure(d, 9.0)
	far.reset()
	check("dopo il santuario se la dimentica", far.target == p)
	far.vanish()
	await ticks(int(60 * (d.life() + 0.3)))
	check("dopo cinque secondi si strappa da sola", d.dead)
	await ticks(int(60 * 4.5))
	check("e la prossima e' pronta", main.decoys == 1)

	print("=== PROIETTILI E BERSAGLI SPARITI ===")
	put(HERE)
	await ticks(2)
	main.place_decoy()
	d = paper()
	var gun: CharacterBody3D = main._spawn_enemy(HERE + Vector3(-1.0, 0, -4.5), "sentinel")
	put(HERE + Vector3(-4.0, 0, 0.5))
	var shot := false
	for i in range(300):
		await physics_frame
		if get_nodes_in_group("projectiles").size() > 0 and not shot:
			shot = true
		if d.dead:
			break
	check("la sentinella spara alla carta", shot and d.dead)
	gun.vanish()
	await ticks(60 * 7)
	check("e il foglio poi se ne va davvero", not is_instance_valid(d) or d.is_queued_for_deletion())

	print("=== LE LASTRE ===")
	for id: String in ["duo_lights", "duo_salt"]:
		var u := duo_of(id)
		var a: Vector3 = u.global_position + u.spot(u.plates[0])
		var b: Vector3 = u.global_position + u.spot(u.plates[1])
		main.decoys = 1
		put(a + Vector3(0, 0.05, 0))
		await ticks(4)
		check(id + ": da soli se ne preme una", u.pressed[u.plates[0]] and not u.pressed[u.plates[1]] and not u.is_solved)
		main.place_decoy()
		put(b + Vector3(0, 0.05, 0))
		await ticks(4)
		check(id + ": con la Sagoma, tutte e due", u.is_solved and main.keys.has(id))
		paper().tear()
		await ticks(2)
		var walk := a.distance_to(b) / 4.5
		check(id + ": c'e' il tempo di camminare dall'una all'altra", walk < 4.0, "%.1f s" % walk)
	check("il forziere prima era chiuso, e adesso no", main._chest_data["city_duo"]["requires"] == "duo_lights")
	main.open_chest("city_duo")
	check("primo miglioramento: dura di piu'", main.decoy_level() == 1 and main.decoy_max() == 1)
	main.open_chest("isle_duo_salt")
	check("secondo: due insieme", main.decoy_level() == 2 and main.decoy_max() == 2 and main.decoys == 2)
	check("e l'HUD le conta", main.hud._tool_text.text == "Sagoma ×2", main.hud._tool_text.text)
	var tri := duo_of("duo_wreck")
	for i in range(3):
		put(tri.global_position + tri.spot(tri.plates[i]) + Vector3(0, 0.05, 0))
		await ticks(4)
		if i < 2:
			check("tre lastre: con %d non basta" % (i + 1), not tri.is_solved)
			main.place_decoy()
	check("tre lastre, due Sagome e il robot", tri.is_solved)
	main.open_chest("isle_duo_wreck")
	for n: Node in get_nodes_in_group("decoys"):
		n.tear()
	await ticks(3)
	main.decoys = 2
	put(HERE)
	await ticks(3)
	main.place_decoy()
	d = paper()
	check("regge tre colpi", d.hp == 3 and d.life() > 7.0)
	var near: CharacterBody3D = main._spawn_enemy(HERE + Vector3(0, 0, -1.6), "brute")
	near.set_physics_process(false)
	var h0: int = near.hp
	d.tear()
	check("terzo: l'inchiostro ferisce e stordisce", near.hp == h0 - 1 and near.state == near.State.STAGGER)
	near.vanish()

	print("=== LO SCRIBA ===")
	put(HERE + Vector3(-3.5, 0, 0))
	var sc: CharacterBody3D = main._spawn_enemy(HERE + Vector3(-3.5, 0, -4.8), "scribe")
	sc._attacks = 0
	var lines := 0
	for i in range(240):
		await physics_frame
		lines = maxi(lines, get_nodes_in_group("spikes").size())
	check("scrive una riga di punte", lines >= 3, str(lines))
	sc.stun(0.1)
	await ticks(20)
	sc._blink_cd = 0.0
	sc._enter(sc.State.CHASE)
	var at: Vector3 = sc.global_position
	put(at + Vector3(0, 0, 1.4))
	await ticks(3)
	check("se gli si arriva addosso si riscrive piu' in la'", sc.global_position.distance_to(at) > 2.5, "%.1f" % sc.global_position.distance_to(at))
	check("sul pavimento, e non dentro un muro", absf(sc.global_position.y - at.y) < 0.2)
	at = sc.global_position
	put(at + Vector3(0, 0, 1.4))
	await ticks(3)
	check("ma non due volte di fila", sc.global_position.distance_to(at) < 1.0)
	sc.vanish()

	print("=== LA MEDUSA ===")
	put(HERE + Vector3(-3.5, 0, 0))
	var j: CharacterBody3D = main._spawn_enemy(HERE + Vector3(-3.5, 0, -2.2), "jelly")
	j.set_physics_process(false)
	j._enter(j.State.ATTACK)
	hp0 = p.hp
	var jh: int = j.hp
	j.take_damage(1, p.global_position)
	check("accesa: il colpo non entra e scotta", j.hp == jh and p.hp == hp0 - 1)
	j.take_damage(1, p.global_position, true)
	check("il colpo caricato passa", j.hp == jh - 1)
	j._enter(j.State.RECOVER)
	j.take_damage(1, p.global_position)
	check("spenta e' indifesa", j.hp == jh - 2 or not j.alive)
	j.vanish()

	print("=== IL FORZIERE FALSO ===")
	var fake: CharacterBody3D = main.enemies.filter(func(e: Node) -> bool: return e.kind == "mimic")[0]
	check("ce ne sono tre", main.enemies.filter(func(e: Node) -> bool: return e.kind == "mimic").size() == 3)
	fake.set_physics_process(true)
	put(fake.global_position + Vector3(0, 0.05, -3.4))
	await ticks(90)
	check("da lontano sta fermo", fake.state == fake.State.IDLE)
	put(fake.global_position + Vector3(0, 0.05, -1.5))
	await ticks(12)
	check("a un passo si sveglia", fake.state != fake.State.IDLE)
	p.flasks = 0
	p.bombs = 0
	fake.take_damage(9, p.global_position, true)
	check("battuto lascia una fiaschetta e le bombe", main.mimics == 1 and p.flasks == 1 and p.bombs == p.max_bombs)

	print("=== SALVATAGGIO ===")
	var s: Dictionary = main.get_save_data()
	check("i conti si salvano", s["fooled"] == main.fooled and s["mimics"] == 1 and s["keys"].has("decoy"))
	main.queue_free()
	await ticks(3)
	var again: Node = load("res://scenes/main.tscn").instantiate()
	again.scenes_auto = false
	root.add_child(again)
	await ticks(3)
	again.apply_save_data(JSON.parse_string(JSON.stringify(s)))
	check("e si ritrova la Sagoma com'era", again.decoy_level() == 3 and again.player.tools.has("decoy") and again.mimics == 1)
	print("=== RISULTATO: %s ===" % ("TUTTO OK" if fails == 0 else "%d FALLITI" % fails))
	quit(0 if fails == 0 else 1)
