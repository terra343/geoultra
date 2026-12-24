# APPRUN_PREHOOK for apprun.py: the German character set on before the
# program starts, as the cold start does with [system] charset=de
# (nationality = 1, then locale.s module 140 entry 0: the German system
# font and keyboard; issue #32). DE_MARCH=1: GEOS's date 10 March 2027
# (Werner Weicht's "M{rz 2027" case). Used by tests/apps/germanapps.py.
import os
lbl = {}
german = os.environ.get("DE_GERMAN", "1") != "0"   # (0: only the date, for an
                                                    # English run to compare)
for line in open(os.path.join(harness.ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
    p = line.split()
    lbl.setdefault(p[2].lstrip("."), int(p[1], 16))
old = bytes(v.mem_get(start, start + 120))
# the trampoline: sei; lda #$30; sta $01 (5 bytes), then the rest, ending in
# "jmp end" with end its own address: find it
for i in range(5, len(old) - 2):
    if old[i] == 0x4C and (old[i + 1] | old[i + 2] << 8) == start + i:
        end = i
        break
nat, ovl = lbl["nationality"], lbl["OvlCall"]
STUB = 0x4F60                               # (OvlCall returns to its stub's caller:
v.mem_set(STUB, bytes([0x20, ovl & 0xFF, ovl >> 8, 140, 0]))   # a stub, called by jsr)
pre = bytes([0xA9, 0x01, 0x8D, nat & 0xFF, nat >> 8, 0x20, STUB & 0xFF, STUB >> 8])
body = old[5:end]
new = pre + old[:5] + body                  # (before its sei and $01 = $30:
                                            # OvlCall needs I/O for the REU)
j = start + len(new)
new += bytes([0x4C, j & 0xFF, j >> 8])
if german:
    v.mem_set(start, new)
    print("germanhook: the German character set on before the start")
if os.environ.get("DE_MARCH"):              # GEOS's date: 10 March 2027 (Werner's
    v.mem_set(0x8516, bytes([27, 3, 10]))   # "M{rz 2027" case)
