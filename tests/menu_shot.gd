extends SceneTree
## Strumento: schermata del menu iniziale. godot --path . --script tests/menu_shot.gd -- --carto-test --out=<cartella>
func _initialize() -> void:
	var out := "."
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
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
	quit(0)
