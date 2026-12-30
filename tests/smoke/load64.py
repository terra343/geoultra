#!/usr/bin/env python3
"""build/geoultra64.crt in VICE to the kernal's start: the REU, full of an
earlier program's bytes before, holds the whole system image then, the banks
that are not in the cartridge file (mkcrt.py --leave-empty) filled with $FF;
and the Companion takes the file for what it is.

Usage: tests/smoke/load64.py      (make test-c128 runs it too)
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tools", "dev", "harness")]
import harness                                              # noqa: E402
from vicemon import Vice, launch, RESP_CHECKPOINT           # noqa: E402
from companion import archive                               # noqa: E402

CRT = os.path.join(ROOT, "build", "geoultra64.crt")
REU = os.path.join(ROOT, "build", "harness", "load64-%d.reu" % os.getpid())
PORT = int(os.environ.get("LOAD64_PORT", "6896"))
IMG_REU, COLD_START, OLD = 0x020000, 0x4E80, 0x5A
bad = 0


def check(title, good):
    global bad
    bad += not good
    print("%s %s" % ("pass" if good else "FAIL", title), flush=True)


def main():
    image = open(os.path.join(ROOT, "build", "gen", "image.bin"), "rb").read()
    crt = open(CRT, "rb").read()
    banks = [n // 0x2000 for n in range(0, len(image), 0x2000) if image[n:n + 0x2000].strip(b"\xff")]
    check("only the image's %d banks with something in them, of %d, and the boot ROM are in the file"
          % (len(banks), len(image) // 0x2000), len(crt) == 0x40 + (len(banks) + 1) * 0x2010)
    check("the Companion: the machine and the version", archive.crt_machine(crt) == "C64" and archive.crt_version(crt) != "")
    os.makedirs(os.path.dirname(REU), exist_ok=True)
    with open(REU, "wb") as f:
        f.write(bytes([OLD]) * (1 << 24))
    # (no -warp: the start was then over before the test was connected)
    proc = launch([harness.VICE, "-default", "+sound", "-sounddev", "dummy", "-binarymonitor",
                   "-binarymonitoraddress", "127.0.0.1:%d" % PORT, "-cartcrt", CRT, "-reu", "-reusize", "16384",
                   "-reuimage", REU, "-reuimagerw"], PORT, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        v = Vice(port=PORT)
        v.checkpoint(COLD_START, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        check("the kernal is started", v.regs_get()["PC"] == COLD_START)
        v.quit()                                            # (the REU's image is written then)
        proc.wait(30)
        reu = open(REU, "rb").read()
        check("the image is in the REU whole", reu[IMG_REU:IMG_REU + len(image)] == image)
        check("nothing after it", set(reu[IMG_REU + len(image):]) == {OLD})
    finally:
        if proc.poll() is None:
            proc.kill()
        os.remove(REU)
    sys.exit(bad > 0)


if __name__ == "__main__":
    main()
