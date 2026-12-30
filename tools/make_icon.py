"""Disegna l'icona del gioco: il Cartografo (testa bianca, visiera scura, occhi accesi, sciarpa) davanti a una mappa.
  python tools/make_icon.py   ->  icon_1024.png (macOS), icon.png (256) e icon.ico (16..256; le misure piccole hanno meno dettagli)
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 1024


def draw(small):
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    mask = Image.new('L', (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle((24, 24, S - 24, S - 24), 210, fill=255)
    bg = Image.new('RGBA', (S, S))
    px = bg.load()
    for y in range(S):
        t = y / S
        c = tuple(int(a + (b - a) * t) for a, b in zip((38, 112, 122), (14, 44, 66)))
        for x in range(S):
            px[x, y] = c + (255,)
    d = ImageDraw.Draw(bg)
    # la mappa: un foglio storto con tre pieghe, un sentiero e una croce
    sheet = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sheet)
    pts = [(120, 200), (376, 150), (632, 200), (904, 150), (904, 800), (632, 850), (376, 800), (120, 850)]
    sd.polygon(pts, fill=(240, 222, 178, 255))
    sd.polygon([(376, 150), (632, 200), (632, 850), (376, 800)], fill=(222, 200, 152, 255))
    if not small:
        for k in range(5):
            y = 260 + k * 120
            sd.line([(140, y + 20), (376, y - 20), (632, y + 20), (884, y - 20)], fill=(206, 180, 130, 255), width=6)
        for i in range(9):
            a = i / 8.0
            x, y = 170 + a * 660, 300 + math.sin(a * 5.2) * 70 - a * 60
            sd.ellipse((x - 13, y - 13, x + 13, y + 13), fill=(190, 84, 62, 255))
        for q in (-1, 1):
            sd.line((820 - 34, 214 - 34 * q, 820 + 34, 214 + 34 * q), fill=(190, 60, 50, 255), width=20)
    sh = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(sh).polygon([(x + 10, y + 26) for x, y in pts], fill=(0, 0, 0, 120))
    bg.alpha_composite(sh.filter(ImageFilter.GaussianBlur(18)))
    bg.alpha_composite(sheet)
    # il robot
    k = 1.12 if small else 1.0
    cx, cy = 512, 560

    def box(x0, y0, x1, y1):
        return tuple(int(v) for v in (cx + x0 * k, cy + y0 * k, cx + x1 * k, cy + y1 * k))
    glow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).rounded_rectangle(box(-290, -230, 290, 250), int(200 * k), fill=(20, 24, 40, 150))
    bg.alpha_composite(glow.filter(ImageFilter.GaussianBlur(26)))
    d = ImageDraw.Draw(bg)
    d.rounded_rectangle(box(-14, -330, 14, -200), 14, fill=(120, 130, 146))
    d.ellipse(box(-46, -392, 46, -300), fill=(110, 240, 236))
    d.polygon([box(150, 205, 0, 0)[:2], box(330, 250, 0, 0)[:2], box(400, 420, 0, 0)[:2], box(250, 400, 0, 0)[:2]], fill=(196, 62, 44))
    d.rounded_rectangle(box(-300, -240, 300, 240), int(200 * k), fill=(214, 220, 230))
    d.rounded_rectangle(box(-300, -240, 300, 200), int(196 * k), fill=(246, 248, 252))
    d.rounded_rectangle(box(-236, -120, 236, 120), int(112 * k), fill=(26, 32, 54))
    for sx in (-1, 1):
        e = box(sx * 108 - 50, -58, sx * 108 + 50, 62)
        halo = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(halo).ellipse((e[0] - 22, e[1] - 22, e[2] + 22, e[3] + 22), fill=(80, 230, 240, 120))
        bg.alpha_composite(halo.filter(ImageFilter.GaussianBlur(18)))
        d = ImageDraw.Draw(bg)
        d.rounded_rectangle(e, 48, fill=(130, 250, 246))
    d.rounded_rectangle(box(-262, 196, 262, 300), int(52 * k), fill=(226, 84, 56))
    d.rounded_rectangle(box(-262, 250, 262, 300), int(25 * k), fill=(200, 66, 46))
    im.paste(bg, (0, 0), mask)
    return im


if __name__ == '__main__':
    big, small = draw(False), draw(True)
    big.save(os.path.join(ROOT, 'icon_1024.png'))   # per macOS
    big.resize((256, 256), Image.LANCZOS).save(os.path.join(ROOT, 'icon.png'))
    sizes = [16, 24, 32, 48, 64, 128, 256]
    ims = [(small if s <= 48 else big).resize((s, s), Image.LANCZOS) for s in sizes]
    ims[-1].save(os.path.join(ROOT, 'icon.ico'), format='ICO', sizes=[(s, s) for s in sizes], append_images=ims[:-1])
