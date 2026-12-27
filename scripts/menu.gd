extends Control
## Menu iniziale: Continua / Nuova partita / Esci. Navigabile da tastiera e da pad (frecce o stick + conferma).
## Si salta con `--carto-play` (apre subito il gioco) e nei test.

signal start_requested(new_game: bool)

const Paths := preload("res://scripts/paths.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const Lang := preload("res://scripts/lang.gd")
const OptionsPanel := preload("res://scripts/options_panel.gd")
const TitleBackdrop := preload("res://scripts/title_backdrop.gd")
const MenuWorld := preload("res://scripts/menu_world.gd")
## Dove si era rimasti, dal santuario salvato.
const SHRINE_NAMES := {"shrine": "Il cortile", "hall": "L'Archivio", "cistern": "La Cisterna", "obs": "L'Osservatorio", "forge": "La Fucina", "mine": "Le Gallerie",
	"city_plaza": "La Piazza", "city_locks": "Le Chiuse", "city_lights": "I Lanternai", "city_bells": "Le Campane", "city_works": "I Calchi", "city_margin": "Il Margine", "city_margin2": "Il Margine",
	"isle_port": "Il Porto", "isle_wood": "Il Bosco", "isle_wind": "Il Crinale", "isle_wind2": "Il Crinale", "isle_salt": "Le Saline", "isle_salt2": "Le Saline",
	"isle_wreck": "I Relitti", "isle_wreck2": "I Relitti", "isle_beyond": "L'Ultimo Scoglio"}
const GAME_PATH := "res://scenes/main.tscn"

var _continue: Button
var _new: Button
var _quit: Button
var _options_btn: Button
var _options: VBoxContainer
var _box: VBoxContainer
var _hint: Label
var _info: Label
var _confirming := false


func _ready() -> void:
	_build_ui()
	start_requested.connect(_default_start)
	if OS.get_cmdline_user_args().has("--carto-play") and not Paths.is_test():
		# Scorciatoia per sviluppo: salta il menu (rimanda di un frame, la scena deve prima finire di caricarsi).
		start_requested.emit.call_deferred(false)


func has_save() -> bool:
	return not SaveGame.read().is_empty()


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := TitleBackdrop.new()
	bg.reduced = Paths.is_test()   # nei test niente animazione
	add_child(bg)

	var world_on := not Paths.is_test() or OS.get_cmdline_user_args().has("--carto-menu3d")
	if world_on and DisplayServer.get_name() != "headless":
		var world := MenuWorld.new()
		add_child(world)
		world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.anchor_right = 0.5 if world_on else 1.0
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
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

	_continue = _button("Continua", func() -> void: start_requested.emit(false))
	_new = _button("Nuova partita", _on_new_pressed)
	_options_btn = _button("Opzioni", _show_options)
	_quit = _button("Esci", func() -> void: get_tree().quit())
	box.add_child(_continue)
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_font_size_override("font_size", 14)
	_info.modulate = Color(0.75, 0.95, 0.9, 0.7)
	_info.text = save_info(SaveGame.read())
	_info.visible = _info.text != ""
	box.add_child(_info)
	box.add_child(_new)
	box.add_child(_options_btn)
	box.add_child(_quit)
	_box = box
	_options = OptionsPanel.new()
	_options.visible = false
	_options.closed.connect(_hide_options)
	center.add_child(_options)

	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.modulate = Color(1, 0.8, 0.5, 0.9)
	box.add_child(_hint)

	var save := has_save()
	_continue.disabled = not save
	_continue.visible = save
	(_continue if save else _new).grab_focus.call_deferred()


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
	return "  ·  ".join(parts)


func _show_options() -> void:
	_cancel_confirm()
	_box.visible = false
	_options.visible = true
	_options.focus_first.call_deferred()


func _hide_options() -> void:
	_options.visible = false
	_box.visible = true
	_options_btn.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if _options != null and _options.visible and event.is_action_pressed("ui_cancel"):
		_options.close()
		get_viewport().set_input_as_handled()


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(cb)
	b.focus_entered.connect(func() -> void:
		if is_inside_tree():
			Audio.play(&"blip", null, -16.0))
	b.focus_exited.connect(func() -> void:
		if b == _new and _confirming:
			_cancel_confirm())
	return b


## Con un salvataggio esistente, "Nuova partita" chiede conferma (un secondo invio): cancella davvero i progressi.
func _on_new_pressed() -> void:
	if has_save() and not _confirming:
		_confirming = true
		_new.text = "Cancellare i progressi? Premi ancora"
		_hint.text = "Il salvataggio attuale andrà perso."
		return
	_confirming = false
	SaveGame.delete()
	start_requested.emit(true)


func _cancel_confirm() -> void:
	_confirming = false
	_new.text = "Nuova partita"
	_hint.text = ""


func _default_start(_new_game: bool) -> void:
	if Paths.is_test():
		return   # i test osservano il segnale; non cambiano scena
	get_tree().change_scene_to_file(GAME_PATH)
