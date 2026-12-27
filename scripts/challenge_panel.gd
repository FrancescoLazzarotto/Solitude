extends VBoxContainer
## La sfida dal menu: i guardiani gia' battuti in una partita si possono riaffrontare; battuti tutti, anche in fila.

signal closed
signal play(foes: Array)

const Profile := preload("res://scripts/profile.gd")
const Lang := preload("res://scripts/lang.gd")

var names: Dictionary = {}   ## guardiano -> nome
var buttons: Dictionary = {}
var all_btn: Button
var back: Button


static func clock(secs: float) -> String:
	var t := int(secs)
	return "%d:%02d" % [t / 60, t % 60]


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	custom_minimum_size = Vector2(560, 0)
	var title := Label.new()
	title.text = "La sfida dei guardiani"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	add_child(title)
	all_btn = _button(self, func() -> void: play.emit(Profile.BOSSES.duplicate()))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	add_child(grid)
	for k: String in Profile.BOSSES:
		var b := _button(grid, func() -> void: play.emit([k]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons[k] = b
	var note := Label.new()
	note.text = "Stesso equipaggiamento per tutti: dieci cuori, quattro fiaschette, rampino e bombe. Le partite salvate non cambiano."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.modulate = Color(1, 1, 1, 0.55)
	add_child(note)
	back = _button(self, func() -> void: closed.emit())
	back.text = "Indietro"
	refresh()


func _button(parent: Node, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 36)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func refresh() -> void:
	var beaten: Dictionary = Profile.open()["bosses"]
	var times: Dictionary = Profile.open()["times"]
	for k: String in buttons:
		var b: Button = buttons[k]
		b.disabled = not beaten.has(k)
		b.text = "???" if b.disabled else Lang.t(names.get(k, k)) + ("   %s" % clock(times[k]) if times.has(k) else "")
	all_btn.disabled = beaten.size() < Profile.BOSSES.size()
	all_btn.text = Lang.t("Tutti e dodici, in fila")
	if times.has("all"):
		all_btn.text += "   %s" % clock(times["all"])
	elif all_btn.disabled:
		all_btn.text += "   (%d/%d)" % [beaten.size(), Profile.BOSSES.size()]


func focus_first() -> void:
	if not all_btn.disabled:
		all_btn.grab_focus()
		return
	for b: Button in buttons.values():
		if not b.disabled:
			b.grab_focus()
			return
	back.grab_focus()
