"""Elenco di tutti i testi che il giocatore legge nei dati (levels/*.json). Lo usano la traduzione (levels/en.json) e tests/lang_test.gd (stessa logica).
  python tools/texts.py            stampa i testi senza traduzione, numerati
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIELDS = {'toast', 'hint_text', 'title', 'text', 'name', 'back', 'sealed', 'speaker', 'lines'}


def data_texts():
    out = []

    def walk(v, key):
        if isinstance(v, dict):
            for k, x in v.items():
                walk(x, k)
        elif isinstance(v, list):
            for x in v:
                walk(x, key)
        elif isinstance(v, str) and key in FIELDS and v and v not in out:
            out.append(v)
    for f in ('story.json', 'slice.json'):
        d = json.load(open(os.path.join(ROOT, 'levels', f), encoding='utf-8'))
        walk(d['props'] if 'props' in d else d, '')
        if 'npcs' in d:
            for n in d['npcs']:
                for x in (n.get('names') or {}).values():
                    if x not in out:
                        out.append(x)
    return out


if __name__ == '__main__':
    p = os.path.join(ROOT, 'levels', 'en.json')
    have = json.load(open(p, encoding='utf-8')) if os.path.exists(p) else {}
    for i, t in enumerate(x for x in data_texts() if x not in have):
        print('%d| %s' % (i, t.replace('\n', '\\n')))
