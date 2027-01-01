# GeoUltra

A GEOS-compatible system for the **Commodore 64 with an Ultimate** that
does its storage, RAM and system work through the Ultimate: disk images
as REU RAM drives loaded and saved through the Ultimate Command
Interface, the Ultimate's file system in the desktop, network time,
printing to the Ultimate's printer emulation and to PDF, and on the
Ultimate 64 family turbo speed and the palette. GeoUltra128,
the version for the C128 with an Ultimate II+, is in beta too. Testers
also use GeoUltra on a C64 with an Ultimate II+ or II+L, at the C64's own
1 MHz; I have not tested that combination myself.

![GeoUltra's desktop with two panes: drive B's folders on the left, the sample documents on drive A on the right](docs/images/two-panes.png)

GeoUltra aims to run existing GEOS applications: it keeps the GEOS 2.0
jump table, variables and zero page contract, and every kernal routine is
checked against GEOS 2.0's behaviour. It does not promise that every GEOS
application runs: the GEOS world has many versions, add-ons and later
developments, some of them lost, and applications that rely on
undocumented internals may not work. The same holds for hardware:
peripherals are supported on a best-effort basis, and the documentation
lists what was tested.

**Status: Release Candidate 1 (version 0.9.7-rc1)** (Ultimate 64 family). What is there:

- a clean-room kernal with all GEOS 2.0 jump table entries, booted from a
  cartridge file on the Ultimate; GEOS 2.0's deskTop, geoWrite 2.1 and
  geoPaint 2.0 run on it;
- its own **desktop**: a file manager for the GEOS drives and the
  Ultimate's file system, two panes, drag and drop, icons, themes,
  mounting disk images, going into images like folders, resizing native
  (DNP) images while it runs;
- **tasks** (several programs at once, switched with C= + RUN/STOP),
  **hibernation** across a power cycle, one **clipboard** for all drives;
- **printing** through a queue in the REU: its own Epson FX-80 and
  Commodore MPS drivers, PDF files, and **GU PostScript**, which writes
  geoWrite documents as PostScript;
- its own **fonts** (ten GU families), system fonts for every disk;
- **GeoUltra Settings**, **gush** (a shell with scripts and network
  commands), serial numbers per application;
- **in English or German** (Settings > System > Language), and nine more
  languages as packs on the stick (made with AI; only the Dutch one is
  checked by a native speaker);
- **German GEOS programs** with their keyboard and umlauts, and an
  install mode for programs that install from their original disk;
- **Validate**, which checks a disk and writes its BAM anew (after
  Super Validate, see below);
- **file boxes** for existing programs with every file listed, sorted
  and with drive letters A-D, and the **REU** shared between drives,
  tasks, programs' own REU and the print queue;
- **PC tools** for disk images, geoWrite documents (Word, Markdown,
  PostScript) and geoPaint pictures.

| The icon view | gush, the shell | GeoUltra Settings |
| --- | --- | --- |
| ![The desktop's icon view of the system drive E](docs/images/desktop-icons.png) | ![A gush session: cd, ls -l, df, free, date](docs/images/gush.png) | ![GeoUltra Settings, the Theme page](docs/images/settings-theme.png) |

The pictures are taken on an Ultimate 64 (its video stream,
`tools/dev/docshots.py`).

> **New:** GUlliver, a browser for the web and Gopher, and GUru, a terminal for
> bulletin boards, on a disk of their own in the download's folder `network`. Both
> are betas themselves (0.9 beta 1), tested on few machines.
> [Watch the sneak peek](https://youtu.be/IqLRPyCGJJE) (3 minutes, recorded
> on an Ultimate 64 in real time).

<!-- toc -->
<ul>
<li><a href="#documents">Documents</a>
</li>
<li><a href="#building-from-source">Building from source</a>
</li>
<li><a href="#translations">Translations</a>
</li>
<li><a href="#related-projects">Related projects</a>
</li>
<li><a href="#serial-numbers-and-copy-protection">Serial numbers and copy protection</a>
</li>
<li><a href="#licence">Licence</a>
<ul>
<li><a href="#fonts">Fonts</a></li>
</ul></li>
<li><a href="#use-of-ai">Use of AI</a>
</li>
</ul>
<!-- /toc -->

## Documents

The documents are in three groups: `docs/manuals/` for users,
`docs/reference/` for developers, `docs/design/` the design record.

**User manuals** (`docs/manuals/`, each also as a PDF):

| File | Contents |
| --- | --- |
| [`GEOULTRA_MANUAL.md`](docs/manuals/GEOULTRA_MANUAL.md) ([PDF](docs/manuals/GEOULTRA_MANUAL.pdf)); in German: [`GEOULTRA_HANDBUCH.md`](docs/manuals/de/GEOULTRA_HANDBUCH.md) ([PDF](docs/manuals/de/GEOULTRA_HANDBUCH.pdf)) | **The user manual**: installing and starting, the desktop, drives and disk images, programs and tasks, Settings, themes, the REU's layout and settings, printing (with GU PostScript), fonts, serial numbers, limits, what was tested |
| [`GEOULTRA_REFERENCE.md`](docs/manuals/GEOULTRA_REFERENCE.md) ([PDF](docs/manuals/GEOULTRA_REFERENCE.pdf)); in German: [`GEOULTRA_REFERENZ.md`](docs/manuals/de/GEOULTRA_REFERENZ.md) ([PDF](docs/manuals/de/GEOULTRA_REFERENZ.pdf)) | **The reference manual**: gush, the shell, with all its commands; the files on the stick and SETTINGS.INI's keys; error numbers |
| [`GEOULTRA128_MANUAL.md`](docs/manuals/GEOULTRA128_MANUAL.md) ([PDF](docs/manuals/GEOULTRA128_MANUAL.pdf)); in German: [`GEOULTRA128_HANDBUCH.md`](docs/manuals/de/GEOULTRA128_HANDBUCH.md) ([PDF](docs/manuals/de/GEOULTRA128_HANDBUCH.pdf)) | **GeoUltra128**, the version for the C128 (in beta): what you need, installing, the 40- and 80-column screens, the keyboard, what is not there yet, what was tested |
| [`COMPANION_MANUAL.md`](docs/manuals/COMPANION_MANUAL.md) ([PDF](docs/manuals/COMPANION_MANUAL.pdf)); in German: [`COMPANION_HANDBUCH.md`](docs/manuals/de/COMPANION_HANDBUCH.md) ([PDF](docs/manuals/de/COMPANION_HANDBUCH.pdf)) | **GeoUltra Companion**, the PC program with a window (first version; the upgrade not yet tested with a real Ultimate): upgrading GeoUltra over the network, the old version kept; prints fetched and turned into PDFs, also documents and pictures in a disk image; what is in GEOS disk images shown and changed on the PC |
| [`ROADMAP.md`](docs/ROADMAP.md) | **What is fixed for the next release, planned, being looked into, and known limitations**: please check it before opening an issue |
| [`CHANGELOG.md`](docs/CHANGELOG.md) | **What changed in each release**, newest first, with links to the issues |
| [`GULLIVER_GURU_MANUAL.md`](docs/manuals/GULLIVER_GURU_MANUAL.md) ([PDF](docs/manuals/GULLIVER_GURU_MANUAL.pdf)); in German: [`GULLIVER_GURU_HANDBUCH.md`](docs/manuals/de/GULLIVER_GURU_HANDBUCH.md) ([PDF](docs/manuals/de/GULLIVER_GURU_HANDBUCH.pdf)) | **GUlliver and GUru** (new in 0.9.7): the web, Gopher and bulletin boards |
| [`TOOLS_MANUAL.md`](docs/manuals/TOOLS_MANUAL.md) ([PDF](docs/manuals/TOOLS_MANUAL.pdf)); in German: [`WERKZEUGE_HANDBUCH.md`](docs/manuals/de/WERKZEUGE_HANDBUCH.md) ([PDF](docs/manuals/de/WERKZEUGE_HANDBUCH.pdf)) | **The PC tools**: geosdisk (disk images), gwtool (geoWrite documents: convert, merge, Word, Markdown, PostScript), gwgen (geoWrite documents from a description), gptool (geoPaint pictures), mkappsdnp (an applications image), mkgeosfont (GEOS fonts) |

`make docs` makes the PDFs (pandoc and XeLaTeX). `make samples` makes
the sample geoWrite documents (a brochure, a quick start guide, a
letter) on a D81 image, and PDFs of the brochure and the guide
(`samples/`, made with `tools/gwgen.py`), in English and German
(`samples/de`), and the same for GeoUltra128, 8 inches wide for
geoWrite 128 (`samples/c128`). `make test-images` makes disk images for
trying things out by hand (`build/testimages/`: many files and folders, a
nearly full disk, a disk with lost blocks).

**Technical and developer reference** (`docs/reference/`):

| File | Contents |
| --- | --- |
| [`TECHNICAL_REFERENCE.md`](docs/reference/TECHNICAL_REFERENCE.md) | For programmers: what GeoUltra adds to and changes from GEOS 2.0 (detection, extension jump table, file engine, drives, REU, tasks, ToBASIC) |
| [`DEVELOPER_GUIDE.md`](docs/reference/DEVELOPER_GUIDE.md) | Writing GEOS programs that use GeoUltra's additions: detection, the file engine, building and testing, 40 and 80 columns, with six complete programs in `docs/examples/` |
| [`PRINTER_DRIVERS.md`](docs/reference/PRINTER_DRIVERS.md) | Writing a printer driver: the entries, the print queue, a small example |
| [`DEBUGGING.md`](docs/reference/DEBUGGING.md) | Finding faults in a program of your own: labels, VICE, common mistakes |
| [`DIFFERENCES.md`](docs/reference/DIFFERENCES.md) | What a program notices: calls that differ from GEOS 2.0 or do more, the file box as programs see it, GeoUltra128 and GEOS 128 |
| [`FILE_FORMATS.md`](docs/reference/FILE_FORMATS.md) | GEOS file structures: directory, file header, VLIR, disk images, programs, fonts, geoWrite, geoPaint, scraps and albums, CVT; each compared with real files where possible |
| [`ARCHITECTURE.md`](docs/reference/ARCHITECTURE.md) | How it is built: cartridge, boot, kernal, overlays, REU map, drivers, tests |
| [`GUSH_COMMANDS.md`](docs/reference/GUSH_COMMANDS.md) | Writing external gush commands |
| [`PSW.md`](docs/reference/PSW.md) | GU PostScript inside: how it works, its tests |
| [`CLEAN_ROOM.md`](docs/reference/CLEAN_ROOM.md) | How GeoUltra's code was checked against GEOS 2.0's: method, findings, what was rewritten |
| [`GEOS_REFERENCE.md`](docs/reference/GEOS_REFERENCE.md), [`GEOS_API_REFERENCE.md`](docs/reference/GEOS_API_REFERENCE.md) | GEOS technical reference and per-routine API (from The Hitchhiker's Guide to GEOS v2022) |
| [`OSCAR64_MANUAL.md`](docs/reference/OSCAR64_MANUAL.md) | Oscar64 compiler reference (the smoke tests) |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | Rules for pull requests and what a bug report needs |
| [`SECURITY.md`](docs/SECURITY.md) | Reporting a security problem; what GeoUltra sends and stores |

**Design record** (`docs/design/`): how GeoUltra was decided and
planned, kept as the history of the project. Parts describe plans that
changed later; the manuals describe GeoUltra as it is.

| File | Contents |
| --- | --- |
| [`DESIGN.md`](docs/design/DESIGN.md) | The current decisions and what is still open; the history in DECISIONS_DETAIL, PHASES, VERIFIED, SWEEPS and HANDTESTS beside it |
| [`FILE_ENGINE.md`](docs/design/FILE_ENGINE.md) | The file engine, the kernal extension the desktop, gush and Settings use |
| [`DESKTOP.md`](docs/design/DESKTOP.md) | The desktop: design, plan, state of the work |
| [`SETTINGS.md`](docs/design/SETTINGS.md) | GeoUltra Settings: decisions, structure, steps |
| [`GUSH.md`](docs/design/GUSH.md) | gush, the shell: design, state of the work |
| [`FEASIBILITY.md`](docs/design/FEASIBILITY.md) | The original feasibility analysis (its route and phases superseded by DESIGN.md) |

## Building from source

Needs cc65 (`ca65`, `ld65`), Python 3.11 or later with Pillow, and
VICE 3.10 or later (its `c1541` for the system disk; `x64sc` to run it,
for the Megabyter cartridge). Clone with `--recurse-submodules`. If VICE
is not on the PATH, or to deploy to an Ultimate, copy `.env.example` to
`.env` and set VICE's folder and the Ultimate's address (`.env` is never
committed).

    make                 # the C64's and the C128's cartridge and .cfg file (build/)
    make vice            # run it in VICE 3.10
    make conformance     # kernal routines against GEOS 2.0 (your own GEOS 2.0 disk: GEOS_ORACLE)
    make docs            # the PDFs of the README and the manuals
    make deploy          # upload to the Ultimate (ULTIP1 in .env)

The test suites are mainly the developers' own work: they need your own
GEOS disk images (GEOS 2.0 as the reference, application disks) and,
for some, Oscar64, an Ultimate on the network or a GeoUTools checkout.
Their settings are in the optional part of `.env.example`; the disk
images are never part of the repository.

## Translations

GeoUltra and the Companion are translated on
[Weblate](https://hosted.weblate.org/projects/geoultra/): corrections to
the German texts are welcome there, without Git or a build. More in
[CONTRIBUTING.md](CONTRIBUTING.md), section 11.

## Related projects

- [GeoUTools](https://github.com/xahmol/GeoUTools): GEOS tools for the
  Ultimate (mounter, NTP time, settings), being rebuilt with Oscar64.
- geos-oscar64: C library and runtime for GEOS applications with Oscar64
  (not yet published).
- [ultimate-uci-oscar64](https://github.com/xahmol/ultimate-uci-oscar64):
  Ultimate Command Interface library for Oscar64.

Code taken over from elsewhere (credited in the source as well): the NTP
exchange and date arithmetic of GeoUltra's `ntp` (src/kernal/enginentp.s)
come from GeoUTools' GeoUTime, which took the exchange from
[ntp2ultimate](https://github.com/MaxPlap/ntp2ultimate) by MaxPlap.

Behaviour modelled on another program, with its author's permission:
Validate (the desktop's "validate disk" and gush's `validate`;
src/kernal/enginevalid.s) checks disks and reports errors following the
design and error reports of **Super Validate 64/128** by Paul B.
Murdaugh (ReRUN, March/April 1992); own code, written from his
program's documentation.

## Serial numbers and copy protection

GEOS applications from Berkeley Softworks key themselves to the serial
number of the GEOS boot disk they were installed under. GeoUltra answers
with the serial of your own GEOS boot disk when one is mounted, so
applications installed under your GEOS run; Settings' Serials page sets
another number, or one per application, and the desktop offers to set
it when an application refuses.

GeoUltra has optional measures that go further: answering each
application with the serial it stored, and letting an application from a
D64 image of its original disk install itself. These bypass Berkeley's
copy protection. They are **off by default** and are switched on on
Settings' Compatibility page (or `[system] protection=bypass` in
`GEOULTRA/SETTINGS.INI`). They live in one separate module,
`src/kernal/bypass.s`; `make BYPASS=0` builds GeoUltra without it.

**Disclaimer.** These measures are intended only for using GEOS and GEOS
applications for which you own a licensed copy, for example on an
Ultimate after your original disks have worn out. They are not meant to
run copies you have no licence for. GEOS and its applications are still
under copyright, whatever their age, and the publication of
reverse-engineered source code does not grant a licence. Whether using
these measures is allowed depends on the law where you live; you use them
at your own responsibility. GeoUltra contains no Berkeley code and ships
no GEOS software.

## Licence

GNU GPL v3. GEOS is a trademark of its owners; GeoUltra contains no
Berkeley Softworks code.

### Fonts

GeoUltra's own GEOS fonts ("GU Serif", "GU Sans", ...; `make fonts`,
`tools/dev/mkgufonts.py`) are drawn from two free sources, kept in
`tools/fonts/src` with their licences:

- the TeX Gyre fonts by Bogusław Jackowski and Janusz M. Nowacki (GUST
  e-foundry), under the GUST Font Licence (`tools/fonts/src/texgyre/`,
  `GUST-FONT-LICENSE.txt` and the README of each family). GeoUltra's
  fonts are changed versions (rendered as GEOS bitmap fonts, hand fixes)
  and carry their own names;
- the X Window System's 75-dpi bitmap fonts by Adobe Systems and Digital
  Equipment Corporation (`tools/fonts/src/adobe75/`, their copyright and
  permission notice in `COPYRIGHT.txt`), whose shapes are used at 10-14
  points;
- the font 4x6 by Janne V. Kujala, public domain (X11's misc-fixed, from Markus
  Kuhn's ucs-fonts; `tools/fonts/src/4x6.bdf`): GUru's letters for boards in ANSI
  on 320 dots.

Times, Helvetica, Palatino, New Century Schoolbook, ITC Avant Garde, ITC
Bookman and ITC Zapf Chancery are trademarks of their owners; GeoUltra's
fonts follow their metrics but are not those fonts.

## Use of AI

GeoUltra is developed with AI. Xander Mol takes the decisions (what
GeoUltra is, its design choices, priorities), tests on real hardware and
reviews; most of the code, tools, tests and documentation are written by
Claude (Anthropic) through Claude Code, at his direction. Every commit
written with AI says so in a `Co-Authored-By: Claude` line.

How the AI's work is checked: every kernal routine is compared with
GEOS 2.0's behaviour in VICE by the conformance harness
(`make conformance`, `make conformance81`), and hardware facts are
measured on an Ultimate 64 (docs/design/VERIFIED.md, "Verified on hardware"). On
the Ultimate the AI also runs the tests itself through its network
interface (deploying builds, changing settings, reading memory, taking
screenshots), while Xander does the physical steps (power cycles, keys)
and judges what is on the screen. gush, the shell, has its own suites:
`make test-gush` in VICE and `tests/gush/gu64.py` on the Ultimate 64.
The desktop likewise: `make test-desktop` in VICE and
`tests/desktop/du64.py` and `d6u64.py` on the Ultimate 64.
Because an AI that has read GEOS 2.0's reassembled source could
reproduce parts of it unasked, the code is also measured against that
source and GEOS 2.0's memory (`tools/dev/cleanroom.py`); routines that
came too close were written anew, and
[`CLEAN_ROOM.md`](docs/reference/CLEAN_ROOM.md) reports the method, the
findings and what was changed.
Some steps are done unattended: on Xander's instruction the AI works
through steps he decided on, testing, committing and pushing each one,
and he reviews the result afterwards (the commits and docs/design/GUSH.md say
what was done and tested).
The manuals (docs/manuals/GEOULTRA_MANUAL.md, docs/manuals/GEOULTRA_REFERENCE.md,
docs/manuals/TOOLS_MANUAL.md, docs/manuals/GULLIVER_GURU_MANUAL.md, docs/manuals/COMPANION_MANUAL.md,
docs/manuals/GEOULTRA128_MANUAL.md) are written
by the AI from the code, its tests and Xander's design decisions, and
checked against the code where it states a fact (keys, settings, file
names); Xander reviews them. The sample documents (`samples/`: the
brochure, the quick start guide, a letter) are written by the AI too and
generated by tools it wrote (`tools/gwgen.py`); their screenshots are
taken in VICE by a script. The German samples (`samples/de`) are the
AI's translation, reviewed and corrected by Xander. GeoUltra's German
texts (`lang/de.po`) and the German manuals (`docs/manuals/de`) are the
AI's translation as well, checked for length and place on the screen by
tests; corrections by native speakers are welcome. The Dutch texts
(`lang/nl.po`, `lang/companion-nl.po`) are the AI's translation too, read
and corrected by Xander, a native speaker. The Danish, Finnish, French,
Italian, Norwegian, Polish, Spanish and Swedish texts (`lang/`) are
unreviewed drafts by the AI: only their length and place on the screen are
tested; corrections by native speakers are very welcome.
Tests reduce the risk of mistakes; they do not exclude them.

Clean-room: the AI reads GEOS reference sources (the reassembled GEOS 2.0
kernal, MegaPatch3 and GDOS64 sources) for behaviour questions only and
does not copy their code, tables or structure; code whose behaviour was
taken from such a source names it in a comment.

