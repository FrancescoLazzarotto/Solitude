extends Control
## Menu iniziale: Continua / Nuova partita / Partite salvate / Opzioni / Crediti / Esci. Navigabile da tastiera e da pad (frecce o stick + conferma).
## Si salta con `--carto-play` (apre subito il gioco) e nei test.

signal start_requested(new_game: bool)

const Paths := preload("res://scripts/paths.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const Lang := preload("res://scripts/lang.gd")
const OptionsPanel := preload("res://scripts/options_panel.gd")
const SlotsPanel := preload("res://scripts/slots_panel.gd")
const TrophiesPanel := preload("res://scripts/trophies_panel.gd")
const ChallengePanel := preload("res://scripts/challenge_panel.gd")
const Profile := preload("res://scripts/profile.gd")
const Rush := preload("res://scripts/rush.gd")
const CreditsPanel := preload("res://scripts/credits_panel.gd")
const TitleBackdrop := preload("res://scripts/title_backdrop.gd")
const MenuWorld := preload("res://scripts/menu_world.gd")
## Dove si era rimasti, dal santuario salvato.
const SHRINE_NAMES := {"shrine": "Il cortile", "hall": "L'Archivio", "cistern": "La Cisterna", "obs": "L'Osservatorio", "forge": "La Fucina", "mine": "Le Gallerie",
	"city_plaza": "La Piazza", "city_locks": "Le Chiuse", "city_lights": "I Lanternai", "city_bells": "Le Campane", "city_works": "I Calchi", "city_margin": "Il Margine", "city_margin2": "Il Margine",
	"isle_port": "Il Porto", "isle_wood": "Il Bosco", "isle_wind": "Il Crinale", "isle_wind2": "Il Crinale", "isle_salt": "Le Saline", "isle_salt2": "Le Saline",
	"isle_wreck": "I Relitti", "isle_wreck2": "I Relitti", "isle_beyond": "L'Ultimo Scoglio"}
const BOSS_NAMES := {"warden": "Il Custode", "double": "L'altro Cartografo", "dam": "La Diga", "beacon": "Il Faro", "ringer": "Il Campanaro", "zero": "Calco Zero", "eraser": "La Gomma",
	"stag": "Il Cervo di Rovi", "vane": "La Banderuola", "queen": "La Regina del Sale", "captain": "Il Capitano", "blank": "Il Bianco"}
const GAME_PATH := "res://scenes/main.tscn"

var _continue: Button
var _new: Button
var _quit: Button
var _options_btn: Button
var _options: VBoxContainer
var _slots: VBoxContainer
var _credits: VBoxContainer
var _trophies: VBoxContainer
var _challenge: VBoxContainer
var _trophies_btn: Button
var _challenge_btn: Button
var _slots_btn: Button
var _credits_btn: Button
var _world: Control          ## il pianeta: si scurisce quando sopra c'e' del testo da leggere
var _open: Control           ## il pannello aperto al posto dei pulsanti (null = nessuno)
var _return_to: Button       ## dove torna il focus chiudendolo
var _box: VBoxContainer
var _info: Label
var _wait: ColorRect         ## "Si srotola la mappa…"
var _asked := false


func _ready() -> void:
	SaveGame.slot = maxi(1, SaveGame.latest())
	_build_ui()
	start_requested.connect(_default_start)
	if OS.get_cmdline_user_args().has("--carto-play"):
		# Scorciatoia per sviluppo: salta il menu (rimanda di un frame, la scena deve prima finire di caricarsi).
		start_requested.emit.call_deferred(false)
	elif not Paths.is_test():   # mentre si guarda il menu, il gioco (script e shader) si prepara in un altro thread
		get_tree().create_timer(0.6).timeout.connect(_prepare)


func has_save() -> bool:
	return SaveGame.latest() != 0


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := TitleBackdrop.new()
	bg.reduced = Paths.is_test()   # nei test niente animazione
	add_child(bg)

	var world_on := not Paths.is_test() or OS.get_cmdline_user_args().has("--carto-menu3d")
	if world_on and DisplayServer.get_name() != "headless":
		var world := MenuWorld.new()
		_world = world
		add_child(world)
		world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.anchor_right = 0.5 if world_on else 1.0
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	box.custom_minimum_size = Vector2(320, 0)
	center.add_child(box)

	var title := Label.new()
	title.text = "IL CARTOGRAFO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(0.75, 0.95, 0.9))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "una mappa che non c'è più"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(1, 1, 1, 0.55)
	box.add_child(sub)
	box.add_child(Control.new())

	_continue = _button("Continua", func() -> void: _start(maxi(1, SaveGame.latest()), false))
	_new = _button("Nuova partita", _on_new_pressed)
	_slots_btn = _button("Partite salvate", func() -> void: _open_panel(_slots, _slots_btn))
	_challenge_btn = _button("La sfida dei guardiani", func() -> void: _open_panel(_challenge, _challenge_btn))
	_trophies_btn = _button("Obiettivi", func() -> void: _open_panel(_trophies, _trophies_btn))
	_options_btn = _button("Opzioni", func() -> void: _open_panel(_options, _options_btn))
	_credits_btn = _button("Crediti", func() -> void: _open_panel(_credits, _credits_btn))
	_quit = _button("Esci", func() -> void: get_tree().quit())
	box.add_child(_continue)
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_font_size_override("font_size", 14)
	_info.modulate = Color(0.75, 0.95, 0.9, 0.7)
	box.add_child(_info)
	box.add_child(_new)
	box.add_child(_slots_btn)
	box.add_child(_challenge_btn)
	_challenge_btn.visible = not (Profile.open()["bosses"] as Dictionary).is_empty()   # finche' non se ne batte uno, non si annuncia
	box.add_child(_trophies_btn)
	box.add_child(_options_btn)
	box.add_child(_credits_btn)
	box.add_child(_quit)
	_box = box
	_options = OptionsPanel.new()
	_slots = SlotsPanel.new()
	_slots.info = save_info
	_slots.play.connect(_start)
	_credits = CreditsPanel.new()
	_trophies = TrophiesPanel.new()
	_challenge = ChallengePanel.new()
	_challenge.names = BOSS_NAMES
	_challenge.play.connect(func(foes: Array) -> void:
		Rush.requested = foes
		start_requested.emit(false))
	for p: VBoxContainer in [_options, _slots, _credits, _trophies, _challenge]:
		p.visible = false
		p.closed.connect(_close_panel)
		center.add_child(p)
	var ver := Label.new()
	ver.text = CreditsPanel.version()
	ver.add_theme_font_size_override("font_size", 13)
	ver.modulate = Color(1, 1, 1, 0.4)
	add_child(ver)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)

	if Diary.crashed:
		var col := VBoxContainer.new()
		var sorry := Label.new()
		sorry.text = "L'ultima volta il gioco si è chiuso di colpo.\nI progressi sono salvi; c'è un rapporto con quello che è successo."
		sorry.add_theme_font_size_override("font_size", 13)
		sorry.modulate = Color(1, 1, 1, 0.6)
		col.add_child(sorry)
		var see := _button("Apri la cartella del rapporto", Diary.open_folder)
		col.add_child(see)
		add_child(col)
		col.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)

	refresh_saves()
	(_continue if _continue.visible else _new).grab_focus.call_deferred()


## "La Piazza · 2:10:05 · 14 forzieri · 18 pagine"; vuoto senza salvataggio. Tollera campi mancanti o sbagliati.
static func save_info(d: Dictionary) -> String:
	if d.is_empty():
		return ""
	var parts: Array[String] = [Lang.t(SHRINE_NAMES.get(str(d.get("checkpoint", "")), "Il cortile"))]
	var t: Variant = d.get("play_time", 0.0)
	if (t is float or t is int) and is_finite(float(t)) and float(t) >= 60.0:
		var m := int(float(t) / 60.0)
		parts.append("%d h %02d min" % [m / 60, m % 60] if m >= 60 else "%d min" % m)
	for f: Array in [["chests_opened", "forziere", "forzieri"], ["notes", "pagina", "pagine"]]:
		var v: Variant = d.get(f[0], [])
		if v is Array and not (v as Array).is_empty():
			parts.append("%d %s" % [v.size(), Lang.t(f[1] if v.size() == 1 else f[2])])
	var plus: Variant = d.get("plus", 0)
	if (plus is float or plus is int) and is_finite(float(plus)) and int(plus) > 0:
		parts.append("+%d" % int(plus))
	return "  ·  ".join(parts)


func _open_panel(p: Control, from: Button = null) -> void:
	_open = p
	_return_to = from if from != null else _new
	_box.visible = false
	p.visible = true
	_dim(0.22)
	if p.has_method("refresh"):
		p.call("refresh")
	p.call_deferred("focus_first")


func _dim(v: float) -> void:
	if _world != null:
		create_tween().tween_property(_world, "modulate", Color(v, v, v), 0.25)


func _show_options() -> void:
	_open_panel(_options, _options_btn)


func _close_panel() -> void:
	if _open == null:
		return
	_open.visible = false
	_open = null
	_dim(1.0)
	_box.visible = true
	refresh_saves()
	(_return_to if _return_to.visible else _new).grab_focus.call_deferred()


## Riallinea "Continua" e "Partite salvate" a quello che c'e' davvero (una partita puo' essere stata eliminata).
func refresh_saves() -> void:
	var last := SaveGame.latest()
	_info.text = save_info(SaveGame.read(last)) if last != 0 else ""
	_info.visible = _info.text != ""
	_continue.visible = last != 0
	_continue.disabled = last == 0
	_slots_btn.visible = last != 0


func _unhandled_input(event: InputEvent) -> void:
	if _open != null and event.is_action_pressed("ui_cancel"):
		if _open == _options:
			_options.close()   # salva le scelte, poi chiude
		else:
			_close_panel()
		get_viewport().set_input_as_handled()


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(cb)
	b.focus_entered.connect(func() -> void:
		if is_inside_tree():
			Audio.play(&"blip", null, -16.0))
	return b


## Una partita nuova va nel primo posto libero, senza toccare le altre. Se sono tutti occupati si sceglie quale liberare.
func _on_new_pressed() -> void:
	var free := SaveGame.free_slot()
	if free == 0:
		_open_panel(_slots)
		_slots.refresh("I tre posti sono occupati: eliminane uno per cominciare una partita nuova.")
		return
	_start(free, true)


func _start(slot: int, new_game: bool) -> void:
	SaveGame.slot = slot
	if new_game:
		SaveGame.delete()
	start_requested.emit(new_game)


func _default_start(_new_game: bool) -> void:
	if Paths.is_test() and not OS.get_cmdline_user_args().has("--carto-play"):
		return   # i test osservano il segnale; non cambiano scena
	if _wait != null:
		return   # doppio clic: si sta gia' partendo
	_wait = ColorRect.new()
	_wait.color = Color(0.03, 0.04, 0.07)
	add_child(_wait)
	_wait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var msg := Label.new()
	msg.text = "Si srotola la mappa…"
	msg.modulate = Color(0.75, 0.95, 0.9, 0.8)
	_wait.add_child(msg)
	msg.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_prepare()
	while ResourceLoader.load_threaded_get_status(GAME_PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	for i in range(2):   # la scritta deve essere sullo schermo prima della costruzione, che tiene fermo tutto
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(GAME_PATH) as PackedScene
	if scene != null:
		get_tree().change_scene_to_packed(scene)
	else:
		get_tree().change_scene_to_file(GAME_PATH)


func _prepare() -> void:
	if not _asked:
		_asked = true
		ResourceLoader.load_threaded_request(GAME_PATH)
