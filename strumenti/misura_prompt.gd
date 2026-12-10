extends SceneTree
## Quanto e' lungo il messaggio al Custode IA per un modulo:
##   godot --headless --path . -s strumenti/misura_prompt.gd -- modulo.zip


func _init() -> void:
	var avventura: Dictionary = Pacchetto.leggi(FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0])).avventura
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/cthulhu_7e.json")
	var gruppo: Array = []
	for scheda in avventura.get("investigatori", []):
		gruppo.append(Investigatore.da_dizionario(scheda.duplicate(true), amb))
	var p: Partita = Partita.nuova(avventura, amb, gruppo, Dadi.new(1))
	var msg: Array = CustodeIA.messaggi(p, gruppo[0], "Guardo dalla finestra la casa di fronte")
	var caratteri: int = 0
	for m in msg:
		print("%s: %d caratteri" % [m["role"], str(m["content"]).length()])
		caratteri += str(m["content"]).length()
	print("Totale: %d caratteri, circa %d token" % [caratteri, caratteri / 4])
	quit()
