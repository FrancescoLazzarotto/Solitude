extends Node3D
## Il Cartografo – prima fetta giocabile.
## Percorso: santuario -> rampa -> altopiano con guardiani -> lanterna -> ponte nascosto
## -> forziere dall'altra parte -> leva -> cancello-scorciatoia che riporta al santuario.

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
const Settings := preload("res://scripts/settings.gd")
const Bindings := preload("res://scripts/bindings.gd")

const BATCH_CELL := 32.0
const VIS_RANGE := 30.0   # distanza dalla camera (il terreno visibile arriva a ~26 m)
const LEVEL_PATH := "res://levels/slice.json"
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
var _cam_focus := Vector3.ZERO
var _nearest: Node3D
var _dying := false
var _grid_tex: ImageTexture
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


func _ready() -> void:
	_level = LevelData.load_level(LEVEL_PATH)
	if _level.is_empty():
		return
	_props = _level["props"]
	var first: Dictionary = _props["shrines"][0]
	_shrine_pos = LevelData.v3(first["pos"])
	checkpoint_pos = LevelData.v3(first["spawn"])
	checkpoint_id = str(first["id"])
	_setup_input()
	_grid_tex = _make_grid_texture()
	_build_environment()
	_build_level()
	_build_props()
	_build_player()
	_build_enemies()
	_build_camera()
	_build_ui()
	_load_game()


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
	add_child(sun)
	_sun = sun
	_tint_default = {"ambient": env.ambient_light_color, "sun": sun.light_color, "fog": env.fog_light_color}
	_tint_now = _tint_default.duplicate()


func _build_level() -> void:
	var mats := {}
	for key: String in _level["materials"]:
		mats[key] = _world_mat(LevelData.color(_level["materials"][key]))
	# I solidi statici condividono pochi materiali: una mesh unica per (materiale, zona di 16 m) invece di una per scatola.
	# Meno draw call (anche nel passaggio delle ombre); la collisione resta una scatola per solido.
	var batches := {}
	for sd: Dictionary in _level["solids"]:
		var lo := LevelData.v3(sd["min"])
		var hi := LevelData.v3(sd["max"])
		if bool(sd.get("collide", true)):
			_box_body(lo, hi)
		var cell := Vector2i(floori((lo.x + hi.x) * 0.5 / BATCH_CELL), floori((lo.z + hi.z) * 0.5 / BATCH_CELL))
		var key := "%s|%d|%d" % [sd["mat"], cell.x, cell.y]
		if not batches.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			batches[key] = {"st": st, "mat": mats[sd["mat"]]}
		_add_box_faces(batches[key]["st"], lo, hi)
	for key: String in batches:
		var mi := MeshInstance3D.new()
		mi.name = "Batch_" + key.replace("|", "_").replace("-", "m")
		mi.mesh = (batches[key]["st"] as SurfaceTool).commit()
		mi.material_override = batches[key]["mat"]
		add_child(mi)
	# Rampe (cuneo solido: niente spazi sotto)
	for wd: Dictionary in _level["wedges"]:
		_add_wedge(LevelData.v3(wd["start"]), LevelData.v3(wd["end"]), float(wd["width"]), mats[wd["mat"]])


func _build_props() -> void:
	_build_shrines()
	_build_stone()
	_build_chests()
	_build_gates()
	_build_levers()
	_build_glyphs()
	_build_bridges()
	_build_notes()
	if not OS.get_cmdline_user_args().has("--carto-nodecor"):   # (flag di misura)
		decor_nodes = DecorScript.build(self, _level.get("decor", []), _mat)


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
	var base := BoxMesh.new()
	base.size = Vector3(1.4, 0.3, 1.4)
	_mesh(root, base, _mat(Color(0.4, 0.42, 0.48)), Vector3(0, 0.15, 0))
	var pillar := BoxMesh.new()
	pillar.size = Vector3(0.7, 1.5, 0.7)
	_mesh(root, pillar, _mat(Color(0.5, 0.52, 0.58)), Vector3(0, 0.95, 0))
	var orb := SphereMesh.new()
	orb.radius = 0.22
	orb.height = 0.44
	_mesh(root, orb, _mat(Color(0.4, 1.0, 0.9), 3.0), Vector3(0, 1.95, 0))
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
	var slab := BoxMesh.new()
	slab.size = Vector3(1.4, 2.4, 0.6)
	_mesh(root, slab, _mat(Color(0.42, 0.44, 0.48)), Vector3(0, 1.2, 0))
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
		hud.toast("Tre simboli luminosi, dall'alto in basso: un anello, un triangolo e un rombo.\nMeglio annotarli nel taccuino (Tab).", 6.0))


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
	var base := BoxMesh.new()
	base.size = Vector3(0.9, 0.5, 0.6)
	_mesh(root, base, wood, Vector3(0, 0.25, 0))
	var lid_pivot := Node3D.new()
	lid_pivot.name = "LidPivot"
	lid_pivot.position = Vector3(0, 0.5, -0.3)
	root.add_child(lid_pivot)
	var lid := BoxMesh.new()
	lid.size = Vector3(0.94, 0.22, 0.64)
	_mesh(lid_pivot, lid, wood, Vector3(0, 0.11, 0.3))
	var band := BoxMesh.new()
	band.size = Vector3(0.14, 0.26, 0.68)
	_mesh(lid_pivot, band, trim, Vector3(0, 0.11, 0.3))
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
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	orb.mesh = sm
	orb.material_override = _mat(Color(1.0, 0.95, 0.7), 4.0)
	orb.position = Vector3(0, 0.6, 0.3)
	root.add_child(orb)
	var tw2 := create_tween()
	tw2.tween_property(orb, "position:y", 1.8, 0.9).set_ease(Tween.EASE_OUT)
	tw2.tween_property(orb, "scale", Vector3(0.01, 0.01, 0.01), 0.5)
	tw2.tween_callback(orb.queue_free)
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
	hud.toast("%s%s%s" % [str(nd["title"]).to_upper(), "\n", str(nd["text"])], 9.0)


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
	var iron := _mat(Color(0.3, 0.22, 0.22))
	for gd: Dictionary in _props["gates"]:
		var id := str(gd["id"])
		var body := _box(LevelData.v3(gd["min"]), LevelData.v3(gd["max"]), iron)
		var lock := BoxMesh.new()
		lock.size = Vector3(0.7, 0.7, 0.2)
		_mesh(body, lock, _mat(Color(1.0, 0.25, 0.2), 2.5), Vector3(0, 0.6, 0.2))
		var hint_it: Node3D = null
		if gd.get("hint") != null:
			var text := str(gd.get("hint_text", "Il cancello è sbarrato. Non si apre da questo lato."))
			hint_it = _make_interactable(self, LevelData.v3(gd["hint"]), "Esamina il cancello", float(gd.get("hint_radius", 2.4)), func() -> void:
				hud.toast(text, 4.0))
			if gate_hint_it == null:
				gate_hint_it = hint_it
		_gates[id] = {"body": body, "col": body.get_child(0) as CollisionShape3D, "opened_by": str(gd["opened_by"]), "hint_it": hint_it}


func _build_levers() -> void:
	for ld: Dictionary in _props["levers"]:
		var id := str(ld["id"])
		var lever_root := Node3D.new()
		lever_root.position = LevelData.v3(ld["pos"])
		add_child(lever_root)
		var lbase := BoxMesh.new()
		lbase.size = Vector3(0.7, 0.4, 0.7)
		_mesh(lever_root, lbase, _mat(Color(0.4, 0.42, 0.48)), Vector3(0, 0.2, 0))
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
		var slab := BoxMesh.new()
		slab.size = Vector3(0.9, 1.3, 0.3)
		_mesh(root, slab, _mat(Color(0.42, 0.44, 0.48)), Vector3(0, 0.65, 0))
		var base := BoxMesh.new()
		base.size = Vector3(1.2, 0.2, 0.7)
		_mesh(root, base, _mat(Color(0.34, 0.36, 0.42)), Vector3(0, 0.1, 0))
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
			hud.toast("I tre segni si accendono, uno dopo l'altro.\nDa qualche parte, un portale si apre.", 5.0)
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
		mat.emission_energy_multiplier = 1.5
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var bm := BoxMesh.new()
		bm.size = bmax - bmin
		var mi := _mesh(body, bm, mat, Vector3.ZERO)
		mi.visible = false
		_bridges[str(bd["id"])] = {"col": col, "mesh": mi, "mat": mat, "center": center, "requires": str(bd["requires"])}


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


func _build_enemies() -> void:
	for e: Dictionary in _props["enemies"]:
		var en := _spawn_enemy(LevelData.v3(e["pos"]), str(e.get("kind", "guardian")), str(e.get("grants", "")))
		if e.has("toast"):
			en.set_meta("toast", str(e["toast"]))


func _spawn_enemy(pos: Vector3, kind := "guardian", grants := "") -> CharacterBody3D:
	var e := CharacterBody3D.new()
	e.set_script(EnemyScript)
	e.kind = kind
	e.grants = grants
	e.position = pos
	e.target = player
	add_child(e)
	enemies.append(e)
	if grants != "":
		e.defeated.connect(_on_keeper_defeated.bind(e))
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
	camera.make_current()
	_build_motes()
	_snap_camera()


## Pulviscolo che fluttua lentamente attorno al robot: da' aria e profondita' (atmosfera "ferma e misteriosa").
## 40 particelle sulla GPU, seguono la camera: costo trascurabile.
func _build_motes() -> void:
	motes = GPUParticles3D.new()
	motes.amount = 40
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
	quad.size = Vector2(0.07, 0.07)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.7, 0.9, 1.0, 0.35)
	mat.no_depth_test = false
	quad.material = mat
	motes.draw_pass_1 = quad
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)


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
	_env.ambient_light_color = _tint_now["ambient"]
	_env.fog_light_color = _tint_now["fog"]
	_sun.light_color = _tint_now["sun"]


func _snap_camera() -> void:
	_cam_focus = player.global_position + Vector3(0, 0.8, 0)
	camera.global_position = _cam_focus + _cam_offset
	if motes != null:
		motes.global_position = _cam_focus + Vector3(0, 1.0, 0)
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
	pause_menu = CanvasLayer.new()
	pause_menu.set_script(PauseMenuScript)
	pause_menu.can_open = func() -> bool:
		return not notebook.visible and not map_view.visible and not ending_reached and not _dying and not bool(player.call("is_dead"))
	pause_menu.objective_text = func() -> String:
		return ObjectivesScript.next_step(keys, Vector2i(chests_opened.size(), chest_its.size()), Vector2i(notes_found.size(), _notes.size()), ending_reached)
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
	for id: String in chest_its:
		out.append({"pos": (chest_its[id] as Node3D).global_position, "kind": "chest_open" if chests_opened.has(id) else "chest"})
	return out


func _sync_hud() -> void:
	hud.set_hp(player.hp, player.max_hp)
	hud.set_stamina(player.stamina, player.max_stamina)
	hud.set_flasks(player.flasks, player.max_flasks)


# ===========================================================================
# CICLO DI GIOCO
# ===========================================================================

func _process(delta: float) -> void:
	_update_tint(delta)
	if not ending_reached:
		play_time += delta
	if not ending_reached and not _dying:
		_update_zone_title(delta)
	_tips_t -= delta
	if _tips_t <= 0.0 and not ending_reached and not _dying:
		_tips_t = 0.5
		tips.update(hud, player, enemies, play_time)
	_map_t -= delta
	if _map_t <= 0.0 and map_view != null:
		_map_t = 0.2
		map_view.mark(player.global_position)
	var target_pos := player.get_global_transform_interpolated().origin + Vector3(0, 0.8, 0)
	_cam_focus = _cam_focus.lerp(target_pos, 1.0 - exp(-CAMERA_FOLLOW * delta))
	camera.global_position = _cam_focus + _cam_offset + Fx.shake_offset()
	if motes != null:
		motes.global_position = _cam_focus + Vector3(0, 1.0, 0)
	Audio.set_listener(player.global_position + Vector3(0, 1.0, 0), deg_to_rad(CAMERA_YAW_DEG))
	_update_interaction()
	_update_boss_bar()


## La barra della vita del Custode compare quando ti nota e sparisce se cade o torna a riposo.
func _update_boss_bar() -> void:
	if boss == null:
		return
	var engaged: bool = boss.alive and boss.state != boss.State.IDLE and not _dying
	if engaged:
		hud.set_boss("Il Custode", float(boss.hp) / float(boss.max_hp))
	else:
		hud.hide_boss()


func _unhandled_input(event: InputEvent) -> void:
	tips.note_event(event)
	if _end_ready and event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		_return_to_menu()
		return
	if event.is_action_pressed("interact") and _nearest != null and not _dying:
		_nearest.call("interact")


func _update_interaction() -> void:
	var previous := _nearest
	_nearest = null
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
	hud.set_prompt(("[Usa] " if touch_controls != null else "[E] ") + str(_nearest.get("prompt")) if _nearest != null else "")
	if _nearest != null and _nearest != previous:
		Audio.play(&"blip", null, -14.0)


func _on_player_died() -> void:
	if _dying:
		return
	_dying = true
	deaths += 1
	await get_tree().create_timer(0.6).timeout
	await hud.fade(1.0, 0.6)
	respawn_at_checkpoint()
	await hud.fade(0.0, 0.7)
	_dying = false


func respawn_at_checkpoint() -> void:
	reset_enemies()
	player.revive(checkpoint_pos)
	_snap_camera()


func _on_player_fell() -> void:
	player.fall_recover(checkpoint_pos)
	_snap_camera()
	if not bool(player.call("is_dead")):
		hud.toast("Sei caduto nel vuoto…", 2.0)


func reset_enemies() -> void:
	for e in enemies:
		# Chi custodisce una chiave gia' ottenuta resta sconfitto: il santuario non lo riporta in vita.
		if e.grants != "" and keys.has(e.grants):
			continue
		e.call("reset")


## Un nemico "custode" e' caduto: la sua chiave si sblocca (e con lei le porte che la richiedono).
func _on_keeper_defeated(e: CharacterBody3D) -> void:
	grant_key(e.grants)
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
	hud.toast("Santuario: salute ripristinata.\nI nemici sono tornati. Se cadi, ripartirai da qui.", 4.5)
	_autosave()
	var pos: Vector3 = sh["pos"]
	Audio.play(&"shrine_rest", pos)
	Fx.burst(pos + Vector3(0, 1.9, 0), Color(0.4, 1.0, 0.9), 22, 0.8)
	Audio.play(&"heal", player.global_position, -4.0)
	var light: OmniLight3D = sh["light"]
	var tw := create_tween()
	tw.tween_property(light, "light_energy", 5.0, 0.2)
	tw.tween_property(light, "light_energy", 1.6, 0.8)


func open_chest(id: String) -> void:
	var c: Dictionary = _chest_data[id]
	var it: Node3D = chest_its[id]
	_open_chest_visual(it)
	chests_opened.append(id)
	var bonus: Dictionary = c.get("bonus", {})
	if bonus.has("max_hp"):
		player.add_max_hp(int(bonus["max_hp"]))
	if bonus.has("max_stamina"):
		player.add_max_stamina(float(bonus["max_stamina"]))
	if bonus.has("max_flasks"):
		player.add_max_flasks(int(bonus["max_flasks"]))
	if c.get("grants") != null:
		grant_key(str(c["grants"]))
	hud.toast(str(c.get("toast", "")), 5.0)
	Audio.play(&"chest_open", it.global_position)
	Audio.play(StringName(str(c.get("sfx", "item_get"))), player.global_position, -3.0)
	_autosave()
	if bool(c.get("ending", false)):
		_trigger_ending()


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
	hud.show_ending(ending_text(ending_kind() == "full", ending_summary()))
	_end_ready = true


## "full" se ogni pagina e ogni forziere sono stati trovati (finale completo), altrimenti "base".
func ending_kind() -> String:
	var all_notes := _notes.size() > 0 and notes_found.size() >= _notes.size()
	var all_chests := chest_its.size() > 0 and chests_opened.size() >= chest_its.size()
	return "full" if (all_notes and all_chests) else "base"


## Testo della schermata finale (due finali: quello base lascia intuire che resta qualcosa da trovare).
static func ending_text(full: bool, summary: String) -> String:
	var head := "LA MAPPA È COMPLETA" if full else "FINE DELLA PRIMA PARTE"
	var body := "Ogni pagina è al suo posto, ogni stanza è stata disegnata.\nIl Cartografo può finalmente smettere di cercare." if full \
		else "La mappa ha ancora dei vuoti: qualche pagina e qualche stanza\nnon sono state trovate. Forse è meglio così. Forse no."
	return head + "\n\n" + summary + "\n\n" + body + "\n\n" + "Grazie per aver giocato." + "\n\n" + "[ premi un tasto ]"


## Riepilogo mostrato nel finale: pagine, forzieri, mappa, tempo e cadute.
func ending_summary() -> String:
	map_view.compute_heights()
	return "Pagine %d/%d   ·   Forzieri %d/%d   ·   Mappa %d%%" % [notes_found.size(), _notes.size(), chests_opened.size(), chest_its.size(), map_view.percent()] \
		+ "\n" + "Tempo %s   ·   Cadute %d" % [format_time(play_time), deaths]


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
func grant_key(key: String, instant := false) -> void:
	if keys.has(key):
		return
	keys.append(key)
	if key == "lantern":
		player.set_lantern(true)
	for id: String in _bridges:
		var b: Dictionary = _bridges[id]
		if b["requires"] == key:
			_reveal_bridge(b, instant)
	for id: String in _gates:
		var g: Dictionary = _gates[id]
		if g["opened_by"] == key:
			_open_gate(g, instant)
	if _props.has("glyphs") and key == str(_props["glyphs"]["grants"]):
		glyph_progress = _glyph_plates.size()
		for i in range(_glyph_plates.size()):
			_light_plate(i, true)
	if instant:
		for e in enemies:
			if e.grants == key:
				e.vanish()
		for id: String in _levers:
			var lv: Dictionary = _levers[id]
			if lv["grants"] == key:
				(lv["it"] as Node3D).set("enabled", false)
				((lv["it"] as Node3D).get_parent().get_node("LeverPivot") as Node3D).rotation_degrees.x = -30.0


func _reveal_bridge(b: Dictionary, instant: bool) -> void:
	var col: CollisionShape3D = b["col"]
	var mat: StandardMaterial3D = b["mat"]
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
	return known


func get_save_data() -> Dictionary:
	return {
		"checkpoint": checkpoint_id,
		"keys": keys.duplicate(),
		"chests_opened": chests_opened.duplicate(),
		"notes": notes_found.duplicate(),
		"max_hp": player.max_hp,
		"max_stamina": player.max_stamina,
		"max_flasks": player.max_flasks,
		"explored": map_view.serialize() if map_view != null else "",
		"deaths": deaths,
		"play_time": play_time,
		"tips": tips.serialize(),
	}


## Un campo del salvataggio che deve essere una lista; qualunque altra cosa (file modificato a mano) vale "vuoto".
func _list(d: Dictionary, field: String) -> Array:
	var v: Variant = d.get(field, [])
	return v if v is Array else []


func _autosave() -> void:
	if SaveGame.enabled():
		SaveGame.write(get_save_data())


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
	checkpoint_id = cp_id
	checkpoint_pos = _shrines[cp_id]["spawn"]
	player.max_hp = clampi(int(d.get("max_hp", player.max_hp)), 1, 40)
	player.max_stamina = clampf(float(d.get("max_stamina", player.max_stamina)), 10.0, 1000.0)
	player.max_flasks = clampi(int(d.get("max_flasks", player.max_flasks)), 0, 20)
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
	tips.deserialize(d.get("tips", []))
	var dv: Variant = d.get("deaths", 0)
	deaths = clampi(int(dv), 0, 99999) if ((dv is int or dv is float) and is_finite(float(dv))) else 0
	var pt: Variant = d.get("play_time", 0.0)
	play_time = clampf(float(pt), 0.0, 3600000.0) if ((pt is float or pt is int) and is_finite(float(pt))) else 0.0
	if keys.has("core"):
		ending_reached = true   # la fine l'hai gia' vista: niente replay al caricamento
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


func _world_mat(tint: Color) -> StandardMaterial3D:
	## Materiale con griglia di piastrelle in coordinate-mondo (funziona anche su rampe e muri).
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _grid_tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	m.roughness = 0.85
	return m


func _make_grid_texture() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var edge := x < 2 or y < 2
			var c := 0.78 if edge else 1.0
			var n := 0.96 + 0.04 * sin(float(x) * 0.7) * sin(float(y) * 0.9)
			img.set_pixel(x, y, Color(c * n, c * n, c * n, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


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


func _add_box_faces(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	## 12 triangoli di una scatola, con normali per faccia; in Godot la faccia frontale e' oraria.
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var c := (lo + hi) * 0.5
	var v: Array[Vector3] = []
	for i in range(8):
		v.append(Vector3(hi.x if (i & 1) != 0 else lo.x, hi.y if (i & 2) != 0 else lo.y, hi.z if (i & 4) != 0 else lo.z))
	# Facce come quadrilateri di indici (vertice = bit x, bit y, bit z).
	var quads := [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]
	for q: Array in quads:
		for tri: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
			var p0: Vector3 = v[tri[0]]
			var p1: Vector3 = v[tri[1]]
			var p2: Vector3 = v[tri[2]]
			var cross := (p1 - p0).cross(p2 - p0)
			var outward := (p0 + p1 + p2) / 3.0 - c
			if cross.dot(outward) > 0.0:
				var tmp := p1
				p1 = p2
				p2 = tmp
				cross = -cross
			var n := -cross.normalized()
			for pt: Vector3 in [p0, p1, p2]:
				st.set_normal(n)
				st.add_vertex(pt)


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
