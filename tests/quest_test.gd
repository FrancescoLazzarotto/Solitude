extends SceneTree
## Incarichi: dati coerenti, ognuno giocato dall'inizio alla fine parlando e raccogliendo davvero, salvataggio a meta'.

var fails := 0
var main: Node


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


## Parla con qualcuno finche' il dialogo `id` non e' stato detto (o ne ha gia' detti troppi). `answer` = risposta alle scelte.
func hear(npc: String, id: String, answer := 0) -> bool:
	for i in range(12):
		var d: Dictionary = main._pick_dialog(npc)
		main.talk_to(npc)
		var guard := 0
		while main.dialogue.is_open() and guard < 60:
			if main.dialogue.choosing():
				main.dialogue._select(answer)
			main.dialogue.advance()
			guard += 1
		if str(d["id"]) == id:
			return true
		if not bool(d.get("once", false)):
			return false
	return false


func state(id: String) -> int:
	for q: Dictionary in main._quests:
		if q["id"] == id:
			return main.quest_state(q)
	return -1


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	for e in main.enemies:
		e.set_physics_process(false)
	var p: CharacterBody3D = main.player

	print("=== DATI ===")
	var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/story.json"))
	var produced := {}
	var problems := []
	for n: Dictionary in story["npcs"]:
		for d: Dictionary in n["dialogs"]:
			if bool(d.get("once", false)):
				produced[d["id"]] = true
			for src: Dictionary in [d] + (d.get("choices", []) as Array):
				for f: String in src.get("set", []):
					produced[f] = true
				if src.has("bonus") and src != d and (src.get("set", []) as Array).is_empty():
					problems.append("%s: risposta con regalo ripetibile" % d["id"])
	for id: String in main._items:
		produced["it_" + id] = true
	var wanted := []
	for n: Dictionary in story["npcs"]:
		for d: Dictionary in n["dialogs"]:
			wanted.append_array(d.get("flags", []))
			wanted.append_array(d.get("not_flags", []))
	for q: Dictionary in main._quests:
		wanted.append_array([q["start"], q["done"]])
		for st: Dictionary in q["steps"]:
			wanted.append(st["flag"])
			if st.has("after"):
				wanted.append(st["after"])
	for id: String in main._items:
		wanted.append(main._items[id]["data"]["needs"])
	for f: String in wanted:
		if not produced.has(f):
			problems.append("nessuno produce '%s'" % f)
	check("ogni condizione e' ottenibile da qualcosa", problems.is_empty(), str(problems))
	check("undici incarichi, dodici oggetti", main._quests.size() == 11 and main._items.size() == 12)
	var statues := 0
	for f: Dictionary in main._props["furniture"]:
		if f["kind"] == "statue" and float(f["pos"][0]) > 0.0 and float(f["pos"][0]) < 14.0 and float(f["pos"][2]) > 50.0 and float(f["pos"][2]) < 62.0:
			statues += 1
	check("la risposta del contabile corrisponde alle statue vere (5)", statues == 5, str(statues))

	print("=== PRIMA DI COMINCIARE ===")
	check("nessun oggetto in giro senza incarico", main._items.values().all(func(i: Dictionary) -> bool: return not i["node"].visible and not i["it"].enabled))
	p.teleport_to(Vector3(4, 0.05, 45))
	main._cull_far()
	check("chi ha un incarico ha il segno sulla testa", main._npcs["cz_mica"]["node"]._mark != null and main._npcs["cz_mica"]["node"]._mark.visible)
	check("e sulla mappa", main._map_markers().filter(func(m: Dictionary) -> bool: return m["kind"] == "npc_quest").size() >= 6)

	print("=== TRE LETTERE ===")
	check("il postino affida le lettere", hear("cz_posta", "qa_start") and state("qa") == 1)
	check("l'incarico e' nel taccuino", main.notebook._pages.text.contains("Tre lettere") and main.notebook._pages.text.contains("pescatrice"))
	check("consegne in qualunque ordine", hear("cz_vetro", "qa_vetro") and hear("cz_pesca", "qa_pesca") and hear("cz_nove", "qa_nove"))
	var st0: float = p.max_stamina
	check("il postino ricambia", hear("cz_posta", "qa_done") and state("qa") == 2 and absf(p.max_stamina - st0 - 25.0) < 0.1)

	print("=== IL PANE STORTO ===")
	hear("cz_mica", "qb_start")
	check("il lievito compare nella Serra", main._items["yeast"]["node"].visible and main._items["yeast"]["it"].enabled)
	check("prima di averlo Mica non fa il pane", not hear("cz_mica", "qb_bread"))
	main._items["yeast"]["it"].interact()
	check("raccolto: sparisce", not main._items["yeast"]["node"].visible)
	var fl0: int = p.max_flasks
	check("Mica, Oreste, Mica", hear("cz_mica", "qb_bread") and hear("cz_nonni", "qb_oreste") and hear("cz_mica", "qb_done") and p.max_flasks == fl0 + 1)

	print("=== UNA RIGA NEL REGISTRO ===")
	check("Nove, Eco", hear("cz_nove", "qc_start") and hear("eco", "qc_eco"))
	var save: Dictionary = JSON.parse_string(JSON.stringify(main.get_save_data()))
	check("contabile, Nove (gli si da' un nome)", hear("cz_conta", "qc_conta") and hear("cz_nove", "qc_done", 0) and state("qc") == 2)
	check("e da allora si chiama cosi'", main.npc_name("cz_nove") == "Riso" and str(main._npcs["cz_nove"]["it"].prompt).ends_with("Riso"))

	print("=== OGGETTI LONTANI ===")
	for q: Array in [["cz_bimba", "qd_start", "kite", "qd_done"], ["cz_vetro", "qe_start", "amethyst", "qe_done"], ["cz_nonni", "qf_start", "medal", "qf_done"]]:
		var ok := hear(q[0], q[1])
		main._items[q[2]]["it"].interact()
		check("%s: chiesto, trovato, riportato" % q[2], ok and hear(q[0], q[3]))

	print("=== I CONTI ===")
	hear("cz_conta", "qg_start")
	var b0: int = p.max_bombs
	hear("cz_conta", "qg_ask", 0)
	check("un numero sbagliato non chiude l'incarico", state("qg") == 1 and p.max_bombs == b0)
	hear("cz_conta", "qg_ask", 1)
	check("quello giusto si'", state("qg") == 2 and p.max_bombs == b0 + 1)
	hear("cz_conta", "qg_ask", 1)
	check("e il premio non si ripete", p.max_bombs == b0 + 1)
	check("i sette della citta' completati", main.quests_done() == 7)

	print("=== ARCIPELAGO ===")
	check("conchiglie: chieste", hear("is_nina", "qj_start") and main._items["shell1"]["it"].enabled)
	for i in range(1, 5):
		check("prima di averle tutte Nina aspetta", not ("qj_done" in main.flags)) if i == 4 else null
		main._items["shell%d" % i]["it"].interact()
	check("Nina ne regala una", hear("is_nina", "qj_done", 2) and "shell_all" in main.flags and state("qj") == 2)
	hear("is_bastiano", "qk_start")
	for i: String in ["sail", "oar", "rope"]:
		main._items[i]["it"].interact()
	check("la barca ha un nome", hear("is_bastiano", "qk_done", 1) and "boat_pressappoco" in main.flags)
	var h0: int = p.max_hp
	hear("is_oreste", "ql_start")
	main._items["watch"]["it"].interact()
	check("l'orologio va da un Oreste all'altro e ritorno", not hear("cz_nonni", "ql_copy") and hear("is_oreste", "ql_found") and hear("cz_nonni", "ql_copy") and hear("is_oreste", "ql_done", 0) and p.max_hp == h0 + 1)
	check("prima dell'anagrafe nessuno chiede niente", not hear("is_silva", "qm_wood"))
	check("poi chiedere a tre persone, e tornare", hear("is_anagrafe", "qm_start") and hear("is_silva", "qm_wood", 0) and hear("is_fanale", "qm_wind", 1) and hear("is_sala", "qm_salt", 1) and hear("is_anagrafe", "qm_done"))
	check("tutti e undici completati", main.quests_done() == 11)

	print("=== SALVATAGGIO A META' ===")
	main.free()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	main.apply_save_data(save)
	check("gli incarichi riprendono da dove erano", state("qa") == 2 and state("qb") == 2 and state("qc") == 1 and state("qd") == 0)
	check("il taccuino li mostra subito", main.notebook._pages.text.contains("Una riga nel registro") and main.notebook._pages.text.contains("contabile"))
	check("un oggetto gia' preso non ricompare", not main._items["yeast"]["it"].enabled)
	check("e si puo' continuare", hear("cz_conta", "qc_conta"))

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
