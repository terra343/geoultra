# GeoUltra Companion: the PC side in one program (design)

Status: designed 2026-12-18 (the user's idea: the upgrade tool, a PC
print receiver and a window over the PC tools combined in one program
instead of separate scripts). **Step 1 (upgrade) is built, 2026-12-23**,
with the window, the list of Ultimates and the settings, and **the 1.0 part
of step 2 (prints)** is built too ("As built" below), tested against fakes
on Linux only; the rest of step 2 and step 3 are not started. Nothing here
changes the C64 side.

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
- Every action that writes to the stick (but deleting a print, a plain
  file) first checks that GeoUltra is not running (as `tools/dev/geosup.py` does for `make deploy`): a disk
  image mounted by a running GeoUltra would get the old copy's blocks
  written into the new file. The check reads the Ultimate's REST
  interface; when it is not reachable the companion asks.
- UI text in sentence case, in English and German (gettext, as
  LOCALISATION.md).

## The window (the user, 2026-12-24, after the first hand test)

The first window had the list of Ultimates always on top and two small
ttk tabs under it: the tabs were easy to miss and the list took half of
the screen. Now:

1. One narrow line at the top: the chosen Ultimate, its address and the
   GeoUltra version on it (or that none is chosen); a click goes to the
   list.
2. Large tabs over the full width: **Ultimates** (the list and its
   buttons), **Upgrade**, **Prints**; room for **Files** and **Backup**.
   The chosen Ultimate applies to Upgrade and Prints. It starts on
   Ultimates while there is none, else on the last used tab.
3. Progress and Stop only while something runs; of the messages only the
   last one, all on request.
4. Prints: several can be chosen; fetch, make PDF and delete work on all
   of them; one question for a delete, each file by itself.

As built: a `ttk.Notebook` with a style of its own. The Windows and macOS
themes take no colours for tabs, so the tab's elements come from the theme
"clam" (not yet seen on either system). The window gets a fixed starting
size, since the tabs are spread over its width.

The full design session follows with the file browser in 1.1.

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
- geoWrite documents and geoPaint pictures as PDFs from a disk image on the PC,
  without GEOS: **built 2026-12-26, in Beta 6** (`documents.py`, the button
  "From a disk image..." on the tab Prints, `DiskBox` in window.py). A document goes
  through `gwtool.postscript` and `psread.py`; a picture is one image in the C64's 16
  colours. The image is only read; a damaged one is refused
  (`tests/companion/test_documents.py`: 60 damaged ones, the picture dot for dot).
  Not yet: images on the stick, loose `.cvt` files, PNG, fonts in subfolders.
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

## Pointers: an editor and importer (the user, 2026-12-25)

Wanted beside GU Pointer, GeoUltra's own editor (#43). For
Beta 6 (the user, the same day). Built 2026-12-25 (pointers.py,
pointertab.py; tests: test_pointers.py, test_window.py). A tab "Pointers":

- **The list:** the pointer files in the folder POINTERS of the chosen
  Ultimate, over FTP as the prints are; open, save, rename, delete. The
  folder is made when it is missing. With GEOULTRA128 on the same stick
  every change goes to both. Files on the PC open and save too.
- **The editor:** the 24 x 21 grid enlarged; draw and erase, the hot spot,
  the colour, clear, invert, mirror, shift, undo and redo; a preview at
  real size. GeoUltra's four designs as a start.
- **80 columns** (the user, the same day): each pointer has a second, own
  picture for GeoUltra128, 16 x 8 in black, white and see-through, with its
  own hot spot; drawn beside the first one, shown with dots half as wide.
- **Import:** a picture (PNG and what Pillow reads; larger ones scaled or a
  part chosen, with a threshold for dark and light), SpritePad files and raw
  sprites (63 or 64 bytes, or a PRG), one chosen from several. Multicolour
  sprites are refused with the reason: a pointer has one colour.
- The file format is `tools/mkpointer.py`'s `parse`, `parse80` and `text_of`, used as
  they are, so that both make the same files.
- GeoUltra reads the folder at each click on "Own", so a new pointer can be
  chosen without a fresh start.

## After 1.0: files, AI and gush (the user, 2026-12-23)

Agreed with the user, in this order; none of it built or tried yet. 1.0
keeps the upgrade step.

**A file browser for disk images: Beta 7** (moved up from 1.1 by the user,
2026-12-27). Decided the same day: two panes, each a PC folder or the inside
of an image; first images on the PC, with whole images copied to and from the
stick, then images on the stick opened directly; each change written at once,
the image as it was when opened kept beside it as a backup.

What it takes over as ideas from DirMaster (Style, https://style64.org/dirmaster;
its feature list read, no code), for GEOS disk images only (the user, 2026-12-27);
proposed, to be decided with the user:
- **Beta 7:** several files chosen with shift and ctrl, everything by keyboard
  too, drag between the panes, undo in several steps, a file's GEOS information
  (icon, class, author, description), a geoWrite document or geoPaint picture
  looked at, the order of the files changed, a check for files that share blocks.
  From D64 Explorer (Daniel England, GPL, https://github.com/M3wP/D64Explorer; its
  readme read, no code): the details of a file beside the list, a VLIR file's
  records with their sizes among them, and a 1581's partitions looked into.
- **After it:** a search through a folder of images, the block map as a picture,
  validate (repair), two images compared, the directory saved as text or PDF.
- **Export and import of a file's parts** (idea: GEOSBuild, Daniel England, GPL,
  https://github.com/M3wP/GEOSBuild; its readme read, no code): the header block, the
  data or each VLIR record as files of their own with a small text file that lists
  them, and a GEOS file made from such a folder. For developers; after Beta 7.
- **Not:** sector editing, BASIC and disassembly, other systems' picture formats,
  other image kinds.

Decided with the user, 2026-12-27, for Beta 7:
- **Viewer** (idea: GEOSFileViewer, Daniel England, GPL,
  https://github.com/M3wP/GEOSFileViewer; its readme read, no code): geoWrite as
  text with a button for the exact PDF, geoPaint in colour, fonts in every size,
  photo albums, photo scraps and text scraps. In a box on request, with the
  file's details, and previous and next.
- **Lists:** a switch between rows with small icons and the full GEOS icons.
- **Backup:** one an image, made anew at the first change after it is opened.
- **Copy** is always exact (GEOS files as CVT). "Save as..." converts: geoWrite to
  Word, Markdown or PDF, geoPaint to PNG or PDF. The other way, copying a .docx,
  .md or picture into an image asks once whether to make a GEOS document of it.
- **The stick** is a place in a pane: whole images copied to and from it, checked
  after sending. Images opened there: later.
- **Drag and drop** with the PC's own file manager in Beta 7 (tkinterdnd2, in the
  standalone programs; without it the panes and buttons do the same).

Built 2026-12-27: the tab (`disktab.py`: panes, copy, rename, delete, undo, new
folder, new image, details) and what is under it: `diskimage.py` (an image that is not
sound can be read but not changed; a change is made in memory, checked, and
written only when all of it worked; tests: `test_diskimage.py`); the viewer and
"Save as..." (`viewer.py`), documents made on import (`geosdoc.py`), the large icons
(`iconview.py`), the stick in a pane (`Stick.write_image`: sent beside the old file, read
back, compared, then renamed; an image is not replaced while GeoUltra runs), files
dragged in from the system. Not built: dragging out of the window (copy to a PC
folder does that), a 1581's partitions looked into. The order of the files: built
as well (`DiskImage.order`: only the entries change places).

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
  explains the first start), a Linux AppImage. All three built and passed their
  tests on GitHub on 2026-12-27; the Mac one on an Intel Mac. The Apple
  silicon one was built there on 2026-12-28 (`mac` in the workflow: both,
  apple-silicon or intel) and works on CeeAytch's Mac, built from the source.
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

## As built: step 2, the 1.0 part (2026-12-23)

- **Files:** `prints.py` (fetching, delete, open, print), `psread.py` (the
  PDF), `psmetrics.py` (widths, written by `tools/dev/mkpsmetrics.py`);
  the window has three tabs: Ultimates, Upgrade and Prints. `psread.py` imports
  `tools/gwps.py` for the prolog and the font tables, not copies of them.
- **The print folder** is `print` in the `GEOULTRA` folder GeoUltra uses
  (as for the version: `home=` followed).
- **A file is taken** when its size and time are the same over 4 s, it
  ends with `%%EOF`, no `gupdf.tmp` holds a PDF back (one unchanged for
  10 minutes counts no more), the copy has the listed length and the
  listing is still the same after it. A `.ps` without `%%EOF` (perhaps
  geoLaser's) is taken after 2 minutes without change, and marked. The
  2 and 10 minutes are counted while the Companion looks (watching).
- **A PDF that grows** (another page) is fetched again into the same file,
  when the new one starts with all of the old one and the copy on the PC
  is unchanged; other contents get `name-2`. Nothing else on the PC is
  written over.
- **What was fetched** is kept in `.geoultra-companion-prints.json` beside
  the settings, so that a restart fetches nothing twice. A copy removed on
  the PC comes back only with **Fetch**.
- **Watch** (not kept over a restart): a look 5 s after the last one, in
  the background. "Open / print a new print at once" (off by default,
  kept) acts only on files that appeared or changed after watching began.
- **Delete** (the selected ones) and **Delete all** ask once, then remove
  each `.pdf` or `.ps` from `GEOULTRA/print` by itself
  (`Stick.delete_print` refuses any other place), and refuse one that
  changed since it was fetched.
- **Saved** in `GeoUltra prints` in Documents (else the home folder), or a
  folder chosen.
- **Print** is `lp` on Linux and macOS, the "print" action of the file's
  program on Windows, after a question.
- **The PDF** is made of exactly the PostScript GeoUltra writes now: its
  procedures are compared with `gwps.PROLOG`. PostScript of released
  versions up to Beta 4a has its font procedures elsewhere and is refused
  ("another version"), another program's too; the `.ps` is kept. Bitmap
  fonts are Type 3 fonts (the text can be copied, German letters too),
  pictures image masks. Times, Helvetica, Courier, Symbol and Zapf
  Dingbats are PDF's base 14 fonts, not embedded; Palatino, Bookman, New
  Century Schoolbook and Zapf Chancery are drawn with Times, Avant Garde
  and Helvetica Narrow with Helvetica: every word keeps its place and
  width, the letters differ, and the messages say so.
- **Checked** with `tests/companion/test_psread.py` against Ghostscript
  10.02: bitmap fonts and pictures the same pixel for pixel at 80 and
  160 dpi (at other resolutions edges are rounded differently); real fonts
  differ in under 0.5% of the inked pixels, and every word starts within
  0.002 points of Ghostscript's (MuPDF).

Open:
- Prints with a real Ultimate: the times in its listings, a look while
  GeoUltra is printing (does an FTP read of a PDF get in the way of the
  driver's next append?), a large colour PDF.
- The window has been seen on Linux only (a virtual X display); the
  tabs on the Windows and macOS themes not yet.
- `lp` and the Windows print action on real systems (a `.ps` without PDF
  may not print on macOS).
- A test with a real Ultimate, and on Windows and macOS.
- The splash screen on macOS and Windows, and with a window manager.
- LICENSE beside the standalone programs, once they are published.
- The icons of the Windows and macOS programs, not seen yet.
- The C128 cartridge (type 1 subtype 2) is recognised in an archive and
  refused; the list already has the machine of each Ultimate.
- Going into `make regression`, and `lang/companion-de.po` into Weblate.
