---
title: GeoUltra user manual
subtitle: Version 0.9.7 (Release Candidate 1), Ultimate 64 family
---

<!-- toc -->
<ul>
<li><a href="#about-geoultra">About GeoUltra</a>
</li>
<li><a href="#getting-started">Getting started</a>
<ul>
<li><a href="#what-you-need">What you need</a></li>
<li><a href="#installing">Installing</a></li>
<li><a href="#upgrading-from-an-earlier-version">Upgrading from an earlier version</a></li>
<li><a href="#starting">Starting</a></li>
<li><a href="#your-first-disk-images">Your first disk images</a></li>
<li><a href="#serial-numbers-of-your-applications">Serial numbers of your applications</a></li>
<li><a href="#hibernation-and-switching-off">Hibernation and switching off</a></li>
</ul></li>
<li><a href="#the-desktop">The desktop</a>
<ul>
<li><a href="#the-screen">The screen</a></li>
<li><a href="#moving-around">Moving around</a></li>
<li><a href="#views-and-sorting">Views and sorting</a></li>
<li><a href="#two-panes">Two panes</a></li>
<li><a href="#drag-and-drop">Drag and drop</a></li>
<li><a href="#files-and-folders">Files and folders</a></li>
<li><a href="#checking-a-disk">Checking a disk</a></li>
<li><a href="#a-dnp-drives-size">A DNP drive&#x27;s size</a></li>
<li><a href="#the-menus">The menus</a></li>
<li><a href="#the-toolbar">The toolbar</a></li>
<li><a href="#clipboard">Clipboard</a></li>
</ul></li>
<li><a href="#disk-images-and-drives">Disk images and drives</a>
<ul>
<li><a href="#drives-a-to-e">Drives A to E</a></li>
<li><a href="#mounting-and-unmounting">Mounting and unmounting</a></li>
<li><a href="#sticks-the-sd-card-and-removing-a-stick">Sticks, the SD card and removing a stick</a></li>
<li><a href="#going-into-an-image-without-mounting-it">Going into an image without mounting it</a></li>
<li><a href="#drives-what-works-where">Drives: what works where</a></li>
</ul></li>
<li><a href="#programs-and-documents">Programs and documents</a>
<ul>
<li><a href="#opening-documents">Opening documents</a></li>
<li><a href="#basic-programs">BASIC programs</a></li>
<li><a href="#tasks">Tasks</a></li>
<li><a href="#programs-made-for-wheels">Programs made for Wheels</a></li>
<li><a href="#desk-accessories">Desk accessories</a></li>
</ul></li>
<li><a href="#settings">Settings</a>
<ul>
<li><a href="#language-packs">Language packs</a></li>
<li><a href="#themes">Themes</a></li>
</ul></li>
<li><a href="#the-reu-its-layout-and-settings">The REU: its layout and settings</a>
<ul>
<li><a href="#the-parts">The parts</a></li>
<li><a href="#programs-reu">Programs&#x27; REU</a></li>
<li><a href="#the-settings-and-their-trade-offs">The settings and their trade-offs</a></li>
</ul></li>
<li><a href="#printing">Printing</a>
<ul>
<li><a href="#choosing-a-printer">Choosing a printer</a></li>
<li><a href="#the-print-queue">The print queue</a></li>
<li><a href="#postscript">PostScript</a></li>
</ul></li>
<li><a href="#fonts">Fonts</a>
<ul>
<li><a href="#geoultras-fonts">GeoUltra&#x27;s fonts</a></li>
<li><a href="#system-fonts">System fonts</a></li>
</ul></li>
<li><a href="#serial-numbers">Serial numbers</a>
<ul>
<li><a href="#the-bypass">The bypass</a></li>
<li><a href="#installing-programs-from-their-original-disks">Installing programs from their original disks</a></li>
</ul></li>
<li><a href="#limits-and-known-problems">Limits and known problems</a>
</li>
<li><a href="#what-was-tested">What was tested</a>
</li>
</ul>
<!-- /toc -->

# About GeoUltra

GeoUltra is a GEOS-compatible system for the Commodore 64 with an
Ultimate. It starts from a cartridge file on the Ultimate, keeps its
drives as disk images in the REU, and stores everything on the
Ultimate's USB stick or SD card: disk images, settings, printouts.
It comes with its own desktop (a file manager for the GEOS drives and
the Ultimate's file system), a settings program, a shell (gush), its
own fonts and printer drivers, and a writer that turns geoWrite
documents into PostScript.

GeoUltra aims to run existing GEOS applications: it keeps the GEOS 2.0
programming interface where GEOS 2.0 put it, and its routines are
checked against GEOS 2.0's behaviour. It does **not** promise that
every GEOS application runs. The GEOS world has many versions, add-ons
and later developments, some of them lost, and programs that rely on
undocumented details may fail. The same goes for hardware: peripherals
are supported on a best-effort basis. "What was tested" at the end of
this manual lists what was tried.

GeoUltra contains no Berkeley Softworks code and ships no GEOS
software. Your GEOS applications, fonts and documents are your own
copies, used from disk images.

This is a **release candidate**, a last test version before 1.0: it works for daily use in the tests so far, but
expect rough edges. Back up your disk images before you start (GeoUltra
also keeps a copy of each image before it first writes to it; see
"Disk images and drives").

For a PC there is a second manual, **GeoUltra PC tools**
(docs/manuals/TOOLS_MANUAL.md): programs that make and fill GEOS disk
images, convert geoWrite documents to and from Word, Markdown and
PostScript, turn geoPaint pictures into PNG and back, and make GEOS
fonts.

# Getting started

## What you need

- An **Ultimate 64** or **Ultimate 64 Elite** with firmware **3.15** or
  later, or a **Commodore 64 Ultimate** with firmware **1.2.0** or later
  (the C64 Ultimate numbers its firmware itself; 1.2.0 matches 3.15).
  Older firmware does not know GeoUltra's cartridge type (Megabyter) and
  answers "This command is not supported on this architecture".
- Or a **C64 with an Ultimate II+ or II+L**: testers use GeoUltra there. It
  runs at the C64's own 1 MHz, so slower than on an Ultimate 64, and
  without the turbo and the palette. The author has not tested this
  combination. (For the C128 there is GeoUltra128, with a manual of its own.)
- The Ultimate's **REU** set to **16 MB** and its **Command
  Interface** enabled. The configuration file that comes with
  GeoUltra sets both (below).
- A **USB stick** (or the SD card) for GeoUltra's home folder and your
  disk images.
- A **mouse**: a 1351 (or compatible) in port 1, or a USB mouse on the
  Ultimate 64. A joystick or a NEOS mouse can be chosen later, with C=I; until
  then CTRL and the cursor keys move the pointer.
- Your own GEOS applications as disk images (D64, D71, D81 or DNP).
  GeoUltra's desktop, settings, shell, fonts and printer drivers are
  built in; applications such as geoWrite and geoPaint are not.

## Installing

The download (`geoultra-<version>-crt.zip`, under "Assets" on the
release page; the "Source code" archives GitHub adds are the source,
not the system) holds:

- `geoultra64.crt` and `geoultra64.cfg`: the system;
- `ultimate2/geoultra64.cfg`: another settings file, for an Ultimate II+ or
  II+L (see "Starting");
- `network/`: GUlliver and GUru, for the web and bulletin boards, with a
  manual of their own;
- `GEOULTRA_MANUAL.pdf` (this manual), `GEOULTRA_REFERENCE.pdf` (gush,
  the files on the stick, error numbers), `TOOLS_MANUAL.pdf` (the PC
  tools) and `COMPANION_MANUAL.pdf` (GeoUltra Companion); in `de/` the
  four in German;
- `samples/geoultra-samples.d81`: sample geoWrite documents (a
  brochure, a quick start guide, a letter) and the GeoUltra logo as a
  geoPaint picture; `samples/brochure.pdf` and `samples/quickstart.pdf`
  are the brochure and the guide as PDF;
- `samples/de/`: the same in German, for German GEOS programs (Settings
  > System > Language > Programs: German), with the GE fonts they use on the disk
  (see "GeoUltra's fonts");
- `lang/`: the language packs (see "Language packs") and `geoultra-fonts.d81`, the
  fonts with other languages' letters;
- `README.pdf`, `LICENSE` and `READ_ME_FIRST.txt`.

To install:

1. Copy `geoultra64.crt` and `geoultra64.cfg` into one folder on the
   stick or the SD card, for example `/USB0/GEOULTRA/`. Keep both
   names: the Ultimate finds the `.cfg` by the `.crt`'s name.
2. Copy your GEOS disk images onto the stick, and if you like
   `samples/geoultra-samples.d81`: mounted on a drive (see "Your first
   disk images" below), its documents open in your geoWrite 2.1.

That is all. At the first start GeoUltra makes its home folder
`GEOULTRA` on the first of `/USB0`, `/USB1`, `/USB2` and `/SD` it finds, with
an empty list of disk images to mount. The Ultimate names a USB stick
after the port it is in: a stick in the Ultimate 64's internal
port is `/USB2`, one behind a USB hub for example `/USB12`. Those behind a
hub or in a card reader come after `/USB2` and before `/SD`.

## Upgrading from an earlier version

**In short:** replace `geoultra64.crt` and `geoultra64.cfg` with the new
ones and start the new `geoultra64.crt`. That is all an upgrade needs.

Your settings and files stay where they are: the home folder `GEOULTRA`
(MOUNTS.INI, SETTINGS.INI, RECENT.INI, your disk images, fonts and the
print folder) is used by the new version as it is. `SETTINGS.INI` holds
everything you set in Settings, your serial numbers included, and
`MOUNTS.INI` the mounted images; `geoultra64.crt` and `.cfg` hold no
settings of yours, so replacing them loses nothing.

At its first start the new version notes its version in `SETTINGS.INI`
(`[system] version=`). From then on, a start after an upgrade shows
"GeoUltra was updated from ... to ..." once. A session hibernated by
another version (or another build) cannot be resumed by this one: it is
renamed `HIBERNAT.OLD` and the same note says so. Nothing else is
needed; your disk images were written back before the session was
saved.

**For extra safety**, if you like to be careful:

1. In the old version, save your documents and close your programs,
   then leave GeoUltra (geos > GeoUltra > BASIC, or switch off). A
   hibernated session is not lost (it is kept as `HIBERNAT.OLD`), but
   it cannot be resumed by the new version.
2. Copy the whole `GEOULTRA` folder to your PC as a backup.
3. Replace `geoultra64.crt` and `geoultra64.cfg` in the folder you start
   GeoUltra from; copy the new manuals and samples along if you like.
4. Start the new `geoultra64.crt`. The info box (geos > GeoUltra >
   GeoUltra info) shows the new version.

**If GeoUltra does not start normally after an upgrade**, hold **CTRL**
while it starts (see "Starting"): a safe start with the defaults, from
which you can repair the settings. If that does not help either, please
report it as an issue on GitHub (github.com/xahmol/geoultra/issues)
and keep the `GEOULTRA` folder as it is, so the problem can be
replayed.

**From 0.9.6 Beta 7 to 0.9.7 Release Candidate 1:** replace the two files;
a session hibernated by Beta 7 is kept as `HIBERNAT.OLD`. In the desktop a
file's info is now **C=D**; **C=I** chooses the input driver. For another
language, or for GUlliver and GUru, copy the files you want from the download
too: see "Language packs" and the GUlliver and GUru manual.

**From 0.9.5 Beta 6 to 0.9.6 Beta 7:** nothing to do beyond replacing the
two files; a session hibernated by Beta 6 is kept as `HIBERNAT.OLD`.
GeoUltra now finds its folder on every USB device of the Ultimate, also
behind a hub. If you have a second `GEOULTRA` folder on such a device,
choose the right one in Settings (or with `home=`).

**From 0.9.4 Beta 5 to 0.9.5 Beta 6:** nothing to do beyond replacing the
two files; a session hibernated by Beta 5 is kept as `HIBERNAT.OLD`. If
the clock is an hour or more off, look at Settings > System > Time: with
a time server the time zone and summer time set there count; "from the
Ultimate" follows the Ultimate's own clock.

**From 0.9.3 Beta 4 or 4a to 0.9.4 Beta 5:** nothing to do beyond
replacing the two files; a session hibernated by the older version is
kept as `HIBERNAT.OLD`. What Beta 4 and 4a skipped at the start on an
Ultimate happens again: the drives in `MOUNTS.INI` are mounted, the
auto-exec programs run, the system fonts and the serial numbers from
Settings are used. If `MOUNTS.INI` or the Start page lists something you
no longer want, change it after the first start.

**DNP drives you copied to from drive E** (with the desktop or gush, any
version before 0.9.4 Beta 5): run **disk > validate** on them in the new
version before you write anything else to them. Those files' blocks were
still marked as free, and a file written later could take them; validate
marks them as used. A file that was overwritten already has to be copied
again.

**From 0.9.2 Beta 3 to 0.9.3 Beta 4:** the area for programs' own REU
and the print queue grows from 4 MB to 6 MB, so the drives have 7.3 MB
instead of 9.3 MB (see "The REU: its layout and settings"). If your
mounted images take more than 7.3 MB together (a large DNP), the image
that does not fit is not mounted: set Settings > Storage > REU to 4 MB
for Beta 3's split, then start GeoUltra again.

The release notes of each version say what changed and whether anything
more is needed for that upgrade.

## Starting

![The desktop after the start: the drives, the Ultimate's roots, a favourite and the recent documents in the sidebar.](../images/start.png)

*The desktop after the start: the drives, the Ultimate's roots, a favourite and the recent documents in the sidebar.*

In the Ultimate's file browser, select `geoultra64.crt` and run it. The
firmware then loads `geoultra64.cfg` with it: REU 16 MB, the Command
Interface, the turbo registers, the printer emulation (Epson FX-80 on
device 4). These settings apply to this session only; your saved
Ultimate settings stay as they were.

**With an Ultimate II+ or II+L** you can use the `geoultra64.cfg` from the
folder `ultimate2` instead; it takes the other one's place. It also switches
on "PHI2 edge recovery" (the Ultimate's menu, C64 and Cartridge Settings).
On a C128 this cured copies in the REU that skipped a byte, so that GeoUltra128
hung now and then. Try it when GeoUltra hangs, above all on a C128 in C64
mode. It has not been tried on a C64 yet, nor with a II+L and a released
firmware: if it makes things worse there, switch it off again.

You can also make GeoUltra the Ultimate's start-up cartridge. The
`.cfg` is not loaded then, so set the REU to 16 MB and enable the
Command Interface in the Ultimate's own menu and save them. Without an
REU the start screen says "No REU found: enable the REU (16 MB)".

The start picture stays until the desktop appears; its status line says
what GeoUltra is doing (waiting for the Ultimate's drives, mounting the
disk images, loading a hibernated session, setting the clock). Keys held while it starts:

- **SHIFT**: the auto-exec programs are not run (see "Settings",
  Start page).
- **C=**: a hibernated session is not resumed; GeoUltra starts fresh.
- **CTRL**: a safe start. This session uses the defaults: no hibernated
  session, no auto-execs, the standard turbo, no protection bypass, the
  desktop (not gush) in its default theme, and no automatic hibernation.
  Your disk images are mounted as usual and nothing on the stick is
  changed by the start itself. Use it when a setting or an upgrade keeps
  GeoUltra from starting normally: fix things in Settings (or on a PC),
  then start again without CTRL. The desktop says once that it is a safe
  start.

## Your first disk images

![A folder on the Ultimate: disk images with the mount icon at the right end of their lines.](../images/mount-icons.png)

*A folder on the Ultimate: disk images with the mount icon at the right end of their lines.*

The desktop's sidebar lists the drives A-E and the Ultimate's own
roots: every USB stick, card reader and SD card it lists (usb0, sd; a stick
behind a USB hub is usb12, for example). To put a disk image on a drive:

1. Click **usb0** (or wherever your images are) in the sidebar and
   find the image.
2. Click the **mount icon** at the right end of its line (a thin arrow
   into an open tray), or choose **mount** in its context menu (the
   right mouse button).
3. Choose the drive (A-D).

GeoUltra remembers the images in `GEOULTRA/MOUNTS.INI` and mounts them
again at every start. To start geoWrite, open the drive with your
geoWrite disk and double-click geoWrite (or a document of it).

## Serial numbers of your applications

Berkeley's applications are keyed to the serial number of the GEOS
boot disk they were installed with. When one of your GEOS 2.0 boot disk
images (with `GEOBOOT` on it) is mounted at the start, GeoUltra uses
its serial number, so applications installed under that GEOS run. If
an application refuses ("Please reboot your system using the same GEOS
disk..."), see "Serial numbers".

## Hibernation and switching off

GeoUltra writes changed disk images back to the stick by itself, a few
seconds after a program writes. When the system has been idle for a
while (set on Settings' System page), it **hibernates**: it saves the
whole session (every task, the screen, the drives) to the stick. After
a power cycle it comes back where you were. Hold **C=** while it starts
to begin fresh instead.

To switch off at once, choose **geos > GeoUltra > hibernate now**: the
drives are written back and the session is saved, and the message
"GeoUltra is saved. You can switch off now." appears. Switch off then,
or press OK to carry on. Otherwise, before switching off, wait until the
drive activity has stopped (a write-back takes a few seconds); with
hibernation on, wait until the session has been saved.

The same submenu has **reboot** (GeoUltra starts again and comes back
where you were), **reboot fresh** (it starts afresh, as with C= held;
other tasks and the saved session go: asked first) and **BASIC** (the
drives written back, then BASIC as after a power-on; asked first; a
reset brings GeoUltra back).

# The desktop

GeoUltra's desktop is what you see after the start: a file manager for
the GEOS drives and the Ultimate's file system, and the place programs
are started from. GeoUltra always starts its own desktop (or gush, see
the reference manual, "gush, the shell"); GEOS 2.0's deskTop from a mounted boot disk starts
only when GeoUltra's cannot.

## The screen

![The desktop's list view of drive A.](../images/desktop-list.png)

*The desktop's list view of drive A.*

From top to bottom:

- **The menu bar**: the menus geos (the GeoUltra submenu and the desk
  accessories; see "The menus"), file, view, go and clipboard on
  the left, the date and time on the right (unless the theme or the
  clock setting leaves them out). Everything the toolbar does is in the
  menus too. GeoUltra info shows the version with the build's time
  stamp (v0.9.0-20261120-1310: version 0.9.0, built 20 November 2026
  at 13:10); its "splash" button shows the start picture again, and
  "system" the system at a glance on one screen: the machine, its speed
  and memory, each network interface with its address, netmask, gateway
  and MAC address, the drives with their free blocks, tasks, print queue, theme, date
  and time server (as `gufetch` and `ifconfig` in gush). A key or a click
  goes back to the desktop. Drive
  E's desk accessories (GU Folder) come first after GeoUltra in the geos menu, in
  every application's too.
- **The toolbar**: buttons for the things done most (see "The
  toolbar").
- **The sidebar** on the left: the drives, the Ultimate's roots, your
  favourite folders and your recent documents.
- **The list** on the right: the title bar with the current folder's
  name, the path line, and the folder's entries; a scroll strip on the
  right edge.
- **The status line** at the bottom: how many entries there are, how
  many are selected, the free space on the drive, and the number of
  tasks.

## Moving around

- **Mouse**: a click on an entry selects it (the others no longer); C=
  and a click adds it or takes it away again; SHIFT and a click selects
  everything from the cursor to it. A double click opens the entry.
- **Keys**: cursor up and down move the cursor (C= held: the selection
  grows with it), HOME goes to the first entry, RETURN opens the entry
  under the cursor, cursor left goes up a folder; C= and cursor left or
  right go back or forward through the folders visited.
- **The hourglass**: while the desktop reads, sorts and draws a folder,
  copies or mounts, the pointer is an hourglass; the arrow comes back
  when it is done. While a folder of 32 entries or more is read, the
  status line counts them ("reading... 340"), and shows "sorting..."
  while a large one is sorted.
- **The go menu**: back, forward, up, root (all drives), home
  (GeoUltra's folder on the Ultimate), programs, system fonts, top and end.
- **Sidebar**: a click on a drive or an Ultimate root goes there; a
  click on a favourite goes to that folder (with **C=** held: "Remove
  from favourites?", Yes takes it out of the sidebar; the folder stays);
  a click on a recent document opens it. A click on a heading (Drives,
  Ultimate, Favourites, Recent) folds its section away, another one brings
  it back; the triangle before the heading shows which it is. GeoUltra
  remembers it.
- **Programs** (in the sidebar when the folder `GEOULTRA/apps` is there, and in the go menu): programs made for
  GeoUltra, each a disk image in that folder. They start from there; the image does not have to be mounted, and no
  drive has to be free. With only one image the click shows its programs at once. After copying the first image
  there, start the desktop again.
  This list ends at that folder: there is no ".." in it. To see it as an ordinary folder, go there through the
  stick in the sidebar.
- **Path line**: a click on a part of the path goes to that folder.
- **Scroll strip**: the arrows move the list a row (in the icon view a
  row of icons), a click above or below the thumb a page.

Opening an entry:

- a **folder** or **drive**: goes into it;
- a GEOS **application** or **desk accessory**: starts it; a
  **document** starts the application it belongs to with it (see
  "Programs and documents");
- a **printer driver**: makes it the printer;
- a **program file** (a plain PRG, such as a BASIC program or a game)
  on a GEOS drive: asks first, then leaves GeoUltra and runs it in
  BASIC (see "BASIC programs");
- a **disk image** on the Ultimate (`.d64`, `.d71`, `.d81`, `.dnp`):
  goes into it like a folder (see "Disk images and drives");
- any **other file on the Ultimate**: is not opened (see "Drives:
  what works where").

## Views and sorting

![The icon view (drive E, the system drive).](../images/desktop-icons.png)

*The icon view (drive E, the system drive).*

view > view chooses how the list shows the entries (the toolbar's view
button goes through them in turn):

- **list**: a small icon and the name, one entry a row;
- **icons**: a grid of large icons with the name under each. GEOS files
  show their own icon; folders, drives, plain files and disk images
  show GeoUltra's own. Icons can be coloured by type (see "Themes");
- **detailed**: the list with the size and the date (GEOS files) beside
  each name.

The list is sorted: ".." (the folder above) first, then folders and
drives, then files, each group in the chosen order; upper and lower
case count the same. There are four orders: by **name** (A to Z, the
default), by **date** (newest first), by **size** (largest first) and by
**type**, each also reversed. A fifth choice, the **disk's own order**, leaves
the list unsorted: the files as they are on the disk.

- In the detailed view, the **Size** and **Date** headings on the path
  line are buttons. Each click takes one step: sorted by that column,
  then reversed, then back to names. The heading the list is sorted by
  is **bold**; when neither is bold, the list is sorted by name.
- The small **arrow** at the right end of the path line steps through
  the current order, reversed (pointing up) and the disk's own order
  (an "=" sign), then back, in every view. Folders and ".." stay first
  in a sorted list.
- Settings' Desktop page chooses the order too ("disk": the disk's own
  order).

Folders with more than 384 entries keep the order they have on disk.

## Two panes

![Two panes: drive B on the left, drive A on the right.](../images/two-panes.png)

*Two panes: drive B on the left, drive A on the right.*

view > two panes (C=P, or the toolbar's button between view and
refresh) shows two folders side by side, the sidebar hidden. Each pane
has its own folder, list, selection, scroll strip and half of the
status line; the active pane's path line is inverted, and the menus,
keys and toolbar act on it. A click in a pane, or C=SPACE, makes it the
active one.

Each path line ends in the drive letters (the drives with an image, and
E), the pane's own drive marked; a click on one opens that drive; U
lists the Ultimate's roots. A click on the path text opens a list of
all places: the drives, the Ultimate's roots and your favourites. The
panes show the list or the icon view. The same keys and menu switch
back to one list.

Copying between the panes: **copy to other** (C=T) and **move to
other** (C=M) in the file menu and the context menu put the selection
into the other pane's folder; or copy (or cut) in one pane and paste in
the other.

## Drag and drop

Press on a selected entry and move the mouse with the button held: the
selection is dragged (its icon follows the pointer).

- Released over **the other pane**: it goes into that pane's folder.
- Released over **a folder** in the same list (not part of the
  selection): it is moved into that folder. While you drag, the folder
  or sidebar line it would go into is shown inverted.
- Released over **a drive or a favourite** in the sidebar: it goes
  into that drive's top folder or that favourite folder.
- Released over **the delete button** in the toolbar (the waste bin;
  GeoUltra has no trash can on the desktop): it is deleted, asked first
  as with the button itself. Other toolbar buttons take no drops.

On the same drive the entries are moved, to another drive copied. Hold
**C=** while releasing to copy instead of move (or move instead of
copy). Folders are taken with everything in them.

## Files and folders

![The context menu of a geoWrite document.](../images/context-menu.png)

*The context menu of a geoWrite document.*

All in the file menu, with their keys:

| Action | Key | |
| --- | --- | --- |
| open | C=O | as a double click |
| open in new task | C=W | opens the entry in a new task (see "Tasks") |
| info | C=D | name, kind, size, date and GEOS class; for a GEOS file also its icon, author (or the program that made a document) and comment |
| copy | C=C | the selected entries (or the one under the cursor) onto the clipboard |
| cut | C=X | the same, to be moved |
| paste | C=V | copies (or moves) them into the current folder; asks before replacing a file (Yes, Yes to all, No) |
| delete | DEL | asks first; a folder with things in it asks once more |
| rename | C=R | |
| new folder | C=N | on drives with folders (native drives, 1581 partitions, the Ultimate) |
| select all | C=A | every entry but ".." |
| favourite | C=F | the current (or selected) folder into the sidebar's favourites (up to 4; the oldest goes) |

Folders are copied, moved and deleted with everything in them. A long
copy shows its progress on the status line; RUN/STOP stops it. A folder
on the stick may hold hidden files, whose names start with a period
(a Mac leaves `.DS_Store`, `._name` and `.Trashes` on a stick): the
Ultimate never lists them, so the desktop does not show them either.
Deleting such a folder asks "Delete hidden files too?": Yes deletes them
with the folder ("Yes to all": for the rest of this delete), No leaves
the folder as it is.

**The right mouse button** opens a context menu at the pointer with
open, copy, cut, paste, rename, delete, info, favourite, new folder,
**other pane >** and **disk >**. An item with ">" opens a second box
beside the menu when clicked: other pane > has copy and move to the
other pane; disk > has validate and, on a DNP drive, fit to files and
size... (see "Checking a disk" and "A DNP drive's size").
Over an entry that is not selected yet, it selects that entry first. A
click outside the menu, RUN/STOP, ESC or the right button again closes
it. (On a 1351 the right button is the one GEOS programs do not use;
the Ultimate 64's USB mouse works as one.) Some entries get an item of
their own as the menu's first or second item: **mount** on a disk
image, **use as printer** on a printer driver, **make PostScript** on a
geoWrite document, **install as system font** on a font.

**The mouse wheel** scrolls GeoUltra's own lists, a row a click (the
icon view: a row of icons): the desktop's list (with two panes, the pane in
use), the file boxes, also when an old program opens them, and the lists
in Settings. The selection stays where it was. It works with the Ultimate
64's USB mouse in the mode "Mouse + Wheel" (firmware 3.15a or newer; with
3.16 the pointer no longer jumps when you turn the wheel), and with a
MouSTer or MicroMys in control port 1. A MouSTer needs `mode=mouse` and
`type=c1351` in its `MOUSTER.INI`. With the USB mouse the Ultimate decides
how many rows a click is: "Mouse Wheel Sensitivity" in its U64 Specific
Settings, 8 unless you change it; 1 is a row a click. In geoWrite 2 and geoWrite 128 it
scrolls the text, a line a click, and in gush it brings back earlier lines.
The text in other programs does not scroll with it. Settings > Look > Pointer >
Wheel switches it off.

**Without a mouse:** hold CTRL, and the cursor keys move the pointer (on the
C64 with SHIFT for up and left); CTRL + RETURN is the left button, held as
long as the key. This works in the desktop and in GEOS programs, next to a
mouse too. The cursor keys and RETURN without CTRL do what they always did.
Pictures are not easily drawn this way: a program that follows the mouse
by itself while the button is held does not see the keys.

**Another mouse, or a joystick:** C=I in the desktop opens a list of input
drivers, as in GEOS 2.0: the 1351 mouse (and what works like one), a joystick
in either port, and the NEOS mouse in port 1. A star marks the one in use. Click one, or
choose with the cursor keys and RETURN; it works at once and is kept for the
next start. RUN/STOP closes the list. If a NEOS mouse does not answer, the
1351's driver is put back. Drivers written for GeoUltra
(`NAME.gud`) go into the folder `GEOULTRA/drivers` (`GEOULTRA128/drivers` on
the C128) and are in the list too, the first seven; GEOS 2.0's input drivers do not work. A
safe start (CTRL) always uses the 1351's.

**In the sidebar** the right button opens a menu for the line under the
pointer, with only the items that apply there:

| Line | Items |
|---|---|
| a drive A-D | open, open in other pane, info (the image's path, the drive's size and free space), mount selected (when a disk image is selected in the list: it goes onto this drive), unmount... (asks first), validate disk; on a DNP drive also fit to files and size... |
| drive E | open, open in other pane |
| an Ultimate root (usb0, sd ...) | open, open in other pane, remove stick... (as geos > GeoUltra > remove stick) |
| a favourite | open, open in other pane, move up, move down, remove from list |
| a recent document | open, go to its folder, remove from list, clear list... (asks first) |

"Open in other pane" switches two panes on: the folder shown stays left,
the other one opens right. "Remove from list" leaves the folder or
document itself alone.

## Checking a disk

**geos > GeoUltra > validate disk** checks the disk of the drive whose
folder is shown; **disk > validate** in the context menu does the same,
or, in the list of all drives, checks the drive under the pointer.
Every block the disk uses is followed (the same check as gush's
`validate`); the pointer is an hourglass meanwhile. The check follows
the design and error reports of **Super Validate 64/128** by Paul B.
Murdaugh (ReRUN, March/April 1992), with his kind permission. A
dialog then shows the files and blocks found and how many blocks the
BAM, written anew, freed or took; or, when something is wrong, the
file, the part that is bad, what is wrong with which block and the
block before it, and the disk is left as it was. Drive E and the
Ultimate's own folders cannot be checked.

## A DNP drive's size

A drive holding a DNP image can be made larger or smaller while GeoUltra
runs, in the context menu's **disk >** box (the drive of the folder
shown, or in the list of all drives the drive under the pointer):

- **fit to files** makes it as small as its files allow: up to the last
  track that holds a block of a file (files are not moved, so a free
  track before that one stays);
- **size...** opens a dialog with the drive's tracks now and the new
  size (tracks and KB): **-** and **+** change it by a track (2 to 255
  tracks, 64 KB each), OK makes it, Cancel leaves the drive.

The drive's changes are written back first, then the image is loaded
again at its new size (the pointer is an hourglass meanwhile); MOUNTS.INI
keeps the size (`,tracks=N`), and the file on the Ultimate gets it at the
next write-back. When the REU has no room for a larger drive, a dialog
says so and the drive stays as it was. gush's `resize` does the same
with any size (`resize -t 40 /d`, or `resize /d` to fit; the reference
manual), and Settings > Storage > Drives has "resize" too.

When a copy, a move or a paste finds a DNP drive full, it asks "Drive D
is full. Make it 16 tracks larger?": Yes makes it 16 tracks (1 MB)
larger and copies the file then (asked again if it still does not fit),
No leaves it out with "disk full". gush's `cp` and `mv` ask the same:
"add 16 tracks to the full drive /d? (y/n/a)" (`-f`, or an "a" before: the first time without
asking; a drive that fills up again is asked about). The drive gush runs
from is not made larger. Nothing of the file is written before the room is there.

## The menus

The menu bar's menus, left to right. A key after an item works without
opening the menu (C= is the Commodore key). Everything the toolbar and
the context menu do is in these menus too.

![The geos menu with its GeoUltra submenu.](../images/menu-geos.png)

*The geos menu with its GeoUltra submenu.*

**geos**: the first line, **GeoUltra**, opens GeoUltra's own submenu;
the desk accessories follow (drive E's first, then those of the drives
A-D).

| geos > GeoUltra | |
| --- | --- |
| GeoUltra info | the version and its build date; "system" the system at a glance (machine, network, drives), "splash" the start picture |
| settings | GeoUltra Settings (see "Settings") |
| gush (C=G) | the shell (the reference manual, "gush, the shell") |
| validate disk | checks the disk of the folder shown and writes its BAM anew (see "Checking a disk") |
| print queue | the print queue's window (see "The print queue") |
| hibernate now | drives written back, the session saved: "You can switch off now"; OK carries on |
| remove stick | drives written back, the session saved, then a box until the stick is back (see "Sticks, the SD card and removing a stick") |
| reboot | GeoUltra starts again and comes back where you were |
| reboot fresh | starts afresh, as with C= held; other tasks and the saved session go (asked first) |
| BASIC | drives written back, then BASIC as after a power-on (asked first); a reset brings GeoUltra back |

![The file menu.](../images/menu-file.png)

*The file menu.*

| file | |
| --- | --- |
| open (C=O) | opens the selected entry, as a double click |
| open in new task (C=W) | starts the program (or a document's program) in a task of its own |
| info (C=D) | the entry's information: type, size, dates, its GEOS file header's details |
| copy (C=C), cut (C=X), paste (C=V) | the selection to GeoUltra's clipboard and back (see "Clipboard") |
| copy to other (C=T), move to other (C=M) | the selection to the other pane (two panes) |
| delete (DEL) | deletes the selection (asked first, see Settings' Desktop page) |
| rename (C=R) | a new name for the selected entry |
| new folder (C=N) | a folder in the current one (on drives with folders) |
| select all (C=A) | every entry in the list |
| favourite (C=F) | the current folder to the sidebar's favourites |

![The view menu.](../images/menu-view.png)

*The view menu.*

| view | |
| --- | --- |
| theme | the themes; "*" marks the one in use; a click uses another |
| view | list, icons or detailed (sizes and dates) |
| clock | the menu bar's clock on or off (24 or 12 hours: Settings > System > Language) |
| toolbar | two lines, one line, or off |
| two panes (C=P) | one list or two side by side |
| refresh | reads the current folder again |

![view > view.](../images/menu-view-view.png) ![view > theme.](../images/menu-view-theme.png)

*view > view and view > theme: "\*" marks the choice in use.*

![The go menu.](../images/menu-go.png)

*The go menu.*

| go | |
| --- | --- |
| back, forward | the folders visited before and after |
| up | the folder above |
| root / | all drives and the Ultimate's roots |
| home | GeoUltra's folder on the Ultimate (GEOULTRA) |
| programs | the programs in `GEOULTRA/apps` (see "Moving around") |
| system fonts | the installed system fonts (see "System fonts") |
| top, end | the list's first or last entry |

![The clipboard menu.](../images/menu-clipboard.png)

*The clipboard menu.*

| clipboard | |
| --- | --- |
| show | what the clipboard holds |
| save as file | the clipboard's text or picture as a file in the current folder |
| clear | empties the clipboard |

## The toolbar

Under the menu bar, in five groups:

| Buttons | |
| --- | --- |
| back, forward, up, root | the folders visited before and after (the last 16), the folder above, `/` (all drives) |
| top, end | the first and the last entry |
| view, two panes, refresh | the next view; one list or two panes; the folder read again |
| new folder, info, select all, copy, paste, delete | as in the file menu |
| settings, gush | GeoUltra Settings, GeoUltra's shell |

view > toolbar sets its height: **two lines** (framed buttons, the
default), **one line** (the icons alone) or **off**.

## Clipboard

GEOS programs keep what you cut or copy in scrap files ("Text  Scrap",
"Photo Scrap"). GeoUltra keeps them in one place for all drives and
tasks, so you can copy in a program on one drive and paste in another
program on another drive. The clipboard menu:

- **show**: the text's size and first characters, the picture's size
  and the picture itself (when it is not too large), and how many other
  scraps there are;
- **save as file**: each scrap saved as a file in the folder shown (on
  drive A-D), under a name you give;
- **clear**: after asking, the clipboard emptied.

# Disk images and drives

## Drives A to E

Drives A to D hold disk images from the Ultimate. While mounted, an
image is kept whole in the REU, and changes are written back to the
image file a few seconds after a program writes (and before a program
or GeoUltra ends). The mouse pointer is an hourglass while an image is
written back, while its backup copy is made (below) and while the
session is saved.

### The backup copy

GeoUltra writes changes straight into your image files on the stick or
SD card, which for most people are the only copies. So before the
first write to an image after it was mounted, GeoUltra copies the whole
file into `GEOULTRA/BACKUP/`, under its own name (replacing the copy
from the time before). If the image is damaged later in that session,
by a program that writes nonsense, a power cut while it is written, or
a fault in GeoUltra (this is a test version before 1.0), the copy in `BACKUP/` is the image
as it was when you started: copy it back over the damaged one on a PC.

The copy costs time, once per image per start, at its first save.
During that time the pointer is an hourglass and the program does not
react. The C64's speed (the U64's turbo) makes no difference: the copy
is made by the Ultimate itself, file to file on the stick, while the C64
only waits for it to finish. Measured on an Ultimate 64 Elite II
(firmware 3.15a, a USB stick; the same at 1 MHz and at 64 MHz), the time
the pointer stays an hourglass after a save:

| Image | First save, with the copy | First save without the copy, and every later save |
| --- | --- | --- |
| D64 (170 KB) | about 1.5 s | about 0.3 s |
| D81 (800 KB) | about 2.5 s | about 0.4 s |
| DNP, 2 MB | about 3.5 s | about 0.5 s |
| DNP, 8 MB | about 13 s | up to about 1 s |
| DNP, 16 MB | about 25-28 s (estimated, not measured) | about 1 s |

So the copy adds about 1.5 seconds per MB of image; an SD card or
another stick may be faster or slower. It also takes room on the stick:
one copy of every image you write to.

Settings > Programs > Compatibility > **Backup copy** has three choices
(the `backup=` key in `SETTINGS.INI`'s `[system]` section):

| Choice | Key | Copied | For |
| --- | --- | --- | --- |
| **none** | `backup=off` | nothing | the fastest first save; only if you keep your own copies of every image (a copy of the `GEOULTRA` folder and your images on a PC) |
| **small images** (the default) | no key | every D64, D71 and D81, a DNP up to 2 MB | a safety net where it costs at most about 3.5 seconds once per image per start; large DNPs are left to your own copies |
| **all** | `backup=all` | every image, also large DNPs | the most protection; accept a wait of about 13 seconds (8 MB) to half a minute (16 MB) at the first save to a large DNP after every start |

Whichever you choose, keep copies of images that matter to you
elsewhere too: `BACKUP/` holds only the state at the start of the last
session, and it is on the same stick as the images themselves.

Drive E is GeoUltra's system drive inside the cartridge: the desktop,
Settings, gush, GU PostScript, GU Folder, GU System, GU Place Box (the box in
which programs ask for a place and a name), the GU fonts and printer drivers. It cannot be written to.

## Mounting and unmounting

![Mounting an image: the drive asked.](../images/mount-dialog.png)

*Mounting an image: the drive asked.*

- **Mount**: the mount icon at the right end of an image's line, or
  **mount** in its context menu; then choose the drive.
- **Unmount**: the eject icon on a drive's line in the sidebar (after
  writing it back).
- **Settings' Drives page** does the same and more (see "Settings").
- At the start, the images in `GEOULTRA/MOUNTS.INI` are mounted
  (`A=/USB0/GEOS/apps.d81`, one line per drive). Mounting and
  unmounting keep this file up to date.
- **Do not replace a mounted image** on the stick or SD card from a PC
  (FTP, the Ultimate's file browser) while GeoUltra runs: GeoUltra
  works on its own copy in the REU and writes the changed blocks back
  into the file, which would then mix the old disk with the new one.
  Unmount the image first, or switch off and copy before starting
  GeoUltra again.

## Sticks, the SD card and removing a stick

**Where GeoUltra keeps what.** Its home folder `GEOULTRA` (settings,
mount list, hibernated session, the backup copies of images, the PDF
and PostScript prints in `GEOULTRA/print`; see the reference manual, "Files on the stick")
is on the first of `/USB0`, `/USB1`, `/USB2`, sticks behind a USB hub or in a
card reader (such as `/USB12`) and `/SD` (the SD card: Ultimate 64
and C64 Ultimate) that **already has one**. When none has one, the
desktop asks "No GEOULTRA folder found. Make a new one?": **Yes**
makes it on the first of them that is present and starts GeoUltra
again; **No** carries on without one (no settings, no mounted images),
so you can put the right stick in and reboot. Disk images can be on any
of them; a mounted image's changes are written
back to the device the image is on, its backup copy goes to the home
folder.

**With two sticks**, check where the home folder is: with both sticks
in at the first start it is on `/USB0`. To keep it on the stick that
stays in, either move the whole `GEOULTRA` folder there on a PC and
leave no `GEOULTRA` folder on a device searched earlier (`/USB0` is
searched first), or, when both have one, choose that device under
**Home** on Settings' Start page (System group; a device behind a hub stands
there in the place of a `usb` one that is not there). From the next fresh
start GeoUltra then takes the folder on that device, with its own
settings, mount list and session. The choice is kept in the first
device's `SETTINGS.INI`, so set it there; choosing **first** later,
on the other device, goes back. If the chosen device has no
`GEOULTRA` folder at the start (the stick not in), GeoUltra stays
with the first one.

**After switching on**, a stick is ready some seconds later than the SD
card. GeoUltra waits up to 10 seconds for the device chosen as home, and up
to 5 for a stick when it finds a home folder on the SD card and none was
chosen. If you use only the SD card, choose it as home in Settings: then
there is no wait.

**If the stick with the home folder is missing at the start**,
GeoUltra finds no home folder and asks before it makes one (above):
answer **No**, put the stick in and choose **geos > GeoUltra >
reboot**. (Up to 0.9.2 it made a new, empty one without asking, so the
settings seemed gone; if such an extra folder is left from then,
delete it.)

**Removing a stick while GeoUltra runs.** The mounted drives keep
working (each image is held whole in the REU), but a stick pulled while
GeoUltra writes to it (a write-back, a session save, a print) can leave
a file half written. To remove one safely:

1. choose **geos > GeoUltra > remove stick**: all drives are written
   back and the session saved, then a box says "You can remove the
   stick". GeoUltra waits there;
2. pull the stick, change it on the PC, put it back **in the same
   port** (the Ultimate names a stick by its port);
3. click **OK**: GeoUltra checks that its home folder is there again
   (if not, it says "The stick is not back yet" and waits again), then
   carries on;
4. mount new images from the desktop or Settings' Drives page.

**A stick pulled without "remove stick"**: changes to a drive whose
image is on it stay in the REU, and GeoUltra tries again every few
seconds. Meanwhile the desktop's status line says "Drive A not written
back: stick missing?"; put the stick back in the same port and the
warning goes once the changes are written. Never switch off while that
warning shows: the changes are only in the REU.

**Adding images without removing anything:** with FTP switched on in
the Ultimate's network settings, copy new images onto the stick or SD
card from a PC while GeoUltra runs, then mount them. Only never
overwrite an image that is mounted (see above).

## Going into an image without mounting it

Opening (double click, RETURN) an image on the Ultimate goes into it
like a folder, without mounting it: its files are listed, and they can
be copied in and out, renamed and deleted; changes are written to the
image file straight away. `..` leaves it again. It needs:

- to copy in or out, rename or delete: an **empty drive letter** (A-D), which the image
  borrows for a moment for each step. To look into it, none has to be empty;
- **room in the REU** for the whole image (a D81 13 banks of 64 KB, a
  DNP one per track), beside the mounted drives;
- the image **not mounted**: a mounted one is opened through its drive.

A document inside an image that is not mounted cannot be opened from
there: the desktop asks "Not mounted. Mount it?"; Yes shows the drive
dialogue, and after mounting the document opens from that drive. The
same question comes for a document in the Recent list whose image has
been unmounted since. Programs inside an image are started after
mounting it.

## Drives: what works where

| Kind of drive | What it is | Programs and documents | Folders | Writing |
| --- | --- | --- | --- | --- |
| A-D: D64, D71 | a 1541 or 1571 disk image | start and open | no | yes |
| A-D: D81 | a 1581 disk image | start and open | 1581 partitions act as folders | yes |
| A-D: DNP | a native (CMD) disk image (up to 16 MB as a format; the REU holds 7.3 MB for all mounted drives together, see "The REU: its layout and settings") | start and open | yes, nested | yes |
| E | GeoUltra's system drive in the cartridge | start | yes | no |
| usb0, usb1, usb2, sd; behind a USB hub usb12 and so on | the Ultimate's own file system | **not** started or opened | yes | yes |

In practice:

- **GEOS programs and documents only work on drives A-E.** On the
  Ultimate's file system a GEOS file is kept in CVT form (one file
  holding the whole GEOS file); opening it there shows "Not opened
  here". Copy it to one of the drives A-D first.
- **Copying between them converts.** A GEOS file copied onto the
  Ultimate becomes `name.cvt`; a `.cvt` copied onto a GEOS drive becomes
  the GEOS file again. Plain CBM files get `.prg`, `.seq` or `.usr` on
  the Ultimate and lose it again on the way back.
- **Sizes**: the Ultimate's listings give no sizes, so the detailed
  view leaves them empty for files there; Info shows a file's size.
- **Real disk drives** on the serial bus are not supported yet.

# Programs and documents

## Opening documents

A double click on a document starts the program it was made with, with
the document open. When several versions of that program are found,
the **newest** is started (geoWrite 2.1 rather than geoWrite 1.x on an
old work disk; geoWrite 2.1 then offers to convert an older document).
The desktop looks in the document's folder, then on each drive A-D in
its root folder and the folders directly below it.

Some programs, geoWrite 2.1 among them, only find a document they are
started with on drive A or B. For a document on C or D, the desktop
therefore swaps drive B and the document's drive while the program
runs and swaps them back when the program ends.

A program's own file box (its Open dialogue) lists every matching file
of the folder, not only the first 15 as in GEOS 2.0 (up to 1700; a
large folder shows a count while it is read). Folders come first, then
the files sorted by name, upper and lower case alike. The box is taller
than GEOS 2.0's: 8 names instead of 5, and below them the selected
file's size and date. The program's own buttons stay where they were;
the box keeps GEOS 2.0's 5 names when the program has placed something
under the list or the dialogue sits too low on the screen. The arrows
under the list have six parts: the top, a page up, a row up, a row
down, a page down, the end (a page is the names the box shows); all but
the top and the end keep moving while you hold the button.

With the keyboard: type a name's first letters (up to three, each
within a second of the one before; upper or lower case alike) and the
first name that starts with them is selected; cursor up and down move
one name; RETURN opens a folder, or on a file presses the box's OK (or
its Open when it has no OK), DEL goes up a folder. A program with its own keys in the box keeps
them.

Both are set on the File boxes page of Settings (in the Programs group):
"Size: 8 names / 5 names" and "Order: by name / as on disk"
(`boxrows=5` and `boxsort=off` in `[system]` of SETTINGS.INI), from the
next fresh start.

In a program's own file box, small drive letters A-D appear in the
bottom strip for the drives that have an image; a click on a letter
switches to that drive. They appear when the program asks for drive
buttons, as versions made for MegaPatch 3 do, and in the original
programs GeoUltra knows: geoWrite 2.x, geoPaint 2.0, geoCalc, geoFile,
geoChart, geoMerge, geoSpell and geoPublish 1.0, English and German. For these GeoUltra changes
the program's own drive switch in memory when it loads (the file on
disk stays as it is), so a letter does what the program's own **Drive**
button (German: **Lf-werk**) does, and that button now steps through
all drives with an image, A, B, C, D and round, instead of only A and
B. The "On disk" name follows the drive. Tested in VICE with geoWrite
2.1 (English and German) and geoPaint 2.0. A version made for MegaPatch
3 has no drive switch of its own: its button is **Disk**, which reads
the current drive again, and you change drives with the letters (found
on the U64 with a MegaPatch geoWrite 2.1). Other programs keep their
box without letters: they open the chosen name on the drive they think
is theirs, and a letter could make them open, or later save over, a
file of the same name on another drive.

The box that asks for the name of a **new** document ("Create") has the
letters in these programs too, under the name. On a drive with folders
(a DNP) there is also a button **folder**: it shows the folders,
**Open** goes into one (".." goes out), and **OK** comes back to the
name; the document is then made there. Choose the drive and folder
first and type the name after that. Seen in VICE with geoWrite 2.1 and
geoPaint 2.0, on the C128 with geoPaint 2.0 in 40 columns.

Photo Manager 2.1 and Text Manager 2.1 have no drive button of their own:
they use the drive they were started from. Their file box has the letters
too. A letter shows that drive's albums in the same box, and the accessory
works on that drive from then on (**Create** makes a new album there).
When you quit it, the drive from before is current again.

When a program is started with a document on C or D (a double click on
the desktop), that drive takes B's place until you return to the
desktop (see above).

German versions of geoWrite 2.1, geoPaint 2.0, geoCalc 1.0, geoFile
1.4, geoChart 1.0/1.1 and geoMerge 2.0/2.1 can be patched for four
drives with Werner Weicht's "4 Laufwerke für GEOS" (1996, free for
many years; applied with Falk Rehwagen's Patch System to an installed
copy). The patched programs' Drive button steps through the drives
that have an image (A, B, C, D; an empty drive is skipped), and their
file box shows the current drive's letter ("Lf-wrk C:"). GeoUltra
adds its drive letters to these boxes too: a letter does what the
Lf-werk button would do, straight to that drive, and the Lf-werk
button keeps working (changed in memory as the program loads). Tested
in VICE: geoWrite V2.2 and geoPaint (letters, Lf-werk, a document from
drive C), geoMerge, geoCalc, geoFile and geoChart (recognised at the
start); geoWrite's Lf-werk button also on an Ultimate 64. Weicht's notes say that starting a
program with a document still works only from A or B; GeoUltra's swap
covers C and D there. geoPublish could not be patched this way;
Werner later adapted it for four drives in its MegaPatch 3 version,
which asks for drive buttons and so gets GeoUltra's drive letters.

## BASIC programs

A program file (PRG) on a GEOS drive, such as a BASIC program, a game
or a tool, runs in BASIC: open it on the desktop, or type its name in
gush. GeoUltra asks first, then writes its drives back, saves the
session, loads the program from its drive and starts it: `RUN` for a
program that loads at $0801 (BASIC programs, and most games with a
`SYS` line), otherwise it is loaded and you type its `SYS` yourself.
A reset (or RESTORE) brings GeoUltra back, with its session.

- Programs that load between $0801 and $9FFF are loaded from the GEOS
  drive; others are left to the serial bus, as on GEOS 2.0.
- The boot files of other GEOS systems (GEOS 2.0's GEOS, GEOBOOT and
  RBOOT, Wheels, MegaPatch3, GDOS64) are refused with a message: they
  would replace GeoUltra and could overwrite its data in the REU.
- Programs that load more files later look for them on the serial bus
  (drive 8), where GeoUltra's drives are not.
- On an Ultimate 64 with JiffyDOS as its kernal ROM, `RUN` is not typed
  automatically yet: the program is loaded, type `RUN` (or its `SYS`)
  yourself.

## Tasks

![The task list (C= + RUN/STOP).](../images/task-list.png)

*The task list (C= + RUN/STOP).*

GeoUltra can keep several programs running, each in its own task, and
switch between them.

- **C= + RUN/STOP**, in the desktop or in any application, opens the
  task list: each running task (the current one with a "*"), **new
  task** (the current one is kept as it is and a fresh desktop starts)
  and **close task** (the current one ends; the last one stays). With up
  to four tasks also **hibernate now**, **reboot** (both keep all tasks)
  and **reboot fresh** (drops them, after a question), as in geos >
  GeoUltra.
  Cursor keys and RETURN, or a click, choose; RUN/STOP or a click
  outside closes the list.
- The status line shows the number of tasks at its right end; a click
  there opens the same list.
- **open in new task** (C=W) opens the entry under the cursor in a new
  task, while this one waits as it is.

Each task keeps its own memory in the REU, and hibernation keeps them
all. A document open in one task is saved when you leave that task and
cannot be opened, deleted, renamed or moved in another task until it is
closed ("It is open in another task."). The number of task slots is
set on Settings' Tasks page (Storage).

## Programs made for Wheels

Some programs were written for Wheels 64, a later system, and use parts of
it that GEOS 2.0 does not have. For the programs in this list GeoUltra (the
C64 version) offers the parts they use, by itself: there is nothing to
set, and every other program sees GEOS 2.0 as before.

| Program | Tried |
| --- | --- |
| **geoPublish 1.1** (Todd Elliott's version for Wheels) | starting, a new document, quitting, a second task beside it, hibernation (in VICE) |
| **PostPrint II** B4.0 (Maurice Randall) | a geoPublish document printed to a PostScript file, in VICE and on the Ultimate 64: the same file as on Wheels 64 4.4; a geoWrite document of five pages and a geoPaint picture (in VICE); hibernation |

Berkeley's geoPublish 1.0 has the same internal name, so it gets these
parts too; it starts and makes a document as before.

Not tried yet: PostPrint's own layouts and printing straight to a printer.
Its icons GEOWRITE and GEOPAINT start those programs, when they are on a
drive; their documents are printed with PRINT. Other programs for Wheels may
not run, and programs that ask for a SuperCPU, as PostPrint III
does, are not supported. The programs are not part of GeoUltra; use your
own copies.

To make a PostScript file with PostPrint II:

1. Choose **PRINT**, then **Select**, the kind (a geoPublish or geoWrite
   document, a geoPaint page), and the document on its drive. A geoPublish
   document can have its text in files of its own; they must be on the
   same disk.
2. Set **Output source** to **disk file** and choose **OK**.
3. Choose plain ASCII, the drive, and type a name.

The file is then on that GEOS drive. A PC makes a PDF of it with `ps2pdf`.
Text in a font with a LaserWriter ID, such as the GU fonts on drive E, is
written as text; other fonts go in as pictures.

## Desk accessories

Desk accessories (geoDex, Calculator, ...) on the current drive and on
drive E appear in the geos menu of the desktop and of every
application. **GU Folder**, on drive E, is GeoUltra's own: a small file
box from inside any application, with a button for gush.

# Settings

![GeoUltra Settings, the Desktop page.](../images/settings-desktop.png)

*GeoUltra Settings, the Desktop page.*

**GeoUltra Settings** (geos > GeoUltra > settings, or the toolbar's settings
button) changes GeoUltra's settings without editing files: the groups
on the left (Look, System, Storage, Printing, Programs), the open
group's pages as tabs in the title bar, the page below them, and three
buttons: **OK**
(save and leave), **Cancel** (leave; it asks when something was
changed) and **Save** (save and stay). Most settings take effect when
the desktop starts again (after OK); those read at the cold start say
so on their page.

| Page (group) | What it sets |
| ------- | ------------------------------- |
| **Desktop** (Look) | the view, toolbar, clock and two panes; the sort order (name, date, size, type, or disk: the disk's own order); what happens when a copied file is already there (ask, replace, skip, or replace only an older one); whether deleting asks first; icon colours by type |
| **Theme** (Look) | edits the themes (see "Themes"): choose one with - and +, "use" makes it the desktop's, "copy" starts a new one from it; each part of the screen's style, ink and paper, with a preview; on the Ultimate 64 the palette (the 16 colours themselves) |
| **System** (System) | the turbo (full speed, off, or a step chosen with - and +, shown in MHz; it changes at once; "not available here" on a machine without it, such as an Ultimate II+, and on an Ultimate 64 whose "Turbo Control" is off in the Ultimate's menu; `geoultra64.cfg` sets it to "U64 Turbo Registers"); the programs that must run at 1 MHz (add, remove); how long the system waits without input before it hibernates (off, 15 s, 30 s, 1 min, 5 min); **defaults**: every setting back to its default (the serial numbers, the favourites and the version stay; the old file is kept as `SETTINGS.OLD`; start GeoUltra again for all of them to apply) |
| **Time** (System) | where the time comes from. **from the Ultimate** (the default): the Ultimate's own clock, with the time zone set in its menu. Or a time server from the list, or one you type: GeoUltra asks it at every start, and the **time zone** (in quarter hours) and **summer time** (the EU's rule, or off) set here count; a server sends UTC, so set both, or the clock is an hour or more off. **now** sets the clock at once. The date and time can also be set by hand |
| **Drives** (Storage) | drives A-D with their images: "choose" browses the Ultimate for an image and mounts it, "none" unmounts it; long names on or off per drive; a DNP's size with "resize"; "new image" makes an empty D64, D71, D81 or DNP, in the folder last used or one picked with "choose folder" |
| **REU** (Storage) | how the 16 MB are used (a cell per 64 KB: the system, each drive, the tasks' own REU, the print queue, free); **Area**: the part of the REU for programs' own REU and the print queue, 4 to 8 MB (6 by default; the drives get the rest, shown beside it); **Queue**: the print queue's part that programs never borrow, 128 KB to 2 MB (1 MB by default). Taken at the next start (see "The REU: its layout and settings") |
| **Tasks** (Storage) | **Tasks**: how many programs can run at once, 1 to 8 (4); **Own REU**: the REU each task's programs see as their own, 512 KB to 4 MB (512 KB); **At most**: the REU a program may use in all, borrowing free REU while it runs, 512 KB to 4 MB (2 MB). The tasks' own REU and the queue's part must fit the area. Taken at the next start |
| **Pointer** (Look) | the mouse pointer: a classic arrow, a large arrow, a hand or a crosshair, and its colour. **Own**: - and + go through pointers of your own, small text files in the folder `POINTERS` of GeoUltra's folder (up to 16, a name of at most 15 characters that starts with a letter), made from a picture with `mkpointer` ([tools manual](TOOLS_MANUAL.md#mkpointer-a-mouse-pointer-of-your-own)) or by hand. A file's own colour is taken over when you choose it; a file that is no pointer is passed over. A pointer drawn in GEOS 2.0's Preference Manager, or a program's own pointer, shows instead while it is set (until the next start, or the next choice here). **Wheel**: the mouse wheel, on or off (GeoUltra's lists, gush, geoWrite 2) |
| **Start** (System) | the auto-exec programs the cold start runs before the desktop, in order (add from the drives, remove, up, down). Holding SHIFT at power-on skips them. Below the list, **Home**: the device whose `GEOULTRA` folder is the home folder (see "Sticks, the SD card and removing a stick") |
| **Printing** (Printing) | the printer (see "Printing"); the serial bus timing (standard, fast); the fonts in programs' lists (all, or system only); GU PostScript's paper and look |
| **Language** (System) | **GeoUltra**: GeoUltra's own language, **English** or **Deutsch** (German): the desktop, Settings, gush, GU PostScript, GU Folder and the messages; also the languages whose pack is in the folder `lang` of your GEOULTRA folder (see "Language packs"). Choosing it also sets the other four rows as that language has them; change any of them afterwards as you like. **Programs**: the character set of programs, **English** or **Deutsch** (German GEOS programs: the German keyboard, and the system font with ä ö ü ß Ä Ö Ü § where German GEOS has them); **Dates**: how GeoUltra writes a date (12 Nov 1986, 12.11.1986, 1986-11-12, 11/12/1986); **Numbers**: a point or a comma in 1.5; **Time**: 24 hours (21:42) or 12 (9:42 pm), in the desktop's clock, Info and gush's status line (24 when you choose a language; a 12-hour clock set in an earlier version is taken over at the desktop's first start). Dates, numbers and time are in use as soon as you choose **OK** or **Save**. Another language, for GeoUltra or for programs, works after **geos > GeoUltra > reboot fresh**, not after a plain reboot, which brings the session back as it was; Settings then asks "Reboot fresh now?" |
| **Compatibility** (Programs) | what helps old programs run, from the next fresh start: the year-2000 correction (on, off); the backup copy of an image at its first write-back (none, small images up to 2 MB: the default, all); the protection bypass for licensed copies (off, on: see "Serial numbers"); install mode, at once and until the next start, for installing programs from their original disks (off, on: see "Installing programs from their original disks") |
| **Serials** (Programs) | the serial number GeoUltra gives and the serials per application (see "Serial numbers") |

Everything is kept in `GEOULTRA/SETTINGS.INI` on the stick, a plain
text file you can also edit on a PC (the reference manual's "Files on the stick" lists the
keys).

## Language packs

GeoUltra has English and German in the cartridge. More languages are files on the
stick, one a language. They come in the download's folder `lang`:

| File | Language | In Settings | Texts |
|---|---|---|---|
| `da.gul` | Danish | Dansk | unreviewed draft |
| `es.gul` | Spanish | Espanol | unreviewed draft |
| `fi.gul` | Finnish | Suomi | unreviewed draft |
| `fr.gul` | French | Francais | unreviewed draft |
| `it.gul` | Italian | Italiano | unreviewed draft |
| `nl.gul` | Dutch | Nederlands | checked by a native speaker |
| `no.gul` | Norwegian (bokmål) | Norsk | unreviewed draft |
| `pl.gul` | Polish | Polski | unreviewed draft |
| `sv.gul` | Swedish | Svenska | unreviewed draft |

All of them were made with AI. An unreviewed draft has not been read by a native speaker, so
expect mistakes. A language only changes GeoUltra's own texts: the keyboard stays as it is.

Is your language not there? Suggest it in an [issue](https://github.com/xahmol/geoultra/issues); more can be added,
best with a native speaker who reads the texts. For now that goes for languages in the Latin alphabet
only: others, such as Greek or Cyrillic, need more letters than GeoUltra's system font has room for.
Settings lists nine packs at most; with more files in `lang`, remove those you do not use.

1. Make a folder `lang` in your GEOULTRA folder (GeoUltra128: GEOULTRA128) and copy the
   language's file into it. Take the files of your own version and machine: those of
   GeoUltra128 are in its own download.
2. Choose the language in **Settings > System > Language**, then **Save**, and say
   **Yes** to "Reboot fresh now?".

After an upgrade, also one with the Companion, copy the new version's file as well: a text that an older file
lacks is shown in English. When the file is missing or damaged, GeoUltra starts in
English. A session that was put to sleep in such a language can then come back with German
texts: choose **geos > GeoUltra > reboot fresh**. Corrections are very welcome as an issue on GitHub. Manuals are in English and German only.

## Themes

![The Theme page: a theme, its parts and colours, with a preview.](../images/settings-theme.png)

*The Theme page: a theme, its parts and colours, with a preview.*

view > theme chooses the look: **GeoUltra** (the default), **GEOS
classic**, **Flat**, **Detailed**, **Night**, **Mono**, **Wheels**
(the colours of Wheels 64's Dashboard), and **Custom** (to edit). Each
is a text file in `GEOULTRA/THEMES` on the stick (a built-in theme
whose file is missing is written again at the start, so an update's new
theme appears by itself), one line per part of the screen, in words,
for example:

```
[theme]
name=Custom
border=light grey
desk=dark grey on light grey
menubar=clock, dark grey on light grey
sidebar=wide, dark grey on light grey
headings=inverted, white on light blue
titlebar=stripes, dark grey on light grey
rows=9
columns=name
icons=on, blue
selection=invert, white on blue
cursor=dotted, blue
scrollbar=arrows
status=on, white on grey
toolbar=dark grey on light grey
```

"X on Y" is X text on a Y background. The styles each part takes:
menubar plain or clock; sidebar wide or narrow; headings inverted, band,
underlined or plain; titlebar stripes, solid, line or none; rows 9 or 8;
columns name or detailed; icons on or off; selection invert, bar or
frame; cursor dotted, mark or underline; scrollbar arrows or thin;
status on or off. A file needs only the lines it changes. On an
Ultimate 64 a theme may also set the 16 colours: `palette=` and 16
RRGGBB values (black ... light grey), as in the Night theme's file.
The desktop's menus and dialogues take the menu bar's colours; programs
and desk accessories keep GEOS's own, and run in the Ultimate's own
palette: the theme's comes back when the desktop does. A switch to
another task, with C= + RUN/STOP or the task list in the status line,
does the same: each task shows in its own palette, the theme's for a
desktop and the Ultimate's own for a program.

Icons coloured by type: a theme's `icons-apps=`, `icons-documents=`,
`icons-accessories=`, `icons-system=` (fonts, drivers, boot files),
`icons-folders=` (folders and drives) and `icons-ultimate=` lines each
give a colour; a type without a line keeps the desk's colour.
`icons-bytype=off` switches them off for the theme, `iconcolours=off`
in `SETTINGS.INI` (Desktop page) for every theme.

# The REU: its layout and settings

GeoUltra needs the 16 MB REU and divides it in parts. The REU page of
Settings (Storage > REU) shows them as a map, one cell per 64 KB, and
the Tasks page next to it sets how programs use their part. Everything
here is taken at the next fresh start.

## The parts

| Part | Size | What it holds |
|---|---|---|
| System | 2.7 MB, fixed | GeoUltra itself (1 MB, from the cartridge), the system drive E, the desk accessory swap, the task slots' saved memory, the print queue's first 128 KB, the clipboard, the system fonts, the file engine's listings |
| Drives | the rest: 7.3 MB with the defaults | the disk images of drives A-D, each whole in the REU (a D64 192 KB, a D71 384 KB, a D81 832 KB, a DNP 64 KB per track), and an image you open like a folder |
| Programs and print queue | 4-8 MB, 6 MB by default | each task's own REU, then a shared pool: programs borrow from it while they run, the print queue uses the rest |

## Programs' REU

Some GEOS programs use the REU themselves, as GEOS 2.0 lets them (RAM
disk tools, programs that keep data there). Each task (a program
running, C= + RUN/STOP switches between them) has its own REU, which
its programs see as a 1750-style expansion: a program never sees the
system's banks, the disk images or another task's data.

What the tasks do not use themselves is the pool. A program that
starts may borrow from it, up to **At most** in all (2 MB by default),
so it sees a larger REU, as on a C64 with a larger expansion. It gives
the borrowed part back when it ends or its task is closed. GeoUltra's
own programs (the desktop, Settings, gush) borrow nothing.

The **print queue** keeps the pages a program prints, so the program is
free again long before the printer is done: about 20 pages of geoWrite
per MB. It uses the pool's part that no program has borrowed, from the
top, and always keeps its own part (**Queue**, 1 MB by default) that is
never lent. While it holds jobs, a program borrows only below it.

## The settings and their trade-offs

| Setting (page) | Range, default | Larger | Smaller |
|---|---|---|---|
| **Area** (REU) | 4-8 MB, 6 MB | more for programs and the print queue; the drives get less (8 MB: 5.3 MB for disk images) | more room for disk images (4 MB: 9.3 MB); less to borrow, a smaller queue |
| **Queue** (REU) | 128 KB-2 MB, 1 MB | long documents always fit the queue at once; less for programs to borrow | programs may borrow more; a long document may have to wait for the printer |
| **Tasks** (Tasks) | 1-8, 4 | more programs at once; each slot's own REU comes out of the area | more of the area for the pool |
| **Own REU** (Tasks) | 512 KB-4 MB, 512 KB | each program always has this much, even when the pool is used up | more of the area for the pool and the queue |
| **At most** (Tasks) | 512 KB-4 MB, 2 MB | one program may take more of the pool | more left for other programs and the queue; 512 KB (as Own REU): no borrowing |

The tasks' own REU and the queue's part must fit the area: the pages
refuse a change that does not. Some combinations:

| Area | Tasks x Own REU | Pool (to borrow, and the queue) | Drives |
|---|---|---|---|
| 6 MB (default) | 4 x 512 KB | 4 MB | 7.3 MB: two D81s, a D64 and a DNP of up to 88 tracks |
| 4 MB | 4 x 512 KB | 2 MB | 9.3 MB: room for a DNP of about 120 tracks next to two D81s |
| 8 MB | 4 x 1 MB | 4 MB | 5.3 MB: two D81s, a D64 and a DNP of about 56 tracks |
| 6 MB | 8 x 512 KB | 2 MB | 7.3 MB |

When the drives get smaller, an image that no longer fits is not
mounted at the start (the others are); a DNP can be made smaller with
fit to files (see "A DNP drive's size") or with `geosdisk.py resize` on
a PC (the tools manual). A session hibernated
with other values here is kept as HIBERNAT.OLD and GeoUltra starts
fresh, as after an upgrade.

# Printing

## Choosing a printer

![The Printing page.](../images/settings-printing.png)

*The Printing page.*

GeoUltra has four printer drivers of its own on drive E:

| Driver | Prints to |
| ------- | ------------------------------- |
| **GU Epson FX-80** (the default) | the Ultimate's printer emulation in Epson FX-80 mode, or a real Epson-compatible printer on the serial bus; the Ultimate saves the pages as PNG pictures |
| **GU Commodore MPS** | the emulation in Commodore MPS mode, or a real MPS printer |
| **GU PDF A4**, **GU PDF Letter** | a PDF file on the stick: `GEOULTRA/print/<program>-YYYYMMDD-HHMMSS.pdf`, one page picture per page, in colour where the program gives colours |

Choose the printer on Settings' Printing page, or open (double-click) a
printer driver in the desktop, also one of your own GEOS printer
drivers: it is then the printer for every program ("`<name>` is the
printer now"). Programs find the driver on their own drive or on drive
E. For the first two, the Ultimate's printer emulation must be set to
the same mode (the Ultimate's menu, Printer settings; `geoultra64.cfg`
sets Epson FX-80 on device 4).

**Colour in GU PDF:** a page gets the C64's colours as the program
passes them to the printer: each 8 x 8 card's background colour behind
it and its ink colour for the dots, in the Ultimate 64's palette, so the
PDF looks like the screen. geoPaint passes its colours only in its
colour mode: if a picture prints in black and white, choose "color off"
in geoPaint's options menu (it then reads "color on") and print again.
Pages and programs without colour print black on white as before. A
page whose cards all have the system's own colours (geoPaint outside
its colour mode passes those, grey or a theme's colours) counts as a
page without colour and prints black on white too; on a page with any
other colour every card prints as on the screen.

**When the PDF is ready:** a colour page is finished after the
program's print dialog has gone: the print queue then adds the colours
to the PDF in the background. Until the file `gupdf.tmp` has gone from
`GEOULTRA/print`, the PDF is not complete and will not open; wait for
it before copying or opening the PDF, and before switching the
machine off.

The **timing** row on the Printing page: **fast** sends to the printer
faster than the serial bus standard allows. The Ultimate's emulation
takes it (a fully black page in 210 s instead of 261 s); a real printer
may not, so leave it on standard for one.

**Text pages:** in **draft** or **NLQ** (near letter quality) geoWrite sends
plain text without fonts or pictures. GU PDF makes text pages of it: Courier, 80
letters by 66 lines, text that you can search and copy in a PDF reader. Use
**draft** for it: geoWrite 2.1's NLQ leaves out the spaces, on GEOS 2.0 too.
Choose **high** for the document as you see it.

**Colour with GU Epson FX-80:** the driver sends the colours; whether the
Ultimate's pictures show them is a setting of the Ultimate's own, which
GeoUltra leaves alone: Printer Settings, **Output type**, a colour PNG.

**Programs that print by themselves:** the German geoWrite 2.2, with
Werner Weicht's patches, prints its **NLQ** quality without the GEOS
printer driver: it sends the text itself to device 4, in the character
set of Commodore printers. On the Ultimate that text goes straight to the Ultimate's own
printer emulation, whatever GU driver is chosen (seen with the drivers of
GeoUltra 0.9.1; with GU PDF you get
its PNG, not a PDF), and upper and lower case can come out swapped.
Choose **Hoch** (high) quality in its print dialog to print through
the chosen GU driver.

## The print queue

Programs print into a queue in the REU and can go on at once; the
queue sends the pages to the printer in the background. The menu bar
shows "printing 2/5, 45%" (job 2 of 5, 45% printed) or "print paused".
A click on it, or geos > GeoUltra > print queue, opens the queue window: a line
per job with its cancel button, the program, its pages and its state,
and pause or resume. The queue survives hibernation; its size is set on
the REU page.

A program hands its pages to the queue as fast as the queue has room.
When a document is larger than the queue, the program waits for the
printer, page by page, and stays busy until near the end. While a
program is still printing, C= + RUN/STOP does not switch away from it:
a switch only happens between a program's steps, never in the middle of
a printer call. The queue holds about 20 pages of geoWrite's print per
MB, so most documents are handed over in seconds and the program and
the task switch are free again while the queue prints on. The queue's
room beyond its first 128 KB is the part of the area for programs (see
"The REU: its layout and settings") that the tasks' own REU leaves and no
program has borrowed: by default 4 MB (4 tasks of 512 KB use 2 MB of
the 6), about 80 pages; at least 1 MB of it is never lent (Settings >
Storage > REU: Queue). It never takes room from the disk images. When
the tasks' own REU fills that area the queue keeps 128 KB, about 2.5
pages: a longer document then keeps its program busy until near the
end.

## PostScript

**GU PostScript** (drive E) turns a geoWrite 2.x document into a
PostScript file, `GEOULTRA/print/<document>.ps`, laid out as geoWrite
lays it out. A PC makes a PDF of it (`ps2pdf`), any PostScript printer
prints it.

- In the desktop, the context menu of a geoWrite document has **make
  PostScript**. Or start GU PostScript on its own and choose a
  document in its file box. In gush: `"/e/GU PostScript" "/b/letter"`.
- A box asks for the **paper** (A4 or Letter) and the **look**:
  **real text** (the LaserWriter and GU fonts become the printer's own fonts:
  sharp at any size, the text searchable in a PDF) or **C64** (every font
  from its bitmaps, exactly as on a C64 printer). It starts with
  Settings' choice (Printing page). **OK** writes the file.
- It handles any bitmap font, bold, underline, reverse, italic and outline,
  tab stops, all alignments and line spacings, pictures, header and
  footer. An 11-page document with pictures takes about a minute.
- As geoWrite does when it prints, **DATE**, **TIME** and **PAGE** in
  the header or footer (in capitals, anywhere in the text) become the
  date ("December 10, 2026"), the time ("3:07 PM") and the page number;
  with Settings > System > Language > Programs: German, **DATUM**, **ZEIT** and
  **SEITE** ("10. Dezember 2026", "15:07"), as German geoWrite has them.
  The date and time are the system clock's when GU PostScript starts.

If you have **geoLaser** or **geoPubLaser** (Berkeley's PostScript
programs), the file they write onto drive A or B (`PS.<name>`) is picked
up when the desktop starts: it is moved to `GEOULTRA/print/<name>.ps` on
the stick and deleted from the disk image, and a note says so ("PostScript
printed": the desktop cannot tell which of the two wrote the file). The
move takes a moment after the desktop has started: until the note
appears, the `PS.` file is still in the list; leave it alone until
then.

# Fonts

## GeoUltra's fonts

Drive E holds GeoUltra's own fonts in ten families (GU Serif, GU Sans,
and others), drawn from free fonts (TeX Gyre and the X Window System's
bitmap fonts). They are in every program's font list. Several follow
the LaserWriter fonts' metrics, so GU PostScript prints them as real
PostScript fonts.

GU Serif GE, GU Sans GE and GU Mono GE are the same fonts with ä ö ü ß
Ä Ö Ü § where German GEOS's fonts have them (in the places of { | } ~
[ \\ ] @), for documents written with German GEOS programs, under font
IDs of their own (as Berkeley's national fonts). They are not on drive E
but on the German samples disk (`samples/de/geoultra-samples-de.d81`):
copy them to your documents' disk, or install them as system fonts (see
below). GU PostScript prints them as the real PostScript fonts with the
German letters.

The same three fonts exist for other languages, with the letters in the places
that Berkeley's International FontPack uses (Dutch had none there: those places are
GeoUltra's own):

| Ending | For | `@` | `[` | `\` | `]` | `{` | <code>&#124;</code> | `}` | `~` |
|---|---|---|---|---|---|---|---|---|---|
| GE | German | § | Ä | Ö | Ü | ä | ö | ü | ß |
| NL | Dutch | @ | é | è | ó | ë | ö | ü | ï |
| FR | French | à | ° | ç | § | é | ù | è | ¨ |
| SE | Swedish, Finnish | @ | Ä | Ö | Å | ä | ö | å | ~ |
| SP | Spanish | @ | Ñ | ç | ¿ | ñ | £ | ¡ | ¨ |
| DA | Danish, Norwegian | @ | Æ | Ø | Å | æ | ø | å | ~ |
| IT | Italian | £ | è | é | à | ° | ì | ò | ù |

To type æ in GU Serif DA, for example, type `{`. All of them, German too, are on the
disk `geoultra-fonts.d81` in the download's folder `lang`: copy the ones you want to your
documents' disk. There are none for Polish.

## System fonts

Fonts you want in every program, whatever the disk, go into
`GEOULTRA/FONTS.DNP` on the stick: a disk image of its own (512 KB,
room for about 100 fonts), loaded at every start. Programs list them
with the fonts of the current disk and drive E's GU fonts, and find
them when a document uses them.

- **Installing from the desktop:** the context menu of a font file (a
  GEOS font on any drive) has **install as system font**; a font in
  "installed fonts" (go > system fonts) has **uninstall**. GeoUltra
  needs a free drive letter for a moment; with A-D all in use it says
  so. The change counts from the next start: answer **Yes** to "Restart
  now?" and GeoUltra restarts and comes back where you were.
- **CVT files dropped into `GEOULTRA/fonts`** (its top, not its
  subfolders) are installed by the desktop when it starts.
- **The same font ID twice:** an installed font wins over a disk's font
  with the same ID, and a disk's font wins over the GU fonts. A
  program's list shows each ID once.
- **Only the system fonts:** Settings' Printing page, "Fonts: system
  only", leaves the disks' fonts out of the lists. A document that uses
  a font only its own disk has then shows the program's substitute. The
  switch counts from the next start, and a program builds its font menu
  when it starts: a program still running in the kept session shows its
  old menu until you start it again.
- **Fonts in the folders above:** on a native drive (DNP), a program in
  a folder also gets the fonts (and desk accessories) of every folder
  above it up to the drive's root, after the folder's own: a program in
  `Publishing/Old version/` finds the fonts in `Publishing/`.
- **Filling it on a PC:** with geosdisk (docs/manuals/TOOLS_MANUAL.md).

# Serial numbers

![The Serials page.](../images/settings-serials.png)

*The Serials page.*

GEOS applications from Berkeley Softworks key themselves to the serial
number of the GEOS boot disk they were installed under, and refuse to
run under another one. GeoUltra gives each application a serial
number, chosen on Settings' **Serials** page:

- **Serial**: **boot disk** (the default: the serial of your own GEOS
  2.0 boot disk, read from `GEOBOOT` on a mounted drive at the start;
  click it with the boot disk mounted on A-D and its number is stored,
  shown as **fixed** from then on, so that it no longer depends on what
  is mounted when GeoUltra starts),
  **fixed** (a number you type, four hex digits) or **GeoUltra**
  (GeoUltra's own number, 4755). "In use" shows the number given now.
- **Per application**: a list of applications with a serial of their
  own (by class, the application's name in its file: `geoWrite`). Use
  it when your applications were installed under different boot disks.
  **add** asks the class and the number; **remove** takes the selected
  line out; **from disk** reads the serial of a GEOS boot disk on drives
  A-D and asks which application it is for. A change counts as soon as
  you click **Save**.

**Which class to enter.** The class is the application's own name, as
stored in its file, not always the name you see on the desktop. Case
does not matter (`geowrite` works too); leave out the version. For the
best-known applications:

| File on the disk | Class |
| --- | --- |
| GEOWRITE | `geoWrite` |
| GEOPAINT | `geoPaint` |
| GEOPUBLISH | `geoPublish` |
| GEOCALC | `geoCalc` |
| GEOFILE | `GEOFILE` |
| GEOCHART | `GEOCHART` |
| GEOSPELL | `GEOSPELL` |
| GEOMERGE | `GEOMERGE` |
| GEOLASER | `GEOLASER` |
| GeoFont | `GEOFONT` |
| geoDex | `geoDex` |

For any other application, the desktop's **info** on its file (C=D)
shows its class. Example: geoWrite installed under a boot
disk with serial 58B5: **add**, class `geoWrite`, number `58B5`,
**Save**. The line `geoWrite 58B5` appears in the list.

Copies whose serial check was removed ("unkeyed" disk images) never ask
for a number, so this list has no effect on them.

When an application refuses ("Please reboot your system using the same
GEOS disk..."), the desktop asks after it has ended: "geoWrite refused
to run (its serial). Set it in Settings?". **Yes** opens the Serials
page and asks the number for that application: the serial of the boot
disk it was installed with. GeoUltra recognises the refusal texts it
knows (geoWrite 2.1's so far); for other applications, add them on the
Serials page yourself.

## The bypass

![The Compatibility page: year 2000, backup copy and the bypass.](../images/settings-compatibility.png)

*The Compatibility page: year 2000, backup copy and the bypass.*

Settings' Compatibility page (in the Programs group, beside Serials)
has a **Bypass** switch, off by default. Switched
on, GeoUltra answers each application with the serial it stored, and
lets an application from an image of its original disk install itself.
These measures go around Berkeley's copy protection.

**Disclaimer.** They are intended only for applications you own a
licensed copy of, for example when your original disks have worn out.
They are not meant to run copies you have no licence for. GEOS and its
applications are still under copyright, whatever their age. Whether
using these measures is allowed depends on the law where you live; you
use them at your own responsibility.

## Installing programs from their original disks

Berkeley's applications (geoWrite, geoCalc, geoPublish ...) came on
copy-protected disks and **install** themselves the first time they
run: they check that they are on their original disk, then store the
serial number of the GEOS they run under in their own file. Disk images
of such disks go around under three names:

- **Uninstalled** (German: *uninstalliert*, *deinstalliert*): images of
  the original disks, never installed. Usually G64 files, because only
  G64 keeps the copy protection, sometimes D64 copies made from them.
  These are what this section is about.
- **Installed** (*installiert*): the program has already installed
  itself under someone's boot disk. It runs with that boot disk's
  serial number: see "Serial numbers" above (or the bypass).
- **Unkeyed**: the serial check has been removed. These run at once,
  with nothing to install.

Most uninstalled English programs install themselves on GeoUltra with
the bypass on. Some refuse because GeoUltra's drives are RAM drives to
GEOS (images in the REU, not a disk drive on the serial bus). German
geoWrite 2.1, for example, says "geoWrite nicht auf dieser Disk
installierbar". For these there is **install mode**:

1. Put a D64 image of the program's original disk on the stick: the
   G64 turned into a D64 (VICE's c1541 can copy it block by block), or a D64 you already
   have of it. The check reads the original disk itself, so copying
   only the program onto another disk does not work. The image must be
   a 1541 image (D64) or a 1571 image (D71), as the original was, and a
   copy, since installing writes to it.
2. Mount it on drive A to D.
3. Settings > Programs > **Compatibility** > **Install**: **on**.
   A box says what it is for; OK. Install mode works at once, without
   Save, until the next start.
4. Open the program from that drive. It installs itself ("geoWrite 2.1
   installiert") under **GeoUltra's serial number**. Do the same for
   the other programs on that disk.
5. Start GeoUltra afresh: **geos > GeoUltra > reboot fresh**, or
   switch off and on. Install mode is then off again.
6. Copy the installed programs to the disk you work from (a D81, a
   DNP, ...). They now run there under GeoUltra's serial number, with
   install mode and the bypass both off.

**What install mode changes, and why not to work with it on.** While it
is on:

- **D64 and D71 drives look like real 1541 and 1571 disk drives** to
  programs, instead of RAM drives. A program that finds a real disk
  drive may send its own code to that drive, use a fast loader, or ask
  for disks to be swapped. GeoUltra's drives are images in the REU,
  with no disk drive behind them, so such a program can hang or report
  disk errors. Install mode is there so that a program's install check
  works; for anything else, the drives must look like what they are.
- **The bypass is on** as well, whatever the Compatibility page's
  **Bypass** row says, because the install check is answered the same
  way. The disclaimer above applies.
- **It is not saved.** It is not written to `SETTINGS.INI` and ends at
  the next start (**off** on the same row ends it at once). A session
  that hibernates with install mode on comes back with it on, so start
  afresh after installing rather than hibernating.

D81 and DNP drives are never shown as disk drives: Berkeley's programs
only install from a 1541 or 1571 disk, as on GEOS 2.0.

# Limits and known problems

- **Made and tested on the Ultimate 64 family.** Testers also use it on a C64
  with an Ultimate II+ or II+L; the author has not tested that combination.
  The C128 has a version of its own, GeoUltra128.
- **No real disk drives** on the serial bus yet; GEOS drives are disk
  images.
- **Not every GEOS application runs.** See "What was tested".
  Applications that check for an original disk (copy protection on the
  disk itself) need the bypass, which is off by default.
- **geoPublish** runs and prints (tested with the copy supplied with the
  C64 Ultimate). Versions of programs patched for MegaPatch 3 can need
  that system's own additions, which GeoUltra does not have (GitHub issue
  #13); use the original version. Of the programs made for Wheels, only
  those in "Programs made for Wheels" get what they need.
- **GeoDOS 64** starts on the Ultimate 64 (V2.991), but did not for one tester
  on a C64 with an Ultimate II+L with Beta 7; the cause is not known
  ([#160](https://github.com/xahmol/geoultra/issues/160)). When a program
  cannot be loaded, the desktop now shows the error: please report it.
- **Files whose names start with a period** are not shown: the Ultimate leaves
  them out of its lists ([#53](https://github.com/xahmol/geoultra/issues/53)).
- **The year 2000:** GEOS keeps the year in two digits, and Berkeley's
  programs add 1900 to it. GeoUltra corrects this in memory when geoWrite,
  geoMerge, geoPublish, geoLaser or geoPubLaser start, and the century of
  the Calendar desk accessory (versions 1.0 and 1.2), so they show 2026,
  not 1926; the files on disk are not changed. As with Werner Weicht's Y2K
  patches, such a program then shows an old file's 1988 as 2088.
  `y2k=off` in `[system]` of SETTINGS.INI switches the correction off,
  from the next fresh start (geos > GeoUltra > reboot fresh); a plain
  reboot keeps the session as it was.
- **BASIC programs** must load between $0801 and $9FFF to start from a
  GeoUltra drive (see "BASIC programs").
- Folders with more than 384 entries are shown in the order on disk; a
  folder holds at most 2048 entries in the list. The icon view keeps
  the first 312 entries' icons in the REU.
- `wget` speaks plain HTTP only (no HTTPS, no redirects).
- The REU holds about 7.3 MB of disk images for all mounted drives
  together with the default area for programs (117 banks of 64 KB;
  from 5.3 MB with an area of 8 MB to 9.3 MB with 4 MB, Settings >
  Storage > REU). An image that does not fit is not mounted. Its line in
  `MOUNTS.INI` stays, so it comes back at a start with enough room.
- A program that is still printing cannot be switched away from. The
  print queue is small when the tasks' own REU takes most of the area
  for programs (see "The print queue").

# What was tested

On an **Ultimate 64 Elite II** (its firmware says "Ultimate 64-II") with firmware 3.15a and in **VICE 3.10** (with
a 16 MB REU):

- GEOS 2.0's deskTop, **geoWrite 2.1** and **geoPaint 2.0** run;
  geoWrite documents print through GeoUltra's drivers and GU
  PostScript.
- About 50 applications and desk accessories were started in VICE
  (geoCalc's and geoFile's companions, geoDex, geoMerge, geoSpell,
  geoLabel, geoFont, geoChart, geoMusic, geoLaser, Calculator, Note
  Pad and others); only starting was checked, not working with each.
- GeoUltra's own routines are compared with GEOS 2.0's behaviour by an
  automated test set (over 300 cases), on 1541 and 1581 disk images.
- Reported working by testers on their own machines: **Auto Calendar**
  as an auto-exec at boot, without a separate mouse auto-exec before it;
  **geoCalc**, **geoFile** and **geoChart** start and run (Bruce Thomas,
  Beta 2).

Reports of what works and what does not are welcome: see
`CONTRIBUTING.md` for what a bug report needs.
