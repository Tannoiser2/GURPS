class_name Volto
extends Control
## Il ritratto di un investigatore o di un personaggio: una foto ritagliata
## in un ovale con la cornice d'ottone, oppure, senza foto, le iniziali su un
## medaglione colorato. Tondo per le pedine, ovale (come un ritratto
## d'epoca) nelle schede.

var immagine: Texture2D
var nome: String = ""
var colore: Color = Color("34506b")
var tondo: bool = false
## Senza immagine, una creatura mostra un occhio art deco' invece delle iniziali.
var creatura: bool = false

static var _ritagli: Dictionary = {}


func _init(texture: Texture2D = null, chi: String = "", tinta: Color = Color("34506b"), cerchio: bool = false) -> void:
	immagine = texture
	nome = chi
	colore = tinta
	tondo = cerchio
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


static func iniziali(chi: String) -> String:
	var parti: PackedStringArray = chi.strip_edges().split(" ", false)
	if parti.is_empty():
		return "?"
	if parti.size() == 1:
		return parti[0].left(2).to_upper()
	return (parti[0].left(1) + parti[parti.size() - 1].left(1)).to_upper()


func _draw() -> void:
	var lato: Vector2 = size
	var centro: Vector2 = lato * 0.5
	var raggi: Vector2 = lato * 0.5 - Vector2(2, 2)
	if tondo:
		raggi = Vector2.ONE * minf(raggi.x, raggi.y)
	var contorno: PackedVector2Array = _ellisse(centro, raggi, 48)
	if immagine != null:
		var ritaglio: Texture2D = Volto.ritaglia(immagine, raggi * 2.0)
		draw_texture_rect(ritaglio, Rect2(centro - raggi, raggi * 2.0), false)
	elif creatura and not Prove.gurps():
		_disegna_occhio(contorno, centro, raggi)
	else:
		draw_colored_polygon(contorno, Color("5e1a14") if creatura else colore)
		var carattere: Font = Stile.TITOLI
		var corpo: int = int(minf(raggi.x, raggi.y) * 0.8)
		var scritta: String = iniziali(nome)
		var misura: Vector2 = carattere.get_string_size(scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo)
		draw_string(carattere, centro + Vector2(-misura.x * 0.5, misura.y * 0.32), scritta, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo, Stile.TESTO)
	contorno.append(contorno[0])
	draw_polyline(contorno, Stile.OTTONE, 2.5 if minf(lato.x, lato.y) > 50 else 1.8, true)


## La sagoma di riserva per i mostri senza illustrazione: fondo scuro, raggi
## d'ottone a ventaglio e un occhio a mandorla con la pupilla verticale.
func _disegna_occhio(contorno: PackedVector2Array, centro: Vector2, raggi: Vector2) -> void:
	draw_colored_polygon(contorno, Color("121a23"))
	var ottone: Color = Color(Stile.OTTONE, 0.55)
	for i in range(13):
		var a: float = PI + PI * (i + 0.5) / 13.0
		draw_line(centro + Vector2(cos(a) * raggi.x * 0.42, sin(a) * raggi.y * 0.30), centro + Vector2(cos(a) * raggi.x * 0.92, sin(a) * raggi.y * 0.92), ottone, 1.2, true)
	var larghezza: float = raggi.x * 0.78
	var altezza: float = raggi.y * 0.30
	var mandorla := PackedVector2Array()
	for i in range(25):
		var t: float = -1.0 + 2.0 * i / 24.0
		mandorla.append(centro + Vector2(t * larghezza, -altezza * (1.0 - t * t)))
	for i in range(1, 24):
		var t: float = 1.0 - 2.0 * i / 24.0
		mandorla.append(centro + Vector2(t * larghezza, altezza * (1.0 - t * t)))
	draw_colored_polygon(mandorla, Color("c9a45c"))
	var iride: float = altezza * 0.95
	draw_circle(centro, iride, Color("6b2a1a"))
	draw_colored_polygon(_ellisse(centro, Vector2(iride * 0.22, iride * 0.9), 16), Color("0d0b08"))
	mandorla.append(mandorla[0])
	draw_polyline(mandorla, Stile.OTTONE, 1.6, true)
	for k in range(3):
		var y: float = centro.y + raggi.y * (0.52 + 0.12 * k)
		var mezzo: float = raggi.x * (0.5 - 0.12 * k)
		draw_line(Vector2(centro.x - mezzo, y), Vector2(centro.x + mezzo, y), ottone, 1.2, true)


static func _ellisse(centro: Vector2, raggi: Vector2, punti: int) -> PackedVector2Array:
	var esito := PackedVector2Array()
	for i in range(punti):
		var a: float = TAU * i / punti
		esito.append(centro + Vector2(cos(a) * raggi.x, sin(a) * raggi.y))
	return esito


## La foto ritagliata a ovale (o tondo) con i bordi trasparenti e sfumati,
## alla misura giusta; si ricorda per non rifarla a ogni disegno.
static func ritaglia(sorgente: Texture2D, misura: Vector2) -> Texture2D:
	var w: int = maxi(8, int(misura.x))
	var h: int = maxi(8, int(misura.y))
	var chiave: String = "%d_%d_%d" % [sorgente.get_rid().get_id(), w, h]
	if _ritagli.has(chiave):
		return _ritagli[chiave]
	var im: Image = sorgente.get_image()
	if im == null:
		return sorgente
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	# Riempie la cornice senza deformare: si taglia il lato in eccesso
	# (in alto si tiene di piu': nei ritratti la testa sta in alto).
	var rapporto: float = float(w) / h
	var sw: int = im.get_width()
	var sh: int = im.get_height()
	var taglio := Rect2i(0, 0, sw, sh)
	if float(sw) / sh > rapporto:
		var nuova: int = int(sh * rapporto)
		taglio = Rect2i((sw - nuova) / 2, 0, nuova, sh)
	else:
		var nuova_h: int = int(sw / rapporto)
		taglio = Rect2i(0, int((sh - nuova_h) * 0.2), sw, nuova_h)
	im = im.get_region(taglio)
	im.resize(w, h, Image.INTERPOLATE_LANCZOS)
	var cx: float = w * 0.5
	var cy: float = h * 0.5
	for y in range(h):
		for x in range(w):
			var d: float = pow((x + 0.5 - cx) / cx, 2) + pow((y + 0.5 - cy) / cy, 2)
			if d > 1.0:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
			elif d > 0.92:
				var c: Color = im.get_pixel(x, y)
				c.a = (1.0 - d) / 0.08
				im.set_pixel(x, y, c)
	var tex: Texture2D = ImageTexture.create_from_image(im)
	_ritagli[chiave] = tex
	return tex


## Una foto scelta o scattata, pronta per la scheda: quadrata al centro (un
## po' piu' in alto), 256 punti, JPEG. Restituisce il base64, o "".
static func prepara_foto(byte: PackedByteArray) -> String:
	var im := Image.new()
	var esito: int = ERR_FILE_UNRECOGNIZED
	if byte.size() > 3 and byte[0] == 0x89:
		esito = im.load_png_from_buffer(byte)
	elif byte.size() > 3 and byte[0] == 0xFF:
		esito = im.load_jpg_from_buffer(byte)
	else:
		esito = im.load_webp_from_buffer(byte)
	if esito != OK:
		return ""
	var lato: int = mini(im.get_width(), im.get_height())
	im = im.get_region(Rect2i((im.get_width() - lato) / 2, int((im.get_height() - lato) * 0.3), lato, lato))
	im.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	return Marshalls.raw_to_base64(im.save_jpg_to_buffer(0.82))


static var _foto: Dictionary = {}


static func da_foto(base64: String) -> Texture2D:
	if base64.is_empty():
		return null
	var chiave: int = base64.hash()
	if not _foto.has(chiave):
		var im := Image.new()
		_foto[chiave] = ImageTexture.create_from_image(im) if im.load_jpg_from_buffer(Marshalls.base64_to_raw(base64)) == OK else null
	return _foto[chiave]
