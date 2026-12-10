class_name Riassunto
extends RefCounted
## "La volta scorsa": quando si riprende una partita, poche righe per
## ricordare dove si era, che cosa si era scoperto e come stanno gli
## investigatori. Serve soprattutto nelle campagne giocate a sessioni.

const NARRAZIONI := 2
const LUNGHEZZA := 360


static func di(partita: Partita) -> String:
	if partita == null or not partita.finale.is_empty() or partita.diario.size() < 3:
		return ""
	var parti: Array = []
	# Dove e quando.
	var giorno: int = 1 + _minuti_inizio(partita) / 1440
	var luoghi: Array = []
	for inv in partita.gruppo:
		if inv.morto:
			continue
		var nome_luogo: String = str(partita.luogo(partita.luogo_di(inv)).get("nome", ""))
		if not nome_luogo.is_empty() and not luoghi.has(nome_luogo):
			luoghi.append(nome_luogo)
	var dove: String = (" Siete a: %s." % ", ".join(luoghi)) if not luoghi.is_empty() else ""
	var data: String = partita.data_testo()
	if data.is_empty():
		parti.append("Giorno %d, ore %s.%s" % [giorno, partita.ora(), dove])
	else:
		parti.append("%s, ore %s.%s" % [data.left(1).to_upper() + data.substr(1), partita.ora(), dove])
	# Gli ultimi passi del racconto.
	var ultime: Array = []
	for i in range(partita.diario.size() - 1, -1, -1):
		var v: Dictionary = partita.diario[i]
		if v.get("tipo", "") == "narrazione" and str(v.get("privato", "")).is_empty() and not str(v.get("testo", "")).strip_edges().is_empty():
			ultime.push_front(_accorcia(str(v["testo"])))
			if ultime.size() >= NARRAZIONI:
				break
	if not ultime.is_empty():
		parti.append(" ".join(ultime))
	# Che cosa avete in mano.
	var titoli: Array = []
	for id in partita.indizi:
		titoli.append(str(partita.avventura.get("indizi", {}).get(id, {}).get("titolo", id)))
	if not titoli.is_empty():
		var ultimi: Array = titoli.slice(maxi(0, titoli.size() - 4))
		parti.append("Indizi raccolti: %d. Gli ultimi: %s." % [titoli.size(), ", ".join(ultimi)])
	# Come stanno.
	var stati: Array = []
	for inv in partita.gruppo:
		var s: String = _stato(inv)
		if not s.is_empty():
			stati.append(s)
	if not stati.is_empty():
		parti.append(" ".join(stati))
	return "\n\n".join(parti)


## Frasi senza genere: il gioco non sa se l'investigatore e' uomo o donna.
static func _stato(inv: Investigatore) -> String:
	if inv.morto:
		return "%s non c'è più." % inv.nome
	var guai: Array = []
	if inv.morente:
		guai.append("in fin di vita")
	elif inv.ferita_grave:
		guai.append("una ferita grave")
	elif inv.pf < inv.pf_max:
		guai.append("%d Punti Ferita su %d" % [inv.pf, inv.pf_max])
	if inv.follia_permanente or inv.follia_indefinita or inv.follia_temporanea:
		guai.append("in preda alla follia")
	if guai.is_empty():
		return ""
	return "%s: %s." % [inv.nome, ", ".join(guai)]


static func _minuti_inizio(partita: Partita) -> int:
	var parti: PackedStringArray = str(partita.avventura.get("inizio", {}).get("ora", "00:00")).split(":")
	return int(parti[0]) * 60 + (int(parti[1]) if parti.size() > 1 else 0) + partita.minuti


static func _accorcia(testo: String) -> String:
	if testo.length() <= LUNGHEZZA:
		return testo
	var taglio: int = testo.rfind(" ", LUNGHEZZA)
	# "..." e non il carattere dei tre puntini: non tutti i caratteri lo hanno.
	return testo.left(taglio if taglio > 0 else LUNGHEZZA) + "..."
