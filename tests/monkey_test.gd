extends SceneTree
## Collaudo "a caso": un bot preme tasti in modo casuale (muovi, attacca, rotola, cura, interagisci, tab, mappa) per
## minuti di tempo simulato, con tutte le chiavi tranne il nucleo (nessun finale) e teletrasporti casuali tra i santuari.
## Controlla le invarianti: posizioni finite e dentro il mondo, vita/stamina/fiaschette entro i limiti, nemici finiti,
## nessun blocco (il robot non resta incastrato), il gioco non va in pausa per sempre. Va lanciato con --fixed-fps 60.

var SECONDS_PER_RUN := 150.0   ## `--minutes=N`: collaudi lunghi
var SEEDS := [101, 2027, 777]  ## `--seeds=A,B`
const ACTIONS := ["attack", "attack", "roll", "heal", "interact", "parry", "tool", "tool_next"]

var fails := 0
var main: Node
var p: CharacterBody3D


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func release_all() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "attack", "roll", "heal", "interact", "parry", "tool", "tool_next", "toggle_notebook", "toggle_map", "pause"]:
		Input.action_release(a)


func world_ok() -> String:
	var pp: Vector3 = p.global_position
	if not (is_finite(pp.x) and is_finite(pp.y) and is_finite(pp.z)):
		return "posizione del robot non finita"
	if pp.y < -6.0 or absf(pp.x) > 80.0 or pp.z < -80.0 or pp.z > 242.0:
		return "robot fuori dal mondo: " + str(pp)
	if p.hp < 0 or p.hp > p.max_hp:
		return "vita fuori limiti: %d/%d" % [p.hp, p.max_hp]
	if p.stamina < -0.01 or p.stamina > p.max_stamina + 0.01 or not is_finite(p.stamina):
		return "stamina fuori limiti: %f/%f" % [p.stamina, p.max_stamina]
	if p.flasks < 0 or p.flasks > p.max_flasks:
		return "fiaschette fuori limiti"
	if p.bombs < 0 or p.bombs > p.max_bombs:
		return "bombe fuori limiti"
	for e in main.enemies:
		var q: Vector3 = e.global_position
		if not (is_finite(q.x) and is_finite(q.y) and is_finite(q.z)):
			return "nemico non finito"
		if e.hp < 0 or e.hp > e.max_hp:
			return "vita del nemico fuori limiti"
	return ""


func run(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var shrine_ids: Array = main._shrines.keys()
	var frames := int(SECONDS_PER_RUN * 60.0)
	var problems := ""
	var moved := 0.0
	var last_pos: Vector3 = p.global_position
	var stuck_frames := 0
	var worst_stuck := 0
	var deaths0: int = main.deaths
	var intent := Vector2.ZERO
	var held := ""
	var visited := {}
	var force_interact := 0
	var interest: Array[Vector3] = []
	var samples: Array = []
	for cid: String in main.chest_its.keys():
		if cid != "isle_page":
			interest.append((main.chest_its[cid] as Node3D).global_position)
	for n: Dictionary in main._npcs.values():
		interest.append((n["node"] as Node3D).global_position)
	for m: Node3D in main._mirror_its:
		interest.append(m.global_position)
	for nid: String in main._notes.keys():
		interest.append((main._notes[nid]["it"] as Node3D).global_position)
	for f in range(frames):
		await physics_frame
		Engine.time_scale = 1.0
		if f % 20 == 0:
			release_all()
			var r := rng.randf()
			if r < 0.55:
				intent = Vector2.from_angle(rng.randf() * TAU)
			elif r < 0.7:
				intent = Vector2.ZERO
			for a in ["move_left", "move_right", "move_up", "move_down"]:
				Input.action_release(a)
			if intent.x > 0.2:
				Input.action_press("move_right", intent.x)
			elif intent.x < -0.2:
				Input.action_press("move_left", -intent.x)
			if intent.y > 0.2:
				Input.action_press("move_down", intent.y)
			elif intent.y < -0.2:
				Input.action_press("move_up", -intent.y)
			var roll := rng.randf()
			if roll < 0.45:
				held = ACTIONS[rng.randi() % ACTIONS.size()]
				Input.action_press(held)
			var x := rng.randf()
			if x < 0.02 and not paused:
				main.notebook.open()   # il gioco legge questi tasti dagli eventi: si apre direttamente, come farebbe il tasto
			elif x < 0.04 and not paused:
				main.map_view.open()
			if held == "interact" and main._nearest != null and not main._dying:
				main._nearest.call("interact")
		elif f % 20 == 3:
			Input.action_release("toggle_notebook")
			Input.action_release("toggle_map")
			if held != "" and not (held == "attack" and f % 3 != 0):   # a volte l'attacco resta premuto: carica
				Input.action_release(held)
				held = ""
		# Se un menu ha messo il gioco in pausa, lo si chiude (un giocatore lo farebbe).
		if paused and f % 60 == 0:
			if main.notebook.visible:
				main.notebook.close()
			if main.map_view.visible:
				main.map_view.close()
			if main.dialogue.visible:
				main.dialogue.advance()
		# A volte un teletrasporto a un santuario (come un respawn) per coprire tutto il livello.
		if f % 600 == 599:
			var sid: String = shrine_ids[rng.randi() % shrine_ids.size()]
			p.teleport_to(main._shrines[sid]["spawn"])
			visited[sid] = true
		elif f % 600 == 299 and interest.size() > 0:
			# Vicino a un forziere o a una pagina (mai il nucleo: farebbe partire il finale) per esercitare le interazioni.
			var at: Vector3 = interest[rng.randi() % interest.size()]
			p.teleport_to(at + Vector3(0.8, 0.1, 0.0))
			force_interact = 40
		if force_interact > 0:
			force_interact -= 1
			if main._nearest != null and not main._dying and not paused:
				main._nearest.call("interact")
				force_interact = 0
		if f % 18000 == 3600:   # ogni cinque minuti: qualcosa si accumula?
			samples.append([OS.get_static_memory_usage() / 1048576.0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT))])
		var msg := world_ok()
		if msg != "" and problems == "":
			problems = "frame %d: %s" % [f, msg]
		moved += p.global_position.distance_to(last_pos)
		# Incastrato: nessun movimento per molto tempo mentre si preme una direzione, e non morto/in pausa.
		if p.global_position.distance_to(last_pos) < 0.001 and intent.length() > 0.5 and not bool(p.call("is_dead")) and not paused:
			stuck_frames += 1
			worst_stuck = maxi(worst_stuck, stuck_frames)
		else:
			stuck_frames = 0
		last_pos = p.global_position
		if main._dying:
			# la sequenza di morte e' del gioco: la si lascia finire
			var guard := 0
			while main._dying and guard < 900:
				await physics_frame
				guard += 1
	release_all()
	Engine.time_scale = 1.0
	check("[seed %d] invarianti rispettate per %.0f s simulati" % [seed_value, SECONDS_PER_RUN], problems == "", problems)
	check("[seed %d] il robot si e' mosso davvero (%.0f m percorsi)" % [seed_value, moved], moved > 30.0)
	check("[seed %d] mai incastrato a lungo contro un muro (%d frame)" % [seed_value, worst_stuck], worst_stuck < 60 * 12, "peggior serie: %d frame" % worst_stuck)
	check("[seed %d] qualche pagina o forziere e' stato raccolto (le interazioni funzionano)" % seed_value, main.notes_found.size() + main.chests_opened.size() > 0)
	check("[seed %d] la partita non e' finita (nessun finale a caso)" % seed_value, not main.ending_reached)
	if samples.size() > 2:
		var a: Array = samples[1]
		var b: Array = samples[-1]
		check("[seed %d] niente si accumula col tempo" % seed_value, b[0] < a[0] + 25.0 and b[1] < a[1] + 150 and b[2] < a[2] + 1500, str(samples))
	print("   [dati] cadute: %d, pagine: %d, forzieri: %d" % [main.deaths - deaths0, main.notes_found.size(), main.chests_opened.size()])


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--minutes="):
			SECONDS_PER_RUN = a.get_slice("=", 1).to_float() * 60.0
		elif a.begins_with("--seeds="):
			SEEDS = Array(a.get_slice("=", 1).split(",")).map(func(s: String) -> int: return s.to_int())
	for seed_value in SEEDS:
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		await physics_frame
		await physics_frame
		p = main.player
		# Tutte le chiavi tranne il nucleo (che farebbe partire il finale) e il Custode vivo.
		for k in ["lantern", "lever", "cog", "sigil", "forge", "ember", "glyphs", "lens", "bombs", "hook", "core", "w1", "arena1", "s_water"]:
			main.grant_key(k, true)
		for w in ["gallery", "cache", "city_crack"]:
			main.break_wall(w, true)
		await physics_frame
		print("=== SEME %d ===" % seed_value)
		await run(seed_value)
		main.queue_free()
		await physics_frame
		await physics_frame

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
