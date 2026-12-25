extends Control
## Schermata finale: la mappa esplorata si ridisegna a china su carta, partendo dal cortile.
## "leave": una stanza resta bianca e respira. "finish": l'ultima linea si chiude e la mappa resta immobile.

const SECONDS := 14.0
const INK := Color(0.2, 0.16, 0.13)
const PAPER := Color(0.86, 0.79, 0.64)

var _cells: Array = []     # [rettangolo in celle, colore, distanza dal cortile]
var _walls: Array = []
var _cols := 1
var _rows := 1
var _far := 1.0
var _blank := Rect2()
var _choice := ""
var _t := 0.0


## `mv` = la mappa del gioco; `blank` = la stanza dell'Atlante, in metri (x, z).
func setup(mv: Node, blank: Rect2, choice: String) -> void:
	_cols = maxi(1, mv.cols)
	_rows = maxi(1, mv.rows)
	_choice = choice
	var origin := Vector2(mv.x0, mv.z0)
	_blank = Rect2(blank.position - origin, blank.size)
	var home := Vector2(0, 6) - origin
	for i in range(mv.explored.size()):
		if mv.explored[i] == 0 or i >= mv._heights.size() or is_nan(mv._heights[i]):
			continue
		var c := Vector2(i % _cols, i / _cols)
		var h: float = mv._heights[i]
		var shade := PAPER.darkened(0.32) if h >= 3.0 else PAPER.darkened(0.1 - clampf(h, 0.0, 2.0) * 0.05)
		var d := c.distance_to(home)
		_far = maxf(_far, d)
		_cells.append([c, shade, d])
	for w: Dictionary in mv._walls:
		if mv._seen(w["cells"]):
			var r: Rect2 = w["rect"]
			var local := Rect2(r.position - origin, r.size)
			_walls.append([local, local.get_center().distance_to(home)])


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var px := minf((size.y - 40.0) / _rows, size.x * 0.4 / _cols)
	var o := Vector2(size.x * 0.27 - _cols * px * 0.5, (size.y - _rows * px) * 0.5)
	var reach := _far * smoothstep(0.0, 1.0, clampf(_t / SECONDS, 0.0, 1.0)) + 3.0
	draw_rect(Rect2(o - Vector2(14, 14), Vector2(_cols, _rows) * px + Vector2(28, 28)), PAPER.darkened(0.42), true)
	draw_rect(Rect2(o - Vector2(9, 9), Vector2(_cols, _rows) * px + Vector2(18, 18)), PAPER.darkened(0.25), true)
	for c: Array in _cells:
		if c[2] > reach or (_choice == "leave" and _blank.has_point(c[0] + Vector2(0.5, 0.5))):
			continue
		if _choice == "share":   # ognuno disegna col suo colore: la mappa si riempie di mani diverse
			var hue := fposmod(floorf((c[0] as Vector2).x / 15.0) * 0.23 + floorf((c[0] as Vector2).y / 12.0) * 0.37, 1.0)
			var mine: Color = (c[1] as Color).lerp(Color.from_hsv(hue, 0.45, 0.85), 0.55 * clampf((_t - SECONDS * 0.5) / 5.0, 0.0, 1.0))
			draw_rect(Rect2(o + (c[0] as Vector2) * px, Vector2(px + 0.5, px + 0.5)), INK.lerp(mine, clampf((reach - c[2]) / 5.0, 0.0, 1.0)), true)
			continue
		var fresh := clampf((reach - c[2]) / 5.0, 0.0, 1.0)   # l'inchiostro appena steso e' ancora scuro
		draw_rect(Rect2(o + (c[0] as Vector2) * px, Vector2(px + 0.5, px + 0.5)), INK.lerp(c[1], fresh), true)
	for w: Array in _walls:
		if w[1] <= reach:
			var r: Rect2 = w[0]
			draw_rect(Rect2(o + r.position * px, Vector2(maxf(r.size.x * px, 1.5), maxf(r.size.y * px, 1.5))), INK, true)
	var room := Rect2(o + _blank.position * px, _blank.size * px)
	if _t > SECONDS * 0.9:
		if _choice == "leave":
			draw_rect(room, Color(1.0, 0.97, 0.88, 0.55 + 0.3 * sin(_t * 1.4)), true)
		elif _choice == "finish":
			draw_rect(room, Color(0.75, 0.2, 0.15, clampf((_t - SECONDS * 0.9) * 0.6, 0.0, 0.9)), false, 2.5)
