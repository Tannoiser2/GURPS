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
