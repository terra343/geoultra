# GeoUltra: hand tests

> **Design record.** This document records how a part of GeoUltra was
> decided and planned; parts describe plans that changed later. The
> manuals (docs/manuals/) describe GeoUltra as it is.

The user's hand-test lists per release (moved out of DESIGN.md on 2026-12-09).

<!-- toc -->
<ul>
<li><a href="#for-the-user-at-the-computer">For the user, at the computer</a>
<ul>
<li><a href="#gulliver-on-the-c128-2026-12-31">GUlliver on the C128 (2026-12-31)</a></li>
<li><a href="#gulliver-on-the-ultimate-64-2026-12-31-by-the-ai-over-the-network">GUlliver on the Ultimate 64 (2026-12-31, by the AI, over the network)</a></li>
<li><a href="#geoultra128-gulliver-and-guru-on-the-c128-sheet-7-2027-01-01-by-the-user">GeoUltra128, GUlliver and GUru on the C128 (sheet 7, 2027-01-01, by the user)</a></li>
</ul></li>
</ul>
<!-- /toc -->

## For the user, at the computer

**Towards the release candidate: the day's work** (the user, 2027-01-01, Ultimate 64-II,
shortly on the C128; build dfb3675, sheet 8, kept in `private/handtests-archive`). Good:
Programs without a way above its folder and with four disks in use, drive E with four
disks, C= D, the name box on the C128 (also 80 columns), GUlliver's and GUru's address
books, start page, version and links between them, hibernation and a new task with
GUlliver open, the folded sidebar after a restart, PETSCII and ANSI boards, the geos menu,
the joystick. Found:
- GUru gives GUlliver an https address: "This page did not come". GUlliver looked up its
  gateway only on its start page. Fixed (2290b10).
- The English geoWrite (changed for MegaPatch 3), "Create": a box without any buttons, so no
  document on another drive or in a folder either. Fixed (dialog.s, textnum.s;
  tests/drives/mpnamebox.py).
Both tried again the same evening with the next build, on both machines: good, also the name
box of geoWrite 128 in 80 columns, and GUru's new page line under a list of more than nine boards.
GeoDOS 64 V2.991 (#160) works on both, the C128 too.

**After Beta 7: Dutch, the system overview, printing, the C128's start** (the user,
2026-12-30, Ultimate 64-II and the C128 with an Ultimate II+; list
`GeoUltra-handtests-2026-12-30.txt`, kept in `private/handtests-archive`). Good on
both: the Dutch texts everywhere (menus, right button, Settings, gush, questions),
the system overview in 40 and 80 columns, `frame` and the other examples; on the C128
the start picture on both screens, 4 held, the 40/80 key, Settings' Columns in all
three positions, a hibernated session, no "REU copies skip bytes"; in the Companion
the Epson pages as PNG: fetched, opened, deleted (#169). A long line with `lp` is
complete (#166). Found:
- geoWrite's draft and NLQ came as the Ultimate's own Epson pages, not as PDF: our
  drivers said version 1.0, and geoWrite 2.x uses a driver's text entries only from 2.0
  on. Fixed the same night; NLQ's missing spaces are geoWrite's own (GEOS 2.0 prints
  the same). To be tried again on the U64.
- The example `columns` in 80 columns: the pointer stood still, and no click came (a
  program's start runs with interrupts off). Fixed, tried again: works.
- A picture with GU Epson FX-80 in black and white: the Ultimate's "Output type" was
  "PNG B&W"; the manuals say so now.
Skipped, hard to try by hand: a waiting job keeps its printer (#164; tested in VICE).

**Towards Beta 6: power-on, many files, the clock** (the user, 2026-12-24,
Ultimate 64-II, GeoUltra as the start cartridge; list
`GeoUltra-handtests-2026-12-24-poweron.txt`, kept in the user's Downloads).
Good: switched off for a minute and on again, three times, with the drives and
favourites there (#55); a hibernated session comes back; gush's `cp` of 40
files, its question before overwriting, RUN/STOP, `rm`; the view menu's clock
on and off; `alias`; a document's name in gush; the desktop's lists. Not seen:
the box "Waiting for the Ultimate's drives" (the recorder is not back in time);
B2 (the desktop's "40 entries") was not filled in. Asked for, and done on
2026-12-25:
- a count of the files while `cp` and `mv` work;
- another date, number or time format in use as soon as it is saved; only
  another language, for GeoUltra or for programs, asks for a fresh start.

**Towards Beta 6: German and the sidebar** (the user, 2026-12-24, Ultimate
64-II, build 20261223-2255; list `GeoUltra-handtests-2026-12-24.txt`, kept
in the user's Downloads). Good: gush, GU PostScript and GU Folder in
German, a German geoWrite with its umlauts, back to English; the sidebar's
menus for recent documents, drives, roots and "mount selected"; no
"foreground buff" any more; the Companion's prints as PDF. Found, and
changed for Beta 6:
- The order of the favourites was lost at reboot fresh (kept at a plain
  reboot): SideRedraw changed `which`, and the recent list was saved
  instead of the favourites.
- Settings: OK, Cancel and Save too close together, the last over the
  border; the Programs row said "German", now "Deutsch"; "reboot fresh"
  not clear enough, so Settings now asks for it and the note and manuals
  name the menu item.
- gush: a PRG's name typed on the stick ran the file as a script, line by
  line; it is refused now (#103). Running a PRG from the stick itself is
  on the roadmap.
- `cp`, `mv` and `rm` with more than 32 names (#89): before 1.0, done.
- Words: "kompletter Neustart", "C64-Optik", "Abbrechen" for a print job.
- The Companion: tabs on top, several prints at once; its full design
  later, with the file browser.
Not needed after all (#75): "write back now", "make this the home device".
Not tested for want of an image: a write-back with a very long name. The
clock an hour behind (H3.4) stays open: the user takes it for the summer
time bug of firmware 3.15a. Read on 2026-12-24, 01:15: the Ultimate's own
clock was right (zone "Western Europe"); SETTINGS.INI has
`ntp=time.google.com`, `offset=0` and no `summer=`, which is UTC.

**Beta 5 (0.9.4) hand tests** (the user, 2026-12-23, Ultimate 64-II; list
`GeoUltra-handtests-2026-12-23.txt`, kept in the user's Downloads).
Good: the start, settings, daily use (geoWrite, hibernate and resume),
the menus. Found, and fixed the same day:
- After a copy from drive E to a DNP drive and a change of its size,
  files were damaged: the copy's blocks stayed free in the block map
  (#97, since Beta 1), and "fit to files" left the old size in one byte.
  The user's `geoultra-apps.dnp` had both; it was replaced by its sound
  copy, the damaged one is kept as `geoultra-apps-damaged.dnp`.
- A drive unmounted in one task stayed in the other task's sidebar and
  windows; `turbo -s` alone gave an error. (Fixed.)
- In the retest: geoWrite's "Error I:02" for a document in the main
  folder with geoWrite in `Writing` (#98, a gap in #47's fix; fixed,
  `d56.py root`).
- "18 tracks" refused by resize: right, a drive cannot be smaller than
  its files.
- PostScript (#86): no test document at hand; two were made with gwgen
  (`styles.d81`): the styles are right on both.
Retest the same day (`GeoUltra-retest-beta5.txt`): the copy from drive E,
validate, the sizes, two tasks, `turbo -s` and the Companion's typing are
good; drive A's image had no fault afterwards. Found and fixed: #98
(above); noise beside GU PostScript's progress box (its prolog record,
longer since #86, lay where the kernal takes the screen behind a closed
box; `psc64.py` checks it); the Companion's Find did not reach the SD
card behind a full stick. `gush` on drive C still fails: `grow.dnp` was
damaged before the fix, its blocks are gone. #98 and the noise were
checked again by the user on the U64 with the fixed build: both work.

**Branch dnp-resize (after Beta 4) hand tests** (recorded 2026-12-17;
d61u64.py did size..., fit and a paste onto a full drive on the U64):
1. The context menu's **other pane >** and **disk >**: each opens its box
   beside the menu (at the screen's right edge: on the left side); ESC,
   the right button and a click outside close both.
2. disk > size... on a DNP drive: - and + feel right, Cancel leaves the
   drive, OK the hourglass and the new size in the free blocks.
3. A copy onto a full DNP drive with the REU nearly full (A-C as on the
   user's stick): Yes says "Not enough free REU for it."; with room it
   grows and copies. gush: `cp` onto a full drive asks (y/n/a).
4. Info (#60's full box) and validate disk, now from overlay 10, look
   and work as before; the icon view of a large folder still fast (312
   icons cached instead of 376).

**Wheels mode on the Ultimate 64, sheet W1** (the user, 2027-01-01,
wheels-mode 4b61cba). Wheels mode is not ready for 1.0 (the user).
- Work: geoPublish 1.1 starts, creates, closes and opens a document,
  the pointer, tasks, hibernation, Quit (1, 3-7); PostPrint II's Exit
  (14); geoPublish 1.0 opens and prints with GU PDF (16).
- Ugly: geoPublish 1.1's Create box (drive letters drawn over its own
  small icons, 1) and the box for a picture (no list, the disk name over
  the edge, no picture found, 2). The first is geoPublish's own, on Wheels too; the
  list works since 2027-01-02 (WHEELS.md, a file list from the program's own search).
- PostPrint II to a disk file (8-11): `eula.ps` has one empty page,
  `1581.ps` (a geoWrite document, probably ReadMe 1581 in a folder of
  drive A) no page. The same disks in VICE: gpEULA from drive C is right
  (18,358 bytes, as Wheels'); from a folder of a native drive A 12,052
  bytes without pages, and PAGES in the program's box goes from 1 to 0.
  Fixed the same day (WHEELS.md, the current folder in the driver).
- A first print never ended: the destination was probably the empty
  drive D, which had the disk name of B (DrDCurDkNm; it should have
  none). PostPrint ignores the disk error and writes on.
- A print named like the document, on its drive, replaces the document.
- GEOWRITE and GEOPAINT (on drive A) do not start (12); LAYOUT opens in
  odd colours (13; both: WHEELS.md, 2027-01-02). No PostScript printer to test with (15).
- geoPublish 1.0, Annual-2027, scrolled to the left: "System error near
  $BFA0". $A110 to about $C0CF was 0 afterwards (the title bar's
  right part, the screen, the kernal's start), PutDecimal ($BF7B) with it. Not with the build without Wheels
  mode (b5901ec; tried once); not repeated in VICE so far.

**Beta 4 (0.9.3) hand tests: sticks** (recorded 2026-12-17; what the
automatic tests cannot do: pull a stick, or a second GEOULTRA folder):
1. geos > GeoUltra > remove stick: pull the stick at the box, click OK
   with it out ("The stick is not back yet"), put it back in the same
   port, OK: the desktop carries on, the mounted drives still work.
2. A drive changed (a file copied to it), then the stick with its image
   pulled without remove stick: the status line says "Drive A not
   written back: stick missing?"; the stick back: the warning goes and
   the change is in the image (open it on the PC).
3. The stick with the GEOULTRA folder out at power-on, the SD card in:
   "No GEOULTRA folder found. Make a new one?" No: the desktop without
   settings; the stick in, reboot: everything back. (Yes: a new folder
   on the SD card; delete it afterwards.)
4. With a GEOULTRA folder on /USB0 and on /SD (or a second stick):
   Settings > System > Start, Home: sd, OK, reboot fresh: the SD card's
   settings and mounts; there Home: first, OK, reboot: /USB0's again.

Results (the user, 2026-12-18, Ultimate 64-II, firmware 3.15a; lists
`GeoUltra-handtests-2026-12-18b.txt` and `-18c.txt`, kept in the user's
Downloads). Sticks 1-3 work. 4 did not: with a folder on the SD card
the SD's was always taken; the SD's SETTINGS.INI said `home=usb0`, and
the start went back only for `first` (#74, fixed in two steps; checked by
`tests/desktop/homeswu64.py` on the U64 and by the user: works). The
hidden-file folders (#53): a, b, c, d and gush's rmdir work (y and a
do the same with one folder: as meant). The Wheels theme works. Found
and fixed the same day:
- printing from the German geoWrite 2.2 with Werner Weicht's patches hung at "Drucke..."
  with every driver (#71): the ROM's LISTEN waited on the RS-232 flags
  the boot loader left set; English geoWrite, GU MPS, the unpatched
  German geoWrite and geoPaint printed (list A). After the fix: no hang;
  its NLQ quality prints past the GEOS driver to the Ultimate's own
  printer emulation (a PNG, case swapped), Hoch through the GU driver
  (PDF: works). The manual says so;
- the desktop stuck dragging at 1 MHz (#72): works since;
- two panes: the left line broken by a selection in the left pane, in
  every theme (#73): works since;
- geoWrite's file box: RETURN and the cursor keys; geoMerge and geoSpell
  with drive letters (#62): work in English and German programs;
- the MegaPatch 3 geoWrite of the apps DNP ("Disk" button): the letters
  choose the drive (tests/drives/drvbtnu64.py; the manual says so).
Asked for the roadmap: a new document on another drive or folder (#70),
a right-click menu in the sidebar (#75). The full VICE regression on
main 29e68e5 (with s1.py's expectation updated for #74, 4d8b24f): 18 of
18 suites ok. The upgrade check with the 0.9.3 Beta 4 build (deployed
2026-12-18 afternoon over the 0.9.2 setup): "GeoUltra was updated from
0.9.2 to 0.9.3", the info box with 0.9.3 Beta 4, the drives all
mounted: works.

**Beta 3 (0.9.2) hand tests** (recorded 2026-12-10; the user at the
office that day). The cartridge from `/SD/idi8b/geoultra/` (deployed
2026-12-10, still labelled 0.9.1 until the release round). Done by
Claude on the U64 already: charsetu64.py (the charset setting and the
German system font), the VICE regression (18 suites) and test-print with
the German page. For the user, as only a person can judge them:

Results so far (the user, 2026-12-11, Ultimate 64-II, the build
deployed 2026-12-11 morning): 1, 2, 4, 5, 7, 8, 9, 10, 11 (up to 128
images listed, "(more here, not shown)" after them; the user's
screenshot of /USB0/Top200), 12, 21, 22 work. 3: hard to trigger by
hand; the user reports it when one shows up. 6: postponed until the
version is 0.9.2 (it needs a version change). Found while testing, both
fixed the same day: the Language page's second note line missing (#44)
and gaps in the line under the tabs after a switch (#45). Later that
day: German geoWrite from the reinstalled German apps DNP (#46, installed
with install mode under 4755) runs on the U64 with Programs: German and
opens Broschüre, its menus with umlauts (schließen, übersicht): part of
13 and 14 and 26. The evening of 2026-12-11 (the build with install mode
and the backup choices): 13, 14 (printing from geoWrite to PDF too), 15,
16, 18, 20 and 25 work. German geoWrite's own file box has no drive
letters (by design: GEOS 2.0 programs get none) and its Lf-werk button
switches between A and B only, B being C's image while a document's
drive is swapped in (documented in the manual); with Werner Weicht's
4-drive patches applied to the German apps DNP's programs it steps
through every drive with an image. Found: 19, a document in another
folder than its program on the same drive gave geoWrite's error 1:05
(#47, fixed the same night). Asked of Claude: 17 (test documents for
the keywords), 23 and 24 (on the U64). Still to do: 6 (with 0.9.2), 17,
19 again with the #47 build, 23, 24, 26. The second list (2026-12-12,
GeoUltra-Beta3-handtests-2.txt): 23 done by Claude on the U64
(tests/engine/slashu64.py; found #48 and #49); the backup choices' row
(#17) works; 17's keywords work in GU PostScript (header and footer,
English), but geoWrite printed the test documents' three pages as one:
they lacked page breaks (geoWrite's $0C at a page record's end; the
PC-side layout took each record as a page), made again as
test/keywords2.d64 for a repeat: with it, three pages everywhere; GU
PostScript replaces PAGE/DATE/TIME and SEITE/DATUM/ZEIT ("gedruckt am
11. Dezember 2026 um 23:32"); geoWrite's own print on GU Epson left
SEITE, DATUM and ZEIT of the German document as they were (geoWrite
replaces them there, not GeoUltra; German geoWrite 2.1's own tokens are
SEITE, DATUM, ZEIT per mist64's de/strings7.inc; the user printed it
from English geoWrite, which knows only PAGE, DATE, TIME: as expected).
17 done; 26 (install mode, from test/de-d1b-uninstalled.d64) works
(the user, 2026-12-12). The third list (2026-12-12,
GeoUltra-Beta3-handtests-3.txt, the build with the #47 fix): its first
start found the user's session hibernated by the previous build and
said "A session of another build is kept as HIBERNAT.OLD." once, then
started fresh with the settings, mounts and recent list as they were
(the build ID differs, the version is still 0.9.1, so no "GeoUltra was
updated"): the note confirmed working in that situation (#24).
The rest of the third list (2026-12-12): 1a-c (#47: Calendar_ReadMe,
another document of that folder, geoPaint's BSW JUG COL in
Graphics/Samples) work; 1d and 4: geoBASIC hung at its start (#50) and
the German geoSpell too (#51), both found in VICE and fixed the same day
(tests/desktop/d57.py); 2 (the error appendix) and 3 (the German
programs with the 4-drive patches: geoWrite, geoPaint, geoCalc, geoFile,
geoChart, geoMerge) work; 5 not seen yet.
With the fixes deployed as a test build (2026-12-12 afternoon): the
German geoSpell starts on the U64 and works after its question about an
English dictionary. Its start screen clears only the left 256 pixels and
leaves the desktop visible on the right: the program's own coordinate
($3F01 for 319), the same on GEOS 2.0 in VICE; left as it is (the user).
geoBASIC starts on the U64 with its option box; after Quit the desktop
draws as it should (the kernal puts BitmapUp's stores back, #50).
With the 0.9.2 Beta 3 build (2026-12-12 evening; the upgrade tests
s12u64 and d55u64 passed on the U64 first, 123 checks): 7 (Beta 2 from
test/beta2/, hibernated, then 0.9.2's crt and cfg) works: one box said
"GeoUltra was updated from 0.9.1 to 0.9.2. A session of another build
is kept as HIBERNAT.OLD.", then the settings, theme, favourites and
mounts as before. The "updated" part came from the version= that the
0.9.1-numbered development builds after Beta 2 wrote into the user's
SETTINGS.INI; the Beta 2 release itself writes none, so a Beta 2 user
sees only the HIBERNAT.OLD note (as the release notes say). 6 works:
CTRL held at the start gave "Safe start (CTRL held): this session uses
the defaults. Fix the settings in Settings, then restart." (#23, #24).

1. **The pointer** a program sets (#15): geoPaint's tools, geoCalc's
   column pointer, a pointer drawn in GEOS 2.0's Preference Manager.
2. **geoPaint from a folder above** (#16): double-click a geoPaint
   document in a subfolder below geoPaint.
3. **System boxes** (#18): "mount a disk with a desktop" and a System
   error over the desktop: no coloured headings showing through.
4. **Themes with a palette** (#19): a program and a desk accessory in
   the Ultimate's palette with the black border, the theme back with
   the desktop; a document double-clicked starts its program again; a
   second task running geoPaint: C= + RUN/STOP and the task list
   switch between the desktop (the theme's palette) and geoPaint (the
   Ultimate's own) both ways; "close task" in geoPaint's task.
5. **Hourglass** (#20) while a big folder is read and sorted, on copy and
   on mount; at 1 MHz too.
6. **Upgrading** (#23, #24): the first start says "GeoUltra was updated"
   once; a session hibernated by Beta 2 is kept as HIBERNAT.OLD with a
   note; CTRL held at the start: a safe start with the defaults;
   Settings > System > defaults.
7. **Task popup**: choosing the desktop does not start the program under
   its cursor; the normal arrow; a failed start leaves the desktop's
   task its own name.
8. **Text Manager, Photo Manager** (#25): copy something, the menu bar
   stays whole.
9. **The C= sign** (#29) in geoWrite's, geoPublish's and geoCalc's menus
   before the shortcut letter, and in the desktop's menus.
10. **Keyboard as GEOS 2.0** (#34): C= + `:` `;` `↑` `-` `/` `*` `@` in
    geoWrite and in gush; the up arrow, the pound key, CTRL + a letter.
11. **Settings > Drives > choose** (#27): a folder with more than 23
    images lists up to 128, and says so when there are more.
12. **Screen leftovers** (#35): Settings' Start page after the REU page
    has no line pieces; the desktop's list view with 8- and 9-pixel rows:
    the icon column fully blue, no blue in the path line or status bar,
    the first row right under the path line, scrolling and selection
    redraw cleanly to the last row.
13. **German programs** (#32), Settings > System > Language > Programs:
    German, then
    a fresh start (switch off and on, not hibernate):
    - a German GEOS 64 2.0 program (German geoWrite from the forum64
      disks): menus with ä ö ü ß, the German keyboard (`:` ö, `;` ä,
      `@` ü, `+` ß; Z and Y swapped), C= + SHIFT + `,` `.` `-` give
      `<` `>` `^`;
    - gush still types the English way, and the German keys come back
      when it exits;
    - back to English and a fresh start: everything as before.
14. **German samples**: mount `samples/de/geoultra-samples-de.d81`, open
    Brief, Broschüre and Schnellstart in the German geoWrite: the GE
    fonts in the font menu (from the disk), the umlauts right, the
    pictures; the same documents in English geoWrite show `{|}~` (as
    expected). Compare with `samples/de/brochure-de.pdf`.
15. **German printing in GU PostScript**: from the desktop's context
    menu ("make PostScript") on Broschüre, Real and C64 look: the PDF
    (made on the PC with ps2pdf) shows the umlauts in Times and
    Helvetica, bold and italic too; the box at the end says "Written to
    GEOULTRA/print".
16. **The English samples** (`samples/geoultra-samples.d81`): the
    brochure says "Beta 3, version 0.9.2"; the PDFs as before.
17. **Header and footer keywords** (#39): a geoWrite document with
    "page PAGE" in its header and "DATE TIME" in its footer, through GU
    PostScript: each page's number, today's date and the time GU
    PostScript started at; with Programs: German, a document with
    SEITE, DATUM and ZEIT ("10. Dezember 2026", 24-hour time; the C64's
    German path is not covered in VICE). Compare with what geoWrite
    prints on GU Epson for the same document.
18. **The system's hourglass and the backup copy** (#17): open a
    document in geoWrite on the 8 MB apps DNP after a fresh mount, close
    it: with the default (small images) no copy in GEOULTRA/BACKUP/, the
    close almost at once; Settings > Programs > Compatibility > Backup
    copy: all, Save, a fresh start, the same: the pointer an hourglass
    while the copy is made (about 10 s), then the program's pointer
    again. A D81 (the samples): a copy with the default. The hourglass
    also when hibernation saves the session. (backupu64.py checked the
    three settings on the U64, 2026-12-11.)
19. **The Gazette's Y2K disk** on the apps image (`Utilities/Y2K
    Gazette12-26`; `make deploy-apps` first, which replaces the test
    folder's copy): it lists and its documents open.
20. **Validate in gush** (#11), on copies only: `validate /a` on the
    system disk and on a work disk of yours (a D64, a D81, the apps DNP):
    "N files, M blocks in use" and normally "0 blocks freed, 0 taken"
    (a disk written by other programs may free a few lost blocks); after
    a reboot (the images written back) the same again, and `df` agrees.
    `validate /e` is refused (read-only). A disk you know is damaged, if
    you have one: the three lines, and the disk unchanged. On the
    desktop: geos > GeoUltra > validate disk in a drive's folder, and
    the context menu's validate disk on a drive in "/": the dialog's
    lines readable (nothing cut off), the hourglass while it works on
    the apps DNP; GeoUltra info and its splash button still work.
21. **ifconfig** (#6): on the U64 with WiFi off, net0 with its address
    and the WiFi interface (if the U64 counts it) as "disabled"; with
    the network cable out, "link down". WiFi on (an Elite II or a II+L):
    both interfaces with their addresses; a tester's help if needed.
22. **gufetch** in gush: the logo and the lines on the U64 (machine
    "Ultimate 64-II", the speed of your turbo step, your images on a-d,
    the theme you chose, the address); `gufetch -s > /b/x.txt` and `cat`.
23. **Names with "/"** (#26): Bruce's Photo Album MONTH/YEAR (or any
    file renamed to contain "/" in GEOS 2.0's deskTop): on the desktop
    copy it to another drive (clipboard and drag), open it (Photo
    Manager), rename and delete it, its info; in gush `cp`, `cat`,
    completion (`\/`); a copy onto the USB stick and back.
24. **Upgrade from Beta 2** (#23, #24): your own GEOULTRA folder (a
    backup first), Beta 2 hibernated, then only the .crt and .cfg
    replaced: "GeoUltra was updated", the old session noted, your
    settings, theme, favourites and mounts as before; SETTINGS.INI has
    `[geoultra] format=1`. `make test-upgrade-u64` ran the automated
    part.
25. **Settings in groups** (#42): each group (Look, System, Storage,
    Printing, Programs) opens with its tabs in the title bar; every tab
    shows its page; a change on the Desktop page after a visit to the
    Theme page lands in SETTINGS.INI (Save, then reopen); Compatibility:
    the bypass switched on shows the disclaimer; Language: German, then
    a fresh start, as in 13.
26. **Install mode** (#46): mount a copy of a D64 made from an
    uninstalled original (German GEOS 64 2.0 D1B), Settings > Programs
    > Compatibility > Install: on (the box, OK; SETTINGS.INI unchanged);
    German geoWrite says "geoWrite 2.1 installiert"; reboot fresh: the
    row says off; the installed geoWrite copied to a DNP starts there with
    the bypass off. Also: the reinstalled German apps DNP
    (GEOULTRA/test/geoultra-apps-de.dnp): geoWrite, geoPublish, geoCalc,
    geoFile, geoChart start.

**Beta 2 (0.9.1) hand tests, Friday 2026-12-04** (the user is at the
office on Thursday; cartridge from `/SD/idi8b/geoultra/`, turbo off for
the 1 MHz items; build v0.9.0-20261203-1848, still labelled Beta 1 until
the release; VICE regression b25 and the U64 colour PDF and /usb2 checks
passed):

1. Speed at 1 MHz (#12): clicks in the file list, opening folders, menus,
   dialogs, the file box; anything still slow, noted for the speed sweep.
2. Double click at 1 MHz (#7), geoPaint's scroll tool (#5), the pointer at
   the screen's edges on fast moves (#4), at 1 and 64 MHz: still fine.
3. File box drive letters with an empty list (#3): MegaPatch geoWrite or
   geoPublish on the apps DNP, a drive without its documents.
4. Menus everywhere (drawn from module 133 now): desktop, geoWrite,
   geoPaint, geoPublish; separators, frames, sub-menus.
5. Year 2000: geoPublish's "Created on" date, Calendar 1.0 and 1.2,
   geoLaser's and geoPubLaser's dates; `y2k=off` in [system] gives 19xx
   back; the files on disk unchanged.
6. Fonts and desk accessories from a parent folder: a program in a
   subfolder (Publishing/MegaPatch versio/) finds fonts one level up.
7. Colour in GU PDF: the juggler (`Graphics/Samples/BSW JUG COL`) with its
   backgrounds and no black band at the bottom (Bruce's report); a black
   and white geoPaint picture as before; a geoWrite page; GU PDF Letter;
   no `gupdf.tmp` left in GEOULTRA/print.
8. Printing on the Ultimate's printer (GU Epson FX-80, GU Commodore MPS)
   still as before (the drivers unchanged, the kernal's file engine not).
9. The Ultimate's devices (#14 changed their tables): the sidebar's
   Ultimate lines (usb0, sd) open their roots; drag a file onto one;
   gush's `usb0:` and `sd:`; the home folder found at the start as
   before. (A stick on USB2 itself: the reporter tests, the user's
   USB2 port powers a Blingboard64.)

To do (updated 2026-11-13 evening), on the U64 with the cartridge from
`/SD/idi8b/geoultra/` (drive C is the apps DNP, 8 MB). The whole list
was gone through by hand on 2026-11-13 (see "Hand tests 2026-11-13"
below); left to redo after the fixes:

- Settings' lines kept in SETTINGS.INI (the INI bug, "Requests" below):
  then again: delete "at once" (7.4), copy "newer" with dated documents
  (7.3), the pointer kept after a reboot (10.4), the turbo step and
  hibernation kept, two panes kept after a program (7.5).
- The Time page after its fixes: the zone and summer time changing the
  clock at once, "now" with feedback and the date line redrawn, the
  hour lost after a reboot with a time set by hand (8.4).
- After the next build: the frame round the swatch rows, the readable
  error texts (a drop on a full drive), up to 10 themes, delete on the
  Theme page.
- New on 2026-11-14 (cartridge deployed; automatic tests passed in
  VICE and on the U64), to try by hand:
  - Settings drawn in the theme in use (title bar, side list mark,
    colours) with a few themes; "use" on the Theme page repaints it.
  - Theme page: delete a theme (asks first; the theme in use and the
    last one refused); a copy deleted before Save.
  - Sorting: the arrow at the path line's right end, Size and Date
    headings in the detailed view (click, again, a third time), the
    arrow among the letters with two panes; sort= in SETTINGS.INI.
  - Disk images on the Ultimate: a double click goes into one like a
    folder (a D64 and a D81; a small DNP), copy files in and out
    (check the image afterwards, e.g. by mounting it), delete or
    rename inside, ".." out; a mounted image ("It is mounted: open its
    drive."); a program inside ("Mount the disk image to open it.");
    with drive D in use too (no empty letter: "It needs an empty drive
    A-D."); a large DNP beside the 8 MB drive C ("Not enough free REU
    for it."). Mounting from the context menu and toolbar still works.
  - The menus' keys right-aligned (geos, file, view menus).
  - Two panes: a selection in one pane hidden when the other is
    active, back when it is active again.
  - The boot splash's full version line (matches GeoUltra info).
  - Icon colours by type: on the Theme page's "icons by type" part give
    a few types a colour (none, off), Save, use the theme: the icon view
    coloured by type; Settings' Desktop page "Icon colours: off" turns
    them off for every theme.
  - The print spooler: print a geoWrite page to the Ultimate's virtual
    printer (or a real printer on the serial bus): geoWrite is done at
    once, the page comes out while you go on. The menu bar shows
    "printing 1/1"; a click on it (or geos > print queue) opens the
    queue: pause, resume, cancel a job (the page ends at once).
  - The shared clipboard: copy text in geoWrite on drive C, quit; geoWrite
    on drive A (or in another task): paste gives the text. The same with
    geoPaint's photo scrap.
  - Task switching: C= + RUN/STOP in the desktop and in an application
    (geoWrite): the popup; new task, switch back and forth, close task;
    RUN/STOP closes the popup without a change. With Settings' REU page
    at 4 MB legacy, "new task" does nothing (no room).
  - Settings' Drives page: choose an image for an empty drive in the
    browser, long names off and on, none (unmount), a new image, a
    DNP's resize; the REU page's grid with your drives.

Done 2026-11-11: the right mouse button on the U64 ("Verified on
hardware").

Done 2026-10-30: the DirMaster reference DNP, the hibernation power cycle
(with and without C=), and the GEOULTRA/test and BACKUP folders (both kept).

To try by hand after gush step 3 (2026-11-06; the automatic tests ran in
VICE and on the U64, docs/design/GUSH.md "Step 3"): completion with `<-` while
typing; `wget http://...` and `ifconfig`; an external command: copy
`build/cmds/wc.cvt` into `GEOULTRA/bin` on the stick, then `wc FILE` or
`ls | wc` from any folder; the history across a `reboot` (cursor up); RUN/STOP held during
`while true; do echo x; done` (it should stop the loop).
Ideas welcome for which commands should become external ones, and
whether `/e` (drive E) should be reachable by path next (then modules
could live on the system drive).

Hand tests 2026-11-13 (the user at the U64, one at a time): the right
button, the menus and keys, the toolbar's buttons, sorting, the icon
view, the look and two panes pass. Found and fixed the same day: geos >
gush and settings did nothing (RunSys's name lost in r0), the delete
question named another file (now the entry or "N entries"), a drag never
started at turbo speed (the wait counted in rounds, now by the clock;
an unselected entry can be dragged at once), the desktop ignored the
folder chosen in GU Folder with two panes, the Settings boxes not in
columns, the theme dialogs over coloured cells, geoWrite 2.1 and geoPaint
patched for MegaPatch 3 hung at Open (DBGETFILES with MegaPatch's flag
bits, now taken as the plain list), the root merge searching again
inside itself, GU Folder falling off full geos menus (drive E's desk
accessories now first, with a place kept for them). New in Open
dialogs: a double click opens (a folder entered, a file opened).

Later the same day (the user, tests 2-12 of the list): drag and drop
(all six steps), its extras (a drop on drive B said "error $03": the
1541 image had 27 blocks free, correct but to be worded), Settings'
start, Desktop page, Cancel, the palette, the theme editor ("Mine"),
sorting, copy "skip", the System page (turbo, slow list, hibernation),
the pointer designs, two panes kept after a reboot, CVT to usb0 and
back pass. Fixed the same day: GU Folder, programs and documents not
starting with two panes (PanesKeep changed r6, r2, r3), Settings'
dialogs over coloured cells, the palette after Cancel (the desktop puts
the Ultimate's own back when its theme has none). Dropped by the user:
the choice of GEOS 2.0's deskTop and the Classic style. Failed: see the
list above (the INI bug, the Time page).

Hand tests 2026-11-14 (the user, build 060f600): a disk image dropped
on drive C refused ("Disk images stay on the Ultimate"), the places'
list under a pane's path text, the U button's roots, the frame round the
Theme page's swatch rows and Copy with a full list: all pass. The
earlier retests of 2026-11-13 evening (Settings' lines kept, the Time
page, MegaPatch's drive letters, the pane letters) pass as well.

Requests from the same session, to do:
- Done 2026-11-13: the GeoUltra info box: the version as
  vMAJOR.MINOR.PATCH-YYYYMMDD-HHMM (as UBoot64-v2; the numbers in the
  Makefile, the kernal's info block holds them, $C0E2 and $C0F5-$C0FA),
  no credits (the user: they belong in the README), "splash" shows
  drive E's splash file; tests/desktop/d16.py.
- Done 2026-11-13: gush's close button, an "x" at the right end of its
  status line (tests/gush/g22.py).
- Changed 2026-11-13 after the user's test (kernal module 87,
  drvlist.s; tests/drives/filedialog.py, mpdialog.py): the letters only
  in boxes that ask for MegaPatch 3's drive button (DBSETDRVICON, bit 6),
  and a click ends the dialog with MegaPatch's answer $88-$8B (the
  drive's number with bit 7; its -_G3_NewDlgBox read as behaviour
  reference): the application switches its own document drive. GEOS
  2.0's applications keep a document drive of their own and set it
  again after the box (geoWrite 2.1's openDocument), so a switch made
  inside the box was lost (error 1:05 opening a file from A). Originally
  (superseded): File boxes (DBGETFILES), decided by the user 2026-11-13: drive letters
  A B C D in every file box (not only for MegaPatch's DBSETDRVICON flag),
  four small buttons in the bottom strip left of the scroll arrows, only
  drives with an image, the current one inverted; a click switches the
  drive and builds the list anew (as entering a folder); the
  application gets the chosen name back on the current drive, as under
  MegaPatch. A new kernal overlay module (the resident areas are full).
  Built after the info box and gush's close button.
- Done 2026-11-14 (desktop.s Shortcuts: a GOTOX in each item, its x
  set at Start from the key's measured width; the desktop's own menus
  only, the user's choice): The menus: keyboard shortcuts right-aligned
  (by measured width).
- Done 2026-11-14 (docs/design/DESKTOP.md; the user chose the headings on the
  path line, a third click back to names; tests/desktop/d18.py):
  Sorting (the user, 2026-11-13): a reverse order (folders still first;
  sort= gets a "-" form, e.g. sort=-date), a small icon at the right of
  the path line that turns it round, and in the detailed view a click
  on a column's heading (name, size, date) sorts by it (a second click
  reverses).
- Done 2026-11-13: Settings' [desktop] lines lost (delete=, copy=,
  panes= ...; "delete at once" still asked). Cause: the desktop kept
  [desktop] as a list of four lines of its own (LIST_MAX), read no more
  and wrote only those four back at its next save. Now it reads and
  writes its keys with the shared ini.inc (inifile.s DeskText, KeyVal,
  SetLine: the file read anew, one key changed, written back); ini.inc's
  variables can live in the includer's overlay (INI_OV4). Measured on
  the U64 before and after (tests/desktop/d16u64.py). The empty
  [system] in the user's file: most likely the defaults chosen again in
  Settings (a default takes its key out); the pointer after a reboot
  (10.4) to retest (a plain reboot resumes the hibernated session,
  which may predate the change).
- Done 2026-11-14 (tests/desktop/d21.py, VICE): copy=newer with dated
  GEOS documents: tested only with plain files (no date) so far; a test
  with two dated documents (an older one left out, a newer one
  replacing).
- Disk images on the Ultimate's file system (decided by the user
  2026-11-13): (1) going into an image (D64, D71, D81, DNP) like a
  folder: the file engine loads it into free REU and serves it through
  a borrowed drive slot, as drive E (path /usb0/x/disk.d81/...), changes
  written back to the image when it is left; not for a mounted image;
  a large DNP only when the REU has room. (2) A double click on an image
  goes into it; mounting stays in the context menu, the toolbar and the
  mount dialog (until (1) exists a double click keeps mounting). (3)
  Disk image files (.d64 .d71 .d81 .dnp .g64) are not copied or moved
  onto GEOS drives A-D ("Disk images stay on the Ultimate's file
  system"); between Ultimate folders they may (not while mounted).
  Order: (3) now; (1) and (2) after the video's items. (1) and (2)
  done 2026-11-14 (engineimg.s, modules 88-90; open.s; FILE_ENGINE.md
  "Paths"; U64 tests tests/engine/imgu64.py, tests/desktop/d19u64.py). (3) done
  2026-11-13: tree.s ImageToGeos, before every single-file copy or move
  (paste, drag and drop, copy and move to the other pane), the message
  "Disk images stay on the Ultimate" (errors.s, ERR_IMAGE $60). The
  desktop core is full after it (0 bytes): room first for the next.
- Done 2026-11-14 (src/settings/chrome.s; VICE test-settings, the
  U64 with GeoUltra, Night, Flat and Mono: stripes, line and solid
  title bars, invert, bar and frame selections; the Theme page's
  overlay 1.1 KB free after the parser moved to the core):
  GeoUltra Settings in the desktop's theme (the user, 2026-11-13): its
  colours from the theme in use (desk, menu bar, frame lines, the side
  list's selection), and more chrome: frame lines round the whole
  window and between its parts, and a title bar with a stripe pattern
  (as GEOS windows have) carrying "GeoUltra Settings". The Theme page's
  "use" then repaints Settings itself in the theme at once (the user's
  test 2026-11-13: "use" changing nothing on the screen felt wrong).
- Done 2026-11-13 (the letters, U and the places' list under the path
  text; listin.s MenuRun, tests/desktop/d17.py): Two panes, a drive per pane (decided by the user 2026-11-13; the
  Ultimate's roots by a "U" button after E, the user the same day: a
  list under it of the roots that are there, sd, usb0, usb1, usb2): drive
  letters A B C D E at the right end of each pane's path line (only
  drives with an image; the pane's own drive inverted), a click
  switches that pane's drive; a click on the path text opens a list
  under it with what the sidebar holds (drives, the Ultimate's roots,
  favourites). The path text loses that room (cut from the left
  sooner). The desktop core has little room: list and letters in an
  overlay.
- Two panes: the inactive pane's selection hidden (kept, shown again
  when it is active; done 2026-11-14: list.s IsSelected answers none
  while panes.s draws the inactive pane, tests/desktop/d20.py); the new-folder report (left pane read, both path
  lines inverted) not reproduced in VICE yet: which way it was made.
- Done 2026-11-13: the Time page's NTP server from a list
  (time.google.com, time.windows.com, pool.ntp.org, as UBoot-v2) or
  custom (tests/settings/s3b.py).
- Done 2026-11-13 (the Time page, the user's test): a zone step shifts
  GEOS's clock by 15 minutes at once, summer time switched on or off by
  an hour when the date is in the EU's summer time (over midnight into
  the next day or the one before; the user chose the shift over asking
  the server); "now" stays inverted while it asks, the date line drawn
  again after, a failure said. The hour lost after a reboot
  (measured on the U64, 2026-11-13): the Ultimate's SET_TIME stores an
  hour less than given (firmware 3.15a, zones Western Europe and UK),
  while its GET_TIME gives the clock as the firmware's SNTP keeps it, in
  local time. Decided by the user: GeoUltra no longer writes the
  Ultimate's clock (FE_SETTIME, NTP, gush's date set only GEOS's and the
  CIA's) and takes its time as local time at a cold start. A time
  changed in GeoUltra (set..., zone, summer time) persists as `[time]
  adjust=` (minutes from the Ultimate's clock), added by the desktop
  after every cold start; "now" (a server) takes it out (the user's
  choice; tests s3b.py, s3cu64.py).
- Done 2026-11-13: up to 10 themes (the desktop's menu and Settings;
  the user), Copy with a full list says "Room for 10 themes. Delete one
  first." Done 2026-11-14: delete on the Theme page (a "delete" button
  left of the preview: asked first, "Delete the theme <name>? Its file
  goes at once."; the theme in use stays, "This theme is in use. Use
  another one first."; the last one stays; the one before shown after);
  room from the parser's move to the core, no second overlay needed
  (overlay 5: 831 bytes free). Test tests/settings/s46u64.py (its own
  Ztest theme; the user's files only read).
- Done 2026-11-13: the desktop's error dialog in words for the common
  errors (not enough room, directory full, cannot be written to, a file
  of that name, folder not empty, not found), the number for the rest.
- Done 2026-11-13: `make deploy` uploads only the cartridge; the apps
  DNP (drive C in the test folder) goes up with `make deploy-apps`.
- Closing an application on a large image (the 8 MB apps DNP) takes
  seconds: the whole image is written back. A message while it runs
  ("Writing drive C back"), and only the changed tracks: the Command
  Interface seeks in an open file (`DOS_CMD_FILE_SEEK`) and saves an REU
  range into it (`DOS_CMD_SAVE_REU` with address and length); to test
  on the U64: an open for writing that does not truncate the image.
- Done 2026-11-14: tests/gush/gu64.py edited a mounted image outside
  GeoUltra (FTP and c1541), which damaged GU Folder on the test D81 (the
  REU copy written back over it): gush and GU Folder now go onto drive A
  through FE_COPY (their CVTs in a scratch folder); the test also sets
  aside the user's HIBERNAT.BIN and gush_history (its reboot resumed
  or used them) and puts them back, boots build/geoultra64.crt by
  default, and takes the expected mount list and MOUNTS.INI line from
  the file itself (it had A and B only); 52 of 52 pass on the U64.

**Flaky conformance cases (2026-12-05):** GetString's cases fail now and
then in the full conformance run (b35: "ignores shortcuts", the GEOS 2.0
side's result never written; b36: "prompt after typing", one character
more on our side) and pass alone each time. Suspected: the harness's
key timing in warp (a key repeat). To look into before the next release.


**Hand tests of 2026-12-25 (the user):**

- On the U64, build of the main branch: the start, the four pointers,
  pointers of one's own from the Companion, fast typing in geoWrite, the
  order arrow, the hourglass with two panes, the date and time format,
  gush's copy count, BlackJack's ALTER, geoDex 2.1 and LogiTron: good.
  Pointer colours are not shown in Settings' choices: accepted. Cancel in
  Settings kept the new pointer: fixed (e257c81). `ls -l | lp` gave no
  sign of life while it printed: a line counter is being added. Open:
  `lp` with a text file, GeoDOS (in "Hilfsmittel/GeoDOS" of the German
  applications disk, drive and version to be noted).
- On the C128 with an Ultimate II+ (firmware 3.14d): switching between
  tasks works; Hibernate now with two and three tasks comes back after
  the reset button and after a power cycle (from build 8a795df; before
  it, a power cycle once hung at the start: most likely a session file
  cut short by switching off while the stick was written). geoWrite 128,
  geoCalc 128, geoFile 128, geoPaint 128 and geoSpell 128 start, and the
  German geoWrite, geoPaint, geoSpell, geoMerge and geoLaser; geoWrite's
  Drive button goes through all mounted drives. geoPaint 128 had no drive
  letters: fixed (module 181). German geoChart and geoPublish asked for
  another serial: a new private test disk, to be repeated.
- Open: two single hangs on that C128, not repeated after a power cycle:
  leaving geoFile 128 (the build before 8a795df) and geoSpell 128's double
  click (8a795df). Not reproduced in x128.

**Hand tests of 2026-12-25, part D (the user, C128 with an Ultimate II+, 3.14d):**

- Good: the desktop and Settings after switching between 40 and 80 columns,
  the text on the 80-column output, hibernate now, reboot and reboot fresh from
  the task list, the drive letters of the English and German geoPaint 128,
  Cancel for the pointer, German geoChart and geoPublish in 40 columns,
  Settings' pages, gush's scrolling, the pointer, opening documents, the
  hourglass, ENTER and ESC, CAPS LOCK, BASIC and back, geoPaint 64 (asks for 40
  columns), GeoLudo, the desk accessories.
- A PDF of four pages from geoWrite 128 right, but about 5 minutes a page
  (#130). "make PostScript" only drew the desktop again (#131). The top menu's
  colours after its submenu closed (#132).
- By design: F1-F8 in gush do nothing without an alias; the desktop is drawn
  anew after a desk accessory, which runs in GEOS's own colours.
- Open: a PRG for a C128 and one for a C64 from the desktop (test disk made:
  geoultra-prg128.d81, good in x128).

**Hand tests of 2026-12-26, the mouse wheel (the user, U64-II, firmware 3.16; #69):**

- All good with a MouSTer (3.23.5313) in port 1 and a USB mouse in "Mouse +
  Wheel" mode: the desktop's list, icon view and two panes, geoWrite's file
  box, Settings' Drives and Serials, turned fast, the selection, the buttons,
  typing after it, the switch off, after a new start and on again.
- The USB mouse moves as many rows a click as the Ultimate's "Mouse Wheel
  Sensitivity" (4 there): in the manual.

**Hand tests of 2026-12-26, part E (the user, C128 with an Ultimate II+, 3.14d, PHI2 edge recovery on; build 26 Dec 13:42):**

- Good: the brochure printed from geoWrite 128 to PDF (four pages in about
  5 1/2 minutes; 18 the night before, #130), "make PostScript" in 80 and 40
  columns, the GeoUltra submenu's colours, the task list, the start picture
  from the Info box, the sidebar, reboot from gush, geoultra-prg128.d81's
  "c128 test" and "c64 test" in BASIC 7.0 and the reset back (the sheet said C64 mode for
  the second: the sheet's mistake), hibernation over three power cycles, the
  mouse wheel (MouSTer) in the desktop, the file box and Settings in 80
  and 40 columns, pointer, buttons and typing.
- Found: the Info box's picture button half as wide as OK in 80 columns, and
  so all the desktop's own picture buttons and GU Folder's; the wheel in the icon view
  drew the title and header again, in Settings the whole page: fixed the same
  day. The Companion did not look in GEOULTRA128 (#138): fixed, confirmed.
- GeoLudo: after Cancel in its Load box the board's colours do not come back
  while a player chooses a pawn: GeoLudo's own (`!monochromeflag & gameflag`
  with gameflag 2 is 0; menus.c).
- Not done: a picture from drive C in geoPublish (E12), geoFile 128 and
  geoSpell 128 started and left three times (E13).

**Hand tests of 2026-12-27 (the user, U64-II; W1-W12):**

- All good: the wheel in geoWrite 2 (text up and down, the pointer stays, the
  page's top and end, nothing under an open menu), gush scrolling back with
  the wheel and C= + cursor keys, `exit` after GU Folder (#143), Settings'
  Theme page, the Companion's PDF from a disk image.
- Typing after the wheel in geoWrite does something only while the cursor is
  still on the screen (W4).
- Asked: PostScript as a choice in the Companion's "From a disk image" (W12).

**Hand tests of 2026-12-27, C128 (the user, Ultimate II+, 3.14d, PHI2 edge recovery on; F1-F9, G1-G4, E12, E13):**

- Good: the start picture until the desktop comes in 80 and 40 columns, the
  sidebar's lines, the "splash" button, the icon view's scrolling, Settings'
  drop-down lists, gush scrolling back and forward with C= + cursor keys (only
  the header is seen drawn), geoFile 128 and geoSpell 128 started and left three
  times without a hang.
- Found, fixed the same day: the first start messages in 80 columns in the
  40-column font (F1); the buttons of Settings' Drives page dead after the wheel
  had been used (F6, a left-over wheel code in keyData); GU Folder refused in 80
  columns (G4); geoPublish's "Create" crashed (E12: it adds 14 to
  OpenRecordFile's address in the jump table, info.s OpenGate). All
  confirmed on the C128 in the retest below.
- Seen: the information panel in 80 columns without having been chosen
  (`view=list`, also 40 columns' plain list), and empty on "../". Since the same
  day it is `view=panel` of its own, and on "../" it shows the folder.
- Not done: clicks in the Serials page (F7, no serials there); a picture from
  drive C in geoPublish (E12, no document to open).

**Retest of 2026-12-27 (the user, C128 with Ultimate II+ and U64-II, main 3992e69; R1-R9):**

- Good on the C128: all start messages in the wide font, German (R1), Settings'
  Drives buttons after the wheel (R2), GU Folder from gush in 80 columns and
  `exit` (R3), geoPublish's "Create" gives an empty page (R4), "../" in the
  information panel (R7), the German words on Settings' Desktop page (R8). On the
  U64: Settings' Drives buttons after the wheel (R9).
- R6: from 40 back to 80 columns the information panel is there again, with its
  data, because it was chosen before: right, and to stay so (the user).
- R5 not a fault: geoPublish places a picture from the photo scrap only, and
  Photo Manager has no drive choice, so there is no Drive button in that step.
  The sheet asked for something that does not exist. geoPublish's own file box
  with drive C is not tried by hand on the C128.

**Beta 7 fixes, 2026-12-28 (the user, C128 with Ultimate II+, main 517528e; S1-S8):**

- All good: Save in Settings by mouse in 80 columns (#150), Drives' scroll bar
  (#149), the complete restart in 80 and in 40 columns against the 40/80 DISPLAY
  key (#151), the question from the task list open for 40 seconds (#153),
  geoBASIC (#146, #147), usb1 opened after going from 80 to 40 columns (no
  "System error near $AD60", #155).
  Replayed in VICE on 2026-12-31 (40 columns; geoChess, to 80, quit; 40; geoPaint 128 in 40 and in 80, quit;
  40; `usb0`, twice; geoPaint for geoWrite 128, whose serial number was not at hand): it opens, and the
  resident memory differs from before only in variables. A byte lost in a REU copy, as measured on a C128 with
  an Ultimate II+L and a test firmware, would explain it; not shown.
- Asked for: a shortcut key between 40 and 80 columns (C=8, the same day).
- The C128 ran the Ultimate firmware's test build 24d66478 (GideonZ/1541ultimate
  #1272). Before this, GeoUltra128 of Beta 6 on that firmware: the Ultimate's
  menu readable, three starts after power-off, 40/80 five times, geoWrite 128,
  two tasks and hibernation: all good.

**Beta 7 fixes, second part, 2026-12-28 (the user, main 8ecbcce; U64-II with firmware 3.16, C128 with Ultimate II+ and the test build 24d66478, PHI2 edge recovery on; A1-A5, B1-B6):**

- All good on the U64: ScreenPhoto (#156), Photo Manager's drive letters with an
  album opened from another drive, the drive from before back after "quit", and
  Text Manager's letters.
- ScreenPhoto has no choice of a part of the screen, as the sheet said: it takes
  the whole screen (320 x 200) at once, into the clipboard.
- All good on the C128: C=8 between 40 and 80 columns, the 80-column desktop after
  MahJong VDC (#157), Samp Appl2, a program made with geoBASIC, from 40 and from
  80 columns (#158), Photo Manager and Text Manager.
- Not in this round: the same on firmware 3.14d, the recommended one for the C128;
  a short round with it before the release of Beta 7.

**Beta 7, 2026-12-29 (the user, main bc0f915; U64-II with firmware 3.16, C128 with Ultimate II+ and firmware 3.14d, the recommended one; the Companion on Windows, main 420c625; A1-A8, B1-B10, C0-C12):**

- All good on the U64: the stick and the SD card in the sidebar and in gush, a file
  copied between them (#14). No USB hub or card reader to test with (A6-A8).
- All good on the C128, C1-C12: the start picture in colour, the sidebar, the desktop
  after VDC Solitaire, VDC Tet (#161) and MahJong VDC (#157), geoChopsticks (#158),
  geoWrite, 40 and 80 columns, hibernation, four starts after power-off. The
  80-column picture is at the height of BASIC's (#159).
- The Companion's tab "Disk images": opening, large icons, dragging, a Word document
  into an image, rename, delete, undo and the order are good. A double click did
  nothing: the first click chose the file, and the press on a chosen file (kept for
  a drag) ended before the list's own double click. The test had called the command
  itself; it now clicks twice. With it "Save as..." could not be reached (B3, B4).
- Asked for and added the same day: a menu for the right mouse button, sorting by a
  click on the column titles, a picture beside the pointer while dragging, "Save
  as..." in the tab itself.
- Second round, the same night, with the Companion of 4781ae1: B3, B4 and B9 good (the
  double click, a PDF, a changed image copied to the Ultimate). B10: mounted in
  GeoUltra the move was there, but the other files stood in another order than in the
  Companion. Checked in the images the user kept: one file moved, the others in their
  old order, no faults, no file changed. The desktop sorts its list (by name, unless
  chosen otherwise), which explains the difference; with the "=" order it should show
  the disk's own. The Word document from B6 opened in geoWrite.
- The sheet's `dir` in gush does not exist; it is `ls`.

### GUlliver on the C128 (2026-12-31)

The flat C128 with the Ultimate II+ (firmware 3.14d), Dutch language pack, German keyboard setting;
gulliver10.d81. Good: everything on the sheet (19 points, 80 and 40 columns) but 13 and 18. The
start page takes about 5 s in 80 columns and 9 s in 40. C= with a click works as the right button.
- 13: no save box, the page went to the default drive under its own name. **The disk was at fault:**
  gulliver10.d81 had a test program ("AAA") where GU Place Box belongs, and without the box GUlliver
  saves in the proposed place. `tools/dev/gulliverdisk.py` makes the disk now and reads it back.
- 13: a German geoWrite asked to convert the document, then opened it: documents are V2.1 now.
- 18: a telnet address could not be typed: `:` and `/` on the German keyboard; the keyboard is the
  English one in GUlliver and GUru now.
- 9 and 14: closing a menu drew the whole page anew: what was under it is put back now.
- Beside the sheet: brackets came out as accented letters (the pack's font; own page font now), and
  menus left dots under the menu bar (the address line is cleared from one line higher now).
The fixes are in gulliver15.d81 (14 had menus in the wrong colours: not to be used).

### GUlliver on the Ultimate 64 (2026-12-31, by the AI, over the network)

gulliver15.d81 with the Dutch language pack, screens taken from the video stream; the user's settings,
drives and hibernation file put back afterwards. Good: the start page; each menu opened and closed,
nothing left behind; the right button's menu on a page; 68k.news through the Companion; saved with the
place box; that document opened in geoWrite 2.1 (in VICE), and a letter typed. GUru started and left.
gulliver16.d81 after it: GUru called two public boards in ANSI, 80 columns on the 40-column screen: their
pictures, texts and a menu came out well; the menu bar over it; then our own board in PETSCII, right again.
Wrong: GUru's own line "The board has hung up" in the PC's characters (corrected).

### GeoUltra128, GUlliver and GUru on the C128 (sheet 7, 2027-01-01, by the user)

Build b5901ec. Good: "Programs" (also with four drives mounted, from the menu, over hibernation and a change of task), the
folding sidebar, GUlliver and GUru in 40 and 80 columns, the address books, the start page's links, C= I with the joystick,
CTRL as the pointer, a document made in a folder of another drive; all nine language packs load (not checked by speakers but
the Dutch one). No board with files known: XMODEM and Punter (36, 37) open; the NEOS mouse (44) later.

Remarks:
- 15: saving a page offers drives only, no USB or SD (on purpose: a geoWrite document); the save box's cursor is an underline,
  expected is the upright one that blinks.
- 20: how to type ESC on a C64: the left arrow key (now in the manual).
- 26: looking back has no colours (on purpose so far).
- 27: a web address was not recognised under the right button (only words that begin with http://, https://, gopher:// or
  www.; which one it was is asked).
- 33: an address book cannot be removed in GUlliver or GUru.
- 34: the start page's links go up, not down.
- 43: geoWrite's box for the name: the folder button touched D, the name stood right above the letters (both corrected).
- The pointer stood still once in Settings, with a USB mouse through a MouSTer; CTRL with the cursor keys moved it, and
  plugging the mouse in again helped. Not explained.
27 was an address without "http://". Built the same day: the cursor (15), such addresses (27), removing a book (33), down (34);
the colours when looking back (26) are on the roadmap. The Ultimate 64's part is still to do.

**Start check of 0.9.7 Release Candidate 1 (2027-01-01, the user; build ac09ebe): all OK.** U64: GeoUltra info
says 0.9.7 and "RC 1"; ".." after Programs and a recent document. C128 with the II+, 40 and 80 columns: the start
with "updated from 0.9.6 to 0.9.7", GeoUltra info, GUru from Programs and back to the desktop.
