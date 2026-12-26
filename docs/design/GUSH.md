# gush, the GeoUltra shell (design proposal, step 1)

> **Design record.** This document records how a part of GeoUltra was
> decided and planned; parts describe plans that changed later. The
> manuals (docs/manuals/) describe GeoUltra as it is.

Status: **approved by the user, 2026-11-04** (the questions answered,
see "Decisions" at the end). Built on the decisions in docs/design/DESIGN.md
("Shell: gush", "gush and file engine decisions", "Languages") and on
the file engine (docs/design/FILE_ENGINE.md, steps E1-E3 and L). This document
settles what step 1 builds and how.

<!-- toc -->
<ul>
<li><a href="#what-step-1-is">What step 1 is</a>
</li>
<li><a href="#screen">Screen</a>
</li>
<li><a href="#keys-and-the-line-editor">Keys and the line editor</a>
</li>
<li><a href="#syntax-step-1">Syntax (step 1)</a>
</li>
<li><a href="#commands-step-1">Commands (step 1)</a>
</li>
<li><a href="#starting-programs">Starting programs</a>
</li>
<li><a href="#where-gush-lives">Where gush lives</a>
</li>
<li><a href="#memory-and-build">Memory and build</a>
</li>
<li><a href="#tests">Tests</a>
</li>
<li><a href="#order-of-work">Order of work</a>
</li>
<li><a href="#state-of-the-work">State of the work</a>
</li>
<li><a href="#decisions-user-2026-11-04">Decisions (user, 2026-11-04)</a>
</li>
<li><a href="#step-2-decisions-user-2026-11-05">Step 2 (decisions, user, 2026-11-05)</a>
</li>
<li><a href="#step-3-decisions-user-2026-11-05">Step 3 (decisions, user, 2026-11-05)</a>
</li>
<li><a href="#step-3-plan-2026-11-05">Step 3 plan (2026-11-05)</a>
</li>
<li><a href="#scripts-in-pipes-2026-12-24">Scripts in pipes (2026-12-24)</a>
</li>
<li><a href="#ideas-from-geoshell-2026-12-18">Ideas from geoShell (2026-12-18)</a>
<ul>
<li><a href="#back-to-gush-after-a-program-81">Back to gush after a program (#81)</a></li>
</ul></li>
<li><a href="#scrolling-back-built-2026-12-26-for-beta-6-69">Scrolling back (built 2026-12-26 for Beta 6, #69)</a>
</li>
</ul>
<!-- /toc -->

## What step 1 is

A full-screen GEOS application (assembler, ca65/ld65) with a text
console, a line editor and about 15 commands over the whole tree:
GEOS drives A-D (with folders and long names), drive E and the
Ultimate's file system. Starting GEOS applications by name. No scripting
yet (step 3), no CVT and no mount (step 2, with engine step E4); `cp`
between GEOS drives and the Ultimate is raw, as the engine does it now.

## Screen

- The 320x200 hi-res screen of GEOS, drawn directly into the bitmap with
  gush's own font: 6 pixels wide, 8 high (5x7 glyphs with a gap), so
  **53 columns and 25 rows**. Drawing through GEOS's `PutChar` would be
  slow and proportional; a monospaced console needs its own glyphs. The
  font is GeoUltra's own (clean-room, like the system font; ASCII 32-126
  plus a cursor block).
- Row 0 is a status line (inverted): the current directory, cut from
  the left when long, the time and a close button "x" at the right end
  (a click on it ends gush as `exit` does; the user, 2026-11-13).
  Rows 1-24 scroll.
- A text shadow of the screen (53x24 characters) in memory: scrolling,
  redrawing after a dialog or an application, and the tests read it.
- Scrolling moves the bitmap up by one text row (2560 bytes of the 8000;
  about 40 ms at 1 MHz, shorter with turbo).
- The C128's 80 columns (the user's choice on mock-ups, 2026-12-25): one
  program for both screens (`SCREENS=1`, gush128.cfg): the part that draws,
  console.s, is in it twice (`SCR40`, `SCR80`), and screen.s loads the one
  for the screen at the start. The C64's gush has its own, single part. 80 columns
  of 8x8 cells, the same letters with strokes two dots wide (gush6.py
  `wide`); row 0 also has the date, rows 1-23 are text, row 24 shows the
  aliases F1 to F8. Drawn straight into the VDC's memory, scrolled by its
  block copy (src/gush/console80.inc). In monochrome.

## Keys and the line editor

GEOS hands keys to `keyVector` (codes from docs/reference/GEOS_REFERENCE.md, 10).
GEOS ignores CTRL; gush looks at the CTRL key itself in the keyboard
matrix when a key arrives (no kernal change, other applications keep
GEOS 2.0's keyboard).

| Key | In gush |
| --- | --- |
| letters, digits, signs | typed at the cursor (insert mode) |
| RETURN | the line is run |
| DEL (KEY_LEFT/BACKSPACE) | the character before the cursor off |
| INST (KEY_INSERT) | the character under the cursor off |
| cursor left / right | the cursor along the line |
| cursor up / down | history: the older / newer line |
| C= + cursor up / down, the wheel | earlier output and back ("Scrolling back") |
| HOME / CLR | the cursor to the start / the screen cleared |
| `<-` (KEY_LARROW) | completion: the name under the cursor completed from the folder's listing (a list when more fit) |
| `↑` (`^` from the kernal) | `\|`, which the C64 keyboard lacks (user, 2026-11-06, found in the first hand test) |
| C= + `:` `;` `↑` `-` `/` `*` `@` | `{` `}` `\|` `_` `\` `~` `` ` ``: the kernal's keyboard, as GEOS 2.0's (in every program). Until 2026-12-09 gush had its own C= + `(` `)` `-` `'` `↑`, written when GeoUltra's keyboard lacked GEOS 2.0's C= replacements |
| CTRL+A, CTRL+E | start / end of the line |
| CTRL+K, CTRL+U | the line cut after / before the cursor |
| CTRL+C, RUN/STOP | the line dropped; a running command stopped (`cp`'s progress routine, `ls`, `more`) |

**Languages (issue #33, built 2026-12-23):** gush's messages and help are
numbered texts (`lang/texts.txt`, `SH_*`), fetched from the REU one at a
time in the system's language: English or German. Command names, options,
what scripts read (the output of `pwd`, `ls`, `echo`, `$?`, `test`), `/e`
paths, INI keys and the names of the Ultimate's menu items are the same in
every language. The yes/no/all letters are the language's (German j, n, a);
y, n and a work everywhere. German letters are drawn by gush's own font
(codes 129-135). Note: `help > file` in German writes those codes into the
file. `help NAME` finds its line by the command's name. Source: `text.s`.

**Character set (decided by the user, 2026-12-09; built with the German
program character set, docs/design/DESIGN.md "Localisation"):** gush
always works in the English character set, whatever character set is
chosen for programs. At its start gush switches the keyboard to the
English tables through a kernal call (and back when it ends), and it
draws everything with its own console font (gush6, ASCII plus the UI's
german letters at 129-135), so `| { } [ ] @ ~ \`
are typed and shown as themselves. With the German set chosen, a German
file name with umlauts shows in gush as `{ | } ~` (the same bytes German
GEOS stores; copying and opening are not affected). Built for the
keyboard on 2026-12-09: FE_KEYS (src/kernal/locale.s) with r2L = 0 at
gush's start, r2L = 1 (the setting's) before it ends or starts a program
or desk accessory, and r2L = 0 again when one comes back (gush.s
KeysEnglish, KeysSetting; tests/kernal/keysde.py). gush uses no system
font text, so the German system font (module 140 at the cold start) stays
in place while it runs and needs no English copy. The user manual's gush section says
it ("Character set").

The input line is at most 254 characters (it scrolls sideways when it is
longer than the screen row). History: the last 32 lines, kept in the
application's REU (GeoUltra gives every application its own REU area
through `DoRAMOp`), so gush's own memory stays free.

## Syntax (step 1)

- Words separated by spaces; `"..."` and `'...'` keep spaces, `\` takes
  the next character as it is.
- `*` and `?` in the last part of an argument: replaced by the matching
  names (the engine's `FE_OPENDIR` patterns: on GEOS drives exact and
  case-sensitive, on the Ultimate case-insensitive), in listing order;
  none: the word stays as it is (as in `sh`). A line holds 32 words
  (`ARGS_MAX`); for `cp`, `mv` and `rm` a pattern with more than 16 matches
  stays one marked word, and the command takes its files one by one from a
  list in the REU, at most 1024 (globs.s; #89, 2026-12-24).
- Paths as the engine takes them: `/a/...`, relative to the current
  directory, `.` and `..`; long names and short names both work.
- Options as single letters after `-` (`-l`, `-f`, `-r`), before the
  other arguments.
- Errors: the engine's error as text (`gush: cp: /a/x: file exists`),
  and the line's status for later (`$?` in step 3).

## Commands (step 1)

| Command | What it does |
| --- | --- |
| `ls [-l] [-t type] [-n date] [-o date] [path...]` | listing; `-l` with type, size, date, and the short name when it differs; `-t`, `-n`, `-o`: by type and date (issue #84, below) |
| `cd [path]` | the current directory (none: the drive the system started from; `-`: the one before, kept in `OLDPWD`, and said; issue #67) |
| `pwd` | the current directory |
| `cp [-f] [-r] [-u] source... target` | copy (several sources: the target is a folder); asks before overwriting unless `-f`; raw between GEOS drives and the Ultimate (CVT in step 2); `-r` copies folders, made by gush from listings |
| `mv [-f] [-u] source... target` | move or rename (`-u`: only what is newer, as `cp -u`, issue #84) |
| `rm [-f] [-r] path...` | delete; asks unless `-f` (decision: every delete asks); `-r` a folder with everything in it, asked once (tree.s through treewalk.inc, as `cp -r`; a folder on the Ultimate with hidden files: FE_RMHIDDEN; issue #67) |
| `mkdir path...`, `rmdir [-f] path...` | folders (`mkdir -p`: each folder above made first, errors left to the path's own; one there already no error; issue #67; on a 1581 the partition's size: `mkdir -t N`; `rmdir` asks before it deletes the hidden files of a folder on the Ultimate, `-f` without asking: FE_HIDDEN, FE_RMHIDDEN, issue #53) |
| `cat path...`, `more path...` | a sequential file's bytes as text (ASCII as GEOS shows it); `more` a page at a time; geoWrite documents and text scraps as text (issue #84); other VLIR files refused |
| `df [path]` | free and total blocks (GEOS drives) |
| `echo [-n] words...` | the words (`-n`: no new line; the prompt then starts a line of its own; issue #67) |
| `history` | the history lines, numbered from the oldest (edit.s; issue #67) |
| `clear` | the screen |
| `help [command]` | the commands, or one command's use |
| `exit` | back to the desktop |
| a program's or document's name | a GEOS application started (below) |

`rm` and an overwriting `cp`/`mv` ask `y/n` (`a`: all) per file.
`cp` and `mv` show a progress line for files of more than 20 blocks
(the engine's progress routine; RUN/STOP cancels).

## Starting programs

A word that is no command and names a GEOS application (by path, or by
name along `PATH`: for now `/e/bin`, then the current directory) is
started the way the desktop starts one: its drive made current, its
folder entered, `GetFile` by its short name. gush is replaced (as by the
desktop); with the task switcher later it stays as a task. A document
after the name (`geoWrite letter`) is passed as the desktop does
(`r0`/`r2`/`r3`, the data disk's name); for an application on drive E
too since 2026-11-19 (the engine's `FE_RUNDOC`): `"/e/GU PostScript"
"/b/letter"` writes the document as PostScript (docs/reference/PSW.md). Desk accessories run on top of
gush and come back to it.

A document's name alone starts its program (issue #83; docrun.s in
overlay 3, `RunDoc` in prog.s): the class in the document's header, and
the desktop's search for the newest application of it on drives A-D
(`src/inc/appfind.inc`, shared with the desktop: the drives C/D swap and
the waiting folder of a document elsewhere on the drive go with it).
`FE_RUNDOC` serves only applications on drive E, so the start is
`GetFile` as in the desktop. A start that comes back takes the swap and
the waiting folder back. Known, the same in the desktop: on a D64-D81 a
document in a folder below the program's does not start it, since the
kernal's search of the folders above (rootmerge.s) is for native drives
only; gush says that the program was not found.

## Where gush lives

On drive E (the system drive in the cartridge) as `gush` and in
`/e/bin`'s place for now (drive E is flat); a copy on any disk runs as
well. Reached by a boot setting (`SETTINGS.INI`: start gush instead of
the deskTop), by a gush button in GU Folder (from any application,
also under GEOS 2.0's deskTop), and later by a menu item and button in
GeoUltra's own desktop.

## Memory and build

- gush is a VLIR file (since 2026-11-06, ovl.s). Record 0, the resident
  core, at `$0400-$4FFF` (to `$495B`): console, line editor, history,
  parser, executor, variables, scripts, redirection and pipes, starting
  programs and external commands (module.s, with the API table at
  `$0403`), and `cd`, `echo`, `pwd` and the other small commands.
  Records 1-5, the overlays, linked at the **transient area**
  `$5000-$5FFF` (4 KB): overlay 1 the file commands (`cp`, `mv`, `rm`,
  `mkdir`, `rmdir`, `df`, `cp -r`), the system commands
  (`mount`, `umount`, `resize`, `mkimg`, `free`, `reboot`) and the history file
  (3.9 KB); overlay 2 `turbo`, `date`, `ntp` and `test`, `[`, `read`,
  `true`, `false` (2.4 KB); overlay 3 completion,
  `validate`, aliases and a document's program (3.6 KB); overlay 4
  `ifconfig` and `wget` (2.9 KB); overlay 5 `ls`, `cat`, `more`
  and scrolling back (3.1 KB). At its start gush reads the records
  once (its index block from its own directory entry, which GetFile
  leaves in `dirEntryBuf`; drive E's blocks are reachable from every
  drive) into its REU bank 7, 4 KB each; a stub in the core (`jsr OvlGo
  / .byte overlay / .addr routine`) fetches an overlay from there when
  another one is in the area (a 4 KB DMA). Overlay code calls the core
  and its own overlay, never another overlay (`gtables.py` checks it);
  an overlay's data is scratch (it comes back as built with each fetch,
  and stays as left while the overlay stays: set it before use); its
  BSS stays in the core. External commands load into the same area, so
  their API is the core's.
- The large buffers (`HIGHBSS`: the screen shadow, the words, file
  texts, paths) in the background screen buffer `$6000-$7F3F` (to
  `$7D72`), which gush does not draw on: it draws the foreground only
  and redraws from its shadow (step 3, sub-step 0). Before a desk
  accessory starts, `$6000-$7F3F` goes to gush's REU bank 3 and comes
  back after it (prog.s, `High`), so an accessory that draws into the
  background buffer cannot harm it. A GEOS dialog or window of gush's
  own later does the same: the high area kept, the dialog shown, the
  area back, the screen redrawn from the shadow (GEOS's own recovery
  from the background buffer would show gush's data).
- Zero page: gush's own `$80-$DF` (used to `$9F`), external commands'
  `$E0-$EF` (gush.cfg, src/cmds/cmd.cfg).
- gush's application REU banks: 1 the history (128 lines), drives.s's folders and the lines scrolled off, 2 `cp -r`,
  3 the high area around desk accessories, else the names for cp, mv and
  rm (globs.s), 4 scripts, 5 typed lines and
  pipelines (from `$8000` a third pipe area), 6 pipes, 7 the overlays: all eight in use (bank 0 is
  MoveData's scratch).
- `src/gush/*.s`, one ld65 configuration (the core to `gush.bin`, the
  overlays to `gush.bin.1` and `.2`), made into a VLIR CVT by
  geos-oscar64's `geosapp.py` (record 0 and the header) and
  `tools/dev/vlircvt.py` (the records), on drive E by the existing
  system-drive build (`SYSFILES`, as GU Folder).

## Tests

- VICE (like the engine tests): gush started from drive E, keys put into
  GEOS's key queue, the screen's text shadow read back: every command,
  quoting and wildcards, the editor keys, history, completion, `rm`'s
  question, errors; the files checked through the engine and in the
  images (Python), as tests/engine does.
- Languages (tests/lang/gush.py en|de, `make test-lang`): every `SH_` text
  through `Say`, then the messages VICE can produce, in both languages.
- The U64 (feu64.py): the same on `/usb0` (in `/USB0/GEOULTRA/test`),
  and starting an application from a long-named folder.

## Order of work

1. The application frame: start, screen, font, the status line, the
   text shadow, scrolling, exit.
2. The line editor and history; key tests.
3. The parser: words, quotes, wildcards; `echo`, `pwd`, `cd`, `ls`.
4. The file commands: `cp`, `mv`, `rm`, `mkdir`, `rmdir`, `cat`,
   `more`, `df`, with the questions and the progress line.
5. Starting applications; `help`, `clear`; the boot setting and the
   gush button in GU Folder.
6. U64 run, code sweep, docs (a gush manual: `docs/manuals/GEOULTRA_MANUAL.md`).

## State of the work

- **1.1-1.4 (2026-11-04), in VICE:** the frame (console.s: own 6x8 font,
  status line with the path and time, text shadow, scrolling), the line
  editor and history (edit.s: insert, DEL, INST, cursor keys, HOME, CLR,
  CTRL+A/E/K/U/C through the keyboard matrix, RUN/STOP, 32 lines of
  history in the application's REU bank 1, lines up to 254 characters
  scrolling sideways), words and wildcards (parse.s: quotes, backslash,
  `*`/`?` through `FE_OPENDIR`), the commands (cmds.s: `exit`, `clear`,
  `echo`, `pwd`, `cd`, `ls [-l]`; files.s: `cp`, `mv` with questions and
  a progress line, `rm`, `mkdir -t`, `rmdir`, `cat`, `more`, `df`).
  Tests: tests/gush/g1-g4.py (`make test-gush`). gush is on drive E
  (`SYSFILES`). Code about 5.5 KB, buffers 3.8 KB.
- **1.5 (2026-11-04):** `help`, starting programs (prog.s: an
  application or desk accessory by path, or by name in the current
  directory and then the roots of drives A-D; the engine's `FE_SELECT`
  makes its folder current, `GetFile` starts it; after a desk accessory
  gush redraws its screen from the shadow), the boot setting
  (`SETTINGS.INI` `[system] start=gush`: the cold start calls the
  engine's `FE_RUNSYS`, which starts an application from drive E).
  Tests: g5.py, g6.py in VICE; tests/gush/gu64.py on the U64 (the
  Ultimate's file system through gush, GU Folder started and closed;
  `make test-gush-u64`); the boot setting checked on the U64 by hand.
- **1.6 (2026-11-04):** GU Folder's gush button (drawn like the system
  icons by `tools/dev/mkicons.py --icon`; it calls `FE_RUNSYS`, gush replaces
  the application), `cp -r` (tree.s: each folder's listing read whole
  into the application's REU bank 2 before its entries are copied, so no
  listing stays open; folders up to 8 deep, 255 entries each, 1024 in
  all; a 1581 partition made as big as its source). Tests g7.py, g8.py.
- **1.7 (2026-11-05):** a document after an application's name
  (`geoWrite letter`), passed as the deskTop passes one: `ST_LD_DATA`,
  r2 the name of the document's disk, r3 its name. Its drive and folder
  are made current first, then the program's (user, 2026-11-05: a
  document on another drive switches drives); on one drive both must be
  in one folder (checked by the file's first block, so a file of the same
  name in the program's folder does not count). Applications find their
  document's drive by the disk name (geoWrite 2.1 compares it with drive
  A's and otherwise takes drive B). Errors of gush's own: one document at
  a time, a desk accessory takes none, not in the program's folder.
  Test g9.py with DocPeek (tests/gush/docpeek.s), an application that
  keeps what it was passed; the desk accessory case in gu64.py.
- Step 1 is complete. The time stays as the clock says (GeoUltra always
  has the Ultimate's clock; only VICE counts from 00:00).
- **Step 2 so far (2026-11-05, on engine step E4):** `cp`/`mv` convert
  GEOS files to and from CVT on the Ultimate, `-R` raw; `cat`/`more` on
  the Ultimate (a sequential GEOS file's CVT shows its data); `mount`
  (the drives' images), `mount image /drive`, `umount /drive` (gush's own
  drive refused; its current directory moves to `/` when it was on the
  drive); `mkimg [-t tracks] type path [name]` (".type" added to the
  path when missing; the disk name the file's name unless given; a DNP
  of 16 tracks without `-t`); since 2026-12-17 `resize [-t tracks]
  /drive` (FE_RESIZE: a DNP drive at `-t` tracks, else as small as its
  files allow; says "/d: N tracks (64 KB each)"). `help` finds its usage lines through a
  pointer now (they no longer fit one page). `free` (the drives' REU
  banks), `turbo [-s] [step]` (both MHz tables: step 15 is 48 MHz on a
  U64 or Elite I and 64 MHz on an Elite II or C64 Ultimate, which the
  register does not tell; `-s` writes `turbo=N` into SETTINGS.INI's
  `[system]`, every other line kept, through SETTINGS.TMP), `date
  [YYYY-MM-DD HH:MM[:SS]]` (GEOS's clock and the CIA's time of day; the
  Ultimate's own clock is no longer written since 2026-11-13, its SNTP
  keeps it; years 1980-2079). Tests g10.py (VICE) and gu64.py.
  `reboot`: every drive written back, the hibernated session dropped,
  the C64 restarted through the Ultimate (GeoUltra boots afresh).
  `reboot -u` (the Ultimate itself, decision 4) is not there: the
  Command Interface has no command for it (only the Ultimate's menu and
  its network interface can). `ntp [server]` (decision 6): the server
  given, else SETTINGS.INI's `[time] ntp=` (none set: the Ultimate's own
  clock, since 2026-12-24), with `[time] offset=`
  seconds from UTC (signed; 0 without it, so a clock kept in local time
  needs it); the same at every cold start when `ntp=` is set. Tested on
  the U64 with the offset measured from the clock first, so the test
  leaves it as it was. Known (user, 2026-11-05): the U64's present
  official firmware reads its clock back in summer time (CEST instead of
  CET), so a clock set in winter reads an hour off; fixed in unofficial
  builds, accepted here. The mouse (decision 7): gush starts mouse mode
  (it had none: no pointer, no clicks), and a press on the input line
  puts the cursor on the character pressed, or at the line's end (only
  while the editor has the keys); test g11.py.
- Step 2 is complete (2026-11-05).
- Drive E is not yet in the file engine's tree: programs on it are not
  found by name (`/e/bin` in the design); `FE_RUNSYS` starts them by name.
- A test hook: `testCtrl` (edit.s) makes the editor take CTRL as held
  (VICE's monitor cannot hold a key); `keyQueue`, `qHead`, `qTail` are
  exported from the kernal for the tests' answers.

## Decisions (user, 2026-11-04)

1. **Font:** a new 6x8 monospaced font in GeoUltra's style (clean-room).
2. **Starting gush:** a boot setting in `SETTINGS.INI` (start gush
   instead of the deskTop) and a gush button in GU Folder, both in step
   1; GeoUltra's own desktop gets a gush menu item and button when it is
   built. A copy on a disk always works.
3. **Status line:** yes: row 0, the current directory and the time; 24
   text rows.
4. **`cd` without an argument:** the root of the drive the system
   started from (a home folder can come with `gushrc` in step 3).
5. **`cat` on GEOS documents:** VLIR files are refused in step 1 (the
   engine's streams refuse them); geoWrite as text can come later.

## Step 2 (decisions, user, 2026-11-05)

Step 2 is built on file engine step E4 (docs/design/FILE_ENGINE.md).

1. **CVT:** `cp` and `mv` between a GEOS drive and the Ultimate convert
   GEOS files to `.cvt` and back (decided 2026-11-04); `cp -R` copies
   raw instead (a `.cvt` stays a `.cvt` file on the GEOS disk, a GEOS
   file goes out as its data, as in step 1).
2. **`mount image drive`, `umount drive`:** like the mount dialogue:
   write-back on `umount`, `MOUNTS.INI` updated so the next boot comes
   back with the same images. An image of another type changes the
   drive's type; refused for the drive gush was started from and for
   drive E.
3. **`mkimg type path`:** new d64, d71, d81 and dnp images (dnp with
   `-t tracks`), formatted with a disk name; code shared with the mount
   dialogue.
4. **System commands:** `free` (REU use), `turbo` (show and set the
   U64's speed; for the session, `turbo -s N` also saves it in
   `SETTINGS.INI`), `date` (show, and set GEOS's clock),
   `reboot` (GeoUltra, after the write-back; `reboot -u` resets the
   Ultimate: not possible, see "State of the work").
6. **NTP (user, 2026-11-05, replacing "no `ntp` for now"):** the U64
   Elite II and the C64 Ultimate sync their clock at boot themselves;
   older U64s and the Ultimate II+ do not. One kernal overlay module,
   ported from GeoUTime (GeoUTools, the user's own code, credited): a
   boot step when `SETTINGS.INI` `[time] ntp=server` is set (off by
   default; `offset=` seconds from UTC), and `ntp [server]` in gush for a
   sync by hand.
7. **Mouse (user, 2026-11-05):** a click in the input line places the
   cursor there; nothing more for now.
5. **`cat`/`more` on the Ultimate:** as on GEOS drives: a `.cvt` of a
   sequential GEOS file shows its data, a VLIR one is refused.

## Step 3 (decisions, user, 2026-11-05)

Scripting, external commands and network, on the decisions of
2026-11-04 (DESIGN.md "Shell: gush": scripts by name or `source`,
`gushrc`, variables, `$1`-`$9`, `$#`, `$?`, `test`, `read`, comments).

1. **Script language:** a POSIX sh subset: `if`/`then`/`elif`/`else`/
   `fi`, `for NAME in words; do ... done`, `while ... do ... done`,
   `test` and `[ ]`, `$VAR`, `$1`-`$9`, `$#`, `$?`, `#` comments: scripts
   look like sh, only what does not fit is left out.
2. **External commands:** loadable modules: GEOS files of their own type,
   loaded into a fixed area of gush's memory and called with the words
   and a table of gush routines (print, the file engine, questions);
   gush stays. Own design (geoShell's transient commands are the idea,
   not the model).
3. **PATH:** `/e/bin`, then `bin` in the GEOULTRA home folder on the
   stick; changeable in `gushrc`.
4. **Redirection and pipes:** `>`, `>>`, `<` for everything a command
   prints (questions such as "overwrite?" stay on the screen); pipes in
   step 3, through a temporary file in the REU (the commands one after
   the other).
5. **Completion:** the `<-` key completes the word at the cursor
   (commands, then paths); pressed twice it lists the choices.
6. **History across sessions:** the newest 100 lines in
   `GEOULTRA/gush_history`, written when gush ends (exit, a program
   started), read at its start.
7. **Network:** `wget` (a URL into a file), `ifconfig` (the Ultimate's
   address and state), `ping`/`host` (as far as the Command Interface
   allows); an FTP or HTTP server stays on the roadmap.

## Step 3 plan (2026-11-05)

Sub-steps, each built, tested (VICE; the U64 where the Ultimate is
involved), committed and pushed on its own, so the work can stop after
any of them (also for rate limits) without leaving anything half done.
The U64 runs are gathered: one gu64 run per sub-step at most.

0. **Memory.** gush's code and data reach `$4C1D`; an application has
   up to `$5FFF`. gush draws only on the foreground screen, so the
   background buffer `$6000-$7F3F` (8 KB) becomes gush's: BSS (history
   buffer, file texts, the variable table) moves there, the code keeps
   `$0400-$5FFF`. External commands get a fixed area at its end.
1. **Variables and status:** `NAME=value`, `$NAME` and `${NAME}`,
   quoting (`'...'` literal, `"..."` with `$`), `set`, `unset`,
   `$?` (every command sets a status), `PATH` and `HOME` preset. The
   table in the application's REU (gush's own bank).
2. **Redirection:** `> file`, `>> file`, `< file` for every command's
   printed output (console output through a sink that writes to an
   engine stream; questions stay on the screen).
3. **Scripts:** a text file run by name (along `PATH`) or with `source`,
   `$1`-`$9`, `$#`, `$0`, `#` comments, `exit N`; `gushrc` in GEOULTRA
   run at the start.
4. **Control flow:** `if`/`then`/`elif`/`else`/`fi`, `while ... do ...
   done`, `for NAME in words; do ... done`, `test` and `[ ]` (files,
   strings, numbers), `read NAME`, `true`, `false`.
5. **Pipes:** `a | b`: `a`'s output into an REU temporary file, `b`
   reads it as its input.
6. **History across sessions:** the newest 100 lines in
   `GEOULTRA/gush_history`.
7. **Completion:** the `<-` key: command names, then paths; twice: the
   choices listed.
8. **External commands:** the module format (a GEOS file type, its
   header, load address in gush's area), the table of gush routines
   given to it (print, the file engine, questions, variables), loading
   along `PATH`; one example command; docs/reference/GUSH_COMMANDS.md for writing
   them.
9. **Network:** `ifconfig`, `host`/`ping` (as far as the Command
   Interface allows: checked first on the U64), `wget URL [file]`.
10. **Sweep** at the end of the step.

Decisions for the rest of step 3 (user, 2026-11-05, design questions):
gush grows through **VLIR overlays**: a resident core (console, editor,
parser, executor) and records loaded on demand for groups of commands,
as geoWrite does. **External command modules** load into one fixed area
of 4 KB (freed by the overlays), one at a time: a GEOS sequential file
of a gush type, with a header (jump table, the gush API version).
**wget** does HTTP only (the Ultimate's TCP sockets), the file into the
current directory under the URL's last part, `-O name` to choose.
**Completion**: the first `<-` completes as far as all matches agree,
a second one lists the matches and shows the line again.

State: **3.0 (2026-11-05)** done (gush to `$3318`, the large buffers at
`$6000-$7973`). **3.1 (2026-11-05)**: variables in a 1 KB table in
gush's memory (vars.s; RAM rather than the REU: simpler, and enough),
names up to 16 characters, values up to 250; `NAME=value` words at the
start of a line set them and stay set (sh keeps such an assignment for
the one command only); `$NAME`, `${NAME}`, `$?` (1 when the line said
an error, else 0) outside quotes and in `"..."`, not in `'...'` or after
`\`; a value is not split into words; `set`, `unset`; `HOME` (the home
folder) and `PATH` (`/e/bin:` HOME `/bin`) at the start. `$0`-`$9` and
`$#` stay empty until scripts (3.3). Test g12.py. **3.2 (2026-11-05)**:
redirection (redir.s): an unquoted `>`, `>>` or `<` is a word of its
own (a marker byte from Parse), taken off the line with the file after
it; output goes through a 256-byte buffer into the file (`FE_WRITE`; a
new line is a CR), errors and questions (lines starting "gush: ") stay
on the screen, like sh's stderr; `cat` and `more` without a path read
the `<` file; `more` does not page into a file; `ls` into a file writes
a name per line. Test g13.py. **3.3 (2026-11-05)**: scripts
(script.s): a text file read whole into gush's REU (bank 4, 16 KB a
script, 4 deep), its lines run as typed lines are; run by `source file
[words]`, or by name: a plain file (CBM on a GEOS drive, or on the
Ultimate) that is no program runs as a script when it is text (IsText,
since 2026-12-24; else "no text file"; a GEOS document still
says "no program"), looked for in the current folder, the drives' roots,
then along `PATH`; `$0` (its path), `$1`-`$9`, `$#`; `#` comments (a
word starting with `#` ends the line); `exit N` ends a script with
status N (outside one: the desktop); variables shared with the caller;
a redirection belongs to the level that made it (a script run with `>
file` writes there to its end; a second output redirection inside it
is refused); `HOME/gushrc` run at gush's start. A script that cannot be
read to its end is not run, and gush says so (#96). Since 3.4 RUN/STOP held
between statements ends a script or loop (flow.s `Stop`); not tested
automatically (neither VICE's monitor nor the U64's interface can hold a
key), so to try by hand. Tests g14.py, gu64.py (gushrc). **3.4 (2026-11-05)**:
statements and control flow (flow.s): typed lines and scripts both run
through one executor, statement by statement (a line's end or an
unquoted `;` ends one; a typed line is copied to gush's REU bank 5 like
a script, read through a 256-byte page cache); `if`/`then`/`elif`/`else`
/`fi`, `while`/`do`/`done`, `for NAME in words`/`do`/`done`, nested; open
blocks on a frame stack (16), a level's state in arrays per script
depth (not on the 6502 stack); a branch not taken skipped, only its
keywords counted; `while` goes back to its statement at `done`, `for`
reads its statement again for the next word. `test` and `[ ]` (`-e -f
-d -z -n`, `=`, `!=`, `-eq -ne -lt -le -gt -ge` on signed 16-bit
numbers, `!`), `read NAME...` (keyboard, or the `<` file), `true`,
`false`. RUN/STOP between statements stops everything ("^C (stopped)").
A typed line must close its blocks (no continuation lines yet). Not
tested: RUN/STOP (VICE's monitor cannot hold a key). Test g15.py.
Memory: gush to `$5759` now; more buffers move to `$6000` or into
overlays when the next sub-steps need room. **3.5 (2026-11-05)**: pipes:
`a | b | ...` (an unquoted `|`), the stages one after the other: each
one's output into gush's REU (bank 6, two areas of 32 KB used in turn:
"pipe full" beyond), the next one's input from there (`cat`, `more`,
`read` read their input through one routine, redir.s `ReadIn`, from a
file or a pipe); a pipeline's text kept in bank 5 per script depth (a
stage may run a script with pipelines of its own); conditions of `if`
and `while` may be pipelines. A block cannot be a stage (`cat f | while
read L; ...`): a stage is one statement (since 2026-12-24 a script as a
stage works in every place, see below). Fixed on the way: the
`sta`/`bne` trap (`sta` keeps the flags of the `cmp` before it) in the
statement and stage scanners, which ended a quote as soon as it began;
the 16-bit limit of a pipe read. Test g16.py. Memory: the executor's
three page buffers moved to `$6000` (gush's code area to `$57B1`, the
high one to `$7C72`). **3.6 (2026-11-05)**: the history
across sessions (hist.s): the history keeps 128 lines (32 KB of REU bank
1); the newest 100 go to `HOME/gush_history` (the oldest first, a CR
after each) when gush ends (`exit`, an application started, `reboot`;
not when GU Folder's button starts a new gush), through a page buffer;
read back at gush's start before `gushrc`. Without `HOME` (VICE):
nothing. Test gu64.py (a reboot, then cursor up twice). **VLIR (2026-11-06)**: gush
became a VLIR file, the core and two overlays in a 4 KB transient area
(see "Memory and build"); the core ends at `$44F2`, 2.8 KB below the
area. `gtables.py` checks that no overlay calls into another one; g6
that gush started from drive E reads its overlays. **3.7 (2026-11-06)**:
completion with `<-` (complete.s, overlay 3): the word before the
cursor (back to a space, `;` or `|`, taken as typed) completed from the
folder its path names, or the current one (`FE_OPENDIR` with the word
and `*` as its pattern), and for a statement's first word without `/`
also from gush's commands. The first `<-` adds what all names that fit
agree on; one name: all of it and `/` (a folder or drive) or a space; a
space inside a name gets a `\`. A `<-` that adds nothing right after
another lists the names and shows the line again. Programs along `PATH`
are not offered (only the current folder's). Tests g17.py, gu64.py (a
name on the stick). **3.8 (2026-11-06)**: external commands
(module.s; docs/reference/GUSH_COMMANDS.md): a GEOS `APPL_DATA` file of class
`gush cmd`, or its CVT on the stick (the name tried with `.cvt`), found
like programs; its data (`GCMD`, the API version, `jmp`) loaded into the
4 KB transient area at `$5000` (the overlays' area: the next overlay
call fetches its own again) and called with the words; C on return is
the status. The API: a fixed jump table at `$0403` (gush.s) of core
routines only (output through redirection and pipes, the file engine,
words, variables, the input, numbers, a key, errors); the zero page
`$E0-$EF` is the module's (gush's own ends at `$DF`). Example `wc`
(`src/cmds/`, on drive E too). Tests g18.py, gu64.py (`wc.cvt` on the
stick). **3.9 (2026-11-06)**: network commands (net.s,
overlay 4) through a new engine function `FE_UCI` (a command sent to the
Ultimate as given, its reply's data back; module 80, enginenet.s; the
exchange is the one every Ultimate call uses). `ifconfig`: address,
netmask, gateway, MAC; since issue #6 (2026-12-10) for every interface
the Ultimate counts (its network target's command `$02`), named net0,
net1, ... as in the Ultimate's own menu, "link down" for an address of
0.0.0.0 (the MAC still shown) and "disabled" for status 83 (INTERFACE
NOT AVAILABLE). `wget [-O name] http://host[:port]/path`:
HTTP/1.0 (`Connection: close`), the Ultimate resolving the host's name;
the status line must say 200 (else it is shown and the line fails), the
headers skipped, the body into the current folder under the path's last
part (`index.html` for none, up to a `?`) or `-O`'s name; "NAME: N
bytes" at the end; no answer for about 20 s: "no answer in time".
**Not possible**: `ping` and `host`: the Ultimate's network target has
no ICMP and no name lookup of its own (it resolves names only when
opening a socket). No HTTPS (no TLS on the Ultimate's sockets), no
redirects followed (a 301/302 shows its status). Tests g19.py (VICE:
help, words, URLs), gu64.py (`ifconfig`, `wget` of example.com, a 404). **3.10 (2026-11-06)**: the fifth code sweep
(docs/design/SWEEPS.md). Step 3 is complete. The user manual: docs/manuals/GEOULTRA_MANUAL.md
(2026-11-06), planned in step 1's order of work.

After step 3 (user, 2026-11-06): gush's commands all stay built in
(the overlays keep the core small); external commands are for new and
user-written tools. Next: drive E readable by path in the file engine
(so `/e/bin` in `PATH` works and commands can ship on the system drive),
then GeoUltra's desktop (docs/design/DESIGN.md, "Desktop"). **Drive E by path (2026-11-06)**: drive E became a native
image with folders (user: so `/e/bin` is a real folder, and E has room
to grow), shown by the file engine in a free drive slot for each call
(user: a free letter; FILE_ENGINE.md, "Drive E"). gush: `/` lists `e`;
`/e/bin/wc` is found along `PATH`; an application on `/e` starts
through `FE_RUNSYS`, a desk accessory through `GetFile` by its name
(which falls back to E). Test g20.py. **Drive switch (2026-11-06)**: a line of just `b:` (a-e, usb0,
usb1, sd; either case) goes back to the folder last used on that drive
(user: as on DOS), its root the first time or when the folder is gone
(drives.s: every successful cd keeps the folder in the application's
REU bank 1 after the history, a page per drive). Tests g21.py, gu64.py
(`usb0:`).

## Scripts in pipes (2026-12-24)

Until then `SCRIPT | cat` showed nothing: the script's own statements went
through RunPiped too and left its `stage`, `more` and `srcAt` changed, so
the pipeline ended after the script. These are now kept by script depth
around each stage (flow.s; arrays, nothing on the stack). With that:

- A script with an input (`x | SCRIPT`, `SCRIPT < file`) may have
  pipelines of its own: the first stage reads the script's input, and
  that input (where it had got to) is kept while the later stages have
  theirs (redir.s PipeKeep, PipeBack).
- A stage writes into a free one of three areas of 32 KB (bank 6, and the
  free upper half of bank 5): not the one it reads, nor one that a script
  around it still reads. None free: "no room in the REU", `$?` 1. That
  takes three stages in a script inside a script, both with a pipe as
  input, or a pipe in a third such script inside them.
- As before, a script whose output goes into a pipe or file cannot
  redirect or pipe its own lines ("one output redirection at a time");
  such a line now also sets `$?` to 1.

Tests: g16.py.

## Ideas from geoShell (2026-12-18)

Bruce Thomas pointed to Maurice Randall's geoShell 2.2 (1992-2000,
"All Rights Reserved": ideas only, never its code, tables or texts; a
credit comment where behaviour follows it). Compared from its manuals
(build/geoshell-compare.md, not kept in the repository). geoShell
replaces the deskTop and comes back after every program; its startup
file has boot-only and every-time parts, and a key held at the start
picks or skips it; single-key menus. gush has more of a scripting
language (variables, conditions, loops). Taken on the roadmap (the
user's choice, 2026-12-18):

1. Return to gush: with `start=gush`, EnterDeskTop starts gush again
   instead of the desktop (today `start=gush` counts only at the cold
   start, init.s); gushrc with a first-start part, and a key held at
   the start that skips it (and Settings > Start's auto-exec list).
2. `alias`, function keys bound to commands, a one-key read.
3. A document's name starts its program (FE_RUNDOC); `info FILE`.
4. Viewers (cat and more for geoWrite documents and text scraps), `lp`,
   ls filters by type and date, `cp -u`.

Done in VICE on 2026-12-24, not yet on the U64: 2, 3 and 4 (issues #82, #83,
#84; `lp`, an external command, on 2026-12-25). 1 (#81) is built too, at the end.

**Aliases (alias.s, overlay 3).** An alias is an entry of the table of
variables whose name starts with the byte 1, which no typed name can
hold: one table (1,536 bytes for both since then), and `set`, `$NAME`
and `unset` never meet one. RunPiped (flow.s) has the first word of each
stage of a typed line replaced, again and again until it is no alias; an
alias in use is marked (byte 2), so it is not used twice (sh's rule). A
script's commands are left alone, as in sh, so a user's aliases change
no script. A value may hold `|` but not `;`: statements are parted
before. An alias named F1-F8 is that key's line: run at once, or put in
at the cursor when it ends with a space. `read -n N NAME` ends after N
characters, without RETURN.

**cat and more (view.s, overlay 5).** A geoWrite document (class "Write
Image", VLIR) is read block by block with `GetBlock` (the engine's
streams refuse VLIR): pages 0-60, not the header, footer and pictures. A
1.x page starts with a ruler without an escape (20 bytes skipped). A
text scrap is a stream with its length first. The escapes (16 a picture,
17 a ruler, 23 a font) are skipped also over a block's end. On the
screen lines wrap between words; redirected text keeps its paragraphs
whole, so `cat letter > /usb0/letter.txt` makes a plain text file. The
document's drive keeps the document's folder as its current one. A
document's `.cvt` on the Ultimate is refused as before.

**ls filters (ls.s, overlay 5).** `-t` by kind, GEOS type or CBM type,
`-n` changed on or after a date, `-o` before it; type names are not
translated (scripts use them). Files without a date fit neither.

**cp -u, mv -u (newer.s, overlay 1).** Skipped when the target has the
same date or a later one; also tried with the name a copy between a GEOS
drive and the Ultimate gets (`.cvt` added or taken off). No date: copied.
The Ultimate writes its own date to a new file, so there "newer" means
newer than the copy was made; not testable in VICE.

### Back to gush after a program (#81)

Built 2026-12-24, as decided by the user that day: a variable in gushrc (no
second file), `exit` counts until gush is started again, a new task shows the
desktop.

**State.** Three bits of the information block's `guSafe` (`$C0FE`; names in
`src/inc/shell.inc`; the safe start has bits 7 and 6): `SHELL_SET`,
`start=gush` (init.s, after the auto-exec list was read; not in a safe
start); `SHELL_ON`, EnterDeskTop starts gush; `SHELL_RAN`, gush ran since the
cold start. A task's snapshot is all 64 KB, the block included, so every task
has its own, and a hibernated session keeps them.

**EnterDeskTop** (load.s, module 0): after the auto-execs, "gush" from drive E
when `SHELL_ON` is set; when it cannot start, the desktop. The cold start only
sets the bits, so with an auto-exec list gush now comes after it (before, the
desktop did). `exit` and the status line's "x" (cmds.s `ToDesktop`) and a new
task (task.s) clear `SHELL_ON`; gush's start sets it again when `SHELL_SET`
is.

**gushrc.** `VarsInit` sets `FIRST` to 1 or 0. When gush comes back after a
program (`SHELL_ON` and `SHELL_RAN` set), `rcHold` keeps gushrc from starting
a GEOS program or document (prog.s `Held`), or gush would never reach its
prompt; without `start=gush` a program in gushrc starts each time, as before.
SHIFT held skips gushrc, as it does the auto-exec list. Test:
tests/gush/g33.py.

## Scrolling back (built 2026-12-26 for Beta 6, #69)

`src/gush/back.s`; decided with the user the same day.

- **Kept:** `Scroll` (console.s) hands the shadow's first row, before it goes,
  to `BackKeep`: 80 bytes a line in both widths, in a ring in the
  application's REU bank 1 from `$8900` (the history has `$0000-$7FFF`,
  drives.s's nine pages `$8000-$88FF`): 380 lines. `clear` keeps nothing of
  what it wipes.
- **Shown:** at the prompt only (commands run inside `keyVector`, so no key
  or wheel click comes in between). The shadow stays the present screen: older
  rows are drawn from the REU (`OneRow`); any other key or a click brings the
  present back (`BackEnd`), and the key then does its work. The status line
  says how far back (`SH_BACK`, `Status`); no cursor meanwhile.
- **Keys:** the wheel, a row a click as in the lists (the Ultimate sends
  several clicks a notch), and C= with cursor up and down, 12 rows.
- **Drawing:** the picture is moved (`ConMove`: MoveData, or the VDC's own
  copy) and only the new rows drawn. At 1 MHz not measured.
- **Room afterwards:** the C64's core about 1,100 bytes free, the C128's 214,
  OV5 880-920.
- **Not in it:** searching, copying from old lines, keeping them after gush
  ends, scrolling while a command runs.
- **Tests:** `tests/gush/g35.py` (450 lines, past the ring's end, read from
  the bitmap, the present back dot by dot), `tests/desktop80/s4.py 40|80`.
