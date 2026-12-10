"""Crea moduli/la_cripta_di_san_galdino.zip: una breve avventura originale per
GURPS, scritta per provare il motore (prove 3d6, Tiro di Paura, scontro con
difese attive, ferite). Testo originale, libero.

Uso: python3 strumenti/demo_gurps.py [cartella_di_uscita]
"""
import json, pathlib, sys, zipfile

QUI = pathlib.Path(__file__).resolve().parent.parent

def az(id, luogo, etichetta, esiti, prova=None, cond=None, minuti=10, **extra):
    d = {"id": id, "luogo": luogo, "etichetta": etichetta, "minuti": minuti, "esiti": esiti}
    if prova: d["prova"] = prova
    if cond: d["condizione"] = cond
    d.update(extra)
    return d

def p(abilita, difficolta="normale"):
    return {"abilita": abilita if isinstance(abilita, list) else [abilita], "difficolta": difficolta}

F = lambda x: {"fatto": x}
I = lambda x: {"indizio": x}
T = lambda x: {"testo": x}

luoghi = {
    "locanda": {"nome": "La locanda del Ponte", "zona": "paese", "breve": "Travi annerite, un camino, un oste che parla poco.",
        "descrizione": "Un paese di montagna, novembre 1924. La locanda e' l'unico posto caldo. Siete qui perche' il parroco, don Ettore, vi ha scritto: da tre notti qualcuno scava nel cimitero, e le tombe aperte sono vuote.",
        "uscite": [{"verso": "chiesa", "minuti": 10}, {"verso": "cimitero", "minuti": 10}]},
    "chiesa": {"nome": "La chiesa di San Galdino", "zona": "paese", "breve": "Navata fredda, ex voto, una botola chiusa dietro l'altare.",
        "descrizione": "Don Ettore vi aspetta, pallido. Dietro l'altare una botola di ferro scende alla cripta dei vecchi signori del paese. Non la apre nessuno da cinquant'anni.",
        "uscite": [{"verso": "locanda", "minuti": 10}, {"verso": "cimitero", "minuti": 5}, {"verso": "cripta", "minuti": 5, "condizione": F("botola_aperta")}]},
    "cimitero": {"nome": "Il cimitero", "zona": "paese", "breve": "Lapidi storte, terra smossa, impronte che non sono di cane.",
        "descrizione": "Tre fosse aperte di fresco. La terra e' stata scavata da sotto, non da sopra.",
        "uscite": [{"verso": "chiesa", "minuti": 5}, {"verso": "locanda", "minuti": 10}]},
    "cripta": {"nome": "La cripta", "zona": "sotto", "breve": "Volte basse, nicchie vuote, un odore dolciastro.",
        "descrizione": "Le nicchie dei morti sono state svuotate. In fondo, un cunicolo scavato nella roccia porta verso il cimitero.",
        "uscite": [{"verso": "chiesa", "minuti": 5}]},
}

azioni = [
    az("oste", "locanda", "Parla con l'oste (Diplomazia)", {"successo": [I("oste"), T("L'oste abbassa la voce: suo nonno diceva che sotto la chiesa 'mangiano i morti', e che i vecchi signori li nutrivano.")],
        "fallimento": [T("L'oste si stringe nelle spalle e torna ai suoi bicchieri.")]}, p(["Diplomazia", "Savoir-faire"])),
    az("impronte", "cimitero", "Esamina le impronte (Seguire tracce)", {"successo": [I("impronte"), T("Piedi umani, ma con unghie lunghe come artigli, e il passo di chi corre a quattro zampe. Le tracce tornano verso la chiesa.")]},
        p(["Seguire tracce", "Osservazione"]), ritentabile=True),
    az("fosse", "cimitero", "Guarda dentro le fosse", {"sempre": [{"sanita": "0/1D6", "chi": "presenti"}, I("fosse"), T("In fondo a una fossa, ossa spolpate e un brandello di sudario.")]}, minuti=5),
    az("registri", "chiesa", "Consulta i registri della parrocchia (Ricerca)", {"successo": [I("registri"), T("1871: i signori Aliprandi chiedono che nessuno scenda piu' nella cripta. 'Ci pensano loro, ai nostri morti.'")]},
        p(["Ricerca", "Storia"]), minuti=60),
    az("botola", "chiesa", "Forza la botola (Scassinare o ST)", {"successo": [F("botola_aperta"), T("Il chiavistello cede con un gemito. Dal buio sale un fiato freddo.")],
        "fallimento": [T("Il ferro resiste.")]}, p(["Scassinare", "ST"]), ritentabile=True),
    az("simboli", "cripta", "Studia i segni sulle pareti (Occultismo)", {"successo": [I("simboli"), T("Non e' una preghiera: e' un patto. Cibo in cambio di quiete.")]}, p("Occultismo")),
    az("cunicolo", "cripta", "Entra nel cunicolo", {"sempre": [{"sanita": "1/1D6", "chi": "presenti"}, {"scontro": "ghoul"}]}, cond={"non": F("ghoul_vinto")}, minuti=5),
    az("sigilla", "cripta", "Sigilla il cunicolo con le pietre (ST)", {"successo": [F("sigillato"), {"finale": "sigillato"}], "fallimento": [T("Le pietre franano. Ci vuole piu' forza.")]},
        p("ST"), cond=F("ghoul_vinto"), ritentabile=True, minuti=30),
]

creature = {"ghoul": {"nome": "Mangiatore di morti", "caratteristiche": {"ST": 13, "DX": 12, "IQ": 8, "HT": 12},
    "abilita": {"Rissa": 13}, "abilita_attacco": "Rissa", "danno": "thr+1", "tipo_danno": "cut", "rd": 1, "risposta": "schivata",
    "narrazione": {"colpisce": ["Gli artigli di {c} squarciano {i}."], "manca": ["{c} si avventa su {i} e mancano solo per un soffio."],
        "abbattuto": ["{c} si accascia con un lamento che sembra umano."]}}}

scontri = {"ghoul": {"nome": "Il mangiatore di morti", "creature": [{"tipo": "ghoul", "numero": 1}],
    "vittoria": [F("ghoul_vinto"), T("La creatura giace immobile. Il cunicolo e' libero: va chiuso, prima che altri risalgano.")],
    "sconfitta": [{"finale": "sconfitta"}], "ritirata": {"verso": "chiesa"}, "fuga": []}}

investigatori = [
    {"nome": "Livia Serra", "professione": "Giornalista", "caratteristiche": {"ST": 10, "DX": 11, "IQ": 13, "HT": 11},
     "abilita": {"Ricerca": 14, "Osservazione": 14, "Diplomazia": 12, "Storia": 12, "Armi da fuoco (Pistola)": 12, "Rissa": 11, "Occultismo": 12},
     "oggetti": ["Taccuino", "Revolver .38", "Torcia elettrica"]},
    {"nome": "Bruno Ferri", "professione": "Ex soldato", "caratteristiche": {"ST": 13, "DX": 12, "IQ": 10, "HT": 12},
     "abilita": {"Rissa": 14, "Coltello": 14, "Armi da fuoco (Fucile)": 14, "Seguire tracce": 11, "Scassinare": 10, "Pronto soccorso": 11},
     "oggetti": ["Coltello da trincea", "Torcia elettrica"]},
]

armi = {"Revolver .38": {"nome": "Revolver .38", "danno": "2d-1", "tipo": "pi", "abilita": "Armi da fuoco (Pistola)", "mischia": False, "colpi_round": 3, "munizioni": 6, "rinculo": 2},
        "Coltello da trincea": {"nome": "Coltello da trincea", "danno": "sw-2", "tipo": "cut", "abilita": "Coltello", "mischia": True}}

avventura = {
    "id": "la_cripta_di_san_galdino", "titolo": "La cripta di San Galdino", "ambientazione": "gurps_4e",
    "inizio": {"luogo": "locanda", "ora": "18:00", "testo": luoghi["locanda"]["descrizione"]},
    "luoghi": luoghi, "azioni": azioni, "eventi": [],
    "indizi": {"oste": {"titolo": "Le parole dell'oste", "testo": "Sotto la chiesa 'mangiano i morti'."},
               "impronte": {"titolo": "Impronte", "testo": "Piedi umani con artigli; le tracce tornano verso la chiesa."},
               "fosse": {"titolo": "Le fosse", "testo": "Scavate da sotto. Ossa spolpate."},
               "registri": {"titolo": "Il registro del 1871", "testo": "I signori Aliprandi vietano la cripta: 'ci pensano loro, ai nostri morti'."},
               "simboli": {"titolo": "Il patto", "testo": "Cibo in cambio di quiete."}},
    "creature": creature, "scontri": scontri, "armi": armi, "investigatori": investigatori,
    "finali": [{"id": "sigillato", "testo": "Le pietre chiudono il cunicolo. Il paese dormira', almeno per un po'."},
               {"id": "sconfitta", "testo": "La cripta si richiude su di voi. In paese, le tombe continueranno ad aprirsi."}],
    "ricompense": [{"se": F("sigillato"), "punti": 2, "nota": "ha chiuso la cripta"}],
    "mappe": {}, "collaudo": {"minuti": 2 * 1440, "passi": 600},
}

manifesto = {"formato": 1, "id": avventura["id"], "titolo": avventura["titolo"], "sistema": "gurps_4e", "autori": "Claude per il progetto GURPS",
    "descrizione": "Un paese di montagna, 1924. Qualcuno svuota le tombe del cimitero. Avventura breve per provare le regole GURPS.", "giocatori": "1-2", "durata": "30-60 minuti"}

uscita = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else QUI / "moduli"
uscita.mkdir(parents=True, exist_ok=True)
zip_path = uscita / (avventura["id"] + ".zip")
with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
    z.writestr("modulo.json", json.dumps(manifesto, ensure_ascii=False, indent=1))
    z.writestr("avventura.json", json.dumps(avventura, ensure_ascii=False, indent=1))
print(zip_path)
