# Il Cartografo

Gioco d'azione e avventura in **3D** (camera prospettica ad angolo fisso) con un piccolo robot esploratore:
combattimento leale con rotolo e stamina, mondo connesso con scorciatoie e segreti, santuari-checkpoint,
oggetti che aprono nuove strade, un taccuino per annotare indizi e una **mappa che si disegna da sola**
mentre esplori. Atmosfera rilassata e misteriosa.

**L'idea del gioco: la mappa si piega.** Dentro i Fogli si guarda il mondo dall'alto, si sceglie una striscia e la si chiude:
due posti lontani si toccano davvero. Fuori, il mondo e' carta e china finche' non ci si passa, e prende colore intorno al robot.

Motore: **Godot 4.7** (renderer Mobile). Logica pesante in **Rust** (GDExtension): audio procedurale,
validatore del livello (raggiungibilita' e progressione) e griglia di altezze.

## Il gioco in breve
- **I Fogli** (`scripts/folds.gd`, dati in `fold_data.gd`): quattro pagine in cui si piega il terreno, con Grinza, una gru di carta che si apre un po' a ogni foglio, e un boss (le Forbici) che si batte piegandogli la mappa addosso. Finito il primo, da un santuario si piega la mappa vera per raggiungerne un altro.
- **Quattro zone sul percorso principale** (cortile, altopiano e corridoio, archivio con il Custode, fonderia) piu'
  cinque zone opzionali (la Cisterna, la camera dei tre segni, la Serra, l'Osservatorio, le Gallerie) e, dopo il nucleo, la **Citta' Copiata**: 16 riquadri di
  stanze, quattro quartieri con enigmi che attraversano piu' stanze, una torre e l'Atlante. Poi il terzo atto, **l'Arcipelago**: un porto, quattro terre sul mare
  (Bosco di Rovi, Crinale del Vento, Saline, Relitti) e il Bianco, con la scelta finale. Progressione a chiavi dimostrata dal validatore Rust (20 fasi).
- **Ventisette tipi di nemico**, dodici dei quali boss (il Custode, quattro guardiani di quartiere, l'altro Cartografo, la Gomma, cinque nell'Arcipelago) con telegrafo e punti deboli.
- **Combattimento**: catena di tre colpi con chiusura, colpo caricato (tieni premuto: rompe la corazza), parata a tempo (rimanda anche i proiettili) con contrattacco in salto,
  affondo dal rotolo, schivata perfetta. **Barili** da far rotolare addosso ai nemici, **agguati** di nemici piegati a terra come fogli.
- **Dodici timbri** che cambiano il modo di combattere (se ne portano da due a quattro) e **quattro tesori** da trovare con ritagli di mappa senza nomi.
- **Strumenti**: bombe (muri crepati, nemici corazzati) e rampino (anelli oltre il vuoto, trascina i nemici leggeri).
- **Incarichi**: undici, con oggetti da cercare in tutto il mondo.
- **Musica** generata da codice: un tema per quartiere e uno per boss, tutti sullo stesso motivo.
- **Personaggi**: nove, da Bussola a Calco Tre, piu' nove abitanti della citta' e quelli dell'Arcipelago, parlano in base ai progressi (`levels/story.json`) e ricambiano le scoperte.
- **Enigmi a griglia** nell'Arcipelago: massi da spingere, lanterne che si accendono a gruppi, sentieri da ricordare (risolvibilita' dimostrata da `tools/puzzles.py`).
- **Enigma del raggio**: quattro specchi da orientare. **Enigma dei tre segni** (alla maniera della stele), pagine di lore da raccogliere, upgrade di cuori,
  stamina e fiaschette.
- Luce, nebbia e pulviscolo cambiano da stanza a stanza.

## Requisiti
- Godot 4.7.x (`winget install GodotEngine.GodotEngine`)
- Rust stable + Visual Studio Build Tools (Windows)
- PowerShell 5.1+

## Comandi
```powershell
.\tools\build.ps1                    # compila l'estensione nativa (profilo "fast") e copia la DLL in bin/
.\tools\build.ps1 -Profile release   # con LTO
.\tools\test.ps1                     # cargo test + suite headless di Godot + controllo salvataggi (~3 min)
.\tools\test.ps1 -SkipNative         # solo Godot (se il Rust non e' cambiato)
.\tools\bench.ps1                    # benchmark (mediana su 3 giri)
.\tools\export.ps1                   # esporta la versione Windows in build\ (servono i template di Godot)
bash tools/build_cross.sh            # parte nativa per Linux e macOS, da Windows
.\tools\export.ps1 -Target Linux     # oppure Mac; con -Demo la demo
python tools/pack.py                 # archivi pronti da distribuire in build\pronti\
godot --path .                       # avvia il gioco
```
La cartella di build di Cargo sta fuori dal progetto (`%LOCALAPPDATA%\cartografo-build`): niente migliaia di file
da sincronizzare su OneDrive. Chiudi Godot prima di ricompilare: Windows blocca la DLL caricata.

## Struttura
| Cartella | Contenuto |
|---|---|
| `scripts/` | GDScript del gioco (robot, nemici, livello, HUD, taccuino, mappa, pausa/opzioni, touch) |
| `shaders/` | Pietra, foglie, fiamme, scia della spada (con `scripts/mesh_kit.gd` e `level_art.gd`: grafica tutta procedurale) |
| `levels/slice.json` | Il livello **come dati**: solidi, rampe, santuari, forzieri, porte, leve, ponti, enigma, nemici, zone di luce |
| `native/carto_core` | Logica nativa pura Rust (audio procedurale, validatore del livello), testabile con `cargo test` |
| `native/carto_gd` | Involucro GDExtension che espone `carto_core` a Godot |
| `tests/` | Suite headless (`*_test.gd`): logica, livello, salvataggio, input, **partita simulata a piedi**, **duelli simulati**; piu' `bench.gd` e `shots.gd` (schermate) |
| `tools/` | Script di build, test, benchmark ed export |
| `docs/PROGRESS.md` | Stato del lavoro, numeri, lezioni imparate, prossimi passi |
| `docs/PIATTAFORME.md` | Stato di Windows, Linux, Mac e che cosa serve per Xbox e PS5 |
| `docs/GUIDA.md` | Percorso di prova con le posizioni di santuari, forzieri, porte, pagine e nemici (si rigenera con `python tools/make_guide.py`) |

## Controlli
WASD / frecce: muovi - J o click: attacca - Spazio/Shift: rotola - K o tasto destro: para - F: strumento - R: cambia strumento - Q: fiaschetta di cura - E: interagisci -
Tab: taccuino - M: mappa - Esc: pausa e opzioni (volumi, scuotimento camera, comandi, schermo intero, vignettatura, qualita' grafica da Minima a Ultra, difficolta': Facile / Normale / Difficile). Gamepad mappato (A, X, B, LB para, RB cura, RT strumento, croce destra cambia, Y, Back, Start; non ancora
provato con un pad vero). Su mobile (o con `-- --carto-touch`) compaiono lo stick virtuale e i pulsanti a schermo.

Il gioco salva da solo (santuari, forzieri, chiavi, pagine, mappa) in `user://save.json`; le opzioni stanno in
`user://settings.json`. Per ripartire da zero: avviare con `-- --carto-new-game` oppure cancellare il file.
Il gioco parte da un menu (Continua / Nuova partita / Opzioni / Esci); `-- --carto-play` lo salta e apre subito la partita.

## Cosa NON e' stato verificato
Mai provato da una persona: sensazione di gioco, bilanciamento del Custode, chiarezza dell'enigma, testi (bozze),
audio all'orecchio, pad fisico, telefono, console, schermo intero. Vedi `docs/PROGRESS.md`.
