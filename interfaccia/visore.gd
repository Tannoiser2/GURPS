class_name VisoreDocumento
extends Control
## Mostra un documento per i giocatori (lettere, diari, ritagli, mappe).
## Si sposta trascinando con un dito o con il mouse, si ingrandisce
## pizzicando con due dita o con la rotella. A pagine se i documenti sono piu'.

signal chiuso

var documenti: Array = []
var indice: int = 0
var _immagine: TextureRect
var _area: Control
var _titolo: Label
var _prima: Button
var _dopo: Button
var _scala: float = 1.0
var _spostamento := Vector2.ZERO
var _tocchi: Dictionary = {}
var _distanza_iniziale: float = 0.0
var _scala_iniziale: float = 1.0


## documenti: [{"titolo": testo, "texture": Texture2D}]
func _init(elenco: Array, da: int = 0) -> void:
	documenti = elenco
	indice = clampi(da, 0, maxi(elenco.size() - 1, 0))
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var scuro := ColorRect.new()
	scuro.color = Color(0.04, 0.03, 0.02, 0.96)
	scuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(scuro)
	var colonna := VBoxContainer.new()
	colonna.add_theme_constant_override("separation", 10)
	var bordo: MarginContainer = Stile.margine(colonna, 10 if get_viewport_rect().size.x < 700 else 16)
	bordo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bordo)
	# Sul telefono il titolo sta sopra e i tasti sotto, piu' stretti.
	var stretto: bool = get_viewport_rect().size.x < 700
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 8)
	_titolo = Stile.titolo("", 20 if stretto else 24, Stile.ACCENTO, 200)
	_titolo.clip_text = true
	_titolo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tasti: HBoxContainer = testa
	if stretto:
		colonna.add_child(_titolo)
		tasti = HBoxContainer.new()
		tasti.add_theme_constant_override("separation", 6)
		colonna.add_child(tasti)
	else:
		colonna.add_child(testa)
		testa.add_child(_titolo)
	var adatta: Button = Stile.bottone("Adatta", "piatto", Vector2(80 if stretto else 100, 44))
	adatta.pressed.connect(_adatta)
	tasti.add_child(adatta)
	_prima = Stile.bottone("Prima" if stretto else "Precedente", "normale", Vector2(80 if stretto else 120, 44))
	_prima.pressed.connect(func(): _vai(indice - 1))
	tasti.add_child(_prima)
	_dopo = Stile.bottone("Dopo" if stretto else "Successivo", "normale", Vector2(80 if stretto else 120, 44))
	_dopo.pressed.connect(func(): _vai(indice + 1))
	tasti.add_child(_dopo)
	var chiudi: Button = Stile.bottone("Chiudi", "primario", Vector2(90 if stretto else 110, 44))
	chiudi.pressed.connect(func(): chiuso.emit(); queue_free())
	tasti.add_child(chiudi)
	_area = Control.new()
	_area.clip_contents = true
	_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_area.gui_input.connect(_input_area)
	_area.resized.connect(_adatta)
	colonna.add_child(_area)
	_immagine = TextureRect.new()
	_immagine.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_immagine.stretch_mode = TextureRect.STRETCH_SCALE
	_immagine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.add_child(_immagine)
	colonna.add_child(Stile.etichetta("Trascina per spostare, pizzica o usa la rotella per ingrandire.", 13, Stile.TENUE, 300))
	_vai(indice)


func _vai(n: int) -> void:
	if documenti.is_empty():
		return
	indice = clampi(n, 0, documenti.size() - 1)
	_titolo.text = str(documenti[indice].get("titolo", "Documento"))
	_immagine.texture = documenti[indice].get("texture", null)
	_prima.disabled = indice == 0
	_dopo.disabled = indice >= documenti.size() - 1
	_prima.visible = documenti.size() > 1
	_dopo.visible = documenti.size() > 1
	_adatta()


## Il documento intero dentro lo schermo.
func _adatta() -> void:
	if _immagine == null or _immagine.texture == null or _area.size.x <= 0:
		return
	var t: Vector2 = _immagine.texture.get_size()
	_scala = minf(_area.size.x / t.x, _area.size.y / t.y)
	_spostamento = (_area.size - t * _scala) / 2
	_applica()


func _applica() -> void:
	var t: Vector2 = _immagine.texture.get_size() if _immagine.texture != null else Vector2.ONE
	_immagine.size = t * _scala
	_immagine.position = _spostamento


func _zoom(fattore: float, punto: Vector2) -> void:
	var nuova: float = clampf(_scala * fattore, 0.1, 6.0)
	var vero: float = nuova / _scala
	_spostamento = punto - (punto - _spostamento) * vero
	_scala = nuova
	_applica()


var _tempi: Dictionary = {}


## Un dito alzato fuori dall'area va dimenticato comunque.
func _input(evento: InputEvent) -> void:
	if evento is InputEventScreenTouch and not evento.pressed:
		_tocchi.erase(evento.index)


func _input_area(evento: InputEvent) -> void:
	if evento is InputEventMouseButton and evento.pressed:
		if evento.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1.15, evento.position)
		elif evento.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.0 / 1.15, evento.position)
	elif evento is InputEventMouseMotion and evento.button_mask & MOUSE_BUTTON_MASK_LEFT and _tocchi.size() < 2:
		_spostamento += evento.relative
		_applica()
	elif evento is InputEventMagnifyGesture:
		_zoom(evento.factor, evento.position)
	elif evento is InputEventPanGesture:
		_spostamento -= evento.delta * 8
		_applica()
	elif evento is InputEventScreenTouch:
		if evento.pressed:
			# Su iPad ogni tocco ha un numero nuovo: si tengono solo dita vive.
			var ora: int = Time.get_ticks_msec()
			for indice in _tocchi.keys():
				if ora - int(_tempi.get(indice, 0)) > 2000:
					_tocchi.erase(indice)
			_tocchi[evento.index] = evento.position
			_tempi[evento.index] = ora
		else:
			_tocchi.erase(evento.index)
		if _tocchi.size() == 2:
			var p: Array = _tocchi.values()
			_distanza_iniziale = p[0].distance_to(p[1])
			_scala_iniziale = _scala
	elif evento is InputEventScreenDrag:
		_tocchi[evento.index] = evento.position
		_tempi[evento.index] = Time.get_ticks_msec()
		if _tocchi.size() == 2 and _distanza_iniziale > 0:
			var p2: Array = _tocchi.values()
			var centro: Vector2 = (p2[0] + p2[1]) / 2
			_zoom((_scala_iniziale * p2[0].distance_to(p2[1]) / _distanza_iniziale) / _scala, centro)
		elif _tocchi.size() == 1:
			_spostamento += evento.relative
			_applica()
