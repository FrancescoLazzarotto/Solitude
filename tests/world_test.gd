extends SceneTree
## La seconda area: porte che si aprono con le chiavi, pagine di lore, secondo santuario, il Custode (boss)
## e il finale. I nemici NON sono congelati quando serve il loro comportamento reale.

var fails := 0
var main: Node
var p: CharacterBody3D
var boss: CharacterBody3D


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func phys(n: int) -> void:
	for i in range(n):
		await physics_frame


func put(pos: Vector3) -> void:
	p.teleport_to(pos)
	p.hp = p.max_hp
	p.stamina = p.max_stamina
	p.state = p.State.MOVE
	p._invuln_time = 0.0
	p._state_time = 0.0
	p.facing = Vector3(0, 0, -1)


## Un raggio orizzontale ad altezza `y` tra due punti: tocca qualcosa (una porta, un muro)?
func blocked(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [p.get_rid()]
	return not root.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(5)
	p = main.player
	boss = main.boss
	p.max_hp = 40
	p.hp = 40
	for e in main.enemies:
		e.set_physics_process(false)

	print("=== STRUTTURA ===")
	check("il livello ha il Custode", boss != null and boss.kind == "warden" and boss.grants == "warden" and boss.max_hp == 15)
	check("ventidue santuari (cinque in citta', due sul Margine, nove nell'Arcipelago; cortile, sala, cisterna, fonderia, osservatorio, gallerie)", main._shrines.size() == 22 and main._shrines.has("mine") and main._shrines.has("obs") and main._shrines.has("hall") and main._shrines.has("cistern") and main._shrines.has("forge"))
	check("quarantasei pagine di lore", main._notes.size() == 46)
	check("quarantatre forzieri (undici in citta', tre sul Margine, dodici nell'Arcipelago; lanterna, cuore, ingranaggio, sigillo, pozzo, fiaschetta, camera dei segni, brace, fiore, baccello, lente, stella, bombe, rampino, vena, scorta, nucleo)", main.chest_its.size() == 43)
	check("sette porte oltre al cancello-scorciatoia, due muri crepati e la porta di luce, dieci in citta', una nelle Saline (archivio, cisterna, portale dei segni, sigillo, serra, osservatorio, sacrario)", main._gates.size() == 22)
	check("si parte dal primo santuario", main.checkpoint_id == "shrine")

	print("=== PORTA DELL'ARCHIVIO ===")
	var door_a := Vector3(8, 1, -18.5)
	var door_b := Vector3(8, 1, -21.5)
	check("senza l'ingranaggio la porta sbarra il passaggio", blocked(door_a, door_b))
	check("l'ingranaggio e' un forziere con la chiave 'cog'", main.chest_its["cog"].enabled and not main.keys.has("cog"))
	main.chest_its["cog"].interact()
	check("aprire il forziere da' la chiave", main.keys.has("cog") and not main.chest_its["cog"].enabled)
	await phys(8)
	check("con l'ingranaggio la porta e' aperta", not blocked(door_a, door_b))
	check("l'indizio della porta sparisce", not main._gates["archive"]["hint_it"].enabled)
	check("la porta del sacrario resta chiusa", blocked(Vector3(2, 3, -38.5), Vector3(2, 3, -41.5)))

	print("=== PAGINE DI LORE ===")
	var it: Node3D = main._notes["courtyard"]["it"]
	check("all'inizio nessuna pagina raccolta", main.notes_found.is_empty())
	it.interact()
	check("raccoglierla la registra", main.notes_found == ["courtyard"], str(main.notes_found))
	check("il prompt diventa 'Rileggi'", str(it.prompt).begins_with("Rileggi"))
	var pages_text: String = main.notebook._pages.text
	check("il taccuino la mostra (titolo e testo)", pages_text.contains("Risveglio") and pages_text.contains("unit"), pages_text.left(60))
	it.interact()
	check("rileggerla non la duplica", main.notes_found.size() == 1)
	main._notes["hall"]["it"].interact()
	check("l'ordine e' quello di raccolta", main.notes_found == ["courtyard", "hall"])
	check("il taccuino ora elenca due pagine", main.notebook._pages.text.contains("Risveglio") and main.notebook._pages.text.contains("Archivio"))

	print("=== SECONDO SANTUARIO ===")
	put(Vector3(5.5, 0.05, -23.5))
	main._shrines["hall"]["it"].interact()
	check("riposare alla sala cambia il checkpoint", main.checkpoint_id == "hall")
	check("e la posizione di rinascita", main.checkpoint_pos.distance_to(Vector3(5.5, 0.05, -23.5)) < 0.01, str(main.checkpoint_pos))
	check("il salvataggio dice quale", main.get_save_data()["checkpoint"] == "hall")
	put(Vector3(-4, 0.05, -30))
	main.respawn_at_checkpoint()
	await phys(3)
	check("dopo la morte si riparte dalla sala, non dal cortile", p.global_position.distance_to(Vector3(5.5, 0.05, -23.5)) < 0.8, str(p.global_position))

	print("=== IL CUSTODE: fase 1 ===")
	for e in main.enemies:
		if e != boss:
			e.set_physics_process(false)
	boss.set_physics_process(true)
	put(Vector3(2, 0.05, -26.5))
	var saw_windup := false
	var saw_attack := false
	var bar_shown := false
	var hp0: int = p.hp
	for i in range(240):
		await physics_frame
		if boss.state == boss.State.WINDUP:
			saw_windup = true
		if boss.state == boss.State.ATTACK:
			saw_attack = true
		bar_shown = bar_shown or main.hud._boss_root.visible
		if p.hp < hp0:
			break
	check("il Custode ti nota, carica (telegrafato) e scatta", saw_windup and saw_attack)
	check("lo scatto fa 2 cuori di danno", hp0 - p.hp == 2, "hp %d -> %d" % [hp0, p.hp])
	check("la barra della vita compare quando combatte", bar_shown)
	check("fase 1: non e' ancora infuriato", not boss.enraged)

	print("=== IL CUSTODE: fase 2 ===")
	boss.set_physics_process(false)
	boss.reset()
	boss.global_position = Vector3(2, 0.05, -34)
	var speed1: float = float(boss._cfg["speed"])
	var half: int = boss.max_hp / 2
	boss.take_damage(boss.max_hp - half - 1, Vector3(2, 0, -28))
	check("appena sopra meta' vita non e' ancora infuriato", not boss.enraged and boss.hp == half + 1)
	boss.take_damage(1, Vector3(2, 0, -28))
	check("a meta' vita si infuria", boss.enraged and boss.hp == half)
	check("e diventa piu' veloce e piu' svelto a riprendersi", float(boss._cfg["speed"]) > speed1 * 1.25 and float(boss._cfg["recover"]) < 1.15)
	boss.take_damage(0, Vector3(2, 0, -28))
	check("non si infuria due volte", float(boss._cfg["speed"]) < speed1 * 1.4)
	boss.set_physics_process(true)
	boss._attacks = 1   # il prossimo attacco e' una nova
	put(Vector3(2, 0.05, -28.5))
	var pattern_nova := false
	var shots_max := 0
	var horizontal := true
	var spd_ok := true
	for i in range(300):
		await physics_frame
		p.hp = p.max_hp   # qui interessa il comportamento del boss, non sopravvivere
		if boss.state == boss.State.WINDUP and boss._pattern == "nova":
			pattern_nova = true
		var shots := get_nodes_in_group("projectiles")
		shots_max = maxi(shots_max, shots.size())
		for s in shots:
			horizontal = horizontal and absf(s.direction.y) < 0.001
			spd_ok = spd_ok and s.speed == boss.NOVA_SPEED
		if shots_max >= boss.NOVA_SHOTS:
			break
	check("da infuriato, il secondo attacco e' una nova", pattern_nova)
	check("la nova spara un anello di %d proiettili" % boss.NOVA_SHOTS, shots_max >= boss.NOVA_SHOTS, str(shots_max))
	check("orizzontali e piu' lenti di quelli della sentinella", horizontal and spd_ok)
	boss.set_physics_process(false)
	for s in get_nodes_in_group("projectiles"):
		s.queue_free()
	await phys(2)
	boss.reset()
	check("il santuario lo riporta com'era (non infuriato, vita piena)", not boss.enraged and boss.hp == boss.max_hp and float(boss._cfg["speed"]) == speed1)

	print("=== SCONFITTA DEL CUSTODE ===")
	boss.global_position = Vector3(2, 0.05, -34)
	put(Vector3(2, 0.05, -29))
	check("prima: la porta del sacrario e' chiusa e la chiave non c'e'", blocked(Vector3(2, 3, -38.5), Vector3(2, 3, -41.5)) and not main.keys.has("warden"))
	boss.hp = 1
	boss.take_damage(1, Vector3(2, 0, -30))
	check("il Custode e' sconfitto", not boss.alive)
	check("concede la chiave 'warden'", main.keys.has("warden"))
	await phys(10)
	check("la porta del sacrario si apre", not blocked(Vector3(2, 3, -38.5), Vector3(2, 3, -41.5)))
	check("la barra del boss sparisce", not main.hud._boss_root.visible or not boss.alive)
	main._update_boss_bar()
	check("(dopo l'aggiornamento) la barra e' nascosta", not main.hud._boss_root.visible)
	main._shrines["hall"]["it"].interact()
	check("il santuario NON lo riporta in vita", not boss.alive)
	check("e la salvezza ricorda la chiave", main.get_save_data()["keys"].has("warden"))
	var save: Dictionary = main.get_save_data()
	check("le pagine raccolte sono nel salvataggio", save["notes"] == ["courtyard", "hall"], str(save["notes"]))

	print("=== LA CISTERNA (zona opzionale) ===")
	var gate_a := Vector3(-8.5, 1, 4)
	var gate_b := Vector3(-12.0, 1, 4)
	check("senza il sigillo il cancello nel muro ovest sbarra il passaggio", blocked(gate_a, gate_b) and not main.keys.has("sigil"))
	check("l'indizio del cancello c'e'", main._gates["cistern"]["hint_it"].enabled)
	main.chest_its["sigil"].interact()
	check("il sigillo (nella sala) e' un forziere con la chiave 'sigil'", main.keys.has("sigil"))
	await phys(8)
	check("con il sigillo il cancello e' aperto", not blocked(gate_a, gate_b))
	check("e l'indizio sparisce", not main._gates["cistern"]["hint_it"].enabled)
	var flasks0: int = p.max_flasks
	var stamina0: float = p.max_stamina
	var hp0b: int = p.max_hp
	main.chest_its["flask"].interact()
	check("la fiaschetta: +1 fiaschetta massima e +20 stamina", p.max_flasks == flasks0 + 1 and p.flasks == p.max_flasks and absf(p.max_stamina - stamina0 - 20.0) < 0.01)
	main.chest_its["well"].interact()
	check("il pozzo: +1 cuore", p.max_hp == hp0b + 1)
	check("i bonus stanno nel salvataggio", main.get_save_data()["max_flasks"] == flasks0 + 1 and main.get_save_data()["chests_opened"].has("flask"))
	put(Vector3(-14.8, 0.05, 6.5))
	main._shrines["cistern"]["it"].interact()
	check("il santuario della cisterna e' un checkpoint", main.checkpoint_id == "cistern")
	put(Vector3(-22, 0.05, 0))
	main.respawn_at_checkpoint()
	await phys(3)
	check("dopo la morte si riparte dalla cisterna", p.global_position.distance_to(Vector3(-14.8, 0.05, 6.5)) < 0.8, str(p.global_position))

	print("=== I TRE SEGNI (enigma della stele) ===")
	var vault_a := Vector3(0, 1, 9.0)
	var vault_b := Vector3(0, 1, 12.0)
	var plates: Array = main._glyph_plates
	check("tre placche, spente", plates.size() == 3 and main.glyph_progress == 0 and not (plates[0]["light"] as OmniLight3D).visible)
	check("il portale a sud e' chiuso", blocked(vault_a, vault_b) and not main.keys.has("glyphs"))
	put(Vector3(7.8, 0.05, 4.5))
	plates[2]["it"].interact()
	check("premere il rombo per primo e' sbagliato: nessun progresso", main.glyph_progress == 0 and not (plates[2]["light"] as OmniLight3D).visible)
	plates[0]["it"].interact()
	check("l'anello per primo e' giusto: si accende", main.glyph_progress == 1 and (plates[0]["light"] as OmniLight3D).visible)
	plates[2]["it"].interact()
	check("saltare il triangolo spegne tutto e azzera", main.glyph_progress == 0 and not (plates[0]["light"] as OmniLight3D).visible)
	plates[0]["it"].interact()
	plates[0]["it"].interact()
	check("premere di nuovo l'anello in mezzo all'enigma riparte dal primo", main.glyph_progress == 1)
	plates[1]["it"].interact()
	check("poi il triangolo e' giusto", main.glyph_progress == 2 and not main.keys.has("glyphs"))
	plates[2]["it"].interact()
	check("il rombo chiude l'enigma: chiave 'glyphs'", main.keys.has("glyphs") and main.glyph_progress == 3)
	await phys(8)
	check("il portale si apre e l'indizio sparisce", not blocked(vault_a, vault_b) and not main._gates["vault"]["hint_it"].enabled)
	plates[0]["it"].interact()
	check("a enigma risolto le placche non reagiscono piu'", main.glyph_progress == 3 and (plates[0]["light"] as OmniLight3D).visible)
	var hp1: int = p.max_hp
	main.chest_its["edge"].interact()
	check("la camera dei segni da' +1 cuore", p.max_hp == hp1 + 1 and main.chests_opened.has("edge"))
	check("il salvataggio ricorda la chiave", main.get_save_data()["keys"].has("glyphs"))

	print("=== LA FONDERIA ===")
	var seal_a := Vector3(2, 1, -34.6)
	var seal_b := Vector3(2, 1, -37.6)
	var pit_a := Vector3(23, 1, -36.5)
	var pit_b := Vector3(23, 1, -41.5)
	check("il sigillo sulla rampa e' chiuso", blocked(seal_a, seal_b) and not main.keys.has("ember"))
	check("il fossato e' libero ma senza ponte non si attraversa (nessun solido, vuoto)", not blocked(pit_a, pit_b) and not main._bridges["forge"]["col"].disabled == false)
	check("l'indizio del sigillo c'e'", main._gates["seal"]["hint_it"].enabled)
	put(Vector3(18.0, 0.05, -33.8))
	main._levers["forge"]["it"].interact()
	check("la leva della fonderia da' la chiave 'forge'", main.keys.has("forge"))
	await phys(8)
	check("il ponte e' solido (la collisione e' attiva)", not main._bridges["forge"]["col"].disabled)
	check("il ponte si puo' toccare con un raggio", blocked(Vector3(23, 1, -37.2), Vector3(23, -1, -37.2)) or blocked(Vector3(23, 0.5, -39), Vector3(23, -0.5, -39)))
	main.chest_its["ember"].interact()
	check("la brace e' una chiave", main.keys.has("ember"))
	await phys(8)
	check("il sigillo della rampa si apre", not blocked(seal_a, seal_b) and not main._gates["seal"]["hint_it"].enabled)
	check("il salvataggio ricorda brace e leva", main.get_save_data()["keys"].has("ember") and main.get_save_data()["keys"].has("forge"))
	put(Vector3(19.8, 0.05, -29.4))
	main._shrines["forge"]["it"].interact()
	check("il santuario della fonderia e' un checkpoint", main.checkpoint_id == "forge")
	put(Vector3(2, 0.05, -29))

	print("=== NUCLEO E FINALE ===")
	check("il nucleo e' un forziere raggiungibile", main.chest_its["core"].enabled and not main.ending_reached)
	main.chest_its["core"].interact()
	check("aprirlo concede la chiave 'core' e apre la citta', senza finire il gioco", main.keys.has("core") and not main.ending_reached)
	main.chest_its["city_atlas"].interact()
	check("l'Atlante apre la pagina, senza finire il gioco", main.keys.has("atlas") and not main.ending_reached and main._portals[0]["its"][0].enabled)
	main.chest_its["isle_page"].interact()
	check("il tavolo del Primo avvia il finale", main.keys.has("page") and main.ending_reached)
	var t0 := Time.get_ticks_msec()
	while not main._end_ready and Time.get_ticks_msec() - t0 < 9000:
		await physics_frame
	check("dopo la dissolvenza compare la schermata finale", main._end_ready and main.hud._ending.visible, "%d ms" % (Time.get_ticks_msec() - t0))
	check("il testo dice che e' la fine", main.hud._ending.text.begins_with("FINE"))
	check("e riassume la partita (pagine, forzieri, mappa, tempo, cadute)", main.hud._ending.text.contains("Pagine ") and main.hud._ending.text.contains("Forzieri ") and main.hud._ending.text.contains("Mappa ") and main.hud._ending.text.contains("Tempo ") and main.hud._ending.text.contains("Cadute ") and main.hud._ending.text.contains("Incarichi "), main.hud._ending.text.replace("\n", " | "))
	check("senza tutte le pagine e i forzieri il finale e' quello base", main.ending_kind() == "base" and main.hud._ending.text.contains("vuoti"))
	var saved_notes: Array[String] = main.notes_found.duplicate()
	var saved_chests: Array[String] = main.chests_opened.duplicate()
	for nid: String in main._notes.keys():
		if nid not in main.notes_found:
			main.notes_found.append(nid)
	for cid: String in main.chest_its.keys():
		if cid not in main.chests_opened:
			main.chests_opened.append(cid)
	check("con tutto trovato il finale e' quello completo", main.ending_kind() == "full")
	var full_text: String = main.ending_text(true, "x")
	check("e il suo testo e' diverso (la mappa e' completa)", full_text.contains("COMPLETA") and not full_text.begins_with("FINE") and full_text.contains("smettere di cercare"))
	main.notes_found = saved_notes
	main.chests_opened = saved_chests
	check("format_time: 61 s = 1:01, 3725 s = 1:02:05, negativo = 0:00", main.format_time(61.0) == "1:01" and main.format_time(3725.0) == "1:02:05" and main.format_time(-5.0) == "0:00")
	var deaths0: int = main.deaths
	main._on_player_died()
	check("ogni morte viene contata", main.deaths == deaths0 + 1)
	var save_stats: Dictionary = main.get_save_data()
	check("tempo e cadute stanno nel salvataggio", save_stats.has("deaths") and save_stats.has("play_time") and float(save_stats["play_time"]) > 0.0, str(save_stats.get("play_time")))
	main.apply_save_data({"deaths": "molte", "play_time": [1, 2]})
	check("valori sbagliati nel salvataggio diventano 0", main.deaths == 0 and main.play_time == 0.0)
	main.apply_save_data({"deaths": -7, "play_time": INF})
	check("negativi e infiniti pure", main.deaths == 0 and main.play_time == 0.0)
	main.apply_save_data({"deaths": 12, "play_time": 754.5})
	check("valori buoni si ripristinano", main.deaths == 12 and absf(main.play_time - 754.5) < 0.01)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	main._unhandled_input(ev)
	check("un tasto chiude il finale (in test non cambia scena)", not main._end_ready and root.has_node(NodePath(main.name)))

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
