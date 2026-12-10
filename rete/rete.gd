class_name Rete
extends Node
## Collegamento a Firebase via REST: accesso anonimo, ingresso in una stanza
## con il codice, lettura dell'avventura, salvataggio della partita.
##
## La configurazione sta in res://rete/firebase.json. Sono identificativi
## pubblici del progetto Firebase, non segreti: la protezione la fanno le
## regole del database.

const CONFIGURAZIONE := "res://rete/firebase.json"
const RICORDO := "user://rete.json"

var configurazione: Dictionary = {}
var uid: String = ""
var _gettone: String = ""
var _rinnovo: String = ""
var ultimo_errore: String = ""
## L'account con email e password, se questo dispositivo ci e' entrato:
## la stessa identita' su tutti i dispositivi, senza codici.
var email: String = ""


func _init(config: Dictionary = {}) -> void:
	configurazione = config
	if configurazione.is_empty():
		var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIGURAZIONE))
		if typeof(letto) == TYPE_DICTIONARY:
			configurazione = letto
	var ricordo: Variant = JSON.parse_string(FileAccess.get_file_as_string(RICORDO)) if FileAccess.file_exists(RICORDO) else null
	if typeof(ricordo) == TYPE_DICTIONARY:
		email = str(ricordo.get("email", ""))


func configurata() -> bool:
	return not str(configurazione.get("database_url", "")).is_empty() and not str(configurazione.get("api_key", "")).is_empty()


## Accesso anonimo. Lo stesso dispositivo ritrova la propria identita' anche
## nei giorni seguenti, cosi' rientra nelle stanze di cui e' gia' membro.
func accedi() -> bool:
	if not _gettone.is_empty():
		return true
	var ricordo: Variant = JSON.parse_string(FileAccess.get_file_as_string(RICORDO)) if FileAccess.file_exists(RICORDO) else null
	if typeof(ricordo) == TYPE_DICTIONARY and ricordo.get("database_url", "") == configurazione.get("database_url", ""):
		_rinnovo = ricordo.get("rinnovo", "")
		uid = ricordo.get("uid", "")
		email = ricordo.get("email", "")
		if not _rinnovo.is_empty() and await _rinnova():
			return true
	var r: Dictionary = await _richiesta("%s/accounts:signUp?key=%s" % [configurazione["auth_url"], configurazione["api_key"]], HTTPClient.METHOD_POST, {"returnSecureToken": true})
	if not r["ok"] or typeof(r["dati"]) != TYPE_DICTIONARY:
		ultimo_errore = "Accesso non riuscito (risposta %d, esito %d). È attivo l'accesso anonimo?" % [r["codice"], r.get("esito", -1)]
		return false
	_gettone = r["dati"].get("idToken", "")
	_rinnovo = r["dati"].get("refreshToken", "")
	uid = r["dati"].get("localId", "")
	_ricorda()
	return not _gettone.is_empty()


func _rinnova() -> bool:
	var r: Dictionary = await _richiesta("%s/token?key=%s" % [configurazione["token_url"], configurazione["api_key"]], HTTPClient.METHOD_POST, {"grant_type": "refresh_token", "refresh_token": _rinnovo})
	if not r["ok"] or typeof(r["dati"]) != TYPE_DICTIONARY:
		_gettone = ""
		return false
	_gettone = r["dati"].get("id_token", "")
	_rinnovo = r["dati"].get("refresh_token", _rinnovo)
	uid = r["dati"].get("user_id", uid)
	_ricorda()
	return not _gettone.is_empty()


func _ricorda() -> void:
	var file := FileAccess.open(RICORDO, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"database_url": configurazione.get("database_url", ""), "uid": uid, "rinnovo": _rinnovo, "email": email}))


# --- Account con email e password -------------------------------------------------

const ERRORI_ACCOUNT := {
	"EMAIL_EXISTS": "Esiste già un account con questa email: usa Accedi.",
	"WEAK_PASSWORD": "La password deve avere almeno 6 caratteri.",
	"INVALID_EMAIL": "L'indirizzo email non è valido.",
	"MISSING_PASSWORD": "Scrivi una password.",
	"EMAIL_NOT_FOUND": "Email o password sbagliate.",
	"INVALID_PASSWORD": "Email o password sbagliate.",
	"INVALID_LOGIN_CREDENTIALS": "Email o password sbagliate.",
	"USER_DISABLED": "Questo account è stato disattivato.",
	"OPERATION_NOT_ALLOWED": "In Firebase non è attivo l'accesso con email e password (Authentication, Metodo di accesso, Email/password).",
	"TOO_MANY_ATTEMPTS_TRY_LATER": "Troppi tentativi: riprova tra qualche minuto.",
}


func _errore_account(r: Dictionary) -> String:
	var messaggio: String = ""
	if typeof(r.get("dati")) == TYPE_DICTIONARY:
		messaggio = str(r["dati"].get("error", {}).get("message", ""))
	for chiave in ERRORI_ACCOUNT:
		if messaggio.begins_with(chiave):
			# Il dettaglio di Firebase dopo " : " aiuta a capire che cosa e' successo.
			if chiave == "OPERATION_NOT_ALLOWED" and messaggio.contains(" : "):
				return "Firebase non lo permette: %s" % messaggio.get_slice(" : ", 1)
			return ERRORI_ACCOUNT[chiave]
	return "Non è andata (%s)." % (messaggio if not messaggio.is_empty() else str(r.get("codice", 0)))


## Trasforma l'identita' di questo dispositivo in un account: tutto quello
## che c'e' (investigatori, ruolo di Custode, stanze) resta com'e'.
func crea_account(indirizzo: String, password: String) -> bool:
	ultimo_errore = ""
	if not await accedi():
		return false
	# signUp con l'idToken dell'utente anonimo gli collega email e password
	# (stesso uid). accounts:update non va: con la protezione dall'enumerazione
	# delle email, attiva di serie in Firebase, risponde OPERATION_NOT_ALLOWED.
	var r: Dictionary = await _richiesta("%s/accounts:signUp?key=%s" % [configurazione["auth_url"], configurazione["api_key"]], HTTPClient.METHOD_POST,
		{"idToken": _gettone, "email": indirizzo.strip_edges(), "password": password, "returnSecureToken": true})
	if not r["ok"] or typeof(r["dati"]) != TYPE_DICTIONARY:
		ultimo_errore = _errore_account(r)
		return false
	_gettone = str(r["dati"].get("idToken", _gettone))
	_rinnovo = str(r["dati"].get("refreshToken", _rinnovo))
	email = indirizzo.strip_edges()
	_ricorda()
	return true


## Entra in un account esistente. Quello che questo dispositivo aveva prima
## (investigatori, partita in solitaria, stanze, ruolo di Custode) passa
## all'account, cosi' non si perde niente.
func entra_account(indirizzo: String, password: String) -> bool:
	ultimo_errore = ""
	if not await accedi():
		return false
	var vecchio := {"gettone": _gettone, "uid": uid, "rinnovo": _rinnovo, "archivio": await archivio()}
	var r: Dictionary = await _richiesta("%s/accounts:signInWithPassword?key=%s" % [configurazione["auth_url"], configurazione["api_key"]], HTTPClient.METHOD_POST,
		{"email": indirizzo.strip_edges(), "password": password, "returnSecureToken": true})
	if not r["ok"] or typeof(r["dati"]) != TYPE_DICTIONARY:
		ultimo_errore = _errore_account(r)
		return false
	var nuovo := {"gettone": str(r["dati"].get("idToken", "")), "uid": str(r["dati"].get("localId", "")), "rinnovo": str(r["dati"].get("refreshToken", ""))}
	email = indirizzo.strip_edges()
	if nuovo["uid"] == vecchio["uid"]:
		_ricorda()
		return true
	# Il nuovo archivio: quello dell'account.
	_gettone = nuovo["gettone"]
	uid = nuovo["uid"]
	_rinnovo = nuovo["rinnovo"]
	_archivio = ""
	var arrivo: String = await archivio()
	# Con la vecchia identita': che cosa c'era, e chi era il Custode.
	_gettone = vecchio["gettone"]
	uid = vecchio["uid"]
	_archivio = vecchio["archivio"]
	var schede: Dictionary = {}
	var letto: Dictionary = await leggi("archivi/%s/investigatori" % vecchio["archivio"])
	if letto["ok"] and typeof(letto["dati"]) == TYPE_DICTIONARY:
		schede = letto["dati"]
	var solitaria: Dictionary = await leggi("archivi/%s/solitaria" % vecchio["archivio"])
	var stanze: Dictionary = await leggi("archivi/%s/stanze" % vecchio["archivio"])
	var principale: Dictionary = await leggi("custode_principale")
	if principale["ok"] and str(principale["dati"]) in [vecchio["uid"], vecchio["archivio"]]:
		await scrivi("custode_principale", arrivo)
	await _dati("archivi/%s/dispositivi/%s" % [vecchio["archivio"], vecchio["uid"]], HTTPClient.METHOD_DELETE, null)
	# Con l'account: si porta dentro tutto, senza cancellare niente.
	_gettone = nuovo["gettone"]
	uid = nuovo["uid"]
	_rinnovo = nuovo["rinnovo"]
	_archivio = arrivo
	_ricorda()
	var presenti: Dictionary = await leggi("archivi/%s/investigatori" % arrivo)
	var gia: Dictionary = presenti["dati"] if presenti["ok"] and typeof(presenti["dati"]) == TYPE_DICTIONARY else {}
	for id in schede:
		var mia: Variant = JSON.parse_string(str(gia.get(id, "")))
		var sua: Variant = JSON.parse_string(str(schede[id]))
		if typeof(sua) != TYPE_DICTIONARY:
			continue
		if typeof(mia) != TYPE_DICTIONARY or float(sua.get("aggiornato", 0)) > float(mia.get("aggiornato", 0)):
			await scrivi("archivi/%s/investigatori/%s" % [arrivo, id], schede[id])
	if solitaria["ok"]:
		var mia_partita: Dictionary = await leggi("archivi/%s/solitaria" % arrivo)
		var a: Variant = JSON.parse_string(str(solitaria["dati"]))
		var b: Variant = JSON.parse_string(str(mia_partita["dati"])) if mia_partita["ok"] else null
		if typeof(a) == TYPE_DICTIONARY and (typeof(b) != TYPE_DICTIONARY or float(a.get("aggiornato", 0)) > float(b.get("aggiornato", 0))):
			await scrivi("archivi/%s/solitaria" % arrivo, solitaria["dati"])
	if stanze["ok"] and typeof(stanze["dati"]) == TYPE_DICTIONARY:
		for codice in stanze["dati"]:
			await scrivi("archivi/%s/stanze/%s" % [arrivo, codice], stanze["dati"][codice])
	return true


## Esce dall'account: il dispositivo torna anonimo (e vuoto online).
func esci_account() -> void:
	_gettone = ""
	_rinnovo = ""
	uid = ""
	email = ""
	_archivio = ""
	if FileAccess.file_exists(RICORDO):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RICORDO))


## Per il Custode: gli investigatori di tutti gli archivi, per ritrovare
## quelli rimasti su un dispositivo dimenticato. [{scheda, archivio, dispositivi}]
func investigatori_di_tutti() -> Array:
	var elenco: Array = []
	var r: Dictionary = await _dati("archivi", HTTPClient.METHOD_GET, null, "&shallow=true")
	if not r["ok"] or typeof(r["dati"]) != TYPE_DICTIONARY:
		ultimo_errore = "Non riesco a leggere gli archivi (%d). Hai incollato le regole nuove?" % r["codice"]
		return elenco
	for a in r["dati"]:
		var schede: Dictionary = await leggi("archivi/%s/investigatori" % a)
		if not schede["ok"] or typeof(schede["dati"]) != TYPE_DICTIONARY:
			continue
		var nomi: Array = []
		var disp: Dictionary = await leggi("archivi/%s/dispositivi" % a)
		if disp["ok"] and typeof(disp["dati"]) == TYPE_DICTIONARY:
			for d in disp["dati"].values():
				nomi.append(str(d.get("nome", "")))
		for id in schede["dati"]:
			var s: Variant = JSON.parse_string(str(schede["dati"][id]))
			if typeof(s) == TYPE_DICTIONARY and not s.get("eliminato", false):
				elenco.append({"scheda": s, "archivio": a, "dispositivi": ", ".join(nomi)})
	elenco.sort_custom(func(x, y): return float(x["scheda"].get("aggiornato", 0)) > float(y["scheda"].get("aggiornato", 0)))
	return elenco


## Entra in una stanza. Restituisce {"ok", "avventura", "mappe", "partita", "titolo"}.
func entra(codice: String, nome: String) -> Dictionary:
	ultimo_errore = ""
	codice = codice.strip_edges().to_upper()
	if codice.is_empty():
		ultimo_errore = "Scrivi il codice della stanza."
		return {"ok": false}
	if not await accedi():
		return {"ok": false}
	var base: String = "stanze/%s" % codice
	# Chi e' gia' membro legge subito; gli altri prima si iscrivono.
	var stanza: Dictionary = await leggi(base)
	if not stanza["ok"]:
		var iscrizione: Dictionary = await scrivi("%s/membri/%s" % [base, uid], {"nome": nome.left(40)})
		if not iscrizione["ok"]:
			ultimo_errore = "Codice sbagliato, oppure la stanza è chiusa ai nuovi ingressi."
			return {"ok": false}
		stanza = await leggi(base)
	if not stanza["ok"] or typeof(stanza["dati"]) != TYPE_DICTIONARY:
		ultimo_errore = "La stanza non risponde."
		return {"ok": false}
	var dati: Dictionary = stanza["dati"]
	if not dati.get("membri", {}).has(uid):
		await scrivi("%s/membri/%s" % [base, uid], {"nome": nome.left(40)})
	var avventura: Variant = JSON.parse_string(str(dati.get("avventura", "")))
	if typeof(avventura) != TYPE_DICTIONARY:
		ultimo_errore = "La stanza non contiene un'avventura."
		return {"ok": false}
	var partita: Variant = JSON.parse_string(str(dati["partita"])) if dati.has("partita") else null
	var versione: int = 0
	if typeof(dati.get("stato")) == TYPE_DICTIONARY:
		# Le stanze nuove tengono lo stato con il numero di versione.
		versione = int(dati["stato"].get("v", 0))
		partita = JSON.parse_string(str(dati["stato"].get("dati", "")))
	return {"ok": true, "codice": codice, "titolo": dati.get("titolo", ""), "avventura": avventura,
		"mappe": dati.get("mappe", {}), "documenti": dati.get("documenti", {}),
		"partita": partita if typeof(partita) == TYPE_DICTIONARY else {}, "versione": versione,
		"modulo_v": int(dati.get("modulo_v", 0))}


# --- Custode: il dispositivo che apre le stanze ---------------------------

## "io" se questo dispositivo e' il Custode, "altro" se lo e' un altro,
## "nessuno" se il ruolo e' ancora libero, "errore" se il database non risponde.
func ruolo_custode() -> String:
	if not await accedi():
		return "errore"
	var r: Dictionary = await _dati("custode_principale", HTTPClient.METHOD_GET, null)
	if r["codice"] != 200:
		ultimo_errore = "Il database non risponde (%d). Regole e accesso anonimo sono attivi?" % r["codice"]
		return "errore"
	if r["dati"] == null:
		return "nessuno"
	var principale: String = str(r["dati"])
	var mio: String = await archivio()
	if principale == uid:
		# Il Custode era questo dispositivo: diventa tutto il suo archivio,
		# cosi' ogni dispositivo collegato e' Custode anche lui.
		if not mio.is_empty() and mio != uid:
			await scrivi("custode_principale", mio)
		return "io"
	if not mio.is_empty() and principale == mio:
		return "io"
	var altro: Dictionary = await leggi("custodi/%s" % uid)
	return "io" if altro["ok"] and altro["dati"] != null else "altro"


## Il Custode crea un codice per collegare un altro suo dispositivo.
func invita_dispositivo() -> String:
	var codice: String = nuovo_codice() + nuovo_codice()
	var r: Dictionary = await scrivi("inviti_custode/%s" % codice, {"da": uid, "quando": Time.get_unix_time_from_system()})
	return codice if r["ok"] else ""


## Questo dispositivo diventa anche lui Custode, con il codice ricevuto.
func collega_dispositivo(codice: String) -> bool:
	codice = codice.strip_edges().to_upper().replace(" ", "")
	if not await accedi():
		return false
	var r: Dictionary = await scrivi("custodi/%s" % uid, codice)
	if not r["ok"]:
		ultimo_errore = "Codice non valido o già usato."
		return false
	await _dati("inviti_custode/%s" % codice, HTTPClient.METHOD_DELETE, null)
	return true


## Tutte le stanze aperte, da qualsiasi dispositivo del Custode.
func elenco_stanze() -> Array:
	var elenco: Array = []
	var r: Dictionary = await _dati("stanze", HTTPClient.METHOD_GET, null, "&shallow=true")
	if not r["ok"] or typeof(r["dati"]) != TYPE_DICTIONARY:
		return elenco
	for codice in r["dati"]:
		var t: Dictionary = await leggi("stanze/%s/titolo" % codice)
		elenco.append({"codice": codice, "titolo": str(t["dati"]) if t["ok"] and t["dati"] != null else ""})
	return elenco


## Il primo che lo chiede diventa il Custode, una volta per tutte: il suo
## archivio, cioe' tutti i suoi dispositivi collegati.
func diventa_custode() -> bool:
	if not await accedi():
		return false
	var mio: String = await archivio()
	var r: Dictionary = await scrivi("custode_principale", mio if not mio.is_empty() else uid)
	return r["ok"]


## Apre una stanza con l'avventura e le mappe (id della mappa -> PNG in
## base64) e restituisce il suo codice, oppure una stringa vuota.
func apri_stanza(avventura: Dictionary, mappe: Dictionary, documenti: Dictionary = {}) -> String:
	if not await accedi():
		return ""
	var codice: String = nuovo_codice()
	var r: Dictionary = await scrivi("stanze/%s" % codice, {
		"aperta": true, "creata": int(Time.get_unix_time_from_system()),
		"titolo": avventura.get("titolo", ""), "avventura": JSON.stringify(avventura), "mappe": mappe, "documenti": documenti,
		"membri": {uid: {"nome": "Master"}},
	})
	if not r["ok"]:
		ultimo_errore = "La stanza non si è aperta (%d)." % r["codice"]
		return ""
	return codice


## Il sistema dei moduli che questo gioco mostra e accetta.
const SISTEMA := "gurps_4e"

# --- Biblioteca dei moduli: solo il Custode la legge e la scrive ----------

## Schede dei moduli, per id. Piccole: niente file, solo la miniatura.
func elenco_biblioteca() -> Dictionary:
	if not await accedi():
		return {}
	var r: Dictionary = await _dati("biblioteca/indice", HTTPClient.METHOD_GET, null)
	if r["codice"] != 200:
		ultimo_errore = "La biblioteca non risponde (%d)." % r["codice"]
		return {}
	var tutte: Dictionary = r["dati"] if typeof(r["dati"]) == TYPE_DICTIONARY else {}
	# La biblioteca e' condivisa fra Cthulhu e GURPS: qui solo i moduli di questo gioco.
	var mie: Dictionary = {}
	for id in tutte:
		if typeof(tutte[id]) == TYPE_DICTIONARY and str(tutte[id].get("sistema", "cthulhu_7e")) == SISTEMA:
			mie[id] = tutte[id]
	return mie


func carica_modulo(id: String) -> PackedByteArray:
	if not await accedi():
		return PackedByteArray()
	var r: Dictionary = await _dati("biblioteca/file/%s" % id, HTTPClient.METHOD_GET, null)
	var testo: String = Rete.unisci_parti(r["dati"]) if r["ok"] else ""
	if testo.is_empty():
		ultimo_errore = "Modulo non trovato nella biblioteca."
		return PackedByteArray()
	return Marshalls.base64_to_raw(testo)


## Firebase non accetta stringhe oltre i 10 MB: i moduli grandi si salvano a
## pezzi {"p00": ..., "p01": ...}. Un modulo vecchio e' una stringa sola.
const PEZZO := 4 * 1024 * 1024


static func dividi_in_parti(testo: String) -> Dictionary:
	var parti: Dictionary = {}
	var k: int = 0
	while k * PEZZO < testo.length():
		parti["p%02d" % k] = testo.substr(k * PEZZO, PEZZO)
		k += 1
	return parti


static func unisci_parti(dati: Variant) -> String:
	if typeof(dati) == TYPE_STRING:
		return dati
	if typeof(dati) != TYPE_DICTIONARY:
		return ""
	var chiavi: Array = dati.keys()
	chiavi.sort()
	var testo: String = ""
	for c in chiavi:
		testo += str(dati[c])
	return testo


## Salva lo zip e la sua scheda. L'id diventa una chiave valida per Firebase.
func salva_modulo(byte: PackedByteArray, scheda: Dictionary) -> String:
	if not await accedi():
		return ""
	var id: String = chiave_valida(str(scheda.get("id", "")))
	if id.is_empty():
		id = "modulo_%d" % Time.get_unix_time_from_system()
	var testo: String = Marshalls.raw_to_base64(byte)
	var r: Dictionary
	if testo.length() <= PEZZO:
		r = await scrivi("biblioteca/file/%s" % id, testo)
	else:
		# A pezzi, una richiesta per pezzo: si toglie prima la versione vecchia.
		await _dati("biblioteca/file/%s" % id, HTTPClient.METHOD_DELETE, null)
		var parti: Dictionary = Rete.dividi_in_parti(testo)
		for chiave in parti:
			r = await scrivi("biblioteca/file/%s/%s" % [id, chiave], parti[chiave])
			if not r["ok"]:
				break
	if not r["ok"]:
		ultimo_errore = "Il modulo non si è salvato (%d)." % r["codice"]
		return ""
	var s: Dictionary = scheda.duplicate()
	s["id"] = id
	s["dimensione"] = byte.size()
	s["caricato"] = int(Time.get_unix_time_from_system())
	r = await scrivi("biblioteca/indice/%s" % id, s)
	return id if r["ok"] else ""


# --- Bestiario privato: le illustrazioni dei mostri, nella biblioteca -------

var _indice_bestiario: Dictionary = {}
var _bestiario_letto: bool = false


## Carica il bestiario: l'indice e un'immagine per voce. Restituisce quante
## voci sono state salvate.
func salva_bestiario(b: Dictionary) -> int:
	if not await accedi():
		return 0
	var salvate: int = 0
	for id in b["indice"]:
		var r: Dictionary = await scrivi("biblioteca/bestiario/immagini/%s" % id, Marshalls.raw_to_base64(b["immagini"][id]))
		if r["ok"]:
			r = await scrivi("biblioteca/bestiario/indice/%s" % id, b["indice"][id])
			if r["ok"]:
				salvate += 1
	_bestiario_letto = false
	return salvate


## L'indice del bestiario {id: {"nome"}}, letto una volta sola.
func indice_bestiario() -> Dictionary:
	if _bestiario_letto:
		return _indice_bestiario
	if not await accedi():
		return {}
	var r: Dictionary = await _dati("biblioteca/bestiario/indice", HTTPClient.METHOD_GET, null)
	_indice_bestiario = r["dati"] if r["ok"] and typeof(r["dati"]) == TYPE_DICTIONARY else {}
	_bestiario_letto = r["ok"]
	return _indice_bestiario


func immagine_bestiario(id: String) -> PackedByteArray:
	var r: Dictionary = await _dati("biblioteca/bestiario/immagini/%s" % id, HTTPClient.METHOD_GET, null)
	if not r["ok"] or typeof(r["dati"]) != TYPE_STRING:
		return PackedByteArray()
	return Marshalls.base64_to_raw(r["dati"])


func elimina_modulo(id: String) -> bool:
	var a: Dictionary = await _dati("biblioteca/indice/%s" % id, HTTPClient.METHOD_DELETE, null)
	var b: Dictionary = await _dati("biblioteca/file/%s" % id, HTTPClient.METHOD_DELETE, null)
	return a["codice"] == 200 and b["codice"] == 200


# --- Custode IA: richieste e risposte attraverso la stanza ---------------

## Il giocatore lascia la richiesta nella stanza; la postazione del Custode
## risponde. Restituisce l'id della richiesta, o "".
func invia_richiesta_ia(codice: String, messaggi: Array) -> String:
	var id: String = "r%d_%s" % [Time.get_unix_time_from_system(), nuovo_codice().left(4)]
	var r: Dictionary = await scrivi("stanze/%s/ia/richieste/%s" % [codice, id], {"da": uid, "messaggi": JSON.stringify(messaggi)})
	return id if r["ok"] else ""


## Aspetta la risposta fino a "secondi"; {} se non arriva.
func attendi_risposta_ia(codice: String, id: String, secondi: float = 240.0) -> Dictionary:
	var inizio: float = Time.get_unix_time_from_system()
	while Time.get_unix_time_from_system() - inizio < secondi:
		var r: Dictionary = await leggi("stanze/%s/ia/risposte/%s" % [codice, id])
		if r["ok"]:
			var oggetto: Variant = JSON.parse_string(str(r["dati"]))
			return oggetto if typeof(oggetto) == TYPE_DICTIONARY else {}
		await get_tree().create_timer(1.5).timeout
	ultimo_errore = "Il Master sul Mac non ha risposto. La postazione IA è accesa?"
	return {}


## Per la postazione: tutte le richieste in attesa nelle stanze.
func richieste_ia() -> Array:
	var elenco: Array = []
	var stanze_r: Dictionary = await _dati("stanze", HTTPClient.METHOD_GET, null, "&shallow=true")
	if not stanze_r["ok"] or typeof(stanze_r["dati"]) != TYPE_DICTIONARY:
		return elenco
	for codice in stanze_r["dati"]:
		var r: Dictionary = await leggi("stanze/%s/ia/richieste" % codice)
		if not r["ok"] or typeof(r["dati"]) != TYPE_DICTIONARY:
			continue
		for id in r["dati"]:
			var messaggi: Variant = JSON.parse_string(str(r["dati"][id].get("messaggi", "")))
			if typeof(messaggi) == TYPE_ARRAY:
				elenco.append({"stanza": codice, "id": id, "messaggi": messaggi})
	return elenco


func rispondi_ia(codice: String, id: String, risposta: Dictionary) -> void:
	await scrivi("stanze/%s/ia/risposte/%s" % [codice, id], JSON.stringify(risposta))
	await _dati("stanze/%s/ia/richieste/%s" % [codice, id], HTTPClient.METHOD_DELETE, null)


static func chiave_valida(testo: String) -> String:
	var esito: String = ""
	for c in testo.to_lower():
		esito += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_" or c == "-" else "_"
	return esito.left(60)


func chiudi_stanza(codice: String, aperta: bool = false) -> bool:
	var r: Dictionary = await scrivi("stanze/%s/aperta" % codice, aperta)
	return r["ok"]


func elimina_stanza(codice: String) -> bool:
	var r: Dictionary = await _dati("stanze/%s" % codice, HTTPClient.METHOD_DELETE, null)
	return r["codice"] == 200


# --- Archivio del giocatore: investigatori e partite, su tutti i suoi dispositivi ---

var _archivio: String = ""

## L'archivio di questo dispositivo: il suo, o quello a cui e' stato collegato.
func archivio() -> String:
	if not _archivio.is_empty():
		return _archivio
	if not configurata() or not await accedi():
		return ""
	var r: Dictionary = await leggi("legami/%s" % uid)
	if r["codice"] != 200:
		ultimo_errore = "L'archivio online non risponde (%d)." % r["codice"]
		return ""
	if typeof(r["dati"]) == TYPE_DICTIONARY and not str(r["dati"].get("archivio", "")).is_empty():
		_archivio = str(r["dati"]["archivio"])
	else:
		_archivio = uid
	return _archivio


const MINUTI_INVITO := 15

## Codice per collegare un altro dispositivo allo stesso archivio.
func invita_archivio() -> String:
	var a: String = await archivio()
	if a.is_empty():
		return ""
	# Sei caratteri bastano: il codice vale un quarto d'ora e una volta sola.
	var codice: String = nuovo_codice().left(6)
	var adesso: int = int(Time.get_unix_time_from_system() * 1000)
	var r: Dictionary = await scrivi("inviti_archivio/%s" % codice, {"da": a, "quando": adesso, "scade": adesso + MINUTI_INVITO * 60000})
	return codice if r["ok"] else ""


## Questo dispositivo usa l'archivio di un altro (codice dato da quello).
func collega_archivio(codice: String) -> bool:
	ultimo_errore = ""
	codice = codice.strip_edges().to_upper().replace(" ", "").replace("-", "")
	if not await accedi():
		return false
	var invito: Dictionary = await leggi("inviti_archivio/%s" % codice)
	if not invito["ok"] or typeof(invito["dati"]) != TYPE_DICTIONARY:
		ultimo_errore = "Codice non valido o già usato."
		return false
	if float(invito["dati"].get("scade", 0)) < Time.get_unix_time_from_system() * 1000:
		ultimo_errore = "Il codice è scaduto: fanne mostrare uno nuovo."
		return false
	var da: String = str(invito["dati"].get("da", ""))
	var r: Dictionary = await scrivi("legami/%s" % uid, {"archivio": da, "codice": codice})
	if not r["ok"]:
		ultimo_errore = "Collegamento non riuscito (%d)." % r["codice"]
		return false
	await _dati("inviti_archivio/%s" % codice, HTTPClient.METHOD_DELETE, null)
	_archivio = da
	return true


## Chiede di diventare Custode: la richiesta la vede solo chi apre la console
## di Firebase, che cambia custode_principale a mano.
func chiedi_custode(nome: String) -> void:
	var a: String = await archivio()
	if not a.is_empty():
		await scrivi("richieste_custode/%s" % uid, {"archivio": a, "nome": nome.left(60), "quando": int(Time.get_unix_time_from_system())})


## Questo dispositivo si segna nell'archivio, con un nome riconoscibile.
func segna_dispositivo(nome: String) -> void:
	var a: String = await archivio()
	if not a.is_empty():
		await scrivi("archivi/%s/dispositivi/%s" % [a, uid], {"nome": nome.left(60), "visto": int(Time.get_unix_time_from_system())})


## I dispositivi collegati all'archivio: [{uid, nome, visto, questo}].
func dispositivi() -> Array:
	var a: String = await archivio()
	var elenco: Array = []
	if a.is_empty():
		return elenco
	var r: Dictionary = await leggi("archivi/%s/dispositivi" % a)
	if r["ok"] and typeof(r["dati"]) == TYPE_DICTIONARY:
		for chi in r["dati"]:
			var d: Dictionary = r["dati"][chi]
			elenco.append({"uid": chi, "nome": str(d.get("nome", "")), "visto": int(d.get("visto", 0)), "questo": chi == uid})
	elenco.sort_custom(func(x, y): return x["visto"] > y["visto"])
	return elenco


func togli_dispositivo(chi: String) -> void:
	var a: String = await archivio()
	if not a.is_empty() and chi != uid:
		await _dati("archivi/%s/dispositivi/%s" % [a, chi], HTTPClient.METHOD_DELETE, null)


## Le schede degli investigatori dell'archivio.
func investigatori_archivio() -> Dictionary:
	var a: String = await archivio()
	if a.is_empty():
		return {"ok": false, "schede": []}
	var r: Dictionary = await _dati("archivi/%s/investigatori" % a, HTTPClient.METHOD_GET, null)
	var schede: Array = []
	if r["ok"] and typeof(r["dati"]) == TYPE_DICTIONARY:
		for chiave in r["dati"]:
			var s: Variant = JSON.parse_string(str(r["dati"][chiave]))
			if typeof(s) == TYPE_DICTIONARY:
				schede.append(s)
	# Archivio ancora vuoto: risposta 200 con null.
	return {"ok": r["ok"] or r["codice"] == 200, "schede": schede}


func salva_investigatore_archivio(scheda: Dictionary) -> bool:
	var a: String = await archivio()
	if a.is_empty() or str(scheda.get("id", "")).is_empty():
		return false
	var r: Dictionary = await scrivi("archivi/%s/investigatori/%s" % [a, scheda["id"]], JSON.stringify(scheda))
	return r["ok"]


## La partita in solitaria, per riprenderla da un altro dispositivo.
func partita_archivio() -> Dictionary:
	var a: String = await archivio()
	if a.is_empty():
		return {}
	var r: Dictionary = await leggi("archivi/%s/solitaria" % a)
	if not r["ok"]:
		return {}
	var d: Variant = JSON.parse_string(str(r["dati"]))
	return d if typeof(d) == TYPE_DICTIONARY else {}


func salva_partita_archivio(stato: Dictionary) -> bool:
	var a: String = await archivio()
	if a.is_empty():
		return false
	var r: Dictionary = await scrivi("archivi/%s/solitaria" % a, JSON.stringify(stato))
	return r["ok"]


## Le stanze in cui si e' giocato, per rientrarvi da qualsiasi dispositivo.
func ricorda_stanza(codice: String, titolo: String) -> void:
	var a: String = await archivio()
	if not a.is_empty():
		await scrivi("archivi/%s/stanze/%s" % [a, codice], {"titolo": titolo.left(80), "quando": int(Time.get_unix_time_from_system())})


func stanze_archivio() -> Array:
	var a: String = await archivio()
	var elenco: Array = []
	if a.is_empty():
		return elenco
	var r: Dictionary = await leggi("archivi/%s/stanze" % a)
	if r["ok"] and typeof(r["dati"]) == TYPE_DICTIONARY:
		for codice in r["dati"]:
			elenco.append({"codice": codice, "titolo": str(r["dati"][codice].get("titolo", "")), "quando": int(r["dati"][codice].get("quando", 0))})
	elenco.sort_custom(func(x, y): return x["quando"] > y["quando"])
	return elenco


func dimentica_stanza(codice: String) -> void:
	var a: String = await archivio()
	if not a.is_empty():
		await _dati("archivi/%s/stanze/%s" % [a, codice], HTTPClient.METHOD_DELETE, null)


## Codice di otto caratteri, senza lettere e cifre che si confondono.
static func nuovo_codice() -> String:
	var alfabeto: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var casuali: PackedByteArray = Crypto.new().generate_random_bytes(8)
	var codice: String = ""
	for b in casuali:
		codice += alfabeto[b % alfabeto.length()]
	return codice


# --- Partita condivisa: lo stato con il numero di versione ---------------------
#
# Ogni mossa scrive la versione successiva. Se due giocatori agiscono nello
# stesso istante, il database accetta solo il primo: il secondo riceve un
# rifiuto, si aggiorna e rifa' la mossa sulla partita nuova.

## Scrive lo stato come versione "v". Restituisce "ok", "superato" (qualcuno
## e' arrivato prima) o "errore".
func scrivi_stato(codice: String, v: int, stato: Dictionary) -> String:
	var r: Dictionary = await scrivi("stanze/%s/stato" % codice, {"v": v, "dati": JSON.stringify(stato), "chi": uid})
	if r["ok"]:
		return "ok"
	return "superato" if r["codice"] == 401 or r["codice"] == 403 else "errore"


## Solo il numero di versione: si chiede spesso, e' piccolissimo.
func versione_stato(codice: String) -> int:
	var r: Dictionary = await leggi("stanze/%s/stato/v" % codice)
	return int(r["dati"]) if r["ok"] and r["dati"] != null else -1


## Dove si e' arrivati a leggere il racconto: chi sfoglia da un telefono
## porta con se' la TV e gli altri.
func scrivi_lettura(codice: String, lettura: Dictionary) -> void:
	var dati: Dictionary = lettura.duplicate()
	dati["chi"] = uid
	await scrivi("stanze/%s/lettura" % codice, dati)


func leggi_lettura(codice: String) -> Dictionary:
	var r: Dictionary = await leggi("stanze/%s/lettura" % codice)
	return r["dati"] if r["ok"] and typeof(r["dati"]) == TYPE_DICTIONARY else {}


## {"v", "stato", "chi"} oppure {} se la stanza non ha ancora uno stato.
func leggi_stato(codice: String) -> Dictionary:
	var r: Dictionary = await leggi("stanze/%s/stato" % codice)
	if not r["ok"] or typeof(r["dati"]) != TYPE_DICTIONARY:
		return {}
	var stato: Variant = JSON.parse_string(str(r["dati"].get("dati", "")))
	return {"v": int(r["dati"].get("v", 0)), "stato": stato if typeof(stato) == TYPE_DICTIONARY else {}, "chi": str(r["dati"].get("chi", ""))}


# --- Coda del testo libero: chi scrive per primo parla per primo ---------------

func in_coda(codice: String, nome: String, testo: String) -> String:
	var r: Dictionary = await _dati("stanze/%s/coda" % codice, HTTPClient.METHOD_POST,
		{"chi": uid, "nome": nome.left(60), "testo": testo.left(200), "quando": {".sv": "timestamp"}})
	return str(r["dati"].get("name", "")) if r["ok"] and typeof(r["dati"]) == TYPE_DICTIONARY else ""


## La coda in ordine d'arrivo: [{id, chi, nome, testo, quando}].
func coda(codice: String) -> Array:
	var r: Dictionary = await leggi("stanze/%s/coda" % codice)
	var elenco: Array = []
	if r["ok"] and typeof(r["dati"]) == TYPE_DICTIONARY:
		var chiavi: Array = r["dati"].keys()
		chiavi.sort()
		for k in chiavi:
			var d: Dictionary = r["dati"][k]
			elenco.append({"id": k, "chi": str(d.get("chi", "")), "nome": str(d.get("nome", "")), "testo": str(d.get("testo", "")), "quando": float(d.get("quando", 0))})
	return elenco


func esci_dalla_coda(codice: String, id: String) -> void:
	await _dati("stanze/%s/coda/%s" % [codice, id], HTTPClient.METHOD_DELETE, null)


# --- Modulo aggiornato in una stanza gia' aperta --------------------------------

## Il Custode sostituisce avventura, mappe e documenti: la partita resta.
func aggiorna_modulo_stanza(codice: String, avventura: Dictionary, mappe: Dictionary, documenti: Dictionary) -> bool:
	var r: Dictionary = await _dati("stanze/%s" % codice, HTTPClient.METHOD_PATCH, {
		"avventura": JSON.stringify(avventura), "mappe": mappe, "documenti": documenti,
		"titolo": avventura.get("titolo", ""), "modulo_v": int(Time.get_unix_time_from_system())})
	return r["ok"]


func versione_modulo(codice: String) -> int:
	var r: Dictionary = await leggi("stanze/%s/modulo_v" % codice)
	return int(r["dati"]) if r["ok"] and r["dati"] != null else 0


## Salva la partita nella stanza, come testo.
func salva_partita(codice: String, stato: Dictionary) -> bool:
	var r: Dictionary = await scrivi("stanze/%s/partita" % codice, JSON.stringify(stato))
	return r["ok"]


func leggi(percorso: String) -> Dictionary:
	return await _dati(percorso, HTTPClient.METHOD_GET, null)


func scrivi(percorso: String, valore: Variant) -> Dictionary:
	return await _dati(percorso, HTTPClient.METHOD_PUT, valore)


func _dati(percorso: String, metodo: int, valore: Variant, parametri: String = "") -> Dictionary:
	var r: Dictionary = await _richiesta(_indirizzo(percorso) + parametri, metodo, valore)
	# Gettone scaduto: si rinnova e si riprova una volta.
	if r["codice"] == 401 and not _rinnovo.is_empty() and await _rinnova():
		r = await _richiesta(_indirizzo(percorso) + parametri, metodo, valore)
	return r


func _indirizzo(percorso: String) -> String:
	return "%s/%s.json?auth=%s" % [str(configurazione["database_url"]).trim_suffix("/"), percorso, _gettone.uri_encode()]


func _richiesta(url: String, metodo: int, corpo: Variant) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 30.0
	# Nel browser le risposte compresse arrivano gia' decompresse: se Godot
	# provasse a decomprimerle di nuovo fallirebbe anche con codice 200.
	http.accept_gzip = false
	add_child(http)
	var testo: String = "" if metodo == HTTPClient.METHOD_GET or metodo == HTTPClient.METHOD_DELETE else JSON.stringify(corpo)
	if http.request(url, ["Content-Type: application/json"], metodo, testo) != OK:
		http.queue_free()
		return {"ok": false, "codice": 0, "dati": null}
	var esito: Array = await http.request_completed
	http.queue_free()
	var codice: int = esito[1]
	var dati: Variant = JSON.parse_string(PackedByteArray(esito[3]).get_string_from_utf8())
	# Una lettura riuscita di un percorso vuoto o vietato non vale come dato.
	var ok: bool = esito[0] == HTTPRequest.RESULT_SUCCESS and codice >= 200 and codice < 300
	if ok and metodo == HTTPClient.METHOD_GET and dati == null:
		ok = false
	return {"ok": ok, "codice": codice, "dati": dati, "esito": esito[0]}
