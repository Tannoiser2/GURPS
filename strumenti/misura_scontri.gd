extends SceneTree
## Gioca molti scontri con una strategia sensata e misura l'esito:
##   godot --headless --path . -s strumenti/misura_scontri.gd -- avventura.json scontro [quanti] [indizi,separati,da,virgola]


func _init() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var avventura: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var id_scontro: String = a[1]
	var quanti: int = int(a[2]) if a.size() > 2 else 400
	var indizi: PackedStringArray = a[3].split(",", false) if a.size() > 3 else PackedStringArray()
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/cthulhu_7e.json")
	var esiti: Dictionary = {}
	var danni_fatti: int = 0
	var colpi_a_segno: int = 0
	var attacchi: int = 0
	var round_totali: int = 0
	var zero_danni: int = 0
	for n in range(quanti):
		var dadi := Dadi.new(n + 11)
		var gruppo: Array = []
		for scheda in avventura["investigatori"]:
			var copia: Dictionary = scheda.duplicate(true)
			copia["fortuna"] = 50
			gruppo.append(Investigatore.crea(copia, amb))
		var p: Partita = Partita.nuova(avventura, amb, gruppo, dadi)
		var zona: String = avventura["scontri"][id_scontro].get("zona", "")
		var luogo: String = "corridoio" if zona == "interno" else "ingresso"
		for inv in gruppo:
			p.posizioni[inv.nome] = luogo
		for i in indizi:
			p.indizi[i] = {"chi": "", "minuti": 0}
		var s: Scontro = Scontro.avvia(p, id_scontro)
		var pf_iniziali: int = 0
		for c in s.creature:
			pf_iniziali += c.pf
		var passi: int = 0
		while not s.finito and passi < 500:
			passi += 1
			var inv: Investigatore = s._investigatore(s.attesa["chi"])
			var opzioni: Array = s.opzioni()
			var scelta: Dictionary = {}
			if s.attesa["tipo"] == "risposta":
				scelta = {"risposta": Combattimento.SCHIVATA}
				if inv.valore("Combattere (Rissa)") > inv.valore("Schivare"):
					scelta = {"risposta": Combattimento.CONTRATTACCO, "arma": "disarmato"}
			else:
				scelta = _migliore(s, inv, opzioni)
				if scelta.get("azione", "") in ["attacca", "spara"]:
					attacchi += 1
			s.scegli(scelta)
		var pf_finali: int = 0
		for c in s.creature:
			pf_finali += c.pf
		danni_fatti += pf_iniziali - pf_finali
		if pf_iniziali == pf_finali:
			zero_danni += 1
		round_totali += s.numero_round
		esiti[s.esito] = esiti.get(s.esito, 0) + 1
	print("Scontro %s, %d prove, indizi: %s" % [id_scontro, quanti, ", ".join(indizi) if not indizi.is_empty() else "nessuno"])
	for e in esiti:
		print("  %-10s %3d%%" % [e, esiti[e] * 100 / quanti])
	print("  danni inflitti in media: %.1f (PF totali dei cuccioli: %d)" % [float(danni_fatti) / quanti, 6 * avventura["investigatori"].size()])
	print("  scontri senza alcun danno inflitto: %d%%" % (zero_danni * 100 / quanti))
	print("  round in media: %.1f" % (float(round_totali) / quanti))
	quit()


## Spara se si puo', altrimenti colpisce con l'arma migliore; mirato se lo conosce.
func _migliore(s: Scontro, inv: Investigatore, opzioni: Array) -> Dictionary:
	var migliore: Dictionary = {"azione": "passa"}
	var punti: float = -1.0
	for o in opzioni:
		var valore: float = -1.0
		if o.get("azione", "") == "spara" and o["colpi"] == 1:
			valore = 10.0 + (5.0 if o.get("mirato", false) else 0.0)
		elif o.get("azione", "") == "attacca":
			valore = Dadi.massimo(s._arma(inv, o["arma"]).get("danno", "1D3")) + (5.0 if o.get("mirato", false) else 0.0)
		elif o.get("azione", "") == "libera":
			valore = 50.0
		if valore > punti:
			punti = valore
			migliore = o
	return migliore
