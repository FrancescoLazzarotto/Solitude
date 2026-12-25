extends SceneTree
## Ogni stanza ha la sua luce e la sua nebbia (dati del livello): il passaggio e' dolce e un teletrasporto e' istantaneo.

var fails := 0


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func phys(n: int) -> void:
	for i in range(n):
		await physics_frame


func cdist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func near(a: Color, b: Color, eps := 0.02) -> bool:
	return absf(a.r - b.r) < eps and absf(a.g - b.g) < eps and absf(a.b - b.b) < eps


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await phys(5)
	var p: CharacterBody3D = main.player
	for e in main.enemies:
		e.set_physics_process(false)
	var env: Environment = main._env

	print("=== ZONE ===")
	for c: Array in [[Vector3(0, 0, 0), ""], [Vector3(8, 0, -14), ""], [Vector3(2, 0, -30), "hall"], [Vector3(20, 0, -32), "forge"], [Vector3(-20, 0, 0), "cistern"], [Vector3(0, 0, 15), "vault"], [Vector3(20, 0, 4), "serra"], [Vector3(-18, 0, -24), "obs"]]:
		check("zone_at%s = '%s'" % [str(c[0]), c[1]], main.zone_at(c[0]) == c[1], main.zone_at(c[0]))

	print("=== COLORI ===")
	var courtyard: Color = env.ambient_light_color
	check("nel cortile la luce e' quella di base", near(courtyard, main._soften(main._tint_default["ambient"], Color(0.9, 1.0, 1.2), 0.55)))
	p.teleport_to(Vector3(20, 0.05, -32))
	main._snap_camera()
	var forge_amb: Color = main._soften(Color(0.78, 0.5, 0.38), Color(0.9, 1.0, 1.2), 0.55)
	check("teletrasporto nella fonderia: colori subito quelli della fonderia", near(env.ambient_light_color, forge_amb) and near(env.fog_light_color, Color(0.13, 0.05, 0.03)))
	check("la fonderia e' piu' calda del cortile (piu' rosso che blu)", env.ambient_light_color.r > env.ambient_light_color.b and courtyard.b > courtyard.r)
	p.teleport_to(Vector3(-20, 0.05, 0))
	main._snap_camera()
	check("la cisterna e' fredda (piu' blu che rosso)", env.ambient_light_color.b > env.ambient_light_color.r)
	# Passaggio dolce: dal cortile a una stanza, a gioco in corso, i colori non saltano in un frame.
	p.teleport_to(Vector3(0, 0.05, 0))
	main._snap_camera()
	var before := env.ambient_light_color
	p.global_position = Vector3(20, 0.05, -32)
	main._update_tint(0.016)
	var after1 := env.ambient_light_color
	check("un frame dopo l'ingresso la luce si e' mossa solo un poco", cdist(after1, before) > 0.0 and cdist(after1, forge_amb) > 0.1, str(after1))
	for i in range(240):
		main._update_tint(0.016)
	check("dopo qualche secondo e' arrivata", near(env.ambient_light_color, forge_amb))
	check("anche la luce del sole si e' scaldata", main._sun.light_color.g < 0.8)

	print("=== TITOLO DELLA STANZA ===")
	var Main = load("res://scripts/main.gd")
	check("ogni stanza dei dati ha un nome da mostrare", ["hall", "forge", "cistern", "vault", "serra", "obs"].all(func(z): return Main.zone_title(z) != ""))
	check("il cortile e i corridoi non hanno titolo", Main.zone_title("") == "")
	var hud = main.hud
	p.teleport_to(Vector3(0, 0.05, 0))
	main._zone_shown = ""
	main._zone_outside_t = 0.0
	hud._zone.modulate.a = 0.0
	for i in range(60):
		main._update_zone_title(0.016)
	check("restare nel cortile non mostra nulla", hud._zone.text == "" or hud._zone.modulate.a == 0.0)
	p.global_position = Vector3(20, 0.05, -32)
	for i in range(20):
		main._update_zone_title(0.016)
	check("sfiorare una stanza per un attimo non fa comparire il titolo", main._zone_shown == "")
	for i in range(40):
		main._update_zone_title(0.016)
	check("restando, compare il titolo della fonderia", main._zone_shown == "forge" and hud._zone.text == "La Fucina")
	hud._zone.text = "-"
	for i in range(200):
		main._update_zone_title(0.016)
	check("restare nella stessa stanza non lo ripete", hud._zone.text == "-")
	p.global_position = Vector3(0, 0.05, 0)
	for i in range(300):
		main._update_zone_title(0.016)
	check("dopo qualche secondo fuori dalle stanze si puo' riannunciare", main._zone_shown == "")
	p.global_position = Vector3(-20, 0.05, 0)
	for i in range(60):
		main._update_zone_title(0.016)
	check("e entrando in un'altra stanza cambia il titolo", hud._zone.text == "La Cisterna")

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
