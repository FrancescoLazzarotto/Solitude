"""Monta il trailer: riprese (tests/trailer.gd) + titoli + musica del gioco. Un file per lingua.

  python tools/make_trailer.py --godot <godot_console.exe> --film <cartella riprese>                     gira [--gruppi 0,3]
  python tools/make_trailer.py --ffmpeg <ffmpeg.exe> --film <cartella riprese> --out build/trailer        monta

Le righe "CLIP nome primo ultimo" dei log (N.txt accanto a N.avi) dicono dove sta ogni inquadratura. I tagli si decidono qui sotto.
"""
import argparse, os, re, subprocess, tempfile, time
from PIL import Image, ImageDraw, ImageFont, ImageFilter

FPS = 60
FADE = 0.35   # dissolvenza incrociata tra un'inquadratura e l'altra

# (inquadratura, secondi da saltare all'inizio, durata, titolo). Prima la piega: chi guarda decide nei primi secondi.
CUTS = [
    ("piega", 0.3, 3.1, "fold"), ("piega", 3.05, 2.45, "touch"), ("cortile", 0.2, 3.6, "draw"), ("archivio", 0.6, 3.2, "fight"),
    ("meta", 0.4, 4.4, "whole"), ("serra", 0.0, 2.4, None), ("luce", 0.2, 2.8, None), ("schiaccia", 0.3, 4.2, "crush"),
    ("piazza", 0.2, 2.6, "world"), ("porto", 0.2, 3.2, "world"), ("mulino", 0.2, 2.4, None), ("barile", 0.2, 2.3, None),
    ("custode", 1.0, 3.0, "twelve"), ("cervo", 2.6, 2.6, "twelve"), ("capitano", 2.6, 2.4, None), ("forbici", 4.5, 5.2, "shears"),
    ("lettera", 0.8, 4.6, "crane"), ("bianco", 2.4, 3.6, "blank"), ("titolo", 0.0, 6.0, "title"),
]
TEXT = {
    "it": {"fold": "Piega la mappa.", "touch": "Due posti lontani si toccano.", "draw": "Il mondo si disegna dove passi.", "fight": "Ogni colpo si vede arrivare.",
           "whole": "I disegni a metà tornano interi.", "crush": "E chi sta sulla piega, peggio per lui.", "world": "Un mondo copiato casa per casa.",
           "twelve": "Dodici guardiani.", "shears": "E un paio di forbici.", "crane": "Qualcuno ti ha lasciato una lettera.", "blank": "L'ultimo foglio è ancora bianco.",
           "title": ("IL CARTOGRAFO", "una mappa che non c'è più")},
    "en": {"fold": "Fold the map.", "touch": "Two distant places touch.", "draw": "The world draws itself where you walk.", "fight": "You can see every blow coming.",
           "whole": "Half drawings become whole.", "crush": "Mind who's standing on the crease.", "world": "A world copied house by house.",
           "twelve": "Twelve guardians.", "shears": "And a pair of scissors.", "crane": "Someone left you a letter.", "blank": "The last page is still blank.",
           "title": ("THE CARTOGRAPHER", "a map that is no longer there")},
}
# Le riprese si girano a gruppi, un avvio del gioco per gruppo: con poca memoria una sola ripresa lunga veniva chiusa dal sistema.
GROUPS = [["piega", "cortile", "archivio"], ["meta", "serra", "luce", "schiaccia"], ["piazza", "porto", "mulino", "barile"], ["custode", "cervo", "capitano"],
          ["forbici", "lettera"], ["osservatorio", "ponte", "bianco", "titolo"]]
FONTS = "C:/Windows/Fonts/"
# Schermate per il negozio: (ripresa, a che punto). Fotogrammi veri del gioco, senza scritte.
STILLS = [("piega", .3), ("cortile", .35), ("custode", .75), ("meta", .28), ("porto", .3), ("forbici", .355), ("lettera", .4), ("cervo", .75), ("luce", .5), ("schiaccia", .5),
          ("osservatorio", .62), ("capitano", .9)]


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
    os.makedirs(o.film, exist_ok=True)
    for k, names in enumerate(GROUPS):
        if o.gruppi and str(k) not in o.gruppi.split(","):
            continue
        film, logf = os.path.join(o.film, f"{k}.avi"), os.path.join(o.film, f"{k}.txt")
        with open("override.cfg", "w") as f:
            f.write("[display]\nwindow/size/viewport_width=1920\nwindow/size/viewport_height=1080\nwindow/size/mode=3\n")
        try:
            with open(logf, "wb") as log:
                p = subprocess.Popen([o.godot, "--path", ".", "--fixed-fps", str(FPS), "--write-movie", os.path.abspath(film), "--script", "tests/trailer.gd",
                                      "--", "--carto-test", "--carto-menu3d", "--shots=" + ",".join(names)], stdout=log, stderr=subprocess.STDOUT)
                time.sleep(12)
        finally:
            os.remove("override.cfg")   # letto all'avvio: non serve piu', e non deve restare
        p.wait()
        print(k, names, re.findall(r"CLIP .*", open(logf, errors="ignore").read()), flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--film", required=True)
    for a in ("ffmpeg", "godot", "out", "gruppi", "lingua"):
        ap.add_argument("--" + a)
    ap.add_argument("--music", default="build/musica")
    ap.add_argument("--solo-schermate", action="store_true")
    o = ap.parse_args()
    if o.godot:
        shoot(o)
    if not o.ffmpeg:
        return
    clips = {}   # nome -> inizio, fine, filmato
    for k in range(len(GROUPS)):
        for n, a, b in re.findall(r"CLIP (\w+) (\d+) (\d+)", open(os.path.join(o.film, f"{k}.txt"), errors="ignore").read()):
            clips[n] = (int(a) / FPS, int(b) / FPS, os.path.join(o.film, f"{k}.avi"))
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
    for old in os.listdir(shots):   # restano solo quelle di oggi
        os.remove(os.path.join(shots, old))
    for i, (name, k) in enumerate(STILLS, 1):
        a, b, film = clips[name]
        subprocess.run([o.ffmpeg, "-y", "-loglevel", "error", "-ss", f"{a + (b - a) * k:.3f}", "-i", film, "-frames:v", "1", "-q:v", "1", "-update", "1",
                        os.path.join(shots, f"{i:02d}_{name}.jpg")], check=True)
    if o.solo_schermate:
        return

    # Un pezzo alla volta (da un taglio al successivo, dissolvenza compresa) e poi si uniscono senza ricomprimere: tutti i flussi
    # insieme non stanno nella memoria di un portatile. Tempi e durate sono multipli esatti di un fotogramma.
    v264 = ["-c:v", "libx264", "-crf", "17", "-preset", "medium", "-threads", "4", "-pix_fmt", "yuv420p", "-color_range", "tv", "-colorspace", "bt709",
            "-color_primaries", "bt709", "-color_trc", "bt709", "-video_track_timescale", "15360"]
    run = lambda c: subprocess.run([o.ffmpeg, "-y", "-loglevel", "error"] + c, check=True)
    n = len(CUTS)
    for lang in [o.lingua] if o.lingua else TEXT:
        parts = []
        for i, (name, skip, dur, _) in enumerate(CUTS):
            t0, t1 = start[i], start[i + 1] if i + 1 < n else total
            cmd, f = ["-ss", f"{clips[name][0] + skip:.4f}", "-t", f"{t1 - t0:.4f}", "-i", clips[name][2]], [f"[0:v]fps={FPS},settb=AVTB,format=yuv420p[v0]"]
            v, k = "v0", 1
            if i:
                pn, ps, pd, _ = CUTS[i - 1]
                cmd += ["-ss", f"{clips[pn][0] + ps + pd - FADE:.4f}", "-t", f"{FADE:.4f}", "-i", clips[pn][2]]
                f.append(f"[1:v]fps={FPS},settb=AVTB,format=yuv420p[p];[p][v0]xfade=transition=fade:duration={FADE}:offset=0[x]")
                v, k = "x", 2
            for key, s, e, _ in titles:
                if s < t1 - 0.01 and e > t0 + FADE + 0.01:
                    png = os.path.join(tmp, f"{lang}_{key}.png")
                    card(TEXT[lang][key]).save(png)
                    cmd += ["-loop", "1", "-framerate", str(FPS), "-t", f"{t1 - s:.4f}", "-i", png]
                    out_ = "" if key == "title" else f",fade=out:st={e - s - 0.7:.2f}:d=0.4:alpha=1"
                    f.append(f"[{k}:v]format=rgba,fade=in:st={0.9 if key == 'title' else 0.35}:d=0.5:alpha=1{out_},trim=start={max(0, t0 - s):.4f},setpts=PTS-STARTPTS[t{k}]")
                    f.append(f"[{v}][t{k}]overlay=format=auto[o{k}]")
                    v, k = f"o{k}", k + 1
            ends = ("fade=in:st=0:d=0.5," if i == 0 else "") + (f"fade=out:st={t1 - t0 - 0.9:.2f}:d=0.9," if i == n - 1 else "")
            f.append(f"[{v}]{ends}scale=out_range=tv:out_color_matrix=bt709,format=yuv420p[vout]")
            parts.append(os.path.join(tmp, f"{lang}_{i:02d}.mp4"))
            run(cmd + ["-filter_complex", ";".join(f), "-map", "[vout]", "-frames:v", str(round((t1 - t0) * FPS)), "-an"] + v264 + [parts[-1]])
        listed = os.path.join(tmp, f"{lang}.txt")
        with open(listed, "w") as h:
            h.writelines(f"file '{p.replace(os.sep, '/')}'\n" for p in parts)

        sound, f = os.path.join(tmp, "audio.m4a"), []
        if not os.path.exists(sound):   # uguale in tutte le lingue
            cmd = []
            for name, skip, dur, _ in CUTS:
                cmd += ["-vn", "-ss", f"{clips[name][0] + skip:.3f}", "-t", f"{dur:.3f}", "-i", clips[name][2]]
            for w in ("theme_lights.wav", "theme_warden.wav", "music_ambient.wav"):
                cmd += ["-i", os.path.join(o.music, w)]
            f += [f"[{i}:a]aresample=48000,volume=0.8[a{i}]" for i in range(n)]
            a_ = "a0"
            for i in range(1, n):
                f.append(f"[{a_}][a{i}]acrossfade=d={FADE}[y{i}]")
                a_ = f"y{i}"
            f.append(f"[{n}:a]aresample=48000,aloop=loop=-1:size=2e9,atrim=0:{boss + 0.8:.2f},afade=in:d=0.6,afade=out:st={boss - 0.4:.2f}:d=1.2,volume=1.5[m0]")
            f.append(f"[{n + 1}:a]aresample=48000,atrim=0:{end - boss + 1:.2f},afade=in:d=0.3,afade=out:st={end - boss - 0.2:.2f}:d=1.2,adelay={int(boss * 1000)}:all=1,volume=1.5[m1]")
            f.append(f"[{n + 2}:a]aresample=48000,atrim=0:{total - end + 0.5:.2f},afade=in:d=1.0,afade=out:st={total - end - 1.6:.2f}:d=1.6,adelay={int((end - 0.3) * 1000)}:all=1,volume=1.4[m2]")
            f.append(f"[{a_}][m0][m1][m2]amix=inputs=4:duration=first:normalize=0,alimiter=limit=0.9,loudnorm=I=-16:TP=-1.5,aresample=48000[aout]")
            run(cmd + ["-filter_complex", ";".join(f), "-map", "[aout]", "-t", f"{total:.2f}", "-c:a", "aac", "-b:a", "256k", sound])
        out = os.path.join(o.out, f"trailer_{lang}.mp4")
        run(["-f", "concat", "-safe", "0", "-i", listed, "-i", sound, "-map", "0:v", "-map", "1:a", "-c", "copy", "-movflags", "+faststart", out])
        print(out, f"{total:.1f} s, {os.path.getsize(out) / 1e6:.0f} MB", flush=True)


main()
