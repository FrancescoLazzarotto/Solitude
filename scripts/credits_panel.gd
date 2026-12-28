extends VBoxContainer
## Riconoscimenti e licenze. Le licenze del motore vengono dal motore stesso (Engine.get_license_text), quindi restano giuste
## anche cambiando versione; quelle delle librerie Rust sono elencate qui.

signal closed

const Paths := preload("res://scripts/paths.gd")
const Lang := preload("res://scripts/lang.gd")
const RUST := [
	["godot-rust (gdext)", "Mozilla Public License 2.0", "https://github.com/godot-rust/gdext"],
	["serde, serde_json", "MIT / Apache 2.0", "https://serde.rs"],
]

var text: RichTextLabel
var back: Button


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "")) + (" · demo" if Paths.is_demo() else "")


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	custom_minimum_size = Vector2(560, 0)
	var title := Label.new()
	title.text = "Crediti"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	add_child(title)
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.custom_minimum_size = Vector2(0, 360)
	text.focus_mode = Control.FOCUS_ALL   # le frecce scorrono il testo
	add_child(text)
	back = Button.new()
	back.text = "Indietro"
	back.custom_minimum_size = Vector2(0, 44)
	back.pressed.connect(func() -> void: closed.emit())
	add_child(back)
	refresh()


func focus_first() -> void:
	back.grab_focus()


func refresh() -> void:
	text.text = body()


static func body() -> String:
	var out := "[center][font_size=24]%s[/font_size]\n%s %s\n\n" % [Lang.t("Il Cartografo"), Lang.t("Versione"), version()]
	out += "%s\n\n" % Lang.t("Storia, livelli, modelli, suoni e musiche sono stati fatti per questo gioco:\ntutto quello che si vede e si sente nasce dal codice, senza immagini né registrazioni.")
	out += "%s\n\n[/center]" % Lang.t("Grazie a chi disegna mappe sbagliate, e a chi torna a controllare.")
	out += "[b]%s[/b]\nGodot Engine %s\n%s\n\n" % [Lang.t("Fatto con"), str(Engine.get_version_info()["string"]).get_slice("-", 0), "https://godotengine.org"]
	for r: Array in RUST:
		out += "%s\n%s  ·  %s\n\n" % r
	out += "[b]%s[/b]\n[font_size=12]%s\n" % [Lang.t("Licenza di Godot Engine"), Engine.get_license_text().replace("[", "[lb]")]
	out += "\n[b]%s[/b]\n" % Lang.t("Componenti usati dal motore")
	for c: Dictionary in Engine.get_copyright_info():
		var who: Array = []
		var lic := ""
		for p: Dictionary in c["parts"]:
			for w: String in p["copyright"]:
				if w not in who:
					who.append(w)
			lic = str(p["license"])
		out += "%s (%s): © %s\n" % [str(c["name"]), lic, ", ".join(who).replace("[", "[lb]")]
	return out + "[/font_size]"
