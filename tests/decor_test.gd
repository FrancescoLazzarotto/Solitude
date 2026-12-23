extends SceneTree
## Decorazioni: tipi noti, tutte sopra un pavimento vero (modello Rust con tutte le chiavi), poche draw call
## (un MultiMesh per aspetto), nessuna collisione, e un livello senza `decor` funziona.

const Decor := preload("res://scripts/decor.gd")

var fails := 0


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func _initialize() -> void:
	var json := FileAccess.get_file_as_string("res://levels/slice.json")
	var level: Dictionary = JSON.parse_string(json)
	var items: Array = level.get("decor", [])
	check("il livello ha decorazioni (una settantina o piu')", items.size() >= 60, str(items.size()))

	print("=== DATI ===")
	var bad_kind := 0
	var floating := 0
	var shown := 0
	var pts := PackedVector2Array()
	for d: Dictionary in items:
		if not Decor.known_kinds().has(str(d["kind"])):
			bad_kind += 1
		pts.append(Vector2(float(d["pos"][0]), float(d["pos"][2])))
	check("tutti i tipi sono noti", bad_kind == 0)
	if ClassDB.class_exists("CartoLevel"):
		var v: RefCounted = ClassDB.instantiate("CartoLevel")
		var all_keys := PackedStringArray(["lantern", "lever", "cog", "sigil", "warden", "forge", "ember", "glyphs", "lens", "core", "bombs", "hook", "beam", "w1", "w2", "w3", "light", "bells", "arena1", "arena2", "tower", "double"])
		var hs: PackedFloat32Array = v.heights(json, all_keys, pts)
		for i in range(items.size()):
			var y := float(items[i]["pos"][1])
			if is_nan(hs[i]) or absf(hs[i] - y) > 0.45:
				floating += 1
				if shown < 5:
					print("   fuori posto: ", items[i], " pavimento=", hs[i])
					shown += 1
		check("ogni decorazione poggia su un pavimento (nessuna nel vuoto o dentro un muro)", floating == 0, "%d fuori posto" % floating)
	else:
		print("   (estensione nativa assente: controllo dei pavimenti saltato)")

	print("=== COSTRUZIONE ===")
	var holder := Node3D.new()
	root.add_child(holder)
	var made: Array[MultiMeshInstance3D] = Decor.build(holder, items, func(c: Color, e: float) -> Material:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		return m)
	var total := 0
	for mi in made:
		total += mi.multimesh.instance_count
	check("poche draw call: al massimo %d gruppi" % Decor.MAX_GROUPS, made.size() > 0 and made.size() <= Decor.MAX_GROUPS, str(made.size()))
	check("ogni pezzo e' un'istanza (almeno quante le decorazioni)", total >= items.size(), "%d istanze" % total)
	var has_body := false
	for n in holder.find_children("*", "CollisionObject3D", true, false):
		has_body = true
	check("le decorazioni non hanno collisione", not has_body)
	var hostile := Decor.build(holder, [5, "x", {"kind": "inventato", "pos": [0, 0, 0]}, {"kind": "plant", "pos": "no"}, {"kind": "plant", "pos": [1, 0]}, {"kind": "plant", "pos": [0, 0, 0], "scale": 1000, "color": "rosso"}], func(c: Color, e: float) -> Material: return StandardMaterial3D.new())
	var n_hostile := 0
	for mi in hostile:
		n_hostile += mi.multimesh.instance_count
	check("dati ostili: ignorati o ricondotti (una sola pianta valida)", n_hostile == 1, str(n_hostile))
	check("scala limitata (1000 diventa 3, 0 diventa 0.3, testo diventa 1)", Decor.scale_of({"scale": 1000}) == 3.0 and Decor.scale_of({"scale": 0}) == 0.3 and Decor.scale_of({"scale": "x"}) == 1.0 and Decor.scale_of({}) == 1.0)
	check("un elenco vuoto non crea nulla", Decor.build(holder, [], func(c: Color, e: float) -> Material: return null).is_empty())

	print("=== NEL GIOCO ===")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	check("il livello costruito ha i gruppi di decorazioni", main.decor_nodes.size() > 0 and main.decor_nodes.size() <= Decor.MAX_GROUPS, str(main.decor_nodes.size()))

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
