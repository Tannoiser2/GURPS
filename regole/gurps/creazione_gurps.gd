class_name GurpsCreazione
extends RefCounted
## Creazione di un personaggio GURPS a punti (B10): un budget (75 per gente
## comune, 150 per eroi...), attributi, caratteristiche secondarie,
## vantaggi e svantaggi (al massimo -50 punti), abilita'. Un modello di
## partenza riempie tutto con una distribuzione sensata, che poi si cambia.

const MODELLI := {
	"Investigatore": {"attributi": {"ST": 10, "DX": 11, "IQ": 12, "HT": 11}, "extra": {"Per": 1},
		"abilita": {"Criminologia": 4, "Osservazione": 4, "Ricerca": 2, "Interrogare": 2, "Armi da fuoco (Pistola)": 2, "Rissa": 1,
			"Psicologia": 2, "Guidare (Automobile)": 1, "Pronto soccorso": 1, "Furtività": 1, "Legge": 1},
		"vantaggi": ["Sensi Acuti"], "oggetti": ["Revolver .38"], "svantaggi": ["Curiosità"]},
	"Studioso": {"attributi": {"ST": 9, "DX": 10, "IQ": 13, "HT": 10}, "extra": {},
		"abilita": {"Ricerca": 4, "Storia": 4, "Occultismo": 4, "Lingue": 2, "Archeologia": 2, "Antropologia": 2, "Scrittura": 1, "Osservazione": 1, "Pronto soccorso": 1},
		"vantaggi": ["Memoria Fotografica"], "svantaggi": ["Curiosità"]},
	"Soldato": {"attributi": {"ST": 12, "DX": 12, "IQ": 10, "HT": 12}, "extra": {"PF": 1},
		"abilita": {"Armi da fuoco (Fucile)": 4, "Armi da fuoco (Pistola)": 2, "Rissa": 2, "Coltello": 2, "Tattica": 2, "Pronto soccorso": 1,
			"Sopravvivenza": 1, "Furtività": 2, "Lanciare": 1, "Osservazione": 1},
		"vantaggi": ["Riflessi da Combattimento"], "oggetti": ["Fucile a otturatore 7.62mm", "Coltello da combattimento"], "svantaggi": ["Senso del Dovere"]},
	"Medico": {"attributi": {"ST": 10, "DX": 11, "IQ": 13, "HT": 10}, "extra": {},
		"abilita": {"Medicina": 8, "Pronto soccorso": 2, "Diagnosi": 4, "Farmacia": 2, "Psicologia": 2, "Chimica": 1, "Osservazione": 1},
		"vantaggi": [], "svantaggi": ["Pacifismo (Riluttante a Uccidere)"]},
	"Ladro": {"attributi": {"ST": 10, "DX": 13, "IQ": 11, "HT": 10}, "extra": {"Per": 1},
		"abilita": {"Scassinare": 4, "Furtività": 4, "Borseggio": 2, "Bassifondi": 2, "Coltello": 2, "Arrampicarsi": 2, "Raggirare": 1, "Osservazione": 1},
		"vantaggi": ["Fortuna"], "oggetti": ["Pugnale"], "svantaggi": ["Avidità"]},
	"Mago": {"attributi": {"ST": 9, "DX": 10, "IQ": 13, "HT": 11}, "extra": {"PA": 3},
		"abilita": {"Taumatologia": 2, "Occultismo": 2, "Ricerca": 1, "Attacco innato (Proiettile)": 4, "Osservazione": 1, "Psicologia": 1,
			"Accendi fuoco": 1, "Crea fuoco": 1, "Palla di fuoco": 4, "Guarigione minore": 1, "Risveglio": 1, "Scudo magico": 1, "Armatura magica": 1,
			"Luce": 1, "Rileva magia": 1, "Paura": 1, "Sonno": 2, "Accelerazione": 1},
		"vantaggi": ["Talento Magico 2"], "oggetti": ["Bastone"], "svantaggi": ["Curiosità", "Ossessione Lunga"]},
}

var amb: Ambientazione
var budget: int = 150
var nome: String = ""
var modello: String = ""
var attributi := {"ST": 10, "DX": 10, "IQ": 10, "HT": 10}
var extra := {"PF": 0, "Vol": 0, "Per": 0, "PA": 0, "Movimento": 0}
var abilita_punti: Dictionary = {}
var vantaggi: Array = []    # nomi
var svantaggi: Array = []
var trascorsi: Dictionary = {}
var oggetti: Array = []
var pedina: String = ""


func _init(ambientazione: Ambientazione) -> void:
	amb = ambientazione


func catalogo() -> Dictionary:
	return amb.dati.get("vantaggi", {})


func grimorio() -> Dictionary:
	return amb.dati.get("grimorio", {})


## Il Talento Magico comprato (0-3), -1 se non c'e'.
func talento() -> int:
	var t: int = -1
	for v in vantaggi:
		t = maxi(t, int(catalogo().get(v, {}).get("altro", {}).get("magia", -1)))
	return t


## Che cosa manca per imparare un incantesimo ("" se si puo').
func manca_per(incantesimo: String) -> String:
	if talento() < 0:
		return "Serve il vantaggio Talento Magico."
	var mancano: Array = grimorio().get(incantesimo, {}).get("prerequisiti", []).filter(func(p): return int(abilita_punti.get(p, 0)) <= 0)
	return "" if mancano.is_empty() else "Prima serve: %s." % ", ".join(mancano)


## Toglie gli incantesimi rimasti senza talento o senza prerequisito.
func _pota_incantesimi() -> void:
	var cambiato: bool = true
	while cambiato:
		cambiato = false
		for n in abilita_punti.keys():
			if grimorio().has(n) and not manca_per(n).is_empty():
				abilita_punti.erase(n)
				cambiato = true


func definizione_abilita(nome_abilita: String) -> Dictionary:
	if grimorio().has(nome_abilita):
		return {"attributo": "IQ", "difficolta": "D", "predefinito": false}
	return amb.abilita_base().get(nome_abilita, {"attributo": "IQ", "difficolta": "M"})


func applica_modello(nome_modello: String) -> void:
	var m: Dictionary = MODELLI.get(nome_modello, {})
	if m.is_empty():
		return
	modello = nome_modello
	attributi = m["attributi"].duplicate()
	extra = {"PF": 0, "Vol": 0, "Per": 0, "PA": 0, "Movimento": 0}
	for k in m.get("extra", {}):
		extra[k] = int(m["extra"][k])
	abilita_punti = {}
	for k in m["abilita"]:
		if amb.abilita_base().has(k) or grimorio().has(k):
			abilita_punti[k] = int(m["abilita"][k])
	vantaggi = m.get("vantaggi", []).filter(func(v): return catalogo().has(v))
	svantaggi = m.get("svantaggi", []).filter(func(v): return catalogo().has(v))
	oggetti = m.get("oggetti", []).duplicate()


# --- Valori -------------------------------------------------------------------

func attributo(sigla: String) -> int:
	match sigla:
		"Vol": return int(attributi["IQ"]) + int(extra["Vol"])
		"Per": return int(attributi["IQ"]) + int(extra["Per"])
	return int(attributi.get(sigla, 10))


func pf() -> int:
	return int(attributi["ST"]) + int(extra["PF"])

func pa() -> int:
	return int(attributi["HT"]) + int(extra["PA"])

func velocita() -> float:
	return (int(attributi["HT"]) + int(attributi["DX"])) / 4.0

func movimento() -> int:
	return int(floor(velocita())) + int(extra["Movimento"])

func schivata() -> int:
	var piu: int = 0
	for t in vantaggi + svantaggi:
		var e: Dictionary = catalogo().get(t, {}).get("effetti", {})
		piu += int(e.get("difesa", 0)) + int(e.get("schivata", 0))
	return int(floor(velocita())) + 3 + piu


func livello(nome_abilita: String) -> int:
	var d: Dictionary = definizione_abilita(nome_abilita)
	var punti: int = int(abilita_punti.get(nome_abilita, 0))
	var attr: int = attributo(str(d.get("attributo", "IQ")))
	if punti > 0:
		return attr + GurpsPersonaggio.relativo(str(d.get("difficolta", "M")), punti) + (maxi(talento(), 0) if grimorio().has(nome_abilita) else 0)
	if d.get("predefinito", true) and GurpsPersonaggio.PREDEFINITO.has(str(d.get("difficolta", "M"))):
		return attr - int(GurpsPersonaggio.PREDEFINITO[str(d["difficolta"])])
	return 0


## Il livello che si usa in gioco: con quello che aggiungono i vantaggi.
func livello_totale(nome_abilita: String) -> int:
	var l: int = livello(nome_abilita)
	if l > 0:
		for t in vantaggi + svantaggi:
			l += int(catalogo().get(t, {}).get("bonus_abilita", {}).get(nome_abilita, 0))
	return l


# --- Punti --------------------------------------------------------------------

func costo_attributi() -> int:
	return (int(attributi["ST"]) - 10) * 10 + (int(attributi["DX"]) - 10) * 20 + (int(attributi["IQ"]) - 10) * 20 + (int(attributi["HT"]) - 10) * 10


func costo_secondarie() -> int:
	return int(extra["PF"]) * 2 + int(extra["Vol"]) * 5 + int(extra["Per"]) * 5 + int(extra["PA"]) * 3 + int(extra["Movimento"]) * 5


func costo_tratto(n: String) -> int:
	return int(catalogo().get(n, {}).get("punti", 0))


func costo_vantaggi() -> int:
	var t: int = 0
	for v in vantaggi:
		t += costo_tratto(v)
	return t


func costo_svantaggi() -> int:
	var t: int = 0
	for v in svantaggi:
		t += costo_tratto(v)
	return t


func costo_abilita() -> int:
	var t: int = 0
	for k in abilita_punti:
		t += int(abilita_punti[k])
	return t


func spesi() -> int:
	return costo_attributi() + costo_secondarie() + costo_vantaggi() + costo_svantaggi() + costo_abilita()


func restano() -> int:
	return budget - spesi()


## Cambia un attributo (da 7 a 16 in creazione) o una secondaria (da -3 a +3).
func cambia(sigla: String, di: int) -> bool:
	if attributi.has(sigla):
		var nuovo: int = int(attributi[sigla]) + di
		if nuovo < 7 or nuovo > 16:
			return false
		attributi[sigla] = nuovo
		return true
	if extra.has(sigla):
		var n: int = int(extra[sigla]) + di
		if n < -3 or n > 3:
			return false
		extra[sigla] = n
		return true
	return false


## I punti di un'abilita' seguono la scala 1, 2, 4, 8, 12, 16...
func cambia_abilita(nome_abilita: String, verso: int) -> void:
	var scala: Array = [0, 1, 2, 4, 8, 12, 16, 20, 24]
	var ora: int = int(abilita_punti.get(nome_abilita, 0))
	if verso > 0 and ora == 0 and grimorio().has(nome_abilita) and not manca_per(nome_abilita).is_empty():
		return
	var i: int = scala.find(ora)
	if i < 0:
		i = 0
	i = clampi(i + verso, 0, scala.size() - 1)
	if scala[i] == 0:
		abilita_punti.erase(nome_abilita)
	else:
		abilita_punti[nome_abilita] = scala[i]
	_pota_incantesimi()


const MASSIMO_ARMI := 4

func armi() -> Array:
	return oggetti.filter(func(o): return not amb.arma_per_nome(str(o)).is_empty())


func scambia_arma(n: String) -> void:
	if oggetti.has(n):
		oggetti.erase(n)
	elif armi().size() < MASSIMO_ARMI:
		oggetti.append(n)


func scambia_tratto(n: String) -> void:
	var tipo: String = str(catalogo().get(n, {}).get("tipo", ""))
	var elenco: Array = svantaggi if tipo == "svantaggio" else vantaggi
	if elenco.has(n):
		elenco.erase(n)
	else:
		if n.begins_with("Talento Magico"):
			# Un Talento Magico alla volta: il nuovo prende il posto del vecchio.
			for altro in elenco.filter(func(v): return str(v).begins_with("Talento Magico")):
				elenco.erase(altro)
		elenco.append(n)
	_pota_incantesimi()


## Riapre una scheda gia' salvata per spendere i punti guadagnati: il
## budget e' quanto era stato speso piu' i punti liberi.
var _resto_scheda: Dictionary = {}

func carica(dati: Dictionary) -> void:
	_resto_scheda = dati.duplicate(true)
	nome = str(dati.get("nome", ""))
	modello = str(dati.get("professione", ""))
	for k in ["ST", "DX", "IQ", "HT"]:
		attributi[k] = int(dati.get("caratteristiche", {}).get(k, 10))
	for k in extra:
		extra[k] = int(dati.get("extra", {}).get(k, 0))
	abilita_punti = dati.get("punti_abilita", {}).duplicate()
	vantaggi = []
	svantaggi = []
	for t in dati.get("tratti", []):
		var n: String = str(t.get("nome", ""))
		if str(catalogo().get(n, {}).get("tipo", "")) == "svantaggio":
			svantaggi.append(n)
		elif catalogo().has(n):
			vantaggi.append(n)
	trascorsi = dati.get("trascorsi", {}).duplicate()
	oggetti = dati.get("oggetti", []).duplicate()
	pedina = str(dati.get("pedina", ""))
	budget = int(dati.get("punti_personaggio", spesi())) + int(dati.get("punti_liberi", 0))


## Che cosa impedisce di salvare.
func mancanze() -> Array:
	var m: Array = []
	if nome.strip_edges().is_empty():
		m.append("Manca il nome.")
	if restano() < 0:
		m.append("Hai speso %d punti più del budget." % -restano())
	if costo_svantaggi() < int(amb.dati.get("limite_svantaggi", -50)):
		m.append("Gli svantaggi non possono valere più di %d punti." % -int(amb.dati.get("limite_svantaggi", -50)))
	return m


## La scheda per Investigatore.crea.
func scheda() -> Dictionary:
	var abilita: Dictionary = {}
	for k in abilita_punti:
		abilita[k] = livello(k)
	var tratti: Array = []
	for v in vantaggi + svantaggi:
		tratti.append({"nome": v, "punti": costo_tratto(v)})
	var base: Dictionary = _resto_scheda.duplicate(true)
	# Riaprendo una scheda le ferite e lo stato restano quelli di prima.
	for k in ["caratteristiche", "abilita", "punti_abilita", "tratti", "punti_personaggio", "punti_liberi", "extra", "pf_max", "pa_max", "movimento"]:
		base.erase(k)
	return base.merged({"nome": nome.strip_edges(), "professione": modello, "caratteristiche": attributi.duplicate(),
		"extra": extra.duplicate(), "abilita": abilita, "punti_abilita": abilita_punti.duplicate(),
		"incantesimi": abilita_punti.keys().filter(func(k): return grimorio().has(k)),
		"tratti": tratti, "punti_personaggio": spesi(), "punti_liberi": maxi(restano(), 0),
		"oggetti": oggetti.duplicate(), "trascorsi": trascorsi.duplicate(), "pedina": pedina, "creato": true, "sistema": "gurps"}, true)
