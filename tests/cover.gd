extends SceneTree
## Strumento: il pianeta col robot, senza sfondo, nei formati delle copertine. Il cielo e il titolo li mette tools/make_covers.py.
##   godot --path . --script tests/cover.gd -- --carto-test --out=<cartella>

## nome: [misura, campo visivo, spostamento orizzontale, verticale, giro del pianeta]
const SHAPES := {
	"orizzontale": [Vector2i(1840, 860), 22.0, -1.75, 0.55, 0.22],
	"principale": [Vector2i(1848, 1059), 25.0, -1.9, 0.3, 0.22],
	"verticale": [Vector2i(1200, 1800), 34.0, 0.0, 1.55, 0.22],
	"larga": [Vector2i(3840, 1240), 22.0, 0.0, 1.35, 0.22],
}


func _initialize() -> void:
	var out := "."
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	await process_frame
	var planet: GDScript = load("res://scripts/menu_world.gd")   # non preload: dipende dagli autoload
	for id: String in SHAPES:
		var s: Array = SHAPES[id]
		var world: SubViewportContainer = planet.new()
		world.stretch = false
		root.add_child(world)
		world.stretch = false
		await process_frame
		world._view.size = s[0]
		world._view.msaa_3d = Viewport.MSAA_8X
		world._view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var cam: Camera3D = world._view.get_camera_3d()
		cam.fov = s[1]
		cam.h_offset = s[2]
		cam.v_offset = s[3]
		world._robot._visual.rotation.y = deg_to_rad(-128.0)   # tre quarti: si vede il viso
		world.set_process(false)
		world._t = float(s[4]) / float(planet.SPIN)
		world._process(0.0)
		for i in range(12):
			await process_frame
		RenderingServer.force_draw()
		world._view.get_texture().get_image().save_png("%s/%s.png" % [out, id])
		print("copertina ", id)
		world.free()
	quit()
