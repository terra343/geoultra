#!/usr/bin/env python3
"""ToBASIC on GeoUltra128, in 40 and 80 columns, in VICE (src/kernal/
tobasic.s, modules 128-130, and tobasic128.s, module 179): BASIC 7.0 started
on the screen GEOS was on, without a disk boot, with a program from a
GeoUltra drive. Drive A is a D81 made here: BIG, a BASIC program saved on a
C64 (load address $0801), of 200 blocks (PRINT "BIG OK", then a pattern);
ML, a few bytes at $2000 that store $5A at $1800. Cases, each in its own
VICE:
- no program, no command: BASIC's READY, nothing typed;
- no program, the command PRINT 6*7 with the program's zero page r0 low in
  memory: 42 on the screen;
- LOAD "BIG",8,1 (as the desktop gives it): at $1C01, its lines linked, RUN
  typed, the pattern in place;
- LOAD "ML",8,1:SYS8192: at $2000, run;
- r5 = ML's entry, r7 = $2000, the command SYS8192: the same;
- r5 = an entry named 128 RBOOT: refused with the dialog;
- BIG opened on the desktop, the question answered with YES: it runs; then
  the computer's reset, GeoUltra in the cartridge port: the desktop again.
Usage: tests/drives/tobasic128.py 40|80 [folder for pictures]
"""
import os
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
for part in ("tests/desktop80", "samples", "tools"):
    sys.path.insert(0, os.path.join(ROOT, part))
import w1  # noqa: E402
import shots128  # noqa: E402
from localcfg import C1541  # noqa: E402
import vicemon  # noqa: E402
from t1 import Tasks, start128  # noqa: E402
from w1 import APP, DOWN, RETURN, VAR  # noqa: E402

STUB, CMD, NAME = 0x4E00, 0x3000, 0x4F00        # (CMD below $4000: out of sight for module 179's last part)
SETDEVICE, OPENDISK, FINDFILE, TOBASIC = 0xC2B0, 0xC2A1, 0xC20B, 0xC241
DIR_ENTRY = 0x8400
BIG_END = 0x1C01 + 200 * 254 - 100


def big():
    """PRINT "BIG OK" at $0801 (its link as a C64 saved it), then a pattern
    up to BIG_END on the C128."""
    line = bytes([0x99]) + b' "BIG OK"' + b"\0"
    nxt = 0x0801 + 4 + len(line)
    prog = bytes([nxt & 0xFF, nxt >> 8, 10, 0]) + line + b"\0\0"
    pad = bytes(((a * 7) ^ 0x5A) & 0xFF for a in range(0x1C01 + len(prog), BIG_END))
    return b"\x01\x08" + prog + pad


ML = bytes([0xA9, 0x5A, 0x8D, 0x00, 0x18, 0x60])


def main():
    columns = int(sys.argv[1])
    out = sys.argv[2] if len(sys.argv) > 2 else None
    wide = columns == 80
    work = tempfile.mkdtemp()
    disk = os.path.join(work, "tb.d81")
    todo = ["-format", "tobasic,tb", "d81", disk]
    for name, data in (("big", big()), ("ml", b"\x00\x20" + ML)):
        with open(os.path.join(work, name), "wb") as f:
            f.write(data)
        todo += ["-write", os.path.join(work, name), name]
    subprocess.run([C1541, *todo], check=True, stdout=subprocess.DEVNULL)
    os.makedirs(os.path.join(ROOT, "build", "samples"), exist_ok=True)      # (shots128.reu's place)
    reu = shots128.reu(disk, 3)
    ok = True

    def text(v):
        """BASIC's screen as text (the 80-column one from the VDC's RAM)."""
        codes = bytes(v.mem_get(0, 1999, "vdc")) if wide else bytes(v.mem_get(0x0400, 0x07E7, VAR))
        plain = "".join(chr(c + 64) if 1 <= c <= 26 else chr(c) if 32 <= c < 64 else "." for c in (b & 0x7F for b in codes))
        return [plain[i:i + columns].rstrip() for i in range(0, len(plain) - columns + 1, columns)]

    def run(name, command, look, find=None, entry=None, r7=0x0803, wait=6):
        nonlocal ok
        with start128.system128(options=["-VDC64KB", "-reuimage", reu], columns=columns) as v:
            d = Tasks(v, columns)
            d.at_mainloop()

            def jsr(a):
                return [0x20, a & 0xFF, a >> 8]

            def word(zp, value):
                return [0xA9, value & 0xFF, 0x85, zp, 0xA9, value >> 8, 0x85, zp + 1]
            code = [0xA9, 8] + jsr(SETDEVICE) + jsr(OPENDISK)
            r5 = 0
            if find:
                v.mem_set(NAME, find + b"\0", APP)
                code += word(0x0E, NAME) + jsr(FINDFILE)
                r5 = DIR_ENTRY
            if entry:
                v.mem_set(NAME, bytes(entry), APP)
                r5 = NAME
            v.mem_set(CMD, command + b"\0", APP)
            code += word(0x02, CMD) + word(0x0C, r5) + word(0x10, r7) + jsr(TOBASIC)
            v.mem_set(STUB, bytes(code), APP)
            v.regs_set({"PC": STUB})
            d.on(wait)
            if out:
                w1.screen128.save_png(v.screen_pixels(vdc=wide),
                                      os.path.join(out, "tb-%d-%s.png" % (columns, name.split(":")[0].replace(" ", "_"))), wide)
            good = look(v, d)
            ok = ok and good is True
            print("%s %d %s%s" % ("pass" if good is True else "FAIL", columns, name, "" if good is True else ": %r" % (good,)))

    def shows(*wanted):
        def look(v, _d):
            lines = [line for line in text(v) if line]
            return True if all(any(line == w for line in lines) for w in wanted) else lines
        return look

    def placed(v, d):
        end = v.mem_get(0x1210, 0x1211, VAR)
        want = bytes(((a * 7) ^ 0x5A) & 0xFF for a in range(0x9000, BIG_END))
        state = (shows("RUN", "BIG OK")(v, d) is True, end[0] | end[1] << 8 == BIG_END,
                 bytes(v.mem_get(0x9000, BIG_END - 1, VAR)) == want)
        return True if state == (True, True, True) else (state, text(v)[:12])

    def ran(v, _d):
        got = bytes(v.mem_get(0x2000, 0x2005, VAR)), v.mem_get(0x1800, 0x1800, VAR)[0]
        return True if got == (ML, 0x5A) else (got, text(v)[:12])

    def refused(v, _d):
        return True if v.mem_get(0x1210, 0x1211, VAR) and v.mem_get(0x3F, 0x3F, VAR)[0] & 0x80 == (0x80 if wide else 0) \
            and v.mem_get(0x8100, 0x8100, APP)[0] == 0x81 else bytes(v.mem_get(0x8100, 0x8110, APP)).hex()

    def desk():
        """Opened on the desktop; then a reset."""
        nonlocal ok
        with start128.system128(options=["-VDC64KB", "-reuimage", reu], columns=columns, rom=True) as v:
            d = Tasks(v, columns)
            time.sleep(6)                               # (the start itself, through the ROM)
            d.picture()
            for _ in range(5):                          # drive A's list (not before the start is over)
                if d.byte("count") == 3:
                    break
                d.key(RETURN, 3)
                d.picture()
            d.key(DOWN)                                 # BIG
            d.key(RETURN, 3)
            if out:
                w1.screen128.save_png(v.screen_pixels(vdc=wide), os.path.join(out, "tb-%d-ask.png" % columns), wide)
            d.click(95 * columns // 40, 110)            # Yes
            d.on(9)
            if out:
                w1.screen128.save_png(v.screen_pixels(vdc=wide), os.path.join(out, "tb-%d-desk.png" % columns), wide)
            good = placed(v, d)
            print("%s %d desktop: BIG opened, YES: %s" % ("pass" if good is True else "FAIL", columns, good), flush=True)
            v.request(vicemon.CMD_RESET, b"\x00")
            d.on(12)
            d.at_mainloop()
            d.picture()
            again = d.ok and d.byte("count") > 0
            print("%s %d desktop: after a reset GeoUltra again" % ("pass" if again else "FAIL", columns), flush=True)
            if out:
                w1.screen128.save_png(v.screen_pixels(vdc=wide), os.path.join(out, "tb-%d-again.png" % columns), wide)
            ok = ok and good is True and again

    try:
        desk()
        run("nothing: BASIC's start", b"", shows("READY."))
        run("command: PRINT 6*7", b"PRINT 6*7", shows("PRINT 6*7", " 42"))
        run("big: a BASIC program saved on a C64", b'LOAD "BIG",8,1', placed, wait=9)
        run("ml: LOAD with SYS", b'LOAD "ML",8,1:SYS8192', ran)
        run("entry: r5, r7 = $2000", b"SYS8192", ran, find=b"ML", r7=0x2000)
        run("rboot: refused", b"RUN", refused, entry=[0x82, 1, 0] + list(b"128 RBOOT".ljust(16, b"\xA0")) + [0] * 11)
    finally:
        os.remove(reu)
        shutil.rmtree(work)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
