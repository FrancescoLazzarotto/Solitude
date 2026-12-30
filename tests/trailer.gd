extends SceneTree
## Strumento: le riprese del trailer. Il gioco vero, guidato dal bot, un'inquadratura dopo l'altra; il montaggio (titoli,
## musica, dissolvenze) lo fa tools/make_trailer.py, che lancia anche questo script:
##   godot --path . --resolution 1920x1080 --fixed-fps 60 --write-movie riprese.avi --script tests/trailer.gd -- --carto-test [--shots=a,b]
## Stampa "CLIP nome primo_fotogramma ultimo_fotogramma".

const Bot := preload("res://tests/bot.gd")

var main: Node
var p: CharacterBody3D
var bot: RefCounted
var frame := 0


func step() -> void:
	await physics_frame
	Engine.time_scale = 1.0


func grant(ks: Array, instant := true) -> void:
	for k: String in ks:
		main.grant_key(k, instant)


func put(at: Vector3) -> void:
	bot.release_all()
	p.teleport_to(at)
	p.heal_full()
	main._snap_camera()


func near(at: Vector3, r: float) -> Array:
	return main.enemies.filter(func(e: Node3D) -> bool: return e.alive and e.global_position.distance_to(at) < r)


## Nelle passeggiate i nemici restano fermi al loro posto.
func calm(on: bool) -> void:
	for e: Node3D in main.enemies:
		if on and e.alive:
			e.reset()
		e.set_physics_process(not on)


## Cammina lungo i punti dati, a passo di gioco.
func walk(points: Array, secs: float) -> void:
	var i := 0
	for f in range(int(secs * 60.0)):
		await step()
		bot.release_all()
		if i < points.size():
			var to: Vector3 = points[i] - p.global_position
			to.y = 0.0
			if to.length() < 0.35:
				i += 1
			else:
				bot.steer(to.normalized())
	bot.release_all()


func fight(foes: Array, secs: float) -> void:
	for f in range(int(secs * 60.0)):
		await step()
		p.hp = p.max_hp   # nel trailer non si muore
		bot.act(foes)
	bot.release_all()
	Input.action_release("attack")


func clip(name: String, action: Callable) -> void:
	var a := Engine.get_process_frames()
	await action.call()
	print("CLIP %s %d %d" % [name, a, Engine.get_process_frames()])


func _initialize() -> void:
	var only: PackedStringArray = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			only = a.get_slice("=", 1).split(",")
	seed(12)
	main = load("res://scenes/main.tscn").instantiate()
	main.scenes_auto = false
	root.add_child(main)
	print("MISURA finestra %s, immagine %s" % [DisplayServer.window_get_size(), root.get_texture().get_size()])
	for i in range(90):
		await step()
	p = main.player
	p.max_hp = 20
	p.max_stamina = 400.0
	bot = Bot.new(self, main, 3)
	bot.set_skill("bravo")
	main.hud.visible = false
	main.camera.fov *= 0.82   # un filo piu' vicino: in un video piccolo il robot deve leggersi
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)   # la musica si aggiunge al montaggio
	var shots := {
		"cortile": [Vector3(1.5, 0.05, 7.8), [], func() -> void: await walk([Vector3(3.0, 0, 4.0), Vector3(2.4, 0, -1.0), Vector3(0.5, 0, -5.0)], 5.0)],
		"ponte": [Vector3(0.0, 2.05, -9.0), ["lever"], func() -> void:
			grant(["lantern"], false)
			await walk([], 1.2)
			await walk([Vector3(0, 2, -17)], 3.3)],
		"archivio": [Vector3(3.0, 0.05, -24.0), ["cog"], func() -> void: await fight(near(Vector3(-1, 0, -28.5), 6.0).filter(func(e: Node3D) -> bool: return e.kind != "warden"), 6.0)],
		"serra": [Vector3(12.0, 0.05, 4.8), ["ember"], func() -> void: await walk([Vector3(18, 0, 4.9), Vector3(18.4, 0, 8.4)], 4.0)],
		"osservatorio": [Vector3(-18.0, 0.05, -12.0), ["sigil", "lens"], func() -> void: await walk([Vector3(-18, 0, -18.5), Vector3(-22.5, 0, -20.5)], 4.0)],
		"cisterna": [Vector3(-12.5, 0.05, 4.0), [], func() -> void: await walk([Vector3(-19, 0, 4), Vector3(-21, 0, 1)], 3.5)],
		"piazza": [Vector3(-5.0, 0.05, 47.5), ["core", "s_water"], func() -> void: await walk([Vector3(-1.5, 0, 43.0), Vector3(3.5, 0, 42.0)], 4.0)],
		"acqua": [Vector3(-17.0, 0.05, 45.0), [], func() -> void:
			await walk([], 0.5)
			grant(["w1"], false)
			await walk([], 3.5)],
		"luce": [Vector3(21.0, 0.05, 43.5), [], func() -> void:
			await walk([], 0.6)
			grant(["light"], false)
			await walk([], 3.0)],
		"margine": [Vector3(7.0, 0.05, 80.0), ["margin"], func() -> void:
			await walk([], 0.4)
			grant(["st1"], false)
			await walk([Vector3(2, 0, 82)], 3.4)],
		"porto": [Vector3(0.0, 0.05, 155.0), ["atlas"], func() -> void: await walk([Vector3(0, 0, 164.5), Vector3(2.6, 0, 167), Vector3(3.2, 0, 173)], 5.0)],
		"mulino": [Vector3(18.0, 0.05, 172.5), [], func() -> void: await walk([Vector3(20.5, 0, 176.5), Vector3(22, 0, 179)], 3.5)],
		"saline": [Vector3(-17.0, 0.05, 188.0), [], func() -> void: await walk([Vector3(-18, 0, 192), Vector3(-20, 0, 194)], 3.5)],
		"barile": [Vector3(-18.0, 0.05, 210.0), [], func() -> void:
			var crabs: Array = main.enemies.filter(func(e: Node3D) -> bool: return e.alive and e.kind == "crab" and e.global_position.distance_to(Vector3(-21, 0, 210)) < 7.0)
			for i in range(crabs.size()):
				crabs[i].global_position = Vector3(-24.3, 0.05, 209.4 + 1.5 * i)
			for e: Node3D in crabs:
				e.set_physics_process(true)
				e.unfold()
			await walk([Vector3(-19.8, 0, 210)], 0.95)
			bot.steer(Vector3(-1, 0, 0))
			await step()
			Input.action_press("attack")
			await step()
			await step()
			bot.release_all()
			Input.action_release("attack")
			await walk([], 0.8)
			await fight(crabs, 3.0)],
	}
	for b: Array in [["custode", "warden", Vector3(2, 0.05, -29.5)], ["faro", "beacon", Vector3(20.6, 0.05, 61.5)], ["zero", "zero", Vector3(21.5, 0.05, 68.5)], ["cervo", "stag", Vector3(-20, 0.05, 149.5)],
			["regina", "queen", Vector3(-20, 0.05, 226.2)], ["capitano", "captain", Vector3(20, 0.05, 219.0)], ["bianco", "blank", Vector3(0, 0.05, 204.5)]]:
		shots[b[0]] = [b[2], [], func() -> void: await fight(main.enemies.filter(func(e: Node3D) -> bool: return e.kind == b[1]), 7.0)]
	for id: String in shots:
		if not only.is_empty() and id not in only:
			continue
		var s: Array = shots[id]
		grant(s[1])
		calm(id not in ["archivio", "custode", "faro", "zero", "cervo", "regina", "capitano", "bianco"])
		put(s[0])
		for g: String in ["projectiles", "shockwaves", "bombs", "spikes"]:
			for n: Node in get_nodes_in_group(g):
				n.queue_free()
		for i in range(50):   # polvere, luci e tinte si assestano
			await step()
			p.hp = p.max_hp
		await clip(id, s[2])
	main.free()
	var menu: Control = load("res://scenes/menu.tscn").instantiate()   # il pianeta del titolo, senza le voci
	root.add_child(menu)
	for c: Node in menu.get_children():
		if c != menu._world and c.get_script() == null:
			(c as CanvasItem).visible = false
	for i in range(30):
		await process_frame
	await clip("titolo", func() -> void:
		for i in range(420):
			await process_frame)
	quit()
