class_name GurpsCombattimento
extends RefCounted
## Il combattimento di GURPS 4a ed. (Lite e Basic Set): attacco, difesa
## attiva, danno e resistenza, ferite, shock, ferite gravi, svenimento e
## tiri contro la morte. Tradotto da GURPS-legacy (combat.py) e controllato
## sulle regole: un colpo critico non si puo' difendere; il danno che passa
## la RD si moltiplica per il tipo; chi va sotto 0 PF tira per restare
## cosciente; a -1xPF, -2xPF... tira contro la morte; a -5xPF muore.

## Moltiplicatore delle ferite per il tipo di danno (B379), al torso.
const MOLTIPLICATORE := {"cr": 1.0, "cut": 1.5, "imp": 2.0, "pi-": 0.5, "pi": 1.0, "pi+": 1.5, "pi++": 2.0, "burn": 1.0, "tox": 1.0, "fat": 1.0}

## Penalita' per la distanza in iarde (B550).
const GITTATA := [[2, 0], [3, -1], [5, -2], [7, -3], [10, -4], [15, -5], [20, -6], [30, -7], [50, -8], [70, -9], [100, -10],
	[150, -11], [200, -12], [300, -13], [500, -14], [700, -15], [1000, -16]]


static func penalita_distanza(iarde: float) -> int:
	if iarde <= 2:
		return 0
	for riga in GITTATA:
		if iarde <= riga[0]:
			return riga[1]
	return -17


## Il livello d'attacco effettivo. opzioni: manovra ("normale",
## "attacco_totale", "muovi_e_attacca"), distanza (iarde), mira (turni),
## precisione (Acc dell'arma), a_distanza (bool), modificatore.
static func livello_attacco(abilita: int, attaccante: GurpsPersonaggio, opzioni: Dictionary = {}) -> int:
	var livello: int = abilita + int(opzioni.get("modificatore", 0))
	var a_distanza: bool = bool(opzioni.get("a_distanza", false))
	match str(opzioni.get("manovra", "normale")):
		"attacco_totale":
			# Attacco totale "determinato": +4 in mischia, +1 a distanza (B365).
			livello += 1 if a_distanza else 4
		"muovi_e_attacca":
			# -4, e in mischia non oltre 9 (B365); a distanza -2 o l'Ingombro.
			livello = mini(livello - 4, 9) if not a_distanza else livello - 2
	if a_distanza:
		if int(opzioni.get("mira", 0)) > 0:
			livello += int(opzioni.get("precisione", 0)) + mini(int(opzioni.get("mira", 0)) - 1, 2)
		livello += penalita_distanza(float(opzioni.get("distanza", 0)))
	livello -= attaccante.shock
	if attaccante.a_terra:
		livello -= 4 if not a_distanza else 2
	return livello


## Il valore di una difesa attiva. tipo: "schivata", "parata" (abilita'
## dell'arma), "blocco" (abilita' dello scudo, piu' bonus di difesa).
## opzioni: ritirata, difesa_totale, parate_precedenti, a_distanza, bonus_difesa.
static func valore_difesa(difensore: GurpsPersonaggio, tipo: String, abilita: int = 0, opzioni: Dictionary = {}) -> int:
	var v: int
	match tipo:
		"parata":
			if opzioni.get("a_distanza", false):
				return 0   # i proiettili non si parano (salvo armi da lancio, B376)
			v = 3 + abilita / 2 - 4 * int(opzioni.get("parate_precedenti", 0))
		"blocco":
			v = 3 + abilita / 2
		_:
			v = difensore.schivata()
	v += int(opzioni.get("bonus_difesa", 0))
	if opzioni.get("ritirata", false):
		v += 3 if tipo == "schivata" else 1
	if opzioni.get("difesa_totale", false):
		v += 2
	if difensore.stordito:
		v -= 4
	if difensore.a_terra:
		v -= 3
	if difensore.pf < difensore.pf_max() / 3.0 and tipo == "schivata":
		v = int(ceil(v / 2.0))   # sotto 1/3 dei PF la schivata si dimezza (B419)
	return maxi(v, 0)


## Uno scambio completo: attacco, difesa, danno, ferita.
## arma: {"danno": "sw+2" o "2d", "tipo": "cut", "a_distanza": bool, "precisione": n}
## difesa: {"tipo": "schivata"/"parata"/"blocco"/"nessuna", "abilita": n, ...opzioni}
static func attacca(dadi: Dadi, attaccante: GurpsPersonaggio, abilita: int, arma: Dictionary, bersaglio: GurpsPersonaggio,
		difesa: Dictionary = {}, opzioni: Dictionary = {}) -> Dictionary:
	var o: Dictionary = opzioni.duplicate()
	o["a_distanza"] = arma.get("a_distanza", false)
	o["precisione"] = arma.get("precisione", 0)
	var livello: int = livello_attacco(abilita, attaccante, o)
	var tiro: int = GurpsTiri.tre_d6(dadi)
	var grado: int = GurpsTiri.livello(tiro, livello)
	var esito: Dictionary = {"tiro": tiro, "livello": livello, "grado": grado, "colpito": false, "difeso": false,
		"difesa": {}, "danno": 0, "rd": bersaglio.rd, "ferita": 0, "eventi": []}
	# Lo shock vale per un turno solo: sparisce dopo aver agito.
	attaccante.shock = 0
	if grado < GurpsTiri.SUCCESSO:
		esito["eventi"].append("mancato" if grado == GurpsTiri.FALLIMENTO else "fallimento_critico")
		return esito
	esito["colpito"] = true
	# Difesa attiva, salvo colpo critico o attacco senza difesa possibile.
	var tipo_difesa: String = str(difesa.get("tipo", "schivata"))
	if grado != GurpsTiri.CRITICO and tipo_difesa != "nessuna" and not opzioni.get("alle_spalle", false):
		var od: Dictionary = difesa.duplicate()
		od["a_distanza"] = arma.get("a_distanza", false)
		var valore: int = valore_difesa(bersaglio, tipo_difesa, int(difesa.get("abilita", 0)), od)
		var tiro_d: int = GurpsTiri.tre_d6(dadi)
		var grado_d: int = GurpsTiri.livello(tiro_d, valore)
		esito["difesa"] = {"tipo": tipo_difesa, "valore": valore, "tiro": tiro_d, "grado": grado_d}
		if valore > 0 and grado_d >= GurpsTiri.SUCCESSO:
			esito["difeso"] = true
			esito["eventi"].append("difeso")
			return esito
	elif grado == GurpsTiri.CRITICO:
		esito["eventi"].append("colpo_critico")
	# Danno
	var formula: String = attaccante.risolvi_danno(str(arma.get("danno", "thr")))
	var base: int = GurpsTiri.danno(dadi, formula)
	var tipo: String = str(arma.get("tipo", "cr"))
	# Danno minimo 1 (0 per il contundente), B378.
	base = maxi(base, 0 if tipo == "cr" else 1)
	esito["formula"] = formula
	esito["danno"] = base
	var passa: int = maxi(0, base - bersaglio.rd)
	var ferita: int = 0
	if passa > 0:
		ferita = maxi(1, int(floor(passa * float(MOLTIPLICATORE.get(tipo, 1.0)))))
	esito["ferita"] = ferita
	esito["eventi"].append_array(ferisci(dadi, bersaglio, ferita))
	return esito


## Applica una ferita: PF, shock, ferita grave, svenimento, morte.
## Restituisce gli eventi in ordine ("shock", "ferita_grave", "stordito",
## "a_terra", "svenuto", "tiro_morte_superato", "morto").
## Vale per un GurpsPersonaggio e per un Investigatore in modalita' GURPS.
static func ferisci(dadi: Dadi, p: Object, ferita: int) -> Array:
	var eventi: Array = []
	if ferita <= 0:
		return eventi
	var prima: int = p.pf
	var massimo: int = _pf_max(p)
	p.pf -= ferita
	# Shock (B419): -1 al prossimo turno per PF perso, massimo -4.
	if _tratto(p, "niente_shock") == 0:
		p.shock = mini(4, p.shock + ferita)
		eventi.append("shock")
	# Ferita grave (B420): piu' di meta' dei PF in un colpo solo. Tiro su HT:
	# fallito, stordito e a terra; fallito di 5 o piu' (o critico), svenuto.
	if ferita > massimo / 2:
		eventi.append("ferita_grave")
		var r: Dictionary = GurpsTiri.prova(dadi, _ht(p), _tratto(p, "stordimento"))
		if not r["riuscito"]:
			p.stordito = true
			p.a_terra = true
			eventi.append("stordito")
			eventi.append("a_terra")
			if r["margine"] <= -5 or r["livello"] == GurpsTiri.DISASTRO:
				p.svenuto = true
				eventi.append("svenuto")
	# Morte automatica a -5xPF (B419).
	if p.pf <= -5 * massimo:
		p.morto = true
		eventi.append("morto")
		return eventi
	# Tiro contro la morte per ogni multiplo di -PF attraversato (B419).
	var multiplo: int = 1
	while multiplo <= 4:
		var soglia: int = -massimo * multiplo
		if p.pf <= soglia and prima > soglia:
			var r: Dictionary = GurpsTiri.prova(dadi, _ht(p), _tratto(p, "morte"))
			if not r["riuscito"] and p is Investigatore and p.fortuna_pronta():
				r = p.ritira_con_fortuna(dadi, r, _ht(p), _tratto(p, "morte"))
				eventi.append("fortuna")
			if r["riuscito"]:
				eventi.append("tiro_morte_superato")
			else:
				p.morto = true
				eventi.append("morto")
				return eventi
		multiplo += 1
	# A 0 PF o meno: si tira subito su HT per restare in piedi (B419).
	if p.pf <= 0 and not p.svenuto:
		if not resta_cosciente(dadi, p):
			eventi.append("svenuto")
	return eventi


## A 0 PF o meno, a ogni turno: tiro su HT, -1 per ogni intero multiplo di
## PF sotto lo zero; se fallisce, sviene.
static func resta_cosciente(dadi: Dadi, p: Object) -> bool:
	if p.pf > 0:
		return true
	if p.has_meta("non_sviene"):
		return true
	var malus: int = int(floor(-p.pf / float(maxi(_pf_max(p), 1))))
	var r: Dictionary = GurpsTiri.prova(dadi, _ht(p), -malus)
	if not r["riuscito"]:
		p.svenuto = true
		return false
	return true


## All'inizio del turno chi e' stordito tira su HT per riprendersi (B420).
static func riprenditi(dadi: Dadi, p: Object) -> bool:
	if not p.stordito:
		return true
	if GurpsTiri.prova(dadi, _ht(p), _tratto(p, "riprendersi"))["riuscito"]:
		p.stordito = false
		return true
	return false


static func _pf_max(p: Object) -> int:
	return p.pf_max() if p is GurpsPersonaggio else int(p.pf_max)


## L'effetto dei vantaggi e degli svantaggi della scheda, se ne ha.
static func _tratto(p: Object, chiave: String) -> int:
	return p.effetto(chiave) if p is Investigatore else 0


static func _ht(p: Object) -> int:
	return p.HT if p is GurpsPersonaggio else p.car("HT")
