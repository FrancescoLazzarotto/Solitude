"""Copertine per Steam: cielo, pianeta (tests/cover.gd) e titolo, nelle misure richieste da Steamworks.

  python tools/make_covers.py --renders <cartella di cover.gd> --out build/steam
"""
import argparse, math, os, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONTS = "C:/Windows/Fonts/"
MINT, CREAM = (192, 242, 230), (250, 244, 225)
# Regole di Steam: sulle copertine solo il titolo, sullo sfondo della libreria nessuna scritta e il soggetto negli 860x380 centrali.
# nome, misura, resa di partenza, dove sta il titolo (centro x, centro y, larghezza: frazioni), di quanto si sposta il disegno a destra
FORMATS = [
    ("header_capsule", (920, 430), "orizzontale", (0.31, 0.5, 0.52), 0.06),
    ("small_capsule", (462, 174), "orizzontale", (0.36, 0.5, 0.66), 0.17),
    ("main_capsule", (1232, 706), "principale", (0.31, 0.46, 0.52), 0.05),
    ("vertical_capsule", (748, 896), "verticale", (0.5, 0.14, 0.88), 0.0),
    ("library_capsule", (600, 900), "verticale", (0.5, 0.14, 0.88), 0.0),
    ("library_header", (920, 430), "orizzontale", (0.31, 0.5, 0.52), 0.06),
    ("library_hero", (3840, 1240), "larga", None, 0.0),
]
NAMES = {"it": ("IL", "CARTOGRAFO"), "en": ("THE", "CARTOGRAPHER")}


def sky(size, seed=4):
    w, h = size
    s = Image.new("RGB", (1, h))
    for y in range(h):
        k = y / h
        s.putpixel((0, y), tuple(int(a + (b - a) * k) for a, b in zip((12, 16, 36), (30, 58, 84))))
    img = s.resize(size).convert("RGBA")
    r = random.Random(seed)
    over = Image.new("RGBA", size)
    d = ImageDraw.Draw(over)
    u = min(w, h)
    for i in range(int(w * h / 9000)):
        x, y, q = r.random() * w, r.random() * h, r.uniform(0.0006, 0.0022) * u + 0.4
        d.ellipse((x - q, y - q, x + q, y + q), fill=(225, 238, 255, r.randint(60, 210)))
    c = (w * 0.5, h * 0.72) if w > 3 * h else (w * 0.70, h * 0.62) if w > h else (w * 0.5, h * 0.72)   # la bussola: cerchi graduati dietro al pianeta
    for k in (0.50, 0.68, 0.90):
        q = u * k
        d.ellipse((c[0] - q, c[1] - q, c[0] + q, c[1] + q), outline=(120, 200, 205, 46), width=max(1, int(u * 0.003)))
        for i in range(72):
            a = math.tau * i / 72
            l = q - u * (0.022 if i % 6 == 0 else 0.010)
            d.line((c[0] + math.cos(a) * q, c[1] + math.sin(a) * q, c[0] + math.cos(a) * l, c[1] + math.sin(a) * l), fill=(120, 200, 205, 60), width=max(1, int(u * 0.002)))
    return Image.alpha_composite(img, over)


def title(width, lang):
    """Il titolo su trasparente, largo `width`."""
    small, big = NAMES[lang]
    size = 400
    f = ImageFont.truetype(FONTS + "seguisb.ttf", size)
    w = f.getlength(big)
    f = ImageFont.truetype(FONTS + "seguisb.ttf", int(size * width / w))
    fs = f.size
    g = ImageFont.truetype(FONTS + "seguisb.ttf", int(fs * 0.62))
    pad = int(fs * 0.4)
    H = int(fs * 1.95) + pad * 2
    img, sh = Image.new("RGBA", (int(width) + pad * 2, H)), Image.new("RGBA", (int(width) + pad * 2, H))
    for layer, main_, low in ((sh, (6, 10, 24, 235), (6, 10, 24, 235)), (img, MINT + (255,), CREAM + (225,))):
        d = ImageDraw.Draw(layer)
        st = int(fs * 0.09) if layer is sh else 0
        kw = {"stroke_width": st, "stroke_fill": main_} if st else {}
        d.text((pad, pad), small, font=g, fill=low, **kw)
        x = pad + g.getlength(small) + fs * 0.22
        if layer is img:   # la linea che il cartografo sta tracciando
            d.line((x, pad + fs * 0.47, pad + width, pad + fs * 0.47), fill=MINT + (150,), width=max(1, int(fs * 0.035)))
            q = fs * 0.075
            d.ellipse((pad + width - q, pad + fs * 0.47 - q, pad + width + q, pad + fs * 0.47 + q), fill=(255, 150, 110, 255))
        d.text((pad, pad + fs * 0.62), big, font=f, fill=main_, **kw)
    sh = sh.filter(ImageFilter.GaussianBlur(max(1, fs * 0.09)))
    return Image.alpha_composite(sh, img)


def shade(size, tall):
    """Il buio dietro al titolo: da sinistra, o dall'alto nei formati alti."""
    n = 256
    ramp = Image.new("L", (1, n) if tall else (n, 1))
    for i in range(n):
        k = max(0.0, 1.0 - i / n / (0.34 if tall else 0.62))
        ramp.putpixel((0, i) if tall else (i, 0), int(235 * min(1.0, k * 1.7) ** 1.4))
    img = Image.new("RGBA", size, (14, 24, 48, 255))
    img.putalpha(ramp.resize(size, Image.BICUBIC))
    return img


def cover(img, size):
    k = max(size[0] / img.width, size[1] / img.height)
    img = img.resize((round(img.width * k), round(img.height * k)), Image.LANCZOS)
    x, y = (img.width - size[0]) // 2, (img.height - size[1]) // 2
    return img.crop((x, y, x + size[0], y + size[1]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--renders", required=True)
    ap.add_argument("--out", required=True)
    o = ap.parse_args()
    for lang in NAMES:
        out = os.path.join(o.out, lang)
        os.makedirs(out, exist_ok=True)
        for name, size, src, at, dx in FORMATS:
            art = Image.open(os.path.join(o.renders, src + ".png")).convert("RGBA")
            big = (size[0] * 2, size[1] * 2) if size[0] < 2000 else size
            img = sky(big)
            img.alpha_composite(cover(art, big), (int(big[0] * dx), 0))
            if at:
                img.alpha_composite(shade(big, big[1] > big[0]))
                t = title(big[0] * at[2], lang)
                img.alpha_composite(t, (max(0, int(big[0] * at[0] - t.width / 2)), max(0, int(big[1] * at[1] - t.height / 2))))
            img.convert("RGB").resize(size, Image.LANCZOS).save(os.path.join(out, name + ".png"))
        logo = title(1100, lang)
        logo.resize((1280, round(logo.height * 1280 / logo.width)), Image.LANCZOS).save(os.path.join(out, "library_logo.png"))
    print("copertine in", o.out)


main()
