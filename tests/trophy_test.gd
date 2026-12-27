extends SceneTree
## Obiettivi, statistiche, profilo e Partita+. La sfida vera e propria la gioca rush_test.gd.
## Va lanciato con `-- --carto-test --carto-savetest`.

const Profile := preload("res://scripts/profile.gd")
const Settings := preload("res://scripts/settings.gd")
const SaveGame := preload("res://scripts/save_game.gd")

var fails := 0


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func state(over := {}) -> Dictionary:
	var s := {"keys": [], "flags": [], "notes": Vector2i(0, 46), "chests": Vector2i(0, 39), "quests": Vector2i(0, 11), "walls": Vector2i(0, 3),
		"map": 0, "parries": 0, "kills": 0, "clean": false, "deaths": 0, "time": 0.0, "plus": 0}
	s.merge(over, true)
	return s


func open_game() -> Node:
	var g: Node = load("res://scenes/main.tscn").instantiate()
	g.scenes_auto = false
	root.add_child(g)
	for i in range(4):
		await physics_frame
	return g


func _initialize() -> void:
	for i in range(1, 4):
		SaveGame.delete(i)
	SaveGame.slot = 1
	if FileAccess.file_exists(Profile.path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path()))
	Profile.data = {}

	print("=== REGOLE ===")
	check("partita vuota: nessun obiettivo", Profile.earned(state()).is_empty())
	check("arrivare in fondo di corsa e senza cadere", Profile.earned(state({"flags": ["end_leave"], "time": 5000.0})) == (["end_leave", "steady", "swift"] as Array[String]), str(Profile.earned(state({"flags": ["end_leave"], "time": 5000.0}))))
	check("quattro cadute e tre ore non bastano", Profile.earned(state({"flags": ["end_share"], "time": 11000.0, "deaths": 4})) == (["end_share"] as Array[String]))
	check("tutto trovato", ["pages", "chests", "quests", "walls", "map"].all(func(x: String) -> bool: return x in Profile.earned(state({"notes": Vector2i(46, 46), "chests": Vector2i(39, 39), "quests": Vector2i(11, 11), "walls": Vector2i(3, 3), "map": 97}))))
	var ids := Profile.TROPHIES.map(func(t: Array) -> String: return t[0])
	var everything := Profile.earned(state({"keys": ["lantern", "warden", "core", "tower", "double", "quill", "page", "names", "blank"], "flags": ["end_finish", "end_leave", "end_share"], "notes": Vector2i(1, 1),
		"chests": Vector2i(1, 1), "quests": Vector2i(1, 1), "walls": Vector2i(1, 1), "map": 100, "parries": 30, "kills": 200, "clean": true, "time": 1.0, "plus": 1}))
	check("ogni obiettivo si puo' raggiungere (gli ultimi due sono della sfida)", ids.filter(func(x: String) -> bool: return x not in everything) == ["rush", "rush_clean"], str(ids.size()))
	var seen := {}
	for t: Array in Profile.TROPHIES:
		seen[t[0]] = true
		seen["T" + t[1]] = true
	check("nessun doppione", seen.size() == Profile.TROPHIES.size() * 2)

	print("=== PROFILO ===")
	check("sbloccare vale una volta sola", Profile.unlock("lantern") and not Profile.unlock("lantern"))
	check("si tiene il tempo migliore", Profile.record_time("dam", 40.0) and not Profile.record_time("dam", 55.0) and Profile.record_time("dam", 31.0) and Profile.data["times"]["dam"] == 31.0)
	Profile.data = {}
	check("resta su disco", Profile.has("lantern") and Profile.data["times"]["dam"] == 31.0)
	var bad := Profile.sanitize({"trophies": {"lantern": "ieri", "boh": 3, "core": 5}, "bosses": [1], "times": {"all": -4, "dam": NAN, "queen": 60}})
	check("un profilo manomesso viene ripulito", bad == {"trophies": {"core": 5.0}, "bosses": {}, "times": {"queen": 60.0}}, str(bad))

	print("=== IN PARTITA ===")
	var g := await open_game()
	g.kills = 199
	var weak: CharacterBody3D = g.enemies[0]
	weak.defeated.emit()
	g.open_chest("lantern")
	check("il conto dei nemici sblocca l'obiettivo al salvataggio", g.kills == 200 and Profile.has("kills"))
	check("compare il cartellino", g.hud._trophy_card != null and g.hud._trophy_card.visible)
	check("la lanterna era gia' sbloccata: non si annuncia due volte", not g.hud._trophy_queue.has("lantern"))
	var warden: CharacterBody3D = g.boss_of("warden")
	warden.state = warden.State.CHASE
	g._update_boss_bar()
	g.player._invuln_time = 0.0
	g.player.take_damage(1, Vector3.ZERO)
	warden.defeated.emit()
	check("un guardiano battuto prendendo un colpo non e' 'senza una piega'", not g.clean_win and Profile.data["bosses"].has("warden"))
	var dam: CharacterBody3D = g.boss_of("dam")
	dam.state = dam.State.CHASE
	warden.vanish()
	g._update_boss_bar()
	dam.defeated.emit()
	check("... senza prenderne, si'", g.clean_win and Profile.has("clean"))
	g.player.parries = 12
	g._autosave()
	var saved := SaveGame.read()
	check("le statistiche si salvano", saved["kills"] == g.kills and saved["parries"] == 12 and saved["clean"] == true, str(g.kills))
	check("le statistiche si leggono in pausa", g.stats_text().contains("Colpi parati 12"), g.stats_text())
	g.pause_menu.open()
	g.pause_menu._show_trophies()
	check("dalla pausa si vedono obiettivi e partita", g.pause_menu._trophies.visible and g.pause_menu._trophies.list.text.contains("Questa partita") and g.pause_menu._trophies.list.text.contains("Segreto"))
	g.pause_menu.close()
	g.queue_free()
	await physics_frame

	print("=== PARTITA+ ===")
	SaveGame.write({"checkpoint": "isle_beyond", "max_hp": 22, "max_stamina": 505, "max_flasks": 13, "max_bombs": 15, "flags": ["end_leave"], "keys": ["lantern"]})
	SaveGame.begin_plus(1)
	g = await open_game()
	check("si riparte dal cortile, senza chiavi, con un tetto ai potenziamenti", g.plus == 1 and g.keys.is_empty() and g.player.max_hp == 12 and g.player.max_stamina == 260.0 and g.player.max_flasks == 7 and g.player.max_bombs == 8, "%d %d %d" % [g.player.max_hp, g.player.max_flasks, g.player.max_bombs])
	var base := int(g.enemies[0]._cfg["hp"])
	check("nemici piu' duri", g.enemies[0].max_hp == int(ceil(base * 1.35)), "%d -> %d" % [base, g.enemies[0].max_hp])
	g._autosave()
	check("il livello resta nel salvataggio", SaveGame.read()["plus"] == 1)
	g.queue_free()
	await physics_frame
	SaveGame.delete()
	g = await open_game()
	check("una partita nuova torna normale", g.plus == 0 and g.enemies[0].max_hp == base)
	g.queue_free()
	Profile.data = {}
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Profile.path()))
	print("\nRISULTATO: %s" % ("TUTTO OK" if fails == 0 else "%d FALLITI" % fails))
	quit(0 if fails == 0 else 1)
