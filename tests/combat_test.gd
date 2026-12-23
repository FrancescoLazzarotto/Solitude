extends SceneTree
## Colpo caricato, parata (scatti e proiettili), bombe e rampino, con le meccaniche vere e i nemici attivi.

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
		Engine.time_scale = 1.0   # il fermo-immagine dei colpi dipende dal tempo reale


## Robot e nemico faccia a faccia nel cortile, tutto azzerato.
func arena(e: CharacterBody3D, dist: float) -> void:
	for x in main.enemies:
		x.set_physics_process(false)
		x.reset()   # ognuno al suo posto: nessuno resta in mezzo dalla prova precedente
	for s in get_nodes_in_group("projectiles"):
		s.queue_free()
	e.reset()
	e.global_position = Vector3(-2.0 + dist, 0.05, 0.0)
	p.teleport_to(Vector3(-2.0, 0.05, 0.0))
	p.heal_full()
	p.state = p.State.MOVE
	p._invuln_time = 0.0
	p._buffer_time = 0.0
	p.facing = Vector3(1, 0, 0)
	await phys(3)


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(3)
	p = main.player
	var guardian: CharacterBody3D = main.enemies[0]
	var sentinel: CharacterBody3D = main.enemies[3]
	var brute: CharacterBody3D = main.enemies[4]
	var skitter: CharacterBody3D = main.enemies[19]

	print("=== COLPO CARICATO ===")
	await arena(brute, 2.0)
	Input.action_press("attack")
	await phys(12)
	check("premendo parte subito il fendente normale (nessun ritardo)", p.state == p.State.ATTACK and not p.heavy and brute.hp == 5, "stato %d hp %d" % [p.state, brute.hp])
	await phys(20)
	check("tenendo premuto ci si carica", p.state == p.State.CHARGE and not p.charge_ready)
	await phys(35)
	check("dopo mezzo secondo la carica e' pronta", p.charge_ready)
	brute.state = brute.State.WINDUP
	brute._t = 0.0
	var st0: float = p.stamina
	Input.action_release("attack")
	await phys(12)
	check("al rilascio: 3 danni", brute.hp == 2, str(brute.hp))
	check("e rompe la corazza mentre il bruto si carica (stordito)", brute.state == brute.State.STAGGER and brute._stun > 0.5)
	check("costa piu' stamina di un fendente", st0 - p.stamina >= p.HEAVY_COST - 3.0, "%.0f" % (st0 - p.stamina))
	await phys(40)
	check("poi si torna liberi", p.state == p.State.MOVE and not p.heavy)
	await arena(brute, 6.0)
	Input.action_press("attack")
	await phys(35)
	Input.action_release("attack")
	await phys(3)
	check("rilasciare troppo presto annulla senza colpire", p.state == p.State.MOVE and brute.hp == brute.max_hp)
	await arena(brute, 6.0)
	Input.action_press("attack")
	await phys(2)
	Input.action_release("attack")
	await phys(40)
	check("un tocco breve resta un fendente semplice", p.state == p.State.MOVE and not p.charge_ready)

	print("=== PARATA ===")
	await arena(guardian, 1.2)
	guardian.set_physics_process(true)
	guardian._lock_dir = Vector3(-1, 0, 0)
	guardian._enter(guardian.State.ATTACK)
	p._start_parry()
	await phys(6)
	check("parare in tempo: nessun danno, nemico stordito", p.hp == p.max_hp and guardian.state == guardian.State.STAGGER and guardian._stun >= 1.0, "hp %d stato %d" % [p.hp, guardian.state])
	check("e si e' subito liberi di rispondere", p.state == p.State.MOVE)
	guardian.set_physics_process(false)
	guardian.take_damage(1, p.global_position)
	check("il primo colpo dopo la parata fa 1 danno in piu'", guardian.hp == 1, str(guardian.hp))
	await arena(guardian, 1.2)
	p._start_parry()
	await phys(16)   # finestra passata, ma ancora in posa
	check("(la posa dura piu' della finestra)", p.state == p.State.PARRY)
	guardian.set_physics_process(true)
	guardian._lock_dir = Vector3(-1, 0, 0)
	guardian._enter(guardian.State.ATTACK)
	await phys(5)
	check("parare troppo presto non protegge", p.hp == p.max_hp - 1, str(p.hp))
	await arena(main.boss, 2.0)
	main.boss.state = main.boss.State.ATTACK
	main.boss.parried()
	check("anche il Custode si ferma, ma per meno tempo", main.boss.state == main.boss.State.STAGGER and main.boss._stun <= 1.0)

	print("=== PARATA DI UN PROIETTILE ===")
	await arena(sentinel, 5.0)
	sentinel._lock_aim = Vector3(-1, 0, 0)
	sentinel._fire()
	var shot: Node3D = get_nodes_in_group("projectiles")[0]
	for i in range(80):
		await physics_frame
		if is_instance_valid(shot) and shot.global_position.distance_to(p.global_position + Vector3(0, 0.8, 0)) < 1.0 and p.state == p.State.MOVE and not shot.reflected:
			p._start_parry()
		if sentinel.hp < sentinel.max_hp or not sentinel.alive:
			break
	check("il proiettile torna indietro e colpisce la sentinella", p.hp == p.max_hp and not sentinel.alive, "hp robot %d, sentinella %d" % [p.hp, sentinel.hp])

	print("=== BOMBE ===")
	main.grant_key("bombs", true)
	check("le bombe sono uno strumento in mano, e l'HUD lo mostra", p.current_tool() == "bombs" and main.hud._tool.visible and main.hud._tool_text.text == "×3")
	await arena(brute, 2.2)
	Input.action_press("tool")
	await phys(3)
	Input.action_release("tool")
	check("il tasto dello strumento lancia una bomba", get_nodes_in_group("bombs").size() == 1 and p.bombs == 2)
	p.teleport_to(Vector3(-6.0, 0.05, 0.0))
	await phys(80)
	check("lo scoppio fa 3 danni e stordisce anche il bruto", brute.hp == 3 and brute.state == brute.State.STAGGER, str(brute.hp))
	check("da lontano il robot non si fa niente", p.hp == p.max_hp)
	p.bombs = 1
	main.throw_bomb()
	main._explode(p.global_position + Vector3(0.5, 0.2, 0))
	check("troppo vicino si perde un cuore", p.hp == p.max_hp - 1)
	main.throw_bomb()
	check("senza bombe non succede nulla", p.bombs == 0)
	main._shrines["shrine"]["it"].interact()
	check("il santuario le ricarica", p.bombs == p.max_bombs)
	await phys(80)
	main._explode(Vector3(9.0, 0.3, -5.0))
	check("uno scoppio lontano non abbatte muri", main.walls_broken.is_empty())
	main._explode(Vector3(8.5, 0.3, 9.0))
	check("vicino al muro crepato lo abbatte", main.walls_broken == ["cache"], str(main.walls_broken))

	print("=== RAMPINO ===")
	main.grant_key("hook", true)
	check("l'ultimo strumento trovato va in mano", p.current_tool() == "hook")
	p.next_tool()
	check("si cambia strumento", p.current_tool() == "bombs")
	p.next_tool()
	await arena(skitter, 5.0)
	skitter.set_physics_process(true)
	main.fire_hook()
	check("(aggancia: stordito e tirato)", skitter.state == skitter.State.STAGGER and skitter.velocity.x < -5.0)
	await phys(30)
	var d: float = skitter.global_position.distance_to(p.global_position)
	check("lo scattante arriva davanti al robot", d < 2.4 and d > 0.7, "%.2f m" % d)
	await arena(brute, 4.0)
	main.fire_hook()
	check("il bruto e' troppo pesante", brute.state != brute.State.STAGGER)
	p.teleport_to(Vector3(9.0, 0.05, -18.8))
	p.facing = Vector3(1, 0, 0)
	main.fire_hook()
	check("dal corridoio gli anelli delle gallerie non si agganciano attraverso il muro", p.state != p.State.GRAPPLE)
	p.teleport_to(Vector3(15.6, 0.05, -18.8))
	p.facing = Vector3(-1, 0, 0)
	main.fire_hook()
	check("voltando le spalle all'anello non si aggancia", p.state != p.State.GRAPPLE)
	p.facing = Vector3(1, 0, 0)
	main.fire_hook()
	check("davanti all'anello si vola", p.state == p.State.GRAPPLE and p.is_invulnerable())
	await phys(50)
	check("e si atterra di la', senza cadere", p.global_position.distance_to(Vector3(22, 0, -18.8)) < 0.4 and p.state == p.State.MOVE and p.hp == p.max_hp, str(p.global_position))

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
