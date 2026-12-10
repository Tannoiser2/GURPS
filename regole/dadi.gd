class_name Dadi
extends RefCounted
## Dadi del gioco. Tutti i tiri passano da qui, cosi' le prove possono
## preparare risultati noti con prepara().

var _rng := RandomNumberGenerator.new()
var _coda: Array[int] = []


func _init(seme: int = -1) -> void:
	if seme >= 0:
		_rng.seed = seme
	else:
		_rng.randomize()


## Mette in coda risultati fissi: ogni dado tirato consuma il primo valore.
func prepara(valori: Array) -> void:
	for v in valori:
		_coda.append(int(v))


func coda_vuota() -> bool:
	return _coda.is_empty()


## Tira un dado con il numero di facce indicato (da 1 a facce).
func d(facce: int) -> int:
	if not _coda.is_empty():
		return _coda.pop_front()
	return _rng.randi_range(1, facce)


## Tiro percentuale con dadi bonus e penalita' (si annullano a vicenda).
## I dadi sono a dieci facce: il 10 vale 0. Unita' 0 e decine 0 danno 100.
func d100(bonus: int = 0, penalita: int = 0) -> Dictionary:
	var netto: int = bonus - penalita
	var unita: int = d(10) % 10
	var decine: Array[int] = []
	for i in range(1 + absi(netto)):
		decine.append(d(10) % 10)
	var candidati: Array[int] = []
	for t in decine:
		var v: int = t * 10 + unita
		candidati.append(100 if v == 0 else v)
	var valore: int = candidati[0]
	if netto > 0:
		valore = candidati.min()
	elif netto < 0:
		valore = candidati.max()
	return {"valore": valore, "unita": unita, "decine": decine, "candidati": candidati, "netto": netto}


## Tira una formula come "1D6+1D4", "2D6+4", "1D3", "-1" o "0".
func tira(formula: String) -> Dictionary:
	var totale: int = 0
	var dettagli: Array = []
	for termine in _termini(formula):
		var segno: int = termine["segno"]
		if termine["facce"] > 0:
			for i in range(termine["numero"]):
				var r: int = d(termine["facce"])
				dettagli.append({"facce": termine["facce"], "risultato": r})
				totale += segno * r
		else:
			totale += segno * termine["numero"]
	return {"totale": totale, "dettagli": dettagli, "formula": formula}


## Valore massimo possibile di una formula.
static func massimo(formula: String) -> int:
	var totale: int = 0
	for termine in _termini(formula):
		if termine["facce"] > 0:
			if termine["segno"] > 0:
				totale += termine["numero"] * termine["facce"]
			else:
				totale -= termine["numero"]
		else:
			totale += termine["segno"] * termine["numero"]
	return totale


static func _termini(formula: String) -> Array:
	var pulita: String = formula.to_upper().replace(" ", "")
	var risultato: Array = []
	if pulita.is_empty() or pulita == "NESSUNO":
		return risultato
	var normalizzata: String = pulita.replace("-", "+-")
	for pezzo in normalizzata.split("+", false):
		var segno: int = 1
		var corpo: String = pezzo
		if corpo.begins_with("-"):
			segno = -1
			corpo = corpo.substr(1)
		if corpo.is_empty():
			continue
		if corpo.contains("D"):
			var parti: PackedStringArray = corpo.split("D")
			var numero: int = 1 if parti[0].is_empty() else int(parti[0])
			# "2d" senza facce (come in GURPS) vuol dire dadi a sei facce.
			risultato.append({"segno": segno, "numero": numero, "facce": int(parti[1]) if not parti[1].is_empty() else 6})
		else:
			risultato.append({"segno": segno, "numero": int(corpo), "facce": 0})
	return risultato
