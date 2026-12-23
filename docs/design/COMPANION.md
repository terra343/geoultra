# GeoUltra Companion: the PC side in one program (design)

Status: designed 2026-12-18 (the user's idea: the upgrade tool, a PC
print receiver and a window over the PC tools combined in one program
instead of separate scripts). **Step 1 (upgrade) is built, 2026-12-23**,
with the window, the list of Ultimates and the settings ("As built"
below), tested against fakes on Linux only; steps 2 and 3 are not
started. Nothing here changes the C64 side.

## Why one program

- One thing to install and start; the Ultimate's address entered once.
- Upgrading, fetching prints and moving documents all use the same
  connection to the stick (the Ultimate's FTP server).
- The command-line tools stay as they are (scripts and the tests keep
  using them); the companion calls their functions, it does not copy
  them.

## Technique

- Python 3 with tkinter (part of Python on Windows, macOS and most
  Linux distributions: nothing extra to install for users who already
  run the tools). `tools/companion.py`, its parts in `tools/companion/`.
- FTP with `ftplib` (standard library). The Ultimate's address and the
  folder GeoUltra is started from are kept in a small settings file in
  the user's home folder (never in the repository).
- Ghostscript, when installed, for PostScript to PDF; without it the
  `.ps` file is only fetched.
- Every action that writes to the stick first checks that GeoUltra is
  not running (as `tools/dev/geosup.py` does for `make deploy`): a disk
  image mounted by a running GeoUltra would get the old copy's blocks
  written into the new file. The check reads the Ultimate's REST
  interface; when it is not reachable the companion asks.
- UI text in sentence case, in English and German (gettext, as
  LOCALISATION.md).

## Step 1: upgrade

- Choose a release archive (`geoultra-<version>-crt.zip`) or let the
  companion fetch the latest from GitHub Releases (asked, not
  automatic).
- Shows the version on the stick (`SETTINGS.INI [system] version=`) and
  the version in the archive.
- Backup: the old `geoultra64.crt` and `.cfg` kept as
  `geoultra64-<old version>.crt/.cfg`, and on request the whole
  `GEOULTRA` folder copied to the PC.
- Copies `geoultra64.crt` and `geoultra64.cfg` (and on request the
  manuals and samples) to the start folder; never touches the user's
  files in `GEOULTRA` (INI files, images, fonts, prints).
- Ends with what the manual's "Upgrading" section says happens at the
  first start (the "updated" note, `HIBERNAT.OLD`).

## Step 2: prints (decided with the user, 2026-12-23)

**In 1.0: fetching, and PDFs of our own PostScript.**
- The route is files: the Companion looks into `GEOULTRA/print` over FTP
  every few seconds while its window is open (a switch): PDFs from GU PDF,
  `.ps` from GU PostScript and the geoLaser pickup. No network printer
  driver on the C64.
- A file is fetched only once its size stays the same (GU PDF writes for a
  while), to a folder on the PC, and compared in length.
- A new print is saved and shown in the list, with a message; **Open** and
  **Print** are buttons. Settings: open it at once, or print it at once.
- It stays on the stick; **Delete** is a button, asked, only for files
  fetched. (Plain files, not inside an image: safe while GeoUltra runs.)
- `.ps` from GU PostScript to PDF: own Python code for the PostScript
  GeoUltra writes itself (GU PostScript and `gwps.py`: one known set of
  procedures), nothing to install; checked against Ghostscript's result
  page by page. In 1.0 by the user's wish of the same day. Any other `.ps`
  (geoLaser) is recognised, saved as it is, and the list says so.

**In 1.1: other PDFs and sources.**
- Other `.ps` files (geoLaser) with Ghostscript when it is installed;
  without it the Companion says where to get it. Ghostscript is not
  shipped with it (size, AGPL).
- geoWrite documents printed directly, from an image or the PC, without
  GEOS (`gwtool ps`, then as above).
- geoPaint pictures to PDF or PNG, in colour (`gptool`).
- The Ultimate's virtual printer: its pages (PNG or raw) fetched from the
  folder it writes to, also from other C64 programs, and joined to one PDF.

**Later:** geoPublish documents, once the format is known well enough
(docs/reference/GEOPUBLISH_FORMAT.md).

## Step 3: tools

Windows over the existing tools, each a tab, with the same options as
their commands (TOOLS_MANUAL.md stays the reference):

- geoWrite documents: Word and Markdown to and from geoWrite (`gwtool`),
  PostScript (`gwtool ps`).
- geoPaint pictures (`gptool`).
- GEOS disk images: list, extract, add files, CVT (`geosdisk`); a
  picked image can be copied to or from the stick.
- Fonts (`mkgeosfont`), the applications image (`mkappsdnp`).

## After 1.0: files, AI and gush (the user, 2026-12-23)

Agreed with the user, in this order; none of it built or tried yet. 1.0
keeps the upgrade step.

**1.1, first: a file manager for disk images.** Two panes (the PC and
the stick; either can show the inside of an image).
- Make, list, add, extract, delete, rename, folders (DNP): D64, D71, D81
  and DNP, all by `geosdisk.py`, which has them already; also between two
  images.
- Resize a DNP (`geosdisk.py resize`): says beforehand whether the files
  fit.
- G64: opened and converted to D64 only. GeoUltra cannot mount a G64 and
  `cbmarc.py` only reads it; the conversion loses the copy protection,
  and the window says so.
- An image on the stick is fetched whole, changed on the PC, sent back as
  `.part`, read back and compared, then renamed (the upgrade's way).
  **Never while GeoUltra runs:** it may have the image mounted and would
  write old blocks into it. So `ultimate.py`'s list of own names (`_OWN`)
  is not enough here: the user's own files need a rule of their own (only
  the file chosen, the old one kept until the new one is checked).
- Drag and drop: inside the window with tkinter alone; to and from the
  PC's own file manager needs a library (`tkinterdnd2`), so only in the
  standalone programs. From source: buttons.

**1.1, then: commands and AI.** The same functions without the window
(`companion.py <command>`), and an MCP server over them for AI agents.
Reading only by default; writing is a switch the user turns on, for
folders they choose, with a copy of the old file first.

**1.1, then: gush scripts.** Written and kept on the PC, sent to the
stick. A new gush command waits for scripts in a folder, runs them and
writes their output to a file there, which the Companion shows. (A plain
file on the stick, not in an image, may be written while GeoUltra runs.)

**1.2: a live console.** gush makes the connection to the Companion, as
`wget` does: the Ultimate has no listening sockets (NETWORK.md). Only
while gush is the program in front. The connection is not encrypted, so
off by default and with a pairing code.

## Decided (the user, 2026-12-18)

- **Platforms:** Windows, macOS and Linux, all three from day one.
- **Toolkit:** tkinter (ttk themes), part of Python; nothing extra to
  install.
- **Packaging:** run from source (`python3 tools/companion.py`) and as a
  standalone program per system, built by GitHub Actions with
  PyInstaller: a Windows .exe, a macOS .app (unsigned: the manual
  explains right-click > Open at the first start), a Linux AppImage.
- **Releases from GitHub:** on request ("check for update"): the newest
  release shown and installed in one go; betas (pre-releases) a choice,
  on by default until GeoUltra 1.0 (the user, 2026-12-23): then off
  (settings.py).
- **Name:** GeoUltra Companion.
- **Ultimates:** a list of several (e.g. a U64 and a C128 with an
  Ultimate II+), each with a name the user gives; added by typing an
  address or by "search" (a scan of the local network: the Ultimates
  found, with model and firmware from their REST answer). Every action
  names the Ultimate it acts on.
- **Prints:** a list with fetch, convert, open and delete; a "watch"
  switch fetches new prints while the window is open. Nothing is
  deleted on the stick unless asked.
- **Languages:** English and German from the start, through the same
  localisation as the C64 side (LOCALISATION.md): gettext PO files
  (`lang/companion-<language>.po`, read with Python's gettext), the AI
  translation with corrections through Weblate, and every language pack
  covering the Companion too.
- **Order:** step 1 (upgrade) first: it also brings the window, the
  device list and the settings that steps 2 and 3 reuse.

- **Downloads:** separate per system on the release page (the
  Companion is not in the crt zip, which stays small).
- **Manual:** its own, in English and German (the user, 2026-12-23:
  `docs/manuals/de/COMPANION_HANDBUCH.md`), `docs/manuals/COMPANION_MANUAL.md` with a PDF:
  short and task-based (install per system, add an Ultimate, upgrade,
  prints, tools).
- **The C128 version** (docs/design/C128.md): the upgrade picks the
  cartridge by the Ultimate's machine.

## As built: step 1 (2026-12-23)

- **Files:** `tools/companion.py` starts it; `tools/companion/` holds the
  parts (listed in its `__init__.py`), only `window.py` needs a display.
  Manual: `docs/manuals/COMPANION_MANUAL.md`.
- **The order of an upgrade** is in `upgrade.py`'s header: everything is
  uploaded as `<name>.part`, read back and compared; then only renames,
  `geoultra64.crt` last. The Ultimate's FTP server does not replace a
  file by a rename, so between two renames there is no `geoultra64.crt`
  for a moment, with both versions whole beside it; each rename step
  looks at what is there, so a retry (four tries) or the next upgrade
  finishes the work. The server answers "226" to an upload that broke off
  as well: only the reading back counts.
- **What it can write** is one list of names in `ultimate.py` (`_OWN`);
  everything that writes, renames or deletes goes through that check.
- **Is GeoUltra running?** Stricter than `tools/dev/geosup.py`: "GEOS
  BOOT" in memory without the bitmap screen, and no answer, are both
  "cannot tell", and the user is asked (geosup.py takes both as "no"):
  the Ultimate's own menu may be open over a running GeoUltra. Not
  checked on hardware what `$D011` reads then.
- **Versions:** the installed one is read from the cartridge itself (the
  kernal's version block, `$C0E0` and `$C0F5`; `archive.crt_version`);
  `SETTINGS.INI` only says which one last ran, and is read from the folder
  GeoUltra itself would use (`home=`, one step each way, as module 166).
  Neither knows the beta. The Companion keeps the version and SHA-256 of what it
  installed in its own settings, so its backups are named exactly
  (`geoultra64-0.9.4-beta5.crt`) when the file is still that one.
- **Backups** are never written over: a taken name gets `-2`, `.crt` and
  `.cfg` always the same (the Ultimate finds the `.cfg` by the name).
- **PO files** are read by an own reader (`i18n.py`), not through msgfmt
  and `gettext`: a corrected file counts at once.
- **The search** covers the /24 networks of the PC's private addresses.
- **Network password** (REST and FTP): asked for, kept until the end of
  the program, never saved.
- **The manuals** on request are the three PDFs; README.pdf, LICENSE and
  READ_ME_FIRST.txt are not copied (common names, perhaps another
  program's in the user's folder).
- **Standalone programs:** `.github/workflows/companion.yml`, by hand
  only, publishes nothing; not run yet. The PyInstaller step was tried on
  Linux. They need certifi for GitHub's certificates.
- **Splash screen** (`Splash` in `window.py`): at least 1.5 seconds, gone
  on a click or a key; any fault in it is ignored and the window opens.
  `--no-splash` leaves it out. It looks like GeoUltra's own start screen:
  the U and the window, the icons, "GeoUltra", then the black band with
  the idi8b logo, version and build.
- **Pictures and icons** (`tools/companion/pictures/`, in git): made by
  `tools/dev/splash/mkcompanion.py` (`make companion-pictures`) from
  `mksplash.py`'s drawing, which it imports and does not change; a test
  tells when they are behind. The program only enlarges them by whole
  factors, twice as much on a screen with small pixels. The icon is the U
  with its shadow: the window's, `icon.ico`, `icon.icns`, the AppImage's.
- **Build information** (`info.py`): a standalone program has
  `buildinfo.json` (date, commit, version), written by
  `tools/dev/companionbuild.py` before PyInstaller and not in git; from
  source git is asked (two seconds at most, only when there is a
  `.git`), otherwise "from source". Help > Info shows it, with a copy for
  bug reports that has nothing personal in it.
- **Tests:** `make test-companion` (fakes on localhost).

Open:
- A test with a real Ultimate, and on Windows and macOS.
- The splash screen on macOS and Windows, and with a window manager.
- LICENSE beside the standalone programs, once they are published.
- The icons of the Windows and macOS programs, not seen yet.
- The C128 cartridge (type 1 subtype 2) is recognised in an archive and
  refused; the list already has the machine of each Ultimate.
- Going into `make regression`, and `lang/companion-de.po` into Weblate.
