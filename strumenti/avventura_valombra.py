"""Crea moduli/l_ultima_candela_di_valombra.zip: avventura fantasy originale per
GURPS (magia, mana, tratti, armi, orologio, tre finali). Testo e mappe originali.

Uso: python3 strumenti/avventura_valombra.py [cartella_di_uscita]
"""
import io, json, math, pathlib, random, sys, zipfile

QUI = pathlib.Path(__file__).resolve().parent.parent

F = lambda x: {"fatto": x}
NF = lambda x: {"non": {"fatto": x}}
I = lambda x: {"indizio": x}
T = lambda x: {"testo": x}
tutti = lambda *c: {"tutti": list(c)}
uno = lambda *c: {"uno": list(c)}
sa = lambda *nomi: uno(*[{"abilita_almeno": [n, 10]} for n in nomi])
def p(abilita, difficolta="normale"):
    return {"abilita": abilita if isinstance(abilita, list) else [abilita], "difficolta": difficolta}

azioni = []
def az(id, luogo, etichetta, esiti, prova=None, cond=None, minuti=10, **extra):
    d = {"id": id, "luogo": luogo, "etichetta": etichetta, "minuti": minuti, "esiti": esiti}
    if prova: d["prova"] = prova
    if cond: d["condizione"] = cond
    d.update(extra)
    azioni.append(d)

def u(verso, minuti, cond=None):
    return {"verso": verso, "minuti": minuti} | ({"condizione": cond} if cond else {})

# --- Luoghi -------------------------------------------------------------------

luoghi = {
    "piazza": {"nome": "La piazza di Valombra", "zona": "valle", "mappa": {"valle": [0.27, 0.70]},
        "breve": "Fuochi accesi a ogni angolo, facce stanche, il cielo nero.",
        "descrizione": "Sarebbe mezzogiorno, ma il sole non sorge da tre giorni. A Valombra bruciano i mobili per tenere accesi i fuochi. Sul colle, dove da cent'anni la Candela del mago Ismerio splendeva giorno e notte, la torre è spenta. Berta, la borgomastra, vi viene incontro con una lanterna in mano: «Siete arrivati. Bene. Prima della torre, però, sentite che cosa sta succedendo qui.»",
        "uscite": [u("taverna", 2), u("mulino", 15), u("bosco", 30)]},
    "taverna": {"nome": "La taverna del Gallo Muto", "zona": "valle", "mappa": {"valle": [0.15, 0.46]},
        "breve": "Il gallo dell'insegna non canta più, e nemmeno quelli veri.",
        "descrizione": "Mezzo paese dorme qui, stretto attorno al camino. Vicino alla botte del vino un vecchio pastore fissa la porta e conta sottovoce.",
        "uscite": [u("piazza", 2)]},
    "mulino": {"nome": "Il mulino di Nives", "zona": "valle", "mappa": {"valle": [0.44, 0.80]},
        "breve": "La ruota ferma, una sola finestra illuminata.",
        "descrizione": "La ruota del mulino è ferma e l'acqua del torrente scorre senza rumore. Alla finestra c'è una donna sui cinquant'anni, Nives: suo nipote Corvino è l'apprendista del mago, e non torna da tre giorni.",
        "uscite": [u("piazza", 15), u("bosco", 20)]},
    "bosco": {"nome": "Il bosco dei corvi", "zona": "valle", "mappa": {"valle": [0.56, 0.55]},
        "breve": "Tronchi fitti, occhi che riflettono le lanterne.",
        "descrizione": "Il sentiero per la torre passa tra faggi fitti. È buio pesto. Qualcosa cammina con voi, di lato, e si ferma quando vi fermate.",
        "uscite": [u("piazza", 30), u("mulino", 20), u("ponte", 20, F("lupi_risolti"))]},
    "ponte": {"nome": "Il ponte sulla forra", "zona": "valle", "mappa": {"valle": [0.72, 0.40]},
        "breve": "Un ponte sospeso, le assi marce, il vuoto sotto.",
        "descrizione": "Un ponte sospeso unisce i due lati della forra. Metà delle assi è sparita. Sotto c'è un precipizio di cui la lanterna non trova il fondo.",
        "uscite": [u("bosco", 20), u("cortile", 10, F("ponte_passato"))]},
    "cortile": {"nome": "Il cortile della torre", "zona": "torre", "mappa": {"valle": [0.86, 0.22], "torre": [0.20, 0.86]},
        "breve": "Statue di pietra, un portone chiuso, erba bruciata dal gelo.",
        "descrizione": "La torre di Ismerio sale nera contro il nero. Nel cortile l'erba è gelata in cerchi, come se il freddo fosse colato dall'alto. Il portone è chiuso e non ha serratura: solo una mano incisa nel legno.",
        "uscite": [u("ponte", 10), u("biblioteca", 2, F("portone_aperto"))]},
    "biblioteca": {"nome": "La biblioteca", "zona": "torre", "mappa": {"torre": [0.50, 0.66]},
        "breve": "Scaffali fino al soffitto, un leggio, pagine strappate.",
        "descrizione": "Il primo piano è tutto libri. Sul leggio c'è un volume aperto con tre pagine strappate. Una scala a chiocciola sale; una scaletta di pietra, dietro una tenda, scende.",
        "uscite": [u("cortile", 2), u("laboratorio", 2), u("cella", 5, F("cella_trovata"))]},
    "laboratorio": {"nome": "Il laboratorio", "zona": "torre", "mappa": {"torre": [0.50, 0.42]},
        "breve": "Alambicchi, cera colata, un armadio sigillato.",
        "descrizione": "Alambicchi, stampi da candele, cera colata sul pavimento. Sul tavolo monete d'argento e gemme sparse, come se non valessero niente. Contro il muro, un armadio sigillato con la ceralacca.",
        "uscite": [u("biblioteca", 2), u("cima", 3)]},
    "cella": {"nome": "La cella sotto la torre", "zona": "torre", "mana": "nullo", "mappa": {"torre": [0.50, 0.90]},
        "breve": "Un cerchio di piombo nel pavimento. Qui la magia tace.",
        "descrizione": "In fondo alla scaletta il mondo si fa muto: chi ha il Talento sente la magia spegnersi come un orecchio che si tappa. Dentro un cerchio di piombo, con i ceppi ai polsi, siede un vecchio. È Ismerio.",
        "uscite": [u("biblioteca", 5)]},
    "cima": {"nome": "La stanza della Candela", "zona": "torre", "mappa": {"torre": [0.50, 0.16]},
        "breve": "Vetri rotti, una candela alta come un uomo, spenta.",
        "descrizione": "L'ultima stanza è una lanterna di vetro. Al centro c'è la Candela, alta come un uomo, spenta. Un ragazzo di diciassette anni vi volta le spalle e parla con un'ombra sul muro. L'ombra non è la sua, e ha la forma di una donna.",
        "uscite": [u("laboratorio", 3)]},
}

# --- Azioni ---------------------------------------------------------------------

az("berta", "piazza", "Ascolta la borgomastra", {"sempre": [{"incontra": "berta"}, I("spariti"),
    T("«Chi resta solo al buio sparisce. Il fornaio, i due figli del sarto. Non gridano neanche. E ogni volta l'ombra sul paese si fa più spessa.» Vi mette in mano una fiala: «Olio della Candela, l'ultimo. Brucia anche dove non dovrebbe.»"), {"oggetto": "Fiala d'olio della Candela"}]}, minuti=10)
az("ronda", "piazza", "Organizza turni di guardia ai fuochi (Leadership, Tattica o Diplomazia)", {"successo": [F("ronda"), {"azzera_orologio": "buio"}, T("Nessuno resta più solo. I fuochi reggono: avete guadagnato tempo.")],
    "fallimento": [T("Hanno troppa paura per darvi retta.")]}, p(["Leadership", "Tattica", "Diplomazia"]), cond=NF("ronda"), minuti=30, ritentabile=True)
az("riposo", "taverna", "Riposate un'ora accanto al fuoco", {"sempre": [T("Un'ora di sonno a turno. Le ombre fuori dalla finestra non dormono.")]}, minuti=60, una_volta=False)
az("pastore", "taverna", "Parla con il vecchio pastore (Diplomazia o Psicologia)", {"successo": [I("madre"),
    T("«Conto i passi di Silvana. La madre di Corvino. È morta d'inverno, sul colle, sette anni fa. Da tre notti cammina intorno al paese. L'ho vista: ma non ha i piedi.»")],
    "fallimento": [T("Il vecchio ricomincia a contare da capo.")]}, p(["Diplomazia", "Psicologia"]), ritentabile=True)
az("canzone", "taverna", "Suona o canta per tenere su gli animi (Musica o Esibizione)", {"successo": [T("Per un quarto d'ora nessuno guarda la porta. Una bambina vi regala il suo portafortuna: una candelina di sego."), {"oggetto": "Candelina di sego"}],
    "fallimento": [T("Qualcuno piange. Forse era la canzone sbagliata.")]}, p(["Musica", "Esibizione"]), minuti=15)
az("nives", "mulino", "Parla con Nives", {"sempre": [{"incontra": "nives"}, I("lettera"),
    T("«È un bravo ragazzo. Ma dalla morte di sua madre non fa che leggere.» Vi mostra l'ultima lettera di Corvino: «Zia, ho trovato il modo. La Candela non tiene lontano il buio: tiene chiusa una porta. Se la spengo, lei può tornare.»")]}, minuti=15)
az("medaglione", "mulino", "Chiedi a Nives qualcosa che Corvino riconosca (Diplomazia o Savoir-faire)", {"successo": [{"oggetto": "Medaglione di Silvana"}, F("medaglione"),
    T("Nives si slaccia un medaglione. «Era di Silvana. Dentro c'è una ciocca dei suoi capelli. Ditegli che sua madre, quella vera, è qui.»")],
    "fallimento": [T("Nives scuote la testa: non si fida ancora di voi.")]}, p(["Diplomazia", "Savoir-faire", "Psicologia"]), cond={"indizio": "lettera"}, ritentabile=True)
az("ruota", "mulino", "Cerca attrezzi nel mulino (Osservazione o Perquisire)", {"successo": [{"oggetto": "Corda del mulino"}, T("Trenta braccia di buona corda e due assi solide.")],
    "fallimento": [T("Farina, topi, nient'altro che serva.")]}, p(["Osservazione", "Perquisire"]), ritentabile=True)

az("ascolta_bosco", "bosco", "Fermati e cerca di capire che cosa vi segue (Osservazione o Naturalismo)", {"successo": [I("lupi"), T("Sono lupi. Magri e terrorizzati: scappano dalla torre, e voi siete tra loro e la tana.")],
    "fallimento": [T("Foglie. Solo foglie. Forse.")]}, p(["Osservazione", "Naturalismo", "Seguire tracce"]), cond=NF("lupi_risolti"), minuti=5)
az("calma_lupi", "bosco", "Lascia passare i lupi, senza movimenti bruschi (Addestrare animali o Naturalismo)", {"successo": [F("lupi_risolti"), F("lupi_salvi"), T("Vi fate da parte. Il branco vi sfila accanto, a testa bassa. L'ultima lupa si ferma, vi guarda, e se ne va.")],
    "fallimento": [T("Un ringhio. Poi molti."), {"scontro": "lupi"}]}, p(["Addestrare animali", "Naturalismo", "Sopravvivenza"]), cond=tutti({"indizio": "lupi"}, NF("lupi_risolti")), minuti=5)
az("luce_lupi", "bosco", "Fai luce con la magia e indica ai lupi la via", {"sempre": [F("lupi_risolti"), F("lupi_salvi"), {"pm": -1, "chi": "attivo"}, T("Una luce fredda si apre tra i tronchi. I lupi scattano da quella parte, come se aspettassero solo quello.")]},
    cond=tutti(NF("lupi_risolti"), sa("Luce", "Crea fuoco")), minuti=2)
az("avanti_bosco", "bosco", "Prosegui a passo svelto", {"sempre": [T("Occhi gialli davanti. E di lato. E dietro."), {"scontro": "lupi"}]}, cond=NF("lupi_risolti"), minuti=5)

az("equilibrio", "ponte", "Passa sulle assi rimaste (Acrobazia, Arrampicarsi o DX)", {"successo": [F("ponte_passato"), T("Un passo alla volta, senza guardare giù. Dall'altra parte fissate una fune per gli altri.")],
    "fallimento": [{"danno": "1d", "chi": "attivo"}, T("Un'asse cede. Vi aggrappate per un soffio, e il fianco paga il conto.")]}, p(["Acrobazia", "Arrampicarsi", "DX"]), cond=NF("ponte_passato"), ritentabile=True)
az("corda", "ponte", "Ripara il ponte con la corda e le assi del mulino", {"sempre": [F("ponte_passato"), T("Mezz'ora di lavoro, e il ponte regge.")]}, cond=tutti(NF("ponte_passato"), {"oggetto": "Corda del mulino"}), minuti=30)
az("vola", "ponte", "Attraversa con la magia e tendi una fune", {"sempre": [F("ponte_passato"), {"pm": -2, "chi": "attivo"}, T("Il vuoto non ha peso su di voi. Un attimo, e la fune è tesa.")]}, cond=tutti(NF("ponte_passato"), sa("Levitazione", "Volo", "Teletrasporto")), minuti=5)

az("statue", "cortile", "Esamina le statue (Osservazione o Taumatologia)", {"successo": [I("statue"), T("Non sono statue: sono i guardiani di Ismerio. Uno ha le nocche scheggiate di fresco, e la testa girata verso di voi. Prima non lo era. Il collo è crepato: lì la pietra cede.")],
    "fallimento": [T("Pietra. Brutta pietra.")]}, p(["Osservazione", "Taumatologia"]))
az("portone_magia", "cortile", "Studia la mano incisa (Taumatologia, Occultismo o IQ)", {"successo": [F("portone_aperto"), T("La mano vuole calore, non forza. Ci appoggiate la vostra e aspettate, finché il legno si intiepidisce e il portone si apre senza rumore.")],
    "fallimento": [T("Il portone resta freddo. Alle vostre spalle, un raschio di pietra.")]}, p(["Taumatologia", "Occultismo", "IQ"]), cond=NF("portone_aperto"), ritentabile=True, minuti=20)
az("portone_forza", "cortile", "Forza il portone (ST o Scassinare)", {"sempre": [F("portone_aperto"), T("Il portone si schianta. Nel cortile, una statua scende dal piedistallo."), {"scontro": "guardiano"}]}, p(["ST", "Scassinare"]), cond=NF("portone_aperto"), minuti=5)

az("leggio", "biblioteca", "Leggi il libro sul leggio (Ricerca o Taumatologia)", {"successo": [I("porta"), T("«La Candela brucia dove il velo è sottile. Finché arde, la Fame resta di là. La Fame non ha volto: prende quello di chi vi manca.» Quella che Corvino ha richiamato non è sua madre.")],
    "fallimento": [T("La scrittura di Ismerio è una tortura. Serve più tempo.")]}, p(["Ricerca", "Taumatologia", "Occultismo"]), minuti=30, ritentabile=True)
az("rito", "biblioteca", "Cerca le istruzioni per riaccendere la Candela (Ricerca o Taumatologia)", {"successo": [I("rito"), T("«Si riaccende con olio e volontà. Chi la accende le dà del suo: calore, fiato, anni. Meglio in due.»")],
    "fallimento": [T("Ricette per candele profumate. Decine.")]}, p(["Ricerca", "Taumatologia"]), cond={"indizio": "porta"}, minuti=30, ritentabile=True)
az("tenda", "biblioteca", "Guarda che cosa c'è dietro la tenda (Osservazione)", {"successo": [F("cella_trovata"), T("Dietro la tenda, una scaletta scende nel buio. Dal fondo, un colpo di tosse.")],
    "fallimento": [T("Un muro. O almeno, sembra.")]}, p(["Osservazione", "Perquisire"]), cond=NF("cella_trovata"), ritentabile=True, minuti=5)
az("impara", "biblioteca", "Studia il formulario per principianti: Luce", {"sempre": [{"impara": "Luce"}]}, cond=tutti({"abilita_almeno": ["Taumatologia", 11]}, {"non": sa("Luce")}), minuti=60)

az("armadio", "laboratorio", "Apri l'armadio sigillato", {"sempre": [{"oggetto": "Pugnale d'argento"}, {"oggetto": "Balsamo di Ismerio"}, F("armadio"), T("Dentro, ordinatissimi: un pugnale d'argento e un vasetto di balsamo che profuma di timo.")]}, minuti=5)
az("balsamo", "", "Spalma il balsamo di Ismerio sulle ferite", {"sempre": [{"togli_oggetto": "Balsamo di Ismerio"}, {"cura": {"chi": "attivo", "tipo": "medicina"}}, T("Il balsamo brucia, poi scalda. La carne si chiude.")]}, cond={"oggetto": "Balsamo di Ismerio"}, minuti=10)
az("argento", "laboratorio", "Prendi le monete e le gemme sul tavolo", {"sempre": [{"oggetto": "Sacchetto di gemme"}, F("rubato"), T("Nessuno vi vede. Quasi nessuno: nello specchio in fondo alla stanza, il vostro riflesso scuote la testa.")]}, minuti=2)
az("cera", "laboratorio", "Studia la cera sul pavimento (Osservazione o Chimica)", {"successo": [I("cera"), T("Impronte leggere, da ragazzo, che salgono. E accanto, dove la cera era ancora calda, un'altra scia: come di uno strascico bagnato. Va nella stessa direzione.")],
    "fallimento": [T("Cera. Dappertutto.")]}, p(["Osservazione", "Chimica", "Criminologia"]))

az("ismerio", "cella", "Parla con Ismerio", {"sempre": [{"incontra": "ismerio"}, I("ismerio"), I("rito"),
    T("«Il ragazzo mi ha chiuso qui con il mio stesso cerchio. Bravo, a modo suo.» Tossisce. «Non è cattivo: gli manca sua madre. La cosa lassù si nutre di questo. Finché lui la vuole, lei resta. Convincetelo, oppure riaccendete la Candela: olio, e forza d'animo. Le armi la feriscono solo a metà. L'argento, un po' di più.»")]}, minuti=10)
az("libera", "cella", "Apri i ceppi (Scassinare, Meccanica o ST)", {"successo": [F("ismerio_libero"), T("I ceppi cadono. Il vecchio si alza, malfermo: «Portatemi su. Da solo non ce la faccio, ma in due la Candela pesa la metà.»")],
    "fallimento": [T("Ferro nanico. Ci vuole pazienza.")]}, p(["Scassinare", "Meccanica", "ST"]), cond=tutti({"indizio": "ismerio"}, NF("ismerio_libero")), ritentabile=True, minuti=15)

finale_aperto = tutti(NF("fame_vinta"), NF("corvino_convinto"))
az("ombra", "cima", "Guarda l'ombra sul muro", {"sempre": [{"sanita": "-2", "chi": "presenti", "fonte": "fame"}, I("ombra"), T("L'ombra gira la testa. Non ha un viso: ha il viso di chi manca a voi.")]}, cond=finale_aperto, minuti=1)
az("convinci", "cima", "Parla a Corvino di sua madre (Diplomazia o Psicologia)", {"successo": [F("corvino_convinto"), T("Il ragazzo abbassa la testa. «Mia madre mi chiamava Merlo. Lei no. Lei non lo sapeva.» Si volta verso l'ombra e dice piano: «Vattene.» L'ombra si restringe e urla senza voce. È il momento della Candela.")],
    "fallimento": [T("«State zitti! È lei, è tornata!» L'ombra gli accarezza i capelli, e cresce."), {"orologio": ["buio", 1]}]}, p(["Diplomazia", "Psicologia"], "arduo"), cond=tutti(finale_aperto, NF("medaglione")), ritentabile=True, minuti=5)
az("convinci_medaglione", "cima", "Mostra a Corvino il medaglione di Silvana (Diplomazia o Psicologia)", {"successo": [F("corvino_convinto"), T("Corvino apre il medaglione. Nell'ombra la donna senza viso allunga una mano, ma non sa che cosa sia quell'oggetto. Il ragazzo lo capisce. «Mia madre lo riconoscerebbe.» E le volta le spalle.")],
    "fallimento": [T("Corvino esita. Le dita dell'ombra gli chiudono gli occhi."), {"orologio": ["buio", 1]}]}, p(["Diplomazia", "Psicologia"]), cond=tutti(finale_aperto, F("medaglione")), ritentabile=True, minuti=5)
az("combatti", "cima", "Affronta la Fame", {"sempre": [{"sanita": "-2", "chi": "presenti", "fonte": "fame"}, T("L'ombra si stacca dal muro."), {"scontro": "fame"}]}, cond=finale_aperto, minuti=1)
pronta = uno(F("fame_vinta"), F("corvino_convinto"))
az("accendi", "cima", "Riaccendi la Candela con l'olio (Volontà)", {"successo": [{"pm": -4, "chi": "attivo"}, {"se": F("corvino_convinto"), "finale": "alba"}, {"finale": "alba_amara"}],
    "fallimento": [{"pm": -2, "chi": "attivo"}, T("La fiamma prende, trema, si spegne. Vi ha tolto il fiato: riprovate.")]}, p("Vol"),
    cond=tutti(pronta, {"oggetto": "Fiala d'olio della Candela"}, {"indizio": "rito"}, NF("ismerio_libero")), ritentabile=True, minuti=5)
az("accendi_ismerio", "cima", "Riaccendi la Candela insieme a Ismerio", {"sempre": [{"pm": -2, "chi": "attivo"}, {"se": F("corvino_convinto"), "finale": "alba"}, {"finale": "alba_amara"}]}, cond=tutti(pronta, F("ismerio_libero")), minuti=5)
az("accendi_magia", "cima", "Riaccendi la Candela con il fuoco magico", {"sempre": [{"pm": -6, "chi": "attivo"}, {"se": F("corvino_convinto"), "finale": "alba"}, {"finale": "alba_amara"}]},
    cond=tutti(pronta, sa("Crea fuoco", "Accendi fuoco"), {"indizio": "rito"}, NF("ismerio_libero")), minuti=5)
az("senza_rito", "cima", "Prova ad accendere la Candela a caso", {"sempre": [T("Lo stoppino fuma e basta. Ci dev'essere un modo: nella biblioteca, o nella testa di chi l'ha fatta.")]}, cond=tutti(pronta, {"non": {"indizio": "rito"}}), minuti=5, una_volta=False)

# --- Creature, scontri, armi ------------------------------------------------------

creature = {
    "lupo": {"nome": "Lupo", "persona": False, "caratteristiche": {"ST": 9, "DX": 12, "IQ": 4, "HT": 11}, "abilita": {"Rissa": 12}, "abilita_attacco": "Rissa", "danno": "1d-2", "tipo_danno": "cut", "rd": 1, "risposta": "schivata",
        "narrazione": {"colpisce": ["{c} azzanna {i}."], "manca": ["Le zanne di {c} si chiudono a un dito da {i}."], "abbattuto": ["{c} guaisce e si trascina via tra i cespugli."]}},
    "guardiano": {"nome": "Guardiano di pietra", "persona": False, "caratteristiche": {"ST": 15, "DX": 9, "IQ": 6, "HT": 13}, "pf_max": 14, "abilita": {"Rissa": 11}, "abilita_attacco": "Rissa", "danno": "1d+1", "tipo_danno": "cr", "rd": 3, "risposta": "schivata",
        "narrazione": {"colpisce": ["Il pugno di {c} arriva su {i} come un masso."], "manca": ["{c} spacca il selciato dove un attimo prima c'era {i}."], "abbattuto": ["{c} si ferma a metà di un passo e cade in pezzi."]}},
    "fame": {"nome": "La Fame", "persona": False, "caratteristiche": {"ST": 13, "DX": 12, "IQ": 12, "HT": 12}, "pf_max": 26, "pa_max": 24, "abilita": {"Rissa": 14, "Paura": 14, "Dolore": 14}, "abilita_attacco": "Rissa", "danno": "1d+3", "tipo_danno": "cr", "rd": 2, "risposta": "schivata",
        "incantesimi": ["Paura", "Dolore"], "probabilita_incantesimo": 0.35,
        "narrazione": {"colpisce": ["Le dita di {c} attraversano {i}, e tolgono calore."], "manca": ["{c} si allunga verso {i}, ma la lanterna la ricaccia."], "abbattuto": ["{c} si sfilaccia come fumo, e per un istante ha cento facce."]}},
}
scontri = {
    "lupi": {"nome": "Il branco", "creature": [{"tipo": "lupo", "numero": 3}], "vittoria": [F("lupi_risolti"), T("Il branco si disperde. Erano così magri.")],
        "sconfitta": [{"sposta": "piazza"}, {"rinvieni": True}, T("Vi risvegliate in piazza, coperti di mantelli. Vi hanno trovati i taglialegna."), {"orologio": ["buio", 1]}], "ritirata": {"verso": "piazza"}, "fuga": []},
    "guardiano": {"nome": "Il guardiano di pietra", "creature": [{"tipo": "guardiano", "numero": 1}], "vittoria": [T("Pietre. Di nuovo soltanto pietre.")],
        "sconfitta": [{"sposta": "ponte"}, {"rinvieni": True}, T("Il guardiano vi ha portati oltre il cancello e deposti sull'erba, quasi con garbo. Poi è tornato al suo posto."), {"orologio": ["buio", 1]}], "ritirata": {"verso": "ponte"}, "fuga": []},
    "fame": {"nome": "La Fame", "creature": [{"tipo": "fame", "numero": 1}], "vittoria": [F("fame_vinta"), T("L'ombra si ritira oltre i vetri rotti, dimezzata. Tornerà. Corvino è in ginocchio, e piange. Accendete la Candela, adesso.")],
        "sconfitta": [{"finale": "buio"}], "ritirata": {"verso": "laboratorio"}, "fuga": []},
}
armi = {"Pugnale d'argento": {"nome": "Pugnale d'argento", "danno": "thr+2", "tipo": "imp", "abilita": "Coltello", "mischia": True},
        "Spada di famiglia": {"nome": "Spada di famiglia", "danno": "sw+1", "tipo": "cut", "abilita": "Spada larga", "mischia": True}}

orologi = {"buio": {"nome": "Il buio", "massimo": 8, "ogni_minuti": 150, "passi": {
    "2": [T("Da qualche parte, in paese, un fuoco si spegne. Una porta sbatte. Qualcuno non risponde più all'appello.")],
    "4": [T("Le lanterne fanno meno luce di prima. Il buio non è più solo l'assenza del sole: pesa.")],
    "6": [T("Laggiù a Valombra sono rimasti accesi tre fuochi. Li contate due volte. Tre.")],
    "8": [{"finale": "buio"}]}}}

png = {
    "berta": {"nome": "Berta", "ruolo": "Borgomastra di Valombra", "descrizione": "Cinquant'anni, maniche rimboccate, non dorme da tre giorni. Dice solo quello che sa."},
    "nives": {"nome": "Nives", "ruolo": "Mugnaia, zia di Corvino", "descrizione": "Ha cresciuto il nipote dopo la morte della sorella Silvana. Ha paura per lui, non di lui."},
    "ismerio": {"nome": "Ismerio", "ruolo": "Mago della Candela", "descrizione": "Vecchio, ironico, stanco. Sa di aver sbagliato a non dire a Corvino che cosa c'era dietro la porta."},
}

indizi = {
    "spariti": {"titolo": "Chi resta solo sparisce", "testo": "Tre persone, tutte sole al buio. Nessun grido."},
    "madre": {"titolo": "I passi di Silvana", "testo": "Il pastore ha visto la madre di Corvino, morta sette anni fa, camminare attorno al paese. Senza piedi."},
    "lettera": {"titolo": "La lettera di Corvino", "testo": "La Candela tiene chiusa una porta. Corvino voleva aprirla per riavere sua madre."},
    "lupi": {"titolo": "I lupi scappano", "testo": "Non cacciano: fuggono dalla torre."},
    "statue": {"titolo": "I guardiani", "testo": "Le statue del cortile si muovono se si usa la forza."},
    "porta": {"titolo": "La Fame", "testo": "Di là dalla porta c'è una cosa senza volto, che prende quello di chi manca."},
    "rito": {"titolo": "Riaccendere la Candela", "testo": "Olio e volontà. Costa forze a chi la accende; in due costa meno. Anche il fuoco magico va bene."},
    "cera": {"titolo": "Due scie", "testo": "Corvino è salito in cima, e qualcosa lo ha seguito."},
    "ismerio": {"titolo": "Il consiglio di Ismerio", "testo": "Finché Corvino la vuole, lei resta. Convincerlo è la via migliore; l'argento la ferisce."},
    "ombra": {"titolo": "Il viso di chi manca", "testo": "L'ombra cambia volto secondo chi la guarda."},
}

def scheda(nome, prof, eta, car, extra, abilita, oggetti, tratti, storia, **altro):
    return {"nome": nome, "professione": prof, "eta": eta, "caratteristiche": car, "extra": extra, "abilita": abilita, "oggetti": oggetti,
        "tratti": [{"nome": t} for t in tratti], "trascorsi": {"Descrizione": storia}} | altro

investigatori = [
    scheda("Iside Valli", "Maga itinerante", 31, {"ST": 9, "DX": 11, "IQ": 13, "HT": 11}, {"PA": 3},
        {"Taumatologia": 13, "Occultismo": 12, "Ricerca": 12, "Osservazione": 12, "Attacco innato (Proiettile)": 13, "Bastone": 11,
         "Luce": 14, "Accendi fuoco": 14, "Crea fuoco": 14, "Palla di fuoco": 15, "Scudo magico": 14, "Guarigione minore": 14, "Sonno": 14, "Rileva magia": 14},
        ["Bastone", "Mantello foderato"], ["Talento Magico 2", "Curiosità"], "Ha studiato con Ismerio per un inverno. È partita sbattendo la porta, e non gli ha mai chiesto scusa.",
        incantesimi=["Luce", "Accendi fuoco", "Crea fuoco", "Palla di fuoco", "Scudo magico", "Guarigione minore", "Sonno", "Rileva magia"]),
    scheda("Ser Aldo Montefermo", "Cavaliere senza terra", 38, {"ST": 13, "DX": 12, "IQ": 10, "HT": 12}, {"PF": 1},
        {"Spada larga": 14, "Scudo": 13, "Rissa": 13, "Leadership": 11, "Tattica": 11, "Cavalcare": 12, "Savoir-faire": 11, "Pronto soccorso": 10},
        ["Spada di famiglia", "Scudo ammaccato"], ["Riflessi da Combattimento", "Fobia (Buio)", "Codice d'Onore (Gentiluomo)"], "Ha passato due notti sepolto sotto una torre crollata. Da allora dorme con la lanterna accesa, e non lo dice a nessuno.", rd=2),
    scheda("Tessa Gazza", "Ladra in cerca di redenzione", 24, {"ST": 10, "DX": 13, "IQ": 12, "HT": 11}, {"Per": 1},
        {"Scassinare": 14, "Furtività": 14, "Coltello": 14, "Arrampicarsi": 13, "Acrobazia": 13, "Osservazione": 14, "Raggirare": 12, "Meccanica": 11},
        ["Pugnale", "Grimaldelli"], ["Fortuna", "Avidità"], "Ha promesso a se stessa che questo era l'ultimo furto. Lo ha promesso undici volte."),
    scheda("Fra Teodoro", "Frate erborista", 52, {"ST": 11, "DX": 10, "IQ": 13, "HT": 12}, {},
        {"Medicina": 13, "Pronto soccorso": 15, "Diplomazia": 14, "Psicologia": 14, "Naturalismo": 13, "Addestrare animali": 12, "Teologia": 13, "Bastone": 12, "Musica": 11, "Ricerca": 12},
        ["Bastone", "Bisaccia di erbe"], ["Empatia", "Pacifismo (Riluttante a Uccidere)", "Onestà"], "Parla con i lupi e con i vedovi nello stesso modo: piano, e per primo."),
]

finali = [
    {"id": "alba", "testo": "La fiamma sale, e il vetro rotto della lanterna la moltiplica per mille. In fondo alla valle un gallo ci pensa su, poi canta. Corvino resta seduto accanto alla Candela finché il sole non gli arriva sulle mani. «La prossima volta che mi manca», dice, «vengo a dirvelo.» A Valombra, uno dopo l'altro, spengono i fuochi."},
    {"id": "alba_amara", "testo": "La Candela arde e il sole torna. La Fame è di nuovo dall'altra parte. Corvino non parla: scende la scala, passa il ponte, e non si volta. Ismerio guarda la strada per molto tempo. Avete salvato la valle. Il ragazzo dovrà salvarsi da solo."},
    {"id": "buio", "testo": "L'ultimo fuoco di Valombra si spegne con un sospiro. Nel buio qualcuno vi chiama per nome, con una voce che conoscevate. È così facile rispondere."},
]

# Le stanze della torre si scoprono intere, entrandoci.
stanze = [{"id": "s_" + l, "luoghi": [l], "punti": [[x / 1100, y / 1400] for x, y in ((a, b), (c, b), (c, d), (a, d))]}
    for l, a, b, c, d in (("cima", 225, 5, 875, 380), ("laboratorio", 290, 440, 810, 705), ("biblioteca", 290, 750, 810, 1055), ("cella", 330, 1055, 770, 1380), ("cortile", 0, 1060, 335, 1290))]

avventura = {
    "id": "l_ultima_candela_di_valombra", "titolo": "L'ultima candela di Valombra", "ambientazione": "gurps_4e", "mana": "normale",
    "inizio": {"luogo": "piazza", "ora": "12:00", "testo": luoghi["piazza"]["descrizione"]},
    "luoghi": luoghi, "azioni": azioni, "eventi": [], "orologi": orologi, "indizi": indizi, "png": png, "creature": creature, "scontri": scontri, "armi": armi,
    "investigatori": investigatori, "finali": finali,
    "ricompense": [{"se": F("corvino_convinto"), "punti": 2, "nota": "Corvino ha scelto da solo"}, {"se": F("ismerio_libero"), "punti": 1, "nota": "Ismerio è libero"}, {"se": F("lupi_salvi"), "punti": 1, "nota": "i lupi sono passati"}],
    "mappe": {"valle": {"file": "immagini/mappa_valle.png", "titolo": "La valle di Valombra", "zone": ["valle"], "velo": False}, "torre": {"file": "immagini/mappa_torre.png", "titolo": "La torre di Ismerio", "zone": ["torre"], "stanze": stanze}},
    "dormire": {"luoghi": {"taverna": "letto"}}, "collaudo": {"minuti": 2 * 1440, "passi": 800},
}

manifesto = {"formato": 1, "id": avventura["id"], "titolo": avventura["titolo"], "sistema": "gurps_4e", "autori": "Claude per il progetto GURPS",
    "descrizione": "Fantasy. Il sole non sorge da tre giorni e la torre del mago è spenta. Chi resta solo al buio sparisce. Per 1-4 personaggi da 100-150 punti; quattro già pronti, tra cui una maga.",
    "giocatori": "1-4", "durata": "2-3 ore", "copertina": "immagini/copertina.jpg"}

# --- Mappe disegnate ------------------------------------------------------------------

import cairocffi as cairo
from PIL import Image

BLU, CARTA, INK, LUCE = (0.075, 0.095, 0.15), (0.87, 0.81, 0.68), (0.20, 0.15, 0.12), (0.96, 0.74, 0.30)

def tela(w, h, fondo):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h); c = cairo.Context(s)
    c.set_source_rgb(*fondo); c.paint()
    c.select_font_face("Crimson Text", cairo.FONT_SLANT_ITALIC, cairo.FONT_WEIGHT_BOLD)
    return s, c

def scritta(c, x, y, testo, corpo, colore, alone=None):
    c.set_font_size(corpo); e = c.text_extents(testo); x -= e[2] / 2
    if alone:
        c.move_to(x, y); c.text_path(testo); c.set_source_rgba(*alone, 0.85); c.set_line_width(7); c.set_line_join(cairo.LINE_JOIN_ROUND); c.stroke()
    c.move_to(x, y); c.set_source_rgb(*colore); c.show_text(testo)

def png_di(s):
    b = io.BytesIO(); s.write_to_png(b)
    im = Image.open(io.BytesIO(b.getvalue())).convert("RGB")
    o = io.BytesIO(); im.save(o, "PNG"); return o.getvalue(), im

def curva(c, punti):
    c.move_to(*punti[0])
    for i in range(1, len(punti)):
        (x0, y0), (x1, y1) = punti[i - 1], punti[i]
        c.curve_to(x0 + (x1 - x0) * .5, y0, x0 + (x1 - x0) * .5, y1, x1, y1)

def torre_piccola(c, x, y, k, colore, luce=None):
    c.set_source_rgb(*colore); c.rectangle(x - 16 * k, y - 90 * k, 32 * k, 90 * k); c.fill()
    c.rectangle(x - 22 * k, y - 112 * k, 44 * k, 24 * k); c.fill()
    c.move_to(x - 26 * k, y - 112 * k); c.line_to(x, y - 160 * k); c.line_to(x + 26 * k, y - 112 * k); c.close_path(); c.fill()
    if luce: c.set_source_rgb(*luce); c.rectangle(x - 12 * k, y - 107 * k, 24 * k, 13 * k); c.fill()

def casa(c, x, y, k, muro, tetto, luce):
    c.set_source_rgb(*muro); c.rectangle(x - 20 * k, y - 22 * k, 40 * k, 22 * k); c.fill()
    c.set_source_rgb(*tetto); c.move_to(x - 26 * k, y - 20 * k); c.line_to(x, y - 44 * k); c.line_to(x + 26 * k, y - 20 * k); c.close_path(); c.fill()
    c.set_source_rgb(*luce); c.rectangle(x - 5 * k, y - 14 * k, 10 * k, 9 * k); c.fill()

def valle():
    W, H = 1600, 1100; r = random.Random(4); s, c = tela(W, H, CARTA)
    for _ in range(9000):
        c.set_source_rgba(0.45, 0.33, 0.18, r.random() * .07); c.arc(r.random() * W, r.random() * H, r.random() * 5, 0, 7); c.fill()
    # Monti sul bordo alto e a sinistra.
    for x, y, k in sorted([(r.uniform(40, 1240), r.uniform(150, 330), r.uniform(.8, 1.5)) for _ in range(34)], key=lambda m: m[1]):
        c.move_to(x - 70 * k, y); c.line_to(x - 6, y - 110 * k); c.line_to(x + 70 * k, y); c.set_source_rgb(.80, .72, .57); c.fill_preserve(); c.set_source_rgb(*INK); c.set_line_width(2.5); c.stroke()
        for t in range(6):
            c.move_to(x + t * 9 * k, y - 95 * k + t * 17 * k); c.line_to(x + 4 + t * 9 * k, y - 8); c.set_line_width(1.3); c.set_source_rgba(*INK, .55); c.stroke()
    # Il torrente e la forra (dentro la cornice).
    c.save(); c.rectangle(34, 34, W - 68, H - 68); c.clip()
    fiume = [(1330, 0), (1190, 250), (1180, 440), (1080, 640), (830, 840), (560, 950), (300, 1100)]
    for largo, col in ((58, (.62, .54, .42)), (34, (.38, .47, .52)), (4, (.75, .82, .82))):
        curva(c, fiume); c.set_line_width(largo); c.set_source_rgb(*col); c.stroke()
    c.restore()
    # Il sentiero.
    c.set_dash([16, 11]); c.set_line_width(6); c.set_source_rgb(.50, .24, .14)
    curva(c, [(432, 770), (704, 880)]); c.stroke(); curva(c, [(704, 880), (896, 605)]); c.stroke(); curva(c, [(432, 770), (896, 605), (1152, 440), (1376, 262)]); c.stroke(); curva(c, [(432, 770), (240, 530)]); c.stroke(); c.set_dash([])
    # Il bosco (lascia libero il sentiero).
    alberi = sorted([(r.gauss(900, 130), r.gauss(590, 85)) for _ in range(210)], key=lambda a: a[1])
    for x, y in alberi:
        if abs(x - 896) < 60 and -40 < y - 605 < 75: continue
        c.set_source_rgb(*INK); c.rectangle(x - 2, y - 4, 4, 14); c.fill()
        v = r.uniform(.22, .34); c.arc(x, y - 15, r.uniform(13, 20), 0, 7); c.set_source_rgb(v, v + .07, v - .04); c.fill_preserve(); c.set_source_rgba(*INK, .8); c.set_line_width(1.5); c.stroke()
    # Il ponte.
    c.set_line_width(9); c.set_source_rgb(.33, .20, .12); c.move_to(1100, 475); c.line_to(1212, 395); c.stroke()
    for i in range(9):
        c.move_to(1096 + i * 13, 462 - i * 9.3); c.line_to(1110 + i * 13, 484 - i * 9.3); c.set_line_width(4); c.stroke()
    for x, y in ((390, 800), (470, 812), (500, 742), (240, 515), (345, 705), (420, 715)): casa(c, x, y, 1.25, (.70, .58, .42), (.45, .18, .12), LUCE)
    casa(c, 705, 868, 1.6, (.70, .58, .42), (.35, .22, .16), LUCE)
    c.arc(752, 850, 26, 0, 7); c.set_line_width(5); c.set_source_rgb(*INK); c.stroke()
    for a in range(8): c.move_to(752, 850); c.line_to(752 + 26 * math.cos(a * math.pi / 4), 850 + 26 * math.sin(a * math.pi / 4)); c.set_line_width(2.5); c.stroke()
    c.save(); c.translate(1390, 262); c.scale(1.9, .55); c.arc(0, 0, 72, 0, 7); c.restore(); c.set_source_rgb(.70, .62, .47); c.fill()
    torre_piccola(c, 1400, 250, 1.35, INK)
    for x, y, t, k in ((432, 870, "Valombra", 46), (240, 450, "Il Gallo Muto", 30), (735, 930, "Il mulino", 32), (900, 735, "Bosco dei corvi", 38), (1310, 470, "La forra", 32), (1390, 330, "Torre di Ismerio", 36)): scritta(c, x, y, t, k, INK, CARTA)
    c.set_source_rgb(*INK); c.set_line_width(5); c.rectangle(22, 22, W - 44, H - 44); c.stroke(); c.set_line_width(1.5); c.rectangle(34, 34, W - 68, H - 68); c.stroke()
    return s

def torre():
    W, H = 1100, 1400; r = random.Random(7); s, c = tela(W, H, BLU)
    for _ in range(110): c.set_source_rgba(.8, .85, 1, r.random() * .35); c.arc(r.random() * W, r.random() * 900, r.random() * 2, 0, 7); c.fill()
    c.set_source_rgb(.05, .06, .09); c.rectangle(0, 1210, W, 190); c.fill()
    PIETRA, DENTRO = (.36, .37, .43), (.17, .16, .20)
    # Muri: la torre in sezione, quattro piani e la cella nel terreno.
    piani = [(110, 330), (460, 690), (800, 1040), (1150, 1350)]
    c.set_source_rgb(*PIETRA); c.rectangle(290, 370, 520, 850); c.fill(); c.rectangle(330, 1120, 440, 260); c.fill()
    c.rectangle(250, 90, 600, 290); c.fill(); c.move_to(225, 95); c.line_to(550, 8); c.line_to(875, 95); c.close_path(); c.set_source_rgb(.24, .14, .14); c.fill()
    for y in range(380, 1210, 26):
        for x in range(290 + (y // 26 % 2) * 22, 800, 44): c.rectangle(x, y, min(42, 810 - x), 24); c.set_source_rgba(0, 0, 0, r.uniform(.04, .22)); c.fill()
    for i, (a, b) in enumerate(piani):
        x0, x1 = ((285, 815) if i == 0 else (370, 730) if i == 3 else (330, 770)); c.set_source_rgb(*((.16, .20, .30) if i == 0 else DENTRO)); c.rectangle(x0, a, x1 - x0, b - a); c.fill()
        c.set_source_rgb(.42, .29, .18); c.rectangle(x0, b, x1 - x0, 12); c.fill()
    # Lanterna di vetro e Candela spenta.
    c.set_source_rgba(.6, .75, .9, .5); c.set_line_width(4)
    for x in range(285, 816, 106): c.move_to(x, 110); c.line_to(x, 330); c.stroke()
    c.set_source_rgb(.90, .86, .74); c.rectangle(655, 170, 44, 160); c.fill(); c.set_source_rgb(.1, .1, .1); c.rectangle(675, 152, 4, 18); c.fill()
    # Laboratorio.
    c.set_source_rgb(.42, .29, .18); c.rectangle(600, 620, 150, 10); c.rectangle(612, 630, 8, 60); c.rectangle(730, 630, 8, 60); c.rectangle(345, 540, 80, 150); c.fill()
    for x, k in ((630, (.35, .65, .55)), (675, (.75, .45, .30)), (715, (.55, .45, .75))): c.set_source_rgb(*k); c.arc(x, 604, 15, 0, 7); c.fill(); c.rectangle(x - 4, 574, 8, 20); c.fill()
    # Biblioteca.
    for y in range(815, 1030, 54):
        for x0 in (340, 640):
            x = x0
            while x < x0 + 112: w = r.randint(8, 15); h = r.randint(28, 42); c.set_source_rgb(r.uniform(.3, .6), r.uniform(.18, .34), r.uniform(.15, .32)); c.rectangle(x, y + 44 - h, w, h); c.fill(); x += w + 2
            c.set_source_rgb(.42, .29, .18); c.rectangle(x0 - 4, y + 44, 126, 6); c.fill()
    # Scale e cella col cerchio di piombo.
    c.set_source_rgb(.55, .47, .38); c.set_line_width(7)
    for a, b, x in ((1040, 690, 480), (690, 330, 455)):
        n = 11
        for i in range(n): y = a - (a - b) * i / n; c.move_to(x + 18 * math.sin(i * .9) - 20, y); c.line_to(x + 18 * math.sin(i * .9) + 20, y); c.stroke()
    for i in range(6): c.rectangle(395 + i * 12, 1052 + i * 17, 14, 17); c.fill()
    c.save(); c.translate(560, 1318); c.scale(2.6, .5); c.arc(0, 0, 50, 0, 7); c.restore(); c.set_source_rgb(.62, .66, .72); c.set_line_width(8); c.stroke()
    # Portone, cortile e guardiani.
    c.set_source_rgb(.30, .18, .10); c.rectangle(290, 1105, 42, 105); c.fill()
    for x in (95, 200): c.set_source_rgb(.45, .47, .52); c.rectangle(x - 26, 1180, 52, 30); c.rectangle(x - 15, 1105, 30, 75); c.fill(); c.arc(x, 1092, 15, 0, 7); c.fill()
    for x, y, t in ((550, 72, "La stanza della Candela"), (550, 500, "Laboratorio"), (550, 790, "Biblioteca"), (550, 1190, "La cella"), (150, 1262, "Cortile")): scritta(c, x, y, t, 36, (.95, .90, .78), BLU)
    return s

def copertina(im):
    W, H = 900, 1200; r = random.Random(2); s, c = tela(W, H, (.05, .06, .11))
    g = cairo.RadialGradient(610, 330, 10, 610, 330, 620)
    g.add_color_stop_rgba(0, .30, .33, .50, 1); g.add_color_stop_rgba(1, .05, .06, .11, 1); c.set_source(g); c.paint()
    for k, col in ((0, (.13, .15, .24)), (1, (.09, .10, .17)), (2, (.045, .05, .09))):
        c.move_to(0, H); y = 620 + k * 130
        for x in range(0, W + 60, 60): c.line_to(x, y + r.uniform(-60, 60) - (200 if k == 1 and 480 < x < 740 else 0))
        c.line_to(W, H); c.close_path(); c.set_source_rgb(*col); c.fill()
    torre_piccola(c, 612, 640, 2.2, (.03, .03, .06))
    for x, y, k in ((150, 1040, 2.2), (300, 1085, 1.8), (430, 1050, 2)):
        g = cairo.RadialGradient(x, y - 10 * k, 4, x, y - 10 * k, 95); g.add_color_stop_rgba(0, *LUCE, .55); g.add_color_stop_rgba(1, *LUCE, 0); c.set_source(g); c.arc(x, y - 10 * k, 95, 0, 7); c.fill()
        casa(c, x, y, k, (.10, .09, .12), (.05, .045, .07), LUCE)
    scritta(c, W / 2, 130, "L'ultima candela", 92, (.97, .90, .74)); scritta(c, W / 2, 222, "di Valombra", 92, (.97, .90, .74))
    b = png_di(s)[1]; o = io.BytesIO(); b.save(o, "JPEG", quality=88); return o.getvalue()

if __name__ == "__main__":
    uscita = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else QUI / "moduli"
    uscita.mkdir(parents=True, exist_ok=True)
    zip_path = uscita / (avventura["id"] + ".zip")
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("modulo.json", json.dumps(manifesto, ensure_ascii=False, indent=1))
        z.writestr("avventura.json", json.dumps(avventura, ensure_ascii=False, indent=1))
        z.writestr("immagini/mappa_valle.png", png_di(valle())[0]); z.writestr("immagini/mappa_torre.png", png_di(torre())[0])
        z.writestr("immagini/copertina.jpg", copertina(None))
    print(zip_path, len(azioni), "azioni")
