#!/usr/bin/env python3
"""Settings > System > Start > Screen on GeoUltra128 ([system] columns=, #167;
twoscreens.s StartMode), in x128 with an emulated Ultimate: the desktop comes up on the
screen set, whatever the display key says; without the key, or with a value unknown, on
the key's.
Usage: tests/uci/startscreen.py KEY VALUE [LANGUAGE]     KEY 40|80, VALUE 40|80|none|bad|click|safe|hold|both|empty
click: chosen on the Settings page and saved, then a fresh restart, which stays on the
screen in use; safe: columns=80 with CTRL held (safe.s: its test of the key made true);
hold: columns=80 with 4 held (twoscreens.s StartMode, likewise): 40; both: a line with 80
and one with 40 after it: the last counts; empty: "columns=" and Linux line ends, then 40
"""
import os
import shutil
import sys

import vicestick
import t1
from example import h1
from homes import shot

PAGE_START = 7
PAGE_LEFT = 90                                  # settings.inc
SCREEN_Y = 42 + 8 * 10 + 13 + 13                # pstart.s
PACK = os.path.join(vicestick.ROOT, "build", "packs128", "nl.gul")
FE_REBOOT = 28                                  # engine.inc; Y = 0: afresh
WIDE, NARROW = (1, 1, 0), (0, 0, 1)             # t1's state()


def main():
    key, value = int(sys.argv[1]), sys.argv[2]
    language = "".join("language=%s\r\n" % a for a in sys.argv[3:])
    del sys.argv[1:]
    root = vicestick.stick("startscreen-%d-%s%s" % (key, value, language[9:-2]))
    home = os.path.join(root, "Usb0", "GEOULTRA128")
    os.makedirs(home)
    ini = os.path.join(home, "SETTINGS.INI")
    line = {"none": "", "bad": "columns=wide\r\ncharset=en\r\n", "click": "", "safe": "columns=80\r\n", "hold": "columns=80\r\n",
            "both": "columns=80\r\ncolumns=40\r\n", "empty": "columns=\ncolumns=40\n"}.get(value, "columns=%s\r\n" % value)
    open(ini, "w", newline="").write("[geoultra]\r\nformat=1\r\n[system]\r\nversion=" + vicestick.version() + "\r\n" + language + line)
    if "nl" in language:
        os.makedirs(os.path.join(home, "lang"))
        shutil.copy(PACK, os.path.join(home, "lang"))
    vicestick.use128()
    at = {"40": 40, "80": 80, "hold": 40, "both": 40, "empty": 40}.get(value, key)
    title = "key %d, columns %s: " % (key, value)
    if value in ("safe", "hold"):
        b = open(os.path.join(vicestick.ROOT, "build", "system128.reu"), "rb").read()
        held = bytes.fromhex("A2FF8E00DC2904D0" if value == "safe" else "A2FF8E00DC2908F0")
        assert b.count(held) == 1
        image = root + ".reu"
        open(image, "wb").write(b.replace(held, held[:6] + b"\0" + held[7:]))
        h1.VIDEO.extend(["-reuimage", image])
    with h1.start(root, key) as v:
        d = t1.Tasks(v, at)
        up = h1.desktop(d, 40 if value == "safe" else 60)
        d.check(title + "the desktop, or its safe start message", up, value != "safe")
        d.on(2)
        d.check(title + "the screen", d.state(), WIDE if at == 80 else NARROW)
        right = v.mem_get(0x84BC, 0x84BD, t1.APP)
        d.check(title + "the mouse as far as the screen", right[0] | right[1] << 8, 639 if at == 80 else 319)
        if value == "click":
            desktop_labels = d.lbl
            d.call("Settings", s=6)
            lbl = d.lbl = t1.table("settings", "settings.lbl")
            for group in (24, 40, 56, 72, 88):
                for tab in range(4):
                    if d.byte("page") != PAGE_START:
                        d.click(40, group)
                        d.on(1)
                        d.click(v.mem_get(lbl["tabX"] + tab, lbl["tabX"] + tab, t1.APP)[0] + 8, 8)
                        d.on(1)
            d.check(title + "the Start page", d.byte("page"), PAGE_START)
            shot(v, "startscreen-page" + language[9:-2])
            for x in range(PAGE_LEFT + 156, PAGE_LEFT + 190, 3):          # "80"
                d.click(x, SCREEN_Y - 3)
                if d.byte("dirty"):
                    break
            shot(v, "startscreen-chosen")
            d.click(282, 187)                              # Save
            d.on(3)
            d.check(title + "saved", [x for x in open(ini).read().split() if x.startswith("columns")], ["columns=80"])
            v.mem_set(0x849B, bytes(2), t1.APP)
            d.call("FileEngine", before=(0xA0, 0, 0xA9, FE_REBOOT))
            d.lbl = desktop_labels
            d.check(title + "restarted: the desktop", h1.desktop(d), True)
            d.on(2)
            d.check(title + "restarted: the screen it was on", d.state(), NARROW)
        elif at == 40:
            shot(v, "startscreen-%d-%s%s" % (key, value, language[9:-2]))
        else:
            import screen128
            screen128.save_png(v.screen_pixels(vdc=True), os.path.join(vicestick.ROOT, "build", "uci", "startscreen-%d-%s.png" % (key, value)), True)
        return d.ok


if __name__ == "__main__":
    sys.exit(0 if main() else 1)
