class_name Sanita
extends RefCounted
## Tiri Sanita', trauma, follia temporanea e indefinita.


## Tiro Sanita'. "perdita" e' nella forma "1/1D4+1": prima della sbarra la
## perdita se il tiro riesce, dopo la sbarra se fallisce.
static func tiro(dadi: Dadi, inv: Investigatore, perdita: String, ambientazione: Ambientazione = null, tetto: int = -1) -> Dictionary:
	var parti: PackedStringArray = perdita.split("/")
	var se_riesce: String = parti[0]
	var se_fallisce: String = parti[1] if parti.size() > 1 else parti[0]
	var prima: int = inv.san
	var lancio: Dictionary = dadi.d100()
	var valore_tiro: int = lancio["valore"]
	var riuscito: bool = valore_tiro <= inv.san
	var disastro: bool = valore_tiro == 100
	var massima: bool = true
	var soglia_trauma: int = 5
	if ambientazione != null:
		massima = ambientazione.regola("san_disastro_perdita_massima", true)
		soglia_trauma = int(ambientazione.regola("soglia_trauma", 5))
	var persi: int = 0
	if riuscito:
		persi = dadi.tira(se_riesce)["totale"]
	elif disastro and massima:
		persi = Dadi.massimo(se_fallisce)
	else:
		persi = dadi.tira(se_fallisce)["totale"]
	if tetto >= 0:
		persi = mini(persi, tetto)
	persi = clampi(persi, 0, inv.san)
	inv.san -= persi
	inv.san_persa_giorno += persi
	var esito := {
		"tiro": valore_tiro, "riuscito": riuscito, "perdita": persi,
		"san_prima": prima, "san_dopo": inv.san,
		# Chi fallisce perde il controllo della prossima azione.
		"azione_involontaria": not riuscito,
		"trauma": false, "tiro_int": 0, "follia_temporanea": false,
		"follia_indefinita": false, "follia_permanente": false, "episodio": {},
	}
	if inv.san <= 0:
		inv.follia_permanente = true
		esito["follia_permanente"] = true
		return esito
	if persi >= soglia_trauma:
		esito["trauma"] = true
		var prova_int: Dictionary = dadi.d100()
		esito["tiro_int"] = prova_int["valore"]
		# Chi capisce davvero cio' che ha visto impazzisce.
		if prova_int["valore"] <= inv.car("INT"):
			inv.follia_temporanea = true
			esito["follia_temporanea"] = true
			esito["episodio"] = episodio(dadi, inv, ambientazione)
	if inv.san_inizio_giorno > 0 and inv.san_persa_giorno * 5 >= inv.san_inizio_giorno:
		inv.follia_indefinita = true
		esito["follia_indefinita"] = true
	return esito


## Episodio di follia: 1D10 sulla tabella, durata 1D10 round.
static func episodio(dadi: Dadi, inv: Investigatore, ambientazione: Ambientazione = null) -> Dictionary:
	var numero: int = dadi.d(10)
	var durata: int = dadi.d(10)
	var nome_episodio: String = ""
	if ambientazione != null:
		nome_episodio = ambientazione.episodio_follia(numero)
	inv.episodio = {"numero": numero, "nome": nome_episodio, "round": durata}
	return inv.episodio


## Fine della follia temporanea dopo 1D10 ore: fobie e manie restano.
static func ore_di_follia(dadi: Dadi) -> int:
	return dadi.d(10)


static func rinsavisci(inv: Investigatore) -> void:
	inv.follia_temporanea = false
	inv.episodio = {}
