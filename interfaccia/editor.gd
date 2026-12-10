class_name EditorAvventura
extends Control
## Editor di un modulo: mostra tutta l'avventura (luoghi, azioni, indizi e
## piste, eventi, orologi, creature, investigatori, scontri, finali,
## collegamenti, immagini), permette di correggerla, la controlla e la
## rimpacchetta nello zip.

signal chiudi

const PER_PAGINA := 11
const CONDIZIONI := ["condizione", "quando", "se", "attivo_se", "solo_se"]
const SEZIONI := [
	{"id": "panoramica", "nome": "Panoramica"},
	{"id": "luoghi", "nome": "Luoghi", "chiave": "luoghi", "tipo": "dizionario", "campi": [["nome", "riga"], ["zona", "riga"], ["descrizione", "testo"], ["breve", "testo"]]},
	{"id": "azioni", "nome": "Azioni", "chiave": "azioni", "tipo": "elenco", "campi": [["etichetta", "riga"], ["luogo", "riga"], ["minuti", "numero"]]},
	{"id": "indizi", "nome": "Indizi e piste", "chiave": "indizi", "tipo": "dizionario", "campi": [["titolo", "riga"], ["testo", "testo"]]},
	{"id": "eventi", "nome": "Eventi", "chiave": "eventi", "tipo": "elenco", "campi": []},
	{"id": "orologi", "nome": "Orologi", "chiave": "orologi", "tipo": "dizionario", "campi": [["nome", "riga"], ["ogni_minuti", "numero"], ["massimo", "numero"]]},
	{"id": "creature", "nome": "Creature", "chiave": "creature", "tipo": "dizionario", "campi": [["nome", "riga"]]},
	{"id": "investigatori", "nome": "Investigatori", "chiave": "investigatori", "tipo": "elenco", "campi": [["nome", "riga"], ["professione", "riga"]]},
	{"id": "scontri", "nome": "Scontri", "chiave": "scontri", "tipo": "dizionario", "campi": [["nome", "riga"], ["creatura", "riga"]]},
	{"id": "finali", "nome": "Finali", "chiave": "finali", "tipo": "elenco", "campi": [["testo", "testo"]]},
	{"id": "collegamenti", "nome": "Collegamenti"},
	{"id": "mappe", "nome": "Mappe e nebbia"},
	{"id": "immagini", "nome": "Immagini"},
	{"id": "controllo", "nome": "Controllo"},
]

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
## Nei luoghi: "contenuto" (che cosa c'e' nel luogo) o "modifica".
var _vista_luogo: String = "contenuto"
## Nelle azioni: solo quelle di un luogo ("" = tutte).
var _filtro_luogo: String = ""
var _collaudo: Collaudo


func _init(p: Pacchetto, collegamento: Rete, ambientazione: Ambientazione) -> void:
	pacchetto = p
	avventura = p.avventura
	rete = collegamento
	amb = ambientazione
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	var tutto := VBoxContainer.new()
	tutto.add_theme_constant_override("separation", 10)
	var bordo: MarginContainer = Stile.margine(tutto, 14)
	bordo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bordo)
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 8)
	tutto.add_child(testa)
	_titolo_finestra = Stile.titolo("", 24, Stile.ACCENTO, 200)
	_titolo_finestra.clip_text = true
	_titolo_finestra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(_titolo_finestra)
	var salva: Button = Stile.bottone("Salva nella biblioteca", "primario", Vector2(200, 44))
	salva.pressed.connect(_salva)
	testa.add_child(salva)
	var scarica: Button = Stile.bottone("Scarica zip", "normale", Vector2(130, 44))
	scarica.pressed.connect(func(): _stato.text = "Zip scaricato: %s" % SceltaFile.scarica(_zip(), pacchetto.id() + ".zip"))
	testa.add_child(scarica)
	var esci: Button = Stile.bottone("Chiudi", "piatto", Vector2(100, 44))
	esci.pressed.connect(_esci)
	testa.add_child(esci)
	_stato = Stile.a_capo(Stile.etichetta("", 14, Stile.TENUE, 400))
	tutto.add_child(_stato)
	var corpo := HBoxContainer.new()
	corpo.add_theme_constant_override("separation", 12)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tutto.add_child(corpo)
	_menu = VBoxContainer.new()
	_menu.custom_minimum_size = Vector2(170, 0)
	_menu.add_theme_constant_override("separation", 4)
	corpo.add_child(_menu)
	_lista = VBoxContainer.new()
	_lista.custom_minimum_size = Vector2(280, 0)
	_lista.add_theme_constant_override("separation", 5)
	corpo.add_child(_lista)
	_dettaglio = VBoxContainer.new()
	_dettaglio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dettaglio.add_theme_constant_override("separation", 8)
	corpo.add_child(_dettaglio)
	_disegna()


# --- Disegno --------------------------------------------------------------

func _disegna() -> void:
	_titolo_finestra.text = "Editor: %s" % avventura.get("titolo", pacchetto.titolo())
	Stile.svuota(_menu)
	for s in SEZIONI:
		var b: Button = Stile.bottone(s["nome"], "primario" if s["id"] == _sezione else "piatto", Vector2(170, 40))
		var id: String = s["id"]
		b.pressed.connect(func(): _sezione = id; _scelto = ""; _pagina = 0; _filtro_luogo = ""; _disegna())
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


func _sezione_dati() -> Dictionary:
	for s in SEZIONI:
		if s["id"] == _sezione:
			return s
	return {}


func _segna_modificato() -> void:
	modificato = true
	_uscire = false
	_stato.text = "Modifiche non salvate."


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
	var conta: Label = Stile.etichetta("%d elementi" % elementi.size(), 13, Stile.TENUE, 120)
	conta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(conta)
	if _sezione == "azioni" and not _filtro_luogo.is_empty():
		var tutte: Button = Stile.bottone("Tutte", "piatto", Vector2(80, 38))
		tutte.tooltip_text = "Ora vedi solo le azioni di %s" % _filtro_luogo
		tutte.pressed.connect(func(): _filtro_luogo = ""; _pagina = 0; _disegna())
		testa.add_child(tutte)
		conta.text = "%d in %s" % [elementi.size(), avventura.get("luoghi", {}).get(_filtro_luogo, {}).get("nome", _filtro_luogo)]
	var nuovo: Button = Stile.bottone("Nuovo", "normale", Vector2(90, 38))
	nuovo.pressed.connect(_nuovo)
	testa.add_child(nuovo)
	var pagine: int = maxi(1, ceili(float(elementi.size()) / PER_PAGINA))
	_pagina = clampi(_pagina, 0, pagine - 1)
	for i in range(_pagina * PER_PAGINA, mini(elementi.size(), (_pagina + 1) * PER_PAGINA)):
		var e: Dictionary = elementi[i]
		var b: Button = Stile.bottone(e["etichetta"], "primario" if e["id"] == _scelto else "normale", Vector2(280, 38))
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
	if _sezione == "luoghi":
		var schede := HBoxContainer.new()
		schede.add_theme_constant_override("separation", 6)
		_dettaglio.add_child(schede)
		for scheda in [["contenuto", "Che cosa c'è qui"], ["modifica", "Modifica il luogo"]]:
			var b: Button = Stile.bottone(scheda[1], "primario" if _vista_luogo == scheda[0] else "piatto", Vector2(170, 40))
			var vista: String = scheda[0]
			b.pressed.connect(func(): _vista_luogo = vista; _disegna())
			schede.add_child(b)
		if _vista_luogo == "contenuto":
			_contenuto_luogo(_scelto, v)
			return
	var riga_id := HBoxContainer.new()
	riga_id.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(riga_id)
	riga_id.add_child(Stile.etichetta("Identificativo", 13, Stile.TENUE, 110))
	var campo_id := LineEdit.new()
	campo_id.text = _scelto
	campo_id.custom_minimum_size = Vector2(200, 40)
	campo_id.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga_id.add_child(campo_id)
	var campi: Dictionary = {}
	var con_testo: bool = false
	for c in s["campi"]:
		var nome: String = c[0]
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		_dettaglio.add_child(riga)
		riga.add_child(Stile.etichetta(nome.capitalize(), 13, Stile.TENUE, 110))
		if c[1] == "testo":
			var t := TextEdit.new()
			t.text = str(v.get(nome, ""))
			t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			t.custom_minimum_size = Vector2(200, 90)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.size_flags_vertical = Control.SIZE_EXPAND_FILL
			t.add_theme_font_override("font", Stile.NARRAZIONE)
			t.add_theme_font_size_override("font_size", 16)
			_senza_barra(t)
			riga.size_flags_vertical = Control.SIZE_EXPAND_FILL
			riga.add_child(t)
			campi[nome] = t
			con_testo = true
		else:
			var l := LineEdit.new()
			l.text = _testo(v.get(nome, ""))
			l.custom_minimum_size = Vector2(200, 40)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			riga.add_child(l)
			campi[nome] = l
	_dettaglio.add_child(Stile.etichetta("ALTRI DATI (JSON): condizioni, prove, esiti, effetti", 12, Stile.TENUE, 300))
	var resto: Dictionary = v.duplicate(true)
	for c in s["campi"]:
		resto.erase(c[0])
	if s["tipo"] == "elenco":
		resto.erase("id")
	var json := TextEdit.new()
	json.text = JSON.stringify(resto, "  ")
	json.custom_minimum_size = Vector2(200, 120)
	json.size_flags_vertical = Control.SIZE_EXPAND_FILL
	json.size_flags_stretch_ratio = 1.0 if con_testo else 2.0
	json.add_theme_font_size_override("font_size", 13)
	_senza_barra(json)
	_dettaglio.add_child(json)
	if _sezione in ["azioni", "eventi", "indizi", "scontri", "creature"]:
		_luoghi_collegati(_sezione, _scelto, v)
	var piste: String = _piste(_sezione, _scelto, v)
	if not piste.is_empty():
		var info: Label = Stile.a_capo(Stile.etichetta(piste, 13, Stile.ACCENTO, 300))
		info.max_lines_visible = 6
		info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_dettaglio.add_child(info)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(tasti)
	var applica: Button = Stile.bottone("Applica", "primario", Vector2(120, 44))
	applica.pressed.connect(func(): _applica(campo_id.text.strip_edges(), campi, json.text))
	tasti.add_child(applica)
	var duplica: Button = Stile.bottone("Duplica", "normale", Vector2(110, 44))
	duplica.pressed.connect(_duplica)
	tasti.add_child(duplica)
	var elimina: Button = Stile.bottone("Elimina", "piatto", Vector2(110, 44))
	elimina.pressed.connect(_elimina)
	tasti.add_child(elimina)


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


func _applica(nuovo_id: String, campi: Dictionary, testo_json: String) -> void:
	var s: Dictionary = _sezione_dati()
	var resto: Variant = JSON.parse_string(testo_json)
	if typeof(resto) != TYPE_DICTIONARY:
		_stato.text = "Gli altri dati non sono JSON valido: controlla virgole, virgolette e parentesi."
		return
	if nuovo_id.is_empty():
		_stato.text = "L'identificativo non può essere vuoto."
		return
	var v: Dictionary = resto
	for nome in campi:
		var controllo: Control = campi[nome]
		var testo: String = controllo.text
		var tipo: String = ""
		for c in s["campi"]:
			if c[0] == nome:
				tipo = c[1]
		if testo.is_empty():
			continue
		if tipo == "numero":
			if not testo.is_valid_float():
				_stato.text = "%s deve essere un numero." % nome.capitalize()
				return
			v[nome] = int(testo.to_float())
		else:
			v[nome] = testo
	if s["tipo"] == "dizionario":
		var contenitore: Dictionary = avventura.get(s["chiave"], {})
		if nuovo_id != _scelto and contenitore.has(nuovo_id):
			_stato.text = "Esiste già un elemento con identificativo %s." % nuovo_id
			return
		contenitore.erase(_scelto)
		contenitore[nuovo_id] = v
		avventura[s["chiave"]] = contenitore
	else:
		v["id"] = nuovo_id
		var elenco: Array = avventura.get(s["chiave"], [])
		var trovato: bool = false
		for i in range(elenco.size()):
			if str(elenco[i].get("id", elenco[i].get("nome", ""))) == _scelto:
				if s["id"] == "investigatori":
					v.erase("id")
				elenco[i] = v
				trovato = true
		if not trovato:
			elenco.append(v)
		avventura[s["chiave"]] = elenco
	var rinominato: bool = nuovo_id != _scelto
	_scelto = nuovo_id
	_segna_modificato()
	_disegna()
	_stato.text = "Applicato. Modifiche non salvate." + (" Hai cambiato l'identificativo: usa Controllo per trovare i riferimenti al vecchio nome." if rinominato else "")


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

const MAX_VOCI := 8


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
	var c: Dictionary = contenuto_luogo(id)
	_dettaglio.add_child(Stile.titolo(str(v.get("nome", id)), 22, Stile.ACCENTO, 200))
	var descrizione: Label = Stile.a_capo(Stile.etichetta(str(v.get("descrizione", v.get("breve", ""))), 14, Stile.TENUE, 300))
	descrizione.max_lines_visible = 3
	descrizione.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_dettaglio.add_child(descrizione)
	var luoghi: Dictionary = avventura.get("luoghi", {})
	var verso_id: Array = c["verso"].map(func(u): return u["id"])
	_riga_voci("Porta a (%d)" % verso_id.size(), _al_massimo(c["verso"].map(func(u): return {"testo": "%s%s" % [luoghi.get(u["id"], {}).get("nome", u["id"]), " (con condizione)" if u["condizione"] else ""], "sezione": "luoghi", "id": u["id"]}), {"testo": "tutti", "sezione": "collegamenti", "id": ""}))
	# Gli arrivi che non sono gia' uscite: i passaggi a senso unico.
	var solo_arrivi: Array = c["da"].filter(func(l): return not verso_id.has(l))
	_riga_voci("Ci si arriva anche da", _al_massimo(solo_arrivi.map(func(l): return {"testo": luoghi.get(l, {}).get("nome", l), "sezione": "luoghi", "id": l}), {"testo": "tutti", "sezione": "collegamenti", "id": ""}))
	# Le azioni con la stessa etichetta (dormire, aspettare...) diventano una voce sola.
	var gruppi: Dictionary = {}
	for a in c["azioni"]:
		var et: String = str(a.get("etichetta", a["id"])).left(44) + (" [tiro]" if a.has("prova") else "")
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
	_riga_voci("Indizi che si trovano qui", c["indizi"].map(func(i): return {"testo": avventura.get("indizi", {}).get(i, {}).get("titolo", i), "sezione": "indizi", "id": i}))
	_riga_voci("Eventi", c["eventi"].map(func(e): return {"testo": str(e.get("id", "")), "sezione": "eventi", "id": str(e.get("id", ""))}))
	_riga_voci("Scontri", c["scontri"].map(func(x): return {"testo": avventura.get("scontri", {}).get(x, {}).get("nome", x), "sezione": "scontri", "id": x}))
	_riga_voci("Creature", c["creature"].map(func(x): return {"testo": avventura.get("creature", {}).get(x, {}).get("nome", x), "sezione": "creature", "id": x}))
	_riga_voci("Persone", c["persone"].map(func(x): return {"testo": avventura.get("png", {}).get(x, {}).get("nome", x)}))
	_riga_voci("Sulle mappe", c["mappe"].map(func(x): return {"testo": x, "sezione": "mappe", "id": x}))
	# Documenti e illustrazioni: le immagini, piccole, da toccare.
	var documenti: Dictionary = avventura.get("documenti", {})
	if not c["documenti"].is_empty():
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		_dettaglio.add_child(riga)
		riga.add_child(Stile.etichetta("Documenti e immagini", 13, Stile.TENUE, 150))
		var flusso := HFlowContainer.new()
		flusso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga.add_child(flusso)
		for d in c["documenti"]:
			var dati: Dictionary = documenti.get(d, {})
			var file: String = str(dati.get("file", ""))
			var t: Texture2D = pacchetto.immagine(file) if not file.is_empty() else null
			var b := Button.new()
			b.custom_minimum_size = Vector2(84, 84)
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


## Al massimo MAX_VOCI voci; le altre in una voce sola che apre l'elenco.
func _al_massimo(voci: Array, altre: Dictionary) -> Array:
	if voci.size() <= MAX_VOCI:
		return voci
	var esito: Array = voci.slice(0, MAX_VOCI - 1)
	var ultima: Dictionary = altre.duplicate()
	ultima["testo"] = "e altre %d: %s" % [voci.size() - MAX_VOCI + 1, altre["testo"]]
	esito.append(ultima)
	return esito


## Una riga dell'elenco di un luogo: etichetta e voci da toccare.
func _riga_voci(titolo: String, voci: Array) -> void:
	if voci.is_empty():
		return
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(riga)
	var t: Label = Stile.etichetta(titolo, 13, Stile.TENUE, 150)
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
			b.pressed.connect(func(): _sezione = sez; _scelto = id; _pagina = 0; _vista_luogo = "contenuto"; _filtro_luogo = ""; _disegna())
			if sez == "collegamenti":
				b.pressed.connect(func(): _scelto = "", CONNECT_DEFERRED)
		else:
			b.disabled = true
		flusso.add_child(b)


# --- Panoramica -------------------------------------------------------------

func _panoramica() -> void:
	var campi: Dictionary = {}
	var inizio: Dictionary = avventura.get("inizio", {})
	var voci: Array = [
		["titolo", "Titolo", str(avventura.get("titolo", "")), "riga"],
		["descrizione", "Descrizione per la biblioteca", str(pacchetto.manifesto.get("descrizione", "")), "testo"],
		["giocatori", "Giocatori", str(pacchetto.manifesto.get("giocatori", "")), "riga"],
		["durata", "Durata", str(pacchetto.manifesto.get("durata", "")), "riga"],
		["autori", "Autori", str(pacchetto.manifesto.get("autori", "")), "riga"],
		["copertina", "Copertina (file nello zip)", str(pacchetto.manifesto.get("copertina", "")), "riga"],
		["luogo", "Luogo di partenza", str(inizio.get("luogo", "")), "riga"],
		["ora", "Ora di partenza", str(inizio.get("ora", "")), "riga"],
		["testo", "Testo d'apertura", str(inizio.get("testo", "")), "testo"],
	]
	for voce in voci:
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		_dettaglio.add_child(riga)
		riga.add_child(Stile.etichetta(voce[1], 13, Stile.TENUE, 190))
		var controllo: Control
		if voce[3] == "testo":
			var t := TextEdit.new()
			t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			t.custom_minimum_size = Vector2(300, 80)
			t.size_flags_vertical = Control.SIZE_EXPAND_FILL
			t.add_theme_font_override("font", Stile.NARRAZIONE)
			t.add_theme_font_size_override("font_size", 16)
			_senza_barra(t)
			riga.size_flags_vertical = Control.SIZE_EXPAND_FILL
			controllo = t
		else:
			controllo = LineEdit.new()
			controllo.custom_minimum_size = Vector2(300, 40)
		controllo.set("text", voce[2])
		controllo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga.add_child(controllo)
		campi[voce[0]] = controllo
	var conti: Array = []
	for s in SEZIONI:
		if s.has("chiave"):
			conti.append("%s %d" % [s["nome"].to_lower(), avventura.get(s["chiave"], []).size()])
	_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Contiene: " + ", ".join(conti) + ". Identificativo: " + pacchetto.id(), 13, Stile.TENUE, 300)))
	var applica: Button = Stile.bottone("Applica", "primario", Vector2(140, 44))
	applica.pressed.connect(func():
		avventura["titolo"] = campi["titolo"].text
		for chiave in ["descrizione", "giocatori", "durata", "autori", "copertina"]:
			pacchetto.manifesto[chiave] = campi[chiave].text
		var nuovo_inizio: Dictionary = avventura.get("inizio", {})
		nuovo_inizio["luogo"] = campi["luogo"].text
		nuovo_inizio["ora"] = campi["ora"].text
		nuovo_inizio["testo"] = campi["testo"].text
		avventura["inizio"] = nuovo_inizio
		_segna_modificato()
		_disegna())
	_dettaglio.add_child(applica)


# --- Collegamenti: la rete dei luoghi ---------------------------------------

func _collegamenti() -> void:
	_dettaglio.add_child(Stile.a_capo(Stile.etichetta("I luoghi e le uscite. Le linee tratteggiate sono uscite con una condizione. Il numero è quante azioni ci sono nel luogo. Tocca un luogo per aprirlo.", 14, Stile.TENUE, 300)))
	var grafo := GrafoLuoghi.new(avventura)
	grafo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grafo.luogo_scelto.connect(func(id): _sezione = "luoghi"; _scelto = id; _vista_luogo = "contenuto"; _disegna())
	_dettaglio.add_child(grafo)


# --- Immagini ----------------------------------------------------------------

# --- Mappe e nebbia: le zone che i giocatori non hanno ancora scoperto ------

var _zona: String = ""
var _modo_mappa: String = "stanze"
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
		var b: Button = Stile.bottone("%s (%d stanze, %d zone)" % [id, mappe[id].get("stanze", []).size(), mappe[id].get("nebbia", []).size()], "primario" if id == _scelto else "normale", Vector2(280, 40))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var scelto: String = id
		b.pressed.connect(func(): _scelto = scelto; _zona = ""; _stanza = ""; _vertice = -1; _disegna())
		_lista.add_child(b)
	if _scelto.is_empty():
		_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Il modulo non ha mappe.", 15, Stile.TENUE, 300)))
		return
	var mappa: Dictionary = mappe[_scelto]
	var schede := HBoxContainer.new()
	schede.add_theme_constant_override("separation", 6)
	_dettaglio.add_child(schede)
	for scheda in [["stanze", "Stanze e muri"], ["zone", "Zone di nebbia"]]:
		var b: Button = Stile.bottone(scheda[1], "primario" if _modo_mappa == scheda[0] else "piatto", Vector2(170, 40))
		var m: String = scheda[0]
		b.pressed.connect(func(): _modo_mappa = m; _disegna())
		schede.add_child(b)
	if _modo_mappa == "stanze":
		_stanze_mappa(mappa)
		return
	var nebbia: Array = mappa.get("nebbia", [])
	_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Trascina sulla mappa per coprire una zona: resta scura (buio) o tagliata via (ritaglio) finché qualcuno non entra in uno dei suoi luoghi. Tocca una zona per modificarla.", 13, Stile.TENUE, 300)))
	var vista := EditorMappa.new()
	vista.immagine = pacchetto.immagine(str(mappa.get("file", "")))
	vista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vista.custom_minimum_size = Vector2(300, 260)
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
	nome.custom_minimum_size = Vector2(140, 40)
	riga.add_child(nome)
	var modo: Button = Stile.bottone("Ritaglio" if zona.get("modo", "buio") == "ritaglio" else "Buio", "normale", Vector2(110, 40))
	modo.pressed.connect(func(): modo.text = "Buio" if modo.text == "Ritaglio" else "Ritaglio")
	riga.add_child(modo)
	var luoghi := LineEdit.new()
	luoghi.text = ", ".join(zona.get("luoghi", []))
	luoghi.placeholder_text = "luoghi che la scoprono"
	luoghi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	luoghi.custom_minimum_size = Vector2(200, 40)
	riga.add_child(luoghi)
	var applica: Button = Stile.bottone("Applica", "primario", Vector2(100, 40))
	applica.pressed.connect(func():
		zona["id"] = nome.text.strip_edges().replace(" ", "_")
		zona["modo"] = "ritaglio" if modo.text == "Ritaglio" else "buio"
		zona["luoghi"] = Array(luoghi.text.split(",", false)).map(func(x): return x.strip_edges()).filter(func(x): return not x.is_empty())
		_zona = zona["id"]
		_segna_modificato()
		_disegna())
	riga.add_child(applica)
	var via: Button = Stile.bottone("Elimina", "piatto", Vector2(100, 40))
	via.pressed.connect(func():
		nebbia.erase(zona)
		_zona = ""
		_segna_modificato()
		_disegna())
	riga.add_child(via)


## Le stanze: ogni stanza resta al buio finche' qualcuno non entra in uno
## dei suoi luoghi. La prima versione la ricava lo strumento stanze.py dalla
## mappa; qui si correggono i muri.
func _stanze_mappa(mappa: Dictionary) -> void:
	var stanze: Array = mappa.get("stanze", [])
	mappa["stanze"] = stanze
	_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Tocca una stanza per sceglierla; trascina i suoi punti per spostare i muri, tocca un + per aggiungere un punto. Trascina sul vuoto per una stanza nuova.", 13, Stile.TENUE, 300)))
	var vista := EditorMappa.new()
	vista.modo = "stanze"
	vista.immagine = pacchetto.immagine(str(mappa.get("file", "")))
	vista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vista.custom_minimum_size = Vector2(300, 260)
	vista.stanze = stanze
	vista.stanza = _stanza
	vista.vertice = _vertice
	for id_luogo in avventura.get("luoghi", {}):
		var dove: Dictionary = avventura["luoghi"][id_luogo].get("mappa", {})
		if dove.has(_scelto):
			vista.luoghi.append({"id": id_luogo, "nome": avventura["luoghi"][id_luogo].get("nome", id_luogo), "pos": Vector2(dove[_scelto][0], dove[_scelto][1])})
	vista.stanza_scelta.connect(func(id): _stanza = id; _vertice = -1; _disegna())
	vista.stanze_cambiate.connect(func(): _vertice = vista.vertice; _segna_modificato())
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
		_segna_modificato()
		_disegna())
	_dettaglio.add_child(vista)
	var st: Dictionary = {}
	for n in stanze:
		if n.get("id", "") == _stanza:
			st = n
	if st.is_empty():
		return
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(riga)
	var nome := LineEdit.new()
	nome.text = str(st.get("id", ""))
	nome.custom_minimum_size = Vector2(150, 40)
	riga.add_child(nome)
	var luoghi := LineEdit.new()
	luoghi.text = ", ".join(st.get("luoghi", []))
	luoghi.placeholder_text = "luoghi che la scoprono"
	luoghi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	luoghi.custom_minimum_size = Vector2(160, 40)
	riga.add_child(luoghi)
	var applica: Button = Stile.bottone("Applica", "primario", Vector2(90, 40))
	applica.pressed.connect(func():
		st["id"] = nome.text.strip_edges().replace(" ", "_")
		st["luoghi"] = Array(luoghi.text.split(",", false)).map(func(x): return x.strip_edges()).filter(func(x): return not x.is_empty())
		_stanza = st["id"]
		_segna_modificato()
		_disegna())
	riga.add_child(applica)
	var togli: Button = Stile.bottone("Togli punto", "normale", Vector2(110, 40))
	togli.disabled = vista.vertice < 0 or st.get("punti", []).size() <= 3
	togli.pressed.connect(func():
		if vista.vertice >= 0 and st["punti"].size() > 3:
			st["punti"].remove_at(vista.vertice)
			_vertice = -1
			_segna_modificato()
			_disegna())
	vista.stanze_cambiate.connect(func(): togli.disabled = vista.vertice < 0 or st.get("punti", []).size() <= 3)
	riga.add_child(togli)
	var via: Button = Stile.bottone("Elimina stanza", "piatto", Vector2(130, 40))
	via.pressed.connect(func():
		stanze.erase(st)
		_stanza = ""
		_segna_modificato()
		_disegna())
	riga.add_child(via)


func _immagini() -> void:
	_lista.visible = true
	var nomi: Array = pacchetto.file.keys()
	nomi.sort()
	_lista.add_child(Stile.etichetta("%d file nello zip" % nomi.size(), 13, Stile.TENUE, 200))
	for nome in nomi:
		var b: Button = Stile.bottone(str(nome).get_file(), "primario" if nome == _scelto else "normale", Vector2(280, 38))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var scelto: String = nome
		b.pressed.connect(func(): _scelto = scelto; _disegna())
		_lista.add_child(b)
	var aggiungi: Button = Stile.bottone("Aggiungi immagini", "normale", Vector2(280, 44))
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
	var sostituisci: Button = Stile.bottone("Sostituisci", "normale", Vector2(140, 44))
	tasti.add_child(sostituisci)
	_ascolta_immagini(sostituisci, _scelto)
	var elimina: Button = Stile.bottone("Elimina", "piatto", Vector2(120, 44))
	elimina.pressed.connect(func(): pacchetto.file.erase(_scelto); _scelto = ""; _segna_modificato(); _disegna())
	tasti.add_child(elimina)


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

func _controllo() -> void:
	var problemi: Array = Partita.controlla(avventura)
	_dettaglio.add_child(Stile.titolo("Riferimenti", 20, Stile.TESTO, 200))
	if problemi.is_empty():
		_dettaglio.add_child(Stile.etichetta("Nessun riferimento rotto: luoghi, indizi, orologi, scontri e finali citati esistono tutti.", 14, Stile.TENUE, 300))
	for i in range(mini(problemi.size(), 8)):
		_dettaglio.add_child(Stile.a_capo(Stile.etichetta(problemi[i], 14, Stile.ACCENTO, 300)))
	if problemi.size() > 8:
		_dettaglio.add_child(Stile.etichetta("E altri %d." % (problemi.size() - 8), 14, Stile.ACCENTO, 300))
	_dettaglio.add_child(Stile.titolo("Partite di prova", 20, Stile.TESTO, 200))
	_dettaglio.add_child(Stile.a_capo(Stile.etichetta("Il gioco fa molte partite con scelte a caso: dice come finiscono, che cosa non si raggiunge mai o quasi mai, dove le partite si fermano. Il rapporto completo si scarica in JSON, da dare a Claude per correggere l'avventura.", 14, Stile.TENUE, 300)))
	var esito: Label = Stile.a_capo(Stile.etichetta("", 14, Stile.TESTO, 300))
	esito.max_lines_visible = 12
	esito.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(tasti)
	var scarica: Button = Stile.bottone("Scarica il rapporto (JSON)", "normale", Vector2(240, 44))
	var copia: Button = Stile.bottone("Copia il rapporto", "piatto", Vector2(170, 44))
	scarica.disabled = _collaudo == null
	copia.disabled = _collaudo == null
	var avvii: Array = []
	for n in [100, 500, 1000]:
		var avvia: Button = Stile.bottone("%d partite" % n, "primario" if n == 500 else "normale", Vector2(130, 44))
		avvii.append(avvia)
		var quante: int = n
		avvia.pressed.connect(func():
			for x in avvii:
				x.disabled = true
			scarica.disabled = true
			copia.disabled = true
			var c := Collaudo.new(avventura, amb)
			var inizio: int = Time.get_ticks_msec()
			for i in range(quante):
				c.gioca(i + 1)
				# Una pausa ogni tanto, perche' la finestra resti viva.
				if Time.get_ticks_msec() - inizio > 120:
					esito.text = "Partita %d di %d" % [i + 1, quante]
					await get_tree().process_frame
					inizio = Time.get_ticks_msec()
					if not is_inside_tree():
						return
			_collaudo = c
			esito.text = _testo_collaudo(c)
			for x in avvii:
				x.disabled = false
			scarica.disabled = false
			copia.disabled = false)
		tasti.add_child(avvia)
	var tasti_rapporto := HBoxContainer.new()
	tasti_rapporto.add_theme_constant_override("separation", 8)
	_dettaglio.add_child(tasti_rapporto)
	scarica.pressed.connect(func():
		var nome: String = "collaudo_%s.json" % pacchetto.id()
		_stato.text = "Rapporto scaricato: %s" % SceltaFile.scarica(JSON.stringify(_collaudo.rapporto(), "\t").to_utf8_buffer(), nome, "application/json"))
	tasti_rapporto.add_child(scarica)
	copia.pressed.connect(func():
		DisplayServer.clipboard_set(JSON.stringify(_collaudo.rapporto(), "\t"))
		_stato.text = "Rapporto copiato: incollalo nella chat con Claude.")
	tasti_rapporto.add_child(copia)
	if _collaudo != null:
		esito.text = _testo_collaudo(_collaudo)
	_dettaglio.add_child(esito)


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
	var id: String = await rete.salva_modulo(byte, pacchetto.scheda())
	if id.is_empty():
		_stato.text = "Non salvato: %s" % rete.ultimo_errore
		return
	modificato = false
	_stato.text = "Salvato nella biblioteca. Le stanze già aperte tengono la versione di prima."


func _esci() -> void:
	if modificato and not _uscire:
		_uscire = true
		_stato.text = "Ci sono modifiche non salvate. Tocca di nuovo Chiudi per uscire senza salvarle."
		return
	chiudi.emit()
