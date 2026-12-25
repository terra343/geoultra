#!/usr/bin/env python3
"""The information panel's comment (infobox.s, Wrap) and labels in x128: a
long comment is broken at spaces, after hyphens and inside a word too long
for a line, and no letter is lost; a value stays clear of a label longer
than its column (the German "Programm").
Needs build/samples/geoultra-samples-de.d81 (make samples).
Usage: tests/desktop80/i1.py [folder for pictures]
"""
import os
import sys

import w1
from t1 import DOWN, RETURN, Tasks, start128
from vicemon import RESP_CHECKPOINT
from w1 import APP, ROOT, table

sys.path.insert(0, os.path.join(ROOT, "samples"))
import shots128  # noqa: E402

# the header (its place on the disk) of the list's first four files, its new comment
COMMENTS = (
    ("spaces", 0x5F000, b"A comment of short words that goes over a few lines of the panel"),
    ("hyphens", 0x5F500, b"Programmierer-Handbuch-Beispieldokument-Sammlung-Probe mit Bindestrichen"),
    ("one word", 0x66900, b"Donaudampfschifffahrtsgesellschaftskapitaensmuetzenabzeichenverleihung"),
    ("95 letters", 0x57800, (b"abcdefghij klmnopqrstuvwxyz-" * 4)[:95]),
)
OVL_PANEL = 10


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else None
    img = bytearray(open(os.path.join(ROOT, "build", "samples", "geoultra-samples-de.d81"), "rb").read())
    for name, header, comment in COMMENTS:
        assert img[header + 2:header + 5] == b"\x03\x15\xbf", "the sample disk's files lie elsewhere now: " + name
        img[header + 0xA0:header + 0x100] = comment.ljust(96, b"\0")
    path = os.path.join(ROOT, "build", "samples", "i1-%d.d81" % os.getpid())
    open(path, "wb").write(img)
    reu = shots128.reu(path, 3)
    try:
        with start128.system128(options=["-VDC64KB", "-reuimage", reu], columns=80) as v:
            d = Tasks(v, 80)
            cid = v.checkpoint(d.kernal["LangFont"], temporary=False)
            v.resume()
            v.wait_event(RESP_CHECKPOINT, timeout=60)
            v.mem_set(shots128.GU_LANG, bytes([13]), APP)
            v.delete_checkpoint(cid)
            d.at_mainloop()
            d.picture()
            d.key(RETURN, 3)
            d.click(254, 22)                    # the toolbar's view: the panel
            d.picture()
            lbl = table("desktop80", "desktop.lbl")
            for name, _, comment in COMMENTS:
                # Read at the panel's end: later the clock's overlay may lie over comAt.
                end = v.checkpoint(lbl["PanelLine"] - 3, temporary=False)       # (its jmp Frame)
                d.key(DOWN, 0)
                v.events.clear()                # (the key's own stops are still in the queue)
                v.resume()
                while True:
                    v.wait_event(RESP_CHECKPOINT, timeout=60)
                    if v.regs_get()["PC"] == lbl["PanelLine"] - 3 and d.byte("curOvl") == OVL_PANEL:
                        break
                    v.resume()                  # (another overlay's code at this address)
                at = [n for n in v.mem_get(lbl["comAt"], lbl["comAt"] + 5, APP) if n]
                header = v.mem_get(0x8100, 0x81FF, APP)
                lines = [bytes(header[a:]).split(b"\0")[0] for a in at]
                v.delete_checkpoint(end)
                d.on(1)
                d.picture()
                if out:
                    w1.screen128.save_png(v.screen_pixels(vdc=True), os.path.join(out, "i1-%s.png" % name), True)
                got, want = b"".join(lines).replace(b" ", b""), comment.replace(b" ", b"")
                d.check("%s: every letter in the lines" % name, (at[:1], got), ([0xA0], want[:len(got)]))
                d.check("%s: to the end, or six lines" % name, len(lines) == 6 or got == want, True)
                d.check("%s: no line starts with a hyphen or a space" % name,
                        [n for n in lines if n[:1] in (b"-", b" ")], [])
    finally:
        os.remove(path)
        os.remove(reu)
    sys.exit(0 if d.ok else 1)


if __name__ == "__main__":
    main()
