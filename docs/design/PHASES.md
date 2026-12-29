# GeoUltra: phases

> **Design record.** This document records how a part of GeoUltra was
> decided and planned; parts describe plans that changed later. The
> manuals (docs/manuals/) describe GeoUltra as it is.

The phase plan and what each phase step delivered (moved out of DESIGN.md on 2026-12-09).

<!-- toc -->
<ul>
<li><a href="#phases">Phases</a>
</li>
</ul>
<!-- /toc -->

## Phases

| Phase | Content |
| --- | --- |
Phases 1-3 target the Ultimate 64 family (and VICE 3.10 for what needs no
UCI).

| Phase | Content |
| --- | --- |
| 1 | Boot ROM with `.cfg` start-up check, REU manager, REU drive driver, core kernal (memory, math, graphics, processes/IRQ, input driver), turbo control, conformance harness against GEOS 2.0 in VICE |
| 2 | Text and fonts, menus, icons, dialogs, file system up to VLIR: geoWrite and geoPaint run |
| 3 | File-manager engine with gush, the shell, as its first user; desktop and tools (settings, mount dialogue, themes, mouse pointer designs), hibernation, swapping (tasks, spooler, clipboard), printing (virtual printer, PDF, PostScript, network push and the PC receiver), clock, palette |
| 4 | C64 with an Ultimate II+: same `.crt`, without turbo and palette; test UCI unlock and REU on the U2+ |
| 5 | GEOS 128 cartridge on a C128 with an Ultimate II+, 40/80 columns |
| 6 | Real IEC drives: slow universal driver, then turbo drivers (1541, 1581, 1571, CMD FD/HD) |

**Version 1.0 (the user, 2026-11-14):** Beta 1, then the rest of
phase 3 (task switching, printing, spooler, clipboard), the documents
(user manuals, technical reference, developer guide) and the serial
numbers per application (`[serials]` and the Settings card); after that
the 1.0 release. Phases 4 (Ultimate II+), 5 (GEOS 128) and 6 (real IEC
drives) and the network roadmap are 1.x and later. Order of work
(agreed 2026-11-14): a code sweep that takes "step" and "phase" out of
the code and the UI; the rest of phase 3 (task switching first, then
spooler and clipboard, then GeoUltra's own fonts (moved ahead of printing by the user, 2026-11-15), then printing); the serial numbers per
application; Beta 1; then the beta's feedback alongside the Ultimate II+
version (phase 4, mostly the same cartridge), and later the C128
(phase 5) as its own track; then 1.0. (Superseded for phase 4 by the
scope below.)

**The way to 1.0 (the user, 2026-12-25; newer than what follows):** Beta 6 =
what is built, plus own pointers (#43), plus GeoUltra128 in a download
of its own (a beta as the C64 version, no longer a "preview": the user, 2026-12-26, after the hand tests on the C128); both released together, after the second look at the
code, the full regression and the hand tests on the U64 and the C128. Beta 7 =
the Ultimate II+/II+L on a C64, all of the Ultimate's devices, the rest of the
C128. Then a last beta for the technical reference and developer guide, German
corrections and tests. 1.0 has the C128 as a full part, and does not wait for a
firmware fix (3.14d named).

**Scope of 1.0 (the user, 2026-11-26):** the Ultimate 64 family only;
the Ultimate II+ (phase 4) becomes 1.1. Between Beta 1 and 1.0:
(1) the beta's feedback, released as 0.9.x; (2) the technical reference
and (3) the developer guide (below, "Releases and documentation"; first
versions 2026-11-26: docs/reference/TECHNICAL_REFERENCE.md and
DEVELOPER_GUIDE.md, to grow with the beta);
(4) BASIC programs on GeoUltra drives started by ToBasic itself, and
GEOS 2.0's, Wheels', MegaPatch3's and GDOS64's boot files refused there
("Still open"; done 2026-11-26); (5) the Command Interface unlock retested on the U64
after a GDOS64 session; (6) native folders without a name in their
header take the parent entry's name (done 2026-11-26); (7) the conformance menu case
where GEOS 2.0 shows "System error": a GEOS 2.0 bug or a test fault
(done 2026-11-26: a test artefact).
For a 0.9.x update (the user, 2026-11-26): `gufetch`, a fastfetch-like
gush command (an external command in /e/bin): a small logo beside the
version and build, the machine and firmware (FE_UCI; to check on the
U64 that the model is reported), speed (FE_TURBO), REU use, drives A-E
and their images (FE_MOUNTINFO, FE_DF), tasks (FE_TASK), IP address and
date; about a day with a VICE test. Decided (the user, 2026-11-26): the
name `gufetch`; a logo of gush's own characters (text, so `gufetch >
file` works); all four groups of lines (system: version, build, machine,
firmware, speed; memory and drives: REU size and use, drives A-E with
their images and free space; session: tasks, print queue, uptime since
the cold start, theme; network and time: IP address, date and time, NTP
server); always the same screen, `-s` a short text-only form for scripts. **Done 2026-12-10** (src/cmds/gufetch.s, tests/gush/g24.py): without
the firmware version (the Command Interface has no command for it) and
without the uptime (no room left in the kernal's resident part for a
frame counter: KEXT, the high and the low kernal area have 1, 5 and 2
bytes free); `-s` gives the same lines without the logo.
**Own colour geoPaint samples** (the user, 2026-12-02: both, the poster
first): third-party pictures (Bruce's juggler) may be shown, not
shipped, so GeoUltra gets its own, made in Python on the PC as 640 x 720
PNGs designed for two C64 colours per 8 x 8 card and imported with
`gptool.py import --colour`, for the samples disk and colour-print
tests: (1) a GeoUltra poster (the name in a GU font, the idi8b logo in
the C64's colours, a stylised C64 with an Ultimate, feature captions;
flat colours); (2) a rendered scene from our own small ray tracer
(shiny spheres and a GeoUltra logo object on a checkerboard under a sky
gradient, dithered to the palette; original, no figure).
**Epson page height as GEOS 2.0** (the user, 2026-12-02, from Bruce
Thomas's prints): GeoUltra's Epson driver prints at exactly 80 dpi in
both directions (fine feeds, ESC J n/216", in a five-band cycle);
Berkeley's prints each 8-row band at the pins' 1/72", so its pages are
80/72 = 1.11 times taller (measured on Bruce's calendar: 295 against 265
pixels, 1.113). Plan: a Settings > Printer choice "true proportions (80
dpi) / as GEOS 2.0 (72 dpi down)", the latter feeding 24/216" per band;
proposed default as GEOS 2.0 (what users compare with, layouts made for
it); whether GU PDF follows it is to be decided. With it: Bruce's colour
print comparison and colour in GU PDF (the user, 2026-12-02: no reason
not to; GU PDF writes each page as a 1-bit /ImageMask and ignores
PrintBuffer's r2 colour bytes, which the Epson driver uses; plan: per
colour present on the page one mask of the pixels in its cards, drawn
in that colour, so black-only pages stay as they are; alternative a
4-bit indexed image with RunLength) (private/incoming/bruce/ColorPaintFile.d81, GU PDF's
geoPaint-20261129-125259.pdf: one print vivid, one pale) and a clearer
name for the colour-capable Epson driver (FX/JX-80).
**Sticks coming and going** (Bruce Thomas's question, 2026-11-29; two
sticks, the one with images pulled to add more): (1) "remove stick
safely": write back all drives, save the session, pause write-back
until the stick is back; (2) a write-back that fails because the stick
is gone keeps the changes in the REU, warns, and retries when it is back
(first check what happens now: writeback.s clears the dirty map only
after success?); (3) no silent new home folder: when none is found, ask
before creating one (now FindHome makes an empty one on the next device,
and the settings seem lost); (4) a setting for the home folder's device.
Built 2026-12-17 (the user's design that day): (1) geos > GeoUltra >
remove stick (desktop remove.s: FE_REBOOT Y = 2, then a box until
FE_STAT finds the home folder again); (2) F_WBFAIL in the drive flags
(busy.s sets it before each try, writeback.s clears it on success;
guDrvFlags $C0E7), the desktop's status line names the drive (spool.s
WbCheck); (3) FindHome sets guNoHome ($C0E9) instead of making a folder,
the desktop asks (home.s); (4) [system] home= (mount.s HomeDev, module
166: the first device's INI names another with a GEOULTRA folder, whose
INI is read instead; home=first there goes back), Settings' Start page.
Tests: d60 (VICE: the warning, the question), s7 (the row), d36u64
(remove stick), homeu64 (home= without a folder there: unchanged). The
switch between two folders: a hand test (only one device with a
GEOULTRA folder on the test U64).
**Year 2000 for Berkeley's programs** (issue #10; the user, 2026-11-29:
auto-fix in memory; built 2026-12-02): GEOS's year is two digits;
Berkeley's programs add a fixed 1900 (`lda year / clc / adc #$6C / sta zp
/ lda #$07 / adc #0`), so geoPublish printed "1926". Werner Weicht's Y2K
patches (1999) change $6C to $D0 on disk; GeoUltra does it in memory:
LdApplic checks the class name (geoWrite, GEOMERGE, geoPublish, and
geoLaser and geoPubLaser with the same code: first 8 characters) and sets y2kOn, and while such a program runs every ReadFile
scans what it loaded (its record 0 and the overlays it reads itself with
PointRecord and ReadFile) for the sequence (y2k.s: Y2kScan resident, the
class check module 134). Desk accessories: LdDeskAcc changes the century
digits of the known Calendar versions (1.2: $0406/$0407, as Werner's
Calendar-Patch; 1.0: $067A/$067F, found here), only when every original
byte matches. `[system] y2k=off` switches it off (mount.s). Credit:
Werner Weicht's notes, Bruce Thomas. Limit: an old file's 1988 shows as
2088 in a corrected program (as with Werner's patches). Tests:
tests/apps/y2k.py; the user's geoPublish print on the U64 (December 2,
2026). Point 1 of #10 (weekdays one column off) was a half-finished save
of the calendar's text, confirmed with Bruce's corrected file.
**Programs patched for MegaPatch 3** (issue #13, the user, 2026-12-02,
low priority): such copies can use MegaPatch's kernal extensions; the
MegaPatch geoPublish prints Bruce's calendar with a small font for the
48-point title and wrong characters for the date's digits (the original
prints it right). To find out which extensions they call and whether
GeoUltra offers them or says so clearly.
**Settings: room for more pages** (the user, 2026-12-02): the page list
holds exactly 10 names (16-pixel rows from y 16 to the button line), all
in use; the planned switches (the year-2000 correction, the Epson page
height, colour in GU PDF and its backgrounds, the home device for sticks,
later MegaPatch) need room: a page list that scrolls (or two columns),
then a Compatibility page (year 2000, the protection bypass). Until then
the year-2000 switch is an INI key only.
**Text pages in GU PDF, before 1.0** (the user, 2026-12-29: "GU PDF learns text
pages"; built the same day, tested in VICE, not yet in a PDF from the U64): draft and
NLQ give Courier text, not a picture of it, so it can be searched and a page takes 1 to
6 KB. A text page keeps the five objects of a page of dots, so the driver's xref and
updates serve both, in one document too. 80 x 66 on both papers (12 points a line on
A4, 11.6 on Letter); German programs' umlauts follow `charset=de`. How: `src/printer/pdf.s`,
`src/inc/pdftext.inc`; tests: `tests/print/pdfsim.py`, `tests/uci/pdftext.py`.

**Colour in GU PDF, before 1.0** (the user, 2026-12-02; built and
hand-tested on the U64 the same day): per page, besides the 640 x 752
image mask, two 80 x 94 images over the Ultimate 64's default palette
(/Indexed): the cards' background colours (paper, drawn first, whole) and
their ink colours, which the mask stencils (PDF 1.3 explicit masking,
/Mask): the page looks like the screen. The user's first choice was ink
only; the juggler showed that geoPaint pictures keep their colour in the
backgrounds (black ink on 7199 of 7200 cards), so backgrounds too (the
user, the same evening); a switch to leave them out can come with the
Settings pages. Kernal: FE_PDFCOL (enginepdf.s, modules 136-137): each
band's 80 colour bytes (PrintBuffer's r2, a pointer, as geoPaint passes
it; HG2G's text describes an older convention) into
GEOULTRA/print/gupdf.tmp at band x 80; at the page's end the driver
closes its PDF and the kernal writes the low nibbles, then the high
nibbles at its end (the Ultimate's "open always" starts at 0: SEEK to the
length the driver gives; the new length back in r0/r2L), gupdf.tmp
deleted. Driver: five objects a page (mask, paper, ink, content, page);
its PDF texts moved into the script files on drive E (a table of words,
W_*), write buffer 760 bytes. geoPaint passes colours only in its colour
mode, which a document's header byte $86 (1) switches on at load (a
"color on/off" item in its options menu). Tests: tests/print/pdfsim.py,
the U64 variant of prnu64.py with the 16 colours as bars; the user's
juggler print.
**Speed sweep at 1 MHz, first round** (2026-12-02): tools/dev/profile.py
(PC sampling in VICE at real speed, by routine and overlay); text by
glyph (FastGlyph: the screen address stepped, not looked up per row),
LineOp's whole cards in a tight loop (FullCards), a menu drawn in module
133: a click in the list 25 -> 15 frames (U64 with turbo off: 0.55 ->
0.33 s); the user: "spectacularly faster at 1 MHz". BitmapClip and
BitOtherClip moved to module 135 for the room (72 bytes free in CODE).
**Test to fix (2026-12-04):** tests/apps/y2k.py is unreliable in VICE:
geoPublish's ReadFile of record 5 in its hook sometimes takes minutes
(b26, b27, b29 in test-desktop's parallel runs; once alone too, 3 of 6),
other times seconds. The correction itself works (the user's hand test,
2026-12-04). **Found (2026-12-05):** the test's own hook set the PC
wherever VICE had stopped geoPublish (an interrupt, a ROM routine), so
the call could hang, by the build's stamp; now through appMain from
MainLoop (23ca832), stable.
**The Ultimate's devices** (issue #14, a tester on Discord, 2026-12-03):
the Ultimate names a USB stick after its port, so a stick in the U64's
internal port is /USB2, which GeoUltra did not know (tables of usb0,
usb1, sd). Beta 2: usb2 added to the tables (mount.s FindHome with
DEV_N, enginepath.s and engineult.s Tops, the desktop's sidebar code
'2', gush's drive slots 9). Planned (the user, 2026-12-03, before 1.0):
the devices from the root listing, as the UCI library's uii_scan_media
reads it: the file engine takes any first part that is not a GEOS
drive letter as a device; the sidebar and gush keep a name per line
instead of a one-character code; the home searched USB*, SD, then
others (never Temp; Flash and network links to decide); the cold
start's search moved out of INIT (full) into a module.
**Built 2026-12-27 on branch `devices`, for Beta 7, but for the home
folder's search:** the firmware names a stick USB and the ports on the way
to it (USB12: hub in port 1, its port 2) and adds L1, L2 for a card
reader's further slots, so a fixed list cannot do. Taken as devices: "sd..."
and "usb" with a digit; not Temp, Flash (the Ultimate's own settings and
ROMs) and ftp (1.1). FE_READDIR on "/" lists the Ultimate's own root
(modules 38, 40), the desktop's sidebar keeps the paths in rootPool
(desktop.s), gush six devices' folders (drives.s). Tests: tests/uci/
devices.py, devices128.py, gushdevices.py. The home folder on such a
device (FindHome, `home=`, Settings' list) waits for what Beta 6's
start shows.
**Speed sweep, step 2** (2026-12-03): tools/dev/profile.py measures any
action (frameCount until MainLoop idles): the file menu 40-56 -> 37
frames (VerticalLine's address once per card); a drive's list 89-180
frames, of which overlay loads 10-14%: drive A's list cost 453 module
loads (module 22 the file engine 165, 81 85, 28 50, 55 49). Tried and
dropped: leaving the called module in the slot after OvlCall when the
stub and its caller are resident ("System error near $9EDB"): a module
that calls a resident routine with a plain jsr, which then calls another
module, returns into the wrong module; safe only with the whole stack
checked. Better candidates: fewer engine calls per list (a batch
call), or the busiest pairs of modules merged.
**Speed sweep, step 3** (2026-12-13, after Beta 3; issue #12, #28):
the file menu had gone back to 56 frames with the C= sign and the bold
shortcut letter (#29), both on the pixel path: FastSetup takes bold and
cells up to 16 columns (WideSetup/WideRows, three bytes, in the low
kernal area after DrawLine moved to module 135): 39 frames. Two panes
after a program (43 entries on the left): 4.15 -> 2.07 s, timed by the
clock (the interrupt is off while lists are read, frameCount stands
still): DrawPanes read the active folder twice (now FE_PWD first);
FE_READDIR on a plain drive ran OpenDisk on the way out after every
entry and went through modules 81 and 125 for SetDevice (now
FE_TOUCH_DRIVE, the header only for a long name); StartAppl left
InitMachine's module 100 as ovCur, fetched back after every overlay
call of the program (now NO_MODULE before the program starts, the stack
being reset). A list read: 564 -> 194 module loads, 4 per entry
(tests/engine/rdloads.py). Measuring note: the profiler's drive scenario
varies 80-240 frames from the release's host timing, while its busy
samples stay the same; compare busy samples, or time by checkpoints.
**A sample GeoUltra leaflet in geoPublish** (the user, 2026-11-28: only
after all other work for 1.0 is done): generated on the PC, not laid out
by hand. The geoPublish document format is not described publicly; plan:
map it from small documents made in geoPublish on the U64 (record 0 page
and fonts, page records with regions, record 53 bitmaps; the text is a
separate geoWrite 2.1 file, `mdgw.py`), write it up in
docs/reference/GEOPUBLISH_FORMAT.md, then a tools/dev generator from a
TOML recipe, in GeoUltra's own fonts so the sample can ship; test by
printing through GU PDF. Reference documents: Bruce Thomas's calendar
(private/geopublish, not to share).
**PostScript from geoPublish documents** (the user, 2026-11-28; with the
leaflet, as it needs the same format knowledge): "make PostScript" is
offered for geoWrite documents only (ctxmenu.s, class "Write Image V2");
a geoPublish document (class "geoPublish Doc V1.0") gets no such item,
and its text file is a geoWrite file, so the item there converts the loose
text without the page layout. First to investigate (the user: Berkeley's
geoPubLaser, in the apps DNP's Publishing folder, prints geoPublish
pages as PostScript for a LaserWriter): how geoPubLaser sends its
PostScript (RS-232 on the user port, the serial bus) and whether GeoUltra
can catch that stream into a .ps file on the stick, as GU PDF does for
pages; that would give PostScript from geoPublish without our own
converter. Otherwise, once the format is mapped, gwps-style
PostScript of the page (regions, text in the document's fonts, graphics,
lines), from the desktop and gwtool. Until then printing through GU PDF
is the way to a PDF of a geoPublish page.
**The web browser, GUlliver** (after 1.0, first on the roadmap; the
user, 2026-11-26): a GEOS application, pages through FrogFind
(frogfind.com: a search engine for old computers whose proxy turns pages
into simple HTML over plain HTTP); a window with the page in GU fonts,
links clicked, a scrollbar, an address line, back and forward. Pages and
history in REU banks lent at run time from the drives' free area (the
dynamic REU room, built first). Besides showing a page: save it as a
geoWrite document (gwgen's layout), print it through the queue,
bookmarks, downloads of linked files to the stick. The name GUlliver
(the user's choice) is to be checked against existing software first.
Decided as well (the user, 2026-11-26): Gopher is a mode of GUlliver
(the same rendering and history), not a program of its own; the BBS
terminal stays its own program, later, named **GUru** (the user's
choice; to be checked against existing software too). Both are built on
one shared
core (src/inc includes and overlays): the TCP layer through FE_UCI,
downloads through the file engine with CVT conversion, and one address
book (http://, gopher://, telnet:// entries in one file); a telnet://
link in GUlliver starts the terminal with that address, as the desktop
starts a program with a document.
After 1.0: the PC tools GUI, re-keying serials (S6), the web browser
(FrogFind), dynamic REU room for applications, `geosdisk shrink`,
ejecting the cartridge, the network roadmap, phases 5 and 6.

**Releases and documentation (the user, 2026-11-12):**

**Documentation round before Beta 1 (the user, 2026-11-19):** user
documents first: one user manual (docs/manuals/GEOULTRA_MANUAL.md: install,
boot, desktop, Settings, gush, printing, fonts, serials, known limits;
gathered from the per-topic manuals), docs/manuals/TOOLS_MANUAL.md (the PC
tools users benefit from: gwtool, gptool, mkappsdnp), the README up to
date, PDFs through pandoc; the technical reference and developer guide
after Beta 1. The sample brochure and the quick start guide are geoWrite
2.1 documents generated directly by a script from a description (text,
GU fonts, pictures such as the splash logo and screenshots), not through
Word.
**Done 2026-11-19:** docs/manuals/GEOULTRA_MANUAL.md (the desktop and gush
manuals folded in), docs/manuals/TOOLS_MANUAL.md (the gwtool and gptool manuals
folded in), the README, `make docs`. The samples (`samples/`, `make
samples`): tools/gwgen.py makes geoWrite 2.1 documents from a TOML
description, laid out with gwps and the GU fonts so pages break where
geoWrite breaks them; the brochure (5 pages, 7 pictures), the quick
start guide (2 pages) and a letter, with the logo as a geoPaint picture
(gptool), on build/samples/geoultra-samples.d81, and the brochure and
guide as PDFs. The screenshots (samples/shots, by samples/shots.py in
VICE) show only GeoUltra's own content: no Berkeley icons, and not the
user's serial number.

**The geos menu (the user, 2026-11-20):** one fixed line, "GeoUltra ▸",
a submenu with GeoUltra info, settings, gush, print queue, reboot (the
session kept, FE_REBOOT Y = 1), reboot fresh (as C= at the start) and
BASIC (ToBASIC, the drives written back); reboot fresh and BASIC ask
first. Three more lines for desk accessories; settings and gush stay on
the toolbar, the print queue on its indicator. No kernal room needed
(desktop overlay code). To build after the clean-room rewrites.

**Version of the beta (the user, 2026-11-20):** 0.9.0-beta1 ("close to 1.0, not there yet"; the sneak peek said 0.1); fixes before 1.0 are 0.9.x, then 1.0.0.

- **Beta 1, at the end of the desktop work in phase 3** (confirmed by the
  user 2026-11-12; Ultimate 64
  family only): after two panes with drag and drop, the settings tool's
  first version (theme editor, desktop, system with REU and drives,
  pointer designs), a stabilisation step (tenth sweep, full regression in
  VICE and on the U64, a hand-test checklist for the user) and first
  user manuals. Before printing and task switching (large on their own)
  and before phase 4 (the Ultimate II+). With release notes, the
  Facebook post and blog text, and a first-look video made the
  established way (VIC-stream capture driven by a scene script, Piper
  "Alba" voice-over, title and closing cards). The video's driver
  (agreed with the user 2026-11-13): an autopilot loaded into the C64
  before the take, which moves the pointer smoothly along the scene
  list (eased paths, not jumps), presses and releases the button
  (clicks, double clicks, drags) and types, from inside GEOS (an
  interrupt-level routine through GEOS's own mouse and key variables),
  so that the recording needs one start command and no memory reads
  that disturb the picture (at most a done flag once a second).
  Done 2026-11-14: a sneak peek at version 0.1 (the repository stays
  private until the release), live at https://youtu.be/KjweEX6IJIk;
  made with tools/dev/video (autopilot.s, pilot.py, scenes.py, edit.py),
  announced on Facebook and a forum.
  Scenes: the boot and splash, the desktop (list and icon view, themes,
  two panes, drag and drop), the mount dialogue, geoWrite and geoPaint
  from folders, gush, GeoUltra Settings (themes, palette, pointer,
  time). Filmed when the hand tests, the file box drive letters and
  the Settings Drives and REU pages are done.
- **Auto-exec files at the cold start** (the user, 2026-11-14, put on
  the roadmap after a question online): as GEOS 2.0's boot runs the
  boot disk's AUTO_EXEC files (input and printer drivers, configuration
  tools) before the deskTop, GeoUltra's cold start should run those of
  drive A (or a configured drive and folder) before its desktop; today
  they can only be started by hand (GetFile handles them). Decided by
  the user (2026-11-14): a list in SETTINGS.INI, `[system]
  autoexec=/a/CONFIGURE` lines (a path with its drive and folder), run
  in that order at a fresh cold start only (not after a resumed
  session), skipped while SHIFT is held (the user, the same day: C=
  stays the resume's key alone, so a fresh start after a broken session
  still runs them; both held: a fully clean start); only GEOS AUTO_EXEC
  files; edited on a new **Start** page in
  GeoUltra Settings (a list with add (a file dialog of AUTO_EXEC files
  on A-E), remove, up and down; room there for later start-up
  choices). Kernal part built 2026-11-14 (src/kernal/autoexec.s, modules
  92-93: the list read into REU bank 1 $1C00 at the cold start's end,
  EnterDeskTop's module 0 starting the next one; U64 test autou64.py:
  two files in the list's order, a missing one skipped, firstBoot FALSE
  meanwhile and TRUE after). Settings' Start page built the same day
  (pstart.s, overlay 8: the list, add through a browser of the GEOS
  drives' folders and AUTO_EXEC files, remove, up, down; VICE test
  s7.py).
- **User manuals** (when design and functions are stable): system (boot,
  drives and images, MOUNTS.INI, hibernation, turbo, the REU), desktop
  (docs/manuals/GEOULTRA_MANUAL.md), gush (docs/manuals/GEOULTRA_MANUAL.md), settings,
  GU Folder.
- **Technical reference** (before 1.0): GeoUltra's additions to and
  changes from the Hitchhiker's Guide to GEOS, as a delta document: the
  information block and signature, the extension jump table, the file
  engine API, folders and long names, native drives, the REU map and the
  applications' REU, hibernation, turbo, the input driver's right
  button, CVT, the file formats (MOUNTS.INI, SETTINGS.INI, themes),
  compatibility notes.
- **Developer guide** (separate, before 1.0): detecting GeoUltra and
  using its additions from a program, gush's external commands
  (docs/reference/GUSH_COMMANDS.md), the geos-oscar64 C library, building and
  testing.

