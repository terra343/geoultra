#!/usr/bin/env python3
"""REU lent to a real program on the U64 (src/kernal/lend.s; the user's
decisions of 2026-12-13; tests/kernal/lend.py is the VICE counterpart,
which calls Lend itself). Here a program is started as the user would:
The Icon Editor from the test copy on drive C (FE_SELECT, then
GetFile; class "Icon Editor V2.0", not one of GeoUltra's own), so
StartAppl lends. Checked while it runs: ramExpSize 2 MB in all, the
lending table in REU bank 1 ($E980: slot 0's first bank and count), its
bank 8 (the first lent) landing on the pool's first physical bank and
its bank 7 on its own area's last, bank 32 refused, LendTop (what
hibernation saves). Small code runs through appMain in the cassette
buffer ($0340-$03FF), the program's own appMain put back after each.
The user's HIBERNAT.BIN is set aside first (a fresh start) and put back;
drive C must be a test copy (require_test_drives).
Usage: tests/kernal/lendu64.py [build/geoultra64.crt]
"""
import ftplib
import io
import os
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tests", "engine"))
from feu64 import U64  # noqa: E402

HOME = "/USB0/GEOULTRA/"
APPS = ("/c/Utilities/Y2K Gazette12-26/Icon Editor 2.0", "/c/Grafik/Icon Editor")      # English, German disk
CLASS = b"Icon Editor V2.0"
APP_MAIN, RAM_EXP_SIZE, FILE_HEADER, O_GHFNAME = 0x849B, 0x88C3, 0x8100, 0x4D
FE_SELECT, NAME = 21, 0x5100
CODE, DATA, DONE = 0x0340, 0x03C0, 0x03FF       # the cassette buffer
LEND_TABLE, SYS_BANK = 0xE980, 1
OWN, MAX = 8, 32                                # 512 KB own, 2 MB in all
SEEN = 32                                       # bytes compared per bank


def labels(path):
    out = {}
    for line in open(path):
        p = line.split()
        out.setdefault(p[2].lstrip("."), int(p[1], 16))
    return out


def main():
    crt = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "geoultra64.crt")
    kern = labels(os.path.join(ROOT, "build", os.environ.get("GEOULTRA_KERNAL", "kernal64") + ".lbl"))
    u = U64()
    u.require_test_drives("C")
    ok = True

    def check(title, got, want):
        nonlocal ok
        good = got == want
        ok = ok and good
        print("%s %s: %s" % ("pass" if good else "FAIL", title, got if good else "%s, expected %s" % (got, want)))

    def ftp():
        f = ftplib.FTP(u.ip, timeout=60)
        f.login()
        return f

    def get(name):
        out = io.BytesIO()
        try:
            f = ftp()
            f.retrbinary("RETR " + HOME + name, out.write)
            f.quit()
        except ftplib.error_perm:
            return None
        return out.getvalue()

    def put(name, data):
        f = ftp()
        if data is None:
            try:
                f.delete(HOME + name)
            except ftplib.error_perm:
                pass
        else:
            f.storbinary("STOR " + HOME + name, io.BytesIO(data))
        f.quit()

    def byte(name):
        return u.read(kern[name], 1)[0]

    def jsr(addr):
        return [0x20, addr & 0xFF, addr >> 8]

    def ldw(value, zp):
        return [0xA9, value & 0xFF, 0x85, zp, 0xA9, value >> 8, 0x85, zp + 1]

    def run(body, timeout=20):
        """BODY from appMain once (r0-r3 and the CPU port kept), then the
        running program's own appMain back; X after BODY at DATA+63."""
        old = u.read(APP_MAIN, 2)
        code = [0xA9, old[0], 0x8D, APP_MAIN & 0xFF, APP_MAIN >> 8,
                0xA9, old[1], 0x8D, (APP_MAIN + 1) & 0xFF, APP_MAIN >> 8]
        code += [0xA2, 7, 0xB5, 0x02, 0x48, 0xCA, 0x10, 0xFA]           # r0-r3 kept
        code += [0x08, 0x78, 0xA5, 0x01, 0x48, 0xA9, 0x30, 0x85, 0x01]  # as lend.py
        code += body
        code += [0x8E, (DONE - 1) & 0xFF, (DONE - 1) >> 8]
        code += [0x68, 0x85, 0x01, 0x28]
        code += [0xA2, 0, 0x68, 0x95, 0x02, 0xE8, 0xE0, 8, 0xD0, 0xF8]
        code += [0xA9, 1, 0x8D, DONE & 0xFF, DONE >> 8, 0x60]
        assert CODE + len(code) <= DATA, len(code)
        u.write(DONE, [0])
        u.write(CODE, bytes(code))
        u.write(APP_MAIN, [CODE & 0xFF, CODE >> 8])
        end = time.time() + timeout
        while u.read(DONE, 1)[0] != 1:
            if time.time() > end:
                raise TimeoutError("the appMain stub did not run")
            time.sleep(0.2)
        return u.read(DONE - 1, 1)[0]

    def ram(op, bank, addr, n, system=False):
        """StashRAM/FetchRAM (the program's banks) or SysRAMOp (physical)
        of n bytes at DATA; returns X."""
        body = ldw(DATA, 0x02) + ldw(addr, 0x04) + ldw(n, 0x06) + [0xA9, bank, 0x85, 0x08]
        if system:
            body += [0xA0, 0x90 if op == "stash" else 0x91] + jsr(kern["SysRAMOp"])
        else:
            body += jsr(kern["StashRAM" if op == "stash" else "FetchRAM"])
        return run(body)

    keep = get("HIBERNAT.BIN")
    try:
        put("HIBERNAT.BIN", None)
        u.boot(crt)
        time.sleep(20)
        first = byte("legacyFirst")
        pool = first + 4 * OWN
        check("the desktop runs, nothing lent: ramExpSize", u.read(RAM_EXP_SIZE, 1)[0], OWN)
        for app in APPS:
            x, _, _ = u.fe(FE_SELECT, s0=app, r1=NAME)
            if x == 0:
                break
        check("FE_SELECT %s" % app, x, 0)
        name = NAME
        code = [0xA9, 0x00, 0x8D, APP_MAIN & 0xFF, APP_MAIN >> 8, 0x8D, (APP_MAIN + 1) & 0xFF, APP_MAIN >> 8]
        code += ldw(name, 0x0E) + [0xA9, 0x00, 0x85, 0x02] + jsr(0xC208) + [0x60]     # GetFile
        u.write(0x5000, bytes(code))
        u.write(APP_MAIN, b"\x00\x50")
        time.sleep(10)
        check("Icon Editor runs (its class in fileHeader)",
              bytes(u.read(FILE_HEADER + O_GHFNAME, len(CLASS))), CLASS)
        check("it borrowed: ramExpSize 2 MB in all, lentBase the pool's first bank",
              (u.read(RAM_EXP_SIZE, 1)[0], byte("lentBase")), (MAX, pool))
        check("the lending table read", ram("fetch", SYS_BANK, LEND_TABLE, 16, system=True), 0)
        table = u.read(DATA, 16)
        check("lending table: slot 0 from the pool's first bank, %d banks" % (MAX - OWN),
              (table[0], table[8]), (pool, MAX - OWN))
        check("lending table: the other slots empty", bytes(table[1:8] + table[9:16]), bytes(14))
        pattern = bytes((i * 7 + 3) & 0xFF for i in range(SEEN))
        for bank, phys in ((OWN, pool), (OWN - 1, byte("legacyBase") + OWN - 1)):
            u.write(DATA, pattern)
            check("its bank %d stashed" % bank, ram("stash", bank, 0x2400, SEEN), 0)
            u.write(DATA, bytes(SEEN))
            ram("fetch", phys, 0x2400, SEEN, system=True)
            check("its bank %d is physical bank %d" % (bank, phys), bytes(u.read(DATA, SEEN)), pattern)
        check("its bank %d is past its REU: an error" % MAX, ram("fetch", MAX, 0, 1), 0x0D)
        check("LendTop: hibernation saves the slots' areas and the lent banks",
              run([0xA9, 4 * OWN] + jsr(kern["LendTop"]) + [0xAA]), 4 * OWN + MAX - OWN)
    finally:
        u.stop()                                    # (first: a running GeoUltra
        put("HIBERNAT.BIN", keep)                   # would save over it)
    print("lendu64: %s" % ("all passed" if ok else "FAILED"))
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
