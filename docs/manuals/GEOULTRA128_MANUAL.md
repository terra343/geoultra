---
title: GeoUltra128 user manual
subtitle: "GeoUltra for the Commodore 128 with an Ultimate II+. Version 0.9.7 (Release Candidate 1)"
---

<!-- toc -->
<ul>
<li><a href="#about-geoultra128">About GeoUltra128</a>
</li>
<li><a href="#getting-started">Getting started</a>
<ul>
<li><a href="#what-you-need">What you need</a></li>
<li><a href="#installing">Installing</a></li>
<li><a href="#starting">Starting</a></li>
</ul></li>
<li><a href="#the-two-screens">The two screens</a>
<ul>
<li><a href="#40-and-80-columns">40 and 80 columns</a></li>
<li><a href="#the-desktop-in-80-columns">The desktop in 80 columns</a></li>
<li><a href="#the-pointer-in-80-columns">The pointer in 80 columns</a></li>
<li><a href="#speed">Speed</a></li>
</ul></li>
<li><a href="#the-keyboard">The keyboard</a>
</li>
<li><a href="#programs">Programs</a>
<ul>
<li><a href="#geos-128-programs">GEOS 128 programs</a></li>
<li><a href="#tasks">Tasks</a></li>
<li><a href="#writing-back">Writing back</a></li>
<li><a href="#basic">BASIC</a></li>
</ul></li>
<li><a href="#printing">Printing</a>
</li>
<li><a href="#not-there-yet">Not there yet</a>
</li>
<li><a href="#known-problems">Known problems</a>
</li>
<li><a href="#what-was-tested">What was tested</a>
</li>
</ul>
<!-- /toc -->

# About GeoUltra128

GeoUltra128 is GeoUltra for the Commodore 128: a GEOS-compatible system
that starts from a cartridge file on an Ultimate II+, keeps its drives as
disk images in the REU, and stores everything on the Ultimate's USB stick.
It runs in the C128's own mode, on the 40-column and on the 80-column
screen, and aims to run existing GEOS 128 programs, and GEOS 64 programs
in 40 columns.

This manual tells what is different on the C128. Everything else works as
on the C64 and is described in the **GeoUltra user manual**
(docs/manuals/GEOULTRA_MANUAL.md): files and folders, disk images, tasks,
themes, fonts, the serial numbers. The **reference manual**
(docs/manuals/GEOULTRA_REFERENCE.md) describes gush, the shell, and the
files on the stick. Where they say `GEOULTRA`, read `GEOULTRA128`.

Two warnings:

- **GeoUltra128 is younger than the C64 version.** It has run on a few
  real C128s so far. "What was tested" lists what was tried and "Not there yet"
  what is missing. Work with copies of your disk images.
- It does **not** promise that every GEOS program runs, and neither does
  the C64 version: GEOS has many versions, add-ons and later developments,
  and programs that rely on undocumented details may fail.

GeoUltra128 contains no Berkeley Softworks code and ships no GEOS
software. Your GEOS programs, fonts and documents are your own copies,
used from disk images.

*GeoUltra128 and this manual were written with AI (Claude by Anthropic, at
Xander Mol's direction); the README's "Use of AI" tells how AI is used in
GeoUltra.*

# Getting started

## What you need

- A **Commodore 128**: made for the flat C128, the C128D and the C128DCR;
  tried on a flat one (PAL) and on two C128DCRs (NTSC).
- An **Ultimate II+** or **II+L**. The firmware tried is **3.14d**. With
  firmware 3.15a many C128s show a garbled Ultimate menu and transfers
  between the REU and the C128's memory go wrong (firmware issue
  1541ultimate #1164); if yours does, use 3.14d.
- A **USB stick** in the Ultimate, for GeoUltra128's home folder and your
  disk images. (The Ultimate II+ has no SD card slot.)
- For the 80-column screen a monitor on the **RGBI** connector; for the 40
  columns one on the video connector. GeoUltra128 itself runs on either of
  them, but many programs need one or the other: geoWrite 128 runs in 80
  columns only, most GEOS 64 programs in 40 only. So have both connected,
  or a monitor with both inputs.
- A **1351 mouse** or a compatible one in port 1; a joystick or a NEOS mouse can
  be chosen later, with C=I.
- Your own GEOS programs as disk images (D64, D71, D81 or DNP).

An Ultimate 64 or Commodore 64 Ultimate cannot be a C128; use the C64
version there. The C64 version, in the C128's C64 mode, needs firmware
3.15, with the trouble described above.

## Installing

1. Copy `geoultra128.crt` and `geoultra128.cfg` into one folder on the
   USB stick.
2. Copy your GEOS disk images onto the stick too, as copies: programs
   write to them.
3. Load the settings, once a session. In the Ultimate's file browser,
   select `geoultra128.cfg` and choose **Load Settings**. This sets what
   GeoUltra128 needs:

   | Setting | Value |
   | --- | --- |
   | RAM Expansion Unit | Enabled |
   | REU Size | 16 MB |
   | Command Interface | Enabled |
   | PHI2 edge recovery | Enabled (without it the C128 used for testing, with an Ultimate II+, hung now and then) |
   | IEC printer, emulation | Enabled, Epson FX-80 (only for printing) |

   Firmware 3.14d does not load the file by itself when the cartridge is
   started; 3.15 does. To be rid of this step, set the first four in the
   Ultimate's own menu and save them there.

   **"REU copies skip bytes: change PHI2 edge recovery."** At the start
   GeoUltra128 tests the REU for about a second. This message means that a
   copy left a byte out; GeoUltra128 may then hang at any moment. Change the
   setting in the Ultimate's menu (C64 and Cartridge Settings), save it there,
   and start again; when you load `geoultra128.cfg`, change its line `PHI2 edge
   recovery=` too, or it puts the setting back. On the II+ used for testing the
   setting had to be on. An Ultimate II+L may need it off: with one test version
   of the firmware (not a released one) copies on the same C128 were only right
   that way. Any key starts GeoUltra128 all the same. The setting does not cure the hangs seen
   with firmware 3.15a.

## Starting

Set the C128's **40/80 DISPLAY** key first: down for 80 columns, up for 40. Then
select `geoultra128.crt` in the Ultimate's file browser and run it.

The start picture stays until the desktop appears; its status line says what
GeoUltra128 is doing. It is on the 80-column screen, whatever the key says: in
colour with 64 KB of video memory and in black on grey with 16 KB. The 40-column
screen shows it too, with the line "Starting on 80 columns; hold 4 for 40": hold
**4** until the desktop appears to get the desktop in 40 columns. "No REU found" and "The REU is too small" mean that step 3 above was not done.

![The start picture on the 80-column screen](../images/c128-start.png)

The first time, GeoUltra128 asks for a **home folder**. With **Yes** it
makes `GEOULTRA128` on the stick; your settings, the list of mounted
images, fonts, prints and the saved session go there. It is a folder of
its own beside `GEOULTRA`: one stick can serve the C64 and the C128
version, and neither changes the other's settings. Disk images may lie
anywhere on the stick, also in the other version's folder.

Three keys change the start, as on the C64: **SHIFT** skips the auto-exec
programs, **C=** starts afresh without the saved session, **CTRL** is a safe
start with the defaults. Press the key when "Copying the system to the REU"
is on the screen and hold it until the desktop appears. **Not earlier:** with
C= held at power-on or reset a C128 goes to its C64 mode.

# The two screens

## 40 and 80 columns

The 40/80 DISPLAY key chooses the screen when the C128 is switched on or
reset. A restart from GeoUltra128 itself, also **reboot fresh**, stays on the
screen in use. If your key has to stay where it is, for example up for the
Ultimate's own menu, choose the screen in **Settings > System > Start**, in
the line **Columns**: **40/80 key** (as the key says), **40** or **80**. That is
the screen the desktop comes up on; the start itself is always on the
80-column screen. A safe start (CTRL) goes by the key again. While GeoUltra128
runs, **geos > switch to 40 columns** (or **80 columns**), the geos menu's
last item, changes it, and so does **C=8** on the desktop. The desktop comes up on the other screen with the
folders you had open. Press the key too if your monitor follows it.

A session that comes back after hibernation or a reboot shows the screen it
was left on, whatever the key says. While GeoUltra128 runs in 40 columns, the
80-column screen says so. The other way round the 40-column screen stays
empty: in 80 columns the C128 runs at 2 MHz, and the 40-column chip has no
picture then. So if your monitor shows nothing, try its other input first.

The Ultimate's own menu can only be shown on the 40-column screen. In 80
columns its button opens the menu all the same, but you do not see it, and
the C128 stands still as if it hung. Press the button again and everything
goes on. So go to 40 columns first (**C=8** on the desktop), then open the menu.

Programs say in their file which screen they are made for:

- **both**: they start on the screen in use;
- **80 columns only**, such as geoWrite 128;
- **40 columns only**, as most GEOS 64 programs.

Open a program, or a document, that needs the other screen, and
GeoUltra128 asks "Switch to 40 columns for" with its name. With **Yes** the
screen changes and the program starts there. For a desk accessory from the
geos menu the screen changes and you choose it again.

## The desktop in 80 columns

![The wide list in 80 columns: name, type, size, date and time.](../images/c128-list.png)

*The wide list in 80 columns: name, type, size, date and time.*

In 40 columns the desktop is that of the C64. In 80 columns it has a layout
of its own:

- **The wide list** shows name, type, size, date and time beside each
  other. A click on a **heading** sorts by that column, a second click
  reverses the order; an arrow shows which it is.
- **view > view > information panel** (or the toolbar's view button) keeps
  a panel beside the list with what is known of the selected entry: its
  icon, type, size, dates, author and comment. It follows about half a second after
  you stop moving. On `../` it shows the folder you are in. The plain list chosen
  in 40 columns is the wide list here; the panel comes only when you choose it.
- **Icons**: five in a row, long names on two lines.
- **Two panes** keep the sidebar: a click there goes to the active pane.
- **Colours** follow the theme, as in 40 columns, on a C128 with 64 KB of
  video memory (the C128DCR, and others with the memory upgrade). With
  16 KB the picture has two colours.

![The information panel.](../images/c128-panel.png)

*The information panel.*

![Two panes with the sidebar.](../images/c128-panes.png)

*Two panes with the sidebar.*

**gush**, the command line, has 80 letters on a line here instead of the
C64's 53. The first line also shows the date; the last line shows your
function keys, which you set with `alias`, for example `alias F1='ls -l'`.

![gush in 80 columns.](../images/c128-gush.png)

*gush in 80 columns.*

**Settings** has the same groups and pages as in 40 columns, and a panel at
the right that explains them: first the page, and when the pointer rests on
a setting, that setting. The Theme and REU pages need the panel's room
themselves.

![Settings in 80 columns, with the panel that explains.](../images/c128-settings.png)

*Settings in 80 columns, with the panel that explains.*

## The pointer in 80 columns

GEOS 128's pointer in 80 columns has 16 x 8 dots, each half as wide as
in 40. The four pointers of Settings > Look > Pointer therefore have a
version drawn for it, black with a white edge; the colour you choose is for
40 columns. A pointer of your own shows in 80 columns when its file has a
part `[pointer80]`; without one you see the classic arrow there. mkpointer
(the tools manual) makes that part from a second picture. Programs such as
geoPaint can still set a pointer of their own.

## Speed

In 80 columns the C128 runs at 2 MHz, as in GEOS 128; in 40 columns at 1
MHz, because the 40-column picture needs it. GeoUltra128 changes the speed
itself; there is nothing to set.

# The keyboard

The C128's extra keys work in GeoUltra128 and are passed to programs as
GEOS 128 does:

| Key | |
| --- | --- |
| cursor keys at the top | as the cursor keys below; in the list they move the cursor |
| keypad 0-9, +, -, . | the same characters |
| ENTER | as RETURN in GeoUltra128's own dialogue boxes, in the desktop's list and in gush |
| ESC | in GeoUltra128's own dialogue boxes as Cancel |
| CAPS LOCK (ASCII/DIN on German machines) | while it is down, letters are capitals; the other keys stay as they are |
| TAB, HELP, ALT, LINE FEED, NO SCROLL | passed to the program; the desktop does not use them |

In the dialogue boxes of programs, ENTER and ESC do what the program makes
of them. **C=** and **RUN/STOP** together open the task list, as on the C64.

# Programs

GUlliver (the web, Gopher) and GUru (bulletin boards) are made for GeoUltra and
fill both screens; the disk image with them goes into `GEOULTRA128/apps`, and
**Programs** in the desktop's sidebar starts them (the GUlliver-GUru manual).

## GEOS 128 programs

![The task list in 80 columns.](../images/c128-tasks.png)

*The task list in 80 columns.*

Mount the image a program is on and double-click the program, or one of its
documents.

**geoWrite 128 and geoSpell 128** belong to the GEOS disk they were
installed with. With another serial number they say "Please reboot your
system using the same GEOS disk". For your own licensed copies, give
GeoUltra128 the number of your GEOS 128 boot disk: mount its image on a
drive and click **boot disk** in Settings > Programs > Serials, or type the
number there (see "Serial numbers" in the GeoUltra user manual). It goes into
`GEOULTRA128/SETTINGS.INI`, so the C64 version can have another one. Without
a number in the settings, GeoUltra128 also looks for a boot disk on its
drives at each start. It reads the number from GEOS 128's `GEOBOOT128` and
from GEOS 64's `GEOBOOT`; on one drive GEOS 128's comes first. Original,
copy-protected boot disks have neither file: with those, type the number.

**Four drives.** Berkeley's programs know drives A and B only. As on the
C64, GeoUltra128 changes their drive switch in memory, so that the file box
of geoWrite 128, geoSpell 128, geoCalc 128, geoFile 128, geoMerge and
geoPublish shows the letters A to D, and that of Photo Manager and Text Manager (2.1) too. In 40 and 80 columns the box shows eight files, and the
size and date of the chosen one. **The year** in geoWrite 128, geoMerge and geoLaser is
2026, not 1926. The files on your disks are not changed.

## Tasks

Up to **four** tasks run side by side, in 40 and 80 columns; each keeps
its own screen, also when one is in 40 and another in 80 columns. A task on the C128
takes more of the REU than on the C64, because a program can use both 64 KB
halves of the memory.

## Writing back

Changed disk images are written back to the stick a few seconds after a
program writes. Wait for that before you switch off, or choose geos >
GeoUltra > **hibernate now**: it writes everything back and says when you
can switch off.

## BASIC

geos > GeoUltra > **BASIC** leaves GeoUltra for BASIC 7.0, on the screen you
were using. Opening a program file on drive A to D asks "Run it in BASIC?"
and starts it there. A BASIC program saved on a C64 is moved to where the C128
wants it; whether it runs depends on what it does, and machine code for the
C64 does not run in C128 mode. The disk in drive 8 is not booted. A reset
brings GeoUltra back.

BASIC and the reset back to GeoUltra were tried on a real C128 and
program files saved on a C128 and on a C64 too.

# Printing

GeoUltra128's own drivers are on the system drive E, as on the C64: **GU
Epson FX-80** and **GU Commodore MPS** for a printer with device number 4,
the Ultimate's virtual printer included, and the PDF drivers, which write files into `GEOULTRA128/print` (see "Printing" in the GeoUltra
user manual). In VICE geoWrite 128 printed a document through the Epson
driver, and the PDF drivers made right files of test pages, on A4 and
Letter paper. On a real C128 the PDF driver printed a brochure of four pages
from geoWrite 128, rightly but slowly (about 5 minutes a page); it opens
fewer files since, which has not been timed there yet. GU PostScript ("make
PostScript" on a document) runs in 80 and 40 columns; tried in VICE and on
a real C128. The
Ultimate's virtual printer has not been tried on a C128 yet.

With firmware 3.14d choosing a driver does not set the virtual printer:
set its emulation (Epson FX-80 or MPS) in the Ultimate's menu.

# Not there yet

- **GEOS's own printer drivers** for a printer on the serial bus: not tried; use
  GeoUltra128's ("Printing").
- **Real disk drives** on the serial bus, as on the C64.
- **CP/M and C64 mode** are not part of GeoUltra128.

# Known problems

- **Firmware after 3.14d:** with 3.15a and 3.16, copies between the REU and the
  memory went wrong on the C128 used for testing, and GeoUltra128 hung
  ([reported to the Ultimate's makers](https://github.com/GideonZ/1541ultimate/issues/1164)).
  Use 3.14d.
- **A program that hangs once at its start or end**
  ([#124](https://github.com/xahmol/geoultra/issues/124)): seen twice, before "PHI2 edge
  recovery" was switched on, and not since. So leave that setting as the start's
  test wants it ("Installing"). If it still happens to you, please report it.
- **"System error near $AD60"** on opening `usb0` in 40 columns, after programs in
  80 columns ([#155](https://github.com/xahmol/geoultra/issues/155)): reported once,
  never repeated, cause not known. Documents a program had not saved are lost then,
  so save now and then.

# What was tested

**On a real C128** (a flat one, European, with an Ultimate II+, firmware
3.14d), by hand from 24 to 26 December 2026: the start in 40 and 80
columns; mounting and unmounting images; making, renaming and deleting
folders; copying files; fast typing, the keypad and the cursor keys;
geoPaint 128 with a drawing saved and opened again; geoWrite 128, geoCalc
128, geoFile 128 and geoSpell 128 started, and the German geoWrite,
geoPaint, geoSpell, geoMerge and geoLaser; geoWrite's Drive button through
all drives; switching between tasks and between the two screens; hibernation with two and three tasks,
back after the reset button and after a power cycle; the cartridge that starts
by itself when it is set as the Ultimate's cartridge. **Some hangs** there
(on the switch from 80 to 40 columns, on leaving geoFile 128, on opening
geoSpell 128) were seen while "PHI2 edge recovery" was off; with it on the
switch no longer hung, and the other two have not come back so far. The mouse wheel
(a MouSTer), printing a document of four pages to PDF and to PostScript, program
files started in BASIC 7.0 and hibernation over three power cycles were good
there too. For Beta 7 the start, the programs that leave the video chip changed, 40
and 80 columns and hibernation were tried again there, with firmware 3.14d.

For 0.9.7, on 30 December 2026 and 1 January 2027, with firmware 3.14d: the start
picture, the 40/80 key and the setting Columns, the system overview, a hibernated
session, GUlliver and GUru on both screens, the box for a new document's name in
geoWrite 128, four disks in use, and GeoDOS 64 V2.991.

**On two NTSC C128DCRs with an Ultimate II+L:** GeoUltra128 starts, confirmed by
Bruce Thomas and CeeAytch; Bruce Thomas also tried games and programs made with
geoBASIC.

**In VICE 3.10** (x128, with an REU of 16 MB): the kernal's routines are
compared with GEOS 128 2.0 in 1129 cases, in 40 and in 80 columns.
geoWrite 128, geoSpell 128 and geoPaint 128 start, geoWrite 128 opens and prints a
document, geoSpell 128 and geoPaint 128 change between four drives, and a game of
GeoLudo starts in both screens. That is a check that they start, not that all of each program
works.

**Not tried:** the C128D with its plastic case, and
firmware other than 3.14d for daily use.

Reports of what works and what does not are welcome: see `CONTRIBUTING.md`
for what a bug report needs, and name the C128 model, the video memory (16
or 64 KB), the screen and the firmware.
