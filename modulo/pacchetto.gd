class_name Pacchetto
extends RefCounted
## Un modulo di avventura in un unico zip:
##   modulo.json      scheda: id, titolo, descrizione, copertina, sistema...
##   avventura.json   l'avventura nel formato del motore
##   immagini/...     mappe, documenti, copertina
## Si legge e si scrive come sequenza di byte, cosi' funziona anche nel browser.

const FORMATO := 1
const TEMPORANEO := "user://pacchetto_temporaneo.zip"

var manifesto: Dictionary = {}
var avventura: Dictionary = {}
var file: Dictionary = {}   # percorso nello zip -> PackedByteArray
var errore: String = ""


static func leggi(byte: PackedByteArray) -> Pacchetto:
	var p := Pacchetto.new()
	# Nel browser uno zip enorme non si apre: meglio dirlo chiaramente.
	if byte.size() > 50 * 1024 * 1024:
		p.errore = "Il file è troppo grande (%d MB): un modulo deve stare sotto i 50 MB." % (byte.size() / (1024 * 1024))
		return p
	var scrittura := FileAccess.open(TEMPORANEO, FileAccess.WRITE)
	if scrittura == null:
		p.errore = "Impossibile preparare il file temporaneo."
		return p
	scrittura.store_buffer(byte)
	scrittura.close()
	var zip := ZIPReader.new()
	if zip.open(TEMPORANEO) != OK:
		p.errore = "Il file non è uno zip valido."
		return p
	for nome in zip.get_files():
		if nome.ends_with("/"):
			continue
		var contenuto: PackedByteArray = zip.read_file(nome)
		if nome == "modulo.json":
			var m: Variant = JSON.parse_string(contenuto.get_string_from_utf8())
			p.manifesto = m if typeof(m) == TYPE_DICTIONARY else {}
		elif nome == "avventura.json":
			var a: Variant = JSON.parse_string(contenuto.get_string_from_utf8())
			p.avventura = a if typeof(a) == TYPE_DICTIONARY else {}
		else:
			p.file[nome] = contenuto
	zip.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMPORANEO))
	p._ripara_percorsi()
	if p.avventura.is_empty():
		p.errore = "Nello zip manca avventura.json, oppure non è valido."
	elif p.manifesto.is_empty():
		# Uno zip senza scheda: la si ricava dall'avventura.
		p.manifesto = {"formato": FORMATO, "id": p.avventura.get("id", ""), "titolo": p.avventura.get("titolo", "")}
	return p


## Crea un pacchetto nuovo da un'avventura e dai suoi file.
static func da_avventura(avventura_dati: Dictionary, file_dati: Dictionary = {}, manifesto_dati: Dictionary = {}) -> Pacchetto:
	var p := Pacchetto.new()
	p.avventura = avventura_dati
	p.file = file_dati
	p.manifesto = manifesto_dati.duplicate()
	if p.manifesto.is_empty():
		p.manifesto = {"formato": FORMATO, "id": avventura_dati.get("id", ""), "titolo": avventura_dati.get("titolo", "")}
	return p


func valido() -> bool:
	return errore.is_empty() and not avventura.is_empty()


func id() -> String:
	return str(manifesto.get("id", avventura.get("id", "")))


func titolo() -> String:
	return str(manifesto.get("titolo", avventura.get("titolo", "")))


## Rifa' lo zip con la scheda aggiornata.
func scrivi() -> PackedByteArray:
	manifesto["formato"] = FORMATO
	manifesto["id"] = id()
	manifesto["titolo"] = avventura.get("titolo", titolo())
	# Data e ora dell'ultima modifica, per capire nella biblioteca se e' aggiornato.
	manifesto["modificato"] = Time.get_datetime_string_from_system(false, true).left(16)
	var zip := ZIPPacker.new()
	if zip.open(TEMPORANEO) != OK:
		errore = "Impossibile scrivere lo zip."
		return PackedByteArray()
	_aggiungi(zip, "modulo.json", JSON.stringify(manifesto, " ").to_utf8_buffer())
	_aggiungi(zip, "avventura.json", JSON.stringify(avventura, " ").to_utf8_buffer())
	var nomi: Array = file.keys()
	nomi.sort()
	for nome in nomi:
		_aggiungi(zip, nome, file[nome])
	zip.close()
	var byte: PackedByteArray = FileAccess.get_file_as_bytes(TEMPORANEO)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMPORANEO))
	return byte


func _aggiungi(zip: ZIPPacker, nome: String, contenuto: PackedByteArray) -> void:
	zip.start_file(nome)
	zip.write_file(contenuto)
	zip.close_file()


## Mappe e documenti indicati senza cartella ("mappa.png" invece di
## "immagini/mappa.png"): si cercano tra i file del pacchetto con lo stesso nome.
func _ripara_percorsi() -> void:
	for gruppo in ["mappe", "documenti"]:
		for id in avventura.get(gruppo, {}):
			var voce: Dictionary = avventura[gruppo][id]
			var nome: String = str(voce.get("file", ""))
			if nome.is_empty() and gruppo == "documenti":
				# Documento senza file: il nome di solito e' il suo id.
				nome = "%s.jpg" % id
			if nome.is_empty() or file.has(nome):
				continue
			for presente in file:
				if str(presente).get_file() == nome.get_file():
					voce["file"] = presente
					break


## Un'immagine del pacchetto come texture, o null.
func immagine(nome: String) -> Texture2D:
	if not file.has(nome):
		return null
	var im := Image.new()
	var esito: int = ERR_FILE_UNRECOGNIZED
	var minuscolo: String = nome.to_lower()
	if minuscolo.ends_with(".png"):
		esito = im.load_png_from_buffer(file[nome])
	elif minuscolo.ends_with(".jpg") or minuscolo.ends_with(".jpeg"):
		esito = im.load_jpg_from_buffer(file[nome])
	elif minuscolo.ends_with(".webp"):
		esito = im.load_webp_from_buffer(file[nome])
	return ImageTexture.create_from_image(im) if esito == OK else null


## Le mappe in base64 per id, come le vuole la stanza.
func mappe_base64() -> Dictionary:
	var esito: Dictionary = {}
	for id_mappa in avventura.get("mappe", {}):
		var nome: String = avventura["mappe"][id_mappa].get("file", "")
		if file.has(nome):
			esito[id_mappa] = Marshalls.raw_to_base64(file[nome])
	return esito


## I documenti per i giocatori in base64 per id, come li vuole la stanza.
func documenti_base64() -> Dictionary:
	var esito: Dictionary = {}
	for id_doc in avventura.get("documenti", {}):
		var nome: String = str(avventura["documenti"][id_doc].get("file", ""))
		if file.has(nome):
			esito[id_doc] = Marshalls.raw_to_base64(file[nome])
	# I ritratti di personaggi e investigatori pronti viaggiano con i documenti.
	var volti: Array = []
	for p in avventura.get("png", {}).values():
		volti.append(str(p.get("ritratto", "")))
	for inv in avventura.get("investigatori", []):
		volti.append(str(inv.get("ritratto", "")))
	for c in avventura.get("creature", {}).values():
		volti.append(str(c.get("ritratto", "")))
	# Le illustrazioni delle scene viaggiano con i ritratti.
	for sc in avventura.get("scene", {}).values():
		volti.append(str(sc.get("file", "")))
	for nome in volti:
		if file.has(nome):
			esito[chiave_volto(nome)] = Marshalls.raw_to_base64(file[nome])
	return esito


## La chiave di un ritratto tra i documenti della stanza (senza / e .).
static func chiave_volto(percorso: String) -> String:
	return "volto_" + percorso.get_file().get_basename().validate_node_name().replace(".", "_")


## Copertina ridotta in JPG base64, per l'elenco della biblioteca.
func miniatura(larghezza: int = 150) -> String:
	var t: Texture2D = immagine(str(manifesto.get("copertina", "")))
	if t == null:
		return ""
	var im: Image = t.get_image()
	im.resize(larghezza, maxi(1, int(float(im.get_height()) * larghezza / im.get_width())), Image.INTERPOLATE_LANCZOS)
	return Marshalls.raw_to_base64(im.save_jpg_to_buffer(0.8))


## Il sistema di regole: dalla scheda o dall'avventura; i moduli vecchi,
## senza indicazione, sono di Cthulhu.
func sistema() -> String:
	return str(manifesto.get("sistema", avventura.get("ambientazione", "cthulhu_7e")))


## Scheda per l'elenco della biblioteca: piccola, senza i file.
func scheda() -> Dictionary:
	var s: Dictionary = manifesto.duplicate()
	s["sistema"] = sistema()
	s["miniatura"] = miniatura()
	s["luoghi"] = avventura.get("luoghi", {}).size()
	s["indizi"] = avventura.get("indizi", {}).size()
	s["investigatori"] = avventura.get("investigatori", []).size()
	# I capitoli di una campagna si raccolgono insieme nella biblioteca.
	var c: Dictionary = avventura.get("campagna", {})
	if not c.is_empty():
		s["campagna"] = {"id": str(c.get("id", "")), "titolo": str(c.get("titolo", "")), "capitolo": str(c.get("capitolo", "")),
			"numero": int(c.get("numero", 1)), "totale": int(c.get("totale", 0))}
	return s
