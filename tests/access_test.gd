extends SceneTree
## Accessibilita': le opzioni nuove sono sane, gli aiuti fanno quello che dicono, e seguendo solo la freccia ogni enigma si risolve.

const Settings := preload("res://scripts/settings.gd")
var Guide: GDScript   ## caricato dopo gli autoload

var fails := 0


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func phys(n: int) -> void:
	for i in range(n):
		await physics_frame


func _initialize() -> void:
	print("=== OPZIONI ===")
	var s := Settings.sanitize({"ui_scale": 9.0, "game_speed": -3, "signals": "si", "invincible": true, "puzzle_help": 1})
	check("valori assurdi tornano sensati", s["ui_scale"] == 1.3 and s["game_speed"] == 0.7 and s["signals"] == false and s["invincible"] == true and s["puzzle_help"] == false, str(s))
	s = Settings.sanitize({"ui_scale": NAN, "game_speed": "x"})
	check("numeri impossibili: predefiniti", s["ui_scale"] == 1.0 and s["game_speed"] == 1.0)
	var g: Node = load("res://scenes/main.tscn").instantiate()
	g.scenes_auto = false
	root.add_child(g)
	await phys(5)
	Settings.set_value("ui_scale", 1.3)
	check("le scritte si ingrandiscono", is_equal_approx(root.content_scale_factor, 1.3))
	Settings.set_value("ui_scale", 1.0)
	Settings.set_value("game_speed", 0.7)
	check("il gioco rallenta", is_equal_approx(Engine.time_scale, 0.7))
	g.player._hit_stop(0.01)
	for i in range(12):
		await create_timer(0.02, true, false, true).timeout
	check("dopo il fermo-immagine di un colpo torna alla velocita' scelta", is_equal_approx(Engine.time_scale, 0.7), str(Engine.time_scale))
	Settings.set_value("game_speed", 1.0)
	check("... e torna normale", Engine.time_scale == 1.0)

	print("=== AIUTI IN COMBATTIMENTO ===")
	g.player._invuln_time = 0.0
	Settings.set_value("invincible", true)
	check("invulnerabile: nessun danno", not g.player.take_damage(3, Vector3.ZERO) and g.player.hp == g.player.max_hp)
	Settings.set_value("invincible", false)
	check("spenta l'opzione i colpi tornano a far male", g.player.take_damage(1, Vector3.ZERO) and g.player.hp == g.player.max_hp - 1)
	Settings.set_value("endless_stamina", true)
	g.player.stamina = 5.0
	g.player._regen_stamina(0.016)
	check("stamina infinita", g.player.stamina == g.player.max_stamina)
	Settings.set_value("endless_stamina", false)
	Settings.set_value("signals", true)
	var e: Node3D = g.enemies[0]
	g.player.teleport_to(e.global_position + Vector3(3, 0.1, 0))
	await phys(2)
	e.state = e.State.WINDUP
	g.guide._process(0.016)
	check("il punto esclamativo compare sopra chi sta per colpire", g.guide._alarms.size() >= 1 and g.guide._alarms[0].visible)
	Settings.set_value("signals", false)
	g.guide._process(0.016)
	check("... e solo se lo si e' chiesto", not g.guide._alarms[0].visible and not g.guide._use_arrow.visible)

	print("=== LA FRECCIA RISOLVE GLI ENIGMI ===")
	Guide = load("res://scripts/guide.gd")
	Settings.set_value("puzzle_help", false)
	g.guide._think = 0.0
	g.guide._process(0.016)
	check("spenta: nessuna freccia", not g.guide._arrow.visible)
	for id in [0, 1, 2]:
		var tgt: Vector3 = (g._glyph_plates[clampi(g.glyph_progress, 0, 2)]["it"] as Node3D).global_position
		check("placca %d: la freccia sta sopra quella giusta" % id, g.guide.targets().any(func(p: Vector3) -> bool: return Vector2(p.x - tgt.x, p.z - tgt.z).length() < 0.1))
		g.press_glyph(g.glyph_progress)
	check("... e la porta si apre", g.keys.has(str(g._props["glyphs"]["grants"])))
	for b: Dictionary in g._beams:
		var turns := 0
		while not b["node"].is_solved and turns < 60:
			var t: Vector3 = follow(g, b["node"]._heads.map(func(h: Node3D) -> Vector3: return h.global_position))
			for i in range(b["node"]._heads.size()):
				if Vector2(b["node"]._heads[i].global_position.x - t.x, b["node"]._heads[i].global_position.z - t.z).length() < 0.1:
					b["node"].turn(i)
					break
			turns += 1
		check("raggio '%s' risolto in %d giri" % [b["grants"], turns], b["node"].is_solved)
	for bi in range(g._bells.size()):
		for i in range(g._bells[bi]["bells"].size()):
			var spots: Array = g._bells[bi]["bells"].map(func(x: Dictionary) -> Vector3: return x["root"].global_position)
			var t := follow(g, spots)
			g.ring_bell(bi, spots.find_custom(func(p: Vector3) -> bool: return Vector2(p.x - t.x, p.z - t.z).length() < 0.1))
		check("campane '%s'" % g._bells[bi]["grants"], g.keys.has(g._bells[bi]["grants"]))
	for st: Dictionary in g._strokes:
		var n: Node3D = st["node"]
		var id := str(st["data"]["id"])
		n.player = null   # si gioca con la logica, senza il robot tra i piedi
		if not st.get("grid", false):
			var steps := 0
			while not n.is_solved and steps < 80:
				n.step(g.guide.next_stroke(n))
				steps += 1
			check("disegno '%s' in %d passi" % [id, steps], n.is_solved)
			# uno sbaglio: la freccia riporta all'inizio e il disegno resta risolvibile
		elif n.kind == "lamps":
			var presses := 0
			while not n.is_solved and presses < 20:
				var at: Vector3 = g.guide.next_lamp(n) - n.global_position
				n.touch(Vector2i(roundi(at.x / n._pitch), roundi(at.z / n._pitch)))
				presses += 1
			check("lanterne '%s' in %d tocchi (soluzione nota: %d)" % [id, presses, st["data"]["solution"].size()], n.is_solved and presses <= st["data"]["solution"].size())
		elif n.kind == "push":
			var t0 := Time.get_ticks_msec()
			var pushes := 0
			while not n.is_solved and pushes < 60:
				var mv: Array = Guide.search_push(n)
				if mv.is_empty():
					break
				n.push(n.blocks.find(mv[0]), mv[1], true)
				pushes += 1
			check("massi '%s' in %d spinte (soluzione nota: %d)" % [id, pushes, st["data"]["solution"].size()], n.is_solved and pushes <= st["data"]["solution"].size(), "%d ms in tutto" % (Time.get_ticks_msec() - t0))
		else:
			n.player = g.player
			Settings.set_value("puzzle_help", true)
			g.player.teleport_to(n.center() + Vector3(0, 0.1, -12))
			n._tick_path(0.016)
			var glow: bool = n.route.all(func(c: Vector2i) -> bool: return (n._tiles[c]["mat"] as StandardMaterial3D).emission_energy_multiplier > 0.5)
			var dark: bool = n._tiles.keys().all(func(c: Vector2i) -> bool: return c in n.route or (n._tiles[c]["mat"] as StandardMaterial3D).emission_energy_multiplier < 0.1)
			check("sale '%s': resta acceso il sentiero buono, e solo quello" % id, glow and dark)
			Settings.set_value("puzzle_help", false)

	print("=== NIENTE SOLO COL COLORE ===")
	var shapes := {}
	for seal: String in g._props["dial"]["seals"]:
		shapes[g._seal_mesh(seal).get_aabb().size.snapped(Vector3.ONE * 0.001)] = true
	check("i quattro sigilli della piazza hanno quattro sagome", shapes.size() == 4)
	print("\nRISULTATO: %s" % ("TUTTO OK" if fails == 0 else "%d FALLITI" % fails))
	quit(0 if fails == 0 else 1)


## La freccia che cade su uno di questi punti (ci sono piu' enigmi aperti insieme: qui interessa uno solo).
func follow(g: Node, spots: Array) -> Vector3:
	for p: Vector3 in g.guide.targets():
		for q: Vector3 in spots:
			if Vector2(p.x - q.x, p.z - q.z).length() < 0.1:
				return p
	return Vector3(INF, 0, 0)
