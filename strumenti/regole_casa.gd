extends SceneTree
## Che cosa manca delle regole della casa, con i muri delle mappe:
##   godot --headless --path . -s strumenti/regole_casa.gd -- modulo.zip [altro.zip ...] [--mosse uscita.json]
## Con --mosse scrive le stanze trovate e le azioni nascoste da rendere importanti.

func _init() -> void:
	var argomenti: Array = Array(OS.get_cmdline_user_args())
	var uscita: String = ""
	if argomenti.has("--mosse"):
		uscita = argomenti[argomenti.find("--mosse") + 1]
		argomenti = argomenti.slice(0, argomenti.find("--mosse"))
	var tutte: Dictionary = {}
	for percorso in argomenti:
		var p: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes(percorso))
		if not p.valido():
			continue
		var v := Verificatore.new(p.avventura, Ambientazione.carica("res://ambientazioni/%s.json" % p.sistema()), p.file)
		v.esamina()
		var elenco: Array = RegoleCasa.mancanze(p.avventura, v, p.file)
		var mosse: Array = []
		print("\n=== %s: %d" % [percorso.get_file(), elenco.size()])
		for x in elenco:
			print("- %s\n    %s" % [x["testo"], x["proposta"]])
			for m in x["mosse"].filter(func(m): return m["cosa"] == "stanze") if not uscita.is_empty() else []:
				mosse.append({"cosa": "stanze", "id": m["id"], "stanze": RegoleCasa.trova_stanze(p.avventura, m["id"], p.file)})
		for a in p.avventura.get("azioni", []):
			if a.get("nascosta", false) and not a.get("importante", false) and RegoleCasa.serve_per_finire(v, str(a["id"])):
				print("- importante: %s" % a["id"])
				mosse.append({"cosa": "azione", "id": a["id"], "campi": {"importante": true}})
		tutte[p.avventura.get("id", "")] = mosse
	if not uscita.is_empty():
		var f := FileAccess.open(uscita, FileAccess.WRITE)
		f.store_string(JSON.stringify(tutte))
	quit()
