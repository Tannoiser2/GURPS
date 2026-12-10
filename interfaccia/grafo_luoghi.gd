class_name GrafoLuoghi
extends Control
## La rete dei luoghi: un cerchio per luogo, una linea per uscita.
## Se i luoghi hanno una posizione sulla mappa, la si usa; altrimenti si
## dispongono in cerchio, una zona accanto all'altra.

signal luogo_scelto(id: String)

const RAGGIO := 22.0

var avventura: Dictionary
var _posizioni: Dictionary = {}


func _init(a: Dictionary) -> void:
	avventura = a
	custom_minimum_size = Vector2(300, 260)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)


func _calcola() -> void:
	_posizioni.clear()
	var zone: Array = []
	for id in avventura.get("luoghi", {}):
		var z: String = str(avventura["luoghi"][id].get("zona", ""))
		if not zone.has(z):
			zone.append(z)
	var larghezza: float = size.x / maxi(zone.size(), 1)
	for zi in range(zone.size()):
		var ids: Array = []
		for id in avventura["luoghi"]:
			if str(avventura["luoghi"][id].get("zona", "")) == zone[zi]:
				ids.append(id)
		var centro := Vector2(larghezza * (zi + 0.5), size.y * 0.5)
		var r: float = minf(larghezza, size.y) * 0.36
		for i in range(ids.size()):
			var angolo: float = TAU * i / maxi(ids.size(), 1) - PI / 2
			_posizioni[ids[i]] = centro + (Vector2(cos(angolo), sin(angolo)) * r if ids.size() > 1 else Vector2.ZERO)


func _draw() -> void:
	_calcola()
	var font: Font = Stile.INTERFACCIA
	var luoghi: Dictionary = avventura.get("luoghi", {})
	for id in luoghi:
		for u in luoghi[id].get("uscite", []):
			var verso: String = str(u.get("verso", ""))
			if not _posizioni.has(verso):
				continue
			var colore := Color(Stile.TENUE, 0.7)
			if u.has("condizione"):
				draw_dashed_line(_posizioni[id], _posizioni[verso], Stile.ACCENTO, 2.0, 8.0)
			else:
				draw_line(_posizioni[id], _posizioni[verso], colore, 2.0, true)
	var iniziale: String = str(avventura.get("inizio", {}).get("luogo", ""))
	for id in _posizioni:
		var p: Vector2 = _posizioni[id]
		var azioni: int = avventura.get("azioni", []).filter(func(a): return a.get("luogo", "") == id).size()
		draw_circle(p, RAGGIO, Stile.ACCENTO if id == iniziale else Color("1a2529"))
		draw_arc(p, RAGGIO, 0, TAU, 32, Stile.TESTO, 2.0, true)
		var numero: String = str(azioni)
		draw_string(font, p + Vector2(-font.get_string_size(numero, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x / 2, 5), numero, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Stile.SU_ACCENTO if id == iniziale else Stile.TESTO)
		var nome: String = str(luoghi[id].get("nome", id))
		var misura: Vector2 = font.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		draw_rect(Rect2(p + Vector2(-misura.x / 2 - 4, RAGGIO + 3), Vector2(misura.x + 8, 18)), Color("0b1113", 0.85))
		draw_string(font, p + Vector2(-misura.x / 2, RAGGIO + 17), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Stile.TESTO)


func _gui_input(evento: InputEvent) -> void:
	var punto: Vector2 = Vector2.INF
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		punto = evento.position
	elif evento is InputEventScreenTouch and evento.pressed:
		punto = evento.position
	if punto == Vector2.INF:
		return
	for id in _posizioni:
		if punto.distance_to(_posizioni[id]) <= RAGGIO + 6:
			luogo_scelto.emit(id)
			return
