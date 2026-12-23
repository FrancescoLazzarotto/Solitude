"""Genera la Citta' Copiata (seconda meta' del gioco) dentro levels/slice.json. Ripetibile: prima toglie cio' che aveva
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
        at = o1
    seg(at, b, h)


def gate(i, lo, hi, key, hint, text, **extra):
    P['gates'].append(dict({'id': i, 'city': True, 'min': lo, 'max': hi, 'opened_by': key, 'hint': hint, 'hint_radius': 2.0, 'hint_text': text}, **extra))


def enemy(x, z, kind, **extra):
    P['enemies'].append(dict({'city': True, 'pos': [x, 0.05, z], 'kind': kind}, **extra))


def note(i, x, z, title, text):
    P['notes'].append({'id': i, 'city': True, 'pos': [x, 0, z], 'radius': 1.8, 'title': title, 'text': text})


def chest(i, x, z, yaw, glow, toast, grants=None, bonus=None, **extra):
    c = {'id': i, 'city': True, 'pos': [x, 0.0, z], 'yaw': yaw, 'radius': 2.0, 'grants': grants, 'glow': glow, 'style': 'relic', 'sfx': 'item_get', 'toast': toast}
    if bonus:
        c['bonus'] = bonus
    c.update(extra)
    at = next(n for n, x_ in enumerate(P['chests']) if x_['id'] == 'core')   # il nucleo resta l'ultimo della prima meta'
    P['chests'].insert(len(P['chests']), c) if at < 0 else P['chests'].append(c)


def shrine(i, x, z, sx, sz):
    P['shrines'].append({'id': i, 'city': True, 'pos': [x, 0, z], 'spawn': [sx, 0.05, sz], 'radius': 2.4})


def lever(i, x, z, key, toast):
    P['levers'].append({'id': i, 'city': True, 'pos': [x, 0.0, z], 'radius': 1.8, 'grants': key, 'toast': toast})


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

# --- Muri esterni --------------------------------------------------------------------------------------------
solid([-28.5, -5, 25.5], [-9.75, 5, 26])
solid([-7, -5, 25.5], [28.5, 5, 26])
solid([-28.5, -5, 26], [-28, 5, 74.5])
solid([28, -5, 26], [28.5, 0.9, 74.5])
solid([-28, -5, 74], [28, 0.9, 74.5])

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
enemy(-4.0, 34.5, 'guardian')
enemy(-11.0, 31.0, 'skitter')
chest('city_vault', -1.8, 36.3, 270, [1.0, 0.4, 0.5], "Un cuore di rame, ancora nella carta da imballo: salute massima +1.", bonus={'max_hp': 1})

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
chest('city_seal_water', -26.0, 28.6, 90, [0.35, 0.75, 1.0], "Il SIGILLO DELLA GOCCIA.\nÈ freddo e non si asciuga mai.", grants='s_water')
chest('city_vial', -15.2, 60.4, 270, [0.4, 1.0, 0.8], "Una fiaschetta da idraulico: fiaschette massime +1.", bonus={'max_flasks': 1})
shrine('city_locks', -17.6, 41.0, -16.0, 42.4)
note('city_locks1', -15.4, 36.4, "Regola delle chiuse",
     "L'acqua non sale mai dove la chiami. Sale nella stanza dopo.\nChi lavora qui impara presto a non fidarsi di quello che vede davanti.")
note('city_locks2', -26.6, 40.0, "Appunto bagnato",
     "Goccia dice che l'acqua è l'unica cosa che non siamo riusciti a copiare.\nOgni volta viene uguale, e ogni volta è un'altra.")
enemy(-16.5, 33.5, 'skitter')
enemy(-15.5, 31.0, 'skitter')
enemy(-25.5, 44.5, 'brute')
enemy(-16.5, 55.0, 'guardian')
enemy(-25.0, 53.0, 'sentinel')
enemy(-25.5, 57.0, 'guardian')
enemy(-25.5, 34.5, 'sentinel')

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
chest('city_seal_light', 25.4, 60.3, 180, [1.0, 0.75, 0.3], "Il SIGILLO DELLA FIAMMA.\nFa luce senza scaldare, come i ricordi.", grants='s_light')
chest('city_spring', 26.6, 36.4, 180, [0.7, 0.9, 1.0], "Una molla da orologio di precisione: stamina massima +30.", bonus={'max_stamina': 30})
shrine('city_lights', 26.0, 47.0, 24.2, 46.2)
note('city_lights1', 15.8, 36.6, "Turno di notte",
     "Il primo accende, il secondo passa, il terzo riceve. Mai nella stessa stanza.\nCosì nessuno dei tre può dire di aver fatto luce da solo.")
note('city_lights2', 26.6, 52.0, "Lume",
     "Ho chiesto a Lume quale finestra fosse quella vera.\nHa risposto: quella da cui guardi. Da allora la tengo pulita.")
enemy(21.0, 31.0, 'guardian')
enemy(26.5, 31.5, 'sentinel')
enemy(20.0, 48.0, 'skitter')
enemy(16.0, 47.8, 'skitter')
enemy(26.0, 43.0, 'sentinel')
enemy(20.5, 56.5, 'brute')

# --- B3 B4 A4: le Campane. Quattro campane in quattro stanze; l'ordine si deduce dalle pagine ------------------------
zone('bells', -14, 50, 0, 74, [0.5, 0.46, 0.62], [0.95, 0.84, 1.0], [0.07, 0.05, 0.1])
zone('bells', -28.5, 62, -14, 74.5, [0.5, 0.46, 0.62], [0.95, 0.84, 1.0], [0.07, 0.05, 0.1])
P['bells'].append({'grants': 'bells', 'bells': [
    {'id': 'night', 'name': 'la campana del guardiano', 'pos': [-11.8, 0, 72.0], 'radius': 1.8, 'pitch': 0.75, 'color': [0.45, 0.5, 0.95]},
    {'id': 'baker', 'name': 'la campana del fornaio', 'pos': [-1.8, 0, 59.6], 'radius': 1.8, 'pitch': 1.0, 'color': [1.0, 0.7, 0.35]},
    {'id': 'scribe', 'name': 'la campana dello scriba', 'pos': [-26.2, 0, 64.0], 'radius': 1.8, 'pitch': 1.19, 'color': [0.75, 0.5, 0.95]},
    {'id': 'fountain', 'name': 'la campana della fontana', 'pos': [-9.0, 0, 48.0], 'radius': 1.8, 'pitch': 1.5, 'color': [0.4, 0.85, 0.95]},
]})
wall('x', 68.5, -28, -22, [(-26.5, -24, 'door')])
wall('z', -22, 68.25, 74)
gate('city_bells', [-26.5, 0, 68.25], [-24, 2.0, 68.75], 'bells', [-25.2, 0, 67.0], "Sulla porta è scolpita una giornata intera, dall'alba al silenzio.\nSi apre solo a chi la suona nell'ordine giusto.")
chest('city_seal_bells', -25.2, 72.2, 180, [0.8, 0.6, 1.0], "Il SIGILLO DELLA CAMPANA.\nSe lo avvicini all'orecchio, è mattina.", grants='s_bells')
chest('city_powder', -7.0, 72.8, 180, [1.0, 0.55, 0.25], "Polvere da festa, mai usata: bombe massime +2.", bonus={'max_bombs': 2})
shrine('city_bells', -2.4, 68.0, -4.0, 68.8)
note('city_bell1', -12.4, 52.0, "La giornata, prima parte",
     "Il fornaio non suonava mai per primo: a quell'ora qualcuno era già sveglio da un pezzo,\ncon una lanterna in mano e nessuno a cui dare il cambio.")
note('city_bell2', -15.6, 72.4, "La giornata, seconda parte",
     "Lo scriba si alzava con il profumo del pane. Appena taceva la campana del forno, la sua rispondeva.\nTra le due non è mai passato niente.")
note('city_bell3', -12.6, 64.0, "La giornata, ultima parte",
     "Quando suonava la fontana, i bambini tornavano a casa.\nDopo di lei non suonava più nessuno.")
enemy(-9.5, 56.5, 'guardian')
enemy(-4.0, 57.0, 'skitter')
enemy(-9.0, 68.0, 'sentinel')
enemy(-5.0, 71.0, 'guardian')
enemy(-19.0, 70.5, 'brute')
enemy(-24.0, 65.8, 'skitter')

# --- C3 C4 D4: i Calchi. Due arene, una colata da passare col rampino ------------------------------------------------
zone('works', 0, 50, 14, 74.5, [0.62, 0.46, 0.4], [1.0, 0.78, 0.62], [0.11, 0.05, 0.04])
zone('works', 14, 62, 28.5, 74.5, [0.62, 0.46, 0.4], [1.0, 0.78, 0.62], [0.11, 0.05, 0.04])
gate('city_arena1', [5.5, 0, 61.75], [8.5, 2.0, 62.25], 'arena1', [7, 0, 60.4], "La grata sente i passi dei custodi.\nFinché qualcuno di loro si muove in questa stanza, resta chiusa.")
for x, z, k in ((3.0, 57.0, 'guardian'), (11.0, 57.0, 'guardian'), (4.5, 59.5, 'skitter'), (9.5, 59.5, 'skitter')):
    enemy(x, z, k, group='arena1')
P['hooks'].append({'id': 'city_south', 'pos': [7.0, 0, 69.6], 'land': [7.0, 0.05, 70.6], 'range': 7.0, 'requires': 'hook'})
P['hooks'].append({'id': 'city_north', 'pos': [7.0, 0, 64.9], 'land': [7.0, 0.05, 63.8], 'range': 5.6, 'requires': 'hook'})
gate('city_crack', [-0.25, 0, 70.5], [0.25, 1.7, 73], 'bombs', [1.5, 0, 71.7], "Un muro tirato su in fretta tra due quartieri.\nLe crepe seguono la fretta.", crack=True, hint_radius=1.5)
shrine('city_works', 3.0, 71.0, 4.6, 71.6)
wall('x', 68.5, 22, 28, [(24, 26.5, 'door')])
wall('z', 22, 68.25, 74)
gate('city_works', [24, 0, 68.25], [26.5, 2.0, 68.75], 'arena2', [25.2, 0, 67.0], "Una mano di gesso tiene chiusa la porta.\nNon la lascerà finché i suoi calchi stanno in piedi.")
gate('city_works_short', [18.5, 0, 61.75], [21.5, 2.0, 62.25], 'arena2', [20, 0, 63.4], "Una scorciatoia verso i Lanternai, chiusa dalla stessa mano di gesso.")
for x, z, k in ((17.5, 66.0, 'brute'), (24.0, 65.0, 'guardian'), (18.0, 71.5, 'guardian'), (20.0, 64.5, 'skitter'), (20.0, 68.0, 'skitter'), (26.5, 64.0, 'sentinel')):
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
chest('city_atlas', 7.0, 27.4, 0, [0.9, 0.95, 1.0], "L'ATLANTE.\nTutte le strade, tutte le stanze. E una pagina bianca.", grants='atlas', ending=True)
note('city_tower', 12.2, 27.6, "L'ultima riga del primo",
     "Ho finito la mappa una volta sola. Appena ho chiuso l'ultima linea, fuori non è rimasto niente.\nAllora ho lasciato una stanza vuota, e ho chiesto a te di cercarla.")

# --- Il nucleo non e' piu' la fine ------------------------------------------------------------------------------------
for c in P['chests']:
    if c['id'] == 'core':
        c.pop('ending', None)
        c['toast'] = "Il NUCLEO del Cartografo.\nNel cortile, una porta che non si era mai mossa si è mossa."

# --- Decorazioni -------------------------------------------------------------------------------------------------------
random.seed(31)


def deco(kind, x, z, scale, color=None):
    it = {'kind': kind, 'city': True, 'pos': [round(x, 2), 0.0, round(z, 2)], 'yaw': random.randrange(360), 'scale': round(scale, 2)}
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
