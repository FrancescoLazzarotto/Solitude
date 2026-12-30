extends Node3D
## Il Cartografo – prima fetta giocabile.
## Percorso: santuario -> rampa -> altopiano con guardiani -> lanterna -> ponte nascosto
## -> forziere dall'altra parte -> leva -> cancello-scorciatoia che riporta al santuario.

const Lang := preload("res://scripts/lang.gd")
const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const HudScript := preload("res://scripts/hud.gd")
const Paths := preload("res://scripts/paths.gd")
const NotebookScript := preload("res://scripts/notebook.gd")
const LevelData := preload("res://scripts/level_data.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const PauseMenuScript := preload("res://scripts/pause_menu.gd")
const ObjectivesScript := preload("res://scripts/objectives.gd")
const MapViewScript := preload("res://scripts/map_view.gd")
const TipsScript := preload("res://scripts/tips.gd")
const DecorScript := preload("res://scripts/decor.gd")
const MeshKit := preload("res://scripts/mesh_kit.gd")
const LevelArt := preload("res://scripts/level_art.gd")
const BombScript := preload("res://scripts/bomb.gd")
const BeamPuzzleScript := preload("res://scripts/beam_puzzle.gd")
const NpcScript := preload("res://scripts/npc.gd")
const DialogueScript := preload("res://scripts/dialogue.gd")
const FurnitureScript := preload("res://scripts/furniture.gd")
const ContactScript := preload("res://scripts/contact.gd")
const DepthArt := preload("res://scripts/depth_art.gd")
const FurnitureShader := preload("res://shaders/furniture.gdshader")
const StrokePuzzle := preload("res://scripts/stroke_puzzle.gd")
const AbyssShader := preload("res://shaders/abyss.gdshader")
const SeaShader := preload("res://shaders/sea.gdshader")
const Profile := preload("res://scripts/profile.gd")
const RushScript := preload("res://scripts/rush.gd")
const GuideScript := preload("res://scripts/guide.gd")
const DecoyScript := preload("res://scripts/decoy.gd")
const PerksScript := preload("res://scripts/perks.gd")
const DECOY_RECHARGE := 9.0
const DECOY_SPLASH := 2.6
const DECOY_BETTER := ["La Sagoma dura di più, e ci vogliono tre colpi per strapparla.", "Ora puoi lasciare due Sagome insieme.", "Quando si strappa, la Sagoma schizza inchiostro: ferisce e stordisce chi le sta addosso."]
const GridPuzzle := preload("res://scripts/grid_puzzle.gd")
const ISLES_Z := 135.0   ## da qui in giu' (z) comincia l'Arcipelago: mare al posto dell'abisso
const SEA_Y := -1.6
const MeshBake := preload("res://scripts/mesh_bake.gd")
const AutoQuality := preload("res://scripts/auto_quality.gd")
const FoldsScript := preload("res://scripts/folds.gd")
const DrawnScript := preload("res://scripts/drawn.gd")
const Settings := preload("res://scripts/settings.gd")
const Bindings := preload("res://scripts/bindings.gd")

const BATCH_CELL := 32.0
const LOST_AFTER := 600.0   # secondi senza trovare nulla di nuovo prima di un promemoria
const VIS_RANGE := 30.0   # distanza dalla camera (il terreno visibile arriva a ~26 m)
const LEVEL_PATH := "res://levels/slice.json"
const STORY_PATH := "res://levels/story.json"
const BLAST_RADIUS := 2.5        ## nemici e muri crepati
const BLAST_SELF_RADIUS := 1.5   ## il robot si fa male solo se resta vicino
const BLAST_DAMAGE := 3
const CULL_RADIUS := 20.0        ## oltre questa distanza dal robot un oggetto e' di sicuro fuori schermo
const PULL_RANGE := 6.5          ## portata del rampino sui nemici
const TOOL_KEYS := ["bombs", "hook", "decoy"]   ## chiavi che sono anche strumenti
const HOOK_LINE := 1.1                 ## altezza della fune: deve coincidere con HOOK_LINE in level.rs
const WATER_LOW := -2.3
const WATER_HIGH := -0.36
## Riportato un sigillo, il suo quartiere si riaccende (e con la torre aperta, la piazza e l'ingresso).
const RELIGHT := {"atlas": ["isles"], "mb_stag": ["wood"], "mb_vane": ["wind"], "mb_queen": ["salt"], "mb_captain": ["wreck"], "blank": ["beyond"],
	"lantern": [""], "warden": ["hall"], "forge": ["forge"], "sigil": ["cistern"], "lens": ["serra", "obs"], "glyphs": ["vault"], "hook": ["mine"],
	"s_water": ["locks"], "s_light": ["lights"], "s_bells": ["bells"], "s_works": ["works"], "tower": ["plaza", "city", "tower"], "margin": ["margin"]}
const LAMPS_ON := 2.2
const BOSS_NAMES := {"warden": "Il Custode", "double": "L'altro Cartografo", "dam": "La Diga", "beacon": "Il Faro", "ringer": "Il Campanaro", "zero": "Calco Zero", "eraser": "La Gomma",
	"stag": "Il Cervo di Rovi", "vane": "La Banderuola", "queen": "La Regina del Sale", "captain": "Il Capitano", "blank": "Il Bianco"}
const BOSS_THEME := {"dam": "warden", "beacon": "warden", "ringer": "warden", "zero": "warden", "stag": "warden", "vane": "double", "queen": "warden", "captain": "eraser"}   ## gli altri hanno il proprio
const MENU_PATH := "res://scenes/menu.tscn"

# --- Camera (prospettiva con angolo fisso, alla Tunic) ---
const CAMERA_PITCH_DEG := 50.0
const CAMERA_YAW_DEG := 45.0       ## deve coincidere con CAMERA_YAW di player.gd
const CAMERA_DISTANCE := 17.0
const CAMERA_FOV := 38.0
const CAMERA_FOLLOW := 7.0

var player: CharacterBody3D
var camera: Camera3D
var hud: CanvasLayer
var notebook: CanvasLayer
var pause_menu: CanvasLayer
var map_view: CanvasLayer
var motes: GPUParticles3D
var deaths := 0
var tips := TipsScript.new()
var decor_nodes: Array[MultiMeshInstance3D] = []
var _tips_t := 0.0
var _zone_shown := ""        # ultima stanza annunciata
var _zone_pending := ""      # stanza in cui si e' appena entrati (si annuncia se si resta un attimo)
var _zone_pending_t := 0.0
var _zone_outside_t := 0.0   # da quanto si e' fuori da ogni stanza (dopo un po' si puo' riannunciare la stessa)
var play_time := 0.0   # secondi di gioco (a gioco fermo non conta)
var _env: Environment
var _sun: DirectionalLight3D
var _tint_default := {}   # colori del cortile (zona senza nome)
var _tint_now := {}
var _map_t := 0.0
var touch_controls: Control   ## solo su dispositivi touch

var enemies: Array[CharacterBody3D] = []
var checkpoint_pos := Vector3.ZERO
## Chiavi di progressione possedute (stesso vocabolario di carto_core::level: "lantern", "lever"...).
var keys: Array[String] = []
var has_lantern: bool:
	get:
		return keys.has("lantern")
var gate_open: bool:
	get:
		return keys.has("lever")
var chests_opened: Array[String] = []
## Pagine di lore raccolte, in ordine di raccolta (id dai dati del livello).
var notes_found: Array[String] = []
## Il Custode (boss), se il livello ne ha uno.
var boss: CharacterBody3D
var ending_reached := false
var glyph_progress := 0   # quante placche dei simboli sono state premute, nell'ordine giusto
var _glyph_plates: Array[Dictionary] = []
## id (dai dati del livello) -> interattivo. Il salvataggio ritrova i forzieri da qui, mai per posizione.
var chest_its: Dictionary = {}

## Alias del "primo" elemento di ogni tipo (i test e il resto del gioco li usano).
var shrine_it: Node3D
var stone_it: Node3D
var chest1_it: Node3D
var chest2_it: Node3D
var lever_it: Node3D
var gate_hint_it: Node3D

## Id del checkpoint attivo (uno dei santuari del livello).
var checkpoint_id := ""

var _level: Dictionary = {}
var _props: Dictionary = {}
var _shrine_pos := Vector3.ZERO
var _cam_offset := Vector3.ZERO
var _stone_mats: Array[ShaderMaterial] = []
var _cam_focus := Vector3.ZERO
var _nearest: Node3D
var guide: Node3D
var perks: Node3D             ## timbri, barili, agguati, tesori (perks.gd)
var rush: CanvasLayer          ## la sfida dei guardiani (null = partita normale)
var _news: Dictionary = {}     ## porte e ponti aperti da lontano e non ancora visitati: id -> posizione (segnati sulla mappa)
var _save_warned := false      ## (una volta per partita basta)
var _idle := 0.0               ## secondi dall'ultima cosa nuova
var plus := 0                  ## livello della Partita+
var kills := 0
var clean_win := false         ## un guardiano battuto senza farsi colpire
var _fights: Dictionary = {}   ## guardiano in combattimento -> colpi subiti prima di cominciare
var _dying := false
## id -> {it, pos, spawn, light}
var _shrines: Dictionary = {}
## id -> {body, col, opened_by, hint_it}
var _gates: Dictionary = {}
## id -> {it, grants, toast}
var _levers: Dictionary = {}
## id -> {col, mesh, mat, center, requires}
var _bridges: Dictionary = {}
## id -> dizionario del forziere come nei dati del livello
var _chest_data: Dictionary = {}
## id -> {it, mesh, data}
var _notes: Dictionary = {}
var _end_ready := false
var dialogue: CanvasLayer
var beam: Node3D                       ## enigma degli specchi (BeamPuzzle)
var _npcs: Dictionary = {}             ## id -> {node, it, data}
var flags: Array[String] = []          ## dialoghi "una volta sola" gia' sentiti
var walls_broken: Array[String] = []   ## muri crepati abbattuti (id dei cancelli con `crack`)
var _hooks: Array[Dictionary] = []     ## {id, pos, land, range, mat}
var _mirror_its: Array[Node3D] = []
var _beams: Array[Dictionary] = []     ## {node, grants, its}
var _bells: Array[Dictionary] = []     ## {grants, progress, bells}
var _waters: Array[Dictionary] = []    ## {key, mesh}
var decoys := 1                       ## Sagome pronte
var _decoy_t := 0.0
var fooled := 0                       ## nemici battuti mentre inseguivano una Sagoma
var mimics := 0                       ## forzieri falsi smascherati
var _strokes: Array[Dictionary] = []   ## {node, grants, data}
var _erasable: Array[Dictionary] = []   ## lastre dell'arena: {body, col, mat, center, t}
var _abyss: MeshInstance3D
var _abyss_mat: ShaderMaterial
var _sea_mat: ShaderMaterial
var depth: Node3D   ## rovine, nebbia, isolotti, raggi (depth_art.gd)
var drawn: Node               ## il mondo prende colore dove si passa (drawn.gd)
var folds: Node3D             ## i Fogli (folds.gd)
var _cam_basis := Basis.IDENTITY
var _isles: Array[Vector4] = []        ## rettangoli delle isole (la risacca)
var _portals: Array[Dictionary] = []   ## {data, its, mats}
var _winds: Array[Dictionary] = []     ## {rect, push, period, on, phase, fx}
var _wind_t := 0.0
var _gust := {}                        ## raffica di un boss: {who, t}
var _travelling := false
var _noise: ImageTexture
var _earth_mats := {}
var _isle_art: RefCounted
const IsleArt := preload("res://scripts/isle_art.gd")
const CaveArt := preload("res://scripts/cave_art.gd")
var _lamps: Dictionary = {}            ## quartiere -> materiale di finestre e lampioni
var _dial_gems: Dictionary = {}        ## sigillo -> materiale del cristallo
var _bosses: Array[CharacterBody3D] = []
var _scenes: Dictionary = {}
var _scene_queue: Array[String] = []
var _scene_wait := 0.0
var scenes_auto := not Paths.is_test()
var _quests: Array = []                ## incarichi, da levels/story.json
var _quest_seen: Dictionary = {}       ## id -> stato gia' annunciato (0 da iniziare, 1 in corso, 2 finito)
var _items: Dictionary = {}            ## id -> {node, it, data}
var _choice_handler := Callable()
var ending_choice := ""                ## "finish" | "leave"
var _cull_t := 0.0


func _ready() -> void:
	_level = LevelData.load_level(LEVEL_PATH)
	if _level.is_empty():
		return
	_props = _level["props"]
	var first: Dictionary = _props["shrines"][0]
	_shrine_pos = LevelData.v3(first["pos"])
	checkpoint_pos = LevelData.v3(first["spawn"])
	checkpoint_id = str(first["id"])
	var foes: Array = RushScript.requested
	RushScript.requested = []
	if foes.is_empty() and SaveGame.enabled():
		plus = clampi(SaveGame._num(SaveGame.read(), "plus", 0), 0, 99)
	Settings.run_plus = plus   # prima dei nemici: ne decide la vita
	_setup_input()
	Audio.set_music("")   # (l'autoload sopravvive al ritorno al menu)
	Fx.warm_up()
	if not Paths.is_test():   # nei test e nei benchmark la risoluzione non deve cambiare da sola
		add_child(AutoQuality.new())
	Diary.where = _whereabouts
	MeshBake.open()
	_build_environment()
	_build_level()
	_build_props()
	MeshBake.close()
	if OS.get_cmdline_user_args().has("--carto-time"):   # (misura: secondi dall'avvio del programma al primo fotogramma di gioco)
		get_tree().create_timer(0.0).timeout.connect(func() -> void: 
			print("AVVIO %d ms" % Time.get_ticks_msec())
			get_tree().quit())
	_build_player()
	_build_enemies()
	_build_camera()
	_build_ui()
	perks = PerksScript.new()
	perks.game = self
	add_child(perks)
	perks.setup(foes.is_empty())
	map_view.scraps = perks.scrap_list
	pause_menu.perks = perks
	folds = FoldsScript.new()
	add_child(folds)
	folds.setup(self)
	map_view.fold_targets = _fold_targets
	map_view.fold_to.connect(fold_travel)
	if not foes.is_empty():
		scenes_auto = false
		rush = RushScript.new()
		add_child(rush)
		_start_rush.call_deferred(foes)
		return
	_load_game()
	map_view.mark(player.global_position)
	drawn = DrawnScript.new()
	add_child(drawn)
	drawn.setup(map_view)
	review_trophies()
	if keys.is_empty() and play_time < 1.0:
		queue_scene("intro", 1.6)


# ===========================================================================
# INPUT
# ===========================================================================

func _setup_input() -> void:
	_add_action(&"move_up", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_add_action(&"move_down", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_add_action(&"move_left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_add_action(&"move_right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_add_action(&"interact", [KEY_E], [JOY_BUTTON_A], [])
	_add_action(&"attack", [KEY_J], [JOY_BUTTON_X], [], [MOUSE_BUTTON_LEFT])
	_add_action(&"roll", [KEY_SPACE, KEY_SHIFT], [JOY_BUTTON_B], [])
	_add_action(&"heal", [KEY_Q], [JOY_BUTTON_RIGHT_SHOULDER], [])
	_add_action(&"parry", [KEY_K], [JOY_BUTTON_LEFT_SHOULDER], [], [MOUSE_BUTTON_RIGHT])
	_add_action(&"tool", [KEY_F], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_add_action(&"tool_next", [KEY_R], [JOY_BUTTON_DPAD_RIGHT], [])
	_add_action(&"toggle_notebook", [KEY_TAB], [JOY_BUTTON_Y], [])
	_add_action(&"pause", [KEY_ESCAPE], [JOY_BUTTON_START], [])
	_add_action(&"toggle_map", [KEY_M], [JOY_BUTTON_BACK], [])
	Bindings.apply(Settings.get_value("bindings"))   # tasti scelti dal giocatore (Opzioni > Comandi)


func _add_action(action: StringName, keys: Array, buttons: Array, axes: Array, mouse: Array = []) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.3)
	for k: int in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k as Key
		InputMap.action_add_event(action, ev)
	for b: int in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b as JoyButton
		InputMap.action_add_event(action, ev)
	for a: Array in axes:
		var ev := InputEventJoypadMotion.new()
		ev.axis = a[0] as JoyAxis
		ev.axis_value = a[1]
		InputMap.action_add_event(action, ev)
	# Sui dispositivi touch il tocco viene emulato come clic: col mouse mappato ogni tocco farebbe attaccare.
	# Li' si usano i pulsanti a schermo (e il mouse non c'e').
	for m: int in ([] if TouchControls.wanted() else mouse):
		var ev := InputEventMouseButton.new()
		ev.button_index = m as MouseButton

		InputMap.action_add_event(action, ev)


# ===========================================================================
# AMBIENTE E LIVELLO
# ===========================================================================

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.52, 0.65)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.adjustment_enabled = not OS.get_cmdline_user_args().has("--carto-nopost")   # (--carto-nopost: per misurare il costo dei post-effetti)
	# correzione colore leggera: piu' carattere senza cambiare le tinte delle zone
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.07, 0.11)
	env.fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 32.0
	sun.shadow_blur = 1.8   # ombre dal bordo morbido
	add_child(sun)
	_sun = sun
	_tint_default = {"ambient": env.ambient_light_color, "sun": sun.light_color, "fog": env.fog_light_color}
	_tint_now = _tint_default.duplicate()


func _build_level() -> void:
	var noise := LevelArt.noise_texture()
	_noise = noise
	var mats := {}
	for key: String in _level["materials"]:
		var tint := LevelData.color(_level["materials"][key])
		match key:
			"inlay": mats[key] = _mat(tint.darkened(0.25).lerp(Color(0.5, 0.55, 0.55), 0.35), 0.05)   # intarsi: una vena di luce nel pavimento
			"prop": continue
			"paper":
				mats[key] = LevelArt.paper_material(tint, noise)
				_earth_mats[key] = mats[key]
			"grass", "sand", "moor", "salt", "dock", "wreck", "rock", "pale": 
				mats[key] = LevelArt.earth_material(key, tint, noise)
				_earth_mats[key] = mats[key]
			"void": mats[key] = _mat(tint)
			_:
				mats[key] = LevelArt.stone_material(tint, noise)
				_stone_mats.append(mats[key])
	var caves := {}   # "materiale@zona": le tre stanze sotto la mappa hanno la loro materia (cave_art.gd)
	for z: String in CaveArt.KIND:
		caves[z] = CaveArt.material(z, LevelData.color(_level["materials"]["stone"]), noise)
		_stone_mats.append(caves[z])
		for key: String in CaveArt.MATS:
			mats[key + "@" + z] = caves[z]
	# I solidi statici condividono pochi materiali: una mesh unica per (materiale, zona di 16 m) invece di una per scatola.
	# Meno draw call (anche nel passaggio delle ombre); la collisione resta una scatola per solido.
	var batches := {}
	for sd: Dictionary in _level["solids"]:
		var lo := LevelData.v3(sd["min"])
		var hi := LevelData.v3(sd["max"])
		if str(sd["id"]).begins_with("city_crust"):   # la crosta di sale la costruisce il suo enigma
			continue
		if lo.z > ISLES_Z and sd["mat"] in LevelArt.EARTH and sd["mat"] != "rock" and not str(sd["id"]).begins_with("city_vterr"):
			_isles.append(Vector4(lo.x, lo.z, hi.x, hi.z))
		if bool(sd.get("collide", true)) and not str(sd["id"]).begins_with("city_erasable"):
			_box_body(lo, hi)
		if str(sd["id"]).begins_with("city_erasable"):
			_build_erasable(sd, noise)
			continue
		if sd["mat"] == "prop":   # l'ingombro di un arredo: l'aspetto lo disegna furniture.gd
			continue
		var cell := Vector2i(floori((lo.x + hi.x) * 0.5 / BATCH_CELL), floori((lo.z + hi.z) * 0.5 / BATCH_CELL))
		var zone := zone_at((lo + hi) * 0.5)
		var kind := str(sd["mat"]) + "@" + zone if zone in CaveArt.KIND and sd["mat"] in CaveArt.MATS else str(sd["mat"])
		var key := "%s|%d|%d" % [kind, cell.x, cell.y]
		if not batches.has(key):
			batches[key] = {"boxes": [], "mat": mats[kind]}
		var patina := LevelArt.patina(zone)
		batches[key]["boxes"].append([lo, hi, patina, sd["mat"] != "ground"])
		if str(sd["id"]).contains("pillar"):
			for t: Array in LevelArt.pillar_trim(lo, hi):
				batches[key]["boxes"].append([t[0], t[1], patina, true])
	for key: String in batches:
		var mi := MeshInstance3D.new()
		mi.name = "Batch_" + key.replace("|", "_").replace("@", "_").replace("-", "m")
		if MeshBake.has("solid/" + key):
			mi.mesh = MeshBake.take("solid/" + key)
		else:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for b: Array in batches[key]["boxes"]:
				LevelArt.box_faces(st, b[0], b[1], b[2], b[3])
			mi.mesh = MeshBake.keep("solid/" + key, st.commit())
		mi.material_override = batches[key]["mat"]
		add_child(mi)
	# Rampe (cuneo solido: niente spazi sotto)
	for wd: Dictionary in _level["wedges"]:
		var zone := zone_at(LevelData.v3(wd["start"]))
		_add_wedge(LevelData.v3(wd["start"]), LevelData.v3(wd["end"]), float(wd["width"]), mats[str(wd["mat"]) + "@" + zone] if zone in CaveArt.KIND else mats[wd["mat"]])
	CaveArt.build(self, caves, noise, LevelArt.painted(Color.WHITE), _mat, VIS_RANGE + 8.0)


## Coste, prati, cespugli e ombre di contatto dell'Arcipelago (solo aspetto, vedi isle_art.gd).
func _dress_isles(paint: Material) -> void:
	_isle_art = IsleArt.new()
	if not _isle_art.load_baked():
		push_warning("levels/dress.bin non corrisponde al livello: si ricalcola (tools/bake_dress.gd)")
		_compute_dress()
	for m: ShaderMaterial in _earth_mats.values() + _stone_mats:
		_isle_art.setup(m)
	_isle_art.raise(self, _earth_mats, _noise, paint)


## Lento (secondi): lo chiama tools/bake_dress.gd, o il gioco se dress.bin non corrisponde al livello.
func _compute_dress() -> void:
	_isle_art = IsleArt.new()
	var things: Array = []
	for s: Dictionary in _shrines.values():
		things.append([s["pos"], 0.8])
	for c: Node3D in chest_its.values():
		things.append([c.global_position, 0.45])
	for n: Dictionary in _npcs.values():
		if (n["data"].get("walk", []) as Array).is_empty():
			things.append([(n["node"] as Node3D).global_position, 0.2])
	for f: Dictionary in _props.get("furniture", []):
		if str(f["kind"]) == "rug":
			_isle_art.clear.append(Rect2(float(f["pos"][0]) - 2.3, float(f["pos"][2]) - 2.3, 4.6, 4.6))
	_isle_art.bake(_level, things)
	var clear: Array[Rect2] = []
	for g: Dictionary in _props.get("grids", []):
		var pitch := float(g["pitch"])
		clear.append(Rect2(float(g["origin"][0]) - pitch * 0.5, float(g["origin"][1]) - pitch * 0.5, pitch * str(g["rows"][0]).length(), pitch * (g["rows"] as Array).size()))
	var calm: Array[Vector2] = []
	for e: Node3D in enemies:
		if e.kind in e.BOSSES:
			calm.append(Vector2(e.global_position.x, e.global_position.z))
	_isle_art.dress(_level, clear, calm)
	for pd: Dictionary in _glyph_plates + _bells[0]["bells"]:   # cio' che si usa deve restare sgombro
		var at: Vector3 = pd["it"].global_position
		clear.append(Rect2(at.x - 1.0, at.z - 1.0, 2.0, 2.0))
	_isle_art.dress_ruins(_level, clear, LevelArt.patina)


func _build_props() -> void:
	_build_shrines()
	_build_stone()
	_build_chests()
	_build_gates()
	_build_levers()
	_build_glyphs()
	_build_bridges()
	_build_notes()
	_build_hooks()
	_build_beams()
	_build_bells()
	_build_water()
	_build_dial()
	_build_strokes()
	_build_portals()
	_build_winds()
	_build_abyss()
	var paint := ShaderMaterial.new()
	paint.shader = FurnitureShader
	paint.set_shader_parameter("noise_tex", _noise)
	_stone_mats.append(paint)   # anche gli arredi si aprono quando coprono il robot
	_lamps = FurnitureScript.build(self, _props.get("furniture", []), paint)
	_build_npcs()
	var contact := MultiMeshInstance3D.new()   # le ombre di contatto di chi si muove
	contact.set_script(ContactScript)
	contact.main = self
	add_child(contact)
	_build_items()
	_dress_isles(paint)
	if not OS.get_cmdline_user_args().has("--carto-nodepth"):   # (flag di misura)
		depth = DepthArt.new()
		add_child(depth)
		depth.build(_noise, _isles, paint, SEA_Y)
	if not OS.get_cmdline_user_args().has("--carto-nodecor"):   # (flag di misura)
		decor_nodes = DecorScript.build(self, (_level.get("decor", []) as Array).filter(func(q: Dictionary) -> bool: return str(q["kind"]) != "plant" or float(q["pos"][2]) < ISLES_Z), _mat)   # sulle isole il prato lo fa isle_art.gd
	var shelves: Array = []
	for sd: Dictionary in _level["solids"]:
		if str(sd["id"]).begins_with("shelf_"):
			var lo := LevelData.v3(sd["min"])
			shelves.append([lo, LevelData.v3(sd["max"]), lo.x < 2.0])   # il fianco verso il centro della sala (x = 2)
	if not shelves.is_empty():
		var books := LevelArt.books(shelves)
		books.visibility_range_end = VIS_RANGE + 10.0
		add_child(books)


func _build_shrines() -> void:
	for sd: Dictionary in _props["shrines"]:
		_build_shrine(sd)


func _build_shrine(sd: Dictionary) -> void:
	var id := str(sd["id"])
	var pos := LevelData.v3(sd["pos"])
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var body := StaticBody3D.new()
	body.add_child(_box_collision(Vector3(0.9, 1.6, 0.9), Vector3(0, 0.8, 0)))
	root.add_child(body)
	_mesh(root, LevelArt.shrine_mesh(), LevelArt.painted(Color(0.5, 0.53, 0.6)), Vector3.ZERO)
	var glow := _mat(Color(0.4, 1.0, 0.9), 2.2)
	var orb := SphereMesh.new()
	orb.radius = 0.2
	orb.height = 0.4
	_mesh(root, orb, glow, Vector3(0, 1.95, 0))
	# Un anello inclinato gira attorno alla sfera: il santuario e' vivo.
	var ring := TorusMesh.new()
	ring.inner_radius = 0.33
	ring.outer_radius = 0.37
	ring.rings = 24
	ring.ring_segments = 6
	var spin := Node3D.new()
	spin.position = Vector3(0, 1.95, 0)
	root.add_child(spin)
	_mesh(spin, ring, glow, Vector3.ZERO).rotation_degrees.x = 24.0
	create_tween().set_loops().tween_property(spin, "rotation:y", TAU, 7.0).from(0.0)
	var light := OmniLight3D.new()
	light.light_color = Color(0.4, 1.0, 0.9)
	light.light_energy = 1.6
	light.omni_range = 6.0
	light.position = Vector3(0, 2.0, 0)
	root.add_child(light)
	var it := _make_interactable(root, Vector3.ZERO, "Riposa al santuario", float(sd["radius"]), use_shrine.bind(id))
	_shrines[id] = {"it": it, "pos": pos, "spawn": LevelData.v3(sd["spawn"]), "light": light}
	if shrine_it == null:
		shrine_it = it


func _build_stone() -> void:
	var root := Node3D.new()
	root.position = LevelData.v3(_props["stone"]["pos"])
	root.rotation_degrees.y = float(_props["stone"]["yaw"])
	add_child(root)
	var body := StaticBody3D.new()
	body.add_child(_box_collision(Vector3(1.4, 2.4, 0.6), Vector3(0, 1.2, 0)))
	root.add_child(body)
	_mesh(root, LevelArt.slab_mesh(Vector3(1.4, 2.4, 0.6)), LevelArt.painted(Color(0.42, 0.44, 0.48)), Vector3.ZERO)
	var glow := _mat(Color(0.3, 0.9, 1.0), 1.8)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.14
	ring.outer_radius = 0.26
	var r := _mesh(root, ring, glow, Vector3(0, 1.95, 0.32))
	r.rotation_degrees.x = 90.0
	var tri := PrismMesh.new()
	tri.size = Vector3(0.6, 0.5, 0.06)
	_mesh(root, tri, glow, Vector3(0, 1.2, 0.32))
	var dia := BoxMesh.new()
	dia.size = Vector3(0.36, 0.36, 0.06)
	var d := _mesh(root, dia, glow, Vector3(0, 0.5, 0.32))
	d.rotation_degrees.z = 45.0
	stone_it = _make_interactable(root, Vector3(0, 0, 1.2), "Esamina", float(_props["stone"]["radius"]), func() -> void:
		hud.toast("Tre simboli luminosi, dall'alto in basso: un anello, un triangolo e un rombo.\nMeglio annotarli nel taccuino.", 6.0))


func _build_chests() -> void:
	# Tutto viene dai dati: posizione, orientamento, raggio, luce, chiave concessa, bonus e testo.
	for c: Dictionary in _props["chests"]:
		var id: String = c["id"]
		var glow := Color(1.0, 0.8, 0.4)
		if c.has("glow"):
			glow = LevelData.color(c["glow"])
		var it := _make_chest(LevelData.v3(c["pos"]), float(c["yaw"]), float(c["radius"]), glow, "Apri il forziere", open_chest.bind(id), str(c.get("style", "wood")) == "relic")
		chest_its[id] = it
		_chest_data[id] = c
		if chest1_it == null:
			chest1_it = it
		elif chest2_it == null:
			chest2_it = it


func _make_chest(pos: Vector3, yaw: float, radius: float, glow_color: Color, prompt: String, cb: Callable, relic := false) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw
	add_child(root)
	var body := StaticBody3D.new()
	body.add_child(_box_collision(Vector3(0.9, 0.5, 0.6), Vector3(0, 0.25, 0)))
	root.add_child(body)
	# "relic": reliquia di metallo scuro con fasce luminose del colore del forziere (ingranaggio, nucleo); altrimenti legno e ottone.
	var wood := _mat(Color(0.15, 0.19, 0.25)) if relic else _mat(Color(0.5, 0.33, 0.2))
	var trim := _mat(glow_color, 2.4) if relic else _mat(Color(0.85, 0.72, 0.4), 0.4)
	var base := MeshKit.new()
	base.box(Vector3(0.9, 0.46, 0.6), 0.05, Vector3(0, 0.25, 0))
	for sx: float in [-0.38, 0.38]:   # montanti agli angoli e piedini
		base.box(Vector3(0.14, 0.5, 0.66), 0.03, Vector3(sx, 0.25, 0), Color(0.65, 0.65, 0.65))
	wood.vertex_color_use_as_albedo = true
	_mesh(root, base.mesh(), wood, Vector3.ZERO)
	var lid_pivot := Node3D.new()
	lid_pivot.name = "LidPivot"
	lid_pivot.position = Vector3(0, 0.5, -0.3)
	root.add_child(lid_pivot)
	var lid := MeshKit.new()
	lid.box(Vector3(0.94, 0.26, 0.64), 0.11, Vector3(0, 0.1, 0.3))
	_mesh(lid_pivot, lid.mesh(), wood, Vector3.ZERO)
	var band := MeshKit.new()
	band.box(Vector3(0.12, 0.29, 0.68), 0.11, Vector3(0, 0.1, 0.3))
	band.box(Vector3(0.2, 0.2, 0.08), 0.03, Vector3(0, -0.04, 0.63))   # la serratura
	_mesh(lid_pivot, band.mesh(), trim, Vector3.ZERO)
	var light := OmniLight3D.new()
	light.name = "ChestLight"
	light.light_color = glow_color
	light.light_energy = 1.3
	light.omni_range = 5.0
	light.position = Vector3(0, 1.0, 0.3)
	root.add_child(light)
	return _make_interactable(root, Vector3(0, 0, 0.5), prompt, radius, cb)


func _open_chest_visual(it: Node3D) -> void:
	var root := it.get_parent() as Node3D
	var pivot := root.get_node("LidPivot") as Node3D
	var tw := create_tween()
	tw.tween_property(pivot, "rotation_degrees:x", -105.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Sfera luminosa che sale
	var orb := Fx.borrow("shot")
	(orb.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.95, 0.7)
	(orb.material_override as StandardMaterial3D).emission = Color(1.0, 0.9, 0.6)
	orb.global_position = root.to_global(Vector3(0, 0.6, 0.3))
	var tw2 := create_tween()
	tw2.tween_property(orb, "global_position:y", root.global_position.y + 1.8, 0.9).set_ease(Tween.EASE_OUT)
	tw2.tween_property(orb, "scale", Vector3(0.01, 0.01, 0.01), 0.5)
	tw2.tween_callback(func() -> void:
		orb.scale = Vector3.ONE
		Fx.give_back("shot", orb))
	it.set("enabled", false)
	Fx.burst(root.global_position + Vector3(0, 0.7, 0), Color(1.0, 0.9, 0.5), 22, 0.9)
	(root.get_node("ChestLight") as OmniLight3D).light_energy = 0.4


func _build_notes() -> void:
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.92, 0.6, 0.16)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam := CylinderMesh.new()
	beam.top_radius = 0.1
	beam.bottom_radius = 0.34
	beam.height = 2.2
	beam.radial_segments = 10
	beam.rings = 1
	for nd: Dictionary in _props.get("notes", []):
		var id := str(nd["id"])
		var root := Node3D.new()
		root.position = LevelData.v3(nd["pos"]) + Vector3(0, 0.9, 0)
		add_child(root)
		var page := BoxMesh.new()
		page.size = Vector3(0.62, 0.04, 0.82)
		var paper := _mat(Color(0.98, 0.9, 0.62), 1.6)
		var mi := _mesh(root, page, paper, Vector3.ZERO)
		mi.rotation_degrees = Vector3(-20.0, 0.0, 0.0)
		# Un fascio di luce tenue sale dalla pagina: si nota anche da lontano, a camera alta.
		_mesh(root, beam, beam_mat, Vector3(0, 0.9, 0))
		# Fluttua piano: un solo tween ciclico per pagina.
		var tw := create_tween().set_loops()
		tw.tween_property(root, "position:y", root.position.y + 0.12, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(root, "position:y", root.position.y, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var holder := Node3D.new()
		holder.position = LevelData.v3(nd["pos"])
		add_child(holder)
		var it := _make_interactable(holder, Vector3.ZERO, "Raccogli la pagina", float(nd["radius"]), read_note.bind(id))
		_notes[id] = {"it": it, "mesh": mi, "data": nd}


## Raccoglie (la prima volta) e legge una pagina di lore. Si puo' rileggere finche' si e' vicini.
func read_note(id: String) -> void:
	var n: Dictionary = _notes[id]
	var nd: Dictionary = n["data"]
	if id not in notes_found:
		notes_found.append(id)
		Audio.play(&"page_open", player.global_position, -4.0)
		Fx.burst((n["mesh"] as Node3D).global_position, Color(1.0, 0.95, 0.7), 12, 0.6)
		_mark_note_collected(id)
		_sync_notebook()
		_autosave()
	hud.toast("%s%s%s" % [Lang.t(str(nd["title"])).to_upper(), "\n", Lang.t(str(nd["text"]))], 9.0)


func _mark_note_collected(id: String) -> void:
	var n: Dictionary = _notes[id]
	(n["it"] as Node3D).set("prompt", "Rileggi la pagina")
	var mat := (n["mesh"] as MeshInstance3D).material_override as StandardMaterial3D
	mat.emission_energy_multiplier = 0.2   # gia' raccolta: si spegne


func _sync_notebook() -> void:
	var pages: Array = []
	for id: String in notes_found:
		pages.append({"title": _notes[id]["data"]["title"], "text": _notes[id]["data"]["text"]})
	notebook.call("set_pages", pages)


func _build_gates() -> void:
	var iron := LevelArt.painted(Color(0.34, 0.28, 0.29), 0.6)
	var colors := _key_colors()
	for gd: Dictionary in _props["gates"]:
		var id := str(gd["id"])
		var lo := LevelData.v3(gd["min"])
		var hi := LevelData.v3(gd["max"])
		var body := _box_body(lo, hi)
		var crack := bool(gd.get("crack", false))
		if crack:   # muro crepato: niente serratura, lo apre solo un'esplosione
			_mesh(body, LevelArt.cracked_wall_mesh(hi - lo), LevelArt.painted(Color(0.46, 0.42, 0.44), 0.9), Vector3.ZERO)
		else:
			_mesh(body, LevelArt.gate_mesh(hi - lo), iron, Vector3.ZERO)
		# La serratura ha il colore della chiave che la apre: si capisce da lontano (e si ricorda) quale oggetto serve.
		if not crack:
			_mesh(body, LevelArt.gate_lock_mesh(hi - lo), _mat(colors.get(str(gd["opened_by"]), Color(1.0, 0.25, 0.2)), 1.7), Vector3(0, 0.35, 0))
		var hint_it: Node3D = null
		if gd.get("hint") != null:
			var text := str(gd.get("hint_text", "Il cancello è sbarrato. Non si apre da questo lato."))
			hint_it = _make_interactable(self, LevelData.v3(gd["hint"]), "Esamina il muro" if bool(gd.get("crack", false)) else "Esamina il cancello", float(gd.get("hint_radius", 2.4)), func() -> void:
				if id == "city" and Paths.is_demo() and keys.has("core"):
					end_demo()
				else:
					hud.toast(text, 4.0))
			if gate_hint_it == null:
				gate_hint_it = hint_it
		_gates[id] = {"body": body, "col": body.get_child(0) as CollisionShape3D, "opened_by": str(gd["opened_by"]), "hint_it": hint_it, "crack": crack}


## Colore di ogni chiave: quello del forziere che la contiene; leve, segni e Custode hanno il loro.
func _key_colors() -> Dictionary:
	var out := {"lever": Color(1.0, 0.25, 0.2), "forge": Color(1.0, 0.25, 0.2), "glyphs": Color(0.3, 0.9, 1.0), "warden": Color(1.0, 0.65, 0.15), "beam": Color(1.0, 0.45, 0.8),
		"sl_a": Color(1.0, 0.8, 0.85), "light": Color(1.0, 0.75, 0.3), "bells": Color(0.8, 0.6, 1.0), "arena1": Color(1.0, 0.4, 0.35), "arena2": Color(1.0, 0.4, 0.35), "margin": Color(0.4, 0.45, 0.8), "eraser": Color(1.0, 0.7, 0.75), "tower": Color(0.9, 0.95, 1.0), "double": Color(0.7, 0.6, 1.0)}
	for c: Dictionary in _props["chests"]:
		if c.get("grants") != null and c.has("glow"):
			out[str(c["grants"])] = LevelData.color(c["glow"])
	return out


func _build_levers() -> void:
	for ld: Dictionary in _props["levers"]:
		var id := str(ld["id"])
		var lever_root := Node3D.new()
		lever_root.position = LevelData.v3(ld["pos"])
		add_child(lever_root)
		var lbase := MeshKit.new()
		lbase.box(Vector3(0.8, 0.16, 0.8), 0.04, Vector3(0, 0.08, 0), Color(0.75, 0.75, 0.8))
		for sx: float in [-0.17, 0.17]:   # le due guance tra cui scorre l'asta
			lbase.box(Vector3(0.16, 0.42, 0.56), 0.06, Vector3(sx, 0.3, 0))
		_mesh(lever_root, lbase.mesh(), LevelArt.painted(Color(0.42, 0.44, 0.5)), Vector3.ZERO)
		var pivot := Node3D.new()
		pivot.name = "LeverPivot"
		pivot.position = Vector3(0, 0.4, 0)
		pivot.rotation_degrees.x = 30.0
		lever_root.add_child(pivot)
		var stick := CylinderMesh.new()
		stick.top_radius = 0.05
		stick.bottom_radius = 0.05
		stick.height = 0.9
		_mesh(pivot, stick, _mat(Color(0.7, 0.7, 0.75)), Vector3(0, 0.45, 0))
		var knob := SphereMesh.new()
		knob.radius = 0.12
		knob.height = 0.24
		_mesh(pivot, knob, _mat(Color(1.0, 0.25, 0.2), 2.0), Vector3(0, 0.95, 0))
		var it := _make_interactable(lever_root, Vector3(0, 0, 0.8), "Tira la leva", float(ld["radius"]), pull_lever.bind(id))
		_levers[id] = {"it": it, "grants": str(ld["grants"]), "toast": str(ld.get("toast", ""))}
		if lever_it == null:
			lever_it = it


func _build_glyphs() -> void:
	## Enigma dei simboli (come quelli della stele): premi le placche nell'ordine in cui la stele li mostra.
	if not _props.has("glyphs"):
		return
	var gl: Dictionary = _props["glyphs"]
	var idx := 0
	for pd: Dictionary in gl["plates"]:
		var root := Node3D.new()
		root.position = LevelData.v3(pd["pos"])
		add_child(root)
		var body := StaticBody3D.new()
		body.add_child(_box_collision(Vector3(0.9, 1.3, 0.3), Vector3(0, 0.65, 0)))
		root.add_child(body)
		_mesh(root, LevelArt.slab_mesh(Vector3(0.9, 1.3, 0.3)), LevelArt.painted(Color(0.42, 0.44, 0.48)), Vector3.ZERO)
		var glow := _mat(Color(0.3, 0.9, 1.0), 0.2)
		_glyph_mesh(root, str(pd["kind"]), glow, Vector3(0, 0.78, 0.17))
		var light := OmniLight3D.new()
		light.light_color = Color(0.3, 0.9, 1.0)
		light.light_energy = 1.4
		light.visible = false
		light.omni_range = 3.5
		light.position = Vector3(0, 1.0, 0.6)
		root.add_child(light)
		var it := _make_interactable(root, Vector3(0, 0, 0.8), "Premi il segno", float(pd["radius"]), press_glyph.bind(idx))
		_glyph_plates.append({"it": it, "mat": glow, "light": light, "id": str(pd["id"])})
		idx += 1


func _glyph_mesh(parent: Node3D, kind: String, mat: Material, pos: Vector3) -> void:
	match kind:
		"ring":
			var ring := TorusMesh.new()
			ring.inner_radius = 0.14
			ring.outer_radius = 0.26
			var r := _mesh(parent, ring, mat, pos)
			r.rotation_degrees.x = 90.0
		"triangle":
			var tri := PrismMesh.new()
			tri.size = Vector3(0.6, 0.5, 0.06)
			_mesh(parent, tri, mat, pos)
		_:
			var dia := BoxMesh.new()
			dia.size = Vector3(0.36, 0.36, 0.06)
			var d := _mesh(parent, dia, mat, pos)
			d.rotation_degrees.z = 45.0


func _light_plate(i: int, on: bool) -> void:
	var pl: Dictionary = _glyph_plates[i]
	(pl["mat"] as StandardMaterial3D).emission_energy_multiplier = 3.0 if on else 0.2
	(pl["light"] as OmniLight3D).light_energy = 1.4
	(pl["light"] as OmniLight3D).visible = on   # spenta = fuori dal conto delle luci


func press_glyph(idx: int) -> void:
	var gl: Dictionary = _props["glyphs"]
	var key := str(gl["grants"])
	if keys.has(key) or idx < 0 or idx >= _glyph_plates.size():
		return
	var it: Node3D = _glyph_plates[idx]["it"]
	if idx == glyph_progress:
		glyph_progress += 1
		_light_plate(idx, true)
		if glyph_progress >= _glyph_plates.size():
			Audio.play(&"chest_open", it.global_position)
			grant_key(key)
			hud.toast("I tre segni si accendono, uno dopo l'altro.\nNel cortile, a sud del santuario, un portale si apre.", 5.0)
			_autosave()
		else:
			Audio.play(&"blip", it.global_position)
			hud.toast("Il segno si accende.", 1.8)
		return
	# Ordine sbagliato: tutto si spegne. Se era il primo segno, si riparte da lui.
	for i in range(_glyph_plates.size()):
		_light_plate(i, false)
	Audio.play(&"page_close", it.global_position)
	if idx == 0:
		glyph_progress = 1
		_light_plate(0, true)
		hud.toast("I segni si spengono. Si riparte dal primo.", 2.5)
	else:
		glyph_progress = 0
		hud.toast("I segni si spengono: l'ordine è sbagliato.\n(La stele nel cortile li mostra dall'alto in basso.)", 3.5)


## Anelli del rampino: un palo con un cerchio luminoso, che si accende quando hai il rampino e sei a portata.
func _build_hooks() -> void:
	var post := MeshKit.new()
	post.frustum(0.22, 0.16, 0.12, 6)
	post.frustum(0.07, 0.05, 1.25, 6, Vector3(0, 0.1, 0))
	var post_mesh := post.mesh()
	var mat := LevelArt.painted(Color(0.42, 0.42, 0.48))
	for hd: Dictionary in _props.get("hooks", []):
		var root := Node3D.new()
		root.position = LevelData.v3(hd["pos"])
		add_child(root)
		_mesh(root, post_mesh, mat, Vector3.ZERO)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.19
		ring.outer_radius = 0.28
		ring.rings = 18
		ring.ring_segments = 6
		var glow := _mat(Color(0.5, 1.0, 0.75), 0.4)
		_mesh(root, ring, glow, Vector3(0, 1.55, 0)).rotation_degrees = Vector3(90.0, 45.0, 0.0)
		_hooks.append({"id": str(hd["id"]), "pos": root.position, "land": LevelData.v3(hd["land"]), "range": float(hd["range"]), "mat": glow})


## Tutti gli enigmi del raggio: quello delle Gallerie (`beam`) e quelli che attraversano piu' stanze (`beams`).
func _build_beams() -> void:
	var all: Array = []
	if _props.has("beam"):
		all.append(_props["beam"])
	all.append_array(_props.get("beams", []))
	for data: Dictionary in all:
		var node := Node3D.new()
		node.set_script(BeamPuzzleScript)
		add_child(node)
		node.setup(data, _level["solids"])
		var key := str(data["grants"])
		node.solved.connect(_on_beam_solved.bind(key))
		var its: Array[Node3D] = []
		var i := 0
		for m: Dictionary in data["mirrors"]:
			its.append(_make_interactable(self, LevelData.v3(m["pos"]), "Gira lo specchio", float(m["radius"]), node.turn.bind(i)))
			i += 1
		_mirror_its.append_array(its)
		_beams.append({"node": node, "grants": key, "its": its})
		if beam == null:
			beam = node


## Campane: si suonano in giro per la citta'; l'ordine giusto e' quello dei dati (e si deduce dalle pagine).
func _build_bells() -> void:
	var frame := MeshKit.new()
	for sx: float in [-0.62, 0.62]:
		frame.box(Vector3(0.16, 2.1, 0.22), 0.05, Vector3(sx, 1.05, 0))
		frame.box(Vector3(0.34, 0.14, 0.6), 0.04, Vector3(sx, 0.07, 0), Color(0.8, 0.8, 0.8))
	frame.box(Vector3(1.6, 0.18, 0.26), 0.06, Vector3(0, 2.1, 0), Color(0.85, 0.85, 0.85))
	var frame_mesh := frame.mesh()
	var cup := MeshKit.new()
	cup.frustum(0.38, 0.3, 0.16, 10, Vector3(0, -0.72, 0), Color(0.8, 0.8, 0.8))
	cup.frustum(0.3, 0.22, 0.34, 10, Vector3(0, -0.56, 0))
	cup.frustum(0.22, 0.09, 0.14, 10, Vector3(0, -0.22, 0))
	cup.frustum(0.09, 0.07, 0.16, 6, Vector3(0, -0.86, 0), Color(0.5, 0.5, 0.5))
	var cup_mesh := cup.mesh()
	for puzzle: Dictionary in _props.get("bells", []):
		var rec := {"grants": str(puzzle["grants"]), "progress": 0, "bells": []}
		var idx := 0
		for b: Dictionary in puzzle["bells"]:
			var root := Node3D.new()
			root.position = LevelData.v3(b["pos"])
			root.rotation_degrees.y = 45.0
			add_child(root)
			var body := StaticBody3D.new()
			body.add_child(_box_collision(Vector3(1.5, 1.4, 0.5), Vector3(0, 0.7, 0)))
			root.add_child(body)
			_mesh(root, frame_mesh, LevelArt.painted(Color(0.36, 0.3, 0.3)), Vector3.ZERO)
			var swing := Node3D.new()
			swing.position.y = 2.0
			root.add_child(swing)
			var mat := LevelArt.painted(LevelData.color(b["color"]), 0.4)
			mat.emission_enabled = true
			mat.emission = LevelData.color(b["color"])
			mat.emission_energy_multiplier = 0.08
			_mesh(swing, cup_mesh, mat, Vector3.ZERO)
			var it := _make_interactable(root, Vector3.ZERO, "Suona " + str(b["name"]), float(b["radius"]), ring_bell.bind(_bells.size(), idx))
			rec["bells"].append({"it": it, "swing": swing, "mat": mat, "pitch": float(b["pitch"]), "id": str(b["id"]), "root": root})
			idx += 1
		_bells.append(rec)


func ring_bell(puzzle: int, idx: int) -> void:
	var rec: Dictionary = _bells[puzzle]
	var b: Dictionary = rec["bells"][idx]
	var at := (b["root"] as Node3D).global_position
	Audio.play(&"parry", at, 0.0, 0.34 * float(b["pitch"]))
	var tw := create_tween()
	for a: float in [0.5, -0.38, 0.24, -0.12, 0.0]:
		tw.tween_property(b["swing"], "rotation:x", a, 0.22).set_trans(Tween.TRANS_SINE)
	if keys.has(rec["grants"]):
		return
	if idx == int(rec["progress"]):
		rec["progress"] = idx + 1
		if idx + 1 >= (rec["bells"] as Array).size():
			grant_key(rec["grants"])
			hud.toast("Una giornata intera, dalla prima lanterna al silenzio.\nTra le Campane, una porta si apre.", 5.0)
			_autosave()
		else:
			hud.toast("Il rintocco resta sospeso. Un altro sembra aspettare.", 2.2)
	else:
		var was := int(rec["progress"])
		rec["progress"] = 1 if idx == 0 else 0
		if was > 0 or idx != 0:
			hud.toast("Il rintocco si spegne subito: la giornata non cominciava così.", 2.6)
	_light_bells(rec)


func _light_bells(rec: Dictionary) -> void:
	for i in range((rec["bells"] as Array).size()):
		(rec["bells"][i]["mat"] as StandardMaterial3D).emission_energy_multiplier = 0.9 if i < int(rec["progress"]) else 0.08


## Vasche delle Chiuse: l'acqua sale quando arriva la sua chiave (tirata in un'altra stanza).
func _build_water() -> void:
	for wd: Dictionary in _props.get("water", []):
		var lo: Array = wd["min"]
		var hi: Array = wd["max"]
		var plane := PlaneMesh.new()
		plane.size = Vector2(float(hi[0]) - float(lo[0]), float(hi[1]) - float(lo[1]))
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/water.gdshader")
		var mi := _mesh(self, plane, mat, Vector3((float(lo[0]) + float(hi[0])) * 0.5, WATER_LOW, (float(lo[1]) + float(hi[1])) * 0.5))
		mi.visibility_range_end = VIS_RANGE + 8.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_waters.append({"key": str(wd["key"]), "mesh": mi})


## Il quadrante della piazza: un cristallo per sigillo, che si accende quando lo riporti.
func _build_dial() -> void:
	if not _props.has("dial"):
		return
	var root := Node3D.new()
	root.position = LevelData.v3(_props["dial"]["pos"])
	add_child(root)
	var k := MeshKit.new()
	k.frustum(0.92, 0.8, 0.14, 12)
	k.frustum(0.12, 0.05, 1.3, 6, Vector3(0, 0.14, 0), Color(1.2, 1.1, 0.9))
	_mesh(root, k.mesh(), LevelArt.painted(Color(0.5, 0.48, 0.5)), Vector3.ZERO)
	var colors := _key_colors()
	var n := 0
	for s: String in _props["dial"]["seals"]:
		var mat := _mat(colors.get(s, Color.WHITE), 0.03)
		var a := TAU * (float(n) + 0.5) / 4.0
		_mesh(root, _seal_mesh(s), mat, Vector3(cos(a) * 0.55, 0.18, sin(a) * 0.55))
		_dial_gems[s] = mat
		n += 1


## Ogni sigillo ha la sua sagoma (goccia, fiamma, campana, mano): non serve distinguere i colori.
func _seal_mesh(id: String) -> Mesh:
	var k := MeshKit.new()
	match id:
		"s_water":
			k.frustum(0.05, 0.15, 0.1, 10)
			k.frustum(0.15, 0.0, 0.34, 10, Vector3(0, 0.1, 0))
		"s_light":
			k.frustum(0.12, 0.17, 0.12, 5)
			k.frustum(0.17, 0.02, 0.2, 5, Vector3(0, 0.12, 0))
			k.frustum(0.09, 0.0, 0.22, 4, Vector3(0.1, 0.16, 0))
			k.frustum(0.08, 0.0, 0.3, 4, Vector3(-0.07, 0.16, 0.03))
		"s_bells":
			k.frustum(0.19, 0.15, 0.08, 10)
			k.frustum(0.15, 0.1, 0.18, 10, Vector3(0, 0.08, 0))
			k.frustum(0.1, 0.03, 0.08, 10, Vector3(0, 0.26, 0))
			k.frustum(0.04, 0.04, 0.08, 6, Vector3(0, 0.34, 0))
		_:
			k.box(Vector3(0.24, 0.2, 0.08), 0.02, Vector3(0, 0.1, 0))
			for i in range(4):
				k.box(Vector3(0.045, [0.15, 0.2, 0.18, 0.13][i], 0.07), 0.015, Vector3(-0.09 + 0.06 * i, 0.2 + [0.15, 0.2, 0.18, 0.13][i] * 0.5, 0))
			k.box(Vector3(0.05, 0.14, 0.07), 0.015, Vector3(0.15, 0.14, 0), Color.WHITE, Basis(Vector3.BACK, -0.6))
	return k.mesh()


# --- Storia: scene, scelta finale, personaggi che si spostano ---

## Mostra una scena di levels/story.json (una volta sola). In partita partono da sole; nei test solo se richieste.
func play_scene(id: String) -> bool:
	var flag := "scene_" + id
	if flag in flags or not _scenes.has(id) or dialogue.is_open() or get_tree().paused:
		return false
	var sc: Dictionary = _scenes[id]
	flags.append(flag)
	_choice_handler = _on_choice
	var choices: Array = (sc.get("choices", []) as Array).duplicate()
	for ex: Dictionary in sc.get("extra", []):   # risposte che bisogna essersi guadagnati
		if (ex["keys"] as Array).all(func(k: Variant) -> bool: return keys.has(str(k))):
			choices.append(ex["text"])
	dialogue.start(str(sc.get("speaker", "")), LevelData.color(sc.get("color", [0.8, 0.85, 0.9])), sc["lines"], float(sc.get("voice", 1.0)), choices)
	return true


func queue_scene(id: String, delay := 0.0) -> void:
	if scenes_auto and ("scene_" + id) not in flags and id not in _scene_queue:
		_scene_queue.append(id)
		_scene_wait = maxf(_scene_wait, delay)


func _update_scenes(delta: float) -> void:
	if _scene_queue.is_empty() or _dying:
		return
	_scene_wait -= delta
	if _scene_wait <= 0.0 and play_scene(_scene_queue[0]):
		_scene_queue.remove_at(0)


func _on_choice(index: int) -> void:
	ending_choice = ["finish", "leave", "share"][clampi(index, 0, 2)]
	flags.append("end_" + ending_choice)
	_autosave()
	_trigger_ending()


## Alcuni personaggi si spostano quando la storia avanza (`moves` in story.json: vale l'ultimo con le chiavi giuste).
func _place_npcs() -> void:
	for n: Dictionary in _npcs.values():
		for mv: Dictionary in n["data"].get("moves", []):
			var ok := true
			for k: Variant in mv["keys"]:
				ok = ok and keys.has(str(k))
			if ok:
				(n["node"] as Node3D).call("move_to", LevelData.v3(mv["pos"]), float(mv["yaw"]))


## Un nemico di un'arena e' caduto: se era l'ultimo del gruppo, la stanza si apre.
func _on_group_defeated(group: String) -> void:
	for e in enemies:
		if e.group == group and e.alive:
			return
	if keys.has(group):
		return
	grant_key(group)
	hud.toast("Silenzio. Da qualche parte una grata si alza.", 3.5)
	_autosave()


## Specchi, personaggi, santuari e forzieri fuori dall'inquadratura non si disegnano (nemmeno nelle ombre).
func _cull_far() -> void:
	var at := player.global_position
	for b: Dictionary in _beams:
		(b["node"] as Node3D).visible = at.distance_to(b["node"].center) < CULL_RADIUS + b["node"].extent
	for rec: Dictionary in _bells:
		for b: Dictionary in rec["bells"]:
			(b["root"] as Node3D).visible = at.distance_to((b["root"] as Node3D).global_position) < CULL_RADIUS
	if at.z > ISLES_Z and not _isles.is_empty():
		_update_sea()
	for n: Dictionary in _npcs.values():
		var near := at.distance_to((n["node"] as Node3D).global_position) < CULL_RADIUS
		(n["node"] as Node3D).visible = near
		if near:   # il segno compare se il prossimo dialogo e' un incarico (da prendere, da portare avanti o da chiudere)
			(n["node"] as Node3D).call("set_mark", bool(_pick_dialog(str(n["data"]["id"])).get("quest", false)))
	for sh: Dictionary in _shrines.values():
		((sh["it"] as Node3D).get_parent() as Node3D).visible = at.distance_to(sh["pos"]) < CULL_RADIUS + 6.0   # con la portata della luce
	for it: Node3D in chest_its.values():
		(it.get_parent() as Node3D).visible = at.distance_to(it.global_position) < CULL_RADIUS + 5.0


## Disegni a un tratto del Margine: completarne uno disegna un ponte.
func _build_strokes() -> void:
	for data: Dictionary in _props.get("strokes", []):
		var node := Node3D.new()
		node.set_script(StrokePuzzle)
		add_child(node)
		node.setup(data)
		node.solved.connect(func() -> void:
			grant_key(str(data["grants"]))
			hud.toast(str(data["toast"]), 5.0)
			_autosave())
		_strokes.append({"node": node, "grants": str(data["grants"]), "data": data})
	for data: Dictionary in _props.get("grids", []):
		var node := Node3D.new()
		node.set_script(GridPuzzle)
		add_child(node)
		node.setup(data, self)
		node.solved.connect(func() -> void:
			grant_key(str(data["grants"]))
			hud.toast(str(data["toast"]), 5.0)
			_autosave())
		_strokes.append({"node": node, "grants": str(data["grants"]), "data": data, "grid": true})


# --- La pagina bianca, il vento, il mare (terzo atto) ---

## Due fogli in piedi, uno nella Torre e uno sul molo: toccarne uno porta all'altro.
func _build_portals() -> void:
	for d: Dictionary in _props.get("portals", []):
		var rec := {"data": d, "its": [], "roots": []}
		for side: Array in [["a", "b_out", "name"], ["b", "a_out", "back"]]:
			var root := Node3D.new()
			root.position = LevelData.v3(d[side[0]])
			add_child(root)
			var k := MeshKit.new()
			k.box(Vector3(1.5, 2.3, 0.05), 0.0, Vector3(0, 1.4, 0))
			var sheet := _mesh(root, k.mesh(), _mat(Color(0.97, 0.95, 0.88), 0.5), Vector3.ZERO)
			var tw := create_tween().set_loops()
			tw.tween_property(sheet, "position:y", 0.12, 2.2).set_trans(Tween.TRANS_SINE)
			tw.tween_property(sheet, "position:y", 0.0, 2.2).set_trans(Tween.TRANS_SINE)
			var rim := MeshKit.new()   # un filo d'inchiostro lungo il bordo, mai chiuso: manca un angolo
			rim.box(Vector3(1.36, 0.035, 0.07), 0.0, Vector3(0, 0.36, 0))
			rim.box(Vector3(0.035, 2.1, 0.07), 0.0, Vector3(-0.66, 1.4, 0))
			rim.box(Vector3(0.035, 1.5, 0.07), 0.0, Vector3(0.66, 1.1, 0))
			rim.box(Vector3(0.9, 0.035, 0.07), 0.0, Vector3(-0.22, 2.44, 0))
			_mesh(sheet, rim.mesh(), LevelArt.painted(Color(0.16, 0.18, 0.3)), Vector3.ZERO)
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.95, 0.82)
			light.light_energy = 1.4
			light.omni_range = 5.0
			light.position = Vector3(0, 1.6, 0.8)
			root.add_child(light)
			root.visible = false
			var it := _make_interactable(root, Vector3.ZERO, str(d[side[2]]), float(d["radius"]), travel.bind(LevelData.v3(d[side[1]]), side[0] == "a"))
			it.set("enabled", false)
			rec["its"].append(it)
			rec["roots"].append(root)
		_portals.append(rec)


## Attraversa la pagina: dissolvenza, dall'altra parte, dissolvenza.
func travel(to: Vector3, out_there: bool) -> void:
	if _travelling or _dying:
		return
	_travelling = true
	Audio.play(&"page_open", player.global_position, 2.0, 0.7)
	await hud.fade(1.0, 0.7)
	player.teleport_to(to)
	checkpoint_id = "isle_port" if out_there else "city_plaza"
	checkpoint_pos = _shrines[checkpoint_id]["spawn"]
	_snap_camera()
	_update_tint(0.0, true)
	_cull_far()
	_autosave()
	if out_there:
		queue_scene("arrival", 1.4)
	await hud.fade(0.0, 0.9)
	_travelling = false


## Vento a raffiche sul Crinale: soffia per `on` secondi ogni `period`. Un attimo prima l'aria si riempie di strisce.
func _build_winds() -> void:
	for d: Dictionary in _props.get("winds", []):
		var lo: Array = d["min"]
		var hi: Array = d["max"]
		var push := Vector3(float(d["push"][0]), 0, float(d["push"][1]))
		var fx := GPUParticles3D.new()
		fx.amount = 36
		fx.lifetime = 0.7
		fx.emitting = false
		fx.local_coords = false
		fx.position = Vector3((float(lo[0]) + float(hi[0])) * 0.5, 0.9, (float(lo[1]) + float(hi[1])) * 0.5) - push.normalized() * 2.5
		fx.visibility_aabb = AABB(Vector3(-9, -3, -9), Vector3(18, 6, 18))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3((float(hi[0]) - float(lo[0])) * 0.5, 0.8, (float(hi[1]) - float(lo[1])) * 0.5)
		pm.direction = push.normalized()
		pm.spread = 4.0
		pm.gravity = Vector3.ZERO
		pm.initial_velocity_min = 11.0
		pm.initial_velocity_max = 16.0
		fx.process_material = pm
		var streak := BoxMesh.new()
		streak.size = Vector3(0.9, 0.025, 0.025) if absf(push.x) > absf(push.z) else Vector3(0.025, 0.025, 0.9)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.92, 0.97, 1.0, 0.55)
		streak.material = m
		fx.draw_pass_1 = streak
		fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fx)
		_winds.append({"rect": Rect2(float(lo[0]), float(lo[1]), float(hi[0]) - float(lo[0]), float(hi[1]) - float(lo[1])), "push": push,
			"period": float(d["period"]), "on": float(d["on"]), "phase": float(d["phase"]), "fx": fx, "blowing": false})


const WIND_WARN := 0.6

## 0 = calma, 1 = sta per soffiare, 2 = soffia.
func wind_phase(w: Dictionary) -> int:
	var t := fmod(_wind_t + float(w["phase"]), float(w["period"]))
	var calm: float = float(w["period"]) - float(w["on"])
	return 2 if t >= calm else (1 if t >= calm - WIND_WARN else 0)


func _tick_wind(delta: float) -> void:
	_wind_t += delta
	var sum := Vector3.ZERO
	var at := Vector2(player.global_position.x, player.global_position.z)
	for w: Dictionary in _winds:
		var ph := wind_phase(w)
		var close: bool = (w["rect"] as Rect2).grow(16.0).has_point(at)
		(w["fx"] as GPUParticles3D).emitting = ph > 0 and close
		if ph == 2 and not w["blowing"] and close:
			Audio.play(&"swing2", player.global_position, 0.0, 0.32)
		w["blowing"] = ph == 2
		if ph == 2 and (w["rect"] as Rect2).has_point(at) and player.global_position.y > -0.5 and not _sheltered(w["push"]):
			sum += w["push"]
	if not _gust.is_empty():
		_gust["t"] = float(_gust["t"]) - delta
		var who: Node3D = _gust["who"]
		if _gust["t"] <= 0.0 or not is_instance_valid(who) or not bool(who.get("alive")):
			_gust = {}
		else:
			var away := player.global_position - who.global_position
			away.y = 0.0
			sum += away.normalized() * 4.2
	player.wind = sum


## Un muro (o una colonna) sopravvento ripara.
func _sheltered(push: Vector3) -> bool:
	var from := player.global_position + Vector3(0, 0.7, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from - push.normalized() * 2.2)
	q.exclude = [player.get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## La raffica di un boss: spinge via il robot per `secs` secondi.
func gust(who: Node3D, secs: float) -> void:
	_gust = {"who": who, "t": secs}
	Fx.burst(who.global_position + Vector3(0, 0.8, 0), Color(0.9, 0.96, 1.0), 40, 3.0)


## Il mare: quali isole stanno vicino al robot (la risacca si disegna solo attorno a quelle).
func _update_sea() -> void:
	var p := player.global_position
	var near := _isles.duplicate()
	near.sort_custom(func(a: Vector4, b: Vector4) -> bool: return _isle_dist(a, p) < _isle_dist(b, p))
	var out := PackedVector4Array()
	for i in range(8):
		out.append(near[mini(i, near.size() - 1)])
	_sea_mat.set_shader_parameter("isles", out)


static func _isle_dist(r: Vector4, p: Vector3) -> float:
	return Vector2(maxf(maxf(r.x - p.x, p.x - r.z), 0.0), maxf(maxf(r.y - p.z, p.z - r.w), 0.0)).length()


## Una lastra dell'arena della Gomma: corpo e materiale propri, cosi' si puo' cancellare e far tornare.
func _build_erasable(sd: Dictionary, noise: Texture2D) -> void:
	var lo := LevelData.v3(sd["min"])
	var hi := LevelData.v3(sd["max"])
	var body := _box_body(lo, hi)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	LevelArt.box_faces(st, lo - body.position, hi - body.position, Color.WHITE, true)
	var mat := LevelArt.paper_material(LevelData.color(_level["materials"]["paper"]), noise, 0.0)
	_mesh(body, st.commit(), mat, Vector3.ZERO)
	_erasable.append({"body": body, "col": body.get_child(0), "mat": mat, "center": (lo + hi) * 0.5, "t": 0.0})


const ERASE_WARN := 0.9    ## la lastra sbiadisce e trema prima di sparire
const ERASE_HOLD := 5.0    ## quanto resta il buco

## La Gomma cancella la lastra sotto `at` e altre vicine. Le lastre tornano da sole.
func erase_floor(at: Vector3, count: int) -> void:
	var near := _erasable.filter(func(e: Dictionary) -> bool: return e["t"] <= 0.0)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["center"].distance_squared_to(at) < b["center"].distance_squared_to(at))
	for i in range(mini(count, near.size())):
		near[i if i == 0 else mini(near.size() - 1, i + randi() % 3)]["t"] = ERASE_WARN + ERASE_HOLD
	Audio.play(&"mirror", at, -2.0, 0.5)


## Rimette tutte le lastre (il robot e' caduto, o la Gomma e' finita): nessuno resta senza terra sotto i piedi.
func restore_floor() -> void:
	for e: Dictionary in _erasable:
		if e["t"] > 0.0:
			e["t"] = 0.0
			(e["col"] as CollisionShape3D).set_deferred("disabled", false)
			(e["mat"] as ShaderMaterial).set_shader_parameter("fade", 0.0)
			(e["body"] as Node3D).visible = true


func _physics_process(delta: float) -> void:
	if player != null:
		_tick_wind(delta)
	for e: Dictionary in _erasable:
		if e["t"] <= 0.0:
			continue
		e["t"] = maxf(0.0, e["t"] - delta)
		var gone: float = clampf((ERASE_WARN + ERASE_HOLD - e["t"]) / ERASE_WARN, 0.0, 1.0)
		var back: float = clampf(1.0 - e["t"] / 0.5, 0.0, 1.0)   # nell'ultimo mezzo secondo si ridisegna
		var fade := maxf(0.0, gone - back)
		(e["mat"] as ShaderMaterial).set_shader_parameter("fade", fade)
		(e["col"] as CollisionShape3D).disabled = fade > 0.9
		(e["body"] as Node3D).visible = fade < 0.98


## L'abisso sotto il mondo: un piano di nebbia che segue il robot, al posto del nero.
func _build_abyss() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(130, 130)
	var m := ShaderMaterial.new()
	m.shader = AbyssShader
	m.set_shader_parameter("noise_tex", _noise)
	_abyss = MeshInstance3D.new()
	_abyss.mesh = plane
	_abyss.material_override = m
	_abyss_mat = m
	_sea_mat = ShaderMaterial.new()
	_sea_mat.shader = SeaShader
	_sea_mat.set_shader_parameter("noise_tex", _noise)
	_abyss.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_abyss.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_abyss)


func _on_beam_solved(key: String) -> void:
	grant_key(key)
	hud.toast("La luce arriva al cristallo.\nLa porta ricorda cosa vuol dire aprirsi.", 4.5)
	Audio.play(&"chest_open", player.global_position)
	_autosave()


func _build_npcs() -> void:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(STORY_PATH)) != OK or not (json.data is Dictionary):
		push_error("Storia illeggibile: " + STORY_PATH)
		return
	_scenes = json.data.get("scenes", {})
	_quests = json.data.get("quests", [])
	for nd: Dictionary in json.data["npcs"]:
		var id := str(nd["id"])
		var n := Node3D.new()
		n.set_script(NpcScript)
		n.data = nd
		n.position = LevelData.v3(nd["pos"])
		add_child(n)
		_npcs[id] = {"node": n, "data": nd, "it": _make_interactable(n, Vector3.ZERO, "Parla con " + str(nd["name"]), 1.9, talk_to.bind(id))}


func _pick_dialog(id: String) -> Dictionary:
	return NpcScript.pick(_npcs[id]["data"]["dialogs"], {"keys": keys, "notes": notes_found, "opened": chests_opened, "flags": flags})


## Il nome puo' cambiare con la storia (`names`: {flag: nome}).
func npc_name(id: String) -> String:
	var nd: Dictionary = _npcs[id]["data"]
	for f: String in nd.get("names", {}):
		if f in flags:
			return str(nd["names"][f])
	return str(nd["name"])


func talk_to(id: String) -> void:
	var nd: Dictionary = _npcs[id]["data"]
	var d := _pick_dialog(id)
	if d.is_empty() or dialogue.is_open() or get_tree().paused:
		return
	var labels: Array = []
	for ch: Dictionary in d.get("choices", []):
		labels.append(str(ch["text"]))
	_choice_handler = _on_talk_choice.bind(id, d)
	dialogue.start(npc_name(id), LevelData.color(nd["color"]), d["lines"], float(nd.get("voice", 1.0)), labels)
	# I regali e i progressi valgono subito (e si salvano): chiudere il gioco a meta' dialogo non li fa perdere ne' ripetere.
	if bool(d.get("once", false)):
		flags.append(str(d["id"]))
	_apply_outcome(d)
	if bool(d.get("once", false)) or d.has("set"):
		_autosave()


## Effetti di un dialogo o di una risposta: `set` (cose da ricordare) e `bonus`.
func _apply_outcome(d: Dictionary) -> void:
	for f: Variant in d.get("set", []):
		if str(f) not in flags:
			flags.append(str(f))
	if d.has("bonus"):
		_apply_bonus(d["bonus"])
		Audio.play(&"item_get", player.global_position, -3.0)
	_refresh_quests()


func _on_talk_choice(index: int, id: String, d: Dictionary) -> void:
	var ch: Dictionary = d["choices"][index]
	_apply_outcome(ch)
	_autosave()
	if ch.has("lines"):
		var nd: Dictionary = _npcs[id]["data"]
		_choice_handler = Callable()
		dialogue.start(npc_name(id), LevelData.color(nd["color"]), ch["lines"], float(nd.get("voice", 1.0)))


# --- Incarichi ---

func quest_state(q: Dictionary) -> int:
	return 2 if str(q["done"]) in flags else (1 if str(q["start"]) in flags else 0)


func quests_done() -> int:
	return _quests.filter(func(q: Dictionary) -> bool: return quest_state(q) == 2).size()


## Aggiorna taccuino, oggetti nel mondo e nomi; annuncia gli incarichi nuovi o finiti (non al caricamento).
func _refresh_quests(announce := true) -> void:
	var shown: Array = []
	for q: Dictionary in _quests:
		var st := quest_state(q)
		var was := int(_quest_seen.get(q["id"], 0))
		_quest_seen[q["id"]] = st
		if st > was and announce:
			hud.toast(Lang.t("INCARICO COMPLETATO\n%s" if st == 2 else "NUOVO INCARICO\n%s\n(I dettagli sono nel taccuino.)") % Lang.t(q["title"]), 4.5)
		if st > 0:
			var steps: Array = []
			for step: Dictionary in q["steps"]:
				if step.has("after") and str(step["after"]) not in flags:
					continue   # un passo che non si conosce ancora
				steps.append({"text": step["text"], "done": str(step["flag"]) in flags})
			shown.append({"title": q["title"], "done": st == 2, "steps": steps})
	notebook.call("set_quests", shown)
	for id: String in _items:
		var on: bool = str(_items[id]["data"]["needs"]) in flags and ("it_" + id) not in flags
		(_items[id]["node"] as Node3D).visible = on
		(_items[id]["it"] as Node3D).set("enabled", on)
	for id: String in _npcs:
		(_npcs[id]["it"] as Node3D).set("prompt", "Parla con " + npc_name(id))


func _build_items() -> void:
	for d: Dictionary in _props.get("items", []):
		var root := Node3D.new()
		root.position = LevelData.v3(d["pos"])
		add_child(root)
		var k := MeshKit.new()
		k.frustum(0.0, 0.2, 0.2, 6)
		k.frustum(0.2, 0.0, 0.26, 6, Vector3(0, 0.2, 0))
		var gem := _mesh(root, k.mesh(), _mat(LevelData.color(d["color"]), 1.4), Vector3(0, 0.7, 0))
		var tw := create_tween().set_loops()
		tw.tween_property(gem, "rotation:y", TAU, 5.0).from(0.0)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.42
		ring.outer_radius = 0.48
		_mesh(root, ring, _mat(LevelData.color(d["color"]), 1.0), Vector3(0, 0.05, 0))
		var id := str(d["id"])
		var it := _make_interactable(root, Vector3.ZERO, "Raccogli " + str(d["name"]), float(d["radius"]), pick_item.bind(id))
		it.set("enabled", false)
		root.visible = false
		_items[id] = {"node": root, "it": it, "data": d}


func pick_item(id: String) -> void:
	if ("it_" + id) in flags:
		return
	flags.append("it_" + id)
	var node: Node3D = _items[id]["node"]
	Audio.play(&"item_get", node.global_position, -2.0)
	Fx.burst(node.global_position + Vector3(0, 0.7, 0), LevelData.color(_items[id]["data"]["color"]), 20, 0.8)
	_refresh_quests()
	hud.toast(str(_items[id]["data"]["text"]), 6.0)
	_autosave()


func _apply_bonus(bonus: Dictionary) -> void:
	if bonus.has("max_hp"):
		player.add_max_hp(int(bonus["max_hp"]))
	if bonus.has("max_stamina"):
		player.add_max_stamina(float(bonus["max_stamina"]))
	if bonus.has("max_flasks"):
		player.add_max_flasks(int(bonus["max_flasks"]))
	if bonus.has("max_bombs"):
		player.add_max_bombs(int(bonus["max_bombs"]))


func _on_tool_requested(tool: String) -> void:
	if tool == "bombs":
		throw_bomb()
	elif tool == "hook":
		fire_hook()
	elif tool == "decoy":
		place_decoy()


# --- La Sagoma ---

## Quante lastre doppie si sono aperte: ognuna migliora la Sagoma (decoy.gd).
func decoy_level() -> int:
	var n := 0
	for id in chests_opened:
		n += int((_chest_data[id].get("bonus", {}) as Dictionary).get("decoy", 0))
	return mini(n, 3)


func decoy_max() -> int:
	return 2 if decoy_level() >= 2 else 1


## Lascia un doppio di carta dove sta il robot. Non finiscono: si aspetta che il foglio nuovo si asciughi.
func place_decoy() -> bool:
	if decoys < 1:
		hud.toast("Il foglio non è ancora asciutto: un momento.", 1.2)
		return false
	if not player.is_on_floor():
		return false
	decoys -= 1
	var d: StaticBody3D = DecoyScript.new()
	d.host = self
	d.level = decoy_level()
	d.position = player.global_position
	d.torn.connect(_on_decoy_torn)
	add_child(d)
	_sync_hud()
	return true


func _on_decoy_torn(pos: Vector3) -> void:
	if decoy_level() < 3:
		return
	Fx.burst(pos + Vector3(0, 0.5, 0), Color(0.16, 0.14, 0.26), 40, 1.8)
	Fx.flash(pos, DECOY_SPLASH)
	Audio.play(&"boom", pos, -5.0, 1.5)
	for e in enemies:
		if e.alive and e.global_position.distance_to(pos) < DECOY_SPLASH + 0.4:
			e.take_damage(1, pos)
			if e.kind not in e.BOSSES:
				e.stun(1.3)


func _tick_decoys(delta: float) -> void:
	if not keys.has("decoy") or decoys >= decoy_max():
		return
	_decoy_t += delta
	if _decoy_t >= DECOY_RECHARGE:
		_decoy_t = 0.0
		decoys += 1
		_sync_hud()


func throw_bomb() -> void:
	if player.bombs <= 0:
		hud.toast("Bombe finite. Il santuario le ricarica.", 1.8)
		return
	player.bombs -= 1
	var b := Node3D.new()
	b.set_script(BombScript)
	b.velocity = player.facing * 4.6 + Vector3(0, 5.0, 0)
	b.exclude = [player.get_rid()] as Array[RID]
	b.exploded.connect(_explode)
	b.position = player.global_position + player.facing * 0.3 + Vector3(0, 0.9, 0)
	add_child(b)
	_sync_hud()


func _explode(pos: Vector3, walls := true) -> void:
	Audio.play(&"boom", pos, 2.0)
	Fx.burst(pos, Color(1.0, 0.75, 0.35), 34, 2.0)
	Fx.burst(pos + Vector3(0, 0.3, 0), Color(0.45, 0.42, 0.42, 0.8), 26, 1.1)
	Fx.flash(pos, BLAST_RADIUS)
	Fx.add_trauma(0.65)
	for e in enemies:
		if e.alive and e.global_position.distance_to(pos) < BLAST_RADIUS + 0.4:
			e.take_damage(BLAST_DAMAGE, pos, true)
	if not bool(player.call("is_dead")) and player.global_position.distance_to(pos) < BLAST_SELF_RADIUS:
		player.take_damage(1, pos)
	for b: Node3D in perks.barrels:   # i barili vicini partono subito dopo
		if b.live and b.global_position.distance_to(pos) < BLAST_RADIUS + 0.3:
			get_tree().create_timer(0.14).timeout.connect(b.explode)
	if not walls:
		return
	for id: String in _gates:
		var g: Dictionary = _gates[id]
		if g["crack"] and id not in walls_broken:
			var center: Vector3 = (g["body"] as Node3D).global_position
			var half: Vector3 = ((g["col"] as CollisionShape3D).shape as BoxShape3D).size * 0.5
			if pos.clamp(center - half, center + half).distance_to(pos) < BLAST_RADIUS - 0.3:   # dal punto del muro piu' vicino
				break_wall(id)


## Una bomba lanciata da un nemico: ferisce solo il robot.
func hostile_blast(pos: Vector3) -> void:
	Audio.play(&"boom", pos, -4.0, 1.2)
	Fx.burst(pos, Color(1.0, 0.6, 0.3), 24, 1.5)
	Fx.flash(pos, BombScript.HOSTILE_RADIUS)
	Fx.add_trauma(0.3)
	if not bool(player.call("is_dead")) and player.global_position.distance_to(pos) < BombScript.HOSTILE_RADIUS + 0.2:
		player.take_damage(1, pos)


## Abbatte un muro crepato. `instant` = ripristino del salvataggio, senza effetti.
func break_wall(id: String, instant := false) -> void:
	if id in walls_broken or not _gates.has(id) or not bool(_gates[id]["crack"]):
		return
	walls_broken.append(id)
	var g: Dictionary = _gates[id]
	if g["hint_it"] != null:
		(g["hint_it"] as Node3D).set("enabled", false)
	var body: StaticBody3D = g["body"]
	var col: CollisionShape3D = g["col"]
	body.visible = false
	if instant:
		col.disabled = true
		return
	col.set_deferred("disabled", true)
	var size: Vector3 = (col.shape as BoxShape3D).size
	for k: float in [-0.3, 0.0, 0.3]:
		Fx.burst(body.global_position + (Vector3(k * size.x, 0, 0) if size.x > size.z else Vector3(0, 0, k * size.z)), Color(0.6, 0.55, 0.55), 20, 1.3)
	Audio.play(&"chest_open", body.global_position, -4.0)
	_autosave()


## Il rampino: prima gli anelli a portata (davanti al robot), poi i nemici leggeri.
func fire_hook() -> void:
	Audio.play(&"hook", player.global_position)
	# Con piu' anelli davanti vince quello che porta piu' lontano: vicino al bordo c'e' anche quello della propria sponda.
	var best := {}
	var best_d := 3.0
	for h: Dictionary in _hooks:
		var d: Vector3 = h["pos"] - player.global_position
		d.y = 0.0
		var gain := player.global_position.distance_to(h["land"])
		if d.length() <= float(h["range"]) and gain > best_d and player.facing.dot(d.normalized()) > 0.45 and _hook_clear(h["pos"]):
			best = h
			best_d = gain
	if not best.is_empty():
		player.start_grapple(best["land"])
		return
	var prey: CharacterBody3D = null
	best_d = PULL_RANGE
	for e in enemies:
		var d: Vector3 = e.global_position - player.global_position
		if not e.alive or absf(d.y) > 1.2:
			continue
		d.y = 0.0
		if d.length() < best_d and player.facing.dot(d.normalized()) > 0.6 and _clear_line(e):
			prey = e
			best_d = d.length()
	if prey == null:
		player.show_rope(player.global_position + player.facing * 3.5 + Vector3(0, 0.6, 0), 0.12)
		return
	player.show_rope(prey.global_position + Vector3(0, 0.6, 0), 0.2)
	if not prey.pull_to(player.global_position):   # troppo pesante
		Fx.burst(prey.global_position + Vector3(0, 0.8, 0), Color(0.7, 0.88, 1.0), 10)
		Audio.play(&"enemy_hurt", prey.global_position, -4.0, 0.6)


## Muri, cancelli e pilastri fermano la fune (la stessa regola del validatore Rust). Personaggi e nemici no.
func _hook_clear(anchor: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3(0, HOOK_LINE, 0), anchor + Vector3(0, HOOK_LINE, 0))
	var ex: Array[RID] = [player.get_rid()]
	for e in enemies:
		ex.append(e.get_rid())
	q.exclude = ex
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _clear_line(e: CharacterBody3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3(0, 0.7, 0), e.global_position + Vector3(0, 0.6, 0))
	q.exclude = [player.get_rid(), e.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _build_bridges() -> void:
	for bd: Dictionary in _props["bridges"]:
		var bmin := LevelData.v3(bd["min"])
		var bmax := LevelData.v3(bd["max"])
		var center := (bmin + bmax) * 0.5
		var body := StaticBody3D.new()
		body.position = center
		var col := _box_collision(bmax - bmin, Vector3.ZERO)
		col.disabled = true
		body.add_child(col)
		add_child(body)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.4, 0.95, 1.0, 0.0)
		mat.emission_enabled = true
		mat.emission = Color(0.4, 0.95, 1.0)
		mat.emission_energy_multiplier = 0.35
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var is_float := str(bd.get("style", "")) == "float"
		if is_float:
			mat = LevelArt.painted(Color(0.5, 0.38, 0.26))
		var is_ink := str(bd.get("style", "")) == "ink"
		if is_ink:
			mat = LevelArt.painted(Color(0.17, 0.16, 0.22))
		var mi := _mesh(body, LevelArt.bridge_mesh(bmax - bmin, str(bd.get("span", "z")) == "z"), mat, Vector3.ZERO)
		mi.visible = false
		_bridges[str(bd["id"])] = {"col": col, "mesh": mi, "mat": mat, "center": center, "requires": str(bd["requires"]), "float": is_float, "ink": is_ink}


# ===========================================================================
# GIOCATORE, NEMICI, CAMERA, UI
# ===========================================================================

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = LevelData.v3(_props["player_start"])
	add_child(player)
	player.connect("died", _on_player_died)
	player.connect("fell", _on_player_fell)
	player.connect("stats_changed", _sync_hud)
	for st: Dictionary in _strokes:
		st["node"].player = player
	player.connect("tool_requested", _on_tool_requested)
	for id: String in _npcs:
		_npcs[id]["node"].target = player


func _build_enemies() -> void:
	for e: Dictionary in _props["enemies"]:
		var en := _spawn_enemy(LevelData.v3(e["pos"]), str(e.get("kind", "guardian")), str(e.get("grants", "")), str(e.get("group", "")))
		if e.has("yaw"):
			en.spawn_yaw = float(e["yaw"])
			en._visual.rotation_degrees.y = en.spawn_yaw
		if e.has("toast"):
			en.set_meta("toast", str(e["toast"]))


func _spawn_enemy(pos: Vector3, kind := "guardian", grants := "", group := "") -> CharacterBody3D:
	var e := CharacterBody3D.new()
	e.set_script(EnemyScript)
	e.kind = kind
	e.grants = grants
	e.group = group
	e.position = pos
	e.target = player
	add_child(e)
	if e.kind in ["eraser", "blank"]:
		var box := AABB(e.global_position, Vector3.ZERO)
		for t: Dictionary in _erasable:
			if absf(t["center"].z - e.global_position.z) < 12.0:
				box = box.expand(t["center"])
		e.arena = Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(0.7)
	enemies.append(e)
	e.defeated.connect(_on_enemy_defeated.bind(e))
	if grants != "":
		e.defeated.connect(_on_keeper_defeated.bind(e))
	if group != "":
		e.defeated.connect(_on_group_defeated.bind(group))
	if BOSS_NAMES.has(kind):
		_bosses.append(e)
	if kind == "warden" and boss == null:
		boss = e
	return e


func _build_camera() -> void:
	var pitch := deg_to_rad(CAMERA_PITCH_DEG)
	var yaw := deg_to_rad(CAMERA_YAW_DEG)
	var horiz := CAMERA_DISTANCE * cos(pitch)
	_cam_offset = Vector3(sin(yaw) * horiz, CAMERA_DISTANCE * sin(pitch), cos(yaw) * horiz)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = CAMERA_FOV
	camera.near = 0.3
	camera.far = 120.0
	camera.rotation_degrees = Vector3(-CAMERA_PITCH_DEG, CAMERA_YAW_DEG, 0.0)
	# La camera si muove in _process: niente interpolazione fisica su di lei.
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	_cam_basis = camera.basis
	camera.make_current()
	_build_motes()
	_snap_camera()


## Pulviscolo che fluttua lentamente attorno al robot: da' aria e profondita' (atmosfera "ferma e misteriosa").
## 40 particelle sulla GPU, seguono la camera: costo trascurabile.
func _build_motes() -> void:
	motes = GPUParticles3D.new()
	motes.amount = 56
	motes.lifetime = 8.0
	motes.preprocess = 8.0
	motes.local_coords = false
	motes.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 10, 24))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(10.0, 3.5, 10.0)
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.03
	pm.initial_velocity_max = 0.22
	pm.gravity = Vector3(0.0, 0.015, 0.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	motes.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _mote_texture(false)
	mat.vertex_color_use_as_albedo = true
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.angular_velocity_min = -50.0
	pm.angular_velocity_max = 50.0
	var fade := Gradient.new()   # nascono e svaniscono piano
	fade.offsets = PackedFloat32Array([0.0, 0.18, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.7, 0.9, 1.0, 0.35)
	mat.no_depth_test = false
	quad.material = mat
	motes.draw_pass_1 = quad
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)


## Un granello tondo e sfumato, oppure una fogliolina a punta con la nervatura.
static func _mote_texture(leaf: bool) -> ImageTexture:
	const N := 32
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in range(N):
		for x in range(N):
			var p := Vector2(x + 0.5, y + 0.5) / N * 2.0 - Vector2.ONE
			var a := 0.0
			var tone := 1.0
			if leaf:
				var half := 0.42 * maxf(0.0, 1.0 - p.x * p.x) * (1.0 - 0.3 * p.x)
				a = clampf((half - absf(p.y)) * 9.0, 0.0, 1.0)
				tone = 0.7 if absf(p.y) < 0.06 else (1.0 if p.y < 0.0 else 0.88)
			else:
				a = pow(clampf(1.0 - p.length(), 0.0, 1.0), 1.4)
			img.set_pixel(x, y, Color(tone, tone, tone, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Dove nell'aria ci sono foglie, non polvere: [colore, grandezza].
const LEAVES := {"": [Color(0.62, 0.78, 0.35, 0.9), 2.0], "serra": [Color(0.7, 0.9, 0.4, 0.95), 2.1], "plaza": [Color(0.85, 0.72, 0.35, 0.9), 2.0], "isles": [Color(1.0, 0.82, 0.88, 0.95), 1.7],
	"wood": [Color(0.72, 0.88, 0.38, 0.95), 2.4], "wind": [Color(0.95, 0.9, 0.6, 0.9), 2.0], "city": [Color(0.85, 0.72, 0.35, 0.9), 1.8]}

## Che cosa fluttua nell'aria, zona per zona: [colore, dimensione, spinta verticale, vento laterale, velocita'].
const AIR := {
	"": [Color(0.7, 0.9, 1.0, 0.35), 1.0, 0.015, 0.0, 0.2],
	"hall": [Color(0.95, 0.88, 0.7, 0.4), 1.1, -0.02, 0.01, 0.12],         # polvere di carta
	"forge": [Color(1.0, 0.5, 0.18, 0.95), 0.75, 0.5, 0.05, 0.5],          # faville
	"cistern": [Color(0.55, 0.9, 1.0, 0.3), 0.9, -0.1, 0.0, 0.1],
	"serra": [Color(0.85, 1.0, 0.45, 0.7), 0.9, 0.03, 0.08, 0.35],         # polline e lucciole
	"obs": [Color(0.8, 0.85, 1.0, 0.75), 0.7, 0.0, 0.0, 0.06],             # stelle basse
	"mine": [Color(1.0, 0.55, 0.9, 0.7), 0.8, 0.02, 0.0, 0.12],
	"vault": [Color(1.0, 0.85, 0.45, 0.55), 0.9, 0.02, 0.0, 0.12],
	"locks": [Color(0.7, 0.95, 1.0, 0.35), 1.5, 0.05, 0.12, 0.25],         # spruzzi
	"lights": [Color(1.0, 0.85, 0.45, 0.75), 0.8, 0.04, 0.0, 0.22],        # falene
	"bells": [Color(0.85, 0.75, 1.0, 0.4), 1.0, -0.03, 0.05, 0.14],
	"works": [Color(0.95, 0.9, 0.82, 0.45), 1.3, -0.06, 0.03, 0.2],        # polvere di gesso
	"tower": [Color(0.75, 0.75, 1.0, 0.6), 0.8, 0.06, 0.0, 0.1],
	"margin": [Color(0.16, 0.15, 0.22, 0.6), 1.2, 0.05, 0.25, 0.3],        # briciole d'inchiostro nel vento
	"isles": [Color(1.0, 0.93, 0.75, 0.4), 0.9, 0.02, 0.15, 0.25],
	"wood": [Color(0.75, 1.0, 0.45, 0.7), 1.0, -0.05, 0.06, 0.3],          # polline e foglie minute
	"wind": [Color(0.95, 0.98, 1.0, 0.5), 0.8, 0.0, 0.9, 0.7],
	"salt": [Color(1.0, 0.92, 0.94, 0.6), 0.8, 0.03, 0.1, 0.2],
	"wreck": [Color(0.6, 0.9, 0.95, 0.35), 1.4, 0.06, 0.04, 0.15],
	"beyond": [Color(1.0, 1.0, 1.0, 0.8), 1.5, -0.08, 0.05, 0.2],          # pezzetti di carta che cadono come neve
}
var _air := "-"
var _mote_tex: Array = []

func _update_motes(id: String) -> void:
	if motes == null or id == _air:
		return
	_air = id
	var a: Array = AIR.get(id, AIR[""])
	var pm := motes.process_material as ParticleProcessMaterial
	if _mote_tex.is_empty():
		_mote_tex = [_mote_texture(false), _mote_texture(true)]
	var leafy := LEAVES.has(id)
	var mat := motes.draw_pass_1.surface_get_material(0) as StandardMaterial3D
	mat.albedo_texture = _mote_tex[1 if leafy else 0]
	mat.albedo_color = LEAVES[id][0] if leafy else a[0]
	var size: float = LEAVES[id][1] if leafy else a[1]
	pm.scale_min = 0.6 * size
	pm.scale_max = 1.3 * size
	pm.gravity = Vector3(maxf(a[3], 0.1), -0.09, 0.05) if leafy else Vector3(a[3], a[2], a[3] * 0.4)
	pm.initial_velocity_max = a[4]


## Zona (stanza) in cui si trova un punto: "" = il cortile e i corridoi. Le zone sono rettangoli nei dati del livello.
func zone_at(pos: Vector3) -> String:
	for z: Dictionary in _level.get("zones", []):
		var lo: Array = z["min"]
		var hi: Array = z["max"]
		if pos.x >= float(lo[0]) and pos.x <= float(hi[0]) and pos.z >= float(lo[1]) and pos.z <= float(hi[1]):
			return str(z["id"])
	return ""


## Nome da mostrare entrando in una stanza ("" = il cortile e i corridoi: nessun titolo).
static func zone_title(id: String) -> String:
	match id:
		"hall": return "L'Archivio"
		"forge": return "La Fucina"
		"cistern": return "La Cisterna"
		"vault": return "La Camera dei Segni"
		"serra": return "La Serra"
		"obs": return "L'Osservatorio"
		"mine": return "Le Gallerie"
		"margin": return "Il Margine"
		"isles": return "Il Porto"
		"wood": return "Il Bosco"
		"wind": return "Il Crinale del Vento"
		"salt": return "Le Saline"
		"wreck": return "I Relitti"
		"beyond": return "L'Ultimo Scoglio"
		"city": return "La Città Copiata"
		"plaza": return "La Piazza"
		"locks": return "Le Chiuse"
		"lights": return "I Lanternai"
		"bells": return "Le Campane"
		"works": return "I Calchi"
		"tower": return "La Torre"
	return ""


## Annuncia la stanza in cui si entra: serve un attimo di permanenza (niente titoli se si sfiora un bordo)
## e la stessa stanza non si ripete finche' non si e' stati fuori per qualche secondo.
func _update_zone_title(delta: float) -> void:
	var id := zone_at(player.global_position)
	if zone_title(id) == "":
		_zone_outside_t += delta
		_zone_pending = ""
		if _zone_outside_t > 4.0:
			_zone_shown = ""
		return
	_zone_outside_t = 0.0
	if id == _zone_shown:
		_zone_pending = ""
		return
	if id != _zone_pending:
		_zone_pending = id
		_zone_pending_t = 0.0
	_zone_pending_t += delta
	if _zone_pending_t >= 0.7:
		_zone_shown = id
		_zone_pending = ""
		hud.show_zone(zone_title(id))
		if id == "city":
			queue_scene("arrive", 2.5)
		elif id == "margin":
			queue_scene("margin", 1.5)
		elif id == "tower":
			queue_scene("tower", 0.6)
		elif id == "beyond":
			queue_scene("beyond", 1.5)


## Le tinte di zona sono decise ma non monocrome: si avvicinano a un cielo freddo (ombre) e a un sole caldo (luci).
func _soften(c: Color, toward: Color, amount: float) -> Color:
	if player.global_position.z > 74.0:
		return c   # il Margine e le isole hanno gia' la loro luce
	var l := c.get_luminance()
	return c.lerp(Color(toward.r * l, toward.g * l, toward.b * l), amount)


## Luce e nebbia cambiano dolcemente da una zona all'altra (ogni stanza ha un suo colore: ricordare dove si e').
func _update_tint(delta: float, instant := false) -> void:
	if _env == null:
		return
	var target := _tint_default
	var id := zone_at(player.global_position)
	Audio.set_space(id)
	if instant:
		Audio.update_space(0.0, true)
	if id != "":
		for z: Dictionary in _level.get("zones", []):
			if str(z["id"]) == id:
				target = {"ambient": LevelData.color(z["ambient"]), "sun": LevelData.color(z["sun"]), "fog": LevelData.color(z["fog"])}
	var k := 1.0 if instant else 1.0 - exp(-1.6 * delta)
	for key: String in ["ambient", "sun", "fog"]:
		_tint_now[key] = (_tint_now[key] as Color).lerp(target[key], k)
	_env.ambient_light_color = _soften(_tint_now["ambient"], Color(0.9, 1.0, 1.2), 0.55)
	_env.fog_light_color = _tint_now["fog"]
	_sun.light_color = _soften(_tint_now["sun"], Color(1.14, 1.0, 0.8), 0.45)
	var open_air := 1.0 if player.global_position.z > ISLES_Z else 0.0   # sulle isole c'e' un sole vero, e il cielo rischiara le ombre
	_sun.light_energy = lerpf(_sun.light_energy, 1.18 + 0.12 * open_air, k)
	_env.ambient_light_energy = lerpf(_env.ambient_light_energy, 0.7 if player.global_position.z > 74.0 else 0.9, k)
	_sun.shadow_opacity = lerpf(_sun.shadow_opacity, 1.0 - 0.12 * open_air, k)
	player.daylight = open_air
	if _abyss != null:
		var at_sea := player.global_position.z > ISLES_Z
		_abyss.global_position = Vector3(player.global_position.x, SEA_Y if at_sea else -13.0, player.global_position.z)
		_abyss.material_override = _sea_mat if at_sea else _abyss_mat
		if depth != null:
			var haze: Color = _tint_now["fog"]
			var white := smoothstep(0.2, 0.38, haze.get_luminance())
			depth.follow(player.global_position, at_sea, (haze * 1.7 + (_tint_now["ambient"] as Color) * 0.09).lerp(Color(0.5, 0.56, 0.66), white), (haze * 1.5 + (_tint_now["ambient"] as Color) * 0.42).lerp(Color(0.74, 0.77, 0.82), white), _tint_now["sun"])
		if at_sea:
			var pale := smoothstep(182.0, 204.0, player.global_position.z) * (1.0 - smoothstep(8.0, 14.0, absf(player.global_position.x))) * (0.35 if keys.has("blank") else 1.0)
			_sea_mat.set_shader_parameter("deep", Color(0.04, 0.17, 0.26).lerp(_tint_now["fog"], 0.35))
			_sea_mat.set_shader_parameter("light", _tint_now["sun"])
			_sea_mat.set_shader_parameter("blank", pale)
			_env.background_color = _tint_now["fog"]
			_update_motes(id)
			return
		var am := _abyss_mat
		var f: Color = _tint_now["fog"]
		var on_paper := smoothstep(0.2, 0.38, f.get_luminance())   # sul Margine l'abisso e' un foglio, altrove e' notte
		am.set_shader_parameter("deep", (f * 0.55).lerp(Color(0.3, 0.36, 0.48), on_paper))
		am.set_shader_parameter("mist", (f * 1.7 + (_tint_now["ambient"] as Color) * 0.09).lerp(Color(0.5, 0.56, 0.66), on_paper))
		am.set_shader_parameter("glint", _tint_now["ambient"])
		am.set_shader_parameter("on_paper", on_paper)
		_env.background_color = (f * 0.55).lerp(Color(0.36, 0.42, 0.53), on_paper)
	_update_motes(id)


func _snap_camera() -> void:
	_cam_focus = player.global_position + Vector3(0, 0.8, 0)
	camera.global_position = _cam_focus + _cam_offset
	if motes != null:
		motes.global_position = _cam_focus + Vector3(0, 1.0, 0)
	_cull_t = 0.0
	_update_tint(0.0, true)   # un teletrasporto (santuario, respawn) non deve far "scivolare" i colori


func _build_ui() -> void:
	if not OS.get_cmdline_user_args().has("--carto-nopost"):
		var vignette := CanvasLayer.new()
		vignette.set_script(preload("res://scripts/vignette.gd"))
		vignette.name = "Vignette"
		add_child(vignette)
	hud = CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)
	if TouchControls.wanted():
		var touch_layer := CanvasLayer.new()
		touch_layer.layer = 6
		add_child(touch_layer)
		touch_controls = Control.new()
		touch_controls.set_script(TouchControls)
		touch_layer.add_child(touch_controls)
	if touch_controls != null:
		tips.device = "touch"
	hud.set_help_visible(touch_controls == null)   # la riga dei tasti non serve sul touch
	notebook = CanvasLayer.new()
	notebook.set_script(NotebookScript)
	add_child(notebook)
	map_view = CanvasLayer.new()
	map_view.set_script(MapViewScript)
	add_child(map_view)
	map_view.setup(FileAccess.get_file_as_string(LEVEL_PATH), _level, func() -> PackedStringArray: return PackedStringArray(keys))
	map_view.player = player
	map_view.markers = _map_markers
	map_view.gates = _map_gates
	var named := {}
	for z: Dictionary in _level.get("zones", []):
		var id := str(z["id"])
		if zone_title(id) == "" or named.has(id):   # una zona fatta di piu' rettangoli ha un solo nome
			continue
		named[id] = true
		map_view.places.append({"name": zone_title(id), "pos": Vector3((float(z["min"][0]) + float(z["max"][0])) * 0.5, 0, (float(z["min"][1]) + float(z["max"][1])) * 0.5)})
	dialogue = CanvasLayer.new()
	dialogue.set_script(DialogueScript)
	dialogue.chosen.connect(func(i: int) -> void:
		if _choice_handler.is_valid():
			_choice_handler.call(i))
	add_child(dialogue)
	guide = GuideScript.new()
	guide.game = self
	add_child(guide)
	pause_menu = CanvasLayer.new()
	pause_menu.set_script(PauseMenuScript)
	pause_menu.can_open = func() -> bool:
		return not dialogue.visible and not notebook.visible and not map_view.visible and not folds.busy() and not ending_reached and not _dying and not bool(player.call("is_dead"))
	pause_menu.objective_text = func() -> String:
		if rush != null:
			return ""
		return ObjectivesScript.next_step(keys, Vector2i(chests_opened.size(), chest_its.size()), Vector2i(notes_found.size(), _notes.size()), ending_reached)
	pause_menu.stats_text = stats_text
	pause_menu.menu_requested.connect(go_to_menu)
	add_child(pause_menu)
	_sync_hud()
	if not Paths.is_test():
		hud.fade_in_from_black(0.35, 1.0)


## Segnaposto della mappa: santuari e forzieri (aperti o no).
func _map_markers() -> Array:
	var out: Array = []
	for id: String in _shrines:
		out.append({"pos": _shrines[id]["pos"], "kind": "shrine"})
	for id: String in _npcs:
		out.append({"pos": (_npcs[id]["node"] as Node3D).global_position, "kind": "npc_quest" if bool(_pick_dialog(id).get("quest", false)) else "npc"})
	for id: String in chest_its:
		out.append({"pos": (chest_its[id] as Node3D).global_position, "kind": "chest_open" if chests_opened.has(id) else "chest"})
	for id: String in _news:
		out.append({"pos": _news[id], "kind": "news"})
	return out


## Cancelli ancora chiusi, del colore della chiave che li apre (i muri crepati sembrano muri: vanno trovati).
func _map_gates() -> Array:
	var out: Array = []
	var colors := _key_colors()
	for gd: Dictionary in _props["gates"]:
		var g: Dictionary = _gates[str(gd["id"])]
		if g["crack"] or keys.has(g["opened_by"]):
			continue
		out.append({"rect": Rect2(float(gd["min"][0]), float(gd["min"][2]), float(gd["max"][0]) - float(gd["min"][0]), float(gd["max"][2]) - float(gd["min"][2])),
			"color": colors.get(g["opened_by"], Color(1.0, 0.3, 0.25))})
	return out


func _sync_hud() -> void:
	hud.set_hp(player.hp, player.max_hp)
	hud.set_stamina(player.stamina, player.max_stamina)
	hud.set_flasks(player.flasks, player.max_flasks)
	hud.set_tool(player.current_tool(), decoys if player.current_tool() == "decoy" else player.bombs)


# ===========================================================================
# CICLO DI GIOCO
# ===========================================================================

func _process(delta: float) -> void:
	_update_tint(delta)
	if not ending_reached:
		play_time += delta
		_tick_decoys(delta)
	if not ending_reached and not _dying and rush == null:   # nella sfida il titolo e' il nome del guardiano
		_update_zone_title(delta)
	_update_scenes(delta)
	_tips_t -= delta
	if _tips_t <= 0.0 and not ending_reached and not _dying and rush == null:
		_tips_t = 0.5
		_update_news(0.5)
		tips.update(hud, player, enemies, play_time)
	_map_t -= delta
	if _map_t <= 0.0 and map_view != null:
		_map_t = 0.2
		if map_view.mark(player.global_position) and drawn != null:
			drawn.note()
	var target_pos := player.get_global_transform_interpolated().origin + Vector3(0, 0.8, 0)
	_cam_focus = _cam_focus.lerp(target_pos, 1.0 - exp(-CAMERA_FOLLOW * delta))
	camera.global_position = _cam_focus + _cam_offset + Fx.shake_offset()
	if folds.active() or camera.basis != _cam_basis:
		folds.aim(camera)
	if motes != null:
		motes.global_position = _cam_focus + Vector3(0, 1.0, 0)
	Audio.set_listener(player.global_position + Vector3(0, 1.0, 0), deg_to_rad(CAMERA_YAW_DEG))
	_cull_t -= delta
	if _cull_t <= 0.0:
		_cull_t = 0.25
		_cull_far()
	for h: Dictionary in _hooks:
		var lit := keys.has("hook") and player.global_position.distance_to(h["pos"]) < float(h["range"])
		(h["mat"] as StandardMaterial3D).emission_energy_multiplier = 2.4 + sin(play_time * 6.0) * 0.6 if lit else 0.4
	DecorScript.set_walker(decor_nodes, player.global_position)
	if _isle_art != null:
		DecorScript.set_walker(_isle_art.nodes, player.global_position)
	for m: ShaderMaterial in _stone_mats + _earth_mats.values():
		m.set_shader_parameter("hero", target_pos - Vector3(0, 0.8, 0))
	_update_interaction()
	_update_boss_bar()


## La barra della vita del Custode compare quando ti nota e sparisce se cade o torna a riposo.
func _update_boss_bar() -> void:
	if folds.shears != null:
		hud.set_boss("Le Forbici", folds.shears.ratio())
		Audio.set_music("", "warden")
		return
	for b in _bosses:
		if b.alive and b.state != b.State.IDLE and not _dying:
			if not _fights.has(b.kind):
				_fights[b.kind] = player.hits_taken
			hud.set_boss(BOSS_NAMES[b.kind], float(b.hp) / float(b.max_hp))
			Audio.set_music("", str(BOSS_THEME.get(b.kind, b.kind)))
			return
	hud.hide_boss()
	var zone := zone_at(player.global_position)
	Audio.set_music(zone)
	for b in _bosses:   # nella stanza di un boss il suo tema si prepara in anticipo
		if b.alive and zone == zone_at(b.spawn_position):
			Audio.prepare_theme(str(BOSS_THEME.get(b.kind, b.kind)))


func _unhandled_input(event: InputEvent) -> void:
	tips.note_event(event)
	if _end_ready and event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		_return_to_menu()
		return
	if event.is_action_pressed("interact") and _nearest != null and not _dying:
		_nearest.call("interact")


## Il nome del comando "interagisci" sul dispositivo usato per ultimo (col tasto scelto dal giocatore).
func _interact_label() -> String:
	match tips.device:
		"touch": return Lang.t("Usa")
		"pad": return "A"
	var k := Bindings.current_label("interact")
	return k if k != "" else "E"


func _update_interaction() -> void:
	var previous := _nearest
	_nearest = null
	if folds.busy():
		hud.set_prompt(folds.prompt())
		return
	if not _dying and not bool(player.call("is_dead")):
		var best := INF
		for n: Node in get_tree().get_nodes_in_group("interactables"):
			if not bool(n.get("enabled")):
				continue
			var d: Vector3 = (n as Node3D).global_position - player.global_position
			if absf(d.y) > 2.5:
				continue
			d.y = 0.0
			var dist := d.length()
			if dist <= float(n.get("radius")) and dist < best:
				best = dist
				_nearest = n as Node3D
	hud.set_prompt("[%s] %s" % [_interact_label(), Lang.prompt(str(_nearest.get("prompt")))] if _nearest != null else "")
	if _nearest != null and _nearest != previous:
		Audio.play(&"blip", null, -14.0)


func _on_player_died() -> void:
	if _dying:
		return
	_dying = true
	deaths += 1
	if rush != null:
		rush.falls += 1
	await get_tree().create_timer(0.6).timeout
	await hud.fade(1.0, 0.6)
	respawn_at_checkpoint()
	await hud.fade(0.0, 0.7)
	_dying = false


func respawn_at_checkpoint() -> void:
	reset_enemies()
	if folds.active():
		folds.restart()
		return
	player.revive(checkpoint_pos)
	_snap_camera()


func _on_player_fell() -> void:
	if folds.active():
		folds.recover()
		return
	restore_floor()   # nell'arena della Gomma l'ultimo punto sicuro potrebbe essere stato cancellato
	for st: Dictionary in _strokes:
		if st.has("grid") and st["node"].owns(player.global_position):
			player.fall_recover_at(st["node"].entry())
			_snap_camera()
			if not bool(player.call("is_dead")):
				hud.toast("La crosta ha ceduto…", 2.0)
			return
	player.fall_recover(checkpoint_pos)
	_snap_camera()
	if not bool(player.call("is_dead")):
		hud.toast("Sei caduto in mare…" if player.global_position.z > ISLES_Z else "Sei caduto nel vuoto…", 2.0)


func reset_enemies() -> void:
	_fights.clear()
	perks.rest()
	if rush != null:
		rush.place()
		return
	for e in enemies:
		# Chi custodisce una chiave gia' ottenuta resta sconfitto: il santuario non lo riporta in vita.
		if (e.grants != "" and keys.has(e.grants)) or (e.group != "" and keys.has(e.group)):
			continue
		e.call("reset")


func _on_enemy_defeated(e: CharacterBody3D) -> void:
	kills += 1
	perks.on_defeated(e)
	if e.has_meta("fooled"):
		e.remove_meta("fooled")
		fooled += 1
	if e.kind == "mimic":
		mimics += 1
		player.flasks = mini(player.max_flasks, player.flasks + 1)
		player.bombs = player.max_bombs
		_sync_hud()
		hud.toast("Dentro, dopotutto, qualcosa c'era: una fiaschetta e polvere per le bombe.", 4.0)
	if not BOSS_NAMES.has(e.kind):
		return
	Profile.beat(e.kind)
	if int(_fights.get(e.kind, -1)) == player.hits_taken:
		clean_win = true
		if rush != null and Profile.unlock("clean"):
			hud.show_trophies(["clean"])
	_fights.erase(e.kind)
	if rush != null:
		rush.won()


# --- Obiettivi e sfida ---

func trophy_state() -> Dictionary:
	var cracked := _gates.values().filter(func(g: Dictionary) -> bool: return g["crack"]).size()
	return {"keys": keys, "flags": flags, "notes": Vector2i(notes_found.size(), _notes.size()), "chests": Vector2i(chests_opened.size(), chest_its.size()),
		"quests": Vector2i(quests_done(), _quests.size()), "walls": Vector2i(walls_broken.size(), cracked), "map": map_view.percent() if map_view != null else 0,
		"parries": player.parries, "kills": kills, "fooled": fooled, "mimics": mimics, "clean": clean_win, "deaths": deaths, "time": play_time, "plus": plus}


## Confronta la partita con gli obiettivi e annuncia quelli nuovi. Si chiama a ogni salvataggio.
func review_trophies() -> void:
	var fresh: Array = []
	for b in _bosses:   # partite cominciate prima del profilo: i guardiani gia' caduti contano
		if keys.has(b.grants if b.grants != "" else b.group):
			Profile.beat(b.kind)
	for id: String in Profile.earned(trophy_state()):
		if Profile.unlock(id):
			fresh.append(id)
	if not fresh.is_empty():
		hud.show_trophies(fresh)


## Le statistiche della partita in corso (menu di pausa, Obiettivi).
func stats_text() -> String:
	var s := ending_summary() + "\n" + Lang.t("Nemici sconfitti %d   ·   Colpi parati %d") % [kills, player.parries]
	return s + ("\n" + Lang.t("Partita+ %d") % plus if plus > 0 else "")


func _start_rush(foes: Array) -> void:
	await get_tree().physics_frame   # le collisioni devono esistere prima di cercare dove mettersi
	await get_tree().physics_frame
	rush.setup(self, foes)


## La demo finisce qui: la partita resta salvata e il gioco completo la riprende da questo punto, con la porta aperta.
func end_demo() -> void:
	if ending_reached:
		return
	_autosave()
	ending_reached = true
	player.set_physics_process(false)
	await hud.fade(1.0, 1.4)
	hud.show_ending("FINE DELLA DEMO\n\nDietro questa porta c'è una città intera, copiata casa per casa.\nE dietro la città, il posto da cui è stata copiata.\n\nLa partita è salva: il gioco completo la riprende da qui.\n\nGrazie per aver giocato.\n\n[ premi un tasto ]")
	_end_ready = true


func finish_rush(text: String) -> void:
	ending_reached = true
	hud.show_ending(text)
	_end_ready = true


## Un nemico "custode" e' caduto: la sua chiave si sblocca (e con lei le porte che la richiedono).
func _on_keeper_defeated(e: CharacterBody3D) -> void:
	grant_key(e.grants)
	if e.kind == "double":
		queue_scene("double_end", 1.5)
	elif e.kind == "blank":
		queue_scene("blank_end", 2.0)
	if e.has_meta("toast"):
		hud.toast(str(e.get_meta("toast")), 6.0)
	_autosave()


# ===========================================================================
# EVENTI DI GIOCO (chiamati dagli interattivi)
# ===========================================================================

func use_shrine(id: String) -> void:
	var sh: Dictionary = _shrines[id]
	checkpoint_id = id
	checkpoint_pos = sh["spawn"]
	reset_enemies()
	player.heal_full()
	if "sh_" + id not in flags:
		flags.append("sh_" + id)
	if _fold_targets().is_empty():
		hud.toast("Santuario: salute ripristinata.\nI nemici sono tornati. Se cadi, ripartirai da qui.", 4.5)
	else:
		hud.toast(Lang.t("Santuario: salute ripristinata.\n[%s] piega la mappa verso un altro santuario.") % folds._key(), 5.0)
	_autosave()
	var pos: Vector3 = sh["pos"]
	Audio.play(&"shrine_rest", pos)
	Fx.burst(pos + Vector3(0, 1.9, 0), Color(0.4, 1.0, 0.9), 22, 0.8)
	Audio.play(&"heal", player.global_position, -4.0)
	var light: OmniLight3D = sh["light"]
	var tw := create_tween()
	tw.tween_property(light, "light_energy", 5.0, 0.2)
	tw.tween_property(light, "light_energy", 1.6, 0.8)


## Imparata la piega, da un santuario si puo' far toccare un altro in cui si e' gia' riposato: {id, pos}, da nord a sud.
func _fold_targets() -> Array:
	var out: Array = []
	if folds == null or folds.active() or rush != null or not keys.has("fold1"):
		return out
	var here := ""
	for id: String in _shrines:
		if player.global_position.distance_to(_shrines[id]["pos"]) < 3.4:
			here = id
	if here == "":
		return out
	for id: String in _shrines:
		if id != here and "sh_" + id in flags:
			out.append({"id": id, "pos": _shrines[id]["pos"]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["pos"].z < b["pos"].z)
	return out


func fold_travel(id: String) -> void:
	if _travelling or _dying or not _shrines.has(id):
		return
	_travelling = true
	Audio.play(&"page_close", null, 2.0, 0.6)
	await hud.fade(1.0, 0.25)
	player.teleport_to(_shrines[id]["spawn"])
	checkpoint_id = id
	checkpoint_pos = _shrines[id]["spawn"]
	_snap_camera()
	_cull_far()
	_autosave()
	Fx.burst(_shrines[id]["pos"] + Vector3(0, 1.9, 0), Color(1.0, 0.85, 0.5), 24, 1.0)
	await hud.fade(0.0, 0.6)
	_travelling = false


func boss_of(kind: String) -> CharacterBody3D:
	for b in _bosses:
		if b.kind == kind:
			return b
	return null


func open_chest(id: String) -> void:
	var c: Dictionary = _chest_data[id]
	if c.get("requires") != null and not keys.has(str(c["requires"])):
		hud.toast(str(c.get("sealed", "Il forziere è sigillato.\nChi lo sorveglia è ancora in piedi.")), 3.0)
		Audio.play(&"page_close", player.global_position)
		return
	var it: Node3D = chest_its[id]
	_open_chest_visual(it)
	chests_opened.append(id)
	var bonus: Dictionary = c.get("bonus", {})
	_apply_bonus(bonus)
	if c.get("grants") != null:
		grant_key(str(c["grants"]))
	var words := Lang.t(str(c.get("toast", "")))
	var stamp: String = perks.found("chest:" + id)
	if stamp != "":
		words += "\n" + stamp
	if bonus.has("decoy"):   # i forzieri delle lastre si aprono in qualunque ordine: cosa migliora dipende da quanti sono
		words += "\n" + Lang.t(DECOY_BETTER[clampi(decoy_level() - 1, 0, 2)])
		decoys = decoy_max()
		_sync_hud()
	hud.toast(words, 5.0 if stamp == "" else 8.0)
	Audio.play(&"chest_open", it.global_position)
	Audio.play(StringName(str(c.get("sfx", "item_get"))), player.global_position, -3.0)
	_autosave()
	if bool(c.get("ending", false)):
		if scenes_auto:
			queue_scene("last_choice", 2.0)   # la scelta finale porta poi alla schermata conclusiva
		else:
			_trigger_ending()
	elif id == "core":
		queue_scene("core", 2.5)
	elif id == "city_atlas":
		queue_scene("page_opens", 3.0)
	elif c.get("grants") != null and str(c["grants"]).begins_with("n_"):
		var names := 0
		for k in keys:
			names += 1 if k.begins_with("n_") else 0
		queue_scene("name_%d" % names, 3.0)
	elif id == "city_quill":
		queue_scene("quill", 3.0)
	elif c.get("grants") != null and str(c["grants"]).begins_with("s_"):
		var seals := 0
		for k in keys:
			seals += 1 if k.begins_with("s_") else 0
		queue_scene("seal_%d" % seals, 2.5)


func pull_lever(id: String) -> void:
	var lv: Dictionary = _levers[id]
	var it: Node3D = lv["it"]
	if keys.has(lv["grants"]):
		return
	it.set("enabled", false)
	var pivot := it.get_parent().get_node("LeverPivot") as Node3D
	create_tween().tween_property(pivot, "rotation_degrees:x", -30.0, 0.3)
	Audio.play(&"lever", it.global_position)
	grant_key(lv["grants"])
	if str(lv["toast"]) != "":
		hud.toast(str(lv["toast"]), 4.5)
	_autosave()


## Fine della prima parte: dissolvenza, schermata finale, poi si torna al menu con un tasto.
func _trigger_ending() -> void:
	if ending_reached:
		return
	ending_reached = true
	await get_tree().create_timer(4.0).timeout
	await hud.fade(1.0, 1.6)
	hud.show_ending(ending_text(ending_kind() == "full", ending_summary(), ending_choice, quests_done() == _quests.size() and not _quests.is_empty()), map_view, Rect2(-5.0, 219.0, 10.0, 10.0), ending_choice)
	_end_ready = true


## "full" se ogni pagina e ogni forziere sono stati trovati (finale completo), altrimenti "base".
func ending_kind() -> String:
	var all_notes := _notes.size() > 0 and notes_found.size() >= _notes.size()
	var all_chests := chest_its.size() > 0 and chests_opened.size() >= chest_its.size()
	return "full" if (all_notes and all_chests) else "base"


## Testo della schermata finale: dipende dalla scelta fatta davanti all'Atlante e da quanto si e' trovato.
static func ending_text(full: bool, summary: String, choice := "", helped_all := false) -> String:
	var head := Lang.t("LA MAPPA È COMPLETA" if full else "FINE")
	var body := ""
	match choice:
		"finish":
			body = "Hai disegnato l'ultimo foglio, e il mondo si è fermato in posa: bellissimo, esatto, in silenzio.\nNessuno potrà più dimenticarlo. Nina ha una conchiglia all'orecchio, e il rumore non finisce mai."
		"leave":
			body = "Hai lasciato il foglio bianco e ti sei girato verso il mare. Il Bianco, senza più niente da riempire, è diventato mattina.\nDomani qualcuno dovrà venire a vedere com'è, coi suoi piedi. Al Porto si sono già messi in fila."
		"share":
			body = "Hai portato la penna in piazza, e poi al Porto, e l'hai lasciata sul tavolo. Per un po' nessuno l'ha toccata.\nPoi Mica ha disegnato un forno storto, Nina una conchiglia, Calco Tre un punto di domanda.\nLa mappa non è mai stata così sbagliata. Non è mai stata così grande."
		_:
			body = "Il Cartografo può finalmente smettere di cercare."
	body = Lang.t(body)
	if helped_all:
		body += Lang.t("\n\nSulla panchina, adesso, gli Oreste sono due e hanno un orologio solo. Mica ha sbagliato di nuovo il pane.\nIl postino ha una lettera senza indirizzo, e sa benissimo a chi portarla.")
	if full:
		body += Lang.t("\n\nOgni pagina è al suo posto, ogni stanza è stata disegnata.")
	else:
		body += Lang.t("\n\nLa mappa ha ancora dei vuoti: qualche pagina e qualche stanza non sono state trovate.")
	return head + "\n\n" + summary + "\n\n" + body + "\n\n" + Lang.t("Grazie per aver giocato.") + "\n\n" + Lang.t("[ premi un tasto ]")


## Riepilogo mostrato nel finale: pagine, forzieri, mappa, tempo e cadute.
func ending_summary() -> String:
	map_view.compute_heights()
	return Lang.t("Pagine %d/%d   ·   Forzieri %d/%d   ·   Mappa %d%%") % [notes_found.size(), _notes.size(), chests_opened.size(), chest_its.size(), map_view.percent()] \
		+ "\n" + Lang.t("Incarichi %d/%d   ·   ") % [quests_done(), _quests.size()] + Lang.t("Tempo %s   ·   Cadute %d") % [format_time(play_time), deaths]


static func format_time(secs: float) -> String:
	var t := maxi(0, int(secs))
	var h := t / 3600
	var m := (t % 3600) / 60
	var s := t % 60
	return "%d:%02d:%02d" % [h, m, s] if h > 0 else "%d:%02d" % [m, s]


func _return_to_menu() -> void:
	_end_ready = false
	_change_to_menu()


## Dal menu di pausa: salva e torna al menu iniziale.
func go_to_menu() -> void:
	_autosave()
	get_tree().paused = false
	_change_to_menu()


func _change_to_menu() -> void:
	if Paths.is_test() or not ResourceLoader.exists(MENU_PATH):
		return
	get_tree().change_scene_to_file(MENU_PATH)


# ===========================================================================
# SALVATAGGIO
# ===========================================================================

## Dona una chiave e ne applica gli effetti sul mondo: ponti che compaiono, cancelli che si aprono,
## leve che risultano tirate. Con `instant` niente animazioni ne' suoni (ripristino del salvataggio).
## Cio' che `key` apre lontano dagli occhi del robot resta segnato sulla mappa finche' non ci si passa.
func _note_news(key: String) -> void:
	for id: String in _bridges:
		if _bridges[id]["requires"] == key:
			_add_news("ponte:" + id)
	for id: String in _gates:
		if _gates[id]["opened_by"] == key and not _gates[id]["crack"]:
			_add_news("porta:" + id)


func _news_pos(id: String) -> Vector3:
	var name_ := id.get_slice(":", 1)
	if id.begins_with("ponte:") and _bridges.has(name_):
		return _bridges[name_]["center"]
	if id.begins_with("porta:") and _gates.has(name_):
		return (_gates[name_]["body"] as Node3D).global_position
	return Vector3.INF


func _add_news(id: String) -> void:
	var at := _news_pos(id)
	if at != Vector3.INF and Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length() > 9.0:
		_news[id] = at


## Ogni mezzo secondo: le novita' raggiunte si spengono; dopo dieci minuti senza niente di nuovo, un promemoria.
func _update_news(step: float) -> void:
	for id: String in _news.keys():
		if Vector2(_news[id].x - player.global_position.x, _news[id].z - player.global_position.z).length() < 5.0:
			_news.erase(id)
	_idle += step
	if _idle > LOST_AFTER and not ending_reached and not hud.toast_active() and not enemies.any(func(e: Node3D) -> bool: return e.alive and e.state != e.State.IDLE):
		_idle = 0.0
		hud.toast(Lang.t("Un momento per orientarsi.") + "\n" + ObjectivesScript.next_step(keys, Vector2i(chests_opened.size(), chest_its.size()), Vector2i(notes_found.size(), _notes.size()), ending_reached), 8.0)


func grant_key(key: String, instant := false) -> void:
	if keys.has(key):
		return
	keys.append(key)
	_idle = 0.0
	if not instant:
		_note_news(key)
	if key == "lantern":
		player.set_lantern(true)
	if key in TOOL_KEYS:
		player.add_tool(key)
	for id: String in _bridges:
		var b: Dictionary = _bridges[id]
		if b["requires"] == key:
			_reveal_bridge(b, instant)
	for id: String in _gates:
		var g: Dictionary = _gates[id]
		if g["opened_by"] == key and not g["crack"] and not (id == "city" and Paths.is_demo()):
			_open_gate(g, instant)
	if _props.has("glyphs") and key == str(_props["glyphs"]["grants"]):
		glyph_progress = _glyph_plates.size()
		for i in range(_glyph_plates.size()):
			_light_plate(i, true)
	for b: Dictionary in _beams:
		if b["grants"] == key:
			if not b["node"].is_solved:
				b["node"].set_solved()
			for it: Node3D in b["its"]:
				it.set("enabled", false)
	if key == "eraser":
		restore_floor()
	for st: Dictionary in _strokes:
		if st["grants"] == key and not st["node"].is_solved:
			if st.has("grid"):
				st["node"].set_solved()
			else:
				st["node"].set_solved(st["data"]["rows"])
	for p: Dictionary in _portals:
		if str(p["data"]["requires"]) == key:
			for i in range(2):
				(p["its"][i] as Node3D).set("enabled", true)
				(p["roots"][i] as Node3D).visible = true
	for rec: Dictionary in _bells:
		if rec["grants"] == key:
			rec["progress"] = (rec["bells"] as Array).size()
			_light_bells(rec)
	for w: Dictionary in _waters:
		if w["key"] == key:
			if instant:
				(w["mesh"] as Node3D).position.y = WATER_HIGH
			else:
				create_tween().tween_property(w["mesh"], "position:y", WATER_HIGH, 3.0).set_trans(Tween.TRANS_SINE)
	for z: String in RELIGHT.get(key, []):
		if _lamps.has(z):
			if instant:
				(_lamps[z] as StandardMaterial3D).emission_energy_multiplier = LAMPS_ON
			else:
				create_tween().tween_property(_lamps[z], "emission_energy_multiplier", LAMPS_ON, 2.5)
	if _dial_gems.has(key):
		(_dial_gems[key] as StandardMaterial3D).emission_energy_multiplier = 2.4
	_place_npcs()
	if instant:
		for e in enemies:
			if e.grants == key or e.group == key:
				e.vanish()
		for id: String in _levers:
			var lv: Dictionary = _levers[id]
			if lv["grants"] == key:
				(lv["it"] as Node3D).set("enabled", false)
				((lv["it"] as Node3D).get_parent().get_node("LeverPivot") as Node3D).rotation_degrees.x = -30.0
	for combo: Dictionary in _props.get("combos", []):
		var all_owned := true
		for k: Variant in combo["needs"]:
			all_owned = all_owned and keys.has(str(k))
		if all_owned:
			grant_key(str(combo["grants"]), instant)


func _reveal_bridge(b: Dictionary, instant: bool) -> void:
	var col: CollisionShape3D = b["col"]
	var mat: StandardMaterial3D = b["mat"]
	if b["ink"]:   # si disegna: dal nulla, asse dopo asse
		var drawn := b["mesh"] as MeshInstance3D
		drawn.visible = true
		if instant:
			col.disabled = false
			return
		drawn.scale = Vector3(0.02, 1.0, 0.02)
		Audio.play(&"bridge_reveal", player.global_position, -3.0, 1.3)
		var ink_tw := create_tween()
		ink_tw.tween_property(drawn, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		ink_tw.tween_callback(func() -> void: col.set_deferred("disabled", false))
		return
	if b["float"]:   # zattere: salgono insieme all'acqua
		var mesh := b["mesh"] as MeshInstance3D
		mesh.visible = true
		if instant:
			col.disabled = false
			return
		mesh.position.y = WATER_LOW
		Audio.play(&"bridge_reveal", player.global_position, -6.0, 0.7)
		var tw := create_tween()
		tw.tween_property(mesh, "position:y", 0.0, 3.0).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void: col.set_deferred("disabled", false))
		return
	if instant:
		col.disabled = false
		(b["mesh"] as MeshInstance3D).visible = true
		mat.albedo_color.a = 0.8
		return
	col.set_deferred("disabled", false)
	(b["mesh"] as MeshInstance3D).visible = true
	create_tween().tween_property(mat, "albedo_color:a", 0.8, 1.5)
	var c: Vector3 = b["center"]
	Audio.play(&"bridge_reveal", Vector3(c.x, 2.0, c.z))


func _open_gate(g: Dictionary, instant: bool) -> void:
	var body: StaticBody3D = g["body"]
	var col: CollisionShape3D = g["col"]
	if g["hint_it"] != null:
		(g["hint_it"] as Node3D).set("enabled", false)
	if instant:
		col.disabled = true
		body.position.y = -2.8
		return
	col.set_deferred("disabled", true)
	var tw := create_tween()
	tw.tween_interval(0.4)
	tw.tween_property(body, "position:y", -2.8, 1.4).set_trans(Tween.TRANS_QUAD)
	Audio.play(&"gate_open", body.global_position, 0.0)


func _known_keys() -> Array[String]:
	var known: Array[String] = []
	for b: Dictionary in _bridges.values():
		known.append(b["requires"])
	for g: Dictionary in _gates.values():
		known.append(g["opened_by"])
	for lv: Dictionary in _levers.values():
		known.append(lv["grants"])
	for c: Dictionary in _props["chests"]:
		if c.get("grants") != null:
			known.append(str(c["grants"]))
	for e: Dictionary in _props["enemies"]:
		if e.get("grants") != null:
			known.append(str(e["grants"]))
	for b: Dictionary in _beams:
		known.append(b["grants"])
	for rec: Dictionary in _bells:
		known.append(rec["grants"])
	for st: Dictionary in _strokes:
		known.append(st["grants"])
	for combo: Dictionary in _props.get("combos", []):
		known.append(str(combo["grants"]))
	for e: Dictionary in _props["enemies"]:
		if e.get("group") != null:
			known.append(str(e["group"]))
	for p: Dictionary in _portals:
		known.append(str(p["data"]["requires"]))
	for s: Dictionary in FoldsScript.Data.SHEETS:
		known.append(str(s["id"]))
	return known


func get_save_data() -> Dictionary:
	var out := {
		"checkpoint": checkpoint_id,
		"keys": keys.duplicate(),
		"chests_opened": chests_opened.duplicate(),
		"notes": notes_found.duplicate(),
		"max_hp": player.max_hp,
		"max_stamina": player.max_stamina,
		"max_flasks": player.max_flasks,
		"max_bombs": player.max_bombs,
		"flags": flags.duplicate(),
		"walls": walls_broken.duplicate(),
		"explored": map_view.serialize() if map_view != null else "",
		"deaths": deaths,
		"play_time": play_time,
		"tips": tips.serialize(),
		"news": _news.keys(),
		"plus": plus,
		"kills": kills,
		"fooled": fooled,
		"mimics": mimics,
		"parries": player.parries,
		"clean": clean_win,
	}
	perks.save_into(out)
	return out


## Un campo del salvataggio che deve essere una lista; qualunque altra cosa (file modificato a mano) vale "vuoto".
func _list(d: Dictionary, field: String) -> Array:
	var v: Variant = d.get(field, [])
	return v if v is Array else []


## Per il rapporto diagnostico (diary.gd).
func _whereabouts() -> String:
	var at := "costruzione"
	if player != null:
		at = "%s_%v" % [zone_at(player.global_position), player.global_position.round()]
	return "/".join([at, checkpoint_id, str(SaveGame.slot), str(int(play_time)), "sfida" if rush != null else "partita"])


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and player != null and not ending_reached:
		_autosave()   # chiudere la finestra vale come tornare al menu


func _autosave() -> void:
	if rush != null:
		return   # la sfida non tocca le partite
	review_trophies()
	if SaveGame.enabled() and not SaveGame.write(get_save_data()) and not _save_warned:
		_save_warned = true
		hud.toast("Il salvataggio non è riuscito: il disco è pieno o protetto?\nI progressi di prima sono al sicuro.", 6.0)


func _load_game() -> void:
	if not SaveGame.enabled():
		return
	var d := SaveGame.read()
	if not d.is_empty():
		apply_save_data(d)


## Ripristina i progressi. Gli effetti sono istantanei (niente animazioni di apertura).
## Robusto ai cambiamenti del livello: chiavi e forzieri sconosciuti vengono ignorati, il checkpoint
## e' un id (mai coordinate che un cambio di geometria potrebbe mettere dentro un muro).
func apply_save_data(d: Dictionary) -> void:
	# Il checkpoint e' un id; uno sconosciuto ripiega sul primo santuario (quello di partenza).
	var cp_id := str(d.get("checkpoint", ""))
	if not _shrines.has(cp_id):
		cp_id = str(_props["shrines"][0]["id"])
	if Paths.is_demo() and (cp_id.begins_with("city") or cp_id.begins_with("isle")):   # partita del gioco completo aperta con la demo
		cp_id = str(_props["shrines"][0]["id"])
	checkpoint_id = cp_id
	checkpoint_pos = _shrines[cp_id]["spawn"]
	player.max_hp = clampi(SaveGame._num(d, "max_hp", player.max_hp), 1, 40)
	player.max_stamina = clampf(float(SaveGame._num(d, "max_stamina", int(player.max_stamina))), 10.0, 1000.0)
	player.max_flasks = clampi(SaveGame._num(d, "max_flasks", player.max_flasks), 0, 20)
	player.max_bombs = clampi(SaveGame._num(d, "max_bombs", player.max_bombs), 0, 20)
	for id: Variant in _list(d, "walls"):
		break_wall(str(id), true)
	var known_flags := {}
	for nid: String in _npcs:
		for dl: Dictionary in _npcs[nid]["data"]["dialogs"]:
			if bool(dl.get("once", false)):
				known_flags[str(dl["id"])] = true
			for src: Dictionary in [dl] + (dl.get("choices", []) as Array):
				for f: Variant in src.get("set", []):
					known_flags[str(f)] = true
	for iid: String in _items:
		known_flags["it_" + iid] = true
	for sid: String in _scenes:
		known_flags["scene_" + sid] = true
	for f: String in ["end_finish", "end_leave", "end_share", "fold_star", "fold_name"]:
		known_flags[f] = true
	for sid: String in _shrines:
		known_flags["sh_" + sid] = true
	for t: Dictionary in PerksScript.Extras.TREASURES:
		known_flags["sc_" + str(t["id"])] = true
		known_flags["tr_" + str(t["id"])] = true
	for f: Variant in _list(d, "flags"):
		if known_flags.has(str(f)) and str(f) not in flags:
			flags.append(str(f))
	_refresh_quests(false)
	var known := _known_keys()
	for k: Variant in _list(d, "keys"):
		if known.has(str(k)):
			grant_key(str(k), true)
	for id: Variant in _list(d, "chests_opened"):
		var it: Node3D = chest_its.get(str(id))
		if it == null:
			continue   # forziere che il livello non ha piu': ignorato, non "il forziere sbagliato"
		_open_chest_instant(it)
		if str(id) not in chests_opened:
			chests_opened.append(str(id))
	for id: Variant in _list(d, "notes"):
		if _notes.has(str(id)) and str(id) not in notes_found:
			notes_found.append(str(id))
			_mark_note_collected(str(id))
	_sync_notebook()
	map_view.deserialize(d.get("explored", ""))
	if drawn != null:
		drawn.refresh()
	tips.deserialize(d.get("tips", []))
	_news.clear()
	var fresh: Variant = d.get("news", [])
	if fresh is Array:
		for id: Variant in fresh:
			if id is String and _news_pos(id) != Vector3.INF:
				_news[id] = _news_pos(id)
	var dv: Variant = d.get("deaths", 0)
	deaths = clampi(int(dv), 0, 99999) if ((dv is int or dv is float) and is_finite(float(dv))) else 0
	var pt: Variant = d.get("play_time", 0.0)
	play_time = clampf(float(pt), 0.0, 3600000.0) if ((pt is float or pt is int) and is_finite(float(pt))) else 0.0
	kills = clampi(SaveGame._num(d, "kills", 0), 0, 999999)
	fooled = clampi(SaveGame._num(d, "fooled", 0), 0, 999999)
	mimics = clampi(SaveGame._num(d, "mimics", 0), 0, 999999)
	player.parries = clampi(SaveGame._num(d, "parries", 0), 0, 999999)
	player.perfects = clampi(SaveGame._num(d, "perfects", 0), 0, 999999)
	perks.load_from(d)
	clean_win = d.get("clean", false) is bool and bool(d.get("clean", false))
	var chose := "end_finish" in flags or "end_leave" in flags or "end_share" in flags
	if not keys.has("page"):
		if chose:   # partita finita quando l'Atlante era l'ultima pagina: adesso non lo e' piu', e la scelta si rifara' piu' avanti
			for f: String in ["end_finish", "end_leave", "end_share"]:
				flags.erase(f)
		if keys.has("atlas") and "scene_arrival" not in flags:
			queue_scene("page_opens", 1.5)
	elif scenes_auto and not chose:
		queue_scene("last_choice", 1.5)   # gioco chiuso proprio davanti alla scelta: la si ripropone
	else:
		ending_reached = true   # la fine l'hai gia' vista: niente replay al caricamento
	if "sh_" + checkpoint_id not in flags:
		flags.append("sh_" + checkpoint_id)
	folds.refresh()
	player.heal_full()
	player.teleport_to(checkpoint_pos)
	_snap_camera()
	_sync_hud()


func _open_chest_instant(it: Node3D) -> void:
	var root := it.get_parent() as Node3D
	(root.get_node("LidPivot") as Node3D).rotation_degrees.x = -105.0
	(root.get_node("ChestLight") as OmniLight3D).light_energy = 0.4
	it.set("enabled", false)


# ===========================================================================
# UTILITÀ DI COSTRUZIONE
# ===========================================================================

func _make_interactable(parent: Node3D, local_pos: Vector3, prompt: String, radius: float, cb: Callable) -> Node3D:
	var it := Node3D.new()
	it.set_script(InteractableScript)
	it.position = local_pos
	it.prompt = prompt
	it.radius = radius
	it.on_interact = cb
	parent.add_child(it)
	return it


func _mat(color: Color, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	m.rim_enabled = true   # un filo di luce sui bordi: i piccoli oggetti (forzieri, leve) si leggono meglio
	m.rim = 0.25
	m.rim_tint = 0.3
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission_energy
	return m


func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = VIS_RANGE   # oltre la portata della camera: niente draw call, ne' ombra
	if mat is StandardMaterial3D and ((mat as StandardMaterial3D).emission_enabled or (mat as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # luci e veli non fanno ombra: una draw call in meno
	parent.add_child(mi)
	return mi


func _box(a: Vector3, b: Vector3, mat: Material, collide := true) -> StaticBody3D:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var size := hi - lo
	var body := StaticBody3D.new()
	body.position = (lo + hi) * 0.5
	if collide:
		body.add_child(_box_collision(size, Vector3.ZERO))
	var bm := BoxMesh.new()
	bm.size = size
	_mesh(body, bm, mat, Vector3.ZERO)
	add_child(body)
	return body


func _box_body(a: Vector3, b: Vector3) -> StaticBody3D:
	## Solo collisione (la parte visibile e' nella mesh unita del livello).
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var body := StaticBody3D.new()
	body.position = (lo + hi) * 0.5
	body.add_child(_box_collision(hi - lo, Vector3.ZERO))
	add_child(body)
	return body


func _box_collision(size: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	return cs


func _add_wedge(start: Vector3, end: Vector3, width: float, mat: Material) -> StaticBody3D:
	## Cuneo (rampa solida): parte da `start` (a terra) e sale fino a `end` (in alto).
	var h := end - start
	h.y = 0.0
	var side := h.normalized().cross(Vector3.UP) * (width * 0.5)
	var base_end := Vector3(end.x, start.y, end.z)
	var p: Array[Vector3] = [start - side, start + side, end - side, end + side, base_end - side, base_end + side]
	var center := Vector3.ZERO
	for v in p:
		center += v
	center /= p.size()
	var tris := [[0, 1, 3], [0, 3, 2], [2, 3, 5], [2, 5, 4], [0, 4, 5], [0, 5, 1], [0, 2, 4], [1, 5, 3]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var patina := LevelArt.patina(zone_at(center))
	for t: Array in tris:
		var a: Vector3 = p[t[0]]
		var b: Vector3 = p[t[1]]
		var c: Vector3 = p[t[2]]
		var cross := (b - a).cross(c - a)
		var outward := (a + b + c) / 3.0 - center
		# In Godot la faccia frontale è in senso orario: il prodotto vettoriale punta verso l'interno.
		if cross.dot(outward) > 0.0:
			var tmp := b
			b = c
			c = tmp
			cross = -cross
		var n := -cross.normalized()
		for v: Vector3 in [a, b, c]:
			st.set_normal(n)
			st.set_color(patina)
			st.add_vertex(v)
	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array(p)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	return body
