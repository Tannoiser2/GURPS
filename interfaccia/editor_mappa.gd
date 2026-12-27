class_name EditorMappa
extends Control
## Una mappa del modulo nell'editor, con i luoghi e la nebbia. Trascinando
## con il dito o col mouse si copre una nuova zona; toccando una zona la si
## sceglie per modificarla.

signal zona_disegnata(area: Array)
signal zona_scelta(id: String)
## Stanze: i muri della mappa. Si sceglie una stanza toccandola, si
## trascinano i suoi vertici, si aggiunge un vertice toccando un "+" a meta'
## di un lato; trascinando sul vuoto si disegna una stanza nuova.
signal stanza_scelta(id: String)
signal stanza_disegnata(area: Array)
signal stanze_cambiate
signal elimina_premuto

## Luoghi: si trascinano al loro posto; con "da_posare" si posa un luogo
## toccando la mappa.
signal luogo_spostato(id: String, dove: Vector2)
signal luogo_scelto(id: String)
## Bacchetta: si tocca dentro una stanza e i muri si trovano da soli.
signal bacchetta_toccata(dove: Vector2)
## Porte: si tocca il muro fra due stanze per metterne una, si trascinano.
signal porta_posata(dove: Vector2)
signal porta_scelta(id: String)
signal porta_spostata(id: String, dove: Vector2)

## Ingrandimento e spostamento della vista (rotella, due dita, tasto destro).
var zoom: float = 1.0
var spostamento: Vector2 = Vector2.ZERO
var bacchetta: bool = false
var da_posare: String = ""
var luogo: String = ""
var _tocco := ToccoMappa.new()
var _due_dita: bool = false
var _trascina_luogo: bool = false

## "zone" (nebbia a rettangoli), "stanze" (muri) o "luoghi".
var modo: String = "zone"
var porte: Array = []
var porta: String = ""
var _trascina_porta: String = ""
var stanze: Array = []
var stanza: String = ""
var vertice: int = -1
var _trascina_vertice: int = -1
const PRESA := 20.0

var immagine: Texture2D
## [{id, nome, pos: Vector2 in frazioni}]
var luoghi: Array = []
## Le zone di nebbia della mappa, come nel file dell'avventura.
var nebbia: Array = []
var scelta: String = ""
var _inizio: Vector2 = Vector2(-1, -1)
var _ora: Vector2 = Vector2(-1, -1)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_CLICK
	clip_contents = true
	resized.connect(queue_redraw)


## Il rettangolo in cui l'immagine sta intera, senza deformarsi.
func _quadro() -> Rect2:
	if immagine == null:
		return Rect2(Vector2.ZERO, size)
	var dim: Vector2 = immagine.get_size()
	var scala: float = minf(size.x / dim.x, size.y / dim.y)
	var esteso: Vector2 = dim * scala * zoom
	return Rect2((size - esteso) * 0.5 + spostamento, esteso)


## Ingrandisce tenendo fermo il punto "attorno" (in pixel della vista).
func ingrandisci(fattore: float, attorno: Vector2 = size * 0.5) -> void:
	var prima: Vector2 = (attorno - _quadro().position) / _quadro().size
	zoom = clampf(zoom * fattore, 1.0, 8.0)
	spostamento += attorno - (_quadro().position + prima * _quadro().size)
	_ferma()
	queue_redraw()


func _ferma() -> void:
	var limite: Vector2 = ((_quadro().size - size) * 0.5).max(Vector2.ZERO) + Vector2(20, 20) * (zoom - 1.0)
	spostamento = spostamento.clamp(-limite, limite)


func _in_frazioni(p: Vector2) -> Vector2:
	var q: Rect2 = _quadro()
	return ((p - q.position) / q.size).clamp(Vector2.ZERO, Vector2.ONE)


func _draw() -> void:
	var q: Rect2 = _quadro()
	draw_rect(Rect2(Vector2.ZERO, size), Stile.SCURO)
	if immagine != null:
		draw_texture_rect(immagine, q, false)
	var carattere: Font = Stile.INTERFACCIA
	if modo in ["stanze", "porte"]:
		_disegna_stanze(q, carattere)
	for n in (nebbia if modo == "zone" else []):
		var punti: PackedVector2Array = NebbiaMappa.punti_di(n, q.size)
		for k in range(punti.size()):
			punti[k] += q.position
		var ritaglio: bool = str(n.get("modo", "buio")) == "ritaglio"
		var colore: Color = Color(0.45, 0.2, 0.12, 0.55) if ritaglio else Color(0.03, 0.03, 0.05, 0.6)
		draw_colored_polygon(punti, colore)
		var bordo: PackedVector2Array = punti.duplicate()
		bordo.append(punti[0])
		draw_polyline(bordo, Stile.ACCENTO if n.get("id", "") == scelta else Stile.OTTONE, 3.0 if n.get("id", "") == scelta else 1.5)
		# Il nome della zona nell'angolo in alto a sinistra, su un cartellino.
		var angolo: Vector2 = punti[0]
		for p in punti:
			angolo = angolo.min(p)
		var scritta: String = "%s, %s" % [n.get("id", ""), "ritaglio" if ritaglio else "buio"]
		var misura: Vector2 = carattere.get_string_size(scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		draw_rect(Rect2(angolo + Vector2(3, 3), misura + Vector2(8, 6)), Color(Stile.FONDO, 0.85))
		draw_string(carattere, angolo + Vector2(7, 6 + misura.y * 0.8), scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Stile.TESTO)
	for l in luoghi:
		var p: Vector2 = q.position + Vector2(l["pos"]) * q.size
		var grande: float = 11.0 if modo == "luoghi" else 7.0
		draw_circle(p, grande, Stile.ACCENTO if modo != "luoghi" or l.get("id", "") == luogo else Stile.OTTONE)
		draw_circle(p, grande, Stile.SU_ACCENTO, false, 2.0)
		var misura: Vector2 = carattere.get_string_size(str(l["nome"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		draw_rect(Rect2(p + Vector2(grande + 2, -misura.y * 0.5 - 1), misura + Vector2(6, 2)), Color(Stile.FONDO, 0.82))
		draw_string(carattere, p + Vector2(grande + 5, misura.y * 0.3), str(l["nome"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Stile.TESTO)
	if modo == "porte":
		_disegna_porte(q)
	if _inizio.x >= 0 and _ora.x >= 0:
		var r := Rect2(_inizio, _ora - _inizio).abs()
		draw_rect(r, Color(Stile.ACCENTO, 0.25))
		draw_rect(r, Stile.ACCENTO, false, 2.0)


func _punti_stanza(st: Dictionary, q: Rect2) -> PackedVector2Array:
	var punti := PackedVector2Array()
	for p in st.get("punti", []):
		punti.append(q.position + Vector2(float(p[0]), float(p[1])) * q.size)
	return punti


func _stanza_scelta() -> Dictionary:
	for st in stanze:
		if str(st.get("id", "")) == stanza:
			return st
	return {}


func _disegna_stanze(q: Rect2, carattere: Font) -> void:
	for st in stanze:
		var punti: PackedVector2Array = _punti_stanza(st, q)
		if punti.size() < 3:
			continue
		var scelta_qui: bool = str(st.get("id", "")) == stanza
		draw_colored_polygon(punti, Color(Stile.ACCENTO, 0.3) if scelta_qui else Color(0.35, 0.55, 0.75, 0.22))
		var bordo: PackedVector2Array = punti.duplicate()
		bordo.append(punti[0])
		draw_polyline(bordo, Stile.ACCENTO if scelta_qui else Color(0.3, 0.5, 0.75, 0.95), 3.0 if scelta_qui else 2.0)
		if scelta_qui:
			for i in range(punti.size()):
				var medio: Vector2 = (punti[i] + punti[(i + 1) % punti.size()]) * 0.5
				draw_circle(medio, 6, Color(Stile.SU_ACCENTO, 0.85))
				draw_line(medio - Vector2(4, 0), medio + Vector2(4, 0), Stile.ACCENTO, 2.0)
				draw_line(medio - Vector2(0, 4), medio + Vector2(0, 4), Stile.ACCENTO, 2.0)
			for i in range(punti.size()):
				draw_circle(punti[i], 8 if i == vertice else 6, Stile.ACCENTO if i == vertice else Stile.TESTO)
				draw_circle(punti[i], 8 if i == vertice else 6, Stile.SU_ACCENTO, false, 2.0)


## Aperta: chiara. A chiave: scura con la toppa. Segreta: tratteggiata.
func _disegna_porte(q: Rect2) -> void:
	for p in porte:
		var c: Vector2 = q.position + Vector2(p["punto"][0], p["punto"][1]) * q.size
		var qui: bool = str(p.get("id", "")) == porta
		var modo_porta: String = str(p.get("modo", "aperta"))
		var r := Rect2(c - Vector2(9, 11), Vector2(18, 22))
		if qui:
			draw_rect(r.grow(5), Color(Stile.ACCENTO, 0.45))
		draw_rect(r, {"aperta": Color("e9dfc8"), "segreta": Color(0.12, 0.14, 0.18, 0.85)}.get(modo_porta, Color("7a4a22")))
		if modo_porta == "segreta":
			for lato in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
				draw_dashed_line(lato[0], lato[1], Color("e9dfc8"), 2.0, 4.0)
		else:
			draw_rect(r, Color("1b2733"), false, 2.0)
		if modo_porta in ["aperta", "segreta"]:
			draw_circle(c + Vector2(5, 1), 2.0, Color("1b2733") if modo_porta == "aperta" else Color("e9dfc8"))
		else:
			draw_circle(c - Vector2(0, 2), 3.0, Color("f0d27a"))
			draw_rect(Rect2(c - Vector2(1.5, 1), Vector2(3, 7)), Color("f0d27a"))


func _porta_a(dove: Vector2) -> String:
	var q: Rect2 = _quadro()
	var trovata: String = ""
	var distanza: float = 18.0
	for p in porte:
		var d: float = (q.position + Vector2(p["punto"][0], p["punto"][1]) * q.size).distance_to(dove)
		if d < distanza:
			distanza = d
			trovata = str(p["id"])
	return trovata


func _tocco_porte(premuto: bool, dove: Vector2) -> void:
	if premuto:
		_inizio = dove
		_trascina_porta = _porta_a(dove)
	elif _inizio.x >= 0:
		var mosso: bool = _inizio.distance_to(dove) > 6.0
		var quale: String = _trascina_porta
		_inizio = Vector2(-1, -1)
		_trascina_porta = ""
		if quale.is_empty():
			if not mosso:
				porta_posata.emit(_in_frazioni(dove))
		elif mosso:
			porta_spostata.emit(quale, _in_frazioni(dove))
		else:
			porta_scelta.emit(quale)


## Stanze: tocco, trascinamento di un vertice, "+" sui lati, stanza nuova.
func _tocco_stanze(premuto: bool, rilasciato: bool, dove: Vector2) -> bool:
	var q: Rect2 = _quadro()
	var st: Dictionary = _stanza_scelta()
	if premuto and not st.is_empty():
		var punti: PackedVector2Array = _punti_stanza(st, q)
		for i in range(punti.size()):
			if punti[i].distance_to(dove) < PRESA:
				vertice = i
				_trascina_vertice = i
				queue_redraw()
				return true
		for i in range(punti.size()):
			var medio: Vector2 = (punti[i] + punti[(i + 1) % punti.size()]) * 0.5
			if medio.distance_to(dove) < PRESA:
				var p: Vector2 = _in_frazioni(dove)
				st["punti"].insert(i + 1, [snappedf(p.x, 0.0001), snappedf(p.y, 0.0001)])
				vertice = i + 1
				_trascina_vertice = i + 1
				queue_redraw()
				return true
	if rilasciato and _trascina_vertice >= 0:
		_trascina_vertice = -1
		stanze_cambiate.emit()
		return true
	return false


## Rotella, tasto destro e due dita: ingrandire e spostare la vista.
func _vista(evento: InputEvent) -> bool:
	var g: Dictionary = _tocco.evento(evento)
	if not g.is_empty() and (g["dita"] >= 2 or _due_dita):
		_due_dita = g["dita"] > 0
		_inizio = Vector2(-1, -1)
		_ora = Vector2(-1, -1)
		_trascina_vertice = -1
		_trascina_luogo = false
		_trascina_porta = ""
		if evento is InputEventScreenDrag and g["dita"] >= 2:
			spostamento += g["sposta"]
			ingrandisci(g["zoom"], g["centro"])
		return true
	if _due_dita and evento is InputEventMouse:
		return true
	if evento is InputEventMouseButton and evento.pressed and evento.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		ingrandisci(1.15 if evento.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15, evento.position)
		return true
	if evento is InputEventMagnifyGesture:
		ingrandisci(evento.factor, evento.position)
		return true
	if evento is InputEventMouseMotion and evento.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		spostamento += evento.relative
		_ferma()
		queue_redraw()
		return true
	return false


func _luogo_a(dove: Vector2) -> String:
	var q: Rect2 = _quadro()
	var vicino: String = ""
	var distanza: float = 24.0
	for l in luoghi:
		var d: float = (q.position + Vector2(l["pos"]) * q.size).distance_to(dove)
		if d < distanza:
			distanza = d
			vicino = str(l["id"])
	return vicino


func _tocco_luoghi(premuto: bool, dove: Vector2) -> void:
	var p: Vector2 = _in_frazioni(dove).snappedf(0.001)
	if premuto:
		if not da_posare.is_empty():
			luogo_spostato.emit(da_posare, p)
			return
		luogo = _luogo_a(dove)
		_inizio = dove
		_trascina_luogo = not luogo.is_empty()
		queue_redraw()
	elif _inizio.x >= 0:
		var mosso: bool = _inizio.distance_to(dove) > 6.0
		_inizio = Vector2(-1, -1)
		if _trascina_luogo and mosso:
			_trascina_luogo = false
			luogo_spostato.emit(luogo, p)
		else:
			_trascina_luogo = false
			luogo_scelto.emit(luogo)


func _gui_input(evento: InputEvent) -> void:
	if evento is InputEventKey:
		if evento.pressed and not evento.echo and evento.keycode in [KEY_DELETE, KEY_BACKSPACE] and ((modo == "stanze" and not stanza.is_empty()) or (modo == "porte" and not porta.is_empty())):
			accept_event()
			elimina_premuto.emit()
		return
	if _vista(evento):
		accept_event()
		return
	if modo == "stanze" and _trascina_vertice >= 0 and ((evento is InputEventMouseMotion and evento.button_mask & MOUSE_BUTTON_MASK_LEFT) or (evento is InputEventScreenDrag and evento.index == 0)):
		var p: Vector2 = _in_frazioni(evento.position)
		var st: Dictionary = _stanza_scelta()
		if not st.is_empty() and _trascina_vertice < st["punti"].size():
			st["punti"][_trascina_vertice] = [snappedf(p.x, 0.0001), snappedf(p.y, 0.0001)]
			queue_redraw()
		return
	var premuto: bool = false
	var rilasciato: bool = false
	var dove: Vector2 = Vector2.ZERO
	if evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT:
		premuto = evento.pressed
		rilasciato = not evento.pressed
		dove = evento.position
	elif evento is InputEventScreenTouch and evento.index == 0:
		premuto = evento.pressed
		rilasciato = not evento.pressed
		dove = evento.position
	elif (evento is InputEventMouseMotion and evento.button_mask & MOUSE_BUTTON_MASK_LEFT) or (evento is InputEventScreenDrag and evento.index == 0):
		if modo == "porte":
			for p in porte:
				if not _trascina_porta.is_empty() and p["id"] == _trascina_porta and _inizio.distance_to(evento.position) > 6.0:
					var qui: Vector2 = _in_frazioni(evento.position)
					p["punto"] = [qui.x, qui.y]
			queue_redraw()
			return
		if modo == "luoghi":
			if _trascina_luogo:
				for l in luoghi:
					if l["id"] == luogo:
						l["pos"] = _in_frazioni(evento.position)
				queue_redraw()
			elif zoom > 1.0 and evento is InputEventMouseMotion:
				spostamento += evento.relative
				_ferma()
				queue_redraw()
			return
		if _inizio.x >= 0:
			_ora = evento.position
			queue_redraw()
		return
	else:
		return
	if modo == "luoghi":
		_tocco_luoghi(premuto, dove)
		return
	if modo == "porte":
		_tocco_porte(premuto, dove)
		return
	if modo == "stanze" and bacchetta:
		if premuto:
			# Una stanza gia' fatta si sceglie: non se ne mette un'altra sopra.
			var gia: String = _stanza_a(dove)
			if gia.is_empty():
				bacchetta_toccata.emit(_in_frazioni(dove))
			else:
				vertice = -1
				stanza_scelta.emit(gia)
		return
	if modo == "stanze" and _tocco_stanze(premuto, rilasciato, dove):
		return
	if premuto:
		_inizio = dove
		_ora = dove
	elif rilasciato and _inizio.x >= 0:
		var a: Vector2 = _in_frazioni(_inizio)
		var b: Vector2 = _in_frazioni(dove)
		_inizio = Vector2(-1, -1)
		_ora = Vector2(-1, -1)
		queue_redraw()
		if absf(a.x - b.x) > 0.02 and absf(a.y - b.y) > 0.02 and modo == "stanze":
			stanza_disegnata.emit([snappedf(minf(a.x, b.x), 0.001), snappedf(minf(a.y, b.y), 0.001), snappedf(maxf(a.x, b.x), 0.001), snappedf(maxf(a.y, b.y), 0.001)])
		elif modo == "stanze":
			# Un tocco: la stanza sotto il dito (la piu' piccola, se si sovrappongono).
			vertice = -1
			stanza_scelta.emit(_stanza_a(dove))
		elif absf(a.x - b.x) > 0.02 and absf(a.y - b.y) > 0.02:
			zona_disegnata.emit([snappedf(minf(a.x, b.x), 0.001), snappedf(minf(a.y, b.y), 0.001), snappedf(maxf(a.x, b.x), 0.001), snappedf(maxf(a.y, b.y), 0.001)])
		else:
			# Un tocco: si sceglie la zona sotto il dito (l'ultima disegnata sta sopra).
			var q: Rect2 = _quadro()
			for i in range(nebbia.size() - 1, -1, -1):
				var punti: PackedVector2Array = NebbiaMappa.punti_di(nebbia[i], q.size)
				if Geometry2D.is_point_in_polygon(dove - q.position, punti):
					zona_scelta.emit(str(nebbia[i].get("id", "")))
					return
			zona_scelta.emit("")


func _stanza_a(dove: Vector2) -> String:
	var q: Rect2 = _quadro()
	var trovata: String = ""
	var area_min: float = INF
	for st in stanze:
		var punti: PackedVector2Array = _punti_stanza(st, q)
		if punti.size() >= 3 and Geometry2D.is_point_in_polygon(dove, punti):
			var area: float = absf(_area(punti))
			if area < area_min:
				area_min = area
				trovata = str(st.get("id", ""))
	return trovata


## Toglie la stanza e le sue copie (stanze quasi uguali, una sull'altra).
static func elimina_stanza(le_stanze: Array, st: Dictionary) -> int:
	var tolte: int = 0
	var giro: PackedVector2Array = PackedVector2Array(st.get("punti", []).map(func(p): return Vector2(p[0], p[1]) * 1000.0))
	for i in range(le_stanze.size() - 1, -1, -1):
		var altra: Dictionary = le_stanze[i]
		var via: bool = is_same(altra, st)
		if not via and giro.size() >= 3 and altra.get("punti", []).size() >= 3:
			var suo: PackedVector2Array = PackedVector2Array(altra["punti"].map(func(p): return Vector2(p[0], p[1]) * 1000.0))
			var comune: float = 0.0
			for pezzo in Geometry2D.intersect_polygons(giro, suo):
				comune += absf(_area(pezzo))
			via = comune > 0.9 * maxf(absf(_area(giro)), absf(_area(suo)))
		if via:
			le_stanze.remove_at(i)
			tolte += 1
	return tolte


static func _area(punti: PackedVector2Array) -> float:
	var a: float = 0.0
	for i in range(punti.size()):
		var j: int = (i + 1) % punti.size()
		a += punti[i].x * punti[j].y - punti[j].x * punti[i].y
	return a * 0.5


# --- Bacchetta: i muri attorno a un punto -----------------------------------------

## Dal punto toccato si allarga finche' trova i muri (un colore diverso) e
## restituisce il contorno in frazioni, o [] se non c'e' una stanza chiusa.
## Le porte aperte si chiudono da sole: si riprova con muri sempre piu' grossi.
static func contorno(originale: Image, punto: Vector2) -> Array:
	var im: Image = originale.duplicate()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_L8)
	# Rimpicciolire confonde le venature del pavimento e lascia i muri: si
	# comincia dal dettaglio e, se non si trova una stanza, si sfuma di piu'.
	while maxi(im.get_width(), im.get_height()) >= 840:
		im.shrink_x2()
	for lato in [420, 260, 180]:
		while maxi(im.get_width(), im.get_height()) > lato * 1.5:
			im.shrink_x2()
		var buona: Array = []
		var grande: float = 0.0
		for grosso in [1, 2, 4, 6]:
			var trovato: Array = _stanza_attorno(im, punto, grosso)
			if trovato.is_empty():
				continue
			var area: float = absf(_area(PackedVector2Array(trovato.map(func(p): return Vector2(p[0], p[1])))))
			# Coi muri piu' grossi la stanza si restringe di colpo: era passata
			# da una porta aperta, e adesso la porta e' chiusa.
			if buona.is_empty() or (area < grande * 0.72 and area > grande * 0.2):
				buona = trovato
				grande = area
		if not buona.is_empty():
			return buona
		if maxi(im.get_width(), im.get_height()) <= lato:
			im.shrink_x2()
	return []


static func _stanza_attorno(im: Image, punto: Vector2, grosso: int) -> Array:
	var w: int = im.get_width()
	var h: int = im.get_height()
	if w < 40 or h < 40:
		return []
	var dati: PackedByteArray = im.get_data()
	var px: int = clampi(int(punto.x * w), 4, w - 5)
	var py: int = clampi(int(punto.y * h), 4, h - 5)
	# Il colore del pavimento: quello di mezzo attorno al dito.
	var campioni: Array = []
	for y in range(py - 4, py + 5):
		for x in range(px - 4, px + 5):
			campioni.append(dati[y * w + x])
	campioni.sort()
	var pavimento: int = campioni[40]
	var soglia: int = maxi(38, int(pavimento * 0.28))
	var intero := Rect2i(0, 0, w, h)
	var muri := BitMap.new()
	muri.create(Vector2i(w, h))
	for i in range(w * h):
		if absi(dati[i] - pavimento) > soglia:
			muri.set_bit(i % w, i / w, true)
	muri.grow_mask(grosso, intero)
	var partenza: int = _libero_vicino(muri, px, py, w, h, grosso + 4)
	if partenza < 0:
		return []
	var visti := PackedByteArray()
	visti.resize(w * h)
	var stanza_qui := BitMap.new()
	stanza_qui.create(Vector2i(w, h))
	var coda := PackedInt32Array([partenza])
	visti[partenza] = 1
	var quanti: int = 0
	while not coda.is_empty():
		var i: int = coda[-1]
		coda.resize(coda.size() - 1)
		var x: int = i % w
		var y: int = i / w
		if x == 0 or y == 0 or x == w - 1 or y == h - 1:
			return []
		stanza_qui.set_bit(x, y, true)
		quanti += 1
		for v in [i - 1, i + 1, i - w, i + w]:
			if visti[v] == 0:
				visti[v] = 1
				if not muri.get_bit(v % w, v / w):
					coda.append(v)
	if quanti > w * h * 0.4 or quanti < w * h * 0.004:
		return []
	# Si allarga di nuovo fino ai muri, coprendo mobili e venature piccole.
	stanza_qui.grow_mask(grosso + 4, intero)
	stanza_qui.grow_mask(-3, intero)
	var migliore: PackedVector2Array = PackedVector2Array()
	for poli in stanza_qui.opaque_to_polygons(intero, 2.5):
		if absf(_area(poli)) > absf(_area(migliore)):
			migliore = poli
	if migliore.size() < 3:
		return []
	return Array(migliore).map(func(p): return [snappedf(p.x / w, 0.0001), snappedf(p.y / h, 0.0001)])


static func _libero_vicino(muri: BitMap, px: int, py: int, w: int, h: int, raggio: int) -> int:
	for r in range(raggio + 1):
		for y in range(maxi(1, py - r), mini(h - 1, py + r + 1)):
			for x in range(maxi(1, px - r), mini(w - 1, px + r + 1)):
				if maxi(absi(x - px), absi(y - py)) == r and not muri.get_bit(x, y):
					return y * w + x
	return -1


## Una mappa nuova: carta quadrettata su cui disegnare le stanze.
static func foglio(largo: int = 1200, alto: int = 900, passo: int = 30) -> Image:
	var im := Image.create(largo, alto, false, Image.FORMAT_RGB8)
	im.fill(Color("eef1ec"))
	for x in range(0, largo, passo):
		im.fill_rect(Rect2i(x, 0, 1, alto), Color("c8d3dc"))
	for y in range(0, alto, passo):
		im.fill_rect(Rect2i(0, y, largo, 1), Color("c8d3dc"))
	return im


## Le stanze disegnate diventano muri veri dentro l'immagine.
static func disegna_muri(im: Image, le_stanze: Array, le_porte: Array = []) -> Image:
	im = im.duplicate()
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGB8)
	var dim := Vector2(im.get_width(), im.get_height())
	var spesso: int = maxi(4, int(dim.x / 200.0))
	for st in le_stanze:
		var punti: Array = st.get("punti", [])
		for i in range(punti.size()):
			var a: Vector2 = Vector2(punti[i][0], punti[i][1]) * dim
			var b: Vector2 = Vector2(punti[(i + 1) % punti.size()][0], punti[(i + 1) % punti.size()][1]) * dim
			var passi: int = maxi(1, int(a.distance_to(b) / 2.0))
			for k in range(passi + 1):
				var p: Vector2 = a.lerp(b, float(k) / passi)
				im.fill_rect(Rect2i(int(p.x) - spesso / 2, int(p.y) - spesso / 2, spesso, spesso), Color("1b2733"))
	# Le porte che si vedono; le segrete no.
	for porta_qui in le_porte:
		if str(porta_qui.get("modo", "aperta")) == "segreta":
			continue
		var c := Vector2i(Vector2(porta_qui["punto"][0], porta_qui["punto"][1]) * dim)
		var m: int = spesso * 2
		im.fill_rect(Rect2i(c - Vector2i(m, m), Vector2i(m, m) * 2), Color("1b2733"))
		im.fill_rect(Rect2i(c - Vector2i(m, m) + Vector2i(1, 1) * maxi(2, spesso / 3), Vector2i(m, m) * 2 - Vector2i(2, 2) * maxi(2, spesso / 3)), Color("e9dfc8") if str(porta_qui.get("modo", "aperta")) == "aperta" else Color("7a4a22"))
	return im


## Il rettangolo dritto attorno a una stanza, dentro la mappa.
static func squadrata(punti: Array) -> Array:
	var r := Rect2(punti[0][0], punti[0][1], 0, 0)
	for p in punti:
		r = r.expand(Vector2(p[0], p[1]))
	return [[r.position.x, r.position.y], [r.end.x, r.position.y], [r.end.x, r.end.y], [r.position.x, r.end.y]]


## Quello che la bacchetta trova da sola, ripulito: una stanza quasi
## rettangolare diventa un rettangolo; quello che tocca il margine del foglio
## o copre una stanza gia' fatta non e' una stanza.
static func stanza_da_sola(im: Image, punto: Vector2, gia: Array) -> Array:
	var punti: Array = contorno(im, punto)
	if punti.is_empty() or punti.any(func(p): return minf(p[0], p[1]) < 0.012 or maxf(p[0], p[1]) > 0.988):
		return []
	var giro := PackedVector2Array(punti.map(func(p): return Vector2(p[0], p[1]) * 1000.0))
	var area: float = absf(_area(giro))
	var dritta: Array = squadrata(punti)
	if area > 0.82 * absf(_area(PackedVector2Array(dritta.map(func(p): return Vector2(p[0], p[1]) * 1000.0)))):
		punti = dritta
	for st in gia:
		var suo := PackedVector2Array(st.get("punti", []).map(func(p): return Vector2(p[0], p[1]) * 1000.0))
		var comune: float = 0.0
		for pezzo in (Geometry2D.intersect_polygons(giro, suo) if suo.size() > 2 else []):
			comune += absf(_area(pezzo))
		if comune > 0.4 * minf(area, absf(_area(suo))):
			return []
	return punti
