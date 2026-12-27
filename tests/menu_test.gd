extends SceneTree
## Menu iniziale: Continua compare solo con un salvataggio; Nuova partita non tocca le altre; tre posti con copia di riserva, Partita+ e crediti.
## Va lanciato con `-- --carto-test --carto-savetest` (il runner lo fa da solo).

const SaveGame := preload("res://scripts/save_game.gd")

var fails := 0
var requests: Array = []


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func phys(n: int) -> void:
	for i in range(n):
		await physics_frame


func open_menu() -> Control:
	requests.clear()
	var m: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(m)
	m.start_requested.connect(func(n: bool) -> void: requests.append(n))
	await phys(3)
	return m


func _initialize() -> void:
	print("=== SENZA SALVATAGGIO ===")
	for i in range(1, 4):
		SaveGame.delete(i)
	var m := await open_menu()
	check("'Continua' non c'e'", not m._continue.visible and m._continue.disabled)
	check("il focus parte su 'Nuova partita' (si gioca con la sola tastiera)", m._new.has_focus())
	m._new.pressed.emit()
	check("senza salvataggio 'Nuova partita' parte subito, senza chiedere", requests == [true], str(requests))
	m.queue_free()
	await phys(2)

	print("=== CON SALVATAGGIO ===")
	SaveGame.write({"checkpoint": "shrine", "keys": ["lantern"], "chests_opened": ["lantern"], "max_hp": 4})
	m = await open_menu()
	check("'Continua' compare e ha il focus", m._continue.visible and not m._continue.disabled and m._continue.has_focus())
	m._continue.pressed.emit()
	check("'Continua' avvia la partita senza toccare il file", requests == [false] and not SaveGame.read().is_empty())
	requests.clear()
	m._new.pressed.emit()
	check("'Nuova partita' va nel secondo posto e non tocca il primo", requests == [true] and SaveGame.slot == 2 and not SaveGame.read(1).is_empty(), str(requests))
	m.queue_free()
	await phys(2)

	print("=== TRE POSTI ===")
	check("l'ultima partita giocata e' quella che 'Continua' riprende", SaveGame.latest() == 1)
	SaveGame.slot = 2
	SaveGame.write({"checkpoint": "city_plaza", "keys": ["lantern"], "max_hp": 8, "max_stamina": 150, "max_flasks": 4, "max_bombs": 3, "flags": ["end_leave"]})
	SaveGame.slot = 3
	SaveGame.write({"checkpoint": "hall", "keys": ["lantern"]})
	check("tre partite diverse, l'ultima scritta e' la terza", SaveGame.used() == [1, 2, 3] and SaveGame.latest() == 3 and SaveGame.read(2)["checkpoint"] == "city_plaza")
	m = await open_menu()
	check("il menu parte dall'ultima", SaveGame.slot == 3 and m._info.text.begins_with("L'Archivio"), m._info.text)
	m._new.pressed.emit()
	await phys(3)
	check("tutti occupati: si apre la scelta, niente si cancella da solo", requests.is_empty() and m._slots.visible and SaveGame.used().size() == 3 and m._slots._hint.text != "")
	var row: Dictionary = m._slots.rows[0]
	(row["erase"] as Button).pressed.emit()
	check("eliminare chiede conferma", SaveGame.used().size() == 3 and row["erase"].text == "Sicuro?")
	m._slots._disarm()
	check("... e ci si puo' ripensare", row["erase"].text == "Elimina" and m._slots._armed == null)
	(row["erase"] as Button).pressed.emit()
	(row["erase"] as Button).pressed.emit()
	check("la seconda pressione libera solo quel posto", SaveGame.used() == [2, 3] and not row["erase"].visible, str(SaveGame.used()))
	check("la Partita+ si offre solo dove si e' arrivati in fondo", m._slots.rows[1]["plus"].visible and not m._slots.rows[2]["plus"].visible)
	(m._slots.rows[1]["plus"] as Button).pressed.emit()
	check("la Partita+ chiede conferma", requests.is_empty() and SaveGame.read(2)["max_hp"] == 8)
	(m._slots.rows[1]["plus"] as Button).pressed.emit()
	var np := SaveGame.read(2)
	check("Partita+: mondo da capo, meta' dei potenziamenti, livello 1", requests == [false] and SaveGame.slot == 2 and np["max_hp"] == 6 and np["max_stamina"] == 120 and np["max_flasks"] == 3 and np["plus"] == 1 and not np.has("keys"), str(np))
	requests.clear()
	(row["main"] as Button).pressed.emit()
	check("un posto vuoto comincia una partita nuova li'", requests == [true] and SaveGame.slot == 1)
	m._close_panel()
	check("chiudendo si torna ai pulsanti", m._box.visible and not m._slots.visible)
	m._credits_btn.pressed.emit()
	await phys(2)
	check("i crediti hanno versione e licenze", m._credits.visible and m._credits.text.text.contains(str(ProjectSettings.get_setting("application/config/version"))) and m._credits.text.text.contains("Permission is hereby granted") and m._credits.text.text.contains("Mozilla"))
	m.queue_free()
	await phys(2)

	print("=== COPIA DI RISERVA ===")
	SaveGame.slot = 3
	SaveGame.write({"checkpoint": "forge", "keys": ["lantern", "cog"]})
	var bf := FileAccess.open(SaveGame.path(), FileAccess.WRITE)
	bf.store_string("{ meta' fil")
	bf.close()
	var back := SaveGame.read()
	check("file rotto: si riparte dalla copia precedente", back.get("checkpoint", "") == "hall" and back.get("restored", false), str(back))
	SaveGame.write({"checkpoint": "forge"})
	check("il file rotto non finisce mai nella copia", SaveGame._parse(SaveGame.path() + ".bak").get("checkpoint", "") == "hall")
	for i in range(1, 4):
		SaveGame.delete(i)
	check("eliminare toglie anche le copie", SaveGame.used().is_empty() and not FileAccess.file_exists(SaveGame.path(3) + ".bak"))
	SaveGame.slot = 1

	print("=== PROGRESSI ILLEGGIBILI ===")
	var f := FileAccess.open(SaveGame.path(), FileAccess.WRITE)
	f.store_string("non e' json")
	f.close()
	m = await open_menu()
	check("un file rotto vale 'nessun salvataggio': niente 'Continua'", not m._continue.visible)
	m.queue_free()

	print("=== DOVE ERI RIMASTO ===")
	var Menu: GDScript = load("res://scripts/menu.gd")
	check("riassume il salvataggio", Menu.save_info({"checkpoint": "city_plaza", "play_time": 7805.0, "chests_opened": ["a"], "notes": ["b", "c"]}) == "La Piazza  ·  2 h 10 min  ·  1 forziere  ·  2 pagine", Menu.save_info({"checkpoint": "city_plaza", "play_time": 7805.0, "chests_opened": ["a"], "notes": ["b", "c"]}))
	check("tollera campi assurdi", Menu.save_info({"checkpoint": 7, "play_time": "x", "notes": 3}) == "Il cortile" and Menu.save_info({}) == "")
	var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/slice.json"))
	check("ogni santuario ha un nome", level["props"]["shrines"].all(func(x: Dictionary) -> bool: return Menu.SHRINE_NAMES.has(x["id"])))

	print("=== SFONDO ===")
	var Bd := load("res://scripts/title_backdrop.gd")
	m = await open_menu()
	var bd: Control = null
	for c in m.get_children():
		if c.get_script() == Bd:
			bd = c
	check("il menu ha lo sfondo animato (fermo nei test)", bd != null and bd.reduced)
	var inside := true
	var moved := false
	for mote: Dictionary in bd._motes:
		for t in [0.0, 13.7, 500.0, 99999.0]:
			var q: Vector2 = Bd.mote_pos(mote, t)
			if q.y < 0.0 or q.y >= 1.0 or q.x < -0.05 or q.x > 1.05 or not is_finite(q.x):
				inside = false
		if Bd.mote_pos(mote, 0.0).distance_to(Bd.mote_pos(mote, 20.0)) > 0.01:
			moved = true
	check("le particelle restano nello schermo per sempre e si muovono", inside and moved and bd._motes.size() == Bd.MOTES)
	m.queue_free()
	await phys(2)
	SaveGame.delete()

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
