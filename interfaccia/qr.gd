class_name CodiceQR
extends Control
## Un codice QR disegnato dal gioco, senza librerie: modo byte, correzione
## d'errore M, versioni da 1 a 10 (fino a 213 caratteri), maschera scelta
## con le penalita' dello standard. Basta inquadrarlo con la fotocamera
## dell'iPad o del telefono per aprire il collegamento.

## Per ogni versione: [codeword di correzione per blocco, [[blocchi, dati per blocco], ...]].
const TABELLA_M := {
	1: [10, [[1, 16]]], 2: [16, [[1, 28]]], 3: [26, [[1, 44]]], 4: [18, [[2, 32]]], 5: [24, [[2, 43]]],
	6: [16, [[4, 27]]], 7: [18, [[4, 31]]], 8: [22, [[2, 38], [2, 39]]], 9: [22, [[3, 36], [2, 37]]], 10: [26, [[4, 43], [1, 44]]],
}
const ALLINEAMENTI := {
	1: [], 2: [6, 18], 3: [6, 22], 4: [6, 26], 5: [6, 30], 6: [6, 34], 7: [6, 22, 38], 8: [6, 24, 42], 9: [6, 26, 46], 10: [6, 28, 50],
}

var testo: String = ""
var _moduli: Array = []


func _init(contenuto: String = "") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	imposta(contenuto)


func imposta(contenuto: String) -> void:
	testo = contenuto
	_moduli = CodiceQR.matrice(contenuto) if not contenuto.is_empty() else []
	queue_redraw()


func _draw() -> void:
	if _moduli.is_empty():
		return
	var n: int = _moduli.size()
	var lato: float = minf(size.x, size.y)
	# Zona di rispetto bianca di quattro moduli tutto intorno.
	var modulo: float = floorf(lato / (n + 8))
	var inizio: Vector2 = (size - Vector2.ONE * modulo * (n + 8)) * 0.5
	draw_rect(Rect2(inizio, Vector2.ONE * modulo * (n + 8)), Color.WHITE)
	for y in range(n):
		for x in range(n):
			if _moduli[y][x] == 1:
				draw_rect(Rect2(inizio + Vector2(x + 4, y + 4) * modulo, Vector2(modulo, modulo)), Color.BLACK)


# --- Codifica -------------------------------------------------------------------

## La matrice dei moduli (righe di 0 e 1) per il testo, in UTF-8.
static func matrice(contenuto: String) -> Array:
	var byte: PackedByteArray = contenuto.to_utf8_buffer()
	var versione: int = 0
	for v in range(1, 11):
		var capacita: int = _dati_totali(v)
		var bit: int = 4 + (8 if v < 10 else 16) + byte.size() * 8
		if bit <= capacita * 8:
			versione = v
			break
	if versione == 0:
		return []
	var parole: PackedByteArray = _parole_dati(byte, versione)
	var finali: PackedByteArray = _con_correzione(parole, versione)
	var lato: int = 17 + 4 * versione
	var m: Array = []
	var riservato: Array = []
	for i in range(lato):
		var riga := PackedByteArray()
		riga.resize(lato)
		m.append(riga)
		var r2 := PackedByteArray()
		r2.resize(lato)
		riservato.append(r2)
	_disegna_fissi(m, riservato, versione)
	_disponi(m, riservato, finali)
	var migliore: Array = []
	var penalita_minima: int = 1 << 30
	for maschera in range(8):
		var prova: Array = []
		for riga in m:
			prova.append(riga.duplicate())
		_applica_maschera(prova, riservato, maschera)
		_scrivi_formato(prova, maschera)
		if versione >= 7:
			_scrivi_versione(prova, versione)
		var p: int = _penalita(prova)
		if p < penalita_minima:
			penalita_minima = p
			migliore = prova
	return migliore


static func _dati_totali(v: int) -> int:
	var t: int = 0
	for g in TABELLA_M[v][1]:
		t += g[0] * g[1]
	return t


static func _parole_dati(byte: PackedByteArray, v: int) -> PackedByteArray:
	var bit: Array = []
	var metti: Callable = func(valore: int, quanti: int):
		for i in range(quanti - 1, -1, -1):
			bit.append((valore >> i) & 1)
	metti.call(0b0100, 4)
	metti.call(byte.size(), 8 if v < 10 else 16)
	for b in byte:
		metti.call(b, 8)
	var capacita: int = _dati_totali(v) * 8
	for i in range(mini(4, capacita - bit.size())):
		bit.append(0)
	while bit.size() % 8 != 0:
		bit.append(0)
	var parole := PackedByteArray()
	for i in range(0, bit.size(), 8):
		var b: int = 0
		for k in range(8):
			b = (b << 1) | bit[i + k]
		parole.append(b)
	var riempi: Array = [0xEC, 0x11]
	var k2: int = 0
	while parole.size() < _dati_totali(v):
		parole.append(riempi[k2 % 2])
		k2 += 1
	return parole


# Aritmetica nel campo GF(256) con il polinomio 0x11D.
static var _esp: PackedInt32Array = PackedInt32Array()
static var _log: PackedInt32Array = PackedInt32Array()


static func _prepara_campo() -> void:
	if not _esp.is_empty():
		return
	_esp.resize(512)
	_log.resize(256)
	var x: int = 1
	for i in range(255):
		_esp[i] = x
		_log[x] = i
		x <<= 1
		if x & 0x100:
			x ^= 0x11D
	for i in range(255, 512):
		_esp[i] = _esp[i - 255]


static func _molt(a: int, b: int) -> int:
	if a == 0 or b == 0:
		return 0
	return _esp[_log[a] + _log[b]]


static func _correzione(dati: PackedByteArray, quanti: int) -> PackedByteArray:
	_prepara_campo()
	# Polinomio generatore di grado "quanti".
	var gen: Array = [1]
	for i in range(quanti):
		var nuovo: Array = []
		nuovo.resize(gen.size() + 1)
		nuovo.fill(0)
		for j in range(gen.size()):
			nuovo[j] ^= gen[j]
			nuovo[j + 1] ^= _molt(gen[j], _esp[i])
		gen = nuovo
	var resto: Array = []
	resto.resize(quanti)
	resto.fill(0)
	for b in dati:
		var fattore: int = b ^ resto[0]
		resto.pop_front()
		resto.append(0)
		for j in range(quanti):
			resto[j] ^= _molt(gen[j + 1], fattore)
	return PackedByteArray(resto)


static func _con_correzione(parole: PackedByteArray, v: int) -> PackedByteArray:
	var ec: int = TABELLA_M[v][0]
	var blocchi: Array = []
	var correzioni: Array = []
	var pos: int = 0
	for g in TABELLA_M[v][1]:
		for i in range(g[0]):
			var blocco: PackedByteArray = parole.slice(pos, pos + g[1])
			pos += g[1]
			blocchi.append(blocco)
			correzioni.append(_correzione(blocco, ec))
	var esito := PackedByteArray()
	var massimo: int = 0
	for b in blocchi:
		massimo = maxi(massimo, b.size())
	for i in range(massimo):
		for b in blocchi:
			if i < b.size():
				esito.append(b[i])
	for i in range(ec):
		for c in correzioni:
			esito.append(c[i])
	return esito


static func _segna(m: Array, r: Array, x: int, y: int, scuro: bool) -> void:
	m[y][x] = 1 if scuro else 0
	r[y][x] = 1


static func _disegna_fissi(m: Array, r: Array, v: int) -> void:
	var lato: int = m.size()
	# I tre quadrati agli angoli, con il bordo bianco.
	for angolo in [Vector2i(0, 0), Vector2i(lato - 7, 0), Vector2i(0, lato - 7)]:
		for dy in range(-1, 8):
			for dx in range(-1, 8):
				var x: int = angolo.x + dx
				var y: int = angolo.y + dy
				if x < 0 or y < 0 or x >= lato or y >= lato:
					continue
				var dentro: bool = dx >= 0 and dx <= 6 and dy >= 0 and dy <= 6
				var scuro: bool = dentro and (dx == 0 or dx == 6 or dy == 0 or dy == 6 or (dx >= 2 and dx <= 4 and dy >= 2 and dy <= 4))
				_segna(m, r, x, y, scuro)
	# Le righe di sincronia.
	for i in range(8, lato - 8):
		_segna(m, r, i, 6, i % 2 == 0)
		_segna(m, r, 6, i, i % 2 == 0)
	# I quadratini di allineamento.
	var posti: Array = ALLINEAMENTI[v]
	var ultimo: int = posti.size() - 1
	for iy in range(posti.size()):
		for ix in range(posti.size()):
			# Si saltano solo i tre angoli dei quadrati grandi (non le righe di sincronia).
			if (ix == 0 and iy == 0) or (ix == 0 and iy == ultimo) or (ix == ultimo and iy == 0):
				continue
			var cx: int = posti[ix]
			var cy: int = posti[iy]
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					_segna(m, r, cx + dx, cy + dy, maxi(absi(dx), absi(dy)) != 1)
	# Il modulo sempre scuro e le zone del formato e della versione.
	_segna(m, r, 8, lato - 8, true)
	for i in range(9):
		if r[8][i] == 0: _segna(m, r, i, 8, false)
		if r[i][8] == 0: _segna(m, r, 8, i, false)
	for i in range(8):
		if r[8][lato - 1 - i] == 0: _segna(m, r, lato - 1 - i, 8, false)
		if r[lato - 1 - i][8] == 0: _segna(m, r, 8, lato - 1 - i, false)
	if v >= 7:
		for i in range(6):
			for j in range(3):
				_segna(m, r, i, lato - 11 + j, false)
				_segna(m, r, lato - 11 + j, i, false)


static func _disponi(m: Array, r: Array, parole: PackedByteArray) -> void:
	var lato: int = m.size()
	var indice: int = 0
	var totale: int = parole.size() * 8
	var x: int = lato - 1
	var su: bool = true
	while x > 0:
		if x == 6:
			x -= 1
		for k in range(lato):
			var y: int = (lato - 1 - k) if su else k
			for dx in range(2):
				var cx: int = x - dx
				if r[y][cx] == 1:
					continue
				var scuro: bool = false
				if indice < totale:
					scuro = ((parole[indice / 8] >> (7 - indice % 8)) & 1) == 1
				m[y][cx] = 1 if scuro else 0
				indice += 1
		x -= 2
		su = not su


static func _applica_maschera(m: Array, r: Array, maschera: int) -> void:
	var lato: int = m.size()
	for y in range(lato):
		for x in range(lato):
			if r[y][x] == 1:
				continue
			var inverti: bool = false
			match maschera:
				0: inverti = (x + y) % 2 == 0
				1: inverti = y % 2 == 0
				2: inverti = x % 3 == 0
				3: inverti = (x + y) % 3 == 0
				4: inverti = (y / 2 + x / 3) % 2 == 0
				5: inverti = (x * y) % 2 + (x * y) % 3 == 0
				6: inverti = ((x * y) % 2 + (x * y) % 3) % 2 == 0
				7: inverti = ((x + y) % 2 + (x * y) % 3) % 2 == 0
			if inverti:
				m[y][x] ^= 1


static func _bch(dati: int, generatore: int, bit_gen: int) -> int:
	var valore: int = dati << (bit_gen - 1)
	var grado: int = bit_gen - 1
	while true:
		var lunghezza: int = 0
		var t: int = valore
		while t > 0:
			lunghezza += 1
			t >>= 1
		if lunghezza < bit_gen:
			break
		valore ^= generatore << (lunghezza - bit_gen)
	return (dati << grado) | valore


static func _scrivi_formato(m: Array, maschera: int) -> void:
	var lato: int = m.size()
	# Livello M = 00.
	var formato: int = _bch(maschera, 0x537, 11) ^ 0x5412
	for i in range(15):
		var bit: int = (formato >> i) & 1
		# Copia vicino all'angolo in alto a sinistra.
		if i < 6:
			m[i][8] = bit
		elif i == 6:
			m[7][8] = bit
		elif i == 7:
			m[8][8] = bit
		elif i == 8:
			m[8][7] = bit
		else:
			m[8][14 - i] = bit
		# Copia divisa tra gli altri due angoli.
		if i < 8:
			m[8][lato - 1 - i] = bit
		else:
			m[lato - 15 + i][8] = bit
	m[lato - 8][8] = 1


static func _scrivi_versione(m: Array, v: int) -> void:
	var lato: int = m.size()
	var info: int = _bch(v, 0x1F25, 13)
	for i in range(18):
		var bit: int = (info >> i) & 1
		var a: int = i / 3
		var b: int = lato - 11 + i % 3
		m[b][a] = bit
		m[a][b] = bit


static func _penalita(m: Array) -> int:
	var lato: int = m.size()
	var p: int = 0
	# Regola 1: file di cinque o piu' moduli uguali.
	for verso in range(2):
		for i in range(lato):
			var conta: int = 1
			for j in range(1, lato):
				var a: int = m[i][j] if verso == 0 else m[j][i]
				var b: int = m[i][j - 1] if verso == 0 else m[j - 1][i]
				if a == b:
					conta += 1
				else:
					if conta >= 5:
						p += conta - 2
					conta = 1
			if conta >= 5:
				p += conta - 2
	# Regola 2: quadrati 2x2 dello stesso colore.
	for y in range(lato - 1):
		for x in range(lato - 1):
			var c: int = m[y][x]
			if c == m[y][x + 1] and c == m[y + 1][x] and c == m[y + 1][x + 1]:
				p += 3
	# Regola 3: figure che somigliano ai quadrati degli angoli.
	var figure: Array = [[1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 0], [0, 0, 0, 0, 1, 0, 1, 1, 1, 0, 1]]
	for y in range(lato):
		for x in range(lato - 10):
			for f in figure:
				var riga_ok: bool = true
				var colonna_ok: bool = true
				for k in range(11):
					if m[y][x + k] != f[k]:
						riga_ok = false
					if m[x + k][y] != f[k]:
						colonna_ok = false
				if riga_ok:
					p += 40
				if colonna_ok:
					p += 40
	# Regola 4: equilibrio tra scuro e chiaro.
	var scuri: int = 0
	for riga in m:
		for c in riga:
			scuri += c
	var percento: int = scuri * 100 / (lato * lato)
	p += absi(percento - 50) / 5 * 10
	return p
