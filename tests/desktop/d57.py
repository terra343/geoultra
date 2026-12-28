#!/usr/bin/env python3
"""GeoUltra's desktop in VICE: two programs that hung at their start
(the user's hand tests on the U64, 2026-12-12).

geoBASIC 1.0 (issue #50) follows BitmapUp's jump-table entry and looks in
the kernal for "jsr" / "inc r1H" and then for "sta (r5),y" ($91 $0C) to
patch BitmapUp; GeoUltra's line routine had no such bytes and the search
looped for ever with the interrupt off. Checked: geoBASIC runs (the
clock ticks), it found the bytes (its patch address, $0A55, is
BitmapLine's first store, graphics.s bmStore1), and after EnterDeskTop
the kernal has put both stores back (JtRamOp). It finds the key queue
through GetNextChar's entry (info.s NextCharGate, #146); before, it wrote
its 18 zeros elsewhere and the STOP key did nothing.

A program made with geoBASIC (#158, Samp Appl2 of 1988; GEOS_BASICAPP_DNP,
skipped when missing) holds the address of GEOS 2.0's store, $E45C, and
damaged the kernal there when it quit. Checked: it searches (docfold.s
BasicApp) and finds BitmapLine's first store; its Quit leaves the kernal as it was.

The German geoSpell (issue #51) draws its start screen with
RECTANGLETO x = $3F01 (319 with its bytes swapped); GEOS 2.0 draws 33
cards, GeoUltra drew 223 and overwrote the kernal past the screen.
Checked: geoSpell runs (the clock ticks), memory past the screen
($BF40-$C0FF), the jump table and GetScanLine's tables are as before.

Drive A is an empty D64; drive B a DNP with the GEOS 2.0 oracle's
GEOBOOT in the root, GeoBasic in /b/Programming (from the GDOS64 set,
GEOS_GDOS_DNP, default ~/geos-dev/u64-usb/ramapps.DNP) and the German
GEOSPELL and GeoDictionary in /b/Schreiben (German GEOS 64 2.0 disk 3A,
GEOS_DE_DIR, default ~/geos-dev/german); the user's own disks, never
committed. Usage: tests/desktop/d57.py
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg  # noqa: E402
C1541 = localcfg.C1541
GDOS = os.environ.get("GEOS_GDOS_DNP", os.path.expanduser("~/geos-dev/u64-usb/ramapps.DNP"))
DE = os.environ.get("GEOS_DE_DIR", os.path.expanduser("~/geos-dev/german"))
D3A = os.path.join(DE, "GEOS64_V2.0_M&T_DE_uninstalliert", "GEOS64_V2.0_D3A.D64")
MADE = os.environ.get("GEOS_BASICAPP_DNP", os.path.join(ROOT, "private", "geoultra-apps-de.dnp"))
KEY_DOWN, KEY_HOME, CR = 17, 18, 13
CLOCK = 0x8516                                  # year .. seconds (8516-851B)
ENTER_DESKTOP = 0xC22C


def main():
    import harness
    harness.use_disk_set("d81")
    out = os.path.join(ROOT, "build", "harness", "gush")
    os.makedirs(out, exist_ok=True)
    empty = os.path.join(out, "d57-empty.d64")
    if os.path.exists(empty):
        os.remove(empty)
    subprocess.run([C1541, "-format", "empty,em", "d64", empty], check=True, capture_output=True)
    os.environ["APPRUN_DRIVE_A"] = empty
    toml = os.path.join(out, "d57.toml")
    open(toml, "w").write('[dnp]\nout = "d57-apps.dnp"\nname = "Hangs test"\nid = "HT"\n'
                          'tracks = 8\nstrict = true\n\n[sources]\ng = "%s"\ngdos = "%s"\nde = "%s"\n%s\n'
                          '[[folder]]\npath = ""\nfiles = ["g:GEOBOOT"]\n\n'
                          '[[folder]]\npath = "Programming"\nfiles = ["gdos:GeoBasic"%s]\n\n'
                          '[[folder]]\npath = "Schreiben"\nfiles = ["de:GEOSPELL", "de:GeoDictionary"]\n'
                          % ((harness.ORACLE_DISK, GDOS, D3A) + (
                              ('made = "%s"\n' % MADE, ', "made:Programmieren/geoBASIC/Samp Appl2"')
                              if os.path.exists(MADE) else ("", ""))))
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "mkappsdnp.py"), toml], cwd=out,
                   check=True, capture_output=True)
    from gushvice import Gush
    k, kl = {}, {}
    for lbl, d in (("desktop/desktop.lbl", k), (os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl", kl)):
        for line in open(os.path.join(ROOT, "build", lbl)):
            p = line.split()
            d.setdefault(p[2].lstrip("."), int(p[1], 16))
    g = Gush("desktop-d57", 6657, disk=os.path.join(out, "d57-apps.dnp"))
    check = g.check
    v = g.v

    def path():
        return bytes(v.mem_get(k["path"], k["path"] + 31)).split(b"\0")[0]

    def into(steps, want):
        g.keys([KEY_HOME] + [KEY_DOWN] * steps + [CR], settle=1)
        time.sleep(4)
        v.ping()
        check(want.decode(), path(), want)

    def run(seconds):
        """Let it run; True when the clock moved meanwhile (the interrupt on)."""
        v.ping()
        before = bytes(v.mem_get(CLOCK, CLOCK + 5))
        v.resume()
        time.sleep(seconds)
        v.ping()
        return bytes(v.mem_get(CLOCK, CLOCK + 5)) != before

    def kernal():
        return (bytes(v.mem_get(0xBF40, 0xC0FF)), bytes(v.mem_get(0xC100, 0xC2D6)),
                bytes(v.mem_get(kl["rowLo"], kl["rowLo"] + 51)))
    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        into(1, b"/b")                                      # "/": a, b
        into(1, b"/b/Programming")                          # "..", Programming, Schreiben
        g.keys([KEY_HOME, KEY_DOWN, CR], settle=1)          # "..", GeoBasic
        check("geoBASIC runs, the interrupt on (#50)", run(30) and run(5), True)
        pc = v.regs_get()["PC"]
        check("not in its search loop", 0x5000 <= pc < 0x5100, False)
        at = v.mem_get(0x0A55, 0x0A56)
        check("it found BitmapUp's store (its patch address)", at[0] | at[1] << 8, kl["bmStore1"])
        at = v.mem_get(0x0A57, 0x0A58)
        check("and the key queue, which it empties and watches (GetNextChar, #146)", at[0] | at[1] << 8, kl["qTail"])
        g.png("desktop-d57-basic")
        v.regs_set({"PC": ENTER_DESKTOP})
        run(10)
        st = v.mem_get(kl["bmStore1"], kl["bmStore1"] + 3)
        check("EnterDeskTop: both stores put back (sta (r5),y / sta (r6),y)", bytes(st), b"\x91\x0c\x91\x0e")
        if os.path.exists(MADE):
            old = bytes(v.mem_get(0xE400, 0xE4FF))          # ($E45C: GEOS 2.0's store)
            g.keys([KEY_HOME, KEY_DOWN, KEY_DOWN, CR], settle=1)    # "..", GeoBasic, Samp Appl2
            check("a program made with geoBASIC runs (#158)", run(15) and run(5), True)
            at = v.mem_get(0x0A55, 0x0A56)
            check("it searched and found BitmapUp's store", at[0] | at[1] << 8, kl["bmStore1"])
            g.png("desktop-d57-made")
            g.click(100, 111)                               # its Quit
            run(10)
            check("its Quit: the desktop", path(), b"/b/Programming")
            check("the kernal at GEOS 2.0's store as before", bytes(v.mem_get(0xE400, 0xE4FF)) == old, True)
        else:
            print("skip: no %s (the user's own)" % MADE)
        g.keys([KEY_HOME, CR], settle=1)                    # ".."
        time.sleep(4)
        v.ping()
        check("/b", path(), b"/b")
        into(2, b"/b/Schreiben")
        before = kernal()
        g.keys([KEY_HOME, KEY_DOWN, KEY_DOWN, CR], settle=1)    # "..", GeoDictionary, GEOSPELL
        check("the German geoSpell runs, the interrupt on (#51)", run(25) and run(5), True)
        after = kernal()
        check("memory past the screen untouched", after[0] == before[0], True)
        check("jump table untouched", after[1] == before[1], True)
        check("GetScanLine's tables untouched", after[2] == before[2], True)
        g.png("desktop-d57-spell")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
