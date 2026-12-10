class_name VistaTelefono
extends Control
## Il telefono di un giocatore in una stanza: il suo investigatore, quello
## che il gruppo ha scoperto e le sue azioni. La TV resta il tavolo con la
## mappa e il racconto. Il telefono riusa i pezzi della partita (la pagina
## del racconto, le azioni, la mappa) spostandoli qui, e aggiunge la scheda
## e le scoperte in un formato verticale, a pagine, senza scorrere.

const LINGUETTE := [["racconto", "Storia"], ["azioni", "Azioni"], ["mappa", "Mappa"], ["scheda", "Scheda"], ["scoperte", "Taccuino"]]
const ABILITA_PER_PAGINA := 9
const SCOPERTE_PER_PAGINA := 3

var m: Node
var _pagine: Dictionary = {}
var _linguette: Dictionary = {}
var _volto: Volto
var _nome: Label
var _numeri: Label
var _dove: Label
var _scheda: VBoxContainer
var _scoperte: VBoxContainer
var _pagina_abilita: int = 0
var _sezione: String = "indizi"
var _pagina_scoperte: int = 0


func _init(principale: Node) -> void:
	m = principale
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Costruisce la vista e sposta qui la carta del racconto, le azioni e la mappa.
func costruisci(carta: Control, guida: Control, griglia: GridContainer, fondo: Control, mappa: Control) -> void:
	var tutto := VBoxContainer.new()
	tutto.add_theme_constant_override("separation", 6)
	var bordo: MarginContainer = Stile.margine(tutto, 8)
	add_child(bordo)
	bordo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# In alto: chi sono, come sto, dove e quando.
	var testa: PanelContainer = Stile.pannello(Stile.BARRA, Stile.BORDO)
	tutto.add_child(testa)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 10)
	testa.add_child(riga)
	_volto = Volto.new()
	_volto.custom_minimum_size = Vector2(44, 56)
	riga.add_child(_volto)
	var testi := VBoxContainer.new()
	testi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testi.add_theme_constant_override("separation", 0)
	riga.add_child(testi)
	_nome = Stile.titolo("", 18, Stile.ACCENTO, 200)
	_nome.clip_text = true
	testi.add_child(_nome)
	_numeri = Stile.etichetta("", 13, Stile.TESTO, 200)
	_numeri.clip_text = true
	testi.add_child(_numeri)
	_dove = Stile.etichetta("", 12, Stile.TENUE, 200)
	_dove.clip_text = true
	testi.add_child(_dove)
	var menu: Button = Stile.bottone("Menu", "piatto", Vector2(64, 40))
	menu.add_theme_font_size_override("font_size", 13)
	menu.pressed.connect(func(): m._apri_menu())
	riga.add_child(menu)
	# Il corpo: una pagina alla volta.
	var corpo := Control.new()
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corpo.clip_contents = true
	tutto.add_child(corpo)
	for voce in LINGUETTE:
		var pagina := VBoxContainer.new()
		pagina.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pagina.add_theme_constant_override("separation", 8)
		pagina.visible = false
		corpo.add_child(pagina)
		_pagine[voce[0]] = pagina
	_sposta(carta, _pagine["racconto"])
	carta.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var dadi := CheckButton.new()
	dadi.text = "I dadi li tiri tu"
	dadi.button_pressed = m._dadi_a_mano
	dadi.add_theme_font_size_override("font_size", 14)
	dadi.toggled.connect(func(v): m._dadi_a_mano = v)
	_pagine["azioni"].add_child(dadi)
	_sposta(guida, _pagine["azioni"])
	if guida is Label:
		guida.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		guida.custom_minimum_size.x = 200
	griglia.columns = 1
	griglia.custom_minimum_size = Vector2(0, 0)
	griglia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sposta(griglia, _pagine["azioni"])
	_sposta(fondo, _pagine["azioni"])
	_sposta(mappa, _pagine["mappa"])
	mappa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scheda = _pagine["scheda"]
	_scoperte = _pagine["scoperte"]
	# In basso le linguette.
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 4)
	tutto.add_child(barra)
	for voce in LINGUETTE:
		var b: Button = Stile.bottone(voce[1], "piatto", Vector2(60, 48))
		b.add_theme_font_size_override("font_size", 13)
		b.clip_text = false
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var id: String = voce[0]
		b.pressed.connect(func(): mostra(id))
		barra.add_child(b)
		_linguette[id] = b
	mostra(m._tab_telefono)


static func _sposta(nodo: Control, dove: Control) -> void:
	if nodo.get_parent() != null:
		nodo.get_parent().remove_child(nodo)
	dove.add_child(nodo)


func mostra(id: String) -> void:
	if not _pagine.has(id):
		id = "racconto"
	m._tab_telefono = id
	for chiave in _pagine:
		_pagine[chiave].visible = chiave == id
		if _linguette.has(chiave):
			_linguette[chiave].add_theme_color_override("font_color", Stile.ACCENTO if chiave == id else Stile.TENUE)
	if id == "racconto":
		m._impagina.call_deferred()
	aggiorna()


## Dopo ogni mossa: la testa, la scheda e le scoperte.
func aggiorna() -> void:
	if m.partita == null:
		return
	var inv: Investigatore = m._inv()
	_volto.immagine = m._volto_di(inv)
	_volto.nome = inv.nome
	_volto.colore = Stile.PEDINE[m.attivo % Stile.PEDINE.size()]
	_volto.queue_redraw()
	_nome.text = inv.nome
	_numeri.text = ("Ferite %d/%d   Fatica %d/%d   Volontà %d" % [inv.pf, inv.pf_max, inv.pm, inv.pm_max, inv.car("Vol")]) if inv.gurps else "Ferite %d/%d   Sanità %d   Magia %d   Fortuna %d" % [inv.pf, inv.pf_max, inv.san, inv.pm, inv.fortuna]
	var qui: Dictionary = m.partita.luogo(m.partita.luogo_di(inv))
	_dove.text = "%s, ore %s" % [qui.get("nome", ""), m.partita.ora_di(inv)]
	var fatica: int = m.partita.stanchezza(inv)
	if fatica > 0:
		_dove.text += ". Stanco" if fatica == 1 else ". Sfinito"
	if m.partita.gruppo.size() > 1 and m.partita.separati():
		var tocca: Investigatore = m.partita.prossimo_di_turno()
		_dove.text += ". Tocca a te" if m.partita.di_turno(inv) else (". Aspetta: tocca %s" % m._a_chi(tocca.nome) if tocca != null else "")
	if _scheda.visible:
		_disegna_scheda(inv)
	if _scoperte.visible:
		_disegna_scoperte()


# --- La scheda ------------------------------------------------------------

func _disegna_scheda(inv: Investigatore) -> void:
	Stile.svuota(_scheda)
	var titolo: Label = Stile.a_capo(Stile.etichetta("%s, %s, %d anni" % [inv.nome, inv.professione, inv.eta] if inv.eta > 0 else "%s, %s" % [inv.nome, inv.professione], 15, Stile.TESTO, 200))
	_scheda.add_child(titolo)
	var derivati := HBoxContainer.new()
	derivati.add_theme_constant_override("separation", 4)
	_scheda.add_child(derivati)
	derivati.add_child(m._casella("FERITE", "%d/%d" % [inv.pf, inv.pf_max], inv.pf * 2 <= inv.pf_max))
	if inv.gurps:
		derivati.add_child(m._casella("FATICA", "%d/%d" % [inv.pm, inv.pm_max], inv.pm * 3 <= inv.pm_max))
	else:
		derivati.add_child(m._casella("SANITÀ", str(inv.san), inv.san < inv.san_iniziale))
	derivati.add_child(m._casella("MAGIA", str(inv.pm), false))
	derivati.add_child(m._casella("FORTUNA", str(inv.fortuna), false))
	var car := GridContainer.new()
	car.columns = 4
	car.add_theme_constant_override("h_separation", 4)
	car.add_theme_constant_override("v_separation", 4)
	_scheda.add_child(car)
	for c in ["FOR", "COS", "TAG", "DES", "FAS", "INT", "POT", "IST"]:
		var p: Control = m._casella(c, str(inv.car(c)), false)
		car.add_child(p)
	# Le armi: con quale percentuale colpisce e quanto fa male.
	var armi_modulo: Dictionary = m.partita.avventura.get("armi", {})
	_scheda.add_child(Stile.intestazione("ARMI", 12, Stile.TENUE, 200))
	for voce in SchedaVista.voci_armi(inv, m.amb, armi_modulo):
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 6)
		var n: Label = Stile.etichetta(voce["nome"], 14, Stile.TESTO, 120)
		n.clip_text = true
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga.add_child(n)
		var v: Label = Stile.etichetta(voce["percentuali"], 14, Stile.ACCENTO, 80)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		riga.add_child(v)
		var d: Label = Stile.etichetta(voce["danno"], 14, Stile.TESTO, 80)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		riga.add_child(d)
		_scheda.add_child(riga)
	var nomi: Array = inv.abilita.keys()
	nomi.sort_custom(func(a, b): return inv.valore(a) > inv.valore(b) or (inv.valore(a) == inv.valore(b) and a < b))
	var pagine: int = maxi(1, ceili(float(nomi.size()) / ABILITA_PER_PAGINA))
	_pagina_abilita = clampi(_pagina_abilita, 0, pagine - 1)
	_scheda.add_child(Stile.intestazione("ABILITÀ (%d di %d)" % [_pagina_abilita + 1, pagine], 12, Stile.TENUE, 200))
	var elenco := GridContainer.new()
	elenco.columns = 1
	elenco.add_theme_constant_override("v_separation", 2)
	elenco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scheda.add_child(elenco)
	for i in range(_pagina_abilita * ABILITA_PER_PAGINA, mini(nomi.size(), (_pagina_abilita + 1) * ABILITA_PER_PAGINA)):
		var coppia := HBoxContainer.new()
		var n: Label = Stile.etichetta(str(nomi[i]), 14, Stile.TESTO, 160)
		n.clip_text = true
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		coppia.add_child(n)
		var v: Label = Stile.etichetta("%d   %d   %d" % [inv.valore(nomi[i]), inv.valore(nomi[i]) / 2, inv.valore(nomi[i]) / 5], 14, Stile.ACCENTO, 90)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		coppia.add_child(v)
		elenco.add_child(coppia)
	var altro: Array = []
	var equip: Array = SchedaVista.voci_equipaggiamento(inv, m.amb, armi_modulo)
	if not equip.is_empty():
		altro.append("Equipaggiamento: " + ", ".join(equip))
	var magie: Array = SchedaVista.voci_incantesimi(inv, m.amb, m.partita.avventura.get("incantesimi", {}))
	if not magie.is_empty():
		altro.append("Incantesimi: " + ", ".join(magie))
	if not altro.is_empty():
		var l: Label = Stile.a_capo(Stile.etichetta("\n".join(altro), 13, Stile.TENUE, 200))
		l.max_lines_visible = 4
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		_scheda.add_child(l)
	_scheda.add_child(_sfoglia(pagine, _pagina_abilita, func(p): _pagina_abilita = p; _disegna_scheda(inv)))


# --- Le scoperte: indizi, persone, documenti -------------------------------

func _disegna_scoperte() -> void:
	Stile.svuota(_scoperte)
	var sezioni := HBoxContainer.new()
	sezioni.add_theme_constant_override("separation", 4)
	_scoperte.add_child(sezioni)
	var voci: Array = []
	match _sezione:
		"indizi":
			voci = m._voci_indizi()
		"persone":
			for p in m.partita.personaggi():
				voci.append(p)
		"documenti":
			for d in m._documenti_trovati():
				voci.append({"id": d["id"], "titolo": d["titolo"]})
		"impressioni":
			var mio: Investigatore = m.partita._trova(m._mio)
			if mio != null:
				voci = m.partita.impressioni(mio)
	for s in [["indizi", "Indizi"], ["persone", "Persone"], ["documenti", "Carte"], ["impressioni", "Solo tu"]]:
		var b: Button = Stile.bottone(s[1], "primario" if s[0] == _sezione else "piatto", Vector2(60, 44))
		b.add_theme_font_size_override("font_size", 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var id: String = s[0]
		b.pressed.connect(func(): _sezione = id; _pagina_scoperte = 0; _disegna_scoperte())
		sezioni.add_child(b)
	var per_pagina: int = SCOPERTE_PER_PAGINA if _sezione != "documenti" else 6
	var pagine: int = maxi(1, ceili(float(voci.size()) / per_pagina))
	_pagina_scoperte = clampi(_pagina_scoperte, 0, pagine - 1)
	var area := VBoxContainer.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.add_theme_constant_override("separation", 6)
	_scoperte.add_child(area)
	if voci.is_empty():
		area.add_child(Stile.etichetta("Ancora niente.", 15, Stile.TENUE, 200))
	for i in range(_pagina_scoperte * per_pagina, mini(voci.size(), (_pagina_scoperte + 1) * per_pagina)):
		var v: Dictionary = voci[i]
		match _sezione:
			"indizi":
				area.add_child(_riquadro(null, str(v["titolo"]), str(v["testo"]), str(v.get("nota", ""))))
			"persone":
				var faccia: Texture2D = m._immagine(str(v.get("ritratto", ""))) if not str(v.get("ritratto", "")).is_empty() else null
				area.add_child(_riquadro(faccia, str(v.get("nome", "")), str(v.get("testo", "")), str(v.get("ruolo", ""))))
			"documenti":
				var b: Button = Stile.bottone(str(v["titolo"]), "normale", Vector2(200, 48))
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var id_doc: String = str(v["id"])
				b.pressed.connect(func(): m._apri_documento(id_doc))
				area.add_child(b)
			"impressioni":
				# Quello che sai solo tu: vero o falso, non lo sai. Puoi raccontarlo.
				var nota: String = "Non era reale" if v.get("smascherata", false) else ("Già raccontato al gruppo" if v["raccontato"] else "Lo sai solo tu")
				var riquadro: Control = _riquadro(null, "", str(v["testo"]), nota)
				area.add_child(riquadro)
				if not v["raccontato"]:
					var dillo: Button = Stile.bottone("Racconta al gruppo", "normale", Vector2(200, 40))
					var indice: int = int(v["indice"])
					dillo.pressed.connect(func(): m._racconta(indice))
					area.add_child(dillo)
	_scoperte.add_child(_sfoglia(pagine, _pagina_scoperte, func(p): _pagina_scoperte = p; _disegna_scoperte()))


func _riquadro(faccia: Texture2D, titolo: String, testo: String, nota: String) -> Control:
	var p: PanelContainer = Stile.pannello(Stile.SCURO, Stile.BORDO)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	p.add_child(riga)
	if faccia != null:
		var v := Volto.new(faccia, titolo)
		v.custom_minimum_size = Vector2(52, 66)
		riga.add_child(v)
	var colonna := VBoxContainer.new()
	colonna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonna.add_theme_constant_override("separation", 2)
	riga.add_child(colonna)
	colonna.add_child(Stile.a_capo(Stile.etichetta(titolo, 15, Stile.TESTO, 160)))
	if not nota.is_empty():
		colonna.add_child(Stile.a_capo(Stile.etichetta(nota, 12, Stile.ACCENTO, 160)))
	if not testo.is_empty():
		var t: Label = Stile.a_capo(Stile.etichetta(testo, 13, Stile.TENUE, 160))
		t.max_lines_visible = 6
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		colonna.add_child(t)
	return p


func _sfoglia(pagine: int, pagina: int, vai: Callable) -> Control:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 6)
	riga.visible = pagine > 1
	var prima: Button = Stile.bottone("Indietro", "piatto", Vector2(100, 44))
	prima.disabled = pagina == 0
	prima.pressed.connect(func(): vai.call(pagina - 1))
	riga.add_child(prima)
	var conta: Label = Stile.etichetta("%d di %d" % [pagina + 1, pagine], 13, Stile.TENUE, 60)
	conta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	conta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga.add_child(conta)
	var dopo: Button = Stile.bottone("Avanti", "piatto", Vector2(100, 44))
	dopo.disabled = pagina >= pagine - 1
	dopo.pressed.connect(func(): vai.call(pagina + 1))
	riga.add_child(dopo)
	return riga
