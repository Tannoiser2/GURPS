class_name Stile
extends RefCounted
## Colori e piccoli costruttori di controlli, uguali in tutta l'interfaccia.
## Solo testo semplice: nessun simbolo che il font potrebbe non avere.

## Palette del tavolo del Master: blu notte, acciaio, carta millimetrata.
const FONDO := Color("0e141b")
const BARRA := Color("0a0f14")
const PANNELLO := Color("16202b")
const SCURO := Color("121a23")
const BORDO := Color("2a3a4c")
const BORDO_CHIARO := Color("5d7894")
const TESTO := Color("e8edf2")
const TENUE := Color("9fb0c2")
const ACCENTO := Color("e0533f")
const OTTONE := Color("7fa6cf")
const SU_ACCENTO := Color("fff6f2")
const PEDINE := [Color("3f7fbf"), Color("c0503c"), Color("4f9a5a"), Color("c99a2e")]
const PERGAMENA := Color("eef1ec")
const PERGAMENA_BORDO := Color("9fb3c4")
const INCHIOSTRO := Color("1b2733")
const INCHIOSTRO_TENUE := Color("5a6b7c")
const RIUSCITO := Color("8cc084")
const FALLITO := Color("d0644c")

## Caratteri: Bitter per la narrazione, Oswald (stretto, da manuale
## tecnico) per titoli e intestazioni, Courier Prime per i valori della
## scheda, Inter per l'interfaccia. Colori da tavolo del Master: blu notte,
## carta millimetrata, rosso dei dadi.
const NARRAZIONE: FontFile = preload("res://interfaccia/caratteri/bitter.woff2")
const NARRAZIONE_CORSIVO: FontFile = preload("res://interfaccia/caratteri/bitter-corsivo.woff2")
const NARRAZIONE_GRASSETTO: FontFile = preload("res://interfaccia/caratteri/bitter-grassetto.woff2")
const TITOLI: FontFile = preload("res://interfaccia/caratteri/oswald-titoli.woff2")
const DATTILO: FontFile = preload("res://interfaccia/caratteri/courier-prime.woff2")
const INTESTAZIONI: FontFile = preload("res://interfaccia/caratteri/oswald.woff2")
const INTERFACCIA: FontFile = preload("res://interfaccia/caratteri/inter.woff2")
const INTERFACCIA_GRASSETTO: FontFile = preload("res://interfaccia/caratteri/inter-grassetto.woff2")


static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = INTERFACCIA
	t.default_font_size = 15
	return t


## Intestazione di sezione, in Federo maiuscolo (niente puntini di
## sospensione: Federo non li ha).
static func intestazione(testo: String, corpo: int = 13, colore: Color = TENUE, larghezza_minima: float = 120.0) -> Label:
	var l: Label = etichetta(testo.to_upper(), corpo, colore, larghezza_minima)
	l.add_theme_font_override("font", INTESTAZIONI)
	return l


## Titolo da documento, a macchina da scrivere.
static func dattilo(testo: String, corpo: int = 22, colore: Color = INCHIOSTRO, larghezza_minima: float = 120.0) -> Label:
	var l: Label = etichetta(testo, corpo, colore, larghezza_minima)
	l.add_theme_font_override("font", DATTILO)
	return l


## Pannello con la cornice art deco.
static func pannello_deco(fondo: Color = PANNELLO, tinta: Color = OTTONE) -> PanelContainer:
	var p := PanelContainer.new()
	var riq: StyleBoxFlat = riquadro(fondo, Color(tinta, 0.25), 2, 1)
	riq.set_content_margin_all(16)
	p.add_theme_stylebox_override("panel", riq)
	p.add_child(CorniceDeco.new(tinta))
	return p


static func titolo(testo: String, corpo: int = 22, colore: Color = ACCENTO, larghezza_minima: float = 120.0) -> Label:
	var l: Label = etichetta(testo, corpo, colore, larghezza_minima)
	l.add_theme_font_override("font", TITOLI)
	return l


## Barra delle ferite disegnata: verde, ambra o rossa secondo cio' che resta.
static func barra(valore: int, massimo: int, larghezza: float = 120.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = maxi(massimo, 1)
	b.value = clampi(valore, 0, maxi(massimo, 1))
	b.show_percentage = false
	b.custom_minimum_size = Vector2(larghezza, 10)
	var quota: float = float(valore) / float(maxi(massimo, 1))
	var colore: Color = RIUSCITO if quota > 0.6 else (ACCENTO if quota > 0.3 else FALLITO)
	var fondo := riquadro(Color("0b1113"), BORDO, 4, 1)
	fondo.set_content_margin_all(0)
	var pieno := riquadro(colore, colore, 4, 0)
	pieno.set_content_margin_all(0)
	b.add_theme_stylebox_override("background", fondo)
	b.add_theme_stylebox_override("fill", pieno)
	return b


static func riquadro(fondo: Color, bordo: Color = BORDO, raggio: int = 6, spessore: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = bordo
	s.set_border_width_all(spessore)
	s.set_corner_radius_all(raggio)
	s.set_content_margin_all(10)
	return s


static func pannello(fondo: Color = PANNELLO, bordo: Color = BORDO) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", riquadro(fondo, bordo, 8))
	return p


static func etichetta(testo: String, corpo: int = 15, colore: Color = TESTO, larghezza_minima: float = 60.0) -> Label:
	var l := Label.new()
	l.text = testo
	l.add_theme_font_size_override("font_size", corpo)
	l.add_theme_color_override("font_color", colore)
	# Larghezza minima: un testo con a capo non deve mai ridursi a una lettera per riga.
	l.custom_minimum_size = Vector2(larghezza_minima, 0)
	return l


static func a_capo(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Bottone. tipo: "normale", "primario" (colore d'accento) o "piatto".
static func bottone(testo: String, tipo: String = "normale", minimo: Vector2 = Vector2(96, 44)) -> Button:
	var b := Button.new()
	b.text = testo
	b.custom_minimum_size = minimo
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.clip_text = true
	var fondo: Color = Color("1c2836")
	var bordo: Color = Color("3d556e")
	var colore: Color = TESTO
	if tipo == "primario":
		fondo = ACCENTO
		bordo = ACCENTO
		colore = SU_ACCENTO
	elif tipo == "piatto":
		fondo = Color(0, 0, 0, 0)
		bordo = BORDO
		colore = TENUE
	b.add_theme_stylebox_override("normal", riquadro(fondo, bordo))
	b.add_theme_stylebox_override("hover", riquadro(fondo.lightened(0.06), bordo.lightened(0.15)))
	b.add_theme_stylebox_override("pressed", riquadro(fondo.darkened(0.12), bordo))
	b.add_theme_stylebox_override("disabled", riquadro(Color(fondo, fondo.a * 0.45), Color(bordo, 0.5)))
	for stato in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(stato, colore)
	b.add_theme_color_override("font_disabled_color", Color(colore, 0.45))
	return b


## Bottone con due righe di testo che vanno a capo dentro la sua larghezza.
static func bottone_azione(titolo: String, sotto: String, tipo: String = "normale") -> Button:
	var b: Button = bottone(titolo if sotto.is_empty() else titolo + "\n" + sotto, tipo, Vector2(180, 58))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.clip_text = false
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


static func margine(figlio: Control, tutti: int) -> MarginContainer:
	var m := MarginContainer.new()
	for lato in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(lato, tutti)
	m.add_child(figlio)
	return m


static func svuota(nodo: Node) -> void:
	for figlio in nodo.get_children():
		nodo.remove_child(figlio)
		figlio.queue_free()
