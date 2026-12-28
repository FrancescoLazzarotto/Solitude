extends SceneTree
## La demo: il primo atto intero, poi la porta della citta' non si apre e, esaminandola col nucleo, si finisce.
## La partita salvata deve continuare nel gioco completo. Va lanciato con --carto-demo.

var fails := 0


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.scenes_auto = false
	root.add_child(main)
	for i in range(4):
		await physics_frame
	for e in main.enemies:
		e.set_physics_process(false)
	var gate: Dictionary = main._gates["city"]
	(gate["hint_it"] as Node3D).call("interact")
	await process_frame
	check("senza nucleo la porta si guarda e basta", not main.ending_reached)
	for k: String in ["lantern", "lever", "cog", "warden", "ember", "core"]:
		main.grant_key(k)
	for i in range(3):
		await physics_frame
	check("gli altri cancelli si aprono come sempre", (main._gates.values() as Array).any(func(g: Dictionary) -> bool: return g["opened_by"] == "warden" and g["col"].disabled) or not main._gates.values().any(func(g: Dictionary) -> bool: return g["opened_by"] == "warden"))
	check("quello della citta' resta chiuso e si puo' esaminare", not gate["col"].disabled and gate["hint_it"].enabled)
	var step: String = load("res://scripts/objectives.gd").next_step(main.keys, Vector2i.ZERO, Vector2i.ZERO, false)
	check("il prossimo passo porta li'", step.contains("porta a sud"), step)
	(gate["hint_it"] as Node3D).call("interact")
	await create_timer(2.0).timeout
	check("esaminarla chiude la demo", main.ending_reached and main._end_ready and main.hud._ending.visible)
	var d: Dictionary = main.get_save_data()
	check("la partita salvata ha il nucleo", d["keys"].has("core"))
	d["checkpoint"] = "city_plaza"
	main.apply_save_data(d)
	check("una partita del gioco completo riparte dal cortile, non dalla citta'", main.player.global_position.z < 10.0, str(main.player.global_position))
	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
