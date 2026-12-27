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
## true: gruppi che ragionano (gruppo_prova.gd); false: scelte a caso.
var ragionano: bool = false
var _blocchi: Dictionary = {}     # "tipo:id" -> {"tipo", "id", "perche": {}, "partite", "mosse", "minuti", "dove": {}}
var _fermi: Dictionary = {}       # luogo -> {"partite", "resta": {}}
var _provate: Dictionary = {}     # azione -> partite in cui qualcuno l'ha tentata
var _riuscite: Dictionary = {}
var _per_stile: Dictionary = {}
var _scontri: Dictionary = {}     # scontro -> quante volte
var _letali: Dictionary = {}      # scontro -> quante volte il gruppo resta a terra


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
	# Al tavolo si gioca in quattro o cinque, non con tutti i personaggi pronti.
	while ragionano and gruppo.size() > 5:
		gruppo.remove_at(dadi.d(gruppo.size()) - 1)
	if gruppo.is_empty():
		gruppo.append(Investigatore.crea({"nome": "Prova", "caratteristiche": {"FOR": 50, "COS": 50, "TAG": 50, "DES": 50, "FAS": 50, "INT": 50, "POT": 50, "IST": 50}, "fortuna": 50}, amb))
	var p: Partita = Partita.nuova(avventura, amb, gruppo, dadi)
	var esito: String = "limite di mosse"
	var passi: int = 0
	var azioni_qui: Dictionary = {}
	var g: GruppoProva = GruppoProva.new(p, dadi, GruppoProva.STILI[seme % 3]) if ragionano else null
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
			var quale: String = str(p.scontro_richiesto)
			var in_piedi: int = gruppo.filter(func(m): return m.puo_agire()).size()
			var s: Scontro = Scontro.avvia(p, p.scontro_richiesto)
			var scelte: int = 0
			while not s.finito and scelte < 300:
				scelte += 1
				var possibili: Array = s.opzioni()
				# Quasi sempre come un giocatore sensato (attacca con l'arma
				# migliore, schiva); ogni tanto a caso, per provare il resto.
				s.scegli(GruppoProva.scelta_scontro(s, possibili) if g != null else Collaudo.scelta_sensata(s, possibili) if dadi.d(4) > 1 else possibili[dadi.d(possibili.size()) - 1])
			_scontri[quale] = _scontri.get(quale, 0) + 1
			if gruppo.filter(func(m): return m.puo_agire()).size() * 3 <= in_piedi:
				_letali[quale] = _letali.get(quale, 0) + 1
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
		if g != null:
			g.osserva()
			var fine: String = g.gioca()
			if not fine.is_empty():
				esito = fine
				break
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
	if g != null:
		_conta_gruppo(g, esito, p)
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


## Dove si e' girato a vuoto, che cosa si e' tentato: una volta per partita.
func _conta_gruppo(g: GruppoProva, esito: String, p: Partita) -> void:
	for id in g.provate:
		_provate[id] = _provate.get(id, 0) + 1
	for id in g.riuscite:
		_riuscite[id] = _riuscite.get(id, 0) + 1
	var qui: Dictionary = _per_stile.get(g.stile, {})
	qui[esito] = qui.get(esito, 0) + 1
	_per_stile[g.stile] = qui
	var visti: Dictionary = {}
	for b in g.blocchi:
		if b["tipo"] in ["riflessione", ""]:
			continue
		var k: String = "%s:%s" % [b["tipo"], b["id"]]
		var v: Dictionary = _blocchi.get(k, {"tipo": b["tipo"], "id": b["id"], "perche": {}, "partite": 0, "volte": 0, "mosse": 0, "minuti": 0, "dove": {}})
		v["volte"] += 1
		v["mosse"] += b["mosse"]
		v["minuti"] += b["minuti"]
		v["perche"][b["perche"]] = v["perche"].get(b["perche"], 0) + 1
		v["dove"][b["dove"]] = v["dove"].get(b["dove"], 0) + 1
		if not visti.has(k):
			visti[k] = true
			v["partite"] += 1
		_blocchi[k] = v
	if esito.begins_with("bloccati in ") or esito.begins_with("vicolo cieco in "):
		var l: String = esito.get_slice(" in ", 1)
		var v: Dictionary = _fermi.get(l, {"partite": 0, "resta": {}})
		v["partite"] += 1
		for x in g.resta:
			var r: Dictionary = v["resta"].get(x["id"], {})
			r[x["perche"]] = r.get(x["perche"], 0) + 1
			v["resta"][x["id"]] = r
		_fermi[l] = v


## "il 7%", "l'8%", "nessuno": come si dice.
static func _quota(n: int, davanti: String = "il") -> String:
	var vocale: bool = n in [8, 11] or (n >= 80 and n < 90)
	return {"il": "l'" if vocale else "il ", "Il": "L'" if vocale else "Il "}[davanti] + "%d%%" % n


static func _breve(t: String, n: int) -> String:
	return t if t.length() <= n else t.left(n).rsplit(" ", true, 1)[0] + "..."


static func quanto_dura(m: int) -> String:
	return Partita.durata(m) if m < 2880 else "%d giorni" % roundi(m / 1440.0)


static func _tra_virgolette(t: String) -> String:
	return t if t.begins_with("«") else "«%s»" % t


static func _piu_spesso(d: Dictionary) -> String:
	var k: Array = d.keys()
	k.sort_custom(func(a, b): return d[a] > d[b])
	return str(k[0]) if not k.is_empty() else ""


func _nome_azione(id: String) -> String:
	for a in avventura.get("azioni", []):
		if a["id"] == id:
			return "«%s» in %s" % [str(a.get("etichetta", id)).left(60), _nome_luogo(str(a.get("luogo", "")))] if not str(a.get("luogo", "")).is_empty() else "«%s»" % str(a.get("etichetta", id)).left(60)
	return id


func _nome_luogo(id: String) -> String:
	return "«%s»" % avventura.get("luoghi", {}).get(id, {}).get("nome", id)


## Le tre domande di chi scrive: come finisce, dove ci si blocca, che cosa
## sfugge. Ogni riga: {"livello", "testo", "perche", "sezione", "id", ...},
## come quelle del verificatore.
func giudizio() -> Dictionary:
	var riga := func(livello: int, testo: String, perche: String, sezione: String, id: String) -> Dictionary:
		return {"livello": livello, "categoria": "", "testo": testo, "perche": perche, "sezione": sezione, "id": id, "rimedi": []}
	var fine: Array = []
	var stili := func(esito: String) -> String:
		var parti: Array = []
		for s in GruppoProva.STILI:
			var tot: int = 0
			for e in _per_stile.get(s, {}):
				tot += _per_stile[s][e]
			if tot > 0:
				parti.append("%s %d%%" % [s, roundi(100.0 * _per_stile[s].get(esito, 0) / tot)])
		return "Gruppi " + ", ".join(parti) + "." if not parti.is_empty() else ""
	var esiti: Array = _chiusure.keys()
	esiti.sort_custom(func(a, b): return _chiusure[a] > _chiusure[b])
	for e in esiti:
		var quota: String = "%d%%" % _percento(_chiusure[e])
		if e.begins_with("finale: "):
			var id: String = e.substr(8)
			var f: Array = avventura.get("finali", []).filter(func(x): return str(x.get("id", "")) == id)
			fine.append(riga.call(2, "%s  %s" % [quota, "Finale «%s»" % id.trim_prefix("fin_").replace("_", " ") if id != "_perduti" else "Tutti morti o impazziti"], ("%s %s" % [stili.call(e), _breve(str(f[0].get("testo", "")), 150) if not f.is_empty() else ""]).strip_edges(), "finali" if not f.is_empty() else "", id))
		else:
			var l: String = e.get_slice(" in ", 1)
			fine.append(riga.call(0, "%s  %s" % [quota, ("Il gruppo si arrende in " if e.begins_with("bloccati") else "Vicolo cieco in ") + _nome_luogo(l) if avventura.get("luoghi", {}).has(l) else e.left(1).to_upper() + e.substr(1)], stili.call(e), "luoghi" if avventura.get("luoghi", {}).has(l) else "", l))
	for f in avventura.get("finali", []):
		if not _chiusure.has("finale: " + str(f.get("id", ""))) and str(f.get("id", "")) != "sconfitta":
			fine.append(riga.call(1, "0%%  Finale «%s»" % str(f.get("id", "")).trim_prefix("fin_").replace("_", " "), "In queste partite nessuno ci è arrivato. " + _breve(str(f.get("testo", "")), 120), "finali", str(f.get("id", ""))))
	var fermi: Array = []
	for l in _fermi:
		var cose: Array = _fermi[l]["resta"].keys()
		cose.sort_custom(func(a, b): return _somma(_fermi[l]["resta"][a]) > _somma(_fermi[l]["resta"][b]))
		var restava: Array = []
		for id in cose.slice(0, 2):
			restava.append("%s%s" % [_nome_azione(id), {"nascosta": " (nascosta)", "tiro": " (il tiro non riesce)", "ora": " (ma solo a una certa ora, e niente lo dice)"}.get(_piu_spesso(_fermi[l]["resta"][id]), "")])
		fermi.append([10000 + _fermi[l]["partite"], riga.call(0 if _percento(_fermi[l]["partite"]) >= 5 else 1, "%s dei gruppi si ferma in %s e non sa più che fare." % [_quota(_percento(_fermi[l]["partite"]), "Il"), _nome_luogo(l)],
			"Da lì si poteva ancora fare: %s." % ", ".join(restava) if not restava.is_empty() else "Da lì non c'era più niente da fare né un altro posto dove andare: serve una strada per tornare indietro.", "azioni" if not cose.is_empty() else "luoghi", cose[0] if not cose.is_empty() else l)])
	for k in _blocchi:
		var b: Dictionary = _blocchi[k]
		var quota: int = _percento(b["partite"])
		if quota < 4:
			continue
		var cosa: String = {"azione": "finché non prova %s" % _nome_azione(b["id"]), "luogo": "finché non va in %s" % _nome_luogo(b["id"]), "attesa": "finché non passa il tempo"}.get(b["tipo"], "")
		var perche: String = {"nascosta": "È un'azione nascosta: falla suggerire da un indizio o da una persona, o mostrala.",
			"tiro": "Il tiro fallisce spesso: abbassa la difficoltà, aggiungi un'abilità o un'altra strada.",
			"dopo": "Diventa possibile quando ci sono già passati, e niente dice di tornare lì.",
			"strada": "La strada si apre dopo, e niente dice che adesso si può passare.",
			"tempo": "Aspetta un orario o un orologio: un accenno di quando tornare aiuta."}.get(_piu_spesso(b["perche"]), "Niente di quello che hanno scoperto ne parla: fai nominare il posto da un indizio.")
		fermi.append([quota * b["mosse"] / maxi(b["volte"], 1), riga.call(1 if quota >= 15 else 2, "%s dei gruppi gira a vuoto %s." % [_quota(quota, "Il"), cosa],
			"%d mosse perse, %s nella storia, quasi sempre in %s. %s" % [b["mosse"] / maxi(b["volte"], 1), quanto_dura(b["minuti"] / maxi(b["volte"], 1)), _nome_luogo(_piu_spesso(b["dove"])), perche], {"azione": "azioni"}.get(b["tipo"], "luoghi"), b["id"])])
	fermi.sort_custom(func(a, b): return a[0] > b[0])
	return {"fine": fine, "fermi": fermi.map(func(x): return x[1]), "sfugge": _che_sfugge(riga)}


static func _somma(d: Dictionary) -> int:
	var n: int = 0
	for k in d:
		n += d[k]
	return n


## Gli indizi che meno di sei gruppi su dieci trovano, e a che punto si perdono.
func _che_sfugge(riga: Callable) -> Array:
	var v := Verificatore.new(avventura, amb)
	v._prepara()
	var elenco: Array = []
	for i in avventura.get("indizi", {}):
		var quota: int = _percento(_indizi.get(i, 0))
		if quota >= 60:
			continue
		var perche: String = "Nessuna azione lo dà direttamente."
		var meglio: int = -1
		var azione: String = ""
		for k in v._produttori.get("indizio:" + i, []):
			var f: Dictionary = v.fonti[k]
			if f["tipo"] != "azione":
				perche = "Arriva da %s." % {"evento": "un evento", "scontro": "uno scontro vinto", "orologio": "un orologio"}.get(f["tipo"], "un'altra parte")
				continue
			var tentata: int = _provate.get(f["id"], 0)
			if tentata > meglio:
				meglio = tentata
				azione = f["id"]
				var arriva: int = maxi(_percento(_luoghi.get(f["luogo"], 0)), _percento(tentata)) if not f["luogo"].is_empty() else 100
				perche = "Lo dà %s: ci arriva %s, la prova %s, riesce %s." % [_nome_azione(f["id"]), _quota(arriva), _quota(_percento(tentata)), _quota(_percento(_riuscite.get(f["id"], 0)))]
				if _percento(_riuscite.get(f["id"], 0)) - quota >= 15:
					perche += " Ma anche riuscendo spesso non esce: dipende da quanto è buono il tiro, o da una condizione."
		elenco.append([quota, riga.call(1 if quota < 25 else 2, "%s: %s" % [_tra_virgolette(str(avventura["indizi"][i].get("titolo", i))), "non lo trova nessuno." if quota == 0 else "lo trova %s dei gruppi." % _quota(quota)], perche, "azioni" if not azione.is_empty() else "indizi", azione if not azione.is_empty() else i)])
	for l in avventura.get("luoghi", {}):
		var quota: int = _percento(_luoghi.get(l, 0))
		if quota < 25:
			elenco.append([quota, riga.call(1 if quota < 5 else 2, "%s: %s" % [_nome_luogo(l), "non ci arriva nessuno." if quota == 0 else "ci arriva %s dei gruppi." % _quota(quota)], "", "luoghi", l)])
	elenco.sort_custom(func(a, b): return a[0] < b[0])
	return elenco.map(func(x): return x[1])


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
		"tipo": "rapporto di collaudo",
		"giocatori": "gruppi che ragionano" if ragionano else "scelte a caso",
		"giudizio": giudizio() if ragionano else {},
		"finali_per_tipo_di_gruppo": _per_stile,
		"spiegazione": "Partite giocate dal computer da gruppi che ragionano: vedono solo quello che la schermata mostra, provano le cose nuove, seguono gli indizi che nominano un posto, tornano dove avevano lasciato qualcosa; dopo 45 mosse senza niente di nuovo si arrendono. giudizio.fermi dice dove girano a vuoto e che cosa li sblocca." if ragionano else "Partite giocate dal computer con scelte a caso tra le azioni e le uscite disponibili (le azioni 'rare' una volta su quaranta, gli scontri con mosse a caso). Non misura quanto e' divertente l'avventura: dice che cosa si raggiunge, quanto spesso, e dove le partite si fermano. Le partite senza finale hanno le ultime righe del diario negli esempi.",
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
		if o.has("arma") and o.has("bersaglio") and s._creatura(o["bersaglio"]) != null:
			# Dopo un colpo si capisce se quell'arma serve a qualcosa.
			var chi: Investigatore = s._investigatore(s.attesa.get("chi", ""))
			if chi != null:
				valore *= {"niente": 0.01, "uno": 0.2, "minimo": 0.3, "meta": 0.6, "doppio": 1.8}.get(Difese.effetto(s._creatura(o["bersaglio"]), s._arma(chi, o["arma"])), 1.0)
		if valore > punti:
			punti = valore
			migliore = o
	return migliore
