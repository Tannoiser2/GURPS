extends SceneTree
## Fotografa l editor di un modulo (prove):
##   xvfb-run godot --path . --script strumenti/foto_editor.gd -- modulo.zip id_luogo /tmp/prefisso

func _init() -> void:
	_vai.call_deferred()

func _vai() -> void:
	var args := OS.get_cmdline_user_args()
	var p: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes(args[0]))
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/cthulhu_7e.json")
	var sfondo := ColorRect.new()
	sfondo.color = Color(0.09, 0.075, 0.06)
	sfondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(sfondo)
	var e := EditorAvventura.new(p, Rete.new(), amb)
	root.add_child(e)
	await process_frame
	e._sezione = "luoghi"; e._scelto = args[1]; e._disegna()
	await _foto(args[2] + "_luogo.png")
	e._vista_luogo = "contenuto"; e._sezione = "azioni"; e._filtro_luogo = args[1]; e._scelto = ""; e._disegna()
	await _foto(args[2] + "_azioni.png")
	if args.size() > 3:
		e._sezione = "mappe"; e._scelto = args[3]; e._stanza = "stanza_" + args[1]; e._filtro_luogo = ""; e._disegna()
		await _foto(args[2] + "_stanze.png")
	e._sezione = "controllo"; e._scelto = ""; e._filtro_luogo = ""
	var c := Collaudo.new(p.avventura, amb)
	for i in range(40): c.gioca(i + 1)
	e._collaudo = c
	e._disegna()
	await _foto(args[2] + "_controllo.png")
	quit()

func _foto(nome: String) -> void:
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png(nome)
