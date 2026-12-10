extends SceneTree
## Prova del collegamento contro il finto Firebase del Custode:
##   godot --headless --path . -s prove/prova_rete.gd -- http://127.0.0.1:9099 CODICE

var _fallite: int = 0
var _fatte: int = 0


func _init() -> void:
	_esegui.call_deferred()


func uguale(ottenuto: Variant, atteso: Variant, cosa: String) -> void:
	_fatte += 1
	if ottenuto != atteso:
		_fallite += 1
		print("FALLITA  %s: atteso %s, ottenuto %s" % [cosa, str(atteso), str(ottenuto)])


func _esegui() -> void:
	var argomenti: PackedStringArray = OS.get_cmdline_user_args()
	var base: String = argomenti[0]
	var codice: String = argomenti[1]
	if FileAccess.file_exists(Rete.RICORDO):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Rete.RICORDO))
	var config := {"api_key": "prova", "database_url": base, "auth_url": base + "/v1", "token_url": base + "/v1"}
	var rete := Rete.new(config)
	root.add_child(rete)
	uguale(rete.configurata(), true, "configurazione completa")
	var sbagliata: Dictionary = await rete.entra("", "Stefano")
	uguale(sbagliata["ok"], false, "codice vuoto rifiutato")
	var stanza: Dictionary = await rete.entra(codice.to_lower() + " ", "Stefano")
	uguale(stanza["ok"], true, "ingresso riuscito, anche con minuscole e spazi")
	uguale(stanza.get("avventura", {}).get("id", ""), "il_faro_senza_luce", "avventura ricevuta")
	uguale(stanza.get("avventura", {}).get("armi", {}).has("Revolver .38"), true, "chiavi con il punto intatte")
	uguale(stanza.get("mappe", {}).has("isola"), true, "mappa dell'isola ricevuta")
	var immagine := Image.new()
	uguale(immagine.load_png_from_buffer(Marshalls.base64_to_raw(stanza["mappe"]["isola"])), OK, "la mappa e' un'immagine valida")
	uguale(stanza["partita"].is_empty(), true, "nessuna partita salvata all'inizio")
	# Gioca due mosse e salva nella stanza.
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/cthulhu_7e.json")
	var gruppo: Array = []
	for scheda in stanza["avventura"]["investigatori"]:
		var copia: Dictionary = scheda.duplicate(true)
		copia["fortuna"] = 50
		gruppo.append(Investigatore.crea(copia, amb))
	var partita: Partita = Partita.nuova(stanza["avventura"], amb, gruppo, Dadi.new(3))
	partita.esegui("governa_barca", gruppo[0])
	if not partita.in_sospeso.is_empty():
		partita.accetta_sospeso()
	uguale(await rete.salva_partita(stanza["codice"], {"partita": partita.in_dizionario(), "attivo": 0, "pagine": []}), true, "partita salvata nella stanza")
	# Un secondo ingresso dallo stesso dispositivo ritrova identita' e partita.
	var uid_prima: String = rete.uid
	var seconda := Rete.new(config)
	root.add_child(seconda)
	var di_nuovo: Dictionary = await seconda.entra(codice, "Stefano")
	uguale(seconda.uid, uid_prima, "stessa identita' al rientro")
	uguale(di_nuovo["partita"].get("partita", {}).get("minuti", -1), partita.minuti, "partita ritrovata al rientro")
	var ripresa: Partita = Partita.da_dizionario(di_nuovo["partita"]["partita"], di_nuovo["avventura"], amb)
	uguale(ripresa.luogo_di(ripresa.gruppo[0]), "molo_nord", "posizione ritrovata")
	var assente: Dictionary = await seconda.leggi("stanze/NONESISTE")
	uguale(assente["ok"], false, "una stanza che non esiste non si legge")
	# Custode: il primo che lo chiede prende il ruolo e apre una stanza.
	uguale(await rete.ruolo_custode(), "nessuno", "all'inizio il ruolo di Custode e' libero")
	uguale(await rete.diventa_custode(), true, "il dispositivo diventa Custode")
	uguale(await rete.ruolo_custode(), "io", "ora il Custode sono io")
	var prova: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://prove/dati/avventura_di_prova.json"))
	var nuovo: String = await rete.apri_stanza(prova, {"isola": stanza["mappe"]["isola"]})
	uguale(nuovo.length(), 8, "stanza aperta dal gioco: codice di otto caratteri")
	var ospite := Rete.new(config)
	root.add_child(ospite)
	ospite._rinnovo = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Rete.RICORDO))
	var entrato: Dictionary = await ospite.entra(nuovo, "Ospite")
	uguale(entrato["ok"], true, "un altro dispositivo entra con il codice")
	uguale(entrato.get("avventura", {}).get("id", ""), "prova", "riceve l'avventura caricata dal gioco")
	uguale(ospite.uid != rete.uid, true, "l'ospite ha un'identita' diversa")
	uguale(await ospite.ruolo_custode(), "altro", "per l'ospite il Custode e' un altro")
	var nuovo2: String = await rete.apri_stanza(prova, {})
	await ospite.entra(nuovo2, "Ospite")
	uguale(await rete.chiudi_stanza(nuovo), true, "stanza chiusa")
	uguale(await rete.elimina_stanza(nuovo), true, "stanza eliminata")
	uguale((await rete.leggi("stanze/" + nuovo))["ok"], false, "la stanza eliminata non c'e' piu'")
	# Biblioteca: salva uno zip, lo elenca senza scaricarlo, lo ricarica.
	var zip_prova: PackedByteArray = Pacchetto.da_avventura(prova, {}, {"id": "La Cantina!", "titolo": "La cantina", "descrizione": "Prova"}).scrivi()
	var id_modulo: String = await rete.salva_modulo(zip_prova, Pacchetto.leggi(zip_prova).scheda())
	uguale(id_modulo, "la_cantina_", "l'id diventa una chiave valida")
	var indice: Dictionary = await rete.elenco_biblioteca()
	uguale(indice.has(id_modulo), true, "il modulo e' nell'elenco")
	uguale(indice.get(id_modulo, {}).get("luoghi", 0), 3, "l'elenco ha la scheda, non lo zip")
	uguale(indice.get(id_modulo, {}).has("avventura"), false, "l'elenco non contiene l'avventura")
	var ricaricato: Pacchetto = Pacchetto.leggi(await rete.carica_modulo(id_modulo))
	uguale(ricaricato.titolo(), "La cantina (avventura di prova, originale)", "il modulo si ricarica intero")
	# Un modulo grande (oltre i 10 MB di Firebase in base64) si salva a pezzi.
	var grande: Pacchetto = Pacchetto.da_avventura(prova, {}, {"id": "grande", "titolo": "Grande", "descrizione": "Prova"})
	var rumore := PackedByteArray()
	var caso := RandomNumberGenerator.new()
	caso.seed = 7
	rumore.resize(8 * 1024 * 1024)
	for k in range(0, rumore.size(), 4):
		rumore.encode_u32(k, caso.randi())
	grande.file["immagini/mappa.jpg"] = rumore
	var zip_grande: PackedByteArray = grande.scrivi()
	var id_grande: String = await rete.salva_modulo(zip_grande, Pacchetto.leggi(zip_grande).scheda())
	uguale(id_grande, "grande", "un modulo di 8 MB si salva")
	uguale((await rete.carica_modulo(id_grande)).size(), zip_grande.size(), "e si ricarica intero dai suoi pezzi")
	uguale(await rete.elimina_modulo(id_grande), true, "e si elimina con tutti i pezzi")
	# Bestiario: uno zip con bestiario.json, poi un modulo che lo usa.
	var finta := Image.create(8, 8, false, Image.FORMAT_RGB8)
	finta.fill(Color.DARK_GREEN)
	var jpg: PackedByteArray = finta.save_jpg_to_buffer()
	var bestie: Dictionary = Bestiario.da_file({"bestiario/bestiario.json": JSON.stringify({"ghoul": {"nome": "Ghoul", "file": "ghoul.jpg"}, "senza": {"nome": "Senza file"}}).to_utf8_buffer(), "bestiario/ghoul.jpg": jpg})
	uguale(bestie.get("indice", {}).keys(), ["ghoul"], "il bestiario salta le voci senza immagine")
	uguale(await rete.salva_bestiario(bestie), 1, "bestiario caricato")
	uguale((await rete.indice_bestiario()).keys(), ["ghoul"], "indice del bestiario")
	var con_mostri: Pacchetto = Pacchetto.da_avventura({"creature": {"g": {"nome": "Ghoul affamato"}, "x": {"nome": "Cosa ignota"}}})
	uguale(await Bestiario.arricchisci(con_mostri, rete), 1, "una creatura riceve l'illustrazione")
	uguale(con_mostri.avventura["creature"]["g"].get("ritratto", ""), "immagini/mostri/ghoul.jpg", "ritratto dal bestiario")
	uguale(con_mostri.file.has("immagini/mostri/ghoul.jpg"), true, "l'immagine e' nel pacchetto")
	uguale(con_mostri.documenti_base64().has(Pacchetto.chiave_volto("immagini/mostri/ghoul.jpg")), true, "e viaggia con i documenti della stanza")
	# IA attraverso la stanza: il giocatore chiede, la postazione risponde.
	var ia := CustodeIA.new()
	ia.url = base
	ia.modello = "gemma-finto:latest"
	root.add_child(ia)
	uguale(await ia.modelli(), ["gemma-finto:latest"], "elenco dei modelli di Ollama")
	var id_r: String = await ospite.invia_richiesta_ia(nuovo2, [{"role": "user", "content": "RICHIESTA DEL GIOCATORE: telefono alla polizia"}])
	uguale(id_r.is_empty(), false, "richiesta lasciata nella stanza")
	var coda: Array = await rete.richieste_ia()
	uguale(coda.size(), 1, "la postazione vede la richiesta")
	var risposta: Dictionary = await ia.chiedi(coda[0]["messaggi"])
	await rete.rispondi_ia(coda[0]["stanza"], coda[0]["id"], risposta)
	var arrivata: Dictionary = await ospite.attendi_risposta_ia(nuovo2, id_r, 10.0)
	uguale(arrivata.get("tipo", ""), "impossibile", "il giocatore riceve la risposta")
	uguale((await rete.richieste_ia()).size(), 0, "la richiesta servita sparisce dalla coda")
	# Servizi online finti: Gemini e compatibile OpenAI.
	var online := CustodeIA.new()
	online.url = base
	online.servizio = "gemini"
	root.add_child(online)
	uguale(await online.modelli(), [], "senza chiave non si cercano i modelli")
	online.chiave = "finta"
	uguale(await online.modelli(), ["gemini-finto-flash"], "Gemini: solo i modelli che generano testo")
	online.modello = "gemini-finto-flash"
	uguale((await online.chiedi([{"role": "system", "content": "x"}, {"role": "user", "content": "RICHIESTA DEL GIOCATORE: telefono"}])).get("tipo", ""), "impossibile", "Gemini risponde col JSON del Custode")
	online.servizio = "openai"
	uguale(await online.modelli(), ["finto/modello-economico"], "OpenAI compatibile: elenco dei modelli")
	online.modello = "finto/modello-economico"
	uguale((await online.chiedi([{"role": "user", "content": "RICHIESTA DEL GIOCATORE: telefono"}])).get("tipo", ""), "impossibile", "OpenAI compatibile risponde")
	uguale(await rete.elimina_modulo(id_modulo), true, "modulo eliminato")
	# Archivio del giocatore: due dispositivi, stessi investigatori e stessa partita.
	var ipad := Rete.new(config)
	root.add_child(ipad)
	var mio: String = await ipad.archivio()
	uguale(mio, ipad.uid, "un dispositivo nuovo ha il suo archivio")
	uguale((await ipad.investigatori_archivio())["ok"], true, "archivio vuoto ma raggiungibile")
	uguale(await ipad.salva_investigatore_archivio({"id": "ADA00001", "nome": "Ada", "aggiornato": 5.0}), true, "investigatore salvato online")
	uguale(await ipad.salva_partita_archivio({"percorso": "x", "aggiornato": 7.0}), true, "partita salvata online")
	await ipad.ricorda_stanza(codice, "Il Faro")
	var invito: String = await ipad.invita_archivio()
	uguale(invito.length(), 6, "codice corto per l'altro dispositivo")
	# Il Mac ha un'identita' sua: qui si toglie il ricordo dell'iPad, che sta
	# nella stessa cartella perche' la prova gira su una sola macchina.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Rete.RICORDO))
	var mac := Rete.new(config)
	root.add_child(mac)
	await mac.accedi()
	uguale(mac.uid != ipad.uid, true, "il Mac e' un altro dispositivo")
	uguale(await mac.collega_archivio("sbagliato"), false, "codice sbagliato rifiutato")
	uguale(await mac.collega_archivio(invito.to_lower().left(3) + " " + invito.to_lower().right(3)), true, "Mac collegato con il codice")
	uguale(await mac.archivio(), mio, "il Mac usa l'archivio dell'iPad")
	uguale(await mac.collega_archivio(invito), false, "il codice vale una volta sola")
	var schede: Dictionary = await mac.investigatori_archivio()
	uguale(schede["schede"].map(func(x): return x["nome"]), ["Ada"], "il Mac vede gli investigatori dell'iPad")
	uguale((await mac.partita_archivio()).get("percorso", ""), "x", "e la partita in solitaria")
	uguale((await mac.stanze_archivio()).map(func(x): return x["codice"]), [codice], "e le stanze in cui si e' giocato")
	await mac.dimentica_stanza(codice)
	uguale((await ipad.stanze_archivio()).size(), 0, "stanza tolta dall'elenco")
	# Un codice scaduto non collega.
	await ipad.scrivi("inviti_archivio/VECCHI", {"da": mio, "quando": 0, "scade": 1000})
	var tardi := Rete.new(config)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Rete.RICORDO))
	root.add_child(tardi)
	await tardi.accedi()
	uguale(await tardi.collega_archivio("VECCHI"), false, "codice scaduto rifiutato")
	uguale(tardi.ultimo_errore.contains("scaduto"), true, "e lo dice")
	# I dispositivi dell'archivio, con un nome riconoscibile.
	await ipad.segna_dispositivo("Safari su iPad")
	await mac.segna_dispositivo("Chrome su Mac")
	var dispositivi: Array = await ipad.dispositivi()
	uguale(dispositivi.map(func(x): return x["nome"]).has("Chrome su Mac"), true, "l'iPad vede il Mac tra i suoi dispositivi")
	uguale(dispositivi.filter(func(x): return x["questo"]).size(), 1, "e riconosce se stesso")
	await ipad.togli_dispositivo(mac.uid)
	uguale((await ipad.dispositivi()).size(), 1, "un dispositivo si toglie dall'elenco")
	# Il Custode e' un archivio: ogni dispositivo collegato lo e'.
	var telefono := Rete.new(config)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Rete.RICORDO))
	root.add_child(telefono)
	await telefono.accedi()
	uguale(await telefono.ruolo_custode(), "altro", "un telefono qualsiasi non e' il Custode")
	var invito_custode: String = await rete.invita_archivio()
	uguale(await telefono.collega_archivio(invito_custode), true, "telefono collegato ai dispositivi del Custode")
	uguale(await telefono.ruolo_custode(), "io", "e ora e' Custode anche lui")
	# Il Custode collega il suo dispositivo a un altro archivio: il ruolo lo segue.
	var nuovo_mac := Rete.new(config)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Rete.RICORDO))
	root.add_child(nuovo_mac)
	await nuovo_mac.accedi()
	var invito_mac: String = await nuovo_mac.invita_archivio()
	uguale(await rete.collega_archivio(invito_mac), true, "il Custode si collega a un altro archivio")
	uguale(await rete.ruolo_custode(), "io", "resta Custode")
	uguale(str((await rete.leggi("custode_principale"))["dati"]), nuovo_mac.uid, "il ruolo passa al suo archivio")
	uguale(await nuovo_mac.ruolo_custode(), "io", "e l'altro dispositivo dell'archivio e' Custode")
	# Partita condivisa: ogni mossa scrive la versione successiva.
	uguale(await rete.scrivi_stato(codice, 1, {"partita": {"minuti": 10}}), "ok", "prima mossa salvata")
	uguale(await ipad.scrivi_stato(codice, 1, {"partita": {"minuti": 11}}), "superato", "mossa contemporanea rifiutata")
	uguale(await rete.versione_stato(codice), 1, "versione 1")
	uguale(await ipad.scrivi_stato(codice, 2, {"partita": {"minuti": 12}}), "ok", "dopo l'aggiornamento la mossa passa")
	var stato: Dictionary = await mac.leggi_stato(codice)
	uguale([stato.get("v", 0), int(stato.get("stato", {}).get("partita", {}).get("minuti", 0)), stato.get("chi", "")], [2, 12, ipad.uid], "tutti leggono la partita nuova")
	# Lo sfogliare condiviso: chi sfoglia dal telefono porta con se' la TV.
	await ipad.scrivi_lettura(codice, {"p": 2, "c": 340, "n": 4, "t": 99})
	var lettura: Dictionary = await mac.leggi_lettura(codice)
	uguale([int(lettura.get("p", -1)), int(lettura.get("c", -1)), str(lettura.get("chi", ""))], [2, 340, ipad.uid], "la TV legge dove e' arrivato il telefono")
	# La coda del Custode IA: chi scrive prima parla prima.
	var prima_voce: String = await rete.in_coda(codice, "Ada", "apro la porta")
	var seconda_voce: String = await ipad.in_coda(codice, "Bruno", "ascolto")
	var in_fila: Array = await mac.coda(codice)
	uguale(in_fila.map(func(x): return x["nome"]), ["Ada", "Bruno"], "la coda e' in ordine d'arrivo")
	uguale(in_fila[0]["quando"] > 0, true, "con l'ora del server")
	await rete.esci_dalla_coda(codice, prima_voce)
	uguale((await mac.coda(codice)).map(func(x): return x["id"]), [seconda_voce], "dopo la risposta tocca al secondo")
	await ipad.esci_dalla_coda(codice, seconda_voce)
	# Modulo aggiornato nella stanza: la partita resta.
	uguale(await rete.aggiorna_modulo_stanza(codice, {"id": "prova2", "titolo": "Il Faro, seconda stampa"}, {}, {}), true, "modulo aggiornato")
	uguale(await ipad.versione_modulo(codice) > 0, true, "i giocatori vedono che e' cambiato")
	var dentro: Dictionary = await ipad.entra(codice, "Ospite")
	uguale([dentro["avventura"].get("id", ""), dentro["versione"], int(dentro["partita"].get("partita", {}).get("minuti", 0))], ["prova2", 2, 12], "avventura nuova, partita com'era")
	# Account con email: la stessa identita' su tutti i dispositivi.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Rete.RICORDO))
	var tablet := Rete.new(config)
	root.add_child(tablet)
	await tablet.accedi()
	uguale(await tablet.salva_investigatore_archivio({"id": "TAB00001", "nome": "Olga", "aggiornato": 9.0}), true, "il tablet crea un investigatore")
	uguale(await tablet.crea_account("stefano@esempio.it", "corta"), false, "password troppo corta rifiutata")
	uguale(tablet.ultimo_errore.contains("6 caratteri"), true, "e lo dice")
	var uid_tablet: String = tablet.uid
	uguale(await tablet.crea_account("stefano@esempio.it", "segreta1"), true, "il tablet diventa un account")
	uguale(tablet.uid, uid_tablet, "l'identita' resta la stessa")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Rete.RICORDO))
	var fisso := Rete.new(config)
	root.add_child(fisso)
	await fisso.accedi()
	uguale(await fisso.salva_investigatore_archivio({"id": "FIS00001", "nome": "Ugo", "aggiornato": 3.0}), true, "il computer ha un suo investigatore")
	uguale(await fisso.entra_account("stefano@esempio.it", "sbagliata"), false, "password sbagliata rifiutata")
	uguale(await fisso.entra_account("stefano@esempio.it", "segreta1"), true, "il computer entra nell'account")
	uguale(fisso.uid, uid_tablet, "stessa identita' del tablet")
	var nomi: Array = (await fisso.investigatori_archivio())["schede"].map(func(x): return x["nome"])
	nomi.sort()
	uguale(nomi, ["Olga", "Ugo"], "gli investigatori dei due dispositivi stanno insieme")
	var tutti: Array = await rete.investigatori_di_tutti()
	uguale(tutti.map(func(x): return x["scheda"]["nome"]).has("Ugo"), true, "il Custode ritrova gli investigatori di tutti gli archivi")
	var codici: Dictionary = {}
	for i in range(200):
		codici[Rete.nuovo_codice()] = true
	uguale(codici.size(), 200, "codici tutti diversi")
	print("\nProve di rete eseguite: %d, fallite: %d" % [_fatte, _fallite])
	quit(1 if _fallite > 0 else 0)
