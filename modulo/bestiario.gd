class_name Bestiario
extends RefCounted
## Il bestiario privato del Custode: le illustrazioni dei mostri, caricate una
## volta nella biblioteca (uno zip con bestiario.json e le immagini). Quando
## si gioca un modulo, le creature senza illustrazione ricevono quella della
## voce del bestiario che il loro nome contiene, oppure quella indicata con
## "bestiario": "<id>".


## Da uno zip gia' aperto (i suoi file per percorso): {"indice": {id: {"nome"}},
## "immagini": {id: PackedByteArray}}, oppure {} se non e' un bestiario.
static func da_file(file: Dictionary) -> Dictionary:
	var percorso_indice: String = ""
	for nome in file:
		if str(nome).get_file() == "bestiario.json":
			percorso_indice = nome
	if percorso_indice.is_empty():
		return {}
	var dati: Variant = JSON.parse_string((file[percorso_indice] as PackedByteArray).get_string_from_utf8())
	if typeof(dati) != TYPE_DICTIONARY:
		return {}
	var cartella: String = percorso_indice.get_base_dir()
	var indice: Dictionary = {}
	var immagini: Dictionary = {}
	for id in dati:
		var voce: Dictionary = dati[id] if typeof(dati[id]) == TYPE_DICTIONARY else {}
		var nome_file: String = cartella.path_join(str(voce.get("file", "%s.jpg" % id))) if not cartella.is_empty() else str(voce.get("file", "%s.jpg" % id))
		if not file.has(nome_file):
			continue
		var chiave: String = Rete.chiave_valida(str(id))
		indice[chiave] = {"nome": str(voce.get("nome", id))}
		immagini[chiave] = file[nome_file]
	return {"indice": indice, "immagini": immagini} if not indice.is_empty() else {}


## La voce del bestiario per un nome di creatura: la piu' lunga il cui nome
## compare nel nome della creatura (senza maiuscole), oppure "".
static func trova(indice: Dictionary, nome: String) -> String:
	var cercato: String = nome.to_lower()
	var migliore: String = ""
	for id in indice:
		var voce: String = str(indice[id].get("nome", "")).to_lower()
		if voce.length() < 3 or not cercato.contains(voce):
			continue
		if migliore.is_empty() or voce.length() > str(indice[migliore]["nome"]).length():
			migliore = id
	return migliore


## Aggiunge al pacchetto le illustrazioni delle creature che non ne hanno.
## Restituisce quante ne ha aggiunte.
static func arricchisci(p: Pacchetto, rete: Rete) -> int:
	var creature: Dictionary = p.avventura.get("creature", {})
	if creature.is_empty():
		return 0
	var indice: Dictionary = await rete.indice_bestiario()
	if indice.is_empty():
		return 0
	var aggiunte: int = 0
	for id_tipo in creature:
		var c: Dictionary = creature[id_tipo]
		if not str(c.get("ritratto", "")).is_empty() and p.file.has(str(c["ritratto"])):
			continue
		var voce: String = str(c.get("bestiario", ""))
		if not indice.has(voce):
			voce = trova(indice, str(c.get("nome", id_tipo)))
		if voce.is_empty():
			continue
		var byte: PackedByteArray = await rete.immagine_bestiario(voce)
		if byte.is_empty():
			continue
		var percorso: String = "immagini/mostri/%s.jpg" % voce
		p.file[percorso] = byte
		c["ritratto"] = percorso
		aggiunte += 1
	return aggiunte
