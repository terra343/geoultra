#!/usr/bin/env python3
"""geoWrite takes what GUlliver copies (src/gulliver/copy.s): a text scrap with styles
(C= T) and a photo scrap of 144 lines (C= W), byte for byte as tests/uci/gulliver.py
("copying") gets them from the clipboard. Disks and geoWrite as in pastepic.py.
Screens: build/harness/apps/pastegull-*.png (to look at); checked: ink where the text and the
picture must be, and no crash.
Usage: tests/apps/pastegull.py text|picture
"""
import os
import shutil
import subprocess
import sys

from pastepic import OUT, ROOT, localcfg


def font(style):
    return bytes((23, 9, 0, style))


def text_scrap():
    text = (font(64) + b"Title\r\r" + font(0) + b"Some " + font(64) + b"bold" + font(0) + b" and " + font(128) +
            b"a link" + font(0) + b".\r\r- one\r- " + font(16) + b"two\r\r" + font(0) + b"The end." + b"\r\rMore of it." * 20)
    return len(text).to_bytes(2, "little") + text


def photo_scrap():
    """37 cells by 144 lines: a frame and a cross, a literal run a line, colours in runs."""
    out = bytearray((37, 144, 0))
    for y in range(144):
        row = [0x80] + [0] * 35 + [1] if 0 < y < 143 else [255] * 37
        row[y * 36 // 143] |= 0x18
        out += bytes([0x80 + 37] + row)
    many = 37 * 18
    return bytes(out) + b"\x7f\xbf" * (many // 127) + bytes((many % 127, 0xBF))


HOOK = '''
import time
jt = harness.jumptab()
def jsr(n):
    a = jt[n]; return [0x20, a & 0xFF, a >> 8]
v.ping()
regs = v.regs_get()
kept = [(a, bytes(v.mem_get(a, b))) for a, b in ((0x00, 0xFF), (0x2F0, 0x2F0), (0x4000, 0x5DFF), (0x8000, 0x84FF))]
v.mem_set(0x4000, %(header)r)
v.mem_set(0x4100, %(name)r + b"\\0")
v.mem_set(0x4200, %(data)r)
v.mem_set(0x02F0, b"\\xEE")
start = harness.TRAMPOLINE
there = bytes(v.mem_get(start, start + 63))
code = [0x78, 0xA9, 0x30, 0x85, 0x01, 0xA9, 0x00, 0x85, 0x14, 0x85, 0x16, 0xA9, 0x40, 0x85, 0x15] + jsr("SaveFile") + [0x8E, 0xF0, 0x02]
end = start + len(code)
code += [0x4C, end & 0xFF, end >> 8]
v.mem_set(start, bytes(code))
v.regs_set({"PC": start})
v.resume(); time.sleep(3); v.ping()
print("SAVED X=%%02x" %% v.mem_get(0x2F0, 0x2F0)[0])
v.mem_set(start, there)
for a, b in kept:
    v.mem_set(a, b)
v.regs_set({k: x for k, x in regs.items() if k in ("PC", "A", "X", "Y", "SP", "FL")})
v.resume()
'''


def saving(name, data):
    """The scrap into GeoUltra's clipboard, by SaveFile, before geoWrite starts (it
    looks for one then, and after a desk accessory)."""
    header = bytearray(256)
    header[:5] = bytes((0x00, 0x41, 3, 21, 0xBF))
    header[0x44:0x4B] = bytes((0x83, 15, 0, 0x00, 0x42)) + (0x4200 + len(data)).to_bytes(2, "little")
    header[0x4D:0x5D] = (name + " V2.0").encode()
    path = os.path.join(OUT, "pastegull-%s.py" % name[:5].strip())
    open(path, "w").write(HOOK % {"header": bytes(header), "name": name.encode(), "data": data})
    return path


def main():
    kind = sys.argv[1]
    name, data, key = {"text": ("Text  Scrap", text_scrap(), 0x80 | ord("t")),
                       "picture": ("Photo Scrap", photo_scrap(), 0x80 | ord("w"))}[kind]
    os.makedirs(OUT, exist_ok=True)
    tag = os.path.join(OUT, "pastegull-" + kind)
    d81, toml = tag + ".d81", tag + ".toml"
    shutil.copyfile(localcfg.disk("GEOS_ORACLE81", "GEOS64.D81"), d81)
    open(toml, "w").write('[dnp]\nout = "pastegull-%s.dnp"\nname = "Apps test"\nid = "AT"\ntracks = 8\n'
                          'strict = true\n\n[sources]\ng = "%s"\n\n[[folder]]\npath = "Writing"\n'
                          'files = ["g:GEOWRITE"]\n' % (kind, d81))
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "mkappsdnp.py"), toml], cwd=OUT, check=True, capture_output=True)
    env = dict(os.environ, APPRUN_DRIVE_A=d81, GEOS_APPS_DISK=tag + ".dnp", PYTHONPATH=os.path.join(ROOT, "tools", "dev", "harness"))
    env["APPRUN_PREHOOK"] = saving(name, data)
    clicks = ["103,86,p", "w:1", "103,86,r", "w:4", "223,98,p", "w:1", "223,98,r", "w:4", "223,63,p", "w:1", "223,63,r", "w:20",
              "s:" + tag + "-doc.png", "k:#%d" % key, "w:20", "s:" + tag + "-pasted.png", "k:!", "w:3", "s:" + tag + "-after.png"]
    r = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "dev", "harness", "apprun.py"), "--wait", "15",
                        "--select", "/b/Writing/GEOWRITE", "--out", tag + ".png", "GEOWRITE"] + clicks,
                       env=env, capture_output=True, text=True, timeout=900)
    from PIL import Image, ImageChops
    shots = [Image.open(tag + "-%s.png" % n).convert("L") for n in ("doc", "pasted", "after")]
    pasted, typed = (ImageChops.difference(shots[n], shots[n + 1]).getbbox() for n in (0, 1))
    ok = r.returncode == 0 and bool(pasted) and pasted[3] - pasted[1] > 100 and bool(typed)
    print(r.stdout.strip()[:300])
    print("%s %s: pasted %s, a letter typed after it %s" % ("pass" if ok else "FAIL", kind, pasted, typed))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
