extends RefCounted
## Tasti personalizzabili da tastiera (Opzioni > Comandi). Pad e mouse restano com'erano.
## I valori stanno in settings.json come {azione: codice tasto fisico}; qualunque valore ostile viene scartato.
## Il movimento (WASD / frecce) e Esc (pausa) non si cambiano.

const Lang := preload("res://scripts/lang.gd")

## [azione, nome mostrato, tasti predefiniti]
const ACTIONS := [
	["attack", "Attacca", [KEY_J]],
	["roll", "Rotola", [KEY_SPACE, KEY_SHIFT]],
	["heal", "Cura", [KEY_Q]],
	["interact", "Interagisci", [KEY_E]],
	["parry", "Para", [KEY_K]],
	["tool", "Strumento", [KEY_F]],
	["tool_next", "Cambia strumento", [KEY_R]],
	["toggle_notebook", "Taccuino", [KEY_TAB]],
	["toggle_map", "Mappa", [KEY_M]],
]
## Azioni arrivate dopo: chi aveva gia' assegnato il loro tasto predefinito ad altro riceve qui un tasto libero.
const NEW_ACTIONS := ["parry", "tool", "tool_next"]
const SPARE_KEYS := [KEY_L, KEY_H, KEY_G, KEY_B, KEY_N, KEY_V]
## Tasti che non si possono assegnare: movimento e pausa.
const RESERVED := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ESCAPE]


static func action_ids() -> Array:
	var out := []
	for a: Array in ACTIONS:
		out.append(a[0])
	return out


static func default_keys(action: String) -> Array:
	for a: Array in ACTIONS:
		if a[0] == action:
			return a[2]
	return []


static func is_valid_key(code: Variant) -> bool:
	if not (code is int or code is float) or not is_finite(float(code)):
		return false
	var k := int(code)
	return k > 0 and k < (1 << 24) and not RESERVED.has(k) and OS.get_keycode_string(k as Key) != ""


## Riconduce un valore qualunque a {azione: tasto} valido: azioni sconosciute, tasti riservati o inesistenti e doppioni scartati.
static func sanitize(raw: Variant) -> Dictionary:
	var out := {}
	if not (raw is Dictionary):
		return out
	var used := {}
	for id: String in action_ids():
		if not (raw as Dictionary).has(id):
			continue
		var v: Variant = (raw as Dictionary)[id]
		if not is_valid_key(v):
			continue
		var k := int(v)
		if used.has(k):
			continue
		used[k] = true
		out[id] = k
	for id: String in NEW_ACTIONS:
		if out.has(id) or not used.has(int(default_keys(id)[0])):
			continue
		for k: int in SPARE_KEYS:
			if not used.has(k):
				used[k] = true
				out[id] = k
				break
	return out


## Il tasto "principale" di un'azione secondo `map` (o il predefinito).
static func key_of(map: Dictionary, action: String) -> int:
	if map.has(action) and is_valid_key(map[action]):
		return int(map[action])
	var d := default_keys(action)
	return int(d[0]) if d.size() > 0 else 0


## Assegna `code` a `action` in una copia di `map`. Se un'altra azione usava gia' quel tasto, le due si scambiano.
## Un tasto riservato o non valido lascia tutto com'era. Ritorna la nuova mappa.
static func assign(map: Dictionary, action: String, code: int) -> Dictionary:
	if not action_ids().has(action) or not is_valid_key(code):
		return map.duplicate()
	var out := map.duplicate()
	var mine := key_of(map, action)
	for other: String in action_ids():
		if other != action and key_of(map, other) == code:
			out[other] = mine
	out[action] = code
	return sanitize(out)


## Nome leggibile (italiano) di un tasto.
static func label(code: int) -> String:
	match code:
		KEY_SPACE: return Lang.t("Spazio")
		KEY_SHIFT: return Lang.t("Maiusc")
		KEY_CTRL: return "Ctrl"
		KEY_TAB: return "Tab"
		KEY_ENTER: return Lang.t("Invio")
		KEY_ESCAPE: return "Esc"
	return OS.get_keycode_string(code as Key)


## Applica `map` alla InputMap: per ogni azione rimette i tasti predefiniti e poi sovrascrive con quelli scelti.
## Le azioni che non esistono ancora vengono saltate; pad e mouse non si toccano.
static func apply(map: Dictionary) -> void:
	var clean := sanitize(map)
	for a: Array in ACTIONS:
		var action := StringName(a[0])
		if not InputMap.has_action(action):
			continue
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventKey:
				InputMap.action_erase_event(action, ev)
		var keys: Array = [clean[a[0]]] if clean.has(a[0]) else a[2]
		for k: int in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = k as Key
			InputMap.action_add_event(action, ev)


## Il testo del tasto di un'azione come e' ora nella InputMap (per aiuti a schermo e suggerimenti).
static func current_label(action: String) -> String:
	if not InputMap.has_action(StringName(action)):
		return ""
	for ev: InputEvent in InputMap.action_get_events(StringName(action)):
		if ev is InputEventKey:
			var k := (ev as InputEventKey).physical_keycode
			return label(int(k))
	return ""
