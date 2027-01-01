"""Minimal client for the VICE binary monitor (VICE 3.5 and later).

Protocol from the VICE manual, chapter "Binary Monitor": requests are
STX, API version, body length (4), request id (4), command, body;
responses are STX, API version, body length (4), response type, error
code, request id (4), body. Events (stopped, resumed, checkpoint hit)
arrive with request id 0xFFFFFFFF.
"""
import ctypes
import resource
import signal
import socket
import struct
import subprocess
import threading
import time

STX = 0x02
API = 0x02
EVENT_ID = 0xFFFFFFFF

CMD_MEM_GET = 0x01
CMD_MEM_SET = 0x02
CMD_CHECKPOINT_SET = 0x12
CMD_CHECKPOINT_DELETE = 0x13
CMD_CONDITION_SET = 0x22
CMD_REGS_GET = 0x31
CMD_REGS_SET = 0x32
CMD_DUMP = 0x41
CMD_UNDUMP = 0x42
CMD_ADVANCE = 0x71
CMD_BANKS = 0x82
CMD_REGS_AVAILABLE = 0x83
CMD_EXIT = 0xAA
CMD_RESET = 0xCC                         # 0: the computer's reset, 1: power off and on
CMD_QUIT = 0xBB
CMD_PING = 0x81
CMD_DISPLAY = 0x84
VICE_PALETTE = bytes([0, 0, 0, 255, 255, 255, 136, 57, 50, 103, 182, 189, 139, 63, 150, 85, 160, 73,
                      64, 49, 141, 191, 206, 114, 139, 84, 41, 87, 66, 0, 184, 105, 98, 80, 80, 80,
                      120, 120, 120, 148, 224, 137, 120, 105, 196, 159, 159, 159])  # (pepto, approx.)

RESP_CHECKPOINT = 0x11
RESP_STOPPED = 0x62
RESP_RESUMED = 0x63

OP_EXEC = 0x04

MAX_FILE = 256 << 20                     # bytes: no file of a test's VICE comes near it


class ViceError(Exception):
    pass


def launch(cmd, port, **options):
    """VICE as a subprocess.Popen, its monitor to be at PORT. Not when something
    listens there already: a VICE left by an earlier test would answer in its
    place. And it ends with this program, however that ends (a test stopped
    halfway left its VICE running at full speed: 2026-12-27, nine of them).
    A file it writes, its log too, ends at MAX_FILE, and VICE with it (SIGXFSZ):
    a breakpoint hit without end filled the disk with one log (2026-12-31,
    34 GB)."""
    for tries in range(11):                 # (the one before may be ending)
        with socket.socket() as probe:      # (bind, not connect: under WSL that can hang on a closed port)
            probe.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)     # (TIME_WAIT is fine)
            try:
                probe.bind(("127.0.0.1", port))
                break
            except OSError:
                pass
        time.sleep(0.5)
    else:
        raise ViceError("port %d is in use: an earlier VICE still runs? (ps, then kill it by its number)" % port)
    if threading.current_thread() is threading.main_thread():   # (the signal is tied to the thread)
        libc = ctypes.CDLL(None)
        if hasattr(libc, "prctl"):
            options["preexec_fn"] = lambda: libc.prctl(1, signal.SIGKILL)   # PR_SET_PDEATHSIG
    proc = subprocess.Popen(cmd, **options)
    if hasattr(resource, "prlimit"):        # (from here, not in preexec_fn: safe in any thread)
        try:
            resource.prlimit(proc.pid, resource.RLIMIT_CORE, (1, 1))    # (1: no core dump, to a pipe neither)
            resource.prlimit(proc.pid, resource.RLIMIT_FSIZE, (MAX_FILE, MAX_FILE))
        except ProcessLookupError:
            pass                            # (ended already: the caller sees it)
    return proc


class Vice:
    def __init__(self, host="127.0.0.1", port=6502, timeout=60):
        deadline = time.time() + timeout
        while True:
            try:
                self.sock = socket.create_connection((host, port), timeout=5)
                break
            except OSError:
                if time.time() > deadline:
                    raise
                time.sleep(0.5)
        self.sock.settimeout(timeout)
        self.next_id = 1
        self.events = []
        self.regs = {}
        self.banks = {}
        self.ping()
        for rid, size, name in self._regs_available():
            self.regs[name] = rid
        self.banks = dict((n, i) for i, n in self._banks())

    # --- transport -----------------------------------------------------
    def _recv(self, n):
        data = b""
        while len(data) < n:
            chunk = self.sock.recv(n - len(data))
            if not chunk:
                raise ViceError("connection closed")
            data += chunk
        return data

    def _read_response(self):
        head = self._recv(12)
        stx, api, length, rtype, err, rid = struct.unpack("<BBIBBI", head)
        if stx != STX:
            raise ViceError("bad response start %02x" % stx)
        return rtype, err, rid, self._recv(length)

    def request(self, cmd, body=b""):
        rid = self.next_id
        self.next_id += 1
        self.sock.sendall(struct.pack("<BBII", STX, API, len(body), rid)
                          + bytes([cmd]) + body)
        while True:
            rtype, err, got, data = self._read_response()
            if got == EVENT_ID or got != rid:
                self.events.append((rtype, data))
                continue
            if err:
                raise ViceError("command %02x failed: error %02x" % (cmd, err))
            return rtype, data

    def wait_event(self, rtype, timeout=60):
        """Wait for an event of rtype (e.g. RESP_CHECKPOINT); returns its body."""
        for i, (t, d) in enumerate(self.events):
            if t == rtype:
                del self.events[i]
                return d
        before = self.sock.gettimeout()
        self.sock.settimeout(timeout)
        try:
            while True:
                t, err, rid, d = self._read_response()
                if t == rtype:
                    return d
                self.events.append((t, d))
        finally:                    # (not left for the requests after it)
            self.sock.settimeout(before)

    # --- commands --------------------------------------------------------
    def ping(self):
        self.request(CMD_PING)

    def _regs_available(self):
        _, data = self.request(CMD_REGS_AVAILABLE, bytes([0]))
        count = struct.unpack_from("<H", data)[0]
        pos, out = 2, []
        for _ in range(count):
            size = data[pos]
            rid, bits, nlen = data[pos + 1], data[pos + 2], data[pos + 3]
            name = data[pos + 4:pos + 4 + nlen].decode()
            out.append((rid, bits, name))
            pos += size + 1
        return out

    def _banks(self):
        _, data = self.request(CMD_BANKS)
        count = struct.unpack_from("<H", data)[0]
        pos, out = 2, []
        for _ in range(count):
            size = data[pos]
            bid = struct.unpack_from("<H", data, pos + 1)[0]
            nlen = data[pos + 3]
            out.append((bid, data[pos + 4:pos + 4 + nlen].decode()))
            pos += size + 1
        return out

    def mem_get(self, start, end, bank="ram"):
        body = struct.pack("<BHHBH", 0, start, end, 0, self.banks[bank])
        _, data = self.request(CMD_MEM_GET, body)
        length = struct.unpack_from("<H", data)[0]
        return data[2:2 + length]

    def quiet(self):
        """Run on until interrupts are allowed (at most 10,000 instructions):
        the kernal changes pressFlag with them off (GetNextChar, ClearMouse:
        lda, and, sta), and a press that a test wrote between the lda and
        the sta was lost (2026-12-24)."""
        for _ in range(400):
            if not self.regs_get()["FL"] & 4:
                return
            self.advance(25)

    def mem_set(self, start, data, bank="ram"):
        if start == 0x8505:                     # mouseData: a test's click, the
            self.quiet()                        # flag in pressFlag right after it
        body = struct.pack("<BHHBH", 0, start, start + len(data) - 1, 0,
                           self.banks[bank]) + bytes(data)
        self.request(CMD_MEM_SET, body)

    def regs_get(self):
        _, data = self.request(CMD_REGS_GET, bytes([0]))
        count = struct.unpack_from("<H", data)[0]
        pos, out = 2, {}
        names = dict((v, k) for k, v in self.regs.items())
        for _ in range(count):
            size = data[pos]
            rid = data[pos + 1]
            value = struct.unpack_from("<H", data, pos + 2)[0]
            out[names.get(rid, rid)] = value
            pos += size + 1
        return out

    def regs_set(self, values):
        items = b"".join(struct.pack("<BBH", 3, self.regs[k], v)
                         for k, v in values.items())
        self.request(CMD_REGS_SET, bytes([0]) + struct.pack("<H", len(values)) + items)

    def checkpoint(self, addr, temporary=True):
        body = struct.pack("<HHBBBB", addr, addr, 1, 1, OP_EXEC, 1 if temporary else 0)
        _, data = self.request(CMD_CHECKPOINT_SET, body)
        return struct.unpack_from("<I", data)[0]

    def condition(self, cid, text):
        """The checkpoint stops only when TEXT is so, e.g. "@io:$d506 != $4a"."""
        self.request(CMD_CONDITION_SET, struct.pack("<IB", cid, len(text)) + text.encode())

    def delete_checkpoint(self, cid):
        try:
            self.request(CMD_CHECKPOINT_DELETE, struct.pack("<I", cid))
        except ViceError:
            pass                                # already gone (temporary, hit)

    def dump(self, path, disks=False):
        """Snapshot; disks=True also stores the attached disk images (and
        the drives' state that goes with them)."""
        name = path.encode()
        self.request(CMD_DUMP, bytes([0, 1 if disks else 0, len(name)]) + name)

    def undump(self, path):
        name = path.encode()
        self.request(CMD_UNDUMP, bytes([len(name)]) + name)

    def screen_pixels(self, vdc=False):
        """The visible screen without the border: (width, height, one byte
        a pixel: the colour's number). The VIC-II's, or in x128 with vdc
        the VDC's. VICE 3.10 sends the VIC-II's buffer 4 bytes shorter than
        its length field says (the last pixels, in the lower border):
        padded; the stream stays in step."""
        _, d = self.request(CMD_DISPLAY, bytes([0 if vdc else 1, 0]))  # 8 bits indexed
        fields = struct.unpack_from("<I", d, 0)[0]
        dw, dh, xo, yo, iw, ih = struct.unpack_from("<6H", d, 4)
        pixels = d[4 + fields + 4:]
        pixels += bytes(max(0, dw * dh - len(pixels)))
        rows = [pixels[(yo + y) * dw + xo:(yo + y) * dw + xo + iw] for y in range(ih)]
        return iw, ih, b"".join(rows)

    def display(self, path):
        """What the VIC-II shows (screen_pixels) as a PNG at path, scaled
        2x, in VICE's own colours (the palette the emulation uses: the
        default one)."""
        from PIL import Image
        iw, ih, pixels = self.screen_pixels()
        img = Image.frombytes("P", (iw, ih), pixels)
        img.putpalette(list(VICE_PALETTE) + [0] * (768 - len(VICE_PALETTE)))
        img.convert("RGB").resize((iw * 2, ih * 2)).save(path)

    def joyport_set(self, port, value):
        """Joystick port `port` (0: port 1) set to `value`: the lines'
        levels, active low (bit 0 up, 1 down, 2 left, 3 right, 4 fire;
        $FF all released: bits 5-7 low would read as keys held). Needs `-controlportNdevice 37` (VICE's joyport
        I/O simulation)."""
        self.request(0xA2, struct.pack("<HH", port, value))

    def resource_set(self, name, number):
        """VICE's resource NAME set to NUMBER."""
        value = struct.pack("<I", number)
        self.request(0x52, bytes([1, len(name)]) + name.encode() + bytes([len(value)]) + value)

    def resume(self):
        self.request(CMD_EXIT)

    def advance(self, instructions, times=1):
        """Run `times` x `instructions` (at most $FFFF) CPU instructions of
        emulated time, then stop again: the same time however fast or
        loaded the host is."""
        for _ in range(times):
            self.events = [e for e in self.events if e[0] != RESP_STOPPED]
            self.request(CMD_ADVANCE, struct.pack("<BH", 0, instructions))
            # a stop seen before the answer is the one the command itself made
            self.events = [e for e in self.events if e[0] != RESP_STOPPED]
            self.wait_event(RESP_STOPPED)

    def quit(self):
        try:
            self.request(CMD_QUIT)
        except (ViceError, OSError):
            pass
        self.sock.close()


class Vice128(Vice):
    """x128 with GeoUltra's C128 kernal: "ram" is what a program sees, the
    zero page and the stack of RAM block 0 and the rest of block 1."""

    def regs_set(self, values):
        if values.get("PC", 0xFFFF) < 0xC000:   # a test's program: I/O visible
            super().mem_set(0xD500, b"\x7E", "io")
        super().regs_set(values)

    def mem_get(self, start, end, bank="ram"):
        if bank != "ram":
            return super().mem_get(start, end, bank)
        low = super().mem_get(start, min(end, 0x1FF), "ram00") if start < 0x200 else b""
        return low + (super().mem_get(max(start, 0x200), end, "ram01") if end >= 0x200 else b"")

    def mem_set(self, start, data, bank="ram"):
        if bank != "ram":
            return super().mem_set(start, data, bank)
        split = max(0, 0x200 - start)
        if data[:split]:
            super().mem_set(start, data[:split], "ram00")
        if data[split:]:
            super().mem_set(start + split, data[split:], "ram01")
