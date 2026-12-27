extends SceneTree
## Strumento: schermata del menu iniziale. godot --path . --script tests/menu_shot.gd -- --carto-test --out=<cartella>
func _initialize() -> void:
	var out := "."
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	const SaveGame := preload("res://scripts/save_game.gd")
	SaveGame.slot = 1
	SaveGame.write({"checkpoint": "isle_beyond", "play_time": 17805.0, "chests_opened": ["a", "b", "c"], "notes": ["b", "c"], "flags": ["end_leave"]})
	SaveGame.slot = 2
	SaveGame.write({"checkpoint": "city_plaza", "play_time": 6805.0, "chests_opened": ["a"], "notes": ["b", "c"]})
	var m: Control = load("res://scenes/menu.tscn").instantiate()
	root.add_child(m)
	for i in range(90):
		await process_frame
	root.get_texture().get_image().save_png(out + "/menu.png")
	m._show_options()   # anche il pannello delle opzioni
	for i in range(20):
		await process_frame
	root.get_texture().get_image().save_png(out + "/menu_opzioni.png")
	m._options._show_controls(true)   # e quello dei comandi
	m._options._start_capture("roll")
	for i in range(10):
		await process_frame
	root.get_texture().get_image().save_png(out + "/menu_comandi.png")
	m._options._show_controls(false)
	m._close_panel()
	for p: Array in [["partite", m._slots, m._slots_btn], ["crediti", m._credits, m._credits_btn]]:
		m._open_panel(p[1], p[2])
		for i in range(20):
			await process_frame
		root.get_texture().get_image().save_png(out + "/menu_%s.png" % p[0])
		m._close_panel()
	SaveGame.delete(1)
	SaveGame.delete(2)
	quit(0)
