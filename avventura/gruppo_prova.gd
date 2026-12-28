class_name GruppoProva
extends RefCounted
## Un gruppo di giocatori che ragiona, per le partite di prova: guarda quello
## che la schermata mostra, prova le cose nuove, manda chi e' piu' bravo,
## segue gli indizi che nominano un posto, torna dove aveva lasciato qualcosa.
## Non sa niente che non abbia visto: quando gira a vuoto, girerebbe a vuoto
## anche un gruppo vero, e si annota dove, quanto e che cosa l'ha sbloccato.

const STILI := ["scrupolosi", "curiosi", "diretti"]
const A_VUOTO := 6          # mosse senza sapere che fare: il gruppo e' bloccato
const SI_ARRENDE := 40      # e qui chiede aiuto al Master

var p: Partita
var stile: String
var blocchi: Array = []     # [{"perche", "tipo", "id", "mosse", "minuti", "dove"}]
var provate: Dictionary = {}    # azione -> quante volte
var riuscite: Dictionary = {}
var resta: Array = []       # al momento di arrendersi: [{"id", "perche"}]
var _d: Dadi
var _viste: Dictionary = {}     # azione vista e non fatta -> luogo
var _provata_da: Dictionary = {}
var _caldi: Dictionary = {}     # luogo nominato da qualcosa di appena scoperto
var _lasciate: Dictionary = {}  # luogo -> azioni possibili quando se n'e' andato
var _ultima_visita: Dictionary = {}
var _riflessioni: Dictionary = {}
var _chiusi: Dictionary = {}    # posti trovati chiusi: ci si torna quando aprono
var _letto: int = 0
var _prima: Array = []
var _vuoto: int = 0
var _minuti_vuoto: int = 0
var _giro_vuoto: Dictionary = {}
var _mossa: int = 0
var _ferme: int = 0         # mosse dall'ultima novita', anche quelle con una meta
var _personali: Dictionary = {}
var _passaggi: Dictionary = {}  # luogo -> [azione che porta altrove, "verso"]
var _letto_qui: Dictionary = {} # luogo -> radici delle parole lette mentre si era li'
var _intuite: Dictionary = {}   # azione nascosta -> le e' venuta in mente?
var _ultima: Dictionary = {}    # l'ultima cosa fatta: {"tipo", "id", "perche"}
var _parole: Dictionary = {}    # luogo -> parole che lo fanno riconoscere
var _chiude: Dictionary = {}
var _attese: Dictionary = {}    # azioni che fanno solo passare il tempo
var _indizi_noti: int = 0
var _aspettato: int = -100000
var _verso_meta: Dictionary = {}    # luogo -> passi fatti per arrivarci dall'ultima novita'
var _a_vuoto_qui: Dictionary = {}   # luogo -> quante volte l'hanno trovato chiuso o deserto


func _init(partita: Partita, dadi: Dadi, quale: String) -> void:
	p = partita
	_d = dadi
	stile = quale
	p.indagine_libera = p.avventura.get("azioni", []).any(func(a): return a.get("nascosta", false))
	_impara_i_nomi()
	for a in p.avventura.get("azioni", []):
		var c: String = JSON.stringify(a.get("condizione", {}))
		if c.contains("professione") or c.contains("abilita_almeno") or c.contains("\"oggetto\""):
			_personali[a["id"]] = true
		for ramo in ["sempre", "successo"]:
			for e in a.get("esiti", {}).get(ramo, []):
				if typeof(e) == TYPE_DICTIONARY and e.has("sposta") and not e.has("se") and not a.get("luogo", "") == "":
					_passaggi[a["luogo"]] = _passaggi.get(a["luogo"], []) + [[a, str(e["sposta"])]]
		for ramo in a.get("esiti", {}):
			if typeof(a["esiti"][ramo]) == TYPE_ARRAY and a["esiti"][ramo].any(func(e): return typeof(e) == TYPE_DICTIONARY and e.has("finale")):
				_chiude[a["id"]] = true
		if _solo_attesa(a):
			_attese[a["id"]] = true
	_prima = _firma()


## "Vai a dormire", "Lascia passare i giorni": non e' una cosa da provare
## appena la si vede, si fa quando non c'e' altro o quando e' ora.
static func _solo_attesa(a: Dictionary) -> bool:
	var aspetta: bool = false
	for ramo in a.get("esiti", {}):
		for e in a["esiti"][ramo]:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			if e.has("aspetta_fino"):
				aspetta = true
			elif ["fatto", "indizio", "oggetto", "documento", "finale", "scontro", "incontra"].any(func(k): return e.has(k)):
				return false
	return aspetta


## Le parole dei nomi, senza quelle che stanno in troppi luoghi. Un luogo si
## riconosce anche dal nome di chi ci sta.
func _impara_i_nomi() -> void:
	var luoghi: Dictionary = p.avventura.get("luoghi", {})
	var quanti: Dictionary = {}
	for l in luoghi:
		var sue: Dictionary = {}
		for w in Verificatore.parole(str(luoghi[l].get("nome", ""))):
			if w.length() >= 4:
				sue[w] = true
		_parole[l] = sue
		for w in sue:
			quanti[w] = int(quanti.get(w, 0)) + 1
	for l in _parole:
		for w in _parole[l].keys():
			if quanti[w] > 1:
				_parole[l].erase(w)
	for a in p.avventura.get("azioni", []):
		var l: String = str(a.get("luogo", ""))
		if not str(a.get("con", "")).is_empty() and _parole.has(l):
			for w in Verificatore.parole(str(p.avventura.get("png", {}).get(a["con"], {}).get("nome", ""))):
				if w.length() >= 5:
					_parole[l][w] = true


func _firma() -> Array:
	var oggetti: int = 0
	for m in p.gruppo:
		oggetti += m.oggetti.size()
	return [p.indizi.size(), p.fatti.size(), oggetti, p.visitati.size(), p.finale]


## Dopo ogni mossa: e' cambiato qualcosa? Che posti nomina quello che si e' letto?
func osserva() -> void:
	_mossa += 1
	var nuove: Dictionary = {}
	for v in p.diario.slice(mini(_letto, p.diario.size())):
		if str(v.get("tipo", "")) not in ["azione", "spostamento", "tiro"]:
			for w in Verificatore.parole(str(v.get("testo", ""))):
				if w.length() >= 4:
					nuove[w] = true
	_letto = p.diario.size()
	var dove: String = p.luogo_di(_capo()) if _capo() != null else ""
	var li: Dictionary = _letto_qui.get(dove, {})
	for w in nuove:
		li[w.left(5)] = true
	_letto_qui[dove] = li
	if p.indizi.size() > _indizi_noti:
		var ids: Array = p.indizi.keys() if typeof(p.indizi) == TYPE_DICTIONARY else p.indizi
		for i in ids.slice(_indizi_noti):
			var voce: Dictionary = p.avventura.get("indizi", {}).get(i, {})
			for w in Verificatore.parole("%s %s" % [voce.get("titolo", ""), voce.get("testo", "")]):
				nuove[w] = true
		_indizi_noti = p.indizi.size()
	var ora: Array = _firma()
	# Provare una cosa mai provata e' gia' una novita', anche se non porta a niente.
	if ora == _prima and not _ultima.get("nuova", false):
		_ferme += 1
		if _ultima.get("persa", false):
			_vuoto += 1
		return
	_ferme = 0
	_verso_meta = {}
	if _vuoto >= A_VUOTO and p.finale.is_empty():
		var luoghi: Array = _giro_vuoto.keys()
		luoghi.sort_custom(func(a, b): return _giro_vuoto[a] > _giro_vuoto[b])
		blocchi.append({"tipo": _ultima.get("tipo", ""), "id": _ultima.get("id", ""), "perche": _ultima.get("perche", ""), "mosse": _vuoto, "minuti": p.minuti - _minuti_vuoto, "dove": luoghi[0] if not luoghi.is_empty() else ""})
	_prima = ora
	_vuoto = 0
	_minuti_vuoto = p.minuti
	_giro_vuoto = {}
	for l in _parole:
		if l != dove and _parole[l].keys().any(func(w): return nuove.has(w)):
			_caldi[l] = _mossa


func _capo() -> Investigatore:
	var vivi: Array = p.gruppo.filter(func(m): return m.puo_agire())
	if vivi.is_empty():
		return null
	var turno: Investigatore = p.prossimo_di_turno()
	return turno if turno != null else vivi[0]


## Una mossa. "" se si va avanti, o com'e' finita.
func gioca() -> String:
	var capo: Investigatore = _capo()
	if capo == null:
		return "nessuno in grado di agire"
	var qui: String = p.luogo_di(capo)
	_ultima_visita[qui] = _mossa
	_caldi.erase(qui)
	if _vuoto > 0:
		_giro_vuoto[qui] = int(_giro_vuoto.get(qui, 0)) + 1
	var insieme: Array = p.insieme_a(capo).filter(func(m): return m.puo_agire())
	if insieme.is_empty():
		insieme = [capo]
	# Che cosa si vede qui, e chi lo puo' fare.
	var chi: Dictionary = {}
	var azioni: Dictionary = {}
	var regole: Array = []
	for m in insieme:
		# Quasi tutte le azioni sono uguali per tutti: agli altri si chiede solo se serve.
		if m != capo and _personali.is_empty():
			break
		for a in p.azioni_visibili(m):
			if a.get("regola", false):
				if m == capo:
					regole.append(a)
				continue
			azioni[a["id"]] = a
			chi[a["id"]] = (chi.get(a["id"], []) + [m]) if _personali.has(a["id"]) else insieme
			if not provate.has(a["id"]) and not _attese.has(a["id"]) and str(a.get("luogo", "")) != "":
				_viste[a["id"]] = qui
	# Una cosa nascosta viene in mente se quello che si e' letto qui la nomina.
	if p.indagine_libera:
		for a in p.azioni_disponibili(capo):
			if not azioni.has(a["id"]) and p.nascosta(a) and a.get("nascosta", false) and _viene_in_mente(a, qui):
				azioni[a["id"]] = a
				chi[a["id"]] = insieme
	# Chiuso, o di notte non c'e' nessuno: ci si torna di giorno.
	if p.chiuso(qui) or (_notte() and azioni.is_empty() and int(_a_vuoto_qui.get(qui, 0)) < 3):
		_chiusi[qui] = true
		_a_vuoto_qui[qui] = int(_a_vuoto_qui.get(qui, 0)) + 1
	else:
		_chiusi.erase(qui)
	if _cura(capo, regole):
		return ""
	var buone: Array = []
	for id in azioni:
		var a: Dictionary = azioni[id]
		if a.get("rara", false) or _chiude.has(id) or _attese.has(id):
			continue
		if _ha_senso(a, chi[id]):
			buone.append(a)
	if _ferme >= SI_ARRENDE * 3:
		_che_restava(insieme)
		return "bloccati in " + qui
	if _e_ora_di_chiudere() and _verso_la_fine(capo, qui, azioni, chi, regole):
		return ""
	var mete: Dictionary = _mete(capo, qui)
	var chiama: bool = not _caldi.is_empty() and mete.values().any(func(m): return m["caldo"])
	# Restare o andare: dipende dal gruppo.
	var resto: bool = not buone.is_empty()
	if resto and stile == "curiosi" and not mete.is_empty() and _d.d(100) <= 30:
		resto = false
	if resto and stile == "diretti" and chiama and _d.d(100) <= 55:
		resto = false
	if resto:
		var scelta: Dictionary = buone[0]
		var voto: float = -INF
		for a in buone:
			var v: float = _d.d(6) - 5.0 * int(provate.get(a["id"], 0))
			if a.has("prova"):
				v += clampf(_bravura(a, chi[a["id"]]) , 0.0, 4.0)
			if v > voto:
				voto = v
				scelta = a
		_fai(scelta, chi[scelta["id"]], qui)
		return ""
	# Qui non c'e' piu' niente di evidente: ci si pensa su, almeno la prima volta.
	var pensate: int = int(_riflessioni.get(qui, 0))
	var quante: int = {"scrupolosi": 3, "curiosi": 1, "diretti": 1}[stile] + _vuoto / 12
	if pensate < quante and regole.any(func(a): return a["id"] == "_rifletti") and p.da_scoprire(capo) > 0:
		_riflessioni[qui] = pensate + 1
		_ultima = {"tipo": "riflessione", "id": qui, "perche": "", "persa": _vuoto > 0}
		_risolvi(p.esegui("_rifletti", capo))
		return ""
	if not mete.is_empty():
		var meta: String = ""
		var alto: float = -INF
		for l in mete:
			var v: float = mete[l]["voto"] + _d.d(4)
			if v > alto:
				alto = v
				meta = l
		_vai(capo, qui, mete[meta]["passo"], meta)
		return ""
	# Niente da vedere e niente in sospeso: e' ora di tirare le somme.
	var finali: Array = azioni.values().filter(func(a): return _chiude.has(a["id"]) and not a.get("rara", false) and int(provate.get(a["id"], 0)) < 4)
	if not finali.is_empty():
		var a: Dictionary = finali[_d.d(finali.size()) - 1]
		_fai(a, chi[a["id"]], qui)
		return ""
	var strade: Dictionary = _strade(capo, qui)
	for id in _viste:
		if _chiude.has(id) and not provate.has(id) and strade.has(_viste[id]) and _viste[id] != qui and _d.d(3) > 1:
			_vai(capo, qui, strade[_viste[id]]["passo"], _viste[id])
			return ""
	# Non c'e' altro da fare: si lascia passare il tempo.
	for id in azioni:
		if _attese.has(id) and not a_letto_da_poco():
			_aspettato = p.minuti
			_fai(azioni[id], chi[id], qui)
			_ultima = {"tipo": "attesa", "id": qui, "perche": "tempo", "persa": _vuoto > 0 or int(provate[id]) > 1}
			return ""
	# Prima di arrendersi si torna da chi li ha mandati a dire com'e' andata.
	if _vuoto >= A_VUOTO:
		for a in p.avventura.get("azioni", []):
			var l: String = str(a.get("luogo", ""))
			if _chiude.has(a["id"]) and not a.get("rara", false) and not provate.has(a["id"]) and l != qui and strade.has(l) and p.valuta(a.get("condizione", {}), capo):
				_vai(capo, qui, strade[l]["passo"], l)
				_ultima["persa"] = true
				return ""
	if _vuoto >= SI_ARRENDE or _ferme >= SI_ARRENDE * 3:
		_che_restava(insieme)
		return "bloccati in " + qui
	if _vuoto >= 15:
		var rare: Array = azioni.values().filter(func(a): return a.get("rara", false))
		if not rare.is_empty() and _d.d(4) == 1:
			_fai(rare[0], chi[rare[0]["id"]], qui)
			return ""
	return _a_vuoto(capo, qui, strade, regole, azioni.values(), chi)


func a_letto_da_poco() -> bool:
	return p.minuti - _aspettato < 60


## Un gruppo vero sa perche' e' li' ("bisogna prendere quel treno"): quando non
## scopre piu' niente, o il tempo stringe, va a concludere.
func _e_ora_di_chiudere() -> bool:
	var massimo: float = float(p.avventura.get("collaudo", {}).get("minuti", 24 * 60))
	return _ferme >= {"scrupolosi": 24, "curiosi": 18, "diretti": 12}[stile] or p.minuti > massimo * 0.7


## Verso un'azione che chiude la storia: ci si va, e se e' presto si aspetta l'ora.
func _verso_la_fine(capo: Investigatore, qui: String, azioni: Dictionary, chi: Dictionary, regole: Array) -> bool:
	var strade: Dictionary = _strade(capo, qui)
	var dopo: Dictionary = {}
	for a in p.avventura.get("azioni", []):
		var id: String = a["id"]
		var l: String = str(a.get("luogo", ""))
		if not _chiude.has(id) or a.get("rara", false) or a.get("nascosta", false) or int(provate.get(id, 0)) >= 2:
			continue
		if azioni.has(id):
			_fai(a, chi[id], qui)
			return true
		if not l.is_empty() and not strade.has(l):
			continue
		var fra: int = _fra_quanto(a, capo)
		if fra >= 0 and (dopo.is_empty() or fra < dopo["fra"]):
			dopo = {"fra": fra, "luogo": l}
	if dopo.is_empty():
		return false
	if not dopo["luogo"].is_empty() and dopo["luogo"] != qui:
		_vai(capo, qui, strade[dopo["luogo"]]["passo"], dopo["luogo"])
		return true
	for a in regole:
		if a["id"] == "_aspetta_apertura":
			_ultima = {"tipo": "attesa", "id": qui, "perche": "tempo"}
			p.esegui(a["id"], capo)
			return true
	if dopo["fra"] > 0:
		# Sulla panchina della stazione, con un libro.
		_ultima = {"tipo": "attesa", "id": qui, "perche": "tempo"}
		p.impegna(p.insieme_a(capo), dopo["fra"], capo)
		return true
	return false


## Fra quanti minuti si potra' fare, entro un giorno; -1 se non basta aspettare.
func _fra_quanto(a: Dictionary, capo: Investigatore) -> int:
	var adesso: int = p.minuti
	var trovato: int = -1
	for mezzora in range(0, 49):
		p.minuti = adesso + mezzora * 30
		if p.valuta(a.get("condizione", {}), capo):
			trovato = mezzora * 30
			break
	p.minuti = adesso
	return trovato


## Vale la pena? Le cose nuove si'; un tiro fallito si ritenta con un altro, o
## due volte; quello che si puo' rifare sempre, solo se intanto e' cambiato qualcosa.
func _ha_senso(a: Dictionary, chi: Array) -> bool:
	var volte: int = int(provate.get(a["id"], 0))
	if volte == 0:
		return true
	# Uno scontro lasciato a meta': ci si torna, ma prima ci si rimette in sesto.
	if a.get("una_volta", true) and a.get("esiti", {}).values().any(func(ramo): return ramo.any(func(e): return typeof(e) == TYPE_DICTIONARY and e.has("scontro"))):
		return volte < 4 and (_ferme >= 10 or chi.all(func(m): return m.pf * 2 > m.pf_max))
	if riuscite.has(a["id"]) or not a.has("prova"):
		return false
	var gia: Array = _provata_da.get(a["id"], [])
	return volte < 3 or (volte < 6 and chi.any(func(m): return not gia.has(m.nome)) and _vuoto >= A_VUOTO)


## Ora di andare a letto, se niente li insegue.
func _tardi() -> bool:
	var ora: int = p._assoluti() % 1440
	return ora >= 22 * 60 or ora < 5 * 60


func _notte() -> bool:
	var ora: int = p._assoluti() % 1440
	return ora >= 21 * 60 or ora < 8 * 60 + 30


## Chi gioca scrive quello che vuol fare: basta che il testo del luogo, o
## quello che e' successo li', gli abbia messo la cosa sotto gli occhi.
func _viene_in_mente(a: Dictionary, qui: String) -> bool:
	var id: String = a["id"]
	if not _intuite.get(id, false):
		var letto: Dictionary = _letto_qui.get(qui, {})
		var nominata: bool = Verificatore.parole(str(a.get("etichetta", ""))).any(func(w): return w.length() >= 5 and letto.has(w.left(5)))
		if not nominata or _intuite.has(id):
			return false
		_intuite[id] = _d.d(100) <= {"scrupolosi": 80, "curiosi": 65, "diretti": 45}[stile]
	return _intuite[id]


func _bravura(a: Dictionary, chi: Array) -> float:
	var alto: float = 0.0
	for m in chi:
		alto = maxf(alto, _valore(m, a) / (4.0 if _scala_bassa() else 25.0))
	return alto


func _scala_bassa() -> bool:
	return str(p.ambientazione.dati.get("sistema", "d100")) == "gurps"


func _valore(m: Investigatore, a: Dictionary) -> float:
	var ammesse: Array = a["prova"].get("abilita", [])
	return float(m.valore(p.migliore_abilita(m, ammesse))) if not ammesse.is_empty() else 0.0


func _fai(a: Dictionary, chi: Array, qui: String) -> void:
	var id: String = a["id"]
	var gia: Array = _provata_da.get(id, [])
	var mano: Investigatore = chi[0]
	if a.has("prova"):
		var alto: float = -INF
		for m in chi:
			var v: float = _valore(m, a) - (1000.0 if gia.has(m.nome) and gia.size() < chi.size() else 0.0)
			if v > alto:
				alto = v
				mano = m
	else:
		mano = chi[_d.d(chi.size()) - 1]
	var volte: int = int(provate.get(id, 0))
	var perche: String = ""
	if p.scoperte.has(id) and a.get("nascosta", false):
		perche = "nascosta"
	elif volte >= 2:
		perche = "tiro" if a.has("prova") else "tempo"
	elif _lasciate.has(qui) and not _lasciate[qui].has(id):
		perche = "dopo"
	else:
		perche = "lontana"
	_ultima = {"tipo": "azione", "id": id, "perche": perche, "nuova": volte == 0, "persa": volte > 0}
	provate[id] = volte + 1
	_provata_da[id] = gia + [mano.nome]
	_viste.erase(id)
	var r: Dictionary = p.esegui(id, mano)
	r = _risolvi(r)
	if r.get("prova", {}).is_empty() or r["prova"].get("riuscito", false):
		riuscite[id] = true


## Un tiro fallito di poco: se si puo' si spende la Fortuna, a volte si forza.
func _risolvi(r: Dictionary) -> Dictionary:
	if p.in_sospeso.is_empty():
		return r
	var dopo: Dictionary = {}
	if p.in_sospeso.get("fortuna", false) and _d.d(3) > 1:
		dopo = p.fortuna_sospeso()
	elif p.in_sospeso.get("forzabile", false) and _d.d(3) == 1:
		dopo = p.forza_sospeso()
	if not p.in_sospeso.is_empty():
		p.accetta_sospeso()
	return {"prova": dopo} if not dopo.is_empty() else r


## Chi e' ferito si cura, chi e' stanco dorme: una volta, poi si continua.
func _cura(capo: Investigatore, regole: Array) -> bool:
	for a in regole:
		var id: String = a["id"]
		var cura: bool = id.begins_with("_ps_") or (id.begins_with("_med_") and _d.d(3) == 1)
		if cura and int(provate.get(id, 0)) < 3 or (id == "_dormi" and (p.stanchezza(capo) > 0 or (_tardi() and p.ore_sveglio(capo) >= 14))):
			provate[id] = int(provate.get(id, 0)) + 1
			_ultima = {"tipo": "attesa", "id": p.luogo_di(capo), "perche": "tempo"}
			_risolvi(p.esegui(id, capo))
			return true
	return false


## Le strade che il gruppo conosce: da un luogo gia' visto si vedono le uscite.
## luogo -> {"passo": prima tappa, "distanza"}
func _strade(capo: Investigatore, qui: String) -> Dictionary:
	var viste: Dictionary = {qui: {"passo": "", "distanza": 0}}
	var coda: Array = [qui]
	while not coda.is_empty():
		var l: String = coda.pop_front()
		if l != qui and not p.visitati.has(l):
			continue
		for u in p.luogo(l).get("uscite", []):
			var v: String = str(u.get("verso", ""))
			if viste.has(v) or not p.appare(v) or not p.valuta(u.get("condizione", {}), capo):
				continue
			viste[v] = {"passo": v if l == qui else viste[l]["passo"], "distanza": viste[l]["distanza"] + 1}
			coda.append(v)
		# "Prendete il treno per Postumia": anche un'azione gia' fatta e' una strada.
		for x in _passaggi.get(l, []):
			var a: Dictionary = x[0]
			var v: String = x[1]
			if viste.has(v) or not riuscite.has(a["id"]) or (a.get("una_volta", true) and p.azioni_fatte.has(a["id"])) or not p.valuta(a.get("condizione", {}), capo):
				continue
			viste[v] = {"passo": "!" + a["id"] if l == qui else viste[l]["passo"], "distanza": viste[l]["distanza"] + 1}
			coda.append(v)
	return viste


## Dove vale la pena andare: posti nuovi, posti nominati, cose lasciate a meta'.
func _mete(capo: Investigatore, qui: String) -> Dictionary:
	var strade: Dictionary = _strade(capo, qui)
	var mete: Dictionary = {}
	for l in strade:
		if l == qui:
			continue
		# Ci hanno gia' provato tante volte e la strada non li porta li'.
		if int(_verso_meta.get(l, 0)) >= 10:
			continue
		if _chiusi.has(l) and (p.chiuso(l) or _notte()):
			continue
		var voto: float = 9.0 if _chiusi.has(l) else 0.0
		var caldo: bool = _caldi.has(l)
		if not p.visitati.has(l):
			voto = 12.0 if not _chiusi.has(l) else 9.0
		if caldo:
			voto += 8.0 if stile == "diretti" else 5.0
		for id in _viste:
			if _viste[id] == l and not _chiude.has(id):
				voto = maxf(voto, 9.0)
		if voto > 0.0:
			mete[l] = {"voto": voto - 1.2 * strade[l]["distanza"], "passo": strade[l]["passo"], "caldo": caldo}
	return mete


func _vai(capo: Investigatore, qui: String, passo: String, meta: String) -> void:
	var possibili: Dictionary = {}
	for a in p.azioni_disponibili(capo):
		possibili[a["id"]] = true
	var prima: Dictionary = _lasciate.get(qui, {})
	_verso_meta[meta] = int(_verso_meta.get(meta, 0)) + 1
	_ultima = {"tipo": "luogo", "id": passo, "perche": "strada" if _ultima_visita.has(qui) and not prima.is_empty() and not prima.has(">" + passo) else "lontana"}
	for u in p.uscite(capo):
		possibili[">" + str(u.get("verso", ""))] = true
	_lasciate[qui] = possibili
	# Una cosa vista li' che non c'e' piu' non si insegue all'infinito.
	if passo == meta:
		for id in _viste.keys():
			if _viste[id] == meta:
				_viste.erase(id)
		_caldi.erase(meta)
	if passo.begins_with("!"):
		_ultima["id"] = meta
		_risolvi(p.esegui(passo.substr(1), capo))
	elif not p.muovi(capo, passo, true):
		_vuoto += 1


## Il gruppo non sa piu' che fare: ritenta, ripassa nei posti, aspetta.
func _a_vuoto(capo: Investigatore, qui: String, strade: Dictionary, regole: Array, azioni: Array, chi: Dictionary) -> String:
	var ancora: Array = azioni.filter(func(a): return not a.get("rara", false) and not _chiude.has(a["id"]) and int(provate.get(a["id"], 0)) < 25 and ((a.has("prova") and not riuscite.has(a["id"])) or not a.get("una_volta", true)))
	if not ancora.is_empty() and _d.d(2) == 1:
		var a: Dictionary = ancora[_d.d(ancora.size()) - 1]
		_fai(a, chi[a["id"]], qui)
		return ""
	for a in regole:
		if a["id"] == "_aspetta_apertura" and _d.d(2) == 1:
			_ultima = {"tipo": "attesa", "id": qui, "perche": "tempo", "persa": true}
			p.esegui(a["id"], capo)
			return ""
	var dormi: bool = regole.any(func(a): return a["id"] == "_dormi")
	if dormi and _vuoto > 5 and _d.d(4) == 1:
		_ultima = {"tipo": "attesa", "id": qui, "perche": "tempo", "persa": true}
		p.esegui("_dormi", capo)
		return ""
	var meta: String = ""
	var vecchia: float = INF
	for l in strade:
		if l != qui:
			var v: float = float(_ultima_visita.get(l, -1)) + _d.d(6) + 2.0 * strade[l]["distanza"]
			if v < vecchia:
				vecchia = v
				meta = l
	if not meta.is_empty():
		_vai(capo, qui, strade[meta]["passo"], meta)
		_ultima["persa"] = true
		return ""
	if not azioni.is_empty():
		var a: Dictionary = azioni[_d.d(azioni.size()) - 1]
		_fai(a, chi[a["id"]], qui)
		return ""
	if dormi:
		_ultima = {"tipo": "attesa", "id": qui, "perche": "tempo", "persa": true}
		p.esegui("_dormi", capo)
		return ""
	_che_restava([capo])
	return "vicolo cieco in " + qui


## Che cosa si poteva ancora fare da dove si trovano, subito o a un'altra ora:
## loro non lo sanno, il collaudo si'.
func _che_restava(insieme: Array) -> void:
	var capo: Investigatore = insieme[0]
	var strade: Dictionary = _strade(capo, p.luogo_di(capo))
	for a in p.avventura.get("azioni", []):
		if riuscite.has(a["id"]) or a.get("rara", false) or (a.get("una_volta", true) and p.azioni_fatte.has(a["id"])):
			continue
		var l: String = str(a.get("luogo", ""))
		if not l.is_empty() and not strade.has(l):
			continue
		if p.valuta(a.get("condizione", {}), capo):
			resta.append({"id": a["id"], "perche": "nascosta" if p.nascosta(a) else ("tiro" if int(provate.get(a["id"], 0)) > 0 else "dopo")})
			continue
		var adesso: int = p.minuti
		for mezzora in range(1, 48):
			p.minuti = adesso + mezzora * 30
			if p.valuta(a.get("condizione", {}), capo):
				resta.append({"id": a["id"], "perche": "ora"})
				break
		p.minuti = adesso


## Nello scontro si combatte con giudizio, e chi e' messo male scappa.
static func scelta_scontro(s: Scontro, opzioni: Array) -> Dictionary:
	var inv: Investigatore = s._investigatore(s.attesa.get("chi", ""))
	# Messo male, o senza niente che possa ferire quello che ha davanti.
	var inutile: bool = inv != null and str(s.attesa.get("tipo", "")) != "risposta" and s.creature_in_piedi().all(func(c): return s.armi_di(inv).all(func(a): return Difese.effetto(c, a["arma"]) == "niente"))
	if inv != null and (inv.pf * 3 <= inv.pf_max or inutile):
		for o in opzioni:
			if o.get("azione", "") == "fuggi":
				return o
	return Collaudo.scelta_sensata(s, opzioni)
