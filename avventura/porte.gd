class_name Porte
extends RefCounted
## Le porte sulle mappe. Una porta sta sul muro fra due stanze e collega i
## loro luoghi: crearla crea le uscite nei due versi, chiuderla a chiave o
## farla segreta mette la condizione e l'azione per aprirla o trovarla.
##   mappa["porte"] = [{id, punto: [x, y], stanze: [id, id], lati: [luogo, luogo], modo, nuove}]
## lati[0] e' il lato da cui si forza o si trova; nuove sono le uscite che ha
## creato lei, le sole che se ne vanno con lei.

const VICINO := 0.09       # quanto puo' essere spesso un muro, sul lato lungo della mappa


static func _giro(st: Dictionary, dim: Vector2) -> PackedVector2Array:
	var lungo: float = maxf(dim.x, dim.y)
	return PackedVector2Array(st.get("punti", []).map(func(p): return Vector2(p[0], p[1]) * dim / lungo))


static func _sul_bordo(giro: PackedVector2Array, p: Vector2) -> Vector2:
	var meglio: Vector2 = Vector2(INF, INF)
	for i in range(giro.size()):
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, giro[i], giro[(i + 1) % giro.size()])
		if meglio.x == INF or q.distance_squared_to(p) < meglio.distance_squared_to(p):
			meglio = q
	return meglio


## Le due stanze attorno al punto toccato, o [] se non ce ne sono due vicine.
static func stanze_a(stanze: Array, punto: Vector2, dim: Vector2) -> Array:
	var p: Vector2 = punto * dim / maxf(dim.x, dim.y)
	var vicine: Array = []
	for st in stanze:
		var giro: PackedVector2Array = _giro(st, dim)
		if giro.size() < 3:
			continue
		var d: float = _sul_bordo(giro, p).distance_to(p)
		if d <= VICINO:
			vicine.append([d, st])
	vicine.sort_custom(func(a, b): return a[0] < b[0])
	return [vicine[0][1], vicine[1][1]] if vicine.size() > 1 else []


## Il punto sul muro fra due stanze piu' vicino a "punto".
static func sul_muro(a: Dictionary, b: Dictionary, punto: Vector2, dim: Vector2) -> Array:
	var scala: Vector2 = dim / maxf(dim.x, dim.y)
	var p: Vector2 = punto * scala
	p = (_sul_bordo(_giro(a, dim), p) + _sul_bordo(_giro(b, dim), p)) * 0.5 / scala
	return [snappedf(p.x, 0.0001), snappedf(p.y, 0.0001)]


## Dove due stanze si toccano, a meta' del muro comune: [distanza, punto].
static func fra(a: Dictionary, b: Dictionary, dim: Vector2) -> Array:
	var ga: PackedVector2Array = _giro(a, dim)
	var gb: PackedVector2Array = _giro(b, dim)
	var prove: Array = []
	var minima: float = INF
	for i in range(ga.size()):
		var da: Vector2 = ga[i]
		var fino: Vector2 = ga[(i + 1) % ga.size()]
		var passi: int = maxi(1, ceili(da.distance_to(fino) / 0.008))
		for k in range(passi):
			var p: Vector2 = da.lerp(fino, float(k) / passi)
			var q: Vector2 = _sul_bordo(gb, p)
			prove.append([p.distance_to(q), (p + q) * 0.5])
			minima = minf(minima, prove[-1][0])
	if prove.is_empty():
		return [INF, Vector2.ZERO]
	var comuni: Array = prove.filter(func(x): return x[0] <= minima + 0.012)
	var media: Vector2 = Vector2.ZERO
	for x in comuni:
		media += x[1] / comuni.size()
	var scelto: Vector2 = comuni[0][1]
	for x in comuni:
		if x[1].distance_squared_to(media) < scelto.distance_squared_to(media):
			scelto = x[1]
	return [minima, scelto * maxf(dim.x, dim.y) / dim]


## Il luogo di una stanza: se ne ha piu' d'uno, il piu' vicino alla porta.
static func luogo_di(av: Dictionary, id_mappa: String, st: Dictionary, punto: Vector2) -> String:
	var meglio: String = ""
	var quanto: float = INF
	for l in st.get("luoghi", []):
		if not av.get("luoghi", {}).has(l):
			continue
		var dove: Array = av["luoghi"][l].get("mappa", {}).get(id_mappa, [])
		var d: float = Vector2(dove[0], dove[1]).distance_to(punto) if dove.size() == 2 else 9.0
		if d < quanto:
			quanto = d
			meglio = str(l)
	return meglio


static func uscita(av: Dictionary, da: String, a: String) -> Dictionary:
	for u in av.get("luoghi", {}).get(da, {}).get("uscite", []):
		if str(u.get("verso", "")) == a:
			return u
	return {}


## Mette la porta e i collegamenti che mancano. {} se una stanza non ha luogo
## o se e' lo stesso luogo dalle due parti.
static func crea(av: Dictionary, id_mappa: String, a: Dictionary, b: Dictionary, punto: Array) -> Dictionary:
	var dove := Vector2(punto[0], punto[1])
	var la: String = luogo_di(av, id_mappa, a, dove)
	var lb: String = luogo_di(av, id_mappa, b, dove)
	if la.is_empty() or lb.is_empty() or la == lb:
		return {}
	var mappa: Dictionary = av["mappe"][id_mappa]
	var porte: Array = mappa.get("porte", [])
	var base: String = "%s_%s" % [la, lb]
	var id: String = base
	var n: int = 2
	# L'id e' unico in tutto il modulo: da li' viene il fatto che la apre.
	while av["mappe"].values().any(func(m): return m.get("porte", []).any(func(p): return p.get("id", "") == id)):
		id = "%s_%d" % [base, n]
		n += 1
	var porta: Dictionary = {"id": id, "punto": punto, "stanze": [a.get("id", ""), b.get("id", "")], "lati": [la, lb], "modo": "aperta", "nuove": []}
	for verso in [[la, lb], [lb, la]]:
		var u: Dictionary = uscita(av, verso[0], verso[1])
		if u.is_empty():
			var uscite: Array = av["luoghi"][verso[0]].get("uscite", [])
			uscite.append({"verso": verso[1], "minuti": 1})
			av["luoghi"][verso[0]]["uscite"] = uscite
			porta["nuove"].append(verso[0])
		elif not u.get("condizione", {}).is_empty():
			porta["modo"] = "condizione"
	porte.append(porta)
	mappa["porte"] = porte
	return porta


static func fatto(porta: Dictionary) -> String:
	return "porta_%s_aperta" % porta["id"]


static func id_azione(porta: Dictionary) -> String:
	return "porta_%s" % porta["id"]


static func _togli_azione(av: Dictionary, porta: Dictionary) -> void:
	av["azioni"] = av.get("azioni", []).filter(func(a): return str(a.get("id", "")) != id_azione(porta))


## aperta, chiave o segreta. L'azione si scrive da capo: poi si ritocca.
static func imposta(av: Dictionary, porta: Dictionary, modo: String) -> void:
	porta["modo"] = modo
	_togli_azione(av, porta)
	for verso in [[porta["lati"][0], porta["lati"][1]], [porta["lati"][1], porta["lati"][0]]]:
		var u: Dictionary = uscita(av, verso[0], verso[1])
		if modo == "aperta":
			u.erase("condizione")
		elif not u.is_empty():
			u["condizione"] = {"fatto": fatto(porta)}
	if modo == "aperta":
		return
	var gurps: bool = str(av.get("ambientazione", "")).begins_with("gurps")
	var verso_dove: String = str(av["luoghi"][porta["lati"][1]].get("nome", porta["lati"][1]))
	var azione: Dictionary = {"id": id_azione(porta), "luogo": porta["lati"][0], "minuti": 5, "ritentabile": true, "condizione": {"non": {"fatto": fatto(porta)}}}
	if modo == "chiave":
		azione["etichetta"] = "Apri la porta chiusa (Scassinare o %s)" % ("ST" if gurps else "FOR")
		azione["prova"] = {"abilita": ["Scassinare", "ST" if gurps else "FOR"], "difficolta": "normale"}
		azione["esiti"] = {"successo": [{"fatto": fatto(porta)}, {"testo": "La serratura cede. Di là: %s." % verso_dove}], "fallimento": [{"testo": "La porta tiene."}]}
	else:
		var abilita: String = "Osservazione" if gurps else "Individuare"
		azione["minuti"] = 10
		azione["etichetta"] = "Esamina bene le pareti (%s)" % abilita
		azione["prova"] = {"abilita": [abilita], "difficolta": "normale"}
		azione["esiti"] = {"successo": [{"fatto": fatto(porta)}, {"testo": "Una fessura troppo dritta per essere una crepa: è un passaggio. Porta qui: %s." % verso_dove}], "fallimento": [{"testo": "Pareti, e nient'altro."}]}
	av["azioni"] = av.get("azioni", []) + [azione]


## Si forza o si trova dall'altro lato.
static func gira(av: Dictionary, porta: Dictionary) -> void:
	porta["lati"].reverse()
	porta["stanze"].reverse()
	if porta["modo"] in ["chiave", "segreta"]:
		imposta(av, porta, porta["modo"])


static func elimina(av: Dictionary, id_mappa: String, porta: Dictionary) -> void:
	if porta["modo"] in ["chiave", "segreta"]:
		imposta(av, porta, "aperta")
	for da in porta.get("nuove", []):
		var a: String = porta["lati"][1] if porta["lati"][0] == da else porta["lati"][0]
		av["luoghi"][da]["uscite"] = av["luoghi"][da].get("uscite", []).filter(func(u): return str(u.get("verso", "")) != a)
	av["mappe"][id_mappa]["porte"] = av["mappe"][id_mappa]["porte"].filter(func(p): return not is_same(p, porta))


## Le porte che mancano fra stanze vicine gia' collegate. Quante ne ha messe.
static func dai_collegamenti(av: Dictionary, id_mappa: String, dim: Vector2) -> int:
	var mappa: Dictionary = av["mappe"][id_mappa]
	var stanze: Array = mappa.get("stanze", [])
	var messe: int = 0
	for i in range(stanze.size()):
		for j in range(i + 1, stanze.size()):
			var trovato: Array = fra(stanze[i], stanze[j], dim)
			if trovato[0] > VICINO:
				continue
			var la: String = luogo_di(av, id_mappa, stanze[i], trovato[1])
			var lb: String = luogo_di(av, id_mappa, stanze[j], trovato[1])
			if uscita(av, la, lb).is_empty() and uscita(av, lb, la).is_empty():
				continue
			if mappa.get("porte", []).any(func(p): return p.get("lati", []).has(la) and p.get("lati", []).has(lb)):
				continue
			# Una sola andata resta tale: qui non si inventano strade.
			var sola: bool = uscita(av, la, lb).is_empty() or uscita(av, lb, la).is_empty()
			var porta: Dictionary = crea(av, id_mappa, stanze[i], stanze[j], [snappedf(trovato[1].x, 0.0001), snappedf(trovato[1].y, 0.0001)])
			if porta.is_empty():
				continue
			if sola:
				for da in porta["nuove"]:
					var a: String = lb if da == la else la
					av["luoghi"][da]["uscite"] = av["luoghi"][da]["uscite"].filter(func(u): return str(u.get("verso", "")) != a)
				porta["nuove"] = []
			messe += 1
	return messe


## Via le porte di luoghi o collegamenti che non ci sono piu'.
static func pulisci(av: Dictionary, id_mappa: String) -> void:
	var mappa: Dictionary = av.get("mappe", {}).get(id_mappa, {})
	if not mappa.has("porte"):
		return
	mappa["porte"] = mappa["porte"].filter(func(p):
		var lati: Array = p.get("lati", [])
		return lati.size() == 2 and lati[0] != lati[1] and lati.all(func(l): return av.get("luoghi", {}).has(l)) and not (uscita(av, lati[0], lati[1]).is_empty() and uscita(av, lati[1], lati[0]).is_empty()))
