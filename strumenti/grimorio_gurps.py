"""Scrive in ambientazioni/gurps_4e.json il grimorio (gli incantesimi di
dati/incantesimi.json, con gli effetti che il motore sa applicare), il Talento
Magico e l'abilita' per i proiettili magici.

Costi e resistenze seguono GURPS dove i dati di GURPS-legacy se ne scostavano.
Uso: python3 strumenti/grimorio_gurps.py
"""
import json, pathlib

QUI = pathlib.Path(__file__).resolve().parent.parent
FILE = QUI / "ambientazioni" / "gurps_4e.json"
SCUOLE = {"Healing": "Guarigione", "Fire": "Fuoco", "Earth": "Terra", "Air": "Aria", "Water": "Acqua", "Mind Control": "Controllo mentale",
          "Protection": "Protezione", "Movement": "Movimento", "Light/Darkness": "Luce e tenebra", "Knowledge": "Conoscenza",
          "Necromancy": "Necromanzia", "Body Control": "Controllo del corpo"}

def utile(*abilita): return {"tipo": "utile", "abilita": list(abilita)}
def dardo(formula, tipo="burn", **x): return {"tipo": "danno", "per_energia": formula, "danno_tipo": tipo, "proiettile": True, **x}

# id: (costo minimo, massimo, passo, resistenza, effetto in scontro, effetto fuori, descrizione)
E = {
 "minor_healing": (1, 3, 1, "", {"tipo": "cura", "pf": 1}, {"tipo": "cura", "pf": 1}, "Ridà 1 PF per ogni punto di energia, fino a 3. Ripeterlo sulla stessa persona nello stesso giorno è più difficile (-3 ogni volta)."),
 "major_healing": (1, 4, 1, "", {"tipo": "cura", "pf": 2}, {"tipo": "cura", "pf": 2}, "Ridà 2 PF per ogni punto di energia, fino a 8. Ripeterlo sulla stessa persona nello stesso giorno è più difficile (-3 ogni volta)."),
 "cure_disease": (4, 4, 1, "", None, utile("Medicina", "Diagnosi", "Pronto soccorso"), "Scaccia una malattia. Aiuta il prossimo tiro per curare un malato."),
 "cure_poison": (3, 3, 1, "", {"tipo": "antidoto"}, utile("Medicina", "Farmacia", "Pronto soccorso"), "Neutralizza un veleno in chi viene toccato."),
 "awaken": (1, 1, 1, "", {"tipo": "risveglia"}, {"tipo": "risveglia"}, "Fa riprendere chi è stordito o svenuto, purché abbia ancora almeno 1 PF."),
 "ignite_fire": (1, 1, 1, "", None, utile("Sopravvivenza", "Demolizioni"), "Accende una candela, una torcia, della legna secca."),
 "create_fire": (2, 2, 1, "", None, utile("Sopravvivenza", "Intimidire"), "Fa nascere un falò che brucia senza legna."),
 "fireball": (1, 6, 1, "", dardo("1d"), None, "Una sfera di fuoco da scagliare: 1d di danno da fuoco per punto di energia. L'energia massima è pari al Talento Magico."),
 "explosive_fireball": (2, 12, 2, "", dardo("1d", per=2, esplode=True), None, "Una sfera di fuoco che esplode: 1d ogni 2 punti di energia, e un terzo del danno a chi sta vicino al bersaglio."),
 "resist_fire": (2, 2, 1, "", None, utile("HT"), "Protegge dal calore e dalle fiamme: aiuta a resistere in un incendio."),
 "sense_earth": (2, 2, 1, "", None, utile("Geologia", "Archeologia", "Perquisire"), "Fa percepire che cosa c'è sotto terra e dentro la pietra, a pochi passi."),
 "shape_earth": (3, 3, 1, "", None, utile("ST", "Archeologia", "Scassinare"), "Smuove terra e pietra: scava una buca, libera un passaggio."),
 "stone_missile": (1, 6, 1, "", dardo("1d+1", "cr"), None, "Un masso da scagliare: 1d+1 di danno contundente per punto di energia. L'energia massima è pari al Talento Magico."),
 "create_air": (1, 1, 1, "", None, utile("HT", "Nuotare"), "Crea aria pulita: aiuta a resistere al fumo, al gas, sott'acqua."),
 "windstorm": (4, 4, 1, "", {"tipo": "tempesta", "malus": 2}, None, "Un turbine investe tutti i nemici: chi fallisce un tiro di ST finisce a terra, e tutti combattono a -2."),
 "lightning": (1, 6, 1, "", dardo("1d-1"), None, "Una folgore: 1d-1 di danno da fuoco per punto di energia. L'energia massima è pari al Talento Magico."),
 "fear": (2, 2, 1, "Vol", {"tipo": "paura"}, None, "Chi non resiste con la Volontà fa subito un Tiro di Paura."),
 "sleep": (4, 4, 1, "HT", {"tipo": "sonno"}, None, "Chi non resiste con la Salute si addormenta di colpo. Non ha effetto su chi non è vivo."),
 "daze": (3, 3, 1, "HT", {"tipo": "stordisce"}, None, "Chi non resiste con la Salute resta stordito."),
 "suggest": (4, 4, 1, "", None, utile("Diplomazia", "Raggirare", "Intimidire", "Seduzione"), "Insinua un'idea ragionevole nella mente di qualcuno."),
 "mind_reading": (4, 4, 1, "", None, utile("Psicologia", "Interrogare", "Raggirare"), "Legge i pensieri in superficie."),
 "shield": (2, 8, 2, "", {"tipo": "scudo", "per": 2}, None, "Uno scudo invisibile: +1 a schivata e parata ogni 2 punti di energia, per tutto lo scontro."),
 "armor": (2, 10, 2, "", {"tipo": "armatura", "per": 2}, None, "Indurisce la pelle: +1 RD ogni 2 punti di energia, per tutto lo scontro. Si somma all'armatura."),
 "deflect": (2, 2, 1, "", {"tipo": "schivata", "difesa": 2}, None, "Devia i colpi: +2 alla schivata per tutto lo scontro."),
 "haste": (2, 6, 2, "", {"tipo": "schivata", "per": 2}, utile("Correre", "Saltare", "Acrobazia"), "Rende più svelti: +1 alla schivata ogni 2 punti di energia. Fuori dagli scontri aiuta a correre e saltare."),
 "levitation": (3, 3, 1, "", None, utile("Arrampicarsi", "Saltare", "Furtività"), "Solleva da terra: aiuta a superare muri, vuoti e pavimenti che scricchiolano."),
 "flight": (5, 5, 1, "", None, utile("Arrampicarsi", "Saltare", "Furtività", "Acrobazia", "Correre"), "Permette di volare liberamente per un breve tratto."),
 "teleport": (5, 5, 1, "", None, utile("Scassinare", "Furtività", "Arrampicarsi", "Saltare"), "Porta in un istante dall'altra parte di una porta, di un muro, di un vuoto che si riesce a vedere o si conosce."),
 "light": (1, 1, 1, "", None, utile("Osservazione", "Perquisire", "Ricerca", "Per", "Percezione"), "Una luce ferma, chiara come una torcia."),
 "darkness": (3, 3, 1, "", {"tipo": "buio", "malus": 4}, utile("Furtività", "Borseggio"), "Un buio che nessuna lampada rischiara: tutti i nemici combattono a -4."),
 "invisibility": (5, 5, 1, "", {"tipo": "invisibile"}, utile("Furtività", "Borseggio", "Pedinare"), "Chi è invisibile viene colpito a -6, finché non attacca."),
 "seek_earth": (3, 3, 1, "", None, utile("Geologia", "Perquisire"), "Indica dove si trova il metallo o la pietra che si cerca."),
 "detect_magic": (2, 2, 1, "", None, utile("Occultismo", "Taumatologia", "Esoterismo", "Perquisire"), "Rivela se qualcosa o qualcuno, lì vicino, è magico."),
 "identify_spell": (2, 2, 1, "", None, utile("Taumatologia", "Occultismo", "Esoterismo"), "Riconosce l'incantesimo che è all'opera."),
 "sense_life": (2, 2, 1, "", None, utile("Osservazione", "Seguire tracce", "Per", "Percezione"), "Fa sentire quanti esseri viventi ci sono nei dintorni."),
 "death_touch": (1, 3, 1, "HT", {"tipo": "danno", "per_energia": "1d", "danno_tipo": "tox", "ignora_rd": True}, None, "Un tocco che avvizzisce: 1d di danno per punto di energia, senza contare l'armatura, se il bersaglio non resiste con la Salute."),
 "animate_dead": (8, 8, 1, "", {"tipo": "evoca"}, None, "Rialza un nemico abbattuto, che combatte al tuo fianco fino alla fine dello scontro."),
 "create_water": (2, 2, 1, "", None, utile("Sopravvivenza"), "Fa comparire acqua limpida dal nulla."),
 "water_jet": (1, 3, 1, "", dardo("1d-1", "cr"), None, "Un getto d'acqua violento: 1d-1 di danno contundente per punto di energia."),
 "itch": (2, 2, 1, "HT", {"tipo": "malus", "malus": 2}, None, "Un prurito insopportabile: chi non resiste con la Salute combatte a -2."),
 "pain": (2, 2, 1, "HT", {"tipo": "stordisce"}, None, "Una fitta di dolore: chi non resiste con la Salute resta stordito."),
 "paralyze_limb": (4, 4, 1, "HT", {"tipo": "malus", "malus": 4, "ferma": 1}, None, "Paralizza un braccio o una gamba: chi non resiste con la Salute perde un turno e poi combatte a -4."),
}

dati = json.loads((QUI / "dati" / "incantesimi.json").read_text())
nomi = {x["id"]: x["name"] for x in dati}
assert set(nomi) == set(E), set(nomi) ^ set(E)
grimorio = {}
for x in dati:
    minimo, massimo, passo, resiste, scontro, fuori, testo = E[x["id"]]
    d = {"scuola": SCUOLE[x["college"]], "costo_pm": minimo, "costo_max": massimo, "passo": passo, "tempo": x["casting_time"],
         "prerequisiti": [nomi[p] for p in x["prerequisites"]], "descrizione": testo, "combattimento": scontro is not None}
    if resiste: d["resiste"] = resiste
    if scontro: d["effetto"] = scontro
    if fuori: d["fuori"] = fuori
    grimorio[x["name"]] = d

amb = json.loads(FILE.read_text())
# Ogni abilita' che un incantesimo aiuta deve esistere davvero.
valide = set(amb["abilita"]) | {"ST", "DX", "IQ", "HT", "Per", "Percezione"}
for n, d in grimorio.items():
    for a in d.get("fuori", {}).get("abilita", []):
        assert a in valide, (n, a)
amb["grimorio"] = grimorio
for n, costo in enumerate([5, 15, 25, 35]):
    testo = "Permette di imparare gli incantesimi." if n == 0 else "Permette di imparare gli incantesimi, con +%d al loro livello; proiettili magici fino a %d di energia." % (n, n)
    amb["vantaggi"]["Talento Magico %d" % n] = {"tipo": "vantaggio", "punti": costo, "note": testo, "altro": {"magia": n}}
amb["abilita"]["Attacco innato (Proiettile)"] = {"attributo": "DX", "difficolta": "F", "predefinito": True}
# Effetti in gioco dei tratti che il motore applica (oltre a bonus_abilita).
for nome, eff in {
    "Riflessi da Combattimento": {"difesa": 1, "paura": 2, "riprendersi": 6},
    "Difesa Migliorata (Schivata)": {"schivata": 1}, "Difesa Migliorata (Parata)": {"parata": 1},
    "Elevata Soglia del Dolore": {"niente_shock": 1, "stordimento": 3}, "Duro da Uccidere": {"morte": 1},
    "Coraggio": {"paura": 2}, "Intrepido": {"paura": 1}, "Codardo": {"attacco": -2, "paura": -2}
}.items():
    amb["vantaggi"][nome]["effetti"] = eff
amb["vantaggi"]["Duro da Uccidere"]["note"] = "+1 ai tiri di Salute contro la morte."
FILE.write_text(json.dumps(amb, ensure_ascii=False, indent=1) + "\n")
print(len(grimorio), "incantesimi")
