extends SceneTree
## Calcola prati, coste, edera e ombre di contatto e li salva in levels/dress.bin (vedi scripts/isle_art.gd);
## compone muri e arredi e li salva in levels/meshes.bin (vedi scripts/mesh_bake.gd).
## Da rifare quando cambiano levels/slice.json, levels/story.json isle_art.gd (VERSION), furniture.gd, mesh_kit.gd o level_art.gd:
##   godot --headless --path . --script tools/bake_dress.gd -- --carto-test

func _initialize() -> void:
	var MeshBake: GDScript = load("res://scripts/mesh_bake.gd")
	MeshBake.ignore = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._compute_dress()
	print("dress.bin: ", "salvato" if main._isle_art.save_baked() else "ERRORE", ", gruppi ", main._isle_art.data["groups"].size())
	print("meshes.bin: ", "salvato" if MeshBake.save() else "ERRORE", ", mesh ", MeshBake.made.size())
	quit()
