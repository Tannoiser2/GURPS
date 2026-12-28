class_name Verificatore
extends RefCounted
## Controlla che un'avventura stia in piedi: riferimenti rotti, luoghi e
## indizi che non si raggiungono (e perche'), vicoli ciechi, tiri che se
## falliscono chiudono la storia, doppioni e testi letti male dal PDF.
##
## Ragiona su una rete di "fonti": ogni azione, uscita, evento, orologio,
## scontro e finale chiede delle condizioni e da' delle cose (luoghi, indizi,
## fatti, oggetti...). Partendo dall'inizio si allarga a tutto quello che, con
## un po' di fortuna, si puo' ottenere: quello che resta fuori non si
## raggiunge mai. Rifacendo il conto senza una cosa per volta si scopre quali
## sono i passaggi obbligati.

const ERRORE := 0
const AVVISO := 1
const NOTA := 2
const CATEGORIE := ["Strade chiuse", "Indizi", "Riferimenti", "Da rileggere", "Persone e regole", "Mappe e immagini", "Regole della casa"]
const RAMI_RIUSCITA := ["successo", "arduo", "estremo"]
## Chiavi di effetti e condizioni che indicano qualcosa di definito altrove.
const TABELLE := {"indizio": "indizi", "luogo": "luoghi", "scontro": "scontri", "finale": "finali", "png": "png", "documento": "documenti", "orologio": "orologi", "creatura": "creature", "scena": "scene", "inseguimento": "inseguimenti"}
const SEZIONE_DI := {"azione": "azioni", "uscita": "luoghi", "evento": "eventi", "orologio": "orologi", "scontro": "scontri", "finale": "finali", "luogo": "luoghi", "indizio": "indizi", "png": "png", "creatura": "creature", "inseguimento": "", "documento": "documenti"}
const CONDIZIONI_NOTE := ["tutti", "uno", "non", "fatto", "indizio", "indizi_almeno", "visitato", "minuti_almeno", "giorno", "giorno_almeno", "dopo", "prima", "giorno_settimana", "ora_tra", "orologio", "luogo", "qualcuno_in", "qualcuno_attivo", "tutti_in", "professione", "abilita_almeno", "oggetto", "_scontro"]
const VUOTE := ["il", "lo", "la", "i", "gli", "le", "l", "un", "uno", "una", "di", "del", "dello", "della", "dei", "degli", "delle", "dell", "a", "al", "alla", "da", "dal", "in", "nel", "nella", "con", "su", "sul", "sulla", "e", "d", "the", "of", "and", "s", "dr", "det", "sir", "mr", "mrs", "dottor", "dottoressa", "signor", "signora"]
const INGLESI := ["the", "and", "of", "with", "you", "is", "are", "was", "they", "their", "this", "that", "from", "will", "has", "have", "his", "her", "for", "it", "your", "if", "can"]

var av: Dictionary
var amb: Ambientazione
var file: Dictionary
var problemi: Array = []
var fonti: Array = []
var stato: Dictionary = {}
var _produttori: Dictionary = {}   # "tipo:id" -> [indice della fonte]
var _nomi_abilita: Dictionary = {}


func _init(avventura: Dictionary, ambientazione: Ambientazione, immagini: Dictionary = {}) -> void:
	av = avventura
	amb = ambientazione
	file = immagini


## Tutti i controlli: [{livello, categoria, testo, perche, sezione, id, rimedi}].
func esamina() -> Array:
	problemi = []
	_prepara()
	_riferimenti()
	_irraggiungibili()
	_vicoli()
	_tiri_decisivi()
	_doppioni()
	_testi()
	_persone()
	_mappe()
	for x in RegoleCasa.mancanze(av, self):
		_segnala(NOTA, "Regole della casa", x["testo"], x["perche"], x["sezione"], x["id"], [{"nome": "Metti a posto", "tipo": "casa", "mosse": x["mosse"]}])
	problemi.sort_custom(func(a, b): return a["livello"] < b["livello"] if a["livello"] != b["livello"] else CATEGORIE.find(a["categoria"]) < CATEGORIE.find(b["categoria"]))
	return problemi


func quanti(livello: int) -> int:
	return problemi.filter(func(p): return p["livello"] == livello).size()


func _segnala(livello: int, categoria: String, testo: String, perche: String = "", sezione: String = "", id: String = "", rimedi: Array = []) -> void:
	problemi.append({"livello": livello, "categoria": categoria, "testo": testo, "perche": perche, "sezione": sezione, "id": id, "rimedi": rimedi})


# --- La rete --------------------------------------------------------------------

func _voci(chiave: String) -> Dictionary:
	var v: Variant = av.get(chiave, {})
	return v if typeof(v) == TYPE_DICTIONARY else {}


func _elenco(chiave: String) -> Array:
	var v: Variant = av.get(chiave, [])
	return v if typeof(v) == TYPE_ARRAY else []


func _prepara() -> void:
	fonti = []
	var luoghi: Dictionary = _voci("luoghi")
	for l in luoghi:
		var orario: Variant = luoghi[l].get("aperto", {})
		for u in luoghi[l].get("uscite", []):
			var verso: String = str(u.get("verso", ""))
			fonti.append({"tipo": "uscita", "id": l, "luogo": l, "cond": [u.get("condizione", {}), luoghi.get(verso, {}).get("appare_se", {})], "da": [{"k": "luogo", "v": verso, "se": [], "ramo": ""}], "ripete": true})
	for a in _elenco("azioni"):
		var dove: String = str(a.get("luogo", ""))
		var cond: Array = [a.get("condizione", {})]
		if luoghi.has(dove) and luoghi[dove].has("aperto"):
			cond.append(luoghi[dove]["aperto"].get("condizione", {}))
		var f: Dictionary = {"tipo": "azione", "id": str(a.get("id", "")), "luogo": dove, "cond": cond, "da": [], "ripete": not a.get("una_volta", true) or a.get("ritentabile", false) or a.get("una_al_giorno", false)}
		for ramo in a.get("esiti", {}):
			_atomi(a["esiti"][ramo], [], ramo, f["da"])
		if a.has("con"):
			f["da"].append({"k": "png", "v": str(a["con"]), "se": [], "ramo": ""})
		fonti.append(f)
	for e in _elenco("eventi"):
		var f: Dictionary = {"tipo": "evento", "id": str(e.get("id", "")), "luogo": "", "cond": [e.get("quando", {})], "da": [], "ripete": not e.get("una_volta", true)}
		_atomi(e.get("effetti", []), [], "", f["da"])
		fonti.append(f)
	for o in _voci("orologi"):
		for passo in av["orologi"][o].get("passi", {}):
			var f: Dictionary = {"tipo": "orologio", "id": o, "luogo": "", "cond": [{"orologio": [o, int(str(passo))]}], "da": [], "ripete": false}
			_atomi(av["orologi"][o]["passi"][passo], [], "", f["da"])
			fonti.append(f)
	for s in _voci("scontri"):
		var f: Dictionary = {"tipo": "scontro", "id": s, "luogo": "", "cond": [{"_scontro": s}], "da": [], "ripete": false}
		var d: Dictionary = av["scontri"][s]
		for ramo in d:
			if typeof(d[ramo]) == TYPE_ARRAY and not ramo in ["creature", "alleati"]:
				_atomi(d[ramo], [], ramo, f["da"])
		if typeof(d.get("ritirata")) == TYPE_DICTIONARY and d["ritirata"].has("verso"):
			f["da"].append({"k": "luogo", "v": str(d["ritirata"]["verso"]), "se": [], "ramo": "ritirata"})
		if d.has("creatura"):
			f["da"].append({"k": "creatura", "v": str(d["creatura"]), "se": [], "ramo": ""})
		for c in d.get("creature", []):
			if typeof(c) == TYPE_DICTIONARY:
				f["da"].append({"k": "creatura", "v": str(c.get("tipo", "")), "se": [], "ramo": ""})
		fonti.append(f)
	for i in _voci("inseguimenti"):
		var f: Dictionary = {"tipo": "inseguimento", "id": i, "luogo": "", "cond": [{"_inseguimento": i}], "da": [], "ripete": false}
		for ramo in av["inseguimenti"][i]:
			if typeof(av["inseguimenti"][i][ramo]) == TYPE_ARRAY:
				_atomi(av["inseguimenti"][i][ramo], [], ramo, f["da"])
		fonti.append(f)
	for x in _elenco("finali"):
		if x.has("condizione"):
			fonti.append({"tipo": "finale", "id": str(x.get("id", "")), "luogo": "", "cond": [x["condizione"]], "da": [{"k": "finale", "v": str(x.get("id", "")), "se": [], "ramo": ""}], "ripete": false})
	_produttori = {}
	for i in range(fonti.size()):
		for d in fonti[i]["da"]:
			var chiave: String = "%s:%s" % [d["k"], d["v"]]
			if not _produttori.has(chiave):
				_produttori[chiave] = []
			if not _produttori[chiave].has(i):
				_produttori[chiave].append(i)
	stato = allarga()


## Appiattisce un elenco di effetti in cose date, con le loro condizioni.
func _atomi(effetti: Variant, se: Array, ramo: String, esito: Array) -> void:
	if typeof(effetti) != TYPE_ARRAY:
		return
	for e in effetti:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var cond: Array = se + ([e["se"]] if typeof(e.get("se")) == TYPE_DICTIONARY else [])
		for k in ["indizio", "fatto", "oggetto", "documento", "scontro", "finale", "inseguimento", "scena"]:
			if e.has(k):
				esito.append({"k": k, "v": str(e[k]), "se": cond, "ramo": ramo})
		if e.has("sposta"):
			esito.append({"k": "luogo", "v": str(e["sposta"]), "se": cond, "ramo": ramo})
		if e.has("incontra"):
			for p in (e["incontra"] if typeof(e["incontra"]) == TYPE_ARRAY else [e["incontra"]]):
				esito.append({"k": "png", "v": str(p), "se": cond, "ramo": ramo})
		if typeof(e.get("orologio")) == TYPE_ARRAY and e["orologio"].size() > 1:
			esito.append({"k": "orologio", "v": str(e["orologio"][0]), "n": int(e["orologio"][1]), "se": cond, "ramo": ramo})
		if typeof(e.get("fortuna_gruppo")) == TYPE_DICTIONARY:
			for r in e["fortuna_gruppo"]:
				_atomi(e["fortuna_gruppo"][r], cond, ramo, esito)


## Tutto quello che si puo' raggiungere. opzioni: "da" (luogo di partenza),
## "ha" ({"tipo:id": true} che si possiede gia'), "senza" ("tipo:id" che non
## arriva mai), "fallita" (id di un'azione il cui tiro fallisce sempre).
func allarga(opzioni: Dictionary = {}) -> Dictionary:
	var st: Dictionary = {"cose": {}, "orologi": {}, "fonti": {}}
	var senza: String = opzioni.get("senza", "")
	var fallita: String = opzioni.get("fallita", "")
	st["cose"]["luogo:" + str(opzioni.get("da", av.get("inizio", {}).get("luogo", "")))] = true
	for x in opzioni.get("ha", {}):
		st["cose"][x] = true
	for s in _elenco("sorteggi"):
		for quale in s.get("tra", []):
			st["cose"]["fatto:%s_%s" % [s.get("id", "sorteggio"), quale]] = true
	for inv in _elenco("investigatori"):
		for o in inv.get("oggetti", []):
			st["cose"]["oggetto:" + str(o)] = true
	for o in _elenco("equipaggiamento"):
		st["cose"]["oggetto:" + str(o.get("nome", "") if typeof(o) == TYPE_DICTIONARY else o)] = true
	for a in _elenco("appuntamenti"):
		if possibile(a.get("quando", {}), st):
			st["cose"]["luogo:" + str(a.get("luogo", ""))] = true
	st["cose"].erase(senza)
	var resta: Array = []
	for i in range(fonti.size()):
		resta.append([i, fonti[i]["da"].duplicate()])
	var cambia: bool = true
	while cambia:
		cambia = false
		for o in _voci("orologi"):
			var d: Dictionary = av["orologi"][o]
			var massimo: int = int(d.get("massimo", 6))
			if d.has("ogni_minuti") and int(st["orologi"].get(o, 0)) < massimo and possibile(d.get("attivo_se", {}), st):
				st["orologi"][o] = massimo
				cambia = true
		for voce in resta:
			var f: Dictionary = fonti[voce[0]]
			if not st["fonti"].has(voce[0]):
				if not f["luogo"].is_empty() and not st["cose"].has("luogo:" + f["luogo"]):
					continue
				var aperta: bool = true
				for c in f["cond"]:
					if not possibile(c, st):
						aperta = false
						break
				if not aperta:
					continue
				st["fonti"][voce[0]] = true
				cambia = true
			var dopo: Array = []
			for d in voce[1]:
				if d["ramo"] in RAMI_RIUSCITA and f["id"] == fallita and f["tipo"] == "azione":
					continue
				var vale: bool = true
				for c in d["se"]:
					if not possibile(c, st):
						vale = false
				if not vale:
					dopo.append(d)
					continue
				cambia = true
				if d["k"] == "orologio":
					var massimo: int = int(_voci("orologi").get(d["v"], {}).get("massimo", 6))
					st["orologi"][d["v"]] = massimo if f["ripete"] else mini(massimo, int(st["orologi"].get(d["v"], 0)) + d["n"])
				else:
					var cosa: String = "%s:%s" % [d["k"], d["v"]]
					if cosa != senza:
						st["cose"][cosa] = true
			voce[1] = dopo
		resta = resta.filter(func(v): return not v[1].is_empty() or not st["fonti"].has(v[0]))
	return st


## La condizione puo' diventare vera? Il tempo passa e i "non" si evitano:
## contano solo le cose che servono.
func possibile(c: Variant, st: Dictionary) -> bool:
	return _mancanze(c, st).is_empty()


## Le cose che mancano perche' la condizione valga: ["tipo:id", ...].
func _mancanze(c: Variant, st: Dictionary) -> Array:
	if typeof(c) != TYPE_DICTIONARY or c.is_empty():
		return []
	if c.has("tutti"):
		var tutte: Array = []
		for x in c["tutti"]:
			tutte.append_array(_mancanze(x, st))
		return tutte
	if c.has("uno"):
		var insieme: Array = []
		for x in c["uno"]:
			var m: Array = _mancanze(x, st)
			if m.is_empty():
				return []
			insieme.append_array(m)
		return insieme
	if c.has("non"):
		return []
	for k in ["fatto", "indizio", "oggetto"]:
		if c.has(k):
			var cosa: String = "%s:%s" % [k, c[k]]
			return [] if st["cose"].has(cosa) or str(c[k]).begins_with("sorpresa:") else [cosa]
	if c.has("indizi_almeno"):
		var mancano: Array = c["indizi_almeno"].get("fra", []).filter(func(i): return not st["cose"].has("indizio:" + str(i)))
		return [] if c["indizi_almeno"].get("fra", []).size() - mancano.size() >= int(c["indizi_almeno"].get("quanti", 1)) else mancano.map(func(i): return "indizio:" + str(i))
	for k in ["visitato", "luogo"]:
		if c.has(k):
			return [] if st["cose"].has("luogo:" + str(c[k])) else ["luogo:" + str(c[k])]
	for k in ["qualcuno_in", "qualcuno_attivo", "tutti_in"]:
		if c.has(k):
			var fuori: Array = []
			for l in (c[k] if typeof(c[k]) == TYPE_ARRAY else [c[k]]):
				if st["cose"].has("luogo:" + str(l)):
					return []
				fuori.append("luogo:" + str(l))
			return fuori
	if c.has("_scontro"):
		return [] if st["cose"].has("scontro:" + c["_scontro"]) else ["scontro:" + c["_scontro"]]
	if c.has("_inseguimento"):
		return [] if st["cose"].has("inseguimento:" + c["_inseguimento"]) else ["inseguimento:" + c["_inseguimento"]]
	if c.has("orologio"):
		return [] if int(st["orologi"].get(str(c["orologio"][0]), 0)) >= int(c["orologio"][1]) else ["orologio:" + str(c["orologio"][0])]
	return []


# --- Nomi leggibili --------------------------------------------------------------

func _azione(id: String) -> Dictionary:
	for a in _elenco("azioni"):
		if str(a.get("id", "")) == id:
			return a
	return {}


func nome(tipo: String, id: String) -> String:
	match tipo:
		"luogo", "uscita":
			return "«%s»" % _voci("luoghi").get(id, {}).get("nome", id)
		"indizio":
			return "l'indizio «%s»" % _voci("indizi").get(id, {}).get("titolo", id)
		"azione":
			var a: Dictionary = _azione(id)
			var dove: String = str(_voci("luoghi").get(a.get("luogo", ""), {}).get("nome", ""))
			return "l'azione «%s»%s" % [a.get("etichetta", id), "" if dove.is_empty() else " (%s)" % dove]
		"fatto":
			return "il fatto «%s»" % id
		"oggetto":
			return "l'oggetto «%s»" % id
		"scontro":
			return "lo scontro «%s»" % _voci("scontri").get(id, {}).get("nome", id)
		"finale":
			return "il finale «%s»" % id
		"evento":
			return "l'evento «%s»" % id
		"orologio":
			return "l'orologio «%s»" % _voci("orologi").get(id, {}).get("nome", id)
		"png":
			return "il personaggio «%s»" % _voci("png").get(id, {}).get("nome", id)
		"documento":
			return "il documento «%s»" % _voci("documenti").get(id, {}).get("titolo", id)
		"creatura":
			return "la creatura «%s»" % _voci("creature").get(id, {}).get("nome", id)
	return "%s «%s»" % [tipo, id]


func _nome_cosa(cosa: String) -> String:
	return nome(cosa.get_slice(":", 0), cosa.substr(cosa.find(":") + 1))


static func maiuscola(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


## Una condizione detta in italiano.
func racconta(c: Variant) -> String:
	if typeof(c) != TYPE_DICTIONARY or c.is_empty():
		return "sempre"
	for k in ["tutti", "uno"]:
		if c.has(k):
			return (" e " if k == "tutti" else " oppure ").join(c[k].map(func(x): return "(%s)" % racconta(x) if typeof(x) == TYPE_DICTIONARY and (x.has("tutti") or x.has("uno")) else racconta(x)))
	if c.has("non"):
		return "non (%s)" % racconta(c["non"])
	if c.has("fatto"):
		return "è successo «%s»" % c["fatto"]
	if c.has("indizio"):
		return "avete " + nome("indizio", str(c["indizio"]))
	if c.has("indizi_almeno"):
		return "avete almeno %d indizi fra %s" % [int(c["indizi_almeno"].get("quanti", 1)), ", ".join(c["indizi_almeno"].get("fra", []).map(func(i): return nome("indizio", str(i)).trim_prefix("l'indizio ")))]
	if c.has("oggetto"):
		return "avete " + nome("oggetto", str(c["oggetto"]))
	if c.has("visitato"):
		return "siete stati in " + nome("luogo", str(c["visitato"]))
	if c.has("luogo"):
		return "siete in " + nome("luogo", str(c["luogo"]))
	for k in {"qualcuno_in": "qualcuno è in ", "qualcuno_attivo": "qualcuno è sveglio in ", "tutti_in": "siete tutti in "}:
		if c.has(k):
			return {"qualcuno_in": "qualcuno è in ", "qualcuno_attivo": "qualcuno è sveglio in ", "tutti_in": "siete tutti in "}[k] + " o ".join(c[k].map(func(l): return nome("luogo", str(l))))
	if c.has("orologio"):
		return "%s è almeno a %d" % [nome("orologio", str(c["orologio"][0])), int(c["orologio"][1])]
	if c.has("giorno"):
		return "è il giorno %d" % int(c["giorno"])
	if c.has("giorno_almeno"):
		return "dal giorno %d" % int(c["giorno_almeno"])
	if c.has("dopo"):
		return "dopo le %s del giorno %d" % [c["dopo"][1], int(c["dopo"][0])]
	if c.has("prima"):
		return "prima delle %s del giorno %d" % [c["prima"][1], int(c["prima"][0])]
	if c.has("ora_tra"):
		return "tra le %s e le %s" % [c["ora_tra"][0], c["ora_tra"][1]]
	if c.has("minuti_almeno"):
		return "dopo %d minuti dall'inizio" % int(c["minuti_almeno"])
	if c.has("giorno_settimana"):
		return "è " + " o ".join(c["giorno_settimana"])
	if c.has("professione"):
		return "c'è un personaggio «%s»" % c["professione"]
	if c.has("abilita_almeno"):
		return "qualcuno ha %s almeno %d" % [c["abilita_almeno"][0], int(c["abilita_almeno"][1])]
	return JSON.stringify(c)


# --- Riferimenti ------------------------------------------------------------------

func _esiste(tipo: String, id: String) -> bool:
	if not TABELLE.has(tipo):
		return true
	if tipo == "finale":
		return _elenco("finali").any(func(f): return str(f.get("id", "")) == id)
	return _voci(TABELLE[tipo]).has(id)


## L'identificativo esistente che somiglia di piu' (o "").
func _simile(tipo: String, id: String) -> String:
	var ids: Array = _elenco("finali").map(func(f): return str(f.get("id", ""))) if tipo == "finale" else _voci(TABELLE.get(tipo, "")).keys()
	var migliore: String = ""
	var punti: float = 0.6
	for x in ids:
		var p: float = str(x).similarity(id)
		if p > punti:
			punti = p
			migliore = str(x)
	return migliore


func _cond_atomi(c: Variant, esito: Array) -> void:
	if typeof(c) != TYPE_DICTIONARY:
		return
	for k in ["tutti", "uno"]:
		if typeof(c.get(k)) == TYPE_ARRAY:
			for x in c[k]:
				_cond_atomi(x, esito)
	if typeof(c.get("uno")) == TYPE_ARRAY and c["uno"].is_empty():
		esito.append(["?", "gruppo vuoto"])
	if c.has("non"):
		_cond_atomi(c["non"], esito)
	if c.has("indizio"):
		esito.append(["indizio", str(c["indizio"])])
	if c.has("indizi_almeno"):
		for i in c["indizi_almeno"].get("fra", []):
			esito.append(["indizio", str(i)])
	for k in ["visitato", "luogo"]:
		if c.has(k):
			esito.append(["luogo", str(c[k])])
	for k in ["qualcuno_in", "qualcuno_attivo", "tutti_in"]:
		if typeof(c.get(k)) == TYPE_ARRAY:
			for l in c[k]:
				esito.append(["luogo", str(l)])
	if typeof(c.get("orologio")) == TYPE_ARRAY:
		esito.append(["orologio", str(c["orologio"][0])])
	for k in c:
		if not k in CONDIZIONI_NOTE and k != "_inseguimento":
			esito.append(["?", str(k)])


func _riferimenti() -> void:
	var inizio: String = str(av.get("inizio", {}).get("luogo", ""))
	if not _esiste("luogo", inizio):
		_segnala(ERRORE, "Riferimenti", "Il luogo di partenza «%s» non esiste." % inizio, "La partita non può cominciare.", "panoramica", "", [{"nome": "Parti da qui", "tipo": "inizio", "scelta": "luogo"}])
	var visti: Dictionary = {}
	for a in _elenco("azioni"):
		var id: String = str(a.get("id", ""))
		if visti.has(id):
			_segnala(ERRORE, "Riferimenti", "Due azioni hanno lo stesso identificativo «%s»." % id, "Il gioco ne userebbe una sola.", "azioni", id, [{"nome": "Rinomina la seconda", "tipo": "azione_doppia", "id": id}])
		visti[id] = true
		if not str(a.get("luogo", "")).is_empty() and not _esiste("luogo", str(a["luogo"])):
			_segnala(ERRORE, "Riferimenti", "%s sta in un luogo che non esiste: «%s»." % [maiuscola(nome("azione", id)), a["luogo"]], "", "azioni", id, [{"nome": "Spostala in", "tipo": "sposta_azione", "id": id, "scelta": "luogo"}])
	var gia: Dictionary = {}
	for f in fonti:
		var usati: Array = []
		for c in f["cond"]:
			_cond_atomi(c, usati)
		for d in f["da"]:
			usati.append([d["k"], d["v"]])
			for c in d["se"]:
				_cond_atomi(c, usati)
		for u in usati:
			var chiave: String = "%s:%s:%s" % [f["id"], u[0], u[1]]
			if gia.has(chiave):
				continue
			gia[chiave] = true
			var dove: String = maiuscola(nome(f["tipo"], f["id"]))
			if u[0] == "?":
				_segnala(ERRORE, "Riferimenti", "%s ha una condizione che il gioco non conosce: «%s»." % [dove, u[1]], "Una condizione sconosciuta non è mai vera.", SEZIONE_DI[f["tipo"]], f["id"])
			elif not _esiste(u[0], u[1]):
				var rimedi: Array = []
				var simile: String = _simile(u[0], u[1])
				if not simile.is_empty():
					rimedi.append({"nome": "Intendeva «%s»" % simile, "tipo": "sostituisci", "cosa": u[0], "vecchio": u[1], "nuovo": simile})
				if u[0] == "luogo":
					rimedi.append({"nome": "Cambia in", "tipo": "sostituisci", "cosa": "luogo", "vecchio": u[1], "scelta": "luogo"})
				rimedi.append({"nome": "Togli il riferimento", "tipo": "togli", "cosa": u[0], "id": u[1]})
				_segnala(ERRORE, "Riferimenti", "%s cita %s, che non esiste." % [dove, {"luogo": "il luogo"}.get(u[0], u[0]) + " «%s»" % u[1]], "", SEZIONE_DI[f["tipo"]], f["id"], rimedi)
	for s in _voci("scontri"):
		for x in av["scontri"][s].get("alleati", []):
			var p: String = str(x.get("png", "") if typeof(x) == TYPE_DICTIONARY else x)
			if not _esiste("png", p):
				_segnala(ERRORE, "Riferimenti", "%s ha un alleato che non esiste: «%s»." % [maiuscola(nome("scontro", s)), p], "", "scontri", s)
	if _elenco("finali").is_empty():
		_segnala(ERRORE, "Strade chiuse", "L'avventura non ha finali.", "Senza un finale la partita non si chiude mai.", "finali", "")


# --- Che cosa non si raggiunge, e perche' -------------------------------------------

func _irraggiungibili() -> void:
	# Tutto quello che esiste e che resta fuori, con la causa prima.
	var fuori: Array = []
	for l in _voci("luoghi"):
		fuori.append("luogo:" + l)
	for i in _voci("indizi"):
		fuori.append("indizio:" + i)
	for f in _elenco("finali"):
		# "sconfitta" la fa scattare il gioco quando non resta piu' nessuno in piedi.
		if str(f.get("id", "")) != "sconfitta":
			fuori.append("finale:" + str(f.get("id", "")))
	for s in _voci("scontri"):
		fuori.append("scontro:" + s)
	fuori = fuori.filter(func(x): return not stato["cose"].has(x))
	for i in range(fonti.size()):
		if fonti[i]["tipo"] in ["azione", "evento"] and not stato["fonti"].has(i):
			fuori.append("%s:%s" % [fonti[i]["tipo"], fonti[i]["id"]])
	var cause: Dictionary = {}    # causa -> [cose che restano chiuse]
	for x in fuori:
		var radici: Dictionary = {}
		_risali(x, {}, radici)
		for r in radici:
			if not cause.has(r):
				cause[r] = []
			if r != x:
				cause[r].append(x)
	var capitolo: bool = int(av.get("campagna", {}).get("numero", 1)) > 1
	for r in cause:
		var giro: bool = r.begins_with("giro:")
		var cosa: String = r.trim_prefix("giro:")
		var tipo: String = cosa.get_slice(":", 0)
		var id: String = cosa.substr(cosa.find(":") + 1)
		if TABELLE.has(tipo) and not _esiste(tipo, id):
			continue   # gia' segnalato fra i riferimenti
		var chiusi: Array = cause[r]
		var gravi: Array = chiusi.filter(func(x): return x.get_slice(":", 0) in ["luogo", "indizio", "finale"])
		var conseguenza: String = "" if chiusi.is_empty() else "Per questo resta%s fuori: %s." % ["no" if chiusi.size() > 1 else "", _alcuni(gravi + chiusi.filter(func(x): return not gravi.has(x)), 4)]
		var rimedi: Array = []
		var testo: String = ""
		var livello: int = ERRORE if tipo in ["luogo", "indizio"] or not gravi.is_empty() else AVVISO
		if giro:
			testo = "%s si ottiene solo con qualcosa che a sua volta lo richiede: è un giro chiuso." % maiuscola(_nome_cosa(cosa))
		else:
			match tipo:
				"luogo":
					testo = "Non si arriva mai in %s." % nome("luogo", id)
					rimedi = [{"nome": "Collegalo a", "tipo": "collega", "id": id, "scelta": "luogo"}]
				"indizio":
					testo = "Nessuno dà %s." % nome("indizio", id)
				"fatto":
					testo = "%s non succede mai: qualcosa lo aspetta, ma niente lo fa accadere." % maiuscola(nome("fatto", id))
					if capitolo:
						livello = NOTA
						conseguenza += " Se arriva da un capitolo precedente va bene così."
				"oggetto":
					testo = "%s serve, ma non si trova da nessuna parte." % maiuscola(nome("oggetto", id))
				"finale":
					testo = "%s non si raggiunge mai." % maiuscola(nome("finale", id))
					rimedi = [{"nome": "Chiudi con questo in", "tipo": "finale", "id": id, "scelta": "luogo"}]
				"scontro":
					testo = "%s non comincia mai." % maiuscola(nome("scontro", id))
					rimedi = [{"nome": "Fallo scoppiare in", "tipo": "da_scontro", "id": id, "scelta": "luogo"}]
				"orologio":
					testo = "%s non arriva mai al punto che serve." % maiuscola(nome("orologio", id))
				_:
					testo = "%s non si può mai fare." % maiuscola(_nome_cosa(cosa)) if tipo == "azione" else "%s non scatta mai." % maiuscola(_nome_cosa(cosa))
		if tipo in ["indizio", "fatto", "oggetto"]:
			rimedi.append({"nome": "Fallo trovare in", "tipo": "da", "cosa": tipo, "id": id, "scelta": "luogo"})
		if tipo == "indizio" and chiusi.is_empty():
			rimedi.append({"nome": "Elimina l'indizio", "tipo": "elimina", "tabella": "indizi", "id": id})
		var dove: Array = _dove(tipo, id)
		_segnala(livello, "Indizi" if tipo in ["indizio", "fatto", "oggetto"] else "Strade chiuse", testo, conseguenza.strip_edges(), dove[0], dove[1], rimedi)


## Risale da una cosa irraggiungibile alle cause prime: cose che nessuno
## produce, o giri chiusi ("giro:cosa").
func _risali(cosa: String, percorso: Dictionary, radici: Dictionary) -> void:
	if percorso.has(cosa):
		radici["giro:" + _minimo(percorso, cosa)] = true
		return
	if percorso.get("fatte", {}).has(cosa):
		return
	var tipo: String = cosa.get_slice(":", 0)
	var id: String = cosa.substr(cosa.find(":") + 1)
	var chi: Array = _produttori.get(cosa, [])
	if tipo in ["azione", "evento"]:
		chi = []
		for i in range(fonti.size()):
			if fonti[i]["tipo"] == tipo and fonti[i]["id"] == id:
				chi.append(i)
	if chi.is_empty():
		radici[cosa] = true
		return
	var sotto: Dictionary = percorso.duplicate()
	sotto[cosa] = sotto.size()
	var qualcosa: bool = false
	var solo_giri: Dictionary = {}
	for i in chi:
		var f: Dictionary = fonti[i]
		var servono: Array = []
		if not f["luogo"].is_empty() and not stato["cose"].has("luogo:" + f["luogo"]):
			servono.append("luogo:" + f["luogo"])
		for c in f["cond"]:
			servono.append_array(_mancanze(c, stato))
		for d in f["da"]:
			if "%s:%s" % [d["k"], d["v"]] == cosa:
				for c in d["se"]:
					servono.append_array(_mancanze(c, stato))
		for s in servono:
			var trovate: Dictionary = {}
			_risali(s, sotto, trovate)
			for r in trovate:
				if r.begins_with("giro:"):
					solo_giri[r] = true
				else:
					radici[r] = true
					qualcosa = true
	# Il giro si racconta solo se non c'e' una causa piu' semplice.
	if not qualcosa:
		for r in solo_giri:
			radici[r] = true


## Lo stesso giro ha sempre lo stesso nome, da qualunque punto ci si entri.
func _minimo(percorso: Dictionary, da: String) -> String:
	var anello: Array = percorso.keys().filter(func(k): return percorso[k] >= percorso[da])
	anello.sort()
	for x in anello:
		if x.get_slice(":", 0) in ["luogo", "indizio", "fatto", "oggetto"]:
			return x
	return anello[0]


func _alcuni(cose: Array, quante: int) -> String:
	var nomi: Array = cose.slice(0, quante).map(func(x): return _nome_cosa(x))
	return ", ".join(nomi) + (" e altri %d" % (cose.size() - quante) if cose.size() > quante else "")


## Dove si corregge una cosa: [sezione, id]. Un fatto si apre da chi lo aspetta.
func _dove(tipo: String, id: String) -> Array:
	if tipo in ["fatto", "oggetto"]:
		for f in fonti:
			for c in f["cond"]:
				if _mancanze(c, {"cose": {}, "orologi": {}}).has("%s:%s" % [tipo, id]):
					return [SEZIONE_DI[f["tipo"]], f["id"]]
		return ["", ""]
	return [SEZIONE_DI.get(tipo, ""), id]


# --- Vicoli ciechi --------------------------------------------------------------------

func _finali_di(st: Dictionary) -> Array:
	return st["cose"].keys().filter(func(x): return x.begins_with("finale:"))


## Dove si puo' andare da ogni luogo (con un po' di fortuna).
func _vicini() -> Dictionary:
	var v: Dictionary = {}
	for i in stato["fonti"]:
		var f: Dictionary = fonti[i]
		if f["tipo"] in ["uscita", "azione"] and not f["luogo"].is_empty():
			if not v.has(f["luogo"]):
				v[f["luogo"]] = {}
			for d in f["da"]:
				if d["k"] == "luogo":
					v[f["luogo"]][d["v"]] = true
				elif d["k"] == "scontro":
					for r in _voci("scontri").get(d["v"], {}).keys():
						var dentro: Array = []
						if typeof(av["scontri"][d["v"]][r]) == TYPE_ARRAY:
							_atomi(av["scontri"][d["v"]][r], [], "", dentro)
						for x in dentro:
							if x["k"] == "luogo":
								v[f["luogo"]][x["v"]] = true
	return v


func _vicoli() -> void:
	if _finali_di(stato).is_empty() and not _elenco("finali").is_empty():
		_segnala(ERRORE, "Strade chiuse", "Nessun finale si può raggiungere: la partita non finisce mai.", "", "finali", "")
		return
	var inizio: String = str(av.get("inizio", {}).get("luogo", ""))
	var vicini: Dictionary = _vicini()
	# Eventi, orologi e azioni "ovunque" possono portare via da qualunque luogo.
	var ovunque: bool = false
	for i in stato["fonti"]:
		if fonti[i]["luogo"].is_empty() and fonti[i]["tipo"] != "scontro" and fonti[i]["da"].any(func(d): return d["k"] in ["luogo", "finale"]):
			ovunque = true
	# Da chi si torna all'inizio?
	var tornano: Dictionary = {inizio: true}
	var cambia: bool = true
	while cambia:
		cambia = false
		for l in vicini:
			if not tornano.has(l) and vicini[l].keys().any(func(x): return tornano.has(x)):
				tornano[l] = true
				cambia = true
	var necessarie: Variant = null
	var gia: Dictionary = {}
	for l in _voci("luoghi"):
		if not stato["cose"].has("luogo:" + l) or tornano.has(l):
			continue
		var chiude: bool = false
		for i in stato["fonti"]:
			if fonti[i]["luogo"] == l and fonti[i]["da"].any(func(d): return d["k"] in ["finale", "scontro"]):
				chiude = true
		if vicini.get(l, {}).is_empty() and not chiude:
			_segnala(AVVISO if ovunque else ERRORE, "Strade chiuse", "Da %s non si esce più." % nome("luogo", l), "Non ha uscite né azioni che portano altrove." + (" Solo un evento può portare via il gruppo." if ovunque else ""), "luoghi", l, [{"nome": "Apri un'uscita verso", "tipo": "uscita", "id": l, "scelta": "luogo"}])
			continue
		# Un viaggio di sola andata: con quello che si ha per forza, di la' si puo' ancora finire?
		if necessarie == null:
			necessarie = _senza_ciascuna()
		var ha: Dictionary = {}
		for cosa in necessarie:
			if not necessarie[cosa]["cose"].has("luogo:" + l):
				ha[cosa] = true
		var di_la: Dictionary = allarga({"da": l, "ha": ha})
		if not _finali_di(di_la).is_empty():
			continue
		var mancano: Dictionary = {}
		for f in _elenco("finali"):
			_mancanti_di_la("finale:" + str(f.get("id", "")), di_la, {}, mancano)
		var cose: Array = mancano.keys().filter(func(x): return not x.begins_with("luogo:"))
		cose.sort()
		var firma: String = ",".join(cose)
		if gia.has(firma):
			continue
		gia[firma] = true
		_segnala(ERRORE, "Strade chiuse", "Chi arriva in %s troppo presto resta bloccato: indietro non si torna e nessun finale si raggiunge." % nome("luogo", l), ("Bisogna averci già portato: %s." % _alcuni(cose, 4)) if not cose.is_empty() else "Da lì in poi niente porta a un finale.", "luoghi", l, [{"nome": "Apri un'uscita verso", "tipo": "uscita", "id": l, "scelta": "luogo"}])


func _mancanti_di_la(cosa: String, st: Dictionary, visti: Dictionary, esito: Dictionary) -> void:
	if visti.has(cosa) or st["cose"].has(cosa):
		return
	visti[cosa] = true
	for i in _produttori.get(cosa, []):
		var f: Dictionary = fonti[i]
		if not f["luogo"].is_empty() and not st["cose"].has("luogo:" + f["luogo"]):
			if cosa.get_slice(":", 0) in ["indizio", "fatto", "oggetto"]:
				esito[cosa] = true
			continue
		for c in f["cond"]:
			for m in _mancanze(c, st):
				_mancanti_di_la(m, st, visti, esito)


## Che cosa si raggiunge togliendo una cosa per volta (fra quelle che servono).
var _cache_senza: Dictionary = {}

func _senza_ciascuna() -> Dictionary:
	if not _cache_senza.is_empty():
		return _cache_senza
	var servono: Dictionary = {}
	for f in fonti:
		for c in f["cond"]:
			for m in _mancanze(c, {"cose": {}, "orologi": {}}):
				if m.get_slice(":", 0) in ["indizio", "fatto", "oggetto"] and stato["cose"].has(m):
					servono[m] = true
	for m in servono:
		_cache_senza[m] = allarga({"senza": m})
	return _cache_senza


## Tiri che, se falliscono, chiudono una strada per sempre; e indizi
## obbligati che e' facile non trovare.
func _tiri_decisivi() -> void:
	if _finali_di(stato).is_empty():
		return
	var p := Partita.new()
	p.avventura = av
	var finali: int = _finali_di(stato).size()
	var luoghi: Array = stato["cose"].keys().filter(func(x): return x.begins_with("luogo:"))
	for a in _elenco("azioni"):
		if not a.has("prova") or a.get("ritentabile", false) or not a.get("una_volta", true) or a.get("una_al_giorno", false) or p._porta_scoperte(a):
			continue
		var id: String = str(a.get("id", ""))
		var st: Dictionary = allarga({"fallita": id})
		var persi: Array = luoghi.filter(func(x): return not st["cose"].has(x)) + _finali_di(stato).filter(func(x): return not st["cose"].has(x))
		if persi.is_empty():
			continue
		var tutti: bool = _finali_di(st).is_empty()
		_segnala(ERRORE if tutti else AVVISO, "Strade chiuse", "%s: se il tiro fallisce, %s." % [maiuscola(nome("azione", id)), "l'avventura non si può più finire" if tutti else "si perde per sempre una parte della storia"], "Non si può ritentare e non c'è un'altra strada verso: %s." % _alcuni(persi, 4), "azioni", id, [{"nome": "Rendi il tiro ritentabile", "tipo": "ritentabile", "id": id}])
	for cosa in _senza_ciascuna():
		if not cosa.begins_with("indizio:") or not _finali_di(_cache_senza[cosa]).is_empty():
			continue
		var chi: Array = _produttori.get(cosa, []).filter(func(i): return stato["fonti"].has(i))
		if chi.size() != 1 or fonti[chi[0]]["tipo"] != "azione":
			continue
		var a: Dictionary = _azione(fonti[chi[0]]["id"])
		var rami: Array = fonti[chi[0]]["da"].filter(func(d): return "%s:%s" % [d["k"], d["v"]] == cosa).map(func(d): return d["ramo"])
		var id_a: String = str(a.get("id", ""))
		if a.get("nascosta", false) and not a.get("importante", false):
			_segnala(AVVISO, "Indizi", "Senza %s non si finisce, ma lo dà una sola azione, ed è nascosta." % _nome_cosa(cosa), "Lo dà %s. Segnandola importante, chi riflette la scopre subito." % nome("azione", id_a), "azioni", id_a, [{"nome": "Segnala importante", "tipo": "importante", "id": id_a}])
		elif not rami.any(func(r): return r in ["sempre", "successo", "fallimento", ""]):
			_segnala(AVVISO, "Indizi", "Senza %s non si finisce, ma lo dà solo un tiro eccezionale." % _nome_cosa(cosa), "Lo dà %s, con un successo %s." % [nome("azione", id_a), " o ".join(rami)], "azioni", id_a)


# --- Doppioni -----------------------------------------------------------------------------

static func parole(t: String) -> Array:
	var pulito: String = ""
	for c in t.to_lower():
		pulito += c if c.to_upper() != c or c.is_valid_int() else " "
	return Array(pulito.split(" ", false)).filter(func(w): return not w in VUOTE)


func _doppioni() -> void:
	for gruppo in [["luoghi", "nome", "I luoghi", "luogo"], ["png", "nome", "I personaggi", "png"], ["indizi", "titolo", "Gli indizi", "indizio"], ["creature", "nome", "Le creature", "creatura"]]:
		var voci: Dictionary = _voci(gruppo[0])
		var ids: Array = voci.keys()
		var p: Dictionary = {}
		for id in ids:
			p[id] = parole(str(voci[id].get(gruppo[1], "")))
			p[id].sort()
		var testi: Dictionary = {}
		if gruppo[0] == "indizi":
			for id in ids:
				testi[id] = {}
				for w in parole(str(voci[id].get("testo", ""))):
					testi[id][w] = true
		for i in range(ids.size()):
			for j in range(i + 1, ids.size()):
				var a: Array = p[ids[i]]
				var b: Array = p[ids[j]]
				var uguali: bool = not a.is_empty() and a == b
				if gruppo[0] == "luoghi" and str(voci[ids[i]].get("zona", "")) != str(voci[ids[j]].get("zona", "")):
					uguali = false
				var forse: bool = gruppo[0] == "png" and not uguali and mini(a.size(), b.size()) == 1 and maxi(a.size(), b.size()) == 2 and (a if a.size() > b.size() else b).has((b if a.size() > b.size() else a)[0]) and str((b if a.size() > b.size() else a)[0]).length() > 3
				if testi.has(ids[i]) and testi[ids[i]].size() > 7 and testi[ids[j]].size() > 7:
					var comuni: int = testi[ids[i]].keys().filter(func(w): return testi[ids[j]].has(w)).size()
					uguali = uguali or float(comuni) / (testi[ids[i]].size() + testi[ids[j]].size() - comuni) > 0.75
				if uguali or forse:
					_segnala(NOTA if forse or gruppo[0] == "creature" else AVVISO, "Da rileggere", "%s «%s» e «%s» %s." % [gruppo[2], voci[ids[i]].get(gruppo[1], ids[i]), voci[ids[j]].get(gruppo[1], ids[j]), "potrebbero essere la stessa cosa" if forse else "sembrano lo stesso, letto due volte"], "", gruppo[0], str(ids[j]), [{"nome": "Unisci", "tipo": "unisci", "cosa": gruppo[3], "tieni": str(ids[i]), "togli": str(ids[j])}])


# --- Testi letti male -----------------------------------------------------------------------

func _testi() -> void:
	var tutti: Array = [["panoramica", "", str(av.get("inizio", {}).get("testo", "")), "Il testo d'apertura"]]
	for l in _voci("luoghi"):
		var v: Dictionary = av["luoghi"][l]
		tutti.append(["luoghi", l, "%s. %s %s" % [v.get("nome", ""), v.get("descrizione", ""), v.get("breve", "")], maiuscola(nome("luogo", l))])
		if str(v.get("descrizione", "")).length() < 25:
			_segnala(AVVISO, "Da rileggere", "%s non ha una descrizione." % maiuscola(nome("luogo", l)), "Chi arriva non legge niente: forse nel PDF sta in un'altra pagina.", "luoghi", l)
		if stato["cose"].has("luogo:" + l) and not _elenco("azioni").any(func(a): return str(a.get("luogo", "")) == l) and v.get("uscite", []).size() < 2:
			_segnala(NOTA, "Da rileggere", "In %s non c'è niente da fare." % nome("luogo", l), "Nessuna azione, e porta in un posto solo.", "luoghi", l)
	for a in _elenco("azioni"):
		var pezzi: Array = [str(a.get("etichetta", ""))]
		_testi_in(a.get("esiti", {}), pezzi)
		tutti.append(["azioni", str(a.get("id", "")), " ".join(pezzi), maiuscola(nome("azione", str(a.get("id", ""))))])
	for i in _voci("indizi"):
		tutti.append(["indizi", i, "%s. %s" % [av["indizi"][i].get("titolo", ""), av["indizi"][i].get("testo", "")], maiuscola(nome("indizio", i))])
		if str(av["indizi"][i].get("testo", "")).length() < 12:
			_segnala(AVVISO, "Da rileggere", "%s non dice niente." % maiuscola(nome("indizio", i)), "Il testo è vuoto o quasi.", "indizi", i)
	for x in _voci("png"):
		tutti.append(["png", x, "%s %s" % [av["png"][x].get("ruolo", ""), av["png"][x].get("descrizione", "")], maiuscola(nome("png", x))])
	for e in _elenco("eventi"):
		var pezzi_e: Array = []
		_testi_in(e.get("effetti", []), pezzi_e)
		tutti.append(["eventi", str(e.get("id", "")), " ".join(pezzi_e), maiuscola(nome("evento", str(e.get("id", ""))))])
	for f in _elenco("finali"):
		tutti.append(["finali", str(f.get("id", "")), str(f.get("testo", "")), maiuscola(nome("finale", str(f.get("id", ""))))])
	var regia := RegEx.create_from_string("(?i)\\b(i giocatori|ai giocatori|dei giocatori|il master|al master|il custode dovrebbe|il GM|game master|i PG|dei PG|ai PG|PNG|vedi (a )?pag\\w*|(a )?pag(ina|\\.) \\d+|see page|punti esperienza|tiro (su|di|contro) \\w+ (a|con) [+-]\\d|[+-]\\d+ a (Percezione|Osservazione|Furtività))\\b")
	for t in tutti:
		var w: PackedStringArray = str(t[2]).to_lower().replace(".", " ").replace(",", " ").split(" ", false)
		var inglesi: int = Array(w).filter(func(x): return x in INGLESI).size()
		if inglesi >= 3 and inglesi > w.size() * 0.1:
			_segnala(AVVISO, "Da rileggere", "%s è rimasto in inglese, almeno in parte." % t[3], "«%s»" % str(t[2]).left(110), t[0], t[1])
		var trovato: RegExMatch = regia.search(t[2])
		if trovato != null:
			var da: int = maxi(0, trovato.get_start() - 45)
			_segnala(AVVISO, "Da rileggere", "%s parla al Master, ma lo leggono i giocatori." % t[3], "«...%s...»" % str(t[2]).substr(da, 110).strip_edges(), t[0], t[1])


func _testi_in(nodo: Variant, esito: Array) -> void:
	if typeof(nodo) == TYPE_DICTIONARY:
		if typeof(nodo.get("testo")) == TYPE_STRING:
			esito.append(nodo["testo"])
		for k in nodo:
			_testi_in(nodo[k], esito)
	elif typeof(nodo) == TYPE_ARRAY:
		for x in nodo:
			_testi_in(x, esito)


# --- Persone e regole -------------------------------------------------------------------------

func _abilita_nota(n: String) -> bool:
	if _nomi_abilita.is_empty():
		for k in amb.abilita_base():
			_nomi_abilita[k] = true
		for k in amb.dati.get("grimorio", {}):
			_nomi_abilita[k] = true
		for k in ["ST", "DX", "IQ", "HT", "Vol", "Per", "FOR", "COS", "TAG", "DES", "FAS", "INT", "POT", "IST", "Idea", "Conoscenza", "Fortuna", "Sanità", "SAN"]:
			_nomi_abilita[k] = true
		for k in _nomi_abilita.keys():
			_nomi_abilita[str(k).get_slice(" (", 0)] = true
	return _nomi_abilita.has(n) or _nomi_abilita.has(n.get_slice(" (", 0))


func _persone() -> void:
	for a in _elenco("azioni"):
		for n in a.get("prova", {}).get("abilita", []):
			if not _abilita_nota(str(n)):
				var simile: String = ""
				var punti: float = 0.55
				# "HT-4": la caratteristica col modificatore attaccato.
				var base: String = str(n).get_slice("-", 0).get_slice("+", 0).strip_edges()
				if base.length() < str(n).length() and _nomi_abilita.has(base):
					simile = base
					punti = 1.0
				for k in _nomi_abilita:
					if str(k).similarity(str(n)) > punti:
						punti = str(k).similarity(str(n))
						simile = str(k)
				_segnala(AVVISO, "Persone e regole", "%s chiede un'abilità che il gioco non ha: «%s»." % [maiuscola(nome("azione", str(a.get("id", "")))), n], "Nessuno la possiede, quindi il tiro fallisce quasi sempre.", "azioni", str(a.get("id", "")), [{"nome": "Cambia in «%s»" % simile, "tipo": "abilita", "vecchio": str(n), "nuovo": simile}] if not simile.is_empty() else [{"nome": "Scegli l'abilità", "tipo": "abilita", "vecchio": str(n), "scelta": "abilita"}])
	for x in _voci("png"):
		if not stato["cose"].has("png:" + x) and not _voci("scontri").values().any(func(s): return JSON.stringify(s.get("alleati", [])).contains("\"%s\"" % x)):
			_segnala(NOTA, "Persone e regole", "%s non si incontra mai." % maiuscola(nome("png", x)), "Nessuna azione e nessun evento lo presenta ai giocatori.", "png", x, [{"nome": "Fallo incontrare in", "tipo": "incontra", "id": x, "scelta": "luogo"}])
	for c in _voci("creature"):
		if not _produttori.has("creatura:" + c):
			_segnala(NOTA, "Persone e regole", "%s non compare in nessuno scontro." % maiuscola(nome("creatura", c)), "", "creature", c)
		var speciali: Dictionary = av["creature"][c].get("speciali", {})
		if speciali.get("danni", {}).get("comuni", "") == "niente" and not speciali.has("debolezza") and not _armi_del_modulo().any(func(a): return Difese.ferisce(speciali, a)):
			var chiusi: Array = _voci("scontri").keys().filter(func(s): return not av["scontri"][s].has("ritirata") and av["scontri"][s].get("creature", []).any(func(x): return str(x.get("tipo", "")) == c))
			var rimedio: String = " Serve del fuoco, un'arma incantata, un incantesimo, una debolezza, o almeno una via di fuga."
			if chiusi.is_empty():
				_segnala(NOTA, "Persone e regole", "Nel modulo non c'è un'arma che ferisca %s." % nome("creatura", c), "Le armi comuni non gli fanno niente. Va bene se si deve fuggire o se si vince in un altro modo.", "creature", c)
			else:
				_segnala(AVVISO, "Persone e regole", "%s non si può né ferire né evitare." % maiuscola(nome("creatura", c)), "Le armi del modulo non gli fanno niente, e da %s non ci si può ritirare." % nome("scontro", chiusi[0]) + rimedio, "scontri", chiusi[0])
	var gurps: bool = str(amb.dati.get("sistema", "d100")) == "gurps"
	var visti: Dictionary = {}
	for i in _elenco("investigatori"):
		var n: String = str(i.get("nome", ""))
		var chiave: String = " ".join(parole(n))
		if visti.has(chiave):
			_segnala(AVVISO, "Persone e regole", "Il personaggio pronto «%s» c'è due volte." % n, "", "investigatori", n, [{"nome": "Togli il doppione", "tipo": "elimina", "tabella": "investigatori", "id": n}])
		visti[chiave] = true
		if i.get("abilita", {}).size() < 3:
			_segnala(AVVISO, "Persone e regole", "Il personaggio pronto «%s» non sa fare quasi niente." % n, "Ha %d abilità: forse la scheda non è stata letta, o non è un personaggio da giocare." % i.get("abilita", {}).size(), "investigatori", n, [{"nome": "Toglilo", "tipo": "elimina", "tabella": "investigatori", "id": n}])
		for k in i.get("caratteristiche", {}):
			var v: float = float(i["caratteristiche"][k])
			if v <= 0 or (gurps and v > 30) or (not gurps and (v > 200 or v < 10)):
				_segnala(AVVISO, "Persone e regole", "«%s» ha %s %d: sembra un numero letto male." % [n, k, int(v)], "", "investigatori", n)
	for c in _voci("creature"):
		for k in av["creature"][c].get("caratteristiche", {}):
			var v2: float = float(av["creature"][c]["caratteristiche"][k])
			if v2 < 0 or (gurps and v2 > 60):
				_segnala(AVVISO, "Persone e regole", "%s ha %s %d: sembra un numero letto male." % [maiuscola(nome("creatura", c)), k, int(v2)], "", "creature", c)


# --- Mappe e immagini -----------------------------------------------------------------------------

## Tutto quello con cui si puo' colpire: armi del modulo e oggetti che si
## portano o si trovano, piu' la magia di chi conosce incantesimi.
func _armi_del_modulo() -> Array:
	var armi: Array = _voci("armi").values()
	var oggetti: Array = stato["cose"].keys().filter(func(x): return x.begins_with("oggetto:")).map(func(x): return x.trim_prefix("oggetto:"))
	for o in oggetti:
		if not _voci("armi").has(o):
			armi.append(amb.arma_per_nome(o))
	for i in _elenco("investigatori"):
		if not i.get("incantesimi", []).is_empty():
			armi.append({"natura": ["magia", "fuoco"]})
	return armi.filter(func(a): return not a.is_empty())


func _mappe() -> void:
	var sparse: Dictionary = {}
	for l in _voci("luoghi"):
		for m in av["luoghi"][l].get("mappa", {}):
			if not _esiste_mappa(m):
				_segnala(ERRORE, "Mappe e immagini", "%s è segnato su una mappa che non esiste: «%s»." % [maiuscola(nome("luogo", l)), m], "", "luoghi", l, [{"nome": "Toglilo dalla mappa", "tipo": "togli_mappa", "id": l, "mappa": m}])
			else:
				sparse[m] = int(sparse.get(m, 0)) + 1
	for m in _voci("mappe"):
		var d: Dictionary = av["mappe"][m]
		if not sparse.has(m):
			_segnala(AVVISO, "Mappe e immagini", "Sulla mappa «%s» non c'è nessun luogo." % d.get("titolo", m), "Aprila e trascina i luoghi al loro posto.", "mappe", m)
		for gruppo in ["nebbia", "stanze"]:
			for n in d.get(gruppo, []):
				for l in n.get("luoghi", []):
					if not _esiste("luogo", str(l)):
						_segnala(AVVISO, "Mappe e immagini", "Sulla mappa «%s» la zona «%s» si scopre da un luogo che non esiste: «%s»." % [d.get("titolo", m), n.get("id", ""), l], "", "mappe", m, [{"nome": "Toglilo", "tipo": "togli", "cosa": "luogo", "id": str(l)}])
				if n.get("luoghi", []).is_empty() and not n.has("rivela") and not _svelata_da_effetti(str(n.get("id", ""))):
					_segnala(AVVISO, "Mappe e immagini", "Sulla mappa «%s» la zona «%s» resta sempre nascosta." % [d.get("titolo", m), n.get("id", "")], "Nessun luogo la scopre.", "mappe", m)
		_file(str(d.get("file", "")), "La mappa «%s»" % d.get("titolo", m), "mappe", m)
	# Luoghi senza posizione dove il resto della zona ce l'ha.
	var zone: Dictionary = {}
	for m in _voci("mappe"):
		for z in av["mappe"][m].get("zone", []):
			zone[z] = m
	var assenti: Dictionary = {}
	for l in _voci("luoghi"):
		var z: String = str(av["luoghi"][l].get("zona", ""))
		if av["luoghi"][l].get("mappa", {}).is_empty() and zone.has(z) and sparse.has(zone[z]):
			if not assenti.has(zone[z]):
				assenti[zone[z]] = []
			assenti[zone[z]].append("luogo:" + l)
	for m in assenti:
		_segnala(NOTA, "Mappe e immagini", "Sulla mappa «%s» manca%s %s." % [av["mappe"][m].get("titolo", m), "no" if assenti[m].size() > 1 else "", _alcuni(assenti[m], 5)], "Aprila e trascina i luoghi al loro posto, se ci sono.", "mappe", m)
	for d in _voci("documenti"):
		_file(str(av["documenti"][d].get("file", "")), maiuscola(nome("documento", d)), "documenti", d)
		if not stato["cose"].has("documento:" + d):
			_segnala(NOTA, "Mappe e immagini", "%s non viene mai mostrato." % maiuscola(nome("documento", d)), "", "documenti", d, [{"nome": "Mostralo in", "tipo": "da", "cosa": "documento", "id": d, "scelta": "luogo"}])
	for gruppo in ["png", "creature"]:
		for x in _voci(gruppo):
			_file(str(av[gruppo][x].get("ritratto", "")), "Il ritratto di «%s»" % av[gruppo][x].get("nome", x), gruppo, x)
	for i in _elenco("investigatori"):
		_file(str(i.get("ritratto", "")), "Il ritratto di «%s»" % i.get("nome", ""), "investigatori", str(i.get("nome", "")))


func _esiste_mappa(m: String) -> bool:
	return _voci("mappe").has(m)


func _svelata_da_effetti(id: String) -> bool:
	return JSON.stringify(av.get("azioni", [])).contains("\"svela\":\"%s\"" % id) or JSON.stringify(av.get("eventi", [])).contains("\"svela\":\"%s\"" % id)


func _file(percorso: String, cosa: String, sezione: String, id: String) -> void:
	if file.is_empty() or percorso.is_empty() or file.has(percorso):
		return
	_segnala(ERRORE, "Mappe e immagini", "%s indica un'immagine che nello zip non c'è." % cosa, percorso, sezione, id)


# --- Rimedi --------------------------------------------------------------------------------------------

## Applica un rimedio; scelta e' il luogo scelto, quando il rimedio lo chiede.
## Restituisce [sezione, id] da aprire dopo, o [] se non serve.
func ripara(r: Dictionary, scelta: String = "") -> Array:
	match r["tipo"]:
		"inizio":
			var inizio: Dictionary = av.get("inizio", {})
			inizio["luogo"] = scelta
			av["inizio"] = inizio
		"collega":
			_uscita(scelta, r["id"])
			_uscita(r["id"], scelta)
			return ["luoghi", r["id"]]
		"uscita":
			_uscita(r["id"], scelta)
		"sposta_azione":
			_azione(r["id"])["luogo"] = scelta
		"azione_doppia":
			var trovate: Array = _elenco("azioni").filter(func(a): return str(a.get("id", "")) == r["id"])
			trovate[-1]["id"] = _libero("azioni", r["id"])
		"sostituisci":
			sostituisci(av, r["cosa"], r["vecchio"], r.get("nuovo", scelta))
		"togli":
			togli(av, r["cosa"], r["id"])
		"ritentabile", "importante":
			_azione(r["id"])[r["tipo"]] = true
		"abilita":
			for a in _elenco("azioni"):
				var elenco: Array = a.get("prova", {}).get("abilita", [])
				for i in range(elenco.size()):
					if str(elenco[i]) == r["vecchio"]:
						elenco[i] = r.get("nuovo", scelta)
		"elimina":
			if typeof(av.get(r["tabella"])) == TYPE_DICTIONARY:
				av[r["tabella"]].erase(r["id"])
			else:
				for i in range(av[r["tabella"]].size() - 1, -1, -1):
					if str(av[r["tabella"]][i].get("id", av[r["tabella"]][i].get("nome", ""))) == r["id"]:
						av[r["tabella"]].remove_at(i)
						break
		"casa":
			for m in r["mosse"]:
				RegoleCasa.applica(av, m, file)
		"togli_mappa":
			av["luoghi"][r["id"]]["mappa"].erase(r["mappa"])
		"unisci":
			unisci(av, r["cosa"], r["tieni"], r["togli"])
		"da":
			var titolo: String = {"indizio": _voci("indizi").get(r["id"], {}).get("titolo", ""), "documento": _voci("documenti").get(r["id"], {}).get("titolo", ""), "oggetto": r["id"]}.get(r["cosa"], "")
			return _azione_nuova(scelta, "Esamina: %s" % titolo if r["cosa"] in ["indizio", "documento"] else ("Prendi: %s" % titolo if r["cosa"] == "oggetto" else "Da scrivere (%s)" % r["id"]), [{r["cosa"]: r["id"]}])
		"da_scontro":
			return _azione_nuova(scelta, "Affronta: %s" % _voci("scontri").get(r["id"], {}).get("nome", r["id"]), [{"scontro": r["id"]}])
		"incontra":
			return _azione_nuova(scelta, "Parla con %s" % _voci("png").get(r["id"], {}).get("nome", r["id"]), [{"incontra": r["id"]}])
		"finale":
			return _azione_nuova(scelta, "Chiudi la storia", [{"finale": r["id"]}])
	return []


func _uscita(da: String, verso: String) -> void:
	if da == verso or not _voci("luoghi").has(da):
		return
	var uscite: Array = av["luoghi"][da].get("uscite", [])
	if not uscite.any(func(u): return str(u.get("verso", "")) == verso):
		uscite.append({"verso": verso, "minuti": 5})
	av["luoghi"][da]["uscite"] = uscite


func _libero(chiave: String, base: String) -> String:
	var n: int = 2
	var presi: Array = av[chiave].keys() if typeof(av.get(chiave)) == TYPE_DICTIONARY else _elenco(chiave).map(func(v): return str(v.get("id", "")))
	if not presi.has(base):
		return base
	while presi.has("%s_%d" % [base, n]):
		n += 1
	return "%s_%d" % [base, n]


func _azione_nuova(luogo: String, etichetta: String, effetti: Array) -> Array:
	var id: String = _libero("azioni", "fai_" + str(effetti[0].values()[0]).validate_node_name().to_lower().replace(" ", "_"))
	var azioni: Array = _elenco("azioni")
	azioni.append({"id": id, "luogo": luogo, "etichetta": etichetta, "minuti": 10, "esiti": {"sempre": effetti}})
	av["azioni"] = azioni
	return ["azioni", id]


# --- Cambiare un identificativo dappertutto ---------------------------------------------------------------

const CHIAVI := {
	"luogo": {"valori": ["luogo", "verso", "sposta", "visitato", "scena_privata"], "elenchi": ["qualcuno_in", "qualcuno_attivo", "tutti_in", "luoghi", "lati", "nuove"], "chiavi_di": ["luoghi"]},
	"indizio": {"valori": ["indizio"], "elenchi": ["indizi", "fra"], "chiavi_di": []},
	"fatto": {"valori": ["fatto", "togli_fatto"], "elenchi": ["fatti"], "chiavi_di": []},
	"png": {"valori": ["incontra", "con", "png"], "elenchi": ["incontra", "alleati"], "chiavi_di": []},
	"scontro": {"valori": ["scontro"], "elenchi": [], "chiavi_di": []},
	"creatura": {"valori": ["creatura", "tipo"], "elenchi": [], "chiavi_di": []},
	"orologio": {"valori": ["azzera_orologio"], "elenchi": ["orologio"], "chiavi_di": []},
	"documento": {"valori": ["documento"], "elenchi": [], "chiavi_di": []},
	"finale": {"valori": ["finale"], "elenchi": [], "chiavi_di": []},
	"oggetto": {"valori": ["oggetto", "togli_oggetto"], "elenchi": [], "chiavi_di": []},
	"mappa": {"valori": [], "elenchi": [], "chiavi_di": ["mappa"]},
}


## Cambia tutti i riferimenti a "vecchio" (non la voce stessa).
static func sostituisci(nodo: Variant, tipo: String, vecchio: String, nuovo: String) -> void:
	if not CHIAVI.has(tipo):
		return
	var regole: Dictionary = CHIAVI[tipo]
	if typeof(nodo) == TYPE_ARRAY:
		for x in nodo:
			sostituisci(x, tipo, vecchio, nuovo)
		return
	if typeof(nodo) != TYPE_DICTIONARY:
		return
	for k in nodo.keys():
		var v: Variant = nodo[k]
		if typeof(v) == TYPE_STRING and k in regole["valori"] and v == vecchio:
			nodo[k] = nuovo
		elif typeof(v) == TYPE_ARRAY and k in regole["elenchi"]:
			for i in range(v.size()):
				if typeof(v[i]) == TYPE_STRING and v[i] == vecchio:
					v[i] = nuovo
		if typeof(v) == TYPE_DICTIONARY and k in regole["chiavi_di"] and v.has(vecchio) and vecchio != nuovo and not (tipo == "luogo" and nodo.has("azioni")):
			if not v.has(nuovo):
				v[nuovo] = v[vecchio]
			v.erase(vecchio)
		sostituisci(v, tipo, vecchio, nuovo)


## Toglie ogni riferimento a qualcosa che non esiste piu': effetti, uscite,
## voci di elenco. Le condizioni che lo citano diventano sempre vere.
static func togli(nodo: Variant, tipo: String, id: String) -> void:
	var regole: Dictionary = CHIAVI.get(tipo, {"valori": [tipo], "elenchi": [], "chiavi_di": []})
	if typeof(nodo) == TYPE_ARRAY:
		for i in range(nodo.size() - 1, -1, -1):
			var v: Variant = nodo[i]
			if typeof(v) != TYPE_DICTIONARY and typeof(v) != TYPE_ARRAY:
				continue
			var pieno: bool = not v.is_empty()
			togli(v, tipo, id)
			if pieno and typeof(v) == TYPE_DICTIONARY and (v.is_empty() or v.keys() == ["se"] or v.keys() == ["minuti"] or (v.has("minuti") and v.has("condizione") and v.size() == 2)):
				nodo.remove_at(i)
		return
	if typeof(nodo) != TYPE_DICTIONARY:
		return
	for k in nodo.keys():
		var v: Variant = nodo[k]
		if typeof(v) == TYPE_STRING and k in regole["valori"] and v == id:
			nodo.erase(k)
			continue
		if typeof(v) == TYPE_ARRAY and k in regole["elenchi"]:
			if k == "orologio":
				if not v.is_empty() and str(v[0]) == id:
					nodo.erase(k)
				continue
			while v.has(id):
				v.erase(id)
			if v.is_empty() and k in ["qualcuno_in", "qualcuno_attivo", "tutti_in"]:
				nodo.erase(k)
			continue
		togli(v, tipo, id)
		if k == "non" and typeof(v) == TYPE_DICTIONARY and v.is_empty():
			nodo.erase(k)


## Due voci che sono la stessa: tiene la prima, coi testi piu' lunghi.
static func unisci(a: Dictionary, tipo: String, tieni: String, via: String) -> void:
	var tabella: Dictionary = a[TABELLE[tipo]]
	var buona: Dictionary = tabella[tieni]
	var doppia: Dictionary = tabella[via]
	for k in doppia:
		if not buona.has(k):
			buona[k] = doppia[k]
		elif typeof(doppia[k]) == TYPE_STRING and typeof(buona[k]) == TYPE_STRING and k in ["descrizione", "testo", "breve", "ruolo"] and doppia[k].length() > buona[k].length():
			buona[k] = doppia[k]
		elif k == "uscite":
			for u in doppia[k]:
				if not buona[k].any(func(x): return x.get("verso", "") == u.get("verso", "")):
					buona[k].append(u)
		elif k == "mappa":
			buona[k].merge(doppia[k])
	tabella.erase(via)
	sostituisci(a, tipo, via, tieni)
	if tipo == "luogo":
		for l in tabella:
			var viste: Dictionary = {}
			var uscite: Array = []
			for u in tabella[l].get("uscite", []):
				if u.get("verso", "") != l and not viste.has(u.get("verso", "")):
					viste[u.get("verso", "")] = true
					uscite.append(u)
			tabella[l]["uscite"] = uscite
