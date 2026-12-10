class_name BibliotecaVista
extends Control
## La biblioteca del Custode: i moduli caricati una volta su Firebase, in
## elenco con copertina e descrizione, senza scaricarli. Al tocco: gioca,
## modifica, scarica lo zip, elimina.

signal gioca(pacchetto: Pacchetto)
signal modifica(pacchetto: Pacchetto)
signal indietro
signal stanze
signal impostazioni_ia
signal dispositivi

const PER_PAGINA := 6

var rete: Rete
var _schede: Array = []
var _pagina: int = 0
var _griglia: GridContainer
var _messaggio: Label
var _conta: Label
var _prima: Button
var _dopo: Button
var _aggiungi: Button
var _da_confermare: String = ""
## La campagna aperta: se c'e', la biblioteca mostra solo i suoi capitoli.
var _campagna_aperta: String = ""
var _titolo: Label
var _torna: Button
var _testo_biblioteca: String = ""
var _occupato: bool = false


func _init(collegamento: Rete) -> void:
	rete = collegamento
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	var colonna := VBoxContainer.new()
	colonna.add_theme_constant_override("separation", 12)
	var bordo: MarginContainer = Stile.margine(colonna, 20)
	bordo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bordo)
	var testa := HBoxContainer.new()
	testa.add_theme_constant_override("separation", 10)
	colonna.add_child(testa)
	_titolo = Stile.titolo("Biblioteca del Master", 30, Stile.ACCENTO, 300)
	_titolo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_titolo.clip_text = true
	_titolo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	testa.add_child(_titolo)
	_aggiungi = Stile.bottone("Aggiungi moduli (zip)", "primario", Vector2(220, 48))
	testa.add_child(_aggiungi)
	var torna: Button = Stile.bottone("Indietro", "piatto", Vector2(120, 48))
	_torna = torna
	torna.pressed.connect(func():
		if _campagna_aperta.is_empty():
			indietro.emit()
		else:
			apri_campagna(""))
	testa.add_child(torna)
	_messaggio = Stile.a_capo(Stile.etichetta("", 15, Stile.TENUE, 400))
	colonna.add_child(_messaggio)
	_griglia = GridContainer.new()
	_griglia.columns = 3
	_griglia.add_theme_constant_override("h_separation", 14)
	_griglia.add_theme_constant_override("v_separation", 14)
	_griglia.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonna.add_child(_griglia)
	var piede := HBoxContainer.new()
	piede.add_theme_constant_override("separation", 10)
	colonna.add_child(piede)
	var mie: Button = Stile.bottone("Le tue stanze", "normale", Vector2(180, 48))
	mie.pressed.connect(func(): stanze.emit())
	piede.add_child(mie)
	var ia: Button = Stile.bottone("Master IA", "normale", Vector2(160, 48))
	ia.pressed.connect(func(): impostazioni_ia.emit())
	piede.add_child(ia)
	var altri: Button = Stile.bottone("Il tuo account", "normale", Vector2(190, 48))
	altri.pressed.connect(func(): dispositivi.emit())
	piede.add_child(altri)
	var spazio := Control.new()
	spazio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	piede.add_child(spazio)
	_prima = Stile.bottone("Indietro", "piatto", Vector2(110, 48))
	_prima.pressed.connect(func(): _pagina -= 1; _disegna())
	piede.add_child(_prima)
	_conta = Stile.etichetta("", 13, Stile.TENUE, 120)
	_conta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	piede.add_child(_conta)
	_dopo = Stile.bottone("Avanti", "piatto", Vector2(110, 48))
	_dopo.pressed.connect(func(): _pagina += 1; _disegna())
	piede.add_child(_dopo)
	_ascolta_file()
	ricarica()


func ricarica() -> void:
	_messaggio.text = "Lettura della biblioteca"
	var indice: Dictionary = await rete.elenco_biblioteca()
	_schede = BibliotecaVista.normalizza(indice.values())
	_schede.sort_custom(func(a, b): return str(a.get("titolo", "")) < str(b.get("titolo", "")))
	if _schede.is_empty():
		_messaggio.text = rete.ultimo_errore if not rete.ultimo_errore.is_empty() else "La biblioteca è vuota. Aggiungi gli zip dei moduli: puoi sceglierli tutti insieme."
	else:
		_messaggio.text = "%d %s. Tocca un modulo per giocarlo o modificarlo." % [_schede.size(), "modulo" if _schede.size() == 1 else "moduli"]
		if _schede.any(func(x): return x.has("campagna")):
			_messaggio.text = "%d %s. Le campagne raccolgono i loro capitoli: aprile per vederli." % [_schede.size(), "modulo" if _schede.size() == 1 else "moduli"]
		var bestie: int = (await rete.indice_bestiario()).size()
		if bestie > 0:
			_messaggio.text += " Bestiario: %d %s." % [bestie, "illustrazione di mostro" if bestie == 1 else "illustrazioni di mostri"]
	_testo_biblioteca = _messaggio.text
	_disegna()


func _disegna() -> void:
	Stile.svuota(_griglia)
	var voci: Array = BibliotecaVista.voci(_schede, _campagna_aperta)
	var pagine: int = maxi(1, ceili(float(voci.size()) / PER_PAGINA))
	_pagina = clampi(_pagina, 0, pagine - 1)
	var veterani: Array = Schedario.disponibili()
	for i in range(_pagina * PER_PAGINA, mini(voci.size(), (_pagina + 1) * PER_PAGINA)):
		var v: Dictionary = voci[i]
		_griglia.add_child(_carta_campagna(v) if v.has("capitoli") else _carta(v, veterani))
	_conta.text = "Pagina %d di %d" % [_pagina + 1, pagine]
	_prima.disabled = _pagina == 0
	_dopo.disabled = _pagina >= pagine - 1


## Le voci della biblioteca: i moduli sciolti e una voce per campagna; dentro
## una campagna aperta, i suoi capitoli in ordine.
static func voci(schede: Array, campagna_aperta: String = "") -> Array:
	if not campagna_aperta.is_empty():
		var capitoli: Array = schede.filter(func(x): return str(x.get("campagna", {}).get("id", "")) == campagna_aperta)
		capitoli.sort_custom(func(a, b): return int(a["campagna"].get("numero", 0)) < int(b["campagna"].get("numero", 0)))
		return capitoli
	var elenco: Array = []
	var per_campagna: Dictionary = {}
	for x in schede:
		var c: Dictionary = x.get("campagna", {})
		if c.is_empty():
			elenco.append(x)
			continue
		var id: String = str(c.get("id", ""))
		if not per_campagna.has(id):
			per_campagna[id] = {"id": id, "titolo": str(c.get("titolo", id)), "totale": int(c.get("totale", 0)), "capitoli": []}
			elenco.append(per_campagna[id])
		per_campagna[id]["capitoli"].append(x)
	for v in per_campagna.values():
		v["capitoli"].sort_custom(func(a, b): return int(a["campagna"].get("numero", 0)) < int(b["campagna"].get("numero", 0)))
		v["totale"] = maxi(int(v["totale"]), v["capitoli"].size())
	elenco.sort_custom(func(a, b): return str(a.get("titolo", "")) < str(b.get("titolo", "")))
	return elenco


## I moduli caricati prima delle campagne hanno nel manifesto solo il nome
## della campagna (una stringa): li si aggancia alla campagna con lo stesso
## titolo e si prende il numero del capitolo dal titolo ("... 1: Londra").
static func normalizza(schede: Array) -> Array:
	var per_titolo: Dictionary = {}
	for x in schede:
		var c: Variant = x.get("campagna", null)
		if typeof(c) == TYPE_DICTIONARY and not str(c.get("titolo", "")).is_empty():
			per_titolo[str(c["titolo"])] = c
	for x in schede:
		var c: Variant = x.get("campagna", null)
		if c == null or typeof(c) == TYPE_DICTIONARY:
			continue
		if typeof(c) != TYPE_STRING or str(c).is_empty():
			x.erase("campagna")
			continue
		var simile: Dictionary = per_titolo.get(str(c), {})
		var numero: int = 0
		var titolo: String = str(x.get("titolo", ""))
		var re := RegEx.create_from_string("\\b(\\d+)\\s*:")
		var m: RegExMatch = re.search(titolo)
		if m != null:
			numero = int(m.get_string(1))
		x["campagna"] = {"id": str(simile.get("id", str(c).to_lower().replace(" ", "_").replace("'", "_"))), "titolo": str(c),
			"capitolo": titolo.substr(titolo.find(":") + 1).strip_edges() if titolo.contains(":") else titolo,
			"numero": numero, "totale": int(simile.get("totale", 0))}
	return schede


## Gli investigatori dello schedario che hanno gia' giocato un capitolo.
static func veterani_di(capitolo: Dictionary, schedario: Array) -> Array:
	var c: Dictionary = capitolo.get("campagna", {})
	var nomi: Array = []
	for x in schedario:
		var memoria: Dictionary = x.get("campagne", {}).get(str(c.get("id", "")), {})
		if memoria.get("capitoli", []).has(str(c.get("capitolo", ""))):
			nomi.append(str(x.get("nome", "")))
	return nomi


func apri_campagna(id: String) -> void:
	_campagna_aperta = id
	_pagina = 0
	_torna.text = "Indietro" if id.is_empty() else "Biblioteca"
	if id.is_empty():
		_titolo.text = "Biblioteca del Master"
		_messaggio.text = _testo_biblioteca
	else:
		var v: Array = BibliotecaVista.voci(_schede).filter(func(x): return x.get("id", "") == id and x.has("capitoli"))
		var tot: int = int(v[0]["totale"]) if not v.is_empty() else 0
		var n: int = v[0]["capitoli"].size() if not v.is_empty() else 0
		_titolo.text = str(v[0]["titolo"]) if not v.is_empty() else id
		_messaggio.text = "%d %s su %d. Ogni capitolo si gioca come un modulo; i personaggi che lo finiscono passano al successivo con ferite, Sanità, oggetti e taccuino." % [n, "capitolo" if n == 1 else "capitoli", tot]
	_disegna()


## La scheda di una campagna: copertina del primo capitolo e l'elenco dei capitoli.
func _carta_campagna(v: Dictionary) -> Control:
	var p: PanelContainer = Stile.pannello(Stile.PANNELLO, Stile.ACCENTO)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(300, 0)
	var colonna := VBoxContainer.new()
	colonna.add_theme_constant_override("separation", 8)
	p.add_child(colonna)
	var titolo: Label = Stile.titolo(str(v["titolo"]), 20, Stile.ACCENTO, 120)
	titolo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titolo.clip_text = true
	titolo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titolo.resized.connect(func(): BibliotecaVista.adatta_titolo(titolo, 20, 13))
	colonna.add_child(titolo)
	var alto: float = clampf((get_viewport_rect().size.y - 330.0) / 2.0 - 70.0, 140.0, 230.0)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 12)
	riga.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonna.add_child(riga)
	var copertina := TextureRect.new()
	copertina.custom_minimum_size = Vector2(roundf(alto * 0.75), alto)
	copertina.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	copertina.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var im := Image.new()
	var primo: Dictionary = v["capitoli"][0]
	if not str(primo.get("miniatura", "")).is_empty() and im.load_jpg_from_buffer(Marshalls.base64_to_raw(primo["miniatura"])) == OK:
		copertina.texture = ImageTexture.create_from_image(im)
	riga.add_child(copertina)
	var testi := VBoxContainer.new()
	testi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testi.add_theme_constant_override("separation", 4)
	riga.add_child(testi)
	var n: int = v["capitoli"].size()
	testi.add_child(Stile.a_capo(Stile.etichetta("Campagna: %d %s su %d" % [n, "capitolo" if n == 1 else "capitoli", int(v["totale"])], 12, Stile.ACCENTO, 140)))
	var righe: Array = []
	for c in v["capitoli"]:
		righe.append("%d. %s" % [int(c["campagna"].get("numero", 0)), str(c["campagna"].get("capitolo", c.get("titolo", "")))])
	var elenco: Label = Stile.a_capo(Stile.etichetta("\n".join(righe), 13, Stile.TESTO, 140))
	elenco.max_lines_visible = maxi(3, int((alto - 24.0) / 18.0))
	elenco.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	testi.add_child(elenco)
	var apri: Button = Stile.bottone("Apri la campagna", "primario", Vector2(120, 34))
	apri.add_theme_font_size_override("font_size", 13)
	apri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	apri.disabled = _occupato
	var id: String = str(v["id"])
	apri.pressed.connect(func(): apri_campagna(id))
	colonna.add_child(apri)
	return p


func _carta(s: Dictionary, veterani: Array = []) -> Control:
	var p: PanelContainer = Stile.pannello(Stile.PANNELLO, Stile.BORDO)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(300, 0)
	var colonna := VBoxContainer.new()
	colonna.add_theme_constant_override("separation", 8)
	p.add_child(colonna)
	# Il titolo su una riga sola, a tutta larghezza: il corpo si riduce finche' ci sta.
	var titolo: Label = Stile.titolo(str(s.get("titolo", s.get("id", ""))), 20, Stile.TESTO, 120)
	titolo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titolo.clip_text = true
	titolo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titolo.resized.connect(func(): BibliotecaVista.adatta_titolo(titolo, 20, 13))
	colonna.add_child(titolo)
	# La copertina cresce con lo schermo: due file di schede devono starci sempre.
	var alto: float = clampf((get_viewport_rect().size.y - 330.0) / 2.0 - 70.0, 140.0, 230.0)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 12)
	# La riga si allarga: i tasti restano in fondo, allineati tra le schede.
	riga.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonna.add_child(riga)
	var copertina := TextureRect.new()
	copertina.custom_minimum_size = Vector2(roundf(alto * 0.75), alto)
	copertina.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	copertina.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var im := Image.new()
	if not str(s.get("miniatura", "")).is_empty() and im.load_jpg_from_buffer(Marshalls.base64_to_raw(s["miniatura"])) == OK:
		copertina.texture = ImageTexture.create_from_image(im)
	riga.add_child(copertina)
	var testi := VBoxContainer.new()
	testi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testi.add_theme_constant_override("separation", 4)
	riga.add_child(testi)
	var cap: Dictionary = s.get("campagna", {})
	if not cap.is_empty() and not _campagna_aperta.is_empty():
		var chi: Array = BibliotecaVista.veterani_di(s, veterani)
		var riga_cap: String = "Capitolo %d" % int(cap.get("numero", 0))
		if not chi.is_empty():
			riga_cap += ", già giocato da " + ", ".join(chi)
		testi.add_child(Stile.a_capo(Stile.etichetta(riga_cap, 12, Stile.ACCENTO if chi.is_empty() else Stile.TESTO, 140)))
	var dettagli: Array = []
	if s.has("giocatori"):
		dettagli.append("%s giocatori" % s["giocatori"])
	if s.has("durata"):
		dettagli.append(str(s["durata"]))
	dettagli.append("%d luoghi, %d indizi" % [int(s.get("luoghi", 0)), int(s.get("indizi", 0))])
	testi.add_child(Stile.a_capo(Stile.etichetta(", ".join(dettagli), 12, Stile.ACCENTO, 140)))
	var aggiornato: String = BibliotecaVista.testo_aggiornamento(s)
	if not aggiornato.is_empty():
		testi.add_child(Stile.a_capo(Stile.etichetta(aggiornato, 12, Stile.TESTO, 140)))
	var descrizione: Label = Stile.a_capo(Stile.etichetta(str(s.get("descrizione", "")), 13, Stile.TENUE, 140))
	descrizione.max_lines_visible = maxi(3, int((alto - (62.0 if not aggiornato.is_empty() else 44.0)) / 18.0))
	descrizione.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	testi.add_child(descrizione)
	# I tasti in una fila sotto, piccoli: la scheda e' per leggere.
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 6)
	colonna.add_child(tasti)
	var id: String = str(s.get("id", ""))
	var gioca_b: Button = Stile.bottone("Gioca", "primario", Vector2(60, 34))
	gioca_b.pressed.connect(func(): _apri(id, "gioca"))
	var modifica_b: Button = Stile.bottone("Modifica", "normale", Vector2(60, 34))
	modifica_b.pressed.connect(func(): _apri(id, "modifica"))
	var scarica_b: Button = Stile.bottone("Zip", "piatto", Vector2(44, 34))
	scarica_b.tooltip_text = "Scarica lo zip del modulo"
	scarica_b.pressed.connect(func(): _apri(id, "scarica"))
	var elimina_b: Button = Stile.bottone("Conferma" if _da_confermare == id else "Elimina", "primario" if _da_confermare == id else "piatto", Vector2(60, 34))
	elimina_b.pressed.connect(func(): _elimina(id))
	for b in [gioca_b, modifica_b, scarica_b, elimina_b]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		b.disabled = _occupato
		tasti.add_child(b)
	gioca_b.size_flags_stretch_ratio = 1.3
	return p


## Riduce il corpo del titolo finche' sta su una riga (fino a un minimo).
static func adatta_titolo(l: Label, massimo: int, minimo: int) -> void:
	var font: Font = l.get_theme_font("font")
	if font == null or l.size.x <= 0:
		return
	var corpo: int = massimo
	while corpo > minimo and font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo).x > l.size.x:
		corpo -= 1
	if l.get_theme_font_size("font_size") != corpo:
		l.add_theme_font_size_override("font_size", corpo)


func _apri(id: String, cosa: String) -> void:
	if _occupato:
		return
	_occupato = true
	_da_confermare = ""
	_messaggio.text = "Caricamento del modulo"
	_disegna()
	var byte: PackedByteArray = await rete.carica_modulo(id)
	_occupato = false
	if byte.is_empty():
		_messaggio.text = rete.ultimo_errore
		_disegna()
		return
	if cosa == "scarica":
		var dove: String = SceltaFile.scarica(byte, id + ".zip")
		_messaggio.text = "Zip scaricato: %s" % dove
		_disegna()
		return
	var p: Pacchetto = Pacchetto.leggi(byte)
	if not p.valido():
		_messaggio.text = p.errore
		_disegna()
		return
	if cosa == "gioca":
		gioca.emit(p)
	else:
		modifica.emit(p)


func _elimina(id: String) -> void:
	if _da_confermare != id:
		_da_confermare = id
		_messaggio.text = "Tocca Conferma per eliminare il modulo dalla biblioteca. Lo zip sul tuo computer non viene toccato."
		_disegna()
		return
	_da_confermare = ""
	_occupato = true
	await rete.elimina_modulo(id)
	_occupato = false
	ricarica()


## Ascolta il pulsante "Aggiungi" per tutto il tempo che la biblioteca e'
## aperta: ogni gruppo di zip scelti viene controllato e salvato.
func _ascolta_file() -> void:
	while is_inside_tree():
		var scelti: Array = await SceltaFile.attendi(_aggiungi, ".zip", func(): return is_inside_tree() and visible)
		if not is_inside_tree():
			return
		if scelti.is_empty():
			await get_tree().create_timer(0.3).timeout
			continue
		var aggiunti: Array = []
		var scartati: Array = []
		for f in scelti:
			_messaggio.text = "Controllo di %s" % f["nome"]
			var p: Pacchetto = Pacchetto.leggi(f["dati"])
			var bestie: Dictionary = Bestiario.da_file(p.file)
			if not bestie.is_empty():
				_messaggio.text = "Caricamento del bestiario: %d illustrazioni" % bestie["indice"].size()
				var salvate: int = await rete.salva_bestiario(bestie)
				if salvate > 0:
					aggiunti.append("il bestiario (%d illustrazioni di mostri)" % salvate)
				else:
					scartati.append("%s (%s)" % [f["nome"], rete.ultimo_errore])
				continue
			if not p.valido():
				scartati.append("%s (%s)" % [f["nome"], p.errore])
				continue
			if p.sistema() != Rete.SISTEMA:
				scartati.append("%s (e' un modulo per %s: va caricato nell'altro gioco)" % [f["nome"], "GURPS" if p.sistema() == "gurps_4e" else "Il Richiamo di Cthulhu"])
				continue
			var problemi: Array = Partita.controlla(p.avventura)
			_messaggio.text = "Caricamento di %s" % p.titolo()
			var id: String = await rete.salva_modulo(f["dati"], p.scheda())
			if id.is_empty():
				scartati.append("%s (%s)" % [f["nome"], rete.ultimo_errore])
			else:
				aggiunti.append(p.titolo() + (" (con %d avvisi: aprilo nell'editor)" % problemi.size() if not problemi.is_empty() else ""))
		await ricarica()
		var righe: Array = []
		if not aggiunti.is_empty():
			righe.append("Aggiunti: " + ", ".join(aggiunti) + ".")
		if not scartati.is_empty():
			righe.append("Non aggiunti: " + ", ".join(scartati) + ".")
		_messaggio.text = " ".join(righe)


const MESI: Array = ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"]


## "Aggiornato il 4 dicembre 2026 alle 12:03": l'ultima modifica del modulo
## (dalla sua scheda) oppure, per gli zip vecchi, il giorno del caricamento.
static func testo_aggiornamento(s: Dictionary) -> String:
	var quando: String = str(s.get("modificato", "")).strip_edges().replace("T", " ")
	if quando.is_empty() and int(s.get("caricato", 0)) > 0:
		quando = Time.get_datetime_string_from_unix_time(int(s["caricato"]) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60, true).left(16)
	if quando.length() < 10:
		return ""
	var parti: PackedStringArray = quando.left(10).split("-")
	if parti.size() != 3:
		return ""
	var mese: int = clampi(parti[1].to_int(), 1, 12)
	var testo: String = "Aggiornato il %d %s %s" % [parti[2].to_int(), MESI[mese - 1], parti[0]]
	if quando.length() >= 16:
		testo += " alle " + quando.substr(11, 5)
	return testo
