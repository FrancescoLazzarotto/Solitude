extends SceneTree
## Calcola prati, coste, edera e ombre di contatto e li salva in levels/dress.bin (vedi scripts/isle_art.gd).
## Da rifare quando cambiano levels/slice.json, levels/story.json o isle_art.gd (VERSION):
##   godot --headless --path . --script tools/bake_dress.gd -- --carto-test

func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._compute_dress()
	print("dress.bin: ", "salvato" if main._isle_art.save_baked() else "ERRORE", ", gruppi ", main._isle_art.data["groups"].size())
	quit()
