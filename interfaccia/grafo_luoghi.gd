class_name GrafoLuoghi
extends Control
## La rete dei luoghi: una casella per luogo, una linea per uscita. I luoghi
## collegati stanno vicini, quelli della stessa zona hanno lo stesso colore.
## Rotella o due dita ingrandiscono, un dito sposta.

signal luogo_scelto(id: String)

const TINTE := ["7fa6cf", "8cc084", "d9a84e", "b48ad0", "5fb8b0", "d68a6a", "a3aebb", "c9c46a"]

var avventura: Dictionary
var irraggiungibili: Array = []
var _posti: Dictionary = {}      # id -> Vector2 fra 0 e 1
var _caselle: Dictionary = {}    # id -> Rect2 sullo schermo
var _zoom: float = 1.0
var _sposta: Vector2 = Vector2.ZERO
var _tocco := ToccoMappa.new()
var _premuto: Vector2 = Vector2.INF


func _init(a: Dictionary) -> void:
	avventura = a
	custom_minimum_size = Vector2(300, 260)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(queue_redraw)


## Le caselle si respingono e le uscite le tirano, partendo da un cerchio per zona.
func _calcola() -> void:
	var luoghi: Dictionary = avventura.get("luoghi", {})
	var ids: Array = luoghi.keys()
	var forma := Vector2(size.x / maxf(size.y, 1.0), 1.0)
	# Le caselle sono larghe: in orizzontale serve piu' spazio.
	var stretto := Vector2(1.0, 2.1)
	var p: Dictionary = {}
	for i in range(ids.size()):
		var t: float = TAU * i / maxi(ids.size(), 1)
		p[ids[i]] = Vector2(cos(t), sin(t)) * 0.4 * (0.7 + 0.3 * ((i * 7) % 5) / 4.0) * forma
	var archi: Array = []
	for id in ids:
		for u in luoghi[id].get("uscite", []):
			if p.has(str(u.get("verso", ""))) and str(u["verso"]) != id:
				archi.append([id, str(u["verso"])])
	archi.append_array(_passaggi())
	var k: float = 0.85 * sqrt(forma.x / maxi(ids.size(), 1))
	for giro in range(260):
		var caldo: float = 0.09 * (1.0 - giro / 260.0) + 0.002
		var f: Dictionary = {}
		for id in ids:
			f[id] = -p[id] * 0.35
		for i in range(ids.size()):
			for j in range(i + 1, ids.size()):
				var d: Vector2 = (p[ids[i]] - p[ids[j]]) * stretto
				var l: float = maxf(d.length(), 0.01)
				var spinta: Vector2 = d / l * k * k / l
				f[ids[i]] += spinta
				f[ids[j]] -= spinta
		for a in archi:
			var d: Vector2 = p[a[0]] - p[a[1]]
			var tira: Vector2 = d * d.length() / k * 0.5
			f[a[0]] -= tira
			f[a[1]] += tira
		for id in ids:
			p[id] += f[id].limit_length(caldo)
	var minimo := Vector2.INF
	var massimo := -Vector2.INF
	for id in ids:
		minimo = minimo.min(p[id])
		massimo = massimo.max(p[id])
	var ampio: Vector2 = (massimo - minimo).max(Vector2(0.01, 0.01))
	for id in ids:
		_posti[id] = (p[id] - minimo) / ampio
	_separa(ids)


## Le caselle che si coprono si scostano, senza uscire dal quadro.
func _separa(ids: Array) -> void:
	var campo: Vector2 = size - Vector2(156, 52)
	var c: Dictionary = {}
	var largo: Dictionary = {}
	for id in ids:
		c[id] = _posti[id] * campo
		largo[id] = Stile.INTERFACCIA.get_string_size(_scritta(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 24.0
	for giro in range(160):
		var mosso: bool = false
		for i in range(ids.size()):
			for j in range(i + 1, ids.size()):
				var d: Vector2 = c[ids[i]] - c[ids[j]]
				var manca := Vector2((largo[ids[i]] + largo[ids[j]]) * 0.5 - absf(d.x), 36.0 - absf(d.y))
				if manca.x <= 0.0 or manca.y <= 0.0:
					continue
				mosso = true
				var via := Vector2(0, manca.y * (0.5 if d.y >= 0.0 else -0.5)) if manca.y < manca.x * 0.6 else Vector2(manca.x * (0.5 if d.x >= 0.0 else -0.5), 0)
				c[ids[i]] += via * 0.7
				c[ids[j]] -= via * 0.7
		for id in ids:
			c[id] = c[id].clamp(Vector2.ZERO, campo)
		if not mosso:
			break
	for id in ids:
		_posti[id] = c[id] / campo


func _scritta(id: String) -> String:
	var nome: String = str(avventura["luoghi"][id].get("nome", id))
	if nome.length() > 24:
		nome = nome.left(22) + "..."
	return "%s  %d" % [nome, avventura.get("azioni", []).filter(func(a): return a.get("luogo", "") == id).size()]


## I passaggi che non sono uscite: azioni che portano il gruppo altrove.
func _passaggi() -> Array:
	var trovati: Array = []
	for a in avventura.get("azioni", []):
		var verso: Array = []
		_cerca_sposta(a.get("esiti", {}), verso)
		for v in verso:
			if avventura["luoghi"].has(a.get("luogo", "")) and avventura["luoghi"].has(v) and a["luogo"] != v:
				trovati.append([a["luogo"], v])
	return trovati


func _cerca_sposta(nodo: Variant, esito: Array) -> void:
	if typeof(nodo) == TYPE_DICTIONARY:
		if nodo.has("sposta"):
			esito.append(str(nodo["sposta"]))
		for k in nodo:
			_cerca_sposta(nodo[k], esito)
	elif typeof(nodo) == TYPE_ARRAY:
		for x in nodo:
			_cerca_sposta(x, esito)


func _dove(id: String) -> Vector2:
	var bordo := Vector2(78, 26)
	return (bordo + _posti[id] * (size - bordo * 2.0) - size * 0.5) * _zoom + size * 0.5 + _sposta


func _draw() -> void:
	if _posti.is_empty() and size.y > 50:
		_calcola()
	var font: Font = Stile.INTERFACCIA
	var luoghi: Dictionary = avventura.get("luoghi", {})
	var zone: Array = []
	for id in luoghi:
		if not zone.has(str(luoghi[id].get("zona", ""))):
			zone.append(str(luoghi[id].get("zona", "")))
	for id in _posti:
		for u in luoghi[id].get("uscite", []):
			var verso: String = str(u.get("verso", ""))
			if not _posti.has(verso):
				continue
			var ritorno: bool = luoghi[verso].get("uscite", []).any(func(x): return str(x.get("verso", "")) == id)
			var a: Vector2 = _dove(id)
			var b: Vector2 = _dove(verso)
			if u.has("condizione") and not u["condizione"].is_empty():
				draw_dashed_line(a, b, Color(Stile.ACCENTO, 0.9), 2.0, 8.0)
			elif not ritorno or id < verso:
				draw_line(a, b, Color(Stile.TENUE, 0.55), 2.0, true)
			if not ritorno:
				# Di sola andata: una freccia a due terzi della strada.
				var m: Vector2 = a.lerp(b, 0.62)
				var v: Vector2 = (b - a).normalized() * 9.0
				draw_colored_polygon(PackedVector2Array([m + v, m - v * 0.6 + v.orthogonal() * 0.7, m - v * 0.6 - v.orthogonal() * 0.7]), Stile.TESTO)
	for a in _passaggi():
		var da: Vector2 = _dove(a[0])
		var fino: Vector2 = _dove(a[1])
		draw_dashed_line(da, fino, Color(Stile.OTTONE, 0.6), 1.5, 4.0)
	var iniziale: String = str(avventura.get("inizio", {}).get("luogo", ""))
	_caselle.clear()
	for id in _posti:
		var nome: String = _scritta(id)
		var misura: Vector2 = font.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		var r := Rect2(_dove(id) - Vector2(misura.x * 0.5 + 8, 13), Vector2(misura.x + 16, 26))
		_caselle[id] = r
		var tinta := Color(TINTE[zone.find(str(luoghi[id].get("zona", ""))) % TINTE.size()])
		var fuori: bool = irraggiungibili.has(id)
		draw_rect(r, Stile.ACCENTO if id == iniziale else (Color("4a1d18") if fuori else Stile.PANNELLO))
		draw_rect(r, Stile.FALLITO if fuori else tinta, false, 2.0)
		draw_string(font, r.position + Vector2(8, 17), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Stile.SU_ACCENTO if id == iniziale else Stile.TESTO)


func _ingrandisci(fattore: float, attorno: Vector2) -> void:
	var nuovo: float = clampf(_zoom * fattore, 1.0, 5.0)
	_sposta = attorno - size * 0.5 - (attorno - size * 0.5 - _sposta) * nuovo / _zoom
	_zoom = nuovo
	if _zoom == 1.0:
		_sposta = Vector2.ZERO
	queue_redraw()


func _gui_input(evento: InputEvent) -> void:
	var g: Dictionary = _tocco.evento(evento)
	if not g.is_empty():
		accept_event()
		if evento is InputEventScreenDrag:
			_sposta += g["sposta"]
			if g["dita"] >= 2:
				_ingrandisci(g["zoom"], g["centro"])
			queue_redraw()
		elif g["clic"]:
			_tocca(evento.position)
		return
	if ToccoMappa.mouse_finto(evento):
		return
	if evento is InputEventMouseButton:
		if evento.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and evento.pressed:
			_ingrandisci(1.15 if evento.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15, evento.position)
			accept_event()
		elif evento.button_index == MOUSE_BUTTON_LEFT:
			if evento.pressed:
				_premuto = evento.position
			elif _premuto.distance_to(evento.position) < 8.0:
				_tocca(evento.position)
	elif evento is InputEventMouseMotion and evento.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_sposta += evento.relative
		queue_redraw()


func _tocca(punto: Vector2) -> void:
	for id in _caselle:
		if _caselle[id].grow(5).has_point(punto):
			luogo_scelto.emit(id)
			return
