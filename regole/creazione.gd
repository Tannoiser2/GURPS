class_name Creazione
extends RefCounted
## Creazione di un investigatore secondo le regole della 7a edizione:
## caratteristiche (tirate, a punti o con valori fissi), eta', valori
## derivati, professione, punti abilita' e Valore di Credito.
## Le tabelle (professioni, eta', credito) stanno nel file di ambientazione.

const SOCIALI := ["Ammaliare", "Intimidire", "Persuadere", "Raggirare"]

var amb: Ambientazione
var dadi: Dadi
var metodo: String = "tira"
var caratteristiche: Dictionary = {}
## Le caratteristiche prima delle modifiche per l'eta'.
var base: Dictionary = {}
var fortuna: int = 50
var eta: int = 30
var effetti_eta: Dictionary = {}
## Come la riduzione per l'eta' si divide fra le caratteristiche: la sceglie
## il giocatore (all'inizio la ripartisce il gioco).
var riparto: Dictionary = {}
var professione: String = ""
## Per ogni posto della professione, l'abilita' scelta.
var scelte: Array = []
var punti_professione: Dictionary = {}
var punti_interesse: Dictionary = {}
var nome: String = ""
var pedina: String = ""
var trascorsi: Dictionary = {}
var oggetti: Array = []
## Dollari spesi in negozio prima della partita (si tolgono dai contanti).
var spesa: float = 0.0


func _init(ambientazione: Ambientazione, generatore: Dadi = null) -> void:
	amb = ambientazione
	dadi = generatore if generatore != null else Dadi.new()


func ordine() -> Array:
	return amb.dati.get("creazione", {}).get("ordine", ["FOR", "COS", "TAG", "DES", "FAS", "INT", "POT", "IST"])


# --- Caratteristiche --------------------------------------------------------

## Tira le otto caratteristiche e la Fortuna (3D6x5 o (2D6+6)x5).
func tira_caratteristiche() -> void:
	metodo = "tira"
	base = {}
	for sigla in ordine():
		base[sigla] = _tiro_x5(str(amb.dati["creazione"]["tira"][sigla]))
	fortuna = _tiro_x5("3D6*5")
	applica_eta()


func _tiro_x5(formula: String) -> int:
	# "3D6*5" oppure "2D6+6*5": si moltiplica per 5 tutto cio' che precede.
	var parti: PackedStringArray = formula.split("*")
	return dadi.tira(parti[0])["totale"] * int(parti[1])


## Valori fissi (40, 50, 50, 50, 60, 60, 70, 80) nell'ordine dato.
func valori_fissi(assegnati: Array = []) -> void:
	metodo = "valori"
	var valori: Array = assegnati if not assegnati.is_empty() else amb.dati["creazione"]["valori_fissi"].duplicate()
	if assegnati.is_empty():
		valori.reverse()
	base = {}
	for i in range(ordine().size()):
		base[ordine()[i]] = int(valori[i])
	if fortuna <= 0:
		fortuna = _tiro_x5("3D6*5")
	applica_eta()


## Distribuzione a punti: tutte a 50 per cominciare (400 su 460).
func a_punti() -> void:
	metodo = "punti"
	base = {}
	for sigla in ordine():
		base[sigla] = 50
	if fortuna <= 0:
		fortuna = _tiro_x5("3D6*5")
	applica_eta()


func punti_spesi() -> int:
	var totale: int = 0
	for sigla in ordine():
		totale += int(base.get(sigla, 0))
	return totale


## Cambia una caratteristica nel metodo a punti, nei limiti 15-90 e 460.
func cambia_punti(sigla: String, di: int) -> bool:
	var c: Dictionary = amb.dati["creazione"]
	var nuovo: int = int(base[sigla]) + di
	if nuovo < int(c["minimo"]) or nuovo > int(c["massimo"]):
		return false
	if di > 0 and punti_spesi() + di > int(c["punti_totali"]):
		return false
	base[sigla] = nuovo
	applica_eta()
	return true


## Scambia due caratteristiche (per i valori fissi e per i tiri).
func scambia(a: String, b: String) -> void:
	var t: int = base[a]
	base[a] = base[b]
	base[b] = t
	applica_eta()


# --- Eta' -------------------------------------------------------------------

func fascia_eta(anni: int) -> Dictionary:
	for f in amb.dati.get("eta", []):
		if anni >= int(f["da"]) and anni <= int(f["a"]):
			return f
	return {}


## Applica le modifiche dell'eta' alle caratteristiche di base: riduzioni
## ripartite, Fascino, Istruzione, controlli di miglioramento dell'Istruzione.
## I controlli si tirano una sola volta per eta' (cambiando eta' si ritirano).
func imposta_eta(anni: int) -> void:
	eta = clampi(anni, 15, 89)
	effetti_eta = {}
	riparto = {}
	applica_eta()


func applica_eta() -> void:
	caratteristiche = base.duplicate()
	if base.is_empty():
		return
	var f: Dictionary = fascia_eta(eta)
	if f.is_empty():
		return
	if effetti_eta.get("eta", -1) != eta or effetti_eta.get("base_ist", -1) != int(base.get("IST", 0)):
		# Controlli di miglioramento: un d100 sopra l'Istruzione la alza di 1D10.
		var controlli: Array = []
		var ist: int = int(base["IST"]) + int(f.get("IST", 0))
		for i in range(int(f.get("controlli_IST", 0))):
			var t: int = dadi.d(100)
			var aumento: int = 0
			if t > ist:
				aumento = mini(dadi.d(10), 99 - ist)
				ist += aumento
			controlli.append({"tiro": t, "aumento": aumento})
		var seconda: int = _tiro_x5("3D6*5") if f.get("fortuna_doppia", false) else 0
		effetti_eta = {"eta": eta, "base_ist": int(base["IST"]), "controlli": controlli, "fortuna_seconda": seconda}
	var ist_finale: int = int(base["IST"]) + int(f.get("IST", 0))
	for c in effetti_eta["controlli"]:
		ist_finale += int(c["aumento"])
	caratteristiche["IST"] = clampi(ist_finale, 1, 99)
	caratteristiche["FAS"] = maxi(int(base["FAS"]) + int(f.get("FAS", 0)), 1)
	# La riduzione si divide fra le caratteristiche indicate come vuole il
	# giocatore; finche' non sceglie, il gioco toglie 5 punti per volta a
	# quella che ne ha di piu'.
	var quanto: int = int(f.get("quanto", 0))
	var quali: Array = f.get("riduci", [])
	var somma: int = 0
	for s in riparto:
		somma += int(riparto[s])
	if somma != quanto or riparto.keys().any(func(k): return not quali.has(k)):
		riparto = {}
		var prova: Dictionary = {}
		for s in quali:
			prova[s] = int(caratteristiche[s])
		var resto: int = quanto
		while resto > 0 and not quali.is_empty():
			var piu_alta: String = quali[0]
			for s in quali:
				if prova[s] > prova[piu_alta]:
					piu_alta = s
			var passo: int = mini(5, resto)
			prova[piu_alta] -= passo
			riparto[piu_alta] = int(riparto.get(piu_alta, 0)) + passo
			resto -= passo
	for s in riparto:
		caratteristiche[s] = maxi(int(caratteristiche[s]) - int(riparto[s]), 1)


## Sposta 5 punti di riduzione per l'eta' su "sigla", togliendoli dalla
## caratteristica che ne ha di piu' fra le altre.
func riduci_di_piu(sigla: String) -> bool:
	var quali: Array = fascia_eta(eta).get("riduci", [])
	if not quali.has(sigla) or int(base.get(sigla, 0)) - int(riparto.get(sigla, 0)) - 5 < 1:
		return false
	var da: String = ""
	for s in quali:
		if s != sigla and int(riparto.get(s, 0)) > 0 and (da.is_empty() or int(riparto[s]) > int(riparto[da])):
			da = s
	if da.is_empty():
		return false
	riparto[da] = int(riparto[da]) - 5
	if riparto[da] <= 0:
		riparto.erase(da)
	riparto[sigla] = int(riparto.get(sigla, 0)) + 5
	applica_eta()
	return true


func fortuna_finale() -> int:
	return maxi(fortuna, int(effetti_eta.get("fortuna_seconda", 0)))


# --- Derivati -----------------------------------------------------------------

func movimento() -> int:
	var f: int = int(caratteristiche.get("FOR", 0))
	var d: int = int(caratteristiche.get("DES", 0))
	var t: int = int(caratteristiche.get("TAG", 0))
	var mov: int = 8
	if f < t and d < t:
		mov = 7
	elif f > t and d > t:
		mov = 9
	return mov + int(fascia_eta(eta).get("MOV", 0))


func derivati() -> Dictionary:
	var c: Dictionary = caratteristiche
	var bd: Dictionary = Investigatore.bonus_danno_e_struttura(int(c.get("FOR", 0)) + int(c.get("TAG", 0)))
	return {"pf": (int(c.get("COS", 0)) + int(c.get("TAG", 0))) / 10, "pm": int(c.get("POT", 0)) / 5,
		"san": int(c.get("POT", 0)), "fortuna": fortuna_finale(), "movimento": movimento(),
		"bonus_danno": bd["bonus_danno"], "struttura": bd["struttura"]}


# --- Professione ------------------------------------------------------------

func professioni() -> Dictionary:
	return amb.dati.get("professioni", {})


## Punti abilita' della professione: "IST*4", "DES|FOR*2" (la migliore delle due).
func punti_di(nome_professione: String) -> int:
	var totale: int = 0
	for termine in professioni().get(nome_professione, {}).get("punti", []):
		var parti: PackedStringArray = str(termine).split("*")
		var migliore: int = 0
		for sigla in parti[0].split("|"):
			migliore = maxi(migliore, int(caratteristiche.get(sigla, 0)))
		totale += migliore * int(parti[1])
	return totale


func scegli_professione(nome_professione: String) -> void:
	professione = nome_professione
	punti_professione = {}
	scelte = []
	for posto in professioni().get(nome_professione, {}).get("abilita", []):
		if typeof(posto) == TYPE_STRING:
			scelte.append([posto])
		else:
			var quante: int = int(posto.get("quante", 1))
			var opzioni: Array = opzioni_posto(posto)
			var prese: Array = []
			for i in range(quante):
				prese.append("" if posto["scelta"] is String and posto["scelta"] == "qualsiasi" else str(opzioni[mini(i, opzioni.size() - 1)]))
			scelte.append(prese)
	var credito: Array = professioni()[nome_professione].get("credito", [0, 99])
	punti_professione["Valore di Credito"] = int(credito[0])


## Le abilita' fra cui scegliere per un posto della professione.
func opzioni_posto(posto: Variant) -> Array:
	if typeof(posto) == TYPE_STRING:
		return [posto]
	var s: Variant = posto["scelta"]
	if typeof(s) == TYPE_ARRAY:
		return s
	if s == "qualsiasi":
		return tutte_le_abilita().filter(func(a): return a != "Miti di Cthulhu" and a != "Valore di Credito")
	return amb.dati.get("specializzazioni", {}).get(s, [s])


## Tutte le abilita' scegliibili, con le specializzazioni al posto dei generici.
func tutte_le_abilita() -> Array:
	var nomi: Array = []
	var specie: Dictionary = amb.dati.get("specializzazioni", {})
	for a in amb.abilita_base():
		if specie.has(a):
			nomi.append_array(specie[a])
		else:
			nomi.append(a)
	for generico in specie:
		if not amb.abilita_base().has(generico):
			for a in specie[generico]:
				if not nomi.has(a):
					nomi.append(a)
	nomi.sort()
	return nomi


## Le abilita' di professione scelte (senza doppioni), piu' il Valore di Credito.
func abilita_professione() -> Array:
	var elenco: Array = []
	for prese in scelte:
		for a in prese:
			if not str(a).is_empty() and not elenco.has(a):
				elenco.append(a)
	if not elenco.has("Valore di Credito"):
		elenco.append("Valore di Credito")
	return elenco


func imposta_scelta(posto: int, indice: int, abilita: String) -> void:
	var vecchia: String = scelte[posto][indice]
	scelte[posto][indice] = abilita
	# I punti messi sull'abilita' tolta tornano disponibili.
	if not vecchia.is_empty() and not abilita_professione().has(vecchia):
		punti_professione.erase(vecchia)


# --- Punti abilita' -----------------------------------------------------------

func valore_base(abilita: String) -> int:
	var b: Dictionary = amb.abilita_base()
	var v: Variant = b.get(abilita, null)
	if v == null and abilita.contains(" ("):
		var generico: String = abilita.substr(0, abilita.find(" ("))
		v = b.get(generico, b.get(generico + " (Altra)", 1))
		if abilita.begins_with("Lingua (") and abilita != "Lingua (Altra)":
			v = 1
	if v == null:
		return 1
	if typeof(v) == TYPE_STRING:
		if v == "DES/2":
			return int(caratteristiche.get("DES", 0)) / 2
		return int(caratteristiche.get(v, 0))
	return int(v)


func valore(abilita: String) -> int:
	return valore_base(abilita) + int(punti_professione.get(abilita, 0)) + int(punti_interesse.get(abilita, 0))


func totale_professione() -> int:
	return punti_di(professione)


func totale_interesse() -> int:
	return int(caratteristiche.get("INT", 0)) * 2


func spesi(punti: Dictionary) -> int:
	var t: int = 0
	for a in punti:
		t += int(punti[a])
	return t


## Sposta punti su un'abilita'. "di" puo' essere negativo. Ritorna i punti
## davvero spostati (meno di "di" se si sbatte contro un limite).
func assegna(abilita: String, di: int, interesse: bool) -> int:
	var punti: Dictionary = punti_interesse if interesse else punti_professione
	var totale: int = totale_interesse() if interesse else totale_professione()
	var massimo: int = int(amb.dati.get("creazione", {}).get("massimo_abilita", 99))
	if not interesse and not abilita_professione().has(abilita):
		return 0
	if abilita == "Miti di Cthulhu":
		return 0
	var attuale: int = int(punti.get(abilita, 0))
	var nuovo: int = attuale + di
	nuovo = maxi(nuovo, 0)
	nuovo = mini(nuovo, attuale + (totale - spesi(punti)))
	nuovo = mini(nuovo, attuale + (massimo - valore(abilita)))
	if abilita == "Valore di Credito":
		var limiti: Array = professioni().get(professione, {}).get("credito", [0, 99])
		var altri: int = valore(abilita) - attuale
		nuovo = clampi(nuovo, int(limiti[0]) - altri if not interesse else nuovo, int(limiti[1]) - altri)
		if interesse:
			nuovo = mini(nuovo, int(limiti[1]) - altri)
	if nuovo == 0:
		punti.erase(abilita)
	else:
		punti[abilita] = nuovo
	return nuovo - attuale


# --- Distribuzione a caso ------------------------------------------------------

## Le abilita' piu' utili a un investigatore: tra gli interessi, a caso, le si
## preferisce alle altre.
const UTILI := ["Individuare", "Ascoltare", "Biblioteconomia", "Psicologia", "Schivare", "Combattere (Rissa)",
	"Armi da Fuoco (Pistola)", "Persuadere", "Primo Soccorso", "Furtività", "Storia", "Occultismo", "Guidare Auto", "Nuotare", "Scalare"]


## Riempie le scelte libere della professione e distribuisce a caso tutti i
## punti di professione: due o tre abilita' forti, le altre a scendere, il
## Valore di Credito dentro i limiti della professione.
func distribuisci_professione() -> void:
	if professione.is_empty():
		return
	var posti: Array = professioni()[professione].get("abilita", [])
	for i in range(posti.size()):
		for j in range(scelte[i].size()):
			if str(scelte[i][j]).is_empty():
				var opzioni: Array = opzioni_posto(posti[i]).filter(func(x): return not abilita_professione().has(x) and x != "Miti di Cthulhu")
				if not opzioni.is_empty():
					scelte[i][j] = opzioni[dadi.d(opzioni.size()) - 1]
	var limiti: Array = professioni()[professione].get("credito", [0, 99])
	punti_professione = {}
	# Il Valore di Credito: fra il minimo e la meta' della forbice della professione.
	var lo: int = int(limiti[0])
	var hi: int = lo + maxi(0, (int(limiti[1]) - lo) / 2)
	punti_professione["Valore di Credito"] = lo
	assegna("Valore di Credito", (lo + dadi.d(hi - lo + 1) - 1) - valore("Valore di Credito"), false)
	var abilita: Array = abilita_professione().filter(func(x): return x != "Valore di Credito")
	_distribuisci(abilita, punti_professione, totale_professione(), false)


## Distribuisce a caso i punti degli interessi personali su cinque o sei
## abilita', meta' prese fra le piu' utili.
func distribuisci_interessi() -> void:
	punti_interesse = {}
	var tutte: Array = tutte_le_abilita().filter(func(a): return a != "Miti di Cthulhu" and a != "Valore di Credito")
	var utili: Array = UTILI.filter(func(a): return tutte.has(a))
	var scelte_qui: Array = []
	var quante: int = 5 + dadi.d(2) - 1
	while scelte_qui.size() < quante and not tutte.is_empty():
		var da: Array = utili if scelte_qui.size() < quante / 2 + 1 and not utili.is_empty() else tutte
		var a: String = da[dadi.d(da.size()) - 1]
		if not scelte_qui.has(a) and valore(a) < 80:
			scelte_qui.append(a)
		utili.erase(a)
		if da == tutte and scelte_qui.has(a):
			tutte.erase(a)
	_distribuisci(scelte_qui, punti_interesse, totale_interesse(), true)


## Pesi decrescenti: le prime abilita' dell'elenco mescolato ricevono di
## piu'. I punti si danno a blocchi di 5, finche' non finiscono.
func _distribuisci(abilita: Array, punti: Dictionary, totale: int, interesse: bool) -> void:
	if abilita.is_empty():
		return
	var mescolate: Array = abilita.duplicate()
	for i in range(mescolate.size() - 1, 0, -1):
		var k: int = dadi.d(i + 1) - 1
		var t: Variant = mescolate[i]
		mescolate[i] = mescolate[k]
		mescolate[k] = t
	# Prima fino a 75 (abilita' forti ma non tutte al massimo), poi, se avanzano
	# punti, fino al limite delle regole.
	for soglia in [75, 99]:
		var pesi: Array = []
		for i in range(mescolate.size()):
			pesi.append(maxi(1, 6 - i))
		var giri: int = 0
		while totale - spesi(punti) > 0 and giri < 2000 and not pesi.all(func(w): return w == 0):
			giri += 1
			var somma: int = 0
			for w in pesi:
				somma += w
			var tiro: int = dadi.d(somma)
			var i: int = 0
			while tiro > pesi[i]:
				tiro -= pesi[i]
				i += 1
			var a: String = mescolate[i]
			if valore(a) >= soglia or assegna(a, mini(mini(5, soglia - valore(a)), totale - spesi(punti)), interesse) == 0:
				pesi[i] = 0


# --- Denaro -----------------------------------------------------------------

## Contanti, beni e spese quotidiane secondo il Valore di Credito (anni '20).
func denaro(credito: int = -1) -> Dictionary:
	if credito < 0:
		credito = valore("Valore di Credito")
	for riga in amb.dati.get("credito", []):
		if credito <= int(riga["fino_a"]):
			return {"tenore": riga["tenore"], "contanti": _quanto(riga["contanti"], credito),
				"beni": _quanto(riga["beni"], credito), "spese": float(riga["spese"])}
	return {}


func _quanto(regola: Variant, credito: int) -> float:
	if typeof(regola) == TYPE_STRING and str(regola).begins_with("x"):
		return float(credito * int(str(regola).substr(1)))
	return float(regola)


# --- Controllo e risultato ----------------------------------------------------

## Che cosa manca per finire: elenco di frasi, vuoto se e' tutto a posto.
func mancanze() -> Array:
	var m: Array = []
	if base.size() < 8:
		m.append("Mancano le caratteristiche.")
	if metodo == "punti" and punti_spesi() != int(amb.dati["creazione"]["punti_totali"]):
		m.append("Distribuisci esattamente %d punti fra le caratteristiche (ora %d)." % [int(amb.dati["creazione"]["punti_totali"]), punti_spesi()])
	if professione.is_empty():
		m.append("Scegli una professione.")
	else:
		for prese in scelte:
			for a in prese:
				if str(a).is_empty():
					m.append("Scegli tutte le abilità di professione.")
					break
		var limiti: Array = professioni()[professione].get("credito", [0, 99])
		var credito: int = valore("Valore di Credito")
		if credito < int(limiti[0]) or credito > int(limiti[1]):
			m.append("Il Valore di Credito deve stare fra %d e %d." % limiti)
		if spesi(punti_professione) < totale_professione():
			m.append("Restano %d punti di professione." % (totale_professione() - spesi(punti_professione)))
	if spesi(punti_interesse) < totale_interesse():
		m.append("Restano %d punti di interesse personale." % (totale_interesse() - spesi(punti_interesse)))
	if nome.strip_edges().is_empty():
		m.append("Dai un nome all'investigatore.")
	return m


## I dati per Investigatore.crea, con tutte le abilita' diverse dal valore base.
func scheda() -> Dictionary:
	var d: Dictionary = derivati()
	var abilita: Dictionary = {}
	var nomi: Array = []
	for a in punti_professione:
		nomi.append(a)
	for a in punti_interesse:
		if not nomi.has(a):
			nomi.append(a)
	for a in nomi:
		abilita[a] = valore(a)
	if not abilita.has("Valore di Credito"):
		abilita["Valore di Credito"] = valore("Valore di Credito")
	return {"nome": nome.strip_edges(), "professione": professione, "eta": eta,
		"caratteristiche": caratteristiche.duplicate(), "abilita": abilita,
		"pf_max": d["pf"], "pm_max": d["pm"], "san": d["san"], "fortuna": d["fortuna"],
		"movimento": d["movimento"], "bonus_danno": d["bonus_danno"], "struttura": d["struttura"],
		"oggetti": oggetti.duplicate(), "trascorsi": trascorsi.duplicate(), "denaro": _denaro_dopo_spesa(),
		"pedina": pedina, "creato": true}


## Un trascorso a caso dalle tabelle del manuale (1D10 per voce); il
## giocatore poi lo rende suo. "" per i campi senza tabella.
func tira_trascorso(chiave: String) -> String:
	var t: Dictionary = amb.dati.get("trascorsi_tabelle", {})
	var pesca := func(lista: Array) -> String: return "" if lista.is_empty() else str(lista[dadi.d(lista.size()) - 1])
	match chiave:
		"descrizione":
			var agg: Array = t.get("descrizione", [])
			if agg.size() < 2:
				return ""
			var a: String = pesca.call(agg)
			var b: String = pesca.call(agg)
			while b == a:
				b = pesca.call(agg)
			return "%s, %s" % [a, b.to_lower()]
		"persone":
			var chi: String = pesca.call(t.get("persone_chi", []))
			return "" if chi.is_empty() else "%s. %s" % [chi, pesca.call(t.get("persone_perche", []))]
		_:
			return pesca.call(t.get(chiave, []))


func _denaro_dopo_spesa() -> Dictionary:
	var d: Dictionary = denaro()
	if d.has("contanti"):
		d["contanti"] = maxf(float(d["contanti"]) - spesa, 0.0)
	return d


## I contanti che restano per fare acquisti.
func contanti_rimasti() -> float:
	return float(denaro().get("contanti", 0.0)) - spesa


## Compra un oggetto del negozio: falso se i soldi non bastano.
func compra(voce: Dictionary) -> bool:
	var prezzo: float = float(voce.get("prezzo", 0.0))
	if prezzo > contanti_rimasti() + 0.001:
		return false
	spesa += prezzo
	oggetti.append(str(voce.get("nome", "")))
	return true


## Restituisce un oggetto comprato (se e' del negozio, rende i soldi).
func restituisci(nome: String) -> void:
	var i: int = oggetti.find(nome)
	if i < 0:
		return
	oggetti.remove_at(i)
	for voce in amb.dati.get("negozio", []):
		if str(voce["nome"]) == nome:
			spesa = maxf(spesa - float(voce["prezzo"]), 0.0)
			return

