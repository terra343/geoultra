# GeoUltra roadmap

What is planned, what is being looked into, and what is known not to
work yet. Please check this list before opening an issue: if your idea or
problem is here, a comment on the linked issue helps more than a new one.
Anything not listed is welcome as a new issue
(see [CONTRIBUTING.md](../CONTRIBUTING.md)).

This is a plan, not a promise: there are no dates, and the order can
change. The details and the reasons behind each item are in the design
record, [docs/design/DESIGN.md](design/DESIGN.md).

## Fixed in 0.9.6 Beta 7 (released 2026-12-29)

- All of the Ultimate's devices from its root listing instead of a fixed list (usb0-usb2, sd): any local device in paths, the desktop's sidebar and gush showing what the Ultimate lists, the home folder searched on up to seven USB devices and the SD card (never on the network or in Temp) ([#14](https://github.com/xahmol/geoultra/issues/14)): done; the Ultimate's FTP servers (`/ftp`: browse, copy, mount read-only) follow in 1.1
- Reported by Werner on forum64.de after Beta 6: the scroll bar in Settings > Drives ([#149](https://github.com/xahmol/geoultra/issues/149)), Save in Settings in 80 columns ([#150](https://github.com/xahmol/geoultra/issues/150)), a fresh restart on the screen in use ([#151](https://github.com/xahmol/geoultra/issues/151))
- GeoUltra128 on NTSC C128s ([#152](https://github.com/xahmol/geoultra/issues/152)), reported by Bruce Thomas on a C128DCR: fixed, confirmed by Bruce Thomas and CeeAytch
- The desk accessory ScreenPhoto on GeoUltra 64 ([#156](https://github.com/xahmol/geoultra/issues/156)), reported by Fritigern
- GeoUltra128: the black background after VDC Solitaire and VDC Tet ([#161](https://github.com/xahmol/geoultra/issues/161)), reported by Bruce Thomas, and the height of the 80-column picture on NTSC ([#159](https://github.com/xahmol/geoultra/issues/159))
- GeoUltra128: the 80-column screen after MahJong VDC ([#157](https://github.com/xahmol/geoultra/issues/157)), reported by Bruce Thomas: fixed, confirmed on a real C128
- Programs made with geoBASIC on GeoUltra128 ([#158](https://github.com/xahmol/geoultra/issues/158)): fixed, confirmed on a real C128
- GeoUltra128: geoBASIC, and programs that put routines of their own in place of jump table entries (P/S-Editor, Silben, Album Timer): done ([#146](https://github.com/xahmol/geoultra/issues/146)); on both machines, file boxes with a program's own choice of files: done ([#147](https://github.com/xahmol/geoultra/issues/147))
- GeoUltra Companion for Macs with Apple silicon: done, tried by CeeAytch
- GeoUltra Companion, "From a disk image": a choice between the document's own fonts in dots, as GEOS prints them (as now), and smooth letters: a similar PDF font for each text font (Helvetica for California and University, for instance), every word where geoWrite has it and fitted to its width, so that lines and pages stay the same; symbol and picture fonts stay in dots
- Photo Manager and Text Manager: drive letters in their file box, so that an album on any mounted drive can be opened without copying it first
- GeoUltra Companion: a file browser for disk images (D64, D71, D81 and DNP) in two panes: images made, files added, copied, renamed and deleted, on the PC; whole images copied to and from the stick

## Fixed in 0.9.5 Beta 6 (released 2026-12-27)

- gush: alias, function keys bound to commands, a one-key read for menu scripts ([#82](https://github.com/xahmol/geoultra/issues/82))
- gush: a document's name starts its program with it; `info FILE` shows the GEOS header ([#83](https://github.com/xahmol/geoultra/issues/83))
- gush: geoWrite documents and text scraps in `cat` and `more`, `ls` filters by type and date, `cp -u` ([#84](https://github.com/xahmol/geoultra/issues/84))
- The desktop draws only the rows that change, and scrolls and clears through the REU: faster lists at 1 MHz ([#12](https://github.com/xahmol/geoultra/issues/12), [#20](https://github.com/xahmol/geoultra/issues/20))
- Times with 24 or 12 hours, chosen in Settings > System > Language
- GeoUltra in German: desktop, Settings, gush, GU PostScript, GU Folder, the boxes and all messages, and the manuals ([#33](https://github.com/xahmol/geoultra/issues/33)); Dutch, French, Spanish, Swedish, Italian, Danish, Norwegian, Finnish and Polish as packs on the stick (made with AI; Dutch checked by a native speaker, the others are unreviewed drafts, corrections welcome): built, in the next beta; design in [LOCALISATION.md](design/LOCALISATION.md)
- A right-click menu in the desktop's sidebar: drives, the Ultimate's roots, favourites, recent documents ([#75](https://github.com/xahmol/geoultra/issues/75))
- Desk accessories no longer leave an empty file "foreground buff" (reported by Bruce Thomas; [#80](https://github.com/xahmol/geoultra/issues/80))
- The desktop's menu bar is there at once, also while a note waits for OK ([#100](https://github.com/xahmol/geoultra/issues/100))
- Settings says when SETTINGS.INI is full ([#101](https://github.com/xahmol/geoultra/issues/101))
- No dots at the top left of the screen when an image with a long name is written back ([#102](https://github.com/xahmol/geoultra/issues/102))
- gush: `lp`, to print text, a command's output or a document's text ([#84](https://github.com/xahmol/geoultra/issues/84))
- gush: `cp`, `mv` and `rm` with a pattern of more than 32 files ([#89](https://github.com/xahmol/geoultra/issues/89)); a program or data file is no longer run as a script ([#103](https://github.com/xahmol/geoultra/issues/103))
- The clock follows the Ultimate's own clock and time zone unless a time server is chosen
- GeoUltra Companion on the PC, first version: upgrading over the network with the old version kept, and prints fetched, GU PostScript's turned into PDFs
- gush, ideas from Maurice Randall's geoShell (suggested by Bruce Thomas; ideas only, no code): with start=gush a program that ends returns to gush; a first-start part in gushrc ([#81](https://github.com/xahmol/geoultra/issues/81))
- Fast typing: every key counts as it goes down, also while the one before is still held
- After switching on, GeoUltra waits for the Ultimate's drives ([#108](https://github.com/xahmol/geoultra/issues/108), [#109](https://github.com/xahmol/geoultra/issues/109))
- BlackJack from DeskPack Plus: "Alter" no longer hangs ([#9](https://github.com/xahmol/geoultra/issues/9)); the German geoLaser and geoPubLaser write 2026 ([#10](https://github.com/xahmol/geoultra/issues/10))
- The desktop's disk order, reversed, is right at once ([#54](https://github.com/xahmol/geoultra/issues/54))
- VerWriteBlock no longer reports an error for a block that was right ([#106](https://github.com/xahmol/geoultra/issues/106))
- GeoDOS 64, LogiTron and geoDex 2.1 start

## Fixed in 0.9.4 Beta 5 (released 2026-12-23)

- On an Ultimate the start no longer stops halfway (since Beta 4): the system fonts load again, the serial numbers from Settings are used, and no garbled "refused to run" box appears after switching off and on; the note behind that box is now checked as well (reported by Werner Weicht and Bruce Thomas; [#87](https://github.com/xahmol/geoultra/issues/87))
- The drives mounted again from MOUNTS.INI after a power-off, and the auto-exec files on them run (the same cause as #87) ([#93](https://github.com/xahmol/geoultra/issues/93))
- SETTINGS.INI better protected: a save that was cut short is finished at the next start, and a file that could not be read whole is never written over (reported by Werner Weicht; his own case was not reproduced) ([#92](https://github.com/xahmol/geoultra/issues/92))
- DNP drives resized while GeoUltra runs, from the desktop and gush; a copy onto a full one asks to make it larger
- A mount or resize no longer refused while the REU has room, when the free banks lie in gaps between drives ([#91](https://github.com/xahmol/geoultra/issues/91))
- gush: `free` shows the drives' real share of the REU ([#88](https://github.com/xahmol/geoultra/issues/88)); `resize` says which sizes a DNP can have ([#90](https://github.com/xahmol/geoultra/issues/90))
- PostScript: italic, outline and underlined text in bitmap fonts drawn as on the screen ([#86](https://github.com/xahmol/geoultra/issues/86))

## Fixed in 0.9.3 Beta 4a (released 2026-12-19)

- Settings > Storage > Drives, new image: the folder no longer shows the Start page's leftovers, and Cancel in the name box puts back the name from before (reported by Bruce Thomas; [#76](https://github.com/xahmol/geoultra/issues/76))
- Two panes: the icon view in either pane draws its icons in that pane, and a change of view redraws both panes (reported by Bruce Thomas; [#77](https://github.com/xahmol/geoultra/issues/77))
- Serial "boot disk": a click on it stores the boot disk's number in Settings, so the serial no longer changes with what is mounted at a start; before, an application could refuse after a start with other disks mounted (reported by Bruce Thomas; [#78](https://github.com/xahmol/geoultra/issues/78))
- PostScript from geoPubLaser: the pickup's note no longer names geoLaser; the manual says the `PS.` file stays in the list until the note (reported by Bruce Thomas; [#79](https://github.com/xahmol/geoultra/issues/79))
- A fresh install no longer shows a garbled "refused to run" box at its first start (the REU's power-on bytes read as a refusal) (reported by Werner Weicht; [#85](https://github.com/xahmol/geoultra/issues/85))

## Fixed in 0.9.3 Beta 4 (released 2026-12-18)

[Release notes and download](https://github.com/xahmol/geoultra/releases/tag/v0.9.3-beta4).

- The REU reorganised: 6 MB (4-8 MB, Settings > Storage > REU) for programs' own REU and the print queue; a program borrows free room up to 2 MB while it runs; the print queue uses what is not lent, at least 1 MB; a new Tasks page in Settings. `geosdisk.py resize` for DNP images
- Two panes at 1 MHz: after a program ends both panes appear in about half the time (a pane of 43 entries: 4.2 s -> 2.1 s in VICE at the real speed); a folder is read with far fewer overlay loads ([#28](https://github.com/xahmol/geoultra/issues/28), [#12](https://github.com/xahmol/geoultra/issues/12))
- A "printing 4/169" or "print paused" note beside the clock after a program ended, with nothing printed: the desktop drew the print queue's indicator from memory the program had left behind, before asking the queue (reported by Werner and Bruce Thomas; [#57](https://github.com/xahmol/geoultra/issues/57))
- The "GeoUltra was updated" box (and the safe start's) came up with the hourglass, so OK had to be clicked with it showing; it now shows the arrow (reported by stagemanbob; [#63](https://github.com/xahmol/geoultra/issues/63))
- The C= sign in menus no longer runs into the back arrow of geoWrite's and geoPublish's previous-page item: those programs draw the arrow at a fixed place right after the sign, so our C= drawing now keeps to its first 7 columns (reported by Bruce Thomas; [#29](https://github.com/xahmol/geoultra/issues/29))
- GeoUltra info's splash showed v0.9.1 in Beta 3 (built before the version change); it is now rebuilt with every version (reported by Bruce Thomas)
- Settings > Serials: the list of serial numbers per application showed only its first five lines; it now scrolls through all of them (reported by Bruce Thomas; [#58](https://github.com/xahmol/geoultra/issues/58))
- Settings: scroll bars as on the desktop for its lists (the serial numbers, the Drives page's folder browser) ([#68](https://github.com/xahmol/geoultra/issues/68))
- Desktop: a count in the status line while a folder is read, "sorting..." while it is sorted ([#65](https://github.com/xahmol/geoultra/issues/65))
- Info on a GEOS file: the full box with its icon, author or program and comment (requested by Bruce Thomas; [#60](https://github.com/xahmol/geoultra/issues/60))
- Sort by the disk's own order (unsorted): Settings > Look > Desktop "disk", and the order arrow on the desktop steps through order, reversed and disk order (requested by Werner on forum64; [#54](https://github.com/xahmol/geoultra/issues/54))
- Two panes: a pane on a drive shows the disk's name after the path, before the drive letters (suggested by Bruce Thomas; [#59](https://github.com/xahmol/geoultra/issues/59))
- Settings > Storage > Drives, new image: "choose folder" picks the folder it is made in; before, it was the folder last used for "choose", the home folder at first (suggested by Bruce Thomas; [#64](https://github.com/xahmol/geoultra/issues/64))
- Programs' file boxes list every matching file (no limit of 15), in a taller box where there is room, sorted, with typing to jump to a name, the selected file's size and date, and drive letters also for geoWrite, geoPaint and the other Berkeley programs (English, German, Werner Weicht's four-drive versions), adapted in memory as they load (requested by Bruce Thomas; [#62](https://github.com/xahmol/geoultra/issues/62))
- Folders on the stick that hold hidden files (a Mac's .DS_Store, .Trashes) can be deleted, after a question; gush's rmdir asks the same ([#53](https://github.com/xahmol/geoultra/issues/53))
- A file copied from the stick into a disk image entered as a folder (not mounted) no longer fails ([#49](https://github.com/xahmol/geoultra/issues/49))
- Italic and outline text drawn as GEOS 2.0 draws them ([#52](https://github.com/xahmol/geoultra/issues/52))
- Go to BASIC no longer types a stray line after the drives are written back ([#66](https://github.com/xahmol/geoultra/issues/66))
- gush: `rm -r`, `mkdir -p`, `cd -`, `echo -n` and `history` ([#67](https://github.com/xahmol/geoultra/issues/67))
- Printing from the German geoWrite 2.2 with Werner Weicht's patches no longer hangs at "Drucke...": the C64 ROM's serial routines it calls waited for ever on a byte the boot loader left behind ([#71](https://github.com/xahmol/geoultra/issues/71))
- The desktop no longer stops reacting to clicks after a while at 1 MHz (a release held back while the desktop waited for it) ([#72](https://github.com/xahmol/geoultra/issues/72))
- Two panes: the screen's left line stays whole when files are selected in the left pane ([#73](https://github.com/xahmol/geoultra/issues/73))
- Home device: "first" chosen while the other device is home is written, so the next start goes back ([#74](https://github.com/xahmol/geoultra/issues/74))
- Sticks: geos > GeoUltra > remove stick (drives written back, the session saved, a box until the stick is back); a status-line warning while a drive cannot be written back; a question before a new, empty home folder is made; a choice of the home device (Settings, Start page; asked by Bruce Thomas)
- Copies between two places on the Ultimate keep every name: names whose extension the Ultimate's own copy would change (longer than 3 characters or in capitals, such as "MANDEL01.UPIC") were refused; they now go through a temporary folder and a rename ([#22](https://github.com/xahmol/geoultra/issues/22))
- `geosdisk.py` takes a "/" in a GEOS file name ([#48](https://github.com/xahmol/geoultra/issues/48))
- Menus with shortcuts at 1 MHz: the C= sign and the bold shortcut letter are drawn by bytes, also in Berkeley's programs and for bold text in general (the desktop's file menu: 56 -> 39 frames) ([#12](https://github.com/xahmol/geoultra/issues/12))

## Fixed in 0.9.2 Beta 3 (released 2026-12-12)

[Release notes and download](https://github.com/xahmol/geoultra/releases/tag/v0.9.2-beta3).

- The pointer a program or GEOS 2.0's Preference Manager sets now shows (geoPaint's tools, geoCalc's column pointer, a pointer drawn in the Preference Manager) ([#15](https://github.com/xahmol/geoultra/issues/15))
- Opening a geoPaint document by double-clicking it when geoPaint lies in a folder above the document ([#16](https://github.com/xahmol/geoultra/issues/16))
- The system's own boxes over the desktop (System error, "mount a disk with a desktop") no longer show the desktop's coloured headings through them ([#18](https://github.com/xahmol/geoultra/issues/18))
- Themes with a palette: programs and desk accessories run in the Ultimate's own palette and GEOS 2.0's black border, the theme's comes back with the desktop; a document opened by double-click with such a theme starts its program again; a switch to another task (C= + RUN/STOP or the task list) gives each task its own palette, the Ultimate's own for a program ([#19](https://github.com/xahmol/geoultra/issues/19))
- An hourglass while the desktop reads, sorts and draws a folder, copies or mounts ([#20](https://github.com/xahmol/geoultra/issues/20))
- GU PDF: the manual says when the PDF file is complete ([#21](https://github.com/xahmol/geoultra/issues/21))
- Upgrading: GeoUltra notes its version and says "GeoUltra was updated" once; a session hibernated by another version is kept as HIBERNAT.OLD with a note; CTRL held at the start gives a safe start with the defaults; Settings has "defaults"; its files carry a format number of their own, and GeoUltra starts with any SETTINGS.INI a stick may hold (tested with ten kinds, from Beta 1's to damaged ones) ([#23](https://github.com/xahmol/geoultra/issues/23), [#24](https://github.com/xahmol/geoultra/issues/24))
- A SETTINGS.INI line of 256 characters or more no longer stops the start ([#41](https://github.com/xahmol/geoultra/issues/41))
- Task switching: choosing the desktop in the task popup no longer starts the program under its cursor (the key still held); the popup shows the normal arrow; a failed program start no longer gives the desktop's task that program's name
- Copying in Text Manager or Photo Manager no longer garbles the menu bar ([#25](https://github.com/xahmol/geoultra/issues/25))
- The C= sign in the menus of Berkeley's programs (geoWrite, geoPublish, geoCalc ...) before the shortcut letter; GeoUltra's desktop shows its own shortcuts the same way ([#29](https://github.com/xahmol/geoultra/issues/29))
- The keyboard as in GEOS 2.0: C= + `:` `;` `↑` `-` `/` `*` `@` type `{` `}` `|` `_` `\` `~` `` ` `` in every program, the up arrow `^`, the pound key and CTRL + a letter as there; gush uses the same C= keys ([#34](https://github.com/xahmol/geoultra/issues/34))
- Settings > Drives > choose: up to 128 entries per folder (was 23), and a note when a folder holds more ([#27](https://github.com/xahmol/geoultra/issues/27))
- The release archive is named `geoultra-<version>-crt.zip`, so it no longer clashes with GitHub's source archive ([#31](https://github.com/xahmol/geoultra/issues/31))
- Two small screen leftovers: no more line pieces under Settings' Start page after the REU page, and no blue lines in the desktop's path line and status bar ([#35](https://github.com/xahmol/geoultra/issues/35))
- GU PostScript and `gwtool ps` replace DATE, TIME and PAGE in the header and footer with the date, the time and the page number, as geoWrite does when it prints (German geoWrite's DATUM, ZEIT and SEITE with Programs: German) ([#39](https://github.com/xahmol/geoultra/issues/39))
- An hourglass from the system itself while it writes disk images back (with their first backup copy) and saves the session; the backup copy by default only for images up to 2 MB, a choice on Settings > Programs > Compatibility: none, small images, all (`backup=off`, `backup=all`) ([#17](https://github.com/xahmol/geoultra/issues/17))
- PC tools: `geosdisk.py` reads G64 images of originals completely (69 of the 70 G64 images here; the 70th is a known damaged copy): the bytes after a sector's checksum and other data marks no longer lose sectors ([#36](https://github.com/xahmol/geoultra/issues/36))
- Validate: a disk checked and its BAM written anew, with Super Validate's reports (by Paul B. Murdaugh, with his permission) when something is wrong; in the desktop (geos > GeoUltra > validate disk, and the context menu) and in gush (`validate /c`) ([#11](https://github.com/xahmol/geoultra/issues/11))
- `ifconfig` in gush lists every network interface the Ultimate has (net0, net1, ...: wired and WiFi on the Ultimate 64 Elite II, WiFi on the II+L), with "link down" or "disabled" where it has no address ([#6](https://github.com/xahmol/geoultra/issues/6))
- `gufetch` in gush: the system at a glance (version, machine, speed, REU, drives, tasks, print queue, theme, network, date and time), `gufetch -s` for scripts
- Names with "/" in them (allowed by GEOS, such as a Photo Album named MONTH/YEAR) are copied, opened, renamed and deleted like any other, on the desktop and in gush (typed there as `\/`) ([#26](https://github.com/xahmol/geoultra/issues/26))
- German GEOS programs: Settings > System > Language > Programs: German gives the German keyboard and the system font with ä ö ü ß Ä Ö Ü §, as German GEOS has them; German geoWrite and the German DeskPack Calendar show their umlauts ([#32](https://github.com/xahmol/geoultra/issues/32))
- Settings in groups (Look, System, Storage, Printing, Programs) with the pages as tabs in the title bar, room for more; a new Compatibility page gathers the year-2000 correction, the backup copy and the protection bypass, a new Language page the character set of programs (later also GeoUltra's own screens' language)
- Settings: a change made after visiting the Theme page went into the theme file instead of SETTINGS.INI ([#42](https://github.com/xahmol/geoultra/issues/42))
- Install mode: uninstalled programs whose install check refuses a RAM drive (German geoWrite 2.1) install from a D64 of their original disk, under GeoUltra's own serial number; Settings > Programs > Compatibility > Install, until the next start; the manual's new section on uninstalled, installed and unkeyed disks ([#46](https://github.com/xahmol/geoultra/issues/46))
- A document in another folder than its program, on the same drive, opens (it gave error 1:05): the document's folder is made current again after the program loads, and the program finds its own file in its folder ([#47](https://github.com/xahmol/geoultra/issues/47))
- geoBASIC hung at its start: it looks for GEOS 2.0's byte pattern in BitmapUp to patch it; GeoUltra's BitmapUp now writes its lines that way, and puts the bytes back for the next program ([#50](https://github.com/xahmol/geoultra/issues/50))
- The German geoSpell hung at its start: its start screen draws a rectangle to x = $3F01 (319 with the bytes swapped), which GeoUltra drew far past the screen into the system; lines now count their cards as GEOS 2.0 does ([#51](https://github.com/xahmol/geoultra/issues/51))
- Settings: the Language page's second note line was missing ([#44](https://github.com/xahmol/geoultra/issues/44)); gaps in the line under the tabs after switching groups or tabs ([#45](https://github.com/xahmol/geoultra/issues/45))

## Fixed in 0.9.1 Beta 2 (released 2026-12-04)

[Release notes and download](https://github.com/xahmol/geoultra/releases/tag/v0.9.1-beta2).

- Double click at 1 MHz (Ultimate II+ or turbo off) ([#7](https://github.com/xahmol/geoultra/issues/7))
- Much faster screen drawing at 1 MHz: text, rectangles, file list clicks (first part of [#12](https://github.com/xahmol/geoultra/issues/12))
- geoPaint's scroll tool ([#5](https://github.com/xahmol/geoultra/issues/5))
- 1351 mouse: pointer jumping to the other screen edge on a fast move ([#4](https://github.com/xahmol/geoultra/issues/4))
- File box: drive letters working when the list is empty ([#3](https://github.com/xahmol/geoultra/issues/3))
- Calendar (DeskPack): month title ([#8](https://github.com/xahmol/geoultra/issues/8))
- Year 2000: Berkeley's programs (geoWrite, geoMerge, geoPublish, geoLaser, geoPubLaser) and Calendar show 2026, not 1926; corrected in memory only ([#10](https://github.com/xahmol/geoultra/issues/10))
- Fonts and desk accessories found in every folder above the current one, not only in the root
- Colour in GU PDF: geoPaint pictures printed with their ink and background colours (in geoPaint's colour mode)
- Text clipped at the margins (geoPublish columns) ([#1](https://github.com/xahmol/geoultra/issues/1))
- The repository can be cloned on Windows ([#2](https://github.com/xahmol/geoultra/issues/2))
- A USB stick in the Ultimate's internal port (`/USB2`) found and shown ([#14](https://github.com/xahmol/geoultra/issues/14))
- Copying onto a device's root (for example a file from the SD card onto `usb0` in the sidebar) works; a copy that would lose a long name is refused before anything is deleted
- GU PDF: a black and white geoPaint picture prints on white again, not on the screen's grey
- Two panes: a file dropped on a folder in the other pane goes into that folder (it went into the other pane's own folder)


- PC tools: `geosdisk.py` took a "/" in a file name as a folder, also on D64, D71 and D81 images; now a name is taken whole there, and typed `\/` on a DNP ([#48](https://github.com/xahmol/geoultra/issues/48))

## In progress

- The C128: GeoUltra128 on a C128 with an Ultimate II+, a beta since 0.9.5 Beta 6: 40 and 80 columns, GEOS 128 and 64 programs, its own 80-column desktop, gush and Settings ([manual](manuals/GEOULTRA128_MANUAL.md)); design in [C128.md](design/C128.md)

## Planned

Before 1.0 (the Ultimate 64 family: Ultimate 64, Ultimate 64 Elite,
C64 Ultimate; and a C64 with an Ultimate II+ or II+L). Beta 3 brought
the new upgrade path and German GEOS programs
([#32](https://github.com/xahmol/geoultra/issues/32)).
On a C64 with an Ultimate II+ or II+L testers use GeoUltra already; I have
not tested that combination myself.

The order (decided 2026-12-25):

In Beta 6, besides what is listed above:

- Pointers of your own, from files or made of a PNG: done ([#43](https://github.com/xahmol/geoultra/issues/43))
- GeoUltra Companion: an editor for your own mouse pointers, with import of pictures and sprites, and the pointers on the Ultimate listed, changed and deleted: done ([#43](https://github.com/xahmol/geoultra/issues/43))
- The pointer designs, and your own, in GeoUltra128's 80 columns, in GEOS 128's 16 x 8 dots: done
- The technical reference and the developer guide completed: GeoUltra's extension calls and file engine functions, with an example, and GeoUltra128: done
- GeoUltra128: coming back from hibernation, done and tried on a real C128; the start picture, now kept until the desktop comes: done
- GeoUltra128 as a beta: a download of its own beside the C64 version's: done
- The mouse wheel in GeoUltra's own lists (desktop, Settings, file boxes): the Ultimate 64's "Mouse + Wheel" mode, and a MouSTer or MicroMys in control port 1; it can be switched off; and in geoWrite 2 and geoWrite 128: done ([#69](https://github.com/xahmol/geoultra/issues/69))
- gush: scrolling back through earlier output (about 380 lines), with the mouse wheel or C= and the cursor keys: done ([#69](https://github.com/xahmol/geoultra/issues/69))
- GeoUltra Companion: PDFs of geoWrite documents and geoPaint pictures from a disk image on the PC: done
- GeoUltra Companion as a program of its own for Windows, macOS and Linux, without Python: done; not signed, so Windows and macOS warn at the first start

The release candidate before 1.0:

- GeoUltra128 made ready for 1.0, where it is a full part of the release: tests on real C128s and what they bring up
- GeoUltra128: an error at $AD60 when opening usb0 ([#155](https://github.com/xahmol/geoultra/issues/155)): cause not found; it did not come back in a new test of Beta 7
- GeoUltra128: programs' calls to the C128's KERNAL through its jump table, as on GEOS 128 (built 2026-12-30, tested in VICE and with GeoDOS 64 on a real C128, 2027-01-01). GeoDOS 64 V2.991 starts with it, in VICE from 40 and from 80 columns ([#160](https://github.com/xahmol/geoultra/issues/160))
- Smaller cartridge files: the empty stretches left out (521 KB for the C64, was 786; 800 KB for the C128, was 961): done. No compression: the start stays as fast
- For developers: the list of GeoUltra's own calls that stay as they are from 1.0 on, as a proposal to comment on ([technical reference](reference/TECHNICAL_REFERENCE.md#what-will-be-fixed-at-10-proposal)), and the design for extra drivers ([DRIVERS.md](design/DRIVERS.md))
- Corrections to the German texts, tests and documentation; no further new features
- Done, in 0.9.7: the system overview in GeoUltra info ([#162](https://github.com/xahmol/geoultra/issues/162)), the screen GeoUltra128 starts on as a setting ([#167](https://github.com/xahmol/geoultra/issues/167)), and the small mistakes found in Beta 7 (see the [changelog](CHANGELOG.md))
- Done, after that: new folders and other drives in the box where a program asks for a name ([#70](https://github.com/xahmol/geoultra/issues/70)); the input driver chosen with C=I (1351, joystick, NEOS mouse, driver files); CTRL with the cursor keys and RETURN as a pointer without a mouse
- Done, after that: programs made for GeoUltra as disk images on the stick (`GEOULTRA/apps`), started from the desktop's line Programs without mounting them; GUlliver and GUru are the first. Design in [PROGRAMS.md](design/PROGRAMS.md)

For 1.0 itself, a playlist on YouTube that shows what GeoUltra does, one subject a video, 3 to 6 minutes each (the user, 2027-01-02):

1. GeoUltra 1.0 in four minutes: the highlights, and what you need
2. Installing and first start: the files on the stick, the cartridge, the Companion, the first disk images
3. The desktop and your files: two panes, drag and drop, drives A to E, mounting, native images, themes, languages
4. Working with GEOS programs: geoWrite, geoPaint, tasks, clipboard, hibernation
5. Printing and fonts: the print queue, PDF, PostScript, fonts
6. Online: GUlliver and GUru
7. GeoUltra128: 80 columns, and what differs from the C64 version

Recorded after the last fixes, with the build that becomes 1.0, at real speed (nothing sped up, only waits with a still picture cut short), and private until the release. 1 to 6 come from an Ultimate 64's video stream. No Ultimate streams the C128's 80 columns, so 7 is recorded in VICE with an emulated Ultimate and says so on the screen, with a picture or short film of a real C128; it has no palette changes (the Ultimate II+ has none) and no network programs. If seven are too many for the day of the release, 1, 2 and 7 come first and the others follow, about one a week.

If the Ultimate's firmware 3.15a still has its problem with the REU on a C128 by then ([1541ultimate #1164](https://github.com/GideonZ/1541ultimate/issues/1164)), 1.0 comes out all the same and names the firmware the C128 version was tested with (3.14d).

After 1.0, in this order (the user, 2027-01-01; it can change with what users report):

### 1.1

- Problems reported on 1.0, before anything new
- **Wheels mode**, for named and tested programs only: programs that need Wheels' own extensions (Todd Elliott's geoPublish upgrade, DotView, Maurice Randall's PostPrint and Wave64; [#30](https://github.com/xahmol/geoultra/issues/30)). Programs that ask for a SuperCPU or SuperRAM (PostPrint III) are not a target: the Ultimate's turbo and REU do the same job through different hardware, so such a program either works or it does not, with no promise either way 1.1 comes out when this is good enough; fixes for 1.0 come before it, as 1.0.1 and so on, when needed.
- Programs patched for MegaPatch 3: what of MegaPatch's kernal they use and what GeoUltra could offer, looked at only as far as the work on Wheels mode brings it: the original versions of these programs work ([#13](https://github.com/xahmol/geoultra/issues/13), [#30](https://github.com/xahmol/geoultra/issues/30))
- PostScript printing from geoPublish: with Wheels mode, through PostPrint II
- **GUlliver and GUru in the other languages**: until then their texts are English only (the manual is in German too). Each brings its own language files and follows the language set in GeoUltra, with English where a text is missing; a way that other makers' programs can use as well. GUru first, then GUlliver. First translations by AI, corrections through Weblate, as for GeoUltra itself
- A PRG on the stick started from there, in the desktop and in gush, without copying it to a drive first (1.1; [#103](https://github.com/xahmol/geoultra/issues/103))
- **Programs**: one list of the programs in all the disk images in `GEOULTRA/apps`, each started directly; with more than one image you now see the images first and open one. Together with programs by other people ([the design](design/PROGRAMS.md))
- GUru: sending files to a board, and YMODEM for receiving
- GeoUltra Companion: a DNP image made larger or smaller on the PC, on the tab Disk images. The code is there in `tools/geosdisk.py`; useful for a native partition too large for the REU, which GeoUltra cannot mount to shrink it. Asked for after a question on forum64.de, 2027-01-02
- GU PDF colour options: as on screen (default), ink on white paper, or black and white
- Epson printing: a choice between true proportions (80 dpi) and the page height GEOS 2.0 prints
- GU Pointer, an editor for your own mouse pointers (from Settings > Look > Pointer and the desktop): draw, the hot spot, try it at once; imports from geoPaint (copy and paste), SpritePad and raw sprite files, and GEOS 2.0 Preference Manager's pointer ([#43](https://github.com/xahmol/geoultra/issues/43))

### 1.2

- Real drives on the serial bus (SD2IEC, 1541/1571/1581, CMD HD) beside the disk images: first copying whole disks to an image and back, then a general driver (slow), then faster ones ([#56](https://github.com/xahmol/geoultra/issues/56))
- GeoUltra Companion on the PC, after its first version. The disk images' file browser as commands and as an MCP server for AI agents, gush scripts sent from the PC and a live gush console; PDFs of other PostScript files (geoLaser) with Ghostscript, when installed, and of the pages of the Ultimate's virtual printer. geoPublish documents once their format is known well enough. Design in [COMPANION.md](design/COMPANION.md)
- For developers: an SDK for programs in assembler, with examples and guidance for AI agents; an extension for VS Code after it; later developing on the Ultimate 64 itself. C follows when the C library for it is ready. Plan in [SDK.md](design/SDK.md)
- GUru: looking back with the board's colours (now the text alone)
- GUru and GUlliver: more ways to receive files (ZMODEM, Multi-Punter), and what users ask for

### Later, or when it fits

- GU Help, a help you can ask in your own words: it finds the right topic of the manuals and shows its text. An idea for the longer term, after 1.0, based on [c64-llm](https://github.com/ediril/c64-llm) by Emrah Diril (MIT licence; [#168](https://github.com/xahmol/geoultra/issues/168); draft design in [GU_HELP.md](design/GU_HELP.md))
- More input drivers, and their file format fixed so that others can write them. GEOS 2.0's own input and disk drivers will not be supported, its printer drivers are ([DRIVERS.md](design/DRIVERS.md))
- A button for the Ultimate's storage in the boxes of programs that have GeoUltra's drive letters: it would mount a disk image on a free drive, so that the program sees an ordinary change of drive. First a trial with geoWrite and geoPaint
- Network programs, smallest first: fetching a file from a web address, a plain text editor for the Ultimate's files, a calendar desk accessory, a music desk accessory (Ultimate 64), GUlliver (the web and Gopher, with pictures through the Companion) and GUru, both since 0.9.7, on a disk of their own in the release archive; GUru is a BBS terminal (PETSCII and ANSI; X-Modem behaviour from Bo Zimmerman's geoModules as a reference, read only)
- E-mail: an idea for after 1.0, not decided. A small mail program for GEOS, with a program on the PC that does the secure login, so that no mail password is kept on the Commodore or in the Companion; suggested by Dean Thompson ([a first study](design/MAIL.md))
- Further languages as language packs, when a native speaker offers to check them (Czech was looked at, [#33](https://github.com/xahmol/geoultra/issues/33)). In 1.0: corrections to the German texts through Weblate
- Text and PostScript files that keep a GEOS header link (Wrong Is Write's output) copied to the Ultimate as plain files, and a way to make such a file plain on its drive
- The mouse wheel in more programs, one by one, as far as each allows ([#69](https://github.com/xahmol/geoultra/issues/69))
- More programs tested: geoProgrammer 2.1 (assembler, linker, debugger), Wrong Is Write, programs built with Bo Zimmerman's geoModules, Bruce Thomas's GEOS games collection (104 games on five D81s), the Ultimate GEOS boot set's M64DBL (right button double-clicks)
- Own colour sample pictures and a geoPublish sample document (the document format, as far as known: [GEOPUBLISH_FORMAT.md](reference/GEOPUBLISH_FORMAT.md))
- The Ultimate's firmware and hardware versions in the system overview ([#162](https://github.com/xahmol/geoultra/issues/162)), once a released firmware newer than 3.14d runs well with GeoUltra on a C128: the Command Interface gives only the model today, so this needs a new call in the firmware, or its web interface (`/v1/info`), which 3.14d most likely cannot reach from GeoUltra itself

## Being looked into

- Tests: three VICE tests fail now and then in the long full run and pass on their own: the Settings time page ([#37](https://github.com/xahmol/geoultra/issues/37)) and GetString's comparison with GEOS 2.0 ([#38](https://github.com/xahmol/geoultra/issues/38)); gush's wc test stalled once ([#40](https://github.com/xahmol/geoultra/issues/40); it now waits for the prompt)
- A freeze at the start after saving settings, on a C128 in C64 mode with an Ultimate II+ (random data in the REU after switching on; fixed in Beta 6, its reporter has not confirmed it yet) ([#55](https://github.com/xahmol/geoultra/issues/55))
- Files whose names start with a period (`.hidden`, a Mac's `.DS_Store`) on the stick are not shown (the Ultimate's listings leave them out); a folder holding them can be deleted since Beta 4, after a question ([#53](https://github.com/xahmol/geoultra/issues/53))

## Known limitations

- GEOS 2.0's own deskTop does not list drive E's desk accessories in its geos menu; GeoUltra's desktop and applications such as geoWrite do.
- After the year-2000 correction a program adds 2000 to every two-digit year, so an old file's date from 1988 shows as 2088 (as with Werner Weicht's patches). It can be switched off with `y2k=off` in the `[system]` section of SETTINGS.INI.
- With JiffyDOS as the Ultimate's kernal ROM, a BASIC program started from GeoUltra may need RUN typed by hand.
- GEOS has many versions, add-ons and patched programs; GeoUltra aims to run existing GEOS 2.0 applications, but not every program has been tried. Reports of what works and what does not are very welcome.
