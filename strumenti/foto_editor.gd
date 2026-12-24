extends SceneTree
## Fotografa l'editor di un modulo, sezione per sezione (prove):
##   xvfb-run godot --path . -s strumenti/foto_editor.gd -- modulo.zip /tmp/cartella luogo azione mappa

var e: EditorAvventura
var cartella: String

func _init() -> void:
	_vai.call_deferred()

func _vai() -> void:
	var args := OS.get_cmdline_user_args()
	cartella = args[1]
	var p: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes(args[0]))
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/%s.json" % p.sistema())
	var casa := Control.new()
	casa.set_anchors_preset(Control.PRESET_FULL_RECT)
	casa.theme = Stile.tema()
	root.add_child(casa)
	casa.add_child(SfondoDeco.new())
	e = EditorAvventura.new(p, null, amb)
	e.nella_pagina = true
	casa.add_child(e)
	root.content_scale_size = Vector2i(960, 800)
	await process_frame
	for c in [["01_panoramica", "panoramica", "", ""], ["02_controllo", "controllo", "", ""], ["03_luogo", "luoghi", args[2], "contenuto"], ["04_testi", "luoghi", args[2], "dati"], ["05_uscite", "luoghi", args[2], "uscite"],
			["06_azione", "azioni", args[3], "dati"], ["07_quando", "azioni", args[3], "quando"], ["08_effetti", "azioni", args[3], "effetti"], ["09_json", "azioni", args[3], "json"], ["10_scontro", "scontri", "1", "dati"], ["11_esito", "scontri", "1", "effetti"], ["12_png", "png", "1", "dati"], ["13_evento", "eventi", "1", "quando"], ["14_documento", "documenti", "1", ""], ["15_orologio", "orologi", "1", "effetti"], ["16_collegamenti", "collegamenti", "", ""], ["17_immagini", "immagini", "1", ""], ["18_personaggio", "investigatori", "1", ""]]:
		e._sezione = c[1]
		var id: String = c[2]
		if id == "1":
			var k: Variant = e._elementi() if e._sezione_dati().has("chiave") else p.file.keys().map(func(f): return {"id": f})
			if k.is_empty():
				continue
			id = k[mini(1, k.size() - 1)]["id"]
		e._apri(c[1], id, c[3])
		await _foto(c[0])
	e._sezione = "collegamenti"; e._vista_rete = "piste"; e._disegna()
	await _foto("16_piste")
	for i in p.avventura.get("indizi", {}):
		if e._controllato()._produttori.has("indizio:" + i): e._al_centro = "indizio:" + i
	e._disegna()
	await _foto("16_piste_indizio")
	SceltaVoce.apri(e, "Quale luogo?", EditorRegole.voci_di(e._ver(), "luogo"), func(_x): pass)
	await _foto("19_scelta")
	e.get_parent().get_child(-1).free()
	e._sezione = "mappe"
	for m in ["luoghi", "stanze", "zone"]:
		e._scelto = args[4]
		e._modo_mappa = m
		e._disegna()
		if m == "stanze" and args.size() > 6:
			await _foto("20_mappa_prima")
			e._bacchetta = true
			e._disegna()
			var t: int = Time.get_ticks_msec()
			for k in range(5, args.size(), 2):
				e._mappa_viva.bacchetta_toccata.emit(Vector2(float(args[k]), float(args[k + 1])))
			print("bacchetta ", Time.get_ticks_msec() - t, " ms: ", e._stanza, " ", e._stato.text)
		await _foto("20_mappa_" + m)
	quit()

func _foto(nome: String) -> void:
	for i in 24: await process_frame
	var minimo: Vector2 = e.get_child(0).get_combined_minimum_size()
	if minimo.x > e.size.x + 1 or minimo.y > e.size.y + 1:
		print("bacchetta: NON CI STA %s: serve %s, c'e' %s" % [nome, minimo, e.size])
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [cartella, nome])
