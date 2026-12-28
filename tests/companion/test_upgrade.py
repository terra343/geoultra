"""The Companion's upgrade against a fake Ultimate on localhost
(fakes.py): a normal upgrade, GeoUltra running or not to be checked, a
connection that breaks at every single FTP command, the backups, the
manuals and samples, the copy of GEOULTRA to the PC, the password.

Usage: tests/companion/test_upgrade.py   (or make test-companion)
"""
import os
import tempfile

from fakes import (BASIC, CFG, NEW_CFG, NEW_CRT, OFF, OLD_CFG, OLD_CRT, RUNS, START, USER_FILES,
                   Answers, FakeUltimate, check, crt, finish, members, release, versioned)
from companion import archive, errors, ultimate, upgrade

OLD = {"geoultra64.crt": OLD_CRT, "geoultra64.cfg": OLD_CFG}
DONE = {"geoultra64.crt": NEW_CRT, "geoultra64.cfg": NEW_CFG,
        "geoultra64-0.9.3.crt": OLD_CRT, "geoultra64-0.9.3.cfg": OLD_CFG}


def fails(work):
    """The class name of the error WORK ends with, "" for none."""
    try:
        work()
    except errors.CompanionError as e:
        return type(e).__name__
    return ""


def normal():
    with FakeUltimate() as u:
        result = u.upgrade().run()
        check("normal upgrade: the files", u.start_files(), DONE)
        check("normal upgrade: the user's files as before", u.user_files_same())
        check("normal upgrade: the old version", result.old_version, "0.9.3")
        check("normal upgrade: what was kept", sorted(result.kept),
              ["geoultra64-0.9.3.cfg", "geoultra64-0.9.3.crt"])
        u.ftp.log.clear()
        result = u.upgrade().run()
        check("again: nothing to do", (result.changed, u.start_files()), (False, DONE))
        check("again: nothing written", [c for c, a in u.ftp.log if c in
                                         ("STOR", "RNTO", "DELE", "MKD")], [])


def running():
    for title, memory, yes, want in (
            ("GeoUltra runs", RUNS, True, "GeosRunning"),
            ("left in memory, answer no", BASIC, False, "Cancelled"),
            ("left in memory, answer yes", BASIC, True, ""),
            ("cannot be checked, answer no", None, False, "Cancelled"),
            ("cannot be checked, answer yes", None, True, "")):
        with FakeUltimate(memory=memory) as u:
            ui = Answers(yes)
            check(title, fails(u.upgrade(ui=ui).run), want)
            check(title + ": files", u.start_files(), OLD if want else DONE)
            check(title + ": asked", len(ui.asked), 0 if memory is RUNS else 1)
            if want:
                check(title + ": no FTP at all", u.ftp.log, [])
    with FakeUltimate() as u:
        # GeoUltra started while the files were being copied: from the second check on
        def started(path):
            if "C006" in path:
                u.memory = RUNS
        u.after_request = started
        check("GeoUltra started during the copy", fails(u.upgrade().run), "GeosRunning")
        check("GeoUltra started during the copy: files", u.start_files(), OLD)


def no_device():
    with FakeUltimate() as u:
        entry, ports = u.entry, u.ports
    job = upgrade.Upgrade(entry, release(), Answers(False), ports=ports, wait=0)
    check("no device: asked, then stopped", fails(job.run), "Cancelled")
    job = upgrade.Upgrade(entry, release(), Answers(True), ports=ports, wait=0)
    check("no device, answer yes", fails(job.run), "NotReachable")
    with FakeUltimate() as u:
        u.ftp.dead = True
        check("FTP does not answer", fails(u.upgrade().run), "NotReachable")


def broken():
    """The connection breaks at each FTP command in turn: before it, or
    after it was done but before its answer (a transfer: halfway); it comes
    back at once, or not at all. Afterwards the start folder must hold a
    whole old or new version (or, in the middle of the last renames, both
    under other names), and a second upgrade must finish the work."""
    new, user_disk = release(), {START + "/samples/geoultra-samples.d81": b"the user's own"}
    for title, options, every in (("", {}, 1),
                                  (" with manuals and samples",
                                   {"manuals": True, "samples": True}, 9)):
        with FakeUltimate() as u:
            u.fs.files.update(user_disk)
            u.before = dict(u.fs.files)
            u.upgrade(new, **options).run()
            count = len(u.ftp.log)
            for after in (False, True):
                for dies in (False, True):
                    bad, late = [], 0
                    for at in range(1, count + 1, every):
                        u.fs.files = dict(u.before)
                        u.cut(at, after, dies)
                        error = fails(u.upgrade(new, **options).run)
                        command = u.ftp.log[at - 1]
                        whole, missing = state(u.start_files(), error)
                        late += missing
                        u.repair()
                        again = fails(u.upgrade(new, **options).run)
                        f = u.start_files()
                        finished = (not again and f["geoultra64.crt"] == NEW_CRT
                                    and f["geoultra64.cfg"] == NEW_CFG
                                    and OLD_CRT in f.values() and b"the user's own" in f.values()
                                    and not any(n.endswith(".part") for n in f))
                        if not (whole and finished and u.user_files_same()):
                            bad.append((at, command, error, again, sorted(f)))
                    check("breaks %s command 1-%d%s, %s" % (
                        "during" if after else "before", count, title,
                        "for good" if dies else "back at once"), bad, [])
                    if dies and every == 1:
                        check("... of these with only .part and the backup left", late in (1, 2, 3))


def state(f, error):
    """(nothing is half in the start folder F, there is no geoultra64.crt)."""
    now = f.get("geoultra64.crt")
    if now is None:
        return (f.get("geoultra64.crt.part") == NEW_CRT
                and f.get("geoultra64-0.9.3.crt") == OLD_CRT and bool(error)), True
    if now == NEW_CRT:
        return (f.get("geoultra64.cfg") == NEW_CFG
                and f.get("geoultra64-0.9.3.crt") == OLD_CRT), False
    return now == OLD_CRT and bool(error), False


def refusals():
    with FakeUltimate() as u:
        u.ftp.lose = r"\.crt\.part$"
        check("upload arrives half (stick full)", fails(u.upgrade().run), "Refused")
        check("upload arrives half: files", u.start_files(), OLD)
    with FakeUltimate() as u:
        u.ftp.deny = r"/geoultra64\.crt$"
        check("last rename refused", fails(u.upgrade().run), "Refused")
        f = u.start_files()
        check("last rename refused: both versions whole",
              (f.get("geoultra64-0.9.3.crt"), f.get("geoultra64.crt.part")), (OLD_CRT, NEW_CRT))
        u.ftp.deny = None
        check("... the second try stopped", fails(u.upgrade(ui=Answers(stop_at="Copying")).run),
              "Cancelled")
        f = u.start_files()
        check("... the old version and a .part still there",
              (f.get("geoultra64-0.9.3.crt"), "geoultra64.crt.part" in f), (OLD_CRT, True))
        check("... the third finishes", (fails(u.upgrade().run),
                                         u.start_files().get("geoultra64.crt")), ("", NEW_CRT))
    with FakeUltimate(dict(USER_FILES)) as u:
        u.fs.folders.add(START)
        check("no GeoUltra in the folder", fails(u.upgrade().run), "CompanionError")
        check("no GeoUltra in the folder: nothing written", u.start_files(), {})
    with FakeUltimate() as u:
        u.entry["folder"] = "/USB0/elsewhere"
        check("no such folder", fails(u.upgrade().run), "CompanionError")
        u.entry.update(folder=START, machine="C128")
        check("a C128 is refused", fails(u.upgrade().run), "CompanionError")
        check("refused: files", u.start_files(), OLD)
    for stop in ("Reading", "Copying"):
        with FakeUltimate() as u:
            check("stopped while " + stop.lower(), fails(u.upgrade(ui=Answers(stop_at=stop)).run),
                  "Cancelled")
            check("stopped while %s: files" % stop.lower(), u.start_files(), OLD)


def backups():
    with FakeUltimate() as u:
        u.upgrade().run()
        newer = crt(3)
        files = members("0.9.10")
        files["geoultra-0.9.10-crt/geoultra64.crt"] = newer
        result = u.upgrade(release(files)).run()
        check("a taken backup name: the next one", sorted(result.kept),
              ["geoultra64-0.9.3-2.cfg", "geoultra64-0.9.3-2.crt"])
        check("a taken backup name: contents", u.start_files(),
              {**DONE, "geoultra64.crt": newer, "geoultra64-0.9.3-2.crt": NEW_CRT,
               "geoultra64-0.9.3-2.cfg": NEW_CFG})
    with FakeUltimate() as u:
        u.fs.files.update({START + "/geoultra64-0.9.3.crt": OLD_CRT,
                           START + "/geoultra64-0.9.3.cfg": OLD_CFG})
        u.upgrade().run()
        check("the same backup is there already", u.start_files(), DONE)
    with FakeUltimate() as u:
        u.entry["installed"] = {"version": "0.9.3-beta4a", "sha256": upgrade.sha256(OLD_CRT)}
        check("the version the Companion installed itself", u.upgrade().run().old_version,
              "0.9.3-beta4a")
        check("... in the backup's name", "geoultra64-0.9.3-beta4a.crt" in u.start_files())
    with FakeUltimate({START + "/geoultra64.crt": OLD_CRT}) as u:
        result = u.upgrade().run()
        check("no settings, no .cfg", (result.old_version, result.kept),
              ("", ["geoultra64-old.crt"]))
    with FakeUltimate() as u:           # started from GEOULTRA itself
        u.entry["folder"] = "/USB0/GEOULTRA"
        u.fs.files.update({"/USB0/GEOULTRA/geoultra64.crt": OLD_CRT,
                           "/USB0/GEOULTRA/geoultra64.cfg": OLD_CFG})
        u.upgrade(manuals=True, samples=True).run()
        check("start folder GEOULTRA: the user's files as before",
              all(u.fs.files.get(p) == d for p, d in USER_FILES.items()))
        check("start folder GEOULTRA: upgraded", u.fs.files["/USB0/GEOULTRA/geoultra64.crt"],
              NEW_CRT)


def extras():
    with FakeUltimate() as u:
        u.fs.files[START + "/GEOULTRA_MANUAL.pdf"] = b"%PDF old"
        u.fs.files[START + "/samples/geoultra-samples.d81"] = b"changed by the user"
        u.upgrade(manuals=True, samples=True).run()
        f, new = u.start_files(), release().files
        check("manuals and samples: contents", {n: f.get(n) for n in new}, new)
        check("a changed sample disk is kept", f["samples/geoultra-samples-0.9.3.d81"],
              b"changed by the user")
        check("nothing else is there", sorted(set(f) - set(new)),
              ["geoultra64-0.9.3.cfg", "geoultra64-0.9.3.crt",
               "samples/geoultra-samples-0.9.3.d81"])
    stick = ultimate.Stick("127.0.0.1", START)
    for path in ("SETTINGS.INI", "../GEOULTRA/SETTINGS.INI", "samples/letter.d81",
                 "geoultra64.crt/../x.crt", "geoultra64-../x.crt", "", "print/geoultra64.crt",
                 "geoultra64.crt\n"):
        try:
            stick.delete(path)
            got = "deleted"
        except AssertionError:
            got = "refused"
        check("other names are out of reach: %r" % path, got, "refused")


def pc_copy():
    with tempfile.TemporaryDirectory() as folder, FakeUltimate() as u:
        u.entry["name"] = "My: U64"
        u.fs.files["/USB0/GEOULTRA/print/a:b?.txt"] = b"odd name"
        u.fs.files["/USB0/GEOULTRA/print/A_B_.txt"] = b"clashes with it"
        u.fs.files["/USB0/GEOULTRA/con.txt"] = b"reserved in Windows"
        result = u.upgrade(pc_folder=folder).run()
        got = {}
        for where, _dirs, names in os.walk(result.pc_copy):
            for name in names:
                path = os.path.join(where, name)
                with open(path, "rb") as f:
                    got[os.path.relpath(path, result.pc_copy).replace(os.sep, "/")] = f.read()
        want = {p[len("/USB0/GEOULTRA/"):]: d for p, d in USER_FILES.items() if "GEOULTRA" in p}
        check("copy to the PC: the files", {k: got.get(k) for k in want}, want)
        check("copy to the PC: odd names", (got.get("print/a_b_.txt"), got.get("print/A_B_-2.txt"),
                                           got.get("_con.txt")),
              (b"odd name", b"clashes with it", b"reserved in Windows"))
        check("copy to the PC: one folder", len(os.listdir(folder)), 1)
        check("copy to the PC: then upgraded", u.start_files(), DONE)
    with tempfile.TemporaryDirectory() as folder, FakeUltimate() as u:
        u.upgrade(pc_folder=folder).run()
        at = next(i for i, c in enumerate(u.ftp.log, 1) if c == ("RETR", "own font.cvt"))
    with tempfile.TemporaryDirectory() as folder, FakeUltimate() as u:
        u.cut(at, after=True, dies=True)
        check("copy to the PC breaks: no upgrade", fails(u.upgrade(pc_folder=folder).run),
              "NotReachable")
        check("copy to the PC breaks: files", (u.start_files(), os.listdir(folder)), (OLD, []))


def password():
    with FakeUltimate(password="geheim") as u:
        check("password missing", fails(u.upgrade(password="").run), "NeedPassword")
        check("password wrong", fails(u.upgrade(password="x").run), "NeedPassword")
        check("password wrong: files", u.start_files(), OLD)
        u.upgrade().run()
        check("password right", u.start_files(), DONE)


def cartridge_version():
    crt = versioned(OLD_CRT, 0, 9, 4)
    check("version of the cartridge", archive.crt_version(crt), "0.9.4")
    check("no version block: not told", archive.crt_version(OLD_CRT), "")
    check("no cartridge: not told", (archive.crt_version(b""), archive.crt_version(crt[:0x50])),
          ("", ""))
    # the backup is named after the cartridge, not after what last ran
    with FakeUltimate() as u:
        u.fs.files[START + "/geoultra64.crt"] = crt
        result = u.upgrade().run()
        check("backup named after the cartridge", (result.old_version, sorted(result.kept)),
              ("0.9.4", ["geoultra64-0.9.4.cfg", "geoultra64-0.9.4.crt"]))


def home():
    second = {"/USB1/GEOULTRA/SETTINGS.INI": b"[system]\r\nversion=0.9.2\r\n"}
    for title, files, want in (
            ("home: the first device", {**USER_FILES, **second}, ("/USB0/GEOULTRA", "0.9.3")),
            ("home: home=usb1", {"/USB0/GEOULTRA/SETTINGS.INI": b"[system]\nhome=usb1\n",
                                 **second}, ("/USB1/GEOULTRA", "0.9.2")),
            ("home: home=sd, not there", {"/USB0/GEOULTRA/SETTINGS.INI":
                                          b"[system]\nhome=sd\nversion=0.9.3\n"},
             ("/USB0/GEOULTRA", "0.9.3")),
            # the user's stick and card, 2026-12-23: each names the other, and
            # GeoUltra goes back to the first
            ("home: each names the other", {"/USB0/GEOULTRA/SETTINGS.INI":
                                            b"[system]\nhome=sd\nversion=0.9.4\n",
                                            "/SD/GEOULTRA/SETTINGS.INI":
                                            b"[system]\nhome=usb0\nversion=0.9.2\n"},
             ("/USB0/GEOULTRA", "0.9.4")),
            ("home: the other says first", {"/USB0/GEOULTRA/SETTINGS.INI":
                                            b"[system]\nhome=sd\nversion=0.9.4\n",
                                            "/SD/GEOULTRA/SETTINGS.INI":
                                            b"[system]\nhome=first\nversion=0.9.2\n"},
             ("/USB0/GEOULTRA", "0.9.4")),
            ("home: the other names itself", {"/USB0/GEOULTRA/SETTINGS.INI":
                                              b"[system]\nhome=sd\nversion=0.9.4\n",
                                              "/SD/GEOULTRA/SETTINGS.INI":
                                              b"[system]\nhome=sd\nversion=0.9.2\n"},
             ("/SD/GEOULTRA", "0.9.2")),
            ("home: a version that is none", {"/SD/GEOULTRA/SETTINGS.INI":
                                              b"[system]\nversion=../../x\n"},
             ("/SD/GEOULTRA", "")),
            # behind a hub and in a card reader (#14), before the SD card
            ("home: behind a hub", {"/USB12/GEOULTRA/SETTINGS.INI": b"[system]\nversion=0.9.6\n",
                                    "/SD/GEOULTRA/SETTINGS.INI": b"[system]\nversion=0.9.2\n"},
             ("/USB12/GEOULTRA", "0.9.6")),
            ("home: home=usb0l1", {"/USB0/GEOULTRA/SETTINGS.INI": b"[system]\nhome=usb0l1\n",
                                   "/USB0L1/GEOULTRA/SETTINGS.INI": b"[system]\nversion=0.9.6\n"},
             ("/USB0L1/GEOULTRA", "0.9.6")),
            ("home: none", {}, ("", ""))):
        with FakeUltimate(files) as u, ultimate.Stick("127.0.0.1", port=u.ports["ftp"]) as stick:
            check(title, ultimate.home_and_version(stick), want)


if __name__ == "__main__":
    assert CFG and OFF
    for part in (normal, running, no_device, broken, refusals, backups, extras, pc_copy, password,
                 home, cartridge_version):
        part()
    finish()
