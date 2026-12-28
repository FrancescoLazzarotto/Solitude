extends SceneTree
## Promemoria "Prossimo passo" nel menu di pausa: segue la progressione, non rivela enigmi, e cita solo cose che esistono.

const Objectives := preload("res://scripts/objectives.gd")
var fails := 0


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func step(keys: Array, c := Vector2i(0, 13), n := Vector2i(0, 15), done := false) -> String:
	return Objectives.next_step(keys, c, n, done)


func _initialize() -> void:
	print("=== PERCORSO PRINCIPALE ===")
	check("all'inizio: la lanterna", step([]).contains("lanterna"))
	check("con la lanterna: l'ingranaggio", step(["lantern"]).contains("ingranaggio"))
	check("con l'ingranaggio: il Custode", step(["lantern", "cog"]).contains("Custode"))
	check("col Custode: la Fucina e la brace", step(["lantern", "cog", "warden"]).contains("Fucina") and step(["lantern", "cog", "warden"]).contains("brace"))
	check("con la brace: il nucleo", step(["lantern", "cog", "warden", "ember"]).contains("nucleo"))
	check("la leva non e' una chiave del percorso (non cambia il passo)", step(["lantern", "lever"]) == step(["lantern"]).replace("lanterna", "ingranaggio") or step(["lantern", "lever"]).contains("ingranaggio"))

	var upto := ["lantern", "cog", "warden", "ember", "core"]
	check("col nucleo: la Citta' Copiata", step(upto).contains("Città Copiata"))
	check("poi elenca solo i quartieri che mancano", step(upto + ["s_water", "s_light"]).contains("Campane") and not step(upto + ["s_water", "s_light"]).contains("Chiuse"))
	check("coi quattro sigilli: la torre; poi l'Atlante", step(upto + ["tower"]).contains("torre") and step(upto + ["tower", "double"]).contains("Atlante"))

	print("=== DOPO IL FINALE ===")
	var main_keys := ["lantern", "cog", "warden", "ember", "lever", "core", "atlas"]
	check("dopo il finale ricorda i segreti: il sigillo", step(main_keys, Vector2i(5, 13), Vector2i(8, 15), true).contains("sigillo"))
	check("poi i segni", step(main_keys + ["sigil"], Vector2i(5, 13), Vector2i(8, 15), true).contains("segni"))
	check("poi il giardino", step(main_keys + ["sigil", "glyphs"], Vector2i(5, 13), Vector2i(8, 15), true).contains("giardino"))
	var lensed := main_keys + ["sigil", "glyphs", "lens"]
	check("poi le bombe, il muro crepato e la luce", step(lensed, Vector2i(5, 17), Vector2i(8, 17), true).contains("Fucina") and step(lensed + ["bombs"], Vector2i(5, 17), Vector2i(8, 17), true).contains("crepato") and step(lensed + ["bombs", "hook"], Vector2i(5, 17), Vector2i(8, 17), true).contains("Gallerie"))
	var all_keys := lensed + ["bombs", "hook", "beam", "decoy"]
	var miss := step(all_keys, Vector2i(11, 13), Vector2i(13, 15), true)
	check("poi i conteggi di quel che manca", miss.contains("2 forzieri") and miss.contains("2 pagine"), miss)
	check("se hai tutto, un saluto", step(all_keys, Vector2i(13, 13), Vector2i(15, 15), true).contains("tutto"))

	print("=== NIENTE SPOILER E TESTI SANI ===")
	var texts: Array[String] = []
	for ks: Array in [[], ["lantern"], ["lantern", "cog"], ["lantern", "cog", "warden"], ["lantern", "cog", "warden", "ember"]]:
		texts.append(step(ks))
	for ks: Array in [main_keys, main_keys + ["sigil"], main_keys + ["sigil", "glyphs"], all_keys]:
		texts.append(step(ks, Vector2i(5, 13), Vector2i(8, 15), true))
	var spoiler := false
	for t in texts:
		for bad in ["anello", "triangolo", "rombo", "ordine", "premi"]:
			if t.to_lower().contains(bad):
				spoiler = true
	check("nessun testo rivela la soluzione dell'enigma dei segni", not spoiler)
	var clean := true
	for t in texts:
		var bad_accent := false
		for w in ["e' ", "puo'", "piu'", "cosi'", "gia'", "perche'", "e'."]:
			bad_accent = bad_accent or t.contains(w)
		clean = clean and t.length() > 20 and t.length() < 160 and not bad_accent
		if not (t.length() > 20 and t.length() < 160 and not bad_accent):
			print("   [testo da rivedere] (%d) %s" % [t.length(), t])
	check("testi di lunghezza ragionevole e con gli accenti veri (niente apostrofo al posto dell'accento)", clean)

	print("=== COERENZA COL LIVELLO ===")
	var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/slice.json"))
	var gates := {}
	for g: Dictionary in level["props"]["gates"]:
		gates[str(g["id"])] = str(g["opened_by"])
	check("la porta dell'Archivio si apre con l'ingranaggio (come dice il testo)", gates.get("archive") == "cog")
	check("il sigillo della rampa vuole la brace e il santuario del nucleo il Custode", gates.get("seal") == "ember" and gates.get("sanctum") == "warden")
	check("la serra si apre con la brace (il testo parla di 'porta di brace')", gates.get("serra") == "ember")
	var chest_keys := {}
	for c: Dictionary in level["props"]["chests"]:
		if c.has("grants"):
			chest_keys[str(c["grants"])] = true
	check("lanterna, ingranaggio, brace, sigillo, lente sono davvero in forzieri", chest_keys.has("lantern") and chest_keys.has("cog") and chest_keys.has("ember") and chest_keys.has("sigil") and chest_keys.has("lens"))

	print("=== PAUSA ===")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	var pm: CanvasLayer = main.pause_menu
	pm.open()
	check("il menu di pausa mostra il promemoria", pm._objective.visible and pm._objective.text.begins_with("Prossimo passo: ") and pm._objective.text.contains("lanterna"), pm._objective.text)
	pm.close()
	main.grant_key("lantern", true)
	pm.open()
	check("cambia con i progressi", pm._objective.text.contains("ingranaggio"), pm._objective.text)
	pm.close()
	pm.objective_text = func() -> String: return ""
	pm.open()
	check("senza testo il promemoria sparisce", not pm._objective.visible)
	pm.close()

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
