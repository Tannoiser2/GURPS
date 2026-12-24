extends SceneTree
## Il verificatore da riga di comando:
##   godot --headless --path . -s strumenti/verifica.gd -- modulo.zip [altro.zip ...]

func _init() -> void:
	for percorso in OS.get_cmdline_user_args():
		var p: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes(percorso))
		if not p.valido():
			continue
		var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/%s.json" % p.sistema())
		var t: int = Time.get_ticks_msec()
		var v := Verificatore.new(p.avventura, amb, p.file)
		v.esamina()
		print("\n=== %s: %d errori, %d avvisi, %d note (%d ms)" % [percorso.get_file(), v.quanti(0), v.quanti(1), v.quanti(2), Time.get_ticks_msec() - t])
		for x in v.problemi:
			print("%s [%s] %s | %s" % [["ERRORE", "avviso", "nota"][x["livello"]], x["categoria"], x["testo"], x["perche"]])
	quit()
