extends CanvasLayer
## Finestra di dialogo: ferma il mondo, scrive una battuta alla volta con la "voce" del personaggio.
## Interagisci / attacca / invio: completa la riga, poi passa alla successiva. Esc salta tutto il dialogo.

signal finished
signal chosen(index: int)   ## scelta finale: 0 = la prima voce

const Lang := preload("res://scripts/lang.gd")
const CHARS_PER_SECOND := 48.0

var _name: Label
var _text: Label
var _next: Label
var _lines: Array = []
var _index := 0
var _shown := 0.0
var _voice := 1.0
var _syllable := 0.0
var _choices: Array = []
var _choice_box: VBoxContainer
var _choice_labels: Array[Label] = []
var _selected := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 9
	visible = false
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.06, 0.11, 0.93)
	st.border_color = Color(0.75, 0.68, 0.5, 0.7)
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", st)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -400.0
	panel.offset_right = 400.0
	panel.offset_top = -206.0
	panel.offset_bottom = -46.0
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 20)
	box.add_child(_name)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("font_size", 21)
	box.add_child(_text)
	_choice_box = VBoxContainer.new()
	_choice_box.add_theme_constant_override("separation", 6)
	_choice_box.visible = false
	box.add_child(_choice_box)
	_next = Label.new()
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next.modulate = Color(1, 1, 1, 0.55)
	box.add_child(_next)


func is_open() -> bool:
	return visible


func start(speaker: String, color: Color, lines: Array, voice := 1.0, choices: Array = []) -> void:
	if lines.is_empty() or visible or get_tree().paused:
		return
	_name.text = Lang.t(speaker)
	_name.add_theme_color_override("font_color", color.lightened(0.25))
	_lines = lines
	_voice = voice
	_index = 0
	_choices = choices
	_choice_box.visible = false
	_name.visible = speaker != ""
	visible = true
	get_tree().paused = true
	_show_line()


func _show_line() -> void:
	_text.text = Lang.t(str(_lines[_index]))
	_text.visible_characters = 0
	_shown = 0.0
	_syllable = 0.0
	_next.text = " "


func _writing() -> bool:
	return _text.visible_characters >= 0


## Completa la riga se si sta ancora scrivendo, altrimenti va avanti (e alla fine chiude).
func advance() -> void:
	if not visible:
		return
	if choosing():
		choose(_selected)
		return
	if _writing():
		_line_done()
		return
	_index += 1
	if _index >= _lines.size():
		close()
	else:
		_show_line()


func choosing() -> bool:
	return visible and _choice_box.visible


func _show_choices() -> void:
	for l in _choice_labels:
		_choice_box.remove_child(l)
		l.queue_free()
	_choice_labels = []
	for i in range(_choices.size()):
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 20)
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				choose(i))
		l.mouse_entered.connect(_select.bind(i))
		_choice_box.add_child(l)
		_choice_labels.append(l)
	_choice_box.visible = true
	_next.text = " "
	_select(0)


func _select(i: int) -> void:
	_selected = posmod(i, _choices.size())
	for k in range(_choice_labels.size()):
		var on := k == _selected
		_choice_labels[k].text = ("▸  " if on else "    ") + Lang.t(str(_choices[k]))
		_choice_labels[k].modulate = Color(1.0, 0.9, 0.6) if on else Color(1, 1, 1, 0.6)


func choose(i: int) -> void:
	if not choosing():
		return
	_choice_box.visible = false
	_choices = []
	close()
	chosen.emit(i)


func close() -> void:
	if not visible or choosing():
		return   # davanti a una scelta non si puo' uscire senza scegliere
	visible = false
	get_tree().paused = false
	finished.emit()


func _line_done() -> void:
	_text.visible_characters = -1
	if _index == _lines.size() - 1 and not _choices.is_empty():
		_show_choices()
		return
	_next.text = "avanti  ▸" if _index < _lines.size() - 1 else "fine  ■"


func _process(delta: float) -> void:
	if not visible or not _writing():
		return
	_shown += delta * CHARS_PER_SECOND
	_text.visible_characters = mini(int(_shown), _text.text.length())
	_syllable -= delta
	if _syllable <= 0.0:
		_syllable = 0.085
		Audio.play(&"talk", null, -8.0, _voice * randf_range(0.9, 1.12))
	if _shown >= _text.text.length():
		_line_done()


func _input(event: InputEvent) -> void:
	if not visible or event is InputEventMouseMotion:
		return
	if choosing():
		if event is InputEventMouse or event is InputEventScreenTouch:
			return   # il clic lo prendono le voci
		if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
			_select(_selected + 1)
		elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
			_select(_selected - 1)
		elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			advance()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		if _choices.is_empty():
			close()
		else:   # la scena finale si puo' saltare solo fino alla scelta
			_index = _lines.size() - 1
			_show_line()
			_line_done()
	elif event.is_action_pressed("interact") or event.is_action_pressed("attack") or event.is_action_pressed("ui_accept") \
			or (event is InputEventScreenTouch and event.is_pressed()):
		advance()
	elif not (event.is_action("toggle_notebook") or event.is_action("toggle_map")):
		return
	get_viewport().set_input_as_handled()
