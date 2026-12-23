---
title: GeoUltra Companion
subtitle: "The PC program for GeoUltra: upgrading and prints. Version 0.1"
---

<!-- toc -->
<ul>
<li><a href="#about-the-companion">About the Companion</a>
</li>
<li><a href="#starting-it">Starting it</a>
</li>
<li><a href="#on-the-ultimate">On the Ultimate</a>
</li>
<li><a href="#adding-an-ultimate">Adding an Ultimate</a>
</li>
<li><a href="#upgrading-geoultra">Upgrading GeoUltra</a>
<ul>
<li><a href="#what-it-changes-on-the-stick">What it changes on the stick</a></li>
<li><a href="#going-back-to-the-old-version">Going back to the old version</a></li>
</ul></li>
<li><a href="#prints">Prints</a>
</li>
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
PostScript wrote.

This first version works with an installed GeoUltra on a C64 (Ultimate 64
family), one Ultimate at a time. The PC tools in a window are planned. It
cannot install GeoUltra for the first
time (the user manual, "Installing", describes that), and not the
version for the C128, which does not exist yet.

*The Companion and this manual were written with AI (Claude by
Anthropic, at Xander Mol's direction); the README's "Use of AI" tells
how AI is used in GeoUltra.* So far it was tested against simulated
Ultimates on a PC with Linux, not yet with a real one: make the copy of
the `GEOULTRA` folder (below) when you use it.

![The Companion's window, ready for an upgrade.](../images/companion.png)

*The Companion's window, ready for an upgrade.*

# Starting it

**From the source** (all systems): Python 3.11 or later with tkinter,
nothing else. In the folder of the GeoUltra source:

    python3 tools/companion.py

Python for Windows and macOS from python.org has tkinter. On Linux it
can be a package of its own: `sudo apt install python3-tk` on Debian and
Ubuntu, `sudo dnf install python3-tkinter` on Fedora.

**As a program of its own**, without Python, for Windows, macOS and
Linux: planned; there is no download yet.

At the start a picture with the version is shown for a moment; a click
or a key closes it at once. To start without it:

    python3 tools/companion.py --no-splash

The language is that of your PC, English or German; **Language** in the
menu changes it. Corrections of the German texts are welcome as an issue
on GitHub.

# On the Ultimate

The Companion uses two services of the Ultimate, both in its network
settings: the **FTP** server, to copy files, and the **web** service, to
see what the device is and whether GeoUltra runs. The PC and the
Ultimate must be in the same network.

# Adding an Ultimate

**With its address:** click **Add...**, type a name of your choice and
the address the Ultimate shows in its menu (for example 192.168.1.64),
then click **Find**: the Companion looks for the folder with
`geoultra64.crt`, the *start folder*, on the sticks and the SD card, up
to three folders deep. You can also type the folder, for example
`/USB0/GEOULTRA`.
On a full stick the search takes a while; it says where it is looking, and
folders it has found are in the list at once. **Stop** ends it.

**With the search:** click **Search...**, then **Search**. The Companion
asks each address of your local network (the 254 addresses that begin as
your PC's) whether it is an Ultimate. Choose one from the list and click
**Add...**.

You can add several Ultimates. Each action works on the one chosen in
the list, and says its name. **Check** asks the chosen one for its model
and reads the version of the `geoultra64.crt` in the start folder (without
"beta" and its number, unless the Companion installed it). The messages
also say which version GeoUltra last started, from `SETTINGS.INI` in the
`GEOULTRA` folder it uses: with such a folder on more than one device, the
one `home=` leads it to.

If the Ultimate has a network password, the Companion asks for it. It
keeps it until you close the program and never saves it. The Ultimate's
own connections are not encrypted: the password and all files go over
your local network as plain text.

# Upgrading GeoUltra

1. **On the C64:** save your documents and leave GeoUltra. Best is to
   switch the computer off and on and not to start GeoUltra: while it
   runs, files must not change underneath its mounted disk images.
2. **Choose the Ultimate** in the list.
3. **Choose the new version:**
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
`GEOULTRA/print` on the stick. The tab **Prints** shows what the Companion
fetched from the chosen Ultimate.

- **Fetch** copies the new files to the PC: into "GeoUltra prints" in your
  Documents folder, or the folder you choose under the list. The files stay
  on the Ultimate. A file that is still being written is left for later.
- A file from GU PostScript also gets a PDF beside it, made by the Companion
  itself. Fonts it does not have are drawn with Times or Helvetica, lines
  and words where they were; a message names them. PostScript of other
  programs (geoLaser) is fetched without a PDF, and so are files written
  by GeoUltra 0.9.3 Beta 4a and older: make those again in GeoUltra.
- **Open** (or a double click) shows the file in your PC's own program,
  **Print...** sends it to the PC's default printer, after a question.
- **Delete from the Ultimate...** removes the file from the stick, after a
  question. The copy on the PC stays; without one there the Companion does
  not delete.
- **Watch for new prints** looks again every few seconds; with it, new prints
  can be opened or printed at once.

A file on the PC is never written over by another one: the new one gets a
number behind its name.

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
(github.com/xahmol/geoultra/issues), with the text under **Messages**.

# What the Companion keeps and sends

- Its settings are in `.geoultra-companion.json` in your home folder:
  the list of Ultimates, the language, the folders for copies and
  prints. No passwords. Which prints were fetched is in
  `.geoultra-companion-prints.json` beside it.
- It contacts the Ultimates in your list, your local network when you
  click **Search**, and GitHub when you click **Check for a release** or
  install from there. Nothing else.
- A download from GitHub is compared with the size and checksum on the
  release page. Of an archive only GeoUltra's own files are used, after a
  check that they are what their names say.
