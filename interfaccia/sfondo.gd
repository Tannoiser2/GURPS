class_name SfondoDeco
extends ColorRect
## Lo sfondo di tutto il gioco: il tavolo del Master, blu notte, con una
## griglia di carta millimetrata appena accennata e un alone di luce al centro.


func _init() -> void:
	color = Stile.FONDO
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	# Alone di luce al centro.
	var centro: Vector2 = size * Vector2(0.5, 0.45)
	var raggio: float = size.length() * 0.55
	for k in range(10, 0, -1):
		draw_circle(centro, raggio * k / 10.0, Color(Stile.OTTONE, 0.006))
	# Carta millimetrata: righe fini ogni 16 px, piu' marcate ogni 80.
	var passo: float = 16.0
	var x: float = 0.0
	var i: int = 0
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(Stile.OTTONE, 0.07 if i % 5 == 0 else 0.025), 1.0)
		x += passo
		i += 1
	var y: float = 0.0
	i = 0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(Stile.OTTONE, 0.07 if i % 5 == 0 else 0.025), 1.0)
		y += passo
		i += 1
	# Vignettatura ai bordi.
	for k in range(12):
		var spessore: float = 6.0
		draw_rect(Rect2(Vector2(k * spessore, k * spessore), size - Vector2(k * spessore, k * spessore) * 2), Color(0, 0, 0, 0.05), false, spessore)
