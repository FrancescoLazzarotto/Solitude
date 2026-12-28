extends SceneTree
## La curva di difficolta': il bot medio affronta gli scontri del gioco nell'ordine in cui si incontrano, con i cuori, la
## stamina e le fiaschette che un giocatore avrebbe a quel punto (senza le ricompense facoltative). Si combatte nel cortile,
## spazio aperto: qui contano i nemici, non il terreno. Stampa una tabella da leggere; i limiti controllati sono larghi.

const Bot := preload("res://tests/bot.gd")
## [nome, nemici, cuori, stamina, fiaschette]
const STEPS := [
	["cortile", ["guardian"], 4, 100, 3],
	["altopiano", ["guardian", "guardian", "sentinel"], 4, 100, 3],
	["terrazza", ["brute"], 4, 100, 3],
	["archivio, ingresso", ["guardian", "guardian", "sentinel"], 5, 120, 3],
	["IL CUSTODE", ["warden"], 5, 120, 3],
	["fucina", ["guardian", "skitter", "skitter"], 5, 120, 3],
	["fucina, brace", ["brute", "sentinel"], 5, 120, 3],
	["fucina, tutti insieme", ["brute", "sentinel", "skitter", "guardian"], 5, 120, 3],
	["cisterna", ["guardian", "skitter", "sentinel"], 5, 120, 3],
	["gallerie", ["guardian", "skitter", "brute"], 6, 140, 4],
	["citta', ingresso", ["shield", "skitter"], 6, 140, 4],
	["chiuse, prima", ["skitter", "skitter"], 6, 140, 4],
	["chiuse, seconda", ["brute", "sentinel"], 6, 140, 4],
	["chiuse, terza", ["bomber", "shield", "sentinel"], 6, 140, 4],
	["LA DIGA", ["dam"], 6, 140, 4],
	["lanternai, prima", ["bomber", "sentinel"], 6, 140, 4],
	["lanternai, seconda", ["skitter", "mender", "sentinel"], 6, 140, 4],
	["IL FARO", ["beacon"], 6, 140, 4],
	["campane", ["shield", "skitter", "guardian"], 6, 140, 4],
	["campane, sud", ["mender", "sentinel", "skitter"], 6, 140, 4],
	["IL CAMPANARO", ["ringer"], 6, 140, 4],
	["prima arena", ["guardian", "shield", "skitter", "skitter"], 7, 150, 4],
	["seconda arena", ["zero", "bomber", "skitter", "mender"], 7, 150, 4],
	["L'ALTRO CARTOGRAFO", ["double"], 8, 160, 5],
	["margine, macchie", ["blot", "blot", "blot", "shield", "mender"], 7, 150, 4],
	["bosco, rovi", ["thorn", "thorn", "skitter", "mender"], 8, 160, 5],
	["IL CERVO DI ROVI", ["stag"], 8, 160, 5],
	["LA BANDERUOLA", ["vane"], 8, 160, 5],
	["saline, granchi", ["crab", "crab", "bomber"], 8, 160, 5],
	["LA REGINA DEL SALE", ["queen"], 8, 160, 5],
	["IL CAPITANO", ["captain"], 8, 160, 5],
	["IL BIANCO", ["blank"], 8, 160, 5],
]
var tries := 3        # --tries=N
var only := ""
var skill := "medio"  # --skill=principiante|medio|bravo (per misurare: i limiti controllati valgono per "medio")

var fails := 0
var main: Node
var p: CharacterBody3D


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tries="):
			tries = int(a.substr(8))
		elif a.begins_with("--skill="):
			skill = a.substr(8)
		elif a.begins_with("--only="):
			only = a.substr(7)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in range(3):
		await physics_frame
	p = main.player
	for e in main.enemies:
		e.set_physics_process(false)
	var total_wins := 0
	var hopeless := []
	var easy_start := true
	print("   [dati] %-24s %-8s %s" % ["scontro", "vinti", "cuori persi (su disponibili) e secondi"])
	for step: Array in STEPS:
		if only != "" and not str(step[0]).contains(only):   # --only=arena
			continue
		var wins := 0
		var cells := []
		for t in range(tries):
			var foes: Array = []
			for i in range((step[1] as Array).size()):
				var a := deg_to_rad(-60.0 + 120.0 * (float(i) + 0.5) / (step[1] as Array).size())
				var e: CharacterBody3D = main._spawn_enemy(Vector3(-2.0 + cos(a) * 6.0, 0.05, 1.0 + sin(a) * 4.5), step[1][i])
				foes.append(e)
			p.max_hp = step[2]
			p.max_stamina = step[3]
			p.max_flasks = step[4]
			p.heal_full()
			p.state = p.State.MOVE
			p.heavy = false
			p._invuln_time = 0.0
			p.teleport_to(Vector3(-4.5, 0.05, 1.0))
			for i in range(3):
				await physics_frame
			var bot := Bot.new(self, main, 1000 + t)
			bot.set_skill(skill)
			var r: Dictionary = await bot.fight(foes, 120.0)
			wins += 1 if r["won"] else 0
			cells.append("%s %d/%d %.0fs" % ["V" if r["won"] else ("M" if r["died"] else "tempo(%d)" % r["left"]), r["lost"], step[2] + 2 * step[4], r["secs"]])
			for e in foes:
				main.enemies.erase(e)
				main._bosses.erase(e)
				e.queue_free()
			if r["died"]:
				await bot.recover()
			await physics_frame
			for e in main.enemies:   # la morte li ha riportati in vita: qui restano fermi
				e.set_physics_process(false)
		total_wins += wins
		if wins == 0:
			hopeless.append(step[0])
		if step[0] in ["cortile"] and wins < tries:
			easy_start = false
		print("   [dati] %-24s %d/%d      %s" % [step[0], wins, tries, "   ".join(cells)])
	check("il primo scontro lo vince sempre", easy_start)
	check("nessuno scontro e' impossibile per un giocatore medio", hopeless.is_empty(), str(hopeless))
	var rate := 100.0 * total_wins / (STEPS.size() * tries)
	check("nel complesso vince almeno tre volte su quattro", rate >= 75.0, "%.0f%%" % rate)

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
