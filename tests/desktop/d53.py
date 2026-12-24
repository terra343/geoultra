#!/usr/bin/env python3
"""A task's palette across task switches (issue #19; src/kernal/palette.s,
module 149, FE_PALETTE; task.s module 96 Switch, NewTask, FetchTo). VICE
has no palette control: checkpoints on palette.s PalUci (A = the command:
$52 SET_PALETTE, $54 RESET_PALETTE) show what would go to the Ultimate
and when. The desktop in /b, task 0:
1. FE_PALETTE with a palette: SET_PALETTE with it, taskPal set, the
   palette kept in REU bank 1 at $E800 (slot 0);
2. the popup, new task: RESET_PALETTE before the switch (task 0 away);
   task 1 starts with no palette of its own (taskPal 0; its desktop's
   start sends its own RESET_PALETTE: in VICE no theme has a palette);
3. the popup, back to task 0: no reset on the way (task 1 has none),
   SET_PALETTE on arrival with task 0's palette from the REU;
4. to task 1 again: RESET_PALETTE in task 0; then "close task" in task 1:
   back in task 0, SET_PALETTE again;
5. FE_PALETTE with 0 (the desktop's PalReset): RESET_PALETTE, taskPal 0;
   a new task 1 (its desktop's own reset only) and back: nothing sent.
Keys go straight into the kernal's key queue (the popup has its own
loop). Screens: build/harness/gush/desktop-d53*.png.
Usage: tests/desktop/d53.py
"""
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "gush"))
from gushvice import Gush, OUT, harness, KEY_STUB  # noqa: E402
from vicemon import RESP_CHECKPOINT  # noqa: E402

KEY_UP, KEY_DOWN, CR, KEY_STOP = 16, 17, 13, 22
SET, RESET = 0x52, 0x54
PAL_LEN, PAL_SLOTS = 48, 0xE800                    # (palette.s)
MOD = 149
FE_PALETTE = 40
YES_XY = (64 + 8 + 20, 32 + 72 + 8)                # (DEF_DB_POS at 64, 32; YES at card 1)
PAL_SRC, BUF = 0x7F40, 0x7F80                      # (free above GEOS's background screen)


def main():
    os.makedirs(OUT, exist_ok=True)
    k, kern = {}, {}
    for line in open(os.path.join(ROOT, "build", "desktop", "desktop.lbl")):
        p = line.split()
        k.setdefault(p[2].lstrip("."), int(p[1], 16))
    for line in open(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl")):
        p = line.split()
        kern.setdefault(p[2].lstrip("."), int(p[1], 16))
    g = Gush("desktop-d53", 6803, [])
    check = g.check
    v = g.v

    def settle(s=3):
        time.sleep(s)
        v.ping()

    def kbyte(name):
        return v.mem_get(kern[name], kern[name])[0]

    def call(routine, a, s=6):
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                   0x84, 0xA9, a, 0x4C, routine & 0xFF, routine >> 8]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()
        settle(s)

    def popup(s=3):
        v.mem_set(kern["taskReq"], b"\x80")
        v.resume()
        settle(s)

    def key(c, s=1.5, go=True):
        head = kbyte("qHead")
        v.mem_set(kern["keyQueue"] + head, bytes([c]))
        v.mem_set(kern["qHead"], bytes([(head + 1) & 15]))
        pf = v.mem_get(0x39, 0x39)[0]
        v.mem_set(0x39, bytes([pf | 0x80]))
        if go:
            v.resume()
            settle(s)

    def run(code, s=4):
        """CODE at $4F40 run from MainLoop (as call())."""
        v.mem_set(0x4F40, bytes(code + [0x60]))
        call(0x4F40, 0, s=s)

    def start_code(code):
        """CODE at $4F40 started from MainLoop (as call()), VICE left
        running (no ping: a checkpoint may come at once)."""
        v.mem_set(0x4F40, bytes(code + [0x60]))
        tick = k["ClockTick"]
        v.mem_set(KEY_STUB, bytes([0xA9, tick & 0xFF, 0x8D, 0x9B, 0x84, 0xA9, tick >> 8, 0x8D, 0x9C,
                                   0x84, 0x4C, 0x40, 0x4F]))
        v.mem_set(0x849B, bytes([KEY_STUB & 0xFF, KEY_STUB >> 8]))
        v.resume()

    def click(x, y):
        """A click, VICE left running."""
        v.mem_set(0x3A, bytes([x & 0xFF, x >> 8, y]))
        v.mem_set(0x8505, b"\x00")
        pf = v.mem_get(0x39, 0x39)[0]
        v.mem_set(0x39, bytes([pf | 0x20]))
        v.resume()

    def choose():
        """RETURN into the popup, VICE left running."""
        key(CR, go=False)
        v.resume()

    fe = kern["ExtTable"] + 30                              # (FileEngine)

    def fe_palette(addr):
        return [0xA9, addr & 0xFF, 0x85, 0x02, 0xA9, addr >> 8, 0x85, 0x03,
                0xA9, FE_PALETTE, 0x20, fe & 0xFF, fe >> 8]

    def slot(n):
        """Slot n's kept palette, read from REU bank 1 (SysRAMOp)."""
        a = PAL_SLOTS + n * PAL_LEN
        ram = kern["SysRAMOp"]
        run([0xA9, BUF & 0xFF, 0x85, 0x02, 0xA9, BUF >> 8, 0x85, 0x03,
             0xA9, a & 0xFF, 0x85, 0x04, 0xA9, a >> 8, 0x85, 0x05,
             0xA9, PAL_LEN, 0x85, 0x06, 0xA9, 0, 0x85, 0x07, 0xA9, 1, 0x85, 0x08,
             0xA0, 0x91, 0x20, ram & 0xFF, ram >> 8], s=2)
        return bytes(v.mem_get(BUF, BUF + PAL_LEN - 1))

    def sent(go, timeout=30):
        """What PalUci gets while go() runs on: a list of (command, the
        task then, its palette bytes), module 149's stops only (the slot
        is shared), until nothing more comes for a few seconds."""
        out = []
        cid = v.checkpoint(kern["PalUci"], temporary=False)
        go()
        wait = timeout
        while True:
            try:
                v.wait_event(RESP_CHECKPOINT, timeout=wait)
            except Exception:
                break
            if kbyte("ovCur") == MOD:
                regs = v.regs_get()
                pd = kern["palData"]
                out.append((regs["A"], kbyte("taskCur"), bytes(v.mem_get(pd + 2, pd + 1 + PAL_LEN))))
            v.resume()
            wait = 6
        v.ping()
        v.delete_checkpoint(cid)
        v.resume()
        settle(2)
        return out

    try:
        start = harness.TRAMPOLINE
        nm, desk = 0x4F00, 0x4F10
        code = [0x78, 0xA9, 0x30, 0x85, 0x01,
                0xA9, nm & 0xFF, 0x85, 0x02, 0xA9, nm >> 8, 0x85, 0x03,
                0xA9, 11, 0x20, fe & 0xFF, fe >> 8,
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
        v.mem_set(nm, b"/b\0")
        v.mem_set(desk, b"GeoUltra Desktop\0")
        v.regs_set({"PC": start})
        v.resume()
        settle(8)

        pal = bytes((i * 37 + 11) & 0xFF for i in range(PAL_LEN))     # (any 48)
        v.mem_set(PAL_SRC, pal)
        check("task 0", kbyte("taskCur"), 0)

        # 1. FE_PALETTE with a palette
        got = sent(lambda: start_code(fe_palette(PAL_SRC)))
        check("FE_PALETTE: SET_PALETTE with it, in task 0", got, [(SET, 0, pal)])
        check("taskPal set", kbyte("taskPal") != 0, True)
        check("kept in REU bank 1, slot 0", slot(0), pal)

        # 2. new task
        popup()
        key(KEY_DOWN)
        got = sent(choose, timeout=20)
        check("new task: RESET_PALETTE before it, in task 0 (then the new desktop's own, task 1)",
              [(c, t) for c, t, _ in got], [(RESET, 0), (RESET, 1)])
        settle(8)
        check("task 1: no palette of its own", (kbyte("taskCur"), kbyte("taskPal")), (1, 0))

        # 3. back to task 0
        popup()
        key(KEY_UP)
        got = sent(choose, timeout=20)
        check("to task 0: only SET_PALETTE on arrival, with its palette",
              got, [(SET, 0, pal)])
        g.png("desktop-d53")

        # 4. to task 1 again, then close it there
        popup()
        key(KEY_DOWN)
        got = sent(choose, timeout=20)
        check("to task 1: RESET_PALETTE in task 0", [(c, t) for c, t, _ in got], [(RESET, 0)])
        check("task 1", kbyte("taskCur"), 1)
        popup()
        key(KEY_DOWN)
        key(KEY_DOWN)
        key(CR, s=5)                                        # close task: asks
        got = sent(lambda: click(*YES_XY), timeout=20)
        check("close task 1: back in task 0, SET_PALETTE again",
              got, [(SET, 0, pal)])
        settle(4)
        check("task 0", kbyte("taskCur"), 0)

        # 5. the palette given up, then a switch sends nothing
        got = sent(lambda: start_code(fe_palette(0)))
        check("FE_PALETTE 0: RESET_PALETTE, taskPal cleared",
              ([c for c, _, _ in got], kbyte("taskPal")), ([RESET], 0))
        popup()
        key(KEY_DOWN)
        got = sent(choose, timeout=20)
        settle(6)
        check("new task without a palette: only the new desktop's own reset",
              [(c, t) for c, t, _ in got], [(RESET, 1)])
        popup()
        key(KEY_UP)
        got = sent(choose, timeout=20)
        check("back to task 0: nothing sent", (got, kbyte("taskCur")), ([], 0))
    finally:
        g.stop()
    print("d53: all passed" if g.ok else "d53: FAILED")
    sys.exit(0 if g.ok else 1)


if __name__ == "__main__":
    main()
