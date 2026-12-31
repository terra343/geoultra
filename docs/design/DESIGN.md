# GeoUltra: design decisions

> **Design record.** This document records how a part of GeoUltra was
> decided and planned; parts describe plans that changed later. The
> manuals (docs/manuals/) describe GeoUltra as it is.

2026-10-28, Xander Mol (with Claude). Supersedes the route and phase
recommendations in [`FEASIBILITY.md`](FEASIBILITY.md), which stays as the
background analysis.

<!-- toc -->
<ul>
<li><a href="#the-design-records-files">The design record&#x27;s files</a>
</li>
<li><a href="#decisions">Decisions</a>
</li>
<li><a href="#drives-a-d">Drives A-D</a>
</li>
<li><a href="#berkeley-assets-to-replace">Berkeley assets to replace</a>
</li>
<li><a href="#resident-rom">Resident ROM</a>
</li>
<li><a href="#upgrades-the-users-decisions-2026-12-05">Upgrades (the user&#x27;s decisions, 2026-12-05)</a>
</li>
<li><a href="#localisation-the-users-decisions-2026-12-09">Localisation (the user&#x27;s decisions, 2026-12-09)</a>
</li>
<li><a href="#validate-issue-11-done-2026-12-10">Validate (issue #11; done 2026-12-10)</a>
</li>
<li><a href="#still-open">Still open</a>
</li>
</ul>
<!-- /toc -->

## The design record's files

This file holds the current decisions and what is still open. The
history moved to its own files on 2026-12-09:

- [DECISIONS_DETAIL.md](DECISIONS_DETAIL.md): the full text of the long
  decisions (printing, fonts, spooler, task switcher, ...), summarised in
  the table below;
- [PHASES.md](PHASES.md): the phase plan;
- [VERIFIED.md](VERIFIED.md): verified in VICE and on hardware, the
  applications tried;
- [SWEEPS.md](SWEEPS.md): the code-sweep log;
- [HANDTESTS.md](HANDTESTS.md): the hand-test lists per release;
- [NETWORK.md](NETWORK.md): the network and Ultimate applications
  roadmap in detail (public summary: docs/ROADMAP.md);
- [FILEBOX.md](FILEBOX.md): programs' file boxes (DBGETFILES), the
  user's decisions of 2026-12-16 for 1.0 and the design (#62);
- the cartridges, the `.cfg` settings, the REU map and the native RAM
  drive, which describe the system as built, are in
  [ARCHITECTURE.md](../reference/ARCHITECTURE.md).

## Decisions

| Topic | Decision |
| --- | --- |
| Route | Free-standing clean-room kernal from the start; no hybrid/patch release. The user's GEOS 2.0 is only the test oracle. |
| Target order | Ultimate 64 family first (U64, Elite, C64 Ultimate): turbo and palette from the start. Then a C64 with an Ultimate II+ (same `.crt`, no turbo/palette), then the C128 with an Ultimate II+ |
| Clean-room rule | mist64/geos and area6510 (MP3, GDOS64) sources may be read to answer behaviour questions; no code, tables or structure are copied, and a comment credits the source wherever behaviour was derived from it. One exception: Super Validate 64/128, whose author Paul B. Murdaugh allowed GeoUltra (2026-12-10) to use it, model on it and distribute it, with credit; GeoUltra's Validate (#11) is still its own code, following his design and error reports |
| C64 boot medium | Protovision Megabyter cartridge (CRT type 86), image at most 1 MiB, so the same `.crt` runs in VICE 3.10 and on the Ultimate |
| C128 boot medium | Separate Ultimate C128 cartridge (CRT "C128 CARTRIDGE", type 1 subtype 2) |
| Kernal, drivers, desktop | All in assembler (ca65/ld65); the desktop is new, not a deskTop/TopDesk patch |
| REU | 16 MB required |
| Swapping | Desk accessory swap, task switcher, print spooler and clipboard all in the REU |
| Mounting | Whole images in the REU now; data structures ready for a later track-cache mode |
| `ramExpSize` | Configurable: by default a small legacy size (bank 0 plus a sandbox old applications may use freely; the rest is invisible to them), a desktop setting reports 255 banks. Default legacy size 512 KB (8 banks: bank 0 plus a 7-bank sandbox) |
| Extended API | A second, GEOS-style jump table (one entry per routine, r-registers in and out) at a fixed published address, found through a `GU` signature in the info area |
| Turbo | Maximum speed, with a per-application list (by permanent name string) of programs that need 1 MHz, and 1 MHz automatically around IEC transfers |
| Image protection | Before the first write-back after a mount, the image is copied once into `GEOULTRA/BACKUP/` under its own name (the firmware's copy command takes a destination folder and keeps the name, so `<name>.bak` beside the image is not possible with it; an older copy of that name is replaced); after that changed runs are written in place. Central folder confirmed by the user (2026-10-29). SETTINGS.INI `backup=off` switches the copy off (#17, the user's decision of 2026-12-06: on by default; a Settings switch with the Compatibility page); since 2026-12-11 (the user) by default only for images up to 2 MB (BACKUP_TRACKS, drvflags.inc: a larger DNP is marked backed up when mounted), `backup=all` for every image; the Compatibility row: none, small images, all; the pointer is an hourglass while an image is written back or the session saved (busy.s) |
| Write-back | Automatic: changed runs a few seconds after the last write (from MainLoop, never inside a disk call), and on unmount, `EnterDeskTop`, `ToBasic` and reset recovery |
| Home folder | `GEOULTRA` folder for settings, mount list, backups and task state, searched on `/Usb0`, `/Usb1`, `/Usb2`, the other USB devices the Ultimate lists (behind a hub, in a card reader), `/SD` in that order (first found wins; without one the desktop asks before it makes one) |
| Mount dialogue | A file browser on the Ultimate's file system mounts, unmounts (with write-back) and creates images in drives A-D; from the desktop, as the geoMount desk accessory and by hot key; a mount acts as a disk change. [Details](DECISIONS_DETAIL.md#mount-dialogue). |
| System drive | Read-only drive E (device 12) with GeoUltra's own GEOS files (desk accessories, fonts, drivers, gush's commands in `/e/bin`), built into the cartridge and copied to REU banks 2-17 at boot; outside A-D, so applications never get it as their drive. [Details](DECISIONS_DETAIL.md#system-drive). |
| Directories | CMD native subdirectories on DNP drives, CBM DOS partitions as folders on 1581 images: created, entered, renamed, moved and deleted (user, 2026-10-29). [Details](DECISIONS_DETAIL.md#directories). |
| Desktop | New, own design: one core (drives, folders, copy, mount, start, task bar, hibernation) with interchangeable views as VLIR records; the Modern view (default) keeps GEOS's menu bar and adds a sidebar, file list, action strip and task bar (user, 2026-10-29). [Details](DECISIONS_DETAIL.md#desktop). |
| Mouse pointer | Several pointer designs to choose from (user, 2026-10-30, for the roadmap): a set of own sprite shapes (classic arrow and others) chosen on the settings card (desktop page) and in SETTINGS.INI, applied at boot and when changed; applications that set their own pointer keep doing so. The four designs are on Settings > Look > Pointer (SETTINGS.md, S2). Pointers of your own (the user, 2026-12-11, #43): text files in `GEOULTRA/POINTERS/` (`[pointer] format=1`, name, hot spot, colour, 21 rows of `#`/`.`), `pointer=<name>`; first the files, the Pointer tab's row and `tools/mkpointer.py` (PNG) before 1.0; after 1.0 GU Pointer, an assembler program of its own (from the Pointer tab and the desktop), with imports from a Photo Scrap, SpritePad/raw sprites and Preference Manager's pointer. One hi-res sprite in one colour, as GEOS 2.0 |
| Shell: gush | gush, a command-line shell with Linux-like syntax over one tree (GEOS drives and the Ultimate's file system), inspired by geoShell but not a copy (user, 2026-11-04). [Details](DECISIONS_DETAIL.md#shell-gush). |
| gush and file engine decisions | Paths `/a`-`/d`, `/e`, `/usb0`, `/usb1`, `/sd`; exact names with `*` and `?`; GEOS files become CVT on the Ultimate's side and back; deletes and overwrites ask unless `-f`; the engine has path calls and stream handles (user, 2026-11-04). [Details](DECISIONS_DETAIL.md#gush-and-file-engine-decisions). |
| gush step 2 and engine E4 decisions | CVT automatic both ways (`cp -R` raw), `mount`/`umount` as the mount dialogue, `mkimg`, `free`, `turbo`, `date`, NTP as a kernal module (user, 2026-11-05). [Details](DECISIONS_DETAIL.md#gush-step-2-and-engine-e4-decisions). |
| gush step 3 decisions | (User, 2026-11-05, design questions.) POSIX sh subset for scripts; external commands as loadable modules in gush's memory with a table of gush routines; PATH `/e/bin`, then GEOULTRA/bin; `>`, `>>`, `<` for all output and pipes through an REU temporary file, both in step 3; completion on the `<-` key; 100 history lines in GEOULTRA/gush_history; `wget`, `ifconfig`, `ping`/`host`; FTP/HTTP server on the roadmap. Details: docs/design/GUSH.md "Step 3" |
| Languages | Kernal, drivers and the core OS applications in assembler (ca65/ld65); the shared file engine a kernal extension in REU overlay modules; C (Oscar64) only for other tools and tests (user, 2026-11-04). [Details](DECISIONS_DETAIL.md#languages). |
| Printing | An own driver for the Ultimate's virtual printer (Epson FX-80 mode), the spooler in the REU for every driver, print to PDF in GEOULTRA; PostScript the GEOS way (geoLaser, and GeoUltra's own writer below). [Details](DECISIONS_DETAIL.md#printing). |
| System patterns | Own pixel designs, but at each of the 32 numbers the same kind of pattern as GEOS 2.0 (lines, dots, bricks, ...), so application screens (title bars, scroll areas) look as intended |
| Mount list | `MOUNTS.INI` in the GEOULTRA folder (see Home folder), section `[drives]` with `A=/USB0/Geos/GEOS64.D81` and so on; without a home folder the desktop asks before it makes one |
| Hibernation | The running state (system bank, tasks, spooler, clipboard) written with `SAVE_REU` to a file in GEOULTRA by Suspend or at quiet moments; drives are saved by write-back first. [Details](DECISIONS_DETAIL.md#hibernation). |
| Themes | A theme sets the 16 palette colours (U64 firmware 3.15a), GEOS's colour defaults, the desktop pattern and optionally the system font style; built-in presets. [Details](DECISIONS_DETAIL.md#themes). |
| Hardware wording | Peripherals (drives, interfaces, mice and other input devices, printers, expansions) are supported on a best-effort basis: the documentation lists what was tested on which hardware and never promises that all devices work |
| AI transparency | Fully open about the use of AI: the README's "Use of AI" says who decides and who writes, every commit written with AI carries a `Co-Authored-By: Claude` line, and release notes, posts and blog texts mention it |
| Compatibility wording | GeoUltra aims at the GEOS 2.0 interface and is checked against GEOS 2.0; the documentation never promises full or 100% compatibility (the GEOS world has many versions, add-ons and developments, some lost), and names what was actually tested |
| Boot mounts | Restore the last session from the mount list (with its write-back state), plus the read-only system drive |
| System font | New 9-point design with the BSW metrics (height, baseline, similar widths), so old applications' dialogs and menus lay out correctly |
| System font folder | Fonts installed once for every disk (install / uninstall in the context menu); the system copy wins per font ID; Settings switch "disk fonts: show / hide" (user, 2026-11-18). [Details](DECISIONS_DETAIL.md#system-font-folder). |
| Input driver | 1351 mouse in port 1 in the ROM (also what the U64's USB mouse emulation presents); a joystick and the NEOS mouse, and files written for GeoUltra, chosen with C= I since 2026-12-31 (GEOS 2.0's are not supported: [DRIVERS.md](DRIVERS.md)) |
| Task switcher | Hot key in the IRQ or a desktop menu entry; a switch saves the task's whole 64 KB and its VIC, SID and CIA registers to its REU bank at the top of MainLoop; a changed open file is committed and stays locked for other tasks. [Details](DECISIONS_DETAIL.md#task-switcher). |
| Clipboard | One shared clipboard: every scrap file kept in one store in REU banks 29-30, across drives and tasks, saved with hibernation; the desktop shows and clears it (user, 2026-11-15). [Details](DECISIONS_DETAIL.md#clipboard). |
| PC tools GUI | After Beta 1: one Tkinter window over gwtool, gptool and geosdisk, built per system with PyInstaller (user, 2026-11-19). [Details](DECISIONS_DETAIL.md#pc-tools-gui). |
| Fonts | GeoUltra ships its own fonts from TeX Gyre (GUST licence) in the LaserWriter Plus families, rendered at 80 dpi in 9-24 point; Berkeley's fonts are the user's own copies (user, 2026-11-15). [Details](DECISIONS_DETAIL.md#fonts). |
| PostScript writer | GeoUltra's own clean-room geoWrite-to-PostScript writer (desktop context menu, its own application, a gush command); LW fonts as outline text, other fonts from their bitmap glyphs (user, 2026-11-15). [Details](DECISIONS_DETAIL.md#postscript-writer). |
| Print spooler | Catches the printer driver's entries at $7900 (the real driver kept in the REU) and stores a job's calls and data in the REU (user, 2026-11-15). [Details](DECISIONS_DETAIL.md#print-spooler). |
| Settings | `GeoUltra Settings`: an application with index-card pages (GDOS64 style), also a desk accessory and a desktop menu entry. Pages: drives (mount list, write-back, backups), memory (legacy REU size, task slots), Ultimate (turbo, REU, clock/NTP), input, printing (virtual printer, print to file, network push), desktop (colours, palette, view defaults), system (serial number, hot keys, boot options). One readable INI-style file in GEOULTRA (`[section]`, `key=value`), editable on a PC too; applied at boot and when saved |
| Real IEC drives | Best effort: first import and export of whole disks to REU images, then a slow universal IEC driver, own turbo drivers per drive type later. [Details](DECISIONS_DETAIL.md#real-iec-drives). |
| Boot splash | Shown by the boot ROM on a cold boot only, no artificial delay: the GeoUltra logo, a desktop sketch and the idi8b logo band. [Details](DECISIONS_DETAIL.md#boot-splash). |
| Colours | The desktop's dark grey on light grey stays the base; subtle colour accents in the idi8b logo colours (light blue, purple, light red; light green and cyan only on dark backgrounds), also in the desktop itself |
| Serial number | `GetSerialNumber`: the application's entry in `[serials]`, a serial stored at install, the `[system]` choice or the user's own boot disk, else GeoUltra's own; a jump table repair against serial sabotage (user, 2026-10-29). Install mode (the user, 2026-12-11; manual "Installing programs from their original disks"): programs whose install check refuses a RAM drive install from a D64/D71 of their original disk under GeoUltra's own serial; until the next fresh start, not for normal work. [Details](DECISIONS_DETAIL.md#serial-number). |
| Clock | Ultimate real-time clock through UCI (`DOS_CMD_GET_TIME`) at every boot; optional NTP sync through the Ultimate's network |

## Drives A-D

- One REU block driver for all drive types; geometry tables map track/sector
  to a linear offset (1541 speed zones, 1571, 1581, native). A block
  transfer is one 256-byte REU DMA.
- `driveType` = `$80 | type` (the GEOS RAM-drive convention; native = 4).
- Mount: one UCI `LOAD_REU` of the image file to the drive's bank range;
  the mount table holds path, type, REU base, size and dirty state.
- Dirty map: one bit per block in bank 1 (a 16 MB native drive needs 8 KB).
- Write-back of changed runs only: open the image with attribute `$03`,
  seek, then `SAVE_REU` that range (verified on the U64, see below).

## Berkeley assets to replace

System font (own 9-point font with BSW metrics: height and baseline, so
dialog layouts stay right), standard icons (OK, Cancel, ...), deskTop.
User-owned printer drivers keep loading as files; input and disk drivers of GEOS 2.0
are not supported (the user, 2026-12-30: [DRIVERS.md](DRIVERS.md)).

## Resident ROM

Keeping part of the cartridge mapped as resident ROM does not fit the
GEOS memory map, so the cartridge stays a boot and overlay store:

- `$8000-$9FFF` (the Megabyter window) holds the GEOS variables
  (`$8000-$88FF`) and the disk driver (`$9000`); while the ROM is mapped
  the CPU reads ROM there. `$A000-$BFFF` (a 16 KB window) is the screen
  bitmap, which GEOS reads back (XOR drawing, `RecoverRectangle`); the
  VIC-II would still show RAM, but the CPU would read ROM. Ultimax mode
  removes most of the RAM.
- Banking the ROM in briefly (interrupts off) for self-contained routines
  that never touch `$8000-$9FFF` is possible, but gains nothing: cartridge
  ROM runs at bus speed under turbo (1.5x against 55x for RAM, measured in
  u64-bbcbasic), and the whole ROM is in the REU already, at DMA speed.
- C128: the MMU maps the external function ROM only on request, so
  occasional ROM calls are possible there; decided in phase 5.

## Upgrades (the user's decisions, 2026-12-05)

Issue #23 (a tester replaced Beta 1's crt and cfg: no pointer, no keys;
a fresh home folder worked) and Bruce Thomas's note on keeping serials.
Aim: people move to a newer version effortlessly; the user, 2026-12-05:
"prioritise proper version upgrade instructions and safeguards".
- **Detection:** `[system] version=` in SETTINGS.INI, written by each
  build. A start that finds another version (or none: before this
  scheme) runs an upgrade pass: what changed format checked or rebuilt,
  an old hibernation handled (below), then one line on the screen:
  "Updated from 0.9.1 to 0.9.2".
- **Format numbers (the user, 2026-12-05):** every file GeoUltra writes
  and reads back carries its own format number, not the release
  version: SETTINGS.INI, MOUNTS.INI and RECENT.INI a `[geoultra]
  format=` line, theme files a `format=` line (read leniently), FONTS.DNP
  a marker in the image, HIBERNAT.BIN the release version in its header
  (besides the build ID). No number: format 0 (before 0.9.2). A file is
  converted only when its own format changed; the release version stays
  in SETTINGS.INI only. User data (disk images, BACKUP, prints, font
  CVTs, gush's scripts and history) is not stamped.
- **Old hibernation:** a HIBERNAT.BIN of another build (never resumed:
  the build ID) is renamed HIBERNAT.OLD, with a note that the session
  could not be resumed (the images were written back before it was
  saved).
- **Ways out:** CTRL held at the start: a safe start for this session
  (built-in theme, no auto-execs, no hibernation, nothing on the stick
  changed), so Settings can repair things; the start screen names the
  key. Settings' System page: "back to defaults" (SETTINGS.INI kept as
  SETTINGS.OLD). No automatic safe start after a failed one (decided
  against).
- **What the user does:** replace geoultra64.crt and .cfg, start.
  The manual adds a checklist for careful users (a backup of GEOULTRA,
  no hibernated session, the version in the info box afterwards). An
  upgrade tool on the PC: after 1.0.
- **Test before each release:** an upgrade from the previous release's
  home folder (on a test copy) to the new build, on the U64.
- First: reproduce #23 (Beta 1, then Beta 2 on the same home folder).
- **SETTINGS.INI first (the user, 2026-12-10):** next to HIBERNAT.BIN
  the file an upgrade can trip over (four writers, six readers). Done
  2026-12-10: the format numbers as far as useful now: SETTINGS.INI
  (Settings when it saves; the desktop when it finds another version;
  "back to defaults" keeps `[geoultra]`), MOUNTS.INI (module 70), theme
  files (`[theme] format=1`), HIBERNAT.BIN (the release at header + 13);
  a format number already there is never lowered (a newer version's
  file stays as it is). RECENT.INI and FONTS.DNP stay without one until
  a format changes (no number: format 0). `make test-upgrade-u64`:
  s12u64.py starts GeoUltra with ten SETTINGS.INI files a stick could
  hold (Beta 1's and Beta 2's layout, unknown keys and sections, wrong
  values, LF-only and CR-only, empty, long lines, garbage, too large);
  d55u64.py runs the previous release's cartridge (`BETA_CRT`),
  hibernates, then this build on the same files.

## Localisation (the user's decisions, 2026-12-09)

From an outside proposal (multi-language support, EN/DE/FR/SV) and
Werner Weicht's test with German programs: German GEOS programs use the
system font's ASCII slots for national characters (ISO 646-DE / DIN
66003: `@`=§ `[`=Ä `\`=Ö `]`=Ü `{`=ä `|`=ö `}`=ü `~`=ß) and expect the
German keyboard (QWERTZ, `:` ö, `;` ä, `@` ü, `+` ß), so on GeoUltra
their menus showed `{|}` and the umlaut keys gave `:;@`.

- **Two settings:** the character set for programs (English or German:
  the system font's eight slots, the keyboard tables, `nationality`
  `$C010` = 1, GU PostScript's Real mode mapping those codes), and later
  GeoUltra's own interface language. Both take effect at the next fresh
  start, not live: open programs, tasks and a hibernated session hold the
  old state.
- **1.0:** the German character set for programs. The German glyphs are
  our own (their widths to be measured on German GEOS); the key tables
  are our own, from the behaviour of German GEOS (mist64's reassembly
  with `german_keyboard`, GDOS64's source by Markus Kanet: read only, a
  credit comment where it was used). The English and German tables and
  fonts are in the cartridge and copied over the resident ones at the
  start: no resident room.
- **1.0 (until 2026-12-23: 1.1; with the German manuals and Weblate):**
  GeoUltra's interface in German (refined 2026-12-18 in
  [LOCALISATION.md](LOCALISATION.md): numbered texts in REU tables, PO
  files, the groundwork before 1.0; it replaces the build step below):
  the English text stays in the
  source, a build step makes the German images from a translation file;
  English and German both in the cartridge (with GUlliver and GUru, an
  estimated 750 KB of the 1 MiB); further languages as packs on the stick
  (`GEOULTRA/lang/<language>`, checked against the version, loaded at the
  start instead of the English images). README and manual in German
  perhaps in 1.1; the other documents stay English. French and Swedish
  only with their GEOS disks to test against. Since 2026-12-29: nine packs
  in 1.0, `lang/<language>.gul`, AI drafts (Dutch checked by a native
  speaker); a text an older pack lacks is English (LOCALISATION.md).
- **gush** always uses the English character set (GUSH.md, "Keys and the
  line editor").
- **GE fonts (user, 2026-12-09):** GU Serif GE, GU Sans GE and GU Mono
  GE, the GU fonts with the German letters in the DIN 66003 places, under
  IDs of their own (base + 400: 427, 428, 430), as Berkeley gave its
  national fonts their own IDs (Roma_GE). On the German samples disk,
  not on drive E (programs list the document disk's fonts first;
  geoWrite's menu has room for seven). gwgen's `charset = "de"` writes
  German documents; gwps and GU PostScript print the GE fonts as the
  PostScript fonts re-encoded with the German letters in those places
  (2026-12-10, the user's choice with language packs in mind: the
  prolog and the national vectors as psw's VLIR record 1, generated
  from gwps; a pack adds an entry, no code; PSW.md).
- **Done first (2026-12-09):** GEOS 2.0's own keyboard behaviour, which
  the German tables build on: the up arrow `^`, the pound key KEY_BPS,
  CTRL + a letter $01-$1A, the nine C= replacements (`{ } | _ \ ~ ``)
  (src/kernal/keyboard.s, ARCHITECTURE.md "Keyboard"); and the system
  font's character 128, the C= sign of Berkeley's menu shortcuts (#29).

## Validate (issue #11; done 2026-12-10)

Paul B. Murdaugh, the author of Super Validate (ReRUN, March/April 1992),
agreed on 2026-12-10 that GeoUltra's Validate follows his program's
design and error reports, with credit in the manual, the README and the
source (the user's mail; a public note on #11). Own code; his program is
not shipped (the user: no separate download for now). The plan, from
his documentation (behaviour only):

- **Where:** a file engine function (`FE_VALIDATE`, r0 = a drive path
  `/a`-`/d` or a mounted image's), so the desktop (the disk menu, a
  mounted image's context menu) and gush (`validate /a`) share it; in
  overlay modules of their own.
- **What:** a new BAM built in a scratch copy: the directory header and
  its BAM blocks, the directory chain, the border block (the GEOS
  header's `$AB`), and per file the header block (GEOS files), the
  sequential chain or the VLIR index and each record's chain; on native
  drives each folder (its header, chain and files) in turn, on a 1581
  its partitions as the drive shows them. Every link checked: a track and
  sector inside the disk, no block taken twice, a chain that ends.
- **Stops at the first error**, with Super Validate's reports: the disk
  cannot be opened; the border page is bad; a directory page cannot be
  read; a file's header block, its VLIR index or a VLIR record is bad;
  a sequential file is corrupt; a block used twice (the BAM). The report
  names the file, the error, the track and sector, and the previous one
  (where the chain can be cut, as his documentation describes).
- **Only when all is well** the new BAM is written (the drive's own BAM
  routines, so 1541, 1571, 1581 and native alike) and the report says
  how many files and blocks were checked and how many blocks were freed.
- **Tests:** in VICE, D64/D81/DNP images with each kind of damage made by
  a script (a cross-linked chain, a bad border block, a broken VLIR
  record, a chain beyond the last track), each report checked, and a
  clean disk whose BAM had leaked blocks freed.

**Done for gush (2026-12-10):** `FE_VALIDATE` (39; src/kernal/enginevalid.s,
modules 143-148) and gush's `validate [path]` (src/gush/valid.s, overlay
3). The map is a bitmap in a free REU bank (the first one after
`FE_FIRST_BANK` that no drive and no kept image copy uses; 32 x 256
bytes, the native BAM's layout: a set bit is a block in use), with the
VLIR index and a stack of 64 folder levels in the same bank. The whole
disk is checked from its root, whatever folder the path names. Marked
first: the header and BAM blocks (1541 18/0, 1571 18/0 and 53/0, 1581
40/0-2, native 1/0-1/33). A 1571's track 53 is left as the BAM has it
(DOS keeps it all in use); a 1581 partition (CBM type 5) is marked as
its blocks in a row, not checked inside. A file's header block is
followed as a chain (one block for a GEOS file). Without an error the BAM
is compared block by block with the map: the driver's `FindBAMBit`,
`AllocateBlock` and `FreeBlock` on 1541, 1571 and 1581, the working copy
in REU bank 1 a track at a time on native drives; `PutDirHead` writes
it. Test tests/engine/validate.py (`make test-engine`, VICE, 21
checks): a D64, a DNP with a folder, gush's D81 and a D71; the BAM wrong
both ways; five kinds of damage, each report and the BAM left as it
was. Found on the way: OvReport tested Y's zero for "no error" (sta keeps
the flags), and the border block's test looked at its sector.

**The desktop (the user, 2026-12-10: "in menu and context menu"):**
geos > GeoUltra > validate disk (the file menu is full: a 14th item
would run off the screen) and the context menu's 13th item, validate
disk; both call `Validate` (infobox.s, overlay 10 since 2026-12-17; ctxmenu.s, overlay 7 before): the drive under the
cursor when it is an entry of "/", else the drive of the folder shown,
checked with the hourglass, the report in Info's dialog (five lines:
the title or the file's name, the part, the error and its block, the
block before it, "the disk is left as it was"; or the files, blocks
and what the BAM freed and took), the list read again after a BAM was
written. Room: Follow (list.s, 80 bytes) moved into overlay 8, its only
caller, which leaves the core 64 bytes free with the new items (3
before); overlay 7 got its room by moving About (GeoUltra info)
into overlay 3 beside the version note (about.s; Digits shared through
digits.inc). Test tests/desktop/d52.py (VICE).

## Still open

- A default icon (the user, 2026-11-27): done the same day for 0.9.1. A
  GEOS file whose header icon is in GEOS's format but all zero (63 zero
  bytes) gets the generic icon in the icon view, not an empty place
  (iconview.s; tests/desktop/d41.py).
- ToBASIC's typed command (RUN) does not arrive on the user's U64 with
  JiffyDOS as the kernal ROM (VICE with the stock ROMs: it does), also
  at 1 MHz (2026-11-27). Suspected: JiffyDOS's start sets its own NMI
  vector or clears the keyboard queue after the NMIs. For 0.9.1, with a
  U64 test; Beta 1 documents it (type RUN).
- U64 tests failing before 2026-11-27's changes too (checked against
  ddb6369): s5u64 "gunew.d71 made and mounted on D" (made, but the mount
  reports DEV_NOT_FOUND) and spu64 "spool=2048: banks above 27-28 taken"
  (no extra banks shown). geoludou64 and themeu64 need drive C (the apps
  DNP) mounted, s5u64 and spu64 the room without it: their setups differ
  (to note in each test). After Beta 1.
- The GEOS 2.0 deskTop's geos menu does not list drive E's desk
  accessories (GU Folder): the deskTop collects them while reading drive
  A's directory itself, not through `FindFTypes`, where the kernal adds
  E's (applications such as geoWrite list them). GeoUltra's own desktop
  will; until then GU Folder is reached from an application's geos menu
  (user's hand test 2026-11-06).

- The Command Interface unlock at boot (`$AB` to `$D038`, `$CD` to `$D036`,
  mount.s) did not bring the UCI up on the U64 on 2026-11-04 after a
  GDOS64 session had left it disabled in the running settings (nothing
  mounted). Retested the same day with the interface disabled after a
  plain reboot: the unlock worked. `MountAll` now waits up to about 2 s
  for the interface after the unlock (as the Ultimate library does); the
  state after a GDOS64 session is still to retest.
- geoPublish: both unkeyed copies the user has fail on GeoUltra, genuine
  GEOS 2.0 (VICE) and GDOS64 (U64, user's test 2026-11-04): defective
  copies; a working one later, e.g. from the original disks through the
  serial bypass.
- Native folders without a name in their header (DirMaster leaves it
  empty): done 2026-11-26, OpenDisk takes the entry's name in the parent
  folder (reudrv.s EntryName, module 82; tests/drives/folders.py).
- BASIC programs on GeoUltra drives: done 2026-11-26. GEOS 2.0's
  deskTop loads a BASIC file itself only when it loads at $0801 and has
  fewer than 121 blocks (r5 = its entry); any other it starts with r5 = 0
  and `LOAD "name",8[,1]` (its code read for behaviour only), which BASIC
  would send to the IEC bus. ToBASIC now reads such a file from the
  GeoUltra drive into REU bank 188 and fetches it into place after the
  switch to BASIC ($0801-$9FFF; others go to the bus as before), typing
  what followed ":" or RUN. The boot files of GEOS 2.0, Wheels,
  MegaPatch3 and GDOS64 (the names on their disks) are refused with a
  dialog in both ways (tobasic.s, modules 128-130; tests/drives/tobasic.py,
  `make test-tobasic`). Since the same day (the user's decision) GeoUltra's desktop
  (open on a PRG, desktop.s Ov_RunPrg; d40.py) and gush (the PRG's name,
  prog.s RunPrg; g23.py) run a PRG of a GEOS drive this way, asked
  first, through the shared src/inc/prgrun.inc (LOAD "name",dev,1; the
  kernal types RUN for a program at $0801 with ",1" too).

- Conformance, the menu case where GEOS 2.0 showed "System error" after a
  click on the third item of the test's sub-menu: settled 2026-11-26, a
  test artefact. GEOS 2.0 lays the items out 14 dots apart as the
  sub-menu expects and, in a vertical menu of its own, calls the third
  item wherever it is clicked (two new cases, GeoUltra passes them); in
  the open constrained sub-menu the harness's injected press misses
  (GEOS 2.0 calls nothing at y 44-46 and a fourth, non-existent item
  from y 48: the bytes after the structure, a jump into its disk driver
  area, the BRK found at $F236 through its menu dispatch), as its own
  input driver moves the pointer between the events
  (tests/conformance/menu.py, `action`).

- Extended jump table: settled, `guExtTable` (`$C0E4`) points to it
  (ARCHITECTURE, "Folders").
