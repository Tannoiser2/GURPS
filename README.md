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
3. [ ] Prove: 3d6 sotto l'abilita' effettiva, critici, margine, confronti
       rapidi, reazioni (da `riferimenti/legacy/`)
4. [ ] Combattimento: attacco e difesa attiva (schivata, parata, blocco),
       danni e RD, soglie di ferita, shock, ferita grave, atterramento, tiri
       contro la morte, attacco/difesa totale, gittata e raffica
5. [ ] Scheda e creazione a punti; crescita con i punti personaggio
6. [ ] Interfaccia: abilita' e probabilita' in 3d6 al posto delle percentuali
7. [ ] Ambientazione `gurps_4e` al posto di `cthulhu_7e` (che resta solo
       perche' le prove del motore girino)
8. [ ] Pubblicazione su Pages (il flusso e' sospeso:
       `.github/workflows/pages.yml.sospeso`)

## Riferimenti

- `riferimenti/legacy/`: il codice Python delle regole del vecchio GURPS
  (Tannoiser2/GURPS-legacy), da tradurre in GDScript.
- `riferimenti/GURPS_REFERENCE.md`: il riassunto delle regole.

Le avventure non stanno qui: i moduli si compilano a parte (repository
privato) e si caricano dalla Biblioteca del gioco.
