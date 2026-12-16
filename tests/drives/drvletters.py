#!/usr/bin/env python3
"""Drive letters for programs that do not ask for them (issue #62, stage 5;
y2k.s module 163, drvlist.s module 87).

Berkeley's geoWrite 2.1 and geoPaint 2.0 from the user's GEOS 2.0 disk
(GEOS_ORACLE81, GEOS64.D81; skipped when missing) and the
German geoWrite (installed under serial 4755: GEOS_DE_WRITE_DISK,
the user's German D1B disk; skipped when missing), each started with apprun.py, drive C a test disk with a geoWrite
document made here. Checks: the drive switch found and changed (drvTog,
drvAnswer = the program's own Drive answer: geoWrite 21, geoPaint $FF),
the letters in its Open box (gfDrvOn 1), a click on C: the box again on
drive C with drive C's disk name, and in geoWrite the document opened
from C; the Drive button steps B, C, A, B (D has no image). Screens:
build/harness/drvletters-*.png.
Usage: tests/drives/drvletters.py
"""
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg  # noqa: E402

OUT = os.path.join(ROOT, "build", "harness")
ORACLE = localcfg.disk("GEOS_ORACLE81", "GEOS64.D81")
GERMAN = localcfg.disk("GEOS_DE_WRITE_DISK", "d1b-installiert-4755.d64")
PORT = "6533"
STATE = os.path.join(OUT, "drvletters-state.json")
HOOK = os.path.join(OUT, "drvletters-hook.py")
DOC = "Drive C note"
DRIVE_C_NAME = "drivec"

# The hook (apprun's h:FILE, run with v): kernal state appended to STATE.
HOOK_TEXT = '''
import json
lbl = {}
for line in open(%r):
    p = line.split()
    lbl[p[2].lstrip(".")] = int(p[1], 16)
g = lambda n, k=1: bytes(v.mem_get(lbl[n], lbl[n] + k - 1))
name = bytes(v.mem_get(0x4162, 0x4171)).split(b"\\0")[0].decode("latin1")
entry = bytes(v.mem_get(0x8403, 0x8412)).split(b"\\xa0")[0].decode("latin1")
rec = {"answer": g("drvAnswer")[0], "tog": int.from_bytes(g("drvTog", 2), "little"),
       "on": g("gfDrvOn")[0], "drive": v.mem_get(0x8489, 0x8489)[0], "gwname": name,
       "entry": entry}
old = json.load(open(%r)) if __import__("os").path.exists(%r) else []
json.dump(old + [rec], open(%r, "w"))
''' % (os.path.join(ROOT, "build", "kernal64.lbl"), STATE, STATE, STATE)

ok = True


def check(title, got, want):
    global ok
    good = got == want
    ok = ok and good
    print("%s %s: %r%s" % ("pass" if good else "FAIL", title, got, "" if good else ", wanted %r" % (want,)),
          flush=True)


def disk(path, name, disk_id, cvts):
    if os.path.exists(path):
        os.remove(path)
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "geosdisk.py"), "new", path,
                    "--name=" + name, "--id=" + disk_id], check=True, capture_output=True)
    if cvts:
        subprocess.run([sys.executable, os.path.join(ROOT, "tools", "geosdisk.py"), "add", path] + cvts,
                       check=True, capture_output=True)


def run(apps, name, events, shot, serial=None):
    """apprun.py NAME with drive B = APPS and drive C = the test disk;
    returns the hook's records (one per h: event)."""
    if os.path.exists(STATE):
        os.remove(STATE)
    env = dict(os.environ, GEOS_APPS_DISK=apps, APPRUN_DRIVE_C=os.path.join(OUT, "drvletters-c.d64"),
               APPRUN_PORT=PORT)
    cmd = [sys.executable, os.path.join(ROOT, "tools", "dev", "harness", "apprun.py"), "--wait", "14",
           "--out", os.path.join(OUT, "drvletters-%s.png" % shot)]
    if serial:
        cmd += ["--serial", serial]
    subprocess.run(cmd + [name] + [e.replace("HOOK", "h:" + HOOK) for e in events], env=env,
                   capture_output=True, timeout=900)
    return json.load(open(STATE)) if os.path.exists(STATE) else []


def main():
    if not os.path.exists(ORACLE):
        print("skip: no %s (the user's own GEOS 2.0 disk)" % ORACLE)
        sys.exit(0)
    os.makedirs(OUT, exist_ok=True)
    open(HOOK, "w").write(HOOK_TEXT)
    md = os.path.join(OUT, "drvletters.md")
    open(md, "w").write("# Drive C\n\nThis document lives on drive C.\n")
    cvt_dir = os.path.join(OUT, "drvletters-doc")
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "gwtool.py"), "frommd", md, cvt_dir, DOC],
                   check=True, capture_output=True)
    disk(os.path.join(OUT, "drvletters-c.d64"), DRIVE_C_NAME, "DC", [os.path.join(cvt_dir, DOC + ".cvt")])

    open_box = ["102,86,p", "102,86,r", "w:5", "HOOK"]          # the start box's Open
    letter_c = ["101,172,p", "101,172,r", "w:6", "HOOK"]        # letter C (the taller box)
    open_doc = ["222,63,p", "222,63,r", "w:10", "HOOK"]          # the file box's Open
    drive = ["223,98,p", "223,98,r", "w:6", "HOOK"]             # the program's Drive button

    r = run(ORACLE, "GEOWRITE", open_box + letter_c + open_doc, "geowrite")
    if len(r) == 3:
        check("geoWrite 2.1: its drive switch changed, its Drive answer 21",
              (r[0]["tog"] != 0, r[0]["answer"]), (True, 21))
        check("geoWrite 2.1: the letters in its Open box", r[0]["on"], 1)
        check("letter C: the box again on drive C, drive C's disk name",
              (r[1]["drive"], r[1]["gwname"]), (10, DRIVE_C_NAME))
        check("Open: the document found (it is only on drive C; geoWrite is back on its own drive B)",
              (r[2]["drive"], r[2]["entry"]), (9, DOC))
    else:
        check("geoWrite 2.1 ran to the end", len(r), 3)

    r = run(ORACLE, "GEOWRITE", open_box + drive + drive + drive, "drive")
    check("geoWrite's Drive button: B, then C, A, B (D has no image)",
          [x["drive"] for x in r], [9, 10, 8, 9])

    r = run(ORACLE, "GEOPAINT", open_box + letter_c, "geopaint")
    if len(r) == 2:
        check("geoPaint 2.0: its drive switch changed, its Drive answer $FF",
              (r[0]["tog"] != 0, r[0]["answer"], r[0]["on"]), (True, 0xFF, 1))
        check("geoPaint: letter C, the box again on drive C", r[1]["drive"], 10)
    else:
        check("geoPaint 2.0 ran to the end", len(r), 2)

    if os.path.exists(GERMAN):
        extract = os.path.join(OUT, "drvletters-de")
        subprocess.run([sys.executable, os.path.join(ROOT, "tools", "geosdisk.py"), "extract", GERMAN,
                        "GEOWRITE", "--out=" + extract], check=True, capture_output=True)
        de = os.path.join(OUT, "drvletters-de.d64")             # (an empty disk: the
        disk(de, "gwde", "GD", [os.path.join(extract, "GEOWRITE.cvt")])     # installed one is full)
        r = run(de, "GEOWRITE", ["215,87,p", "215,87,r", "w:5", "HOOK"] + letter_c + open_doc,
                "geowrite-de", serial="4755")
        if len(r) == 3:
            check("German geoWrite: its drive switch changed, its Drive answer 21, letters",
                  (r[0]["tog"] != 0, r[0]["answer"], r[0]["on"]), (True, 21, 1))
            check("German geoWrite: letter C, then the document from drive C",
                  (r[1]["drive"], r[2]["entry"]), (10, DOC))
        else:
            check("German geoWrite ran to the end", len(r), 3)
    else:
        print("skip: no German geoWrite (%s)" % GERMAN)
    print("drvletters: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
