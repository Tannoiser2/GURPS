"""Da' effetto in gioco agli svantaggi (e alla Fortuna) di
ambientazioni/gurps_4e.json. In GURPS-legacy i malus erano rimasti a zero.

- "bonus_abilita": quanto tolgono alle abilita' (i modificatori di reazione
  valgono anche per le abilita' d'Influenza, B359);
- "scatena": {"tipo", "parole"}: quando si tira l'Autocontrollo (3d6, 12 o meno).
  fobia: le parole nel luogo o nell'azione; -2 finche' si resta, -4 se fallisce.
  tentazione: le parole nel luogo; se fallisce, -2 a cio' che non la asseconda.
  scrupolo: le parole nell'azione; se fallisce, -2 a quell'azione;
- "fortuna": ogni quanti minuti di gioco si puo' ritirare.
Uso: python3 strumenti/tratti_gurps.py
"""
import json, pathlib

FILE = pathlib.Path(__file__).resolve().parent.parent / "ambientazioni" / "gurps_4e.json"
amb = json.loads(FILE.read_text())
v = amb["vantaggi"]
INFLUENZA = ["Diplomazia", "Seduzione", "Savoir-faire", "Raggirare"]
def reaz(n): return {a: n for a in INFLUENZA}
MALUS = {
    "Sospettoso": reaz(-2), "Arroganza": reaz(-1), "Gelosia": reaz(-2), "Presunzione": reaz(-1), "Irascibile": {"Diplomazia": -2, "Psicologia": -1},
    "Illusione Minore": reaz(-1), "Illusione Maggiore": reaz(-2) | {"Criminologia": -1, "Psicologia": -1}, "Illusione Severa": reaz(-3) | {"Criminologia": -2, "Psicologia": -2},
    "Intolleranza Totale": reaz(-3), "Intolleranza Specifica": reaz(-1), "Poca Autostima": {"Diplomazia": -1, "Leadership": -2, "Parlare in pubblico": -2},
    "Amnesia": {"Storia": -2, "Linguistica": -1}, "Mancanza di Empatia": {"Psicologia": -3, "Diplomazia": -2, "Seduzione": -2},
    "Smemoratezza": {"Criminologia": -1, "Criptografia": -1, "Ricerca": -1}, "Pessimismo": {"Leadership": -2}, "Libidine": {"Seduzione": 1},
    "Onestà": {"Raggirare": -1, "Borseggio": -2}, "Sincerità": {"Raggirare": -5, "Recitazione": -2}, "Sordità Parziale": {"Osservazione": -2, "Interrogare": -2},
    "Vista Imperfetta Non Correggibile": {"Osservazione": -6, "Seguire tracce": -4, "Criminologia": -2},
    "Fobia (Sangue)": {"Medicina": -2, "Pronto soccorso": -2},
}
SCATENA = {
    "Fobia (Buio)": ("fobia", "buio|buia|oscur|tenebr|cripta|cantina|senza luce|cunicol"),
    "Fobia (Altezza)": ("fobia", "precipizi|scoglier|sul tetto|campanile|strapiomb|dirup|cornicion|baratro|ponte sospeso"),
    "Fobia (Ragni)": ("fobia", "ragn|aracnid"),
    "Fobia (Sangue)": ("fobia", "sangue|sanguin|cadaver|mutilat"),
    "Avidità": ("tentazione", "tesor|gioiell|monete|d'oro|denaro|gemm|argent"),
    "Curiosità": ("tentazione", "strano|strana|misterios|sigillat|proibit|nascost|sconosciut"),
    "Curiosità Morbosa": ("tentazione", "cadaver|sangue|tomb|macabr|sepolt|teschi"),
    "Ghiottoneria": ("tentazione", "tavola imbandita|banchett|dolci|vino|cucina|dispensa|taverna|ristorant"),
    "Onestà": ("scrupolo", "scassin|forz|ruba|rubare|intruf|corromp|falsific"),
    "Sincerità": ("scrupolo", "menti|mentire|bugia|finge|fingi|fingersi|inganna|raggir"),
}
EFFETTI = {"Vista Imperfetta Non Correggibile": {"attacco": -2}, "Pacifismo (Riluttante a Uccidere)": {"attacco_persone": -4},
    "Resistente ai Veleni": {"veleno": 3}, "Animo Sanguinario": {"non_fugge": 1}}
NOTE = {
    "Fortuna": "Una volta per ora di gioco: dopo un tiro fallito ritira due volte e tiene il migliore. Interviene anche da sola se sta per morire.",
    "Fortuna Straordinaria": "Come Fortuna, ma ogni 30 minuti di gioco.", "Fortuna Smodata": "Come Fortuna, ma ogni 10 minuti di gioco.",
    "Vista Imperfetta": "Senza occhiali vede male. Con gli occhiali non ha penalità: conta quando li perde.",
    "Pacifismo (Riluttante a Uccidere)": "-4 per colpire le persone. Contro animali e mostri nessuna penalità.",
    "Animo Sanguinario": "Per fuggire da uno scontro deve prima riuscire in un tiro di Autocontrollo.",
}
for n, m in MALUS.items():
    v[n]["bonus_abilita"] = m
for n, (tipo, parole) in SCATENA.items():
    v[n]["scatena"] = {"tipo": tipo, "parole": parole}
    v[n].setdefault("altro", {}).setdefault("self_control", 12)
for n, e in EFFETTI.items():
    v[n]["effetti"] = e
for n, m in {"Fortuna": 60, "Fortuna Straordinaria": 30, "Fortuna Smodata": 10}.items():
    v[n]["fortuna"] = m
for n, t in NOTE.items():
    v[n]["note"] = t
for x in v.values():
    if "bonus_abilita" in x:
        x["bonus_abilita"] = {a: k for a, k in x["bonus_abilita"].items() if k}
        for a in x["bonus_abilita"]:
            assert a in amb["abilita"], a
        if not x["bonus_abilita"]: del x["bonus_abilita"]
FILE.write_text(json.dumps(amb, ensure_ascii=False, indent=1) + "\n")
# Chi resta senza effetto e senza nulla di scritto: da interpretare.
print([n for n, x in v.items() if x["tipo"] == "svantaggio" and not any(k in x for k in ("bonus_abilita", "scatena", "effetti"))])
