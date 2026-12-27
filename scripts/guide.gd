extends Node3D
## Aiuti visivi facoltativi (Opzioni > Accessibilita'):
##  - `puzzle_help`: una freccia sopra la prossima cosa giusta da toccare nell'enigma vicino;
##  - `signals`: un punto esclamativo sopra i nemici che stanno per colpire e una freccia su cio' che si puo' usare.
## Non sa nulla dell'aspetto degli enigmi: chiede lo stato ai loro script. `next_target` e' quello che i test verificano.

const Settings := preload("res://scripts/settings.gd")
const MeshKit := preload("res://scripts/mesh_kit.gd")
const StrokePuzzle := preload("res://scripts/stroke_puzzle.gd")
const RANGE := 20.0
const NONE := Vector3(INF, 0, 0)

var game: Node3D
var _arrow: Node3D
var _use_arrow: Node3D
var _alarms: Array[Label3D] = []
var _t := 0.0
var _think := 0.0
var _target := NONE
var _cache: Dictionary = {}     ## stato di un enigma -> prossima mossa (la ricerca si fa una volta per stato)


func _ready() -> void:
	_arrow = _make_arrow(Color(1.0, 0.95, 0.35))
	_use_arrow = _make_arrow(Color(0.55, 1.0, 0.95))
	_use_arrow.scale = Vector3.ONE * 0.6


func _make_arrow(color: Color) -> Node3D:
	var root := Node3D.new()
	root.visible = false
	add_child(root)
	for outline: bool in [true, false]:   # il bordo scuro si vede su ogni fondo
		var k := MeshKit.new()
		var g := 0.07 if outline else 0.0
		k.frustum(0.0, 0.34 + g, 0.42 + g, 4, Vector3(0, -g, 0))
		k.box(Vector3(0.2 + g * 1.6, 0.36 + g, 0.2 + g * 1.6), 0.0, Vector3(0, 0.6 + g * 0.5, 0))
		var mi := MeshInstance3D.new()
		mi.mesh = k.mesh()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.05, 0.05, 0.08) if outline else color
		m.no_depth_test = true
		m.render_priority = 5 if outline else 6
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


func _process(delta: float) -> void:
	_t += delta
	var player: Node3D = game.player
	_think -= delta
	if _think <= 0.0:
		_think = 0.2
		_target = next_target(player.global_position) if bool(Settings.get_value("puzzle_help")) else NONE
	_place(_arrow, _target)
	var loud := bool(Settings.get_value("signals"))
	var near: Node3D = game._nearest
	_place(_use_arrow, near.global_position + Vector3(0, 1.7, 0) if loud and near != null else NONE)
	var used := 0
	if loud:
		for e: Node3D in game.enemies:
			if bool(e.alive) and int(e.state) == int(e.State.WINDUP) and e.global_position.distance_to(player.global_position) < 16.0:
				if used == _alarms.size():
					_alarms.append(_make_alarm())
				_alarms[used].visible = true
				_alarms[used].global_position = e.global_position + Vector3(0, 1.7 * float(e._cfg.get("scale", 1.0)) + 0.8, 0)
				used += 1
	for i in range(used, _alarms.size()):
		_alarms[i].visible = false


func _place(node: Node3D, at: Vector3) -> void:
	node.visible = at != NONE
	if node.visible:
		node.global_position = at + Vector3(0, 0.12 * sin(_t * 5.0), 0)
		node.rotation.y = _t * 1.5


func _make_alarm() -> Label3D:
	var l := Label3D.new()
	l.text = "!"
	l.font_size = 160
	l.outline_size = 40
	l.modulate = Color(1.0, 0.9, 0.2)
	l.outline_modulate = Color(0.05, 0.03, 0.05)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.008
	l.render_priority = 8
	l.outline_render_priority = 7
	add_child(l)
	return l


## Dove mettere la freccia: sopra la prossima cosa giusta dell'enigma irrisolto piu' vicino. NONE se non ce n'e'.
func next_target(from: Vector3) -> Vector3:
	var best := NONE
	var dist := RANGE
	for p: Vector3 in targets():
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		if d < dist:
			dist = d
			best = p
	return best


func targets() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var keys: Array = game.keys
	if game._props.has("glyphs") and not keys.has(str(game._props["glyphs"]["grants"])):
		var i := clampi(int(game.glyph_progress), 0, game._glyph_plates.size() - 1)
		out.append((game._glyph_plates[i]["it"] as Node3D).global_position + Vector3(0, 1.8, 0))
	for rec: Dictionary in game._bells:
		if not keys.has(rec["grants"]):
			out.append((rec["bells"][clampi(int(rec["progress"]), 0, rec["bells"].size() - 1)]["root"] as Node3D).global_position + Vector3(0, 2.7, 0))
	for b: Dictionary in game._beams:
		var node: Node3D = b["node"]
		if node.is_solved:
			continue
		for i in range(node.states.size()):
			if node.states[i] != int(node._data["mirrors"][i]["solution"]):
				out.append((node._heads[i] as Node3D).global_position + Vector3(0, 0.9, 0))
				break
	for rec: Dictionary in game._strokes:
		var node: Node3D = rec["node"]
		if node.is_solved or Vector2(node.global_position.x, node.global_position.z).distance_to(Vector2(game.player.global_position.x, game.player.global_position.z)) > RANGE + 8.0:
			continue
		if not rec.get("grid", false):
			out.append(node.global_position + node.spot(next_stroke(node)) + Vector3(0, 0.6, 0))
		elif node.kind != "path":   # il sentiero sul sale resta acceso da solo (grid_puzzle.gd)
			out.append(next_lamp(node) if node.kind == "lamps" else next_push(node))
	return out


## La prossima casella di un disegno a un solo tratto (dal punto in cui si e' arrivati; se non ha seguito, l'inizio).
func next_stroke(st: Node3D) -> Vector2i:
	if st.path.is_empty():
		return st.start
	var key := [st.get_instance_id(), st.path.duplicate()]
	if not _cache.has(key):
		var trail: Array[Vector2i] = st.path.duplicate()
		_cache[key] = trail[st.path.size()] if StrokePuzzle._walk(trail, st.cells.keys()) and trail.size() > st.path.size() else st.start
	return _cache[key]


## La prima lanterna di un insieme minimo che le accende tutte.
func next_lamp(g: Node3D) -> Vector3:
	var cells: Array = g.lit.keys()
	var now := 0
	for i in range(cells.size()):
		now |= int(g.lit[cells[i]]) << i
	var key := [g.get_instance_id(), now]
	if not _cache.has(key):
		var masks: Array[int] = []
		for c: Vector2i in cells:
			var m := 0
			for q: Vector2i in [c, c + g.DIRS[0], c + g.DIRS[1], c + g.DIRS[2], c + g.DIRS[3]]:
				if g.lit.has(q):
					m |= 1 << cells.find(q)
			masks.append(m)
		var best := -1
		var fewest := 99
		for pick in range(1 << cells.size()):
			var s := now
			var n := 0
			for i in range(cells.size()):
				if pick & (1 << i):
					s ^= masks[i]
					n += 1
			if s == (1 << cells.size()) - 1 and n < fewest and n > 0:
				fewest = n
				best = pick
		var first := 0
		while best > 0 and not (best & (1 << first)):
			first += 1
		_cache[key] = cells[first]
	return g.global_position + g.spot(_cache[key]) + Vector3(0, 1.6, 0)


## Dove mettersi per la prossima spinta; se la posizione non ha piu' uscita, la stele che rimette tutto a posto.
func next_push(g: Node3D) -> Vector3:
	var key := [g.get_instance_id(), g.blocks.duplicate()]
	if not _cache.has(key):
		_cache[key] = search_push(g)
	var mv: Array = _cache[key]
	if mv.is_empty():
		return (g._reset_it as Node3D).global_position + Vector3(0, 1.5, 0)
	return g.global_position + g.spot(mv[0] - mv[1]) + Vector3(0, 0.7, 0)


## Ricerca in ampiezza sulle posizioni dei massi. Ritorna [casella del masso, direzione] della prima spinta, o [] se bloccati.
## Conta anche da che parte ci si mette: la casella alle spalle del masso deve essere libera e raggiungibile a piedi.
static func search_push(g: Node3D) -> Array:
	var start: Array = g.blocks.duplicate()
	var queue: Array = [[start, g.to_local(g.player.global_position) if g.player != null and g.is_inside_tree() else Vector3(-2, 0, -2), []]]
	var seen := {}
	var head := 0
	while head < queue.size() and head < 6000:
		var node: Array = queue[head]
		head += 1
		var blocks: Array = node[0]
		if g.goals.all(func(q: Vector2i) -> bool: return q in blocks):
			return node[2]
		var at: Vector2i = node[1] if node[1] is Vector2i else Vector2i(clampi(roundi(node[1].x / g._pitch), -1, g.size.x), clampi(roundi(node[1].z / g._pitch), -1, g.size.y))
		var walk := _reach(g, blocks, at)
		var sorted := blocks.duplicate()
		sorted.sort()
		var sig := [sorted, walk.keys().min() if not walk.is_empty() else at]
		if seen.has(sig):
			continue
		seen[sig] = true
		for i in range(blocks.size()):
			for d: Vector2i in g.DIRS:
				var to: Vector2i = blocks[i] + d
				if to.x < 0 or to.y < 0 or to.x >= g.size.x or to.y >= g.size.y or to in g.rocks or to in blocks or not walk.has(blocks[i] - d):
					continue
				var next := blocks.duplicate()
				next[i] = to
				queue.append([next, blocks[i], [blocks[i], d] if (node[2] as Array).is_empty() else node[2]])
	return []


## Caselle raggiungibili a piedi da `at` (la griglia piu' un bordo di una casella tutto attorno).
static func _reach(g: Node3D, blocks: Array, at: Vector2i) -> Dictionary:
	var out := {}
	if at in blocks or at in g.rocks:
		at = Vector2i(-1, -1)
	var todo: Array[Vector2i] = [at]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if out.has(c) or c.x < -1 or c.y < -1 or c.x > g.size.x or c.y > g.size.y or c in blocks or c in g.rocks:
			continue
		out[c] = true
		for d: Vector2i in g.DIRS:
			todo.append(c + d)
	return out
