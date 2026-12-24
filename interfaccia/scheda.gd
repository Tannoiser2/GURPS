class_name SchedaVista
extends VBoxContainer
## La scheda completa di un investigatore in una sola schermata: ritratto,
## caratteristiche con meta' e quinto, valori derivati, tutte le abilita',
## trascorsi, oggetti e denaro. Senza pagine e senza barre di scorrimento.

signal chiudi
## Una foto nuova scelta o scattata (JPEG in base64).
signal foto_cambiata(base64: String)

const NOMI := {"FOR": "Forza", "COS": "Costituzione", "TAG": "Taglia", "DES": "Destrezza",
	"FAS": "Fascino", "INT": "Intelligenza", "POT": "Potere", "IST": "Istruzione"}
const VOCI_TRASCORSI := [["descrizione", "Descrizione"], ["ideologia", "Ideologia e credenze"], ["persone", "Persone importanti"],
	["luoghi", "Luoghi significativi"], ["beni", "Beni preziosi"], ["tratti", "Tratti"], ["residenza", "Residenza"], ["nascita", "Luogo di nascita"]]

var inv: Investigatore
var amb: Ambientazione
var volto: Texture2D
## Con il pulsante Chiudi in alto (la scheda a tutto schermo).
var con_chiudi: bool = false
## Con il pulsante per cambiare il ritratto.
var con_foto: bool = false
var _faccia: Volto
## Le armi e gli incantesimi del modulo in corso (se ce n'e' uno).
var armi_modulo: Dictionary = {}
var incantesimi_modulo: Dictionary = {}


func _init(investigatore: Investigatore, ambientazione: Ambientazione, faccia: Texture2D = null) -> void:
	inv = investigatore
	amb = ambientazione
	volto = faccia
	add_theme_constant_override("separation", 8)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## La carta del fascicolo: inchiostro, rosso timbro, righe a matita.
const CARTA := Color("eef1ec")
const CARTA_SCURA := Color("dbe3e6")
const INCHIOSTRO := Color("1b2733")
const SBIADITO := Color("66788a")
const TIMBRO := Color("b3261e")
const RIGA := Color(0.24, 0.42, 0.62, 0.25)


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 14)
	add_child(testa)
	# Il ritratto, come una foto incollata, con sotto il pulsante per cambiarlo.
	var colonna_volto := VBoxContainer.new()
	colonna_volto.add_theme_constant_override("separation", 4)
	testa.add_child(colonna_volto)
	_faccia = Volto.new(volto, inv.nome)
	_faccia.custom_minimum_size = Vector2(96, 120)
	colonna_volto.add_child(_faccia)
	if con_foto:
		var cambia: Button = Stile.bottone("Ritratto", "piatto", Vector2(96, 30))
		cambia.add_theme_font_size_override("font_size", 13)
		cambia.tooltip_text = "Scegli una foto o scattane una"
		colonna_volto.add_child(cambia)
		_attendi_foto(cambia)
	var destra := VBoxContainer.new()
	destra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	destra.add_theme_constant_override("separation", 5)
	testa.add_child(destra)
	var titolo := HBoxContainer.new()
	titolo.add_theme_constant_override("separation", 12)
	destra.add_child(titolo)
	var nomi := VBoxContainer.new()
	nomi.add_theme_constant_override("separation", -4)
	nomi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titolo.add_child(nomi)
	nomi.add_child(_dattilo("SCHEDA DEL PERSONAGGIO", 12, SBIADITO, 200))
	var chi: Label = Stile.titolo(inv.nome, 26, INCHIOSTRO, 200)
	chi.clip_text = true
	nomi.add_child(chi)
	var sotto: String = inv.professione
	if inv.eta > 0:
		sotto += ", %d anni" % inv.eta
	var prof: Label = _dattilo(sotto, 16, INCHIOSTRO, 200)
	prof.size_flags_vertical = Control.SIZE_SHRINK_END
	titolo.add_child(prof)
	if con_chiudi:
		var esci: Button = Stile.bottone("Chiudi", "primario", Vector2(110, 38))
		esci.pressed.connect(func(): chiudi.emit())
		titolo.add_child(esci)
	# Caratteristiche: valore grande, meta' e quinto nelle caselline accanto.
	var griglia := GridContainer.new()
	griglia.columns = 8
	griglia.add_theme_constant_override("h_separation", 5)
	destra.add_child(griglia)
	if inv.gurps:
		# GURPS: attributi e caratteristiche secondarie, senza meta' e quinto.
		griglia.columns = 6
		for v in [["ST", "Forza"], ["DX", "Destrezza"], ["IQ", "Intelligenza"], ["HT", "Salute"], ["Vol", "Volontà"], ["Per", "Percezione"]]:
			griglia.add_child(_riquadro(v[1].to_upper(), str(inv.car(v[0])), []))
	else:
		for sigla in ["FOR", "COS", "TAG", "DES", "FAS", "INT", "POT", "IST"]:
			griglia.add_child(_riquadro(NOMI[sigla].to_upper(), str(inv.car(sigla)), [inv.car(sigla) / 2, inv.car(sigla) / 5]))
	var derivati := HBoxContainer.new()
	derivati.add_theme_constant_override("separation", 5)
	destra.add_child(derivati)
	var voci_derivati: Array = [["Punti Ferita", "%d/%d" % [inv.pf, inv.pf_max]], ["Fatica (PA)", "%d/%d" % [inv.pm, inv.pm_max]],
		["Velocità", str((inv.car("HT") + inv.car("DX")) / 4.0)], ["Movimento", str(inv.movimento)], ["Schivata", str(inv.valore("Schivare"))],
		["Danno", "%s / %s" % [GurpsPersonaggio.DANNO_BASE[clampi(inv.car("ST"), 1, 30)][0], GurpsPersonaggio.DANNO_BASE[clampi(inv.car("ST"), 1, 30)][1]]],
		["RD", str(inv.armatura)], ["Punti liberi", str(inv.punti_liberi)]] if inv.gurps else []
	if inv.gurps:
		var base: Array = GurpsPersonaggio.DANNO_BASE[clampi(inv.car("ST"), 1, 30)]
		voci_derivati[5][1] = "%s / %s" % [GurpsPersonaggio._formula(base[0][0], base[0][1]), GurpsPersonaggio._formula(base[1][0], base[1][1])]
	for voce in voci_derivati:
		derivati.add_child(_riquadro(voce[0].to_upper(), voce[1], []))
	for voce in ([] if inv.gurps else [["Punti Ferita", "%d/%d" % [inv.pf, inv.pf_max]], ["Sanità", "%d/%d" % [inv.san, 99 - inv.valore("Miti di Cthulhu")]],
			["Punti Magia", "%d/%d" % [inv.pm, inv.pm_max]], ["Fortuna", str(inv.fortuna)], ["Movimento", str(inv.movimento)],
			["Bonus al danno", inv.bonus_danno], ["Struttura", str(inv.struttura)]]):
		derivati.add_child(_riquadro(voce[0].to_upper(), voce[1], []))
	if inv.gurps and not inv.tratti.is_empty():
		var tratti: Label = Stile.a_capo(_dattilo("Vantaggi e svantaggi: " + ", ".join(inv.tratti.map(func(t): return str(t.get("nome", "")))), 13, INCHIOSTRO, 300))
		destra.add_child(tratti)
	var stati: Array = []
	if inv.ferita_grave: stati.append("Ferita grave")
	if inv.svenuto: stati.append("Svenuto")
	if inv.morente: stati.append("Morente")
	if inv.morto: stati.append("Morto")
	if inv.stordito: stati.append("Stordito")
	if inv.a_terra: stati.append("A terra")
	if inv.follia_temporanea: stati.append("Follia temporanea")
	if inv.follia_indefinita: stati.append("Follia indefinita")
	if inv.follia_permanente: stati.append("Follia permanente")
	for f in inv.fobie: stati.append("Fobia: %s" % f)
	for m in inv.manie: stati.append("Mania: %s" % m)
	if not stati.is_empty():
		var condizioni: Label = _dattilo("Condizioni: " + ", ".join(stati), 14, TIMBRO, 300)
		condizioni.clip_text = true
		add_child(condizioni)
	_abilita()
	_piede()


## Sotto tutta la scheda, il foglio: carta, bordo doppio a inchiostro, un
## timbro sbiadito. Il foglio sborda un poco oltre il contenuto, come margine.
func _draw() -> void:
	var foglio := Rect2(Vector2(-14, -12), size + Vector2(28, 24))
	draw_rect(foglio, CARTA)
	# Un'ombra di ingiallimento ai bordi.
	for k in range(6):
		draw_rect(foglio.grow(-k * 2.0), Color(CARTA_SCURA, 0.18 - k * 0.03), false, 2.0)
	draw_rect(foglio.grow(-6), Color(INCHIOSTRO, 0.55), false, 1.5)
	draw_rect(foglio.grow(-10), Color(INCHIOSTRO, 0.35), false, 1.0)
	# Il timbro, storto, dietro l'intestazione.
	var font: Font = Stile.DATTILO
	var testo: String = "GURPS 4E"
	var corpo: int = 30
	var largo: float = font.get_string_size(testo, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x
	var centro := Vector2(size.x * 0.5, 22)
	draw_set_transform(centro, deg_to_rad(-7), Vector2.ONE)
	var cornice := Rect2(Vector2(-largo / 2 - 10, -24), Vector2(largo + 20, 34))
	draw_rect(cornice, Color(TIMBRO, 0.22), false, 2.5)
	draw_string(font, Vector2(-largo / 2, 2), testo, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo, Color(TIMBRO, 0.22))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)


func _dattilo(testo: String, corpo: int, colore: Color, minimo: float) -> Label:
	var l: Label = Stile.etichetta(testo, corpo, colore, minimo)
	l.add_theme_font_override("font", Stile.DATTILO)
	return l


func _intestazione(testo: String) -> Label:
	var l: Label = Stile.etichetta(testo, 12, TIMBRO, 100)
	l.add_theme_font_override("font", Stile.INTESTAZIONI)
	return l


## Una casella del modulo: titolo in alto, valore scritto a macchina, e per
## le caratteristiche meta' e quinto nelle caselline a destra.
func _riquadro(titolo: String, valore: String, frazioni: Array) -> Control:
	var p := PanelContainer.new()
	var riq: StyleBoxFlat = Stile.riquadro(Color(1, 1, 1, 0.18), Color(INCHIOSTRO, 0.45), 2, 1)
	riq.set_content_margin_all(4)
	p.add_theme_stylebox_override("panel", riq)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 1)
	p.add_child(c)
	var t: Label = Stile.etichetta(titolo, 10, SBIADITO, 60)
	t.add_theme_font_override("font", Stile.INTESTAZIONI)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.clip_text = true
	c.add_child(t)
	var riga := HBoxContainer.new()
	riga.alignment = BoxContainer.ALIGNMENT_CENTER
	riga.add_theme_constant_override("separation", 6)
	c.add_child(riga)
	var v: Label = _dattilo(valore, 22 if not frazioni.is_empty() else 17, INCHIOSTRO, 30)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	riga.add_child(v)
	if not frazioni.is_empty():
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		riga.add_child(col)
		for f in frazioni:
			col.add_child(_casellina(str(f)))
	return p


func _casellina(testo: String) -> Control:
	var p := PanelContainer.new()
	var riq: StyleBoxFlat = Stile.riquadro(Color(0, 0, 0, 0), Color(INCHIOSTRO, 0.4), 0, 1)
	riq.content_margin_left = 3
	riq.content_margin_right = 3
	riq.content_margin_top = 0
	riq.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", riq)
	var l: Label = _dattilo(testo, 11, INCHIOSTRO, 18)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## La casellina da spuntare a sinistra dell'abilita' (usata con successo):
## disegnata, non un simbolo del carattere.
class Spunta extends Control:
	var piena: bool = false
	func _init(segnata: bool) -> void:
		piena = segnata
		custom_minimum_size = Vector2(11, 11)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(11, 11)), Color(0.11, 0.15, 0.2, 0.6), false, 1.0)
		if piena:
			draw_line(Vector2(2, 6), Vector2(5, 9), TIMBRO, 2.0, true)
			draw_line(Vector2(5, 9), Vector2(10, 1), TIMBRO, 2.0, true)


## Tutte le abilita' insieme, in colonna come sul modulo di carta: le studiate
## in inchiostro pieno, le altre sbiadite al valore base, ogni riga sul suo rigo.
func _abilita() -> void:
	var nomi: Array = amb.abilita_base().keys()
	if inv.gurps:
		# GURPS: troppe abilita' per mostrarle tutte; le studiate e i
		# predefiniti piu' utili (almeno 10).
		var studiate: Array = nomi.filter(func(a): return inv.abilita.has(a))
		var altre: Array = nomi.filter(func(a): return not inv.abilita.has(a) and inv.valore(a) >= 6)
		altre.sort_custom(func(x, y): return inv.valore(x) > inv.valore(y) or (inv.valore(x) == inv.valore(y) and x < y))
		nomi = studiate + altre.slice(0, maxi(0, 56 - studiate.size()))
	for a in inv.abilita:
		if not nomi.has(a):
			nomi.append(a)
	# Le specializzazioni studiate prendono il posto del generico.
	nomi = nomi.filter(func(a): return not (amb.dati.get("specializzazioni", {}).has(a) and inv.abilita.keys().any(func(x): return str(x).begins_with(a + " ("))))
	nomi.sort()
	add_child(_intestazione("ABILITÀ"))
	var griglia := GridContainer.new()
	griglia.columns = 4
	griglia.add_theme_constant_override("h_separation", 18)
	griglia.add_theme_constant_override("v_separation", 0)
	griglia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(griglia)
	var rigo := StyleBoxFlat.new()
	rigo.bg_color = Color(0, 0, 0, 0)
	rigo.border_color = RIGA
	rigo.border_width_bottom = 1
	rigo.content_margin_top = 3
	rigo.content_margin_bottom = 2
	var righe: int = ceili(float(nomi.size()) / griglia.columns)
	for r in range(righe):
		for c in range(griglia.columns):
			var i: int = c * righe + r
			if i >= nomi.size():
				griglia.add_child(Control.new())
				continue
			var a: String = nomi[i]
			var cella := PanelContainer.new()
			cella.add_theme_stylebox_override("panel", rigo)
			cella.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var riga := HBoxContainer.new()
			riga.add_theme_constant_override("separation", 5)
			cella.add_child(riga)
			var studiata: bool = inv.abilita.has(a)
			riga.add_child(Spunta.new(inv.spunte.has(a)))
			var n: Label = Stile.etichetta(a, 15, INCHIOSTRO if studiata else SBIADITO, 110)
			n.add_theme_font_override("font", Stile.NARRAZIONE_GRASSETTO if studiata else Stile.NARRAZIONE)
			n.clip_text = true
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			riga.add_child(n)
			var v: int = inv.valore(a)
			var testo_v: String = ("%d (%d%%)" % [v, roundi(GurpsTiri.probabilita(v) * 100)]) if inv.gurps else "%d %d %d" % [v, v / 2, v / 5]
			var valori: Label = _dattilo(testo_v, 14, TIMBRO if studiata else SBIADITO, 76)
			valori.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			riga.add_child(valori)
			griglia.add_child(cella)


func _foglietto() -> PanelContainer:
	var p := PanelContainer.new()
	var riq: StyleBoxFlat = Stile.riquadro(Color(1, 1, 1, 0.16), Color(INCHIOSTRO, 0.4), 2, 1)
	riq.set_content_margin_all(8)
	p.add_theme_stylebox_override("panel", riq)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


## Storia, armi, equipaggiamento: tre foglietti in fondo alla scheda.
func _piede() -> void:
	var nota: Label = Stile.etichetta("Livello e probabilità di riuscita con 3d6. Danno: spinta / fendente." if inv.gurps else "Valore, metà e quinto. La spunta segna le abilità usate con successo.", 11, SBIADITO, 200)
	add_child(nota)
	var piede := HBoxContainer.new()
	piede.add_theme_constant_override("separation", 10)
	add_child(piede)
	var trascorsi: PanelContainer = _foglietto()
	trascorsi.size_flags_stretch_ratio = 1.3
	piede.add_child(trascorsi)
	var tc := VBoxContainer.new()
	tc.add_theme_constant_override("separation", 2)
	trascorsi.add_child(tc)
	tc.add_child(_intestazione("STORIA DEL PERSONAGGIO"))
	var t := GridContainer.new()
	t.columns = 2
	t.add_theme_constant_override("h_separation", 14)
	t.add_theme_constant_override("v_separation", 4)
	tc.add_child(t)
	var scritti: int = 0
	for voce in VOCI_TRASCORSI:
		var testo: String = str(inv.trascorsi.get(voce[0], "")).strip_edges()
		if testo.is_empty():
			continue
		scritti += 1
		var segno: String = ""
		if str(inv.trascorsi.get("chiave", "")) == voce[0]:
			segno = " (connessione chiave)"
		elif inv.trascorsi.get("incrinati", []).has(voce[0]):
			segno = " (incrinato)"
		var l: Label = Stile.a_capo(Stile.etichetta("%s%s: %s" % [voce[1], segno, testo], 14, TIMBRO if not segno.is_empty() else INCHIOSTRO, 150))
		l.add_theme_font_override("font", Stile.NARRAZIONE)
		l.max_lines_visible = 3
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.tooltip_text = testo
		t.add_child(l)
	if scritti == 0:
		t.add_child(Stile.etichetta("Nessuna storia scritta.", 13, SBIADITO, 200))
	# Le armi: abilita' con meta' e quinto, danno (con il bonus in mischia).
	var armi: PanelContainer = _foglietto()
	armi.size_flags_stretch_ratio = 1.2
	piede.add_child(armi)
	var a := VBoxContainer.new()
	a.add_theme_constant_override("separation", 1)
	armi.add_child(a)
	var capo := HBoxContainer.new()
	capo.add_theme_constant_override("separation", 6)
	a.add_child(capo)
	var h1: Label = _intestazione("ARMI")
	h1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	capo.add_child(h1)
	var h2: Label = _intestazione("COLPIRE")
	h2.custom_minimum_size.x = 76
	h2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	capo.add_child(h2)
	var h3: Label = _intestazione("DANNO")
	h3.custom_minimum_size.x = 80
	h3.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	capo.add_child(h3)
	for voce in voci_armi(inv, amb, armi_modulo):
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 6)
		var n: Label = Stile.etichetta(voce["nome"], 14, INCHIOSTRO, 90)
		n.add_theme_font_override("font", Stile.NARRAZIONE)
		n.clip_text = true
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.tooltip_text = voce["abilita"]
		riga.add_child(n)
		var v: Label = _dattilo(voce["percentuali"], 14, TIMBRO, 76)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		riga.add_child(v)
		var d: Label = _dattilo(voce["danno"], 14, INCHIOSTRO, 80)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		d.tooltip_text = voce["dettagli"]
		riga.add_child(d)
		a.add_child(riga)
	var beni: PanelContainer = _foglietto()
	piede.add_child(beni)
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 2)
	beni.add_child(b)
	b.add_child(_intestazione("EQUIPAGGIAMENTO"))
	var equip: Array = voci_equipaggiamento(inv, amb, armi_modulo)
	var oggetti: Label = Stile.a_capo(Stile.etichetta(", ".join(equip) if not equip.is_empty() else "Niente.", 14, INCHIOSTRO, 150))
	oggetti.add_theme_font_override("font", Stile.NARRAZIONE)
	oggetti.max_lines_visible = 3
	oggetti.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	oggetti.tooltip_text = ", ".join(equip)
	b.add_child(oggetti)
	var magie: Array = voci_incantesimi(inv, amb, incantesimi_modulo)
	if not magie.is_empty():
		b.add_child(_intestazione("INCANTESIMI"))
		var inc: Label = Stile.a_capo(Stile.etichetta(", ".join(magie), 14, TIMBRO, 150))
		inc.add_theme_font_override("font", Stile.NARRAZIONE_CORSIVO)
		inc.max_lines_visible = 2
		inc.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		inc.tooltip_text = ", ".join(magie)
		b.add_child(inc)
	if not inv.denaro.is_empty():
		var soldi: Label = Stile.a_capo(_dattilo("%s. Contanti %s, beni %s, spese fino a %s dollari." % [
			str(inv.denaro.get("tenore", "")).capitalize(), _soldi(inv.denaro.get("contanti", 0)), _soldi(inv.denaro.get("beni", 0)), _soldi(inv.denaro.get("spese", 0))], 12, SBIADITO, 150))
		soldi.max_lines_visible = 2
		soldi.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		b.add_child(soldi)


## Le armi della scheda, sempre con l'attacco disarmato in testa: nome,
## abilita' con meta' e quinto, danno (in mischia piu' il bonus), colpi.
static func voci_armi(chi: Investigatore, ambientazione: Ambientazione, armi_modulo: Dictionary) -> Array:
	var voci: Array = []
	var elenco: Array = [["Disarmato", ambientazione.arma("disarmato")]]
	for o in chi.oggetti:
		var arma: Dictionary = armi_modulo.get(o, {})
		if arma.is_empty():
			arma = ambientazione.arma_per_nome(str(o))
		if not arma.is_empty():
			elenco.append([str(o), arma])
	for coppia in elenco:
		var arma: Dictionary = coppia[1]
		var abilita: String = str(arma.get("abilita", "Combattere (Rissa)"))
		var v: int = chi.valore(abilita)
		var danno: String = str(arma.get("danno", "1D3"))
		var mischia: bool = arma.get("mischia", true)
		if mischia and chi.bonus_danno != "0" and not chi.bonus_danno.is_empty():
			danno += ("+" if not chi.bonus_danno.begins_with("-") else "") + chi.bonus_danno
		var dettagli: Array = [abilita]
		if arma.has("danno_ravvicinato"):
			dettagli.append("a bruciapelo %s" % arma["danno_ravvicinato"])
		if not mischia:
			dettagli.append("%d colpi per round" % int(arma.get("colpi_round", 1)))
			if arma.has("munizioni"):
				dettagli.append("caricatore da %d" % int(arma["munizioni"]))
		if arma.get("trafigge", false):
			dettagli.append("trafigge: con un successo Estremo, danno massimo più un altro tiro")
		if chi.gurps:
			var pg := GurpsPersonaggio.new()
			pg.ST = chi.car("ST")
			danno = "%s %s" % [pg.risolvi_danno(str(arma.get("danno", "thr-1"))), str(arma.get("tipo", "cr"))]
			if arma.has("rinculo"):
				dettagli.append("rinculo %d" % int(arma["rinculo"]))
			voci.append({"nome": coppia[0], "abilita": "%s %d" % [abilita, v], "percentuali": str(v), "danno": danno, "dettagli": ", ".join(dettagli)})
			continue
		voci.append({"nome": coppia[0], "abilita": "%s %d%%" % [abilita, v], "percentuali": "%d %d %d" % [v, v / 2, v / 5],
			"danno": danno, "dettagli": ", ".join(dettagli)})
	return voci


## Gli oggetti che non sono armi, con l'abilita' a cui danno un dado bonus.
static func voci_equipaggiamento(chi: Investigatore, ambientazione: Ambientazione, armi_modulo: Dictionary) -> Array:
	var tabella: Dictionary = ambientazione.dati.get("equipaggiamento", {})
	var voci: Array = []
	for o in chi.oggetti:
		if armi_modulo.has(o) or not ambientazione.arma_per_nome(str(o)).is_empty():
			continue
		var aiuta: Array = []
		for chiave in tabella:
			if str(o).to_lower().contains(str(chiave)):
				for a in tabella[chiave].get("abilita", []):
					if not aiuta.has(a):
						aiuta.append(a)
		voci.append(str(o) if aiuta.is_empty() else "%s (bonus %s)" % [o, ", ".join(aiuta)])
	return voci


## Gli incantesimi conosciuti, con il costo in Punti Magia e Sanita'.
static func voci_incantesimi(chi: Investigatore, ambientazione: Ambientazione, incantesimi_modulo: Dictionary) -> Array:
	var voci: Array = []
	for nome in chi.incantesimi:
		var d: Dictionary = incantesimi_modulo.get(nome, ambientazione.dati.get("grimorio", {}).get(nome, {}))
		if chi.gurps:
			var liv: int = GurpsMagia.livello(chi, nome)
			voci.append("%s %d (%d PA)" % [nome, liv, GurpsMagia.costo(liv, int(d.get("costo_pm", 1)))])
			continue
		var costo: Array = []
		if d.has("costo_pm"):
			costo.append("%s PM" % str(d["costo_pm"]))
		if d.has("costo_san") and str(d["costo_san"]) != "0":
			costo.append("%s SAN" % str(d["costo_san"]))
		voci.append(str(nome) if costo.is_empty() else "%s (%s)" % [nome, ", ".join(costo)])
	return voci


static func _soldi(v: Variant) -> String:
	var f: float = float(v)
	return str(int(f)) if f == floorf(f) else "%.2f" % f


## Il pulsante Ritratto apre la scelta delle foto (sull'iPad anche la
## fotocamera). Si riarma dopo ogni foto.
func _attendi_foto(pulsante: Button) -> void:
	while is_inside_tree() and is_instance_valid(pulsante):
		var scelti: Array = await SceltaFile.attendi(pulsante, "image/*", func(): return is_instance_valid(pulsante) and pulsante.is_inside_tree())
		if scelti.is_empty():
			return
		var base64: String = Volto.prepara_foto(scelti[0]["dati"])
		if base64.is_empty():
			continue
		inv.foto = base64
		volto = Volto.da_foto(base64)
		_faccia.immagine = volto
		_faccia.queue_redraw()
		foto_cambiata.emit(base64)
