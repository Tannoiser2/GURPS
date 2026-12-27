class_name Investigatore
extends RefCounted
## Scheda di un investigatore, di un PNG o di una creatura.

var nome: String = ""
var professione: String = ""
var caratteristiche: Dictionary = {}
var abilita: Dictionary = {}
var pf: int = 0
var pf_max: int = 0
var san: int = 0
var san_iniziale: int = 0
var san_inizio_giorno: int = 0
var san_persa_giorno: int = 0
var pm: int = 0
var pm_max: int = 0
var fortuna: int = 0
var movimento: int = 8
var bonus_danno: String = "0"
var struttura: int = 0
var armatura: int = 0
var ferita_grave: bool = false
var svenuto: bool = false
var morente: bool = false
var morto: bool = false
var follia_temporanea: bool = false
var follia_indefinita: bool = false
var follia_permanente: bool = false
var episodio: Dictionary = {}
var fobie: Array = []
var manie: Array = []
var spunte: Dictionary = {}
var oggetti: Array = []
var eta: int = 0
## Descrizione, ideologia, persone, luoghi, beni preziosi, tratti...
var trascorsi: Dictionary = {}
## Tenore di vita, contanti, beni e spese quotidiane (dal Valore di Credito).
var denaro: Dictionary = {}
## Follia temporanea: il minuto di gioco in cui finisce (-1 = nessuna).
var follia_fino: int = -1
## Quanti episodi di follia causati dai Miti (il primo vale +5 Miti, poi +1).
var episodi_miti: int = 0
## Fino a quando la Psicoanalisi tiene a bada fobie e manie.
var calma_fino: int = -1
## Cure ricevute: Primo Soccorso dopo l'ultima ferita, Medicina per giorno.
var cure: Dictionary = {}
## Incantesimi conosciuti, e quelli gia' lanciati almeno una volta.
var incantesimi: Array = []
var incantesimi_provati: Array = []
## Chi crede nei Miti perde Sanita' leggendo i tomi.
var credente: bool = false
## Tomi letti: nome -> "prima" oppure "completo".
var letture: Dictionary = {}
## Creato dal giocatore (non pregenerato), con il suo identificativo e
## l'archivio a cui appartiene: alla fine dell'avventura torna li'.
var creato: bool = false
var id: String = ""
var archivio: String = ""
## Memoria delle campagne: id -> {"capitoli": [...], "fatti": [...], "taccuino": {id: {titolo, testo}}}.
var campagne: Dictionary = {}
## Il volto: "foto" e' una JPEG piccola in base64 (scattata o scelta dal
## giocatore), "ritratto" il percorso di un'immagine del modulo.
var foto: String = ""
var ritratto: String = ""
## La pedina dall'alto scelta (nome in interfaccia/immagini/pedine), "" = dalla professione.
var pedina: String = ""
var risposte_round: int = 0
var in_copertura: bool = false
var salta_prossimo_attacco: bool = false
var _base: Dictionary = {}
## GURPS: nomi del Richiamo che i moduli e il motore usano ancora ("DES",
## "Schivare", "Combattere (Rissa)") tradotti in quelli di GURPS.
var _alias_car: Dictionary = {}
var _alias_ab: Dictionary = {}
## GURPS: le abilita' sono livelli (11, 14...), le caratteristiche ST, DX,
## IQ, HT (piu' Vol e Per). PF = ST, PA (fatica) nei campi pm, Fortuna 10.
var gurps: bool = false
## GURPS: punti spesi nelle abilita' (per la crescita), e shock del turno.
var punti_abilita: Dictionary = {}
var shock: int = 0
var stordito: bool = false
var a_terra: bool = false
## GURPS: punti personaggio guadagnati e non ancora spesi.
var punti_liberi: int = 0
## GURPS: vantaggi e svantaggi [{nome, punti}], punti in piu' nelle
## secondarie e punti spesi in tutto: servono per riaprire la scheda.
var tratti: Array = []
var extra: Dictionary = {}
var punti_personaggio: int = 0
## GURPS: minuti di gioco prima di poter usare di nuovo la Fortuna.
var fortuna_attesa: int = 0
var _catalogo_tratti: Dictionary = {}
## Effetti magici in corso (scudo, armatura, invisibilita'...): durano lo scontro.
var magie: Dictionary = {}


## Crea una scheda. "dati" contiene nome, caratteristiche, abilita' e,
## se si vuole, fortuna, pf, san, bonus_danno e struttura gia' decisi.
static func crea(dati: Dictionary, ambientazione: Ambientazione = null) -> Investigatore:
	var inv := Investigatore.new()
	inv.nome = dati.get("nome", "")
	inv.professione = dati.get("professione", "")
	inv.caratteristiche = dati.get("caratteristiche", {}).duplicate()
	if ambientazione != null:
		inv._base = ambientazione.abilita_base()
		inv.gurps = ambientazione.gurps()
		inv._alias_car = ambientazione.dati.get("alias_caratteristiche", {})
		inv._alias_ab = ambientazione.dati.get("alias_abilita", {})
		if inv.gurps:
			inv._catalogo_tratti = ambientazione.dati.get("vantaggi", {})
	inv.abilita = dati.get("abilita", {}).duplicate()
	if inv.gurps:
		_crea_gurps(inv, dati)
		return inv
	var cos: int = inv.car("COS")
	var tag: int = inv.car("TAG")
	var pot: int = inv.car("POT")
	inv.pf_max = int(dati.get("pf_max", (cos + tag) / 10))
	inv.pf = int(dati.get("pf", inv.pf_max))
	inv.san_iniziale = int(dati.get("san", pot))
	inv.san = inv.san_iniziale
	inv.san_inizio_giorno = inv.san
	inv.pm_max = int(dati.get("pm_max", pot / 5))
	inv.pm = inv.pm_max
	inv.fortuna = int(dati.get("fortuna", 0))
	inv.movimento = int(dati.get("movimento", 8))
	var derivati: Dictionary = bonus_danno_e_struttura(inv.car("FOR") + tag)
	inv.bonus_danno = str(dati.get("bonus_danno", derivati["bonus_danno"]))
	inv.struttura = int(dati.get("struttura", derivati["struttura"]))
	inv.armatura = int(dati.get("armatura", 0))
	# Tratti speciali che toccano il danno (creature): corazza che si consuma
	# coi colpi che blocca, e chi non sviene ma a zero Punti Ferita si dissolve.
	var tratti: Dictionary = dati.get("speciali", {})
	if tratti.get("corazza_logora", false):
		inv.set_meta("corazza_logora", true)
	Difese.prepara(inv, tratti)
	if tratti.get("non_sviene", false):
		inv.set_meta("non_sviene", true)
	inv.oggetti = dati.get("oggetti", []).duplicate()
	inv.eta = int(dati.get("eta", 0))
	inv.trascorsi = dati.get("trascorsi", {}).duplicate(true)
	inv.denaro = dati.get("denaro", {}).duplicate(true)
	inv.incantesimi = dati.get("incantesimi", []).duplicate()
	inv.credente = bool(dati.get("credente", false))
	inv.creato = bool(dati.get("creato", false))
	inv.id = str(dati.get("id", ""))
	inv.archivio = str(dati.get("archivio", ""))
	inv.campagne = dati.get("campagne", {}).duplicate(true)
	inv.foto = str(dati.get("foto", ""))
	inv.ritratto = str(dati.get("ritratto", ""))
	inv.pedina = str(dati.get("pedina", ""))
	return inv


## La scheda GURPS: attributi, secondarie (B15-B17), abilita' a livelli.
static func _crea_gurps(inv: Investigatore, dati: Dictionary) -> void:
	for a in ["ST", "DX", "IQ", "HT"]:
		inv.caratteristiche[a] = int(inv.caratteristiche.get(a, 10))
	var extra: Dictionary = dati.get("extra", {})
	inv.caratteristiche["Vol"] = int(inv.caratteristiche.get("Vol", inv.car("IQ") + int(extra.get("Vol", 0))))
	inv.caratteristiche["Per"] = int(inv.caratteristiche.get("Per", inv.car("IQ") + int(extra.get("Per", 0))))
	inv.pf_max = int(dati.get("pf_max", inv.car("ST") + int(extra.get("PF", 0))))
	inv.pf = int(dati.get("pf", inv.pf_max))
	inv.pm_max = int(dati.get("pa_max", inv.car("HT") + int(extra.get("PA", 0))))
	inv.pm = int(dati.get("pa", inv.pm_max))
	inv.movimento = int(dati.get("movimento", int(floor((inv.car("HT") + inv.car("DX")) / 4.0)) + int(extra.get("Movimento", 0))))
	inv.fortuna = int(dati.get("fortuna", 10))
	# Senza Sanita': la Volonta' regge i Tiri di Paura.
	inv.san_iniziale = int(dati.get("san", 0))
	inv.san = inv.san_iniziale
	inv.armatura = int(dati.get("rd", dati.get("armatura", 0)))
	inv.punti_abilita = dati.get("punti_abilita", {}).duplicate()
	inv.punti_liberi = int(dati.get("punti_liberi", 0))
	inv.tratti = dati.get("tratti", []).duplicate(true)
	inv.extra = extra.duplicate()
	inv.punti_personaggio = int(dati.get("punti_personaggio", 0))
	inv.oggetti = dati.get("oggetti", []).duplicate()
	inv.trascorsi = dati.get("trascorsi", {}).duplicate(true)
	inv.denaro = dati.get("denaro", {}).duplicate(true)
	inv.incantesimi = dati.get("incantesimi", []).duplicate()
	inv.creato = bool(dati.get("creato", false))
	inv.id = str(dati.get("id", ""))
	inv.archivio = str(dati.get("archivio", ""))
	inv.campagne = dati.get("campagne", {}).duplicate(true)
	inv.foto = str(dati.get("foto", ""))
	inv.ritratto = str(dati.get("ritratto", ""))
	inv.pedina = str(dati.get("pedina", ""))
	inv.eta = int(dati.get("eta", 0))
	var tratti: Dictionary = dati.get("speciali", {})
	Difese.prepara(inv, tratti)
	if tratti.get("non_sviene", false):
		inv.set_meta("non_sviene", true)
	if dati.has("schivata"):
		inv.set_meta("schivata", int(dati["schivata"]))


## GURPS: schivata = Velocita' di base (arrotondata in basso) + 3.
func schivata() -> int:
	return int(floor((car("HT") + car("DX")) / 4.0)) + 3 + effetto("difesa") + effetto("schivata")


## GURPS: la somma di un effetto fra i tratti della scheda ("difesa",
## "paura", "attacco"...). "magia" e' il Talento Magico, con un suo minimo.
func effetto(chiave: String, minimo: int = 0) -> int:
	var totale: int = minimo
	for t in tratti:
		var voce: Dictionary = _catalogo_tratti.get(str(t.get("nome", "")), {})
		if chiave == "magia":
			totale = maxi(totale, int(voce.get("altro", {}).get("magia", minimo)))
		else:
			totale += int(voce.get("effetti", {}).get(chiave, 0))
	return totale


## GURPS, Fortuna: ogni quanti minuti di gioco si ritira (0 = non ce l'ha).
func fortuna_ogni() -> int:
	var ogni: int = 0
	for t in tratti:
		var m: int = int(_catalogo_tratti.get(str(t.get("nome", "")), {}).get("fortuna", 0))
		if m > 0 and (ogni == 0 or m < ogni):
			ogni = m
	return ogni


func fortuna_pronta() -> bool:
	return fortuna_ogni() > 0 and fortuna_attesa <= 0


## Un tiro di 3d6 andato male si ritira due volte: vale il migliore. Senza
## Fortuna, o se non e' ancora pronta, resta quello di prima.
func ritira_con_fortuna(dadi: Dadi, prima: Dictionary, valore_base: int, modificatore: int = 0) -> Dictionary:
	if prima["riuscito"] or not fortuna_pronta():
		return prima
	fortuna_attesa = fortuna_ogni()
	var meglio: Dictionary = prima
	for i in range(2):
		var r: Dictionary = GurpsTiri.prova(dadi, valore_base, modificatore)
		if int(r["tiro"]) < int(meglio["tiro"]):
			meglio = r
	return meglio


## I tratti che si scatenano: [{nome, tipo, parole, soglia}].
func tratti_che_scattano() -> Array:
	var elenco: Array = []
	for t in tratti:
		var voce: Dictionary = _catalogo_tratti.get(str(t.get("nome", "")), {})
		if voce.has("scatena"):
			elenco.append({"nome": str(t["nome"]), "tipo": str(voce["scatena"]["tipo"]), "parole": str(voce["scatena"]["parole"]).split("|", false),
				"soglia": int(voce.get("altro", {}).get("self_control", 12))})
	return elenco


## GURPS: quanto i tratti aggiungono a un'abilita'.
func bonus_tratti(nome_abilita: String) -> int:
	var totale: int = 0
	for t in tratti:
		totale += int(_catalogo_tratti.get(str(t.get("nome", "")), {}).get("bonus_abilita", {}).get(nome_abilita, 0))
	return totale


## Tabella Bonus al Danno e Struttura, da FOR + TAG.
static func bonus_danno_e_struttura(somma: int) -> Dictionary:
	if somma <= 64:
		return {"bonus_danno": "-2", "struttura": -2}
	if somma <= 84:
		return {"bonus_danno": "-1", "struttura": -1}
	if somma <= 124:
		return {"bonus_danno": "0", "struttura": 0}
	if somma <= 164:
		return {"bonus_danno": "1D4", "struttura": 1}
	if somma <= 204:
		return {"bonus_danno": "1D6", "struttura": 2}
	# Oltre 204: un D6 e un punto di Struttura in piu' ogni 80 punti.
	var scatti: int = (somma - 205) / 80 + 2
	return {"bonus_danno": "%dD6" % scatti, "struttura": scatti + 1}


func car(sigla: String) -> int:
	if gurps and not caratteristiche.has(sigla) and _alias_car.has(sigla):
		return int(caratteristiche.get(_alias_car[sigla], 0))
	return int(caratteristiche.get(sigla, 0))


## Valore di un'abilita' o di una caratteristica. Un'abilita' non segnata
## sulla scheda vale il suo valore base dell'ambientazione.
func valore(nome_abilita: String) -> int:
	if gurps and not abilita.has(nome_abilita):
		if nome_abilita in ["Schivare", "Schivata"]:
			return int(get_meta("schivata", schivata()))
		if nome_abilita == "Percezione":
			return car("Per")
		if _alias_ab.has(nome_abilita):
			nome_abilita = str(_alias_ab[nome_abilita])
		elif _alias_car.has(nome_abilita) and not caratteristiche.has(nome_abilita):
			return car(nome_abilita)
	if gurps and not tratti.is_empty() and _base.has(nome_abilita):
		var livello_base: int = int(abilita[nome_abilita]) if abilita.has(nome_abilita) else _valore_base(nome_abilita)
		return livello_base + (bonus_tratti(nome_abilita) if livello_base > 0 else 0)
	if abilita.has(nome_abilita):
		return int(abilita[nome_abilita])
	if caratteristiche.has(nome_abilita):
		return int(caratteristiche[nome_abilita])
	# Un'abilita' generica ("Arti e Mestieri") vale la migliore delle sue
	# specializzazioni ("Arti e Mestieri (Fotografia)"), e viceversa una
	# specializzazione mai studiata vale la base del generico.
	if not nome_abilita.contains(" ("):
		var migliore: int = -1
		for a in abilita:
			if str(a).begins_with(nome_abilita + " ("):
				migliore = maxi(migliore, int(abilita[a]))
		if migliore >= 0:
			return maxi(migliore, _valore_base(nome_abilita))
	elif not _base.has(nome_abilita):
		var generico: String = nome_abilita.substr(0, nome_abilita.find(" ("))
		if abilita.has(generico):
			return int(abilita[generico])
		if nome_abilita.begins_with("Lingua ("):
			return 1
		return _valore_base(generico)
	return _valore_base(nome_abilita)


func _valore_base(nome_abilita: String) -> int:
	if _base.has(nome_abilita):
		var b: Variant = _base[nome_abilita]
		if typeof(b) == TYPE_DICTIONARY:
			# GURPS: predefinito, attributo -4 (Facile), -5 (Media), -6 (Difficile).
			var diff: String = str(b.get("difficolta", "M"))
			if not b.get("predefinito", true) or not GurpsPersonaggio.PREDEFINITO.has(diff):
				return 0
			return car(str(b.get("attributo", "IQ"))) - int(GurpsPersonaggio.PREDEFINITO[diff])
		if typeof(b) == TYPE_STRING:
			if b == "DES/2":
				return car("DES") / 2
			return car(b)
		return int(b)
	return 0


func meta(nome_abilita: String) -> int:
	return valore(nome_abilita) / 2


func quinto(nome_abilita: String) -> int:
	return valore(nome_abilita) / 5


## Spunta l'abilita' usata con successo (serve per la crescita a fine scenario).
func spunta(nome_abilita: String) -> void:
	if abilita.has(nome_abilita) or _base.has(nome_abilita):
		spunte[nome_abilita] = true


func puo_agire() -> bool:
	return not (svenuto or morente or morto or bloccato_da_episodio())


## Svenimento e isteria tolgono il controllo per tutto l'episodio.
func bloccato_da_episodio() -> bool:
	return int(episodio.get("turni", 0)) > 0 and int(episodio.get("numero", 0)) in [6, 8]


func pazzo() -> bool:
	return follia_temporanea or follia_indefinita or follia_permanente


## Dado penalita' per la follia durante un episodio. Fobie e manie pesano
## solo davanti a cio' che le scatena: vedi Partita.penalita_mente().
func penalita_follia(_adesso: int) -> int:
	return 1 if int(episodio.get("turni", 0)) > 0 else 0


func nuovo_round() -> void:
	risposte_round = 0


## Inizio di una nuova giornata di gioco: azzera il conto della Sanita' persa.
func nuovo_giorno() -> void:
	san_inizio_giorno = san
	san_persa_giorno = 0


func in_dizionario() -> Dictionary:
	return {
		"nome": nome, "professione": professione,
		"caratteristiche": caratteristiche, "abilita": abilita,
		"pf": pf, "pf_max": pf_max, "san": san, "san_iniziale": san_iniziale,
		"san_inizio_giorno": san_inizio_giorno, "san_persa_giorno": san_persa_giorno,
		"pm": pm, "pm_max": pm_max, "fortuna": fortuna, "movimento": movimento,
		"bonus_danno": bonus_danno, "struttura": struttura, "armatura": armatura,
		"ferita_grave": ferita_grave, "svenuto": svenuto, "morente": morente, "morto": morto,
		"follia_temporanea": follia_temporanea, "follia_indefinita": follia_indefinita,
		"follia_permanente": follia_permanente, "episodio": episodio,
		"fobie": fobie, "manie": manie, "spunte": spunte, "oggetti": oggetti,
		"eta": eta, "trascorsi": trascorsi, "denaro": denaro,
		"follia_fino": follia_fino, "episodi_miti": episodi_miti, "calma_fino": calma_fino, "cure": cure,
		"incantesimi": incantesimi, "incantesimi_provati": incantesimi_provati, "credente": credente, "letture": letture,
		"creato": creato, "id": id, "archivio": archivio, "campagne": campagne, "foto": foto, "ritratto": ritratto, "pedina": pedina,
		"pa": pm, "pa_max": pm_max, "punti_abilita": punti_abilita, "punti_liberi": punti_liberi, "shock": shock, "stordito": stordito, "a_terra": a_terra,
	}.merged({} if tratti.is_empty() else {"tratti": tratti}).merged({} if extra.is_empty() else {"extra": extra}).merged(
		{} if punti_personaggio == 0 else {"punti_personaggio": punti_personaggio}).merged({} if fortuna_attesa <= 0 else {"fortuna_attesa": fortuna_attesa})


static func da_dizionario(d: Dictionary, ambientazione: Ambientazione = null) -> Investigatore:
	var inv: Investigatore = crea(d, ambientazione)
	for chiave in ["pf", "san", "san_iniziale", "san_inizio_giorno", "san_persa_giorno", "pm", "follia_fino", "episodi_miti", "calma_fino", "fortuna_attesa"]:
		if d.has(chiave):
			inv.set(chiave, int(d[chiave]))
	for chiave in ["ferita_grave", "svenuto", "morente", "morto", "follia_temporanea", "follia_indefinita", "follia_permanente"]:
		if d.has(chiave):
			inv.set(chiave, bool(d[chiave]))
	for chiave in ["stordito", "a_terra"]:
		if d.has(chiave):
			inv.set(chiave, bool(d[chiave]))
	if d.has("shock"):
		inv.shock = int(d["shock"])
	for chiave in ["episodio", "fobie", "manie", "spunte", "cure", "incantesimi_provati", "letture"]:
		if d.has(chiave):
			inv.set(chiave, d[chiave])
	return inv
