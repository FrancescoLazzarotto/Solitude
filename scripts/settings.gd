extends RefCounted
## Opzioni del giocatore (user://settings.json): volumi (generale, musica, effetti), schermo intero e difficolta' (facile / normale / difficile).
## Valori ostili o di tipo sbagliato vengono ricondotti a valori sensati; un file illeggibile significa "predefiniti".
## Nei test (--carto-test) il file sta in user://test/, come gli altri.

const Paths := preload("res://scripts/paths.gd")
const Bindings := preload("res://scripts/bindings.gd")
const Lang := preload("res://scripts/lang.gd")

const DEFAULTS := {"master": 1.0, "music": 1.0, "sfx": 1.0, "fullscreen": false, "difficulty": "normal", "shake": 1.0, "vignette": true, "quality": "auto", "language": "auto", "ui_scale": 1.0, "signals": false, "puzzle_help": false, "invincible": false, "endless_stamina": false, "game_speed": 1.0, "bindings": {}}
const DIFFICULTIES := ["easy", "normal", "hard"]
const DIFFICULTY_NAMES := {"easy": "Facile", "normal": "Normale", "hard": "Difficile"}
## Risoluzione del 3D (l'interfaccia resta nitida): la leva piu' efficace su una GPU integrata.
const QUALITIES := ["auto", "high", "medium", "low"]
const QUALITY_NAMES := {"auto": "Automatica", "high": "Alta", "medium": "Media", "low": "Bassa"}
const QUALITY_SCALE := {"auto": 1.0, "high": 1.0, "medium": 0.8, "low": 0.62}
## Accessibilita'. Interruttori semplici, e due scale con pochi valori fissi.
const SWITCHES := ["signals", "puzzle_help", "invincible", "endless_stamina"]
const UI_SCALES := [1.0, 1.15, 1.3]
const SPEEDS := [1.0, 0.85, 0.7]
const VOLUME_KEYS := ["master", "music", "sfx"]
const UNIT_KEYS := ["master", "music", "sfx", "shake"]   # valori 0..1 (volumi e scuotimento della camera)
const BUS_OF := {"master": &"Master", "music": &"Music", "sfx": &"SFX"}

static var current: Dictionary = {}
## Livello della Partita+ in corso (0 = partita normale). Lo imposta Main prima di creare i nemici.
static var run_plus := 0
static var _applied_quality := ""
static var _applied_speed := 1.0


static func path() -> String:
	return Paths.user_file("settings.json")


## Riconduce qualunque dizionario a opzioni valide (volumi 0..1, schermo intero booleano).
static func sanitize(d: Variant) -> Dictionary:
	var out := DEFAULTS.duplicate()
	if not (d is Dictionary):
		return out
	for k: String in UNIT_KEYS:
		var v: Variant = (d as Dictionary).get(k, out[k])
		if (v is float or v is int) and is_finite(float(v)):
			out[k] = clampf(float(v), 0.0, 1.0)
	var fs: Variant = (d as Dictionary).get("fullscreen", false)
	out["fullscreen"] = fs if fs is bool else false
	out["bindings"] = Bindings.sanitize((d as Dictionary).get("bindings", {}))
	var vg: Variant = (d as Dictionary).get("vignette", true)
	out["vignette"] = vg if vg is bool else true
	var q: Variant = (d as Dictionary).get("quality", null)
	if q is String and QUALITIES.has(q):
		out["quality"] = q
	for k: String in SWITCHES:
		out[k] = (d as Dictionary).get(k, false) is bool and bool((d as Dictionary).get(k, false))
	out["ui_scale"] = _nearest_of(UI_SCALES, (d as Dictionary).get("ui_scale", 1.0))
	out["game_speed"] = _nearest_of(SPEEDS, (d as Dictionary).get("game_speed", 1.0))
	var lg: Variant = (d as Dictionary).get("language", null)
	if lg is String and Lang.LANGS.has(lg):
		out["language"] = lg
	var diff: Variant = (d as Dictionary).get("difficulty", null)
	if diff is String and DIFFICULTIES.has(diff):
		out["difficulty"] = diff
	elif (d as Dictionary).get("assist", false) == true:
		out["difficulty"] = "easy"   # migrazione: la vecchia "modalita' assistita" diventa il livello facile
	return out


static func _nearest_of(allowed: Array, v: Variant) -> float:
	var best: float = allowed[0]
	if (v is float or v is int) and is_finite(float(v)):
		for a: float in allowed:
			if absf(a - float(v)) < absf(best - float(v)):
				best = a
	return best


## Velocita' normale del gioco (il fermo-immagine dei colpi riparte da qui).
static func game_speed() -> float:
	return float(get_value("game_speed"))


## Difficolta' in uso ("easy" | "normal" | "hard").
static func difficulty() -> String:
	return str(get_value("difficulty"))


## Danno massimo che un singolo colpo toglie al robot (facile: 1 cuore; altrimenti nessun limite).
static func damage_cap() -> int:
	return 1 if difficulty() == "easy" else 99


## Punti vita di un nemico alla difficolta' in uso (facile: circa due terzi, difficile: una volta e mezza; sempre almeno 1).
static func enemy_hp(base: int) -> int:
	if run_plus > 0:
		base = int(ceil(base * (1.0 + 0.35 * mini(run_plus, 4))))
	match difficulty():
		"easy":
			return maxi(1, int(ceil(base * 0.66)))
		"hard":
			return maxi(1, int(ceil(base * 1.5)))
	return base


static func load_settings() -> Dictionary:
	var raw: Variant = null
	var p := path()
	if FileAccess.file_exists(p):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(p)) == OK:
			raw = json.data
	current = sanitize(raw)
	return current


static func get_value(key: String) -> Variant:
	if current.is_empty():
		load_settings()
	return current[key]


static func set_value(key: String, value: Variant) -> void:
	if current.is_empty():
		load_settings()
	var d := current.duplicate()
	d[key] = value
	current = sanitize(d)
	apply()


static func save_settings() -> bool:
	if current.is_empty():
		return true
	var final_path := path()
	var tmp := final_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(current, "  "))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(final_path)) == OK


static func to_db(v: float) -> float:
	return -80.0 if v <= 0.001 else linear_to_db(v)


## La lingua scelta; `--carto-lang=en` la forza (prove e schermate). Nei test "auto" e' sempre l'italiano.
static func apply_language() -> void:
	var choice := str(get_value("language"))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--carto-lang="):
			choice = a.get_slice("=", 1)
	Lang.use(Lang.resolve(choice, Paths.is_test()))


## Applica volumi e schermo. I bus che non esistono (audio disattivato) vengono saltati.
static func apply() -> void:
	if current.is_empty():
		load_settings()
	for k: String in VOLUME_KEYS:
		var idx := AudioServer.get_bus_index(BUS_OF[k])
		if idx != -1:
			AudioServer.set_bus_volume_db(idx, to_db(float(current[k])))
	Bindings.apply(current["bindings"])
	apply_language()
	var tree := Engine.get_main_loop() as SceneTree
	if _applied_speed != game_speed():
		_applied_speed = game_speed()
		Engine.time_scale = _applied_speed
	if tree != null and tree.root != null:
		if not is_equal_approx(tree.root.content_scale_factor, float(current["ui_scale"])):
			tree.root.content_scale_factor = float(current["ui_scale"])   # scritte, cuori e finestre; il 3D non cambia
		if _applied_quality != current["quality"]:   # cambiare il volume non deve annullare la regolazione automatica
			_applied_quality = current["quality"]
			tree.root.scaling_3d_scale = float(QUALITY_SCALE[_applied_quality])
			# Ombre piu' fitte solo con "Alta": costano il 6% del fotogramma e la differenza si vede poco.
			RenderingServer.directional_shadow_atlas_set_size(4096 if _applied_quality == "high" else 2048, true)
	if not Paths.is_test() and DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(current["fullscreen"]) else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
