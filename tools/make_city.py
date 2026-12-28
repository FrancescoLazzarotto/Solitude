"""Genera la Citta' Copiata (seconda meta' del gioco) dentro levels/slice.json, e gli arredi di TUTTO il gioco. Ripetibile: prima toglie cio' che aveva
messo (tutto cio' che ha id "city_*" o "city": true), poi lo rimette. Uso: python tools/make_city.py

Pianta: 4 colonne (A..D, x = -28, -14, 0, 14, 28) per 4 righe (1..4, z = 26, 38, 50, 62, 74).
  A1 A2 A3  le Chiuse      B1  porta      B2+C2  piazza     C1  torre
  D1 D2 D3  i Lanternai    B3 B4 A4  le Campane             C3 C4 D4  i Calchi
"""
import json
import os
import random

PATH = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'levels', 'slice.json')
raw = open(PATH, encoding='utf-8', newline='').read()
crlf = '\r\n' in raw
d = json.loads(raw)
P = d['props']


def ours(x):
    return bool(x.get('city')) or str(x.get('id', '')).startswith('city_')


for k in ('solids', 'wedges', 'decor', 'zones'):
    d[k] = [x for x in d[k] if not ours(x)]
for k in ('shrines', 'chests', 'gates', 'levers', 'notes', 'hooks', 'bridges', 'enemies'):
    P[k] = [x for x in P[k] if not ours(x)]
P['items'] = []
P['strokes'] = []
P['grids'], P['portals'], P['winds'] = [], [], []
KEEP = []   # riquadri da lasciare liberi dagli arredi (enigmi a griglia)
P['water'], P['beams'], P['bells'], P['combos'] = [], [], [], []

n_solid = [0]


def solid(lo, hi, mat='wall', name='s'):
    n_solid[0] += 1
    d['solids'].append({'id': 'city_%s_%d' % (name, n_solid[0]), 'min': lo, 'max': hi, 'mat': mat})


def inlay(x0, z0, x1, z1):
    n_solid[0] += 1
    d['solids'].append({'id': 'city_inlay_%d' % n_solid[0], 'min': [x0, 0, z0], 'max': [x1, 0.03, z1], 'mat': 'inlay', 'collide': False})


def floor(x0, z0, x1, z1):
    solid([x0, -4, z0], [x1, 0, z1], 'ground', 'floor')


# Le rampe stanno contro un muro: un vicolo cieco fra rampa e muro intrappola i nemici.
# Terrazze della citta': (x0, z0, x1, z1, altezza, rampe), rampa = (piede x, z, cima x, z, larghezza), pendenza al massimo 0.5.
# Cio' che ci si mette sopra sale da solo. Mai accanto a una finestra (davanzale 0.6) ne' a un muro esterno basso (0.9) senza parapetto.
TERRACES = [
    (-3.75, 34.0, -0.25, 37.75, 1.25, [(-6.25, 36.75, -3.75, 36.75, 2.0)]),      # ingresso: il forziere del cuore
    (9.5, 46.5, 13.75, 49.75, 1.25, [(10.875, 44.0, 10.875, 46.5, 1.75)]),       # piazza: il belvedere
    (-17.0, 26.0, -14.25, 29.5, 1.0, [(-15.0, 31.5, -15.0, 29.5, 1.5)]),         # Chiuse: la prima leva
    (-17.5, 59.25, -14.25, 61.75, 1.25, [(-15.25, 56.75, -15.25, 59.25, 2.0)]),  # Chiuse: la fiaschetta
    (-3.5, 58.25, -0.25, 61.75, 1.25, [(-6.0, 60.75, -3.5, 60.75, 2.0)]),          # Campane: il forno (dietro c'e' un nascondiglio)
    (-28.0, 62.25, -24.75, 65.5, 1.0, [(-22.75, 63.125, -24.75, 63.125, 1.75)]), # Campane: lo scriba
    (25.0, 50.25, 28.0, 53.25, 1.0, [(26.875, 55.25, 26.875, 53.25, 2.25)]),       # Lanternai: la finestra di Lume
]


def high(x, z):
    for x0, z0, x1, z1, h, _r in TERRACES:
        if x0 <= x <= x1 and z0 <= z <= z1:
            return h
    return 0.0


def build_terraces():
    for x0, z0, x1, z1, h, ramps in TERRACES:
        solid([x0, 0, z0], [x1, h, z1], 'stone', 'vterr')
        for ax, az, bx, bz, w in ramps:
            assert h / (abs(ax - bx) + abs(az - bz)) <= 0.51, (ax, az)
            n_solid[0] += 1
            d['wedges'].append({'id': 'city_vramp_c%d' % n_solid[0], 'start': [ax, 0, az], 'end': [bx, h, bz], 'width': w, 'mat': 'stone'})
    solid([28, 0.9, 50.0], [28.5, 2.0, 55.5], 'wall', 'parapet')


DOORS = []


def wall(axis, line, a, b, openings=(), h=1.7, half=0.25):
    """Muro lungo x (axis='x', z=line) o lungo z (axis='z', x=line). openings: (inizio, fine, 'door'|'window')."""
    def seg(p, q, top, bottom=-5):
        if q - p < 0.01:
            return
        if axis == 'x':
            solid([p, bottom, line - half], [q, top, line + half])
        else:
            solid([line - half, bottom, p], [line + half, top, q])
    at = a
    for (o0, o1, kind) in sorted(openings):
        seg(at, o0, h)
        if kind == 'window':
            seg(o0, o1, 0.6)
        else:
            DOORS.append((axis, line, o0, o1))
        at = o1
    seg(at, b, h)


def gate(i, lo, hi, key, hint, text, **extra):
    P['gates'].append(dict({'id': i, 'city': True, 'min': lo, 'max': hi, 'opened_by': key, 'hint': hint, 'hint_radius': 2.0, 'hint_text': text}, **extra))


def enemy(x, z, kind, **extra):
    P['enemies'].append(dict({'city': True, 'pos': [x, 0.05 + high(x, z), z], 'kind': kind}, **extra))


def note(i, x, z, title, text):
    P['notes'].append({'id': i, 'city': True, 'pos': [x, high(x, z), z], 'radius': 1.8, 'title': title, 'text': text})


def chest(i, x, z, yaw, glow, toast, grants=None, bonus=None, **extra):
    c = {'id': i, 'city': True, 'pos': [x, high(x, z), z], 'yaw': yaw, 'radius': 2.0, 'grants': grants, 'glow': glow, 'style': 'relic', 'sfx': 'item_get', 'toast': toast}
    if bonus:
        c['bonus'] = bonus
    c.update(extra)
    at = next(n for n, x_ in enumerate(P['chests']) if x_['id'] == 'core')   # il nucleo resta l'ultimo della prima meta'
    P['chests'].insert(len(P['chests']), c) if at < 0 else P['chests'].append(c)


def duo(i, plates, toast):
    """Lastre da premere tutte insieme (ci vuole la Sagoma). `plates`: posizioni (x, z), su una griglia da mezzo metro."""
    x0, z0 = min(p[0] for p in plates), min(p[1] for p in plates)
    cells = {(round((x - x0) * 2), round((z - z0) * 2)) for x, z in plates}
    w, h = max(c[0] for c in cells) + 1, max(c[1] for c in cells) + 1
    rows = [''.join('P' if (a, b) in cells else '.' for a in range(w)) for b in range(h)]
    assert all(abs(high(x, z)) < 0.01 for x, z in plates), ('lastra su una terrazza', i)
    P['grids'].append({'id': i, 'grants': i, 'kind': 'duo', 'origin': [x0, z0], 'pitch': 0.5, 'rows': rows, 'solution': [],
                       'pos': [plates[0][0], 0, plates[0][1]], 'radius': 0.9, 'toast': toast, 'optional': True})
    for x, z in plates:
        KEEP.append((x - 1.1, z - 1.1, x + 1.1, z + 1.1, i))


SEALED_DUO = "Sul coperchio ci sono %s impronte, identiche alle tue.\nPremono tutte nello stesso momento."


def shrine(i, x, z, sx, sz):
    P['shrines'].append({'id': i, 'city': True, 'pos': [x, 0, z], 'spawn': [sx, 0.05, sz], 'radius': 2.4})


def lever(i, x, z, key, toast):
    P['levers'].append({'id': i, 'city': True, 'pos': [x, high(x, z), z], 'radius': 1.8, 'grants': key, 'toast': toast})


def zone(i, x0, z0, x1, z1, amb, sun, fog):
    d['zones'].append({'id': i, 'city': True, 'min': [x0, z0], 'max': [x1, z1], 'ambient': amb, 'sun': sun, 'fog': fog})


# --- La porta nel cortile e il corridoio verso sud -----------------------------------------------------------
for s in d['solids']:
    if s['id'] == 'wall_south_w':
        s['min'], s['max'] = [-7, -5, 10], [-2, 0.9, 10.5]
solid([-10.5, -5, 10], [-9.75, 0.9, 10.5])
floor(-9.75, 10, -7, 26)
solid([-10.25, -5, 10.5], [-9.75, 5, 26])
solid([-7, -5, 10.5], [-6.5, 0.9, 26])
inlay(-8.5, 11, -8.25, 40)
gate('city', [-9.75, 0, 10], [-7, 2.6, 10.5], 'core', [-8.4, 0, 9.0],
     "Una porta alta, a sud, con una mappa incisa sopra: è la mappa di questo posto.\nLa serratura ha la forma di un nucleo.")

# --- Pavimenti (le Chiuse hanno una vasca, i Calchi una colata) ------------------------------------------------
for z0 in (26, 38, 50):
    floor(-28, z0, -23, z0 + 12)
    floor(-19, z0, -14, z0 + 12)
floor(-28, 62, -14, 74)
floor(-14, 26, 28, 62)
floor(-14, 62, 0, 74)
floor(0, 62, 14, 65.5)
floor(0, 69, 14, 74)
floor(14, 62, 28, 74)

build_terraces()

# --- Muri esterni --------------------------------------------------------------------------------------------
solid([-28.5, -5, 25.5], [-9.75, 5, 26])
solid([-7, -5, 25.5], [28.5, 5, 26])
solid([-28.5, -5, 26], [-28, 5, 74.5])
solid([28, -5, 26], [28.5, 0.9, 74.5])
solid([-28, -5, 74], [5.5, 0.9, 74.5])
solid([8.5, -5, 74], [28, 0.9, 74.5])

# --- Muri interni --------------------------------------------------------------------------------------------
wall('z', -14, 26, 38)
wall('z', -14, 38, 50, [(43, 46, 'door')])
wall('z', -14, 50, 62)
wall('z', -14, 62, 74, [(66, 69, 'door')])
wall('z', 0, 26, 38, h=3)
wall('z', 0, 50, 62)
wall('z', 0, 62, 74, [(70.5, 73, 'door')])          # chiuso da un muro crepato
wall('z', 14, 26, 38, h=3)
wall('z', 14, 38, 50, [(43, 46, 'door')])
wall('z', 14, 50, 62)
wall('z', 14, 62, 74, [(70, 73, 'door')])
wall('x', 38, -28, -14, [(-23, -19, 'window'), (-18, -15, 'door')])
wall('x', 38, -14, 0, [(-10, -6, 'door')])
wall('x', 38, 0, 14, [(5.5, 8.5, 'door')], h=3)
wall('x', 38, 14, 28, [(17.25, 18.75, 'window'), (20.5, 23.5, 'door')])
wall('x', 50, -28, -14, [(-23, -19, 'window'), (-18, -15, 'door')])
wall('x', 50, -14, 0, [(-8.5, -5.5, 'door')])
wall('x', 50, 0, 14, [(5.5, 8.5, 'door')])
wall('x', 50, 14, 28, [(15.25, 17.0, 'door'), (23.25, 24.75, 'window')])
wall('x', 62, -28, -14)
wall('x', 62, -14, 0, [(-8.5, -5.5, 'door')])
wall('x', 62, 0, 14, [(5.5, 8.5, 'door')])
wall('x', 62, 14, 28, [(18.5, 21.5, 'door')])

# --- B1: la porta della citta' ---------------------------------------------------------------------------------
zone('city', -14, 26, 0, 38, [0.56, 0.52, 0.5], [1.0, 0.86, 0.7], [0.08, 0.07, 0.07])
zone('city', -10.25, 10.5, -6.5, 26, [0.5, 0.48, 0.52], [0.9, 0.82, 0.78], [0.06, 0.05, 0.07])
note('city_road', -7.9, 17.5, "Istruzioni per la copia",
     "Copiare le strade prima delle case, le case prima delle persone.\nSe una persona chiede dov'è l'originale, ricominciare dalle strade.")
note('city_gate', -12.4, 36.2, "Censimento",
     "Abitanti: quattrocentododici. Abitanti copiati: quattrocentododici.\nAbitanti che se ne sono accorti: uno. Lo abbiamo messo a disegnare.")
for x, z in ((-12, 28.2), (-2, 28.2), (-12, 34)):
    solid([x - 0.5, 0, z - 0.5], [x + 0.5, 2.6, z + 0.5], 'stone', 'pillar')
enemy(-9.0, 33.6, 'shield')
enemy(-11.0, 31.0, 'skitter')
enemy(-10.2, 59.4, 'guardian')
chest('city_vault', -1.8, 36.3, 270, [1.0, 0.4, 0.5], "Un cuore di rame, ancora nella carta da imballo: salute massima +1.", bonus={'max_hp': 1})

chest('city_paper', -3.2, 30.6, 270, [0.95, 0.92, 0.8], "La SAGOMA.\nUn foglio che, ritagliato, ti somiglia. Da lontano nessuno fa domande.", grants='decoy')

# --- B2 + C2: la piazza ----------------------------------------------------------------------------------------
zone('plaza', -14, 38, 14, 50, [0.6, 0.55, 0.48], [1.0, 0.9, 0.72], [0.08, 0.07, 0.05])
shrine('city_plaza', -3.0, 40.4, -4.6, 41.6)
solid([-1, 0, 43.5], [1, 0.9, 45.5], 'stone', 'dial')
P['dial'] = {'pos': [0, 0.9, 44.5], 'seals': ['s_water', 's_light', 's_bells', 's_works']}
for x, z in ((-11.5, 47.5), (11.5, 47.5), (11.5, 40.5), (-11.8, 40.5)):
    solid([x - 0.5, 0, z - 0.5], [x + 0.5, 2.6, z + 0.5], 'stone', 'pillar')
inlay(-13.7, 44.4, -1, 44.6)
inlay(1, 44.4, 13.7, 44.6)
inlay(-7.1, 45, -6.9, 61.7)
inlay(6.9, 38.3, 7.1, 61.7)
note('city_plaza', 10.2, 48.4, "La piazza",
     "Quattro quartieri, quattro sigilli, una torre in mezzo che guarda.\nChi ha progettato la città temeva una cosa sola: che qualcuno la finisse.")
gate('city_tower', [5.5, 0, 37.75], [8.5, 3.0, 38.25], 'tower', [7, 0, 39.6],
     "La porta della torre ha quattro incavi: una goccia, una fiamma, una campana, una mano.\nServono i sigilli dei quattro quartieri.")
P['combos'].append({'grants': 'tower', 'needs': ['s_water', 's_light', 's_bells', 's_works']})
enemy(9.5, 43.0, 'guardian')
enemy(-10.0, 45.5, 'guardian')

# --- A1 A2 A3: le Chiuse. Ogni leva riempie la vasca di un'ALTRA stanza ----------------------------------------------
zone('locks', -28.5, 25.5, -14, 62, [0.36, 0.55, 0.62], [0.75, 0.92, 1.0], [0.03, 0.09, 0.11])
for key, z in (('w3', 26), ('w1', 38), ('w2', 50)):
    P['water'].append({'min': [-23, z + 0.0], 'max': [-19, z + 12.0], 'key': key})
    P['bridges'].append({'id': 'city_float_' + key, 'min': [-23, -0.3, z + 5.0], 'max': [-19, 0, z + 7.5], 'requires': key, 'span': 'x', 'style': 'float'})
lever('city_w1', -16.0, 28.4, 'w1', "Da qualche parte, sotto il pavimento, l'acqua comincia a correre verso sud.\nLa stanza accanto rimbomba.")
lever('city_w2', -26.2, 48.2, 'w2', "L'acqua passa oltre: il rumore si sposta, ancora verso sud.")
lever('city_w3', -26.2, 60.0, 'w3', "Un giro completo: l'acqua torna indietro, fino alla prima stanza.")
chest('city_seal_water', -26.0, 28.6, 90, [0.35, 0.75, 1.0], "Il SIGILLO DELLA GOCCIA.\nÈ freddo e non si asciuga mai.", grants='s_water', requires='mb_water')
chest('city_vial', -15.2, 60.4, 270, [0.4, 1.0, 0.8], "Una fiaschetta da idraulico: fiaschette massime +1.", bonus={'max_flasks': 1})
shrine('city_locks', -17.6, 41.0, -16.0, 42.4)
note('city_locks1', -15.4, 36.4, "Regola delle chiuse",
     "L'acqua non sale mai dove la chiami. Sale nella stanza dopo.\nChi lavora qui impara presto a non fidarsi di quello che vede davanti.")
note('city_locks2', -26.6, 40.0, "Appunto bagnato",
     "Goccia dice che l'acqua è l'unica cosa che non siamo riusciti a copiare.\nOgni volta viene uguale, e ogni volta è un'altra.")
enemy(-16.5, 33.5, 'skitter')
enemy(-17.8, 31.6, 'skitter')
enemy(-25.5, 44.5, 'brute')
enemy(-24.4, 41.4, 'sentinel')
enemy(-17.0, 48.4, 'mimic', yaw=0)
enemy(-16.5, 55.0, 'bomber')
enemy(-25.0, 53.0, 'sentinel')
enemy(-25.0, 57.6, 'shield')
enemy(-24.7, 35.2, 'dam', grants='mb_water', toast="La Diga si ferma, e per un attimo si sente solo l'acqua.\nIl suo sigillo si allenta.")

# --- D1 D2 D3: i Lanternai. Un solo raggio attraversa tre stanze passando dalle finestre ---------------------------
zone('lights', 14, 25.5, 28.5, 62, [0.62, 0.52, 0.36], [1.0, 0.86, 0.56], [0.1, 0.07, 0.03])
P['beams'].append({
    'grants': 'light', 'color': [1.0, 0.8, 0.4],
    'emitter': {'pos': [15.6, 0, 28.5], 'dir': [1, 0]}, 'receiver': [18.0, 0, 60.2],
    'mirrors': [
        {'id': 'c1', 'pos': [25.5, 0, 28.5], 'radius': 1.6, 'start': 0, 'solution': 2},
        {'id': 'c2', 'pos': [25.5, 0, 34.5], 'radius': 1.6, 'start': 1, 'solution': 0},
        {'id': 'c3', 'pos': [18.0, 0, 34.5], 'radius': 1.6, 'start': 3, 'solution': 0},
        {'id': 'c4', 'pos': [18.0, 0, 41.5], 'radius': 1.6, 'start': 0, 'solution': 2},
        {'id': 'c5', 'pos': [24.0, 0, 41.5], 'radius': 1.6, 'start': 3, 'solution': 2},
        {'id': 'c6', 'pos': [24.0, 0, 54.5], 'radius': 1.6, 'start': 2, 'solution': 0},
        {'id': 'c7', 'pos': [18.0, 0, 54.5], 'radius': 1.6, 'start': 1, 'solution': 0},
    ]})
wall('x', 57.5, 22, 28, [(24, 26.5, 'door')])
wall('z', 22, 57.25, 61.75)
gate('city_light', [24, 0, 57.25], [26.5, 2.0, 57.75], 'light', [25.2, 0, 56.2], "Una porta senza maniglia. Il cristallo accanto è spento.\nLa luce parte due stanze più a nord.", )
chest('city_seal_light', 25.4, 60.3, 180, [1.0, 0.75, 0.3], "Il SIGILLO DELLA FIAMMA.\nFa luce senza scaldare, come i ricordi.", grants='s_light', requires='mb_light')
chest('city_spring', 26.6, 36.4, 180, [0.7, 0.9, 1.0], "Una molla da orologio di precisione: stamina massima +30.", bonus={'max_stamina': 30})
duo('duo_lights', [(18.0, 31.0), (22.0, 33.0)], "Le due lastre scendono insieme. Il forziere, contento, conta fino a due.")
chest('city_duo', 16.2, 33.0, 90, [0.5, 0.95, 0.95], "Carta da imballo, di quella buona.", bonus={'decoy': 1}, requires='duo_lights', sealed=SEALED_DUO % 'due')
shrine('city_lights', 26.0, 47.0, 24.2, 46.2)
note('city_lights1', 15.8, 36.6, "Turno di notte",
     "Il primo accende, il secondo passa, il terzo riceve. Mai nella stessa stanza.\nCosì nessuno dei tre può dire di aver fatto luce da solo.")
note('city_lights2', 26.6, 52.0, "Lume",
     "Ho chiesto a Lume quale finestra fosse quella vera.\nHa risposto: quella da cui guardi. Da allora la tengo pulita.")
enemy(21.0, 31.0, 'bomber')
enemy(26.5, 31.5, 'sentinel')
enemy(20.0, 48.0, 'skitter')
enemy(16.6, 47.8, 'mender')
enemy(26.0, 43.0, 'sentinel')
enemy(20.8, 57.0, 'beacon', grants='mb_light', toast="Il Faro si spegne con un sospiro.\nAnche le luci, ogni tanto, vogliono dormire.")

# --- B3 B4 A4: le Campane. Quattro campane in quattro stanze; l'ordine si deduce dalle pagine ------------------------
zone('bells', -14, 50, 0, 74, [0.5, 0.46, 0.62], [0.95, 0.84, 1.0], [0.07, 0.05, 0.1])
zone('bells', -28.5, 62, -14, 74.5, [0.5, 0.46, 0.62], [0.95, 0.84, 1.0], [0.07, 0.05, 0.1])
P['bells'].append({'grants': 'bells', 'bells': [
    {'id': 'night', 'name': 'la campana del guardiano', 'pos': [-11.8, 0, 72.0], 'radius': 1.8, 'pitch': 0.75, 'color': [0.45, 0.5, 0.95]},
    {'id': 'baker', 'name': 'la campana della fornaia', 'pos': [-1.8, high(-1.8, 59.6), 59.6], 'radius': 1.8, 'pitch': 1.0, 'color': [1.0, 0.7, 0.35]},
    {'id': 'scribe', 'name': 'la campana dello scriba', 'pos': [-26.2, high(-26.2, 64.0), 64.0], 'radius': 1.8, 'pitch': 1.19, 'color': [0.75, 0.5, 0.95]},
    {'id': 'fountain', 'name': 'la campana della fontana', 'pos': [-9.0, 0, 48.0], 'radius': 1.8, 'pitch': 1.5, 'color': [0.4, 0.85, 0.95]},
]})
wall('x', 68.5, -28, -22, [(-26.5, -24, 'door')])
wall('z', -22, 68.25, 74)
gate('city_bells', [-26.5, 0, 68.25], [-24, 2.0, 68.75], 'bells', [-25.2, 0, 67.0], "Sulla porta è scolpita una giornata intera, dall'alba al silenzio.\nSi apre solo a chi la suona nell'ordine giusto.")
chest('city_seal_bells', -25.2, 72.2, 180, [0.8, 0.6, 1.0], "Il SIGILLO DELLA CAMPANA.\nSe lo avvicini all'orecchio, è mattina.", grants='s_bells', requires='mb_bells')
chest('city_powder', -1.0, 57.45, 270, [1.0, 0.55, 0.25], "Polvere da festa, mai usata: bombe massime +2.", bonus={'max_bombs': 2})
shrine('city_bells', -2.4, 68.0, -4.0, 68.8)
note('city_bell1', -12.4, 52.0, "La giornata, prima parte",
     "La fornaia non suonava mai per prima: a quell'ora qualcuno era già sveglio da un pezzo,\ncon una lanterna in mano e nessuno a cui dare il cambio.")
note('city_bell2', -15.6, 72.4, "La giornata, seconda parte",
     "Lo scriba si alzava con il profumo del pane. Appena taceva la campana del forno, la sua rispondeva.\nTra le due non è mai passato niente.")
note('city_bell3', -12.6, 64.0, "La giornata, ultima parte",
     "Quando suonava la fontana, i bambini tornavano a casa.\nDopo di lei non suonava più nessuno.")
enemy(-9.5, 56.5, 'shield')
enemy(-4.0, 57.0, 'skitter')
enemy(-9.0, 68.0, 'scribe')
enemy(-5.0, 71.0, 'mender')
enemy(-18.8, 71.2, 'ringer', grants='mb_bells', toast="L'ultimo rintocco del Campanaro resta nell'aria.\nPoi, finalmente, no.")
enemy(-22.6, 67.0, 'skitter')

# --- C3 C4 D4: i Calchi. Due arene, una colata da passare col rampino ------------------------------------------------
zone('works', 0, 50, 14, 74.5, [0.62, 0.46, 0.4], [1.0, 0.78, 0.62], [0.11, 0.05, 0.04])
zone('works', 14, 62, 28.5, 74.5, [0.62, 0.46, 0.4], [1.0, 0.78, 0.62], [0.11, 0.05, 0.04])
gate('city_arena1', [5.5, 0, 61.75], [8.5, 2.0, 62.25], 'arena1', [7, 0, 60.4], "La grata sente i passi delle guardie.\nFinché una di loro si muove in questa stanza, resta chiusa.")
for x, z, k in ((3.0, 57.0, 'guardian'), (11.0, 57.0, 'shield'), (4.5, 59.5, 'skitter'), (9.5, 59.5, 'skitter')):
    enemy(x, z, k, group='arena1')
P['hooks'].append({'id': 'city_south', 'pos': [7.0, 0, 69.6], 'land': [7.0, 0.05, 70.6], 'range': 7.0, 'requires': 'hook'})
P['hooks'].append({'id': 'city_north', 'pos': [7.0, 0, 64.9], 'land': [7.0, 0.05, 63.8], 'range': 5.6, 'requires': 'hook'})
gate('city_crack', [-0.25, 0, 70.5], [0.25, 1.7, 73], 'bombs', [1.5, 0, 71.7], "Un muro tirato su in fretta tra due quartieri.\nLe crepe seguono la fretta.", crack=True, hint_radius=1.5)
shrine('city_works', 3.0, 71.0, 4.6, 71.6)
wall('x', 68.5, 22, 28, [(24, 26.5, 'door')])
wall('z', 22, 68.25, 74)
gate('city_works', [24, 0, 68.25], [26.5, 2.0, 68.75], 'arena2', [25.2, 0, 67.0], "Una mano di gesso tiene chiusa la porta.\nNon la lascerà finché i suoi calchi stanno in piedi.")
gate('city_works_short', [18.5, 0, 61.75], [21.5, 2.0, 62.25], 'arena2', [20, 0, 63.4], "Una scorciatoia verso i Lanternai, chiusa dalla stessa mano di gesso.")
for x, z, k in ((18.4, 66.6, 'zero'), (24.0, 65.6, 'bomber'), (20.0, 64.5, 'skitter'), (20.4, 69.4, 'mender')):
    enemy(x, z, k, group='arena2')
chest('city_seal_works', 25.2, 72.2, 180, [1.0, 0.5, 0.45], "Il SIGILLO DELLA MANO.\nÈ la forma della tua. Anche le linee.", grants='s_works')
note('city_works1', 1.6, 52.0, "Ordine di lavoro",
     "Calco 1: non parla. Calco 2: parla troppo. Calco 3: chiede perché.\nTenere il 3. Fargli una mappa da finire, così smette.")
note('city_works2', 12.4, 72.6, "Scarti",
     "Non buttiamo i calchi riusciti male. Li mettiamo di guardia.\nUn errore, se gli dai un compito, dura più di una cosa giusta.")
enemy(2.2, 64.4, 'sentinel')

# --- C1: la torre --------------------------------------------------------------------------------------------------
zone('tower', 0, 25.5, 14, 38, [0.42, 0.42, 0.58], [0.85, 0.85, 1.0], [0.04, 0.04, 0.09])
wall('x', 29.5, 0, 14, [(5.5, 8.5, 'door')], h=1.7)
gate('city_throne', [5.5, 0, 29.25], [8.5, 2.6, 29.75], 'double', [7, 0, 31.0], "Dietro la porta qualcuno sta disegnando.\nChi la sorveglia ha la tua stessa ombra.", )
enemy(7.0, 32.6, 'double', grants='double', toast="L'altro Cartografo posa la spada.\nLa porta si apre senza rumore.")
chest('city_atlas', 7.0, 27.4, 0, [0.9, 0.95, 1.0], "L'ATLANTE.\nTutte le strade, tutte le stanze. E una pagina bianca, che non è vuota: è aperta.", grants='atlas')
note('city_tower', 12.2, 27.6, "L'ultima riga del primo",
     "Ho finito la mappa una volta sola. Appena ho chiuso l'ultima linea, fuori non è rimasto niente.\nAllora ho lasciato una stanza vuota, e ho chiesto a te di cercarla.")

# --- Oggetti degli incarichi (levels/story.json: quests). Compaiono solo a incarico iniziato -------------------------------
def item(i, x, z, needs, name, text, color, y=0.0):
    P['items'].append({'id': i, 'pos': [x, y, z], 'radius': 1.7, 'needs': needs, 'name': name, 'text': text, 'color': color})


item('yeast', 20.6, -2.7, 'qb_start', "il lievito madre", "Un vaso coperto da un panno, caldo come se respirasse.\nÈ cresciuto per tutto questo tempo, senza che nessuno glielo chiedesse.", [0.95, 0.85, 0.6])
item('kite', -26.6, -23.6, 'qd_start', "l'aquilone", "Un aquilone di carta da mappe. Sul retro, a matita: «per quando torna il vento».", [1.0, 0.5, 0.5])
item('amethyst', 28.6, -22.4, 'qe_start', "un'ametista grezza", "Un cristallo che trattiene la luce un attimo più del dovuto.\nSembra che ci stia pensando.", [0.85, 0.5, 1.0])
item('medal', -27.3, 0.0, 'qf_start', "la medaglia di Ulisse", "Una medaglia da guardiano, lucidata da poco.\nDietro c'è inciso: «se mi dimentico, ricordamelo tu».", [1.0, 0.8, 0.4], y=0.4)

# --- Il Margine: isole di carta a sud della citta'. I ponti si disegnano da soli quando si completa un disegno ----------------
d['materials']['paper'] = [0.8, 0.77, 0.7]


def paper(x0, z0, x1, z1, name='paper'):
    solid([x0, -1.5, z0], [x1, 0, z1], 'paper', name)


def one_stroke(rows):
    """Quante soluzioni ha un disegno a un tratto (partenza 'S', caselle '#'); si ferma a 200."""
    cells = {(x, y) for y, r in enumerate(rows) for x, ch in enumerate(r) if ch in 'S#'}
    start = next((x, y) for y, r in enumerate(rows) for x, ch in enumerate(r) if ch == 'S')
    found = [0]

    def walk(at, left):
        if not left:
            found[0] += 1
            return
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = (at[0] + dx, at[1] + dy)
            if q in left and found[0] < 200:
                walk(q, left - {q})
    walk(start, frozenset(cells - {start}))
    return found[0]


def stroke(i, x, z, rows, toast):
    n = one_stroke(rows)
    assert n > 0, 'disegno impossibile: ' + i
    sx, sy = next((a, b) for b, r in enumerate(rows) for a, ch in enumerate(r) if ch == 'S')
    P['strokes'].append({'id': i, 'grants': i, 'origin': [x, z], 'pitch': 1.5, 'rows': rows, 'pos': [x + sx * 1.5, 0, z + sy * 1.5], 'radius': 0.6, 'toast': toast})


def ink_bridge(i, x0, z0, x1, z1, key, span):
    P['bridges'].append({'id': 'city_ink_' + i, 'min': [x0, -0.3, z0], 'max': [x1, 0, z1], 'requires': key, 'span': span, 'style': 'ink'})


zone('margin', -28.5, 74.5, 28.5, 121, [0.56, 0.62, 0.76], [0.9, 0.88, 0.86], [0.36, 0.41, 0.5])
gate('city_margin', [5.5, 0, 74], [8.5, 2.0, 74.5], 'arena2', [7, 0, 72.8], "Oltre questa porta non c'è niente. Letteralmente: qualcuno ha scritto «niente», a matita.\nLa tiene chiusa la stessa mano di gesso.")
paper(5.5, 74, 8.5, 76, 'sill')
paper(1, 76, 13, 85)
paper(-14, 78, -3, 90)
paper(-28, 78, -18, 92)
paper(17, 76, 27, 88)
for ix in range(6):   # l'arena della Gomma: lastre di 3 m che si possono cancellare
    for iz in range(5):
        paper(-6 + ix * 3, 94 + iz * 3, -3 + ix * 3, 97 + iz * 3, 'erasable')
paper(-2, 112, 8, 119)
ink_bridge('west', -3, 80.5, 1, 83, 'st1', 'x')
ink_bridge('east', 13, 77, 17, 79.5, 'st1', 'x')
ink_bridge('far', -18, 80, -14, 82.5, 'st2', 'x')
ink_bridge('south', -6, 90, -3.5, 94, 'margin', 'z')
ink_bridge('end', 1.5, 109, 4.5, 112, 'eraser', 'z')
stroke('st1', 8.75, 80.5, ['S##', '###', '###'], "Il tratto si chiude, e l'inchiostro non si ferma: corre oltre il bordo del foglio.\nDue ponti si disegnano da soli.")
stroke('st2', -12.6, 84.6, ['S##.', '####', '.###', '####'], "Un altro tratto, un altro ponte. Verso ovest la carta continua.")
stroke('st3', -26.5, 84.4, ['#####', '#####', 'S###.', '####.', '..###'], "Il disegno più grande. Per un attimo ti sembra di riconoscere una stanza.")
P['combos'].append({'grants': 'margin', 'needs': ['st2', 'st3', 'arena3']})
shrine('city_margin', 2.6, 78.0, 4.2, 78.8)
shrine('city_margin2', -4.8, 87.4, -6.2, 86.4)
for x, z, k in ((20.0, 80.0, 'blot'), (24.5, 79.5, 'blot'), (22.0, 85.5, 'blot'), (24.5, 83.5, 'shield'), (19.0, 86.0, 'mender')):
    enemy(x, z, k, group='arena3')
enemy(-9.0, 81.0, 'blot')
enemy(-12.4, 80.6, 'blot')
enemy(-20.4, 81.0, 'blot')
enemy(-24.5, 81.6, 'scribe')
enemy(-26.6, 81.9, 'mimic', yaw=270)
enemy(3.0, 102.0, 'eraser', grants='eraser', toast="La Gomma si consuma fino a sparire.\nDi tutto quello che ha cancellato, adesso resta il segno.")
chest('city_inkwell', -26.6, 79.4, 90, [0.35, 0.4, 0.75], "Un calamaio ancora pieno: stamina massima +20, bombe massime +1.", bonus={'max_stamina': 20, 'max_bombs': 1})
chest('city_folio', 25.6, 86.6, 270, [1.0, 0.5, 0.5], "Un cuore di carta, piegato bene: salute massima +1.", bonus={'max_hp': 1})
chest('city_quill', 3.0, 116.6, 180, [0.95, 0.9, 0.7], "La PENNA DEL PRIMO.\nNon è consumata. Aspettava qualcuno che non volesse tenerla per sé.", grants='quill')
note('city_margin1', 11.8, 77.4, "Appunto a margine",
     "Qui finisce la mappa. Non perché il mondo finisca: perché ho finito il foglio.\nPotevo prenderne un altro. Non l'ha mai detto nessuno.")
note('city_margin2', -12.6, 79.0, "Sul disegnare",
     "Un tratto solo, senza staccare la penna e senza passare due volte dallo stesso punto.\nSe sbagli non si cancella: si ricomincia. È molto diverso.")
note('city_margin3', 26.0, 77.4, "Sulla Gomma",
     "L'ho fatta per correggere una strada. Ha imparato a correggere le case, poi la gente.\nNon ce l'ha con te. Crede che bianco voglia dire pulito.")
note('city_margin4', -0.6, 113.6, "Per chi arriva qui",
     "Ho sempre pensato che la mappa avesse bisogno di un cartografo.\nE se ne avesse bisogno di quattrocentododici?")

# --- Il nucleo non e' piu' la fine ------------------------------------------------------------------------------------
for c in P['chests']:
    if c['id'] == 'core':
        c.pop('ending', None)
        c['toast'] = "Il NUCLEO del Cartografo.\nNel cortile, una porta che non si era mai mossa si è mossa."

# --- Decorazioni -------------------------------------------------------------------------------------------------------
random.seed(31)


def deco(kind, x, z, scale, color=None):
    it = {'kind': kind, 'city': True, 'pos': [round(x, 2), high(x, z), round(z, 2)], 'yaw': random.randrange(360), 'scale': round(scale, 2)}
    if color:
        it['color'] = color
    d['decor'].append(it)


BLUE, GOLD, GREEN, ROCK = [0.2, 0.6, 0.8], [0.9, 0.62, 0.2], [0.15, 0.36, 0.19], [0.44, 0.46, 0.52]
for x, z in ((-27.2, 26.8), (-27.2, 37.0), (-27.2, 61.2), (-14.8, 26.8), (-27.3, 50.9)):
    for _ in range(2):
        deco('crystal', x + random.uniform(-.25, .25), z + random.uniform(-.25, .25), random.uniform(.8, 1.3), BLUE)
for x, z in ((27.2, 26.8), (14.8, 37.1), (27.2, 61.2), (27.2, 38.9), (0.8, 26.8), (13.2, 26.8), (0.8, 37.0), (13.2, 37.0)):
    deco('crystal', x, z, random.uniform(.9, 1.3), GOLD)
for x, z in ((1.0, 50.9), (13.1, 50.9), (1.0, 61.1), (13.1, 61.1), (15.0, 73.0), (27.2, 62.9), (15.0, 63.0), (1.0, 63.0), (4.0, 30.4), (10.0, 30.4)):
    deco('brazier', x, z, 1.0)
for x, z in ((-13.2, 39.0), (-13.2, 49.1), (13.2, 39.0), (13.2, 49.1), (-13.2, 61.1), (-0.9, 51.0), (-13.1, 63.0), (-27.2, 67.4), (-20.9, 73.2), (-13.3, 27.0),
             (-0.9, 62.9), (-9.3, 24.5), (-7.4, 13.5), (-9.3, 19.0), (-15.0, 63.0), (-2.2, 48.8), (2.2, 48.9)):
    for _ in range(2):
        deco('plant', x + random.uniform(-.3, .3), z + random.uniform(-.3, .3), random.uniform(.7, 1.1), GREEN)
for x, z in ((-12.9, 32.0), (-5.0, 27.0), (12.6, 45.6), (-20.0, 64.0), (-16.5, 65.0), (12.8, 54.5), (1.2, 55.0), (16.0, 69.0), (20.8, 73.2), (12.9, 34.6), (1.1, 33.8), (22.5, 27.0), (27.0, 50.9), (19.8, 52.0), (-9.4, 15.5), (-2.0, 54.5)):
    deco('rubble', x, z, random.uniform(.8, 1.35), ROCK)


# --- Arredi -----------------------------------------------------------------------------------------------------------------
# Ingombro (larghezza x, altezza, profondita' z) con il davanti verso +z. None = niente collisione.
FOOT = {'table': (1.5, 0.8, 0.75), 'desk': (1.5, 0.8, 0.75), 'bench': (1.5, 0.5, 0.5), 'stall': (2.0, 0.94, 1.0), 'lamp': (0.25, 2.5, 0.25),
        'statue': (0.75, 1.5, 0.75), 'mold': (0.75, 1.3, 0.75), 'shelf': (2.0, 1.8, 0.5), 'press': (2.0, 1.9, 1.5), 'kiln': (1.5, 2.0, 1.5),
        'planter': (1.5, 0.75, 0.5), 'cart': (1.5, 0.75, 1.0), 'machine': (2.0, 1.7, 1.5), 'crate': (0.75, 0.65, 0.75), 'crates': (1.5, 1.1, 0.75),
        'barrel': (0.5, 0.7, 0.5), 'sacks': (0.75, 0.7, 0.75), 'scaffold': (2.5, 2.4, 1.0), 'easel': (1.0, 1.4, 0.75), 'sign': (0.25, 1.3, 0.25),
        'tree': (0.5, 1.6, 0.5), 'column': (0.75, 1.3, 0.75), 'fountain': (2.0, 0.5, 2.0), 'telescope': (0.75, 1.6, 0.75), 'globe': (0.75, 1.3, 0.75),
        'anvil': (0.75, 0.75, 0.75), 'minecart': (1.25, 0.85, 0.75), 'support': None, 'trellis': None,
        'pine': (0.5, 1.6, 0.5), 'rock': (1.5, 1.2, 1.25), 'boat': None, 'reef': None, 'mast': (0.5, 2.6, 0.5), 'windmill': (1.5, 2.6, 1.5),
        'bookpile': None, 'pipe': None, 'rug': None, 'banner': None}
d['materials']['prop'] = [0.5, 0.5, 0.5]
P['furniture'] = []
props = []


def region(x, z):
    for zn in d['zones']:
        if zn['min'][0] <= x <= zn['max'][0] and zn['min'][1] <= z <= zn['max'][1]:
            return zn['id']
    return 'city' if z > 10 else ''


def put(kind, x, z, yaw=0, size=None, color=None, y=None):
    """Mette un arredo. Il centro si aggiusta di pochi centimetri perche' i bordi cadano sulla griglia da 25 cm."""
    if y is None:
        y = high(x, z)
    foot = size if kind == 'house' else FOOT[kind]
    if foot:
        w, h, dep = foot
        if yaw % 180 == 90:
            w, dep = dep, w
        x0, z0 = round((x - w / 2) * 4) / 4, round((z - dep / 2) * 4) / 4
        x, z = x0 + w / 2, z0 + dep / 2
        n_solid[0] += 1
        d['solids'].append({'id': 'city_prop_%s_%d' % (kind, n_solid[0]), 'min': [x0, y, z0], 'max': [x0 + w, y + h, z0 + dep], 'mat': 'prop'})
        props.append((kind, x0, z0, x0 + w, z0 + dep, h, y))
    it = {'kind': kind, 'pos': [round(x, 3), y, round(z, 3)], 'yaw': yaw, 'zone': region(x, z)}
    if size:
        it['size'] = list(size)
    if color:
        it['color'] = color
    P['furniture'].append(it)


CREAM, ROSE, SAGE, SKY, OCHRE, LILAC = [0.78, 0.7, 0.56], [0.72, 0.5, 0.44], [0.52, 0.6, 0.48], [0.46, 0.58, 0.68], [0.76, 0.58, 0.32], [0.6, 0.52, 0.72]

# Corridoio e ingresso: un cantiere mai chiuso.
for z in (13.0, 19.25):
    put('lamp', -9.5, z)
put('house', -12.75, 30.5, 90, (3.0, 2.5, 2.0), CREAM)
put('house', -4.6, 27.25, 0, (2.5, 2.4, 2.0), ROSE)
put('scaffold', -11.0, 26.9)
put('lamp', -6.6, 27.4)
put('table', -0.75, 31.6, 270)
put('easel', -1.2, 33.4, 270)
put('crates', -13.1, 35.0, 90)
put('barrel', -2.8, 34.4)
put('barrel', -3.3, 34.4)
put('cart', -4.9, 33.0)
put('sign', -10.75, 36.9)
put('banner', -12.0, 26.0, 0, None, [0.55, 0.3, 0.26])
put('banner', -1.4, 26.0, 0, None, [0.55, 0.3, 0.26])

# Piazza: mercato, case, panchine attorno al quadrante.
put('house', -12.4, 39.0, 0, (2.5, 2.8, 1.5), SAGE)
put('house', 2.6, 39.25, 0, (3.0, 2.6, 2.0), OCHRE)
put('stall', 10.6, 38.9, 0, None, [0.75, 0.32, 0.28])
put('stall', 13.2, 41.75, 270, None, [0.3, 0.5, 0.62])
put('barrel', 12.4, 38.6)
put('sacks', 13.2, 39.2)
put('bench', 0.0, 47.0)
put('bench', -2.4, 44.5, 90)
put('bench', 2.4, 44.5, 270)
put('planter', -1.6, 49.4)
put('planter', 1.6, 49.4, 0, None, [0.95, 0.7, 0.3])
put('planter', -12.6, 49.4, 0, None, [0.7, 0.5, 0.95])
for x, z in ((-4.9, 47.25), (4.9, 46.4), (-5.4, 43.0), (4.9, 43.4)):
    put('lamp', x, z)
put('statue', 9.2, 46.0, 225)
put('cart', 12.6, 48.9, 0)
put('sign', -10.5, 42.4)
put('rug', 0.0, 41.9, 0, (2.2, 0.0, 1.4), [0.5, 0.24, 0.22])

# Chiuse: tubi, macchine, la casa del guardiano.
put('machine', -18.0, 26.75)
put('pipe', -16.5, 37.45, 0, (1.5, 0, 0))
put('pipe', -14.55, 34.5, 90, (5.5, 0, 0))
put('barrel', -14.6, 26.4)
put('barrel', -14.6, 26.9)
put('house', -26.9, 31.5, 90, (3.0, 2.5, 2.0), SKY)
put('barrel', -27.4, 37.0)
put('crate', -24.4, 37.2)
put('bench', -14.6, 41.6, 270)
put('lamp', -14.5, 49.4)
put('machine', -27.2, 46.0, 90)
put('pipe', -27.6, 42.0, 90, (3.5, 0, 0))
put('crate', -24.0, 38.8)
put('barrel', -24.0, 49.3)
put('crates', -14.7, 52.0, 90)
put('table', -14.7, 54.6, 270)
put('pipe', -14.55, 54.7, 90, (3.0, 0, 0))
put('house', -26.9, 55.25, 90, (2.5, 2.4, 2.0), SAGE)
put('lamp', -23.6, 60.9)
put('sacks', -18.4, 61.2)

# Lanternai: botteghe, banchi da ottico, lampioni.
put('house', 21.0, 27.0, 0, (3.0, 2.6, 1.5), OCHRE)
put('shelf', 14.5, 31.6, 90, None, [0.8, 0.6, 0.3])
put('desk', 14.75, 34.2, 90)
put('crates', 27.4, 33.4, 90)
put('lamp', 23.0, 36.75)
put('bench', 27.5, 30.0, 270)
put('banner', 17.6, 26.0, 0, None, [0.7, 0.45, 0.15])
put('banner', 25.6, 26.0, 0, None, [0.7, 0.45, 0.15])
put('house', 26.4, 39.25, 0, (3.0, 2.6, 2.0), CREAM)
put('lamp', 20.4, 45.4)
put('lamp', 14.6, 49.0)
put('desk', 21.0, 49.4, 180)
put('shelf', 18.8, 49.5, 180, None, [0.8, 0.6, 0.3])
put('barrel', 27.4, 49.3)
put('crate', 27.4, 44.7)
put('house', 15.25, 57.0, 90, (3.0, 2.5, 2.0), ROSE)
put('lamp', 14.6, 53.7)
put('bench', 27.1, 50.6)
put('stall', 20.6, 51.0, 0, None, [0.85, 0.6, 0.2])
put('barrel', 22.6, 51.0)
put('crate', 14.7, 60.9)

# Campane: il forno, le case, lo scrittoio.
put('house', -12.75, 57.5, 90, (3.5, 2.7, 2.0), LILAC)
put('kiln', -1.1, 55.65, 270)
put('table', -0.7, 53.8, 270)
put('sacks', -0.8, 61.2)
put('lamp', -9.6, 51.2)
put('bench', -10.6, 61.3, 180)
put('planter', -11.2, 50.55, 0, None, [0.75, 0.5, 0.95])
put('house', -3.0, 63.25, 0, (3.5, 2.6, 2.0), SAGE)
put('house', -10.6, 63.0, 0, (2.0, 2.4, 1.5), ROSE)
put('lamp', -9.0, 65.4)
put('cart', -9.6, 73.0)
put('bench', -4.6, 73.3, 180)
put('barrel', -13.4, 70.4)
put('shelf', -20.75, 62.5)
put('shelf', -18.7, 62.5)
put('desk', -20.9, 64.6)
put('desk', -18.6, 64.6)
put('easel', -16.6, 63.0)
put('bookpile', -23.6, 66.6, 20)
put('bookpile', -17.4, 65.6, 50)
put('rug', -20.0, 64.7, 0, (5.0, 0.0, 2.6), [0.36, 0.28, 0.5])
put('statue', -15.0, 70.6, 270)
put('lamp', -21.4, 68.0)

# Calchi: statue, stampi, presse. Le arene restano sgombre al centro.
for x, z, yaw in ((0.8, 53.8, 90), (0.8, 56.0, 90), (13.2, 53.0, 270), (13.2, 56.0, 270), (13.2, 58.2, 270)):
    put('statue', x, z, yaw)
put('mold', 0.8, 58.2, 90)
put('shelf', 3.4, 50.5, 0, None, [0.8, 0.76, 0.7])
put('shelf', 10.6, 50.5, 0, None, [0.8, 0.76, 0.7])
put('crates', 3.4, 61.35, 180)
put('sacks', 11.0, 61.3)
put('mold', 3.6, 62.75)
put('mold', 10.0, 62.75)
put('kiln', 10.6, 72.9, 180)
put('statue', 10.6, 69.6, 200)
put('press', 24.4, 63.1)
put('machine', 15.4, 65.4, 90)
put('mold', 27.4, 66.6, 270)
put('statue', 22.9, 62.75)
put('statue', 17.0, 62.75)
put('crates', 18.4, 73.35, 180)
put('sacks', 16.6, 73.3)

# Torre: la stanza di chi disegna.
put('shelf', 1.6, 26.6)
put('shelf', 4.0, 26.6)
put('desk', 2.4, 28.4)
put('easel', 12.6, 28.9, 225)
put('bookpile', 5.4, 28.7, 10)
put('bookpile', 1.0, 28.9, 70)
put('banner', 5.4, 26.0, 0, None, [0.3, 0.3, 0.55])
put('banner', 9.2, 26.0, 0, None, [0.3, 0.3, 0.55])
put('rug', 7.0, 33.6, 0, (2.4, 0.0, 7.4), [0.34, 0.26, 0.5])
put('statue', 1.0, 36.9, 135)
put('statue', 13.0, 32.6, 270)

# Il Margine: schizzi di cose, bianchi e neri.
WHITE = [0.93, 0.9, 0.82]
put('tree', 2.2, 83.8, 0, None, WHITE)
put('lamp', 5.0, 76.4)
put('lamp', 9.0, 76.4)
put('easel', 5.0, 84.2, 160)
put('house', -7.4, 79.1, 0, (2.5, 2.4, 1.5), WHITE)
put('tree', -13.6, 78.4, 0, None, WHITE)
put('tree', -3.8, 84.4, 0, None, WHITE)
put('desk', -7.0, 83.4)
put('house', -22.4, 79.1, 0, (3.0, 2.6, 2.0), WHITE)
put('tree', -18.8, 90.8, 0, None, WHITE)
put('column', -18.9, 84.6)
put('bookpile', -20.0, 83.4, 30)
put('house', 21.4, 77.1, 0, (3.0, 2.5, 2.0), WHITE)
put('tree', 26.2, 81.4, 0, None, WHITE)
put('tree', 17.8, 83.0, 0, None, WHITE)
put('bench', 23.4, 87.4, 180)
put('easel', 6.4, 116.8, 230)
put('tree', -1.0, 117.8, 0, None, WHITE)
put('lamp', 0.8, 115.0)
put('lamp', 5.2, 115.0)

# ===== Terzo atto: l'Arcipelago (tools/make_isles.py) =====
import make_isles
make_isles.build(globals())

# ===== La prima meta' del gioco: gli stessi oggetti, ma abbandonati da tempo =====
# Cortile, altopiano, terrazza e corridoio.
put('tree', 4.6, -5.0)
put('tree', -4.6, -6.6)
put('column', -7.9, -6.6)
put('bench', -7.6, 2.0, 90)
put('lamp', -3.2, -3.8)
put('lamp', 3.2, -3.6)
put('cart', 3.7, -5.9, 90)
put('column', -2.4, -11.5, y=2.0)
put('bookpile', -5.4, -9.2, 30, y=2.0)
put('tree', -5.2, -18.8, y=2.0)
put('crates', 2.4, -19.0, y=2.0)
put('barrel', -5.4, -15.6, y=2.0)
put('lamp', 6.4, -13.6)
put('barrel', 6.4, -9.8)
put('sacks', 6.5, -14.9)
# Archivio: i banchi dei copisti, qualche scaffale in piu', il sacrario.
put('desk', 0.9, -23.2)
put('desk', 3.2, -23.2)
put('desk', 0.9, -21.4)
put('desk', 3.2, -21.4)
put('rug', 2.0, -22.4, 0, (5.4, 0.0, 3.2), [0.4, 0.2, 0.28])
put('shelf', 9.6, -26.8, 270)
put('bookpile', 4.6, -22.6, 40)
put('bookpile', -2.6, -21.0, 15)
put('bookpile', 7.9, -39.2, 70)
put('statue', -1.5, -38.9)
put('statue', 5.7, -38.9)
put('easel', -4.9, -20.9)
put('globe', -4.6, -42.8, y=2.0)
put('desk', -2.0, -43.4, y=2.0)
put('shelf', 6.2, -43.6, y=2.0)
put('banner', -3.4, -44.0, 0, None, [0.36, 0.24, 0.5], y=2.0)
put('banner', 2.0, -44.0, 0, None, [0.36, 0.24, 0.5], y=2.0)
# Cisterna: impianti fermi e una fontana asciutta.
put('fountain', -20.5, 3.5)
put('machine', -25.0, -6.9)
put('pipe', -14.0, -7.75, 0, (3.0, 0, 0))
put('pipe', -27.75, 6.6, 90, (4.5, 0, 0))
put('column', -14.8, -6.6)
put('column', -25.4, 8.6)
put('column', -16.4, 9.2)
put('barrel', -10.8, -5.0)
put('barrel', -10.8, -4.3)
put('crate', -18.0, 9.2)
put('lamp', -11.9, 0.9)
# Osservatorio: strumenti puntati verso un cielo che non c'e' piu'.
put('telescope', -20.0, -25.8, 200, y=0.4)
put('globe', -16.0, -26.2, y=0.4)
put('telescope', -22.6, -15.6, 160)
put('shelf', -17.0, -33.7)
put('shelf', -14.6, -33.7)
put('shelf', -24.0, -33.7)
put('desk', -16.0, -31.6)
put('easel', -22.4, -30.2, 20)
put('globe', -10.9, -24.6)
put('bookpile', -14.6, -31.4, 25)
put('rug', -15.9, -32.0, 0, (4.6, 0.0, 2.6), [0.2, 0.22, 0.42])
put('lamp', -19.6, -11.0)
put('banner', -20.2, -34.0, 0, None, [0.2, 0.26, 0.55])
put('banner', -12.0, -34.0, 0, None, [0.2, 0.26, 0.55])
# Serra: alberi, graticci, il tavolo del giardiniere.
put('tree', 14.4, -3.0)
put('tree', 24.2, 1.2, 0, None, [0.36, 0.5, 0.2])
put('tree', 11.5, 8.0, 0, None, [0.3, 0.5, 0.24])
put('tree', 21.6, 9.3)
put('trellis', 16.2, -4.0)
put('trellis', 20.6, -4.0)
put('trellis', 23.6, -4.0)
put('fountain', 23.0, -1.0)
put('bench', 18.1, 0.6, 90)
put('table', 14.6, 9.4, 180)
put('sacks', 11.3, -1.6)
put('barrel', 11.2, -0.8)
# Camera dei segni.
put('rug', 0.0, 12.8, 0, (2.2, 0.0, 3.6), [0.5, 0.36, 0.16])
put('statue', 4.6, 17.6, 270)
put('column', 4.6, 20.0)
put('column', -4.4, 12.4)
# Fonderia: forni, incudini, il maglio.
put('kiln', 28.8, -32.9, 270)
put('anvil', 24.0, -33.6, 20)
put('anvil', 22.6, -31.0)
put('kiln', 21.2, -43.2)
put('barrel', 16.5, -34.6)
put('sacks', 29.2, -29.8)
put('cart', 13.4, -32.7)
put('lamp', 11.4, -30.0)
put('crate', 16.6, -40.4)
put('crates', 21.6, -26.7)
# Gallerie: puntelli, carrelli, lampade da minatore.
put('support', 14.0, -24.0)
put('support', 24.0, -24.0)
put('support', 27.6, -24.0)
put('minecart', 15.4, -17.2, 90)
put('minecart', 28.8, -18.8, 90)
put('barrel', 11.0, -16.2)
put('lamp', 11.2, -8.3)
put('crates', 21.7, -9.6, 90)
put('lamp', 23.4, -23.4)
put('sacks', 28.7, -8.0)
put('lamp', 28.9, -11.0)

# Controlli: nessun arredo addosso a muri, altri arredi, porte, oggetti, nemici o al percorso della luce.
errors = []
for i, (k, x0, z0, x1, z1, h, y) in enumerate(props):
    who = '%s (%.2f, %.2f)' % (k, (x0 + x1) / 2, (z0 + z1) / 2)
    for (k2, a0, b0, a1, b1, _, _y) in props[i + 1:]:
        if x0 < a1 and a0 < x1 and z0 < b1 and b0 < z1:
            errors.append('%s sopra %s (%.2f, %.2f)' % (who, k2, (a0 + a1) / 2, (b0 + b1) / 2))
    for s in d['solids']:
        if s['mat'] in ('wall', 'stone', 'ground', 'rock') and s.get('collide', True) and s['max'][1] > y + 0.3 and s['min'][1] < y + h and x0 < s['max'][0] and s['min'][0] < x1 and z0 < s['max'][2] and s['min'][2] < z1:
            errors.append('%s dentro il muro %s' % (who, s['id']))
    if not any(s['mat'] in ('ground', 'stone', 'paper', 'grass', 'sand', 'salt', 'moor', 'wreck', 'dock', 'pale') and abs(s['max'][1] - y) < 0.01 and s['min'][0] <= x0 and s['max'][0] >= x1 and s['min'][2] <= z0 and s['max'][2] >= z1 for s in d['solids']):
        errors.append('%s esce dal pavimento' % who)
    for (a0, b0, a1, b1, name) in KEEP:
        if x0 < a1 and a0 < x1 and z0 < b1 and b0 < z1:
            errors.append('%s sopra l\'enigma %s' % (who, name))

    def dist(px, pz):
        return (max(x0 - px, 0, px - x1) ** 2 + max(z0 - pz, 0, pz - z1) ** 2) ** 0.5
    pts = [('forziere ' + c['id'], c['pos'], 0.75) for c in P['chests']] + [('santuario ' + c['id'], c['pos'], 1.05) for c in P['shrines']]
    pts += [('arrivo ' + c['id'], c['spawn'], 0.8) for c in P['shrines']] + [('leva ' + c['id'], c['pos'], 0.75) for c in P['levers']]
    pts += [('pagina ' + c['id'], c['pos'], 0.55) for c in P['notes']] + [('nemico %s' % e['kind'], e['pos'], 0.85 if e['kind'] in ('brute', 'double', 'dam', 'beacon', 'ringer', 'zero', 'eraser', 'stag', 'vane', 'queen', 'captain', 'blank') else 0.6) for e in P['enemies']]
    all_beams = [P['beam']] + P['beams']
    for t in P['strokes']:
        pts += [('disegno ' + t['id'], [t['origin'][0] + cx * 1.5, 0, t['origin'][1] + cy * 1.5], 0.7) for cy, r_ in enumerate(t['rows']) for cx, ch in enumerate(r_) if ch != '.']
    pts += [('oggetto ' + q['id'], q['pos'], 0.6) for q in P['items']]
    pts += [('stele', P['stone']['pos'], 1.4)] + [('segno ' + q['id'], q['pos'], 1.3) for q in P['glyphs']['plates']]
    for w in d['wedges']:   # rampe, con un metro libero sotto e sopra
        (ax_, _, az_), (bx_, _, bz_) = w['start'], w['end']
        if ax_ == bx_:
            r = (ax_ - w['width'] / 2, min(az_, bz_) - 1, ax_ + w['width'] / 2, max(az_, bz_) + 1)
        else:
            r = (min(ax_, bx_) - 1, az_ - w['width'] / 2, max(ax_, bx_) + 1, az_ + w['width'] / 2)
        if x0 < r[2] and r[0] < x1 and z0 < r[3] and r[1] < z1:
            errors.append('%s sulla rampa %s' % (who, w['id']))
    for b in P['bridges']:
        if x0 < b['max'][0] + 1 and b['min'][0] - 1 < x1 and z0 < b['max'][2] + 1 and b['min'][2] - 1 < z1:
            errors.append('%s ostruisce il ponte %s' % (who, b['id']))
    for q in d['decor']:
        if not q.get('city') and dist(q['pos'][0], q['pos'][2]) < 0.2:
            errors.append('%s sopra una decorazione %s %s' % (who, q['kind'], q['pos']))
    pts += [('specchio ' + m['id'], m['pos'], 0.9) for b in all_beams for m in b['mirrors']] + [('cristallo', b[q] if q == 'receiver' else b[q]['pos'], 0.8) for b in all_beams for q in ('receiver', 'emitter')]
    pts += [('campana ' + b['id'], b['pos'], 1.2) for p_ in P['bells'] for b in p_['bells']]
    pts += [('anello ' + q['id'], q[k3], 0.7) for q in P['hooks'] for k3 in ('pos', 'land')]
    story = json.load(open(os.path.join(os.path.dirname(PATH), 'story.json'), encoding='utf-8'))
    for n in story['npcs']:
        pts += [('personaggio ' + n['id'], q, 0.75) for q in [n['pos']] + [m['pos'] for m in n.get('moves', [])]]
        for a, b in zip(n.get('walk', []), n.get('walk', [])[1:]):
            pts += [('passeggiata ' + n['id'], [a[0] + (b[0] - a[0]) * t / 20, 0, a[1] + (b[1] - a[1]) * t / 20], 0.4) for t in range(21)]
    for name, q, r in pts:
        if dist(q[0], q[2]) < r:
            errors.append('%s troppo vicino a %s (%.2f m)' % (who, name, dist(q[0], q[2])))
    for g in P['gates']:   # un metro libero davanti e dietro ogni porta
        if x0 < g['max'][0] + 1.0 and g['min'][0] - 1.0 < x1 and z0 < g['max'][2] + 1.0 and g['min'][2] - 1.0 < z1:
            errors.append('%s ostruisce la porta %s' % (who, g['id']))
    for (ax, line, o0, o1) in DOORS:
        lo, hi = ((o0, line - 1.0), (o1, line + 1.0)) if ax == 'x' else ((line - 1.0, o0), (line + 1.0, o1))
        if x0 < hi[0] and lo[0] < x1 and z0 < hi[1] and lo[1] < z1:
            errors.append('%s ostruisce il varco %s=%s %s-%s' % (who, ax, line, o0, o1))
    if h >= 0.95:
        for b in all_beams:
            path = [b['emitter']['pos']] + [m['pos'] for m in b['mirrors']] + [b['receiver']]
            for p, q in zip(path, path[1:]):
                if min(p[0], q[0]) - 0.2 < x1 and x0 < max(p[0], q[0]) + 0.2 and min(p[2], q[2]) - 0.2 < z1 and z0 < max(p[2], q[2]) + 0.2:
                    errors.append('%s sul raggio' % who)
# Le macerie sparse lasciano il posto agli arredi.
d['decor'] = [x for x in d['decor'] if not x.get('city') or not any(x0 - 0.35 < x['pos'][0] < x1 + 0.35 and z0 - 0.35 < x['pos'][2] < z1 + 0.35 for (_, x0, z0, x1, z1, _h, _y) in props)]
# Niente sepolto dentro una terrazza, compresi i personaggi di story.json.
for name, q, r in pts:
    if q[2] < 74 and q[1] < high(q[0], q[2]) - 0.01 and not name.startswith('arrivo'):
        errors.append('%s sepolto in una terrazza' % name)
    for w in d['wedges']:
        if w['id'].startswith('city_vramp_c'):
            (ax_, _, az_), (bx_, _, bz_), hw = w['start'], w['end'], w['width'] / 2
            r_ = (ax_ - hw, min(az_, bz_), ax_ + hw, max(az_, bz_)) if ax_ == bx_ else (min(ax_, bx_), az_ - hw, max(ax_, bx_), az_ + hw)
            if r_[0] - .2 < q[0] < r_[2] + .2 and r_[1] - .2 < q[2] < r_[3] + .2:
                errors.append('%s dentro la rampa %s' % (name, w['id']))
if errors:
    raise SystemExit('ARREDI DA SPOSTARE:\n  ' + '\n  '.join(sorted(set(errors))))


# --- Scrittura: una riga per elemento, come il resto del file -------------------------------------------------------------
def dump(v, ind):
    pad = '  ' * ind
    if isinstance(v, dict) and ind < 2 or (isinstance(v, dict) and ind == 2 and any(isinstance(x, list) and x and isinstance(x[0], dict) for x in v.values())):
        return '{\n' + ',\n'.join('%s  %s: %s' % (pad, json.dumps(k), dump(x, ind + 1)) for k, x in v.items()) + '\n' + pad + '}'
    if isinstance(v, list) and v and isinstance(v[0], dict):
        return '[\n' + ',\n'.join('%s  %s' % (pad, json.dumps(x, ensure_ascii=False)) for x in v) + '\n' + pad + ']'
    return json.dumps(v, ensure_ascii=False)


text = dump(d, 0) + '\n'
assert json.loads(text) == d
open(PATH, 'w', encoding='utf-8', newline='').write(text.replace('\n', '\r\n') if crlf else text)
print('citta:', len(d['solids']), 'solidi,', len(P['enemies']), 'nemici,', len(P['chests']), 'forzieri,', len(P['notes']), 'pagine')
print('ora: godot --headless --path . --script tools/bake_dress.gd -- --carto-test   (prati e coste)')
