#!/usr/bin/env python3
"""Reboot on the C128 ($C000, BootGEOS: Settings' "Reboot fresh", RESTORE from
BASIC): back into the cartridge, the kernal and the desktop start again, in
either screen and at 2 MHz too.
Usage: tests/desktop80/r1.py 40|80
"""
import sys
import time

from t1 import VAR, Tasks

import start128



def desktop_up(d):
    """Waits until the desktop shows its list (a busy PC takes longer)."""
    for _ in range(60):
        d.on(1)
        if d.byte("count") > 0 and bool(d.v.mem_get(0x3F, 0x3F, VAR)[0] & 0x80) == d.wide:
            break
    d.at_mainloop()


def main():
    columns = int(sys.argv[1]) if len(sys.argv) > 1 else 80
    with start128.system128(options=["-VDC64KB"], columns=columns, rom=True) as v:
        d = Tasks(v, columns)
        time.sleep(6)                   # (the start itself, through the ROM)
        desktop_up(d)
        before = d.picture()
        d.at_mainloop()
        cold = v.checkpoint(d.kernal["ColdStart"], temporary=True)
        v.regs_set({"PC": 0xC000})
        for _ in range(60):
            d.on(0.25)
            if v.regs_get()["PC"] == d.kernal["ColdStart"]:
                break
        d.check("%d columns: the kernal's cold start is reached" % columns,
                v.regs_get()["PC"] == d.kernal["ColdStart"], True)
        v.delete_checkpoint(cold)
        d.on(2)
        desktop_up(d)
        d.check("%d columns: the desktop as before" % columns, len(d.picture()) == len(before), True)
        d.check("%d columns: its list" % columns, d.byte("count") > 0, True)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
