extends SceneTree
## Suggerimenti: compaiono una volta sola, al momento giusto, senza coprire altri messaggi, e si salvano.

var fails := 0
var main: Node
var p: CharacterBody3D


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	p = main.player
	for e in main.enemies:
		e.set_physics_process(false)
	var tips = main.tips
	var hud = main.hud
	# Lontano da tutti: niente da dire.
	await create_timer(0.1).timeout
	hud._toast_until_ms = 0
	p.teleport_to(Vector3(0, 0.05, 7.5))
	tips.update(hud, p, main.enemies, 1.0)
	check("all'inizio, lontano dai nemici, nessun suggerimento", tips.seen.is_empty())

	print("=== HUD ===")
	check("la riga dei comandi e' ancorata al bordo basso (non a un pixel fisso)", hud._help.anchor_top == 1.0 and hud._help.anchor_bottom == 1.0 and hud._help.offset_top < 0.0)
	var vp := root.get_visible_rect().size
	check("e sta dentro lo schermo (qualunque sia la finestra)", hud._help.get_global_rect().end.y <= vp.y + 1.0 and hud._help.get_global_rect().position.y >= vp.y - 60.0, str(hud._help.get_global_rect()))

	print("=== SCHIVATA ===")
	var g: CharacterBody3D = main.enemies[0]
	g.global_position = p.global_position + Vector3(3, 0, 0)
	g.state = g.State.WINDUP
	tips.update(hud, p, main.enemies, 1.0)
	check("un nemico che si carica vicino: suggerisce di rotolare", tips.has_seen("dodge") and hud._toast.text.contains("rotola"), hud._toast.text)
	check("e un messaggio e' a schermo", hud.toast_active())
	tips.seen.clear()
	tips.update(hud, p, main.enemies, 1.0)
	check("finche' un messaggio e' a schermo non ne arriva un altro", tips.seen.is_empty())
	hud._toast_until_ms = 0
	tips.update(hud, p, main.enemies, 1.0)
	check("poi si", tips.has_seen("dodge"))
	hud._toast.text = ""
	hud._toast_until_ms = 0
	tips.update(hud, p, main.enemies, 1.0)
	check("una volta visto non si ripete", hud._toast.text == "")
	g.state = g.State.IDLE
	g.global_position = Vector3(0, 0.05, -2)

	print("=== CORAZZA E CURA ===")
	var brute: CharacterBody3D = main.enemies[4]
	brute.global_position = p.global_position + Vector3(0, 0, -4)
	brute.state = brute.State.CHASE
	hud._toast_until_ms = 0
	tips.update(hud, p, main.enemies, 1.0)
	check("il bruto che ti insegue: suggerisce come battere la corazza", tips.has_seen("armor"), str(tips.seen))
	brute.state = brute.State.IDLE
	brute.global_position = Vector3(0, 2.05, -17)
	hud._toast_until_ms = 0
	p.hp = 1
	tips.update(hud, p, main.enemies, 1.0)
	check("con un cuore solo suggerisce la fiaschetta", tips.has_seen("heal") and hud._toast.text.contains("Q"), hud._toast.text)
	hud._toast_until_ms = 0
	p.hp = p.max_hp
	tips.update(hud, p, main.enemies, 10.0)
	check("la mappa non si suggerisce subito", not tips.has_seen("map"))
	tips.update(hud, p, main.enemies, 60.0)
	check("prima spiega la catena di colpi, a chi non l'ha scoperta", tips.has_seen("combo"))
	hud._toast_until_ms = 0
	tips.update(hud, p, main.enemies, 100.0)
	check("ma dopo un po' di gioco si", tips.has_seen("map"))

	print("=== DISPOSITIVO ===")
	tips.device = "kb"
	check("da tastiera: Spazio e Q", tips.text_for("dodge").contains("Spazio") and tips.text_for("heal").contains("Q"))
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_A
	jb.pressed = true
	tips.note_event(jb)
	check("un tasto del pad cambia i testi: B e RB, niente {segnaposto}", tips.device == "pad" and tips.text_for("dodge").contains("(B)") and tips.text_for("heal").contains("RB") and not tips.text_for("map").contains("{"), tips.text_for("map"))
	var k := InputEventKey.new()
	k.keycode = KEY_W
	k.pressed = true
	tips.note_event(k)
	check("e un tasto della tastiera li riporta", tips.device == "kb")
	var jm := InputEventJoypadMotion.new()
	jm.axis_value = 0.1
	tips.note_event(jm)
	check("un tremolio dello stick (sotto la zona morta) non cambia dispositivo", tips.device == "kb")
	tips.device = "touch"
	check("su touch: i nomi dei pulsanti a schermo", tips.text_for("heal").contains("pulsante della fiaschetta"))
	tips.device = "kb"
	for id: String in tips.TIPS.keys():
		for dev: String in tips.LABELS.keys():
			tips.device = dev
			if tips.text_for(id).contains("{"):
				check("nessun segnaposto rimasto (%s/%s)" % [id, dev], false)
	tips.device = "kb"

	print("=== SALVATAGGIO ===")
	var data: Dictionary = main.get_save_data()
	check("i suggerimenti visti stanno nel salvataggio", data.has("tips") and (data["tips"] as Array).size() == 5, str(data.get("tips")))
	tips.deserialize(["dodge", "inventato", 5, null, "dodge"])
	check("id sconosciuti, tipi sbagliati e doppioni vengono scartati", tips.seen.size() == 1 and tips.seen[0] == "dodge", str(tips.seen))
	tips.deserialize("non una lista")
	check("un valore che non e' una lista vale 'nessuno'", tips.seen.is_empty())
	main.apply_save_data({"tips": ["map", "heal"]})
	check("il caricamento ripristina i suggerimenti visti", tips.has_seen("map") and tips.has_seen("heal") and not tips.has_seen("dodge"))

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
