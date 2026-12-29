#!/usr/bin/env python3
"""The print spooler's text pages and driver slots in VICE (src/kernal/spool.s),
with two printer drivers that log their calls (tests/spool/textdrv.s):
- strings of 3 to 600 characters through PrintASCII, directly and spooled: the
  same characters reach the driver, the program's strings stay as they were;
- StartASCII's error pauses the queue, as StartPrint's; resumed, the page goes on;
- a job waits (the queue paused) while another driver is loaded and used five
  times: each job is still played with its own driver.
Usage: tests/spool/sp7.py text|slots
"""
import os
import shutil
import subprocess
import sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "tools"))
import localcfg  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "build", "harness", "spool")
APPS_DISK = localcfg.disk("GEOS_APPS_DISK", "neos-mouse-driver-for-geos.d64")
IDS = {"X": 0x10, "Y": 0x20}
LENGTHS = (3, 254, 255, 256, 600)
REFUSED = 13                                    # DEV_NOT_FOUND
TOML = '''[file]
name    = "GU Text%s"
type    = "PRINTER"
class   = "GU Text%s"
version = "V1.0"
author  = "GeoUltra"
info    = "A printer driver for GeoUltra's spooler tests"
load    = 0x7900
'''

HOOK = r'''
import time
jt = harness.jumptab()
lbl = {}
for line in open(%(lbl)r):
    p = line.split(); lbl.setdefault(p[2].lstrip("."), int(p[1], 16))
CODE, TEXT, NAME = 0xB000, 0xA000, 0xBE00       # (GEOS's background screen)
INIT, STOP, ASCII, SASCII = 0x7900, 0x7909, 0x790F, 0x7912
def jsr(a):
    a = jt.get(a, a) if isinstance(a, str) else a
    return [0x20, a & 0xFF, a >> 8]
def r(reg, val):
    return [0xA9, val & 0xFF, 0x85, reg, 0xA9, val >> 8, 0x85, reg + 1]
def fe(y):                                      # FE_SPOOL
    return [0xA9, 33, 0xA0, y] + jsr(lbl["FileEngine"])
def load(which):
    at = NAME + 16 * "XY".index(which)
    return ([0xA9, 9] + jsr("SetDevice") + jsr("OpenDisk") + r(0x0E, at) + [0xA9, 0, 0x85, 2] + jsr("GetFile"))
def call(entry, r0=0x5800):
    return r(0x02, r0) + r(0x04, 0x4000) + jsr(entry)
def mainloop():                                 # (as sp5.py)
    stop = v.checkpoint(lbl["MainLoop"], temporary=False)
    for _ in range(100):
        v.resume(); time.sleep(0.2); v.ping()
        if v.regs_get()["PC"] == lbl["MainLoop"]:
            break
    v.delete_checkpoint(stop)
def run(code, wait):
    mainloop()
    v.mem_set(CODE, bytes([0x78, 0xA9, 0x30, 0x85, 0x01] + code + [0x58, 0x4C, 0xC3, 0xC1]))
    v.regs_set({"PC": CODE})
    v.resume(); time.sleep(wait); v.ping()
def fresh(on, answer=0):
    v.mem_set(0x0280, bytes(0x45))
    v.mem_set(0x02C4, bytes([answer]))
    v.mem_set(lbl["spOn"], bytes([on]))
def log():
    return v.mem_get(0x0281, 0x0280 + max(1, v.mem_get(0x0280, 0x0280)[0])).hex()
def state():                                    # FE_SPOOL 0: r0H paused, r1L the error
    run(fe(0) + [0xA5, 0x03, 0x8D, 0xC6, 0x02, 0xA5, 0x04, 0x8D, 0xC7, 0x02], 2)
    return v.mem_get(0x02C6, 0x02C7).hex()
v.ping()
v.mem_set(NAME, b"GU TextX\0"); v.mem_set(NAME + 16, b"GU TextY\0")
text, at = b"", []
for n in %(lengths)r:
    at.append(TEXT + len(text))
    text += bytes(32 + (i * 7 + n) %% 90 for i in range(n)) + b"\0"
v.mem_set(TEXT, text)
if %(part)r == "text":
  page = load("X") + call(INIT) + call(SASCII) + [c for a in at for c in call(ASCII, a)] + call(STOP)
  for tag, on in (("direct", 0), ("spooled", 0x80)):
      fresh(on)
      run(page, 12)
      print("SP7 text-%%s %%s" %% (tag, v.mem_get(0x02C0, 0x02C3).hex()))
  print("SP7 same %%s" %% (bytes(v.mem_get(TEXT, TEXT + len(text) - 1)) == text))
  fresh(0x80, %(refused)d)
  run(load("X") + call(INIT) + call(SASCII) + call(ASCII, at[0]) + call(STOP), 8)
  print("SP7 refused " + log() + " " + state())
  v.mem_set(0x02C4, b"\0")
  run(fe(2), 8)
  print("SP7 resumed " + log() + " " + state())
else:
  fresh(0x80)
  job = call(INIT) + call(SASCII) + call(STOP)
  run(fe(1) + load("X") + job, 6)
  for _ in range(5):
      run(load("Y") + job, 6)
  print("SP7 waiting " + log())
  run(fe(2), 12)
  print("SP7 drivers " + log())
'''


def main():
    part = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    disk = os.path.join(OUT, "apps7-%s.d64" % part)
    shutil.copyfile(APPS_DISK, disk)
    for name, number in IDS.items():
        o, b, c, t = (os.path.join(OUT, "textdrv-" + part + name + x) for x in (".o", ".bin", ".cvt", ".toml"))
        with open(t, "w") as f:
            f.write(TOML % (name, name))
        subprocess.run(["ca65", "-D", "ID=%d" % number, "-o", o, os.path.join(ROOT, "tests", "spool", "textdrv.s")], check=True)
        subprocess.run(["ld65", "-C", os.path.join(ROOT, "tests", "spool", "logdrv.cfg"), "-o", b, o], check=True)
        subprocess.run([sys.executable, localcfg.GEOSAPP, t, b, c], check=True, capture_output=True)
        subprocess.run([localcfg.C1541, disk, "-geoswrite", c], check=True, capture_output=True)
    hook = os.path.join(OUT, "hook-sp7-%s.py" % part)
    with open(hook, "w") as f:
        f.write(HOOK % {"lbl": os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"),
                        "part": part, "lengths": LENGTHS, "refused": REFUSED})
    env = dict(os.environ, GEOS_APPS_DISK=disk, PYTHONPATH=os.path.join(ROOT, "tools", "dev", "harness"))
    r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "dev", "harness", "apprun.py"),
                        "--wait", "10", "--out", os.path.join(OUT, "sp7-%s.png" % part), "GEOWRITE", "h:" + hook],
                       env=env, capture_output=True, text=True, timeout=500)
    if r.returncode:
        print(r.stderr[-600:])
    got = {p[1]: p[2:] for p in (line.split() for line in r.stdout.splitlines()) if p[:1] == ["SP7"]}
    ok = True

    def check(title, name, want):
        nonlocal ok
        have = got.get(name)
        good = have == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, have if good else "%s, expected %s" % (have, want)))

    def calls(name, *kinds):
        return bytes(IDS[name] + k for k in kinds).hex()

    total = sum(32 + (i * 7 + n) % 90 for n in LENGTHS for i in range(n)) & 0xFFFF
    want = [(sum(LENGTHS).to_bytes(2, "little") + total.to_bytes(2, "little")).hex()]
    if part == "text":
        check("strings of %s characters printed directly" % (LENGTHS,), "text-direct", want)
        check("the same spooled", "text-spooled", want)
        check("the program's strings as they were", "same", ["True"])
        check("StartASCII's error: the queue paused with it, nothing after it played", "refused",
              [calls("X", 1, 6), bytes([0x80, REFUSED]).hex()])
        check("resumed: the page played", "resumed", [calls("X", 1, 6, 6, 5, 4), "0000"])
    else:
        check("paused: nothing played", "waiting", ["00"])
        check("each job played with its own driver", "drivers", [calls("X", 1, 6, 4) + calls("Y", 1, 6, 4) * 5])
    print("sp7: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
