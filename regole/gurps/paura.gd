class_name GurpsPaura
extends RefCounted
## Il Tiro di Paura di GURPS (B360), al posto della Sanita' del Richiamo.
## Si tira sulla Volonta' (al massimo 13). La gravita' viene dalla perdita
## di Sanita' scritta nel modulo ("1/1D6", "1D10/1D100"): piu' e' alta, piu'
## e' grande la penalita'. Se il tiro fallisce, 3d6 piu' il margine di
## fallimento sulla Tabella della Paura, qui in forma ridotta.

## La penalita' per una perdita di Sanita' massima: 1-3 nulla, 4-6 -1,
## 7-10 -2, 11-20 -4, 21-50 -6, oltre -8.
static func penalita(formula: String) -> int:
	# Un modulo GURPS puo' scrivere direttamente il modificatore ("-3").
	if formula.strip_edges().is_valid_int():
		return int(formula)
	var parti: PackedStringArray = formula.split("/")
	var massimo: int = Dadi.massimo(parti[parti.size() - 1])
	if massimo <= 3:
		return 0
	if massimo <= 6:
		return -1
	if massimo <= 10:
		return -2
	if massimo <= 20:
		return -4
	if massimo <= 50:
		return -6
	return -8


## Il tiro e i suoi effetti. Restituisce {tiro, volonta, modificatore,
## riuscito, margine, gravita, esito, pa, minuti, stordito, svenuto, tic}.
static func tiro(dadi: Dadi, inv: Investigatore, formula: String) -> Dictionary:
	var volonta: int = mini(inv.car("Vol") if inv.car("Vol") > 0 else inv.car("IQ"), 13)
	var mod: int = penalita(formula) + inv.effetto("paura")
	var r: Dictionary = GurpsTiri.prova(dadi, volonta, mod)
	var primo: int = r["tiro"]
	var fortunato: bool = not r["riuscito"] and inv.fortuna_pronta()
	r = inv.ritira_con_fortuna(dadi, r, volonta, mod)
	var e: Dictionary = {"tiro": r["tiro"], "volonta": volonta, "modificatore": mod, "riuscito": r["riuscito"], "margine": r["margine"],
		"gravita": 0, "esito": "", "pa": 0, "minuti": 0, "stordito": false, "svenuto": false, "tic": false}
	if r["riuscito"]:
		e["esito"] = "mantiene il sangue freddo" if not fortunato else "mantiene il sangue freddo grazie alla Fortuna (il primo tiro era %d)" % primo
		return e
	# Tabella della Paura: 3d6 + margine di fallimento.
	var g: int = GurpsTiri.tre_d6(dadi) + maxi(-int(r["margine"]), 0)
	e["gravita"] = g
	if g <= 9:
		e["esito"] = "resta paralizzato per qualche istante"
		e["stordito"] = true
	elif g <= 13:
		e["esito"] = "trema, il cuore in gola: perde 1 PA"
		e["pa"] = 1
		e["stordito"] = true
	elif g <= 16:
		e["pa"] = dadi.d(6)
		e["esito"] = "e' scosso fin nel profondo: perde %d PA" % e["pa"]
		e["stordito"] = true
	elif g <= 19:
		e["minuti"] = dadi.d(6)
		e["esito"] = "sviene per %d minuti" % e["minuti"]
		e["svenuto"] = true
	else:
		e["minuti"] = dadi.d(6) + dadi.d(6) + dadi.d(6) + dadi.d(6)
		e["esito"] = "sviene per %d minuti e se ne porta dietro un segno: un nuovo tic" % e["minuti"]
		e["svenuto"] = true
		e["tic"] = true
	return e
