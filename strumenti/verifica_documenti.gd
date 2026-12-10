extends SceneTree
func _init() -> void:
	var amb := Ambientazione.carica("res://ambientazioni/cthulhu_7e.json")
	for f in OS.get_cmdline_user_args():
		var p: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes(f))
		var gruppo: Array = []
		for d in p.avventura.get("investigatori", []).slice(0, 2):
			gruppo.append(Investigatore.da_dizionario(d, amb))
		var part: Partita = Partita.nuova(p.avventura, amb, gruppo, Dadi.new(1))
		var perse: Array = []
		for az in p.avventura.get("azioni", []):
			if not az.has("prova"):
				continue
			var tocca: bool = false
			for lista in az.get("esiti", {}).values():
				for e in lista:
					if typeof(e) == TYPE_DICTIONARY and (e.has("documento") or e.has("indizio")):
						tocca = true
			if tocca and not az.get("ritentabile", false) and not part._porta_scoperte(az):
				perse.append(az["id"])
		var chiave: Array = []
		for az in p.avventura.get("azioni", []):
			if az.has("prova") and part._porta_scoperte(az) and not str(az.get("esiti", {}).get("successo", [])).contains("documento") and not str(az.get("esiti", {}).get("successo", [])).contains("indizio"):
				chiave.append(az["id"])
		var immagini: int = 0
		for id in p.avventura.get("documenti", {}):
			if p.immagine(str(p.avventura["documenti"][id].get("file", ""))) != null:
				immagini += 1
		print("%s: documenti %d, immagini caricate %d; azioni con scoperte che non si ritentano: %s; aperte da un fatto chiave: %s" % [f.get_file(), p.avventura.get("documenti", {}).size(), immagini, perse, chiave])
	quit()
