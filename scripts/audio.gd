extends Node
## Audio del gioco (autoload "Audio"). Effetti e musica sono sintetizzati dal modulo Rust (CartoAudio)
## in un thread secondario all'avvio: nessun file audio, nessun blocco del caricamento.
## Se l'estensione nativa manca il gioco funziona lo stesso, in silenzio.

signal loaded

const Settings := preload("res://scripts/settings.gd")

const POOL_SIZE := 16
const SEED := 2024
const MUSIC_SECONDS := 64.0
const MUSIC_DB := -11.0

## True quando i suoni sono pronti.
var available := false
## Quante volte e' stato richiesto ogni suono (utile ai test, anche se l'audio non e' pronto).
var stats: Dictionary = {}
var load_ms := 0
## Quanto ha impiegato il thread principale ad accogliere i suoni (e' l'unico costo che il giocatore sente).
var arrival_ms := 0.0
var arrival_take_ms := 0.0

var _native: RefCounted
var _bank: Dictionary = {}
var _pool: Array[AudioStreamPlayer3D] = []
var _pool_idx := 0
var _listener: AudioListener3D
var _music: AudioStreamPlayer
var _diag_no_music := false

## Acustica della stanza: riverbero sul bus degli effetti e filtro sulla musica. Cambia dolcemente da una zona all'altra.
## `room` = grandezza, `damp` = quanto si smorzano gli alti, `wet` = quanto riverbero si sente, `cutoff` = filtro della musica.
const SPACES := {
	"": {"room": 0.3, "damp": 0.6, "wet": 0.05, "cutoff": 20500.0},
	"hall": {"room": 0.8, "damp": 0.4, "wet": 0.2, "cutoff": 20500.0},
	"forge": {"room": 0.45, "damp": 0.65, "wet": 0.1, "cutoff": 20500.0},
	"cistern": {"room": 0.92, "damp": 0.3, "wet": 0.32, "cutoff": 6500.0},
	"vault": {"room": 0.6, "damp": 0.5, "wet": 0.15, "cutoff": 20500.0},
	"city": {"room": 0.5, "damp": 0.5, "wet": 0.12, "cutoff": 20500.0},
	"plaza": {"room": 0.55, "damp": 0.45, "wet": 0.13, "cutoff": 20500.0},
	"locks": {"room": 0.88, "damp": 0.3, "wet": 0.26, "cutoff": 9000.0},
	"lights": {"room": 0.45, "damp": 0.55, "wet": 0.1, "cutoff": 20500.0},
	"bells": {"room": 0.9, "damp": 0.25, "wet": 0.24, "cutoff": 20500.0},
	"works": {"room": 0.5, "damp": 0.65, "wet": 0.12, "cutoff": 16000.0},
	"tower": {"room": 0.95, "damp": 0.3, "wet": 0.3, "cutoff": 7000.0},
	"mine": {"room": 0.88, "damp": 0.35, "wet": 0.26, "cutoff": 9000.0},
	"serra": {"room": 0.3, "damp": 0.75, "wet": 0.06, "cutoff": 20500.0},
	"obs": {"room": 0.85, "damp": 0.35, "wet": 0.25, "cutoff": 20500.0},
}
const SPACE_SECONDS := 2.0   # tempo per passare da un'acustica all'altra
var space := ""              # zona corrente (per i test)
var space_now: Dictionary = SPACES[""].duplicate()
var _space_target: Dictionary = SPACES[""].duplicate()
var _rendered := false
var _reverb: AudioEffectReverb
var _lowpass: AudioEffectLowPassFilter


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	# Interruttori di diagnosi per i benchmark A/B (vedi tools/bench.ps1).
	if args.has("--carto-no-audio"):
		set_process(false)
		return
	_diag_no_music = args.has("--carto-audio-nomusic")
	_setup_buses()
	Settings.apply()   # volumi scelti dal giocatore
	_listener = AudioListener3D.new()
	add_child(_listener)
	_listener.make_current()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer3D.new()
		p.bus = &"SFX"
		p.unit_size = 10.0
		p.max_distance = 60.0
		p.panning_strength = 0.7
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = &"Music"
	add_child(_music)

	if args.has("--carto-audio-norender"):
		set_process(false)   # player e listener esistono, ma nessun suono viene generato
		return
	if not ClassDB.class_exists("CartoAudio"):
		push_warning("Audio: estensione nativa non trovata (bin/carto.dll). Il gioco resta muto.")
		set_process(false)
		return
	_native = ClassDB.instantiate("CartoAudio")
	# Il rendering gira in un thread DENTRO Rust (da un Thread di Godot l'estensione non si puo' chiamare).
	_native.start_render(SEED, MUSIC_SECONDS)


## Sceglie l'acustica per la zona (id come nei dati del livello, "" = cortile e corridoi). Sconosciuta = cortile.
func set_space(zone: String) -> void:
	space = zone if SPACES.has(zone) else ""
	_space_target = SPACES[space]


## Avanza l'acustica verso quella voluta; `instant` = senza transizione (teletrasporto, test).
func update_space(delta: float, instant := false) -> void:
	var k := 1.0 if instant else 1.0 - exp(-delta * 4.0 / SPACE_SECONDS)
	for key: String in ["room", "damp", "wet", "cutoff"]:
		var now: float = space_now[key]
		var goal: float = _space_target[key]
		# Il filtro si muove in scala logaritmica (e' cosi' che l'orecchio sente le frequenze).
		space_now[key] = exp(lerpf(log(now), log(goal), k)) if key == "cutoff" else lerpf(now, goal, k)
	_apply_space()


func _apply_space() -> void:
	if _reverb == null:
		return
	_reverb.room_size = space_now["room"]
	_reverb.damping = space_now["damp"]
	_reverb.wet = space_now["wet"]
	_lowpass.cutoff_hz = space_now["cutoff"]


func _process(_delta: float) -> void:
	update_space(_delta)
	if _rendered or _native == null or not _native.is_render_done():
		return
	var t0 := Time.get_ticks_usec()
	var result: Dictionary = _native.take_render()
	var t_take := Time.get_ticks_usec() - t0
	_rendered = true   # il processo resta acceso: serve all'acustica delle stanze
	if result.is_empty():
		push_warning("Audio: rendering fallito, il gioco resta muto.")
		return
	var sfx: Dictionary = result["sfx"]
	for key: String in sfx:
		_bank[StringName(key)] = _native.pcm_to_stream(sfx[key], false, false)
	_music.stream = _native.pcm_to_stream(result["music"], true, true)
	load_ms = int(result["ms"])
	available = true
	_start_music()
	arrival_ms = (Time.get_ticks_usec() - t0) / 1000.0
	arrival_take_ms = t_take / 1000.0
	loaded.emit()


func _start_music() -> void:
	if _diag_no_music:
		return
	_music.volume_db = -60.0
	_music.play()
	create_tween().tween_property(_music, "volume_db", MUSIC_DB, 6.0)


## Riproduce un effetto. `pos` = posizione nel mondo (Vector3) oppure null per "qui, vicino al giocatore".
func play(sfx: StringName, pos: Variant = null, volume_db := 0.0, pitch := 1.0) -> void:
	stats[sfx] = int(stats.get(sfx, 0)) + 1
	if not available:
		return
	var stream: AudioStream = _bank.get(sfx)
	if stream == null:
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch * randf_range(0.96, 1.04)
	p.global_position = pos if pos is Vector3 else _listener.global_position
	p.play()


## Il "microfono" segue il robot (la camera sta a 17 metri) e ha la STESSA rotazione orizzontale
## della camera: cosi' i suoni a destra sullo schermo panneggiano a destra, quelli in alto vanno davanti.
func set_listener(pos: Vector3, yaw: float) -> void:
	if _listener != null:
		_listener.global_transform = Transform3D(Basis(Vector3.UP, yaw), pos)


func _setup_buses() -> void:
	if AudioServer.get_bus_index(&"SFX") != -1:
		return
	for bus_name: StringName in [&"SFX", &"Music"]:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, &"Master")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"SFX"), 0.0)
	_reverb = AudioEffectReverb.new()
	_reverb.dry = 1.0
	_reverb.predelay_msec = 20.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"SFX"), _reverb)
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 20500.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Music"), _lowpass)
	_apply_space()
	# Limitatore sul master: niente distorsione quando molti suoni si sommano.
	var limiter := AudioEffectLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limiter)


