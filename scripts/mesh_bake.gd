extends RefCounted
## Le mesh lente da comporre (muri e pavimenti raggruppati, arredi) gia' pronte in levels/meshes.bin: il gioco le carica
## invece di rifarle a ogni avvio. Le scrive tools/bake_dress.gd. Se non corrispondono al livello, o (nel progetto) al
## codice che le disegna, si ricalcolano: mai un aspetto vecchio, solo un avvio piu' lento.

const PATH := "res://levels/meshes.bin"
const VERSION := 1
const CODE := ["res://scripts/furniture.gd", "res://scripts/mesh_kit.gd", "res://scripts/level_art.gd"]

static var _ready_made := {}      ## nome -> array della superficie ([] = niente da disegnare)
static var _loaded := false
static var ignore := false        ## true: si ricalcola tutto (chi scrive il file, e il test che lo controlla)
static var made := {}             ## cio' che e' stato composto in questo avvio, per salvarlo


static func _md5(paths: Array) -> String:
	var all := "%d" % VERSION
	for p: String in paths:
		all += FileAccess.get_file_as_string(p).replace("\r", "")
	return all.md5_text()


static func open() -> void:
	made = {}
	if ignore or _loaded:
		return
	_loaded = true
	var f := FileAccess.open_compressed(PATH, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	var v: Variant = f.get_var()
	if not (v is Dictionary) or not ((v as Dictionary).get("meshes") is Dictionary) or v.get("level") != _md5(["res://levels/slice.json"]):
		return
	if FileAccess.file_exists(CODE[0]) and v.get("code") != _md5(CODE):   # (nel gioco esportato i sorgenti non ci sono)
		return
	_ready_made = v["meshes"]


static func has(name: String) -> bool:
	return not ignore and _ready_made.has(name)


## La mesh `name`, o null se non c'e' niente da disegnare.
static func take(name: String) -> ArrayMesh:
	var arrays: Array = _ready_made[name]
	if arrays.is_empty():
		return null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## Registra una mesh appena composta (e la ritorna).
static func keep(name: String, mesh: ArrayMesh) -> ArrayMesh:
	if ignore:
		made[name] = mesh.surface_get_arrays(0) if mesh != null and mesh.get_surface_count() > 0 else []
	return mesh


static func save(path := PATH) -> bool:
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	f.store_var({"level": _md5(["res://levels/slice.json"]), "code": _md5(CODE), "meshes": made})
	f.close()
	return true


## Dopo la costruzione gli array non servono piu'.
static func close() -> void:
	_ready_made = {}
	_loaded = false
