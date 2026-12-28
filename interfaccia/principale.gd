extends Control
## Schermata di gioco: mappa a sinistra, narrazione e azioni al centro,
## scheda dell'investigatore a destra. Tutto in una pagina, senza scorrimento:
## i testi lunghi si sfogliano.

const SALVATAGGIO := "user://salvataggio.json"
const AZIONI_PER_PAGINA := 6
const VOCI_PER_PAGINA := 4

var amb: Ambientazione
var partita: Partita
var scontro: Scontro
var percorso_avventura: String = ""
var attivo: int = 0
var gruppo_unito: bool = true
## Il telefono di un giocatore: mostra solo il suo investigatore (_mio).
var _telefono: bool = false
var _mio: String = ""
var _vista_tel: VistaTelefono
var _tab_telefono: String = "racconto"
## Per le prove: il dispositivo si comporta da telefono anche se non lo e'.
var _forza_telefono: bool = false
## Sul telefono si gioca solo dentro la stanza: niente menu iniziale ne'
## biblioteca, solo l'ingresso, la scelta dell'investigatore e la partita.
var _solo_telefono: bool = false
## Sul telefono il giocatore puo' tirare i dadi da se'.
var _dadi_a_mano: bool = true
## La voce narrante: sulla TV legge ad alta voce ogni pagina del racconto.
const VOCE_FILE := "user://voce.json"
var _voce: bool = false
## "dispositivo" o "gemini": chi legge.
var _voce_tipo: String = "dispositivo"
## La voce del dispositivo scelta (id del sistema) e il ritmo di lettura.
var _voce_disp: String = ""
var _ritmo: float = 0.95
const RITMI := {0.85: "lento", 0.95: "normale", 1.1: "svelto"}
var _voce_ia: VoceIA
var _lettore: AudioStreamPlayer
var _ultimo_letto: String = ""
## Lo sfogliare condiviso del racconto.
var _lettura_t: int = 0
var _lettura_mia: Dictionary = {}
var _lettura_vista: String = ""
var pagine: Array = []
var indice_pagina: int = 0
var _riga: int = 0
var _pagina_azioni: int = 0
var inseguimento: Inseguimento
var _bersaglio: String = ""
var _immagini: Dictionary = {}
var _ultimo_tiro: Dictionary = {}
var rete: Rete
var stanza: String = ""
var _mappe_remote: Dictionary = {}
var _documenti_remoti: Dictionary = {}
var ia: CustodeIA
var _libero: LineEdit
var _invia: Button
var _in_attesa_ia: bool = false
var _salvataggio_in_corso: bool = false
# Stanza condivisa: la versione dello stato che questo dispositivo ha visto,
# la versione del modulo, il nome del giocatore e il controllo periodico.
var _versione_stanza: int = 0
var _modulo_v: int = 0
var _nome_in_stanza: String = ""
var _sorveglianza: Timer
var _giri_sorveglianza: int = 0
var _controllo_in_corso: bool = false
var _scontro_altrui: bool = false
# Mostrando una partita arrivata da un altro dispositivo non si salva:
# altrimenti i dispositivi si rimbalzerebbero lo stesso stato all'infinito.
var _senza_salvare: bool = false
var _costo_ia: Label
var _indagine_libera: bool = true
var _tiri_a_voce: bool = false
var _documento_da_leggere: String = ""
# Plancia: la scheda dell'investigatore si apre a richiesta; la mappa si
# allarga a tutta la finestra quando serve.
var _scheda_aperta: bool = false
var _mappa_grande: bool = false
var _colonna_m: Control
var _colonna_c: Control
var _ingrandisci: Button
var _da_salvare: bool = false

var _luogo: Label
var _ora: Label
var _mappa: MappaVista
var _uscite: VBoxContainer
var _titolo: Label
## Il volto accanto al titolo: il personaggio con cui si parla o la creatura affrontata.
var _volto_titolo: Volto
## Il personaggio del colloquio in corso (id nei png del modulo), "" se nessuno.
var _interlocutore: String = ""
## In una scena di dialogo si puo' tornare a guardare la mappa.
var _mappa_nel_dialogo: bool = false
## L'ultima scena che si e' scelto di non guardare piu' (si torna alla mappa).
var _scena_chiusa: String = ""
## Vero quando l'interlocutore l'ha scelto l'azione appena fatta ("con").
var _con_azione: bool = false
var _testo: RichTextLabel
var _finestra: Control
var _inizi_pagina: Array = [0]
var _dado: PanelContainer
var _dado_decine: Label
var _dado_unita: Label
var _dado_terzo: Label
var _dado_esito: Label
var _dado_testo: Label
var _campo: VBoxContainer
var _cornice_mappa: PanelContainer
var _indietro: Button
var _avanti: Button
var _conta_pagine: Label
var _guida: Label
var _griglia: GridContainer
var _altre: Button
var _scheda: VBoxContainer
var _unito: Button
var _velo: Control
## Campi di testo veri sopra quelli di Godot, per la tastiera dell'iPad.
var _tastiera: TastieraWeb
## Archivio online del giocatore (investigatori e partita in solitaria).
var _archivio: String = ""
var _sincronizzato: bool = false
var _veterani_a: int = -1
var _invio_archivio: bool = false
var _da_inviare: Dictionary = {}


func _ready() -> void:
	amb = Ambientazione.carica("res://ambientazioni/gurps_4e.json")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = Stile.tema()
	# Fondo: legno scuro e un ventaglio art deco appena accennato.
	add_child(SfondoDeco.new())
	_tastiera = TastieraWeb.new()
	add_child(_tastiera)
	var richiesta: String = ""
	var rete_di_prova: String = ""
	var stanza_di_prova: String = ""
	var zip_di_prova: String = ""
	var creazione_di_prova: bool = false
	var sviluppo_di_prova: String = ""
	var londra_di_prova: String = ""
	var volti_di_prova: String = ""
	var giro_di_prova: String = ""
	for argomento in OS.get_cmdline_user_args():
		if argomento.begins_with("--schermate="):
			richiesta = argomento.trim_prefix("--schermate=")
		elif argomento.begins_with("--rete="):
			rete_di_prova = argomento.trim_prefix("--rete=")
		elif argomento.begins_with("--stanza="):
			stanza_di_prova = argomento.trim_prefix("--stanza=")
		elif argomento.begins_with("--biblioteca="):
			zip_di_prova = argomento.trim_prefix("--biblioteca=")
		elif argomento == "--creazione":
			creazione_di_prova = true
		elif argomento.begins_with("--telefono="):
			giro_di_prova = argomento.trim_prefix("--telefono=")
			_forza_telefono = true
		elif argomento.begins_with("--giro="):
			giro_di_prova = argomento.trim_prefix("--giro=")
		elif argomento.begins_with("--volti="):
			volti_di_prova = argomento.trim_prefix("--volti=")
		elif argomento.begins_with("--londra="):
			londra_di_prova = argomento.trim_prefix("--londra=")
		elif argomento.begins_with("--sviluppo="):
			sviluppo_di_prova = argomento.trim_prefix("--sviluppo=")
	if OS.get_cmdline_user_args().has("--editor"):
		# Niente rete, ne' stanze, ne' voce: solo l'editor.
		rete = Rete.new({"api_key": "", "database_url": ""})
		add_child(rete)
		ia = CustodeIA.new()
		add_child(ia)
		_voce_ia = VoceIA.new()
		add_child(_voce_ia)
		_lettore = AudioStreamPlayer.new()
		add_child(_lettore)
		_editor_nella_pagina()
		return
	if rete_di_prova.is_empty() and OS.has_feature("web"):
		# Per le prove: ?rete=indirizzo punta il gioco a un finto Firebase.
		rete_di_prova = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('rete') || ''", true))
	if rete_di_prova.is_empty():
		rete = Rete.new()
	else:
		rete = Rete.new({"api_key": "prova", "database_url": rete_di_prova, "auth_url": rete_di_prova + "/v1", "token_url": rete_di_prova + "/v1"})
	add_child(rete)
	ia = CustodeIA.new()
	add_child(ia)
	ia.consumo_cambiato.connect(_aggiorna_costo_ia)
	_voce_ia = VoceIA.new()
	add_child(_voce_ia)
	_lettore = AudioStreamPlayer.new()
	add_child(_lettore)
	_carica_voce()
	_mostra_menu()
	_avvia_postazione()
	_sincronizza(false)
	if creazione_di_prova:
		_schermate_creazione(richiesta)
	elif not londra_di_prova.is_empty():
		_schermate_londra(richiesta, londra_di_prova)
	elif not volti_di_prova.is_empty():
		_schermate_volti(richiesta, volti_di_prova)
	elif not giro_di_prova.is_empty() and _forza_telefono:
		_schermate_telefono(richiesta, giro_di_prova)
	elif not giro_di_prova.is_empty():
		_schermate_giro(richiesta, giro_di_prova)
	elif not sviluppo_di_prova.is_empty():
		_schermate_sviluppo(richiesta, sviluppo_di_prova)
	elif not zip_di_prova.is_empty():
		_schermate_biblioteca(richiesta, zip_di_prova, rete_di_prova)
	elif not stanza_di_prova.is_empty():
		_schermate_stanza(richiesta, stanza_di_prova)
	elif not richiesta.is_empty():
		_schermate_di_prova(richiesta)
	elif OS.has_feature("web"):
		# Per le prove sul browser: ?modulo=file.zip apre un modulo in solitaria.
		var modulo: String = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('modulo') ? new URL(new URLSearchParams(location.search).get('modulo'), location.href).href : ''", true))
		# Link dai QR: ?collega=CODICE collega il dispositivo, ?stanza=CODICE
		# porta all'ingresso della stanza. Poi il link sparisce dalla barra,
		# cosi' ricaricando la pagina non si ripete.
		var collega: String = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('collega') || ''", true)).strip_edges()
		var entra: String = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('stanza') || ''", true)).strip_edges()
		if not collega.is_empty() or not entra.is_empty():
			JavaScriptBridge.eval("(function(){var u=new URL(location.href);u.searchParams.delete('collega');u.searchParams.delete('stanza');history.replaceState(null,'',u.href);})()", true)
		if not modulo.is_empty():
			_modulo_da_indirizzo(modulo)
		elif _schermo_piccolo() and collega.is_empty():
			_ingresso_telefono(entra.to_upper().left(8))
		elif not collega.is_empty():
			_pannello_codici(_chiudi_velo, collega.to_upper().left(8))
		elif not entra.is_empty():
			_apri_ingresso("", entra.to_upper().left(8))


# --- Menu iniziale -------------------------------------------------------

func _avventure_disponibili() -> Array:
	var elenco: Array = []
	var cartella := DirAccess.open("res://avventure_private")
	if cartella != null:
		for nome in cartella.get_directories():
			var percorso: String = "res://avventure_private/%s/avventura.json" % nome
			if FileAccess.file_exists(percorso):
				elenco.append(percorso)
	elenco.append("res://prove/dati/avventura_di_prova.json")
	return elenco


func _leggi_json(percorso: String) -> Dictionary:
	var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(percorso))
	return letto if typeof(letto) == TYPE_DICTIONARY else {}


func _pulisci() -> void:
	for figlio in get_children():
		if (figlio is ColorRect and figlio.get_index() == 0) or figlio is Rete or figlio == ia or figlio == _tastiera or figlio == _sorveglianza or figlio == _voce_ia or figlio == _lettore or (_editor_da_parte != null and figlio == _editor_da_parte):
			continue
		remove_child(figlio)
		figlio.queue_free()
	_velo = null


const COPERTINA: Texture2D = preload("res://interfaccia/immagini/copertina.png")
const LARGO_MENU := 400.0


func _mostra_menu() -> void:
	if _editor_da_parte != null:
		_fine_prova()
		return
	_zittisci()
	_ultimo_letto = ""
	# Il telefono non ha menu iniziale: si torna all'ingresso della stanza.
	if _solo_telefono:
		stanza = ""
		partita = null
		_ingresso_telefono("")
		return
	if _telefono:
		_telefono = false
		_mio = ""
		_scala_telefono(false)
	_pacchetto_locale = null
	_pulisci()
	partita = null
	scontro = null
	# Il cancello nel bosco a tutto schermo, appena scurito; il menu a destra,
	# cosi' il cancello resta in vista (su schermi stretti il menu va al centro).
	var sfondo := SfondoMenu.new()
	add_child(sfondo)
	var vista: Vector2 = get_viewport_rect().size
	var largo: bool = vista.x > vista.y * 1.15
	if largo:
		# Il rettangolo dell'immagine sporge a sinistra: il cancello si sposta
		# verso il centro dello spazio libero accanto al menu.
		sfondo.spazio_menu = LARGO_MENU + 80.0
	var velatura := ColorRect.new()
	velatura.color = Color(0, 0, 0, 0.18 if largo else 0.4)
	velatura.set_anchors_preset(Control.PRESET_FULL_RECT)
	velatura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velatura)
	var centro := HBoxContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.alignment = BoxContainer.ALIGNMENT_END if largo else BoxContainer.ALIGNMENT_CENTER
	add_child(centro)
	var verticale := VBoxContainer.new()
	verticale.alignment = BoxContainer.ALIGNMENT_CENTER
	centro.add_child(verticale)
	var quadro: PanelContainer = Stile.pannello_deco(Color(Stile.PANNELLO, 0.88))
	verticale.add_child(quadro)
	if largo:
		var destra := Control.new()
		destra.custom_minimum_size = Vector2(maxf(30.0, vista.x * 0.04), 0)
		centro.add_child(destra)
	var fianco := HBoxContainer.new()
	fianco.add_theme_constant_override("separation", 24)
	quadro.add_child(Stile.margine(fianco, 20))
	var colonna := VBoxContainer.new()
	colonna.custom_minimum_size = Vector2(LARGO_MENU, 0)
	colonna.alignment = BoxContainer.ALIGNMENT_CENTER
	colonna.add_theme_constant_override("separation", 12)
	fianco.add_child(colonna)
	var testa: Label = Stile.titolo("GURPS", 56, Stile.ACCENTO, 300)
	testa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	colonna.add_child(testa)
	var sotto: Label = Stile.intestazione("Il Master digitale - gioco di ruolo universale", 16, Stile.TENUE, 300)
	sotto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	colonna.add_child(sotto)
	var spazio := Control.new()
	spazio.custom_minimum_size = Vector2(0, 8)
	colonna.add_child(spazio)
	if FileAccess.file_exists(SALVATAGGIO):
		var riprendi: Button = Stile.bottone("Riprendi la partita salvata", "primario", Vector2(LARGO_MENU, 52))
		riprendi.pressed.connect(_riprendi)
		colonna.add_child(riprendi)
	var online: Button = Stile.bottone("Entra in una stanza online", "normale", Vector2(LARGO_MENU, 52))
	online.pressed.connect(func(): _apri_ingresso(""))
	colonna.add_child(online)
	var custode: Button = Stile.bottone("Biblioteca (Master)", "normale", Vector2(LARGO_MENU, 52))
	custode.pressed.connect(_apri_custode)
	colonna.add_child(custode)
	for percorso in _avventure_disponibili():
		if percorso.begins_with("res://prove/"):
			continue
		var dati: Dictionary = _leggi_json(percorso)
		if dati.is_empty():
			continue
		var scelta: Button = Stile.bottone(dati.get("titolo", percorso), "normale", Vector2(LARGO_MENU, 52))
		var da_avviare: String = percorso
		scelta.pressed.connect(func(): _scegli_gruppo(_leggi_json(da_avviare), func(d): _nuova_partita(da_avviare, -1, d)))
		colonna.add_child(scelta)
	var squadra: Button = Stile.bottone("Personaggi", "normale", Vector2(LARGO_MENU, 52))
	squadra.pressed.connect(func(): _mostra_investigatori(0))
	colonna.add_child(squadra)
	if rete.configurata():
		var conto: Button = Stile.bottone("Account: %s" % rete.email if not rete.email.is_empty() else "Il tuo account (stesso su tutti i dispositivi)", "piatto", Vector2(LARGO_MENU, 46))
		conto.add_theme_font_size_override("font_size", 14)
		conto.pressed.connect(func(): _pannello_collegamento(_chiudi_velo))
		colonna.add_child(conto)


func _nuova_partita(percorso: String, seme: int, dati: Dictionary = {}) -> void:
	stanza = ""
	percorso_avventura = percorso
	_avvia(dati if not dati.is_empty() else _leggi_json(percorso), seme)


func _avvia(dati: Dictionary, seme: int, gia: Dictionary = {}) -> void:
	_immagini = {}
	var dadi := Dadi.new(seme)
	var gruppo: Array = []
	for scheda in dati.get("investigatori", []):
		var copia: Dictionary = scheda.duplicate(true)
		# Fortuna: 3D6 per 5, tirata all'inizio (chi e' stato creato ha gia' la sua).
		if not copia.get("creato", false) or int(copia.get("fortuna", 0)) <= 0:
			copia["fortuna"] = (dadi.d(6) + dadi.d(6) + dadi.d(6)) * 5
		gruppo.append(Investigatore.da_dizionario(copia, amb))
	if gruppo.is_empty():
		for nome in ["Ada", "Bruno"]:
			gruppo.append(Investigatore.crea({"nome": nome, "caratteristiche": {"FOR": 60, "COS": 55, "TAG": 60, "DES": 60, "FAS": 50, "INT": 65, "POT": 60, "IST": 70}, "fortuna": 50, "oggetti": ["Torcia", "Randello"],
				"abilita": {"Individuare": 55, "Combattere (Rissa)": 50, "Schivare": 40, "Primo Soccorso": 45, "Ascoltare": 40, "Seguire Tracce": 30}}, amb))
	partita = Partita.nuova(dati, amb, gruppo, dadi, gia)
	partita.indagine_libera = bool(dati.get("indagine_libera", false))
	partita.tiri_a_voce = bool(dati.get("tiri_a_voce", false))
	_veterani_a = -1
	attivo = 0
	pagine = [_testo_voci(0)]
	indice_pagina = 0
	_riga = 0
	_mostra_gioco()


## Un modulo zip giocato in solitaria, senza stanza: mappe e documenti
## vengono direttamente dal pacchetto.
var _pacchetto_locale: Pacchetto


# --- Prova dall'editor -----------------------------------------------------

## L'editor resta da parte mentre si prova il modulo; la prova non salva
## niente e non tocca la partita in solitaria di chi gioca.
var _editor_da_parte: EditorAvventura
var _scala_editor: Vector2i


## La prova in corso, o quella lasciata a meta' per correggere.
var _prova: ProvaInCorso


func _collega_prova(editor: EditorAvventura) -> void:
	editor.prova.connect(func(partenza: Dictionary):
		_prova = ProvaInCorso.new(self, editor, partenza)
		_entra_in_prova(editor)
		_avvia(_dati_prova(editor, partenza), randi(), partenza))
	editor.riprendi_prova.connect(func():
		_entra_in_prova(editor)
		_immagini = {}
		_prova.riprendi(_dati_prova(editor, _prova.partenza)))


func _entra_in_prova(editor: EditorAvventura) -> void:
	_editor_da_parte = editor
	_scala_editor = get_window().content_scale_size
	get_window().content_scale_size = Vector2i(1180, 820)
	editor.visible = false
	stanza = ""
	percorso_avventura = ""
	_pacchetto_locale = editor.pacchetto


func _dati_prova(editor: EditorAvventura, partenza: Dictionary) -> Dictionary:
	var dati: Dictionary = editor.avventura.duplicate(true)
	dati["inizio"] = dati.get("inizio", {})
	if not dati.get("luoghi", {}).has(partenza["luogo"]):
		return dati
	dati["inizio"]["luogo"] = partenza["luogo"]
	if partenza["luogo"] != editor.avventura.get("inizio", {}).get("luogo", ""):
		dati["inizio"]["testo"] = str(dati["luoghi"][partenza["luogo"]].get("descrizione", ""))
		dati["inizio"].erase("scena")
	dati["investigatori"] = dati.get("investigatori", []).slice(0, partenza["quanti"])
	return dati


func _fine_prova() -> void:
	var editor: EditorAvventura = _editor_da_parte
	var qui: String = str(partita.posizioni.get(_inv().nome, "")) if partita != null else ""
	_editor_da_parte = null
	partita = null
	scontro = null
	inseguimento = null
	_pacchetto_locale = null
	remove_child(editor)
	_pulisci()
	add_child(editor)
	get_window().content_scale_size = _scala_editor
	editor.visible = true
	editor.si_riprende(_prova != null and not _prova.mosse.is_empty())
	if editor.avventura.get("luoghi", {}).has(qui):
		editor._apri("luoghi", qui)


func gioca_pacchetto(pacchetto: Pacchetto) -> void:
	stanza = ""
	percorso_avventura = ""
	_pacchetto_locale = pacchetto
	_avvia(pacchetto.avventura.duplicate(true), randi())


func _modulo_da_indirizzo(indirizzo: String) -> void:
	var richiesta := HTTPRequest.new()
	add_child(richiesta)
	richiesta.request(indirizzo)
	var r: Array = await richiesta.request_completed
	richiesta.queue_free()
	if r[1] == 200:
		gioca_pacchetto(Pacchetto.leggi(r[3]))


func _riprendi() -> void:
	var salvato: Dictionary = _leggi_json(SALVATAGGIO)
	var dati: Dictionary = _leggi_json(salvato.get("percorso", ""))
	if dati.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SALVATAGGIO))
		_mostra_menu()
		return
	stanza = ""
	_immagini = {}
	percorso_avventura = salvato["percorso"]
	_riprendi_da(salvato, dati)


func _riprendi_da(salvato: Dictionary, dati: Dictionary) -> void:
	partita = Partita.da_dizionario(salvato["partita"], dati, amb)
	_veterani_a = -1
	attivo = clampi(int(salvato.get("attivo", 0)), 0, partita.gruppo.size() - 1)
	pagine = salvato.get("pagine", [])
	if pagine.is_empty():
		pagine = [_testo_voci(0)]
	indice_pagina = pagine.size() - 1
	_riga = 0
	_mostra_gioco()
	_mostra_riassunto()


## Riprendendo una partita: dove eravamo rimasti.
func _mostra_riassunto() -> void:
	var testo: String = Riassunto.di(partita)
	if testo.is_empty():
		return
	var colonna: VBoxContainer = _apri_velo("La volta scorsa")
	var corpo: Label = Stile.a_capo(Stile.etichetta(testo, 17, Stile.TESTO, 640))
	corpo.add_theme_font_override("font", Stile.NARRAZIONE)
	corpo.max_lines_visible = 14
	corpo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	colonna.add_child(corpo)
	var continua: Button = Stile.bottone("Continua", "primario", Vector2(200, 52))
	continua.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	continua.pressed.connect(_chiudi_velo)
	colonna.add_child(continua)


func _salva() -> void:
	if partita != null and _editor_da_parte != null and _prova != null:
		_prova.segna()
	if partita == null or _senza_salvare or _editor_da_parte != null:
		return
	_salva_veterani()
	if not stanza.is_empty():
		_salva_in_stanza()
		return
	var stato: Dictionary = {"percorso": percorso_avventura, "partita": partita.in_dizionario(), "attivo": attivo, "pagine": pagine,
		"titolo": partita.avventura.get("titolo", ""), "aggiornato": Time.get_unix_time_from_system()}
	var file := FileAccess.open(SALVATAGGIO, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(stato))
	_invia_archivio(Archivio.per_archivio(stato))


## La copia online della partita in solitaria: una alla volta, l'ultima vince.
func _invia_archivio(stato: Dictionary) -> void:
	if not rete.configurata() or _archivio.is_empty():
		return
	_da_inviare = stato
	if _invio_archivio:
		return
	_invio_archivio = true
	while not _da_inviare.is_empty():
		var questo: Dictionary = _da_inviare
		_da_inviare = {}
		await rete.salva_partita_archivio(questo)
	_invio_archivio = false


## Investigatori e partita salvata, d'accordo con gli altri dispositivi.
func _sincronizza(aggiorna_vista: bool) -> void:
	if not rete.configurata():
		return
	var prima: bool = FileAccess.file_exists(SALVATAGGIO)
	_archivio = await rete.archivio()
	if _archivio.is_empty():
		return
	rete.segna_dispositivo(_nome_dispositivo())
	if not await Archivio.sincronizza(rete, SALVATAGGIO):
		return
	_sincronizzato = true
	# Se e' comparsa (o sparita) una partita da riprendere, il menu lo mostra.
	if partita == null and _velo == null and FileAccess.file_exists(SALVATAGGIO) != prima:
		_mostra_menu()
	elif aggiorna_vista and _velo != null and _velo.has_meta("investigatori"):
		_mostra_investigatori(int(_velo.get_meta("investigatori")))


## Alla fine dell'avventura gli investigatori creati tornano nello schedario.
func _salva_veterani() -> void:
	if _editor_da_parte != null or partita == null or partita.finale.is_empty() or _veterani_a == partita.diario.size():
		return
	_veterani_a = partita.diario.size()
	# I pregenerati di una campagna li salva solo chi gioca da solo o chi fa
	# il Custode, perche' non finiscano doppi su ogni dispositivo.
	var pregenerati: bool = stanza.is_empty()
	if not pregenerati and not partita.avventura.get("campagna", {}).is_empty() and rete.configurata():
		pregenerati = await rete.ruolo_custode() == "io"
	for scheda in Archivio.riporta(partita, _archivio, pregenerati):
		if rete.configurata() and not _archivio.is_empty():
			rete.salva_investigatore_archivio(scheda)


## In una stanza la partita si salva online. Un salvataggio alla volta: se
## nel frattempo si gioca ancora, alla fine parte quello piu' recente.
func _salva_in_stanza() -> void:
	if _salvataggio_in_corso:
		_da_salvare = true
		return
	_salvataggio_in_corso = true
	_da_salvare = true
	while _da_salvare and partita != null and not stanza.is_empty():
		_da_salvare = false
		var esito: String = await rete.scrivi_stato(stanza, _versione_stanza + 1, _stato_stanza())
		if esito == "ok":
			_versione_stanza += 1
		elif esito == "superato":
			# Un altro giocatore ha mosso nello stesso istante: vale la sua mossa.
			_da_salvare = false
			_salvataggio_in_corso = false
			await _ricarica_stanza("Un altro giocatore ha agito nello stesso momento: vale la sua mossa. Se serve, ripeti la tua.")
			return
	_salvataggio_in_corso = false


func _stato_stanza() -> Dictionary:
	return {"partita": partita.in_dizionario(), "pagine": pagine.slice(maxi(0, pagine.size() - 40))}


# --- Stanza condivisa: tutti vedono la stessa partita ----------------------

func _avvia_sorveglianza() -> void:
	if _sorveglianza == null:
		_sorveglianza = Timer.new()
		_sorveglianza.wait_time = 2.0
		_sorveglianza.timeout.connect(_controlla_stanza)
		add_child(_sorveglianza)
	_sorveglianza.start()


## Ogni due secondi: e' cambiato qualcosa? Una mossa di un altro giocatore,
## la coda del Custode IA, un modulo aggiornato.
func _controlla_stanza() -> void:
	if stanza.is_empty() or partita == null:
		_sorveglianza.stop()
		return
	if _controllo_in_corso:
		return
	_controllo_in_corso = true
	_giri_sorveglianza += 1
	var codice: String = stanza
	if _giri_sorveglianza % 5 == 0:
		var mv: int = await rete.versione_modulo(codice)
		if codice == stanza and mv > _modulo_v:
			await _ricarica_modulo()
	var v: int = await rete.versione_stato(codice)
	var occupato: bool = _salvataggio_in_corso or _in_attesa_ia or _visore_aperto() or (_velo != null and not _velo.has_meta("attesa_scontro"))
	if codice == stanza and v > _versione_stanza and not occupato:
		await _ricarica_stanza("")
	if codice == stanza and partita != null and not _in_attesa_ia:
		_mostra_coda(await rete.coda(codice))
	if codice == stanza and partita != null and not occupato:
		_segui_lettura(await rete.leggi_lettura(codice))
	_controllo_in_corso = false


func _visore_aperto() -> bool:
	for figlio in get_children():
		if figlio is VisoreDocumento and not figlio.is_queued_for_deletion():
			return true
	return false


## Chi sta parlando con il Custode IA, visto dagli altri giocatori.
func _mostra_coda(elenco: Array) -> void:
	if _guida == null or not is_instance_valid(_guida):
		return
	var altri: Array = elenco.filter(func(x): return x["chi"] != rete.uid)
	if altri.is_empty():
		if _guida.has_meta("coda"):
			_guida.remove_meta("coda")
			_avviso("")
			_aggiorna()
		return
	_guida.set_meta("coda", true)
	_avviso("Il Master sta ascoltando %s%s" % [altri[0]["nome"], ": aspetta il tuo turno" if altri.size() == 1 else " (altri %d in coda)" % (altri.size() - 1)])


## Prende lo stato piu' recente della stanza e lo mostra.
func _ricarica_stanza(messaggio: String) -> void:
	var r: Dictionary = await rete.leggi_stato(stanza)
	if r.is_empty() or partita == null or not r["stato"].has("partita"):
		return
	_versione_stanza = int(r["v"])
	var nome_attivo: String = _inv().nome
	var diario_prima: int = partita.diario.size()
	partita = Partita.da_dizionario(r["stato"]["partita"], partita.avventura, amb)
	# Un documento trovato da un altro dispositivo si legge anche qui.
	for i in range(diario_prima, partita.diario.size()):
		if partita.diario[i]["tipo"] == "documento":
			_documento_da_leggere = str(partita.diario[i].get("documento", ""))
			break
	attivo = 0
	for i in range(partita.gruppo.size()):
		if partita.gruppo[i].nome == nome_attivo:
			attivo = i
	pagine = r["stato"].get("pagine", [])
	if pagine.is_empty():
		pagine = [_testo_voci(0)]
	indice_pagina = pagine.size() - 1
	_riga = 0
	# Uno scontro o un inseguimento li guida il dispositivo che li ha
	# cominciati: gli altri aspettano che finiscano.
	var in_corso: bool = not partita.scontro_richiesto.is_empty() or not partita.inseguimento_richiesto.is_empty()
	_scontro_altrui = in_corso and scontro == null and inseguimento == null and r["chi"] != rete.uid
	if not in_corso:
		scontro = null
		inseguimento = null
	if _velo != null and _velo.has_meta("attesa_scontro"):
		_chiudi_velo()
	_senza_salvare = true
	_mostra_gioco()
	_senza_salvare = false
	if _scontro_altrui:
		var colonna: VBoxContainer = _apri_velo("Scontro in corso")
		_velo.set_meta("attesa_scontro", true)
		colonna.add_child(Stile.a_capo(Stile.etichetta("Lo guida il dispositivo di chi l'ha cominciato. Quando finisce, la partita qui si aggiorna da sola.", 16, Stile.TESTO, 560)))
	elif not messaggio.is_empty():
		_avviso(messaggio, true)


## Il Custode ha messo nella stanza una versione nuova del modulo.
func _ricarica_modulo() -> void:
	var r: Dictionary = await rete.entra(stanza, _nome_in_stanza)
	if not r["ok"] or partita == null:
		return
	_modulo_v = int(r.get("modulo_v", 0))
	_mappe_remote = r["mappe"]
	_documenti_remoti = r.get("documenti", {})
	_immagini = {}
	var stato: Dictionary = r["partita"].get("partita", partita.in_dizionario()) if r["partita"].has("partita") else partita.in_dizionario()
	_versione_stanza = int(r.get("versione", _versione_stanza))
	partita = Partita.da_dizionario(stato, r["avventura"], amb)
	attivo = clampi(attivo, 0, partita.gruppo.size() - 1)
	if _velo != null:
		_chiudi_velo()
	_senza_salvare = true
	_mostra_gioco()
	_senza_salvare = false
	var colonna: VBoxContainer = _apri_velo("Modulo aggiornato")
	colonna.add_child(Stile.a_capo(Stile.etichetta("Il Master ha messo nella stanza una versione nuova dell'avventura. La partita continua da dove era.", 16, Stile.TESTO, 560)))
	var continua: Button = Stile.bottone("Continua", "primario", Vector2(200, 52))
	continua.pressed.connect(_chiudi_velo)
	colonna.add_child(continua)


# --- Custode: aprire le stanze dal gioco ---------------------------------

const MIE_STANZE := "user://stanze.json"
func _mie_stanze() -> Array:
	var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(MIE_STANZE)) if FileAccess.file_exists(MIE_STANZE) else null
	return letto if typeof(letto) == TYPE_ARRAY else []


func _scrivi_mie_stanze(elenco: Array) -> void:
	var file := FileAccess.open(MIE_STANZE, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(elenco))


func _apri_custode() -> void:
	var colonna: VBoxContainer = _apri_velo("Biblioteca del Master")
	if not rete.configurata():
		colonna.add_child(Stile.a_capo(Stile.etichetta("Il collegamento online non è configurato in questa versione.", 16, Stile.TENUE, 600)))
		_tasto_chiudi(colonna)
		return
	colonna.add_child(Stile.etichetta("Collegamento in corso", 16, Stile.TENUE, 400))
	var questo: Control = _velo
	var ruolo: String = await rete.ruolo_custode()
	if _velo != questo:
		return
	colonna = _apri_velo("Biblioteca del Master")
	match ruolo:
		"errore":
			colonna.add_child(Stile.a_capo(Stile.etichetta(rete.ultimo_errore if not rete.ultimo_errore.is_empty() else "Collegamento non riuscito.", 16, Stile.ACCENTO, 600)))
		"altro":
			colonna.add_child(Stile.a_capo(Stile.etichetta("Questo dispositivo non è il Master. Se il Master sei tu, entra nel tuo account: su ogni dispositivo con lo stesso account la Biblioteca si apre.", 16, Stile.TESTO, 620)))
			var collega: Button = Stile.bottone("Il tuo account", "primario", Vector2(420, 56))
			collega.pressed.connect(func(): _pannello_collegamento(_apri_custode))
			colonna.add_child(collega)
			var perso: Button = Stile.bottone("La Biblioteca non si apre su nessuno dei miei dispositivi", "normale", Vector2(620, 52))
			perso.pressed.connect(_recupera_custode)
			colonna.add_child(perso)
		"nessuno":
			colonna.add_child(Stile.a_capo(Stile.etichetta("Nessuno è ancora il Master. Il Master apre le stanze e carica le avventure. Non è un dispositivo solo: diventano Master tutti i tuoi dispositivi collegati, il Mac, l'iPad, il telefono.", 16, Stile.TESTO, 600)))
			var divento: Button = Stile.bottone("I miei dispositivi diventano il Master", "primario", Vector2(520, 56))
			divento.pressed.connect(func():
				divento.disabled = true
				await rete.diventa_custode()
				_apri_custode())
			colonna.add_child(divento)
		"io":
			_chiudi_velo()
			_mostra_biblioteca()
			return
	_tasto_chiudi(colonna)


## Se nessun dispositivo e' piu' Custode (browser cancellato, dispositivo
## perso), lo si rinomina dalla console di Firebase, che solo tu puoi aprire.
func _recupera_custode() -> void:
	var colonna: VBoxContainer = _apri_velo("Recupera il Master")
	var mio: String = await rete.archivio()
	await rete.chiedi_custode(_nome_dispositivo())
	colonna = _apri_velo("Recupera il Master")
	colonna.add_child(Stile.a_capo(Stile.etichetta("Solo tu puoi farlo, dalla console di Firebase sul Mac: apri Realtime Database, trova richieste_custode e, dentro, la richiesta di %s. Copia il valore di archivio e incollalo al posto del valore di custode_principale. Poi qui tocca Riprova." % _nome_dispositivo(), 16, Stile.TESTO, 640)))
	colonna.add_child(Stile.etichetta("Il codice da copiare è:", 15, Stile.TENUE, 300))
	var codice := LineEdit.new()
	codice.text = mio
	codice.editable = false
	codice.custom_minimum_size = Vector2(620, 48)
	codice.add_theme_font_size_override("font_size", 18)
	colonna.add_child(codice)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	var riprova: Button = Stile.bottone("Riprova", "primario", Vector2(200, 52))
	riprova.pressed.connect(_apri_custode)
	tasti.add_child(riprova)
	var chiudi: Button = Stile.bottone("Chiudi", "piatto", Vector2(160, 52))
	chiudi.pressed.connect(_chiudi_velo)
	tasti.add_child(chiudi)


func _tasto_chiudi(colonna: VBoxContainer) -> void:
	var chiudi: Button = Stile.bottone("Chiudi", "piatto", Vector2(160, 48))
	chiudi.pressed.connect(_chiudi_velo)
	colonna.add_child(chiudi)


func _pannello_dispositivi() -> void:
	_pannello_collegamento(_chiudi_velo)


func _pannello_stanze() -> void:
	var colonna: VBoxContainer = _apri_velo("Le tue stanze")
	colonna.add_child(Stile.etichetta("Lettura delle stanze", 16, Stile.TENUE, 400))
	var questo: Control = _velo
	var mie: Array = await rete.elenco_stanze()
	if _velo != questo:
		return
	colonna = _apri_velo("Le tue stanze")
	if mie.is_empty():
		colonna.add_child(Stile.etichetta("Non hai ancora aperto stanze.", 16, Stile.TENUE, 400))
	for i in range(maxi(0, mie.size() - 5), mie.size()):
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		colonna.add_child(riga)
		var nome: Label = Stile.etichetta("%s   %s" % [mie[i]["codice"], mie[i]["titolo"]], 16, Stile.TESTO, 300)
		nome.clip_text = true
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga.add_child(nome)
		var codice: String = mie[i]["codice"]
		var entra: Button = Stile.bottone("Entra", "normale", Vector2(110, 44))
		entra.pressed.connect(func(): _entra_in_stanza(codice, "Master"))
		riga.add_child(entra)
		var elimina: Button = Stile.bottone("Elimina", "piatto", Vector2(110, 44))
		elimina.pressed.connect(func():
			elimina.disabled = true
			await rete.elimina_stanza(codice)
			_scrivi_mie_stanze(_mie_stanze().filter(func(v): return v["codice"] != codice))
			_pannello_stanze())
		riga.add_child(elimina)
	_tasto_chiudi(colonna)


func _mostra_editor(p: Pacchetto) -> void:
	_pulisci()
	var editor := EditorAvventura.new(p, rete, amb)
	editor.chiudi.connect(_mostra_biblioteca)
	_collega_prova(editor)
	add_child(editor)


## L'editor da solo, dentro la pagina del traduttore: lo zip arriva dalla
## pagina (window.moduloDaAprire) e ci torna quando si salva.
var _dalla_pagina: JavaScriptObject   # va tenuta viva finche' serve

func _editor_nella_pagina() -> void:
	_pulisci()
	var finestra: JavaScriptObject = JavaScriptBridge.get_interface("window")
	var p: Pacchetto = Pacchetto.leggi(JavaScriptBridge.js_buffer_to_packed_byte_array(finestra.moduloDaAprire))
	if not p.valido():
		finestra.editorDice("errore", p.errore)
		return
	amb = Ambientazione.carica("res://ambientazioni/%s.json" % p.sistema())
	var editor := EditorAvventura.new(p, rete, amb)
	editor.nella_pagina = true
	_collega_prova(editor)
	# Accanto puo' esserci il PDF: l'editor si accontenta di meno spazio.
	get_tree().root.content_scale_size = Vector2i(960, 800)
	editor.mostrato.connect(func(sezione, nome): finestra.editorDice("mostrato", JSON.stringify([sezione, nome])))
	editor.salvato.connect(func(zip): finestra.editorDice("salvato", Marshalls.raw_to_base64(zip)))
	editor.chiudi.connect(func(): finestra.editorDice("chiudi", ""))
	editor.rileggi.connect(func(a): finestra.editorDice("rileggi", a))
	editor.rivedi.connect(func(a): finestra.editorDice("rivedi", a))
	editor.decise.connect(func(d): finestra.editorDice("decise", d))
	editor.pagina_pdf.connect(func(n): finestra.editorDice("pagina", str(n)))
	_dalla_pagina = JavaScriptBridge.create_callback(func(argomenti): editor.ricevi_rilettura(JSON.parse_string(str(argomenti[0]))))
	finestra.riceviRilettura = _dalla_pagina
	add_child(editor)
	# La pagina puo' chiedere una sezione, e in quella una voce precisa.
	var dove: Variant = JSON.parse_string(str(finestra.apriSu)) if finestra.apriSu != null else null
	if dove is Array and dove.size() == 2 and str(dove[0]) == "prova":
		editor.per_la_prova = true
		editor._apri("luoghi", str(dove[1]))
		editor._prova_a_giocare()
	elif dove is Array and dove.size() == 2:
		editor._apri(str(dove[0]), str(dove[1]))
	else:
		editor._apri("panoramica", "")
	finestra.editorDice("pronto", "")


func _mostra_biblioteca() -> void:
	_pulisci()
	var vista := BibliotecaVista.new(rete)
	vista.gioca.connect(_gioca_modulo)
	vista.modifica.connect(_mostra_editor)
	vista.indietro.connect(_mostra_menu)
	vista.stanze.connect(_pannello_stanze)
	vista.impostazioni_ia.connect(_pannello_ia)
	vista.dispositivi.connect(_pannello_dispositivi)
	add_child(vista)


## Un modulo dalla biblioteca: stanza nuova, oppure versione nuova del modulo
## in una stanza gia' aperta con la stessa avventura, senza perdere la partita.
func _gioca_modulo(p: Pacchetto) -> void:
	# Le creature senza illustrazione la prendono dal bestiario, se c'e'.
	await Bestiario.arricchisci(p, rete)
	var nuova := func():
		_chiudi_velo()
		_scegli_gruppo(p.avventura, func(d): _crea_stanza(d, p.mappe_base64(), [], p.documenti_base64()))
	var titolo: String = str(p.avventura.get("titolo", ""))
	var colonna: VBoxContainer = _apri_velo(titolo)
	colonna.add_child(Stile.etichetta("Controllo delle stanze aperte", 16, Stile.TENUE, 400))
	var questo: Control = _velo
	var uguali: Array = (await rete.elenco_stanze()).filter(func(x): return x["titolo"] == titolo)
	if _velo != questo:
		return
	if uguali.is_empty():
		nuova.call()
		return
	colonna = _apri_velo(titolo)
	colonna.add_child(Stile.a_capo(Stile.etichetta("Questa avventura è già in una stanza aperta. Puoi mettere lì il modulo nuovo: la partita continua da dove era e i giocatori lo ricevono da soli, senza uscire.", 16, Stile.TESTO, 620)))
	var esito: Label = Stile.a_capo(Stile.etichetta("", 15, Stile.ACCENTO, 600))
	for i in range(mini(3, uguali.size())):
		var codice: String = uguali[i]["codice"]
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		colonna.add_child(riga)
		var nome: Label = Stile.etichetta("Stanza %s" % codice, 17, Stile.TESTO, 220)
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga.add_child(nome)
		var aggiorna: Button = Stile.bottone("Aggiorna il modulo qui", "primario", Vector2(260, 48))
		aggiorna.pressed.connect(func():
			aggiorna.disabled = true
			esito.text = "Caricamento in corso"
			if await rete.aggiorna_modulo_stanza(codice, p.avventura, p.mappe_base64(), p.documenti_base64()):
				esito.text = "Fatto: la stanza %s ha il modulo nuovo. La partita è rimasta com'era." % codice
			else:
				esito.text = "Non è andata: %s" % rete.ultimo_errore
				aggiorna.disabled = false)
		riga.add_child(aggiorna)
	colonna.add_child(esito)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	var apri: Button = Stile.bottone("Apri una stanza nuova", "normale", Vector2(260, 48))
	apri.pressed.connect(nuova)
	tasti.add_child(apri)
	var chiudi: Button = Stile.bottone("Chiudi", "piatto", Vector2(160, 48))
	chiudi.pressed.connect(_chiudi_velo)
	tasti.add_child(chiudi)


func _crea_stanza(dati: Dictionary, mappe: Dictionary, mancanti: Array = [], documenti: Dictionary = {}) -> void:
	var colonna: VBoxContainer = _apri_velo("Apri una stanza")
	colonna.add_child(Stile.etichetta("Caricamento dell'avventura in corso", 16, Stile.TENUE, 400))
	var codice: String = await rete.apri_stanza(dati, mappe, documenti)
	if codice.is_empty():
		_esito_stanza("", rete.ultimo_errore)
		return
	var mie: Array = _mie_stanze()
	mie.append({"codice": codice, "titolo": dati.get("titolo", "")})
	_scrivi_mie_stanze(mie)
	_esito_stanza(codice, "Mappe non trovate tra i file: %s. Il gioco userà l'elenco delle uscite." % ", ".join(mancanti) if not mancanti.is_empty() else "")


func _esito_stanza(codice: String, avviso: String) -> void:
	var colonna: VBoxContainer = _apri_velo("Stanza aperta" if not codice.is_empty() else "Stanza non aperta")
	if not codice.is_empty():
		_mostra_codice(colonna, codice, "%s?stanza=%s" % [_indirizzo_gioco(), codice],
			"I giocatori inquadrano il QR con la fotocamera, oppure aprono il gioco, toccano Entra in una stanza e scrivono il codice.")
		var entra: Button = Stile.bottone("Entra nella stanza", "primario", Vector2(400, 56))
		entra.pressed.connect(func(): _entra_in_stanza(codice, "Master"))
		colonna.add_child(entra)
	if not avviso.is_empty():
		colonna.add_child(Stile.a_capo(Stile.etichetta(avviso, 15, Stile.ACCENTO, 600)))
	_tasto_chiudi(colonna)


## L'ingresso del telefono: schermo pulito, e con il codice del QR si entra
## subito nella stanza, senza menu ne' biblioteca.
func _ingresso_telefono(codice: String) -> void:
	_solo_telefono = true
	_telefono = true
	_mio = ""
	_scala_telefono(true)
	_pulisci()
	partita = null
	scontro = null
	if codice.is_empty() or not rete.configurata():
		_apri_ingresso("")
		return
	var colonna: VBoxContainer = _apri_velo("GURPS")
	colonna.add_child(Stile.a_capo(Stile.etichetta("Entro nella stanza %s..." % codice, 16, Stile.TENUE, 300)))
	await _entra_in_stanza(codice, _nome_telefono())


func _nome_telefono() -> String:
	var n: String = str(_scelte_telefono().get("_nome", "")).strip_edges()
	return n if not n.is_empty() else "Giocatore"


func _apri_ingresso(messaggio: String, codice_dato: String = "") -> void:
	if _schermo_piccolo() and not _telefono:
		_telefono = true
		_scala_telefono(true)
	var colonna: VBoxContainer = _apri_velo("Entra in una stanza")
	var largo: float = 300.0 if _telefono else 600.0
	if not rete.configurata():
		colonna.add_child(Stile.a_capo(Stile.etichetta("Il collegamento online non è ancora configurato in questa versione.", 16, Stile.TENUE, largo)))
	else:
		colonna.add_child(Stile.a_capo(Stile.etichetta("Scrivi il codice della stanza che ti ha dato il Master, oppure inquadra il suo QR con la fotocamera.", 15, Stile.TENUE, largo)))
	var codice := LineEdit.new()
	codice.placeholder_text = "Codice della stanza"
	codice.max_length = 8
	codice.custom_minimum_size = Vector2(minf(400.0, largo), 52)
	codice.add_theme_font_size_override("font_size", 22)
	codice.editable = rete.configurata()
	codice.text = codice_dato
	colonna.add_child(codice)
	var nome := LineEdit.new()
	nome.placeholder_text = "Il tuo nome"
	nome.max_length = 40
	nome.custom_minimum_size = Vector2(minf(400.0, largo), 52)
	nome.add_theme_font_size_override("font_size", 18)
	nome.editable = rete.configurata()
	if _solo_telefono and _nome_telefono() != "Giocatore":
		nome.text = _nome_telefono()
	colonna.add_child(nome)
	var avviso: Label = Stile.a_capo(Stile.etichetta(messaggio, 15, Stile.ACCENTO, largo))
	colonna.add_child(avviso)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	var annulla: Button = Stile.bottone("Menu completo" if _solo_telefono else "Annulla", "piatto", Vector2(140 if _telefono else 160, 52))
	if _solo_telefono:
		# Chi vuole davvero la biblioteca dal telefono puo' ancora arrivarci.
		annulla.pressed.connect(func():
			_solo_telefono = false
			_mostra_menu())
	else:
		annulla.pressed.connect(_chiudi_velo)
	tasti.add_child(annulla)
	if rete.configurata():
		_partite_online(colonna, nome)
	var entra: Button = Stile.bottone("Entra", "primario", Vector2(150 if _telefono else 200, 52))
	entra.disabled = not rete.configurata()
	entra.pressed.connect(func():
		entra.disabled = true
		avviso.text = "Collegamento in corso"
		if _solo_telefono and not nome.text.strip_edges().is_empty():
			var scelte: Dictionary = _scelte_telefono()
			scelte["_nome"] = nome.text.strip_edges()
			_salva_scelte_telefono(scelte)
		_entra_in_stanza(codice.text, nome.text if not nome.text.strip_edges().is_empty() else "Giocatore"))
	tasti.add_child(entra)


## Le stanze in cui hai gia' giocato, da qualsiasi tuo dispositivo.
func _partite_online(colonna: VBoxContainer, nome: LineEdit) -> void:
	var questo: Control = _velo
	var elenco: Array = await rete.stanze_archivio()
	if _velo != questo or elenco.is_empty():
		return
	colonna.add_child(Stile.intestazione("LE TUE PARTITE ONLINE", 13, Stile.TENUE, 300))
	for i in range(mini(3, elenco.size())):
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		colonna.add_child(riga)
		var titolo: Label = Stile.etichetta("%s   %s" % [elenco[i]["codice"], elenco[i]["titolo"]], 15 if _telefono else 16, Stile.TESTO, 130 if _telefono else 300)
		titolo.clip_text = true
		titolo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga.add_child(titolo)
		var codice: String = elenco[i]["codice"]
		var torna: Button = Stile.bottone("Rientra", "normale", Vector2(110, 44))
		torna.pressed.connect(func(): _entra_in_stanza(codice, nome.text if not nome.text.strip_edges().is_empty() else "Giocatore"))
		riga.add_child(torna)
		var togli: Button = Stile.bottone("Togli", "piatto", Vector2(70 if _telefono else 90, 44))
		togli.pressed.connect(func():
			togli.disabled = true
			await rete.dimentica_stanza(codice)
			_apri_ingresso(""))
		riga.add_child(togli)


func _entra_in_stanza(codice: String, nome: String) -> void:
	var r: Dictionary = await rete.entra(codice, nome)
	if not r["ok"]:
		_apri_ingresso(rete.ultimo_errore)
		return
	stanza = r["codice"]
	_versione_stanza = int(r.get("versione", 0))
	_modulo_v = int(r.get("modulo_v", 0))
	_nome_in_stanza = nome
	_scontro_altrui = false
	_avvia_sorveglianza()
	if rete.configurata():
		rete.ricorda_stanza(stanza, str(r.get("titolo", r["avventura"].get("titolo", ""))))
	percorso_avventura = ""
	_mappe_remote = r["mappe"]
	_documenti_remoti = r.get("documenti", {})
	_immagini = {}
	if r["partita"].has("partita"):
		_riprendi_da(r["partita"], r["avventura"])
	else:
		_avvia(r["avventura"], -1)
	# Dal telefono si sceglie il proprio investigatore; la scelta resta per la stanza.
	if _schermo_piccolo() and partita != null:
		var scelto: String = str(_scelte_telefono().get(stanza, ""))
		if partita.gruppo.any(func(x): return x.nome == scelto):
			_diventa_telefono(scelto)
		else:
			_scegli_ruolo()


## Un telefono: lo schermo e' piccolo (sul web, meno di 600 punti sul lato corto).
func _schermo_piccolo() -> bool:
	if _forza_telefono:
		return true
	if OS.has_feature("web"):
		return float(JavaScriptBridge.eval("Math.min(window.innerWidth, window.innerHeight)", true)) < 600.0
	return false


## Sul telefono il gioco si disegna per uno schermo largo 450 punti.
func _scala_telefono(acceso: bool) -> void:
	get_window().content_scale_size = Vector2i(450, 820) if acceso else Vector2i(1180, 820)


const SCELTE_TELEFONO := "user://telefono.json"


func _scelte_telefono() -> Dictionary:
	var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCELTE_TELEFONO)) if FileAccess.file_exists(SCELTE_TELEFONO) else null
	return letto if typeof(letto) == TYPE_DICTIONARY else {}


func _salva_scelte_telefono(scelte: Dictionary) -> void:
	var f := FileAccess.open(SCELTE_TELEFONO, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(scelte))


func _scegli_ruolo() -> void:
	_telefono = true
	_scala_telefono(true)
	if _solo_telefono:
		_pulisci()
	var colonna: VBoxContainer = _apri_velo("Chi sei?")
	colonna.add_child(Stile.a_capo(Stile.etichetta("Scegli il tuo personaggio: su questo telefono vedrai la sua scheda, quello che il gruppo ha scoperto e le sue azioni. Il racconto e la mappa restano sulla TV.", 15, Stile.TENUE, 300)))
	for inv in partita.gruppo:
		var b: Button = Stile.bottone_azione(inv.nome, inv.professione, "normale")
		b.custom_minimum_size = Vector2(300, 56)
		var nome: String = inv.nome
		b.pressed.connect(func(): _diventa_telefono(nome))
		colonna.add_child(b)
	if _solo_telefono:
		var esci: Button = Stile.bottone("Esci dalla stanza", "piatto", Vector2(300, 48))
		esci.pressed.connect(func(): _mostra_menu())
		colonna.add_child(esci)
	else:
		var tv: Button = Stile.bottone("Questo è lo schermo del tavolo", "piatto", Vector2(300, 48))
		tv.pressed.connect(func():
			_telefono = false
			_scala_telefono(false)
			_chiudi_velo()
			_mostra_gioco())
		colonna.add_child(tv)


func _diventa_telefono(nome: String) -> void:
	_telefono = true
	_mio = nome
	# Da ora le cose private di questo investigatore vanno solo su questo telefono.
	if partita != null and not stanza.is_empty() and not partita.in_mano.has(nome):
		partita.in_mano[nome] = true
		_salva()
	_scala_telefono(true)
	var scelte: Dictionary = _scelte_telefono()
	if not stanza.is_empty():
		scelte[stanza] = nome
		_salva_scelte_telefono(scelte)
	_chiudi_velo()
	_mostra_gioco()


# --- Costruzione della schermata ----------------------------------------

func _mostra_gioco() -> void:
	_pulisci()
	var tutto := VBoxContainer.new()
	tutto.set_anchors_preset(Control.PRESET_FULL_RECT)
	tutto.add_theme_constant_override("separation", 0)
	add_child(tutto)
	# Barra in alto.
	var barra: PanelContainer = Stile.pannello(Stile.BARRA, Stile.BORDO)
	barra.custom_minimum_size = Vector2(0, 56)
	tutto.add_child(barra)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 24)
	barra.add_child(riga)
	riga.add_child(Stile.titolo(partita.avventura.get("titolo", "GURPS"), 22, Stile.ACCENTO, 240))
	_luogo = Stile.etichetta("", 14, Stile.TENUE, 260)
	riga.add_child(_luogo)
	_ora = Stile.etichetta("", 14, Stile.TENUE, 120)
	riga.add_child(_ora)
	# Quanto e' costato finora il Custode IA in questa sessione.
	if ia.online() and ia.pronta():
		_costo_ia = Stile.etichetta("", 14, Stile.TENUE, 150)
		riga.add_child(_costo_ia)
		_aggiorna_costo_ia()
	var spazio := Control.new()
	spazio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga.add_child(spazio)
	var menu: Button = Stile.bottone("Menu", "piatto", Vector2(96, 40))
	menu.pressed.connect(_apri_menu)
	if _editor_da_parte != null:
		menu.visible = false
		tutto.add_child(_prova.striscia())
	riga.add_child(menu)
	# Corpo a tre colonne.
	var corpo := HBoxContainer.new()
	corpo.add_theme_constant_override("separation", 16)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bordo: MarginContainer = Stile.margine(corpo, 16)
	bordo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tutto.add_child(bordo)
	_colonna_m = _colonna_mappa()
	corpo.add_child(_colonna_m)
	_colonna_c = _colonna_centro()
	corpo.add_child(_colonna_c)
	_scheda = VBoxContainer.new()
	_scheda.add_theme_constant_override("separation", 10)
	corpo.add_child(_scheda)
	_disponi()
	_vista_tel = null
	if _telefono:
		# Sul telefono la schermata della TV resta nascosta: la vista del
		# telefono si prende la carta del racconto, le azioni e la mappa.
		gruppo_unito = false
		tutto.visible = false
		_vista_tel = VistaTelefono.new(self)
		add_child(_vista_tel)
		var carta: Control = _colonna_c.get_child(0)
		var fondo: Control = _libero.get_parent()
		_vista_tel.costruisci(carta, _guida, _griglia, fondo, _cornice_mappa)
	_aggiorna()


## Larghezze delle colonne secondo quello che e' aperto: mappa grande,
## scheda aperta o chiusa (in quel caso resta una striscia di ritratti).
func _disponi() -> void:
	if _colonna_m == null or not is_instance_valid(_colonna_m):
		return
	_colonna_c.visible = not _mappa_grande
	_scheda.visible = not _mappa_grande
	_colonna_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_colonna_m.size_flags_stretch_ratio = 3.0 if _mappa_grande else 0.8
	_colonna_m.custom_minimum_size.x = 300.0 if _scheda_aperta else 340.0
	_scheda.custom_minimum_size = Vector2(272 if _scheda_aperta else 96, 0)
	if _ingrandisci != null and is_instance_valid(_ingrandisci):
		_ingrandisci.text = "Torna al racconto" if _mappa_grande else "Ingrandisci la mappa"


func _alterna_mappa() -> void:
	_mappa_grande = not _mappa_grande
	_disponi()
	_aggiorna()


func _alterna_scheda() -> void:
	_scheda_aperta = not _scheda_aperta
	_disponi()
	_aggiorna()


func _colonna_mappa() -> Control:
	var colonna := VBoxContainer.new()
	colonna.custom_minimum_size = Vector2(340, 0)
	colonna.add_theme_constant_override("separation", 8)
	var cornice: PanelContainer = Stile.pannello(Stile.SCURO, Stile.BORDO)
	cornice.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonna.add_child(cornice)
	_cornice_mappa = cornice
	_campo = VBoxContainer.new()
	_campo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_campo.add_theme_constant_override("separation", 8)
	_campo.visible = false
	colonna.add_child(_campo)
	var pila := VBoxContainer.new()
	cornice.add_child(pila)
	_mappa = MappaVista.new()
	_mappa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mappa.luogo_scelto.connect(_vai)
	pila.add_child(_mappa)
	_uscite = VBoxContainer.new()
	_uscite.add_theme_constant_override("separation", 8)
	pila.add_child(_uscite)
	var sotto := HBoxContainer.new()
	sotto.add_theme_constant_override("separation", 8)
	colonna.add_child(sotto)
	_unito = Stile.bottone("", "piatto", Vector2(150, 44))
	_unito.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_unito.add_theme_font_size_override("font_size", 14)
	_unito.pressed.connect(func(): gruppo_unito = not gruppo_unito; _aggiorna())
	sotto.add_child(_unito)
	_ingrandisci = Stile.bottone("Ingrandisci la mappa", "piatto", Vector2(150, 44))
	_ingrandisci.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ingrandisci.add_theme_font_size_override("font_size", 14)
	_ingrandisci.pressed.connect(_alterna_mappa)
	sotto.add_child(_ingrandisci)
	var aiuto: Label = Stile.a_capo(Stile.etichetta("Tocca un luogo per andarci. Un dito sposta la mappa, due la ingrandiscono.", 13, Stile.TENUE, 300))
	aiuto.set_meta("aiuto_mappa", true)
	colonna.add_child(aiuto)
	return colonna


func _colonna_centro() -> Control:
	var colonna := VBoxContainer.new()
	colonna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonna.custom_minimum_size = Vector2(400, 0)
	colonna.add_theme_constant_override("separation", 10)
	var cornice := PanelContainer.new()
	var carta: StyleBoxFlat = Stile.riquadro(Stile.PERGAMENA, Stile.PERGAMENA_BORDO, 6, 2)
	carta.shadow_color = Color(0, 0, 0, 0.45)
	carta.shadow_size = 10
	carta.shadow_offset = Vector2(0, 4)
	carta.set_content_margin_all(14)
	cornice.add_theme_stylebox_override("panel", carta)
	cornice.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cornice.add_child(CorniceDeco.new(Color(Stile.INCHIOSTRO_TENUE, 0.7), 4.0, 12.0))
	colonna.add_child(cornice)
	var dentro := VBoxContainer.new()
	dentro.add_theme_constant_override("separation", 10)
	cornice.add_child(Stile.margine(dentro, 16))
	var testata := HBoxContainer.new()
	testata.add_theme_constant_override("separation", 12)
	dentro.add_child(testata)
	_volto_titolo = Volto.new()
	_volto_titolo.custom_minimum_size = Vector2(52, 64)
	_volto_titolo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volto_titolo.visible = false
	_volto_titolo.mouse_filter = Control.MOUSE_FILTER_STOP
	_volto_titolo.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed) or (e is InputEventScreenTouch and not e.pressed):
			_ingrandisci_volto_titolo())
	testata.add_child(_volto_titolo)
	_titolo = Stile.dattilo("", 24, Stile.INCHIOSTRO, 300)
	_titolo.clip_text = true
	_titolo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_titolo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	testata.add_child(_titolo)
	var filetto := ColorRect.new()
	filetto.color = Color(Stile.PERGAMENA_BORDO, 0.8)
	filetto.custom_minimum_size = Vector2(0, 1)
	dentro.add_child(filetto)
	# Il testo sta in una finestra che non cresce: quello che non entra si sfoglia.
	_finestra = Control.new()
	_finestra.clip_contents = true
	_finestra.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_finestra.custom_minimum_size = Vector2(300, 120)
	dentro.add_child(_finestra)
	_testo = RichTextLabel.new()
	_testo.bbcode_enabled = true
	_testo.scroll_active = false
	_testo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_testo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_testo.add_theme_font_override("normal_font", Stile.NARRAZIONE)
	_testo.add_theme_font_override("italics_font", Stile.NARRAZIONE_CORSIVO)
	_testo.add_theme_font_override("bold_font", Stile.NARRAZIONE_GRASSETTO)
	for chiave in ["normal_font_size", "italics_font_size", "bold_font_size"]:
		_testo.add_theme_font_size_override(chiave, 19)
	_testo.add_theme_color_override("default_color", Stile.INCHIOSTRO)
	_testo.add_theme_constant_override("line_separation", -2)
	_testo.add_theme_constant_override("paragraph_separation", 8)
	_finestra.add_child(_testo)
	_finestra.resized.connect(func(): _impagina.call_deferred())
	# Il dado: decine e unita' disegnate come due dadi a dieci facce.
	_dado = PanelContainer.new()
	_dado.add_theme_stylebox_override("panel", Stile.riquadro(Color("1b2733", 0.07), Stile.PERGAMENA_BORDO, 6, 1))
	dentro.add_child(_dado)
	var riga_dado := HBoxContainer.new()
	riga_dado.add_theme_constant_override("separation", 8)
	_dado.add_child(riga_dado)
	_dado_decine = _faccia_dado()
	riga_dado.add_child(_dado_decine)
	_dado_unita = _faccia_dado()
	riga_dado.add_child(_dado_unita)
	_dado_terzo = _faccia_dado()
	riga_dado.add_child(_dado_terzo)
	var parole := VBoxContainer.new()
	parole.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parole.add_theme_constant_override("separation", 0)
	riga_dado.add_child(parole)
	_dado_esito = Stile.titolo("", 18, Stile.INCHIOSTRO, 200)
	parole.add_child(_dado_esito)
	_dado_testo = Stile.a_capo(Stile.etichetta("", 13, Stile.INCHIOSTRO_TENUE, 200))
	parole.add_child(_dado_testo)
	var sfoglia := HBoxContainer.new()
	dentro.add_child(sfoglia)
	_indietro = _bottone_carta("Indietro")
	_indietro.pressed.connect(func(): _sfoglia(-1))
	sfoglia.add_child(_indietro)
	_conta_pagine = Stile.etichetta("", 13, Stile.INCHIOSTRO_TENUE, 160)
	_conta_pagine.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_conta_pagine.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfoglia.add_child(_conta_pagine)
	_avanti = _bottone_carta("Avanti")
	_avanti.pressed.connect(func(): _sfoglia(1))
	sfoglia.add_child(_avanti)
	_guida = Stile.etichetta("", 13, Stile.TENUE, 300)
	_guida.clip_text = true
	colonna.add_child(_guida)
	_griglia = GridContainer.new()
	_griglia.columns = 2
	_griglia.add_theme_constant_override("h_separation", 8)
	_griglia.add_theme_constant_override("v_separation", 8)
	_griglia.custom_minimum_size = Vector2(0, 58 * 3 + 16)
	colonna.add_child(_griglia)
	var fondo_riga := HBoxContainer.new()
	fondo_riga.add_theme_constant_override("separation", 8)
	colonna.add_child(fondo_riga)
	_libero = LineEdit.new()
	_libero.custom_minimum_size = Vector2(140, 44)
	_libero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_libero.max_length = 300
	_libero.add_theme_stylebox_override("normal", Stile.riquadro(Stile.SCURO, Stile.BORDO_CHIARO))
	_libero.add_theme_stylebox_override("read_only", Stile.riquadro(Stile.SCURO, Stile.BORDO))
	_libero.add_theme_color_override("font_placeholder_color", Color(Stile.TENUE, 0.7))
	_libero.text_submitted.connect(func(_t): _testo_libero())
	fondo_riga.add_child(_libero)
	_invia = Stile.bottone("Fai", "primario", Vector2(70, 44))
	_invia.pressed.connect(_testo_libero)
	fondo_riga.add_child(_invia)
	_altre = Stile.bottone("Altre azioni", "piatto", Vector2(190, 44))
	_altre.pressed.connect(func(): _pagina_azioni += 1; _aggiorna())
	fondo_riga.add_child(_altre)
	return colonna


func _faccia_dado() -> Label:
	var l: Label = Stile.dattilo("", 26, Stile.PERGAMENA, 50)
	l.custom_minimum_size = Vector2(50, 50)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var faccia: StyleBoxFlat = Stile.riquadro(Color("b3261e"), Color("5e130e"), 9, 2)
	faccia.set_content_margin_all(0)
	l.add_theme_stylebox_override("normal", faccia)
	return l


func _bottone_carta(testo: String) -> Button:
	var b := Button.new()
	b.text = testo
	b.custom_minimum_size = Vector2(110, 44)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Stile.TITOLI)
	b.add_theme_font_size_override("font_size", 16)
	var vuoto: StyleBoxFlat = Stile.riquadro(Color(0, 0, 0, 0), Stile.PERGAMENA_BORDO, 6, 1)
	b.add_theme_stylebox_override("normal", vuoto)
	b.add_theme_stylebox_override("hover", Stile.riquadro(Color("1b2733", 0.08), Stile.INCHIOSTRO_TENUE, 6, 1))
	b.add_theme_stylebox_override("pressed", Stile.riquadro(Color("1b2733", 0.15), Stile.INCHIOSTRO_TENUE, 6, 1))
	b.add_theme_stylebox_override("disabled", Stile.riquadro(Color(0, 0, 0, 0), Color(Stile.PERGAMENA_BORDO, 0.4), 6, 1))
	for stato in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(stato, Stile.INCHIOSTRO)
	b.add_theme_color_override("font_disabled_color", Color(Stile.INCHIOSTRO, 0.3))
	return b


# --- Aggiornamento -------------------------------------------------------

func _inv() -> Investigatore:
	return partita.gruppo[attivo]


func _aggiorna() -> void:
	if partita == null:
		return
	# Uno scontro richiesto dall'avventura parte da solo.
	while not _scontro_altrui and scontro == null and not partita.scontro_richiesto.is_empty() and partita.finale.is_empty():
		var prima: int = partita.diario.size()
		scontro = Scontro.avvia(partita, partita.scontro_richiesto)
		_bersaglio = ""
		_nuova_pagina(prima)
		if scontro.finito:
			scontro = null
		else:
			_presenta_creature.call_deferred()
	while not _scontro_altrui and scontro == null and inseguimento == null and not partita.inseguimento_richiesto.is_empty() and partita.finale.is_empty():
		var prima_corsa: int = partita.diario.size()
		inseguimento = Inseguimento.avvia(partita, partita.inseguimento_richiesto)
		_nuova_pagina(prima_corsa)
		if inseguimento.finito:
			inseguimento = null
		# Un inseguimento perso puo' far partire uno scontro.
		while scontro == null and not partita.scontro_richiesto.is_empty() and partita.finale.is_empty():
			var prima_s: int = partita.diario.size()
			scontro = Scontro.avvia(partita, partita.scontro_richiesto)
			_bersaglio = ""
			_nuova_pagina(prima_s)
			if scontro.finito:
				scontro = null
	if inseguimento != null and not inseguimento.attesa.is_empty():
		for i in range(partita.gruppo.size()):
			if partita.gruppo[i].nome == inseguimento.attesa["chi"]:
				attivo = i
	if scontro != null and not scontro.attesa.is_empty():
		for i in range(partita.gruppo.size()):
			if partita.gruppo[i].nome == scontro.attesa["chi"]:
				attivo = i
	if _telefono and not _mio.is_empty() and (scontro == null or scontro.attesa.is_empty()) and (inseguimento == null or inseguimento.attesa.is_empty()):
		for i in range(partita.gruppo.size()):
			if partita.gruppo[i].nome == _mio:
				attivo = i
	var inv: Investigatore = _inv()
	var qui: Dictionary = partita.luogo(partita.luogo_di(inv))
	_luogo.text = "Luogo: %s" % qui.get("nome", "")
	var data: String = partita.data_testo()
	_ora.text = "%s, ore %s" % [data.left(1).to_upper() + data.substr(1), partita.ora()] if not data.is_empty() else "Ore %s" % partita.ora()
	_titolo.text = "Scontro, round %d" % scontro.numero_round if scontro != null else qui.get("nome", "")
	_aggiorna_volto_titolo()
	_unito.text = "Il gruppo insieme" if gruppo_unito else "Solo chi agisce"
	_unito.visible = partita.gruppo.size() > 1
	_aggiorna_mappa()
	# La scena di dialogo e' nello stato della partita: la vedono tutti.
	var con_chi: String = partita.dialogo_con(_inv())
	if not con_chi.is_empty():
		_interlocutore = con_chi
	elif partita.dialogo.is_empty():
		_mappa_nel_dialogo = false
	_aggiorna_campo()
	_aggiorna_azioni()
	_aggiorna_libero()
	_aggiorna_scheda()
	_mostra_pagina()
	if _vista_tel != null and is_instance_valid(_vista_tel):
		_vista_tel.aggiorna()
	_salva()


func _immagine(nome: String) -> Texture2D:
	if not _immagini.has(nome):
		var immagine := Image.new()
		_immagini[nome] = null
		if stanza.is_empty() and _pacchetto_locale != null:
			var tex: Texture2D = _pacchetto_locale.immagine(nome)
			_immagini[nome] = tex
		elif not stanza.is_empty():
			# In una stanza le mappe arrivano dal Custode, codificate in base64.
			for id in partita.avventura.get("mappe", {}):
				if partita.avventura["mappe"][id].get("file", "") == nome and _mappe_remote.has(id):
					if _carica_buffer(immagine, Marshalls.base64_to_raw(_mappe_remote[id])):
						_immagini[nome] = ImageTexture.create_from_image(immagine)
			for id in partita.avventura.get("documenti", {}):
				if str(partita.avventura["documenti"][id].get("file", "")) == nome and _documenti_remoti.has(id):
					if _carica_buffer(immagine, Marshalls.base64_to_raw(_documenti_remoti[id])):
						_immagini[nome] = ImageTexture.create_from_image(immagine)
			var volto: String = Pacchetto.chiave_volto(nome)
			if _immagini[nome] == null and _documenti_remoti.has(volto):
				if _carica_buffer(immagine, Marshalls.base64_to_raw(_documenti_remoti[volto])):
					_immagini[nome] = ImageTexture.create_from_image(immagine)
		else:
			var percorso: String = percorso_avventura.get_base_dir().path_join(nome)
			if FileAccess.file_exists(percorso) and immagine.load(ProjectSettings.globalize_path(percorso)) == OK:
				_immagini[nome] = ImageTexture.create_from_image(immagine)
	# Un'immagine non ancora arrivata (i documenti della stanza arrivano dopo)
	# non resta "mancante" per sempre: si riprova la volta dopo.
	var trovata: Texture2D = _immagini[nome]
	if trovata == null:
		_immagini.erase(nome)
	return trovata


## PNG, JPG o WEBP: si prova finche' uno funziona.
static func _carica_buffer(immagine: Image, byte: PackedByteArray) -> bool:
	if byte.size() > 3 and byte[0] == 0x89:
		return immagine.load_png_from_buffer(byte) == OK
	if byte.size() > 3 and byte[0] == 0xFF:
		return immagine.load_jpg_from_buffer(byte) == OK
	return immagine.load_webp_from_buffer(byte) == OK or immagine.load_png_from_buffer(byte) == OK


## I documenti trovati, con la loro immagine (se il modulo ce l'ha).
func _documenti_trovati() -> Array:
	var elenco: Array = []
	for id in partita.documenti:
		var d: Dictionary = partita.avventura.get("documenti", {}).get(id, {})
		var t: Texture2D = _immagine(str(d.get("file", ""))) if d.has("file") else null
		if t != null:
			elenco.append({"id": id, "titolo": str(d.get("titolo", id)), "texture": t})
	return elenco


func _apri_documento(id: String = "") -> void:
	var elenco: Array = _documenti_trovati()
	if elenco.is_empty():
		return
	var da: int = elenco.size() - 1
	for i in range(elenco.size()):
		if elenco[i]["id"] == id:
			da = i
	var visore := VisoreDocumento.new(elenco, da)
	add_child(visore)


func _chiudi_visore() -> void:
	for figlio in get_children():
		if figlio is VisoreDocumento:
			figlio.queue_free()


func _aggiorna_mappa() -> void:
	var inv: Investigatore = _inv()
	var qui: String = partita.luogo_di(inv)
	var zona: String = partita.luogo(qui).get("zona", "")
	var libero: bool = scontro == null and partita.finale.is_empty() and partita.in_sospeso.is_empty() and inv.puo_agire()
	var raggiungibili: Dictionary = {}
	if libero:
		for u in partita.uscite(inv):
			raggiungibili[u["verso"]] = int(u.get("minuti", 1))
	var scelta: Dictionary = {}
	var id_mappa: String = ""
	for id in partita.avventura.get("mappe", {}):
		if partita.avventura["mappe"][id].get("zone", []).has(zona):
			scelta = partita.avventura["mappe"][id]
			id_mappa = id
	var immagine: Texture2D = _immagine(scelta.get("file", "")) if not scelta.is_empty() else null
	_mappa.visible = immagine != null
	_uscite.visible = immagine == null
	_uscite.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if immagine == null:
		# Senza mappa disegnata, le uscite sono un elenco di pulsanti.
		Stile.svuota(_uscite)
		_uscite.add_child(Stile.intestazione("USCITE", 13, Stile.TENUE, 200))
		for id in raggiungibili:
			var va: Button = Stile.bottone("%s, %s" % [partita.luogo(id).get("nome", id), Partita.durata(raggiungibili[id])], "normale", Vector2(340, 48))
			var meta: String = id
			va.pressed.connect(func(): _vai(meta))
			_uscite.add_child(va)
		return
	var segnaposti: Array = []
	# Negli interni, dove non si e' ancora stati si legge solo la direzione.
	var anonime: bool = bool(scelta.get("uscite_anonime", false))
	for id in partita.avventura.get("luoghi", {}):
		var dove: Dictionary = partita.luogo(id).get("mappa", {})
		if not dove.has(id_mappa):
			continue
		if not (id == qui or raggiungibili.has(id) or partita.visitati.has(id)) or not partita.appare(id):
			continue
		# Certi luoghi, come la scialuppa di partenza, si vedono solo finche' ci si e'.
		if partita.luogo(id).get("solo_se_presenti", false) and id != qui:
			continue
		var stato: String = "qui" if id == qui else ("uscita" if raggiungibili.has(id) else "visto")
		var nome_luogo: String = partita.luogo(id).get("nome", id)
		if stato == "uscita" and anonime and not partita.visitati.has(id):
			nome_luogo = _uscita_anonima(id, qui, id_mappa)
		if stato == "uscita":
			nome_luogo += ", " + Partita.durata(raggiungibili[id])
		segnaposti.append({"id": id, "nome": nome_luogo, "pos": Vector2(dove[id_mappa][0], dove[id_mappa][1]), "stato": stato})
	# Le uscite verso luoghi che su questa mappa non ci sono (la casa di fronte
	# sta sulla mappa del quartiere, non su quella della citta'): segnaposti sul
	# bordo, dove c'e' piu' spazio, perche' le etichette non si coprano.
	var fuori_mappa: Array = raggiungibili.keys().filter(func(id): return not partita.luogo(id).get("mappa", {}).has(id_mappa) and partita.appare(id))
	for k in range(fuori_mappa.size()):
		var pos: Vector2 = _bordo_libero(segnaposti)
		var id_f: String = fuori_mappa[k]
		var nome_f: String = partita.luogo(id_f).get("nome", id_f)
		if anonime and not partita.visitati.has(id_f):
			nome_f = str(partita.luogo(id_f).get("uscita_anonima", "Un altro passaggio"))
		segnaposti.append({"id": id_f, "nome": "%s, %s" % [nome_f, Partita.durata(raggiungibili[id_f])], "pos": pos, "stato": "uscita", "fuori_mappa": true})
	var pedine: Array = []
	for i in range(partita.gruppo.size()):
		var membro: Investigatore = partita.gruppo[i]
		if not membro.morto and not _nascosto_qui(membro):
			pedine.append({"sigla": _sigla(membro.nome), "colore": Stile.PEDINE[i % Stile.PEDINE.size()], "luogo": partita.luogo_di(membro), "volto": _volto_di(membro), "token": Pedine.di(membro)})
	_mappa.riempi = bool(scelta.get("riempi", false)) or _telefono
	# Ogni mappa e' coperta finche' non la si esplora, salvo "velo": false.
	_mappa.mostra(immagine, segnaposti, pedine, scelta.get("etichette", "sotto"), partita.nebbie(id_mappa), scelta.get("velo", true), partita.stanze_svelate(id_mappa))


## Il punto del bordo della mappa piu' lontano dai segnaposti gia' messi. Le
## etichette sono larghe e basse: la distanza in verticale vale il doppio.
func _bordo_libero(segnaposti: Array) -> Vector2:
	var meglio := Vector2(0.5, 0.9)
	var lontano: float = -1.0
	for y in [0.9, 0.06, 0.5]:
		for x in [0.14, 0.86, 0.5]:
			if x == 0.5 and y == 0.5:
				continue
			var vicino: float = 9.0
			for s in segnaposti:
				var d: Vector2 = Vector2(x, y) - s["pos"]
				vicino = minf(vicino, Vector2(d.x, d.y * 2.0).length())
			if vicino > lontano + 0.001:
				lontano = vicino
				meglio = Vector2(x, y)
	return meglio


func _sigla(nome: String) -> String:
	var parole: PackedStringArray = nome.split(" ", false)
	if parole.size() >= 2:
		return (parole[0].left(1) + parole[parole.size() - 1].left(1)).to_upper()
	return nome.left(2).to_upper()


func _aggiorna_azioni() -> void:
	Stile.svuota(_griglia)
	var voci: Array = []
	_avviso("")
	_guida.text = ""
	var inv: Investigatore = _inv()
	if not partita.finale.is_empty():
		# Fase di sviluppo: il tempo libero si puo' passare con un trascorso.
		var conforti: Array = [] if inv.gurps else partita.azioni_sviluppo(inv)
		_guida.text = ("La partita è finita. %s ha %d punti personaggio da spendere: dal menu, Personaggi, Spendi." % [inv.nome, inv.punti_liberi]) if inv.gurps and inv.punti_liberi > 0 else ("Fase di sviluppo: %s può cercare conforto in un trascorso." % inv.nome if not conforti.is_empty() else "La partita è finita.")
		for c in conforti:
			var voce: String = c["voce"]
			var chi: Investigatore = inv
			voci.append({"titolo": c["titolo"], "sotto": "Tiro Sanità: +1D6 o -1. " + c["sotto"], "tipo": "normale", "fai": func(): _gioca(func(): partita.sostieni(chi, voce))})
		voci.append({"titolo": "Torna al menu", "sotto": "I personaggi creati da te tornano nello schedario", "tipo": "primario", "fai": _fine_partita})
	elif scontro != null:
		voci = _voci_scontro()
	elif inseguimento != null:
		voci = _voci_inseguimento()
	elif not partita.in_sospeso.is_empty():
		var sospeso: Dictionary = partita.in_sospeso
		_guida.text = "Tiro fallito. Che cosa fai?"
		if sospeso["forzabile"]:
			voci.append({"titolo": "Forza il tiro", "sotto": "Secondo tentativo: se fallisce, conseguenze", "tipo": "normale", "fai": func(): _gioca(func(): partita.forza_sospeso())})
		if sospeso["fortuna"] and inv.gurps:
			voci.append({"titolo": "Usa la Fortuna", "sotto": "Ritiri due volte e tieni il migliore. Torna pronta dopo %d minuti di gioco" % partita._trova(sospeso["chi"]).fortuna_ogni(), "tipo": "primario", "fai": func(): _gioca(func(): partita.fortuna_sospeso())})
		elif sospeso["fortuna"]:
			voci.append({"titolo": "Spendi %d %s Fortuna" % [sospeso["prova"]["fortuna_necessaria"], "punto" if sospeso["prova"]["fortuna_necessaria"] == 1 else "punti"], "sotto": "Ne hai %d" % partita._trova(sospeso["chi"]).fortuna, "tipo": "normale", "fai": func(): _gioca(func(): partita.fortuna_sospeso())})
		voci.append({"titolo": "Accetta il fallimento", "sotto": "", "tipo": "normale", "fai": func(): _gioca(func(): partita.accetta_sospeso())})
	elif not inv.puo_agire():
		_guida.text = "%s non può agire. Scegli un altro personaggio." % inv.nome
		if partita.ferma() and scontro == null and inseguimento == null:
			_guida.text = "%s non può agire, e nessun altro può farlo per lui." % inv.nome
			(func(): if partita != null and partita.ferma(): _gioca(func(): partita.sblocca())).call_deferred()
	elif partita.gruppo.size() > 1 and not partita.di_turno(inv):
		# Gruppo diviso: tocca a chi e' piu' indietro nell'orario.
		var tocca: Investigatore = partita.prossimo_di_turno()
		if tocca != null:
			_guida.text = "Tocca %s (%s, %s). %s è già alle %s." % [_a_chi(tocca.nome),
				"dal suo telefono" if _nascosto_qui(tocca) or (_telefono and partita.luogo(partita.luogo_di(tocca)).get("segreto", false)) else partita.luogo(partita.luogo_di(tocca)).get("nome", ""), partita.ora_di(tocca), inv.nome, partita.ora_di(inv)]
			if not _telefono and not _nascosto_qui(tocca):
				var quale: int = partita.gruppo.find(tocca)
				voci.append({"titolo": "Passa %s" % _a_chi(tocca.nome), "sotto": "%s, ore %s" % [partita.luogo(partita.luogo_di(tocca)).get("nome", ""), partita.ora_di(tocca)], "tipo": "primario", "fai": func():
					attivo = quale
					_pagina_azioni = 0
					_aggiorna()})
	else:
		_guida.text = "Agisce %s" % inv.nome
		if partita != null and partita.separati():
			var altrove: Array = []
			for m in partita.gruppo:
				if m.puo_agire() and partita.luogo_di(m) != partita.luogo_di(inv):
					altrove.append("%s alle %s" % [m.nome, partita.ora_di(m)])
			_guida.text += ", alle %s (%s)" % [partita.ora_di(inv), ", ".join(altrove)]
		if partita.tiri_a_voce:
			_guida.text += ". Per un'azione col tiro, scrivi che cosa fai"
		elif partita.indagine_libera and partita.da_scoprire(inv) > 0:
			_guida.text += ". Qui c'è ancora qualcosa da scoprire."
		var fatica: int = partita.stanchezza(inv)
		if fatica > 0:
			_guida.text += ". %s è %s: %s ai tiri finché non dorme" % [inv.nome, "stanco" if fatica == 1 else "sfinito", ("-2" if fatica == 1 else "-4") if inv.gurps else ("un dado penalità" if fatica == 1 else "due dadi penalità")]
		var appuntamento: Dictionary = partita.prossimo_appuntamento()
		if not appuntamento.is_empty():
			_guida.text += ". Appuntamento: " + partita.testo_appuntamento(appuntamento)
		var migliore: int = -1
		var migliore_p: float = 0.0
		# In una scena di dialogo vengono prima gli argomenti con quel
		# personaggio; il resto torna quando ci si congeda.
		var con_chi: String = partita.dialogo_con(inv)
		var elenco_azioni: Array = partita.azioni_visibili(inv)
		if not con_chi.is_empty():
			var argomenti: Array = elenco_azioni.filter(func(x): return str(x.get("con", "")) == con_chi)
			if not argomenti.is_empty():
				elenco_azioni = argomenti
			var nome_png: String = str(partita.avventura.get("png", {}).get(con_chi, {}).get("nome", con_chi))
			_guida.text += ". Parlate con %s" % nome_png
		# GURPS: gli incantesimi stanno tutti dietro un solo comando.
		var magie: Array = elenco_azioni.filter(func(x): return x.get("magia", false))
		elenco_azioni = elenco_azioni.filter(func(x): return not x.get("magia", false))
		for a in elenco_azioni:
			var sotto: String = "Nessun tiro"
			var probabilita: float = -1.0
			if a.has("prova"):
				var abilita: String = partita.migliore_abilita(inv, a["prova"].get("abilita", []))
				sotto = "%s %d" % [abilita, inv.valore(abilita)]
				var difficolta: String = a["prova"].get("difficolta", "normale")
				if difficolta == "arduo":
					sotto += ", difficile (-4)" if inv.gurps else ", successo Arduo"
				elif difficolta == "estremo":
					sotto += ", molto difficile (-8)" if inv.gurps else ", successo Estremo"
				var bonus: int = int(a["prova"].get("bonus", 0)) + int(a["prova"].get("bonus_per", {}).get(inv.professione, 0))
				if not partita.oggetto_utile(inv, abilita).is_empty():
					sotto += ", +2" if inv.gurps else ", dado bonus"
					bonus += 1
				# Quante probabilita' ha questo investigatore: la piu' alta si evidenzia.
				# Stanchezza e follia tolgono dadi, come nel tiro vero.
				bonus -= partita.stanchezza(inv) + partita.penalita_mente(inv, a)
				probabilita = Prove.probabilita(inv.valore(abilita), partita._difficolta(difficolta), maxi(bonus, 0), maxi(-bonus, 0))
				sotto += ", %d%%" % roundi(probabilita * 100.0)
				if partita.tiro_nascosto(a, abilita):
					sotto += ", di nascosto"
			# Quanto dura: lo si sa prima di scegliere. E se porta oltre l'ora di
			# un appuntamento, lo si dice.
			var dura: int = int(a.get("minuti", 5))
			var quanto: String = Partita.durata(dura)
			for lista in a.get("esiti", {}).values():
				for e in lista:
					if typeof(e) == TYPE_DICTIONARY and e.has("aspetta_fino"):
						var fino: int = Partita._momento(e["aspetta_fino"]) - (partita._assoluti() - partita.minuti)
						dura = fino - partita.tempo_di(inv)
						quanto = "Fino a " + partita._quando_testo(fino)
			if a["id"] == "_aspetta_apertura":
				quanto = "Fino all'apertura"
			if a["id"] == "_dormi":
				dura = partita._fine_sonno(inv) - partita.tempo_di(inv)
				quanto = Partita.durata(dura) + (", recuperi 1 PF" if inv.pf < inv.pf_max and not inv.ferita_grave and partita.dove_dormire(inv) != "fortuna" else "")
			sotto = ("" if sotto == "Nessun tiro" else sotto + ". ") + quanto
			var app: Dictionary = partita.prossimo_appuntamento()
			if not app.is_empty() and partita.tempo_di(inv) + dura >= partita.minuti_appuntamento(app):
				sotto += ". Poi è l'ora: " + str(app.get("nome", ""))
			var id_azione: String = a["id"]
			var con: String = str(a.get("con", ""))
			if probabilita > migliore_p:
				migliore_p = probabilita
				migliore = voci.size()
			var etichetta: String = a.get("etichetta", id_azione)
			var con_tiro: bool = a.has("prova") and not partita.tiro_nascosto(a, partita.migliore_abilita(inv, a["prova"].get("abilita", [])))
			var dettaglio: String = sotto
			voci.append({"titolo": etichetta, "sotto": sotto, "tipo": "normale", "fai": func():
				_interlocutore = con
				_con_azione = not con.is_empty()
				if _telefono and _dadi_a_mano and con_tiro:
					_lancia_a_mano(etichetta, dettaglio, func(): partita.esegui(id_azione, _inv()))
				else:
					_gioca(func(): partita.esegui(id_azione, _inv()))})
		if migliore >= 0 and voci.filter(func(v): return str(v["sotto"]).ends_with("%")).size() > 1:
			voci[migliore]["tipo"] = "primario"
			voci[migliore]["sotto"] += ", la più probabile"
		if not magie.is_empty():
			var righe_magia: Array = []
			for a in magie:
				var id_magia: String = a["id"]
				var nome_m: String = str(a["esiti"]["sempre"][0]["lancia"])
				righe_magia.append({"titolo": str(a["etichetta"]).trim_prefix("Lancia "), "sotto": "Livello %d. %s" % [GurpsMagia.livello(inv, nome_m), partita.incantesimo(nome_m).get("descrizione", "")],
					"fai": func(): _gioca(func(): partita.esegui(id_magia, _inv()))})
			voci.append({"titolo": "Lancia un incantesimo", "sotto": "%d possibili, hai %d PA" % [magie.size(), inv.pm], "tipo": "normale", "fai": func(): _apri_magie(righe_magia, 0)})
	if scontro == null and inseguimento == null and partita.finale.is_empty() and partita.in_sospeso.is_empty() and not partita.dialogo_con(inv).is_empty():
		var nome_c: String = str(partita.avventura.get("png", {}).get(partita.dialogo_con(inv), {}).get("nome", ""))
		if _mappa_nel_dialogo and not _telefono:
			voci.append({"titolo": "Torna a %s" % nome_c, "sotto": "Al posto della mappa", "tipo": "normale", "fai": func():
				_mappa_nel_dialogo = false
				_aggiorna()})
		voci.append({"titolo": "Congedatevi", "sotto": "Salutate %s: tornano le altre azioni" % nome_c, "tipo": "normale", "fai": func():
			partita.congeda()
			_mappa_nel_dialogo = false
			_salva()
			_aggiorna()})
	if voci.is_empty() and _telefono and partita.finale.is_empty() and scontro == null and inseguimento == null:
		_guida.text += ". Qui non c'è altro da fare: per spostarti apri la Mappa, oppure scrivi qui sotto che cosa fai."
	var pagine_azioni: int = maxi(1, ceili(float(voci.size()) / AZIONI_PER_PAGINA))
	_pagina_azioni = _pagina_azioni % pagine_azioni
	for i in range(_pagina_azioni * AZIONI_PER_PAGINA, mini(voci.size(), (_pagina_azioni + 1) * AZIONI_PER_PAGINA)):
		var voce: Dictionary = voci[i]
		var b: Button = Stile.bottone_azione(voce["titolo"], voce["sotto"], voce["tipo"])
		b.pressed.connect(voce["fai"])
		_griglia.add_child(b)
	_altre.visible = pagine_azioni > 1
	_altre.text = "Altre azioni (%d di %d)" % [_pagina_azioni + 1, pagine_azioni]


func _voci_scontro() -> Array:
	var voci: Array = []
	if scontro.attesa.is_empty():
		return voci
	var inv: Investigatore = _inv()
	var opzioni: Array = scontro.opzioni()
	if scontro.attesa["tipo"] == "risposta":
		_guida.text = "%s attacca %s. Come risponde?" % [scontro.attesa["attaccante"], inv.nome]
		for o in opzioni:
			var scelta: Dictionary = o
			if o["risposta"] == Combattimento.SCHIVATA:
				voci.append({"titolo": "Schiva", "sotto": "Schivare %d" % inv.valore("Schivare"), "tipo": "normale", "fai": func(): _combatti(scelta)})
			else:
				var arma: Dictionary = scontro._arma(inv, o["arma"])
				voci.append({"titolo": ("Para: %s" if inv.gurps else "Contrattacca: %s") % ("a mani nude" if o["arma"] == "disarmato" else arma.get("nome", o["arma"])), "sotto": ("Parata %d" % Combattimento._difesa_gurps(inv, Combattimento.CONTRATTACCO, {"arma_difensore": arma}, false)["valore"]) if inv.gurps else "%s %d" % [arma.get("abilita", ""), inv.valore(arma.get("abilita", ""))], "tipo": "normale", "fai": func(): _combatti(scelta)})
		return voci
	var in_piedi: Array = scontro.creature_in_piedi()
	if scontro._creatura(_bersaglio) == null or not scontro._creatura(_bersaglio).puo_agire():
		_bersaglio = in_piedi[0].nome if not in_piedi.is_empty() else ""
	_guida.text = "Tocca a %s. Avversari in piedi: %d" % [inv.nome, in_piedi.size()]
	if in_piedi.size() > 1:
		var bersaglio: Investigatore = scontro._creatura(_bersaglio)
		var stato: String = "ferito" if bersaglio.pf < bersaglio.pf_max else "illeso"
		voci.append({"titolo": "Bersaglio: %s" % _bersaglio, "sotto": "%s. Tocca per cambiare" % stato, "tipo": "piatto", "fai": _cambia_bersaglio})
	# Prima le scelte che servono, poi quelle che non possono far danno.
	# Ogni scelta ha un peso: piu' e' basso, piu' sta in alto.
	var pesate: Array = []
	var bersaglio_ora: Investigatore = scontro._creatura(_bersaglio)
	var magie_scontro: Array = []
	for o in opzioni:
		var scelta: Dictionary = o
		var titolo: String = ""
		var sotto: String = ""
		var peso: int = 4
		var tipo: String = "normale"
		match o["azione"]:
			"attacca":
				if o["bersaglio"] != _bersaglio:
					continue
				var arma: Dictionary = scontro._arma(inv, o["arma"])
				var nome_arma: String = "a mani nude" if o["arma"] == "disarmato" else arma.get("nome", o["arma"])
				titolo = ("Colpo mirato: %s" if o.get("mirato", false) else "Colpisci: %s") % nome_arma
				var formula_arma: String = str(arma.get("danno", "1D3"))
				if inv.gurps:
					var pg := GurpsPersonaggio.new()
					pg.ST = inv.car("ST")
					formula_arma = pg.risolvi_danno(formula_arma)
				var massimo: int = Dadi.massimo(formula_arma) + Dadi.massimo(inv.bonus_danno)
				sotto = "%s %d, danno %s" % [arma.get("abilita", ""), inv.valore(arma.get("abilita", "")), _formula(formula_arma, "" if inv.gurps else inv.bonus_danno)]
				if o.get("mirato", false):
					sotto = "-2 al tiro, passa la corazza" if inv.gurps else "Dado penalità, passa la corazza"
					peso = 5
				elif bersaglio_ora != null and massimo <= bersaglio_ora.armatura:
					sotto = "Non può superare la corazza (%d)" % bersaglio_ora.armatura
					peso = 10
					tipo = "piatto"
			"spara":
				if o["bersaglio"] != _bersaglio:
					continue
				var arma_fuoco: Dictionary = scontro._arma(inv, o["arma"])
				titolo = "Spara %d %s%s" % [o["colpi"], "colpo" if o["colpi"] == 1 else "colpi", " mirati" if o.get("mirato", false) and o["colpi"] > 1 else (" mirato" if o.get("mirato", false) else "")]
				sotto = ("%s, %s, %d colpi rimasti" if inv.gurps else "%s, %s, %d nel tamburo") % [arma_fuoco.get("nome", o["arma"]), arma_fuoco.get("danno", ""), scontro.colpi_rimasti(inv, o["arma"])]
				if o["colpi"] > 1:
					sotto = ("Un tiro, più colpi a segno se riesce bene, %d rimasti" if inv.gurps else "Dado penalità a ogni colpo, %d nel tamburo") % scontro.colpi_rimasti(inv, o["arma"])
				peso = 2 if o["colpi"] == 1 else 7 + o["colpi"]
				if o.get("mirato", false):
					peso += 1
			"ricarica":
				titolo = "Ricarica: %s" % partita.arma_di(o["arma"]).get("nome", o["arma"])
				sotto = "%d in canna, %d di scorta. Costa il turno" % [scontro.colpi_rimasti(inv, o["arma"]), scontro.riserva(inv, o["arma"])]
				peso = 3 if scontro.colpi_rimasti(inv, o["arma"]) == 0 else 6
			"mira":
				if o["bersaglio"] != _bersaglio:
					continue
				titolo = "Prendi la mira"
				sotto = "+2 al prossimo colpo singolo" if inv.gurps else "Al prossimo colpo singolo un dado bonus"
				peso = 4
			"raffica":
				if o["bersaglio"] != _bersaglio:
					continue
				var mitra: Dictionary = scontro._arma(inv, o["arma"])
				var quanti: int = mini(maxi(inv.valore(str(mitra.get("abilita", ""))) / 10, 3), scontro.colpi_rimasti(inv, o["arma"]))
				if inv.gurps:
					quanti = scontro.colpi_raffica(inv, o["arma"])
				titolo = "Raffica: %d colpi" % quanti
				sotto = ("+%d al tiro, più riesce più colpi vanno a segno" % Combattimento.bonus_raffica(quanti)) if inv.gurps else "Un tiro solo, a segno metà dei colpi (tutti con un Estremo)"
				peso = 3
			"libera":
				titolo = "Stacca %s" % o["creatura"]
				sotto = ("Forza %d, difficile (-4)" if inv.gurps else "FOR %d, successo Arduo") % inv.valore("FOR")
				peso = 0
			"esca":
				var esca: Dictionary = scontro.definizione.get("esca", {})
				titolo = "Getta: %s" % esca.get("oggetto", "esca")
				sotto = "Forse è quello che cercano"
				peso = 1
				tipo = "primario"
			"soccorri":
				titolo = "Soccorri %s" % o["bersaglio"]
				sotto = ("Pronto soccorso %d" if inv.gurps else "Primo Soccorso %d") % inv.valore("Primo Soccorso")
				peso = 6
			"incantesimo":
				if o["bersaglio"] != _bersaglio and not o.get("a_tutti", false):
					continue
				var inc: Dictionary = partita.incantesimo(o["incantesimo"])
				if inv.gurps:
					var liv: int = GurpsMagia.livello(inv, o["incantesimo"])
					var breve: String = GurpsMagia.in_breve(inc, int(o["energia"]))
					magie_scontro.append({"titolo": "%s%s" % [o["incantesimo"], " su %s" % o["bersaglio"] if not str(o["bersaglio"]).is_empty() and o["bersaglio"] != inv.nome else ""],
						"sotto": "Livello %d, %d PA%s%s" % [liv, GurpsMagia.costo(liv, int(o["energia"])), ", " + breve if not breve.is_empty() else ". " + str(inc.get("descrizione", "")), ", resiste con %s" % inc["resiste"] if inc.has("resiste") and not breve.is_empty() else ""],
						"fai": func(): _combatti(scelta)})
					continue
				titolo = "Incantesimo: %s" % o["incantesimo"]
				sotto = "%d PM%s%s" % [int(inc.get("costo_pm", 0)), ", %s SAN" % inc["costo_san"] if inc.has("costo_san") else "", ", POT contro POT" if inc.get("contrastato_pot", false) else ""]
				peso = 3
			"fuggi":
				titolo = "Ritirati: %s" % partita.luogo(scontro.definizione["ritirata"].get("verso", "")).get("nome", "")
				sotto = ("Destrezza %d contro la loro" if inv.gurps else "DES %d contro la loro") % inv.car("DES")
				peso = 6
			_:
				titolo = "Aspetta"
				peso = 11
				tipo = "piatto"
		pesate.append({"peso": peso, "ritirata": o["azione"] == "fuggi", "voce": {"titolo": titolo, "sotto": sotto, "tipo": tipo, "fai": func(): _combatti(scelta)}})
	if not magie_scontro.is_empty():
		pesate.append({"peso": 3, "ritirata": false, "voce": {"titolo": "Lancia un incantesimo", "sotto": "%d possibili, hai %d PA" % [magie_scontro.size(), inv.pm], "tipo": "normale",
			"fai": func(): _apri_magie(magie_scontro, 0)}})
	pesate.sort_custom(func(x, y): return x["peso"] < y["peso"])
	# La ritirata resta sempre nella prima pagina di scelte.
	var ultimo_posto: int = AZIONI_PER_PAGINA - voci.size() - 1
	for i in range(pesate.size()):
		if pesate[i]["ritirata"] and i > ultimo_posto:
			var ritirata: Dictionary = pesate[i]
			pesate.remove_at(i)
			pesate.insert(maxi(ultimo_posto, 0), ritirata)
			break
	for p in pesate:
		voci.append(p["voce"])
	return voci


func _formula(arma: String, bonus: String) -> String:
	return arma if bonus.is_empty() or bonus == "0" else "%s%s%s" % [arma, "" if bonus.begins_with("-") else "+", bonus]


## L'inseguimento: il percorso dal fondo (in alto) al punto di partenza,
## con i pericoli e chi si trova in ciascun luogo.
func _disegna_inseguimento() -> void:
	_campo.add_child(Stile.titolo(str(inseguimento.definizione.get("nome", "Inseguimento")), 22, Stile.ACCENTO, 300))
	var nota: String = "Arrivare in fondo significa seminarli." if inseguimento.fuga else "Raggiungilo prima che arrivi in fondo."
	_campo.add_child(Stile.a_capo(Stile.etichetta(nota, 13, Stile.TENUE, 240)))
	var fine: int = inseguimento.fine()
	var minimo: int = fine
	for v in inseguimento.partecipanti:
		if not v["fuori"]:
			minimo = mini(minimo, int(v["pos"]))
	# Si vedono al massimo 11 luoghi, a partire da chi e' piu' indietro.
	var cima: int = mini(fine, minimo + 10)
	if cima < fine:
		_campo.add_child(Stile.etichetta("Ancora %d %s fino alla fine" % [fine - cima, "luogo" if fine - cima == 1 else "luoghi"], 13, Stile.TENUE, 220))
	for i in range(cima, minimo - 1, -1):
		var chi: Array = []
		for v in inseguimento.partecipanti:
			if int(v["pos"]) == i and not (v["fuori"] and inseguimento.scappano(v)):
				chi.append(v["chi"].nome + (" (fuori)" if v["fuori"] else ""))
		var luogo: Dictionary = inseguimento.luoghi[i]
		var descr: String = "Fine del percorso" if i == fine else (("%s (%s)" % [luogo["testo"], luogo.get("difficolta", "normale")]) if not luogo.is_empty() else "Libero")
		var riga: PanelContainer = Stile.pannello(Stile.PANNELLO, Stile.ACCENTO if not chi.is_empty() else Stile.BORDO)
		var testo: Label = Stile.etichetta("%s%s" % [descr, ("   " + ", ".join(chi)) if not chi.is_empty() else ""], 13, Stile.TESTO if not chi.is_empty() else Stile.TENUE, 220)
		testo.clip_text = true
		riga.add_child(testo)
		_campo.add_child(riga)


## Durante uno scontro la mappa lascia il posto agli avversari e al gruppo.
func _aggiorna_campo() -> void:
	var attivo_scontro: bool = scontro != null or inseguimento != null
	var con_chi: String = partita.dialogo_con(_inv()) if not attivo_scontro and partita.finale.is_empty() else ""
	# Sul telefono la mappa ha la sua linguetta: il personaggio si vede nel racconto.
	var in_dialogo: bool = not con_chi.is_empty() and not _mappa_nel_dialogo and not _telefono
	var scena: Dictionary = partita.scena_per(_inv()) if not attivo_scontro and not in_dialogo and not _telefono else {}
	var in_scena: bool = not scena.is_empty() and str(scena.get("file", "")) != _scena_chiusa and _immagine(str(scena.get("file", ""))) != null
	_campo.visible = attivo_scontro or in_dialogo or in_scena
	_cornice_mappa.visible = not _campo.visible
	for fratello in _cornice_mappa.get_parent().get_children():
		if fratello.has_meta("aiuto_mappa"):
			fratello.visible = not _campo.visible
	_unito.visible = not _campo.visible and partita.gruppo.size() > 1
	Stile.svuota(_campo)
	if in_dialogo:
		_disegna_dialogo(con_chi)
		return
	if in_scena:
		_disegna_scena(scena)
		return
	if not attivo_scontro:
		return
	if scontro == null:
		_disegna_inseguimento()
		return
	_campo.add_child(Stile.titolo(scontro.definizione.get("nome", "Scontro"), 22, Stile.ACCENTO, 300))
	_campo.add_child(Stile.intestazione("AVVERSARI", 13, Stile.TENUE, 200))
	for c in scontro.creature:
		_campo.add_child(_scheda_combattente(c, true))
	_campo.add_child(Stile.intestazione("PERSONAGGI" if Prove.gurps() else "INVESTIGATORI", 13, Stile.TENUE, 200))
	for inv in scontro.investigatori:
		_campo.add_child(_scheda_combattente(inv, false))
	for alleato in scontro.alleati:
		_campo.add_child(_scheda_combattente(alleato, false))
	var riempi := Control.new()
	riempi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_campo.add_child(riempi)
	var penalita: int = scontro.penalita_di(_inv(), false)
	if penalita > 0:
		_campo.add_child(Stile.a_capo(Stile.etichetta(("Le condizioni pesano su %s: %d al tiro." % [_inv().nome, -2 * mini(penalita, 2)]) if Prove.gurps() else ("Le condizioni danno a %s %d %s." % [_inv().nome, mini(penalita, 2), "dado penalità" if penalita == 1 else "dadi penalità"]), 13, Stile.ACCENTO, 300)))


## La scena di dialogo: al posto della mappa il personaggio, grande, con
## quello che il gruppo sa di lui. Si torna alla mappa quando si vuole.
func _disegna_dialogo(id_png: String) -> void:
	var p: Dictionary = partita.avventura.get("png", {}).get(id_png, {})
	var nome: String = str(p.get("nome", id_png))
	var cornice: PanelContainer = Stile.pannello_deco(Stile.SCURO)
	cornice.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_campo.add_child(cornice)
	var colonna := VBoxContainer.new()
	colonna.add_theme_constant_override("separation", 8)
	colonna.alignment = BoxContainer.ALIGNMENT_CENTER
	cornice.add_child(colonna)
	var ritratto: String = str(p.get("ritratto", ""))
	var volto := Volto.new(_immagine(ritratto) if not ritratto.is_empty() else null, nome)
	volto.custom_minimum_size = Vector2(220, 280)
	volto.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	volto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	colonna.add_child(volto)
	var titolo: Label = Stile.titolo(nome, 22, Stile.ACCENTO, 220)
	titolo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titolo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	colonna.add_child(titolo)
	if not str(p.get("ruolo", "")).is_empty():
		var ruolo: Label = Stile.a_capo(Stile.etichetta(str(p["ruolo"]), 15, Stile.TENUE, 220))
		ruolo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		colonna.add_child(ruolo)
	# Quello che il gruppo sa di lui (la descrizione e le note avverate).
	var sa: String = ""
	for voce in partita.personaggi():
		if str(voce.get("id", "")) == id_png or str(voce.get("nome", "")) == nome:
			sa = str(voce.get("testo", ""))
	if not sa.is_empty():
		var nota: Label = Stile.a_capo(Stile.etichetta(sa, 14, Stile.TESTO, 220))
		nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nota.max_lines_visible = 4
		nota.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		colonna.add_child(nota)
	var mappa: Button = Stile.bottone("Guarda la mappa", "piatto", Vector2(200, 44))
	mappa.pressed.connect(func():
		_mappa_nel_dialogo = true
		_aggiorna())
	_campo.add_child(mappa)


## L'illustrazione della scena al posto della mappa, finche' si resta qui.
func _disegna_scena(scena: Dictionary) -> void:
	var cornice: PanelContainer = Stile.pannello_deco(Stile.SCURO)
	cornice.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_campo.add_child(cornice)
	var colonna := VBoxContainer.new()
	colonna.add_theme_constant_override("separation", 8)
	cornice.add_child(colonna)
	var figura := TextureRect.new()
	figura.texture = _immagine(str(scena.get("file", "")))
	figura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figura.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	figura.size_flags_vertical = Control.SIZE_EXPAND_FILL
	figura.custom_minimum_size = Vector2(200, 200)
	colonna.add_child(figura)
	if not str(scena.get("titolo", "")).is_empty():
		var titolo: Label = Stile.titolo(str(scena["titolo"]), 18, Stile.ACCENTO, 220)
		titolo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		titolo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_campo.add_child(titolo)
	var mappa: Button = Stile.bottone("Guarda la mappa", "piatto", Vector2(200, 44))
	var file: String = str(scena.get("file", ""))
	mappa.pressed.connect(func():
		_scena_chiusa = file
		_aggiorna())
	_campo.add_child(mappa)


func _scheda_combattente(chi: Investigatore, avversario: bool) -> Control:
	var evidenza: bool = (avversario and chi.nome == _bersaglio) or (not avversario and chi == _inv())
	var p: PanelContainer = Stile.pannello(Stile.PANNELLO, Stile.ACCENTO if evidenza else Stile.BORDO)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	p.remove_child(v)
	p.add_child(fila)
	var faccia := Volto.new(_volto_creatura(chi) if avversario else _volto_di(chi), chi.nome)
	faccia.creatura = avversario
	faccia.custom_minimum_size = Vector2(44, 54)
	faccia.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	faccia.modulate = Color(1, 1, 1, 1.0 if chi.puo_agire() else 0.45)
	fila.add_child(faccia)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(v)
	var riga := HBoxContainer.new()
	v.add_child(riga)
	var nome: Label = Stile.etichetta(chi.nome, 15, Stile.TESTO if chi.puo_agire() else Stile.TENUE, 150)
	nome.clip_text = true
	nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga.add_child(nome)
	var stato: String = ""
	if chi.morto:
		stato = "Morto"
	elif chi.morente:
		stato = "Morente"
	elif chi.svenuto or chi.pf <= 0:
		stato = "A terra"
	elif scontro.fuggiti.has(chi.nome):
		stato = "Fuggito"
	elif scontro.avvinghiati.has(chi.nome) or scontro.avvinghiati.values().has(chi.nome):
		stato = "Avvinghiato"
	elif scontro.veleno.get(chi.nome, 0) > 0:
		stato = "Avvelenato"
	elif avversario:
		stato = "Illeso" if chi.pf >= chi.pf_max else "Ferito"
	if not stato.is_empty():
		riga.add_child(Stile.etichetta(stato, 13, Stile.ACCENTO if stato in ["Ferito", "Avvelenato", "Avvinghiato", "Morente"] else Stile.TENUE, 90))
	var barra: ProgressBar = Stile.barra(chi.pf, chi.pf_max, 200)
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(barra)
	var dati: String = "Ferite %d/%d" % [chi.pf, chi.pf_max]
	if avversario and chi.armatura > 0:
		dati += ", corazza %d" % chi.armatura
	v.add_child(Stile.etichetta(dati, 12, Stile.TENUE, 150))
	return p


func _cambia_bersaglio() -> void:
	var in_piedi: Array = scontro.creature_in_piedi()
	for i in range(in_piedi.size()):
		if in_piedi[i].nome == _bersaglio:
			_bersaglio = in_piedi[(i + 1) % in_piedi.size()].nome
			break
	_pagina_azioni = 0
	_aggiorna()


func _aggiorna_scheda() -> void:
	Stile.svuota(_scheda)
	if not _scheda_aperta:
		_striscia_ritratti()
		return
	var chiudi: Button = Stile.bottone("Chiudi la scheda", "piatto", Vector2(120, 40))
	chiudi.add_theme_font_size_override("font_size", 14)
	chiudi.pressed.connect(_alterna_scheda)
	_scheda.add_child(chiudi)
	var inv: Investigatore = _inv()
	var schede := GridContainer.new()
	schede.columns = 2
	schede.add_theme_constant_override("h_separation", 6)
	schede.add_theme_constant_override("v_separation", 6)
	_scheda.add_child(schede)
	for i in range(partita.gruppo.size()):
		var linguetta: Button = Stile.bottone(partita.gruppo[i].nome, "primario" if i == attivo else "piatto", Vector2(130, 48))
		linguetta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		linguetta.clip_text = false
		linguetta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linguetta.add_theme_font_size_override("font_size", 13)
		linguetta.disabled = scontro != null
		var quale: int = i
		linguetta.pressed.connect(func():
			if _nascosto_qui(partita.gruppo[quale]):
				_avviso("%s è altrove: gioca dal suo telefono." % partita.gruppo[quale].nome, true)
				return
			attivo = quale; _pagina_azioni = 0; _aggiorna())
		schede.add_child(linguetta)
	var numeri := HBoxContainer.new()
	numeri.add_theme_constant_override("separation", 6)
	_scheda.add_child(numeri)
	var faccia := Volto.new(_volto_di(inv), inv.nome, Stile.PEDINE[attivo % Stile.PEDINE.size()])
	faccia.custom_minimum_size = Vector2(40, 54)
	numeri.add_child(faccia)
	numeri.add_child(_casella("FERITE", "%d/%d" % [inv.pf, inv.pf_max], inv.pf * 2 <= inv.pf_max))
	if inv.gurps:
		numeri.add_child(_casella("FATICA", "%d/%d" % [inv.pm, inv.pm_max], inv.pm * 3 <= inv.pm_max))
		numeri.add_child(_casella("VOLONTÀ", str(inv.car("Vol")), false))
	else:
		numeri.add_child(_casella("SANITÀ", "%d/%d" % [inv.san, maxi(inv.san, inv.san_iniziale)], inv.san < inv.san_iniziale))
		numeri.add_child(_casella("FORTUNA", str(inv.fortuna), false))
	var stati: Array = []
	if inv.morto:
		stati.append("Morto")
	elif inv.morente:
		stati.append("Morente")
	elif inv.svenuto:
		stati.append("Svenuto")
	if inv.stordito:
		stati.append("Stordito")
	if inv.a_terra:
		stati.append("A terra")
	if inv.ferita_grave and not inv.morto:
		stati.append("Ferita Grave")
	if inv.follia_permanente:
		stati.append("Follia permanente")
	elif inv.follia_indefinita:
		stati.append("Follia indefinita")
	elif inv.follia_temporanea:
		stati.append("Follia temporanea")
	if scontro != null and scontro.veleno.get(inv.nome, 0) > 0:
		stati.append("Avvelenato")
	if int(inv.episodio.get("turni", 0)) > 0:
		stati.append("Episodio: %s" % str(inv.episodio.get("nome", "")).to_lower())
	if int(inv.episodio.get("turni", 0)) == 0:
		for voce in partita.turbe_scatenate(inv, partita._testo_luogo(partita.luogo_di(inv))):
			stati.append(str(voce).get_slice(":", 0) + " (qui ti pesa)")
	if not stati.is_empty():
		_scheda.add_child(Stile.a_capo(Stile.etichetta(", ".join(stati), 14, Stile.ACCENTO, 240)))
	_scheda.add_child(Stile.intestazione("ABILITÀ MIGLIORI", 13, Stile.TENUE, 200))
	var nomi: Array = inv.abilita.keys()
	nomi.sort_custom(func(a, b): return inv.valore(a) > inv.valore(b) or (inv.valore(a) == inv.valore(b) and a < b))
	var elenco := VBoxContainer.new()
	elenco.add_theme_constant_override("separation", 3)
	elenco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	elenco.clip_contents = true
	_scheda.add_child(elenco)
	for i in range(mini(8, nomi.size())):
		var rigo: PanelContainer = Stile.pannello(Stile.PANNELLO, Stile.BORDO)
		var coppia := HBoxContainer.new()
		rigo.add_child(coppia)
		var nome_abilita: Label = Stile.etichetta(nomi[i], 14, Stile.TESTO, 150)
		nome_abilita.clip_text = true
		nome_abilita.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		coppia.add_child(nome_abilita)
		var valore: Label = Stile.etichetta(str(inv.valore(nomi[i])), 16, Stile.TESTO, 34)
		valore.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		coppia.add_child(valore)
		elenco.add_child(rigo)
	var sopra := HBoxContainer.new()
	sopra.add_theme_constant_override("separation", 6)
	_scheda.add_child(sopra)
	var scheda: Button = Stile.bottone("Scheda", "normale", Vector2(80, 44))
	scheda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scheda.pressed.connect(func(): _mostra_scheda(_inv()))
	sopra.add_child(scheda)
	var gente: Button = Stile.bottone("Personaggi (%d)" % partita.incontrati.size(), "normale", Vector2(100, 44))
	gente.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gente.add_theme_font_size_override("font_size", 14)
	scheda.add_theme_font_size_override("font_size", 14)
	gente.pressed.connect(func(): _mostra_personaggi(0))
	sopra.add_child(gente)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 6)
	_scheda.add_child(tasti)
	var indizi: Button = Stile.bottone("Indizi (%d)" % partita.indizi.size(), "normale", Vector2(120, 48))
	indizi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	indizi.pressed.connect(func(): _apri_elenco("Indizi", _voci_indizi(), 0))
	tasti.add_child(indizi)
	var oggetti: Button = Stile.bottone("Oggetti (%d)" % inv.oggetti.size(), "normale", Vector2(120, 48))
	oggetti.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oggetti.pressed.connect(func(): _apri_elenco("Oggetti di %s" % _inv().nome, _voci_oggetti(), 0))
	tasti.add_child(oggetti)


## Scheda chiusa: una striscia con il ritratto e Ferite/Sanita' di ognuno.
## Toccare un ritratto fa agire quell'investigatore; toccare quello di chi
## agisce gia' apre la scheda.
func _striscia_ritratti() -> void:
	# In tanti i ritratti si abbassano, cosi' Scheda, Indizi, Oggetti e Persone
	# restano sempre nella finestra.
	var alto: float = clampf((get_viewport_rect().size.y - 330.0) / maxi(partita.gruppo.size(), 1) - 9.0, 50.0, 92.0)
	for i in range(partita.gruppo.size()):
		var membro: Investigatore = partita.gruppo[i]
		var tasto := Button.new()
		tasto.custom_minimum_size = Vector2(96, alto)
		tasto.focus_mode = Control.FOCUS_NONE
		tasto.add_theme_stylebox_override("normal", Stile.riquadro(Stile.PANNELLO, Stile.ACCENTO if i == attivo else Stile.BORDO, 6, 2 if i == attivo else 1))
		tasto.add_theme_stylebox_override("hover", Stile.riquadro(Stile.PANNELLO, Stile.ACCENTO, 6, 2))
		tasto.add_theme_stylebox_override("pressed", Stile.riquadro(Stile.SCURO, Stile.ACCENTO, 6, 2))
		tasto.disabled = scontro != null and i != attivo
		var dentro := VBoxContainer.new()
		dentro.set_anchors_preset(Control.PRESET_FULL_RECT)
		dentro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dentro.alignment = BoxContainer.ALIGNMENT_CENTER
		dentro.add_theme_constant_override("separation", 2)
		tasto.add_child(dentro)
		var faccia := Volto.new(_volto_di(membro), membro.nome, Stile.PEDINE[i % Stile.PEDINE.size()])
		faccia.custom_minimum_size = Vector2(minf(40, (alto - 26) * 0.9), minf(50, alto - 26))
		faccia.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		faccia.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dentro.add_child(faccia)
		var numeri: Label = Stile.etichetta(("PF %d  PA %d" % [membro.pf, membro.pm]) if membro.gurps else ("PF %d  SAN %d" % [membro.pf, membro.san]), 12, Stile.ACCENTO if membro.pf * 2 <= membro.pf_max or membro.morente else Stile.TESTO, 90)
		numeri.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		numeri.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dentro.add_child(numeri)
		var quale: int = i
		tasto.pressed.connect(func():
			if quale == attivo:
				_alterna_scheda()
			else:
				attivo = quale
				_pagina_azioni = 0
				_aggiorna())
		_scheda.add_child(tasto)
	var spazio := Control.new()
	spazio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scheda.add_child(spazio)
	for voce in [["Scheda", func(): _alterna_scheda()],
			["Indizi %d" % (partita.indizi.size() + partita.documenti.size()), func(): _apri_elenco("Indizi", _voci_indizi(), 0)],
			["Oggetti %d" % _inv().oggetti.size(), func(): _apri_elenco("Oggetti di %s" % _inv().nome, _voci_oggetti(), 0)],
			["Persone %d" % partita.incontrati.size(), func(): _mostra_personaggi(0)]]:
		var b: Button = Stile.bottone(voce[0], "normale", Vector2(96, 44))
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(voce[1])
		_scheda.add_child(b)


## L'illustrazione di una creatura dello scontro (per nome), o null.
func _volto_creatura(chi: Investigatore) -> Texture2D:
	if scontro == null:
		return null
	var tipo: Dictionary = partita.avventura.get("creature", {}).get(str(scontro._id_tipi.get(chi.nome, "")), {})
	var ritratto: String = str(tipo.get("ritratto", ""))
	return _immagine(ritratto) if not ritratto.is_empty() else null


## Il volto accanto al titolo: in uno scontro la creatura presa di mira (o la
## prima in piedi), altrimenti il personaggio con cui si sta parlando.
func _aggiorna_volto_titolo() -> void:
	if _volto_titolo == null:
		return
	var nome: String = ""
	var immagine: Texture2D = null
	var creatura: bool = false
	if scontro != null:
		var in_piedi: Array = scontro.creature_in_piedi()
		var mira: Investigatore = null
		for c in in_piedi:
			if c.nome == _bersaglio:
				mira = c
		if mira == null and not in_piedi.is_empty():
			mira = in_piedi[0]
		if mira != null:
			nome = mira.nome
			immagine = _volto_creatura(mira)
			creatura = true
	elif not _interlocutore.is_empty():
		var p: Dictionary = partita.avventura.get("png", {}).get(_interlocutore, {})
		if not p.is_empty():
			nome = str(p.get("nome", _interlocutore))
			var ritratto: String = str(p.get("ritratto", ""))
			immagine = _immagine(ritratto) if not ritratto.is_empty() else null
	_volto_titolo.visible = not nome.is_empty()
	_volto_titolo.immagine = immagine
	_volto_titolo.nome = nome
	_volto_titolo.creatura = creatura
	_volto_titolo.queue_redraw()


func _ingrandisci_volto_titolo() -> void:
	if _volto_titolo == null or not _volto_titolo.visible:
		return
	_mostra_illustrazione(_volto_titolo.nome, _volto_titolo.immagine, _volto_titolo.creatura, "")


## Un'illustrazione grande in un velo: la creatura vista per la prima volta o
## il volto di chi si ha davanti. Senza immagine, la sagoma di riserva.
func _mostra_illustrazione(titolo: String, immagine: Texture2D, creatura: bool, testo: String, dopo: Callable = Callable()) -> void:
	var colonna: VBoxContainer = _apri_velo(titolo)
	var altezza: float = clampf(get_viewport_rect().size.y - 300.0, 220.0, 520.0)
	if immagine != null:
		var quadro := TextureRect.new()
		quadro.texture = immagine
		quadro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		quadro.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		quadro.custom_minimum_size = Vector2(700, altezza)
		colonna.add_child(quadro)
	else:
		var sagoma := Volto.new(null, titolo)
		sagoma.creatura = creatura
		sagoma.custom_minimum_size = Vector2(altezza * 0.8, altezza)
		sagoma.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		colonna.add_child(sagoma)
	if not testo.is_empty():
		var riga: Label = Stile.a_capo(Stile.etichetta(testo, 16, Stile.TESTO, 600))
		riga.add_theme_font_override("font", Stile.NARRAZIONE)
		riga.max_lines_visible = 4
		riga.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		colonna.add_child(riga)
	var chiudi: Button = Stile.bottone("Continua", "primario", Vector2(160, 48))
	chiudi.size_flags_horizontal = Control.SIZE_SHRINK_END
	chiudi.pressed.connect(func():
		_chiudi_velo()
		if dopo.is_valid():
			dopo.call())
	colonna.add_child(chiudi)


## Al primo avvistamento di un tipo di creatura la sua illustrazione riempie
## lo schermo, una volta sola per partita (il fatto "mostro_visto:<tipo>").
func _presenta_creature(da_mostrare: Array = []) -> void:
	if scontro == null:
		return
	if da_mostrare.is_empty():
		var visti: Dictionary = {}
		for nome in scontro._id_tipi:
			var id_tipo: String = str(scontro._id_tipi[nome])
			if id_tipo.is_empty() or visti.has(id_tipo) or partita.fatti.has("mostro_visto:" + id_tipo):
				continue
			var tipo: Dictionary = partita.avventura.get("creature", {}).get(id_tipo, {})
			if str(tipo.get("ritratto", "")).is_empty():
				continue
			visti[id_tipo] = true
			partita.fatti["mostro_visto:" + id_tipo] = true
			da_mostrare.append(id_tipo)
	if da_mostrare.is_empty():
		return
	var id_tipo: String = da_mostrare.pop_front()
	var tipo: Dictionary = partita.avventura["creature"][id_tipo]
	var resto: Array = da_mostrare
	_mostra_illustrazione(str(tipo.get("nome", id_tipo)), _immagine(str(tipo["ritratto"])), true, str(tipo.get("descrizione", "")),
		func(): if not resto.is_empty(): _presenta_creature(resto))


## Il volto di un investigatore: la sua foto, il ritratto del modulo, o niente.
func _volto_di(inv: Investigatore) -> Texture2D:
	var t: Texture2D = Volto.da_foto(inv.foto)
	if t == null and not inv.ritratto.is_empty():
		t = _immagine(inv.ritratto)
	if t == null:
		t = Pedine.figura(inv.professione)
	return t


## I personaggi incontrati, con il volto quando il modulo ce l'ha: sei per pagina.
func _mostra_personaggi(pagina: int) -> void:
	var colonna: VBoxContainer = _apri_velo("Personaggi incontrati")
	var tutti: Array = partita.personaggi()
	var per_pagina: int = 6
	var quante: int = maxi(1, ceili(float(tutti.size()) / per_pagina))
	pagina = clampi(pagina, 0, quante - 1)
	if tutti.is_empty():
		colonna.add_child(Stile.etichetta("Non avete ancora incontrato nessuno di importante.", 16, Stile.TENUE, 400))
	var griglia := GridContainer.new()
	griglia.columns = 2
	griglia.add_theme_constant_override("h_separation", 10)
	griglia.add_theme_constant_override("v_separation", 10)
	colonna.add_child(griglia)
	for i in range(pagina * per_pagina, mini(tutti.size(), (pagina + 1) * per_pagina)):
		var p: Dictionary = tutti[i]
		var riquadro: PanelContainer = Stile.pannello(Stile.SCURO, Stile.BORDO)
		riquadro.custom_minimum_size = Vector2(430, 0)
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 12)
		riquadro.add_child(riga)
		var faccia := Volto.new(_immagine(str(p["ritratto"])) if not str(p["ritratto"]).is_empty() else null, p["nome"])
		faccia.custom_minimum_size = Vector2(78, 98)
		faccia.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		riga.add_child(faccia)
		var testi := VBoxContainer.new()
		testi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		testi.add_theme_constant_override("separation", 2)
		riga.add_child(testi)
		testi.add_child(Stile.etichetta(p["nome"], 18, Stile.ACCENTO, 300))
		if not str(p["ruolo"]).is_empty():
			testi.add_child(Stile.etichetta(str(p["ruolo"]), 13, Stile.TENUE, 300))
		var descrizione: Label = Stile.a_capo(Stile.etichetta(str(p["testo"]), 14, Stile.TESTO, 300))
		descrizione.max_lines_visible = 4
		descrizione.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		testi.add_child(descrizione)
		griglia.add_child(riquadro)
		# Toccando il riquadro si legge tutto, con il ritratto grande.
		riquadro.mouse_filter = Control.MOUSE_FILTER_STOP
		riquadro.gui_input.connect(func(e):
			if (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed) or (e is InputEventScreenTouch and not e.pressed):
				_mostra_personaggio(p, pagina))
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	if quante > 1:
		var prima: Button = Stile.bottone("Indietro", "piatto", Vector2(120, 48))
		prima.disabled = pagina == 0
		prima.pressed.connect(func(): _mostra_personaggi(pagina - 1))
		tasti.add_child(prima)
		tasti.add_child(Stile.etichetta("Pagina %d di %d" % [pagina + 1, quante], 13, Stile.TENUE, 120))
		var dopo: Button = Stile.bottone("Avanti", "piatto", Vector2(120, 48))
		dopo.disabled = pagina >= quante - 1
		dopo.pressed.connect(func(): _mostra_personaggi(pagina + 1))
		tasti.add_child(dopo)
	var spazio := Control.new()
	spazio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tasti.add_child(spazio)
	var chiudi: Button = Stile.bottone("Chiudi", "primario", Vector2(140, 48))
	chiudi.pressed.connect(_chiudi_velo)
	tasti.add_child(chiudi)


func _mostra_personaggio(p: Dictionary, pagina: int) -> void:
	var colonna: VBoxContainer = _apri_velo(p["nome"])
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 18)
	colonna.add_child(riga)
	var faccia := Volto.new(_immagine(str(p["ritratto"])) if not str(p["ritratto"]).is_empty() else null, p["nome"])
	faccia.custom_minimum_size = Vector2(190, 240)
	faccia.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	riga.add_child(faccia)
	var testi := VBoxContainer.new()
	testi.add_theme_constant_override("separation", 8)
	riga.add_child(testi)
	if not str(p["ruolo"]).is_empty():
		testi.add_child(Stile.etichetta(str(p["ruolo"]), 16, Stile.TENUE, 420))
	var corpo: Label = Stile.a_capo(Stile.etichetta(str(p["testo"]), 17, Stile.TESTO, 460))
	corpo.add_theme_font_override("font", Stile.NARRAZIONE)
	testi.add_child(corpo)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	var indietro: Button = Stile.bottone("Tutti i personaggi", "normale", Vector2(200, 48))
	indietro.pressed.connect(func(): _mostra_personaggi(pagina))
	tasti.add_child(indietro)
	var chiudi: Button = Stile.bottone("Chiudi", "primario", Vector2(140, 48))
	chiudi.pressed.connect(_chiudi_velo)
	tasti.add_child(chiudi)


func _casella(titolo: String, valore: String, in_evidenza: bool) -> Control:
	var p: PanelContainer = Stile.pannello(Stile.PANNELLO, Stile.ACCENTO if in_evidenza else Stile.BORDO)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	p.add_child(v)
	var t: Label = Stile.etichetta(titolo, 11, Stile.TENUE, 36)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var n: Label = Stile.etichetta(valore, 20, Stile.ACCENTO if in_evidenza else Stile.TESTO, 36)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	return p


# --- Testo libero con il Custode IA ---------------------------------------

## Il campo libero funziona in una stanza (risponde la postazione del Mac)
## oppure in locale se su questo dispositivo l'IA e' configurata.
func _ia_disponibile() -> bool:
	return not stanza.is_empty() or ia.pronta()


func _aggiorna_libero() -> void:
	var libero_ora: bool = scontro == null and partita.finale.is_empty() and partita.in_sospeso.is_empty() and _inv().puo_agire() and not _in_attesa_ia and (partita.gruppo.size() == 1 or partita.di_turno(_inv()))
	_libero.editable = libero_ora and _ia_disponibile()
	_invia.disabled = not _libero.editable
	if _in_attesa_ia:
		_libero.placeholder_text = "Il Master sta pensando"
	elif not _ia_disponibile():
		_libero.placeholder_text = "Testo libero: serve il Master IA (Biblioteca, Master IA)"
	else:
		var con_chi: String = partita.dialogo_con(_inv())
		_libero.placeholder_text = "Che cosa chiede %s a %s?" % [_inv().nome, str(partita.avventura.get("png", {}).get(con_chi, {}).get("nome", ""))] if not con_chi.is_empty() else "Scrivi che cosa fa %s" % _inv().nome


func _testo_libero() -> void:
	var testo: String = _libero.text.strip_edges()
	if testo.is_empty() or not _libero.editable:
		return
	_tastiera.chiudi()
	_in_attesa_ia = true
	_aggiorna_libero()
	var mia_voce: String = ""
	if not stanza.is_empty():
		# In una stanza il Custode ascolta un giocatore alla volta, nell'ordine
		# in cui hanno scritto; poi risponde sulla partita aggiornata.
		mia_voce = await _aspetta_il_turno(testo)
		if mia_voce.is_empty() or partita == null:
			_in_attesa_ia = false
			if partita != null:
				_aggiorna_libero()
			return
		if await rete.versione_stato(stanza) > _versione_stanza:
			await _ricarica_stanza("")
	var inv: Investigatore = _inv()
	var messaggi: Array = CustodeIA.messaggi(partita, inv, testo)
	var risposta: Dictionary = {}
	var errore: String = ""
	_avviso("Il Master sta pensando, attendi qualche secondo")
	if ia.pronta():
		# Questo dispositivo ha il modello: risponde da solo, anche in stanza.
		risposta = await ia.chiedi(messaggi)
		errore = ia.ultimo_errore
	elif not stanza.is_empty():
		_avviso("Domanda inviata alla postazione del Master, attendi la risposta")
		var id: String = await rete.invia_richiesta_ia(stanza, messaggi)
		if id.is_empty():
			errore = "Non riesco a mandare la domanda al Master (%s)." % rete.ultimo_errore
		else:
			risposta = await rete.attendi_risposta_ia(stanza, id, 90.0)
			errore = "Il Master IA non ha risposto. Configura un servizio in Biblioteca, Master IA (anche online, senza Mac), oppure accendi la postazione sul Mac."
	_in_attesa_ia = false
	if partita == null:
		return
	if risposta.is_empty() or risposta.get("tipo", "") == "errore":
		if not mia_voce.is_empty():
			rete.esci_dalla_coda(stanza, mia_voce)
		_avviso(str(risposta.get("testo", errore)), true)
		_aggiorna_libero()
		return
	_avviso("")
	_libero.text = ""
	_gioca(func(): TestoLibero.applica(partita, inv, testo, risposta, gruppo_unito))
	if not mia_voce.is_empty():
		# Il turno passa al prossimo solo quando la mossa e' salvata.
		while _salvataggio_in_corso:
			await get_tree().create_timer(0.2).timeout
		await rete.esci_dalla_coda(stanza, mia_voce)


const ATTESA_MASSIMA_CODA := 180.0
const VOCE_SCADUTA_MS := 120000.0

## Mette la domanda in coda e aspetta che tocchi a lei. Restituisce l'id della
## voce in coda, oppure "" se non si e' riusciti (l'avviso spiega perche').
func _aspetta_il_turno(testo: String) -> String:
	var codice: String = stanza
	var mia: String = await rete.in_coda(codice, _nome_in_stanza if not _nome_in_stanza.is_empty() else _inv().nome, testo)
	if mia.is_empty():
		_avviso("Non riesco a mettere la domanda in coda (%s)." % rete.ultimo_errore, true)
		return ""
	var inizio: int = Time.get_ticks_msec()
	while codice == stanza and partita != null:
		var elenco: Array = await rete.coda(codice)
		var io: Array = elenco.filter(func(x): return x["id"] == mia)
		if io.is_empty():
			_avviso("La tua domanda è uscita dalla coda: riscrivila.", true)
			return ""
		var prima: Array = []
		for voce in elenco:
			if voce["id"] == mia:
				break
			if voce["quando"] < io[0]["quando"] - VOCE_SCADUTA_MS:
				# Una domanda rimasta li' da troppo: chi l'ha scritta se n'e' andato.
				rete.esci_dalla_coda(codice, voce["id"])
			else:
				prima.append(voce)
		if prima.is_empty():
			return mia
		_avviso("In coda: il Master sta ascoltando %s. Poi tocca a te%s." % [prima[0]["nome"], "" if prima.size() == 1 else " (prima di te altri %d)" % (prima.size() - 1)])
		if (Time.get_ticks_msec() - inizio) / 1000.0 > ATTESA_MASSIMA_CODA:
			await rete.esci_dalla_coda(codice, mia)
			_avviso("Il Master è rimasto occupato troppo a lungo: riprova tra poco.", true)
			return ""
		await get_tree().create_timer(1.5).timeout
	return ""


## Messaggio ben visibile sopra le azioni (attesa o errore dell'IA);
## con testo vuoto la guida torna normale.
func _avviso(testo: String, _errore: bool = false) -> void:
	var acceso: bool = not testo.is_empty()
	# Sul telefono la guida va sempre a capo: lo schermo e' stretto.
	_guida.clip_text = not acceso and not _telefono
	_guida.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if acceso or _telefono else TextServer.AUTOWRAP_OFF
	_guida.add_theme_color_override("font_color", Stile.ACCENTO if acceso else Stile.TENUE)
	_guida.add_theme_font_size_override("font_size", 15 if acceso else 13)
	if acceso:
		_guida.text = testo


func _avvia_postazione() -> void:
	if not ia.postazione or not rete.configurata():
		return
	if await rete.ruolo_custode() == "io":
		ia.servi(rete)


func _pannello_ia(messaggio: String = "") -> void:
	var colonna: VBoxContainer = _apri_velo("Master IA")
	colonna.add_child(Stile.a_capo(Stile.etichetta("Il Master IA interpreta il testo libero dei giocatori; dadi, indizi ed esiti restano al gioco. Può girare con Ollama su questo computer oppure con un servizio online e la tua chiave API, salvata solo su questo dispositivo.", 15, Stile.TENUE, 700)))
	var servizio := OptionButton.new()
	servizio.custom_minimum_size = Vector2(400, 44)
	var chiavi: Array = CustodeIA.SERVIZI.keys()
	for k in chiavi:
		servizio.add_item(CustodeIA.SERVIZI[k]["nome"])
	servizio.select(chiavi.find(ia.servizio))
	colonna.add_child(servizio)
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	colonna.add_child(riga)
	riga.add_child(Stile.etichetta("Indirizzo", 14, Stile.TENUE, 90))
	var indirizzo := LineEdit.new()
	indirizzo.text = ia.url
	indirizzo.custom_minimum_size = Vector2(320, 44)
	indirizzo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga.add_child(indirizzo)
	var riga_chiave := HBoxContainer.new()
	riga_chiave.add_theme_constant_override("separation", 8)
	colonna.add_child(riga_chiave)
	riga_chiave.add_child(Stile.etichetta("Chiave API", 14, Stile.TENUE, 90))
	var chiave := LineEdit.new()
	chiave.text = ia.chiave
	chiave.secret = true
	chiave.placeholder_text = "Incolla qui la chiave"
	chiave.custom_minimum_size = Vector2(320, 44)
	chiave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga_chiave.add_child(chiave)
	var cerca: Button = Stile.bottone("Cerca i modelli", "normale", Vector2(170, 44))
	riga_chiave.add_child(cerca)
	var scelta := OptionButton.new()
	scelta.custom_minimum_size = Vector2(400, 44)
	scelta.add_item(ia.modello if not ia.modello.is_empty() else "Nessun modello scelto")
	if not ia.modello.is_empty():
		scelta.set_item_metadata(0, ia.modello)
	colonna.add_child(scelta)
	var stato: Label = Stile.a_capo(Stile.etichetta(messaggio, 15, Stile.ACCENTO, 700))
	colonna.add_child(stato)
	var postazione := CheckButton.new()
	postazione.text = "Questo dispositivo risponde anche ai giocatori delle stanze (tieni la pagina aperta)"
	postazione.button_pressed = ia.postazione
	postazione.add_theme_font_size_override("font_size", 15)
	colonna.add_child(postazione)
	var aiuto: Label = Stile.a_capo(Stile.etichetta("", 13, Stile.TENUE, 700))
	colonna.add_child(aiuto)
	var consumo: Label = Stile.etichetta(_riga_consumo(), 15, Stile.TESTO, 600)
	colonna.add_child(consumo)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	var prova: Button = Stile.bottone("Prova", "normale", Vector2(140, 48))
	tasti.add_child(prova)
	var salva: Button = Stile.bottone("Salva", "primario", Vector2(140, 48))
	tasti.add_child(salva)
	var conto: Button = Stile.bottone("Consumo e costi", "normale", Vector2(190, 48))
	conto.pressed.connect(_pannello_consumo)
	tasti.add_child(conto)
	var chiudi: Button = Stile.bottone("Chiudi", "piatto", Vector2(140, 48))
	chiudi.pressed.connect(_chiudi_velo)
	tasti.add_child(chiudi)
	var mostra := func():
		var k: String = chiavi[servizio.selected]
		riga_chiave.get_child(0).visible = k != "ollama"
		chiave.visible = k != "ollama"
		match k:
			"ollama":
				aiuto.text = "Usa Chrome: Safari non lascia parlare la pagina con Ollama. Avvia Ollama col permesso per questa pagina (file Avvia Ollama per GURPS, oppure nel Terminale  OLLAMA_ORIGINS=\"https://tannoiser2.github.io\" ollama serve)."
			"gemini":
				aiuto.text = "Crea la chiave gratuita su aistudio.google.com (Get API key). Modello consigliato: uno Flash. Funziona da qualsiasi browser, anche su iPad."
			"openai":
				aiuto.text = "OpenRouter: chiave su openrouter.ai, indirizzo https://openrouter.ai/api/v1. OpenAI: indirizzo https://api.openai.com/v1. Con un modello economico costa pochi centesimi a serata."
	# Il modello si legge dalla tendina: le funzioni anonime di GDScript
	# copiano le variabili locali, quindi una lista riassegnata non sarebbe
	# vista dagli altri pulsanti.
	var prendi := func():
		var k: String = chiavi[servizio.selected]
		if k != ia.servizio:
			ia.modello = ""
		ia.servizio = k
		ia.url = indirizzo.text.strip_edges()
		ia.chiave = chiave.text.strip_edges()
		if scelta.selected >= 0 and scelta.get_item_metadata(scelta.selected) != null:
			ia.modello = str(scelta.get_item_metadata(scelta.selected))
	servizio.item_selected.connect(func(_i):
		indirizzo.text = CustodeIA.SERVIZI[chiavi[servizio.selected]]["url"]
		scelta.clear()
		scelta.add_item("Tocca Cerca i modelli")
		stato.text = ""
		mostra.call())
	mostra.call()
	cerca.pressed.connect(func():
		var k: String = chiavi[servizio.selected]
		ia.servizio = k
		ia.url = indirizzo.text.strip_edges()
		ia.chiave = chiave.text.strip_edges()
		stato.text = "Ricerca dei modelli"
		var modelli: Array = await ia.modelli()
		scelta.clear()
		var preferito: int = -1
		for m in modelli:
			scelta.add_item(m)
			scelta.set_item_metadata(scelta.item_count - 1, m)
			if m == ia.modello:
				preferito = scelta.item_count - 1
			elif preferito < 0 and k == "gemini" and m.contains("flash") and not m.contains("lite") and not m.contains("preview") and not m.contains("image") and not m.contains("tts"):
				preferito = scelta.item_count - 1
		if preferito >= 0:
			scelta.select(preferito)
		stato.text = "%d modelli trovati. Scegline uno e tocca Salva." % modelli.size() if not modelli.is_empty() else ia.ultimo_errore)
	salva.pressed.connect(func():
		prendi.call()
		var accendi: bool = postazione.button_pressed and not ia.postazione
		ia.postazione = postazione.button_pressed
		ia.salva()
		consumo.text = _riga_consumo()
		if accendi:
			_avvia_postazione()
		stato.text = "Salvato. Modello: %s." % (ia.modello if not ia.modello.is_empty() else "nessuno"))
	prova.pressed.connect(func():
		prendi.call()
		if ia.modello.is_empty():
			stato.text = "Prima tocca Cerca i modelli e scegline uno."
			return
		stato.text = "Domanda di prova al modello, può volerci un minuto"
		var r: Dictionary = await ia.chiedi([{"role": "system", "content": CustodeIA.ISTRUZIONI}, {"role": "user", "content": "LUOGO: Una stanza vuota.\nAZIONI DISPONIBILI:\n- nessuna\nLUOGHI RAGGIUNGIBILI:\n- nessuno\nRICHIESTA DEL GIOCATORE: Mi guardo intorno."}])
		if is_instance_valid(consumo):
			consumo.text = _riga_consumo()
		stato.text = ("Risposta: " + str(r.get("testo", JSON.stringify(r)))) if not r.is_empty() else ia.ultimo_errore)


func _aggiorna_costo_ia() -> void:
	if _costo_ia != null and is_instance_valid(_costo_ia):
		_costo_ia.text = "Spesa IA: %s" % CustodeIA.costo_testo(float(ia.sessione["costo"])).replace(" di dollaro", "")


func _riga_consumo() -> String:
	if ia.servizio == "ollama":
		return "Spesa: nessuna, Ollama gira sul tuo computer."
	return "Spesa stimata: questa sessione %s, dal %s %s." % [CustodeIA.costo_testo(float(ia.sessione["costo"])), _data_breve(str(ia.totale["dal"])), CustodeIA.costo_testo(float(ia.totale["costo"]))]


## Il conto dell'IA nei dettagli: richieste, token, spesa, credito e prezzi.
func _pannello_consumo() -> void:
	var colonna: VBoxContainer = _apri_velo("Consumo del Master IA")
	var consumo: Label = Stile.a_capo(Stile.etichetta(_testo_consumo(), 16, Stile.TESTO, 680))
	colonna.add_child(consumo)
	var credito: Label = Stile.a_capo(Stile.etichetta("", 16, Stile.ACCENTO, 680))
	colonna.add_child(credito)
	colonna.add_child(Stile.a_capo(Stile.etichetta("Prezzi del modello %s, in dollari per milione di token. Sono quelli del listino di dicembre 2026: se il servizio li cambia, correggili qui." % ia.modello, 15, Stile.TENUE, 680)))
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 8)
	colonna.add_child(riga)
	riga.add_child(Stile.etichetta("Lettura", 15, Stile.TENUE, 80))
	var p_ingresso := LineEdit.new()
	p_ingresso.custom_minimum_size = Vector2(100, 44)
	riga.add_child(p_ingresso)
	riga.add_child(Stile.etichetta("Scrittura", 15, Stile.TENUE, 90))
	var p_uscita := LineEdit.new()
	p_uscita.custom_minimum_size = Vector2(100, 44)
	riga.add_child(p_uscita)
	var pr: Vector2 = ia.prezzi()
	p_ingresso.text = ("%.2f" % pr.x).replace(".", ",")
	p_uscita.text = ("%.2f" % pr.y).replace(".", ",")
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	var salva: Button = Stile.bottone("Salva i prezzi", "primario", Vector2(180, 48))
	salva.pressed.connect(func():
		ia.prezzo_ingresso = p_ingresso.text.replace(",", ".").to_float()
		ia.prezzo_uscita = p_uscita.text.replace(",", ".").to_float()
		ia.salva()
		credito.text = "Prezzi salvati: valgono per le prossime richieste.")
	tasti.add_child(salva)
	var automatici: Button = Stile.bottone("Prezzi automatici", "normale", Vector2(190, 48))
	automatici.pressed.connect(func():
		ia.prezzo_ingresso = -1.0
		ia.prezzo_uscita = -1.0
		ia.salva()
		_pannello_consumo())
	tasti.add_child(automatici)
	var azzera: Button = Stile.bottone("Azzera il conto", "normale", Vector2(170, 48))
	azzera.pressed.connect(func():
		ia.azzera_consumo()
		consumo.text = _testo_consumo())
	tasti.add_child(azzera)
	var indietro: Button = Stile.bottone("Indietro", "piatto", Vector2(130, 48))
	indietro.pressed.connect(func(): _pannello_ia(""))
	tasti.add_child(indietro)
	var c: Dictionary = await ia.credito()
	if not c.is_empty() and is_instance_valid(credito):
		credito.text = "Credito OpenRouter rimasto: %s (spesi finora %s)." % [CustodeIA.costo_testo(c["rimasto"]), CustodeIA.costo_testo(c["speso"])]
	elif is_instance_valid(credito) and credito.text.is_empty() and ia.servizio == "gemini":
		credito.text = "Google non dice il credito rimasto alle app: lo vedi su aistudio.google.com, alla voce Usage and Billing."


## Il conto dell'IA in una riga: sessione e totale da quando lo si e' azzerato.
func _testo_consumo() -> String:
	var s: Dictionary = ia.sessione
	var t: Dictionary = ia.totale
	if ia.servizio == "ollama":
		return "Ollama gira sul tuo computer: non costa nulla. Richieste in questa sessione: %d." % int(s["richieste"])
	return "Modello: %s. Questa sessione: %d richieste, %s token letti e %s scritti (ragionamento compreso), %s. Dal %s: %d richieste, %s token, %s. I costi sono stime dai prezzi qui sotto (con OpenRouter sono quelli veri); con la chiave gratuita di Gemini non paghi nulla." % [
		ia.modello, int(s["richieste"]), _migliaia(int(s["ingresso"])), _migliaia(int(s["uscita"])), CustodeIA.costo_testo(float(s["costo"])),
		_data_breve(str(t["dal"])), int(t["richieste"]), _migliaia(int(t["ingresso"]) + int(t["uscita"])), CustodeIA.costo_testo(float(t["costo"]))]


static func _migliaia(n: int) -> String:
	var testo: String = str(n)
	var fuori: String = ""
	while testo.length() > 3:
		fuori = "." + testo.right(3) + fuori
		testo = testo.left(testo.length() - 3)
	return testo + fuori


static func _data_breve(iso: String) -> String:
	var p: PackedStringArray = iso.split("-")
	return "%s/%s/%s" % [p[2], p[1], p[0]] if p.size() == 3 else iso


# --- Gioco ---------------------------------------------------------------

## "a Eleanor" ma "ad Arthur".
static func _a_chi(nome: String) -> String:
	return ("ad " if nome.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + nome


func _vai(id: String) -> void:
	if partita.gruppo.size() > 1 and scontro == null and not partita.di_turno(_inv()):
		var tocca: Investigatore = partita.prossimo_di_turno()
		_avviso("Prima tocca %s, che è più indietro nell'orario." % (_a_chi(tocca.nome) if tocca != null else "a un altro"), true)
		return
	_interlocutore = ""
	_gioca(func(): partita.muovi(_inv(), id, gruppo_unito))
	# Arrivati in un luogo, si torna al racconto.
	if _mappa_grande:
		_mappa_grande = false
		_disponi()


## Esegue una mossa e trasforma le nuove voci del diario in una pagina.
func _voci_inseguimento() -> Array:
	var voci: Array = []
	if inseguimento.attesa.is_empty():
		return voci
	var inv: Investigatore = _inv()
	var v: Dictionary = inseguimento._voce(inv.nome)
	_guida.text = "Inseguimento, round %d: %s ha %d %s di movimento." % [inseguimento.numero_round, inv.nome, int(v.get("azioni", 1)), "azione" if int(v.get("azioni", 1)) == 1 else "azioni"]
	if v.has("veicolo"):
		_guida.text += " %s: struttura %d su %d." % [v["veicolo"].get("nome", "Automobile"), maxi(int(v["veicolo"].get("struttura", 0)), 0), int(v["veicolo"].get("struttura_max", 0))]
	for o in inseguimento.opzioni():
		var scelta: Dictionary = o
		match o["azione"]:
			"corri":
				voci.append({"titolo": "Corri" if inseguimento.fuga else "Insegui", "sotto": "Tutte le azioni per avanzare", "tipo": "primario", "fai": func(): _corri(scelta)})
			"prudenza":
				voci.append({"titolo": "Avanza con prudenza", "sotto": "Un'azione in più per un dado bonus sul pericolo", "tipo": "normale", "fai": func(): _corri(scelta)})
			"affronta":
				voci.append({"titolo": "Fermati e affrontali", "sotto": "Finisce la fuga, comincia lo scontro", "tipo": "normale", "fai": func(): _corri(scelta)})
			"spara":
				voci.append({"titolo": "%s spara a %s" % [o["chi"], o["bersaglio"]], "sotto": "Dal finestrino, con un dado penalità; poi si guida", "tipo": "normale", "fai": func(): _corri(scelta)})
	return voci


func _corri(scelta: Dictionary) -> void:
	var prima: int = partita.diario.size()
	inseguimento.scegli(scelta)
	if inseguimento.finito:
		inseguimento = null
	_pagina_azioni = 0
	_nuova_pagina(prima)
	_aggiorna()


## Un'uscita verso un luogo mai visto, su una mappa di interni: solo la
## direzione rispetto a dove si e' ("Passaggio a nord-ovest"), o il testo
## "uscita_anonima" del luogo ("Giù, in fondo al pozzo").
func _uscita_anonima(verso: String, qui: String, id_mappa: String) -> String:
	var proprio: String = str(partita.luogo(verso).get("uscita_anonima", ""))
	if not proprio.is_empty():
		return proprio
	var a: Array = partita.luogo(qui).get("mappa", {}).get(id_mappa, [])
	var b: Array = partita.luogo(verso).get("mappa", {}).get(id_mappa, [])
	if a.size() < 2 or b.size() < 2:
		return "Un passaggio"
	var d := Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1]))
	if d.length() < 0.03:
		return "Un passaggio qui vicino"
	# Nord in alto: l'asse y dell'immagine scende verso sud.
	var nomi: Array = ["est", "sud-est", "sud", "sud-ovest", "ovest", "nord-ovest", "nord", "nord-est"]
	var settore: int = int(round(fposmod(d.angle(), TAU) / (TAU / 8.0))) % 8
	return "Passaggio a " + nomi[settore]


func _gioca(mossa: Callable) -> void:
	var prima: int = partita.diario.size()
	mossa.call()
	if _vista_tel != null and is_instance_valid(_vista_tel) and partita.diario.size() > prima:
		_tab_telefono = "racconto"
		_vista_tel.mostra("racconto")
	_pagina_azioni = 0
	_nuova_pagina(prima)
	# Sulla TV, a gruppo diviso, si passa da soli a chi tocca adesso.
	if not _telefono and partita.gruppo.size() > 1 and scontro == null and inseguimento == null and not partita.di_turno(_inv()):
		var prossimo: Investigatore = partita.prossimo_di_turno()
		if prossimo != null and not _nascosto_qui(prossimo):
			attivo = partita.gruppo.find(prossimo)
	# Sulla TV non si resta su chi e' in una scena segreta.
	if not _telefono and _nascosto_qui(_inv()):
		for i in range(partita.gruppo.size()):
			if not partita.gruppo[i].morto and not _nascosto_qui(partita.gruppo[i]):
				attivo = i
				break
	_aggiorna()
	# Un documento appena trovato non si apre subito: prima si legge il
	# racconto, poi in fondo alla pagina "Avanti" diventa "Leggi il documento".
	for i in range(prima, partita.diario.size()):
		if partita.diario[i]["tipo"] == "documento":
			_documento_da_leggere = str(partita.diario[i].get("documento", ""))
			_mostra_pagina()
			break


## Il giocatore lancia i dadi sul telefono: al tocco il motore fa il tiro,
## i dadi rotolano fino al risultato, poi si torna al racconto.
func _lancia_a_mano(titolo: String, sotto: String, mossa: Callable) -> void:
	var lancio := LancioDadi.new(titolo, sotto, 1, 3 if Prove.gurps() else 0)
	add_child(lancio)
	lancio.tira.connect(func():
		var prima: int = partita.diario.size()
		_gioca(mossa)
		var tiro: Dictionary = {}
		for i in range(prima, partita.diario.size()):
			if partita.diario[i].get("tipo", "") == "tiro" and partita.diario[i].get("prova", {}).has("lancio"):
				tiro = partita.diario[i]["prova"]
				break
		if tiro.is_empty():
			lancio.queue_free()
			return
		var esito: String = Prove.nome_livello(int(tiro.get("livello", Prove.FALLIMENTO)))
		if tiro["lancio"].has("dadi"):
			lancio.lancia_d6(tiro["lancio"]["dadi"], "%s (%d su %d)" % [esito, int(tiro["tiro"]), int(tiro.get("soglia", tiro.get("valore", 0)))], bool(tiro.get("riuscito", false)))
			return
		lancio.lancia(int(tiro["lancio"].get("unita", 0)), tiro["lancio"].get("decine", [0]), "%s (%d su %d)" % [esito, int(tiro["tiro"]), int(tiro.get("soglia", tiro.get("valore", 0)))], bool(tiro.get("riuscito", false))))
	lancio.chiuso.connect(func(): lancio.queue_free())


func _combatti(scelta: Dictionary) -> void:
	var prima: int = partita.diario.size()
	scontro.scegli(scelta)
	if _vista_tel != null and is_instance_valid(_vista_tel):
		_tab_telefono = "racconto"
	if scontro.finito:
		scontro = null
	_pagina_azioni = 0
	_nuova_pagina(prima)
	_aggiorna()


func _fine_partita() -> void:
	if _editor_da_parte != null:
		_fine_prova()
		return
	_salva_veterani()
	if stanza.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SALVATAGGIO))
		_invia_archivio({"finita": true, "aggiornato": Time.get_unix_time_from_system()})
	stanza = ""
	_mostra_menu()


func _nuova_pagina(da: int) -> void:
	# Un personaggio appena incontrato diventa l'interlocutore della pagina.
	# Se l'azione nomina con chi si parla, vince lei.
	for i in range(da, partita.diario.size()):
		if _con_azione:
			break
		if partita.diario[i].get("tipo", "") == "incontro" and not str(partita.diario[i].get("png", "")).is_empty():
			_interlocutore = str(partita.diario[i]["png"])
			break
	_con_azione = false
	var testo: String = _testo_voci(da)
	if testo.is_empty():
		return
	pagine.append(testo)
	if pagine.size() > 200:
		pagine.pop_front()
	indice_pagina = pagine.size() - 1
	_riga = 0


func _testo_voci(da: int) -> String:
	var righe: Array = []
	# Indizi, oggetti e documenti trovati vanno in fondo, dopo il racconto
	# di quello che succede.
	var trovati: Array = []
	_ultimo_tiro = {}
	for i in range(da, partita.diario.size()):
		var v: Dictionary = partita.diario[i]
		var testo: String = _sicuro(str(v["testo"]))
		var per: String = str(v.get("privato", ""))
		var righe_prima: int = righe.size()
		var trovati_prima: int = trovati.size()
		match v["tipo"]:
			"narrazione", "finale":
				righe.append(testo)
			"spostamento":
				righe.append("[font_size=15][color=#5a6b7c]%s[/color][/font_size]" % testo.to_upper())
			"scena":
				righe.append("[font_size=15][color=#8a2c1c]%s[/color][/font_size]" % testo.to_upper())
			"azione":
				righe.append("[i][color=#5a6b7c]%s: %s[/color][/i]" % [_sicuro(v.get("chi", "")), testo])
			"indizio":
				var spiegazione: String = _sicuro(partita.avventura.get("indizi", {}).get(v.get("indizio", ""), {}).get("testo", ""))
				trovati.append("[b]%s.[/b] %s" % [testo, spiegazione])
			"oggetto":
				trovati.append("[i][color=#5a6b7c]%s prende: %s[/color][/i]" % [_sicuro(v.get("chi", "")), testo])
			"tiro":
				if v.get("nascosto", false):
					# Il tiro nascosto: solo il gesto, niente numeri ne' dadi.
					righe.append(_riga_tecnica(testo))
				else:
					righe.append(_riga_tecnica("%s. %s" % [_sicuro(v.get("chi", "")), testo]))
					_ultimo_tiro = {"prova": v.get("prova", {}), "testo": "%s. %s" % [v.get("chi", ""), v["testo"]]}
			"sanita":
				righe.append(_riga_tecnica(testo))
				_ultimo_tiro = {"prova": {"tiro": v.get("esito", {}).get("tiro", 0), "riuscito": v.get("esito", {}).get("riuscito", false)}, "testo": v["testo"]}
			"scontro_fine":
				righe.append(_riga_tecnica("Lo scontro finisce: %s." % testo))
			"inseguimento":
				righe.append(testo if not testo.begins_with("Tiro Velocità") else _riga_tecnica(testo))
			"inseguimento_fine":
				righe.append(_riga_tecnica("L'inseguimento finisce: %s." % testo))
			"documento":
				trovati.append("[b]Documento: %s.[/b] [i][color=#5a6b7c]Leggilo a fine pagina; lo ritrovi in Indizi.[/color][/i]" % testo)
			"follia":
				righe.append("[color=#8a2c1c][b]%s[/b][/color]" % testo)
			"cura", "danno":
				righe.append(_riga_tecnica(testo))
			"sviluppo", "incontro":
				righe.append(_riga_tecnica(testo))
			"scontro":
				if v.has("round"):
					# La frase narrativa, poi i fatti di gioco fra parentesi, in piccolo.
					var parentesi: int = testo.rfind(" (")
					if parentesi > 0 and testo.ends_with(")"):
						righe.append("%s %s" % [testo.left(parentesi), _riga_tecnica(testo.substr(parentesi + 1))])
					else:
						righe.append(testo)
			_:
				righe.append(testo)
		# Le pagine viaggiano fra i dispositivi: la parte privata e' marcata, e
		# ogni schermo decide se mostrarla (_filtra_privati).
		if not per.is_empty():
			for j in range(righe_prima, righe.size()):
				righe[j] = PRIVATO_APRI + per + PRIVATO_SEP + righe[j] + PRIVATO_CHIUDI
			for j in range(trovati_prima, trovati.size()):
				trovati[j] = PRIVATO_APRI + per + PRIVATO_SEP + trovati[j] + PRIVATO_CHIUDI
	if not trovati.is_empty():
		righe.append("[font_size=15][color=#5a6b7c]TROVATO[/color][/font_size]")
		righe.append_array(trovati)
	return "\n".join(righe)


const PRIVATO_APRI := "\u0001P"
const PRIVATO_SEP := "\u0002"
const PRIVATO_CHIUDI := "\u0001/P\u0002"


## Una pagina con le parti private: ognuna resta solo dove la si puo' vedere.
func _filtra_privati(pagina: String) -> String:
	if not pagina.contains(PRIVATO_APRI):
		return pagina
	var fuori: String = ""
	var resto: String = pagina
	while resto.contains(PRIVATO_APRI):
		var i: int = resto.find(PRIVATO_APRI)
		var j: int = resto.find(PRIVATO_SEP, i)
		var k: int = resto.find(PRIVATO_CHIUDI, j)
		if j < 0 or k < 0:
			break
		fuori += resto.left(i)
		var per: String = resto.substr(i + PRIVATO_APRI.length(), j - i - PRIVATO_APRI.length())
		var testo: String = resto.substr(j + 1, k - j - 1)
		if _vede_privato(per):
			if per.begins_with("S:"):
				fuori += testo
			else:
				fuori += "[i][color=#8a2c1c]%s[/color] %s[/i]" % ["Solo per te:" if _telefono else "Solo per %s:" % _sicuro(per), testo]
		elif per.begins_with("S:"):
			# Una scena privata: gli altri sanno solo che non sanno.
			var segnaposto: String = "[i][color=#5a6b7c]Intanto, %s: quello che succede lo sa solo chi c'è.[/color][/i]" % _sicuro(" e ".join(Partita.destinatari(per)))
			if not fuori.ends_with(segnaposto + "\n") and not fuori.ends_with(segnaposto):
				fuori += segnaposto
			else:
				resto = resto.substr(k + PRIVATO_CHIUDI.length())
				if resto.begins_with("\n"):
					resto = resto.substr(1)
				continue
		resto = resto.substr(k + PRIVATO_CHIUDI.length())
		# Una riga privata nascosta non lascia una riga vuota.
		if not _vede_privato(per) and not per.begins_with("S:") and resto.begins_with("\n"):
			resto = resto.substr(1)
	return fuori + resto


## Sulla TV un investigatore e' "altrove" se e' in un luogo segreto (una
## prigione, un nascondiglio) dove tutti quelli che ci sono hanno un telefono:
## non si mostra ne' lui ne' dove si trova.
func _nascosto_qui(m: Investigatore) -> bool:
	if partita == null or m == null or stanza.is_empty():
		return false
	var dove: String = partita.luogo_di(m)
	if not partita.luogo(dove).get("segreto", false):
		return false
	if _telefono:
		# Sul telefono: lo vedi solo se sei tu, o se sei li' con lui.
		var mio: Investigatore = partita._trova(_mio)
		return m.nome != _mio and (mio == null or partita.luogo_di(mio) != dove)
	for altro in partita.presenti(dove):
		if not partita.in_mano.has(altro.nome):
			return false
	return true


## Chi vede una cosa privata: il telefono del suo investigatore; la TV solo
## se quell'investigatore non ha un telefono (si gioca tutti sullo schermo).
func _vede_privato(per: String) -> bool:
	var chi: Array = Partita.destinatari(per)
	if _telefono:
		return chi.has(_mio)
	# La TV la mostra se qualcuno di loro non ha un telefono: si gioca sulla TV.
	return partita == null or chi.any(func(n): return not partita.in_mano.has(n))


func _racconta(indice: int) -> void:
	var inv: Investigatore = partita._trova(_mio) if _telefono else _inv()
	if inv == null:
		return
	_gioca(func(): partita.racconta(indice, inv))


func _sicuro(testo: String) -> String:
	return testo.replace("[", "[lb]")


func _riga_tecnica(testo: String) -> String:
	return "[font_size=15][color=#5a6b7c]%s[/color][/font_size]" % testo


func _mostra_pagina() -> void:
	if pagine.is_empty():
		return
	indice_pagina = clampi(indice_pagina, 0, pagine.size() - 1)
	_testo.text = _filtra_privati(pagine[indice_pagina])
	var ultima: bool = indice_pagina == pagine.size() - 1
	_dado.visible = ultima and not _ultimo_tiro.is_empty() and _ultimo_tiro.get("prova", {}).has("tiro")
	_leggi_ad_alta_voce.call_deferred()
	if _dado.visible:
		var prova: Dictionary = _ultimo_tiro["prova"]
		var numero: int = int(prova["tiro"])
		var tre: Array = prova.get("lancio", {}).get("dadi", []) if Prove.gurps() else []
		_dado_terzo.visible = tre.size() == 3
		if tre.size() == 3:
			# GURPS: i tre dadi da sei, uno per faccia.
			_dado_decine.text = str(int(tre[0]))
			_dado_unita.text = str(int(tre[1]))
			_dado_terzo.text = str(int(tre[2]))
		else:
			_dado_decine.text = "%02d" % ((numero / 10) * 10 % 100)
			_dado_unita.text = str(numero % 10)
		var livello: int = int(prova.get("livello", Prove.NORMALE if prova.get("riuscito", false) else Prove.FALLIMENTO))
		_dado_esito.text = Prove.nome_livello(livello) if prova.has("livello") else ("Riuscito" if prova.get("riuscito", false) else "Fallito")
		_dado_esito.add_theme_color_override("font_color", Color("4b7a43") if prova.get("riuscito", false) else Color("a63d2a"))
		_dado_testo.text = _ultimo_tiro["testo"]
	_impagina.call_deferred()


## Divide il testo in pagine che entrano nella finestra, senza tagliare righe.
func _impagina() -> void:
	if _testo == null or pagine.is_empty() or _finestra.size.x <= 0:
		return
	var altezza: float = _finestra.size.y
	# Una pagina che lascerebbe sola una riga o due nella successiva si
	# stringe un poco (fino a 16 punti) invece di far girare pagina per niente.
	for corpo in [19, 18, 17, 16]:
		for chiave in ["normal_font_size", "italics_font_size", "bold_font_size"]:
			_testo.add_theme_font_size_override(chiave, corpo)
		_testo.size = Vector2(_finestra.size.x, 100000)
		_dividi_righe(altezza)
		if _inizi_pagina.size() == 1 or _testo.get_line_count() - _inizi_pagina.back() > 2:
			break
	_riga = clampi(_riga, 0, _inizi_pagina.size() - 1)
	var inizio: float = _testo.get_line_offset(_inizi_pagina[_riga])
	var fine_pagina: float = _testo.get_line_offset(_inizi_pagina[_riga + 1]) if _riga + 1 < _inizi_pagina.size() else _testo.get_content_height()
	_testo.position = Vector2(0, -inizio)
	# Si vede solo la pagina: le righe successive restano fuori dalla finestra.
	_testo.size = Vector2(_finestra.size.x, fine_pagina)
	var altro_sotto: bool = _riga + 1 < _inizi_pagina.size()
	var ultima: bool = not altro_sotto and indice_pagina >= pagine.size() - 1
	_avanti.text = "Continua" if altro_sotto else ("Leggi il documento" if ultima and not _documento_da_leggere.is_empty() else "Avanti")
	_avanti.disabled = ultima and _documento_da_leggere.is_empty()
	_indietro.disabled = _riga == 0 and indice_pagina == 0
	_conta_pagine.text = "Pagina %d di %d" % [indice_pagina + 1, pagine.size()]


## Dove comincia ogni pagina. La fine di una riga si misura senza lo spazio
## tra i paragrafi che la segue: quello puo' restare fuori dalla finestra.
func _dividi_righe(altezza: float) -> void:
	var totali: int = _testo.get_line_count()
	var tra_righe: float = float(_testo.get_theme_constant("line_separation"))
	var tra_paragrafi: float = float(_testo.get_theme_constant("paragraph_separation"))
	var testo: String = _testo.get_parsed_text()
	_inizi_pagina = [0]
	for i in range(1, totali):
		var fine: float = _testo.get_content_height()
		if i + 1 < totali:
			# La riga i finisce un paragrafo se la successiva comincia dopo un a capo.
			var inizio_dopo: int = _testo.get_line_range(i + 1).x
			var a_capo: bool = inizio_dopo > 0 and inizio_dopo <= testo.length() and testo[inizio_dopo - 1] == "\n"
			fine = _testo.get_line_offset(i + 1) - tra_righe - (tra_paragrafi if a_capo else 0.0)
		if fine - _testo.get_line_offset(_inizi_pagina.back()) > altezza:
			_inizi_pagina.append(i)


func _sfoglia(verso: int) -> void:
	if verso > 0 and not _documento_da_leggere.is_empty() and _riga + 1 >= _inizi_pagina.size() and indice_pagina >= pagine.size() - 1:
		var id: String = _documento_da_leggere
		_documento_da_leggere = ""
		_mostra_pagina()
		_apri_documento(id)
		return
	if verso > 0:
		if _riga + 1 < _inizi_pagina.size():
			_riga += 1
		elif indice_pagina < pagine.size() - 1:
			indice_pagina += 1
			_riga = 0
	else:
		if _riga > 0:
			_riga -= 1
		elif indice_pagina > 0:
			indice_pagina -= 1
			_riga = 0
	_mostra_pagina()
	_condividi_lettura()


## Chi sfoglia il racconto lo fa sfogliare a tutti: la TV e gli altri
## telefoni seguono. Si manda il punto del testo (in caratteri), perche'
## ogni schermo divide le pagine a modo suo.
func _condividi_lettura() -> void:
	if stanza.is_empty() or not rete.configurata() or _testo == null or _inizi_pagina.is_empty():
		return
	_lettura_t += 1
	_lettura_mia = {"p": indice_pagina, "c": _testo.get_line_range(_inizi_pagina[_riga]).x, "n": pagine.size(), "t": Time.get_ticks_msec()}
	rete.scrivi_lettura(stanza, _lettura_mia)


func _segui_lettura(d: Dictionary) -> void:
	if d.is_empty() or str(d.get("chi", "")) == rete.uid or _testo == null:
		return
	var firma: String = "%s:%s:%s" % [d.get("chi", ""), d.get("t", 0), d.get("p", 0)]
	if firma == _lettura_vista:
		return
	_lettura_vista = firma
	if int(d.get("n", -1)) != pagine.size():
		return
	var p: int = clampi(int(d.get("p", 0)), 0, pagine.size() - 1)
	if p != indice_pagina:
		indice_pagina = p
		_riga = 0
		_mostra_pagina()
	# La riga di questo schermo che contiene quel punto del testo.
	var c: int = int(d.get("c", 0))
	var r: int = 0
	for i in range(_inizi_pagina.size()):
		if _testo.get_line_range(_inizi_pagina[i]).x <= c:
			r = i
	if r != _riga:
		_riga = r
		_impagina()


# --- Finestre sovrapposte -------------------------------------------------

# --- Investigatori: schede, creazione, scelta del gruppo -----------------------

## La scheda completa a tutto schermo, sopra la partita.
func _mostra_scheda(inv: Investigatore) -> void:
	_chiudi_velo()
	_velo = Control.new()
	_velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_velo)
	var scuro := ColorRect.new()
	scuro.color = Color(0, 0, 0, 0.8)
	scuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_velo.add_child(scuro)
	var quadro: PanelContainer = Stile.pannello(Stile.PANNELLO, Stile.BORDO_CHIARO)
	var bordo: MarginContainer = Stile.margine(quadro, 12)
	bordo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_velo.add_child(bordo)
	var vista := SchedaVista.new(inv, amb, _volto_di(inv))
	if partita != null:
		vista.armi_modulo = partita.avventura.get("armi", {})
		vista.incantesimi_modulo = partita.avventura.get("incantesimi", {})
	vista.con_chiudi = true
	vista.con_foto = true
	vista.chiudi.connect(func():
		_chiudi_velo()
		if partita != null and _velo == null and is_instance_valid(_scheda):
			_aggiorna())
	vista.foto_cambiata.connect(func(foto): _salva_foto(inv, foto))
	quadro.add_child(Stile.margine(vista, 10))


## La foto nuova resta all'investigatore: nella partita e nello schedario.
func _salva_foto(inv: Investigatore, foto: String) -> void:
	if not inv.id.is_empty():
		var scheda: Dictionary = Schedario.cerca(inv.id)
		if not scheda.is_empty() and not scheda.get("eliminato", false):
			scheda["foto"] = foto
			var salvata: Dictionary = Schedario.salva(scheda)
			if rete.configurata() and not _archivio.is_empty():
				rete.salva_investigatore_archivio(salvata)
	if partita != null and partita.gruppo.has(inv):
		_salva()


func _mostra_creazione(poi: Callable) -> void:
	_chiudi_velo()
	var vista: Control = CreazioneGurpsVista.new(amb) if amb.gurps() else CreazioneVista.new(amb)
	add_child(vista)
	vista.annulla.connect(func(): vista.queue_free(); poi.call())
	vista.finito.connect(func(scheda):
		vista.queue_free()
		if rete.configurata() and not _archivio.is_empty():
			rete.salva_investigatore_archivio(scheda)
		poi.call())


## Gli investigatori del giocatore, a pagine. Con il collegamento sono gli
## stessi su tutti i suoi dispositivi.
func _mostra_investigatori(pagina: int) -> void:
	var colonna: VBoxContainer = _apri_velo("Personaggi")
	_velo.set_meta("investigatori", pagina)
	var tutti: Array = Schedario.elenco()
	if tutti.is_empty():
		colonna.add_child(Stile.a_capo(Stile.etichetta("Non hai ancora creato personaggi. Crea il primo: attributi, vantaggi, svantaggi e abilità, a punti come sul manuale.", 15, Stile.TENUE, 600)))
	var per_pagina: int = 6
	var pagine: int = maxi(1, ceili(float(tutti.size()) / per_pagina))
	pagina = clampi(pagina, 0, pagine - 1)
	for i in range(pagina * per_pagina, mini(tutti.size(), (pagina + 1) * per_pagina)):
		var dati: Dictionary = tutti[i]
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		colonna.add_child(riga)
		var testo: Label = Stile.etichetta(_descrivi_investigatore(dati), 16, Stile.TENUE if dati.get("morto", false) or dati.get("follia_permanente", false) else Stile.TESTO, 300)
		testo.clip_text = true
		testo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga.add_child(testo)
		var vedi: Button = Stile.bottone("Scheda", "normale", Vector2(100, 44))
		vedi.pressed.connect(func(): _mostra_scheda(Investigatore.da_dizionario(dati, amb)))
		riga.add_child(vedi)
		if amb.gurps() and int(dati.get("punti_liberi", 0)) > 0 and not dati.get("morto", false):
			# GURPS: si spendono i punti guadagnati riaprendo la scheda.
			var migliora: Button = Stile.bottone("Spendi %d punti" % int(dati["punti_liberi"]), "primario", Vector2(160, 44))
			migliora.pressed.connect(func():
				_chiudi_velo()
				var vista := CreazioneGurpsVista.new(amb, null, dati)
				add_child(vista)
				vista.annulla.connect(func(): vista.queue_free(); _mostra_investigatori(pagina))
				vista.finito.connect(func(scheda):
					vista.queue_free()
					if rete.configurata() and not _archivio.is_empty():
						rete.salva_investigatore_archivio(scheda)
					_mostra_investigatori(pagina)))
			riga.add_child(migliora)
		var via: Button = Stile.bottone("Elimina", "piatto", Vector2(100, 44))
		var id: String = dati.get("id", "")
		via.pressed.connect(func():
			if via.text == "Conferma":
				var segno: Dictionary = Schedario.elimina(id)
				if rete.configurata() and not _archivio.is_empty():
					rete.salva_investigatore_archivio(segno)
				_mostra_investigatori(pagina)
			else:
				via.text = "Conferma")
		riga.add_child(via)
	var stato: Label = Stile.a_capo(Stile.etichetta("", 14, Stile.TENUE, 600))
	if rete.configurata():
		stato.text = "Gli stessi personaggi su tutti i tuoi dispositivi collegati." if _sincronizzato else "Allineamento con gli altri dispositivi in corso."
	colonna.add_child(stato)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	var nuovo: Button = Stile.bottone("Nuovo personaggio", "primario", Vector2(200, 48))
	nuovo.pressed.connect(func(): _mostra_creazione(func(): _mostra_investigatori(0)))
	tasti.add_child(nuovo)
	if pagine > 1:
		var prima: Button = Stile.bottone("Pagina prima", "piatto", Vector2(130, 48))
		prima.disabled = pagina == 0
		prima.pressed.connect(func(): _mostra_investigatori(pagina - 1))
		tasti.add_child(prima)
		var dopo: Button = Stile.bottone("Pagina dopo", "piatto", Vector2(130, 48))
		dopo.disabled = pagina >= pagine - 1
		dopo.pressed.connect(func(): _mostra_investigatori(pagina + 1))
		tasti.add_child(dopo)
	if rete.configurata():
		var altri: Button = Stile.bottone("Il tuo account", "normale", Vector2(190, 48))
		altri.pressed.connect(_collega_archivio)
		tasti.add_child(altri)
	var chiudi: Button = Stile.bottone("Chiudi", "piatto", Vector2(110, 48))
	chiudi.pressed.connect(_chiudi_velo)
	tasti.add_child(chiudi)
	if not _sincronizzato:
		_sincronizza(true)


func _descrivi_investigatore(dati: Dictionary) -> String:
	var testo: String = "%s, %s, %d anni" % [dati.get("nome", ""), dati.get("professione", ""), int(dati.get("eta", 0))]
	var vissute: int = dati.get("avventure", []).size()
	if dati.get("morto", false):
		testo += ", morto"
	elif dati.get("follia_permanente", false):
		testo += ", ricoverato in manicomio"
	elif dati.get("follia_indefinita", false):
		testo += ", follia indefinita"
	if vissute > 0:
		testo += ", %d %s" % [vissute, "avventura" if vissute == 1 else "avventure"]
	return testo


## Collegare iPad e Mac allo stesso archivio: uno mostra il codice,
## l'altro lo scrive.
func _collega_archivio() -> void:
	await _pannello_collegamento(func(): _mostra_investigatori(0))


const INDIRIZZO_GIOCO := "https://tannoiser2.github.io/Cthulhu/"

## L'indirizzo del gioco, per i link e i QR: quello aperto ora, se sul web.
func _indirizzo_gioco() -> String:
	if OS.has_feature("web"):
		var qui: String = str(JavaScriptBridge.eval("location.origin + location.pathname", true))
		if qui.begins_with("http"):
			return qui
	return INDIRIZZO_GIOCO


## Un nome che si riconosce: "Safari su iPad", "Chrome su Mac".
func _nome_dispositivo() -> String:
	if not OS.has_feature("web"):
		return "App su %s" % OS.get_name()
	var ua: String = str(JavaScriptBridge.eval("navigator.userAgent + ' tocco=' + (navigator.maxTouchPoints || 0)", true))
	var cosa: String = "computer"
	if ua.contains("iPad") or (ua.contains("Macintosh") and not ua.ends_with("tocco=0")):
		cosa = "iPad"
	elif ua.contains("iPhone"):
		cosa = "iPhone"
	elif ua.contains("Android"):
		cosa = "Android"
	elif ua.contains("Macintosh"):
		cosa = "Mac"
	elif ua.contains("Windows"):
		cosa = "PC Windows"
	elif ua.contains("Linux"):
		cosa = "Linux"
	var browser: String = "Browser"
	if ua.contains("Edg/"):
		browser = "Edge"
	elif ua.contains("Firefox") or ua.contains("FxiOS"):
		browser = "Firefox"
	elif ua.contains("CriOS") or ua.contains("Chrome"):
		browser = "Chrome"
	elif ua.contains("Safari"):
		browser = "Safari"
	return "%s su %s" % [browser, cosa]


static func _tempo_fa(quando: int) -> String:
	var secondi: int = int(Time.get_unix_time_from_system()) - quando
	if secondi < 120:
		return "adesso"
	if secondi < 7200:
		return "%d minuti fa" % (secondi / 60)
	if secondi < 172800:
		return "%d ore fa" % (secondi / 3600)
	return "%d giorni fa" % (secondi / 86400)


## Codice grande, QR da inquadrare con la fotocamera e il link in chiaro.
func _mostra_codice(colonna: VBoxContainer, codice: String, link: String, nota: String) -> void:
	var riga := HBoxContainer.new()
	riga.add_theme_constant_override("separation", 20)
	colonna.add_child(riga)
	var qr := CodiceQR.new(link)
	qr.custom_minimum_size = Vector2(190, 190)
	riga.add_child(qr)
	var testo := VBoxContainer.new()
	testo.add_theme_constant_override("separation", 6)
	testo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	riga.add_child(testo)
	var spaziato: String = codice.left(3) + " " + codice.substr(3) if codice.length() == 6 else codice
	testo.add_child(Stile.titolo(spaziato, 44, Stile.ACCENTO, 300))
	testo.add_child(Stile.a_capo(Stile.etichetta(nota, 15, Stile.TESTO, 380)))
	var indirizzo: Label = Stile.etichetta(link, 13, Stile.TENUE, 380)
	indirizzo.clip_text = true
	testo.add_child(indirizzo)


## I tuoi dispositivi: chi e' collegato, chi e' il Custode, e come collegarne
## un altro con un codice corto, un link o il QR.
func _pannello_codici(ritorno: Callable, codice_dato: String = "") -> void:
	var colonna: VBoxContainer = _apri_velo("Collegare con un codice")
	if not rete.configurata():
		colonna.add_child(Stile.a_capo(Stile.etichetta("Il collegamento online non è configurato in questa versione.", 16, Stile.TENUE, 600)))
		_tasto_chiudi(colonna)
		return
	colonna.add_child(Stile.etichetta("Lettura dei dispositivi", 16, Stile.TENUE, 400))
	var questo: Control = _velo
	await rete.segna_dispositivo(_nome_dispositivo())
	var elenco: Array = await rete.dispositivi()
	var ruolo: String = await rete.ruolo_custode()
	if _velo != questo:
		return
	colonna = _apri_velo("Collegare con un codice")
	var stato: String = {"io": "Il Master sei tu: tutti questi dispositivi aprono stanze e usano la biblioteca.",
		"altro": "Il Master è un'altra persona: qui giochi il tuo personaggio.",
		"nessuno": "Nessuno è ancora il Master: puoi diventarlo da Biblioteca (Master)."}.get(ruolo, "Non riesco a sapere chi è il Master.")
	colonna.add_child(Stile.a_capo(Stile.etichetta(stato, 16, Stile.ACCENTO, 640)))
	colonna.add_child(Stile.a_capo(Stile.etichetta("Tutti i dispositivi collegati hanno gli stessi personaggi, la stessa partita in solitaria e lo stesso ruolo.", 15, Stile.TENUE, 640)))
	for i in range(mini(4, elenco.size())):
		var d: Dictionary = elenco[i]
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		colonna.add_child(riga)
		var nome: Label = Stile.etichetta("%s%s" % [d["nome"], "   (questo)" if d["questo"] else ""], 16, Stile.TESTO, 300)
		nome.clip_text = true
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga.add_child(nome)
		riga.add_child(Stile.etichetta(_tempo_fa(d["visto"]), 14, Stile.TENUE, 130))
		if not d["questo"]:
			var chi: String = d["uid"]
			var togli: Button = Stile.bottone("Togli dall'elenco", "piatto", Vector2(170, 40))
			togli.pressed.connect(func():
				togli.disabled = true
				await rete.togli_dispositivo(chi)
				_pannello_codici(ritorno))
			riga.add_child(togli)
	if elenco.size() > 4:
		colonna.add_child(Stile.etichetta("e altri %d" % (elenco.size() - 4), 14, Stile.TENUE, 200))
	# Il codice per un dispositivo nuovo nasce solo quando serve.
	var spazio_codice := VBoxContainer.new()
	colonna.add_child(spazio_codice)
	var nuovo: Button = Stile.bottone("Collega un altro dispositivo", "primario", Vector2(360, 52))
	nuovo.pressed.connect(func():
		nuovo.disabled = true
		var codice: String = await rete.invita_archivio()
		if not is_instance_valid(spazio_codice):
			return
		nuovo.visible = false
		if codice.is_empty():
			spazio_codice.add_child(Stile.a_capo(Stile.etichetta("Non riesco a creare il codice. Hai incollato in Firebase le regole nuove?", 16, Stile.ACCENTO, 600)))
		else:
			_mostra_codice(spazio_codice, codice, "%s?collega=%s" % [_indirizzo_gioco(), codice],
				"Inquadra il QR con la fotocamera dell'altro dispositivo, oppure scrivi il codice lì, in I tuoi dispositivi. Vale %d minuti e una volta sola." % Rete.MINUTI_INVITO))
	spazio_codice.add_child(nuovo)
	var riga_codice := HBoxContainer.new()
	riga_codice.add_theme_constant_override("separation", 8)
	colonna.add_child(riga_codice)
	var campo := LineEdit.new()
	campo.placeholder_text = "Hai un codice? Scrivilo qui"
	campo.max_length = 8
	campo.text = codice_dato
	campo.custom_minimum_size = Vector2(320, 52)
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	campo.add_theme_font_size_override("font_size", 20)
	riga_codice.add_child(campo)
	var collega: Button = Stile.bottone("Collega questo", "normale", Vector2(180, 52))
	riga_codice.add_child(collega)
	var errore: Label = Stile.a_capo(Stile.etichetta("", 15, Stile.ACCENTO, 560))
	colonna.add_child(errore)
	var esegui := func():
		collega.disabled = true
		errore.text = "Collegamento in corso"
		if await rete.collega_archivio(campo.text):
			_archivio = await rete.archivio()
			_sincronizzato = false
			await rete.segna_dispositivo(_nome_dispositivo())
			_sincronizza(false)
			_avvia_postazione()
			_pannello_codici(ritorno)
		elif is_instance_valid(errore):
			errore.text = rete.ultimo_errore
			collega.disabled = false
	collega.pressed.connect(esegui)
	var chiudi: Button = Stile.bottone("Chiudi", "piatto", Vector2(160, 48))
	chiudi.pressed.connect(ritorno)
	colonna.add_child(chiudi)
	if not codice_dato.is_empty():
		esegui.call()


## Il tuo account: una email e una password, le stesse su ogni dispositivo.
## Niente codici: entri e ritrovi investigatori, partita, stanze e ruolo.
func _pannello_collegamento(ritorno: Callable) -> void:
	var colonna: VBoxContainer = _apri_velo("Il tuo account")
	if not rete.configurata():
		colonna.add_child(Stile.a_capo(Stile.etichetta("Il collegamento online non è configurato in questa versione.", 16, Stile.TENUE, 600)))
		_tasto_chiudi(colonna)
		return
	colonna.add_child(Stile.etichetta("Collegamento in corso", 16, Stile.TENUE, 400))
	var questo: Control = _velo
	await rete.accedi()
	var ruolo: String = await rete.ruolo_custode()
	if _velo != questo:
		return
	colonna = _apri_velo("Il tuo account")
	var errore: Label = Stile.a_capo(Stile.etichetta("", 15, Stile.ACCENTO, 600))
	if not rete.email.is_empty():
		colonna.add_child(Stile.a_capo(Stile.etichetta("Sei entrato come %s." % rete.email, 18, Stile.ACCENTO, 620)))
		colonna.add_child(Stile.a_capo(Stile.etichetta("Su qualsiasi dispositivo, Mac, iPad, telefono o un altro browser, entra con la stessa email e la stessa password: ritrovi gli stessi personaggi, la stessa partita in solitaria, le tue stanze e il tuo ruolo.", 15, Stile.TESTO, 620)))
	else:
		colonna.add_child(Stile.a_capo(Stile.etichetta("Crea un account una volta sola, poi su ogni dispositivo entra con la stessa email e password: niente codici, e tutto quello che hai fatto su questo dispositivo passa nell'account.", 15, Stile.TESTO, 620)))
		var posta := LineEdit.new()
		posta.placeholder_text = "Email"
		posta.custom_minimum_size = Vector2(420, 48)
		posta.add_theme_font_size_override("font_size", 18)
		colonna.add_child(posta)
		var parola := LineEdit.new()
		parola.placeholder_text = "Password (almeno 6 caratteri)"
		parola.secret = true
		parola.custom_minimum_size = Vector2(420, 48)
		parola.add_theme_font_size_override("font_size", 18)
		colonna.add_child(parola)
		var tasti_conto := HBoxContainer.new()
		tasti_conto.add_theme_constant_override("separation", 8)
		colonna.add_child(tasti_conto)
		var entra: Button = Stile.bottone("Accedi", "primario", Vector2(200, 50))
		var crea: Button = Stile.bottone("Crea l'account", "normale", Vector2(200, 50))
		var fatto := func(ok: bool):
			if ok:
				_archivio = await rete.archivio()
				_sincronizzato = false
				await rete.segna_dispositivo(_nome_dispositivo())
				_sincronizza(false)
				_avvia_postazione()
				_pannello_collegamento(ritorno)
			elif is_instance_valid(errore):
				errore.text = rete.ultimo_errore
				entra.disabled = false
				crea.disabled = false
		entra.pressed.connect(func():
			entra.disabled = true
			crea.disabled = true
			errore.text = "Accesso in corso"
			fatto.call(await rete.entra_account(posta.text, parola.text)))
		crea.pressed.connect(func():
			entra.disabled = true
			crea.disabled = true
			errore.text = "Creazione in corso"
			fatto.call(await rete.crea_account(posta.text, parola.text)))
		tasti_conto.add_child(entra)
		tasti_conto.add_child(crea)
	colonna.add_child(errore)
	var stato: String = {"io": "Sei il Master: la Biblioteca si apre su ogni dispositivo dove entri con questo account.",
		"altro": "Il Master è un'altra persona: qui giochi il tuo personaggio.",
		"nessuno": "Nessuno è ancora il Master: puoi diventarlo da Biblioteca (Master)."}.get(ruolo, "")
	colonna.add_child(Stile.a_capo(Stile.etichetta(stato, 15, Stile.TENUE, 620)))
	if ruolo == "io":
		var scrip: Button = Stile.bottone("Collega Scriptorium", "primario", Vector2(300, 50))
		scrip.pressed.connect(func(): _pannello_scriptorium(func(): _pannello_collegamento(ritorno)))
		colonna.add_child(scrip)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	if ruolo == "io":
		var ritrova: Button = Stile.bottone("Ritrova personaggi", "normale", Vector2(220, 48))
		ritrova.pressed.connect(func(): _pannello_ritrova(0, ritorno))
		tasti.add_child(ritrova)
	if rete.email.is_empty():
		var codici: Button = Stile.bottone("Usa un codice", "piatto", Vector2(160, 48))
		codici.pressed.connect(func(): _pannello_codici(func(): _pannello_collegamento(ritorno)))
		tasti.add_child(codici)
	else:
		var esci: Button = Stile.bottone("Esci dall'account", "piatto", Vector2(190, 48))
		esci.pressed.connect(func():
			if esci.text == "Conferma: esci":
				rete.esci_account()
				_archivio = ""
				_pannello_collegamento(ritorno)
			else:
				esci.text = "Conferma: esci")
		tasti.add_child(esci)
	var chiudi: Button = Stile.bottone("Chiudi", "piatto", Vector2(120, 48))
	chiudi.pressed.connect(ritorno)
	tasti.add_child(chiudi)


## Il codice da scrivere in Scriptorium perche' i moduli arrivino qui.
func _pannello_scriptorium(ritorno: Callable) -> void:
	var colonna: VBoxContainer = _apri_velo("Collega Scriptorium")
	colonna.add_child(Stile.etichetta("Preparo il codice", 16, Stile.TENUE, 400))
	var questo: Control = _velo
	var codice: String = await rete.invita_archivio()
	if _velo != questo:
		return
	colonna = _apri_velo("Collega Scriptorium")
	if codice.is_empty():
		colonna.add_child(Stile.a_capo(Stile.etichetta("Il codice non arriva. Controlla la connessione e riprova.", 16, Stile.ACCENTO, 600)))
	else:
		colonna.add_child(Stile.titolo(codice.left(3) + " " + codice.substr(3), 48, Stile.ACCENTO, 320))
		colonna.add_child(Stile.a_capo(Stile.etichetta("In Scriptorium premi «Collega i giochi» e scrivi questo codice. Vale %d minuti e una volta sola; poi i moduli arrivano qui con un clic." % Rete.MINUTI_INVITO, 16, Stile.TESTO, 600)))
	var chiudi: Button = Stile.bottone("Indietro", "piatto", Vector2(140, 48))
	chiudi.pressed.connect(ritorno)
	colonna.add_child(chiudi)


## Per il Custode: gli investigatori di tutti gli archivi, anche di
## dispositivi dimenticati. "Prendi" ne mette una copia nel tuo.
func _pannello_ritrova(pagina: int, ritorno: Callable) -> void:
	var colonna: VBoxContainer = _apri_velo("Ritrova personaggi")
	colonna.add_child(Stile.etichetta("Lettura di tutti gli archivi", 16, Stile.TENUE, 400))
	var questo: Control = _velo
	var tutti: Array = await rete.investigatori_di_tutti()
	var miei: Dictionary = {}
	for s in (await rete.investigatori_archivio())["schede"]:
		miei[str(s.get("id", ""))] = true
	if _velo != questo:
		return
	colonna = _apri_velo("Ritrova personaggi")
	if tutti.is_empty():
		colonna.add_child(Stile.a_capo(Stile.etichetta(rete.ultimo_errore if not rete.ultimo_errore.is_empty() else "Nessun personaggio negli archivi.", 15, Stile.TENUE, 600)))
	var per_pagina: int = 6
	var pagine: int = maxi(1, ceili(float(tutti.size()) / per_pagina))
	pagina = clampi(pagina, 0, pagine - 1)
	for i in range(pagina * per_pagina, mini(tutti.size(), (pagina + 1) * per_pagina)):
		var voce: Dictionary = tutti[i]
		var scheda: Dictionary = voce["scheda"]
		var riga := HBoxContainer.new()
		riga.add_theme_constant_override("separation", 8)
		colonna.add_child(riga)
		var origine: String = voce["dispositivi"] if not str(voce["dispositivi"]).is_empty() else "archivio %s" % str(voce["archivio"]).left(6)
		var testo: Label = Stile.etichetta("%s, %s   (%s)" % [scheda.get("nome", ""), scheda.get("professione", ""), origine], 15, Stile.TESTO, 380)
		testo.clip_text = true
		testo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		riga.add_child(testo)
		if miei.has(str(scheda.get("id", ""))):
			riga.add_child(Stile.etichetta("già tuo", 14, Stile.TENUE, 110))
		else:
			var prendi: Button = Stile.bottone("Prendi", "normale", Vector2(110, 42))
			prendi.pressed.connect(func():
				prendi.disabled = true
				var copia: Dictionary = Schedario.salva(scheda)
				await rete.salva_investigatore_archivio(copia)
				prendi.text = "Preso")
			riga.add_child(prendi)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	if pagine > 1:
		var prima: Button = Stile.bottone("Pagina prima", "piatto", Vector2(140, 48))
		prima.disabled = pagina == 0
		prima.pressed.connect(func(): _pannello_ritrova(pagina - 1, ritorno))
		tasti.add_child(prima)
		var dopo: Button = Stile.bottone("Pagina dopo", "piatto", Vector2(140, 48))
		dopo.disabled = pagina >= pagine - 1
		dopo.pressed.connect(func(): _pannello_ritrova(pagina + 1, ritorno))
		tasti.add_child(dopo)
	var indietro: Button = Stile.bottone("Indietro", "piatto", Vector2(120, 48))
	indietro.pressed.connect(func(): _pannello_collegamento(ritorno))
	tasti.add_child(indietro)


## Prima di giocare: chi forma il gruppo? Pregenerati del modulo e
## investigatori creati, da uno a sei.
func _scegli_gruppo(avventura: Dictionary, avvia: Callable, scelti: Array = []) -> void:
	var candidati: Array = []
	# In una campagna vengono prima i veterani dei capitoli precedenti; il
	# pregenerato con lo stesso nome di un veterano non si ripete.
	var id_campagna: String = str(avventura.get("campagna", {}).get("id", ""))
	var veterani: Array = []
	var altri: Array = []
	for s in Schedario.disponibili():
		var memoria: Dictionary = s.get("campagne", {}).get(id_campagna, {}) if not id_campagna.is_empty() else {}
		if not memoria.is_empty():
			veterani.append({"dati": s, "nota": "veterano: " + ", ".join(memoria.get("capitoli", []))})
		else:
			var vissute: int = s.get("avventure", []).size()
			altri.append({"dati": s, "nota": "creato da te" if vissute == 0 else "%d %s" % [vissute, "avventura" if vissute == 1 else "avventure"]})
	var nomi_veterani: Array = veterani.map(func(v): return str(v["dati"].get("nome", "")))
	candidati.append_array(veterani)
	for s in avventura.get("investigatori", []):
		if not nomi_veterani.has(str(s.get("nome", ""))):
			candidati.append({"dati": s, "nota": "pregenerato"})
	candidati.append_array(altri)
	if scelti.is_empty():
		for k in range(veterani.size() if not veterani.is_empty() else mini(2, candidati.size())):
			scelti.append(k)
	var colonna: VBoxContainer = _apri_velo("Chi gioca? %s" % avventura.get("titolo", ""))
	colonna.add_child(Stile.a_capo(Stile.etichetta("Scegli da uno a sei personaggi: quelli pronti del modulo o quelli che hai creato tu.", 15, Stile.TENUE, 600)))
	var griglia := GridContainer.new()
	griglia.columns = 2
	griglia.add_theme_constant_override("h_separation", 8)
	griglia.add_theme_constant_override("v_separation", 6)
	colonna.add_child(griglia)
	for k in range(mini(candidati.size(), 12)):
		var dati: Dictionary = candidati[k]["dati"]
		var dentro: bool = scelti.has(k)
		var b: Button = Stile.bottone_azione(str(dati.get("nome", "")), "%s, %s" % [dati.get("professione", ""), candidati[k]["nota"]], "primario" if dentro else "normale")
		b.custom_minimum_size = Vector2(340, 58)
		var indice: int = k
		b.pressed.connect(func():
			var nuovi: Array = scelti.duplicate()
			if nuovi.has(indice):
				nuovi.erase(indice)
			elif nuovi.size() < 6:
				nuovi.append(indice)
			_scegli_gruppo(avventura, avvia, nuovi))
		griglia.add_child(b)
	# Indagine libera: solo se il modulo ha azioni nascoste.
	var ha_nascoste: bool = avventura.get("azioni", []).any(func(a): return a.get("nascosta", false))
	if ha_nascoste:
		var libera := CheckButton.new()
		libera.text = "Indagine libera: certe azioni non hanno pulsante, scrivile o rifletti (tiro Idea)"
		libera.button_pressed = _indagine_libera
		libera.add_theme_font_size_override("font_size", 15)
		libera.toggled.connect(func(v): _indagine_libera = v)
		colonna.add_child(libera)
	var voce := CheckButton.new()
	voce.text = "Tiri a voce: le azioni con un tiro non hanno pulsante. Scrivi che cosa fai, il Master IA ti dice che tiro serve e l'azione compare"
	voce.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	voce.custom_minimum_size = Vector2(520, 0)
	voce.button_pressed = _tiri_a_voce and ia.pronta()
	voce.disabled = not ia.pronta()
	if voce.disabled:
		voce.text += " (serve il Master IA: Biblioteca, Master IA)"
	voce.add_theme_font_size_override("font_size", 15)
	voce.toggled.connect(func(v): _tiri_a_voce = v)
	colonna.add_child(voce)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	var gioca: Button = Stile.bottone("Gioca con %d" % scelti.size(), "primario", Vector2(180, 52))
	gioca.disabled = scelti.is_empty()
	gioca.pressed.connect(func():
		var dati: Dictionary = avventura.duplicate(true)
		var gruppo: Array = []
		for k in scelti:
			var scelto: Dictionary = candidati[k]["dati"].duplicate(true)
			# Chi e' stato creato porta con se' l'archivio: a fine avventura ci torna.
			if scelto.get("creato", false) and not _archivio.is_empty():
				scelto["archivio"] = _archivio
			gruppo.append(scelto)
		dati["investigatori"] = gruppo
		dati["indagine_libera"] = _indagine_libera and avventura.get("azioni", []).any(func(a): return a.get("nascosta", false))
		dati["tiri_a_voce"] = _tiri_a_voce and ia.pronta()
		_chiudi_velo()
		avvia.call(dati))
	tasti.add_child(gioca)
	var crea: Button = Stile.bottone("Crea un personaggio", "normale", Vector2(220, 52))
	crea.pressed.connect(func(): _mostra_creazione(func(): _scegli_gruppo(avventura, avvia, scelti)))
	tasti.add_child(crea)
	var chiudi: Button = Stile.bottone("Annulla", "piatto", Vector2(120, 52))
	chiudi.pressed.connect(_chiudi_velo)
	tasti.add_child(chiudi)


func _chiudi_velo() -> void:
	if _velo != null:
		remove_child(_velo)
		_velo.queue_free()
		_velo = null


func _apri_velo(titolo: String) -> VBoxContainer:
	_chiudi_velo()
	_velo = Control.new()
	_velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_velo)
	var scuro := ColorRect.new()
	scuro.color = Color(0, 0, 0, 0.72)
	scuro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_velo.add_child(scuro)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_velo.add_child(centro)
	var quadro: PanelContainer = Stile.pannello_deco(Stile.PANNELLO)
	quadro.custom_minimum_size = Vector2(760, 0) if not _telefono else Vector2(get_viewport_rect().size.x - 20, 0)
	centro.add_child(quadro)
	if _telefono:
		# Le finestre pensate per la TV, sul telefono si rimpiccioliscono fino a entrare.
		quadro.resized.connect(func(): _adatta_al_telefono(quadro))
	var colonna := VBoxContainer.new()
	colonna.add_theme_constant_override("separation", 12)
	quadro.add_child(Stile.margine(colonna, 18))
	colonna.add_child(Stile.titolo(titolo, 24, Stile.ACCENTO, 400))
	return colonna


func _adatta_al_telefono(quadro: Control) -> void:
	var vista: Vector2 = get_viewport_rect().size - Vector2(16, 16)
	var f: float = minf(1.0, minf(vista.x / maxf(quadro.size.x, 1.0), vista.y / maxf(quadro.size.y, 1.0)))
	quadro.pivot_offset = quadro.size / 2.0
	quadro.scale = Vector2(f, f)


func _voci_indizi() -> Array:
	var voci: Array = []
	for id in partita.indizi:
		var definizione: Dictionary = partita.avventura.get("indizi", {}).get(id, {})
		var chi: String = partita.indizi[id].get("chi", "")
		voci.append({"titolo": definizione.get("titolo", id), "testo": definizione.get("testo", ""), "nota": "Trovato da %s" % chi if not chi.is_empty() else ""})
	voci.reverse()
	return voci


func _voci_oggetti() -> Array:
	var voci: Array = []
	var inv: Investigatore = _inv()
	for voce in SchedaVista.voci_armi(inv, amb, partita.avventura.get("armi", {})):
		if voce["nome"] == "Disarmato":
			continue
		voci.append({"titolo": voce["nome"], "testo": "%s, danno %s. %s." % [voce["abilita"], voce["danno"], voce["dettagli"]], "nota": "Arma"})
	for voce in SchedaVista.voci_equipaggiamento(inv, amb, partita.avventura.get("armi", {})):
		voci.append({"titolo": voce, "testo": "", "nota": ""})
	for voce in SchedaVista.voci_incantesimi(inv, amb, partita.avventura.get("incantesimi", {})):
		voci.append({"titolo": voce, "testo": "", "nota": "Incantesimo"})
	return voci


func _apri_elenco(titolo: String, voci: Array, pagina: int) -> void:
	var colonna: VBoxContainer = _apri_velo(titolo)
	var quante: int = maxi(1, ceili(float(voci.size()) / VOCI_PER_PAGINA))
	pagina = clampi(pagina, 0, quante - 1)
	if voci.is_empty():
		colonna.add_child(Stile.etichetta("Ancora niente.", 16, Stile.TENUE, 300))
	for i in range(pagina * VOCI_PER_PAGINA, mini(voci.size(), (pagina + 1) * VOCI_PER_PAGINA)):
		var riquadro: PanelContainer = Stile.pannello(Stile.SCURO, Stile.BORDO)
		var dentro := VBoxContainer.new()
		riquadro.add_child(dentro)
		dentro.add_child(Stile.a_capo(Stile.etichetta(voci[i]["titolo"], 17, Stile.TESTO, 600)))
		if not str(voci[i]["testo"]).is_empty():
			dentro.add_child(Stile.a_capo(Stile.etichetta(voci[i]["testo"], 15, Stile.TENUE, 600)))
		if not str(voci[i]["nota"]).is_empty():
			dentro.add_child(Stile.a_capo(Stile.etichetta(voci[i]["nota"], 13, Stile.ACCENTO, 600)))
		colonna.add_child(riquadro)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	if titolo == "Indizi" and partita != null and not _documenti_trovati().is_empty():
		var leggi: Button = Stile.bottone("Documenti (%d)" % _documenti_trovati().size(), "primario", Vector2(160, 48))
		leggi.pressed.connect(func(): _chiudi_velo(); _apri_documento())
		tasti.add_child(leggi)
	if quante > 1:
		var prima: Button = Stile.bottone("Indietro", "piatto", Vector2(120, 48))
		prima.disabled = pagina == 0
		prima.pressed.connect(func(): _apri_elenco(titolo, voci, pagina - 1))
		tasti.add_child(prima)
		var conta: Label = Stile.etichetta("Pagina %d di %d" % [pagina + 1, quante], 13, Stile.TENUE, 140)
		conta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tasti.add_child(conta)
		var dopo: Button = Stile.bottone("Avanti", "piatto", Vector2(120, 48))
		dopo.disabled = pagina >= quante - 1
		dopo.pressed.connect(func(): _apri_elenco(titolo, voci, pagina + 1))
		tasti.add_child(dopo)
	var spazio := Control.new()
	spazio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tasti.add_child(spazio)
	var chiudi: Button = Stile.bottone("Chiudi", "primario", Vector2(140, 48))
	chiudi.pressed.connect(_chiudi_velo)
	tasti.add_child(chiudi)


## Gli incantesimi che si possono lanciare adesso, otto per pagina.
func _apri_magie(voci: Array, pagina: int) -> void:
	const PER_PAGINA := 8
	var colonna: VBoxContainer = _apri_velo("Incantesimi")
	var pagine: int = maxi(1, ceili(float(voci.size()) / PER_PAGINA))
	var griglia := GridContainer.new()
	griglia.columns = 1 if _telefono else 2
	griglia.add_theme_constant_override("h_separation", 8)
	griglia.add_theme_constant_override("v_separation", 8)
	colonna.add_child(griglia)
	for v in voci.slice(pagina * PER_PAGINA, (pagina + 1) * PER_PAGINA):
		var b: Button = Stile.bottone_azione(v["titolo"], v["sotto"], "normale")
		b.custom_minimum_size = Vector2(350, 74)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fai: Callable = v["fai"]
		b.pressed.connect(func():
			_chiudi_velo()
			fai.call())
		griglia.add_child(b)
	var tasti := HBoxContainer.new()
	tasti.add_theme_constant_override("separation", 8)
	colonna.add_child(tasti)
	if pagine > 1:
		var altri: Button = Stile.bottone("Altri incantesimi (%d di %d)" % [pagina + 1, pagine], "piatto", Vector2(260, 48))
		altri.pressed.connect(func(): _apri_magie(voci, (pagina + 1) % pagine))
		tasti.add_child(altri)
	var spazio := Control.new()
	spazio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tasti.add_child(spazio)
	var chiudi: Button = Stile.bottone("Chiudi", "primario", Vector2(140, 48))
	chiudi.pressed.connect(_chiudi_velo)
	tasti.add_child(chiudi)


func _apri_menu() -> void:
	var colonna: VBoxContainer = _apri_velo("Menu")
	var dove: String = "nella stanza %s, online" % stanza if not stanza.is_empty() else "su questo dispositivo"
	colonna.add_child(Stile.a_capo(Stile.etichetta("La partita si salva da sola a ogni mossa, %s." % dove, 15, Stile.TENUE, 280 if _telefono else 500)))
	var versione: String = _versione_gioco()
	if not versione.is_empty():
		colonna.add_child(Stile.a_capo(Stile.etichetta(versione, 13, Stile.TENUE, 280 if _telefono else 500)))
	if not _telefono:
		# Voce narrante: spenta, del dispositivo (gratis) o di Gemini (con la chiave).
		var voce: Button = Stile.bottone(_testo_voce(), "normale", Vector2(400, 52))
		var timbro: Button = Stile.bottone("Timbro: %s" % VoceIA.VOCI.get(_voce_ia.voce, _voce_ia.voce), "piatto", Vector2(400, 44))
		var nota: Label = Stile.a_capo(Stile.etichetta(_nota_voce(), 13, Stile.TENUE, 400))
		timbro.visible = _voce and _voce_tipo == "gemini"
		var scelta_disp: Button = Stile.bottone(_testo_voce_disp(), "piatto", Vector2(400, 44))
		var ritmo: Button = Stile.bottone("Ritmo: %s" % RITMI.get(_ritmo, "normale"), "piatto", Vector2(400, 44))
		scelta_disp.visible = _voce and _voce_tipo == "dispositivo"
		ritmo.visible = scelta_disp.visible
		scelta_disp.pressed.connect(func():
			var voci: Array = _voci_disp()
			if voci.is_empty():
				scelta_disp.text = "Voce del dispositivo: nessuna voce italiana"
				return
			var ids: Array = voci.map(func(v): return v["id"])
			_voce_disp = ids[(ids.find(_voce_scelta()) + 1) % ids.size()]
			scelta_disp.text = _testo_voce_disp()
			_imposta_voce(true)
			_prova_voce_disp())
		ritmo.pressed.connect(func():
			var valori: Array = RITMI.keys()
			_ritmo = valori[(valori.find(_ritmo) + 1) % valori.size()]
			ritmo.text = "Ritmo: %s" % RITMI[_ritmo]
			_imposta_voce(true)
			_prova_voce_disp())
		voce.pressed.connect(func():
			if not _voce:
				_voce_tipo = "dispositivo"
				_imposta_voce(true)
			elif _voce_tipo == "dispositivo" and _chiave_gemini() != "":
				_voce_tipo = "gemini"
				_imposta_voce(true)
			else:
				_imposta_voce(false)
			voce.text = _testo_voce()
			nota.text = _nota_voce()
			timbro.visible = _voce and _voce_tipo == "gemini"
			scelta_disp.visible = _voce and _voce_tipo == "dispositivo"
			scelta_disp.text = _testo_voce_disp()
			ritmo.visible = scelta_disp.visible)
		timbro.pressed.connect(func():
			var nomi: Array = VoceIA.VOCI.keys()
			_voce_ia.voce = nomi[(nomi.find(_voce_ia.voce) + 1) % nomi.size()]
			timbro.text = "Timbro: %s" % VoceIA.VOCI[_voce_ia.voce]
			_imposta_voce(true))
		colonna.add_child(voce)
		colonna.add_child(timbro)
		colonna.add_child(scelta_disp)
		colonna.add_child(ritmo)
		colonna.add_child(nota)
	if _telefono:
		var cambia: Button = Stile.bottone("Cambia personaggio", "normale", Vector2(300, 52))
		cambia.pressed.connect(func():
			var scelte: Dictionary = _scelte_telefono()
			scelte.erase(stanza)
			_salva_scelte_telefono(scelte)
			_scegli_ruolo())
		colonna.add_child(cambia)
	var esci: Button = Stile.bottone("Esci dalla stanza" if _telefono else "Torna al menu iniziale", "normale", Vector2(300 if _telefono else 400, 52))
	esci.pressed.connect(func(): stanza = ""; _mostra_menu())
	colonna.add_child(esci)
	var chiudi: Button = Stile.bottone("Continua a giocare", "primario", Vector2(300 if _telefono else 400, 52))
	chiudi.pressed.connect(_chiudi_velo)
	colonna.add_child(chiudi)


# --- Voce narrante ---------------------------------------------------------

## Le voci del dispositivo (sul web quelle del browser): solo italiane, se ci sono.
## Le voci italiane del dispositivo, le migliori prima (premium, migliorate).
func _voci_disp() -> Array:
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false) or DisplayServer.get_name() == "headless":
		return []
	var voci: Array = DisplayServer.tts_get_voices().filter(func(v): return str(v.get("language", "")).to_lower().begins_with("it"))
	var punti := func(v: Dictionary) -> int:
		var n: String = str(v.get("name", "")).to_lower()
		# Le voci premium e migliorate sono sul dispositivo; quelle "Google" di
		# Chrome passano dalla rete e spesso tacciono: in fondo.
		if n.contains("google") or n.contains("online"):
			return -1
		return 2 if n.contains("premium") else (1 if (n.contains("enhanced") or n.contains("migliorat") or n.contains("natural")) else 0)
	voci.sort_custom(func(a, b): return punti.call(a) > punti.call(b))
	return voci


## La voce scelta, se c'e' ancora; altrimenti la migliore disponibile.
func _voce_scelta() -> String:
	var voci: Array = _voci_disp()
	for v in voci:
		if str(v["id"]) == _voce_disp:
			return _voce_disp
	return str(voci[0]["id"]) if not voci.is_empty() else ""


func _testo_voce_disp() -> String:
	var id: String = _voce_scelta()
	for v in _voci_disp():
		if str(v["id"]) == id:
			return "Voce del dispositivo: %s" % str(v.get("name", id))
	return "Voce del dispositivo: tocca per scegliere"


func _prova_voce_disp() -> void:
	_zittisci()
	_ultimo_letto = ""
	_parla_dispositivo("Buonasera. Questa è la voce che vi racconterà la storia.")


func _voci_italiane() -> PackedStringArray:
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false) or DisplayServer.get_name() == "headless":
		return PackedStringArray()
	return DisplayServer.tts_get_voices_for_language("it")


func _carica_voce() -> void:
	var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(VOCE_FILE)) if FileAccess.file_exists(VOCE_FILE) else null
	if typeof(letto) != TYPE_DICTIONARY:
		return
	_voce = bool(letto.get("accesa", false))
	_voce_tipo = str(letto.get("tipo", "dispositivo"))
	_voce_disp = str(letto.get("dispositivo", ""))
	_ritmo = float(letto.get("ritmo", 0.95)) if RITMI.has(float(letto.get("ritmo", 0.95))) else 0.95
	if _voce_ia != null and VoceIA.VOCI.has(str(letto.get("timbro", ""))):
		_voce_ia.voce = str(letto["timbro"])


func _imposta_voce(accesa: bool) -> void:
	_voce = accesa
	var f := FileAccess.open(VOCE_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"accesa": accesa, "tipo": _voce_tipo, "timbro": _voce_ia.voce if _voce_ia != null else "", "dispositivo": _voce_disp, "ritmo": _ritmo}))
	_ultimo_letto = ""
	_zittisci()
	if accesa:
		_leggi_ad_alta_voce()


## La chiave Gemini del Custode IA, se e' quello il servizio scelto.
## La versione pubblicata (scritta dalla pubblicazione su Pages), per capire se il browser e' aggiornato.
func _versione_gioco() -> String:
	if not FileAccess.file_exists("res://versione.json"):
		return ""
	var dati: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://versione.json"))
	if typeof(dati) != TYPE_DICTIONARY:
		return ""
	return "Versione %s del %s" % [str(dati.get("commit", "")), str(dati.get("data", ""))]


func _chiave_gemini() -> String:
	return ia.chiave.strip_edges() if ia != null and ia.servizio == "gemini" else ""


func _testo_voce() -> String:
	if not _voce:
		return "Voce narrante: spenta"
	return "Voce narrante: Gemini" if _voce_tipo == "gemini" else "Voce narrante: del dispositivo"


func _nota_voce() -> String:
	if _voce and _voce_tipo == "gemini":
		var nota: String = "Usa la tua chiave Gemini: gratis entro il limite giornaliero, poi legge la voce del dispositivo. Ogni pagina si genera una volta sola e resta su questo dispositivo. Con il piano gratuito Google può usare i testi per migliorare i suoi servizi."
		return nota + "\n" + _voce_ia.stato()
	if _voce and _voci_italiane().is_empty():
		return "Questo dispositivo non ha una voce italiana: legge con quella che trova."
	if _voce and _voce_tipo == "dispositivo":
		return "Le voci italiane migliorate o premium suonano molto più naturali. Su Mac e iPad si scaricano da Impostazioni, Accessibilità, Contenuti letti ad alta voce, Voci, Italiano; poi ricarica la pagina e sceglile qui sopra."
	if _voce and _chiave_gemini().is_empty():
		return "Per la voce di Gemini scegli Google Gemini come Master IA e scrivi la chiave."
	return ""


func _zittisci() -> void:
	# Anche a voce appena spenta: la voce del dispositivo va fermata comunque.
	if DisplayServer.get_name() != "headless" and ProjectSettings.get_setting("audio/general/text_to_speech", false):
		DisplayServer.tts_stop()
	if _lettore != null:
		_lettore.stop()


## Legge la pagina del racconto che si vede, una volta sola. Sul telefono
## no: la voce e' della TV.
func _leggi_ad_alta_voce() -> void:
	if not _voce or _telefono or _testo == null or DisplayServer.get_name() == "headless":
		return
	var testo: String = _testo_narrato(_testo.text)
	if testo.is_empty() or testo == _ultimo_letto:
		return
	_ultimo_letto = testo
	_zittisci()
	if _voce_tipo == "gemini" and not _chiave_gemini().is_empty():
		_voce_ia.chiave = _chiave_gemini()
		# A pezzi: il primo e' corto, cosi' la voce parte subito; mentre uno
		# suona, il successivo si sta gia' preparando.
		var pezzi: PackedStringArray = VoceIA.pezzi(testo)
		for i in pezzi.size():
			if i + 1 < pezzi.size():
				_voce_ia.prepara(pezzi[i + 1])
			var suono: AudioStreamWAV = await _voce_ia.parla(pezzi[i])
			# Nel frattempo la pagina puo' essere cambiata: si legge solo l'ultima.
			if _ultimo_letto != testo or not _voce:
				return
			if suono == null:
				# Gemini non risponde: il resto lo legge la voce del dispositivo.
				_parla_dispositivo(" ".join(pezzi.slice(i)))
				return
			_lettore.stream = suono
			_lettore.play()
			await _lettore.finished
			if _ultimo_letto != testo or not _voce:
				return
		return
	_parla_dispositivo(testo)


func _parla_dispositivo(testo: String) -> void:
	var voce: String = _voce_scelta()
	if voce.is_empty():
		var tutte: Array = DisplayServer.tts_get_voices()
		if tutte.is_empty():
			return
		voce = tutte[0].get("id", "")
	DisplayServer.tts_stop()
	# Chrome perde la frase se la si chiede subito dopo averlo zittito, e
	# tronca quelle lunghe: si aspetta un attimo e si legge frase per frase.
	var mio: String = _ultimo_letto
	await get_tree().create_timer(0.25).timeout
	if mio != _ultimo_letto:
		return
	for frase in VoceIA.pezzi_brevi(testo):
		DisplayServer.tts_speak(frase, voce, 100, 1.0, _ritmo)


## Solo il racconto: niente tiri, danni, spostamenti, azioni scelte, nuovi
## personaggi, indizi e documenti trovati (le righe tecniche della pagina).
static func _testo_narrato(pagina: String) -> String:
	var tecniche := RegEx.create_from_string("\\[font_size=15\\].*?\\[/font_size\\]|\\[i\\]\\[color=#5a6b7c\\].*?\\[/color\\]\\[/i\\]")
	var marcatori := RegEx.create_from_string("\\[[^\\]]*\\]")
	var righe: PackedStringArray = []
	for riga in pagina.split("\n"):
		if riga.contains("]TROVATO["):
			break
		var pulita: String = marcatori.sub(tecniche.sub(riga.replace("[lb]", "\u0001"), "", true), "", true).replace("\u0001", "[").strip_edges()
		if not pulita.is_empty():
			righe.append(pulita)
	return "\n".join(righe)


# --- Schermate di prova ---------------------------------------------------

## Gioca una sequenza fissa e salva immagini della schermata, per controllare
## l'impaginazione a varie risoluzioni:
##   godot --path . --resolution 1180x820 -- --schermate=/cartella
func _schermate_di_prova(cartella: String) -> void:
	DirAccess.make_dir_recursive_absolute(cartella)
	await _scatta(cartella, "01_menu")
	var percorsi: Array = _avventure_disponibili()
	_nuova_partita(percorsi[0], 7)
	await _scatta(cartella, "02_inizio")
	var passi: Array = ["governa_barca", ">ingresso", "esamina_impronte", ">corridoio", "accendi_luce", ">studio", "guarda_tavolo", "apri_scrittoio"]
	for passo in passi:
		if passo.begins_with(">"):
			_vai(passo.trim_prefix(">"))
		else:
			_gioca(func(): partita.esegui(passo, _inv()))
		if not partita.in_sospeso.is_empty():
			await _scatta(cartella, "03_tiro_fallito_%s" % passo)
			_gioca(func(): partita.accetta_sospeso())
	await _scatta(cartella, "04_esterno" if partita.luogo(partita.luogo_di(_inv())).get("zona", "") == "esterno" else "04_studio")
	_apri_elenco("Indizi", _voci_indizi(), 0)
	await _scatta(cartella, "05_indizi")
	_chiudi_velo()
	attivo = partita.gruppo.size() - 1
	_aggiorna()
	await _scatta(cartella, "06_secondo_investigatore")
	_vai("corridoio")
	_vai("ingresso")
	await _scatta(cartella, "07_isola")
	partita.indizi["punti_deboli"] = {"chi": "", "minuti": 0}
	partita.fatti["attacco"] = true
	_gioca(func(): partita.avanza_tempo(1, _inv()))
	await _scatta(cartella, "08_scontro")
	for giro in range(3):
		if scontro == null:
			break
		var opzioni: Array = scontro.opzioni()
		_combatti(opzioni[0])
	await _scatta(cartella, "09_scontro_avanti")
	get_tree().quit()


## Entra in una stanza del finto Firebase e salva due schermate:
##   godot --path . -- --rete=http://127.0.0.1:9099 --stanza=CODICE --schermate=/cartella
func _schermate_stanza(cartella: String, codice: String) -> void:
	DirAccess.make_dir_recursive_absolute(cartella)
	await rete.diventa_custode()
	_apri_custode()
	for i in range(40):
		await get_tree().process_frame
	await _scatta(cartella, "09b_custode")
	await rete.segna_dispositivo("Safari su iPad")
	_pannello_collegamento(_chiudi_velo)
	for i in range(60):
		await get_tree().process_frame
	await _scatta(cartella, "09_account")
	_pannello_codici(_chiudi_velo)
	for i in range(60):
		await get_tree().process_frame
	for b in _velo.find_children("*", "Button", true, false):
		if b.text == "Collega un altro dispositivo":
			b.pressed.emit()
	for i in range(60):
		await get_tree().process_frame
	await _scatta(cartella, "09a_dispositivi")
	_esito_stanza("K7MPQ2XD", "")
	await _scatta(cartella, "09c_codice")
	_apri_ingresso("")
	await _scatta(cartella, "10_ingresso")
	await _entra_in_stanza(codice, "Stefano")
	await _scatta(cartella, "11_stanza")
	_gioca(func(): partita.esegui("relitto_individuare", _inv()))
	for i in range(30):
		await get_tree().process_frame
	await _scatta(cartella, "12_stanza_dopo_una_mossa")
	# Un altro giocatore muove da un altro dispositivo e poi parla al Custode IA.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Rete.RICORDO))
	var altro := Rete.new(rete.configurazione)
	add_child(altro)
	await altro.entra(codice, "Bruno")
	var copia: Partita = Partita.da_dizionario(partita.in_dizionario(), partita.avventura, amb)
	copia.esegui("relitto_individuare", copia.gruppo[mini(1, copia.gruppo.size() - 1)])
	await altro.scrivi_stato(codice, _versione_stanza + 1, {"partita": copia.in_dizionario(), "pagine": pagine + ["[b]Mercante di Antichità[/b] fruga tra i rottami."]})
	await altro.in_coda(codice, "Bruno", "frugo tra le reti")
	for i in range(300):
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	await _scatta(cartella, "13_mossa_di_un_altro")
	await rete.aggiorna_modulo_stanza(codice, partita.avventura, _mappe_remote, _documenti_remoti)
	await get_tree().create_timer(12.0).timeout
	await _scatta(cartella, "14_modulo_aggiornato")
	get_tree().quit()


## Biblioteca, editor e IA contro il finto Firebase (che fa anche da finto Ollama):
##   godot --path . -- --rete=URL --biblioteca=/percorso/modulo.zip --schermate=/cartella
func _schermate_biblioteca(cartella: String, percorso_zip: String, base: String) -> void:
	DirAccess.make_dir_recursive_absolute(cartella)
	await rete.diventa_custode()
	# Piu' zip separati da virgole riempiono la biblioteca; il primo va nell'editor.
	var zip_tutti: PackedStringArray = percorso_zip.split(",", false)
	var byte: PackedByteArray = FileAccess.get_file_as_bytes(zip_tutti[0])
	var faro: Pacchetto = Pacchetto.leggi(byte)
	await rete.salva_modulo(byte, faro.scheda())
	for altro in zip_tutti.slice(1):
		var byte_altro: PackedByteArray = FileAccess.get_file_as_bytes(altro)
		await rete.salva_modulo(byte_altro, Pacchetto.leggi(byte_altro).scheda())
	var cantina: Pacchetto = Pacchetto.da_avventura(_leggi_json("res://prove/dati/avventura_di_prova.json"), {}, {"id": "la_cantina", "titolo": "La cantina", "descrizione": "Una piccola avventura di prova, scritta per provare il motore.", "giocatori": "1-2", "durata": "15 minuti"})
	var zip_cantina: PackedByteArray = cantina.scrivi()
	await rete.salva_modulo(zip_cantina, Pacchetto.leggi(zip_cantina).scheda())
	_mostra_biblioteca()
	for i in range(60):
		await get_tree().process_frame
	await _scatta(cartella, "20_biblioteca")
	if zip_tutti.size() > 1:
		# Con una campagna tra i moduli, anche la vista dei suoi capitoli.
		for vista in get_children().filter(func(n): return n is BibliotecaVista):
			var campagne: Array = BibliotecaVista.voci(vista._schede).filter(func(v): return v.has("capitoli"))
			if not campagne.is_empty():
				vista.apri_campagna(str(campagne[0]["id"]))
				for i in range(20):
					await get_tree().process_frame
				await _scatta(cartella, "20b_campagna")
		get_tree().quit()
		return
	_mostra_editor(faro)
	var editor: EditorAvventura = get_children().filter(func(n): return n is EditorAvventura)[0]
	await _scatta(cartella, "21_editor_panoramica")
	for passo in [["luoghi", "studio", "22_editor_luogo"], ["indizi", "spine_sul_corpo", "23_editor_indizio"], ["azioni", "esamina_corpo", "24_editor_azione"], ["collegamenti", "", "25_editor_collegamenti"], ["immagini", "immagini/mappa_isola.png", "26_editor_immagini"], ["controllo", "", "27_editor_controllo"]]:
		editor._sezione = passo[0]
		editor._scelto = passo[1]
		editor._disegna()
		await _scatta(cartella, passo[2])
	_mostra_biblioteca()
	ia.url = base
	_pannello_ia("")
	await _scatta(cartella, "28_ia")
	ia.servizio = "gemini"
	ia.chiave = "finta"
	ia.modello = "gemini-finto-flash"
	_pannello_ia("")
	await _scatta(cartella, "28b_ia_gemini")
	_chiudi_velo()
	ia.postazione = true
	ia.servi(rete)
	await _crea_stanza(faro.avventura, faro.mappe_base64(), [], faro.documenti_base64())
	var codice: String = _mie_stanze().back()["codice"]
	await _entra_in_stanza(codice, "Master")
	_libero.text = "telefono alla guardia costiera"
	await _testo_libero()
	await _scatta(cartella, "29_testo_libero")
	_libero.text = "guardo bene il fondo della barca"
	await _testo_libero()
	await _scatta(cartella, "30_testo_libero_prova")
	_pannello_ia("")
	await _scatta(cartella, "30b_ia")
	_pannello_consumo()
	await _scatta(cartella, "30c_consumo")
	_chiudi_velo()
	_gioca(func(): partita.applica([{"documento": "senza_luce_2"}], _inv()))
	await _scatta(cartella, "31_documento")
	_mostra_biblioteca()
	_gioca_modulo(faro)
	await get_tree().create_timer(2.0).timeout
	await _scatta(cartella, "32_aggiorna_stanza")
	get_tree().quit()


## Nebbia sulla mappa della villa, ripresa con riassunto, fase di sviluppo,
## investigatori condivisi:
##   godot --path . -- --rete=http://127.0.0.1:9099 --sviluppo=casa.zip --schermate=/cartella
func _schermate_sviluppo(cartella: String, percorso_zip: String) -> void:
	DirAccess.make_dir_recursive_absolute(cartella)
	await rete.diventa_custode()
	var casa: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes(percorso_zip))
	_mostra_editor(casa)
	var editor: EditorAvventura = get_children().filter(func(n): return n is EditorAvventura)[0]
	editor._sezione = "mappe"
	editor._scelto = "villa"
	editor._disegna()
	await _scatta(cartella, "60_editor_nebbia")
	editor._zona = "nascondiglio"
	editor._disegna()
	await _scatta(cartella, "61_editor_zona")
	# Un investigatore creato, con la sua connessione chiave.
	var c := Creazione.new(amb, Dadi.new(11))
	c.tira_caratteristiche()
	c.imposta_eta(31)
	c.scegli_professione("Giornalista")
	c.nome = "Vera Lindqvist"
	c.assegna("Biblioteconomia", 50, false)
	c.assegna("Fotografia", 40, false)
	c.assegna("Psicologia", 30, false)
	c.assegna("Valore di Credito", 20, false)
	c.trascorsi = {"persone": "Il fratello Nils, marinaio", "ideologia": "La verità va stampata", "luoghi": "La redazione del Globe", "chiave": "persone"}
	var vera: Dictionary = Schedario.salva(c.scheda())
	_archivio = await rete.archivio()
	await Archivio.sincronizza(rete, SALVATAGGIO)
	var dati: Dictionary = casa.avventura.duplicate(true)
	vera["archivio"] = _archivio
	dati["investigatori"] = [vera, casa.avventura["investigatori"][0]]
	await _crea_stanza(dati, casa.mappe_base64(), [], casa.documenti_base64())
	var codice: String = _mie_stanze().back()["codice"]
	_chiudi_velo()
	await _entra_in_stanza(codice, "Stefano")
	_chiudi_velo()
	for inv in partita.gruppo:
		partita.posizioni[inv.nome] = "corridoio"
	partita.visitati["corridoio"] = true
	_gioca(func(): partita.applica([{"testo": "La porta si chiude alle vostre spalle. Dalla cantina sale un odore di terra bagnata."}, {"indizio": partita.avventura["indizi"].keys()[3]}]))
	partita.gruppo[0].pf = partita.gruppo[0].pf_max - 4
	_aggiorna()
	await _scatta(cartella, "62_villa_nebbia")
	for inv in partita.gruppo:
		partita.posizioni[inv.nome] = "cantina"
	partita.visitati["cantina"] = true
	_aggiorna()
	for i in range(80):
		await get_tree().process_frame
	await _scatta(cartella, "63_cantina_scoperta")
	# Si riprende la partita: prima "la volta scorsa".
	await _salva_in_stanza()
	await _entra_in_stanza(codice, "Stefano")
	await _scatta(cartella, "64_riassunto")
	_chiudi_velo()
	partita.gruppo[0].spunte = {"Biblioteconomia": true, "Psicologia": true, "Fotografia": true, "Ascoltare": true}
	partita.fatti["corbitt_distrutto"] = true
	_gioca(func(): partita.applica([{"finale": "casa_liberata"}]))
	attivo = 0
	_aggiorna()
	await _scatta(cartella, "65_sviluppo")
	indice_pagina = pagine.size() - 1
	_riga = 999
	_mostra_pagina()
	await _scatta(cartella, "65b_sviluppo_testo")
	_gioca(func(): partita.sostieni(partita.gruppo[0], "persone"))
	await _scatta(cartella, "66_conforto")
	_fine_partita()
	_mostra_investigatori(0)
	for i in range(30):
		await get_tree().process_frame
	await _scatta(cartella, "67_investigatori")
	await _collega_archivio()
	await _scatta(cartella, "68_altri_dispositivi")
	_apri_ingresso("")
	for i in range(30):
		await get_tree().process_frame
	await _scatta(cartella, "69_partite_online")
	get_tree().quit()


## Il primo capitolo dell'Orient Express, a salti nel calendario.
func _schermate_londra(cartella: String, percorso_zip: String) -> void:
	DirAccess.make_dir_recursive_absolute(cartella)
	await rete.diventa_custode()
	var oe: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes(percorso_zip))
	await _crea_stanza(oe.avventura, oe.mappe_base64(), [], oe.documenti_base64())
	var codice: String = _mie_stanze().back()["codice"]
	_chiudi_velo()
	await _entra_in_stanza(codice, "Stefano")
	partita.indagine_libera = true
	_scegli_gruppo(oe.avventura, func(_d): pass)
	await _scatta(cartella, "69b_scelta_indagine")
	_chiudi_velo()
	_aggiorna()
	await _scatta(cartella, "70_londra_inizio")
	_gioca(func(): partita.esegui("parla_smith", _inv()))
	await _scatta(cartella, "71_londra_documento")
	_chiudi_visore()
	_gioca(func(): partita.esegui("vai_conferenza", _inv()))
	await _scatta(cartella, "72_conferenza")
	_gioca(func(): partita.esegui("aspetta_sabato", _inv()))
	_chiudi_visore()
	await _scatta(cartella, "73_sabato")
	_gioca(func(): partita.esegui("aspetta_sera", _inv()))
	_chiudi_visore()
	for inv in partita.gruppo:
		partita.posizioni[inv.nome] = "cheapside"
	partita.visitati["cheapside"] = true
	_gioca(func(): partita.applica([{"testo": partita.luogo("cheapside")["descrizione"]}]))
	await _scatta(cartella, "74_cheapside")
	_gioca(func(): partita.applica([{"rifletti": true}], _inv()))
	await _scatta(cartella, "74b_rifletti")
	_alterna_scheda()
	await _scatta(cartella, "74c_scheda_aperta")
	_alterna_scheda()
	_alterna_mappa()
	await _scatta(cartella, "74d_mappa_grande")
	_alterna_mappa()
	_gioca(func(): partita.esegui("ascolta_smith", _inv()))
	await _scatta(cartella, "75_appunti_beddows")
	_chiudi_visore()
	# Una foto per il primo investigatore, il ritratto del modulo per il secondo.
	var prova := Image.create(400, 500, false, Image.FORMAT_RGB8)
	prova.fill(Color("6b4f3a"))
	prova.fill_rect(Rect2i(120, 90, 160, 200), Color("d8b48c"))
	prova.fill_rect(Rect2i(80, 320, 240, 180), Color("2c3a4a"))
	partita.gruppo[0].foto = Volto.prepara_foto(prova.save_png_to_buffer())
	partita.gruppo[1].ritratto = "immagini/png/beddows.jpg"
	_aggiorna()
	await _scatta(cartella, "76_volti")
	_mostra_personaggi(0)
	await _scatta(cartella, "77_personaggi")
	_mostra_personaggio(partita.personaggi()[0], 0)
	await _scatta(cartella, "77b_personaggio")
	_mostra_scheda(partita.gruppo[0])
	await _scatta(cartella, "78_scheda")
	_chiudi_velo()
	# Una pagina che prima lasciava una riga sola nella successiva.
	_gioca(func(): partita.esegui("beddows_attacco", _inv()))
	indice_pagina = pagine.size() - 1
	_riga = 0
	_mostra_pagina()
	await _scatta(cartella, "79_pagina")
	get_tree().quit()


## Un giro di un modulo nuovo: la pagina iniziale, poi un luogo per ogni
## mappa, con la mappa ingrandita.
##   godot --path . -- --rete=URL --giro=modulo.zip --schermate=/cartella
## Il telefono di un giocatore in una stanza: le cinque linguette, un'azione.
##   godot --path . --resolution 450x900 -- --rete=URL --telefono=/percorso/modulo.zip --schermate=/cartella
func _schermate_telefono(cartella: String, percorso_zip: String) -> void:
	DirAccess.make_dir_recursive_absolute(cartella)
	await rete.diventa_custode()
	var p: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes(percorso_zip))
	await _crea_stanza(p.avventura, p.mappe_base64(), [], p.documenti_base64())
	var codice: String = _mie_stanze().back()["codice"]
	_chiudi_velo()
	_salva_scelte_telefono({})
	await _ingresso_telefono(codice)
	for i in range(30):
		await get_tree().process_frame
	await _scatta(cartella, "60_chi_sei")
	_diventa_telefono(partita.gruppo[0].nome)
	for i in range(30):
		await get_tree().process_frame
	for voce in VistaTelefono.LINGUETTE:
		_vista_tel.mostra(voce[0])
		for i in range(20):
			await get_tree().process_frame
		await _scatta(cartella, "61_%s" % voce[0])
	# Un'azione dal telefono: il racconto si apre da solo.
	_vista_tel.mostra("azioni")
	var azioni: Array = partita.azioni_visibili(_inv())
	if not azioni.is_empty():
		var id_azione: String = azioni[0]["id"]
		_gioca(func(): partita.esegui(id_azione, _inv()))
		for i in range(20):
			await get_tree().process_frame
		await _scatta(cartella, "62_dopo_azione")
	_vista_tel.mostra("scoperte")
	_vista_tel._sezione = "persone"
	_vista_tel.aggiorna()
	await _scatta(cartella, "63_persone")
	# Il lancio dei dadi: in attesa, poi fermo sul risultato.
	var lancio := LancioDadi.new("Ricerca", "Cercare negli schedari", 1, 3 if Prove.gurps() else 0)
	add_child(lancio)
	for i in range(5):
		await get_tree().process_frame
	await _scatta(cartella, "64_dadi")
	if Prove.gurps():
		lancio.lancia_d6([4, 2, 5], "Riuscito (11 su 13)", true)
	else:
		lancio.lancia(7, [3], "Riuscita difficile (37 su 50)", true)
	await get_tree().create_timer(LancioDadi.DURATA + 0.6).timeout
	await _scatta(cartella, "65_dadi_esito")
	lancio.queue_free()
	# Un tiro vero: si va dove c'e' un'azione con prova e la si tocca.
	for id_luogo in partita.avventura.get("luoghi", {}).keys():
		partita.muovi(_inv(), id_luogo)
		if partita.azioni_visibili(_inv()).any(func(a): return a.has("prova")):
			break
	_aggiorna()
	_vista_tel.mostra("azioni")
	for i in range(10):
		await get_tree().process_frame
	await _scatta(cartella, "66_azioni_con_tiro")
	var bottoni: Array = _griglia.get_children()
	var quale: int = 0
	for a in partita.azioni_visibili(_inv()):
		if a.has("prova"):
			break
		quale += 1
	if quale < bottoni.size():
		bottoni[quale].pressed.emit()
		for i in range(5):
			await get_tree().process_frame
		for figlio in get_children():
			if figlio is LancioDadi:
				figlio._chiesto = true
				figlio.tira.emit()
		await get_tree().create_timer(LancioDadi.DURATA + 0.6).timeout
		await _scatta(cartella, "67_tiro_vero")
	for figlio in get_children():
		if figlio is LancioDadi:
			figlio.queue_free()
	# Un tiro nascosto: sul telefono l'impressione, nel Taccuino "Solo tu".
	for figlio in get_children():
		if figlio is LancioDadi:
			figlio.queue_free()
	partita.in_sospeso = {}
	for az in partita.avventura.get("azioni", []):
		if az.has("prova") and az.has("luogo") and partita.tiro_nascosto(az, partita.migliore_abilita(_inv(), az["prova"].get("abilita", []))):
			for membro in partita.gruppo:
				partita.posizioni[membro.nome] = str(az["luogo"])
			partita.sincronizza()
			var id_az: String = az["id"]
			_gioca(func(): partita.esegui(id_az, _inv()))
			_vista_tel.mostra("racconto")
			for i in range(5):
				await get_tree().process_frame
			await _scatta(cartella, "70_nascosto")
			_vista_tel.mostra("scoperte")
			_vista_tel._sezione = "impressioni"
			_vista_tel.aggiorna()
			for i in range(5):
				await get_tree().process_frame
			await _scatta(cartella, "71_solo_tu")
			break
	# I documenti trovati: nel Taccuino, e si aprono.
	for id_doc in partita.avventura.get("documenti", {}):
		partita.applica([{"documento": id_doc}], _inv())
	_vista_tel.mostra("scoperte")
	_vista_tel._sezione = "documenti"
	_vista_tel.aggiorna()
	for i in range(5):
		await get_tree().process_frame
	await _scatta(cartella, "72_carte")
	_apri_documento()
	for i in range(5):
		await get_tree().process_frame
	await _scatta(cartella, "73_documento")
	_chiudi_visore()
	_apri_menu()
	for i in range(5):
		await get_tree().process_frame
	await _scatta(cartella, "68_menu")
	stanza = ""
	_mostra_menu()
	for i in range(10):
		await get_tree().process_frame
	await _scatta(cartella, "69_uscita")
	get_tree().quit()


func _schermate_giro(cartella: String, percorso_zip: String) -> void:
	DirAccess.make_dir_recursive_absolute(cartella)
	await rete.diventa_custode()
	var p: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes(percorso_zip))
	await _crea_stanza(p.avventura, p.mappe_base64(), [], p.documenti_base64())
	var codice: String = _mie_stanze().back()["codice"]
	_chiudi_velo()
	await _entra_in_stanza(codice, "Stefano")
	_chiudi_velo()
	_aggiorna()
	await _scatta(cartella, "90_inizio")
	# Il gruppo si divide: il primo va da solo altrove, poi tocca agli altri.
	if partita.gruppo.size() > 1:
		gruppo_unito = false
		attivo = 0
		var uscite: Array = partita.uscite(_inv())
		if not uscite.is_empty():
			_vai(uscite[0]["verso"])
			_chiudi_visore()
			await _scatta(cartella, "90b_diviso")
			attivo = 0
			_aggiorna()
			await _scatta(cartella, "90c_aspetta")
		gruppo_unito = true
	var n: int = 91
	var viste: Dictionary = {}
	for id_luogo in p.avventura["luoghi"]:
		var mappe: Dictionary = p.avventura["luoghi"][id_luogo].get("mappa", {})
		if mappe.is_empty() or viste.has(mappe.keys()[0]):
			continue
		viste[mappe.keys()[0]] = true
		for inv in partita.gruppo:
			partita.posizioni[inv.nome] = id_luogo
		partita.visitati[id_luogo] = true
		_gioca(func(): partita.applica([{"testo": partita.luogo(id_luogo)["descrizione"]}]))
		_chiudi_visore()
		await _scatta(cartella, "%d_%s" % [n, id_luogo])
		_alterna_mappa()
		await _scatta(cartella, "%d_%s_mappa" % [n, id_luogo])
		_alterna_mappa()
		n += 1
	get_tree().quit()


## Ritratti nei colloqui, illustrazione al primo avvistamento e volti nello
## scontro, con Lettere Scarlatte o Tra gli Alberi Secolari:
##   godot --path . -- --rete=URL --volti=modulo.zip --schermate=/cartella
func _schermate_volti(cartella: String, percorso_zip: String) -> void:
	DirAccess.make_dir_recursive_absolute(cartella)
	await rete.diventa_custode()
	var p: Pacchetto = Pacchetto.leggi(FileAccess.get_file_as_bytes(percorso_zip))
	await _crea_stanza(p.avventura, p.mappe_base64(), [], p.documenti_base64())
	var codice: String = _mie_stanze().back()["codice"]
	_chiudi_velo()
	await _entra_in_stanza(codice, "Stefano")
	_chiudi_velo()
	_aggiorna()
	# Il primo colloquio del modulo con un personaggio che ha il ritratto,
	# e il primo scontro con una creatura che ce l'ha.
	var parla: Dictionary = {}
	for a in p.avventura.get("azioni", []):
		var png_con: Dictionary = p.avventura.get("png", {}).get(str(a.get("con", "")), {})
		if not png_con.get("ritratto", "").is_empty():
			parla = a
			break
	var scontro_id: String = ""
	for id_s in p.avventura.get("scontri", {}):
		for voce in p.avventura["scontri"][id_s].get("creature", []):
			if not str(p.avventura.get("creature", {}).get(voce.get("tipo", ""), {}).get("ritratto", "")).is_empty() and scontro_id.is_empty():
				scontro_id = id_s
	if scontro_id.is_empty() and not p.avventura.get("scontri", {}).is_empty():
		scontro_id = p.avventura["scontri"].keys()[0]
	if not parla.is_empty():
		_interlocutore = str(parla["con"])
		_con_azione = true
		_gioca(func(): partita.applica([{"incontra": str(parla["con"])}, {"testo": str(parla["etichetta"])}], _inv()))
	_chiudi_visore()
	await _scatta(cartella, "80_colloquio")
	_ingrandisci_volto_titolo()
	await _scatta(cartella, "81_ritratto")
	_chiudi_velo()
	# Per vedere le opzioni di magia nella plancia dello scontro.
	for membro in partita.gruppo:
		membro.incantesimi = ["Incapacitare", "Terrificante Maledizione di Azathoth", "Segno Rosso"]
		membro.pm = 20
	_gioca(func(): partita.applica([{"scontro": scontro_id}], _inv()))
	_chiudi_visore()
	for i in range(10):
		await get_tree().process_frame
	await _scatta(cartella, "82_primo_avvistamento")
	_chiudi_velo()
	_aggiorna()
	await _scatta(cartella, "83_scontro")
	get_tree().quit()


## La creazione guidata, passo per passo:
##   godot --path . -- --creazione --schermate=/cartella
func _schermate_creazione(cartella: String) -> void:
	DirAccess.make_dir_recursive_absolute(cartella)
	if amb.gurps():
		var g := CreazioneGurpsVista.new(amb)
		add_child(g)
		for i in range(5):
			g._vai(i)
			await _scatta(cartella, "4%d_gurps_%s" % [i, g.PASSI[i][0]])
		g._tipo_tratti = "svantaggio"
		g._vai(2)
		g._tipo_tratti = "svantaggio"
		g._disegna()
		await _scatta(cartella, "45_gurps_svantaggi")
		g.c.nome = "Livia Serra"
		g._vai(4)
		await _scatta(cartella, "46_gurps_pronto")
		g.c.applica_modello("Mago")
		g._magia = true
		g._vai(3)
		await _scatta(cartella, "47_gurps_incantesimi")
		g._mostra_descrizione("Palla di fuoco", g._spiega_abilita("Palla di fuoco", {}, g.c.grimorio()["Palla di fuoco"]))
		await _scatta(cartella, "48_gurps_descrizione")
		g._descrizione.queue_free()
		g._vai(4)
		await _scatta(cartella, "49_gurps_mago")
		get_tree().quit()
		return
	var vista := CreazioneVista.new(amb, Dadi.new(11))
	add_child(vista)
	await _scatta(cartella, "40_caratteristiche")
	vista._scelta = "INT"
	vista.c.imposta_eta(47)
	vista._disegna()
	await _scatta(cartella, "41_eta_e_scambio")
	vista.c.a_punti()
	vista._scelta = ""
	vista._disegna()
	await _scatta(cartella, "42_a_punti")
	vista.c.tira_caratteristiche()
	vista.c.imposta_eta(31)
	vista._vai(1)
	vista.c.scegli_professione("Giornalista")
	vista._disegna()
	await _scatta(cartella, "43_professione")
	vista._vai(2)
	vista.c.distribuisci_professione()
	vista._disegna()
	await _scatta(cartella, "44_abilita_professione")
	vista._vai(3)
	vista.c.distribuisci_interessi()
	vista._disegna()
	await _scatta(cartella, "45_interessi")
	vista.c.nome = "Livia Serra"
	vista.c.trascorsi = {"descrizione": "Minuta, occhiali tondi, sempre una matita dietro l'orecchio", "ideologia": "La verità va stampata, sempre", "persone": "Il fratello Enzo, tipografo", "luoghi": "La redazione del Corriere", "beni": "La macchina da scrivere di suo padre", "tratti": "Testarda, curiosa"}
	vista.c.oggetti = ["Taccuino", "Macchina fotografica", "Torcia elettrica", "Revolver .38", "Coltello da caccia"]
	vista._vai(4)
	await _scatta(cartella, "46_trascorsi")
	vista._vai(5)
	await _scatta(cartella, "46b_negozio")
	vista._vai(6)
	await _scatta(cartella, "47_riepilogo")
	vista.c.assegna("Storia", 200, false)
	for a in ["Individuare", "Ascoltare", "Persuadere", "Storia", "Occultismo", "Fotografia", "Ammaliare", "Psicologia"]:
		vista.c.assegna(a, 200, false)
	for a in ["Furtività", "Primo Soccorso", "Nuotare", "Guidare Auto", "Saltare", "Scalare", "Armi da Fuoco (Pistola)"]:
		vista.c.assegna(a, 200, true)
	vista._vai(6)
	await _scatta(cartella, "48_riepilogo_pronto")
	vista._prossimo()
	await get_tree().process_frame
	_mostra_investigatori(0)
	await _scatta(cartella, "49_investigatori")
	_scegli_gruppo(_leggi_json("res://prove/dati/avventura_di_prova.json"), func(d): _nuova_partita("res://prove/dati/avventura_di_prova.json", 3, d), [0])
	await _scatta(cartella, "50_chi_gioca")
	var dati: Dictionary = _leggi_json("res://prove/dati/avventura_di_prova.json")
	dati["investigatori"] = [Schedario.elenco().back()]
	_nuova_partita("res://prove/dati/avventura_di_prova.json", 3, dati)
	await _scatta(cartella, "51_in_gioco")
	_mostra_scheda(_inv())
	await _scatta(cartella, "52_scheda")
	_chiudi_velo()
	partita.avventura["creature"]["cane"] = {"nome": "Cane nero", "caratteristiche": {"FOR": 40, "COS": 60, "TAG": 30, "DES": 70, "POT": 30}, "movimento": 9, "pf_max": 6, "abilita": {"Combattere (Rissa)": 40}, "danno": "1D6"}
	partita.avventura["inseguimenti"] = {"cani": {"nome": "I cani del guardiano", "inseguitori": [{"tipo": "cane", "numero": 2}], "lunghezza": 8, "raggiunti": [{"scontro": "branco"}]}}
	partita.avventura["png"] = {"guardia": {"nome": "Il guardiano", "caratteristiche": {"FOR": 60, "COS": 60, "TAG": 60, "DES": 50, "POT": 50}, "abilita": {"Combattere (Rissa)": 50}, "arma": {"nome": "Bastone", "danno": "1D6", "mischia": true}}}
	partita.avventura["scontri"]["branco"] = {"nome": "Cani e ombre", "creature": [{"tipo": "cane", "numero": 2}, {"tipo": "cosa", "numero": 1}], "alleati": ["guardia"]}
	_inv().incantesimi = ["Dominare"]
	partita.applica([{"inseguimento": "cani"}], _inv())
	_aggiorna()
	await _scatta(cartella, "53_inseguimento")
	if inseguimento != null:
		_corri({"azione": "corri"})
	await _scatta(cartella, "54_inseguimento_dopo")
	if inseguimento != null:
		inseguimento.finito = true
		inseguimento = null
	partita.inseguimento_richiesto = ""
	partita.scontro_richiesto = "branco"
	_aggiorna()
	await _scatta(cartella, "55_scontro_misto")
	get_tree().quit()


func _scatta(cartella: String, nome: String) -> void:
	for i in range(4):
		await get_tree().process_frame
	var immagine: Image = get_viewport().get_texture().get_image()
	immagine.save_png(cartella.path_join(nome + ".png"))
