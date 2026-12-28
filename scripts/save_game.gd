extends RefCounted
## Salvataggio dei progressi: tre posti (user://save.json, save2.json, save3.json), ognuno col suo taccuino.
## Scrittura atomica: prima su un file temporaneo, poi rinominato, cosi' un crash a meta' scrittura non corrompe mai
## il salvataggio buono; quello precedente resta come copia (.bak) e si usa da solo se il file risulta illeggibile.
## Nei test (--carto-test) e' DISATTIVATO a meno di passare --carto-savetest, per non far
## filtrare lo stato di un test nel successivo.

const Stamps := preload("res://scripts/stamps.gd")
const Paths := preload("res://scripts/paths.gd")
const SafeFile := preload("res://scripts/safe_file.gd")
const VERSION := 2
const SLOTS := 3

## Il posto in uso (1..SLOTS). Il menu lo sceglie; all'avvio e' l'ultimo giocato.
static var slot := 1


static func enabled() -> bool:
	var args := OS.get_cmdline_user_args()
	if args.has("--carto-new-game"):
		return false
	return not Paths.is_test() or args.has("--carto-savetest")


static func path(n := 0) -> String:
	return Paths.user_file("save%s.json" % _suffix(n))


static func notebook_path(n := 0) -> String:
	return Paths.user_file("notebook%s.json" % _suffix(n))


## Il primo posto conserva i nomi di quando ce n'era uno solo.
static func _suffix(n: int) -> String:
	var k := slot if n == 0 else n
	return "" if k <= 1 else str(k)


static func write(data: Dictionary) -> bool:
	var payload := data.duplicate(true)
	payload["version"] = VERSION
	payload["saved_at"] = Time.get_unix_time_from_system()
	return SafeFile.write(path(), payload)


## Dizionario vuoto se non c'e' un salvataggio valido (assente, illeggibile o di un'altra versione).
## Se il file e' rotto ma la copia e' buona, vale la copia: si perde al massimo l'ultimo salvataggio.
static func read(n := 0) -> Dictionary:
	var p := path(n)
	var d := _parse(p)
	if d.is_empty():
		d = _parse(p + ".bak")
		if not d.is_empty():
			push_warning("Salvataggio illeggibile: si usa la copia di riserva.")
			d["restored"] = true
	return d


static func _parse(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var d := SafeFile.parse(p)
	if d.is_empty():
		push_warning("Salvataggio illeggibile: si riparte da capo.")
		return {}
	match _num(d, "version", -1):
		VERSION:
			return d
		1:
			return _migrate_v1(d)
		_:
			push_warning("Salvataggio di un'altra versione: si riparte da capo.")
			return {}


## v1 salvava il checkpoint come coordinate; c'era un solo checkpoint (il santuario), quindi l'id e' "shrine".
static func _migrate_v1(d: Dictionary) -> Dictionary:
	var out := d.duplicate(true)
	out["checkpoint"] = "shrine"
	out["version"] = VERSION
	return out


## Libera un posto: partita, copia di riserva e taccuino. Un file che non si sa leggere (rotto, o di una versione piu'
## nuova del gioco) appare come posto vuoto: non si butta, si mette da parte come .rotto.
static func delete(n := 0) -> void:
	if FileAccess.file_exists(path(n)) and read(n).is_empty():
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path(n)), ProjectSettings.globalize_path(path(n) + ".rotto"))
	for p: String in [path(n), path(n) + ".bak", notebook_path(n), notebook_path(n) + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


static func used() -> Array[int]:
	var out: Array[int] = []
	for i in range(1, SLOTS + 1):
		if not read(i).is_empty():
			out.append(i)
	return out


## L'ultimo posto giocato (0 = nessuna partita salvata).
static func latest() -> int:
	var best := 0
	var when := -1.0
	for i: int in used():
		var v: Variant = read(i).get("saved_at", 0.0)
		var t := float(v) if (v is float or v is int) and is_finite(float(v)) else 0.0
		if t > when:
			best = i
			when = t
	return best


## Il primo posto libero (0 = tutti occupati). Un file illeggibile non conta come libero finche' ce n'e' uno vuoto davvero.
static func free_slot() -> int:
	var taken := used()
	for i in range(1, SLOTS + 1):
		if i not in taken and not FileAccess.file_exists(path(i)):
			return i
	for i in range(1, SLOTS + 1):
		if i not in taken:
			return i
	return 0


## Vero se in quella partita si e' arrivati in fondo (la scelta davanti all'ultimo foglio e' fatta).
static func finished(d: Dictionary) -> bool:
	var f: Variant = d.get("flags", [])
	return f is Array and (f.has("end_finish") or f.has("end_leave") or f.has("end_share"))


## Partita+: il mondo ricomincia, ma si tiene meta' di quello che si era guadagnato oltre ai valori di partenza.
static func begin_plus(n: int) -> void:
	var old := read(n)
	if old.is_empty():
		return
	var d := {"checkpoint": "shrine", "plus": clampi(_num(old, "plus", 0) + 1, 1, 9)}
	for f: Array in [["max_hp", 4, 1, 12], ["max_stamina", 100, 10, 260], ["max_flasks", 3, 1, 7], ["max_bombs", 3, 1, 8]]:
		var gained := maxi(0, _num(old, f[0], f[1]) - int(f[1]))
		d[f[0]] = mini(int(f[3]), int(f[1]) + int(gained / 2.0 / int(f[2])) * int(f[2]))   # con un tetto: i forzieri si ritrovano tutti
	var dug: Array = []
	var chests: Variant = old.get("chests_opened", [])
	var marks: Variant = old.get("flags", [])
	if marks is Array:
		for f: Variant in marks:
			if f is String and (f as String).begins_with("tr_"):
				dug.append((f as String).substr(3))
	var stamps := Stamps.owned(chests if chests is Array else [], dug)   # i timbri restano tutti: sono il bello del ricominciare
	var before: Variant = old.get("stamps_kept", [])
	if before is Array:
		for id: Variant in before:
			if id is String and id not in stamps:
				stamps.append(id)
	d["stamps_kept"] = stamps
	d["stamps"] = old["stamps"] if old.get("stamps") is Array else []
	var was := slot
	slot = n
	write(d)
	slot = was


static func _num(d: Dictionary, key: String, fallback: int) -> int:
	var v: Variant = d.get(key, fallback)
	return int(v) if (v is float or v is int) and is_finite(float(v)) else fallback
