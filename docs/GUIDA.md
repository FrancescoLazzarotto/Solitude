# Guida di prova (generata da `tools/make_guide.py`)

Non e' una soluzione da giocatore ma una mappa per chi prova il gioco: coordinate in metri (x, z). Si parte nel cortile (0, 7.5); il nord e' z negativo. Premi M per la mappa.

## Percorso consigliato

1. **Cortile**: pagina a sinistra, stele dei tre segni (anello, triangolo, rombo), placca dell'**anello** a (7.8, 3). Il santuario e' a (0, 6).
2. **Altopiano a nord** (rampa a (0, -4)): la **lanterna** a (-5, -10.8) apre i sentieri nascosti e un ponte. Il cuore a (0, -17.5).
3. **Corridoio a est** (6..10, -8..-20): la leva a (8, -10.5) apre il cancello-scorciatoia; l'**ingranaggio** a (7, -19) apre la porta dell'archivio.
4. **Archivio** (a nord): sala con il **Custode** (boss) a (2, -34). Il sigillo (forziere rosa) a (-4.4, -38.8) e la placca del **triangolo** a (-4.6, -30.2).
5. **Fonderia** (porta a est dell'archivio): la leva a (18, -35.5) estende il ponte sul fossato; la **brace** a (27, -42.7) e' dietro un Bruto.
6. **Sacrario**: il sigillo di brace chiude la rampa (si apre con la brace); la porta del sacrario si apre sconfiggendo il Custode. Il **nucleo** (finale) e' a (2, -42.6).
7. **Cisterna** (ovest del cortile, cancello col sigillo): placca del **rombo** a (-22, -6.4), cuore, fiaschetta e un Bruto a guardia della pedana.
8. **Camera dei segni** (sud del cortile): si apre quando le tre placche sono premute (anello, triangolo, rombo).
9. **Serra** (est del cortile): il cancello di brina si apre con la **brace**; la **lente** e' nell'angolo nord-est (26, -1.5); sulla pedana, cuore e baccello.
10. **Osservatorio** (a nord della Cisterna): il cancello si apre con la **lente**; sulla pedana la stella.
11. **Gallerie** (a est del corridoio): le **bombe** stanno nella Fonderia a (24.5, -27.2) e abbattono il muro crepato a (10, -11.5). Dentro, il **rampino** a (13.6, -7.6) fa passare la voragine; oltre, i quattro specchi (soluzione nei dati: `beam`) aprono la porta di luce. Un altro muro crepato sta a sud del cortile, a (8.5, 10).

## Santuari (checkpoint)

| id | zona | posizione |
|---|---|---|
| shrine | Cortile e altopiano | (0, 6) |
| hall | Archivio | (7.5, -23.5) |
| cistern | Cisterna | (-13, 7.5) |
| obs | Osservatorio | (-13.5, -17.5) |
| forge | Fonderia | (18, -27.8) |
| mine | Gallerie | (12.3, -18.5) |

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
| core | Archivio | (2, -42.6) | chiave: nucleo, finale |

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

## Nemici per zona

- **Cortile e altopiano**: 3 guardiani, 1 sentinelle, 1 bruti
- **Archivio**: 2 sentinelle, 2 guardiani, 1 Custode
- **Cisterna**: 2 sentinelle, 1 guardiani, 1 bruti, 1 scattanti
- **Fonderia**: 2 guardiani, 2 sentinelle, 1 bruti, 2 scattanti
- **Serra**: 2 scattanti, 1 sentinelle, 1 bruti, 1 guardiani
- **Osservatorio**: 2 sentinelle, 2 guardiani, 1 bruti, 3 scattanti
- **Gallerie**: 2 guardiani, 2 scattanti, 1 bruti

Totali: 6 santuari, 17 forzieri, 17 pagine, 11 porte, 40 nemici.

## Opzioni utili per provare

- Opzioni > **Difficolta' Facile**: colpi da 1 cuore al massimo, nemici piu' fragili.
- Avvio con `-- --carto-play --carto-new-game` salta il menu e riparte da zero.
- Finale **completo**: serve ogni pagina e ogni forziere.
