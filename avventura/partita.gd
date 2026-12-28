class_name Partita
extends RefCounted
## Stato di una partita e motore dell'avventura: luoghi, azioni, indizi,
## orologi degli antagonisti, eventi e finali. Non contiene interfaccia.
##
## L'avventura e' un dizionario letto da un file JSON. Il suo testo non sta
## in questo repository: lo fornisce il Custode.

var avventura: Dictionary = {}
var ambientazione: Ambientazione
var dadi: Dadi
var gruppo: Array = []
var minuti: int = 0
var fatti: Dictionary = {}
var indizi: Dictionary = {}
## Documenti per i giocatori trovati: id -> {"chi", "minuti"}.
var documenti: Dictionary = {}
var posizioni: Dictionary = {}
var _ultimo_attore: String = ""
## Mentre si conclude un tiro nascosto, i testi vanno solo a chi ha tirato
## ("__scarta__": non vanno a nessuno, li sostituisce un'impressione falsa).
var _privato_per: String = ""
## Chi e' coinvolto in quello che si sta applicando (i combattenti di uno
## scontro): "tutti" e "presenti" vogliono dire loro.
var _coinvolti: Array = []
## Le abilita' riuscite di nascosto: la spunta arriva alla fine, per non
## rivelare il risultato sulla scheda. {nome: [abilita]}
var spunte_nascoste: Dictionary = {}
## Gli investigatori che hanno un telefono: le cose private vanno solo li'.
var in_mano: Dictionary = {}
## Da quando ognuno e' sveglio (minuti di gioco): dopo 18 ore si e' stanchi,
## dopo 24 sfiniti. Si dorme solo dove si puo'.
var sveglia: Dictionary = {}
## La scena di dialogo in corso: {"png": id, "luogo": dove}. Finisce quando ci
## si congeda o non c'e' piu' nessuno in quel luogo.
var dialogo: Dictionary = {}
## L'illustrazione della scena: {"titolo", "file", "luogo"}. Resta finche'
## qualcuno e' in quel luogo.
var scena: Dictionary = {}
## Abituarsi all'orrore: Sanita' gia' persa oggi per ogni fonte, {nome: {fonte: punti}}.
var abituati: Dictionary = {}
var orologi: Dictionary = {}
var azioni_fatte: Dictionary = {}
var eventi_scattati: Dictionary = {}
var visitati: Dictionary = {}
var diario: Array = []
var finale: String = ""
var scontro_richiesto: String = ""
var inseguimento_richiesto: String = ""
var in_sospeso: Dictionary = {}
## GURPS: tiri di Autocontrollo gia' fatti oggi: nome -> {"tratto|dove": riuscito}.
var autocontrollo: Dictionary = {}
var munizioni: Dictionary = {}
## Creature gia' incontrate, per tipo: chi e' ferito resta ferito.
var branco: Dictionary = {}
var _resto_orologi: Dictionary = {}
## Il tempo di ognuno: quando un investigatore torna libero (minuti dall'inizio).
## Chi agisce da solo consuma il suo tempo; l'orologio del mondo avanza solo
## quando qualcuno va oltre. Cosi' due investigatori che lavorano in parallelo
## non sommano le loro ore.
var tempo_personale: Dictionary = {}
## Fase di sviluppo dopo il finale: chi ha gia' cercato conforto nei trascorsi.
var sviluppo: Dictionary = {}
## I personaggi non giocanti incontrati: id -> minuto dell'incontro.
var incontrati: Dictionary = {}
## Indagine libera: le azioni "nascoste" si scoprono scrivendo o riflettendo.
var indagine_libera: bool = false
## Tiri a voce: le azioni con un tiro non hanno pulsante finche' il giocatore
## non le scrive; il Custode IA riconosce il gesto, dice che tiro serve e
## l'azione compare. Restano i pulsanti senza tiro e quelli delle regole.
var tiri_a_voce: bool = false
var scoperte: Dictionary = {}
var suggerite: Dictionary = {}


## "gia" fa cominciare una prova a meta' storia: {giorno, ora, indizi, fatti,
## oggetti}, cose che il gruppo ha gia'.
static func nuova(dati_avventura: Dictionary, amb: Ambientazione, investigatori: Array, dadi_partita: Dadi = null, gia: Dictionary = {}) -> Partita:
	var p := Partita.new()
	p.avventura = dati_avventura
	p.ambientazione = amb
	p.dadi = dadi_partita if dadi_partita != null else Dadi.new()
	p.gruppo = investigatori
	var inizio: Dictionary = dati_avventura.get("inizio", {})
	if gia.has("giorno"):
		p.minuti = maxi(0, _momento([gia["giorno"], gia["ora"]]) - p._assoluti())
	for id in gia.get("indizi", []):
		p.indizi[id] = {"chi": investigatori[0].nome if not investigatori.is_empty() else "", "minuti": p.minuti}
	for id in gia.get("fatti", []):
		p.fatti[id] = true
	for o in gia.get("oggetti", []):
		if not investigatori.is_empty() and not investigatori[0].oggetti.has(o):
			investigatori[0].oggetti.append(o)
	for inv in investigatori:
		p.posizioni[inv.nome] = inizio.get("luogo", "")
		p.tempo_personale[inv.nome] = p.minuti
		# Svegli dalle 7 del mattino (o da quando comincia, se prima).
		p.sveglia[inv.nome] = -maxi(p._assoluti() % 1440 - 7 * 60, 0)
	p.visitati[inizio.get("luogo", "")] = true
	for id in dati_avventura.get("orologi", {}):
		p.orologi[id] = int(dati_avventura["orologi"][id].get("valore", 0))
		p._resto_orologi[id] = 0
	# Sorteggi a inizio partita, per esempio il colpevole di un giallo:
	# [{"id": "colpevole", "tra": ["a", "b"]}] accende il fatto "colpevole_b".
	for sorteggio in dati_avventura.get("sorteggi", []):
		var tra: Array = sorteggio.get("tra", [])
		if not tra.is_empty():
			p.fatti["%s_%s" % [sorteggio.get("id", "sorteggio"), tra[p.dadi.d(tra.size()) - 1]]] = true
	if inizio.has("testo"):
		p._scrivi("narrazione", inizio["testo"])
	var partenza: String = str(inizio.get("luogo", ""))
	if p.luogo(partenza).has("scena"):
		p.mostra_scena(str(p.luogo(partenza)["scena"]), partenza)
	p._ricorda_campagna()
	p._controlla_eventi(null)
	return p


# --- Lettura dello stato -------------------------------------------------

## Minuti dalla mezzanotte del primo giorno.
func _assoluti() -> int:
	var parti: PackedStringArray = str(avventura.get("inizio", {}).get("ora", "00:00")).split(":")
	return int(parti[0]) * 60 + (int(parti[1]) if parti.size() > 1 else 0) + minuti


## Un momento [giorno, "hh:mm"] in minuti dalla mezzanotte del primo giorno.
static func _momento(m: Array) -> int:
	var parti: PackedStringArray = str(m[1] if m.size() > 1 else "00:00").split(":")
	return (int(m[0]) - 1) * 1440 + int(parti[0]) * 60 + (int(parti[1]) if parti.size() > 1 else 0)


## Il giorno dell'avventura, contando da 1.
func giorno() -> int:
	return 1 + _assoluti() / 1440


## 0 = lunedi'. Senza una data d'inizio l'avventura comincia di lunedi'.
func giorno_settimana() -> int:
	var data: String = str(avventura.get("inizio", {}).get("data", ""))
	return (Calendario.giorno_settimana(data) + giorno() - 1) % 7 if not data.is_empty() else (giorno() - 1) % 7


## "lunedì 1 gennaio 1923", o "" se l'avventura non ha una data.
func data_testo() -> String:
	var data: String = str(avventura.get("inizio", {}).get("data", ""))
	return Calendario.testo(data, giorno() - 1) if not data.is_empty() else ""


func ora() -> String:
	var parti: PackedStringArray = str(avventura.get("inizio", {}).get("ora", "00:00")).split(":")
	var totale: int = int(parti[0]) * 60 + int(parti[1]) + minuti
	return "%02d:%02d" % [(totale / 60) % 24, totale % 60]


func luogo_di(inv: Investigatore) -> String:
	return posizioni.get(inv.nome, "")


func presenti(luogo: String) -> Array:
	var elenco: Array = []
	for inv in gruppo:
		if posizioni.get(inv.nome, "") == luogo and not inv.morto:
			elenco.append(inv)
	return elenco


func luogo(id: String) -> Dictionary:
	return avventura.get("luoghi", {}).get(id, {})


## Uscite percorribili dal luogo dell'investigatore.
func uscite(inv: Investigatore) -> Array:
	var elenco: Array = []
	for u in luogo(luogo_di(inv)).get("uscite", []):
		if valuta(u.get("condizione", {}), inv) and appare(str(u.get("verso", ""))):
			elenco.append(u)
	return elenco


## Un luogo con "appare_se" resta fuori dalla mappa e dalle uscite finche'
## la condizione non diventa vera (o finche' qualcuno non ci e' gia' stato).
func appare(id: String) -> bool:
	var c: Variant = luogo(id).get("appare_se", null)
	if typeof(c) != TYPE_DICTIONARY:
		return true
	return visitati.has(id) or not presenti(id).is_empty() or valuta(c)


# --- Nebbia sulle mappe ---------------------------------------------------------

## Le zone di una mappa ancora nascoste. Ogni zona della "nebbia" della mappa
## ha un'area (rettangolo [x0, y0, x1, y1] o poligono "punti", in frazioni
## dell'immagine), un modo ("buio" o "ritaglio") e si scopre quando qualcuno
## entra in uno dei suoi "luoghi", quando vale la condizione "rivela" o con
## l'effetto {"svela": id}. L'effetto {"copri": id} la nasconde di nuovo.
func nebbie(id_mappa: String) -> Array:
	var elenco: Array = []
	for n in avventura.get("mappe", {}).get(id_mappa, {}).get("nebbia", []):
		if not svelata(n):
			elenco.append(n)
	return elenco


## Le stanze di una mappa (muri ricavati dall'immagine o disegnati
## nell'editor): una stanza si scopre come una zona di nebbia, quando
## qualcuno entra in uno dei suoi luoghi, con "rivela" o con {"svela": id}.
func stanze_svelate(id_mappa: String) -> Array:
	return avventura.get("mappe", {}).get(id_mappa, {}).get("stanze", []).filter(func(n): return svelata(n))


## GURPS: il Tiro di Paura al posto della Sanita'. Chi ha gia' visto
## la stessa cosa oggi non tira di nuovo.
func _paura_gurps(bersaglio: Investigatore, formula: String, fonte: String) -> void:
	if not fonte.is_empty():
		var visti: Dictionary = abituati.get(bersaglio.nome, {})
		if visti.has(fonte):
			_scrivi("narrazione", "%s l'ha già visto: non lo scuote più come la prima volta." % bersaglio.nome, {"chi": bersaglio.nome})
			return
		visti[fonte] = 1
		abituati[bersaglio.nome] = visti
	var p: Dictionary = GurpsPaura.tiro(dadi, bersaglio, formula)
	_scrivi("sanita", "Tiro di Paura di %s: %d su %d%s, %s" % [bersaglio.nome, p["tiro"], p["volonta"] + p["modificatore"],
		"" if p["modificatore"] == 0 else " (Volontà %d, %d)" % [p["volonta"], p["modificatore"]], p["esito"]], {"chi": bersaglio.nome, "esito": p})
	if int(p["pa"]) > 0:
		bersaglio.pm = maxi(bersaglio.pm - int(p["pa"]), 0)
	if p["svenuto"]:
		# Svenuto di paura: perde i minuti, poi rinviene da solo.
		impegna([bersaglio], int(p["minuti"]))
	if p["tic"]:
		bersaglio.manie.append("Tic nervoso dopo un grande spavento")


## Gli effetti di una ferita GURPS, in parole.
func _eventi_ferita(eventi: Array) -> String:
	var parole: Array = []
	for e in eventi:
		match e:
			"fortuna": parole.append("la Fortuna interviene")
			"ferita_grave": parole.append("ferita grave")
			"stordito": parole.append("stordito")
			"a_terra": parole.append("a terra")
			"svenuto": parole.append("sviene")
			"tiro_morte_superato": parole.append("sopravvive per un soffio")
			"morto": parole.append("muore")
	return "" if parole.is_empty() else ": " + ", ".join(parole)


## Un luogo mai visitato che sta su una mappa di interni con le uscite
## anonime: chi gioca non deve sapere che cosa c'e', solo dove porta.
func anonimo(id_luogo: String) -> bool:
	if visitati.has(id_luogo):
		return false
	for m in luogo(id_luogo).get("mappa", {}):
		if avventura.get("mappe", {}).get(m, {}).get("uscite_anonime", false):
			return true
	return false


func svelata(n: Dictionary) -> bool:
	var id: String = str(n.get("id", ""))
	if fatti.has("nebbia_coperta:" + id):
		return false
	if fatti.has("nebbia_svelata:" + id):
		return true
	if typeof(n.get("rivela")) == TYPE_DICTIONARY and valuta(n["rivela"]):
		return true
	for l in n.get("luoghi", []):
		if visitati.has(l) or not presenti(l).is_empty():
			return true
	return false


# --- Indagine libera: azioni nascoste ---------------------------------------
#
# Con "indagine_libera" le azioni segnate "nascosta" non compaiono tra i
# pulsanti: si fanno scrivendole (il Custode IA le riconosce) oppure si
# scoprono riflettendo (tiro Idea). Il primo tiro riuscito da' il
# "suggerimento" dell'azione; il secondo la mostra. Le azioni "importante"
# si mostrano gia' al primo, perche' l'avventura non si blocchi.

func nascosta(a: Dictionary) -> bool:
	if scoperte.has(a["id"]):
		return false
	return (indagine_libera and a.get("nascosta", false)) or a_voce(a)


## Un'azione col tiro che, con i tiri a voce, va scritta per comparire.
func a_voce(a: Dictionary) -> bool:
	return tiri_a_voce and a.has("prova") and not a.get("regola", false) and not scoperte.has(a["id"])


## Le azioni da mostrare come pulsanti: le disponibili meno quelle nascoste.
func azioni_visibili(inv: Investigatore) -> Array:
	return azioni_disponibili(inv).filter(func(a): return not nascosta(a))


## Quante azioni nascoste restano da scoprire dove si trova l'investigatore.
func da_scoprire(inv: Investigatore) -> int:
	return azioni_disponibili(inv).filter(func(a): return nascosta(a)).size()


func _rifletti(inv: Investigatore) -> void:
	var candidate: Array = azioni_disponibili(inv).filter(func(a): return nascosta(a) and a.get("nascosta", false))
	if candidate.is_empty():
		_scrivi("narrazione", "Avete guardato bene: qui non c'è altro.")
		return
	# Prima le importanti, poi quelle gia' suggerite, poi le altre.
	candidate.sort_custom(func(x, y): return int(x.get("importante", false)) * 2 + int(suggerite.has(x["id"])) > int(y.get("importante", false)) * 2 + int(suggerite.has(y["id"])))
	var a: Dictionary = candidate[0]
	if suggerite.has(a["id"]) or a.get("importante", false):
		if not suggerite.has(a["id"]):
			_scrivi("narrazione", str(a.get("suggerimento", "C'è ancora qualcosa da fare qui.")), {"chi": inv.nome})
		scoperte[a["id"]] = true
		_scrivi("narrazione", "%s ha un'idea: %s." % [inv.nome, str(a.get("etichetta", "")).to_lower()], {"chi": inv.nome})
	else:
		suggerite[a["id"]] = true
		_scrivi("narrazione", str(a.get("suggerimento", "Qualcosa, qui, merita più attenzione. Ma che cosa?")), {"chi": inv.nome})


## L'oggetto dell'investigatore che aiuta in questa abilita', o "".
## L'ambientazione elenca le parole chiave ("torcia", "corda"...), il modulo
## puo' aggiungerne di sue in "equipaggiamento".
func oggetto_utile(inv: Investigatore, abilita: String) -> String:
	var tabella: Dictionary = ambientazione.dati.get("equipaggiamento", {}).duplicate()
	tabella.merge(avventura.get("equipaggiamento", {}), true)
	for oggetto in inv.oggetti:
		var nome: String = str(oggetto).to_lower()
		for chiave in tabella:
			if nome.contains(str(chiave)) and abilita in tabella[chiave].get("abilita", []):
				return str(oggetto)
	return ""


## Azioni che il gioco puo' proporre come pulsanti in questo momento.
func azioni_disponibili(inv: Investigatore) -> Array:
	# Le condizioni si leggono all'ora di chi agisce: chi era libero mentre
	# gli altri lavoravano agisce in quel momento.
	var adesso: int = minuti
	minuti = tempo_di(inv)
	var elenco: Array = _azioni_disponibili(inv)
	minuti = adesso
	return elenco


func _azioni_disponibili(inv: Investigatore) -> Array:
	var elenco: Array = []
	if not finale.is_empty() or not in_sospeso.is_empty() or not scontro_richiesto.is_empty() or not inseguimento_richiesto.is_empty():
		return elenco
	var qui_chiuso: bool = chiuso(luogo_di(inv))
	for a in avventura.get("azioni", []):
		if a.get("luogo", "") != "" and a["luogo"] != luogo_di(inv):
			continue
		if qui_chiuso and a.get("luogo", "") != "":
			continue
		if a.get("una_al_giorno", false):
			if int(azioni_fatte.get(a["id"], 0)) == giorno():
				continue
		elif a.get("una_volta", true) and azioni_fatte.has(a["id"]):
			continue
		if not valuta(a.get("condizione", {}), inv):
			continue
		elenco.append(a)
	if qui_chiuso:
		var riapre: int = prossima_apertura(luogo_di(inv))
		if riapre >= 0 and _prima_della_sveglia(minuti, riapre) == riapre:
			var assoluto: int = _assoluti() - minuti + riapre
			elenco.append({"id": "_aspetta_apertura", "luogo": luogo_di(inv), "regola": true, "minuti": 0, "una_volta": false,
				"etichetta": "Aspettate che apra (%s)" % _quando_testo(riapre),
				"esiti": {"sempre": [{"aspetta_fino": [assoluto / 1440 + 1, "%02d:%02d" % [(assoluto % 1440) / 60, assoluto % 60]]}]}})
	# Cure, riposo e prova di realta' vengono dopo le azioni dell'avventura.
	elenco.append_array(azioni_di_regola(inv))
	return elenco


# --- Condizioni ----------------------------------------------------------

## Condizioni: {"fatto": id}, {"indizio": id}, {"luogo": id}, {"visitato": id},
## {"minuti_almeno": n}, {"orologio": [id, n]}, {"oggetto": nome},
## {"indizi_almeno": {"quanti": n, "fra": [id...]}},
## {"professione": nome}, {"abilita_almeno": [abilita, valore]},
## {"qualcuno_in": [luoghi]}, {"tutti_in": [luoghi]}, {"qualcuno_attivo": [luoghi]},
## {"giorno": n}, {"giorno_almeno": n} (il primo giorno e' 1), {"dopo": [giorno, "hh:mm"]},
## {"prima": [giorno, "hh:mm"]}, {"giorno_settimana": ["domenica", ...]},
## {"ora_tra": ["hh:mm", "hh:mm"]} (ogni giorno),
## {"non": c}, {"tutti": [c...]}, {"uno": [c...]}. Vuota = sempre vera.
func valuta(c: Dictionary, inv: Investigatore = null) -> bool:
	if c.is_empty():
		return true
	if c.has("tutti"):
		for sotto in c["tutti"]:
			if not valuta(sotto, inv):
				return false
		return true
	if c.has("uno"):
		for sotto in c["uno"]:
			if valuta(sotto, inv):
				return true
		return false
	if c.has("non"):
		return not valuta(c["non"], inv)
	if c.has("fatto"):
		return fatti.has(c["fatto"])
	if c.has("indizio"):
		return indizi.has(c["indizio"])
	if c.has("indizi_almeno"):
		# {"quanti": 3, "fra": [indizi]}: tre qualsiasi di quelli.
		return c["indizi_almeno"].get("fra", []).filter(func(i): return indizi.has(i)).size() >= int(c["indizi_almeno"].get("quanti", 1))
	if c.has("visitato"):
		return visitati.has(c["visitato"])
	if c.has("minuti_almeno"):
		return minuti >= int(c["minuti_almeno"])
	if c.has("giorno"):
		return giorno() == int(c["giorno"])
	if c.has("giorno_almeno"):
		return giorno() >= int(c["giorno_almeno"])
	if c.has("dopo"):
		return _assoluti() >= _momento(c["dopo"])
	if c.has("prima"):
		return _assoluti() < _momento(c["prima"])
	if c.has("giorno_settimana"):
		return Calendario.GIORNI[giorno_settimana()] in c["giorno_settimana"]
	if c.has("ora_tra"):
		# Un'ora del giorno, qualunque giorno: ["19:00", "23:59"]; se la
		# prima e' dopo la seconda l'intervallo scavalca la mezzanotte.
		var adesso: int = _assoluti() % 1440
		var da: int = _momento([1, c["ora_tra"][0]])
		var a: int = _momento([1, c["ora_tra"][1]])
		return (adesso >= da and adesso <= a) if da <= a else (adesso >= da or adesso <= a)
	if c.has("orologio"):
		return orologi.get(c["orologio"][0], 0) >= int(c["orologio"][1])
	if c.has("luogo"):
		if inv != null:
			return luogo_di(inv) == c["luogo"]
		return not presenti(c["luogo"]).is_empty()
	if c.has("qualcuno_in"):
		for membro in gruppo:
			if not membro.morto and c["qualcuno_in"].has(posizioni.get(membro.nome, "")):
				return true
		return false
	if c.has("qualcuno_attivo"):
		for membro in gruppo:
			if membro.puo_agire() and c["qualcuno_attivo"].has(posizioni.get(membro.nome, "")):
				return true
		return false
	if c.has("tutti_in"):
		for membro in gruppo:
			if not membro.morto and not c["tutti_in"].has(posizioni.get(membro.nome, "")):
				return false
		return true
	if c.has("professione"):
		for membro in (presenti(luogo_di(inv)) if inv != null else gruppo):
			if membro.professione == c["professione"]:
				return true
		return false
	if c.has("abilita_almeno"):
		for membro in (presenti(luogo_di(inv)) if inv != null else gruppo):
			if membro.valore(c["abilita_almeno"][0]) >= int(c["abilita_almeno"][1]):
				return true
		return false
	if c.has("oggetto"):
		for membro in gruppo:
			if membro.oggetti.has(c["oggetto"]) and (inv == null or luogo_di(membro) == luogo_di(inv)):
				return true
		return false
	return false


# --- Movimento e tempo ---------------------------------------------------

## Sposta l'investigatore; chi e' nello stesso luogo lo segue, se richiesto.
func muovi(inv: Investigatore, verso: String, con_il_gruppo: bool = true) -> bool:
	if not finale.is_empty() or not in_sospeso.is_empty() or not scontro_richiesto.is_empty():
		return false
	var scelta: Dictionary = {}
	for u in uscite(inv):
		if u.get("verso", "") == verso:
			scelta = u
	if scelta.is_empty():
		return false
	scorri_episodi()
	annuncia_turno(inv)
	var partenza: String = luogo_di(inv)
	var chi: Array = presenti(partenza) if con_il_gruppo else [inv]
	var in_viaggio: Array = []
	for membro in chi:
		if membro.puo_agire() or membro == inv:
			posizioni[membro.nome] = verso
			in_viaggio.append(membro)
	# Chiuso o aperto lo si vede all'arrivo, non alla partenza.
	var arrivo: int = _libero_da(in_viaggio) + int(scelta.get("minuti", 1))
	var chiuso_ora: bool = chiuso(verso, arrivo)
	var primo_arrivo: bool = not visitati.has(verso)
	_scrivi("spostamento", luogo(verso).get("nome", verso), {"luogo": verso})
	if chiuso_ora:
		_scrivi("narrazione", testo_chiuso(verso), {"luogo": verso})
	else:
		visitati[verso] = true
		if primo_arrivo and luogo(verso).has("descrizione"):
			_scrivi("narrazione", luogo(verso)["descrizione"], {"luogo": verso})
		if primo_arrivo and luogo(verso).has("scena"):
			mostra_scena(str(luogo(verso)["scena"]), verso)
		elif not primo_arrivo and luogo(verso).has("breve"):
			_scrivi("narrazione", luogo(verso)["breve"], {"luogo": verso})
		for arrivato in in_viaggio:
			_mente_all_arrivo(arrivato, verso)
	impegna(in_viaggio, int(scelta.get("minuti", 1)), inv)
	if not dialogo.is_empty() and presenti(str(dialogo.get("luogo", ""))).is_empty():
		dialogo = {}
	if not scena.is_empty() and not str(scena.get("luogo", "")).is_empty() and presenti(str(scena["luogo"])).is_empty():
		scena = {}
	# Chi trova i compagni li aspetta (o si fa aspettare): da qui in poi tutti
	# hanno l'orario del piu' avanti e tornano a un turno unico.
	var qui: Array = presenti(verso)
	if qui.size() > in_viaggio.size():
		var t: int = 0
		for m in qui:
			t = maxi(t, tempo_di(m))
		for m in qui:
			tempo_personale[m.nome] = t
		_avanza_mondo(inv)
		if not separati():
			_ultimo_attore = ""
	return true


# --- Orari -----------------------------------------------------------------

## Un luogo con orari: {"aperto": {"condizione": c, "chiuso": "testo"}}. Fuori
## orario ci si arriva ma si trova chiuso: niente azioni del luogo.
func chiuso(id: String, quando: int = -1) -> bool:
	var regola: Dictionary = luogo(id).get("aperto", {})
	if regola.is_empty():
		return false
	if quando < 0:
		return not valuta(regola.get("condizione", {}))
	var adesso: int = minuti
	minuti = quando
	var aperto: bool = valuta(regola.get("condizione", {}))
	minuti = adesso
	return not aperto


func testo_chiuso(id: String) -> String:
	var regola: Dictionary = luogo(id).get("aperto", {})
	var t: String = str(regola.get("chiuso", "")).strip_edges()
	if t.is_empty():
		t = "%s a quest'ora è chiuso." % luogo(id).get("nome", id)
	var riapre: int = prossima_apertura(id)
	if riapre >= 0:
		t += " Riapre %s." % _quando_testo(riapre)
	return t


## Il primo momento (a passi di un quarto d'ora, entro tre giorni) in cui il luogo e' aperto.
func prossima_apertura(id: String) -> int:
	for i in range(1, 3 * 96 + 1):
		var prova: int = (int(minuti / 15) + i) * 15
		if not chiuso(id, prova):
			return prova
	return -1


## "alle 9:00" oggi, "domani alle 9:00", "lunedì alle 9:00".
func _quando_testo(m: int) -> String:
	var inizio_m: int = _assoluti() - minuti
	var assoluto: int = inizio_m + m
	var g: int = assoluto / 1440 + 1
	var hhmm: String = "%d:%02d" % [(assoluto % 1440) / 60, assoluto % 60]
	if g == giorno():
		return "alle " + hhmm
	if g == giorno() + 1:
		return "domani alle " + hhmm
	var data: Dictionary = avventura.get("inizio", {})
	var settimana: int = ((Calendario.giorno_settimana(str(data.get("data", ""))) if not str(data.get("data", "")).is_empty() else 0) + g - 1) % 7
	return "%s alle %s" % [Calendario.GIORNI[settimana], hhmm]


# --- Il tempo di ognuno -----------------------------------------------------

## Il momento in cui un investigatore e' libero (mai dopo l'ora del mondo).
## L'orologio del mondo (minuti) e' quello del piu' indietro: il mondo
## avanza solo quando tutti ci sono arrivati. Chi e' avanti ha il suo orario.
func tempo_di(inv: Investigatore) -> int:
	if inv == null:
		return minuti
	return maxi(int(tempo_personale.get(inv.nome, minuti)), minuti)


## L'ora per quell'investigatore, "hh:mm".
func ora_di(inv: Investigatore) -> String:
	var adesso: int = minuti
	minuti = tempo_di(inv)
	var t: String = ora()
	minuti = adesso
	return t


## Il momento in cui tutti quelli indicati sono liberi.
func _libero_da(chi: Array) -> int:
	if chi.is_empty():
		return minuti
	var t: int = 0
	for membro in chi:
		t = maxi(t, tempo_di(membro))
	return t


## Chi agisce (o viaggia) consuma il proprio tempo; il mondo avanza solo se
## qualcuno supera l'ora attuale.
func impegna(chi: Array, quanti: int, inv: Investigatore = null) -> void:
	var fine: int = _libero_da(chi) + maxi(quanti, 0)
	for membro in chi:
		var ore_prima: int = ore_sveglio(membro)
		tempo_personale[membro.nome] = fine
		_avvisa_stanchezza(membro, ore_prima)
	_avanza_mondo(inv)
	_rispetta_appuntamenti()


## Una durata leggibile: "10 min", "1 ora", "2 ore e 30".
static func durata(m: int) -> String:
	if m < 60:
		return "%d min" % maxi(m, 1)
	var ore: int = m / 60
	var resto: int = m % 60
	var testo: String = "1 ora" if ore == 1 else "%d ore" % ore
	return testo if resto == 0 else "%s e %d" % [testo, resto]


# --- Scene -----------------------------------------------------------------------------

func mostra_scena(id: String, dove: String) -> void:
	var d: Dictionary = avventura.get("scene", {}).get(id, {})
	if d.is_empty():
		return
	scena = {"titolo": str(d.get("titolo", "")), "file": str(d.get("file", "")), "luogo": dove}


## L'illustrazione da mostrare a chi e' qui, {} se nessuna.
func scena_per(inv: Investigatore) -> Dictionary:
	if scena.is_empty() or inv == null:
		return {}
	if not str(scena.get("luogo", "")).is_empty() and luogo_di(inv) != str(scena["luogo"]):
		return {}
	return scena


# --- Dialoghi ------------------------------------------------------------------------

## Il personaggio con cui sta parlando chi e' qui, o "".
func dialogo_con(inv: Investigatore) -> String:
	if dialogo.is_empty() or inv == null or luogo_di(inv) != str(dialogo.get("luogo", "")):
		return ""
	return str(dialogo.get("png", ""))


func congeda() -> void:
	dialogo = {}


# --- Sonno e stanchezza ------------------------------------------------------------

const STANCO := 18
const SFINITO := 24


func ore_sveglio(inv: Investigatore) -> int:
	return (tempo_di(inv) - int(sveglia.get(inv.nome, 0))) / 60


## 0 riposato, 1 stanco (un dado penalita'), 2 sfinito (due).
func stanchezza(inv: Investigatore) -> int:
	if not avventura.get("riposo", true):
		return 0
	var ore: int = ore_sveglio(inv)
	return 2 if ore >= SFINITO else (1 if ore >= STANCO else 0)


func _avvisa_stanchezza(inv: Investigatore, ore_prima: int) -> void:
	if not avventura.get("riposo", true) or inv.morto:
		return
	var ore: int = ore_sveglio(inv)
	if ore_prima < STANCO and ore >= STANCO and ore < SFINITO:
		_scrivi("narrazione", "%s è sveglio da diciotto ore: la stanchezza si fa sentire. Finché non dorme, %s ai tiri di abilità." % [inv.nome, "-2" if inv.gurps else "un dado penalità"], {"chi": inv.nome})
	elif ore_prima < SFINITO and ore >= SFINITO:
		_scrivi("narrazione", "%s non dorme da un giorno intero: gli occhi bruciano, le mani tremano. Finché non dorme, %s ai tiri di abilità." % [inv.nome, "-4" if inv.gurps else "due dadi penalità"], {"chi": inv.nome})


## Dove si puo' dormire qui: "letto" (albergo, casa), "casa" (si torna a
## casa per la notte), "fortuna" (all'addiaccio, su una poltrona) o "".
## Il modulo lo dice con "dormire": {"luoghi": {id: tipo}, "casa_in": [zone],
## "zone_fortuna": [zone], "sveglia": [giorno, "hh:mm"]}; senza, si puo' dormire ovunque.
func dove_dormire(inv: Investigatore) -> String:
	var regole: Dictionary = avventura.get("dormire", {})
	if regole.is_empty():
		return "letto"
	var qui: String = luogo_di(inv)
	var zona: String = str(luogo(qui).get("zona", ""))
	if regole.get("luoghi", {}).has(qui):
		return str(regole["luoghi"][qui])
	if regole.get("casa_in", []).has(zona):
		return "casa"
	if regole.get("zone_fortuna", []).has(zona):
		return "fortuna"
	return ""


## Fino a quando si dorme: la mattina dopo alle 7, o otto ore se e' giorno.
func _fine_sonno(inv: Investigatore) -> int:
	var t: int = tempo_di(inv)
	var assoluto: int = (_assoluti() - minuti) + t
	var ora_del_giorno: int = assoluto % 1440
	if ora_del_giorno >= 19 * 60 or ora_del_giorno < 5 * 60:
		var mattina: int = assoluto - ora_del_giorno + 7 * 60 + (1440 if ora_del_giorno >= 19 * 60 else 0)
		return _prima_della_sveglia(t, t + (mattina - assoluto))
	return _prima_della_sveglia(t, t + 8 * 60)


## "dormire": {"sveglia": [giorno, "hh:mm"]}: c'e' un treno da prendere, e chi
## dorme non lo perde.
func _prima_della_sveglia(da: int, fino: int) -> int:
	var quando: Array = avventura.get("dormire", {}).get("sveglia", [])
	if quando.size() < 2:
		return fino
	var suona: int = _momento(quando) - (_assoluti() - minuti)
	return suona if da < suona and suona < fino else fino


## {"dormi": tipo}: chi e' qui dorme. Nel letto (o a casa) si recupera 1 PF
## (non con una ferita grave) e passa la follia temporanea; all'addiaccio solo
## la stanchezza. Gli eventi della notte possono svegliarvi.
func _dormi(tipo: String, inv: Investigatore) -> void:
	var chi: Array = insieme_a(inv)
	var fine: int = _fine_sonno(inv)
	var testo: String = {"casa": "Tornate a casa per la notte.", "fortuna": "Vi sistemate alla meglio e provate a dormire, a turno."}.get(tipo, "Andate a dormire.")
	_scrivi("narrazione", "%s Fino a %s." % [testo, _quando_testo(fine)])
	impegna(chi, fine - _libero_da(chi), inv)
	for membro in chi:
		if membro.morto:
			continue
		sveglia[membro.nome] = tempo_di(membro)
		if tipo == "fortuna":
			continue
		if not membro.ferita_grave and membro.pf < membro.pf_max and not membro.morente:
			membro.pf += 1
			_scrivi("cura", "%s recupera 1 Punto Ferita dormendo" % membro.nome, {"chi": membro.nome})
		if membro.follia_temporanea:
			Sanita.rinsavisci(membro)
			membro.follia_fino = -1
			_scrivi("narrazione", "Una notte di sonno restituisce %s a sé stesso." % membro.nome)
	if chi.any(func(m): return m.ferita_grave and not m.morto):
		_scrivi("narrazione", "Le ferite gravi non guariscono in una notte: servono settimane di riposo e cure.")


# --- Appuntamenti -------------------------------------------------------------

## Gli appuntamenti della storia che non si possono perdere:
## {"id", "nome", "quando": condizione per saperlo, "giorno", "ora", "luogo",
##  "arrivo": testo}. Arrivata l'ora, il gruppo ci va comunque.
func appuntamenti_noti() -> Array:
	return avventura.get("appuntamenti", []).filter(func(a): return not fatti.has("appuntamento_" + str(a.get("id", ""))) and valuta(a.get("quando", {})))


## In minuti di gioco (come minuti e tempo_personale).
func minuti_appuntamento(a: Dictionary) -> int:
	return _momento([int(a.get("giorno", 1)), str(a.get("ora", "00:00"))]) - (_assoluti() - minuti)


## Il prossimo appuntamento noto, {} se non ce ne sono.
func prossimo_appuntamento() -> Dictionary:
	var primo: Dictionary = {}
	for a in appuntamenti_noti():
		if primo.is_empty() or minuti_appuntamento(a) < minuti_appuntamento(primo):
			primo = a
	return primo


## "mercoledi' alle 18:30, Imperial Institute"
func testo_appuntamento(a: Dictionary) -> String:
	return "%s, %s %s" % [a.get("nome", ""), _quando_testo(minuti_appuntamento(a)), "(" + luogo(str(a.get("luogo", ""))).get("nome", "") + ")"]


## Appena qualcuno arriva all'ora dell'appuntamento, ci va tutto il gruppo:
## la storia non si perde per un'azione di troppo.
func _rispetta_appuntamenti() -> void:
	for a in appuntamenti_noti():
		var t: int = minuti_appuntamento(a)
		var arrivati: bool = false
		for m in _attivi():
			if tempo_di(m) >= t:
				arrivati = true
		if not arrivati:
			continue
		fatti["appuntamento_" + str(a.get("id", ""))] = true
		var dove: String = str(a.get("luogo", ""))
		var gia_li: bool = true
		for m in gruppo:
			if not m.morto and posizioni.get(m.nome, "") != dove:
				gia_li = false
				posizioni[m.nome] = dove
		visitati[dove] = true
		if not gia_li:
			_scrivi("spostamento", luogo(dove).get("nome", dove), {"luogo": dove})
			_scrivi("narrazione", str(a.get("arrivo", "È l'ora: %s." % a.get("nome", ""))), {"luogo": dove})
		_ultimo_attore = ""
		sincronizza()


## Chi puo' ancora agire: sono loro a tenere il tempo (chi e' svenuto o
## impazzito non trattiene il mondo).
func _attivi() -> Array:
	var attivi: Array = gruppo.filter(func(m): return m.puo_agire())
	return attivi if not attivi.is_empty() else gruppo.filter(func(m): return not m.morto)


## L'orario del piu' indietro fra chi puo' agire.
func tempo_minimo() -> int:
	var attivi: Array = _attivi()
	if attivi.is_empty():
		return minuti
	var t: int = tempo_di(attivi[0])
	for m in attivi:
		t = mini(t, tempo_di(m))
	return t


func _avanza_mondo(inv: Investigatore = null) -> void:
	var t: int = tempo_minimo()
	if t > minuti:
		avanza_tempo(t - minuti, inv)


## Tocca a chi e' piu' indietro nell'orario: chi e' gia' avanti aspetta.
## Insieme nello stesso luogo si ha lo stesso orario, e tocca a tutti.
func di_turno(inv: Investigatore) -> bool:
	return inv != null and inv.puo_agire() and tempo_di(inv) <= tempo_minimo()


## Il primo, nell'ordine del gruppo, a cui tocca.
func prossimo_di_turno() -> Investigatore:
	for m in gruppo:
		if di_turno(m):
			return m
	return null


## Il gruppo e' diviso in piu' luoghi?
func separati() -> bool:
	var luoghi: Dictionary = {}
	for m in _attivi():
		luoghi[luogo_di(m)] = true
	return luoghi.size() > 1


## Chi e' nello stesso luogo agisce insieme: un'azione costa il tempo di tutti.
func insieme_a(inv: Investigatore) -> Array:
	if inv == null:
		return []
	var chi: Array = presenti(luogo_di(inv)).filter(func(m): return m.puo_agire() or m == inv)
	if not chi.has(inv):
		chi.append(inv)
	return chi


## Quando il gruppo e' diviso e cambia chi agisce, il racconto cambia scena.
func annuncia_turno(inv: Investigatore) -> void:
	if inv == null:
		return
	if separati() and _ultimo_attore != inv.nome:
		var nomi: Array = insieme_a(inv).map(func(m): return m.nome)
		_scrivi("scena", "Intanto, %s: %s, ore %s" % [" e ".join(nomi), luogo(luogo_di(inv)).get("nome", ""), ora_di(inv)], {"chi": inv.nome})
	_ultimo_attore = inv.nome


## Tutti al presente: dopo un'attesa, un riposo, uno scontro. Il presente e'
## l'orario di chi e' piu' avanti.
func sincronizza() -> void:
	var t: int = minuti
	for membro in gruppo:
		t = maxi(t, int(tempo_personale.get(membro.nome, minuti)))
	if t > minuti:
		avanza_tempo(t - minuti)
	for membro in gruppo:
		tempo_personale[membro.nome] = minuti


## Fa passare il tempo: avanzano gli orologi a cadenza e scattano gli eventi.
func avanza_tempo(quanti: int, inv: Investigatore = null) -> void:
	if quanti > 0:
		var giorno_prima: int = minuti / 1440
		var ora_prima: int = minuti / 60
		minuti += quanti
		# Un Punto Magia all'ora; in GURPS un Punto Affaticamento ogni 10 minuti (B427).
		for membro in gruppo:
			var ripresi: int = (minuti / 10 - (minuti - quanti) / 10) if membro.gurps else (minuti / 60 - ora_prima)
			membro.pm = mini(membro.pm + ripresi, membro.pm_max)
			membro.fortuna_attesa = maxi(membro.fortuna_attesa - quanti, 0)
		if minuti / 1440 > giorno_prima:
			for membro in gruppo:
				membro.nuovo_giorno()
				abituati.erase(membro.nome)
				autocontrollo.erase(membro.nome)
				# GURPS: un giorno nuovo, tasche di nuovo piene di munizioni.
				for chiave in munizioni.keys():
					if membro.gurps and str(chiave).begins_with(membro.nome + "|"):
						munizioni.erase(chiave)
		for membro in gruppo:
			if membro.follia_temporanea and membro.follia_fino >= 0 and minuti >= membro.follia_fino:
				Sanita.rinsavisci(membro)
				membro.follia_fino = -1
				_scrivi("narrazione", "%s torna in sé. Le fobie e le manie restano." % membro.nome if not (membro.fobie.is_empty() and membro.manie.is_empty()) else "%s torna in sé." % membro.nome)
		for id in orologi:
			var ogni: int = int(avventura["orologi"][id].get("ogni_minuti", 0))
			if ogni <= 0 or not valuta(avventura["orologi"][id].get("attivo_se", {}), inv):
				continue
			_resto_orologi[id] += quanti
			while _resto_orologi[id] >= ogni:
				_resto_orologi[id] -= ogni
				_avanza_orologio(id, 1, inv)
	_controlla_eventi(inv)


func _avanza_orologio(id: String, passi: int, inv: Investigatore) -> void:
	var definizione: Dictionary = avventura["orologi"][id]
	var massimo: int = int(definizione.get("massimo", 6))
	for i in range(passi):
		if orologi[id] >= massimo:
			return
		orologi[id] += 1
		var effetti: Array = definizione.get("passi", {}).get(str(orologi[id]), [])
		applica(effetti, inv)


func _controlla_eventi(inv: Investigatore) -> void:
	var scattato: bool = true
	while scattato and finale.is_empty():
		scattato = false
		for e in avventura.get("eventi", []):
			if eventi_scattati.has(e["id"]) and e.get("una_volta", true):
				continue
			if valuta(e.get("quando", {}), inv):
				eventi_scattati[e["id"]] = true
				var effetti_evento: Array = e.get("effetti", [])
				if e.has("privato"):
					effetti_evento = [{"scena_privata": e["privato"]}] + effetti_evento
				applica(effetti_evento, inv)
				scattato = e.get("una_volta", true)
	if finale.is_empty():
		for f in avventura.get("finali", []):
			if f.has("condizione") and valuta(f["condizione"], inv):
				_chiudi(f["id"])
				return
	_se_nessuno_agisce()


var _sbloccando: bool = false

## Se nessuno del gruppo puo' piu' agire (e nessuno scontro o tiro e' in
## corso) la partita non resta ferma: un episodio di follia si placa dopo
## qualche minuto, chi e' svenuto rinviene dopo qualche ora; se restano solo
## moribondi senza nessuno che li soccorra, l'avventura finisce.
func _se_nessuno_agisce() -> void:
	if _sbloccando or not finale.is_empty() or not scontro_richiesto.is_empty() or not inseguimento_richiesto.is_empty() or not in_sospeso.is_empty():
		return
	var vivi: Array = gruppo.filter(func(m): return not m.morto)
	if vivi.is_empty() or vivi.any(func(m): return m.puo_agire()):
		if vivi.is_empty() and not gruppo.is_empty():
			_perduti("Non è rimasto nessuno a raccontare che cosa è successo.")
		return
	_sbloccando = true
	var in_episodio: Array = vivi.filter(func(m): return m.bloccato_da_episodio() and not m.svenuto and not m.morente)
	var svenuti: Array = vivi.filter(func(m): return m.svenuto and not m.morente)
	if not in_episodio.is_empty():
		for m in in_episodio:
			m.episodio["turni"] = 0
		var nomi: String = ", ".join(in_episodio.map(func(m): return m.nome))
		_scrivi("narrazione", "Non c'è nessuno a scuotere %s. Passano lunghi minuti, poi l'episodio si placa da solo." % nomi)
		impegna(in_episodio, dadi.d(10) * 5)
		sincronizza()
	elif not svenuti.is_empty():
		var ore: int = dadi.d(3)
		for m in svenuti:
			m.svenuto = false
			m.pf = maxi(m.pf, 1)
		_scrivi("narrazione", "Nessuno viene a cercarvi. Dopo %d ore %s riapre gli occhi, dolorante, dove è caduto." % [ore, ", ".join(svenuti.map(func(m): return m.nome))])
		impegna(svenuti, ore * 60)
		sincronizza()
	else:
		for m in vivi:
			m.morente = false
			m.morto = true
		_perduti("Nessuno è rimasto in piedi per soccorrere i feriti, e nessuno arriva in tempo.")
	_sbloccando = false
	if finale.is_empty():
		_controlla_eventi(null)


## Nessuno del gruppo puo' agire, e nulla e' in corso: la partita e' ferma.
func ferma() -> bool:
	return finale.is_empty() and scontro_richiesto.is_empty() and inseguimento_richiesto.is_empty() and in_sospeso.is_empty() and not gruppo.any(func(m): return m.puo_agire())


func sblocca() -> void:
	_se_nessuno_agisce()


func _perduti(testo: String) -> void:
	# Il finale "sconfitta" del modulo, se c'e', racconta come va a finire.
	if avventura.get("finali", []).any(func(f): return str(f.get("id", "")) == "sconfitta"):
		_scrivi("narrazione", testo)
		_chiudi("sconfitta")
		return
	finale = "_perduti"
	_scrivi("finale", testo + " L'avventura finisce qui.", {"finale": "_perduti"})
	_fase_di_sviluppo()


# --- Azioni --------------------------------------------------------------

## Esegue un'azione. Se prevede una prova fallita che si puo' forzare o
## pagare con la Fortuna, la partita resta "in sospeso": l'interfaccia chiama
## poi forza_sospeso(), fortuna_sospeso() oppure accetta_sospeso().
func esegui(id_azione: String, inv: Investigatore, abilita_scelta: String = "") -> Dictionary:
	scorri_episodi()
	annuncia_turno(inv)
	var azione: Dictionary = {}
	for a in azioni_disponibili(inv):
		if a["id"] == id_azione:
			azione = a
	if azione.is_empty():
		return {"valida": false}
	scoperte[id_azione] = true
	_scrivi("azione", azione.get("etichetta", id_azione), {"chi": inv.nome})
	if not str(azione.get("con", "")).is_empty() and avventura.get("png", {}).has(str(azione["con"])):
		dialogo = {"png": str(azione["con"]), "luogo": luogo_di(inv)}
	if not azione.has("prova"):
		_concludi(azione, inv, {}, Prove.NORMALE)
		return {"valida": true, "prova": {}, "in_sospeso": false}
	var prova: Dictionary = azione["prova"]
	var nome_abilita: String = abilita_scelta
	if nome_abilita.is_empty() or not prova.get("abilita", []).has(nome_abilita):
		nome_abilita = migliore_abilita(inv, prova.get("abilita", []))
	var difficolta: int = _difficolta(prova.get("difficolta", "normale"))
	var bonus: int = int(prova.get("bonus", 0)) + int(prova.get("bonus_per", {}).get(inv.professione, 0))
	# L'attrezzatura giusta da' un dado bonus (uno solo, anche con piu' oggetti).
	var aiuto: String = oggetto_utile(inv, nome_abilita)
	if not aiuto.is_empty():
		bonus += 1
	elif inv.has_meta("dado_bonus_magia"):
		aiuto = str(inv.get_meta("dado_bonus_magia"))
		inv.remove_meta("dado_bonus_magia")
		bonus += 1
	elif inv.has_meta("magia_utile") and inv.get_meta("magia_utile")["abilita"].has(nome_abilita):
		# GURPS: un incantesimo lanciato apposta aiuta il tiro giusto, una volta.
		aiuto = str(inv.get_meta("magia_utile")["nome"])
		inv.remove_meta("magia_utile")
		bonus += 1
	var penalita: int = int(prova.get("penalita", 0)) + penalita_mente(inv, azione) + stanchezza(inv)
	var r: Dictionary = Prove.tiro_abilita(dadi, inv.valore(nome_abilita), difficolta, bonus, penalita)
	r["abilita"] = nome_abilita
	r["chi"] = inv.nome
	if tiro_nascosto(azione, nome_abilita):
		_concludi_nascosto(azione, inv, r)
		return {"valida": true, "prova": r, "in_sospeso": false, "nascosto": true}
	_scrivi("tiro", "%s: %d su %d, %s%s" % [nome_abilita, r["tiro"], r["soglia"], Prove.nome_livello(r["livello"]), "" if aiuto.is_empty() else " (%s: %s)" % ["+2" if Prove.gurps() else "dado bonus", aiuto.to_lower()]], {"chi": inv.nome, "prova": r})
	var forzabile: bool = prova.get("forzabile", true) and ambientazione.regola("tiro_forzato", true) and Prove.forzabile(r)
	var fortuna: bool = inv.fortuna_pronta() if inv.gurps else ambientazione.regola("spesa_fortuna", true) and r["fortuna_necessaria"] > 0 and inv.fortuna >= r["fortuna_necessaria"]
	if not r["riuscito"] and (forzabile or fortuna):
		in_sospeso = {"azione": azione, "chi": inv.nome, "prova": r, "forzabile": forzabile, "fortuna": fortuna}
		return {"valida": true, "prova": r, "in_sospeso": true, "forzabile": forzabile, "fortuna": fortuna}
	_concludi(azione, inv, r, r["livello"])
	return {"valida": true, "prova": r, "in_sospeso": false}


func _privata_se_serve(azione: Dictionary, inv: Investigatore) -> void:
	if azione.get("privata", false):
		_apri_scena_privata(true, inv)


func forza_sospeso() -> Dictionary:
	if in_sospeso.is_empty() or not in_sospeso["forzabile"]:
		return {}
	var inv: Investigatore = _trova(in_sospeso["chi"])
	var azione: Dictionary = in_sospeso["azione"]
	var r: Dictionary = Prove.forza(dadi, in_sospeso["prova"])
	r["abilita"] = in_sospeso["prova"]["abilita"]
	in_sospeso = {}
	_scrivi("tiro", "Tiro forzato, %s: %d su %d, %s" % [r["abilita"], r["tiro"], r["soglia"], Prove.nome_livello(r["livello"])], {"chi": inv.nome, "prova": r})
	_concludi(azione, inv, r, r["livello"])
	return r


func fortuna_sospeso() -> Dictionary:
	if in_sospeso.is_empty() or not in_sospeso["fortuna"]:
		return {}
	var inv: Investigatore = _trova(in_sospeso["chi"])
	var azione: Dictionary = in_sospeso["azione"]
	var r: Dictionary = in_sospeso["prova"]
	if inv.gurps:
		return _fortuna_gurps(azione, inv, r)
	if not Prove.spendi_fortuna(r, inv):
		return {}
	in_sospeso = {}
	_scrivi("tiro", "%s spende %d punti Fortuna" % [inv.nome, r["fortuna_spesa"]], {"chi": inv.nome, "prova": r})
	_concludi(azione, inv, r, r["livello"])
	return r


## GURPS (B66): si ritira due volte e si tiene il risultato migliore.
func _fortuna_gurps(azione: Dictionary, inv: Investigatore, r: Dictionary) -> Dictionary:
	if not inv.fortuna_pronta():
		return {}
	inv.fortuna_attesa = inv.fortuna_ogni()
	in_sospeso = {}
	var tiri: Array = []
	var meglio: Dictionary = r
	for i in range(2):
		var n: Dictionary = Prove.tiro_abilita(dadi, r["valore"], r["difficolta"], r["bonus"], r["penalita"])
		tiri.append(str(n["tiro"]))
		if int(n["tiro"]) < int(meglio["tiro"]):
			meglio = n
	meglio["abilita"] = r["abilita"]
	meglio["chi"] = inv.nome
	_scrivi("tiro", "Fortuna di %s, ritira %s: %s su %d, %s" % [inv.nome, meglio["abilita"], " e ".join(tiri), meglio["soglia"], Prove.nome_livello(meglio["livello"])], {"chi": inv.nome, "prova": meglio})
	_concludi(azione, inv, meglio, meglio["livello"])
	return meglio


func accetta_sospeso() -> void:
	if in_sospeso.is_empty():
		return
	var inv: Investigatore = _trova(in_sospeso["chi"])
	var azione: Dictionary = in_sospeso["azione"]
	var r: Dictionary = in_sospeso["prova"]
	in_sospeso = {}
	_concludi(azione, inv, r, r["livello"])


## Tra piu' abilita' ammesse sceglie quella in cui l'investigatore e' migliore.
func migliore_abilita(inv: Investigatore, ammesse: Array) -> String:
	var scelta: String = ""
	for nome_abilita in ammesse:
		if scelta.is_empty() or inv.valore(nome_abilita) > inv.valore(scelta):
			scelta = nome_abilita
	return scelta


## Applica gli esiti dell'azione. I gradi sono cumulativi: un successo Estremo
## rivela anche cio' che rivelano il Normale e l'Arduo.
func _concludi(azione: Dictionary, inv: Investigatore, prova: Dictionary, grado: int) -> void:
	var privato_prima: String = _privato_per
	_privata_se_serve(azione, inv)
	_concludi_esiti(azione, inv, prova, grado)
	_privato_per = privato_prima


func _concludi_esiti(azione: Dictionary, inv: Investigatore, prova: Dictionary, grado: int) -> void:
	azioni_fatte[azione["id"]] = giorno() if azione.get("una_al_giorno", false) else true
	var esiti: Dictionary = azione.get("esiti", {})
	var riuscito: bool = prova.is_empty() or prova["riuscito"]
	applica(esiti.get("sempre", []), inv)
	if riuscito:
		if not prova.is_empty():
			inv.spunta(prova["abilita"])
		applica(esiti.get("successo", []), inv)
		if grado >= Prove.ARDUO:
			applica(esiti.get("arduo", []), inv)
		if grado >= Prove.ESTREMO:
			applica(esiti.get("estremo", []), inv)
	else:
		applica(esiti.get("fallimento", []), inv)
		if grado == Prove.DISASTRO or prova.get("conseguenze", false):
			applica(esiti.get("disastro", []), inv)
		# Un'azione fallita si puo' ritentare solo se l'avventura lo dice, o se
		# il successo porta un indizio o un documento: quelli non si perdono,
		# costano solo altro tempo.
		if azione.get("ritentabile", false) or _porta_scoperte(azione):
			azioni_fatte.erase(azione["id"])
	impegna(insieme_a(inv), int(azione.get("minuti", 5)), inv)


## Il successo porta (anche per strada) a un indizio o a un documento? Vale
## anche il fatto che apre l'azione che li da' (il cassetto forzato che
## contiene il diario).
func _porta_scoperte(azione: Dictionary) -> bool:
	var chiave_fatti: Dictionary = _fatti_chiave()
	for chiave in ["successo", "arduo", "estremo"]:
		for e in azione.get("esiti", {}).get(chiave, []):
			if typeof(e) == TYPE_DICTIONARY and (e.has("indizio") or e.has("documento") or chiave_fatti.has(str(e.get("fatto", "")))):
				return true
	return false


var _cache_fatti_chiave: Variant = null


## I fatti che aprono la strada a indizi e documenti (fino in fondo alla catena).
func _fatti_chiave() -> Dictionary:
	if _cache_fatti_chiave != null:
		return _cache_fatti_chiave
	var chiave: Dictionary = {}
	var cambiato: bool = true
	while cambiato:
		cambiato = false
		for az in avventura.get("azioni", []):
			var porta: bool = false
			for lista in az.get("esiti", {}).values():
				for e in lista:
					if typeof(e) == TYPE_DICTIONARY and (e.has("indizio") or e.has("documento") or chiave.has(str(e.get("fatto", "")))):
						porta = true
			if not porta:
				continue
			for f in _fatti_in(az.get("condizione", {})):
				if not chiave.has(f):
					chiave[f] = true
					cambiato = true
	_cache_fatti_chiave = chiave
	return chiave


static func _fatti_in(c: Variant) -> Array:
	var trovati: Array = []
	if typeof(c) == TYPE_DICTIONARY:
		if c.has("fatto"):
			trovati.append(str(c["fatto"]))
		for k in ["tutti", "uno"]:
			for sotto in c.get(k, []):
				trovati.append_array(_fatti_in(sotto))
	return trovati


# --- Scene private ---------------------------------------------------------------

## {"scena_privata": true} (chi e' coinvolto, o chi e' con chi agisce) oppure
## {"scena_privata": "luogo"} (chi e' in quel luogo): se il gruppo e' diviso,
## da qui in poi quello che succede lo sanno solo loro. Gli altri vedono solo
## che di loro non si sa niente.
func _apri_scena_privata(valore: Variant, inv: Investigatore) -> void:
	var chi: Array = []
	if typeof(valore) == TYPE_STRING:
		chi = presenti(str(valore))
		# Quello che succede li' riguarda chi c'e' ("tutti" sono loro).
		_coinvolti = chi.map(func(m): return m.nome)
	elif not _coinvolti.is_empty():
		chi = gruppo.filter(func(m): return _coinvolti.has(m.nome))
	elif inv != null:
		chi = insieme_a(inv)
	chi = chi.filter(func(m): return not m.morto)
	if chi.is_empty():
		return
	# Se ci sono tutti, non c'e' niente da nascondere.
	var fuori: Array = gruppo.filter(func(m): return not m.morto and not chi.has(m))
	if fuori.is_empty():
		return
	_privato_per = "S:" + "|".join(chi.map(func(m): return m.nome))


## Chi puo' leggere una voce privata ("Ada", oppure "S:Ada|Bruno" per una scena).
static func destinatari(privato: String) -> Array:
	return Array(privato.trim_prefix("S:").split("|", false))


# --- Tiri nascosti -------------------------------------------------------------

## Le regole di un'abilita' tirata di nascosto (gesto, neutro, inganno), {}
## se l'abilita' si tira apertamente.
func regole_nascosto(abilita: String) -> Dictionary:
	var tabella: Dictionary = ambientazione.dati.get("tiri_nascosti", {})
	if tabella.has(abilita):
		return tabella[abilita]
	var radice: String = abilita.get_slice(" (", 0)
	if abilita.begins_with("Lingua (") and abilita != "Lingua Madre":
		radice = "Lingua"
	return tabella.get(radice, {}) if radice != "Lingua Madre" else {}


## Un tiro e' nascosto se l'abilita' e' di quelle che il Custode tira dietro
## lo schermo e il successo non porta un indizio chiave, un documento, un
## oggetto o un cambio di scena: la storia resta aperta, vera e per tutti. L'avventura puo'
## deciderlo da se' con "nascosto": true o false nella prova.
func tiro_nascosto(azione: Dictionary, abilita: String) -> bool:
	var prova: Dictionary = azione.get("prova", {})
	if prova.has("nascosto"):
		return bool(prova["nascosto"])
	if regole_nascosto(abilita).is_empty() or _porta_scoperte(azione):
		return false
	for chiave in ["successo", "arduo", "estremo"]:
		for e in azione.get("esiti", {}).get(chiave, []):
			if typeof(e) == TYPE_DICTIONARY and ["indizio", "documento", "sposta", "scontro", "inseguimento", "oggetto", "finale"].any(func(k): return e.has(k)):
				return false
	return true


## Il tiro nascosto: sul racconto di tutti solo il gesto; chi ha tirato riceve
## un'impressione, vera se riesce, vaga se fallisce, falsa se fallisce di
## molto. Niente tiro forzato ne' Fortuna: il fallimento non si sa.
func _concludi_nascosto(azione: Dictionary, inv: Investigatore, r: Dictionary) -> void:
	var regole: Dictionary = regole_nascosto(r["abilita"])
	r["nascosto"] = true
	_scrivi("tiro", "%s %s." % [inv.nome, str(regole.get("gesto", "ci prova"))], {"chi": inv.nome, "prova": r, "nascosto": true})
	var grave: bool = not r["riuscito"] and (r["livello"] == Prove.DISASTRO or int(r["tiro"]) >= 90)
	var privato_prima: String = _privato_per
	_privato_per = "__scarta__" if grave else (inv.nome if _privato_per.is_empty() else _privato_per)
	var prima: int = diario.size()
	# La spunta per l'esperienza arriva solo alla fine dell'avventura.
	var abilita: String = r["abilita"]
	var spunte_prima: bool = inv.spunte.has(abilita)
	_concludi(azione, inv, r, r["livello"])
	if r["riuscito"] and not spunte_prima:
		inv.spunte.erase(abilita)
		var lista: Array = spunte_nascoste.get(inv.nome, [])
		if not lista.has(abilita):
			lista.append(abilita)
		spunte_nascoste[inv.nome] = lista
	_privato_per = privato_prima
	if grave:
		var inganni: Variant = azione["prova"].get("inganno", regole.get("inganno", []))
		var scelte: Array = inganni if typeof(inganni) == TYPE_ARRAY else [str(inganni)]
		if not scelte.is_empty():
			_scrivi("narrazione", str(scelte[dadi.d(scelte.size()) - 1]), {"privato": inv.nome})
	elif not r["riuscito"]:
		# Se il modulo non dice niente per il fallimento, un'impressione vaga.
		var detto: bool = false
		for i in range(prima, diario.size()):
			if str(diario[i].get("privato", "")) == inv.nome:
				detto = true
		if not detto:
			_scrivi("narrazione", str(regole.get("neutro", "Non noti niente di particolare.")), {"privato": inv.nome})


## Chi ha avuto un'impressione privata la racconta al gruppo: da li' in poi
## e' di tutti (vera o falsa che sia).
func racconta(indice: int, inv: Investigatore) -> bool:
	if indice < 0 or indice >= diario.size() or str(diario[indice].get("privato", "")) != inv.nome:
		return false
	diario[indice]["raccontato"] = true
	_scrivi("narrazione", "%s racconta: %s" % [inv.nome, diario[indice]["testo"]], {"chi": inv.nome})
	return true


## Le impressioni private di un investigatore, dalla piu' recente.
func impressioni(inv: Investigatore) -> Array:
	var elenco: Array = []
	for i in range(diario.size() - 1, -1, -1):
		if str(diario[i].get("privato", "")) == inv.nome:
			elenco.append({"indice": i, "testo": diario[i]["testo"], "raccontato": diario[i].get("raccontato", false), "smascherata": diario[i].get("smascherata", false)})
	return elenco


# --- Effetti -------------------------------------------------------------

## Effetti: {"testo"}, {"indizio"}, {"fatto"}, {"togli_fatto"}, {"oggetto"},
## {"sanita": "1/1D4", "chi": "presenti"|"attivo"|"tutti"}, {"orologio": [id, n]},
## {"tempo": minuti}, {"sposta": luogo}, {"danno": "1D6"}, {"scontro": id},
## {"fortuna_gruppo": {"successo": [...], "fallimento": [...]}}, {"finale": id},
## {"pf": n, "chi": ...} (Punti Ferita ripresi, predefinito tutti),
## {"rinvieni": true} (chi e' a terra si riprende con almeno 1 PF),
## {"svela": zona_di_nebbia}, {"copri": zona_di_nebbia},
## {"aspetta_fino": [giorno, "hh:mm"]} (il tempo passa fino a quel momento),
## {"incontra": id_png o [id...]} (il personaggio entra nell'elenco dei Personaggi),
## {"miti_cthulhu": n, "chi": ...} (+n Miti di Cthulhu), {"pm": -n, "chi": ...} (Punti Magia).
## Ogni effetto puo' avere "se": condizione.
func applica(effetti: Array, inv: Investigatore = null) -> void:
	var privato_prima: String = _privato_per
	var coinvolti_prima: Array = _coinvolti.duplicate()
	for e in effetti:
		if not finale.is_empty():
			break
		if e.has("se") and not valuta(e["se"], inv):
			continue
		if e.has("scena_privata"):
			_apri_scena_privata(e["scena_privata"], inv)
		if e.has("testo"):
			_scrivi("narrazione", e["testo"], {"privato": e.get("solo_a", _privato_per)})
		if e.has("indizio"):
			_trova_indizio(e["indizio"], inv)
		if e.has("documento") and not documenti.has(str(e["documento"])):
			var id_doc: String = str(e["documento"])
			documenti[id_doc] = {"chi": inv.nome if inv != null else "", "minuti": minuti}
			_scrivi("documento", str(avventura.get("documenti", {}).get(id_doc, {}).get("titolo", id_doc)), {"documento": id_doc, "chi": inv.nome if inv != null else ""})
			# Un'illustrazione del modulo diventa anche la scena, al posto della mappa.
			var doc: Dictionary = avventura.get("documenti", {}).get(id_doc, {})
			if doc.get("illustrazione", false):
				scena = {"titolo": str(doc.get("titolo", "")), "file": str(doc.get("file", "")), "luogo": luogo_di(inv) if inv != null else ""}
		if e.has("scena"):
			mostra_scena(str(e["scena"]), luogo_di(inv) if inv != null else "")
		if e.has("fatto"):
			fatti[e["fatto"]] = true
		if e.has("togli_fatto"):
			fatti.erase(e["togli_fatto"])
		if e.has("incontra"):
			for id_png in (e["incontra"] if typeof(e["incontra"]) == TYPE_ARRAY else [e["incontra"]]):
				if not incontrati.has(id_png) and avventura.get("png", {}).has(id_png):
					incontrati[id_png] = minuti
					_scrivi("incontro", "Nuovo personaggio: %s." % avventura["png"][id_png].get("nome", id_png), {"png": id_png})
			# Chi si incontra di persona apre una scena di dialogo.
			var primo: String = str(e["incontra"][0] if typeof(e["incontra"]) == TYPE_ARRAY else e["incontra"])
			if inv != null and avventura.get("png", {}).has(primo) and not e.get("solo_nome", false):
				dialogo = {"png": primo, "luogo": luogo_di(inv)}
		if e.has("aspetta_fino"):
			var fino: int = _momento(e["aspetta_fino"])
			if fino > _assoluti():
				avanza_tempo(fino - _assoluti(), inv)
			sincronizza()
		if e.has("svela"):
			fatti["nebbia_svelata:" + str(e["svela"])] = true
			fatti.erase("nebbia_coperta:" + str(e["svela"]))
		if e.has("copri"):
			fatti["nebbia_coperta:" + str(e["copri"])] = true
			fatti.erase("nebbia_svelata:" + str(e["copri"]))
		if e.has("oggetto"):
			# Vinto uno scontro (o a un evento) non agisce nessuno in particolare:
			# raccoglie il primo del gruppo ancora in piedi.
			var chi_prende: Investigatore = inv
			if chi_prende == null:
				for membro in _bersagli("presenti", null):
					if chi_prende == null or (membro.puo_agire() and not chi_prende.puo_agire()):
						chi_prende = membro
			if chi_prende != null:
				chi_prende.oggetti.append(e["oggetto"])
				_scrivi("oggetto", e["oggetto"], {"chi": chi_prende.nome})
		if e.has("sanita"):
			# La fonte dell'orrore: dichiarata, o le creature dello scontro che
			# segue nello stesso elenco di effetti.
			var fonte: String = str(e.get("fonte", ""))
			if fonte.is_empty():
				for altro in effetti:
					if typeof(altro) == TYPE_DICTIONARY and altro.has("scontro"):
						var tipi: Array = avventura.get("scontri", {}).get(str(altro["scontro"]), {}).get("creature", []).map(func(c): return str(c.get("tipo", "")))
						tipi.sort()
						fonte = "scontro:" + ",".join(tipi)
			if Prove.gurps():
				for bersaglio in _bersagli(e.get("chi", "presenti"), inv):
					_paura_gurps(bersaglio, str(e.get("sanita_per", {}).get(bersaglio.professione, e["sanita"])), fonte)
			else:
				for bersaglio in _bersagli(e.get("chi", "presenti"), inv):
					var formula: String = e["sanita"]
					# Perdita diversa per un investigatore specifico (per professione).
					var speciali: Dictionary = e.get("sanita_per", {})
					if speciali.has(bersaglio.professione):
						formula = speciali[bersaglio.professione]
					var gia_pazzo: bool = bersaglio.pazzo()
					# Abituarsi all'orrore: per la stessa fonte, in un giorno, non si
					# perde piu' del massimo che quella vista puo' togliere.
					var tetto: int = -1
					if not fonte.is_empty():
						var gia: int = int(abituati.get(bersaglio.nome, {}).get(fonte, 0))
						var parti: PackedStringArray = formula.split("/")
						tetto = maxi(Dadi.massimo(parti[parti.size() - 1]) - gia, 0)
					var s: Dictionary = Sanita.tiro(dadi, bersaglio, formula, ambientazione, tetto)
					if not fonte.is_empty():
						var conto: Dictionary = abituati.get(bersaglio.nome, {})
						conto[fonte] = int(conto.get(fonte, 0)) + int(s["perdita"])
						abituati[bersaglio.nome] = conto
						if tetto == 0:
							_scrivi("narrazione", "%s l'ha già visto: non lo scuote più come la prima volta." % bersaglio.nome, {"chi": bersaglio.nome})
					_scrivi("sanita", "Tiro Sanità di %s: %d su %d, perde %d" % [bersaglio.nome, s["tiro"], s["san_prima"], s["perdita"]], {"chi": bersaglio.nome, "esito": s})
					_dopo_sanita(bersaglio, s, gia_pazzo, bool(e.get("miti", false)))
		if e.has("danno") and Prove.gurps():
			for bersaglio in _bersagli(e.get("chi", "attivo"), inv):
				var punti: int = dadi.tira(e["danno"])["totale"]
				var eventi: Array = GurpsCombattimento.ferisci(dadi, bersaglio, punti)
				_scrivi("danno", "%s subisce %d danni%s" % [bersaglio.nome, punti, _eventi_ferita(eventi)], {"chi": bersaglio.nome, "esito": {"danno": punti, "eventi": eventi}})
		elif e.has("danno"):
			for bersaglio in _bersagli(e.get("chi", "attivo"), inv):
				var punti: int = dadi.tira(e["danno"])["totale"]
				var ferite: Dictionary = Combattimento.applica_danno(dadi, bersaglio, punti)
				_scrivi("danno", "%s subisce %d danni" % [bersaglio.nome, ferite["danno"]], {"chi": bersaglio.nome, "esito": ferite})
		if e.has("fortuna_gruppo"):
			var g: Dictionary = Prove.tiro_fortuna_gruppo(dadi, gruppo.filter(func(m): return not m.morto))
			_scrivi("tiro", "Tiro Fortuna di gruppo (%s): %d su %d" % [g["chi"], g["tiro"], g["valore"]], {"chi": g["chi"], "prova": g})
			applica(e["fortuna_gruppo"].get("successo" if g["riuscito"] else "fallimento", []), inv)
		if e.has("orologio"):
			_avanza_orologio(e["orologio"][0], int(e["orologio"][1]), inv)
		if e.has("sposta"):
			var viaggia: String = "tutti" if not e.has("chi") and inv != null and _senza_ritorno(luogo_di(inv), str(e["sposta"])) else "presenti"
			for bersaglio in _bersagli(e.get("chi", viaggia), inv):
				posizioni[bersaglio.nome] = e["sposta"]
				tempo_personale[bersaglio.nome] = minuti
			_scrivi("spostamento", luogo(e["sposta"]).get("nome", e["sposta"]), {"luogo": e["sposta"]})
			if not visitati.has(e["sposta"]) and luogo(e["sposta"]).has("descrizione"):
				_scrivi("narrazione", luogo(e["sposta"])["descrizione"], {"luogo": e["sposta"]})
			visitati[e["sposta"]] = true
		if e.has("azzera_orologio"):
			orologi[e["azzera_orologio"]] = 0
			_resto_orologi[e["azzera_orologio"]] = 0
		if e.has("togli_oggetto"):
			for membro in gruppo:
				membro.oggetti.erase(e["togli_oggetto"])
		if e.has("tempo"):
			minuti += int(e["tempo"])
			sincronizza()
		if e.has("scontro"):
			scontro_richiesto = e["scontro"]
			# {"scontro": id, "sorpresa": "creature"|"investigatori"}: chi e' colto alla sprovvista.
			if e.has("sorpresa"):
				fatti["sorpresa:" + str(e["scontro"])] = str(e["sorpresa"])
			_scrivi("scontro", e["scontro"])
		if e.has("inseguimento"):
			inseguimento_richiesto = e["inseguimento"]
		if e.has("cura"):
			_cura(e["cura"], inv)
		if e.has("lancia") and inv != null:
			if Prove.gurps():
				_lancia_gurps(inv, str(e["lancia"]), int(e.get("energia", 0)), str(e.get("su", "")))
			else:
				_lancia_fuori(inv, str(e["lancia"]))
		if e.has("impara") and inv != null:
			if not inv.incantesimi.has(str(e["impara"])):
				inv.incantesimi.append(str(e["impara"]))
			_scrivi("narrazione", "%s ha imparato l'incantesimo %s." % [inv.nome, e["impara"]], {"chi": inv.nome})
		if e.has("miti_cthulhu"):
			# Una rivelazione dei Miti: punti nell'abilita' Miti di Cthulhu.
			for bersaglio in _bersagli(e.get("chi", "attivo"), inv):
				bersaglio.abilita["Miti di Cthulhu"] = bersaglio.valore("Miti di Cthulhu") + int(e["miti_cthulhu"])
				_scrivi("narrazione", "%s: +%d Miti di Cthulhu." % [bersaglio.nome, int(e["miti_cthulhu"])], {"chi": bersaglio.nome})
		if e.has("pm"):
			# Punti Magia spesi (negativi) o recuperati; quelli che mancano si pagano in Punti Ferita.
			for bersaglio in _bersagli(e.get("chi", "attivo"), inv):
				var delta: int = int(e["pm"])
				if delta < 0 and bersaglio.pm < -delta:
					bersaglio.pf = maxi(bersaglio.pf - (-delta - bersaglio.pm), 0)
				bersaglio.pm = clampi(bersaglio.pm + delta, 0, bersaglio.pm_max)
		if e.has("pf"):
			# Punti Ferita ripresi tra una parte e l'altra della storia (cure, giorni di viaggio).
			for bersaglio in _bersagli(e.get("chi", "tutti"), inv):
				if bersaglio.morto:
					continue
				bersaglio.pf = mini(bersaglio.pf + int(e["pf"]), bersaglio.pf_max)
				if bersaglio.pf > 0:
					bersaglio.svenuto = false
					bersaglio.morente = false
					bersaglio.stordito = false
					bersaglio.a_terra = false
					bersaglio.shock = 0
				if bersaglio.pf >= bersaglio.pf_max:
					bersaglio.ferita_grave = false
		if e.has("letto") and inv != null:
			# Un tomo letto da un'azione dell'avventura: si puo' poi studiarlo a fondo.
			if not inv.letture.has(str(e["letto"])):
				inv.letture[str(e["letto"])] = "prima"
		if e.has("tomo") and inv != null:
			_leggi_tomo(inv, str(e["tomo"]), str(e.get("lettura", "prima")))
		if e.has("riposo"):
			_riposa(int(e["riposo"]))
		if e.has("dormi"):
			_dormi(str(e["dormi"]), inv)
		if e.has("rifletti") and inv != null:
			_rifletti(inv)
		if e.has("rinvieni"):
			# Chi e' a terra torna in se' con almeno un Punto Ferita: per esempio
			# catturato da chi lo vuole vivo.
			for membro in gruppo:
				if not membro.morto:
					membro.morente = false
					membro.svenuto = false
					membro.pf = maxi(membro.pf, 1)
		if e.has("prova_realta") and inv != null:
			_prova_realta(inv)
		if e.has("calma"):
			var paziente: Investigatore = _trova(str(e["calma"]))
			if paziente != null:
				paziente.calma_fino = minuti + 60
				_scrivi("narrazione", "%s si calma: per un'ora fobie e manie non lo dominano." % paziente.nome)
		if e.has("finale"):
			_chiudi(e["finale"])


## Chiude lo scontro in corso e applica gli effetti del suo esito
## ("vittoria", "sconfitta" o "fuga").
	_privato_per = privato_prima
	_coinvolti = coinvolti_prima


func chiudi_scontro(esito: String, combattenti: Array = []) -> void:
	var definizione: Dictionary = avventura.get("scontri", {}).get(scontro_richiesto, {})
	var quale: String = scontro_richiesto
	_scrivi("scontro_fine", esito, {"scontro": scontro_richiesto})
	scontro_richiesto = ""
	var effetti: Variant = definizione.get(esito + "_esito", definizione.get(esito, []))
	if esito != "vittoria":
		_riapri_scontro(quale, effetti if typeof(effetti) == TYPE_ARRAY else [])
	# Quello che segue lo scontro riguarda chi ha combattuto, non chi era altrove.
	_coinvolti = combattenti.map(func(m): return m.nome)
	applica(effetti if typeof(effetti) == TYPE_ARRAY else [], null)
	_coinvolti = []
	sincronizza()
	_controlla_eventi(null)


## Si vola in Egitto, e chi e' rimasto al villino non avrebbe piu' modo di
## arrivarci: un viaggio che nessuno puo' rifare si fa tutti insieme.
func _senza_ritorno(da: String, a: String) -> bool:
	var strade: Dictionary = {}
	for l in avventura.get("luoghi", {}):
		strade[l] = avventura["luoghi"][l].get("uscite", []).map(func(u): return str(u.get("verso", "")))
	for z in avventura.get("azioni", []):
		if z.get("una_volta", true):
			continue
		for ramo in z.get("esiti", {}).values():
			for e in ramo:
				if typeof(e) == TYPE_DICTIONARY and e.has("sposta"):
					for l in ([str(z["luogo"])] if str(z.get("luogo", "")) != "" else strade.keys()):
						strade[l] = strade.get(l, []) + [str(e["sposta"])]
	var visti: Dictionary = {da: true}
	var coda: Array = [da]
	while not coda.is_empty():
		for v in strade.get(coda.pop_back(), []):
			if v == a:
				return false
			if not visti.has(v):
				visti[v] = true
				coda.append(v)
	return a != da


## Chi scappa, o viene ricacciato indietro, puo' tornare: l'azione che apriva
## lo scontro si puo' rifare (i nemici restano feriti come li hanno lasciati).
## Se invece la fuga o la sconfitta hanno conseguenze scritte nel modulo, la
## storia va avanti da li'.
func _riapri_scontro(quale: String, effetti: Array) -> void:
	if effetti.any(func(e): return typeof(e) == TYPE_DICTIONARY and (e.has("fatto") or e.has("finale") or e.has("scontro"))):
		return
	for a in avventura.get("azioni", []):
		if azioni_fatte.has(a["id"]) and a.get("esiti", {}).values().any(func(ramo): return typeof(ramo) == TYPE_ARRAY and ramo.any(func(e): return typeof(e) == TYPE_DICTIONARY and str(e.get("scontro", "")) == quale)):
			azioni_fatte.erase(a["id"])


## Chiude l'inseguimento: "seminati" o "raggiunti" quando si scappa,
## "presi" o "persi" quando si insegue.
func chiudi_inseguimento(id: String, esito: String) -> void:
	inseguimento_richiesto = ""
	_scrivi("inseguimento_fine", {"seminati": "li avete seminati", "raggiunti": "vi hanno raggiunti", "presi": "l'avete preso", "persi": "vi è sfuggito"}.get(esito, esito), {"inseguimento": id})
	applica(avventura.get("inseguimenti", {}).get(id, {}).get(esito, []), null)
	_controlla_eventi(null)


func _bersagli(chi: String, inv: Investigatore) -> Array:
	if not _coinvolti.is_empty() and chi != "attivo":
		return gruppo.filter(func(m): return _coinvolti.has(m.nome) and not m.morto)
	if chi == "tutti" or inv == null:
		return gruppo.filter(func(m): return not m.morto)
	if chi == "attivo":
		return [inv]
	return presenti(luogo_di(inv))


func _trova_indizio(id: String, inv: Investigatore) -> void:
	if indizi.has(id):
		return
	var chi: String = inv.nome if inv != null else ""
	indizi[id] = {"chi": chi, "minuti": minuti}
	var definizione: Dictionary = avventura.get("indizi", {}).get(id, {})
	_scrivi("indizio", definizione.get("titolo", id), {"indizio": id, "chi": chi, "testo": definizione.get("testo", "")})


func _chiudi(id: String) -> void:
	finale = id
	for f in avventura.get("finali", []):
		if f["id"] == id:
			_scrivi("finale", f.get("testo", ""), {"finale": id})
	_fase_di_sviluppo()


# --- Personaggi incontrati ------------------------------------------------------

## I personaggi incontrati, nell'ordine dell'incontro. Ognuno con nome,
## ruolo, ritratto (se il modulo lo ha) e il testo: la descrizione piu' le
## note le cui condizioni si sono avverate ("e' morto", "non era lui"...).
func personaggi() -> Array:
	var elenco: Array = []
	var ids: Array = incontrati.keys()
	ids.sort_custom(func(a, b): return int(incontrati[a]) < int(incontrati[b]))
	for id in ids:
		var d: Dictionary = avventura.get("png", {}).get(id, {})
		var righe: Array = []
		if not str(d.get("descrizione", "")).is_empty():
			righe.append(str(d["descrizione"]))
		for nota in d.get("note", []):
			if valuta(nota.get("se", {})):
				righe.append(str(nota.get("testo", "")))
		elenco.append({"id": id, "nome": d.get("nome", id), "ruolo": d.get("ruolo", ""), "ritratto": d.get("ritratto", ""),
			"testo": " ".join(righe), "campagna": int(incontrati[id]) < 0})
	return elenco


# --- Memoria di campagna --------------------------------------------------------

## Un capitolo di campagna ({"campagna": {"id", "capitolo", "ricorda": {"fatti": [...], "indizi": [...]}}})
## riparte da quello che gli investigatori hanno vissuto nei capitoli prima:
## i fatti decisivi e il taccuino degli indizi.
func _ricorda_campagna() -> void:
	var c: Dictionary = avventura.get("campagna", {})
	if c.is_empty():
		return
	var id: String = str(c.get("id", ""))
	for inv in gruppo:
		var memoria: Dictionary = inv.campagne.get(id, {})
		for f in memoria.get("fatti", []):
			fatti[f] = true
		for id_indizio in memoria.get("taccuino", {}):
			if not indizi.has(id_indizio):
				var voce: Dictionary = memoria["taccuino"][id_indizio]
				if not avventura.get("indizi", {}).has(id_indizio):
					if not avventura.has("indizi"):
						avventura["indizi"] = {}
					avventura["indizi"][id_indizio] = {"titolo": voce.get("titolo", id_indizio), "testo": voce.get("testo", "")}
				indizi[id_indizio] = {"chi": voce.get("chi", ""), "minuti": -1, "campagna": true}
		if not memoria.is_empty() and inv == gruppo.filter(func(m): return not m.campagne.get(id, {}).is_empty())[0]:
			_scrivi("narrazione", "Finora: %s. Nel taccuino restano %d %s dai capitoli precedenti." % [
				", ".join(memoria.get("capitoli", [])), memoria.get("taccuino", {}).size(),
				"appunto" if memoria.get("taccuino", {}).size() == 1 else "appunti"])
		# I personaggi gia' conosciuti nei capitoli prima.
		for id_png in memoria.get("personaggi", {}):
			if not avventura.has("png"):
				avventura["png"] = {}
			var voce_png: Dictionary = memoria["personaggi"][id_png]
			if not avventura["png"].has(id_png):
				avventura["png"][id_png] = {"nome": voce_png.get("nome", id_png), "ruolo": voce_png.get("ruolo", ""), "descrizione": voce_png.get("descrizione", "")}
			if not incontrati.has(id_png):
				incontrati[id_png] = -1


## A fine capitolo ogni investigatore si porta dietro quello che va ricordato.
func _memoria_campagna(inv: Investigatore) -> void:
	var c: Dictionary = avventura.get("campagna", {})
	if c.is_empty():
		return
	var id: String = str(c.get("id", ""))
	var memoria: Dictionary = inv.campagne.get(id, {}).duplicate(true)
	var capitoli: Array = memoria.get("capitoli", [])
	var capitolo: String = str(c.get("capitolo", avventura.get("titolo", "")))
	if not capitoli.has(capitolo):
		capitoli.append(capitolo)
	memoria["capitoli"] = capitoli
	var ricorda: Dictionary = c.get("ricorda", {})
	var noti: Array = memoria.get("fatti", [])
	for f in ricorda.get("fatti", []):
		if fatti.has(f) and not noti.has(f):
			noti.append(f)
	memoria["fatti"] = noti
	var taccuino: Dictionary = memoria.get("taccuino", {})
	var da_ricordare: Array = ricorda.get("indizi", indizi.keys())
	for id_indizio in indizi:
		if da_ricordare.has(id_indizio) and not taccuino.has(id_indizio):
			var d: Dictionary = avventura.get("indizi", {}).get(id_indizio, {})
			taccuino[id_indizio] = {"titolo": d.get("titolo", id_indizio), "testo": d.get("testo", ""), "capitolo": capitolo, "chi": indizi[id_indizio].get("chi", "")}
	memoria["taccuino"] = taccuino
	var conosciuti: Dictionary = memoria.get("personaggi", {})
	for p in personaggi():
		conosciuti[p["id"]] = {"nome": p["nome"], "ruolo": p["ruolo"], "descrizione": p["testo"], "capitolo": capitolo}
	memoria["personaggi"] = conosciuti
	memoria["ultimo"] = {"capitolo": capitolo, "finale": finale, "data": data_testo()}
	inv.campagne[id] = memoria


# --- Fase di sviluppo -----------------------------------------------------------

## Dopo il finale: ricompense di Sanita' del modulo, prove d'esperienza,
## Fortuna e, se l'avventura lascia tempo libero, ferite guarite.
func _fase_di_sviluppo() -> void:
	var libero: bool = avventura.get("tempo_libero", true)
	# Le spunte dei tiri nascosti riusciti arrivano adesso.
	for inv in gruppo:
		for abilita in spunte_nascoste.get(inv.nome, []):
			inv.spunta(abilita)
	spunte_nascoste = {}
	for inv in gruppo:
		_memoria_campagna(inv)
		if inv.morto:
			_scrivi("sviluppo", "%s non ce l'ha fatta." % inv.nome, {"chi": inv.nome})
			continue
		if Prove.gurps():
			_sviluppo_gurps(inv, libero)
			continue
		var righe: Array = []
		for r in avventura.get("ricompense", []):
			if typeof(r.get("se")) == TYPE_DICTIONARY and valuta(r["se"]) and r.has("san"):
				var premio: int = Sviluppo.aggiungi_san(inv, dadi.tira(str(r["san"]))["totale"])
				righe.append("ricompensa %s: +%d Sanità" % [str(r["san"]), premio])
			if typeof(r.get("se")) == TYPE_DICTIONARY and valuta(r["se"]) and r.has("perdita"):
				# Il rimorso: Sanita' persa per un esito vergognoso (un amico abbandonato).
				var persa: int = mini(dadi.tira(str(r["perdita"]))["totale"], inv.san)
				inv.san -= persa
				righe.append("%s: -%d Sanità" % [str(r.get("nota", "rimorso")), persa])
		righe.append_array(Sviluppo.esegui(inv, dadi)["righe"])
		if libero:
			Sviluppo.riposa(inv)
		_scrivi("sviluppo", "Fase di sviluppo di %s: %s." % [inv.nome, "; ".join(righe)], {"chi": inv.nome})
		sviluppo[inv.nome] = {"sostegno": false}


## GURPS (B498): alla fine dell'avventura si guadagnano punti personaggio,
## due per esserne usciti piu' uno per ogni ricompensa meritata; si
## spendono poi sulla scheda. Col tempo libero si guarisce del tutto.
func _sviluppo_gurps(inv: Investigatore, libero: bool) -> void:
	var punti: int = 2
	var righe: Array = []
	for r in avventura.get("ricompense", []):
		if typeof(r.get("se")) == TYPE_DICTIONARY and valuta(r["se"]) and (r.has("san") or r.has("punti")):
			var p: int = int(r.get("punti", 1))
			punti += p
			righe.append("%s: +%d" % [str(r.get("nota", "ricompensa")), p])
	inv.punti_liberi += punti
	if libero:
		inv.pf = inv.pf_max
		inv.pm = inv.pm_max
		inv.svenuto = false
		inv.stordito = false
		inv.a_terra = false
		inv.shock = 0
	_scrivi("sviluppo", "Fase di sviluppo di %s: %d punti personaggio guadagnati%s (ora %d da spendere)." % [inv.nome, punti, "" if righe.is_empty() else " (" + "; ".join(righe) + ")", inv.punti_liberi], {"chi": inv.nome})
	sviluppo[inv.nome] = {"sostegno": true}


## Dopo il finale ognuno puo' passare del tempo con un suo trascorso.
func azioni_sviluppo(inv: Investigatore) -> Array:
	var elenco: Array = []
	if finale.is_empty() or inv.morto or not sviluppo.has(inv.nome) or sviluppo[inv.nome].get("sostegno", false):
		return elenco
	for s in Sviluppo.sostegni(inv):
		elenco.append({"voce": s["voce"], "titolo": "Conforto: %s" % s["titolo"].to_lower(),
			"sotto": ("Connessione chiave, dado bonus. " if s["chiave"] else "") + s["testo"], "chiave": s["chiave"]})
	return elenco


func sostieni(inv: Investigatore, voce: String) -> Dictionary:
	if azioni_sviluppo(inv).filter(func(a): return a["voce"] == voce).is_empty():
		return {}
	var esito: Dictionary = Sviluppo.autosostegno(inv, voce, dadi)
	sviluppo[inv.nome]["sostegno"] = true
	_scrivi("sviluppo", esito["testo"], {"chi": inv.nome})
	return esito


func _trova(nome_inv: String) -> Investigatore:
	for inv in gruppo:
		if inv.nome == nome_inv:
			return inv
	return null


func _difficolta(nome_difficolta: String) -> int:
	match nome_difficolta:
		"arduo":
			return Prove.ARDUO
		"estremo":
			return Prove.ESTREMO
	return Prove.NORMALE


## L'arma corrispondente a un oggetto: quella del modulo, se c'e', altrimenti
## quella del catalogo dell'ambientazione. {} se l'oggetto non e' un'arma.
func arma_di(oggetto: String) -> Dictionary:
	var dal_modulo: Dictionary = avventura.get("armi", {}).get(oggetto, {})
	if not dal_modulo.is_empty():
		return dal_modulo
	return ambientazione.arma_per_nome(oggetto)


func _scrivi(tipo: String, testo: String, extra: Dictionary = {}) -> void:
	# Un testo mancante (null dall'IA) non va mai mostrato come "<null>".
	if testo.strip_edges().is_empty() or testo.strip_edges() == "<null>":
		return
	var voce := {"tipo": tipo, "testo": testo, "minuti": minuti}
	voce.merge(extra)
	if not _privato_per.is_empty() and str(voce.get("privato", "")).is_empty():
		voce["privato"] = _privato_per
	if str(voce.get("privato", "")) == "__scarta__":
		return
	diario.append(voce)


# --- Controllo di un'avventura ------------------------------------------

## Cerca riferimenti rotti in un'avventura: luoghi, indizi, orologi e finali
## citati ma non definiti. Restituisce l'elenco dei problemi trovati.
static func controlla(a: Dictionary) -> Array:
	var problemi: Array = []
	var luoghi: Dictionary = a.get("luoghi", {})
	var id_finali: Array = []
	for f in a.get("finali", []):
		id_finali.append(f.get("id", ""))
	if not luoghi.has(a.get("inizio", {}).get("luogo", "")):
		problemi.append("Luogo iniziale non definito")
	for id in luoghi:
		for u in luoghi[id].get("uscite", []):
			if not luoghi.has(u.get("verso", "")):
				problemi.append("Uscita da %s verso un luogo che non esiste: %s" % [id, u.get("verso", "")])
	var visti: Dictionary = {}
	for az in a.get("azioni", []):
		var id_azione: String = az.get("id", "")
		if visti.has(id_azione):
			problemi.append("Azione doppia: %s" % id_azione)
		visti[id_azione] = true
		if az.get("luogo", "") != "" and not luoghi.has(az["luogo"]):
			problemi.append("Azione %s in un luogo che non esiste: %s" % [id_azione, az["luogo"]])
		for ramo in az.get("esiti", {}):
			_controlla_effetti(a, az["esiti"][ramo], "azione " + id_azione, problemi, luoghi, id_finali)
	for ev in a.get("eventi", []):
		_controlla_effetti(a, ev.get("effetti", []), "evento " + ev.get("id", ""), problemi, luoghi, id_finali)
	for id in a.get("orologi", {}):
		for passo in a["orologi"][id].get("passi", {}):
			_controlla_effetti(a, a["orologi"][id]["passi"][passo], "orologio " + id, problemi, luoghi, id_finali)
	for id_mappa in a.get("mappe", {}):
		for n in a["mappe"][id_mappa].get("nebbia", []):
			if not (n.get("area", []).size() == 4 or n.get("punti", []).size() >= 3):
				problemi.append("Nebbia %s sulla mappa %s senza area" % [n.get("id", ""), id_mappa])
			for l in n.get("luoghi", []):
				if not luoghi.has(l):
					problemi.append("Nebbia %s: luogo che non esiste: %s" % [n.get("id", ""), l])
	return problemi


static func _controlla_effetti(a: Dictionary, effetti: Array, dove: String, problemi: Array, luoghi: Dictionary, id_finali: Array) -> void:
	for e in effetti:
		if e.has("indizio") and not a.get("indizi", {}).has(e["indizio"]):
			problemi.append("%s: indizio non definito: %s" % [dove, e["indizio"]])
		if e.has("orologio") and not a.get("orologi", {}).has(e["orologio"][0]):
			problemi.append("%s: orologio non definito: %s" % [dove, e["orologio"][0]])
		if e.has("sposta") and not luoghi.has(e["sposta"]):
			problemi.append("%s: luogo non definito: %s" % [dove, e["sposta"]])
		if e.has("finale") and not id_finali.has(e["finale"]):
			problemi.append("%s: finale non definito: %s" % [dove, e["finale"]])
		if e.has("scontro") and not a.get("scontri", {}).has(e["scontro"]):
			problemi.append("%s: scontro non definito: %s" % [dove, e["scontro"]])
		if e.has("fortuna_gruppo"):
			for ramo in e["fortuna_gruppo"]:
				_controlla_effetti(a, e["fortuna_gruppo"][ramo], dove, problemi, luoghi, id_finali)


# --- Salvataggio ---------------------------------------------------------

func in_dizionario() -> Dictionary:
	var schede: Array = []
	for inv in gruppo:
		schede.append(inv.in_dizionario())
	return {
		"avventura": avventura.get("id", ""), "minuti": minuti, "fatti": fatti,
		"indizi": indizi, "posizioni": posizioni, "orologi": orologi,
		"resto_orologi": _resto_orologi, "azioni_fatte": azioni_fatte, "tempo_personale": tempo_personale,
		"eventi_scattati": eventi_scattati, "visitati": visitati,
		"diario": diario, "finale": finale, "gruppo": schede,
		"munizioni": munizioni, "scontro_richiesto": scontro_richiesto, "branco": branco,
		"documenti": documenti, "inseguimento_richiesto": inseguimento_richiesto,
		"sviluppo": sviluppo, "incontrati": incontrati,
		"indagine_libera": indagine_libera, "tiri_a_voce": tiri_a_voce, "scoperte": scoperte, "suggerite": suggerite,
		"spunte_nascoste": spunte_nascoste, "in_mano": in_mano, "sveglia": sveglia, "dialogo": dialogo, "scena": scena, "abituati": abituati, "autocontrollo": autocontrollo,
	}


static func da_dizionario(d: Dictionary, dati_avventura: Dictionary, amb: Ambientazione, dadi_partita: Dadi = null) -> Partita:
	var p := Partita.new()
	p.avventura = dati_avventura
	p.ambientazione = amb
	p.dadi = dadi_partita if dadi_partita != null else Dadi.new()
	for scheda in d.get("gruppo", []):
		p.gruppo.append(Investigatore.da_dizionario(scheda, amb))
	p.minuti = int(d.get("minuti", 0))
	for nome in d.get("tempo_personale", {}):
		p.tempo_personale[nome] = int(d["tempo_personale"][nome])
	p.fatti = d.get("fatti", {})
	p.indizi = d.get("indizi", {})
	p.documenti = d.get("documenti", {})
	p.inseguimento_richiesto = str(d.get("inseguimento_richiesto", ""))
	p.posizioni = d.get("posizioni", {})
	p.azioni_fatte = d.get("azioni_fatte", {})
	p.eventi_scattati = d.get("eventi_scattati", {})
	p.visitati = d.get("visitati", {})
	p.diario = d.get("diario", [])
	p.finale = d.get("finale", "")
	p.sviluppo = d.get("sviluppo", {})
	p.incontrati = d.get("incontrati", {})
	p.indagine_libera = bool(d.get("indagine_libera", false))
	p.tiri_a_voce = bool(d.get("tiri_a_voce", false))
	p.scoperte = d.get("scoperte", {})
	p.suggerite = d.get("suggerite", {})
	p.spunte_nascoste = d.get("spunte_nascoste", {})
	p.in_mano = d.get("in_mano", {})
	p.dialogo = d.get("dialogo", {})
	p.scena = d.get("scena", {})
	p.abituati = d.get("abituati", {})
	p.autocontrollo = d.get("autocontrollo", {})
	for nome in d.get("sveglia", {}):
		p.sveglia[nome] = int(d["sveglia"][nome])
	p.scontro_richiesto = d.get("scontro_richiesto", "")
	for chiave in d.get("munizioni", {}):
		p.munizioni[chiave] = int(d["munizioni"][chiave])
	p.branco = d.get("branco", {})
	for id in d.get("orologi", {}):
		p.orologi[id] = int(d["orologi"][id])
	for id in d.get("resto_orologi", {}):
		p._resto_orologi[id] = int(d["resto_orologi"][id])
	return p


# --- Follia ---------------------------------------------------------------------

## Dopo un tiro Sanita': follia temporanea o indefinita portano un episodio;
## chi e' gia' pazzo e perde altra Sanita' ne ha subito un altro.
func _dopo_sanita(inv: Investigatore, s: Dictionary, gia_pazzo: bool, miti: bool) -> void:
	# La prima perdita per un'esperienza diretta dei Miti rende credenti: si
	# perde anche tanta Sanita' quanto vale l'abilita' Miti di Cthulhu.
	if miti and not inv.credente and int(s.get("perdita", 0)) > 0:
		inv.credente = true
		var extra: int = mini(inv.valore("Miti di Cthulhu"), inv.san)
		if extra > 0:
			inv.san -= extra
			_scrivi("sanita", "%s ora crede: ciò che ha letto era vero. Perde altri %d punti Sanità." % [inv.nome, extra], {"chi": inv.nome})
	if s.get("follia_permanente", false):
		_scrivi("narrazione", "%s ha perso ogni contatto con la realtà: la sua mente è perduta." % inv.nome, {"chi": inv.nome})
		return
	var nuova: bool = s.get("follia_temporanea", false) or s.get("follia_indefinita", false)
	if s.get("follia_temporanea", false):
		inv.follia_fino = minuti + dadi.d(10) * 60
	if nuova or (gia_pazzo and int(s.get("perdita", 0)) > 0):
		if s.get("follia_indefinita", false):
			_scrivi("narrazione", "%s ha perso troppo in un giorno solo: follia indefinita." % inv.nome, {"chi": inv.nome})
		episodio(inv, miti)


## Un episodio di follia: in tempo reale se c'e' qualcuno con lui o si
## combatte, riassunto (ore che passano) se e' solo.
func episodio(inv: Investigatore, miti: bool = false) -> Dictionary:
	var numero: int = dadi.d(10)
	var compagni: Array = presenti(luogo_di(inv)).filter(func(m): return m != inv and m.puo_agire())
	var reale: bool = not compagni.is_empty() or not scontro_richiesto.is_empty()
	var testi: Array = ambientazione.dati.get("episodi_reale" if reale else "episodi_riassunto", [])
	var testo: String = testi[numero - 1] if numero <= testi.size() else ambientazione.episodio_follia(numero)
	_scrivi("follia", "Episodio di follia di %s. %s" % [inv.nome, testo], {"chi": inv.nome, "numero": numero, "reale": reale})
	if miti:
		var piu: int = 5 if inv.episodi_miti == 0 else 1
		inv.episodi_miti += 1
		inv.abilita["Miti di Cthulhu"] = inv.valore("Miti di Cthulhu") + piu
		_scrivi("narrazione", "%s ora sa qualcosa che nessuno dovrebbe sapere (+%d Miti di Cthulhu)." % [inv.nome, piu], {"chi": inv.nome})
	if numero == 9:
		_nuova_voce(inv, "fobie")
	elif numero == 10:
		_nuova_voce(inv, "manie")
	if reale:
		inv.episodio = {"numero": numero, "nome": ambientazione.episodio_follia(numero), "turni": dadi.d(10), "reale": true}
		if numero == 7 and scontro_richiesto.is_empty():
			var vie: Array = uscite(inv)
			if not vie.is_empty():
				var dove: String = vie[dadi.d(vie.size()) - 1]["verso"]
				posizioni[inv.nome] = dove
				visitati[dove] = true
				_scrivi("spostamento", "%s fugge verso: %s" % [inv.nome, luogo(dove).get("nome", dove)], {"luogo": dove, "chi": inv.nome})
	else:
		var ore: int = dadi.d(10)
		inv.episodio = {"numero": numero, "nome": ambientazione.episodio_follia(numero), "turni": 0, "reale": false, "ore": ore}
		match numero:
			2:
				var tenuti: Array = []
				for o in inv.oggetti:
					if arma_di(o).is_empty() and dadi.d(100) <= inv.fortuna:
						tenuti.append(o)
				inv.oggetti = tenuti
			3:
				inv.pf = maxi(inv.pf / 2, 1)
		_scrivi("narrazione", "Passano %d ore di cui %s non saprà mai raccontare tutto." % [ore, inv.nome], {"chi": inv.nome})
		impegna([inv], ore * 60, inv)
	return inv.episodio


func _nuova_voce(inv: Investigatore, tipo: String) -> void:
	var elenco: Array = ambientazione.dati.get(tipo, [])
	if elenco.is_empty():
		return
	var voce: String = elenco[dadi.d(elenco.size()) - 1]
	(inv.fobie if tipo == "fobie" else inv.manie).append(voce)
	_scrivi("narrazione", "%s: %s." % [inv.nome, voce], {"chi": inv.nome})


## Fa passare un turno agli episodi in tempo reale.
func scorri_episodi() -> void:
	for membro in gruppo:
		var turni: int = int(membro.episodio.get("turni", 0))
		if turni <= 0:
			continue
		membro.episodio["turni"] = turni - 1
		if turni - 1 == 0:
			_scrivi("narrazione", "L'episodio di %s si placa." % membro.nome, {"chi": membro.nome})


## Prova di realta': un tiro Sanita'. Fallisce: -1 SAN e, se e' pazzo, un
## altro episodio. Riesce: vede le cose per quello che sono.
# --- Fobie, manie, allucinazioni ------------------------------------------------

## Le fobie e manie di un investigatore che il testo scatena (nome, luogo,
## azione), se la Psicoanalisi non le tiene a bada.
func turbe_scatenate(inv: Investigatore, testo: String) -> Array:
	if minuti < inv.calma_fino:
		return []
	var scatenanti: Dictionary = ambientazione.dati.get("scatenanti", {})
	var t: String = testo.to_lower()
	var trovate: Array = []
	for voce in inv.fobie + inv.manie:
		var nome: String = str(voce).get_slice(":", 0).strip_edges()
		for parola in str(scatenanti.get(nome, "")).split("|", false):
			if t.contains(parola):
				trovate.append(str(voce))
				break
	return trovate


func _testo_luogo(id_luogo: String) -> String:
	var l: Dictionary = luogo(id_luogo)
	return "%s %s %s" % [l.get("nome", ""), l.get("descrizione", ""), l.get("breve", "")]


## Dadi penalita' della mente: un episodio in corso, oppure una fobia che il
## luogo o l'azione scatenano. Una mania pesa sulle azioni che non la seguono.
func penalita_mente(inv: Investigatore, azione: Dictionary = {}) -> int:
	if inv.gurps and not inv.tratti.is_empty():
		var malus: int = _malus_tratti(inv, azione)
		if malus > 0:
			return malus
	if inv.penalita_follia(minuti) > 0:
		return 1
	var qui: String = _testo_luogo(luogo_di(inv))
	var fare: String = str(azione.get("etichetta", ""))
	for voce in turbe_scatenate(inv, qui + " " + fare):
		if inv.fobie.has(voce):
			return 1
		# Una mania: chi la asseconda non e' distratto, gli altri si'.
		if turbe_scatenate(inv, fare).is_empty() and not fare.is_empty():
			return 1
	return 0


## GURPS: i tratti che questo testo scatena.
func _tratti_scatenati(inv: Investigatore, tipo: String, testo: String) -> Array:
	var t: String = testo.to_lower()
	return inv.tratti_che_scattano().filter(func(v): return v["tipo"] == tipo and Array(v["parole"]).any(func(p): return t.contains(p)))


## Il tiro di Autocontrollo (B120): uno al giorno per tratto e per luogo o
## azione, poi vale quell'esito. Lo vede solo chi lo tira.
func _si_controlla(inv: Investigatore, tratto: Dictionary, dove: String, se_riesce: String, se_fallisce: String) -> bool:
	var fatti_oggi: Dictionary = autocontrollo.get(inv.nome, {})
	var chiave: String = "%s|%s" % [tratto["nome"], dove]
	if not fatti_oggi.has(chiave):
		var r: Dictionary = GurpsTiri.prova(dadi, int(tratto["soglia"]))
		fatti_oggi[chiave] = r["riuscito"]
		autocontrollo[inv.nome] = fatti_oggi
		_scrivi("tiro", "%s, Autocontrollo: %d su %d. %s" % [tratto["nome"], r["tiro"], tratto["soglia"], se_riesce if r["riuscito"] else se_fallisce], {"chi": inv.nome, "privato": inv.nome})
	return fatti_oggi[chiave]


func _fobia_qui(inv: Investigatore, v: Dictionary, dove: String) -> int:
	return 1 if _si_controlla(inv, v, dove, "Ti fai forza, ma qui hai -2 a ogni tiro.", "La paura ti stringe: qui hai -4 a ogni tiro.") else 2


func _tentato_qui(inv: Investigatore, v: Dictionary, dove: String) -> bool:
	return not _si_controlla(inv, v, dove, "Resisti.", "Non riesci a pensare ad altro: qui hai -2 a tutto ciò che non la asseconda.")


## Quanti -2 costano adesso gli svantaggi del personaggio (al massimo due).
func _malus_tratti(inv: Investigatore, azione: Dictionary) -> int:
	var id_qui: String = luogo_di(inv)
	var qui: String = _testo_luogo(id_qui)
	var fare: String = str(azione.get("etichetta", ""))
	var malus: int = 0
	for v in _tratti_scatenati(inv, "fobia", qui):
		malus = maxi(malus, _fobia_qui(inv, v, id_qui))
	if fare.is_empty():
		return malus
	for v in _tratti_scatenati(inv, "fobia", fare):
		malus = maxi(malus, _fobia_qui(inv, v, id_qui))
	var assecondate: Array = _tratti_scatenati(inv, "tentazione", fare).map(func(v): return v["nome"])
	for v in _tratti_scatenati(inv, "tentazione", qui):
		if not assecondate.has(v["nome"]) and _tentato_qui(inv, v, id_qui):
			malus = maxi(malus, 1)
	for v in _tratti_scatenati(inv, "scrupolo", fare):
		if not _si_controlla(inv, v, str(azione.get("id", fare)), "Metti a tacere la coscienza.", "La coscienza ti frena: -2 a questo tiro."):
			malus = maxi(malus, 1)
	return malus


## Arrivando in un luogo: fobie e manie che si risvegliano, e per chi e'
## pazzo, a volte, qualcosa che non c'e'. Lo sa solo lui.
func _mente_all_arrivo(inv: Investigatore, id_luogo: String) -> void:
	if inv.gurps:
		for v in _tratti_scatenati(inv, "fobia", _testo_luogo(id_luogo)):
			_fobia_qui(inv, v, id_luogo)
		for v in _tratti_scatenati(inv, "tentazione", _testo_luogo(id_luogo)):
			_tentato_qui(inv, v, id_luogo)
	for voce in turbe_scatenate(inv, _testo_luogo(id_luogo)):
		var nome: String = str(voce).get_slice(":", 0)
		if inv.fobie.has(voce):
			_scrivi("narrazione", "La tua %s si risveglia: qui ogni gesto ti costa fatica (dado penalità finché resti)." % nome.to_lower(), {"privato": inv.nome})
		else:
			_scrivi("narrazione", "La tua %s ti chiama: finché resti qui, tutto ciò che non la asseconda ti riesce peggio." % nome.to_lower(), {"privato": inv.nome})
	if inv.pazzo() and not inv.follia_permanente and dadi.d(3) == 1:
		var visioni: Array = ambientazione.dati.get("allucinazioni", [])
		if not visioni.is_empty():
			_scrivi("narrazione", str(visioni[dadi.d(visioni.size()) - 1]), {"privato": inv.nome, "allucinazione": true})


func _prova_realta(inv: Investigatore) -> void:
	var t: Dictionary = dadi.d100()
	if t["valore"] <= inv.san:
		_scrivi("tiro", "Prova di realtà di %s: %d su %d, riuscita" % [inv.nome, t["valore"], inv.san], {"chi": inv.nome})
		_scrivi("narrazione", "%s si costringe a guardare meglio: ciò che è reale resta, il resto svanisce." % inv.nome)
		for i in diario.size():
			if str(diario[i].get("privato", "")) == inv.nome and diario[i].get("allucinazione", false) and not diario[i].get("smascherata", false):
				diario[i]["smascherata"] = true
				_scrivi("narrazione", "Non era reale: %s" % str(diario[i]["testo"]), {"privato": inv.nome})
	else:
		inv.san = maxi(inv.san - 1, 0)
		_scrivi("tiro", "Prova di realtà di %s: %d su %d, fallita: perde 1 Sanità" % [inv.nome, t["valore"], inv.san + 1], {"chi": inv.nome})
		if inv.pazzo():
			episodio(inv)


# --- Cure e riposo ---------------------------------------------------------------

## {"cura": {"chi": nome, "tipo": "primo_soccorso" | "medicina"}}.
## Primo Soccorso: +1 PF (una volta per ferita) e stabilizza chi muore.
## Medicina: +1D3 PF, una volta al giorno; completa la stabilizzazione.
func _cura(d: Dictionary, medico: Investigatore) -> void:
	var paziente: Investigatore = _trova(str(d.get("chi", "")))
	if paziente == null or paziente.morto:
		return
	var tipo: String = str(d.get("tipo", "primo_soccorso"))
	var guariti: int = 1 if tipo == "primo_soccorso" else dadi.tira("1D3")["totale"]
	if paziente.morente:
		paziente.morente = false
		paziente.cure["stabilizzato"] = minuti
		_scrivi("narrazione", "%s smette di perdere sangue: per ora è fuori pericolo%s." % [paziente.nome, "" if tipo == "medicina" else ", ma servono cure mediche entro un'ora"], {"chi": paziente.nome})
	if tipo == "medicina":
		paziente.cure.erase("stabilizzato")
	paziente.pf = mini(paziente.pf + guariti, paziente.pf_max)
	if paziente.pf > 0 and not paziente.morente:
		paziente.svenuto = false
	paziente.cure[tipo] = minuti / 1440 if tipo == "medicina" else true
	_scrivi("cura", "%s recupera %d Punti Ferita (%s)" % [paziente.nome, guariti, "Primo Soccorso" if tipo == "primo_soccorso" else "Medicina"], {"chi": paziente.nome})


## Riposo: passano le ore; ogni giorno chi non ha ferite gravi recupera 1 PF.
## Una notte di sonno fa passare la follia temporanea.
func _riposa(ore: int) -> void:
	var giorni: int = maxi(1, ore / 8) if ore >= 8 else 0
	avanza_tempo(ore * 60)
	sincronizza()
	for membro in gruppo:
		if membro.morto:
			continue
		if ore >= 6:
			sveglia[membro.nome] = minuti
		if giorni > 0 and not membro.ferita_grave:
			var prima: int = membro.pf
			membro.pf = mini(membro.pf + giorni, membro.pf_max)
			if membro.pf > prima:
				_scrivi("cura", "%s recupera %d Punti Ferita riposando" % [membro.nome, membro.pf - prima], {"chi": membro.nome})
		if ore >= 8 and membro.follia_temporanea:
			Sanita.rinsavisci(membro)
			membro.follia_fino = -1
			_scrivi("narrazione", "Una notte di sonno restituisce %s a sé stesso." % membro.nome)
	if giorni > 0 and gruppo.any(func(m): return m.ferita_grave and not m.morto):
		_scrivi("narrazione", "Le ferite gravi non guariscono in una notte: servono settimane di riposo e cure.")


## Azioni sempre possibili secondo le regole: curare, riposare, la prova di
## realta', la Psicoanalisi su chi e' pazzo.
func azioni_di_regola(inv: Investigatore) -> Array:
	var elenco: Array = []
	if not finale.is_empty() or not in_sospeso.is_empty() or not scontro_richiesto.is_empty() or not inseguimento_richiesto.is_empty():
		return elenco
	var qui: Array = presenti(luogo_di(inv))
	for paziente in qui:
		if paziente.morto:
			continue
		var ferito: bool = paziente.pf < paziente.pf_max or paziente.morente
		if ferito and not paziente.cure.has("primo_soccorso"):
			elenco.append({"id": "_ps_" + paziente.nome, "luogo": "", "regola": true, "minuti": 10, "una_volta": false,
				"etichetta": "Primo Soccorso a %s" % ("te stesso" if paziente == inv else paziente.nome),
				"prova": {"abilita": ["Primo Soccorso"], "difficolta": "normale"},
				"esiti": {"successo": [{"cura": {"chi": paziente.nome, "tipo": "primo_soccorso"}}]}})
		if ferito and int(paziente.cure.get("medicina", -1)) != minuti / 1440 and inv.valore("Medicina") > 1:
			elenco.append({"id": "_med_" + paziente.nome, "luogo": "", "regola": true, "minuti": 60, "una_volta": false,
				"etichetta": "Cure mediche a %s" % ("te stesso" if paziente == inv else paziente.nome),
				"prova": {"abilita": ["Medicina"], "difficolta": "normale"},
				"esiti": {"successo": [{"cura": {"chi": paziente.nome, "tipo": "medicina"}}]}})
		if paziente != inv and paziente.pazzo() and inv.valore("Psicoanalisi") > 1 and minuti >= paziente.calma_fino:
			elenco.append({"id": "_psi_" + paziente.nome, "luogo": "", "regola": true, "minuti": 20, "una_volta": false,
				"etichetta": "Calma %s (Psicoanalisi)" % paziente.nome,
				"prova": {"abilita": ["Psicoanalisi"], "difficolta": "normale", "forzabile": false},
				"esiti": {"successo": [{"calma": paziente.nome}]}})
	elenco.append_array(azioni_di_magia(inv))
	if inv.pazzo():
		elenco.append({"id": "_realta", "luogo": "", "regola": true, "minuti": 1, "una_volta": false,
			"etichetta": "Prova di realtà", "esiti": {"sempre": [{"prova_realta": true}]}})
	if indagine_libera and avventura.get("azioni", []).any(func(a): return a.get("nascosta", false) and not scoperte.has(a["id"]) and (a.get("luogo", "") == "" or a["luogo"] == luogo_di(inv)) and valuta(a.get("condizione", {}), inv) and not (a.get("una_volta", true) and azioni_fatte.has(a["id"]))):
		elenco.append({"id": "_rifletti", "luogo": "", "regola": true, "minuti": 10, "una_volta": false,
			"etichetta": "Fermati a riflettere (tiro Idea)",
			"prova": {"abilita": ["INT"], "difficolta": "normale"},
			"esiti": {"successo": [{"rifletti": true}], "fallimento": [{"testo": "Non vi viene in mente niente. Forse bisogna guardare con altri occhi, o dire che cosa volete fare."}]}})
	# Dormire: dove si puo', la sera o quando si e' stanchi o feriti.
	var tipo_sonno: String = dove_dormire(inv)
	var ora_ora: int = (_assoluti() - minuti + tempo_di(inv)) % 1440
	var sera: bool = ora_ora >= 19 * 60 or ora_ora < 5 * 60
	var serve: bool = (sera and ore_sveglio(inv) >= 12) or stanchezza(inv) > 0 or inv.pf < inv.pf_max or inv.follia_temporanea
	if not tipo_sonno.is_empty() and serve and avventura.get("riposo", true):
		var etichetta: String = {"casa": "Tornate a casa a dormire", "fortuna": "Dormite alla meglio, qui"}.get(tipo_sonno, "Dormite qui")
		elenco.append({"id": "_dormi", "luogo": "", "regola": true, "minuti": 0, "una_volta": false,
			"etichetta": "%s (fino a %s)" % [etichetta, _quando_testo(_fine_sonno(inv))], "esiti": {"sempre": [{"dormi": tipo_sonno}]}})
	return elenco


# --- Magia ------------------------------------------------------------------------

func incantesimo(nome: String) -> Dictionary:
	var d: Dictionary = avventura.get("incantesimi", {}).get(nome, ambientazione.dati.get("grimorio", {}).get(nome, {}))
	return d


func tomo(nome: String) -> Dictionary:
	return avventura.get("tomi", {}).get(nome, ambientazione.dati.get("tomi", {}).get(nome, {}))


func _lancia_fuori(inv: Investigatore, nome: String) -> void:
	var inc: Dictionary = incantesimo(nome)
	var esito: Dictionary = Magia.lancia(dadi, inv, inc, nome)
	_scrivi("tiro", "%s lancia %s: %s" % [inv.nome, nome, esito["spesa"]], {"chi": inv.nome})
	if not esito["riuscito"]:
		_scrivi("narrazione", str(esito["testo"]), {"chi": inv.nome})
		return
	var eff: Dictionary = inc.get("effetto", {})
	match str(eff.get("tipo", "")):
		"armatura":
			var punti: int = 0
			for i in range(int(inc.get("costo_pm", 1))):
				punti += dadi.tira(str(eff.get("per_pm", "1D6")))["totale"]
			inv.armatura += punti
			inv.set_meta("corazza_logora", true)
			_scrivi("narrazione", "La pelle di %s si fa dura come cuoio: %d punti di armatura." % [inv.nome, punti], {"chi": inv.nome})
		"oggetto":
			inv.oggetti.append(str(eff.get("oggetto", nome)))
			_scrivi("oggetto", str(eff.get("oggetto", nome)), {"chi": inv.nome})
		"bonus":
			inv.set_meta("dado_bonus_magia", nome)
			_scrivi("narrazione", "La mente di %s si fa limpida: il prossimo tiro avrà un dado bonus." % inv.nome, {"chi": inv.nome})
		_:
			if inc.get("effetti", []).is_empty() and not str(inc.get("descrizione", "")).is_empty():
				_scrivi("narrazione", "%s compie il rituale. %s" % [inv.nome, inc["descrizione"]], {"chi": inv.nome})
	applica(inc.get("effetti", []), inv)


## GURPS: quanta magia c'e' nell'aria, come modificatore al lancio. Il luogo
## o l'avventura dicono "mana": "alto" (0), "normale", "basso" (-5), "nullo".
const SENZA_MANA := -99

func mana(inv: Investigatore) -> int:
	var m: String = str(luogo(luogo_di(inv)).get("mana", avventura.get("mana", "normale")))
	return SENZA_MANA if m == "nullo" else (-5 if m == "basso" else 0)


## GURPS: un incantesimo fuori dagli scontri. Cura qualcuno, risveglia, o
## aiuta (+2) il prossimo tiro su una delle abilita' che gli somigliano.
func _lancia_gurps(inv: Investigatore, nome: String, energia: int, su: String) -> void:
	var inc: Dictionary = incantesimo(nome)
	if not GurpsMagia.puo_lanciare(inv, inc, nome) or mana(inv) <= SENZA_MANA or not inc.has("fuori"):
		_scrivi("narrazione", "%s non può lanciare %s, adesso." % [inv.nome, nome], {"chi": inv.nome})
		return
	var eff: Dictionary = inc["fuori"]
	var tipo: String = str(eff.get("tipo", ""))
	var paziente: Investigatore = _trova(su) if not su.is_empty() else null
	if paziente == null and tipo in ["cura", "risveglia"]:
		for m in presenti(luogo_di(inv)):
			if (tipo == "cura" and m.pf < m.pf_max or tipo == "risveglia" and m.pf > 0 and (m.svenuto or m.stordito)) and (paziente == null or m.pf < paziente.pf):
				paziente = m
		if paziente == null:
			_scrivi("narrazione", "Nessuno, qui, ne ha bisogno.", {"chi": inv.nome})
			return
	var energie: Array = GurpsMagia.energie(inv, inc, nome)
	if not energie.has(energia):
		energia = energie[energie.size() - 1]
	var mod: int = mana(inv) + (GurpsMagia.malus_cura(paziente, nome, minuti / 1440) if tipo == "cura" else 0)
	var r: Dictionary = GurpsMagia.lancia(dadi, inv, inc, nome, energia, mod)
	_scrivi("tiro", "%s: %d su %d, %s (%s)" % [nome, r["tiro"]["tiro"], r["tiro"]["soglia"], Prove.nome_livello(r["tiro"]["livello"]), r["spesa"]], {"chi": inv.nome, "prova": r["tiro"]})
	if not r["riuscito"]:
		_scrivi("narrazione", r["testo"], {"chi": inv.nome})
		return
	match tipo:
		"cura":
			_scrivi("narrazione", "%s recupera %d PF." % [paziente.nome, GurpsMagia.cura(paziente, nome, eff, energia, minuti / 1440)], {"chi": inv.nome})
		"risveglia":
			paziente.svenuto = false
			paziente.stordito = false
			_scrivi("narrazione", "%s riapre gli occhi." % paziente.nome, {"chi": inv.nome})
		_:
			inv.set_meta("magia_utile", {"nome": nome, "abilita": eff.get("abilita", [])})
			_scrivi("narrazione", "%s %s avrà +2 al prossimo tiro di %s." % [inc.get("descrizione", ""), inv.nome, _elenco_o(eff.get("abilita", []))], {"chi": inv.nome})
	applica(inc.get("effetti", []), inv)


static func _elenco_o(voci: Array) -> String:
	if voci.size() < 2:
		return "".join(voci)
	return ", ".join(voci.slice(0, -1)) + " o " + str(voci[-1])


func _azioni_magia_gurps(inv: Investigatore) -> Array:
	var elenco: Array = []
	if mana(inv) <= SENZA_MANA:
		return elenco
	for nome in inv.incantesimi:
		var inc: Dictionary = incantesimo(nome)
		if not inc.has("fuori") or not GurpsMagia.puo_lanciare(inv, inc, nome):
			continue
		var tipo: String = str(inc["fuori"].get("tipo", ""))
		var energie: Array = GurpsMagia.energie(inv, inc, nome)
		var energia: int = energie[energie.size() - 1]
		var base := {"luogo": "", "regola": true, "magia": true, "minuti": 1, "una_volta": false}
		if tipo in ["cura", "risveglia"]:
			for m in presenti(luogo_di(inv)):
				if m.morto or (tipo == "cura" and m.pf >= m.pf_max) or (tipo == "risveglia" and (m.pf <= 0 or not (m.svenuto or m.stordito))):
					continue
				# Non piu' energia di quanta ne serve a guarirlo.
				var serve: int = energia if tipo != "cura" else mini(energia, ceili(float(m.pf_max - m.pf) / int(inc["fuori"].get("pf", 1))))
				elenco.append(base.merged({"id": "_inc_%s_%s" % [nome, m.nome], "etichetta": "Lancia %s su %s (%d PA)" % [nome, m.nome, GurpsMagia.costo(GurpsMagia.livello(inv, nome), serve)],
					"esiti": {"sempre": [{"lancia": nome, "energia": serve, "su": m.nome}]}}))
		else:
			elenco.append(base.merged({"id": "_inc_" + nome, "etichetta": "Lancia %s (%d PA)" % [nome, GurpsMagia.costo(GurpsMagia.livello(inv, nome), energia)],
				"esiti": {"sempre": [{"lancia": nome, "energia": energia}]}}))
	return elenco


func _leggi_tomo(inv: Investigatore, nome: String, lettura: String) -> void:
	var t: Dictionary = tomo(nome)
	if lettura == "prima":
		var r: Dictionary = Magia.prima_lettura(dadi, inv, t)
		_scrivi("tiro", "%s legge %s (%s): %s" % [inv.nome, nome, t.get("lingua", "Lingua Madre"), "capito" if r["riuscito"] else "non riesce a seguirlo"], {"chi": inv.nome, "prova": r["tiro"]})
		if r["riuscito"]:
			inv.letture[nome] = "prima"
			_scrivi("narrazione", "%s +%d Miti di Cthulhu%s." % [inv.nome, r["miti"], ", perde %d Sanità" % r["san"] if r["san"] > 0 else ""], {"chi": inv.nome})
	else:
		var r2: Dictionary = Magia.studio_completo(dadi, inv, t)
		inv.letture[nome] = "completo"
		_scrivi("narrazione", "%s finisce di studiare %s: +%d Miti di Cthulhu%s." % [inv.nome, nome, r2["miti"], ", perde %d Sanità" % r2["san"] if r2["san"] > 0 else ""], {"chi": inv.nome})


## Incantesimi fuori dagli scontri e tomi da leggere, come azioni.
func azioni_di_magia(inv: Investigatore) -> Array:
	var elenco: Array = []
	if not ambientazione.regola("magia", true):
		return elenco
	if Prove.gurps():
		return _azioni_magia_gurps(inv)
	for nome in inv.incantesimi:
		var inc: Dictionary = incantesimo(nome)
		if inc.is_empty() or inc.get("solo_combattimento", false) or (inc.get("combattimento", false) and not inc.has("effetti")):
			continue
		if Magia.puo_lanciare(inv, inc):
			elenco.append({"id": "_inc_" + nome, "luogo": "", "regola": true, "minuti": int(inc.get("minuti", 1)), "una_volta": false,
				"etichetta": "Lancia %s" % nome, "esiti": {"sempre": [{"lancia": nome}]}})
	for oggetto in inv.oggetti:
		var t: Dictionary = tomo(oggetto)
		if t.is_empty():
			continue
		var letto: String = str(inv.letture.get(oggetto, ""))
		if letto.is_empty():
			elenco.append({"id": "_leggi_" + oggetto, "luogo": "", "regola": true, "minuti": int(t.get("ore_prima_lettura", 3)) * 60, "una_volta": false,
				"etichetta": "Prima lettura: %s" % oggetto, "esiti": {"sempre": [{"tomo": oggetto, "lettura": "prima"}]}})
			continue
		if letto == "prima":
			elenco.append({"id": "_studia_" + oggetto, "luogo": "", "regola": true, "minuti": int(t.get("settimane", 10)) * 7 * 1440, "una_volta": false,
				"etichetta": "Studio completo: %s (%d settimane)" % [oggetto, int(t.get("settimane", 10))], "esiti": {"sempre": [{"tomo": oggetto, "lettura": "completo"}]}})
		for nome_inc in t.get("incantesimi", []):
			if inv.incantesimi.has(nome_inc):
				continue
			elenco.append({"id": "_impara_" + nome_inc, "luogo": "", "regola": true, "minuti": 7 * 7 * 1440, "una_volta": false,
				"etichetta": "Impara %s da %s (circa 7 settimane)" % [nome_inc, oggetto],
				"prova": {"abilita": ["INT"], "difficolta": "arduo", "forzabile": false},
				"esiti": {"successo": [{"impara": nome_inc}], "fallimento": [{"testo": "Le formule sfuggono: servirà altro tempo."}]}})
	return elenco
