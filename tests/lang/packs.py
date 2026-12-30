"""The language of GeoUltra for a test in VICE, which has no Ultimate and so
no SETTINGS.INI: guLang set; for a language pack (build/packs/, "make packs")
its file put into the REU first, where mount.s module 172 loads it to (the
loader's own test, with files: tests/uci/langpack.py)."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GU_LANG, ENGLISH, SECOND = 0xC0ED, 12, 13       # (reumap.inc REU_TEXTS, REU_TEXTS_DE)
BUILT_IN = ("en", "de")
CHUNK, AT, STUB = 0x1000, 0x5000, 0x6000        # (put back afterwards)
RESP_CHECKPOINT = 0x11


def plant(v, data):
    """DATA to REU bank SECOND, with the program stopped wherever it is."""
    name = os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")
    op = {p[2]: int(p[1], 16) for p in map(str.split, open(name))}[".SysRAMOp"]
    regs, zero = v.regs_get(), bytes(v.mem_get(0x02, 0x08))
    kept = bytes(v.mem_get(AT, STUB + 15))
    for at in range(0, len(data), CHUNK):
        part = data[at:at + CHUNK]
        v.mem_set(AT, part)
        v.mem_set(0x02, AT.to_bytes(2, "little") + at.to_bytes(2, "little") + len(part).to_bytes(2, "little") + bytes([SECOND]))
        v.mem_set(STUB, bytes([0x78, 0xA0, 0x90, 0x20, op & 0xFF, op >> 8, 0x4C, (STUB + 6) & 0xFF, STUB >> 8]))
        v.regs_set({"PC": STUB})
        v.checkpoint(STUB + 6)              # (VICE stops a little later: interrupts off, and a jmp to itself)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
    v.mem_set(AT, kept)
    v.mem_set(0x02, zero)
    v.regs_set({n: regs[n] for n in ("A", "X", "Y", "SP", "FL", "PC") if n in regs})


def use(v, lang):
    if lang not in BUILT_IN:
        plant(v, open(os.path.join(ROOT, "build", "packs", lang + ".gul"), "rb").read())
    v.mem_set(GU_LANG, bytes([ENGLISH if lang == "en" else SECOND]))
