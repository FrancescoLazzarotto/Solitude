extends CanvasLayer
## Interfaccia di gioco: cuori, stamina, suggerimenti, messaggi e dissolvenza.

const Profile := preload("res://scripts/profile.gd")
const Lang := preload("res://scripts/lang.gd")
const Settings := preload("res://scripts/settings.gd")
const Bindings := preload("res://scripts/bindings.gd")

const EndingMap := preload("res://scripts/ending_map.gd")
const HudIcon := preload("res://scripts/hud_icon.gd")
const HEART_SIZE := 24.0
const STAMINA_PER_POINT := 2.2   ## pixel per punto di stamina massima
const BARS_WIDTH := 370.0        ## oltre comincia la barra dei guardiani

var _hearts: HBoxContainer
var _stamina_bg: ColorRect
var _stamina_fill: ColorRect
var _prompt: Label
var _toast: Label
var _toast_until_ms := 0
var _fade: ColorRect
var _toast_tween: Tween
var _zone: Label
var _zone_tween: Tween
var _max_hearts := 0
var _flasks: HBoxContainer
var _max_flasks := 0
var _tool: HBoxContainer
var _tool_icon: Control
var _tool_text: Label
var _help: Label
var _help_sig := ""
var _boss_root: Control
var _boss_fill: ColorRect
var _boss_label: Label
var _ending: Label
var _trophy_card: PanelContainer
var _trophy_text: Label
var _trophy_queue: Array = []


func _ready() -> void:
	layer = 5

	_hearts = HBoxContainer.new()
	_hearts.position = Vector2(16.0, 14.0)
	_hearts.add_theme_constant_override("separation", 6)
	add_child(_hearts)

	_stamina_bg = ColorRect.new()
	_stamina_bg.color = Color(0, 0, 0, 0.55)
	_stamina_bg.position = Vector2(16.0, 44.0)
	_stamina_bg.size = Vector2(220.0, 12.0)
	add_child(_stamina_bg)
	_stamina_fill = ColorRect.new()
	_stamina_fill.color = Color(0.35, 0.85, 0.45)
	_stamina_fill.position = Vector2(2.0, 2.0)
	_stamina_fill.size = Vector2(216.0, 8.0)
	_stamina_bg.add_child(_stamina_fill)

	_flasks = HBoxContainer.new()
	_flasks.position = Vector2(16.0, 64.0)
	_flasks.add_theme_constant_override("separation", 5)
	add_child(_flasks)

	_tool = HBoxContainer.new()
	_tool.position = Vector2(16.0, 94.0)
	_tool.add_theme_constant_override("separation", 7)
	_tool.visible = false
	add_child(_tool)
	_tool_icon = Control.new()
	_tool_icon.set_script(HudIcon)
	_tool_icon.custom_minimum_size = Vector2(24, 24)
	_tool.add_child(_tool_icon)
	_tool_text = Label.new()
	_tool_text.add_theme_font_size_override("font_size", 16)
	_tool_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_tool_text.add_theme_constant_override("outline_size", 6)
	_tool.add_child(_tool_text)

	var help := Label.new()
	_help = help
	help.text = help_text()
	help.anchor_top = 1.0      # ancorata in basso a sinistra: segue il bordo con qualunque proporzione di finestra
	help.anchor_bottom = 1.0
	help.offset_left = 16.0
	help.offset_top = -28.0
	help.offset_bottom = -4.0
	help.modulate = Color(1, 1, 1, 0.45)
	help.add_theme_font_size_override("font_size", 14)
	add_child(help)

	_prompt = Label.new()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt.offset_top = -120.0
	_prompt.offset_bottom = -80.0
	_prompt.add_theme_font_size_override("font_size", 22)
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_prompt.add_theme_constant_override("outline_size", 6)
	add_child(_prompt)

	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_toast.offset_left = 240.0
	_toast.offset_right = -240.0
	_toast.offset_top = 60.0
	_toast.offset_bottom = 160.0
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_toast.add_theme_constant_override("outline_size", 8)
	# Un velo scuro dietro al testo: leggibile anche sui pavimenti chiari.
	var veil := StyleBoxFlat.new()
	veil.bg_color = Color(0.03, 0.04, 0.08, 0.62)
	veil.set_corner_radius_all(10)
	veil.set_content_margin_all(12.0)
	_toast.add_theme_stylebox_override("normal", veil)
	_toast.modulate.a = 0.0
	add_child(_toast)

	# Titolo della stanza: grande, trasparente, compare e svanisce da solo (non e' un messaggio da leggere).
	_zone = Label.new()
	_zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_zone.offset_left = -300.0
	_zone.offset_right = 300.0
	_zone.offset_top = 196.0
	_zone.offset_bottom = 250.0
	_zone.add_theme_font_size_override("font_size", 34)
	_zone.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_zone.add_theme_constant_override("outline_size", 10)
	_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone.modulate.a = 0.0
	add_child(_zone)

	# Barra del boss: in alto al centro, nascosta finche' non serve.
	_boss_root = Control.new()
	_boss_root.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_root.offset_left = -240.0
	_boss_root.offset_right = 240.0
	_boss_root.offset_top = 16.0
	_boss_root.offset_bottom = 60.0
	_boss_root.visible = false
	add_child(_boss_root)
	_boss_label = Label.new()
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_boss_label.add_theme_font_size_override("font_size", 18)
	_boss_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_boss_label.add_theme_constant_override("outline_size", 6)
	_boss_root.add_child(_boss_label)
	var boss_bg := ColorRect.new()
	boss_bg.color = Color(0, 0, 0, 0.6)
	boss_bg.position = Vector2(0, 28)
	boss_bg.size = Vector2(480, 14)
	_boss_root.add_child(boss_bg)
	_boss_fill = ColorRect.new()
	_boss_fill.color = Color(0.85, 0.35, 0.25)
	_boss_fill.position = Vector2(2, 2)
	_boss_fill.size = Vector2(476, 10)
	boss_bg.add_child(_boss_fill)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)

	# Schermata finale: sopra la dissolvenza.
	_ending = Label.new()
	_ending.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ending.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ending.add_theme_font_size_override("font_size", 30)
	_ending.visible = false
	add_child(_ending)


func set_hp(current: int, maximum: int) -> void:
	if maximum != _max_hearts:
		_max_hearts = maximum
		for c in _hearts.get_children():
			c.get_parent().remove_child(c)   # subito: altrimenti per un frame le icone vecchie contano ancora e sfalsano i colori
			c.queue_free()
		for i in range(maximum):
			var r := Control.new()
			r.set_script(HudIcon)
			var side := minf(HEART_SIZE, BARS_WIDTH / maximum - _hearts.get_theme_constant("separation"))   # tanti cuori: piu' piccoli, sulla stessa riga
			r.custom_minimum_size = Vector2(side, side)
			_hearts.add_child(r)
	for i in range(_hearts.get_child_count()):
		_hearts.get_child(i).color = Color(0.9, 0.25, 0.3) if i < current else Color(0.25, 0.1, 0.12, 0.8)


func set_flasks(current: int, maximum: int) -> void:
	if maximum != _max_flasks:
		_max_flasks = maximum
		for c in _flasks.get_children():
			c.get_parent().remove_child(c)   # subito: altrimenti per un frame le icone vecchie contano ancora e sfalsano i colori
			c.queue_free()
		for i in range(maximum):
			var r := Control.new()
			r.set_script(HudIcon)
			r.kind = "flask"
			r.custom_minimum_size = Vector2(17, 22)
			_flasks.add_child(r)
	for i in range(_flasks.get_child_count()):
		_flasks.get_child(i).color = Color(0.35, 0.9, 0.75) if i < current else Color(0.1, 0.25, 0.22, 0.8)


## Strumento in mano ("" = nessuno). Le bombe mostrano quante ne restano.
func set_tool(id: String, count: int) -> void:
	_tool.visible = id != ""
	if id == "":
		return
	_tool_icon.kind = {"bombs": "bomb", "decoy": "decoy"}.get(id, "hook")
	_tool_icon.color = {"bombs": Color(1.0, 0.55, 0.25), "decoy": Color(0.95, 0.92, 0.84)}.get(id, Color(0.5, 1.0, 0.75))
	_tool_icon.modulate.a = 0.4 if id != "hook" and count <= 0 else 1.0
	_tool_icon.queue_redraw()
	match id:
		"bombs": _tool_text.text = "×%d" % count
		"decoy": _tool_text.text = Lang.t("Sagoma") + (" ×%d" % count if count > 1 else "")
		_: _tool_text.text = Lang.t("Rampino")


func set_stamina(current: float, maximum: float) -> void:
	var width := minf(maximum * STAMINA_PER_POINT, BARS_WIDTH)
	_stamina_bg.size.x = width
	_stamina_fill.size.x = (width - 4.0) * clampf(current / maximum, 0.0, 1.0)
	_stamina_fill.color = Color(0.35, 0.85, 0.45) if current > 18.0 else Color(0.9, 0.7, 0.3)


## La riga dei comandi con i tasti attuali (cambiano dalle Opzioni).
static func help_text() -> String:
	var l := func(a: String, fallback: String) -> String:
		var s := Bindings.current_label(a)
		return s if s != "" else fallback
	return Lang.t("WASD muovi  ·  %s / click attacca  ·  %s rotola  ·  %s para  ·  %s cura  ·  %s strumento  ·  %s interagisci  ·  %s taccuino  ·  %s mappa  ·  Esc pausa") % [
		l.call("attack", "J"), l.call("roll", Lang.t("Spazio")), l.call("parry", "K"), l.call("heal", "Q"), l.call("tool", "F"), l.call("interact", "E"), l.call("toggle_notebook", "Tab"), l.call("toggle_map", "M")]


const HELP_SECONDS := 40.0   ## poi la riga dei comandi svanisce (resta nella pausa, Opzioni > Comandi)
var _help_t := 0.0

func _process(delta: float) -> void:
	if _help_t < HELP_SECONDS + 2.0:
		_help_t += delta
		_help.modulate.a = clampf((HELP_SECONDS + 2.0 - _help_t) / 2.0, 0.0, 1.0)
	var sig := str(Settings.get_value("bindings")) + TranslationServer.get_locale()
	if sig != _help_sig:
		_help_sig = sig
		_help_t = 0.0
		_help.text = help_text()


func set_help_visible(on: bool) -> void:
	_help.visible = on


func set_boss(title: String, ratio: float) -> void:
	_boss_root.visible = true
	_boss_label.text = title
	_boss_fill.size.x = 476.0 * clampf(ratio, 0.0, 1.0)


func hide_boss() -> void:
	_boss_root.visible = false


## Il testo finale. Con `map` (la mappa del gioco) la schermata si divide: a sinistra la mappa che si ridisegna, a destra le parole.
func show_ending(text: String, map: Node = null, blank := Rect2(), choice := "") -> void:
	_ending.text = text
	_ending.visible = true
	_ending.modulate.a = 0.0
	create_tween().tween_property(_ending, "modulate:a", 1.0, 2.5)
	if map == null or map.cols == 0:
		return
	var em := EndingMap.new()
	add_child(em)
	move_child(em, _ending.get_index())
	em.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	em.setup(map, blank, choice)
	_ending.anchor_left = 0.5
	_ending.offset_right = -36.0
	_ending.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fit_ending(22)


## Il testo piu' lungo (tutto trovato, tutti aiutati) deve stare nello schermo: si stringe il carattere finche' ci sta.
func _fit_ending(fs: int) -> void:
	var view := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var w := view.x * 0.5 - 36.0
	var h := view.y - 40.0
	var font := _ending.get_theme_font("font")
	while fs > 13 and font.get_multiline_string_size(_ending.text, HORIZONTAL_ALIGNMENT_CENTER, w, fs).y + _ending.text.count("\n") * 4.0 > h:
		fs -= 1
	_ending.add_theme_font_size_override("font_size", fs)


## Un obiettivo raggiunto: un cartellino in alto a destra, uno alla volta.
func show_trophies(ids: Array) -> void:
	_trophy_queue.append_array(ids)
	if _trophy_card == null:
		_trophy_card = PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.08, 0.13, 0.94)
		sb.border_color = Color(0.91, 0.77, 0.42)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(12)
		_trophy_card.add_theme_stylebox_override("panel", sb)
		_trophy_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_trophy_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_trophy_card.offset_right = -18.0
		_trophy_card.offset_top = 70.0
		_trophy_text = Label.new()
		_trophy_text.add_theme_font_size_override("font_size", 17)
		_trophy_card.add_child(_trophy_text)
		_trophy_card.visible = false
		add_child(_trophy_card)
	if not _trophy_card.visible:
		_next_trophy()


func _next_trophy() -> void:
	_trophy_card.visible = not _trophy_queue.is_empty()
	if _trophy_queue.is_empty():
		return
	_trophy_text.text = Lang.t("Obiettivo raggiunto") + "\n" + Lang.t(Profile.title(_trophy_queue.pop_front()))
	_trophy_card.modulate.a = 0.0
	Audio.play(&"charged", null, -8.0)
	var tw := _trophy_card.create_tween()
	tw.tween_property(_trophy_card, "modulate:a", 1.0, 0.35)
	tw.tween_interval(3.2)
	tw.tween_property(_trophy_card, "modulate:a", 0.0, 0.5)
	tw.tween_callback(_next_trophy)


func set_prompt(text: String) -> void:
	_prompt.text = text


## Vero finche' un messaggio e' ancora a schermo (serve ai suggerimenti, che non devono coprirne un altro).
func toast_active() -> bool:
	return Time.get_ticks_msec() < _toast_until_ms


## Titolo di una stanza: sale piano, resta un po', svanisce. Un nuovo titolo sostituisce il precedente.
func show_zone(title: String) -> void:
	_zone.text = title
	if _zone_tween != null and _zone_tween.is_valid():
		_zone_tween.kill()
	_zone.modulate.a = 0.0
	_zone_tween = create_tween()
	_zone_tween.tween_property(_zone, "modulate:a", 0.9, 0.7)
	_zone_tween.tween_interval(2.0)
	_zone_tween.tween_property(_zone, "modulate:a", 0.0, 1.2)


func toast(text: String, duration := 4.0) -> void:
	_toast_until_ms = Time.get_ticks_msec() + int((duration + 0.8) * 1000.0)
	_toast.text = text
	_toast.offset_bottom = _toast.offset_top   # l'altezza la decide il testo
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.8)


## Parte dal nero e si schiarisce: copre il primo caricamento (shader, rendering audio in background).
func fade_in_from_black(hold: float, duration: float) -> void:
	_fade.color.a = 1.0
	var tw := create_tween()
	tw.tween_interval(hold)
	tw.tween_property(_fade, "color:a", 0.0, duration)


func fade(to_alpha: float, time: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", to_alpha, time)
	await tw.finished
