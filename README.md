# GURPS

Gioco di ruolo GURPS 4a edizione (Lite) con Master digitale, in Godot 4.7,
per GitHub Pages e iPad.

Nasce dal motore di **Cthulhu** (Tannoiser2/Cthulhu): mappe con nebbia e
stanze, luoghi, azioni, eventi, indizi, documenti, tempo, stanze di gioco
online, voce, Master IA, editor dei moduli e partite di prova sono gli stessi.
Le regole del Richiamo di Cthulhu (d100) vanno sostituite con quelle di GURPS
(3d6 sotto l'abilita').

## Stato

1. [x] Copia del motore di Cthulhu
2. [x] Tabelle di GURPS-legacy convertite in JSON (`dati/`): abilita',
       vantaggi e svantaggi, armi, incantesimi, oggetti
3. [x] Prove: 3d6 sotto l'abilita' effettiva, critici, margine, confronti
       rapidi, reazioni, probabilita' (`regole/gurps/tiri.gd`)
4. [x] Combattimento (`regole/gurps/combattimento.gd`): attacco e difesa attiva (schivata, parata, blocco),
       danni e RD, soglie di ferita, shock, ferita grave, atterramento, tiri
       contro la morte, attacco/difesa totale, gittata, raffiche
5. [x] Personaggio (`regole/gurps/personaggio.gd`, `creazione_gurps.gd`):
       attributi, secondarie, abilita' a punti con predefiniti, danno base;
       creazione a punti con modelli, vantaggi e svantaggi (limite -50);
       crescita: punti personaggio a fine avventura, da spendere sulla scheda
6. [x] Motore collegato a GURPS: l'ambientazione sceglie il sistema delle
       prove (3d6), Tiri di Paura al posto della Sanita', scontri con difese
       attive, stordimento e tiri di coscienza, primo soccorso, inseguimenti
       (Salute/Correre a piedi, Guidare al volante)
7. [x] Interfaccia: scheda con ST/DX/IQ/HT, Vol, Per, PF, Fatica, Velocita',
       Schivata, danno spinta/fendente, RD; abilita' con livello e probabilita'
       in 3d6; ritratti e telefono con PF e Fatica
8. [x] Ambientazione `gurps_4e`: 116 abilita' (attributo, difficolta',
       predefinito), 102 vantaggi e svantaggi da GURPS-legacy con i loro
       effetti; e' quella che il gioco carica. `cthulhu_7e` resta per le
       prove del motore
9. [x] Pubblicazione su Pages
10. [x] Magia (`regole/gurps/magia_gurps.gd`): 42 incantesimi dentro e fuori
       dagli scontri, Talento Magico, energia, contraccolpi, resistenze; `mana`
       ("normale", "basso", "nullo") su un luogo o su tutta l'avventura; una
       creatura con "incantesimi" li lancia. Grimorio: `strumenti/grimorio_gurps.py`
11. [x] Raffiche lunghe (bonus per i colpi, rinculo) e catalogo di 57 armi,
       scelte alla creazione. Catalogo: `strumenti/armi_gurps.py`
12. [x] Tratti (`strumenti/tratti_gurps.py`): Fortuna (ritira due volte, vale il
       migliore), malus degli svantaggi, tiri di Autocontrollo per fobie,
       tentazioni e scrupoli secondo le parole di luoghi e azioni. Quelli solo di
       ruolo (Segreto, Nemico, Voto, Codici, Senso del Dovere) li riceve il Master IA
13. [x] Munizioni: quattro ricariche di scorta per arma, "Ricarica" costa un turno,
       fuori dagli scontri si ricarica da soli; effetto {"pf": n} per le cure della
       storia. `strumenti/bilancia.gd` misura quanto sono duri gli scontri di un modulo

Modulo di prova: `python3 strumenti/demo_gurps.py` crea
`moduli/la_cripta_di_san_galdino.zip`, una breve avventura originale per
provare prove, Tiro di Paura e scontro. `python3 strumenti/avventura_valombra.py`
(serve cairocffi) crea «L'ultima candela di Valombra», fantasy originale con
magia, mana, tratti, orologio, due mappe e quattro personaggi pronti.

## Riferimenti

- `riferimenti/legacy/`: il codice Python delle regole del vecchio GURPS
  (Tannoiser2/GURPS-legacy), da tradurre in GDScript.
- `riferimenti/GURPS_REFERENCE.md`: il riassunto delle regole.

Le avventure non stanno qui: i moduli si compilano a parte (repository
privato) e si caricano dalla Biblioteca del gioco.
