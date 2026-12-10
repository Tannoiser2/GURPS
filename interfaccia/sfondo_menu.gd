class_name SfondoMenu
extends Control
## Lo sfondo del menu: il tavolo del Master visto dall'alto. Una mappa a
## esagoni con terreni sbiaditi, una scheda del personaggio di traverso e tre
## dadi da sei rossi. Tutto disegnato, si adatta a ogni schermo.

## Larghezza a destra occupata dal menu: scheda e dadi stanno nel resto.
var spazio_menu: float = 0.0:
	set(v):
		spazio_menu = v
		queue_redraw()

const TERRENI := [Color("2b4a5e"), Color("33503a"), Color("3d5a3f"), Color("5a5a44"), Color("4a4f57"), Color("2f5466")]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Stile.FONDO)
	var lato: float = clampf(size.x / 26.0, 26.0, 54.0)
	_mappa(lato)
	var libero: float = maxf(size.x - spazio_menu, size.x * 0.5)
	_scheda(Vector2(maxf(libero * 0.24, lato * 3.6), size.y * 0.6), lato)
	var d: float = lato * 1.5
	var x: float = libero * 0.55
	_dado(Vector2(x, size.y * 0.8), d, 0.35, 6)
	_dado(Vector2(x + d * 1.35, size.y * 0.8 + d * 0.25), d, -0.2, 5)
	_dado(Vector2(x + d * 0.55, size.y * 0.8 - d * 1.1), d, 0.9, 3)


## Mappa a esagoni (punta in alto). I terreni vengono da un rumore fisso,
## cosi' la mappa e' sempre la stessa.
func _mappa(lato: float) -> void:
	var w: float = sqrt(3.0) * lato
	var h: float = lato * 1.5
	var righe: int = int(size.y / h) + 2
	var colonne: int = int(size.x / w) + 2
	var rumore := FastNoiseLite.new()
	rumore.seed = 7
	rumore.frequency = 0.09
	for r in range(-1, righe):
		for c in range(-1, colonne):
			var centro := Vector2(c * w + (w / 2.0 if r % 2 != 0 else 0.0), r * h)
			var v: float = (rumore.get_noise_2d(c, r) + 1.0) / 2.0
			var tinta: Color = TERRENI[clampi(int(v * TERRENI.size()), 0, TERRENI.size() - 1)]
			var punti := PackedVector2Array()
			for k in range(6):
				var a: float = deg_to_rad(60.0 * k - 30.0)
				punti.append(centro + Vector2(cos(a), sin(a)) * lato)
			draw_colored_polygon(punti, Color(tinta, 0.55))
			punti.append(punti[0])
			draw_polyline(punti, Color(Stile.OTTONE, 0.16), 1.0, true)


## Una scheda del personaggio appoggiata storta sul tavolo.
func _scheda(centro: Vector2, lato: float) -> void:
	var dim := Vector2(lato * 6.0, lato * 7.6)
	var t := Transform2D(-0.16, centro)
	draw_set_transform_matrix(t)
	draw_rect(Rect2(-dim / 2.0 + Vector2(8, 10), dim), Color(0, 0, 0, 0.4))
	draw_rect(Rect2(-dim / 2.0, dim), Color(Stile.PERGAMENA, 0.9))
	var x0: float = -dim.x / 2.0 + dim.x * 0.08
	var x1: float = dim.x / 2.0 - dim.x * 0.08
	var y: float = -dim.y / 2.0 + dim.y * 0.08
	draw_rect(Rect2(Vector2(x0, y), Vector2(x1 - x0, dim.y * 0.07)), Color(Stile.ACCENTO, 0.85))
	y += dim.y * 0.12
	# Quattro caselle degli attributi.
	var casella: float = (x1 - x0 - 3 * 6.0) / 4.0
	for k in range(4):
		draw_rect(Rect2(Vector2(x0 + k * (casella + 6.0), y), Vector2(casella, casella * 0.8)), Color(Stile.INCHIOSTRO, 0.7), false, 1.5)
	y += casella * 0.8 + dim.y * 0.06
	while y < dim.y / 2.0 - dim.y * 0.06:
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(Stile.INCHIOSTRO_TENUE, 0.5), 1.0)
		y += dim.y * 0.055
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _dado(centro: Vector2, lato: float, angolo: float, valore: int) -> void:
	draw_set_transform_matrix(Transform2D(angolo, centro))
	var r := Rect2(-Vector2(lato, lato) / 2.0, Vector2(lato, lato))
	draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.45))
	var faccia := StyleBoxFlat.new()
	faccia.bg_color = Color("b3261e")
	faccia.border_color = Color("5e130e")
	faccia.set_border_width_all(2)
	faccia.set_corner_radius_all(int(lato * 0.18))
	faccia.anti_aliasing = true
	draw_style_box(faccia, r)
	var posti := {3: [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)],
		5: [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)],
		6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]}
	for p in posti.get(valore, [Vector2.ZERO]):
		draw_circle(p * lato * 0.26, lato * 0.085, Color("f4efe6"), true, -1.0, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
