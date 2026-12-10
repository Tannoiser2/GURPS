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
5b. [ ] Collegare le regole GURPS a partita, scontro e interfaccia
       (oggi il motore usa ancora quelle del Richiamo)
6. [ ] Interfaccia: abilita' e probabilita' in 3d6 al posto delle percentuali
7. [~] Ambientazione `gurps_4e` (103 abilita' con attributo, difficolta' e
       predefinito); `cthulhu_7e` resta finche' il motore non e' collegato
8. [ ] Pubblicazione su Pages (il flusso e' sospeso:
       `.github/workflows/pages.yml.sospeso`)

## Riferimenti

- `riferimenti/legacy/`: il codice Python delle regole del vecchio GURPS
  (Tannoiser2/GURPS-legacy), da tradurre in GDScript.
- `riferimenti/GURPS_REFERENCE.md`: il riassunto delle regole.

Le avventure non stanno qui: i moduli si compilano a parte (repository
privato) e si caricano dalla Biblioteca del gioco.
