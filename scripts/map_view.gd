extends CanvasLayer
## La mappa del Cartografo: si disegna da sola, un pezzo alla volta, man mano che il robot esplora (tasto M / Back).
## Le quote vengono dal validatore Rust (griglia di altezze del livello, con le chiavi di quel momento: un ponte
## compare sulla mappa solo dopo averlo scoperto); se l'estensione nativa manca si ripiega sui solidi del livello.
## Le celle esplorate si salvano (una stringa base64 di bit) e sopravvivono a file rovinati.

signal opened
signal closed
signal fold_to(id: String)   ## la mappa e' stata piegata fino a far toccare questo santuario

const Lang := preload("res://scripts/lang.gd")
const Bindings := preload("res://scripts/bindings.gd")
const CELL := 1.0          ## metri per cella della mappa
const REVEAL := 7.0        ## raggio di scoperta attorno al robot
const MAX_CELLS := 40000   ## limite di sicurezza sulle dimensioni
const MIN_PX := 9.0        ## pixel minimi per cella: se la mappa non ci sta, si scorre (parte centrata sul robot)
const PAN_SPEED := 520.0
## Righe che il livello aveva prima della Citta' Copiata (aggiunta in fondo): quei salvataggi valgono ancora.
const LEGACY_ROWS := 68
const CLIP := 7.0          ## metri di mappa attorno al tesoro, su un ritaglio

var cols := 0
var rows := 0
var x0 := 0.0
var z0 := 0.0
var explored := PackedByteArray()
var player: Node3D
var markers: Callable = func() -> Array: return []   ## lista di {pos: Vector3, kind: "shrine"|"chest"|"chest_open"}

var _json := ""
var _keys: Callable = func() -> PackedStringArray: return PackedStringArray()
var _solids: Array = []
var _walls: Array[Dictionary] = []   ## tratti di muro lunghi un metro: {rect, cells} (rect in metri, x/z)
var gates: Callable = func() -> Array: return []     ## lista di {rect: Rect2, color: Color} dei cancelli chiusi
var places: Array = []                                ## nomi delle zone: {pos: Vector3, name: String}
var _heights := PackedFloat32Array()
var _validator: RefCounted
var _pan := Vector2.ZERO
var _b64_re := _make_b64_re()
var _canvas: Control
var scraps: Callable = func() -> Array: return []     ## ritagli trovati: {id, at, turn, done}
var _scrap := -1                                      ## quale si sta guardando (-1 = la mappa)
var _title: Label
var fold_targets: Callable = func() -> Array: return []   ## da un santuario, chi ha imparato la piega: gli altri santuari {id, pos}
var _folds: Array = []
var _fold_i := 0
var _fold_t := -1.0                                   ## >= 0: si sta piegando
const FOLD_SECS := 0.9


static func _make_b64_re() -> RegEx:
	var r := RegEx.new()
	r.compile("^[A-Za-z0-9+/]*={0,2}$")
	return r


## `level_json`: testo di levels/*.json; `level`: lo stesso, gia' letto; `keys`: chiamabile che ritorna le chiavi possedute.
func setup(level_json: String, level: Dictionary, keys: Callable) -> void:
	_json = level_json
	_keys = keys
	_solids = level.get("solids", [])
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for sd: Dictionary in _solids:
		if str(sd.get("mat", "")) == "void":
			continue
		var a: Array = sd["min"]
		var b: Array = sd["max"]
		lo = Vector2(minf(lo.x, float(a[0])), minf(lo.y, float(a[2])))
		hi = Vector2(maxf(hi.x, float(b[0])), maxf(hi.y, float(b[2])))
	if lo.x == INF:
		return
	x0 = floorf(lo.x / CELL) * CELL
	z0 = floorf(lo.y / CELL) * CELL
	cols = int(ceilf((hi.x - x0) / CELL))
	rows = int(ceilf((hi.y - z0) / CELL))
	if cols * rows > MAX_CELLS or cols <= 0 or rows <= 0:
		cols = 0
		rows = 0
		return
	explored.resize(cols * rows)
	explored.fill(0)
	_build_walls()
	if ClassDB.class_exists("CartoLevel"):
		_validator = ClassDB.instantiate("CartoLevel")


## I muri sono piu' sottili di una cella: si disegnano a parte, a tratti, e ogni tratto compare quando si e' vista una cella vicina.
func _build_walls() -> void:
	_walls = []
	for sd: Dictionary in _solids:
		if str(sd.get("mat", "")) != "wall" or float(sd["max"][1]) < 0.5:
			continue
		var r := Rect2(float(sd["min"][0]), float(sd["min"][2]), float(sd["max"][0]) - float(sd["min"][0]), float(sd["max"][2]) - float(sd["min"][2]))
		var along_x := r.size.x >= r.size.y
		var length := maxf(r.size.x, r.size.y)
		var n := maxi(1, int(ceilf(length)))
		for i in range(n):
			var a := length * i / n
			var part := Rect2(r.position + (Vector2(a, 0) if along_x else Vector2(0, a)), Vector2(length / n, r.size.y) if along_x else Vector2(r.size.x, length / n))
			var mid := part.get_center()
			var cells := PackedInt32Array()
			for off: Vector2 in ([Vector2(0, 0.8), Vector2(0, -0.8)] if along_x else [Vector2(0.8, 0), Vector2(-0.8, 0)]):
				var ci := cell_index(Vector3(mid.x + off.x, 0, mid.y + off.y))
				if ci != -1:
					cells.append(ci)
			_walls.append({"rect": part, "cells": cells})


func _seen(cells: PackedInt32Array) -> bool:
	for c in cells:
		if explored[c] != 0:
			return true
	return false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # si apre a gioco in pausa, come il taccuino
	layer = 11
	_build_ui()
	visible = false


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.95)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	_title.position = Vector2(24, 14)
	root.add_child(_title)
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_map)
	root.add_child(_canvas)
	root.move_child(_title, -1)   # il titolo resta sopra la mappa che scorre
	_title.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06))
	_title.add_theme_constant_override("outline_size", 10)


# ---------------------------------------------------------------------------
# Esplorazione
# ---------------------------------------------------------------------------

func cell_index(pos: Vector3) -> int:
	if cols == 0:
		return -1
	var ix := int(floorf((pos.x - x0) / CELL))
	var iz := int(floorf((pos.z - z0) / CELL))
	if ix < 0 or iz < 0 or ix >= cols or iz >= rows:
		return -1
	return iz * cols + ix


## Scopre le celle attorno a `pos`. Ritorna true se ne ha scoperta qualcuna di nuova.
func mark(pos: Vector3, radius: float = REVEAL) -> bool:
	if cols == 0:
		return false
	var changed := false
	var r := int(ceilf(radius / CELL))
	var cx := int(floorf((pos.x - x0) / CELL))
	var cz := int(floorf((pos.z - z0) / CELL))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var ix := cx + dx
			var iz := cz + dz
			if ix < 0 or iz < 0 or ix >= cols or iz >= rows:
				continue
			var center := Vector2(x0 + (ix + 0.5) * CELL, z0 + (iz + 0.5) * CELL)
			if center.distance_to(Vector2(pos.x, pos.z)) > radius:
				continue
			var i := iz * cols + ix
			if explored[i] == 0:
				explored[i] = 1
				changed = true
	return changed


func explored_count() -> int:
	var n := 0
	for v in explored:
		n += v
	return n


func clear() -> void:
	explored.fill(0)


## Celle esplorate come stringa base64 (un bit per cella).
func serialize() -> String:
	var bytes := PackedByteArray()
	bytes.resize((explored.size() + 7) / 8)
	for i in range(explored.size()):
		if explored[i] != 0:
			bytes[i >> 3] = bytes[i >> 3] | (1 << (i & 7))
	return Marshalls.raw_to_base64(bytes)


## Ripristina da `data`; qualunque cosa che non sia una stringa valida della lunghezza giusta si ignora.
func deserialize(data: Variant) -> void:
	if not (data is String) or cols == 0:
		return
	var s: String = data
	# Solo base64 ben formato (altrimenti il decodificatore del motore stampa un errore): lunghezza multipla di 4, alfabeto, '=' in coda.
	if s.length() > MAX_CELLS or s.length() % 4 != 0 or not _b64_re.search(s):
		return
	var bytes := Marshalls.base64_to_raw(s)
	var cells := explored.size()
	if bytes.size() != (cells + 7) / 8:
		# Salvataggio di quando il mondo era piu' corto (prima della citta', prima del Margine): le righe si aggiungono solo in fondo.
		var old_rows := rows - 1
		while old_rows >= LEGACY_ROWS and (cols * old_rows + 7) / 8 != bytes.size():
			old_rows -= 1
		if old_rows < LEGACY_ROWS:
			return
		cells = cols * old_rows
		explored.fill(0)
	for i in range(cells):
		explored[i] = 1 if (bytes[i >> 3] & (1 << (i & 7))) != 0 else 0


# ---------------------------------------------------------------------------
# Quote e disegno
# ---------------------------------------------------------------------------

func compute_heights() -> void:
	_heights.resize(cols * rows)
	var pts := PackedVector2Array()
	for i in range(cols * rows):
		pts.append(Vector2(x0 + (i % cols + 0.5) * CELL, z0 + (i / cols + 0.5) * CELL))
	if _validator != null:
		_heights = _validator.heights(_json, PackedStringArray(_keys.call()), pts)
		if _heights.size() == pts.size():
			return
		_heights.resize(pts.size())
	# Ripiego senza estensione nativa: la scatola piu' alta sotto il punto (niente rampe, ponti o porte).
	for i in range(pts.size()):
		var best := NAN
		for sd: Dictionary in _solids:
			if not bool(sd.get("collide", true)):
				continue
			var a: Array = sd["min"]
			var b: Array = sd["max"]
			if pts[i].x >= float(a[0]) and pts[i].x <= float(b[0]) and pts[i].y >= float(a[2]) and pts[i].y <= float(b[2]):
				best = float(b[1]) if is_nan(best) else maxf(best, float(b[1]))
		_heights[i] = best


func height_at(pos: Vector3) -> float:
	var i := cell_index(pos)
	if i == -1 or _heights.size() != cols * rows:
		return NAN
	return _heights[i]


func percent() -> int:
	var walkable := 0
	var seen := 0
	for i in range(_heights.size()):
		if not is_nan(_heights[i]) and _heights[i] < 3.0:
			walkable += 1
			if explored[i] != 0:
				seen += 1
	return 0 if walkable == 0 else int(round(100.0 * seen / walkable))


## Un punto del mondo (x, z) sulla mappa, in celle. Mentre si piega, la parte in mezzo si accorcia fino a sparire.
func _warp(x: float, z: float) -> Vector2:
	var v := Vector2(x - x0, z - z0) / CELL
	if _fold_t < 0.0 or player == null:
		return v
	var a := Vector2(player.global_position.x - x0, player.global_position.z - z0) / CELL
	var b := Vector2(_folds[_fold_i]["pos"].x - x0, _folds[_fold_i]["pos"].z - z0) / CELL
	var ax := 0 if absf(a.x - b.x) > absf(a.y - b.y) else 1
	var lo := minf(a[ax], b[ax]) + 1.5
	var hi := maxf(a[ax], b[ax]) - 1.5
	if hi > lo:
		var k := smoothstep(0.0, 1.0, _fold_t)
		v[ax] -= (clampf(v[ax], lo, hi) - lo) * k
	return v


func _rect(r: Rect2, o: Vector2, px: float) -> Rect2:
	var p := _warp(r.position.x, r.position.y)
	return Rect2(o + p * px, (_warp(r.end.x, r.end.y) - p) * px)


func _layout() -> Dictionary:
	var vp := get_viewport().get_visible_rect().size
	var px := minf((vp.y - 90.0) / maxf(rows, 1), (vp.x - 40.0) / maxf(cols, 1))
	px = maxf(px, MIN_PX)
	var size := Vector2(cols * px, rows * px)
	var origin := Vector2((vp.x - size.x) * 0.5, 64.0)
	var area := vp - Vector2(40.0, 90.0)
	if player != null:
		var at := Vector2(player.global_position.x - x0, player.global_position.z - z0) / CELL * px
		for ax in range(2):
			if size[ax] > area[ax]:   # non ci sta: si centra sul robot, si sposta con i comandi di movimento, senza uscire dai bordi
				var top := 20.0 if ax == 0 else 64.0
				origin[ax] = clampf(top + area[ax] * 0.5 - at[ax] - _pan[ax], top + area[ax] - size[ax], top)
				_pan[ax] = top + area[ax] * 0.5 - at[ax] - origin[ax]
	if not _folds.is_empty():   # si guarda il santuario scelto
		var t: Vector3 = _folds[_fold_i]["pos"]
		origin = vp * 0.5 - _warp(t.x, t.z) * px
	return {"px": px, "origin": origin}


func _process(delta: float) -> void:
	if not visible or not InputMap.has_action("move_left"):
		return
	if not _folds.is_empty():
		if _fold_t >= 0.0:
			_fold_t += delta / FOLD_SECS
			_canvas.queue_redraw()
			if _fold_t >= 1.0:
				var id := str(_folds[_fold_i]["id"])
				close()
				fold_to.emit(id)
		return
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if v != Vector2.ZERO:
		_pan += v * PAN_SPEED * delta
		_canvas.queue_redraw()


func _draw_map() -> void:
	if cols == 0 or _heights.size() != cols * rows:
		return
	if _scrap >= 0:
		var found: Array = scraps.call()
		if _scrap < found.size():
			_draw_scrap(found[_scrap])
		return
	var lay := _layout()
	var px: float = lay["px"]
	var o: Vector2 = lay["origin"]
	_canvas.draw_rect(Rect2(o - Vector2(4, 4), Vector2(cols * px + 8, rows * px + 8)), Color(0.07, 0.09, 0.13), true)
	for i in range(cols * rows):
		if explored[i] == 0 or is_nan(_heights[i]):
			continue
		var h := _heights[i]
		var col: Color
		if h >= 3.0:
			col = Color(0.22, 0.25, 0.32)             # muri
		elif h > 0.3:
			col = Color(0.55, 0.62, 0.7).lerp(Color(0.8, 0.86, 0.92), clampf(h / 2.5, 0.0, 1.0))   # piu' in alto = piu' chiaro
		else:
			col = Color(0.36, 0.44, 0.52)             # pianura
		var cell := Rect2(o + Vector2(i % cols, i / cols) * px, Vector2(px, px))
		if _fold_t >= 0.0:
			cell = _rect(Rect2(x0 + (i % cols) * CELL, z0 + (i / cols) * CELL, CELL, CELL), o, px)
			if cell.size.x < 0.4 or cell.size.y < 0.4:
				continue
			col = col.darkened(0.35 * (1.0 - minf(cell.size.x, cell.size.y) / px))   # la parte che si piega va in ombra
		_canvas.draw_rect(cell, col, true)
	for w: Dictionary in _walls:
		if _seen(w["cells"]):
			var r: Rect2 = w["rect"]
			_canvas.draw_rect(_rect(r, o, px), Color(0.13, 0.16, 0.22), true)
	for g: Dictionary in gates.call():
		var r: Rect2 = g["rect"]
		var ci := cell_index(Vector3(r.get_center().x, 0, r.get_center().y))
		if ci != -1 and explored[ci] != 0:
			var along_x := r.size.x >= r.size.y
			var c := r.get_center()
			var bar := Vector2(maxf(r.size.x, 1.0), 0.45) if along_x else Vector2(0.45, maxf(r.size.y, 1.0))
			_canvas.draw_rect(_rect(Rect2(c - bar * 0.5, bar), o, px), g["color"], true)
	var font := ThemeDB.fallback_font
	for pl: Dictionary in places:
		var ci := cell_index(pl["pos"])
		if ci == -1 or explored[ci] == 0:
			continue
		var at := o + _warp(pl["pos"].x, pl["pos"].z) * px
		var label := Lang.t(pl["name"])
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_canvas.draw_string_outline(font, at + Vector2(-w * 0.5, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color(0.05, 0.07, 0.11, 0.8))
		_canvas.draw_string(font, at + Vector2(-w * 0.5, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.96, 0.93, 0.8, 0.9))
	for m: Dictionary in markers.call():
		var pos: Vector3 = m["pos"]
		var idx := cell_index(pos)
		if idx == -1 or explored[idx] == 0:
			continue
		var c := o + _warp(pos.x, pos.z) * px
		match str(m["kind"]):
			"shrine":
				_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -px * 1.1), c + Vector2(px * 0.8, 0), c + Vector2(0, px * 1.1), c + Vector2(-px * 0.8, 0)]), Color(0.4, 1.0, 0.9))
			"npc_quest":
				_canvas.draw_circle(c, px * 0.95, Color(1.0, 0.8, 0.3))
				_canvas.draw_circle(c, px * 0.55, Color(0.95, 0.65, 1.0))
				_canvas.draw_string_outline(font, c + Vector2(-2.5, -px), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0.05, 0.07, 0.11))
				_canvas.draw_string(font, c + Vector2(-2.5, -px), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.9, 0.5))
			"npc":
				_canvas.draw_circle(c, px * 0.55, Color(0.95, 0.65, 1.0))
			"news":   # qualcosa si e' aperto qui: raggi dorati
				for i in range(8):
					var ray := Vector2.from_angle(TAU * i / 8.0)
					_canvas.draw_line(c + ray * px * 1.1, c + ray * px * (2.3 if i % 2 == 0 else 1.8), Color(1.0, 0.85, 0.4), 2.5, true)
				_canvas.draw_circle(c, px * 0.6, Color(1.0, 0.92, 0.6))
			"chest":
				_canvas.draw_rect(Rect2(c - Vector2(px * 0.5, px * 0.5), Vector2(px, px)), Color(1.0, 0.8, 0.35), true)
			"chest_open":
				_canvas.draw_rect(Rect2(c - Vector2(px * 0.5, px * 0.5), Vector2(px, px)), Color(0.45, 0.4, 0.3), false, 1.5)
	if player != null:
		var pp := player.global_position
		var pc := o + _warp(pp.x, pp.z) * px
		_canvas.draw_circle(pc, px * 1.0 + 1.0, Color(1, 1, 1))
		_canvas.draw_circle(pc, px * 0.6 + 1.0, Color(0.2, 0.85, 1.0))
	if not _folds.is_empty():
		var t: Vector3 = _folds[_fold_i]["pos"]
		var tc := o + _warp(t.x, t.z) * px
		_canvas.draw_arc(tc, px * 2.2, 0.0, TAU, 40, Color(1.0, 0.8, 0.35), 3.0, true)


# ---------------------------------------------------------------------------
# Apertura
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event.is_action("toggle_map"):
		if event.is_action_pressed("toggle_map") and not event.is_echo():
			if visible:
				close()
			else:
				open()
		get_viewport().set_input_as_handled()
	elif visible and not _folds.is_empty():
		if _fold_t < 0.0:
			if event.is_action_pressed("move_right") or event.is_action_pressed("move_down"):
				_choose(1)
			elif event.is_action_pressed("move_left") or event.is_action_pressed("move_up"):
				_choose(-1)
			elif event.is_action_pressed("ui_cancel"):
				close()
			elif event is InputEventMouseButton or event is InputEventScreenTouch:   # clic o tocco su un santuario
				if event.is_pressed():
					var lay := _layout()
					for i in range(_folds.size()):
						var at: Vector2 = lay["origin"] + _warp(_folds[i]["pos"].x, _folds[i]["pos"].z) * float(lay["px"])
						if at.distance_to(event.position) < 26.0:
							if i == _fold_i:
								_fold_t = 0.0
								Audio.play(&"page_open", null, 0.0, 0.6)
							else:
								_choose(i - _fold_i)
							break
			elif event.is_action_pressed("interact") or event.is_action_pressed("attack") or event.is_action_pressed("ui_accept"):
				_fold_t = 0.0
				Audio.play(&"page_open", null, 0.0, 0.6)
		if event.is_pressed():
			get_viewport().set_input_as_handled()
	elif visible and ((InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)):
		var n: int = (scraps.call() as Array).size()
		if n > 0:   # mappa, poi i ritagli a uno a uno
			_scrap = _scrap + 1 if _scrap + 1 < n else -1
			_retitle()
			_canvas.queue_redraw()
			Audio.play(&"blip", null, -10.0)
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _choose(step: int) -> void:
	_fold_i = posmod(_fold_i + step, _folds.size())
	Audio.play(&"blip", null, -10.0)
	_canvas.queue_redraw()


func open(scrap_id := "") -> void:
	if visible or get_tree().paused or cols == 0:
		return   # gia' aperta, o il gioco e' in pausa per un altro menu
	compute_heights()
	_pan = Vector2.ZERO
	_scrap = -1
	_folds = fold_targets.call() if scrap_id == "" else []
	_fold_i = 0
	_fold_t = -1.0
	var found: Array = scraps.call()
	for i in range(found.size()):
		if str(found[i]["id"]) == scrap_id:
			_scrap = i
	_retitle()
	visible = true
	get_tree().paused = true
	Audio.play(&"page_open", null, -6.0)
	_canvas.queue_redraw()
	opened.emit()


func _retitle() -> void:
	var found: Array = scraps.call()
	if not _folds.is_empty():
		_title.text = Lang.t("Quale santuario vuoi far toccare?   (movimento: scegli   [%s] piega)") % _key()
	elif _scrap >= 0:
		_title.text = Lang.t("Ritaglio %d di %d   ([%s] avanti)") % [_scrap + 1, found.size(), _key()]
		if bool(found[_scrap]["done"]):
			_title.text += "   ·   " + Lang.t("già scavato")
	else:
		_title.text = Lang.t("Mappa  ·  %d%% esplorato   (movimento: scorri)") % percent()
		if not found.is_empty():
			_title.text += "   " + Lang.t("[%s] ritagli") % _key()


func _key() -> String:
	var k := Bindings.current_label("interact")
	return k if k != "" else "E"


## Un pezzo di mappa disegnato a mano: niente nomi, girato come capita, con una croce dove scavare.
func _draw_scrap(t: Dictionary) -> void:
	var vp := get_viewport().get_visible_rect().size
	var side := minf(vp.y - 170.0, vp.x - 80.0)
	var mid := vp * 0.5 + Vector2(0, 20)
	var ink := Color(0.24, 0.17, 0.12)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(t["id"]))
	var edge := PackedVector2Array()
	for c: Array in [[-1, -1, 1, 0], [1, -1, 0, 1], [1, 1, -1, 0], [-1, 1, 0, -1]]:   # bordi strappati
		for i in range(9):
			edge.append(mid + (Vector2(c[0], c[1]) * 0.5 + Vector2(c[2], c[3]) * i / 9.0) * (side + 60.0) + Vector2(rng.randf_range(-7, 7), rng.randf_range(-7, 7)))
	_canvas.draw_colored_polygon(edge, Color(0.89, 0.8, 0.6))
	edge.append(edge[0])
	_canvas.draw_polyline(edge, Color(0.6, 0.48, 0.3), 3.0, true)
	var at: Vector3 = t["at"]
	var k := side / (CLIP * 2.0)
	var turn := float(t["turn"]) * PI * 0.5
	var put := func(x: float, z: float) -> Vector2: return mid + (Vector2(x - at.x, z - at.z) * k).rotated(turn)
	var inside := func(x: float, z: float) -> bool: return absf(x - at.x) <= CLIP and absf(z - at.z) <= CLIP
	for i in range(cols * rows):
		var x := x0 + (i % cols + 0.5) * CELL
		var z := z0 + (i / cols + 0.5) * CELL
		if not inside.call(x, z):
			continue
		var h := _heights[i]
		if is_nan(h) or h < -0.3:   # vuoto o mare: onde
			var c: Vector2 = put.call(x, z)
			_canvas.draw_line(c + Vector2(-k * 0.3, 0), c + Vector2(k * 0.3, 0), Color(ink, 0.3), 2.0, true)
			continue
		if h > 0.3 and h < 3.0:   # rialzi: tratteggio
			_canvas.draw_line(put.call(x - 0.35, z + 0.35), put.call(x + 0.35, z - 0.35), Color(ink, 0.45), 2.0, true)
		for d: Array in [[1, 0], [0, 1], [-1, 0], [0, -1]]:   # dove il pavimento cambia quota
			var j := cell_index(Vector3(x + d[0], 0, z + d[1]))
			var hj := NAN if j == -1 else _heights[j]
			if is_nan(hj) or hj < h - 0.3:
				var c := Vector2(x + d[0] * 0.5, z + d[1] * 0.5)
				var s := Vector2(d[1], d[0]) * 0.5
				_canvas.draw_line(put.call(c.x - s.x, c.y - s.y), put.call(c.x + s.x, c.y + s.y), ink, 2.5, true)
	for w: Dictionary in _walls:
		var r: Rect2 = w["rect"]
		var c := r.get_center()
		if inside.call(c.x, c.y):
			var pts := PackedVector2Array([put.call(r.position.x, r.position.y), put.call(r.end.x, r.position.y), put.call(r.end.x, r.end.y), put.call(r.position.x, r.end.y)])
			_canvas.draw_colored_polygon(pts, ink)
	for m: Dictionary in markers.call():   # i santuari si riconoscono: un rombo vuoto
		var pos: Vector3 = m["pos"]
		if str(m["kind"]) == "shrine" and inside.call(pos.x, pos.z):
			var c: Vector2 = put.call(pos.x, pos.z)
			_canvas.draw_polyline(PackedVector2Array([c + Vector2(0, -k * 0.7), c + Vector2(k * 0.5, 0), c + Vector2(0, k * 0.7), c + Vector2(-k * 0.5, 0), c + Vector2(0, -k * 0.7)]), ink, 3.0, true)
	var red := Color(0.78, 0.13, 0.1)
	_canvas.draw_line(mid + Vector2(-k, -k) * 0.45, mid + Vector2(k, k) * 0.45, red, 7.0, true)
	_canvas.draw_line(mid + Vector2(k, -k) * 0.42, mid + Vector2(-k, k) * 0.48, red, 7.0, true)


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	Audio.play(&"page_close", null, -6.0)
	closed.emit()
