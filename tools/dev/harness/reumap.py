"""The REU map for the tests: the constants of src/inc/reumap.inc (the
layout of 2026-12-13), so that no test repeats a bank number. LEGACY,
LEGACY_BANKS and DRIVES_LAST are those of the default area (reu= not
set: REU_AREA_MB)."""
import os
import re

_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def _read():
    out = {}
    for line in open(os.path.join(_ROOT, "src", "inc", "reumap.inc")):
        m = re.match(r"(REU_\w+)\s*=\s*(\d+)\s", line)
        if m:
            out[m.group(1)] = int(m.group(2))
    return out


_M = _read()
TEXTS = _M["REU_TEXTS"]
FONTS = _M["REU_FONTS"]
LISTINGS = _M["REU_LISTINGS"]
DRIVES_FIRST = _M["REU_DRIVES_FIRST"]
AREA_MB, AREA_MIN, AREA_MAX = _M["REU_AREA_MB"], _M["REU_AREA_MIN"], _M["REU_AREA_MAX"]
LEGACY = 256 - AREA_MB * 16
LEGACY_BANKS = 256 - LEGACY
DRIVES_LAST = LEGACY - 1
