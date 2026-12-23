#!/usr/bin/env python3
"""c128.py - GeoUltra 128's boot ROM and test screen in VICE's x128
(docs/design/C128.md, "Groundwork before 1.0").

VICE has neither the Ultimate's C128 cartridge nor its command interface,
so build/boot128.bin (bank 0 of build/geoultra128.crt) runs as a plain
32 KB external function ROM. Checked, with the display key at 40 and at 80
columns, with and without an REU, PAL and NTSC, VDC versions 0 to 2: the
text on both screens, read from their pixels with the character ROM; the
result block at RESULTS; that the REU's contents are as before. First the
.crt itself against the layout the firmware reads (c64_crt.cc). Then the
start after power-on, when BASIC ran before the Ultimate was ready.
The bank register and the command interface's answer need the real C128:
the checklist in C128.md.

Usage: tests/smoke/c128.py      (make test-c128)
Screens: build/harness/c128/<case>-vic.png and -vdc.png
"""
import os
import struct
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tools", "dev", "harness")]
import localcfg                                             # noqa: E402
import vicemon                                              # noqa: E402

PORT = int(os.environ.get("C128_PORT", "6871"))
ROM = os.path.join(ROOT, "build", "boot128.bin")
CRT = os.path.join(ROOT, "build", "geoultra128.crt")
OUT = os.path.join(ROOT, "build", "harness", "c128")
BANK = 0x8000
REU_MB = 1024 * 1024
TIMEOUT = 60                    # seconds for a start (normally 1-3)

# probe128.s
RESULTS = 0x1C00
CHECKS_ALL = 6
NOT_THERE = 0xFF
UCI_ID = 0xC9
TITLE = "GeoUltra 128"

failed = 0


def check(title, got, want):
    global failed
    ok = got == want
    failed += not ok
    print("%s %s: %s%s" % ("pass" if ok else "FAIL", title, got,
                           "" if ok else ", expected %s" % (want,)), flush=True)


def glyphs():
    """8 bytes of pixels -> character, from the C128's character ROM as VICE
    has it: the upper/lower case sets of both halves (64 and 128 mode)."""
    near = os.path.join(os.path.dirname(os.path.dirname(localcfg.X128_HEADLESS)), "share", "vice")
    for d in (near, "/usr/share/vice", "/usr/local/share/vice", "/usr/lib/vice"):
        name = os.path.join(d, "C128", "chargen-390059-01.bin")
        if os.path.exists(name):
            break
    else:
        sys.exit("FAIL VICE's C128 character ROM not found")
    rom = open(name, "rb").read()
    out = {}
    for base in (0x0800, 0x1800):
        for code in range(0x7F, -1, -1):
            char = chr(code + 0x60) if 1 <= code <= 26 else chr(code)
            if 0x20 <= ord(char) < 0x7F:
                out[rom[base + code * 8:base + code * 8 + 8]] = char
    return out


def read_text(screen, chars, columns, margin):
    """The 25 rows of text in a screen's pixels; an unknown cell is ~. Where
    the text starts depends on the machine and the video standard: the
    title (row 1, column 1 after the margin) is looked for."""
    w, h, pix = screen
    ground = max(set(pix), key=pix.count)

    def cell(left, top, row, column):
        at = (top + row * 8) * w + left + column * 8
        return chars.get(bytes(sum((pix[at + y * w + x] != ground) << (7 - x) for x in range(8))
                               for y in range(8)), "~")

    def title(left, top):
        return all(cell(left, top, 1, margin + 1 + i) == c for i, c in enumerate(TITLE))

    for top in range(h - 200 + 1):
        for left in range(w - columns * 8 + 1):
            if title(left, top):
                return ["".join(cell(left, top, r, c) for c in range(columns)).rstrip()
                        for r in range(25)]
    return ["title not found in %d x %d pixels" % (w, h)] + [""] * 24


def save_png(screen, path):
    from PIL import Image
    w, h, pix = screen
    ground = max(set(pix), key=pix.count)
    Image.frombytes("L", (w, h), bytes(0 if p == ground else 255 for p in pix)).save(path)


def expected(columns, video, vdc, reu):
    """The screen's rows for one case (40 columns wide)."""
    source = open(os.path.join(ROOT, "Makefile")).read()
    version = ".".join(source.split("VERSION_%s = " % n)[1].split()[0]
                       for n in ("MAJOR", "MINOR", "PATCH"))
    rows = [""] * 25
    rows[1] = " " + TITLE
    rows[2] = " Cartridge test, version " + version
    for row, label, value in ((5, "Display key:", "%d columns" % columns),
                              (6, "Video:", video),
                              (7, "VDC:", "version %d" % vdc),
                              (8, "REU:", reu or "not found"),
                              (9, "Cartridge ROM:", "one bank (32 KB)"),
                              (10, "DMA from ROM:", "works" if reu else "no REU"),
                              (11, "Ultimate:", "no command interface")):
        rows[row] = " " + label.ljust(15) + value
    rows[14] = " Ready."
    return rows


def run(name, chars, columns, video, vdc, reu_kb, reu_text, options):
    """One start of the ROM in x128, checked."""
    print("--- %s" % name, flush=True)
    args = [localcfg.X128_HEADLESS, "-default", "+sound", "-sounddev", "dummy", "-warp",
            "-binarymonitor", "-binarymonitoraddress", "127.0.0.1:%d" % PORT,
            "-cartfrom", ROM, "-%dcol" % columns, "-VDCRevision", str(vdc)] + options
    image = os.path.join(OUT, "reu.bin")
    if reu_kb:
        before = os.urandom(4096) * (reu_kb // 4)
        # (another first byte in every 64 KB bank, so that they differ)
        before = b"".join(bytes([i // 65536]) + before[i + 1:i + 65536]
                          for i in range(0, len(before), 65536))
        open(image, "wb").write(before)
        args += ["-reu", "-reusize", str(reu_kb), "-reuimage", image, "-reuimagerw"]
    log = open(os.path.join(OUT, name + ".log"), "w")
    vice = subprocess.Popen(args, stdout=log, stderr=subprocess.STDOUT)
    try:
        mon = vicemon.Vice(port=PORT)
        deadline = time.time() + TIMEOUT
        while True:
            results = mon.mem_get(RESULTS, RESULTS + 47, "ram")
            if results[:5] == b"GU128" and results[5] == CHECKS_ALL:
                break
            if time.time() > deadline:
                break
            mon.resume()
            time.sleep(0.2)
        mon.resume()                    # the last line, then two frames more
        time.sleep(0.5)
        vic, vdcs = mon.screen_pixels(), mon.screen_pixels(vdc=True)
        mon.quit()
        vice.wait(timeout=30)
    finally:
        if vice.poll() is None:
            vice.kill()
            vice.wait()
    save_png(vic, os.path.join(OUT, name + "-vic.png"))
    save_png(vdcs, os.path.join(OUT, name + "-vdc.png"))

    check("the checks all ran", (results[:5], results[5]), (b"GU128", CHECKS_ALL))
    want = expected(columns, video, vdc, reu_text)
    for screen, cols, margin in ((vic, 40, 0), (vdcs, 80, 20)):
        rows = read_text(screen, chars, cols, margin)
        built = rows[3].strip()
        rows[3] = ""
        check("%d-column screen: build date" % cols,
              built.startswith("Built 20") and len(built) == 22, True)
        wrong = [(i, r) for i, r in enumerate(rows)
                 if r != ((" " * margin + want[i]) if want[i] else "")]
        check("%d-column screen: rows that differ" % cols, wrong, [])
    size = {16384: 8, 512: 3, 128: 1, 0: NOT_THERE}[reu_kb]
    check("results: 40 columns, PAL, VDC, REU, ROM banks, DMA",
          (results[6] >> 7, results[7], results[8], results[9], results[10], results[12]),
          (int(columns == 40), int(video == "PAL"), vdc, size, 0, 3 if reu_kb else NOT_THERE))
    check("results: no command interface", (results[13] != UCI_ID, results[16]), (True, 0))
    if reu_kb:
        after = open(image, "rb").read()
        check("the REU as before", after == before, True)
        os.remove(image)


# What the KERNAL's reset does with a cartridge that appears after BASIC
# ran (the user's C128, 2026-12-23): the VIC-II is not reset, so BASIC's
# raster interrupt is on and waiting, and JSRFAR's RTI allows interrupts.
LATE_AT = 0x0B00
LATE_START = bytes([
    0x78,                       # sei
    0xA2, 0xFB, 0x9A,           # ldx #$FB, txs
    0xA9, 0x00, 0x8D, 0x00, 0xFF,       # the KERNAL's configuration, I/O in
    0xA9, 0x1B, 0x8D, 0x11, 0xD0,       # raster line 48 ...
    0xA9, 0x30, 0x8D, 0x12, 0xD0,
    0xA9, 0xFF, 0x8D, 0x19, 0xD0,
    0xA9, 0x01, 0x8D, 0x1A, 0xD0,       # ... interrupts
    0xAD, 0x19, 0xD0, 0x10, 0xFB,       # wait until it does
    0xA9, 0x80, 0x48, 0xA9, 0x00, 0x48, # to $8000 ...
    0xA9, 0x20, 0x48,                   # ... with interrupts allowed
    0xA9, 0x2A, 0x8D, 0x00, 0xFF,       # the cartridge in (bank 8)
    0x40])                      # rti


def late_start():
    """The cartridge called with a VIC-II interrupt waiting."""
    print("--- after BASIC ran (power-on with the cartridge set)", flush=True)
    log = open(os.path.join(OUT, "late.log"), "w")
    vice = subprocess.Popen([localcfg.X128_HEADLESS, "-default", "+sound", "-sounddev", "dummy",
                             "-warp", "-binarymonitor", "-binarymonitoraddress",
                             "127.0.0.1:%d" % PORT, "-cartfrom", ROM, "-40col"],
                            stdout=log, stderr=subprocess.STDOUT)

    def ready(mon):
        deadline = time.time() + TIMEOUT // 4
        while time.time() < deadline:
            got = mon.mem_get(RESULTS, RESULTS + 5, "ram")
            if got == b"GU128" + bytes([CHECKS_ALL]):
                return True
            mon.resume()
            time.sleep(0.2)
        return False

    try:
        mon = vicemon.Vice(port=PORT)
        check("the first start", ready(mon), True)
        mon.mem_set(RESULTS, bytes(48), "ram")
        mon.mem_set(LATE_AT, LATE_START, "ram")
        mon.regs_set({"PC": LATE_AT})
        mon.resume()
        started = ready(mon)
        check("started with an interrupt waiting", started, True)
        if not started:
            print("     PC $%04X" % mon.regs_get()["PC"])
        mon.quit()
        vice.wait(timeout=30)
    finally:
        if vice.poll() is None:
            vice.kill()
            vice.wait()


def check_crt():
    """build/geoultra128.crt as the Ultimate's firmware reads it."""
    d = open(CRT, "rb").read()
    check("crt: signature", d[:16], b"C128 CARTRIDGE  ")
    size, _, kind, exrom, game, subtype = struct.unpack_from(">IHHBBB", d, 0x10)
    check("crt: header size, type, EXROM, GAME, subtype", (size, kind, exrom, game, subtype),
          (0x40, 1, 1, 1, 2))
    pos, banks = size, {}
    while pos < len(d):
        magic, length, _, bank, load, bytes_ = struct.unpack_from(">4sIHHHH", d, pos)
        if (magic, length, load, bytes_) != (b"CHIP", BANK + 16, BANK, BANK):
            break
        banks[bank] = d[pos + 16:pos + length]
        pos += length
    check("crt: read to its end", pos, len(d))
    check("crt: banks", sorted(banks), [0, 1, 2, 4, 8, 16, 31])
    rom = open(ROM, "rb").read()
    check("crt: bank 0 is boot128.bin", banks.get(0) == rom, True)
    check("autostart header", rom[6:10], b"\x01CBM")


def main():
    os.makedirs(OUT, exist_ok=True)
    chars = glyphs()
    check_crt()
    run("40col", chars, 40, "PAL", 2, 16384, "16 MB", ["-VDC64KB"])
    run("80col", chars, 80, "PAL", 0, 16384, "16 MB", ["-VDC16KB"])
    run("80col-ntsc", chars, 80, "NTSC", 1, 512, "512 KB", ["-ntsc", "-VDC16KB"])
    run("40col-noreu", chars, 40, "PAL", 2, 0, None, ["-VDC64KB"])
    late_start()
    print("%s" % ("%d failed" % failed if failed else "all passed"))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
