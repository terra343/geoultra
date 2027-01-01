#!/usr/bin/env python3
"""The desktop on drive E with all four drives A-D in use: a place is
borrowed (sysenter.s module 119; until 2027-01-01 a click did nothing).
Drive D, the one borrowed, is a native drive with its BAM in the working
copy. drivee.py 64|80 (programs.py's emulated Ultimate)."""
import os
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import programs  # noqa: E402

FE_MKDIR = 8


def main():
    which = sys.argv[1]
    t, plain, homes = which + ": ", programs.stick, []

    def stick(machine, part):
        root = plain(machine, part + "-e")
        home = os.path.join(root, "Usb0", "GEOULTRA" + "128" * (machine != "64"))
        shutil.copy(os.path.join(programs.ROOT, "build", "NETWORK.DNP"), os.path.join(home, "D.dnp"))
        ini = os.path.join(home, "MOUNTS.INI")
        text = open(ini, newline="").read().replace("D.d64", "D.dnp")
        open(ini, "w", newline="").write(text)
        homes.append(home)
        return root
    programs.stick = stick
    with programs.machine(which, "") as d:
        def mem(name, n=1):
            return d.get(d.lbl[name], d.lbl[name] + n - 1)

        def path():
            return mem("path", 64).split(b"\0")[0].decode("latin1")

        def go(letter):
            for _ in range(20):                         # (until the sidebar is there)
                n = mem("sideCount")[0]
                if n and ord(letter) in mem("sideLetters", n):
                    break
                d.on(1)
            codes = mem("sideLetters", n)
            d.click(30, mem("sideTops", 16)[codes.index(ord(letter))] + 3)
            d.on(4)
            return path(), mem("count")[0], mem("freeVal", 2)

        def drives():
            return d.get(programs.DRIVE_TYPES, programs.DRIVE_TYPES + 3), d.get(programs.RAM_BASE, programs.RAM_BASE + 3)

        before = drives()
        d.check(t + "all four drives in use, D a native one", (0 not in before[0], before[0][3] & 15), (True, 4))
        on_d = go("d")
        on_e = go("e")
        d.check(t + "a click on drive E: its files", (on_e[0], on_e[1] > 10), ("/e", True))
        d.shot("drivee-" + which)
        d.check(t + "the drives as before", drives(), before)
        d.check(t + "drive D again: as before", go("d"), on_d)
        d.check(t + "E again, by way of D: the same", go("e"), on_e)
        if which == "64":
            d.check(t + "a folder made on D, from E", d.engine(FE_MKDIR, "/d/new", 0), 0)
            d.check(t + "a folder on E: refused", d.engine(FE_MKDIR, "/e/new", 0) != 0, True)
            d.check(t + "E after that", go("e"), on_e)
            now = go("d")
            d.check(t + "D: one entry more", (now[1] - on_d[1]), 1)
            d.on(6)                                     # (written back to the stick before the end's comparison)
        d.check(t + "the drives as before, at the end", drives(), before)
    sys.exit(not d.ok)


if __name__ == "__main__":
    main()
