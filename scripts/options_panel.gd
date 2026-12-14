extends VBoxContainer
## Pannello delle opzioni (volumi + schermo intero), usato dal menu iniziale e dal menu di pausa.
## Le modifiche si applicano subito e si salvano alla chiusura. Navigabile da tastiera e da pad.

signal closed

const Settings := preload("res://scripts/settings.gd")

const ROWS := [
	["master", "Volume generale"],
	["music", "Musica"],
	["sfx", "Effetti"],
	["shake", "Scuotimento"],
]

var sliders: Dictionary = {}
var fullscreen: CheckButton
var difficulty_btn: Button
var vignette: CheckButton
var back: Button
var _labels: Dictionary = {}


func _ready() -> void:
	add_theme_constant_override("separation", 12)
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
	back = Button.new()
	back.text = "Indietro"
	back.custom_minimum_size = Vector2(0, 44)
	back.pressed.connect(close)
	add_child(back)


func focus_first() -> void:
	(sliders["master"] as Control).grab_focus()


func _cycle_difficulty() -> void:
	var i := Settings.DIFFICULTIES.find(Settings.difficulty())
	Settings.set_value("difficulty", Settings.DIFFICULTIES[(i + 1) % Settings.DIFFICULTIES.size()])
	_update_difficulty_text()


func _update_difficulty_text() -> void:
	difficulty_btn.text = "Difficoltà: " + str(Settings.DIFFICULTY_NAMES[Settings.difficulty()])


func _on_slider(value: float, key: String) -> void:
	Settings.set_value(key, value / 100.0)
	(_labels[key] as Label).text = "%d%%" % int(value)


func close() -> void:
	Settings.save_settings()
	closed.emit()
