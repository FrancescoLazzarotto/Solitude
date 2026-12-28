# Materiale per la pagina Steam (bozza)

Niente di questo e' stato pubblicato. Le parti tra [quadre] le decide chi pubblica.

## Descrizione breve (massimo 300 caratteri)

**Italiano** — Ti svegli in un cortile con una mappa bianca sulla schiena. Esplora un mondo copiato casa per casa, combatti con calma, risolvi enigmi che attraversano più stanze e disegna l'ultimo foglio. O lascialo bianco. Un'avventura d'azione isometrica, senza parole di troppo.

**English** — You wake in a courtyard with a blank map on your back. Explore a world copied house by house, fight with patience, solve puzzles that span several rooms, and draw the last page. Or leave it blank. An isometric action adventure that trusts you to pay attention.

**Español** — Despiertas en un patio con un mapa en blanco a la espalda. Explora un mundo copiado casa por casa, combate con calma, resuelve enigmas que atraviesan varias salas y dibuja la última hoja. O déjala en blanco. Una aventura de acción isométrica que confía en tu atención.

**Français** — Tu te réveilles dans une cour, une carte blanche sur le dos. Explore un monde copié maison par maison, combats avec patience, résous des énigmes qui traversent plusieurs salles et dessine la dernière feuille. Ou laisse-la blanche. Une aventure d'action isométrique qui te fait confiance.

**Deutsch** — Du erwachst in einem Hof, mit einer leeren Karte auf dem Rücken. Erkunde eine Welt, die Haus für Haus kopiert wurde, kämpfe mit Ruhe, löse Rätsel, die sich über mehrere Räume ziehen, und zeichne das letzte Blatt. Oder lass es weiß. Ein isometrisches Action-Adventure, das dir vertraut.

## Descrizione lunga

**Italiano**

Qualcuno apre gli occhi in un cortile. Non ricorda il proprio nome, ma ricorda come si traccia una linea.

*Il Cartografo* è un'avventura d'azione su un piccolo robot che deve completare una mappa, e su chi aveva cominciato a disegnarla.

- **Un mondo che si richiude su se stesso.** Scorciatoie, muri crepati, ponti che esistono solo se li illumini. La mappa si disegna da sola dove passi.
- **Combattimento leale.** Ogni colpo si vede arrivare. Tre colpi in fila, un salto addosso a chi hai appena parato, una schivata all'ultimo istante. Lascia un doppio di carta a farsi inseguire al posto tuo. Ventisette tipi di avversari, dodici dei quali sono guardiani.
- **Dodici timbri che cambiano come giochi.** Un'onda quando pari, inchiostro che ferisce quando rotoli, più forza in cambio di fragilità. Ne porti pochi: scegli tu.
- **Tesori senza indirizzo.** Solo un ritaglio di mappa, girato chissà come, e una croce. Il posto devi riconoscerlo.
- **Enigmi che non stanno in una stanza sola.** Tiri una leva qui, succede di là. C'è un taccuino vero su cui scrivere e disegnare.
- **Tre atti.** Le rovine, la Città Copiata con i suoi quattro quartieri, e l'Arcipelago: il posto che qualcuno aveva copiato così bene da non tornarci più.
- **Undici favori, quarantasei pagine, tre finali.**
- **Si gioca come si vuole.** Tre difficoltà, velocità regolabile, stamina infinita, invulnerabilità, aiuto negli enigmi, segnali evidenti, scritte più grandi. Nessuna di queste blocca finali o obiettivi.

**English**

Someone opens their eyes in a courtyard. They don't remember their own name, but they remember how to draw a line.

*The Cartographer* is an action adventure about a small robot with a map to complete, and about whoever started drawing it.

- **A world that folds back on itself.** Shortcuts, cracked walls, bridges that only exist when you light them. The map draws itself where you walk.
- **Fair combat.** You can see every blow coming. Chain three blows, leap at whoever you just parried, dodge at the very last instant. Leave a paper double to be chased in your place. Twenty-seven kinds of opponent, twelve of them guardians.
- **Twelve stamps that change how you play.** A wave when you parry, ink that burns when you roll, more strength in exchange for fragility. You can only wear a few: you choose.
- **Treasure without an address.** Just a scrap of map, turned who knows which way, and a cross. Recognising the place is up to you.
- **Puzzles that don't fit in one room.** Pull a lever here, something happens over there. There's a real notebook to write and sketch in.
- **Three acts.** The ruins, the Copied City with its four quarters, and the Archipelago: the place someone copied so well that they never went back.
- **Eleven errands, forty-six pages, three endings.**
- **Play it your way.** Three difficulties, adjustable speed, endless stamina, invulnerability, puzzle help, bold signals, larger text. None of them locks endings or achievements.

## Etichette proposte

Azione, Avventura, Esplorazione, Enigmi, Isometrico, Atmosferico, Low-poly, Narrazione ambientale, Giocatore singolo, Boss, Carino, Misterioso.

## Da dichiarare nel questionario

- **Contenuto generato con IA: sì.** Codice, testi, traduzione, livelli e musica sono stati realizzati con un assistente IA. Steam chiede di dichiararlo, e la dichiarazione compare sulla pagina. Leggere le regole aggiornate prima di inviare.
- Violenza: lieve, contro automi. Niente sangue, niente contenuti per adulti.
- Lingue: italiano, inglese, spagnolo, francese e tedesco (interfaccia e sottotitoli; non c'è doppiaggio).
- Controller: comandi mappati, **mai provati con un pad vero**. Non dichiarare il supporto completo prima di averlo fatto.

## Requisiti di sistema

**Non ancora misurati su altri computer.** Il gioco è stato provato su un solo portatile con Windows 11. Prima di scrivere i requisiti minimi serve almeno una prova su un PC più debole, con la qualità "Minima".

## Obiettivi

27, elencati in `scripts/profile.gd` (`TROPHIES`): usare gli stessi id nel pannello di Steamworks. Titoli e descrizioni nelle altre lingue sono in `levels/{en,es,fr,de}.json`.

## Immagini e filmato

Tutto sta in `build/` (non versionato) e si rifà da capo:

| Cosa | Dove | Come si rifà |
|---|---|---|
| Copertine (header 920x430, small 462x174, main 1232x706, vertical 748x896) e libreria (capsule 600x900, header 920x430, hero 3840x1240, logo trasparente), con titolo italiano e inglese | `build/steam/{it,en}/` | `tests/cover.gd`, poi `tools/make_covers.py` |
| Dieci schermate 1920x1080 | `build/steam/schermate/` | `tools/make_trailer.py ... --solo-schermate` |
| Filmato di 61 secondi, 1920x1080 a 60 fotogrammi, H.264 e AAC a 48 kHz | `build/trailer/trailer_{it,en}.mp4` | `tools/make_trailer.py` (serve ffmpeg; girare richiede circa 20 minuti) |

Regole di Steam lette a dicembre 2026 (ricontrollarle prima di caricare): sulle copertine solo il titolo del gioco, nessuno slogan né premi; almeno cinque schermate 16:9 di gioco vero; filmato in inglese come base e gli altri per lingua.
- https://partner.steamgames.com/doc/store/assets/standard
- https://partner.steamgames.com/doc/store/assets/libraryassets
- https://partner.steamgames.com/doc/store/trailer

Il pianeta delle copertine è quello del menu del gioco: funziona, ma un illustratore farebbe di meglio.

## Cosa manca prima di pubblicare

1. Qualcuno che lo giochi dall'inizio alla fine.
2. Nome di autore ed editore: [da decidere]. Nei crediti oggi non compare nessuno.
3. Un controllo di inglese, spagnolo, francese e tedesco da parte di madrelingua.
4. L'ascolto di musica ed effetti: nessuno li ha ancora giudicati a orecchio.
5. Guardare il filmato con l'audio acceso: la musica è stata montata senza ascoltarla.
6. Prezzo e data: [da decidere].
