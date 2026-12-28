extends Node
## Rapporto diagnostico (user://diagnosi.txt): cosa c'era sul computer, dov'era il giocatore, quali errori sono usciti.
## Si aggiorna durante la partita; se il programma muore di colpo il file resta senza l'ultima riga ("chiuso
## regolarmente"), e all'avvio dopo diventa diagnosi_precedente.txt e il menu lo dice.
## Non parte niente da solo: resta sul computer del giocatore. Niente nomi utente ne' percorsi personali.

const Paths := preload("res://scripts/paths.gd")
const Settings := preload("res://scripts/settings.gd")
const CLOSED := "Chiuso regolarmente."
const MAX_ERRORS := 40
const HEARTBEAT := 20.0

## Raccoglie gli errori del motore e degli script (anche da altri thread).
class Ear extends Logger:
	var lock := Mutex.new()
	var errors := {}       ## testo -> quante volte
	var fresh := false

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING:
			return
		var text := "%s  (%s:%d, %s)" % [rationale if rationale != "" else code, file.get_file(), line, function]
		for t: ScriptBacktrace in traces:
			for i in range(mini(t.get_frame_count(), 6)):
				text += "\n      %s:%d  %s" % [t.get_frame_file(i).get_file(), t.get_frame_line(i), t.get_frame_function(i)]
		lock.lock()
		if errors.has(text):
			errors[text] += 1
		elif errors.size() < MAX_ERRORS:
			errors[text] = 1
			fresh = true
		lock.unlock()

var crashed := false          ## l'ultima volta il programma si e' chiuso di colpo
var where: Callable           ## chi gioca sa dire dov'e' (main.gd)
var on := false
var ear: Ear
var _t := 0.0
var _since := 0.0
var _start := ""


static func path() -> String:
	return Paths.user_file("diagnosi.txt")


static func old_path() -> String:
	return Paths.user_file("diagnosi_precedente.txt")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Paths.is_test() or OS.get_cmdline_user_args().has("--carto-savetest"):
		begin()


func begin() -> void:
	crashed = false
	if FileAccess.file_exists(path()):
		crashed = not FileAccess.get_file_as_string(path()).strip_edges().ends_with(CLOSED)
		if crashed:
			DirAccess.copy_absolute(ProjectSettings.globalize_path(path()), ProjectSettings.globalize_path(old_path()))
	_start = "Il Cartografo %s\nAvviato: %s\nSistema: %s %s, %d processori, %d MB di memoria\nGrafica: %s (%s)\nSchermo: %s, qualita' %s, lingua %s\n" % [
		ProjectSettings.get_setting("application/config/version", "?"), Time.get_datetime_string_from_system(false, true), OS.get_name(), OS.get_version(),
		OS.get_processor_count(), int(OS.get_memory_info().get("physical", 0)) / 1048576, RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(),
		DisplayServer.window_get_size(), Settings.get_value("quality"), Settings.get_value("language")]
	if ear == null:
		ear = Ear.new()
		OS.add_logger(ear)
	on = true
	write()


func _process(delta: float) -> void:
	if not on:
		return
	_t += delta
	_since += delta
	if _t >= HEARTBEAT or (ear.fresh and _since > 1.0):
		write()


func write(closing := false) -> void:
	_t = 0.0
	_since = 0.0
	ear.lock.lock()
	ear.fresh = false
	var errors := ear.errors.duplicate()
	ear.lock.unlock()
	var s := _start + "Ultimo segno di vita: %s, dopo %d s\nFotogrammi al secondo: %d, memoria: %d MB, nodi: %d\n" % [Time.get_time_string_from_system(), Time.get_ticks_msec() / 1000,
		Engine.get_frames_per_second(), OS.get_static_memory_usage() / 1048576, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))]
	s += "Dove: %s\n" % (str(where.call()) if where.is_valid() else "menu")
	s += "\nErrori: %d\n" % errors.size()
	for e: String in errors:
		s += "  [%d volte] %s\n" % [errors[e], e]
	if closing:
		s += "\n" + CLOSED + "\n"
	var f := FileAccess.open(path(), FileAccess.WRITE)
	if f != null:
		f.store_string(s)
		f.close()


func finish() -> void:
	if on:
		write(true)
		on = false
	if ear != null:
		OS.remove_logger(ear)
		ear = null


func _exit_tree() -> void:
	finish()


func open_folder() -> void:
	OS.shell_open(ProjectSettings.globalize_path("user://"))
