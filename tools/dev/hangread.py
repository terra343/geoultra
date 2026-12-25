#!/usr/bin/env python3
"""hangread.py - where was GeoUltra128 when it hung? For a build made with
`make NMISTOP=1` (src/kernal/irq.s): after RESTORE it stands still at 1 MHz.
Reads the stack through the Ultimate, shows the registers, the program
counter and the return addresses, with the nearest kernal labels.

    tools/dev/hangread.py IP build/kernal128.lbl [FOLDER for the memory]

Only after RESTORE was pressed on such a build: at 2 MHz a read through the
Ultimate damages the C128's memory.
The Ultimate reads RAM block 1 (seen on the real C128, 2026-12-25), the stack is
in block 0: the build copies the zero page and the stack to $7000 when it stops.
It also stops by itself before a REU copy that would run past $FFFF (ReuChk):
r2 is then the length asked for.
"Not stopped" after a RESTORE: the C128's ROM has the machine.
"""
import os
import sys
import urllib.request


COPY = 0x7000                   # irq.s HANG_COPY


def labels(path):
    """(address, name) by address."""
    rows = (line.split() for line in open(path))
    return sorted({(int(r[1], 16), r[2].lstrip(".")) for r in rows if len(r) == 3 and "@" not in r[2]})


def near(table, addr):
    """The kernal label at or before ADDR."""
    best = [x for x in table if x[0] <= addr and addr - x[0] < 0x200]
    return "%s+%d" % (best[-1][1], addr - best[-1][0]) if best and addr >= 0x9000 else ""


def report(read, table):
    """The lines about the stop; READ(address, length) gives memory."""
    by_name = {n: a for a, n in table}
    zero, stack, sp = read(COPY, 256), read(COPY + 256, 256), read(COPY + 512, 1)[0]
    at = sp + 1
    if at + 8 > 256 or stack[at + 6] | stack[at + 7] << 8 < 0x0200 or zero == stack:
        return ["not stopped: no RESTORE, or not a NMISTOP build"]
    ram, cr, y, x, a, p, lo, hi = stack[at:at + 8]
    pc = lo | hi << 8
    how = "BRK" if p & 0x10 else "decimal mode, perhaps no RESTORE" if p & 8 else "interrupts off" if p & 4 else "interrupts on"
    out = ["stopped: " + how,
           "PC $%04X %s  A %02X X %02X Y %02X P %02X  MMU $FF00 %02X RAM %02X" % (pc, near(table, pc), a, x, y, p, cr, ram)]
    chk = by_name.get("ReuChk", -1)
    if chk < pc <= chk + 24:
        out.append("before a REU copy with a wrong length")
    out.append("r0-r7 " + " ".join("%04X" % int.from_bytes(zero[2 + 2 * i:4 + 2 * i], "little") for i in range(8)))
    rest = stack[at + 8:]
    for i in range(len(rest) - 1):      # every pair after a jsr
        ret = rest[i] | rest[i + 1] << 8
        if ret >= 0x0402 and read(ret - 2, 1)[0] == 0x20:
            to = int.from_bytes(read(ret - 1, 2), "little")
            out.append("  from $%04X %s: jsr $%04X %s" % (ret - 2, near(table, ret - 2), to, near(table, to)))
    return out


def main():
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__.strip())

    def read(addr, n):
        url = "http://%s/v1/machine:readmem?address=%04X&length=%d" % (sys.argv[1], addr, n)
        with urllib.request.urlopen(url, timeout=10) as r:
            return r.read()
    print("\n".join(report(read, labels(sys.argv[2]))))
    if len(sys.argv) == 4:
        with open(os.path.join(sys.argv[3], "hang.bin"), "wb") as f:
            for addr in range(0, 0x10000, 256):
                f.write(read(addr, 256))


if __name__ == "__main__":
    main()
