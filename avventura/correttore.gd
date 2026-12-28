class_name Correttore
extends RefCounted
## Dai problemi alle correzioni pronte. Guarda quello che dicono il verificatore
## e le partite di prova, e per ogni punto sbagliato o senza uscita prepara una
## correzione completa: l'uscita verso il posto giusto, l'azione che manca, il
## suggerimento messo dove serve. Le correzioni del verificatore si provano su
## una copia: si propongono solo se il problema sparisce davvero.
##   {"tipo": "correggi", "gruppo", "chiave", "titolo", "perche", "proposta",
##    "mosse": [...], "sezione", "id", "pagina": 0}

const GRUPPI := [["strade", "Strade"], ["blocchi", "Blocchi"], ["scontri", "Scontri"], ["indizi", "Indizi"], ["casa", "Regole della casa"], ["altro", "Altro"]]

var av: Dictionary
var amb: Ambientazione
var file: Dictionary
var a_mano: Array = []     # problemi per cui serve scrivere: [{testo, sezione, id}]
var _v: Verificatore
var _fatte: Dictionary = {}


func _init(avventura: Dictionary, ambientazione: Ambientazione, immagini: Dictionary = {}) -> void:
	av = avventura
	amb = ambientazione
	file = immagini


## Dentro il modulo restano le correzioni gia' fatte e quelle rifiutate: riaprendolo
## non si ricomincia da capo. {"correttore": {"fatte": {soggetto: volte}, "no": {chiave: true}}}
static func ricorda_fatta(a: Dictionary, x: Dictionary) -> void:
	if str(x.get("soggetto", "")).is_empty():
		return
	var m: Dictionary = a.get("correttore", {})
	var fatte: Dictionary = m.get("fatte", {})
	fatte[x["soggetto"]] = int(fatte.get(x["soggetto"], 0)) + 1
	m["fatte"] = fatte
	a["correttore"] = m


static func ricorda_no(a: Dictionary, x: Dictionary) -> void:
	var m: Dictionary = a.get("correttore", {})
	var no: Dictionary = m.get("no", {})
	no[x["chiave"]] = true
	m["no"] = no
	a["correttore"] = m


## Un punto gia' corretto torna solo se e' ancora grave: le partite sono tirate
## a caso, e qualche gruppo sfortunato c'e' sempre.
var gia_corrette: int = 0

func _ancora(x: Dictionary, soggetto: String, grave: bool) -> Dictionary:
	if x.is_empty():
		return x
	x["soggetto"] = soggetto
	var volte: int = int(av.get("correttore", {}).get("fatte", {}).get(soggetto, 0))
	if volte > 0 and not (grave and volte < 3):
		_lasciate[soggetto] = true
		return {}
	return x


var _lasciate: Dictionary = {}

func proponi(collaudo: Collaudo = null) -> Array:
	var no: Dictionary = av.get("correttore", {}).get("no", {})
	_lasciate = {}
	var elenco: Array = _tutte(collaudo).filter(func(x): return not no.has(x["chiave"]))
	gia_corrette = _lasciate.size()
	return elenco


func _tutte(collaudo: Collaudo) -> Array:
	_v = Verificatore.new(av, amb, file)
	_v.esamina()
	_fatte = {}
	a_mano = []
	var elenco: Array = []
	for p in _v.problemi:
		if p["livello"] > 1:
			continue
		var c: Dictionary = _dal_problema(p)
		if c.is_empty():
			a_mano.append(p)
		elif not _fatte.has(c["chiave"]):
			_fatte[c["chiave"]] = true
			elenco.append(c)
	for x in RegoleCasa.mancanze(av, _v, file):
		_fatte[x["chiave"]] = true
		elenco.append(_nuova("casa", x["chiave"], x["testo"], x["perche"], x["proposta"], x["mosse"], x["sezione"], x["id"]))
	# Quello che e' solo la conseguenza di un altro problema sparisce con lui.
	if not a_mano.is_empty() and not elenco.is_empty():
		var copia: Dictionary = av.duplicate(true)
		for c in elenco:
			Correttore.applica(copia, amb, c["mosse"], file)
		var dopo := Verificatore.new(copia, amb, file)
		dopo.esamina()
		a_mano = a_mano.filter(func(p): return dopo.problemi.any(func(x): return x["testo"] == p["testo"]))
	if collaudo != null and collaudo.ragionano:
		for c in _dai_blocchi(collaudo) + _dagli_scontri(collaudo) + _dagli_indizi(collaudo):
			if not _fatte.has(c["chiave"]):
				_fatte[c["chiave"]] = true
				elenco.append(c)
	return elenco


func _nuova(gruppo: String, chiave: String, titolo: String, perche: String, proposta: String, mosse: Array, sezione: String, id: String) -> Dictionary:
	return {"tipo": "correggi", "gruppo": gruppo, "chiave": chiave, "titolo": titolo, "perche": perche, "proposta": proposta, "mosse": mosse, "sezione": sezione, "id": id, "pagina": 0}


# --- Applicare --------------------------------------------------------------------------

static func applica(a: Dictionary, ambientazione: Ambientazione, mosse: Array, immagini: Dictionary = {}) -> void:
	var v := Verificatore.new(a, ambientazione, immagini)
	for m in mosse:
		match m["m"]:
			"casa":
				RegoleCasa.applica(a, m, immagini)
			"rimedio":
				v.ripara(m["r"], str(m.get("scelta", "")))
			"uscita":
				v._uscita(m["da"], m["a"])
				for u in a["luoghi"][m["da"]].get("uscite", []):
					if str(u.get("verso", "")) == m["a"] and m.has("minuti"):
						u["minuti"] = m["minuti"]
			"azione":
				var dati: Dictionary = m["dati"].duplicate(true)
				dati["id"] = v._libero("azioni", str(dati["id"]))
				a["azioni"] = a.get("azioni", []) + [dati]
			"campo":
				var az: Dictionary = v._azione(m["azione"])
				for k in m["campi"]:
					if m["campi"][k] == null:
						az.erase(k)
					else:
						az[k] = m["campi"][k]
			"difficolta":
				v._azione(m["azione"])["prova"]["difficolta"] = m["valore"]
			"scontro":
				var sc: Dictionary = a["scontri"][m["id"]]
				if m.has("numero"):
					sc["creature"][m["quale"]]["numero"] = m["numero"]
				if m.has("ritirata"):
					sc["ritirata"] = {"verso": m["ritirata"]}
			"pf":
				a["creature"][m["id"]]["pf_max"] = m["valore"]
			"effetto":
				var elenco: Array = _ramo(a, m["dove"])
				# "Non trovate niente" non puo' restare accanto a "ci riuscite".
				for vecchio in m.get("al_posto", []):
					for e in elenco.filter(func(x): return typeof(x) == TYPE_DICTIONARY and str(x.get("testo", "")).contains(vecchio)):
						elenco.erase(e)
				for e in m["effetti"]:
					if not elenco.any(func(x): return JSON.stringify(x) == JSON.stringify(e)):
						elenco.append(e.duplicate(true))


## La lista di effetti di un'azione, un evento, uno scontro o un orologio.
static func _ramo(a: Dictionary, dove: Array) -> Array:
	var voce: Dictionary = {}
	match dove[0]:
		"azione", "evento":
			for x in a.get("azioni" if dove[0] == "azione" else "eventi", []):
				if str(x.get("id", "")) == dove[1]:
					voce = x
			if dove[0] == "azione":
				voce["esiti"] = voce.get("esiti", {})
				voce = voce["esiti"]
		"scontro":
			voce = a["scontri"][dove[1]]
		"orologio":
			voce = a["orologi"][dove[1]]["passi"]
	var ramo: String = "effetti" if dove[0] == "evento" else str(dove[2])
	if typeof(voce.get(ramo)) != TYPE_ARRAY:
		voce[ramo] = []
	return voce[ramo]


# --- Dal verificatore --------------------------------------------------------------------

func _dal_problema(p: Dictionary) -> Dictionary:
	for r in p["rimedi"]:
		var scelte: Array = [""]
		if r.has("scelta"):
			scelte = _scelte(r, p)
		for s in scelte.slice(0, 4):
			var mosse: Array = [{"m": "rimedio", "r": r, "scelta": s}]
			if not _funziona(p, mosse):
				continue
			var cosa: String = str(r["nome"]).trim_suffix("...")
			if r.has("scelta"):
				cosa += " " + (_v.nome("luogo", s) if r["scelta"] == "luogo" else "«%s»" % s)
			return _nuova("strade" if p["categoria"] == "Strade chiuse" else ("indizi" if p["categoria"] == "Indizi" else "altro"), "v:" + p["testo"], p["testo"], p["perche"],
				"%s.%s" % [cosa, _come_mai(r, s)], mosse, p["sezione"], p["id"])
	return {}


## Prova su una copia: il problema sparisce e non ne nascono altri?
func _funziona(p: Dictionary, mosse: Array) -> bool:
	var copia: Dictionary = av.duplicate(true)
	Correttore.applica(copia, amb, mosse, file)
	var dopo := Verificatore.new(copia, amb, file)
	dopo.esamina()
	return not dopo.problemi.any(func(x): return x["testo"] == p["testo"]) and dopo.quanti(0) <= _v.quanti(0) and dopo.quanti(0) + dopo.quanti(1) <= _v.quanti(0) + _v.quanti(1)


func _come_mai(r: Dictionary, scelta: String) -> String:
	if not r.has("scelta") or r["scelta"] != "luogo":
		return ""
	match r["tipo"]:
		"uscita", "collega":
			return " È il posto più vicino nella storia: puoi cambiarlo con «Apri»."
		"da", "incontra", "da_scontro":
			return " È il posto dove se ne parla di più. Si crea un'azione: poi scrivila come preferisci."
	return ""


## Le scelte possibili per un rimedio, dalla piu' probabile.
func _scelte(r: Dictionary, p: Dictionary) -> Array:
	if r["scelta"] != "luogo":
		return []
	var luoghi: Dictionary = av.get("luoghi", {})
	var voti: Array = []
	var meta: String = str(r.get("id", p.get("id", "")))
	var testo: String = ""
	if not luoghi.has(meta) or not r["tipo"] in ["uscita", "collega"]:
		for tabella in ["indizi", "png", "documenti", "scontri", "creature"]:
			var x: Dictionary = av.get(tabella, {}).get(meta, {}) if typeof(av.get(tabella, {})) == TYPE_DICTIONARY else {}
			testo += " %s %s %s %s" % [x.get("nome", ""), x.get("titolo", ""), x.get("testo", ""), x.get("descrizione", "")]
		testo += " " + meta.replace("_", " ")
	for l in luoghi:
		if l == meta:
			continue
		var voto: float = 0.0
		if not _v.stato["cose"].has("luogo:" + l):
			voto -= 20.0
		if r["tipo"] in ["uscita", "collega"] and luoghi.has(meta):
			voto += _vicinanza(meta, l)
		else:
			voto += _parlano(testo, l)
		voti.append([voto, l])
	voti.sort_custom(func(a, b): return a[0] > b[0])
	return voti.map(func(x): return x[1])


func _vicinanza(a: String, b: String) -> float:
	var la: Dictionary = av["luoghi"][a]
	var lb: Dictionary = av["luoghi"][b]
	var voto: float = 0.0
	if _porta_a(b).has(a):
		voto += 9.0
	if _porta_a(a).has(b):
		voto += 6.0
	if str(la.get("zona", "")) == str(lb.get("zona", "")):
		voto += 3.0
	for m in la.get("mappa", {}):
		if lb.get("mappa", {}).has(m):
			voto += 4.0 * (1.0 - Vector2(la["mappa"][m][0], la["mappa"][m][1]).distance_to(Vector2(lb["mappa"][m][0], lb["mappa"][m][1])))
	voto += 2.0 * _comuni(str(la.get("nome", "")), "%s %s" % [lb.get("nome", ""), lb.get("descrizione", "")])
	return voto


## Dove porta un luogo, contando anche le azioni che spostano.
func _porta_a(l: String) -> Dictionary:
	var mete: Dictionary = {}
	for u in av["luoghi"].get(l, {}).get("uscite", []):
		mete[str(u.get("verso", ""))] = {"minuti": int(u.get("minuti", 5)), "libera": u.get("condizione", {}).is_empty()}
	for a in av.get("azioni", []):
		if str(a.get("luogo", "")) == l:
			for ramo in ["sempre", "successo"]:
				for e in a.get("esiti", {}).get(ramo, []):
					if typeof(e) == TYPE_DICTIONARY and e.has("sposta") and not mete.has(str(e["sposta"])):
						mete[str(e["sposta"])] = {"minuti": int(a.get("minuti", 10)), "libera": a.get("condizione", {}).is_empty() and not a.get("una_volta", true)}
	return mete


static func _radici(t: String) -> Dictionary:
	var r: Dictionary = {}
	for w in Verificatore.parole(t):
		if w.length() >= 4:
			r[w.left(5)] = true
	return r


static func _comuni(a: String, b: String) -> float:
	var ra: Dictionary = _radici(a)
	var rb: Dictionary = _radici(b)
	return float(ra.keys().filter(func(w): return rb.has(w)).size())


func _parlano(testo: String, l: String) -> float:
	var x: Dictionary = av["luoghi"][l]
	var voto: float = 2.0 * _comuni(testo, str(x.get("nome", ""))) + _comuni(testo, str(x.get("descrizione", "")))
	for a in av.get("azioni", []):
		if str(a.get("luogo", "")) == l:
			voto += 0.6 * _comuni(testo, "%s %s" % [a.get("etichetta", ""), JSON.stringify(a.get("esiti", {}))])
	return voto


# --- Dalle partite di prova -----------------------------------------------------------------

func _dai_blocchi(c: Collaudo) -> Array:
	var elenco: Array = []
	for l in c._fermi:
		var quota: int = c._percento(c._fermi[l]["partite"])
		# Un gruppo solo che si perde e' sfortuna, non un difetto del modulo.
		if c._fermi[l]["partite"] < mini(2, c.partite) or quota < 5 or not av.get("luoghi", {}).has(l):
			continue
		var testa: String = "%s dei gruppi si ferma in %s." % [Collaudo._quota(quota, "Il"), _v.nome("luogo", l)]
		var ritorno: Dictionary = _ancora(_ritorno(l, testa), "fermi:" + l, quota >= 15)
		if not ritorno.is_empty():
			elenco.append(ritorno)
		var resta: Dictionary = c._fermi[l]["resta"]
		var cose: Array = resta.keys()
		cose.sort_custom(func(a, b): return Collaudo._somma(resta[a]) > Collaudo._somma(resta[b]))
		for id in cose.slice(0, 2):
			var x: Dictionary = _ancora(_per_azione(id, Collaudo._piu_spesso(resta[id]), testa, l), "azione:" + str(id), quota >= 15)
			if not x.is_empty():
				elenco.append(x)
	var blocchi: Array = c._blocchi.values()
	blocchi.sort_custom(func(a, b): return a["partite"] * a["mosse"] > b["partite"] * b["mosse"])
	for b in blocchi:
		var quota: int = c._percento(b["partite"])
		if quota < 8:
			continue
		var perche: String = Collaudo._piu_spesso(b["perche"])
		var dove: String = Collaudo._piu_spesso(b["dove"])
		var testa: String = "%s dei gruppi gira a vuoto, quasi sempre in %s." % [Collaudo._quota(quota, "Il"), _v.nome("luogo", dove)]
		var x: Dictionary = {}
		match b["tipo"]:
			"azione":
				x = _per_azione(b["id"], perche, testa, dove)
			"luogo":
				x = _verso_luogo(b["id"], testa)
			"attesa":
				x = _attesa(dove, testa, {})
		x = _ancora(x, "%s:%s" % [b["tipo"], b.get("id", dove)], quota >= 20)
		if not x.is_empty():
			elenco.append(x)
	return elenco


func _per_azione(id: String, perche: String, testa: String, dove: String) -> Dictionary:
	var a: Dictionary = _v._azione(id)
	if a.is_empty():
		return {}
	var nome: String = "«%s»" % str(a.get("etichetta", id)).left(70)
	var ore: Array = _ore(a.get("condizione", {}))
	if perche == "ora" or (perche in ["dopo", "tempo"] and not ore.is_empty()):
		return _attesa(str(a.get("luogo", dove)), testa, a)
	match perche:
		"nascosta":
			var gia: bool = a.get("importante", false)
			return _nuova("blocchi", "n:" + id, testa, "Li sbloccherebbe %s, ma è nascosta e niente la suggerisce." % nome,
				"Diventa un'azione che si vede subito." if gia else "Diventa importante: chi si ferma a riflettere la scopre al primo colpo.",
				[{"m": "campo", "azione": id, "campi": {"nascosta": null} if gia else {"importante": true}}], "azioni", id)
		"tiro":
			return _tiro(a, testa, "blocchi")
	return _ricorda(id, a.get("condizione", {}), str(a.get("luogo", "")), testa, "blocchi", nome)


## Un tiro che ferma la storia: si riesce comunque, ma costa tempo.
func _tiro(a: Dictionary, testa: String, gruppo: String) -> Dictionary:
	if not a.has("prova"):
		return {}
	var id: String = str(a["id"])
	var nome: String = "«%s»" % str(a.get("etichetta", id)).left(70)
	if str(a["prova"].get("difficolta", "normale")) in ["arduo", "estremo"]:
		return _nuova(gruppo, "t:" + id, testa, "Il tiro di %s è troppo difficile." % nome, "La difficoltà scende a normale.", [{"m": "difficolta", "azione": id, "valore": "normale"}], "azioni", id)
	var porta: Array = a.get("esiti", {}).get("successo", []).filter(func(e): return typeof(e) == TYPE_DICTIONARY and ["indizio", "fatto", "oggetto", "documento", "sposta"].any(func(k): return e.has(k)))
	if porta.is_empty() or a.get("esiti", {}).get("fallimento", []).any(func(e): return typeof(e) == TYPE_DICTIONARY and porta.any(func(x): return JSON.stringify(x) == JSON.stringify(e))):
		return {}
	return _nuova(gruppo, "t:" + id, testa, "Il tiro di %s fallisce spesso, e senza quello la storia si ferma." % nome,
		"Chi fallisce ci riesce lo stesso, ma perde un'ora: il tiro decide quanto costa, non se si va avanti.",
		[{"m": "effetto", "dove": ["azione", id, "fallimento"], "al_posto": ["Non trovate niente di utile, per ora.", "non si fida abbastanza di voi"], "effetti": porta + a["esiti"].get("successo", []).filter(func(e): return typeof(e) == TYPE_DICTIONARY and e.has("testo")) + [{"testo": "Non è stato facile: ci avete messo molto più del previsto."}, {"tempo": 60}]}], "azioni", id)


## Le fasce orarie dentro una condizione: [["11:30", "12:30"], ...]
static func _ore(c: Variant, nega: bool = false) -> Array:
	var esito: Array = []
	if typeof(c) == TYPE_ARRAY:
		for x in c:
			esito.append_array(_ore(x, nega))
	elif typeof(c) == TYPE_DICTIONARY:
		if c.has("ora_tra"):
			esito.append([c["ora_tra"][1], c["ora_tra"][0]] if nega else c["ora_tra"])
		for k in ["dopo", "prima"]:
			if c.has(k):
				esito.append([k, "giorno %d, ore %s" % [int(c[k][0]), c[k][1]]])
		for k in ["tutti", "uno"]:
			if c.has(k):
				esito.append_array(_ore(c[k], nega))
		if c.has("non"):
			esito.append_array(_ore(c["non"], not nega))
	return esito


## Chi arriva all'ora sbagliata deve poterlo sapere, e se l'ora torna ogni
## giorno deve poter aspettare.
func _attesa(l: String, testa: String, a: Dictionary, gruppo: String = "blocchi") -> Dictionary:
	if not av.get("luoghi", {}).has(l) or (not a.is_empty() and not a.get("una_volta", true) and not a.has("prova")):
		return {}
	var qui: String = _v.nome("luogo", l)
	var aspetta: Dictionary = {"m": "azione", "dati": {"id": "aspetta_" + l, "luogo": l, "etichetta": "Aspettate un paio d'ore", "minuti": 120, "una_volta": false, "esiti": {"sempre": [{"testo": "Vi mettete comodi e lasciate passare un paio d'ore."}]}}}
	var gia: bool = av.get("azioni", []).any(func(x): return str(x.get("id", "")) == "aspetta_" + l)
	if a.is_empty():
		if gia:
			return {}
		return _nuova(gruppo, "o:" + l, testa, "Devono aspettare che succeda qualcosa, ma non c'è un modo per farlo.", "In %s compare un'azione per aspettare due ore. Si può ripetere." % qui, [aspetta], "luoghi", l)
	var ore: Array = _ore(a.get("condizione", {}))
	if ore.is_empty() or av["azioni"].any(func(x): return str(x.get("id", "")) == "orari_" + str(a["id"])):
		return {}
	var parti: Array = []
	for o in ore:
		parti.append({"dopo": "da %s", "prima": "fino a %s"}[o[0]] % o[1] if o[0] in ["dopo", "prima"] else "dalle %s alle %s" % o)
	var quando: String = _elenca(parti)
	var nome: String = "«%s»" % str(a.get("etichetta", "")).get_slice(" (", 0)
	var mosse: Array = [{"m": "azione", "dati": {"id": "orari_" + str(a["id"]), "luogo": l, "etichetta": "Guardate se c'è un orario", "minuti": 1, "condizione": {"non": a["condizione"].duplicate(true)},
		"esiti": {"sempre": [{"testo": "Adesso no, ma scoprite quando tornare: %s." % quando}]}}}]
	var ogni_giorno: bool = ore.all(func(o): return not o[0] in ["dopo", "prima"])
	if ogni_giorno and not gia:
		mosse.append(aspetta)
	return _nuova(gruppo, "o:%s:%s" % [l, a["id"]], testa, "%s si può fare solo %s, e niente lo dice." % [nome, quando],
		"In %s compare un'azione per leggere l'orario%s." % [qui, " e una per aspettare due ore, che si può ripetere" if mosse.size() > 1 else ""], mosse, "luoghi", l)


static func _elenca(parti: Array) -> String:
	return parti[0] if parti.size() == 1 else ", ".join(parti.slice(0, -1)) + " e " + parti[-1]


## Se da qui non si torna piu' indietro, la strada per tornare.
func _ritorno(l: String, testa: String) -> Dictionary:
	var zona: Dictionary = {l: true}
	var coda: Array = [l]
	while not coda.is_empty():
		var x: String = coda.pop_front()
		var mete: Dictionary = _porta_a(x)
		for m in mete:
			if mete[m]["libera"] and not zona.has(m) and av["luoghi"].has(m):
				zona[m] = true
				coda.append(m)
	if zona.has(str(av.get("inizio", {}).get("luogo", ""))) or zona.size() * 2 > av["luoghi"].size():
		return {}
	# Da dove ci si entra: la strada di ritorno e' quella, al contrario.
	var meglio: Array = []
	var vicini: Dictionary = {str(av["inizio"].get("luogo", "")): 0}
	coda = vicini.keys()
	while not coda.is_empty():
		var x: String = coda.pop_front()
		for m in _porta_a(x):
			if not vicini.has(m) and not zona.has(m) and av["luoghi"].has(m):
				vicini[m] = vicini[x] + 1
				coda.append(m)
	for fuori in vicini:
		var mete: Dictionary = _porta_a(fuori)
		for m in mete:
			if zona.has(m):
				var voto: int = (10 if m == l else 0) + (5 if mete[m]["libera"] else 0) - vicini[fuori]
				if meglio.is_empty() or voto > meglio[0]:
					meglio = [voto, m, fuori, mete[m]["minuti"]]
	# Se l'uscita c'e' gia' ma e' chiusa, e' la storia che non vuole farli uscire.
	if meglio.is_empty() or _porta_a(meglio[1]).has(meglio[2]):
		return {}
	return _nuova("strade", "r:%s:%s" % [meglio[1], meglio[2]], testa, "Chi arriva in %s non può più tornare indietro finché la storia non va avanti." % _v.nome("luogo", meglio[1]),
		"Si apre un'uscita da %s verso %s (%d minuti)." % [_v.nome("luogo", meglio[1]), _v.nome("luogo", meglio[2]), meglio[3]],
		[{"m": "uscita", "da": meglio[1], "a": meglio[2], "minuti": meglio[3]}], "luoghi", meglio[1])


## Una strada o un'azione che si apre dopo: quando succede, qualcosa lo ricorda.
func _ricorda(id: String, condizione: Variant, luogo: String, testa: String, gruppo: String, nome: String) -> Dictionary:
	if luogo.is_empty() or not av.get("luoghi", {}).has(luogo):
		return {}
	var atomi: Array = []
	_v._cond_atomi(condizione, atomi)
	for x in atomi:
		if not str(x[0]) in ["fatto", "indizio", "oggetto", "documento"]:
			continue
		for k in _v._produttori.get("%s:%s" % [x[0], x[1]], []):
			var f: Dictionary = _v.fonti[k]
			if not f["tipo"] in ["azione", "evento", "scontro"] or f["luogo"] == luogo:
				continue
			var ramo: String = ""
			for d in f["da"]:
				if d["k"] == x[0] and d["v"] == str(x[1]):
					ramo = d["ramo"]
			var testo: String = "Vi torna in mente %s: adesso potrebbe valere la pena passarci." % _v.nome("luogo", luogo)
			if JSON.stringify(_v._azione(f["id"]) if f["tipo"] == "azione" else (av["scontri"][f["id"]] if f["tipo"] == "scontro" else av["eventi"].filter(func(e): return str(e.get("id", "")) == f["id"]))).contains(testo):
				return {}
			var chi: String = _v.nome(f["tipo"], f["id"])
			return _nuova(gruppo, "h:%s:%s" % [luogo, f["id"]], testa, "%s diventa possibile più tardi, e niente dice di tornare in %s." % [nome, _v.nome("luogo", luogo)],
				"Quando succede %s si legge anche: «%s»" % [chi, testo], [{"m": "effetto", "dove": [f["tipo"], f["id"], ramo], "effetti": [{"testo": testo}]}], {"azione": "azioni", "evento": "eventi", "scontro": "scontri"}[f["tipo"]], f["id"])
	return {}


func _verso_luogo(l: String, testa: String) -> Dictionary:
	for da in av.get("luoghi", {}):
		for u in av["luoghi"][da].get("uscite", []):
			if str(u.get("verso", "")) == l and not u.get("condizione", {}).is_empty():
				var x: Dictionary = _ricorda(l, u["condizione"], l, testa, "blocchi", "La strada")
				if not x.is_empty():
					return x
	return {}


## Gli scontri dove i gruppi restano quasi sempre a terra.
func _dagli_scontri(c: Collaudo) -> Array:
	var elenco: Array = []
	for id in c._letali:
		var volte: int = c._scontri[id]
		var quota: int = roundi(100.0 * c._letali[id] / maxi(volte, 1))
		if quota < 35 or c._percento(c._letali[id]) < 7 or not av.get("scontri", {}).has(id):
			continue
		var s: Dictionary = av["scontri"][id]
		var testa: String = "%s: ci resta %s dei gruppi che lo affrontano." % [Verificatore.maiuscola(_v.nome("scontro", id)), Collaudo._quota(quota)]
		var x: Dictionary = {}
		var bestie: Array = s.get("creature", [])
		for i in range(bestie.size()):
			var n: int = int(bestie[i].get("numero", 1)) if typeof(bestie[i]) == TYPE_DICTIONARY and str(bestie[i].get("numero", 1)).is_valid_int() else 1
			if n > 1:
				x = _nuova("scontri", "s:" + id, testa, "I nemici sono troppi per un gruppo normale.", "%s: da %d a %d." % [_v.nome("creatura", str(bestie[i].get("tipo", ""))).trim_prefix("la creatura "), n, n - 1], [{"m": "scontro", "id": id, "quale": i, "numero": n - 1}], "scontri", id)
				break
		if x.is_empty() and not s.has("ritirata"):
			var via: String = ""
			for a in av.get("azioni", []):
				if JSON.stringify(a.get("esiti", {})).contains("\"scontro\":\"%s\"" % id) and not str(a.get("luogo", "")).is_empty():
					for m in _porta_a(a["luogo"]):
						if av["luoghi"].has(m) and via.is_empty():
							via = m
			if not via.is_empty():
				x = _nuova("scontri", "s:" + id, testa, "Non c'è modo di scappare.", "Chi è messo male può ritirarsi verso %s." % _v.nome("luogo", via), [{"m": "scontro", "id": id, "ritirata": via}], "scontri", id)
		if x.is_empty():
			var tipo: String = str(bestie[0].get("tipo", "")) if not bestie.is_empty() and typeof(bestie[0]) == TYPE_DICTIONARY else str(s.get("creatura", ""))
			var b: Dictionary = av.get("creature", {}).get(tipo, {})
			var pf: int = int(b.get("pf_max", 0))
			if pf > 5:
				x = _nuova("scontri", "s:" + id, testa, "È troppo duro per un gruppo normale.", "%s: da %d a %d punti ferita." % [Verificatore.maiuscola(_v.nome("creatura", tipo)), pf, pf * 3 / 4], [{"m": "pf", "id": tipo, "valore": pf * 3 / 4}], "creature", tipo)
		x = _ancora(x, "scontro:" + str(id), quota >= 60)
		if not x.is_empty():
			elenco.append(x)
	return elenco


## Gli indizi che quasi nessuno trova, e il punto dove si perdono.
func _dagli_indizi(c: Collaudo) -> Array:
	var elenco: Array = []
	for i in av.get("indizi", {}):
		var quota: int = c._percento(c._indizi.get(i, 0))
		if quota >= 25:
			continue
		var testa: String = "%s: %s" % [Collaudo._tra_virgolette(str(av["indizi"][i].get("titolo", i))), "non lo trova nessuno." if quota == 0 else "lo trova %s dei gruppi." % Collaudo._quota(quota)]
		var fonte: Dictionary = {}
		var ramo: String = ""
		for k in _v._produttori.get("indizio:" + i, []):
			var f: Dictionary = _v.fonti[k]
			if f["tipo"] == "azione" and (fonte.is_empty() or c._provate.get(f["id"], 0) > c._provate.get(fonte["id"], 0)):
				fonte = f
				for d in f["da"]:
					if d["k"] == "indizio" and d["v"] == i:
						ramo = d["ramo"]
		if fonte.is_empty():
			continue
		var a: Dictionary = _v._azione(fonte["id"])
		var arriva: int = c._percento(c._luoghi.get(fonte["luogo"], 0)) if not fonte["luogo"].is_empty() else 100
		var prova: int = c._percento(c._provate.get(fonte["id"], 0))
		var riesce: int = c._percento(c._riuscite.get(fonte["id"], 0))
		var x: Dictionary = {}
		var nome: String = "«%s»" % str(a.get("etichetta", "")).left(70)
		if ramo in ["arduo", "estremo"] and riesce >= 25:
			x = _nuova("indizi", "g:%s:%s" % [fonte["id"], ramo], testa, "%s lo dà solo con un successo %s." % [nome, ramo], "Basta un successo normale.",
				[{"m": "effetto", "dove": ["azione", fonte["id"], "successo"], "effetti": Correttore._ramo(av.duplicate(true), ["azione", fonte["id"], ramo]).filter(func(e): return typeof(e) == TYPE_DICTIONARY and (e.has("indizio") or e.has("testo")))}], "azioni", fonte["id"])
		elif prova >= 25 and riesce * 2 < prova:
			x = _tiro(a, testa, "indizi")
		elif arriva >= 40 and a.get("nascosta", false) and not a.get("importante", false):
			x = _nuova("indizi", "n:" + fonte["id"], testa, "Ci arrivano, ma %s è nascosta." % nome, "Diventa importante: chi si ferma a riflettere la scopre al primo colpo.", [{"m": "campo", "azione": fonte["id"], "campi": {"importante": true}}], "azioni", fonte["id"])
		elif arriva >= 40:
			x = _attesa(fonte["luogo"], testa, a, "indizi") if not _ore(a.get("condizione", {})).is_empty() else _ricorda(fonte["id"], a.get("condizione", {}), fonte["luogo"], testa, "indizi", nome)
			if not x.is_empty():
				x["gruppo"] = "indizi"
		else:
			x = _verso_luogo(fonte["luogo"], testa)
			if not x.is_empty():
				x["gruppo"] = "indizi"
		x = _ancora(x, "indizio:" + str(i), quota < 8)
		if not x.is_empty():
			elenco.append(x)
	return elenco
