#!/usr/bin/env python3
"""GeoUltra Settings in VICE: the REU page (S6; the user's decisions of
2026-11-14; preu.s): the 16 x 16 grid of banks (system dark grey, the
engine orange, the legacy area yellow, the part not in use hatched:
dark grey on yellow, free white), the steppers from the defaults (4
slots, 512 KB, the print queue in all the area the slots leave), the
area's and the queue's steppers (reu=, spool=: never lent), then the
Tasks page (tasks=, legacy=, reumax=), with what does not fit refused
(the user's decisions of 2026-12-13). The banks from
tools/dev/harness/reumap.py.
VICE's drives are no REU drives: none on the map. Screens:
build/harness/gush/settings-s6*.png.
On the C128's kernal (GEOULTRA_KERNAL=kernal128): four tasks at most.
Usage: tests/settings/s6.py
"""
import os
import sys
import time
from pages import goto  # noqa: E402  (the groups and tabs)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT, harness, KEY_STUB  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "tests", "lang"))
from langvice import Lang  # noqa: E402  (a text on the screen)
import reumap  # noqa: E402  (tools/dev/harness: src/inc/reumap.inc)

PAGE_THEME, PAGE_REU, PAGE_TASKS = 0, 5, 12
GRID_ROW, GRID_CARD = 2, 12
STEP_Y = 156
SIZE_DN, SIZE_UP = (140 + 7, STEP_Y - 3), (200 + 7, STEP_Y - 3)
TASKS_UP = (286 + 7, 170 - 3)          # (the second row)
TASKS_DN = (256 + 7, 170 - 3)          # (TASKS_MINUS_X, preu.s)
STEP2_Y = 170
SPOOL_DN, SPOOL_UP = (140 + 7, STEP2_Y - 3), (200 + 7, STEP2_Y - 3)
SIDE_TOP, SIDE_ROW = 16, 16           # (settings.inc; from 16 since 2026-11-19)
THEME_Y, PART_Y, STYLE_Y = 36, 54, 72
SWATCH_X, INK_Y, PAPER_Y = 152, 83, 99
USE_XY, COPY_XY = (268, THEME_Y - 3), (302, THEME_Y - 3)
THEME_DN, PART_UP = (156, THEME_Y - 3), (242, PART_Y - 3)
NO_XY = (160 + 64, 110)
OK_XY = (90, 110)
COLOR_MATRIX = 0x8C00


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    k = labels(os.path.join(ROOT, "build", "desktop", "desktop.lbl"))
    s = labels(os.path.join(ROOT, "build", "settings", "settings.lbl"))
    kern = labels(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
    g = Gush("settings-s6", 6732, [])
    check = g.check
    v = g.v

    def sbyte(name, off=0):
        return v.mem_get(s[name] + off, s[name] + off)[0]

    def settle(t=3):
        time.sleep(t)
        v.ping()

    def call(routine, a, t=6):
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                   0x84, 0xA9, a, 0x4C, routine & 0xFF, routine >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        settle(t)

    def press(x, y, t=4):
        v.mem_set(0x3A, bytes([x & 0xFF, x >> 8, y]))
        v.mem_set(0x8505, b"\x00")
        pf = v.mem_get(0x39, 0x39)[0]
        v.mem_set(0x39, bytes([pf | 0x20]))
        v.resume()
        time.sleep(0.5)                             # (released, as a real
        v.ping()                                    # click: Drag waits
        for _ in range(60):                         # for it; the press taken
            if not v.mem_get(0x39, 0x39)[0] & 0x20:  # first: a release set
                break                               # before it lost the
            v.resume()                              # click in long runs, #37)
            time.sleep(0.25)
            v.ping()
        v.mem_set(0x8505, b"\x80")
        v.resume()
        settle(t)

    def ini():
        n = v.mem_get(s["iniLen"], s["iniLen"] + 1)
        n = n[0] | n[1] << 8
        return bytes(v.mem_get(s["iniText"], s["iniText"] + n - 1)) if n else b""

    def theme_text():
        n = v.mem_get(s["iniLen"], s["iniLen"] + 1)
        n = n[0] | n[1] << 8
        return bytes(v.mem_get(s["themeText"], s["themeText"] + n - 1)) if n else b""

    def settings_text():
        n = v.mem_get(s["iniLen"], s["iniLen"] + 1)       # (SETTINGS.INI's text in use)
        n = n[0] | n[1] << 8
        return bytes(v.mem_get(s["iniText"], s["iniText"] + n - 1)) if n else b""

    def cell(row, col):
        return v.mem_get(COLOR_MATRIX + row * 40 + col, COLOR_MATRIX + row * 40 + col)[0]

    try:
        fe = kern["ExtTable"] + 30                          # the desktop, as d13
        start = harness.TRAMPOLINE
        desk = 0x4F10
        code = [0x78, 0xA9, 0x30, 0x85, 0x01,
                0xA9, desk & 0xFF, 0x85, 0x02, 0xA9, desk >> 8, 0x85, 0x03,
                0xA9, 22, 0x20, fe & 0xFF, fe >> 8]
        end = start + len(code)
        code += [0x4C, end & 0xFF, end >> 8]
        v.resume()
        settle(5)
        jt = v.mem_get(0xC1C3, 0xC1C5)
        cid = v.checkpoint(jt[1] | jt[2] << 8, temporary=False)
        v.resume()
        v.wait_event(RESP_CHECKPOINT)
        v.delete_checkpoint(cid)
        v.mem_set(start, bytes(code))
        v.mem_set(desk, b"GeoUltra Desktop\0")
        v.regs_set({"PC": start})
        v.resume()
        settle(8)
        call(k["Settings"], 0, t=8)
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_REU, t=6)

        def bank(n):
            return cell(GRID_ROW + n // 16, GRID_CARD + n % 16)
        check("the REU page", sbyte("page"), PAGE_REU)
        L, E = reumap.LEGACY, reumap.LISTINGS

        def btn(name):
            """A stepper's button (preu.s: .word x, .byte y, width)."""
            d = v.mem_get(s[name], s[name] + 3)
            press((d[0] | d[1] << 8) + 7, d[2] + 5, t=3)

        def keys():
            lines = settings_text().split(b"\r\n")
            return sorted(l.decode() for l in lines if b"=" in l)

        screen = Lang.on(g)

        def drives(want):
            """WANT when the page says it beside the area's stepper."""
            at = screen.shown(want.encode(), 200, 320, STEP_Y - 10, STEP_Y + 3)
            return want if at else "not on the screen"

        check("banks: the system, its fonts and the engine's, drives free, 4 slots of 512 KB, the queue",
              (bank(0), bank(reumap.FONTS), bank(E), bank(100), bank(L + 31), bank(L + 32), bank(255)),
              (0xBB, 0xBB, 0xBB, 0x11, 0x77, 0xEE, 0xEE))
        check("the drives' share beside the area", drives("drives 7.3 MB"), "drives 7.3 MB")
        g.png("settings-s6")
        btn("BAreaDn")
        check("Area [-]: 5 MB (reu=5), the drives 8.3 MB, bank %d now the drives'" % L,
              (keys(), drives("drives 8.3 MB"), bank(L)), (["reu=5"], "drives 8.3 MB", 0x11))
        btn("BAreaDn")
        btn("BAreaDn")
        check("Area at 4 MB stays there (reu=4)", (keys(), drives("drives 9.3 MB")), (["reu=4"], "drives 9.3 MB"))
        btn("BAreaUp")
        btn("BAreaUp")
        check("Area back to 6 MB: reu= out", keys(), [])
        btn("BSpoolUp")
        btn("BSpoolUp")
        check("Queue [+]: 2 MB never lent, at most (spool=2048)", keys(), ["spool=2048"])
        for _ in range(3):
            btn("BSpoolDn")
        check("Queue [-] x 3: 256 KB (spool=256)", keys(), ["spool=256"])
        btn("BSpoolUp")
        btn("BSpoolUp")
        check("Queue back to 1 MB: spool= out", keys(), [])
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_TASKS, t=6)
        check("the Tasks page", sbyte("page"), PAGE_TASKS)
        g.png("settings-s6-tasks")
        if harness.C128:
            btn("BTasksUp")
            check("C128: four tasks at most", (keys(), sbyte("tasks")), ([], 4))
            btn("BTasksDn")
            btn("BTasksDn")
            check("C128: Tasks [-] x 2", keys(), ["tasks=2"])
            for _ in range(3):
                btn("BTasksUp")
            check("C128: Tasks [+] back to 4, no further", (keys(), sbyte("tasks")), ([], 4))
            sys.exit(0 if g.ok else 1)          # (finally: stopped)
        for _ in range(4):
            btn("BTasksUp")
        check("Tasks [+] to 8 (8 x 512 KB and the queue's 1 MB fit 6 MB)", keys(), ["tasks=8"])
        btn("BSizeUp")
        check("Own REU [+] with 8 tasks: 1 MB each would not fit, refused", keys(), ["tasks=8"])
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_REU, t=6)
        btn("BAreaDn")
        btn("BAreaDn")
        check("8 tasks: Area 5 MB fits, 4 MB is refused", keys(), ["reu=5", "tasks=8"])
        btn("BAreaUp")
        goto(press, lambda a: v.mem_get(a, a)[0], s, PAGE_TASKS, t=6)
        for _ in range(4):
            btn("BTasksDn")
        btn("BSizeUp")
        check("4 tasks, Own REU [+]: 1 MB (legacy=1024)", keys(), ["legacy=1024"])
        btn("BSizeUp")
        check("Own REU 2 MB x 4 would not fit 6 MB: refused", keys(), ["legacy=1024"])
        btn("BMaxDn")
        check("At most [-]: 1 MB (reumax=1024)", keys(), ["legacy=1024", "reumax=1024"])
        btn("BMaxDn")
        check("At most below the own REU: refused", keys(), ["legacy=1024", "reumax=1024"])
        btn("BSizeDn")
        btn("BMaxUp")
        check("Own REU 512 KB, At most 2 MB again: no keys", keys(), [])
    finally:
        g.stop()
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
