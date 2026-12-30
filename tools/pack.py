"""Impacchetta le esportazioni in build/pronti/: un archivio per sistema, gioco e demo.   python tools/pack.py
Linux in .tar.gz perche' lo zip fatto da Windows perde il permesso di esecuzione. Lo zip per Mac lo fa gia' Godot: si copia com'e'."""
import io, os, shutil, sys, tarfile, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
B, OUT = os.path.join(ROOT, "build"), os.path.join(ROOT, "build", "pronti")
VER = next(l.split('"')[1] for l in open(os.path.join(ROOT, "project.godot"), encoding="utf-8") if l.startswith("config/version"))
NOTE = {
    "windows": ("Avvia {exe}. Se Windows mostra un avviso, scegli \"Ulteriori informazioni\" e poi \"Esegui comunque\".",
                "Run {exe}. If Windows shows a warning, choose \"More info\" and then \"Run anyway\"."),
    "linux": ("Avvia {exe} (se serve: chmod +x {exe}). Richiede Vulkan. libcarto.so deve restare nella stessa cartella.",
              "Run {exe} (if needed: chmod +x {exe}). Requires Vulkan. Keep libcarto.so in the same folder."),
}


def readme(kind, exe):
    it, en = (t.format(exe=exe) for t in NOTE[kind])
    return ("IL CARTOGRAFO %s\n\n%s\n\nTHE CARTOGRAPHER %s\n\n%s\n" % (VER, it, VER, en)).replace("\n", "\r\n" if kind == "windows" else "\n").encode("utf-8")


def main():
    os.makedirs(OUT, exist_ok=True)
    for demo in (False, True):
        name = "IlCartografo-Demo" if demo else "IlCartografo"
        d = lambda s: os.path.join(B, ("demo" + ("-" + s if s else "")) if demo else s)
        made = []
        exe, dll = os.path.join(d(""), name + ".exe"), os.path.join(d(""), "carto.dll")
        if os.path.exists(exe):
            p = os.path.join(OUT, f"{name}-{VER}-windows.zip")
            with zipfile.ZipFile(p, "w", zipfile.ZIP_DEFLATED) as z:
                z.write(exe, name + ".exe")
                z.write(dll, "carto.dll")
                z.writestr("LEGGIMI.txt", readme("windows", name + ".exe"))
            made.append(p)
        exe = os.path.join(d("linux"), name + ".x86_64")
        if os.path.exists(exe):
            p = os.path.join(OUT, f"{name}-{VER}-linux.tar.gz")

            def mode(t, x):
                t.mode, t.uid, t.gid, t.uname, t.gname = x, 0, 0, "", ""   # niente nome utente nell'archivio
                return t
            with tarfile.open(p, "w:gz") as t:
                t.add(exe, f"{name}/{name}.x86_64", filter=lambda i: mode(i, 0o755))
                t.add(os.path.join(d("linux"), "libcarto.so"), f"{name}/libcarto.so", filter=lambda i: mode(i, 0o755))
                data = readme("linux", name + ".x86_64")
                i = tarfile.TarInfo(f"{name}/LEGGIMI.txt")
                i.size = len(data)
                t.addfile(mode(i, 0o644), io.BytesIO(data))
            made.append(p)
        z = os.path.join(d("mac"), name + "-mac.zip")
        if os.path.exists(z):
            p = os.path.join(OUT, f"{name}-{VER}-mac.zip")
            shutil.copyfile(z, p)
            made.append(p)
        for p in made:
            print(f"{os.path.basename(p):40} {os.path.getsize(p) / 1e6:6.0f} MB")


main()
