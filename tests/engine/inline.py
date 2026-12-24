#!/usr/bin/env python3
"""No "jsr OvlCall / .byte module, entry" in the middle of a routine: OvlCall
returns to the stub's caller, so what follows never runs, or a value on the
stack is taken for the return address (#87; the start without a time server
hung, 2026-12-24). Only a label or an rts may follow. No emulator needed.

Usage: tests/engine/inline.py
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    bad, calls = [], 0
    for path in sorted(glob.glob(ROOT + "/src/**/*.s", recursive=True) + glob.glob(ROOT + "/src/**/*.inc", recursive=True)):
        lines = [l.split(";")[0].rstrip() for l in open(path, encoding="utf-8", errors="replace")]
        code = [(n, l) for n, l in enumerate(lines, 1) if l.strip()]
        macro = False               # (a macro's text is no code; its uses are)
        for i, (n, l) in enumerate(code):
            if re.match(r"\s*\.(end)?mac(ro)?\b", l):
                macro = ".end" not in l
            if not macro and re.search(r"\bjsr\s+OvlCall\b|\bEXTCALL\b", l) and ".macro" not in l:
                calls += 1
                after = code[i + 2][1] if i + 2 < len(code) else ""
                if re.match(r"\s+(?!rts\b)[a-z]{3}\b", after):
                    bad.append("%s:%d" % (os.path.relpath(path, ROOT), n))
    ok = calls > 100 and not bad
    print("%s no overlay call written inline in a routine (%d calls): %s" % ("pass" if ok else "FAIL", calls, bad))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
