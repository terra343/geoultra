"""One Ultimate on the network: its REST interface (what it is, whether
GEOS runs), its FTP server (the stick) and the search of the network.

How the firmware's FTP server answers was read in its source
(https://github.com/GideonZ/1541ultimate, software/network/ftpd.cc and
vfs.cc; no code taken): any user name, the network password if one is
set; MLSD; a rename never replaces an existing file; an upload that
breaks off leaves a partial file and may still be answered with "226",
so only reading back shows that a file is whole; hidden files are not
listed.
"""
import concurrent.futures
import contextlib
import ftplib
import heapq
import http.client
import io
import ipaddress
import json
import re
import socket
from dataclasses import dataclass

from .errors import Cancelled, CompanionError, NeedPassword, NotReachable, Refused
from .i18n import _

HTTP_PORT, FTP_PORT = 80, 21
BLOCK = 16384
ROOTS = ("/USB0", "/USB1", "/USB2", "/SD")      # there or not, GeoUltra looks here for its home folder
RUNNING, STOPPED, UNSURE = "running", "stopped", "unsure"
MOST_FOLDERS = 300                              # the start folder's search ends there


# --- the REST interface ----------------------------------------------------

def clean_address(text):
    """An IPv4 address or host name as typed, or an error: nothing else may
    get into a request."""
    text = text.strip()
    if text.lower().startswith("http://"):
        text = text[7:].rstrip("/")
    label = r"[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?"
    if re.fullmatch(r"[0-9.]+", text):
        try:
            return str(ipaddress.IPv4Address(text))
        except ValueError:
            pass
    elif len(text) < 254 and re.fullmatch(r"%s(\.%s)*" % (label, label), text):
        return text
    raise CompanionError(_("This is not a network address. Example: 192.168.1.64"))


def clean_folder(text):
    """A folder on the Ultimate as /DEVICE/FOLDER without a slash at the end."""
    parts = [p for p in text.strip().replace("\\", "/").split("/") if p]
    if (not parts or len(text) > 200 or any(p in (".", "..") for p in parts)
            or any(c in '*?:"<>|' or ord(c) < 32 for c in text)):
        raise CompanionError(_("This is not a folder on the Ultimate. Example: /USB0/GEOULTRA"))
    return "/" + "/".join(parts)


@dataclass
class Info:
    product: str
    firmware: str
    hostname: str

    @property
    def model(self):
        """The product with its firmware (newer firmware has it in the name)."""
        if self.firmware and self.firmware not in self.product:
            return "%s %s" % (self.product, self.firmware)
        return self.product


class Rest:
    """The few REST calls the Companion needs; all of them only read."""

    def __init__(self, host, port=HTTP_PORT, password="", timeout=10):
        self.host, self.port, self.password, self.timeout = host, port, password, timeout

    def _get(self, path, limit):
        # http.client: no proxy and no redirect, the answer comes from this device
        con = http.client.HTTPConnection(self.host, self.port, timeout=self.timeout)
        try:
            con.request("GET", path, headers={"X-Password": self.password} if self.password else {})
            answer = con.getresponse()
            data = answer.read(limit + 1)
        except (OSError, http.client.HTTPException, UnicodeError) as e:
            raise NotReachable(_("The Ultimate at {address} does not answer.")
                               .format(address=self.host)) from e
        finally:
            con.close()
        if answer.status == 403:
            raise NeedPassword(_("The Ultimate at {address} asks for its network password.")
                               .format(address=self.host))
        if answer.status != 200 or len(data) > limit:
            raise Refused(_("The Ultimate at {address} gave an unexpected answer ({status}).")
                          .format(address=self.host, status=answer.status))
        return data

    def info(self):
        """What the device is; Refused when it is no Ultimate."""
        try:
            raw = json.loads(self._get("/v1/info", 65536))
        except ValueError:
            raw = None
        product = raw.get("product") if isinstance(raw, dict) else None
        if not isinstance(product, str) or "ultimate" not in product.lower():
            raise Refused(_("The device at {address} is not an Ultimate.").format(address=self.host))

        def text(key):
            value = raw.get(key)
            return printable(value) if isinstance(value, str) else ""
        return Info(printable(product), text("firmware_version"), text("hostname"))

    def geos_state(self):
        """Does GEOS (GeoUltra) run? As tools/dev/geosup.py: "GEOS BOOT" at
        $C006 and the VIC in bitmap mode ($D011 bit 5). The bytes without
        the bitmap screen are UNSURE here, not "no": they are left after a
        reset into BASIC, but the Ultimate's own menu may also be open over
        a GeoUltra that goes on afterwards."""
        if self._get("/v1/machine:readmem?address=C006&length=9", 9) != b"GEOS BOOT":
            return STOPPED
        screen = self._get("/v1/machine:readmem?address=D011&length=1", 1)
        return RUNNING if screen and screen[0] & 0x20 else UNSURE


def printable(text, limit=60):
    """Text from a device or an archive for a label: one line, bounded."""
    return "".join(c if c.isprintable() else " " for c in text[:limit]).strip()


# --- the stick over FTP ----------------------------------------------------

# The only files the Companion ever writes, renames or deletes, as paths
# below the start folder. Everything goes through Stick._own(), so the
# user's files (also when the start folder is GEOULTRA itself) are out of
# reach whatever the callers do.
PART = ".part"                          # the upload's temporary name
_OWN = re.compile(
    r"(geoultra64(-[0-9a-z.-]{1,40})?\.(crt|cfg)"
    r"|(GEOULTRA_MANUAL|GEOULTRA_REFERENCE|TOOLS_MANUAL)\.pdf"
    r"|samples/(geoultra-samples(-[0-9a-z.-]{1,40})?\.d81|(brochure|quickstart)\.pdf)"
    r"|samples/de/(geoultra-samples-de(-[0-9a-z.-]{1,40})?\.d81|(brochure|quickstart)-de\.pdf)"
    r")(\.part)?")


@dataclass
class Entry:
    name: str
    is_folder: bool
    size: int
    modify: str = ""                    # the file's time, as listed (YYYYMMDDHHMMSS)


class Stick:
    """The Ultimate's storage through its FTP server; a context manager.

    read and listing take absolute folders; write, rename, delete and
    make_folder take paths below the start folder, only the names in _OWN.
    Outside those there are only delete_print (prints.py), the pointers and
    write_image (disktab.py).
    """

    def __init__(self, host, folder="/", port=FTP_PORT, password="", timeout=20):
        self.host, self.port, self.password, self.timeout = host, port, password, timeout
        self.folder = folder.rstrip("/")
        self.ftp = None

    def __enter__(self):
        # latin-1: names come back byte for byte as they were listed
        self.ftp = ftplib.FTP(encoding="latin-1", timeout=self.timeout)
        try:
            with self._errors():
                self.ftp.connect(self.host, self.port)
                self.ftp.login("anonymous", self.password or "companion@")
                self.ftp.voidcmd("TYPE I")
        except CompanionError:
            self.ftp.close()
            raise
        return self

    def __exit__(self, *exc):
        with contextlib.suppress(OSError, EOFError, ftplib.Error):
            if not exc or exc[0] is None:
                self.ftp.quit()
        self.ftp.close()

    @contextlib.contextmanager
    def _errors(self, name=""):
        """ftplib's errors as the Companion's."""
        try:
            yield
        except ftplib.error_perm as e:
            if str(e).startswith("530"):
                raise NeedPassword(_("The Ultimate at {address} asks for its network password.")
                                   .format(address=self.host)) from e
            raise Refused(self._refusal(name, e)) from e
        except (ftplib.Error, ValueError) as e:     # (ValueError: a line break in a name)
            raise Refused(self._refusal(name, e)) from e
        except (OSError, EOFError) as e:
            raise NotReachable(_("The connection to the Ultimate at {address} broke or could "
                                 "not be made.").format(address=self.host)) from e

    @staticmethod
    def _refusal(name, e):
        return (_("The Ultimate refused an action on {name} ({answer}).")
                .format(name=name or "/", answer=printable(str(e))))

    def _own(self, path):
        """(folder, name) of one of the Companion's own files."""
        if not _OWN.fullmatch(path):
            raise AssertionError("not a file of the Companion's: %r" % path)
        head, _sep, name = path.rpartition("/")
        return self.folder + ("/" + head if head else ""), name

    # reading

    def listing(self, folder):
        """{name in lower case: Entry} of a folder; Refused when there is none."""
        out = {}
        with self._errors(folder):
            self.ftp.cwd(folder or "/")
            for name, facts in self.ftp.mlsd():
                if name in (".", ".."):
                    continue
                size = facts.get("size", "0")
                out[name.lower()] = Entry(name, facts.get("type", "").endswith("dir"),
                                          int(size) if size.isdigit() else 0,
                                          printable(facts.get("modify", "")))
        return out

    def is_folder(self, folder):
        try:
            with self._errors(folder):
                self.ftp.cwd(folder)
        except Refused:
            return False
        return True

    def read_to(self, folder, name, sink, limit, step=None):
        """A file, block by block, to SINK(bytes); at most LIMIT bytes.
        STEP(bytes so far) may raise Cancelled."""
        done = 0
        with self._errors(name):
            self.ftp.cwd(folder or "/")

            def block(data):
                nonlocal done
                done += len(data)
                if done > limit:
                    raise Refused(_("The file {name} is larger than expected.").format(name=name))
                sink(data)
                if step:
                    step(done)
            self.ftp.retrbinary("RETR " + name, block, BLOCK)
        return done

    def read(self, folder, name, limit, step=None):
        parts = []
        self.read_to(folder, name, parts.append, limit, step)
        return b"".join(parts)

    # writing: only the Companion's own files

    def write(self, path, data, step=None):
        """DATA as a file (PATH below the start folder), then read back and
        compared: the server's "226" does not mean that all of it arrived."""
        folder, name = self._own(path)
        done = 0

        def sent(block):
            nonlocal done
            done += len(block)
            if step:
                step(done)
        with self._errors(name):
            self.ftp.cwd(folder)
            self.ftp.storbinary("STOR " + name, io.BytesIO(data), BLOCK, sent)
        back = self.read(folder, name, len(data) + BLOCK,
                         (lambda n: step(len(data) + n)) if step else None)
        if back != data:
            raise Refused(_("{name} did not arrive whole on the stick. Is there enough room on it?")
                          .format(name=name.removesuffix(PART)))

    def rename(self, old, new):
        folder, old_name = self._own(old)
        folder2, new_name = self._own(new)
        assert folder == folder2
        with self._errors(old_name):
            self.ftp.cwd(folder)
            self.ftp.rename(old_name, new_name)

    def delete(self, path):
        folder, name = self._own(path)
        with self._errors(name):
            self.ftp.cwd(folder)
            self.ftp.delete(name)

    def delete_print(self, folder, name):
        """A print the user picked, in GeoUltra's print folder: nothing else
        outside the Companion's own files can be deleted."""
        if not (re.fullmatch(r"(/[^/]+)*/GEOULTRA(128)?/print", folder, re.IGNORECASE)
                and re.fullmatch(r"[^/\\\x00-\x1f]+\.(pdf|ps|png)", name, re.IGNORECASE)):
            raise AssertionError("not a print: %r %r" % (folder, name))
        with self._errors(name):
            self.ftp.cwd(folder)
            self.ftp.delete(name)

    # writing: the gateway's address for GUlliver (webgate.py), in its folder

    def write_gateway(self, home, data):
        """DATA as COMPANION.INI in GUlliver's folder below GeoUltra's HOME, as
        write_pointer does; nothing is written when it says the same already."""
        if not re.fullmatch(r"(/[^/]+)*/GEOULTRA(128)?", home, re.IGNORECASE):
            raise AssertionError("not GeoUltra's folder: %r" % home)
        folder, name = home, "COMPANION.INI"
        for part in ("data", "gulliver"):
            if not self.is_folder(folder + "/" + part):
                with self._errors(part):
                    self.ftp.cwd(folder)
                    self.ftp.mkd(part)
            folder += "/" + part
        there = self.listing(folder)
        if name.lower() in there and self.read(folder, name, BLOCK) == data:
            return
        with self._errors(name):
            self.ftp.cwd(folder)
            self.ftp.storbinary("STOR " + name + PART, io.BytesIO(data), BLOCK)
        if self.read(folder, name + PART, len(data) + BLOCK) != data:
            raise Refused(_("{name} did not arrive whole on the stick. Is there enough room on it?")
                          .format(name=name))
        with self._errors(name):
            if name.lower() in there:
                self.ftp.delete(name)
            self.ftp.rename(name + PART, name)

    # writing: the user's pointers (pointers.py), only in GeoUltra's POINTERS

    @staticmethod
    def _pointer(folder, *names):
        if not (re.fullmatch(r"(/[^/]+)*/GEOULTRA(128)?/POINTERS", folder, re.IGNORECASE)
                and all(re.fullmatch(r"[A-Za-z][A-Za-z0-9 _-]{0,14}\.ini(\.part)?", n, re.IGNORECASE)
                        for n in names)):
            raise AssertionError("not a pointer: %r %r" % (folder, names))

    def make_pointer_folder(self, folder):
        self._pointer(folder)
        if not self.is_folder(folder):
            head, _sep, name = folder.rpartition("/")
            with self._errors(folder):
                self.ftp.cwd(head)
                self.ftp.mkd(name)

    def write_pointer(self, folder, name, data, old=None):
        """DATA beside the file first, read back and compared; then in the
        place of OLD, the name the same pointer has now."""
        part = name + PART
        self._pointer(folder, name, part, *([old] if old else []))
        with self._errors(name):
            self.ftp.cwd(folder)
            self.ftp.storbinary("STOR " + part, io.BytesIO(data), BLOCK)
        if self.read(folder, part, len(data) + BLOCK) != data:
            raise Refused(_("{name} did not arrive whole on the stick. Is there enough room on it?")
                          .format(name=name))
        with self._errors(name):
            if old:
                self.ftp.delete(old)
            self.ftp.rename(part, name)

    def rename_pointer(self, folder, old, new):
        self._pointer(folder, old, new)
        with self._errors(old):
            self.ftp.cwd(folder)
            self.ftp.rename(old, new)

    def delete_pointer(self, folder, name):
        self._pointer(folder, name)
        with self._errors(name):
            self.ftp.cwd(folder)
            self.ftp.delete(name)

    # writing: whole disk images the user copies there (disktab.py)

    @staticmethod
    def _image(folder, name):
        if not (clean_folder(folder) == folder and folder.count("/") >= 1
                and re.fullmatch(r"[^/\\\x00-\x1f*?:\"<>|]{1,120}\.(d64|d71|d81|dnp)", name, re.IGNORECASE)):
            raise AssertionError("not a disk image: %r %r" % (folder, name))

    def write_image(self, folder, name, data, replace=False, step=None):
        """DATA beside the file first, read back and compared, then in its
        place. The caller has made sure that GeoUltra has no image open that
        is replaced."""
        self._image(folder, name)
        part, done = name + PART, 0

        def sent(block):
            nonlocal done
            done += len(block)
            if step:
                step(done)
        try:
            with self._errors(name):
                self.ftp.cwd(folder)
                self.ftp.storbinary("STOR " + part, io.BytesIO(data), BLOCK, sent)
            back = self.read(folder, part, len(data) + BLOCK, (lambda n: step(len(data) + n)) if step else None)
            if back != data:
                raise Refused(_("{name} did not arrive whole on the stick. Is there enough room on it?")
                              .format(name=name))
        except (Refused, Cancelled):
            with contextlib.suppress(CompanionError), self._errors(part):
                self.ftp.delete(part)
            raise
        there = name.lower() in self.listing(folder)
        with self._errors(name):
            if there and not replace:           # (it came while this one was sent)
                self.ftp.delete(part)
                raise Refused(_("{name} is there already.").format(name=name))
            if there:
                self.ftp.delete(name)
            self.ftp.rename(part, name)

    def make_folder(self, path):
        """samples or samples/de below the start folder, when missing."""
        assert path in ("samples", "samples/de")
        folder = self.folder + "/" + path
        if not self.is_folder(folder):
            with self._errors(path):
                self.ftp.cwd(folder.rpartition("/")[0])
                self.ftp.mkd(path.rpartition("/")[2])


# --- GeoUltra's files on the stick -----------------------------------------

def ini_value(text, section, key):
    """The first KEY= in [SECTION] of an INI file as GeoUltra writes them."""
    here = False
    for line in text.splitlines():
        line = line.strip()
        if line.startswith("["):
            here = line.lower() == "[%s]" % section
        elif here and "=" in line:
            k, v = line.split("=", 1)
            if k.strip().lower() == key:
                return v.strip().split(" ")[0]
    return ""


def _named_root(value):
    """What GeoUltra makes of a home= value (src/kernal/mount.s, HomeDev):
    "first", a device ("/USB0", "/USB12", "/SD") or None."""
    value = value.lower()
    if value.startswith("f"):
        return "first"
    if value.startswith("s"):
        return "/SD"
    name = re.match(r"usb[0-9][0-9a-z]*", value)
    return "/" + name[0].upper() if name else None


def roots(stick):
    """The devices GeoUltra looks at, in its order (mount.s, module 171):
    ROOTS, and before the SD card the USB devices the Ultimate lists behind a
    hub or in a card reader ("/USB12", "/USB0L1")."""
    try:
        names = [e.name.upper() for e in stick.listing("/").values() if e.is_folder]
    except Refused:
        names = []
    more = ["/" + n for n in names if re.fullmatch(r"USB[0-9][0-9A-Z]*", n) and "/" + n not in ROOTS]
    return (*ROOTS[:-1], *more, ROOTS[-1])


def home_and_version(stick, name="GEOULTRA"):
    """(the path of the folder NAME, GEOULTRA or GeoUltra128's GEOULTRA128,
    the version GeoUltra last started with), "" for what is not there. As GeoUltra chooses (src/kernal/mount.s, FindHome
    and module 166, HomeSwitch): the first device with the folder, unless
    its SETTINGS.INI names another one with home=, and that one has the
    folder. Then the other's SETTINGS.INI decides too: "first" or the first
    device's name there goes back. One step each way, no further."""
    def settings(root):
        folder = root + "/" + name
        entry = stick.listing(folder).get("settings.ini")
        if entry is None or entry.is_folder or entry.size > 65536:
            return ""                   # (none yet, or not GeoUltra's)
        return stick.read(folder, entry.name, 1 << 20).decode("latin-1")

    def named(text):
        return _named_root(ini_value(text, "system", "home"))
    root = first = next((r for r in roots(stick) if stick.is_folder(r + "/" + name)), "")
    if not first:
        return "", ""
    text = settings(first)
    wanted = named(text)
    if wanted not in (None, "first", first) and stick.is_folder(wanted + "/" + name):
        other = settings(wanted)
        if named(other) not in ("first", first):
            root, text = wanted, other
    version = ini_value(text, "system", "version")
    return (root + "/" + name,
            version if re.fullmatch(r"[0-9A-Za-z.-]{1,20}", version) else "")


def find_start_folders(stick, step=None, depth=3, most=MOST_FOLDERS, found=None):
    """The folders with a geoultra64.crt or geoultra128.crt, at most DEPTH below a device and
    MOST folders looked into: the devices' roots, then folders with
    "geoultra" in their name, then level by level, the devices in turn (a
    stick with hundreds of folders left none of the MOST for the SD card).
    FOUND: a list they are added to as they are found."""
    found = [] if found is None else found
    tops = roots(stick)
    turns = {}                          # (root, level): folders queued so far
    todo, seen = [], 0

    def queue(folder, level, root):
        turn = turns[root, level] = turns.get((root, level), 0) + 1
        likely = "geoultra" in folder.rsplit("/", 1)[-1].lower()
        heapq.heappush(todo, (level > 0 and not likely, level, turn, tops.index(root), folder))
    for r in tops:
        queue(r, 0, r)
    while todo and seen < most:
        _, level, _, device, folder = heapq.heappop(todo)
        seen += 1
        if step:
            step(folder)
        try:
            entries = stick.listing(folder)
        except Refused:
            continue                    # (a device that is not there)
        if any(n in entries and not entries[n].is_folder for n in ("geoultra64.crt", "geoultra128.crt")):
            found.append(folder)
        if level < depth:
            for e in entries.values():
                if e.is_folder:
                    queue(folder + "/" + e.name, level + 1, tops[device])
    return found


# --- the search of the local network ---------------------------------------

def own_addresses():
    """This PC's private IPv4 addresses."""
    found = set()
    with contextlib.suppress(OSError):
        found.update(socket.gethostbyname_ex(socket.gethostname())[2])
    with contextlib.suppress(OSError), socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        # connect on a UDP socket sends nothing, it only picks the network
        # interface (192.0.2.1: an address for documentation, RFC 5737)
        s.connect(("192.0.2.1", 9))
        found.add(s.getsockname()[0])
    private = [ipaddress.ip_network(n) for n in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")]
    return sorted(a for a in found if any(ipaddress.ip_address(a) in n for n in private))


def neighbours(addresses):
    """The other addresses of the same /24 networks: a home network's usual
    size (a larger one is not searched whole; add by address there)."""
    out = []
    for net in sorted({ipaddress.ip_network(a + "/24", strict=False) for a in addresses}):
        out += [str(h) for h in net.hosts() if str(h) not in addresses]
    return out


def probe(host, port=HTTP_PORT, timeout=1.5):
    """Info when an Ultimate answers at HOST, else None. One with a network
    password counts too (its model is then unknown)."""
    try:
        return Rest(host, port, timeout=timeout).info()
    except NeedPassword:
        # (many devices answer 403; the Ultimate's FTP greeting names it)
        return Info("Ultimate", "", "") if _ftp_greets_as_ultimate(host, timeout) else None
    except CompanionError:
        return None


def _ftp_greets_as_ultimate(host, timeout):
    try:
        with socket.create_connection((host, FTP_PORT), timeout=timeout) as s:
            s.settimeout(timeout)
            return b"ultimate" in s.recv(200).lower()
    except OSError:
        return False


def search(hosts, step=None, cancelled=lambda: False, look=probe, workers=64):
    """[(host, Info)] of the Ultimates among HOSTS; STEP(done, total)."""
    found, done = [], 0
    with concurrent.futures.ThreadPoolExecutor(workers) as pool:
        jobs = {pool.submit(look, h): h for h in hosts}
        for job in concurrent.futures.as_completed(jobs):
            done += 1
            if job.result():
                found.append((jobs[job], job.result()))
            if step:
                step(done, len(jobs))
            if cancelled():
                pool.shutdown(cancel_futures=True)
                raise Cancelled(_("Stopped."))
    return sorted(found, key=lambda f: ipaddress.ip_address(f[0]))
