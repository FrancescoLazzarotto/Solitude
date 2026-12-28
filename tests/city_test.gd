extends SceneTree
## La Citta' Copiata: porta, Chiuse, raggio in tre stanze, campane, arene, torre, altro Cartografo e scelta finale.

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


func open_gate(id: String) -> bool:
	return main._gates[id]["col"].disabled


func _initialize() -> void:
	var Beam: GDScript = load("res://scripts/beam_puzzle.gd")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(3)
	p = main.player
	for e in main.enemies:
		e.set_physics_process(false)

	print("=== LA PORTA ===")
	check("la porta della citta' e' chiusa all'inizio", not open_gate("city"))
	main.chest_its["core"].interact()
	await phys(8)
	check("il nucleo la apre, e non e' piu' la fine", open_gate("city") and not main.ending_reached)
	check("Bussola si e' spostata in piazza", (main._npcs["bussola"]["node"] as Node3D).position.z > 38.0)

	print("=== LE CHIUSE ===")
	var float_col: CollisionShape3D = main._bridges["city_float_w1"]["col"]
	var pool: Node3D = main._waters[1]["mesh"]
	check("vasca vuota e zattere giu'", float_col.disabled and pool.position.y < -2.0)
	main._levers["city_w1"]["it"].interact()
	check("la leva a nord non riempie la sua stanza ma quella accanto", main.keys.has("w1") and main._waters[1]["key"] == "w1" and float((main.chest_its["city_seal_water"] as Node3D).global_position.z) < 38.0)
	await phys(200)
	check("l'acqua sale e le zattere reggono", not float_col.disabled and pool.position.y > -0.5, "%.2f" % pool.position.y)
	check("le altre due vasche restano vuote", main._bridges["city_float_w2"]["col"].disabled and main._bridges["city_float_w3"]["col"].disabled)

	print("=== I LANTERNAI: un raggio in tre stanze ===")
	var data: Dictionary = main._props["beams"][0]
	var near: Array = []   # solo i muri della zona, per giocare tutte le combinazioni in fretta
	for s: Dictionary in main._level["solids"]:
		if float(s["max"][0]) >= 14.0 and float(s["max"][2]) >= 26.0 and float(s["max"][1]) >= 0.95 and bool(s.get("collide", true)):
			near.append(s)
	var boxes: Array = Beam.solid_boxes(near)
	var sol: Array[int] = []
	var start: Array[int] = []
	for m: Dictionary in data["mirrors"]:
		sol.append(int(m["solution"]))
		start.append(int(m["start"]))
	var full: Dictionary = Beam.trace(data, Beam.solid_boxes(main._level["solids"]), sol)
	check("con la soluzione la luce arriva", full["hit"])
	var rooms := {}
	for pt: Vector2 in full["points"]:
		rooms[int((pt.y - 26.0) / 12.0)] = true
	check("e passa davvero da tre stanze", rooms.size() == 3, str(rooms.keys()))
	check("all'inizio no", not Beam.trace(data, boxes, start)["hit"])
	var hits := 0
	for n in range(16384):
		var st: Array[int] = []
		var k := n
		for i in range(7):
			st.append(k % 4)
			k = k / 4
		if Beam.trace(data, boxes, st)["hit"]:
			hits += 1
	check("una sola soluzione su 16384", hits == 1, str(hits))
	var its: Array = main._beams[1]["its"]
	for i in range(7):
		var guard := 0
		while main._beams[1]["node"].states[i] != sol[i] and guard < 4:
			its[i].interact()
			guard += 1
	await phys(8)
	check("girando gli specchi si apre la porta dei Lanternai", main.keys.has("light") and open_gate("city_light"))
	check("l'enigma delle Gallerie non c'entra", not main.keys.has("beam"))

	print("=== LE CAMPANE ===")
	var bells: Array = main._bells[0]["bells"]
	bells[1]["it"].interact()
	check("cominciare dal fornaio e' sbagliato", main._bells[0]["progress"] == 0)
	for i in [0, 1, 3]:
		bells[i]["it"].interact()
	check("saltare lo scriba azzera la giornata", main._bells[0]["progress"] == 0)
	for i in range(4):
		bells[i]["it"].interact()
	await phys(8)
	check("guardiano, fornaia, scriba, fontana: la porta si apre", main.keys.has("bells") and open_gate("city_bells"))
	# L'ordine deve potersi dedurre dalle tre pagine: tra le 24 permutazioni una sola rispetta tutti gli indizi.
	var fits := []
	for a in range(4):
		for b in range(4):
			for c in range(4):
				for d in range(4):
					var o := [a, b, c, d]   # o[i] = quale campana suona per i-esima (0 guardiano, 1 fornaia, 2 scriba, 3 fontana)
					if a == b or a == c or a == d or b == c or b == d or c == d:
						continue
					if o[0] != 1 and o.find(2) == o.find(1) + 1 and o[3] == 3 and o.find(0) < o.find(1):
						fits.append(o)
	check("gli indizi delle pagine lasciano un solo ordine possibile", fits == [[0, 1, 2, 3]], str(fits))

	print("=== I CALCHI ===")
	var group: Array = main.enemies.filter(func(e: Node) -> bool: return e.group == "arena1")
	check("la prima arena ha quattro guardie", group.size() == 4)
	for i in range(3):
		group[i]._die()
	check("con una guardia in piedi la grata resta chiusa", not main.keys.has("arena1"))
	main.reset_enemies()
	check("riposare le riporta tutte", group[0].alive)
	for e in group:
		e._die()
	await phys(8)
	check("sconfitte tutte, si apre", main.keys.has("arena1") and open_gate("city_arena1"))
	main.reset_enemies()
	check("e non tornano piu'", not group[0].alive)
	p.teleport_to(Vector3(7.0, 0.05, 60.5))
	p.facing = Vector3(0, 0, 1)
	main.grant_key("hook", true)
	main._gates["city_arena1"]["col"].disabled = false
	await phys(2)
	main.fire_hook()
	check("il rampino non passa attraverso la grata", p.state != p.State.GRAPPLE)
	main._gates["city_arena1"]["col"].disabled = true

	print("=== LA TORRE ===")
	for s in ["s_water", "s_light", "s_bells"]:
		main.grant_key(s, true)
	check("tre sigilli non bastano", not main.keys.has("tower") and not open_gate("city_tower"))
	check("il quadrante ne accende tre", main._dial_gems["s_water"].emission_energy_multiplier > 1.0 and main._dial_gems["s_works"].emission_energy_multiplier < 1.0)
	main.grant_key("s_works", true)
	check("il quarto apre la torre", main.keys.has("tower") and open_gate("city_tower"))

	print("=== L'ALTRO CARTOGRAFO ===")
	var other: CharacterBody3D = main.boss_of("double")
	check("e' il secondo boss, con 19 PV", other.kind == "double" and other.max_hp == 19)
	p.max_hp = 40
	p.heal_full()
	p.teleport_to(Vector3(7.0, 0.05, 35.0))
	other.set_physics_process(true)
	var patterns := {}
	var bar := false
	for i in range(900):
		await physics_frame
		Engine.time_scale = 1.0
		p.hp = p.max_hp
		if other.state == other.State.WINDUP:
			patterns[other._pattern] = true
		bar = bar or (main.hud._boss_root.visible and main.hud._boss_label.text == "L'altro Cartografo")
		if patterns.size() >= 2 and bar:
			break
	check("alterna fendenti rapidi e caricati, con la sua barra della vita", patterns.has("quick") and patterns.has("heavy") and bar, str(patterns.keys()))
	other.reset()
	other.set_physics_process(true)
	other.global_position = Vector3(7.0, 0.05, 33.4)
	p.teleport_to(Vector3(7.0, 0.05, 35.2))
	p.facing = Vector3(0, 0, -1)
	p.state = p.State.MOVE
	other.state = other.State.CHASE
	other._dodge_cd = 0.0
	p.stamina = 100.0
	p._start_attack()
	await phys(10)
	check("schiva un fendente semplice", other.hp == other.max_hp and other._dodge_cd > 0.0, "hp %d" % other.hp)
	other.set_physics_process(false)
	other.global_position = Vector3(7.0, 0.05, 33.4)
	other._dodge_t = 0.0
	other._dodge_cd = 0.0
	other._enter(other.State.CHASE)
	other.set_physics_process(true)
	p.teleport_to(Vector3(7.0, 0.05, 35.2))
	p.facing = Vector3(0, 0, -1)
	p._start_heavy()
	await phys(10)
	check("ma il colpo caricato lo prende", other.hp == other.max_hp - 3, "hp %d" % other.hp)
	other.take_damage(other.hp - other.max_hp / 2, p.global_position, true)
	check("a meta' vita si infuria", other.enraged)
	other.set_physics_process(false)
	other.hp = 1
	other._dodge_t = 0.0
	other.take_damage(1, p.global_position)
	await phys(8)
	check("sconfitto, apre la stanza dell'Atlante", main.keys.has("double") and open_gate("city_throne"))

	print("=== LE SCENE E LA SCELTA ===")
	check("nei test le scene non partono da sole", main._scene_queue.is_empty() and not main.dialogue.is_open())
	main.scenes_auto = true
	for id in ["intro", "core", "arrive", "seal_1", "seal_2", "seal_3", "seal_4", "tower", "double_end", "page_opens", "arrival", "name_1", "name_2", "name_3", "name_4", "beyond", "blank_end", "last_choice"]:
		if not main._scenes.has(id):
			check("scena %s" % id, false)
	main.queue_scene("arrive", 0.1)
	for i in range(30):
		await process_frame
	check("una scena in coda parte e ferma il mondo", main.dialogue.is_open() and paused)
	main.dialogue.close()
	main.queue_scene("arrive")
	check("e non si ripete", main._scene_queue.is_empty())
	main.chest_its["city_atlas"].interact()
	check("l'Atlante apre la pagina, non il finale", not main.ending_reached and "page_opens" in main._scene_queue)
	main._scene_queue.clear()
	main.chest_its["isle_page"].interact()
	var t0 := Time.get_ticks_msec()
	while not main.dialogue.is_open() and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	check("aprire il tavolo del Primo porta alla scelta", main.dialogue.is_open() and main.dialogue._choices.size() == 2 and not main.ending_reached)
	for i in range(12):
		if not main.dialogue.choosing():
			main.dialogue.advance()
	main.dialogue.close()
	check("davanti alla scelta non si esce senza scegliere", main.dialogue.choosing())
	main.dialogue._select(1)
	main.dialogue.advance()
	check("la scelta fa partire il finale e si ricorda", main.ending_reached and main.ending_choice == "leave" and "end_leave" in main.flags and not paused)
	var a: String = main.ending_text(false, "x", "finish")
	var b: String = main.ending_text(false, "x", "leave")
	check("due scelte, due finali diversi", a != b and a.contains("in posa") and b.contains("mattina"))

	print("=== SALVATAGGIO ===")
	var save: Dictionary = JSON.parse_string(JSON.stringify(main.get_save_data()))
	main.free()
	paused = false
	var w: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(w)
	await phys(2)
	w.apply_save_data(save)
	await phys(2)
	check("ricaricando: acqua alta, specchi a posto, campane suonate, guardie sparite", w._waters[1]["mesh"].position.y > -0.5 and w._beams[1]["node"].is_solved and w._bells[0]["progress"] == 4 and not (w.enemies.filter(func(e: Node) -> bool: return e.group == "arena1")[0]).alive)
	check("torre aperta, boss sconfitto, finale gia' visto", w._gates["city_tower"]["col"].disabled and not w.boss_of("double").alive and w.ending_reached)

	print("=== MAPPA ===")
	var m: CanvasLayer = w.map_view
	check("la mappa comprende la citta'", m.rows >= 118 and m.cell_index(Vector3(20, 0, 70)) != -1, "%dx%d" % [m.cols, m.rows])
	m.clear()
	var old_bits := PackedByteArray()
	old_bits.resize((m.cols * m.LEGACY_ROWS + 7) / 8)
	old_bits[100] = 255
	m.deserialize(Marshalls.raw_to_base64(old_bits))
	check("la mappa di un salvataggio di prima della citta' si conserva", m.explored_count() == 8, str(m.explored_count()))
	m.clear()
	old_bits.resize((m.cols * 119 + 7) / 8)
	m.deserialize(Marshalls.raw_to_base64(old_bits))
	check("e anche quella di prima del Margine", m.explored_count() == 8, str(m.explored_count()))

	print("=== ARREDI E ABITANTI ===")
	var Furniture: GDScript = load("res://scripts/furniture.gd")
	var items: Array = w._props["furniture"]
	var kinds := {}
	for it: Dictionary in items:
		kinds[it["kind"]] = true
	check("piu' di cento arredi, di almeno venti tipi, tutti noti", items.size() > 100 and kinds.size() >= 20 and kinds.keys().all(func(k: String) -> bool: return k in Furniture.KINDS), "%d arredi, %d tipi" % [items.size(), kinds.size()])
	var meshes: int = w.get_children().filter(func(n: Node) -> bool: return str(n.name).begins_with("Furniture_")).size()
	check("ma poche mesh (fusi per riquadro)", meshes < 190, str(meshes))
	check("i quartieri con il sigillo sono di nuovo illuminati", w._lamps["locks"].emission_energy_multiplier > 1.5 and w._lamps["plaza"].emission_energy_multiplier > 1.5)
	var walker: Node3D = w._npcs["cz_posta"]["node"]
	w.player.teleport_to(Vector3(0, 0.05, 4))
	var from := walker.position
	for i in range(240):
		walker._process(1.0 / 60.0)
	check("il postino passeggia", walker.position.distance_to(from) > 1.0)
	w.player.global_position = walker.global_position + Vector3(1, 0, 0)
	from = walker.position
	for i in range(60):
		walker._process(1.0 / 60.0)
	check("e si ferma se ti avvicini", walker.position.distance_to(from) < 0.01)

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
