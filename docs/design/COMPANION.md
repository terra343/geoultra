# GeoUltra Companion: the PC side in one program (design)

Status: design, decided 2026-12-18 (the user's idea: the upgrade tool, a PC
print receiver and a window over the PC tools combined in one program
instead of separate scripts). Not built yet; the steps below are its
order of work. Nothing here changes the C64 side.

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

## Step 2: prints

- Lists `GEOULTRA/print` (PDF from GU PDF, `.ps` from GU PostScript
  and the geoLaser pickup, Epson/MPS captures if any).
- Fetch to a PC folder; `.ps` to PDF with Ghostscript; open with the
  PC's viewer or send to the PC's printer.
- Delete on the stick after fetching (asked, or a setting).
- Optional "watch": new files fetched as they appear (a poll every few
  seconds while the window is open). A PDF still being written (the
  manual's note on GU PDF) is fetched only once its size stays the same.

## Step 3: tools

Windows over the existing tools, each a tab, with the same options as
their commands (TOOLS_MANUAL.md stays the reference):

- geoWrite documents: Word and Markdown to and from geoWrite (`gwtool`),
  PostScript (`gwtool ps`).
- geoPaint pictures (`gptool`).
- GEOS disk images: list, extract, add files, CVT (`geosdisk`); a
  picked image can be copied to or from the stick.
- Fonts (`mkgeosfont`), the applications image (`mkappsdnp`).

## Decided (the user, 2026-12-18)

- **Platforms:** Windows, macOS and Linux, all three from day one.
- **Toolkit:** tkinter (ttk themes), part of Python; nothing extra to
  install.
- **Packaging:** run from source (`python3 tools/companion.py`) and as a
  standalone program per system, built by GitHub Actions with
  PyInstaller: a Windows .exe, a macOS .app (unsigned: the manual
  explains right-click > Open at the first start), a Linux AppImage.
- **Releases from GitHub:** on request ("check for update"): the newest
  release shown and installed in one go; betas (pre-releases) a choice.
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
- **Manual:** its own, `docs/manuals/COMPANION_MANUAL.md` with a PDF:
  short and task-based (install per system, add an Ultimate, upgrade,
  prints, tools).
- **The C128 version** (docs/design/C128.md): the upgrade picks the
  cartridge by the Ultimate's machine.
