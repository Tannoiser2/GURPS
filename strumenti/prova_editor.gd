extends SceneTree
## Prova il giro editor -> partita di prova -> editor:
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
	print("partenza ", pan.partenza)
	pan.queue_free()
	pan.gioca.emit(pan.partenza)
	await _foto(args[1] + "/p2.png")
	print("si gioca in ", g.partita.posizioni, " minuti ", g.partita.minuti, " indizi ", g.partita.indizi.size(), " azioni ", g.partita.azioni_disponibili(g._inv()).size() if g.partita.has_method("azioni_disponibili") else -1)
	for k in 6:
		var b: Array = g._griglia.get_children().filter(func(x): return x is Button and not x.disabled)
		if b.is_empty(): break
		b[mini(k % 3, b.size() - 1)].pressed.emit()
		for i in 20: await process_frame
	await _foto(args[1] + "/p3.png")
	print("salvataggio scritto: ", FileAccess.file_exists("user://partita.json"))
	g._fine_prova()
	for i in 30: await process_frame
	await _foto(args[1] + "/p4.png")
	print("editor di nuovo: ", e.visible, " ", e._sezione, " ", e._scelto, " figli ", g.get_child_count())
	quit()

func _foto(nome: String) -> void:
	for i in 25: await process_frame
	root.get_viewport().get_texture().get_image().save_png(nome)
