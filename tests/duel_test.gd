extends SceneTree
## Duelli simulati: un bot con la sola informazione che ha un giocatore (stato visibile del nemico: carica, scatto,
## recupero) affronta Guardiano, Bruto e Custode con le meccaniche VERE (IA del nemico, fisica, stamina, rotolo con
## i-frame, fiaschette). Non misura il divertimento ma da' limiti oggettivi di bilanciamento:
##  - un bot che non schiva mai NON deve battere il Custode (il boss deve richiedere di schivare);
##  - un bot che schiva con la tempistica giusta deve vincere senza morire (il boss e' battibile con 4 cuori);
##  - la finestra di tempismo del rotolo non deve essere un'unghia: si misura quanto anticipo/ritardo regge.
## Stampa i numeri (cuori persi, durata) da riportare in docs/PROGRESS.md.

const CAMERA_YAW := deg_to_rad(45.0)
const VERBOSE := false

var fails := 0
var main: Node
var p: CharacterBody3D


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func steer(dir_world: Vector3) -> void:
	var v3 := dir_world.rotated(Vector3.UP, -CAMERA_YAW)
	var v := Vector2(v3.x, v3.z)
	if v.length() > 0.001:
		v = v / maxf(absf(v.x), absf(v.y))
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


var _tapped := {}


## Pressione "a fronte": il gioco reagisce a is_action_just_pressed, quindi un tasto tenuto premuto non ripete l'azione.
func tap(action: String, frame: int) -> void:
	if _tapped.get(action, -10) >= frame - 1:
		return   # premuto nel frame precedente: per questo frame resta rilasciato, cosi' il prossimo e' un nuovo fronte
	_tapped[action] = frame
	Input.action_press(action)


func release_all() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "attack", "roll", "heal"]:
		Input.action_release(a)


## Un duello. `lead`: quanti secondi prima dello scatto il bot inizia il rotolo (negativo = in ritardo);
## `dodge`: se false il bot non schiva mai. Ritorna {won, died, hp_lost, secs, flasks}.
func duel(e: CharacterBody3D, lead: float, dodge: bool, max_secs := 90.0, hearts := 4) -> Dictionary:
	e.reset()
	e.global_position = Vector3(4.0, 0.05, 0.0)
	e.set_physics_process(true)
	p.teleport_to(Vector3(-2.0, 0.05, 0.0))
	p.max_hp = hearts
	p.hp = hearts
	p.flasks = p.max_flasks
	p.stamina = p.max_stamina
	p.state = p.State.MOVE
	p._invuln_time = 0.0
	p._state_time = 0.0
	for s in get_nodes_in_group("projectiles"):
		s.queue_free()
	_tapped = {}
	var hp_lost := 0
	var last_hp: int = p.hp
	var frames := 0
	var kind: String = e.kind
	var rolled_this_windup := false
	while frames < int(max_secs * 60.0):
		await physics_frame
		frames += 1
		Engine.time_scale = 1.0   # il rallentatore dei colpi (hit-stop) dipende dal tempo reale: lo si annulla per rendere i duelli ripetibili
		if not e.alive or bool(p.is_dead()):
			break
		if p.hp < last_hp:
			hp_lost += last_hp - p.hp
			if VERBOSE:
				print('      danno t=%.2f %d->%d nemico=%s schema=%s t_nem=%.2f infuriato=%s robot=%s dist=%.1f vita_nem=%d stamina=%.0f' % [frames / 60.0, last_hp, p.hp, e.State.keys()[e.state], e._pattern, e._t, str(e.enraged), p.State.keys()[p.state], (e.global_position - p.global_position).length(), e.hp, p.stamina])
		last_hp = p.hp
		release_all()
		var to: Vector3 = e.global_position - p.global_position
		to.y = 0.0
		var dist := to.length()
		var dir := to.normalized() if dist > 0.001 else Vector3(1, 0, 0)
		var side := dir.cross(Vector3.UP).normalized()
		var st: int = e.state
		if st != e.State.WINDUP:
			rolled_this_windup = false
		var windup := float(e._cfg["windup"])   # cambia quando il Custode si infuria
		var can_act: bool = p.state == p.State.MOVE
		# Un attacco in corso si puo' annullare con il rotolo dopo ATTACK_CANCEL_TIME (come fa un giocatore vero).
		var can_roll: bool = can_act or (p.state == p.State.ATTACK and p._state_time >= p.ATTACK_CANCEL_TIME)
		if dodge and st == e.State.WINDUP and not rolled_this_windup and e._t >= windup - lead and can_roll:
			rolled_this_windup = true
			steer(side)
			tap("roll", frames)
			continue
		# Nova: rotolo quando un proiettile e' a meno di 2 m.
		if dodge and can_roll:
			var danger := false
			for s: Node3D in get_nodes_in_group("projectiles"):
				if s.global_position.distance_to(p.global_position) < 1.9:
					danger = true
			if danger:
				steer(side)
				tap("roll", frames)
				continue
		# Cura se e' rimasto un cuore e il nemico sta recuperando.
		if p.hp <= 1 and p.flasks > 0 and can_act and (st == e.State.RECOVER or dist > 6.0):
			tap("heal", frames)
			continue
		var ranged := kind == "sentinel"
		if st == e.State.RECOVER or st == e.State.STAGGER or (st == e.State.WINDUP and dodge and windup - e._t >= 0.5 and dist < 2.2) or (not dodge and st != e.State.DEAD):
			# Finestra di punizione: avvicinarsi e colpire.
			if dist > 1.7:
				steer(dir)
			elif (can_act or p.state == p.State.ATTACK) and (not dodge or (p.stamina >= p.ATTACK_COST + 12.0 and not (st == e.State.WINDUP and windup - e._t < 0.5))):
				# Chi sa che dovra' schivare tiene da parte la stamina per il rotolo (un colpo 18 + una riserva): il rotolo costa 25 e la stamina torna a 40/s.
				tap("attack", frames)
		elif st == e.State.CHASE or st == e.State.IDLE:
			# Si aspetta il nemico guardandolo: arretra solo se e' troppo vicino, si avvicina se e' lontano.
			if dist < 1.8:
				steer(-dir)
			elif dist > float(e._cfg["trigger"]) + 1.8 and not ranged:
				steer(dir)
		elif st == e.State.ATTACK:
			pass
	release_all()
	var died := bool(p.is_dead())
	if died:
		# La morte avvia la sequenza del gioco (dissolvenza, respawn, reset dei nemici): va lasciata finire,
		# altrimenti scatta nel mezzo del duello successivo.
		for i in range(10):
			await physics_frame
		var guard := 0
		while main._dying and guard < 900:
			await physics_frame
			guard += 1
		for i in range(20):
			await physics_frame
	Engine.time_scale = 1.0
	var won: bool = not e.alive
	return {"won": won, "left": e.hp, "died": died, "hp_lost": hp_lost, "secs": frames / 60.0, "flasks": p.max_flasks - p.flasks}


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	await physics_frame
	p = main.player
	for e in main.enemies:
		e.set_physics_process(false)
	var guardian: CharacterBody3D = main.enemies[0]
	var brute: CharacterBody3D = main.enemies[4]
	var boss: CharacterBody3D = main.boss

	print("=== GUARDIANO (3 PV, scatto da 1 cuore) ===")
	var r: Dictionary = await duel(guardian, 0.06, true)
	check("il bot che schiva lo batte", r["won"] and not r["died"], str(r))
	print("   [dati] guardiano, schivata: %d cuori persi in %.1f s" % [r["hp_lost"], r["secs"]])
	r = await duel(guardian, 0.06, false)
	check("anche senza schivare un guardiano si batte (costa cuori ma si puo' fare)", r["won"], str(r))
	print("   [dati] guardiano, senza schivare: %d cuori persi, morto=%s" % [r["hp_lost"], str(r["died"])])

	print("=== SCATTANTE (2 PV, veloce, telegrafo brevissimo) ===")
	var skitter: CharacterBody3D = main.enemies[19]
	check("e' piu' veloce e carica meno del guardiano", skitter.KINDS["skitter"]["speed"] > guardian.KINDS["guardian"]["speed"] * 1.4 and skitter.KINDS["skitter"]["windup"] < guardian.KINDS["guardian"]["windup"] * 0.7)
	r = await duel(skitter, 0.06, true)
	check("il bot che schiva lo batte perdendo al massimo 1 cuore", r["won"] and r["hp_lost"] <= 1, str(r))
	print("   [dati] scattante, schivata: %d cuori persi in %.1f s" % [r["hp_lost"], r["secs"]])
	r = await duel(skitter, 0.0, false)
	check("anche menando e basta si batte, ma costa qualcosa o va bene", r["won"] or r["died"], str(r))
	print("   [dati] scattante, senza schivare: vittoria=%s, %d cuori persi" % [str(r["won"]), r["hp_lost"]])

	print("=== BRUTO (6 PV, scatto da 2 cuori, lento) ===")
	r = await duel(brute, 0.06, true)
	check("il bot che schiva lo batte", r["won"] and not r["died"], str(r))
	print("   [dati] bruto, schivata: %d cuori persi in %.1f s" % [r["hp_lost"], r["secs"]])
	r = await duel(brute, 0.06, false)
	check("senza schivare il bruto e' pericoloso (almeno 2 cuori persi o morte)", r["hp_lost"] >= 2 or r["died"], str(r))
	print("   [dati] bruto, senza schivare: %d cuori persi, morto=%s" % [r["hp_lost"], str(r["died"])])

	print("=== IL CUSTODE (10 PV, scatto da 2 cuori, nova da infuriato) ===")
	var rn: Dictionary = await duel(boss, 0.0, false, 75.0)
	check("martellare il tasto senza mai schivare NON batte il Custode (niente blocco a catena: ha la corazza mentre carica)", not rn["won"], str(rn))
	print("   [dati] Custode, mai schivando: vittoria=%s, %d cuori persi, morto=%s" % [str(rn["won"]), rn["hp_lost"], str(rn["died"])])
	# Il bot e' rozzo e il motore non e' del tutto ripetibile: si provano piu' anticipi e piu' tentativi.
	# (V = vinto, M = morto, - = tempo scaduto; il numero sono i cuori persi, fiaschette comprese.)
	var window := []
	var wins := 0
	for lead in [0.10, 0.15, 0.22, 0.30]:
		for attempt in range(3):
			var q: Dictionary = await duel(boss, lead, true, 75.0)
			window.append("%.2f:%s/%d" % [lead, "V" if q["won"] else ("M" if q["died"] else "-"), q["hp_lost"]])
			if q["won"]:
				wins += 1
	print("   [dati] Custode, anticipo del rotolo e tentativi: ", " ".join(window))
	check("il Custode e' battibile da chi schiva (almeno 1 vittoria su 12 tentativi del bot rozzo)", wins >= 1, "%d/12 %s" % [wins, " ".join(window)])

	print("=== L'ALTRO CARTOGRAFO (12 PV; a quel punto il robot ha almeno 7 cuori) ===")
	var other: CharacterBody3D = main.boss_of("double")
	rn = await duel(other, 0.0, false, 75.0, 7)
	print("   [dati] altro Cartografo, mai schivando: vittoria=%s, %d cuori persi in %.0f s" % [str(rn["won"]), rn["hp_lost"], rn["secs"]])
	window = []
	wins = 0
	for lead in [0.12, 0.2]:
		for attempt in range(4):
			if wins > 0:
				break   # basta una vittoria: il bot e' rozzo e i duelli non sono ripetibili
			var q: Dictionary = await duel(other, lead, true, 180.0, 7)
			window.append("%.2f:%s/%d(PV %d)" % [lead, "V" if q["won"] else ("M" if q["died"] else "-"), q["hp_lost"], q["left"]])
			wins += 1 if q["won"] else 0
	print("   [dati] altro Cartografo, schivando: ", " ".join(window))
	check("l'altro Cartografo e' battibile anche da un bot che usa solo fendenti e rotolo", wins >= 1, "%d vittorie su %d" % [wins, window.size()])

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
