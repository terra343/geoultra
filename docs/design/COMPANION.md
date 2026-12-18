# GeoUltra Companion: the PC side in one program (design)

Status: design, 2026-12-18 (the user's idea: the upgrade tool, a PC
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
- UI text in sentence case, English first; strings kept in one table so
  a German version can follow (as the C64 side's localisation).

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

## Open questions (for the user)

- Name: "GeoUltra Companion" or another.
- Fetching releases from GitHub: in step 1, or later.
- Packaging: run from the source as now (`python3 tools/companion.py`),
  or also a single Windows executable (PyInstaller) in the release.
- Where it lives in the release archive (a `pc/` folder beside the
  crt) and the manual (TOOLS_MANUAL.md, a chapter of its own).
