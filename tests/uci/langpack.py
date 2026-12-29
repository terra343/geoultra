#!/usr/bin/env python3
"""A language pack from the stick (mount.s module 172; docs/design/
LOCALISATION.md "Language packs"), with an emulated Ultimate: each case a start
of its own with [system] language= and files in lang/ of the home folder.
Checked: the language in use (guLang), a text through guText, and the system
font at SystemFont, on the C128 the one for its columns.
Usage: tests/uci/langpack.py 64|40|80 CASE   (CASE: a name of CASES)
"""
import os
import sys

import vicestick                                                # (its paths, for the others)

ROOT = vicestick.ROOT
sys.path[:0] = [os.path.join(ROOT, "tools", "dev"), os.path.join(ROOT, "tools", "fonts"), os.path.join(ROOT, "tools")]
import letters  # noqa: E402
import mkfont  # noqa: E402
import mkfonts128  # noqa: E402
import mktexts  # noqa: E402

GU_LANG, EN, SECOND = 0xC0ED, 12, 13


def damaged(data):
    out = bytearray(data)
    out[0x3000] ^= 1
    return bytes(out)


# the setting; the files in lang/: {name: from build/packs*/nl.gul}; the language then
CASES = {
    "nl": ("nl", {"nl": lambda d: d}, "nl"),
    "capitals": ("NL", {"nl": lambda d: d}, "nl"),
    "missing": ("nl", {}, "en"),
    "damaged": ("nl", {"nl": damaged}, "en"),
    "cut": ("nl", {"nl": lambda d: d[:0x3000]}, "en"),
    "part": ("nl", {"nl": lambda d: d[:0x3010]}, "en"),
    "empty": ("nl", {"nl": lambda d: b""}, "en"),
    "layout": ("nl", {"nl": lambda d: d[:4] + b"\2" + d[5:]}, "en"),
    "large": ("nl", {"nl": lambda d: d + bytes(0x10000)}, "en"),
    "de": ("de", {"nl": lambda d: d}, "de"),
    "none": (None, {"nl": lambda d: d}, "en"),
    "noname": ("", {"nl": lambda d: d}, "en"),
    "folder": ("../lang/nl", {"nl": lambda d: d}, "en"),
    "long": ("nederlandstalig" * 20, {"nl": lambda d: d}, "en"),
}


def words(lang):
    """Two texts by number, as they come from guText."""
    texts = mktexts.source(os.path.join(ROOT, "lang", "texts.txt"))
    path = "en" if lang == "en" else os.path.join(ROOT, "lang", lang + ".po")
    got = {name: (n, mktexts.encode(text, name)) for n, name, _, text in mktexts.translated(texts, path)[0]}
    return [got["MENU_FILE"], got["LANG_FRESH_1"]]


def home(root, folder, case, packs):
    setting, files, _ = CASES[case]
    path = os.path.join(root, "Usb0", folder)
    os.makedirs(os.path.join(path, "lang"))
    data = open(os.path.join(ROOT, "build", packs, "nl.gul"), "rb").read()
    for name, change in files.items():
        with open(os.path.join(path, "lang", name + ".gul"), "wb") as f:
            f.write(change(data))
    with open(os.path.join(path, "SETTINGS.INI"), "w", newline="") as f:
        f.write("[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n"
                + ("" if setting is None else "language=%s\r\n" % setting) + "y2k=off\r\n")
    return path


def font(lang, columns):
    if columns == 80:
        return mkfonts128.font("w", lang, 0)
    return mkfont.build(letters.WithLetters(letters.EN, lang))


def main():
    machine, case = sys.argv[1:3]
    want = CASES[case][2]
    root = vicestick.stick("langpack-%s-%s" % (machine, case))
    ok = True

    def check(what, got, expected):
        nonlocal ok
        good = got == expected
        ok = ok and good
        print("%s %s %s: %s" % ("PASS" if good else "FAIL", machine, case, what) + ("" if good else ": %r, want %r" % (got, expected)))

    if machine == "64":
        sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
        import feharness as fh
        path = home(root, "GEOULTRA", case, "packs")

        def mounts(d81):
            os.link(d81, os.path.join(path, "b.d81"))
            open(os.path.join(path, "MOUNTS.INI"), "w", newline="").write(
                "[geoultra]\r\nformat=1\r\n[drives]\r\nB=/usb0/GEOULTRA/b.d81\r\n")
        fh.part81.basic_on = lambda *args: None         # (its folders: a minute, not used here)
        e = fh.Engine("langpack-" + case, 7100 + list(CASES).index(case), os.path.join(vicestick.BIN, "x64sc"),
                      vicestick.options(root), mounts)
        e.start()
        v, bank, stop, labels = e.v, None, e.stop, "kernal64.lbl"
        call = e.run
    else:
        import t1
        from example import h1                           # (h1.py here, not desktop80's)
        home(root, "GEOULTRA128", case, "packs128")
        vicestick.use128()
        h1.PORT = 7120 + list(CASES).index(case) + (20 if machine == "80" else 0)
        started = h1.start(root, int(machine))          # (kept: VICE ends with it)
        v = started.__enter__()
        d = t1.Tasks(v, int(machine))
        check("the desktop", h1.desktop(d), True)
        bank, stop, labels = t1.APP, started.__exit__, "kernal128.lbl"

        def call(code):
            d.call(None, code, 2)
    kernal = {p[2].lstrip("."): int(p[1], 16) for p in (li.split() for li in open(os.path.join(ROOT, "build", labels)))}

    def peek(at, size):
        return bytes(v.mem_get(at, at + size - 1, *([bank] if bank is not None else [])))

    try:
        check("the language in use", peek(GU_LANG, 1)[0], EN if want == "en" else SECOND)
        BUF = 0x7F60
        for number, text in words(want):
            gu = int.from_bytes(peek(0xC0EB, 2), "little")
            call([0xA9, BUF & 255, 0x85, 2, 0xA9, BUF >> 8, 0x85, 3, 0xA9, 64, 0x85, 6,
                  0xA9, number & 255, 0xA2, number >> 8, 0x20, gu & 255, gu >> 8])
            check("text %d" % number, peek(BUF, 64).split(b"\0")[0], text)
        shape = font(want, 80 if machine == "80" else 40)
        at = kernal["SystemFont"]
        got = bytes(v.mem_get(at, at + len(shape) - 1, bank if bank is not None else "ram"))
        check("the system font", got == shape, True)
    finally:
        stop(*(() if machine == "64" else (None, None, None)))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
