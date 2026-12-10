class_name Pedine
## Pedine viste dall'alto e figure per il ritratto, scelte dalla professione.
## Le immagini sono di Stefano: valgono per tutti i moduli.

const TOKEN := {
	"Giornalista": "taccuino", "Autore": "taccuino",
	"Artista": "tavolozza", "Musicista": "tavolozza", "Intrattenitore": "tavolozza",
	"Investigatore Privato": "pistola", "Investigatore di Polizia": "pistola", "Ufficiale di Polizia": "pistola", "Criminale": "pistola",
	"Antiquario": "cassetta", "Bibliotecario": "cassetta", "Dilettante": "cassetta",
	"Clero, Persona del": "crocifisso", "Missionario": "crocifisso", "Fanatico": "crocifisso",
	"Contadino": "secchio", "Membro della Tribù": "secchio",
	"Dottore in Medicina": "medico", "Professore": "professore", "Parapsicologo": "professore",
	"Soldato": "soldato", "Ufficiale Militare": "soldato", "Avvocato": "avvocato", "Ingegnere": "avvocato",
	"Pilota": "pilota", "Atleta": "atleta",
}

## Tutte le pedine, nell'ordine in cui si sfogliano nella creazione.
const TUTTE := ["taccuino", "giornalista_donna", "tavolozza", "artista_donna", "pistola", "investigatrice",
	"cassetta", "professore", "professoressa", "medico", "medico_donna", "crocifisso", "secchio",
	"avvocato", "soldato", "pilota", "aviatrice", "atleta"]

const FIGURA := {
	"Antiquario": "antiquario", "Dilettante": "archeologo",
	"Artista": "pittore", "Musicista": "pittore", "Intrattenitore": "pittore",
	"Bibliotecario": "bibliotecario", "Avvocato": "bibliotecario", "Autore": "bibliotecario",
	"Investigatore Privato": "ispettore", "Investigatore di Polizia": "ispettore", "Ufficiale di Polizia": "ispettore", "Giornalista": "archeologo",
	"Criminale": "criminale",
	"Professore": "professore", "Ingegnere": "professore",
	"Parapsicologo": "parapsicologo",
	"Dottore in Medicina": "biologo", "Pilota": "biologo", "Soldato": "biologo", "Ufficiale Militare": "biologo",
}

## Le professioni dei moduli non sempre sono quelle del manuale
## ("Agente Federale", "Mercante di Antichità"): si cerca una parola chiave.
const PAROLE_TOKEN := [
	["investigatric|detective donna", "investigatrice"],
	["aviatric", "aviatrice"],
	["infermier|dottoressa", "medico_donna"],
	["attric|artista donna", "artista_donna"],
	["professoress|studios|bibliotecaria", "professoressa"],
	["medic|dottor|chirurg", "medico"],
	["professor|docente|scienz|parapsicolog|fisic|matemat", "professore"],
	["soldat|militar|ufficiale", "soldato"],
	["avvocat|ingegner|notai", "avvocato"],
	["pilota|aviat", "pilota"],
	["atlet|sport|pugil", "atleta"],
	["agente|polizi|investigat|detective|ispettore|federale|criminal|gangster|soldato|militare", "pistola"],
	["antic|antiqu|mercante|biblio|collezion|dilettant", "cassetta"],
	["giornal|reporter|scritt|autor", "taccuino"],
	["artist|pittor|music|attor|attric", "tavolozza"],
	["prete|clero|revere|suora|missionar|fanatic", "crocifisso"],
	["contadin|fattor|giardin|guida dei boschi|meccanic", "secchio"],
]
const PAROLE_FIGURA := [
	["agente|polizi|investigat|detective|ispettore|federale", "ispettore"],
	["giornal|reporter", "archeologo"],
	["gangster|criminal", "criminale"],
	["antic|antiqu|mercante|collezion", "antiquario"],
	["professor|docente|ingegner|fisic|matemat", "professore"],
	["parapsicolog|occult|medium", "parapsicologo"],
	["medic|dottor|infermier|biolog|scienz|soldato|militare|aviat|pilota|guida|meccanic", "biologo"],
	["biblio|avvocat|scritt|autor", "bibliotecario"],
	["artist|pittor|music|attor|attric", "pittore"],
	["dilettant|archeolog|esplorat", "archeologo"],
]

static var _cache: Dictionary = {}


static func _cerca(professione: String, esatte: Dictionary, parole: Array) -> String:
	if esatte.has(professione):
		return esatte[professione]
	var p: String = professione.to_lower()
	for voce in parole:
		for parola in str(voce[0]).split("|"):
			if p.contains(parola):
				return voce[1]
	return ""


static func _carica(percorso: String) -> Texture2D:
	if not _cache.has(percorso):
		_cache[percorso] = load(percorso) if ResourceLoader.exists(percorso) else null
	return _cache[percorso]


## La pedina di un investigatore: quella scelta, se c'e', se no dalla professione.
static func di(inv: Investigatore) -> Texture2D:
	if not inv.pedina.is_empty():
		var scelta: Texture2D = immagine(inv.pedina)
		if scelta != null:
			return scelta
	return token(inv.professione)


static func immagine(nome: String) -> Texture2D:
	return _carica("res://interfaccia/immagini/pedine/%s.png" % nome)


## Il nome della pedina che toccherebbe a questa professione.
static func nome_per(professione: String) -> String:
	return _cerca(professione, TOKEN, PAROLE_TOKEN)


## La pedina dall'alto per questa professione, null se non c'e'.
static func token(professione: String) -> Texture2D:
	var nome: String = _cerca(professione, TOKEN, PAROLE_TOKEN)
	return null if nome.is_empty() else _carica("res://interfaccia/immagini/pedine/%s.png" % nome)


## Una figura (testa e spalle) per chi non ha foto ne' ritratto.
static func figura(professione: String) -> Texture2D:
	var nome: String = _cerca(professione, FIGURA, PAROLE_FIGURA)
	return null if nome.is_empty() else _carica("res://interfaccia/immagini/figure/%s.jpg" % nome)
