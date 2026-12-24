#!/usr/bin/env python3
"""c128.py - GeoUltra128's boot ROM and test screen in VICE's x128
(docs/design/C128.md, "Groundwork before 1.0").

VICE has neither the Ultimate's C128 cartridge nor its command interface,
so build/boot128.bin (bank 0 of build/geoultra128.crt) runs as a plain
32 KB external function ROM. Checked, with the display key at 40 and at 80
columns, with and without an REU, PAL and NTSC, VDC versions 0 to 2: the
text on both screens, read from their pixels with the character ROM; the
result block at RESULTS; that the REU's contents are as before. First the
.crt itself against the layout the firmware reads (c64_crt.cc). Then the
start after power-on, when BASIC ran before the Ultimate was ready. Last
the memory map decided for the system (switch128.s, a ROM of its own): the
switch to RAM block 0 and back.
The bank register, the cartridge's RAM and the command interface's answer
need the real C128: the checklists in C128.md.

Usage: tests/smoke/c128.py      (make test-c128)
Screens: build/harness/c128/<case>-vic.png and -vdc.png
"""
import contextlib
import os
import struct
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path[:0] = [os.path.join(ROOT, "tools"), os.path.join(ROOT, "tools", "dev", "harness")]
import localcfg                                             # noqa: E402
import vicemon                                              # noqa: E402
from screen128 import glyphs, read_text, save_bw            # noqa: E402

PORT = int(os.environ.get("C128_PORT", "6871"))
ROM = os.path.join(ROOT, "build", "boot128.bin")
CRT = os.path.join(ROOT, "build", "geoultra128.crt")
OUT = os.path.join(ROOT, "build", "harness", "c128")
BANK = 0x8000
REU_MB = 1024 * 1024
TIMEOUT = 60                    # seconds for a start (normally 1-3)

# probe128.s
RESULTS = 0x1C00
RESULTS_SIZE = 68
MAGIC = b"GU128"
CHECKS_ALL = 11
NOT_THERE = 0xFF
UCI_ID = 0xC9
TITLE = "GeoUltra128"
# switch128.s
SWITCH_ROM = os.path.join(ROOT, "build", "switch128.bin")
SWITCH_TESTS = 5
SWITCH_PAGES = 6

failed = 0


def check(title, got, want):
    global failed
    ok = got == want
    failed += not ok
    print("%s %s: %s%s" % ("pass" if ok else "FAIL", title, got,
                           "" if ok else ", expected %s" % (want,)), flush=True)


def expected(columns, video, vdc, reu, cycles):
    """The screen's rows for one case (40 columns wide). The cartridge's own
    RAM is not in VICE ("not here"); the ROM's rows are bank 0's."""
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
                              (11, "Ultimate:", "no command interface"),
                              (14, "Cartridge RAM:", "not here"),
                              (15, "RAM kept:", "not here"),
                              (16, "RAM, wrong:", "not here"),
                              (17, "ROM, wrong:", "1 MHz 0     2 MHz 0"),
                              (18, "ROM from C000:", "works"),
                              (19, "DMA, block 0:",
                               "works, %-5d cycles" % cycles if reu else "no REU"),
                              (20, "Common RAM:", "no matter for DMA" if reu else "no REU")):
        rows[row] = " " + label.ljust(15) + value
    rows[22] = " Ready."
    return rows


@contextlib.contextmanager
def x128(name, rom, options):
    """x128 with a function ROM, its monitor; ends with it."""
    log = open(os.path.join(OUT, name + ".log"), "w")
    vice = subprocess.Popen([localcfg.X128_HEADLESS, "-default", "+sound", "-sounddev", "dummy",
                             "-warp", "-binarymonitor", "-binarymonitoraddress",
                             "127.0.0.1:%d" % PORT, "-cartfrom", rom] + options,
                            stdout=log, stderr=subprocess.STDOUT)
    try:
        mon = vicemon.Vice(port=PORT)
        yield mon
        mon.quit()
        vice.wait(timeout=30)
    finally:
        if vice.poll() is None:
            vice.kill()
            vice.wait()


def wait_results(mon, magic, checks, timeout, bank="ram"):
    """The result block when all checks are done (or as it is after the
    time)."""
    deadline = time.time() + timeout
    while True:
        results = mon.mem_get(RESULTS, RESULTS + RESULTS_SIZE - 1, bank)
        if results[:6] == magic + bytes([checks]) or time.time() > deadline:
            return results
        mon.resume()
        time.sleep(0.2)


def run(name, chars, columns, video, vdc, reu_kb, reu_text, options):
    """One start of the ROM in x128, checked."""
    print("--- %s" % name, flush=True)
    args = ["-%dcol" % columns, "-VDCRevision", str(vdc)] + options
    image = os.path.join(OUT, "reu.bin")
    if reu_kb:
        before = os.urandom(4096) * (reu_kb // 4)
        # (another first byte in every 64 KB bank, so that they differ)
        before = b"".join(bytes([i // 65536]) + before[i + 1:i + 65536]
                          for i in range(0, len(before), 65536))
        open(image, "wb").write(before)
        args += ["-reu", "-reusize", str(reu_kb), "-reuimage", image, "-reuimagerw"]
    with x128(name, ROM, args) as mon:
        results = wait_results(mon, MAGIC, CHECKS_ALL, TIMEOUT)
        mon.resume()                    # the last line, then two frames more
        time.sleep(0.5)
        vic, vdcs = mon.screen_pixels(), mon.screen_pixels(vdc=True)
    save_bw(vic, os.path.join(OUT, name + "-vic.png"))
    save_bw(vdcs, os.path.join(OUT, name + "-vdc.png"))

    check("the checks all ran", (results[:5], results[5]), (MAGIC, CHECKS_ALL))
    cycles, = struct.unpack_from("<H", results, 62)
    want = expected(columns, video, vdc, reu_text, cycles)
    for screen, cols, margin in ((vic, 40, 0), (vdcs, 80, 20)):
        rows = read_text(screen, chars, cols, margin, TITLE)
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
    none = NOT_THERE
    check("results: no cartridge RAM", results[48:55].hex(), "000000" + "ff" * 4)
    check("results: ROM bank, wrong at 1 and 2 MHz, ROM from $C000", results[55:61].hex(),
          "00" * 5 + "0f")
    check("results: 8 KB by DMA to block 0", (results[61], 8192 <= cycles < 8200),
          (9, True) if reu_kb else (none, False))
    check("results: DMA to $C000, common RAM off and on", tuple(results[64:68]),
          (9, 6, 9, 6) if reu_kb else (none,) * 4)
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
    with x128("late", ROM, ["-40col"]) as mon:
        def ready():
            return wait_results(mon, MAGIC, CHECKS_ALL, TIMEOUT // 4)[5] == CHECKS_ALL
        check("the first start", ready(), True)
        mon.mem_set(RESULTS, bytes(RESULTS_SIZE), "ram")
        mon.mem_set(LATE_AT, LATE_START, "ram")
        mon.regs_set({"PC": LATE_AT})
        mon.resume()
        started = ready()
        check("started with an interrupt waiting", started, True)
        if not started:
            print("     PC $%04X" % mon.regs_get()["PC"])


def switch():
    """switch128.s: RAM block 0's kernal part seen through common RAM."""
    print("--- the memory map: block 0 behind common RAM, ROM at $C000", flush=True)
    with x128("switch", SWITCH_ROM, ["-40col"]) as mon:
        r = wait_results(mon, b"SW128", SWITCH_TESTS, TIMEOUT, "ram01")
    check("the tests all ran", r[:6], b"SW128" + bytes([SWITCH_TESTS]))
    check("the same address without and with the switch: block 1, block 0", (r[6], r[7]),
          (0xB1, 0xB0))
    check("block 0's code: program memory read wrong, pages written, in block 0 instead",
          (r[8], r[9], r[10]), (0, SWITCH_PAGES, 0))
    far, near = struct.unpack_from("<HH", r, 12)
    check("under interrupts: calls gone wrong, interrupts without block 1", (r[11], r[16]), (0, 0))
    check("interrupts came while switched, and while not (%d, %d)" % (far, near),
          (far > 10, near > 10), (True, True))
    check("ROM from $C000 only: its code ran, program memory read wrong, pages written",
          (r[17], r[18], r[19]), (0xC5, 0, SWITCH_PAGES))
    check("ROM from $C000 only: its page at $E000 read wrong", r[20], 0)
    check("cycles of a call: plain, switched", (r[21], r[22]), (12, 50))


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
    check("crt: every bank has the header, the way back and the vectors",
          [b for b, d in banks.items() if d[:0x20] + d[-6:] != rom[:0x20] + rom[-6:]], [])


def main():
    os.makedirs(OUT, exist_ok=True)
    chars = glyphs()
    check_crt()
    run("40col", chars, 40, "PAL", 2, 16384, "16 MB", ["-VDC64KB"])
    run("80col", chars, 80, "PAL", 0, 16384, "16 MB", ["-VDC16KB"])
    run("80col-ntsc", chars, 80, "NTSC", 1, 512, "512 KB", ["-ntsc", "-VDC16KB"])
    run("40col-noreu", chars, 40, "PAL", 2, 0, None, ["-VDC64KB"])
    late_start()
    switch()
    print("%s" % ("%d failed" % failed if failed else "all passed"))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
