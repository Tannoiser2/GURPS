class_name CorniceDeco
extends Control
## Cornice art deco disegnata sopra un pannello: doppio filetto e angoli a
## gradini. Non intercetta il mouse. Si aggiunge come ultimo figlio.

var colore: Color = Stile.OTTONE
var rientro: float = 5.0
var angolo: float = 14.0


func _init(tinta: Color = Stile.OTTONE, margine: float = 5.0, lato_angolo: float = 14.0) -> void:
	colore = tinta
	rientro = margine
	angolo = lato_angolo
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	var r := Rect2(Vector2(rientro, rientro), size - Vector2(rientro, rientro) * 2)
	if r.size.x < angolo * 3 or r.size.y < angolo * 3:
		return
	var tenue := Color(colore, colore.a * 0.45)
	# Filetto interno sottile.
	draw_rect(r.grow(-4), tenue, false, 1.0)
	# Filetto esterno con gli angoli a gradini.
	var a: float = angolo
	var p: Vector2 = r.position
	var e: Vector2 = r.end
	var punti := PackedVector2Array([
		Vector2(p.x + a, p.y), Vector2(e.x - a, p.y), Vector2(e.x - a, p.y + a * 0.4), Vector2(e.x - a * 0.4, p.y + a * 0.4),
		Vector2(e.x - a * 0.4, p.y + a), Vector2(e.x, p.y + a), Vector2(e.x, e.y - a), Vector2(e.x - a * 0.4, e.y - a),
		Vector2(e.x - a * 0.4, e.y - a * 0.4), Vector2(e.x - a, e.y - a * 0.4), Vector2(e.x - a, e.y), Vector2(p.x + a, e.y),
		Vector2(p.x + a, e.y - a * 0.4), Vector2(p.x + a * 0.4, e.y - a * 0.4), Vector2(p.x + a * 0.4, e.y - a), Vector2(p.x, e.y - a),
		Vector2(p.x, p.y + a), Vector2(p.x + a * 0.4, p.y + a), Vector2(p.x + a * 0.4, p.y + a * 0.4), Vector2(p.x + a, p.y + a * 0.4),
		Vector2(p.x + a, p.y)])
	draw_polyline(punti, colore, 1.5, true)
	# Un piccolo rombo al centro dei lati lunghi.
	for x in [r.get_center().x]:
		for y in [p.y, e.y]:
			draw_colored_polygon(PackedVector2Array([Vector2(x, y - 4), Vector2(x + 7, y), Vector2(x, y + 4), Vector2(x - 7, y)]), colore)
