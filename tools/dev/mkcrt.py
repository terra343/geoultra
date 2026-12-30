#!/usr/bin/env python3
"""Pack ROM banks into a cartridge image (.crt) for GeoUltra.

Usage: mkcrt.py [--c128] OUT.crt NAME BANK0.bin [FILE.bin ...]
                [--pattern N] [--pattern-at BANK,BANK...] [--image FILE]
                [--leave-empty]

Without --c128: a Megabyter (CRT type 86) with 8 KB banks for the C64.
With --c128: the Ultimate's C128 cartridge (C128 type 1, subtype 2), an
external function ROM with 32 KB banks at $8000-$FFFF (bank register
$DF7F; docs/reference/ARCHITECTURE.md "Cartridges").

Files larger than a bank fill several consecutive banks.

--pattern N appends N banks filled with the test pattern (byte 0 = bank
number, then (i ^ (i >> 8) ^ bank * 37) & 0xFF); --pattern-at puts it in
the banks named, and leaves out the banks between. With --c128 a pattern
bank has bank 0's first BANK_COMMON bytes and its vectors: the autostart
header and the way back to bank 0 (src/boot/boot128.s).

--image FILE (with --c128): the system image in the banks after the others,
in each bank's IMAGE_PARTS, clear of those common bytes, of the I/O area
($D000-$DFFF) and of the MMU's registers at $FF00 (src/boot/load128.s).

Its 8 KB banks with nothing in them are left out (mkimage.py, IMG_PARTS).

--leave-empty: banks with nothing in them ($FF) are not in the file; the
Ultimate leaves there what its memory held, so nothing may read them (the
boot ROM does not: mkimage.py, IMG_GAPS).

CRT layout from the VICE manual (crt format) and the Ultimate firmware's
c64_crt.cc: 64-byte header, then one CHIP packet per bank. That source
also gives the C128's: its own signature, type 1, the subtype at offset
$1A, and 32 KB banks when a CHIP packet is $8000 bytes long.
"""
import struct
import sys

from mkimage import BANK, empty_banks

LOAD_ADDRESS = 0x8000
BANK_COMMON = 0x20          # boot128.s, BANK_COMMON
VECTORS = 6
IMAGE_PARTS = ((0x8100, 0x4F00), (0xE000, 0x1F00))      # address, length; load128.s, ROM_PART
BANKS_C128 = 32             # firmware 3.14d's bank register has 5 bits


class Kind:
    """A cartridge type: signature, CRT version, type, subtype, the lines
    EXROM and GAME at the start, bank size."""

    def __init__(self, signature, version, hwtype, subtype, exrom, game, bank_size):
        self.signature = signature
        self.version = version
        self.hwtype = hwtype
        self.subtype = subtype
        self.exrom = exrom
        self.game = game
        self.bank_size = bank_size


# EXROM line 0 (active), GAME line 1 (inactive): 8K mode at start-up
MEGABYTER = Kind(b"C64 CARTRIDGE   ", 0x0100, 86, 0, 0, 1, 0x2000)
# Neither line pulled, or the C128 would start in 64 mode; a subtype needs
# CRT version 1.1
C128_ULTIMATE = Kind(b"C128 CARTRIDGE  ", 0x0101, 1, 2, 1, 1, 0x8000)


def header(kind, name):
    return (kind.signature
            + struct.pack(">IHHBBB", 0x40, kind.version, kind.hwtype, kind.exrom, kind.game,
                          kind.subtype)
            + bytes(5)
            + name.encode("ascii")[:32].ljust(32, b"\0"))


def chip(kind, bank, data):
    size = kind.bank_size
    data = data.ljust(size, b"\xff")
    if len(data) != size:
        sys.exit("bank %d larger than %d KB" % (bank, size // 1024))
    return b"CHIP" + struct.pack(">IHHHH", 0x10 + size, 0, bank, LOAD_ADDRESS, size) + data


def pattern(kind, bank):
    data = bytearray((i ^ (i >> 8) ^ bank * 37) & 0xFF for i in range(kind.bank_size))
    data[0] = bank
    return bytes(data)


def read_banks(kind, files):
    size = kind.bank_size
    banks = []
    for f in files:
        data = open(f, "rb").read()
        banks += [data[i:i + size] for i in range(0, max(len(data), 1), size)]
    return banks


def take_option(args, name):
    """The value of option NAME, taken out of ARGS; None without it."""
    if name not in args:
        return None
    i = args.index(name)
    value = args[i + 1]
    del args[i:i + 2]
    return value


def main(argv):
    args = argv[1:]
    leave = "--leave-empty" in args
    if leave:
        args.remove("--leave-empty")
    kind = MEGABYTER
    if "--c128" in args:
        args.remove("--c128")
        kind = C128_ULTIMATE
    count = int(take_option(args, "--pattern") or 0)
    places = take_option(args, "--pattern-at")
    image = take_option(args, "--image")
    if len(args) < 3:
        sys.exit(__doc__)
    out, name, files = args[0], args[1], args[2:]
    banks = dict(enumerate(read_banks(kind, files)))
    wanted = list(range(len(banks), len(banks) + count))
    wanted += [int(b) for b in places.split(",")] if places else []
    for b in wanted:
        if b in banks:
            sys.exit("bank %d is used twice" % b)
        banks[b] = pattern(kind, b)
        if kind is C128_ULTIMATE:
            banks[b] = (banks[0][:BANK_COMMON] + banks[b][BANK_COMMON:-VECTORS]
                        + banks[0][-VECTORS:])
    if image:
        data = open(image, "rb").read()
        empty = empty_banks(data)
        data = b"".join(data[n:n + BANK] for n in range(0, len(data), BANK) if n // BANK not in empty)
        while data:
            bank = bytearray(b"\xff" * kind.bank_size)
            bank[:BANK_COMMON], bank[-VECTORS:] = banks[0][:BANK_COMMON], banks[0][-VECTORS:]
            for at, length in IMAGE_PARTS:
                part, data = data[:length], data[length:]
                bank[at - LOAD_ADDRESS:at - LOAD_ADDRESS + len(part)] = part
            banks[max(banks) + 1] = bytes(bank)
        if kind is C128_ULTIMATE and max(banks) >= BANKS_C128:
            sys.exit("%s: %d banks, the cartridge has %d" % (image, max(banks) + 1, BANKS_C128))
        print("%s: %d of %d banks" % (out, max(banks) + 1, BANKS_C128))
    if leave:
        banks = {n: d for n, d in banks.items() if n == 0 or d.strip(b"\xff")}
    with open(out, "wb") as f:
        f.write(header(kind, name))
        for n in sorted(banks):
            f.write(chip(kind, n, banks[n]))


if __name__ == "__main__":
    main(sys.argv)
