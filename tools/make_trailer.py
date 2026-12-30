"""Monta il trailer: riprese (tests/trailer.gd) + titoli + musica del gioco. Un file per lingua.

  python tools/make_trailer.py --godot <godot_console.exe> --film <riprese.avi> --log <log.txt>                     gira (20 minuti)
  python tools/make_trailer.py --ffmpeg <ffmpeg.exe> --film <riprese.avi> --log <log.txt> --out build/trailer        monta

Le righe "CLIP nome primo ultimo" del log dicono dove sta ogni inquadratura. I tagli si decidono qui sotto.
"""
import argparse, os, re, subprocess, tempfile, time
from PIL import Image, ImageDraw, ImageFont, ImageFilter

FPS = 60
FADE = 0.35   # dissolvenza incrociata tra un'inquadratura e l'altra

# (inquadratura, secondi da saltare all'inizio, durata, titolo)
CUTS = [
    ("cortile", 0.2, 3.8, "wake"), ("ponte", 0.2, 4.0, "draw"), ("archivio", 0.6, 3.6, "fight"), ("serra", 0.0, 3.0, None),
    ("osservatorio", 0.6, 3.0, "world"), ("cisterna", 0.4, 2.7, "world"), ("piazza", 0.2, 3.0, None), ("acqua", 0.2, 3.2, "rooms"),
    ("luce", 0.2, 3.0, "rooms"), ("margine", 0.1, 3.2, None), ("porto", 0.2, 3.8, "sea"), ("mulino", 0.2, 2.8, "sea"), ("saline", 0.3, 2.6, None), ("barile", 0.2, 2.5, None),
    ("custode", 1.0, 3.6, "twelve"), ("cervo", 2.6, 3.0, "twelve"), ("faro", 0.6, 2.4, None), ("capitano", 2.6, 2.6, None),
    ("zero", 2.4, 2.2, None), ("regina", 2.6, 2.6, None), ("bianco", 2.4, 4.2, "blank"), ("titolo", 0.0, 6.0, "title"),
]
TEXT = {
    "it": {"wake": "Ti svegli con una mappa bianca sulla schiena.", "draw": "Si disegna dove passi.", "fight": "Ogni colpo si vede arrivare.",
           "world": "Un mondo copiato casa per casa.", "rooms": "Enigmi che non stanno in una stanza sola.", "sea": "E il posto da cui è stato copiato.",
           "twelve": "Dodici guardiani.", "blank": "L'ultimo foglio è ancora bianco.", "title": ("IL CARTOGRAFO", "una mappa che non c'è più")},
    "en": {"wake": "You wake with a blank map on your back.", "draw": "It draws itself where you walk.", "fight": "You can see every blow coming.",
           "world": "A world copied house by house.", "rooms": "Puzzles that don't fit in one room.", "sea": "And the place it was copied from.",
           "twelve": "Twelve guardians.", "blank": "The last page is still blank.", "title": ("THE CARTOGRAPHER", "a map that is no longer there")},
}
FONTS = "C:/Windows/Fonts/"
# Schermate per il negozio: (ripresa, a che punto). Fotogrammi veri del gioco, senza scritte.
STILLS = [("custode", .75), ("porto", .3), ("luce", .5), ("cervo", .75), ("osservatorio", .62), ("ponte", .5), ("capitano", .9), ("serra", .5), ("mulino", .5), ("bianco", .62)]


def card(text, size=(1920, 1080)):
    """Un titolo su sfondo trasparente: in basso al centro con un'ombra morbida, o il titolo del gioco a sinistra."""
    img = Image.new("RGBA", size)
    glow = Image.new("RGBA", size)
    d, g = ImageDraw.Draw(img), ImageDraw.Draw(glow)
    if isinstance(text, tuple):
        big, small = ImageFont.truetype(FONTS + "seguisb.ttf", 104), ImageFont.truetype(FONTS + "georgiai.ttf", 44)
        d.text((110, 430), text[0], font=big, fill=(192, 242, 230, 255))
        d.text((116, 570), text[1], font=small, fill=(255, 255, 255, 170))
        return img
    font = ImageFont.truetype(FONTS + "georgiai.ttf", 62)
    at = (size[0] // 2, size[1] - 150)
    for r in (9, 5):
        g.text(at, text, font=font, anchor="mm", fill=(8, 10, 18, 255), stroke_width=r, stroke_fill=(8, 10, 18, 230))
    glow = glow.filter(ImageFilter.GaussianBlur(10))
    d.text(at, text, font=font, anchor="mm", fill=(250, 244, 225, 255), stroke_width=1, stroke_fill=(20, 22, 34, 160))
    return Image.alpha_composite(glow, img)


def shoot(o):
    """Gira le scene. Il film prende la misura dal progetto, non da --resolution: per la partenza si mette un override.cfg."""
    with open("override.cfg", "w") as f:
        f.write("[display]\nwindow/size/viewport_width=1920\nwindow/size/viewport_height=1080\nwindow/size/mode=3\n")
    try:
        with open(o.log, "wb") as log:
            p = subprocess.Popen([o.godot, "--path", ".", "--fixed-fps", str(FPS), "--write-movie", os.path.abspath(o.film), "--script", "tests/trailer.gd",
                                  "--", "--carto-test", "--carto-menu3d"], stdout=log, stderr=subprocess.STDOUT)
            time.sleep(12)
    finally:
        os.remove("override.cfg")   # letto all'avvio: non serve piu', e non deve restare
    p.wait()


def main():
    ap = argparse.ArgumentParser()
    for a in ("film", "log"):
        ap.add_argument("--" + a, required=True)
    for a in ("ffmpeg", "godot", "out"):
        ap.add_argument("--" + a)
    ap.add_argument("--music", default="build/musica")
    ap.add_argument("--solo-schermate", action="store_true")
    o = ap.parse_args()
    if o.godot:
        shoot(o)
    if not o.ffmpeg:
        return
    clips = {n: (int(a) / FPS, int(b) / FPS) for n, a, b in re.findall(r"CLIP (\w+) (\d+) (\d+)", open(o.log, errors="ignore").read())}
    os.makedirs(o.out, exist_ok=True)
    tmp = tempfile.mkdtemp()

    # Quando comincia ogni inquadratura nel montaggio, e quanto dura ogni titolo (due vicine con lo stesso titolo = uno solo).
    start, t = [], 0.0
    for name, skip, dur, _ in CUTS:
        assert skip + dur <= clips[name][1] - clips[name][0] + 0.05, name
        start.append(t)
        t += dur - FADE
    total = t + FADE
    titles = []
    for i, (_, _, dur, key) in enumerate(CUTS):
        if key and titles and titles[-1][0] == key and titles[-1][3] == i - 1:
            titles[-1][2], titles[-1][3] = start[i] + dur, i
        elif key:
            titles.append([key, start[i], start[i] + dur, i])
    boss = start[[c[0] for c in CUTS].index("custode")]
    end = start[-1]

    shots = os.path.join(os.path.dirname(os.path.abspath(o.out)), "steam", "schermate")
    os.makedirs(shots, exist_ok=True)
    for i, (name, k) in enumerate(STILLS, 1):
        a, b = clips[name]
        subprocess.run([o.ffmpeg, "-y", "-loglevel", "error", "-ss", f"{a + (b - a) * k:.3f}", "-i", o.film, "-frames:v", "1", "-q:v", "1", "-update", "1",
                        os.path.join(shots, f"{i:02d}_{name}.jpg")], check=True)
    if o.solo_schermate:
        return

    for lang in TEXT:
        cmd = [o.ffmpeg, "-y", "-loglevel", "error"]
        for name, skip, dur, _ in CUTS:
            cmd += ["-ss", f"{clips[name][0] + skip:.3f}", "-t", f"{dur:.3f}", "-i", o.film]
        n = len(CUTS)
        for i, (key, a, b, _) in enumerate(titles):
            p = os.path.join(tmp, f"{lang}_{i}.png")
            card(TEXT[lang][key]).save(p)
            cmd += ["-loop", "1", "-framerate", str(FPS), "-t", f"{total:.2f}", "-i", p]
        m = n + len(titles)
        for f in ("theme_lights.wav", "theme_warden.wav", "music_ambient.wav"):
            cmd += ["-i", os.path.join(o.music, f)]
        f = []
        for i in range(n):
            f.append(f"[{i}:v]fps={FPS},scale=1920:1080,settb=AVTB,format=yuv420p[v{i}]")
            f.append(f"[{i}:a]aresample=48000,volume=0.8[a{i}]")
        v, a_ = "v0", "a0"
        for i in range(1, n):
            f.append(f"[{v}][v{i}]xfade=transition=fade:duration={FADE}:offset={start[i]:.3f}[x{i}]")
            f.append(f"[{a_}][a{i}]acrossfade=d={FADE}[y{i}]")
            v, a_ = f"x{i}", f"y{i}"
        for i, (key, s, e, _) in enumerate(titles):
            lead = 0.9 if key == "title" else 0.35
            out_ = "" if key == "title" else f",fade=out:st={e - 0.7:.2f}:d=0.4:alpha=1"
            f.append(f"[{n + i}:v]format=rgba,fade=in:st={s + lead:.2f}:d=0.5:alpha=1{out_}[t{i}]")
            f.append(f"[{v}][t{i}]overlay=format=auto[o{i}]")
            v = f"o{i}"
        f.append(f"[{v}]fade=in:st=0:d=0.8,fade=out:st={total - 0.9:.2f}:d=0.9,scale=out_range=tv:out_color_matrix=bt709,format=yuv420p[vout]")
        f.append(f"[{m}:a]aresample=48000,aloop=loop=-1:size=2e9,atrim=0:{boss + 0.8:.2f},afade=in:d=1.2,afade=out:st={boss - 0.4:.2f}:d=1.2,volume=1.5[m0]")
        f.append(f"[{m + 1}:a]aresample=48000,atrim=0:{end - boss + 1:.2f},afade=in:d=0.3,afade=out:st={end - boss - 0.2:.2f}:d=1.2,adelay={int(boss * 1000)}:all=1,volume=1.5[m1]")
        f.append(f"[{m + 2}:a]aresample=48000,atrim=0:{total - end + 0.5:.2f},afade=in:d=1.0,afade=out:st={total - end - 1.6:.2f}:d=1.6,adelay={int((end - 0.3) * 1000)}:all=1,volume=1.4[m2]")
        f.append(f"[{a_}][m0][m1][m2]amix=inputs=4:duration=first:normalize=0,alimiter=limit=0.9,loudnorm=I=-16:TP=-1.5,aresample=48000[aout]")
        out = os.path.join(o.out, f"trailer_{lang}.mp4")
        cmd += ["-filter_complex", ";".join(f), "-map", "[vout]", "-map", "[aout]", "-t", f"{total:.2f}", "-c:v", "libx264", "-crf", "17", "-preset", "medium",
                "-pix_fmt", "yuv420p", "-color_range", "tv", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", out]
        subprocess.run(cmd, check=True)
        print(out, f"{total:.1f} s, {os.path.getsize(out) / 1e6:.0f} MB")


main()
