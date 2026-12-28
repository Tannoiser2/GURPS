class_name PannelloProva
extends Control
## Da dove far cominciare una partita di prova: il luogo, l'ora, che cosa il
## gruppo ha gia' scoperto e in quanti sono.

signal gioca(partenza: Dictionary)
signal rinuncia

var ver: Verificatore
var partenza: Dictionary
var _corpo: VBoxContainer
var _quanti_indizi: String = ""


## ricordo: l'ultima partenza usata, da riproporre se il luogo e' lo stesso.
static func apri(sotto: Control, v: Verificatore, luogo: String, ricordo: Dictionary) -> PannelloProva:
	var p := PannelloProva.new()
	p.ver = v
	if ricordo.get("luogo", "") == luogo:
		p.partenza = ricordo
	else:
		p.partenza = {"luogo": luogo, "giorno": 1, "ora": str(v.av.get("inizio", {}).get("ora", "08:00")), "indizi": [], "fatti": [], "oggetti": [], "quanti": mini(4, maxi(1, v.av.get("investigatori", []).size()))}
		p._metti(p.servono(luogo))
		p._quanti_indizi = "servono"
	sotto.get_parent().add_child(p)
	p._componi()
	return p


## Quello che il gruppo ha per forza, arrivando in un luogo: le cose senza le
## quali non ci si arriverebbe.
func servono(luogo: String) -> Dictionary:
	var cose: Dictionary = {"indizi": [], "fatti": [], "oggetti": []}
	if not ver.stato["cose"].has("luogo:" + luogo):
		return cose
	var senza: Dictionary = ver._senza_ciascuna()
	for x in senza:
		if not senza[x]["cose"].has("luogo:" + luogo):
			var tipo: String = {"indizio": "indizi", "fatto": "fatti", "oggetto": "oggetti"}[x.get_slice(":", 0)]
			cose[tipo].append(x.substr(x.find(":") + 1))
	return cose


func _metti(cose: Dictionary) -> void:
	for k in ["indizi", "fatti", "oggetti"]:
		partenza[k] = cose.get(k, []).duplicate()


func _componi() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Stile.tema()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(Stile.FONDO, 0.82)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var pannello: PanelContainer = Stile.pannello(Stile.PANNELLO, Stile.BORDO_CHIARO)
	centro.add_child(pannello)
	_corpo = VBoxContainer.new()
	_corpo.custom_minimum_size = Vector2(760, 0)
	_corpo.add_theme_constant_override("separation", 10)
	pannello.add_child(Stile.margine(_corpo, 10))
	_disegna()


func _riga(etichetta: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	_corpo.add_child(r)
	r.add_child(Stile.etichetta(etichetta, 14, Stile.TENUE, 130))
	return r


func _disegna() -> void:
	Stile.svuota(_corpo)
	_corpo.add_child(Stile.titolo("Prova a giocare", 24, Stile.ACCENTO, 300))
	_corpo.add_child(Stile.a_capo(Stile.etichetta("Si gioca il modulo com'è adesso, anche con le modifiche non salvate. La partita non lascia traccia.", 14, Stile.TENUE, 600)))
	var r: HBoxContainer = _riga("Si comincia da")
	var luogo: Button = Stile.bottone(EditorRegole.etichetta_voce(ver, "luogo", partenza["luogo"]), "normale", Vector2(300, 42))
	luogo.alignment = HORIZONTAL_ALIGNMENT_LEFT
	luogo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	luogo.pressed.connect(func(): SceltaVoce.apri(self, "Da dove si comincia?", EditorRegole.voci_di(ver, "luogo"), func(x):
		partenza["luogo"] = x
		if _quanti_indizi == "servono":
			_metti(servono(x))
		_disegna()))
	r.add_child(luogo)
	r = _riga("Quando")
	r.add_child(Stile.etichetta("giorno", 14, Stile.TENUE, 50))
	var giorno := LineEdit.new()
	giorno.text = str(partenza["giorno"])
	giorno.custom_minimum_size = Vector2(60, 42)
	giorno.text_changed.connect(func(t): if t.is_valid_int(): partenza["giorno"] = maxi(1, int(t)))
	r.add_child(giorno)
	r.add_child(Stile.etichetta("ore", 14, Stile.TENUE, 30))
	var ora := LineEdit.new()
	ora.text = partenza["ora"]
	ora.custom_minimum_size = Vector2(90, 42)
	var buona := RegEx.create_from_string("^([01]?\\d|2[0-3]):[0-5]\\d$")
	ora.text_changed.connect(func(t): if buona.search(t) != null: partenza["ora"] = t.lpad(5, "0"))
	r.add_child(ora)
	r = _riga("In quanti")
	for n in range(1, clampi(ver.av.get("investigatori", []).size(), 1, 6) + 1):
		var b: Button = Stile.bottone(str(n), "primario" if partenza["quanti"] == n else "piatto", Vector2(48, 42))
		b.pressed.connect(func(): partenza["quanti"] = n; _disegna())
		r.add_child(b)
	r = _riga("Sanno già")
	for x in [["niente", "Niente"], ["servono", "Quello che serve per arrivarci"], ["tutti", "Tutti gli indizi"]]:
		var b: Button = Stile.bottone(x[1], "primario" if _quanti_indizi == x[0] else "piatto", Vector2(0, 42))
		b.clip_text = false
		var quale: String = x[0]
		b.pressed.connect(func():
			_quanti_indizi = quale
			_metti({"niente": {}, "servono": servono(partenza["luogo"]), "tutti": {"indizi": ver.av.get("indizi", {}).keys()}}[quale])
			_disegna())
		r.add_child(b)
	for x in [["indizi", "Indizi", "indizio"], ["fatti", "Fatti", "fatto"], ["oggetti", "Oggetti", "oggetto"]]:
		_cose(x[0], x[1], x[2])
	r = HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	_corpo.add_child(r)
	var via: Button = Stile.bottone("Gioca", "primario", Vector2(180, 50))
	via.pressed.connect(func(): queue_free(); gioca.emit(partenza))
	r.add_child(via)
	var chiudi: Button = Stile.bottone("Annulla", "piatto", Vector2(160, 50))
	chiudi.pressed.connect(func(): queue_free(); rinuncia.emit())
	r.add_child(chiudi)


func _cose(chiave: String, titolo: String, tipo: String) -> void:
	var r: HBoxContainer = _riga(titolo)
	var flusso := HFlowContainer.new()
	flusso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flusso.add_theme_constant_override("h_separation", 6)
	flusso.add_theme_constant_override("v_separation", 6)
	r.add_child(flusso)
	var suoi: Array = partenza[chiave]
	for id in suoi.slice(0, 7):
		var b: Button = Stile.bottone(EditorRegole.etichetta_voce(ver, tipo, str(id)).left(30), "normale", Vector2(0, 38))
		b.clip_text = false
		b.tooltip_text = "Tocca per toglierlo"
		b.pressed.connect(func(): suoi.erase(id); _quanti_indizi = ""; _disegna())
		flusso.add_child(b)
	if suoi.size() > 7:
		flusso.add_child(Stile.etichetta("e altri %d" % (suoi.size() - 7), 14, Stile.TENUE, 80))
	var piu: Button = Stile.bottone("Aggiungi", "piatto", Vector2(90, 38))
	piu.pressed.connect(func(): SceltaVoce.apri(self, "Che cosa hanno già?", EditorRegole.voci_di(ver, tipo).filter(func(v): return not suoi.has(v["id"])), func(x): suoi.append(x); _quanti_indizi = ""; _disegna()))
	flusso.add_child(piu)
