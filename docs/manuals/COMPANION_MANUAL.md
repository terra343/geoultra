---
title: GeoUltra Companion
subtitle: "The PC program for GeoUltra: upgrading, prints, disk images and pointers. Version 0.1"
---

<!-- toc -->
<ul>
<li><a href="#about-the-companion">About the Companion</a>
</li>
<li><a href="#starting-it">Starting it</a>
</li>
<li><a href="#the-window">The window</a>
</li>
<li><a href="#on-the-ultimate">On the Ultimate</a>
</li>
<li><a href="#adding-an-ultimate">Adding an Ultimate</a>
</li>
<li><a href="#web-pages-for-gulliver">Web pages for GUlliver</a>
</li>
<li><a href="#upgrading-geoultra">Upgrading GeoUltra</a>
<ul>
<li><a href="#what-it-changes-on-the-stick">What it changes on the stick</a></li>
<li><a href="#going-back-to-the-old-version">Going back to the old version</a></li>
</ul></li>
<li><a href="#prints">Prints</a>
</li>
<li><a href="#pointers">Pointers</a>
<ul>
<li><a href="#drawing">Drawing</a></li>
<li><a href="#pictures-and-sprites">Pictures and sprites</a></li>
<li><a href="#saving-and-choosing">Saving and choosing</a></li>
</ul></li>
<li><a href="#disk-images">Disk images</a>
<ul>
<li><a href="#your-images-are-safe">Your images are safe</a></li>
<li><a href="#copying-to-and-from-the-pc">Copying to and from the PC</a></li>
<li><a href="#looking-at-a-file">Looking at a file</a></li>
<li><a href="#images-on-the-ultimate">Images on the Ultimate</a></li>
</ul></li>
<li><a href="#when-something-goes-wrong">When something goes wrong</a>
</li>
<li><a href="#what-the-companion-keeps-and-sends">What the Companion keeps and sends</a>
</li>
</ul>
<!-- /toc -->

# About the Companion

GeoUltra Companion is a program with a window for a PC (Windows, macOS,
Linux). It upgrades GeoUltra on your Ultimate over the network: the new
version goes to the stick, is checked there, and the old one is kept. And
it fetches your prints from the Ultimate and makes PDFs of those GU
PostScript wrote, and of the geoWrite documents and geoPaint pictures in a
disk image on the PC. It also shows and changes what is in GEOS disk images,
without starting GEOS.

This first version works with an installed GeoUltra on a C64 (Ultimate 64
family), one Ultimate at a time. The PC tools in a window are planned. It
cannot install GeoUltra for the first
time (the user manual, "Installing", describes that), and it cannot install or
upgrade GeoUltra128, the version for the C128; your own pointers do
go to GeoUltra128's folder too.

*The Companion and this manual were written with AI (Claude by
Anthropic, at Xander Mol's direction); the README's "Use of AI" tells
how AI is used in GeoUltra.* Finding the Ultimate and fetching
prints were tried on Windows with a real Ultimate 64; the upgrade so far
only with simulated Ultimates on a PC with Linux: make the copy of the
`GEOULTRA` folder (below) when you use it.

![The Companion's window, ready for an upgrade.](../images/companion.png)

*The Companion's window, ready for an upgrade.*

# Starting it

**From the source** (all systems): Python 3.11 or later with tkinter,
nothing else. In the folder of the GeoUltra source:

    python3 tools/companion.py

Python for Windows and macOS from python.org has tkinter. On Linux it
can be a package of its own: `sudo apt install python3-tk` on Debian and
Ubuntu, `sudo dnf install python3-tkinter` on Fedora.

**As a program of its own**, without Python: on the release page on GitHub
from 0.9.5 Beta 6 on. The programs are not signed, so the system warns at
the first start:

- **Windows:** `GeoUltra-Companion.exe`. When Windows says that it protected
  your PC: **More info**, then **Run anyway**.
- **macOS:** two versions: `GeoUltra-Companion-macos-apple-silicon.zip` for
  Macs with an M1 or later, `GeoUltra-Companion-macos-intel.zip` for Intel
  Macs (Beta 6 had the Intel version only). Unpack it and start the program
  once; macOS refuses it. Then System Settings > Privacy & Security, and
  there **Open Anyway**. A user reports that the Apple silicon version, built
  from the source, works well on their own Mac. Other reports are welcome.
- **Linux** (x86-64): `GeoUltra-Companion-x86_64.AppImage`. Make it
  executable first, in its properties or with `chmod +x`.

At the start a picture with the version is shown for a moment; a click
or a key closes it at once. To start without it:

    python3 tools/companion.py --no-splash

The language is that of your PC when the Companion has it, else English;
**Language** in the menu changes it. There are English, German, Danish, Dutch,
Finnish, French, Italian, Norwegian, Polish, Spanish and Swedish. The texts
were translated with AI. The Dutch ones were checked by a native speaker; the
others, except English and German, are unreviewed drafts. Corrections are
welcome as an issue on GitHub.

# The window

At the top, one line names the chosen Ultimate, its address and the version
of GeoUltra on it; a click on it goes to the list of Ultimates. Under it are
five tabs:

- **Ultimates**: find, add, edit, check and remove them; the one chosen
  there is the one the other tabs work with;
- **Upgrade**: puts a new version of GeoUltra on it;
- **Prints**: fetches its prints;
- **Pointers**: draws mouse pointers of your own and puts them on it;
- **Disk images**: shows and changes what is in GEOS disk images.

The Companion opens on the tab you used last, with the Ultimate you chose
last; with no Ultimate in the list, on **Ultimates**. With the keyboard,
Ctrl+Tab goes to the next tab, and the arrow keys do when a tab has the
focus.

At the bottom is the last message; **All messages** shows them all. While
the Companion works there is a progress bar with **Stop** above it.

# On the Ultimate

The Companion uses two services of the Ultimate, both in its network
settings: the **FTP** server, to copy files, and the **web** service, to
see what the device is and whether GeoUltra runs. The PC and the
Ultimate must be in the same network.

# Adding an Ultimate

On the tab **Ultimates**:

**With its address:** click **Add...**, type a name of your choice and
the address the Ultimate shows in its menu (for example 192.168.1.64),
then click **Find**: the Companion looks for the folder with
`geoultra64.crt` or `geoultra128.crt`, the *start folder*, on the sticks and the SD card, up
to three folders deep. You can also type the folder, for example
`/USB0/GEOULTRA`.
On a full stick the search takes a while; it says where it is looking, and
folders it has found are in the list at once. **Stop** ends it.

**With the search:** click **Search...**, then **Search**. The Companion
asks each address of your local network (the 254 addresses that begin as
your PC's) whether it is an Ultimate. Choose one from the list and click
**Add...**.

You can add several Ultimates. Each action works on the one chosen in
the list, and says its name; the line at the top shows which one that is.
**Check** asks the chosen one for its model
and reads the version of the cartridge file in the start folder (without
"beta" and its number, unless the Companion installed it). The messages
also say which version GeoUltra last started, from `SETTINGS.INI` in the
`GEOULTRA` folder it uses: with such a folder on more than one device, the
one `home=` leads it to.

If the Ultimate has a network password, the Companion asks for it. It
keeps it until you close the program and never saves it. The Ultimate's
own connections are not encrypted: the password and all files go over
your local network as plain text.

# Web pages for GUlliver

GUlliver is GeoUltra's web browser (in development). With **Web pages for
GUlliver** on the tab **Ultimates** switched on, it gets its web pages,
their pictures and its searches through this PC, as long as the Companion
runs. Choose the Ultimate in the list first: GUlliver there
then finds the PC by itself. Without the PC, pages that need no https
still come, without pictures. When GUlliver says that the gateway does not
answer, allow GeoUltra Companion for private networks in the PC's firewall.
Only computers of your own network are answered.

**Web search...** chooses what a search in GUlliver (C= S) asks. Put a tick
at one service, or at several, and set their order with the arrows: what they
find comes on one page in that order. The others are a link each at its end.

- **BoingSearch** finds the whole web. It was made for the Amiga. Your words
  go to it without encryption.
- **Wikipedia**, in the language of the Companion.
- **Wiby** finds small sites made as in the web's first years.
- **Brave Search** finds the whole web, with a key of your own. Brave wants a
  credit card for it; look at its page for the price and what is free.
- **Marginalia** finds small sites with much text, which suit GUlliver. The
  key is free for non-commercial use; you ask its maker for it by e-mail.
- **SearXNG** is a search server that you run yourself, on this PC or another
  computer at home: enter its address, for example `192.168.1.20:8080`. It
  must give its results as JSON: add `json` to `formats` under `search:` in
  its `settings.yml` and start it again.

At the start the first three have a tick. **How to get it** opens a service's
own page, **Test** tries a search. A key is kept, readable, in the Companion's
settings on this PC (`.geoultra-companion.json` in your home folder), and goes
only to its service. Every service you tick sees the words you search for.
BoingSearch, Wiby and FrogFind (the last link, which does not always answer)
are free services that someone pays for: they take donations.

# Upgrading GeoUltra

1. **On the C64:** save your documents and leave GeoUltra. Best is to
   switch the computer off and on and not to start GeoUltra: while it
   runs, files must not change underneath its mounted disk images.
2. **Choose the Ultimate** on the tab **Ultimates**.
3. **Choose the new version** on the tab **Upgrade**:
    - *Newest release on GitHub*: click **Check for a release**. **Betas
      too** is ticked: until GeoUltra 1.0 there are only betas, and
      nothing is found without it. The Companion never looks for
      a new version by itself.
    - *Release archive on this PC*: click **Choose...** and pick the
      `geoultra-<version>-crt.zip` you downloaded.
4. **Tick what you want besides:**
    - the manuals (PDF) copied to the start folder;
    - the sample documents copied to the folder `samples` in the start
      folder;
    - first a copy of the whole `GEOULTRA` folder to a folder on this
      PC. Hidden files are not in it (the Ultimate does not list them).
      With large disk images or a hibernated session in `GEOULTRA` this
      takes a while.
5. Click **Upgrade...** and answer the question. **Stop** ends the work
   and leaves the old version in place, until the last step, which
   takes a moment and is always finished.
6. **Start the new `geoultra64.crt`** in the Ultimate's file browser. It
   says once that GeoUltra was updated. A session hibernated by the old
   version cannot be resumed; it is kept as `HIBERNAT.OLD`.

If GeoUltra is the Ultimate's start-up cartridge, the Ultimate starts
its own copy of `geoultra64.crt` in its flash memory. The Companion does
not change that copy: set the new one in the Ultimate's menu.

## What it changes on the stick

In the start folder:

- `geoultra64.crt` and `geoultra64.cfg` are the new ones;
- the old ones are `geoultra64-<old version>.crt` and `.cfg` (with `-2`
  and so on when there is a different backup of that name). Backups are
  never deleted by the Companion; delete old ones yourself when you do
  not need them;
- the manuals and samples if you ticked them. A sample disk you changed
  is kept as `geoultra-samples-<old version>.d81`.

Your own files are not written: the settings, mount list, disk images,
fonts and prints in `GEOULTRA` stay as they are, also when `GEOULTRA` is
the start folder.

## Going back to the old version

In the Ultimate's file browser run `geoultra64-<old version>.crt`; it
finds its `.cfg` by its name. To go back for good, choose the old
release's archive in the Companion and upgrade to that; it notes that
the version is older. The release notes say whether a version's settings
can be used by an older one.

# Prints

GeoUltra's PDF drivers and GU PostScript write into the folder
`print` in `GEOULTRA` on the stick, GeoUltra128's in `GEOULTRA128`. The
Ultimate's own printer emulation, used by GU Epson FX-80 and GU Commodore
MPS, saves its pages there too. The Companion looks in both folders. The tab
**Prints** shows what it fetched from the chosen Ultimate.

- **Fetch** copies the new files to the PC: into "GeoUltra prints" in your
  Documents folder, or the folder you choose under the list. The files stay
  on the Ultimate. A file that is still being written is left for later.
- A file from GU PostScript also gets a PDF beside it, made by the Companion
  itself. Fonts it does not have are drawn with Times or Helvetica, lines
  and words where they were; a message names them. PostScript of other
  programs (geoLaser) is fetched without a PDF, and so are files written
  by GeoUltra 0.9.3 Beta 4a and older: make those again in GeoUltra.
- The pages of GU Epson FX-80 and GU Commodore MPS are pictures, one PNG file a page;
  they are fetched as they are.
- **Open** (or a double click) shows the file in your PC's own program,
  **Print...** sends it to the PC's default printer, after a question. Both
  work on one file at a time.
- **Several files** can be chosen: Ctrl+click adds or takes away one,
  Shift+click takes all up to there, **Select all** (or Ctrl+A) takes all.
  When files whose copy on the PC has gone are chosen, **Fetch** brings back
  only those (with nothing chosen: all of them), besides the new ones.
- **Make PDF** makes the PDF of the chosen GU PostScript files that have
  none: when it was removed on the PC, for example.
- **Delete...** removes the chosen files from the stick, **Delete all...**
  every fetched file in the list. There is one question, with the number of
  files and their names (a long list is shortened). The copies on the PC
  stay; a file without one there is not deleted. A file that cannot be
  deleted is named with the reason, and the others are still deleted. Files
  not fetched yet are never deleted. **Stop** ends it after the file it is
  at.
- **From a disk image...** makes PDFs of the geoWrite documents and geoPaint
  pictures in a disk image on the PC (D64, D71, D81 or DNP), without starting
  GEOS and without an Ultimate. Choose them in the list, A4 or Letter, then
  **Make PDF**. The image is only read. Fonts are taken from the image's main
  folder; text in a font that is not there has the system font, and a
  message says so. A geoPaint picture is one page in its colours.
  **Letters of geoWrite documents** chooses how the text looks: in dots, as
  GEOS prints it, or smooth. Smooth letters take the place of the common text
  fonts: Helvetica for California, University and the system font, Times for
  Roma, Courier for Commodore, for instance. Each word stays where it is, so
  lines and pages do not change. Fonts for symbols, pictures and headings,
  and versions for other languages than English and German, stay in dots.
- **Watch for new prints** looks again every few seconds; with it, new prints
  can be opened or printed at once.

A file on the PC is never written over by another one: the new one gets a
number behind its name.

# Pointers

GeoUltra can show a mouse pointer of your own (Settings > Look > Pointer,
"Own"). The tab **Pointers** draws one, and keeps the pointers on the chosen
Ultimate, in the folder `POINTERS` of GeoUltra's folder, in order. The
folder is made when it is missing. When the stick has both GeoUltra's
folder and GeoUltra128's (`GEOULTRA128`), every change is made in both.

## Drawing

- Choose **40 columns** (the C64, and the C128's 40 columns: 24 x 21 dots,
  one colour) or **80 columns** (GeoUltra128 only: 16 x 8 dots, half as
  wide, black, white or see-through). They are two pictures of the same
  pointer. Without one for 80 columns GeoUltra128 shows the classic arrow
  there.
- The left mouse button does what is chosen beside the drawing: **Draw**,
  **Erase**, **White** (80 columns) or **Hot spot**, the dot that points,
  with a red frame. The right button always erases.
- **Mirror**, **Turn over**, **Invert**, **Clear** and the arrows under
  **Move** change the whole picture. **Undo** and **Redo** (Ctrl+Z and Ctrl+Y
  after a click on the drawing) go back and forth.
- **From 40 columns** makes a first picture for 80 columns out of the other
  one, to be touched up by hand; **White edge** puts white around the black
  dots, so that the pointer can be seen on black.
- **Colour in 40 columns**: Settings takes the colour over when you choose
  the pointer. "as in Settings" leaves the colour set there; the drawing
  then shows blue, GeoUltra's own.
- **New** starts with an empty drawing or one of GeoUltra's four pointers.

## Pictures and sprites

**Import...** takes a picture or a sprite into the drawing:

- Pictures: PNG and GIF, and with Pillow (`pip install pillow`) also JPG, BMP
  and others. A larger one is made smaller, or you take a part of it. **Dark
  from** decides which pixels count as dark. In a picture with transparency
  the pixels that are not transparent count.
- Sprites: SpritePad files (`.spd`) and raw sprites of 63 or 64 bytes
  (`.prg`, `.bin`, `.spr`, `.raw`). With several in the file, choose one.
  Multicolour sprites cannot be used, as a pointer has one colour. Raw
  files do not say whether they are multicolour: such a sprite looks wrong
  in the preview.

## Saving and choosing

- Give the pointer a **Name** (at most 15 letters, digits, spaces, - or _, a
  letter first) and click **Save on the Ultimate**. There is a question
  before one with that name is replaced.
- In GeoUltra, choose it in Settings > Look > Pointer, with - and + after
  "Own". GeoUltra may be running while you save: it reads the folder at
  each click there.
- **Show the list** reads the names from the Ultimate; **Open** (or a double
  click), **Rename...** and **Delete...** work on the one chosen. When you
  rename or delete the pointer GeoUltra uses, choose another one in
  Settings.
- **Open file...** and **Save file...** do the same on the PC. The files are
  text, as those of `mkpointer` (tools manual). Comments in a file written
  by hand are lost when the Companion saves it.

# Disk images

The tab **Disk images** works with GEOS disk images (D64, D71, D81 and DNP)
without starting GEOS. It has two sides. Each shows a folder of the PC, the
inside of a disk image, or a folder of the chosen Ultimate; the path of the
side in use is in bold.

- **PC folder...**, **Open image...** and **Ultimate** choose what a side shows;
  a double click goes into a folder or an image, **Up** goes back.
- **Copy to the other side** copies the chosen files. Several are chosen with
  Shift and Ctrl. Dragging them to the other side does the same.
- A click with the **right mouse button** on a file shows a menu with what can be
  done with it.
- A click on the title of a **column** sorts the list by it, a second click the
  other way round, a third shows the order on the disk again. This changes the
  view only, not the image.
- **Rename...**, **Delete...**, **New folder...** (DNP only) and **Undo**
  change the image, not the PC's own files. **New disk image...** makes an
  empty one.
- **Order** changes the order of the files in the image, as GEOS shows them: the
  chosen files one place up or down, to the top or to the end, or all of them by
  name or by kind.
- **Large icons** switches between a list and the files' GEOS icons.
- Keys: Return opens, Backspace goes up, F2 renames, F5 copies, Del deletes,
  Ctrl+Z undoes, Alt with the cursor keys moves the chosen files up or down.

In the program without Python, files can also be dragged in from the PC's own
file manager. From the source that needs `pip install tkinterdnd2`.

## Your images are safe

A change is made on a copy, checked, and only then written. When something does
not fit or fails, the image stays as it was. Before the first change after you
open it, the image is kept beside it, as `NAME.backup.d81` for example; the
next time that copy is replaced.

An image with damaged files, or whose map of free blocks is wrong, can be read
but not changed; the line under the list says why. In GEOS, "Validate" puts the
map in order.

Do not open an image here that an emulator is using.

## Copying to and from the PC

- A GEOS file becomes a `.cvt` file on the PC, with everything in it, and a GEOS
  file again when it is copied to an image. Other files are copied as they are,
  their names in capitals and at most 16 characters long.
- Word documents (`.docx`), Markdown texts (`.md`) and pictures can become
  geoWrite and geoPaint documents: the Companion asks. From the source, pictures
  need `pip install pillow`.
- Files of the type REL and the partitions of a 1581 image are shown, but not
  copied.

## Looking at a file

**Show the file...** or a double click shows a file's icon, class, author,
description and size, and for these kinds what is in it: geoWrite documents and
text scraps as text, geoPaint pictures, photo scraps, photo albums and fonts.
**Previous file** and **Next file** go through the folder.

**Save as...**, also in the tab itself and in the menu of the right mouse button,
saves it for other programs: a geoWrite document as PDF, Word,
Markdown or text, a geoPaint picture as PNG or PDF, other pictures as PNG.

## Images on the Ultimate

**Ultimate** shows the storage of the Ultimate chosen in the first tab. Whole
disk images can be copied to a folder there, and all files from there to the
PC; what arrives on the stick is read back and compared. To change an image on
the stick, copy it to the PC, change it, and copy it back.

An image that is there already is only replaced after a question, and not while
GeoUltra runs on that computer: it could have the image open and damage it. A
C128 cannot be asked this, so make sure yourself.

# When something goes wrong

**"GeoUltra (or GEOS) is running"**: nothing was changed. Leave
GeoUltra, switch the computer off and on, try again.

**"GeoUltra is still in the memory ..."** or **"It could not be checked
..."**: the Companion cannot be sure. Answer yes only when you know that
GeoUltra is not running, for example because you see the BASIC screen.

**The connection broke while copying**: the old version is still in
place. Files that end in `.part` can be left in the start folder; the
next upgrade uses the names again. Start the upgrade again.

**"The last step ... did not finish"**: both versions are whole on the
stick, but `geoultra64.crt` can be missing. Start the upgrade again when
the Ultimate answers. Or do it by hand in the Ultimate's file browser:
rename `geoultra64.crt.part` to `geoultra64.crt`.

**No Ultimate found, or no answer**: is it switched on, and is the web
service on in its network settings? After long use the Ultimate's
network can hang; switch it off and on. The search only covers networks
with addresses like 192.168.1.x up to 254 devices; use **Add...** in
others.

**GeoUltra does not start normally after the upgrade**: hold CTRL while
it starts (the user manual, "Upgrading from an earlier version").

**Help > Info about GeoUltra Companion** shows the version, the build and
your system. **Copy** puts these lines on the clipboard, for a bug
report; there are no names, folders or addresses of yours in them.

Please report problems as an issue on GitHub
(github.com/xahmol/geoultra/issues), with the text under **All messages**.

# What the Companion keeps and sends

- Its settings are in `.geoultra-companion.json` in your home folder:
  the list of Ultimates, the language, the folders for copies and
  prints, and for the disk images the PC folder of each side and the choice of
  large icons. No passwords. Which prints were fetched is in
  `.geoultra-companion-prints.json` beside it.
- It contacts the Ultimates in your list, your local network when you
  click **Search**, and GitHub when you click **Check for a release** or
  install from there. With **Web pages for GUlliver** on, it also fetches the
  pages, pictures and files that GUlliver asks for, sends your search words to
  the services with a tick, and writes this PC's address into GeoUltra's folder
  on the chosen Ultimate. Nothing else.
- A download from GitHub is compared with the size and checksum on the
  release page. Of an archive only GeoUltra's own files are used, after a
  check that they are what their names say.
