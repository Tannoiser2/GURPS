class_name Calendario
extends RefCounted
## Date del calendario gregoriano, per le avventure e le campagne datate
## (l'Orient Express parte lunedi' 1 gennaio 1923).

const GIORNI := ["lunedì", "martedì", "mercoledì", "giovedì", "venerdì", "sabato", "domenica"]
const MESI := ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio",
	"agosto", "settembre", "ottobre", "novembre", "dicembre"]


## Giorni dal 1 gennaio 1970 (anche negativi), per una data "aaaa-mm-gg".
static func giorni_da_epoca(data: String) -> int:
	var parti: PackedStringArray = data.split("-")
	var a: int = int(parti[0])
	var m: int = int(parti[1]) if parti.size() > 1 else 1
	var g: int = int(parti[2]) if parti.size() > 2 else 1
	# Algoritmo dei giorni civili (Howard Hinnant).
	if m <= 2:
		a -= 1
	var era: int = (a if a >= 0 else a - 399) / 400
	var anno_era: int = a - era * 400
	var giorno_anno: int = (153 * (m + (-3 if m > 2 else 9)) + 2) / 5 + g - 1
	var giorno_era: int = anno_era * 365 + anno_era / 4 - anno_era / 100 + giorno_anno
	return era * 146097 + giorno_era - 719468


## La data "aaaa-mm-gg" che viene "dopo" giorni dopo quella data.
static func dopo(data: String, giorni: int) -> Dictionary:
	var z: int = giorni_da_epoca(data) + giorni + 719468
	var era: int = (z if z >= 0 else z - 146096) / 146097
	var doe: int = z - era * 146097
	var yoe: int = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
	var y: int = yoe + era * 400
	var doy: int = doe - (365 * yoe + yoe / 4 - yoe / 100)
	var mp: int = (5 * doy + 2) / 153
	var g: int = doy - (153 * mp + 2) / 5 + 1
	var m: int = mp + (3 if mp < 10 else -9)
	return {"anno": y + (1 if m <= 2 else 0), "mese": m, "giorno": g}


## 0 = lunedi'.
static func giorno_settimana(data: String, giorni: int = 0) -> int:
	# Il 1 gennaio 1970 era un giovedi' (3).
	return posmod(giorni_da_epoca(data) + giorni + 3, 7)


static func testo(data: String, giorni: int = 0) -> String:
	var d: Dictionary = dopo(data, giorni)
	return "%s %d %s %d" % [GIORNI[giorno_settimana(data, giorni)], d["giorno"], MESI[d["mese"] - 1], d["anno"]]
