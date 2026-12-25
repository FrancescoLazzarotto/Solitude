extends SceneTree
## Menu iniziale: Continua compare solo con un salvataggio; Nuova partita chiede conferma e poi lo cancella.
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
	SaveGame.delete()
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
	m._new.grab_focus()
	await phys(2)
	m._new.pressed.emit()
	check("'Nuova partita' ora chiede conferma", requests.is_empty() and m._new.text.begins_with("Cancellare") and not SaveGame.read().is_empty())
	m._continue.grab_focus()
	await phys(2)
	check("spostarsi altrove annulla la richiesta", m._new.text == "Nuova partita" and not m._confirming)
	m._new.pressed.emit()
	m._new.pressed.emit()
	check("il secondo invio cancella il salvataggio e avvia una partita nuova", requests == [true] and SaveGame.read().is_empty(), str(requests))
	m.queue_free()
	await phys(2)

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
