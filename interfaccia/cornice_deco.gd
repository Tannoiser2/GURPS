class_name CorniceDeco
extends Control
## Cornice da manuale tecnico disegnata sopra un pannello: filetto con gli
## angoli smussati, un filetto interno sottile e tacche da righello sui lati
## lunghi. Non intercetta il mouse. Si aggiunge come ultimo figlio.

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
	var tenue := Color(colore, colore.a * 0.4)
	draw_rect(r.grow(-5), tenue, false, 1.0)
	# Filetto esterno con gli angoli tagliati a 45 gradi.
	var a: float = angolo * 0.8
	var p: Vector2 = r.position
	var e: Vector2 = r.end
	var punti := PackedVector2Array([
		Vector2(p.x + a, p.y), Vector2(e.x - a, p.y), Vector2(e.x, p.y + a), Vector2(e.x, e.y - a),
		Vector2(e.x - a, e.y), Vector2(p.x + a, e.y), Vector2(p.x, e.y - a), Vector2(p.x, p.y + a), Vector2(p.x + a, p.y)])
	draw_polyline(punti, colore, 1.5, true)
	# Tacche da righello in alto e in basso, piu' lunghe ogni cinque.
	var passo: float = 12.0
	var n: int = int((r.size.x - a * 4) / passo)
	var x0: float = r.get_center().x - n * passo / 2.0
	for i in range(n + 1):
		var lunga: bool = i % 5 == 0
		var x: float = x0 + i * passo
		var l: float = 5.0 if lunga else 2.5
		draw_line(Vector2(x, p.y), Vector2(x, p.y + l), tenue if not lunga else colore, 1.0)
		draw_line(Vector2(x, e.y), Vector2(x, e.y - l), tenue if not lunga else colore, 1.0)
	# Un piccolo quadrato rosso nell'angolo in alto a sinistra, come un segno di registro.
	draw_rect(Rect2(p + Vector2(a * 0.35, a * 0.35) - Vector2(2.5, 2.5), Vector2(5, 5)), Stile.ACCENTO)
