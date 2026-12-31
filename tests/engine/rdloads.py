#!/usr/bin/env python3
"""File engine: what a listing costs at 1 MHz (issue #28, the desktop's
two panes taking seconds to appear).

FE_READDIR on a plain drive leaves the caller's directory header alone
(FE_TOUCH_DRIVE, enginedir.s): no OpenDisk on the way out, the folder's
header read only for a long name (enginelong.s). This test lists drive A
(the GEOS 2.0 disk) from the caller on drive B and counts the overlay
module loads (OvlLoad's store to ovCur: a real fetch from the REU) of a
READDIR call against those of FE_PWD, which like it ends in one module (the
harness's own share). Up to
2026-12-13 an entry cost 8 to 13 loads (OpenDisk's module among them);
now 4 (the dispatcher, the directory read, the names module, the read
again). The caller's drive, folder and header are checked after every
call by the harness, as in every engine test.
Usage: tests/engine/rdloads.py
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from feharness import *  # noqa: E402,F401,F403  (Engine, constants)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MAX_PER_ENTRY = 5


def labels():
    out = {}
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    e = Engine("rdloads", 6599)
    v, fe, check = e.v, e.fe, e.check
    k = labels()
    fetch = k["OvlLoad"] + 9                    # sta ovCur: a module fetched
    try:
        e.start()
        at = v.mem_get(fetch, fetch + 2)
        check("OvlLoad's fetch found (sta ovCur)", (at[0], at[1] | at[2] << 8), (0x8D, k["ovCur"]))
        cid = v.checkpoint(fetch, temporary=False)

        def loads(func, **kw):
            """func's result and the module fetches of its harness run."""
            n = 0
            orig = v.wait_event

            def counting(rtype, timeout=60):
                nonlocal n
                while True:
                    body = orig(rtype, timeout)
                    if struct.unpack_from("<I", body)[0] != cid:
                        return body             # (the harness's own end)
                    n += 1
                    v.resume()
            v.wait_event = counting
            try:
                r = fe(func, **kw)
            finally:
                v.wait_event = orig
            return r, n

        _, base = loads(FE_PWD, r0=NAMEBUF)
        (x, h, _), _ = loads(FE_OPENDIR, s0="/a")
        check("FE_OPENDIR /a", x, 0)
        per, entries = [], 0
        while True:
            (x, _, _), n = loads(FE_READDIR, y=h, r1=INFO, r2=NAMEBUF)
            if x:
                break
            entries += 1
            per.append(n - base)
        fe(FE_CLOSE, y=h)
        v.delete_checkpoint(cid)
        check("the listing ends with END_OF_DIR", x, END_OF_DIR)
        check("drive A lists its files", entries > 5, True)
        print("module fetches per entry:", per, "base", base, "last X", x)
        check("at most %d module fetches per entry (issue #28)" % MAX_PER_ENTRY,
              bool(per) and max(per) <= MAX_PER_ENTRY, True)
    finally:
        e.stop()
    sys.exit(0 if e.ok else 1)


if __name__ == "__main__":
    main()
