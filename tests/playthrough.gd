extends "res://tests/walk_test.gd"
## Partita vera dall'inizio alla fine: il bot medio cammina (percorsi dal modello Rust), combatte SUL POSTO chi lo attacca,
## muore e riparte dal santuario, usa bombe, rampino e santuari. Nessuna chiave regalata, nemici tutti attivi.
## Trova cio' che le prove separate non vedono: nemici che cadono, boss incastrati, punti senza via d'uscita.
## Strumento, non fa parte della suite (dura molti minuti). `--seed=N` cambia la partita. Con il combattimento conta anche il caso: si controlla che si arrivi in fondo, non come.

const Bot := preload("res://tests/bot.gd")
const MAX_MINUTES := 60.0

var bot: Bot
var frames_total := 0
var fights := 0
var log_deaths: Array[String] = []
var leg := ""
var _deaths_seen := 0
var stuck := ""
var times: Array[String] = []


func engaged(range_m := 9.0) -> Array:
	return main.enemies.filter(func(e: Node3D) -> bool:
		return e.alive and e.state != e.State.IDLE and e.global_position.distance_to(p.global_position) < range_m and absf(e.global_position.y - p.global_position.y) < 1.2 and _sees(e))


## C'e' un pavimento continuo e nessun muro tra il robot e il nemico? (non si combatte attraverso una voragine)
func _sees(e: Node3D) -> bool:
	var a := p.global_position
	var b := e.global_position
	if not main._clear_line(e):
		return false
	var n := int(a.distance_to(b) / 0.5)
	for i in range(1, n):
		var c := cell_of(a.lerp(b, float(i) / n))
		if c == -1 or is_nan(_h[c]):
			return false
	return true


func tick() -> void:
	await physics_frame
	Engine.time_scale = 1.0
	frames_total += 1
	if main.dialogue.is_open():
		main.dialogue.advance()
	if main.deaths > _deaths_seen:
		_deaths_seen = main.deaths
		log_deaths.append(leg)
		bot._holding = false
		bot.release_all()
		Input.action_release("attack")
		while main._dying:
			await physics_frame
			frames_total += 1


## Combatte finche' qualcuno e' addosso. Ritorna false se il robot e' morto nel frattempo.
func brawl() -> bool:
	var d0: int = main.deaths
	var n := 0
	var foes := engaged()
	if foes.is_empty():
		return true
	fights += 1
	var calm := 0
	while calm < 20 and n < 60 * 90:
		n += 1
		foes = engaged()
		if foes.is_empty():
			calm += 1
			bot.release_all()
		else:
			calm = 0
			bot.act(foes)
		await tick()
		if main.deaths > d0:
			return false
	bot._holding = false
	bot.release_all()
	Input.action_release("attack")
	return true


## Aspetta di avere i piedi per terra (dopo una spinta nel vuoto il gioco riporta sull'ultimo punto sicuro).
func land() -> void:
	var n := 0
	while n < 180 and (not p.is_on_floor() or p.state in [p.State.HURT, p.State.GRAPPLE]):
		n += 1
		await tick()


## Troppo vicino a un muro o a un oggetto perche' la ricerca parta: si va verso la cella libera piu' vicina.
func unstick() -> void:
	var here := p.global_position
	var options: Array[Vector3] = []
	var hx := int((here.x - X0) / CELL)
	var hz := int((here.z - Z0) / CELL)
	for k in range(23 * 23):
		var ix := hx - 11 + k % 23
		var iz := hz - 11 + k / 23
		if ix < 0 or iz < 0 or ix >= COLS or iz >= ROWS:
			continue
		var i := iz * COLS + ix
		var c := _points[i]
		var d := c.distance_to(Vector2(here.x, here.z))
		if d < 2.5 and d > 0.3 and _clear[i] == 1 and absf(_h[i] - here.y) < 0.4 and not avoid.any(func(a: Vector2) -> bool: return a.distance_to(c) < 0.95):
			options.append(Vector3(c.x, here.y, c.y))
	# Una a caso: la piu' vicina puo' stare dall'altra parte dell'ostacolo.
	var best: Vector3 = options.pick_random() if not options.is_empty() else here + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	for i in range(45):
		steer(best - p.global_position)
		await tick()
		if p.global_position.distance_to(best) < 0.15:
			break
	steer(Vector3.ZERO)


## Va fino a `to` combattendo lungo la strada; dopo una morte ricomincia dal santuario. Ritorna true se arriva.
func go(label: String, to: Vector3, radius := 1.4, kill := false) -> bool:
	leg = label
	for attempt in range(150):
		if frames_total > MAX_MINUTES * 3600.0:
			stuck = "tempo finito a: " + label
			return false
		await land()
		_refresh_grid()
		var path := find_path(p.global_position, to, radius * 0.8)
		for tries in range(14):
			if not path.is_empty():
				break
			await unstick()
			path = find_path(p.global_position, to, radius * 0.8)
		if path.is_empty():
			stuck = "nessun percorso per: %s da %s" % [label, str(p.global_position.snappedf(0.1))]
			return false
		var i := 0
		var last := p.global_position
		var still := 0
		var died := false
		while true:
			if p.hp <= 1 and p.flasks > 0 and engaged().is_empty() and p.state == p.State.MOVE:
				steer(Vector3.ZERO)
				bot.tap("heal")
				await tick()
				continue
			if not engaged(6.5).is_empty():
				steer(Vector3.ZERO)
				if not await brawl():
					died = true
					break
				break   # si ricalcola la strada da dove si e' finiti
			var pos := p.global_position
			if Vector2(pos.x, pos.z).distance_to(Vector2(to.x, to.z)) < radius * 1.2 and absf(pos.y - to.y) < 1.5:
				steer(Vector3.ZERO)
				await tick()
				return true
			while i < path.size() - 1 and Vector2(pos.x, pos.z).distance_to(Vector2(path[i].x, path[i].z)) < 0.25:
				i += 1
			var d0: int = main.deaths
			bot._frame += 1
			bot.release_all()
			if bot._dodge(engaged(14.0)):   # anche camminando si schivano proiettili, onde e bombe
				await tick()
				if main.deaths > d0:
					died = true
					break
				if p.state == p.State.ROLL:
					while p.state == p.State.ROLL:
						await tick()
					break   # il rotolo ha cambiato posizione: si ricalcola la strada
				continue
			steer(Vector3(path[i].x - pos.x, 0.0, path[i].z - pos.z))
			await tick()
			if main.deaths > d0:
				died = true
				break
			still = still + 1 if p.global_position.distance_to(last) < 0.01 else 0
			if p.global_position.distance_to(path[i]) > 3.0:   # caduta o spinta: si ricalcola
				break
			last = p.global_position
			if still > 90:
				bot.tap("roll")   # urtato qualcosa: si prova a uscirne
				still = 0
				break
		steer(Vector3.ZERO)
		if died:
			continue
	stuck = "centocinquanta ripartenze non bastano per: %s (robot in %s)" % [label, str(p.global_position.snappedf(0.1))]
	return false


func use(label: String, it: Node3D, radius := 1.3) -> bool:
	if not await go(label, it.global_position, radius):
		return false
	it.interact()
	for i in range(140):
		await tick()
	return true


func rest(id: String) -> bool:
	times.append("%s@%.1f(+%d)" % [id, frames_total / 3600.0, main.deaths])
	print("   [diario] %.1f min, %d morti: verso il santuario %s (%d cuori)" % [frames_total / 3600.0, main.deaths, id, p.max_hp])
	return await use("santuario " + id, main._shrines[id]["it"], 1.8)


## Stana e sconfigge un nemico preciso (o piu' d'uno).
func hunt(label: String, foes: Array) -> bool:
	for attempt in range(14):
		var left := foes.filter(func(e: Node) -> bool: return e.alive)
		if left.is_empty():
			return true
		if not await go(label, left[0].global_position, 3.0):
			return false
		var n := 0
		var d0: int = main.deaths
		while left.any(func(e: Node) -> bool: return e.alive) and main.deaths == d0 and n < 60 * 60:
			n += 1
			bot.act(left.filter(func(e: Node3D) -> bool: return e.alive and e.global_position.distance_to(p.global_position) < 14.0) if engaged(14.0).is_empty() else engaged(14.0))
			await tick()
			if n % 120 == 0 and engaged(14.0).is_empty():
				break
		bot._holding = false
		bot.release_all()
		Input.action_release("attack")
	stuck = "non riesce a battere: " + label
	return false


func hook(label: String, edge: Vector3, dir: Vector3) -> bool:
	for attempt in range(4):
		if not await go(label, edge, 0.8):
			return false
		var before := p.global_position
		p.facing = dir
		while p.current_tool() != "hook":
			p.next_tool()
		main.fire_hook()
		for i in range(60):
			await tick()
		if p.global_position.distance_to(before) > 3.0:
			return true
	stuck = "il rampino non parte: " + label
	return false


func bomb_wall(id: String, stand: Vector3, dir: Vector3) -> bool:
	for attempt in range(4):
		if main.walls_broken.has(id):
			return true
		if not await go("muro " + id, stand, 0.9):
			return false
		p.facing = dir
		main.throw_bomb()
		for i in range(20):
			steer(-dir)
			await tick()
		steer(Vector3.ZERO)
		for i in range(80):
			await tick()
	return main.walls_broken.has(id)


func mirrors(which: int) -> bool:
	var b: Dictionary = main._beams[which]
	for i in range((b["its"] as Array).size()):
		var sol: int = int(b["node"]._data["mirrors"][i]["solution"])
		if not await go("specchio %d" % (i + 1), b["its"][i].global_position, 1.3):
			return false
		while b["node"].states[i] != sol and not b["node"].is_solved:
			b["its"][i].interact()
		await tick()
	for i in range(130):
		await tick()
	return b["node"].is_solved


## Disegna camminando: una casella dopo l'altra. Se lo disturbano (o cade) l'inchiostro si asciuga e si ricomincia.
func draw(i: int) -> bool:
	var st: Dictionary = main._strokes[i]
	var node: Node3D = st["node"]
	var way: Array = node.solve(st["data"]["rows"])
	for attempt in range(12):
		if node.is_solved:
			return true
		if not await go("disegno %d" % (i + 1), node.global_position + node.spot(way[0]), 0.4):
			return false
		for c: Vector2i in way:
			var to: Vector3 = node.global_position + node.spot(c)
			for n in range(150):
				var d := to - p.global_position
				d.y = 0.0
				if d.length() < 0.25 or node.is_solved:
					break
				steer(d)
				await tick()
			steer(Vector3.ZERO)
			if not engaged(6.5).is_empty():
				break
		await tick()
		if not engaged(6.5).is_empty():
			await brawl()
	stuck = "il disegno %d non viene" % (i + 1)
	return node.is_solved


## Il Margine, per intero: tre disegni, l'arena delle macchie, la Gomma, la penna.
func margin() -> bool:
	if not await rest("city_margin") or not await draw(0):
		return false
	for i in range(130):
		await tick()
	if not await hunt("arena delle macchie", main.enemies.filter(func(e: Node) -> bool: return e.group == "arena3")):
		return false
	if not await use("cuore di carta", main.chest_its["city_folio"]) or not await rest("city_margin2") or not await draw(1):
		return false
	for i in range(130):
		await tick()
	if not await draw(2) or not await use("calamaio", main.chest_its["city_inkwell"]) or not await rest("city_margin2"):
		return false
	for i in range(130):
		await tick()
	if not await hunt("La Gomma", [main.boss_of("eraser")]):
		return false
	for i in range(130):
		await tick()
	return await use("la penna", main.chest_its["city_quill"]) and await rest("city_margin2")


func play() -> bool:
	var c: Dictionary = main.chest_its
	var lv: Dictionary = main._levers
	for s: Array in [["lanterna", c["lantern"]], ["cuore", c["heart"]], ["leva del corridoio", lv["shortcut"]["it"]], ["ingranaggio", c["cog"]]]:
		if not await use(s[0], s[1]):
			return false
	if not await rest("hall") or not await use("sigillo", c["sigil"]) or not await rest("hall"):
		return false
	if not await hunt("il Custode", [main.boss]) or not await rest("hall"):
		return false
	if not await rest("forge") or not await use("bombe", c["bombs"]) or not await use("leva della fucina", lv["forge"]["it"]) or not await use("brace", c["ember"]):
		return false
	if not await bomb_wall("gallery", Vector3(8.6, 0, -11.7), Vector3(1, 0, 0)):
		return false
	if not await rest("mine") or not await use("rampino", c["hook"]) or not await rest("mine"):
		return false
	if not await hook("voragine", Vector3(15.4, 0, -18.0), Vector3(1, 0, 0)) or not await mirrors(0) or not await use("vena", c["vein"]):
		return false
	if not await hook("voragine, ritorno", Vector3(21.6, 0, -17.8), Vector3(-1, 0, 0)):
		return false
	if not await use("nucleo", c["core"]) or not await rest("shrine") or not await rest("city_plaza"):
		return false
	# Le Chiuse
	if not await rest("city_locks"):
		return false
	for w in ["city_w1", "city_w2", "city_w3"]:
		if not await use("leva " + w, lv[w]["it"]):
			return false
	if not await rest("city_locks") or not await hunt("La Diga", [main.boss_of("dam")]) or not await use("sigillo della goccia", c["city_seal_water"]):
		return false
	# I Lanternai
	if not await rest("city_lights") or not await hunt("Il Faro", [main.boss_of("beacon")]) or not await rest("city_lights"):
		return false
	if not await mirrors(1) or not await use("sigillo della fiamma", c["city_seal_light"]):
		return false
	# Le Campane
	if not await rest("city_bells") or not await hunt("Il Campanaro", [main.boss_of("ringer")]) or not await rest("city_bells"):
		return false
	for b: Dictionary in main._bells[0]["bells"]:
		if not await go("campana " + b["id"], b["root"].global_position, 1.4):
			return false
		b["it"].interact()
	for i in range(130):
		await tick()
	if not await use("sigillo della campana", c["city_seal_bells"]) or not await rest("city_plaza"):
		return false
	# I Calchi
	if not await hunt("prima arena", main.enemies.filter(func(e: Node) -> bool: return e.group == "arena1")):
		return false
	for i in range(130):
		await tick()
	if not await hook("colata", Vector3(7, 0, 63.4), Vector3(0, 0, 1)) or not await rest("city_works"):
		return false
	if not await hunt("seconda arena", main.enemies.filter(func(e: Node) -> bool: return e.group == "arena2")):
		return false
	for i in range(130):
		await tick()
	if not await use("sigillo della mano", c["city_seal_works"]) or not await rest("city_works"):
		return false
	if not await margin() or not await rest("city_works"):
		return false
	# Per il modello, con le bombe, quel muro e' gia' un passaggio: qui bisogna abbatterlo davvero.
	if not await bomb_wall("city_crack", Vector3(1.7, 0, 71.7), Vector3(-1, 0, 0)) or not await rest("city_plaza"):
		return false
	# La torre
	if not await hunt("l'altro Cartografo", [main.boss_of("double")]):
		return false
	for i in range(130):
		await tick()
	return await use("l'Atlante", c["city_atlas"])


func _initialize() -> void:
	json = FileAccess.get_file_as_string(LEVEL_PATH)
	validator = ClassDB.instantiate("CartoLevel")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	p = main.player
	var sd := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			sd = int(a.substr(7))
	seed(sd)
	bot = Bot.new(self, main, sd)
	for sh: Dictionary in main._shrines.values():
		avoid.append(Vector2(sh["pos"].x, sh["pos"].z))
	for c: Node3D in main.chest_its.values():
		avoid.append(Vector2(c.global_position.x, c.global_position.z))
	for pl: Dictionary in main._glyph_plates + main._bells[0]["bells"]:
		avoid.append(Vector2(pl["it"].global_position.x, pl["it"].global_position.z))
	for l: Dictionary in main._levers.values():
		avoid.append(Vector2(l["it"].global_position.x, l["it"].global_position.z))
	for m: Node3D in main._mirror_its:
		avoid.append(Vector2(m.global_position.x, m.global_position.z))
	for n: Dictionary in main._npcs.values():
		if (n["data"].get("walk", []) as Array).is_empty():
			avoid.append(Vector2(n["node"].global_position.x, n["node"].global_position.z))
			for mv: Dictionary in n["data"].get("moves", []):
				avoid.append(Vector2(mv["pos"][0], mv["pos"][2]))
	avoid.append(Vector2(-4.5, 3.0))
	main._refresh_quests(false)
	var done := await play()
	var by_place := {}
	for d in log_deaths:
		by_place[d] = int(by_place.get(d, 0)) + 1
	print("   [dati] partita %d: %s in %.0f minuti di gioco, %d scontri, %d morti %s" % [sd, "FINITA" if done else "FERMA", frames_total / 3600.0, fights, main.deaths, str(by_place)])
	print("   [dati] alla fine: %d cuori, %d forzieri, sigilli %s" % [p.max_hp, main.chests_opened.size(), str(main.keys.filter(func(k: String) -> bool: return k.begins_with("s_")))])
	check("la partita arriva fino all'Atlante", done, stuck)
	print("   [dati] minuti per tappa: ", " ".join(times))
	var fallen: Array = main.enemies.filter(func(e: Node3D) -> bool: return e.alive and e.global_position.y < -1.0).map(func(e: Node) -> String: return e.kind)
	check("nessun nemico e' rimasto sotto il livello", fallen.is_empty(), str(fallen))
	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
