class_name Combattimento
extends RefCounted
## Combattimento: ordine di DES, mischia, armi da fuoco, manovre, ferite.

const CONTRATTACCO := "contrattacco"
const SCHIVATA := "schivata"
const NESSUNA := "nessuna"


## Ordine di azione: DES decrescente; un'arma da fuoco pronta da' +50.
## Ogni voce e' {"chi": Investigatore, "arma_pronta": bool}.
static func ordine(partecipanti: Array) -> Array:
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
		esito["ferite_attaccante"] = applica_danno(dadi, attaccante, dc)
	return esito


## Manovra di combattimento (disarmare, atterrare, afferrare). Chi ha
## Struttura minore prende un dado penalita' per punto di differenza, fino
## a due; con tre o piu' punti di differenza la manovra e' inefficace.
static func manovra(dadi: Dadi, attaccante: Investigatore, difensore: Investigatore, risposta: String = SCHIVATA, opzioni: Dictionary = {}) -> Dictionary:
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
	var r: Dictionary = Prove.tiro_abilita(dadi, bersaglio.valore("Schivare"))
	bersaglio.in_copertura = r["riuscito"]
	bersaglio.salta_prossimo_attacco = true
	return r


## Colpi di arma da fuoco. Due o tre colpi nello stesso round: un dado
## penalita' ciascuno. Gittata ravvicinata: un dado bonus.
static func spara(dadi: Dadi, tiratore: Investigatore, bersaglio: Investigatore, arma: Dictionary, opzioni: Dictionary = {}) -> Dictionary:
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
			colpo["ferite"] = applica_danno(dadi, bersaglio, d, opzioni.get("ignora_armatura", false))
			colpo["danno"] = colpo["ferite"]["danno"]
			totale += colpo["danno"]
		esiti.append(colpo)
	return {"colpi": esiti, "danno_totale": totale}


## Gittata ravvicinata in metri: 30 cm per ogni punto di un quinto della DES.
static func gittata_ravvicinata(tiratore: Investigatore) -> float:
	return (tiratore.car("DES") / 5) * 0.3


## Toglie i Punti Ferita e applica Ferita Grave, svenimento, Morente e morte.
static func applica_danno(dadi: Dadi, inv: Investigatore, punti: int, ignora_armatura: bool = false) -> Dictionary:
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
	var r: Dictionary = Prove.tiro_abilita(dadi, inv.car("COS"))
	if inv.morente and not r["riuscito"]:
		inv.morto = true
		inv.morente = false
	return r


## Primo Soccorso: guarisce 1 Punto Ferita, fa rinvenire, stabilizza un Morente.
static func primo_soccorso(dadi: Dadi, soccorritore: Investigatore, paziente: Investigatore) -> Dictionary:
	var r: Dictionary = Prove.tiro_abilita(dadi, soccorritore.valore("Primo Soccorso"))
	if r["riuscito"] and not paziente.morto:
		if paziente.morente:
			paziente.morente = false
		paziente.pf = mini(paziente.pf + 1, paziente.pf_max)
		paziente.svenuto = false
		soccorritore.spunta("Primo Soccorso")
	return r
