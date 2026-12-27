class_name RegoleCasa
extends RefCounted
## Le regole della casa: quello che un modulo deve avere perche' il gioco non
## aiuti troppo. Le mappe di interni sono coperte e le loro uscite non dicono
## dove portano, negozi e uffici hanno un orario, l'orologio parte dall'ora
## giusta, qualche azione resta nascosta, i morti che camminano non svengono.
## mancanze() dice che cosa manca e prepara le mosse per rimediare:
##   {"chiave", "testo", "perche", "proposta", "mosse": [...], "sezione", "id"}
## Una mossa: {"m": "casa", "cosa": "mappa"|"stanze"|"aperto"|"ora"|"azione"|"creatura", ...}

const DENTRO := "\\b(stanza|sala|camera|cucina|cantina|corridoio|atrio|salotto|salone|soffitta|bagn[oi]|toilette|ufficio|uffici|studio|tomba|cripta|laboratorio|scale|ripostiglio|deposito|guardaroba|cappella|dispensa|cabina|stiva|pianerottolo|latrina|garage|sotterraneo|cella|tempio|tana|labirinto|fucina|armeria|ballatoio|ingresso|biblioteca|dentro)\\b"
const FUORI := "\\b(strada|via|viale|vicol[io]|bosco|foresta|campi|campo|colline|collina|riva|costa|spiaggia|isola|molo|lago|fiume|palude|cimitero|villaggio|paese|citt[aà]|piazza|piazzale|cortile|sentiero|incrocio|territorio|pozzo|mercato|fattoria|casa|chiesa|motel|bar|tende|baratro)\\b"
## Dove si va negli orari di apertura: parole del nome, ["apre", "chiude"], che cosa si legge a porta chiusa.
const ORARI := [
	["\\b(banca)\\b", ["09:00", "16:00"], "La banca è chiusa."],
	["\\b(biblioteca|emeroteca)\\b", ["09:00", "19:00"], "La biblioteca è chiusa: dentro non c'è una luce."],
	["\\b(museo|archivio|catasto|anagrafe|municipio|tribunale)\\b", ["09:00", "18:00"], "A quest'ora non c'è più nessuno. Il portone è chiuso."],
	["\\b(liceo|scuola|universit[aà]|ateneo)\\b", ["08:00", "18:00"], "Le lezioni sono finite da un pezzo e i cancelli sono chiusi."],
	["\\b(negozio|bottega|emporio|libreria|antiquario|farmacia|drogheria|merceria|sartoria)\\b", ["09:00", "19:30"], "La serranda è abbassata."],
	["\\b(redazione|giornale)\\b", ["08:00", "22:00"], "In redazione le luci sono spente."],
	["\\b(pub|taverna|osteria|bar|saloon)\\b", ["11:00", "02:00"], "Le sedie sono già sui tavoli e la porta è sprangata."],
]
const CERCARE := ["osservazione", "individuare", "perquisire", "ascoltare", "seguire tracce", "cercare", "criminologia", "scienza (medicina legale)"]
const NON_VIVI := "\\b(scheletr[oi]|zomb[iy]e?|mummi[ae]|golem|spaventapasseri|non[ -]mort[oi]|annegat[oi])\\b"
const MINIMO_AZIONI := 12

static var _stanze_trovate: Dictionary = {}


static func _c_e(modello: String, testo: String) -> bool:
	return RegEx.create_from_string(modello).search(testo.to_lower()) != null


## Una mappa di interni: lo dice lei ("interni"), o si capisce dai luoghi che ci stanno sopra.
static func di_interni(av: Dictionary, id_mappa: String) -> bool:
	var mappa: Dictionary = av.get("mappe", {}).get(id_mappa, {})
	if mappa.has("interni"):
		return bool(mappa["interni"])
	var dentro: int = 0
	var fuori: int = 0
	for l in av.get("luoghi", {}):
		if not av["luoghi"][l].get("mappa", {}).has(id_mappa):
			continue
		var nome: String = str(av["luoghi"][l].get("nome", l))
		if _c_e(DENTRO, nome):
			dentro += 1
		elif _c_e(FUORI, nome):
			fuori += 1
	return dentro >= 2 and dentro > fuori and _passi(av, func(l): return av["luoghi"].get(l, {}).get("mappa", {}).has(id_mappa)) <= 8


## I minuti di strada fra certi luoghi (il valore di mezzo): fra due stanze
## sono pochi, fra due edifici di una citta' no.
static func _passi(av: Dictionary, quali: Callable) -> int:
	var minuti: Array = []
	for l in av.get("luoghi", {}):
		for u in av["luoghi"][l].get("uscite", []):
			if quali.call(l) and quali.call(str(u.get("verso", ""))):
				minuti.append(int(u.get("minuti", 0)))
	minuti.sort()
	return 0 if minuti.is_empty() else minuti[minuti.size() / 2]


static func _titolo(av: Dictionary, m: String) -> String:
	return "«%s»" % str(av["mappe"][m].get("titolo", m))


## Tutto quello che manca. v e' un Verificatore gia' passato sul modulo;
## con le immagini si propone anche di cercare i muri delle stanze.
static func mancanze(av: Dictionary, v: Verificatore, immagini: Dictionary = {}) -> Array:
	var esito: Array = _mappe(av, immagini)
	esito.append_array(_tempo(av))
	var nascoste: Dictionary = _nascoste(av, v)
	if not nascoste.is_empty():
		esito.append(nascoste)
	esito.append_array(_creature(av))
	return esito


static func _voce(chiave: String, testo: String, perche: String, proposta: String, mosse: Array, sezione: String, id: String) -> Dictionary:
	return {"chiave": "casa:" + chiave, "testo": testo, "perche": perche, "proposta": proposta, "mosse": mosse, "sezione": sezione, "id": id}


static func _mappe(av: Dictionary, immagini: Dictionary) -> Array:
	var esito: Array = []
	for m in av.get("mappe", {}):
		if not di_interni(av, m):
			continue
		var mappa: Dictionary = av["mappe"][m]
		var campi: Dictionary = {}
		if typeof(mappa.get("velo", true)) == TYPE_BOOL and mappa.get("velo", true) == false:
			campi["velo"] = true
		if not mappa.get("uscite_anonime", false):
			campi["uscite_anonime"] = true
		if not campi.is_empty():
			var testo: String = "La mappa %s si vede tutta, e le uscite dicono già dove portano." if campi.size() == 2 else ("La mappa %s si vede tutta dall'inizio." if campi.has("velo") else "Sulla mappa %s le uscite dicono già dove portano.")
			var come: Array = [["velo", "la mappa si scopre camminando"], ["uscite_anonime", "le uscite dicono solo la direzione, col nome dopo la visita"]].filter(func(x): return campi.has(x[0])).map(func(x): return x[1])
			esito.append(_voce("mappa:" + m, testo % _titolo(av, m), "È una mappa di interni: chi gioca deve scoprirla stanza per stanza.",
				_maiuscola(" e ".join(come)) + ".",
				[{"m": "casa", "cosa": "mappa", "id": m, "campi": campi}], "mappe", m))
		if not immagini.has(str(mappa.get("file", ""))) or not mappa.get("stanze", []).is_empty() or mappa.get("stanze_cercate", false):
			continue
		var posati: int = av["luoghi"].values().filter(func(l): return l.get("mappa", {}).has(m)).size()
		esito.append(_voce("stanze:" + m, "Sulla mappa %s la nebbia non segue i muri." % _titolo(av, m), "Senza stanze si scopre a macchie, e si intravede quello che c'è accanto.",
			"Cerco i muri attorno ai %d luoghi (ci vuole qualche secondo). Dove non li trovo resta a macchie." % posati, [{"m": "casa", "cosa": "stanze", "id": m}], "mappe", m))
	return esito


static func _maiuscola(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


## La bacchetta dell'editor su tutti i luoghi della mappa. Il risultato si ricorda.
static func trova_stanze(av: Dictionary, m: String, immagini: Dictionary) -> Array:
	var percorso: String = str(av["mappe"][m].get("file", ""))
	if not immagini.has(percorso) or typeof(immagini[percorso]) != TYPE_PACKED_BYTE_ARRAY:
		return []
	var posti: Dictionary = {}
	for l in av.get("luoghi", {}):
		var dove: Dictionary = av["luoghi"][l].get("mappa", {})
		if dove.has(m):
			posti[l] = Vector2(dove[m][0], dove[m][1])
	var firma: int = hash([percorso, immagini[percorso].size(), posti])
	if _stanze_trovate.has(firma):
		return _stanze_trovate[firma].duplicate(true)
	var im := Image.new()
	var esito: int = im.load_png_from_buffer(immagini[percorso]) if percorso.to_lower().ends_with(".png") else (im.load_webp_from_buffer(immagini[percorso]) if percorso.to_lower().ends_with(".webp") else im.load_jpg_from_buffer(immagini[percorso]))
	var stanze: Array = []
	if esito == OK:
		for l in posti:
			if stanze.any(func(st): return st["luoghi"].has(l)):
				continue
			var punti: Array = EditorMappa.stanza_da_sola(im, posti[l], stanze)
			if punti.is_empty():
				continue
			var giro := PackedVector2Array(punti.map(func(p): return Vector2(p[0], p[1])))
			var dentro: Array = posti.keys().filter(func(x): return x == l or (Geometry2D.is_point_in_polygon(posti[x], giro) and not stanze.any(func(st): return st["luoghi"].has(x))))
			stanze.append({"id": "stanza_" + str(l), "punti": punti, "luoghi": dentro})
	_stanze_trovate[firma] = stanze
	return stanze.duplicate(true)


static func _tempo(av: Dictionary) -> Array:
	var esito: Array = []
	var inizio: Dictionary = av.get("inizio", {})
	if not inizio.has("ora"):
		esito.append(_voce("ora", "Non è scritto a che ora comincia la storia.", "Senza un'ora si parte a mezzanotte, e tutto quello che ha un orario è chiuso.", "Si comincia alle nove del mattino.", [{"m": "casa", "cosa": "ora", "ora": "09:00"}], "inizio", ""))
	# Dove le azioni hanno gia' le loro ore, il modulo ci ha pensato.
	var con_ore: Dictionary = {}
	for a in av.get("azioni", []):
		var c: String = JSON.stringify(a.get("condizione", {}))
		if c.contains("\"ora_tra\"") or c.contains("\"prima\"") or c.contains("\"dopo\""):
			con_ore[str(a.get("luogo", ""))] = true
	for l in av.get("luoghi", {}):
		var luogo: Dictionary = av["luoghi"][l]
		# Una biblioteca dentro una villa non ha orari; il luogo di partenza deve essere aperto.
		if luogo.has("aperto") or con_ore.has(l) or str(inizio.get("luogo", "")) == l or luogo.get("mappa", {}).keys().any(func(m): return di_interni(av, m)):
			continue
		# Ci si arriva in un attimo: e' una stanza, non un posto dove si va apposta.
		if not luogo.get("uscite", []).is_empty() and luogo["uscite"].all(func(u): return int(u.get("minuti", 10)) <= 3):
			continue
		var nome: String = str(luogo.get("nome", l))
		for o in ORARI:
			if _c_e(o[0], nome):
				esito.append(_voce("orario:" + l, "«%s» è aperto a tutte le ore." % nome, "Un posto così la notte è chiuso. Chi arriva tardi può aspettare che apra.", "Aperto dalle %s alle %s." % o[1],
					[{"m": "casa", "cosa": "aperto", "id": l, "regola": {"condizione": {"ora_tra": o[1].duplicate()}, "chiuso": o[2]}}], "luoghi", l))
				break
	return esito


## Se il modulo non nasconde niente: le ricerche che danno qualcosa, una per
## luogo e non piu' di un quarto delle azioni. Quelle senza cui non si finisce
## diventano importanti: chi si ferma a riflettere le scopre subito.
static func _nascoste(av: Dictionary, v: Verificatore) -> Dictionary:
	var azioni: Array = av.get("azioni", []) if typeof(av.get("azioni", [])) == TYPE_ARRAY else []
	if azioni.size() < MINIMO_AZIONI or azioni.any(func(a): return a.get("nascosta", false)):
		return {}
	var per_luogo: Dictionary = {}
	for a in azioni:
		per_luogo[a.get("luogo", "")] = int(per_luogo.get(a.get("luogo", ""), 0)) + 1
	var presi: Dictionary = {}
	var mosse: Array = []
	var nomi: Array = []
	for a in azioni:
		var luogo: String = str(a.get("luogo", ""))
		if luogo.is_empty() or presi.has(luogo) or per_luogo[luogo] < 2 or mosse.size() >= azioni.size() / 4:
			continue
		if not a.get("prova", {}).get("abilita", []).any(func(x): return CERCARE.any(func(c): return str(x).to_lower().begins_with(c))):
			continue
		var da: bool = false
		for ramo in a.get("esiti", {}).values():
			if typeof(ramo) == TYPE_ARRAY and ramo.any(func(e): return typeof(e) == TYPE_DICTIONARY and (e.has("indizio") or e.has("documento") or e.has("oggetto"))):
				da = true
		if not da:
			continue
		presi[luogo] = true
		var campi: Dictionary = {"nascosta": true}
		if not a.has("suggerimento"):
			campi["suggerimento"] = "%s: qui c'è qualcosa che a prima vista sfugge." % str(av.get("luoghi", {}).get(luogo, {}).get("nome", luogo))
		if serve_per_finire(v, str(a.get("id", ""))):
			campi["importante"] = true
		mosse.append({"m": "casa", "cosa": "azione", "id": str(a["id"]), "campi": campi})
		nomi.append("«%s»" % str(a.get("etichetta", a["id"])))
	if mosse.is_empty():
		return {}
	return _voce("nascoste", "Tutte le azioni sono già in vista: non c'è niente da scoprire da soli.", "Nell'indagine libera qualche ricerca non ha il pulsante: bisogna pensarci, o fermarsi a riflettere.",
		"%d ricerche diventano nascoste: %s." % [mosse.size(), ", ".join(nomi)] if mosse.size() > 1 else "Diventa nascosta %s." % nomi[0], mosse, "azioni", mosse[0]["id"])


## Senza questa azione l'avventura non si puo' piu' chiudere?
static func serve_per_finire(v: Verificatore, id: String) -> bool:
	for cosa in v._senza_ciascuna():
		if not v._finali_di(v._cache_senza[cosa]).is_empty():
			continue
		var chi: Array = v._produttori.get(cosa, []).filter(func(i): return v.stato["fonti"].has(i))
		if chi.size() == 1 and v.fonti[chi[0]]["tipo"] == "azione" and str(v.fonti[chi[0]]["id"]) == id:
			return true
	return false


## In GURPS chi non e' vivo cade a zero Punti Ferita come gli altri: solo il
## sonno non lo tocca. Nel Richiamo di Cthulhu non sviene e basta.
static func _creature(av: Dictionary) -> Array:
	var esito: Array = []
	var gurps: bool = str(av.get("ambientazione", "")) == "gurps_4e"
	for c in av.get("creature", {}):
		var x: Dictionary = av["creature"][c]
		if not Difese.solo_difese(x.get("speciali", {})) or x.has("non_vivente") or not _c_e(NON_VIVI, str(x.get("nome", ""))):
			continue
		var campi: Dictionary = {"non_vivente": true}
		if not gurps:
			campi["speciali"] = x.get("speciali", {}).merged({"non_sviene": true})
		esito.append(_voce("creatura:" + c, "«%s» %s come una persona." % [x.get("nome", c), "si addormenta" if gurps else "può svenire"], "Non è vivo.", "La magia del sonno non lo tocca." if gurps else "Non sviene: a zero Punti Ferita è distrutto.",
			[{"m": "casa", "cosa": "creatura", "id": c, "campi": campi}], "creature", c))
	return esito


static func applica(av: Dictionary, mossa: Dictionary, immagini: Dictionary = {}) -> void:
	match mossa["cosa"]:
		"mappa":
			av["mappe"][mossa["id"]].merge(mossa["campi"], true)
		"stanze":
			var stanze: Array = trova_stanze(av, mossa["id"], immagini)
			av["mappe"][mossa["id"]]["stanze_cercate"] = true
			if not stanze.is_empty():
				av["mappe"][mossa["id"]]["stanze"] = stanze
		"aperto":
			av["luoghi"][mossa["id"]]["aperto"] = mossa["regola"].duplicate(true)
		"ora":
			var inizio: Dictionary = av.get("inizio", {})
			inizio["ora"] = mossa["ora"]
			av["inizio"] = inizio
		"azione":
			for a in av.get("azioni", []):
				if str(a.get("id", "")) == mossa["id"]:
					a.merge(mossa["campi"], true)
		"creatura":
			av["creature"][mossa["id"]].merge(mossa["campi"].duplicate(true), true)
