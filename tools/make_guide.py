"""Genera docs/GUIDA.md (percorso di prova e posizioni) dai dati del livello: levels/slice.json.
Uso: python tools/make_guide.py   (le coordinate sono x, z in metri; il cortile di partenza e' a (0, 7.5))."""
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
d = json.load(open(os.path.join(ROOT, 'levels', 'slice.json'), encoding='utf-8'))
p = d['props']


def at(a):
    return "(%g, %g)" % (a[0], a[2])


def region(x, z):
    for zn in d['zones']:
        if zn['min'][0] <= x <= zn['max'][0] and zn['min'][1] <= z <= zn['max'][1]:
            return zn['id']
    return 'cortile/altopiano'


NAMES = {'serra': 'Serra', 'obs': 'Osservatorio', 'forge': 'Fonderia', 'hall': 'Archivio', 'cistern': 'Cisterna',
         'vault': 'Camera dei segni', 'mine': 'Gallerie', 'city': 'Citta\' Copiata (ingresso)', 'plaza': 'Piazza',
         'locks': 'Chiuse', 'lights': 'Lanternai', 'bells': 'Campane', 'works': 'Calchi', 'tower': 'Torre', 'margin': 'Margine', 'isles': 'Porto', 'wood': 'Bosco di Rovi', 'wind': 'Crinale del Vento', 'salt': 'Saline', 'wreck': 'Relitti', 'beyond': 'Il Bianco', 'cortile/altopiano': 'Cortile e altopiano'}
KEYS = {'lantern': 'lanterna', 'lever': 'leva', 'cog': 'ingranaggio', 'sigil': 'sigillo', 'warden': 'Custode sconfitto',
        'forge': 'ponte della fonderia', 'ember': 'brace', 'glyphs': 'tre segni', 'lens': 'lente', 'core': 'nucleo', 'bombs': 'bombe',
        'hook': 'rampino', 'beam': 'enigma degli specchi', 'tower': 'i quattro sigilli', 'double': 'l\'altro Cartografo sconfitto', 'light': 'raggio dei Lanternai',
        'bells': 'campane in ordine', 'arena1': 'prima arena vinta', 'arena2': 'seconda arena vinta', 's_water': 'sigillo della goccia', 's_light': 'sigillo della fiamma',
        's_bells': 'sigillo della campana', 's_works': 'sigillo della mano', 'atlas': 'Atlante', 'margin': 'due disegni e l\'arena delle macchie', 'eraser': 'la Gomma sconfitta', 'quill': 'penna del Primo',
        'px': 'massi del Porto', 'wd1': 'massi del Bosco', 'wdx': 'secondi massi e radura vinta', 'vt1': 'lanterne del Crinale', 'vt2': 'nove lanterne', 'sl1': 'primo sentiero di sale', 'sl2': 'secondo sentiero di sale',
        'sl_a': 'granchi sconfitti', 'wr1': 'specchi dei Relitti', 'wr2': 'campane dei Relitti', 'names': 'i quattro nomi', 'n_wood': 'nome del Bosco', 'n_wind': 'nome del Vento', 'n_salt': 'nome del Sale', 'n_wreck': 'nome dei Relitti',
        'st4': 'ultimo disegno', 'mb_stag': 'Cervo sconfitto', 'mb_vane': 'Banderuola sconfitta', 'mb_queen': 'Regina sconfitta', 'mb_captain': 'Capitano sconfitto', 'blank': 'il Bianco sconfitto', 'page': 'il tavolo del Primo', 'decoy': 'la Sagoma'}

out = []
w = out.append
w("# Guida di prova (generata da `tools/make_guide.py`)\n")
w("Non e' una soluzione da giocatore ma una mappa per chi prova il gioco: coordinate in metri (x, z). Si parte nel cortile (0, 7.5); "
  "il nord e' z negativo. Premi M per la mappa.\n")
w("## Percorso consigliato\n")
route = [
    "**Cortile**: pagina a sinistra, stele dei tre segni (anello, triangolo, rombo), placca dell'**anello** a (7.8, 3). Il santuario e' a (0, 6).",
    "**Altopiano a nord** (rampa a (0, -4)): la **lanterna** a (-5, -10.8) apre i sentieri nascosti e un ponte. Il cuore a (0, -17.5).",
    "**Corridoio a est** (6..10, -8..-20): la leva a (8, -10.5) apre il cancello-scorciatoia; l'**ingranaggio** a (7, -19) apre la porta dell'archivio.",
    "**Archivio** (a nord): sala con il **Custode** (boss) a (2, -34). Il sigillo (forziere rosa) a (-4.4, -38.8) e la placca del **triangolo** a (-4.6, -30.2).",
    "**Fonderia** (porta a est dell'archivio): la leva a (18, -35.5) estende il ponte sul fossato; la **brace** a (27, -42.7) e' dietro un Bruto.",
    "**Sacrario**: il sigillo di brace chiude la rampa (si apre con la brace); la porta del sacrario si apre sconfiggendo il Custode. Il **nucleo** e' a (2, -42.6): apre la Citta' Copiata.",
    "**Cisterna** (ovest del cortile, cancello col sigillo): placca del **rombo** a (-22, -6.4), cuore, fiaschetta e un Bruto a guardia della pedana.",
    "**Camera dei segni** (sud del cortile): si apre quando le tre placche sono premute (anello, triangolo, rombo).",
    "**Serra** (est del cortile): il cancello di brina si apre con la **brace**; la **lente** e' nell'angolo nord-est (26, -1.5); sulla pedana, cuore e baccello.",
    "**Osservatorio** (a nord della Cisterna): il cancello si apre con la **lente**; sulla pedana la stella.",
    "**Gallerie** (a est del corridoio): le **bombe** stanno nella Fonderia a (24.5, -27.2) e abbattono il muro crepato a (10, -11.5). Dentro, il **rampino** a (13.6, -7.6) fa passare la voragine; oltre, i quattro specchi (soluzione nei dati: `beam`) aprono la porta di luce. Un altro muro crepato sta a sud del cortile, a (8.5, 10).",
    "**Citta' Copiata** (porta a sud del cortile, a (-8.4, 10), col nucleo): quattro quartieri attorno alla piazza, in qualunque ordine. Servono bombe o rampino per i Calchi.",
    "**Chiuse** (ovest): leva a (-16, 28.4), poi zattere e leva a (-26.2, 48.2), poi zattere e leva a (-26.2, 60), infine il sigillo a (-26, 28.6). Ogni leva riempie la vasca di un'altra stanza.",
    "**Lanternai** (est): sette specchi in tre stanze, da nord a sud (soluzione nei dati: `beams`). **Campane** (sud-ovest): guardiano (-11.8, 72), fornaia (-1.8, 59.6), scriba (-26.2, 64), fontana in piazza (-9, 48); l'ordine si deduce da tre pagine.",
    "**Calchi** (sud-est): arena, colata col rampino, seconda arena. Con i quattro sigilli si apre la **Torre** a nord della piazza: l'altro Cartografo e poi l'**Atlante**, che non e' la fine: a (10, 27.5) si apre la pagina bianca verso il Porto.",
    "**La Sagoma** (-3.2, 30.6), nella prima stanza della citta': si lascia dove si sta (tasto strumento) e i nemici comuni inseguono lei. Tiene premute le **lastre**: due nei Lanternai (18, 31) e (22, 33), due nelle Saline (-21.5, 192) e (-9, 189.5), tre nei Relitti (14.5, 205.5), (17.5, 203), (21, 209.5). Ogni forziere delle lastre la migliora; per le tre lastre servono due miglioramenti.",
    "**Forzieri falsi**: (-17, 48.4) nelle Chiuse, (-26.6, 81.9) nel Margine accanto a quello vero, (23.6, 191) nei Relitti. Non fanno luce e il coperchio ogni tanto si muove; battuti, danno una fiaschetta e le bombe.",
    "**Il Margine** (facoltativo; porta a sud dei Calchi, a (7, 74), dopo la seconda arena): tre disegni a un tratto disegnano i ponti; a est l'arena delle macchie; poi la Gomma (3, 102), che cancella il pavimento. La **penna del Primo** (3, 116.6) aggiunge una terza risposta davanti al tavolo del Primo.",
    "**Il Porto** (0, 152..182): terzo atto. Otto abitanti, quattro incarichi, i massi facoltativi a (4, 178) che aprono il forziere (-7.8, 167.4). Le quattro terre si fanno in qualunque ordine; ognuna da' un NOME.",
    "**Bosco di Rovi** (nord-ovest): massi a (-25, 175), radura con nemici, secondi massi a (-26, 160), poi il **Cervo di Rovi** (-20, 145.6): contro i tronchi si stordisce. **Crinale del Vento** (nord-est): lanterne a (22, 173), passerelle con le raffiche (si passa quando il vento cala), nove lanterne, la **Banderuola**.",
    "**Saline** (sud-ovest): sentiero da guardare e ricordare, i granchi, un secondo sentiero, la **Regina di Sale**. **Relitti** (sud-est): tre specchi (soluzione nei dati), quattro campane il cui ordine sta nelle pagine, il **Capitano**.",
    "**Il Bianco** (porta a sud del Porto, con i quattro nomi): l'ultimo disegno a un tratto, poi il **Bianco**, che cancella il pavimento, e il **tavolo del Primo** (0, 225.4): qui sta la scelta finale (due risposte, tre con la penna).",
]
for i, r in enumerate(route, 1):
    w("%d. %s" % (i, r))
w("\n## Santuari (checkpoint)\n")
w("| id | zona | posizione |\n|---|---|---|")
for s in p['shrines']:
    w("| %s | %s | %s |" % (s['id'], NAMES.get(region(s['pos'][0], s['pos'][2]), '?'), at(s['pos'])))
w("\n## Forzieri e ricompense\n")
w("| id | zona | posizione | contenuto |\n|---|---|---|---|")
for c in p['chests']:
    cont = []
    if c.get('grants'):
        cont.append("chiave: " + KEYS.get(c['grants'], c['grants']))
    b = c.get('bonus', {})
    for k, lab in (('max_hp', 'cuori'), ('max_stamina', 'stamina'), ('max_flasks', 'fiaschette'), ('max_bombs', 'bombe'), ('decoy', 'Sagoma')):
        if k in b:
            cont.append("%s +%g" % (lab, b[k]))
    if c.get('ending'):
        cont.append("finale")
    w("| %s | %s | %s | %s |" % (c['id'], NAMES.get(region(c['pos'][0], c['pos'][2]), '?'), at(c['pos']), ", ".join(cont)))
w("\n## Porte e cancelli\n")
w("| id | si apre con | posizione |\n|---|---|---|")
for g in p['gates']:
    k = g['opened_by']
    w("| %s | %s | %s |" % (g['id'], KEYS.get(k, k), at(g['min'])))
w("\n## Pagine di lore\n")
w("| id | titolo | posizione |\n|---|---|---|")
for n in p['notes']:
    w("| %s | %s | %s |" % (n['id'], n['title'], at(n['pos'])))
w("\n## Nemici per zona\n")
counts = {}
for e in p['enemies']:
    z = NAMES.get(region(e['pos'][0], e['pos'][2]), '?')
    counts.setdefault(z, {}).setdefault(e['kind'], 0)
    counts[z][e['kind']] += 1
KN = {'guardian': 'guardiani', 'brute': 'bruti', 'sentinel': 'sentinelle', 'warden': 'Custode', 'skitter': 'scattanti', 'double': 'altro Cartografo', 'shield': 'scudieri', 'bomber': 'fuochisti', 'mender': 'rammendatori',
      'dam': 'La Diga', 'beacon': 'Il Faro', 'ringer': 'Il Campanaro', 'zero': 'Calco Zero', 'blot': 'macchie', 'eraser': 'La Gomma',
      'thorn': 'rovi', 'gull': 'gabbiani', 'crab': 'granchi', 'drowned': 'annegati', 'stag': 'Il Cervo di Rovi', 'vane': 'La Banderuola', 'queen': 'La Regina di Sale', 'captain': 'Il Capitano', 'blank': 'Il Bianco', 'scribe': 'scriba', 'jelly': 'meduse', 'mimic': 'forzieri falsi'}
for z, c in counts.items():
    w("- **%s**: %s" % (z, ", ".join("%d %s" % (n, KN.get(k, k)) for k, n in c.items())))
w("\nTotali: %d santuari, %d forzieri, %d pagine, %d porte, %d nemici.\n" % (len(p['shrines']), len(p['chests']), len(p['notes']), len(p['gates']), len(p['enemies'])))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import re
src = open(os.path.join(ROOT, 'scripts', 'stamps.gd'), encoding='utf-8').read()
w("## Timbri\n")
w("| timbro | effetto | da dove |\n|---|---|---|")
for sid, name, what, where in re.findall(r'^\t\["(\w+)", "([^"]+)", "([^"]+)", "([^"]+)"', src, re.M):
    w("| %s | %s | %s |" % (name, what, where.replace('chest:', 'forziere ').replace('treasure:', 'tesoro ')))
src = open(os.path.join(ROOT, 'scripts', 'extras.gd'), encoding='utf-8').read()
w("\n## Tesori (ritagli di mappa)\n")
w("| id | ritaglio | dove scavare |\n|---|---|---|")
for tid, a, b in re.findall(r'"id": "(\w+)", "scrap": Vector3\(([^)]*)\), "at": Vector3\(([^)]*)\)', src):
    fa, fb = [[float(v) for v in t.split(',')] for t in (a, b)]
    w("| %s | %s %s | %s %s |" % (tid, NAMES.get(region(fa[0], fa[2]), '?'), at(fa), NAMES.get(region(fb[0], fb[2]), '?'), at(fb)))
w("")
w("## I Fogli (fold_data.gd)\n")
w("Pagine blu in piedi; ognuna compare finita la precedente: cortile (-4.3, 6.9), archivio (1.4, -23.6), cisterna (-16.6, 5), piazza (-6.6, 42.6). Tasto mappa: guarda dall'alto e scegli la striscia (contate da 1).\n")
w("1. **Il Foglio Strappato**: piega la 2, attraversa; piega la 4. Da qui in poi, accanto a un santuario la mappa si piega verso gli altri gia' usati.")
w("2. **Le Due Meta'**: piega la 3 (la stella disegna un forziere sulla prima striscia: cuore), poi la 2 (il cerchio apre la porta), passa, piega la 4.")
w("3. **Inchiostro Fresco**: piega la 2 e riaprila: l'inchiostro ora e' anche di la'. Leva, porta, poi piega la 4 per schiacciare i nemici.")
w("4. **Le Forbici**: quando si fermano e tagliano, spostati e piega la loro striscia; poi spada. Alla fine Grinza fa da ponte.")
w("5. **Segreto di Grinza**: tornata nel cortile ha quattro colori addosso. Rientrare nel quarto foglio e piegare di fila verde (5), sabbia (2 o 6), blu (3), rosa (4): dall'ultima piega aperta alla prima.\n")
w("## Opzioni utili per provare\n")
w("- Opzioni > **Difficolta' Facile**: colpi da 1 cuore al massimo, nemici piu' fragili.")
w("- Avvio con `-- --carto-play --carto-new-game` salta il menu e riparte da zero.")
w("- Finale **completo**: serve ogni pagina e ogni forziere.\n")
open(os.path.join(ROOT, 'docs', 'GUIDA.md'), 'w', encoding='utf-8', newline='\n').write("\n".join(out))
print("ok", len(out))
