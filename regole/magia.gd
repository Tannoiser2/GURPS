class_name Magia
extends RefCounted
## Incantesimi e tomi, secondo il capitolo 9 del manuale.
## Un incantesimo: {"costo_pm": n, "costo_san": "1D4", "costo_pot": n,
## "minuti": n, "combattimento": bool, "contrastato_pot": bool,
## "effetto": {...} oppure "effetti": [effetti dell'avventura], "testo": ...}


static func puo_lanciare(inv: Investigatore, inc: Dictionary) -> bool:
	if inc.is_empty() or inv.morto:
		return false
	# Si possono spendere Punti Ferita per i Punti Magia che mancano.
	return inv.pm + inv.pf > int(inc.get("costo_pm", 0)) and inv.car("POT") > int(inc.get("costo_pot", 0))


## Paga il costo; la prima volta serve un tiro POT, e se fallisce la magia
## non prende forma (il costo e' pagato lo stesso).
static func lancia(dadi: Dadi, inv: Investigatore, inc: Dictionary, nome: String = "") -> Dictionary:
	var pm: int = int(inc.get("costo_pm", 0))
	var dai_pf: int = maxi(pm - inv.pm, 0)
	inv.pm = maxi(inv.pm - pm, 0)
	if dai_pf > 0:
		inv.pf = maxi(inv.pf - dai_pf, 0)
		if inv.pf == 0:
			inv.svenuto = true
	var san: int = dadi.tira(str(inc.get("costo_san", "0")))["totale"] if str(inc.get("costo_san", "0")) != "0" else 0
	inv.san = maxi(inv.san - san, 0)
	var pot: int = int(inc.get("costo_pot", 0))
	if pot > 0:
		inv.caratteristiche["POT"] = maxi(inv.car("POT") - pot, 1)
	var spesa: Array = []
	if pm > 0:
		spesa.append("%d PM%s" % [pm, " (%d dai Punti Ferita)" % dai_pf if dai_pf > 0 else ""])
	if san > 0:
		spesa.append("%d Sanità" % san)
	if pot > 0:
		spesa.append("%d POT" % pot)
	var esito := {"riuscito": true, "spesa": ", ".join(spesa) if not spesa.is_empty() else "nessun costo", "san": san}
	var chiave: String = nome if not nome.is_empty() else str(inc.get("nome", ""))
	if not inv.incantesimi_provati.has(chiave):
		inv.incantesimi_provati.append(chiave)
		var t: Dictionary = dadi.d100()
		if t["valore"] > inv.car("POT"):
			esito["riuscito"] = false
			esito["testo"] = "È la prima volta che %s prova questo incantesimo: le parole si inceppano e la magia non prende forma (POT %d su %d)." % [inv.nome, t["valore"], inv.car("POT")]
	return esito


## Dopo aver vinto un confronto di POT con un incantesimo: 1D100 sopra il
## POT (o 96+) lo alza di 1D10.
static func forse_aumenta_pot(dadi: Dadi, inv: Investigatore) -> int:
	var t: int = dadi.d(100)
	if t > inv.car("POT") or t >= 96:
		var piu: int = dadi.d(10)
		inv.caratteristiche["POT"] = inv.car("POT") + piu
		return piu
	return 0


## Prima lettura di un tomo: tiro di lingua (Normale, Arduo per i
## manoscritti, Estremo per i piu' rovinati); +MCI Miti; Sanita' solo per
## chi e' gia' credente.
static func prima_lettura(dadi: Dadi, inv: Investigatore, tomo: Dictionary) -> Dictionary:
	var lingua: String = str(tomo.get("lingua", "Lingua Madre"))
	var livelli := {"normale": Prove.NORMALE, "arduo": Prove.ARDUO, "estremo": Prove.ESTREMO}
	var r: Dictionary = Prove.tiro_abilita(dadi, inv.valore(lingua), livelli.get(str(tomo.get("difficolta", "normale")), Prove.NORMALE))
	var esito := {"riuscito": r["riuscito"], "tiro": r, "miti": 0, "san": 0}
	if not r["riuscito"]:
		return esito
	esito["miti"] = int(tomo.get("mci", 1))
	inv.abilita["Miti di Cthulhu"] = inv.valore("Miti di Cthulhu") + esito["miti"]
	if inv.credente:
		esito["san"] = mini(dadi.tira(str(tomo.get("san", "1D4")))["totale"], inv.san)
		inv.san -= esito["san"]
	return esito


## Studio completo: +MCC se il Valore Miti del tomo supera i Miti del
## lettore, altrimenti solo +MCI.
static func studio_completo(dadi: Dadi, inv: Investigatore, tomo: Dictionary) -> Dictionary:
	var piu: int = int(tomo.get("mcc", 2)) if int(tomo.get("valore_miti", 0)) > inv.valore("Miti di Cthulhu") else int(tomo.get("mci", 1))
	inv.abilita["Miti di Cthulhu"] = inv.valore("Miti di Cthulhu") + piu
	var san: int = 0
	if inv.credente:
		san = mini(dadi.tira(str(tomo.get("san", "1D4")))["totale"], inv.san)
		inv.san -= san
	return {"miti": piu, "san": san}
