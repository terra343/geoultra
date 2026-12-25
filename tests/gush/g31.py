#!/usr/bin/env python3
"""gush in VICE: ls -t, -n and -o (by type and date; src/gush/ls.s) and cp -u
and mv -u (only what is newer; src/gush/newer.s; #84). The dates are those of
GEOS files made for the test: 1989, 2024 and 2026, and a plain file without
one. ls: each type, a type and a date together, with -l, files named, a wrong
type, wrong dates, an option without its word. cp -u: older, as old, newer,
not there, into a folder, no date, a folder with -r, a missing file; mv -u.
Usage: tests/gush/g31.py
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cvtfile  # noqa: E402
from gushvice import Gush, OUT, ROOT  # noqa: E402

WORDS = "gush: ls: wrong words (see help)"


def main():
    work = os.path.join(OUT, "g31")
    os.makedirs(work, exist_ok=True)

    def doc(name, year, gtype=cvtfile.APPL_DATA, month=6, day=15):
        return cvtfile.make(os.path.join(work, name.lower() + ".cvt"), name, b"made in %d\r" % year, gtype=gtype,
                            cls="Test Doc", date=(year % 100, month, day, 12, 0))
    open(os.path.join(work, "plain"), "wb").write(b"plain text\r")
    dnp = os.path.join(work, "c.dnp")
    if os.path.exists(dnp):
        os.remove(dnp)
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "geosdisk.py"), "new", dnp, "--name=g31",
                    "--tracks=4"], check=True, capture_output=True)
    os.environ["APPRUN_DRIVE_C"] = dnp
    g = Gush("g31", 6894, [os.path.join(ROOT, "build", "gush", "docpeek.cvt"), os.path.join(work, "plain") + ",s",
                           doc("D1989", 1989), doc("D2024", 2024), doc("D2026", 2026),
                           doc("F2024", 2024, cvtfile.FONT)],
             patch=lambda image: cvtfile.trim(image, dict.fromkeys(("D1989", "D2024", "D2026"), 13)))
    check, answer = g.check, g.answer

    def names(line):
        return sorted(" ".join(answer(line)).split())
    try:
        g.start()
        g.run("cd /b")
        g.run("mkdir -t 3 SUB", settle=3)
        docs = ["D1989", "D2024", "D2026"]
        check("ls -t doc", names("ls -t doc"), docs)
        check("ls -t font", names("ls -t font"), ["F2024"])
        check("ls -t app", names("ls -t app"), ["DocPeek", "gush"])
        check("ls -t geos", names("ls -t geos"), docs + ["DocPeek", "F2024", "gush"])
        plain = names("ls -t seq")
        check("ls -t seq", [n.lower() for n in plain], ["plain"])
        check("ls -t prg", names("ls -t prg"), [])
        check("ls -t folder", names("ls -t folder"), ["SUB"])
        check("ls -t file: no folder", "SUB" in names("ls -t file"), False)
        check("ls -t doc -n 2024-06-15: that day too", names("ls -t doc -n 2024-06-15"), docs[1:])
        check("ls -t doc -n 2024-06-16", names("ls -t doc -n 2024-06-16"), docs[2:])
        check("ls -t doc -o 2024-06-15: not that day", names("ls -t doc -o 2024-06-15"), docs[:1])
        check("from 1989 to 2025", names("ls -t doc -n 1989-06-15 -o 2025-01-01"), docs[:2])
        check("a file without a date: neither", [n for n in names("ls -o 2079-12-31") if n in plain], [])
        rows = answer("ls -lt doc -o 1990-01-01")
        check("ls -lt: one long line", [len(rows), rows[0].split()[-1]], [1, "D1989"])
        check("files named", names("ls -t doc D2024 F2024"), ["D2024"])
        for bad in ("-t", "-t nothing", "-t apps", "-n 2024", "-n 2024-13-01", "-n 2024-00-10", "-n 2024-01-32",
                    "-n 2124-01-01", "-n 1979-01-01", "-n 2024-01-011", "-n 24-01-01", "-o x"):
            check("ls " + bad, answer("ls " + bad), [WORDS])
        check("ls -t missing file", answer("ls -t doc NOPE"), ["gush: ls: NOPE: no such file or folder"])
        check("ls -t into a file", answer("ls -t font > L; cat L"), ["F2024"])

        # cp -u
        check("cp -u, older: nothing", answer("cp -u D1989 D2024; echo $?; cat D2024"), ["0", "made in 2024"])
        check("cp -u, not there", answer("cp -u D1989 NEW; cat NEW"), ["made in 1989"])
        check("cp -u, as old: no question", answer("cp -u D1989 NEW; echo $?"), ["0"])
        check("cp -uf, newer", answer("cp -uf D2026 NEW; cat NEW"), ["made in 2026"])
        check("cp -u into a folder", answer("cp -u D2024 SUB; cat SUB/D2024"), ["made in 2024"])
        check("again: no question", answer("cp -u D2024 SUB; echo $?"), ["0"])
        check("older onto its name in it", answer("cp -u D1989 SUB/D2024; cat SUB/D2024"), ["made in 2024"])
        check("cp -uf, no date: copied", answer("cp -uf %s SUB; cp -uf %s SUB; echo $?" % (plain[0], plain[0])), ["0"])
        check("cp -u a missing file", answer("cp -u NOPE SUB; echo $?"),
              ["gush: cp: NOPE: no such file or folder", "1"])
        check("several, two newer or not there", sorted(answer("cp -uf D1989 D2024 D2026 SUB; ls -t doc SUB | cat")),
              sorted(["       2 files"] + "D1989 D2024 D2026".split()))     # (the last count)
        check("mv -u, older: stays", answer("mv -u D1989 D2024; cat D1989 D2024"), ["made in 1989", "made in 2024"])
        check("mv -uf, newer: moved", answer("mv -uf NEW D1989; cat D1989; ls NEW"),
              ["made in 2026", "gush: ls: NEW: no such file or folder"])
        # a folder, onto drive C (native)
        check("cp -ru a new folder", sorted(answer("cp -ru SUB /c; ls /c/SUB | cat"), key=str.lower),
              sorted(["       4 files"] + answer("ls SUB | cat"), key=str.lower))
        g.run("cp -f D2024 /c/SUB/D1989; cp -f D2024 /c/SUB/D2026", settle=3)    # (one newer, one older)
        check("cp -ruf again: only the newer one", answer("cp -ruf SUB /c; echo $?; cat /c/SUB/D1989 /c/SUB/D2026"),
              ["       2 files", "0", "made in 2024", "made in 2026"])
        g.png("g31")
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
