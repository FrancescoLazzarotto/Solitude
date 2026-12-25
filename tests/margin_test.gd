extends SceneTree
## Il Margine: disegni a un tratto (regole e camminata vera), ponti d'inchiostro, macchie, la Gomma e il pavimento
## che cancella, e il terzo finale.

const Bot := preload("res://tests/bot.gd")
const CAMERA_YAW := deg_to_rad(45.0)

var fails := 0
var main: Node
var p: CharacterBody3D
var Stroke: GDScript


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func phys(n: int) -> void:
	for i in range(n):
		await physics_frame
		Engine.time_scale = 1.0


func steer(dir_world: Vector3) -> void:
	var v3 := dir_world.rotated(Vector3.UP, -CAMERA_YAW)
	var v := Vector2(v3.x, v3.z)
	if v.length() > 0.001:
		v = v / maxf(absf(v.x), absf(v.y))
	for a: Array in [["move_right", v.x], ["move_left", -v.x], ["move_down", v.y], ["move_up", -v.y]]:
		if a[1] > 0.0:
			Input.action_press(a[0], a[1])
		else:
			Input.action_release(a[0])


## Cammina davvero (tasti, fisica) fino a un punto. Ritorna false se resta fermo.
func walk_to(to: Vector3) -> bool:
	for i in range(240):
		var d := to - p.global_position
		d.y = 0.0
		if d.length() < 0.2:
			steer(Vector3.ZERO)
			return true
		steer(d)
		await phys(1)
	steer(Vector3.ZERO)
	return false


func of(kind: String) -> CharacterBody3D:
	for e in main.enemies:
		if e.kind == kind:
			return e
	return null


func bridge_solid(id: String) -> bool:
	return not (main._bridges[id]["col"] as CollisionShape3D).disabled


func _initialize() -> void:
	Stroke = load("res://scripts/stroke_puzzle.gd")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(3)
	p = main.player
	for e in main.enemies:
		e.set_physics_process(false)

	print("=== I DISEGNI ===")
	var drawings: Array = main._strokes.filter(func(s: Dictionary) -> bool: return str(s["data"]["id"]) in ["st1", "st2", "st3"])
	check("ci sono tre disegni", drawings.size() == 3)
	for st: Dictionary in drawings:
		var rows: Array = st["data"]["rows"]
		var way: Array = Stroke.solve(rows)
		check("%s ha una soluzione" % st["data"]["id"], way.size() == Stroke.parse(rows)["cells"].size())
	var node: Node3D = drawings[0]["node"]
	var sol: Array = Stroke.solve(drawings[0]["data"]["rows"])
	check("non si comincia da una casella qualsiasi", node.step(sol[1]) == "" and node.path.is_empty())
	check("si comincia dal segno pieno", node.step(sol[0]) == "ok")
	check("una casella lontana fa ricominciare", node.step(sol[4]) == "wrong" and node.path.is_empty())
	node.step(sol[0])
	node.step(sol[1])
	node.step(sol[2])
	check("ripassare su una casella fa ricominciare", node.step(sol[1]) == "wrong" and node.path.is_empty())
	check("restare fermi no", node.step(sol[0]) == "ok" and node.step(sol[0]) == "" and node.path.size() == 1)
	node.path.clear()
	node._last = Vector2i(-99, -99)

	print("=== CAMMINARCI SOPRA ===")
	var ids := ["st1", "st2", "st3"]
	var opens := [["city_ink_west", "city_ink_east"], ["city_ink_far"], []]
	for i in range(3):
		var n: Node3D = drawings[i]["node"]
		var path: Array = Stroke.solve(drawings[i]["data"]["rows"])
		p.teleport_to(n.global_position + n.spot(path[0]) + Vector3(0, 0.05, 0))
		for b: String in opens[i]:
			check("%s: prima il ponte non c'e'" % b, not bridge_solid(b))
		await phys(4)
		for c: Vector2i in path:
			if not await walk_to(n.global_position + n.spot(c)):
				check("%s: si arriva alla casella %s" % [ids[i], str(c)], false, str(p.global_position))
		await phys(3)
		check("%s: disegnato camminando" % ids[i], n.is_solved and main.keys.has(ids[i]), str(n.path))
		await phys(130)
		for b: String in opens[i]:
			check("%s: ora regge" % b, bridge_solid(b))
	p.teleport_to(Vector3(1.6, 0.05, 81.7))
	await phys(3)
	check("il ponte a ovest si attraversa", await walk_to(Vector3(-4.0, 0, 81.7)) and p.global_position.y > -0.2, str(p.global_position))
	main.grant_key("arena3")
	await phys(130)
	check("due disegni e l'arena delle macchie aprono il sud", main.keys.has("margin") and bridge_solid("city_ink_south"))

	print("=== LE MACCHIE ===")
	var blot := of("blot")
	blot.set_physics_process(false)
	blot.state = blot.State.CHASE
	var hp0: int = blot.hp
	blot.take_damage(1, blot.global_position + Vector3(1, 0, 0))
	check("sotto il foglio non si colpisce", blot.hp == hp0)
	blot.state = blot.State.RECOVER
	blot.take_damage(1, blot.global_position + Vector3(1, 0, 0))
	check("quando esce si'", blot.hp == hp0 - 1, "%d -> %d" % [hp0, blot.hp])
	blot.reset()

	print("=== LA GOMMA ===")
	var boss: CharacterBody3D = main.boss_of("eraser")
	check("l'arena e' fatta di 30 lastre", main._erasable.filter(func(e: Dictionary) -> bool: return e["center"].z < 130.0).size() == 30)
	var here := Vector3(4.5, 0.05, 101.5)
	p.teleport_to(here)
	p.max_hp = 9
	p.heal_full()
	await phys(5)
	check("sulle lastre si sta in piedi", p.is_on_floor())
	main.erase_floor(here, 3)
	await phys(30)
	check("prima di sparire c'e' tempo per spostarsi (mezzo secondo dopo regge ancora)", p.is_on_floor() and p.global_position.y > -0.1)
	await phys(40)
	check("poi il pavimento manca davvero", p.global_position.y < -0.05 or p.hp < 9, str(p.global_position))
	await phys(90)
	check("caduto: un cuore in meno, di nuovo in piedi, lastre tornate", p.hp == 8 and p.global_position.y > -0.2 and main._erasable.all(func(e: Dictionary) -> bool: return e["t"] <= 0.0), "%d cuori, %s" % [p.hp, str(p.global_position)])
	p.teleport_to(Vector3(-4.5, 0.05, 107.5))
	main.erase_floor(here, 3)
	await phys(400)
	check("le lastre tornano da sole", main._erasable.all(func(e: Dictionary) -> bool: return not (e["col"] as CollisionShape3D).disabled and e["body"].visible))

	print("=== DUELLO (bot medio) ===")
	var wins := 0
	var runs: Array[String] = []
	for sd in range(4):
		boss.reset()
		boss.set_physics_process(true)
		p.max_hp = 8
		p.max_stamina = 160.0
		p.max_flasks = 4
		p.heal_full()
		p.state = p.State.MOVE
		p._invuln_time = 0.0
		p.teleport_to(Vector3(3.0, 0.05, 107.0))
		var bot := Bot.new(self, main, sd + 1)
		var r: Dictionary = await bot.fight([boss], 150.0)
		runs.append("%s/%d cuori/%.0fs/PV %d" % ["V" if r["won"] else ("M" if r["died"] else "-"), r["lost"], r["secs"], r["left"]])
		wins += 1 if r["won"] else 0
		if r["died"]:
			await bot.recover()
		if r["won"]:
			break
	print("   [dati] la Gomma: ", " ".join(runs))
	check("la Gomma e' battibile", wins > 0)
	await phys(200)
	check("battuta la Gomma: ponte verso la penna, pavimento intero", main.keys.has("eraser") and bridge_solid("city_ink_end") and main._erasable.all(func(e: Dictionary) -> bool: return e["t"] <= 0.0))

	print("=== IL TERZO FINALE ===")
	while main.dialogue.is_open():
		main.dialogue.advance()
		await phys(1)
	main.play_scene("last_choice")
	check("senza la penna le risposte sono due", main.dialogue._choices.size() == 2)
	main.dialogue._choices = []
	main.dialogue.close()
	main.flags.erase("scene_last_choice")
	main.grant_key("quill", true)
	main.play_scene("last_choice")
	check("con la penna sono tre", main.dialogue._choices.size() == 3, str(main.dialogue._choices))
	main._on_choice(2)
	check("la terza si ricorda", main.ending_choice == "share" and "end_share" in main.flags)
	check("e ha il suo testo", "piazza" in main.ending_text(true, "", "share", false), main.ending_text(true, "", "share", false).left(60))

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
