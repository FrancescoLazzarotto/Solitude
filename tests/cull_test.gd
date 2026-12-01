extends SceneTree
## Ottimizzazione di rendering: i nemici lontani dal robot non si disegnano (niente draw call ne' ombre) e tornano
## visibili quando ci si avvicina. La logica (IA, danni) non cambia: qui si guarda solo il modello.

var fails := 0


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func phys(n: int) -> void:
	for i in range(n):
		await physics_frame


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(5)
	var p: CharacterBody3D = main.player
	var near_e: CharacterBody3D = main.enemies[0]     # cortile, vicino alla partenza
	var boss: CharacterBody3D = main.boss             # in fondo alla sala dell'archivio, a ~40 m
	var cistern: CharacterBody3D = main.enemies[13]   # il bruto in fondo alla cisterna (26 m)
	await phys(30)
	check("vicino al robot il modello si vede", near_e._model.visible)
	check("il Custode, a 40 m, non si disegna", not boss._model.visible)
	check("il bruto in fondo alla cisterna, a 26 m, nemmeno", not cistern._model.visible)
	check("ma la logica resta viva (il Custode e' vivo e in fisica)", boss.alive and boss.is_physics_processing())
	p.teleport_to(Vector3(2, 0.05, -29.0))
	await phys(30)
	check("avvicinandosi il Custode compare", boss._model.visible)
	check("e quelli ormai lontani spariscono", not near_e._model.visible)
	boss.reset()
	check("dopo reset() resta coerente (visibile, il robot e' vicino)", boss._model.visible)
	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
