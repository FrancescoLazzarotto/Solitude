extends RefCounted
## Cio' che resta del giocatore al di la' delle singole partite (user://profile.json): obiettivi, guardiani gia' battuti,
## tempi della sfida. Gli obiettivi si ricavano dallo stato della partita (`earned`), cosi' una partita cominciata prima
## che esistessero li sblocca lo stesso al primo salvataggio.

const Paths := preload("res://scripts/paths.gd")
const SafeFile := preload("res://scripts/safe_file.gd")
const Platform := preload("res://scripts/platform.gd")

## [id, titolo, cosa fare, segreto finche' non si sblocca]
const TROPHIES := [
	["lantern", "Luce", "Trova la lanterna.", false],
	["warden", "Un ordine in meno", "Ferma il Custode.", false],
	["core", "Me, e quindi te", "Raggiungi il nucleo.", false],
	["tower", "L'insieme", "Riporta i quattro sigilli in piazza.", false],
	["double", "Quello vero", "Batti l'altro Cartografo.", false],
	["quill", "Una penna sola", "Trova quello che il Primo aveva nascosto.", true],
	["page", "Vento, col sale", "Attraversa la pagina bianca.", true],
	["names", "Quattro nomi", "Ripronuncia i nomi delle quattro terre.", false],
	["blank", "Guardato fino in fondo", "Ferma il Bianco.", true],
	["end_finish", "Bellissimo, esatto, in silenzio", "Disegna l'ultimo foglio.", true],
	["end_leave", "Coi propri piedi", "Lascia bianco l'ultimo foglio.", true],
	["end_share", "Così sbagliata, così grande", "Passa la penna agli altri.", true],
	["fold", "Un foglio che ci passi sopra", "Arriva dove finiscono i Fogli.", true],
	["crane", "Stavolta me lo ricordo", "Ripiega un ricordo.", true],
	["quests", "Undici favori", "Porta a termine tutti gli incarichi.", false],
	["pages", "Una calligrafia nota", "Trova tutte le pagine.", false],
	["chests", "Niente è rimasto chiuso", "Apri tutti i forzieri.", false],
	["map", "Quasi esatta", "Esplora il 95% della mappa.", false],
	["walls", "Pietre rimesse in fretta", "Abbatti tutti i muri crepati.", false],
	["parry", "Un attimo prima", "Para 30 colpi in una partita.", false],
	["kills", "Per educazione", "Sconfiggi 200 nemici in una partita.", false],
	["fooled", "Un altro che non sei", "Batti 5 nemici mentre inseguono la tua Sagoma, in una partita.", false],
	["mimics", "Non tutto si apre", "Smaschera tre forzieri falsi in una partita.", false],
	["clean", "Senza una piega", "Batti un guardiano senza farti colpire.", false],
	["steady", "Passo leggero", "Arriva in fondo con al massimo tre cadute.", false],
	["swift", "So già la strada", "Arriva in fondo in meno di due ore.", false],
	["plus", "Un'altra copia", "Arriva in fondo a una Partita+.", false],
	["rush", "Dodici saluti", "Batti i dodici guardiani uno dopo l'altro.", false],
	["rush_clean", "Nessuno si è seduto", "Batti i dodici guardiani di fila senza cadere.", false],
]
const BOSSES := ["warden", "dam", "beacon", "ringer", "zero", "double", "eraser", "stag", "vane", "queen", "captain", "blank"]

static var data: Dictionary = {}


static func path() -> String:
	return Paths.user_file("profile.json")


## Nei test si scrive solo con --carto-savetest (come i salvataggi).
static func _on_disk() -> bool:
	return not Paths.is_test() or OS.get_cmdline_user_args().has("--carto-savetest")


static func sanitize(v: Variant) -> Dictionary:
	var out := {"trophies": {}, "bosses": {}, "times": {}}
	if not (v is Dictionary):
		return out
	var known := TROPHIES.map(func(t: Array) -> String: return t[0])
	for f: Array in [["trophies", known], ["bosses", BOSSES], ["times", BOSSES + ["all"]]]:
		var d: Variant = (v as Dictionary).get(f[0], {})
		if d is Dictionary:
			for k: Variant in d:
				var x: Variant = d[k]
				if k in f[1] and (x is float or x is int) and is_finite(float(x)) and float(x) > 0.0:
					out[f[0]][k] = float(x)
	return out


static func open() -> Dictionary:
	if data.is_empty():
		data = sanitize(SafeFile.read(path()) if _on_disk() else null)
	return data


static func save() -> void:
	if _on_disk():
		SafeFile.write(path(), open())


static func has(id: String) -> bool:
	return open()["trophies"].has(id)


## Sblocca un obiettivo. Ritorna true solo la prima volta.
static func unlock(id: String) -> bool:
	if has(id):
		return false
	open()["trophies"][id] = Time.get_unix_time_from_system()
	Platform.unlock(id)
	save()
	return true


static func beat(kind: String) -> void:
	if kind in BOSSES and not open()["bosses"].has(kind):
		data["bosses"][kind] = Time.get_unix_time_from_system()
		save()


## Tempo di una sfida ("all" = tutti in fila). Ritorna true se e' il nuovo migliore.
static func record_time(id: String, secs: float) -> bool:
	var old := float(open()["times"].get(id, INF))
	if secs <= 0.0 or secs >= old:
		return false
	data["times"][id] = secs
	save()
	return true


## Gli obiettivi raggiunti in questa partita. `s`: keys, flags, notes/chests/quests/walls (trovati, totali), map (percento),
## parries, kills, clean (guardiano battuto senza un graffio), deaths, time, plus.
static func earned(s: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var keys: Array = s["keys"]
	for k: String in ["lantern", "warden", "core", "tower", "double", "quill", "page", "names", "blank"]:
		if keys.has(k):
			out.append(k)
	if keys.has("fold4"):
		out.append("fold")
	if (s["flags"] as Array).has("fold_name"):
		out.append("crane")
	var done := false
	for e: String in ["end_finish", "end_leave", "end_share"]:
		if (s["flags"] as Array).has(e):
			out.append(e)
			done = true
	for f: Array in [["pages", "notes"], ["chests", "chests"], ["quests", "quests"], ["walls", "walls"]]:
		var c: Vector2i = s[f[1]]
		if c.y > 0 and c.x >= c.y:
			out.append(f[0])
	for f: Array in [["map", int(s["map"]) >= 95], ["parry", int(s["parries"]) >= 30], ["kills", int(s["kills"]) >= 200], ["fooled", int(s.get("fooled", 0)) >= 5], ["mimics", int(s.get("mimics", 0)) >= 3], ["clean", bool(s["clean"])],
			["steady", done and int(s["deaths"]) <= 3], ["swift", done and float(s["time"]) < 7200.0], ["plus", done and int(s["plus"]) > 0]]:
		if f[1]:
			out.append(f[0])
	return out


static func title(id: String) -> String:
	for t: Array in TROPHIES:
		if t[0] == id:
			return t[1]
	return id
