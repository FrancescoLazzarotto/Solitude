# Piattaforme

| Sistema | Stato | Dove | Provato |
|---|---|---|---|
| Windows x86_64 | fatto | `build/IlCartografo.exe` | si', su un solo portatile |
| Linux x86_64 (anche Steam Deck) | esportato da Windows | `build/linux/` | **mai avviato** |
| macOS (Intel + Apple Silicon) | esportato da Windows | `build/mac/` | **mai avviato** |
| Xbox Series X\|S, PS5 | **non si puo' ancora compilare** | - | - |

Rifare tutto: `bash tools/build_cross.sh` (parte nativa, circa mezz'ora e parecchia memoria), poi `tools\export.ps1`, `-Target Linux`, `-Target Mac` (con `-Demo` per la demo), infine `python tools/pack.py` (archivi in `build/pronti/`).

Le librerie attuali sono state ripulite con `tools/clean_native.py` (percorsi personali tolti, macOS minimo portato da 15 a 11) senza ricompilarle: `build_cross.sh` e `build.ps1` ora lo fanno da soli, ma quella ricompilazione non e' ancora stata portata a termine.
Controllato senza avviare: architetture, librerie richieste, simbolo d'ingresso, permessi di esecuzione, firma locale.

## Linux
Serve glibc 2.28 o piu' recente e Vulkan. Se scaricato fuori da Steam va reso eseguibile: `chmod +x IlCartografo.x86_64`. `libcarto.so` deve stare accanto.

## macOS
L'app ha solo una firma locale ("ad hoc"), non quella di Apple. Chi la scarica vede un avviso e deve aprirla da Impostazioni di Sistema > Privacy e sicurezza > "Apri comunque".
Per venderla servono l'iscrizione all'Apple Developer Program (a pagamento, annuale), la firma "Developer ID" e la notarizzazione. Da Windows la notarizzazione si puo' fare con `rcodesign` e le credenziali di chi pubblica.

## Xbox Series X|S e PlayStation 5
Kit di sviluppo, documentazione e console di prova sono riservati a chi e' stato approvato da Microsoft e Sony e ha firmato i loro accordi. Nessuno, nemmeno con questo codice, puo' produrre una build senza.

Situazione al 30 dicembre 2026: il 4 dicembre W4 Games ha donato alla Godot Foundation la sua tecnologia per portare i giochi Godot su PS5 e Xbox Series X|S. Sara' **gratuita per gli sviluppatori approvati**, con uscita prevista nel 2027.
Fonte: https://godotengine.org/article/godot-foundation-receives-donation-of-console-porting-technology-from-w4-games

Che cosa deve fare chi pubblica, in ordine (sono pratiche a nome di una persona o societa', non delegabili a uno strumento):
1. Iscriversi a **ID@Xbox** e a **PlayStation Partners**, presentando il gioco: filmato, descrizione, demo Windows. Tutto pronto in `build/` e `docs/STEAM.md`.
2. Una volta approvati: accordo di riservatezza, accesso ai kit, console di sviluppo.
3. Chiedere alla Godot Foundation l'accesso agli strumenti console (2027), oppure pagare uno studio che fa i port. Elenco: https://godotengine.org/consoles

Che cosa manca nel gioco, per quando arriveranno i kit:
- [ ] Parte nativa Rust (`carto.dll`: musica ed effetti sintetizzati). Sulle console probabilmente non si potra' usare cosi' com'e'. Via d'uscita semplice: suoni gia' calcolati in file, cosi' il gioco non dipende piu' dal Rust.
- [ ] Prova completa con un pad vero, senza mai toccare tastiera e mouse.
- [ ] Simboli dei tasti PlayStation: oggi i suggerimenti usano i nomi Xbox (A, X, LB...).
- [ ] Salvataggi, utenti e obiettivi tramite i servizi della console (il punto unico e' `scripts/platform.gd` e `scripts/safe_file.gd`).
- [ ] Requisiti di certificazione: sospensione e ripresa, pad scollegato, testi leggibili da lontano, nessuna voce "Esci" nel menu.
- [ ] Renderer Mobile a 4K: da misurare sulla console.
