class_name Archivio
extends RefCounted
## Il ponte tra questo dispositivo e l'archivio online del giocatore:
## investigatori (con quello che e' successo loro) e partita in solitaria.
## Senza collegamento tutto continua a funzionare in locale.


## Mette d'accordo investigatori e partita salvata con l'archivio online.
## Restituisce true se l'archivio ha risposto.
static func sincronizza(rete: Rete, salvataggio: String) -> bool:
	if rete == null or not rete.configurata():
		return false
	var remoto: Dictionary = await rete.investigatori_archivio()
	if not remoto.get("ok", false):
		return false
	for scheda in Schedario.unisci(remoto["schede"]):
		await rete.salva_investigatore_archivio(scheda)
	# La partita in solitaria: vince la piu' recente.
	var qui: Dictionary = _leggi(salvataggio)
	var la: Dictionary = await rete.partita_archivio()
	var t_qui: float = float(qui.get("aggiornato", 0))
	var t_la: float = float(la.get("aggiornato", 0))
	if not la.is_empty() and t_la > t_qui:
		if la.get("finita", false):
			if FileAccess.file_exists(salvataggio):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(salvataggio))
		else:
			var f := FileAccess.open(salvataggio, FileAccess.WRITE)
			if f != null:
				f.store_string(JSON.stringify(la))
	elif not qui.is_empty() and t_qui > t_la:
		await rete.salva_partita_archivio(per_archivio(qui))
	return true


## La partita da mandare online: solo le ultime pagine del racconto.
static func per_archivio(stato: Dictionary) -> Dictionary:
	var copia: Dictionary = stato.duplicate()
	var pagine: Array = copia.get("pagine", [])
	copia["pagine"] = pagine.slice(maxi(0, pagine.size() - 40))
	return copia


## Alla fine di un'avventura gli investigatori creati tornano nello
## schedario con quello che hanno imparato e perso. Ciascun dispositivo
## salva solo i propri: quelli che ha nello schedario o del suo archivio.
## Restituisce le schede aggiornate (da mandare anche online).
static func riporta(partita: Partita, mio_archivio: String, salva_pregenerati: bool = false) -> Array:
	var salvate: Array = []
	var campagna: bool = not partita.avventura.get("campagna", {}).is_empty()
	for inv in partita.gruppo:
		# In una campagna anche i pregenerati diventano investigatori tuoi:
		# il capitolo dopo li ritrovi come li hai lasciati.
		if campagna and salva_pregenerati and not inv.creato and inv.id.is_empty():
			inv.creato = true
			inv.id = Rete.nuovo_codice()
			inv.archivio = mio_archivio
			var nuova: Dictionary = inv.in_dizionario()
			nuova["avventure"] = [str(partita.avventura.get("titolo", ""))]
			salvate.append(Schedario.salva(nuova))
			continue
		if not inv.creato or inv.id.is_empty():
			continue
		var prima: Dictionary = Schedario.cerca(inv.id)
		if prima.get("eliminato", false):
			continue
		if prima.is_empty() and (mio_archivio.is_empty() or inv.archivio != mio_archivio):
			continue
		var scheda: Dictionary = prima.duplicate(true)
		scheda.merge(inv.in_dizionario(), true)
		scheda.erase("eliminato")
		# Il ricordo delle avventure vissute.
		var vissute: Array = scheda.get("avventure", []).duplicate()
		var titolo: String = str(partita.avventura.get("titolo", ""))
		if not titolo.is_empty() and not vissute.has(titolo):
			vissute.append(titolo)
		scheda["avventure"] = vissute
		salvate.append(Schedario.salva(scheda))
	return salvate


static func _leggi(percorso: String) -> Dictionary:
	if not FileAccess.file_exists(percorso):
		return {}
	var letto: Variant = JSON.parse_string(FileAccess.get_file_as_string(percorso))
	return letto if typeof(letto) == TYPE_DICTIONARY else {}
