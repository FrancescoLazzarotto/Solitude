extends SceneTree
## Strumento (non un test): primi piani del robot e dei nemici, e il robot dietro un muro.
## Uso (con finestra): godot --path . --script tests/closeup.gd -- --carto-test --carto-no-audio --out=<cartella>

var main: Node
var out := "."


func _shot(name: String, frames := 6) -> void:
	for i in range(frames):
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in range(10):
		await process_frame
	var p: CharacterBody3D = main.player
	main.hud.visible = false
	for k in ["lantern", "sigil", "lens"]:
		main.grant_key(k, true)
	# Un campione per tipo, in fila e rivolto verso la camera, nel cortile.
	var seen := {}
	var x := -5.0
	for e in main.enemies:
		e.set_physics_process(false)
		if seen.has(e.kind):
			continue
		seen[e.kind] = true
		e.global_position = Vector3(x * 0.72, 0.05, -1.0 - x * 0.72)
		e._visual.rotation.y = deg_to_rad(205.0)
		e._model.visible = true
		e.reset_physics_interpolation()
		x += 2.5
	p.teleport_to(Vector3(1.5, 0.05, 2.0))
	main._snap_camera()
	main.camera.fov = 24.0
	await _shot("nemici", 20)
	main.camera.fov = 11.0
	p.facing = Vector3(1, 0, 1).normalized()
	Input.action_press("move_down")
	for i in range(3):
		await _shot("passo_%d" % i, 7)
	Input.action_release("move_down")
	main.camera.fov = 20.0
	for n in range(2):
		p._start_attack()
		await _shot("fendente_%d" % n, 7)
		for i in range(30):
			await process_frame
	main.camera.fov = 38.0
	p.teleport_to(Vector3(-18.0, 0.05, -15.0))
	main._snap_camera()
	await _shot("dietro_il_muro", 20)
	# I tre personaggi e la finestra di dialogo.
	main.hud.visible = true
	for id: String in main._npcs:
		main.camera.fov = 16.0
		p.teleport_to(main._npcs[id]["node"].global_position + Vector3(1.0, 0.05, 0.9))
		main._snap_camera()
		await _shot("npc_" + id, 40)
		main.camera.fov = 38.0
		main.talk_to(id)
		await _shot("dialogo_" + id, 150)
		main.dialogue.close()
	quit(0)
