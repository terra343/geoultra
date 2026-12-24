import os
# APPRUN_PREHOOK for apprun.py: install mode on before the program starts,
# as Settings > Programs > Compatibility > Install does (FE_INSTALL with
# r0L = 1; src/kernal/bypass.s). Used by tests/apps/installde.py.
lbl = {}
for line in open(os.path.join(harness.ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
    p = line.split()
    lbl.setdefault(p[2].lstrip("."), int(p[1], 16))
fe = lbl["FileEngine"]
FE_INSTALL = next(int(l.split("=")[1].split(";")[0])           # (engine.inc)
                  for l in open(os.path.join(harness.ROOT, "src", "inc", "engine.inc"))
                  if l.split("=")[0].strip() == "FE_INSTALL")
old = bytes(v.mem_get(start, start + 120))
for i in range(5, len(old) - 2):            # the trampoline's "jmp end"
    if old[i] == 0x4C and (old[i + 1] | old[i + 2] << 8) == start + i:
        end = i
        break
pre = bytes([0xA9, 0x01, 0x85, 0x02,        # r0L = 1: on
             0xA9, FE_INSTALL,
             0x20, fe & 0xFF, fe >> 8])     # (before the trampoline's sei
new = pre + old[:end]                       # and $01 = $30)
j = start + len(new)
new += bytes([0x4C, j & 0xFF, j >> 8])
v.mem_set(start, new)
print("installhook: install mode on before the start")
