class_name Ambientazione
extends RefCounted
## Dati di un'ambientazione: abilita' base, armi e regole opzionali attive.
## Cambiando il file JSON lo stesso motore regge altri generi.

var dati: Dictionary = {}


static func carica(percorso: String) -> Ambientazione:
	var a := Ambientazione.new()
	var testo: String = FileAccess.get_file_as_string(percorso)
	var letto: Variant = JSON.parse_string(testo)
	if typeof(letto) == TYPE_DICTIONARY:
		a.dati = letto
	# Il sistema di regole vale per tutte le prove della partita.
	Prove.sistema = str(a.dati.get("sistema", "d100"))
	return a


func gurps() -> bool:
	return str(dati.get("sistema", "d100")) == "gurps"


func regola(nome: String, predefinito: Variant = false) -> Variant:
	return dati.get("regole", {}).get(nome, predefinito)


func arma(id: String) -> Dictionary:
	return dati.get("armi", {}).get(id, {})


## L'arma che corrisponde a un oggetto della scheda ("Revolver .38",
## "Coltello da caccia"...), dal catalogo dell'ambientazione. {} se non e' un'arma.
func arma_per_nome(nome: String) -> Dictionary:
	var basso: String = nome.to_lower()
	for voce in dati.get("catalogo_armi", []):
		for parola in voce.get("cerca", []):
			if (_parola_intera(basso, str(parola)) if gurps() else basso.contains(str(parola))):
				var arma: Dictionary = voce["arma"].duplicate()
				arma["nome"] = nome
				return arma
	return {}


## "ascia" in "Ascia da guerra", non in "Fascia".
static func _parola_intera(testo: String, parola: String) -> bool:
	var i: int = testo.find(parola)
	while i >= 0:
		var prima: String = testo.substr(i - 1, 1) if i > 0 else " "
		var dopo: String = testo.substr(i + parola.length(), 1) if i + parola.length() < testo.length() else " "
		if prima.to_upper() == prima and dopo.to_upper() == dopo:
			return true
		i = testo.find(parola, i + 1)
	return false


func abilita_base() -> Dictionary:
	return dati.get("abilita", {})


func episodio_follia(numero: int) -> String:
	var elenco: Array = dati.get("episodi_follia", [])
	if numero >= 1 and numero <= elenco.size():
		return elenco[numero - 1]
	return ""
