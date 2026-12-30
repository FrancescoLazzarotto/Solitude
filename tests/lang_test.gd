extends SceneTree
## Lingua: ogni testo che il giocatore legge (dati del livello, storia, script) ha la sua versione in ogni lingua, con gli stessi
## segnaposto e gli stessi numeri; in inglese non resta italiano a schermo; in italiano non cambia niente.

const Lang := preload("res://scripts/lang.gd")
const Settings := preload("res://scripts/settings.gd")
const Tips := preload("res://scripts/tips.gd")
const FIELDS := ["toast", "hint_text", "title", "text", "name", "back", "sealed", "speaker", "lines"]
## Parole degli script che non arrivano al giocatore, o uguali in ogni lingua.
const NOT_TEXT := ["DirectionalLight3D", "Contact", "Depth", "Islet", "Shafts", "Master", "Music", "SFX", "CartoAudio", "CartoLevel", "Books", "LidPivot", "ChestLight", "LeverPivot", "Vignette", "LB", "RB", "Italiano", "English", "Español", "Français", "Deutsch", "The ", "A ", "El ", "La ", "Un ", "Una ", "Lingua / Language: ", "godot-rust (gdext)", "Mozilla Public License 2.0", "serde, serde_json", "MIT / Apache 2.0", "Steam",
	"CaveArt", "Rocks", "Rails", "ForgeIron", "Spouts", "Lava", "LavaFall", "KilnFire", "Drip1", "Drip2", "Gems", "Library", "Light3D", " · demo"]   # gli ultimi: nomi di nodi

var fails := 0


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func collect(v: Variant, key: String, out: Dictionary) -> void:
	if v is Dictionary:
		for k: String in v:
			if k == "names":
				for x: String in v[k].values():
					out[x] = true
			else:
				collect(v[k], k, out)
	elif v is Array:
		for x: Variant in v:
			collect(x, key, out)
	elif v is String and key in FIELDS and v != "":
		out[v] = true


## Le scritte dentro gli script: stringhe con una maiuscola iniziale o uno spazio, fuori da commenti e messaggi di servizio.
func script_texts() -> Dictionary:
	var out := {}
	var str_re := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var word := RegEx.create_from_string("[A-Za-zÀ-ù]{2,}")
	var first := RegEx.create_from_string("^[A-ZÈ]")
	var tail := RegEx.create_from_string("\\s#+\\s.*$")
	for f: String in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd") or f == "diary.gd":   # (il rapporto diagnostico e' per chi sviluppa)
			continue
		for line: String in FileAccess.get_file_as_string("res://scripts/" + f).split("\n"):
			var code := line.strip_edges()
			if code.begins_with("#") or code.contains("push_") or code.contains("print(") or code.contains("shader") or code.contains("ClassDB"):
				continue
			code = tail.sub(code, "")
			for m in str_re.search_all(code):
				var s := m.get_string(1).c_unescape()
				if s in NOT_TEXT or s.begins_with("res://") or s.contains("[color") or s.contains("[/b]") or s.contains("[/font") or s.ends_with("_") or word.search(s) == null:
					continue
				if first.search(s) != null or s.contains(" "):
					out[s] = f
	return out


func marks(s: String) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string("%0?\\d*[ds%]|\\{\\w+\\}|\\+\\d+").search_all(s):
		out.append(m.get_string())
	return out


func shown(n: Node, out: Array) -> void:
	if n is Label or n is Button:
		out.append(n.atr(n.text))
	for c in n.get_children():
		shown(c, out)


## Una lingua e' completa: ogni testo c'e', con gli stessi segnaposto, numeri e a capo; niente avanzi.
func check_table(lang: String, data: Dictionary, ui: Dictionary, source: String) -> void:
	var tb := Lang.table(lang)
	var missing: Array = data.keys().filter(func(k: String) -> bool: return not tb.has(k))
	check(lang + ": storia e livello completi", missing.is_empty(), "%d testi, mancano %s" % [data.size(), str(missing.slice(0, 5))])
	missing = ui.keys().filter(func(k: String) -> bool: return not tb.has(k)).map(func(k: String) -> String: return ui[k] + ": " + k)
	check(lang + ": interfaccia completa", missing.is_empty(), "%d testi, mancano %s" % [ui.size(), str(missing.slice(0, 12))])
	var bad: Array = tb.keys().filter(func(k: String) -> bool: return marks(k) != marks(tb[k]) or k.count("\n") != str(tb[k]).count("\n") or str(tb[k]) == "" or k.ends_with(" ") != str(tb[k]).ends_with(" "))
	check(lang + ": stessi segnaposto, numeri e righe", bad.is_empty(), str(bad.slice(0, 4)))
	var stale: Array = tb.keys().filter(func(k: String) -> bool: return not data.has(k) and not ui.has(k) and not source.contains("\"" + k.c_escape().replace("\\'", "'") + "\""))
	check(lang + ": nessuna traduzione rimasta orfana", stale.is_empty(), str(stale.slice(0, 8)))


func _initialize() -> void:
	var data := {}
	for f: String in ["story", "slice"]:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/%s.json" % f))
		collect(d.get("props", d), "", data)
	var ui := script_texts()
	var source := ""
	for f: String in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			source += FileAccess.get_file_as_string("res://scripts/" + f)
	for lang: String in Lang.LANGS.slice(2):
		check_table(lang, data, ui, source)
	var en := Lang.table("en")

	print("=== SCELTA DELLA LINGUA ===")
	check("nei test la lingua e' l'italiano", TranslationServer.get_locale().begins_with("it"), TranslationServer.get_locale())
	check("l'italiano non cambia", Lang.t("Apri il forziere") == "Apri il forziere")
	check("un valore sbagliato torna automatico", Settings.sanitize({"language": "klingon"})["language"] == "auto" and Settings.sanitize({"language": 3})["language"] == "auto")
	check("auto: italiano nei test, una lingua vera altrove", Lang.resolve("auto", true) == "it" and Lang.resolve("auto") in Lang.LANGS.slice(1) and Lang.resolve("en", true) == "en")
	Settings.set_value("language", "en")
	check("passando all'inglese le azioni si traducono", Lang.prompt("Apri il forziere") == "Open the chest")
	check("... anche quelle composte, con l'articolo minuscolo", Lang.prompt("Parla con Il Primo") == "Talk to the First" and Lang.prompt("Raccogli il lievito madre") == "Pick up the sourdough starter", Lang.prompt("Parla con Il Primo"))
	for w: Array in [["es", "Hablar con el Primero", "Recoger la masa madre"], ["fr", "Parler : Le Premier", "Ramasser le levain"], ["de", "Ansprechen: Der Erste", "Aufheben: der Sauerteig"]]:
		Settings.set_value("language", w[0])
		check(w[0] + ": azioni composte", Lang.prompt("Parla con Il Primo") == w[1] and Lang.prompt("Raccogli il lievito madre") == w[2], Lang.prompt("Parla con Il Primo") + " / " + Lang.prompt("Raccogli il lievito madre"))
	Settings.set_value("language", "en")
	var tips := Tips.new()
	check("i suggerimenti hanno i nomi dei tasti in inglese", tips.text_for("dodge").contains("Space"), tips.text_for("dodge"))

	var m: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(m)
	await process_frame
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	for i in range(6):
		await physics_frame
	g.pause_menu.open()
	await process_frame
	var texts: Array = []
	shown(root, texts)
	var left: Array = texts.filter(func(t: String) -> bool: return en.has(t) and str(en[t]) != t and t not in en.values())
	check("menu, gioco e pausa: nessuna scritta italiana", texts.size() > 60 and left.is_empty(), "%d scritte, %s" % [texts.size(), str(left)])
	check("il finale e' in inglese", str(g.ending_text(true, "", "share", true)).begins_with("THE MAP IS COMPLETE\n") and not str(g.ending_text(true, "", "share", true)).contains("mappa"))
	Settings.set_value("language", "it")
	texts.clear()
	shown(m, texts)
	check("tornando all'italiano le scritte cambiano al volo", "Nuova partita" in texts and "New game" not in texts)
	print("\nRISULTATO: %s" % ("TUTTO OK" if fails == 0 else "%d FALLITI" % fails))
	paused = false
	quit(0 if fails == 0 else 1)
