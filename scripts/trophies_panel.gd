extends VBoxContainer
## Elenco degli obiettivi (menu iniziale e pausa). In partita, sopra, le statistiche della partita in corso (`stats`).

signal closed

const Profile := preload("res://scripts/profile.gd")
const Lang := preload("res://scripts/lang.gd")

var stats := Callable()   ## () -> String
var list: RichTextLabel
var back: Button
var _title: Label


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	custom_minimum_size = Vector2(560, 0)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 30)
	add_child(_title)
	list = RichTextLabel.new()
	list.bbcode_enabled = true
	list.custom_minimum_size = Vector2(0, 380)
	list.focus_mode = Control.FOCUS_ALL   # le frecce scorrono l'elenco
	add_child(list)
	back = Button.new()
	back.text = "Indietro"
	back.custom_minimum_size = Vector2(0, 44)
	back.pressed.connect(func() -> void: closed.emit())
	add_child(back)
	refresh()


func focus_first() -> void:
	back.grab_focus()


func refresh() -> void:
	var got: Dictionary = Profile.open()["trophies"]
	_title.text = Lang.t("Obiettivi") + "  %d/%d" % [got.size(), Profile.TROPHIES.size()]
	var out := ""
	if stats.is_valid():
		out += "[color=#e8c46a][b]%s[/b][/color]\n%s\n\n" % [Lang.t("Questa partita"), str(stats.call())]
	for pass_got: bool in [true, false]:
		for t: Array in Profile.TROPHIES:
			if got.has(t[0]) != pass_got:
				continue
			if pass_got:
				out += "[color=#e8c46a]✓[/color] [b]%s[/b]\n    [color=#b8c4cc]%s[/color]\n" % [Lang.t(t[1]), Lang.t(t[2])]
			elif t[3]:
				out += "[color=#7d8790]•  %s[/color]\n" % Lang.t("Segreto")
			else:
				out += "[color=#9aa4ad]•  %s\n    %s[/color]\n" % [Lang.t(t[1]), Lang.t(t[2])]
	list.text = out
