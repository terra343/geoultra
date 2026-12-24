#!/usr/bin/env python3
"""GeoUltra's desktop in VICE (issue #47; the user's hand test on the U64,
2026-12-11: Utilities/Y2K Gazette12-26/Calendar_ReadMe gave geoWrite's
"Error 1:05 opening file"): a document in another folder than its
program, on the same drive, opens. Drive A is an empty D64 (no other
geoWrite to choose); drive B a DNP with geoWrite 2.1 in /b/Writing (from
the user's GEOS64.D81, GEOS_ORACLE81; never committed; its GEOBOOT in
the root, so the serial number is the one geoWrite was installed with) and its "ReadMe
1581" two folders down in /b/Docs/Sub. The desktop goes to /b/Docs/Sub,
the cursor to the document, RETURN: geoWrite runs (its first record at
$0400) with the document's first page (the title as tests/desktop/
d3doc.py's screen); the kernal noted B as the drive whose program came
from another folder (docfold.s appDrv = 9) and B's current folder is the
document's again. geoWrite reads its own records by name from the
document's folder: they are found in its own folder (rootmerge.s Up).
Then EnterDeskTop (as when geoWrite quits): appDrv 0 again.
With "root": the same document in /b itself (the user's retest of
2026-12-23: geoWrite's "Error I:02, swapping geoWrite").
Usage: tests/desktop/d56.py [root]
"""
import os
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
sys.path.insert(0, os.path.join(ROOT, "tools", "dev", "harness"))
sys.path.insert(0, os.path.join(ROOT, "tests", "desktop"))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg  # noqa: E402
C1541 = localcfg.C1541
DOC = "ReadMe 1581"
KEY_DOWN, KEY_HOME, CR = 17, 18, 13


def main():
    import harness
    harness.use_disk_set("d81")
    out = os.path.join(ROOT, "build", "harness", "gush")
    os.makedirs(out, exist_ok=True)
    empty = os.path.join(out, "d56%s-empty.d64" % ("r" * ("root" in sys.argv)))
    if os.path.exists(empty):
        os.remove(empty)
    subprocess.run([C1541, "-format", "empty,em", "d64", empty], check=True, capture_output=True)
    os.environ["APPRUN_DRIVE_A"] = empty
    toml = os.path.join(out, "d56%s.toml" % ("r" * ("root" in sys.argv)))
    open(toml, "w").write('[dnp]\nout = "d56%s-apps.dnp"\nname = "Folders test"\nid = "FT"\n'
                          'tracks = 8\nstrict = true\n\n[sources]\ng = "%s"\n\n'
                          '[[folder]]\npath = ""\nfiles = ["g:GEOBOOT", "g:%s"]\n\n'
                          '[[folder]]\npath = "Writing"\nfiles = ["g:GEOWRITE"]\n\n'
                          '[[folder]]\npath = "Docs"\nfiles = []\n\n'
                          '[[folder]]\npath = "Docs/Sub"\nfiles = ["g:%s"]\n' % ("r" * ("root" in sys.argv), harness.ORACLE_DISK, DOC, DOC))
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "mkappsdnp.py"), toml], cwd=out,
                   check=True, capture_output=True)
    from d3doc import entries
    _, gw = entries(harness.ORACLE_DISK)
    from gushvice import Gush
    k, kl = {}, {}
    for lbl, d in (("desktop/desktop.lbl", k), (os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl", kl)):
        for line in open(os.path.join(ROOT, "build", lbl)):
            p = line.split()
            d.setdefault(p[2].lstrip("."), int(p[1], 16))
    root = "root" in sys.argv[1:]
    g = Gush("desktop-d56" + "r" * root, 6656 + 40 * root, disk=os.path.join(out, "d56%s-apps.dnp" % ("r" * root)))
    check = g.check
    v = g.v

    def path():
        return bytes(v.mem_get(k["path"], k["path"] + 15)).split(b"\0")[0]

    def into(steps, want):
        g.keys([KEY_HOME] + [KEY_DOWN] * steps + [CR], settle=1)
        time.sleep(4)
        v.ping()
        check(want.decode(), path(), want)
    try:
        check("the desktop started", g.runsys("GeoUltra Desktop", wait=6), None)
        into(1, b"/b")                                      # "/": a, b
        if root:                                # "..", Docs, Writing, GEOBOOT, the document
            g.keys([KEY_HOME] + [KEY_DOWN] * 4 + [CR], settle=1)
        else:
            into(1, b"/b/Docs")                             # "..", Docs, Writing
            into(1, b"/b/Docs/Sub")                         # "..", Sub
            g.keys([KEY_HOME, KEY_DOWN, CR], settle=1)      # "..", the document
        g.until(lambda: bytes(v.mem_get(0x0400, 0x040F)), gw[:16])
        check("the document's text", g.text_drawn(), True)
        check("geoWrite from /b/Writing runs", bytes(v.mem_get(0x0400, 0x040F)), gw[:16])
        check("B noted: its program came from another folder (appDrv)",
              v.mem_get(kl["appDrv"], kl["appDrv"])[0], 9)
        ft = kl["folderT"]
        check("B's current folder is the document's (not the root)",
              bytes(v.mem_get(ft + 1, ft + 1)) + bytes(v.mem_get(kl["folderS"] + 1, kl["folderS"] + 1))
              != b"\x01\x01", not root)
        g.png("desktop-d56" + "r" * root)
        ref = os.path.join(out, "desktop-d3doc.png")
        if os.path.exists(ref):
            from PIL import Image
            a = Image.open(os.path.join(out, "desktop-d56%s.png" % ("r" * root))).convert("RGB")
            b = Image.open(ref).convert("RGB")
            line = a.crop((0, 74, a.width, 94))            # (as d30: the title
            same = (a.crop((0, 0, a.width, 14)).tobytes()   # bar as opened from
                    == b.crop((0, 0, a.width, 14)).tobytes()  # drive A, text on
                    and len(set(line.getdata())) > 1)       # the first line)
            check("the document's first page, not an error", same, True)
        v.regs_set({"PC": 0xC22C})                          # EnterDeskTop
        v.resume()
        time.sleep(10)
        v.ping()
        check("EnterDeskTop: appDrv 0 again", v.mem_get(kl["appDrv"], kl["appDrv"])[0], 0)
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
