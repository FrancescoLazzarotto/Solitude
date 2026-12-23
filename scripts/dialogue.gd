extends CanvasLayer
## Finestra di dialogo: ferma il mondo, scrive una battuta alla volta con la "voce" del personaggio.
## Interagisci / attacca / invio: completa la riga, poi passa alla successiva. Esc salta tutto il dialogo.

signal finished

const CHARS_PER_SECOND := 48.0

var _name: Label
var _text: Label
var _next: Label
var _lines: Array = []
var _index := 0
var _shown := 0.0
var _voice := 1.0
var _syllable := 0.0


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
	_next = Label.new()
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next.modulate = Color(1, 1, 1, 0.55)
	box.add_child(_next)


func is_open() -> bool:
	return visible


func start(speaker: String, color: Color, lines: Array, voice := 1.0) -> void:
	if lines.is_empty() or visible or get_tree().paused:
		return
	_name.text = speaker
	_name.add_theme_color_override("font_color", color.lightened(0.25))
	_lines = lines
	_voice = voice
	_index = 0
	visible = true
	get_tree().paused = true
	_show_line()


func _show_line() -> void:
	_text.text = str(_lines[_index])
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
	if _writing():
		_line_done()
		return
	_index += 1
	if _index >= _lines.size():
		close()
	else:
		_show_line()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	finished.emit()


func _line_done() -> void:
	_text.visible_characters = -1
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
	if event.is_action_pressed("pause"):
		close()
	elif event.is_action_pressed("interact") or event.is_action_pressed("attack") or event.is_action_pressed("ui_accept") \
			or (event is InputEventScreenTouch and event.is_pressed()):
		advance()
	elif not (event.is_action("toggle_notebook") or event.is_action("toggle_map")):
		return
	get_viewport().set_input_as_handled()
