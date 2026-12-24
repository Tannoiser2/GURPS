class_name EditorRegole
extends VBoxContainer
## Condizioni ed effetti dell'avventura da comporre con i pulsanti, senza
## scrivere JSON. Lavora direttamente sui dizionari dell'avventura.

## scritto: vero se si sta solo scrivendo in un campo.
signal cambiato(scritto: bool)

const RIGHE := 6
## [chiave, etichetta, genere del valore, valore iniziale]
const EFFETTI := [
	["testo", "Racconta", "testo", ""], ["indizio", "Trovano l'indizio", "voce", ""], ["documento", "Mostra il documento", "voce", ""],
	["incontra", "Incontrano", "voce:png", ""], ["sposta", "Vanno in", "voce:luogo", ""], ["scontro", "Comincia lo scontro", "voce", ""],
	["finale", "Finisce con", "voce", ""], ["fatto", "Succede (fatto)", "nome:fatto", ""], ["togli_fatto", "Non vale più il fatto", "nome:fatto", ""],
	["oggetto", "Ricevono l'oggetto", "nome:oggetto", ""], ["togli_oggetto", "Perdono l'oggetto", "nome:oggetto", ""],
	["orologio", "Avanza l'orologio", "coppia", ["", 1]], ["azzera_orologio", "Azzera l'orologio", "voce:orologio", ""],
	["danno", "Subiscono danni", "riga", "1D6"], ["sanita", "Paura o Sanità", "riga", "0/1D3"], ["pf", "Recuperano PF", "numero", 2],
	["tempo", "Passano minuti", "numero", 10], ["aspetta_fino", "Si aspetta fino a", "momento", [1, "08:00"]], ["riposo", "Riposano ore", "numero", 8],
	["rinvieni", "Chi è a terra rinviene", "vero", true],
]
const CONDIZIONI := [
	["indizio", "Hanno l'indizio", "voce", ""], ["fatto", "È successo (fatto)", "nome:fatto", ""], ["oggetto", "Hanno l'oggetto", "nome:oggetto", ""],
	["visitato", "Sono stati in", "voce:luogo", ""], ["qualcuno_in", "Qualcuno è in", "luoghi", []], ["tutti_in", "Sono tutti in", "luoghi", []],
	["orologio", "Orologio almeno a", "coppia", ["", 1]], ["ora_tra", "Orario tra", "orari", ["08:00", "20:00"]], ["dopo", "Dopo il giorno e l'ora", "momento", [1, "20:00"]],
	["prima", "Prima del giorno e dell'ora", "momento", [2, "08:00"]], ["giorno", "È il giorno", "numero", 1], ["giorno_almeno", "Dal giorno", "numero", 2],
	["professione", "C'è un personaggio che fa", "riga", ""], ["abilita_almeno", "Qualcuno sa almeno", "abilita", ["", 12]], ["minuti_almeno", "Minuti dall'inizio", "numero", 60],
]
const NOMI_RAMI := {"sempre": "Sempre", "successo": "Se riesce", "fallimento": "Se fallisce", "arduo": "Riesce bene", "estremo": "Riesce benissimo", "disastro": "Disastro", "vittoria": "Se vincono", "sconfitta": "Se perdono", "fuga": "Se fuggono", "effetti": "Succede"}

var ver: Verificatore
var ospite: Control        # l'editor, per aprire le finestre di scelta
## Condizione: dove sta ({dizionario, chiave}); piu' livelli se si aprono i gruppi.
var _pila: Array = []
## Effetti: il dizionario dei rami e i rami possibili.
var _rami: Dictionary = {}
var _nomi_rami: Array = []
var _ramo: String = ""
var _pagina: int = 0


static func condizione(v: Verificatore, editor: Control, dove: Dictionary, chiave: String, titolo: String) -> EditorRegole:
	var e := EditorRegole.new()
	e._base(v, editor)
	e._pila = [{"dove": dove, "chiave": chiave, "titolo": titolo}]
	e._disegna()
	return e


static func effetti(v: Verificatore, editor: Control, rami: Dictionary, nomi: Array, ramo: String = "") -> EditorRegole:
	var e := EditorRegole.new()
	e._base(v, editor)
	e._rami = rami
	e._nomi_rami = nomi
	e._ramo = ramo
	if not nomi.has(ramo):
		e._ramo = nomi[0]
		for n in nomi:
			if not rami.get(n, []).is_empty():
				e._ramo = n
				break
	e._disegna()
	return e


func _base(v: Verificatore, editor: Control) -> void:
	ver = v
	ospite = editor
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 7)


func _disegna() -> void:
	Stile.svuota(self)
	if _pila.is_empty():
		_disegna_effetti()
	else:
		_disegna_condizione()


func _mutato() -> void:
	_riporta()
	cambiato.emit(false)
	_disegna()


func _scritto() -> void:
	_riporta()
	cambiato.emit(true)


## Un gruppo aperto si modifica a parte: qui torna al suo posto nei gruppi
## che lo contengono.
func _riporta() -> void:
	for n in range(_pila.size() - 1, 0, -1):
		_pila[n]["riporta"].call()


# --- Condizioni -----------------------------------------------------------------

func _gruppo() -> Dictionary:
	var c: Variant = _pila[-1]["dove"].get(_pila[-1]["chiave"], {})
	if typeof(c) != TYPE_DICTIONARY or c.is_empty():
		return {"modo": "tutti", "voci": []}
	for m in ["tutti", "uno"]:
		if c.has(m):
			return {"modo": m, "voci": c[m]}
	return {"modo": "tutti", "voci": [c]}


func _scrivi_gruppo(g: Dictionary, posto: Dictionary = {}) -> void:
	if posto.is_empty():
		posto = _pila[-1]
	var dove: Dictionary = posto["dove"]
	var chiave: String = posto["chiave"]
	if g["voci"].is_empty():
		dove.erase(chiave)
	elif g["voci"].size() == 1:
		dove[chiave] = g["voci"][0]
	else:
		dove[chiave] = {g["modo"]: g["voci"]}


func _disegna_condizione() -> void:
	var g: Dictionary = _gruppo()
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 8)
	add_child(testa)
	if _pila.size() > 1 or not _nomi_rami.is_empty():
		var torna: Button = Stile.bottone("Torna", "normale", Vector2(90, 40))
		torna.pressed.connect(func(): _pila.pop_back(); _pagina = 0; _disegna())
		testa.add_child(torna)
	var t: Label = Stile.etichetta(_pila[-1]["titolo"] if not g["voci"].is_empty() else _pila[-1]["titolo"] + ": sempre, senza condizioni.", 14, Stile.TENUE, 120)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.clip_text = true
	testa.add_child(t)
	if g["voci"].size() > 1:
		for m in [["tutti", "Servono tutte"], ["uno", "Ne basta una"]]:
			var b: Button = Stile.bottone(m[1], "primario" if g["modo"] == m[0] else "piatto", Vector2(114, 40))
			var modo: String = m[0]
			b.pressed.connect(func(): g["modo"] = modo; _scrivi_gruppo(g); _mutato())
			testa.add_child(b)
	var voci: Array = g["voci"]
	_sfoglia(voci.size())
	for i in range(_pagina * RIGHE, mini(voci.size(), (_pagina + 1) * RIGHE)):
		_riga_condizione(g, i)
	_piede(voci.size(), "Aggiungi una condizione", func():
		var scelte: Array = CONDIZIONI.map(func(c): return {"id": c[0], "nome": c[1]})
		scelte.append({"id": "_gruppo", "nome": "Un gruppo (una di queste...)"})
		SceltaVoce.apri(ospite, "Quale condizione?", scelte, func(k):
			var nuova: Dictionary = {"uno": []} if k == "_gruppo" else {k: _iniziale(CONDIZIONI, k)}
			voci.append(nuova)
			# Il primo elemento di un gruppo sta da solo: poi diventa un elenco.
			_scrivi_gruppo(g)
			_pagina = (voci.size() - 1) / RIGHE
			_mutato()))


func _riga_condizione(g: Dictionary, i: int) -> void:
	var c: Dictionary = g["voci"][i]
	var negata: bool = c.has("non")
	var dentro: Dictionary = c["non"] if negata else c
	var riga: HBoxContainer = _riga()
	var non: Button = Stile.bottone("Non" if negata else "Sì", "primario" if negata else "piatto", Vector2(48, 40))
	non.tooltip_text = "Tocca per rovesciare la condizione"
	non.pressed.connect(func(): g["voci"][i] = dentro if negata else {"non": c}; _scrivi_gruppo(g); _mutato())
	non.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(non)
	var def: Array = _definizione(CONDIZIONI, dentro)
	if def.is_empty():
		var l: Label = Stile.a_capo(Stile.etichetta(ver.racconta(dentro) if not dentro.is_empty() else "gruppo vuoto", 14, Stile.TESTO, 200))
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		riga.add_child(l)
		if dentro.has("tutti") or dentro.has("uno"):
			var apri: Button = Stile.bottone("Apri", "normale", Vector2(80, 40))
			apri.pressed.connect(func():
				# Il gruppo si modifica da solo, poi torna al suo posto.
				var posto: Dictionary = {"c": dentro}
				var sopra: Dictionary = _pila[-1]
				_pila.append({"dove": posto, "chiave": "c", "titolo": "Gruppo", "riporta": func():
					var nuovo: Dictionary = posto.get("c", {})
					g["voci"][i] = {"non": nuovo} if negata else nuovo
					_scrivi_gruppo(g, sopra)})
				_pagina = 0
				_disegna())
			riga.add_child(apri)
	else:
		var et: Label = Stile.etichetta(def[1], 13, Stile.TENUE, 140)
		riga.add_child(et)
		_valore(riga, dentro, def)
	_togli(riga, func(): g["voci"].remove_at(i); _scrivi_gruppo(g); _mutato())


# --- Effetti ------------------------------------------------------------------------

func _disegna_effetti() -> void:
	if _nomi_rami.size() > 1:
		var testa := HFlowContainer.new()
		testa.add_theme_constant_override("h_separation", 6)
		add_child(testa)
		for r in _nomi_rami:
			var n: int = _rami.get(r, []).size()
			var b: Button = Stile.bottone(NOMI_RAMI.get(r, "Passo %s" % r) + ("" if n == 0 else " (%d)" % n), "primario" if r == _ramo else "piatto", Vector2(0, 40))
			b.clip_text = false
			var ramo: String = r
			b.pressed.connect(func(): _ramo = ramo; _pagina = 0; _disegna())
			testa.add_child(b)
	var elenco: Array = _rami.get(_ramo, [])
	if elenco.is_empty():
		add_child(Stile.a_capo(Stile.etichetta("Qui non succede ancora niente.", 14, Stile.TENUE, 200)))
	_sfoglia(elenco.size())
	for i in range(_pagina * RIGHE, mini(elenco.size(), (_pagina + 1) * RIGHE)):
		_riga_effetto(elenco, i)
	_piede(elenco.size(), "Aggiungi un effetto", func():
		SceltaVoce.apri(ospite, "Che cosa succede?", EFFETTI.map(func(e): return {"id": e[0], "nome": e[1]}), func(k):
			_rami[_ramo] = elenco
			elenco.append({k: _iniziale(EFFETTI, k)})
			_pagina = (elenco.size() - 1) / RIGHE
			_mutato()))


func _riga_effetto(elenco: Array, i: int) -> void:
	var e: Dictionary = elenco[i]
	var riga: HBoxContainer = _riga()
	var def: Array = _definizione(EFFETTI, e)
	var altri: Array = e.keys().filter(func(k): return k != "se" and (def.is_empty() or k != def[0]))
	if def.is_empty():
		var l: Label = Stile.a_capo(Stile.etichetta(JSON.stringify(e), 13, Stile.TESTO, 200))
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		riga.add_child(l)
	else:
		var et: Label = Stile.etichetta(def[1], 13, Stile.TENUE, 116)
		if not altri.is_empty():
			et.text += " *"
			et.tooltip_text = "Ha anche altri dati (%s): sono nella scheda JSON" % ", ".join(altri)
			et.mouse_filter = Control.MOUSE_FILTER_PASS
		riga.add_child(et)
		_valore(riga, e, def)
	var se: Button = Stile.bottone("Se...", "primario" if e.has("se") else "piatto", Vector2(46, 40))
	se.tooltip_text = "Solo se " + ver.racconta(e["se"]) if e.has("se") else "Aggiungi una condizione a questo effetto"
	se.pressed.connect(func(): _pila = [{"dove": e, "chiave": "se", "titolo": "Questo effetto vale solo se"}]; _pagina = 0; _disegna())
	se.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(se)
	var su: Button = Stile.bottone("Su", "piatto", Vector2(40, 40))
	su.disabled = i == 0
	su.pressed.connect(func(): elenco.remove_at(i); elenco.insert(i - 1, e); _pagina = (i - 1) / RIGHE; _mutato())
	su.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	riga.add_child(su)
	_togli(riga, func(): elenco.remove_at(i); _mutato())


# --- Pezzi comuni ---------------------------------------------------------------------

func _riga() -> HBoxContainer:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 6)
	add_child(riga)
	return riga


func _togli(riga: HBoxContainer, fai: Callable) -> void:
	var b: Button = Stile.bottone("Togli", "piatto", Vector2(56, 40))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(fai)
	riga.add_child(b)


func _sfoglia(quante: int) -> void:
	_pagina = clampi(_pagina, 0, maxi(0, ceili(float(quante) / RIGHE) - 1))


func _piede(quante: int, testo: String, aggiungi: Callable) -> void:
	var riga: HBoxContainer = _riga()
	var b: Button = Stile.bottone(testo, "normale", Vector2(210, 42))
	b.pressed.connect(aggiungi)
	riga.add_child(b)
	var pagine: int = ceili(float(quante) / RIGHE)
	if pagine > 1:
		for d in [[-1, "Indietro"], [1, "Avanti"]]:
			var p: Button = Stile.bottone(d[1], "piatto", Vector2(90, 42))
			var passo: int = d[0]
			p.disabled = _pagina + passo < 0 or _pagina + passo >= pagine
			p.pressed.connect(func(): _pagina += passo; _disegna())
			riga.add_child(p)
		riga.add_child(Stile.etichetta("%d di %d" % [_pagina + 1, pagine], 13, Stile.TENUE, 60))


static func _definizione(tabella: Array, v: Dictionary) -> Array:
	for d in tabella:
		if v.has(d[0]):
			return d
	return []


static func _iniziale(tabella: Array, k: String) -> Variant:
	for d in tabella:
		if d[0] == k:
			return d[3].duplicate() if typeof(d[3]) == TYPE_ARRAY else d[3]
	return ""


## Il controllo giusto per il valore v[def[0]].
func _valore(riga: HBoxContainer, v: Dictionary, def: Array) -> void:
	var k: String = def[0]
	var genere: String = def[2]
	var tipo: String = genere.get_slice(":", 1) if genere.contains(":") else k
	match genere.get_slice(":", 0):
		"testo":
			var t := TextEdit.new()
			t.text = str(v[k])
			t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			t.custom_minimum_size = Vector2(130, 62)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.add_theme_font_override("font", Stile.NARRAZIONE)
			t.get_v_scroll_bar().self_modulate = Color(1, 1, 1, 0)
			t.text_changed.connect(func(): v[k] = t.text; _scritto())
			riga.add_child(t)
		"voce":
			_bottone_voce(riga, tipo, str(v[k]) if typeof(v[k]) != TYPE_ARRAY else (str(v[k][0]) if not v[k].is_empty() else ""), func(x): v[k] = x)
		"nome":
			_bottone_voce(riga, tipo, str(v[k]), func(x): v[k] = x)
		"riga":
			_campo(riga, str(v[k]), func(x): v[k] = x)
		"numero":
			_numero(riga, int(v[k]), func(x): v[k] = x)
			_spazio(riga)
		"coppia":
			_bottone_voce(riga, "orologio", str(v[k][0]), func(x): v[k][0] = x)
			_numero(riga, int(v[k][1]), func(x): v[k][1] = x)
		"abilita":
			_bottone_voce(riga, "abilita", str(v[k][0]), func(x): v[k][0] = x)
			_numero(riga, int(v[k][1]), func(x): v[k][1] = x)
		"momento":
			riga.add_child(Stile.etichetta("giorno", 13, Stile.TENUE, 40))
			_numero(riga, int(v[k][0]), func(x): v[k][0] = x)
			riga.add_child(Stile.etichetta("ore", 13, Stile.TENUE, 22))
			_ora(riga, str(v[k][1]), func(x): v[k][1] = x)
			_spazio(riga)
		"orari":
			_ora(riga, str(v[k][0]), func(x): v[k][0] = x)
			riga.add_child(Stile.etichetta("e", 13, Stile.TENUE, 14))
			_ora(riga, str(v[k][1]), func(x): v[k][1] = x)
			_spazio(riga)
		"luoghi":
			var flusso := HFlowContainer.new()
			flusso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			riga.add_child(flusso)
			for l in v[k].slice(0, 6):
				var b: Button = Stile.bottone(str(ver.av.get("luoghi", {}).get(l, {}).get("nome", l)), "normale", Vector2(0, 40))
				b.clip_text = false
				b.tooltip_text = "Tocca per toglierlo"
				var quale: Variant = l
				b.pressed.connect(func(): v[k].erase(quale); _mutato())
				flusso.add_child(b)
			if v[k].size() > 6:
				var altri: Button = Stile.bottone("e altri %d" % (v[k].size() - 6), "normale", Vector2(90, 40))
				altri.pressed.connect(func(): SceltaVoce.apri(ospite, "Quale togliere?", v[k].map(func(l): return {"id": l, "nome": etichetta_voce(ver, "luogo", str(l))}), func(x): v[k].erase(x); _mutato()))
				flusso.add_child(altri)
			var piu: Button = Stile.bottone("Aggiungi un luogo", "piatto", Vector2(150, 40))
			piu.pressed.connect(func(): SceltaVoce.apri(ospite, "Quale luogo?", voci_di(ver, "luogo"), func(x): v[k].append(x); _mutato()))
			flusso.add_child(piu)
		_:
			_spazio(riga)


func _spazio(riga: HBoxContainer) -> void:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga.add_child(s)


func _bottone_voce(riga: HBoxContainer, tipo: String, ora: String, scrivi: Callable) -> void:
	var esiste: bool = tipo in ["fatto", "oggetto", "abilita"] or ver._esiste(tipo, ora)
	var testo: String = etichetta_voce(ver, tipo, ora)
	var b: Button = Stile.bottone("Scegli" if ora.is_empty() else testo + ("" if esiste else " (non esiste)"), "normale" if esiste and not ora.is_empty() else "primario", Vector2(110, 40))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func(): SceltaVoce.apri(ospite, "Scegli", voci_di(ver, tipo), func(x): scrivi.call(str(x)); _mutato(), "Usa questo" if tipo in ["fatto", "oggetto"] else ""))
	riga.add_child(b)


func _campo(riga: HBoxContainer, testo: String, scrivi: Callable, largo: float = 120) -> LineEdit:
	var l := LineEdit.new()
	l.text = testo
	l.custom_minimum_size = Vector2(largo, 40)
	if largo >= 120:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text_changed.connect(func(t): scrivi.call(t); _scritto())
	riga.add_child(l)
	return l


func _numero(riga: HBoxContainer, n: int, scrivi: Callable) -> void:
	_campo(riga, str(n), func(t): if t.is_valid_int(): scrivi.call(int(t)), 48)


## Un'ora si accetta solo intera, "8:30" o "08:30".
func _ora(riga: HBoxContainer, t: String, scrivi: Callable) -> void:
	var buona := RegEx.create_from_string("^([01]?\\d|2[0-3]):[0-5]\\d$")
	_campo(riga, t, func(x): if buona.search(x) != null: scrivi.call(x.lpad(5, "0")), 64)


static func etichetta_voce(v: Verificatore, tipo: String, id: String) -> String:
	if tipo in ["fatto", "oggetto", "abilita"]:
		return id
	if tipo == "finale":
		return id
	var d: Variant = v.av.get(Verificatore.TABELLE.get(tipo, ""), {})
	var voce: Dictionary = d.get(id, {}) if typeof(d) == TYPE_DICTIONARY else {}
	return str(voce.get("nome", voce.get("titolo", id)))


## Le voci fra cui scegliere, in ordine alfabetico.
static func voci_di(v: Verificatore, tipo: String) -> Array:
	var voci: Array = []
	if tipo in ["fatto", "oggetto"]:
		var visti: Dictionary = {}
		_raccogli(v.av, [tipo, "togli_" + tipo], visti)
		if tipo == "oggetto":
			for i in v.av.get("investigatori", []):
				for o in i.get("oggetti", []):
					visti[str(o)] = true
		for x in visti:
			voci.append({"id": x, "nome": x})
	elif tipo == "abilita":
		var tutte: Array = v.amb.abilita_base().keys()
		if str(v.amb.dati.get("sistema", "d100")) == "gurps":
			tutte = ["ST", "DX", "IQ", "HT", "Vol", "Per"] + tutte.filter(func(x): return not x in ["ST", "DX", "IQ", "HT", "Vol", "Per"])
		return tutte.map(func(x): return {"id": x, "nome": x})
	elif tipo == "finale":
		for f in v.av.get("finali", []):
			voci.append({"id": str(f.get("id", "")), "nome": str(f.get("id", "")), "sotto": str(f.get("testo", "")).left(30)})
	else:
		var d: Dictionary = v.av.get(Verificatore.TABELLE.get(tipo, tipo), {})
		for id in d:
			voci.append({"id": id, "nome": etichetta_voce(v, tipo, id)})
	voci.sort_custom(func(a, b): return a["nome"].naturalnocasecmp_to(b["nome"]) < 0)
	return voci


static func _raccogli(nodo: Variant, chiavi: Array, visti: Dictionary) -> void:
	if typeof(nodo) == TYPE_DICTIONARY:
		for k in nodo:
			if k in chiavi and typeof(nodo[k]) == TYPE_STRING:
				visti[nodo[k]] = true
			else:
				_raccogli(nodo[k], chiavi, visti)
	elif typeof(nodo) == TYPE_ARRAY:
		for x in nodo:
			_raccogli(x, chiavi, visti)
