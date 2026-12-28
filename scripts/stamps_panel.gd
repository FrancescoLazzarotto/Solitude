extends VBoxContainer
## I timbri, nel menu di pausa: si scelgono quelli da portare addosso.

signal closed
signal changed(worn: Array)

const Lang := preload("res://scripts/lang.gd")
const Stamps := preload("res://scripts/stamps.gd")

var owned: Array[String] = []
var worn: Array[String] = []
var slots := 2
var back: Button
var list: VBoxContainer
var _title: Label
var _what: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	custom_minimum_size = Vector2(620, 0)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 30)
	add_child(_title)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	add_child(list)
	_what = Label.new()
	_what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_what.custom_minimum_size = Vector2(620, 54)
	_what.add_theme_color_override("font_color", Color(0.78, 0.86, 0.9))
	add_child(_what)
	back = Button.new()
	back.text = "Indietro"
	back.custom_minimum_size = Vector2(0, 42)
	back.pressed.connect(func() -> void: closed.emit())
	add_child(back)


func focus_first() -> void:
	for b: Node in list.get_children():
		if not b.is_queued_for_deletion() and not (b as Button).disabled:
			(b as Button).grab_focus()
			return
	back.grab_focus()


func refresh() -> void:
	_title.text = Lang.t("Timbri addosso: %d su %d") % [worn.size(), slots]
	for c: Node in list.get_children():
		list.remove_child(c)
		c.queue_free()
	_what.text = Lang.t("Ne troverai nei forzieri e sotto terra. Cambiano il modo di combattere: provane più di uno.")
	for s: Array in Stamps.ALL:
		var b := Button.new()
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size = Vector2(0, 32)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var id := str(s[0])
		if id in owned:
			b.text = ("  ◆  " if id in worn else "  ◇  ") + Lang.t(str(s[1]))
			b.add_theme_color_override("font_color", s[4] if id in worn else Color(0.75, 0.8, 0.85))
			b.pressed.connect(toggle.bind(id))
			var tell := func() -> void: _what.text = Lang.t(str(s[2]))
			b.focus_entered.connect(tell)
			b.mouse_entered.connect(tell)
		else:
			b.text = "  ·   ?"
			b.disabled = true
			b.focus_mode = Control.FOCUS_NONE
		list.add_child(b)


## Mette o toglie un timbro. A posti pieni esce il piu' vecchio.
func toggle(id: String) -> void:
	if id not in owned:
		return
	if id in worn:
		worn.erase(id)
	else:
		worn.append(id)
		while worn.size() > slots:
			worn.pop_front()
	Audio.play(&"blip", null, -8.0)
	changed.emit(worn)
	var at := 0
	for i in range(Stamps.ALL.size()):
		if Stamps.ALL[i][0] == id:
			at = i
	refresh()
	(list.get_child(at) as Button).grab_focus()
