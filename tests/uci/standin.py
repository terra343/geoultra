#!/usr/bin/env python3
"""A stand-in for the Ultimate 64: its REST interface and FTP server on
127.0.0.1, with VICE's x64sc and an emulated Ultimate behind them
(vicestick.py). The U64 tests (tests/*/*u64.py) run against it unchanged.

Usage: tests/uci/standin.py [--keep] [--real] [--40 | --80] NAME TEST.py [arguments]
NAME: the stick, build/uci/NAME (--keep: as the last run left it). It runs
in a network of its own (unshare -rn): ports 80 and 21 are free there and
no real machine can be reached.

--40, --80: x128 with GeoUltra128 (build/system128.reu) in 40 or 80 columns in
place of the U64. The test is the same one, read with its paths and labels
changed to the C128's (Translate): the home folder GEOULTRA128, kernal128, a
place of the information page that has code there.
Only for tests that go by the file engine, not by the 40-column screen.

What the tests use is there: machine:readmem, writemem, reboot, reset;
runners:run_crt, run_prg; the Cartridge setting. Another request gets a 501
and is named on the screen. VICE runs in warp mode;
--real: at a C64's own speed, for a test in which something comes late
(homeu64.py: the stick).
"""
import http.server
import importlib.machinery
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import threading
import time
import urllib.parse

import vicestick
from vicestick import BIN, ROOT, options, stick

import localcfg  # noqa: E402  (tools)
import vicemon  # noqa: E402  (tools/dev/harness)
from w1 import APP  # noqa: E402  (tests/desktop80)

PORT = 6910


def real(root, path):
    """The PC's path of PATH on the stick, upper and lower case the same."""
    out = root
    for part in [p for p in path.split("/") if p not in ("", ".")]:
        if part == "..":
            raise ValueError(path)
        if os.path.isdir(out) and not os.path.exists(os.path.join(out, part)):
            part = next((n for n in os.listdir(out) if n.lower() == part.lower()), part)
        out = os.path.join(out, part)
    return out


class Machine:
    """x64sc; one request at a time, running again after each."""
    warp = ["-warp"]

    def __init__(self, root):
        self.root, self.lock, self.proc, self.v = root, threading.RLock(), None, None
        self.cartridge = ""
        self.log = open(root + ".vice.log", "w")
        threading.Thread(target=self.pulse, daemon=True).start()

    def pulse(self):
        """VICE told to go on twice a second. A request that came while the
        program did something (a new task, a session saved: probably their
        large REU transfers) left it standing until the next request, and a
        test that only waited saw nothing happen (hibtasku64.py, 2026-12-25)."""
        while True:
            time.sleep(0.5)
            with self.lock:
                if self.proc and self.v:
                    try:
                        self.v.resume()
                    except OSError:
                        pass                    # (VICE has just ended)

    def start(self, crt=None, prg=None):
        with self.lock:
            self.stop()
            cmd = [os.path.join(BIN, "x64sc"), "-default", "+sound", "-sounddev", "dummy", *self.warp,
                   "-binarymonitor", "-binarymonitoraddress", "127.0.0.1:%d" % PORT,
                   "-reu", "-reusize", "16384", *options(self.root)]
            if crt:
                cmd += ["-cartcrt", crt]
            if prg:                     # (in warp mode always: BASIC's LOAD)
                cmd += ["-warp"] if not self.warp else []
                cmd += ["-autostartprgmode", "1", "-autostart", prg]
            self.proc = subprocess.Popen(cmd, stdout=self.log, stderr=subprocess.STDOUT)
            self.v = vicemon.Vice(port=PORT)
            self.v.resume()

    def stop(self):
        if self.proc:
            self.proc.kill()
            self.proc.wait()
            self.proc = self.v = None

    # (Each start is a new VICE with an empty REU: a test that fills it with
    # one program for the next one, homeu64.py's noise, sees no noise here.)
    def reboot(self):
        crt = real(self.root, "/Flash/carts/" + self.cartridge) if self.cartridge else None
        self.start(crt if crt and os.path.isfile(crt) else None)

    @staticmethod
    def parts(addr, n):
        """(address, length, bank): the I/O area apart, RAM elsewhere."""
        while n:
            end = 0xD000 if addr < 0xD000 else 0xE000 if addr < 0xE000 else 0x10000
            size = min(n, end - addr)
            yield addr, size, "io" if end == 0xE000 else "ram"
            addr, n = (addr + size) & 0xFFFF, n - size

    def read(self, addr, n):
        with self.lock:
            out = b"".join(bytes(self.v.mem_get(a, a + s - 1, b)) for a, s, b in self.parts(addr, n))
            self.v.resume()
            return out

    def write(self, addr, data):
        with self.lock:
            for a, s, b in self.parts(addr, len(data)):
                self.v.mem_set(a, data[:s], b)
                data = data[s:]
            self.v.resume()


class Machine128(Machine):
    """x128; a cartridge sent or set starts GeoUltra128 (the build here)."""
    columns = 40

    def start(self, crt=None, prg=None):
        with self.lock:
            self.stop()
            if prg:
                raise SystemExit("standin.py: no run_prg on the C128")
            if not crt:
                return
            build = os.path.join(ROOT, "build")
            self.proc = subprocess.Popen(
                [os.path.join(BIN, "x128"), "-default", "+sound", "-sounddev", "dummy", *self.warp,
                 "-binarymonitor", "-binarymonitoraddress", "127.0.0.1:%d" % PORT, "-VDC64KB",
                 "-%dcol" % self.columns, "-reu", "-reusize", "16384",
                 "-reuimage", os.path.join(build, "system128.reu"),
                 "-cartfrom", os.path.join(build, "load128.bin"), *options(self.root)],
                stdout=self.log, stderr=subprocess.STDOUT)
            self.v = vicemon.Vice(port=PORT)
            self.v.resume()

    def write(self, addr, data):
        """GeoUltra128 calls through a vector (appMain) by reading its two bytes one
        after the other, interrupts off (gate128.s CallOut). Written between them, as
        only a test can, it gets half of each address and a "System error" box
        (hibmoveu64.py, 1 run in 15, 2026-12-30): first past it."""
        with self.lock:
            with open(os.path.join(ROOT, "build", "kernal128.lbl")) as f:
                first, last = (int(re.search(r"^al (\w+) \.%s$" % n, text, re.M).group(1), 16)
                               for text in (f.read(),) for n in ("CallOut", "CallOutAX"))
            self.v.ping()                           # (it stands still from here on)
            for _ in range(100):
                if not first <= self.v.regs_get()["PC"] < last:
                    break
                print("stand-in: past CallOut before the write", file=self.log, flush=True)
                self.v.advance(1)
            super().write(addr, data)

    @staticmethod
    def parts(addr, n):
        for a, s, bank in Machine.parts(addr, n):   # (block 1: the applications')
            yield a, s, APP if bank == "ram" else bank


class Translate(importlib.machinery.SourceFileLoader):
    """A U64 test's source for the C128."""
    def get_data(self, path):
        data = super().get_data(path)
        if not path.endswith(".py"):
            raise OSError                           # (no .pyc of either kind)
        data = re.sub(rb"(?i)(/(?:usb0|sd)/geoultra)(?!128)", rb"\g<1>128", data)
        data = data.replace(b"0xC0A0", b"0x02D0")       # (free on the C64; gushvice.py KEY_STUB)
        return data.replace(b'"kernal64"', b'"kernal128"')

    def set_data(self, path, data, **kwargs):
        pass


def run128(test, args):
    """TEST.py as the main program, with the tests' modules, for the C128."""
    folder = os.path.dirname(os.path.abspath(test))
    sys.path[:0] = [folder, os.path.join(ROOT, "tests", "engine")]
    sys.path_hooks.insert(0, importlib.machinery.FileFinder.path_hook((Translate, [".py"])))
    sys.path_importer_cache.clear()
    sys.argv = [test, *args]
    code = compile(Translate("__main__", test).get_data(os.path.abspath(test)), test, "exec")
    exec(code, {"__name__": "__main__", "__file__": os.path.abspath(test)})


class Rest(http.server.BaseHTTPRequestHandler):
    machine = None

    def log_message(self, *args):
        pass

    def answer(self, data=b"{ \"errors\" : [  ] }", code=200):
        self.send_response(code)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def handle_one(self):
        m, url = self.machine, urllib.parse.urlsplit(self.path)
        path = urllib.parse.unquote(url.path)
        q = dict(urllib.parse.parse_qsl(url.query, keep_blank_values=True))
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        if path == "/v1/machine:readmem":
            return self.answer(m.read(int(q["address"], 16), int(q.get("length", 256))))
        if path == "/v1/machine:writemem":
            m.write(int(q["address"], 16), body or bytes.fromhex(q.get("data", "")))
        elif path in ("/v1/machine:reboot", "/v1/machine:reset"):
            m.reboot()
        elif path in ("/v1/runners:run_crt", "/v1/runners:run_prg"):
            kind = path[-3:]
            name = m.root + ".sent." + kind
            with open(name, "wb") as f:
                f.write(body)
            m.start(**{kind: name})
        elif path.startswith("/v1/configs/") and path.endswith("/Cartridge"):
            if self.command == "GET":
                return self.answer(json.dumps({"C64 and Cartridge Settings": {
                    "Cartridge": {"current": m.cartridge}}}).encode())
            m.cartridge = q["value"]
        else:
            print("stand-in: not there: %s %s" % (self.command, self.path), flush=True)
            return self.answer(b"{}", 501)
        return self.answer()

    do_GET = do_PUT = do_POST = handle_one


def ftp_client(conn, root):
    """One FTP session (passive mode only), as curl uses it."""
    f, cwd, data, old = conn.makefile("rwb", 0), "/", None, None

    def say(text):
        f.write(text.encode("latin1") + b"\r\n")

    def full(arg):
        return arg if arg.startswith("/") else cwd.rstrip("/") + "/" + arg

    def send(get):
        say("150 here it comes")
        c, _ = data.accept()
        with c:
            get(c)
        data.close()
        say("226 done")

    def store(c, name, mode):
        with open(name, mode) as out:
            while part := c.recv(65536):
                out.write(part)

    def listing(folder, names):
        lines = []
        for n in sorted(os.listdir(folder)):
            if n.startswith("."):         # the firmware's FTP leaves them out too
                continue
            st, d = os.stat(os.path.join(folder, n)), os.path.isdir(os.path.join(folder, n))
            lines.append(n if names else "%s 1 user ftp %d %s %s" % (
                "drwxrwxrwx" if d else "-rw-rw-rw-", st.st_size,
                time.strftime("%b %d %H:%M", time.localtime(st.st_mtime)), n))
        return "".join(x + "\r\n" for x in lines).encode("latin1")

    say("220 stand-in")
    for line in f:
        cmd, _, arg = line.decode("latin1").rstrip("\r\n").partition(" ")
        cmd = cmd.upper()
        path = real(root, full(arg)) if arg else real(root, cwd)
        try:
            if cmd in ("USER", "PASS", "TYPE", "OPTS", "NOOP"):
                say("331 go on" if cmd == "USER" else "230 ok" if cmd == "PASS" else "200 ok")
            elif cmd == "PWD":
                say('257 "%s"' % cwd)
            elif cmd == "CWD":
                if not os.path.isdir(path):
                    raise FileNotFoundError
                cwd = full(arg)
                say("250 ok")
            elif cmd == "PASV":
                data = socket.create_server(("127.0.0.1", 0))
                p = data.getsockname()[1]
                say("227 passive (127,0,0,1,%d,%d)" % (p >> 8, p & 255))
            elif cmd in ("LIST", "NLST", "MLSD"):
                args = [a for a in arg.split() if not a.startswith("-")]
                text = listing(real(root, full(args[0])) if args else real(root, cwd), cmd == "NLST")
                send(lambda c: c.sendall(text))
            elif cmd == "RETR":
                content = open(path, "rb").read()
                send(lambda c: c.sendall(content))
            elif cmd in ("STOR", "APPE"):
                if not os.path.isdir(os.path.dirname(path)):
                    raise FileNotFoundError
                send(lambda c: store(c, path, "wb" if cmd == "STOR" else "ab"))
            elif cmd == "SIZE":
                say("213 %d" % os.path.getsize(path))
            elif cmd in ("MKD", "RMD", "DELE"):
                {"MKD": os.mkdir, "RMD": os.rmdir, "DELE": os.remove}[cmd](path)
                say("257 made" if cmd == "MKD" else "250 ok")
            elif cmd == "RNFR":
                old = path if os.path.exists(path) else None
                say("350 to?" if old else "550 not there")
            elif cmd == "RNTO":
                os.rename(old, path)
                say("250 ok")
            elif cmd == "QUIT":
                say("221 bye")
                break
            else:
                say("502 not there")
        except (OSError, TypeError, ValueError):
            say("550 failed")
    conn.close()


def ftp(root):
    server = socket.create_server(("127.0.0.1", 21))
    while True:
        conn, _ = server.accept()
        threading.Thread(target=ftp_client, args=(conn, root), daemon=True).start()


def version():
    """GeoUltra's version, which it stamps into a SETTINGS.INI without it."""
    with open(os.path.join(ROOT, "Makefile")) as f:
        text = f.read()
    return ".".join(re.search(r"^VERSION_%s\s*=\s*(\d+)" % part, text, re.M).group(1)
                    for part in ("MAJOR", "MINOR", "PATCH"))


def fill(home):
    """The home folder as the tests expect it on the user's U64: GEOS disks
    (the user's own, GEOS_DEV; copies) on A and B, and a DNP."""
    test = os.path.join(home, "test")
    for name, src in (("GEOS64.D81", "GEOS64.D81"), ("geopub.d64", "GEOS64.D64"),
                      ("neos.d64", "neos-mouse-driver-for-geos.d64")):
        shutil.copyfile(os.path.join(localcfg.GEOS_DEV, src), os.path.join(test, name))
    apps = os.path.join(os.path.dirname(ROOT), "geoultra", "private", "geoultra-apps.dnp")
    if os.path.exists(apps):
        shutil.copyfile(apps, os.path.join(test, "geoultra-apps.dnp"))
    # As GeoUltra writes it. The DNP (128 banks) is not mounted: with reu=6 the
    # drives have 117, and a test that mounts something would drop its line.
    with open(os.path.join(home, "MOUNTS.INI"), "w", newline="") as f:
        f.write("[geoultra]\r\nformat=1\r\n[drives]\r\nA=/USB0/%s/test/GEOS64.D81\r\n"
                "B=/USB0/%s/test/neos.d64\r\n" % ((os.path.basename(home),) * 2))
    with open(os.path.join(home, "SETTINGS.INI"), "w", newline="") as f:
        f.write("[geoultra]\r\nformat=1\r\n[system]\r\nversion=%s\r\n" % version())


def main(args):
    if args[0] == "--run128":
        return run128(args[1], args[2:])
    if os.environ.get("STANDIN") != "1":        # a network of its own
        vicestick.look()
        os.environ["STANDIN"] = "1"
        os.execvp("unshare", ["unshare", "-rn", "sh", "-c", 'ip link set lo up; exec "$@"', "sh",
                              sys.executable, os.path.abspath(__file__), *args])
    keep = args[0] == "--keep"
    args = args[1:] if keep else args
    if args[0] == "--real":
        Machine.warp = []
        args = args[1:]
    columns = int(args.pop(0)[2:]) if args[0] in ("--40", "--80") else 0
    home = "GEOULTRA128" if columns else "GEOULTRA"
    root = os.path.join(ROOT, "build", "uci", args[0])
    if not keep:
        stick(args[0])
        for d in ("Flash/carts", "Usb0/%s/test" % home, "SD"):
            os.makedirs(os.path.join(root, d), exist_ok=True)
        fill(os.path.join(root, "Usb0", home))
    Machine128.columns = columns
    machine = Rest.machine = (Machine128 if columns else Machine)(root)
    threading.Thread(target=http.server.ThreadingHTTPServer(("127.0.0.1", 80), Rest).serve_forever,
                     daemon=True).start()
    threading.Thread(target=ftp, args=(root,), daemon=True).start()
    try:
        return subprocess.run([sys.executable, *([os.path.abspath(__file__), "--run128"] if columns else []), *args[1:]], env={**os.environ, "GEOULTRA_U64": "127.0.0.1"}).returncode
    finally:
        machine.stop()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
