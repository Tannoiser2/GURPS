class_name Sviluppo
extends RefCounted
## Fase di sviluppo dell'investigatore, alla fine di uno scenario o di un
## capitolo di campagna (manuale, pagine 92-96 e 167).
##
## - Prove d'esperienza: per ogni abilita' spuntata si tira 1D100; se il tiro
##   supera il valore (o supera 95) l'abilita' sale di 1D10. Chi arriva al 90%
##   guadagna 2D6 Sanita'. Miti di Cthulhu e Valore di Credito non crescono cosi'.
## - Recupero della Fortuna: 1D100, se supera la Fortuna attuale si aggiunge 1D10.
## - Auto-sostegno: tempo passato con un trascorso, tiro Sanita'; riesce +1D6,
##   fallisce -1 e il trascorso si incrina. Con la connessione chiave si ha un
##   dado bonus e il successo guarisce la follia; il fallimento la fa perdere.

const SENZA_PROVA := ["Miti di Cthulhu", "Valore di Credito"]
## Le voci dei trascorsi che possono sostenere l'investigatore.
const SOSTEGNI := [["ideologia", "Ideologia e credenze"], ["persone", "Persone importanti"],
	["luoghi", "Luoghi significativi"], ["beni", "Beni preziosi"], ["tratti", "Tratti"], ["descrizione", "Descrizione"]]


## La Sanita' non supera mai 99 meno l'abilita' Miti di Cthulhu.
static func san_massima(inv: Investigatore) -> int:
	return maxi(0, 99 - inv.valore("Miti di Cthulhu"))


static func aggiungi_san(inv: Investigatore, punti: int) -> int:
	var prima: int = inv.san
	if punti >= 0:
		inv.san = maxi(prima, mini(prima + punti, san_massima(inv)))
	else:
		inv.san = maxi(0, prima + punti)
	return inv.san - prima


## Prove d'esperienza e Fortuna. Restituisce {"righe": [...], "migliorate": [...]}.
static func esegui(inv: Investigatore, dadi: Dadi) -> Dictionary:
	var righe: Array = []
	var migliorate: Array = []
	var nomi: Array = inv.spunte.keys()
	nomi.sort()
	for nome in nomi:
		if nome in SENZA_PROVA:
			continue
		var prima: int = inv.valore(nome)
		var tiro: int = dadi.d100()["valore"]
		if tiro > prima or tiro > 95:
			var dopo: int = prima + dadi.d(10)
			inv.abilita[nome] = dopo
			migliorate.append(nome)
			var riga: String = "%s sale da %d a %d (tiro %d)" % [nome, prima, dopo, tiro]
			if prima < 90 and dopo >= 90:
				var premio: int = aggiungi_san(inv, dadi.d(6) + dadi.d(6))
				riga += ", padroneggiata: +%d Sanità" % premio
			righe.append(riga)
		else:
			righe.append("%s resta a %d (tiro %d)" % [nome, prima, tiro])
	inv.spunte = {}
	var tiro_fortuna: int = dadi.d100()["valore"]
	if tiro_fortuna > inv.fortuna:
		var prima_f: int = inv.fortuna
		inv.fortuna = mini(99, inv.fortuna + dadi.d(10))
		righe.append("Fortuna da %d a %d (tiro %d)" % [prima_f, inv.fortuna, tiro_fortuna])
	else:
		righe.append("Fortuna resta a %d (tiro %d)" % [inv.fortuna, tiro_fortuna])
	inv.san = mini(inv.san, san_massima(inv))
	return {"righe": righe, "migliorate": migliorate}


## Il tempo libero tra un'avventura e l'altra: ferite guarite, Punti Magia
## pieni, la follia temporanea passa. La follia indefinita e quella
## permanente restano: servono cure o auto-sostegno.
static func riposa(inv: Investigatore) -> void:
	if inv.morto:
		return
	inv.pf = inv.pf_max
	inv.pm = inv.pm_max
	inv.ferita_grave = false
	inv.svenuto = false
	inv.morente = false
	inv.follia_temporanea = false
	inv.follia_fino = -1
	inv.episodio = {}
	inv.cure = {}
	inv.nuovo_giorno()


## Le voci dei trascorsi su cui l'investigatore puo' contare ora.
static func sostegni(inv: Investigatore) -> Array:
	var elenco: Array = []
	var incrinati: Array = inv.trascorsi.get("incrinati", [])
	for voce in SOSTEGNI:
		var testo: String = str(inv.trascorsi.get(voce[0], "")).strip_edges()
		if testo.is_empty() or incrinati.has(voce[0]):
			continue
		elenco.append({"voce": voce[0], "titolo": voce[1], "testo": testo, "chiave": str(inv.trascorsi.get("chiave", "")) == voce[0]})
	return elenco


## Auto-sostegno con una voce dei trascorsi. Restituisce {"testo", "tiro", "riuscito"}.
static func autosostegno(inv: Investigatore, voce: String, dadi: Dadi) -> Dictionary:
	var chiave: bool = str(inv.trascorsi.get("chiave", "")) == voce
	var tiro: Dictionary = dadi.d100(1 if chiave else 0, 0)
	var valore: int = tiro["valore"]
	var titolo: String = voce
	for v in SOSTEGNI:
		if v[0] == voce:
			titolo = v[1]
	var parti: Array = []
	var riuscito: bool = valore <= inv.san
	if riuscito:
		var guadagno: int = aggiungi_san(inv, dadi.d(6))
		parti.append("riesce (tiro %d su %d): +%d Sanità" % [valore, inv.san - guadagno, guadagno])
		if chiave and (inv.follia_indefinita or inv.follia_permanente):
			Sanita.rinsavisci(inv)
			inv.follia_indefinita = false
			inv.follia_permanente = false
			parti.append("la connessione chiave lo riporta alla ragione")
		if str(inv.trascorsi.get("chiave", "")).is_empty() or valore == 1:
			if not chiave:
				inv.trascorsi["chiave"] = voce
				parti.append("%s diventa la sua connessione chiave" % titolo.to_lower())
	else:
		aggiungi_san(inv, -1)
		parti.append("fallisce (tiro %d su %d): -1 Sanità" % [valore, inv.san + 1])
		var incrinati: Array = inv.trascorsi.get("incrinati", []).duplicate()
		incrinati.append(voce)
		inv.trascorsi["incrinati"] = incrinati
		if chiave:
			inv.trascorsi["chiave"] = ""
			parti.append("perde la connessione chiave")
		else:
			parti.append("%s non è più un sostegno" % titolo.to_lower())
	return {"testo": "%s cerca conforto in %s: %s." % [inv.nome, titolo.to_lower(), ", ".join(parti)], "tiro": valore, "riuscito": riuscito}
