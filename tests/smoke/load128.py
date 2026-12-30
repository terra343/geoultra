#!/usr/bin/env python3
"""build/geoultra128.crt from the C128's reset to the kernal's start, in a
6502 simulation (py65): x128 has not the Ultimate's cartridge, only a plain
function ROM of 32 KB. Modelled after the firmware's source and the results on
the user's C128 (docs/design/C128.md): the ROM banks ($DF7F), the MMU's
configuration ($FF00) and RAM blocks, the REU's DMA from what the CPU sees,
into the VIC-II's RAM block. Checked: the image is in the REU whole (the
empty stretches the cartridge file leaves out are filled), each part
at its address in its RAM block, and nowhere more than there; a start with any
ROM bank selected; a DMA that damages a byte is done again; no REU, and an
REU that keeps nothing or is smaller than 16 MB: a message, no start; the start
picture in the RAM of a VDC with 64 and with 16 KB, whole at the kernal's start.

Usage: tests/smoke/load128.py      (make test-c128)
"""
import os
import re
import struct
import sys

from py65.devices.mpu6502 import MPU

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CRT = os.path.join(ROOT, "build", "geoultra128.crt")
IMAGE = os.path.join(ROOT, "build", "k128", "image128")
SPLASH = os.path.join(ROOT, "build", "k128", "splash128")
IMG_REU, COLD_START = 0x020000, 0x4E80
STEPS = 3000000
failed = 0


def check(title, got, want=True):
    global failed
    failed += got != want
    print("%s %s%s" % ("pass" if got == want else "FAIL", title, "" if got == want else ": %r" % (got,)), flush=True)


def banks():
    data, out = open(CRT, "rb").read(), {}
    at = 0x40
    while at < len(data):
        _, size, kind, bank, load, length = struct.unpack(">4sIHHHH", data[at:at + 16])
        out[bank] = data[at + 16:at + 16 + length]
        at += size
    return out


class Machine:
    """The C128 as the loader sees it. REU: its size (0: none); spoil: numbers
    of the stashes whose first byte arrives wrong; keeps: False: never right;
    skip: the fetch that leaves a byte as it was; key: down from that read of the
    keyboard on (0: never)."""

    def __init__(self, rom, reu=1 << 24, bank=0, spoil=(), keeps=True, vdc=1 << 16, skip=0, key=0):
        self.skip, self.key, self.scans = skip, key, 0
        self.vdc, self.vreg, self.vat, self.vlast = bytearray(vdc), bytearray(64), 0, 0
        self.rom, self.bank, self.spoil, self.keeps = rom, bank, set(spoil), keeps
        self.ram = [bytearray(0x10000), bytearray(0x10000)]
        self.reu = bytearray(b"\x5A" * reu)                 # (what an earlier program left)
        self.io = bytearray(0x1000)
        self.config, self.mmuram = 0x2A, 0x04
        self.reg = bytearray(16)
        self.waiting = None
        self.stashes = self.verifies = self.fetches = self.reads = 0
        self.wrong_rom = 0

    def visible(self, a):
        """What the CPU (and the DMA) reads at A."""
        c = self.config
        if 0xFF00 <= a <= 0xFF04:
            return c
        if 0xD000 <= a < 0xE000 and not c & 1:
            return self.port(a)
        for lo, hi, bits in ((0x8000, 0xC000, c >> 2 & 3), (0xC000, 0x10000, c >> 4 & 3)):
            if lo <= a < hi and bits == 2:
                rom = self.rom.get(self.bank)
                return rom[a - 0x8000] if rom else 0xFF
            if lo <= a < hi and bits == 0:
                return 0                                    # (the C128's own ROMs)
        return self.ram[c >> 6 & 1 if a >= 0x0200 else 0][a]

    def port(self, a):
        if a in (0xD011, 0xD012):                           # the raster, PAL
            self.reads += 1
            line = self.reads // 2 % 312
            return (line >> 8) << 7 if a == 0xD011 else line & 0xFF
        if a == 0xDC01:
            self.scans += 1
            return 0x7F if self.key and self.scans >= self.key else 0xFF
        if a == 0xD600:
            return 0x81
        if a == 0xD601 and self.vat == 31:
            value = self.vdc[self.vpos() % len(self.vdc)]
            self.vstep()
            return value
        if 0xDF00 <= a <= 0xDF0A and self.reu:
            v = self.reg[a & 15]
            if a == 0xDF00:
                self.reg[0] &= 0x1F
            return v
        return 0xFF if 0xDE00 <= a else self.io[a - 0xD000]

    def vpos(self):
        return self.vreg[18] << 8 | self.vreg[19]

    def vstep(self):
        n = self.vpos() + 1 & 0xFFFF
        self.vreg[18], self.vreg[19] = n >> 8, n & 0xFF

    def vwrite(self, v):
        """The VDC's register self.vat: 31 a byte, 30 that byte V times more."""
        if self.vat in (30, 31):
            if self.vat == 31:
                self.vlast = v
            for _ in range(1 if self.vat == 31 else v or 256):
                self.vdc[self.vpos() % len(self.vdc)] = self.vlast
                self.vstep()
        else:
            self.vreg[self.vat] = v

    def dma(self, command, inside):
        c64, addr = self.reg[2] | self.reg[3] << 8, self.reg[4] | self.reg[5] << 8 | self.reg[6] << 16
        n = self.reg[7] | self.reg[8] << 8 or 0x10000
        kind, step = command & 3, 0 if self.reg[10] & 0x80 else 1     # (the C64's address fixed)
        if kind == 0:
            data = bytearray(self.visible(c64 + i * step) for i in range(n))
            self.stashes += 1
            if self.stashes in self.spoil or not self.keeps:
                data[0] ^= 1
            if len(self.reu) == 1 << 24:
                self.reu[addr:addr + n] = data
            else:                                           # (a smaller one: its banks come round again)
                for i, b in enumerate(data):
                    self.reu[(addr + i) % len(self.reu)] = b
        elif kind == 1:
            data = bytearray(self.reu[(addr + i) % len(self.reu)] for i in range(n))
            ram = self.ram[self.mmuram >> 6 & 1]
            self.fetches += 1
            if self.fetches == self.skip:                   # (seen on a real C128: one byte is not written)
                data[0x177] = ram[c64 + 0x177]
            ram[c64:c64 + n] = data
        else:
            self.verifies += 1
            same = all(self.visible(c64 + i * step) == self.reu[(addr + i) % len(self.reu)] for i in range(n))
            self.reg[0] |= 0x40 if same else 0x20

    def __getitem__(self, a):
        return self.visible(a)

    def __setitem__(self, a, v):
        if a == 0xFF00:
            self.config = v
            if self.waiting is not None:
                command, self.waiting = self.waiting, None
                self.dma(command, True)
            return
        if 0xD000 <= a < 0xE000 and not self.config & 1:
            self.io[a - 0xD000] = v
            if a == 0xD506:
                self.mmuram = v
            elif a == 0xD600:
                self.vat = v & 63
            elif a == 0xD601:
                self.vwrite(v)
            elif a == 0xDF7F:
                self.bank = v & 31
            elif 0xDF02 <= a <= 0xDF0A and self.reu:
                self.reg[a & 15] = v
            elif a == 0xDF01 and self.reu and v & 0x80:
                if v & 0x10:
                    self.dma(v, False)
                else:
                    self.waiting = v
            return
        self.ram[self.config >> 6 & 1 if a >= 0x0200 else 0][a] = v

    def run(self):
        """From the KERNAL's call of the cartridge to the kernal's start (True)
        or a loop that stays where it is."""
        cpu = MPU(memory=self, pc=0x8000)
        last = None
        for _ in range(STEPS):
            cpu.step()
            if cpu.pc == COLD_START and self.config == 0x7E:
                self.x = cpu.x
                return True
            if cpu.pc == last:
                return False
            last = cpu.pc
        return None

    def text(self):
        s = self.ram[0][0x0400:0x07E8]
        rows = ["".join(chr(b + 0x60 if 1 <= b <= 26 else b) for b in s[i:i + 40]).strip() for i in range(0, 1000, 40)]
        return " / ".join(r for r in rows if r)


def table():
    rows, reu = [], None
    for line in open(IMAGE + ".inc"):
        if m := re.match(r"\s+\.faraddr \$(\w+)", line):
            reu = int(m[1], 16)
        elif m := re.match(r"\s+\.word \$(\w+), \$(\w+)", line):
            rows.append((reu, int(m[1], 16), int(m[2], 16)))
        elif ".endmacro" in line:                           # (IMG_TABLE's; other tables follow)
            break
    return rows


def main():
    rom, image, rows = banks(), open(IMAGE + ".bin", "rb").read(), table()
    head, vectors = rom[0][:32], rom[0][-6:]
    check("every bank has the start and the vectors of bank 0",
          all(b[:32] == head and b[-6:] == vectors for b in rom.values()))
    check("32 banks at most, one after the other", sorted(rom) == list(range(len(rom))) and len(rom) <= 32)
    m = Machine(rom)
    check("the kernal is started", m.run())
    check("the image is in the REU whole", m.reu[IMG_REU:IMG_REU + len(image)] == image)
    check("nothing after it, before it only ReuSize's mark",
          (set(m.reu[1:IMG_REU]), set(m.reu[IMG_REU + len(image):])), ({0x5A}, {0x5A}))
    empty = sum(1 for n in range(0, len(image), 0x2000) if not image[n:n + 0x2000].strip(b"\xff"))
    check("the image's %d empty banks of 8 KB are not in the cartridge" % empty,
          len(rom) - 1 == -(-(len(image) - 0x2000 * empty) // 0x6E00))
    for i, (reu, at, n) in enumerate(rows):
        block = 0 if i in (len(rows) - 5, len(rows) - 4, len(rows) - 1) else 1
        check("part %d at $%04X in RAM block %d" % (i, at, block),
              m.ram[block][at:at + n] == image[reu - IMG_REU:reu - IMG_REU + n])
    check("the interrupts' page in block 0 too",
          m.ram[0][rows[-6][1]:rows[-6][1] + rows[-6][2]] == m.ram[1][rows[-6][1]:rows[-6][1] + rows[-6][2]])
    check("ROM bank 0 is selected again", m.bank, 0)
    clean = m.stashes
    for bank in (5, len(rom) - 1):
        m = Machine(rom, bank=bank)
        check("a start with ROM bank %d selected" % bank,
              m.run() is True and m.reu[IMG_REU:IMG_REU + len(image)] == image)
    for keep, screen in ((0x18, "80"), (0x10, "40")):        # (startpic.inc KEEP_MARK, PIC_KEEP)
        m = Machine(rom)
        m.ram[0][0x0120:0x0123] = bytes([0x47, 0xB8, keep])
        check("a restart in %s columns: the kernal is told, once" % screen,
              (m.run(), m.x & 0x18, m.ram[0][0x0120]), (True, keep, 0))
    m = Machine(rom)
    check("no restart: the display key decides", (m.run(), m.x & 0x18), (True, 0))
    m = Machine(rom, spoil=(1, 2, 9, clean))
    check("a damaged DMA is done again", m.run() is True and m.reu[IMG_REU:IMG_REU + len(image)] == image)
    want, names = open(SPLASH + ".raw", "rb").read(), dict(re.findall(r"(\w+) += (\d+)", open(SPLASH + ".inc").read()))
    n = {k: int(v) for k, v in names.items()}
    strips = open(SPLASH + ".bin", "rb").read()[n["PIC_STATUS"]:]
    size = n["STATUS_CELLS"] * n["STATUS_LINES"]

    def picture(mono, message):
        bits = bytearray(want[:16000])
        if mono:
            bits[n["PIC_LINE"]:n["PIC_LINE"] + 80] = b"\xff" * 80
        for y in range(n["STATUS_LINES"]):
            at, line = n["STATUS_ADDR"] + 80 * y, size * message + n["STATUS_CELLS"] * y
            bits[at:at + n["STATUS_CELLS"]] = strips[line:line + n["STATUS_CELLS"]]
        return bits
    for kb in (64, 16):
        m = Machine(rom, vdc=kb << 10)
        m.run()
        check("VDC with %d KB: the start picture, Starting" % kb, m.vdc[:16000] == picture(kb == 16, n["MSG_STARTING"]))
        check("VDC with %d KB: bitmap%s" % (kb, " and colours" if kb == 64 else ""),
              m.vreg[25] & 0xC0 == (0xC0 if kb == 64 else 0x80) and (kb == 16 or m.vdc[0x4000:0x47D0] == want[16000:]))
    for skip in (1 + 2, 1 + 2 * 512):                       # (ReuSize fetches once first)
        m = Machine(rom, skip=skip)
        check("a skipped byte in fetch %d: it waits" % skip, m.run(), None)
        check("the message: " + m.text(), "PHI2 edge recovery" in m.text())
        check("the picture says so", m.vdc[:16000] == picture(False, n["MSG_SKIPS"]))
        m = Machine(rom, skip=skip, key=2000)
        check("a key: started all the same", m.run())
    m = Machine(rom, reu=0)
    m.run()
    check("no REU: the picture says so", m.vdc[:16000] == picture(False, n["MSG_NO_REU"]))
    for title, args, word in (("no REU", dict(reu=0), "No REU found"),
                              ("an REU of 512 KB", dict(reu=1 << 19), "too small"),
                              ("an REU of 8 MB", dict(reu=1 << 23), "too small"),
                              ("an REU that keeps nothing", dict(keeps=False), "does not keep")):
        m = Machine(rom, **args)
        check("%s: it stays at a message" % title, m.run(), False)
        check("%s: the message: %s" % (title, m.text()), word in m.text())
    sys.exit(failed > 0)


if __name__ == "__main__":
    main()
