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
5. [~] Personaggio (`regole/gurps/personaggio.gd`): attributi, secondarie,
       abilita' a punti con predefiniti, danno base, costo in punti.
       Da fare: schermata di creazione, crescita
5b. [~] Motore collegato a GURPS: l'ambientazione sceglie il sistema delle
       prove (3d6), la scheda (ST/DX/IQ/HT, PF, PA, Vol, Per, abilita' a
       livelli con predefiniti), i Tiri di Paura al posto della Sanita', i
       danni con ferite gravi, svenimento e morte. Da fare: scontri e
       inseguimenti, creazione del personaggio, crescita a punti, schermate
6. [ ] Interfaccia: abilita' e probabilita' in 3d6 al posto delle percentuali
7. [x] Ambientazione `gurps_4e`: 116 abilita' (attributo, difficolta',
       predefinito), 102 vantaggi e svantaggi da GURPS-legacy con i loro
       effetti; e' quella che il gioco carica. `cthulhu_7e` resta per le
       prove del motore
8. [ ] Pubblicazione su Pages (il flusso e' sospeso:
       `.github/workflows/pages.yml.sospeso`)

## Riferimenti

- `riferimenti/legacy/`: il codice Python delle regole del vecchio GURPS
  (Tannoiser2/GURPS-legacy), da tradurre in GDScript.
- `riferimenti/GURPS_REFERENCE.md`: il riassunto delle regole.

Le avventure non stanno qui: i moduli si compilano a parte (repository
privato) e si caricano dalla Biblioteca del gioco.
