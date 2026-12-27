class_name Difese
extends RefCounted
## Chi le armi comuni non feriscono, e chi si rimargina. Nella creatura, sotto
## "speciali":
##   "danni": {natura: effetto} con natura fra NATURE ed effetto "niente",
##            "uno" (1 punto a colpo), "minimo" (il minimo dei dadi), "meta", "pieno", "doppio"
##   "rigenera": 2 oppure "1D6", Punti Ferita a ogni round
##   "rigenera_ferma": ["fuoco"], le ferite che per quel round lo impediscono
## La natura di un'arma si capisce dal nome e dal tipo; "natura" sull'arma la decide.

const NATURE := ["comuni", "mischia", "proiettile", "trafigge", "taglio", "contundente", "fuoco", "elettrico", "esplosione", "acido", "freddo", "acqua", "luce", "argento", "magia"]
## Queste non sono armi comuni: fanno danno pieno, se la creatura non dice altro.
const FUORI_DAL_COMUNE := ["fuoco", "elettrico", "esplosione", "acido", "freddo", "acqua", "luce", "magia"]
const PAROLE := {
	"fuoco": "fiamm|incendiar|molotov|tizzone|torcia accesa|torcia infuocata|infuocat|\\bdi fuoco\\b|olio bollente|napalm|fyre",
	"elettrico": "fulmin|elettrific|scarica elettrica|taser|tesla",
	"esplosione": "dinamit|granata|bomba|esplosiv|candelotto|tritolo|nitroglicerin",
	"acido": "\\bacid|vetriolo",
	"acqua": "estintore|acqua santa|idrante",
	"argento": "argent",
	"magia": "magic|incantat|benedett|consacrat|stregat",
}
const NOMI_NATURE := {"comuni": "le armi comuni", "mischia": "le armi da mischia", "proiettile": "i proiettili", "trafigge": "le armi che trafiggono", "taglio": "le lame", "contundente": "i colpi contundenti",
	"fuoco": "il fuoco", "elettrico": "l'elettricità", "esplosione": "le esplosioni", "acido": "l'acido", "freddo": "il freddo", "acqua": "l'acqua", "luce": "la luce", "argento": "l'argento", "magia": "la magia"}

static var _modelli: Dictionary = {}


static func prepara(inv: Investigatore, speciali: Dictionary) -> void:
	for k in ["danni", "rigenera", "rigenera_ferma"]:
		if speciali.has(k):
			inv.set_meta(k, speciali[k])


## Solo immunita' e rigenerazione, nessun altro potere.
static func solo_difese(speciali: Dictionary) -> bool:
	return speciali.keys().all(func(k): return k in ["danni", "rigenera", "rigenera_ferma"])


static func natura(arma: Dictionary) -> Array:
	if arma.has("natura"):
		return arma["natura"] if typeof(arma["natura"]) == TYPE_ARRAY else [arma["natura"]]
	var nome: String = str(arma.get("nome", "")).to_lower()
	var tipo: String = str(arma.get("tipo", ""))
	var esito: Array = []
	for n in PAROLE:
		if not _modelli.has(n):
			_modelli[n] = RegEx.create_from_string(PAROLE[n])
		if _modelli[n].search(nome.replace("arma da fuoco", "").replace("armi da fuoco", "")) != null:
			esito.append(n)
	if arma.get("magica", false) and not esito.has("magia"):
		esito.append("magia")
	if tipo == "burn" and not esito.has("fuoco") and not esito.has("elettrico"):
		esito.append("fuoco")
	if tipo == "cor" and not esito.has("acido"):
		esito.append("acido")
	if esito.any(func(n): return n in FUORI_DAL_COMUNE):
		return esito
	esito.append("comuni")
	if not arma.get("mischia", true) and not (tipo in ["cut", "imp"]):
		esito.append("proiettile")
	else:
		esito.append("mischia" if arma.get("mischia", true) else "trafigge")
		if tipo == "imp" or (tipo.is_empty() and arma.get("trafigge", false)):
			esito.append("trafigge")
		elif tipo == "cut":
			esito.append("taglio")
		elif tipo == "cr" or tipo.is_empty():
			esito.append("contundente")
	return esito


## Che cosa fa quest'arma a questa creatura: "pieno" se niente lo impedisce.
## Conta prima quello che c'e' di raro nel colpo, poi il modo, poi "comuni".
static func effetto(inv: Investigatore, arma: Dictionary) -> String:
	if not inv.has_meta("danni"):
		return "pieno"
	var danni: Dictionary = inv.get_meta("danni")
	var nat: Array = natura(arma)
	for n in ["magia", "argento", "fuoco", "elettrico", "esplosione", "acido", "freddo", "acqua", "luce", "proiettile", "trafigge", "taglio", "contundente", "mischia", "comuni"]:
		if nat.has(n) and danni.has(n):
			return str(danni[n])
	return "pieno"


## I punti che restano di un colpo, prima dell'armatura.
static func riduci(inv: Investigatore, arma: Dictionary, punti: int) -> int:
	if punti > 0 and inv.has_meta("rigenera_ferma") and natura(arma).any(func(n): return inv.get_meta("rigenera_ferma").has(n)):
		inv.set_meta("rigenera_fermata", true)
	if punti <= 0 or not inv.has_meta("danni"):
		return punti
	match effetto(inv, arma):
		"niente": return 0
		"uno": return 1
		"minimo": return mini(punti, minimo(str(arma.get("danno", ""))))
		"meta": return maxi(punti / 2, 1)
		"doppio": return punti * 2
	return punti


## Il minimo di una formula: "2D6+4" -> 6, "2d-1" -> 1.
static func minimo(formula: String) -> int:
	var totale: int = 0
	for m in RegEx.create_from_string("([+-]?)\\s*(\\d*)([dD]?)\\d*").search_all(formula):
		if m.get_string().strip_edges().is_empty():
			continue
		var n: int = int(m.get_string(2)) if not m.get_string(2).is_empty() else 1
		totale += -n if m.get_string(1) == "-" else n
	return maxi(totale, 1)


## Alla fine del round: i Punti Ferita che tornano (0 se niente).
static func rimargina(dadi: Dadi, inv: Investigatore) -> int:
	if not inv.has_meta("rigenera"):
		return 0
	var fermata: bool = inv.has_meta("rigenera_fermata")
	if fermata:
		inv.remove_meta("rigenera_fermata")
	if fermata or inv.morto or inv.svenuto or inv.pf >= inv.pf_max:
		return 0
	var r: Variant = inv.get_meta("rigenera")
	var punti: int = int(dadi.tira(r)["totale"]) if typeof(r) == TYPE_STRING and str(r).to_lower().contains("d") else int(r)
	punti = clampi(punti, 0, inv.pf_max - inv.pf)
	inv.pf += punti
	return punti


## Perche' un colpo andato a segno non ha fatto niente, o ha fatto poco. "" se e' normale.
static func racconta(inv: Investigatore, arma: Dictionary) -> String:
	match effetto(inv, arma):
		"niente": return "non lo ferisce: serve altro"
		"uno", "minimo": return "lo scalfisce appena"
		"meta": return "fa meno danno del dovuto"
		"doppio": return "lo ferisce più del dovuto"
	return ""


## Una formula che ferisce davvero? Serve al controllo dei moduli.
static func ferisce(speciali: Dictionary, arma: Dictionary) -> bool:
	var finto := Investigatore.new()
	prepara(finto, speciali)
	return effetto(finto, arma) != "niente"
