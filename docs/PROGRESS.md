# Stato del lavoro

Questo file e' la memoria del progetto: cosa esiste, cosa e' verificato, quali numeri abbiamo, cosa manca.

## Hardware di riferimento (e vincoli)
AMD Ryzen 5 3500U (4C/8T), Radeon Vega 8 (integrata), 5.9 GB RAM, ~9 GB di disco libero.
- Un `rustc` e' gia' crashato per memoria esaurita compilando `godot-core` con altro in esecuzione: build con `jobs = 2` e Godot chiuso.
- Prima compilazione completa (dipendenze di gdext): ~6 minuti. Poi `tools/build.ps1` impiega ~5 secondi.
- **Profilo release (LTO thin)**: `tools/build.ps1 -Profile release` compila in 5 min 37 s senza esaurire la RAM (jobs=2, Godot chiuso); DLL da ~4.1 MB; tutti i test passano anche con la DLL release (verificato). In gioco il rendering audio in background dura 0.9-2.9 s a seconda del carico (ma 0.78 s in isolamento) e l'accoglienza sul thread principale 50-70 ms: release e fast sono equivalenti perche' il tempo e' dominato dalla competizione con il rendering, non dal codice. Dopo aver copiato la DLL attendere qualche secondo prima di misurare: OneDrive la sincronizza e falsa le misure (visti 300 ms spuri).
- La cartella di build Cargo sta fuori da OneDrive (`%LOCALAPPDATA%\cartografo-build\target`, impostata dagli script).

## Prestazioni (1280x720, vsync OFF, percorso scriptato di 3 giri, mediana di 5 giri)
**Baseline v2** (audio attivo, benchmark corretto):

| Metrica | Valore |
|---|---|
| FPS medi | 183 |
| 1% low | 90 fps |
| Frame peggiore | 15 ms |
| Draw call | 93 |
| Fisica | ~1.1 ms/tick |
| Memoria statica | 61 MB |

**Dopo la seconda area (M4)**, stesso percorso piu' una camminata nella sala dell'archivio (mediana di 3 giri): cortile 175-205 fps, 1% low 107-143, draw call 131-147 (erano 93: ora ci sono 10 nemici, due santuari, pagine, porte, il livello e' piu' grande); sala dell'archivio ~165-185 fps, 1% low ~115-135, 146-160 draw call (picco ~190-215). Il rumore tra giri (170-210 fps) e' piu' grande delle differenze tra varianti, quindi le draw call (deterministiche) sono la metrica affidabile.
Ottimizzazioni fatte: i **solidi statici sono fusi in una mesh per (materiale, zona di 16 m)** (la collisione resta una scatola per solido; aspetto identico perche' i materiali sono triplanari in coordinate mondo; verificato con gli scatti) e le mesh di props e nemici hanno **`visibility_range_end` = 34 m** dalla camera. Risultato: -16 draw call circa (147 -> 131). Da misurare ancora: `draw calls` ripartiti (al via, 96: 55 sono il passaggio delle ombre del sole, 19 i nemici). **Aggiornamento dopo Cisterna e segni**: le draw call erano salite (al via 141, nel cortile 169). Misurando la ripartizione: ombre del sole 79, nemici ~25. Interventi: celle di fusione da 32 m (21 mesh invece di 34), distanza massima delle ombre 45 -> 32 m, nessuna ombra per mesh emissive o trasparenti (occhi, nuclei, fasci, simboli), portata di visibilita' 30 m, e i **nemici oltre 24 m dal robot non si disegnano** (`CULL_DIST`; la logica non cambia; `cull_test`). Risultato: al via 94, cortile ~123, sala ~129 (picco ~165). Le fps del portatile oscillano troppo (150-190) per un confronto fine.
Se servira' scendere, la leva piu' grande e' il passaggio delle ombre (distanza o mesh piu' semplici per i nemici), non i solidi.

Il portatile e' termicamente rumoroso (146-197 fps tra giri): **confrontare sempre mediane, e per A/B alternare le varianti** (vedi interruttori `--carto-no-audio`, `--carto-audio-norender`, `--carto-audio-nomusic`).

### Errori di misura gia' trovati (lezioni)
1. *Il "blocco da 500 ms" del baseline v1 non esisteva.* Il benchmark metteva `max_hp = 9999`: al primo attacco l'HUD costruiva 9999 `ColorRect` (10.000 nodi), che restavano a rallentare tutto il test. Il benchmark ora rende il robot invulnerabile senza toccare la vita massima. I numeri v1 (167 fps, 1% low 73) sono **da scartare**.
2. Il rendering audio all'avvio (~1.4 s di CPU in thread) cadeva dentro la finestra di misura e sembrava costare il 47% degli FPS. Il benchmark ora aspetta la fine del caricamento. A regime audio on/off e' indistinguibile.
3. Per scoprirli: loggare i contatori del motore (`Performance`) sul frame del problema (nodi, oggetti, draw call).
4. *Crash all'uscita (0xC0000005)* se il gioco veniva chiuso mentre il thread audio in Rust lavorava ancora: Godot scaricava la DLL con un thread in esecuzione al suo interno. Scoperto da `level_test` (breve, esce prima della fine del rendering). Ora il rendering e' annullabile (`AtomicBool` controllato nei cicli) e `Drop` di `CartoAudio` ferma E attende il thread. Test di regressione: "shutdown stress" in `tools/test.ps1` (uscita a 50/200/500/1200 ms, exit code 0).
6. *Nemici sul livello sbagliato e nel vuoto* (trovato rivedendo, non dai test: tutti congelavano i nemici o li mettevano su terreno piatto). La soglia di dislivello era 2.2 m ma altopiano e terrazza stanno a 2.0 m: ogni nemico elevato ingaggiava chi stava sotto, la sentinella sparava in orizzontale (non poteva colpire ma mirava, mostrava la linea e suonava) e i guardiani scendevano nel cortile; nessun controllo di caduta (nemico spinto nel vuoto a y=-198 per sempre). Ora soglia 1.2 m, mira 3D dal muso al petto, caduta (`FALL_Y`) => `_die()`. Regressione: `enemy_levels_test` (con nemici NON congelati).
7. *Formato del salvataggio fragile*: un id di forziere sconosciuto apriva "il forziere sbagliato", le chiavi erano due booleani, il checkpoint erano coordinate. Ora v2: chiavi come insieme (stesso vocabolario del validatore Rust), forzieri per id, checkpoint per id, chiavi/id ignoti ignorati, valori limitati (niente 999999 cuori), migrazione dal v1. Il formato e' pronto per le aree nuove di M4.
8. *La memoria e' il vero limite della macchina*: una corsa completa della suite (cargo + Godot) e' stata terminata dal sistema per memoria esaurita. Chiudere le altre app pesanti prima di `tools\test.ps1`, oppure usare `-SkipNative` quando il codice Rust non e' cambiato. Il disco e' sceso a 433 MB liberi: la cartella `release` di build (770 MB) si puo' cancellare, si rigenera.
9. *Test sul tempo assoluto*: "annullamento in 300 ms" falliva a 2.8 s con i test in parallelo; ora confronta un render annullato con uno completo misurato nelle stesse condizioni.
10. *Guardare, non solo misurare*: `tests/shots.gd` (con finestra, non headless) scatta schermate dei punti chiave e si legge l'immagine. Ha mostrato cio' che nessun test vedeva: la sala nuova era una scatola vuota e le pagine di lore erano rettangoli minuscoli illeggibili a camera alta. Ora arena segnata a terra, scaffali, pagine emissive con un fascio di luce. Comando: `godot --path . --script tests/shots.gd -- --carto-test --carto-no-audio --out=<cartella>`.
11. *Test di input in headless*: la finestra e' 64x64 e il contenuto viene scalato (x20): gli eventi vanno espressi in coordinate finestra (`root.get_final_transform() * pos`), altrimenti il tocco "non arriva". E `Input.parse_input_event` va seguito da `Input.flush_buffered_events()` prima di leggere lo stato.
5. *Il panning audio era ruotato di 45 gradi* (microfono con base identita', camera con yaw 45): i test "play() e' stato chiamato" non potevano accorgersene. Ora `Audio.set_listener(pos, yaw)` + test geometrico sui versori schermo-destra/schermo-alto.

## Milestone
- [x] **Prototipo giocabile**: robot (movimento, rotolo con i-frames, spada, stamina), nemico con attacco telegrafato, santuario/checkpoint, due forzieri, lanterna + ponte nascosto, leva + cancello-scorciatoia, caduta nel vuoto, taccuino (pausa del gioco).
- [x] **M0 infrastruttura**: test headless in `tests/` (salvataggi isolati in `user://test`), benchmark, script di build/test.
- [x] **M1 audio procedurale (Rust)**: 26 effetti + musica ambientale a loop senza giunture (Re dorico, 64 s), tutto sintetizzato da zero e deterministico. Rendering in un thread DENTRO Rust (gdext vieta chiamate da Thread di Godot: il processo si interrompe), 3D posizionale con ascoltatore che segue il robot, bus SFX/Music con limitatore sul master. Tutti gli eventi di gioco sono agganciati e testati.
  - Tempi (release): 26 effetti in ~120-240 ms, musica da 64 s in ~780 ms (accordi in parallelo), in background.
  - Verifica: 19 test unitari (`cargo test`) + 36 controlli d'integrazione + analisi con spettrogrammi. **Non ascoltato da un orecchio umano**: bilanciamento e gusto vanno giudicati giocando.
- [x] **M2 livello come dati + validatore Rust**. Confine delle dipendenze deciso cosi':
  - i dati del livello stanno in `levels/slice.json` (geometria, prop, nemici, chiavi); `scripts/level_data.gd` li legge e `main.gd` costruisce il mondo da li';
  - il **validatore di raggiungibilita'** e' Rust puro (`native/carto_core/src/level.rs`): mappa di altezze 2.5D a celle da 25 cm, salita max 0.45 m, cadute libere, vuoti mai, progressione a chiavi (`lantern`, `lever`) fino al punto fisso. Testato da `cargo test` (33 test) e anche esposto a Godot (`CartoLevel`: `validate`, `analyze`, `heights`);
  - la geometria si costruisce in GDScript al caricamento: una DLL mancante o bloccata non impedisce di avviare il gioco;
  - **porting a comportamento invariato**: tutti i 46 controlli di `game_test` passano con coordinate identiche al decimale;
  - **il modello coincide con la fisica**: `tests/level_test.gd` confronta le quote del modello con i raycast del motore su 1400 punti (stato iniziale e dopo lanterna+leva): 0 differenze;
  - dimostrato dal validatore: cuore e leva irraggiungibili senza lanterna; corridoio sigillato dal cortile finche' la leva non e' tirata; la scorciatoia riporta al santuario anche senza ponte; nessun oggetto orfano. **Test di mutazione**: senza staccionata vede l'aggiramento, con ponte sempre attivo vede il cuore raggiungibile;
  - fusione delle mesh dei solidi statici: fatta in M4 (vedi Prestazioni).
- [x] **M3 feeling e nemici** (tranne il pathfinding, vedi sotto):
  - **Fx** (autoload): scintille d'impatto con 8 `CPUParticles3D` riusate a rotazione + scuotimento camera (ampiezza = trauma^2, decade in ~1 s);
  - **fiaschetta di cura** (Q / RB): 3 scorte, +2 cuori dopo 0.7 s vulnerabili (si cammina piano), un colpo la interrompe senza consumarla, il santuario la ricarica;
  - **bruto**: 6 PV, lento, carica di 1.0 s, colpo da 2 cuori in raggio 2.4, si stordisce poco; **sentinella**: torretta immobile con linea di tiro, 0.85 s di mira, proiettile schivabile (spostandosi o con le i-frames del rotolo), bloccata dai muri (linea di vista);
  - i nemici hanno un `kind` nei dati del livello (`guardian`/`brute`/`sentinel`), validato da Rust; la sentinella sta sull'altopiano, il bruto sulla terrazza del cuore;
  - dissolvenza dal nero all'avvio; suoni `drink` e `shot` (28 effetti);
  - **pathfinding NON fatto, di proposito**: i nemici vanno dritti e scivolano lungo i muri (`move_and_slide`); si incastrano solo in concavita' profonde, che il livello attuale non ha. Se i livelli futuri ne avranno: `AStarGrid2D` del motore alimentato dalla griglia del validatore Rust.
  - test: `feel_test` (scintille, trauma, fiaschetta in 6 scenari), `enemy_kinds_test` (carica, danno, schivata, sentinella: mira/sparo/schivata/i-frames/muro in mezzo).
- [ ] **M4 mondo** (quasi completo; restano rifinitura e un secondo giro di contenuti)
  - [x] **salvataggio dei progressi**: `scripts/save_game.gd`, `user://save.json`, scrittura atomica, formato v2 a id (migra dal v1), ripristino istantaneo. Campi del tipo sbagliato, chiavi/id/pagine sconosciuti e valori ostili non fanno crashare. `--carto-new-game` ignora il salvataggio. Disattivato nei test tranne `save_test`/`menu_test`.
  - [x] **livello come liste con id** (santuari, cancelli, leve, ponti, pagine; forzieri guidati dai dati): `grant_key(chiave, instant)` e' l'unico punto che applica gli effetti di una chiave (ponte, cancelli, leve tirate, nemici custodi).
  - [x] **seconda area, "l'Archivio"**: ingranaggio (chiave `cog`) in fondo al corridoio -> porta dell'archivio -> sala 16x24 con santuario proprio, 2 sentinelle, 2 guardiani, il **Custode** (boss) -> chiave `warden` -> porta del sacrario -> pedana col **nucleo** (finale). 5 fasi di progressione dimostrate dal validatore Rust (niente, lanterna, leva+ingranaggio, custode, nucleo); la scorciatoia del cancello porta alla sala senza ponte; la sala non riporta indietro senza leva ne' ponte. Test di mutazione sulle due porte nuove. `level_test` confronta modello e fisica su 4 stati di chiavi (1400 punti + griglie mirate sulle porte): 0 differenze.
  - [x] **pagine di lore** (6): raccoglibili, nel taccuino ("Pagine trovate") e nel salvataggio. I testi sono BOZZE.
  - [x] **il Custode**: 10 PV, scatto da 2 cuori telegrafato; a meta' vita si infuria e ogni secondo attacco e' una nova di 10 proiettili orizzontali (rotolo o spazi tra l'uno e l'altro); barra della vita; resta sconfitto dopo santuario e salvataggio. I numeri sono una prima stima, **mai provati da una persona**.
  - [x] **finale** ("Fine della prima parte") e **menu** (Continua / Nuova partita con conferma / Esci; `--carto-play` lo salta).
  - [x] **controlli touch** (`scripts/touch_controls.gd`): stick virtuale dove tocchi + 5 pulsanti, multitocco, zona morta con forza progressiva. Solo su mobile o con `--carto-touch` (su un portatile con schermo touch restano mouse e tastiera). Su touch il mouse non e' mappato sull'attacco: il tocco emulato come clic farebbe attaccare a ogni tocco. `touch_test` (19 controlli, eventi simulati). **Mai provato su un telefono vero.**
  - [x] **comandi del pad**: `input_test` (17 controlli) prova mappatura, direzione dello stick rispetto allo schermo (camera a 45 gradi), zona morta e pulsanti con eventi simulati. **Mai provato con un pad fisico.**
  - [x] **arredo dell'archivio** e pagine ben visibili (scoperto guardando schermate vere, vedi lezione 10).
  - [x] **pausa e opzioni**: Esc / Start (e un pulsante "Pausa" sul touch) aprono il menu di pausa (Riprendi, Opzioni, Torna al menu: salva e torna al titolo). Le Opzioni (anche dal menu iniziale) hanno volume generale, musica ed effetti (applicati ai bus audio in tempo reale) e schermo intero, salvati in `user://settings.json` (scrittura atomica; valori ostili o file rotto => predefiniti). La pausa non si apre da morti, nel finale o con il taccuino aperto, e il taccuino non si apre sopra la pausa. `pause_test` (33 controlli). Lo schermo intero e' applicato solo fuori dai test e in headless non fa nulla: **mai provato su uno schermo vero**.
  - [x] **i tre segni** (enigma alla maniera della stele): la stele del cortile mostra un anello, un triangolo e un rombo dall'alto in basso; tre placche con quei simboli stanno in tre zone diverse (anello: cortile; triangolo: sala dell'archivio; rombo: Cisterna). Premute nell'ordine giusto danno la chiave `glyphs` e aprono il portale a sud del cortile, che porta a una camera con un forziere (+1 cuore, +30 stamina) e una pagina. Un ordine sbagliato spegne tutto (se il primo segno era l'anello si riparte da li'). Il validatore Rust conosce l'enigma (`glyphs` nei dati: placche raggiungibili => chiave ottenibile; simboli e id controllati); 44 test Rust; il portale e' sigillato finche' l'enigma non e' risolto (provato anche col grafo). Cercandolo ha trovato un mio errore: mezzo metro di vuoto sotto il portale. Lo stato intermedio dell'enigma non si salva (solo la chiave): al riavvio si ricomincia dal primo segno.
  - [x] **la Cisterna** (zona opzionale a ovest del cortile): il sigillo (forziere in fondo alla sala dell'archivio) apre un cancello nel muro ovest del cortile. Dentro: terzo santuario, 2 sentinelle, un guardiano, un bruto a guardia della pedana, 2 pagine, due ricompense (cuore +1 PV; fiaschetta +1 e stamina +20: nuovo bonus `max_flasks`). Nessun cambio alle 5 fasi: il sigillo arriva nella fase del custode. Rust: 42 test (nuovi: cisterna sigillata fino al sigillo e sigillo irraggiungibile prima dell'archivio; mutazione sul cancello mancante). `level_test` copre ora anche la cisterna (campione piu' largo e 5 stati di chiavi): modello e fisica ancora identici.
  - [x] **esportazione Windows** (`export_presets.cfg`, `tools/export.ps1`): exe con pck incorporato (+ `carto.dll` accanto, 109 MB totali). Il filtro include `levels/*.json` ed esclude tests/tools/docs/native. Provato: l'exe parte, carica il livello e la DLL Rust, esce con codice 0 (anche con audio). Servono i template di Godot (installati a mano solo quelli Windows: i template completi pesano 1,3 GB). Android/iOS/console non provati.
  - [ ] **Ancora da fare**: contenuti ulteriori, bilanciamento del boss a mano, rilettura dei testi, prova su telefono e con pad veri, grafica oltre i primitivi.
  - Test: 13 suite Godot (389 controlli) + 44 test Rust + shutdown stress, tutti verdi. L'ultima corsa Godot e' stata fatta con `-SkipNative` per memoria (una corsa completa precedente era stata terminata dal sistema); i test Rust erano stati eseguiti a parte, sul codice Rust identico.

## Note tecniche
- gdext (`godot` crate) `=0.5.6` carica correttamente in Godot 4.7.2 (API 4.6, runtime 4.7.2).
- **Da un `Thread` di Godot non si puo' chiamare l'estensione** (panic "different thread than main thread" e abort). Il lavoro in background va fatto con `std::thread` dentro Rust, senza toccare Godot, e ritirato dal thread principale (`start_render` / `is_render_done` / `take_render`).
- File `.gdextension` e config: scrivere SENZA BOM (PowerShell 5.1 `Set-Content -Encoding utf8` aggiunge il BOM e Godot lo rifiuta).
- PowerShell 5.1: con `$ErrorActionPreference='Stop'`, qualunque riga su stderr di un comando nativo (anche "Finished") diventa errore. Negli script che lanciano cargo/godot usare `Continue`.
- C++ (godot-cpp) non e' usato: il motore e' gia' C++ e Rust copre i casi d'uso; evita una seconda toolchain su un disco ridotto.
- `bin/carto.dll` non e' versionata: si rigenera con `tools/build.ps1`.

## Non ancora verificato
Gamepad, controlli touch/mobile, console, prestazioni su altro hardware, qualita' percepita dell'audio, export (ricordare di includere `levels/*.json` nel filtro di esportazione).
