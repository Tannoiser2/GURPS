class_name Schedario
extends RefCounted
## Gli investigatori del giocatore. Stanno su questo dispositivo e, se c'e'
## il collegamento, anche nel suo archivio online: cosi' chi gioca su iPad e
## su Mac ritrova gli stessi investigatori, con le ferite e i progressi.
##
## Ogni scheda ha un "id" e l'ora dell'ultimo aggiornamento: tra due copie
## vince la piu' recente. Chi viene eliminato resta come segno ("eliminato")
## perche' gli altri dispositivi lo tolgano a loro volta.

const FILE := "user://investigatori.json"


## Gli investigatori in gioco (senza gli eliminati).
static func elenco() -> Array:
	return tutti().filter(func(s): return not s.get("eliminato", false))


## Chi puo' ancora partire per un'avventura: non i morti, non chi e' in
## manicomio per una follia permanente.
static func disponibili() -> Array:
	return elenco().filter(func(s): return not s.get("morto", false) and not s.get("follia_permanente", false))


static func tutti() -> Array:
	if not FileAccess.file_exists(FILE):
		return []
	var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if typeof(letto) != TYPE_ARRAY:
		return []
	# Le schede di prima non avevano un id: lo ricevono adesso, una volta.
	var cambiato: bool = false
	for s in letto:
		if str(s.get("id", "")).is_empty():
			s["id"] = Rete.nuovo_codice()
			cambiato = true
	if cambiato:
		_scrivi(letto)
	return letto


static func cerca(id: String) -> Dictionary:
	for s in tutti():
		if s.get("id", "") == id:
			return s
	return {}


## Salva (o aggiorna) una scheda e la restituisce con id e data.
static func salva(scheda: Dictionary) -> Dictionary:
	var copia: Dictionary = scheda.duplicate(true)
	if str(copia.get("id", "")).is_empty():
		copia["id"] = Rete.nuovo_codice()
	copia["aggiornato"] = Time.get_unix_time_from_system()
	var resto: Array = tutti().filter(func(s): return s.get("id", "") != copia["id"])
	resto.append(copia)
	_scrivi(resto)
	return copia


static func elimina(id: String) -> Dictionary:
	var segno: Dictionary = {"id": id, "eliminato": true, "aggiornato": Time.get_unix_time_from_system()}
	var resto: Array = tutti().filter(func(s): return s.get("id", "") != id)
	resto.append(segno)
	_scrivi(resto)
	return segno


## Unisce le schede di qui con quelle dell'archivio: per ogni id vince la
## copia aggiornata per ultima. Restituisce le schede da mandare online.
static func unisci(remote: Array) -> Array:
	var qui: Dictionary = {}
	for s in tutti():
		qui[s["id"]] = s
	var la: Dictionary = {}
	for s in remote:
		if typeof(s) == TYPE_DICTIONARY and not str(s.get("id", "")).is_empty():
			la[s["id"]] = s
	var da_mandare: Array = []
	var uniti: Array = []
	var ids: Array = qui.keys()
	for id in la:
		if not ids.has(id):
			ids.append(id)
	for id in ids:
		var a: Dictionary = qui.get(id, {})
		var b: Dictionary = la.get(id, {})
		if b.is_empty() or float(a.get("aggiornato", 0)) > float(b.get("aggiornato", 0)):
			uniti.append(a)
			da_mandare.append(a)
		else:
			uniti.append(b)
	_scrivi(uniti)
	return da_mandare


static func _scrivi(elenco_schede: Array) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(elenco_schede, "  "))
