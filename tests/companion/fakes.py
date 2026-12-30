"""Stand-ins for an Ultimate on localhost, for the Companion's tests: an
FTP server with a stick in memory and the two REST calls the Companion
uses, with the behaviour of firmware 3.15a that matters (read in its
source, software/network/ftpd.cc, https://github.com/GideonZ/1541ultimate;
no code taken): names without regard to case, any user name, a rename
never replaces a file, an upload that breaks off leaves a partial file,
an empty file is not made. Also test archives and cartridges.
"""
import http.server
import io
import json
import re
import socket
import socketserver
import struct
import sys
import threading
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

from companion import archive, i18n, upgrade     # noqa: E402

i18n.use("en")
START = "/USB0/apps/geoultra"
failed = 0


def check(title, got, want=True):
    global failed
    if got == want:
        print("pass", title)
    else:
        failed += 1
        print("FAIL %s: %r, expected %r" % (title, got, want))


def finish():
    sys.exit(1 if failed else 0)


# --- cartridges and archives ------------------------------------------------

def crt(seed, banks=6, name=b"GEOULTRA", signature=b"C64 CARTRIDGE   ", kind=86, sub=0):
    out = signature + struct.pack(">IHHBBB", 0x40, 0x100, kind, 0, 1, sub) + bytes(5)
    out += name.ljust(32, b"\0")
    for bank in range(banks):
        out += b"CHIP" + struct.pack(">IHHHH", 0x2010, 0, bank, 0x8000, 0x2000)
        out += bytes((seed * 7 + bank + i) & 0xFF for i in range(256)) * 32
    return out


def versioned(data, major, minor, patch):
    """DATA with GeoUltra's version block in its first bank (src/kernal/info.s:
    $C0E0 and $C0F5)."""
    block = (b"GU" + bytes((major, minor)) + bytes(17) + bytes((patch, 26, 12, 23, 10, 40)))
    at = 0x40 + 16 + 0x100
    return data[:at] + block + data[at + len(block):]


CFG = b"[C64 and Cartridge Settings]\nREU Size=16 MB\n"
OLD_CRT, OLD_CFG = crt(1), CFG + b"; old\n"
NEW_CRT, NEW_CFG = crt(2), CFG + b"; new\n"


def members(version="0.9.9-beta9"):
    """A whole release archive: {name in the zip: bytes}."""
    top = "geoultra-%s-crt/" % version
    files = {"geoultra64.crt": NEW_CRT, "geoultra64.cfg": NEW_CFG, "LICENSE": b"GPL\n",
             "README.pdf": b"%PDF-1.5 readme", "READ_ME_FIRST.txt": b"read me\r\n"}
    for name in archive.MANUALS:
        files[name] = b"%PDF-1.5 " + name.encode()
    for name in archive.SAMPLES:
        files[name] = (b"new sample" * 81920 if name.endswith(".d81")
                       else b"%PDF-1.5 " + name.encode())
    return {top + k: v for k, v in files.items()}


def zipped(files):
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for name, data in files.items():
            z.writestr(name, data)
    return out.getvalue()


def release(files=None):
    data = zipped(files or members())
    return archive.load(io.BytesIO(data), len(data))


# --- the stick ---------------------------------------------------------------

USER_FILES = {
    "/USB0/GEOULTRA/SETTINGS.INI": b"[desktop]\r\nversion=7\r\n[system]\r\nserial=12AB\r\n"
                                   b"version=0.9.3\r\n",
    "/USB0/GEOULTRA/MOUNTS.INI": b"[drives]\r\nA=/usb0/work.d81\r\n",
    "/USB0/GEOULTRA/print/letter.pdf": b"%PDF-1.4 a letter",
    "/USB0/GEOULTRA/fonts/own font.cvt": bytes(range(256)) * 100,
    "/USB0/work.d81": b"my work" * 1000,
}


MODIFY = "20261223120000"


class Fs:
    """Files by path; folders are the paths' heads and those in .folders."""

    def __init__(self, files):
        self.files, self.folders = dict(files), {"/USB0", "/SD"}
        self.modify = {}                # path: its time; else MODIFY

    def all_folders(self):
        out = set(self.folders) | {"/"}
        for path in list(self.files) + list(self.folders):
            while "/" in path[1:]:
                path = path.rpartition("/")[0]
                out.add(path)
        return out

    def file(self, path):
        return next((p for p in self.files if p.lower() == path.lower()), None)

    def folder(self, path):
        path = path.rstrip("/") or "/"
        return next((p for p in self.all_folders() if p.lower() == path.lower()), None)

    def entries(self, folder):
        head = folder.rstrip("/") + "/"
        out = [("file", len(d), p[len(head):]) for p, d in self.files.items()
               if p.startswith(head) and "/" not in p[len(head):]]
        out += [("dir", 0, p[len(head):]) for p in self.all_folders()
                if p != "/" and p.startswith(head) and "/" not in p[len(head):]]
        return [e for e in out if not e[2].startswith(".")]     # (hidden: not listed)

    def time(self, folder, name):
        return self.modify.get(folder.rstrip("/") + "/" + name, MODIFY)


class Cut(Exception):
    """The connection breaks here."""


class _Session(socketserver.StreamRequestHandler):
    disable_nagle_algorithm = True
    def answer(self, text):
        self.wfile.write((text + "\r\n").encode("latin-1"))

    def handle(self):
        s = self.server
        if s.dead:
            return
        self.cwd, self.from_name, self.known = "/", None, not s.password
        try:
            self.answer("220 Ultimate 64 Elite FTP: hello")
            while line := self.rfile.readline():
                command, _sep, arg = line.decode("latin-1").rstrip("\r\n").partition(" ")
                self.one(command.upper(), arg)
        except (Cut, OSError):
            pass

    def one(self, command, arg):
        s = self.server
        s.log.append((command, arg))
        here = len(s.log) == s.cut_at
        if here:
            s.dead = s.dies
            if not s.cut_after:
                raise Cut
        if command not in ("USER", "PASS", "QUIT") and not self.known:
            self.answer("530 Not logged in.")
            return
        do = getattr(self, "do_" + command.lower(), None)
        self.silent = here              # (done, but the answer never arrives)
        if do is None:
            self.answer("502 Command not implemented.")
        else:
            text = do(arg)
            if here:
                raise Cut
            self.answer(text)

    def path(self, name):
        return name if name.startswith("/") else self.cwd.rstrip("/") + "/" + name

    def do_user(self, _arg):
        return "331 User name okay, need password."

    def do_pass(self, arg):
        self.known = self.known or arg == self.server.password
        return "230 User logged in." if self.known else "530 Not logged in."

    def do_type(self, _arg):
        return "200 Okay."

    def do_quit(self, _arg):
        return "221 Goodbye."

    def do_cwd(self, arg):
        found = self.server.fs.folder(self.path(arg))
        if found is None:
            return "550 Requested action not taken."
        self.cwd = found
        return "250 Okay."

    def do_pasv(self, _arg):
        # one listener for all transfers (a new one each time runs the PC out
        # of ports when every command is broken off in turn); connections a
        # session that broke off left waiting are dropped
        passive = self.server.passive
        passive.settimeout(0)
        try:
            while True:
                passive.accept()[0].close()
        except BlockingIOError:
            passive.settimeout(5)
        port = passive.getsockname()[1]
        return "227 Entering Passive Mode (127,0,0,1,%d,%d)." % (port >> 8, port & 255)

    def data(self):
        self.answer("150 Opening data connection.")
        return self.server.passive.accept()[0]

    def do_mlsd(self, _arg):
        with self.data() as con:
            for kind, size, name in self.server.fs.entries(self.cwd):
                con.sendall(("type=%s;size=%d;modify=%s; %s\r\n"
                             % (kind, size, self.server.fs.time(self.cwd, name), name))
                            .encode("latin-1"))
        return "226 Closing data connection."

    def do_retr(self, arg):
        path = self.server.fs.file(self.path(arg))
        if path is None:
            return "550 Requested action not taken."
        data = self.server.fs.files[path]
        with self.data() as con:
            if self.silent:
                con.sendall(data[:len(data) // 2])
                raise Cut
            s = self.server
            if s.half and re.search(s.half, path):
                if s.breaks:
                    con.sendall(data[:len(data) // 2])
                    raise Cut
                data = data[:len(data) // 2]
            con.sendall(data)
        if s.after_retr:
            s.after_retr(path)
        return "226 Closing data connection."

    def do_stor(self, arg):
        s, path = self.server, self.path(arg)
        parts = []
        with self.data() as con:
            while block := con.recv(65536):
                parts.append(block)
                if self.silent:
                    break
        data = b"".join(parts)
        if self.silent or (s.lose and re.search(s.lose, path)):
            data = data[:len(data) // 2]        # (broke off, or the stick is full)
        if data:
            s.fs.files[s.fs.file(path) or path] = data
        return "226 Closing data connection."

    def do_rnfr(self, arg):
        self.from_name = self.path(arg)
        return "350 Pending."

    def do_rnto(self, arg):
        s, new = self.server, self.path(arg)
        old = s.fs.file(self.from_name)
        if old is None or s.fs.file(new) or (s.deny and re.search(s.deny, new)):
            return "450 Requested file action not taken."
        s.fs.files[new] = s.fs.files.pop(old)
        return "250 Okay."

    def do_dele(self, arg):
        path = self.server.fs.file(self.path(arg))
        if path is None:
            return "550 Requested action not taken."
        del self.server.fs.files[path]
        return "250 Okay."

    def do_mkd(self, arg):
        self.server.fs.folders.add(self.path(arg))
        return "257 created."


class _Ftp(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True

    def handle_error(self, request, client_address):
        pass


class _Web(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        u = self.server.ultimate
        u.requests.append(self.path)
        if u.password and self.headers.get("X-Password") != u.password:
            self.reply(403, b'{"errors": ["Forbidden."]}')
        elif self.path == "/v1/info":
            self.reply(200, json.dumps(u.info).encode())
        elif u.memory is None:
            self.reply(503, b"{}")
        elif self.path == "/v1/machine:readmem?address=C006&length=9":
            self.reply(200, u.memory[0])
        elif self.path == "/v1/machine:readmem?address=D011&length=1":
            self.reply(200, u.memory[1])
        else:
            self.reply(404, b"{}")
        if u.after_request:
            u.after_request(self.path)

    def reply(self, code, data):
        self.send_response(code)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


RUNS, BASIC, OFF = (b"GEOS BOOT", b"\x3b"), (b"GEOS BOOT", b"\x1b"), (bytes(9), b"\x1b")


class FakeUltimate:
    """with FakeUltimate() as u: u.ports, u.fs.files, u.entry ..."""

    def __init__(self, files=None, password="", memory=OFF):
        if files is None:
            files = {**USER_FILES, START + "/geoultra64.crt": OLD_CRT,
                     START + "/geoultra64.cfg": OLD_CFG}
        self.fs, self.password, self.memory = Fs(files), password, memory
        self.before = dict(files)
        self.info = {"product": "Ultimate 64 Elite", "firmware_version": "3.15a",
                     "hostname": "fake-u64", "errors": []}
        self.requests, self.after_request = [], None
        self.ftp = _Ftp(("127.0.0.1", 0), _Session)
        self.ftp.fs, self.ftp.password = self.fs, password
        self.ftp.lose = self.ftp.deny = None
        self.ftp.half = self.ftp.after_retr = None     # downloads that go wrong
        self.ftp.breaks = False
        self.ftp.passive = socket.create_server(("127.0.0.1", 0))
        self.repair()
        self.web = http.server.ThreadingHTTPServer(("127.0.0.1", 0), _Web)
        self.web.ultimate = self
        self.ports = {"http": self.web.server_address[1], "ftp": self.ftp.server_address[1], "web": 0}
        self.entry = {"name": "Test U64", "address": "127.0.0.1", "folder": START,
                      "machine": "C64", "installed": None}

    def repair(self):
        """The connection as good as new, the log empty."""
        self.ftp.dead, self.ftp.log = False, []
        self.ftp.cut_at, self.ftp.cut_after, self.ftp.dies = 0, False, False

    def cut(self, at, after=False, dies=False):
        """Break off at the AT-th command: before it, or after it was done
        (a transfer: halfway); DIES: no connection from then on."""
        self.repair()
        self.ftp.cut_at, self.ftp.cut_after, self.ftp.dies = at, after, dies

    def __enter__(self):
        for server in (self.ftp, self.web):
            threading.Thread(target=server.serve_forever, args=(0.01,), daemon=True).start()
        return self

    def __exit__(self, *exc):
        for server in (self.ftp, self.web):
            server.shutdown()
            server.server_close()
        self.ftp.passive.close()

    def upgrade(self, new=None, ui=None, **options):
        return upgrade.Upgrade(self.entry, new or release(), ui or Answers(),
                               password=options.pop("password", self.password),
                               ports=self.ports, wait=0, **options)

    def start_files(self):
        """The files in the start folder: {name: bytes}."""
        return {p[len(START) + 1:]: d for p, d in self.fs.files.items()
                if p.startswith(START + "/")}

    def user_files_same(self):
        return {p: d for p, d in self.fs.files.items() if not p.startswith(START + "/")} == {
            p: d for p, d in self.before.items() if not p.startswith(START + "/")}


class Answers(upgrade.Ui):
    """A user who answers YES or no; keeps what was said."""

    def __init__(self, yes=False, stop_at=None):
        self.yes, self.stop_at, self.asked, self.said = yes, stop_at, [], []

    def say(self, text):
        self.said.append(text)

    def ask(self, question):
        self.asked.append(question)
        return self.yes

    def cancelled(self):
        return self.stop_at is not None and any(self.stop_at in s for s in self.said)
