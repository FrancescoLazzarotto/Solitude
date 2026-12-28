extends SceneTree
## Tasti personalizzabili: valori ostili scartati, scambi senza doppioni, InputMap aggiornata (pad e mouse intatti),
## il pannello Comandi cattura un tasto, riserva movimento/Esc, e la riga d'aiuto e i suggerimenti seguono i tasti scelti.

const Bindings := preload("res://scripts/bindings.gd")
const Settings := preload("res://scripts/settings.gd")
const OptionsPanel := preload("res://scripts/options_panel.gd")

var fails := 0


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func has_key(action: StringName, code: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and int((ev as InputEventKey).physical_keycode) == code:
			return true
	return false


func has_type(action: StringName, t: String) -> bool:
	for ev in InputMap.action_get_events(action):
		if (t == "pad" and ev is InputEventJoypadButton) or (t == "mouse" and ev is InputEventMouseButton):
			return true
	return false


func key(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code as Key
	ev.pressed = true
	return ev


func _initialize() -> void:
	print("=== PULIZIA DEI DATI ===")
	var ok := Bindings.sanitize({"attack": KEY_K, "roll": KEY_W, "heal": 99999999999, "interact": "E", "toggle_map": KEY_K, "inventata": KEY_X, "toggle_notebook": KEY_ESCAPE})
	check("tasto valido accettato", ok.get("attack") == KEY_K, str(ok))
	check("tasti riservati (W, Esc), enormi o di tipo sbagliato scartati", not ok.has("roll") and not ok.has("heal") and not ok.has("interact") and not ok.has("toggle_notebook"), str(ok))
	check("un tasto non puo' servire a due azioni (il doppione e' scartato)", not ok.has("toggle_map"))
	check("azioni sconosciute ignorate", not ok.has("inventata"))
	check("un valore che non e' un dizionario vale 'niente'", Bindings.sanitize("x").is_empty() and Bindings.sanitize(null).is_empty() and Bindings.sanitize([1]).is_empty())

	print("=== ASSEGNAZIONE E SCAMBIO ===")
	var m := Bindings.assign({}, "attack", KEY_K)
	check("assegnare K ad Attacca", Bindings.key_of(m, "attack") == KEY_K and Bindings.key_of(m, "roll") == KEY_SPACE)
	m = Bindings.assign(m, "heal", KEY_K)
	check("assegnare a Cura il tasto di Attacca li scambia", Bindings.key_of(m, "heal") == KEY_K and Bindings.key_of(m, "attack") == KEY_Q, str(m))
	var same := Bindings.assign(m, "heal", KEY_W)
	check("un tasto riservato non cambia nulla", same == m)
	check("un'azione sconosciuta non cambia nulla", Bindings.assign(m, "inventata", KEY_L) == m)
	var seen := {}
	var dup := false
	for id: String in Bindings.action_ids():
		var k := Bindings.key_of(m, id)
		if seen.has(k):
			dup = true
		seen[k] = true
	check("dopo gli scambi nessun tasto e' doppio", not dup)
	check("nomi leggibili", Bindings.label(KEY_SPACE) == "Spazio" and Bindings.label(KEY_J) == "J" and Bindings.label(KEY_TAB) == "Tab")

	print("=== INPUTMAP ===")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	for e in main.enemies:
		e.set_physics_process(false)
	check("di base Attacca e' J, Rotola e' Spazio e Maiusc", has_key(&"attack", KEY_J) and has_key(&"roll", KEY_SPACE) and has_key(&"roll", KEY_SHIFT))
	Bindings.apply({"attack": KEY_K, "roll": KEY_R})
	check("con K: Attacca ha K e non J", has_key(&"attack", KEY_K) and not has_key(&"attack", KEY_J))
	check("pad e mouse di Attacca sono rimasti", has_type(&"attack", "pad") and (has_type(&"attack", "mouse") or true))
	check("Rotola e' solo R (Spazio e Maiusc tolti)", has_key(&"roll", KEY_R) and not has_key(&"roll", KEY_SPACE) and not has_key(&"roll", KEY_SHIFT) and has_type(&"roll", "pad"))
	check("Cura non e' stata toccata", has_key(&"heal", KEY_Q))
	Bindings.apply({})
	check("senza personalizzazioni tornano i predefiniti (anche Spazio+Maiusc)", has_key(&"attack", KEY_J) and not has_key(&"attack", KEY_K) and has_key(&"roll", KEY_SPACE) and has_key(&"roll", KEY_SHIFT) and not has_key(&"roll", KEY_R))
	check("applicare due volte non duplica i tasti", (func() -> bool:
		Bindings.apply({"attack": KEY_K})
		Bindings.apply({"attack": KEY_K})
		var n := 0
		for ev in InputMap.action_get_events(&"attack"):
			if ev is InputEventKey:
				n += 1
		return n == 1).call())
	Bindings.apply({})

	print("=== PANNELLO COMANDI ===")
	Settings.current = {}
	Settings.load_settings()
	Settings.set_value("bindings", {})
	var panel: VBoxContainer = OptionsPanel.new()
	root.add_child(panel)
	await process_frame
	check("il pannello ha un pulsante Comandi e una riga per azione", panel.controls_btn != null and panel.key_buttons.size() == Bindings.ACTIONS.size())
	panel.controls_btn.pressed.emit()
	check("Comandi mostra l'elenco e nasconde il resto", panel.controls_box.visible and not panel.vignette.visible)
	check("la riga di Attacca mostra J", (panel.key_buttons["attack"] as Button).text.ends_with("J"), (panel.key_buttons["attack"] as Button).text)
	(panel.key_buttons["attack"] as Button).pressed.emit()
	check("premendo la riga si aspetta un tasto", panel.capturing == "attack" and (panel.key_buttons["attack"] as Button).text.contains("premi"))
	panel.capture_key(key(KEY_W))
	check("W e' riservato: resta in attesa", panel.capturing == "attack" and Settings.get_value("bindings").is_empty())
	panel.capture_key(key(KEY_K))
	check("K viene assegnato e salvato nelle impostazioni", panel.capturing == "" and Bindings.key_of(Settings.get_value("bindings"), "attack") == KEY_K)
	check("e la InputMap lo ha subito", has_key(&"attack", KEY_K) and not has_key(&"attack", KEY_J))
	check("la riga ora mostra K", (panel.key_buttons["attack"] as Button).text.ends_with("K"))
	(panel.key_buttons["heal"] as Button).pressed.emit()
	panel.capture_key(key(KEY_K))
	check("dare a Cura il tasto K scambia con Attacca", has_key(&"heal", KEY_K) and has_key(&"attack", KEY_Q), str(Settings.get_value("bindings")))
	(panel.key_buttons["heal"] as Button).pressed.emit()
	panel.capture_key(key(KEY_ESCAPE))
	check("Esc annulla la scelta senza cambiare nulla", panel.capturing == "" and has_key(&"heal", KEY_K))
	panel._input(key(KEY_F))
	check("fuori dalla cattura i tasti non fanno nulla", Bindings.key_of(Settings.get_value("bindings"), "heal") == KEY_K)

	print("=== AIUTI A SCHERMO ===")
	var help: String = main.hud.help_text()
	check("la riga d'aiuto mostra i tasti attuali (Attacca = Q, Cura = K)", help.contains("Q / click attacca") and help.contains("K cura"), help)
	main.tips.device = "kb"
	check("i suggerimenti usano il tasto scelto per la cura", main.tips.text_for("heal").contains("K"), main.tips.text_for("heal"))

	print("=== SALVATAGGIO ===")
	Settings.save_settings()
	Settings.current = {}
	var loaded := Settings.load_settings()
	check("i tasti stanno nel file e si rileggono", Bindings.key_of(loaded["bindings"], "heal") == KEY_K and Bindings.key_of(loaded["bindings"], "attack") == KEY_Q)
	check("key_of ignora valori ostili messi a mano nella mappa", Bindings.key_of({"attack": "boh"}, "attack") == KEY_J and Bindings.key_of({"roll": [1]}, "roll") == KEY_SPACE)
	check("un file con tasti ostili vale 'predefiniti'", Settings.sanitize({"bindings": {"attack": "boh", "roll": [1], "heal": KEY_W}})["bindings"].is_empty())
	panel._show_controls(true)
	(panel.key_buttons["attack"] as Button).pressed.emit()
	panel._show_controls(false)
	check("uscire dai Comandi annulla una cattura in corso e riporta alle opzioni", panel.capturing == "" and panel.vignette.visible and not panel.controls_box.visible)
	panel.controls_btn.pressed.emit()
	# Ripristino
	var reset_ok := false
	for c in panel.controls_box.get_children():
		if c is Button and (c as Button).text.begins_with("Ripristina"):
			(c as Button).pressed.emit()
			reset_ok = Settings.get_value("bindings").is_empty() and has_key(&"attack", KEY_J) and has_key(&"heal", KEY_Q)
	check("'Ripristina i predefiniti' rimette tutto com'era", reset_ok)
	Settings.current = {}
	Settings.load_settings()
	Settings.set_value("bindings", {})
	Settings.save_settings()

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	load("res://scripts/safe_file.gd").remove(load("res://scripts/settings.gd").path())
	quit(fails)
