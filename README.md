# Il Cartografo

Gioco d'azione e avventura in **3D** (camera prospettica ad angolo fisso) con un piccolo robot esploratore:
combattimento leale con rotolo e stamina, mondo connesso con scorciatoie e segreti, santuari-checkpoint,
oggetti che aprono nuove strade, un taccuino per annotare indizi e una **mappa che si disegna da sola**
mentre esplori. Atmosfera rilassata e misteriosa.

Motore: **Godot 4.7** (renderer Mobile). Logica pesante in **Rust** (GDExtension): audio procedurale,
validatore del livello (raggiungibilita' e progressione) e griglia di altezze.

## Il gioco in breve
- **Quattro zone sul percorso principale** (cortile, altopiano e corridoio, archivio con il Custode, fonderia) piu'
  quattro zone opzionali (la Cisterna, la camera dei tre segni, la Serra, l'Osservatorio) e un finale. Progressione a chiavi: lanterna, leva,
  ingranaggio, brace, Custode... dimostrata dal validatore Rust (6 fasi).
- **Cinque tipi di nemico** (guardiano, bruto, sentinella, scattante, Custode) con telegrafo e punti deboli.
- **Enigma dei tre segni** (alla maniera della stele), pagine di lore da raccogliere, upgrade di cuori,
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
.\tools\test.ps1                     # cargo test + 21 suite headless di Godot + controllo salvataggi (~3 min)
.\tools\test.ps1 -SkipNative         # solo Godot (se il Rust non e' cambiato)
.\tools\bench.ps1                    # benchmark (mediana su 3 giri)
.\tools\export.ps1                   # esporta la versione Windows in build\ (servono i template di Godot)
godot --path .                       # avvia il gioco
```
La cartella di build di Cargo sta fuori dal progetto (`%LOCALAPPDATA%\cartografo-build`): niente migliaia di file
da sincronizzare su OneDrive. Chiudi Godot prima di ricompilare: Windows blocca la DLL caricata.

## Struttura
| Cartella | Contenuto |
|---|---|
| `scripts/` | GDScript del gioco (robot, nemici, livello, HUD, taccuino, mappa, pausa/opzioni, touch) |
| `levels/slice.json` | Il livello **come dati**: solidi, rampe, santuari, forzieri, porte, leve, ponti, enigma, nemici, zone di luce |
| `native/carto_core` | Logica nativa pura Rust (audio procedurale, validatore del livello), testabile con `cargo test` |
| `native/carto_gd` | Involucro GDExtension che espone `carto_core` a Godot |
| `tests/` | Suite headless (`*_test.gd`): logica, livello, salvataggio, input, **partita simulata a piedi**, **duelli simulati**; piu' `bench.gd` e `shots.gd` (schermate) |
| `tools/` | Script di build, test, benchmark ed export |
| `docs/PROGRESS.md` | Stato del lavoro, numeri, lezioni imparate, prossimi passi |
| `docs/GUIDA.md` | Percorso di prova con le posizioni di santuari, forzieri, porte, pagine e nemici (si rigenera con `python tools/make_guide.py`) |

## Controlli
WASD / frecce: muovi - J o click: attacca - Spazio/Shift: rotola - Q: fiaschetta di cura - E: interagisci -
Tab: taccuino - M: mappa - Esc: pausa e opzioni (volumi, scuotimento camera, comandi, schermo intero, vignettatura, difficolta': Facile / Normale / Difficile). Gamepad mappato (A, X, B, RB, Y, Back, Start; non ancora
provato con un pad vero). Su mobile (o con `-- --carto-touch`) compaiono lo stick virtuale e i pulsanti a schermo.

Il gioco salva da solo (santuari, forzieri, chiavi, pagine, mappa) in `user://save.json`; le opzioni stanno in
`user://settings.json`. Per ripartire da zero: avviare con `-- --carto-new-game` oppure cancellare il file.
Il gioco parte da un menu (Continua / Nuova partita / Opzioni / Esci); `-- --carto-play` lo salta e apre subito la partita.

## Cosa NON e' stato verificato
Mai provato da una persona: sensazione di gioco, bilanciamento del Custode, chiarezza dell'enigma, testi (bozze),
audio all'orecchio, pad fisico, telefono, console, schermo intero. Vedi `docs/PROGRESS.md`.
