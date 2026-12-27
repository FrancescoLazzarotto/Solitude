extends VBoxContainer
## I tre posti per le partite: si continua, si comincia in uno vuoto, si libera uno occupato (con conferma),
## e da una partita finita si riparte con la Partita+. Usato dal menu iniziale.

signal closed
signal play(slot: int, new_game: bool)

const SaveGame := preload("res://scripts/save_game.gd")
const Lang := preload("res://scripts/lang.gd")

var info: Callable = Callable()   ## (salvataggio: Dictionary) -> String, la riga che riassume una partita
var rows: Array = []              ## per ogni posto: {main, plus, erase}
var back: Button
var _hint: Label
var _armed: Button                ## il pulsante che aspetta la seconda pressione


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	custom_minimum_size = Vector2(560, 0)
	var title := Label.new()
	title.text = "Partite salvate"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	add_child(title)
	for i in range(1, SaveGame.SLOTS + 1):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		add_child(line)
		var main := _button(line, _on_main.bind(i))
		main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		main.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var plus := _button(line, _on_plus.bind(i))
		var erase := _button(line, _on_erase.bind(i))
		rows.append({"main": main, "plus": plus, "erase": erase})
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(0, 48)
	_hint.modulate = Color(1, 0.8, 0.5, 0.9)
	add_child(_hint)
	back = _button(self, func() -> void: closed.emit())
	back.text = "Indietro"
	refresh()


func _button(parent: Node, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 46)
	b.pressed.connect(cb)
	b.focus_exited.connect(func() -> void:
		if _armed == b:
			_disarm())
	parent.add_child(b)
	return b


## Rilegge i tre posti. `message` spiega perche' si e' arrivati qui (per esempio: sono tutti occupati).
func refresh(message := "") -> void:
	_armed = null
	_hint.text = message
	for i in range(1, SaveGame.SLOTS + 1):
		var r: Dictionary = rows[i - 1]
		var d := SaveGame.read(i)
		var full := not d.is_empty()
		(r["main"] as Button).text = "%d   %s" % [i, str(info.call(d)) if full and info.is_valid() else Lang.t("Vuoto: comincia una partita")]
		(r["erase"] as Button).text = "Elimina"
		(r["erase"] as Button).visible = full
		(r["plus"] as Button).text = "Partita+"
		(r["plus"] as Button).visible = full and SaveGame.finished(d)


func focus_first() -> void:
	(rows[0]["main"] as Control).grab_focus()


## Prima pressione: chiede conferma. Seconda: vero.
func _confirmed(b: Button, question: String) -> bool:
	if _armed == b:
		_armed = null
		return true
	_disarm()
	_armed = b
	b.text = "Sicuro?"
	_hint.text = question
	return false


func _disarm() -> void:
	if _armed != null:
		refresh()


func _on_main(i: int) -> void:
	_disarm()
	play.emit(i, SaveGame.read(i).is_empty())


func _on_erase(i: int) -> void:
	if _confirmed(rows[i - 1]["erase"], "Premi ancora per eliminare questa partita. Non si torna indietro."):
		SaveGame.delete(i)
		refresh("Posto liberato.")
		(rows[i - 1]["main"] as Control).grab_focus()


func _on_plus(i: int) -> void:
	if _confirmed(rows[i - 1]["plus"], "Si ricomincia da capo in questo posto con metà dei potenziamenti trovati e nemici più duri. Premi ancora."):
		SaveGame.begin_plus(i)
		play.emit(i, false)
