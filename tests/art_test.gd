extends SceneTree
## Grafica procedurale: facce orientate verso l'esterno, serrature del colore della chiave, varco nei muri che segue
## il robot, animazioni che non toccano la fisica.

const MeshKit := preload("res://scripts/mesh_kit.gd")
const LevelArt := preload("res://scripts/level_art.gd")

var fails := 0


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


## Triangoli di una mesh convessa centrata in `c` con la normale (o l'ordine dei vertici) rivolta verso l'interno.
func inward(mesh: Mesh, c: Vector3) -> int:
	var arr := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var bad := 0
	for i in range(0, v.size(), 3):
		var out := (v[i] + v[i + 1] + v[i + 2]) / 3.0 - c
		var winding := (v[i + 2] - v[i]).cross(v[i + 1] - v[i])   # senso orario = fronte in Godot
		if n[i].dot(out) <= 0.0 or winding.dot(out) <= 0.0:
			bad += 1
	return bad


func _initialize() -> void:
	print("=== MESH ===")
	var k := MeshKit.new()
	k.box(Vector3(1.0, 0.6, 0.8), 0.1)
	var box := k.mesh()
	check("scatola smussata: 44 triangoli, tutti verso l'esterno", box.surface_get_array_len(0) == 44 * 3 and inward(box, Vector3.ZERO) == 0, "%d vertici, %d rovesciati" % [box.surface_get_array_len(0), inward(box, Vector3.ZERO)])
	check("e l'ingombro e' quello chiesto", box.get_aabb().size.is_equal_approx(Vector3(1.0, 0.6, 0.8)), str(box.get_aabb().size))
	for r: Array in [[0.5, 0.3], [0.4, 0.0], [0.0, 0.4]]:
		var f := MeshKit.new()
		f.frustum(r[0], r[1], 1.0, 8)
		var fm := f.mesh()
		check("tronco di cono %s: facce verso l'esterno" % str(r), inward(fm, Vector3(0, 0.5, 0)) == 0)
	check("un cancello non esce dalla sua collisione (a parte la traversa)", LevelArt.gate_mesh(Vector3(4, 2.6, 0.5)).get_aabb().size.x <= 4.01)

	print("=== NEL GIOCO ===")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in range(5):
		await physics_frame
	var colors: Dictionary = main._key_colors()
	var missing := []
	for id: String in main._gates:
		if not colors.has(main._gates[id]["opened_by"]):
			missing.append(id)
	check("ogni cancello ha il colore della sua chiave", missing.is_empty(), str(missing))
	check("il sigillo e' rosa come dice il testo del cancello", colors["sigil"].r > 0.9 and colors["sigil"].b > colors["sigil"].g)

	var p: CharacterBody3D = main.player
	main._process(0.016)
	var hero: Vector3 = main._stone_mats[0].get_shader_parameter("hero")
	check("il varco nei muri segue il robot", hero.distance_to(p.global_position) < 0.5, str(hero))

	for e in main.enemies:
		e.set_physics_process(false)
	Input.action_press("move_right")
	var moved := false
	for i in range(40):
		await physics_frame
		moved = moved or p._feet[0].position.distance_to(p._feet[1].position + Vector3(-0.28, 0, 0)) > 0.1
	Input.action_release("move_right")
	check("camminando i piedi si alternano", moved)
	for i in range(60):
		await physics_frame
	check("fermo, il corpo torna in posa", p._walk_blend == 0.0 and absf(p._rig.rotation.x) < 0.02 and absf(p._rig.position.y - p.RIG_Y) < 0.03)
	var y := p.global_position.y
	p._start_attack()
	check("il fendente accende la scia", p._slash.visible)
	for i in range(60):
		await physics_frame
	check("e poi si spegne, senza spostare il robot in quota", not p._slash.visible and absf(p.global_position.y - y) < 0.02)
	p._start_roll()
	for i in range(60):
		await physics_frame
	check("dopo il rotolo la scala del modello torna normale", p._rig.scale.distance_to(Vector3.ONE) < 0.05, str(p._rig.scale))

	print("=== PRATI E COSTE ===")
	var isle: RefCounted = load("res://scripts/isle_art.gd").new()
	check("levels/dress.bin corrisponde al livello (altrimenti: godot --headless --path . --script tools/bake_dress.gd -- --carto-test)", isle.load_baked())
	var caves: Node = main.get_node_or_null("CaveArt")
	check("le sette stanze attorno al cortile hanno la loro materia", caves != null and ["mine", "forge", "cistern", "hall", "obs", "serra", "vault"].all(func(z: String) -> bool: return main.get_children().any(func(n: Node) -> bool: return str(n.name).begins_with("Batch_ground_" + z))))
	check("cio' che le decora non ha collisioni", caves != null and caves.find_children("*", "CollisionObject3D", true, false).is_empty())
	check("la roccia sporge dal muro meno di mezzo metro", caves != null and (caves.get_node("Rocks") as MeshInstance3D).get_aabb().end.x < 30.05 and (caves.get_node("Rocks") as MeshInstance3D).get_aabb().position.z > -24.1)
	check("e contiene coste, erba, edera, cespugli e fiori", (isle.data["coasts"] as Array).size() > 10 and ["tuft", "bush", "flower", "ivy"].all(func(k: String) -> bool: return (isle.data["groups"] as Array).any(func(g: Dictionary) -> bool: return g["mesh"] == k and g["count"] > 0)))

	print("=== MESH GIA' PRONTE ===")
	var Bake: GDScript = load("res://scripts/mesh_bake.gd")
	Bake.ignore = true
	var fresh: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(fresh)
	await process_frame
	var file := FileAccess.open_compressed(Bake.PATH, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var stored: Dictionary = file.get_var()
	check("levels/meshes.bin e' aggiornato (tools/bake_dress.gd)", stored["meshes"] == Bake.made and stored["code"] == Bake._md5(Bake.CODE) and stored["level"] == Bake._md5(["res://levels/slice.json"]), "%d mesh, %d nel file" % [Bake.made.size(), stored["meshes"].size()])
	Bake.ignore = false
	fresh.free()

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
