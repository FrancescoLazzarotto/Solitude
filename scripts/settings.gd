extends RefCounted
## Opzioni del giocatore (user://settings.json): volumi (generale, musica, effetti), schermo intero e modalita' assistita.
## Valori ostili o di tipo sbagliato vengono ricondotti a valori sensati; un file illeggibile significa "predefiniti".
## Nei test (--carto-test) il file sta in user://test/, come gli altri.

const Paths := preload("res://scripts/paths.gd")

const DEFAULTS := {"master": 1.0, "music": 1.0, "sfx": 1.0, "fullscreen": false, "assist": false}
const VOLUME_KEYS := ["master", "music", "sfx"]
const BUS_OF := {"master": &"Master", "music": &"Music", "sfx": &"SFX"}

static var current: Dictionary = {}


static func path() -> String:
	return Paths.user_file("settings.json")


## Riconduce qualunque dizionario a opzioni valide (volumi 0..1, schermo intero booleano).
static func sanitize(d: Variant) -> Dictionary:
	var out := DEFAULTS.duplicate()
	if not (d is Dictionary):
		return out
	for k: String in VOLUME_KEYS:
		var v: Variant = (d as Dictionary).get(k, out[k])
		if (v is float or v is int) and is_finite(float(v)):
			out[k] = clampf(float(v), 0.0, 1.0)
	var fs: Variant = (d as Dictionary).get("fullscreen", false)
	out["fullscreen"] = fs if fs is bool else false
	var asv: Variant = (d as Dictionary).get("assist", false)
	out["assist"] = asv if asv is bool else false
	return out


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


## Applica volumi e schermo. I bus che non esistono (audio disattivato) vengono saltati.
static func apply() -> void:
	if current.is_empty():
		load_settings()
	for k: String in VOLUME_KEYS:
		var idx := AudioServer.get_bus_index(BUS_OF[k])
		if idx != -1:
			AudioServer.set_bus_volume_db(idx, to_db(float(current[k])))
	if not Paths.is_test() and DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if bool(current["fullscreen"]) else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
