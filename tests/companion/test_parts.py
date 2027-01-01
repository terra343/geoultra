"""The Companion's other parts without a window: release archives (wrong,
damaged and hostile ones), the releases on GitHub (a fake list, the
HTTPS rules), the search of the network (fakes only), settings, the build
information, texts.

Usage: tests/companion/test_parts.py   (or make test-companion)
"""
import ast
import getpass
import hashlib
import http.server
import io
import json
import os
import platform
import re
import shutil
import ssl
import stat
import subprocess
import sys
import tempfile
import threading
import urllib.request
import zipfile
from pathlib import Path
from unittest import mock

from fakes import (NEW_CRT, ROOT, RUNS, FakeUltimate, check, crt, finish, members, release, zipped)
from companion import VERSION, archive, errors, github, i18n, info, settings, ultimate


class FullStick:
    """More folders on the stick than Find looks into, GeoUltra on the SD
    card (the user's U64, 2026-12-23: only the stick's was found)."""

    def listing(self, folder):
        if folder.startswith("/USB0") and folder.count("/") < 4:
            return {n: ultimate.Entry(n, True, 0) for n in ("f%d" % i for i in range(40))}
        tree = {"/SD": ["other", "idi8b"], "/SD/other": [], "/SD/idi8b": ["geoultra", "beta"],
                "/SD/idi8b/geoultra": ["geoultra64.crt"], "/SD/idi8b/beta": ["geoultra64.crt"]}
        if folder not in tree:
            raise ultimate.Refused("not there")
        return {n: ultimate.Entry(n, not n.endswith(".crt"), 1) for n in tree[folder]}


def full_stick(check):
    check("find: a full stick leaves room for the SD card", ultimate.find_start_folders(FullStick()),
          ["/SD/idi8b/geoultra", "/SD/idi8b/beta"])


def error(work, *args, **options):
    """The error class WORK ends with, "" for none."""
    try:
        work(*args, **options)
    except errors.CompanionError as e:
        return type(e).__name__
    return ""


def load(files_or_bytes):
    data = files_or_bytes if isinstance(files_or_bytes, bytes) else zipped(files_or_bytes)
    return archive.load(io.BytesIO(data), len(data))


def archives():
    top = "geoultra-0.9.9-beta9-crt/"
    r = release()
    check("archive: version", r.version, "0.9.9-beta9")
    check("archive: files", sorted(r.files), sorted(("geoultra64.crt", "geoultra64.cfg")
                                                    + archive.MANUALS + archive.SAMPLES))
    check("archive: a version without a beta", load(members("1.0.0")).version, "1.0.0")

    def changed(**changes):
        """The good archive with files replaced (None: left out)."""
        files = members()
        for name, data in changes.pop("files").items():
            files.pop(top + name, None)
            if data is not None:
                files[top + name] = data
        return files
    big = b"C64 CARTRIDGE   " + bytes(5 << 20)
    short = NEW_CRT[:-1]
    twice = NEW_CRT + NEW_CRT[0x40:0x40 + 0x2010]
    for title, files in (
            ("no cartridge", {"geoultra64.crt": None}),
            ("no .cfg", {"geoultra64.cfg": None}),
            ("empty cartridge", {"geoultra64.crt": b""}),
            ("text for a cartridge", {"geoultra64.crt": b"hello" * 1000}),
            ("another cartridge", {"geoultra64.crt": crt(2, name=b"OTHER GAME")}),
            ("another cartridge type", {"geoultra64.crt": crt(2, kind=32)}),
            ("cartridge cut short", {"geoultra64.crt": short}),
            ("cartridge with a bank twice", {"geoultra64.crt": twice}),
            ("a C128 cartridge under the C64's name",
             {"geoultra64.crt": crt(2, signature=b"C128 CARTRIDGE  ", kind=1, sub=2)}),
            ("cartridge larger than one can be", {"geoultra64.crt": big}),
            (".cfg that is none", {"geoultra64.cfg": b"\0\1\2"}),
            ("sample disk of a wrong size", {"samples/geoultra-samples.d81": b"x"}),
            ("manual that is no PDF", {"GEOULTRA_MANUAL.pdf": b"MZ program"})):
        check("archive refused: " + title, error(load, changed(files=files)), "BadArchive")
    for title, name in (("../ in a name", top + "../../evil"), ("a second folder", "other/x"),
                        ("absolute", "/etc/passwd"), ("drive letter", "C:/evil"),
                        ("backslash", top + "..\\evil")):
        check("archive refused: " + title, error(load, {**members(), name: b"x"}), "BadArchive")
    good = zipped(members())
    check("archive refused: no zip", error(load, b"<html>not found</html>"), "BadArchive")
    check("archive refused: cut short", error(load, good[:len(good) // 2]), "BadArchive")
    at = good.index(b"PK\3\4") + 200
    check("archive refused: a changed byte",
          error(load, good[:at] + bytes([good[at] ^ 255]) + good[at + 1:]), "BadArchive")
    check("archive refused: source code archive",
          error(load, {"geoultra-0.9.9/README.md": b"x", "geoultra-0.9.9/Makefile": b"y"}),
          "BadArchive")
    check("archive refused: larger than any release",
          error(archive.load, io.BytesIO(good), archive.MAX_ZIP + 1), "BadArchive")
    bomb = changed(files={"TOOLS_MANUAL.pdf": b"%PDF-" + bytes(200 << 20)})
    check("archive refused: unpacks to 200 MB", error(load, bomb), "BadArchive")
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w") as z:
        import warnings
        warnings.simplefilter("ignore")
        for data in (NEW_CRT, crt(5)):
            z.writestr(top + "geoultra64.crt", data)
    check("archive refused: a name twice", error(load, out.getvalue()), "BadArchive")
    check("archive refused: no such file", error(archive.load, "/nowhere/x.zip"), "BadArchive")
    check("unknown files are left alone", sorted(load({**members(), top + "x.exe": b"MZ"}).files),
          sorted(r.files))
    c128 = crt(4, signature=b"C128 CARTRIDGE  ", kind=1, sub=2)
    check("C128 cartridge beside it: known",
          load(changed(files={"geoultra128.crt": c128})).c128)
    check("C128 cartridge alone: refused", error(load, {top + "geoultra128.crt": c128}),
          "BadArchive")
    real = os.environ.get("COMPANION_ZIP")      # (a real release archive, when given)
    if real:
        r = archive.load(real)
        check("real archive %s: files" % r.version, len(r.files) >= 2)


def releases():
    data = zipped(members())
    sha = hashlib.sha256(data).hexdigest()

    def entry(version, date, beta=False, draft=False, **asset):
        name = "geoultra-%s-crt.zip" % version
        return {"draft": draft, "prerelease": beta, "published_at": date + "T10:00:00Z",
                "assets": [{"name": "source.tar.gz", "browser_download_url": "x", "size": 1},
                           {"name": name, "size": len(data), "digest": "sha256:" + sha,
                            "browser_download_url": github.FILES + "v/" + name, **asset}]}
    listed = [entry("0.9.9-beta9", "2027-01-05", beta=True), entry("0.9.8", "2027-01-02"),
              entry("0.9.7", "2026-12-30"), entry("1.0.0", "2027-02-01", draft=True)]

    def answers(content, archive_data=data):
        def get(url, limit, step=None):
            return (json.dumps(content).encode() if url == github.API else archive_data)
        return get
    check("GitHub: newest finished", github.newest(False, answers(listed)).version, "0.9.8")
    found = github.newest(True, answers(listed))
    check("GitHub: newest with betas", (found.version, found.beta, found.date),
          ("0.9.9-beta9", True, "2027-01-05"))
    check("GitHub: none", github.newest(False, answers(listed[:1])), None)
    check("GitHub: another site's address is not used", github.newest(True, answers(
        [entry("0.9.9", "2027-01-05", browser_download_url="https://example.com/a.zip")])), None)
    check("GitHub: an odd list", error(github.newest, True, answers({"message": "limit"})),
          "DownloadError")
    check("GitHub: download", github.download(found, get=answers(listed)).version, "0.9.9-beta9")
    check("GitHub: download changed on the way",
          error(github.download, found, get=answers(listed, data[:-1] + b"x")), "DownloadError")
    check("GitHub: download cut short",
          error(github.download, found, get=answers(listed, data[:-9])), "DownloadError")
    found.version = "0.9.9"
    check("GitHub: another version inside", error(github.download, found, get=answers(listed)),
          "DownloadError")
    check("HTTPS: http address refused", error(github.fetch, "http://127.0.0.1/x", 10),
          "DownloadError")
    try:
        github._HttpsOnly().redirect_request(urllib.request.Request("https://a/"), None, 302, "",
                                             {}, "http://b/")
        got = "followed"
    except OSError:
        got = "refused"
    check("HTTPS: redirect to http refused", got, "refused")
    context = github.tls()
    check("HTTPS: certificate and name checked",
          (context.verify_mode, context.check_hostname), (ssl.CERT_REQUIRED, True))
    openssl = shutil.which("openssl")
    if not openssl:
        print("skipped: a self-signed certificate (no openssl)")
        return
    with tempfile.TemporaryDirectory() as folder:
        key, cert = os.path.join(folder, "key"), os.path.join(folder, "cert")
        subprocess.run([openssl, "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
                        "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost",
                        "-keyout", key, "-out", cert], check=True, capture_output=True)
        server = http.server.HTTPServer(("127.0.0.1", 0), http.server.BaseHTTPRequestHandler)
        server.handle_error = lambda *a: None
        tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        tls.load_cert_chain(cert, key)
        server.socket = tls.wrap_socket(server.socket, server_side=True)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            github.fetch("https://localhost:%d/" % server.server_address[1], 10)
            got = "accepted"
        except errors.DownloadError as e:
            got = "certificate" if "CERTIFICATE_VERIFY_FAILED" in str(e) else str(e)
        check("HTTPS: self-signed certificate refused", got, "certificate")
        server.shutdown()


def network():
    with FakeUltimate(memory=RUNS) as u:
        port = u.ports["http"]
        info = ultimate.Rest("127.0.0.1", port).info()
        check("REST: model", info.model, "Ultimate 64 Elite 3.15a")
        check("REST: GeoUltra runs", ultimate.Rest("127.0.0.1", port).geos_state(), "running")
        u.info["product"] = "Ultimate 64 Elite (V1.49) 3.16"
        u.info["firmware_version"] = "3.16"
        check("REST: firmware in the name once", ultimate.Rest("127.0.0.1", port).info().model,
              "Ultimate 64 Elite (V1.49) 3.16")

        def look(host):                 # one Ultimate among silent addresses
            return ultimate.probe("127.0.0.1", port) if host == "192.168.7.64" else None
        steps = []
        found = ultimate.search(ultimate.neighbours(["192.168.7.2"]),
                                lambda *s: steps.append(s), look=look)
        check("search: finds it", [(h, i.hostname) for h, i in found],
              [("192.168.7.64", "fake-u64")])
        check("search: 253 addresses, not the PC's own", steps[-1], (253, 253))
        check("search: stopped", error(ultimate.search, ["192.168.7.1", "192.168.7.2"],
                                       None, lambda: True, look), "Cancelled")
        u.info["product"] = "Some printer"
        check("search: another device with a web page", ultimate.probe("127.0.0.1", port), None)
    check("search: nothing at the address", ultimate.probe("127.0.0.1", port), None)
    with FakeUltimate() as u, ultimate.Stick("127.0.0.1", port=u.ports["ftp"]) as stick:
        check("find the start folder", ultimate.find_start_folders(stick), ["/USB0/apps/geoultra"])
        full_stick(check)
    for text, want in (("192.168.1.64", "192.168.1.64"), (" http://ultimate-64/ ", "ultimate-64"),
                       ("300.1.1.1", None), ("a b", None), ("host/path", None), ("x\r\ny", None),
                       ("u@h", None), ("", None)):
        try:
            got = ultimate.clean_address(text)
        except errors.CompanionError:
            got = None
        check("address %r" % text, got, want)
    for text, want in (("usb0/GEOULTRA/", "/usb0/GEOULTRA"), ("/USB0/a b", "/USB0/a b"),
                       ("/", None), ("/USB0/../SD", None), ("/USB0/*", None), ("/USB0/a\nb", None)):
        try:
            got = ultimate.clean_folder(text)
        except errors.CompanionError:
            got = None
        check("folder %r" % text, got, want)


def settings_file():
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, "settings.json")
        os.environ["GEOULTRA_COMPANION_SETTINGS"] = path
        s = settings.Settings.load()
        check("settings: none yet", (s.ultimates, s.damaged), ([], None))
        s.ultimates.append({"name": "Büro", "address": "192.168.1.64", "folder": "/USB0/x",
                            "machine": "C128", "installed": None})
        check("settings: betas on at first (until 1.0)", s.betas, True)
        s.betas, s.language = False, "de"
        s.save()
        t = settings.Settings.load()
        check("settings: round trip", (t.ultimates, t.betas, t.language), (s.ultimates, False, "de"))
        for text in ("{", "[]", "\xff\xfe"):
            with open(path, "wb") as f:
                f.write(text.encode("latin-1"))
            t = settings.Settings.load()
            check("settings: damaged %r is kept aside" % text,
                  (t.ultimates, bool(t.damaged) and os.path.exists(t.damaged),
                   os.path.exists(path)), ([], True, False))
        with open(path, "w") as f:
            json.dump({"ultimates": [1, {"name": 5}, {"address": "a", "machine": "Amiga"}],
                       "betas": "x", "language": 3}, f)
        t = settings.Settings.load()
        check("settings: odd values", (t.ultimates, t.betas, t.language),
              ([{"name": "a", "address": "a", "folder": "", "machine": "C64", "installed": None}],
               True, ""))
        if os.geteuid() if hasattr(os, "geteuid") else False:
            os.chmod(folder, stat.S_IRUSR | stat.S_IXUSR)
            try:
                s.save()
                got = "saved"
            except OSError:
                got = "error"
            os.chmod(folder, stat.S_IRWXU)
            check("settings: a folder that cannot be written", got, "error")
        del os.environ["GEOULTRA_COMPANION_SETTINGS"]


def build_information():
    """A standalone build's file, git, neither; and nothing personal in the
    lines for a bug report."""
    def built(frozen, folder):
        info._build.cache_clear()
        with mock.patch.object(sys, "frozen", frozen, create=True), \
                mock.patch.object(info, "root", lambda: folder):
            return info.build()
    i18n.use("en")
    with tempfile.TemporaryDirectory() as folder:
        # standalone: from the file
        os.makedirs(os.path.join(folder, "tools", "companion"))
        path = os.path.join(folder, "tools", "companion", info.BUILD_FILE)
        check("build: standalone without the file", built(True, folder), "unknown")
        for title, text, want in (
                ("standalone", '{"date": "2026-12-24", "commit": "%s", "version": "0.9.0"}'
                 % ("ab12" * 10), "2026-12-24, commit ab12ab12ab12"),
                ("a damaged file", '{"date": ', "unknown"),
                ("no date in the file", '{"commit": "ab12ab12"}', "unknown"),
                ("another text in the file", '{"date": "/home/x", "commit": "x"}', "unknown"),
                ("a list in the file", "[]", "unknown")):
            with open(path, "w", encoding="utf-8") as f:
                f.write(text)
            check("build: " + title, built(True, folder), want)
        # from source, no checkout: git is not asked, the file does not count
        check("build: from source, no checkout", built(False, folder), "from source")

        # from source with git, and with a git that fails or hangs
        if shutil.which("git"):
            for args in (["init", "-q"], ["-c", "user.name=T", "-c", "user.email=t@example.org",
                                          "-c", "commit.gpgsign=false", "commit", "-q",
                                          "--allow-empty", "-m", "x",
                                          "--date=2026-01-02T12:00:00+0000"]):
                subprocess.run(["git", *args], cwd=folder, check=True, env={
                    **os.environ, "GIT_COMMITTER_DATE": "2026-01-02T12:00:00+0000"})
            head = subprocess.run(["git", "rev-parse", "HEAD"], cwd=folder, check=True,
                                  stdout=subprocess.PIPE, text=True).stdout.strip()
            check("build: from source with git", built(False, folder),
                  "from source, commit %s of 2026-01-02" % head[:12])
        else:
            os.mkdir(os.path.join(folder, ".git"))
        check("build: no git on the PC", info.from_git(folder, os.path.join(folder, "none")), None)
        for title, fault in (("hangs", subprocess.TimeoutExpired("git", 2)),
                             ("fails", subprocess.CalledProcessError(128, "git"))):
            with mock.patch.object(info.subprocess, "run", side_effect=fault) as run:
                check("build: git " + title, info.from_git(folder, "git"), None)
                check("build: git %s: has a time limit" % title,
                      run.call_args.kwargs["timeout"] <= 5)
    info._build.cache_clear()

    lines = info.lines("8.6.14")
    check("info: the lines", [what for what, _value in lines],
          ["Version", "Build", "Python", "Tk", "Operating system", "Copyright", "Licence",
           "Written with", "Project"])
    # (the author's name and the project's address are meant to be there)
    own = "\n".join(value for what, value in lines if what not in ("Copyright", "Project"))
    for title, private in (("user name", getpass.getuser()), ("home folder", str(Path.home())),
                           ("PC name", platform.node()), ("program folder", str(ROOT))):
        check("info: no " + title, bool(private) and private.lower() in own.lower(), False)
    check("info: no address", re.findall(r"\d+\.\d+\.\d+\.\d+", own), [])
    check("info: as text", info.text("8.6.14").splitlines()[:2],
          ["GeoUltra Companion", "Version: " + VERSION])


def pictures():
    """The Companion's pictures are those mkcompanion.py makes today."""
    try:
        from PIL import Image
    except ImportError:
        print("skipped: pictures (no Pillow)")
        return
    kept = ROOT / "tools" / "companion" / "pictures"

    def dots(file):
        with Image.open(file) as image:
            return image.size, image.convert("RGBA").tobytes()
    with tempfile.TemporaryDirectory() as folder:
        subprocess.run([sys.executable, ROOT / "tools" / "dev" / "splash" / "mkcompanion.py",
                        folder], check=True)
        names = sorted(os.listdir(folder))
        check("pictures: the files", sorted(os.listdir(kept)), names)
        check("pictures: as the start screen's drawing (else: make companion-pictures)",
              [n for n in names if dots(kept / n) != dots(os.path.join(folder, n))], [])


def source_texts():
    """{text: plural or None} of every _() and ngettext() in the source."""
    out = {}
    for file in sorted((ROOT / "tools" / "companion").glob("*.py")):
        for node in ast.walk(ast.parse(file.read_text(encoding="utf-8"))):
            if (isinstance(node, ast.Call) and isinstance(node.func, ast.Name)
                    and node.func.id in ("_", "ngettext")):
                first = node.args[0]
                if isinstance(first, ast.Constant):
                    out[first.value] = (node.args[1].value if node.func.id == "ngettext" else None)
                elif file.name != "i18n.py":
                    check("a text that can be translated in %s:%d" % (file.name, node.lineno),
                          False)
    return out


def texts():
    fields = re.compile(r"\{\w*\}")
    here = source_texts()
    for code in i18n.LANGUAGES:
        if code == "en":
            continue
        po = i18n.read_po(os.path.join(i18n.folder(), "companion-%s.po" % code))
        po.pop("")
        check("%s: every text translated" % code, sorted(set(here) - set(po)), [])
        check("%s: no texts left over" % code, sorted(set(po) - set(here)), [])
        check("%s: the same {fields}" % code,
              [k for k, forms in po.items() for f in forms
               if sorted(fields.findall(f)) != sorted(fields.findall(k))], [])
        check("%s: plurals" % code, [k for k, v in here.items() if (len(po.get(k, [])) > 1)
                                     != (v is not None)], [])
    recipe = open(os.path.join(ROOT, ".github", "workflows", "companion.yml")).read()
    check("the built Companion has every language's file",
          sorted(re.findall(r"--add-data lang/companion-(\w+)\.po:lang\n", recipe)),
          sorted(c for c in i18n.LANGUAGES if c != "en"))
    i18n.use("de")
    check("de: a text", i18n._("Start folder"), "Startordner")
    check("de: plural", [i18n.ngettext("{n} Ultimate found.", "{n} Ultimates found.", n)
                         for n in (0, 1, 2)],
          ["{n} Ultimates gefunden.", "{n} Ultimate gefunden.", "{n} Ultimates gefunden."])
    german = " ".join(f for forms in i18n.read_po(os.path.join(
        i18n.folder(), "companion-de.po")).values() for f in forms)
    check("de: no du, no Ihr", re.findall(r"\b([Dd]u|[Dd]ein\w*|Ihr\w*|Ihnen)\b", german), [])
    i18n.use("en")
    check("en: plural", i18n.ngettext("{n} file", "{n} files", 1), "{n} file")
    old = {k: os.environ.pop(k, None) for k in ("LC_ALL", "LC_MESSAGES", "LANG")}
    for value, want in (("de_AT.UTF-8", "de"), ("nl_NL.UTF-8", "nl"), ("Dutch_Netherlands", "nl"),
                        ("fr_FR.UTF-8", "fr"), ("nb_NO.UTF-8", "no"), ("no_NO", "no"), ("Polish_Poland", "pl"),
                        ("fi_FI.UTF-8", "fi"), ("pt_PT.UTF-8", "en"), ("C", "en")):
        os.environ["LANG"] = value
        check("language of the PC: " + value, i18n.system_language(), want)
    del os.environ["LANG"]
    os.environ.update({k: v for k, v in old.items() if v is not None})


def years():
    kept = info._build
    try:
        for date, wanted in (("2026-12-25", "2026"), ("2027-01-03", "2026-2027"), (None, "2026")):
            info._build = lambda d=date: ("source", (d, "abc") if d else None)
            check("the years of a build of %s" % date, info.rights(), wanted + " Xander Mol")
    finally:
        info._build = kept


if __name__ == "__main__":
    for part in (archives, releases, network, settings_file, build_information, pictures, texts, years):
        part()
    finish()
