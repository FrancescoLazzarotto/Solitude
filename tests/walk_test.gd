extends SceneTree
## Partita simulata: il robot CAMMINA davvero (input simulati e fisica vera) lungo il percorso che il validatore
## ritiene possibile: lanterna -> leva -> ingranaggio -> sala -> sigillo -> Custode -> nucleo -> finale, poi la
## cisterna e il portale dei segni. Il percorso lo calcola una ricerca sulla griglia di altezze del modello Rust
## (come cambia con le chiavi che il gioco ha davvero); se un varco e' troppo stretto o una rampa troppo ripida per il
## personaggio vero, qui si incastra e il test fallisce. I nemici sono fermi (qui conta il terreno, non il combattimento).

const LEVEL_PATH := "res://levels/slice.json"
const CELL := 0.25
const X0 := -29.0
const Z0 := -45.0
const COLS := 248     # 62 m
const ROWS := 1128    # 282 m
const STEP := 0.2
const SMALL_STEP := 0.1   # dislivello che il capsule supera comunque scivolando sul bordo
const CAMERA_YAW := deg_to_rad(45.0)

var fails := 0
var main: Node
var p: CharacterBody3D
var validator: RefCounted
var json: String
var avoid: Array[Vector2] = []
var _grid_keys := "-"          # chiavi per cui valgono le tabelle qui sotto (si rifanno solo quando cambiano)
var _points := PackedVector2Array()
var _h := PackedFloat32Array()
var _clear := PackedByteArray()
var thin: Array[Vector2] = []   # paletti: ci si passa accanto piu' da vicino


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func cell_pos(i: int) -> Vector2:
	return Vector2(X0 + (i % COLS + 0.5) * CELL, Z0 + (i / COLS + 0.5) * CELL)


func cell_of(pos: Vector3) -> int:
	var ix := int(floor((pos.x - X0) / CELL))
	var iz := int(floor((pos.z - Z0) / CELL))
	if ix < 0 or iz < 0 or ix >= COLS or iz >= ROWS:
		return -1
	return iz * COLS + ix


## Percorso (lista di punti nel mondo) dal punto `from` fino a meno di `radius` da `to`; vuoto se non c'e'.
func find_path(from: Vector3, to: Vector3, radius: float) -> Array[Vector3]:
	_refresh_grid()
	var h := _h
	var ok := _clear.duplicate()
	for a in avoid + thin:
		var keep := 0.62 if a in thin else 0.9
		if Vector2(to.x, to.z).distance_to(a) <= 0.5:
			continue
		var cx := int((a.x - X0) / CELL)
		var cz := int((a.y - Z0) / CELL)
		for iz in range(maxi(0, cz - 4), mini(ROWS, cz + 5)):
			for ix in range(maxi(0, cx - 4), mini(COLS, cx + 5)):
				if a.distance_to(_points[iz * COLS + ix]) < keep:
					ok[iz * COLS + ix] = 0
	var start := cell_of(from)
	if start == -1:
		return []
	# La cella di partenza puo' non essere "libera" (il robot e' vicino a un muro): si parte comunque da li'.
	var prev := PackedInt32Array()
	prev.resize(COLS * ROWS)
	prev.fill(-2)
	prev[start] = -1
	var queue: Array[int] = [start]
	var head := 0
	var goal := -1
	while head < queue.size():
		var c: int = queue[head]
		head += 1
		var cp := cell_pos(c)
		if cp.distance_to(Vector2(to.x, to.z)) < radius and absf(h[c] - to.y) < 1.2:
			goal = c
			break
		var ix := c % COLS
		var iz := c / COLS
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var jx := ix + dx
				var jz := iz + dz
				if jx < 0 or jz < 0 or jx >= COLS or jz >= ROWS:
					continue
				var j := jz * COLS + jx
				if prev[j] != -2 or ok[j] == 0:
					continue
				var dh := h[j] - h[c]
				if absf(dh) > STEP:
					continue
				if absf(dh) > SMALL_STEP:
					# Un dislivello oltre una piccola scalino e' una rampa solo se la pendenza prosegue oltre la cella
					# (altrimenti e' il bordo laterale di una rampa, o un gradino: il capsule non lo sale).
					var ahead := false
					var kx := jx + dx
					var kz := jz + dz
					if kx >= 0 and kz >= 0 and kx < COLS and kz < ROWS:
						var h2 := h[kz * COLS + kx]
						ahead = not is_nan(h2) and absf((h2 - h[j]) - dh) <= 0.04
					var behind := false
					var bx := ix - dx
					var bz := iz - dz
					if bx >= 0 and bz >= 0 and bx < COLS and bz < ROWS:
						var h0 := h[bz * COLS + bx]
						behind = not is_nan(h0) and absf((h[c] - h0) - dh) <= 0.04
					if not (ahead or behind):
						continue
				if dx != 0 and dz != 0 and (ok[iz * COLS + jx] == 0 or ok[jz * COLS + ix] == 0):
					continue   # niente diagonali che sfiorano un angolo
				prev[j] = c
				queue.append(j)
	if goal == -1:
		return []
	var path: Array[Vector3] = []
	var c := goal
	while c != -1:
		var cp := cell_pos(c)
		path.push_front(Vector3(cp.x, h[c], cp.y))
		c = prev[c]
	return path


## Quote del modello e celle libere (a una cella di distanza da ogni muro) per le chiavi di adesso.
func _refresh_grid() -> void:
	var sig := str(main.keys)
	if sig == _grid_keys:
		return
	_grid_keys = sig
	if _points.is_empty():
		for i in range(COLS * ROWS):
			_points.append(cell_pos(i))
	var h: PackedFloat32Array = validator.heights(json, PackedStringArray(main.keys), _points)
	_h = h
	# "Bordo": una cella con un vicino (in croce) piu' alto di un gradino (muro, pilastro, fianco di rampa). Il capsule (raggio 0.35) deve stare a una cella di distanza da ogni bordo.
	var edge := PackedByteArray()
	edge.resize(COLS * ROWS)
	for i in range(COLS * ROWS):
		var top := h[i]
		if is_nan(top):
			continue
		var ix := i % COLS
		var iz := i / COLS
		if (ix > 0 and h[i - 1] - top > STEP) or (ix < COLS - 1 and h[i + 1] - top > STEP) or (iz > 0 and h[i - COLS] - top > STEP) or (iz < ROWS - 1 and h[i + COLS] - top > STEP):
			edge[i] = 1   # (un confronto con NaN e' falso: verso il vuoto non e' un muro)
	_clear = PackedByteArray()
	_clear.resize(COLS * ROWS)
	for iz in range(1, ROWS - 1):
		for ix in range(1, COLS - 1):
			var i := iz * COLS + ix
			if is_nan(h[i]):
				continue
			var free := true
			for dz in [-COLS, 0, COLS]:
				if edge[i + dz - 1] == 1 or edge[i + dz] == 1 or edge[i + dz + 1] == 1:
					free = false
			_clear[i] = 1 if free else 0


func steer(dir_world: Vector3) -> void:
	# Inverso di Player._move_input(): la direzione nel mondo diventa un input "dello schermo".
	var v3 := dir_world.rotated(Vector3.UP, -CAMERA_YAW)
	var v := Vector2(v3.x, v3.z)
	if v.length() > 0.001:
		v = v / maxf(absf(v.x), absf(v.y))   # almeno una componente a fondo scala
	for a in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	if v.x > 0.0:
		Input.action_press("move_right", v.x)
	elif v.x < 0.0:
		Input.action_press("move_left", -v.x)
	if v.y > 0.0:
		Input.action_press("move_down", v.y)
	elif v.y < 0.0:
		Input.action_press("move_up", -v.y)


## Cammina fino a `to` (entro `radius`). Ritorna true se ci arriva; stampa dove si e' incastrato altrimenti.
func walk_to(label: String, to: Vector3, radius: float = 1.4) -> bool:
	var path := find_path(p.global_position, to, radius * 0.8)   # il percorso punta un po' piu' vicino: arrivare 'entro raggio' basta e non serve strisciare contro gli spigoli
	if path.is_empty():
		check("%s: il percorso esiste" % label, false)
		return false
	var i := 0
	var frames := 0
	var last_check := p.global_position
	var arrived := false
	while frames < 3600:
		await physics_frame
		frames += 1
		p.hp = p.max_hp
		p._invuln_time = 1.0
		var pos := p.global_position
		if Vector2(pos.x, pos.z).distance_to(Vector2(to.x, to.z)) < radius * 1.2 and absf(pos.y - to.y) < 1.5:
			arrived = true
			break
		while i < path.size() - 1 and Vector2(pos.x, pos.z).distance_to(Vector2(path[i].x, path[i].z)) < 0.2:
			i += 1
		var wp := path[i]
		steer(Vector3(wp.x - pos.x, 0.0, wp.z - pos.z))
		if frames % 90 == 0:
			if pos.distance_to(last_check) < 0.25:
				print("   incastrato in %s (waypoint %d/%d %s)" % [str(pos.snappedf(0.1)), i, path.size(), str(wp.snappedf(0.1))])
				for k in range(p.get_slide_collision_count()):
					var col := p.get_slide_collision(k)
					print("      contatto con %s a %s normale %s" % [str((col.get_collider() as Node).name), str(col.get_position().snappedf(0.05)), str(col.get_normal().snappedf(0.05))])
				break
			last_check = pos
	steer(Vector3.ZERO)
	await physics_frame
	check("%s: ci arriva a piedi (%d passi, %.1f s)" % [label, path.size(), frames / 60.0], arrived, str(p.global_position.snappedf(0.1)))
	return arrived


func _initialize() -> void:
	json = FileAccess.get_file_as_string(LEVEL_PATH)
	validator = ClassDB.instantiate("CartoLevel")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	p = main.player
	p.max_hp = 99
	p.hp = 99
	for e in main.enemies:
		e.set_physics_process(false)
		avoid.append(Vector2(e.global_position.x, e.global_position.z))
	for sh: Dictionary in main._shrines.values():
		avoid.append(Vector2(sh["pos"].x, sh["pos"].z))
	for c: Node3D in main.chest_its.values():
		avoid.append(Vector2(c.global_position.x, c.global_position.z))
	for pl: Dictionary in main._glyph_plates:
		avoid.append(Vector2((pl["it"] as Node3D).global_position.x, (pl["it"] as Node3D).global_position.z))
	for lv: Dictionary in main._levers.values():
		avoid.append(Vector2((lv["it"] as Node3D).global_position.x, (lv["it"] as Node3D).global_position.z))
	for n: Dictionary in main._npcs.values():
		avoid.append(Vector2((n["node"] as Node3D).global_position.x, (n["node"] as Node3D).global_position.z))
	for m: Node3D in main._mirror_its:
		avoid.append(Vector2(m.global_position.x, m.global_position.z))
	for b: Dictionary in main._bells[0]["bells"]:
		avoid.append(Vector2((b["root"] as Node3D).global_position.x, (b["root"] as Node3D).global_position.z))
	var stone_pos: Array = JSON.parse_string(json)["props"]["stone"]["pos"]
	avoid.append(Vector2(float(stone_pos[0]), float(stone_pos[2])))

	print("=== PRIMA AREA ===")
	if await walk_to("dal cortile alla lanterna", main.chest_its["lantern"].global_position):
		main.chest_its["lantern"].interact()
		check("apre il forziere: lanterna", main.keys.has("lantern"))
		await physics_frame
		for i in range(90):
			await physics_frame   # il ponte compare con una dissolvenza
	if await walk_to("dalla lanterna al cuore (attraversa il ponte)", main.chest_its["heart"].global_position):
		main.chest_its["heart"].interact()
		check("il cuore da' un cuore in piu'", main.chests_opened.has("heart"))
	if await walk_to("dal cuore alla leva del corridoio", main.lever_it.global_position):
		main.lever_it.interact()
		check("tira la leva", main.keys.has("lever"))
		for i in range(60):
			await physics_frame
	if await walk_to("dalla leva all'ingranaggio", main.chest_its["cog"].global_position):
		main.chest_its["cog"].interact()
		check("prende l'ingranaggio", main.keys.has("cog"))
		for i in range(60):
			await physics_frame

	print("=== L'ARCHIVIO ===")
	var hall: Dictionary = main._shrines["hall"]
	if await walk_to("dall'ingranaggio al santuario dell'archivio (passa dalla porta)", hall["pos"]):
		hall["it"].interact()
		check("riposa: checkpoint della sala", main.checkpoint_id == "hall")
	if await walk_to("dal santuario al sigillo", main.chest_its["sigil"].global_position):
		main.chest_its["sigil"].interact()
		check("prende il sigillo", main.keys.has("sigil"))
	var plate_t: Node3D = main._glyph_plates[1]["it"]
	if await walk_to("dal sigillo alla placca del triangolo", plate_t.global_position):
		main._glyph_plates[0]["it"].interact()
		main._glyph_plates[1]["it"].interact()
		check("il triangolo dopo l'anello e' accettato", main.glyph_progress == 2)

	print("=== LA FONDERIA ===")
	var forge_lever: Node3D = main._levers["forge"]["it"]
	if await walk_to("dalla sala alla leva della fonderia (corridoio e prima stanza)", forge_lever.global_position):
		forge_lever.interact()
		check("tira la leva: il ponte sul fossato compare", main.keys.has("forge"))
		for i in range(90):
			await physics_frame
	if await walk_to("dalla leva alla brace (attraversa il ponte)", main.chest_its["ember"].global_position):
		main.chest_its["ember"].interact()
		check("prende la brace", main.keys.has("ember"))
		for i in range(60):
			await physics_frame

	print("=== IL CUSTODE E IL NUCLEO ===")
	var boss: CharacterBody3D = main.boss
	boss.hp = 1
	boss.take_damage(1, p.global_position)
	for i in range(30):
		await physics_frame
	check("il Custode cade, la porta del sacrario si apre", not boss.alive and main.keys.has("warden"))
	await physics_frame
	if await walk_to("dalla brace al nucleo (sigillo, rampa e porta del sacrario)", main.chest_its["core"].global_position):
		check("e' arrivato sulla pedana del nucleo", p.global_position.y > 1.5, str(p.global_position.y))

	print("=== RITORNO E CISTERNA ===")
	var home: Dictionary = main._shrines["shrine"]
	if await walk_to("dal nucleo al cortile (scorciatoia aperta dalla leva)", home["pos"], 1.8):
		pass
	var flask: Node3D = main.chest_its["flask"]
	if await walk_to("dal cortile alla fiaschetta (cancello della cisterna col sigillo)", flask.global_position):
		flask.interact()
		check("prende la fiaschetta", main.chests_opened.has("flask"))
	if await walk_to("dalla cisterna al rombo", (main._glyph_plates[2]["it"] as Node3D).global_position):
		pass
	main._glyph_plates[2]["it"].interact()
	check("il rombo chiude l'enigma (anello e triangolo erano gia' premuti)", main.keys.has("glyphs"))
	for i in range(60):
		await physics_frame
	if await walk_to("dalla cisterna alla camera dei segni (portale a sud)", main.chest_its["edge"].global_position):
		main.chest_its["edge"].interact()
		check("apre la camera dei segni", main.chests_opened.has("edge"))

	print("=== LA SERRA ===")
	main.grant_key("ember", true)
	await physics_frame
	var bloom: Node3D = main.chest_its["bloom"]
	if await walk_to("dalla camera dei segni alla serra, sulla pedana del fiore (cancello di brina sciolto)", bloom.global_position):
		check("e' sulla pedana (0.4 m)", p.global_position.y > 0.3, str(p.global_position.y))
		bloom.interact()
		check("prende il cuore: un cuore in piu'", main.chests_opened.has("bloom") and p.max_hp >= 5)
	if await walk_to("dal fiore al baccello", main.chest_its["seedpod"].global_position):
		main.chest_its["seedpod"].interact()
		check("prende il baccello", main.chests_opened.has("seedpod"))
	if await walk_to("dal baccello alla lente (angolo nord-est della serra)", main.chest_its["lens"].global_position):
		main.chest_its["lens"].interact()
		check("prende la lente", main.keys.has("lens"))

	print("=== L'OSSERVATORIO ===")
	var star: Node3D = main.chest_its["star"]
	if await walk_to("dalla serra alla stella (cisterna, cancello nord, osservatorio, pedana)", star.global_position):
		check("e' sulla pedana (0.4 m)", p.global_position.y > 0.3, str(p.global_position.y))
		star.interact()
		check("prende la stella", main.chests_opened.has("star"))

	print("=== LE GALLERIE ===")
	if await walk_to("dalla stella alle bombe (prima stanza della fonderia)", main.chest_its["bombs"].global_position):
		main.chest_its["bombs"].interact()
		check("prende le bombe", main.keys.has("bombs") and p.current_tool() == "bombs")
	if await walk_to("dalla fonderia al muro crepato del corridoio", Vector3(8.6, 0.0, -11.7), 0.9):
		p.facing = Vector3(1, 0, 0)
		main.throw_bomb()
		for i in range(100):
			await physics_frame
		check("una bomba vera abbatte il muro", main.walls_broken.has("gallery"), str(p.global_position))
	if await walk_to("dal corridoio al rampino", main.chest_its["hook"].global_position):
		main.chest_its["hook"].interact()
		check("prende il rampino", p.current_tool() == "hook")
	if await walk_to("dal rampino al bordo della voragine", Vector3(15.4, 0.0, -18.0), 0.8):
		p.facing = Vector3(1, 0, 0)
		main.fire_hook()
		for i in range(60):
			await physics_frame
		check("vola oltre la voragine", p.global_position.x > 21.0 and p.global_position.y > -0.2, str(p.global_position))
	for i in range(4):
		if await walk_to("allo specchio %d" % (i + 1), main._mirror_its[i].global_position, 1.3):
			while main.beam.states[i] != int(main._props["beam"]["mirrors"][i]["solution"]) and not main.beam.is_solved:
				main._mirror_its[i].interact()
	check("la luce arriva: la porta si apre", main.keys.has("beam"))
	for i in range(130):
		await physics_frame
	if await walk_to("dagli specchi alla vena di luce", main.chest_its["vein"].global_position):
		main.chest_its["vein"].interact()
		check("prende la vena", main.chests_opened.has("vein"))
	if await walk_to("ritorno al bordo", Vector3(21.6, 0.0, -17.8), 0.8):
		p.facing = Vector3(-1, 0, 0)
		main.fire_hook()
		for i in range(60):
			await physics_frame
		check("e torna indietro", p.global_position.x < 16.0, str(p.global_position))
	if await walk_to("dalle gallerie al santuario del cortile", home["pos"], 1.8):
		pass

	print("=== LA CITTA' COPIATA ===")
	main.grant_key("core", true)
	for n: Dictionary in main._npcs.values():
		avoid.append(Vector2((n["node"] as Node3D).global_position.x, (n["node"] as Node3D).global_position.z))
	var plaza: Dictionary = main._shrines["city_plaza"]
	await walk_to("dal cortile alla piazza (porta a sud, corridoio, ingresso)", plaza["pos"], 1.6)
	# Chiuse: tre leve in tre stanze, poi il sigillo nella prima.
	for w: String in ["city_w1", "city_w2", "city_w3"]:
		if await walk_to("alla leva %s" % w, (main._levers[w]["it"] as Node3D).global_position):
			main._levers[w]["it"].interact()
			for i in range(200):
				await physics_frame
	if await walk_to("al sigillo della goccia (sulle zattere)", main.chest_its["city_seal_water"].global_position):
		main.grant_key("mb_water", true)   # (il guardiano: lo si combatte in elite_test)
		main.chest_its["city_seal_water"].interact()
	# Lanternai: sette specchi in tre stanze.
	var light: Dictionary = main._beams[1]
	for i in range(7):
		if await walk_to("allo specchio %d dei Lanternai" % (i + 1), (light["its"][i] as Node3D).global_position, 1.3):
			var guard := 0
			while light["node"].states[i] != int(main._props["beams"][0]["mirrors"][i]["solution"]) and guard < 4:
				light["its"][i].interact()
				guard += 1
	for i in range(130):
		await physics_frame
	if await walk_to("al sigillo della fiamma", main.chest_its["city_seal_light"].global_position):
		main.grant_key("mb_light", true)   # (il guardiano: lo si combatte in elite_test)
		main.chest_its["city_seal_light"].interact()
	# Campane, nell'ordine della giornata.
	for i in range(4):
		var b: Dictionary = main._bells[0]["bells"][i]
		if await walk_to("alla campana '%s'" % b["id"], (b["root"] as Node3D).global_position, 1.4):
			b["it"].interact()
	for i in range(130):
		await physics_frame
	if await walk_to("al sigillo della campana", main.chest_its["city_seal_bells"].global_position):
		main.grant_key("mb_bells", true)   # (il guardiano: lo si combatte in elite_test)
		main.chest_its["city_seal_bells"].interact()
	var eco: Vector3 = (main._npcs["eco"]["node"] as Node3D).global_position
	check("Eco e' uscito dall'Archivio", eco.z > 38.0)
	avoid.append(Vector2(eco.x, eco.z))
	main.break_wall("city_crack", true)   # per il modello, con le bombe, quel muro e' gia' un passaggio
	# Calchi: prima arena, colata col rampino, seconda arena.
	await walk_to("nella prima arena", Vector3(7.0, 0.0, 56.0), 1.0)
	for e in main.enemies:
		if e.group == "arena1":
			e._die()
	for i in range(130):
		await physics_frame
	if await walk_to("al bordo della colata", Vector3(7.0, 0.0, 63.4), 0.6):
		p.facing = Vector3(0, 0, 1)
		main.fire_hook()
		for i in range(60):
			await physics_frame
		check("il rampino passa la colata", p.global_position.z > 69.5, str(p.global_position))
	await walk_to("nella seconda arena", Vector3(21.0, 0.0, 70.0), 1.0)
	for e in main.enemies:
		if e.group == "arena2":
			e._die()
	for i in range(130):
		await physics_frame
	if await walk_to("al sigillo della mano", main.chest_its["city_seal_works"].global_position):
		main.chest_its["city_seal_works"].interact()
	check("quattro sigilli: la torre si apre", main.keys.has("tower"))
	for i in range(130):
		await physics_frame
	if await walk_to("dai Calchi alla torre (scorciatoia dei Lanternai)", Vector3(7.0, 0.0, 35.0), 1.0):
		var other: CharacterBody3D = main.boss_of("double")
		other.hp = 1
		other.take_damage(1, p.global_position)
		for i in range(130):
			await physics_frame
	await walk_to("all'Atlante", main.chest_its["city_atlas"].global_position)

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
