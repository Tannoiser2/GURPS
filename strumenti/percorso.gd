extends SceneTree
## Uso: godot --headless --path . -s strumenti/percorso.gd -- modulo.zip "passo,>luogo,@giorno_hh:mm,?" [seme]
## Gioca un percorso fisso: argomenti zip, poi passi separati da virgola.
## ">luogo" sposta il gruppo; "id" esegue l'azione (riprova se fallisce, fino a 8 volte);
## "~id" esegue una volta sola.
## Una mossa sensata: la raffica, poi piu' colpi possibile, poi l'arma in mano.
func _mossa(o: Array) -> Dictionary:
	var meglio: Dictionary = o[0] if not o.is_empty() else {}
	var voto: float = -1.0
	for m in o:
		var v: float = 0.0
		match str(m.get("azione", "")):
			"raffica": v = 5.0
			"ricarica": v = 2.5
			"spara": v = 3.0 + 0.1 * int(m.get("colpi", 1))
			"attacca": v = 2.0 if not str(m.get("arma", "")) in ["", "disarmato"] and not str(m.get("arma", "")).to_lower().contains("pugn") and m.get("arma") != "mani" else 1.0
		if v > voto:
			voto = v
			meglio = m
	return meglio


func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var avv: Dictionary = Pacchetto.leggi(FileAccess.get_file_as_bytes(arg[0])).avventura
	var amb := Ambientazione.carica("res://ambientazioni/gurps_4e.json")
	var dadi := Dadi.new(int(arg[2]) if arg.size() > 2 else 7)
	var gruppo: Array = []
	# Il quinto argomento: quanti personaggi (predefinito tutti).
	for s in avv["investigatori"].slice(0, int(arg[4]) if arg.size() > 4 else 99):
		var d: Dictionary = s.duplicate(true); d["fortuna"] = 60
		gruppo.append(Investigatore.crea(d, amb))
	var p := Partita.nuova(avv, amb, gruppo, dadi)
	var inv: Investigatore = gruppo[0]
	for passo in arg[1].split(","):
		if not p.finale.is_empty(): break
		if not p.scontro_richiesto.is_empty():
			var sc := Scontro.avvia(p, p.scontro_richiesto)
			var mm := 0
			while not sc.finito and mm < 200:
				mm += 1
				var oo: Array = sc.opzioni()
				sc.scegli(_mossa(oo))
			print("    (scontro risolto)")
		if passo == "?":
			print("    fatti: ", p.fatti.keys())
			continue
		if passo.begins_with("@"):
			var g := passo.substr(1).split("_")
			var fino: int = p._momento([int(g[0]), g[1]])
			if fino > p._assoluti():
				p.avanza_tempo(fino - p._assoluti(), inv)
			p.sincronizza()
			print("..  " + passo + "  [g%d %s]" % [p.giorno(), p.ora()])
			continue
		if passo.begins_with(">"):
			var ok := p.muovi(inv, passo.substr(1))
			print(("OK  " if ok else "NO  ") + passo + "  [g%d %s]" % [p.giorno(), p.ora()])
			continue
		var una := passo.begins_with("~")
		var id := passo.trim_prefix("~")
		var fatto := false
		for tentativo in (1 if una else 8):
			var dispon := false
			var migliore: int = -1
			for g in gruppo:
				if g.puo_agire():
					for a in p.azioni_disponibili(g):
						if a["id"] == id:
							# La fa chi e' piu' bravo.
							var bravo: int = 0
							for ab in a.get("prova", {}).get("abilita", []):
								bravo = maxi(bravo, g.valore(ab))
							if bravo > migliore:
								migliore = bravo
								inv = g; dispon = true
			if not dispon: break
			var r: Dictionary = p.esegui(id, inv)
			if not p.in_sospeso.is_empty(): p.accetta_sospeso()
			if not p.scontro_richiesto.is_empty():
				var s := Scontro.avvia(p, p.scontro_richiesto)
				var m := 0
				while not s.finito and m < 200:
					m += 1
					var op: Array = s.opzioni()
					s.scegli(_mossa(op))
			fatto = true
			if una: break
			# riprova solo se l'azione e' ancora disponibile
		print(("OK  " if fatto else "--  ") + passo + "  [g%d %s] %s" % [p.giorno(), p.ora(), p.luogo_di(inv)])
	print("GRUPPO: ", gruppo.map(func(g): return "%s pf %d a %s" % [g.nome, g.pf, p.luogo_di(g)]))
	print("FINALE: ", p.finale, "  fatti: ", p.fatti.keys().size())
	for v in p.diario.slice(maxi(0, p.diario.size() - (int(arg[3]) if arg.size() > 3 else 4))):
		print("   ", str(v["testo"]).substr(0, 140))
	quit()
