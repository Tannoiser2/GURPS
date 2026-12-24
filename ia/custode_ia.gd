class_name CustodeIA
extends Node
## Il Custode IA: un modello locale servito da Ollama sul Mac, oppure un
## servizio online (Google Gemini, o uno compatibile con OpenAI come
## OpenRouter) con la chiave dell'utente, salvata solo su questo dispositivo.
## Riceve lo stato della scena e la frase del giocatore, risponde con un
## oggetto JSON che TestoLibero applica alla partita.

const IMPOSTAZIONI := "user://ia.json"
const ISTRUZIONI := """Sei il Master di una partita di GURPS, quarta edizione. Il giocatore scrive con parole sue che cosa fa il suo personaggio. Devi capire l'intenzione e rispondere SOLO con un oggetto JSON, senza altro testo.

1. Se l'intenzione corrisponde a una delle AZIONI DISPONIBILI, anche detta con parole diverse, rispondi {"tipo": "azione", "id": "<id dell'azione>"}.
2. Se vuole andare in uno dei LUOGHI RAGGIUNGIBILI, rispondi {"tipo": "movimento", "verso": "<id del luogo>"}.
3. Se e' un'azione sensata ma non prevista, rispondi {"tipo": "libera", "testo": "<che cosa accade mentre lo fa>", "prova": null oppure {"abilita": "<nome esatto tra le ABILITA'>", "difficolta": "normale" oppure "arduo" oppure "estremo"}, "successo": "<esito se riesce>", "fallimento": "<esito se fallisce>", "minuti": <durata in minuti>}. Chiedi una prova solo quando l'esito e' davvero incerto.
4. Se e' impossibile, o fuori dal mondo e dall'epoca dell'avventura, rispondi {"tipo": "impossibile", "testo": "<spiegazione dentro la storia>"}.
5. Se vuole lanciare uno degli INCANTESIMI CONOSCIUTI, rispondi {"tipo": "incantesimo", "nome": "<nome esatto>", "testo": "<come lo lancia, una frase>"}: costi, tiri ed effetti li applica il gioco. Un incantesimo che non conosce e' "impossibile".

Regole ferree:
- Non inventare indizi, rivelazioni, persone, creature o oggetti importanti: quelli arrivano solo dalle azioni disponibili. Puoi aggiungere solo atmosfera, sensazioni, dettagli senza conseguenze.
- Non rivelare nulla che il personaggio non sappia gia'. Non nominare le azioni disponibili che il giocatore non ha chiesto.
- Gli OGGETTI contano: se il giocatore usa in modo sensato un oggetto che ha (una corda per calarsi, una torcia al buio, un piede di porco), l'azione libera diventa possibile o piu' facile; se vuole usare un oggetto che non ha, e' "impossibile" e spiega che non ce l'ha.
- Le azioni SEGRETE sono cose che il giocatore deve pensare da solo: "mi guardo intorno" o "cerco indizi" non bastano, serve un gesto preciso e sensato (frugare nella cenere del caminetto, chiedere di una persona per nome). Se la richiesta e' vaga, rispondi con "libera" senza svelarle.
- Scrivi in italiano, frasi brevi e atmosferiche, al massimo tre frasi per campo, al presente."""

const SERVIZI := {
	"ollama": {"nome": "Ollama su questo computer", "url": "http://localhost:11434"},
	"gemini": {"nome": "Google Gemini (online)", "url": "https://generativelanguage.googleapis.com/v1beta"},
	"openai": {"nome": "OpenRouter, OpenAI o compatibili (online)", "url": "https://openrouter.ai/api/v1"},
}

var servizio: String = "ollama"
var chiave: String = ""
var url: String = "http://localhost:11434"
var modello: String = ""
var postazione: bool = false
var ultimo_errore: String = ""
var servite: int = 0

# --- Consumo e costo ---------------------------------------------------------
# Token e spesa stimata delle richieste fatte da questo dispositivo: in questa
# sessione e in totale (finche' non si azzera). Con OpenRouter il costo e' quello
# vero restituito dal servizio; con Gemini e altri e' una stima dai prezzi.
const CONSUMO := "user://ia_consumo.json"
signal consumo_cambiato
var totale: Dictionary = {"richieste": 0, "ingresso": 0, "uscita": 0, "costo": 0.0, "dal": ""}
var sessione: Dictionary = {"richieste": 0, "ingresso": 0, "uscita": 0, "costo": 0.0}
## Prezzi in dollari per milione di token; negativi = scelti in base al modello.
var prezzo_ingresso: float = -1.0
var prezzo_uscita: float = -1.0


func _init() -> void:
	carica()


func carica() -> void:
	var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(IMPOSTAZIONI)) if FileAccess.file_exists(IMPOSTAZIONI) else null
	if typeof(letto) == TYPE_DICTIONARY:
		url = str(letto.get("url", url))
		servizio = str(letto.get("servizio", servizio))
		chiave = str(letto.get("chiave", chiave))
		if not SERVIZI.has(servizio):
			servizio = "ollama"
		modello = str(letto.get("modello", modello))
		postazione = bool(letto.get("postazione", postazione))
		prezzo_ingresso = float(letto.get("prezzo_ingresso", prezzo_ingresso))
		prezzo_uscita = float(letto.get("prezzo_uscita", prezzo_uscita))
	var consumo: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONSUMO)) if FileAccess.file_exists(CONSUMO) else null
	if typeof(consumo) == TYPE_DICTIONARY:
		for k in totale:
			if consumo.has(k):
				totale[k] = consumo[k]
	if str(totale["dal"]).is_empty():
		totale["dal"] = Time.get_date_string_from_system()


func salva() -> void:
	var f := FileAccess.open(IMPOSTAZIONI, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"servizio": servizio, "url": url, "chiave": chiave, "modello": modello, "postazione": postazione,
			"prezzo_ingresso": prezzo_ingresso, "prezzo_uscita": prezzo_uscita}))


## Prezzi indicativi (dollari per milione di token, ingresso e uscita) per
## famiglia di modello, dai listini di dicembre 2026. Si possono correggere
## a mano nel pannello del Custode IA.
const LISTINO := [
	["flash-lite", 0.10, 0.40], ["2.5-flash", 0.30, 2.50], ["2.0-flash", 0.10, 0.40],
	["flash", 0.75, 3.75], ["pro", 2.00, 12.00], ["mini", 0.25, 2.00], ["haiku", 1.00, 5.00],
]

## Vector2(ingresso, uscita) in dollari per milione di token.
func prezzi() -> Vector2:
	if servizio == "ollama":
		return Vector2.ZERO
	var auto := Vector2(1.0, 4.0)
	var nome: String = modello.to_lower()
	for voce in LISTINO:
		if nome.contains(voce[0]):
			auto = Vector2(voce[1], voce[2])
			break
	return Vector2(prezzo_ingresso if prezzo_ingresso >= 0.0 else auto.x, prezzo_uscita if prezzo_uscita >= 0.0 else auto.y)


func prezzi_automatici() -> bool:
	return prezzo_ingresso < 0.0 and prezzo_uscita < 0.0


func azzera_consumo() -> void:
	totale = {"richieste": 0, "ingresso": 0, "uscita": 0, "costo": 0.0, "dal": Time.get_date_string_from_system()}
	sessione = {"richieste": 0, "ingresso": 0, "uscita": 0, "costo": 0.0}
	_salva_consumo()
	consumo_cambiato.emit()


func _salva_consumo() -> void:
	var f := FileAccess.open(CONSUMO, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(totale))


## Legge i token dalla risposta del servizio e aggiorna i contatori.
func _registra(dati: Dictionary) -> void:
	var ingresso: int = 0
	var uscita: int = 0
	var costo: float = -1.0
	match servizio:
		"gemini":
			var u: Dictionary = dati.get("usageMetadata", {})
			ingresso = int(u.get("promptTokenCount", 0))
			# I token di "ragionamento" si pagano come uscita.
			uscita = int(u.get("candidatesTokenCount", 0)) + int(u.get("thoughtsTokenCount", 0))
		"openai":
			var u: Dictionary = dati.get("usage", {})
			ingresso = int(u.get("prompt_tokens", 0))
			uscita = int(u.get("completion_tokens", 0))
			if u.has("cost"):
				costo = float(u["cost"])
		_:
			ingresso = int(dati.get("prompt_eval_count", 0))
			uscita = int(dati.get("eval_count", 0))
			costo = 0.0
	if costo < 0.0:
		var p: Vector2 = prezzi()
		costo = (ingresso * p.x + uscita * p.y) / 1000000.0
	for conto in [totale, sessione]:
		conto["richieste"] = int(conto["richieste"]) + 1
		conto["ingresso"] = int(conto["ingresso"]) + ingresso
		conto["uscita"] = int(conto["uscita"]) + uscita
		conto["costo"] = float(conto["costo"]) + costo
	_salva_consumo()
	consumo_cambiato.emit()


## Il costo in testo: "0,4 centesimi di dollaro", "1,23 dollari".
static func costo_testo(dollari: float) -> String:
	if dollari <= 0.0:
		return "gratis"
	if dollari < 1.0:
		return ("%.2f" % (dollari * 100.0)).replace(".", ",") + " cent. di dollaro"
	return ("%.2f" % dollari).replace(".", ",") + " dollari"


## Il credito rimasto, dove il servizio lo dice (OpenRouter). {} se non si sa.
func credito() -> Dictionary:
	if servizio != "openai" or not _base().contains("openrouter") or chiave.is_empty():
		return {}
	var r: Dictionary = await _richiesta(_base() + "/credits", HTTPClient.METHOD_GET, null, 20.0)
	if not r["ok"] or typeof(r["dati"]) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = r["dati"].get("data", {})
	return {"acquistato": float(d.get("total_credits", 0.0)), "speso": float(d.get("total_usage", 0.0)),
		"rimasto": float(d.get("total_credits", 0.0)) - float(d.get("total_usage", 0.0))}


func pronta() -> bool:
	return not modello.is_empty() and (servizio == "ollama" or not chiave.is_empty())


func online() -> bool:
	return servizio != "ollama"


func _base() -> String:
	return url.strip_edges().trim_suffix("/")


func _intestazioni() -> PackedStringArray:
	var h := PackedStringArray(["Content-Type: application/json"])
	match servizio:
		"gemini":
			h.append("x-goog-api-key: " + chiave.strip_edges())
		"openai":
			h.append("Authorization: Bearer " + chiave.strip_edges())
			h.append("X-Title: GURPS")
	return h


## Il messaggio d'errore che il servizio ha messo nella risposta, se c'e'.
func _spiega(r: Dictionary) -> String:
	if typeof(r["dati"]) == TYPE_DICTIONARY and typeof(r["dati"].get("error")) == TYPE_DICTIONARY:
		return " " + str(r["dati"]["error"].get("message", ""))
	if typeof(r["dati"]) == TYPE_DICTIONARY and typeof(r["dati"].get("error")) == TYPE_STRING:
		return " " + str(r["dati"]["error"])
	return ""


## Modelli disponibili, o [] se il servizio non risponde.
func modelli() -> Array:
	if online() and chiave.strip_edges().is_empty():
		ultimo_errore = "Scrivi la chiave API del servizio."
		return []
	var indirizzo: String = {"ollama": "/api/tags", "gemini": "/models?pageSize=200", "openai": "/models"}[servizio]
	var r: Dictionary = await _richiesta(_base() + indirizzo, HTTPClient.METHOD_GET, null, 20.0)
	if not r["ok"] or typeof(r["dati"]) != TYPE_DICTIONARY:
		if servizio == "ollama":
			ultimo_errore = "Ollama non risponde su %s. È aperto con il permesso per questa pagina? Su Safari non funziona: usa Chrome." % url
		else:
			ultimo_errore = "Il servizio non risponde (%d). Controlla la chiave.%s" % [r["codice"], _spiega(r)]
		return []
	var nomi: Array = []
	match servizio:
		"ollama":
			for m in r["dati"].get("models", []):
				nomi.append(str(m.get("name", "")))
		"gemini":
			for m in r["dati"].get("models", []):
				if "generateContent" in m.get("supportedGenerationMethods", []):
					nomi.append(str(m.get("name", "")).trim_prefix("models/"))
		"openai":
			for m in r["dati"].get("data", []):
				nomi.append(str(m.get("id", "")))
	nomi.sort()
	return nomi


## Prepara i messaggi per il modello dalla scena corrente.
static func messaggi(partita: Partita, inv: Investigatore, testo: String) -> Array:
	var qui: String = partita.luogo_di(inv)
	var luogo: Dictionary = partita.luogo(qui)
	var righe: Array = []
	righe.append("LUOGO: %s. %s" % [luogo.get("nome", qui), luogo.get("descrizione", "")])
	righe.append("ORA: %s" % partita.ora())
	if partita.chiuso(qui):
		righe.append("ATTENZIONE: a quest'ora il luogo è chiuso (%s). Non si entra e non si parla con chi ci lavora: chi tenta trova porte sbarrate." % partita.testo_chiuso(qui))
	var presenti: Array = []
	for m in partita.presenti(qui):
		presenti.append(m.nome)
	righe.append("INVESTIGATORE CHE AGISCE: %s (%s). Presenti: %s." % [inv.nome, inv.professione, ", ".join(presenti)])
	var con: String = partita.dialogo_con(inv)
	if not con.is_empty():
		var png: Dictionary = partita.avventura.get("png", {}).get(con, {})
		righe.append("SCENA DI DIALOGO con %s (%s). %s Se l'investigatore gli parla, rispondi nei panni di questo personaggio, con la sua voce e quello che sa; non rivelare piu' di quanto direbbe." % [png.get("nome", con), png.get("ruolo", ""), str(png.get("descrizione", png.get("testo", "")))])
	var nomi_abilita: Array = inv.abilita.keys()
	nomi_abilita.sort_custom(func(a, b): return inv.valore(a) > inv.valore(b))
	var abilita: Array = []
	for n in nomi_abilita:
		abilita.append("%s %d" % [n, inv.valore(n)])
	for c in (["ST", "DX", "IQ", "HT", "Vol", "Per"] if inv.gurps else ["FOR", "COS", "DES", "INT", "POT", "FAS", "IST"]):
		abilita.append("%s %d" % [c, inv.car(c)])
	righe.append("ABILITA': " + ", ".join(abilita))
	if not inv.tratti.is_empty():
		righe.append("VANTAGGI E SVANTAGGI: %s. Tienine conto quando racconti: gli svantaggi (Segreto, Nemico, Codice d'Onore, Voto, Senso del Dovere...) sono tentazioni e guai del personaggio, mai ordini al giocatore." % ", ".join(inv.tratti.map(func(t): return str(t.get("nome", "")))))
	righe.append("OGGETTI: " + (", ".join(inv.oggetti) if not inv.oggetti.is_empty() else "nessuno"))
	righe.append("INCANTESIMI CONOSCIUTI: " + (", ".join(inv.incantesimi) if not inv.incantesimi.is_empty() else "nessuno") + ". %s %d." % ["Punti Affaticamento" if inv.gurps else "Punti Magia", inv.pm])
	var indizi: Array = []
	for id in partita.indizi:
		indizi.append(str(partita.avventura.get("indizi", {}).get(id, {}).get("titolo", id)))
	righe.append("INDIZI GIA' SCOPERTI: " + (", ".join(indizi) if not indizi.is_empty() else "nessuno"))
	var recenti: Array = []
	for i in range(maxi(0, partita.diario.size() - 10), partita.diario.size()):
		var v: Dictionary = partita.diario[i]
		if v["tipo"] in ["narrazione", "azione", "tiro", "indizio"]:
			recenti.append("- " + str(v["testo"]).left(300))
	righe.append("ULTIMI EVENTI:\n" + "\n".join(recenti))
	var azioni: Array = []
	for a in partita.azioni_disponibili(inv):
		if partita.a_voce(a):
			azioni.append("- %s: %s [col tiro: sceglila se il giocatore descrive questo gesto, anche con altre parole]" % [a["id"], a.get("etichetta", "")])
		elif partita.nascosta(a):
			# Il giocatore non la vede: va scelta solo se la descrive davvero.
			azioni.append("- %s: %s [SEGRETA: sceglila solo se il giocatore descrive proprio questo gesto o questa domanda, non per un'intenzione generica]" % [a["id"], a.get("etichetta", "")])
		else:
			azioni.append("- %s: %s" % [a["id"], a.get("etichetta", "")])
	righe.append("AZIONI DISPONIBILI:\n" + ("\n".join(azioni) if not azioni.is_empty() else "- nessuna"))
	var uscite: Array = []
	for u in partita.uscite(inv):
		if partita.anonimo(u["verso"]):
			uscite.append("- %s: un passaggio verso un luogo mai visto (non nominarlo e non descriverlo)" % u["verso"])
		else:
			uscite.append("- %s: %s" % [u["verso"], partita.luogo(u["verso"]).get("nome", u["verso"])])
	righe.append("LUOGHI RAGGIUNGIBILI:\n" + ("\n".join(uscite) if not uscite.is_empty() else "- nessuno"))
	righe.append("RICHIESTA DEL GIOCATORE: " + testo)
	return [{"role": "system", "content": ISTRUZIONI}, {"role": "user", "content": "\n".join(righe)}]


## Il Custode risponde con un JSON breve: niente "ragionamento" nascosto, che
## Gemini fa pagare come testo scritto e che puo' costare dieci volte la risposta.
func _configurazione_gemini() -> Dictionary:
	var c := {"temperature": 0.5, "responseMimeType": "application/json", "maxOutputTokens": 1500}
	var nome: String = modello.to_lower()
	if nome.contains("2.5") and nome.contains("pro"):
		c["thinkingConfig"] = {"thinkingBudget": 128}
	elif nome.contains("2.5"):
		c["thinkingConfig"] = {"thinkingBudget": 0}
	return c


## Chiede al modello e restituisce l'oggetto JSON della risposta, o {}.
func chiedi(msg: Array) -> Dictionary:
	if not pronta():
		ultimo_errore = "Nessun modello scelto per l'IA."
		return {}
	var r: Dictionary
	match servizio:
		"gemini":
			var sistema: String = ""
			var contenuti: Array = []
			for m in msg:
				if m["role"] == "system":
					sistema += str(m["content"])
				else:
					contenuti.append({"role": "model" if m["role"] == "assistant" else "user", "parts": [{"text": str(m["content"])}]})
			var corpo_g := {"contents": contenuti, "generationConfig": _configurazione_gemini()}
			if not sistema.is_empty():
				corpo_g["systemInstruction"] = {"parts": [{"text": sistema}]}
			r = await _richiesta("%s/models/%s:generateContent" % [_base(), modello], HTTPClient.METHOD_POST, corpo_g, 90.0)
		"openai":
			var corpo_o := {"model": modello, "messages": msg, "temperature": 0.5, "response_format": {"type": "json_object"}}
			if _base().contains("openrouter"):
				# OpenRouter dice il costo vero di ogni risposta.
				corpo_o["usage"] = {"include": true}
			r = await _richiesta(_base() + "/chat/completions", HTTPClient.METHOD_POST, corpo_o, 90.0)
		_:
			r = await _richiesta(_base() + "/api/chat", HTTPClient.METHOD_POST, {"model": modello, "messages": msg, "stream": false, "format": "json",
				"options": {"temperature": 0.5, "num_ctx": 8192}}, 240.0)
	if not r["ok"] or typeof(r["dati"]) != TYPE_DICTIONARY:
		ultimo_errore = "Il modello non ha risposto (%d).%s" % [r["codice"], _spiega(r)]
		return {}
	_registra(r["dati"])
	var contenuto: String = ""
	match servizio:
		"gemini":
			for c in r["dati"].get("candidates", []):
				for parte in c.get("content", {}).get("parts", []):
					contenuto += str(parte.get("text", ""))
		"openai":
			for c in r["dati"].get("choices", []):
				contenuto += str(c.get("message", {}).get("content", ""))
		_:
			contenuto = str(r["dati"].get("message", {}).get("content", ""))
	var oggetto: Variant = JSON.parse_string(contenuto)
	if typeof(oggetto) != TYPE_DICTIONARY:
		# Alcuni modelli circondano il JSON di altro testo: si prende la parte tra graffe.
		var inizio: int = contenuto.find("{")
		var fine: int = contenuto.rfind("}")
		if inizio >= 0 and fine > inizio:
			oggetto = JSON.parse_string(contenuto.substr(inizio, fine - inizio + 1))
	if typeof(oggetto) != TYPE_DICTIONARY:
		ultimo_errore = "Il modello ha risposto in un formato inatteso."
		return {}
	return oggetto


## Postazione: risponde alle richieste che arrivano nelle stanze del Custode.
## Gira finche' "postazione" e' vera e il nodo e' nell'albero.
func servi(rete: Rete) -> void:
	while is_inside_tree() and postazione:
		var richieste: Array = await rete.richieste_ia()
		for r in richieste:
			if not postazione:
				break
			var risposta: Dictionary = await chiedi(r["messaggi"])
			if risposta.is_empty():
				risposta = {"tipo": "errore", "testo": ultimo_errore}
			await rete.rispondi_ia(r["stanza"], r["id"], risposta)
			servite += 1
		await get_tree().create_timer(2.0).timeout


func _richiesta(indirizzo: String, metodo: int, corpo: Variant, attesa: float) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = attesa
	http.accept_gzip = false
	add_child(http)
	var testo: String = "" if metodo == HTTPClient.METHOD_GET else JSON.stringify(corpo)
	if http.request(indirizzo, _intestazioni(), metodo, testo) != OK:
		http.queue_free()
		return {"ok": false, "codice": 0, "dati": null}
	var esito: Array = await http.request_completed
	http.queue_free()
	var dati: Variant = JSON.parse_string(PackedByteArray(esito[3]).get_string_from_utf8())
	return {"ok": esito[0] == HTTPRequest.RESULT_SUCCESS and esito[1] == 200, "codice": esito[1], "dati": dati}
