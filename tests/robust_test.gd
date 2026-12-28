extends SceneTree
## Cose che vanno storte: file troncati, svuotati, spariti o scritti a mano da un burlone; chiusure improvvise.
## Il gioco deve ripartire dalla copia buona e non deve MAI uscire un errore di script. Va lanciato con --carto-savetest.
## `--save-forever`: scrive salvataggi a ciclo continuo (lo uccide da fuori tests/kill_save.ps1); `--save-check`: controlla cosa e' rimasto.

const SafeFile := preload("res://scripts/safe_file.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const Settings := preload("res://scripts/settings.gd")
const Profile := preload("res://scripts/profile.gd")

var fails := 0
var ear: Logger


func check(name: String, cond: bool, extra := "") -> void:
	if not cond:
		fails += 1
	print(("PASS  " if cond else "FAIL  ") + name + ("   " + extra if extra != "" else ""))


func raw(p: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func gone(p: String) -> void:
	for x: String in [p, p + ".bak", p + ".tmp", p + ".rotto"]:
		if FileAccess.file_exists(x):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(x))


## Un valore che nessuno si aspetta li'.
func nasty(rng: RandomNumberGenerator) -> Variant:
	var all := [null, [], {}, true, -1, 0, 1e300, -1e300, 9.3e18, "", "NaN", "🗺️", "x".repeat(5000), [[]], [null, 3, {}], {"a": [1]}, [1e300, -5], ["warden", "warden", "", null], 0.5, "-7", [["a", "b"]], {"x": 1, "y": {"z": []}}]
	return all[rng.randi() % all.size()]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--save-forever"):
		var n := 0
		while true:
			n += 1
			SaveGame.write({"checkpoint": "hall", "n": n, "keys": ["lantern"], "explored": "A".repeat(20000)})
			if n == 1:
				print("SCRIVO")
	if args.has("--save-check"):
		var d := SaveGame.read()
		print("RESTA %d %s" % [int(d.get("n", -1)), "copia" if d.get("restored", false) else "principale"])
		quit(0 if d.has("n") and str(d["explored"]).length() == 20000 else 1)
		return
	await process_frame
	ear = root.get_node("Diary").Ear.new()
	OS.add_logger(ear)

	print("=== FILE ROTTI ===")
	var p := SaveGame.path()
	gone(p)
	SaveGame.write({"n": 1})
	SaveGame.write({"n": 2})
	var good := FileAccess.get_file_as_bytes(p)
	var bad := 0
	for cut in range(good.size() - 1):   # troncato in ogni punto possibile
		raw(p, good.slice(0, cut))
		if SaveGame.read().get("n") != 1.0:
			bad += 1
	check("troncato in qualunque punto: si riparte dalla copia", bad == 0, "%d casi su %d" % [bad, good.size()])
	var zeros := PackedByteArray()
	zeros.resize(good.size())
	raw(p, zeros)
	check("riempito di zeri (corrente saltata): si riparte dalla copia", SaveGame.read().get("n") == 1.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	check("file sparito: si riparte dalla copia, e il posto risulta occupato", SaveGame.read().get("n") == 1.0 and 1 in SaveGame.used() and SaveGame.free_slot() == 2)
	raw(p, "{\"version\": [], \"n\": 1}".to_utf8_buffer())
	check("versione senza senso: si riparte dalla copia", SaveGame.read().get("n") == 1.0)
	raw(p + ".tmp", "robaccia".to_utf8_buffer())
	check("un temporaneo rimasto a meta' non disturba", SaveGame.write({"n": 3}) and SaveGame.read().get("n") == 3.0)
	raw(p, "{\"version\": 99, \"n\": 7}".to_utf8_buffer())
	raw(p + ".bak", "...".to_utf8_buffer())
	check("di una versione futura: non si legge", SaveGame.read().is_empty())
	SaveGame.delete()
	check("ma ricominciando in quel posto si mette da parte, non si butta", FileAccess.get_file_as_string(p + ".rotto").contains("99") and not FileAccess.file_exists(p))
	gone(p)
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(p + ".tmp"))   # la scrittura e' impossibile
	check("se non si puo' scrivere lo dice, senza errori", not SaveGame.write({"n": 4}))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p + ".tmp"))

	print("=== SALVATAGGI SCRITTI DA UN BURLONE ===")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in range(3):
		await physics_frame
	for e in main.enemies:
		e.set_physics_process(false)
	for k: String in ["lantern", "cog", "sigil", "bombs", "hook"]:
		main.grant_key(k, true)
	var whole: Dictionary = JSON.parse_string(JSON.stringify(main.get_save_data()))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var broken := ""
	for i in range(260):
		var d := whole.duplicate(true)
		var touched: Array = d.keys() if i < 24 else []
		if i < 24:   # tutti i campi insieme
			for k: String in touched:
				d[k] = nasty(rng)
		else:
			for j in range(1 + rng.randi() % 4):
				var k: String = d.keys()[rng.randi() % d.size()]
				touched.append(k)
				if d[k] is Array and not d[k].is_empty() and rng.randf() < 0.5:
					d[k][rng.randi() % d[k].size()] = nasty(rng)
				elif rng.randf() < 0.15:
					d.erase(k)
				else:
					d[k] = nasty(rng)
		main.apply_save_data(d)
		var pl: Node3D = main.player
		if not pl.global_position.is_finite() or pl.hp < 1 or pl.hp > pl.max_hp or not is_finite(pl.stamina) or main.play_time < 0.0:
			broken = "%s -> vita %d, posto %s" % [touched, pl.hp, pl.global_position]
			break
		if not ear.errors.is_empty():
			broken = str(touched)
			break
		Settings.sanitize(d)
		load("res://scripts/menu.gd").save_info(d)
	check("260 salvataggi assurdi: la partita si apre sempre, senza errori", broken == "", broken)
	for i in range(8):
		await physics_frame
	var again: Dictionary = JSON.parse_string(JSON.stringify(main.get_save_data()))
	main.apply_save_data(again)
	check("e dopo si salva e si riprende ancora", again["keys"].has("lantern"))

	print("=== OPZIONI, PROFILO, TACCUINO ===")
	var odd := 0
	for i in range(300):
		var s: Dictionary = Settings.DEFAULTS.duplicate(true)
		for k: String in s:
			if rng.randf() < 0.4:
				s[k] = nasty(rng)
		var clean: Dictionary = Settings.sanitize(s)
		for k: String in Settings.DEFAULTS:
			if typeof(clean[k]) != typeof(Settings.DEFAULTS[k]):
				odd += 1
		Profile.sanitize({"trophies": nasty(rng), "bosses": {"warden": nasty(rng)}, "times": {"all": nasty(rng), "x": 1}})
		main.notebook._sketch.from_data([nasty(rng), [nasty(rng), [nasty(rng), 1.0], [1.0, 2.0]]])
	check("valori assurdi: ogni opzione torna del tipo giusto", odd == 0, str(odd))
	raw(SaveGame.notebook_path(), "{\"notes\": [1], \"strokes\": 5".to_utf8_buffer())
	main.notebook._load()
	gone(Profile.path())
	raw(Profile.path(), "]".to_utf8_buffer())
	Profile.data = {}
	check("un profilo illeggibile vale vuoto", Profile.open()["trophies"].is_empty())
	Profile.unlock("lantern")
	Profile.unlock("core")
	raw(Profile.path(), good.slice(0, 5))
	Profile.data = {}
	check("e se si rompe dopo, restano gli obiettivi della copia", Profile.has("lantern"))
	main.queue_free()
	for i in range(3):
		await process_frame
	check("nessun errore di script in tutto il collaudo", ear.errors.is_empty(), "\n".join(ear.errors.keys().slice(0, 6)))
	OS.remove_logger(ear)

	print("=== RAPPORTO DIAGNOSTICO ===")
	var diary: Node = root.get_node("Diary")
	diary.begin()
	diary.where = func() -> String: return "nella Fucina"
	diary.write()
	var text := FileAccess.get_file_as_string(diary.path())
	check("dice versione, sistema e dove si era", text.contains(str(ProjectSettings.get_setting("application/config/version"))) and text.contains(OS.get_name()) and text.contains("nella Fucina"))
	var user := OS.get_environment("USERNAME")
	check("e non contiene nomi utente ne' percorsi personali", (user == "" or not text.contains(user)) and not text.contains("Users"))
	diary.begin()   # come un avvio dopo una chiusura di colpo
	check("dopo una chiusura di colpo se ne accorge e conserva il rapporto", diary.crashed and FileAccess.get_file_as_string(diary.old_path()).contains("nella Fucina"))
	push_error("errore di prova, fatto apposta")
	diary.write()
	check("gli errori finiscono nel rapporto", FileAccess.get_file_as_string(diary.path()).contains("errore di prova"))
	diary.finish()
	diary.begin()
	check("dopo una chiusura normale non dice niente", not diary.crashed)
	diary.finish()
	for f: String in [p, SaveGame.notebook_path(), Profile.path()]:
		gone(f)

	print("=== RIEPILOGO ===")
	print("FALLITI: ", fails)
	quit(fails)
