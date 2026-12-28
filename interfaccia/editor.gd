class_name EditorAvventura
extends Control
## Editor di un modulo: mostra tutta l'avventura (luoghi, azioni, indizi e
## piste, eventi, orologi, creature, investigatori, scontri, finali,
## collegamenti, immagini), permette di correggerla, la controlla e la
## rimpacchetta nello zip.

signal chiudi
## Dentro il traduttore: al posto della biblioteca c'e' la pagina.
## Provare a giocare il modulo com'e' adesso, da un punto a scelta.
signal prova(partenza: Dictionary)
## Riprendere la prova lasciata a meta' per correggere.
signal riprendi_prova
## Dentro il traduttore: chiede la rilettura con l'IA, o di vedere una pagina.
## Rivedere l'italiano: l'IA legge i testi del modulo, senza il PDF.
signal rivedi(avventura: String)
signal rileggi(avventura_json: String)
signal pagina_pdf(numero: int)
## Novita' di una traduzione rifatta: {"restano": [n]} salvando, {"rifiutate": [n]} subito.
signal decise(dati: String)
signal salvato(zip: PackedByteArray)
## Che cosa si sta guardando, per mostrare accanto la pagina del PDF.
signal mostrato(sezione: String, nome: String)

const PER_PAGINA := 11
const CONDIZIONI := ["condizione", "quando", "se", "attivo_se", "solo_se"]
const SEZIONI := [
	{"id": "panoramica", "nome": "Panoramica"},
	{"id": "controllo", "nome": "Controllo"},
	{"id": "luoghi", "nome": "Luoghi", "cosa": "luogo", "chiave": "luoghi", "tipo": "dizionario", "campi": [["nome", "riga"], ["zona", "riga"], ["descrizione", "testo"], ["breve", "testo"]], "schede": [["contenuto", "Che cosa c'è"], ["dati", "Testi"], ["uscite", "Uscite"], ["json", "JSON"]]},
	{"id": "collegamenti", "nome": "Collegamenti"},
	{"id": "mappe", "nome": "Mappe e stanze"},
	{"id": "azioni", "nome": "Azioni", "chiave": "azioni", "tipo": "elenco", "campi": [["etichetta", "riga"], ["luogo", "voce"], ["minuti", "numero"]], "schede": [["dati", "Testo e tiro"], ["quando", "Quando"], ["effetti", "Succede"], ["json", "JSON"]], "condizione": "condizione", "rami": ["sempre", "successo", "fallimento", "arduo", "estremo", "disastro"], "in": "esiti"},
	{"id": "indizi", "nome": "Indizi e piste", "cosa": "indizio", "chiave": "indizi", "tipo": "dizionario", "campi": [["titolo", "riga"], ["testo", "testo"]], "schede": [["dati", "Testo e piste"], ["json", "JSON"]]},
	{"id": "png", "nome": "Persone (PNG)", "cosa": "png", "chiave": "png", "tipo": "dizionario", "campi": [["nome", "riga"], ["ruolo", "riga"], ["ritratto", "file"], ["descrizione", "testo"]], "schede": [["dati", "Chi è"], ["json", "JSON"]]},
	{"id": "eventi", "nome": "Eventi", "chiave": "eventi", "tipo": "elenco", "campi": [], "schede": [["quando", "Quando"], ["effetti", "Succede"], ["json", "JSON"]], "condizione": "quando", "rami": ["effetti"], "in": ""},
	{"id": "orologi", "nome": "Orologi", "cosa": "orologio", "chiave": "orologi", "tipo": "dizionario", "campi": [["nome", "riga"], ["ogni_minuti", "numero"], ["massimo", "numero"]], "schede": [["dati", "Dati"], ["quando", "Quando corre"], ["effetti", "Passi"], ["json", "JSON"]], "condizione": "attivo_se", "rami": [], "in": "passi"},
	{"id": "scontri", "nome": "Scontri", "cosa": "scontro", "chiave": "scontri", "tipo": "dizionario", "campi": [["nome", "riga"]], "schede": [["dati", "Chi c'è"], ["effetti", "Come va a finire"], ["json", "JSON"]], "rami": ["vittoria", "sconfitta", "fuga"], "in": ""},
	{"id": "creature", "nome": "Creature", "cosa": "creatura", "chiave": "creature", "tipo": "dizionario", "campi": [["nome", "riga"], ["ritratto", "file"], ["narrazione", "testo"]], "schede": [["dati", "Dati"], ["json", "JSON"]]},
	{"id": "investigatori", "nome": "Personaggi", "chiave": "investigatori", "tipo": "elenco", "campi": [["nome", "riga"], ["professione", "riga"], ["ritratto", "file"]], "schede": [["dati", "Dati"], ["json", "JSON"]]},
	{"id": "finali", "nome": "Finali", "cosa": "finale", "chiave": "finali", "tipo": "elenco", "campi": [["testo", "testo"]], "schede": [["dati", "Testo"], ["quando", "Scatta da solo"], ["json", "JSON"]], "condizione": "condizione"},
	{"id": "documenti", "nome": "Documenti", "cosa": "documento", "chiave": "documenti", "tipo": "dizionario", "campi": [["titolo", "riga"], ["file", "file"]], "schede": [["dati", "Dati"], ["json", "JSON"]]},
	{"id": "immagini", "nome": "Immagini"},
]
const ANNULLA_MASSIMO := 30

var pacchetto: Pacchetto
var avventura: Dictionary
var rete: Rete
var amb: Ambientazione
var modificato: bool = false
var _sezione: String = "panoramica"
var _scelto: String = ""
var _pagina: int = 0
var _uscire: bool = false
var _stato: Label
var _menu: VBoxContainer
var _lista: VBoxContainer
var _dettaglio: VBoxContainer
var _titolo_finestra: Label
## La scheda aperta dell'elemento ("" = la prima della sezione).
var _scheda: String = ""
## Dentro il traduttore: salvare vuol dire ridare lo zip alla pagina.
var nella_pagina: bool = false
var _verificatore: Verificatore      # l'ultimo controllo, null se da rifare
var _vista_controllo: String = "tutti"
var _pagina_controllo: int = 0
var _passato: Array = []             # gli stati di prima, per Annulla
var _adesso: String = ""
var _da_registrare: bool = false
## Rilettura con l'IA: le proposte da decidere, quelle accettate (con lo stato
## di prima, per rimetterle in lista con Annulla) e quelle rifiutate.
var _proposte: Array = []
var _accettate: Array = []
var _rifiutate: Dictionary = {}
var _gruppo_novita: String = ""
var _sicuro: String = ""
var _rilettura: String = ""          # a che punto e', "" se non e' in corso
var _dopo_rilettura: String = ""     # com'e' andata l'ultima
var per_la_prova: bool = false       # aperto dalla pagina solo per giocare da un luogo
var _riprendi: Button
var _partenza: Dictionary = {}        # l'ultima prova giocata
var _annulla: Button
## Nelle azioni: solo quelle di un luogo ("" = tutte).
var _filtro_luogo: String = ""
var _collaudo: Collaudo
var _salvato_com_e: int = 0


func _init(p: Pacchetto, collegamento: Rete, ambientazione: Ambientazione) -> void:
	pacchetto = p
	avventura = p.avventura
	rete = collegamento
	amb = ambientazione
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = Stile.tema()
	theme.set_constant("minimum_character_width", "LineEdit", 0)
	for tipo in ["LineEdit", "TextEdit"]:
		for come in [["normal", Stile.BORDO], ["focus", Stile.OTTONE], ["read_only", Stile.BORDO]]:
			var r: StyleBoxFlat = Stile.riquadro(Stile.SCURO, come[1], 5)
			r.set_content_margin_all(8)
			theme.set_stylebox(come[0], tipo, r)
		theme.set_color("font_color", tipo, Stile.TESTO)


func _ready() -> void:
	var tutto := VBoxContainer.new()
	tutto.add_theme_constant_override("separation", 10)
	var bordo: MarginContainer = Stile.margine(tutto, 14)
	bordo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bordo)
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 8)
	tutto.add_child(testa)
	_titolo_finestra = Stile.titolo("", 24, Stile.ACCENTO, 120)
	_titolo_finestra.clip_text = true
	_titolo_finestra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(_titolo_finestra)
	_annulla = Stile.bottone("Annulla", "normale", Vector2(100, 44))
	_annulla.pressed.connect(_torna_indietro)
	testa.add_child(_annulla)
	var gioca: Button = Stile.bottone("Prova a giocare", "normale", Vector2(140, 44))
	gioca.pressed.connect(_prova_a_giocare)
	testa.add_child(gioca)
	_riprendi = Stile.bottone("Riprendi la prova", "primario", Vector2(160, 44))
	_riprendi.visible = false
	_riprendi.pressed.connect(func(): _registra(); riprendi_prova.emit())
	testa.add_child(_riprendi)
	var salva: Button = Stile.bottone("Salva" if nella_pagina else "Salva nella biblioteca", "primario", Vector2(110 if nella_pagina else 200, 44))
	salva.pressed.connect(_salva)
	testa.add_child(salva)
	var scarica: Button = Stile.bottone("Scarica zip", "normale", Vector2(110, 44))
	scarica.pressed.connect(func(): _stato.text = "Zip scaricato: %s" % SceltaFile.scarica(_zip(), pacchetto.id() + ".zip"))
	testa.add_child(scarica)
	var esci: Button = Stile.bottone("Chiudi", "piatto", Vector2(100, 44))
	esci.pressed.connect(_esci)
	testa.add_child(esci)
	_stato = Stile.a_capo(Stile.etichetta("", 14, Stile.TENUE, 400))
	_stato.max_lines_visible = 1
	tutto.add_child(_stato)
	var corpo := HBoxContainer.new()
	corpo.add_theme_constant_override("separation", 12)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tutto.add_child(corpo)
	_menu = VBoxContainer.new()
	_menu.custom_minimum_size = Vector2(140, 0)
	_menu.add_theme_constant_override("separation", 3)
	corpo.add_child(_menu)
	_lista = VBoxContainer.new()
	_lista.custom_minimum_size = Vector2(240, 0)
	_lista.add_theme_constant_override("separation", 5)
	corpo.add_child(_lista)
	_dettaglio = VBoxContainer.new()
	_dettaglio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dettaglio.add_theme_constant_override("separation", 8)
	corpo.add_child(_dettaglio)
	avventura = interi(avventura)
	pacchetto.avventura = avventura
	_adesso = JSON.stringify(avventura, "", false)
	_disegna()


## La prova si puo' riprendere da dov'era, con le correzioni appena fatte.
func si_riprende(si: bool) -> void:
	_riprendi.visible = si
	if si:
		_stato.text = "La prova ti aspetta: correggi quello che serve, poi «Riprendi la prova»."


## Si parte dal luogo che si guarda, o da quello dell'azione aperta.
func _prova_a_giocare(da: String = "") -> void:
	_registra()
	var luogo: String = str(avventura.get("inizio", {}).get("luogo", ""))
	if not da.is_empty():
		luogo = da
	elif _sezione == "luoghi" and not _scelto.is_empty():
		luogo = _scelto
	elif _sezione == "azioni" and not _scelto.is_empty() and not str(_elemento(_scelto).get("luogo", "")).is_empty():
		luogo = str(_elemento(_scelto)["luogo"])
	if not avventura.get("luoghi", {}).has(luogo):
		_stato.text = "Prima scegli un luogo di partenza che esista."
		return
	var p: PannelloProva = PannelloProva.apri(self, _controllato(), luogo, _partenza)
	p.gioca.connect(func(x): _partenza = x; prova.emit(x))
	p.rinuncia.connect(func(): if per_la_prova and not modificato and not _riprendi.visible: chiudi.emit())


# --- Annulla ----------------------------------------------------------------

func _segna_modificato() -> void:
	modificato = true
	_uscire = false
	_da_registrare = true
	_verificatore = null
	_stato.text = "Modifiche non salvate."
	if _annulla != null:
		_annulla.disabled = false


## Mette da parte lo stato di prima dell'ultima modifica.
func _registra() -> void:
	if not _da_registrare:
		return
	_da_registrare = false
	var ora: String = JSON.stringify(avventura, "", false)
	if ora != _adesso:
		_passato.append(_adesso)
		if _passato.size() > ANNULLA_MASSIMO:
			_passato.pop_front()
		_adesso = ora


func _torna_indietro() -> void:
	_registra()
	if _passato.is_empty():
		return
	_adesso = _passato.pop_back()
	avventura = interi(JSON.parse_string(_adesso))
	while not _accettate.is_empty() and _accettate[-1]["prima"] == _adesso:
		_proposte.push_front(_accettate.pop_back()["proposta"])
	pacchetto.avventura = avventura
	# I muri disegnati stanno nelle immagini: si rifanno con le stanze di prima.
	for m in avventura.get("mappe", {}).values():
		if m.has("file_pulito"):
			_ridisegna_muri(m)
	_verificatore = null
	_disegna()
	_stato.text = "Ultima modifica annullata."


## Il JSON legge ogni numero coi decimali: "5.0" torna 5.
static func interi(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if v == floorf(v) and absf(v) < 1e15 else v
		TYPE_DICTIONARY:
			for k in v:
				v[k] = interi(v[k])
		TYPE_ARRAY:
			for i in range(v.size()):
				v[i] = interi(v[i])
	return v


func _ver() -> Verificatore:
	return Verificatore.new(avventura, amb, pacchetto.file)


## Il controllo completo, rifatto solo se qualcosa e' cambiato.
func _controllato() -> Verificatore:
	if _verificatore == null:
		_verificatore = _ver()
		_verificatore.esamina()
	return _verificatore


# --- Disegno --------------------------------------------------------------

func _disegna() -> void:
	_registra()
	_annulla.disabled = _passato.is_empty()
	_titolo_finestra.text = "Editor: %s" % avventura.get("titolo", pacchetto.titolo())
	Stile.svuota(_menu)
	for s in SEZIONI:
		var b: Button = Stile.bottone(s["nome"], "primario" if s["id"] == _sezione else "piatto", Vector2(140, 38))
		if s["id"] == "controllo" and _verificatore != null and _verificatore.quanti(0) + _verificatore.quanti(1) > 0:
			b.text = "Controllo (%d)" % (_verificatore.quanti(0) + _verificatore.quanti(1))
		var id: String = s["id"]
		b.pressed.connect(func(): _sezione = id; _scelto = ""; _scheda = ""; _pagina = 0; _filtro_luogo = ""; _disegna())
		_menu.add_child(b)
	Stile.svuota(_lista)
	Stile.svuota(_dettaglio)
	_lista.visible = _sezione_dati().has("chiave")
	match _sezione:
		"panoramica":
			_panoramica()
		"collegamenti":
			_collegamenti()
		"immagini":
			_immagini()
		"mappe":
			_mappe()
		"controllo":
			_controllo()
		_:
			_elenco()
			_scheda_elemento()
	_racconta_dove()


## Dice alla pagina che cosa si guarda.
func _racconta_dove() -> void:
	if not nella_pagina:
		return
	var nomi: String = ""
	if not _scelto.is_empty() and _sezione_dati().has("chiave"):
		var v: Dictionary = _elemento(_scelto)
		nomi = str(v.get("nome", v.get("titolo", v.get("etichetta", _scelto))))
		if _sezione == "azioni":
			nomi += "|" + str(avventura.get("luoghi", {}).get(v.get("luogo", ""), {}).get("nome", ""))
	mostrato.emit(_sezione, nomi)


func _sezione_dati() -> Dictionary:
	for s in SEZIONI:
		if s["id"] == _sezione:
			return s
	return {}


# --- Elenco degli elementi -------------------------------------------------

## Gli elementi della sezione come [{id, etichetta}].
func _elementi() -> Array:
	var s: Dictionary = _sezione_dati()
	var esito: Array = []
	var contenitore: Variant = avventura.get(s["chiave"], {} if s["tipo"] == "dizionario" else [])
	if s["tipo"] == "dizionario":
		for id in contenitore:
			var v: Dictionary = contenitore[id]
			esito.append({"id": str(id), "etichetta": str(v.get("nome", v.get("titolo", id)))})
		esito.sort_custom(func(a, b): return a["etichetta"] < b["etichetta"])
	else:
		for i in range(contenitore.size()):
			var v: Dictionary = contenitore[i]
			if _sezione == "azioni" and not _filtro_luogo.is_empty() and str(v.get("luogo", "")) != _filtro_luogo:
				continue
			var id: String = str(v.get("id", v.get("nome", "#%d" % (i + 1))))
			var etichetta: String = str(v.get("etichetta", v.get("nome", v.get("testo", id)))).left(60)
			if _sezione == "azioni":
				etichetta = "%s: %s" % [avventura.get("luoghi", {}).get(v.get("luogo", ""), {}).get("nome", "ovunque"), etichetta]
			esito.append({"id": id, "etichetta": etichetta})
		if _sezione == "azioni":
			esito.sort_custom(func(a, b): return a["etichetta"] < b["etichetta"])
	return esito


func _elenco() -> void:
	var elementi: Array = _elementi()
	var testa := HBoxContainer.new()
	_lista.add_child(testa)
	var conta: Label = Stile.etichetta("%d elementi" % elementi.size(), 13, Stile.TENUE, 90)
	conta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(conta)
	if _sezione == "azioni" and not _filtro_luogo.is_empty():
		var tutte: Button = Stile.bottone("Tutte", "piatto", Vector2(80, 38))
		tutte.tooltip_text = "Ora vedi solo le azioni di %s" % _filtro_luogo
		tutte.pressed.connect(func(): _filtro_luogo = ""; _pagina = 0; _disegna())
		testa.add_child(tutte)
		conta.text = "%d in %s" % [elementi.size(), avventura.get("luoghi", {}).get(_filtro_luogo, {}).get("nome", _filtro_luogo)]
	if elementi.size() > PER_PAGINA:
		var cerca: Button = Stile.bottone("Cerca", "piatto", Vector2(70, 38))
		cerca.pressed.connect(func(): SceltaVoce.apri(self, _sezione_dati()["nome"], elementi.map(func(e): return {"id": e["id"], "nome": e["etichetta"]}), func(x): _apri(_sezione, x, _scheda)))
		testa.add_child(cerca)
	var nuovo: Button = Stile.bottone("Nuovo", "normale", Vector2(72, 38))
	nuovo.pressed.connect(_nuovo)
	testa.add_child(nuovo)
	var pagine: int = maxi(1, ceili(float(elementi.size()) / PER_PAGINA))
	_pagina = clampi(_pagina, 0, pagine - 1)
	for i in range(_pagina * PER_PAGINA, mini(elementi.size(), (_pagina + 1) * PER_PAGINA)):
		var e: Dictionary = elementi[i]
		var b: Button = Stile.bottone(e["etichetta"], "primario" if e["id"] == _scelto else "normale", Vector2(240, 38))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var id: String = e["id"]
		b.pressed.connect(func(): _scelto = id; _disegna())
		_lista.add_child(b)
	var riempi := Control.new()
	riempi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista.add_child(riempi)
	var piede := HBoxContainer.new()
	_lista.add_child(piede)
	var prima: Button = Stile.bottone("Indietro", "piatto", Vector2(90, 38))
	prima.disabled = _pagina == 0
	prima.pressed.connect(func(): _pagina -= 1; _disegna())
	piede.add_child(prima)
	var numero: Label = Stile.etichetta("%d di %d" % [_pagina + 1, pagine], 13, Stile.TENUE, 80)
	numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piede.add_child(numero)
	var dopo: Button = Stile.bottone("Avanti", "piatto", Vector2(90, 38))
	dopo.disabled = _pagina >= pagine - 1
	dopo.pressed.connect(func(): _pagina += 1; _disegna())
	piede.add_child(dopo)


func _elemento(id: String) -> Dictionary:
	var s: Dictionary = _sezione_dati()
	if s["tipo"] == "dizionario":
		return avventura.get(s["chiave"], {}).get(id, {})
	for v in avventura.get(s["chiave"], []):
		if str(v.get("id", v.get("nome", ""))) == id:
			return v
	return {}


# --- Scheda di un elemento -------------------------------------------------

func _scheda_elemento() -> void:
	if _scelto.is_empty():
		_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Scegli un elemento dall'elenco per vederlo e modificarlo.", 15, Stile.TENUE, 300)))
		_dettaglio.add_child(Stile.a_capo(Stile.etichetta(_aiuto_sezione(), 14, Stile.TENUE, 300)))
		return
	var s: Dictionary = _sezione_dati()
	var v: Dictionary = _elemento(_scelto)
	if not s["schede"].any(func(x): return x[0] == _scheda):
		_scheda = s["schede"][0][0]
	var schede := HBoxContainer.new()
	schede.add_theme_constant_override("separation", 6)
	_dettaglio.add_child(schede)
	for scheda in s["schede"]:
		var b: Button = Stile.bottone(scheda[1], "primario" if _scheda == scheda[0] else "piatto", Vector2(100, 40))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vista: String = scheda[0]
		b.pressed.connect(func(): _scheda = vista; _disegna())
		schede.add_child(b)
	match _scheda:
		"contenuto":
			_contenuto_luogo(_scelto, v)
			return
		"dati":
			_scheda_dati(s, v)
		"uscite":
			_scheda_uscite(v)
		"quando":
			var titolo: String = {"azioni": "Si può fare se", "eventi": "Scatta quando", "orologi": "Corre se", "finali": "La storia finisce così quando"}.get(_sezione, "Se")
			_regole(EditorRegole.condizione(_ver(), self, v, s["condizione"], titolo))
		"effetti":
			_scheda_effetti(s, v)
		"json":
			_scheda_json(v)
	_piede_elemento(s)


func _regole(r: EditorRegole) -> void:
	r.cambiato.connect(func(scritto: bool):
		_segna_modificato()
		if not scritto:
			_registra())
	_dettaglio.add_child(r)


func _scheda_effetti(s: Dictionary, v: Dictionary) -> void:
	var rami: Array = s["rami"].duplicate()
	var dove: Dictionary = v
	if not s["in"].is_empty():
		if not v.has(s["in"]):
			v[s["in"]] = {}
		dove = v[s["in"]]
	if _sezione == "orologi":
		for i in range(1, int(v.get("massimo", 6)) + 1):
			rami.append(str(i))
	elif _sezione == "azioni":
		# Senza tiro c'e' solo "sempre": gli altri si mostrano se hanno qualcosa.
		rami = rami.filter(func(x): return x == "sempre" or v.has("prova") or not dove.get(x, []).is_empty())
	_regole(EditorRegole.effetti(_ver(), self, dove, rami))


## Un elemento cambia mentre si scrive: non serve premere niente.
func _scheda_dati(s: Dictionary, v: Dictionary) -> void:
	for c in s["campi"]:
		_campo(v, c[0], c[1])
	if _sezione == "azioni":
		_prova(v)
	if _sezione == "scontri":
		_combattenti(v)
	if _sezione in ["documenti", "png", "creature", "investigatori"]:
		var nome_file: String = str(v.get("file", v.get("ritratto", "")))
		var t: Texture2D = pacchetto.immagine(nome_file) if not nome_file.is_empty() else null
		if t != null:
			_dettaglio.add_child(_anteprima(t))
	if _sezione in ["eventi", "indizi", "scontri", "creature"]:
		_luoghi_collegati(_sezione, _scelto, v)
	var piste: String = _piste(_sezione, _scelto, v)
	if not piste.is_empty():
		var info: Label = Stile.a_capo(Stile.etichetta(piste, 13, Stile.TENUE, 300))
		info.max_lines_visible = 6
		info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_dettaglio.add_child(info)


func _anteprima(t: Texture2D) -> TextureRect:
	var a := TextureRect.new()
	a.texture = t
	a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	a.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	a.size_flags_vertical = Control.SIZE_EXPAND_FILL
	a.custom_minimum_size = Vector2(120, 90)
	return a


## Un campo che scrive direttamente in v[nome]. genere: riga, testo, numero,
## voce (un luogo), file (un'immagine dello zip).
func _campo(v: Dictionary, nome: String, genere: String, etichetta: String = "") -> void:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(riga)
	riga.add_child(Stile.etichetta({"citta": "Città", "ogni_minuti": "Ogni minuti", "file": "Immagine", "narrazione": "Come attacca", "breve": "Al ritorno"}.get(nome, nome.capitalize()) if etichetta.is_empty() else etichetta, 13, Stile.TENUE, 90))
	match genere:
		"testo":
			var t := TextEdit.new()
			t.text = str(v.get(nome, ""))
			t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			t.custom_minimum_size = Vector2(200, 80)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.size_flags_vertical = Control.SIZE_EXPAND_FILL
			t.size_flags_stretch_ratio = 0.5 if nome == "breve" else 1.0
			t.add_theme_font_override("font", Stile.NARRAZIONE)
			t.add_theme_font_size_override("font_size", 16)
			_senza_barra(t)
			riga.size_flags_vertical = Control.SIZE_EXPAND_FILL
			riga.size_flags_stretch_ratio = 0.4 if nome == "breve" else 1.0
			t.text_changed.connect(func(): v[nome] = t.text; _segna_modificato())
			riga.add_child(t)
		"voce", "file":
			var ora: String = str(v.get(nome, ""))
			var testo: String = ora.get_file() if genere == "file" else str(avventura.get("luoghi", {}).get(ora, {}).get("nome", ora))
			var b: Button = Stile.bottone(testo if not ora.is_empty() else ("Nessuna: scegli" if genere == "file" else "Ovunque"), "normale", Vector2(200, 40))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func():
				var voci: Array = EditorRegole.voci_di(_ver(), "luogo") if genere == "voce" else pacchetto.file.keys().map(func(f): return {"id": f, "nome": str(f).get_file()})
				voci.push_front({"id": "", "nome": "(ovunque)" if genere == "voce" else "(nessuna)"})
				SceltaVoce.apri(self, "Scegli il luogo" if genere == "voce" else "Scegli l'immagine", voci, func(x):
					if str(x).is_empty():
						v.erase(nome)
					else:
						v[nome] = x
					_segna_modificato()
					_disegna()))
			riga.add_child(b)
		_:
			var l := LineEdit.new()
			l.text = _testo(v.get(nome, ""))
			l.custom_minimum_size = Vector2(200, 40)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.text_changed.connect(func(x):
				if genere == "numero":
					if not x.is_valid_int():
						_stato.text = "%s deve essere un numero." % nome.capitalize()
						return
					v[nome] = int(x)
				else:
					v[nome] = x
				_segna_modificato())
			riga.add_child(l)


## Il tiro di un'azione: abilita', difficolta' e come si comporta.
func _prova(v: Dictionary) -> void:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(riga)
	riga.add_child(Stile.etichetta("Tiro", 13, Stile.TENUE, 90))
	var flusso := HFlowContainer.new()
	flusso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flusso.add_theme_constant_override("h_separation", 6)
	flusso.add_theme_constant_override("v_separation", 6)
	riga.add_child(flusso)
	var prova: Dictionary = v.get("prova", {})
	for a in prova.get("abilita", []):
		var b: Button = Stile.bottone(str(a), "normale", Vector2(0, 40))
		b.clip_text = false
		b.tooltip_text = "Tocca per toglierla"
		var quale: Variant = a
		b.pressed.connect(func():
			prova["abilita"].erase(quale)
			if prova["abilita"].is_empty():
				v.erase("prova")
			_segna_modificato()
			_disegna())
		flusso.add_child(b)
	var piu: Button = Stile.bottone("Aggiungi un'abilità" if prova.is_empty() else "Un'altra", "piatto", Vector2(150 if prova.is_empty() else 90, 40))
	piu.pressed.connect(func(): SceltaVoce.apri(self, "Quale abilità?", EditorRegole.voci_di(_ver(), "abilita"), func(x):
		if not v.has("prova"):
			v["prova"] = {"abilita": [], "difficolta": "normale"}
		v["prova"]["abilita"].append(x)
		_segna_modificato()
		_disegna()))
	flusso.add_child(piu)
	if not prova.is_empty():
		var difficile := HBoxContainer.new()
		difficile.add_theme_constant_override("separation", 8)
		_dettaglio.add_child(difficile)
		difficile.add_child(Stile.etichetta("Difficoltà", 13, Stile.TENUE, 90))
		for d in ["normale", "arduo", "estremo"]:
			var b: Button = Stile.bottone(d.capitalize(), "primario" if str(prova.get("difficolta", "normale")) == d else "piatto", Vector2(100, 40))
			var quale: String = d
			b.pressed.connect(func(): prova["difficolta"] = quale; _segna_modificato(); _disegna())
			difficile.add_child(b)
	var spunte := HBoxContainer.new()
	spunte.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(spunte)
	spunte.add_child(Stile.etichetta("Opzioni", 13, Stile.TENUE, 90))
	for o in [["ritentabile", "Ritentabile", false], ["una_volta", "Una volta", true], ["nascosta", "Nascosta", false], ["importante", "Importante", false]]:
		var chiave: String = o[0]
		var acceso: bool = v.get(chiave, o[2])
		var b: Button = Stile.bottone(o[1], "primario" if acceso else "piatto", Vector2(86, 40))
		b.pressed.connect(func(): v[chiave] = not acceso; _segna_modificato(); _disegna())
		spunte.add_child(b)
	if v.get("nascosta", false):
		_campo(v, "suggerimento", "riga")


func _combattenti(v: Dictionary) -> void:
	var elenco: Array = v.get("creature", [])
	for i in range(elenco.size()):
		var c: Dictionary = elenco[i]
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		_dettaglio.add_child(riga)
		riga.add_child(Stile.etichetta("Avversari" if i == 0 else "", 13, Stile.TENUE, 90))
		var n := LineEdit.new()
		n.text = _testo(c.get("numero", 1))
		n.custom_minimum_size = Vector2(60, 40)
		n.text_changed.connect(func(x): if x.is_valid_int(): c["numero"] = maxi(1, int(x)); _segna_modificato())
		riga.add_child(n)
		var b: Button = Stile.bottone(str(avventura.get("creature", {}).get(c.get("tipo", ""), {}).get("nome", c.get("tipo", ""))), "normale", Vector2(200, 40))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): SceltaVoce.apri(self, "Quale creatura?", EditorRegole.voci_di(_ver(), "creatura"), func(x): c["tipo"] = x; _segna_modificato(); _disegna()))
		riga.add_child(b)
		var via: Button = Stile.bottone("Togli", "piatto", Vector2(60, 40))
		via.pressed.connect(func(): elenco.erase(c); _segna_modificato(); _disegna())
		riga.add_child(via)
	var piu: Button = Stile.bottone("Aggiungi un avversario", "piatto", Vector2(200, 40))
	piu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	piu.pressed.connect(func(): SceltaVoce.apri(self, "Quale creatura?", EditorRegole.voci_di(_ver(), "creatura"), func(x):
		elenco.append({"tipo": x, "numero": 1})
		v["creature"] = elenco
		_segna_modificato()
		_disegna()))
	_dettaglio.add_child(piu)


## Le uscite di un luogo: dove portano, quanto ci si mette, a che condizione.
var _uscita_aperta: int = -1

func _scheda_uscite(v: Dictionary) -> void:
	var uscite: Array = v.get("uscite", [])
	if _uscita_aperta >= 0 and _uscita_aperta < uscite.size():
		var u: Dictionary = uscite[_uscita_aperta]
		var torna: Button = Stile.bottone("Torna alle uscite", "normale", Vector2(160, 40))
		torna.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		torna.pressed.connect(func(): _uscita_aperta = -1; _disegna())
		_dettaglio.add_child(torna)
		_regole(EditorRegole.condizione(_ver(), self, u, "condizione", "Si passa verso «%s» se" % avventura.get("luoghi", {}).get(u.get("verso", ""), {}).get("nome", u.get("verso", ""))))
		return
	_uscita_aperta = -1
	const QUANTE := 9
	var pagine: int = maxi(1, ceili(float(uscite.size()) / QUANTE))
	_pagina_uscite = clampi(_pagina_uscite, 0, pagine - 1)
	for i in range(_pagina_uscite * QUANTE, mini(uscite.size(), (_pagina_uscite + 1) * QUANTE)):
		var u: Dictionary = uscite[i]
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		_dettaglio.add_child(riga)
		var verso: String = str(u.get("verso", ""))
		var esiste: bool = avventura.get("luoghi", {}).has(verso)
		var b: Button = Stile.bottone(str(avventura.get("luoghi", {}).get(verso, {}).get("nome", verso + " (non esiste)")), "normale" if esiste else "primario", Vector2(120, 40))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): SceltaVoce.apri(self, "Dove porta?", EditorRegole.voci_di(_ver(), "luogo"), func(x): u["verso"] = x; _segna_modificato(); _disegna()))
		riga.add_child(b)
		var m := LineEdit.new()
		m.text = _testo(u.get("minuti", 1))
		m.custom_minimum_size = Vector2(48, 40)
		m.text_changed.connect(func(x): if x.is_valid_int(): u["minuti"] = int(x); _segna_modificato())
		riga.add_child(m)
		riga.add_child(Stile.etichetta("min", 13, Stile.TENUE, 28))
		var se: Button = Stile.bottone("Se...", "primario" if u.has("condizione") and not u["condizione"].is_empty() else "piatto", Vector2(50, 40))
		var quale: int = i
		se.pressed.connect(func(): _uscita_aperta = quale; _disegna())
		riga.add_child(se)
		var ritorno: bool = avventura.get("luoghi", {}).get(verso, {}).get("uscite", []).any(func(x): return str(x.get("verso", "")) == _scelto)
		var due: Button = Stile.bottone("Si torna" if ritorno else "Fai il ritorno", "piatto", Vector2(98, 40))
		due.disabled = ritorno or not esiste or verso == _scelto
		due.pressed.connect(func(): _ver()._uscita(verso, _scelto); _segna_modificato(); _disegna())
		riga.add_child(due)
		var via: Button = Stile.bottone("Togli", "piatto", Vector2(60, 40))
		via.pressed.connect(func(): uscite.erase(u); _segna_modificato(); _disegna())
		riga.add_child(via)
	var piede := HBoxContainer.new()
	piede.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(piede)
	var piu: Button = Stile.bottone("Aggiungi un'uscita", "normale", Vector2(180, 42))
	piu.pressed.connect(func(): SceltaVoce.apri(self, "Dove porta?", EditorRegole.voci_di(_ver(), "luogo"), func(x):
		uscite.append({"verso": x, "minuti": 5})
		v["uscite"] = uscite
		_segna_modificato()
		_disegna()))
	piede.add_child(piu)
	if pagine > 1:
		var altre: Button = Stile.bottone("Altre uscite (%d di %d)" % [_pagina_uscite + 1, pagine], "piatto", Vector2(180, 42))
		altre.pressed.connect(func(): _pagina_uscite = (_pagina_uscite + 1) % pagine; _disegna())
		piede.add_child(altre)
	var riempi := Control.new()
	riempi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dettaglio.add_child(riempi)

var _pagina_uscite: int = 0


## Tutto l'elemento in JSON, per quello che le altre schede non mostrano.
func _scheda_json(v: Dictionary) -> void:
	var json := TextEdit.new()
	json.text = JSON.stringify(v, "  ", false)
	json.custom_minimum_size = Vector2(200, 120)
	json.size_flags_vertical = Control.SIZE_EXPAND_FILL
	json.add_theme_font_size_override("font_size", 13)
	_senza_barra(json)
	_dettaglio.add_child(json)
	var applica: Button = Stile.bottone("Applica il JSON", "primario", Vector2(160, 42))
	applica.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	applica.pressed.connect(func():
		var letto: Variant = JSON.parse_string(json.text)
		if typeof(letto) != TYPE_DICTIONARY:
			_stato.text = "Non è JSON valido: controlla virgole, virgolette e parentesi."
			return
		if _sezione_dati()["tipo"] == "elenco":
			letto["nome" if _sezione == "investigatori" else "id"] = _scelto
		v.clear()
		v.merge(interi(letto))
		_segna_modificato()
		_disegna())
	_dettaglio.add_child(applica)


## In fondo: identificativo (rinominarlo aggiorna i riferimenti), duplica, elimina.
func _piede_elemento(s: Dictionary) -> void:
	var riempi := Control.new()
	riempi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	riempi.size_flags_stretch_ratio = 0.001
	_dettaglio.add_child(riempi)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(tasti)
	var campo_id := LineEdit.new()
	campo_id.text = _scelto
	campo_id.custom_minimum_size = Vector2(80, 40)
	campo_id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campo_id.tooltip_text = "Identificativo"
	tasti.add_child(campo_id)
	var rinomina: Button = Stile.bottone("Rinomina", "piatto", Vector2(88, 40))
	rinomina.pressed.connect(func(): _rinomina(campo_id.text.strip_edges()))
	tasti.add_child(rinomina)
	var duplica: Button = Stile.bottone("Duplica", "piatto", Vector2(80, 40))
	duplica.pressed.connect(_duplica)
	tasti.add_child(duplica)
	if s.has("cosa") and s["cosa"] in ["luogo", "png", "indizio", "creatura"]:
		var unisci: Button = Stile.bottone("Unisci a...", "piatto", Vector2(94, 40))
		unisci.pressed.connect(func(): SceltaVoce.apri(self, "Con quale è la stessa cosa? Resta quella che scegli.", EditorRegole.voci_di(_ver(), s["cosa"]).filter(func(x): return x["id"] != _scelto), func(x):
			Verificatore.unisci(avventura, s["cosa"], x, _scelto)
			_scelto = x
			_segna_modificato()
			_disegna()))
		tasti.add_child(unisci)
	var elimina: Button = Stile.bottone("Elimina", "piatto", Vector2(78, 40))
	elimina.pressed.connect(_elimina)
	tasti.add_child(elimina)


func _rinomina(nuovo: String) -> void:
	var s: Dictionary = _sezione_dati()
	if nuovo.is_empty() or nuovo == _scelto:
		return
	if _elementi().any(func(e): return e["id"] == nuovo):
		_stato.text = "Esiste già un elemento con identificativo %s." % nuovo
		return
	if s["tipo"] == "dizionario":
		avventura[s["chiave"]][nuovo] = avventura[s["chiave"]][_scelto]
		avventura[s["chiave"]].erase(_scelto)
	else:
		_elemento(_scelto)["nome" if _sezione == "investigatori" else "id"] = nuovo
	if s.has("cosa"):
		Verificatore.sostituisci(avventura, s["cosa"], _scelto, nuovo)
	_scelto = nuovo
	_segna_modificato()
	_disegna()
	_stato.text = "Rinominato, e aggiornato dovunque era citato."


## Da un'azione, un indizio, uno scontro o una creatura, i luoghi dove
## compare, da toccare per tornare al luogo.
func _luoghi_collegati(sezione: String, id: String, v: Dictionary) -> void:
	var dove: Array = []
	for l in avventura.get("luoghi", {}):
		if sezione == "azioni":
			if str(v.get("luogo", "")) == l:
				dove.append(l)
			continue
		var c: Dictionary = contenuto_luogo(l)
		var chiave: String = {"eventi": "eventi", "indizi": "indizi", "scontri": "scontri", "creature": "creature"}[sezione]
		var elenco: Array = c[chiave]
		if sezione == "eventi":
			elenco = elenco.map(func(e): return str(e.get("id", "")))
		if elenco.has(id):
			dove.append(l)
	var nomi: Array = dove.map(func(l): return {"testo": avventura["luoghi"][l].get("nome", l), "sezione": "luoghi", "id": l})
	if sezione == "azioni" and dove.is_empty():
		nomi = [{"testo": "ovunque"}]
	_riga_voci("Luogo" if sezione == "azioni" else "Nei luoghi", nomi)


## Numeri interi senza ".0" (il JSON li legge come decimali).
func _testo(valore: Variant) -> String:
	if typeof(valore) == TYPE_FLOAT and valore == floorf(valore):
		return str(int(valore))
	return str(valore)


## Il testo lungo si scorre col dito o con la rotella, senza barra visibile.
func _senza_barra(t: TextEdit) -> void:
	t.get_v_scroll_bar().self_modulate = Color(1, 1, 1, 0)
	t.get_v_scroll_bar().mouse_filter = Control.MOUSE_FILTER_IGNORE


func _nuovo() -> void:
	var s: Dictionary = _sezione_dati()
	var id: String = "nuovo_%d" % (Time.get_ticks_msec() % 100000)
	if s["tipo"] == "dizionario":
		var contenitore: Dictionary = avventura.get(s["chiave"], {})
		contenitore[id] = {}
		avventura[s["chiave"]] = contenitore
	else:
		var elenco: Array = avventura.get(s["chiave"], [])
		elenco.append({"id": id} if s["id"] != "investigatori" else {"nome": id})
		avventura[s["chiave"]] = elenco
	_scelto = id
	_segna_modificato()
	_disegna()


func _duplica() -> void:
	var s: Dictionary = _sezione_dati()
	var copia: Dictionary = _elemento(_scelto).duplicate(true)
	var id: String = _scelto + "_copia"
	if s["tipo"] == "dizionario":
		avventura[s["chiave"]][id] = copia
	else:
		if s["id"] == "investigatori":
			copia["nome"] = id
		else:
			copia["id"] = id
		avventura[s["chiave"]].append(copia)
	_scelto = id
	_segna_modificato()
	_disegna()


func _elimina() -> void:
	var s: Dictionary = _sezione_dati()
	if s["tipo"] == "dizionario":
		avventura[s["chiave"]].erase(_scelto)
	else:
		avventura[s["chiave"]] = avventura[s["chiave"]].filter(func(v): return str(v.get("id", v.get("nome", ""))) != _scelto)
	_scelto = ""
	_segna_modificato()
	_disegna()
	_stato.text = "Elemento eliminato. Usa Controllo per trovare i riferimenti rimasti."


func _aiuto_sezione() -> String:
	match _sezione:
		"luoghi":
			return "Ogni luogo ha nome, zona (per scegliere la mappa), descrizione al primo arrivo e versione breve per i ritorni. Le uscite e la posizione sulla mappa stanno negli altri dati."
		"azioni":
			return "Le azioni sono i pulsanti che il giocatore vede in un luogo. La prova indica abilità e difficoltà; gli esiti dicono che cosa succede con un successo normale, arduo, estremo o con un fallimento."
		"indizi":
			return "Per ogni indizio l'editor mostra le piste: dove si trova e che cosa sblocca."
		"eventi":
			return "Gli eventi scattano da soli quando la condizione \"quando\" diventa vera."
		"orologi":
			return "Gli orologi avanzano col tempo di gioco; a ogni passo possono avere effetti."
		"documenti":
			return "Lettere, foto e fogli da mostrare ai giocatori: compaiono con l'effetto «Mostra il documento»."
		"png":
			return "Le persone della storia: si conoscono con l'effetto «Incontrano»."
	return ""


# --- Piste: da dove arriva qualcosa e a che cosa serve ---------------------

## Cerca nell'avventura chi produce e chi richiede un indizio, un fatto,
## un luogo o un oggetto.
func riferimenti(tipo: String, id: String) -> Dictionary:
	var da: Array = []
	var per: Array = []
	for a in avventura.get("azioni", []):
		var nome: String = "azione %s" % a.get("etichetta", a.get("id", ""))
		_cerca(a.get("esiti", {}), tipo, id, false, nome, da, per)
		_cerca(a.get("condizione", {}), tipo, id, true, nome, da, per)
	for e in avventura.get("eventi", []):
		var nome_e: String = "evento %s" % e.get("id", "")
		_cerca(e.get("effetti", []), tipo, id, false, nome_e, da, per)
		_cerca(e.get("quando", {}), tipo, id, true, nome_e, da, per)
	for o in avventura.get("orologi", {}):
		_cerca(avventura["orologi"][o].get("passi", {}), tipo, id, false, "orologio %s" % o, da, per)
		_cerca(avventura["orologi"][o].get("attivo_se", {}), tipo, id, true, "orologio %s" % o, da, per)
	for s in avventura.get("scontri", {}):
		_cerca(avventura["scontri"][s], tipo, id, false, "scontro %s" % s, da, per)
	for f in avventura.get("finali", []):
		_cerca(f.get("condizione", {}), tipo, id, true, "finale %s" % f.get("id", ""), da, per)
	for l in avventura.get("luoghi", {}):
		for u in avventura["luoghi"][l].get("uscite", []):
			_cerca(u.get("condizione", {}), tipo, id, true, "uscita da %s verso %s" % [l, u.get("verso", "")], da, per)
	return {"da": _unici(da), "per": _unici(per)}


func _cerca(nodo: Variant, tipo: String, id: String, condizione: bool, nome: String, da: Array, per: Array) -> void:
	if typeof(nodo) == TYPE_DICTIONARY:
		if str(nodo.get(tipo, "")) == id:
			(per if condizione else da).append(nome)
		for chiave in nodo:
			_cerca(nodo[chiave], tipo, id, condizione or CONDIZIONI.has(chiave), nome, da, per)
	elif typeof(nodo) == TYPE_ARRAY:
		for x in nodo:
			_cerca(x, tipo, id, condizione, nome, da, per)


func _unici(elenco: Array) -> Array:
	var visti: Dictionary = {}
	for x in elenco:
		visti[x] = true
	return visti.keys()


func _piste(sezione: String, id: String, v: Dictionary) -> String:
	var righe: Array = []
	match sezione:
		"indizi":
			var r: Dictionary = riferimenti("indizio", id)
			righe.append("Si trova con: " + (", ".join(r["da"]) if not r["da"].is_empty() else "NESSUNA AZIONE: indizio irraggiungibile"))
			righe.append("Sblocca: " + (", ".join(r["per"]) if not r["per"].is_empty() else "niente, è solo informazione"))
		"luoghi":
			var verso: Array = []
			for u in v.get("uscite", []):
				verso.append(avventura.get("luoghi", {}).get(u.get("verso", ""), {}).get("nome", u.get("verso", "")))
			var da: Array = []
			for l in avventura.get("luoghi", {}):
				for u in avventura["luoghi"][l].get("uscite", []):
					if u.get("verso", "") == id:
						da.append(avventura["luoghi"][l].get("nome", l))
			var qui: int = avventura.get("azioni", []).filter(func(a): return a.get("luogo", "") == id).size()
			righe.append("Porta a: %s. Ci si arriva da: %s. Azioni qui: %d." % [", ".join(verso) if not verso.is_empty() else "nessun luogo", ", ".join(da) if not da.is_empty() else "nessun luogo", qui])
		"azioni", "eventi":
			var prodotti: Array = []
			_raccogli(v.get("esiti", v.get("effetti", {})), prodotti)
			var richieste: Array = []
			_raccogli(v.get("condizione", v.get("quando", {})), richieste)
			if not prodotti.is_empty():
				righe.append("Produce: " + ", ".join(_unici(prodotti)))
			if not richieste.is_empty():
				righe.append("Richiede: " + ", ".join(_unici(richieste)))
	return "\n".join(righe)


func _raccogli(nodo: Variant, esito: Array) -> void:
	if typeof(nodo) == TYPE_DICTIONARY:
		for tipo in ["indizio", "fatto", "oggetto", "scontro", "finale"]:
			if nodo.has(tipo) and typeof(nodo[tipo]) == TYPE_STRING:
				esito.append("%s %s" % [tipo, nodo[tipo]])
		for chiave in nodo:
			_raccogli(nodo[chiave], esito)
	elif typeof(nodo) == TYPE_ARRAY:
		for x in nodo:
			_raccogli(x, esito)


# --- Contenuto di un luogo: tutto quello che c'e' e succede li' -------------

## Quante voci per riga nel contenuto di un luogo: se non ci stanno tutte
## nella finestra si stringe da solo.
var _max_voci: int = 6
var _luogo_misurato: String = ""


func _misura_contenuto() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree() and _sezione == "luoghi" and _scheda == "contenuto" and _max_voci > 1 and get_child(0).get_combined_minimum_size().y > size.y + 1:
		_max_voci -= 1
		_disegna()


## I valori di una chiave dentro una struttura annidata (esiti, effetti).
func _trova(nodo: Variant, chiave: String, esito: Array) -> void:
	if typeof(nodo) == TYPE_DICTIONARY:
		if nodo.has(chiave):
			var x: Variant = nodo[chiave]
			if typeof(x) == TYPE_ARRAY:
				for y in x:
					esito.append(str(y))
			elif typeof(x) == TYPE_STRING:
				esito.append(x)
		for k in nodo:
			_trova(nodo[k], chiave, esito)
	elif typeof(nodo) == TYPE_ARRAY:
		for y in nodo:
			_trova(y, chiave, esito)


## Le azioni, gli eventi e gli scontri di un luogo, e quello che producono.
func contenuto_luogo(id: String) -> Dictionary:
	var azioni: Array = avventura.get("azioni", []).filter(func(a): return str(a.get("luogo", "")) == id)
	var eventi: Array = []
	for e in avventura.get("eventi", []):
		var dove: Array = []
		_trova(e.get("quando", {}), "qualcuno_in", dove)
		_trova(e.get("quando", {}), "tutti_in", dove)
		if dove.has(id):
			eventi.append(e)
	var sorgenti: Array = []
	for a in azioni:
		sorgenti.append(a.get("esiti", {}))
	for e in eventi:
		sorgenti.append(e.get("effetti", []))
	var scontri: Array = []
	_trova(sorgenti, "scontro", scontri)
	scontri = _unici(scontri)
	for sc in scontri:
		sorgenti.append(avventura.get("scontri", {}).get(sc, {}))
	var indizi: Array = []
	_trova(sorgenti, "indizio", indizi)
	var documenti: Array = []
	_trova(sorgenti, "documento", documenti)
	var persone: Array = []
	_trova(sorgenti, "incontra", persone)
	for a in azioni:
		if a.has("con"):
			persone.append(str(a["con"]))
	var creature: Array = []
	for sc in scontri:
		var dati: Dictionary = avventura.get("scontri", {}).get(sc, {})
		if dati.has("creatura"):
			creature.append(str(dati["creatura"]))
		for c in dati.get("creature", []):
			if typeof(c) == TYPE_DICTIONARY:
				creature.append(str(c.get("tipo", "")))
	var verso: Array = []
	var luogo: Dictionary = avventura.get("luoghi", {}).get(id, {})
	for u in luogo.get("uscite", []):
		verso.append({"id": str(u.get("verso", "")), "condizione": u.has("condizione"), "minuti": u.get("minuti", 0)})
	var da: Array = []
	for l in avventura.get("luoghi", {}):
		for u in avventura["luoghi"][l].get("uscite", []):
			if u.get("verso", "") == id:
				da.append(str(l))
	return {"azioni": azioni, "eventi": eventi, "scontri": scontri, "indizi": _unici(indizi), "documenti": _unici(documenti),
		"persone": _unici(persone), "creature": _unici(creature), "verso": verso, "da": _unici(da), "mappe": luogo.get("mappa", {}).keys()}


func _contenuto_luogo(id: String, v: Dictionary) -> void:
	if _luogo_misurato != id:
		_luogo_misurato = id
		_max_voci = 6
	_misura_contenuto.call_deferred()
	var c: Dictionary = contenuto_luogo(id)
	_dettaglio.add_child(Stile.titolo(str(v.get("nome", id)), 22, Stile.ACCENTO, 200))
	var descrizione: Label = Stile.a_capo(Stile.etichetta(str(v.get("descrizione", v.get("breve", ""))), 14, Stile.TENUE, 300))
	descrizione.max_lines_visible = 2
	descrizione.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_dettaglio.add_child(descrizione)
	var luoghi: Dictionary = avventura.get("luoghi", {})
	var verso_id: Array = c["verso"].map(func(u): return u["id"])
	# Piu' uscite per lo stesso luogo (di giorno, di notte) sono una voce sola.
	var viste: Dictionary = {}
	for u in c["verso"]:
		if not viste.has(u["id"]) or not u["condizione"]:
			viste[u["id"]] = u
	_riga_voci("Porta a (%d)" % viste.size(), _al_massimo(viste.values().map(func(u): return {"testo": "%s%s" % [luoghi.get(u["id"], {}).get("nome", u["id"]), " (se...)" if u["condizione"] else ""], "sezione": "luoghi", "id": u["id"]}), {"testo": "tutti", "sezione": "collegamenti", "id": ""}))
	# Gli arrivi che non sono gia' uscite: i passaggi a senso unico.
	var solo_arrivi: Array = c["da"].filter(func(l): return not verso_id.has(l))
	_riga_voci("Ci si arriva da", _al_massimo(solo_arrivi.map(func(l): return {"testo": luoghi.get(l, {}).get("nome", l), "sezione": "luoghi", "id": l}), {"testo": "tutti", "sezione": "collegamenti", "id": ""}))
	# Le azioni con la stessa etichetta (dormire, aspettare...) diventano una voce sola.
	var gruppi: Dictionary = {}
	for a in c["azioni"]:
		var et: String = str(a.get("etichetta", a["id"])).left(38) + (" [tiro]" if a.has("prova") else "")
		if not gruppi.has(et):
			gruppi[et] = []
		gruppi[et].append(str(a["id"]))
	var azioni: Array = []
	for et in gruppi:
		if gruppi[et].size() == 1:
			azioni.append({"testo": et, "sezione": "azioni", "id": gruppi[et][0]})
		else:
			azioni.append({"testo": "%s (%d varianti)" % [et, gruppi[et].size()], "filtro": id})
	_riga_voci("Azioni (%d)" % c["azioni"].size(), _al_massimo(azioni, {"testo": "tutte", "filtro": id}))
	_riga_voci("Indizi", _al_massimo(c["indizi"].map(func(i): return {"testo": avventura.get("indizi", {}).get(i, {}).get("titolo", i), "sezione": "indizi", "id": i}), {"testo": "nelle azioni", "filtro": id}))
	_riga_voci("Eventi", _al_massimo(c["eventi"].map(func(e): return {"testo": str(e.get("id", "")), "sezione": "eventi", "id": str(e.get("id", ""))}), {"testo": "nelle azioni", "filtro": id}))
	_riga_voci("Scontri", _al_massimo(c["scontri"].map(func(x): return {"testo": avventura.get("scontri", {}).get(x, {}).get("nome", x), "sezione": "scontri", "id": x}), {"testo": "nelle azioni", "filtro": id}))
	_riga_voci("Creature", _al_massimo(c["creature"].map(func(x): return {"testo": avventura.get("creature", {}).get(x, {}).get("nome", x), "sezione": "creature", "id": x}), {"testo": "nelle azioni", "filtro": id}))
	_riga_voci("Persone", _al_massimo(c["persone"].map(func(x): return {"testo": avventura.get("png", {}).get(x, {}).get("nome", x), "sezione": "png", "id": x}), {"testo": "nelle azioni", "filtro": id}))
	_riga_voci("Sulle mappe", c["mappe"].map(func(x): return {"testo": x, "sezione": "mappe", "id": x}))
	# Documenti e illustrazioni: le immagini, piccole, da toccare.
	var documenti: Dictionary = avventura.get("documenti", {})
	if not c["documenti"].is_empty():
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		_dettaglio.add_child(riga)
		riga.add_child(Stile.etichetta("Documenti", 13, Stile.TENUE, 110))
		var flusso := HFlowContainer.new()
		flusso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga.add_child(flusso)
		for d in c["documenti"].slice(0, _max_voci + 1):
			var dati: Dictionary = documenti.get(d, {})
			var file: String = str(dati.get("file", ""))
			var t: Texture2D = pacchetto.immagine(file) if not file.is_empty() else null
			var b := Button.new()
			b.custom_minimum_size = Vector2(58, 58)
			b.tooltip_text = str(dati.get("titolo", d))
			if t != null:
				b.icon = t
				b.expand_icon = true
			else:
				b.text = str(dati.get("titolo", d)).left(12)
			var nome: String = file
			b.pressed.connect(func():
				for k in pacchetto.file:
					if str(k).ends_with(nome) and not nome.is_empty():
						_sezione = "immagini"
						_scelto = k
				_disegna())
			flusso.add_child(b)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(tasti)
	var nuova: Button = Stile.bottone("Nuova azione qui", "normale", Vector2(180, 44))
	nuova.pressed.connect(func():
		_sezione = "azioni"
		_filtro_luogo = id
		_nuovo()
		var ultima: Dictionary = avventura["azioni"][-1]
		ultima["luogo"] = id
		_disegna())
	tasti.add_child(nuova)


## Al massimo _max_voci voci; le altre in una voce sola che apre l'elenco.
func _al_massimo(voci: Array, altre: Dictionary) -> Array:
	if voci.size() <= _max_voci:
		return voci
	var esito: Array = voci.slice(0, _max_voci - 1)
	var ultima: Dictionary = altre.duplicate()
	ultima["testo"] = "e altre %d: %s" % [voci.size() - _max_voci + 1, altre["testo"]]
	esito.append(ultima)
	return esito


## Una riga dell'elenco di un luogo: etichetta e voci da toccare.
func _riga_voci(titolo: String, voci: Array) -> void:
	if voci.is_empty():
		return
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(riga)
	var t: Label = Stile.etichetta(titolo, 13, Stile.TENUE, 110)
	t.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	riga.add_child(t)
	var flusso := HFlowContainer.new()
	flusso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flusso.add_theme_constant_override("h_separation", 6)
	flusso.add_theme_constant_override("v_separation", 6)
	riga.add_child(flusso)
	for voce in voci:
		var b: Button = Stile.bottone(str(voce["testo"]), "normale", Vector2(0, 32))
		b.add_theme_font_size_override("font_size", 12)
		# Le voci si allargano col testo e vanno a capo nella riga.
		b.clip_text = false
		if voce.has("filtro"):
			var f: String = voce["filtro"]
			b.pressed.connect(func(): _sezione = "azioni"; _filtro_luogo = f; _scelto = ""; _pagina = 0; _disegna())
		elif voce.has("sezione"):
			var sez: String = voce["sezione"]
			var id: String = voce["id"]
			b.pressed.connect(func(): _sezione = sez; _scelto = id; _pagina = 0; _scheda = ""; _filtro_luogo = ""; _disegna())
			if sez == "collegamenti":
				b.pressed.connect(func(): _scelto = "", CONNECT_DEFERRED)
		else:
			b.disabled = true
		flusso.add_child(b)


# --- Panoramica -------------------------------------------------------------

func _panoramica() -> void:
	var inizio: Dictionary = avventura.get("inizio", {})
	avventura["inizio"] = inizio
	_campo(avventura, "titolo", "riga")
	_campo(pacchetto.manifesto, "descrizione", "testo", "Per la biblioteca")
	for c in [["giocatori", "Giocatori"], ["durata", "Durata"], ["autori", "Autori"]]:
		_campo(pacchetto.manifesto, c[0], "riga", c[1])
	_campo(pacchetto.manifesto, "copertina", "file", "Copertina")
	_campo(inizio, "luogo", "voce", "Si parte da")
	_campo(inizio, "ora", "riga", "Ora di partenza")
	_campo(inizio, "testo", "testo", "Apertura")
	var conti: Array = []
	for s in SEZIONI:
		if s.has("chiave"):
			conti.append("%s %d" % [s["nome"].to_lower(), avventura.get(s["chiave"], []).size()])
	var l: Label = Stile.a_capo(Stile.etichetta("Contiene: " + ", ".join(conti) + ". Identificativo: " + pacchetto.id(), 13, Stile.TENUE, 300))
	_dettaglio.add_child(l)


# --- Collegamenti: la rete dei luoghi ---------------------------------------

## Due viste: la rete dei luoghi e la catena di una cosa (da dove arriva,
## a che cosa serve).
var _vista_rete: String = "luoghi"
var _al_centro: String = ""

func _collegamenti() -> void:
	var schede := HBoxContainer.new()
	schede.add_theme_constant_override("separation", 6)
	_dettaglio.add_child(schede)
	for x in [["luoghi", "Luoghi"], ["piste", "Piste degli indizi"]]:
		var b: Button = Stile.bottone(x[1], "primario" if _vista_rete == x[0] else "piatto", Vector2(160, 40))
		var quale: String = x[0]
		b.pressed.connect(func(): _vista_rete = quale; _disegna())
		schede.add_child(b)
	var v: Verificatore = _controllato()
	if _vista_rete == "luoghi":
		schede.add_child(Stile.a_capo(Stile.etichetta("Tocca un luogo per aprirlo. Tratteggiate le uscite con una condizione, in azzurro i passaggi fatti da un'azione, in rosso i luoghi irraggiungibili; il numero conta le azioni.", 13, Stile.TENUE, 300)))
		var grafo := GrafoLuoghi.new(avventura)
		grafo.irraggiungibili = avventura.get("luoghi", {}).keys().filter(func(l): return not v.stato["cose"].has("luogo:" + l))
		grafo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grafo.luogo_scelto.connect(func(id): _apri("luoghi", id))
		_dettaglio.add_child(grafo)
		return
	for x in [["finale", "Un finale"], ["indizio", "Un indizio"], ["fatto", "Un fatto"], ["oggetto", "Un oggetto"]]:
		var b: Button = Stile.bottone(x[1], "normale", Vector2(110, 40))
		var tipo: String = x[0]
		b.custom_minimum_size.x = 96
		b.pressed.connect(func(): SceltaVoce.apri(self, "Quale metto al centro?", EditorRegole.voci_di(v, tipo), func(id): _al_centro = "%s:%s" % [tipo, id]; _disegna()))
		schede.add_child(b)
	if _al_centro.is_empty() and not avventura.get("finali", []).is_empty():
		_al_centro = "finale:" + str(avventura["finali"][0].get("id", ""))
	var catena := CatenaIndizi.new(v, _al_centro)
	catena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	catena.centrata.connect(func(cosa): _al_centro = cosa; _disegna())
	catena.aperta.connect(func(sezione, id): _apri(sezione, id))
	_dettaglio.add_child(catena)


# --- Immagini ----------------------------------------------------------------

# --- Mappe e nebbia: le zone che i giocatori non hanno ancora scoperto ------

var _zona: String = ""
var _modo_mappa: String = "luoghi"
var _zoom_mappa: float = 1.0
var _sposta_mappa: Vector2 = Vector2.ZERO
var _mappa_viva: EditorMappa
var _posa: String = ""
var _bacchetta: bool = false


## La mappa con l'ingrandimento di prima.
func _vista_mappa() -> EditorMappa:
	if is_instance_valid(_mappa_viva):
		_zoom_mappa = _mappa_viva.zoom
		_sposta_mappa = _mappa_viva.spostamento
	var v := EditorMappa.new()
	v.zoom = _zoom_mappa
	v.spostamento = _sposta_mappa
	_mappa_viva = v
	return v


func _nuova_mappa(titolo: String, nome_file: String) -> void:
	var mappe: Dictionary = avventura.get("mappe", {})
	var id: String = titolo.to_lower().replace(" ", "_").validate_node_name()
	while mappe.has(id):
		id += "_2"
	mappe[id] = {"titolo": titolo.replace("_", " ").capitalize(), "file": nome_file, "zone": []}
	avventura["mappe"] = mappe
	_scelto = id
	_zoom_mappa = 1.0
	_sposta_mappa = Vector2.ZERO
	_mappa_viva = null
	_segna_modificato()
	_disegna()


## I luoghi sulla mappa: si trascinano; quelli che mancano si posano.
func _luoghi_mappa(mappa: Dictionary) -> void:
	var luoghi: Dictionary = avventura.get("luoghi", {})
	_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Trascina un luogo per spostarlo." if _posa.is_empty() else "Tocca la mappa dove si trova «%s»." % luoghi.get(_posa, {}).get("nome", _posa), 13, Stile.TENUE if _posa.is_empty() else Stile.ACCENTO, 300)))
	var vista: EditorMappa = _vista_mappa()
	vista.modo = "luoghi"
	vista.immagine = pacchetto.immagine(str(mappa.get("file", "")))
	vista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vista.custom_minimum_size = Vector2(300, 240)
	vista.da_posare = _posa
	vista.luogo = _zona
	for l in luoghi:
		if luoghi[l].get("mappa", {}).has(_scelto):
			var dove: Array = luoghi[l]["mappa"][_scelto]
			vista.luoghi.append({"id": l, "nome": luoghi[l].get("nome", l), "pos": Vector2(dove[0], dove[1])})
	vista.luogo_scelto.connect(func(l): _zona = l; _disegna())
	vista.luogo_spostato.connect(func(l, dove: Vector2):
		var m: Dictionary = luoghi[l].get("mappa", {})
		m[_scelto] = [dove.x, dove.y]
		luoghi[l]["mappa"] = m
		# La mappa si apre quando il gruppo e' in una delle sue zone.
		var zone: Array = mappa.get("zone", [])
		var z: String = str(luoghi[l].get("zona", ""))
		if not z.is_empty() and not zone.has(z):
			zone.append(z)
		mappa["zone"] = zone
		_zona = l
		_posa = ""
		_segna_modificato()
		_disegna())
	_dettaglio.add_child(vista)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(riga)
	var mancano: Array = EditorRegole.voci_di(_ver(), "luogo").filter(func(x): return not luoghi[x["id"]].get("mappa", {}).has(_scelto))
	var posa: Button = Stile.bottone("Posa un luogo (%d)" % mancano.size(), "normale", Vector2(150, 40))
	posa.pressed.connect(func(): SceltaVoce.apri(self, "Quale luogo?", mancano, func(x): _posa = x; _disegna()))
	riga.add_child(posa)
	if luoghi.has(_zona) and luoghi[_zona].get("mappa", {}).has(_scelto):
		var via: Button = Stile.bottone("Togli «%s»" % luoghi[_zona].get("nome", _zona), "piatto", Vector2(130, 40))
		via.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		via.pressed.connect(func(): luoghi[_zona]["mappa"].erase(_scelto); _segna_modificato(); _disegna())
		riga.add_child(via)
		var apri: Button = Stile.bottone("Apri il luogo", "piatto", Vector2(120, 40))
		apri.pressed.connect(func(): _apri("luoghi", _zona))
		riga.add_child(apri)
		return
	var titolo := LineEdit.new()
	titolo.text = str(mappa.get("titolo", _scelto))
	titolo.custom_minimum_size = Vector2(90, 40)
	titolo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titolo.text_changed.connect(func(t): mappa["titolo"] = t; _segna_modificato())
	riga.add_child(titolo)
	var coperta: bool = typeof(mappa.get("velo")) == TYPE_DICTIONARY or mappa.get("velo", false) == true
	var velo: Button = Stile.bottone("Si scopre pian piano" if coperta else "Si vede tutta", "primario" if coperta else "piatto", Vector2(150, 40))
	velo.pressed.connect(func(): mappa["velo"] = not coperta; _segna_modificato(); _disegna())
	riga.add_child(velo)
	var elimina: Button = Stile.bottone("Elimina", "piatto", Vector2(76, 40))
	elimina.pressed.connect(func():
		avventura["mappe"].erase(_scelto)
		for l in luoghi:
			luoghi[l].get("mappa", {}).erase(_scelto)
		_scelto = ""
		_segna_modificato()
		_disegna())
	riga.add_child(elimina)
var _stanza: String = ""
var _vertice: int = -1


func _mappe() -> void:
	_lista.visible = true
	var mappe: Dictionary = avventura.get("mappe", {})
	_lista.add_child(Stile.etichetta("%d mappe" % mappe.size(), 13, Stile.TENUE, 200))
	if _scelto.is_empty() or not mappe.has(_scelto):
		_scelto = mappe.keys()[0] if not mappe.is_empty() else ""
		_zona = ""
	for id in mappe:
		var b: Button = Stile.bottone(str(mappe[id].get("titolo", id)), "primario" if id == _scelto else "normale", Vector2(240, 40))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var scelto: String = id
		b.pressed.connect(func(): _scelto = scelto; _zona = ""; _stanza = ""; _vertice = -1; _zoom_mappa = 1.0; _sposta_mappa = Vector2.ZERO; _posa = ""; _disegna())
		_lista.add_child(b)
	var riempi := Control.new()
	riempi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista.add_child(riempi)
	var da_file: Button = Stile.bottone("Usa un'immagine dello zip", "normale", Vector2(240, 40))
	da_file.pressed.connect(func(): SceltaVoce.apri(self, "Quale immagine è una mappa?", pacchetto.file.keys().map(func(f): return {"id": f, "nome": str(f).get_file()}), func(f): _nuova_mappa(str(f).get_file().get_basename(), str(f))))
	_lista.add_child(da_file)
	var bianca: Button = Stile.bottone("Mappa nuova da disegnare", "normale", Vector2(240, 40))
	bianca.pressed.connect(func():
		var n: int = 1
		while pacchetto.file.has("immagini/mappa_nuova_%d.png" % n):
			n += 1
		pacchetto.file["immagini/mappa_nuova_%d.png" % n] = EditorMappa.foglio().save_png_to_buffer()
		_modo_mappa = "stanze"
		_nuova_mappa("Mappa nuova %d" % n, "immagini/mappa_nuova_%d.png" % n))
	_lista.add_child(bianca)
	if _scelto.is_empty():
		_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Il modulo non ha mappe: scegli un'immagine dello zip o disegnane una nuova.", 15, Stile.TENUE, 300)))
		return
	var mappa: Dictionary = mappe[_scelto]
	var schede := HBoxContainer.new()
	schede.add_theme_constant_override("separation", 6)
	_dettaglio.add_child(schede)
	for scheda in [["luoghi", "Luoghi"], ["stanze", "Stanze"], ["porte", "Porte"], ["zone", "Nebbia"]]:
		var b: Button = Stile.bottone(scheda[1], "primario" if _modo_mappa == scheda[0] else "piatto", Vector2(76, 40))
		var m: String = scheda[0]
		b.pressed.connect(func(): _modo_mappa = m; _posa = ""; _disegna())
		schede.add_child(b)
	var spazio := Control.new()
	spazio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	schede.add_child(spazio)
	for z in [["Riduci", 1.0 / 1.4], ["Ingrandisci", 1.4]]:
		var b: Button = Stile.bottone(z[0], "piatto", Vector2(72 if z[1] < 1.0 else 104, 40))
		var quanto: float = z[1]
		b.pressed.connect(func(): if is_instance_valid(_mappa_viva): _mappa_viva.ingrandisci(quanto))
		schede.add_child(b)
	if _modo_mappa == "luoghi":
		_luoghi_mappa(mappa)
		return
	if _modo_mappa == "stanze":
		_stanze_mappa(mappa)
		return
	if _modo_mappa == "porte":
		_porte_mappa(mappa)
		return
	var nebbia: Array = mappa.get("nebbia", [])
	_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Trascina sulla mappa per coprire una zona: resta scura (buio) o tagliata via (ritaglio) finché qualcuno non entra in uno dei suoi luoghi. Tocca una zona per modificarla.", 13, Stile.TENUE, 300)))
	var vista: EditorMappa = _vista_mappa()
	vista.immagine = pacchetto.immagine(str(mappa.get("file", "")))
	vista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vista.custom_minimum_size = Vector2(300, 240)
	vista.nebbia = nebbia
	vista.scelta = _zona
	for id_luogo in avventura.get("luoghi", {}):
		var dove: Dictionary = avventura["luoghi"][id_luogo].get("mappa", {})
		if dove.has(_scelto):
			vista.luoghi.append({"id": id_luogo, "nome": avventura["luoghi"][id_luogo].get("nome", id_luogo), "pos": Vector2(dove[_scelto][0], dove[_scelto][1])})
	vista.zona_scelta.connect(func(id): _zona = id; _disegna())
	vista.zona_disegnata.connect(func(area: Array):
		# I luoghi che cadono nella zona la scoprono quando ci si entra.
		var dentro: Array = []
		for l in vista.luoghi:
			if l["pos"].x >= area[0] and l["pos"].x <= area[2] and l["pos"].y >= area[1] and l["pos"].y <= area[3]:
				dentro.append(l["id"])
		var nuovo_id: String = "zona_%d" % (nebbia.size() + 1)
		while nebbia.any(func(n): return n.get("id", "") == nuovo_id):
			nuovo_id += "b"
		nebbia.append({"id": nuovo_id, "area": area, "modo": "buio", "luoghi": dentro})
		mappa["nebbia"] = nebbia
		_zona = nuovo_id
		_segna_modificato()
		_disegna())
	_dettaglio.add_child(vista)
	var zona: Dictionary = {}
	for n in nebbia:
		if n.get("id", "") == _zona:
			zona = n
	if zona.is_empty():
		return
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(riga)
	var nome := LineEdit.new()
	nome.text = str(zona.get("id", ""))
	nome.custom_minimum_size = Vector2(90, 40)
	nome.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(nome)
	var modo: Button = Stile.bottone("Ritaglio" if zona.get("modo", "buio") == "ritaglio" else "Buio", "normale", Vector2(84, 40))
	modo.pressed.connect(func(): modo.text = "Buio" if modo.text == "Ritaglio" else "Ritaglio")
	riga.add_child(modo)
	_chi_scopre(riga, zona)
	var applica: Button = Stile.bottone("Applica", "primario", Vector2(78, 40))
	applica.pressed.connect(func():
		zona["id"] = nome.text.strip_edges().replace(" ", "_")
		zona["modo"] = "ritaglio" if modo.text == "Ritaglio" else "buio"
		_zona = zona["id"]
		_segna_modificato()
		_disegna())
	applica.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(applica)
	var via: Button = Stile.bottone("Elimina", "piatto", Vector2(76, 40))
	via.pressed.connect(func():
		nebbia.erase(zona)
		_zona = ""
		_segna_modificato()
		_disegna())
	via.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(via)


## I luoghi che scoprono una zona o una stanza: si toccano per toglierli.
func _chi_scopre(riga: HBoxContainer, zona: Dictionary, stanza_vera: bool = false) -> void:
	var flusso := HFlowContainer.new()
	flusso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flusso.add_theme_constant_override("h_separation", 6)
	riga.add_child(flusso)
	var suoi: Array = zona.get("luoghi", [])
	zona["luoghi"] = suoi
	for l in suoi:
		var b: Button = Stile.bottone(str(avventura.get("luoghi", {}).get(l, {}).get("nome", l)), "normale", Vector2(0, 40))
		b.clip_text = false
		b.tooltip_text = "Tocca per toglierlo"
		var quale: Variant = l
		b.pressed.connect(func(): suoi.erase(quale); _segna_modificato(); _disegna())
		flusso.add_child(b)
	if stanza_vera and suoi.is_empty():
		# Una stanza disegnata da zero: qui diventa un luogo dell'avventura.
		var che: Button = Stile.bottone("Che luogo è?", "primario", Vector2(140, 40))
		che.pressed.connect(func(): SceltaVoce.apri(self, "Che luogo è questa stanza?", EditorRegole.voci_di(_ver(), "luogo"), func(x): _stanza_luogo(zona, str(x)), "Crea nuovo"))
		flusso.add_child(che)
		return
	var piu: Button = Stile.bottone("La scopre anche..." if not suoi.is_empty() else "Chi la scopre?", "piatto" if not suoi.is_empty() else "primario", Vector2(140, 40))
	piu.pressed.connect(func(): SceltaVoce.apri(self, "Entrando in quale luogo si scopre?", EditorRegole.voci_di(_ver(), "luogo"), func(x): suoi.append(x); _segna_modificato(); _disegna()))
	flusso.add_child(piu)


## Le stanze: ogni stanza resta al buio finche' qualcuno non entra in uno
## dei suoi luoghi. La prima versione la ricava lo strumento stanze.py dalla
## mappa; qui si correggono i muri.
func _stanze_mappa(mappa: Dictionary) -> void:
	var stanze: Array = mappa.get("stanze", [])
	mappa["stanze"] = stanze
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(testa)
	var spiega: Label = Stile.a_capo(Stile.etichetta("Tocca dentro una stanza: i muri li trovo io. Se la stanza c'è già, la scelgo." if _bacchetta else "Tocca una stanza per sceglierla, trascina i punti per spostare i muri, tocca un + per aggiungerne. Trascina sul vuoto per una stanza nuova.", 13, Stile.ACCENTO if _bacchetta else Stile.TENUE, 300))
	_dettaglio.add_child(spiega)
	_dettaglio.move_child(spiega, testa.get_index())
	var tutte: Button = Stile.bottone("Trova tutte le stanze", "normale", Vector2(164, 40))
	tutte.tooltip_text = "Cerca i muri attorno a ogni luogo posato sulla mappa"
	tutte.pressed.connect(func(): _trova_tutte(mappa, tutte))
	testa.add_child(tutte)
	var magia: Button = Stile.bottone("Trova i muri", "primario" if _bacchetta else "normale", Vector2(110, 40))
	magia.pressed.connect(func(): _bacchetta = not _bacchetta; _disegna())
	testa.add_child(magia)
	# I muri si disegnano su una copia: la mappa pulita resta, e si puo' tornare indietro.
	var pulita: String = mappa_pulita(mappa)
	var incidi: Button = Stile.bottone("Disegna i muri" if pulita.is_empty() else "Togli i muri", "piatto", Vector2(118, 40))
	incidi.tooltip_text = "Disegna le stanze dentro l'immagine della mappa" if pulita.is_empty() else "Torna alla mappa senza i muri disegnati; le stanze restano"
	incidi.disabled = stanze.is_empty() and pulita.is_empty()
	incidi.pressed.connect(func():
		if pulita.is_empty():
			_incidi_muri(mappa, str(mappa.get("file", "")))
		else:
			_togli_muri(mappa, pulita)
		_segna_modificato()
		_disegna())
	testa.add_child(incidi)
	var vista: EditorMappa = _vista_mappa()
	vista.modo = "stanze"
	vista.immagine = pacchetto.immagine(str(mappa.get("file", "")))
	vista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vista.custom_minimum_size = Vector2(300, 240)
	vista.stanze = stanze
	vista.stanza = _stanza
	vista.vertice = _vertice
	for id_luogo in avventura.get("luoghi", {}):
		var dove: Dictionary = avventura["luoghi"][id_luogo].get("mappa", {})
		if dove.has(_scelto):
			vista.luoghi.append({"id": id_luogo, "nome": avventura["luoghi"][id_luogo].get("nome", id_luogo), "pos": Vector2(dove[_scelto][0], dove[_scelto][1])})
	vista.bacchetta = _bacchetta
	vista.bacchetta_toccata.connect(func(dove: Vector2):
		if vista.immagine == null:
			return
		var punti: Array = EditorMappa.contorno(vista.immagine.get_image(), dove)
		if punti.is_empty():
			_stato.text = "Qui non trovo una stanza chiusa: disegnala trascinando sul vuoto."
			return
		var giro := PackedVector2Array(punti.map(func(p): return Vector2(p[0], p[1])))
		var dentro_qui: Array = vista.luoghi.filter(func(l): return Geometry2D.is_point_in_polygon(l["pos"], giro)).map(func(l): return l["id"])
		var id_nuovo: String = "stanza_" + (str(dentro_qui[0]) if not dentro_qui.is_empty() else str(stanze.size() + 1))
		while stanze.any(func(n): return n.get("id", "") == id_nuovo):
			id_nuovo += "b"
		stanze.append({"id": id_nuovo, "punti": punti, "luoghi": dentro_qui})
		_stanza = id_nuovo
		_ridisegna_muri(mappa)
		_segna_modificato()
		_disegna())
	vista.stanza_scelta.connect(func(id): _stanza = id; _vertice = -1; _disegna())
	vista.stanze_cambiate.connect(func():
		_vertice = vista.vertice
		if _ridisegna_muri(mappa):
			vista.immagine = pacchetto.immagine(str(mappa["file"]))
			vista.queue_redraw()
		_segna_modificato())
	vista.stanza_disegnata.connect(func(area: Array):
		var dentro: Array = []
		for l in vista.luoghi:
			if l["pos"].x >= area[0] and l["pos"].x <= area[2] and l["pos"].y >= area[1] and l["pos"].y <= area[3]:
				dentro.append(l["id"])
		var nuovo_id: String = "stanza_" + (dentro[0] if not dentro.is_empty() else str(stanze.size() + 1))
		while stanze.any(func(n): return n.get("id", "") == nuovo_id):
			nuovo_id += "b"
		stanze.append({"id": nuovo_id, "punti": [[area[0], area[1]], [area[2], area[1]], [area[2], area[3]], [area[0], area[3]]], "luoghi": dentro})
		_stanza = nuovo_id
		_ridisegna_muri(mappa)
		_segna_modificato()
		_disegna())
	_dettaglio.add_child(vista)
	if not _stanza.is_empty():
		vista.grab_focus.call_deferred()      # per il tasto Canc
	var st: Dictionary = {}
	for n in stanze:
		if n.get("id", "") == _stanza:
			st = n
	if st.is_empty():
		return
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(riga)
	_chi_scopre(riga, st, true)
	var squadra: Button = Stile.bottone("Squadra", "normale", Vector2(80, 40))
	squadra.tooltip_text = "Diventa un rettangolo dritto, da sistemare coi quattro angoli"
	squadra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	squadra.pressed.connect(func():
		st["punti"] = EditorMappa.squadrata(st["punti"])
		_vertice = -1
		_ridisegna_muri(mappa)
		_segna_modificato()
		_disegna())
	riga.add_child(squadra)
	var togli: Button = Stile.bottone("Togli punto", "normale", Vector2(98, 40))
	togli.disabled = vista.vertice < 0 or st.get("punti", []).size() <= 3
	togli.pressed.connect(func():
		if vista.vertice >= 0 and st["punti"].size() > 3:
			st["punti"].remove_at(vista.vertice)
			_vertice = -1
			_ridisegna_muri(mappa)
			_segna_modificato()
			_disegna())
	vista.stanze_cambiate.connect(func(): togli.disabled = vista.vertice < 0 or st.get("punti", []).size() <= 3)
	togli.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(togli)
	var via: Button = Stile.bottone("Elimina stanza", "normale", Vector2(120, 40))
	var butta := func():
		var tolte: int = EditorMappa.elimina_stanza(stanze, st)
		# Le sue porte spariscono dalla mappa; i collegamenti fra i luoghi restano.
		if mappa.has("porte"):
			mappa["porte"] = mappa["porte"].filter(func(p): return p.get("stanze", []).all(func(x): return stanze.any(func(n): return n.get("id", "") == x)))
		_stanza = ""
		_vertice = -1
		_ridisegna_muri(mappa)
		_segna_modificato()
		_disegna()
		_stato.text = "Stanza eliminata." if tolte < 2 else "Stanza eliminata, con %d copie che le stavano sotto." % (tolte - 1)
	via.pressed.connect(butta)
	vista.elimina_premuto.connect(butta)
	via.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(via)


## La stanza diventa un luogo: uno che c'e' gia' o uno nuovo con quel nome.
func _stanza_luogo(st: Dictionary, quale: String) -> void:
	var luoghi: Dictionary = avventura.get("luoghi", {})
	avventura["luoghi"] = luoghi
	var mappa: Dictionary = avventura["mappe"][_scelto]
	var centro := Vector2.ZERO
	for p in st["punti"]:
		centro += Vector2(p[0], p[1]) / st["punti"].size()
	var giro := PackedVector2Array(st["punti"].map(func(p): return Vector2(p[0], p[1])))
	if not Geometry2D.is_point_in_polygon(centro, giro):
		var pezzi: PackedInt32Array = Geometry2D.triangulate_polygon(giro)
		if pezzi.size() >= 3:
			centro = (giro[pezzi[0]] + giro[pezzi[1]] + giro[pezzi[2]]) / 3.0
	var id: String = quale
	if not luoghi.has(id):
		id = _ver()._libero("luoghi", quale.strip_edges().to_lower().replace(" ", "_").replace("'", "_").validate_node_name())
		var zone: Array = mappa.get("zone", [])
		if zone.is_empty():
			zone.append(_scelto)
			mappa["zone"] = zone
		luoghi[id] = {"nome": quale.strip_edges(), "zona": zone[0], "descrizione": "", "breve": "", "uscite": []}
	var posti: Dictionary = luoghi[id].get("mappa", {})
	if not posti.has(_scelto):
		posti[_scelto] = [snappedf(centro.x, 0.001), snappedf(centro.y, 0.001)]
	luoghi[id]["mappa"] = posti
	st["luoghi"] = [id]
	_segna_modificato()
	_disegna()


## La bacchetta su tutti i luoghi posati che non hanno ancora una stanza.
func _trova_tutte(mappa: Dictionary, pulsante: Button) -> void:
	var pulita: String = mappa_pulita(mappa)
	var t: Texture2D = pacchetto.immagine(pulita if not pulita.is_empty() else str(mappa.get("file", "")))
	if t == null:
		return
	pulsante.disabled = true
	var im: Image = t.get_image()
	var id_mappa: String = _scelto
	var stanze: Array = mappa["stanze"]
	var posti: Dictionary = {}
	for l in avventura.get("luoghi", {}):
		var dove: Dictionary = avventura["luoghi"][l].get("mappa", {})
		if dove.has(id_mappa):
			posti[l] = Vector2(dove[id_mappa][0], dove[id_mappa][1])
	var nuove: Array = []
	var mancate: Array = []
	var fatte: int = 0
	for l in posti:
		fatte += 1
		if (stanze + nuove).any(func(st): return st.get("luoghi", []).has(l)):
			continue
		_stato.text = "Cerco i muri: luogo %d di %d." % [fatte, posti.size()]
		await get_tree().process_frame
		await get_tree().process_frame
		# Intanto si puo' aver cambiato mappa o annullato: allora si lascia perdere.
		if not is_instance_valid(pulsante) or not pulsante.is_inside_tree():
			_stato.text = "Ricerca delle stanze interrotta."
			return
		var punti: Array = EditorMappa.stanza_da_sola(im, posti[l], stanze + nuove)
		if punti.is_empty():
			mancate.append(str(avventura["luoghi"][l].get("nome", l)))
			continue
		var giro := PackedVector2Array(punti.map(func(p): return Vector2(p[0], p[1])))
		var dentro: Array = posti.keys().filter(func(x): return x == l or (Geometry2D.is_point_in_polygon(posti[x], giro) and not (stanze + nuove).any(func(st): return st.get("luoghi", []).has(x))))
		var id: String = "stanza_" + str(l)
		while (stanze + nuove).any(func(n): return n.get("id", "") == id):
			id += "b"
		nuove.append({"id": id, "punti": punti, "luoghi": dentro})
	stanze.append_array(nuove)
	_stanza = ""
	_vertice = -1
	if not nuove.is_empty():
		_ridisegna_muri(mappa)
		_segna_modificato()
	_disegna()
	var detto: String = "Sulla mappa non ci sono luoghi: posali prima nella scheda Luoghi." if posti.is_empty() else ("Trovate %d stanze." % nuove.size() if nuove.size() != 1 else "Trovata una stanza.")
	if not mancate.is_empty():
		detto += " Da disegnare a mano: %s%s." % [", ".join(mancate.slice(0, 4)), "" if mancate.size() <= 4 else " e altre %d" % (mancate.size() - 4)]
	_stato.text = detto


var _porta: String = ""

## Le porte: toccando il muro fra due stanze si collegano i loro luoghi.
func _porte_mappa(mappa: Dictionary) -> void:
	var stanze: Array = mappa.get("stanze", [])
	Porte.pulisci(avventura, _scelto)
	var porte: Array = mappa.get("porte", [])
	var id_mappa: String = _scelto
	_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Prima servono le stanze: falle nella scheda Stanze." if stanze.size() < 2 else "Tocca il muro fra due stanze per mettere una porta: i due luoghi si collegano da soli. Tocca una porta per cambiarla, trascinala per spostarla.", 13, Stile.TENUE, 300)))
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(testa)
	var vista: EditorMappa = _vista_mappa()
	vista.modo = "porte"
	vista.immagine = pacchetto.immagine(str(mappa.get("file", "")))
	var dim: Vector2 = vista.immagine.get_size() if vista.immagine != null else Vector2(1, 1)
	var da_sole: Button = Stile.bottone("Porte dai collegamenti", "normale", Vector2(176, 40))
	da_sole.tooltip_text = "Mette una porta fra le stanze vicine già collegate"
	da_sole.disabled = stanze.size() < 2
	da_sole.pressed.connect(func():
		var messe: int = Porte.dai_collegamenti(avventura, id_mappa, dim)
		if messe > 0:
			_ridisegna_muri(mappa)
			_segna_modificato()
		_disegna()
		_stato.text = "Messe %d porte. Trascina quelle fuori posto." % messe if messe > 1 else ("Messa una porta." if messe == 1 else "Nessuna porta da aggiungere fra stanze vicine."))
	testa.add_child(da_sole)
	vista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vista.custom_minimum_size = Vector2(300, 240)
	vista.stanze = stanze
	vista.porte = porte
	vista.porta = _porta
	for l in avventura.get("luoghi", {}):
		var dove: Dictionary = avventura["luoghi"][l].get("mappa", {})
		if dove.has(id_mappa):
			vista.luoghi.append({"id": l, "nome": avventura["luoghi"][l].get("nome", l), "pos": Vector2(dove[id_mappa][0], dove[id_mappa][1])})
	vista.porta_scelta.connect(func(id): _porta = id; _disegna())
	vista.porta_spostata.connect(func(id, dove: Vector2):
		for p in porte:
			if p["id"] == id:
				var due: Array = stanze.filter(func(st): return p.get("stanze", []).has(st.get("id", "")))
				p["punto"] = Porte.sul_muro(due[0], due[1], dove, dim) if due.size() == 2 else [dove.x, dove.y]
		_porta = id
		_ridisegna_muri(mappa)
		_segna_modificato()
		_disegna())
	vista.porta_posata.connect(func(dove: Vector2):
		var due: Array = Porte.stanze_a(stanze, dove, dim)
		if due.is_empty():
			_porta = ""
			_disegna()
			_stato.text = "Qui non ci sono due stanze vicine: tocca il muro che le divide."
			return
		var nuova: Dictionary = Porte.crea(avventura, id_mappa, due[0], due[1], Porte.sul_muro(due[0], due[1], dove, dim))
		if nuova.is_empty():
			var senza: Array = due.filter(func(st): return Porte.luogo_di(avventura, id_mappa, st, dove).is_empty())
			_stato.text = "Le due stanze sono lo stesso luogo: non c'è niente da collegare." if senza.is_empty() else "Una delle due stanze non ha ancora un luogo: nella scheda Stanze toccala e premi «Che luogo è?»."
			return
		_porta = nuova["id"]
		_ridisegna_muri(mappa)
		_segna_modificato()
		_disegna()
		_stato.text = "Collegati: %s e %s." % [_nome_luogo(nuova["lati"][0]), _nome_luogo(nuova["lati"][1])] if not nuova["nuove"].is_empty() else "Porta messa: i due luoghi erano già collegati.")
	_dettaglio.add_child(vista)
	var scelte: Array = porte.filter(func(p): return p["id"] == _porta)
	if scelte.is_empty():
		return
	vista.grab_focus.call_deferred()
	var porta: Dictionary = scelte[0]
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 6)
	_dettaglio.add_child(riga)
	for m in [["aperta", "Aperta", 74], ["chiave", "A chiave", 80], ["segreta", "Segreta", 78]]:
		var b: Button = Stile.bottone(m[1], "primario" if porta["modo"] == m[0] else "normale", Vector2(m[2], 40))
		var quale: String = m[0]
		b.pressed.connect(func():
			Porte.imposta(avventura, porta, quale)
			_ridisegna_muri(mappa)
			_segna_modificato()
			_disegna())
		riga.add_child(b)
	if porta["modo"] in ["chiave", "segreta"]:
		var azione: Button = Stile.bottone("Come si apre" if porta["modo"] == "chiave" else "Come si trova", "piatto", Vector2(114, 40))
		azione.pressed.connect(func(): _apri("azioni", Porte.id_azione(porta)))
		riga.add_child(azione)
		var lato: Button = Stile.bottone("Da: %s" % _nome_luogo(porta["lati"][0]), "piatto", Vector2(90, 40))
		lato.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lato.tooltip_text = "Il lato da cui si apre: tocca per passare all'altro"
		lato.pressed.connect(func(): Porte.gira(avventura, porta); _segna_modificato(); _disegna())
		riga.add_child(lato)
	else:
		var condizione: Button = Stile.bottone("Condizione" if porta["modo"] == "aperta" else "Con condizione", "primario" if porta["modo"] == "condizione" else "piatto", Vector2(138, 40))
		condizione.pressed.connect(func():
			for verso in [[0, 1], [1, 0]]:
				var uscite: Array = avventura["luoghi"][porta["lati"][verso[0]]].get("uscite", [])
				for i in range(uscite.size()):
					if str(uscite[i].get("verso", "")) == porta["lati"][verso[1]] and (porta["modo"] == "aperta" or uscite[i].has("condizione")):
						_apri("luoghi", porta["lati"][verso[0]], "uscite")
						_uscita_aperta = i
						_disegna()
						return)
		riga.add_child(condizione)
		var fra_chi: Label = Stile.etichetta("%s, %s" % [_nome_luogo(porta["lati"][0]), _nome_luogo(porta["lati"][1])], 13, Stile.TENUE, 90)
		fra_chi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fra_chi.clip_text = true
		riga.add_child(fra_chi)
	var via: Button = Stile.bottone("Elimina porta", "normale", Vector2(112, 40))
	var butta := func():
		var sue: bool = not porta.get("nuove", []).is_empty()
		Porte.elimina(avventura, id_mappa, porta)
		_porta = ""
		_ridisegna_muri(mappa)
		_segna_modificato()
		_disegna()
		_stato.text = "Porta eliminata, col collegamento che aveva creato." if sue else "Porta eliminata. I due luoghi restano collegati."
	via.pressed.connect(butta)
	vista.elimina_premuto.connect(butta)
	riga.add_child(via)


func _nome_luogo(id: String) -> String:
	return str(avventura.get("luoghi", {}).get(id, {}).get("nome", id))


## L'immagine com'era prima di disegnarci i muri, "" se non ce ne sono.
func mappa_pulita(mappa: Dictionary) -> String:
	var ora: String = str(mappa.get("file", ""))
	if pacchetto.file.has(str(mappa.get("file_pulito", ""))):
		return str(mappa["file_pulito"])
	# Muri disegnati quando l'editor non teneva il conto: l'originale e' ancora nello zip.
	if ora.get_basename().ends_with("_muri"):
		for fine in [".png", ".jpg", ".jpeg", ".webp"]:
			var prima: String = ora.get_basename().trim_suffix("_muri") + fine
			if pacchetto.file.has(prima):
				return prima
	return ""


func _incidi_muri(mappa: Dictionary, pulita: String) -> void:
	var t: Texture2D = pacchetto.immagine(pulita)
	if t == null:
		return
	var nuovo: String = pulita.get_basename().trim_suffix("_muri") + "_muri.png"
	if nuovo == pulita:
		nuovo = pulita.get_basename() + "_2.png"
	pacchetto.file[nuovo] = EditorMappa.disegna_muri(t.get_image(), mappa.get("stanze", []), mappa.get("porte", [])).save_png_to_buffer()
	mappa["file"] = nuovo
	mappa["file_pulito"] = pulita


func _togli_muri(mappa: Dictionary, pulita: String) -> void:
	mappa["file"] = pulita
	mappa.erase("file_pulito")


## Se i muri sono disegnati nell'immagine, seguono le stanze che cambiano.
func _ridisegna_muri(mappa: Dictionary) -> bool:
	var pulita: String = mappa_pulita(mappa)
	if pulita.is_empty():
		return false
	if mappa.get("stanze", []).is_empty():
		_togli_muri(mappa, pulita)
	else:
		_incidi_muri(mappa, pulita)
	return true


func _immagini() -> void:
	_lista.visible = true
	var nomi: Array = pacchetto.file.keys()
	nomi.sort()
	_lista.add_child(Stile.etichetta("%d file nello zip" % nomi.size(), 13, Stile.TENUE, 200))
	const QUANTE := 12
	var pagine: int = maxi(1, ceili(float(nomi.size()) / QUANTE))
	_pagina = clampi(_pagina, 0, pagine - 1)
	for nome in nomi.slice(_pagina * QUANTE, (_pagina + 1) * QUANTE):
		var b: Button = Stile.bottone(str(nome).get_file(), "primario" if nome == _scelto else "normale", Vector2(240, 38))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var scelto: String = nome
		b.pressed.connect(func(): _scelto = scelto; _disegna())
		_lista.add_child(b)
	if pagine > 1:
		var altre: Button = Stile.bottone("Altre immagini (%d di %d)" % [_pagina + 1, pagine], "piatto", Vector2(240, 38))
		altre.pressed.connect(func(): _pagina = (_pagina + 1) % pagine; _disegna())
		_lista.add_child(altre)
	var aggiungi: Button = Stile.bottone("Aggiungi immagini", "normale", Vector2(240, 44))
	_lista.add_child(aggiungi)
	_ascolta_immagini(aggiungi, "")
	if _scelto.is_empty() or not pacchetto.file.has(_scelto):
		_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Scegli un file per vederlo. Le mappe sono indicate nella sezione mappe dell'avventura, i documenti in quella dei documenti.", 15, Stile.TENUE, 300)))
		return
	_dettaglio.add_child(Stile.etichetta("%s, %d KB" % [_scelto, pacchetto.file[_scelto].size() / 1024], 14, Stile.TESTO, 300))
	var anteprima := TextureRect.new()
	anteprima.texture = pacchetto.immagine(_scelto)
	anteprima.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	anteprima.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	anteprima.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dettaglio.add_child(anteprima)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(tasti)
	var sostituisci: Button = Stile.bottone("Sostituisci", "normale", Vector2(100, 44))
	tasti.add_child(sostituisci)
	_ascolta_immagini(sostituisci, _scelto)
	var elimina: Button = Stile.bottone("Elimina", "piatto", Vector2(80, 44))
	for uso in [["png", "Ritratto di"], ["documenti", "Documento"], ["mappe", "Mappa"]]:
		var b: Button = Stile.bottone(uso[1] if uso[0] != "mappe" else "Mappa", "piatto", Vector2(92, 44))
		var tabella: String = uso[0]
		b.pressed.connect(func(): _usa_immagine(tabella, _scelto))
		tasti.add_child(b)
	elimina.pressed.connect(func(): pacchetto.file.erase(_scelto); _scelto = ""; _segna_modificato(); _disegna())
	tasti.add_child(elimina)


## Un'immagine letta male dal PDF trova il suo posto: ritratto, documento, mappa.
func _usa_immagine(tabella: String, nome_file: String) -> void:
	if tabella == "mappe":
		_sezione = "mappe"
		_modo_mappa = "luoghi"
		_nuova_mappa(nome_file.get_file().get_basename(), nome_file)
		return
	if tabella == "documenti":
		var id: String = nome_file.get_file().get_basename().validate_node_name()
		var documenti: Dictionary = avventura.get("documenti", {})
		if not documenti.has(id):
			documenti[id] = {"titolo": id.replace("_", " ").capitalize(), "file": nome_file}
		avventura["documenti"] = documenti
		_segna_modificato()
		_apri("documenti", id)
		return
	var voci: Array = []
	for gruppo in [["png", ""], ["creature", "avversario"]]:
		for x in avventura.get(gruppo[0], {}):
			voci.append({"id": [gruppo[0], x], "nome": avventura[gruppo[0]][x].get("nome", x), "sotto": gruppo[1]})
	for i in avventura.get("investigatori", []):
		voci.append({"id": ["investigatori", i.get("nome", "")], "nome": i.get("nome", ""), "sotto": "da giocare"})
	SceltaVoce.apri(self, "Di chi è questo ritratto?", voci, func(x):
		if x[0] == "investigatori":
			for i in avventura["investigatori"]:
				if i.get("nome", "") == x[1]:
					i["ritratto"] = nome_file
		else:
			avventura[x[0]][x[1]]["ritratto"] = nome_file
		_segna_modificato()
		_apri(x[0], x[1]))


func _apri(sezione: String, id: String, scheda: String = "") -> void:
	_sezione = sezione
	_scelto = id
	_scheda = scheda
	_filtro_luogo = ""
	_pagina = 0
	# L'elenco si apre alla pagina giusta.
	if _sezione_dati().has("chiave"):
		var elementi: Array = _elementi()
		for i in range(elementi.size()):
			if elementi[i]["id"] == id:
				_pagina = i / PER_PAGINA
	_disegna()


func _ascolta_immagini(pulsante: Button, da_sostituire: String) -> void:
	var scelti: Array = await SceltaFile.attendi(pulsante, ".png,.jpg,.jpeg,.webp", func(): return is_instance_valid(pulsante) and pulsante.is_inside_tree())
	if scelti.is_empty() or not is_inside_tree():
		return
	for f in scelti:
		var nome: String = da_sostituire if not da_sostituire.is_empty() else "immagini/" + str(f["nome"])
		pacchetto.file[nome] = f["dati"]
		_scelto = nome
	_segna_modificato()
	_disegna()


# --- Controllo ---------------------------------------------------------------

const PROBLEMI_PER_PAGINA := 6

func _controllo() -> void:
	var v: Verificatore = _controllato()
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 6)
	_dettaglio.add_child(testa)
	for f in [["tutti", "Tutto (%d)" % v.problemi.size()], ["0", "Errori (%d)" % v.quanti(0)], ["1", "Avvisi (%d)" % v.quanti(1)], ["2", "Note (%d)" % v.quanti(2)], ["prove", "Prove"], ["correttore", "Correttore%s" % (" (%d)" % _correzioni.size() if not _correzioni.is_empty() else "")]] + ([["rilettura", ("Novità" if not _novita().is_empty() else "Rilettura") + ("" if _proposte.is_empty() else " (%d)" % _proposte.size())]] if nella_pagina else []):
		var b: Button = Stile.bottone(f[1], "primario" if _vista_controllo == f[0] else "piatto", Vector2(70, 42))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var quale: String = f[0]
		b.pressed.connect(func(): _vista_controllo = quale; _pagina_controllo = 0; _disegna())
		testa.add_child(b)
	if _vista_controllo == "correttore":
		_vista_correttore()
		return
	if _vista_controllo == "prove":
		_partite_di_prova()
		return
	if _vista_controllo == "rilettura":
		_vista_rilettura()
		return
	var visti: Array = v.problemi.filter(func(p): return _vista_controllo == "tutti" or str(p["livello"]) == _vista_controllo)
	if visti.is_empty():
		_dettaglio.add_child(Stile.titolo("Tutto collegato", 22, Stile.RIUSCITO, 200))
		_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Ogni luogo si raggiunge, ogni indizio si trova, almeno un finale è possibile e nessuna strada resta chiusa." if v.problemi.is_empty() else "Niente da segnalare in questo gruppo.", 15, Stile.TENUE, 300)))
		return
	var pagine: int = ceili(float(visti.size()) / PROBLEMI_PER_PAGINA)
	_pagina_controllo = clampi(_pagina_controllo, 0, pagine - 1)
	for p in visti.slice(_pagina_controllo * PROBLEMI_PER_PAGINA, (_pagina_controllo + 1) * PROBLEMI_PER_PAGINA):
		_riga_problema(v, p)
	var riempi := Control.new()
	riempi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dettaglio.add_child(riempi)
	var piede := HBoxContainer.new()
	piede.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(piede)
	var copia: Button = Stile.bottone("Copia l'elenco", "piatto", Vector2(140, 40))
	copia.pressed.connect(func():
		DisplayServer.clipboard_set("\n".join(v.problemi.map(func(p): return "%s [%s] %s %s" % [["ERRORE", "DA GUARDARE", "NOTA"][p["livello"]], p["categoria"], p["testo"], p["perche"]])))
		_stato.text = "Elenco copiato: puoi incollarlo nella chat con Claude.")
	piede.add_child(copia)
	if pagine > 1:
		var riga_vuota := Control.new()
		riga_vuota.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piede.add_child(riga_vuota)
		for d in [[-1, "Indietro"], [1, "Avanti"]]:
			var b: Button = Stile.bottone(d[1], "normale", Vector2(100, 40))
			var passo: int = d[0]
			b.disabled = _pagina_controllo + passo < 0 or _pagina_controllo + passo >= pagine
			b.pressed.connect(func(): _pagina_controllo += passo; _disegna())
			piede.add_child(b)
		piede.add_child(Stile.etichetta("%d di %d" % [_pagina_controllo + 1, pagine], 13, Stile.TENUE, 60))


# --- Rilettura con l'IA --------------------------------------------------------

const PROPOSTE_PER_PAGINA := 3

func _vista_rilettura() -> void:
	if not _rilettura.is_empty():
		_dettaglio.add_child(Stile.titolo("L'IA rilegge il PDF", 22, Stile.ACCENTO, 300))
		_dettaglio.add_child(Stile.a_capo(Stile.etichetta(_rilettura + ". Intanto puoi continuare a correggere: le proposte compaiono qui.", 15, Stile.TENUE, 300)))
		return
	if _proposte.is_empty():
		_dettaglio.add_child(Stile.titolo("Seconda lettura", 22, Stile.ACCENTO, 300))
		_dettaglio.add_child(Stile.a_capo(Stile.etichetta(_dopo_rilettura if not _dopo_rilettura.is_empty() else "L'IA rilegge il PDF e lo confronta col modulo com'è adesso: indizi legati alla persona sbagliata, pezzi saltati, date e nomi che non tornano, segreti finiti nei testi dei giocatori. «Rivedi i testi» invece non guarda il PDF: cerca frasi che suonano tradotte, «tu» e «voi» mescolati, inglese rimasto, regole finite nei testi. Tutto diventa proposte che accetti o rifiuti: da sola l'IA non cambia niente.", 15, Stile.TENUE, 300)))
	else:
		if not _novita().is_empty():
			_barra_novita()
		var pagine: int = ceili(float(_in_vista().size()) / PROPOSTE_PER_PAGINA)
		_pagina_controllo = clampi(_pagina_controllo, 0, pagine - 1)
		if not _dopo_rilettura.is_empty():
			_dettaglio.add_child(Stile.a_capo(Stile.etichetta(_dopo_rilettura, 13, Stile.TENUE, 300)))
		for p in _in_vista().slice(_pagina_controllo * PROPOSTE_PER_PAGINA, (_pagina_controllo + 1) * PROPOSTE_PER_PAGINA):
			_riga_proposta(p)
		var riempi := Control.new()
		riempi.size_flags_vertical = Control.SIZE_EXPAND_FILL
		riempi.size_flags_stretch_ratio = 0.001
		_dettaglio.add_child(riempi)
	var piede := HBoxContainer.new()
	piede.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(piede)
	var via: Button = Stile.bottone("Rileggi col PDF", "primario" if _proposte.is_empty() else "piatto", Vector2(160, 42))
	via.pressed.connect(func(): rileggi.emit(JSON.stringify(avventura, "", false)))
	piede.add_child(via)
	var testi: Button = Stile.bottone("Rivedi i testi", "normale" if _proposte.is_empty() else "piatto", Vector2(140, 42))
	testi.tooltip_text = "L'IA cerca frasi che suonano tradotte, tu e voi mescolati, parole inglesi, regole finite nei testi"
	testi.pressed.connect(func(): rivedi.emit(JSON.stringify(avventura, "", false)))
	piede.add_child(testi)
	if not _novita().is_empty():
		for t in [[true, "Prendi tutte"], [false, "Lascia tutte"]]:
			var sicuro: bool = _sicuro == "%s %s" % [t[0], _gruppo_novita]
			var b: Button = Stile.bottone("Sicuro?" if sicuro else t[1], "primario" if sicuro else "normale", Vector2(112, 42))
			var si: bool = t[0]
			b.pressed.connect(func(): _tutte_insieme(si))
			piede.add_child(b)
	if _in_vista().size() > PROPOSTE_PER_PAGINA:
		var vuoto := Control.new()
		vuoto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piede.add_child(vuoto)
		var quante: int = ceili(float(_in_vista().size()) / PROPOSTE_PER_PAGINA)
		for d in [[-1, "Indietro"], [1, "Avanti"]]:
			var b: Button = Stile.bottone(d[1], "normale", Vector2(100, 42))
			var passo: int = d[0]
			b.disabled = _pagina_controllo + passo < 0 or _pagina_controllo + passo >= quante
			b.pressed.connect(func(): _pagina_controllo += passo; _disegna())
			piede.add_child(b)
		piede.add_child(Stile.etichetta("%d di %d" % [_pagina_controllo + 1, quante], 13, Stile.TENUE, 60))


const GRUPPI_NOVITA := [["voci", "Cose nuove"], ["strade", "Passaggi"], ["testi", "Testi"], ["numeri", "Numeri"]]

func _novita() -> Array:
	return _proposte.filter(func(p): return p.has("n"))


static func _gruppo(p: Dictionary) -> String:
	return {"innesta": "voci", "aggiungi": "voci", "togli": "voci", "collega": "strade"}.get(p["tipo"], "numeri" if p.get("cosa", "") == "creatura" else "testi")


## Le proposte che si stanno guardando.
func _in_vista() -> Array:
	return _proposte if _gruppo_novita.is_empty() else _proposte.filter(func(p): return _gruppo(p) == _gruppo_novita)


## Le novita' si guardano a gruppi, e un gruppo si prende o si lascia intero.
func _barra_novita() -> void:
	if _in_vista().is_empty():
		_gruppo_novita = ""
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 6)
	_dettaglio.add_child(riga)
	for g in [["", "Tutte"]] + GRUPPI_NOVITA:
		var quante: int = _proposte.filter(func(p): return g[0].is_empty() or _gruppo(p) == g[0]).size()
		if quante == 0:
			continue
		var b: Button = Stile.bottone("%s (%d)" % [g[1], quante], "primario" if g[0] == _gruppo_novita else "piatto", Vector2(60, 38))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var quale: String = g[0]
		b.pressed.connect(func(): _gruppo_novita = quale; _pagina_controllo = 0; _sicuro = ""; _disegna())
		riga.add_child(b)


func _tutte_insieme(accetta: bool) -> void:
	var quale: String = "%s %s" % [accetta, _gruppo_novita]
	if _sicuro != quale:
		_sicuro = quale
		_disegna()
		return
	_sicuro = ""
	var lista: Array = _in_vista().duplicate()
	if not accetta:
		_rifiuta_queste(lista)
		return
	_registra()
	var prima: String = _adesso
	var no: int = 0
	# Prima i luoghi: le altre cose ci vanno dentro.
	lista.sort_custom(func(a, b): return int(a.get("cosa", "") != "luogo") * 1000 + int(a.get("n", 0)) < int(b.get("cosa", "") != "luogo") * 1000 + int(b.get("n", 0)))
	for p in lista:
		if applica_proposta(p).is_empty():
			_proposte.erase(p)
			_accettate.append({"proposta": p, "prima": prima})
		else:
			no += 1
	_dopo_rilettura = ""
	_segna_modificato()
	_disegna()
	_stato.text = "Prese %d proposte. Annulla le rimette in lista." % (lista.size() - no) + (" %d non si possono applicare." % no if no > 0 else "")


func _rifiuta_queste(lista: Array) -> void:
	for p in lista:
		if not p.has("n"):
			_rifiutate[_firma(p)] = true
		_proposte.erase(p)
	var numeri: Array = lista.filter(func(p): return p.has("n")).map(func(p): return p["n"])
	if not numeri.is_empty():
		decise.emit(JSON.stringify({"rifiutate": numeri}))
	_disegna()


func _titolo_proposta(p: Dictionary) -> String:
	var v: Verificatore = _controllato()
	match p["tipo"]:
		"innesta":
			var chi: String = {"luogo": "Manca il luogo", "indizio": "Manca l'indizio", "png": "Manca il personaggio", "creatura": "Manca l'avversario", "scontro": "Manca lo scontro con", "documento": "Manca il documento", "finale": "Manca il finale", "investigatore": "Manca il personaggio pronto"}.get(p["cosa"], "Manca")
			var li: String = str(p["dati"].get("luogo", ""))
			return "%s «%s»%s" % [chi, p["dati"]["nome"], " in %s" % v.nome("luogo", li) if avventura.get("luoghi", {}).has(li) else ""]
		"collega":
			return "Manca il passaggio da %s a %s" % [v.nome("luogo", p["da"]), v.nome("luogo", p["a"])]
		"aggiungi":
			return "Manca %s «%s»%s" % [{"indizio": "l'indizio", "luogo": "il luogo", "png": "il personaggio"}[p["cosa"]], p["dati"]["nome"], (" vicino a %s" if p["cosa"] == "luogo" else " in %s") % v.nome("luogo", p["dati"]["luogo"])]
		"togli":
			return "%s nel PDF non c'è" % Verificatore.maiuscola(v.nome(p["cosa"], p["id"]))
	if p["cosa"] == "modulo":
		return {"inizio.testo": "Il testo che apre la storia", "presentazione": "La presentazione del modulo"}.get(p["campo"], p["campo"])
	if str(p["campo"]).begins_with("esito."):
		return "%s: %s" % [Verificatore.maiuscola(v.nome("azione", p["id"])), {"successo": "se riesce", "fallimento": "se fallisce"}.get(str(p["campo"]).get_slice(".", 1), "che cosa succede")]
	if p["campo"] == "luogo":
		return "%s sta nel luogo sbagliato" % Verificatore.maiuscola(v.nome("azione", p["id"]))
	return "%s: %s" % [Verificatore.maiuscola(v.nome(p["cosa"], p["id"])), {"pf_max": "punti ferita", "rd": "protezione", "valori": "i numeri"}.get(p["campo"], str(p["campo"]).get_slice(".", 1) if str(p["campo"]).contains(".") else p["campo"])]


func _riga_proposta(p: Dictionary) -> void:
	var pannello := PanelContainer.new()
	var fondo: StyleBoxFlat = Stile.riquadro(Stile.PANNELLO, Stile.OTTONE, 4, 0)
	fondo.border_width_left = 5
	fondo.set_content_margin_all(10)
	fondo.content_margin_left = 14
	pannello.add_theme_stylebox_override("panel", fondo)
	pannello.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dettaglio.add_child(pannello)
	var colonna := VBoxContainer.new()
	colonna.add_theme_constant_override("separation", 5)
	pannello.add_child(colonna)
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 6)
	colonna.add_child(testa)
	var titolo: Label = Stile.a_capo(Stile.etichetta(_titolo_proposta(p), 15, Stile.TESTO, 200))
	titolo.max_lines_visible = 2
	titolo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	testa.add_child(titolo)
	for t in [["Accetta", "primario", 84, func(): _accetta(p)], ["Rifiuta", "normale", 76, func(): _rifiuta(p)], ["Pagina %d" % int(p["pagina"]), "piatto", 84, func(): pagina_pdf.emit(int(p["pagina"]))]]:
		var b: Button = Stile.bottone(t[0], t[1], Vector2(t[2], 38))
		b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(t[3])
		testa.add_child(b)
		b.visible = not (str(t[0]).begins_with("Pagina") and int(p["pagina"]) < 1)
	var perche: Label = Stile.a_capo(Stile.etichetta(p["perche"], 13, Stile.OTTONE, 200))
	perche.max_lines_visible = 2
	perche.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	perche.tooltip_text = p["perche"]
	perche.mouse_filter = Control.MOUSE_FILTER_PASS
	colonna.add_child(perche)
	if p["tipo"] in ["collega", "togli"]:
		return
	var testi := HBoxContainer.new()
	testi.add_theme_constant_override("separation", 14)
	testi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonna.add_child(testi)
	var luogo: Callable = func(x): return str(avventura.get("luoghi", {}).get(x, {}).get("nome", x)) if p.get("campo", "") == "luogo" else str(x)
	var coppie: Array = [["Adesso", luogo.call(p["ora"])], ["Diventa", luogo.call(p["proposta"])]] if p["tipo"] == "cambia" else [["Aggiunge", p["dati"]["testo"]]]
	for c in coppie:
		var meta := VBoxContainer.new()
		meta.add_theme_constant_override("separation", 2)
		meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		testi.add_child(meta)
		meta.add_child(Stile.etichetta(c[0], 12, Stile.TENUE, 60))
		var l: Label = Stile.a_capo(Stile.etichetta(c[1], 13, Stile.TENUE if c[0] == "Adesso" else Stile.TESTO, 150))
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		l.custom_minimum_size.y = 40
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text = c[1]
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		meta.add_child(l)


func _rifiuta(p: Dictionary) -> void:
	_rifiuta_queste([p])


static func _firma(p: Dictionary) -> String:
	return JSON.stringify([p["tipo"], p.get("cosa"), p.get("id"), p.get("campo"), p.get("da"), p.get("a"), p.get("proposta"), p.get("dati", {}).get("nome")])


## Applica una proposta al modulo. Restituisce "" o perche' non si puo' piu'.
static func _ovunque(nodo: Variant, vecchio: String, nuovo: String) -> void:
	if typeof(nodo) == TYPE_ARRAY:
		for x in nodo:
			_ovunque(x, vecchio, nuovo)
	elif typeof(nodo) == TYPE_DICTIONARY:
		for k in nodo:
			if k == "testo" and typeof(nodo[k]) == TYPE_STRING and nodo[k] == vecchio:
				nodo[k] = nuovo
			else:
				_ovunque(nodo[k], vecchio, nuovo)


func applica_proposta(p: Dictionary) -> String:
	var v := Verificatore.new(avventura, amb)
	var luoghi: Dictionary = avventura.get("luoghi", {})
	match p["tipo"]:
		"innesta":
			return _innesta(p.duplicate(true), v)
		"collega":
			if not luoghi.has(p["da"]) or not luoghi.has(p["a"]):
				return "uno dei due luoghi non c'è più"
			v._uscita(p["da"], p["a"])
			v._uscita(p["a"], p["da"])
		"togli":
			var tabella: Dictionary = avventura.get(Verificatore.TABELLE[p["cosa"]], {})
			tabella.erase(p["id"])
			Verificatore.togli(avventura, p["cosa"], p["id"])
		"cambia":
			if typeof(p.get("ora")) == TYPE_STRING and str(p["ora"]).length() > 30:
				# La stessa frase puo' stare anche altrove: chi arriva in un luogo ne legge la descrizione.
				_ovunque(avventura.get("azioni", []), str(p["ora"]), str(p["proposta"]))
			if p["cosa"] == "modulo":
				if p["campo"] == "inizio.testo":
					avventura["inizio"]["testo"] = p["proposta"]
				else:
					avventura[p["campo"]] = p["proposta"]
				return ""
			var voce: Dictionary = {}
			var dove: Variant = avventura.get("azioni" if p["cosa"] == "azione" else Verificatore.TABELLE[p["cosa"]], {})
			if typeof(dove) == TYPE_DICTIONARY:
				voce = dove.get(p["id"], {})
			else:
				for x in dove:
					if str(x.get("id", "")) == p["id"]:
						voce = x
			if voce.is_empty():
				return "non c'è più"
			if p.has("valori"):
				for k in p["valori"]:
					if str(k).begins_with("caratteristiche."):
						voce["caratteristiche"][str(k).get_slice(".", 1)] = p["valori"][k]
					else:
						voce[k] = p["valori"][k]
				return ""
			if str(p["campo"]).begins_with("esito."):
				for e in voce.get("esiti", {}).get(str(p["campo"]).get_slice(".", 1), []):
					if typeof(e) == TYPE_DICTIONARY and str(e.get("testo", "")) == str(p["ora"]):
						e["testo"] = p["proposta"]
			elif str(p["campo"]).begins_with("caratteristiche."):
				voce["caratteristiche"][str(p["campo"]).get_slice(".", 1)] = p["proposta"]
			else:
				voce[p["campo"]] = p["proposta"]
		"aggiungi":
			var d: Dictionary = p["dati"]
			if not luoghi.has(d["luogo"]):
				return "il luogo non c'è più"
			var tabella: String = Verificatore.TABELLE[p["cosa"]]
			var voci: Dictionary = avventura.get(tabella, {})
			avventura[tabella] = voci
			var id: String = v._libero(tabella, _id_da_nome(d["nome"]))
			match p["cosa"]:
				"indizio":
					voci[id] = {"titolo": d["nome"], "testo": d["testo"]}
					var nuova: Array = v._azione_nuova(d["luogo"], d["come"], [{"indizio": id}])
					if d.has("abilita"):
						var a: Dictionary = v._azione(nuova[1])
						a["prova"] = {"abilita": [d["abilita"]], "difficolta": "normale"}
						a["esiti"] = {"successo": a["esiti"]["sempre"]}
				"luogo":
					voci[id] = {"nome": d["nome"], "zona": str(luoghi[d["luogo"]].get("zona", "")), "descrizione": d["testo"], "breve": "", "uscite": []}
					for coppia in [[id, d["luogo"]], [d["luogo"], id]]:
						v._uscita(coppia[0], coppia[1])
						voci[coppia[0]]["uscite"][-1]["minuti"] = int(d.get("minuti", 5))
				"png":
					voci[id] = {"nome": d["nome"], "ruolo": d.get("ruolo", ""), "descrizione": d["testo"]}
					v._azione_nuova(d["luogo"], "Parla con %s" % d["nome"], [{"incontra": id}])
	return ""


## Una voce nuova con le sue azioni, i suoi effetti e le strade per arrivarci.
## Quello che c'e' gia' (magari arrivato con un'altra proposta) non si tocca.
func _innesta(p: Dictionary, v: Verificatore) -> String:
	var li: String = str(p["dati"].get("luogo", ""))
	if not li.is_empty() and not avventura.get("luoghi", {}).has(li) and not p["voci"].get("luoghi", {}).has(li):
		return "il luogo non c'è più"
	for tabella in p["voci"]:
		var voci: Dictionary = p["voci"][tabella]
		if tabella in ["finali", "investigatori"]:
			var elenco: Array = avventura.get(tabella, [])
			avventura[tabella] = elenco
			for id in voci:
				if not elenco.any(func(x): return str(x.get("id", x.get("nome", ""))) == str(voci[id].get("id", voci[id].get("nome", "")))):
					if tabella == "finali":
						voci[id]["id"] = id
					elenco.append(voci[id])
			continue
		var tutte: Dictionary = avventura.get(tabella, {})
		avventura[tabella] = tutte
		for id in voci:
			if not tutte.has(id):
				tutte[id] = voci[id]
	var luoghi: Dictionary = avventura["luoghi"]
	var azioni: Array = avventura.get("azioni", [])
	avventura["azioni"] = azioni
	for a in p["azioni"]:
		# La stessa azione puo' arrivare con due proposte diverse.
		var gemelle: Array = azioni.filter(func(x): return x.get("luogo", "") == a.get("luogo", "") and x.get("etichetta", "") == a.get("etichetta", ""))
		if luoghi.has(a.get("luogo", "")) and not gemelle.any(func(x): return JSON.stringify(x.get("esiti", {})) == JSON.stringify(a.get("esiti", {}))):
			if not gemelle.is_empty():
				a["etichetta"] = "%s (%s)" % [a["etichetta"], p["dati"]["nome"]]
			a["id"] = v._libero("azioni", str(a["id"]))
			azioni.append(a)
	for coppia in p["uscite"]:
		var da: String = coppia[0]
		var u: Dictionary = coppia[1]
		if luoghi.has(da) and luoghi.has(u["verso"]) and da != u["verso"] and Porte.uscita(avventura, da, u["verso"]).is_empty():
			luoghi[da]["uscite"] = luoghi[da].get("uscite", []) + [u]
	return ""


static func _id_da_nome(n: String) -> String:
	var id: String = "_".join(Verificatore.parole(n))
	return "voce" if id.is_empty() else id.left(32)


func _accetta(p: Dictionary) -> void:
	_registra()
	var prima: String = _adesso
	var no: String = applica_proposta(p)
	_proposte.erase(p)
	if no.is_empty():
		_accettate.append({"proposta": p, "prima": prima})
		_segna_modificato()
	_disegna()
	_stato.text = "Fatto. Annulla la rimette in lista." if no.is_empty() else "Non si può più applicare: %s." % no


## Dalla pagina: {"passo": "..."} mentre legge, {"fermo": "..."} se non parte,
## o {"proposte", "saltate", "errore"} alla fine.
func ricevi_rilettura(d: Dictionary) -> void:
	if d.has("salvato") or d.has("non_salvato"):
		# Lo dice la pagina, quando il file e' davvero scritto.
		if d.has("salvato") and JSON.stringify(avventura).hash() == _salvato_com_e:
			modificato = false
		_stato.text = str(d.get("salvato", d.get("non_salvato", "")))
		_stato.tooltip_text = _stato.text
		return
	if d.has("novita"):
		_proposte = interi(d["novita"])
		_gruppo_novita = ""
		_pagina_controllo = 0
		_rilettura = ""
		_dopo_rilettura = str(d["detto"]) if d.has("detto") else "La lettura nuova a confronto col tuo modulo. Le tue correzioni restano: prendi solo quello che ti serve."
		if d.has("detto"):
			_sezione = "controllo"
			_vista_controllo = "rilettura"
		if _sezione == "controllo" and _scelto == "novita":
			_scelto = ""
			_vista_controllo = "rilettura"
		_disegna()
		return
	if d.has("passo"):
		_rilettura = d["passo"]
	elif d.has("fermo"):
		_rilettura = ""
		_dopo_rilettura = d["fermo"]
	else:
		_rilettura = ""
		var rimaste: Array = _novita()
		_proposte = interi(d.get("proposte", [])).filter(func(p): return not _rifiutate.has(_firma(p))) + rimaste
		_gruppo_novita = ""
		_dopo_rilettura = "Nessuna differenza: quello che c'è nel modulo corrisponde al PDF." if _proposte.is_empty() else "Controlla la pagina prima di accettare: anche l'IA può sbagliarsi."
		if not d.get("saltate", []).is_empty():
			_dopo_rilettura = "Non sono state confrontate le pagine %s%s. Premi di nuovo Rileggi: riparte da lì." % [", ".join(d["saltate"]), " (l'IA è occupata o la quota è finita)" if not str(d.get("errore", "")).is_empty() else ""]
		_sezione = "controllo"
		_vista_controllo = "rilettura"
		_pagina_controllo = 0
	if _sezione == "controllo" and _vista_controllo == "rilettura":
		_disegna()


func _riga_problema(v: Verificatore, p: Dictionary) -> void:
	var colore: Color = [Stile.FALLITO, Stile.OTTONE, Stile.BORDO_CHIARO][p["livello"]]
	var pannello := PanelContainer.new()
	var fondo: StyleBoxFlat = Stile.riquadro(Stile.PANNELLO, colore, 4, 0)
	fondo.border_width_left = 5
	fondo.set_content_margin_all(8)
	fondo.content_margin_left = 14
	pannello.add_theme_stylebox_override("panel", fondo)
	_dettaglio.add_child(pannello)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 10)
	pannello.add_child(riga)
	var testi := VBoxContainer.new()
	testi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testi.add_theme_constant_override("separation", 2)
	riga.add_child(testi)
	for t in [[p["testo"], 14, Stile.TESTO], [p["perche"], 13, Stile.TENUE]]:
		if str(t[0]).is_empty():
			continue
		var l: Label = Stile.a_capo(Stile.etichetta(t[0], t[1], t[2], 240))
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text = t[0]
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		testi.add_child(l)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 6)
	tasti.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(tasti)
	for r in p["rimedi"].slice(0, 2):
		var b: Button = Stile.bottone(r["nome"] + ("..." if r.has("scelta") else ""), "normale", Vector2(0, 40))
		b.clip_text = false
		b.add_theme_font_size_override("font_size", 13)
		var rimedio: Dictionary = r
		b.pressed.connect(func():
			if rimedio.has("scelta"):
				SceltaVoce.apri(self, "Quale abilità?" if rimedio["scelta"] == "abilita" else "%s: quale luogo?" % rimedio["nome"], EditorRegole.voci_di(v, rimedio["scelta"]).filter(func(x): return x["id"] != str(rimedio.get("id", ""))), func(x): _ripara(v, rimedio, x))
			else:
				_ripara(v, rimedio, ""))
		tasti.add_child(b)
	if _vista_controllo == "prove" and p["sezione"] in ["luoghi", "azioni"]:
		var da: String = p["id"] if p["sezione"] == "luoghi" else ""
		for a in avventura.get("azioni", []):
			if p["sezione"] == "azioni" and str(a.get("id", "")) == p["id"]:
				da = str(a.get("luogo", ""))
		if not da.is_empty():
			var gioca: Button = Stile.bottone("Prova", "normale", Vector2(70, 40))
			gioca.tooltip_text = "Gioca da qui"
			gioca.pressed.connect(func(): _prova_a_giocare(da))
			tasti.add_child(gioca)
	if not str(p["sezione"]).is_empty():
		var apri: Button = Stile.bottone("Apri", "piatto", Vector2(64, 40))
		apri.pressed.connect(func(): _apri(p["sezione"], p["id"], "uscite" if p["sezione"] == "luoghi" and p["categoria"] == "Strade chiuse" else ""))
		tasti.add_child(apri)


func _ripara(v: Verificatore, rimedio: Dictionary, scelta: String) -> void:
	var dopo: Array = v.ripara(rimedio, scelta)
	_segna_modificato()
	_registra()
	if dopo.size() == 2 and dopo[0] == "azioni":
		_apri(dopo[0], dopo[1])
		_stato.text = "Ho aggiunto un'azione: scrivi come la leggono i giocatori. Annulla la toglie."
		return
	_disegna()
	_stato.text = "Corretto. Se non va bene, premi Annulla."


# --- Il correttore: problemi con la correzione gia' pronta ------------------------------

var _correzioni: Array = []
var _corrette_per: String = ""       # il modulo com'era quando si sono preparate
var _correttore: Correttore
var _lasciate_stare: Dictionary = {}  # quelle rifiutate
var _gruppo_correzioni: String = ""
var _confronto: Dictionary = {}       # {"prima": Collaudo, "dopo": Collaudo}

const CORREZIONI_PER_PAGINA := 4

func _prepara_correzioni() -> void:
	var com_e: String = str(JSON.stringify(avventura).hash()) + str(_collaudo.get_instance_id() if _collaudo != null else 0)
	if com_e == _corrette_per:
		return
	_corrette_per = com_e
	_correttore = Correttore.new(avventura, amb, pacchetto.file)
	_correzioni = _correttore.proponi(_collaudo).filter(func(x): return not _lasciate_stare.has(x["chiave"]))


func _vista_correttore() -> void:
	var corre: bool = not _prove_in_corso.is_empty()
	if not corre:
		_prepara_correzioni()
	_scritta_prove = Stile.a_capo(Stile.etichetta("", 14, Stile.TENUE, 300))
	_dettaglio.add_child(_scritta_prove)
	var giocate: bool = _collaudo != null and _collaudo.ragionano
	if corre:
		_scritta_prove.text = "Partita %d di %d" % [_prove_in_corso["fatte"], _prove_in_corso["quante"]]
	elif not _confronto.is_empty():
		_scritta_prove.add_theme_color_override("font_color", Stile.TESTO)
		_scritta_prove.text = _testo_confronto()
	elif not giocate:
		_scritta_prove.text = "Per ogni punto sbagliato o senza uscita trovi qui la correzione già pronta: la prendi, la lasci o la apri per scriverla meglio. Fai giocare i gruppi e trovo anche dove si bloccano."
	else:
		_scritta_prove.text = "Correzioni preparate dal controllo e da %d partite. Quello che prendi si può annullare." % _collaudo.partite
	if not corre and _confronto.is_empty() and _correttore != null and _correttore.gia_corrette > 0:
		_scritta_prove.text += " %s: %s." % (["Un punto già corretto resta un po' difficile", "va bene così"] if _correttore.gia_corrette == 1 else ["%d punti già corretti restano un po' difficili" % _correttore.gia_corrette, "vanno bene così"])
	var viste: Array = _correzioni.filter(func(x): return _gruppo_correzioni.is_empty() or x["gruppo"] == _gruppo_correzioni)
	if viste.is_empty():
		_gruppo_correzioni = ""
		viste = _correzioni
	if not corre and _correzioni.size() > 1:
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 6)
		_dettaglio.add_child(riga)
		for g in [["", "Tutte"]] + Correttore.GRUPPI:
			var n: int = _correzioni.filter(func(x): return g[0].is_empty() or x["gruppo"] == g[0]).size()
			if n == 0:
				continue
			var b: Button = Stile.bottone("%s (%d)" % [g[1], n], "primario" if g[0] == _gruppo_correzioni else "piatto", Vector2(60, 38))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var quale: String = g[0]
			b.pressed.connect(func(): _gruppo_correzioni = quale; _pagina_controllo = 0; _sicuro = ""; _disegna())
			riga.add_child(b)
	if not corre and viste.is_empty():
		var niente: String = "Niente da correggere, per adesso." if giocate else "Il controllo non trova niente da correggere. Manca la prova più importante: far giocare i gruppi."
		_dettaglio.add_child(Stile.a_capo(Stile.etichetta(niente, 16, Stile.TESTO, 300)))
	var pagine: int = maxi(1, ceili(float(viste.size()) / CORREZIONI_PER_PAGINA))
	_pagina_controllo = clampi(_pagina_controllo, 0, pagine - 1)
	if not corre:
		for x in viste.slice(_pagina_controllo * CORREZIONI_PER_PAGINA, (_pagina_controllo + 1) * CORREZIONI_PER_PAGINA):
			_riga_correzione(x)
	var riempi := Control.new()
	riempi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	riempi.size_flags_stretch_ratio = 0.001
	_dettaglio.add_child(riempi)
	if not corre and _correttore != null and not _correttore.a_mano.is_empty():
		var mano := HBoxContainer.new()
		_dettaglio.add_child(mano)
		var l: Label = Stile.a_capo(Stile.etichetta("Un avviso ha bisogno di qualcuno che scriva: non basta una regola." if _correttore.a_mano.size() == 1 else "%d avvisi hanno bisogno di qualcuno che scriva: non basta una regola." % _correttore.a_mano.size(), 13, Stile.TENUE, 200))
		mano.add_child(l)
		var vedi: Button = Stile.bottone("Vedili", "piatto", Vector2(80, 38))
		vedi.pressed.connect(func(): _vista_controllo = "1" if _controllato().quanti(1) > 0 else "0"; _pagina_controllo = 0; _disegna())
		mano.add_child(vedi)
	var piede := HBoxContainer.new()
	piede.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(piede)
	if corre:
		var ferma: Button = Stile.bottone("Basta così", "normale", Vector2(110, 42))
		ferma.pressed.connect(func(): _prove_in_corso["ferma"] = true)
		piede.add_child(ferma)
		return
	if not viste.is_empty():
		var tutte: Button = Stile.bottone("Sicuro?" if _sicuro == "correggi" else "Correggi tutto", "primario", Vector2(130, 42))
		tutte.pressed.connect(func():
			if _sicuro != "correggi":
				_sicuro = "correggi"
				_disegna()
				return
			_sicuro = ""
			_correggi(viste.duplicate()))
		piede.add_child(tutte)
	var gioca: Button = Stile.bottone("Rigioca e confronta" if giocate else "Fai giocare 30 gruppi", "normale" if not viste.is_empty() else "primario", Vector2(172, 42))
	gioca.pressed.connect(func(): _ragionano = true; _gioca_prove(_collaudo.partite if giocate else 30, giocate))
	piede.add_child(gioca)
	if pagine > 1:
		var vuoto := Control.new()
		vuoto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piede.add_child(vuoto)
		for d in [[-1, "Indietro"], [1, "Avanti"]]:
			var b: Button = Stile.bottone(d[1], "normale", Vector2(84, 42))
			var passo: int = d[0]
			b.disabled = _pagina_controllo + passo < 0 or _pagina_controllo + passo >= pagine
			b.pressed.connect(func(): _pagina_controllo += passo; _disegna())
			piede.add_child(b)
		piede.add_child(Stile.etichetta("%d di %d" % [_pagina_controllo + 1, pagine], 13, Stile.TENUE, 50))


func _riga_correzione(x: Dictionary) -> void:
	var pannello := PanelContainer.new()
	var fondo: StyleBoxFlat = Stile.riquadro(Stile.PANNELLO, Stile.ACCENTO if x["gruppo"] in ["strade", "blocchi"] else Stile.OTTONE, 4, 0)
	fondo.border_width_left = 5
	fondo.set_content_margin_all(8)
	fondo.content_margin_left = 14
	pannello.add_theme_stylebox_override("panel", fondo)
	_dettaglio.add_child(pannello)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 10)
	pannello.add_child(riga)
	var testi := VBoxContainer.new()
	testi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testi.add_theme_constant_override("separation", 2)
	riga.add_child(testi)
	for t in [[x["titolo"], 14, Stile.TESTO], [x["perche"], 13, Stile.TENUE], ["Correzione: " + x["proposta"], 13, Stile.OTTONE]]:
		if str(t[0]).is_empty():
			continue
		var l: Label = Stile.a_capo(Stile.etichetta(t[0], t[1], t[2], 220))
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text = t[0]
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		testi.add_child(l)
	var tasti := VBoxContainer.new()
	tasti.add_theme_constant_override("separation", 4)
	tasti.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(tasti)
	var si: Button = Stile.bottone("Correggi", "primario", Vector2(92, 36))
	si.pressed.connect(func(): _correggi([x]))
	tasti.add_child(si)
	var sotto := HBoxContainer.new()
	sotto.add_theme_constant_override("separation", 4)
	tasti.add_child(sotto)
	var no: Button = Stile.bottone("No", "piatto", Vector2(40, 32))
	no.pressed.connect(func(): _lasciate_stare[x["chiave"]] = true; _registra(); Correttore.ricorda_no(avventura, x); _segna_modificato(); _corrette_per = ""; _disegna())
	sotto.add_child(no)
	var apri: Button = Stile.bottone("Apri", "piatto", Vector2(48, 32))
	apri.disabled = str(x["sezione"]).is_empty()
	apri.pressed.connect(func(): _apri(x["sezione"], x["id"]))
	sotto.add_child(apri)


func _correggi(lista: Array) -> void:
	_registra()
	for x in lista:
		Correttore.applica(avventura, amb, x["mosse"], pacchetto.file)
		Correttore.ricorda_fatta(avventura, x)
	_segna_modificato()
	_confronto = {}
	var restano: Array = _correzioni.filter(func(x): return not lista.has(x))
	_corrette_per = ""
	_prepara_correzioni()
	# Le correzioni nate dalle partite valgono per com'era il modulo allora: le
	# altre restano, ma non si ripropone quello che si e' appena corretto.
	var chiavi: Array = restano.map(func(x): return x["chiave"])
	_correzioni = _correzioni.filter(func(x): return chiavi.has(x["chiave"]))
	_disegna()
	_stato.text = "Corretto. Annulla torna indietro." if lista.size() == 1 else "Fatte %d correzioni. Annulla le toglie tutte insieme. Adesso premi «Rigioca e confronta»." % lista.size()


func _testo_confronto() -> String:
	var parti: Array = []
	for c in [_confronto["prima"], _confronto["dopo"]]:
		var finite: int = 0
		var a_terra: int = 0
		for e in c._chiusure:
			if e == "finale: _perduti":
				a_terra += c._chiusure[e]
			elif e.begins_with("finale: "):
				finite += c._chiusure[e]
		var fermi: int = 0
		for l in c._fermi:
			fermi += c._fermi[l]["partite"]
		var indizi: float = 0.0
		for i in c._indizi:
			indizi += c._indizi[i]
		parti.append([c._percento(finite), c._percento(fermi), c._percento(a_terra), indizi / maxi(c.partite, 1)])
	return "Prima e dopo, su %d gruppi. Arrivano a un finale: %d%%, adesso %d%%. Si arrendono: %d%%, adesso %d%%. Restano tutti a terra: %d%%, adesso %d%%. Indizi trovati in media: %s, adesso %s." % [
		_confronto["dopo"].partite, parti[0][0], parti[1][0], parti[0][1], parti[1][1], parti[0][2], parti[1][2], ("%.1f" % parti[0][3]).replace(".", ","), ("%.1f" % parti[1][3]).replace(".", ",")]


var _ragionano: bool = true
var _vista_prove: String = "fermi"
var _prove_in_corso: Dictionary = {}     # {"quante", "fatte", "ferma"}
var _scritta_prove: Label
var _giudizio: Dictionary = {}

const GIUDIZI_PER_PAGINA := 5

func _partite_di_prova() -> void:
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 6)
	_dettaglio.add_child(testa)
	var corre: bool = not _prove_in_corso.is_empty()
	for t in [[true, "Gruppi che ragionano", 176], [false, "Scelte a caso", 124]]:
		var b: Button = Stile.bottone(t[1], "primario" if _ragionano == t[0] else "piatto", Vector2(t[2], 42))
		b.disabled = corre
		var si: bool = t[0]
		b.pressed.connect(func(): _ragionano = si; _pagina_controllo = 0; _disegna())
		testa.add_child(b)
	var spazio := Control.new()
	spazio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(spazio)
	if corre:
		var ferma: Button = Stile.bottone("Basta così", "normale", Vector2(110, 42))
		ferma.pressed.connect(func(): _prove_in_corso["ferma"] = true)
		testa.add_child(ferma)
	else:
		for n in ([30, 100, 300] if _ragionano else [100, 500, 1000]):
			var avvia: Button = Stile.bottone("%d partite" % n if n == 30 or not _ragionano else str(n), "primario" if n == 100 and _ragionano or n == 500 else "normale", Vector2(100 if n == 30 or not _ragionano else 64, 42))
			var quante: int = n
			avvia.pressed.connect(func(): _gioca_prove(quante))
			testa.add_child(avvia)
	var pronto: bool = _collaudo != null and _collaudo.ragionano == _ragionano and not corre
	_scritta_prove = Stile.a_capo(Stile.etichetta("", 14, Stile.TENUE, 300))
	_dettaglio.add_child(_scritta_prove)
	if corre:
		_scritta_prove.text = "Partita %d di %d" % [_prove_in_corso["fatte"], _prove_in_corso["quante"]]
	elif not pronto:
		_scritta_prove.text = "Il gioco fa giocare dei gruppi che ragionano: vedono solo quello che vedrebbe chi gioca, provano le cose nuove, seguono gli indizi che nominano un posto, si curano e dormono. Dopo 40 mosse senza sapere che fare si arrendono. Così si vede dove un gruppo vero si blocca, e che cosa gli sfugge." if _ragionano else "Il gioco fa molte partite con scelte a caso: serve a scoprire che cosa non si raggiunge mai e gli errori che capitano di rado."
	if pronto and _ragionano:
		_mostra_giudizio()
	elif pronto:
		_scritta_prove.text = _testo_collaudo(_collaudo)
		_scritta_prove.add_theme_color_override("font_color", Stile.TESTO)
		_scritta_prove.max_lines_visible = 14
		_scritta_prove.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var riempi := Control.new()
	riempi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	riempi.size_flags_stretch_ratio = 0.001
	_dettaglio.add_child(riempi)
	if not pronto:
		return
	var piede := HBoxContainer.new()
	piede.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(piede)
	var scarica: Button = Stile.bottone("Scarica il rapporto", "normale", Vector2(160, 42))
	scarica.pressed.connect(func():
		var nome: String = "collaudo_%s.json" % pacchetto.id()
		_stato.text = "Rapporto scaricato: %s" % SceltaFile.scarica(JSON.stringify(_collaudo.rapporto(), "\t").to_utf8_buffer(), nome, "application/json"))
	piede.add_child(scarica)
	var copia: Button = Stile.bottone("Copia il rapporto", "piatto", Vector2(150, 42))
	copia.pressed.connect(func():
		DisplayServer.clipboard_set(JSON.stringify(_collaudo.rapporto(), "\t"))
		_stato.text = "Rapporto copiato: incollalo nella chat con Claude.")
	piede.add_child(copia)
	var righe: Array = _giudizio.get(_vista_prove, []) if _ragionano else []
	if righe.size() > GIUDIZI_PER_PAGINA:
		var vuoto := Control.new()
		vuoto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piede.add_child(vuoto)
		var pagine: int = ceili(float(righe.size()) / GIUDIZI_PER_PAGINA)
		for d in [[-1, "Indietro"], [1, "Avanti"]]:
			var b: Button = Stile.bottone(d[1], "normale", Vector2(90, 42))
			var passo: int = d[0]
			b.disabled = _pagina_controllo + passo < 0 or _pagina_controllo + passo >= pagine
			b.pressed.connect(func(): _pagina_controllo += passo; _disegna())
			piede.add_child(b)
		piede.add_child(Stile.etichetta("%d di %d" % [_pagina_controllo + 1, pagine], 13, Stile.TENUE, 60))


func _mostra_giudizio() -> void:
	var finite: int = 0
	for e in _collaudo._chiusure:
		if e.begins_with("finale: "):
			finite += _collaudo._chiusure[e]
	_scritta_prove.text = "%d gruppi: %d arrivano a un finale, in media dopo %s di storia." % [_collaudo.partite, finite, Collaudo.quanto_dura(_collaudo._minuti_totali / maxi(_collaudo.partite, 1))]
	var viste := HBoxContainer.new()
	viste.add_theme_constant_override("separation", 6)
	_dettaglio.add_child(viste)
	for t in [["fermi", "Dove si bloccano"], ["sfugge", "Che cosa sfugge"], ["fine", "Come finisce"]]:
		var b: Button = Stile.bottone("%s (%d)" % [t[1], _giudizio[t[0]].size()], "primario" if _vista_prove == t[0] else "piatto", Vector2(120, 38))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var quale: String = t[0]
		b.pressed.connect(func(): _vista_prove = quale; _pagina_controllo = 0; _disegna())
		viste.add_child(b)
	var righe: Array = _giudizio[_vista_prove]
	if righe.is_empty():
		_dettaglio.add_child(Stile.a_capo(Stile.etichetta({"fermi": "Nessun gruppo resta senza sapere che fare: la storia li porta avanti.", "sfugge": "Quasi tutti trovano quasi tutto."}.get(_vista_prove, ""), 15, Stile.TESTO, 300)))
		return
	_pagina_controllo = clampi(_pagina_controllo, 0, (righe.size() - 1) / GIUDIZI_PER_PAGINA)
	for r in righe.slice(_pagina_controllo * GIUDIZI_PER_PAGINA, (_pagina_controllo + 1) * GIUDIZI_PER_PAGINA):
		_riga_problema(_controllato(), r)


## Le partite si giocano a pezzetti, cosi' la finestra resta viva; si puo'
## smettere prima e tenere quelle fatte.
func _gioca_prove(quante: int, confronta: bool = false) -> void:
	var prima: Collaudo = _collaudo
	var c := Collaudo.new(avventura.duplicate(true), amb)
	c.ragionano = _ragionano
	_prove_in_corso = {"quante": quante, "fatte": 0, "ferma": false}
	_pagina_controllo = 0
	_disegna()
	var inizio: int = Time.get_ticks_msec()
	await get_tree().process_frame
	for i in range(quante):
		c.gioca(i + 1)
		_prove_in_corso["fatte"] = i + 1
		if Time.get_ticks_msec() - inizio > 120:
			if is_instance_valid(_scritta_prove):
				_scritta_prove.text = "Partita %d di %d" % [i + 1, quante]
			await get_tree().process_frame
			inizio = Time.get_ticks_msec()
			if not is_inside_tree():
				return
		if _prove_in_corso["ferma"]:
			break
	_prove_in_corso = {}
	_collaudo = c
	_giudizio = c.giudizio() if c.ragionano else {}
	_vista_prove = "fermi" if not _giudizio.get("fermi", []).is_empty() else "fine"
	_confronto = {"prima": prima, "dopo": c} if confronta else {}
	if _sezione == "controllo" and _vista_controllo in ["prove", "correttore"]:
		_disegna()


func _testo_collaudo(c: Collaudo) -> String:
	var r: Dictionary = c.riassunto()
	var righe: Array = ["%d partite, durata media %d minuti di gioco." % [r["partite"], r["minuti_medi"]]]
	var chiusure: Array = r["chiusure"].keys()
	chiusure.sort_custom(func(a, b): return r["chiusure"][a] > r["chiusure"][b])
	for chiusura in chiusure:
		righe.append("%d%%  %s" % [roundi(100.0 * r["chiusure"][chiusura] / maxi(r["partite"], 1)), chiusura])
	righe.append("Mai raggiunti (%d): %s" % [r["mai"].size(), ", ".join(r["mai"]) if not r["mai"].is_empty() else "niente"])
	if not r["rari"].is_empty():
		righe.append("Di rado (%d): %s" % [r["rari"].size(), ", ".join(r["rari"])])
	return "\n".join(righe)


# --- Salvataggio ---------------------------------------------------------------

func _zip() -> PackedByteArray:
	pacchetto.avventura = avventura
	return pacchetto.scrivi()


func _salva() -> void:
	_stato.text = "Salvataggio in corso"
	var byte: PackedByteArray = _zip()
	if byte.is_empty():
		_stato.text = pacchetto.errore
		return
	if nella_pagina:
		_salvato_com_e = JSON.stringify(avventura).hash()
		if not _novita().is_empty() or not _accettate.is_empty():
			decise.emit(JSON.stringify({"restano": _novita().map(func(p): return p["n"])}))
		salvato.emit(byte)
		return
	var id: String = await rete.salva_modulo(byte, pacchetto.scheda())
	if id.is_empty():
		_stato.text = "Non salvato: %s" % rete.ultimo_errore
		return
	modificato = false
	_stato.text = "Salvato nella biblioteca. Le stanze già aperte tengono la versione di prima."


func _esci() -> void:
	# Chi chiude mentre la pagina sta scrivendo non perde niente: la pagina aspetta.
	if modificato and not _uscire and not (nella_pagina and JSON.stringify(avventura).hash() == _salvato_com_e):
		_uscire = true
		_stato.text = "Ci sono modifiche non salvate. Tocca di nuovo Chiudi per uscire senza salvarle."
		return
	chiudi.emit()
