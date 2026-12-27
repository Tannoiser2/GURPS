class_name Combattimento
extends RefCounted
## Combattimento: ordine di DES, mischia, armi da fuoco, manovre, ferite.

const CONTRATTACCO := "contrattacco"
const SCHIVATA := "schivata"
const NESSUNA := "nessuna"


## Ordine di azione: DES decrescente; un'arma da fuoco pronta da' +50.
## Ogni voce e' {"chi": Investigatore, "arma_pronta": bool}.
static func ordine(partecipanti: Array) -> Array:
	if Prove.gurps():
		return _ordine_gurps(partecipanti)
	var elenco: Array = []
	for i in range(partecipanti.size()):
		var p: Dictionary = partecipanti[i]
		var chi: Investigatore = p["chi"]
		var des: int = chi.car("DES") + (50 if p.get("arma_pronta", false) else 0)
		elenco.append({"chi": chi, "des": des, "posto": i})
	elenco.sort_custom(func(a, b): return a["des"] > b["des"] or (a["des"] == b["des"] and a["posto"] < b["posto"]))
	return elenco


## Danno di un colpo. Con successo Estremo: arma contundente = massimo
## dell'arma e del Bonus al Danno; arma che trafigge = lo stesso, piu' un
## altro tiro dei dadi dell'arma.
static func danno(dadi: Dadi, formula: String, bonus_danno: String, estremo: bool, trafigge: bool) -> int:
	var totale: int = 0
	if estremo:
		totale = Dadi.massimo(formula) + Dadi.massimo(bonus_danno)
		if trafigge:
			totale += dadi.tira(formula)["totale"]
	else:
		totale = dadi.tira(formula)["totale"] + dadi.tira(bonus_danno)["totale"]
	return maxi(totale, 0)


## Attacco in mischia. Il difensore sceglie CONTRATTACCO o SCHIVATA.
## Schivata: l'attaccante deve superare il grado del difensore (pari = evitato).
## Contrattacco: il difensore deve superare l'attaccante (pari = colpito).
static func attacco_mischia(dadi: Dadi, attaccante: Investigatore, difensore: Investigatore, arma: Dictionary, risposta: String = SCHIVATA, opzioni: Dictionary = {}) -> Dictionary:
	if Prove.gurps():
		return _mischia_gurps(dadi, attaccante, difensore, arma, risposta, opzioni)
	var bonus: int = opzioni.get("bonus", 0)
	var penalita: int = opzioni.get("penalita", 0)
	# Svantaggio numerico: chi ha gia' risposto in questo round e' piu' esposto.
	var svantaggio: bool = difensore.risposte_round >= 1
	if svantaggio:
		bonus += 1
	if not difensore.puo_agire():
		risposta = NESSUNA
	var abilita_attacco: String = arma.get("abilita", "Combattere (Rissa)")
	var att: Dictionary = Prove.tiro_abilita(dadi, attaccante.valore(abilita_attacco), Prove.NORMALE, bonus, penalita)
	var dif: Dictionary = {}
	var grado_att: int = att["livello"] if att["riuscito"] else Prove.FALLIMENTO
	var grado_dif: int = Prove.FALLIMENTO
	if risposta == SCHIVATA:
		dif = Prove.tiro_abilita(dadi, difensore.valore("Schivare"), Prove.NORMALE, 0, opzioni.get("penalita_difensore", 0))
		grado_dif = dif["livello"] if dif["riuscito"] else Prove.FALLIMENTO
	elif risposta == CONTRATTACCO:
		var arma_dif: Dictionary = opzioni.get("arma_difensore", {})
		dif = Prove.tiro_abilita(dadi, difensore.valore(arma_dif.get("abilita", "Combattere (Rissa)")), Prove.NORMALE, 0, opzioni.get("penalita_difensore", 0))
		grado_dif = dif["livello"] if dif["riuscito"] else Prove.FALLIMENTO
	if risposta != NESSUNA:
		difensore.risposte_round += 1
	var esito := {
		"attacco": att, "difesa": dif, "risposta": risposta,
		"svantaggio_numerico": svantaggio, "esito": "mancato",
		"danno": 0, "danno_al_attaccante": 0, "estremo": false,
		"ferite": {}, "ferite_attaccante": {},
	}
	var colpisce: bool = false
	if grado_att > Prove.FALLIMENTO:
		if risposta == SCHIVATA:
			colpisce = grado_att > grado_dif
		else:
			colpisce = grado_att >= grado_dif
	if colpisce:
		var estremo: bool = grado_att >= Prove.ESTREMO
		var d: int = danno(dadi, arma.get("danno", "1D3"), attaccante.bonus_danno, estremo and opzioni.get("danno_estremo", true), arma.get("trafigge", false))
		esito["esito"] = "colpito"
		esito["estremo"] = estremo
		d = Difese.riduci(difensore, arma, d)
		esito["ferite"] = applica_danno(dadi, difensore, d, opzioni.get("ignora_armatura", false))
		esito["danno"] = esito["ferite"]["danno"]
	elif risposta == SCHIVATA and grado_att > Prove.FALLIMENTO:
		esito["esito"] = "evitato"
	elif risposta == CONTRATTACCO and grado_dif > Prove.FALLIMENTO and grado_dif > grado_att:
		# Il contrattacco infligge al massimo un danno normale.
		var arma_c: Dictionary = opzioni.get("arma_difensore", {})
		var dc: int = danno(dadi, arma_c.get("danno", "1D3"), difensore.bonus_danno, false, false)
		esito["esito"] = "contrattacco"
		esito["danno_al_attaccante"] = dc
		dc = Difese.riduci(attaccante, arma_c, dc)
		esito["ferite_attaccante"] = applica_danno(dadi, attaccante, dc)
	return esito


## Manovra di combattimento (disarmare, atterrare, afferrare). Chi ha
## Struttura minore prende un dado penalita' per punto di differenza, fino
## a due; con tre o piu' punti di differenza la manovra e' inefficace.
static func manovra(dadi: Dadi, attaccante: Investigatore, difensore: Investigatore, risposta: String = SCHIVATA, opzioni: Dictionary = {}) -> Dictionary:
	if Prove.gurps():
		# Afferrare, atterrare, disarmare: confronto rapido di Lotta (o Rissa)
		# contro la difesa (B370).
		var lotta: int = maxi(attaccante.valore("Lotta"), attaccante.valore("Rissa"))
		var difesa: int = difensore.valore("Schivare") if risposta == SCHIVATA else maxi(difensore.valore("Lotta"), difensore.car("DX"))
		var c: Dictionary = Prove.contrastato(dadi, lotta, difesa if risposta != NESSUNA and difensore.puo_agire() else 0)
		var ok: bool = c["vincitore"] == "a" and c["a"]["riuscito"]
		return {"esito": "riuscita" if ok else "fallita", "riuscita": ok, "attacco": c["a"], "difesa": c["b"], "differenza_struttura": 0, "penalita": 0}
	var differenza: int = difensore.struttura - attaccante.struttura
	if differenza >= 3:
		return {"esito": "inefficace", "riuscita": false, "differenza_struttura": differenza}
	var penalita: int = clampi(differenza, 0, 2) + opzioni.get("penalita", 0)
	var bonus: int = opzioni.get("bonus", 0)
	if difensore.risposte_round >= 1:
		bonus += 1
	var att: Dictionary = Prove.tiro_abilita(dadi, attaccante.valore("Combattere (Rissa)"), Prove.NORMALE, bonus, penalita)
	var abilita_dif: String = "Schivare" if risposta == SCHIVATA else "Combattere (Rissa)"
	var dif: Dictionary = {}
	var grado_dif: int = Prove.FALLIMENTO
	if risposta != NESSUNA and difensore.puo_agire():
		dif = Prove.tiro_abilita(dadi, difensore.valore(abilita_dif))
		grado_dif = dif["livello"] if dif["riuscito"] else Prove.FALLIMENTO
		difensore.risposte_round += 1
	var grado_att: int = att["livello"] if att["riuscito"] else Prove.FALLIMENTO
	var riuscita: bool = false
	if grado_att > Prove.FALLIMENTO:
		riuscita = grado_att > grado_dif if risposta == SCHIVATA else grado_att >= grado_dif
	return {"esito": "riuscita" if riuscita else "fallita", "riuscita": riuscita, "attacco": att, "difesa": dif, "differenza_struttura": differenza, "penalita": penalita}


## Chi viene preso di mira da un'arma da fuoco puo' cercare copertura con
## Schivare: se riesce, i colpi contro di lui hanno un dado penalita'.
## In ogni caso rinuncia al suo prossimo attacco.
static func cerca_copertura(dadi: Dadi, bersaglio: Investigatore) -> Dictionary:
	# GURPS: buttarsi a terra o dietro un riparo e' una schivata (B377).
	var r: Dictionary = Prove.tiro_abilita(dadi, bersaglio.valore("Schivare"))
	bersaglio.in_copertura = r["riuscito"]
	bersaglio.salta_prossimo_attacco = true
	return r


## Colpi di arma da fuoco. Due o tre colpi nello stesso round: un dado
## penalita' ciascuno. Gittata ravvicinata: un dado bonus.
static func spara(dadi: Dadi, tiratore: Investigatore, bersaglio: Investigatore, arma: Dictionary, opzioni: Dictionary = {}) -> Dictionary:
	if Prove.gurps():
		return _spara_gurps(dadi, tiratore, bersaglio, arma, opzioni)
	var colpi: int = clampi(opzioni.get("colpi", 1), 1, int(arma.get("colpi_round", 1)))
	var ravvicinata: bool = opzioni.get("ravvicinata", false)
	var bonus: int = opzioni.get("bonus", 0) + (1 if ravvicinata else 0)
	var penalita: int = opzioni.get("penalita", 0) + (1 if colpi > 1 else 0) + (1 if bersaglio.in_copertura else 0)
	var formula: String = arma.get("danno", "1D10")
	if ravvicinata and arma.has("danno_ravvicinato"):
		formula = arma["danno_ravvicinato"]
	var esiti: Array = []
	var totale: int = 0
	for i in range(colpi):
		if bersaglio.morto:
			break
		var r: Dictionary = Prove.tiro_abilita(dadi, tiratore.valore(arma.get("abilita", "Armi da Fuoco (Pistola)")), Prove.NORMALE, bonus, penalita)
		var colpo := {"tiro": r, "colpito": r["riuscito"], "danno": 0, "estremo": false, "ferite": {}}
		if r["riuscito"]:
			var estremo: bool = r["livello"] >= Prove.ESTREMO
			# Le armi da fuoco non aggiungono il Bonus al Danno.
			var d: int = danno(dadi, formula, "0", estremo, arma.get("trafigge", true))
			colpo["estremo"] = estremo
			d = Difese.riduci(bersaglio, arma.merged({"mischia": false}), d)
			colpo["ferite"] = applica_danno(dadi, bersaglio, d, opzioni.get("ignora_armatura", false))
			colpo["danno"] = colpo["ferite"]["danno"]
			totale += colpo["danno"]
		esiti.append(colpo)
	return {"colpi": esiti, "danno_totale": totale}


## Gittata ravvicinata in metri: 30 cm per ogni punto di un quinto della DES.
static func gittata_ravvicinata(tiratore: Investigatore) -> float:
	return (tiratore.car("DES") / 5) * 0.3


## Toglie i Punti Ferita e applica Ferita Grave, svenimento, Morente e morte.
static func applica_danno(dadi: Dadi, inv: Investigatore, punti: int, ignora_armatura: bool = false, tipo: String = "cr") -> Dictionary:
	if Prove.gurps():
		return _ferita_gurps(dadi, inv, punti, ignora_armatura, tipo)
	# L'armatura toglie i suoi punti da ogni colpo, salvo colpi mirati ai punti deboli.
	var lordo: int = punti
	if not ignora_armatura:
		var bloccati: int = mini(punti, inv.armatura)
		punti -= bloccati
		if inv.has_meta("corazza_logora"):
			inv.armatura -= bloccati
	var esito := {"lordo": lordo, "danno": punti, "ferita_grave": false, "tiro_cos": {}, "svenuto": false, "morente": false, "morto": false}
	if punti <= 0 or inv.morto:
		return esito
	# Una ferita nuova si puo' di nuovo medicare con il Primo Soccorso.
	inv.cure.erase("primo_soccorso")
	if inv.has_meta("non_sviene"):
		# Non sviene e non agonizza: resta in piedi finche' i Punti Ferita
		# non arrivano a zero, e allora e' distrutto.
		inv.pf = maxi(inv.pf - punti, 0)
		if inv.pf == 0:
			inv.morto = true
			esito["morto"] = true
		return esito
	# Un colpo pari o superiore ai Punti Ferita massimi uccide all'istante.
	if punti >= inv.pf_max:
		inv.pf = 0
		inv.morto = true
		esito["morto"] = true
		return esito
	inv.pf = maxi(inv.pf - punti, 0)
	if punti * 2 >= inv.pf_max:
		inv.ferita_grave = true
		esito["ferita_grave"] = true
		var cos: Dictionary = Prove.tiro_abilita(dadi, inv.car("COS"))
		esito["tiro_cos"] = cos
		if not cos["riuscito"]:
			inv.svenuto = true
	if inv.pf == 0:
		inv.svenuto = true
		# A zero si rischia la morte solo con una Ferita Grave.
		if inv.ferita_grave:
			inv.morente = true
	esito["svenuto"] = inv.svenuto
	esito["morente"] = inv.morente
	return esito


## Chi e' Morente tira COS alla fine di ogni round: se fallisce, muore.
static func tiro_morente(dadi: Dadi, inv: Investigatore) -> Dictionary:
	if Prove.gurps():
		# GURPS: non si "muore dissanguati" a ogni round; sotto zero si tira
		# per restare coscienti (B419).
		var cosciente: bool = GurpsCombattimento.resta_cosciente(dadi, inv)
		return {"riuscito": cosciente}
	var r: Dictionary = Prove.tiro_abilita(dadi, inv.car("COS"))
	if inv.morente and not r["riuscito"]:
		inv.morto = true
		inv.morente = false
	return r


## Primo Soccorso: guarisce 1 Punto Ferita, fa rinvenire, stabilizza un Morente.
static func primo_soccorso(dadi: Dadi, soccorritore: Investigatore, paziente: Investigatore) -> Dictionary:
	if Prove.gurps():
		# Pronto soccorso (B424): ferma l'emorragia e rende 1d-3 PF (almeno 1),
		# una volta per ferita.
		var r: Dictionary = Prove.tiro_abilita(dadi, soccorritore.valore("Pronto soccorso"))
		if r["riuscito"] and not paziente.morto and not paziente.cure.has("primo_soccorso"):
			paziente.pf = mini(paziente.pf + maxi(dadi.d(6) - 3, 1), paziente.pf_max)
			paziente.cure["primo_soccorso"] = true
			if paziente.pf > 0:
				paziente.svenuto = false
				paziente.stordito = false
		return r
	var r: Dictionary = Prove.tiro_abilita(dadi, soccorritore.valore("Primo Soccorso"))
	if r["riuscito"] and not paziente.morto:
		if paziente.morente:
			paziente.morente = false
		paziente.pf = mini(paziente.pf + 1, paziente.pf_max)
		paziente.svenuto = false
		soccorritore.spunta("Primo Soccorso")
	return r


# --- GURPS 4a ed. -----------------------------------------------------------

## Ordine d'azione GURPS (B363): Velocita' di base, poi DX.
static func _ordine_gurps(partecipanti: Array) -> Array:
	var elenco: Array = []
	for i in range(partecipanti.size()):
		var chi: Investigatore = partecipanti[i]["chi"]
		var velocita: float = (chi.car("HT") + chi.car("DX")) / 4.0
		elenco.append({"chi": chi, "des": velocita * 100 + chi.car("DX"), "posto": i})
	elenco.sort_custom(func(a, b): return a["des"] > b["des"] or (a["des"] == b["des"] and a["posto"] < b["posto"]))
	return elenco


## Il livello di attacco: l'abilita' dell'arma; se non c'e' sulla scheda e
## non ha predefinito, la migliore tra Rissa e DX-4 (per le creature).
static func _livello_arma(chi: Investigatore, arma: Dictionary, predefinita: String) -> int:
	var v: int = chi.valore(str(arma.get("abilita", predefinita)))
	if v <= 0:
		v = maxi(chi.valore("Rissa"), chi.car("DX") - 4)
	return v


## Il danno di un'arma GURPS: "sw+2", "thr", "2d+1"; la ST di chi colpisce.
static func _danno_gurps(dadi: Dadi, chi: Investigatore, arma: Dictionary) -> int:
	return maxi(dadi.tira(_formula_gurps(chi, arma))["totale"], 0)


## La formula in dadi: "sw+2" con la ST di chi colpisce.
static func _formula_gurps(chi: Investigatore, arma: Dictionary) -> String:
	var formula: String = str(arma.get("danno", "thr-1"))
	var st: int = chi.car("ST")
	var riga: Array = GurpsPersonaggio.DANNO_BASE[clampi(st, 1, 30)]
	var f: String = formula.strip_edges().to_lower().replace(" ", "")
	for codice in [["thr", 0], ["sw", 1]]:
		if f.begins_with(codice[0]):
			var base: Array = riga[codice[1]]
			var resto: String = f.substr(codice[0].length())
			f = "%dd%+d" % [base[0], base[1] + (int(resto) if not resto.is_empty() else 0)]
			break
	return f


## La difesa attiva: schivata, oppure parata con l'arma in mano.
static func _difesa_gurps(difensore: Investigatore, risposta: String, opzioni: Dictionary, a_distanza: bool) -> Dictionary:
	if risposta == NESSUNA or not difensore.puo_agire():
		return {"tipo": "nessuna", "valore": 0}
	var tipo: String = "schivata"
	var valore: int = difensore.valore("Schivare")
	if risposta == CONTRATTACCO and not a_distanza:
		var arma_dif: Dictionary = opzioni.get("arma_difensore", {})
		var abilita: int = _livello_arma(difensore, arma_dif, "Rissa")
		var parata: int = 3 + abilita / 2 - 4 * difensore.risposte_round + difensore.effetto("difesa") + difensore.effetto("parata")
		if parata > valore:
			tipo = "parata"
			valore = parata
	valore += int(difensore.magie.get("difesa", 0)) + (int(difensore.magie.get("schivata", 0)) if tipo == "schivata" else 0) - int(difensore.magie.get("malus", 0)) / 2
	valore -= 4 if difensore.stordito else 0
	valore -= 3 if difensore.a_terra else 0
	valore -= int(opzioni.get("penalita_difensore", 0)) * Prove.DADO_GURPS
	if difensore.pf < difensore.pf_max / 3.0 and tipo == "schivata":
		valore = int(ceil(valore / 2.0))
	return {"tipo": tipo, "valore": maxi(valore, 0)}


## Attacco in mischia GURPS: tiro sull'abilita'; se riesce, il difensore
## tenta la difesa attiva (un colpo critico non si difende); il danno passa
## la RD, si moltiplica per il tipo e diventa ferita.
static func _mischia_gurps(dadi: Dadi, attaccante: Investigatore, difensore: Investigatore, arma: Dictionary, risposta: String, opzioni: Dictionary) -> Dictionary:
	var mod: int = (int(opzioni.get("bonus", 0)) - int(opzioni.get("penalita", 0))) * Prove.DADO_GURPS - attaccante.shock + _magie_attacco(attaccante, difensore)
	if attaccante.a_terra:
		mod -= 4
	var livello: int = _livello_arma(attaccante, arma, "Rissa")
	var att: Dictionary = GurpsTiri.prova(dadi, livello, mod)
	attaccante.shock = 0
	var esito := {"attacco": _come_prova(att), "difesa": {}, "risposta": risposta, "svantaggio_numerico": false, "esito": "mancato",
		"danno": 0, "danno_al_attaccante": 0, "estremo": att["livello"] == GurpsTiri.CRITICO, "ferite": {}, "ferite_attaccante": {}}
	if not att["riuscito"]:
		return esito
	if att["livello"] != GurpsTiri.CRITICO:
		var d: Dictionary = _difesa_gurps(difensore, risposta, opzioni, false)
		if d["tipo"] != "nessuna":
			difensore.risposte_round += 1
			var r: Dictionary = GurpsTiri.prova(dadi, d["valore"])
			esito["difesa"] = _come_prova(r).merged({"tipo": d["tipo"]})
			if r["riuscito"]:
				esito["esito"] = "evitato"
				return esito
	var punti: int = Difese.riduci(difensore, arma.merged({"danno": _formula_gurps(attaccante, arma)}, true), _danno_gurps(dadi, attaccante, arma))
	esito["esito"] = "colpito"
	esito["ferite"] = _ferita_gurps(dadi, difensore, punti, opzioni.get("ignora_armatura", false), str(arma.get("tipo", "cr")))
	esito["danno"] = esito["ferite"]["danno"]
	return esito


## Armi da fuoco GURPS: un tiro per la raffica (bonus per il numero di
## colpi), colpi in piu' per ogni multiplo del rinculo nel margine (B373);
## il bersaglio puo' solo schivare, e ogni punto di margine della schivata
## toglie un colpo.
static func _spara_gurps(dadi: Dadi, tiratore: Investigatore, bersaglio: Investigatore, arma: Dictionary, opzioni: Dictionary) -> Dictionary:
	var colpi: int = clampi(int(opzioni.get("colpi", 1)), 1, maxi(int(arma.get("colpi_round", 1)), 1))
	var mod: int = (int(opzioni.get("bonus", 0)) - int(opzioni.get("penalita", 0))) * Prove.DADO_GURPS - tiratore.shock + _magie_attacco(tiratore, bersaglio)
	mod += bonus_raffica(colpi)
	mod -= 2 if bersaglio.in_copertura else 0
	var livello: int = _livello_arma(tiratore, arma, "Armi da fuoco (Pistola)")
	var att: Dictionary = GurpsTiri.prova(dadi, livello, mod)
	tiratore.shock = 0
	var esiti: Array = []
	var totale: int = 0
	var a_segno: int = 0
	if att["riuscito"]:
		var rinculo: int = maxi(int(arma.get("rinculo", 2)), 1)
		a_segno = mini(1 + maxi(int(att["margine"]), 0) / rinculo, colpi)
		if att["livello"] != GurpsTiri.CRITICO and bersaglio.puo_agire() and not opzioni.get("senza_difesa", false):
			var d: Dictionary = _difesa_gurps(bersaglio, SCHIVATA, {}, true)
			var r: Dictionary = GurpsTiri.prova(dadi, d["valore"])
			if r["riuscito"]:
				a_segno = maxi(a_segno - 1 - int(r["margine"]), 0)
	for i in range(colpi):
		var colpo := {"tiro": _come_prova(att), "colpito": i < a_segno, "danno": 0, "estremo": att["livello"] == GurpsTiri.CRITICO, "ferite": {}}
		if i < a_segno and not bersaglio.morto:
			var punti: int = Difese.riduci(bersaglio, arma.merged({"mischia": false, "danno": _formula_gurps(tiratore, arma)}, true), _danno_gurps(dadi, tiratore, arma))
			colpo["ferite"] = _ferita_gurps(dadi, bersaglio, punti, opzioni.get("ignora_armatura", false), str(arma.get("tipo", "pi")))
			colpo["danno"] = colpo["ferite"]["danno"]
			totale += colpo["danno"]
		esiti.append(colpo)
	return {"colpi": esiti, "danno_totale": totale}


## Danno GURPS: la RD toglie i suoi punti, il resto si moltiplica per il
## tipo (taglio x1,5, impalante x2...) e diventa ferita.
static func _ferita_gurps(dadi: Dadi, inv: Investigatore, punti: int, ignora_armatura: bool, tipo: String) -> Dictionary:
	var rd: int = 0 if ignora_armatura else inv.armatura + int(inv.magie.get("rd", 0))
	var passa: int = maxi(punti - rd, 0)
	var ferita: int = 0
	if passa > 0:
		ferita = maxi(1, int(floor(passa * float(GurpsCombattimento.MOLTIPLICATORE.get(tipo, 1.0)))))
	var esito := {"lordo": punti, "danno": ferita, "ferita_grave": false, "tiro_cos": {}, "svenuto": false, "morente": false, "morto": false, "eventi": []}
	if ferita <= 0 or inv.morto:
		return esito
	inv.cure.erase("primo_soccorso")
	var eventi: Array = GurpsCombattimento.ferisci(dadi, inv, ferita)
	esito["eventi"] = eventi
	esito["ferita_grave"] = eventi.has("ferita_grave")
	if esito["ferita_grave"]:
		inv.ferita_grave = true
	esito["svenuto"] = inv.svenuto
	esito["morto"] = inv.morto
	return esito


## Il bonus per tanti colpi in un turno (B373).
static func bonus_raffica(colpi: int) -> int:
	if colpi < 5:
		return 0
	if colpi < 17:
		return (colpi - 1) / 4
	return 4 if colpi < 25 else 5


## Quanto pesano sul tiro per colpire la magia e i tratti: malus addosso a
## chi attacca, bersaglio invisibile. Chi attacca smette di essere invisibile.
static func _magie_attacco(attaccante: Investigatore, bersaglio: Investigatore) -> int:
	attaccante.magie.erase("invisibile")
	# Chi e' riluttante a uccidere esita davanti alle persone (non ai mostri).
	var esita: int = attaccante.effetto("attacco_persone") if bersaglio.has_meta("persona") else 0
	return esita + attaccante.effetto("attacco") - int(attaccante.magie.get("malus", 0)) - (6 if bersaglio.magie.has("invisibile") else 0)


## Una prova GURPS nella forma che il resto del gioco si aspetta.
static func _come_prova(r: Dictionary) -> Dictionary:
	return {"tiro": r["tiro"], "valore": r["effettiva"], "soglia": r["effettiva"], "riuscito": r["riuscito"],
		"livello": Prove.CRITICO if r["livello"] == GurpsTiri.CRITICO else (Prove.DISASTRO if r["livello"] == GurpsTiri.DISASTRO else (Prove.NORMALE if r["riuscito"] else Prove.FALLIMENTO)),
		"margine": r["margine"]}
