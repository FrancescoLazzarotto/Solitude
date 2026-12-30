"""Toglie dalle librerie in bin/ i percorsi di questo computer (nome utente) e abbassa a macOS 11 il sistema minimo del .dylib.   python tools/clean_native.py
Non serve se si ricompila con tools/build_cross.sh e tools/build.ps1, che ora lo fanno da soli. Le sostituzioni hanno la stessa lunghezza: niente si sposta."""
import getpass, os, re, struct

BIN = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "bin")
MIN = 11 << 16


def slices(d):
    if d[:4] == b"\xca\xfe\xba\xbe":
        return [struct.unpack_from(">5I", d, 8 + 20 * i)[2] for i in range(struct.unpack_from(">I", d, 4)[0])]
    return [0]


for name in sorted(os.listdir(BIN)):
    p = os.path.join(BIN, name)
    d = bytearray(open(p, "rb").read())
    size, user = len(d), getpass.getuser().encode()
    hits = list(re.finditer(rb"(?i)(users[\\/]+)" + re.escape(user), bytes(d)))
    for m in hits:
        d[m.end(1):m.end()] = b"-" * len(user)
    note = ""
    if name.endswith(".dylib"):
        for base in slices(d):
            assert struct.unpack_from("<I", d, base)[0] == 0xFEEDFACF
            o = base + 32
            for _ in range(struct.unpack_from("<I", d, base + 16)[0]):
                cmd, sz = struct.unpack_from("<2I", d, o)
                if cmd == 0x32 and struct.unpack_from("<I", d, o + 12)[0] > MIN:
                    struct.pack_into("<I", d, o + 12, MIN)
                    note += " min 11.0"
                if cmd == 0xD:   # il nome della libreria: era il percorso di compilazione
                    at = struct.unpack_from("<I", d, o + 8)[0]
                    new = b"@rpath/libcarto.dylib"
                    assert len(new) < sz - at
                    d[o + at:o + sz] = new.ljust(sz - at, b"\0")
                o += sz
    assert len(d) == size
    open(p, "wb").write(d)
    print(name, len(hits), "percorsi tolti" + note)
