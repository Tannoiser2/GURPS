class_name MappaVista
extends Control
## Mappa con segnaposti toccabili. Si sposta trascinando con un dito o col
## mouse, si ingrandisce pizzicando con due dita, con la rotella o col gesto
## del trackpad.

signal luogo_scelto(id: String)

const DIAMETRO := 44.0
const ZOOM_MINIMO := 0.5
const ZOOM_MASSIMO := 4.0

var _contenuto: Control
var _immagine: TextureRect
var _nebbia: NebbiaMappa
var _dimensione := Vector2(400, 400)
var _zoom: float = 1.0
var tocco := ToccoMappa.new()
var _trascinato: float = 0.0
var _da_adattare: bool = true
## Le mappe di citta' fitte di luoghi riempiono la vista invece di starci
## intere: si parte ingranditi sul luogo dove si e', e si sposta col dito.
var riempi: bool = false
var _centro_qui: Vector2 = Vector2(-1, -1)


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_contenuto = Control.new()
	_contenuto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_contenuto)
	_immagine = TextureRect.new()
	_immagine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_immagine.stretch_mode = TextureRect.STRETCH_SCALE
	_immagine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_contenuto.add_child(_immagine)
	_nebbia = NebbiaMappa.new()
	_contenuto.add_child(_nebbia)
	resized.connect(func(): _da_adattare = true; queue_redraw())


## segnaposti: [{id, nome, pos: Vector2 tra 0 e 1, stato: "qui"|"uscita"|"visto"}]
## pedine: [{sigla, colore, luogo}]
## nebbie: le zone ancora nascoste (vedi Partita.nebbie).
func mostra(immagine: Texture2D, segnaposti: Array, pedine: Array, etichette: String = "sotto", nebbie: Array = [], velo: Variant = null, stanze: Array = []) -> void:
	var nuova: Vector2 = immagine.get_size() if immagine != null else Vector2(400, 400)
	if nuova != _dimensione or _immagine.texture != immagine:
		_da_adattare = true
		_nebbia.azzera()
	_dimensione = nuova
	_immagine.texture = immagine
	_immagine.size = _dimensione
	_contenuto.size = _dimensione
	_nebbia.imposta(nebbie, _dimensione)
	_imposta_velo(velo, segnaposti)
	_nebbia.imposta_stanze(stanze, _dimensione)
	for figlio in _contenuto.get_children():
		if figlio != _immagine and figlio != _nebbia:
			_contenuto.remove_child(figlio)
			figlio.queue_free()
	var centri: Dictionary = {}
	_centro_qui = Vector2(-1, -1)
	for s in segnaposti:
		var centro: Vector2 = Vector2(s["pos"]) * _dimensione
		centri[s["id"]] = centro
		if s["stato"] == "qui":
			_centro_qui = centro
		_fissa(_segnaposto(s, centro), centro)
		_fissa(_etichetta(s, centro, etichette), centro)
	var contati: Dictionary = {}
	for p in pedine:
		if not centri.has(p["luogo"]):
			continue
		var n: int = contati.get(p["luogo"], 0)
		contati[p["luogo"]] = n + 1
		# Le pedine stanno sopra il segnaposto, in fila: non coprono le etichette.
		var quante: int = pedine.filter(func(x): return x["luogo"] == p["luogo"]).size()
		var passo: float = 40.0 if pedine.any(func(x): return x.get("token") != null) else 30.0
		var scarto := Vector2(-quante * passo * 0.5 + n * passo, -DIAMETRO * 0.5 - (40.0 if p.get("token") != null else 32.0))
		_fissa(_pedina(p, centri[p["luogo"]] + scarto), centri[p["luogo"]])
	if _da_adattare:
		_adatta()
	elif riempi and _centro_qui.x >= 0:
		# Se il luogo dove si e' arrivati e' fuori dalla vista, la mappa ci va.
		var sullo_schermo: Vector2 = _contenuto.position + _centro_qui * _zoom
		if not Rect2(Vector2(30, 30), size - Vector2(60, 60)).has_point(sullo_schermo):
			_centra(_centro_qui)
	_riscala()


func _centra(punto: Vector2) -> void:
	_contenuto.position = size * 0.5 - punto * _zoom
	_contenuto.position.x = clampf(_contenuto.position.x, minf(0.0, size.x - _dimensione.x * _zoom), maxf(0.0, size.x - _dimensione.x * _zoom))
	_contenuto.position.y = clampf(_contenuto.position.y, minf(0.0, size.y - _dimensione.y * _zoom), maxf(0.0, size.y - _dimensione.y * _zoom))


## Aggiunge un elemento ricordando il suo centro e lo scarto da esso.
func _fissa(nodo: Control, centro: Vector2) -> void:
	nodo.set_meta("centro", centro)
	nodo.set_meta("scarto", nodo.position - centro)
	_contenuto.add_child(nodo)


## Segnaposti, etichette e pedine non si rimpiccioliscono con la mappa:
## restano grandi abbastanza da toccare.
func _riscala() -> void:
	var inverso: float = 1.0 / maxf(_zoom, 0.01)
	for figlio in _contenuto.get_children():
		if figlio.has_meta("centro"):
			figlio.scale = Vector2(inverso, inverso)
			figlio.position = Vector2(figlio.get_meta("centro")) + Vector2(figlio.get_meta("scarto")) * inverso
			if figlio.has_meta("etichetta"):
				# Un nome vicino al bordo rientra nella mappa invece di uscirne tagliato.
				var largo: float = figlio.get_minimum_size().x * inverso
				figlio.position.x = clampf(figlio.position.x, 0.0, maxf(0.0, _dimensione.x - largo))
				figlio.position.y = minf(figlio.position.y, _dimensione.y - figlio.get_minimum_size().y * inverso)


func _segnaposto(s: Dictionary, centro: Vector2) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size = Vector2(DIAMETRO, DIAMETRO)
	b.position = centro - b.size * 0.5
	b.tooltip_text = s["nome"]
	var fondo: Color = Color("1a2529")
	var bordo: Color = Stile.TESTO
	if s["stato"] == "qui":
		fondo = Stile.ACCENTO
		bordo = Stile.SU_ACCENTO
	elif s["stato"] == "visto":
		fondo = Color("1a2529", 0.6)
		bordo = Stile.BORDO_CHIARO
	for stato in ["normal", "hover", "pressed", "disabled"]:
		var stile: StyleBoxFlat = Stile.riquadro(fondo.lightened(0.1) if stato == "hover" else fondo, bordo, int(DIAMETRO * 0.5), 3)
		b.add_theme_stylebox_override(stato, stile)
	b.disabled = s["stato"] != "uscita"
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var id_luogo: String = s["id"]
	b.pressed.connect(func(): if _trascinato < 12.0: luogo_scelto.emit(id_luogo))
	return b


func _etichetta(s: Dictionary, centro: Vector2, dove: String) -> Control:
	var l := Label.new()
	l.text = s["nome"]
	l.set_meta("etichetta", true)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Stile.SU_ACCENTO if s["stato"] == "qui" else Stile.TESTO)
	var fondo := Stile.riquadro(Stile.ACCENTO if s["stato"] == "qui" else Color("0b1113", 0.85), Color(0, 0, 0, 0), 4, 0)
	fondo.set_content_margin_all(3)
	fondo.content_margin_left = 7
	fondo.content_margin_right = 7
	l.add_theme_stylebox_override("normal", fondo)
	l.reset_size()
	var misura: Vector2 = l.get_minimum_size()
	if dove == "destra":
		l.position = centro + Vector2(DIAMETRO * 0.5 + 6, -misura.y * 0.5)
	elif dove == "sinistra":
		l.position = centro + Vector2(-DIAMETRO * 0.5 - 6 - misura.x, -misura.y * 0.5)
	else:
		l.position = centro + Vector2(-misura.x * 0.5, DIAMETRO * 0.5 + 3)
	return l


func _pedina(p: Dictionary, dove: Vector2) -> Control:
	# La pedina vista dall'alto, su un disco col colore del giocatore.
	if p.get("token") != null:
		var base := Panel.new()
		base.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var disco := StyleBoxFlat.new()
		disco.bg_color = Color(p["colore"], 0.55)
		disco.border_color = p["colore"]
		disco.set_border_width_all(3)
		disco.set_corner_radius_all(20)
		base.add_theme_stylebox_override("panel", disco)
		base.size = Vector2(40, 40)
		base.position = dove - Vector2(6, 6)
		var figura := TextureRect.new()
		figura.texture = p["token"]
		figura.mouse_filter = Control.MOUSE_FILTER_IGNORE
		figura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		figura.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		figura.position = Vector2(-2, -2)
		figura.size = Vector2(44, 44)
		base.add_child(figura)
		base.tooltip_text = p["sigla"]
		return base
	if p.get("volto") != null:
		var v := Volto.new(p["volto"], p["sigla"], p["colore"], true)
		v.size = Vector2(30, 30)
		v.position = dove - Vector2(1, 1)
		return v
	var l := Label.new()
	l.text = p["sigla"]
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_stylebox_override("normal", Stile.riquadro(p["colore"], Stile.TESTO, 14, 2))
	l.custom_minimum_size = Vector2(28, 28)
	l.size = Vector2(28, 28)
	l.position = dove
	return l


## Porta tutta la mappa dentro la vista.
func _adatta() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	_da_adattare = false
	if riempi:
		_zoom = maxf(size.x / _dimensione.x, size.y / _dimensione.y)
		_contenuto.scale = Vector2(_zoom, _zoom)
		# Riempiendo, la mappa non lascia bordi vuoti.
		_centra(_centro_qui if _centro_qui.x >= 0 else _dimensione * 0.5)
	else:
		_zoom = minf(size.x / _dimensione.x, size.y / _dimensione.y)
		_contenuto.scale = Vector2(_zoom, _zoom)
		_contenuto.position = (size - _dimensione * _zoom) * 0.5
	_riscala()


func _draw() -> void:
	if _da_adattare:
		_adatta()


## Il dito che si alza fuori dalla mappa (o sopra un segnaposto) va
## dimenticato comunque: su iPad ogni tocco ha un numero nuovo, e un dito
## "rimasto appeso" faceva scambiare il trascinamento per un pizzico.
func _input(evento: InputEvent) -> void:
	if evento is InputEventScreenTouch and not evento.pressed:
		tocco.tocchi.erase(evento.index)
		_tempi.erase(evento.index)


var _tempi: Dictionary = {}


func _gui_input(evento: InputEvent) -> void:
	# il mouse finto generato dal tocco non sposta la mappa: il tocco è già gestito qui
	# (i segnaposti, che sono bottoni, ricevono comunque il loro clic)
	if ToccoMappa.mouse_finto(evento):
		return
	if evento is InputEventScreenTouch or evento is InputEventScreenDrag:
		# gesti con le dita (modulo comune ToccoMappa): un dito sposta, due dita pizzicano;
		# dopo un gesto a due dita il dito rimasto non sposta la mappa finché non si staccano tutte
		var ora: int = Time.get_ticks_msec()
		if evento is InputEventScreenTouch and evento.pressed:
			# Dita ferme da piu' di due secondi: residui di tocchi persi.
			for indice in tocco.tocchi.keys():
				if ora - int(_tempi.get(indice, 0)) > 2000:
					tocco.tocchi.erase(indice)
					_tempi.erase(indice)
			if tocco.tocchi.is_empty():
				_trascinato = 0.0
		var g := tocco.evento(evento)
		if evento is InputEventScreenTouch and not evento.pressed:
			_tempi.erase(evento.index)
		else:
			_tempi[evento.index] = ora
		if g["dita"] >= 2 and evento is InputEventScreenDrag:
			_trascinato += 100.0
		if g["zoom"] != 1.0:
			_ingrandisci(g["zoom"], g["centro"])
		if g["sposta"] != Vector2.ZERO:
			_sposta(g["sposta"])
	elif evento is InputEventMouseButton:
		if evento.pressed and evento.button_index == MOUSE_BUTTON_WHEEL_UP:
			_ingrandisci(1.12, evento.position)
		elif evento.pressed and evento.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_ingrandisci(1.0 / 1.12, evento.position)
		elif evento.button_index == MOUSE_BUTTON_LEFT and evento.pressed:
			_trascinato = 0.0
	elif evento is InputEventMouseMotion:
		if evento.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_sposta(evento.relative)
	elif evento is InputEventMagnifyGesture:
		_ingrandisci(evento.factor, evento.position)
	elif evento is InputEventPanGesture:
		_sposta(-evento.delta * 12.0)


func _sposta(di: Vector2) -> void:
	_trascinato += di.length()
	_contenuto.position += di
	_limita()


func _ingrandisci(fattore: float, attorno: Vector2) -> void:
	var minimo: float = minf(size.x / _dimensione.x, size.y / _dimensione.y) * ZOOM_MINIMO
	var nuovo: float = clampf(_zoom * fattore, minimo, ZOOM_MASSIMO)
	var punto: Vector2 = (attorno - _contenuto.position) / _zoom
	_zoom = nuovo
	_contenuto.scale = Vector2(_zoom, _zoom)
	_contenuto.position = attorno - punto * _zoom
	_riscala()
	_limita()


## La mappa non puo' uscire del tutto dalla vista; quelle che riempiono la
## vista non lasciano mai bordi vuoti, finche' sono piu' grandi della vista.
func _limita() -> void:
	if riempi:
		_centra((size * 0.5 - _contenuto.position) / _zoom)
		return
	var estesa: Vector2 = _dimensione * _zoom
	var bordo: Vector2 = size * 0.25
	_contenuto.position.x = clampf(_contenuto.position.x, bordo.x - estesa.x, size.x - bordo.x)
	_contenuto.position.y = clampf(_contenuto.position.y, bordo.y - estesa.y, size.y - bordo.y)


## Il velo: la mappa e' coperta, tranne attorno ai luoghi che si conoscono.
## velo: null o false = mappa scoperta; true o {"raggio": r, "uscite": r2}
## con i raggi in frazioni del lato lungo dell'immagine. Dove si e' stati la
## mappa resta scoperta; dove si puo' andare se ne intravede l'imbocco.
func _imposta_velo(velo: Variant, segnaposti: Array) -> void:
	if velo == null or (typeof(velo) == TYPE_BOOL and not velo):
		_nebbia.imposta_velo(false, [], _dimensione)
		return
	var conf: Dictionary = velo if typeof(velo) == TYPE_DICTIONARY else {}
	var lato: float = maxf(_dimensione.x, _dimensione.y)
	var r_visto: float = float(conf.get("raggio", 0.11)) * lato
	var r_uscita: float = float(conf.get("uscite", 0.05)) * lato
	var fori: Array = []
	for s in segnaposti:
		if s.get("fuori_mappa", false):
			continue
		var stato: String = s["stato"]
		fori.append({"id": s["id"], "pos": Vector2(s["pos"]) * _dimensione, "raggio": r_uscita if stato == "uscita" else r_visto, "forza": 0.5 if stato == "uscita" else 1.0})
	_nebbia.imposta_velo(true, fori, _dimensione)
