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
var _music: AudioStreamPlayer          ## chi sta suonando adesso
var _music_out: AudioStreamPlayer      ## chi sta svanendo
var _fades: Dictionary = {}            ## player -> Tween
var _diag_no_music := false

## Acustica della stanza: riverbero sul bus degli effetti e filtro sulla musica. Cambia dolcemente da una zona all'altra.
## `room` = grandezza, `damp` = quanto si smorzano gli alti, `wet` = quanto riverbero si sente, `cutoff` = filtro della musica.
const SPACES := {
	"": {"room": 0.3, "damp": 0.6, "wet": 0.05, "cutoff": 20500.0},
	"hall": {"room": 0.8, "damp": 0.4, "wet": 0.2, "cutoff": 20500.0},
	"forge": {"room": 0.45, "damp": 0.65, "wet": 0.1, "cutoff": 20500.0},
	"cistern": {"room": 0.92, "damp": 0.3, "wet": 0.32, "cutoff": 6500.0},
	"fold": {"room": 0.7, "damp": 0.5, "wet": 0.18, "cutoff": 20500.0},
	"vault": {"room": 0.6, "damp": 0.5, "wet": 0.15, "cutoff": 20500.0},
	"city": {"room": 0.5, "damp": 0.5, "wet": 0.12, "cutoff": 20500.0},
	"plaza": {"room": 0.55, "damp": 0.45, "wet": 0.13, "cutoff": 20500.0},
	"locks": {"room": 0.88, "damp": 0.3, "wet": 0.26, "cutoff": 14000.0},
	"lights": {"room": 0.45, "damp": 0.55, "wet": 0.1, "cutoff": 20500.0},
	"bells": {"room": 0.9, "damp": 0.25, "wet": 0.24, "cutoff": 20500.0},
	"works": {"room": 0.5, "damp": 0.65, "wet": 0.12, "cutoff": 16000.0},
	"tower": {"room": 0.95, "damp": 0.3, "wet": 0.3, "cutoff": 16000.0},
	"margin": {"room": 0.25, "damp": 0.8, "wet": 0.04, "cutoff": 20500.0},
	"isles": {"room": 0.3, "damp": 0.7, "wet": 0.05, "cutoff": 20500.0},
	"wood": {"room": 0.42, "damp": 0.8, "wet": 0.09, "cutoff": 20500.0},
	"wind": {"room": 0.6, "damp": 0.6, "wet": 0.08, "cutoff": 20500.0},
	"salt": {"room": 0.7, "damp": 0.35, "wet": 0.14, "cutoff": 20500.0},
	"wreck": {"room": 0.82, "damp": 0.45, "wet": 0.2, "cutoff": 12000.0},
	"beyond": {"room": 0.95, "damp": 0.2, "wet": 0.3, "cutoff": 20500.0},
	"mine": {"room": 0.88, "damp": 0.35, "wet": 0.26, "cutoff": 14000.0},
	"serra": {"room": 0.3, "damp": 0.75, "wet": 0.06, "cutoff": 20500.0},
	"obs": {"room": 0.85, "damp": 0.35, "wet": 0.25, "cutoff": 20500.0},
}
## Tema di ogni zona. Cortile, altopiano e corridoi (zona "") tengono la musica d'ambiente: e' casa.
const ZONE_THEME := {"hall": "hall", "forge": "forge", "cistern": "cistern", "serra": "serra", "obs": "obs", "mine": "mine", "vault": "vault", "margin": "margin", "fold": "margin",
	"isles": "port", "wood": "wood", "wind": "wind", "salt": "salt", "wreck": "wreck", "beyond": "margin",
	"city": "plaza", "plaza": "plaza", "locks": "locks", "lights": "lights", "bells": "bells", "works": "works", "tower": "tower"}
const BOSS_THEMES := ["warden", "double", "eraser", "blank"]
const AMBIENT := "ambient"
const THEME_SETTLE := 1.2      # secondi da passare in una zona prima che cambi la musica (sulle porte non salta avanti e indietro)
const FADE_SECONDS := 2.8
const BOSS_FADE_SECONDS := 0.7
const MAX_THEMES := 4          # temi tenuti in memoria (~7 MB l'uno), oltre alla musica d'ambiente
var theme := AMBIENT           ## tema che suona (o che sta entrando)
var theme_wanted := AMBIENT
var _theme_t := 0.0
var _themes: Dictionary = {}   ## nome -> AudioStream
var _theme_order: Array[String] = []
var _theme_pos: Dictionary = {}  ## nome -> secondo a cui era arrivato (tornando in un quartiere si riprende da li')
var _theme_queue: Array[String] = []
var _theme_pcm: Dictionary = {}  ## tema ritirato, mentre un thread ne fa uno stream
var _theme_task := -1
const SPACE_SECONDS := 2.0   # tempo per passare da un'acustica all'altra
var space := ""              # zona corrente (per i test)
var space_now: Dictionary = SPACES[""].duplicate()
var _space_target: Dictionary = SPACES[""].duplicate()
var _rendered := false
var _reverb: AudioEffectReverb
var _lowpass: AudioEffectLowPassFilter


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.apply_language()   # prima di ogni scena, anche con l'audio spento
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
	_music_out = AudioStreamPlayer.new()
	_music_out.bus = &"Music"
	add_child(_music_out)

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


## Quale tema va suonato adesso: quello del boss che combatte, altrimenti quello della zona.
func set_music(zone: String, boss := "") -> void:
	var want: String = boss if boss != "" else str(ZONE_THEME.get(zone, AMBIENT))
	if want != theme_wanted:
		theme_wanted = want
		_theme_t = 0.0 if (boss != "" or theme in BOSS_THEMES) else THEME_SETTLE
	prepare_theme(want)


## Mette in coda la composizione di un tema (per averlo pronto prima che serva, es. entrando nella sala di un boss).
func prepare_theme(id: String) -> void:
	if id != AMBIENT and not _themes.has(id) and id not in _theme_queue:
		_theme_queue.append(id)


func _update_music(delta: float) -> void:
	if not available or _diag_no_music:
		return
	if _theme_task != -1:
		if not WorkerThreadPool.is_task_completed(_theme_task):
			return
		WorkerThreadPool.wait_for_task_completion(_theme_task)
		_theme_task = -1
		_store_theme(str(_theme_pcm["name"]), _theme_pcm["stream"])
		_theme_pcm = {}
	elif _native.is_theme_done():
		_theme_pcm = _native.take_theme()
		if not _theme_pcm.is_empty():
			_theme_task = WorkerThreadPool.add_task(_make_theme_stream.bind(_theme_pcm))
		return
	if not _theme_queue.is_empty():
		var next := _theme_queue[0]
		if _themes.has(next) or not next in _native.theme_names():
			_theme_queue.remove_at(0)
		elif _native.start_theme(next, SEED):
			pass   # resta in coda finche' non e' pronto: cosi' non lo si chiede due volte
	_theme_t -= delta
	if theme_wanted != theme and _theme_t <= 0.0 and _themes.has(theme_wanted):
		_switch_to(theme_wanted)


## In un thread di Godot (qui non si tocca l'estensione Rust): la copia di ~8 MB dentro lo stream dura 25 ms.
static func _make_theme_stream(box: Dictionary) -> void:
	var pcm: PackedByteArray = box["pcm"]
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = 44100
	st.stereo = true
	st.data = pcm
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_end = pcm.size() / 4
	box["stream"] = st


func _exit_tree() -> void:
	if _theme_task != -1:
		WorkerThreadPool.wait_for_task_completion(_theme_task)
		_theme_task = -1


func _store_theme(id: String, stream: AudioStream) -> void:
	_themes[id] = stream
	_theme_order.erase(id)
	_theme_order.append(id)
	while _theme_order.size() > MAX_THEMES:
		var victim := ""
		for t: String in _theme_order:
			if t != theme and t != theme_wanted:
				victim = t
				break
		if victim == "":
			break
		_theme_order.erase(victim)
		_themes.erase(victim)


func _switch_to(id: String) -> void:
	var boss: bool = id in BOSS_THEMES
	var secs := BOSS_FADE_SECONDS if boss else FADE_SECONDS
	_theme_pos[theme] = _music.get_playback_position()
	var old := _music
	_music = _music_out
	_music_out = old
	theme = id
	if id in _theme_order:   # usato adesso: sara' l'ultimo a essere scartato
		_theme_order.erase(id)
		_theme_order.append(id)
	_music.stream = _themes[id]
	_music.volume_db = -50.0
	_music.play(0.0 if boss else float(_theme_pos.get(id, 0.0)))
	_fade(_music, MUSIC_DB, secs, false)
	_fade(old, -50.0, secs, true)


func _fade(p: AudioStreamPlayer, to_db: float, secs: float, stop_after: bool) -> void:
	if _fades.has(p) and (_fades[p] as Tween).is_valid():
		(_fades[p] as Tween).kill()
	var tw := create_tween()
	_fades[p] = tw
	# Salendo la curva parte in fretta e scendendo si trattiene: a meta' dissolvenza non c'e' un buco di volume.
	tw.tween_property(p, "volume_db", to_db, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if stop_after else Tween.EASE_OUT)
	if stop_after:
		tw.tween_callback(p.stop)


func _process(_delta: float) -> void:
	update_space(_delta)
	_update_music(_delta)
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
	_themes[AMBIENT] = _native.pcm_to_stream(result["music"], true, true)
	_music.stream = _themes[AMBIENT]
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
	_fade(_music, MUSIC_DB, 6.0, false)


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


