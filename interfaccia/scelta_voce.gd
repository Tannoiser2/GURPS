class_name SceltaVoce
extends Control
## Finestra per scegliere una voce da un elenco lungo (luoghi, indizi,
## azioni...): si filtra scrivendo e si sfoglia a pagine, senza scorrere.

const COLONNE := 3
const RIGHE := 9

var _voci: Array = []      # [{id, nome, sotto?}]
var _fatto: Callable
var _pagina: int = 0
var _filtro: LineEdit
var _griglia: GridContainer
var _numero: Label
var _prima: Button
var _dopo: Button


## Apre la scelta sopra "sotto". nuova: testo del pulsante che accetta quello
## che si e' scritto nel filtro, "" se si puo' scegliere solo dall'elenco.
static func apri(sotto: Control, titolo: String, voci: Array, fatto: Callable, nuova: String = "") -> SceltaVoce:
	var s := SceltaVoce.new()
	s._voci = voci
	s._fatto = fatto
	sotto.get_parent().add_child(s)
	s._componi(titolo, nuova)
	return s


func _componi(titolo: String, nuova: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Stile.tema()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(Stile.FONDO, 0.82)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: queue_free())
	add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)
	var pannello: PanelContainer = Stile.pannello(Stile.PANNELLO, Stile.BORDO_CHIARO)
	centro.add_child(pannello)
	var colonna := VBoxContainer.new()
	colonna.add_theme_constant_override("separation", 10)
	pannello.add_child(Stile.margine(colonna, 8))
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 8)
	colonna.add_child(testa)
	var t: Label = Stile.titolo(titolo, 22, Stile.TESTO, 260)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.clip_text = true
	testa.add_child(t)
	_filtro = LineEdit.new()
	_filtro.placeholder_text = "Cerca" if nuova.is_empty() else "Cerca o scrivi"
	_filtro.custom_minimum_size = Vector2(230, 42)
	_filtro.text_changed.connect(func(_x): _pagina = 0; _disegna())
	testa.add_child(_filtro)
	if not nuova.is_empty():
		var crea: Button = Stile.bottone(nuova, "normale", Vector2(130, 42))
		crea.pressed.connect(func(): if not _filtro.text.strip_edges().is_empty(): _scegli(_filtro.text.strip_edges()))
		testa.add_child(crea)
	var chiudi: Button = Stile.bottone("Annulla", "piatto", Vector2(100, 42))
	chiudi.pressed.connect(queue_free)
	testa.add_child(chiudi)
	_griglia = GridContainer.new()
	_griglia.columns = COLONNE
	_griglia.custom_minimum_size = Vector2(COLONNE * 280 + 16, RIGHE * 46)
	_griglia.add_theme_constant_override("h_separation", 8)
	_griglia.add_theme_constant_override("v_separation", 6)
	colonna.add_child(_griglia)
	var piede := HBoxContainer.new()
	colonna.add_child(piede)
	_prima = Stile.bottone("Indietro", "piatto", Vector2(110, 40))
	_prima.pressed.connect(func(): _pagina -= 1; _disegna())
	piede.add_child(_prima)
	_numero = Stile.etichetta("", 13, Stile.TENUE, 120)
	_numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_numero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piede.add_child(_numero)
	_dopo = Stile.bottone("Avanti", "piatto", Vector2(110, 40))
	_dopo.pressed.connect(func(): _pagina += 1; _disegna())
	piede.add_child(_dopo)
	_disegna()


func _disegna() -> void:
	var f: String = _filtro.text.strip_edges().to_lower()
	var viste: Array = _voci.filter(func(v): return f.is_empty() or (str(v["nome"]) + " " + str(v.get("sotto", "")) + " " + str(v["id"])).to_lower().contains(f))
	var per_pagina: int = COLONNE * RIGHE
	var pagine: int = maxi(1, ceili(float(viste.size()) / per_pagina))
	_pagina = clampi(_pagina, 0, pagine - 1)
	Stile.svuota(_griglia)
	for v in viste.slice(_pagina * per_pagina, (_pagina + 1) * per_pagina):
		var b: Button = Stile.bottone(str(v["nome"]) + ("" if str(v.get("sotto", "")).is_empty() else "  (%s)" % v["sotto"]), "normale", Vector2(280, 40))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var id: Variant = v["id"]
		b.pressed.connect(func(): _scegli(id))
		_griglia.add_child(b)
	_numero.text = "Niente con questo nome" if viste.is_empty() else "Pagina %d di %d" % [_pagina + 1, pagine]
	_prima.disabled = _pagina == 0
	_dopo.disabled = _pagina >= pagine - 1


func _scegli(id: Variant) -> void:
	queue_free()
	_fatto.call(id)
