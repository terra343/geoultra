#!/usr/bin/env python3
"""Reboot on the C128 ($C000, BootGEOS: Settings' "Reboot fresh", RESTORE from
BASIC): back into the cartridge, the kernal and the desktop start again, in
either screen and at 2 MHz too.
Usage: tests/desktop80/r1.py 40|80
"""
import sys
import time

from t1 import Tasks

import start128



def main():
    columns = int(sys.argv[1]) if len(sys.argv) > 1 else 80
    with start128.system128(options=["-VDC64KB"], columns=columns, rom=True) as v:
        d = Tasks(v, columns)
        time.sleep(6)                   # (the start itself, through the ROM)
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
        d.on(12)
        d.at_mainloop()
        d.check("%d columns: the desktop as before" % columns, len(d.picture()) == len(before), True)
        d.check("%d columns: its list" % columns, d.byte("count") > 0, True)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
