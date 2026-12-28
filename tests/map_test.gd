extends SceneTree
## La mappa che si disegna da sola: celle scoperte attorno al robot, salvataggio (anche con dati ostili),
## quote dal modello Rust, apertura/chiusura e convivenza con pausa e taccuino.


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
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(5)
	p = main.player
	for e in main.enemies:
		e.set_physics_process(false)
	var m: CanvasLayer = main.map_view

	print("=== DIMENSIONI E SCOPERTA ===")
	check("la mappa copre il livello (dai solidi)", m.cols >= 39 and m.rows >= 67 and m.cols * m.rows < m.MAX_CELLS, "%dx%d" % [m.cols, m.rows])
	await phys(20)
	var n0: int = m.explored_count()
	check("all'inizio il robot ha scoperto attorno a se'", n0 > 100, str(n0))
	check("la cella sotto il robot e' scoperta", m.explored[m.cell_index(p.global_position)] == 1)
	check("la sala dell'archivio, lontana, no", m.explored[m.cell_index(Vector3(2, 0, -30))] == 0)
	check("scoprire e' idempotente", not m.mark(p.global_position) and m.explored_count() == n0)
	check("il raggio e' rispettato (un punto a 10 m non viene scoperto)", m.explored[m.cell_index(p.global_position + Vector3(10, 0, 0))] == 0)
	check("fuori dalla mappa: niente", m.cell_index(Vector3(500, 0, 500)) == -1 and not m.mark(Vector3(500, 0, 500)))
	p.teleport_to(Vector3(2, 0.05, -30))
	await phys(20)
	check("camminando altrove si scopre altro", m.explored[m.cell_index(Vector3(2, 0, -30))] == 1 and m.explored_count() > n0)

	print("=== SALVATAGGIO ===")
	var s: String = m.serialize()
	check("si serializza in una stringa", s.length() > 20)
	var before: PackedByteArray = m.explored.duplicate()
	m.clear()
	check("clear svuota", m.explored_count() == 0)
	m.deserialize(s)
	check("e si ripristina identica", m.explored == before)
	check("il salvataggio del gioco la contiene", str(main.get_save_data()["explored"]) == s)
	m.deserialize(12345)
	m.deserialize(null)
	m.deserialize([1, 2])
	m.deserialize("###non base64###")
	m.deserialize("AAA")
	m.deserialize("AAAA")
	m.deserialize("x".repeat(60000))
	check("dati ostili o della lunghezza sbagliata non cambiano nulla e non fanno crashare", m.explored == before)
	main.apply_save_data({"explored": 7})
	main.apply_save_data({"explored": ["a"]})
	check("apply_save_data tollera un campo del tipo sbagliato", m.explored == before)
	m.clear()
	main.apply_save_data({"explored": s})
	check("apply_save_data ripristina le celle", m.explored == before)

	print("=== QUOTE (dal modello Rust) ===")
	m.compute_heights()
	check("la pianura del cortile e' a quota 0", absf(m.height_at(Vector3(0.5, 0, 3.5))) < 0.05, str(m.height_at(Vector3(0.5, 0, 3.5))))
	check("l'altopiano e' a quota 2", absf(m.height_at(Vector3(-2.5, 0, -10.5)) - 2.0) < 0.05)
	check("un muro e' alto", m.height_at(Vector3(-10.25, 0, -3.5)) > 3.0)
	check("fuori dal livello (il vuoto) non c'e' quota", is_nan(m.height_at(Vector3(-8, 0, -14))) or m.height_at(Vector3(-8, 0, -14)) < -3.0)
	check("la percentuale esplorata e' ragionevole (0..100)", m.percent() > 0 and m.percent() < 100, str(m.percent()))
	var bridge_pt := Vector3(0.0, 0, -13.5)
	var hb: float = m.height_at(bridge_pt)
	check("il ponte invisibile non c'e' sulla mappa senza la lanterna", is_nan(hb) or hb < 0.5, str(hb))
	main.grant_key("lantern", true)
	m.compute_heights()
	check("con la lanterna il ponte compare (quota 2)", absf(m.height_at(bridge_pt) - 2.0) < 0.05, str(m.height_at(bridge_pt)))

	print("=== APERTURA ===")
	var changed := [0]
	m.opened.connect(func() -> void: changed[0] += 1)
	m.open()
	check("M apre la mappa e ferma il gioco", m.visible and paused and changed[0] == 1)
	m._canvas.queue_redraw()
	await process_frame
	m.open()
	check("aprirla due volte non fa nulla", changed[0] == 1)
	var ev := InputEventAction.new()
	ev.action = &"ui_cancel"
	ev.pressed = true
	m._input(ev)
	check("Esc la chiude e riparte", not m.visible and not paused)
	await phys(2)
	main.pause_menu.open()
	m.open()
	check("con la pausa aperta la mappa non si apre", not m.visible)
	main.pause_menu.close()
	await phys(2)
	m.open()
	main.pause_menu.can_open.call()
	check("con la mappa aperta la pausa non puo' aprirsi", not bool(main.pause_menu.can_open.call()))
	main.notebook.open()
	check("e nemmeno il taccuino", not main.notebook.visible)
	m.close()
	await phys(2)
	check("azione toggle_map mappata (tasto M e Back del pad)", InputMap.has_action(&"toggle_map"))
	check("segnaposto: santuari, forzieri e personaggi", main._map_markers().size() == 22 + 43 + main._npcs.size())

	print("=== NOVITA' E PROMEMORIA ===")
	main.player.teleport_to(Vector3(-6, 0.05, 4))
	main.grant_key("sigil")
	check("un cancello aperto sotto gli occhi non si segna", not main._news.has("porta:cistern"))
	main.grant_key("wr1")
	check("un ponte aperto lontano resta segnato", main._news.has("ponte:isle_wr1") and main._map_markers().any(func(q: Dictionary) -> bool: return q["kind"] == "news"))
	var kept: Array = main.get_save_data()["news"]
	main._news.clear()
	main.apply_save_data({"news": kept + [3, "porta:boh", "x"]})
	check("resta anche dopo aver ripreso la partita (e scarta cio' che non esiste)", main._news.keys() == kept)
	main.player.teleport_to(main._news["ponte:isle_wr1"] + Vector3(2, 0.3, 0))
	main._update_news(0.5)
	check("passandoci si spegne", not main._news.has("ponte:isle_wr1"))
	for e in main.enemies:
		e.set_physics_process(false)
		e.reset()
	main.hud._toast_until_ms = 0
	main._update_news(main.LOST_AFTER + 1.0)
	check("dopo dieci minuti senza novita' ricorda il prossimo passo", main.hud.toast_active() and main._idle == 0.0)

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
