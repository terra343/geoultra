---
title: GeoUltra user manual
subtitle: Version 0.9.2 (Beta 3), Ultimate 64 family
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
<li><a href="#desk-accessories">Desk accessories</a></li>
</ul></li>
<li><a href="#settings">Settings</a>
<ul>
<li><a href="#themes">Themes</a></li>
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
<li><a href="#gush-the-shell">gush, the shell</a>
<ul>
<li><a href="#starting-and-leaving">Starting and leaving</a></li>
<li><a href="#the-screen-and-keys">The screen and keys</a></li>
<li><a href="#paths">Paths</a></li>
<li><a href="#command-lines">Command lines</a></li>
<li><a href="#control-flow-and-scripts">Control flow and scripts</a></li>
<li><a href="#commands">Commands</a></li>
<li><a href="#validate-checking-a-disk">validate: checking a disk</a></li>
</ul></li>
<li><a href="#files-on-the-stick">Files on the stick</a>
</li>
<li><a href="#limits-and-known-problems">Limits and known problems</a>
</li>
<li><a href="#what-was-tested">What was tested</a>
</li>
<li><a href="#appendix-error-numbers">Appendix: error numbers</a>
<ul>
<li><a href="#geos-disk-errors">GEOS disk errors</a></li>
<li><a href="#geoultras-own-errors">GeoUltra&#x27;s own errors</a></li>
</ul></li>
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

This is a **beta**: it works for daily use in the tests so far, but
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
  answers "This command is not supported on this architecture". (The
  Ultimate II+ and the C128 versions are planned.)
- The Ultimate's **REU** set to **16 MB** and its **Command
  Interface** enabled. The configuration file that comes with
  GeoUltra sets both (below).
- A **USB stick** (or the SD card) for GeoUltra's home folder and your
  disk images.
- A **mouse**: a 1351 (or compatible) in port 1, or a USB mouse on the
  Ultimate 64.
- Your own GEOS applications as disk images (D64, D71, D81 or DNP).
  GeoUltra's desktop, settings, shell, fonts and printer drivers are
  built in; applications such as geoWrite and geoPaint are not.

## Installing

The download (`geoultra-<version>-crt.zip`, under "Assets" on the
release page; the "Source code" archives GitHub adds are the source,
not the system) holds:

- `geoultra64.crt` and `geoultra64.cfg`: the system;
- `GEOULTRA_MANUAL.pdf` (this manual) and `TOOLS_MANUAL.pdf` (the PC
  tools);
- `samples/geoultra-samples.d81`: sample geoWrite documents (a
  brochure, a quick start guide, a letter) and the GeoUltra logo as a
  geoPaint picture; `samples/brochure.pdf` and `samples/quickstart.pdf`
  are the brochure and the guide as PDF;
- `samples/de/`: the same in German, for German GEOS programs (Settings
  > System > Language > Programs: German), with the GE fonts they use on the disk
  (see "GeoUltra's fonts");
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
port is `/USB2`.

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

You can also make GeoUltra the Ultimate's start-up cartridge. The
`.cfg` is not loaded then, so set the REU to 16 MB and enable the
Command Interface in the Ultimate's own menu and save them. Without an
REU the start screen says "No REU found: enable the REU (16 MB)".

The start shows a splash picture while the system is copied into the
REU, then the desktop. Keys held while it starts:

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
roots (usb0, usb1, usb2, sd). To put a disk image on a drive:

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
"gush, the shell"); GEOS 2.0's deskTop from a mounted boot disk starts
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
  at 13:10); its "splash" button shows the start picture again. Drive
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
  when it is done.
- **The go menu**: back, forward, up, root (all drives), home
  (GeoUltra's folder on the Ultimate), system fonts, top and end.
- **Sidebar**: a click on a drive or an Ultimate root goes there; a
  click on a favourite goes to that folder; a click on a recent
  document opens it.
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
case count the same. There are three orders: by **name** (A to Z, the
default), by **date** (newest first) and by **size** (largest first),
each also reversed.

- In the detailed view, the **Size** and **Date** headings on the path
  line are buttons. Each click takes one step: sorted by that column,
  then reversed, then back to names. The heading the list is sorted by
  is **bold**; when neither is bold, the list is sorted by name.
- The small **arrow** at the right end of the path line turns the
  current order round in every view (pointing up: reversed). Folders
  and ".." stay first.
- Settings' Desktop page chooses the order too.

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
| info | C=I | name, kind, size, date and GEOS class |
| copy | C=C | the selected entries (or the one under the cursor) onto the clipboard |
| cut | C=X | the same, to be moved |
| paste | C=V | copies (or moves) them into the current folder; asks before replacing a file (Yes, Yes to all, No) |
| delete | DEL | asks first; a folder with things in it asks once more |
| rename | C=R | |
| new folder | C=N | on drives with folders (native drives, 1581 partitions, the Ultimate) |
| select all | C=A | every entry but ".." |
| favourite | C=F | the current (or selected) folder into the sidebar's favourites (up to 4; the oldest goes) |

Folders are copied, moved and deleted with everything in them. A long
copy shows its progress on the status line; RUN/STOP stops it.

**The right mouse button** opens a context menu at the pointer with
open, copy, cut, paste, rename, delete, info, favourite, new folder,
copy and move to the other pane, and validate disk.
Over an entry that is not selected yet, it selects that entry first. A
click outside the menu, RUN/STOP, ESC or the right button again closes
it. (On a 1351 the right button is the one GEOS programs do not use;
the Ultimate 64's USB mouse works as one.) Some entries get an item of
their own as the menu's first or second item: **mount** on a disk
image, **use as printer** on a printer driver, **make PostScript** on a
geoWrite document, **install as system font** on a font.

## Checking a disk

**geos > GeoUltra > validate disk** checks the disk of the drive whose
folder is shown; **validate disk** in the context menu does the same,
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
| GeoUltra info | the version and its build date; "splash" shows the start picture |
| settings | GeoUltra Settings (see "Settings") |
| gush (C=G) | the shell (see "gush, the shell") |
| validate disk | checks the disk of the folder shown and writes its BAM anew (see "Checking a disk") |
| print queue | the print queue's window (see "The print queue") |
| hibernate now | drives written back, the session saved: "You can switch off now"; OK carries on |
| reboot | GeoUltra starts again and comes back where you were |
| reboot fresh | starts afresh, as with C= held; other tasks and the saved session go (asked first) |
| BASIC | drives written back, then BASIC as after a power-on (asked first); a reset brings GeoUltra back |

![The file menu.](../images/menu-file.png)

*The file menu.*

| file | |
| --- | --- |
| open (C=O) | opens the selected entry, as a double click |
| open in new task (C=W) | starts the program (or a document's program) in a task of its own |
| info (C=I) | the entry's information: type, size, dates, its GEOS file header's details |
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
| clock | the menu bar's clock: 24-hour, 12-hour or off |
| toolbar | two lines, one line, or off |
| two panes (C=P) | one list or two side by side |
| refresh | reads the current folder again |

![view > view.](../images/menu-view-view.png) ![view > theme.](../images/menu-view-theme.png)

*view > view and view > theme: "*" marks the choice in use.*

![The go menu.](../images/menu-go.png)

*The go menu.*

| go | |
| --- | --- |
| back, forward | the folders visited before and after |
| up | the folder above |
| root / | all drives and the Ultimate's roots |
| home | GeoUltra's folder on the Ultimate (GEOULTRA) |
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
a fault in GeoUltra (this is a beta), the copy in `BACKUP/` is the image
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
Settings, gush, GU PostScript, GU Folder, the GU fonts and printer
drivers. It cannot be written to.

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
and PostScript prints in `GEOULTRA/print`; see "Files on the stick")
is on the first of `/USB0`, `/USB1`, `/USB2` and `/SD` (the SD card: Ultimate 64
and C64 Ultimate) that **already has one**. Only when none has one does
GeoUltra create it, on the first of the three that is present. Disk
images can be on any of them; a mounted image's changes are written
back to the device the image is on, its backup copy goes to the home
folder.

**With two sticks**, check where the home folder is: with both sticks
in at the first start it is on `/USB0`. To keep it on the stick that
stays in, switch off, move the whole `GEOULTRA` folder there on a PC,
and leave no `GEOULTRA` folder on a device searched earlier (`/USB0`
is searched first).

**If the stick with the home folder is missing at the start**,
GeoUltra finds no home folder and creates a new, empty one on another
device: the settings, mount list and session then seem gone (they are
still on the other stick). Delete the extra folder and start again with
the right stick in.

**Removing a stick while GeoUltra runs.** The mounted drives keep
working (each image is held whole in the REU), but a stick pulled while
GeoUltra writes to it (a write-back, a session save, a print) can leave
a file half written. To remove one safely:

1. choose **geos > GeoUltra > hibernate now** (all drives written back,
   the session saved), or wait until the drive activity has stopped;
2. pull the stick, change it on the PC, put it back;
3. mount new images from the desktop or Settings' Drives page.

Never pull the stick that holds the home folder, or one with mounted
images, while GeoUltra writes to it.

**Adding images without removing anything:** with FTP switched on in
the Ultimate's network settings, copy new images onto the stick or SD
card from a PC while GeoUltra runs, then mount them. Only never
overwrite an image that is mounted (see above).

## Going into an image without mounting it

Opening (double click, RETURN) an image on the Ultimate goes into it
like a folder, without mounting it: its files are listed, and they can
be copied in and out, renamed and deleted; changes are written to the
image file straight away. `..` leaves it again. It needs:

- an **empty drive letter** (A-D), which the image borrows for a moment
  for each step;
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
| A-D: DNP | a native (CMD) disk image (up to 16 MB as a format; the REU holds about 10 MB for all mounted drives together) | start and open | yes, nested | yes |
| E | GeoUltra's system drive in the cartridge | start | yes | no |
| usb0, usb1, usb2, sd | the Ultimate's own file system | **not** started or opened | yes | yes |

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

In a program's own file box (its Open dialogue), small drive letters
A-D appear in the bottom strip only when the program asks for drive
buttons, as versions made for MegaPatch 3 do; a click on a letter
switches to that drive. Programs made for GEOS 2.0, such as the
original geoWrite 2.1 (English or German), keep their own document
drive and would set it back after the box, so they get no letters.

Their own **Drive** button (German: **Lf-werk**) knows only two
drives: it switches between drive A and whatever drive is in drive B's
place. Which drives you see therefore depends on how the program was
started (geoWrite 2.1 as an example):

| Started | The box first shows | The Drive button then switches between |
|---|---|---|
| from drive A or B | the program's drive | A and B |
| from drive C or D, without a document | the program's drive (C or D) | A and B: once left, C or D cannot be reached again from the box |
| with a document on C or D (double click) | that drive, in B's place | A and that drive; the real drive B is out of reach |

The swap in the last row (see above) lasts until you return to the
desktop. For a document on another drive, open it from the desktop with
a double click, or mount its image as A or B.

German versions of geoWrite 2.1, geoPaint 2.0, geoCalc 1.0, geoFile
1.4, geoChart 1.0/1.1 and geoMerge 2.0/2.1 can be patched for four
drives with Werner Weicht's "4 Laufwerke für GEOS" (1996, shareware
since 2001; applied with Falk Rehwagen's Patch System to an installed
copy). The patched programs' Drive button steps through the drives
that have an image (A, B, C, D; an empty drive is skipped), and their
file box shows the current drive's letter ("Lf-wrk C:"); GeoUltra's
own drive letters do not appear in these boxes. Tested with geoWrite
in VICE and on an Ultimate 64. Weicht's notes say that starting a
program with a document still works only from A or B; GeoUltra's swap
covers C and D there. geoPublish has no such patch.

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
  and **close task** (the current one ends; the last one stays).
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
set on Settings' REU page.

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
| **Desktop** (Look) | the view, toolbar, clock and two panes; the sort order (name, date, size, type); what happens when a copied file is already there (ask, replace, skip, or replace only an older one); whether deleting asks first; icon colours by type |
| **Theme** (Look) | edits the themes (see "Themes"): choose one with - and +, "use" makes it the desktop's, "copy" starts a new one from it; each part of the screen's style, ink and paper, with a preview; on the Ultimate 64 the palette (the 16 colours themselves) |
| **System** (System) | the turbo (full speed, off, or a step chosen with - and +, shown in MHz; it changes at once); the programs that must run at 1 MHz (add, remove); how long the system waits without input before it hibernates (off, 15 s, 30 s, 1 min, 5 min); **defaults**: every setting back to its default (the serial numbers, the favourites and the version stay; the old file is kept as `SETTINGS.OLD`; start GeoUltra again for all of them to apply) |
| **Time** (System) | the time server (click the box to type it); "now" sets the clock from it; the time zone in quarter hours; summer time by the EU's rule or off; the date and time by hand. The server also sets the clock at every start |
| **Drives** (Storage) | drives A-D with their images: "choose" browses the Ultimate for an image and mounts it, "none" unmounts it; long names on or off per drive; a DNP's size with "resize"; "new image" makes an empty D64, D71, D81 or DNP |
| **REU** (Storage) | how the 16 MB are used (a cell per 64 KB: the system, each drive, the tasks' own REU, the print queue, free); **Area**: the part of the REU for programs' own REU and the print queue, 4 to 8 MB (6 by default; the drives get the rest, shown beside it); **Queue**: the print queue's part that programs never borrow, 128 KB to 2 MB (1 MB by default). Taken at the next start (see "The REU and your programs") |
| **Tasks** (Storage) | **Tasks**: how many programs can run at once, 1 to 8 (4); **Own REU**: the REU each task's programs see as their own, 512 KB to 4 MB (512 KB); **At most**: the REU a program may use in all, borrowing free REU while it runs, 512 KB to 4 MB (2 MB). The tasks' own REU and the queue's part must fit the area. Taken at the next start |
| **Pointer** (Look) | the mouse pointer: a classic arrow, a large arrow, a hand or a crosshair, and its colour. A pointer drawn in GEOS 2.0's Preference Manager, or a program's own pointer, shows instead while it is set (until the next start, or the next choice here) |
| **Start** (System) | the auto-exec programs the cold start runs before the desktop, in order (add from the drives, remove, up, down). Holding SHIFT at power-on skips them |
| **Printing** (Printing) | the printer (see "Printing"); the serial bus timing (standard, fast); the fonts in programs' lists (all, or system only); GU PostScript's paper and look |
| **Language** (System) | the character set of programs, **English** or **German** (German GEOS programs: the German keyboard, and the system font with ä ö ü ß Ä Ö Ü § where German GEOS has them), from the next fresh start; GeoUltra's own screens in other languages come here later |
| **Compatibility** (Programs) | what helps old programs run, from the next fresh start: the year-2000 correction (on, off); the backup copy of an image at its first write-back (none, small images up to 2 MB: the default, all); the protection bypass for licensed copies (off, on: see "Serial numbers"); install mode, at once and until the next start, for installing programs from their original disks (off, on: see "Installing programs from their original disks") |
| **Serials** (Programs) | the serial number GeoUltra gives and the serials per application (see "Serial numbers") |

Everything is kept in `GEOULTRA/SETTINGS.INI` on the stick, a plain
text file you can also edit on a PC ("Files on the stick" lists the
keys).

## Themes

![The Theme page: a theme, its parts and colours, with a preview.](../images/settings-theme.png)

*The Theme page: a theme, its parts and colours, with a preview.*

view > theme chooses the look: **GeoUltra** (the default), **GEOS
classic**, **Flat**, **Detailed**, **Night**, **Mono**, and **Custom**
(to edit). Each is a text file in `GEOULTRA/THEMES` on the stick, one
line per part of the screen, in words, for example:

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
"The REU and your programs") that the tasks' own REU leaves and no
program has borrowed: by default 4 MB (4 tasks of 512 KB use 2 MB of
the 6), about 80 pages; at least 1 MB of it is never lent (Settings >
Storage > REU: Queue). It never takes room from the disk images. When
the tasks' own REU fills that area the queue keeps 128 KB, about 2.5
pages: a longer document then keeps its program busy until near the
end.

## The REU and your programs

Some GEOS programs use the REU themselves, as GEOS 2.0 lets them
(RAM disk tools, programs that keep data there). GeoUltra gives each
task its own REU, 512 KB by
default, as a 1750 REU: a program never sees the system's banks, the
disk images or another task's data. The part of the 16 MB set aside
for this and for the print queue is 6 MB by default (Settings >
Storage > REU: Area, 4 to 8 MB); the drives get the rest.

What the tasks do not use themselves is shared: a program that starts
may borrow from it, up to 2 MB of REU in all by default (Settings >
Storage > Tasks: At most), so it sees a larger REU, as on a C64 with a
larger expansion. It gives the borrowed part back when it ends or its
task is closed. GeoUltra's own programs (the desktop, Settings, gush)
borrow nothing. The print queue uses what is not borrowed, but keeps
its own part (Queue, 1 MB by default), and while it holds jobs a
program borrows only below it.

All of this is taken at the next fresh start. A session hibernated
with other settings for this is kept as HIBERNAT.OLD, as one of
another version.

## PostScript

**GU PostScript** (drive E) turns a geoWrite 2.x document into a
PostScript file, `GEOULTRA/print/<document>.ps`, laid out as geoWrite
lays it out. A PC makes a PDF of it (`ps2pdf`), any PostScript printer
prints it.

- In the desktop, the context menu of a geoWrite document has **make
  PostScript**. Or start GU PostScript on its own and choose a
  document in its file box. In gush: `"/e/GU PostScript" "/b/letter"`.
- A box asks for the **paper** (A4 or Letter) and the **look**:
  **Real** (the LaserWriter and GU fonts become the printer's own fonts:
  sharp at any size, the text searchable in a PDF) or **C64** (every font
  from its bitmaps, exactly as on a C64 printer). It starts with
  Settings' choice (Printing page). **OK** writes the file.
- It handles any bitmap font, bold, underline, reverse and outline,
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
the stick and deleted from the disk image, and a note says so.

# Fonts

## GeoUltra's fonts

Drive E holds GeoUltra's own fonts in ten families (GU Serif, GU Sans,
and others), drawn from free fonts (TeX Gyre and the X Window System's
bitmap fonts). They are in every program's font list. Several follow
the LaserWriter fonts' metrics, so GU PostScript prints them as real
PostScript fonts.

GU Serif GE, GU Sans GE and GU Mono GE are the same fonts with ä ö ü ß
Ä Ö Ü § where German GEOS's fonts have them (in the places of { | } ~
[ \ ] @), for documents written with German GEOS programs, under font
IDs of their own (as Berkeley's national fonts). They are not on drive E
but on the German samples disk (`samples/de/geoultra-samples-de.d81`):
copy them to your documents' disk, or install them as system fonts (see
below). GU PostScript prints them as the real PostScript fonts with the
German letters.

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
  2.0 boot disk, read from `GEOBOOT` on a mounted drive at the start),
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

For any other application, the desktop's **info** on its file (C=I)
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

# gush, the shell

![A gush session.](../images/gush.png)

*A gush session.*

gush is GeoUltra's shell: a text console with commands for files and
folders on the GEOS drives and on the Ultimate, scripts with variables
and control flow, pipes, and network commands. Programs started from it
run as they would from the desktop.

## Starting and leaving

- From the desktop: geos > GeoUltra > gush (C=G), or the toolbar's last button.
- From any application: GU Folder's gush button.
- At the start instead of the desktop: `start=gush` in the `[system]`
  section of `SETTINGS.INI`.
- `exit`, or a click on the "x" at the right of its status line,
  returns to the desktop.

At its start gush runs `GEOULTRA/gushrc` if it exists (a script: set
variables, `PATH`), and reads the history of earlier sessions from
`GEOULTRA/gush_history`.

## The screen and keys

53 columns by 24 rows of text, with a status line on top showing the
current folder, the time and a close button.

| Key | |
| --- | --- |
| RETURN | run the line |
| DEL | delete the character before the cursor |
| INST | delete the character under the cursor |
| cursor left / right | move along the line |
| cursor up / down | the history: older / newer lines (128 kept, the newest 100 saved) |
| HOME | the cursor to the line's start |
| CLR | clear the screen |
| `<-` | complete the name before the cursor |
| `↑` (the key left of RESTORE) | types `\|` (elsewhere `^`) |
| C= + `:` `;` `↑` `-` `/` `*` `@` | type `{` `}` `\|` `_` `\` `~` `` ` `` (in every program, as in GEOS 2.0) |
| CTRL+A / CTRL+E | the line's start / end |
| CTRL+K / CTRL+U | cut the line after / before the cursor |
| CTRL+C, RUN/STOP | drop the line; stop `ls`, `more`, a copy |

A mouse click on the input line puts the cursor there.

**Character set:** gush always works with the English character set and
keyboard, also when Settings > System > Language > Programs is set to German: the
keys are the English (US) ones (Z and Y as printed, `:` `;` `@` as
printed) and the keys in the table above type the characters given
there. A German file name with umlauts shows in gush as `{ | } ~ [ \ ]`
(the same bytes German GEOS stores; copying and opening such files work
as usual). A program or desk accessory started from gush gets the German
keyboard again, and so does the desktop when gush ends.

**Completion:** `<-` completes the word before the cursor from the names
in its folder; a line's first word also from gush's commands. Pressing
`<-` again when nothing more can be added lists the names that fit.

## Paths

| Path | |
| --- | --- |
| `/a` ... `/d` | GEOS drives A-D (their folders and 1581 partitions) |
| `/e` | the system drive, read-only (`/e/bin`: external commands) |
| `/usb0`, `/usb1`, `/usb2`, `/sd` | the Ultimate's file system |
| `/` | the list of the above |

Relative paths, `.` and `..` work as usual. A drive's name and a colon
switches drives as on DOS: `b:` goes back to the folder you were last in
on drive B. On GEOS drives names are exact and case-sensitive; on the
Ultimate case-insensitive. GEOS allows "/" in a file's name (such as a
photo album named `MONTH/YEAR`); in a path type it as `\/`:
`cp /c/MONTH\/YEAR /b`. Completion with the <- key and patterns such as
`MON*` write it so for you. GEOS files copied onto the Ultimate become
`name.cvt` and come back as GEOS files; `-R` copies raw.

## Command lines

- **Words** are separated by spaces. `"..."` and `'...'` keep spaces;
  `\` takes the next character as it is.
- **Wildcards** `*` and `?` in a word's last part are replaced by the
  matching names.
- **Variables:** `NAME=value` sets one; `$NAME` or `${NAME}` uses it,
  also inside `"..."` but not inside `'...'`. `set` lists them, `unset
  NAME` removes one. `$?` is the last status: 0 when the line worked.
- `;` separates statements; `#` at a word's start begins a comment.
- **Redirection:** `> file` (new), `>> file` (appended), `< file`
  (input).
- **Pipes:** `a | b | c`, each command's output the next one's input
  (at most 32 KB per stage).

## Control flow and scripts

```
if test -f letter; then echo file; else echo none; fi
while read LINE; do echo "> $LINE"; done < list
for F in *.cvt; do cp $F /a; done
```

`elif` works as in sh. Blocks nest (16 open at most). Conditions are
commands: their status decides (0 is true). `test EXPR`
and `[ EXPR ]` take `-e`, `-f`, `-d path` (exists, file, folder), `-z`,
`-n word` (empty, not empty), `a = b`, `a != b`, numbers with `-eq -ne
-lt -le -gt -ge`, and `! EXPR`. `read NAME...` reads a line into
variables.

A plain text file whose name is typed runs as a script; so does `source
file [words]`. A program file (PRG) on a GEOS drive typed by its name
runs in BASIC, after a question (see "BASIC programs"; `-f` does not
ask). In a script `$0` is its path, `$1`-`$9` its words, `$#`
their number; `exit N` ends it with status N.

## Commands

| Command | |
| --- | --- |
| `ls [-l] [path...]` | list; `-l` with type, size, date and the short name |
| `cd [path]`, `pwd` | change / show the current folder |
| `cp [-frR] source... target` | copy; asks before overwriting unless `-f`; `-r` folders; `-R` raw (no CVT) |
| `mv [-fR] source... target` | move or rename |
| `rm [-f] path...` | delete (asks unless `-f`) |
| `mkdir [-t tracks] path...`, `rmdir path...` | folders (`-t`: a 1581 partition's size) |
| `cat [path...]`, `more [path...]` | show files; `more` a page at a time |
| `df [path]` | free and total space |
| `validate [path]` | check the disk of a drive and make its BAM anew (below) |
| `mount`, `mount image /drive`, `umount /drive` | the drives' images; mount or unmount one |
| `mkimg [-t tracks] type path [name]` | a new empty `d64`, `d71`, `d81` or `dnp` image |
| `free` | the REU's use |
| `turbo [-s] [step]` | the speed (0-15); `-s` saves it |
| `date [YYYY-MM-DD HH:MM[:SS]]` | show or set the clock |
| `ntp [server]` | set the clock from a time server |
| `reboot` | write the drives back and restart GeoUltra |
| `ifconfig` | the Ultimate's network interfaces (net0, net1, ... as the Ultimate names them): address, netmask, gateway and MAC address, or "link down" or "disabled" |
| `wget [-O name] http://host[:port]/path` | download a file over HTTP (no HTTPS) |
| `echo`, `clear`, `help [command]`, `exit [N]` | |
| `set`, `unset`, `source`, `test`, `[`, `read`, `true`, `false` | variables, scripts, conditions |

A word that is no command is looked for as a program: by its path, in
the current folder, the root of each drive A-D, and the folders in
`PATH` (`/e/bin:/USB0/GEOULTRA/bin`). A GEOS application is started (a
document after its name is passed to it: `geoWrite letter`); a desk
accessory runs and returns to gush; an external command (a GEOS file
of class `gush cmd`) runs inside gush; a text file runs as a script.
Your own external commands go into `GEOULTRA/bin`
(docs/reference/GUSH_COMMANDS.md explains how to write them).

Two external commands come with GeoUltra in `/e/bin`: `wc [files]`
(lines, words and bytes) and `gufetch`, the system at a glance: a small
GU logo beside GeoUltra's version and build, the machine (the
Ultimate's name for it), the speed, the REU, drives a-e with their
images and free blocks, the tasks, the print queue, the desktop's
theme, the network address, the date and time and the NTP server.
`gufetch -s` gives the same lines without the logo, for scripts and
files (`gufetch -s > info.txt`). The Ultimate's firmware version is not
shown: the C64 cannot ask the Ultimate for it.

## validate: checking a disk

`validate /c` checks the disk in drive C (`validate` alone: the current
drive; an image you went into with `cd` is checked too, drive E and the
system fonts are not). It follows every block the disk uses: the
directory header and BAM, the GEOS border block, the directory pages,
and per file its header block, its chain or its VLIR index and each
record; on a native drive each folder in turn. A link outside the disk,
a block that cannot be read and a block used twice are errors.

All well: the files and blocks it found, and the BAM is written anew
from them, so blocks the BAM wrongly had in use are freed and blocks it
wrongly had free are taken:

    $ validate /c
    3 files, 107 blocks in use
    the BAM written anew: 1 block freed, 0 taken

An error stops the check and leaves the disk as it was. Three lines say
which part is bad, what is wrong with which block, and the block before
it, where the chain can be cut (with a block editor) to repair it:

    $ validate /c
    notes: the file is bad
    a link to 99/0, outside the disk
    the block before it: 17/1

The checks and reports follow **Super Validate 64/128** by Paul B.
Murdaugh (ReRUN, 1992), with his kind permission; GeoUltra's code is
its own. A 1571's second BAM track (53) is left as it is, and a 1581's
partitions are counted as a whole, not checked inside. On the desktop:
see "Checking a disk".

# Files on the stick

GeoUltra's home folder `GEOULTRA` (on `/USB0`, `/USB1`, `/USB2` or `/SD`, the
first found):

| File or folder | |
| ------- | ------------------------------- |
| `MOUNTS.INI` | the images mounted at the start (`[drives]`, `A=` ... `D=`) |
| `SETTINGS.INI` | the settings (below) |
| `RECENT.INI` | the recent documents |
| `HIBERNAT.BIN` | a hibernated session |
| `FONTS.DNP` | the system fonts |
| `THEMES/` | the themes |
| `BACKUP/` | a copy of each image (up to 2 MB, or all with `backup=all`) before its first write after mounting |
| `print/` | PDF and PostScript files |
| `fonts/` | font CVTs to install (the top) and a library (subfolders) |
| `bin/` | your own gush commands |
| `gushrc`, `gush_history` | gush's start script and history |

The main keys of `SETTINGS.INI` (Settings writes them; you can edit
them on a PC while GeoUltra is not running):

```
[system]
start=gush           (gush instead of the desktop)
serial=12AB          (none: the boot disk's; 4755: GeoUltra's own)
protection=bypass    (the bypass; leave out for off)
y2k=off              (no year-2000 correction, see "Limits"; on without it)
backup=off           (no backup copy in BACKUP/ before an image's first write;
                      without the key: images up to 2 MB; backup=all: every image)
diskfonts=hide       (programs' font lists: only the system fonts)
autoexec=/a/CONFIGURE (one line per auto-exec program, in order)
reu=6                (the area for programs' REU and the print queue, MB: 4-8; default 6)
legacy=1024          (each task's own REU, KB: 512-4096; default 512)
reumax=2048          (a program's REU at most with what it borrows, KB: 512-4096; default 2048)
tasks=4              (task slots, 1-8; default 4)
spool=512            (the print queue's part never lent, KB: 128-2048; default 1024)

[desktop]
theme=GeoUltra
view=list            (list, icons, detailed)
sort=name            (name, date, size; "-" in front: reversed)
clock=24             (24, 12, off)
toolbar=16           (16: two lines, 8: one line, off)
panes=1              (1: one list, 2: two panes)
printer=GU Epson FX-80

[print]
fastbus=on           (the GU Epson and MPS drivers send faster)
paper=letter         (GU PostScript; A4 without it)
pslook=c64           (GU PostScript; real text without it)

[serials]
geoWrite=58B5        (an application's own serial, by its class)

[favourites]
/usb0/geoultra
```

# Limits and known problems

- **Ultimate 64 family only** in this version. The Ultimate II+ (on a
  C64) and the C128 follow later.
- **No real disk drives** on the serial bus yet; GEOS drives are disk
  images.
- **Not every GEOS application runs.** See "What was tested".
  Applications that check for an original disk (copy protection on the
  disk itself) need the bypass, which is off by default.
- **geoPublish** runs and prints (tested with the copy supplied with the
  C64 Ultimate). Versions of programs patched for MegaPatch 3 or made
  for Wheels can need those systems' own additions, which GeoUltra does
  not have yet (GitHub issue #13); use the original version.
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
  the first 376 entries' icons in the REU.
- `wget` speaks plain HTTP only (no HTTPS, no redirects).
- The REU holds about 7.3 MB of disk images for all mounted drives
  together with the default area for programs (117 banks of 64 KB;
  from 5.3 MB with an area of 8 MB to 9.3 MB with 4 MB, Settings >
  Storage > REU). An image that does not fit is not mounted.
- A program that is still printing cannot be switched away from; with
  the task slots filling the older applications' REU, the print queue is
  small (see "The print queue").

# What was tested

On an **Ultimate 64-II** with firmware 3.15a and in **VICE 3.10** (with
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

# Appendix: error numbers

Error numbers come from three places, each with its own way of writing
them:

- **A program's own message box**, such as geoWrite's "Error I:05
  opening file" (German geoWrite: "Fehler I:05"). The program shows it,
  not GeoUltra; the number after "I:" (for I/O) is the GEOS disk error
  in hexadecimal, from the first table.
- **The desktop**: the common errors in words ("Not found.", "The
  drive cannot be written to."), any other as "failed: error $XX"
  (hexadecimal, first or second table).
- **gush**: errors in words ("no such file or folder"), any other as
  "error N" (decimal: N = 5 is $05). `$?` holds the last line's number.

## GEOS disk errors

The numbers every GEOS program can get back from the system (HG2G
chapter 20; the same on GeoUltra). "Usually" says what the number most
often means on GeoUltra.

| Number | Name | Meaning | Usually on GeoUltra |
|---|---|---|---|
| $01 | NO_BLOCKS | not enough free blocks | the disk image is full |
| $02 | INV_TRACK | a track or sector that is not on the disk | a damaged file; check the disk with validate |
| $03 | INSUFF_SPACE | not enough room for the file | the disk image is full: delete files, or use a larger image (a DNP) |
| $04 | FULL_DIRECTORY | no free directory entry | a D64 holds 144 files, a D81 296: use a folder on a DNP |
| $05 | FILE_NOT_FOUND | the file is not there | another drive or folder than the program looks in; a program's own file or font missing; before Beta 3: a document in another folder than its program on the same drive (issue #47) |
| $06 | BAD_BAM | the disk's block map does not agree | check the disk with validate |
| $07 | UNOPENED_VLIR | a VLIR file used before it was opened | an error in the program |
| $08 | INV_RECORD | a VLIR record that does not exist | a damaged or incomplete file |
| $09 | OUT_OF_RECORDS | a VLIR file has no free record left (127) | the document is too large for the program |
| $0A | STRUCT_MISMAT | the file has another structure than expected | not the kind of file the program expects |
| $0B | BFR_OVERFLOW | the file is larger than the program's buffer | the file is too large for the program |
| $0C | CANCEL_ERR | the operation was cancelled | you cancelled it |
| $0D | DEV_NOT_FOUND | the drive is not there | no disk image on that drive letter |
| $0E | INCOMPATIBLE | (GEOS 128) a program for the other mode | a 40- or 80-column program in the wrong mode |
| $20-$25, $27-$2E | HDR_NOT_THERE ... BYTE_DEC_ERR | read and write errors of a real disk drive | not expected from GeoUltra's drives, which are disk images in the REU |
| $26 | WR_PR_ON | the disk is write protected | drive E (GeoUltra's system drive), or an image the Ultimate cannot write |
| $73 | DOS_MISMATCH | a disk of another DOS version | a disk that is not a GEOS or CBM disk |

## GeoUltra's own errors

From the file engine (the desktop, gush, GU Folder and the other tools
use it).

| Number | Meaning |
|---|---|
| $40 | a file or folder of that name is there already |
| $41 | the folder is not empty |
| $47 | cancelled |
| $48 | no more entries in a listing (not an error to see) |
| $49 | a bad path: too long, a name too long, or nothing named |
| $4A | not a folder |
| $4B | a folder, where a file was expected |
| $4C, $4D | an open file's handle unknown, or all handles in use |
| $4E | not supported on this kind of path (for example a program started from inside a disk image that is not mounted: mount it first) |
| $4F | the Ultimate refused (its own file system said no) |
| $50 | drive E or a disk image needs an empty drive letter A-D |
| $51 | the disk image is mounted on a drive: use that drive |
| $52 | the file is open in another task |
| $53 | no room for another task |

gush's own messages ("wrong words (see help)", "no answer in time" and
the others) always show in words.
