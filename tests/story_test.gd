extends SceneTree
## Enigma degli specchi (giocato per esteso), personaggi e dialoghi, e il loro salvataggio.


var fails := 0


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func _initialize() -> void:
	var Beam: GDScript = load("res://scripts/beam_puzzle.gd")   # non preload: gli autoload devono gia' esistere
	var json := FileAccess.get_file_as_string("res://levels/slice.json")
	var level: Dictionary = JSON.parse_string(json)

	print("=== SPECCHI ===")
	var data: Dictionary = level["props"]["beam"]
	var boxes: Array = Beam.solid_boxes(level["solids"])
	check("rimbalzi: '/' e '\\' deviano, di taglio passa, di faccia ferma", Beam.bounce(Vector2i(1, 0), 0) == Vector2i(0, -1) and Beam.bounce(Vector2i(1, 0), 2) == Vector2i(0, 1) and Beam.bounce(Vector2i(1, 0), 3) == Vector2i(1, 0) and Beam.bounce(Vector2i(1, 0), 1) == Vector2i.ZERO)
	var start: Array[int] = []
	var sol: Array[int] = []
	for m: Dictionary in data["mirrors"]:
		start.append(int(m["start"]))
		sol.append(int(m["solution"]))
	check("all'inizio la luce non arriva", not Beam.trace(data, boxes, start)["hit"])
	check("con la soluzione dei dati arriva", Beam.trace(data, boxes, sol)["hit"])
	var solutions := []
	for n in range(256):
		var st: Array[int] = [n % 4, (n / 4) % 4, (n / 16) % 4, n / 64]
		if Beam.trace(data, boxes, st)["hit"]:
			solutions.append(st)
	check("una sola soluzione su 256: ogni specchio conta", solutions == [sol], str(solutions))
	var need_turn := 0
	for i in range(4):
		need_turn += 1 if start[i] != sol[i] else 0
	check("e almeno tre specchi vanno girati", need_turn >= 3, str(need_turn))

	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	for e in main.enemies:
		e.set_physics_process(false)
	var p: CharacterBody3D = main.player
	check("nel gioco la porta di luce e' chiusa", not main._gates["light"]["col"].disabled and not main.keys.has("beam"))
	for i in range(4):
		var guard := 0
		while main.beam.states[i] != sol[i] and guard < 4:
			main._mirror_its[i].interact()
			guard += 1
	check("girando gli specchi l'enigma si risolve e da' la chiave", main.beam.is_solved and main.keys.has("beam"))
	var before: Array = main.beam.states.duplicate()
	main.beam.turn(0)
	check("poi gli specchi restano fermi", main.beam.states == before and not main._mirror_its[0].enabled)

	print("=== DATI DELLA STORIA ===")
	var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/story.json"))
	var known: Array = main._known_keys()
	var ids := {}
	var problems := []
	var pts := PackedVector2Array()
	for n: Dictionary in story["npcs"]:
		pts.append(Vector2(n["pos"][0], n["pos"][2]))
		var last: Dictionary = (n["dialogs"] as Array).back()
		if last.has("flags") or last.has("keys") or last.has("once") or last.has("min_notes") or last.has("notes"):
			problems.append("%s: l'ultimo dialogo deve valere sempre" % n["id"])
		for d: Dictionary in n["dialogs"]:
			if ids.has(d["id"]):
				problems.append("id doppio " + str(d["id"]))
			ids[d["id"]] = true
			if d.has("bonus") and not bool(d.get("once", false)):
				problems.append("%s: un regalo ripetibile" % d["id"])
			for k: String in d.get("keys", []):
				if k not in known:
					problems.append("%s: chiave ignota %s" % [d["id"], k])
			for k: String in d.get("notes", []):
				if not main._notes.has(k):
					problems.append("%s: pagina ignota %s" % [d["id"], k])
			for l: String in d["lines"]:
				if l.length() < 8 or l.length() > 250:
					problems.append("%s: battuta di %d caratteri" % [d["id"], l.length()])
				for w in ["e' ", "puo'", "piu'", "cosi'", "gia'", "perche'"]:
					if l.contains(w):
						problems.append("%s: accento scritto con l'apostrofo" % d["id"])
	check("dialoghi coerenti (id, chiavi, pagine, regali, lunghezze, accenti)", problems.is_empty(), str(problems))
	for n: Dictionary in story["npcs"]:
		for mv: Dictionary in n.get("moves", []):
			pts.append(Vector2(mv["pos"][0], mv["pos"][2]))
	for sid: String in story["scenes"]:
		for l: String in story["scenes"][sid]["lines"]:
			check("scena %s: lunghezza" % sid, l.length() <= 250) if l.length() > 250 else null
	if ClassDB.class_exists("CartoLevel"):
		var v: RefCounted = ClassDB.instantiate("CartoLevel")
		var hs: PackedFloat32Array = v.heights(json, PackedStringArray(), pts)
		var ok := true
		for h in hs:
			ok = ok and not is_nan(h) and absf(h) < 0.1
		check("i personaggi stanno su un pavimento", ok, str(hs))

	print("=== DIALOGO ===")
	var dlg: CanvasLayer = main.dialogue
	main.talk_to("bussola")
	check("parlare apre la finestra e ferma il mondo", dlg.is_open() and paused and dlg._name.text == "Bussola")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	main.pause_menu._unhandled_input(esc)
	check("la pausa non si apre sopra il dialogo", not main.pause_menu.is_open())
	main.notebook.open()
	check("e nemmeno il taccuino", not main.notebook.visible)
	check("la riga si scrive un po' alla volta", dlg._text.visible_characters == 0)
	dlg.advance()
	check("avanti completa la riga", dlg._text.visible_characters == -1 and dlg._index == 0)
	dlg.advance()
	check("avanti ancora passa alla seconda", dlg._index == 1)
	for i in range(10):
		dlg.advance()
	check("alla fine si chiude e il mondo riparte", not dlg.is_open() and not paused)
	main.talk_to("bussola")
	check("la seconda volta dice altro", dlg.is_open() and not str(dlg._lines[0]).begins_with("Oh!"), str(dlg._lines[0]))
	dlg.close()

	print("=== REGALI ===")
	var ids_notes: Array = main._notes.keys()
	for i in range(5):
		main.notes_found.append(ids_notes[i])
	var st0: float = p.max_stamina
	main.talk_to("bussola")
	dlg.close()
	check("cinque pagine: Bussola regala stamina", absf(p.max_stamina - st0 - 20.0) < 0.01 and "b_pages5" in main.flags)
	main.talk_to("bussola")
	dlg.close()
	check("una volta sola", absf(p.max_stamina - st0 - 20.0) < 0.01)
	var hp0: int = p.max_hp
	main.talk_to("eco")
	dlg.close()
	main.talk_to("eco")
	dlg.close()
	check("Eco non regala nulla finche' non leggi la pagina delle gallerie", p.max_hp == hp0)
	main.notes_found.append("mine2")
	main.talk_to("eco")
	dlg.close()
	check("dopo averla letta: un cuore", p.max_hp == hp0 + 1)

	print("=== SALVATAGGIO DI STORIA E MURI ===")
	main.break_wall("gallery", true)
	var save: Dictionary = JSON.parse_string(JSON.stringify(main.get_save_data()))
	check("dialoghi sentiti, muri e bombe massime nel salvataggio", save["flags"].has("b_pages5") and save["walls"] == ["gallery"] and int(save["max_bombs"]) == p.max_bombs)
	main.free()
	var w2: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(w2)
	await physics_frame
	save["flags"].append("inventato")
	save["walls"].append("archive")
	w2.apply_save_data(save)
	await physics_frame
	check("ricaricando: muro abbattuto, luce accesa, specchi a posto", w2._gates["gallery"]["col"].disabled and w2.beam.is_solved and w2._gates["light"]["col"].disabled)
	check("id ignoti ignorati, e un cancello normale non si 'abbatte' dal file", "inventato" not in w2.flags and not w2._gates["archive"]["col"].disabled)
	var hp1: int = w2.player.max_hp
	w2.talk_to("eco")
	w2.dialogue.close()
	check("i regali gia' avuti non si ripetono", w2.player.max_hp == hp1)
	w2.apply_save_data({"flags": 5, "walls": "x", "max_bombs": 9999})
	check("valori ostili non rompono nulla", w2.player.max_bombs == 20)

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
