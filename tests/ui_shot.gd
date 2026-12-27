extends SceneTree
## Strumento: schermate delle finestre di gioco (messaggio, dialogo, taccuino, mappa, pausa, finale).
## godot --path . --script tests/ui_shot.gd -- --carto-test --out=<cartella> [--carto-lang=en] [--text=1.4]
const Settings := preload("res://scripts/settings.gd")
var out := "."

func shot(name: String, frames := 30) -> void:
	for i in range(frames):
		await process_frame
	root.get_texture().get_image().save_png(out + "/ui_%s.png" % name)

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--text="):
			Settings.set_value("ui_scale", float(a.substr(7)))
	var g: Node = load("res://scenes/main.tscn").instantiate()
	g.scenes_auto = false
	root.add_child(g)
	for i in range(30):
		await process_frame
	for n: Dictionary in g._props["notes"].slice(0, 6):
		g.notes_found.append(str(n["id"]))
	g.notebook.set_pages(g._props["notes"].slice(0, 6))
	for q: Dictionary in g._quests.slice(0, 3):
		g.flags.append(str(q["start"]))
	g._refresh_quests()
	await shot("messaggio")
	g.talk_to("cz_conta")
	g.dialogue.advance()
	await shot("dialogo")
	while g.dialogue.is_open() and not g.dialogue.choosing():
		g.dialogue.advance()
	if g.dialogue.choosing():
		g.dialogue.choose(0)
	while g.dialogue.is_open():
		g.dialogue.advance()
	g.notebook.open()
	await shot("taccuino")
	g.notebook.close()
	for i in range(g.map_view.explored.size()):
		g.map_view.explored[i] = 1
	g.map_view.open()
	await shot("mappa")
	g.map_view.close()
	g.hud.show_trophies(["warden"])
	await shot("cartellino", 40)
	g.pause_menu.open()
	await shot("pausa")
	g.pause_menu._show_options()
	await shot("opzioni")
	g.pause_menu._options._show_access(true)
	await shot("accessibilita")
	g.pause_menu.close()
	g.hud.fade(1.0, 0.1)
	g.hud.show_ending(g.ending_text(true, g.ending_summary(), "share", true), g.map_view, Rect2(), "share")
	await shot("finale", 260)
	quit(0)
