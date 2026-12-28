extends RefCounted
## File JSON che non si rompono: si scrive su un file a parte, lo si rilegge, e solo se e' intero prende il posto di quello
## buono, che resta come copia (.bak). Chi legge ripiega sulla copia se il file manca o non si capisce.
## Disco pieno, corrente che salta, antivirus che tiene bloccato il file: si perde al massimo l'ultima scrittura.


static func _abs(p: String) -> String:
	return ProjectSettings.globalize_path(p)


static func write(path: String, data: Dictionary) -> bool:
	var text := JSON.stringify(data, "  ")
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Scrittura non riuscita (%s): %s" % [path.get_file(), error_string(FileAccess.get_open_error())])
		return false
	var written := f.store_string(text)
	f.flush()
	f.close()
	if not written or FileAccess.get_file_as_string(tmp) != text:   # disco pieno: il file buono non si tocca
		DirAccess.remove_absolute(_abs(tmp))
		push_warning("Scrittura incompleta (%s): resta il file di prima" % path.get_file())
		return false
	if not parse(path).is_empty():   # solo un file buono merita di diventare la copia di riserva
		DirAccess.copy_absolute(_abs(path), _abs(path + ".bak"))
	for attempt in range(5):
		if DirAccess.rename_absolute(_abs(tmp), _abs(path)) == OK:
			return true
		OS.delay_msec(20)   # qualcun altro lo sta leggendo (antivirus, copia automatica)
	push_warning("Il file %s e' bloccato da un altro programma" % path.get_file())
	return false


## Il dizionario nel file, o {} se manca o non e' leggibile.
static func parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty() or bytes.has(0):   # (un file di zeri: succede quando salta la corrente)
		return {}
	var json := JSON.new()   # JSON.parse_string() stamperebbe un errore nel log
	if json.parse(bytes.get_string_from_utf8()) != OK or not (json.data is Dictionary):
		return {}
	return json.data


## Il file, o la sua copia di riserva.
static func read(path: String) -> Dictionary:
	var d := parse(path)
	return d if not d.is_empty() else parse(path + ".bak")


## Toglie il file, la copia e l'eventuale temporaneo.
static func remove(path: String) -> void:
	for p: String in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(_abs(p))
