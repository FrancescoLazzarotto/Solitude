extends Control
## Controlli touch: stick virtuale a sinistra (appare dove tocchi) e pulsanti a destra. Multitocco (si cammina e si
## colpisce insieme). Genera gli stessi InputEventAction dei tasti: il resto del gioco non sa nulla del touch.
## Compare solo su dispositivi mobili (o con `--carto-touch`): su un portatile con schermo touch il mouse e la
## tastiera restano i controlli, senza overlay.

const Lang := preload("res://scripts/lang.gd")
const STICK_RADIUS := 90.0
const DEADZONE := 0.2
const MOVE_ACTIONS := {"right": &"move_right", "left": &"move_left", "down": &"move_down", "up": &"move_up"}

## Pulsanti: azione, etichetta, distanza dal bordo destro, dal bordo basso, raggio.
const BUTTONS := [
	{"action": &"attack", "label": "Colpo", "dx": 120.0, "dy": 130.0, "r": 58.0},
	{"action": &"roll", "label": "Rotola", "dx": 250.0, "dy": 80.0, "r": 46.0},
	{"action": &"interact", "label": "Usa", "dx": 230.0, "dy": 215.0, "r": 42.0},
	{"action": &"heal", "label": "Cura", "dx": 90.0, "dy": 275.0, "r": 38.0},
	{"action": &"parry", "label": "Para", "dx": 365.0, "dy": 90.0, "r": 40.0},
	{"action": &"tool", "label": "Usa arnese", "dx": 205.0, "dy": 330.0, "r": 42.0},
	{"action": &"tool_next", "label": "Cambia", "dx": 100.0, "dy": 375.0, "r": 32.0},
	{"action": &"toggle_notebook", "label": "Taccuino", "dx": 80.0, "dy": -1.0, "r": 34.0},   # dy < 0: in alto
	{"action": &"pause", "label": "Pausa", "dx": 170.0, "dy": -1.0, "r": 30.0},
	{"action": &"toggle_map", "label": "Mappa", "dx": 255.0, "dy": -1.0, "r": 30.0},
]

var stick_vector := Vector2.ZERO   ## stato corrente dello stick, lunghezza 0..1 (dopo la zona morta)
var _stick_id := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _held: Dictionary = {}          ## indice del tocco -> azione del pulsante premuto
var _sent: Dictionary = {}          ## azione di movimento -> ultima forza inviata


static func wanted() -> bool:
	return OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--carto-touch")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # il pulsante del taccuino deve funzionare anche a gioco in pausa
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func button_center(b: Dictionary) -> Vector2:
	var y: float = size.y - float(b["dy"]) if float(b["dy"]) > 0.0 else 70.0
	return Vector2(size.x - float(b["dx"]), y)


func button_at(pos: Vector2) -> Dictionary:
	for b: Dictionary in BUTTONS:
		if pos.distance_to(button_center(b)) <= float(b["r"]) * 1.15:
			return b
	return {}


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			var b := button_at(pos)
			if not b.is_empty():
				_held[event.index] = b["action"]
				_send(b["action"], true, 1.0)
				get_viewport().set_input_as_handled()
			elif _stick_id == -1 and pos.x < size.x * 0.5 and pos.y > size.y * 0.2:
				_stick_id = event.index
				_stick_origin = pos
				_stick_pos = pos
				get_viewport().set_input_as_handled()
		else:
			if event.index == _stick_id:
				_stick_id = -1
				_apply_stick(Vector2.ZERO)
			elif _held.has(event.index):
				_send(_held[event.index], false, 0.0)
				_held.erase(event.index)
			queue_redraw()
	elif event is InputEventScreenDrag and event.index == _stick_id:
		_stick_pos = event.position
		_apply_stick(((_stick_pos - _stick_origin) / STICK_RADIUS).limit_length(1.0))
		get_viewport().set_input_as_handled()
	queue_redraw()


## `raw` ha lunghezza 0..1. Sotto la zona morta non si muove; sopra, la forza riparte da zero (niente scatto iniziale).
func _apply_stick(raw: Vector2) -> void:
	var v := Vector2.ZERO
	var mag := raw.length()
	if mag > DEADZONE:
		v = raw.normalized() * ((mag - DEADZONE) / (1.0 - DEADZONE))
	stick_vector = v
	_move(MOVE_ACTIONS["right"], maxf(v.x, 0.0))
	_move(MOVE_ACTIONS["left"], maxf(-v.x, 0.0))
	_move(MOVE_ACTIONS["down"], maxf(v.y, 0.0))
	_move(MOVE_ACTIONS["up"], maxf(-v.y, 0.0))


func _move(action: StringName, strength: float) -> void:
	if is_equal_approx(float(_sent.get(action, 0.0)), strength):
		return
	_sent[action] = strength
	_send(action, strength > 0.0, strength)


func _send(action: StringName, pressed: bool, strength: float) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = strength
	Input.parse_input_event(ev)


## Rilascia tutto (cambio di scena, controlli nascosti): niente azioni "incastrate" premute.
func release_all() -> void:
	_stick_id = -1
	_apply_stick(Vector2.ZERO)
	for idx: int in _held.keys():
		_send(_held[idx], false, 0.0)
	_held.clear()
	queue_redraw()


func _exit_tree() -> void:
	release_all()


func _draw() -> void:
	var ring := Color(1, 1, 1, 0.28)
	var fill := Color(1, 1, 1, 0.10)
	var origin := _stick_origin if _stick_id != -1 else Vector2(170.0, size.y - 170.0)
	draw_circle(origin, STICK_RADIUS, fill)
	draw_arc(origin, STICK_RADIUS, 0.0, TAU, 40, ring, 3.0)
	var knob := origin + (_stick_pos - _stick_origin).limit_length(STICK_RADIUS) if _stick_id != -1 else origin
	draw_circle(knob, 34.0, Color(1, 1, 1, 0.30))
	var font := ThemeDB.fallback_font
	for b: Dictionary in BUTTONS:
		var c := button_center(b)
		var pressed := _held.values().has(b["action"])
		draw_circle(c, float(b["r"]), Color(1, 1, 1, 0.30 if pressed else 0.12))
		draw_arc(c, float(b["r"]), 0.0, TAU, 32, ring, 3.0)
		var text := Lang.t(b["label"])
		var fs := 15
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(font, c + Vector2(-w * 0.5, 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.8))
