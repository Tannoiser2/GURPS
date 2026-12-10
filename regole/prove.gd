class_name Prove
extends RefCounted
## Tiri abilita', gradi di successo, tiri forzati, Fortuna e tiri contrastati.

const DISASTRO := 0
const FALLIMENTO := 1
const NORMALE := 2
const ARDUO := 3
const ESTREMO := 4
const CRITICO := 5

const NOMI := {
	0: "Disastro", 1: "Fallimento", 2: "Successo Normale",
	3: "Successo Arduo", 4: "Successo Estremo", 5: "Successo Critico",
}
const NOMI_GURPS := {
	0: "Fallimento critico", 1: "Fallimento", 2: "Successo",
	3: "Successo netto", 4: "Successo pieno", 5: "Successo critico",
}

## Il sistema di regole: "d100" (Il Richiamo di Cthulhu) o "gurps" (3d6
## sotto l'abilita'). Lo decide l'ambientazione caricata (Ambientazione.carica).
static var sistema: String = "d100"
## GURPS: la difficolta' e' un modificatore all'abilita'; i dadi bonus e
## penalita' valgono +2 e -2 l'uno.
const MOD_GURPS := {NORMALE: 0, ARDUO: -4, ESTREMO: -8}
const DADO_GURPS := 2


static func gurps() -> bool:
	return sistema == "gurps"


## Soglia da non superare per la difficolta' richiesta.
static func soglia(valore: int, difficolta: int = NORMALE) -> int:
	if gurps():
		return valore + int(MOD_GURPS.get(difficolta, 0))
	match difficolta:
		ARDUO:
			return valore / 2
		ESTREMO:
			return valore / 5
	return valore


## Grado di successo di un tiro. Il disastro e' 100, oppure 96-100 quando
## la soglia richiesta e' sotto 50. L'1 e' sempre un successo critico.
static func livello(tiro: int, valore: int, difficolta: int = NORMALE) -> int:
	if gurps():
		# 3d6 sotto l'abilita' effettiva; il margine dice quanto bene:
		# 5 o piu' vale un successo "netto", 10 o piu' "pieno".
		var effettiva: int = soglia(valore, difficolta)
		var g: int = GurpsTiri.livello(tiro, effettiva)
		if g == GurpsTiri.SUCCESSO:
			var margine: int = effettiva - tiro
			return ESTREMO if margine >= 10 else (ARDUO if margine >= 5 else NORMALE)
		return {GurpsTiri.CRITICO: CRITICO, GurpsTiri.DISASTRO: DISASTRO}.get(g, FALLIMENTO)
	if tiro == 1:
		return CRITICO
	if tiro == 100 or (soglia(valore, difficolta) < 50 and tiro >= 96):
		return DISASTRO
	if tiro <= valore / 5:
		return ESTREMO
	if tiro <= valore / 2:
		return ARDUO
	if tiro <= valore:
		return NORMALE
	return FALLIMENTO


static func nome_livello(l: int) -> String:
	return (NOMI_GURPS if gurps() else NOMI).get(l, "?")


static func tiro_abilita(dadi: Dadi, valore: int, difficolta: int = NORMALE, bonus: int = 0, penalita: int = 0) -> Dictionary:
	if gurps():
		var tre: Array = [dadi.d(6), dadi.d(6), dadi.d(6)]
		var effettivo: int = valore + (bonus - penalita) * DADO_GURPS
		return _componi({"valore": tre[0] + tre[1] + tre[2], "dadi": tre}, effettivo, difficolta, bonus, penalita)
	var lancio: Dictionary = dadi.d100(bonus, penalita)
	return _componi(lancio, valore, difficolta, bonus, penalita)


static func _componi(lancio: Dictionary, valore: int, difficolta: int, bonus: int, penalita: int) -> Dictionary:
	var tiro: int = lancio["valore"]
	var l: int = livello(tiro, valore, difficolta)
	# In GURPS la difficolta' e' gia' nel modificatore: basta riuscire.
	var riuscito: bool = l >= (NORMALE if gurps() else difficolta)
	var s: int = soglia(valore, difficolta)
	var fortuna: int = 0
	if not riuscito and l != DISASTRO and s >= 1 and not gurps():
		fortuna = tiro - s
	return {
		"tiro": tiro, "valore": valore, "difficolta": difficolta, "soglia": s,
		"livello": l, "riuscito": riuscito, "lancio": lancio,
		"bonus": bonus, "penalita": penalita,
		"forzato": false, "fortuna_spesa": 0, "fortuna_necessaria": fortuna,
		"conseguenze": false,
	}


## Un tiro fallito si puo' forzare una volta sola, se non e' stata spesa Fortuna.
static func forzabile(risultato: Dictionary) -> bool:
	if gurps():
		return false
	return not risultato["riuscito"] and not risultato["forzato"] and risultato["fortuna_spesa"] == 0


## Tiro forzato: secondo tentativo. Se fallisce, "conseguenze" e' vero
## e il Custode puo' infliggere l'esito peggiore annunciato.
static func forza(dadi: Dadi, precedente: Dictionary) -> Dictionary:
	if not forzabile(precedente):
		return precedente
	var nuovo: Dictionary = tiro_abilita(dadi, precedente["valore"], precedente["difficolta"], precedente["bonus"], precedente["penalita"])
	nuovo["forzato"] = true
	nuovo["fortuna_necessaria"] = 0
	nuovo["conseguenze"] = not nuovo["riuscito"]
	return nuovo


## Spesa di Fortuna per trasformare un fallimento in successo (un punto per
## punto). Non vale su disastri, tiri forzati, tiri Fortuna, Sanita' e danni.
static func spendi_fortuna(risultato: Dictionary, investigatore: Investigatore) -> bool:
	var costo: int = risultato["fortuna_necessaria"]
	if costo <= 0 or risultato["forzato"] or risultato["riuscito"]:
		return false
	if investigatore.fortuna < costo:
		return false
	investigatore.fortuna -= costo
	risultato["tiro"] = risultato["soglia"]
	risultato["livello"] = risultato["difficolta"]
	risultato["riuscito"] = true
	risultato["fortuna_spesa"] = costo
	risultato["fortuna_necessaria"] = 0
	return true


## Tiro Fortuna: non si puo' forzare ne' modificare con la Fortuna.
static func tiro_fortuna(dadi: Dadi, investigatore: Investigatore) -> Dictionary:
	# In GURPS non c'e' la caratteristica Fortuna: e' un tiro su 10 (una
	# volta su due), meglio col vantaggio Fortuna (valore piu' alto).
	var r: Dictionary = tiro_abilita(dadi, investigatore.fortuna if not gurps() else maxi(investigatore.fortuna, 10))
	r["forzato"] = true
	r["fortuna_necessaria"] = 0
	return r


## Tiro Fortuna di gruppo: tira chi ha la Fortuna piu' bassa tra i presenti.
static func tiro_fortuna_gruppo(dadi: Dadi, presenti: Array) -> Dictionary:
	var peggiore: Investigatore = presenti[0]
	for inv in presenti:
		if inv.fortuna < peggiore.fortuna:
			peggiore = inv
	var r: Dictionary = tiro_fortuna(dadi, peggiore)
	r["chi"] = peggiore.nome
	return r


## Tiro contrastato: vince il grado migliore; a parita' il valore piu' alto;
## se anche i valori sono pari, si tira 1D100 e vince il piu' basso.
static func contrastato(dadi: Dadi, valore_a: int, valore_b: int, mod_a: Dictionary = {}, mod_b: Dictionary = {}) -> Dictionary:
	var a: Dictionary = tiro_abilita(dadi, valore_a, NORMALE, mod_a.get("bonus", 0), mod_a.get("penalita", 0))
	var b: Dictionary = tiro_abilita(dadi, valore_b, NORMALE, mod_b.get("bonus", 0), mod_b.get("penalita", 0))
	if gurps():
		# Confronto rapido (B348): vince chi riesce di piu'; se nessuno dei
		# due riesce, o pari margine, resta com'era (vince chi si difende, b).
		var ma: int = int(a["soglia"]) - int(a["tiro"])
		var mb: int = int(b["soglia"]) - int(b["tiro"])
		var vince_a: bool = a["riuscito"] and (not b["riuscito"] or ma > mb)
		return {"a": a, "b": b, "vincitore": "a" if vince_a else "b", "spareggio": []}
	var la: int = _grado_contrasto(a["livello"])
	var lb: int = _grado_contrasto(b["livello"])
	var vincitore: String = ""
	var spareggio: Array = []
	if la > lb:
		vincitore = "a"
	elif lb > la:
		vincitore = "b"
	elif valore_a > valore_b:
		vincitore = "a"
	elif valore_b > valore_a:
		vincitore = "b"
	else:
		while vincitore.is_empty():
			var ra: int = dadi.d100()["valore"]
			var rb: int = dadi.d100()["valore"]
			spareggio.append([ra, rb])
			if ra < rb:
				vincitore = "a"
			elif rb < ra:
				vincitore = "b"
	return {"a": a, "b": b, "vincitore": vincitore, "spareggio": spareggio}


## Nei confronti disastro e fallimento valgono uguale: nessuno dei due riesce.
static func _grado_contrasto(l: int) -> int:
	return FALLIMENTO if l == DISASTRO else l


## La probabilita' (da 0 a 1) di un tiro riuscito: d100 sotto la soglia della
## difficolta', con dadi bonus (le decine piu' basse) o penalita' (le piu' alte).
static func probabilita(valore: int, difficolta: int = NORMALE, bonus: int = 0, penalita: int = 0) -> float:
	if gurps():
		return GurpsTiri.probabilita(soglia(valore, difficolta) + (bonus - penalita) * DADO_GURPS)
	var netto: int = clampi(bonus - penalita, -2, 2)
	var dadi_decine: int = 1 + absi(netto)
	var riusciti: float = 0.0
	var totali: float = 0.0
	for unita in range(10):
		# Tutte le combinazioni delle decine: 10, 100 o 1000.
		var combinazioni: int = int(pow(10, dadi_decine))
		for c in range(combinazioni):
			var scelta: int = -1
			var resto: int = c
			for _d in range(dadi_decine):
				var decina: int = resto % 10
				resto /= 10
				# 00 con 0 fa 100: la decina "0" con unita' 0 vale 10 decine.
				var peso: int = 10 if decina == 0 and unita == 0 else decina
				if scelta < 0 or (netto > 0 and peso < scelta) or (netto < 0 and peso > scelta):
					scelta = peso
			var tiro: int = scelta * 10 + unita
			totali += 1.0
			if livello(tiro, valore, difficolta) >= difficolta:
				riusciti += 1.0
	return riusciti / totali if totali > 0.0 else 0.0
