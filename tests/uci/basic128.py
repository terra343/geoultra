#!/usr/bin/env python3
"""geoBASIC 1.0 under GeoUltra128, 40 columns (issue #146). It reads addresses
in the jump table and goes from there into the kernal: BitmapUp's, to change its
two stores in RAM block 0 (gate128.s BitmapUpGate); GetNextChar's, for the key
queue it empties and watches (info.s NextCharGate). It also puts a FindFTypes
of its own in the table while its Open box is up (gate128.s OWNGATE).

Checked: it starts and the clock goes on; the addresses it found; a new
document, an endless program run and ended with the STOP key (which it sees in
the queue); back in the desktop, the stores are as built (gate128.s JtRamOp);
its Open box, for which it puts a FindFTypes of its own in the table
(gate128.s OWNGATE; filebox.s OwnFTypes, #147).
Then a program made with it (#158, Samp Appl2 of 1988; GEOS_BASICAPP_DNP,
skipped when missing): it calls a routine through CallRoutine that drops its
return address; started with GEOS 2.0's address of BitmapUp's stores in it, it
must search (docfold.s BasicApp), and after its Quit the kernal is as before.
The program is the user's own (GEOS_GDOS_DNP, as tests/desktop/d57.py).
Usage: tests/uci/basic128.py
"""
import importlib.util
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tests", "uci"), os.path.join(ROOT, "tests", "desktop80")]
import t1  # noqa: E402
import vicestick  # noqa: E402
from t1 import APP, DOWN, HOME, RETURN  # noqa: E402

_spec = importlib.util.spec_from_file_location("uci_h1", os.path.join(ROOT, "tests", "uci", "h1.py"))
_h1 = importlib.util.module_from_spec(_spec)            # (tests/desktop80 has an h1.py too)
_spec.loader.exec_module(_h1)
desktop, start = _h1.desktop, _h1.start
GDOS = os.environ.get("GEOS_GDOS_DNP", os.path.expanduser("~/geos-dev/u64-usb/ramapps.DNP"))
MADE = os.environ.get("GEOS_BASICAPP_DNP", os.path.join(ROOT, "private", "geoultra-apps-de.dnp"))
CLOCK, ENTER_DESKTOP, STOP = 0x8516, 0xC22C, 0x16


def main():
    if not os.path.exists(GDOS):
        print("skip: no %s (the user's own)" % GDOS)
        return
    root = vicestick.stick("basic128")
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    toml = os.path.join(home, "basic128.toml")       # (the image comes beside it)
    open(toml, "w").write('[dnp]\nout = "a.dnp"\nname = "Basic test"\nid = "BT"\ntracks = 8\nstrict = true\n\n'
                          '[sources]\ngdos = "%s"\n%s\n[[folder]]\npath = ""\nfiles = ["gdos:GeoBasic"%s]\n'
                          % ((GDOS, 'made = "%s"\n' % MADE, ', "made:Programmieren/geoBASIC/Samp Appl2"')
                             if os.path.exists(MADE) else (GDOS, "", "")))
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "mkappsdnp.py"), toml], cwd=home,
                   check=True, capture_output=True)
    open(os.path.join(home, "MOUNTS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[drives]\r\nA=/usb0/GEOULTRA128/a.dnp\r\n")
    open(os.path.join(home, "SETTINGS.INI"), "w", newline="").write(
        "[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n[desktop]\r\n")
    vicestick.use128()
    with start(root, 40) as v:
        d = t1.Tasks(v, 40)

        def word(at):
            return int.from_bytes(bytes(v.mem_get(at, at + 1, APP)), "little")

        def ticks():
            before = bytes(v.mem_get(CLOCK, CLOCK + 5, APP))
            d.on(4)
            return bytes(v.mem_get(CLOCK, CLOCK + 5, APP)) != before

        def stores():
            return bytes(v.mem_get(d.kernal["bmStore1"], d.kernal["bmStore1"] + 3, "ram00"))
        d.check("the desktop", desktop(d), True)
        d.check("BitmapLine's stores", stores().hex(), "910c910e")
        for key, n in ((HOME, 0.5), (RETURN, 4), (HOME, 0.5), (DOWN, 0.5), (RETURN, 8)):    # A, GeoBasic
            d.key(key, n)
        d.on(6)
        v.display(os.path.join(ROOT, "build", "uci", "basic128.png"))
        d.check("geoBASIC runs, the clock too", ticks(), True)
        d.check("it found BitmapUp's store", hex(word(0x0A55)), hex(d.kernal["bmStore1"]))
        d.check("and the key queue", hex(word(0x0A57)), hex(d.kernal["qTail"]))
        d.check("it changed the stores", stores().hex(), "240c910c")

        def dark():
            """How much of the screen is dark, in per cent (a pattern: 50)."""
            w, _, pix = v.screen_pixels()
            page = [pix[(35 + y) * w + 32 + x] for y in range(60, 190) for x in range(320)]
            return 100 * (len(page) - max(page.count(c) for c in set(page))) // len(page)
        d.click(120, 64)                                    # Create
        d.on(3)
        for line, wait in (("TEST", 12), ("10 GOTO 10", 1.5), ("RUN", 3)):
            for c in line:
                d.press(ord(c), s=0.3)
            d.press(RETURN, s=wait)
        d.check("its program runs (GEOS's pattern on the screen)", 40 <= dark() <= 60, True)
        d.press(STOP, s=4)
        v.display(os.path.join(ROOT, "build", "uci", "basic128.png"))
        d.check("the STOP key ends it (the editor's white page)", dark() < 10, True)
        v.regs_set({"PC": ENTER_DESKTOP})
        d.check("EnterDeskTop", desktop(d), True)
        d.check("the stores as built", stores().hex(), "910c910e")
        for key, n in ((HOME, 0.5), (DOWN, 0.5), (RETURN, 12)):     # geoBASIC again
            d.key(key, n)
        entry = word(0xC23C)
        d.click(120, 87)                                    # Open
        d.on(4)
        v.display(os.path.join(ROOT, "build", "uci", "basic128-open.png"))
        d.check("its Open box: a FindFTypes of its own in the table", word(0xC23C), 0x56EE)
        listed = bytes(v.mem_get(0x8300, 0x8300 + 33, APP))     # (17 bytes a name; the program made with it too)
        d.check("the box called it (kernal: module 153), the document listed", (
            d.kbyte("gfSmall"), b"TEST" in [listed[n:n + 17].split(b"\0")[0] for n in (0, 17)]), (1, True))
        d.click(240, 111)                                   # Cancel
        d.on(3)
        d.check("Cancel: the entry as before", word(0xC23C), entry)
        if not os.path.exists(MADE):
            print("skip: no %s (the user's own)" % MADE)
            sys.exit(0 if d.ok else 1)
        v.regs_set({"PC": ENTER_DESKTOP})
        d.check("EnterDeskTop again", desktop(d), True)

        def old():                                          # $E45C: GEOS 2.0's store
            return bytes(v.mem_get(0xE400, 0xE4FF, APP))
        before = old()
        for key, n in ((HOME, 0.5), (DOWN, 0.5), (DOWN, 0.5), (RETURN, 8)):     # Samp Appl2
            d.key(key, n)
        v.display(os.path.join(ROOT, "build", "uci", "basic128-made.png"))
        d.check("a program made with geoBASIC runs, the clock too (#158)", ticks(), True)
        d.check("it found the stores made for it", hex(word(0x0A55)), hex(d.kernal["BasicStores"]))
        d.click(100, 111)                                   # Quit
        d.check("its Quit: the desktop", desktop(d), True)
        d.check("the kernal where GEOS 2.0's stores are: as before", old() == before, True)
        sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
