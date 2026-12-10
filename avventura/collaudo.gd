class_name Collaudo
extends RefCounted
## Gioca un'avventura molte volte con scelte a caso, per scoprire che cosa
## non si raggiunge mai, che cosa si raggiunge di rado e come finiscono le
## partite. Il rapporto() e' un dizionario da salvare in JSON: contiene i
## conti, le percentuali e, per le partite che non arrivano a un finale, le
## ultime righe del diario, cosi' da capire dove e perche' si sono fermate.

const ESEMPI_PER_ESITO := 4
const RIGHE_CODA := 10

var avventura: Dictionary
var amb: Ambientazione
var partite: int = 0
var _azioni: Dictionary = {}      # id -> {"partite": n, "volte": n, "successi": n}
var _indizi: Dictionary = {}      # id -> partite in cui e' stato trovato
var _luoghi: Dictionary = {}      # id -> partite in cui e' stato visitato
var _eventi: Dictionary = {}      # id -> partite in cui e' scattato
var _chiusure: Dictionary = {}    # esito -> partite
var _esempi: Dictionary = {}      # esito -> [partita con la coda del diario]
var _partite: Array = []          # una riga breve per partita
var _minuti_totali: int = 0
var _morti: int = 0
var _folli: int = 0
var _san_persa: int = 0
var _investigatori: int = 0


func _init(av: Dictionary, ambientazione: Ambientazione) -> void:
	avventura = av
	amb = ambientazione


## Compatibile con le prove e con gli strumenti: n partite, il riassunto.
static func esegui(av: Dictionary, ambientazione: Ambientazione, n: int = 200) -> Dictionary:
	var c := Collaudo.new(av, ambientazione)
	for i in range(n):
		c.gioca(i + 1)
	return c.riassunto()


## Una partita, col seme dato.
func gioca(seme: int) -> void:
	var limiti: Dictionary = avventura.get("collaudo", {})
	var massimo_minuti: int = int(limiti.get("minuti", 24 * 60))
	var massimo_passi: int = int(limiti.get("passi", 400))
	var dadi := Dadi.new(seme)
	var gruppo: Array = []
	for scheda in avventura.get("investigatori", []):
		var dati: Dictionary = scheda.duplicate(true)
		dati["fortuna"] = (dadi.d(6) + dadi.d(6) + dadi.d(6)) * 5
		gruppo.append(Investigatore.crea(dati, amb))
	if gruppo.is_empty():
		gruppo.append(Investigatore.crea({"nome": "Prova", "caratteristiche": {"FOR": 50, "COS": 50, "TAG": 50, "DES": 50, "FAS": 50, "INT": 50, "POT": 50, "IST": 50}, "fortuna": 50}, amb))
	var p: Partita = Partita.nuova(avventura, amb, gruppo, dadi)
	var esito: String = "limite di mosse"
	var passi: int = 0
	var azioni_qui: Dictionary = {}
	while passi < massimo_passi:
		passi += 1
		if not p.finale.is_empty():
			esito = "finale: " + p.finale
			break
		if not p.inseguimento_richiesto.is_empty():
			var corsa: Inseguimento = Inseguimento.avvia(p, p.inseguimento_richiesto)
			var mosse: int = 0
			while not corsa.finito and mosse < 300:
				mosse += 1
				var scelte_corsa: Array = corsa.opzioni()
				corsa.scegli(scelte_corsa[dadi.d(scelte_corsa.size()) - 1] if not scelte_corsa.is_empty() else {})
			continue
		if not p.scontro_richiesto.is_empty():
			var s: Scontro = Scontro.avvia(p, p.scontro_richiesto)
			var scelte: int = 0
			while not s.finito and scelte < 300:
				scelte += 1
				var possibili: Array = s.opzioni()
				# Quasi sempre come un giocatore sensato (attacca con l'arma
				# migliore, schiva); ogni tanto a caso, per provare il resto.
				s.scegli(Collaudo.scelta_sensata(s, possibili) if dadi.d(4) > 1 else possibili[dadi.d(possibili.size()) - 1])
			continue
		var vivi: Array = gruppo.filter(func(m): return m.puo_agire())
		if vivi.is_empty() and p.in_sospeso.is_empty():
			# Come fa il gioco: il tempo passa finche' qualcuno si riprende,
			# o l'avventura finisce.
			p.sblocca()
			vivi = gruppo.filter(func(m): return m.puo_agire())
			if not p.finale.is_empty():
				continue
		if vivi.is_empty() and p.in_sospeso.is_empty():
			esito = "nessuno in grado di agire"
			break
		if p.minuti > massimo_minuti:
			esito = "oltre il tempo massimo di gioco"
			break
		if not p.in_sospeso.is_empty():
			p.accetta_sospeso()
			continue
		var inv: Investigatore = vivi[dadi.d(vivi.size()) - 1]
		# Le azioni di regola (cure, riposo) non misurano l'avventura.
		var azioni: Array = p.azioni_disponibili(inv).filter(func(a): return not a.get("regola", false))
		# Le azioni "rare" (rinunciare, tornare a casa) chiuderebbero subito
		# quasi tutte le partite a caso: si scelgono di rado.
		if dadi.d(40) > 1:
			azioni = azioni.filter(func(a): return not a.get("rara", false))
		var uscite: Array = p.uscite(inv)
		if azioni.is_empty() and uscite.is_empty():
			esito = "vicolo cieco in " + p.luogo_di(inv)
			break
		if not azioni.is_empty() and (uscite.is_empty() or dadi.d(4) > 1):
			var a: Dictionary = azioni[dadi.d(azioni.size()) - 1]
			var indizi_prima: int = p.indizi.size()
			var fatti_prima: int = p.fatti.size()
			var oggetti_prima: int = _oggetti(gruppo)
			p.esegui(a["id"], inv)
			var r: Dictionary = _azioni.get(a["id"], {"partite": 0, "volte": 0, "con_effetto": 0})
			r["volte"] += 1
			if p.indizi.size() > indizi_prima or p.fatti.size() > fatti_prima or _oggetti(gruppo) > oggetti_prima:
				r["con_effetto"] += 1
			if not azioni_qui.has(a["id"]):
				azioni_qui[a["id"]] = true
				r["partite"] += 1
			_azioni[a["id"]] = r
		else:
			p.muovi(inv, uscite[dadi.d(uscite.size()) - 1]["verso"], dadi.d(4) > 1)
	if not p.finale.is_empty():
		esito = "finale: " + p.finale
	# Conti
	partite += 1
	_chiusure[esito] = _chiusure.get(esito, 0) + 1
	_minuti_totali += p.minuti
	for id in p.indizi:
		_indizi[id] = _indizi.get(id, 0) + 1
	for id in p.visitati:
		_luoghi[id] = _luoghi.get(id, 0) + 1
	for id in p.eventi_scattati:
		_eventi[id] = _eventi.get(id, 0) + 1
	var morti: int = 0
	var folli: int = 0
	var san: int = 0
	for m in gruppo:
		_investigatori += 1
		if m.morto:
			morti += 1
		if m.follia_indefinita or m.follia_permanente:
			folli += 1
		san += maxi(0, m.san_iniziale - m.san)
	_morti += morti
	_folli += folli
	_san_persa += san
	var riga: Dictionary = {"seme": seme, "esito": esito, "minuti": p.minuti, "passi": passi, "indizi": p.indizi.size(), "luogo": p.luogo_di(gruppo[0]), "morti": morti, "folli": folli}
	_partite.append(riga)
	var esempi: Array = _esempi.get(esito, [])
	if esempi.size() < ESEMPI_PER_ESITO:
		var coda: Array = []
		for v in p.diario.slice(maxi(0, p.diario.size() - RIGHE_CODA)):
			coda.append("%s: %s" % [v.get("tipo", ""), str(v.get("testo", "")).left(220)])
		var esempio: Dictionary = riga.duplicate()
		esempio["fatti"] = p.fatti.keys()
		esempio["ultime_righe_del_diario"] = coda
		esempi.append(esempio)
		_esempi[esito] = esempi


func _oggetti(gruppo: Array) -> int:
	var n: int = 0
	for m in gruppo:
		n += m.oggetti.size()
	return n


## Il riassunto breve che mostrano l'editor e gli strumenti.
func riassunto() -> Dictionary:
	return {"partite": partite, "chiusure": _chiusure, "minuti_medi": _minuti_totali / maxi(partite, 1), "mai": _mai(), "rari": _rari()}


func _mai() -> Array:
	var mai: Array = []
	for a in avventura.get("azioni", []):
		if not _azioni.has(a["id"]):
			mai.append("azione %s" % a["id"])
	for id in avventura.get("indizi", {}):
		if not _indizi.has(id):
			mai.append("indizio %s" % id)
	for id in avventura.get("luoghi", {}):
		if not _luoghi.has(id):
			mai.append("luogo %s" % id)
	return mai


## Quello che si raggiunge in meno di una partita su venti.
func _rari() -> Array:
	var rari: Array = []
	var soglia: float = partite * 0.05
	for id in _indizi:
		if _indizi[id] < soglia:
			rari.append("indizio %s (%d%%)" % [id, _percento(_indizi[id])])
	for id in _luoghi:
		if _luoghi[id] < soglia:
			rari.append("luogo %s (%d%%)" % [id, _percento(_luoghi[id])])
	return rari


func _percento(n: int) -> int:
	return roundi(100.0 * n / maxi(partite, 1))


## Il rapporto completo, da salvare in JSON e dare a chi deve correggere
## l'avventura.
func rapporto() -> Dictionary:
	var finali: Dictionary = {}
	var altre: Dictionary = {}
	for esito in _chiusure:
		if esito.begins_with("finale: "):
			finali[esito.substr(8)] = {"partite": _chiusure[esito], "percento": _percento(_chiusure[esito])}
		else:
			altre[esito] = {"partite": _chiusure[esito], "percento": _percento(_chiusure[esito])}
	var azioni: Array = []
	for a in avventura.get("azioni", []):
		var r: Dictionary = _azioni.get(a["id"], {"partite": 0, "volte": 0, "con_effetto": 0})
		azioni.append({"id": a["id"], "luogo": a.get("luogo", ""), "etichetta": a.get("etichetta", ""), "partite_percento": _percento(r["partite"]), "volte": r["volte"], "con_effetto": r["con_effetto"]})
	var indizi: Array = []
	for id in avventura.get("indizi", {}):
		indizi.append({"id": id, "titolo": avventura["indizi"][id].get("titolo", ""), "trovato_percento": _percento(_indizi.get(id, 0))})
	var luoghi: Array = []
	for id in avventura.get("luoghi", {}):
		luoghi.append({"id": id, "nome": avventura["luoghi"][id].get("nome", ""), "visitato_percento": _percento(_luoghi.get(id, 0))})
	var finali_mai: Array = []
	for f in avventura.get("finali", []):
		if not finali.has(f.get("id", "")):
			finali_mai.append(f.get("id", ""))
	return {
		"tipo": "rapporto di collaudo Cthulhu",
		"spiegazione": "Partite giocate dal computer con scelte a caso tra le azioni e le uscite disponibili (le azioni 'rare' una volta su quaranta, gli scontri con mosse a caso). Non misura quanto e' divertente l'avventura: dice che cosa si raggiunge, quanto spesso, e dove le partite si fermano. Le partite senza finale hanno le ultime righe del diario negli esempi.",
		"avventura": {"id": avventura.get("id", ""), "titolo": avventura.get("titolo", "")},
		"data": Time.get_datetime_string_from_system(),
		"partite": partite,
		"durata_media_minuti": _minuti_totali / maxi(partite, 1),
		"finali": finali,
		"finali_mai_raggiunti": finali_mai,
		"altre_chiusure": altre,
		"investigatori": {"morti_percento": _percento_su(_morti, _investigatori), "folli_percento": _percento_su(_folli, _investigatori), "sanita_persa_media": snappedf(float(_san_persa) / maxi(_investigatori, 1), 0.1)},
		"mai_raggiunti": _mai(),
		"raggiunti_di_rado": _rari(),
		"esempi_per_chiusura": _esempi,
		"azioni": azioni,
		"indizi": indizi,
		"luoghi": luoghi,
		"eventi_mai_scattati": avventura.get("eventi", []).map(func(e): return str(e.get("id", ""))).filter(func(id): return not id.is_empty() and not _eventi.has(id)),
		"partite_una_per_una": _partite,
	}


func _percento_su(n: int, totale: int) -> int:
	return roundi(100.0 * n / maxi(totale, 1))


## In uno scontro: schivare quando si deve rispondere, altrimenti colpire
## con l'arma che fa piu' danno (o sparare un colpo solo, mirato se si puo').
static func scelta_sensata(s: Scontro, opzioni: Array) -> Dictionary:
	if opzioni.is_empty():
		return {}
	var migliore: Dictionary = opzioni[0]
	var punti: float = -1.0
	for o in opzioni:
		var valore: float = -1.0
		if o.has("risposta"):
			valore = 5.0 if o["risposta"] == Combattimento.SCHIVATA else 1.0
		elif o.get("azione", "") == "spara" and int(o.get("colpi", 1)) == 1:
			valore = 10.0 + (5.0 if o.get("mirato", false) else 0.0)
		elif o.get("azione", "") == "attacca":
			var inv: Investigatore = s._investigatore(s.attesa.get("chi", ""))
			var arma: Dictionary = s._arma(inv, o["arma"]) if inv != null else {}
			var danno: String = str(arma.get("danno", "1D3"))
			if Prove.gurps() and inv != null:
				var pg := GurpsPersonaggio.new()
				pg.ST = inv.car("ST")
				danno = pg.risolvi_danno(danno)
			valore = 3.0 + float(Dadi.massimo(danno)) + (5.0 if o.get("mirato", false) else 0.0)
		elif o.get("azione", "") == "libera":
			valore = 50.0
		if valore > punti:
			punti = valore
			migliore = o
	return migliore
