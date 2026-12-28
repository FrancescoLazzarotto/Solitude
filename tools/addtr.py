"""Aggiunge o toglie testi da tutte le lingue insieme (levels/{en,es,fr,de}.json; la chiave e' il testo italiano).
Uso: python tools/addtr.py < testi.txt   Una riga per testo, `\\n` per andare a capo:
    italiano | inglese | spagnolo | francese | tedesco
    !italiano            (toglie il testo da tutte)"""
import json, os, sys

LANGS = ['en', 'es', 'fr', 'de']
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.stdin.reconfigure(encoding='utf-8')
files = {l: os.path.join(ROOT, 'levels', l + '.json') for l in LANGS}
tables = {l: json.load(open(f, encoding='utf-8')) for l, f in files.items()}
for n, line in enumerate(sys.stdin, 1):
    line = line.rstrip('\r\n')
    if not line:
        continue
    if line[0] == '!':
        for t in tables.values():
            t.pop(line[1:].replace('\\n', '\n'), None)
        continue
    parts = [p.strip(' ').replace('\\n', '\n') for p in line.split('|')]
    assert len(parts) == 5 and all(parts), 'riga %d: servono cinque testi' % n
    for l, text in zip(LANGS, parts[1:]):
        tables[l][parts[0]] = text
for l, t in tables.items():
    json.dump(t, open(files[l], 'w', encoding='utf-8', newline='\n'), ensure_ascii=False, indent=1)
print({l: len(t) for l, t in tables.items()})
