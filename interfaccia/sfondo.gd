class_name SfondoDeco
extends ColorRect
## Lo sfondo di tutto il gioco: legno scuro quasi nero, un alone di lampada
## e un ventaglio art deco appena accennato dietro al centro.


func _init() -> void:
	color = Stile.FONDO
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	var centro := Vector2(size.x * 0.5, size.y * 1.05)
	var raggio: float = size.length() * 0.9
	# Ventaglio di raggi.
	var n: int = 36
	for i in range(n):
		var a0: float = PI + PI * i / n
		var a1: float = PI + PI * (i + 0.5) / n
		var tinta := Color(Stile.OTTONE, 0.025 if i % 2 == 0 else 0.0)
		if tinta.a > 0:
			draw_colored_polygon(PackedVector2Array([centro, centro + Vector2(cos(a0), sin(a0)) * raggio, centro + Vector2(cos(a1), sin(a1)) * raggio]), tinta)
	# Archi concentrici.
	for k in range(1, 6):
		draw_arc(centro, size.y * 0.22 * k, PI, TAU, 96, Color(Stile.OTTONE, 0.05), 1.0, true)
	# Vignettatura ai bordi.
	for k in range(12):
		var spessore: float = 6.0
		draw_rect(Rect2(Vector2(k * spessore, k * spessore), size - Vector2(k * spessore, k * spessore) * 2), Color(0, 0, 0, 0.05), false, spessore)
