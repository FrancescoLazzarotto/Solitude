extends SceneTree
## La sfida dei guardiani: il bot li affronta tutti e dodici, nelle loro stanze. Controlla che ogni duello cominci in un punto
## sensato, che si passi al successivo, che una caduta faccia ricominciare lo stesso duello e che alla fine ci sia un risultato.

const Rush := preload("res://scripts/rush.gd")
const Profile := preload("res://scripts/profile.gd")

var fails := 0
var main: Node
var Bot: GDScript


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func start(foes: Array) -> void:
	Rush.requested = foes
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in range(8):
		await physics_frame


func _initialize() -> void:
	Bot = load("res://tests/bot.gd")
	Profile.data = Profile.sanitize({})
	await start(Profile.BOSSES.duplicate())
	var r: CanvasLayer = main.rush
	check("la sfida parte dal Custode, con l'equipaggiamento fisso", r != null and r.running and r.foes.size() == 12 and r.foes[0] == "warden" and main.player.max_hp == 10 and main.player.hp == 10)
	check("i nemici comuni non ci sono", main.enemies.filter(func(e: Node) -> bool: return e.alive).size() == 1)
	check("niente da usare in giro (forzieri, porte, santuari)", get_nodes_in_group("interactables").all(func(n: Node) -> bool: return not n.enabled))

	print("=== CADERE E SCAPPARE ===")
	var home: Vector3 = r._start
	main.player.teleport_to(home + Vector3(0, 0.1, 30))
	await process_frame
	await process_frame
	check("chi si allontana torna nella stanza", main.player.global_position.distance_to(home) < 1.0)
	main.boss.hp = 1
	main.player.hp = 1
	main.player._invuln_time = 0.0
	main.player.take_damage(9, Vector3.ZERO)
	var guard := 0
	while (main._dying or main.player.is_dead()) and guard < 900:
		await physics_frame
		guard += 1
	check("cadendo si ricomincia lo stesso duello, a vita piena", r.falls == 1 and r.index == 0 and r.running and main.player.hp == 10 and main.boss.alive and main.boss.hp == main.boss.max_hp, "%d/%d" % [main.boss.hp, main.boss.max_hp])

	print("=== DODICI DUELLI ===")
	for i in range(12):
		var kind: String = r.foes[i]
		var foe: CharacterBody3D = main.boss_of(kind)
		check("%s: di fronte, a distanza giusta" % kind, r.index == i and main.player.global_position.distance_to(foe.global_position) > 3.9 and main.player.global_position.distance_to(foe.global_position) < 9.0,
			"%.1f m" % main.player.global_position.distance_to(foe.global_position))
		var tries := 0
		var lost := 0
		var secs := 0.0
		while foe.alive and tries < 4:
			tries += 1
			var bot: RefCounted = Bot.new(self, main, 40 + i * 7 + tries)
			var res: Dictionary = await bot.fight([foe], 150.0)
			lost += res["lost"]
			secs += res["secs"]
			if res["died"]:
				guard = 0
				while (main._dying or main.player.is_dead()) and guard < 900:
					await physics_frame
					guard += 1
		print("   [dati] %-8s %s in %d tentativi, %d cuori persi, %.0f s" % [kind, "battuto" if not foe.alive else "NON battuto (%d/%d)" % [foe.hp, foe.max_hp], tries, lost, secs])
		check("%s si batte" % kind, not foe.alive)
		if foe.alive:   # la prova continua comunque
			foe.vanish()
			foe.defeated.emit()
		guard = 0
		while r.index == i and guard < 1200:
			await physics_frame
			guard += 1
		for k in range(4):
			await physics_frame
	check("in fondo compare il risultato", main.ending_reached and main._end_ready and main.hud._ending.text.begins_with("DODICI SU DODICI"), main.hud._ending.text.replace("\n", " | "))
	check("tempo registrato e obiettivo sbloccato (non quello senza cadute)", Profile.data["times"].has("all") and Profile.has("rush") and not Profile.has("rush_clean"))
	check("la sfida non lascia tracce tra le partite", main.rush != null and preload("res://scripts/save_game.gd").used().is_empty())
	main.queue_free()
	await physics_frame

	print("=== UNO SOLO ===")
	await start(["vane"])
	check("un guardiano solo", main.rush.foes == ["vane"] and main.rush.running and main.boss_of("vane").alive)
	main.boss_of("vane").vanish()
	main.boss_of("vane").defeated.emit()
	guard = 0
	while not main._end_ready and guard < 1200:
		await physics_frame
		guard += 1
	check("risultato col suo nome", main.hud._ending.text.begins_with("La Banderuola"))
	main.queue_free()
	await physics_frame
	await start([])
	check("dopo, una partita normale e' normale", main.rush == null and main.enemies.filter(func(e: Node) -> bool: return e.alive).size() > 50)
	print("\nRISULTATO: %s" % ("TUTTO OK" if fails == 0 else "%d FALLITI" % fails))
	quit(0 if fails == 0 else 1)
