# Guida di prova (generata da `tools/make_guide.py`)

Non e' una soluzione da giocatore ma una mappa per chi prova il gioco: coordinate in metri (x, z). Si parte nel cortile (0, 7.5); il nord e' z negativo. Premi M per la mappa.

## Percorso consigliato

1. **Cortile**: pagina a sinistra, stele dei tre segni (anello, triangolo, rombo), placca dell'**anello** a (7.8, 3). Il santuario e' a (0, 6).
2. **Altopiano a nord** (rampa a (0, -4)): la **lanterna** a (-5, -10.8) apre i sentieri nascosti e un ponte. Il cuore a (0, -17.5).
3. **Corridoio a est** (6..10, -8..-20): la leva a (8, -10.5) apre il cancello-scorciatoia; l'**ingranaggio** a (7, -19) apre la porta dell'archivio.
4. **Archivio** (a nord): sala con il **Custode** (boss) a (2, -34). Il sigillo (forziere rosa) a (-4.4, -38.8) e la placca del **triangolo** a (-4.6, -30.2).
5. **Fonderia** (porta a est dell'archivio): la leva a (18, -35.5) estende il ponte sul fossato; la **brace** a (27, -42.7) e' dietro un Bruto.
6. **Sacrario**: il sigillo di brace chiude la rampa (si apre con la brace); la porta del sacrario si apre sconfiggendo il Custode. Il **nucleo** e' a (2, -42.6): apre la Citta' Copiata.
7. **Cisterna** (ovest del cortile, cancello col sigillo): placca del **rombo** a (-22, -6.4), cuore, fiaschetta e un Bruto a guardia della pedana.
8. **Camera dei segni** (sud del cortile): si apre quando le tre placche sono premute (anello, triangolo, rombo).
9. **Serra** (est del cortile): il cancello di brina si apre con la **brace**; la **lente** e' nell'angolo nord-est (26, -1.5); sulla pedana, cuore e baccello.
10. **Osservatorio** (a nord della Cisterna): il cancello si apre con la **lente**; sulla pedana la stella.
11. **Gallerie** (a est del corridoio): le **bombe** stanno nella Fonderia a (24.5, -27.2) e abbattono il muro crepato a (10, -11.5). Dentro, il **rampino** a (13.6, -7.6) fa passare la voragine; oltre, i quattro specchi (soluzione nei dati: `beam`) aprono la porta di luce. Un altro muro crepato sta a sud del cortile, a (8.5, 10).
12. **Citta' Copiata** (porta a sud del cortile, a (-8.4, 10), col nucleo): quattro quartieri attorno alla piazza, in qualunque ordine. Servono bombe o rampino per i Calchi.
13. **Chiuse** (ovest): leva a (-16, 28.4), poi zattere e leva a (-26.2, 48.2), poi zattere e leva a (-26.2, 60), infine il sigillo a (-26, 28.6). Ogni leva riempie la vasca di un'altra stanza.
14. **Lanternai** (est): sette specchi in tre stanze, da nord a sud (soluzione nei dati: `beams`). **Campane** (sud-ovest): guardiano (-11.8, 72), fornaia (-1.8, 59.6), scriba (-26.2, 64), fontana in piazza (-9, 48); l'ordine si deduce da tre pagine.
15. **Calchi** (sud-est): arena, colata col rampino, seconda arena. Con i quattro sigilli si apre la **Torre** a nord della piazza: l'altro Cartografo e poi l'**Atlante**, che non e' la fine: a (10, 27.5) si apre la pagina bianca verso il Porto.
16. **La Sagoma** (-3.2, 30.6), nella prima stanza della citta': si lascia dove si sta (tasto strumento) e i nemici comuni inseguono lei. Tiene premute le **lastre**: due nei Lanternai (18, 31) e (22, 33), due nelle Saline (-21.5, 192) e (-9, 189.5), tre nei Relitti (14.5, 205.5), (17.5, 203), (21, 209.5). Ogni forziere delle lastre la migliora; per le tre lastre servono due miglioramenti.
17. **Forzieri falsi**: (-17, 48.4) nelle Chiuse, (-26.6, 81.9) nel Margine accanto a quello vero, (23.6, 191) nei Relitti. Non fanno luce e il coperchio ogni tanto si muove; battuti, danno una fiaschetta e le bombe.
18. **Il Margine** (facoltativo; porta a sud dei Calchi, a (7, 74), dopo la seconda arena): tre disegni a un tratto disegnano i ponti; a est l'arena delle macchie; poi la Gomma (3, 102), che cancella il pavimento. La **penna del Primo** (3, 116.6) aggiunge una terza risposta davanti al tavolo del Primo.
19. **Il Porto** (0, 152..182): terzo atto. Otto abitanti, quattro incarichi, i massi facoltativi a (4, 178) che aprono il forziere (-7.8, 167.4). Le quattro terre si fanno in qualunque ordine; ognuna da' un NOME.
20. **Bosco di Rovi** (nord-ovest): massi a (-25, 175), radura con nemici, secondi massi a (-26, 160), poi il **Cervo di Rovi** (-20, 145.6): contro i tronchi si stordisce. **Crinale del Vento** (nord-est): lanterne a (22, 173), passerelle con le raffiche (si passa quando il vento cala), nove lanterne, la **Banderuola**.
21. **Saline** (sud-ovest): sentiero da guardare e ricordare, i granchi, un secondo sentiero, la **Regina di Sale**. **Relitti** (sud-est): tre specchi (soluzione nei dati), quattro campane il cui ordine sta nelle pagine, il **Capitano**.
22. **Il Bianco** (porta a sud del Porto, con i quattro nomi): l'ultimo disegno a un tratto, poi il **Bianco**, che cancella il pavimento, e il **tavolo del Primo** (0, 225.4): qui sta la scelta finale (due risposte, tre con la penna).

## Santuari (checkpoint)

| id | zona | posizione |
|---|---|---|
| shrine | Cortile e altopiano | (0, 6) |
| hall | Archivio | (7.5, -23.5) |
| cistern | Cisterna | (-13, 7.5) |
| obs | Osservatorio | (-13.5, -17.5) |
| forge | Fonderia | (18, -27.8) |
| mine | Gallerie | (12.3, -18.5) |
| city_plaza | Piazza | (-3, 40.4) |
| city_locks | Chiuse | (-17.6, 41) |
| city_lights | Lanternai | (26, 47) |
| city_bells | Campane | (-2.4, 68) |
| city_works | Calchi | (3, 71) |
| city_margin | Margine | (2.6, 78) |
| city_margin2 | Margine | (-4.8, 87.4) |
| isle_port | Porto | (0, 169.4) |
| isle_wood | Bosco di Rovi | (-15, 179.4) |
| isle_wind | Crinale del Vento | (15, 179.2) |
| isle_wind2 | Crinale del Vento | (14.6, 163.4) |
| isle_salt | Saline | (-9.4, 194.4) |
| isle_salt2 | Saline | (-13.8, 208) |
| isle_wreck | Relitti | (9.4, 194.6) |
| isle_wreck2 | Relitti | (20, 203) |
| isle_beyond | Il Bianco | (-4.4, 194.8) |

## Forzieri e ricompense

| id | zona | posizione | contenuto |
|---|---|---|---|
| lantern | Cortile e altopiano | (-5, -10.8) | chiave: lanterna |
| heart | Cortile e altopiano | (0, -17.5) | cuori +1, stamina +20 |
| cog | Cortile e altopiano | (7, -19) | chiave: ingranaggio |
| sigil | Archivio | (-4.4, -38.8) | chiave: sigillo |
| well | Cisterna | (-26.5, -1.8) | cuori +1 |
| flask | Cisterna | (-26.5, 1.8) | stamina +20, fiaschette +1 |
| edge | Camera dei segni | (0, 18.6) | cuori +1, stamina +30 |
| ember | Fonderia | (27, -42.7) | chiave: brace |
| bloom | Serra | (26.5, 4.5) | cuori +1, stamina +20 |
| seedpod | Serra | (26.5, 7.5) | stamina +20, fiaschette +1 |
| lens | Serra | (26, -1.5) | chiave: lente |
| star | Osservatorio | (-18, -24.5) | cuori +1, stamina +30, fiaschette +1 |
| bombs | Fonderia | (24.5, -27.2) | chiave: bombe |
| hook | Gallerie | (13.6, -7.6) | chiave: rampino |
| vein | Gallerie | (26, -7.6) | cuori +1, stamina +30 |
| cache | Cortile e altopiano | (8.75, 12.8) | fiaschette +1, bombe +2 |
| core | Archivio | (2, -42.6) | chiave: nucleo |
| city_vault | Citta' Copiata (ingresso) | (-1.8, 36.3) | cuori +1 |
| city_paper | Citta' Copiata (ingresso) | (-3.2, 30.6) | chiave: la Sagoma |
| city_seal_water | Chiuse | (-26, 28.6) | chiave: sigillo della goccia |
| city_vial | Chiuse | (-15.2, 60.4) | fiaschette +1 |
| city_seal_light | Lanternai | (25.4, 60.3) | chiave: sigillo della fiamma |
| city_spring | Lanternai | (26.6, 36.4) | stamina +30 |
| city_duo | Lanternai | (16.2, 33) | Sagoma +1 |
| city_seal_bells | Campane | (-25.2, 72.2) | chiave: sigillo della campana |
| city_powder | Campane | (-1, 57.45) | bombe +2 |
| city_seal_works | Calchi | (25.2, 72.2) | chiave: sigillo della mano |
| city_atlas | Torre | (7, 27.4) | chiave: Atlante |
| city_inkwell | Margine | (-26.6, 79.4) | stamina +20, bombe +1 |
| city_folio | Margine | (25.6, 86.6) | cuori +1 |
| city_quill | Margine | (3, 116.6) | chiave: penna del Primo |
| isle_port | Porto | (-7.8, 167.4) | cuori +1 |
| isle_wood | Bosco di Rovi | (-26.2, 144) | chiave: nome del Bosco |
| isle_acorn | Bosco di Rovi | (-26.8, 179.6) | stamina +20 |
| isle_wind | Crinale del Vento | (26.2, 137) | chiave: nome del Vento |
| isle_feather | Crinale del Vento | (26.8, 150.6) | fiaschette +1 |
| isle_salt | Saline | (-26.2, 233) | chiave: nome del Sale |
| isle_pearl | Saline | (-27, 185.75) | cuori +1 |
| isle_duo_salt | Saline | (-26.2, 194.2) | Sagoma +1 |
| isle_wreck | Relitti | (26.2, 226) | chiave: nome dei Relitti |
| isle_rum | Relitti | (21.8, 186.4) | bombe +2 |
| isle_duo_wreck | Relitti | (17, 211.2) | Sagoma +1 |
| isle_page | Il Bianco | (0, 225.4) | chiave: il tavolo del Primo, finale |

## Porte e cancelli

| id | si apre con | posizione |
|---|---|---|
| shortcut | leva | (6, -8.25) |
| archive | ingranaggio | (6, -20.25) |
| vault | tre segni | (-2, 10) |
| cistern | sigillo | (-10.6, 2) |
| obs | lente | (-20, -8.5) |
| serra | brace | (10, 2) |
| seal | brace | (-1, -36.5) |
| sanctum | Custode sconfitto | (0, -40.4) |
| gallery | bombe | (10, -13) |
| cache | bombe | (7.5, 10) |
| light | enigma degli specchi | (25, -12) |
| city | nucleo | (-9.75, 10) |
| city_tower | i quattro sigilli | (5.5, 37.75) |
| city_light | raggio dei Lanternai | (24, 57.25) |
| city_bells | campane in ordine | (-26.5, 68.25) |
| city_arena1 | prima arena vinta | (5.5, 61.75) |
| city_crack | bombe | (-0.25, 70.5) |
| city_works | seconda arena vinta | (24, 68.25) |
| city_works_short | seconda arena vinta | (18.5, 61.75) |
| city_throne | l'altro Cartografo sconfitto | (5.5, 29.25) |
| city_margin | seconda arena vinta | (5.5, 74) |
| isle_salt | granchi sconfitti | (-25, 215.2) |

## Pagine di lore

| id | titolo | posizione |
|---|---|---|
| courtyard | Risveglio | (-6.2, 5.5) |
| plateau | Le lanterne spente | (-2.2, -9.4) |
| terrace | Registro del cantiere | (4.6, -18) |
| corridor | Sul cancello | (9.1, -13.8) |
| hall | L'Archivio | (-4.5, -22.5) |
| cistern | L'acqua che non c'è | (-22, 6.5) |
| dais | Il bruto | (-25.6, 0) |
| vault | Tre segni | (-3.2, 19) |
| forge1 | La fucina | (19.5, -26.8) |
| forge2 | Brace | (18.5, -42) |
| serra1 | La serra | (13, 3) |
| serra2 | Il giardiniere | (25.4, 6) |
| obs1 | L'osservatorio | (-24, -20) |
| obs2 | La stella ferma | (-15.8, -22.6) |
| sanctum | Ultima pagina | (7, -42.2) |
| mine1 | Le gallerie | (16, -22.8) |
| mine2 | Il primo Cartografo | (22.4, -7.4) |
| city_road | Istruzioni per la copia | (-7.9, 17.5) |
| city_gate | Censimento | (-12.4, 36.2) |
| city_plaza | La piazza | (10.2, 48.4) |
| city_locks1 | Regola delle chiuse | (-15.4, 36.4) |
| city_locks2 | Appunto bagnato | (-26.6, 40) |
| city_lights1 | Turno di notte | (15.8, 36.6) |
| city_lights2 | Lume | (26.6, 52) |
| city_bell1 | La giornata, prima parte | (-12.4, 52) |
| city_bell2 | La giornata, seconda parte | (-15.6, 72.4) |
| city_bell3 | La giornata, ultima parte | (-12.6, 64) |
| city_works1 | Ordine di lavoro | (1.6, 52) |
| city_works2 | Scarti | (12.4, 72.6) |
| city_tower | L'ultima riga del primo | (12.2, 27.6) |
| city_margin1 | Appunto a margine | (11.8, 77.4) |
| city_margin2 | Sul disegnare | (-12.6, 79) |
| city_margin3 | Sulla Gomma | (26, 77.4) |
| city_margin4 | Per chi arriva qui | (-0.6, 113.6) |
| isle_dock | Cartello del molo | (-2.2, 153.4) |
| isle_port | Sul Bianco | (7.4, 180.4) |
| isle_wood1 | Inciso su una corteccia | (-14.4, 169.4) |
| isle_wood2 | Diario della guardaboschi | (-26.8, 164) |
| isle_wind1 | Regola dei fanalisti | (23.4, 180.4) |
| isle_wind2 | Appeso a un palo | (18.4, 164.2) |
| isle_salt1 | Per chi attraversa | (-20.4, 194.6) |
| isle_salt2 | Lettera non spedita | (-26.6, 207.6) |
| isle_wreck1 | Registro di bordo, prima parte | (23, 211.6) |
| isle_wreck2 | Registro di bordo, seconda parte | (16.6, 186.4) |
| isle_beyond1 | Sull'ultimo scoglio | (4.6, 187) |
| isle_beyond2 | Sotto una pietra, sul tavolo | (-3.8, 221) |

## Nemici per zona

- **Cortile e altopiano**: 3 guardiani, 1 sentinelle, 1 bruti
- **Archivio**: 2 sentinelle, 2 guardiani, 1 Custode
- **Cisterna**: 2 sentinelle, 1 guardiani, 1 bruti, 1 scattanti
- **Fonderia**: 2 guardiani, 1 sentinelle, 3 scattanti, 1 bruti
- **Serra**: 2 scattanti, 1 sentinelle, 1 bruti, 1 guardiani
- **Osservatorio**: 2 sentinelle, 2 guardiani, 1 bruti, 3 scattanti
- **Gallerie**: 2 guardiani, 2 scattanti, 1 bruti
- **Citta' Copiata (ingresso)**: 1 scudieri, 1 scattanti
- **Campane**: 1 guardiani, 1 scudieri, 2 scattanti, 1 scriba, 1 rammendatori, 1 Il Campanaro
- **Piazza**: 2 guardiani
- **Chiuse**: 2 scattanti, 1 bruti, 2 sentinelle, 1 forzieri falsi, 1 fuochisti, 1 scudieri, 1 La Diga
- **Lanternai**: 1 fuochisti, 2 sentinelle, 1 scattanti, 1 rammendatori, 1 Il Faro
- **Calchi**: 1 guardiani, 1 scudieri, 3 scattanti, 1 Calco Zero, 1 fuochisti, 1 rammendatori, 1 sentinelle
- **Torre**: 1 altro Cartografo
- **Margine**: 6 macchie, 1 scudieri, 1 rammendatori, 1 scriba, 1 forzieri falsi, 1 La Gomma
- **Bosco di Rovi**: 3 rovi, 2 scattanti, 1 rammendatori, 1 Il Cervo di Rovi
- **Crinale del Vento**: 4 gabbiani, 1 scriba, 1 La Banderuola
- **Saline**: 3 granchi, 1 fuochisti, 1 meduse, 1 La Regina di Sale
- **Relitti**: 3 annegati, 2 meduse, 1 forzieri falsi, 1 Il Capitano
- **Il Bianco**: 1 Il Bianco

Totali: 22 santuari, 43 forzieri, 46 pagine, 22 porte, 114 nemici.

## Timbri

| timbro | effetto | da dove |
|---|---|---|
| Eco | Il terzo colpo della catena lancia avanti una mezzaluna d'inchiostro. | forziere heart |
| Sorso svelto | Bevi in metà tempo, e senza rallentare. | forziere flask |
| Inchiostro fresco | Rotolando lasci pozze d'inchiostro che feriscono chi ci passa. | forziere seedpod |
| Pazienza | Il colpo caricato è pronto in metà tempo. | forziere vein |
| Bussola storta | Un rintocco ti avverte quando sei vicino a qualcosa che non hai ancora trovato. | forziere cache |
| Onda | Una parata riuscita spinge via e stordisce chi hai intorno. | forziere edge |
| Piede leggero | La schivata perfetta perdona molto di più. | forziere city_spring |
| Testardo | Una volta per riposo, il colpo che ti abbatterebbe ti lascia un cuore. | forziere city_folio |
| Vetro | Ogni tuo colpo fa un danno in più. Ogni colpo che prendi, anche. | forziere isle_pearl |
| Linfa | Tre nemici battuti senza farti colpire ti rendono un cuore. | forziere isle_acorn |
| Miccia corta | La schivata perfetta lascia al tuo posto uno scoppio che ferisce solo loro. | tesoro court |
| Passo doppio | L'affondo che esce dal rotolo fa il doppio del danno. | tesoro city |

## Tesori (ritagli di mappa)

| id | ritaglio | dove scavare |
|---|---|---|
| court | Archivio (-2, -23.5) | Cortile e altopiano (-6.5, -3.5) |
| city | Piazza (-12.5, 44.5) | Lanternai (16, 30.5) |
| folio | Margine (4, 81.5) | Osservatorio (-20, -16.5) |
| sea | Porto (7, 172) | Saline (-17, 194.5) |

## I Fogli (fold_data.gd)

Pagine blu in piedi; ognuna compare finita la precedente: cortile (-4.3, 6.9), archivio (1.4, -23.6), cisterna (-16.6, 5), piazza (-6.6, 42.6). Tasto mappa: guarda dall'alto e scegli la striscia (contate da 1).

1. **Il Foglio Strappato**: piega la 2, attraversa; piega la 4. Da qui in poi, accanto a un santuario la mappa si piega verso gli altri gia' usati.
2. **Le Due Meta'**: piega la 3 (la stella disegna un forziere sulla prima striscia: cuore), poi la 2 (il cerchio apre la porta), passa, piega la 4.
3. **Inchiostro Fresco**: piega la 2 e riaprila: l'inchiostro ora e' anche di la'. Leva, porta, poi piega la 4 per schiacciare i nemici.
4. **Le Forbici**: quando si fermano e tagliano, spostati e piega la loro striscia; poi spada. Alla fine Grinza fa da ponte.
5. **Segreto di Grinza**: tornata nel cortile ha quattro colori addosso. Rientrare nel quarto foglio e piegare di fila verde (5), sabbia (2 o 6), blu (3), rosa (4): dall'ultima piega aperta alla prima.

## Opzioni utili per provare

- Opzioni > **Difficolta' Facile**: colpi da 1 cuore al massimo, nemici piu' fragili.
- Avvio con `-- --carto-play --carto-new-game` salta il menu e riparte da zero.
- Finale **completo**: serve ogni pagina e ogni forziere.
