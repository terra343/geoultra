#!/usr/bin/env python3
"""Hibernation with a program in Wheels mode (docs/design/WHEELS.md), in x64sc
with an emulated Ultimate (vicestick.py): the program started from drive B,
"hibernate now" from the task list, a new VICE with an empty REU: the program is
there again, its memory as it was ($0400-$7FFF), and
geopublish: all of the entries, the gate module and its REU partition
            (tests/apps/wheels.py, ON) before and after;
postprint:  the version bytes, the gate module, and the legacy REU bank where
            PostPrint II keeps its modules.
Then a click on its Quit or Exit: the desktop, GEOS 2.0's bytes.
The disks are the user's own, as in tests/apps/wheels.py; skipped when missing.
Usage: tests/uci/wheelshib.py geopublish|postprint [folder for pictures]
"""
import io
import os
import shutil
import sys
import time
from contextlib import redirect_stdout

import vicestick

sys.path[:0] = [os.path.join(vicestick.ROOT, "tests", d) for d in ("engine", "apps")]
import feharness as fh  # noqa: E402
import vicemon  # noqa: E402
import wheels  # noqa: E402  (tests/apps)

PARTS = {"geopublish": (wheels.DISK, "GEOPUBLISH", (103, 111), 6796),      # disk, program, its way out, port
         "postprint": (wheels.POSTPRINT, "PP2", (235, 165), 6797)}
FE_SELECT, GET_FILE, SHORT = 21, 0xC208, 0x7F40
KEY_DOWN, CR = 17, 13
RAM = (0x0400, 0x7FFF)
VERSION = '''
if "MainLoop" in L:
    v.checkpoint(L["MainLoop"], temporary=True); v.resume(); v.wait_event(vicemon.RESP_CHECKPOINT, timeout=15)
check("the version bytes ($C00F, $904F)", (m(0xC00F)[0], m(0x904F)[0]), (0x41, 0x52))
check("the gate module in the slot", (m(L["ovCur"])[0], m(0x9D80)[0], m(0x9D83)[0]), (189, 0x4C, 0x4C))
'''


def main():
    part = sys.argv[1]
    disk, program, way_out, port = PARTS[part]
    if not os.path.exists(disk):
        print("skip: no %s (the user's own)" % disk)
        return 0
    root = vicestick.stick("wheelshib-" + part)
    home = os.path.join(root, "Usb0", "GEOULTRA")
    os.makedirs(home)
    shutil.copy(disk, os.path.join(home, "b.d81"))
    for name, text in (("MOUNTS.INI", "[drives]\r\nB=/usb0/GEOULTRA/b.d81\r\n"),
                       ("SETTINGS.INI", "[system]\r\nversion=" + vicestick.version() + "\r\n")):
        open(os.path.join(home, name), "w", newline="").write("[geoultra]\r\nformat=1\r\n" + text)
    fh.part81.basic_on = lambda *args: None     # (its folders on drive B: not used here)
    bad = []

    def engine():
        return fh.Engine("wheelshib-" + part, port, os.path.join(vicestick.BIN, "x64sc"), vicestick.options(root))

    def session(e):
        """What a test needs of a running VICE."""
        v = e.v
        ns = {"v": v, "time": time}
        exec(wheels.COMMON % vicestick.ROOT, ns)

        def on(seconds):
            v.resume()
            time.sleep(seconds)
            v.ping()

        def hook(title, text):
            out = io.StringIO()
            with redirect_stdout(out):
                exec(text, ns)
            for line in out.getvalue().splitlines():
                print(title + line)
                if line.startswith("FAIL"):
                    bad.append(line)

        def desktop():
            for _ in range(60):
                on(1)
                if int.from_bytes(ns["m"](0x849B, 2), "little") == tick:
                    return True
            return False

        def shot(name):
            if len(sys.argv) > 2:
                v.display(os.path.join(sys.argv[2], "wheelshib-%s-%s.png" % (part, name)))
        return ns, on, hook, desktop, shot

    def check(title, got, want):
        if got != want:
            bad.append(title)
        print("%s %s: %s" % ("pass" if got == want else "FAIL", title, got if got == want else "%s, expected %s" % (got, want)))

    def legacy(ns):
        """The program's legacy REU bank 0, where PostPrint keeps its modules: fetched to $0400-$7FFF, half
        of it at a time, and the program's memory put back."""
        v, bank = ns["v"], ns["m"](ns["L"]["legacyBase"])[0]
        keep, out = ns["m"](RAM[0], 0x7C00), b""
        for at in (0x0000, 0x7C00):
            ns["call"](sum(([0xA9, b, 0x8D, r, 0xDF] for r, b in enumerate((0x00, 0x04, at & 255, at >> 8, bank, 0x00, 0x7C, 0, 0), 2)),
                           [0x78, 0xA5, 0x01, 0x48, 0xA9, 0x35, 0x85, 0x01]) + [0xA9, 0xB1, 0x8D, 0x01, 0xDF, 0x68, 0x85, 0x01, 0x58])
            out += ns["m"](RAM[0], 0x7C00)
            v.mem_set(RAM[0], keep)
        return out
    tick = None
    for line in open(os.path.join(vicestick.ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        if p[2] == ".ClockTick":
            tick = int(p[1], 16)
    test = wheels.ON if part == "geopublish" else VERSION
    e = engine()
    try:
        e.start()
        ns, on, hook, desktop, shot = session(e)
        v = e.v
        cid = v.checkpoint(tick, temporary=False)       # from MainLoop (the desktop's clock)
        v.resume()
        v.wait_event(vicemon.RESP_CHECKPOINT)
        v.delete_checkpoint(cid)
        e.text(fh.PATH, "/b/" + program)
        code = [0x78, 0xA9, 0x30, 0x85, 0x01] + e.ldw(fh.PATH, 0x02) + e.ldw(SHORT, 0x04) + [0xA9, FE_SELECT]
        code += e.xcall(fh.FILE_ENGINE) + [0xA9, 0, 0x85, 0x02] + e.ldw(SHORT, 0x0E) + [0x4C, GET_FILE & 255, GET_FILE >> 8]
        v.mem_set(0x7E00, bytes(code))
        v.regs_set({"PC": 0x7E00})
        on(8)
        shot("before")
        hook("before: ", test)
        ram = bytes(v.mem_get(*RAM))
        place = legacy(ns)
        v.mem_set(ns["L"]["hibState"], b"\x80")         # (input: the session changed)
        hook("", wheels.POPUP)
        on(3)
        shot("popup")
        for k in (KEY_DOWN, KEY_DOWN, KEY_DOWN, CR):    # the program, new, close, hibernate now
            hook("", wheels.KEY % k)
            on(1)
        size = None
        for _ in range(40):
            on(1)
            files = {f: os.path.getsize(os.path.join(home, f)) for f in os.listdir(home) if f.startswith("HIB")}
            if files and files == size:
                break
            size = files
        check("HIBERNAT.BIN written", sorted(files), ["HIBERNAT.BIN"])
    finally:
        e.stop()
    e = engine()                                        # a new VICE, its REU empty
    try:
        v = e.v
        ns, on, hook, desktop, shot = session(e)
        for _ in range(60):
            on(1)
            if ns["m"](0xC00F)[0] == 0x41 and not os.path.exists(os.path.join(home, "HIBERNAT.BIN")):
                break
        on(4)
        shot("after")
        hook("after: ", test)
        now = bytes(v.mem_get(*RAM))
        check("its memory as it was: bytes that differ", [hex(RAM[0] + i) for i in range(len(ram)) if ram[i] != now[i]][:9], [])
        bank = legacy(ns)
        check("its legacy REU bank: bytes that differ, bytes in use", (sum(a != b for a, b in zip(bank, place)),
              sum(map(bool, bank)) > 1000 or part != "postprint"), (0, True))
        check("the file used", [f for f in os.listdir(home) if f.startswith("HIB")], [])
        v.mem_set(0x3A, bytes([way_out[0], 0, way_out[1]]))
        for data in (0x00, 0x80):
            v.mem_set(0x8505, bytes([data]))
            v.mem_set(0x39, bytes([v.mem_get(0x39, 0x39)[0] | 0x20]))
            on(0.5)
        check("its way out: the desktop", desktop(), True)
        on(2)
        hook("desktop: ", wheels.OFF)
        shot("desktop")
    finally:
        e.stop()
    print("wheelshib %s: %s" % (part, "FAILED" if bad else "all passed"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
