"""Enigmi a griglia dell'Arcipelago: risolutori usati da make_isles.py (che rifiuta un enigma impossibile o in cui ci si chiude dentro).
  push   massi da spingere sulle basi: '_' libero, '#' roccia, 'B' masso, 'o' base, 'X' masso gia' su una base
  lamps  lanterne: accenderne una cambia anche le vicine in croce: 'x' spenta, 'o' accesa, '.' niente
  path   sentiero nascosto: lista di caselle dalla prima fila all'ultima
"""
from collections import deque
from itertools import combinations

DIRS = ((1, 0), (-1, 0), (0, 1), (0, -1))


def solve_push(rows):
    """Ritorna (mosse minime [[x, y, dx, dy]...] o None, sicuro): sicuro = da nessuna mossa si resta chiusi dentro."""
    h, w = len(rows), len(rows[0])
    rock = {(x, y) for y in range(h) for x in range(w) if rows[y][x] == '#'}
    goals = {(x, y) for y in range(h) for x in range(w) if rows[y][x] in 'oX'}
    start = frozenset((x, y) for y in range(h) for x in range(w) if rows[y][x] in 'BX')

    def inside(c):
        return 0 <= c[0] < w and 0 <= c[1] < h

    cache = {}

    def outside_region(blocks):
        if blocks not in cache:
            cache[blocks] = compute(blocks)
        return cache[blocks]

    def compute(blocks):   # celle da cui si esce a piedi dalla griglia (tutto intorno e' terra libera)
        seen, q = set(), deque()
        for x in range(-1, w + 1):
            for y in range(-1, h + 1):
                if not inside((x, y)):
                    seen.add((x, y))
                    q.append((x, y))
        while q:
            c = q.popleft()
            for d in DIRS:
                n = (c[0] + d[0], c[1] + d[1])
                if inside(n) and n not in seen and n not in rock and n not in blocks:
                    seen.add(n)
                    q.append(n)
        return seen
    prev, q, best, safe = {start: None}, deque([start]), None, True
    while q:
        s = q.popleft()
        if best is None and goals <= s:
            best = s
        free = outside_region(s)
        for b in s:
            for d in DIRS:
                me, to = (b[0] - d[0], b[1] - d[1]), (b[0] + d[0], b[1] + d[1])
                if me not in free or not inside(to) or to in rock or to in s:
                    continue
                n = frozenset(s - {b} | {to})
                if me not in outside_region(n):
                    safe = False
                if n not in prev:
                    prev[n] = (s, [b[0], b[1], d[0], d[1]])
                    q.append(n)
    if best is None:
        return None, safe
    out = []
    while prev[best]:
        best, move = prev[best]
        out.append(move)
    return out[::-1], safe


def solve_lamps(rows):
    cells = [(x, y) for y, r in enumerate(rows) for x, ch in enumerate(r) if ch != '.']
    off = {(x, y) for y, r in enumerate(rows) for x, ch in enumerate(r) if ch == 'x'}
    for k in range(len(cells) + 1):
        for pick in combinations(cells, k):
            s = set(off)
            for (x, y) in pick:
                s ^= {c for c in ((x, y), (x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)) if c in cells}
            if not s:
                return [list(c) for c in pick]
    return None


def check_path(w, h, route):
    assert route[0][1] == 0 and route[-1][1] == h - 1 and len({tuple(c) for c in route}) == len(route)
    for a, b in zip(route, route[1:]):
        assert abs(a[0] - b[0]) + abs(a[1] - b[1]) == 1
    assert all(0 <= x < w and 0 <= y < h for x, y in route)


if __name__ == '__main__':   # ricerca di enigmi nuovi
    import random
    random.seed(8)
    for (w, h, nb, nr, lo, hi, tries) in ((4, 4, 2, 2, 6, 12, 400), (5, 5, 3, 3, 11, 18, 60), (5, 4, 2, 4, 8, 16, 400)):
        got = []
        for _ in range(tries):
            c = [(x, y) for x in range(w) for y in range(h)]
            pick = random.sample(c, nb * 2 + nr)
            g = [['_'] * w for _ in range(h)]
            for i, (x, y) in enumerate(pick):
                g[y][x] = 'B' if i < nb else 'o' if i < nb * 2 else '#'
            rows = [''.join(r) for r in g]
            sol, safe = solve_push(rows)
            if sol and safe and lo <= len(sol) <= hi:
                got.append((len(sol), rows))
        got.sort(reverse=True)
        print(w, h, len(got), got[:3], flush=True)
    for shape in (['.x.', 'xxx', '.x.'], ['xxx'] * 3, ['.xx.', 'xxxx', '.xx.']):
        cells = [(x, y) for y, r in enumerate(shape) for x, ch in enumerate(r) if ch != '.']
        got = []
        for _ in range(60):
            lit = set(random.sample(cells, random.randint(1, 3)))
            rows = [''.join('.' if ch == '.' else 'o' if (x, y) in lit else 'x' for x, ch in enumerate(r)) for y, r in enumerate(shape)]
            s = solve_lamps(rows)
            if s:
                got.append((len(s), rows))
        got.sort(reverse=True)
        print(got[:2], got[-1:] )
