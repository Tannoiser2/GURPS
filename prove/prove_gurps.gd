extends RefCounted
## Prove delle regole GURPS (3d6, abilita', combattimento).

var prove: Object

func _init(chi_prova: Object) -> void:
	prove = chi_prova

func uguale(a: Variant, b: Variant, cosa: String) -> void:
	prove.uguale(a, b, cosa)


func esegui() -> void:
	_tiri()
	_personaggio()
	_combattimento()
	_motore()
	_scontro()
	_creazione()
	_tratti()
	_magia()
	_armi()
	# Le altre prove sono del Richiamo (d100).
	Prove.sistema = "d100"


## Il motore con l'ambientazione GURPS: prove, schede, paura, danni.
func _motore() -> void:
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/gurps_4e.json")
	uguale(Prove.sistema, "gurps", "l'ambientazione GURPS cambia il sistema delle prove")
	var inv: Investigatore = Investigatore.crea({"nome": "Ada", "caratteristiche": {"ST": 11, "DX": 12, "IQ": 13, "HT": 10},
		"abilita": {"Ricerca": 15}}, amb)
	uguale([inv.pf_max, inv.pm_max, inv.movimento, inv.schivata(), inv.car("Vol")], [11, 10, 5, 8, 13], "scheda GURPS: PF, PA, Movimento, Schivata, Volonta'")
	uguale([inv.valore("Ricerca"), inv.valore("Furtività"), inv.valore("Medicina"), inv.valore("DX")], [15, 7, 0, 12], "livelli: segnato, predefinito, senza predefinito, attributo")
	var d := Dadi.new(4)
	d.prepara([4, 4, 4])
	var r: Dictionary = Prove.tiro_abilita(d, 15)
	uguale([r["tiro"], r["soglia"], r["riuscito"], r["livello"]], [12, 15, true, Prove.NORMALE], "prova 3d6: 12 su 15")
	d.prepara([2, 2, 3])
	r = Prove.tiro_abilita(d, 15, Prove.ARDUO)
	uguale([r["soglia"], r["riuscito"], r["livello"]], [11, true, Prove.NORMALE], "Arduo in GURPS e' -4")
	d.prepara([3, 2, 2])
	uguale(Prove.tiro_abilita(d, 15)["livello"], Prove.ARDUO, "margine 5 o piu': successo netto")
	d.prepara([6, 6, 5])
	r = Prove.tiro_abilita(d, 15)
	uguale([r["livello"], Prove.forzabile(r), r["fortuna_necessaria"]], [Prove.DISASTRO, false, 0], "17 con 15: fallimento critico, niente tiro forzato ne' Fortuna")
	uguale(snappedf(Prove.probabilita(10), 0.01), 0.5, "probabilita' GURPS")
	d.prepara([3, 3, 3, 6, 6, 6])
	var c: Dictionary = Prove.contrastato(d, 12, 12)
	uguale(c["vincitore"], "a", "confronto rapido")
	# Paura e danni nel motore.
	var av: Dictionary = prove._avventura()
	var p: Partita = Partita.nuova(av, amb, [inv], Dadi.new(9))
	p.scontro_richiesto = ""
	p.dadi.prepara([6, 6, 6, 6, 6, 6])
	p.applica([{"sanita": "1D6/1D20", "chi": "tutti"}], inv)
	var ultimo: Dictionary = p.diario.filter(func(v): return v["tipo"] == "sanita").back()
	uguale([ultimo["testo"].begins_with("Tiro di Paura di Ada: 18 su 9"), int(inv.san)], [true, 0], "il Tiro di Paura al posto della Sanita' (Volonta' 13 al massimo, -4)")
	p.dadi.prepara([5])
	p.applica([{"danno": "1D6", "chi": "tutti"}], inv)
	uguale(inv.pf, 6, "i danni dell'avventura con le regole GURPS")
	p.dadi.prepara([6, 5, 4, 3, 3, 3, 3])
	p.applica([{"danno": "1D6+4", "chi": "tutti"}], inv)
	uguale([inv.pf, inv.stordito, inv.a_terra], [-4, true, true], "ferita grave fallita: stordito e a terra")


func _tiri() -> void:
	uguale([GurpsTiri.livello(4, 3), GurpsTiri.livello(5, 14), GurpsTiri.livello(5, 15), GurpsTiri.livello(6, 16)],
		[GurpsTiri.CRITICO, GurpsTiri.SUCCESSO, GurpsTiri.CRITICO, GurpsTiri.CRITICO], "successi critici: 3-4 sempre, 5 con 15+, 6 con 16+")
	uguale([GurpsTiri.livello(18, 20), GurpsTiri.livello(17, 15), GurpsTiri.livello(17, 16), GurpsTiri.livello(16, 6)],
		[GurpsTiri.DISASTRO, GurpsTiri.DISASTRO, GurpsTiri.FALLIMENTO, GurpsTiri.DISASTRO], "fallimenti critici: 18, 17 con 15 o meno, 10 sopra l'abilita'")
	uguale(GurpsTiri.livello(17, 20), GurpsTiri.FALLIMENTO, "il 17 fallisce sempre")
	uguale(snappedf(GurpsTiri.probabilita(10), 0.001), 0.5, "abilita' 10: una volta su due")
	uguale(snappedf(GurpsTiri.probabilita(3), 0.001), snappedf(4.0 / 216.0, 0.001), "abilita' 3: solo i critici")
	uguale(snappedf(GurpsTiri.probabilita(20), 0.001), snappedf(212.0 / 216.0, 0.001), "abilita' 20: falliscono solo 17 e 18")
	var d := Dadi.new(1)
	d.prepara([3, 4, 5, 6, 6, 6])
	var c: Dictionary = GurpsTiri.confronto(d, 14, 14)
	uguale([c["a"]["margine"], c["b"]["margine"], c["vincitore"]], [2, -4, "a"], "confronto rapido: vince chi riesce")
	d.prepara([2, 3])
	uguale(GurpsTiri.danno(d, "2d+1"), 6, "danno 2d+1")
	d.prepara([1])
	uguale(GurpsTiri.danno(d, "1d-3"), 0, "il danno non va sotto zero")


func _personaggio() -> void:
	var p: GurpsPersonaggio = GurpsPersonaggio.crea({"nome": "Ada", "attributi": {"ST": 12, "DX": 13, "IQ": 11, "HT": 11},
		"abilita": {"Spada larga": 4, "Pronto soccorso": 1, "Medicina": 2}})
	uguale([p.pf_max(), p.volonta(), p.pa_max(), p.velocita(), p.movimento(), p.schivata()], [12, 11, 11, 6.0, 6, 9], "caratteristiche secondarie")
	uguale([p.danno_base("spinta"), p.danno_base("fendente"), p.risolvi_danno("sw+1"), p.risolvi_danno("thr")], ["1d-1", "1d+2", "1d+3", "1d-1"], "danno base con ST 12")
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/gurps_4e.json")
	var ab: Dictionary = amb.abilita_base()
	uguale(p.livello_abilita("Spada larga", ab["Spada larga"]), 14, "DX 13, Media con 4 punti: DX+1")
	uguale(p.livello_abilita("Pronto soccorso", ab["Pronto soccorso"]), 11, "IQ 11, Facile con 1 punto: IQ")
	uguale(p.livello_abilita("Medicina", ab["Medicina"]), 10, "IQ 11, Difficile con 2 punti: IQ-1")
	uguale(p.livello_abilita("Furtività", ab["Furtività"]), 8, "senza punti: predefinito DX-5")
	uguale(p.livello_abilita("Judo", ab["Judo"]), 0, "Judo non ha predefinito")
	uguale([GurpsPersonaggio.relativo("M", 8), GurpsPersonaggio.relativo("M", 12), GurpsPersonaggio.relativo("D", 4)], [2, 3, 0], "punti e livelli")
	uguale(p.punti_attributi(), 20 + 60 + 20 + 10, "costo degli attributi")
	var copia: GurpsPersonaggio = GurpsPersonaggio.da_dizionario(p.in_dizionario())
	uguale([copia.ST, copia.abilita_punti["Spada larga"], copia.pf], [12, 4, 12], "salvataggio del personaggio")


func _combattimento() -> void:
	var a: GurpsPersonaggio = GurpsPersonaggio.crea({"nome": "Ada", "attributi": {"ST": 12, "DX": 13, "IQ": 10, "HT": 11}})
	var b: GurpsPersonaggio = GurpsPersonaggio.crea({"nome": "Bruto", "attributi": {"ST": 10, "DX": 10, "IQ": 10, "HT": 10}, "rd": 1})
	var spada := {"danno": "sw+1", "tipo": "cut"}
	var d := Dadi.new(2)
	# Attacco 10 su 14, schivata (8) fallita con 15, danno 1d+3 = 4+3 = 7; 7-1 RD = 6 x1,5 = 9.
	d.prepara([3, 3, 4, 5, 5, 5, 4, 3, 3, 3])
	var r: Dictionary = GurpsCombattimento.attacca(d, a, 14, spada, b, {"tipo": "schivata"})
	uguale([r["colpito"], r["difeso"], r["danno"], r["ferita"], b.pf], [true, false, 7, 9, 1], "spada che passa la schivata: 6 oltre la RD, x1,5 per il taglio")
	uguale([b.shock, r["eventi"].has("ferita_grave"), b.stordito], [4, true, false], "ferita grave: piu' di meta' dei PF, tiro su HT riuscito")
	# Colpo critico: niente difesa.
	b = GurpsPersonaggio.crea({"nome": "Bruto", "attributi": {"ST": 10, "DX": 10, "IQ": 10, "HT": 10}})
	d.prepara([1, 1, 1, 1, 1])
	r = GurpsCombattimento.attacca(d, a, 14, {"danno": "2d", "tipo": "cr"}, b, {"tipo": "parata", "abilita": 14})
	uguale([r["eventi"].has("colpo_critico"), r["difesa"].is_empty(), r["ferita"]], [true, true, 2], "il colpo critico non si difende")
	# Parata riuscita.
	d.prepara([3, 4, 4, 3, 3, 3])
	r = GurpsCombattimento.attacca(d, a, 14, spada, b, {"tipo": "parata", "abilita": 12})
	uguale([r["difeso"], r["difesa"]["valore"]], [true, 9], "parata: 3 + abilita'/2")
	uguale(GurpsCombattimento.valore_difesa(b, "parata", 12, {"a_distanza": true}), 0, "i proiettili non si parano")
	uguale(GurpsCombattimento.valore_difesa(b, "schivata", 0, {"ritirata": true, "difesa_totale": true}), 8 + 3 + 2, "schivata con ritirata e difesa totale")
	# Sotto zero: tiro per restare coscienti, poi contro la morte.
	var c: GurpsPersonaggio = GurpsPersonaggio.crea({"nome": "Cleo", "attributi": {"ST": 10, "DX": 10, "IQ": 10, "HT": 12}})
	c.pf = 2
	d.prepara([2, 2, 2, 6, 6, 6])
	var ev: Array = GurpsCombattimento.ferisci(d, c, 4)
	uguale([c.pf, c.svenuto, ev.has("ferita_grave")], [-2, false, false], "a -2 PF tiro su HT riuscito: resta in piedi")
	c.pf = -8
	d.prepara([6, 6, 6])
	ev = GurpsCombattimento.ferisci(d, c, 3)
	uguale([c.pf, c.morto, ev.has("morto")], [-11, true, true], "a -1xPF tiro contro la morte fallito")
	c = GurpsPersonaggio.crea({"nome": "Dino", "attributi": {"ST": 10, "DX": 10, "IQ": 10, "HT": 10}})
	d.prepara([3, 3, 3])
	ev = GurpsCombattimento.ferisci(d, c, 60)
	uguale([c.morto, ev.back()], [true, "morto"], "a -5xPF morte certa, anche col tiro su HT riuscito")
	uguale([GurpsCombattimento.penalita_distanza(2), GurpsCombattimento.penalita_distanza(10), GurpsCombattimento.penalita_distanza(100)], [0, -4, -10], "penalita' per la distanza")
	var e: GurpsPersonaggio = GurpsPersonaggio.crea({"attributi": {"DX": 12}})
	uguale(GurpsCombattimento.livello_attacco(14, e, {"manovra": "attacco_totale"}), 18, "attacco totale +4 in mischia")
	uguale(GurpsCombattimento.livello_attacco(14, e, {"manovra": "muovi_e_attacca"}), 9, "muovi e attacca: al massimo 9")


## Uno scontro intero con le regole GURPS.
func _scontro() -> void:
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/gurps_4e.json")
	var av: Dictionary = prove._avventura()
	av["creature"] = {"bruto": {"nome": "Bruto", "caratteristiche": {"ST": 12, "DX": 10, "IQ": 8, "HT": 11},
		"abilita": {"Rissa": 12}, "danno": "thr+1", "tipo_danno": "cr", "abilita_attacco": "Rissa", "rd": 1}}
	av["scontri"] = {"rissa": {"creature": [{"tipo": "bruto", "numero": 1}], "vittoria": [{"fatto": "vinto"}], "sconfitta": [{"fatto": "perso"}]}}
	av["armi"] = {"Coltello": {"nome": "Coltello", "danno": "sw-2", "tipo": "cut", "abilita": "Coltello", "mischia": true}}
	var ada: Investigatore = Investigatore.crea({"nome": "Ada", "caratteristiche": {"ST": 11, "DX": 13, "IQ": 12, "HT": 12},
		"abilita": {"Coltello": 15, "Rissa": 13}, "oggetti": ["Coltello"]}, amb)
	var vinte: int = 0
	var finiti: int = 0
	for seme in range(20):
		var a: Investigatore = Investigatore.crea(ada.in_dizionario(), amb)
		var p: Partita = Partita.nuova(av, amb, [a], Dadi.new(seme))
		p.scontro_richiesto = ""
		var s: Scontro = Scontro.avvia(p, "rissa")
		var mosse: int = 0
		while not s.finito and mosse < 200:
			mosse += 1
			var o: Array = s.opzioni()
			var scelta: Dictionary = o[0]
			for x in o:
				if x.get("arma", "") == "Coltello":
					scelta = x
			s.scegli(scelta)
		if s.esito == "vittoria":
			vinte += 1
		if s.finito:
			finiti += 1
		if seme == 0:
			for v in p.diario.slice(maxi(0, p.diario.size() - 12)):
				print("    ", v["testo"])
	uguale([finiti, vinte > 3, vinte < 17], [20, true, true], "uno scontro GURPS si gioca fino in fondo, ed e' combattuto (Ada vince %d volte su 20)" % vinte)


func _creazione() -> void:
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/gurps_4e.json")
	var c := GurpsCreazione.new(amb)
	c.applica_modello("Soldato")
	c.nome = "Rocco"
	uguale([c.costo_attributi(), c.mancanze()], [20 + 40 + 0 + 20, []], "modello Soldato: attributi a punti, nessuna mancanza")
	c.budget = 50
	uguale(c.mancanze().size(), 1, "oltre il budget non si salva")
	c.budget = 150
	c.cambia_abilita("Coltello", 1)
	uguale([c.abilita_punti["Coltello"], c.livello("Coltello")], [4, 14], "da 2 a 4 punti: Coltello DX+2")
	var s: Dictionary = c.scheda()
	var inv: Investigatore = Investigatore.crea(s, amb)
	uguale([inv.valore("Coltello"), inv.pf_max, inv.punti_abilita["Coltello"]], [14, 13, 4], "la scheda creata funziona nel motore")
	s["punti_liberi"] = 10
	s["pf"] = 5
	var d := GurpsCreazione.new(amb)
	d.carica(s)
	uguale([d.budget, d.restano(), d.abilita_punti["Coltello"]], [c.spesi() + 10, 10 + 150 - c.spesi() - (150 - c.spesi()), 4], "riaperta: il budget comprende i punti guadagnati")
	d.cambia("DX", 1)
	var s2: Dictionary = d.scheda()
	uguale([s2["caratteristiche"]["DX"], s2["pf"]], [13, 5], "dopo la spesa le ferite restano")


## Vantaggi e svantaggi contano in partita.
func _tratti() -> void:
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/gurps_4e.json")
	var base := {"nome": "Ugo", "caratteristiche": {"ST": 11, "DX": 12, "IQ": 11, "HT": 12}, "abilita": {"Osservazione": 12, "Rissa": 12}}
	var liscio: Investigatore = Investigatore.crea(base, amb)
	var forte: Investigatore = Investigatore.crea(base.merged({"tratti": [{"nome": "Sensi Acuti"}, {"nome": "Riflessi da Combattimento"}, {"nome": "Elevata Soglia del Dolore"}]}), amb)
	uguale([liscio.valore("Osservazione"), forte.valore("Osservazione")], [12, 14], "Sensi Acuti aggiunge 2 a Osservazione")
	uguale(forte.valore("Schivare") - liscio.valore("Schivare"), 1, "Riflessi da Combattimento: +1 alla schivata")
	GurpsCombattimento.ferisci(Dadi.new(3), forte, 2)
	uguale(forte.shock, 0, "Elevata Soglia del Dolore: niente shock")
	var copia: Investigatore = Investigatore.da_dizionario(forte.in_dizionario(), amb)
	uguale(copia.valore("Osservazione"), 14, "i tratti restano nel salvataggio")
	_svantaggi(amb, base)
	uguale(liscio.in_dizionario().has("tratti"), false, "una scheda senza tratti non cancella quelli dello schedario")


func _svantaggi(amb: Ambientazione, base: Dictionary) -> void:
	var con := func(nomi: Array) -> Investigatore: return Investigatore.crea(base.merged({"tratti": nomi.map(func(n): return {"nome": n})}), amb)
	uguale(con.call(["Vista Imperfetta Non Correggibile"]).valore("Osservazione"), 6, "Vista Imperfetta: -6 a Osservazione")
	# Fortuna: due nuovi tiri, il migliore; poi un'ora di attesa.
	var av := {"id": "t", "titolo": "t", "ambientazione": "gurps_4e", "inizio": {"luogo": "a", "testo": ""}, "indizi": {}, "finali": [{"id": "f", "testo": ""}],
		"luoghi": {"a": {"nome": "Atrio", "descrizione": "Una stanza.", "uscite": [{"verso": "b"}]}, "b": {"nome": "Cripta", "descrizione": "Un cunicolo buio.", "uscite": [{"verso": "a"}]}},
		"azioni": [{"id": "g", "luogo": "a", "etichetta": "Guarda", "prova": {"abilita": ["Osservazione"]}, "ritentabile": true, "una_volta": false, "esiti": {"successo": [], "fallimento": []}},
			{"id": "s", "luogo": "a", "etichetta": "Scassina la porta", "prova": {"abilita": ["Osservazione"]}, "ritentabile": true, "una_volta": false, "esiti": {"successo": [], "fallimento": []}},
			{"id": "h", "luogo": "b", "etichetta": "Guarda", "prova": {"abilita": ["Osservazione"]}, "ritentabile": true, "una_volta": false, "esiti": {"successo": [], "fallimento": []}}]}
	var p := Partita.nuova(av, amb, [con.call(["Fortuna"])], Dadi.new(1))
	var ugo: Investigatore = p.gruppo[0]
	p.dadi.prepara([5, 5, 5, 6, 6, 5, 3, 3, 3])
	uguale(p.esegui("g", ugo)["in_sospeso"], true, "tiro fallito: la Fortuna puo' intervenire")
	var r: Dictionary = p.fortuna_sospeso()
	uguale([r["tiro"], r["riuscito"], p.in_sospeso, ugo.fortuna_pronta()], [9, true, {}, false], "Fortuna: vale il migliore, poi si aspetta")
	p.dadi.prepara([5, 5, 5])
	uguale(p.esegui("g", ugo)["in_sospeso"], false, "la Fortuna non e' ancora pronta")
	uguale(Partita.da_dizionario(p.in_dizionario(), av, amb).gruppo[0].fortuna_pronta(), false, "l'attesa resta nel salvataggio")
	p.avanza_tempo(60)
	uguale(ugo.fortuna_pronta(), true, "dopo un'ora torna")
	ugo.pf = 1
	p.dadi.prepara([6, 6, 6, 6, 6, 5, 6, 5, 6, 3, 3, 3])
	var eventi: Array = GurpsCombattimento.ferisci(p.dadi, ugo, 13)
	uguale([eventi.has("fortuna"), ugo.morto], [true, false], "la Fortuna salva dalla morte")
	# Fobia: -2 se ci si controlla, -4 se no; un tiro solo per luogo.
	for caso in [[[3, 3, 3], 10], [[6, 6, 6], 8]]:
		var q := Partita.nuova(av, amb, [con.call(["Fobia (Buio)"])], Dadi.new(1))
		q.dadi.prepara(caso[0])
		q.muovi(q.gruppo[0], "b")
		q.dadi.prepara([3, 3, 3])
		uguale(int(q.esegui("h", q.gruppo[0])["prova"]["soglia"]), caso[1], "Fobia del buio nella cripta: %d" % caso[1])
	var o := Partita.nuova(av, amb, [con.call(["Onestà"])], Dadi.new(1))
	o.dadi.prepara([6, 6, 6, 3, 3, 3])
	uguale(int(o.esegui("s", o.gruppo[0])["prova"]["soglia"]), 10, "Onesta': la coscienza frena chi scassina")
	o.dadi.prepara([3, 3, 3])
	uguale(int(o.esegui("g", o.gruppo[0])["prova"]["soglia"]), 12, "ma non chi guarda")
	# Le cure della storia rimettono in piedi, non resuscitano.
	var guarito: Investigatore = o.gruppo[0]
	guarito.pf = -3
	guarito.svenuto = true
	o.applica([{"pf": 6}], guarito)
	uguale([guarito.pf, guarito.svenuto], [3, false], "effetto pf: guarisce e fa rinvenire")
	guarito.morto = true
	o.applica([{"pf": 6}], guarito)
	uguale(guarito.pf, 3, "chi e' morto resta morto")
	# Riluttante a uccidere: esita con le persone, non coi mostri.
	var mite: Investigatore = con.call(["Pacifismo (Riluttante a Uccidere)"])
	var uomo: Investigatore = con.call([])
	uomo.set_meta("persona", true)
	uguale([Combattimento._magie_attacco(mite, uomo), Combattimento._magie_attacco(mite, con.call([]))], [-4, 0], "-4 contro le persone")


func _armi() -> void:
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/gurps_4e.json")
	for v in amb.dati["catalogo_armi"]:
		uguale(amb.abilita_base().has(v["arma"]["abilita"]), true, "abilita' di %s" % v["arma"]["nome"])
		if not v.get("generica", false):
			uguale(amb.arma_per_nome(v["arma"]["nome"]).get("danno", ""), v["arma"]["danno"], "%s trova la sua arma" % v["arma"]["nome"])
	uguale([amb.arma_per_nome("Fascia elastica"), amb.arma_per_nome("Coltello da caccia")["abilita"]], [{}, "Coltello"], "oggetti e armi non si confondono")
	var c := GurpsCreazione.new(amb)
	c.applica_modello("Mago")
	uguale(c.armi(), ["Bastone"], "il mago parte col bastone")
	for n in ["Mitra 9mm", "Pugnale", "Balestra", "Ascia"]:
		c.scambia_arma(n)
	uguale(c.armi().size(), 4, "al massimo quattro armi")
	uguale([4, 5, 9, 13, 17, 25].map(func(n): return Combattimento.bonus_raffica(n)), [0, 1, 2, 3, 4, 5], "bonus di raffica")
	# Una raffica: consuma 13 colpi, poi quelli che restano; piu' colpi a segno insieme.
	var av := {"id": "r", "titolo": "r", "ambientazione": "gurps_4e", "inizio": {"luogo": "a", "testo": ""}, "luoghi": {"a": {"nome": "A", "descrizione": "", "uscite": []}}, "azioni": [], "indizi": {}, "finali": [{"id": "f", "testo": ""}],
		"creature": {"bruto": {"nome": "Bruto", "caratteristiche": {"ST": 60, "DX": 8, "IQ": 9, "HT": 14}, "pf_max": 400, "abilita": {"Rissa": 5}, "abilita_attacco": "Rissa", "danno": "thr-9", "tipo_danno": "cr", "risposta": "schivata"}},
		"scontri": {"s": {"creature": [{"tipo": "bruto", "numero": 1}], "vittoria": [], "sconfitta": []}}}
	var piu_colpi: bool = false
	for seme in range(20):
		var q := _partita_magia(av, amb, [{"nome": "Ada", "caratteristiche": {"ST": 11, "DX": 12, "IQ": 10, "HT": 12}, "abilita": {"Armi da fuoco (Mitra)": 15}, "oggetti": ["Mitra 9mm"]}], Dadi.new(seme))
		var s: Scontro = Scontro.avvia(q, "s")
		var rimasti: Array = [30]
		var passi: int = 0
		while not s.finito and passi < 30 and rimasti[-1] >= 3:
			passi += 1
			var opz: Array = s.opzioni()
			var raffica: Array = opz.filter(func(o): return o.get("azione", "") == "raffica")
			s.scegli(raffica[0] if not raffica.is_empty() else opz[0])
			if not raffica.is_empty():
				rimasti.append(s.colpi_rimasti(q.gruppo[0], "Mitra 9mm"))
		if seme == 0:
			uguale(rimasti, [30, 17, 4, 0], "colpi consumati dalle raffiche")
			var ada: Investigatore = q.gruppo[0]
			uguale(s._armi_da_ricaricare(ada), ["Mitra 9mm"], "a secco si puo' ricaricare")
			s._ricarica(ada, "Mitra 9mm")
			uguale([s.colpi_rimasti(ada, "Mitra 9mm"), s.riserva(ada, "Mitra 9mm")], [30, 90], "un caricatore dalla scorta")
			q.munizioni["Ada|Mitra 9mm"] = 10
			s._chiudi("vittoria")
			uguale([s.colpi_rimasti(ada, "Mitra 9mm"), s.riserva(ada, "Mitra 9mm")], [30, 70], "finito lo scontro si ricarica")
			q.avanza_tempo(1440)
			uguale(s.riserva(ada, "Mitra 9mm"), 120, "il giorno dopo la scorta e' piena")
		for v in q.diario:
			for n in range(2, 14):
				piu_colpi = piu_colpi or str(v).contains("%d a segno" % n)
	uguale(piu_colpi, true, "una raffica puo' mettere a segno piu' colpi")


func _partita_magia(av: Dictionary, amb: Ambientazione, schede: Array, dadi: Dadi) -> Partita:
	return Partita.nuova(av, amb, schede.map(func(d): return Investigatore.crea(d, amb)), dadi)


func _magia() -> void:
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/gurps_4e.json")
	var grimorio: Dictionary = amb.dati["grimorio"]
	uguale(grimorio.size(), 42, "42 incantesimi nel grimorio")
	# Creazione: talento e prerequisiti.
	var c := GurpsCreazione.new(amb)
	c.cambia_abilita("Accendi fuoco", 1)
	uguale(c.abilita_punti.has("Accendi fuoco"), false, "senza Talento Magico non si imparano incantesimi")
	c.applica_modello("Mago")
	uguale(c.restano() >= 0, true, "il modello Mago sta nei 150 punti (%d)" % c.spesi())
	uguale(c.livello("Palla di fuoco"), 15, "IQ 13, Talento 2, 4 punti: livello 15")
	for n in c.abilita_punti:
		if grimorio.has(n):
			uguale(c.manca_per(n), "", "Mago: prerequisiti di %s" % n)
	c.scambia_tratto("Talento Magico 3")
	uguale(c.vantaggi.filter(func(v): return str(v).begins_with("Talento Magico")), ["Talento Magico 3"], "un solo Talento Magico")
	c.scambia_tratto("Talento Magico 3")
	uguale(c.abilita_punti.keys().any(func(k): return grimorio.has(k)), false, "senza talento gli incantesimi se ne vanno")
	c.applica_modello("Mago")
	c.nome = "Iside"
	c.cambia_abilita("Accendi fuoco", -1)
	uguale(c.abilita_punti.has("Palla di fuoco"), false, "togliere il prerequisito toglie anche chi ne dipende")
	c.applica_modello("Mago")
	var riaperta := GurpsCreazione.new(amb)
	riaperta.carica(Investigatore.crea(c.scheda(), amb).in_dizionario())
	uguale([riaperta.spesi(), riaperta.livello("Palla di fuoco")], [c.spesi(), 15], "la scheda del mago si riapre intera")
	# Regole del lancio.
	uguale([GurpsMagia.costo(14, 3), GurpsMagia.costo(15, 3), GurpsMagia.costo(20, 3)], [3, 2, 1], "livello alto, meno energia")
	uguale(GurpsMagia.formula_danno({"per_energia": "1d-1"}, 3), "3d-3", "danno per energia")
	uguale(GurpsMagia.formula_danno({"per_energia": "1d", "per": 2}, 6), "3d", "esplosiva: un dado ogni 2 punti")
	var mago: Investigatore = Investigatore.crea(c.scheda(), amb)
	uguale(GurpsMagia.energie(mago, grimorio["Palla di fuoco"], "Palla di fuoco"), [1, 2], "proiettili: energia fino al Talento")
	uguale(GurpsMagia.energie(mago, grimorio["Guarigione minore"], "Guarigione minore"), [1, 2, 3], "guarigione da 1 a 3")
	mago.pm = 1
	mago.pf = 2
	uguale(GurpsMagia.puo_lanciare(mago, grimorio["Sonno"], "Sonno"), false, "senza forze non si lancia")
	var ferito: Investigatore = Investigatore.crea({"nome": "Bea", "pf": 4}, amb)
	uguale(GurpsMagia.cura(ferito, "Guarigione minore", {"pf": 1}, 3, 0), 3, "3 di energia, 3 PF")
	uguale([GurpsMagia.malus_cura(ferito, "Guarigione minore", 0), GurpsMagia.malus_cura(ferito, "Guarigione minore", 1)], [-3, 0], "la seconda cura del giorno e' piu' difficile")
	# Nel gioco: fuori dagli scontri e dentro, con ogni incantesimo.
	var avventura := {"id": "m", "titolo": "m", "ambientazione": "gurps_4e", "inizio": {"luogo": "a", "testo": ""}, "luoghi": {"a": {"nome": "A", "descrizione": "", "uscite": []}},
		"azioni": [{"id": "guarda", "luogo": "a", "etichetta": "Guarda", "prova": {"abilita": ["Osservazione"]}, "ritentabile": true, "una_volta": false, "esiti": {"successo": [], "fallimento": []}}],
		"indizi": {}, "finali": [{"id": "f", "testo": ""}],
		"creature": {"bruto": {"nome": "Bruto", "caratteristiche": {"ST": 12, "DX": 11, "IQ": 9, "HT": 11}, "abilita": {"Rissa": 12}, "abilita_attacco": "Rissa", "danno": "thr+1", "tipo_danno": "cr", "risposta": "schivata"},
			"stregone": {"nome": "Stregone", "caratteristiche": {"ST": 10, "DX": 11, "IQ": 13, "HT": 11}, "pa_max": 40, "abilita": {"Rissa": 10, "Palla di fuoco": 14, "Scudo magico": 14, "Paura": 14, "Attacco innato (Proiettile)": 13},
				"incantesimi": ["Palla di fuoco", "Scudo magico", "Paura"], "probabilita_incantesimo": 1.0, "danno": "thr", "tipo_danno": "cr", "risposta": "schivata"}},
		"scontri": {"s": {"creature": [{"tipo": "bruto", "numero": 2}], "vittoria": [], "sconfitta": []}, "w": {"creature": [{"tipo": "stregone", "numero": 1}], "vittoria": [], "sconfitta": []}}}
	var tutti: Dictionary = {}
	for n in grimorio:
		tutti[n] = 16
	var scheda: Dictionary = {"nome": "Iside", "caratteristiche": {"ST": 10, "DX": 12, "IQ": 14, "HT": 12}, "pa_max": 60, "abilita": tutti.merged({"Attacco innato (Proiettile)": 14, "Osservazione": 10}),
		"incantesimi": grimorio.keys(), "tratti": [{"nome": "Talento Magico 3"}]}
	var p := _partita_magia(avventura, amb, [scheda, {"nome": "Bea", "caratteristiche": {"ST": 11, "DX": 11, "IQ": 10, "HT": 12}, "abilita": {"Rissa": 12}}], Dadi.new(5))
	var iside: Investigatore = p.gruppo[0]
	p.gruppo[1].pf = 5
	var ids: Array = p.azioni_di_magia(iside).map(func(a): return a["id"])
	uguale([ids.has("_inc_Luce"), ids.has("_inc_Guarigione minore_Bea"), ids.has("_inc_Guarigione minore_Iside"), ids.has("_inc_Palla di fuoco")], [true, true, false, false], "fuori: luce e cure a chi e' ferito, niente palle di fuoco")
	for i in range(12):
		if p.gruppo[1].pf < p.gruppo[1].pf_max:
			p.applica([{"lancia": "Guarigione maggiore", "su": "Bea", "energia": 1}], iside)
	uguale(p.gruppo[1].pf > 5, true, "Bea guarisce")
	for i in range(10):
		if not iside.has_meta("magia_utile"):
			p.applica([{"lancia": "Luce"}], iside)
	uguale(iside.has_meta("magia_utile"), true, "Luce prepara un aiuto")
	var r: Dictionary = p.esegui("guarda", iside)
	uguale([int(r["prova"]["soglia"]), iside.has_meta("magia_utile")], [12, false], "Luce: +2 a Osservazione, una volta")
	iside.pm = 10
	p.avanza_tempo(30)
	uguale(iside.pm, 13, "un PA ogni 10 minuti")
	avventura["mana"] = "nullo"
	uguale(p.azioni_di_magia(iside).size(), 0, "dove non c'e' mana non si lancia")
	avventura.erase("mana")
	# Tutti gli incantesimi da scontro, con tanti dadi diversi: niente errori, tutti provati.
	var lanciati: Dictionary = {}
	for seme in range(60):
		var q := _partita_magia(avventura, amb, [scheda, {"nome": "Bea", "caratteristiche": {"ST": 11, "DX": 11, "IQ": 10, "HT": 12}, "pf": 6, "abilita": {"Rissa": 12}}], Dadi.new(seme))
		var s: Scontro = Scontro.avvia(q, "s")
		if seme % 2 == 0:
			s.creature[0].svenuto = true
			q.gruppo[1].stordito = true
			s.veleno["Bea"] = 3
		var passi: int = 0
		while not s.finito and passi < 60:
			passi += 1
			var opz: Array = s.opzioni()
			var magie: Array = opz.filter(func(o): return o.get("azione", "") == "incantesimo")
			var nuove: Array = magie.filter(func(o): return not lanciati.has(o["incantesimo"]))
			var scelta: Dictionary = nuove[0] if not nuove.is_empty() else (magie[(seme * 7 + passi) % magie.size()] if not magie.is_empty() else opz[0])
			if scelta.get("azione", "") == "incantesimo":
				lanciati[scelta["incantesimo"]] = true
			s.scegli(scelta)
		uguale(q.gruppo[0].magie, {}, "finito lo scontro la magia svanisce") if s.finito and seme == 1 else null
	var da_scontro: Array = grimorio.keys().filter(func(n): return grimorio[n]["combattimento"])
	uguale(da_scontro.filter(func(n): return not lanciati.has(n)), [], "ogni incantesimo da scontro si lancia")
	# Uno stregone nemico lancia davvero.
	var colpi: int = 0
	for seme in range(20):
		var q := _partita_magia(avventura, amb, [{"nome": "Bea", "caratteristiche": {"ST": 11, "DX": 11, "IQ": 10, "HT": 12}, "abilita": {"Rissa": 12}}], Dadi.new(100 + seme))
		var s: Scontro = Scontro.avvia(q, "w")
		var passi: int = 0
		while not s.finito and passi < 40:
			passi += 1
			s.scegli(s.opzioni()[0])
		for v in q.diario:
			colpi += 1 if str(v.get("testo", "")).begins_with("Stregone lancia") else 0
	uguale(colpi > 20, true, "lo stregone lancia incantesimi (%d)" % colpi)
	# Il mago del modello contro due bruti, giocato con buon senso.
	var vinte: int = 0
	var senza: int = 0
	for seme in range(200):
		for con_magia in [true, false]:
			var q := _partita_magia(avventura, amb, [c.scheda()], Dadi.new(500 + seme))
			var s: Scontro = Scontro.avvia(q, "s")
			var passi: int = 0
			while not s.finito and passi < 120:
				passi += 1
				var opz: Array = s.opzioni()
				var scelta: Dictionary = opz[0]
				if con_magia:
					for nome in ["Palla di fuoco", "Sonno"]:
						for o in opz:
							if o.get("incantesimo", "") == nome:
								scelta = o
				s.scegli(scelta)
			if s.esito == "vittoria":
				if con_magia: vinte += 1
				else: senza += 1
	print("Mago solo contro due bruti: con la magia vince %d su 200, a pugni %d" % [vinte, senza])
	uguale(vinte > senza, true, "la magia serve")

