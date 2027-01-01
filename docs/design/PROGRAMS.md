# Extra programs and their data (design)

Status: decided with the user on 2026-12-23. For every
program of GeoUltra's own outside the cartridge: GUlliver (the web and
Gopher) and GUru (the BBS terminal) first. Both are being built and go out
with the next beta (the user, 2026-12-31; before: beside 1.0), in the release archives' folder `network`, after
tests on real hardware. Other people's programs may use the same places. Existing GEOS
applications are not affected.

## Delivered as an image

- A small DNP in `GEOULTRA/apps/` (`GEOULTRA128/apps/`): the program, its samples and help.
  Installed by copying the file, updated by replacing it. Programs that belong together
  share one (2027-01-01, before: one each): GUlliver and GUru are in `NETWORK.DNP`.
- Not on drive E: every update would be a new cartridge, and the
  cartridge's 1 MB is needed for German and later languages. Room in the
  REU is not the reason: E's place is reserved anyway (243 of its 512 KB
  were free on 2026-12-23).
- **Starting** (built 2027-01-01): `FE_RUNSYS` with a path into the image,
  `/usb0/GEOULTRA/apps/NETWORK.DNP/GUlliver`. The image is loaded into free drive banks without a drive
  letter, read-only (as a disk image gone into, module 88), and stays shown while the program's
  start code runs; the kernal puts it away (`HideQ`) at the program's first engine call or
  first MainLoop, and makes the drive current that was before. So a program must read all it needs
  first: its overlays go to its own REU at the start, as gush and the
  desktop do (ovlcore.inc); its samples are opened from the image as a
  mounted drive when the user wants them.
- **All four drives in use:** a drive's place is borrowed meanwhile, as for drive E
  (module 55 `Borrow`); nothing is written back from it.
- **From one program to another:** the image's path is kept (`APP_PATH`, REU bank 1), and a name
  that is not on drive E is looked for there: GUlliver starts GUru by its name, and GUru GUlliver.
- **Version:** the program states the lowest GeoUltra version it runs on;
  an older GeoUltra says so instead of starting it. Where that number is
  kept (the info block or a small file in the image) is open.
- The Companion lists, installs and updates them (to build: "Installing with the Companion").
- What programs should look like (one file for both machines, a design of its own for
  80 columns): the developer guide, "A program made for GeoUltra: the preferred way" (the user, 2027-01-01).

## The line "Programs" with more images

- **Now** (`apps.s` Ov_AppsPath): one file in `apps/`, a DNP: gone into at once. Two files or more: the
  folder is shown, and an image is opened from there.
- **`apps/` is its top** (the user, 2027-01-01): who comes in through "Programs" finds no ".." there, and "up" does nothing;
  the sidebar, *go*, "back" and a click on the path line lead elsewhere (a click on "apps" in it stays inside). The same folder reached through the stick (`usb0`) is an ordinary one.
  `path + APPS_ROOT` marks it (open.s `TopHere`); `hasUp` says whether the list has a "..". After a program
  started in `apps/` the mark is set again, however one had come there. Test: tests/uci/approot.py.
- **To do with the Companion's tab, next beta:** only disk images count. Now every file does, so the Companion's
  `PROGRAMS.JSON` would already make it show the folder.
- **After 1.0** (the user, 2027-01-01; on the roadmap), with other people's programs: one list of the programs of all
  images, started directly. Reading every image takes time, so the list is to be kept and renewed when a file
  in `apps/` changed; how, and where it is shown, is to be designed.

## Installing with the Companion (decided 2027-01-01, to build)

The user, 2027-01-01: the Companion installs and updates GUlliver and GUru, and
later programs too, also those of other people. Decided the same day:
- **Next beta:** GeoUltra's own programs, GUlliver and GUru, on both machines; the
  Companion upgrades GeoUltra128 itself too. Other people's programs in a later release,
  when the package format has proved itself.
- **Found** in a list in GeoUltra's repository, to which authors add their program with a
  pull request, or as a package on the PC. No typed-in addresses.
- **GUlliver and GUru** come in every GeoUltra release, and as a package of their own when
  there is a fix in between.

**A package** is a zip a program's author puts out as a release on GitHub:
- `program.json`: `format` 1, `id` (a-z, 0-9 and "-", fixed for ever), `name`, `version`,
  `author`, `homepage`, `licence`, `machines` (`c64`, `c128`), `needs` (the lowest GeoUltra
  version), `image` (the file's name in `apps/`), `summary`;
- the image (DNP, D64, D71 or D81);
- a manual as a PDF, when there is one.

**What the Companion does** (a tab "Programs"): a list with each program's version
on the stick and the newest one; Install, Update, Remove.
- It writes only `GEOULTRA/apps/<image>` and `GEOULTRA128/apps/<image>`, and makes `apps`
  when it is missing; the same protected way as now (sent beside the old file, read
  back, compared, then renamed), and only while GeoUltra does not run.
- It never touches `data/`. Remove deletes the image and asks separately about
  `data/<program>/`.
- What it installed (id, version, SHA-256) is noted in `apps/PROGRAMS.JSON` on the stick,
  so that another PC sees it too. An image not in there is shown as "copied by hand";
  one that changed since is never replaced without a question.
- An image name that belongs to another program is refused.

**Trust.** A program for the C64 can write to everything on the stick, and the
Companion cannot judge what a program does. So:
- HTTPS only, sizes bounded, the SHA-256 of GitHub's release page checked, names
  from a package never used as paths (as the upgrade does now: archive.py, github.py);
- a program that is not GeoUltra's own shows its author and address before the first
  install, and says that GeoUltra's makers did not check it;
- updates are offered, never installed by themselves; an update from another
  address than the first install is refused.

## On the desktop

- One line **Programs** in the sidebar, whatever their number: a click
  shows them with their icons in the main area, like a folder. The same
  in the go menu, for two panes. A section with a line per program was
  dropped: the sidebar has about 17 lines and is quite full.
- The sidebar's sections fold with a click on their heading, and GeoUltra
  remembers it (built 2027-01-01: fold.s, `folded=` in SETTINGS.INI). With
  "Drives" folded the line Programs is away too; the go menu has it.

## Where programs keep their data

| Folder in `GEOULTRA` | Use |
| --- | --- |
| `apps/` | program images, replaceable at any time; no user data in them |
| `data/<program>/` | `SETTINGS.INI` and the program's own files; an update never touches it |
| `data/shared/` | files of more than one program: the address books (the one in use, and `books/`) for GUlliver and GUru (http://, gopher://, telnet://) |
| `temp/<program>/` | large temporary files and caches; the program empties it at its start. Small ones stay in its REU |

Rules:
- **One engine call** gives a program the path of its folder (which kind,
  its name) and makes the folder when it is not there. No program builds
  such a path, or looks for the home folder, itself. Built 2026-12-30:
  `FE_FOLDER` (FILE_ENGINE.md); after a safe start it answers "none".
- **One shared INI module** for reading and writing settings, made from
  Settings' `inifile.inc`: a save goes to a .tmp file that takes the old
  one's place, a save cut short is finished at the next start (#94), a
  file not read whole is never written over (#92), `format=` in the file,
  unknown keys and comments kept.
- **GeoUltra's own files** (`SETTINGS.INI`, `MOUNTS.INI`, themes) are not
  read or written by programs. Language, theme, date format and the like
  come through a call.
- **No home folder, or a safe start** (CTRL held): defaults, nothing saved,
  no error at every action.
- **Two tasks with the same program:** the last save of the settings wins;
  temporary files have the task's number in their name.
- **Removing a program:** its image is deleted; its data stays until the
  user deletes `data/<program>/` (the Companion asks).
- What exists stays where it is: gush's `gushrc`, `gush_history` and
  `bin/`, `THEMES/`, `print/`, `fonts/`.

To build first, before GUlliver: the engine call, the INI module, the
Programs line, the start from an image without a drive letter. (All there on 2027-01-01,
before the first release of GUlliver and GUru, as the user wanted.)
