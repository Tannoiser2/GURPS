"""Scrive in ambientazioni/gurps_4e.json il catalogo delle armi di
dati/armi.json, nella forma che il motore usa ("catalogo_armi").

I pallini a distanza ravvicinata (gli scontri del gioco) valgono come un colpo
solo col danno moltiplicato per meta' dei pallini (B409): 1d+1 -> 4d+4.
Uso: python3 strumenti/armi_gurps.py
"""
import json, pathlib

QUI = pathlib.Path(__file__).resolve().parent.parent
FILE = QUI / "ambientazioni" / "gurps_4e.json"
ABILITA = {"arco": "Arco", "artiglieria": "Armi pesanti", "ascia": "Ascia/Mazza", "asta": "Lancia", "balestra": "Balestra", "bastone": "Bastone",
    "fionda": "Fionda", "flagello": "Ascia/Mazza", "fucile": "Armi da fuoco (Fucile)", "fucile_energia": "Armi da fuoco (Fucile)", "lancia": "Lancia",
    "lancia_lancio": "Lanciare", "lanciafiamme": "Armi pesanti", "mazza": "Ascia/Mazza", "pistola": "Armi da fuoco (Pistola)",
    "pistola_energia": "Armi da fuoco (Pistola)", "pugilato": "Rissa", "pugnale": "Coltello", "spada": "Spada larga",
    "spada_due_mani": "Spada a due mani", "stocco": "Spada corta"}
SALTA = {"pugno", "calcio", "colt45", "manganello_stordente", "pistola_stordente"}
FORZA = {"shotgun": {"danno": "4d+4", "abilita": "Armi da fuoco (Fucile a pompa)", "colpi_round": 2},
    "doppietta": {"danno": "4d+8", "abilita": "Armi da fuoco (Fucile a pompa)", "colpi_round": 2}, "blunderbuss": {"danno": "4d", "nome": "Trombone"},
    "mitra": {"nome": "Mitra 9mm", "abilita": "Armi da fuoco (Mitra)", "automatica": True, "cadenza": 13},
    "fucile_assalto": {"nome": "Fucile d'assalto 5.56mm", "automatica": True, "cadenza": 12, "colpi_round": 3},
    "spada_corta": {"abilita": "Spada corta"}, "fionda": {"munizioni": 20}, "stoccata": {"nome": "Stocco"}, "railgun": {"nome": "Cannone elettromagnetico"},
    "winchester": {"nome": "Winchester 73"}, "pistola_45acp": {"nome": "Colt 1911 .45"}}
EPOCHE = [("Antica e fantastica", {"primitive", "medieval", "fantasy"}), ("Moderna", {"modern", "horror"}), ("Western e vapore", {"western", "steampunk"}), ("Futura", {"scifi"})]
# Parole generiche per gli oggetti dei moduli ("Coltello da caccia").
GENERICHE = {"revolver": "pistola_38", "pistola": "pistola_38", "fucile": "fucile_bolt_action", "carabina": "carabina_lever_action", "coltello": "coltello_da_combattimento",
    "baionetta": "coltello_da_combattimento", "daga": "pugnale", "accetta": "ascia", "spada": "spada", "mazza": "clava", "randello": "clava", "manganello": "clava", "mitra": "mitra"}

amb = json.loads(FILE.read_text())
voci = {}
for x in json.loads((QUI / "dati" / "armi.json").read_text())["WEAPON_TABLE"]:
    if x["id"] in SALTA:
        continue
    mischia = x["attack_kind"] == "melee"
    arma = {"nome": x["name"], "danno": x["damage"], "tipo": x["damage_type"], "abilita": ABILITA[x["skill"]], "mischia": mischia}
    if not mischia:
        semi = x["skill"] in ("pistola", "pistola_energia") and x["ammo"] > 2
        arma.update({"munizioni": max(x["ammo"], 1), "colpi_round": 3 if semi else 1, "rinculo": max(x["rcl"], 1)})
    arma.update(FORZA.get(x["id"], {}))
    arma["epoche"] = [n for n, e in EPOCHE if e & set(x["eras"])]
    assert arma["abilita"] in amb["abilita"], arma
    voci[x["id"]] = arma
catalogo = [{"cerca": [a["nome"].lower()], "arma": a} for a in sorted(voci.values(), key=lambda a: -len(a["nome"]))]
catalogo += [{"cerca": [p], "generica": True, "arma": voci[i]} for p, i in GENERICHE.items()]
amb["catalogo_armi"] = catalogo
FILE.write_text(json.dumps(amb, ensure_ascii=False, indent=1) + "\n")
print(len(voci), "armi;", {n: sum(n in a["epoche"] for a in voci.values()) for n, _ in EPOCHE})
