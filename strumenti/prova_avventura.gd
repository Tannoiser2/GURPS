extends SceneTree
## Controlla un'avventura (file JSON o zip) e la gioca a caso molte volte:
##   godot --headless --path . -s strumenti/prova_avventura.gd -- /percorso/avventura.json [partite] [rapporto.json]


func _init() -> void:
	var argomenti: PackedStringArray = OS.get_cmdline_user_args()
	if argomenti.is_empty():
		print("Manca il percorso del file dell'avventura.")
		quit(2)
		return
	var avventura: Dictionary = {}
	if argomenti[0].ends_with(".zip"):
		avventura = Pacchetto.leggi(FileAccess.get_file_as_bytes(argomenti[0])).avventura
	else:
		var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(argomenti[0]))
		avventura = letto if typeof(letto) == TYPE_DICTIONARY else {}
	if avventura.is_empty():
		print("Avventura non leggibile: %s" % argomenti[0])
		quit(2)
		return
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/%s.json" % str(avventura.get("ambientazione", "gurps_4e")))
	var problemi: Array = Partita.controlla(avventura)
	for riga in problemi:
		print("PROBLEMA  " + riga)
	var collaudo := Collaudo.new(avventura, amb)
	collaudo.ragionano = argomenti.size() <= 3 or argomenti[3] != "caso"
	for i in range(int(argomenti[1]) if argomenti.size() > 1 else 300):
		collaudo.gioca(i + 1)
	var esito: Dictionary = collaudo.riassunto()
	if argomenti.size() > 2:
		var f := FileAccess.open(argomenti[2], FileAccess.WRITE)
		f.store_string(JSON.stringify(collaudo.rapporto(), "\t"))
		f.close()
		print("Rapporto salvato in %s" % argomenti[2])
	print("\nPartite giocate a caso: %d, durata media %d minuti di gioco" % [esito["partite"], esito["minuti_medi"]])
	for chiusura in esito["chiusure"]:
		print("  %4d  %s" % [esito["chiusure"][chiusura], chiusura])
	for riga in esito["mai"]:
		print("MAI RAGGIUNTO  " + riga)
	for riga in esito["rari"]:
		print("RARO  " + riga)
	print("Riferimenti rotti: %d, contenuti mai raggiunti: %d" % [problemi.size(), esito["mai"].size()])
	quit(1 if problemi.size() > 0 else 0)
