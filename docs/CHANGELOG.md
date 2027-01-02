# GeoUltra changelog

The changes in each release, newest first. Each release's notes on
[GitHub Releases](https://github.com/xahmol/geoultra/releases) give more
detail, the upgrade steps and the known problems. What is planned is in
[ROADMAP.md](ROADMAP.md).

## 1.0 (not released yet)

- gush: `ls -l` on a stick no longer shows the last name of an earlier `ls` of a drive, in brackets, behind every file.

## 0.9.7 Release Candidate 1 (2027-01-01)

- New, in a disk image of their own (`NETWORK.DNP`): **GUlliver**, a browser for the web and Gopher, and **GUru**, a
  terminal for bulletin boards (telnet; PETSCII and ANSI, 40 and 80 columns; files with XMODEM and
  Punter; an address book with 30 boards to begin with, groups as folders, several address books;
  a start page you can change; the text that has gone by, pasting, a right-button menu). For GeoUltra and GeoUltra128, in English. Pictures and pages over https come through the
  Companion.
- GeoUltra Companion is version 0.9.0 (it was 0.1), and becomes 1.0 together with GeoUltra.
- Companion: the window no longer stands still for a while on some Macs when **Web pages for GUlliver** is switched on.
- GeoUltra Companion: **Web pages for GUlliver** gets pages over https and pictures for it, and **Web search...** chooses the search
  service it asks.
- **Programs** in the sidebar and the *go* menu: programs made for GeoUltra are disk images in `GEOULTRA/apps`, started
  from there without mounting them, also with all four drives in use; the folder is the top there, without ".."
  ([manual](manuals/GULLIVER_GURU_MANUAL.md#installing); for developers:
  [the preferred way](reference/DEVELOPER_GUIDE.md#a-program-made-for-geoultra-the-preferred-way)).
- The sidebar's sections (drives, Ultimate, favourites, recent) fold and unfold with a click on their heading, and
  stay that way.
- With drives A to D all in use, a click on drive E opens it (it did nothing), and the desktop and gush can
  look into a disk image on the Ultimate (they said that no drive was free).
- 80 columns: the type column has short names that fit ("machine code" instead of "machine code pr").
- The theme Wheels has its headings, title bars and status line in blue on cyan instead of dark grey, easier to read.
  A `Wheels` theme file already on your stick keeps its colours.
- The desktop's boxes no longer have a small block in the menu's colour at the lower left of their shadow.
- Companion: the line at the bottom no longer shows a message about another Ultimate than the one chosen.
- A new document on another drive or in a folder: the box for its name in geoWrite, geoPaint and the
  other programs GeoUltra knows, also geoWrite as changed for MegaPatch 3, has the drive letters and a button "folder"
  ([#70](https://github.com/xahmol/geoultra/issues/70)).
- **C=I in the desktop now chooses the input driver**, as in GEOS 2.0: 1351 mouse, joystick, NEOS mouse, or a
  driver file in `GEOULTRA/drivers` ([DRIVERS.md](design/DRIVERS.md)). A file's info moved from C=I to **C=D** (details).
- Without a mouse: CTRL + cursor keys move the pointer, CTRL + RETURN clicks.
- For an Ultimate II+ or II+L there is a settings file of its own (`ultimate2/geoultra64.cfg`), which
  also switches on "PHI2 edge recovery"; not tried on a C64 yet.
- GeoUltra128's start: the message about REU copies that skip bytes says to change "PHI2 edge recovery", on or
  off: an Ultimate II+ needed it on, an Ultimate II+L may need it off
  ([manual](manuals/GEOULTRA128_MANUAL.md#installing)).
- New on the system drive, for programs to use: GU Place Box, a box that asks for a drive or the
  Ultimate's storage, a folder and a name ([PLACEBOX.md](design/PLACEBOX.md)). GUlliver and GUru save with it.
- GeoUltra info has a button "system": the system at a glance on one screen
  (machine, speed, memory, network interfaces, drives, tasks, printing, theme,
  time server), what `gufetch` and `ifconfig` show in gush; in English and
  German, on GeoUltra and GeoUltra128
  ([#162](https://github.com/xahmol/geoultra/issues/162)).
- After a desk accessory that ends by going to the desktop, its drive letters no longer stay in other file boxes.
- For developers: the list of GeoUltra's own calls that will stay as they are from 1.0
  on, as a proposal to comment on
  ([technical reference](reference/TECHNICAL_REFERENCE.md#what-will-be-fixed-at-10-proposal));
  `FE_VERSION` also tells what is there; the two C128 calls of the extension table can
  be called on the C64 too, where they do nothing. And the design for extra drivers
  ([DRIVERS.md](design/DRIVERS.md)).
- GeoUltra128: programs that call the C128's KERNAL themselves after
  InitForIO, as on GEOS 128, find it at its usual addresses (`$FF90`-`$FFE9`).
  GeoDOS 64 V2.991 stopped at its start for want of it
  ([#160](https://github.com/xahmol/geoultra/issues/160)).
- A name typed in a box and ended with a click on OK, not with RETURN: letters taken
  back at its end came back
  ([#170](https://github.com/xahmol/geoultra/issues/170)).
- A scrap that a program saves with the header at `fileHeader`, as GEOS 2.0 allows,
  is found again by other programs.
- A program that cannot be loaded: the desktop shows the error with the
  program's name. Until now it was only drawn again
  ([#160](https://github.com/xahmol/geoultra/issues/160)).
- The cartridge files are smaller, so they load sooner: 521 KB instead of 786 KB
  for the C64, 800 KB instead of 961 KB for the C128. Empty stretches of the
  system are not in the file any more; the start fills them in.
- The sidebar has room for all devices: with three sticks, four devices
  behind a hub and an SD card, the last one was missing.
- `gufetch` on a C128: 2 MHz in 80 columns (it always said 1 MHz).
- GeoUltra Companion: a disk's name with shifted capitals is shown as it is,
  not with question marks.
- GeoUltra Companion: Fetch also brings the pages printed with GU Epson FX-80 and
  GU MPS, which the Ultimate saves as PNG pictures
  ([#169](https://github.com/xahmol/geoultra/issues/169)).
- The sample brochure no longer names an old version.
- With several tasks: a program can no longer delete or rename, with GEOS's own
  calls, a VLIR file that another task has open. GeoUltra's desktop, gush and
  file engine already refused this ([#163](https://github.com/xahmol/geoultra/issues/163)).
- Print queue: a waiting job keeps its own printer driver, however often other
  programs load one ([#164](https://github.com/xahmol/geoultra/issues/164)); a text page that the driver refuses
  pauses the queue with the error and no longer disappears ([#165](https://github.com/xahmol/geoultra/issues/165)); text lines
  of 255 characters and more are printed whole ([#166](https://github.com/xahmol/geoultra/issues/166)).
- Language packs: GeoUltra in more languages from a file on the stick (folder `lang` in
  the GEOULTRA folder), chosen in Settings > System > Language: Danish, Dutch, Finnish,
  French, Italian, Norwegian (bokmål), Polish, Spanish and Swedish. The Companion has the same
  languages. The texts were made with AI; a native speaker checked the Dutch ones, the others are
  unreviewed drafts, and corrections are welcome. Other languages can be added on suggestion, for now only
  those in the Latin alphabet. GU Serif, GU Sans and GU Mono with the letters of Dutch,
  French, Swedish (also for Finnish), Spanish, Danish (also for Norwegian) and Italian, on a disk of their own,
  `geoultra-fonts.d81` in the download's folder `lang` ([#33](https://github.com/xahmol/geoultra/issues/33)).
- GU PDF prints text pages (geoWrite's draft and near letter quality) as real text that a
  PDF reader can search and copy, 80 letters by 66 lines ([#165](https://github.com/xahmol/geoultra/issues/165)).
- geoWrite's draft and near letter quality now go through the chosen GU printer driver. Before,
  geoWrite 2.x sent them past it to the Ultimate's own printer, with upper and lower case swapped,
  because our drivers called themselves version 1.0.
- Validate disk: only the first line of its report is bold; in German some of the bold lines were cut off.
- Settings > Programs > Serials: the line with the number in use says plainly that changes count from the next start (reported by Werner on forum64.de).
- GeoUltra128: Settings > System > Start > Columns, the screen the desktop comes up on after a
  start: as the C128's 40/80 key says (as before), always 40 or always 80 columns. The start picture is always on the 80-column screen; until the
  desktop comes the 40-column screen shows it too, with a line that says so, and 4 held gives 40 columns
  ([#167](https://github.com/xahmol/geoultra/issues/167), suggested by Werner on forum64.de).
- German texts: ten corrections, and the Start page's "GeoUltra-Ordner" is now "Ordner".
- CVT files made by other programs are recognised in more cases: when " V1.0" is missing in their signature, and, when a file is read (gush's `cat`), sequential ones marked "PRG".
- For developers: a description of the GEOS file structures (`docs/reference/FILE_FORMATS.md`), the calls that differ from GEOS 2.0 and the file box as programs see it (`docs/reference/DIFFERENCES.md`), writing a printer driver (`docs/reference/PRINTER_DRIVERS.md`), finding faults in a program of your own (`docs/reference/DEBUGGING.md`), five more complete example programs in assembler (`docs/examples/`), and the developer guide explains them. The first example, guinfo, did not return to the desktop with a click: repaired.

## 0.9.6 Beta 7 (2026-12-29)

- Every USB stick, card reader and SD card the Ultimate lists can be used,
  also behind a USB hub (`usb12`) or in a card reader (`usb0l1`), in paths,
  the desktop's sidebar and gush (`usb12:`). GeoUltra's own folder is
  looked for on up to seven USB devices and, last, the SD card, and can be chosen with `home=`
  ([#14](https://github.com/xahmol/geoultra/issues/14)).
- GeoUltra Companion: the tab Disk images shows and changes what is in GEOS
  disk images (D64, D71, D81 and DNP) without starting GEOS. Two sides, each
  a folder of the PC, an image or a folder of the Ultimate; copying,
  renaming, deleting, the order of the files, folders, new images and undo, with a backup of the
  image before the first change; a list or the files' GEOS icons; files
  dragged in from the PC; a menu on the right mouse button, sorting by column. It shows geoWrite and geoPaint documents, scraps,
  photo albums and fonts, and saves them as PDF, Word, Markdown, text or PNG;
  Word, Markdown and pictures can become GEOS documents.
- Photo Manager and Text Manager (2.1): drive letters in their file box, on both
  machines, so that an album on any mounted drive can be opened.
- GeoUltra Companion: a version of its own for Macs with Apple silicon, beside the
  Intel one (asked for and tried by CeeAytch).
- GeoUltra128: C=8 on the desktop switches between 40 and 80 columns, as the
  item in the geos menu does.
- GeoUltra128 on an NTSC C128: the 80-column picture stands 8 lines higher, where
  BASIC's is, and no longer too low as in GEOS 128 (reported by Bruce Thomas,
  [#159](https://github.com/xahmol/geoultra/issues/159)).
- GeoUltra 64: programs that ask for a screen line's address while the C64's
  ROM is switched in no longer crash: the desk accessory ScreenPhoto (reported
  by Fritigern on Discord;
  [#156](https://github.com/xahmol/geoultra/issues/156)).
- GeoUltra128: the 80-column desktop is no longer shifted after quitting
  MahJong VDC, which leaves a timing register of the VDC changed (reported by
  Bruce Thomas; [#157](https://github.com/xahmol/geoultra/issues/157)).
- GeoUltra128: the 80-column desktop no longer has a black background after
  VDC Solitaire and VDC Tet, which leave the VDC's picture reversed (reported
  by Bruce Thomas; [#161](https://github.com/xahmol/geoultra/issues/161)). All
  the VDC's registers are now set again when a program or the desktop starts,
  as GEOS 128 does.
- Programs made with geoBASIC run on GeoUltra128; they stopped with a system
  error. On both machines such a program no longer changes two bytes of the
  kernal when it quits. Tried with ten programs, nine of them from a disk by
  Bruce Thomas ([#158](https://github.com/xahmol/geoultra/issues/158)).
- GeoUltra128: geoBASIC works; it hung at its start. Programs that put a
  routine of their own in the kernal's jump table for a while (P/S-Editor,
  Silben, Album Timer) can do so on the C128 too
  ([#146](https://github.com/xahmol/geoultra/issues/146)).
- geoBASIC: the STOP key ends a running program, on the C64 as well
  ([#146](https://github.com/xahmol/geoultra/issues/146)).
- File boxes show the files a program chooses with a routine of its own
  (geoBASIC, P/S-Editor, Silben, Checksummer), on both machines
  ([#147](https://github.com/xahmol/geoultra/issues/147)).
- Settings > Drives: a mouse click on the scroll bar of the list of images
  scrolls it again; in Beta 6 it counted as a click on the row beside it, on
  both machines (reported by RBT-pa on GitHub and by Werner on forum64.de;
  [#149](https://github.com/xahmol/geoultra/issues/149)).
- GeoUltra128: Save in Settings reacts to the mouse in 80 columns, and so do
  programs' icons in the right fifth of that screen (reported by Werner on
  forum64.de; [#150](https://github.com/xahmol/geoultra/issues/150)).
- GeoUltra128: "reboot fresh" stays on the screen in use, 40 or 80 columns,
  whatever the 40/80 DISPLAY key says (reported by Werner on forum64.de;
  [#151](https://github.com/xahmol/geoultra/issues/151)).
- GeoUltra128 starts on NTSC machines; Beta 6 hung there just before the
  desktop (reported by Bruce Thomas, on a C128DCR;
  [#152](https://github.com/xahmol/geoultra/issues/152)). Confirmed
  by Bruce Thomas and CeeAytch, each on an NTSC C128DCR with an Ultimate
  II+L.
- GeoUltra128, 80 columns: a question from the task list ("GeoUltra is
  saved", "Close this task?") that stays open for half a minute no longer
  leaves its box on the screen
  ([#153](https://github.com/xahmol/geoultra/issues/153)).
- GeoUltra Companion, "From a disk image": geoWrite documents with smooth
  letters instead of GEOS's dots, when you choose so; lines and pages stay
  the same.
- GeoUltra Companion for Linux: "Open" shows a print in the PC's own viewer;
  the standalone program gave the viewer its own libraries, so that nothing
  opened on Kubuntu (reported by 64_Friti on Discord;
  [#154](https://github.com/xahmol/geoultra/issues/154)). On Linux and macOS
  the window no longer waits until the viewer is closed.

## 0.9.5 Beta 6 (2026-12-27)

- GeoUltra in German: the desktop, Settings, gush, GU PostScript, GU
  Folder, the kernal's boxes and all messages, chosen in Settings >
  System > Language; the manuals in German too. The texts are in one
  table a language, so more languages can follow
  ([#33](https://github.com/xahmol/geoultra/issues/33)).
- Settings > System > Language: how GeoUltra writes a date (12 Nov 1986,
  12.11.1986, 1986-11-12 or 11/12/1986) and a number (1.5 or 1,5), in
  either language, and the time with 24 or 12 hours, in the desktop's
  clock, Info and gush's status line. The desktop's own clock option is
  only on or off now; a 12-hour clock set before is taken over.
  Choosing a language sets these two and the programs'
  character set with it, and the time to 24 hours; after saving, Settings
  asks "Reboot fresh now?". The way dates, numbers and times are written
  changes at once when it is saved.
- The mouse wheel scrolls the desktop's list, the file boxes (also when an
  old program opens them) and the lists in Settings: the Ultimate 64's
  "Mouse + Wheel" mode, a MouSTer or a MicroMys in control port 1. Settings >
  Look > Pointer > Wheel switches it off
  ([#69](https://github.com/xahmol/geoultra/issues/69)).
- The mouse wheel scrolls the text in geoWrite 2 and geoWrite 128, a line a
  click; geoWrite itself is not changed
  ([#69](https://github.com/xahmol/geoultra/issues/69)).
- Settings on a machine without the Ultimate 64's turbo or palette (an
  Ultimate II+ or II+L, a C128) says "not available here" there; the
  speed step's buttons, which did nothing, are left out.
- gush scrolls back through earlier output, up to 380 lines, with the mouse
  wheel or C= and cursor up and down, in 40 and 80 columns
  ([#69](https://github.com/xahmol/geoultra/issues/69)).
- Companion: PDFs of the geoWrite documents and geoPaint pictures in a disk image
  on the PC, without starting GEOS (Prints > From a disk image).
- GeoUltra Companion, a program for the PC (first version; as a program of
  its own for Windows, macOS and Linux, or from the source with Python): upgrades GeoUltra over the network, the old version
  kept, and fetches your prints, GU PostScript's turned into PDFs. It has
  tabs for the Ultimates, the upgrade, the prints and the pointers (an editor
  for your own, with import of pictures and sprites); several prints can be
  chosen, and deleted from the Ultimate together.
- Pointers of your own: small text files in the folder `POINTERS`, chosen
  in Settings > Look > Pointer; `tools/mkpointer.py` makes one from a PNG.
  On GeoUltra128 the four pointers and your own have a version for 80
  columns, GEOS 128's 16 x 8 dots
  ([#43](https://github.com/xahmol/geoultra/issues/43)).
- GU Folder changed one byte of the program it was opened over; in gush the
  command `exit` was "not found" afterwards
  ([#143](https://github.com/xahmol/geoultra/issues/143)).
- Fast typing: a key pressed while the one before was still held was lost,
  or the first key came twice when the second was released. Every key
  counts now as it goes down, as in GEOS 2.0.
- The desktop's clock: a new minute draws the time only, not the date and
  the bar behind it again.
- The pointer stayed an hourglass after switching to two panes, until the
  next folder was read.
- The desktop's order arrow with one pane: the disk's own order showed the
  names as they were before, reversed, until the folder was read again
  ([#54](https://github.com/xahmol/geoultra/issues/54)).
- The German geoLaser and geoPubLaser write the year 2026, not 1926, too
  ([#10](https://github.com/xahmol/geoultra/issues/10)).
- The buttons of the drive letters in a file box have a whole frame.
- GeoUltra128: geoPaint 128 (English and German) gets the drive letters in its
  file box, and its Drive button steps through all drives with an image; it
  went between A and B only.
- gush: `lp` counts the lines while it prints.
- GeoUltra128 hung now and then on a real C128, most often on the switch from
  80 to 40 columns: a copy from the REU sometimes left one byte out. The
  Ultimate's setting **PHI2 edge recovery** cures it on the C128 used for
  testing; it is in `geoultra128.cfg` now, and the start tests the REU for
  about a second and says when the setting is needed
  ([#124](https://github.com/xahmol/geoultra/issues/124)).
- geoPublish 1.0 (English and German) gets the drive letters A to D in its file
  boxes, in GeoUltra and GeoUltra128.
- The task list: its last line no longer cuts into the box's edge, and with 8
  tasks nothing falls outside the box ([#136](https://github.com/xahmol/geoultra/issues/136)).
- The task list draws only the two rows that change when the cursor keys move
  the choice; it drew the whole box again.
- The start picture stays until the desktop comes, and its status line says
  what GeoUltra is doing: waiting for the Ultimate's drives, mounting the disk
  images, loading the hibernated session, setting the clock. GeoUltra128 shows
  it on the 40-column screen too (#139).
- GeoUltra128: the desktop's own buttons in its boxes ("splash", "Yes to all",
  the print queue's, the drive letters) are as wide as OK in 80 columns (#140).
- Scrolling the desktop's icon view and the lists in Settings draws only the
  list again (#141), and moving the cursor in the icon view only the two icons
  concerned.
- Settings answers at once: marking a line in the lists of Serials, Drives
  and Start, opening a folder there, or closing a drop-down list without
  another choice, no longer draws the whole page again
  ([#142](https://github.com/xahmol/geoultra/issues/142)).
- Companion: also finds GeoUltra128's prints and its start folder (#138).
- The lines at the sidebar's edges stay whole beside its headings and the
  open drive's arrow, which now has the colour of the sidebar's text (#137).
- The desktop's sidebar in 80 columns: the mount button was cut off on the
  right. After unmounting, two rows could show the arrow of the open drive.
- GeoUltra128's Info box has the button for the start picture in 80 columns too.
- The taller file box: a program's own colours no longer show through in its
  lower part, as in GeoLudo; in 40 and 80 columns ([#135](https://github.com/xahmol/geoultra/issues/135)).
- gush: `reboot` always starts afresh; it could save the session and stay, with
  "error 0" ([#134](https://github.com/xahmol/geoultra/issues/134)).
- Printing to PDF opens far fewer files on the stick (about a dozen instead of
  590 for a page), as the page waits in the REU: on an Ultimate 64 a page took
  5 seconds, 95 before
  ([#130](https://github.com/xahmol/geoultra/issues/130)).
- GU PostScript runs in GeoUltra128's 80 columns too; there "make PostScript"
  only drew the desktop again. In 40 columns the system font's letters in the
  file were garbled on the C128
  ([#131](https://github.com/xahmol/geoultra/issues/131)).
- A menu keeps its colours when a submenu of it closes; the desktop's showed
  through ([#132](https://github.com/xahmol/geoultra/issues/132)).
- A copy on the Ultimate's storage that fails at its last step no longer leaves
  the file in the folder `GU.TMP`
  ([#133](https://github.com/xahmol/geoultra/issues/133)).
- A saved session comes back also when images were unmounted and mounted in it;
  GeoUltra started afresh then, without a word
  ([#127](https://github.com/xahmol/geoultra/issues/127)).
- The task list (C= + RUN/STOP) has "hibernate now", "reboot" and "reboot
  fresh" too, with up to four tasks.
- GeoUltra128 in 40 columns: the 80-column screen says so; it was black. The
  desktop, Settings and gush are one program each for 40 and 80 columns.
- An REU smaller than 16 MB is noticed at the start: the start picture says
  "The REU is too small: set it to 16 MB"; before, GeoUltra did not check.
- GeoUltra128 has a start picture of its own on the 80-column screen, in
  colour with 64 KB of video memory and in black on grey with 16 KB; it
  says what it is doing, and when the REU is missing or too small.
- GeoUltra128 takes the serial number from your own GEOS 128 boot disk too
  (`GEOBOOT128`); it looked for the C64's only
  ([#126](https://github.com/xahmol/geoultra/issues/126)).
- Settings > Programs > Serials: the name of the program ran out of the box
  that asks for its number.
- A hibernated session whose file is not complete (the power switched off
  while the stick was still being written) is no longer restored: GeoUltra
  starts afresh and leaves the file. On a C128 the start hung.
- BlackJack from DeskPack Plus: "Alter" (another bet) no longer hangs; the
  bet can be typed or clicked and the hand is played
  ([#9](https://github.com/xahmol/geoultra/issues/9)).
- An image that cannot be mounted at the start (no room in the REU, or its
  stick is not in) keeps its line in MOUNTS.INI until the drive gets another
  image; mounting on any other drive dropped it
  ([#116](https://github.com/xahmol/geoultra/issues/116)).
- The desktop's list: the text stands in the middle of the selection's bar
  (one line higher in rows of nine).
- GeoUltra128, the version for the C128, is in development in the main
  branch: 40 and 80 columns, with its own desktop, gush and Settings for 80
  ([its manual](manuals/GEOULTRA128_MANUAL.md)).
- docs/SECURITY.md: how to report a security problem, and what GeoUltra
  sends and stores.
- Programs that call the C64's own KERNAL (its OPEN, CHKIN, CHROUT) find it
  as after GEOS 2.0's start: its vectors, no file open. GeoDOS 64 V2.98
  crashed at "Testing hardware" and starts now.
- LogiTron, a puzzle, filled all memory at its start and ended in a system
  error: FillRam and ClearRam now keep X, as GEOS 2.0 does; so does
  CalcBlksFree.
- geoDex 2.1 (DeskPack Plus) ended in "System error near $C2D9" when it was
  opened: it calls a routine only GEOS 128 has, on a C64 too.
- A program that lists files that are not GEOS's (a text converter) no
  longer sees the drive's folders a second time as files in its file box.
- The Info box: a word of a file's comment that is too long for a line lost
  a letter where it was broken; it is broken after a hyphen now, else
  between two letters, and all of them are there.
- gush: `cp` and `mv` count the files as they go when there are several.
- gush: a PRG's name typed after a command such as `test` or `date` hung
  instead of asking "leave GeoUltra and run it?", and after `rm -f` or an
  answer "a" the PRG started without the question.
- VerWriteBlock, GEOS's routine that checks a block just written, returned
  an error for a block that was right: programs that write and check their
  blocks themselves could report a disk error
  ([#106](https://github.com/xahmol/geoultra/issues/106)).
- gush: a document's name starts its program with it, and `info FILE`
  shows what a file is, with what its GEOS header says
  ([#83](https://github.com/xahmol/geoultra/issues/83)); `alias` and
  `unalias`, the function keys F1-F8 bound to a line, `read -n 1 KEY` for
  one key ([#82](https://github.com/xahmol/geoultra/issues/82)); `ls` by
  type and date, `cp -u` and `mv -u` for what is newer, `cat` and `more`
  for geoWrite documents and text scraps, and `lp`, which prints text, a
  command's output (`ls | lp`) or a document's text (`cat LETTER | lp`)
  with any GEOS printer driver
  ([#84](https://github.com/xahmol/geoultra/issues/84)).
- With `start=gush`, a program that ends returns to gush; `exit` gives the
  desktop until gush is started again. In `gushrc`, `$FIRST` is 1 at the
  first start only, and SHIFT held skips it. An auto-exec list is followed
  by gush too, no longer by the desktop
  ([#81](https://github.com/xahmol/geoultra/issues/81)).
- gush: a script before a `|` (`SCRIPT | cat`) lost its output; a script
  can now stand anywhere in a pipe, and one that reads from a pipe or a
  file can use pipes itself.
- Settings > System > Time: "from the Ultimate" (the default) follows the
  Ultimate's own clock and time zone; "now" works with it too. A time
  server sends UTC, so with one of these the zone and summer time set here
  count; the manual says so now.
- The desktop draws only the rows that change, and scrolls and clears its
  lists through the REU, which is faster at 1 MHz
  ([#12](https://github.com/xahmol/geoultra/issues/12),
  [#20](https://github.com/xahmol/geoultra/issues/20)).
- gush: `cp`, `mv` and `rm` take a pattern with any number of files up to
  1024 (`cp /a/* /d`); they stopped at 32 names with "too many words"
  ([#89](https://github.com/xahmol/geoultra/issues/89)). RUN/STOP ends the
  whole command. Several files onto something that is no folder are
  refused: each went over the one before.
- gush: a program or other data typed by its name on the stick was run as
  a script, line by line; now it says that it is no text file.
- The desktop's sidebar has a right-click menu: drives (open, open in
  other pane, info, mount the selected image, unmount, validate, a DNP's size),
  the Ultimate's roots (remove stick), favourites (move up and down,
  remove) and recent documents (go to its folder, remove, clear the
  list) ([#75](https://github.com/xahmol/geoultra/issues/75)).
- Desk accessories that can save the screen themselves (calendar, Change
  Printer) no longer leave an empty file "foreground buff" on the disk,
  and deleting one that is there already gives no error any more
  ([#80](https://github.com/xahmol/geoultra/issues/80)).
- The desktop's menu bar is there at once: it was missing while a note
  at the start waited for OK (after an upgrade, a safe start) and while a
  slow folder was read ([#100](https://github.com/xahmol/geoultra/issues/100)).
- Switching on with a home folder on the SD card and another on a USB
  stick: the stick, seconds later there, was not waited for, and GeoUltra
  used the SD card's folder, without the drives and the settings. The
  device named by `home=` is waited for now, up to 10 seconds,
  and any stick up to 5 when the SD card's folder has no `home=`; the
  choice no longer depends on which device is ready first
  ([#108](https://github.com/xahmol/geoultra/issues/108)).
  A box says so when it takes longer than a second: "Waiting for the
  Ultimate's drives...".
- The start could hang after switching on when no stick or no home folder
  was found within 10 seconds: random data in the REU was read as the home
  folder's path ([#109](https://github.com/xahmol/geoultra/issues/109)).
- Without a `GEOULTRA` folder, mounting a disk image could say "Not found"
  though the image was mounted: only the list of mounted images could not be
  written ([#55](https://github.com/xahmol/geoultra/issues/55)).
- After switching on, the desktop could come up without its menu bar and
  without the pointer: random data in the REU was taken for a path to open
  in a new task ([#55](https://github.com/xahmol/geoultra/issues/55)).
- Settings: "SETTINGS.INI is full." appears when a change does not fit; it
  never did since Beta 1's Theme page
  ([#101](https://github.com/xahmol/geoultra/issues/101)).
- The write-back of an image with a name longer than about 45 characters
  no longer puts a few dots at the top left of the screen: the backup
  copy's command had outgrown its buffer
  ([#102](https://github.com/xahmol/geoultra/issues/102)).
- After a fresh start without switching the Ultimate off, the desktop
  opened the last session's folder, also when its drive was no longer
  mounted (an empty list), and files the last session had open still
  counted as open. It starts at the top, "/", now.
- Settings > System > Time: after Save's question the time zone's + and -
  counted from UTC instead of from the zone set.
- `gwtool`: several files converted onto a new D64 or D81 at once: a
  sequential one (a scrap, a desk accessory) after a document kept only its
  first block (VICE's `c1541`); each file is now written in its own call.
- Desktop: Info on a font no longer shows "Author:" with a stray character;
  with the narrow sidebar or two panes, the icon view's names no longer
  have a letter in the list icons' colour.

## 0.9.4 Beta 5 (2026-12-23)

- On an Ultimate the start no longer stops halfway (since Beta 4): the
  system fonts load again, the serial numbers from Settings are used,
  and no garbled "refused to run" box appears after switching off and
  on; the note behind that box is now checked as well
  ([#87](https://github.com/xahmol/geoultra/issues/87)). With it the
  drives are mounted from MOUNTS.INI again and the auto-exec files on
  them run ([#93](https://github.com/xahmol/geoultra/issues/93)).
- SETTINGS.INI is better protected: a save that was cut short is
  finished at the next start of the desktop, a file that could not be
  read whole is never written over, and Settings does not ask a serial
  number for a garbled program name; gush's `turbo -s` keeps the old
  file when the new one could not be written
  ([#92](https://github.com/xahmol/geoultra/issues/92)).
- gush: `free` shows the drives' real share of the REU
  ([#88](https://github.com/xahmol/geoultra/issues/88)); `resize` says
  which sizes a DNP can have
  ([#90](https://github.com/xahmol/geoultra/issues/90)).
- gush: `turbo -s` without a step keeps the speed as it is now for the
  next start; a script that could be read only in part is not run
  ([#96](https://github.com/xahmol/geoultra/issues/96)).
- MOUNTS.INI and the themes: a save that was cut short is finished at the
  next start ([#94](https://github.com/xahmol/geoultra/issues/94)).
- A restart without a MOUNTS.INI starts without drives, as a power-on does;
  the drives of before the restart stayed mounted.
- PostScript (GU PostScript on the C64 and `gwtool ps` on the PC):
  italic, outline and underlined text in bitmap fonts drawn as GEOS and
  GeoUltra's screen draw them, no longer plain; the files are smaller
  ([#86](https://github.com/xahmol/geoultra/issues/86)).

- A document in a DNP drive's main folder opens when its program is in a
  folder of that drive; geoWrite stopped with "Error I:02, swapping
  geoWrite"
  ([#98](https://github.com/xahmol/geoultra/issues/98)).

**Settings**

- Desktop > Theme: the palette part is called "palette", no longer
  "icons-apps".

**DNP drives**

- A file copied from drive E (the desktop, gush's `cp`) onto a DNP drive
  kept its blocks marked as free, so files written later could end up in
  the same blocks (since Beta 1). Run validate on a DNP drive you copied
  to from drive E, before you write anything else to it: it marks the
  blocks as used again
  ([#97](https://github.com/xahmol/geoultra/issues/97)).
- A DNP drive made smaller kept its old size in one byte of its block
  map, which other systems read (since Beta 1); validate puts it right.
- After a switch between tasks each drive's own block map is used, and
  an open document is written on its own drive
  ([#95](https://github.com/xahmol/geoultra/issues/95)).
- Each task keeps its own current folder: after a switch a paste or a new
  folder could land in the other task's
  ([#99](https://github.com/xahmol/geoultra/issues/99)).
- A new size reaches the file on the stick after a few seconds, no
  longer only with the next change on the drive.
- A DNP drive's size can be changed while GeoUltra runs: the desktop's
  context menu has **disk >** with validate, fit to files (as small as
  its files allow) and size... (a dialog with - and +); gush has
  `resize [-t tracks] /drive`. The drive is written back and loaded
  again at the new size; a size that cannot be had leaves it as it was.
- A copy onto a full DNP drive asks to make it 16 tracks larger, then
  goes on (the desktop and gush's `cp`/`mv`).
- The context menu's copy and move to the other pane are in a box of
  their own, **other pane >**.
- A drive is no longer refused for want of room while the REU has enough
  free banks in gaps between drives: the drives are moved together first
  ([#91](https://github.com/xahmol/geoultra/issues/91)).
- A drive unmounted in one task is gone in the other tasks too, their
  desktops included, and the
  backup kept of an image is not made anew after a task switch.

**Manuals**

- Corrected: the room for the drives, the sort orders, where the number
  of task slots is set, the tools manual's options in the PDF
  (`--fonts` showed as a single dash).

## 0.9.3 Beta 4a (2026-12-19)

A hotfix on Beta 4: the box new users saw at their first start, and the
fixes reported on Beta 4.

- Settings > Storage > Drives, new image: the folder no longer shows
  what the Start page left behind, and Cancel in the name box puts back
  the name from before
  ([#76](https://github.com/xahmol/geoultra/issues/76)).
- Two panes: the icon view draws its icons in the pane it is chosen in,
  and a change of view redraws both panes
  ([#77](https://github.com/xahmol/geoultra/issues/77)).
- Settings, Serials: a click on "boot disk" stores the boot disk's
  number, so the serial no longer changes with what is mounted at a
  start ([#78](https://github.com/xahmol/geoultra/issues/78)).
- PostScript picked up from geoLaser or geoPubLaser: the note says
  "PostScript printed" instead of naming geoLaser; the manual explains
  that the `PS.` file stays in the list until the note
  ([#79](https://github.com/xahmol/geoultra/issues/79)).
- A fresh install no longer shows a garbled "refused to run" box at its
  first start ([#85](https://github.com/xahmol/geoultra/issues/85)).

## 0.9.3 Beta 4 (2026-12-18)

Brings full file boxes with drive letters to existing programs, shares
the REU between drives, tasks and programs, makes the USB stick safer to
remove, and fixes the problems reported on Beta 3.

**REU**

- The area for programs' own REU and the print queue grows from 4 MB to
  6 MB by default (Settings > Storage > REU: 4-8 MB, taken at the next
  fresh start); the drives keep the rest, 7.3 MB with the defaults.
- A program that uses the REU itself borrows free room up to 2 MB at its
  start and gives it back when it ends; each task keeps its own 512 KB.
  The new Tasks page in Settings sets the task slots, each task's own REU
  and a program's most.
- The print queue uses whatever is not lent, at least 1 MB.
- A session saved with another REU split is set aside as HIBERNAT.OLD
  and GeoUltra starts fresh.

**Desktop**

- Info on a GEOS file shows the full box: the file's icon, name, kind,
  size, date, class, its author (for a document: the program that
  made it) and its comment
  ([#60](https://github.com/xahmol/geoultra/issues/60)).
- Sort by the disk's own order: the files as they are on the disk,
  unsorted (Settings > Look > Desktop: "disk"; `sort=off`). The order
  arrow at the path line's end steps through the order, reversed and
  the disk's own order (shown as "=")
  ([#54](https://github.com/xahmol/geoultra/issues/54)).
- Two panes: a pane on a drive shows the disk's name after the path,
  before the drive letters
  ([#59](https://github.com/xahmol/geoultra/issues/59)).
- Two panes at 1 MHz: after a program ends both panes appear in about
  half the time ([#28](https://github.com/xahmol/geoultra/issues/28),
  [#12](https://github.com/xahmol/geoultra/issues/12)); menus with
  shortcuts open faster ([#12](https://github.com/xahmol/geoultra/issues/12)).
- No more "printing 4/169" or "print paused" beside the clock after a
  program ended, with nothing printed
  ([#57](https://github.com/xahmol/geoultra/issues/57)).
- The "GeoUltra was updated" box shows the arrow, not the hourglass
  ([#63](https://github.com/xahmol/geoultra/issues/63)).
- The C= sign no longer runs into the back arrow of geoWrite's and
  geoPublish's previous-page item
  ([#29](https://github.com/xahmol/geoultra/issues/29)).
- GeoUltra info shows the right version (Beta 3 showed v0.9.1).
- Go to BASIC no longer types a stray line in BASIC (under JiffyDOS a
  SAVE of the empty program under a garbled name) when drives had to be
  written back first ([#66](https://github.com/xahmol/geoultra/issues/66)).
- While a large folder is read the status line counts the entries read
  ("reading... 340", every 32 entries; small folders show nothing), and
  shows "sorting..." while it is sorted, so it is clear the desktop is
  working ([#65](https://github.com/xahmol/geoultra/issues/65)).
- A folder on the stick that holds hidden files (names starting with a
  period, such as a Mac's `.DS_Store` and `.Trashes`, which the
  Ultimate never lists) can be deleted: the desktop asks "Delete hidden
  files too?" and with Yes deletes them with the folder; gush's `rmdir`
  asks the same (`-f`: without asking)
  ([#53](https://github.com/xahmol/geoultra/issues/53)).
- A second click while the desktop was busy (most likely at 1 MHz with
  two panes) could leave it dragging for ever: the pointer moved, clicks
  did nothing, and only a restart helped. The mouse driver now lets a
  release through after a second at most
  ([#72](https://github.com/xahmol/geoultra/issues/72)).
- Printing from a program that talks to the printer through the C64's
  own ROM (the German geoWrite 2.2, with Werner Weicht's patches) hung at "Drucke..." with
  every printer driver: the boot loader's code left a value in the ROM's
  RS-232 flags, and the ROM waited for them for ever. The kernal clears
  them at the start ([#71](https://github.com/xahmol/geoultra/issues/71)). Its NLQ quality prints past the GEOS
  printer drivers (on the Ultimate: to its own printer emulation);
  choose Hoch to print through the chosen driver.
- With two panes, selecting or deselecting a file in the left pane took
  pieces out of the screen's left line (in every theme)
  ([#73](https://github.com/xahmol/geoultra/issues/73)).

**File boxes**

- Programs' file boxes (their Open dialogue) list every matching file
  of the folder instead of the first 15 (up to 1700, with a count while
  a large folder is read), folders first, then the files sorted by name
  (`boxsort=off` keeps the disk's order). The box is taller: 8 names and
  the selected file's size and date (`boxrows=5`: GEOS 2.0's 5 names).
  Both are on the new File boxes page of Settings. The arrows have six
  parts: the top, a page up, a row up, a row down, a page down, the end
  (page keys as in Spike Dethman's geoPack); they keep moving while the
  button is held, and only the part pressed is inverted. Typing a
  name's first letters selects it, cursor up and down move one name
  (only the two rows change, quick at 1 MHz), RETURN opens the selected
  file (the box's OK, or its Open, as in geoWrite).
  The original geoWrite, geoPaint, geoCalc, geoFile, geoChart and
  geoMerge (English and German) get drive letters A-D in their file box
  too, and their Drive button steps through all four drives instead of
  only A and B (changed in memory as they load; the files on disk stay
  as they are). The same for the German versions patched with Werner
  Weicht's "4 Laufwerke für GEOS": the letters appear beside their
  Lf-werk button, which keeps working. geoMerge (its own drive code
  goes a few steps before the switch) and geoSpell get the letters too
  ([#62](https://github.com/xahmol/geoultra/issues/62)).

**Sticks**

- geos > GeoUltra > **remove stick**: writes back all drives and saves
  the session, then waits in a box until the stick is back in the same
  port; OK checks that the home folder is there again.
- A stick pulled without it: the changes stay in the REU and are
  retried as before, and the desktop's status line now says "Drive A
  not written back: stick missing?" until they are written.
- No home folder found at the start: GeoUltra asks before it makes a
  new one ("No GEOULTRA folder found. Make a new one?"). Before, it made
  an empty one at once, so with the stick not yet in, the settings
  seemed lost (asked by Bruce Thomas).
- A seventh built-in theme, **Wheels**, in the colours of Wheels 64's
  Dashboard. A built-in theme whose file is missing from
  `GEOULTRA/THEMES` is written at the start, so it appears after the
  update by itself.
- A home device: Settings, Start page, **Home** (`[system] home=`):
  with GEOULTRA folders on two devices, which one is the home folder
  ([#74](https://github.com/xahmol/geoultra/issues/74)).

**Files**

- Copying or moving a file between two folders on the Ultimate now
  works for every name. Names whose extension the Ultimate's own copy
  would change (longer than 3 characters, such as `MANDEL01.UPIC`, or
  in capitals, such as `LETTER.TXT`) were refused; GeoUltra now copies
  them through a temporary folder and renames them, so the name stays
  exactly as it was
  ([#22](https://github.com/xahmol/geoultra/issues/22)).
- A file copied from the stick into a disk image that is not mounted,
  reached through its path like a folder (`cp /usb0/x/doc.cvt
  /usb0/x/disk.d64/` in gush), is copied; it failed with "the Ultimate
  refused" unless the image had been opened just before
  ([#49](https://github.com/xahmol/geoultra/issues/49)).

**Programs**

- Italic and outline text are drawn as GEOS 2.0 draws them, e.g. the
  outlined titles on geoBASIC's and geoSpell's start screens; before,
  both came out plain. The underline now matches GEOS 2.0 too: it runs
  under the whole character, with a gap where a descender crosses it
  (it was a pixel short)
  ([#52](https://github.com/xahmol/geoultra/issues/52)).

**Settings**

- Serials: the list of serial numbers per application showed only its
  first five lines; it now scrolls through all of them
  ([#58](https://github.com/xahmol/geoultra/issues/58)).
- Scroll bars as on the desktop for Settings' lists (the serial numbers,
  the Drives page's folder browser): the arrows move a line, a click
  above or below the thumb a page; the thumb shows where you are
  ([#68](https://github.com/xahmol/geoultra/issues/68)). The folder
  browser's frame is a solid line now; it was drawn dotted by mistake.
- Drives, new image: "choose folder" picks the folder the image is made
  in (folders only, ".." up, "use this folder"); it starts in the
  folder last used, the home folder at first
  ([#64](https://github.com/xahmol/geoultra/issues/64)).

**gush**

- New options as on Linux: `rm -r` deletes a folder with everything in
  it, hidden files on the stick included (asked once; `-rf` without
  asking); `mkdir -p` makes the folders above too and is quiet when
  the folder is there already; `cd -` goes back to the previous folder
  (`$OLDPWD`); `echo -n` leaves out the new line; `history` lists the
  lines typed before. `help` now also lists `cat`
  ([#67](https://github.com/xahmol/geoultra/issues/67)).

**PC tools**

- `geosdisk.py` takes a name with "/" in it (allowed by GEOS, such as
  MONTH/YEAR) as it is on D64, D71 and D81 images; on a DNP it is typed
  `\/`, as in gush. Before, it took the "/" as a folder and renamed
  "MONTH/YEAR" to "YEAR" without a word
  ([#48](https://github.com/xahmol/geoultra/issues/48)).
- `geosdisk.py resize` gives a DNP image another number of tracks.

**Documentation**

- The user manual is split: gush, the files on the stick and the error
  numbers are in the new GeoUltra reference; a new chapter explains the
  REU's use.

## 0.9.2 Beta 3 (2026-12-12)

Fixes the problems reported on Beta 2, makes upgrades safe, adds German
GEOS programs and a disk validator, and lets more existing programs run.

**Programs**

- German GEOS programs: Settings > System > Language > Programs: German
  gives the German keyboard and the system font with umlauts. German
  geoWrite, geoPaint, geoCalc, geoFile, geoChart, geoMerge and the
  DeskPack Calendar run
  ([#32](https://github.com/xahmol/geoultra/issues/32)).
- Install mode: uninstalled programs whose install check refuses a RAM
  drive (German geoWrite 2.1) install from a D64 of their original disk
  ([#46](https://github.com/xahmol/geoultra/issues/46)).
- A document in another folder than its program opens; it gave "Error
  I:05" ([#47](https://github.com/xahmol/geoultra/issues/47)). Also
  geoPaint documents below geoPaint's folder
  ([#16](https://github.com/xahmol/geoultra/issues/16)).
- geoBASIC and the German geoSpell start; both hung
  ([#50](https://github.com/xahmol/geoultra/issues/50),
  [#51](https://github.com/xahmol/geoultra/issues/51)).
- The pointer a program or the Preference Manager sets shows
  ([#15](https://github.com/xahmol/geoultra/issues/15)).
- The keyboard as in GEOS 2.0: the C= characters, the up arrow, the pound
  key and CTRL + a letter
  ([#34](https://github.com/xahmol/geoultra/issues/34)); the C= sign in
  the menus of Berkeley's programs
  ([#29](https://github.com/xahmol/geoultra/issues/29)).
- Copying in Text Manager or Photo Manager no longer garbles the menu bar
  ([#25](https://github.com/xahmol/geoultra/issues/25)).
- Names with "/" in them are copied, opened, renamed and deleted like
  any other ([#26](https://github.com/xahmol/geoultra/issues/26)).
- Themes with a palette: programs and desk accessories run in the
  Ultimate's own palette with GEOS 2.0's black border
  ([#19](https://github.com/xahmol/geoultra/issues/19)).

**System**

- Upgrades: the version is noted, a session hibernated by another
  version is kept as HIBERNAT.OLD, CTRL at the start gives a safe start,
  Settings > System has "defaults", and GeoUltra starts with any
  SETTINGS.INI ([#23](https://github.com/xahmol/geoultra/issues/23),
  [#24](https://github.com/xahmol/geoultra/issues/24),
  [#41](https://github.com/xahmol/geoultra/issues/41)).
- Validate checks a disk and writes its BAM anew, following Super
  Validate by Paul B. Murdaugh, with his permission
  ([#11](https://github.com/xahmol/geoultra/issues/11)).
- The backup copy at an image's first save: by default only for images
  up to 2 MB; none, small images or all
  ([#17](https://github.com/xahmol/geoultra/issues/17)).
- An hourglass while the desktop reads, copies or mounts, and while the
  system writes images back or saves the session
  ([#20](https://github.com/xahmol/geoultra/issues/20),
  [#17](https://github.com/xahmol/geoultra/issues/17)).
- Settings in groups with tabs; new Compatibility and Language pages
  ([#42](https://github.com/xahmol/geoultra/issues/42),
  [#44](https://github.com/xahmol/geoultra/issues/44),
  [#45](https://github.com/xahmol/geoultra/issues/45)); Settings >
  Drives > choose shows up to 128 entries per folder
  ([#27](https://github.com/xahmol/geoultra/issues/27)).
- The system's own boxes no longer show the desktop's coloured headings
  through them ([#18](https://github.com/xahmol/geoultra/issues/18)).
- Choosing the desktop in the task popup no longer starts the program
  under its cursor.

**Printing, gush and tools**

- GU PostScript and `gwtool ps` replace DATE, TIME and PAGE in headers
  and footers ([#39](https://github.com/xahmol/geoultra/issues/39)); the
  manual says when a GU PDF file is complete
  ([#21](https://github.com/xahmol/geoultra/issues/21)).
- gush: `ifconfig` lists every network interface
  ([#6](https://github.com/xahmol/geoultra/issues/6)); `gufetch` shows
  the system at a glance.
- The manual has an appendix on error numbers.
- `geosdisk.py` reads G64 images of originals completely
  ([#36](https://github.com/xahmol/geoultra/issues/36)).
- The release archive is named `geoultra-<version>-crt.zip`
  ([#31](https://github.com/xahmol/geoultra/issues/31)); small screen
  leftovers are gone ([#35](https://github.com/xahmol/geoultra/issues/35)).

## 0.9.1 Beta 2 (2026-12-04)

Fixes the problems reported on Beta 1 and makes GeoUltra much faster at
1 MHz.

- Speed at 1 MHz: text, lines and filled areas drawn by whole screen
  cards, menus drawn in one go, fewer redraws in lists
  ([#12](https://github.com/xahmol/geoultra/issues/12), first part).
- Mouse: a double-click opens files at 1 MHz
  ([#7](https://github.com/xahmol/geoultra/issues/7)); geoPaint's scroll
  tool moves the right way
  ([#5](https://github.com/xahmol/geoultra/issues/5)); no pointer jump on
  a fast move ([#4](https://github.com/xahmol/geoultra/issues/4)).
- A USB stick in the internal port (`/USB2`) is found
  ([#14](https://github.com/xahmol/geoultra/issues/14)).
- File box: the drive letters work when a disk has no matching files
  ([#3](https://github.com/xahmol/geoultra/issues/3)).
- Copying onto a device's root on the Ultimate works; two panes: a file
  dropped on a folder in the other pane goes into that folder.
- Text clipped at the margins, as geoPublish's columns need
  ([#1](https://github.com/xahmol/geoultra/issues/1)); CopyString and
  CopyFString return the registers as GEOS 2.0 does (the Calendar,
  [#8](https://github.com/xahmol/geoultra/issues/8)).
- The year 2000: Berkeley's programs and the Calendar show 2026, not
  1926, corrected in memory only
  ([#10](https://github.com/xahmol/geoultra/issues/10)).
- Colour in GU PDF; fonts and desk accessories from every folder above a
  program; the print queue 1 MB again.
- The repository clones on Windows
  ([#2](https://github.com/xahmol/geoultra/issues/2)); C64 Ultimate
  firmware 1.2.0 or later; a public roadmap.

## 0.9.0 Beta 1 (2026-11-27)

The first public beta.

- A clean-room kernal with all GEOS 2.0 jump table entries, started from
  a cartridge file on the Ultimate; geoWrite 2.1 and geoPaint 2.0 run.
- Its own desktop: a file manager for the GEOS drives and the Ultimate's
  file system, two panes, drag and drop, three views, six themes, disk
  images mounted or opened like folders.
- Tasks (several programs at once), hibernation across a power cycle,
  one clipboard for all drives.
- BASIC programs and games started from the desktop or gush.
- Printing through a queue in the REU: GU Epson FX-80, GU Commodore MPS,
  GU PDF and GU PostScript.
- Ten GU font families; GeoUltra Settings; gush, a shell with scripts
  and network commands; serial numbers per application.
- PC tools: geosdisk, gwtool, gwgen, gptool, mkappsdnp, mkgeosfont;
  samples (a brochure, a quick start guide, a letter, the logo).
