extends SceneTree
## Prove automatiche del motore. Si lanciano con:
##   godot --headless --path . -s prove/esegui_prove.gd

var _fatte: int = 0
var _fallite: int = 0
var _amb: Ambientazione


func _init() -> void:
	_amb = Ambientazione.carica("res://ambientazioni/cthulhu_7e.json")
	_prove_dadi()
	_prove_gradi()
	_prove_forzato_e_fortuna()
	_prove_contrastato()
	_prove_scheda()
	_prove_sanita()
	_prove_mischia()
	_prove_fuoco_e_ferite()
	_prove_armatura()
	_prove_partita()
	_prove_controllo()
	_prove_scontro()
	_prove_branco()
	_prove_pacchetto()
	_prove_testo_libero()
	_prove_corazza_logora()
	_prove_creazione()
	_prove_follia_e_cure()
	_prove_magia_e_scontri_misti()
	_prove_inseguimento()
	_prove_documenti()
	_prove_sviluppo()
	_prove_nebbia()
	_prove_schedario()
	_prove_riassunto()
	_prove_calendario_e_campagna()
	_prove_personaggi()
	_prove_sorteggi()
	_prove_indagine_libera()
	_prove_nessuno_agisce()
	_prove_stanze()
	load("res://prove/prove_gurps.gd").new(self).esegui()
	load("res://prove/prove_verificatore.gd").new(self).esegui()
	_amb = Ambientazione.carica("res://ambientazioni/cthulhu_7e.json")
	_prove_equipaggiamento()
	_prove_bestiario()
	_prove_incantesimi_in_scontro()
	_prove_effetti_tenebre()
	_prove_tempo_e_orari()
	_prove_tiri_nascosti()
	_prove_scena_privata()
	_prove_sonno()
	_prove_scene()
	_prove_mente()
	_prove_scontro_extra()
	_prove_inseguimento_auto()
	uguale(BibliotecaVista.testo_aggiornamento({"modificato": "2026-12-04 12:03"}), "Aggiornato il 4 dicembre 2026 alle 12:03", "data di aggiornamento del modulo")
	uguale(BibliotecaVista.testo_aggiornamento({"modificato": "2026-03-01"}), "Aggiornato il 1 marzo 2026", "data senza ora")
	uguale(BibliotecaVista.testo_aggiornamento({}), "", "modulo senza data")
	print("\nProve eseguite: %d, fallite: %d" % [_fatte, _fallite])
	quit(1 if _fallite > 0 else 0)


func uguale(ottenuto: Variant, atteso: Variant, cosa: String) -> void:
	_fatte += 1
	if ottenuto != atteso:
		_fallite += 1
		print("FALLITA  %s: atteso %s, ottenuto %s" % [cosa, str(atteso), str(ottenuto)])


func _inv(extra: Dictionary = {}) -> Investigatore:
	var dati := {
		"nome": "Prova",
		"caratteristiche": {"FOR": 60, "COS": 50, "TAG": 70, "DES": 60, "FAS": 50, "INT": 70, "POT": 60, "IST": 80},
		"abilita": {"Combattere (Rissa)": 50, "Schivare": 40, "Armi da Fuoco (Pistola)": 60, "Primo Soccorso": 40},
		"fortuna": 55,
	}
	dati.merge(extra, true)
	return Investigatore.crea(dati, _amb)


func _prove_dadi() -> void:
	var d := Dadi.new(1)
	d.prepara([4, 2])
	uguale(d.d100()["valore"], 24, "d100 unita 4 decine 2")
	d.prepara([10, 10])
	uguale(d.d100()["valore"], 100, "d100 doppio zero vale 100")
	d.prepara([4, 4, 2])
	uguale(d.d100(1, 0)["valore"], 24, "dado bonus sceglie il piu' basso")
	d.prepara([2, 10, 2])
	uguale(d.d100(0, 1)["valore"], 22, "dado penalita' sceglie il piu' alto (02 e 22)")
	d.prepara([5, 3])
	uguale(d.d100(1, 1)["valore"], 35, "bonus e penalita' si annullano")
	d.prepara([10, 10, 3])
	uguale(d.d100(0, 1)["valore"], 100, "penalita' con 00 e 30: vale 100")
	d.prepara([3, 2])
	uguale(d.tira("1D6+1D4")["totale"], 5, "formula 1D6+1D4")
	d.prepara([3, 4])
	uguale(d.tira("2D6+4")["totale"], 11, "formula 2D6+4")
	uguale(d.tira("-1")["totale"], -1, "formula negativa")
	uguale(Dadi.massimo("1D6+1D4"), 10, "massimo 1D6+1D4")
	uguale(Dadi.massimo("2D6+4"), 16, "massimo 2D6+4")
	uguale(Dadi.massimo("0"), 0, "massimo di zero")
	var libero := Dadi.new(7)
	var fuori: int = 0
	for i in range(2000):
		var v: int = libero.d100(i % 3, (i / 3) % 3)["valore"]
		if v < 1 or v > 100:
			fuori += 1
	uguale(fuori, 0, "d100 sempre tra 1 e 100")
	uguale(d.coda_vuota(), true, "_prove_dadi: tutti i dadi preparati sono stati usati")


func _prove_gradi() -> void:
	uguale(Prove.livello(50, 50), Prove.NORMALE, "pari al valore riesce")
	uguale(Prove.livello(51, 50), Prove.FALLIMENTO, "sopra il valore fallisce")
	uguale(Prove.livello(25, 50), Prove.ARDUO, "meta' e' Arduo")
	uguale(Prove.livello(26, 50), Prove.NORMALE, "sopra la meta' e' Normale")
	uguale(Prove.livello(10, 50), Prove.ESTREMO, "un quinto e' Estremo")
	uguale(Prove.livello(11, 50), Prove.ARDUO, "sopra il quinto e' Arduo")
	uguale(Prove.livello(1, 5), Prove.CRITICO, "01 e' critico")
	uguale(Prove.livello(100, 99), Prove.DISASTRO, "100 e' sempre disastro")
	uguale(Prove.livello(96, 40), Prove.DISASTRO, "96 con valore sotto 50 e' disastro")
	uguale(Prove.livello(96, 60), Prove.FALLIMENTO, "96 con valore 60 e' fallimento")
	uguale(Prove.livello(96, 60, Prove.ARDUO), Prove.DISASTRO, "96 con soglia Ardua 30 e' disastro")
	uguale(Prove.livello(97, 99), Prove.NORMALE, "97 su 99 riesce")
	uguale(Prove.soglia(75, Prove.ARDUO), 37, "meta' arrotondata per difetto")
	uguale(Prove.soglia(74, Prove.ESTREMO), 14, "quinto arrotondato per difetto")
	var d := Dadi.new(1)
	d.prepara([10, 3])
	var r: Dictionary = Prove.tiro_abilita(d, 60, Prove.ARDUO)
	uguale(r["riuscito"], true, "30 su soglia Ardua 30 riesce")
	d.prepara([1, 3])
	r = Prove.tiro_abilita(d, 60, Prove.ARDUO)
	uguale(r["riuscito"], false, "31 su soglia Ardua 30 fallisce")
	uguale(r["fortuna_necessaria"], 1, "serve 1 punto Fortuna")
	uguale(d.coda_vuota(), true, "_prove_gradi: tutti i dadi preparati sono stati usati")


func _prove_forzato_e_fortuna() -> void:
	var d := Dadi.new(1)
	var inv: Investigatore = _inv()
	d.prepara([5, 6])
	var r: Dictionary = Prove.tiro_abilita(d, 50)
	uguale(r["tiro"], 65, "tiro 65")
	uguale(r["fortuna_necessaria"], 15, "servono 15 punti Fortuna")
	uguale(Prove.forzabile(r), true, "un fallimento si puo' forzare")
	uguale(Prove.spendi_fortuna(r, inv), true, "spesa Fortuna accettata")
	uguale(inv.fortuna, 40, "Fortuna scesa a 40")
	uguale(r["riuscito"], true, "il tiro ora riesce")
	uguale(Prove.forzabile(r), false, "dopo la Fortuna non si forza")
	d.prepara([5, 6, 10, 2])
	r = Prove.tiro_abilita(d, 50)
	var f: Dictionary = Prove.forza(d, r)
	uguale(f["forzato"], true, "tiro forzato segnato")
	uguale(f["riuscito"], true, "tiro forzato riuscito con 20")
	uguale(Prove.spendi_fortuna(f, inv), false, "niente Fortuna su tiro forzato")
	d.prepara([5, 6, 5, 9])
	r = Prove.tiro_abilita(d, 50)
	f = Prove.forza(d, r)
	uguale(f["conseguenze"], true, "tiro forzato fallito: conseguenze")
	uguale(Prove.forzabile(f), false, "non si forza due volte")
	d.prepara([8, 9])
	r = Prove.tiro_abilita(d, 40)
	uguale(r["livello"], Prove.DISASTRO, "98 su 40 e' disastro")
	uguale(Prove.spendi_fortuna(r, inv), false, "la Fortuna non compra un disastro")
	var povero: Investigatore = _inv({"fortuna": 3})
	d.prepara([5, 6])
	r = Prove.tiro_abilita(d, 50)
	uguale(Prove.spendi_fortuna(r, povero), false, "Fortuna insufficiente")
	uguale(povero.fortuna, 3, "Fortuna intatta")
	var a: Investigatore = _inv({"nome": "A", "fortuna": 70})
	var b: Investigatore = _inv({"nome": "B", "fortuna": 30})
	d.prepara([5, 3])
	var g: Dictionary = Prove.tiro_fortuna_gruppo(d, [a, b])
	uguale(g["chi"], "B", "Fortuna di gruppo: tira chi ne ha meno")
	uguale(g["riuscito"], false, "35 su 30 fallisce")
	uguale(Prove.forzabile(g), false, "il tiro Fortuna non si forza")
	uguale(d.coda_vuota(), true, "_prove_forzato_e_fortuna: tutti i dadi preparati sono stati usati")


func _prove_contrastato() -> void:
	var d := Dadi.new(1)
	d.prepara([10, 2, 10, 4])
	var c: Dictionary = Prove.contrastato(d, 50, 50)
	uguale(c["vincitore"], "a", "Arduo batte Normale")
	d.prepara([10, 4, 10, 4])
	c = Prove.contrastato(d, 50, 60)
	uguale(c["vincitore"], "b", "a parita' di grado vince il valore piu' alto")
	d.prepara([10, 4, 10, 4, 10, 5, 10, 3])
	c = Prove.contrastato(d, 50, 50)
	uguale(c["vincitore"], "b", "parita' totale: spareggio al piu' basso")
	d.prepara([10, 9, 10, 10])
	c = Prove.contrastato(d, 50, 70)
	uguale(c["vincitore"], "b", "due fallimenti: vince il valore piu' alto")
	uguale(d.coda_vuota(), true, "_prove_contrastato: tutti i dadi preparati sono stati usati")


func _prove_scheda() -> void:
	var inv: Investigatore = _inv()
	uguale(inv.pf_max, 12, "PF = (COS + TAG) / 10")
	uguale(inv.pm_max, 12, "PM = POT / 5")
	uguale(inv.san, 60, "Sanita' = POT")
	uguale(inv.bonus_danno, "1D4", "FOR + TAG 130: bonus danno 1D4")
	uguale(inv.struttura, 1, "FOR + TAG 130: Struttura 1")
	uguale(Investigatore.bonus_danno_e_struttura(64)["bonus_danno"], "-2", "tabella: 64")
	uguale(Investigatore.bonus_danno_e_struttura(84)["struttura"], -1, "tabella: 84")
	uguale(Investigatore.bonus_danno_e_struttura(124)["bonus_danno"], "0", "tabella: 124")
	uguale(Investigatore.bonus_danno_e_struttura(165)["bonus_danno"], "1D6", "tabella: 165")
	uguale(Investigatore.bonus_danno_e_struttura(205)["bonus_danno"], "2D6", "tabella: 205")
	uguale(inv.valore("Individuare"), 25, "abilita' non segnata: valore base")
	uguale(inv.valore("Lingua Madre"), 80, "Lingua Madre = IST")
	uguale(inv.valore("Schivare"), 40, "abilita' segnata sulla scheda")
	uguale(_inv({"abilita": {}}).valore("Schivare"), 30, "Schivare base = meta' DES")
	uguale(inv.valore("FOR"), 60, "una caratteristica si usa come abilita'")
	uguale(inv.meta("Combattere (Rissa)"), 25, "meta'")
	uguale(inv.quinto("Combattere (Rissa)"), 10, "quinto")
	inv.pf = 5
	inv.ferita_grave = true
	var copia: Investigatore = Investigatore.da_dizionario(inv.in_dizionario(), _amb)
	uguale(copia.pf, 5, "salvataggio: PF")
	uguale(copia.ferita_grave, true, "salvataggio: Ferita Grave")
	uguale(copia.valore("Schivare"), 40, "salvataggio: abilita'")


func _prove_sanita() -> void:
	var d := Dadi.new(1)
	var inv: Investigatore = _inv()
	d.prepara([4, 3])
	var s: Dictionary = Sanita.tiro(d, inv, "1/1D4+1", _amb)
	uguale(s["riuscito"], true, "34 su 60 riesce")
	uguale(s["perdita"], 1, "perdita minima 1")
	uguale(inv.san, 59, "Sanita' a 59")
	uguale(s["azione_involontaria"], false, "nessuna perdita di controllo")
	d.prepara([5, 8, 3])
	s = Sanita.tiro(d, inv, "1/1D4+1", _amb)
	uguale(s["riuscito"], false, "85 su 59 fallisce")
	uguale(s["perdita"], 4, "perdita 1D4+1 = 4")
	uguale(s["trauma"], false, "4 punti: nessun trauma")
	uguale(s["azione_involontaria"], true, "tiro fallito: azione involontaria")
	inv = _inv()
	d.prepara([5, 8, 6, 10, 5, 7, 3])
	s = Sanita.tiro(d, inv, "0/1D6", _amb)
	uguale(s["perdita"], 6, "perdita 6")
	uguale(s["trauma"], true, "5 o piu' punti: trauma")
	uguale(s["follia_temporanea"], true, "tiro INT riuscito: follia temporanea")
	uguale(s["episodio"]["numero"], 7, "episodio 7")
	uguale(s["episodio"]["nome"], "Fuga in preda al panico", "nome dell'episodio")
	uguale(s["episodio"]["round"], 3, "durata 3 round")
	inv = _inv()
	d.prepara([5, 8, 6, 5, 9])
	s = Sanita.tiro(d, inv, "0/1D6", _amb)
	uguale(s["follia_temporanea"], false, "tiro INT fallito: resta lucido")
	inv = _inv()
	d.prepara([10, 10])
	s = Sanita.tiro(d, inv, "1/1D10", _amb)
	uguale(s["perdita"], 10, "disastro: perdita massima")
	inv = _inv()
	d.prepara([5, 8, 4, 5, 8, 4, 5, 8, 4])
	Sanita.tiro(d, inv, "0/1D4", _amb)
	Sanita.tiro(d, inv, "0/1D4", _amb)
	uguale(inv.follia_indefinita, false, "8 punti su 60: non ancora un quinto")
	s = Sanita.tiro(d, inv, "0/1D4", _amb)
	uguale(inv.follia_indefinita, true, "12 punti su 60: un quinto, follia indefinita")
	inv = _inv()
	inv.san = 3
	d.prepara([5, 8, 6])
	s = Sanita.tiro(d, inv, "0/1D6", _amb)
	uguale(inv.san, 0, "la Sanita' non scende sotto zero")
	uguale(s["follia_permanente"], true, "Sanita' a zero: follia permanente")
	uguale(d.coda_vuota(), true, "_prove_sanita: tutti i dadi preparati sono stati usati")


func _prove_mischia() -> void:
	var d := Dadi.new(1)
	var randello: Dictionary = _amb.arma("randello_piccolo")
	var coltello: Dictionary = _amb.arma("coltello_piccolo")
	var a: Investigatore = _inv({"nome": "A"})
	var b: Investigatore = _inv({"nome": "B"})
	# Esempio del manuale: attacco Estremo contro schivata Ardua, randello + 1D4 = 10.
	d.prepara([3, 10, 10, 2])
	var e: Dictionary = Combattimento.attacco_mischia(d, a, b, randello, Combattimento.SCHIVATA)
	uguale(e["esito"], "colpito", "Estremo batte schivata Ardua")
	uguale(e["danno"], 10, "danno estremo contundente: 6 + 4")
	uguale(b.pf, 2, "PF del difensore a 2")
	uguale(b.ferita_grave, true, "10 danni su 12 PF: Ferita Grave")
	b = _inv({"nome": "B"})
	d.prepara([10, 4, 10, 3])
	e = Combattimento.attacco_mischia(d, a, b, randello, Combattimento.SCHIVATA)
	uguale(e["esito"], "evitato", "schivata a pari grado: evitato")
	uguale(b.risposte_round, 1, "risposta contata nel round")
	d.prepara([10, 4, 10, 10, 3, 3, 2])
	e = Combattimento.attacco_mischia(d, a, b, randello, Combattimento.CONTRATTACCO)
	uguale(e["svantaggio_numerico"], true, "secondo attacco nel round: dado bonus")
	uguale(e["esito"], "colpito", "contrattacco a pari grado: vince l'attaccante")
	uguale(e["danno"], 5, "danno normale 3 + 2")
	a = _inv({"nome": "A"})
	b = _inv({"nome": "B"})
	d.prepara([10, 4, 10, 2, 2, 3])
	e = Combattimento.attacco_mischia(d, a, b, randello, Combattimento.CONTRATTACCO)
	uguale(e["esito"], "contrattacco", "contrattacco di grado superiore riesce")
	uguale(e["danno_al_attaccante"], 5, "danno del contrattacco 2 + 3")
	uguale(a.pf, 7, "PF dell'attaccante a 7")
	a = _inv({"nome": "A"})
	b = _inv({"nome": "B"})
	d.prepara([10, 9, 10, 9])
	e = Combattimento.attacco_mischia(d, a, b, randello, Combattimento.SCHIVATA)
	uguale(e["esito"], "mancato", "attacco fallito: mancato")
	# Coltello con successo Estremo: 4 + 4 + 1D4.
	b = _inv({"nome": "B", "caratteristiche": {"FOR": 60, "COS": 90, "TAG": 90, "DES": 60, "FAS": 50, "INT": 70, "POT": 60, "IST": 80}})
	d.prepara([3, 10, 10, 9, 3])
	e = Combattimento.attacco_mischia(d, a, b, coltello, Combattimento.SCHIVATA)
	uguale(e["danno"], 11, "danno estremo che trafigge: 4 + 4 + 1D4")
	# Manovra: esempio del manuale, Struttura 0 contro 1, dadi 02 e 22 con penalita'.
	var debole: Investigatore = _inv({"nome": "Carlo", "struttura": 0})
	var ghoul: Investigatore = _inv({"nome": "Ghoul", "struttura": 1})
	d.prepara([2, 10, 2, 10, 4])
	var m: Dictionary = Combattimento.manovra(d, debole, ghoul, Combattimento.CONTRATTACCO)
	uguale(m["penalita"], 1, "un punto di Struttura: un dado penalita'")
	uguale(m["attacco"]["tiro"], 22, "con penalita' vale il 22")
	uguale(m["riuscita"], true, "Arduo batte Normale: manovra riuscita")
	var gigante: Investigatore = _inv({"nome": "Gigante", "struttura": 3})
	m = Combattimento.manovra(d, debole, gigante)
	uguale(m["esito"], "inefficace", "tre punti di Struttura: manovra inefficace")
	var o: Array = Combattimento.ordine([{"chi": _inv({"nome": "Lento", "caratteristiche": {"DES": 45}})}, {"chi": _inv({"nome": "Armato", "caratteristiche": {"DES": 50}}), "arma_pronta": true}, {"chi": _inv({"nome": "Svelto", "caratteristiche": {"DES": 80}})}])
	uguale(o[0]["chi"].nome, "Armato", "arma da fuoco pronta: DES + 50")
	uguale(o[2]["chi"].nome, "Lento", "ultimo chi ha DES piu' bassa")
	uguale(d.coda_vuota(), true, "_prove_mischia: tutti i dadi preparati sono stati usati")


func _prove_fuoco_e_ferite() -> void:
	var d := Dadi.new(1)
	var pistola: Dictionary = _amb.arma("pistola")
	var shotgun: Dictionary = _amb.arma("shotgun")
	var a: Investigatore = _inv({"nome": "A"})
	var b: Investigatore = _inv({"nome": "B"})
	d.prepara([10, 4, 3])
	var s: Dictionary = Combattimento.spara(d, a, b, pistola)
	uguale(s["colpi"].size(), 1, "un colpo")
	uguale(s["danno_totale"], 3, "pistola: 1D10 senza Bonus al Danno")
	b = _inv({"nome": "B"})
	d.prepara([10, 2, 9, 10, 9, 9, 10, 3, 3, 2])
	s = Combattimento.spara(d, a, b, pistola, {"colpi": 3})
	uguale(s["colpi"].size(), 3, "tre colpi")
	uguale(s["colpi"][0]["colpito"], false, "primo colpo: penalita', vale 90")
	uguale(s["colpi"][1]["colpito"], false, "secondo colpo mancato")
	uguale(s["colpi"][2]["colpito"], true, "terzo colpo a segno")
	b = _inv({"nome": "B"})
	d.prepara([3, 10, 4])
	s = Combattimento.spara(d, a, b, pistola)
	uguale(s["danno_totale"], 14, "pistola con successo Estremo: 10 + 1D10")
	uguale(b.morto, true, "14 danni su 12 PF massimi: morte immediata")
	b = _inv({"nome": "B"})
	d.prepara([10, 2])
	var c: Dictionary = Combattimento.cerca_copertura(d, b)
	uguale(b.in_copertura, true, "copertura trovata")
	uguale(b.salta_prossimo_attacco, true, "chi cerca copertura salta l'attacco")
	d.prepara([10, 4, 9])
	s = Combattimento.spara(d, a, b, pistola)
	uguale(s["colpi"][0]["colpito"], false, "bersaglio al coperto: dado penalita'")
	b = _inv({"nome": "B", "caratteristiche": {"FOR": 60, "COS": 90, "TAG": 110, "DES": 60, "FAS": 50, "INT": 70, "POT": 60, "IST": 80}})
	d.prepara([10, 2, 1, 1, 1, 1, 1])
	s = Combattimento.spara(d, a, b, shotgun, {"ravvicinata": true})
	uguale(s["danno_totale"], 4, "shotgun ravvicinato: 4D6")
	uguale(snappedf(Combattimento.gittata_ravvicinata(a), 0.01), 3.6, "gittata ravvicinata con DES 60")
	# Ferite: colpi piccoli fino a zero non uccidono.
	b = _inv({"nome": "B"})
	Combattimento.applica_danno(d, b, 4)
	Combattimento.applica_danno(d, b, 4)
	var f: Dictionary = Combattimento.applica_danno(d, b, 4)
	uguale(b.pf, 0, "PF a zero")
	uguale(f["svenuto"], true, "a zero PF si sviene")
	uguale(f["morente"], false, "senza Ferita Grave non si e' Morenti")
	b = _inv({"nome": "B"})
	d.prepara([10, 9])
	f = Combattimento.applica_danno(d, b, 6)
	uguale(f["ferita_grave"], true, "6 danni su 12 PF: Ferita Grave")
	uguale(f["svenuto"], true, "tiro COS fallito: svenuto")
	uguale(b.pf, 6, "PF a 6")
	b = _inv({"nome": "B"})
	d.prepara([10, 2, 10, 2])
	Combattimento.applica_danno(d, b, 6)
	f = Combattimento.applica_danno(d, b, 6)
	uguale(f["morente"], true, "Ferita Grave e zero PF: Morente")
	d.prepara([10, 3])
	var p: Dictionary = Combattimento.primo_soccorso(d, a, b)
	uguale(b.morente, false, "Primo Soccorso stabilizza")
	uguale(b.pf, 1, "Primo Soccorso: +1 PF")
	uguale(a.spunte.has("Primo Soccorso"), true, "abilita' spuntata")
	b = _inv({"nome": "B"})
	b.morente = true
	d.prepara([10, 9])
	Combattimento.tiro_morente(d, b)
	uguale(b.morto, true, "Morente che fallisce COS: muore")
	uguale(d.coda_vuota(), true, "_prove_fuoco_e_ferite: tutti i dadi preparati sono stati usati")


func _prove_armatura() -> void:
	var d := Dadi.new(1)
	var corazzato: Investigatore = _inv({"nome": "Corazzato", "armatura": 2})
	var f: Dictionary = Combattimento.applica_danno(d, corazzato, 5)
	uguale(f["danno"], 3, "armatura 2: da 5 danni ne passano 3")
	uguale(corazzato.pf, 9, "PF a 9")
	f = Combattimento.applica_danno(d, corazzato, 2)
	uguale(corazzato.pf, 9, "colpo interamente assorbito")
	uguale(Investigatore.da_dizionario(corazzato.in_dizionario(), _amb).armatura, 2, "salvataggio: armatura")
	uguale(d.coda_vuota(), true, "_prove_armatura: tutti i dadi preparati sono stati usati")


func _avventura() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://prove/dati/avventura_di_prova.json"))


func _prove_partita() -> void:
	var d := Dadi.new(1)
	var a: Investigatore = _inv({"nome": "Ada", "professione": "Medico", "oggetti": ["Torcia"]})
	var b: Investigatore = _inv({"nome": "Bruno"})
	var p: Partita = Partita.nuova(_avventura(), _amb, [a, b], d)
	uguale(p.ora(), "21:00", "ora di inizio")
	uguale(p.diario[0]["testo"], "Il cortile è buio e silenzioso.", "testo iniziale nel diario")
	uguale(p.azioni_disponibili(a).filter(func(x): return not x.get("regola", false)).size(), 0, "nel cortile non ci sono azioni")
	uguale(p.muovi(a, "cantina"), false, "non si salta un luogo non collegato")
	uguale(p.muovi(a, "cucina"), true, "ci si sposta in cucina")
	uguale(p.luogo_di(b), "cucina", "il compagno segue")
	uguale(p.ora(), "21:02", "il movimento costa tempo")
	uguale(p.uscite(a).size(), 1, "la botola chiusa nasconde l'uscita verso la cantina")
	uguale(p.azioni_disponibili(a).filter(func(x): return not x.get("regola", false)).size(), 3, "tre azioni in cucina")
	# Individuare 25 (base): 12 e' un successo Arduo, quindi due indizi su tre.
	d.prepara([2, 1])
	var r: Dictionary = p.esegui("esamina_botola", a)
	uguale(r["prova"]["abilita"], "Individuare", "sceglie l'abilita' migliore tra quelle ammesse")
	uguale(p.indizi.has("graffi") and p.indizi.has("recenti"), true, "successo Arduo: gradi cumulativi")
	uguale(p.indizi.has("peli"), false, "l'indizio Estremo resta nascosto")
	uguale(p.indizi["graffi"]["chi"], "Ada", "l'indizio ricorda chi l'ha trovato")
	uguale(a.spunte.has("Individuare"), true, "abilita' spuntata")
	uguale(p.azioni_disponibili(a).filter(func(x): return not x.get("regola", false)).size(), 2, "l'azione fatta sparisce")
	# FOR 60, soglia Ardua 30: 45 fallisce, resta in sospeso.
	d.prepara([5, 4])
	r = p.esegui("apri_botola", b)
	uguale(r["in_sospeso"], true, "fallimento rimediabile: partita in sospeso")
	uguale(r["fortuna"], true, "si puo' spendere Fortuna")
	uguale(p.azioni_disponibili(b).size(), 0, "in sospeso non si fanno altre azioni")
	uguale(p.fortuna_sospeso()["fortuna_spesa"], 15, "spesi 15 punti Fortuna")
	uguale(b.fortuna, 40, "Fortuna di Bruno a 40")
	uguale(p.fatti.has("botola_aperta"), true, "la botola e' aperta")
	uguale(p.uscite(a).size(), 2, "ora si puo' scendere in cantina")
	p.muovi(a, "cantina", false)
	uguale(p.luogo_di(b), "cucina", "il gruppo si puo' dividere")
	uguale(p.azioni_disponibili(a).filter(func(x): return not x.get("regola", false)).size(), 1, "con la torcia si puo' illuminare il fondo")
	uguale(p.azioni_disponibili(b).filter(func(x): return not x.get("regola", false)).size(), 1, "in cucina resta il diario")
	# Sanita' di Ada 60: 85 fallisce; da Medico perde 1D3 invece di 1D6.
	d.prepara([5, 8, 2])
	p.esegui("guarda_buio", a)
	uguale(a.san, 58, "perdita di Sanita' specifica per professione")
	uguale(b.san, 60, "chi e' in un altro luogo non tira")
	uguale(p.finale, "", "nessun finale: Ada non e' nel cortile")
	p.muovi(a, "cucina", false)
	p.muovi(a, "cortile")
	uguale(p.finale, "fuga", "finale raggiunto")
	uguale(p.diario.any(func(v): return v["tipo"] == "finale"), true, "il finale e' nel diario")
	uguale(p.diario[-1]["tipo"], "sviluppo", "dopo il finale viene la fase di sviluppo")
	uguale(p.muovi(a, "cucina"), false, "a partita finita non ci si muove")
	uguale(d.coda_vuota(), true, "_prove_partita: tutti i dadi preparati sono stati usati")
	# Orologio: senza scendere, il tempo sveglia la cosa.
	d = Dadi.new(1)
	a = _inv({"nome": "Ada"})
	p = Partita.nuova(_avventura(), _amb, [a], d)
	p.muovi(a, "cucina")
	p.esegui("leggi_diario", a)
	uguale(p.orologi["cosa"], 1, "12 minuti: un passo di orologio")
	uguale(a.oggetti.has("Diario"), true, "oggetto raccolto")
	# Disastro nel forzare la botola: FOR 60, soglia 30, 98.
	d.prepara([8, 9])
	r = p.esegui("apri_botola", a)
	uguale(r["in_sospeso"], true, "un disastro si puo' ancora forzare")
	uguale(r["fortuna"], false, "ma non comprare con la Fortuna")
	p.accetta_sospeso()
	uguale(p.orologi["cosa"], 3, "il disastro fa avanzare l'orologio di due")
	uguale(p.azioni_disponibili(a).filter(func(x): return not x.get("regola", false)).size(), 2, "azione ritentabile di nuovo disponibile")
	var salvata: Dictionary = JSON.parse_string(JSON.stringify(p.in_dizionario()))
	var q: Partita = Partita.da_dizionario(salvata, _avventura(), _amb, d)
	uguale(q.orologi["cosa"], 3, "salvataggio: orologio")
	uguale(q.minuti, p.minuti, "salvataggio: tempo")
	uguale(q.indizi.has("diario"), true, "salvataggio: indizi")
	uguale(q.luogo_di(q.gruppo[0]), "cucina", "salvataggio: posizione")
	q.avanza_tempo(10, q.gruppo[0])
	uguale(q.orologi["cosa"], 4, "dopo il caricamento l'orologio prosegue")
	uguale(q.scontro_richiesto, "cosa", "orologio pieno: scatta lo scontro")
	uguale(d.coda_vuota(), true, "_prove_partita (orologio): tutti i dadi preparati sono stati usati")


func _prove_controllo() -> void:
	uguale(Partita.controlla(_avventura()).size(), 0, "l'avventura di prova non ha riferimenti rotti")
	var rotta: Dictionary = _avventura()
	rotta["luoghi"]["cucina"]["uscite"].append({"verso": "soffitta"})
	rotta["azioni"][0]["esiti"]["successo"].append({"indizio": "inesistente"})
	uguale(Partita.controlla(rotta).size(), 2, "il controllo trova uscita e indizio rotti")
	var d := Dadi.new(1)
	var medico: Investigatore = _inv({"nome": "Ada", "professione": "Medico"})
	var p: Partita = Partita.nuova(_avventura(), _amb, [medico], d)
	uguale(p.valuta({"professione": "Medico"}, medico), true, "condizione sulla professione")
	uguale(p.valuta({"professione": "Pittore"}, medico), false, "professione assente")
	uguale(p.valuta({"abilita_almeno": ["Primo Soccorso", 40]}, medico), true, "condizione su un valore di abilita'")
	uguale(p.valuta({"abilita_almeno": ["Primo Soccorso", 41]}, medico), false, "abilita' insufficiente")
	uguale(p.valuta({"qualcuno_in": ["cortile", "cantina"]}), true, "qualcuno e' nel cortile")
	uguale(p.valuta({"tutti_in": ["cucina", "cantina"]}), false, "non tutti sono dentro")
	d.prepara([5, 3])
	p.applica([{"fortuna_gruppo": {"successo": [{"fatto": "fortunati"}], "fallimento": [{"fatto": "sfortunati"}]}}], medico)
	uguale(p.fatti.has("fortunati"), true, "Fortuna di gruppo riuscita: ramo del successo")
	uguale(d.coda_vuota(), true, "_prove_controllo: tutti i dadi preparati sono stati usati")


func _partita_con_scontro(d: Dadi, extra: Dictionary) -> Partita:
	var inv: Investigatore = _inv(extra)
	var p: Partita = Partita.nuova(_avventura(), _amb, [inv], d)
	p.scontro_richiesto = "cosa"
	return p


func _prove_scontro() -> void:
	# Mischia con randello, spina avvelenata, vittoria.
	var d := Dadi.new(1)
	var p: Partita = _partita_con_scontro(d, {"nome": "Ada", "oggetti": ["Randello"]})
	var ada: Investigatore = p.gruppo[0]
	uguale(p.azioni_disponibili(ada).size(), 0, "durante uno scontro l'esplorazione e' ferma")
	var s: Scontro = Scontro.avvia(p, "cosa")
	uguale(s.creature.size(), 1, "una creatura per investigatore")
	uguale(s.creature[0].armatura, 2, "la creatura ha la sua armatura")
	uguale(s.attesa, {"tipo": "turno", "chi": "Ada"}, "DES 60 contro 40: tocca ad Ada")
	uguale(s.opzioni().filter(func(o): return o.get("mirato", false)).size(), 0, "senza l'indizio niente colpi mirati")
	uguale(s.opzioni().has({"azione": "attacca", "bersaglio": "Cosa 1", "arma": "Randello"}), true, "il randello e' tra le armi")
	# Ada: 20 (Arduo); la cosa contrattacca con 90; danno 4+2-2; COS della cosa 30.
	# Spina: 20 riesce; Ada schiva con penalita' (15 e 65: vale 65); COS 40 non basta; 1D6+1 = 4.
	d.prepara([10, 2, 10, 9, 4, 2, 10, 3, 10, 2, 5, 1, 6, 10, 4, 3])
	s.scegli({"azione": "attacca", "bersaglio": "Cosa 1", "arma": "Randello"})
	uguale(s.creature[0].pf, 2, "6 danni meno 2 di armatura")
	uguale(s.veleno["Ada"], 3, "veleno: 4 round, uno gia' passato")
	uguale(s.numero_round, 2, "secondo round")
	uguale(s.penalita_di(ada, false), 1, "il veleno da' un dado penalita'")
	# Ada con penalita' (10 e 20: vale 20); la cosa 90; danno 6+4-2 = 8: morta sul colpo.
	d.prepara([10, 1, 2, 10, 9, 6, 4])
	s.scegli({"azione": "attacca", "bersaglio": "Cosa 1", "arma": "Randello"})
	uguale(s.finito, true, "scontro finito")
	uguale(s.esito, "vittoria", "vittoria")
	uguale(p.scontro_richiesto, "", "la partita riprende")
	uguale(p.fatti.has("cosa_morta"), true, "effetti della vittoria applicati")
	uguale(d.coda_vuota(), true, "_prove_scontro (mischia): tutti i dadi preparati sono stati usati")
	# Morso, avvinghiare, liberarsi, contrattacco, fuga.
	d = Dadi.new(1)
	p = _partita_con_scontro(d, {"nome": "Ada", "caratteristiche": {"FOR": 60, "COS": 50, "TAG": 70, "DES": 30, "FAS": 50, "INT": 70, "POT": 60, "IST": 80}})
	ada = p.gruppo[0]
	p.indizi["graffi"] = {"chi": "Ada", "minuti": 0}
	# La cosa agisce per prima: spina 90 mancata, Ada tira comunque Schivare (90).
	d.prepara([10, 9, 10, 9])
	s = Scontro.avvia(p, "cosa")
	uguale(s.attesa["tipo"], "turno", "dopo la spina tocca ad Ada")
	s.scegli({"azione": "passa"})
	uguale(s.attesa, {"tipo": "risposta", "chi": "Ada", "attaccante": "Cosa 1"}, "la cosa morde: Ada deve rispondere")
	uguale(s.opzioni().size(), 2, "schivata o contrattacco a mani nude")
	# Morso 08 (Estremo), schivata 90; danno normale 1D3 = 2; poi e' avvinghiata.
	d.prepara([8, 10, 10, 9, 2])
	s.scegli({"risposta": Combattimento.SCHIVATA})
	uguale(ada.pf, 10, "morso Estremo ma danno normale: 2")
	uguale(s.avvinghiati.get("Cosa 1", ""), "Ada", "la cosa e' avvinghiata ad Ada")
	uguale(s.opzioni().has({"azione": "fuggi"}), false, "chi e' avvinghiato non puo' fuggire")
	# FOR 60, soglia Ardua 30: 20 riesce.
	d.prepara([10, 2])
	s.scegli({"azione": "libera", "creatura": "Cosa 1"})
	uguale(s.avvinghiati.is_empty(), true, "liberata")
	uguale(s.attesa["tipo"], "risposta", "nuovo round: la cosa attacca ancora")
	# La cosa 90; Ada contrattacca con 30: 3+4-2 = 5 danni; COS della cosa 20.
	d.prepara([10, 9, 10, 3, 3, 4, 10, 2])
	s.scegli({"risposta": Combattimento.CONTRATTACCO, "arma": "disarmato"})
	uguale(s.creature[0].pf, 1, "il contrattacco ferisce la cosa")
	# Fuga: DES 30 con 10 (Arduo) contro 90.
	d.prepara([10, 1, 10, 9])
	s.scegli({"azione": "fuggi"})
	uguale(s.esito, "fuga", "fuga riuscita")
	uguale(p.luogo_di(ada), "cortile", "chi fugge arriva nel luogo indicato")
	uguale(p.fatti.has("fuggiti"), true, "effetti della fuga applicati")
	uguale(d.coda_vuota(), true, "_prove_scontro (morso): tutti i dadi preparati sono stati usati")
	# Arma da fuoco e colpo mirato che ignora l'armatura.
	d = Dadi.new(1)
	p = _partita_con_scontro(d, {"nome": "Ada", "oggetti": ["Pistola"]})
	ada = p.gruppo[0]
	p.indizi["peli"] = {"chi": "Ada", "minuti": 0}
	s = Scontro.avvia(p, "cosa")
	uguale(s.opzioni().has({"azione": "spara", "bersaglio": "Cosa 1", "arma": "Pistola", "colpi": 2, "mirato": true}), true, "due colpi mirati possibili")
	uguale(s.opzioni().has({"azione": "spara", "bersaglio": "Cosa 1", "arma": "Pistola", "colpi": 3}), false, "non tre: restano due proiettili")
	# Mirato: penalita' (10 e 20: vale 20), 5 danni senza armatura; COS della cosa 90: sviene.
	d.prepara([10, 1, 2, 5, 10, 9])
	s.scegli({"azione": "spara", "bersaglio": "Cosa 1", "arma": "Pistola", "colpi": 1, "mirato": true})
	uguale(s.creature[0].pf, 1, "il colpo mirato ignora l'armatura")
	uguale(s.esito, "vittoria", "creatura svenuta: vittoria")
	uguale(p.munizioni["Ada|Pistola"], 1, "un proiettile consumato")
	# Sconfitta: l'investigatore cade, scatta il finale.
	d = Dadi.new(1)
	p = _partita_con_scontro(d, {"nome": "Ada", "pf": 1, "caratteristiche": {"FOR": 60, "COS": 50, "TAG": 70, "DES": 30, "FAS": 50, "INT": 70, "POT": 60, "IST": 80}})
	p.indizi["graffi"] = {"chi": "Ada", "minuti": 0}
	d.prepara([10, 9, 10, 9])
	s = Scontro.avvia(p, "cosa")
	s.scegli({"azione": "passa"})
	d.prepara([10, 2, 10, 9, 1])
	s.scegli({"risposta": Combattimento.SCHIVATA})
	uguale(s.esito, "sconfitta", "tutti a terra: sconfitta")
	uguale(p.finale, "divorati", "il finale della sconfitta")
	uguale(d.coda_vuota(), true, "_prove_scontro (fuoco e sconfitta): tutti i dadi preparati sono stati usati")



func _prove_branco() -> void:
	# Chi fugge e torna ritrova la stessa creatura, ancora ferita.
	var d := Dadi.new(1)
	var p: Partita = _partita_con_scontro(d, {"nome": "Ada", "oggetti": ["Randello", "Carne"]})
	var ada: Investigatore = p.gruppo[0]
	var s: Scontro = Scontro.avvia(p, "cosa")
	uguale(s.opzioni().has({"azione": "esca"}), true, "con l'esca in tasca si puo' usarla")
	s.creature[0].pf = 2
	uguale(s.attesa, {"tipo": "turno", "chi": "Ada"}, "tocca ad Ada")
	# Ritirata: DES 60 con 10 contro DES 40 con 90.
	d.prepara([10, 1, 10, 9])
	s.scegli({"azione": "fuggi"})
	uguale(s.esito, "fuga", "ritirata riuscita")
	uguale(p.branco["cosa"][0]["pf"], 2, "il branco ricorda le ferite")
	p.scontro_richiesto = "cosa"
	var di_nuovo: Scontro = Scontro.avvia(p, "cosa")
	uguale(di_nuovo.creature[0].pf, 2, "al nuovo scontro la cosa e' ancora ferita")
	var salvata: Partita = Partita.da_dizionario(JSON.parse_string(JSON.stringify(p.in_dizionario())), _avventura(), _amb, d)
	uguale(salvata.branco["cosa"][0]["pf"], 2, "salvataggio: branco")
	uguale(di_nuovo.attesa.get("tipo", ""), "turno", "di nuovo tocca ad Ada")
	di_nuovo.scegli({"azione": "esca"})
	uguale(di_nuovo.esito, "esca", "esca usata")
	uguale(p.fatti.has("cosa_sazia"), true, "effetti dell'esca applicati")
	uguale(ada.oggetti.has("Carne"), false, "l'esca e' stata consumata")
	uguale(p.branco["cosa"][0]["fuori"], true, "la creatura saziata non torna")
	p.orologi["cosa"] = 3
	p.applica([{"azzera_orologio": "cosa"}])
	uguale(p.orologi["cosa"], 0, "un orologio si puo' azzerare")
	uguale(d.coda_vuota(), true, "_prove_branco: tutti i dadi preparati sono stati usati")


func _prove_pacchetto() -> void:
	var im := Image.create(8, 6, false, Image.FORMAT_RGB8)
	im.fill(Color(0.2, 0.4, 0.6))
	var avventura: Dictionary = _avventura()
	avventura["mappe"] = {"pianta": {"file": "immagini/pianta.png", "zone": []}}
	var p: Pacchetto = Pacchetto.da_avventura(avventura, {"immagini/pianta.png": im.save_png_to_buffer()}, {"id": "prova", "titolo": "Prova", "descrizione": "Breve"})
	var byte: PackedByteArray = p.scrivi()
	uguale(byte.size() > 100, true, "lo zip e' stato scritto")
	var letto: Pacchetto = Pacchetto.leggi(byte)
	uguale(letto.valido(), true, "lo zip si rilegge")
	uguale(letto.titolo(), avventura["titolo"], "il titolo segue l'avventura")
	uguale(letto.manifesto.get("descrizione", ""), "Breve", "la scheda resta")
	uguale(letto.avventura["luoghi"].size(), avventura["luoghi"].size(), "l'avventura resta intera")
	uguale(letto.immagine("immagini/pianta.png").get_size(), Vector2(8, 6), "l'immagine si rilegge")
	uguale(letto.mappe_base64().has("pianta"), true, "mappe in base64 per la stanza")
	uguale(letto.scheda()["luoghi"], 3, "la scheda conta i luoghi")
	uguale(Pacchetto.leggi("non sono uno zip".to_utf8_buffer()).valido(), false, "un file qualsiasi viene rifiutato")
	uguale(Partita.controlla(letto.avventura).size(), 0, "l'avventura dello zip e' coerente")


func _prove_testo_libero() -> void:
	var d := Dadi.new(1)
	var ada: Investigatore = _inv({"nome": "Ada"})
	var p: Partita = Partita.nuova(_avventura(), _amb, [ada], d)
	p.muovi(ada, "cucina")
	# Azione prevista detta con altre parole.
	var r: Dictionary = TestoLibero.applica(p, ada, "sfoglio il quaderno sul tavolo", {"tipo": "azione", "id": "leggi_diario"})
	uguale(r["tipo"], "azione", "l'IA sceglie un'azione prevista")
	uguale(p.indizi.has("diario"), true, "l'azione prevista da' il suo indizio")
	# Un'azione che non e' disponibile non passa.
	r = TestoLibero.applica(p, ada, "apro la cassaforte", {"tipo": "azione", "id": "inesistente", "testo": "Non trovi nessuna cassaforte."})
	uguale(r["tipo"], "solo_testo", "un'azione inventata dall'IA non ha effetti")
	# Movimento.
	r = TestoLibero.applica(p, ada, "torno fuori", {"tipo": "movimento", "verso": "cortile"})
	uguale(p.luogo_di(ada), "cortile", "l'IA puo' spostare in un luogo raggiungibile")
	r = TestoLibero.applica(p, ada, "salto in cantina", {"tipo": "movimento", "verso": "cantina"})
	uguale(p.luogo_di(ada), "cortile", "ma non in un luogo non collegato")
	# Azione libera con prova: Individuare 25 (base), 12 riesce.
	var minuti_prima: int = p.minuti
	d.prepara([2, 1])
	r = TestoLibero.applica(p, ada, "guardo le stelle", {"tipo": "libera", "testo": "Alzi gli occhi.", "prova": {"abilita": "individuare", "difficolta": "normale"}, "successo": "Vedi l'Orsa.", "fallimento": "Nuvole.", "minuti": 7})
	uguale(p.diario.any(func(v): return v["testo"] == "Vedi l'Orsa."), true, "prova riuscita: esito di successo")
	uguale(p.diario.any(func(v): return v["testo"] == "Nuvole."), false, "e non quello di fallimento")
	uguale(p.minuti - minuti_prima, 7, "l'azione libera fa passare il tempo")
	uguale(TestoLibero.abilita_valida(ada, "Volare"), "INT", "abilita' inventata: si tira INT")
	uguale(TestoLibero.abilita_valida(ada, "schivare"), "Schivare", "abilita' scritta in minuscolo")
	var indizi_prima: int = p.indizi.size()
	TestoLibero.applica(p, ada, "cerco indizi", {"tipo": "libera", "testo": "Cerchi.", "indizio": "peli", "fatto": "botola_aperta"})
	uguale(p.indizi.size(), indizi_prima, "l'IA non puo' regalare indizi")
	uguale(p.fatti.has("botola_aperta"), false, "ne' cambiare i fatti")
	uguale(d.coda_vuota(), true, "_prove_testo_libero: tutti i dadi preparati sono stati usati")
	var msg: Array = CustodeIA.messaggi(p, ada, "mi guardo intorno")
	uguale(msg.size(), 2, "messaggi per il modello: istruzioni e scena")
	uguale(str(msg[1]["content"]).contains("RICHIESTA DEL GIOCATORE: mi guardo intorno"), true, "la richiesta e' nel messaggio")
	uguale(str(msg[1]["content"]).contains("Graffi sulla botola"), false, "gli indizi non trovati non sono nel messaggio")


func _prove_corazza_logora() -> void:
	var d := Dadi.new(3)
	var c: Investigatore = Investigatore.crea({"nome": "Stregone", "caratteristiche": {"FOR": 90, "COS": 115, "TAG": 55, "DES": 35, "POT": 90}, "pf_max": 16, "armatura": 7, "speciali": {"corazza_logora": true, "non_sviene": true}}, _amb)
	var r: Dictionary = Combattimento.applica_danno(d, c, 5)
	uguale(r["danno"], 0, "la corazza ferma tutto il colpo")
	uguale(c.armatura, 2, "e si consuma di quanto ha fermato")
	r = Combattimento.applica_danno(d, c, 10)
	uguale(r["danno"], 8, "poi passa il resto")
	uguale(c.armatura, 0, "corazza finita")
	uguale(c.svenuto, false, "chi non sviene resta in piedi anche con una ferita grave")
	r = Combattimento.applica_danno(d, c, 20)
	uguale(c.morto, true, "a zero Punti Ferita e' distrutto")
	var normale: Investigatore = Investigatore.crea({"nome": "Cucciolo", "pf_max": 6, "armatura": 3}, _amb)
	Combattimento.applica_danno(d, normale, 2)
	uguale(normale.armatura, 3, "una corazza normale non si consuma")


func _prove_creazione() -> void:
	# Distribuzione a caso: tutti i punti spesi, nessuna abilita' oltre il massimo.
	for seme in [3, 8, 21]:
		var r := Creazione.new(_amb, Dadi.new(seme))
		r.tira_caratteristiche()
		r.scegli_professione(r.professioni().keys()[seme % r.professioni().size()])
		r.distribuisci_professione()
		r.distribuisci_interessi()
		r.nome = "Prova"
		var limiti: Array = r.professioni()[r.professione].get("credito", [0, 99])
		uguale([r.spesi(r.punti_professione) == r.totale_professione(), r.spesi(r.punti_interesse) == r.totale_interesse(),
			r.mancanze().is_empty(), r.valore("Valore di Credito") >= int(limiti[0]) and r.valore("Valore di Credito") <= int(limiti[1])],
			[true, true, true, true], "distribuzione a caso completa e valida (%s)" % r.professione)
	# Le armi riconosciute dal nome, anche senza tabella del modulo.
	uguale([_amb.arma_per_nome("Revolver .38")["danno"], _amb.arma_per_nome("Fucile .22")["danno"], _amb.arma_per_nome("Coltello da caccia")["danno"], _amb.arma_per_nome("Taccuino").is_empty()],
		["1D10", "1D6+1", "1D8", true], "catalogo delle armi")
	var c := Creazione.new(_amb, Dadi.new(5))
	c.tira_caratteristiche()
	var dentro: bool = true
	for s in ["FOR", "COS", "DES", "FAS", "POT"]:
		dentro = dentro and c.base[s] >= 15 and c.base[s] <= 90 and c.base[s] % 5 == 0
	for s in ["TAG", "INT", "IST"]:
		dentro = dentro and c.base[s] >= 40 and c.base[s] <= 90 and c.base[s] % 5 == 0
	uguale(dentro, true, "creazione: tiri nei limiti 3D6x5 e (2D6+6)x5")
	uguale(c.fortuna >= 15 and c.fortuna <= 90, true, "creazione: Fortuna 3D6x5")
	# Valori fissi: 80 alla prima caratteristica dell'ordine.
	c.valori_fissi()
	uguale(c.base["FOR"], 80, "valori fissi dal piu' alto")
	c.scambia("FOR", "IST")
	uguale([c.base["FOR"], c.base["IST"]], [40, 80], "scambio di due caratteristiche")
	# A punti: si parte da 400, limite 460 e 15-90.
	c.a_punti()
	uguale(c.punti_spesi(), 400, "a punti si parte da 50 ciascuna")
	uguale(c.cambia_punti("FOR", 45), false, "non oltre 90")
	for i in range(12):
		c.cambia_punti("INT", 5)
		c.cambia_punti("POT", 5)
	uguale(c.punti_spesi(), 460, "non oltre 460 punti")
	uguale(c.cambia_punti("POT", -80), false, "non sotto 15")
	# Eta': 45 anni toglie 5 a FOR/COS/DES, 5 al Fascino, 1 al movimento.
	c.valori_fissi([60, 60, 50, 60, 50, 70, 50, 80])
	c.imposta_eta(45)
	uguale(c.caratteristiche["FAS"], 45, "eta' 40-49: Fascino -5")
	uguale(c.caratteristiche["FOR"] + c.caratteristiche["COS"] + c.caratteristiche["DES"], 175, "eta' 40-49: -5 ripartiti")
	uguale(c.effetti_eta["controlli"].size(), 2, "eta' 40-49: due controlli d'Istruzione")
	var prima_cos: int = c.caratteristiche["COS"]
	uguale(c.riduci_di_piu("COS"), true, "il giocatore sposta la riduzione")
	uguale(c.caratteristiche["COS"], prima_cos - 5, "e la caratteristica scelta cala di 5")
	uguale(c.caratteristiche["FOR"] + c.caratteristiche["COS"] + c.caratteristiche["DES"], 175, "il totale tolto resta 5")
	uguale(c.caratteristiche["IST"] >= 80, true, "i controlli non abbassano l'Istruzione")
	# FOR 60 e DES 60 contro TAG 50: movimento 9, meno 1 per l'eta'.
	uguale(c.movimento(), 8, "movimento 9 meno 1 per l'eta'")
	c.imposta_eta(17)
	uguale(c.caratteristiche["IST"], 75, "15-19 anni: Istruzione -5")
	uguale(c.fortuna_finale() >= c.fortuna, true, "15-19 anni: la migliore di due Fortune")
	c.imposta_eta(30)
	var d: Dictionary = c.derivati()
	uguale(d["pf"], (c.caratteristiche["COS"] + c.caratteristiche["TAG"]) / 10, "Punti Ferita da COS e TAG")
	uguale(d["san"], c.caratteristiche["POT"], "Sanita' pari al Potere")
	# Professione: punti con la migliore fra due caratteristiche.
	c.scegli_professione("Ufficiale di Polizia")
	uguale(c.punti_di("Ufficiale di Polizia"), c.caratteristiche["IST"] * 2 + maxi(c.caratteristiche["DES"], c.caratteristiche["FOR"]) * 2, "punti: IST x2 + migliore fra DES e FOR x2")
	uguale(c.valore("Valore di Credito"), 9, "il Valore di Credito parte dal minimo")
	uguale(c.abilita_professione().has("Legge"), true, "abilita' di professione")
	uguale(c.assegna("Occultismo", 10, false), 0, "niente punti professione fuori professione")
	uguale(c.assegna("Legge", 1000, false) <= c.totale_professione(), true, "non piu' punti di quelli che ci sono")
	uguale(c.valore("Legge") <= 99, true, "nessuna abilita' oltre 99")
	c.assegna("Legge", -1000, false)
	uguale(c.assegna("Valore di Credito", 50, false), 21, "Valore di Credito fermo al massimo della professione")
	uguale(c.assegna("Miti di Cthulhu", 10, true), 0, "niente Miti di Cthulhu alla creazione")
	uguale(c.assegna("Occultismo", 10, true), 10, "interessi personali su qualsiasi abilita'")
	uguale(c.denaro(30)["tenore"], "Medio", "Valore di Credito 30: tenore medio")
	uguale(c.denaro(0)["tenore"], "Squattrinato", "Valore di Credito 0: squattrinato")
	c.scegli_professione("Criminale")
	uguale(c.abilita_professione().size(), 9, "criminale: otto abilita' (quattro a scelta) piu' il Credito")
	uguale(c.denaro(30)["contanti"], 60.0, "contanti: Credito x2")
	c.scegli_professione("Antiquario")
	uguale(c.opzioni_posto({"scelta": "Arti e Mestieri"}).has("Arti e Mestieri (Fotografia)"), true, "specializzazioni fra le scelte")
	uguale(c.mancanze().size() > 0, true, "senza nome e punti la creazione non e' finita")
	var inv: Investigatore = Investigatore.crea({"nome": "Spec", "caratteristiche": {"DES": 50}, "abilita": {"Arti e Mestieri (Fotografia)": 60}}, _amb)
	uguale(inv.valore("Arti e Mestieri"), 60, "il generico vale la migliore specializzazione")
	uguale(inv.valore("Lingua (Tedesco)"), 1, "lingua mai studiata: 1")
	uguale(inv.valore("Pilotare (Aereo)"), 1, "specializzazione mai studiata: base del generico")


func _prove_follia_e_cure() -> void:
	var d := Dadi.new(4)
	var ada: Investigatore = _inv({"nome": "Ada"})
	var bruno: Investigatore = _inv({"nome": "Bruno"})
	ada.abilita["Primo Soccorso"] = 60
	ada.abilita["Medicina"] = 50
	ada.abilita["Psicoanalisi"] = 40
	var p: Partita = Partita.nuova(_avventura(), _amb, [ada, bruno], d)
	# Episodio in tempo reale: c'e' un compagno.
	var e: Dictionary = p.episodio(ada, true)
	uguale(e["reale"], true, "con un compagno l'episodio e' in tempo reale")
	uguale(e["turni"] >= 1 and e["turni"] <= 10, true, "dura 1D10 turni")
	uguale(ada.valore("Miti di Cthulhu"), 5, "primo episodio dai Miti: +5 Miti di Cthulhu")
	p.episodio(ada, true)
	uguale(ada.valore("Miti di Cthulhu"), 6, "dal secondo: +1")
	ada.episodio = {"numero": 6, "turni": 2}
	uguale(ada.puo_agire(), false, "durante lo svenimento non si agisce")
	p.scorri_episodi()
	p.scorri_episodi()
	uguale(ada.puo_agire(), true, "finito l'episodio si torna ad agire")
	# Da soli: riassunto, passano ore.
	p.posizioni["Bruno"] = "cucina"
	var prima: int = p.minuti
	var r: Dictionary = p.episodio(bruno)
	uguale(r["reale"], false, "da solo l'episodio e' un riassunto")
	uguale(p.tempo_di(bruno) - prima >= 60, true, "e passano delle ore")
	# Fobia: pesa solo davanti a cio' che la scatena.
	bruno.fobie = ["Nictofobia: paura del buio"]
	bruno.follia_temporanea = true
	bruno.episodio = {}
	uguale(p.penalita_mente(bruno, {"etichetta": "Leggi il giornale"}), 1 if not p.turbe_scatenate(bruno, p._testo_luogo(p.luogo_di(bruno))).is_empty() else 0, "senza buio niente penalita'")
	uguale(p.penalita_mente(bruno, {"etichetta": "Scendi nel buio della cantina"}), 1, "il buio scatena la nictofobia: dado penalita'")
	bruno.calma_fino = p.minuti + 60
	uguale(p.penalita_mente(bruno, {"etichetta": "Scendi nel buio della cantina"}), 0, "la Psicoanalisi la tiene a bada")
	# Cure.
	p.posizioni["Bruno"] = p.luogo_di(ada)
	# Le ore passate hanno fatto scattare lo scontro dell'avventura di prova.
	p.scontro_richiesto = ""
	bruno.pf = 3
	var azioni: Array = p.azioni_di_regola(ada).map(func(a): return a["id"])
	uguale(azioni.has("_ps_Bruno") and azioni.has("_med_Bruno"), true, "si puo' curare un compagno ferito")
	p.applica([{"cura": {"chi": "Bruno", "tipo": "primo_soccorso"}}], ada)
	uguale(bruno.pf, 4, "Primo Soccorso: +1 PF")
	uguale(p.azioni_di_regola(ada).map(func(a): return a["id"]).has("_ps_Bruno"), false, "una volta per ferita")
	Combattimento.applica_danno(d, bruno, 1)
	uguale(p.azioni_di_regola(ada).map(func(a): return a["id"]).has("_ps_Bruno"), true, "una ferita nuova si medica di nuovo")
	bruno.morente = true
	p.applica([{"cura": {"chi": "Bruno", "tipo": "primo_soccorso"}}], ada)
	uguale(bruno.morente, false, "il Primo Soccorso stabilizza chi muore")
	var pf: int = bruno.pf
	p.applica([{"cura": {"chi": "Bruno", "tipo": "medicina"}}], ada)
	uguale(bruno.pf - pf >= 1 and bruno.pf - pf <= 3, true, "Medicina: +1D3 PF")
	uguale(p.azioni_di_regola(ada).map(func(a): return a["id"]).has("_med_Bruno"), false, "Medicina una volta al giorno")
	pf = bruno.pf
	p.applica([{"riposo": 8}], ada)
	uguale(bruno.pf, mini(pf + 1, bruno.pf_max), "una notte di riposo: +1 PF")
	uguale(bruno.follia_temporanea, false, "e la follia temporanea passa")


func _prove_magia_e_scontri_misti() -> void:
	var d := Dadi.new(9)
	var av: Dictionary = _avventura()
	av["creature"]["ratto"] = {"nome": "Ratto", "caratteristiche": {"FOR": 20, "COS": 30, "TAG": 10, "DES": 60, "POT": 20}, "pf_max": 2, "abilita": {"Combattere (Rissa)": 30}, "danno": "1D2"}
	av["png"] = {"sergente": {"nome": "Sergente Rossi", "caratteristiche": {"FOR": 70, "COS": 70, "TAG": 70, "DES": 60, "POT": 50}, "abilita": {"Combattere (Rissa)": 60, "Schivare": 30}, "arma": {"nome": "Manganello", "danno": "1D6", "abilita": "Combattere (Rissa)", "mischia": true}}}
	av["scontri"]["misto"] = {"creature": [{"tipo": "cosa", "numero": 1}, {"tipo": "ratto", "numero": 2}], "alleati": ["sergente"]}
	var ada: Investigatore = _inv({"nome": "Ada"})
	ada.incantesimi = ["Dominare"]
	var p: Partita = Partita.nuova(av, _amb, [ada], d)
	var s: Scontro = Scontro.avvia(p, "misto")
	uguale(s.creature.size(), 3, "scontro misto: tre creature di due tipi")
	uguale(s.creature.map(func(c): return c.nome).has("Ratto 2"), true, "le schiere numerate")
	uguale(s.alleati.size(), 1, "un PNG alleato")
	uguale(s._tipo_di(s.creature[1]).get("nome", ""), "Ratto", "ogni creatura col suo tipo")
	var con_incantesimo: bool = false
	for o in s.opzioni():
		if o.get("azione", "") == "incantesimo":
			con_incantesimo = true
	uguale(con_incantesimo, true, "Dominare fra le opzioni in combattimento")
	var k: int = 0
	while not s.finito and k < 200:
		k += 1
		var op: Array = s.opzioni()
		s.scegli(op[0] if not op.is_empty() else {})
	uguale(s.finito, true, "lo scontro misto finisce")
	# Magia fuori dagli scontri.
	var bea: Investigatore = _inv({"nome": "Bea"})
	bea.caratteristiche["POT"] = 99
	bea.pm = 10
	bea.incantesimi = ["Tutela della Carne"]
	var p2: Partita = Partita.nuova(_avventura(), _amb, [bea], Dadi.new(2))
	var ids: Array = p2.azioni_di_regola(bea).map(func(a): return a["id"])
	uguale(ids.has("_inc_Tutela della Carne"), true, "incantesimo da lanciare fuori dagli scontri")
	var san: int = bea.san
	p2.applica([{"lancia": "Tutela della Carne"}], bea)
	uguale(bea.pm, 8, "costa 2 Punti Magia")
	uguale(bea.san < san, true, "e Sanita'")
	uguale(bea.armatura >= 2 and bea.has_meta("corazza_logora"), true, "da' armatura che si consuma")
	p2.avanza_tempo(120)
	uguale(bea.pm, 10, "un Punto Magia all'ora")
	# Tomi.
	var av3: Dictionary = _avventura()
	av3["tomi"] = {"Liber Ivonis": {"lingua": "INT", "difficolta": "normale", "san": "1D4", "mci": 2, "mcc": 5, "valore_miti": 3, "settimane": 6, "incantesimi": ["Dominare"]}}
	var cleo: Investigatore = _inv({"nome": "Cleo"})
	cleo.caratteristiche["INT"] = 99
	cleo.oggetti.append("Liber Ivonis")
	var p3: Partita = Partita.nuova(av3, _amb, [cleo], Dadi.new(3))
	uguale(p3.azioni_di_regola(cleo).map(func(a): return a["id"]).has("_leggi_Liber Ivonis"), true, "prima lettura di un tomo")
	san = cleo.san
	p3.applica([{"tomo": "Liber Ivonis", "lettura": "prima"}], cleo)
	uguale(cleo.valore("Miti di Cthulhu"), 2, "prima lettura: +MCI")
	uguale(cleo.san, san, "chi non crede non perde Sanita' leggendo")
	p3.applica([{"sanita": "1/1", "chi": "attivo", "miti": true}], cleo)
	uguale(cleo.credente, true, "la prima esperienza dei Miti rende credenti")
	p3.applica([{"tomo": "Liber Ivonis", "lettura": "completo"}], cleo)
	uguale(cleo.valore("Miti di Cthulhu"), 2 + 1 + 5 if cleo.episodi_miti > 0 else 7, "studio completo: +MCC")
	uguale(p3.azioni_di_regola(cleo).map(func(a): return a["id"]).has("_impara_Dominare"), true, "imparare un incantesimo dal tomo")


func _prove_inseguimento() -> void:
	var av: Dictionary = _avventura()
	av["creature"]["cane"] = {"nome": "Cane", "caratteristiche": {"FOR": 40, "COS": 60, "TAG": 30, "DES": 70, "POT": 30}, "movimento": 12, "pf_max": 6}
	av["creature"]["lumaca"] = {"nome": "Lumaca", "caratteristiche": {"FOR": 10, "COS": 10, "TAG": 10, "DES": 10, "POT": 10}, "movimento": 1, "pf_max": 3}
	av["inseguimenti"] = {
		"cani": {"nome": "I cani", "inseguitori": [{"tipo": "cane", "numero": 2}], "lunghezza": 6, "raggiunti": [{"fatto": "morsi"}], "seminati": [{"fatto": "salvi"}]},
		"lumaca": {"nome": "Lenta", "inseguitori": [{"tipo": "lumaca", "numero": 1}], "seminati": [{"fatto": "lumaca_seminata"}]},
	}
	var ada: Investigatore = _inv({"nome": "Ada"})
	var p: Partita = Partita.nuova(av, _amb, [ada], Dadi.new(6))
	p.applica([{"inseguimento": "lumaca"}], ada)
	var s: Inseguimento = Inseguimento.avvia(p, "lumaca")
	uguale(s.finito and p.fatti.has("lumaca_seminata"), true, "chi e' molto piu' veloce semina subito")
	var vinte: int = 0
	var prese: int = 0
	for n in range(40):
		var b: Investigatore = _inv({"nome": "Bea"})
		var p2: Partita = Partita.nuova(av, _amb, [b], Dadi.new(100 + n))
		var c: Inseguimento = Inseguimento.avvia(p2, "cani")
		if n == 0:
			var lepre: Dictionary = c._voce("Bea")
			uguale(lepre["pos"] >= 2, true, "il fuggitivo parte due luoghi avanti")
		var k: int = 0
		while not c.finito and k < 100:
			k += 1
			c.scegli({"azione": "corri"})
		if p2.fatti.has("salvi"):
			vinte += 1
		if p2.fatti.has("morsi"):
			prese += 1
	uguale(vinte + prese, 40, "ogni inseguimento finisce in un modo o nell'altro")
	uguale(prese > vinte, true, "i cani (MOV 12) raggiungono quasi sempre chi corre a MOV 8")


func _prove_documenti() -> void:
	var av: Dictionary = _avventura()
	av["documenti"] = {"lettera": {"titolo": "Una lettera", "file": "immagini/documenti/lettera.jpg"}}
	var ada: Investigatore = _inv({"nome": "Ada"})
	var p: Partita = Partita.nuova(av, _amb, [ada], Dadi.new(1))
	p.applica([{"documento": "lettera"}], ada)
	uguale(p.documenti.has("lettera"), true, "il documento trovato resta nella partita")
	uguale(p.diario[-1]["tipo"], "documento", "e compare nel racconto")
	var copia: Partita = Partita.da_dizionario(p.in_dizionario(), av, _amb)
	uguale(copia.documenti.has("lettera"), true, "e si ritrova riprendendo la partita")


func _prove_sviluppo() -> void:
	var d := Dadi.new(1)
	var a: Investigatore = _inv({"nome": "Harvey", "abilita": {"Biblioteconomia": 55, "Furtività": 20, "Spada": 85, "Miti di Cthulhu": 10, "Valore di Credito": 40}, "fortuna": 15})
	a.spunte = {"Furtività": true, "Biblioteconomia": true, "Spada": true, "Miti di Cthulhu": true, "Valore di Credito": true}
	a.san = 50
	# Ordine alfabetico: Biblioteconomia 68 (sale di 3), Furtivita' 08 (resta),
	# Spada 97 (sale di 8, arriva a 93: +2D6 = 4+5 Sanita'), Fortuna 37 su 15 (+6).
	d.prepara([8, 6, 3, 8, 0, 7, 9, 8, 4, 5, 7, 3, 6])
	var esito: Dictionary = Sviluppo.esegui(a, d)
	uguale(a.valore("Biblioteconomia"), 58, "Biblioteconomia 55, tiro 68: sale di 1D10")
	uguale(a.valore("Furtività"), 20, "Furtivita' 20, tiro 08: non impara nulla")
	uguale(a.valore("Spada"), 93, "Spada 85, tiro 97: esperto spadaccino")
	uguale(a.san, 59, "arrivare al 90% da' 2D6 Sanita'")
	uguale(a.fortuna, 21, "Fortuna 15, tiro 37: +1D10")
	uguale(a.valore("Miti di Cthulhu"), 10, "Miti di Cthulhu non si prova mai")
	uguale(a.spunte.is_empty(), true, "le spunte si cancellano")
	uguale(esito["migliorate"].size(), 2, "due abilita' migliorate")
	# Il tetto della Sanita': 99 meno Miti di Cthulhu.
	a.san = 85
	uguale(Sviluppo.aggiungi_san(a, 10), 4, "la Sanita' non supera 99 - Miti")
	# Il tempo libero guarisce le ferite ma non la follia indefinita.
	a.pf = 3
	a.ferita_grave = true
	a.follia_indefinita = true
	a.follia_temporanea = true
	Sviluppo.riposa(a)
	uguale([a.pf, a.ferita_grave, a.follia_temporanea, a.follia_indefinita], [a.pf_max, false, false, true], "riposo tra le avventure")
	# Auto-sostegno con la connessione chiave: dado bonus, guarisce la follia.
	a.trascorsi = {"persone": "Mia sorella Ellen", "ideologia": "La scienza spiega tutto", "chiave": "persone"}
	a.san = 40
	d.prepara([5, 9, 2, 4])
	var s: Dictionary = Sviluppo.autosostegno(a, "persone", d)
	uguale(s["tiro"], 25, "il dado bonus tiene la decina migliore")
	uguale([s["riuscito"], a.san, a.follia_indefinita], [true, 44, false], "riesce: +1D6 e torna in se'")
	# Fallire con un trascorso lo incrina.
	a.san = 30
	d.prepara([9, 9])
	s = Sviluppo.autosostegno(a, "ideologia", d)
	uguale([s["riuscito"], a.san], [false, 29], "fallisce: -1 Sanita'")
	uguale(Sviluppo.sostegni(a).map(func(x): return x["voce"]), ["persone"], "il trascorso incrinato non sostiene piu'")
	# Fallire con la connessione chiave la fa perdere.
	d.prepara([9, 9, 9])
	Sviluppo.autosostegno(a, "persone", d)
	uguale(str(a.trascorsi.get("chiave", "")), "", "persa la connessione chiave")

	# Nella partita: ricompense del modulo, sviluppo al finale, auto-sostegno una volta sola.
	var av: Dictionary = _avventura()
	av["ricompense"] = [{"se": {"fatto": "eroe"}, "san": "1D6"}, {"se": {"fatto": "mai"}, "san": "1D20"}, {"se": "testo libero", "san": "1D4"}]
	var b: Investigatore = _inv({"nome": "Bea", "trascorsi": {"persone": "Il fratello", "chiave": "persone"}, "creato": true, "id": "BEA1"})
	b.san = 40
	b.pf = 2
	var p: Partita = Partita.nuova(av, _amb, [b], Dadi.new(3))
	p.fatti["eroe"] = true
	var dadi_p := Dadi.new(1)
	p.dadi = dadi_p
	dadi_p.prepara([4, 1, 1, 1, 1])
	p.applica([{"finale": "fuga"}], b)
	uguale(p.finale, "fuga", "finale")
	uguale(b.san, 44, "ricompensa con condizione vera: +1D6; le altre no")
	uguale(b.pf, b.pf_max, "tempo libero: ferite guarite")
	uguale(p.azioni_sviluppo(b).size(), 1, "un trascorso a cui chiedere conforto")
	dadi_p.prepara([1, 1, 1, 3])
	p.sostieni(b, "persone")
	uguale(p.azioni_sviluppo(b).size(), 0, "il conforto si cerca una volta sola")
	var copia: Partita = Partita.da_dizionario(p.in_dizionario(), av, _amb)
	uguale(copia.azioni_sviluppo(copia.gruppo[0]).size(), 0, "e resta cosi' riprendendo la partita")
	uguale([copia.gruppo[0].creato, copia.gruppo[0].id], [true, "BEA1"], "l'investigatore ricorda da dove viene")
	# Con un'avventura di campagna senza tempo libero le ferite restano.
	av["tempo_libero"] = false
	var c: Investigatore = _inv({"nome": "Cid"})
	c.pf = 2
	var p2: Partita = Partita.nuova(av, _amb, [c], Dadi.new(5))
	p2.applica([{"finale": "fuga"}], c)
	uguale(c.pf, 2, "senza tempo libero le ferite restano")


func _prove_nebbia() -> void:
	var av: Dictionary = _avventura()
	av["mappe"] = {"casa": {"file": "casa.png", "zone": [""], "nebbia": [
		{"id": "cantina", "area": [0, 0.5, 1, 1], "modo": "buio", "luoghi": ["cantina"]},
		{"id": "segreto", "punti": [[0, 0], [0.2, 0], [0.1, 0.2]], "modo": "ritaglio", "rivela": {"fatto": "mappa_trovata"}},
		{"id": "soffitta", "area": [0, 0, 1, 0.1], "modo": "ritaglio"}]}}
	var a: Investigatore = _inv({"nome": "Ada"})
	var p: Partita = Partita.nuova(av, _amb, [a], Dadi.new(1))
	var ids: Callable = func(): return p.nebbie("casa").map(func(n): return n["id"])
	uguale(ids.call(), ["cantina", "segreto", "soffitta"], "all'inizio tutto e' coperto")
	p.posizioni["Ada"] = "cantina"
	uguale(ids.call(), ["segreto", "soffitta"], "entrare in cantina la scopre")
	p.visitati["cantina"] = true
	p.posizioni["Ada"] = "cortile"
	uguale(ids.call(), ["segreto", "soffitta"], "e resta scoperta")
	p.fatti["mappa_trovata"] = true
	uguale(ids.call(), ["soffitta"], "una condizione la rivela")
	p.applica([{"svela": "soffitta"}], a)
	uguale(ids.call(), [], "l'effetto svela")
	p.applica([{"copri": "cantina"}], a)
	uguale(ids.call(), ["cantina"], "e copri la nasconde di nuovo")
	var copia: Partita = Partita.da_dizionario(p.in_dizionario(), av, _amb)
	uguale(copia.nebbie("casa").map(func(n): return n["id"]), ["cantina"], "la nebbia si ritrova riprendendo")
	uguale(NebbiaMappa.punti_di({"area": [0.5, 0.5, 1, 1]}, Vector2(200, 100))[2], Vector2(200, 100), "area in frazioni dell'immagine")
	# Luoghi che compaiono solo a certe condizioni.
	av["luoghi"]["cantina"]["appare_se"] = {"fatto": "botola_vista"}
	var p2: Partita = Partita.nuova(av, _amb, [_inv({"nome": "Bea"})], Dadi.new(1))
	uguale(p2.appare("cantina"), false, "luogo ancora invisibile")
	p2.fatti["botola_vista"] = true
	uguale(p2.appare("cantina"), true, "e poi compare")
	av["mappe"]["casa"]["nebbia"].append({"id": "rotta", "luoghi": ["inesistente"]})
	var problemi: Array = Partita.controlla(av)
	uguale(problemi.any(func(t): return t.contains("senza area")) and problemi.any(func(t): return t.contains("inesistente")), true, "il controllo trova la nebbia sbagliata")


func _prove_schedario() -> void:
	var file: String = ProjectSettings.globalize_path(Schedario.FILE)
	var copia_vecchia: String = FileAccess.get_file_as_string(Schedario.FILE) if FileAccess.file_exists(Schedario.FILE) else ""
	DirAccess.remove_absolute(file)
	var a: Dictionary = Schedario.salva({"nome": "Ada", "creato": true})
	uguale(a["id"].length(), 8, "ogni investigatore riceve un id")
	Schedario.salva({"nome": "Bea", "creato": true, "morto": true})
	uguale(Schedario.elenco().size(), 2, "due nello schedario")
	uguale(Schedario.disponibili().size(), 1, "i morti non partono per altre avventure")
	# Due dispositivi: vince la copia piu' recente; gli eliminati restano eliminati.
	var remota_vecchia: Dictionary = a.duplicate()
	remota_vecchia["aggiornato"] = 1.0
	remota_vecchia["nome"] = "Ada vecchia"
	var remota_nuova: Dictionary = {"id": "CARLO123", "nome": "Carlo", "aggiornato": 9e12}
	var da_mandare: Array = Schedario.unisci([remota_vecchia, remota_nuova])
	uguale(Schedario.cerca(a["id"])["nome"], "Ada", "la copia locale piu' recente vince")
	uguale(Schedario.cerca("CARLO123")["nome"], "Carlo", "arriva l'investigatore dell'altro dispositivo")
	uguale(da_mandare.size(), 2, "si mandano online Ada e Bea")
	Schedario.elimina(a["id"])
	uguale(Schedario.elenco().size(), 2, "eliminata Ada")
	Schedario.unisci([remota_vecchia])
	uguale(Schedario.elenco().any(func(s): return s["nome"].begins_with("Ada")), false, "la copia vecchia non la resuscita")
	# Alla fine dell'avventura l'investigatore torna nello schedario cambiato.
	var dati: Dictionary = Schedario.salva({"nome": "Dora", "creato": true, "caratteristiche": {"POT": 60, "COS": 50, "TAG": 50}, "abilita": {"Storia": 40}, "san": 60})
	var inv: Investigatore = Investigatore.da_dizionario(dati, _amb)
	var p: Partita = Partita.nuova(_avventura(), _amb, [inv], Dadi.new(2))
	inv.spunte = {"Storia": true}
	var dadi_p := Dadi.new(1)
	p.dadi = dadi_p
	dadi_p.prepara([5, 9, 5, 1, 1])
	inv.san = 52
	p.applica([{"finale": "fuga"}], inv)
	var tornate: Array = Archivio.riporta(p, "")
	uguale(tornate.size(), 1, "Dora torna nello schedario")
	var dopo: Dictionary = Schedario.cerca(dati["id"])
	uguale([int(dopo["abilita"]["Storia"]), int(dopo["san"]), dopo["avventure"]], [45, 52, [_avventura()["titolo"]]], "con l'abilita' cresciuta, la Sanita' persa e l'avventura vissuta")
	var di_nuovo: Investigatore = Investigatore.da_dizionario(dopo, _amb)
	uguale([di_nuovo.valore("Storia"), di_nuovo.san], [45, 52], "e la prossima avventura parte da li'")
	# Un pregenerato non entra nello schedario.
	var p3: Partita = Partita.nuova(_avventura(), _amb, [_inv({"nome": "Pregenerato"})], Dadi.new(2))
	p3.applica([{"finale": "fuga"}])
	uguale(Archivio.riporta(p3, "").size(), 0, "i pregenerati restano al modulo")
	# In una campagna il pregenerato diventa un veterano, con la memoria del capitolo.
	var cap1: Dictionary = _avventura()
	cap1["campagna"] = {"id": "oe", "titolo": "Orient Express", "capitolo": "Londra", "numero": 1, "totale": 3, "ricorda": {"fatti": [], "indizi": []}}
	var p4: Partita = Partita.nuova(cap1, _amb, [_inv({"nome": "Smith"})], Dadi.new(2))
	p4.applica([{"finale": "fuga"}])
	var veterani: Array = Archivio.riporta(p4, "", true)
	uguale(veterani.size(), 1, "campagna: il pregenerato entra nello schedario")
	uguale(veterani[0].get("campagne", {}).get("oe", {}).get("capitoli", []), ["Londra"], "campagna: ricorda il capitolo giocato")
	uguale(Archivio.riporta(p4, "", true).size(), 1, "campagna: una seconda chiusura aggiorna, non duplica")
	uguale(Schedario.elenco().filter(func(x): return x.get("nome", "") == "Smith").size(), 1, "campagna: un solo Smith nello schedario")
	var schede_bib: Array = [{"titolo": "Il Faro"}, {"titolo": "OE Parigi", "campagna": {"id": "oe", "titolo": "Orient Express", "capitolo": "Parigi", "numero": 2, "totale": 3}},
		{"titolo": "OE Londra", "campagna": {"id": "oe", "titolo": "Orient Express", "capitolo": "Londra", "numero": 1, "totale": 3}}]
	var vecchie: Array = BibliotecaVista.normalizza([{"titolo": "Orient Express 1: Londra, 1923", "campagna": "Orient Express"}, schede_bib[1].duplicate(true)])
	uguale([vecchie[0]["campagna"]["id"], vecchie[0]["campagna"]["numero"], vecchie[0]["campagna"]["capitolo"]], ["oe", 1, "Londra, 1923"], "biblioteca: un capitolo caricato prima delle campagne si aggancia")
	var voci: Array = BibliotecaVista.voci(schede_bib)
	uguale(voci.size(), 2, "biblioteca: la campagna e' una voce sola")
	uguale(voci.filter(func(v): return v.has("capitoli"))[0]["capitoli"].map(func(c): return c["titolo"]), ["OE Londra", "OE Parigi"], "biblioteca: capitoli in ordine")
	uguale(BibliotecaVista.voci(schede_bib, "oe").size(), 2, "biblioteca: dentro la campagna i suoi capitoli")
	uguale(BibliotecaVista.veterani_di(schede_bib[2], Schedario.disponibili()), ["Smith"], "biblioteca: chi ha gia' giocato il capitolo")
	DirAccess.remove_absolute(file)
	if not copia_vecchia.is_empty():
		var f := FileAccess.open(Schedario.FILE, FileAccess.WRITE)
		f.store_string(copia_vecchia)


func _prove_riassunto() -> void:
	var a: Investigatore = _inv({"nome": "Ada"})
	var p: Partita = Partita.nuova(_avventura(), _amb, [a], Dadi.new(1))
	p.muovi(a, "cucina")
	p.applica([{"testo": "Un odore di zolfo sale dalla botola."}, {"indizio": "graffi"}], a)
	a.pf = a.pf_max - 3
	var t: String = Riassunto.di(p)
	uguale(t.contains("Giorno 1, ore 21:02"), true, "dove e quando")
	uguale(t.contains("zolfo"), true, "gli ultimi passi del racconto")
	uguale(t.contains("Indizi raccolti: 1"), true, "gli indizi")
	uguale(t.contains("Ada: %d Punti Ferita su %d" % [a.pf, a.pf_max]), true, "come stanno")
	p.applica([{"finale": "fuga"}], a)
	uguale(Riassunto.di(p), "", "a partita finita non serve")


func _prove_calendario_e_campagna() -> void:
	uguale(Calendario.testo("1923-01-01"), "lunedì 1 gennaio 1923", "il 1 gennaio 1923 era lunedi'")
	uguale(Calendario.testo("1923-01-01", 5), "sabato 6 gennaio 1923", "sabato 6")
	uguale(Calendario.testo("1923-02-27", 2), "giovedì 1 marzo 1923", "il 1923 non e' bisestile")
	uguale(Calendario.testo("1924-02-28", 1), "venerdì 29 febbraio 1924", "il 1924 si'")
	uguale(Calendario.testo("1893-03-10"), "venerdì 10 marzo 1893", "anche prima del 1970")
	var av: Dictionary = _avventura()
	av["inizio"]["data"] = "1923-01-01"
	av["inizio"]["ora"] = "22:00"
	av["campagna"] = {"id": "oe", "capitolo": "Londra", "ricorda": {"fatti": ["smith_incontrato"], "indizi": ["graffi"]}}
	av["azioni"].append({"id": "chiedi_al_giornale", "luogo": "", "etichetta": "Chiedi", "minuti": 10, "una_al_giorno": true, "esiti": {"sempre": [{"fatto": "chiesto"}]}})
	var a: Investigatore = _inv({"nome": "Ada"})
	var p: Partita = Partita.nuova(av, _amb, [a], Dadi.new(1))
	uguale([p.giorno(), p.data_testo()], [1, "lunedì 1 gennaio 1923"], "primo giorno")
	p.avanza_tempo(150)
	uguale([p.giorno(), p.ora(), p.data_testo()], [2, "00:30", "martedì 2 gennaio 1923"], "a mezzanotte cambia la data")
	uguale(p.valuta({"giorno_settimana": ["martedì"]}), true, "condizione sul giorno della settimana")
	uguale(p.valuta({"dopo": [2, "00:00"]}) and p.valuta({"prima": [3, "19:00"]}), true, "condizioni dopo e prima")
	p.applica([{"aspetta_fino": [3, "19:30"]}], a)
	uguale([p.giorno(), p.ora()], [3, "19:30"], "si aspetta fino a mercoledi' sera")
	p.applica([{"aspetta_fino": [2, "10:00"]}], a)
	uguale(p.ora(), "19:30", "aspettare un momento passato non fa tornare indietro")
	# L'avventura di prova manda la cosa all'attacco dopo un po': qui non serve.
	p.scontro_richiesto = ""
	var conta: Callable = func(): return p.azioni_disponibili(a).filter(func(x): return x["id"] == "chiedi_al_giornale").size()
	uguale(conta.call(), 1, "azione una al giorno disponibile")
	p.esegui("chiedi_al_giornale", a)
	uguale(conta.call(), 0, "fatta oggi")
	p.applica([{"aspetta_fino": [4, "09:00"]}], a)
	p.scontro_richiesto = ""
	uguale(conta.call(), 1, "il giorno dopo si puo' rifare")
	# Memoria di campagna: il capitolo dopo riparte da qui.
	p.fatti["smith_incontrato"] = true
	p.fatti["dettaglio"] = true
	p.indizi["graffi"] = {"chi": "Ada", "minuti": 5}
	p.indizi["peli"] = {"chi": "Ada", "minuti": 5}
	p.applica([{"finale": "fuga"}], a)
	var m: Dictionary = a.campagne["oe"]
	uguale([m["capitoli"], m["fatti"], m["taccuino"].keys()], [["Londra"], ["smith_incontrato"], ["graffi"]], "si ricordano solo i fatti e gli indizi scelti")
	var dopo: Investigatore = Investigatore.da_dizionario(a.in_dizionario(), _amb)
	var av2: Dictionary = _avventura()
	av2["campagna"] = {"id": "oe", "capitolo": "Parigi"}
	av2["indizi"].erase("graffi")
	var p2: Partita = Partita.nuova(av2, _amb, [dopo], Dadi.new(1))
	uguale(p2.fatti.has("smith_incontrato") and not p2.fatti.has("dettaglio"), true, "a Parigi si sa di aver incontrato Smith")
	uguale(p2.indizi.has("graffi") and p2.avventura["indizi"]["graffi"]["titolo"] != "", true, "e il taccuino del capitolo prima e' tra gli indizi")
	var p3: Partita = Partita.nuova(_avventura(), _amb, [Investigatore.da_dizionario(a.in_dizionario(), _amb)], Dadi.new(1))
	uguale(p3.fatti.has("smith_incontrato"), false, "un'avventura fuori campagna non ne sa niente")


func _prove_personaggi() -> void:
	var av: Dictionary = _avventura()
	av["png"] = {"smith": {"nome": "Prof. Smith", "ruolo": "Amico", "ritratto": "immagini/png/smith.jpg", "descrizione": "Un vecchio amico.",
		"note": [{"se": {"fatto": "smascherato"}, "testo": "Non era lui."}]}, "beddows": {"nome": "Beddows"}}
	av["campagna"] = {"id": "oe", "capitolo": "Londra", "ricorda": {"fatti": [], "indizi": []}}
	var a: Investigatore = _inv({"nome": "Ada"})
	var p: Partita = Partita.nuova(av, _amb, [a], Dadi.new(1))
	uguale(p.personaggi().size(), 0, "nessuno incontrato all'inizio")
	p.applica([{"incontra": ["smith", "nessuno"]}], a)
	p.avanza_tempo(10)
	p.applica([{"incontra": "beddows"}, {"incontra": "smith"}], a)
	var elenco: Array = p.personaggi()
	uguale(elenco.map(func(x): return x["nome"]), ["Prof. Smith", "Beddows"], "in ordine di incontro, senza doppioni")
	uguale(elenco[0]["testo"], "Un vecchio amico.", "descrizione")
	p.fatti["smascherato"] = true
	uguale(p.personaggi()[0]["testo"], "Un vecchio amico. Non era lui.", "le note si aggiungono quando si avverano")
	uguale(p.diario.filter(func(v): return v["tipo"] == "incontro").size(), 2, "un rigo nel racconto per ogni nuovo personaggio")
	var copia: Partita = Partita.da_dizionario(p.in_dizionario(), av, _amb)
	uguale(copia.personaggi().size(), 2, "si ricordano riprendendo la partita")
	p.applica([{"finale": "fuga"}], a)
	var av2: Dictionary = _avventura()
	av2["campagna"] = {"id": "oe", "capitolo": "Parigi"}
	var p2: Partita = Partita.nuova(av2, _amb, [Investigatore.da_dizionario(a.in_dizionario(), _amb)], Dadi.new(1))
	uguale(p2.personaggi().map(func(x): return x["nome"]), ["Prof. Smith", "Beddows"], "e passano al capitolo dopo della campagna")
	uguale(p2.personaggi()[0]["campagna"], true, "segnati come conosciuti prima")
	# Il volto: foto in base64 salvata con l'investigatore.
	var im := Image.create(300, 200, false, Image.FORMAT_RGB8)
	im.fill(Color(0.5, 0.3, 0.2))
	var foto: String = Volto.prepara_foto(im.save_png_to_buffer())
	uguale(foto.length() > 100, true, "foto preparata")
	var t: Texture2D = Volto.da_foto(foto)
	uguale([t.get_width(), t.get_height()], [256, 256], "quadrata, 256 punti")
	a.foto = foto
	uguale(Investigatore.da_dizionario(a.in_dizionario(), _amb).foto == foto, true, "la foto resta all'investigatore")
	var tondo: Texture2D = Volto.ritaglia(t, Vector2(40, 50))
	var px: Image = tondo.get_image()
	uguale([px.get_pixel(0, 0).a, px.get_pixel(20, 25).a > 0.9], [0.0, true], "ritaglio ovale: angoli trasparenti, centro pieno")
	uguale(Volto.iniziali("Julius Arthur Smith"), "JS", "iniziali")
	# Pagine del racconto: l'algoritmo non lascia righe sole nella pagina dopo
	# (provato nelle schermate); qui si controlla la chiave dei ritratti della stanza.
	uguale(Pacchetto.chiave_volto("immagini/png/smith.jpg"), "volto_smith", "chiave del ritratto nella stanza")


## Sorteggio del colpevole a inizio partita, condizioni sull'ora del giorno,
## chi viene rimesso in piedi dopo una cattura.
func _prove_sorteggi() -> void:
	var visti: Dictionary = {}
	for seme in range(1, 40):
		var av: Dictionary = _avventura()
		av["sorteggi"] = [{"id": "colpevole", "tra": ["a", "b", "c"]}]
		var p: Partita = Partita.nuova(av, _amb, [_inv({"nome": "Ada"})], Dadi.new(seme))
		var accesi: Array = ["a", "b", "c"].filter(func(x): return p.fatti.has("colpevole_" + x))
		uguale(accesi.size(), 1, "un solo colpevole per partita")
		visti[accesi[0]] = true
	uguale(visti.size(), 3, "tutti i sospettati possono essere il colpevole")
	var av2: Dictionary = _avventura()
	av2["inizio"]["ora"] = "22:00"
	var ada: Investigatore = _inv({"nome": "Ada"})
	var q: Partita = Partita.nuova(av2, _amb, [ada], Dadi.new(1))
	uguale(q.valuta({"ora_tra": ["21:00", "23:00"]}), true, "ora del giorno dentro l'intervallo")
	uguale(q.valuta({"ora_tra": ["08:00", "12:00"]}), false, "fuori dall'intervallo")
	uguale(q.valuta({"ora_tra": ["21:30", "02:00"]}), true, "intervallo che scavalca la mezzanotte")
	q.avanza_tempo(24 * 60)
	uguale(q.valuta({"ora_tra": ["21:00", "23:00"]}), true, "vale ogni giorno")
	ada.pf = 0
	ada.svenuto = true
	q.applica([{"rinvieni": true}], ada)
	uguale([ada.svenuto, ada.pf], [false, 1], "rinvieni rimette in piedi con un punto ferita")


## Azioni nascoste: niente pulsante, si scoprono riflettendo o scrivendole.
func _prove_indagine_libera() -> void:
	var av: Dictionary = _avventura()
	var luogo: String = av["inizio"]["luogo"]
	av["azioni"].append({"id": "cenere", "luogo": luogo, "etichetta": "Fruga nella cenere", "minuti": 5, "nascosta": true,
		"suggerimento": "Nel caminetto non e' tutta legna.", "esiti": {"sempre": [{"fatto": "cenere_vista"}]}})
	av["azioni"].append({"id": "botola", "luogo": luogo, "etichetta": "Apri la botola", "minuti": 5, "nascosta": true, "importante": true,
		"suggerimento": "Il tappeto copre qualcosa.", "esiti": {"sempre": [{"fatto": "botola_aperta"}]}})
	var ada: Investigatore = _inv({"nome": "Ada"})
	var p: Partita = Partita.nuova(av, _amb, [ada], Dadi.new(3))
	p.scontro_richiesto = ""
	var ids: Callable = func(elenco: Array) -> Array: return elenco.map(func(a): return a["id"])
	uguale(ids.call(p.azioni_visibili(ada)).has("cenere"), true, "indagine guidata: si vede tutto")
	p.indagine_libera = true
	uguale(ids.call(p.azioni_visibili(ada)).has("cenere"), false, "indagine libera: l'azione nascosta non ha pulsante")
	uguale(ids.call(p.azioni_disponibili(ada)).has("cenere"), true, "ma resta possibile scriverla")
	uguale(p.da_scoprire(ada), 2, "il gioco sa che qui c'e' ancora qualcosa")
	uguale(ids.call(p.azioni_visibili(ada)).has("_rifletti"), true, "si puo' riflettere")
	p.applica([{"rifletti": true}], ada)
	uguale(ids.call(p.azioni_visibili(ada)).has("botola"), true, "l'azione importante si mostra al primo tiro Idea")
	p.applica([{"rifletti": true}], ada)
	uguale([p.suggerite.has("cenere"), ids.call(p.azioni_visibili(ada)).has("cenere")], [true, false], "l'altra prima da' solo il suggerimento")
	p.applica([{"rifletti": true}], ada)
	uguale(ids.call(p.azioni_visibili(ada)).has("cenere"), true, "poi si mostra")
	var q: Partita = Partita.nuova(av, _amb, [_inv({"nome": "Bea"})], Dadi.new(3))
	q.scontro_richiesto = ""
	q.indagine_libera = true
	q.esegui("cenere", q.gruppo[0])
	uguale(q.fatti.has("cenere_vista"), true, "scritta al Custode IA, l'azione nascosta si fa")
	var r: Partita = Partita.da_dizionario(q.in_dizionario(), av, _amb)
	uguale([r.indagine_libera, r.scoperte.has("cenere")], [true, true], "la modalita' e le scoperte si salvano")
	# Tiri a voce: spariscono i pulsanti col tiro, restano gli altri.
	var av2: Dictionary = _avventura()
	av2["azioni"].append({"id": "cassetto", "luogo": luogo, "etichetta": "Fruga nel cassetto", "minuti": 5,
		"prova": {"abilita": ["Individuare"], "difficolta": "normale"}, "esiti": {"successo": [{"fatto": "cassetto"}]}})
	av2["azioni"].append({"id": "sedia", "luogo": luogo, "etichetta": "Siediti", "minuti": 5, "esiti": {"sempre": [{"fatto": "seduto"}]}})
	var s: Partita = Partita.nuova(av2, _amb, [_inv({"nome": "Cleo"})], Dadi.new(3))
	s.scontro_richiesto = ""
	s.tiri_a_voce = true
	var cleo: Investigatore = s.gruppo[0]
	uguale([ids.call(s.azioni_visibili(cleo)).has("cassetto"), ids.call(s.azioni_visibili(cleo)).has("sedia")], [false, true], "tiri a voce: il tiro non ha pulsante, il resto si'")
	uguale(ids.call(s.azioni_visibili(cleo)).has("_rifletti"), false, "tiri a voce: niente tiro Idea")
	var esito: Dictionary = TestoLibero.applica(s, cleo, "apro il cassetto", {"tipo": "azione", "id": "cassetto"})
	uguale([esito["tipo"], s.fatti.has("cassetto"), ids.call(s.azioni_visibili(cleo)).has("cassetto")], ["scoperta", false, true], "scritta, il Custode chiede il tiro e l'azione compare")
	var s2: Partita = Partita.da_dizionario(s.in_dizionario(), av2, _amb)
	uguale([s2.tiri_a_voce, ids.call(s2.azioni_visibili(s2.gruppo[0])).has("cassetto")], [true, true], "i tiri a voce si salvano")


## L'attrezzatura giusta da' un dado bonus all'abilita' che aiuta.
func _prove_equipaggiamento() -> void:
	var ada: Investigatore = _inv({"nome": "Ada", "oggetti": ["Torcia elettrica", "Corda di canapa"]})
	var p: Partita = Partita.nuova(_avventura(), _amb, [ada], Dadi.new(5))
	uguale(p.oggetto_utile(ada, "Individuare"), "Torcia elettrica", "la torcia aiuta a vedere")
	uguale(p.oggetto_utile(ada, "Scalare"), "Corda di canapa", "la corda aiuta ad arrampicarsi")
	uguale(p.oggetto_utile(ada, "Persuadere"), "", "nessun oggetto aiuta a persuadere")
	var av: Dictionary = _avventura()
	av["equipaggiamento"] = {"amuleto": {"abilita": ["POT"]}}
	var bea: Investigatore = _inv({"nome": "Bea", "oggetti": ["Amuleto di giada"]})
	var q: Partita = Partita.nuova(av, _amb, [bea], Dadi.new(5))
	uguale(q.oggetto_utile(bea, "POT"), "Amuleto di giada", "il modulo aggiunge i suoi oggetti utili")


func _prove_bestiario() -> void:
	var indice: Dictionary = {"ghoul": {"nome": "Ghoul"}, "servitore": {"nome": "Servitore di Gla'aki"}, "shoggoth": {"nome": "Shoggoth"}, "shoggoth_sovrano": {"nome": "Shoggoth Sovrano"}}
	uguale(Bestiario.trova(indice, "Servitore di Gla'aki"), "servitore", "bestiario: nome esatto")
	uguale(Bestiario.trova(indice, "Lo Shoggoth Sovrano del pozzo"), "shoggoth_sovrano", "bestiario: vince la voce piu' lunga")
	uguale(Bestiario.trova(indice, "GHOUL del cimitero"), "ghoul", "bestiario: senza maiuscole")
	uguale(Bestiario.trova(indice, "Malvivente"), "", "bestiario: nessuna voce")
	uguale(Bestiario.da_file({"modulo.json": PackedByteArray()}), {}, "uno zip di modulo non e' un bestiario")
	uguale(TestoLibero._pulito(null), "", "testo libero: un null dell'IA non diventa <null>")
	uguale(snappedf(Prove.probabilita(50), 0.01), 0.5, "probabilita': 50 su d100")
	uguale(snappedf(Prove.probabilita(50, Prove.ARDUO), 0.01), 0.25, "probabilita': Arduo dimezza")
	uguale(Prove.probabilita(50, Prove.NORMALE, 1) > 0.7, true, "probabilita': il dado bonus aiuta")
	uguale(Prove.probabilita(50, Prove.NORMALE, 0, 1) < 0.3, true, "probabilita': il dado penalita' ostacola")
	var cia := CustodeIA.new()
	cia.modello = "gemini-2.5-flash"
	uguale(cia._configurazione_gemini()["thinkingConfig"], {"thinkingBudget": 0}, "Gemini Flash: niente ragionamento pagato")
	cia.modello = "gemini-2.5-pro"
	uguale(cia._configurazione_gemini()["thinkingConfig"], {"thinkingBudget": 128}, "Gemini Pro: ragionamento al minimo")
	cia.modello = "gemini-2.0-flash"
	uguale(cia._configurazione_gemini().has("thinkingConfig"), false, "Gemini 2.0: nessuna impostazione di ragionamento")
	cia.free()
	uguale(TestoLibero._pulito("  Ecco.  "), "Ecco.", "testo libero: spazi tolti")


func _prove_incantesimi_in_scontro() -> void:
	uguale(_amb.dati["grimorio"].size() > 80, true, "il grimorio e' completo")
	for nome in _amb.dati["grimorio"]:
		var inc: Dictionary = _amb.dati["grimorio"][nome]
		if not inc.has("descrizione") or str(inc["descrizione"]).is_empty():
			uguale(nome, "", "ogni incantesimo ha una descrizione")
	# Un cultista che lancia incantesimi contro gli investigatori.
	var av: Dictionary = _avventura()
	av["creature"]["cultista"] = {"nome": "Cultista", "caratteristiche": {"FOR": 50, "COS": 50, "TAG": 50, "DES": 50, "POT": 90}, "pf_max": 10, "pm_max": 40,
		"abilita": {"Combattere (Rissa)": 40}, "danno": "1D3", "incantesimi": ["Incapacitare", "Respiro del Profondo", "Instillare Paura"], "probabilita_incantesimo": 1.0}
	av["scontri"]["rito"] = {"creature": [{"tipo": "cultista", "numero": 1}]}
	var lanci: int = 0
	var effetti: int = 0
	for seme in range(12):
		var ada: Investigatore = _inv({"nome": "Ada"})
		ada.caratteristiche["POT"] = 20
		var p: Partita = Partita.nuova(av, _amb, [ada], Dadi.new(100 + seme))
		var s: Scontro = Scontro.avvia(p, "rito")
		var k: int = 0
		while not s.finito and k < 300:
			k += 1
			var op: Array = s.opzioni()
			s.scegli(op[0] if not op.is_empty() else {})
			if not s.immobili.is_empty() or not s.tormenti.is_empty():
				effetti += 1
		for v in p.diario:
			if str(v.get("testo", "")).contains("Cultista lancia"):
				lanci += 1
		uguale(k < 300, true, "lo scontro col cultista finisce (seme %d)" % seme)
	uguale(lanci > 0, true, "il cultista lancia incantesimi")
	uguale(effetti > 0, true, "gli incantesimi del cultista hanno effetto")
	# Un investigatore che tormenta e incapacita.
	var av2: Dictionary = _avventura()
	av2["creature"]["debole"] = {"nome": "Ghoul", "caratteristiche": {"FOR": 50, "COS": 50, "TAG": 50, "DES": 30, "POT": 5}, "pf_max": 30, "abilita": {"Combattere (Rissa)": 5}, "danno": "1D3"}
	av2["scontri"]["uno"] = {"creature": [{"tipo": "debole", "numero": 2}]}
	var bea: Investigatore = _inv({"nome": "Bea"})
	bea.caratteristiche["POT"] = 99
	bea.pm = 30
	bea.incantesimi = ["Incapacitare", "Segno Rosso"]
	bea.incantesimi_provati = ["Incapacitare", "Segno Rosso"]
	var p2: Partita = Partita.nuova(av2, _amb, [bea], Dadi.new(7))
	var s2: Scontro = Scontro.avvia(p2, "uno")
	var opzioni_segno: Array = s2.opzioni().filter(func(o): return o.get("incantesimo", "") == "Segno Rosso")
	uguale(opzioni_segno.size(), 1, "un incantesimo ad area ha una sola opzione")
	s2.scegli(s2.opzioni().filter(func(o): return o.get("incantesimo", "") == "Incapacitare")[0])
	uguale(s2.immobili.size() + (1 if s2.finito else 0) >= 1, true, "Incapacitare immobilizza la creatura")
	# Cantico di Thoth: dado bonus al tiro successivo.
	var cleo: Investigatore = _inv({"nome": "Cleo"})
	cleo.caratteristiche["POT"] = 99
	cleo.pm = 20
	cleo.incantesimi = ["Cantico di Thoth"]
	cleo.incantesimi_provati = ["Cantico di Thoth"]
	var p3: Partita = Partita.nuova(_avventura(), _amb, [cleo], Dadi.new(4))
	p3.applica([{"lancia": "Cantico di Thoth"}], cleo)
	uguale(cleo.has_meta("dado_bonus_magia"), true, "Cantico di Thoth prepara un dado bonus")
	# Dal testo libero: l'IA riconosce l'incantesimo, il gioco lo applica.
	var dora: Investigatore = _inv({"nome": "Dora"})
	dora.caratteristiche["POT"] = 99
	dora.pm = 10
	dora.incantesimi = ["Tutela della Carne", "Dominare"]
	dora.incantesimi_provati = ["Tutela della Carne"]
	var p4: Partita = Partita.nuova(_avventura(), _amb, [dora], Dadi.new(5))
	var r4: Dictionary = TestoLibero.applica(p4, dora, "mi proteggo con la tutela", {"tipo": "incantesimo", "nome": "tutela della carne", "testo": "Dora traccia segni sulla pelle."})
	uguale(r4.get("tipo", ""), "incantesimo", "testo libero: incantesimo lanciato")
	uguale(dora.pm, 8, "testo libero: costo pagato")
	uguale(dora.armatura > 0, true, "testo libero: effetto applicato")
	uguale(TestoLibero.applica(p4, dora, "domino la guardia", {"tipo": "incantesimo", "nome": "Dominare"}).get("tipo", ""), "solo_testo", "incantesimo da scontro fuori dagli scontri")
	uguale(TestoLibero.applica(p4, dora, "lancio Avvizzire", {"tipo": "incantesimo", "nome": "Avvizzire"}).get("tipo", ""), "impossibile", "incantesimo sconosciuto")


func _prove_effetti_tenebre() -> void:
	var eva: Investigatore = _inv({"nome": "Eva"})
	eva.pm = 1
	var pf: int = eva.pf
	var p: Partita = Partita.nuova(_avventura(), _amb, [eva], Dadi.new(3))
	p.applica([{"miti_cthulhu": 2, "chi": "attivo"}], eva)
	uguale(eva.valore("Miti di Cthulhu"), 2, "effetto miti_cthulhu")
	p.applica([{"pm": -2, "chi": "attivo"}], eva)
	uguale([eva.pm, eva.pf], [0, pf - 1], "Punti Magia che mancano pagati in Punti Ferita")
	# Chi vuole prigionieri tramortisce invece di uccidere.
	var av: Dictionary = _avventura()
	av["creature"]["bruto"] = {"nome": "Bruto", "caratteristiche": {"FOR": 99, "COS": 99, "TAG": 99, "DES": 99, "POT": 50}, "pf_max": 40,
		"abilita": {"Combattere (Rissa)": 99}, "danno": "10D10", "speciali": {"cattura": true}}
	av["scontri"]["botte"] = {"creature": [{"tipo": "bruto", "numero": 1}]}
	var ugo: Investigatore = _inv({"nome": "Ugo"})
	var p2: Partita = Partita.nuova(av, _amb, [ugo], Dadi.new(5))
	var s2: Scontro = Scontro.avvia(p2, "botte")
	var k: int = 0
	while not s2.finito and k < 50:
		k += 1
		var op: Array = s2.opzioni()
		s2.scegli(op.filter(func(o): return o.get("azione", "") == "passa" or o.has("risposta"))[0] if not op.is_empty() else {})
	uguale(ugo.morto, false, "la cattura non uccide")


func _prove_tiri_nascosti() -> void:
	var av: Dictionary = {"id": "nascosti", "titolo": "Nascosti", "inizio": {"luogo": "salotto", "ora": "10:00"},
		"luoghi": {"salotto": {"nome": "Salotto"}},
		"azioni": [{"id": "osserva", "luogo": "salotto", "etichetta": "Osserva il maggiordomo", "minuti": 5, "ritentabile": true,
				"prova": {"abilita": ["Psicologia"]}, "esiti": {"successo": [{"testo": "Mente sul cassetto."}]}},
			{"id": "cerca", "luogo": "salotto", "etichetta": "Cerca nel cassetto", "minuti": 5,
				"prova": {"abilita": ["Individuare"]}, "esiti": {"successo": [{"indizio": "chiave"}]}}],
		"indizi": {"chiave": {"titolo": "Una chiave", "testo": "Una chiave."}}}
	var visti: Dictionary = {}
	for seme in range(1, 60):
		var a: Investigatore = _inv({"nome": "Ada"})
		var b: Investigatore = _inv({"nome": "Bruno"})
		var p: Partita = Partita.nuova(av, _amb, [a, b], Dadi.new(seme))
		var r: Dictionary = p.esegui("osserva", a)
		var tiro: Dictionary = p.diario.filter(func(v): return v["tipo"] == "tiro").back()
		var priv: Array = p.impressioni(a)
		if r["prova"]["riuscito"]:
			visti["riuscito"] = priv.size() == 1 and priv[0]["testo"] == "Mente sul cassetto." and not a.spunte.has("Psicologia") and p.spunte_nascoste.get("Ada", []).has("Psicologia")
		elif r["prova"]["livello"] == Prove.DISASTRO or int(r["prova"]["tiro"]) >= 90:
			visti["grave"] = priv.size() == 1 and _amb.dati["tiri_nascosti"]["Psicologia"]["inganno"].has(priv[0]["testo"])
		else:
			visti["fallito"] = priv.size() == 1 and priv[0]["testo"] == _amb.dati["tiri_nascosti"]["Psicologia"]["neutro"]
		visti["senza_numeri"] = visti.get("senza_numeri", true) and tiro["testo"] == "Ada studia con attenzione chi ha davanti." and p.in_sospeso.is_empty()
		visti["altri_no"] = visti.get("altri_no", true) and p.impressioni(b).is_empty()
		if not priv.is_empty() and not visti.has("racconta"):
			p.racconta(priv[0]["indice"], a)
			visti["racconta"] = p.diario.back()["testo"].begins_with("Ada racconta: ") and str(p.diario.back().get("privato", "")).is_empty()
	uguale([visti.get("riuscito"), visti.get("fallito"), visti.get("grave"), visti.get("senza_numeri"), visti.get("altri_no"), visti.get("racconta")],
		[true, true, true, true, true, true], "tiro nascosto: vero se riesce, vago se fallisce, falso se fallisce di molto")
	# Un indizio o un documento non si perdono per un tiro fallito: si riprova.
	var riprovato: bool = false
	for seme in range(1, 40):
		var pp: Partita = Partita.nuova(av, _amb, [_inv({"nome": "Dino"})], Dadi.new(seme))
		var esito: Dictionary = pp.esegui("cerca", pp.gruppo[0])
		if esito.get("in_sospeso", false):
			pp.accetta_sospeso()
		if not esito["prova"]["riuscito"]:
			riprovato = pp.azioni_disponibili(pp.gruppo[0]).any(func(x): return x["id"] == "cerca")
			break
	uguale(riprovato, true, "fallito l'indizio, l'azione si puo' ritentare")
	var p2: Partita = Partita.nuova(av, _amb, [_inv({"nome": "Cleo"})], Dadi.new(3))
	var cerca: Dictionary = av["azioni"][1]
	uguale([p2.tiro_nascosto(av["azioni"][0], "Psicologia"), p2.tiro_nascosto(cerca, "Individuare"), p2.tiro_nascosto(av["azioni"][0], "Persuadere")],
		[true, false, false], "gli indizi chiave restano aperti, e le abilita' sociali pure")


func _prove_scena_privata() -> void:
	var av: Dictionary = {"id": "cattura", "titolo": "Cattura", "inizio": {"luogo": "bosco", "ora": "10:00"},
		"luoghi": {"bosco": {"nome": "Bosco", "uscite": [{"verso": "radura", "minuti": 10}]}, "radura": {"nome": "Radura", "uscite": [{"verso": "bosco", "minuti": 10}]},
			"prigione": {"nome": "Prigione", "segreto": true}},
		"scontri": {"agguato": {"sconfitta": [{"scena_privata": true}, {"fatto": "catturati"}, {"sposta": "prigione", "chi": "tutti"}, {"testo": "Vi risvegliate legati."}]}}}
	var a: Investigatore = _inv({"nome": "Ada"})
	var b: Investigatore = _inv({"nome": "Bruno"})
	var p: Partita = Partita.nuova(av, _amb, [a, b], Dadi.new(4))
	p.muovi(a, "radura", false)
	p.scontro_richiesto = "agguato"
	p.chiudi_scontro("sconfitta", [a])
	var ultima: Dictionary = p.diario.filter(func(v): return v["tipo"] == "narrazione").back()
	uguale([p.luogo_di(a), p.luogo_di(b), str(ultima.get("privato", "")), Partita.destinatari(str(ultima.get("privato", "")))],
		["prigione", "bosco", "S:Ada", ["Ada"]], "catturato da solo: solo lui in prigione, e la scena e' sua")
	var p2: Partita = Partita.nuova(av, _amb, [_inv({"nome": "Cleo"}), _inv({"nome": "Dino"})], Dadi.new(4))
	p2.scontro_richiesto = "agguato"
	p2.chiudi_scontro("sconfitta", p2.gruppo)
	uguale(str(p2.diario.back().get("privato", "")), "", "catturati tutti: niente da nascondere")
	av["scontri"]["bottino"] = {"vittoria": [{"oggetto": "Chiave"}]}
	p2.scontro_richiesto = "bottino"
	p2.chiudi_scontro("vittoria", p2.gruppo)
	uguale(p2.gruppo[0].oggetti.has("Chiave") or p2.gruppo[1].oggetti.has("Chiave"), true, "il bottino di uno scontro vinto lo raccoglie qualcuno")


func _prove_sonno() -> void:
	var av: Dictionary = {"id": "sonno", "titolo": "Sonno", "inizio": {"luogo": "piazza", "ora": "22:00"},
		"dormire": {"luoghi": {"albergo": "letto"}, "zone_fortuna": ["bosco"]},
		"luoghi": {"piazza": {"nome": "Piazza", "uscite": [{"verso": "albergo", "minuti": 10}, {"verso": "radura", "minuti": 30}]},
			"albergo": {"nome": "Albergo", "uscite": [{"verso": "piazza", "minuti": 10}]},
			"radura": {"nome": "Radura", "zona": "bosco", "uscite": [{"verso": "piazza", "minuti": 30}]}}}
	var a: Investigatore = _inv({"nome": "Ada"})
	var p: Partita = Partita.nuova(av, _amb, [a], Dadi.new(2))
	var ids := func(): return p.azioni_disponibili(a).map(func(x): return x["id"])
	uguale([p.ore_sveglio(a), p.stanchezza(a), ids.call().has("_dormi")], [15, 0, false], "in piazza non si dorme")
	p.impegna([a], 4 * 60, a)
	uguale(p.stanchezza(a), 1, "dopo diciotto ore si e' stanchi")
	a.pf -= 2
	p.muovi(a, "albergo")
	uguale(ids.call().has("_dormi"), true, "in albergo si dorme")
	p.esegui("_dormi", a)
	uguale([p.ora_di(a), p.stanchezza(a), a.pf == a.pf_max - 1], ["07:00", 0, true], "si dorme fino alle 7, riposati, un PF in piu'")
	var b: Investigatore = _inv({"nome": "Bea"})
	var p2: Partita = Partita.nuova(av, _amb, [b], Dadi.new(2))
	p2.muovi(b, "radura")
	b.pf -= 2
	p2.esegui("_dormi", b)
	uguale([p2.stanchezza(b), b.pf == b.pf_max - 2], [0, true], "all'addiaccio si riposa ma non si guarisce")


func _prove_scene() -> void:
	var av: Dictionary = {"id": "scene", "titolo": "Scene", "inizio": {"luogo": "molo", "ora": "10:00"},
		"scene": {"mare": {"titolo": "Il mare", "file": "immagini/scene/mare.jpg"}, "torre": {"titolo": "La torre", "file": "t.jpg"}},
		"luoghi": {"molo": {"nome": "Molo", "scena": "mare", "uscite": [{"verso": "torre", "minuti": 5}]},
			"torre": {"nome": "Torre", "scena": "torre", "uscite": [{"verso": "molo", "minuti": 5}]}}}
	var a: Investigatore = _inv({"nome": "Ada"})
	var p: Partita = Partita.nuova(av, _amb, [a], Dadi.new(2))
	uguale(p.scena_per(a).get("titolo", ""), "Il mare", "la scena del luogo di partenza")
	p.muovi(a, "torre")
	uguale(p.scena_per(a).get("titolo", ""), "La torre", "la scena alla prima visita")
	p.muovi(a, "molo")
	uguale(p.scena_per(a), {}, "lasciato il luogo la scena sparisce e non torna")
	p.applica([{"scena": "mare"}], a)
	uguale(p.scena_per(a).get("titolo", ""), "Il mare", "un effetto puo' mostrare una scena")


func _prove_mente() -> void:
	var av: Dictionary = {"id": "mente", "titolo": "Mente", "inizio": {"luogo": "sala", "ora": "10:00"},
		"luoghi": {"sala": {"nome": "Sala", "descrizione": "Una sala luminosa.", "uscite": [{"verso": "cantina", "minuti": 1}]},
			"cantina": {"nome": "Cantina", "descrizione": "Una cantina umida piena di ragnatele.", "uscite": [{"verso": "sala", "minuti": 1}]}},
		"scontri": {"s": {"creature": [{"tipo": "ghoul"}]}}, "creature": {"ghoul": {"nome": "Ghoul"}}}
	var a: Investigatore = _inv({"nome": "Ada", "car": {"POT": 99}})
	a.san = 99
	var p: Partita = Partita.nuova(av, _amb, [a], Dadi.new(5))
	a.fobie = ["Aracnofobia: paura dei ragni"]
	uguale(p.penalita_mente(a), 0, "nella sala nessun ragno")
	p.muovi(a, "cantina")
	uguale(p.penalita_mente(a), 1, "in cantina l'aracnofobia pesa")
	uguale(p.impressioni(a).any(func(x): return str(x["testo"]).contains("aracnofobia")), true, "lo sa solo lui")
	# Abituarsi: la stessa fonte non toglie piu' del massimo nello stesso giorno.
	for i in 4:
		p.applica([{"sanita": "1D6/1D6", "chi": "attivo"}, {"scontro": "s"}], a)
		p.scontro_richiesto = ""
	uguale(int(p.abituati["Ada"].values()[0]) <= 6, true, "non oltre 6 punti per lo stesso orrore")
	# Allucinazioni: chi e' pazzo a volte vede cose; la prova di realta' le smaschera.
	a.follia_temporanea = true
	for i in 12:
		p.muovi(a, "sala" if p.luogo_di(a) == "cantina" else "cantina")
	var false_viste: Array = p.diario.filter(func(v): return v.get("allucinazione", false))
	uguale(false_viste.is_empty(), false, "qualcosa che non c'e'")
	a.san = 99
	p._prova_realta(a)
	uguale(p.impressioni(a).any(func(x): return x["smascherata"]), true, "la prova di realta' riuscita le smaschera")


func _prove_scontro_extra() -> void:
	var av: Dictionary = {"id": "sc", "titolo": "Sc", "inizio": {"luogo": "vicolo", "ora": "22:00"},
		"luoghi": {"vicolo": {"nome": "Vicolo", "uscite": []}},
		"creature": {"ghoul": {"nome": "Ghoul", "car": {"FOR": 50, "COS": 50, "TAG": 50, "DES": 50, "POT": 50}, "pf": 30, "danno": "1D6", "abilita": {"Combattere (Rissa)": 40}}},
		"scontri": {"s": {"creature": [{"tipo": "ghoul", "numero": 1}]}}}
	var a: Investigatore = _inv({"nome": "Ada", "abilita": {"Armi da Fuoco (Mitra)": 60, "Armi da Fuoco (Pistola)": 50}})
	a.oggetti = ["Mitra Thompson", "Revolver .38"]
	var p: Partita = Partita.nuova(av, _amb, [a], Dadi.new(9))
	p.applica([{"scontro": "s", "sorpresa": "creature"}], a)
	var s: Scontro = Scontro.avvia(p, "s")
	uguale(s.sorpresi.size(), 1, "il ghoul e' colto di sorpresa")
	var op: Array = s.opzioni()
	uguale(op.any(func(o): return o.get("azione", "") == "raffica"), true, "il mitra puo' sparare a raffica")
	uguale(op.any(func(o): return o.get("azione", "") == "mira"), true, "si puo' prendere la mira")
	var prima: int = s.colpi_rimasti(a, op.filter(func(o): return o.get("azione", "") == "raffica")[0]["arma"])
	s.scegli(op.filter(func(o): return o.get("azione", "") == "raffica")[0])
	uguale(prima - s.colpi_rimasti(a, "Mitra Thompson") >= 3 or s.finito, true, "la raffica consuma almeno tre colpi")


func _prove_inseguimento_auto() -> void:
	var av: Dictionary = {"id": "auto", "titolo": "Auto", "inizio": {"luogo": "strada", "ora": "22:00"},
		"luoghi": {"strada": {"nome": "Strada", "uscite": []}},
		"creature": {"gangster": {"nome": "Gangster", "car": {"FOR": 50, "COS": 50, "TAG": 50, "DES": 50, "POT": 50}, "pf": 12, "abilita": {"Guidare Auto": 50}}},
		"inseguimenti": {"fuga": {"fuga": true, "veicolo": {"nome": "Ford T", "mov": 13, "struttura": 4}, "lunghezza": 6,
			"inseguitori": [{"tipo": "gangster", "numero": 1, "veicolo": {"nome": "Packard", "mov": 14, "struttura": 5}}]}}}
	var a: Investigatore = _inv({"nome": "Ada", "abilita": {"Guidare Auto": 70}})
	var b: Investigatore = _inv({"nome": "Bea", "abilita": {"Armi da Fuoco (Pistola)": 60}})
	b.oggetti = ["Revolver .38"]
	var p: Partita = Partita.nuova(av, _amb, [a, b], Dadi.new(3))
	var s: Inseguimento = Inseguimento.avvia(p, "fuga")
	var noi: Array = s.partecipanti.filter(func(v): return not v["creatura"])
	uguale([noi.size(), noi[0]["chi"].nome, noi[0]["veicolo"]["nome"]], [1, "Ada", "Ford T"], "in macchina guida chi e' piu' bravo, gli altri sono a bordo")
	uguale(s._voce("Bea") == noi[0], true, "Bea e' passeggera")
	var giri: int = 0
	while not s.finito and giri < 40:
		var op: Array = s.opzioni()
		var spara: Array = op.filter(func(o): return o.get("azione", "") == "spara")
		s.scegli(spara[0] if not spara.is_empty() else (op[0] if not op.is_empty() else {"azione": "corri"}))
		giri += 1
	uguale(s.finito, true, "l'inseguimento in auto finisce")


func _prove_tempo_e_orari() -> void:
	var av: Dictionary = {"id": "orari", "titolo": "Orari", "inizio": {"luogo": "piazza", "ora": "17:00", "data": "1925-06-01"},
		"luoghi": {
			"piazza": {"nome": "Piazza", "uscite": [{"verso": "biblioteca", "minuti": 10}, {"verso": "negozio", "minuti": 10}]},
			"biblioteca": {"nome": "Biblioteca", "uscite": [{"verso": "piazza", "minuti": 10}]},
			"negozio": {"nome": "Negozio", "uscite": [{"verso": "piazza", "minuti": 10}],
				"aperto": {"condizione": {"ora_tra": ["09:00", "18:00"]}, "chiuso": "La saracinesca è abbassata."}}},
		"azioni": [{"id": "leggi", "luogo": "biblioteca", "etichetta": "Leggi", "minuti": 120, "esiti": {"sempre": []}},
			{"id": "compra", "luogo": "negozio", "etichetta": "Compra", "minuti": 30, "esiti": {"sempre": []}}]}
	var a: Investigatore = _inv({"nome": "Ada"})
	var b: Investigatore = _inv({"nome": "Bruno"})
	var p: Partita = Partita.nuova(av, _amb, [a, b], Dadi.new(2))
	p.muovi(a, "biblioteca", false)
	p.esegui("leggi", a)
	uguale([p.ora(), p.ora_di(a)], ["17:00", "19:10"], "il mondo aspetta chi e' indietro, Ada e' gia' alle 19:10")
	uguale([p.di_turno(a), p.di_turno(b), p.separati()], [false, true, true], "separati: tocca a chi e' piu' indietro")
	p.muovi(b, "negozio", false)
	uguale(p.ora_di(b), "17:10", "Bruno e' arrivato al negozio alle 17:10")
	uguale(p.diario.any(func(v): return v["tipo"] == "scena" and v["testo"].begins_with("Intanto, Bruno")), true, "cambio di scena nel racconto")
	uguale(p.azioni_disponibili(b).any(func(x): return x["id"] == "compra"), true, "alle 17:10 il negozio e' aperto")
	p.esegui("compra", b)
	uguale([p.ora(), p.di_turno(b)], ["17:40", true], "trenta minuti di Bruno: tocca ancora a lui")
	# Bruno raggiunge Ada: si aspettano, e tornano a un orario solo.
	p.muovi(b, "piazza", false)
	p.muovi(b, "biblioteca", false)
	uguale([p.ora_di(a), p.ora_di(b), p.ora(), p.separati(), p.di_turno(a) and p.di_turno(b)], ["19:10", "19:10", "19:10", false, true], "riuniti: tutti all'orario del piu' avanti")
	# Insieme, un'azione costa il tempo di tutti i presenti.
	p.azioni_fatte.erase("leggi")
	p.esegui("leggi", b)
	uguale([p.ora_di(a), p.ora_di(b)], ["21:10", "21:10"], "insieme si agisce e si aspetta insieme")
	# Un appuntamento non si perde: arrivata l'ora, il gruppo ci va comunque.
	var av3: Dictionary = av.duplicate(true)
	av3["appuntamenti"] = [{"id": "cena", "nome": "La cena", "quando": {}, "giorno": 1, "ora": "18:00", "luogo": "negozio", "arrivo": "È ora di cena."}]
	var d1: Investigatore = _inv({"nome": "Dora"})
	var e1: Investigatore = _inv({"nome": "Elio"})
	var p3: Partita = Partita.nuova(av3, _amb, [d1, e1], Dadi.new(2))
	uguale(p3.testo_appuntamento(p3.prossimo_appuntamento()), "La cena, alle 18:00 (Negozio)", "l'appuntamento si legge con ora e luogo")
	p3.muovi(d1, "biblioteca")
	p3.esegui("leggi", d1)
	uguale([p3.luogo_di(d1), p3.luogo_di(e1), p3.ora_di(e1) >= "18:00", p3.appuntamenti_noti().is_empty()], ["negozio", "negozio", true, true], "all'ora dell'appuntamento ci va tutto il gruppo")
	var c: Investigatore = _inv({"nome": "Cleo"})
	var p2: Partita = Partita.nuova(av, _amb, [c], Dadi.new(2))
	p2.minuti = 120
	p2.sincronizza()
	p2.muovi(c, "negozio")
	uguale(p2.chiuso("negozio"), true, "alle 19:10 il negozio e' chiuso")
	uguale(p2.diario[-1]["testo"].begins_with("La saracinesca è abbassata. Riapre domani alle 9:00"), true, "chiuso: si dice quando riapre")
	var ids: Array = p2.azioni_disponibili(c).map(func(x): return x["id"])
	uguale([ids.has("compra"), ids.has("_aspetta_apertura")], [false, true], "nel luogo chiuso solo l'attesa")
	p2.esegui("_aspetta_apertura", c)
	uguale([p2.giorno(), p2.ora(), p2.chiuso("negozio")], [2, "09:00", false], "si aspetta l'apertura")


## Se l'unico investigatore e' bloccato da un episodio di follia, la
## partita non resta ferma; se restano solo moribondi, finisce.
func _prove_nessuno_agisce() -> void:
	var ada: Investigatore = _inv({"nome": "Ada"})
	var p: Partita = Partita.nuova(_avventura(), _amb, [ada], Dadi.new(3))
	p.scontro_richiesto = ""
	ada.episodio = {"numero": 6, "nome": "Isteria", "turni": 5, "reale": true}
	uguale([ada.puo_agire(), p.ferma()], [false, true], "isteria da solo: la partita e' ferma")
	var prima: int = p.minuti
	p.sblocca()
	uguale([ada.puo_agire(), p.ferma(), p.minuti > prima, p.finale], [true, false, true, ""], "l'episodio si placa dopo qualche minuto")
	ada.svenuto = true
	p.sblocca()
	uguale([ada.puo_agire(), ada.pf >= 1], [true, true], "chi e' svenuto da solo rinviene")
	var bea: Investigatore = _inv({"nome": "Bea"})
	var q: Partita = Partita.nuova(_avventura(), _amb, [bea], Dadi.new(3))
	q.scontro_richiesto = ""
	bea.morente = true
	q.sblocca()
	uguale([bea.morto, q.finale], [true, "_perduti"], "solo moribondi: l'avventura finisce")


## Le stanze di una mappa si scoprono quando qualcuno entra in un loro luogo.
func _prove_stanze() -> void:
	var av: Dictionary = _avventura()
	var luogo: String = av["inizio"]["luogo"]
	av["mappe"] = {"m": {"file": "x.png", "stanze": [
		{"id": "qui", "punti": [[0, 0], [0.5, 0], [0.5, 0.5]], "luoghi": [luogo]},
		{"id": "altrove", "punti": [[0.5, 0.5], [1, 0.5], [1, 1]], "luoghi": ["nessuno"]},
		{"id": "svelabile", "punti": [[0, 0.5], [0.5, 0.5], [0, 1]], "luoghi": []}]}}
	var p: Partita = Partita.nuova(av, _amb, [_inv({"nome": "Ada"})], Dadi.new(3))
	uguale(p.stanze_svelate("m").map(func(n): return n["id"]), ["qui"], "si vede solo la stanza dove si e'")
	p.fatti["nebbia_svelata:svelabile"] = true
	uguale(p.stanze_svelate("m").map(func(n): return n["id"]), ["qui", "svelabile"], "una stanza si svela come una zona di nebbia")
