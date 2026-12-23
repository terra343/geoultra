"""A release archive (geoultra-<version>-crt.zip), treated as untrusted
whether it was downloaded or picked by the user: only the names listed
here are taken out of it, into memory, each with a largest size; a name
from the archive is never used as a path on the PC or the stick; the
cartridge's structure is checked.
"""
import os
import re
import struct
import zipfile
import zlib
from dataclasses import dataclass, field

from .errors import BadArchive
from .i18n import _

CRT, CFG = "geoultra64.crt", "geoultra64.cfg"
CRT128 = "geoultra128.crt"
MANUALS = ("GEOULTRA_MANUAL.pdf", "GEOULTRA_REFERENCE.pdf", "TOOLS_MANUAL.pdf")
SAMPLES = ("samples/geoultra-samples.d81", "samples/brochure.pdf", "samples/quickstart.pdf",
           "samples/de/geoultra-samples-de.d81", "samples/de/brochure-de.pdf",
           "samples/de/quickstart-de.pdf")

MAX_ZIP = 32 << 20                      # (the releases so far: under 1 MB)
MAX_MEMBERS = 200
D81_SIZE = 819200
MAX_SIZE = {CRT: 0x40 + 128 * 0x2010,   # a Megabyter holds 128 banks of 8 KB
            CFG: 16384, CRT128: 4 << 20}
MAX_PDF = 8 << 20

_FOLDER = re.compile(r"geoultra-(\d{1,3}\.\d{1,3}\.\d{1,3}(?:-(?!crt$)[0-9a-z]{1,20})?)(-crt)?")


@dataclass
class Release:
    version: str                        # "0.9.4-beta5", from the archive's folder
    files: dict = field(default_factory=dict)       # name as above -> bytes
    c128: bool = False                  # a C128 cartridge is there too


def version_key(version):
    """The three numbers for comparing (a "-beta5" does not count: the
    system on the stick only knows its numbers); None when it has none."""
    m = re.match(r"(\d+)\.(\d+)\.(\d+)", version or "")
    return tuple(int(n) for n in m.groups()) if m else None


# GeoUltra's version block in the cartridge's kernal (src/kernal/info.s):
# "GU" at $C0E0, then major and minor; at $C0F5 the patch and the build's
# year (from 2000), month, day, hour and minute. The kernal lies in the
# banks as it is, at no fixed place: the block is known by its plausible
# values. (A look ahead: matches may overlap.)
_VERSION_BLOCK = re.compile(rb"(?=GU(..).{17}(.{6}))", re.S)


def crt_version(data):
    """The version ("0.9.4") of the GeoUltra cartridge DATA, "" when it
    cannot be told."""
    at, banks = 0x40, []
    while data[at:at + 4] == b"CHIP":
        packet = int.from_bytes(data[at + 4:at + 8], "big")
        if packet < 16:
            break
        banks.append(data[at + 16:at + packet])
        at += packet
    found = set()
    for m in _VERSION_BLOCK.finditer(b"".join(banks)):
        (major, minor), (patch, year, month, day, hour, minute) = m.groups()
        if (major < 20 and minor < 100 and patch < 100 and 26 <= year < 100
                and 1 <= month <= 12 and 1 <= day <= 31 and hour < 24 and minute < 60):
            found.add("%d.%d.%d" % (major, minor, patch))
    return found.pop() if len(found) == 1 else ""


def crt_machine(data):
    """"C64" or "C128" for a cartridge GeoUltra comes on, else BadArchive.
    Layout: the VICE manual (CRT format), as tools/dev/mkcrt.py writes it."""
    bad = BadArchive(_("The cartridge file in the archive is damaged or not GeoUltra's."))
    if len(data) < 0x40:
        raise bad
    size, _version, kind = struct.unpack(">IHH", data[16:24])
    if data[:16] == b"C128 CARTRIDGE  " and kind == 1 and data[0x1A] == 2:
        return "C128"                   # (Ultimate C128 cartridge, docs/design/C128.md)
    if (data[:16] != b"C64 CARTRIDGE   " or size != 0x40 or kind != 86
            or not data[0x20:0x40].startswith(b"GEOULTRA\0")):
        raise bad
    at, banks = 0x40, set()
    while at < len(data):
        head = data[at:at + 16]
        if len(head) < 16 or head[:4] != b"CHIP":
            raise bad
        packet, _kind, bank, address, length = struct.unpack(">IHHHH", head[4:])
        if (packet != 0x2010 or address != 0x8000 or length != 0x2000 or bank in banks
                or bank > 127 or at + packet > len(data)):
            raise bad
        banks.add(bank)
        at += packet
    if 0 not in banks:
        raise bad
    return "C64"


def _check(name, data):
    """One file's contents."""
    if name == CRT:
        if crt_machine(data) != "C64":
            raise BadArchive(_("The cartridge file in the archive is damaged or not GeoUltra's."))
    elif name == CFG:
        # (text with the section GeoUltra's needs are in; nothing else to run)
        if b"\0" in data or b"[C64 and Cartridge Settings]" not in data:
            raise BadArchive(_("{name} in the archive is damaged.").format(name=name))
    elif name.endswith(".d81"):
        if len(data) != D81_SIZE:
            raise BadArchive(_("{name} in the archive is damaged.").format(name=name))
    elif name.endswith(".pdf") and not data.startswith(b"%PDF-"):
        raise BadArchive(_("{name} in the archive is damaged.").format(name=name))


def load(source, size=None):
    """The Release in SOURCE (a path, or a file object of SIZE bytes)."""
    not_ours = BadArchive(_("This is not a release archive of GeoUltra. The right file is "
                            "named geoultra-<version>-crt.zip."))
    try:
        if (os.path.getsize(source) if size is None else size) > MAX_ZIP:
            raise not_ours
        with zipfile.ZipFile(source) as z:
            return _read(z, not_ours)
    except (zipfile.BadZipFile, zlib.error, EOFError, NotImplementedError, RuntimeError,
            ValueError, struct.error) as e:
        # (RuntimeError: encrypted; NotImplementedError: an unknown compression)
        raise BadArchive(_("The archive is damaged or no zip file.")) from e
    except OSError as e:
        raise BadArchive(_("The archive cannot be read: {reason}")
                         .format(reason=e.strerror or e)) from e


def _read(z, not_ours):
    members = [m for m in z.infolist() if not m.is_dir()]
    if not members or len(z.infolist()) > MAX_MEMBERS:
        raise not_ours
    tops, by_name = set(), {}
    for m in members:
        parts = m.filename.split("/")
        if "\\" in m.filename or ":" in m.filename or any(p in ("", ".", "..") for p in parts):
            raise BadArchive(_("The archive has file names that lead out of its folder; "
                               "it is not used."))
        name = "/".join(parts[1:])
        if name in by_name:
            raise not_ours
        tops.add(parts[0])
        by_name[name] = m
    top = _FOLDER.fullmatch(tops.pop()) if len(tops) == 1 else None
    if not top:
        raise not_ours
    release = Release(top.group(1))

    def read(name):
        most = MAX_SIZE.get(name) or (D81_SIZE if name.endswith(".d81") else MAX_PDF)
        with z.open(by_name[name]) as f:
            data = f.read(most + 1)     # (whatever size the archive claims)
        if len(data) > most:
            raise BadArchive(_("{name} in the archive is larger than it can be.")
                             .format(name=name))
        return data

    if CRT128 in by_name:
        release.c128 = crt_machine(read(CRT128)) == "C128"
    if CRT not in by_name or CFG not in by_name:
        if release.c128:
            raise BadArchive(_("This archive only has GeoUltra for the C128, which the Companion "
                               "cannot install yet."))
        raise not_ours
    for name in (CRT, CFG) + MANUALS + SAMPLES:
        if name in by_name:
            data = read(name)
            _check(name, data)
            release.files[name] = data
    return release
