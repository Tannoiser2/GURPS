class_name CreazioneGurpsVista
extends Control
## Creazione di un personaggio GURPS a punti, in cinque passi: modello e
## budget, attributi, vantaggi e svantaggi, abilita', nome e riepilogo.
## Tutto in una pagina, senza scorrere: gli elenchi lunghi vanno a pagine.

signal finito(scheda: Dictionary)
signal annulla

const PASSI := [["base", "Modello e punti"], ["attributi", "Attributi"], ["tratti", "Vantaggi e svantaggi"], ["abilita", "Abilità"], ["riepilogo", "Nome e riepilogo"]]
const BUDGET := [[75, "Gente comune"], [100, "Esperti"], [150, "Eroi"], [250, "Leggende"]]
## Altezza di una riga di tratti e di abilita', e larghezza minima di una colonna.
const RIGA_TRATTO := 30
const RIGA_ABILITA := 30
const COLONNA_TRATTO := 300
const COLONNA_ABILITA := 250

var c: GurpsCreazione
var amb: Ambientazione
var _passo: int = 0
var _pagina: int = 0
var _tipo_tratti: String = "vantaggio"
var _solo_scelte: bool = false
var _corpo: VBoxContainer
var _schede: HBoxContainer
var _stato: Label
var _punti: Label
var _indietro: Button
var _avanti: Button


func _init(ambientazione: Ambientazione, _dadi: Dadi = null, scheda: Dictionary = {}) -> void:
	amb = ambientazione
	c = GurpsCreazione.new(amb)
	if scheda.is_empty():
		c.applica_modello("Investigatore")
	else:
		c.carica(scheda)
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
	testa.add_theme_constant_override("separation", 12)
	tutto.add_child(testa)
	var t: Label = Stile.titolo("Nuovo personaggio", 26, Stile.ACCENTO, 240)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(t)
	_punti = Stile.titolo("", 20, Stile.TESTO, 220)
	_punti.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	testa.add_child(_punti)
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
	_stato.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stato.max_lines_visible = 2
	piede.add_child(_stato)
	_avanti = Stile.bottone("Avanti", "primario", Vector2(160, 48))
	_avanti.pressed.connect(_prossimo)
	piede.add_child(_avanti)
	_disegna()
	# Colonne e righe dipendono dalla finestra: si ridisegna se cambia.
	get_viewport().size_changed.connect(_disegna)


## Quante colonne e righe di voci stanno nella finestra, sotto testata,
## schede, riga dei comandi, sfoglia pagine e piede.
func _griglia_per(larghezza_colonna: int, altezza_riga: int, separazione: int) -> Vector2i:
	var area: Vector2 = get_viewport_rect().size
	var colonne: int = clampi(int((area.x - 32) / larghezza_colonna), 2, 6)
	var righe: int = maxi(4, int((area.y - 300) / (altezza_riga + separazione)))
	return Vector2i(colonne, righe)


func _vai(passo: int) -> void:
	_passo = clampi(passo, 0, PASSI.size() - 1)
	_pagina = 0
	_disegna()


func _prossimo() -> void:
	if _passo == PASSI.size() - 1:
		if c.mancanze().is_empty():
			finito.emit(Schedario.salva(c.scheda()))
		return
	_vai(_passo + 1)


func _disegna() -> void:
	Stile.svuota(_schede)
	for i in range(PASSI.size()):
		var b: Button = Stile.bottone("%d. %s" % [i + 1, PASSI[i][1]], "primario" if i == _passo else "piatto", Vector2(150, 38))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var n: int = i
		b.pressed.connect(func(): _vai(n))
		_schede.add_child(b)
	Stile.svuota(_corpo)
	_stato.text = ""
	_indietro.disabled = _passo == 0
	_avanti.disabled = false
	_avanti.text = "Salva personaggio" if _passo == PASSI.size() - 1 else "Avanti"
	_avanti.custom_minimum_size = Vector2(200 if _passo == PASSI.size() - 1 else 160, 48)
	_aggiorna_punti()
	match PASSI[_passo][0]:
		"base": _base()
		"attributi": _attributi()
		"tratti": _tratti()
		"abilita": _abilita()
		"riepilogo": _riepilogo()


func _aggiorna_punti() -> void:
	var r: int = c.restano()
	_punti.text = "Punti: %d su %d" % [c.spesi(), c.budget]
	_punti.add_theme_color_override("font_color", Stile.FALLITO if r < 0 else Stile.TESTO)


# --- Passo 1: modello e budget -------------------------------------------------

func _base() -> void:
	_corpo.add_child(Stile.a_capo(Stile.etichetta("Quanti punti personaggio? Più punti, personaggi più capaci. Poi scegli un modello di partenza: riempie attributi, abilità, vantaggi e svantaggi, e puoi cambiare tutto nei passi successivi.", 15, Stile.TENUE, 300)))
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_corpo.add_child(riga)
	for b in BUDGET:
		var bt: Button = Stile.bottone("%d punti\n%s" % [b[0], b[1]], "primario" if c.budget == b[0] else "normale", Vector2(150, 64))
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var quanti: int = b[0]
		bt.pressed.connect(func(): c.budget = quanti; _disegna())
		riga.add_child(bt)
	var griglia := GridContainer.new()
	griglia.columns = 3
	griglia.add_theme_constant_override("h_separation", 10)
	griglia.add_theme_constant_override("v_separation", 10)
	_corpo.add_child(griglia)
	for nome_modello in GurpsCreazione.MODELLI:
		var m: Dictionary = GurpsCreazione.MODELLI[nome_modello]
		var att: Dictionary = m["attributi"]
		var testo: String = "%s\nST %d  DX %d  IQ %d  HT %d\n%s" % [nome_modello, att["ST"], att["DX"], att["IQ"], att["HT"], ", ".join(m["abilita"].keys().slice(0, 3))]
		var bt: Button = Stile.bottone(testo, "primario" if c.modello == nome_modello else "normale", Vector2(240, 96))
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bt.clip_text = false
		var n: String = nome_modello
		bt.pressed.connect(func(): c.applica_modello(n); _disegna())
		griglia.add_child(bt)


# --- Passo 2: attributi e secondarie ------------------------------------------

func _attributi() -> void:
	_corpo.add_child(Stile.a_capo(Stile.etichetta("ST e HT costano 10 punti per livello, DX e IQ 20. 10 è la media umana; in creazione da 7 a 16. Le caratteristiche secondarie si comprano a parte.", 15, Stile.TENUE, 300)))
	var griglia := GridContainer.new()
	griglia.columns = 2
	griglia.add_theme_constant_override("h_separation", 16)
	griglia.add_theme_constant_override("v_separation", 8)
	_corpo.add_child(griglia)
	var voci: Array = [["ST", "Forza", "Danno, PF, carico"], ["DX", "Destrezza", "Combattimento, agilità"], ["IQ", "Intelligenza", "Conoscenze, Volontà, Percezione"],
		["HT", "Salute", "Resistenza, PA, Velocità"], ["PF", "Punti Ferita in più", "2 punti l'uno"], ["Vol", "Volontà in più", "5 punti l'una: regge la paura"],
		["Per", "Percezione in più", "5 punti l'una"], ["PA", "Punti Affaticamento in più", "3 punti l'uno"], ["Movimento", "Movimento in più", "5 punti l'uno"]]
	for v in voci:
		griglia.add_child(_riga_valore(v[0], v[1], v[2]))
	var der := HBoxContainer.new()
	der.add_theme_constant_override("separation", 8)
	_corpo.add_child(der)
	for voce in [["PF", str(c.pf())], ["PA", str(c.pa())], ["Volontà", str(c.attributo("Vol"))], ["Percezione", str(c.attributo("Per"))],
			["Velocità", str(c.velocita())], ["Movimento", str(c.movimento())], ["Schivata", str(c.schivata())]]:
		der.add_child(_casella(voce[0], voce[1]))


func _riga_valore(sigla: String, nome_v: String, nota: String) -> Control:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 6)
	riga.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var testi := VBoxContainer.new()
	testi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testi.add_child(Stile.etichetta(nome_v, 16, Stile.TESTO, 150))
	testi.add_child(Stile.etichetta(nota, 12, Stile.TENUE, 150))
	riga.add_child(testi)
	var meno: Button = Stile.bottone("-", "normale", Vector2(44, 40))
	meno.pressed.connect(func(): c.cambia(sigla, -1); _disegna())
	riga.add_child(meno)
	var valore: int = int(c.attributi[sigla]) if c.attributi.has(sigla) else int(c.extra[sigla])
	var v: Label = Stile.titolo(("%+d" % valore) if not c.attributi.has(sigla) else str(valore), 22, Stile.ACCENTO, 48)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	riga.add_child(v)
	var piu: Button = Stile.bottone("+", "normale", Vector2(44, 40))
	piu.pressed.connect(func(): c.cambia(sigla, 1); _disegna())
	riga.add_child(piu)
	return riga


func _casella(titolo: String, valore: String) -> Control:
	var p: PanelContainer = Stile.pannello(Stile.SCURO)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	p.add_child(v)
	var t: Label = Stile.etichetta(titolo, 12, Stile.TENUE, 70)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var n: Label = Stile.titolo(valore, 20, Stile.ACCENTO, 70)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	return p


# --- Passo 3: vantaggi e svantaggi --------------------------------------------

func _tratti() -> void:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_corpo.add_child(riga)
	for tipo in [["vantaggio", "Vantaggi (%d punti)" % c.costo_vantaggi()], ["svantaggio", "Svantaggi (%d punti, al massimo -50)" % c.costo_svantaggi()]]:
		var b: Button = Stile.bottone(tipo[1], "primario" if _tipo_tratti == tipo[0] else "normale", Vector2(240, 42))
		b.clip_text = false
		var t: String = tipo[0]
		b.pressed.connect(func(): _tipo_tratti = t; _pagina = 0; _disegna())
		riga.add_child(b)
	var catalogo: Dictionary = c.catalogo()
	var elenco: Array = catalogo.keys().filter(func(k): return str(catalogo[k].get("tipo", "")) == _tipo_tratti)
	elenco.sort()
	var g: Vector2i = _griglia_per(COLONNA_TRATTO, RIGA_TRATTO, 4)
	var per_pagina: int = g.x * g.y
	var pagine: int = maxi(1, ceili(float(elenco.size()) / per_pagina))
	_pagina = clampi(_pagina, 0, pagine - 1)
	var griglia := GridContainer.new()
	griglia.columns = g.x
	griglia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	griglia.add_theme_constant_override("h_separation", 6)
	griglia.add_theme_constant_override("v_separation", 4)
	_corpo.add_child(griglia)
	# In colonna: si legge dall'alto in basso, poi la colonna dopo.
	var pagina: Array = elenco.slice(_pagina * per_pagina, (_pagina + 1) * per_pagina)
	var righe: int = ceili(float(pagina.size()) / g.x)
	var ordinate: Array = []
	for r in range(righe):
		for k in range(g.x):
			var i: int = k * righe + r
			ordinate.append(pagina[i] if i < pagina.size() else "")
	for n in ordinate:
		if n == "":
			griglia.add_child(Control.new())
			continue
		var preso: bool = c.vantaggi.has(n) or c.svantaggi.has(n)
		var voce: Dictionary = catalogo[n]
		var b: Button = Stile.bottone("%s (%d)  %s" % [n, int(voce.get("punti", 0)), str(voce.get("note", ""))], "primario" if preso else "normale", Vector2(COLONNA_TRATTO - 10, RIGA_TRATTO))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.tooltip_text = str(voce.get("note", ""))
		_compatto(b, 12, 8)
		var nome_t: String = n
		b.pressed.connect(func(): c.scambia_tratto(nome_t); _disegna())
		griglia.add_child(b)
	_corpo.add_child(_sfoglia(pagine))


## Nomi lunghi accorciati per stare in colonna (il nome intero resta nel suggerimento).
const ABBREVIAZIONI := [["(Fucile a pompa)", "(Pompa)"], ["Elettronica (Comunicazioni)", "Elettr. (Comunic.)"], ["Armi da fuoco (", "A. fuoco ("], ["Arma da lancio (", "Lancio ("], ["(Comunicazioni)", "(Comunic.)"],
	["(Automobile)", "(Auto)"], ["Conoscenza dei luoghi", "Conosc. luoghi"], ["Analisi d'intelligence", "Analisi intellig."],
	["Sopravvivenza urbana", "Sopravv. urbana"], ["Addestrare animali", "Addestr. animali"], ["Parlare in pubblico", "Parlare in pubbl."],
	["Strumento musicale", "Strum. musicale"]]


static func _breve(nome: String) -> String:
	var t: String = nome
	for a in ABBREVIAZIONI:
		t = t.replace(a[0], a[1])
	return t


## Un bottone basso: testo piu' piccolo e margini interni ridotti.
func _compatto(b: Button, font: int, lati: int) -> void:
	b.add_theme_font_size_override("font_size", font)
	for stato in ["normal", "hover", "pressed", "disabled", "focus"]:
		var st: StyleBox = b.get_theme_stylebox(stato)
		if st is StyleBoxFlat:
			var piccolo: StyleBoxFlat = st.duplicate()
			piccolo.content_margin_top = 1
			piccolo.content_margin_bottom = 1
			piccolo.content_margin_left = lati
			piccolo.content_margin_right = lati
			b.add_theme_stylebox_override(stato, piccolo)


func _sfoglia(pagine: int) -> Control:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	riga.alignment = BoxContainer.ALIGNMENT_CENTER
	var prima: Button = Stile.bottone("Pagina precedente", "piatto", Vector2(180, 40))
	prima.disabled = _pagina <= 0
	prima.pressed.connect(func(): _pagina -= 1; _disegna())
	riga.add_child(prima)
	var n: Label = Stile.etichetta("%d di %d" % [_pagina + 1, pagine], 14, Stile.TENUE, 80)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	riga.add_child(n)
	var dopo: Button = Stile.bottone("Pagina seguente", "piatto", Vector2(180, 40))
	dopo.disabled = _pagina >= pagine - 1
	dopo.pressed.connect(func(): _pagina += 1; _disegna())
	riga.add_child(dopo)
	return riga


# --- Passo 4: abilita' ------------------------------------------------------------

func _abilita() -> void:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	_corpo.add_child(riga)
	var spiega: Label = Stile.a_capo(Stile.etichetta("Punti per abilità: 1, 2, 4, 8, 12... Facile (F), Media (M), Difficile (D), Molto difficile (MD). Senza punti vale il predefinito. Spesi: %d." % c.costo_abilita(), 14, Stile.TENUE, 300))
	spiega.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga.add_child(spiega)
	var filtro: Button = Stile.bottone("Solo le mie" if not _solo_scelte else "Tutte", "normale", Vector2(130, 40))
	filtro.pressed.connect(func(): _solo_scelte = not _solo_scelte; _pagina = 0; _disegna())
	riga.add_child(filtro)
	var tutte: Array = amb.abilita_base().keys()
	tutte.sort()
	if _solo_scelte:
		tutte = tutte.filter(func(k): return c.abilita_punti.has(k))
	var g: Vector2i = _griglia_per(COLONNA_ABILITA, RIGA_ABILITA, 3)
	var per_pagina: int = g.x * g.y
	var pagine: int = maxi(1, ceili(float(tutte.size()) / per_pagina))
	_pagina = clampi(_pagina, 0, pagine - 1)
	var griglia := GridContainer.new()
	griglia.columns = g.x
	griglia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	griglia.add_theme_constant_override("h_separation", 14)
	griglia.add_theme_constant_override("v_separation", 3)
	_corpo.add_child(griglia)
	var pagina: Array = tutte.slice(_pagina * per_pagina, (_pagina + 1) * per_pagina)
	var righe: int = ceili(float(pagina.size()) / g.x)
	for r in range(righe):
		for k in range(g.x):
			var i: int = k * righe + r
			griglia.add_child(_riga_abilita(pagina[i]) if i < pagina.size() else Control.new())
	_corpo.add_child(_sfoglia(pagine))


func _riga_abilita(n: String) -> Control:
	var d: Dictionary = c.definizione_abilita(n)
	var punti: int = int(c.abilita_punti.get(n, 0))
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 6)
	riga.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga.custom_minimum_size = Vector2(COLONNA_ABILITA - 14, RIGA_ABILITA)
	var nome_l: Label = Stile.etichetta(_breve(n), 12, Stile.TESTO if punti > 0 else Stile.TENUE, 90)
	nome_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nome_l.clip_text = true
	nome_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nome_l.tooltip_text = "%s  %s/%s" % [n, d.get("attributo", "IQ"), d.get("difficolta", "M")]
	nome_l.mouse_filter = Control.MOUSE_FILTER_PASS
	riga.add_child(nome_l)
	var tipo: Label = Stile.etichetta("%s/%s" % [d.get("attributo", "IQ"), d.get("difficolta", "M")], 10, Stile.TENUE, 38)
	riga.add_child(tipo)
	var meno: Button = Stile.bottone("-", "normale", Vector2(28, 28))
	_compatto(meno, 14, 2)
	meno.disabled = punti <= 0
	meno.pressed.connect(func(): c.cambia_abilita(n, -1); _disegna())
	riga.add_child(meno)
	var lv: int = c.livello(n)
	var v: Label = Stile.etichetta(("%d (%dp)" % [lv, punti]) if punti > 0 else (str(lv) if lv > 0 else "-"), 12, Stile.ACCENTO if punti > 0 else Stile.TENUE, 46)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	riga.add_child(v)
	var piu: Button = Stile.bottone("+", "normale", Vector2(28, 28))
	_compatto(piu, 14, 2)
	piu.pressed.connect(func(): c.cambia_abilita(n, 1); _disegna())
	riga.add_child(piu)
	return riga


# --- Passo 5: nome e riepilogo ----------------------------------------------------

func _riepilogo() -> void:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 10)
	_corpo.add_child(riga)
	riga.add_child(Stile.etichetta("Nome", 15, Stile.TENUE, 80))
	var nome := LineEdit.new()
	nome.text = c.nome
	nome.placeholder_text = "Nome e cognome"
	nome.custom_minimum_size = Vector2(300, 44)
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nome.add_theme_font_size_override("font_size", 18)
	nome.text_changed.connect(func(t):
		c.nome = t
		_controlla())
	riga.add_child(nome)
	var descrizione := TextEdit.new()
	descrizione.text = str(c.trascorsi.get("descrizione", ""))
	descrizione.placeholder_text = "Chi è, da dove viene, che cosa vuole (facoltativo)"
	descrizione.custom_minimum_size = Vector2(300, 80)
	descrizione.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	descrizione.text_changed.connect(func(): c.trascorsi["descrizione"] = descrizione.text)
	_corpo.add_child(descrizione)
	var testo: Array = []
	testo.append("ST %d  DX %d  IQ %d  HT %d    PF %d  PA %d  Volontà %d  Percezione %d  Velocità %s  Movimento %d  Schivata %d" % [
		c.attributi["ST"], c.attributi["DX"], c.attributi["IQ"], c.attributi["HT"], c.pf(), c.pa(), c.attributo("Vol"), c.attributo("Per"), str(c.velocita()), c.movimento(), c.schivata()])
	testo.append("Vantaggi: %s" % (", ".join(c.vantaggi) if not c.vantaggi.is_empty() else "nessuno"))
	testo.append("Svantaggi: %s" % (", ".join(c.svantaggi) if not c.svantaggi.is_empty() else "nessuno"))
	var abilita: Array = []
	var nomi: Array = c.abilita_punti.keys()
	nomi.sort()
	for n in nomi:
		abilita.append("%s %d" % [n, c.livello(n)])
	testo.append("Abilità: %s" % (", ".join(abilita) if not abilita.is_empty() else "nessuna"))
	testo.append("Punti: attributi %d, secondarie %d, vantaggi %d, svantaggi %d, abilità %d; ne restano %d." % [
		c.costo_attributi(), c.costo_secondarie(), c.costo_vantaggi(), c.costo_svantaggi(), c.costo_abilita(), c.restano()])
	var l: Label = Stile.a_capo(Stile.etichetta("\n".join(testo), 15, Stile.TESTO, 300))
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_corpo.add_child(l)
	_controlla()


func _controlla() -> void:
	var mancano: Array = c.mancanze()
	_avanti.disabled = not mancano.is_empty()
	_stato.text = " ".join(mancano) if not mancano.is_empty() else ("Tutto pronto: salva il personaggio." + (" Restano %d punti da spendere più avanti." % c.restano() if c.restano() > 0 else ""))
