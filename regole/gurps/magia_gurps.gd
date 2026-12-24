class_name GurpsMagia
extends RefCounted
## La magia di GURPS 4a ed. (B234-B253). Ogni incantesimo e' un'abilita'
## Difficile su IQ, con il Talento Magico che si somma al livello. Per
## lanciare: 3d6 sotto il livello, spendendo energia dai Punti Affaticamento
## (o, a fatica, dai Punti Ferita: -1 al tiro per ogni PF bruciato).
## Livello 15+: un punto di energia in meno; 20+: due; e cosi' via.
## Successo critico: non costa nulla. Fallimento: 1 punto. Fallimento
## critico: costo pieno e un contraccolpo.

const PROIETTILE := "Attacco innato (Proiettile)"


## Il Talento Magico (0-3) dai tratti, -1 se non c'e'.
static func talento(inv: Investigatore) -> int:
	return inv.effetto("magia", -1)


static func livello(inv: Investigatore, nome: String) -> int:
	return int(inv.abilita.get(nome, 0))


## Lo sconto sull'energia per chi e' molto bravo (B236).
static func sconto(liv: int) -> int:
	return maxi((liv - 10) / 5, 0)


static func costo(liv: int, energia: int) -> int:
	return maxi(energia - sconto(liv), 0)


## Quanta energia si puo' mettere, dal minimo al massimo che le forze
## permettono; per i proiettili al massimo il Talento Magico.
static func energie(inv: Investigatore, inc: Dictionary, nome: String) -> Array:
	var minimo: int = int(inc.get("costo_pm", 1))
	var massimo: int = int(inc.get("costo_max", minimo))
	var passo: int = maxi(int(inc.get("passo", 1)), 1)
	if inc.get("effetto", {}).get("proiettile", false):
		# Con un'esplosione servono 2 punti per dado: il limite raddoppia.
		massimo = mini(massimo, maxi(talento(inv), 1) * int(inc["effetto"].get("per", 1)))
	var liv: int = livello(inv, nome)
	var elenco: Array = []
	var e: int = minimo
	while e <= maxi(massimo, minimo):
		if costo(liv, e) < inv.pm + inv.pf:
			elenco.append(e)
		e += passo
	return elenco


static func puo_lanciare(inv: Investigatore, inc: Dictionary, nome: String) -> bool:
	return not inc.is_empty() and inv.puo_agire() and livello(inv, nome) > 0 and not energie(inv, inc, nome).is_empty()


## Il tiro e la spesa. Restituisce {riuscito, critico, margine, energia,
## spesa (testo), tiro (per l'interfaccia), testo (se va male)}.
static func lancia(dadi: Dadi, inv: Investigatore, inc: Dictionary, nome: String, energia: int, modificatore: int = 0) -> Dictionary:
	var liv: int = livello(inv, nome)
	var pieno: int = costo(liv, energia)
	var dai_pf: int = maxi(pieno - inv.pm, 0)
	var r: Dictionary = GurpsTiri.prova(dadi, liv, modificatore - dai_pf - inv.shock)
	inv.shock = 0
	var esito := {"riuscito": r["riuscito"], "critico": r["livello"] == GurpsTiri.CRITICO, "margine": r["margine"], "energia": energia,
		"testo": "", "tiro": Combattimento._come_prova(r).merged({"abilita": nome, "chi": inv.nome})}
	var pagato: int = pieno
	if esito["critico"]:
		pagato = 0
	elif r["livello"] == GurpsTiri.FALLIMENTO:
		pagato = mini(1, pieno)
	esito["spesa"] = paga(dadi, inv, pagato)
	if r["livello"] == GurpsTiri.FALLIMENTO:
		esito["testo"] = "Le parole di %s non prendono forma." % inv.nome
	elif r["livello"] == GurpsTiri.DISASTRO:
		esito["testo"] = contraccolpo(dadi, inv)
	return esito


static func paga(dadi: Dadi, inv: Investigatore, punti: int) -> String:
	if punti <= 0:
		return "senza fatica"
	var da_pa: int = mini(punti, inv.pm)
	var da_pf: int = punti - da_pa
	inv.pm -= da_pa
	if da_pf > 0:
		inv.pf -= da_pf
		if inv.pf <= 0:
			GurpsCombattimento.resta_cosciente(dadi, inv)
	return "%d PA%s" % [da_pa, " e %d PF" % da_pf if da_pf > 0 else ""]


## Il contraccolpo di un fallimento critico, in forma ridotta.
static func contraccolpo(dadi: Dadi, inv: Investigatore) -> String:
	var t: int = GurpsTiri.tre_d6(dadi)
	if t <= 6:
		var d: int = dadi.d(6)
		GurpsCombattimento.ferisci(dadi, inv, d)
		return "La magia si rivolta contro %s: %d PF." % [inv.nome, d]
	if t <= 9:
		inv.stordito = true
		return "La magia sfugge di mano e lascia %s stordito." % inv.nome
	if t <= 13:
		return "Un lampo, un boato, un odore di zolfo: e nient'altro. Chiunque sia nei paraggi se n'è accorto."
	inv.pm = maxi(inv.pm - dadi.d(6), 0)
	return "La magia si spegne e porta con sé le forze di %s." % inv.nome


## Chi e' preso di mira resiste: confronto rapido fra il margine del lancio
## e un tiro di Salute o Volonta'. A parita' vince chi si difende (B348).
static func resiste(dadi: Dadi, lancio: Dictionary, bersaglio: Investigatore, con: String) -> Dictionary:
	if lancio["critico"]:
		return {"resiste": false, "tiro": {}}
	var r: Dictionary = GurpsTiri.prova(dadi, bersaglio.car(con))
	return {"resiste": r["riuscito"] and int(r["margine"]) >= int(lancio["margine"]), "tiro": Combattimento._come_prova(r)}


## Quanto vale un effetto graduato ("+1 ogni 2 punti di energia").
static func gradi(eff: Dictionary, energia: int) -> int:
	return maxi(energia / maxi(int(eff.get("per", 1)), 1), 1)


## Danno di un incantesimo: tanti dadi quanti i gradi, piu' il modificatore
## per ciascuno ("1d-1" con 3 di energia -> "3d-3").
static func formula_danno(eff: Dictionary, energia: int) -> String:
	var n: int = gradi(eff, energia)
	var parti: PackedStringArray = str(eff.get("per_energia", "1d")).split("d")
	var piu: int = int(parti[1]) * n if parti.size() > 1 and not parti[1].is_empty() else 0
	return "%dd%s" % [maxi(int(parti[0]), 1) * n, "%+d" % piu if piu != 0 else ""]


## Guarigione: -3 per ogni volta che lo stesso incantesimo e' gia' riuscito
## oggi sulla stessa persona (B248).
static func malus_cura(paziente: Investigatore, nome: String, giorno: int) -> int:
	var v: Dictionary = paziente.cure.get("magia_" + nome, {})
	return -3 * int(v.get("volte", 0)) if int(v.get("giorno", -1)) == giorno else 0


static func cura(paziente: Investigatore, nome: String, eff: Dictionary, energia: int, giorno: int) -> int:
	var prima: int = paziente.pf
	paziente.pf = mini(paziente.pf + int(eff.get("pf", 1)) * energia, paziente.pf_max)
	var v: Dictionary = paziente.cure.get("magia_" + nome, {})
	var volte: int = int(v.get("volte", 0)) if int(v.get("giorno", -1)) == giorno else 0
	paziente.cure["magia_" + nome] = {"giorno": giorno, "volte": volte + 1}
	if paziente.pf > 0 and prima <= 0:
		paziente.svenuto = false
	return paziente.pf - prima


## Che cosa fa, in poche parole, con quell'energia: per i bottoni.
static func in_breve(inc: Dictionary, energia: int) -> String:
	var eff: Dictionary = inc.get("effetto", {})
	match str(eff.get("tipo", "")):
		"danno":
			return "%s danni" % formula_danno(eff, energia)
		"cura":
			return "+%d PF" % (int(eff.get("pf", 1)) * energia)
		"scudo":
			return "+%d a schivata e parata" % gradi(eff, energia)
		"schivata":
			return "+%d alla schivata" % int(eff.get("difesa", gradi(eff, energia)))
		"armatura":
			return "+%d RD" % gradi(eff, energia)
	return ""
