extends SceneTree
## Prova il giro editor -> partita di prova -> una mossa indietro -> correzione
## -> si riprende -> editor:
##   xvfb-run godot --path . -s strumenti/prova_editor.gd -- modulo.zip /tmp/cartella luogo

func _init() -> void:
	_vai.call_deferred()

func _vai() -> void:
	var args := OS.get_cmdline_user_args()
	var g: Control = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(g)
	for i in 10: await process_frame
	var p: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes(args[0]))
	g.amb = Ambientazione.carica("res://ambientazioni/%s.json" % p.sistema())
	g._mostra_editor(p)
	var e: EditorAvventura = g.get_children().filter(func(n): return n is EditorAvventura)[0]
	e._apri("luoghi", args[2])
	e._prova_a_giocare()
	var pan: PannelloProva = g.get_children().filter(func(n): return n is PannelloProva)[0]
	await _foto(args[1] + "/p1.png")
	pan.queue_free()
	pan.gioca.emit(pan.partenza)
	await _foto(args[1] + "/p2.png")
	print("si comincia: ", _stato(g))
	g._apri_elenco("Dietro le quinte", g._prova.dietro_le_quinte(), 0)
	await _foto(args[1] + "/p3.png")
	for v in g._prova.dietro_le_quinte().slice(0, 12): print("   ", v["titolo"], " | ", v["testo"], " | ", v["nota"])
	g._chiudi_velo()
	var tappe: Array = [_stato(g)]
	for k in 5:
		var b: Array = g._griglia.get_children().filter(func(x): return x is Button and not x.disabled)
		if b.is_empty(): break
		b[mini(k % 3, b.size() - 1)].pressed.emit()
		for i in 12: await process_frame
		tappe.append(_stato(g))
	print("mosse ", g._prova.mosse.size(), " tappe ", tappe)
	await _foto(args[1] + "/p4.png")
	g._prova.indietro()
	for i in 12: await process_frame
	print("indietro: ", _stato(g), " mosse ", g._prova.mosse.size())
	await _foto(args[1] + "/p5.png")
	var prima: String = _stato(g)
	g._fine_prova()
	for i in 20: await process_frame
	e.avventura["luoghi"][e._scelto]["nome"] = "Nome corretto adesso"
	e._segna_modificato()
	await _foto(args[1] + "/p6.png")
	e._riprendi.pressed.emit()
	await _foto(args[1] + "/p7.png")
	print("ripresa: ", _stato(g), " uguale ", prima == _stato(g), " luogo: ", g._titolo.text)
	while g._prova.mosse.size() > 1: g._prova.indietro()
	print("all'inizio: ", _stato(g), " uguale ", tappe[0] == _stato(g))
	g._fine_prova()
	for i in 10: await process_frame
	print("editor di nuovo: ", e.visible, " ", e._sezione, " ", e._scelto, " salvataggio ", FileAccess.file_exists("user://salvataggio.json"))
	quit()

func _stato(g: Control) -> String:
	return "%d min, %d indizi, %d voci, %s" % [g.partita.minuti, g.partita.indizi.size(), g.partita.diario.size(), str(g.partita.posizioni.values()[0])]

func _foto(nome: String) -> void:
	for i in 25: await process_frame
	root.get_viewport().get_texture().get_image().save_png(nome)
