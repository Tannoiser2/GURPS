class_name ProvaInCorso
extends RefCounted
## Una partita di prova partita dall'editor: si torna indietro di una mossa,
## si vede che cosa c'e' dietro le quinte, si corregge il modulo e si riprende
## dallo stesso punto con le correzioni dentro.

const MOSSE_MASSIME := 60

var g: Control                  # la schermata di gioco
var editor: EditorAvventura
var partenza: Dictionary
var mosse: Array = []           # com'era la partita dopo ogni mossa: {"partita", "attivo", "pagine"}
var _ripresa: bool = false      # la prossima mossa segnata e' quella da cui si riprende
var _indietro: Button


func _init(gioco: Control, da: EditorAvventura, p: Dictionary) -> void:
	g = gioco
	editor = da
	partenza = p


## In mezzo a uno scontro, un inseguimento o un tiro da decidere non si puo'
## fotografare la partita: vale la mossa di prima.
func _a_meta() -> bool:
	return g.scontro != null or g.inseguimento != null or not g.partita.in_sospeso.is_empty()


func segna() -> void:
	if not _a_meta():
		var stato: String = JSON.stringify(g.partita.in_dizionario())
		var m: Dictionary = {"partita": stato, "attivo": g.attivo, "pagine": g.pagine.slice(maxi(0, g.pagine.size() - 40))}
		if mosse.is_empty() or (not _ripresa and mosse[-1]["partita"] != stato):
			mosse.append(m)
			if mosse.size() > MOSSE_MASSIME:
				mosse.pop_front()
		else:
			mosse[-1] = m
		_ripresa = false
	if _indietro != null and is_instance_valid(_indietro):
		_indietro.disabled = mosse.is_empty() or (mosse.size() < 2 and not _a_meta())


func indietro() -> void:
	if not _a_meta():
		if mosse.size() < 2:
			return
		mosse.pop_back()
	if not mosse.is_empty():
		riprendi(g.partita.avventura)


func riprendi(dati: Dictionary) -> void:
	var m: Dictionary = mosse[-1]
	var d: Dictionary = JSON.parse_string(m["partita"])
	sistema(d, dati)
	g.partita = Partita.da_dizionario(d, dati, g.amb)
	g.scontro = null
	g.inseguimento = null
	g._bersaglio = ""
	g._documento_da_leggere = ""
	g._ultimo_tiro = {}
	g._interlocutore = ""
	g._con_azione = false
	g.attivo = clampi(int(m["attivo"]), 0, g.partita.gruppo.size() - 1)
	g.pagine = m["pagine"].duplicate()
	g.indice_pagina = g.pagine.size() - 1
	g._riga = 0
	_ripresa = true
	g._mostra_gioco()


## Quello che la correzione ha tolto dal modulo sparisce anche dalla partita.
static func sistema(d: Dictionary, dati: Dictionary) -> void:
	var luoghi: Dictionary = dati.get("luoghi", {})
	var casa: String = str(dati.get("inizio", {}).get("luogo", ""))
	for nome in d.get("posizioni", {}):
		if not luoghi.has(d["posizioni"][nome]):
			d["posizioni"][nome] = casa
	for k in [["indizi", "indizi"], ["documenti", "documenti"], ["visitati", "luoghi"], ["incontrati", "png"]]:
		var suoi: Variant = d.get(k[0], {})
		if typeof(suoi) == TYPE_DICTIONARY:
			for id in suoi.keys():
				if not dati.get(k[1], {}).has(id):
					suoi.erase(id)
	if not dati.get("png", {}).has(str(d.get("dialogo", {}).get("png", ""))):
		d["dialogo"] = {}
	# Un orologio nuovo parte da dove dice il modulo.
	for id in dati.get("orologi", {}):
		if not d.get("orologi", {}).has(id):
			d["orologi"][id] = int(dati["orologi"][id].get("valore", 0))
	for id in d.get("orologi", {}).keys():
		if not dati.get("orologi", {}).has(id):
			d["orologi"].erase(id)


# --- La striscia sopra il gioco ------------------------------------------------

func striscia() -> Control:
	var p: PanelContainer = Stile.pannello(Stile.PANNELLO, Stile.ACCENTO)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	p.add_child(r)
	var t: Label = Stile.etichetta("Partita di prova: non lascia traccia", 14, Stile.TENUE, 200)
	t.clip_text = true
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(t)
	_indietro = Stile.bottone("Una mossa indietro", "normale", Vector2(170, 40))
	_indietro.pressed.connect(indietro)
	r.add_child(_indietro)
	var quinte: Button = Stile.bottone("Dietro le quinte", "normale", Vector2(150, 40))
	quinte.pressed.connect(func(): g._apri_elenco("Dietro le quinte", dietro_le_quinte(), 0))
	r.add_child(quinte)
	var correggi: Button = Stile.bottone("Correggi qui", "primario", Vector2(130, 40))
	correggi.pressed.connect(func(): g._fine_prova())
	r.add_child(correggi)
	var fine: Button = Stile.bottone("Finisci la prova", "piatto", Vector2(140, 40))
	fine.pressed.connect(func():
		g._fine_prova()
		if editor.per_la_prova and not editor.modificato:
			editor.chiudi.emit())
	r.add_child(fine)
	return p


## Quello che chi gioca non vede: le azioni di questo luogo, perche' non
## compaiono, e che cosa danno. Prima quelle che mancano.
func dietro_le_quinte() -> Array:
	var p: Partita = g.partita
	var inv: Investigatore = g._inv()
	var qui: String = p.luogo_di(inv)
	var gruppi: Array = [[], [], [], []]
	for a in p.avventura.get("azioni", []):
		if str(a.get("luogo", "")) != qui and str(a.get("luogo", "")) != "":
			continue
		var nota: String = ""
		var quale: int = 0
		if a.get("una_volta", true) and p.azioni_fatte.has(a["id"]):
			nota = "Già fatta"
			quale = 2
		elif not p.valuta(a.get("condizione", {}), inv):
			# Le azioni senza luogo contano solo quando si vedono.
			if str(a.get("luogo", "")).is_empty():
				continue
			nota = "Non si vede. Manca: " + manca(p, a.get("condizione", {}), inv)
		elif p.nascosta(a):
			nota = "Nascosta: compare se ci pensano, o con «Riflettere»"
			quale = 1
		else:
			nota = "Si vede"
			quale = 3
		gruppi[quale].append({"titolo": str(a.get("etichetta", a["id"])), "testo": che_da(p.avventura, a), "nota": nota})
	for u in p.luogo(qui).get("uscite", []):
		if not p.valuta(u.get("condizione", {}), inv) or not p.appare(str(u.get("verso", ""))):
			var c: Dictionary = u.get("condizione", {})
			gruppi[0].append({"titolo": "Strada per %s" % nome_di(p.avventura, "luoghi", str(u.get("verso", ""))), "testo": "", "nota": "Non si vede. Manca: " + (manca(p, c, inv) if not p.valuta(c, inv) else "sapere che il posto esiste")})
	if p.chiuso(qui):
		gruppi[0].push_front({"titolo": "Il posto è chiuso", "testo": p.testo_chiuso(qui), "nota": ""})
	return gruppi[0] + gruppi[1] + gruppi[2] + gruppi[3]


static func nome_di(av: Dictionary, tabella: String, id: String) -> String:
	var v: Variant = av.get(tabella, {}).get(id, {}) if typeof(av.get(tabella, {})) == TYPE_DICTIONARY else {}
	return "«%s»" % (str(v.get("nome", v.get("titolo", id))) if typeof(v) == TYPE_DICTIONARY else id)


## In parole, che cosa manca perche' una condizione sia vera.
static func manca(p: Partita, c: Dictionary, inv: Investigatore) -> String:
	if p.valuta(c, inv):
		return ""
	if c.has("tutti"):
		return ", e ".join(c["tutti"].map(func(x): return manca(p, x, inv)).filter(func(x): return not x.is_empty()))
	if c.has("uno"):
		return ", oppure ".join(c["uno"].map(func(x): return manca(p, x, inv)))
	if c.has("non"):
		return "che non valga più: " + _detta(p.avventura, c["non"])
	return _detta(p.avventura, c)


static func _detta(av: Dictionary, c: Dictionary) -> String:
	for k in ["tutti", "uno"]:
		if c.has(k):
			return (", e " if k == "tutti" else ", oppure ").join(c[k].map(func(x): return _detta(av, x)))
	if c.has("non"):
		return "non " + _detta(av, c["non"])
	for k in c:
		var v: Variant = c[k]
		match k:
			"indizio": return "l'indizio " + nome_di(av, "indizi", str(v)) + da_dove(av, k, str(v))
			"fatto": return "il fatto «%s»" % str(v) + da_dove(av, k, str(v))
			"oggetto": return "l'oggetto «%s»" % str(v) + da_dove(av, k, str(v))
			"indizi_almeno": return "%d indizi fra %s" % [int(v.get("quanti", 1)), ", ".join(v.get("fra", []).map(func(x): return nome_di(av, "indizi", str(x))))]
			"visitato": return "essere stati in " + nome_di(av, "luoghi", str(v))
			"luogo": return "essere in " + nome_di(av, "luoghi", str(v))
			"qualcuno_in", "qualcuno_attivo": return "qualcuno in " + " o ".join(v.map(func(x): return nome_di(av, "luoghi", str(x))))
			"tutti_in": return "tutti in " + " o ".join(v.map(func(x): return nome_di(av, "luoghi", str(x))))
			"orologio": return "l'orologio %s almeno a %d" % [nome_di(av, "orologi", str(v[0])), int(v[1])]
			"ora_tra": return "l'orario fra le %s e le %s" % [v[0], v[1]]
			"dopo": return "il giorno %d dopo le %s" % [int(v[0]), v[1]]
			"prima": return "essere prima delle %s del giorno %d" % [v[1], int(v[0])]
			"giorno": return "il giorno %d" % int(v)
			"giorno_almeno": return "arrivare al giorno %d" % int(v)
			"giorno_settimana": return "che sia " + " o ".join(v.map(func(x): return str(x)))
			"minuti_almeno": return "che passino %s dall'inizio" % Partita.durata(int(v))
			"professione": return "un personaggio che fa: %s" % str(v)
			"abilita_almeno": return "%s almeno a %d" % [str(v[0]), int(v[1])]
	return JSON.stringify(c)


## Chi fa avere una cosa: la prima azione, evento o scontro che la da'.
static func da_dove(av: Dictionary, tipo: String, id: String) -> String:
	var cerco: String = "%s:%s" % [JSON.stringify(tipo), JSON.stringify(id)]
	for a in av.get("azioni", []):
		if JSON.stringify(a.get("esiti", {})).contains(cerco):
			var l: String = str(a.get("luogo", ""))
			return " (lo dà «%s»%s)" % [str(a.get("etichetta", a["id"])), "" if l.is_empty() else ", in " + nome_di(av, "luoghi", l)]
	for x in [["eventi", "un evento"], ["scontri", "uno scontro"], ["orologi", "un orologio"], ["inseguimenti", "un inseguimento"]]:
		if JSON.stringify(av.get(x[0], {})).contains(cerco):
			return " (lo dà %s)" % x[1]
	return " (non lo dà nessuno)"


## Che cosa puo' dare un'azione, in una riga.
static func che_da(av: Dictionary, a: Dictionary) -> String:
	var cose: Array = []
	var ferme: Array = [a.get("esiti", {})]
	while not ferme.is_empty():
		var n: Variant = ferme.pop_front()
		if typeof(n) == TYPE_ARRAY:
			ferme.append_array(n)
			continue
		if typeof(n) != TYPE_DICTIONARY:
			continue
		for k in n:
			var v: Variant = n[k]
			var detto: String = ""
			if k == "indizio" and typeof(v) == TYPE_STRING:
				detto = "l'indizio " + nome_di(av, "indizi", v)
			elif k == "documento" and typeof(v) == TYPE_STRING:
				detto = "il documento " + nome_di(av, "documenti", v)
			elif k == "oggetto" and typeof(v) == TYPE_STRING:
				detto = "l'oggetto «%s»" % v
			elif k == "sposta" and typeof(v) == TYPE_STRING:
				detto = "si va in " + nome_di(av, "luoghi", v)
			elif k == "scontro":
				detto = "uno scontro"
			elif k == "finale" and typeof(v) == TYPE_STRING:
				detto = "il finale «%s»" % v
			elif k == "fatto" and typeof(v) == TYPE_STRING:
				detto = "il fatto «%s»" % v
			elif k != "se" and k != "condizione":
				ferme.append(v)
			if not detto.is_empty() and not cose.has(detto):
				cose.append(detto)
	var tiro: String = ""
	if a.has("prova"):
		var ab: Array = a["prova"].get("abilita", [])
		tiro = "Tiro su %s. " % " o ".join(ab.map(func(x): return str(x))) if not ab.is_empty() else "Con un tiro. "
	return tiro + ("Può dare: %s." % ", ".join(cose.slice(0, 5)) if not cose.is_empty() else "")
