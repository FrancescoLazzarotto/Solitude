extends SceneTree
## I nemici nuovi (scudiero, fuochista, rammendatore) e i guardiani dei quartieri: regole, mosse, e duelli col bot.

const Bot := preload("res://tests/bot.gd")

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
		Engine.time_scale = 1.0


func ready_player(pos: Vector3, hearts := 7) -> void:
	p.max_hp = hearts
	p.max_stamina = 160.0
	p.max_flasks = 4
	p.heal_full()
	p.state = p.State.MOVE
	p._invuln_time = 0.0
	p.teleport_to(pos)


func of(kind: String) -> CharacterBody3D:
	for e in main.enemies:
		if e.kind == kind:
			return e
	return null


## Porta il nemico nel cortile (spazio aperto) e lo azzera.
func arena(e: CharacterBody3D, pos := Vector3(2.5, 0.05, 0.0)) -> void:
	for x in main.enemies:
		x.set_physics_process(false)
		x.reset()
	e.global_position = pos
	e._visual.rotation.y = atan2(1.0, 0.0)   # guarda verso -x, dove sta il robot
	e.reset_physics_interpolation()
	await phys(2)


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(3)
	p = main.player

	print("=== SCUDIERO ===")
	var sh := of("shield")
	await arena(sh)
	sh.state = sh.State.CHASE
	sh.take_damage(1, Vector3(0, 0, 0))
	check("da davanti lo scudo ferma il fendente", sh.hp == sh.max_hp)
	sh.take_damage(1, Vector3(5, 0, 0))
	check("da dietro no", sh.hp == sh.max_hp - 1)
	await arena(sh)
	sh.state = sh.State.RECOVER
	sh.take_damage(1, Vector3(0, 0, 0))
	check("e nemmeno mentre recupera", sh.hp == sh.max_hp - 1)
	await arena(sh)
	sh.state = sh.State.CHASE
	sh.take_damage(3, Vector3(0, 0, 0), true)
	check("il colpo caricato lo sfonda e lo stordisce", sh.hp == sh.max_hp - 3 and sh.state == sh.State.STAGGER)

	print("=== FUOCHISTA ===")
	var bo := of("bomber")
	await arena(bo, Vector3(5.0, 0.05, 0.0))
	ready_player(Vector3(-1.0, 0.05, 0.0))
	bo.set_physics_process(true)
	var saw_disc := false
	var hp0: int = p.hp
	for i in range(240):
		await physics_frame
		for b in get_nodes_in_group("bombs"):
			saw_disc = saw_disc or b.landing != Vector3.INF
		if p.hp < hp0:
			break
	check("lancia bombe e mostra dove cadono; fermo si viene colpiti", saw_disc and p.hp == hp0 - 1, "hp %d" % p.hp)

	print("=== RAMMENDATORE ===")
	var me := of("mender")
	var gu: CharacterBody3D = main.enemies[0]
	await arena(me, Vector3(3.0, 0.05, 2.0))
	gu.global_position = Vector3(4.5, 0.05, 2.0)
	gu.hp = 1
	ready_player(Vector3(-4.5, 0.05, 2.0))
	me.set_physics_process(true)
	await phys(240)
	check("ripara il compagno ferito", gu.hp >= 3, "hp %d" % gu.hp)
	p.teleport_to(me.global_position + Vector3(-2.0, 0, 0))
	var d0: float = me.global_position.distance_to(p.global_position)
	await phys(40)
	check("e scappa se ti avvicini", me.global_position.distance_to(p.global_position) > d0 + 0.5)

	print("=== ONDA D'URTO ===")
	var dam := of("dam")
	await arena(dam)
	ready_player(Vector3(-1.5, 0.05, 0.0))
	dam._wave()
	await phys(50)
	check("l'onda colpisce chi resta fermo, una volta sola", p.hp == p.max_hp - 1, str(p.hp))
	ready_player(Vector3(-1.5, 0.05, 0.0))
	dam._wave()
	var rolled := false
	for i in range(60):
		await physics_frame
		var w: Array = get_nodes_in_group("shockwaves")
		if not rolled and not w.is_empty() and 4.0 - w[0].radius() < 0.95:
			p.facing = Vector3(1, 0, 0)
			p._start_roll()
			rolled = true
	check("rotolando la si attraversa", rolled and p.hp == p.max_hp, str(p.hp))

	print("=== FORZIERI SIGILLATI ===")
	main.chest_its["city_seal_water"].interact()
	check("col guardiano in piedi il forziere resta chiuso", not main.keys.has("s_water") and not main.chests_opened.has("city_seal_water"))
	dam.hp = 1
	dam.take_damage(1, Vector3(9, 0, 0), true)
	check("sconfitto, concede la sua chiave", main.keys.has("mb_water"))
	main.chest_its["city_seal_water"].interact()
	check("e il sigillo si prende", main.keys.has("s_water"))

	print("=== EFFETTI RIUSATI ===")
	var fx := root.get_node("Fx")
	var pieces := -1
	for round_i in range(3):
		for i in range(3):
			fx.flash(Vector3(0, 1, 0), 1.0)
			bo._lob(Vector3(6, 0, 0))
			dam._wave()
			bo._shoot(Vector3(0, 0, 1), 5.0)
		await phys(200)
		if round_i == 0:
			pieces = fx.get_child_count()
	check("lampi, bombe, onde e proiettili si riusano: nessun pezzo nuovo dopo il primo giro", fx.get_child_count() == pieces, "%d -> %d" % [pieces, fx.get_child_count()])

	print("=== DUELLI (bot medio, 7 cuori, 4 fiaschette) ===")
	for kind: String in ["shield", "bomber", "beacon", "ringer", "zero"]:
		var e := of(kind)
		var wins := 0
		var log := []
		var tries := 3
		for t in range(tries):
			await arena(e, Vector3(3.5, 0.05, 1.0))
			ready_player(Vector3(-3.0, 0.05, 1.0))
			e.set_physics_process(true)
			var bot := Bot.new(self, main, 100 + t)
			var r: Dictionary = await bot.fight([e], 100.0)
			log.append("%s/%d %.0fs" % ["V" if r["won"] else ("M" if r["died"] else "-%d" % r["left"]), r["lost"], r["secs"]])
			wins += 1 if r["won"] else 0
			if r["died"]:
				await bot.recover()
		print("   [dati] %s: %s" % [kind, "  ".join(log)])
		check("%s: battibile da un giocatore medio" % kind, wins >= 1, "%d/%d" % [wins, tries])
	# La Diga ha gia' concesso la chiave: per il duello la si rimette in piedi a mano.
	main.keys.erase("mb_water")
	var log := []
	var wins := 0
	for t in range(3):
		await arena(dam, Vector3(3.5, 0.05, 1.0))
		ready_player(Vector3(-3.0, 0.05, 1.0))
		dam.set_physics_process(true)
		var bot := Bot.new(self, main, 200 + t)
		var r: Dictionary = await bot.fight([dam], 100.0)
		log.append("%s/%d %.0fs" % ["V" if r["won"] else ("M" if r["died"] else "-%d" % r["left"]), r["lost"], r["secs"]])
		wins += 1 if r["won"] else 0
		main.keys.erase("mb_water")
		if r["died"]:
			await bot.recover()
	print("   [dati] dam: %s" % "  ".join(log))
	check("dam: battibile da un giocatore medio", wins >= 1, "%d/3" % wins)

	print("=== I GUARDIANI DELLE ISOLE (sul loro terreno, 9 cuori, 5 fiaschette) ===")
	for e in main.enemies:
		e.set_physics_process(false)
		e.reset()
	for kind: String in ["stag", "vane", "queen", "captain", "blank"]:
		var e := of(kind)
		var home: Vector3 = e.global_position
		var ilog := []
		var iwins := 0
		for t in range(3):
			e.reset()
			e.global_position = home
			ready_player(home + (Vector3(4.0, 0.05, 2.0) if kind == "stag" else Vector3(0, 0.05, -4.5)), 9)
			p.max_flasks = 5
			p.heal_full()
			main._snap_camera()
			e.set_physics_process(true)
			var bot := Bot.new(self, main, 300 + t)
			var r: Dictionary = await bot.fight([e], 100.0)
			ilog.append("%s/%d %.0fs" % ["V" if r["won"] else ("M" if r["died"] else "-%d" % r["left"]), r["lost"], r["secs"]])
			iwins += 1 if r["won"] else 0
			if r["died"]:
				await bot.recover()
			e.set_physics_process(false)
			for k: String in main.keys.duplicate():
				if k.begins_with("mb_") or k == "blank":
					main.keys.erase(k)
		print("   [dati] %s: %s" % [kind, "  ".join(ilog)])
		check("%s: battibile da un giocatore medio" % kind, iwins >= 1, "%d/3" % iwins)

	print("=== IL GUARDIANO ASPETTA IL SUO TURNO ===")
	var chief: CharacterBody3D = main.boss
	var page := of("guardian")
	await arena(chief, Vector3(3.5, 0.05, 0.0))
	page.global_position = Vector3(-2.0, 0.05, -2.0)
	page.state = page.State.CHASE
	ready_player(Vector3(-4.5, 0.05, 0.0))
	chief.set_physics_process(true)
	await phys(20)
	check("finche' il robot combatte con un altro, il Custode guarda", chief.state == chief.State.IDLE)
	page.vanish()
	await phys(20)
	check("caduto l'altro, si fa avanti", chief.state != chief.State.IDLE)
	chief.set_physics_process(false)
	chief.hp = 5
	chief.mend(1)
	check("i guardiani non si ricuciono", chief.hp == 5)
	main.reset_enemies()

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
