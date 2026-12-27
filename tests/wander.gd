extends "res://tests/walk_test.gd"
## Quanto ci si perde? Un esploratore che non conosce la strada: sa solo cio' che ha avuto a schermo. Va verso la cosa
## interessante piu' vicina che ha visto e non ancora usato, altrimenti verso l'angolo inesplorato piu' vicino; a volte sceglie male.
## Niente combattimenti ne' enigmi (contano altrove): qui si misurano i metri camminati a vuoto tra un progresso e l'altro.
## Strumento, non fa parte della suite: `--runs=N`. In fondo: i tratti piu' lunghi senza progressi, in media sulle partite.

const SIGHT := 7.0          # metri attorno al robot che si vedono bene
const SPEED := 4.2          # m/s, passo reale di chi si guarda attorno
const LONG := 420.0         # metri a vuoto oltre i quali un tratto e' da rivedere (~100 s di solo cammino)

var props: Dictionary
var sites: Array[Dictionary] = []      ## {id, grants, at: [posizioni], needs: [chiavi]}
var links: Array[Dictionary] = []      ## {a, b, key}: rampini e pagina bianca
var rng := RandomNumberGenerator.new()
var keys: Array[String] = []
var seen := PackedByteArray()
var dist := PackedInt32Array()
var from := PackedInt32Array()
var here := 0
var walked := 0.0


func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func collect() -> void:
	for c: Dictionary in props["chests"]:
		sites.append({"id": "forziere " + str(c["id"]), "grants": str(c["grants"]) if c.get("grants") else "", "at": [v3(c["pos"])], "needs": [str(c["requires"])] if c.get("requires") else []})
	for l: Dictionary in props["levers"]:
		sites.append({"id": "leva " + str(l["id"]), "grants": str(l["grants"]), "at": [v3(l["pos"])], "needs": []})
	for b: Dictionary in [props["beam"]] + (props["beams"] as Array):
		sites.append({"id": "specchi " + str(b["grants"]), "grants": str(b["grants"]), "at": (b["mirrors"] as Array).map(func(m: Dictionary) -> Vector3: return v3(m["pos"])), "needs": []})
	for b: Dictionary in props["bells"]:
		sites.append({"id": "campane " + str(b["grants"]), "grants": str(b["grants"]), "at": (b["bells"] as Array).map(func(m: Dictionary) -> Vector3: return v3(m["pos"])), "needs": []})
	sites.append({"id": "i tre segni", "grants": "glyphs", "at": (props["glyphs"]["plates"] as Array).map(func(m: Dictionary) -> Vector3: return v3(m["pos"])), "needs": []})
	for g: Dictionary in (props["strokes"] as Array) + (props["grids"] as Array):
		sites.append({"id": "enigma " + str(g["id"]), "grants": str(g["grants"]), "at": [v3(g["pos"])], "needs": []})
	var groups := {}
	for e: Dictionary in props["enemies"]:
		if e.get("grants"):
			sites.append({"id": "guardiano " + str(e["kind"]), "grants": str(e["grants"]), "at": [v3(e["pos"])], "needs": []})
		elif e.get("group"):
			(groups.get_or_add(str(e["group"]), []) as Array).append(v3(e["pos"]))
	for g: String in groups:
		var mid := Vector3.ZERO
		for q: Vector3 in groups[g]:
			mid += q
		sites.append({"id": "stanza " + g, "grants": g, "at": [mid / (groups[g] as Array).size()], "needs": []})
	for h: Array in [[0, 1], [2, 3]]:
		links.append({"a": cell_of(v3(props["hooks"][h[0]]["land"])), "b": cell_of(v3(props["hooks"][h[1]]["land"])), "key": "hook"})
	links.append({"a": cell_of(v3(props["portals"][0]["a_out"])), "b": cell_of(v3(props["portals"][0]["b_out"])), "key": "atlas"})


## Distanze (in celle) da dove si e' a tutto cio' che si raggiunge adesso.
func flood() -> void:
	dist.fill(-1)
	from.fill(-1)
	dist[here] = 0
	var queue := PackedInt32Array([here])
	var jump := {}
	for l: Dictionary in links:
		if keys.has(l["key"]):
			jump[l["a"]] = l["b"]
			jump[l["b"]] = l["a"]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		var x := c % COLS
		for j: int in [c - 1 if x > 0 else -1, c + 1 if x < COLS - 1 else -1, c - COLS, c + COLS, jump.get(c, -1)]:
			if j < 0 or j >= dist.size() or dist[j] >= 0:
				continue
			if jump.get(c, -1) != j and (_clear[j] == 0 or absf(_h[j] - _h[c]) > STEP):
				continue
			dist[j] = dist[c] + 1
			from[j] = c
			queue.append(j)


func look(c: int) -> void:
	var r := int(SIGHT / CELL)
	var cx := c % COLS
	var cz := c / COLS
	for iz in range(maxi(0, cz - r), mini(ROWS, cz + r + 1)):
		for ix in range(maxi(0, cx - r), mini(COLS, cx + r + 1)):
			if (ix - cx) * (ix - cx) + (iz - cz) * (iz - cz) <= r * r:
				seen[iz * COLS + ix] = 1


## La cella raggiungibile piu' vicina a `p3` (entro 2 m), o -1.
func near_cell(p3: Vector3) -> int:
	var c := cell_of(p3)
	var best := -1
	for dz in range(-8, 9):
		for dx in range(-8, 9):
			var j := c + dz * COLS + dx
			if j >= 0 and j < dist.size() and dist[j] >= 0 and absf(_h[j] - p3.y) < 1.4 and (best < 0 or dist[j] < dist[best]):
				best = j
	return best


func walk_cells(goal: int) -> void:
	var way: Array[int] = []
	var c := goal
	while c >= 0:
		way.append(c)
		c = from[c]
	way.reverse()
	for i in range(0, way.size(), 6):
		look(way[i])
	look(goal)
	walked += dist[goal] * CELL * 0.86   # passi in croce: in diagonale si cammina meno
	here = goal


func combos() -> void:
	for c: Dictionary in props["combos"]:
		if not keys.has(c["grants"]) and (c["needs"] as Array).all(func(k: String) -> bool: return keys.has(k)):
			keys.append(str(c["grants"]))


func explore(sd: int) -> Dictionary:
	rng.seed = sd
	keys = []
	walked = 0.0
	here = cell_of(v3(props["player_start"]))
	seen.fill(0)
	var used := {}
	var log := []
	var mark := 0.0
	look(here)
	while not keys.has("page"):
		combos()
		main.keys.assign(keys)
		_refresh_grid()
		flood()
		var best := INF
		var goal := -1
		var pick := {}
		for s: Dictionary in sites:
			if used.has(s["id"]) or not (s["needs"] as Array).all(func(k: String) -> bool: return keys.has(k)):
				continue
			var spots: Array = s["at"]
			if not spots.any(func(q: Vector3) -> bool: return seen[cell_of(q)] == 1):
				continue
			var c := near_cell(spots[0])
			if c < 0 or spots.any(func(q: Vector3) -> bool: return near_cell(q) < 0):
				continue   # si vede ma non ci si arriva
			var cost := dist[c] * 0.6 * rng.randf_range(0.7, 1.4)
			if cost < best:
				best = cost
				goal = c
				pick = s
		for i in range(dist.size()):
			if dist[i] > 0 and seen[i] == 0 and dist[i] < best * 0.75:
				var cost := dist[i] * rng.randf_range(0.75, 1.5)
				if cost < best:
					best = cost
					goal = i
					pick = {}
		if goal < 0:
			return {"ok": false, "log": log, "walked": walked, "keys": keys.duplicate()}
		walk_cells(goal)
		if not pick.is_empty():
			for q: Vector3 in (pick["at"] as Array).slice(1):
				flood()
				walk_cells(near_cell(q))
			used[pick["id"]] = true
			if pick["grants"] != "":
				keys.append(pick["grants"])
				log.append([pick["id"], walked - mark])
				mark = walked
	return {"ok": true, "log": log, "walked": walked, "keys": keys.duplicate()}


func _initialize() -> void:
	json = FileAccess.get_file_as_string(LEVEL_PATH)
	props = (JSON.parse_string(json) as Dictionary)["props"]
	validator = ClassDB.instantiate("CartoLevel")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	main.process_mode = Node.PROCESS_MODE_DISABLED
	seen.resize(COLS * ROWS)
	dist.resize(COLS * ROWS)
	from.resize(COLS * ROWS)
	collect()
	var runs := 4
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.substr(7))
	var gaps := {}
	for r in range(runs):
		var out := explore(100 + r)
		print("   [dati] partita %d: %s, %.0f m (%.0f min di solo cammino)" % [r + 1, "arriva in fondo" if out["ok"] else "SI PERDE con %s" % str(out["keys"]), out["walked"], out["walked"] / SPEED / 60.0])
		check("partita %d: si arriva in fondo guardandosi attorno" % (r + 1), out["ok"])
		for g: Array in out["log"]:
			(gaps.get_or_add(g[0], []) as Array).append(g[1])
	var rows: Array = []
	for id: String in gaps:
		var sum := 0.0
		for m: float in gaps[id]:
			sum += m
		rows.append([sum / (gaps[id] as Array).size(), (gaps[id] as Array).max(), id])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("   [dati] metri a vuoto prima di trovare (media, peggio):")
	for row: Array in rows.slice(0, 16):
		print("   [dati]   %5.0f  %5.0f  %s%s" % [row[0], row[1], row[2], "   <- lungo" if row[0] > LONG else ""])
	print("FALLITI: ", fails)
	quit(fails)
