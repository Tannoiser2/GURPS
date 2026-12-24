extends SceneTree
## Quanto sono duri gli scontri di un modulo, col gruppo sano e un gioco sensato:
##   godot --headless --path . -s strumenti/bilancia.gd -- modulo.zip [quanti personaggi] [partite]
func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var avv: Dictionary = Pacchetto.leggi(FileAccess.get_file_as_bytes(arg[0])).avventura
	var amb := Ambientazione.carica("res://ambientazioni/gurps_4e.json")
	var quanti: int = int(arg[1]) if arg.size() > 1 else 4
	var partite: int = int(arg[2]) if arg.size() > 2 else 100
	for id in avv["scontri"]:
		var vinti := 0; var round_medi := 0; var persi := 0; var pf_tolti := 0; var morti := 0; var fermi := 0
		for n in partite:
			var d := Dadi.new(n * 7 + 3)
			var elenco: Array = avv["investigatori"].duplicate()
			# Ogni partita un gruppo diverso.
			for i in range(elenco.size() - 1, 0, -1):
				var j: int = d.d(i + 1) - 1
				var t = elenco[i]; elenco[i] = elenco[j]; elenco[j] = t
			var g: Array = elenco.slice(0, quanti).map(func(s): return Investigatore.crea(s.duplicate(true), amb))
			var p := Partita.nuova(avv, amb, g, d)
			var s := Scontro.avvia(p, id)
			var k := 0
			while not s.finito and k < 500:
				k += 1
				s.scegli(mossa(s.opzioni()))
			fermi += 1 if not s.finito else 0
			vinti += 1 if s.finito and s.creature_in_piedi().is_empty() else 0
			for m in g:
				pf_tolti += m.pf_max - m.pf
				morti += 1 if m.morto else 0
			round_medi += s.round_corrente if "round_corrente" in s else 0
		print("%-18s vinti %3d%%  morti a partita %.2f  PF persi a testa %.1f  mai finiti %d" % [id, 100 * vinti / partite, morti / float(partite), pf_tolti / float(partite * quanti), fermi])
	quit()


static func mossa(o: Array) -> Dictionary:
	var meglio: Dictionary = o[0] if not o.is_empty() else {}
	var voto: float = -1.0
	for m in o:
		var v: float = 0.0
		match str(m.get("azione", "")):
			"raffica": v = 5.0
			"ricarica": v = 2.5
			"spara": v = 3.0 + 0.1 * int(m.get("colpi", 1))
			"attacca": v = 1.0 if str(m.get("arma", "")) in ["", "disarmato"] else 2.0
		if v > voto:
			voto = v
			meglio = m
	return meglio
