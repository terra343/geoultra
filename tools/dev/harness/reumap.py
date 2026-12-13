"""The REU map for the tests: the constants of src/inc/reumap.inc (the
layout of 2026-12-13), so that no test repeats a bank number."""
import os
import re

_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def _read():
    out = {}
    for line in open(os.path.join(_ROOT, "src", "inc", "reumap.inc")):
        m = re.match(r"(REU_\w+)\s*=\s*(\d+)", line)
        if m:
            out[m.group(1)] = int(m.group(2))
    return out


_M = _read()
DRIVES_FIRST = _M["REU_DRIVES_FIRST"]
DRIVES_LAST = _M["REU_DRIVES_LAST"]
FONTS = _M["REU_FONTS"]
LISTINGS = _M["REU_LISTINGS"]
LEGACY = _M["REU_LEGACY"]
LEGACY_BANKS = _M["REU_LEGACY_BANKS"]
