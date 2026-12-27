extends RefCounted
## Prove del verificatore: per ogni difetto un modulo piccolo che ce l'ha, il
## messaggio giusto e, quando c'e', il rimedio che lo fa sparire.

var _p: Object
var _amb: Ambientazione


func _init(prove: Object) -> void:
	_p = prove


func _base() -> Dictionary:
	var d: String = "Una stanza con quattro mura e molta polvere dappertutto."
	return {"id": "prova", "titolo": "Prova", "inizio": {"luogo": "atrio", "ora": "09:00", "testo": "Si comincia."},
		"luoghi": {
			"atrio": {"nome": "Atrio", "zona": "casa", "descrizione": d, "uscite": [{"verso": "studio", "minuti": 1}, {"verso": "cripta", "minuti": 5, "condizione": {"indizio": "chiave"}}]},
			"studio": {"nome": "Studio", "zona": "casa", "descrizione": d, "uscite": [{"verso": "atrio", "minuti": 1}]},
			"cripta": {"nome": "Cripta", "zona": "casa", "descrizione": d, "uscite": [{"verso": "atrio", "minuti": 5}]}},
		"indizi": {"chiave": {"titolo": "La chiave", "testo": "Una chiave di ferro, pesante."}},
		"azioni": [
			{"id": "cerca", "luogo": "studio", "etichetta": "Cerca", "prova": {"abilita": ["Osservazione"]}, "esiti": {"successo": [{"indizio": "chiave"}]}},
			{"id": "chiudi", "luogo": "cripta", "etichetta": "Chiudi il sarcofago", "esiti": {"sempre": [{"finale": "bene"}]}}],
		"finali": [{"id": "bene", "testo": "Il sarcofago è chiuso, e questa volta resta chiuso."}]}


func _guarda(a: Dictionary) -> Verificatore:
	var v := Verificatore.new(a, _amb)
	v.esamina()
	return v


func _testi(v: Verificatore) -> String:
	return " / ".join(v.problemi.map(func(x): return "%d %s %s" % [x["livello"], x["testo"], x["perche"]]))


## Il difetto si vede (contiene il testo) e il primo rimedio lo toglie.
func _difetto(a: Dictionary, livello: int, testo: String, cosa: String, scelta: Variant = null) -> void:
	var v: Verificatore = _guarda(a)
	var trovati: Array = v.problemi.filter(func(x): return x["livello"] == livello and x["testo"].contains(testo))
	_p.uguale(trovati.size(), 1, "verificatore, %s: %s" % [cosa, _testi(v)])
	if trovati.is_empty() or scelta == null:
		return
	v.ripara(trovati[0]["rimedi"][0], scelta)
	var dopo: Verificatore = _guarda(a)
	_p.uguale(dopo.problemi.filter(func(x): return x["testo"].contains(testo)).size(), 0, "rimedio, %s: %s" % [cosa, _testi(dopo)])


func esegui() -> void:
	_amb = Ambientazione.carica("res://ambientazioni/%s.json" % ("gurps_4e" if FileAccess.file_exists("res://ambientazioni/gurps_4e.json") else "cthulhu_7e"))
	var abilita: String = "Osservazione" if str(_amb.dati.get("sistema", "d100")) == "gurps" else "Individuare"
	var pulito: Dictionary = _base()
	pulito["azioni"][0]["prova"]["abilita"] = [abilita]
	_p.uguale(_testi(_guarda(pulito)), "", "verificatore: un modulo a posto non ha problemi")
	var a: Dictionary = pulito.duplicate(true)
	a["azioni"].remove_at(0)
	_difetto(a, 0, "Nessuno dà l'indizio «La chiave»", "indizio orfano", "studio")
	var v: Verificatore = _guarda(pulito.duplicate(true))
	a = pulito.duplicate(true)
	a["azioni"].remove_at(0)
	v = _guarda(a)
	_p.uguale(v.problemi.filter(func(x): return x["testo"].begins_with("Nessuno")).map(func(x): return x["perche"].contains("«Cripta»") and x["perche"].contains("«bene»")), [true], "dice che cosa resta chiuso")
	a = pulito.duplicate(true)
	a["luoghi"]["torre"] = {"nome": "Torre", "zona": "casa", "descrizione": "Una torre altissima, e nessuna scala per salirci.", "uscite": []}
	_difetto(a, 0, "Non si arriva mai in «Torre»", "luogo isolato", "atrio")
	a = pulito.duplicate(true)
	a["luoghi"]["studio"]["uscite"] = []
	_difetto(a, 0, "Da «Studio» non si esce più", "vicolo cieco", "atrio")
	# Un giro chiuso: la chiave sta nella cripta che apre.
	a = pulito.duplicate(true)
	a["azioni"][0]["luogo"] = "cripta"
	_difetto(a, 0, "è un giro chiuso", "giro chiuso")
	# Di sola andata senza la chiave: di la' non si finisce piu'.
	a = pulito.duplicate(true)
	a["luoghi"]["atrio"]["uscite"].append({"verso": "pozzo", "minuti": 1})
	a["luoghi"]["pozzo"] = {"nome": "Pozzo", "zona": "casa", "descrizione": "Un pozzo profondo, con le pareti lisce e l'acqua ferma.", "uscite": [{"verso": "grotta", "minuti": 1}]}
	a["luoghi"]["grotta"] = {"nome": "Grotta", "zona": "casa", "descrizione": "Una grotta bassa, con una porta di ferro in fondo.", "uscite": [{"verso": "pozzo", "minuti": 1}]}
	a["azioni"].append({"id": "porta", "luogo": "grotta", "etichetta": "Apri la porta", "condizione": {"indizio": "chiave"}, "esiti": {"sempre": [{"finale": "bene"}]}})
	_difetto(a, 0, "troppo presto resta bloccato", "sola andata", "atrio")
	# Il tiro che da' un oggetto necessario e non si ritenta.
	a = pulito.duplicate(true)
	a["azioni"][0]["esiti"] = {"successo": [{"oggetto": "Grimaldello"}]}
	a["luoghi"]["atrio"]["uscite"][1]["condizione"] = {"oggetto": "Grimaldello"}
	a["indizi"] = {}
	_difetto(a, 0, "se il tiro fallisce, l'avventura non si può più finire", "tiro decisivo", "")
	a = pulito.duplicate(true)
	a["azioni"][1]["esiti"]["sempre"][0]["finale"] = "benee"
	_difetto(a, 0, "«benee», che non esiste", "finale scritto male", "")
	a = pulito.duplicate(true)
	a["azioni"][0]["prova"]["abilita"] = [abilita.left(-1)]
	_difetto(a, 1, "un'abilità che il gioco non ha", "abilità scritta male", "")
	a = pulito.duplicate(true)
	a["luoghi"]["studio2"] = {"nome": "Lo studio", "zona": "casa", "descrizione": a["luoghi"]["studio"]["descrizione"], "uscite": [{"verso": "atrio", "minuti": 1}]}
	a["luoghi"]["atrio"]["uscite"].append({"verso": "studio2", "minuti": 1})
	_difetto(a, 1, "sembrano lo stesso", "luogo doppio", "")
	_p.uguale([a["luoghi"].has("studio2"), JSON.stringify(a).contains("studio2"), a["luoghi"]["atrio"]["uscite"].size()], [false, false, 2], "unendo due luoghi non restano riferimenti né uscite doppie")
	a = pulito.duplicate(true)
	a["luoghi"]["studio"]["descrizione"] = "The study is full of dust and the players will find a key with a tag."
	_difetto(a, 1, "è rimasto in inglese", "testo non tradotto")
	a = pulito.duplicate(true)
	a["luoghi"]["studio"]["descrizione"] = "Se i giocatori cercano bene, il master dica che c'è una chiave."
	_difetto(a, 1, "parla al Master", "nota per il Master")
	a = pulito.duplicate(true)
	a["mappe"] = {"m": {"titolo": "Casa", "file": "immagini/m.png", "zone": ["casa"], "stanze": [{"id": "s", "punti": [[0, 0], [1, 0], [1, 1]], "luoghi": []}]}}
	a["luoghi"]["atrio"]["mappa"] = {"m": [0.5, 0.5]}
	_difetto(a, 1, "resta sempre nascosta", "stanza che nessuno scopre")
	# Rinominare e togliere riferimenti.
	a = pulito.duplicate(true)
	Verificatore.sostituisci(a, "luogo", "cripta", "sepolcro")
	_p.uguale([a["luoghi"]["atrio"]["uscite"][1]["verso"], a["azioni"][1]["luogo"], a["luoghi"].has("cripta")], ["sepolcro", "sepolcro", true], "rinominare un luogo aggiorna uscite e azioni")
	a = pulito.duplicate(true)
	Verificatore.togli(a, "luogo", "cripta")
	_p.uguale(a["luoghi"]["atrio"]["uscite"].size(), 1, "tolto un luogo, sparisce l'uscita che ci portava")
	_p.uguale(EditorAvventura.interi({"a": 5.0, "b": [1.5, 2.0]}), {"a": 5, "b": [1.5, 2]}, "numeri interi senza decimali")
	# Le proposte della rilettura: si applicano, si annullano, restano giocabili.
	a = pulito.duplicate(true)
	var pacco := Pacchetto.new()
	pacco.avventura = a
	pacco.manifesto = {"id": "prova", "titolo": "Prova", "sistema": "x"}
	var ed := EditorAvventura.new(pacco, null, _amb)
	for prop in [{"tipo": "aggiungi", "cosa": "indizio", "dati": {"nome": "Macchia di sangue", "testo": "Una macchia scura sul pavimento.", "luogo": "studio", "come": "Alza il tappeto", "abilita": abilita}},
			{"tipo": "aggiungi", "cosa": "luogo", "dati": {"nome": "La soffitta", "testo": "Travi basse, casse e un baule aperto.", "luogo": "studio", "minuti": 3}},
			{"tipo": "aggiungi", "cosa": "png", "dati": {"nome": "Il custode", "testo": "Un vecchio con un mazzo di chiavi.", "luogo": "atrio"}},
			{"tipo": "collega", "da": "studio", "a": "cripta"}, {"tipo": "cambia", "cosa": "azione", "id": "cerca", "campo": "luogo", "ora": "studio", "proposta": "atrio"}]:
		_p.uguale(ed.applica_proposta(prop), "", "proposta applicata: %s" % prop["tipo"])
	_p.uguale(_guarda(a).problemi.filter(func(x): return x["livello"] < 2).size(), 0, "dopo le proposte il modulo è ancora a posto")
	_p.uguale([a["azioni"][0]["luogo"], a["luoghi"]["soffitta"]["uscite"], a["png"].has("custode")], ["atrio", [{"verso": "studio", "minuti": 3}], true], "le proposte finiscono al loro posto")
	_p.uguale(ed.applica_proposta({"tipo": "cambia", "cosa": "indizio", "id": "boh", "campo": "testo", "proposta": "x"}), "non c'è più", "una proposta su una voce tolta non rompe niente")
	# Le novita' di una traduzione rifatta: un luogo arriva con le sue azioni e le strade; due volte non raddoppia.
	var pezzo: Dictionary = {"tipo": "innesta", "cosa": "luogo", "n": 0, "pagina": 0, "perche": "x", "dati": {"nome": "La torre", "testo": "Vento.", "luogo": ""}, "voci": {"luoghi": {"torre": {"nome": "La torre", "zona": "casa", "descrizione": "Vento e corvi neri.", "uscite": [], "mappa": {}}}, "indizi": {"penna": {"titolo": "La penna", "testo": "Una penna nera."}}},
		"azioni": [{"id": "cerca", "luogo": "torre", "etichetta": "Guarda in terra", "minuti": 5, "esiti": {"sempre": [{"indizio": "penna"}]}}], "uscite": [["torre", {"verso": "atrio", "minuti": 2}], ["atrio", {"verso": "torre", "minuti": 2}], ["torre", {"verso": "luna", "minuti": 2}]]}
	var azioni_prima: int = a["azioni"].size()
	_p.uguale([ed.applica_proposta(pezzo), ed.applica_proposta(pezzo), a["azioni"].size() - azioni_prima, a["luoghi"]["torre"]["uscite"], a["azioni"][-1]["id"]], ["", "", 1, [{"verso": "atrio", "minuti": 2}], "cerca_2"], "un luogo nuovo si innesta una volta sola")
	_p.uguale(_guarda(a).problemi.filter(func(x): return x["livello"] < 1).map(func(x): return x["testo"]), [], "il modulo con l'innesto sta in piedi")
	ed.free()
	# I gruppi che ragionano: arrivano in fondo da soli, e se una strada manca lo dicono.
	a = pulito.duplicate(true)
	a["azioni"][0]["prova"]["bonus"] = 9
	var gioco := Collaudo.new(a, _amb)
	gioco.ragionano = true
	for n in range(12):
		gioco.gioca(n + 1)
	var g: Dictionary = gioco.giudizio()
	_p.uguale([gioco._chiusure.keys().all(func(x): return x.begins_with("finale: ")), g["fermi"].filter(func(x): return x["livello"] == 0)], [true, []], "un modulo pulito si finisce ragionando")
	a = pulito.duplicate(true)
	a["luoghi"]["atrio"]["uscite"] = a["luoghi"]["atrio"]["uscite"].filter(func(u): return u["verso"] != "cripta")
	for x in a["azioni"]:
		if x["luogo"] == "atrio":
			x["condizione"] = {"ora_tra": ["03:00", "03:10"]}
	gioco = Collaudo.new(a, _amb)
	gioco.ragionano = true
	for n in range(6):
		gioco.gioca(n + 1)
	g = gioco.giudizio()
	_p.uguale([g["fermi"].size() > 0 and g["fermi"][0]["livello"] == 0, g["fine"][0]["livello"]], [true, 0], "senza la strada per la cripta i gruppi si bloccano e si vede")
	# Il correttore: con la strada tolta la rimette, e chi si blocca all'ora sbagliata trova l'orario.
	a = pulito.duplicate(true)
	for l in a["luoghi"].values():
		l["uscite"] = l["uscite"].filter(func(u): return u["verso"] != "cripta")
	var corr := Correttore.new(a, _amb)
	var pronte: Array = corr.proponi()
	_p.uguale([pronte.is_empty(), corr.a_mano.size()], [false, 0], "il correttore ha una proposta per ogni problema")
	for x in pronte:
		Correttore.applica(a, _amb, x["mosse"])
	_p.uguale(_guarda(a).problemi.filter(func(x): return x["livello"] < 2).map(func(x): return x["testo"]), [], "applicate le correzioni non resta niente")
	_p.uguale(Correttore._ore({"tutti": [{"ora_tra": ["11:30", "12:30"]}, {"non": {"ora_tra": ["08:00", "17:00"]}}]}), [["11:30", "12:30"], ["17:00", "08:00"]], "le fasce orarie si leggono, anche negate")
	a = pulito.duplicate(true)
	a["azioni"][1]["condizione"] = {"ora_tra": ["03:00", "03:20"]}
	corr = Correttore.new(a, _amb)
	corr._v = Verificatore.new(a, _amb)
	corr._v.esamina()
	var orario: Dictionary = corr._per_azione(a["azioni"][1]["id"], "ora", "x", "atrio")
	Correttore.applica(a, _amb, orario["mosse"])
	Correttore.applica(a, _amb, [{"m": "effetto", "dove": ["azione", a["azioni"][0]["id"], "fallimento"], "effetti": [{"tempo": 60}]}, {"m": "effetto", "dove": ["azione", a["azioni"][0]["id"], "fallimento"], "effetti": [{"tempo": 60}]}])
	_p.uguale([orario["mosse"].size(), a["azioni"].size(), a["azioni"][0]["esiti"]["fallimento"].filter(func(x): return x.has("tempo")).size(), _guarda(a).quanti(0)], [2, 4, 1, 0], "orario da leggere, attesa e fallimento che costa tempo")
	# La bacchetta: due stanze con una porta aperta fra loro.
	var im := Image.create(400, 300, false, Image.FORMAT_RGB8)
	im.fill(Color("eeeeee"))
	for r in [Rect2i(50, 50, 300, 6), Rect2i(50, 244, 300, 6), Rect2i(50, 50, 6, 200), Rect2i(344, 50, 6, 200), Rect2i(200, 50, 6, 90), Rect2i(200, 150, 6, 100)]:
		im.fill_rect(r, Color("222222"))
	var stanza: Array = EditorMappa.contorno(im, Vector2(0.3, 0.5))
	var x_max: float = 0.0
	for q in stanza:
		x_max = maxf(x_max, q[0])
	_p.uguale([stanza.size() >= 4, x_max > 0.47 and x_max < 0.54, EditorMappa.contorno(im, Vector2(0.04, 0.05))], [true, true, []], "la bacchetta trova la stanza e chiude la porta; fuori dai muri non trova niente")
	# Eliminare una stanza toglie anche le copie che le stanno sotto, non le vicine.
	var fatte: Array = [{"id": "a", "punti": [[0, 0], [0.4, 0], [0.4, 0.4], [0, 0.4]]}, {"id": "ab", "punti": [[0, 0], [0.4, 0], [0.4, 0.4], [0, 0.4]]}, {"id": "c", "punti": [[0.4, 0], [0.8, 0], [0.8, 0.4], [0.4, 0.4]]}, {"id": "d", "punti": [[0.1, 0.1], [0.2, 0.1], [0.2, 0.2], [0.1, 0.2]]}]
	_p.uguale([EditorMappa.elimina_stanza(fatte, fatte[1]), fatte.map(func(x): return x["id"])], [2, ["c", "d"]], "si elimina la stanza con le sue copie")
	# Trovata da sola, una stanza quasi dritta diventa un rettangolo; due volte la stessa no.
	var sola: Array = EditorMappa.stanza_da_sola(im, Vector2(0.3, 0.5), [])
	_p.uguale([sola.size(), EditorMappa.stanza_da_sola(im, Vector2(0.3, 0.5), [{"punti": sola}])], [4, []], "le stanze trovate da sole sono squadrate e non si ripetono")
	# Le porte: collegano, si chiudono, si trovano, e andandosene lasciano tutto com'era.
	a = pulito.duplicate(true)
	a["ambientazione"] = "gurps_4e" if str(_amb.dati.get("sistema", "d100")) == "gurps" else "cthulhu_7e"
	a["luoghi"]["soffitta"] = {"nome": "La soffitta", "zona": "casa", "descrizione": "Travi.", "uscite": []}
	a["mappe"] = {"m": {"titolo": "Casa", "file": "", "zone": ["casa"], "stanze": [{"id": "s1", "punti": [[0.1, 0.1], [0.4, 0.1], [0.4, 0.5], [0.1, 0.5]], "luoghi": ["studio"]}, {"id": "s2", "punti": [[0.43, 0.1], [0.8, 0.1], [0.8, 0.5], [0.43, 0.5]], "luoghi": ["soffitta"]}, {"id": "s3", "punti": [[0.1, 0.53], [0.4, 0.53], [0.4, 0.9], [0.1, 0.9]], "luoghi": ["atrio"]}]}}
	var prima: String = JSON.stringify([a["luoghi"], a["azioni"]])
	var quadro := Vector2(400, 300)
	var due: Array = Porte.stanze_a(a["mappe"]["m"]["stanze"], Vector2(0.41, 0.3), quadro)
	_p.uguale([due.map(func(x): return x["id"]), Porte.stanze_a(a["mappe"]["m"]["stanze"], Vector2(0.79, 0.9), quadro)], [["s1", "s2"], []], "una porta sta fra le due stanze vicine")
	var porta: Dictionary = Porte.crea(a, "m", due[0], due[1], Porte.sul_muro(due[0], due[1], Vector2(0.41, 0.3), quadro))
	_p.uguale([Porte.uscita(a, "studio", "soffitta"), Porte.uscita(a, "soffitta", "studio").get("verso", ""), str(porta["punto"])], [{"verso": "soffitta", "minuti": 1}, "studio", "[0.415, 0.3]"], "la porta collega i luoghi nei due versi")
	for modo in ["chiave", "segreta"]:
		Porte.imposta(a, porta, modo)
		_p.uguale([Porte.uscita(a, "studio", "soffitta")["condizione"], a["azioni"].filter(func(x): return x["id"] == Porte.id_azione(porta)).size(), _guarda(a).problemi.filter(func(x): return x["livello"] == 0 or x["testo"].contains("abilità")).map(func(x): return x["testo"])], [{"fatto": Porte.fatto(porta)}, 1, []], "porta %s: condizione e azione, senza errori" % modo)
	Porte.gira(a, porta)
	_p.uguale(a["azioni"][-1]["luogo"], "soffitta", "la porta si apre dall'altro lato")
	Porte.elimina(a, "m", porta)
	_p.uguale([JSON.stringify([a["luoghi"], a["azioni"]]) == prima, a["mappe"]["m"]["porte"]], [true, []], "tolta la porta, tutto torna com'era")
	_p.uguale([Porte.dai_collegamenti(a, "m", quadro), a["mappe"]["m"]["porte"][0]["lati"], Porte.dai_collegamenti(a, "m", quadro), JSON.stringify([a["luoghi"], a["azioni"]]) == prima], [1, ["studio", "atrio"], 0, true], "le porte dai collegamenti non cambiano la storia")
	Verificatore.togli(a, "luogo", "atrio")
	Porte.pulisci(a, "m")
	_p.uguale(a["mappe"]["m"]["porte"], [], "senza il luogo sparisce la porta")
	_regole_casa()


## Le regole della casa: che cosa manca, e che una volta messo a posto non lo dice piu'.
func _regole_casa() -> void:
	var gurps: bool = str(_amb.dati.get("sistema", "d100")) == "gurps"
	var a: Dictionary = _base()
	a["ambientazione"] = "gurps_4e" if gurps else "cthulhu_7e"
	a["inizio"].erase("ora")
	a["mappe"] = {"m": {"titolo": "Casa", "file": "", "zone": ["casa"], "velo": false}, "c": {"titolo": "Città", "file": "", "zone": ["citta"]}}
	for l in [["atrio", 0.2], ["studio", 0.5], ["cripta", 0.8]]:
		a["luoghi"][l[0]]["mappa"] = {"m": [l[1], 0.5]}
	a["luoghi"]["archivio"] = {"nome": "L'archivio di Stato", "zona": "citta", "descrizione": "Faldoni fino al soffitto, e una scala.", "mappa": {"c": [0.2, 0.2]}, "uscite": [{"verso": "atrio", "minuti": 30}]}
	a["luoghi"]["banca"] = {"nome": "La banca", "zona": "citta", "descrizione": "Sportelli di ottone, tutti lucidi.", "mappa": {"c": [0.6, 0.2]}, "uscite": [{"verso": "atrio", "minuti": 30}], "aperto": {"condizione": {"ora_tra": ["09:00", "13:00"]}}}
	a["luoghi"]["atrio"]["uscite"].append_array([{"verso": "archivio", "minuti": 30}, {"verso": "banca", "minuti": 30}])
	a["luoghi"]["studio"]["nome"] = "La biblioteca"
	a["creature"] = {"s": {"nome": "Scheletro", "caratteristiche": {}}, "u": {"nome": "Uomo", "caratteristiche": {}}}
	for i in range(12):
		a["azioni"].append({"id": "x%d" % i, "luogo": "studio", "etichetta": "Guarda il libro %d" % i, "esiti": {"sempre": [{"testo": "Niente."}]}})
	var v: Verificatore = _guarda(a)
	var chiavi: Array = RegoleCasa.mancanze(a, v).map(func(x): return x["chiave"])
	_p.uguale(chiavi, ["casa:mappa:m", "casa:ora", "casa:orario:archivio", "casa:nascoste", "casa:creatura:s"], "regole della casa: quello che manca")
	_p.uguale(v.problemi.filter(func(x): return x["categoria"] == "Regole della casa").size(), 5, "le regole della casa sono note del controllo")
	var c := Correttore.new(a, _amb)
	var pronte: Array = c.proponi().filter(func(x): return x["gruppo"] == "casa")
	_p.uguale(pronte.size(), 5, "e correzioni pronte")
	for x in pronte:
		Correttore.applica(a, _amb, x["mosse"])
	_p.uguale([RegoleCasa.mancanze(a, _guarda(a)).size(), a["azioni"][0].get("nascosta", false), a["azioni"][0].get("importante", false), a["mappe"]["m"]["velo"], a["mappe"]["c"].has("uscite_anonime"), a["luoghi"]["archivio"]["aperto"]["condizione"], a["creature"]["s"].has("speciali"), _guarda(a).quanti(0)],
		[0, true, true, true, false, {"ora_tra": ["09:00", "18:00"]}, not gurps, 0], "corrette, non manca piu' niente; l'azione che serve per finire e' importante")
