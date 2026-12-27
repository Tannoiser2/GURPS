class_name Scontro
extends RefCounted
## Uno scontro dentro un'avventura. Procede da solo finche' serve una scelta
## del giocatore: allora "attesa" dice chi deve scegliere e opzioni() che cosa.
##
## Uso: var s := Scontro.avvia(partita, id); poi, finche' non e' finito,
## leggere s.attesa e s.opzioni() e chiamare s.scegli(opzione).

var partita: Partita
var id: String = ""
var definizione: Dictionary = {}
var investigatori: Array = []
var creature: Array = []
var numero_round: int = 0
var finito: bool = false
var esito: String = ""
var attesa: Dictionary = {}
var avvinghiati: Dictionary = {}
var veleno: Dictionary = {}
var fuggiti: Array = []
var _spina_usata: Dictionary = {}
## Effetti degli incantesimi: turni da saltare per nome, e tormenti che
## durano piu' round ({"danno" o "sequenza", "turni", "blocca", "fuga", "da"}).
var immobili: Dictionary = {}
var tormenti: Dictionary = {}
## Creature che hanno gia' lanciato un incantesimo in questo round.
var _lanciato: Dictionary = {}
var _ordine: Array = []
var _indice: int = 0
var _tipo: Dictionary = {}
## Tipo di ogni creatura, per nome: uno scontro puo' mescolare creature diverse.
var _tipi: Dictionary = {}
var _id_tipi: Dictionary = {}
## PNG che combattono con gli investigatori: agiscono da soli.
var alleati: Array = []
## Chi e' colto di sorpresa nel primo round: non reagisce e si offre a un dado bonus.
var sorpresi: Dictionary = {}
## Chi ha preso la mira: {nome: id arma}. Il prossimo colpo singolo ha un dado bonus.
var mira: Dictionary = {}
var _caso := RandomNumberGenerator.new()

## Frasi di riserva, per le creature che non ne hanno di proprie.
const FRASI := {
	"colpisce": ["{c} colpisce {i}.", "{c} raggiunge {i} con violenza."],
	"manca": ["{c} attacca {i}, ma manca il bersaglio."],
	"schivato": ["{i} schiva l'attacco di {c}."],
	"parato": ["{i} para l'attacco di {c}.", "{i} devia il colpo di {c}."],
	"difeso": ["{c} evita il colpo di {i}.", "{c} si sottrae all'attacco di {i}."],
	"ferito": ["{i} ferisce {c}.", "Il colpo di {i} va a segno su {c}."],
	"assorbito": ["Il colpo di {i} non riesce a ferire {c}."],
	"abbattuto": ["{c} crolla a terra."],
	"distrutto": ["Il colpo di {i} raggiunge {c}, che si sgretola e svanisce."],
	"mancato": ["{i} attacca {c}, ma manca."],
	"spina": ["{c} lancia qualcosa contro {i}."],
	"avvinghia": ["{c} afferra {i} e non lo lascia."],
}


static func avvia(p: Partita, id_scontro: String) -> Scontro:
	var s := Scontro.new()
	s.partita = p
	s.id = id_scontro
	# Scelte delle creature ripetibili: stesso scontro, stesso momento, stesse scelte.
	s._caso.seed = hash("%s:%d:%d" % [id_scontro, p.minuti, p.diario.size()])
	s.definizione = p.avventura.get("scontri", {}).get(id_scontro, {})
	var zona: String = s.definizione.get("zona", "")
	for inv in p.gruppo:
		if inv.morto:
			continue
		if zona.is_empty() or p.luogo(p.luogo_di(inv)).get("zona", "") == zona:
			s.investigatori.append(inv)
	# Una o piu' schiere: "creature": [{"tipo": id, "numero": n}], oppure
	# la forma breve "creatura" con "numero_fisso" (o una per investigatore).
	var schiere: Array = s.definizione.get("creature", [])
	# Una creatura sola dichiarata dal modulo si chiama col suo nome.
	var numero_dichiarato: bool = s.definizione.has("creature") or s.definizione.has("numero_fisso")
	if schiere.is_empty():
		schiere = [{"tipo": s.definizione.get("creatura", ""), "numero": int(s.definizione.get("numero_fisso", s.investigatori.size()))}]
	for schiera in schiere:
		var id_tipo: String = str(schiera.get("tipo", ""))
		var tipo: Dictionary = p.avventura.get("creature", {}).get(id_tipo, {})
		if s._tipo.is_empty():
			s._tipo = tipo
		if p.branco.has(id_tipo):
			# Lo stesso branco di prima: tornano solo i sopravvissuti, con le loro ferite.
			for superstite in p.branco[id_tipo]:
				if superstite.get("fuori", false):
					continue
				var dati_s: Dictionary = tipo.duplicate(true)
				dati_s["nome"] = superstite["nome"]
				var c: Investigatore = Investigatore.crea(dati_s, p.ambientazione)
				# Chi si rimargina, nel frattempo e' guarito.
				c.pf = c.pf_max if c.has_meta("rigenera") else int(superstite["pf"])
				s._aggiungi(c, tipo, id_tipo)
		else:
			var quante: int = int(schiera.get("numero", 1))
			for i in range(quante):
				var dati: Dictionary = tipo.duplicate(true)
				dati["nome"] = str(tipo.get("nome", "Creatura")) if quante == 1 and numero_dichiarato else "%s %d" % [tipo.get("nome", "Creatura"), i + 1]
				s._aggiungi(Investigatore.crea(dati, p.ambientazione), tipo, id_tipo)
	# Un alleato puo' avere una condizione: {"png": id, "se": condizione}.
	for voce in s.definizione.get("alleati", []):
		if typeof(voce) == TYPE_DICTIONARY and voce.has("se") and not p.valuta(voce["se"]):
			continue
		var id_png: String = str(voce["png"]) if typeof(voce) == TYPE_DICTIONARY else str(voce)
		var scheda: Dictionary = p.avventura.get("png", {}).get(id_png, {})
		if not scheda.is_empty():
			var alleato: Investigatore = Investigatore.crea(scheda, p.ambientazione)
			alleato.set_meta("arma", scheda.get("arma", {}))
			s.alleati.append(alleato)
	# Sorpresa: dichiarata dallo scontro o dall'effetto che l'ha fatto partire.
	var chi_sorpreso: String = str(p.fatti.get("sorpresa:" + id_scontro, s.definizione.get("sorpresa", "")))
	p.fatti.erase("sorpresa:" + id_scontro)
	for c in (s.creature if chi_sorpreso == "creature" else s.investigatori if chi_sorpreso == "investigatori" else []):
		s.sorpresi[c.nome] = true
	# Un'imboscata: chi non sente o non vede arrivare le creature e' sorpreso.
	var avviso: Dictionary = s.definizione.get("avviso", {})
	if not avviso.is_empty() and chi_sorpreso.is_empty():
		for inv in s.investigatori:
			var abilita: String = p.migliore_abilita(inv, avviso.get("abilita", ["Ascoltare"]))
			if not Prove.tiro_abilita(p.dadi, inv.valore(abilita))["riuscito"]:
				s.sorpresi[inv.nome] = true
	s._nuovo_round()
	if not s.sorpresi.is_empty():
		var nomi: Array = s.sorpresi.keys()
		s._nota("%s: colt%s di sorpresa, per questo round non possono reagire." % [", ".join(nomi), "o" if nomi.size() == 1 else "i"])
	s.avanza()
	return s


func _aggiungi(c: Investigatore, tipo: Dictionary, id_tipo: String) -> void:
	creature.append(c)
	if Prove.gurps() and bool(tipo.get("persona", c.car("IQ") >= 7 and Difese.solo_difese(tipo.get("speciali", {})))):
		c.set_meta("persona", true)
	_tipi[c.nome] = tipo
	_id_tipi[c.nome] = id_tipo


func _tipo_di(c: Investigatore) -> Dictionary:
	return _tipi.get(c.nome, _tipo) if c != null else _tipo


# --- Stato ---------------------------------------------------------------

func attivi() -> Array:
	return investigatori.filter(func(m): return m.puo_agire() and not fuggiti.has(m.nome))


func creature_in_piedi() -> Array:
	return creature.filter(func(c): return c.puo_agire() and not fuggiti.has(c.nome))


## Armi utilizzabili adesso: sempre a mani nude, piu' gli oggetti che
## l'avventura definisce come armi (le armi da fuoco solo se cariche).
func armi_di(inv: Investigatore) -> Array:
	var elenco: Array = [{"id": "disarmato", "arma": partita.ambientazione.arma("disarmato")}]
	for oggetto in inv.oggetti:
		var arma: Dictionary = partita.arma_di(oggetto)
		if arma.is_empty():
			continue
		if not arma.get("mischia", true) and colpi_rimasti(inv, oggetto) <= 0:
			continue
		elenco.append({"id": oggetto, "arma": arma})
	return elenco


func colpi_rimasti(inv: Investigatore, oggetto: String) -> int:
	var chiave: String = inv.nome + "|" + oggetto
	if not partita.munizioni.has(chiave):
		partita.munizioni[chiave] = int(partita.arma_di(oggetto).get("munizioni", 0))
	return partita.munizioni[chiave]


## GURPS: caricatori di scorta. Ognuno parte con quattro ricariche per arma, che
## tornano ogni nuovo giorno ("ricariche" sull'arma per cambiarle; armi come
## la dinamite hanno 0). Fuori dagli scontri si ricarica da soli.
func riserva(inv: Investigatore, oggetto: String) -> int:
	var arma: Dictionary = partita.arma_di(oggetto)
	return int(partita.munizioni.get(inv.nome + "|" + oggetto + "|scorta", int(arma.get("munizioni", 0)) * int(arma.get("ricariche", 4))))


func _ricarica(inv: Investigatore, oggetto: String) -> int:
	var chiave: String = inv.nome + "|" + oggetto
	var presi: int = mini(int(partita.arma_di(oggetto).get("munizioni", 0)) - colpi_rimasti(inv, oggetto), riserva(inv, oggetto))
	if presi <= 0:
		return 0
	partita.munizioni[chiave + "|scorta"] = riserva(inv, oggetto) - presi
	partita.munizioni[chiave] = colpi_rimasti(inv, oggetto) + presi
	return presi


func _armi_da_ricaricare(inv: Investigatore) -> Array:
	return inv.oggetti.filter(func(o):
		var arma: Dictionary = partita.arma_di(o)
		return not arma.is_empty() and not arma.get("mischia", true) and colpi_rimasti(inv, o) < int(arma.get("munizioni", 0)) and riserva(inv, o) > 0)


func conosce_punti_deboli(c: Investigatore = null) -> bool:
	var speciale: Dictionary = _tipo_di(c).get("speciali", {}).get("tiro_mirato", {})
	return not speciale.is_empty() and partita.indizi.has(speciale.get("richiede_indizio", ""))


## Dadi penalita' dovuti al luogo e alle condizioni (buio, pavimento, veleno).
func penalita_di(chi: Investigatore, e_creatura: bool) -> int:
	var totale: int = 0
	for voce in definizione.get("penalita", []):
		if e_creatura and not voce.get("anche_creature", false):
			continue
		if partita.valuta(voce.get("se", {}), null):
			totale += int(voce.get("valore", 1))
	if veleno.get(chi.nome, 0) > 0:
		totale += 1
	return totale


func _limita(penalita: int) -> int:
	return mini(penalita, int(definizione.get("penalita_massima", 2)))


## Scelte possibili per chi e' in attesa.
func opzioni() -> Array:
	var elenco: Array = []
	if attesa.is_empty():
		return elenco
	var inv: Investigatore = _investigatore(attesa["chi"])
	if attesa["tipo"] == "risposta":
		elenco.append({"risposta": Combattimento.SCHIVATA})
		for voce in armi_di(inv):
			if voce["arma"].get("mischia", true):
				elenco.append({"risposta": Combattimento.CONTRATTACCO, "arma": voce["id"]})
		return elenco
	for c in creature_in_piedi():
		var mirato: bool = conosce_punti_deboli(c)
		for voce in armi_di(inv):
			var base := {"bersaglio": c.nome, "arma": voce["id"]}
			if voce["arma"].get("mischia", true):
				elenco.append(base.merged({"azione": "attacca"}))
				if mirato:
					elenco.append(base.merged({"azione": "attacca", "mirato": true}))
			else:
				var massimo: int = mini(int(voce["arma"].get("colpi_round", 1)), colpi_rimasti(inv, voce["id"]))
				if massimo > 0 and mira.get(inv.nome, "") != str(voce["id"]):
					elenco.append(base.merged({"azione": "mira"}))
				if voce["arma"].get("automatica", false) and colpi_rimasti(inv, voce["id"]) >= 3:
					elenco.append(base.merged({"azione": "raffica"}))
				for n in range(1, massimo + 1):
					elenco.append(base.merged({"azione": "spara", "colpi": n}))
					if mirato:
						elenco.append(base.merged({"azione": "spara", "colpi": n, "mirato": true}))
	for nome_creatura in avvinghiati:
		elenco.append({"azione": "libera", "creatura": nome_creatura})
	if Prove.gurps():
		for oggetto in _armi_da_ricaricare(inv):
			# Finche' il caricatore e' pieno a meta' non vale un turno.
			if colpi_rimasti(inv, oggetto) * 2 <= int(partita.arma_di(oggetto).get("munizioni", 0)):
				elenco.append({"azione": "ricarica", "arma": oggetto})
		elenco.append_array(_opzioni_magia_gurps(inv))
	for nome_inc in ([] if Prove.gurps() else inv.incantesimi):
		var inc: Dictionary = partita.incantesimo(nome_inc)
		if inc.get("combattimento", false) and Magia.puo_lanciare(inv, inc):
			var eff: Dictionary = inc.get("effetto", {})
			# Gli incantesimi che colpiscono tutti non hanno bisogno di un bersaglio.
			var a_tutti: bool = eff.get("tutti", false) or str(eff.get("tipo", "")) == "nebbia"
			for c in creature_in_piedi():
				elenco.append({"azione": "incantesimo", "incantesimo": nome_inc, "bersaglio": c.nome, "a_tutti": a_tutti})
				if a_tutti:
					break
	for compagno in investigatori:
		if compagno != inv and not compagno.morto and (compagno.svenuto or compagno.morente) and not fuggiti.has(compagno.nome):
			elenco.append({"azione": "soccorri", "bersaglio": compagno.nome})
	var esca: Dictionary = definizione.get("esca", {})
	if not esca.is_empty() and inv.oggetti.has(esca.get("oggetto", "")):
		elenco.append({"azione": "esca"})
	if definizione.has("ritirata") and not avvinghiati.values().has(inv.nome):
		elenco.append({"azione": "fuggi"})
	elenco.append({"azione": "passa"})
	return elenco


# --- Avanzamento ---------------------------------------------------------

## Fa procedere lo scontro finche' non serve una scelta o non finisce.
func avanza() -> void:
	while not finito and attesa.is_empty():
		if _controlla_fine():
			return
		if _indice >= _ordine.size():
			_fine_round()
			continue
		var attore: Investigatore = _ordine[_indice]
		_indice += 1
		if not attore.puo_agire() or fuggiti.has(attore.nome):
			continue
		# GURPS: chi e' stordito tira su HT per riprendersi, e perde il turno (B420).
		if Prove.gurps() and attore.stordito:
			if GurpsCombattimento.riprenditi(partita.dadi, attore):
				_nota("%s si riprende dallo stordimento." % attore.nome)
			else:
				_nota("%s è ancora stordito." % attore.nome)
			continue
		if tormenti.has(attore.nome) and _subisci_tormento(attore):
			continue
		if int(immobili.get(attore.nome, 0)) > 0:
			immobili[attore.nome] = int(immobili[attore.nome]) - 1
			if int(immobili[attore.nome]) <= 0:
				immobili.erase(attore.nome)
			_nota("%s non riesce ad agire." % attore.nome)
			continue
		if creature.has(attore) and attore.salta_prossimo_attacco:
			attore.salta_prossimo_attacco = false
			_nota("%s resta immobile, la volontà piegata." % attore.nome)
		elif creature.has(attore):
			_turno_creatura(attore)
		elif alleati.has(attore):
			_turno_alleato(attore)
		elif attore.salta_prossimo_attacco:
			attore.salta_prossimo_attacco = false
		else:
			attesa = {"tipo": "turno", "chi": attore.nome}


func scegli(opzione: Dictionary) -> void:
	if finito or attesa.is_empty():
		return
	var inv: Investigatore = _investigatore(attesa["chi"])
	if attesa["tipo"] == "risposta":
		var attaccante: Investigatore = _creatura(attesa["attaccante"])
		attesa = {}
		_morso(attaccante, inv, opzione)
	else:
		attesa = {}
		match opzione.get("azione", "passa"):
			"attacca":
				_attacca(inv, opzione)
			"spara":
				_spara(inv, opzione)
			"mira":
				mira[inv.nome] = str(opzione["arma"])
				_nota("%s prende la mira su %s." % [inv.nome, opzione["bersaglio"]])
			"raffica":
				_raffica(inv, opzione)
			"ricarica":
				_ricarica(inv, str(opzione["arma"]))
				_nota("%s ricarica: %s, %d colpi." % [inv.nome, partita.arma_di(str(opzione["arma"])).get("nome", opzione["arma"]), colpi_rimasti(inv, str(opzione["arma"]))])
			"libera":
				_libera(inv, opzione["creatura"])
			"incantesimo":
				_incantesimo(inv, opzione)
			"soccorri":
				var r: Dictionary = Combattimento.primo_soccorso(partita.dadi, inv, _investigatore(opzione["bersaglio"]))
				_nota("%s soccorre %s: %s" % [inv.nome, opzione["bersaglio"], "riuscito" if r["riuscito"] else "fallito"])
			"esca":
				inv.oggetti.erase(definizione["esca"]["oggetto"])
				_nota(definizione["esca"].get("testo", "%s getta l'esca." % inv.nome))
				_chiudi("esca")
				return
			"fuggi":
				_fuggi(inv)
			_:
				_nota("%s aspetta" % inv.nome)
	avanza()


func _nuovo_round() -> void:
	partita.scorri_episodi()
	numero_round += 1
	if numero_round > 1:
		sorpresi = {}
	var partecipanti: Array = []
	for inv in investigatori:
		inv.nuovo_round()
		var pronta: bool = false
		for voce in armi_di(inv):
			if not voce["arma"].get("mischia", true):
				pronta = true
		partecipanti.append({"chi": inv, "arma_pronta": pronta})
	_lanciato = {}
	for c in creature:
		c.nuovo_round()
		partecipanti.append({"chi": c})
	for a in alleati:
		a.nuovo_round()
		partecipanti.append({"chi": a})
	_ordine = []
	for voce in Combattimento.ordine(partecipanti):
		_ordine.append(voce["chi"])
	_indice = 0


func _fine_round() -> void:
	if Prove.gurps():
		# Sotto zero PF, a ogni round, un tiro su HT per restare in piedi.
		for chi in investigatori + creature:
			if chi.pf <= 0 and not chi.svenuto and not chi.morto:
				if not GurpsCombattimento.resta_cosciente(partita.dadi, chi):
					_nota("%s crolla privo di sensi." % chi.nome)
	for c in creature:
		var ripresi: int = Difese.rimargina(partita.dadi, c)
		if ripresi > 0:
			_nota("Le ferite di %s si richiudono (+%d Punti Ferita)." % [c.nome, ripresi])
	for inv in investigatori:
		if inv.morente:
			Combattimento.tiro_morente(partita.dadi, inv)
			if inv.morto:
				_nota("%s muore" % inv.nome)
		if veleno.get(inv.nome, 0) > 0:
			veleno[inv.nome] -= 1
	if not _controlla_fine():
		_nuovo_round()


func _controlla_fine() -> bool:
	if finito:
		return true
	if creature_in_piedi().is_empty():
		_chiudi("vittoria")
	elif attivi().is_empty():
		_chiudi("fuga" if not fuggiti.is_empty() else "sconfitta")
	return finito


func _chiudi(come: String) -> void:
	# Ogni branco ricorda chi e' ferito e chi e' fuori combattimento.
	var stati: Dictionary = {}
	for c in creature:
		var id_tipo: String = _id_tipi.get(c.nome, definizione.get("creatura", ""))
		if not stati.has(id_tipo):
			stati[id_tipo] = []
		stati[id_tipo].append({"nome": c.nome, "pf": c.pf, "fuori": not c.puo_agire() or come == "esca"})
	for id_tipo in stati:
		partita.branco[id_tipo] = stati[id_tipo]
	finito = true
	esito = come
	attesa = {}
	for inv in investigatori:
		inv.in_copertura = false
		inv.salta_prossimo_attacco = false
		if Prove.gurps() and not inv.morto:
			for oggetto in _armi_da_ricaricare(inv):
				_ricarica(inv, oggetto)
	immobili = {}
	tormenti = {}
	for chi in investigatori + creature + alleati:
		chi.magie = {}
	partita.chiudi_scontro(come, investigatori)


# --- Turno delle creature ------------------------------------------------

func _turno_creatura(c: Investigatore) -> void:
	var speciali: Dictionary = _tipo_di(c).get("speciali", {})
	if avvinghiati.has(c.nome):
		var vittima: Investigatore = _investigatore(avvinghiati[c.nome])
		var punti: int = partita.dadi.tira(speciali["avvinghiare"].get("danno_round", "1D3"))["totale"]
		Combattimento.applica_danno(partita.dadi, vittima, punti)
		_nota("%s, avvinghiato a %s, infligge %d danni" % [c.nome, vittima.nome, punti])
		if not vittima.puo_agire():
			avvinghiati.erase(c.nome)
		return
	var bersagli: Array = attivi() + alleati.filter(func(a): return a.puo_agire())
	if bersagli.is_empty():
		return
	var bersaglio: Investigatore = bersagli[creature.find(c) % bersagli.size()]
	if alleati.has(bersaglio):
		# Un alleato si difende da solo: schiva se e' piu' bravo a schivare.
		var risposta: String = Combattimento.SCHIVATA if bersaglio.valore("Schivare") >= bersaglio.valore("Combattere (Rissa)") else Combattimento.CONTRATTACCO
		_morso(c, bersaglio, {"risposta": risposta})
		return
	if not alleati.has(bersaglio) and _forse_lancia(c, bersaglio):
		return
	if speciali.has("spina") and not _spina_usata.has(c.nome):
		_spina_usata[c.nome] = true
		_spina(c, bersaglio, speciali["spina"])
		return
	if sorpresi.has(bersaglio.nome):
		_morso(c, bersaglio, {"risposta": Combattimento.NESSUNA})
		return
	attesa = {"tipo": "risposta", "chi": bersaglio.nome, "attaccante": c.nome}


## Spina avvelenata: si evita solo con Schivare, con un dado penalita' se
## non si sa che cosa significa quando la creatura mostra la schiena.
func _spina(c: Investigatore, bersaglio: Investigatore, regola: Dictionary) -> void:
	var ignari: bool = true
	for indizio in regola.get("conosciuta_con", []):
		if partita.indizi.has(indizio):
			ignari = false
	var pen_difesa: int = penalita_di(bersaglio, false) + (int(regola.get("penalita_difesa_se_ignari", 1)) if ignari else 0)
	_racconta("spina", c, bersaglio)
	var att: Dictionary = Prove.tiro_abilita(partita.dadi, c.valore("Spina Proiettile"), Prove.NORMALE, 0, _limita(penalita_di(c, true)))
	var dif: Dictionary = Prove.tiro_abilita(partita.dadi, bersaglio.valore("Schivare"), Prove.NORMALE, 0, _limita(pen_difesa))
	bersaglio.risposte_round += 1
	var grado_att: int = att["livello"] if att["riuscito"] else Prove.FALLIMENTO
	var grado_dif: int = dif["livello"] if dif["riuscito"] else Prove.FALLIMENTO
	if grado_att <= Prove.FALLIMENTO or grado_att <= grado_dif:
		_nota("Le spine si piantano nel legno e nel muro: %s le ha evitate." % bersaglio.nome)
		return
	var resistenza: Dictionary = Prove.tiro_abilita(partita.dadi, bersaglio.car("COS") + bersaglio.effetto("veleno"), Prove.ESTREMO)
	if resistenza["riuscito"]:
		_nota("Una spina si pianta nel collo di %s, che la strappa via. Per un attimo la vista trema, poi torna nitida: il veleno non ha fatto presa." % bersaglio.nome)
		return
	var durata: int = partita.dadi.tira(regola.get("effetto", {}).get("round", "1D6+1"))["totale"]
	veleno[bersaglio.nome] = durata
	_nota("Una spina si pianta nella pelle di %s. Il mondo si sdoppia e si annebbia: per %d round ogni gesto sarà più difficile." % [bersaglio.nome, durata])


func _morso(c: Investigatore, bersaglio: Investigatore, scelta: Dictionary) -> void:
	var tipo: Dictionary = _tipo_di(c)
	var arma := {"nome": "Morso", "danno": tipo.get("danno", "1D3"), "abilita": tipo.get("abilita_attacco", "Combattere (Rissa)"), "trafigge": false, "tipo": tipo.get("tipo_danno", "cr")}
	var arma_difesa: Dictionary = _arma(bersaglio, scelta.get("arma", "disarmato"))
	var r: Dictionary = Combattimento.attacco_mischia(partita.dadi, c, bersaglio, arma, scelta.get("risposta", Combattimento.SCHIVATA), {
		"penalita": _limita(penalita_di(c, true)), "bonus": 1 if sorpresi.has(bersaglio.nome) else 0, "penalita_difensore": _limita(penalita_di(bersaglio, false)),
		"arma_difensore": arma_difesa, "danno_estremo": not tipo.get("speciali", {}).has("avvinghiare"),
	})
	match r["esito"]:
		"colpito":
			_racconta("colpisce", c, bersaglio, "%d danni a %s" % [r["danno"], bersaglio.nome], r)
			if tipo.get("speciali", {}).has("cattura") and (bersaglio.morto or bersaglio.morente):
				# Chi vuole prigionieri tramortisce invece di uccidere.
				bersaglio.morto = false
				bersaglio.morente = false
				bersaglio.svenuto = true
				bersaglio.pf = 1
				_nota("%s crolla tramortito: %s lo vuole vivo." % [bersaglio.nome, c.nome])
				return
			if r["estremo"] and tipo.get("speciali", {}).has("avvinghiare") and bersaglio.puo_agire():
				avvinghiati[c.nome] = bersaglio.nome
				_racconta("avvinghia", c, bersaglio, "si stacca con FOR, successo Arduo")
			_stato_investigatore(bersaglio)
		"contrattacco":
			var ferite: Dictionary = r.get("ferite_attaccante", {})
			if r["danno_al_attaccante"] > 0:
				_racconta("ferito", c, bersaglio, "contrattacco: %d danni" % r["danno_al_attaccante"], r)
			else:
				_racconta("assorbito", c, bersaglio, "contrattacco: %d contro corazza %d" % [ferite.get("lordo", 0), c.armatura], r)
			_caduta(c)
		"evitato":
			_racconta("parato" if str(r.get("difesa", {}).get("tipo", "")) == "parata" else "schivato", c, bersaglio, "", r)
		_:
			_racconta("manca", c, bersaglio, "", r)


# --- Azioni degli investigatori -----------------------------------------

func _attacca(inv: Investigatore, o: Dictionary) -> void:
	var c: Investigatore = _creatura(o["bersaglio"])
	var mirato: bool = o.get("mirato", false)
	# Le creature contrattaccano sempre, tranne quando sono avvinghiate.
	var risposta: String = Combattimento.NESSUNA if avvinghiati.has(c.nome) or sorpresi.has(c.nome) else _tipo_di(c).get("risposta", Combattimento.CONTRATTACCO)
	var r: Dictionary = Combattimento.attacco_mischia(partita.dadi, inv, c, _arma(inv, o["arma"]), risposta, {
		"bonus": 1 if sorpresi.has(c.nome) else 0,
		"penalita": _limita(penalita_di(inv, false) + (1 if mirato else 0)),
		"penalita_difensore": _limita(penalita_di(c, true)), "ignora_armatura": mirato,
		"arma_difensore": {"danno": _tipo_di(c).get("danno", "1D3"), "abilita": _tipo_di(c).get("abilita_attacco", "Combattere (Rissa)")},
	})
	# Debolezza: un'arma precisa (per esempio il pugnale dello stregone)
	# lo distrugge al primo colpo, qualunque sia la sua protezione.
	if r["esito"] == "colpito" and str(_tipo_di(c).get("speciali", {}).get("debolezza", "")) == str(o["arma"]):
		c.pf = 0
		c.morto = true
		_racconta("distrutto", c, inv, "colpito con %s" % o["arma"], r)
		return
	match r["esito"]:
		"colpito":
			if r["danno"] > 0:
				_racconta("ferito", c, inv, "%d danni%s" % [r["danno"], _come_regge(c, _arma(inv, o["arma"]))], r)
			else:
				_regge(c, inv, _arma(inv, o["arma"]), "colpo da %d contro corazza %d" % [r["ferite"].get("lordo", 0), c.armatura], r)
			_caduta(c)
		"contrattacco":
			_racconta("colpisce", c, inv, "%s contrattacca: %d danni a %s" % [c.nome, r["danno_al_attaccante"], inv.nome], r)
			_stato_investigatore(inv)
		"evitato":
			_racconta("difeso", c, inv, "", r)
		_:
			_racconta("mancato", c, inv, "", r)


func _spara(inv: Investigatore, o: Dictionary) -> void:
	var c: Investigatore = _creatura(o["bersaglio"])
	var mirato: bool = o.get("mirato", false)
	var colpi: int = mini(int(o.get("colpi", 1)), colpi_rimasti(inv, o["arma"]))
	# Mira presa nel round prima e un colpo solo: un dado bonus. Sorpresa: un altro.
	var bonus_tiro: int = (1 if mira.get(inv.nome, "") == str(o["arma"]) and colpi == 1 else 0) + (1 if sorpresi.has(c.nome) else 0)
	mira.erase(inv.nome)
	var r: Dictionary = Combattimento.spara(partita.dadi, inv, c, _arma(inv, o["arma"]), {
		"colpi": colpi, "ignora_armatura": mirato, "bonus": bonus_tiro,
		"penalita": maxi(_limita(penalita_di(inv, false) + (1 if mirato else 0) + (1 if colpi > 1 else 0)) - (1 if colpi > 1 else 0), 0),
	})
	partita.munizioni[inv.nome + "|" + o["arma"]] = colpi_rimasti(inv, o["arma"]) - r["colpi"].size()
	var a_segno: int = 0
	var lordo: int = 0
	for colpo in r["colpi"]:
		if colpo["colpito"]:
			a_segno += 1
			lordo += int(colpo["ferite"].get("lordo", 0))
	var spari: String = "%d %s, %d a segno" % [r["colpi"].size(), "colpo" if r["colpi"].size() == 1 else "colpi", a_segno]
	if a_segno == 0:
		_racconta("mancato", c, inv, spari, r)
	elif r["danno_totale"] > 0:
		_racconta("ferito", c, inv, "%s: %d danni%s" % [spari, r["danno_totale"], _come_regge(c, _arma(inv, o["arma"]))], r)
	else:
		_regge(c, inv, _arma(inv, o["arma"]), "%s: %d contro corazza %d" % [spari, lordo, c.armatura], r)
	_caduta(c)


## Raffica di un'arma automatica: un tiro solo per tutta la raffica (tanti
## colpi quanti un decimo dell'abilita', almeno 3). Riesce: va a segno meta'
## dei colpi; con un successo Estremo tutti.
func _raffica(inv: Investigatore, o: Dictionary) -> void:
	var c: Investigatore = _creatura(o["bersaglio"])
	var arma: Dictionary = _arma(inv, o["arma"])
	if Prove.gurps():
		_raffica_gurps(inv, c, arma, str(o["arma"]))
		return
	var abilita: String = str(arma.get("abilita", "Armi da Fuoco (Mitra)"))
	var colpi: int = mini(maxi(inv.valore(abilita) / 10, 3), colpi_rimasti(inv, o["arma"]))
	partita.munizioni[inv.nome + "|" + o["arma"]] = colpi_rimasti(inv, o["arma"]) - colpi
	var r: Dictionary = Prove.tiro_abilita(partita.dadi, inv.valore(abilita), Prove.NORMALE, 1 if sorpresi.has(c.nome) else 0, _limita(penalita_di(inv, false)))
	mira.erase(inv.nome)
	if not r["riuscito"]:
		_racconta("mancato", c, inv, "raffica di %d colpi, nessuno a segno" % colpi, r)
		return
	var a_segno: int = colpi if r["livello"] >= Prove.ESTREMO else maxi(colpi / 2, 1)
	var totale: int = 0
	for i in a_segno:
		if c.morto:
			break
		var d: int = Combattimento.danno(partita.dadi, str(arma.get("danno", "1D10")), "0", false, false)
		totale += int(Combattimento.applica_danno(partita.dadi, c, Difese.riduci(c, arma, d))["danno"])
	if totale > 0:
		_racconta("ferito", c, inv, "raffica di %d colpi, %d a segno: %d danni" % [colpi, a_segno, totale], r)
	else:
		_regge(c, inv, arma, "raffica di %d colpi, %d a segno, fermati dalla corazza" % [colpi, a_segno], r)
	_caduta(c)


## GURPS: tanti colpi quanti ne spara l'arma in un turno; il margine del tiro,
## diviso per il rinculo, dice quanti vanno a segno (B373).
func colpi_raffica(inv: Investigatore, id_arma: String) -> int:
	return mini(int(_arma(inv, id_arma).get("cadenza", 10)), colpi_rimasti(inv, id_arma))


func _raffica_gurps(inv: Investigatore, c: Investigatore, arma: Dictionary, id_arma: String) -> void:
	var colpi: int = colpi_raffica(inv, id_arma)
	mira.erase(inv.nome)
	var r: Dictionary = Combattimento.spara(partita.dadi, inv, c, arma.merged({"colpi_round": colpi}, true),
		{"colpi": colpi, "bonus": 1 if sorpresi.has(c.nome) else 0, "penalita": _limita(penalita_di(inv, false))})
	partita.munizioni[inv.nome + "|" + id_arma] = colpi_rimasti(inv, id_arma) - colpi
	var a_segno: int = r["colpi"].filter(func(x): return x["colpito"]).size()
	var tiro: Dictionary = r["colpi"][0]["tiro"]
	if a_segno == 0:
		_racconta("mancato", c, inv, "raffica di %d colpi, nessuno a segno" % colpi, tiro)
	elif r["danno_totale"] > 0:
		_racconta("ferito", c, inv, "raffica di %d colpi, %d a segno: %d danni" % [colpi, a_segno, r["danno_totale"]], tiro)
	else:
		_regge(c, inv, arma, "raffica di %d colpi, %d a segno, fermati dall'armatura" % [colpi, a_segno], tiro)
	_caduta(c)


## Un alleato attacca da solo la creatura piu' malconcia con la sua arma.
func _turno_alleato(a: Investigatore) -> void:
	var bersagli: Array = creature_in_piedi()
	if bersagli.is_empty():
		return
	bersagli.sort_custom(func(x, y): return x.pf < y.pf)
	var c: Investigatore = bersagli[0]
	var arma: Dictionary = a.get_meta("arma", {})
	if arma.is_empty():
		arma = partita.ambientazione.arma("disarmato")
	if not arma.get("mischia", true):
		var r: Dictionary = Combattimento.spara(partita.dadi, a, c, arma, {"colpi": 1})
		if r["danno_totale"] > 0:
			_racconta("ferito", c, a, "%s spara: %d danni" % [a.nome, r["danno_totale"]], r)
		else:
			_racconta("mancato", c, a, "%s spara" % a.nome, r)
		_caduta(c)
		return
	var r2: Dictionary = Combattimento.attacco_mischia(partita.dadi, a, c, arma, _tipo_di(c).get("risposta", Combattimento.CONTRATTACCO), {
		"arma_difensore": {"danno": _tipo_di(c).get("danno", "1D3"), "abilita": "Combattere (Rissa)"}})
	match r2["esito"]:
		"colpito":
			_racconta("ferito", c, a, "%d danni" % r2["danno"], r2)
			_caduta(c)
		"contrattacco":
			_racconta("colpisce", c, a, "%s contrattacca: %d danni a %s" % [c.nome, r2["danno_al_attaccante"], a.nome], r2)
		_:
			_racconta("mancato", c, a, "", r2)


## Un incantesimo da combattimento di un investigatore: si paga e, se serve,
## si vince un confronto di POT; poi l'effetto sulla creatura presa di mira.
func _incantesimo(inv: Investigatore, o: Dictionary) -> void:
	if Prove.gurps():
		_lancia_gurps(inv, str(o["incantesimo"]), _chiunque(str(o.get("bersaglio", ""))), int(o.get("energia", 1)), false)
		return
	var inc: Dictionary = partita.incantesimo(o["incantesimo"])
	var c: Investigatore = _creatura(o.get("bersaglio", ""))
	var esito: Dictionary = Magia.lancia(partita.dadi, inv, inc, o["incantesimo"])
	_nota("%s lancia %s (%s)" % [inv.nome, o["incantesimo"], esito["spesa"]])
	if not esito["riuscito"]:
		_nota(esito.get("testo", "L'incantesimo non prende forma."))
		return
	if inc.get("contrastato_pot", false) and c != null:
		var r: Dictionary = Prove.contrastato(partita.dadi, inv.car("POT"), c.car("POT"))
		if r["vincitore"] != "a":
			_nota("%s resiste alla volontà di %s." % [c.nome, inv.nome], r)
			return
		Magia.forse_aumenta_pot(partita.dadi, inv)
	_effetto_incantesimo(inv, c, inc, false)


## Una creatura (o un cultista) che conosce incantesimi da combattimento ne
## lancia uno, una volta per round e piu' o meno una volta su due, se ha i
## Punti Magia. Restituisce true se ha lanciato (e quindi non attacca).
func _forse_lancia(c: Investigatore, bersaglio: Investigatore) -> bool:
	if _lanciato.has(c.nome):
		return false
	if Prove.gurps():
		return _forse_lancia_gurps(c, bersaglio)
	var possibili: Array = []
	for nome_inc in _tipo_di(c).get("incantesimi", []):
		var inc: Dictionary = partita.incantesimo(str(nome_inc))
		if inc.get("combattimento", false) and c.pm >= int(inc.get("costo_pm", 0)):
			possibili.append(str(nome_inc))
	if possibili.is_empty() or _caso.randf() >= float(_tipo_di(c).get("probabilita_incantesimo", 0.5)):
		return false
	_lanciato[c.nome] = true
	var nome: String = possibili[_caso.randi_range(0, possibili.size() - 1)]
	var inc: Dictionary = partita.incantesimo(nome)
	c.pm -= int(inc.get("costo_pm", 0))
	_nota("%s lancia %s contro %s" % [c.nome, nome, bersaglio.nome])
	if not str(inc.get("resistenza", "")).is_empty():
		# Si resiste con un tiro Estremo di una caratteristica (lo sguardo dell'Orrore: POT).
		var tr: Dictionary = Prove.tiro_abilita(partita.dadi, bersaglio.car(str(inc["resistenza"])), Prove.ESTREMO)
		if tr["riuscito"]:
			_nota("%s distoglie lo sguardo in tempo." % bersaglio.nome, tr)
		else:
			_effetto_incantesimo(c, bersaglio, inc, true)
	elif inc.get("contrastato_pot", false):
		var r: Dictionary = Prove.contrastato(partita.dadi, c.car("POT"), bersaglio.car("POT"))
		if r["vincitore"] == "a":
			_effetto_incantesimo(c, bersaglio, inc, true)
		else:
			_nota("%s resiste: la volontà di %s non lo piega." % [bersaglio.nome, c.nome], r)
			Magia.forse_aumenta_pot(partita.dadi, bersaglio)
	else:
		_effetto_incantesimo(c, bersaglio, inc, true)
	return true


## L'effetto di un incantesimo riuscito. Contro una creatura il bersaglio e'
## una creatura; se lancia una creatura, il bersaglio e' un investigatore.
func _effetto_incantesimo(chi: Investigatore, b: Investigatore, inc: Dictionary, da_creatura: bool) -> void:
	var eff: Dictionary = inc.get("effetto", {})
	var avversari: Array = (attivi() if da_creatura else creature_in_piedi())
	match str(eff.get("tipo", "")):
		"blocca":
			if b != null:
				var turni: int = maxi(partita.dadi.tira(str(eff.get("turni", "1")))["totale"], 1)
				immobili[b.nome] = int(immobili.get(b.nome, 0)) + turni
				_nota("%s resta immobile, la volontà piegata (%d %s)." % [b.nome, turni, "turno" if turni == 1 else "turni"])
		"danno":
			if b != null:
				var punti: int = partita.dadi.tira(str(eff.get("danno", "1D6")))["totale"]
				punti = Difese.riduci(b, {"natura": ["magia"], "danno": str(eff.get("danno", "1D6"))}, punti)
				var f: Dictionary = Combattimento.applica_danno(partita.dadi, b, punti, true)
				if da_creatura:
					_nota("%s subisce %d danni dall'incantesimo" % [b.nome, f["danno"]])
					_stato_investigatore(b)
				else:
					_racconta("ferito", b, chi, "%d danni dall'incantesimo" % f["danno"])
					_caduta(b)
		"mente":
			if b != null:
				if da_creatura:
					var formula: String = str(eff.get("sanita", "5"))
					partita.applica([{"sanita": formula if formula.contains("/") else "%s/%s" % [formula, formula], "chi": "attivo"}], b)
				else:
					var turni: int = maxi(partita.dadi.tira(str(eff.get("turni", "1D3")))["totale"], 1)
					immobili[b.nome] = int(immobili.get(b.nome, 0)) + turni
					_nota("La mente di %s si spezza: si dibatte senza combattere per %d turni." % [b.nome, turni])
		"tormento":
			var vittime: Array = avversari if eff.get("tutti", false) else ([b] if b != null else [])
			for v in vittime:
				tormenti[v.nome] = {"effetto": eff, "giro": 0, "turni": int(eff.get("turni", 3)), "da": chi.nome}
				_nota("L'incantesimo afferra %s." % v.nome)
		"paura":
			if b != null:
				if da_creatura:
					partita.applica([{"sanita": str(eff.get("sanita", "0/1D6")), "chi": "attivo"}], b)
					var turni: int = partita.dadi.tira("1D3+1")["totale"]
					immobili[b.nome] = int(immobili.get(b.nome, 0)) + turni
					_nota("%s, in preda al terrore, cerca riparo e non combatte per %d turni." % [b.nome, turni])
				else:
					fuggiti.append(b.nome)
					_nota("%s, preso da un terrore cieco, fugge lontano." % b.nome)
		"pot":
			if b != null:
				var tolti: int = partita.dadi.tira(str(eff.get("pot", "3D6")))["totale"]
				b.caratteristiche["POT"] = maxi(b.car("POT") - tolti, 0)
				b.pm = mini(b.pm, b.car("POT") / 5)
				_nota("%s perde %d POT, risucchiato dall'Ultima Sillaba." % [b.nome, tolti])
				if b.car("POT") <= 0:
					immobili[b.nome] = 99
					_nota("%s crolla, svuotato di ogni volontà." % b.nome)
		"nebbia":
			var turni: int = 1
			for v in avversari:
				immobili[v.nome] = int(immobili.get(v.nome, 0)) + turni
			_nota("Una foschia densa e salmastra cala sullo scontro: nessuno vede più a un passo.")
		"vincola":
			if b != null and not da_creatura:
				fuggiti.append(b.nome)
				_nota("%s si ferma, vincolato: non combatterà più." % b.nome)
		_:
			_nota(str(inc.get("descrizione", inc.get("testo", ""))))
	if not str(eff.get("sanita_presenti", "")).is_empty():
		partita.applica([{"sanita": eff["sanita_presenti"], "chi": "presenti"}], investigatori[0] if not investigatori.is_empty() else null)
	if da_creatura and eff.has("sanita") and str(eff.get("tipo", "")) in ["blocca", "danno"] and b != null:
		partita.applica([{"sanita": str(eff["sanita"]), "chi": "attivo"}], b)


# --- La magia di GURPS ---------------------------------------------------

func _chiunque(nome: String) -> Investigatore:
	for chi in investigatori + creature + alleati:
		if chi.nome == nome:
			return chi
	return null


## Incantesimi che si possono lanciare adesso: per ciascuno l'energia minima
## e la massima, sui nemici, sui compagni o su se stessi.
func _opzioni_magia_gurps(inv: Investigatore) -> Array:
	var elenco: Array = []
	if partita.mana(inv) <= Partita.SENZA_MANA:
		return elenco
	for nome in inv.incantesimi:
		var inc: Dictionary = partita.incantesimo(nome)
		if not inc.get("combattimento", false) or not GurpsMagia.puo_lanciare(inv, inc, nome):
			continue
		var energie: Array = GurpsMagia.energie(inv, inc, nome)
		if energie.size() > 2:
			energie = [energie[0], energie[energie.size() - 1]]
		for voce in _bersagli_magia(inv, inc.get("effetto", {})):
			for e in energie:
				elenco.append({"azione": "incantesimo", "incantesimo": nome, "bersaglio": voce["nome"], "energia": e, "su": voce["su"], "a_tutti": voce["su"] != "nemico"})
	return elenco


func _bersagli_magia(inv: Investigatore, eff: Dictionary) -> Array:
	var amici: Array = investigatori.filter(func(m): return not m.morto and not fuggiti.has(m.nome))
	match str(eff.get("tipo", "")):
		"danno", "paura", "sonno", "stordisce", "malus":
			return creature_in_piedi().map(func(c): return {"nome": c.nome, "su": "nemico"})
		"tempesta", "buio":
			return [{"nome": "", "su": "tutti"}]
		"cura":
			return amici.filter(func(m): return m.pf < m.pf_max).map(func(m): return {"nome": m.nome, "su": "compagno"})
		"antidoto":
			return amici.filter(func(m): return int(veleno.get(m.nome, 0)) > 0).map(func(m): return {"nome": m.nome, "su": "compagno"})
		"risveglia":
			return amici.filter(func(m): return m.pf > 0 and (m.svenuto or m.stordito)).map(func(m): return {"nome": m.nome, "su": "compagno"})
		"evoca":
			return [{"nome": "", "su": "morto"}] if creature.any(func(c): return c.morto or c.svenuto) else []
		"invisibile":
			return [] if inv.magie.has("invisibile") else [{"nome": inv.nome, "su": "se"}]
	# Scudo, armatura, schivata: una volta sola per persona.
	return amici.filter(func(m): return m.puo_agire() and not m.magie.has("_" + str(eff.get("tipo", "")))).map(func(m): return {"nome": m.nome, "su": "compagno"})


## Il lancio in combattimento, di un personaggio o di una creatura.
func _lancia_gurps(chi: Investigatore, nome: String, b: Investigatore, energia: int, da_creatura: bool) -> void:
	var inc: Dictionary = partita.incantesimo(nome)
	var eff: Dictionary = inc.get("effetto", {})
	var tipo: String = str(eff.get("tipo", ""))
	var mod: int = partita.mana(chi) - int(chi.magie.get("malus", 0)) - int(chi.magie.get("attivi", 0))
	if tipo == "cura" and b != null:
		mod += GurpsMagia.malus_cura(b, nome, partita.minuti / 1440)
	var r: Dictionary = GurpsMagia.lancia(partita.dadi, chi, inc, nome, energia, mod)
	_nota("%s lancia %s%s (%s)" % [chi.nome, nome, " su %s" % b.nome if b != null and b != chi else "", r["spesa"]], r["tiro"])
	if not r["riuscito"]:
		_nota(r["testo"])
		return
	if int(inc.get("tempo", 1)) > 1:
		# Un incantesimo lungo impegna anche i turni dopo.
		immobili[chi.nome] = int(immobili.get(chi.nome, 0)) + int(inc["tempo"]) - 1
	if inc.has("resiste") and b != null:
		var tr: Dictionary = GurpsMagia.resiste(partita.dadi, r, b, str(inc["resiste"]))
		if tr["resiste"]:
			_nota("%s resiste all'incantesimo." % b.nome, tr["tiro"])
			return
	var gradi: int = GurpsMagia.gradi(eff, energia)
	var nemici: Array = attivi() if da_creatura else creature_in_piedi()
	match tipo:
		"danno":
			_danno_magico(chi, b, nome, eff, energia, da_creatura)
		"cura":
			_nota("%s recupera %d PF." % [b.nome, GurpsMagia.cura(b, nome, eff, energia, partita.minuti / 1440)])
		"antidoto":
			veleno.erase(b.nome)
			_nota("Il veleno lascia il corpo di %s." % b.nome)
		"risveglia":
			b.svenuto = false
			b.stordito = false
			_nota("%s riapre gli occhi." % b.nome)
		"paura":
			var p: Dictionary = GurpsPaura.tiro(partita.dadi, b, "0")
			if p["riuscito"]:
				_nota("%s vacilla, ma mantiene il sangue freddo." % b.nome)
			elif p["svenuto"]:
				b.svenuto = true
				_nota("%s crolla, sopraffatto dal terrore." % b.nome)
				_dopo_magia(b, da_creatura)
			else:
				b.stordito = true
				b.pm = maxi(b.pm - int(p["pa"]), 0)
				_nota("%s resta impietrito dal terrore." % b.nome)
		"sonno":
			if _tipo_di(b).get("non_vivente", false):
				_nota("%s non è vivo: il sonno non lo tocca." % b.nome)
			else:
				b.svenuto = true
				_nota("%s si addormenta di colpo." % b.nome)
				_dopo_magia(b, da_creatura)
		"stordisce":
			b.stordito = true
			_nota("%s resta stordito." % b.nome)
		"malus":
			b.magie["malus"] = maxi(int(b.magie.get("malus", 0)), int(eff.get("malus", 2)))
			if int(eff.get("ferma", 0)) > 0:
				immobili[b.nome] = int(immobili.get(b.nome, 0)) + int(eff["ferma"])
			_nota("%s combatte a -%d." % [b.nome, int(b.magie["malus"])])
		"tempesta", "buio":
			for n in nemici:
				n.magie["malus"] = maxi(int(n.magie.get("malus", 0)), int(eff.get("malus", 2)))
				if tipo == "tempesta" and not GurpsTiri.prova(partita.dadi, n.car("ST"))["riuscito"]:
					n.a_terra = true
					_nota("Il vento getta a terra %s." % n.nome)
			_nota("Tutti i nemici combattono a -%d." % int(eff.get("malus", 2)) if not da_creatura else "Il gruppo combatte a -%d." % int(eff.get("malus", 2)))
		"scudo":
			_addosso(chi, b, tipo, "difesa", gradi, "+%d a schivata e parata" % gradi)
		"schivata":
			var piu: int = int(eff.get("difesa", gradi))
			_addosso(chi, b, tipo, "schivata", piu, "+%d alla schivata" % piu)
		"armatura":
			_addosso(chi, b, tipo, "rd", gradi, "+%d RD" % gradi)
		"invisibile":
			chi.magie["invisibile"] = true
			_nota("%s svanisce alla vista." % chi.nome)
		"evoca":
			_evoca(chi)
		_:
			_nota(str(inc.get("descrizione", "")))


## Un incantesimo che resta: ognuno tenuto attivo pesa -1 sui lanci dopo (B237).
func _addosso(chi: Investigatore, b: Investigatore, tipo: String, chiave: String, valore: int, testo: String) -> void:
	b.magie[chiave] = int(b.magie.get(chiave, 0)) + valore
	b.magie["_" + tipo] = true
	chi.magie["attivi"] = int(chi.magie.get("attivi", 0)) + 1
	_nota("%s: %s fino alla fine dello scontro." % [b.nome, testo])


## Un proiettile magico si scaglia come un colpo (Attacco innato) e si puo'
## schivare; un tocco o altro danno va a segno da solo.
func _danno_magico(chi: Investigatore, b: Investigatore, nome: String, eff: Dictionary, energia: int, da_creatura: bool) -> void:
	var formula: String = GurpsMagia.formula_danno(eff, energia)
	var tipo_danno: String = str(eff.get("danno_tipo", "burn"))
	var fatto_di: Array = ["magia", "elettrico" if nome.to_lower().contains("fulmin") else "fuoco"] if tipo_danno == "burn" else (["magia", "acqua"] if nome.to_lower().contains("acqua") else ["magia"])
	var danno: int = 0
	var prova: Dictionary = {}
	if eff.get("proiettile", false):
		var r: Dictionary = Combattimento.spara(partita.dadi, chi, b, {"danno": formula, "tipo": tipo_danno, "natura": fatto_di, "abilita": GurpsMagia.PROIETTILE, "colpi_round": 1, "rinculo": 1}, {"colpi": 1})
		prova = r["colpi"][0]["tiro"]
		if not r["colpi"][0]["colpito"]:
			_nota("%s manca %s." % [nome, b.nome], prova)
			return
		danno = int(r["danno_totale"])
	else:
		danno = int(Combattimento.applica_danno(partita.dadi, b, Difese.riduci(b, {"natura": fatto_di, "danno": formula}, maxi(partita.dadi.tira(formula)["totale"], 1)), eff.get("ignora_rd", false), tipo_danno)["danno"])
	if danno > 0:
		_nota("%s colpisce %s: %d danni." % [nome, b.nome, danno], prova)
	else:
		_nota("%s colpisce %s, ma l'armatura regge." % [nome, b.nome], prova)
	_dopo_magia(b, da_creatura)
	if eff.get("esplode", false):
		# Chi e' a un passo dal bersaglio prende un terzo del danno (B414).
		for altro in (attivi() if da_creatura else creature_in_piedi()):
			if altro == b:
				continue
			var d: int = Difese.riduci(altro, {"natura": fatto_di, "danno": formula}, maxi(partita.dadi.tira(formula)["totale"], 1) / 3)
			var f: Dictionary = Combattimento.applica_danno(partita.dadi, altro, d, false, tipo_danno)
			if int(f["danno"]) > 0:
				_nota("L'esplosione investe %s: %d danni." % [altro.nome, f["danno"]])
				_dopo_magia(altro, da_creatura)


func _dopo_magia(b: Investigatore, da_creatura: bool) -> void:
	if da_creatura:
		_stato_investigatore(b)
	else:
		_caduta(b)


## Rialza un nemico abbattuto, che combatte da alleato fino alla fine.
func _evoca(chi: Investigatore) -> void:
	for c in creature:
		if not (c.morto or c.svenuto):
			continue
		var servo: Investigatore = Investigatore.crea({"nome": "Il corpo di %s" % c.nome, "caratteristiche": {"ST": maxi(c.car("ST"), 8), "DX": 9, "IQ": 6, "HT": 12},
			"abilita": {"Rissa": 12}, "speciali": {"non_sviene": true}}, partita.ambientazione)
		if alleati.any(func(a): return a.nome == servo.nome):
			continue
		servo.set_meta("arma", {"danno": "thr", "tipo": "cr", "abilita": "Rissa", "mischia": true})
		alleati.append(servo)
		c.morto = true
		_nota("%s si rialza, gli occhi spenti, e obbedisce a %s." % [servo.nome, chi.nome])
		return


## Una creatura che conosce incantesimi: in media un turno su due ne lancia uno.
func _forse_lancia_gurps(c: Investigatore, bersaglio: Investigatore) -> bool:
	if partita.mana(bersaglio) <= Partita.SENZA_MANA:
		return false
	var possibili: Array = []
	for nome_inc in _tipo_di(c).get("incantesimi", []):
		var nome: String = str(nome_inc)
		var inc: Dictionary = partita.incantesimo(nome)
		var tipo: String = str(inc.get("effetto", {}).get("tipo", ""))
		if not inc.get("combattimento", false) or tipo in ["antidoto", "risveglia", "evoca"] or not GurpsMagia.puo_lanciare(c, inc, nome):
			continue
		if (tipo == "cura" and c.pf * 2 > c.pf_max) or c.magie.has("_" + tipo) or (tipo == "invisibile" and c.magie.has("invisibile")) \
				or (tipo in ["malus", "buio", "tempesta"] and bersaglio.magie.has("malus")):
			continue
		possibili.append(nome)
	if possibili.is_empty() or _caso.randf() >= float(_tipo_di(c).get("probabilita_incantesimo", 0.5)):
		return false
	_lanciato[c.nome] = true
	var scelto: String = possibili[_caso.randi_range(0, possibili.size() - 1)]
	var inc: Dictionary = partita.incantesimo(scelto)
	var su_di_se: bool = str(inc["effetto"]["tipo"]) in ["cura", "scudo", "schivata", "armatura", "invisibile"]
	var a_tutti: bool = str(inc["effetto"]["tipo"]) in ["buio", "tempesta"]
	var energie: Array = GurpsMagia.energie(c, inc, scelto)
	_lancia_gurps(c, scelto, null if a_tutti else (c if su_di_se else bersaglio), energie[_caso.randi_range(0, energie.size() - 1)], true)
	return true


## Un round di tormento: danni (fissi o in crescendo), forse un tiro per
## liberarsi. Restituisce true se la vittima, paralizzata, perde il turno.
func _subisci_tormento(v: Investigatore) -> bool:
	var t: Dictionary = tormenti[v.nome]
	var eff: Dictionary = t["effetto"]
	var formula: String = str(eff.get("danno", "1D3"))
	if eff.has("sequenza"):
		var seq: Array = eff["sequenza"]
		formula = str(seq[mini(int(t["giro"]), seq.size() - 1)])
	var punti: int = partita.dadi.tira(formula)["totale"]
	var f: Dictionary = Combattimento.applica_danno(partita.dadi, v, punti, true)
	_nota("%s subisce %d danni dall'incantesimo di %s" % [v.nome, f["danno"], t["da"]])
	if creature.has(v):
		_caduta(v)
	else:
		_stato_investigatore(v)
	t["giro"] = int(t["giro"]) + 1
	t["turni"] = int(t["turni"]) - 1
	var finito_qui: bool = t["turni"] <= 0 or not v.puo_agire()
	if not finito_qui and not str(eff.get("fuga", "")).is_empty():
		var r: Dictionary = Prove.tiro_abilita(partita.dadi, v.car(str(eff["fuga"])), Prove.ESTREMO)
		if r["riuscito"]:
			finito_qui = true
			_nota("%s si libera dall'incantesimo." % v.nome, r)
	# Se chi lo lancia e' a terra, il tormento finisce.
	var autore: Investigatore = _creatura(t["da"]) if _creatura(t["da"]) != null else _investigatore(t["da"])
	if autore != null and not autore.puo_agire():
		finito_qui = true
	if finito_qui:
		tormenti.erase(v.nome)
		return false
	return bool(eff.get("blocca", false)) or not v.puo_agire()


func _libera(inv: Investigatore, nome_creatura: String) -> void:
	var regola: Dictionary = _tipo_di(_creatura(nome_creatura)).get("speciali", {}).get("avvinghiare", {}).get("liberarsi", {})
	var r: Dictionary = Prove.tiro_abilita(partita.dadi, inv.valore(regola.get("abilita", "FOR")), Prove.ARDUO, 0, _limita(penalita_di(inv, false)))
	if r["riuscito"]:
		avvinghiati.erase(nome_creatura)
	_nota("%s cerca di staccare %s: %s" % [inv.nome, nome_creatura, "riuscito" if r["riuscito"] else "fallito"], r)


func _fuggi(inv: Investigatore) -> void:
	if inv.effetto("non_fugge") > 0:
		var a: Dictionary = GurpsTiri.prova(partita.dadi, 12)
		if not a["riuscito"]:
			_nota("%s vorrebbe ritirarsi, ma il sangue gli ribolle e resta a combattere (Autocontrollo: %d su 12)" % [inv.nome, a["tiro"]])
			return
	var inseguitore: Investigatore = creature_in_piedi()[0]
	var r: Dictionary = Prove.contrastato(partita.dadi, inv.car("DES"), inseguitore.car("DES"), {"penalita": _limita(penalita_di(inv, false))})
	if r["vincitore"] == "a":
		fuggiti.append(inv.nome)
		partita.posizioni[inv.nome] = definizione["ritirata"].get("verso", partita.luogo_di(inv))
		_nota("%s riesce a fuggire" % inv.nome, r)
	else:
		_nota("%s non riesce a fuggire" % inv.nome, r)


## "" oppure ", ma lo scalfisce appena": quando la natura della creatura conta.
func _come_regge(c: Investigatore, arma: Dictionary) -> String:
	var come: String = Difese.racconta(c, arma)
	return "" if come.is_empty() else ", " + come


## Un colpo a segno che non fa niente: per la corazza, o perche' quell'arma non lo tocca.
func _regge(c: Investigatore, inv: Investigatore, arma: Dictionary, corazza: String, r: Dictionary) -> void:
	if Difese.effetto(c, arma) == "niente":
		_nota("%s va a segno, e %s non se ne accorge neanche. Contro di lui le armi così non servono: ci vuole altro%s." % ["Il colpo di %s" % inv.nome, c.nome, ", oppure bisogna andarsene" if definizione.has("ritirata") else ""], r)
		return
	_racconta("assorbito", c, inv, corazza, r)


func _caduta(c: Investigatore) -> void:
	if not c.puo_agire():
		avvinghiati.erase(c.nome)
		_racconta("abbattuto", c, null)


## Una frase dalla narrazione della creatura, con i fatti di gioco fra parentesi.
func _racconta(chiave: String, c: Investigatore, inv: Investigatore, fatti: String = "", dettagli: Dictionary = {}) -> void:
	var frasi: Array = _tipo_di(c).get("narrazione", {}).get(chiave, FRASI.get(chiave, ["{c}"]))
	var frase: String = str(frasi[_caso.randi_range(0, frasi.size() - 1)])
	frase = frase.replace("{c}", c.nome).replace("{i}", inv.nome if inv != null else "")
	_nota(frase + (" (%s)" % fatti if not fatti.is_empty() else ""), dettagli)


func _stato_investigatore(inv: Investigatore) -> void:
	if inv.morto:
		_nota("%s non si rialza più." % inv.nome)
	elif inv.morente:
		_nota("%s è a terra in una pozza di sangue: sta morendo." % inv.nome)
	elif inv.svenuto:
		_nota("%s perde i sensi." % inv.nome)


func _arma(inv: Investigatore, id_arma: String) -> Dictionary:
	for voce in armi_di(inv):
		if voce["id"] == id_arma:
			return voce["arma"]
	return partita.ambientazione.arma("disarmato")


func _investigatore(nome_inv: String) -> Investigatore:
	for inv in investigatori:
		if inv.nome == nome_inv:
			return inv
	return null


func _creatura(nome_creatura: String) -> Investigatore:
	for c in creature:
		if c.nome == nome_creatura:
			return c
	return null


func _nota(testo: String, dettagli: Dictionary = {}) -> void:
	partita._scrivi("scontro", testo, {"round": numero_round, "dettagli": dettagli})
