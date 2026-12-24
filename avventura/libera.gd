class_name TestoLibero
extends RefCounted
## Applica alla partita la risposta del Custode IA a un'azione scritta dal
## giocatore. L'IA non decide mai gli esiti: sceglie un'azione prevista, un
## luogo, oppure propone un tiro; i dadi e lo stato li gestisce il motore.
## Indizi, fatti e oggetti dell'avventura si ottengono solo dalle azioni previste.

const DIFFICOLTA := {"normale": Prove.NORMALE, "arduo": Prove.ARDUO, "estremo": Prove.ESTREMO}


static func applica(partita: Partita, inv: Investigatore, richiesta: String, risposta: Dictionary, gruppo_unito: bool = true) -> Dictionary:
	var tipo: String = str(risposta.get("tipo", ""))
	partita.annuncia_turno(inv)
	partita._scrivi("azione", richiesta, {"chi": inv.nome, "libera": true})
	match tipo:
		"azione":
			var id: String = str(risposta.get("id", ""))
			for a in partita.azioni_disponibili(inv):
				if a["id"] == id and partita.a_voce(a):
					# Tiri a voce: il Custode dice che tiro serve, e l'azione compare.
					partita.scoperte[id] = true
					if not _pulito(risposta.get("testo", "")).is_empty():
						partita._scrivi("narrazione", _pulito(risposta["testo"]), {"ia": true})
					partita._scrivi("narrazione", "Il Master: %s. Serve un tiro di %s%s: l'azione è tra le tue scelte." % [str(a.get("etichetta", id)), partita.migliore_abilita(inv, a["prova"].get("abilita", [])), {"arduo": " (successo Arduo)", "estremo": " (successo Estremo)"}.get(str(a["prova"].get("difficolta", "normale")), "")], {"chi": inv.nome, "ia": true})
					return {"ok": true, "tipo": "scoperta"}
				if a["id"] == id:
					var esito: Dictionary = partita.esegui(id, inv)
					return {"ok": true, "tipo": "azione", "in_sospeso": esito.get("in_sospeso", false)}
		"movimento":
			var verso: String = str(risposta.get("verso", ""))
			for u in partita.uscite(inv):
				if u["verso"] == verso:
					partita.muovi(inv, verso, gruppo_unito)
					return {"ok": true, "tipo": "movimento"}
		"incantesimo":
			var nome: String = str(risposta.get("nome", ""))
			for conosciuto in inv.incantesimi:
				if str(conosciuto).to_lower() == nome.to_lower():
					var inc: Dictionary = partita.incantesimo(conosciuto)
					if inc.get("combattimento", false) and not inc.has("effetti") and not inc.has("fuori") and partita.scontro_richiesto.is_empty():
						partita._scrivi("narrazione", "%s prepara %s, ma qui non c'è nessuno contro cui scagliarlo: si usa negli scontri." % [inv.nome, conosciuto], {"ia": true})
						return {"ok": true, "tipo": "solo_testo"}
					if Prove.gurps() and not GurpsMagia.puo_lanciare(inv, inc, conosciuto):
						partita._scrivi("narrazione", "%s non ha la forza per lanciare %s." % [inv.nome, conosciuto], {"ia": true})
						return {"ok": true, "tipo": "solo_testo"}
					if not Prove.gurps() and not Magia.puo_lanciare(inv, inc):
						partita._scrivi("narrazione", "%s non ha la forza per lanciare %s: servono %d Punti Magia." % [inv.nome, conosciuto, int(inc.get("costo_pm", 0))], {"ia": true})
						return {"ok": true, "tipo": "solo_testo"}
					if not _pulito(risposta.get("testo", "")).is_empty():
						partita._scrivi("narrazione", _pulito(risposta["testo"]), {"ia": true})
					partita.applica([{"lancia": conosciuto}], inv)
					partita.impegna([inv], maxi(int(inc.get("minuti", 1)), 1), inv)
					return {"ok": true, "tipo": "incantesimo"}
			partita._scrivi("narrazione", "%s non conosce quell'incantesimo." % inv.nome, {"ia": true})
			return {"ok": true, "tipo": "impossibile"}
		"impossibile":
			if not _pulito(risposta.get("testo", "")).is_empty():
				partita._scrivi("narrazione", _pulito(risposta.get("testo", "")), {"ia": true})
			return {"ok": true, "tipo": "impossibile"}
		"libera":
			return _libera(partita, inv, risposta)
	# Risposta non valida, o azione/luogo che non esiste: si racconta senza effetti.
	if not _pulito(risposta.get("testo", "")).is_empty():
		partita._scrivi("narrazione", _pulito(risposta["testo"]), {"ia": true})
		return {"ok": true, "tipo": "solo_testo"}
	partita._scrivi("narrazione", "Il Master non ha capito che cosa vuoi fare. Prova a dirlo in un altro modo.", {"ia": true})
	return {"ok": false, "tipo": "non_capito"}


static func _libera(partita: Partita, inv: Investigatore, r: Dictionary) -> Dictionary:
	if not _pulito(r.get("testo", "")).is_empty():
		partita._scrivi("narrazione", _pulito(r["testo"]), {"ia": true})
	var prova: Variant = r.get("prova", null)
	var esito_testo: String = _pulito(r.get("successo", ""))
	if typeof(prova) == TYPE_DICTIONARY and not str(prova.get("abilita", "")).is_empty():
		var abilita: String = abilita_valida(inv, str(prova["abilita"]))
		var difficolta: int = DIFFICOLTA.get(str(prova.get("difficolta", "normale")).to_lower(), Prove.NORMALE)
		var tiro: Dictionary = Prove.tiro_abilita(partita.dadi, inv.valore(abilita), difficolta, 0 if partita.oggetto_utile(inv, abilita).is_empty() else 1)
		tiro["abilita"] = abilita
		partita._scrivi("tiro", "%s: %d su %d, %s" % [abilita, tiro["tiro"], tiro["soglia"], Prove.nome_livello(tiro["livello"])], {"chi": inv.nome, "prova": tiro})
		if tiro["riuscito"]:
			inv.spunta(abilita)
		else:
			esito_testo = _pulito(r.get("fallimento", ""))
	if not esito_testo.is_empty():
		partita._scrivi("narrazione", esito_testo, {"ia": true})
	partita.impegna(partita.insieme_a(inv), clampi(int(r.get("minuti", 5)), 1, 60), inv)
	return {"ok": true, "tipo": "libera"}


## Il nome dell'abilita' come lo conosce la scheda; se l'IA ne inventa una,
## si ripiega su INT, il tiro Idea.
static func abilita_valida(inv: Investigatore, nome: String) -> String:
	var cercato: String = nome.strip_edges().to_lower()
	var candidati: Array = inv.abilita.keys() + inv._base.keys() + inv.caratteristiche.keys()
	for c in candidati:
		if str(c).to_lower() == cercato:
			return c
	for c in candidati:
		if str(c).to_lower().begins_with(cercato) or cercato.begins_with(str(c).to_lower()):
			return c
	return "INT"


static func _pulito(testo: Variant) -> String:
	# L'IA a volte risponde con null al posto di un testo vuoto.
	if testo == null:
		return ""
	var t: String = str(testo).strip_edges()
	return "" if t == "<null>" or t == "null" else t.left(1200)
