# Extra programs and their data (design)

Status: decided with the user on 2026-12-23. For every
program of GeoUltra's own outside the cartridge: GUlliver (the web and
Gopher) and GUru (the BBS terminal) first. Both are being built and go out
with the next beta (the user, 2026-12-31; before: beside 1.0), in the release archives' folder `network`, after
tests on real hardware. Other people's programs may use the same places. Existing GEOS
applications are not affected.

## Delivered as an image per program

- One small DNP per program in `GEOULTRA/apps/` (`GULLIVER.DNP`): the
  program, its samples and help. Installed by copying the file, updated by
  replacing it, one program at a time. (For now both come on one D81, `gulliver.d81`.)
- Not on drive E: every update would be a new cartridge, and the
  cartridge's 1 MB is needed for German and later languages. Room in the
  REU is not the reason: E's place is reserved anyway (243 of its 512 KB
  were free on 2026-12-23).
- **Starting:** the image is loaded into free drive banks without a drive
  letter, read-only (as a disk image gone into, module 88), the program
  started, and the banks given back. So a program must keep all it needs:
  its overlays go to its own task's REU at the start, as gush and the
  desktop do (ovlcore.inc), its samples are opened from the image as a
  mounted drive when the user wants them.
- **Version:** the program states the lowest GeoUltra version it runs on;
  an older GeoUltra says so instead of starting it. Where that number is
  kept (the info block or a small file in the image) is open.
- The Companion lists, installs and updates them.

## On the desktop

- One line **Programs** in the sidebar, whatever their number: a click
  shows them with their icons in the main area, like a folder. The same
  in the go menu, for two panes. A section with a line per program was
  dropped: the sidebar has about 17 lines and is quite full.
- For 1.1: the sidebar's sections fold with a click on their heading, and
  GeoUltra remembers it.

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
Programs line, the start from an image without a drive letter. (2026-12-31: the call and
the INI module are built; the other two come later.)
