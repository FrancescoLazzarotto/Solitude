extends SceneTree
## Terzo atto: la pagina bianca, gli enigmi a griglia giocati, il vento, i nemici nuovi, l'ultima scelta e i salvataggi vecchi.

var fails := 0
var main: Node


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func ticks(n: int) -> void:
	for i in range(n):
		await physics_frame


func puzzle(id: String) -> Dictionary:
	for st: Dictionary in main._strokes:
		if str(st["data"]["id"]) == id:
			return st
	return {}


func enemy_of(kind: String) -> CharacterBody3D:
	for e in main.enemies:
		if e.kind == kind:
			return e
	return null


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await ticks(3)
	var p: CharacterBody3D = main.player
	for e in main.enemies:
		e.set_physics_process(false)

	print("=== LA PAGINA ===")
	var port: Dictionary = main._portals[0]
	check("senza l'Atlante la pagina non si vede", not port["roots"][0].visible and not port["its"][0].enabled)
	main.chest_its["city_atlas"].interact()
	check("l'Atlante non finisce il gioco: apre la pagina", not main.ending_reached and port["roots"][0].visible and port["its"][0].enabled)
	port["its"][0].interact()
	var t0 := Time.get_ticks_msec()
	while main._travelling and Time.get_ticks_msec() - t0 < 6000:
		await process_frame
	check("la pagina porta al molo", p.global_position.distance_to(Vector3(0, 0, 151.6)) < 1.0, str(p.global_position))
	check("e il checkpoint e' il Porto", main.checkpoint_id == "isle_port")
	await ticks(5)
	await process_frame
	check("qui sotto c'e' il mare", main._abyss.material_override == main._sea_mat and absf(main._abyss.global_position.y - main.SEA_Y) < 0.01)
	port["its"][1].interact()
	t0 = Time.get_ticks_msec()
	while main._travelling and Time.get_ticks_msec() - t0 < 6000:
		await process_frame
	check("e si torna nella Torre", p.global_position.z < 40.0 and main.checkpoint_id == "city_plaza", str(p.global_position))
	await process_frame
	check("dove sotto c'e' di nuovo l'abisso", main._abyss.material_override == main._abyss_mat)

	print("=== MASSI ===")
	for id: String in ["wd1", "wd2", "px"]:
		var st := puzzle(id)
		var g: Node3D = st["node"]
		check(id + ": all'inizio non e' risolto", not g.is_solved and not main.keys.has(st["grants"]))
		var first: Array = st["data"]["solution"][0]
		var b0 := Vector2i(int(first[0]), int(first[1]))
		var i0: int = g.blocks.find(b0)
		# la prima mossa come la farebbe un giocatore: dal lato giusto, col tasto
		p.teleport_to(g.global_position + g.spot(b0 - Vector2i(int(first[2]), int(first[3]))) + Vector3(0, 0.05, 0))
		await ticks(3)
		g.its[i0].interact()
		check(id + ": il masso si sposta dalla parte opposta al robot", g.blocks[i0] == b0 + Vector2i(int(first[2]), int(first[3])), str(g.blocks[i0]))
		check(id + ": e mentre scivola non se ne spinge un altro", not g.push(i0, Vector2i(1, 0)))
		await ticks(26)
		check(id + ": il corpo segue la casella", g._bodies[i0].position.distance_to(g.spot(g.blocks[i0])) < 0.02)
		g.reset()
		check(id + ": la stele rimette tutto a posto", g.blocks == g._start)
		for mv: Array in st["data"]["solution"]:
			var at := Vector2i(int(mv[0]), int(mv[1]))
			check(id + ": mossa della soluzione", g.push(g.blocks.find(at), Vector2i(int(mv[2]), int(mv[3])), true)) if not g.is_solved else null
		check(id + ": la soluzione dei dati risolve e da' la chiave", g.is_solved and main.keys.has(st["grants"]))
		check(id + ": poi i massi stanno fermi", not g.its[0].enabled and not g.push(0, Vector2i(1, 0), true))
	check("il forziere del Porto si apre solo adesso", main._chest_data["isle_port"]["requires"] == "px")

	print("=== LANTERNE ===")
	for id: String in ["vt1", "vt2"]:
		var st := puzzle(id)
		var g: Node3D = st["node"]
		var c: Array = st["data"]["solution"][0]
		var before: Dictionary = g.lit.duplicate()
		var cell := Vector2i(int(c[0]), int(c[1]))
		g.touch(cell)
		var changed := 0
		for q: Vector2i in g.lit:
			changed += 1 if g.lit[q] != before[q] else 0
		check(id + ": una lanterna cambia se stessa e le vicine", changed >= 2 and changed <= 5 and g.lit[cell] != before[cell], str(changed))
		g.touch(cell)
		check(id + ": toccarla due volte non fa niente", g.lit == before)
		for q: Array in st["data"]["solution"]:
			g.touch(Vector2i(int(q[0]), int(q[1])))
		check(id + ": la soluzione le accende tutte", g.is_solved and main.keys.has(st["grants"]))
	check("il ponte verso il crinale c'e'", not main._bridges["isle_vt1"]["col"].disabled or main.keys.has("vt1"))

	print("=== SALE ===")
	main.grant_key("sl_a")
	await ticks(3)
	for id: String in ["sl1", "sl2"]:
		var st := puzzle(id)
		var g: Node3D = st["node"]
		var bad := Vector2i(-1, -1)
		for y in range(g.size.y):
			for x in range(g.size.x):
				if bad.x == -1 and Vector2i(x, y) not in g.route:
					bad = Vector2i(x, y)
		p.teleport_to(g.entry())
		await ticks(10)
		var shown := false
		for i in range(200):
			await physics_frame
			shown = shown or (g._tiles[g.route.back()]["mat"] as StandardMaterial3D).emission_energy_multiplier > 0.3
		check(id + ": fermi sul bordo, il sentiero brilla fino in fondo", shown)
		p.teleport_to(g.global_position + g.spot(bad) + Vector3(0, 0.05, 0))
		var hp0: int = p.hp
		var fell := false
		for i in range(150):
			await physics_frame
			if p.hp < hp0:
				fell = true
				break
		check(id + ": la crosta falsa cede e si perde un cuore", fell)
		await ticks(2)
		check(id + ": e si riparte dal bordo", p.global_position.distance_to(g.entry()) < 1.0, str(p.global_position))
		p.hp = p.max_hp
		await ticks(260)
		check(id + ": poi la crosta si riforma", not (g._tiles[bad]["col"] as CollisionShape3D).disabled)
		# il sentiero giusto, a piedi
		for c: Vector2i in g.route:
			var goal: Vector3 = g.global_position + g.spot(c)
			for i in range(90):
				var d := goal - p.global_position
				d.y = 0
				if d.length() < 0.25:
					break
				p.velocity = Vector3(d.normalized().x * 5.0, p.velocity.y, d.normalized().z * 5.0)
				p.move_and_slide()
				await physics_frame
		await ticks(3)
		check(id + ": il sentiero giusto porta dall'altra parte", g.is_solved and main.keys.has(st["grants"]), str(p.global_position))

	print("=== VENTO ===")
	var w: Dictionary = main._winds[0]
	var spine := Vector3(16.1, 0.05, 155.8)
	p.teleport_to(spine)
	while main.wind_phase(w) != 0:
		await physics_frame
	p.teleport_to(spine)
	await ticks(10)
	check("nella calma si sta fermi", p.global_position.distance_to(spine) < 0.1 and p.wind == Vector3.ZERO)
	var warned := false
	while main.wind_phase(w) != 2:
		warned = warned or main.wind_phase(w) == 1
		await physics_frame
	await ticks(8)
	check("prima di soffiare avvisa", warned)
	check("poi spinge di lato", p.global_position.x > spine.x + 0.15 and p.wind.x > 3.0, "%.2f" % (p.global_position.x - spine.x))
	var pos0 := p.global_position
	p.state = p.State.ROLL
	p._state_time = 0.0
	p._roll_dir = Vector3(-1, 0, 0)
	await ticks(5)
	check("rotolando non si sente", p.global_position.x < pos0.x)
	p.state = p.State.MOVE
	p.teleport_to(Vector3(0, 0.05, 170))
	await ticks(2)
	check("fuori dal crinale niente vento", p.wind == Vector3.ZERO)

	print("=== NEMICI NUOVI ===")
	var kinds := {}
	for e in main.enemies:
		kinds[e.kind] = true
	for k: String in ["thorn", "gull", "crab", "drowned", "stag", "vane", "queen", "captain", "blank"]:
		check("%s: c'e', con un modello" % k, kinds.has(k) and enemy_of(k)._model.get_child_count() >= 2)
	var dr := enemy_of("drowned")
	var dh: int = dr.hp
	dr.take_damage(dh, dr.global_position + Vector3(1, 0, 0))
	check("l'Annegato si rialza una volta", dr.alive and dr.hp >= 1 and dr.hp < dh)
	dr.take_damage(9, dr.global_position + Vector3(1, 0, 0))
	check("ma non due", not dr.alive)
	dr.reset()
	dr.take_damage(9, dr.global_position + Vector3(1, 0, 0), true)
	check("e un colpo caricato lo convince subito", not dr.alive)
	dr.reset()
	var cr := enemy_of("crab")
	cr.folded = false   # (in agguato: qui interessa il guscio)
	var ch: int = cr.hp
	var front: Vector3 = cr.global_position - cr._visual.global_basis.z
	cr.take_damage(1, front)
	check("il granchio davanti e' corazza", cr.hp == ch)
	cr.take_damage(1, cr.global_position + cr._visual.global_basis.z)
	check("dietro no", cr.hp == ch - 1)
	# Nessuno cammina nel vuoto da solo.
	var th := enemy_of("thorn")
	th.reset()
	p.teleport_to(Vector3(-11.0, 0.05, 174.5))   # sulla passerella tra il Porto e il Bosco
	th.global_position = Vector3(-14.0, 0.05, 178.0)
	th.set_physics_process(true)
	var drowned_self := false
	for i in range(420):
		p.hp = p.max_hp
		p.global_position = Vector3(-11.0, 0.05, 174.5)
		await physics_frame
		drowned_self = drowned_self or (not th.alive and th.state != th.State.DEAD) or (th.global_position.y < -1.0 and th.state == th.State.CHASE)
	check("un nemico che insegue non cammina in mare", not drowned_self, str(th.global_position))
	th.set_physics_process(false)
	# Le mosse nuove, una per una, sul Bianco.
	var bl := enemy_of("blank")
	p.teleport_to(Vector3(0, 0.05, 204.0))
	for pat: String in ["roots", "crown", "gust", "erase"]:
		bl._pattern = pat
		bl._release_pattern()
		bl._tick_queue(0.01)
		match pat:
			"roots", "crown":
				check("mossa %s: spuntoni" % pat, get_nodes_in_group("spikes").size() >= 1, str(get_nodes_in_group("spikes").size()))
			"gust":
				await physics_frame
				check("mossa gust: il robot e' spinto via", p.wind.length() > 3.0)
			"erase":
				check("mossa erase: spariscono lastre vicine", main._erasable.filter(func(e: Dictionary) -> bool: return e["t"] > 0.0 and e["center"].z > 190.0).size() >= 2)
		bl._queue.clear()
	var hp1: int = p.hp
	main._gust = {}
	main.restore_floor()
	for s: Node in get_nodes_in_group("spikes"):
		s.queue_free()
	p.teleport_to(Vector3(0, 0.05, 204.0))
	p._invuln_time = 0.0
	bl._spike(p.global_position, 0.3)
	await ticks(24)
	check("uno spuntone colpisce chi resta fermo", p.hp == hp1 - 1, "%d -> %d" % [hp1, p.hp])
	p.hp = p.max_hp

	print("=== I QUATTRO NOMI ===")
	for k: String in ["n_wood", "n_wind", "n_salt"]:
		main.grant_key(k)
	check("tre nomi non bastano", not main.keys.has("names"))
	main.grant_key("n_wreck")
	check("quattro aprono la via a sud", main.keys.has("names"))

	print("=== L'ULTIMA SCELTA ===")
	main.scenes_auto = true
	main.chest_its["isle_page"].interact()
	check("aprire il tavolo non basta: c'e' da scegliere", not main.ending_reached and "last_choice" in main._scene_queue)
	main._scene_queue.clear()
	main.scenes_auto = false
	main.play_scene("last_choice")
	for i in range(30):
		if main.dialogue.choosing():
			break
		main.dialogue.advance()
	check("due risposte (tre con la penna)", main.dialogue._choices.size() == 2)
	main.dialogue.choose(1)
	check("la scelta porta al finale", main.ending_reached and "end_leave" in main.flags)
	check("i tre testi sono diversi", main.ending_text(true, "", "finish") != main.ending_text(true, "", "leave") and "piazza" in main.ending_text(true, "", "share"))

	print("=== SALVATAGGI ===")
	var save: Dictionary = JSON.parse_string(JSON.stringify(main.get_save_data()))
	main.queue_free()
	await process_frame
	paused = false
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await ticks(2)
	main.apply_save_data(save)
	check("al ricarico enigmi, nomi e pagina restano", puzzle("wd1")["node"].is_solved and puzzle("sl2")["node"].is_solved and puzzle("vt2")["node"].is_solved and main.keys.has("names") and main._portals[0]["its"][1].enabled)
	check("e il finale e' quello gia' visto", main.ending_reached)
	main.queue_free()
	await process_frame
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await ticks(2)
	main.scenes_auto = true
	main.apply_save_data({"checkpoint": "city_plaza", "keys": ["core", "tower", "double", "atlas"], "chests_opened": ["city_atlas"], "flags": ["end_finish", "scene_tower"], "max_hp": 6})
	check("una partita finita prima del terzo atto continua da qui", not main.ending_reached and "end_finish" not in main.flags and main._portals[0]["its"][0].enabled and "page_opens" in main._scene_queue)
	print("=== CHI VOLA RESTA NELL'ARENA ===")
	for kind: String in ["blank", "eraser"]:
		var b: CharacterBody3D = main.boss_of(kind)
		check("%s: l'arena e' nota" % kind, b.arena.has_area() and b.arena.has_point(Vector2(b.spawn_position.x, b.spawn_position.z)), str(b.arena))
		b.reset()
		b.set_physics_process(true)
		main.player.teleport_to(b.spawn_position + Vector3(0, 0, -5))
		b.global_position = b.spawn_position + Vector3(14, 0, 0)
		await physics_frame
		await physics_frame
		await physics_frame
		check("%s: non resta sospeso sul vuoto" % kind, b.arena.grow(0.3).has_point(Vector2(b.global_position.x, b.global_position.z)), str(b.global_position))
		b.set_physics_process(false)

	print("=== TERRAZZE ===")
	p = main.player   # i salvataggi hanno ricreato la partita
	main.scenes_auto = false
	main._scene_queue.clear()
	main.dialogue.close()
	var cam: Camera3D = main.camera
	var right := Vector3(cam.global_basis.x.x, 0, cam.global_basis.x.z).normalized()
	var down := Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z).normalized()
	for e in main.enemies:
		e.set_physics_process(false)
		e.global_position.y -= 60.0
	for wd: Dictionary in main._level["wedges"]:
		if not str(wd["id"]).begins_with("city_vramp"):
			continue
		var a := Vector3(wd["start"][0], 0, wd["start"][2])
		var b := Vector3(wd["end"][0], wd["end"][1], wd["end"][2])
		var way := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		p.teleport_to(a - way * 0.45 + Vector3(0, 0.05, 0))
		await ticks(3)
		var goal := b + way * 0.7
		var best := 99.0
		for i in range(240):
			var to := goal - p.global_position
			to.y = 0.0
			best = minf(best, p.global_position.distance_to(goal))
			if best < 0.35:
				break
			to = to.normalized()
			for act: Array in [["move_right", right], ["move_left", -right], ["move_down", down], ["move_up", -down]]:
				var f := to.dot(act[1])
				if f > 0.05:
					Input.action_press(act[0], f)
				else:
					Input.action_release(act[0])
			await physics_frame
		for act: String in ["move_right", "move_left", "move_down", "move_up"]:
			Input.action_release(act)
		check("%s: il robot sale a piedi fino in cima (%.1f m)" % [wd["id"], b.y], best < 0.4, "manca %.2f, e' a %s" % [best, p.global_position])

	print("=== FALLITI: %d ===" % fails)
	quit(fails)
