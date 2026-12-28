#!/usr/bin/env python3
"""The C64 cartridge's start (src/boot/boot.s) in VICE without an REU, with
REUs that are too small, and with one of 16 MB: the start picture's status line
says what is wrong and nothing is started, else the system starts.
Usage: tests/smoke/reu64.py  (test-engine)
"""
import os
import re
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tools", "dev", "harness")]
import harness  # noqa: E402
import vicemon  # noqa: E402

PORT = int(os.environ.get("REU64_PORT", "6961"))
INC = dict(re.findall(r"^(\w+) += (\d+)", open(os.path.join(ROOT, "build", "gen", "splash.inc")).read(), re.M))
STRIPS = open(os.path.join(ROOT, "build", "gen", "splash_msg.bin"), "rb").read()
SIZE = int(INC["STATUS_SIZE"])
STATUS = 0xA000 + int(INC["STATUS_ROW"]) * 320 + int(INC["STATUS_COL"]) * 8
KERNAL = 0x4E80


def run(n, kb):
    v = None
    vice = subprocess.Popen(
        [harness.VICE, "-default", "+sound", "-sounddev", "dummy", "-warp", "-binarymonitor",
         "-binarymonitoraddress", "127.0.0.1:%d" % (PORT + n), "-cartcrt", os.path.join(ROOT, "build", "geoultra64.crt")]
        + (["-reu", "-reusize", str(kb)] if kb else []), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        v = vicemon.Vice(port=PORT + n)
        v.checkpoint(KERNAL, temporary=False)
        v.request(vicemon.CMD_RESET, b"\x01")  # (off and on: on a busy PC the start is past
        v.resume()                              # the kernal's before the stop is set)
        if kb == 16384:                         # (stands at the kernal's start)
            v.wait_event(vicemon.RESP_CHECKPOINT)
        else:
            time.sleep(6)
            v.ping()
        line = bytes(v.mem_get(STATUS, STATUS + SIZE // 2 - 1)) + bytes(v.mem_get(STATUS + 320, STATUS + 320 + SIZE // 2 - 1))
        shown = [k for k in INC if k.startswith("MSG_") and k != "MSG_COUNT"
                 and STRIPS[int(INC[k]) * SIZE:(int(INC[k]) + 1) * SIZE] == line]
        return shown, v.regs_get()["PC"] == KERNAL
    finally:
        vice.kill()
        vice.wait()


def main():
    failed = 0
    cases = ((0, "MSG_NO_REU"), (512, "MSG_SMALL_REU"), (8192, "MSG_SMALL_REU"), (16384, "MSG_STARTING"))
    with ThreadPoolExecutor(len(cases)) as pool:
        results = list(pool.map(run, range(len(cases)), [kb for kb, _ in cases]))
    for (kb, want), got in zip(cases, results):
        good = got == ([want], kb == 16384)
        failed += not good
        print("%s REU of %d KB: %s, %s%s" % ("pass" if good else "FAIL", kb, want,
              "started" if kb == 16384 else "not started", "" if good else ": %r" % (got,)), flush=True)
    sys.exit(failed > 0)


if __name__ == "__main__":
    main()
