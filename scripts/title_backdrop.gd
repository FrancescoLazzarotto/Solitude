extends Control
## Sfondo del menu: un gradiente scuro, pulviscolo luminoso che sale lentamente e una bussola a cerchi concentrici
## che ruota piano (il Cartografo senza mappa). Solo disegno 2D: costo trascurabile; con `reduced` fermo.

const MOTES := 56
const SEED := 7

var reduced := false
var _t := 0.0
var _motes: Array = []   # {x, y, speed, size, phase, warm}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	for i in range(MOTES):
		_motes.append({
			"x": rng.randf(), "y": rng.randf(),
			"speed": rng.randf_range(0.01, 0.035), "size": rng.randf_range(1.0, 3.2),
			"phase": rng.randf() * TAU, "warm": rng.randf() < 0.25,
		})


func _process(delta: float) -> void:
	if reduced or not is_visible_in_tree():
		return
	_t += delta
	queue_redraw()


## Posizione normalizzata (0..1) di una particella al tempo t: sale e rientra dal basso.
static func mote_pos(m: Dictionary, t: float) -> Vector2:
	var y := fposmod(float(m["y"]) - float(m["speed"]) * t, 1.0)
	var x := float(m["x"]) + sin(t * 0.3 + float(m["phase"])) * 0.01
	return Vector2(x, y)


func _draw() -> void:
	var sz := size
	if sz.x < 2.0 or sz.y < 2.0:
		return
	# Gradiente verticale a bande (niente texture): piu' chiaro verso il basso, come un orizzonte lontano.
	var bands := 24
	for i in range(bands):
		var k := float(i) / float(bands - 1)
		var c := Color(0.02, 0.03, 0.06).lerp(Color(0.06, 0.1, 0.14), k * k)
		draw_rect(Rect2(0, sz.y * i / bands, sz.x, sz.y / bands + 1.0), c)
	# Bussola: anelli e tacche, centrata un po' sopra il centro.
	var c0 := Vector2(sz.x * 0.5, sz.y * 0.46)
	var r := minf(sz.x, sz.y) * 0.42
	for ring in range(3):
		var rr := r * (0.55 + 0.22 * ring)
		draw_arc(c0, rr, 0.0, TAU, 96, Color(0.45, 0.8, 0.8, 0.07 + 0.015 * ring), 1.5, true)
	for i in range(48):
		var a := _t * 0.03 + TAU * i / 48.0
		var long := i % 6 == 0
		var p1 := c0 + Vector2(cos(a), sin(a)) * r * (0.99 - (0.04 if long else 0.02))
		var p2 := c0 + Vector2(cos(a), sin(a)) * r
		draw_line(p1, p2, Color(0.5, 0.85, 0.85, 0.16 if long else 0.08), 1.5, true)
	# Pulviscolo.
	for m: Dictionary in _motes:
		var p := mote_pos(m, _t)
		var tw := 0.5 + 0.5 * sin(_t * 0.9 + float(m["phase"]))
		var col := Color(1.0, 0.75, 0.45) if bool(m["warm"]) else Color(0.6, 0.95, 0.9)
		col.a = 0.1 + 0.28 * tw
		var pos := Vector2(p.x * sz.x, p.y * sz.y)
		draw_circle(pos, float(m["size"]) * 2.4, Color(col.r, col.g, col.b, col.a * 0.25))
		draw_circle(pos, float(m["size"]), col)
