#!/usr/bin/env python3
"""The year 2000 for Berkeley's programs, in memory (src/kernal/y2k.s,
issue #10). On GeoUltra in VICE, with the user's own programs from the
applications DNP (GEOS_MP_DISK, default private/geoultra-apps.dnp;
skipped when missing) on a test D81 as drive B:
- geoPublish runs: its overlay record 5 read as geoPublish reads it
  (OpenRecordFile, PointRecord, ReadFile): Berkeley's century
  (lda year / clc / adc #$6C ... lda #$07) has adc #$D0 (2000); the same
  read with the correction off (y2kOn 0): adc #$6C, the disk's bytes;
- DeskPack's Calendar 1.2 and Calendar 1.0 (desk accessories): their
  century digits 1 and 9 are 2 and 0 ($0406/$0407; $067A/$067F);
- SETTINGS.INI's y2k=off (its flag, y2kOff, set before the start, as the
  cold start sets it from the key): Calendar 1.2's digits stay 1 and 9.
Screens: build/harness/y2k/*.png.
Usage: tests/apps/y2k.py
"""
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))
SOURCE = os.environ.get("GEOS_MP_DISK", os.path.join(ROOT, "private", "geoultra-apps.dnp"))
OUT = os.path.join(ROOT, "build", "harness", "y2k")
DISK = os.path.join(OUT, "y2k.d81")
GEOSDISK = os.path.join(ROOT, "tools", "geosdisk.py")
PROGRAMS = [("Publishing/GEOPUBLISH", None), ("calendar", "cal10"), ("DeskPack/calendar", "cal12")]

# Hooks run by apprun (h:FILE, APPRUN_PREHOOK) with v (VICE) and harness;
# they write what they found to RESULT as JSON.
LOAD5 = r'''
import json, os
kl = {}
for line in open(os.path.join(harness.ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
    p = line.split(); kl.setdefault(p[2].lstrip("."), int(p[1], 16))
t = harness.jumptab()
jsr = lambda n: [0x20, t[n] & 0xFF, t[n] >> 8]
on = kl["y2kOn"]
out = {"on": v.mem_get(on, on)[0]}
def load5(buf, flag):
    v.mem_set(on, bytes([flag]))
    # (through appMain, from MainLoop, as a program calls it: setting the
    # PC where VICE stopped could land in an interrupt or a ROM routine,
    # and the call then never came back, depending on the build's stamp)
    am = v.mem_get(0x849B, 0x849C)
    code = ([0xA9, am[0], 0x8D, 0x9B, 0x84, 0xA9, am[1], 0x8D, 0x9C, 0x84,
             0xA9, 0x09] + jsr("SetDevice") + jsr("OpenDisk")
            + [0xA9, 0x80, 0x85, 0x02, 0xA9, 0x03, 0x85, 0x03] + jsr("OpenRecordFile")
            + [0xA9, 0x05] + jsr("PointRecord")
            + [0xA9, buf & 0xFF, 0x85, 0x10, 0xA9, buf >> 8, 0x85, 0x11,
               0xA9, 0x00, 0x85, 0x06, 0xA9, 0x10, 0x85, 0x07]
            + jsr("ReadFile") + [0x8E, 0xF0, 0x02, 0x60])
    start = 0x0340
    assert start + len(code) <= 0x0380
    v.mem_set(0x0380, b"GEOPUBLISH\0")
    v.mem_set(0x02F0, b"\xEE")
    v.mem_set(start, bytes(code))
    v.mem_set(0x849B, bytes([start & 0xFF, start >> 8]))
    for _ in range(180):                        # (until ReadFile's X is there; 60 s
                                                # was too short with test-desktop's
                                                # parallel runs, b26/b27)
        v.resume(); time.sleep(1); v.ping()
        if v.mem_get(0x2F0, 0x2F0)[0] != 0xEE:
            break
    return v.mem_get(0x2F0, 0x2F0)[0], bytes(v.mem_get(buf + 0x147, buf + 0x147 + 9)).hex()
out["corrected"] = load5(0x5000, 0x80)
out["off"] = load5(0x6000, 0x00)
json.dump(out, open(os.environ["Y2K_RESULT"], "w"))
'''
BYTES = r'''
import json, os
out = {}
for a in os.environ["Y2K_ADDRS"].split(","):
    a = int(a, 16)
    out["%04X" % a] = v.mem_get(a, a)[0]
json.dump(out, open(os.environ["Y2K_RESULT"], "w"))
'''
OFF = r'''
import os
for line in open(os.path.join(harness.ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
    p = line.split()
    if p[2] == ".y2kOff":
        v.mem_set(int(p[1], 16), b"\x80")
        break
'''


def run(name, hook, png, env=None, prehook=None):
    """apprun NAME, the hook afterwards; its JSON."""
    result = os.path.join(OUT, "result.json")
    if os.path.exists(result):
        os.remove(result)
    e = dict(os.environ, GEOS_APPS_DISK=DISK, Y2K_RESULT=result, **(env or {}))
    if prehook:
        e["APPRUN_PREHOOK"] = prehook
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "dev", "harness", "apprun.py"),
                    "--wait", "20" if name == "GEOPUBLISH" else "12",
                    "--out", os.path.join(OUT, png + ".png"), name, "h:" + hook],
                   env=e, capture_output=True, text=True, timeout=900)  # (two waits of up to 180 s)
    return json.load(open(result)) if os.path.exists(result) else None


def main():
    if not os.path.exists(SOURCE):
        print("skip: no %s (the user's own applications disk)" % SOURCE)
        sys.exit(0)
    os.makedirs(OUT, exist_ok=True)
    tmp = os.path.join(OUT, "cvt")
    os.makedirs(tmp, exist_ok=True)
    if os.path.exists(DISK):
        os.remove(DISK)
    subprocess.run([sys.executable, GEOSDISK, "new", DISK, "--name=Y2KTEST"], check=True,
                   capture_output=True)
    for path, rename in PROGRAMS:
        subprocess.run([sys.executable, GEOSDISK, "extract", SOURCE, path, "--out=" + tmp],
                       check=True, capture_output=True)
        cvt = os.path.join(tmp, path.replace("/", "_") + ".cvt")
        subprocess.run([sys.executable, GEOSDISK, "add", DISK, cvt], check=True, capture_output=True)
        if rename:
            subprocess.run([sys.executable, GEOSDISK, "rename", DISK, path.split("/")[-1], rename],
                           check=True, capture_output=True)
    hooks = {}
    for name, text in (("load5", LOAD5), ("bytes", BYTES), ("off", OFF)):
        hooks[name] = os.path.join(OUT, name + ".py")
        open(hooks[name], "w").write(text)
    ok = True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)),
              flush=True)

    r = run("GEOPUBLISH", hooks["load5"], "geopublish") or {}
    check("geoPublish runs: the correction and the drives on (y2kOn)", r.get("on"), 0xC0)
    check("its record 5: adc #$D0 (2000) in memory", r.get("corrected"),
          [0, "ad16851869d08508a907"])
    check("the same read with the correction off: adc #$6C (1900), as on disk", r.get("off"),
          [0, "ad168518696c8508a907"])
    r = run("cal12", hooks["bytes"], "cal12", env={"Y2K_ADDRS": "0406,0407"})
    check("Calendar 1.2: its century 2 0", r, {"0406": 2, "0407": 0})
    r = run("cal10", hooks["bytes"], "cal10", env={"Y2K_ADDRS": "067A,067F"})
    check("Calendar 1.0: its century 2 0", r, {"067A": 2, "067F": 0})
    r = run("cal12", hooks["bytes"], "cal12-off", env={"Y2K_ADDRS": "0406,0407"}, prehook=hooks["off"])
    check("y2k=off: Calendar 1.2's century stays 1 9", r, {"0406": 1, "0407": 9})
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
