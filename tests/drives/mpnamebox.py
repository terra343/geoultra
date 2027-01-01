#!/usr/bin/env python3
"""The name box of a new document (#70) in a geoWrite changed for MegaPatch 3.

The user's geoWrite 2.1 (GEOS_MP_DISK, default private/geoultra-apps.dnp,
folder Writing; skipped when missing) has MegaPatch's command 7 (its drive
icons) in the box that asks for a new document's name. GeoUltra took it for a
command without data and lost its place in the box: no buttons at all (the
user's hand test, 2027-01-01). Two VICEs at the same time (apprun.py):
- that geoWrite, "Create": its two buttons, the drive letters (gfDrvOn $42),
  letter A and back to B, "folder": the list, whose OK answers $89; Open on
  "..": the root; OK: the name box again; a name typed: the document made in
  the root.
- Berkeley's own geoWrite 2.1 (GEOS_ORACLE81, GEOS64.D81; skipped when
  missing): the same box as before (gfDrvOn 3, its own Drive answer).
Screens: build/harness/mpnamebox-*.png.
Usage: tests/drives/mpnamebox.py
"""
import json
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import localcfg  # noqa: E402

OUT = os.path.join(ROOT, "build", "harness")
MP = os.environ.get("GEOS_MP_DISK", os.path.join(ROOT, "private", "geoultra-apps.dnp"))
ORACLE = localcfg.disk("GEOS_ORACLE81", "GEOS64.D81")
NAME = "Box test"
OPEN = 5

# apprun's h:FILE, run with v: the kernal's state, a line of JSON each time
HOOK = '''
import json
lbl = {}
for line in open(%r):
    p = line.split()
    lbl[p[2].lstrip(".")] = int(p[1], 16)
g = lambda a, k=1: list(v.mem_get(a, a + k - 1))
open(%r, "a").write(json.dumps({
    "on": g(lbl["gfDrvOn"])[0], "answer": g(lbl["drvAnswer"])[0], "icons": g(lbl["dbIconTab"])[0],
    "cmds": g(lbl["dbIconCmd"], 2), "drive": g(0x8489)[0], "entry": bytes(g(0x8403, 16)).split(b"\\xa0")[0].decode("latin1"),
    "dir": g(0x8200 + 32, 2)}) + "\\n")
'''
fails = []


def check(what, ok, got=""):
    print(("PASS " if ok else "FAIL ") + what + ("" if ok else " (got %s)" % got))
    if not ok:
        fails.append(what)


def click(x, y):
    return ["%d,%d,p" % (x, y), "%d,%d,r" % (x, y), "w:3"]


def start(tag, port, disk, args, steps):
    """apprun.py with a copy of disk as drive B; its process and its state file."""
    copy = os.path.join(OUT, "mpnamebox-%s%s" % (tag, os.path.splitext(disk)[1].lower()))
    shutil.copyfile(disk, copy)
    os.chmod(copy, 0o644)
    state, hook = (os.path.join(OUT, "mpnamebox-%s.%s" % (tag, e)) for e in ("json", "py"))
    if os.path.exists(state):
        os.remove(state)
    open(hook, "w").write(HOOK % (os.path.join(ROOT, "build", "kernal64.lbl"), state))
    events = []
    for i, step in enumerate(steps):
        events += step + ["s:" + os.path.join(OUT, "mpnamebox-%s-%d.png" % (tag, i)), "h:" + hook]
    env = dict(os.environ, GEOS_APPS_DISK=copy, APPRUN_PORT=str(port),
               APPRUN_REU_IMAGE=os.path.join(OUT, "reu-mpnamebox-%s.bin" % tag))
    return subprocess.Popen([sys.executable, os.path.join(ROOT, "tools", "dev", "harness", "apprun.py"), "--wait", "8",
                             "--out", os.path.join(OUT, "mpnamebox-%s.png" % tag)] + args + ["GEOWRITE"] + events,
                            env=env, stdout=subprocess.DEVNULL), state


def states(run, n):
    run[0].wait()
    got = [json.loads(x) for x in open(run[1])] if os.path.exists(run[1]) else []
    check("the run got to its end", len(got) == n, "%d of %d steps" % (len(got), n))
    return got if len(got) == n else None


def main():
    os.makedirs(OUT, exist_ok=True)
    create = click(104, 63)
    runs = {}
    if os.path.exists(MP):
        runs["mp"] = start("mp", 6694, MP, ["--select", "/b/Writing/GEOWRITE"],
                           [create, click(76, 95), click(89, 95), click(135, 95), click(222, 87),
                            click(222, 111), ["k:" + NAME, "k:#13", "w:6"]])
    else:
        print("skip: no %s (the user's own apps disk)" % MP)
    if os.path.exists(ORACLE):
        runs["geos"] = start("geos", 6695, ORACLE, [], [create])
    else:
        print("skip: no %s (the user's GEOS 2.0 disk)" % ORACLE)
    if "mp" in runs:
        st = states(runs["mp"], 7)
        if st:
            box, a, b, folder, up, again, made = st
            check("for MegaPatch: the box has its two buttons", box["icons"] == 2, box)
            check("and the letters, answering as MegaPatch's", box["on"] == 0x42 and box["answer"] == 0, box)
            check("letter A: the box again, on drive A", (a["on"], a["drive"], a["icons"]) == (0x42, 8, 2), a)
            check("letter B: back on drive B", (b["on"], b["drive"], b["icons"]) == (0x42, 9, 2), b)
            check("folder: a list with Open, its OK this drive's answer", folder["cmds"] == [0x89, OPEN], folder)
            check("Open on '..': still the list, of the root", up["cmds"] == [0x89, OPEN] and up["dir"] != folder["dir"], up)
            check("OK: the name box again, on drive B", (again["on"], again["drive"], again["icons"]) == (0x42, 9, 2), again)
            check("a name typed: the document", made["entry"] == NAME and made["drive"] == 9, made)
    if "geos" in runs:
        st = states(runs["geos"], 1)
        if st:
            check("Berkeley's geoWrite: its box with the letters as before",
                  st[0]["on"] == 3 and st[0]["answer"] not in (0, 0x7F) and st[0]["icons"] == 2, st[0])
    print("mpnamebox: " + ("%d FAILED" % len(fails) if fails else "all pass" if runs else "skipped"))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
