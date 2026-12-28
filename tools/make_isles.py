"""Terzo atto: l'Arcipelago, il mondo vero. Lo chiama tools/make_city.py (che toglie prima tutto cio' che e' "city").
Coordinate locali: a ogni z si somma OZ. Pianta (x da -28 a 28, z locale):

     B3 cervo   .  molo (portale)  .   V3 banderuola
     B2 bosco   .       |          .   V2 crinale del vento
     B1 radura --- IL PORTO (centro) --- V1 lanterne
     S1 saline  .  scogliera (F1)  .   R1 relitti
     S2 S3      .  il Bianco (F2)  .   R2 R3
                   il tavolo (F3)
"""
import puzzles

OZ = 16


def build(g):
    P, d = g['P'], g['d']
    n = [0]

    for name, c in {'grass': [0.42, 0.58, 0.3], 'sand': [0.8, 0.68, 0.48], 'salt': [0.72, 0.71, 0.75], 'moor': [0.46, 0.52, 0.42],
                    'wreck': [0.5, 0.5, 0.46], 'dock': [0.5, 0.38, 0.27], 'rock': [0.42, 0.42, 0.46], 'pale': [0.62, 0.64, 0.7]}.items():
        d['materials'][name] = c

    def isle(x0, z0, x1, z1, mat, name='isle', depth=-3.0):
        n[0] += 1
        d['solids'].append({'id': 'city_v%s_%d' % (name, n[0]), 'min': [x0, depth, z0 + OZ], 'max': [x1, 0, z1 + OZ], 'mat': mat})

    def rock(x, z, w, h, dep):
        n[0] += 1
        d['solids'].append({'id': 'city_vrock_%d' % n[0], 'min': [x - w / 2, -0.5, z - dep / 2 + OZ], 'max': [x + w / 2, h, z + dep / 2 + OZ], 'mat': 'rock'})

    def bridge(i, x0, z0, x1, z1, key, span):
        P['bridges'].append({'id': 'isle_' + i, 'city': True, 'min': [x0, -0.3, z0 + OZ], 'max': [x1, 0, z1 + OZ], 'requires': key, 'span': span, 'style': 'ink'})

    # Terrazze: (x0, z0, x1, z1, altezza, materiale, rampe). Rampa: (piede x, z, cima x, z, larghezza), pendenza al massimo 0.5.
    # Tutto cio' che viene messo dentro una terrazza sale da solo alla sua quota.
    TERRACES = [
        (-9, 150, -3, 153.5, 1.4, 'grass', [(-4.25, 156.5, -4.25, 153.5, 2.0)]),
        (-28, 162, -22, 165, 1.5, 'grass', [(-18.75, 163.5, -22, 163.5, 2.4)]),
        (-28, 147, -21.5, 149, 1.2, 'grass', [(-19, 148, -21.5, 148, 1.75)]),
        (22, 161.5, 28, 165, 1.6, 'moor', [(18.5, 163.25, 22, 163.25, 2.5)]),
        (17.5, 143, 21, 149, 1.2, 'moor', [(23.5, 146, 21, 146, 3.0), (15, 145.5, 17.5, 145.5, 2.5)]),
        (-28, 170.75, -22, 173, 1.6, 'salt', [(-18.5, 171.875, -22, 171.875, 2.25)]),
        (22.5, 185, 28, 188.5, 1.3, 'dock', [(25.5, 191.25, 25.5, 188.5, 2.5)]),
        (-5, 208, 5, 213, 1.0, 'grass', [(0, 205.75, 0, 208, 3.0)]),
    ]

    def high(x, z):
        for x0, z0, x1, z1, h, _m, _r in TERRACES:
            if x0 <= x <= x1 and z0 <= z <= z1:
                return h
        return 0.0

    def on_ramp(x, z):
        for t in TERRACES:
            for ax, az, bx, bz, w in t[6]:
                along_x = az == bz
                lo, hi = (min(ax, bx), az - w / 2), (max(ax, bx), az + w / 2)
                if not along_x:
                    lo, hi = (ax - w / 2, min(az, bz)), (ax + w / 2, max(az, bz))
                if lo[0] - .4 <= x <= hi[0] + .4 and lo[1] - .4 <= z <= hi[1] + .4:
                    return True
        return False

    def lift(e, x, z):
        e['pos'][1] = round(e['pos'][1] + high(x, z), 2)

    def enemy(x, z, kind, **e):
        g['enemy'](x, z + OZ, kind, **e)
        lift(P['enemies'][-1], x, z)

    def note(i, x, z, t, s):
        g['note']('isle_' + i, x, z + OZ, t, s)
        lift(P['notes'][-1], x, z)

    def chest(i, x, z, *a, **k):
        g['chest']('isle_' + i, x, z + OZ, *a, **k)
        lift(next(c for c in P['chests'] if c['id'] == 'isle_' + i), x, z)

    def shrine(i, x, z, sx, sz):
        g['shrine']('isle_' + i, x, z + OZ, sx, sz + OZ)

    def zone(i, x0, z0, x1, z1, amb, sun, fog):
        g['zone'](i, x0, z0 + OZ, x1, z1 + OZ, amb, sun, fog)

    def put(kind, x, z, *a, **k):
        if 'y' not in k:
            k['y'] = high(x, z)
        g['put'](kind, x, z + OZ, *a, **k)

    def item(i, x, z, *a):
        g['item'](i, x, z + OZ, *a, y=high(x, z))

    def grid(i, kind, x, z, rows, pitch, toast, **extra):
        """Enigma a griglia. `pos` e' il punto da raggiungere per il validatore."""
        if kind == 'push':
            sol, safe = puzzles.solve_push(rows)
            assert sol, 'massi impossibili: ' + i
            assert safe, 'ci si puo\' chiudere dentro: ' + i
        elif kind == 'lamps':
            sol = puzzles.solve_lamps(rows)
            assert sol, 'lanterne impossibili: ' + i
        else:
            sol = extra['route']
            puzzles.check_path(len(rows[0]), len(rows), sol)
            for cy, r in enumerate(rows):
                for cx, _ in enumerate(r):
                    d['solids'].append({'id': 'city_crust_%s_%d_%d' % (i, cx, cy), 'min': [x + (cx - .5) * pitch, -0.4, z + OZ + (cy - .5) * pitch],
                                        'max': [x + (cx + .5) * pitch, 0, z + OZ + (cy + .5) * pitch], 'mat': 'salt'})
        w, h = len(rows[0]), len(rows)
        pos = [x + (sol[0][0] if kind == 'path' else -1) * pitch, 0, z + OZ + (0 if kind == 'path' else h // 2 * pitch)]
        if 'entry' in extra:
            e = extra.pop('entry')
            pos = [e[0], 0, e[1] + OZ]
        extra.pop('route', None)
        P['grids'].append(dict({'id': i, 'grants': i, 'kind': kind, 'origin': [x, z + OZ], 'pitch': pitch, 'rows': rows, 'solution': sol,
                                'pos': pos, 'radius': 1.2, 'toast': toast}, **extra))
        g['KEEP'].append((x - pitch * .5 - .6, z + OZ - pitch * .5 - .6, x + (w - .5) * pitch + .6, z + OZ + (h - .5) * pitch + .6, i))

    # --- Il passaggio: la pagina bianca dell'Atlante -------------------------------------------------------------
    P['portals'].append({'id': 'page', 'requires': 'atlas', 'radius': 1.5, 'a': [10.0, 0, 27.5], 'a_out': [9.2, 0.05, 28.6],
                         'b': [0, 0, 133.6 + OZ], 'b_out': [0, 0.05, 135.6 + OZ], 'name': "Entra nella pagina bianca", 'back': "Torna nella Città Copiata"})

    # Sentieri (solo aspetto: li legge scripts/isle_art.gd). Coordinate del mondo.
    d['paths'] = [
        [[0, 155], [0, 167.2], [-1.9, 169.2], [-1.7, 172.6], [-4.6, 174.2], [-9.2, 174.5]],
        [[-1.7, 172.6], [1.2, 174.0], [5.6, 173.6], [9.2, 174.5]],
        [[-4.6, 174.2], [-6.4, 178.4], [-8, 182.2]],
        [[5.6, 173.6], [8.5, 176.4], [8.6, 180.0], [8, 182.2]],
    ]

    for x0, z0, x1, z1, h, mat, ramps in TERRACES:
        n[0] += 1
        d['solids'].append({'id': 'city_vterr_%d' % n[0], 'min': [x0, 0, z0 + OZ], 'max': [x1, h, z1 + OZ], 'mat': mat})
        for ax, az, bx, bz, w in ramps:
            n[0] += 1
            length = abs(ax - bx) + abs(az - bz)
            assert h / length <= 0.53, ('rampa ripida', ax, az, h / length)
            d['wedges'].append({'id': 'city_vramp_%d' % n[0], 'start': [ax, 0, az + OZ], 'end': [bx, h, bz + OZ], 'width': w, 'mat': mat})
            if mat != 'dock':   # il passaggio consumato che invita a salire
                ux, uz = (bx - ax) / length, (bz - az) / length
                d['paths'].append([[ax - ux * 1.2, az - uz * 1.2 + OZ], [bx + ux * 1.0, bz + uz * 1.0 + OZ]])

    # --- Il molo e il Porto --------------------------------------------------------------------------------------
    zone('isles', -12.5, 131, 12.5, 168.5, [0.58, 0.66, 0.84], [1.0, 0.9, 0.72], [0.3, 0.44, 0.54])
    isle(-3, 132, 3, 139, 'sand')
    isle(-1.25, 139, 1.25, 150, 'dock', 'dock', -0.5)
    isle(-9, 150, 9, 166, 'grass')
    isle(-13, 157, -9, 160, 'dock', 'dock', -0.5)
    isle(9, 157, 13, 160, 'dock', 'dock', -0.5)
    isle(-9, 166, -7, 169, 'dock', 'dock', -0.5)
    isle(7, 166, 9, 169, 'dock', 'dock', -0.5)
    shrine('port', 0.0, 153.4, 1.6, 154.6)
    note('dock', -2.2, 137.4, "Cartello del molo",
         "PORTO. Abitanti: quarantuno. Un tempo quattrocentododici.\nNon sono morti. Sono stati copiati così bene che nessuno è più venuto a trovarli.")
    note('port', 7.4, 164.4, "Sul Bianco",
         "È cominciato dalle cose piccole: un sentiero che nessuno guardava, poi uno scoglio.\nIl Bianco non mangia. Aspetta che ci si dimentichi, e poi prende il posto.")
    grid('px', 'push', 3.2, 159.6, ['oo_##', '____B', '_##__', '____B'], 1.25,
         "I due massi si incastrano. Sotto il prato qualcosa scatta.\nUn forziere, da qualche parte nel porto, non è più sigillato.", optional=True)
    chest('port', -7.8, 151.4, 90, [1.0, 0.45, 0.45], "Un cuore vero, di quelli che si stancano: salute massima +1.", bonus={'max_hp': 1}, requires='px',
          sealed="Il coperchio ha due incavi rotondi, collegati a qualcosa sotto il prato.")

    # --- Il Bosco (nord-ovest): massi da spingere, rovi --------------------------------------------------------------
    zone('wood', -28.5, 120, -12.5, 166, [0.46, 0.55, 0.64], [1.0, 0.88, 0.7], [0.17, 0.28, 0.27])
    isle(-28, 152, -13, 165, 'grass')
    isle(-28, 138, -14, 149, 'grass')
    isle(-28, 126, -12, 135, 'grass')
    grid('wd1', 'push', -25.4, 156.0, ['____', '_B_o', '_B_o', '____'], 1.5,
         "Le pietre tornano al loro posto, e le radici si allungano a fare un ponte.")
    bridge('wd1', -19, 149, -16, 152, 'wd1', 'z')
    grid('wd2', 'push', -26.0, 141.2, ['____', '__#o', '__#o', 'BB__'], 1.5,
         "Il bosco sposta un piede. Ora si passa più a nord.")
    P['combos'].append({'grants': 'wdx', 'needs': ['wd2', 'wd_a']})
    bridge('wd2', -19, 135, -16, 138, 'wdx', 'z')
    bridge('wood_back', -12, 132.6, -3, 134.8, 'mb_stag', 'x')
    shrine('wood', -15.0, 163.4, -16.4, 162.4)
    for x, z, k in ((-15.6, 146.6, 'thorn'), (-17.6, 140.0, 'thorn'), (-17.6, 146.4, 'skitter'), (-15.4, 141.4, 'mender')):
        enemy(x, z, k, group='wd_a')
    enemy(-17.4, 154.4, 'thorn')
    enemy(-24.0, 163.4, 'skitter')
    enemy(-20.0, 129.6, 'stag', grants='mb_stag', toast="Il Cervo di Rovi piega le ginocchia, e dai rovi esce un fiore solo.\nLe radici si stendono fino al molo.")
    chest('wood', -26.2, 128.0, 90, [0.5, 1.0, 0.5], "Il NOME DEL BOSCO.\nNon si può scrivere. Si può solo dirlo camminando.", grants='n_wood', requires='mb_stag')
    chest('acorn', -26.8, 163.6, 90, [0.7, 0.9, 0.4], "Una ghianda piena di linfa: stamina massima +20.", bonus={'max_stamina': 20})
    note('wood1', -14.4, 153.4, "Inciso su una corteccia",
         "I massi li spostavamo in due, cantando. Uno da solo ce la fa lo stesso,\nma deve pensarci prima: non si torna indietro, si può solo spingere.")
    note('wood2', -26.8, 148.0, "Diario della guardaboschi",
         "Il Primo venne a disegnare gli alberi. Uno per uno, con le foglie.\nQuando ebbe finito la gente guardava il disegno, perché lì non pioveva mai.")

    # --- Il Crinale del Vento (nord-est): lanterne che si accendono a croce, raffiche ------------------------------------
    zone('wind', 12.5, 118, 28.5, 166, [0.56, 0.64, 0.74], [1.0, 0.95, 0.88], [0.36, 0.48, 0.6])
    isle(13, 152, 28, 165, 'moor')
    isle(13, 143, 28, 149, 'moor')
    isle(15, 136.5, 17.25, 143, 'moor', 'spine')
    isle(24, 136.5, 26.25, 143, 'moor', 'spine')
    isle(13, 131, 28, 136.5, 'moor')
    isle(13, 119, 28, 128, 'moor')
    grid('vt1', 'lamps', 20.0, 155.0, ['.x.', 'xox', '.x.'], 2.0,
         "Le lanterne restano accese tutte insieme, e il vento smette di soffiarci sopra.\nUn ponte a nord.")
    bridge('vt1', 22, 149, 25, 152, 'vt1', 'z')
    grid('vt2', 'lamps', 19.0, 132.0, ['xxx', 'xxx', 'xxx'], 1.6,
         "Nove luci sul crinale. Da lontano devono sembrare una nave.")
    bridge('vt2', 25, 128, 27.5, 131, 'vt2', 'z')
    bridge('wind_back', 3, 132.6, 13, 134.8, 'mb_vane', 'x')
    P['winds'] += [
        {'min': [13.0, 136.0 + OZ], 'max': [18.6, 143.6 + OZ], 'push': [4.6, 0.0], 'period': 4.4, 'on': 1.5, 'phase': 0.0},
        {'min': [22.6, 136.0 + OZ], 'max': [28.0, 143.6 + OZ], 'push': [-4.6, 0.0], 'period': 3.6, 'on': 1.3, 'phase': 1.2},
    ]
    shrine('wind', 15.0, 163.2, 16.6, 162.4)
    shrine('wind2', 14.6, 147.4, 16.2, 148.2)
    enemy(26.0, 154.0, 'gull')
    enemy(16.0, 154.2, 'gull')
    enemy(20.0, 145.4, 'gull')
    enemy(26.6, 147.6, 'scribe')
    enemy(14.6, 132.6, 'gull')
    enemy(20.5, 123.4, 'vane', grants='mb_vane', toast="La Banderuola fa un ultimo giro e indica una direzione sola.\nIl vento, per educazione, la segue.")
    chest('wind', 26.2, 121.0, 270, [0.6, 0.85, 1.0], "Il NOME DEL VENTO.\nCambia ogni volta che lo pronunci. È sempre giusto.", grants='n_wind', requires='mb_vane')
    chest('feather', 26.8, 134.6, 270, [0.8, 0.9, 1.0], "Una penna di gabbiano, leggerissima: fiaschette massime +1.", bonus={'max_flasks': 1})
    note('wind1', 23.4, 164.4, "Regola dei fanalisti",
         "Chi tocca una lanterna scuote anche quelle che le stanno accanto.\nTocca due volte la stessa e non hai fatto niente: l'ordine non conta, conta quali.")
    note('wind2', 18.4, 148.2, "Appeso a un palo",
         "Il vento respira. Soffia, si ferma, soffia. Passa mentre prende fiato,\ne se ti coglie a metà cammina contro, non via.")

    # --- Le Saline (sud-ovest): la crosta che regge e quella che no -----------------------------------------------------
    zone('salt', -28.5, 168.5, -8, 220, [0.54, 0.52, 0.6], [1.0, 0.86, 0.78], [0.4, 0.36, 0.45])
    isle(-28, 169, -7, 181, 'salt')
    isle(-28, 190, -12, 200, 'salt')
    isle(-28, 209, -12, 219, 'salt')
    grid('sl1', 'path', -23.75, 181.75, ['......'] * 6, 1.5, "Sei dall'altra parte. Il sale, dietro di te, si indurisce: adesso regge dovunque.",
         route=[[1, 0], [1, 1], [2, 1], [3, 1], [3, 2], [3, 3], [2, 3], [1, 3], [1, 4], [1, 5]], entry=[-22.2, 180.6])
    grid('sl2', 'path', -23.75, 200.75, ['......'] * 6, 1.5, "La seconda distesa è attraversata. Da qui il sale è sicuro.",
         route=[[4, 0], [4, 1], [5, 1], [5, 2], [4, 2], [3, 2], [2, 2], [2, 3], [2, 4], [1, 4], [0, 4], [0, 5]], entry=[-17.8, 199.6])
    rock(-26.5, 199.6, 3.0, 1.5, 0.8)
    rock(-14.0, 199.6, 4.0, 1.5, 0.8)
    g['gate']('isle_salt', [-25, 0, 199.2 + OZ], [-16, 1.8, 200 + OZ], 'sl_a', [-20.5, 0, 197.8 + OZ],
              "Una sbarra di sale grezzo. I granchi la rifanno ogni volta che qualcuno passa.\nFinché ce n'è uno in piedi.")
    shrine('salt', -9.4, 178.4, -10.8, 177.2)
    shrine('salt2', -13.8, 192.0, -15.2, 193.2)
    for x, z, k in ((-24.4, 193.0, 'crab'), (-18.6, 196.4, 'crab'), (-25.6, 197.0, 'bomber')):
        enemy(x, z, k, group='sl_a')
    enemy(-16.0, 173.0, 'crab')
    enemy(-24.6, 171.9, 'jelly')
    enemy(-20.0, 214.0, 'queen', grants='mb_queen', toast="La Regina del Sale si ritira nel guscio, e il guscio resta lì.\nIl suo sigillo si scioglie.")
    chest('salt', -26.2, 217.0, 90, [1.0, 0.75, 0.85], "Il NOME DEL SALE.\nPizzica sulla lingua, come tutte le cose vere.", grants='n_salt', requires='mb_queen')
    chest('pearl', -27.0, 169.75, 90, [1.0, 0.9, 0.95], "Una perla storta, bellissima: salute massima +1.", bonus={'max_hp': 1})
    g['duo']('duo_salt', [(-21.5, 176.0 + OZ), (-9.0, 173.5 + OZ)], "Le due lastre, una per riva della salina, scendono insieme.")
    chest('duo_salt', -26.2, 178.2, 90, [0.5, 0.95, 0.95], "Un foglio asciugato al sole e al sale.", bonus={'decoy': 1}, requires='duo_salt', sealed=g['SEALED_DUO'] % 'due')
    note('salt1', -20.4, 178.6, "Per chi attraversa",
         "Fermati sul bordo e guarda: il sale buono brilla per un momento, passo dopo passo.\nPoi si spegne. Quello che ricordi è il ponte.")
    note('salt2', -26.6, 191.6, "Lettera non spedita",
         "Hanno scritto che la Città Copiata è più pulita, e che là non si suda.\nIo il sale lo voglio sulle mani. Se no come faccio a sapere che ho lavorato?")

    # --- I Relitti (sud-est): un raggio tra gli scafi, campane di bordo ---------------------------------------------------
    zone('wreck', 8, 168.5, 28.5, 220, [0.4, 0.5, 0.56], [0.86, 0.92, 0.95], [0.16, 0.28, 0.33])
    isle(7, 169, 28, 181, 'wreck')
    isle(12, 185, 28, 197, 'wreck')
    isle(12, 201, 28, 212, 'wreck')
    P['beams'].append({'grants': 'wr1', 'color': [0.55, 0.95, 1.0],
                       'emitter': {'pos': [9.5, 0, 172.0 + OZ], 'dir': [1, 0]}, 'receiver': [13.5, 0, 179.5 + OZ],
                       'mirrors': [{'id': 'w1', 'pos': [25.5, 0, 172.0 + OZ], 'radius': 1.6, 'start': 0, 'solution': 2},
                                   {'id': 'w2', 'pos': [25.5, 0, 177.0 + OZ], 'radius': 1.6, 'start': 1, 'solution': 0},
                                   {'id': 'w3', 'pos': [13.5, 0, 177.0 + OZ], 'radius': 1.6, 'start': 3, 'solution': 0}]})
    # Pezzi di scafo sui bordi: fermano il raggio quando uno specchio e' girato male (se no attraversa tutto l'arcipelago).
    for hx, hz, w, dep in ((25.5, 169.3, 2.4, .6), (27.7, 172.0, .6, 1.8), (27.7, 177.0, .6, 1.8), (25.5, 180.7, 2.0, .6), (13.5, 169.3, 2.0, .6), (7.35, 177.0, .7, 1.8)):
        n[0] += 1
        d['solids'].append({'id': 'city_vhull_%d' % n[0], 'min': [round(hx - w / 2, 2), -0.4, hz - dep / 2 + OZ], 'max': [round(hx + w / 2, 2), 1.35, hz + dep / 2 + OZ], 'mat': 'dock'})
    bridge('wr1', 18, 181, 21, 185, 'wr1', 'z')
    P['bells'].append({'grants': 'wr2', 'bells': [
        {'id': 'bow', 'name': 'la campana della Fortuna', 'pos': [25.6, high(25.6, 187.2), 187.2 + OZ], 'radius': 1.8, 'pitch': 0.8, 'color': [0.4, 0.8, 0.95]},
        {'id': 'mast', 'name': 'la campana della Pazienza', 'pos': [14.2, 0, 194.6 + OZ], 'radius': 1.8, 'pitch': 1.0, 'color': [0.9, 0.8, 0.5]},
        {'id': 'stern', 'name': 'la campana della Nonna Ada', 'pos': [14.4, 0, 187.2 + OZ], 'radius': 1.8, 'pitch': 1.26, 'color': [0.95, 0.55, 0.5]},
        {'id': 'keel', 'name': 'la campana senza nome', 'pos': [25.4, 0, 194.8 + OZ], 'radius': 1.8, 'pitch': 1.5, 'color': [0.7, 0.7, 0.8]}]})
    bridge('wr2', 18, 197, 21, 201, 'wr2', 'z')
    shrine('wreck', 9.4, 178.6, 10.8, 177.4)
    shrine('wreck2', 20.0, 187.0, 21.4, 188.0)
    enemy(17.0, 174.4, 'drowned')
    enemy(22.4, 179.2, 'drowned')
    enemy(18.6, 171.0, 'jelly')
    enemy(23.6, 175.0, 'mimic', yaw=90)
    enemy(18.4, 193.4, 'drowned')
    enemy(22.6, 191.6, 'jelly')
    enemy(20.0, 207.0, 'captain', grants='mb_captain', toast="Il Capitano si toglie il cappello, che è quasi tutto quello che resta di lui.\n«Finalmente. Tenevo il timone da un pezzo.»")
    chest('wreck', 26.2, 210.0, 270, [0.4, 0.85, 1.0], "Il NOME DEL MARE.\nÈ lungo. Ci vuole tutta la vita per dirlo bene.", grants='n_wreck', requires='mb_captain')
    chest('rum', 21.8, 170.4, 0, [1.0, 0.7, 0.3], "Polvere da sparo asciutta, per miracolo: bombe massime +2.", bonus={'max_bombs': 2})
    g['duo']('duo_wreck', [(14.5, 189.5 + OZ), (17.5, 187.0 + OZ), (21.0, 193.5 + OZ)], "Tre lastre, tre te. Per un attimo la nave ha di nuovo un equipaggio.")
    chest('duo_wreck', 17.0, 195.2, 180, [0.5, 0.95, 0.95], "Inchiostro di seppia, denso come la notte.", bonus={'decoy': 1}, requires='duo_wreck', sealed=g['SEALED_DUO'] % 'tre')
    note('wreck1', 23.0, 195.6, "Registro di bordo, prima parte",
         "La Nonna Ada affondò che la Pazienza era già sul fondo da un inverno.\nLa Fortuna, povera illusa, le guardò andare giù tutte e due.")
    note('wreck2', 16.6, 170.4, "Registro di bordo, seconda parte",
         "Dopo la Fortuna ne venne una ancora, l'ultima. Non fecero in tempo a darle un nome.\nLe campane, per rispetto, vanno suonate nell'ordine in cui le navi sono scese.")

    # --- La scogliera e il Bianco --------------------------------------------------------------------------------------
    zone('beyond', -7, 168.5, 8, 183, [0.5, 0.53, 0.62], [0.95, 0.92, 0.9], [0.44, 0.48, 0.58])
    zone('beyond', -12, 183, 12, 216, [0.56, 0.58, 0.64], [0.95, 0.94, 0.92], [0.56, 0.58, 0.64])
    P['combos'].append({'grants': 'names', 'needs': ['n_wood', 'n_wind', 'n_salt', 'n_wreck']})
    bridge('names', -1.5, 166, 1.5, 170, 'names', 'z')
    isle(-5.75, 170, 5.75, 180, 'pale')
    g['stroke']('st4', -3.75, 172.2 + OZ, ['.##.S#', '######', '#.####', '###.##', '.####.'], "Una firma sola, fatta coi piedi. Il Bianco, davanti a te, esita.\nUn ponte si disegna verso sud.")
    bridge('sign', -1.5, 180, 1.5, 184, 'st4', 'z')
    for ix in range(5):
        for iz in range(5):
            n[0] += 1
            d['solids'].append({'id': 'city_erasable_v%d' % n[0], 'min': [-7.5 + ix * 3, -1.5, 184 + iz * 3 + OZ], 'max': [-4.5 + ix * 3, 0, 187 + iz * 3 + OZ], 'mat': 'paper'})
    shrine('beyond', -4.4, 178.8, -3.0, 178.9)
    enemy(0.0, 193.0, 'blank', grants='blank', toast="Il Bianco si ferma, come chi si accorge di essere guardato.\nE dove c'era lui, adesso c'è un posto.")
    bridge('blank', -1.5, 199, 1.5, 203, 'blank', 'z')
    isle(-5, 203, 5, 213, 'grass')
    chest('page', 0.0, 209.4, 180, [1.0, 0.95, 0.8], "IL TAVOLO DEL PRIMO.\nSopra c'è l'ultimo foglio. È ancora bianco: è il posto dove sei adesso.", grants='page', ending=True)
    note('beyond1', 4.6, 171.0, "Sull'ultimo scoglio",
         "Il Bianco non è cattivo. È quello che resta quando nessuno guarda.\nPer questo ha paura di chi disegna: chi disegna, prima, deve guardare.")
    note('beyond2', -3.8, 205.0, "Sotto una pietra, sul tavolo",
         "Ho copiato il mondo per paura di perderlo, e così l'ho perso.\nSe leggi questo, alza gli occhi. È tutto qui. È sempre stato qui.")

    # --- Oggetti degli incarichi -----------------------------------------------------------------------------------------
    SHELL = [1.0, 0.75, 0.6]
    item('shell1', -26.8, 146.3, 'qj_start', "una conchiglia verde", "Una conchiglia col muschio dentro. All'orecchio fa rumore di foglie.", SHELL)
    item('shell2', 14.4, 134.8, 'qj_start', "una conchiglia bianca", "Una conchiglia così leggera che il vento la suona.", SHELL)
    item('shell3', -14.0, 198.0, 'qj_start', "una conchiglia rosa", "Una conchiglia incrostata di sale. Se la lecchi, la lingua pizzica.", SHELL)
    item('shell4', 26.6, 202.6, 'qj_start', "una conchiglia blu", "Una conchiglia con dentro un'altra conchiglia, più piccola, uguale.", SHELL)
    item('sail', -13.6, 161.0, 'qk_start', "una vela arrotolata", "Una vela, rammendata in più punti da mani diverse.", [0.95, 0.9, 0.8])
    item('oar', 27.0, 146.0, 'qk_start', "un remo", "Un remo di frassino. Sul manico qualcuno ha inciso le tacche dei viaggi.", [0.8, 0.6, 0.35])
    item('rope', 12.0, 180.2, 'qk_start', "una gomena", "Una corda grossa come un polso, ancora buona.", [0.85, 0.75, 0.5])
    item('watch', -26.8, 211.0, 'ql_start', "un orologio da tasca", "Un orologio fermo. Sul coperchio: «A Oreste, perché torni in tempo».", [1.0, 0.85, 0.4])

    # --- Decorazioni e arredi ----------------------------------------------------------------------------------------------
    import random
    rnd = random.Random(77)
    for x0, z0, x1, z1, mat in ((-28, 152, -13, 165, 'g'), (-28, 138, -14, 149, 'g'), (-28, 126, -12, 135, 'g'), (-9, 150, 9, 166, 'g'), (13, 152, 28, 165, 'm'), (13, 143, 28, 149, 'm'),
                                (13, 131, 28, 136.5, 'm'), (13, 119, 28, 128, 'm'), (-5, 203, 5, 213, 'g'), (7, 169, 28, 181, 'w'), (12, 185, 28, 197, 'w'), (12, 201, 28, 212, 'w'),
                                (-28, 169, -7, 181, 's'), (-28, 190, -12, 200, 's'), (-28, 209, -12, 219, 's')):
        area = (x1 - x0) * (z1 - z0)
        for _ in range(int(area / (7 if mat == 'g' else 13))):
            x, z = rnd.uniform(x0 + .5, x1 - .5), rnd.uniform(z0 + .5, z1 - .5) + OZ
            if on_ramp(x, z - OZ) or any(a - .2 < x < c + .2 and b - .2 < z < e + .2 for a, b, c, e, _i in g['KEEP']):
                continue
            kind = {'g': 'plant', 'm': rnd.choice(['plant', 'rubble']), 'w': 'rubble', 's': 'crystal'}[mat]
            col = {'plant': [0.2, 0.46, 0.2] if mat == 'g' else [0.42, 0.5, 0.3], 'rubble': [0.46, 0.46, 0.48], 'crystal': [0.95, 0.8, 0.86]}[kind]
            g['deco'](kind, x, z, rnd.uniform(.6, 1.2) * (0.6 if kind == 'crystal' else 1), col)
            lift(d['decor'][-1], x, z - OZ)
    # Scogli nel mare: solo aspetto.
    for x, z in ((-11.2, 147), (11.0, 146.5), (-6, 143), (6.4, 141), (10.6, 163.6), (-11, 167.4), (-10, 185), (10, 184), (-10.4, 203), (9.6, 205), (-20, 136.6), (20.4, 140.2), (-26, 186), (-13.6, 185), (25, 183), (14, 199.2), (-8, 214), (8, 212)):
        put('reef', x, z, rnd.randrange(360), y=-2.2)

    C = g
    # Porto: case basse intorno al prato, barche, reti.
    put('house', -6.4, 163.6, 180, (3.0, 2.5, 2.0), C['SKY'])
    put('house', -2.4, 163.9, 180, (2.5, 2.4, 1.5), C['CREAM'])
    put('house', 7.4, 152.2, 270, (3.0, 2.6, 2.0), C['ROSE'])
    put('house', -7.6, 155.0, 90, (3.0, 2.5, 2.0), C['OCHRE'])
    put('stall', 3.6, 151.4, 0, None, [0.3, 0.55, 0.65])
    put('bench', 0.0, 157.0)
    put('barrel', 5.4, 151.0)
    put('crates', -4.0, 151.0)
    put('pine', -8.2, 161.6)
    put('pine', 1.6, 164.8)
    put('lamp', -2.4, 150.6)
    put('lamp', 1.6, 157.8)
    put('lamp', -6.0, 158.0)
    put('boat', 2.4, 144.4, 80, y=-1.35)
    put('boat', 10.8, 152.0, 10, y=-1.35)
    put('boat', -11.0, 154.0, 30, y=-1.35)
    put('sign', -1.9, 138.2)
    put('barrel', 2.4, 138.2)
    put('crate', 2.4, 136.6)
    # Bosco.
    for x, z in ((-27.0, 153.2), (-23.0, 153.2), (-16.8, 164.2), (-14.0, 156.0), (-27.2, 139.2), (-22.8, 139.0), (-14.8, 143.8), (-23.2, 148.2), (-27.0, 134.0), (-23.0, 127.0), (-13.2, 127.2), (-17.0, 127.0), (-24.8, 134.2), (-16.2, 158.4)):
        put('pine' if (x * 3 + z) % 2 < 1.2 else 'tree', x, z)
    put('column', -27.0, 131.2)
    put('column', -13.0, 130.0)
    # Crinale: mulini e massi battuti dal vento.
    put('windmill', 26.4, 162.9, 200)
    put('windmill', 14.6, 157.6, 160)
    put('rock', 27.0, 157.0)
    put('rock', 19.25, 143.8)
    put('rock', 13.9, 121.4 + 1.8)
    put('lamp', 13.8, 160.8)
    put('sign', 13.8, 144.0)
    put('column', 14.2, 120.4)
    put('column', 14.2, 126.6)
    put('column', 26.8, 126.4)
    # Saline: capanni, mucchi di sale, attrezzi.
    put('house', -25.6, 174.8, 90, (3.0, 2.4, 2.0), [0.86, 0.8, 0.82])
    put('cart', -13.0, 170.4)
    put('sacks', -10.8, 170.6)
    put('barrel', -18.0, 170.0)
    put('rock', -12.4, 175.2)
    put('rock', -27.0, 194.6)
    put('machine', -14.0, 179.4, 180)
    put('crates', -13.4, 196.0, 90)
    put('rock', -13.6, 210.6)
    put('rock', -27.0, 214.0)
    # Relitti: alberi maestri, barche rovesciate, casse.
    put('mast', 20.6, 174.6)
    put('mast', 17.0, 189.6)
    put('mast', 24.8, 204.0)
    put('boat', 10.4, 170.6 + 4.6, 120)
    put('boat', 15.8, 191.8, 60)
    put('boat', 14.4, 209.6, 200)
    put('crates', 27.0, 175.0, 90)
    put('barrel', 27.2, 180.2)
    put('barrel', 12.8, 191.0)
    put('column', 13.2, 203.0)
    put('crate', 27.2, 206.4)
    # Il tavolo del Primo.
    put('desk', 0.0, 211.9, 180)
    put('pine', -4.2, 211.8)
    put('pine', 4.2, 211.6)
    put('bench', 3.8, 205.4, 270)
    put('lamp', -4.4, 208.0)

    # Niente deve restare sepolto dentro una terrazza.
    for group in ('enemies', 'notes', 'chests', 'shrines', 'items'):
        for e in P[group]:
            assert e['pos'][2] < 135 or e['pos'][1] >= high(e['pos'][0], e['pos'][2] - OZ) - 0.01, (group, e)
    for e in [b for q in P['bells'] for b in q['bells']] + [m for q in P['beams'] for m in q['mirrors']]:
        assert e['pos'][2] < 135 or e['pos'][1] >= high(e['pos'][0], e['pos'][2] - OZ) - 0.01, e
