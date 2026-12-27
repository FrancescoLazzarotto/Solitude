extends VBoxContainer
## Pannello delle opzioni (volumi + schermo intero), usato dal menu iniziale e dal menu di pausa.
## Le modifiche si applicano subito e si salvano alla chiusura. Navigabile da tastiera e da pad.

signal closed

const Settings := preload("res://scripts/settings.gd")
const Bindings := preload("res://scripts/bindings.gd")
const Lang := preload("res://scripts/lang.gd")

const ROWS := [
	["master", "Volume generale"],
	["music", "Musica"],
	["sfx", "Effetti"],
	["shake", "Scuotimento"],
]

var sliders: Dictionary = {}
var fullscreen: CheckButton
var difficulty_btn: Button
var quality_btn: Button
var language_btn: Button
var vignette: CheckButton
var controls_btn: Button
var controls_box: VBoxContainer
var key_buttons: Dictionary = {}     # azione -> Button
var capturing := ""                  # azione in attesa di un tasto ("" = nessuna)
var _main_nodes: Array = []
var _keys_hint: Label
var back: Button
var _labels: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("separation", 9)
	custom_minimum_size = Vector2(360, 0)
	var title := Label.new()
	title.text = "Opzioni"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	add_child(title)
	for row: Array in ROWS:
		var key: String = row[0]
		var line := HBoxContainer.new()
		add_child(line)
		var name_label := Label.new()
		name_label.text = row[1]
		name_label.custom_minimum_size = Vector2(130, 0)
		line.add_child(name_label)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 100.0
		slider.step = 5.0
		slider.value = float(Settings.get_value(key)) * 100.0
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size = Vector2(150, 30)
		slider.value_changed.connect(_on_slider.bind(key))
		line.add_child(slider)
		var pct := Label.new()
		pct.custom_minimum_size = Vector2(46, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pct.text = "%d%%" % int(slider.value)
		line.add_child(pct)
		sliders[key] = slider
		_labels[key] = pct
	language_btn = Button.new()
	language_btn.custom_minimum_size = Vector2(0, 36)
	language_btn.pressed.connect(_cycle_language)
	add_child(language_btn)
	_update_language_text()
	fullscreen = CheckButton.new()
	fullscreen.text = "Schermo intero"
	fullscreen.button_pressed = bool(Settings.get_value("fullscreen"))
	fullscreen.toggled.connect(func(on: bool) -> void: Settings.set_value("fullscreen", on))
	add_child(fullscreen)
	vignette = CheckButton.new()
	vignette.text = "Vignettatura (bordi scuri)"
	vignette.button_pressed = bool(Settings.get_value("vignette"))
	vignette.toggled.connect(func(on: bool) -> void: Settings.set_value("vignette", on))
	add_child(vignette)
	quality_btn = Button.new()
	quality_btn.custom_minimum_size = Vector2(0, 36)
	quality_btn.pressed.connect(func() -> void:
		var i := Settings.QUALITIES.find(str(Settings.get_value("quality")))
		Settings.set_value("quality", Settings.QUALITIES[(i + 1) % Settings.QUALITIES.size()])
		_update_quality_text())
	add_child(quality_btn)
	_update_quality_text()
	difficulty_btn = Button.new()
	difficulty_btn.custom_minimum_size = Vector2(0, 40)
	difficulty_btn.pressed.connect(_cycle_difficulty)
	add_child(difficulty_btn)
	_update_difficulty_text()
	var note := Label.new()
	note.text = "Facile: colpi da 1 cuore al massimo, nemici più fragili.\nDifficile: nemici più resistenti. Si applica ai nemici al prossimo riposo."
	note.modulate = Color(1, 1, 1, 0.55)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(note)
	controls_btn = Button.new()
	controls_btn.text = "Comandi (tastiera)…"
	controls_btn.custom_minimum_size = Vector2(0, 40)
	controls_btn.pressed.connect(func() -> void: _show_controls(true))
	add_child(controls_btn)
	back = Button.new()
	back.text = "Indietro"
	back.custom_minimum_size = Vector2(0, 44)
	back.pressed.connect(close)
	add_child(back)
	_main_nodes = get_children()
	_build_controls()


func focus_first() -> void:
	(sliders["master"] as Control).grab_focus()


# ---------------------------------------------------------------------------
# Comandi (tasti personalizzabili)
# ---------------------------------------------------------------------------

func _build_controls() -> void:
	controls_box = VBoxContainer.new()
	controls_box.add_theme_constant_override("separation", 10)
	controls_box.visible = false
	add_child(controls_box)
	var title := Label.new()
	title.text = "Comandi"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	controls_box.add_child(title)
	for a: Array in Bindings.ACTIONS:
		var id: String = a[0]
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 36)
		b.pressed.connect(_start_capture.bind(id))
		controls_box.add_child(b)
		key_buttons[id] = b
	_keys_hint = Label.new()
	_keys_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keys_hint.modulate = Color(1, 0.8, 0.5, 0.9)
	_keys_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_box.add_child(_keys_hint)
	var reset := Button.new()
	reset.text = "Ripristina i predefiniti"
	reset.custom_minimum_size = Vector2(0, 36)
	reset.pressed.connect(func() -> void:
		capturing = ""
		Settings.set_value("bindings", {})
		_refresh_keys("Tasti ripristinati."))
	controls_box.add_child(reset)
	var done := Button.new()
	done.text = "Indietro"
	done.custom_minimum_size = Vector2(0, 44)
	done.pressed.connect(func() -> void: _show_controls(false))
	controls_box.add_child(done)
	_refresh_keys("")


func _show_controls(on: bool) -> void:
	capturing = ""
	for n: Node in _main_nodes:
		(n as CanvasItem).visible = not on
	controls_box.visible = on
	if on:
		_refresh_keys("Scegli un comando e premi il nuovo tasto. Movimento e Esc non si cambiano.")
		(key_buttons[Bindings.ACTIONS[0][0]] as Control).grab_focus()
	else:
		controls_btn.grab_focus()


func _refresh_keys(message: String) -> void:
	var map: Dictionary = Settings.get_value("bindings")
	for a: Array in Bindings.ACTIONS:
		var id: String = a[0]
		var b: Button = key_buttons[id]
		b.text = "%s:  %s" % [Lang.t(a[1]), Lang.t("… premi un tasto (Esc annulla)") if capturing == id else Bindings.label(Bindings.key_of(map, id))]
	_keys_hint.text = message


func _start_capture(id: String) -> void:
	capturing = id
	_refresh_keys("")


## Riceve il tasto premuto mentre si sta scegliendo un comando.
func capture_key(event: InputEventKey) -> void:
	var code := int(event.physical_keycode)
	var id := capturing
	if code == KEY_ESCAPE:
		capturing = ""
		_refresh_keys("Annullato.")
		return
	if not Bindings.is_valid_key(code):
		_refresh_keys("Quel tasto è riservato (movimento o pausa): ne serve un altro.")
		return
	var old: Dictionary = Settings.get_value("bindings")
	var other := ""
	for o: String in Bindings.action_ids():
		if o != id and Bindings.key_of(old, o) == code:
			other = o
	Settings.set_value("bindings", Bindings.assign(old, id, code))
	capturing = ""
	_refresh_keys("Fatto." if other == "" else "Scambiato con un altro comando.")


func _input(event: InputEvent) -> void:
	if capturing != "" and event is InputEventKey and event.pressed and not event.is_echo():
		capture_key(event)
		get_viewport().set_input_as_handled()


func _cycle_difficulty() -> void:
	var i := Settings.DIFFICULTIES.find(Settings.difficulty())
	Settings.set_value("difficulty", Settings.DIFFICULTIES[(i + 1) % Settings.DIFFICULTIES.size()])
	_update_difficulty_text()


func _cycle_language() -> void:
	var i := Lang.LANGS.find(str(Settings.get_value("language")))
	Settings.set_value("language", Lang.LANGS[(i + 1) % Lang.LANGS.size()])
	_update_language_text()
	_update_quality_text()
	_update_difficulty_text()


## "Language" resta leggibile anche a chi ha aperto il gioco nella lingua sbagliata.
func _update_language_text() -> void:
	language_btn.text = "Lingua / Language: " + Lang.t(Lang.NAMES[Settings.get_value("language")])


func _update_quality_text() -> void:
	quality_btn.text = Lang.t("Qualità grafica: ") + Lang.t(Settings.QUALITY_NAMES[Settings.get_value("quality")])


func _update_difficulty_text() -> void:
	difficulty_btn.text = Lang.t("Difficoltà: ") + Lang.t(Settings.DIFFICULTY_NAMES[Settings.difficulty()])


func _on_slider(value: float, key: String) -> void:
	Settings.set_value(key, value / 100.0)
	(_labels[key] as Label).text = "%d%%" % int(value)


func close() -> void:
	Settings.save_settings()
	closed.emit()
