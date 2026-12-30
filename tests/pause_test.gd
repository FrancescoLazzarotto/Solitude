extends SceneTree
## Opzioni (volumi, schermo intero) e menu di pausa: valori ostili, salvataggio su file, bus audio,
## Esc / Start, mondo fermo mentre e' aperto, opzioni dal menu iniziale e dalla pausa.

const Settings := preload("res://scripts/settings.gd")
const OptionsPanel := preload("res://scripts/options_panel.gd")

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


func key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func _initialize() -> void:
	print("=== IMPOSTAZIONI: valori e file ===")
	var path := Settings.path()
	load("res://scripts/safe_file.gd").remove(path)
	var d := Settings.load_settings()
	check("senza file: predefiniti", d == Settings.DEFAULTS, str(d))
	var bad := Settings.sanitize({"master": 5.0, "music": -2, "sfx": "forte", "fullscreen": "si", "difficulty": 7})
	check("valori fuori scala o di tipo sbagliato vengono ricondotti", bad["master"] == 1.0 and bad["music"] == 0.0 and bad["sfx"] == 1.0 and bad["fullscreen"] == false and bad["difficulty"] == "normal", str(bad))
	check("NaN e infinito ignorati", Settings.sanitize({"master": NAN, "music": INF})["master"] == 1.0 and Settings.sanitize({"music": INF})["music"] == 1.0)
	check("un non-dizionario da' i predefiniti", Settings.sanitize([1, 2]) == Settings.DEFAULTS and Settings.sanitize(null) == Settings.DEFAULTS)
	Settings.set_value("music", 0.4)
	Settings.set_value("fullscreen", true)
	check("si salva su file", Settings.save_settings() and FileAccess.file_exists(path))
	Settings.current = {}
	d = Settings.load_settings()
	check("e si rilegge identico", is_equal_approx(float(d["music"]), 0.4) and d["fullscreen"] == true and d["master"] == 1.0, str(d))
	load("res://scripts/safe_file.gd").remove(path)   # (senza copia di riserva: quella la prova robust_test)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{ rotto")
	f.close()
	Settings.current = {}
	check("un file illeggibile significa predefiniti", Settings.load_settings() == Settings.DEFAULTS)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("[1, 2, 3]")
	f.close()
	Settings.current = {}
	check("un file che non e' un dizionario pure", Settings.load_settings() == Settings.DEFAULTS)
	Settings.set_value("master", 0.5)
	check("il volume generale arriva al bus Master (-6 dB)", absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.5)) < 0.01, str(AudioServer.get_bus_volume_db(0)))
	Settings.set_value("master", 0.0)
	check("a zero il bus e' muto (-80 dB)", AudioServer.get_bus_volume_db(0) <= -79.0)
	Settings.set_value("master", 1.0)
	check("a 100% torna a 0 dB", absf(AudioServer.get_bus_volume_db(0)) < 0.01)
	Settings.current = {}
	Settings.load_settings()

	print("=== PANNELLO OPZIONI ===")
	var panel: VBoxContainer = OptionsPanel.new()
	root.add_child(panel)
	await process_frame
	check("quattro cursori (volumi e scuotimento), schermo intero e vignettatura", panel.sliders.size() == 4 and panel.fullscreen != null and panel.vignette != null)
	var closed_flag := [false]
	panel.closed.connect(func() -> void: closed_flag[0] = true)
	(panel.sliders["sfx"] as HSlider).value = 35.0
	check("il cursore aggiorna le impostazioni", is_equal_approx(float(Settings.get_value("sfx")), 0.35))
	panel.fullscreen.button_pressed = true
	check("e lo schermo intero", Settings.get_value("fullscreen") == true)
	panel.vignette.button_pressed = false
	check("la vignettatura si spegne dal pannello", Settings.get_value("vignette") == false)
	panel.vignette.button_pressed = true
	(panel.sliders["shake"] as HSlider).value = 0.0
	check("lo scuotimento va a zero", is_equal_approx(float(Settings.get_value("shake")), 0.0))
	var fxn: Node = root.get_node("Fx")
	fxn.trauma = 1.0
	check("a zero la camera non trema", fxn.shake_offset() == Vector3.ZERO)
	(panel.sliders["shake"] as HSlider).value = 100.0
	fxn.trauma = 1.0
	check("a 100% trema", fxn.shake_offset() != Vector3.ZERO)
	fxn.trauma = 0.0
	check("valori ostili: scuotimento e vignettatura ricondotti", Settings.sanitize({"shake": 9, "vignette": "no"})["shake"] == 1.0 and Settings.sanitize({"shake": "x", "vignette": 3})["vignette"] == true)
	check("la difficolta' parte su Normale", panel.difficulty_btn != null and Settings.difficulty() == "normal" and panel.difficulty_btn.text.ends_with("Normale"), panel.difficulty_btn.text)
	panel.difficulty_btn.pressed.emit()
	check("il pulsante la cambia in Difficile", Settings.difficulty() == "hard" and panel.difficulty_btn.text.ends_with("Difficile"))
	panel.difficulty_btn.pressed.emit()
	check("poi Facile", Settings.difficulty() == "easy" and panel.difficulty_btn.text.ends_with("Facile"))
	panel.difficulty_btn.pressed.emit()
	check("e torna Normale", Settings.difficulty() == "normal")
	check("la vecchia modalita' assistita migra a Facile", Settings.sanitize({"assist": true})["difficulty"] == "easy" and Settings.sanitize({"assist": false})["difficulty"] == "normal")
	panel.back.pressed.emit()
	check("Indietro salva e chiude", closed_flag[0] and FileAccess.file_exists(path))
	Settings.current = {}
	check("il valore e' sul file", is_equal_approx(float(Settings.load_settings()["sfx"]), 0.35))
	panel.queue_free()
	Settings.set_value("sfx", 1.0)
	Settings.set_value("fullscreen", false)
	Settings.save_settings()

	print("=== PAUSA IN PARTITA ===")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(5)
	p = main.player
	for e in main.enemies:
		e.set_physics_process(false)
	var pm: CanvasLayer = main.pause_menu
	check("esiste, chiuso, e il gioco non e' in pausa", pm != null and not pm.is_open() and not paused)
	check("Esc e Start sono mappati sull'azione 'pause'", InputMap.has_action(&"pause"))
	pm._unhandled_input(key(KEY_ESCAPE))
	check("Esc apre la pausa e ferma il mondo", pm.is_open() and paused)
	var before := p.global_position
	Input.action_press("move_right")
	await phys(15)
	Input.action_release("move_right")
	check("con la pausa il robot non si muove", p.global_position.distance_to(before) < 0.01)
	pm._unhandled_input(key(KEY_ESCAPE))
	check("Esc di nuovo riprende", not pm.is_open() and not paused)
	await phys(2)
	pm._unhandled_input(key(KEY_ESCAPE))
	pm._options_btn.pressed.emit()
	check("Opzioni sostituisce il menu con il pannello", pm._options.visible and not pm._box.visible)
	pm._unhandled_input(key(KEY_ESCAPE))
	check("Esc nelle opzioni torna al menu di pausa, non al gioco", pm.is_open() and pm._box.visible and not pm._options.visible and paused)
	pm._resume.pressed.emit()
	check("Riprendi chiude e sblocca", not pm.is_open() and not paused)
	await phys(2)
	main.notebook.open()
	check("(taccuino aperto)", main.notebook.visible and paused)
	pm._unhandled_input(key(KEY_ESCAPE))
	check("con il taccuino aperto la pausa non si apre", not pm.is_open())
	main.notebook.close()
	await phys(2)
	pm.open()
	main.notebook.open()
	check("e il taccuino non si apre sopra la pausa", pm.is_open() and not main.notebook.visible)
	var asked := [false]
	pm.menu_requested.connect(func() -> void: asked[0] = true)
	pm._menu_btn.pressed.emit()
	check("Torna al menu lo richiede (in test non cambia scena)", asked[0])
	pm.close()
	await phys(2)
	main.ending_reached = true
	pm._unhandled_input(key(KEY_ESCAPE))
	check("durante il finale la pausa non si apre", not pm.is_open())
	main.ending_reached = false
	p.hp = 0
	p.state = p.State.DEAD
	pm._unhandled_input(key(KEY_ESCAPE))
	check("da morti la pausa non si apre", not pm.is_open())
	print("=== QUALITA' ===")
	check("qualita' predefinita automatica, valori sconosciuti ricondotti", Settings.sanitize({}).quality == "auto" and Settings.sanitize({"quality": "colossale"}).quality == "auto" and Settings.sanitize({"quality": 3}).quality == "auto")
	var Auto: GDScript = load("res://scripts/auto_quality.gd")
	var aq: Node = Auto.new()
	var changes := 0
	for i in range(600):
		changes += 1 if aq.feed(8.0, 1.0 / 60.0) else 0
	check("automatica: con una GPU veloce non cambia nulla", changes == 0 and aq.step == 0)
	aq.feed(60.0, 1.0 / 60.0)
	for i in range(30):
		aq.feed(8.0, 1.0 / 60.0)
	check("un singolo fotogramma lento non basta", aq.step == 0)
	# Una GPU che rallenta: 20 ms a piena risoluzione, meno quando la scala scende.
	for i in range(1200):
		changes += 1 if aq.feed(20.0 * Auto._cost(Auto.STEPS[aq.step]), 1.0 / 60.0) else 0
	check("se rallenta scende finche' sta nei tempi, e li' resta", aq.step == 2 and changes == 2, "gradino %d, %d cambi" % [aq.step, changes])
	for i in range(1500):
		changes += 1 if aq.feed(8.0 * Auto._cost(Auto.STEPS[aq.step]), 1.0 / 60.0) else 0
	check("tornata veloce, risale fino in cima senza andare e venire", aq.step == 0 and changes == 4, "gradino %d, %d cambi" % [aq.step, changes])
	for i in range(3000):   # una scheda tre volte piu' lenta
		aq.feed(44.0 * Auto.cost_at(aq.step), 1.0 / 60.0)
	check("con una scheda tre volte piu' lenta arriva al gradino leggero e ci resta", aq.step == Auto.STEPS.size() - 1, str(aq.step))
	aq.step = 0
	main.add_child(aq)
	var lights: Array = main.find_children("*", "OmniLight3D", true, false)
	Settings.set_value("quality", "min")
	aq._process(0.016)
	check("Minima: niente ombre ne' luci puntiformi, meta' risoluzione", aq.lean and not main._sun.shadow_enabled and lights.all(func(l: Node) -> bool: return l.light_cull_mask == 0) and is_equal_approx(root.scaling_3d_scale, 0.5))
	Settings.set_value("quality", "low")
	aq._process(0.016)
	check("tornando a Bassa si riaccendono", not aq.lean and main._sun.shadow_enabled and lights.all(func(l: Node) -> bool: return l.light_cull_mask != 0))
	main.remove_child(aq)
	aq.free()
	Settings.set_value("quality", "ultra")
	check("Ultra: piu' risoluzione e bordi lisci", root.scaling_3d_scale > 1.2 and root.msaa_3d == Viewport.MSAA_4X, "%s %s" % [root.scaling_3d_scale, root.msaa_3d])
	Settings.set_value("quality", "high")
	check("da Ultra ad Alta torna tutto com'era", is_equal_approx(root.scaling_3d_scale, 1.0) and root.msaa_3d == Viewport.MSAA_DISABLED, "%s %s" % [root.scaling_3d_scale, root.msaa_3d])
	pm._options.quality_btn.pressed.emit()
	check("il pulsante passa a Media e abbassa la risoluzione 3D", Settings.get_value("quality") == "medium" and is_equal_approx(root.scaling_3d_scale, 0.8), str(root.scaling_3d_scale))
	Settings.set_value("quality", "high")
	check("tornando ad Alta e' piena", root.scaling_3d_scale == 1.0)
	print("=== DIFFICOLTA' ===")
	p.state = p.State.MOVE
	p._invuln_time = 0.0
	p.hp = p.max_hp
	p.take_damage(2, p.global_position + Vector3(1, 0, 0))
	check("Normale: un colpo da 2 toglie 2 cuori", p.hp == p.max_hp - 2, str(p.hp))
	Settings.set_value("difficulty", "easy")
	p.state = p.State.MOVE
	p._invuln_time = 0.0
	p.hp = p.max_hp
	p.take_damage(2, p.global_position + Vector3(1, 0, 0))
	check("Facile: lo stesso colpo ne toglie 1", p.hp == p.max_hp - 1, str(p.hp))
	p.state = p.State.MOVE
	p._invuln_time = 0.0
	p.hp = 1
	p.take_damage(1, p.global_position + Vector3(1, 0, 0))
	check("Facile non rende immortali: l'ultimo cuore si perde", p.hp == 0)
	check("Facile: nemici piu' fragili (3->2, 6->4, 10->7)", Settings.enemy_hp(3) == 2 and Settings.enemy_hp(6) == 4 and Settings.enemy_hp(10) == 7 and Settings.enemy_hp(2) == 2)
	var g: CharacterBody3D = main.enemies[0]
	g.reset()
	check("un nemico reimpostato al santuario prende i PV della difficolta'", g.max_hp == 2 and g.hp == 2, str(g.max_hp))
	Settings.set_value("difficulty", "hard")
	check("Difficile: nemici piu' resistenti (3->5, 6->9, 10->15)", Settings.enemy_hp(3) == 5 and Settings.enemy_hp(6) == 9 and Settings.enemy_hp(10) == 15)
	g.reset()
	check("e il guardiano ora ne ha 5", g.max_hp == 5)
	p.state = p.State.MOVE
	p._invuln_time = 0.0
	p.hp = p.max_hp
	p.take_damage(2, p.global_position + Vector3(1, 0, 0))
	check("Difficile: i colpi non sono piu' forti (2 cuori)", p.hp == p.max_hp - 2)
	Settings.set_value("difficulty", "normal")
	g.reset()
	check("tornando a Normale: 3 PV", g.max_hp == 3)

	main.queue_free()
	await process_frame

	print("=== OPZIONI DAL MENU INIZIALE ===")
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	check("il menu ha il pulsante Opzioni", menu._options_btn != null and menu._options_btn.visible)
	menu._options_btn.pressed.emit()
	await process_frame
	check("apre il pannello e nasconde i pulsanti", menu._options.visible and not menu._box.visible)
	var ev := InputEventAction.new()
	ev.action = &"ui_cancel"
	ev.pressed = true
	menu._unhandled_input(ev)
	await process_frame
	check("Esc lo chiude e riporta ai pulsanti", not menu._options.visible and menu._box.visible)
	menu.queue_free()
	await process_frame

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	load("res://scripts/safe_file.gd").remove(path)
	quit(fails)
