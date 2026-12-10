class_name CreazioneVista
extends Control
## Creazione guidata di un investigatore, in sei passi:
## caratteristiche ed eta', professione, abilita' di professione, interessi
## personali, trascorsi, riepilogo. Tutto in una pagina, senza scorrere.

signal finito(scheda: Dictionary)
signal annulla

const PASSI := [["caratteristiche", "Caratteristiche"], ["professione", "Professione"], ["lavoro", "Abilità"],
	["interessi", "Interessi"], ["trascorsi", "Trascorsi"], ["negozio", "Equipaggiamento"], ["riepilogo", "Riepilogo"]]
const PROFESSIONI_PER_PAGINA := 9
const ABILITA_PER_PAGINA := 24
const CAMPI_TRASCORSI := [["descrizione", "Descrizione"], ["ideologia", "Ideologia e credenze"], ["persone", "Persone importanti"],
	["luoghi", "Luoghi significativi"], ["beni", "Beni preziosi"], ["tratti", "Tratti"], ["residenza", "Residenza"], ["nascita", "Luogo di nascita"]]

var c: Creazione
var amb: Ambientazione
var _passo: int = 0
var _pagina: int = 0
## Il testo per cercare fra le professioni (sono oltre cento).
var _filtro: String = ""
var _campi_tirabili: Dictionary = {}
var _scelta: String = ""
var _stato: Label
var _corpo: VBoxContainer
var _schede: HBoxContainer
var _indietro: Button
var _avanti: Button


func _init(ambientazione: Ambientazione, dadi: Dadi = null) -> void:
	amb = ambientazione
	c = Creazione.new(amb, dadi)
	c.tira_caratteristiche()
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	var fondo := ColorRect.new()
	fondo.color = Stile.FONDO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var tutto := VBoxContainer.new()
	tutto.add_theme_constant_override("separation", 10)
	var bordo: MarginContainer = Stile.margine(tutto, 16)
	bordo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bordo)
	var testa := HBoxContainer.new()
	tutto.add_child(testa)
	var t: Label = Stile.titolo("Nuovo investigatore", 26, Stile.ACCENTO, 260)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(t)
	var esci: Button = Stile.bottone("Annulla", "piatto", Vector2(110, 42))
	esci.pressed.connect(func(): annulla.emit())
	testa.add_child(esci)
	_schede = HBoxContainer.new()
	_schede.add_theme_constant_override("separation", 6)
	tutto.add_child(_schede)
	_corpo = VBoxContainer.new()
	_corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_corpo.add_theme_constant_override("separation", 10)
	tutto.add_child(_corpo)
	var piede := HBoxContainer.new()
	piede.add_theme_constant_override("separation", 10)
	tutto.add_child(piede)
	_indietro = Stile.bottone("Indietro", "normale", Vector2(130, 48))
	_indietro.pressed.connect(func(): _vai(_passo - 1))
	piede.add_child(_indietro)
	_stato = Stile.a_capo(Stile.etichetta("", 14, Stile.ACCENTO, 300))
	_stato.max_lines_visible = 2
	piede.add_child(_stato)
	_avanti = Stile.bottone("Avanti", "primario", Vector2(160, 48))
	_avanti.pressed.connect(_prossimo)
	piede.add_child(_avanti)
	_disegna()


func _vai(passo: int) -> void:
	_passo = clampi(passo, 0, PASSI.size() - 1)
	_pagina = 0
	_disegna()


func _prossimo() -> void:
	if _passo == PASSI.size() - 1:
		if c.mancanze().is_empty():
			finito.emit(Schedario.salva(c.scheda()))
		return
	if _passo == 1 and c.professione.is_empty():
		_stato.text = "Scegli una professione per andare avanti."
		return
	_vai(_passo + 1)


func _disegna() -> void:
	Stile.svuota(_schede)
	for i in range(PASSI.size()):
		var b: Button = Stile.bottone("%d. %s" % [i + 1, PASSI[i][1]], "primario" if i == _passo else "piatto", Vector2(128, 38))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var n: int = i
		b.disabled = i > 1 and c.professione.is_empty()
		b.pressed.connect(func(): _vai(n))
		_schede.add_child(b)
	Stile.svuota(_corpo)
	_stato.text = ""
	_indietro.disabled = _passo == 0
	_avanti.disabled = false
	_avanti.text = "Salva investigatore" if _passo == PASSI.size() - 1 else "Avanti"
	_avanti.custom_minimum_size = Vector2(200 if _passo == PASSI.size() - 1 else 160, 48)
	match PASSI[_passo][0]:
		"caratteristiche":
			_caratteristiche()
		"professione":
			_professione()
		"lavoro":
			_lavoro()
		"interessi":
			_interessi()
		"trascorsi":
			_trascorsi()
		"negozio":
			_negozio()
		"riepilogo":
			_riepilogo()


func _ridisegna_corpo() -> void:
	var stato: String = _stato.text
	_disegna()
	if _stato.text.is_empty():
		_stato.text = stato


# --- Passo 1: caratteristiche ed eta' ----------------------------------------

func _caratteristiche() -> void:
	var metodi := HBoxContainer.new()
	metodi.add_theme_constant_override("separation", 8)
	_corpo.add_child(metodi)
	metodi.add_child(Stile.etichetta("Come le decidi?", 15, Stile.TENUE, 130))
	for m in [["tira", "Tira i dadi"], ["valori", "Valori fissi"], ["punti", "A punti"]]:
		var b: Button = Stile.bottone(m[1], "primario" if c.metodo == m[0] else "normale", Vector2(140, 42))
		var id: String = m[0]
		b.pressed.connect(func():
			_scelta = ""
			match id:
				"tira": c.tira_caratteristiche()
				"valori": c.valori_fissi()
				"punti": c.a_punti()
			_ridisegna_corpo())
		metodi.add_child(b)
	if c.metodo == "tira":
		var ritira: Button = Stile.bottone("Ritira tutto", "piatto", Vector2(130, 42))
		ritira.pressed.connect(func(): _scelta = ""; c.tira_caratteristiche(); _ridisegna_corpo())
		metodi.add_child(ritira)
	var spiega: String = {"tira": "3D6x5 per Forza, Costituzione, Destrezza, Fascino e Potere; (2D6+6)x5 per Taglia, Intelligenza e Istruzione. Tocca due caratteristiche per scambiarle.",
		"valori": "40, 50, 50, 50, 60, 60, 70 e 80 da distribuire: tocca due caratteristiche per scambiarle.",
		"punti": "460 punti da distribuire, da 15 a 90 per caratteristica. Spesi: %d." % c.punti_spesi()}[c.metodo]
	_corpo.add_child(Stile.a_capo(Stile.etichetta(spiega, 14, Stile.TENUE, 300)))
	var griglia := GridContainer.new()
	griglia.columns = 4
	griglia.add_theme_constant_override("h_separation", 10)
	griglia.add_theme_constant_override("v_separation", 10)
	_corpo.add_child(griglia)
	for sigla in c.ordine():
		griglia.add_child(_carta_caratteristica(sigla))
	# Eta'.
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_corpo.add_child(riga)
	riga.add_child(Stile.etichetta("Età", 18, Stile.TESTO, 50))
	for passo in [-10, -1]:
		var b: Button = Stile.bottone(str(passo), "normale", Vector2(54, 42))
		var di: int = passo
		b.pressed.connect(func(): c.imposta_eta(c.eta + di); _ridisegna_corpo())
		riga.add_child(b)
	var anni: Label = Stile.titolo(str(c.eta), 26, Stile.ACCENTO, 60)
	anni.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	riga.add_child(anni)
	for passo in [1, 10]:
		var b: Button = Stile.bottone("+%d" % passo, "normale", Vector2(54, 42))
		var di: int = passo
		b.pressed.connect(func(): c.imposta_eta(c.eta + di); _ridisegna_corpo())
		riga.add_child(b)
	riga.add_child(Stile.a_capo(Stile.etichetta(_testo_eta(), 14, Stile.TENUE, 300)))
	# Derivati.
	var d: Dictionary = c.derivati()
	var derivati := HBoxContainer.new()
	derivati.add_theme_constant_override("separation", 8)
	_corpo.add_child(derivati)
	for voce in [["Punti Ferita", str(d["pf"])], ["Punti Magia", str(d["pm"])], ["Sanità", str(d["san"])], ["Fortuna", str(d["fortuna"])],
			["Movimento", str(d["movimento"])], ["Bonus al danno", d["bonus_danno"]], ["Struttura", str(d["struttura"])]]:
		derivati.add_child(_casella(voce[0], voce[1]))


func _carta_caratteristica(sigla: String) -> Control:
	var scelta: bool = _scelta == sigla
	var p: PanelContainer = Stile.pannello(Stile.ACCENTO.darkened(0.55) if scelta else Stile.SCURO, Stile.ACCENTO if scelta else Stile.BORDO)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	p.add_child(col)
	var n: Label = Stile.etichetta("%s  %s" % [sigla, SchedaVista.NOMI[sigla]], 13, Stile.TENUE, 120)
	col.add_child(n)
	var riga := HBoxContainer.new()
	col.add_child(riga)
	var finale: int = int(c.caratteristiche.get(sigla, 0))
	var v: Label = Stile.titolo(str(finale), 30, Stile.TESTO, 60)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga.add_child(v)
	if finale != int(c.base.get(sigla, 0)):
		riga.add_child(Stile.etichetta("era %d" % int(c.base[sigla]), 12, Stile.ACCENTO, 50))
	var f_eta: Dictionary = c.fascia_eta(c.eta)
	if int(f_eta.get("quanto", 0)) > 0 and f_eta.get("riduci", []).has(sigla) and f_eta.get("riduci", []).size() > 1:
		var togli: Button = Stile.bottone("togli qui per l'età", "piatto", Vector2(150, 30))
		togli.add_theme_font_size_override("font_size", 12)
		togli.pressed.connect(func():
			if not c.riduci_di_piu(sigla):
				_stato.text = "Non si può togliere altro da %s." % sigla
			_ridisegna_corpo())
		col.add_child(togli)
	if c.metodo == "punti":
		var tasti := HBoxContainer.new()
		tasti.add_theme_constant_override("separation", 4)
		col.add_child(tasti)
		for passo in [-5, 5]:
			var b: Button = Stile.bottone("+5" if passo > 0 else "-5", "normale", Vector2(56, 36))
			var di: int = passo
			b.pressed.connect(func():
				if not c.cambia_punti(sigla, di):
					_stato.text = "Ogni caratteristica va da 15 a 90, e in tutto non più di 460 punti."
					return
				_ridisegna_corpo())
			tasti.add_child(b)
	else:
		var tocca := Button.new()
		tocca.flat = true
		tocca.focus_mode = Control.FOCUS_NONE
		tocca.set_anchors_preset(Control.PRESET_FULL_RECT)
		tocca.mouse_filter = Control.MOUSE_FILTER_STOP
		tocca.pressed.connect(func():
			if _scelta.is_empty():
				_scelta = sigla
			elif _scelta == sigla:
				_scelta = ""
			else:
				c.scambia(_scelta, sigla)
				_scelta = ""
			_ridisegna_corpo())
		p.add_child(tocca)
		col.add_child(Stile.etichetta("metà %d, quinto %d" % [finale / 2, finale / 5], 12, Stile.TENUE, 100))
	return p


func _testo_eta() -> String:
	var f: Dictionary = c.fascia_eta(c.eta)
	var parti: Array = []
	if int(f.get("quanto", 0)) > 0:
		var pezzi: Array = []
		for sigla in c.riparto:
			pezzi.append("%s -%d" % [sigla, int(c.riparto[sigla])])
		parti.append("-%d fra %s (%s; tocca \"togli qui\" per spostarli)" % [int(f["quanto"]), " o ".join(f["riduci"]), ", ".join(pezzi)])
	if int(f.get("IST", 0)) != 0:
		parti.append("Istruzione %d" % int(f["IST"]))
	if int(f.get("FAS", 0)) != 0:
		parti.append("Fascino %d" % int(f["FAS"]))
	if int(f.get("MOV", 0)) != 0:
		parti.append("Movimento %d" % int(f["MOV"]))
	var aumenti: int = 0
	for controllo in c.effetti_eta.get("controlli", []):
		aumenti += int(controllo["aumento"])
	if int(f.get("controlli_IST", 0)) > 0:
		var n: int = int(f["controlli_IST"])
		parti.append("%d %s d'esperienza per l'Istruzione (+%d)" % [n, "prova" if n == 1 else "prove", aumenti])
	if f.get("fortuna_doppia", false):
		parti.append("Fortuna tirata due volte, si tiene la migliore")
	return ("Effetti dell'età: " + "; ".join(parti) + ".") if not parti.is_empty() else ""


func _casella(nome: String, valore: String) -> Control:
	var p: PanelContainer = Stile.pannello(Stile.SCURO)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	p.add_child(col)
	var n: Label = Stile.etichetta(nome.to_upper(), 11, Stile.TENUE, 80)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(n)
	var v: Label = Stile.etichetta(valore, 20, Stile.TESTO, 80)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(v)
	return p


# --- Passo 2: professione ----------------------------------------------------

func _professione() -> void:
	var cerca := LineEdit.new()
	cerca.placeholder_text = "Cerca una professione (per esempio: medico, giornalista)"
	cerca.text = _filtro
	cerca.custom_minimum_size = Vector2(300, 44)
	cerca.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cerca.clear_button_enabled = true
	cerca.text_changed.connect(func(t):
		_filtro = t
		_pagina = 0
		_ridisegna_corpo()
		# Il campo si ricrea: torna a scrivere dove si era.
		for figlio in _corpo.get_children():
			if figlio is LineEdit:
				figlio.grab_focus()
				figlio.caret_column = figlio.text.length())
	_corpo.add_child(cerca)
	var nomi: Array = c.professioni().keys().filter(func(n): return _filtro.strip_edges().is_empty() or str(n).to_lower().contains(_filtro.strip_edges().to_lower()))
	nomi.sort()
	if nomi.is_empty():
		_corpo.add_child(Stile.etichetta("Nessuna professione con questo nome.", 15, Stile.TENUE, 300))
		return
	var pagine: int = ceili(float(nomi.size()) / PROFESSIONI_PER_PAGINA)
	_pagina = clampi(_pagina, 0, pagine - 1)
	var griglia := GridContainer.new()
	griglia.columns = 3
	griglia.add_theme_constant_override("h_separation", 10)
	griglia.add_theme_constant_override("v_separation", 10)
	griglia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_corpo.add_child(griglia)
	for i in range(_pagina * PROFESSIONI_PER_PAGINA, mini(nomi.size(), (_pagina + 1) * PROFESSIONI_PER_PAGINA)):
		griglia.add_child(_carta_professione(nomi[i]))
	_corpo.add_child(_sfoglia(pagine, "%d professioni. Punti calcolati sulle tue caratteristiche." % nomi.size()))


func _carta_professione(nome: String) -> Control:
	var dati: Dictionary = c.professioni()[nome]
	var scelta: bool = c.professione == nome
	var p: PanelContainer = Stile.pannello(Stile.ACCENTO.darkened(0.6) if scelta else Stile.SCURO, Stile.ACCENTO if scelta else Stile.BORDO)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	p.add_child(col)
	var riga := HBoxContainer.new()
	col.add_child(riga)
	var n: Label = Stile.titolo(nome, 18, Stile.ACCENTO if scelta else Stile.TESTO, 150)
	n.clip_text = true
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga.add_child(n)
	riga.add_child(Stile.etichetta("%d punti" % c.punti_di(nome), 13, Stile.ACCENTO, 70))
	var formula: String = " + ".join(dati["punti"].map(func(t): return str(t).replace("|", " o ").replace("*", " x")))
	col.add_child(Stile.etichetta("%s, Credito %d-%d" % [formula, dati["credito"][0], dati["credito"][1]], 12, Stile.TENUE, 150))
	var abilita: Array = []
	for posto in dati["abilita"]:
		abilita.append(posto if typeof(posto) == TYPE_STRING else str(posto.get("nome", "a scelta")))
	var testo: Label = Stile.a_capo(Stile.etichetta(", ".join(abilita), 12, Stile.TESTO, 150))
	testo.max_lines_visible = 3
	testo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(testo)
	var tocca := Button.new()
	tocca.flat = true
	tocca.focus_mode = Control.FOCUS_NONE
	tocca.pressed.connect(func():
		if c.professione != nome:
			c.scegli_professione(nome)
			c.punti_interesse = {}
		_ridisegna_corpo())
	p.add_child(tocca)
	return p


func _sfoglia(pagine: int, nota: String) -> Control:
	var piede := HBoxContainer.new()
	piede.add_theme_constant_override("separation", 8)
	var n: Label = Stile.etichetta(nota, 13, Stile.TENUE, 200)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piede.add_child(n)
	if pagine > 1:
		var prima: Button = Stile.bottone("Pagina prima", "piatto", Vector2(130, 38))
		prima.disabled = _pagina == 0
		prima.pressed.connect(func(): _pagina -= 1; _ridisegna_corpo())
		piede.add_child(prima)
		piede.add_child(Stile.etichetta("%d di %d" % [_pagina + 1, pagine], 13, Stile.TENUE, 60))
		var dopo: Button = Stile.bottone("Pagina dopo", "piatto", Vector2(130, 38))
		dopo.disabled = _pagina >= pagine - 1
		dopo.pressed.connect(func(): _pagina += 1; _ridisegna_corpo())
		piede.add_child(dopo)
	return piede


# --- Passo 3: abilita' di professione ----------------------------------------

func _lavoro() -> void:
	var resto: int = c.totale_professione() - c.spesi(c.punti_professione)
	_corpo.add_child(Stile.a_capo(Stile.etichetta("%s: %d punti da distribuire fra le abilità di professione, Valore di Credito compreso (fra %d e %d). Restano %d punti." % [
		c.professione, c.totale_professione(), c.professioni()[c.professione]["credito"][0], c.professioni()[c.professione]["credito"][1], resto], 15, Stile.TESTO, 300)))
	_corpo.add_child(_tasti_caso(func(): c.distribuisci_professione(), func(): c.punti_professione = {"Valore di Credito": int(c.professioni()[c.professione].get("credito", [0, 99])[0])}))
	var posti: Array = c.professioni()[c.professione]["abilita"]
	var colonne := HBoxContainer.new()
	colonne.add_theme_constant_override("separation", 20)
	colonne.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_corpo.add_child(colonne)
	var sinistra := VBoxContainer.new()
	sinistra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sinistra.add_theme_constant_override("separation", 4)
	colonne.add_child(sinistra)
	var destra := VBoxContainer.new()
	destra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	destra.add_theme_constant_override("separation", 4)
	colonne.add_child(destra)
	var righe: Array = []
	for i in range(posti.size()):
		for j in range(c.scelte[i].size()):
			righe.append([i, j])
	var meta: int = ceili(float(righe.size() + 1) / 2.0)
	for k in range(righe.size()):
		var i: int = righe[k][0]
		var j: int = righe[k][1]
		(sinistra if k < meta else destra).add_child(_riga_posto(posti[i], i, j))
	(sinistra if righe.size() < meta else destra).add_child(_riga_punti("Valore di Credito", false, null))


func _riga_posto(posto: Variant, i: int, j: int) -> Control:
	var abilita: String = c.scelte[i][j]
	if typeof(posto) == TYPE_STRING:
		return _riga_punti(abilita, false, null)
	var scegli := OptionButton.new()
	scegli.custom_minimum_size = Vector2(200, 40)
	scegli.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scegli.clip_text = true
	scegli.fit_to_longest_item = false
	scegli.add_theme_font_size_override("font_size", 14)
	var opzioni: Array = c.opzioni_posto(posto)
	if abilita.is_empty():
		scegli.add_item("Scegli: %s" % str(posto.get("nome", "")))
		scegli.set_item_disabled(0, true)
		scegli.select(0)
	for o in opzioni:
		scegli.add_item(o)
		if o == abilita:
			scegli.select(scegli.item_count - 1)
	scegli.item_selected.connect(func(indice: int):
		var nuova: String = scegli.get_item_text(indice)
		if c.abilita_professione().has(nuova) and nuova != abilita:
			_stato.text = "%s è già fra le abilità di professione: scegline un'altra." % nuova
			_ridisegna_corpo()
			return
		c.imposta_scelta(i, j, nuova)
		_ridisegna_corpo())
	return _riga_punti(abilita, false, scegli)


## Una riga con il nome (o la tendina di scelta), il valore e i tasti dei punti.
func _riga_punti(abilita: String, interesse: bool, intestazione: Control) -> Control:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 4)
	if intestazione != null:
		riga.add_child(intestazione)
	else:
		var n: Label = Stile.etichetta(abilita, 15, Stile.TESTO, 160)
		n.clip_text = true
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga.add_child(n)
	if abilita.is_empty():
		return riga
	var punti: Dictionary = c.punti_interesse if interesse else c.punti_professione
	var aggiunti: int = int(punti.get(abilita, 0))
	var v: Label = Stile.etichetta("%d" % c.valore(abilita), 17, Stile.ACCENTO if aggiunti > 0 else Stile.TENUE, 36)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	riga.add_child(v)
	for passo in [-5, -1, 1, 5]:
		var b: Button = Stile.bottone(("+%d" if passo > 0 else "%d") % passo, "piatto", Vector2(44, 38))
		var di: int = passo
		b.pressed.connect(func():
			if c.assegna(abilita, di, interesse) == 0:
				_stato.text = "Limite raggiunto: niente punti da spostare, massimo 99, o Valore di Credito fuori dalla professione."
			_ridisegna_corpo())
		riga.add_child(b)
	return riga


## Per chi non vuole fare i conti: i punti si distribuiscono da soli, e si
## possono ritoccare a mano o ridistribuire quante volte si vuole.
func _tasti_caso(distribuisci: Callable, azzera: Callable) -> Control:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 10)
	var caso: Button = Stile.bottone("Distribuisci a caso", "normale", Vector2(200, 40))
	caso.pressed.connect(func():
		distribuisci.call()
		_ridisegna_corpo()
		_stato.text = "Punti distribuiti a caso: puoi ritoccarli a mano, o ridistribuirli.")
	riga.add_child(caso)
	var via: Button = Stile.bottone("Azzera", "piatto", Vector2(120, 40))
	via.pressed.connect(func():
		azzera.call()
		_ridisegna_corpo())
	riga.add_child(via)
	return riga


# --- Passo 4: interessi personali --------------------------------------------

func _interessi() -> void:
	var resto: int = c.totale_interesse() - c.spesi(c.punti_interesse)
	_corpo.add_child(Stile.a_capo(Stile.etichetta("Intelligenza x2 = %d punti per qualsiasi abilità (non i Miti di Cthulhu). Restano %d punti." % [c.totale_interesse(), resto], 15, Stile.TESTO, 300)))
	_corpo.add_child(_tasti_caso(func(): c.distribuisci_interessi(), func(): c.punti_interesse = {}))
	var nomi: Array = c.tutte_le_abilita().filter(func(a): return a != "Miti di Cthulhu")
	var pagine: int = ceili(float(nomi.size()) / ABILITA_PER_PAGINA)
	_pagina = clampi(_pagina, 0, pagine - 1)
	var griglia := GridContainer.new()
	griglia.columns = 2
	griglia.add_theme_constant_override("h_separation", 24)
	griglia.add_theme_constant_override("v_separation", 2)
	griglia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_corpo.add_child(griglia)
	for i in range(_pagina * ABILITA_PER_PAGINA, mini(nomi.size(), (_pagina + 1) * ABILITA_PER_PAGINA)):
		var r: Control = _riga_punti(nomi[i], true, null)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		griglia.add_child(r)
	_corpo.add_child(_sfoglia(pagine, "In giallo le abilità a cui hai dato punti."))


# --- Passo 5: trascorsi --------------------------------------------------------

func _trascorsi() -> void:
	_campi_tirabili = {}
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 10)
	_corpo.add_child(riga)
	riga.add_child(Stile.etichetta("Nome", 15, Stile.TENUE, 120))
	var nome := LineEdit.new()
	nome.text = c.nome
	nome.placeholder_text = "Nome e cognome"
	nome.custom_minimum_size = Vector2(300, 44)
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nome.add_theme_font_size_override("font_size", 18)
	nome.text_changed.connect(func(t): c.nome = t)
	riga.add_child(nome)
	# La connessione chiave: il trascorso che piu' lo tiene a galla (pagina 45).
	riga.add_child(Stile.etichetta("Connessione chiave", 15, Stile.TENUE, 150))
	var chiave_scelta := OptionButton.new()
	chiave_scelta.custom_minimum_size = Vector2(230, 44)
	chiave_scelta.focus_mode = Control.FOCUS_NONE
	if str(c.trascorsi.get("chiave", "")).is_empty():
		c.trascorsi["chiave"] = "persone"
	for k in range(Sviluppo.SOSTEGNI.size()):
		chiave_scelta.add_item(Sviluppo.SOSTEGNI[k][1])
		chiave_scelta.set_item_metadata(k, Sviluppo.SOSTEGNI[k][0])
		if Sviluppo.SOSTEGNI[k][0] == c.trascorsi["chiave"]:
			chiave_scelta.select(k)
	chiave_scelta.item_selected.connect(func(k): c.trascorsi["chiave"] = chiave_scelta.get_item_metadata(k))
	riga.add_child(chiave_scelta)
	# La pedina sulla mappa: proposta dalla professione, si sfoglia.
	if c.pedina.is_empty():
		c.pedina = Pedine.nome_per(c.professione)
	var riga_pedina := HBoxContainer.new()
	riga_pedina.add_theme_constant_override("separation", 10)
	_corpo.add_child(riga_pedina)
	riga_pedina.add_child(Stile.etichetta("Pedina", 15, Stile.TENUE, 120))
	var figura := TextureRect.new()
	figura.custom_minimum_size = Vector2(64, 64)
	figura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figura.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	figura.texture = Pedine.immagine(c.pedina) if not c.pedina.is_empty() else null
	var sfoglia := func(verso: int):
		var tutte: Array = Pedine.TUTTE
		c.pedina = tutte[(tutte.find(c.pedina) + verso + tutte.size()) % tutte.size()]
		figura.texture = Pedine.immagine(c.pedina)
	var prima: Button = Stile.bottone("Prima", "piatto", Vector2(100, 44))
	prima.pressed.connect(func(): sfoglia.call(-1))
	var dopo: Button = Stile.bottone("Dopo", "piatto", Vector2(100, 44))
	dopo.pressed.connect(func(): sfoglia.call(1))
	riga_pedina.add_child(prima)
	riga_pedina.add_child(figura)
	riga_pedina.add_child(dopo)
	riga_pedina.add_child(Stile.a_capo(Stile.etichetta("Come appare sulla mappa.", 13, Stile.TENUE, 200)))
	var griglia := GridContainer.new()
	griglia.columns = 2
	griglia.add_theme_constant_override("h_separation", 16)
	griglia.add_theme_constant_override("v_separation", 6)
	_corpo.add_child(griglia)
	for voce in CAMPI_TRASCORSI:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(Stile.etichetta(voce[1].to_upper(), 11, Stile.TENUE, 200))
		var campo := LineEdit.new()
		campo.text = str(c.trascorsi.get(voce[0], ""))
		campo.custom_minimum_size = Vector2(200, 40)
		campo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var chiave: String = voce[0]
		campo.text_changed.connect(func(t): c.trascorsi[chiave] = t)
		var riga_campo := HBoxContainer.new()
		riga_campo.add_theme_constant_override("separation", 6)
		riga_campo.add_child(campo)
		# Le voci con una tabella nel manuale si possono tirare (1D10).
		if not c.tira_trascorso(chiave).is_empty():
			var tira: Button = Stile.bottone("Tira", "piatto", Vector2(64, 40))
			tira.pressed.connect(func():
				campo.text = c.tira_trascorso(chiave)
				c.trascorsi[chiave] = campo.text)
			riga_campo.add_child(tira)
			_campi_tirabili[chiave] = campo
		col.add_child(riga_campo)
		griglia.add_child(col)
	var tutti: Button = Stile.bottone("Tira a caso i trascorsi ancora vuoti", "normale", Vector2(340, 44))
	tutti.pressed.connect(func():
		for k in _campi_tirabili:
			var cc: LineEdit = _campi_tirabili[k]
			if cc.text.strip_edges().is_empty():
				cc.text = c.tira_trascorso(k)
				c.trascorsi[k] = cc.text)
	_corpo.add_child(tutti)
	_corpo.add_child(Stile.a_capo(Stile.etichetta("Il tiro dà uno spunto dalle tabelle del manuale: correggilo e rendilo personale, per esempio dando un nome alle persone e ai luoghi.", 13, Stile.TENUE, 300)))


# --- Passo 6: equipaggiamento ---------------------------------------------------

var _categoria: String = "Luce"


## Il negozio d'epoca: prezzi anni '20 del Manuale dell'Investigatore, pagati
## con i contanti del Valore di Credito. Si puo' anche scrivere a mano.
func _negozio() -> void:
	var voci: Array = amb.dati.get("negozio", [])
	var categorie: Array = []
	for v in voci:
		if not categorie.has(v["categoria"]):
			categorie.append(v["categoria"])
	var cassa: Dictionary = c.denaro()
	_corpo.add_child(Stile.a_capo(Stile.etichetta("Hai %s dollari in contanti (tenore di vita %s): restano %s. Tocca un oggetto per comprarlo, toccalo di nuovo nell'elenco qui sotto per renderlo." % [
		SchedaVista._soldi(cassa.get("contanti", 0)), str(cassa.get("tenore", "")).to_lower(), SchedaVista._soldi(c.contanti_rimasti())], 15, Stile.TESTO, 300)))
	var schede := HBoxContainer.new()
	schede.add_theme_constant_override("separation", 6)
	_corpo.add_child(schede)
	for cat in categorie:
		var b: Button = Stile.bottone(cat, "primario" if cat == _categoria else "piatto", Vector2(110, 40))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nome_cat: String = cat
		b.pressed.connect(func():
			_categoria = nome_cat
			_ridisegna_corpo())
		schede.add_child(b)
	var griglia := GridContainer.new()
	griglia.columns = 4
	griglia.add_theme_constant_override("h_separation", 8)
	griglia.add_theme_constant_override("v_separation", 8)
	_corpo.add_child(griglia)
	for v in voci:
		if v["categoria"] != _categoria:
			continue
		var b: Button = Stile.bottone("%s\n%s $" % [v["nome"], SchedaVista._soldi(v["prezzo"])], "normale", Vector2(200, 54))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = float(v["prezzo"]) > c.contanti_rimasti() + 0.001
		var voce: Dictionary = v
		b.pressed.connect(func():
			if c.compra(voce):
				_ridisegna_corpo())
		griglia.add_child(b)
	_corpo.add_child(Stile.intestazione("CON SÉ", 13, Stile.TENUE, 200))
	var portati := HFlowContainer.new()
	portati.add_theme_constant_override("h_separation", 6)
	portati.add_theme_constant_override("v_separation", 6)
	_corpo.add_child(portati)
	for o in c.oggetti:
		var b: Button = Stile.bottone(str(o), "piatto", Vector2(24 + str(o).length() * 9, 36))
		b.clip_text = false
		b.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		var nome_o: String = str(o)
		b.pressed.connect(func():
			c.restituisci(nome_o)
			_ridisegna_corpo())
		portati.add_child(b)
	var ogg := VBoxContainer.new()
	_corpo.add_child(ogg)
	ogg.add_child(Stile.etichetta("OPPURE SCRIVILO A MANO (separato da virgole)", 11, Stile.TENUE, 200))
	var oggetti := LineEdit.new()
	oggetti.text = ", ".join(c.oggetti)
	oggetti.placeholder_text = "Torcia elettrica, Taccuino, Revolver .38"
	oggetti.custom_minimum_size = Vector2(300, 40)
	oggetti.text_changed.connect(func(t):
		c.oggetti = Array(t.split(",", false)).map(func(x): return x.strip_edges()).filter(func(x): return not x.is_empty()))
	ogg.add_child(oggetti)
	var soldi: Dictionary = c.denaro()
	_corpo.add_child(Stile.a_capo(Stile.etichetta("Con Valore di Credito %d il tenore di vita è %s: %s dollari in contanti, %s in beni, spese quotidiane fino a %s dollari." % [
		c.valore("Valore di Credito"), str(soldi.get("tenore", "")).to_lower(), SchedaVista._soldi(soldi.get("contanti", 0)), SchedaVista._soldi(soldi.get("beni", 0)), SchedaVista._soldi(soldi.get("spese", 0))], 14, Stile.TENUE, 300)))

# --- Passo 7: riepilogo ---------------------------------------------------------

func _riepilogo() -> void:
	var dati: Dictionary = c.scheda()
	if str(dati["nome"]).is_empty():
		dati["nome"] = "Senza nome"
	var inv: Investigatore = Investigatore.crea(dati, amb)
	inv.fortuna = int(dati["fortuna"])
	# La scheda intera e' piu' alta dello spazio: si rimpicciolisce per stare
	# sopra i tasti, che restano sempre visibili (Salva compreso).
	var cornice := Control.new()
	cornice.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cornice.clip_contents = true
	_corpo.add_child(cornice)
	var scheda := SchedaVista.new(inv, amb)
	cornice.add_child(scheda)
	var adatta := func():
		var serve: Vector2 = scheda.get_combined_minimum_size()
		if cornice.size.x <= 0 or cornice.size.y <= 0 or serve.y <= 0:
			return
		var k: float = minf(1.0, cornice.size.y / serve.y)
		scheda.scale = Vector2(k, k)
		scheda.size = Vector2(cornice.size.x / k, serve.y)
		scheda.position = Vector2.ZERO
		scheda.propagate_call("queue_redraw")
	cornice.resized.connect(adatta)
	adatta.call_deferred()
	var mancano: Array = c.mancanze()
	_avanti.disabled = not mancano.is_empty()
	_stato.text = " ".join(mancano) if not mancano.is_empty() else "Tutto pronto: salva l'investigatore."
