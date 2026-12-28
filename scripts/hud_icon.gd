extends Control
## Icona dell'HUD disegnata a mano (cuore o fiaschetta). `color` = riempimento; il contorno scuro la stacca da ogni sfondo.

var kind := "heart"
var color := Color.WHITE:
	set(v):
		if v == color:
			return
		color = v
		queue_redraw()


func _draw() -> void:
	var outline := Color(0.05, 0.06, 0.1, 0.85)
	var shine := Color(1, 1, 1, 0.35 * color.a) if color.get_luminance() > 0.25 else Color(1, 1, 1, 0.0)
	var pts := PackedVector2Array()
	var w := size.x
	var h := size.y
	if kind == "heart":
		for i in range(28):
			var t := TAU * float(i) / 28.0
			var x := pow(sin(t), 3.0)
			var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) / 16.0
			pts.append(Vector2(w * 0.5 + x * w * 0.46, h * 0.46 + y * h * 0.46))
		_body(pts, outline)
		draw_circle(Vector2(w * 0.3, h * 0.32), w * 0.09, shine)
	elif kind == "bomb":
		for i in range(20):
			pts.append(Vector2(w * 0.46, h * 0.6) + Vector2.from_angle(TAU * i / 20.0) * w * 0.36)
		_body(pts, outline)
		draw_line(Vector2(w * 0.68, h * 0.34), Vector2(w * 0.86, h * 0.12), Color(0.85, 0.75, 0.55), 3.0, true)
		draw_circle(Vector2(w * 0.88, h * 0.1), w * 0.1, Color(1.0, 0.9, 0.5))
		draw_circle(Vector2(w * 0.34, h * 0.48), w * 0.08, shine)
	elif kind == "decoy":   # un robot ritagliato
		for q: Vector2 in [Vector2(0.18, 0.06), Vector2(0.82, 0.06), Vector2(0.82, 0.54), Vector2(0.66, 0.54), Vector2(0.72, 0.96), Vector2(0.56, 0.96), Vector2(0.5, 0.8), Vector2(0.44, 0.96), Vector2(0.28, 0.96), Vector2(0.34, 0.54), Vector2(0.18, 0.54)]:
			pts.append(Vector2(q.x * w, q.y * h))
		_body(pts, outline)
		draw_rect(Rect2(w * 0.28, h * 0.2, w * 0.44, h * 0.18), outline)
	elif kind == "hook":
		draw_line(Vector2(w * 0.5, 0), Vector2(w * 0.5, h * 0.62), color, 3.5, true)
		draw_arc(Vector2(w * 0.5, h * 0.58), w * 0.32, 0.15, PI - 0.15, 16, color, 4.0, true)
		draw_circle(Vector2(w * 0.5, h * 0.1), w * 0.11, color)
	else:
		for p: Vector2 in [Vector2(0.36, 0.06), Vector2(0.64, 0.06), Vector2(0.64, 0.34), Vector2(0.92, 0.6), Vector2(0.92, 0.84), Vector2(0.78, 0.97), Vector2(0.22, 0.97), Vector2(0.08, 0.84), Vector2(0.08, 0.6), Vector2(0.36, 0.34)]:
			pts.append(Vector2(p.x * w, p.y * h))
		_body(pts, outline)
		draw_rect(Rect2(w * 0.26, 0.0, w * 0.48, h * 0.13), Color(0.72, 0.56, 0.36))   # tappo
		draw_circle(Vector2(w * 0.32, h * 0.68), w * 0.09, shine)


func _body(pts: PackedVector2Array, outline: Color) -> void:
	draw_colored_polygon(pts, color)
	pts.append(pts[0])
	draw_polyline(pts, outline, 2.0, true)
