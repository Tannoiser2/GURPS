class_name LancioDadi
extends Control
## Il lancio dei dadi sul telefono: due (o tre) dadi a dieci facce aspettano
## in mezzo allo schermo; un tocco li lancia, rotolano, rimbalzano sui bordi
## e si fermano sul risultato del tiro. Poi il risultato si aggancia
## all'azione: riuscito, fallito, e di che grado.
##
## Il tiro vero lo fa il motore (sempre con i suoi dadi): qui si guarda
## cadere. lancia() riceve il tiro gia' fatto e anima i dadi fino a quei
## valori.

## Il primo tocco: chi ha aperto il lancio fa il tiro e chiama lancia().
signal tira
signal chiuso

const LATO := 86.0
const DURATA := 1.4

var _titolo: String = ""
var _sotto: String = ""
var _dadi: Array = []      # [{pos, vel, giro, valore, finale, decine}]
var _tempo: float = -1.0
var _esito: String = ""
var _colore_esito: Color = Stile.TESTO
var _pronto: bool = false
var _chiesto: bool = false
var _caso := RandomNumberGenerator.new()


func _init(titolo: String, sotto: String, quante_decine: int, quanti_d6: int = 0) -> void:
	_titolo = titolo
	_sotto = sotto
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_caso.randomize()
	if quanti_d6 > 0:
		# GURPS: dadi da sei.
		for i in range(quanti_d6):
			_dadi.append({"d6": true, "decine": false, "valore": _caso.randi_range(1, 6), "finale": 1, "pos": Vector2.ZERO, "vel": Vector2.ZERO, "giro": 0.0, "angolo": 0.0})
		resized.connect(_disponi)
		return
	# Le decine (00-90) e le unita' (0-9).
	for i in range(quante_decine):
		_dadi.append({"decine": true, "valore": _caso.randi_range(0, 9), "finale": 0, "pos": Vector2.ZERO, "vel": Vector2.ZERO, "giro": 0.0, "angolo": 0.0})
	_dadi.append({"decine": false, "valore": _caso.randi_range(0, 9), "finale": 0, "pos": Vector2.ZERO, "vel": Vector2.ZERO, "giro": 0.0, "angolo": 0.0})
	resized.connect(_disponi)


func _ready() -> void:
	_disponi()


func _disponi() -> void:
	var n: int = _dadi.size()
	for i in range(n):
		_dadi[i]["casa"] = Vector2(size.x / 2.0 + (i - (n - 1) / 2.0) * (LATO + 24.0), size.y * 0.5)
		if _tempo < 0.0:
			_dadi[i]["pos"] = _dadi[i]["casa"]
	queue_redraw()


## Il tiro e' fatto: i dadi rotolano fino a questi valori.
func lancia(unita: int, decine: Array, esito: String, riuscito: bool) -> void:
	# Il motore puo' aver tirato piu' o meno decine del previsto (dadi bonus o penalita').
	var quante: int = _dadi.filter(func(x): return x["decine"]).size()
	if quante != decine.size():
		var centro: Vector2 = size / 2.0
		_dadi = []
		for i in range(decine.size()):
			_dadi.append({"decine": true, "valore": 0, "finale": 0, "pos": centro, "vel": Vector2.ZERO, "giro": 0.0, "angolo": 0.0})
		_dadi.append({"decine": false, "valore": 0, "finale": 0, "pos": centro, "vel": Vector2.ZERO, "giro": 0.0, "angolo": 0.0})
		_disponi()
	_esito = esito
	_colore_esito = Color("8fc07f") if riuscito else Color("e07a5f")
	var k: int = 0
	for d in _dadi:
		if d["decine"]:
			d["finale"] = int(decine[k]) if k < decine.size() else 0
			k += 1
		else:
			d["finale"] = unita
		d["vel"] = Vector2(_caso.randf_range(-1.0, 1.0), _caso.randf_range(-1.0, -0.3)).normalized() * _caso.randf_range(900.0, 1300.0)
		d["giro"] = _caso.randf_range(-14.0, 14.0)
	_tempo = 0.0
	_pronto = false


## GURPS: i tre dadi da sei rotolano fino a questi valori.
func lancia_d6(valori: Array, esito: String, riuscito: bool) -> void:
	_esito = esito
	_colore_esito = Color("8fc07f") if riuscito else Color("e07a5f")
	for i in range(_dadi.size()):
		var d: Dictionary = _dadi[i]
		d["finale"] = int(valori[i]) if i < valori.size() else 1
		d["vel"] = Vector2(_caso.randf_range(-1.0, 1.0), _caso.randf_range(-1.0, -0.3)).normalized() * _caso.randf_range(900.0, 1300.0)
		d["giro"] = _caso.randf_range(-14.0, 14.0)
	_tempo = 0.0
	_pronto = false


func _process(delta: float) -> void:
	if _tempo < 0.0 or _pronto:
		return
	_tempo += delta
	var frenata: float = clampf(1.0 - _tempo / DURATA, 0.0, 1.0)
	var bordo: float = LATO * 0.6
	for d in _dadi:
		d["pos"] += d["vel"] * delta * frenata
		d["angolo"] += d["giro"] * delta * frenata
		# Rimbalzi sui bordi dello schermo.
		if d["pos"].x < bordo or d["pos"].x > size.x - bordo:
			d["vel"].x = -d["vel"].x
			d["pos"].x = clampf(d["pos"].x, bordo, size.x - bordo)
		if d["pos"].y < bordo + 80.0 or d["pos"].y > size.y - bordo - 120.0:
			d["vel"].y = -d["vel"].y
			d["pos"].y = clampf(d["pos"].y, bordo + 80.0, size.y - bordo - 120.0)
		# Le facce cambiano mentre rotola, poi si ferma sul risultato.
		if frenata > 0.15:
			if _caso.randf() < 0.5 * frenata:
				d["valore"] = _caso.randi_range(1, 6) if d.get("d6", false) else _caso.randi_range(0, 9)
		else:
			d["valore"] = d["finale"]
			d["angolo"] = lerpf(d["angolo"], roundf(d["angolo"] / TAU) * TAU, 0.2)
		# Verso la fine i dadi scivolano al centro, vicini, per leggerli bene.
		if frenata < 0.35:
			d["pos"] = d["pos"].lerp(d["casa"], 0.12)
	if _tempo >= DURATA:
		for d in _dadi:
			d["valore"] = d["finale"]
			d["angolo"] = 0.0
		_pronto = true
	queue_redraw()


func _gui_input(evento: InputEvent) -> void:
	var tocco: bool = (evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT and not evento.pressed) or (evento is InputEventScreenTouch and not evento.pressed)
	if not tocco:
		return
	accept_event()
	if not _chiesto:
		_chiesto = true
		tira.emit()
	elif _pronto:
		chiuso.emit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.07, 0.94))
	var font: Font = Stile.TITOLI if Stile.TITOLI != null else get_theme_default_font()
	var corpo: Font = get_theme_default_font()
	_testo_centrato(font, _titolo, Vector2(size.x / 2.0, 120.0), 24, Stile.ACCENTO, size.x - 24.0)
	_testo_centrato(corpo, _sotto, Vector2(size.x / 2.0, 152.0), 15, Stile.TENUE, size.x - 24.0)
	for d in _dadi:
		_disegna_dado(d, font)
	var riga: String = "Tocca per lanciare" if _tempo < 0.0 else ("" if not _pronto else _esito)
	if not riga.is_empty():
		_testo_centrato(font, riga, Vector2(size.x / 2.0, size.y - 92.0), 26, _colore_esito if _pronto else Stile.TESTO, size.x - 24.0)
	if _pronto and _tempo >= 0.0:
		_testo_centrato(corpo, "Tocca per tornare al racconto", Vector2(size.x / 2.0, size.y - 56.0), 14, Stile.TENUE, size.x - 24.0)


## Un dado a dieci facce visto dall'alto: un rombo allungato, la faccia scura,
## il numero chiaro. Le decine mostrano 00-90.
func _disegna_dado(d: Dictionary, font: Font) -> void:
	if d.get("d6", false):
		_disegna_d6(d)
		return
	var centro: Vector2 = d["pos"]
	var a: float = d["angolo"]
	var punti := PackedVector2Array()
	for v in [Vector2(0, -0.62), Vector2(0.5, -0.12), Vector2(0.36, 0.42), Vector2(0, 0.56), Vector2(-0.36, 0.42), Vector2(-0.5, -0.12)]:
		punti.append(centro + (v * LATO).rotated(a))
	var ombra := PackedVector2Array()
	for p in punti:
		ombra.append(p + Vector2(4, 6))
	draw_colored_polygon(ombra, Color(0, 0, 0, 0.45))
	draw_colored_polygon(punti, Color("3b2a1c") if d["decine"] else Color("6b2e22"))
	var chiuso := punti.duplicate()
	chiuso.append(punti[0])
	draw_polyline(chiuso, Stile.OTTONE, 2.0, true)
	# Gli spigoli interni, per dare volume.
	draw_line(punti[0], centro + (Vector2(0, 0.08) * LATO).rotated(a), Color(Stile.OTTONE, 0.35), 1.0, true)
	draw_line(punti[2], centro + (Vector2(0, 0.08) * LATO).rotated(a), Color(Stile.OTTONE, 0.35), 1.0, true)
	draw_line(punti[4], centro + (Vector2(0, 0.08) * LATO).rotated(a), Color(Stile.OTTONE, 0.35), 1.0, true)
	var testo: String = ("%d0" % d["valore"]) if d["decine"] else str(d["valore"])
	if d["decine"] and d["valore"] == 0:
		testo = "00"
	_testo_centrato(font, testo, centro + Vector2(0, -4).rotated(a), 26, Stile.PERGAMENA, LATO)


## Un dado da sei: quadrato smussato rosso con i punti chiari.
func _disegna_d6(d: Dictionary) -> void:
	var centro: Vector2 = d["pos"]
	var a: float = d["angolo"]
	var lato: float = LATO * 0.82
	var punti := PackedVector2Array()
	var r: float = 0.16
	for k in range(4):
		var base: float = k * PI / 2.0
		for j in range(5):
			var t: float = base + j * (PI / 2.0) / 4.0
			var c: Vector2 = Vector2(signf(cos(base + PI / 4.0)), signf(sin(base + PI / 4.0))) * (0.5 - r)
			punti.append(centro + ((c + Vector2(cos(t), sin(t)) * r) * lato).rotated(a))
	var ombra := PackedVector2Array()
	for p in punti:
		ombra.append(p + Vector2(4, 6))
	draw_colored_polygon(ombra, Color(0, 0, 0, 0.45))
	draw_colored_polygon(punti, Color("b3261e"))
	var chiuso := punti.duplicate()
	chiuso.append(punti[0])
	draw_polyline(chiuso, Color("5e130e"), 2.0, true)
	var posti := {1: [Vector2.ZERO], 2: [Vector2(-1, -1), Vector2(1, 1)], 3: [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)],
		4: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)], 5: [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)],
		6: [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]}
	for p in posti[clampi(int(d["valore"]), 1, 6)]:
		draw_circle(centro + (p * lato * 0.26).rotated(a), lato * 0.085, Color("f4efe6"), true, -1.0, true)


func _testo_centrato(font: Font, testo: String, centro: Vector2, corpo: int, colore: Color, larghezza: float) -> void:
	if testo.is_empty():
		return
	# Un titolo lungo si stringe invece di uscire dallo schermo.
	while corpo > 13 and font.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x > larghezza:
		corpo -= 1
	if font.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x > larghezza:
		while testo.length() > 4 and font.get_string_size(testo + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x > larghezza:
			testo = testo.substr(0, testo.length() - 1)
		testo = testo.strip_edges() + "..."
	var misura: Vector2 = font.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo)
	var w: float = minf(misura.x, larghezza)
	draw_string(font, Vector2(centro.x - w / 2.0, centro.y + corpo * 0.35), testo, HORIZONTAL_ALIGNMENT_CENTER, larghezza if misura.x > larghezza else -1, corpo, colore)
