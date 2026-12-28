extends SceneTree
## Combattimento nuovo (catena, affondo, risposta, schivata perfetta), timbri, barili, agguati, ritagli e tesori.

var fails := 0
var main: Node
var p: CharacterBody3D
var perks: Node3D
const HERE := Vector3(-2.0, 0.05, 0.0)


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func phys(n: int) -> void:
	for i in range(n):
		await physics_frame
		Engine.time_scale = 1.0


func arena(e: CharacterBody3D, dist: float) -> void:
	for x in main.enemies:
		x.set_physics_process(false)
		x.reset()
	for b in perks.barrels:
		b.reset()
	e.reset()
	e.folded = false
	e._visual.scale = Vector3.ONE
	e.global_position = HERE + Vector3(dist, 0, 0)
	p.teleport_to(HERE)
	p.heal_full()
	p.state = p.State.MOVE
	p.stamina = p.max_stamina
	p._invuln_time = 0.0
	p._buffer_time = 0.0
	p._combo_t = 0.0
	p._riposte_t = 0.0
	p._focus_t = 0.0
	p.facing = Vector3(1, 0, 0)
	await phys(3)


func press(action: StringName) -> void:
	p._buffer_action = action
	p._buffer_time = 0.15


func wear(list: Array) -> void:
	perks.kept.assign(list)
	perks.wear(list)


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(3)
	p = main.player
	perks = main.perks
	var guardian: CharacterBody3D = main.enemies[0]
	var brute: CharacterBody3D = main.enemies[4]
	var other: CharacterBody3D = main.enemies[1]

	print("=== CATENA ===")
	await arena(brute, 1.6)
	var hits: Array = []
	for i in range(3):
		var before: int = brute.hp
		press(&"attack")
		await phys(20 if i < 2 else 34)
		hits.append(before - brute.hp)
	check("tre colpi: 1, 1 e 2 danni", hits == [1, 1, 2], str(hits))
	await arena(brute, 1.6)
	press(&"attack")
	await phys(70)
	press(&"attack")
	await phys(3)
	check("chi si ferma ricomincia dal primo colpo", p.combo == 0 and p.move == &"")
	await phys(30)

	print("=== AFFONDO ===")
	await arena(brute, 5.2)
	press(&"roll")
	await phys(12)
	press(&"attack")
	await phys(12)
	check("attaccando mentre si rotola esce un affondo", p.move == &"thrust")
	await phys(12)
	check("che arriva lontano", brute.hp == brute.max_hp - 1, "%d, distanza %.1f" % [brute.hp, p.global_position.distance_to(brute.global_position)])

	print("=== RISPOSTA ===")
	await arena(guardian, 3.6)
	guardian.global_position.x = HERE.x + 1.2
	p._start_parry()
	check("si para", p.try_parry(guardian.global_position))
	guardian.parried()
	guardian.global_position.x = HERE.x + 4.0
	check("la spada chiama il contrattacco", p._riposte_t > 0.0)
	press(&"attack")
	await phys(30)
	check("il robot salta addosso a chi ha parato, e lo abbatte", not guardian.alive, "hp %d, dist %.1f" % [guardian.hp, p.global_position.distance_to(guardian.global_position)])
	await arena(guardian, 4.0)
	p._riposte_t = 1.0
	press(&"attack")
	await phys(3)
	check("senza nessuno scoperto e' un fendente normale", p.move == &"")
	await phys(30)

	print("=== SCHIVATA PERFETTA ===")
	await arena(guardian, 1.5)
	p.stamina = 40.0
	press(&"roll")
	await phys(4)
	var hurt: bool = p.take_damage(1, guardian.global_position)
	check("rotolare mentre il colpo arriva: nessun danno, fiato reso", not hurt and p.perfects == 1 and p.stamina > 40.0, "%.0f" % p.stamina)
	p.take_damage(1, guardian.global_position)
	check("vale una volta per rotolo", p.perfects == 1)
	check("il colpo seguente e' potenziato", p._focus_t > 0.0)
	await phys(30)
	guardian.global_position = p.global_position + p.facing * 1.4
	press(&"attack")
	await phys(14)
	check("(2 danni invece di 1)", guardian.hp == guardian.max_hp - 2 and p._focus_t == 0.0, str(guardian.hp))
	await arena(guardian, 1.5)
	press(&"roll")
	await phys(15)
	p.take_damage(1, guardian.global_position)
	check("tardi nel rotolo non e' perfetta (ma protegge)", p.perfects == 1 and p.hp == p.max_hp)
	await phys(30)

	print("=== TIMBRI ===")
	check("all'inizio: nessuno, due posti", perks.owned().is_empty() and perks.slots() == 2)
	main.open_chest("heart")
	check("il forziere del cuore da' l'Eco e va subito addosso", perks.worn == ["echo"] and p.stamps == ["echo"], str(perks.worn))
	await arena(guardian, 5.0)
	p.combo = 1
	p._combo_t = 0.5
	press(&"attack")
	await phys(35)
	check("Eco: la chiusura colpisce da lontano", guardian.hp == guardian.max_hp - 1, str(guardian.hp))
	wear(["glass"])
	await arena(guardian, 1.5)
	press(&"attack")
	await phys(14)
	check("Vetro: un danno in piu'", guardian.hp == guardian.max_hp - 2)
	p._invuln_time = 0.0
	p.state = p.State.MOVE
	p.take_damage(1, guardian.global_position)
	check("e uno in piu' anche a me", p.hp == p.max_hp - 2)
	wear(["stubborn"])
	await arena(guardian, 6.0)
	p.hp = 1
	p.take_damage(2, guardian.global_position)
	check("Testardo: si resta in piedi con un cuore", p.hp == 1 and not p.is_dead())
	check("una volta sola", p.stubborn_used)
	await phys(70)
	wear(["trail"])
	await arena(guardian, 0.9)
	press(&"roll")
	await phys(20)
	check("Inchiostro fresco: chi sta sulla scia si ferisce", guardian.hp < guardian.max_hp, str(guardian.hp))
	wear(["wave"])
	await arena(other, 2.4)
	p._start_parry()
	p.try_parry(HERE + Vector3(-1, 0, 0))
	check("Onda: la parata stordisce chi e' intorno", other.state == other.State.STAGGER and other._stun > 1.0)
	wear(["fuse"])
	await arena(guardian, 1.2)
	press(&"roll")
	await phys(3)
	p.take_damage(1, guardian.global_position)
	await phys(30)
	check("Miccia corta: lo scoppio ferisce loro e non me", guardian.hp <= guardian.max_hp - 2 and p.hp == p.max_hp, str(guardian.hp))
	wear(["thirst"])
	p.hp = 2
	for i in range(3):
		perks.on_defeated(guardian)
	check("Linfa: tre nemici senza farsi colpire, un cuore", p.hp == 3, str(p.hp))
	p.stamps = ["patience"] as Array[String]
	check("Pazienza: carica in meta' tempo", p.charge_time() < p.CHARGE_TIME * 0.5)
	wear(["echo", "glass", "wave"])
	check("non piu' timbri dei posti", perks.worn.size() == 2)
	for s: Array in preload("res://scripts/stamps.gd").ALL:
		var src := str(s[3]).split(":")
		check("il timbro %s si trova davvero" % s[1], main.chest_its.has(src[1]) if src[0] == "chest" else not preload("res://scripts/extras.gd").treasure(src[1]).is_empty())
	var d: Dictionary = main.get_save_data()
	d = JSON.parse_string(JSON.stringify(d))
	perks.wear([])
	perks.load_from(d)
	check("il salvataggio li ricorda", perks.worn == ["echo", "glass"], str(perks.worn))
	perks.load_from({"stamps": [3, null, "boh", "glass"], "stamps_kept": "x"})
	check("un file rovinato non rompe niente", perks.worn.is_empty())
	perks.load_from({})
	check("una partita vecchia ritrova i timbri gia' guadagnati", perks.worn == ["echo"], str(perks.worn))
	wear([])

	print("=== BARILI ===")
	await arena(guardian, 5.0)
	var b: Node3D = perks.barrels[0]
	b.global_position = HERE + Vector3(1.6, 0, 0)
	press(&"attack")
	await phys(12)
	check("un fendente lo fa partire", b._t >= 0.0 or not b.live)
	await phys(50)
	check("scoppia addosso al primo nemico", not guardian.alive and not b.live and p.hp == p.max_hp, "hp %d" % guardian.hp)
	perks.rest()
	check("al santuario torna al suo posto", b.live and b.global_position == b.home)
	await arena(guardian, 7.0)
	b.global_position = HERE + Vector3(0.6, 0, 0)
	Input.action_press("move_right", 0.7)
	Input.action_press("move_down", 0.7)
	await phys(25)
	Input.action_release("move_right")
	Input.action_release("move_down")
	check("camminandoci contro si sposta e non blocca", b.live and b.global_position.distance_to(HERE + Vector3(0.6, 0, 0)) > 0.3 and p.global_position.distance_to(HERE) > 1.0)

	print("=== AGGUATI ===")
	var groups := {}
	for e in main.enemies:
		if e.ambush != "":
			groups[e.ambush] = int(groups.get(e.ambush, 0)) + 1
	var n := 0
	for g: String in groups:
		n += groups[g]
	check("ogni agguato previsto ha trovato il suo nemico", n == preload("res://scripts/extras.gd").AMBUSHES.size(), str(groups))
	var trap: Array = main.enemies.filter(func(e: Node) -> bool: return e.ambush == "osservatorio")
	for x in main.enemies:
		x.reset()
	check("aspettano piegati a terra", trap.all(func(e: Node) -> bool: return e.folded and e._visual.scale.y < 0.1))
	trap[0].take_damage(1, trap[0].global_position + Vector3(1, 0, 0))
	check("colpito nel sonno prende un danno in piu' e si alza", not trap[0].folded and trap[0].hp == trap[0].max_hp - 2)
	await phys(40)
	check("e sveglia i compagni", trap.all(func(e: Node) -> bool: return not e.folded))
	for x in main.enemies:
		x.set_physics_process(false)
	await arena(brute, 2.4)
	other.global_position = HERE + Vector3(1.6, 0, 0.6)
	brute.set_physics_process(true)
	brute._lock_dir = Vector3(-1, 0, 0)
	p.teleport_to(HERE + Vector3(0, 0, 6))
	brute._enter(brute.State.ATTACK)
	await phys(12)
	check("il bruto travolge i suoi", other.hp < other.max_hp, str(other.hp))
	brute.set_physics_process(false)

	print("=== RITAGLI E TESORI ===")
	var map: Node = main.map_view
	map.compute_heights()
	for t: Dictionary in preload("res://scripts/extras.gd").TREASURES:
		for k: String in ["scrap", "at"]:
			var h: float = map.height_at(t[k])
			check("%s: %s su terreno piano" % [t["id"], k], not is_nan(h) and absf(h - (t[k] as Vector3).y) < 0.2, str(h))
	for at: Vector3 in preload("res://scripts/extras.gd").BARRELS:
		var h: float = map.height_at(at)
		check("barile a terra in %s" % at, not is_nan(h) and absf(h - at.y) < 0.2, str(h))
	var dig: Node3D = perks._scraps["court"]["dig"]
	check("senza ritaglio non si scava", not dig.enabled)
	perks.take_scrap("court")
	await process_frame
	await process_frame
	check("raccogliendolo si apre la mappa sul ritaglio", map.visible and map._scrap == 0, map._title.text)
	map.close()
	check("e adesso si puo' scavare", dig.enabled)
	perks.dig_up("court")
	check("il tesoro del cortile da' la Miccia corta", "fuse" in perks.owned() and not dig.enabled)
	var hp0: int = p.max_hp
	perks.take_scrap("folio")
	await process_frame
	await process_frame
	map.close()
	perks.dig_up("folio")
	perks.dig_up("folio")
	check("un tesoro si scava una volta sola", p.max_hp == hp0 + 1)
	print("FALLITI: ", fails)
	quit(fails)
