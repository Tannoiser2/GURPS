class_name CatenaIndizi
extends Control
## Una cosa al centro (un finale, un indizio, un fatto...): a sinistra chi la
## da' e che cosa serve per averla, a destra chi la aspetta e che cosa apre.
## Toccando una casella la si mette al centro.

signal centrata(cosa: String)
signal aperta(sezione: String, id: String)

const PER_COLONNA := 9
const TITOLI := ["Serve", "Si ottiene con", "", "La chiede", "E apre"]

var ver: Verificatore
var cosa: String
var _colonne: Array = [[], [], [], [], []]
var _legami: Array = []          # [colonna, voce, colonna, voce]
var _posti: Dictionary = {}      # "colonna:voce" -> Button


func _init(v: Verificatore, centro: String) -> void:
	ver = v
	cosa = centro
	custom_minimum_size = Vector2(300, 260)
	clip_contents = true


func _ready() -> void:
	_calcola()
	for c in range(5):
		if not _colonne[c].is_empty() and not TITOLI[c].is_empty():
			var t: Label = Stile.intestazione(TITOLI[c], 13, Stile.TENUE, 60)
			t.set_meta("colonna", c)
			add_child(t)
		for x in _colonne[c].slice(0, PER_COLONNA):
			var viva: bool = _viva(x)
			var b: Button = Stile.bottone(_nome(x), "primario" if c == 2 else ("normale" if viva else "piatto"), Vector2(60, 46))
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.add_theme_font_size_override("font_size", 12)
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			if not viva:
				b.add_theme_color_override("font_color", Stile.FALLITO)
			b.tooltip_text = b.text + ("" if viva else " (non si raggiunge)")
			var voce: String = x
			b.pressed.connect(func():
				if c == 2:
					var dove: Array = ver._dove(voce.get_slice(":", 0), voce.substr(voce.find(":") + 1))
					if not str(dove[0]).is_empty():
						aperta.emit(dove[0], dove[1])
				else:
					centrata.emit(voce))
			add_child(b)
			_posti["%d:%s" % [c, x]] = b
	resized.connect(_disponi)
	_disponi()


func _viva(x: String) -> bool:
	var tipo: String = x.get_slice(":", 0)
	if tipo in ["azione", "evento", "uscita"]:
		for i in ver.stato["fonti"]:
			if "%s:%s" % [ver.fonti[i]["tipo"], ver.fonti[i]["id"]] == x:
				return true
		return false
	if tipo == "orologio":
		return int(ver.stato["orologi"].get(x.substr(9), 0)) > 0
	return ver.stato["cose"].has(x)


func _nome(x: String) -> String:
	var t: String = ver._nome_cosa(x)
	for p in ["l'azione ", "l'indizio ", "il fatto ", "l'oggetto ", "il finale "]:
		t = t.trim_prefix(p)
	return Verificatore.maiuscola(t.replace("«", "").replace("»", ""))


func _metti(colonna: int, x: String) -> void:
	if not _colonne[colonna].has(x):
		_colonne[colonna].append(x)


func _lega(c1: int, x1: String, c2: int, x2: String) -> void:
	_metti(c1, x1)
	_metti(c2, x2)
	_legami.append([c1, x1, c2, x2])


func _bisogni(f: Dictionary, quale: String) -> Array:
	var vuoto: Dictionary = {"cose": {}, "orologi": {}}
	var b: Array = []
	for c in f["cond"]:
		b.append_array(ver._mancanze(c, vuoto))
	for d in f["da"]:
		if "%s:%s" % [d["k"], d["v"]] == quale:
			for c in d["se"]:
				b.append_array(ver._mancanze(c, vuoto))
	return b.filter(func(x): return x != quale)


func _calcola() -> void:
	_metti(2, cosa)
	var tipo: String = cosa.get_slice(":", 0)
	var id: String = cosa.substr(cosa.find(":") + 1)
	if tipo in ["azione", "evento", "uscita"]:
		# Al centro chi fa: a sinistra quello che chiede, a destra quello che da'.
		for f in ver.fonti:
			if f["tipo"] == tipo and f["id"] == id:
				for b in _bisogni(f, ""):
					_lega(1, b, 2, cosa)
				if not f["luogo"].is_empty() and tipo == "azione":
					_lega(1, "luogo:" + f["luogo"], 2, cosa)
				for d in f["da"]:
					_lega(2, cosa, 3, "%s:%s" % [d["k"], d["v"]])
		for x in _colonne[1].duplicate():
			for i in ver._produttori.get(x, []).slice(0, 3):
				_lega(0, "%s:%s" % [ver.fonti[i]["tipo"], ver.fonti[i]["id"]], 1, x)
		return
	for i in ver._produttori.get(cosa, []):
		var f: Dictionary = ver.fonti[i]
		var chi: String = "%s:%s" % [f["tipo"], f["id"]]
		_lega(1, chi, 2, cosa)
		for b in _bisogni(f, cosa):
			_lega(0, b, 1, chi)
	for f in ver.fonti:
		if _bisogni(f, "").has(cosa):
			var chi: String = "%s:%s" % [f["tipo"], f["id"]]
			if chi == cosa:
				continue
			_lega(2, cosa, 3, chi)
			for d in f["da"]:
				if d["k"] in ["indizio", "finale", "luogo", "scontro", "oggetto", "fatto"]:
					_lega(3, chi, 4, "%s:%s" % [d["k"], d["v"]])


func _disponi() -> void:
	var piene: Array = range(5).filter(func(c): return not _colonne[c].is_empty())
	var spazio: float = 46.0
	var largo: float = (size.x - spazio * (piene.size() - 1)) / maxi(piene.size(), 1)
	largo = minf(largo, 260.0)
	var inizio: float = (size.x - largo * piene.size() - spazio * (piene.size() - 1)) * 0.5
	for n in range(piene.size()):
		var c: int = piene[n]
		var viste: Array = _colonne[c].slice(0, PER_COLONNA)
		var alto: float = minf(58.0, (size.y - 34.0) / maxi(viste.size(), 1))
		var y: float = 30.0 + (size.y - 34.0 - alto * viste.size()) * 0.5
		for x in viste:
			var b: Button = _posti["%d:%s" % [c, x]]
			b.position = Vector2(inizio + n * (largo + spazio), y)
			b.size = Vector2(largo, alto - 7.0)
			y += alto
		for t in get_children():
			if t.has_meta("colonna") and t.get_meta("colonna") == c:
				t.position = Vector2(inizio + n * (largo + spazio), 2)
				t.text = TITOLI[c].to_upper() + ("" if _colonne[c].size() <= PER_COLONNA else " (altri %d)" % (_colonne[c].size() - PER_COLONNA))
	queue_redraw()


func _draw() -> void:
	for l in _legami:
		var a: Button = _posti.get("%d:%s" % [l[0], l[1]])
		var b: Button = _posti.get("%d:%s" % [l[2], l[3]])
		if a == null or b == null:
			continue
		var da: Vector2 = a.position + Vector2(a.size.x, a.size.y * 0.5)
		var fino: Vector2 = b.position + Vector2(0, b.size.y * 0.5)
		var punti := PackedVector2Array()
		for k in range(17):
			var t: float = k / 16.0
			punti.append(Vector2(lerpf(da.x, fino.x, t), lerpf(da.y, fino.y, smoothstep(0.0, 1.0, t))))
		draw_polyline(punti, Color(Stile.OTTONE, 0.65), 2.0, true)
		draw_circle(fino, 3.5, Stile.OTTONE)
