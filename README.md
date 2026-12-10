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
       contro la morte, attacco/difesa totale, gittata (raffica: da fare)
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
10. [ ] Magia (dati in `dati/incantesimi.json`), raffiche lunghe

Modulo di prova: `python3 strumenti/demo_gurps.py` crea
`moduli/la_cripta_di_san_galdino.zip`, una breve avventura originale per
provare prove, Tiro di Paura e scontro.

## Riferimenti

- `riferimenti/legacy/`: il codice Python delle regole del vecchio GURPS
  (Tannoiser2/GURPS-legacy), da tradurre in GDScript.
- `riferimenti/GURPS_REFERENCE.md`: il riassunto delle regole.

Le avventure non stanno qui: i moduli si compilano a parte (repository
privato) e si caricano dalla Biblioteca del gioco.
