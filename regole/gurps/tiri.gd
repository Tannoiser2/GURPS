class_name GurpsTiri
extends RefCounted
## GURPS 4a edizione (Lite): tutte le prove sono 3d6 sotto l'abilita'
## effettiva. Critici, margine, confronti rapidi, reazioni, probabilita'.

const DISASTRO := 0     # fallimento critico
const FALLIMENTO := 1
const SUCCESSO := 2
const CRITICO := 5      # successo critico

const NOMI := {0: "Fallimento critico", 1: "Fallimento", 2: "Successo", 5: "Successo critico"}

## Quante delle 216 combinazioni di 3d6 danno ogni somma.
const COMBINAZIONI := {3: 1, 4: 3, 5: 6, 6: 10, 7: 15, 8: 21, 9: 25, 10: 27, 11: 27, 12: 25, 13: 21, 14: 15, 15: 10, 16: 6, 17: 3, 18: 1}


static func tre_d6(dadi: Dadi) -> int:
	return dadi.d(6) + dadi.d(6) + dadi.d(6)


## Successo critico (B347): 3 o 4 sempre; 5 con abilita' effettiva 15+;
## 6 con abilita' effettiva 16+.
static func critico(tiro: int, abilita: int) -> bool:
	return tiro <= 4 or (tiro == 5 and abilita >= 15) or (tiro == 6 and abilita >= 16)


## Fallimento critico (B348): 18 sempre; 17 con abilita' effettiva 15 o meno;
## qualunque tiro che superi l'abilita' di 10 o piu'.
static func disastro(tiro: int, abilita: int) -> bool:
	return tiro >= 18 or (tiro == 17 and abilita <= 15) or tiro - abilita >= 10


## Il grado di un tiro. 17 e 18 falliscono sempre, 3 e 4 riescono sempre.
static func livello(tiro: int, abilita: int) -> int:
	if critico(tiro, abilita):
		return CRITICO
	if disastro(tiro, abilita):
		return DISASTRO
	if tiro >= 17 or tiro > abilita:
		return FALLIMENTO
	return SUCCESSO


static func nome_livello(l: int) -> String:
	return NOMI.get(l, "?")


## Una prova: abilita' di base piu' modificatori. Il margine e' quanto si e'
## riusciti (o falliti): abilita' effettiva meno tiro.
static func prova(dadi: Dadi, abilita: int, modificatore: int = 0) -> Dictionary:
	var effettiva: int = abilita + modificatore
	var tiro: int = tre_d6(dadi)
	var l: int = livello(tiro, effettiva)
	return {"tiro": tiro, "abilita": abilita, "modificatore": modificatore, "effettiva": effettiva,
		"livello": l, "riuscito": l >= SUCCESSO, "margine": effettiva - tiro}


## Confronto rapido (B348): ognuno tira; vince chi riesce quando l'altro
## fallisce, o chi riesce di piu'. Se falliscono entrambi o pareggiano, pari.
static func confronto(dadi: Dadi, abilita_a: int, abilita_b: int) -> Dictionary:
	var a: Dictionary = prova(dadi, abilita_a)
	var b: Dictionary = prova(dadi, abilita_b)
	var vincitore: String = ""
	if a["riuscito"] and not b["riuscito"]:
		vincitore = "a"
	elif b["riuscito"] and not a["riuscito"]:
		vincitore = "b"
	elif a["riuscito"] and b["riuscito"]:
		if a["margine"] > b["margine"]:
			vincitore = "a"
		elif b["margine"] > a["margine"]:
			vincitore = "b"
	return {"a": a, "b": b, "vincitore": vincitore, "scarto": a["margine"] - b["margine"]}


## Tiro di reazione (B560): 3d6 piu' i modificatori.
static func reazione(dadi: Dadi, modificatore: int = 0) -> Dictionary:
	var totale: int = tre_d6(dadi) + modificatore
	var esito: String
	if totale <= 0:
		esito = "disastrosa"
	elif totale <= 3:
		esito = "pessima"
	elif totale <= 6:
		esito = "cattiva"
	elif totale <= 9:
		esito = "scarsa"
	elif totale <= 12:
		esito = "neutrale"
	elif totale <= 15:
		esito = "buona"
	elif totale <= 18:
		esito = "molto buona"
	else:
		esito = "eccellente"
	return {"totale": totale, "esito": esito}


## Probabilita' (da 0 a 1) di riuscire con un'abilita' effettiva, critici
## compresi: con 3 si riesce comunque (3 e 4), con 17 o piu' si fallisce col 17.
static func probabilita(abilita: int) -> float:
	var riusciti: int = 0
	for somma in COMBINAZIONI:
		if livello(somma, abilita) >= SUCCESSO:
			riusciti += COMBINAZIONI[somma]
	return riusciti / 216.0


## Danno: formule "2d", "1d+2", "2d-1", "3d6", "4".
static func danno(dadi: Dadi, formula: String) -> int:
	var f: String = formula.strip_edges().to_lower().replace(" ", "")
	var modificatore: int = 0
	var corpo: String = f
	var segno: int = maxi(f.rfind("+"), f.rfind("-"))
	if segno > 0:
		modificatore = int(f.substr(segno))
		corpo = f.substr(0, segno)
	var totale: int = 0
	if corpo.contains("d"):
		var parti: PackedStringArray = corpo.split("d")
		var quanti: int = int(parti[0]) if not parti[0].is_empty() else 1
		var facce: int = int(parti[1]) if parti.size() > 1 and not parti[1].is_empty() else 6
		for i in range(quanti):
			totale += dadi.d(facce)
	else:
		totale = int(corpo)
	return maxi(0, totale + modificatore)
