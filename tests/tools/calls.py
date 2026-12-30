#!/usr/bin/env python3
"""The calls and addresses that are to stay as they are from 1.0 on
(docs/reference/TECHNICAL_REFERENCE.md, "What will be fixed at 1.0") against
the code and the built kernals: a number that moved, an entry gone. The table
below is written out on purpose: do not make it from the code. After 1.0 only add to it.
Usage: tests/tools/calls.py (after make and the C128 build)
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FUNCTIONS = dict(VERSION=0, STAT=1, OPENDIR=2, READDIR=3, CLOSE=4, COPY=5, MOVE=6, DELETE=7,
                 MKDIR=8, RMDIR=9, RENAME=10, CD=11, PWD=12, OPEN=13, READ=14, WRITE=15, DF=16,
                 MOUNT=17, UMOUNT=18, GETLONG=19, SETLONG=20, SELECT=21, MOUNTINFO=23, MKIMG=24,
                 TURBO=25, HOME=26, UCI=30, TASK=32, SPOOL=33, PALETTE=40, RMHIDDEN=43)
ADDRESSES = dict(guSignature=0xC0E0, guVersion=0xC0E2, guExtTable=0xC0E4, guMouse2=0xC0E6)
OTHER = dict(FE_NOT_SUPPORTED=0x4E, FV_ULTIMATE=1, DK_IMAGE=0)
EXTENSIONS = 9                                  # entries of 5 bytes, +0 to +40
failed = 0


def check(name, got, want):
    global failed
    ok = got == want
    failed += not ok
    print("pass" if ok else "FAIL", name, "" if ok else f"{got!r}, expected {want!r}")


def read(*path):
    with open(os.path.join(ROOT, *path), encoding="utf-8") as f:
        return f.read()


def main():
    inc = {m[1]: int(m[2].replace("$", "0x"), 0) for m in
           re.finditer(r"^(\w+)\s*=\s*(\$?[0-9A-Fa-f]+)\s*(?:;.*)?$", read("src", "inc", "engine.inc"), re.M)}
    for name, number in FUNCTIONS.items():
        check(f"FE_{name} = {number}", inc.get("FE_" + name), number)
    for name, value in OTHER.items():
        check(f"{name} = {value}", inc.get(name), value)
    doc = read("docs", "reference", "TECHNICAL_REFERENCE.md")
    rows = {m[2]: int(m[1]) for m in re.finditer(r"^\| (\d+) \| `(FE_\w+)`", doc, re.M)}
    for name, number in FUNCTIONS.items():
        check(f"the reference has FE_{name} as {number}", rows.get("FE_" + name), number)
    for machine in ("64", "128"):
        labels = {m[2]: int(m[1], 16) for m in re.finditer(r"^al (?:C:)?([0-9A-Fa-f]+) \.(\S+)", read("build", f"kernal{machine}.lbl"), re.M)}
        for name, address in ADDRESSES.items():
            check(f"kernal{machine}: {name} at ${address:04X}", labels.get(name), address)
        segments = [(int(m[2], 16), int(m[3], 16)) for m in
                    re.finditer(r"^(\w+) +([0-9A-F]{6}) +([0-9A-F]{6}) +[0-9A-F]{6} ", read("build", f"kernal{machine}.map"), re.M)]
        table = labels.get("ExtTable")
        check(f"kernal{machine}: the extension table has a label", table is not None, True)
        if table:
            check(f"kernal{machine}: the table's {EXTENSIONS} entries lie in one segment",
                  any(a <= table and table + 5 * EXTENSIONS - 1 <= b for a, b in segments), True)
    print("calls:", "all passed" if not failed else f"{failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
