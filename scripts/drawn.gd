extends Node
## Tiene la griglia di "quanto e' disegnato" ogni metro del mondo (shaders/drawn.gdshaderinc), a partire da cio' che la mappa ha
## esplorato: una cella nuova prende colore in circa mezzo secondo. `all` = tutto gia' a colori (menu, sfida dei guardiani).

const SECS := 0.7

var map: Node                 ## map_view.gd
var _now := PackedByteArray()
var _busy := {}               ## cella -> valore (0-255)
var _img: Image
var _tex: ImageTexture


static func show_all() -> void:
	RenderingServer.global_shader_parameter_set(&"drawn_rect", Vector4.ZERO)


func setup(p_map: Node) -> void:
	map = p_map
	if map.cols == 0:
		show_all()
		return
	refresh()
	RenderingServer.global_shader_parameter_set(&"drawn_rect", Vector4(map.x0, map.z0, map.cols * map.CELL, map.rows * map.CELL))


## Tutto e subito (partita appena caricata, o cella per cella la prima volta).
func refresh() -> void:
	if map == null or map.cols == 0:
		return
	_busy.clear()
	_now.resize(map.explored.size())
	for i in range(_now.size()):
		_now[i] = 255 if map.explored[i] != 0 else 0
	_img = Image.create_from_data(map.cols, map.rows, false, Image.FORMAT_R8, _now)
	_tex = ImageTexture.create_from_image(_img)
	RenderingServer.global_shader_parameter_set(&"drawn_map", _tex)


## La mappa ha scoperto qualcosa: le celle nuove cominciano a colorarsi.
func note() -> void:
	for i in range(_now.size()):
		if map.explored[i] != 0 and _now[i] == 0 and not _busy.has(i):
			_busy[i] = 0.0


func _process(delta: float) -> void:
	if _busy.is_empty():
		return
	for i: int in _busy.keys():
		var v := minf(255.0, float(_busy[i]) + 255.0 * delta / SECS)
		_now[i] = maxi(1, int(v))
		if v >= 255.0:
			_busy.erase(i)
		else:
			_busy[i] = v
	_img.set_data(map.cols, map.rows, false, Image.FORMAT_R8, _now)
	_tex.update(_img)


func _exit_tree() -> void:
	show_all()
