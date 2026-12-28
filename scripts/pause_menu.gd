extends CanvasLayer
## Menu di pausa (Esc / Start): Riprendi, Opzioni, Torna al menu. Ferma il mondo mentre e' aperto.

signal resumed
signal menu_requested

const Lang := preload("res://scripts/lang.gd")
const TrophiesPanel := preload("res://scripts/trophies_panel.gd")
const StampsPanel := preload("res://scripts/stamps_panel.gd")
const OptionsPanel := preload("res://scripts/options_panel.gd")

## Impostata da chi lo possiede: dice se in questo momento si puo' aprire (taccuino aperto, finale, morte...).
var can_open: Callable = func() -> bool: return true

## Chi lo possiede dice cosa fare dopo (testo del promemoria); vuoto = nessun promemoria.
var objective_text: Callable = func() -> String: return ""

var _box: VBoxContainer
var _objective: Label
var _resume: Button
var _options_btn: Button
var _menu_btn: Button
var _options: VBoxContainer
var _trophies: VBoxContainer
var _trophies_btn: Button
var perks: Node3D             ## chi possiede i timbri (perks.gd)
var _stamps: VBoxContainer
var _stamps_btn: Button
var stats_text := Callable()   ## () -> String: la partita in corso, in due righe
var _root: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_build()
	visible = false


func is_open() -> bool:
	return visible


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var holder := VBoxContainer.new()
	center.add_child(holder)

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	_box.custom_minimum_size = Vector2(300, 0)
	holder.add_child(_box)
	var title := Label.new()
	title.text = "Pausa"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.75, 0.95, 0.9))
	_box.add_child(title)
	_objective = Label.new()
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.custom_minimum_size = Vector2(420, 0)
	_objective.add_theme_font_size_override("font_size", 16)
	_objective.add_theme_color_override("font_color", Color(0.78, 0.86, 0.9, 0.85))
	_box.add_child(_objective)
	_resume = _button("Riprendi", close)
	_options_btn = _button("Opzioni", _show_options)
	_menu_btn = _button("Torna al menu", func() -> void: menu_requested.emit())
	_box.add_child(_resume)
	_stamps_btn = _button("Timbri", _show_stamps)
	_box.add_child(_stamps_btn)
	_trophies_btn = _button("Obiettivi e statistiche", _show_trophies)
	_box.add_child(_trophies_btn)
	_box.add_child(_options_btn)
	_box.add_child(_menu_btn)

	_options = OptionsPanel.new()
	_options.visible = false
	_options.closed.connect(_hide_options)
	holder.add_child(_options)
	_stamps = StampsPanel.new()
	_stamps.visible = false
	_stamps.closed.connect(_hide_stamps)
	_stamps.changed.connect(func(list: Array) -> void: perks.wear(list.duplicate()))
	holder.add_child(_stamps)
	_trophies = TrophiesPanel.new()
	_trophies.stats = func() -> String: return str(stats_text.call()) if stats_text.is_valid() else ""
	_trophies.visible = false
	_trophies.closed.connect(_hide_trophies)
	holder.add_child(_trophies)


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(cb)
	return b


func open() -> void:
	if visible:
		return
	visible = true
	_hide_trophies()
	_hide_stamps()
	_hide_options()
	_stamps_btn.visible = perks != null and not perks.owned().is_empty()
	var hint: String = str(objective_text.call())
	_objective.text = (Lang.t("Prossimo passo: ") + hint) if hint != "" else ""
	_objective.visible = hint != ""
	get_tree().paused = true
	Audio.play(&"page_open", null, -6.0)
	_resume.grab_focus.call_deferred()


func close() -> void:
	if not visible:
		return
	if _options.visible:
		_options.close()
	visible = false
	get_tree().paused = false
	Audio.play(&"page_close", null, -6.0)
	resumed.emit()


func _show_stamps() -> void:
	_box.visible = false
	_stamps.owned = perks.owned()
	_stamps.worn = perks.worn.duplicate()
	_stamps.slots = perks.slots()
	_stamps.refresh()
	_stamps.visible = true
	_stamps.focus_first.call_deferred()


func _hide_stamps() -> void:
	_stamps.visible = false
	_box.visible = true
	if visible:
		_stamps_btn.grab_focus.call_deferred()


func _show_trophies() -> void:
	_box.visible = false
	_trophies.refresh()
	_trophies.visible = true
	_trophies.focus_first.call_deferred()


func _hide_trophies() -> void:
	_trophies.visible = false
	_box.visible = true
	if visible:
		_trophies_btn.grab_focus.call_deferred()


func _show_options() -> void:
	_box.visible = false
	_options.visible = true
	_options.focus_first.call_deferred()


func _hide_options() -> void:
	_options.visible = false
	_box.visible = true
	if visible:
		_options_btn.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	var pressed := event.is_action_pressed("pause") or (visible and event.is_action_pressed("ui_cancel"))
	if not pressed or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if not visible:
		if bool(can_open.call()):
			open()
	elif _options.visible:
		_options.close()
	elif _stamps.visible:
		_hide_stamps()
	elif _trophies.visible:
		_hide_trophies()
	else:
		close()
