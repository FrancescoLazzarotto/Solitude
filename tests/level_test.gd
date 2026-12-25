extends SceneTree
## Il validatore Rust (CartoLevel) contro la fisica vera: se il modello non rispecchia il mondo di gioco,
## le sue garanzie ("il cuore non si raggiunge senza lanterna") non valgono niente.

const LEVEL_PATH := "res://levels/slice.json"
## Origine della griglia del modello: floor(min / CELL) * CELL con CELL = 0.25 (min x = -28.5, min z = -44.5).
const GRID_X0 := -28.5
const GRID_Z0 := -44.5
const GRID_W := 60.0   ## metri coperti dal campione, in x
const GRID_H := 119.0   ## metri coperti dal campione, in z
const CELL := 0.25
const SAMPLES := 7000

var fails := 0
var main: Node
var p: CharacterBody3D


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func phys(n: int) -> void:
	for i in range(n):
		await physics_frame


func _initialize() -> void:
	var json := FileAccess.get_file_as_string(LEVEL_PATH)
	var v: RefCounted = ClassDB.instantiate("CartoLevel")

	print("=== VALIDATORE (attraverso Godot) ===")
	check("il livello e' valido", v.validate(json) == "", v.validate(json))
	check("un JSON rotto viene rifiutato con un messaggio", str(v.validate("{ non json")).begins_with("JSON del livello non valido"))
	var bad: Dictionary = v.analyze("{}")
	check("analyze di un livello rotto ritorna ok=false", bad["ok"] == false and str(bad["error"]) != "")
	var report: Dictionary = v.analyze(json)
	check("analyze: ok", report["ok"] == true)
	var stages: Array = report["stages"]
	check("venti fasi di progressione: sei fino al nucleo, sette nella citta', sette nell'Arcipelago", stages.size() == 20, str(stages.size()))
	check("fase 0 senza chiavi", stages[0]["keys"].size() == 0)
	check("fase 1 = lanterna", Array(stages[1]["keys"]) == ["lantern"])
	check("il cuore e la leva si sbloccano solo con la lanterna", not "chest:heart" in stages[0]["items"] and "chest:heart" in stages[1]["items"] and not "lever:shortcut" in stages[0]["items"] and "lever:shortcut" in stages[1]["items"])
	check("a fine progressione tutto e' raggiungibile", "chest:heart" in stages[2]["items"] and "shrine:shrine" in stages[2]["items"] and "lever:shortcut" in stages[2]["items"])
	check("la sala dell'archivio si apre solo con l'ingranaggio e il nucleo solo dopo il custode", not "shrine:hall" in stages[1]["items"] and "shrine:hall" in stages[2]["items"] and not "chest:core" in stages[3]["items"] and "chest:core" in stages[4]["items"])

	print("=== MODELLO vs FISICA ===")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(5)
	p = main.player
	for e in main.enemies:
		e.set_physics_process(false)
	var level: Dictionary = JSON.parse_string(json)
	var avoid: Array[Vector3] = [LevelDataProbe.v3(level["props"]["stone"]["pos"]), main.lever_it.global_position]
	for sh: Dictionary in main._shrines.values():
		avoid.append(sh["pos"])
	for c: Node3D in main.chest_its.values():
		avoid.append(c.global_position)
	for pl: Dictionary in main._glyph_plates:
		avoid.append((pl["it"] as Node3D).global_position)
	for n: Dictionary in main._npcs.values():
		avoid.append((n["node"] as Node3D).global_position)
	for m: Node3D in main._mirror_its:
		avoid.append(m.global_position)
	for b: Dictionary in main._bells[0]["bells"]:
		avoid.append((b["root"] as Node3D).global_position)
	for e in main.enemies:
		avoid.append(e.global_position)
	avoid.append(p.global_position)

	await _compare("stato iniziale (nessuna chiave)", v, json, PackedStringArray(), avoid)

	main.chest1_it.interact()
	main.lever_it.interact()
	await phys(10)
	await _compare("dopo lanterna e leva (ponte presente, cancello aperto)", v, json, PackedStringArray(["lantern", "lever"]), avoid)
	# Le porte nuove: stesse chiavi del gioco, applicate subito (come al caricamento di un salvataggio).
	main.grant_key("cog", true)
	await phys(10)
	await _compare("con l'ingranaggio (porta dell'archivio aperta)", v, json, PackedStringArray(["lantern", "lever", "cog"]), avoid)
	main.grant_key("sigil", true)
	await phys(10)
	await _compare("con il sigillo (cancello della cisterna aperto)", v, json, PackedStringArray(["lantern", "lever", "cog", "sigil"]), avoid)
	main.grant_key("glyphs", true)
	await phys(10)
	await _compare("con i tre segni (portale a sud aperto)", v, json, PackedStringArray(["lantern", "lever", "cog", "sigil", "glyphs"]), avoid)
	main.grant_key("forge", true)
	await phys(10)
	await _compare("con la leva della fonderia (ponte sul fossato)", v, json, PackedStringArray(["lantern", "lever", "cog", "sigil", "glyphs", "forge"]), avoid)
	main.grant_key("ember", true)
	await phys(10)
	await _compare("con la brace (sigillo della rampa aperto)", v, json, PackedStringArray(["lantern", "lever", "cog", "sigil", "glyphs", "forge", "ember"]), avoid)
	main.grant_key("lens", true)
	await phys(10)
	await _compare("con la lente (cancello dell'osservatorio aperto)", v, json, PackedStringArray(["lantern", "lever", "cog", "sigil", "glyphs", "forge", "ember", "lens"]), avoid)
	main.grant_key("warden", true)
	await phys(10)
	await _compare("con tutte le chiavi (anche la porta del sacrario aperta)", v, json, PackedStringArray(["lantern", "lever", "cog", "sigil", "glyphs", "forge", "ember", "lens", "warden"]), avoid)

	# Bombe: la chiave da sola non apre nulla (nel gioco serve lo scoppio); il modello la considera "muro abbattibile".
	main.grant_key("bombs", true)
	check("avere le bombe non abbatte i muri da solo", main.walls_broken.is_empty() and not main._gates["gallery"]["col"].disabled)
	main.break_wall("gallery", true)
	main.break_wall("cache", true)
	main.break_wall("city_crack", true)
	main.grant_key("hook", true)
	main.grant_key("beam", true)
	await phys(10)
	await _compare("con i muri abbattuti e la porta di luce aperta", v, json, PackedStringArray(["lantern", "lever", "cog", "sigil", "glyphs", "forge", "ember", "lens", "warden", "bombs", "hook", "beam"]), avoid)

	# La citta': vuota (solo il nucleo), con una vasca piena, poi con tutto aperto.
	var ks := ["lantern", "lever", "cog", "sigil", "glyphs", "forge", "ember", "lens", "warden", "bombs", "hook", "beam", "core"]
	main.grant_key("core", true)
	for n: Dictionary in main._npcs.values():
		avoid.append((n["node"] as Node3D).global_position)
	await phys(10)
	await _compare("citta' aperta", v, json, PackedStringArray(ks), avoid)
	main.grant_key("w1", true)
	ks.append("w1")
	await phys(10)
	await _compare("prima vasca piena", v, json, PackedStringArray(ks), avoid)
	for k in ["w2", "w3", "light", "bells", "arena1", "arena2", "tower", "double"]:
		main.grant_key(k, true)
		ks.append(k)
	await phys(10)
	await _compare("citta' tutta aperta", v, json, PackedStringArray(ks), avoid)

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)


func _compare(label: String, v: RefCounted, json: String, keys: PackedStringArray, avoid: Array[Vector3]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var points := PackedVector2Array()
	while points.size() < SAMPLES:
		var ix := rng.randi_range(0, int(GRID_W / CELL))
		var iz := rng.randi_range(0, int(GRID_H / CELL))
		var pt := Vector2(GRID_X0 + (ix + 0.5) * CELL, GRID_Z0 + (iz + 0.5) * CELL)
		var near := false
		for a in avoid:
			if Vector2(a.x, a.z).distance_to(pt) < 1.8:
				near = true
				break
		if not near:
			points.append(pt)
	# Punti mirati: le porte (poche celle: a caso non le colpirebbe quasi mai) e la cima della rampa del sacrario.
	for zone: Rect2 in [Rect2(5.5, -21.0, 5.0, 2.0), Rect2(-0.5, -41.5, 5.0, 3.0), Rect2(5.5, -9.0, 5.0, 2.0), Rect2(-12.0, 1.0, 3.5, 6.0), Rect2(-3.0, 9.5, 6.0, 1.5), Rect2(-2.0, -37.5, 8.0, 2.0), Rect2(9.0, -34.5, 8.0, 6.0), Rect2(20.0, -41.0, 6.0, 4.0), Rect2(9.0, 1.0, 3.0, 6.0), Rect2(22.0, 2.0, 6.0, 8.0), Rect2(-21.0, -15.0, 6.0, 8.0), Rect2(-22.0, -28.0, 8.0, 8.0), Rect2(9.5, -14.0, 2.0, 5.0), Rect2(24.0, -13.0, 4.0, 2.0), Rect2(7.0, 9.5, 3.0, 1.5)]:
		var zx := zone.position.x + CELL * 0.5
		while zx < zone.end.x:
			var zz := zone.position.y + CELL * 0.5
			while zz < zone.end.y:
				var pt := Vector2(zx, zz)
				var skip := false
				for a in avoid:
					if Vector2(a.x, a.z).distance_to(pt) < 1.0:
						skip = true
				if not skip:
					points.append(pt)
				zz += CELL
			zx += CELL
	var model: PackedFloat32Array = v.heights(json, keys, points)
	var space := root.get_world_3d().direct_space_state
	var mismatches := 0
	var both_solid := 0
	var both_void := 0
	var shown := 0
	for i in range(points.size()):
		var pt := points[i]
		var q := PhysicsRayQueryParameters3D.create(Vector3(pt.x, 12.0, pt.y), Vector3(pt.x, -12.0, pt.y))
		q.exclude = [p.get_rid()]
		var hit := space.intersect_ray(q)
		var phys_top := NAN if hit.is_empty() else float((hit["position"] as Vector3).y)
		var m := model[i]
		var ok := false
		if is_nan(m) and (is_nan(phys_top) or phys_top < -3.0):
			ok = true
			both_void += 1
		elif not is_nan(m) and not is_nan(phys_top) and absf(m - phys_top) < 0.03:
			ok = true
			both_solid += 1
		if not ok:
			mismatches += 1
			if shown < 6:
				print("   non coincide in (%.3f, %.3f): modello=%s fisica=%s" % [pt.x, pt.y, str(m), str(phys_top)])
				shown += 1
	check("%s: modello e fisica coincidono su %d punti" % [label, points.size()], mismatches == 0,
		"%d solidi, %d vuoti, %d differenze" % [both_solid, both_void, mismatches])
	check("%s: il campione contiene sia superfici sia vuoti" % label, both_solid > 100 and both_void > 5)


class LevelDataProbe:
	static func v3(a: Array) -> Vector3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
