extends SceneTree
func _init() -> void:
	var amb: Ambientazione = Ambientazione.carica("res://ambientazioni/gurps_4e.json")
	var p: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes("/tmp/gz/la_cripta_di_san_galdino.zip"))
	var inv: Investigatore = Investigatore.crea(p.avventura.investigatori[1], amb)
	inv.pf = 6
	inv.stordito = true
	var fondo := ColorRect.new(); fondo.color = Color("201a12"); fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(fondo)
	var m := MarginContainer.new(); m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for l in ["left","right","top","bottom"]: m.add_theme_constant_override("margin_"+l, 30)
	root.add_child(m)
	m.add_child(SchedaVista.new(inv, amb, null))
	for i in range(20): await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
