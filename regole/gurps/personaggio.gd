class_name GurpsPersonaggio
extends RefCounted
## Un personaggio GURPS 4a ed. (Lite): attributi, caratteristiche secondarie,
## abilita' comprate con i punti, danno base, stato di salute.

## Costo in punti per livello sopra o sotto 10 (B14-B17).
const COSTO_ATTRIBUTO := {"ST": 10, "DX": 20, "IQ": 20, "HT": 10}
const COSTO_SECONDARIA := {"PF": 2, "Vol": 5, "Per": 5, "PA": 3, "Movimento": 5}

## Danno base per la Forza: [spinta, fendente] come [dadi, modificatore] (B16).
const DANNO_BASE := {
	1: [[1, -6], [1, -5]], 2: [[1, -6], [1, -5]], 3: [[1, -5], [1, -4]], 4: [[1, -5], [1, -4]],
	5: [[1, -4], [1, -3]], 6: [[1, -4], [1, -3]], 7: [[1, -3], [1, -2]], 8: [[1, -3], [1, -2]],
	9: [[1, -2], [1, -1]], 10: [[1, -2], [1, 0]], 11: [[1, -1], [1, 1]], 12: [[1, -1], [1, 2]],
	13: [[1, 0], [2, -1]], 14: [[1, 0], [2, 0]], 15: [[1, 1], [2, 1]], 16: [[1, 1], [2, 2]],
	17: [[1, 2], [3, -1]], 18: [[1, 2], [3, 0]], 19: [[2, -1], [3, 1]], 20: [[2, -1], [3, 2]],
	21: [[2, 0], [4, -1]], 22: [[2, 0], [4, 0]], 23: [[2, 1], [4, 1]], 24: [[2, 1], [4, 2]],
	25: [[2, 2], [5, -1]], 26: [[2, 2], [5, 0]], 27: [[3, -1], [5, 1]], 28: [[3, -1], [5, 1]],
	29: [[3, 0], [5, 2]], 30: [[3, 0], [5, 2]],
}

## Livello relativo all'attributo con 1 punto speso, per difficolta' (B170).
const BASE_DIFFICOLTA := {"F": 0, "M": -1, "D": -2, "MD": -3}
## Predefinito senza addestramento: attributo meno questo (B173).
const PREDEFINITO := {"F": 4, "M": 5, "D": 6}

var nome: String = ""
var ST: int = 10
var DX: int = 10
var IQ: int = 10
var HT: int = 10
## Comprati in piu' (o in meno) rispetto al valore base.
var extra := {"PF": 0, "Vol": 0, "Per": 0, "PA": 0, "Velocita_quarti": 0, "Movimento": 0}
## nome abilita' -> punti spesi
var abilita_punti: Dictionary = {}
var vantaggi: Array = []      # [{"nome", "punti", "livello"}]
var svantaggi: Array = []
var rd: int = 0               # resistenza al danno dell'armatura

# Stato
var pf: int = 10
var pa: int = 10
var shock: int = 0
var stordito: bool = false
var a_terra: bool = false
var svenuto: bool = false
var morto: bool = false


static func crea(dati: Dictionary) -> GurpsPersonaggio:
	var p := GurpsPersonaggio.new()
	p.nome = str(dati.get("nome", ""))
	var att: Dictionary = dati.get("attributi", {})
	p.ST = int(att.get("ST", 10))
	p.DX = int(att.get("DX", 10))
	p.IQ = int(att.get("IQ", 10))
	p.HT = int(att.get("HT", 10))
	for k in p.extra:
		p.extra[k] = int(dati.get("extra", {}).get(k, 0))
	for k in dati.get("abilita", {}):
		p.abilita_punti[k] = int(dati["abilita"][k])
	p.vantaggi = dati.get("vantaggi", []).duplicate(true)
	p.svantaggi = dati.get("svantaggi", []).duplicate(true)
	p.rd = int(dati.get("rd", 0))
	p.pf = p.pf_max()
	p.pa = p.pa_max()
	return p


# --- Caratteristiche secondarie (B15-B17) ----------------------------------

func pf_max() -> int:
	return ST + int(extra["PF"])

func volonta() -> int:
	return IQ + int(extra["Vol"])

func percezione() -> int:
	return IQ + int(extra["Per"])

func pa_max() -> int:
	return HT + int(extra["PA"])

## Velocita' di base: (HT + DX) / 4, comprabile a quarti.
func velocita() -> float:
	return (HT + DX) / 4.0 + int(extra["Velocita_quarti"]) * 0.25

func movimento() -> int:
	return int(floor(velocita())) + int(extra["Movimento"])

## Sollevamento base in libbre: ST x ST / 5.
func sollevamento() -> float:
	return ST * ST / 5.0

func schivata() -> int:
	return int(floor(velocita())) + 3

func attributo(nome_attributo: String) -> int:
	match nome_attributo:
		"ST": return ST
		"DX": return DX
		"IQ": return IQ
		"HT": return HT
		"Vol": return volonta()
		"Per": return percezione()
	return 10


## Il danno base: "spinta" o "fendente", come formula ("1d-2", "2d+1").
func danno_base(tipo: String) -> String:
	var riga: Array = DANNO_BASE[clampi(ST, 1, 30)][0 if tipo == "spinta" else 1]
	return _formula(riga[0], riga[1])


static func _formula(dadi: int, mod: int) -> String:
	return "%dd%s" % [dadi, ("+%d" % mod) if mod > 0 else (str(mod) if mod < 0 else "")]


## "sw+2", "thr-1", "fend+1", "spinta": la formula in dadi per questa Forza.
func risolvi_danno(formula: String) -> String:
	var f: String = formula.strip_edges().to_lower().replace(" ", "")
	for codice in [["thr", 0], ["spinta", 0], ["sw", 1], ["fend", 1], ["fendente", 1]]:
		if f.begins_with(codice[0]):
			var resto: String = f.substr(codice[0].length())
			if codice[0] == "fend" and resto.begins_with("ente"):
				continue
			var riga: Array = DANNO_BASE[clampi(ST, 1, 30)][codice[1]]
			return _formula(riga[0], riga[1] + (int(resto) if not resto.is_empty() else 0))
	return formula


# --- Abilita' (B170-B174) ---------------------------------------------------

## Il livello relativo all'attributo per i punti spesi: 1 punto = base,
## 2 = +1, 4 = +2, poi +1 ogni 4 punti.
static func relativo(difficolta: String, punti: int) -> int:
	var base: int = BASE_DIFFICOLTA.get(difficolta, -1)
	if punti <= 0:
		return -99
	if punti == 1:
		return base
	if punti < 4:
		return base + 1
	return base + 2 + (punti - 4) / 4


## Il livello di un'abilita' secondo la sua definizione nell'ambientazione:
## {"attributo": "DX", "difficolta": "M", "predefinito": true}. Senza punti
## si usa il predefinito (attributo -4/-5/-6), se c'e'; altrimenti 0 (non si puo').
func livello_abilita(nome_abilita: String, definizione: Dictionary) -> int:
	var attr: int = attributo(str(definizione.get("attributo", "IQ")))
	var diff: String = str(definizione.get("difficolta", "M"))
	var punti: int = int(abilita_punti.get(nome_abilita, 0))
	if punti > 0:
		return attr + relativo(diff, punti)
	if definizione.get("predefinito", true) and PREDEFINITO.has(diff):
		return attr - PREDEFINITO[diff]
	return 0


# --- Punti personaggio ------------------------------------------------------

func punti_attributi() -> int:
	return (ST - 10) * 10 + (DX - 10) * 20 + (IQ - 10) * 20 + (HT - 10) * 10


func punti_secondarie() -> int:
	return int(extra["PF"]) * 2 + int(extra["Vol"]) * 5 + int(extra["Per"]) * 5 + int(extra["PA"]) * 3 \
		+ int(extra["Velocita_quarti"]) * 5 + int(extra["Movimento"]) * 5


func punti_totali() -> int:
	var t: int = punti_attributi() + punti_secondarie()
	for k in abilita_punti:
		t += int(abilita_punti[k])
	for v in vantaggi:
		t += int(v.get("punti", 0))
	for s in svantaggi:
		t += int(s.get("punti", 0))
	return t


# --- Salute -----------------------------------------------------------------

func puo_agire() -> bool:
	return not morto and not svenuto and not stordito


func in_dizionario() -> Dictionary:
	return {"nome": nome, "attributi": {"ST": ST, "DX": DX, "IQ": IQ, "HT": HT}, "extra": extra.duplicate(),
		"abilita": abilita_punti.duplicate(), "vantaggi": vantaggi.duplicate(true), "svantaggi": svantaggi.duplicate(true), "rd": rd,
		"stato": {"pf": pf, "pa": pa, "shock": shock, "stordito": stordito, "a_terra": a_terra, "svenuto": svenuto, "morto": morto}}


static func da_dizionario(d: Dictionary) -> GurpsPersonaggio:
	var p: GurpsPersonaggio = crea(d)
	var s: Dictionary = d.get("stato", {})
	p.pf = int(s.get("pf", p.pf))
	p.pa = int(s.get("pa", p.pa))
	p.shock = int(s.get("shock", 0))
	p.stordito = bool(s.get("stordito", false))
	p.a_terra = bool(s.get("a_terra", false))
	p.svenuto = bool(s.get("svenuto", false))
	p.morto = bool(s.get("morto", false))
	return p
