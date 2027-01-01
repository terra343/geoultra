---
title: GeoUltra reference manual
subtitle: Version 0.9.7 (Release Candidate 1), Ultimate 64 family
---

<!-- toc -->
<ul>
<li><a href="#about-this-manual">About this manual</a>
</li>
<li><a href="#gush-the-shell">gush, the shell</a>
<ul>
<li><a href="#starting-and-leaving">Starting and leaving</a></li>
<li><a href="#the-screen-and-keys">The screen and keys</a></li>
<li><a href="#paths">Paths</a></li>
<li><a href="#command-lines">Command lines</a></li>
<li><a href="#aliases-and-function-keys">Aliases and function keys</a></li>
<li><a href="#control-flow-and-scripts">Control flow and scripts</a></li>
<li><a href="#commands">Commands</a></li>
<li><a href="#gush-in-another-language">gush in another language</a></li>
<li><a href="#validate-checking-a-disk">validate: checking a disk</a></li>
</ul></li>
<li><a href="#files-on-the-stick">Files on the stick</a>
</li>
<li><a href="#appendix-error-numbers">Appendix: error numbers</a>
<ul>
<li><a href="#geos-disk-errors">GEOS disk errors</a></li>
<li><a href="#geoultras-own-errors">GeoUltra&#x27;s own errors</a></li>
</ul></li>
</ul>
<!-- /toc -->

# About this manual

The user manual (GEOULTRA_MANUAL) describes GeoUltra as you use it every
day. This one has the parts you look up: gush, GeoUltra's shell, with
all its commands; the files GeoUltra keeps on the stick and the keys of
SETTINGS.INI; and what error numbers mean.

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
- Instead of the desktop: `start=gush` in the `[system]` section of
  `SETTINGS.INI`. GeoUltra then starts with gush, and a program that ends
  returns to gush.
- `exit`, or a click on the "x" at the right of its status line,
  returns to the desktop. With `start=gush`, programs then return to the
  desktop too, until you start gush again. A new task always starts with
  the desktop.

At its start gush runs `GEOULTRA/gushrc` if it exists (a script: set
variables, `PATH`, aliases and function keys, see below), and reads the history of earlier sessions from
`GEOULTRA/gush_history`. Hold SHIFT while gush starts to skip `gushrc`.

With `start=gush`, gush starts again after every program, and `gushrc` runs
each time. The variable `FIRST` is 1 at the first start after GeoUltra
itself started, and 0 after that, for what should happen only once:

```
if [ $FIRST = 1 ]
then
echo Good morning
fi
```

A GEOS program named in `gushrc` is started the first time only: otherwise
you would never get to the prompt.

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
| C= + cursor up / down, the mouse wheel | scrolls back through earlier output, half a screen a key, a row a click; the last 380 lines are kept. Any other key or a click shows the present again |
| HOME | the cursor to the line's start |
| CLR | clear the screen |
| `<-` | complete the name before the cursor |
| `↑` (the key left of RESTORE) | types `\|` (elsewhere `^`) |
| C= + `:` `;` `↑` `-` `/` `*` `@` | type `{` `}` `\|` `_` `\` `~` `` ` `` (in every program, as in GEOS 2.0) |
| CTRL+A / CTRL+E | the line's start / end |
| CTRL+K / CTRL+U | cut the line after / before the cursor |
| CTRL+C, RUN/STOP | drop the line; stop `ls`, `more`, a copy |
| F1-F8 | the line set for that key ("Aliases and function keys" below) |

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
| `/usb0`, `/usb1`, `/usb2`, `/sd` | the Ultimate's file system; a stick behind a USB hub has the hub's port and its own (`/usb12`), a card reader's slots are `/usb0l1` and so on |
| `/` | the list of the above |

Relative paths, `.` and `..` work as usual. A drive's name and a colon
switches drives as on DOS: `b:` goes back to the folder you were last in
on drive B. The same with a device of the Ultimate: `usb0:`, `usb12:`,
`sd:`. On GEOS drives names are exact and case-sensitive; on the
Ultimate case-insensitive. GEOS allows "/" in a file's name (such as a
photo album named `MONTH/YEAR`); in a path type it as `\/`:
`cp /c/MONTH\/YEAR /b`. Completion with the <- key and patterns such as
`MON*` write it so for you. GEOS files copied onto the Ultimate become
`name.cvt` and come back as GEOS files; `-R` copies raw.

## Command lines

- **Words** are separated by spaces. `"..."` and `'...'` keep spaces;
  `\` takes the next character as it is.
- **Wildcards** `*` and `?` in a word's last part are replaced by the
  matching names. A line holds at most 32 words; only `cp`, `mv` and `rm`
  take more files from a pattern (`cp /a/* /d`: up to 1024, one after the
  other; RUN/STOP ends it).
- **Variables:** `NAME=value` sets one; `$NAME` or `${NAME}` uses it,
  also inside `"..."` but not inside `'...'`. `set` lists them, `unset
  NAME` removes one. `$?` is the last status: 0 when the line worked.
- `;` separates statements; `#` at a word's start begins a comment.
- **Redirection:** `> file` (new), `>> file` (appended), `< file`
  (input).
- **Pipes:** `a | b | c`, each command's output the next one's input
  (at most 32 KB per stage).

## Aliases and function keys

An alias is a short name for a longer line:

```
alias ll='ls -l' home='cd /a'
ll /b
```

`alias` alone lists them, `alias ll` shows one, `unalias ll` removes it
and `unalias -a` all of them. A name has at most 15 characters: letters,
digits, `_`, `-` and `.`. What follows the name on the line goes behind
the alias's text. An alias may name a command of its own name
(`alias ls='ls -l'`) and may hold a pipe, but no `;`. In quotes (`'ls'`)
the word is no alias, and the commands in a script never are, so a
script works the same for everyone. Aliases last until gush ends: put
the `alias` lines into `gushrc` to have them each time
(`alias >> /usb0/GEOULTRA/gushrc` adds the present ones).

An alias named F1 to F8 is what that key does: `alias F1='ls -l'` runs
the line at once, in place of what was typed; with a space at the end of
its text (`alias F3='cd '`) the text is put in at the cursor, to be
typed on.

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
variables; `read -n 1 KEY` reads one key without RETURN, for a menu in a
script (`-n 3`: three characters at most).

A plain text file whose name is typed runs as a script; so does `source
file [words]`. A program or other data is refused ("no text file"): a
PRG on the stick does not run from there, copy it to a GEOS drive first. A program file (PRG) on a GEOS drive typed by its name
runs in BASIC, after a question (see the user manual, "BASIC programs"; `-f` does not
ask). In a script `$0` is its path, `$1`-`$9` its words, `$#`
their number; `exit N` ends it with status N.

## Commands

| Command | |
| --- | --- |
| `ls [-l] [-t type] [-n date] [-o date] [path...]` | list; `-l` with type, size, date and the short name; `-t`, `-n`, `-o` only some of the files (below) |
| `cd [path]`, `cd -`, `pwd` | change / show the current folder; `cd -` goes back to the previous one (kept in `OLDPWD`) |
| `cp [-frRu] source... target` | copy, counting the files when there are several; asks before overwriting unless `-f`; `-r` folders; `-u` only files that are newer than the one there, or not there yet (below); `-R` raw (no CVT); a full DNP drive: asks to add 16 tracks (`-f`: adds them once without asking, then asks) |
| `mv [-fRu] source... target` | move or rename; `-u` as with `cp`: a file that is not newer stays where it is |
| `rm [-fr] path...` | delete (asks unless `-f`); `-r` a folder with everything in it, hidden files on the stick included |
| `mkdir [-p] [-t tracks] path...`, `rmdir [-f] path...` | folders (`-p`: the folders above made too, and no error when it is there already; `-t`: a 1581 partition's size; `rmdir` asks before it deletes a folder's hidden files on the Ultimate, `-f` without asking) |
| `cat [path...]`, `more [path...]` | show files; `more` a page at a time; of a geoWrite document or a text scrap the text |
| `df [path]` | free and total space |
| `validate [path]` | check the disk of a drive and make its BAM anew (below) |
| `mount`, `mount image /drive`, `umount /drive` | the drives' images; mount or unmount one |
| `resize [-t tracks] /drive` | a DNP drive's size: `-t` its tracks (2-255, 64 KB each), else as small as its files allow; its changes are written back first |
| `mkimg [-t tracks] type path [name]` | a new empty `d64`, `d71`, `d81` or `dnp` image |
| `free` | the REU's use |
| `turbo [-s] [step]` | the speed (0-15); `-s` saves it for the next start, `-s` alone the speed as it is now |
| `date [YYYY-MM-DD HH:MM[:SS]]` | show or set the clock |
| `ntp [server]` | set the clock from a time server; without `server`: the one in Settings, else the Ultimate's own clock |
| `reboot` | write the drives back and restart GeoUltra |
| `ifconfig` | the Ultimate's network interfaces (net0, net1, ... as the Ultimate names them): address, netmask, gateway and MAC address, or "link down" or "disabled" |
| `wget [-O name] http://host[:port]/path` | download a file over HTTP (no HTTPS) |
| `echo [-n] words...` | the words (`-n`: no new line after them) |
| `history` | the lines typed before, numbered, the oldest first |
| `clear`, `help [command]`, `exit [N]` | |
| `alias [name[=text]...]`, `unalias -a`, `unalias name...` | short names for lines, the function keys |
| `set`, `unset`, `source`, `test`, `[`, `read`, `true`, `false` | variables, scripts, conditions |

**ls by type and date:** `-t` takes `app`, `auto` (auto-exec), `da`
(desk accessory), `doc` (document), `font`, `printer`, `input` (GEOS
files of that type), `geos` (any GEOS file), `seq`, `prg`, `usr`, `rel`
(other files on a GEOS drive), `file` or `folder`. On the Ultimate only
`file` and `folder` find something. `-n 2026-12-01` lists what was
changed on that day or later, `-o 2026-12-01` what was changed before
it; files without a date are left out then.

**cp -u and dates:** a file without a date is always copied. On the
stick a file has the date it was copied there, not the original's; so
`cp -u /usb0/docs/* /a` after `cp /a/* /usb0/docs` may find the copies
newer.

**cat and more** show a geoWrite document's pages without the pictures,
rulers, fonts, header and footer. On the screen long lines are divided
between words; into a file or a pipe each paragraph is one line. A
document's `.cvt` on the stick is not shown this way.

A word that is no command is looked for as a program: by its path, in
the current folder, the root of each drive A-D, and the folders in
`PATH` (`/e/bin:/USB0/GEOULTRA/bin`). A GEOS application is started (a
document after its name is passed to it: `geoWrite letter`); a document
starts the program it was made with (`letter`), the newest version on
drives A-D, as on the desktop (in a folder of a D81, the program must be
in the same folder or on another drive); a desk
accessory runs and returns to gush; an external command (a GEOS file
of class `gush cmd`) runs inside gush; a text file runs as a script.
Your own external commands go into `GEOULTRA/bin`
(docs/reference/GUSH_COMMANDS.md explains how to write them).

Four external commands come with GeoUltra in `/e/bin`: `wc [files]`
(lines, words and bytes); `info files...`: a file's kind, size and date,
and for a GEOS file its class, author, the program a document was made
with and the comment; and `gufetch`, the system at a glance: a small
GU logo beside GeoUltra's version and build, the machine (the
Ultimate's name for it), the speed, the REU, drives a-e with their
images and free blocks, the tasks, the print queue, the desktop's
theme, the network address, the date and time and the NTP server.
`gufetch -s` gives the same lines without the logo, for scripts and
files (`gufetch -s > info.txt`), in the language GeoUltra is set to. The Ultimate's firmware version is not
shown: the C64 cannot ask the Ultimate for it.

The fourth, `lp [files]`, prints text with the printer driver chosen in
GEOS, through the print queue when that is on: `lp notes.txt`,
`ls -l | lp`, and the text of a geoWrite document or text scrap with
`cat LETTER | lp`. A page has 70 lines of 80 letters, in gush's own
letters; longer lines are wrapped at a word, a form feed (code 12)
starts a page, and so does each file. It prints graphics as geoWrite
does, so every GEOS driver will do, GU PDF too.

## gush in another language

With GeoUltra's language (Settings > System > Language, the line GeoUltra)
set to Deutsch or to a language pack's, gush's messages, questions and help
are in that language; the commands, their options and
the words of its scripts (`if`, `for`, `done` ...) stay as they are. A
question takes the language's own letters, "(j/n/a)", and y, n and a as
well. A script that looks for words in a command's output finds them in
the language set; `$?` and `test` do not depend on it.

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
see "Checking a disk" in the user manual.

# Files on the stick

GeoUltra's home folder `GEOULTRA` (on `/USB0`, `/USB1`, `/USB2`, another USB
device such as `/USB12`, or `/SD`, the first found):

| File or folder | |
| ------- | ------------------------------- |
| `MOUNTS.INI` | the images mounted at the start (`[drives]`, `A=` ... `D=`) |
| `SETTINGS.INI` | the settings (below) |
| `RECENT.INI` | the recent documents |
| `HIBERNAT.BIN` | a hibernated session |
| `FONTS.DNP` | the system fonts |
| `THEMES/` | the themes |
| `POINTERS/` | mouse pointers of your own (you make this folder) |
| `BACKUP/` | a copy of each image (up to 2 MB, or all with `backup=all`) before its first write after mounting |
| `print/` | PDF and PostScript files |
| `fonts/` | font CVTs to install (the top) and a library (subfolders) |
| `bin/` | your own gush commands |
| `data/` | what programs keep: `data/shared/ADDRESS.INI` (the address book in use, for GUlliver and GUru), `data/shared/books/` (the others), `data/shared/BOOK.TXT` (the name of the one in use), `data/gulliver/` (GUlliver's settings; `START.INI`: its start page's links) |
| `gushrc`, `gush_history` | gush's start script and history |

The main keys of `SETTINGS.INI` (Settings writes them; you can edit
them on a PC while GeoUltra is not running):

```
[system]
start=gush           (gush instead of the desktop, also after a program)
serial=12AB          (none: the boot disk's; 4755: GeoUltra's own)
protection=bypass    (the bypass; leave out for off)
y2k=off              (no year-2000 correction, see the user manual, "Limits and known problems"; on without it)
backup=off           (no backup copy in BACKUP/ before an image's first write;
                      without the key: images up to 2 MB; backup=all: every image)
language=de          (GeoUltra in German; English without it; nl, or another
                     language: its pack lang/nl.gul in the GEOULTRA folder)
charset=de           (programs' characters as in German GEOS; as in English GEOS without it)
dates=dot            (12.11.1986; iso: 1986-11-12; us: 11/12/1986; without it 12 Nov 1986)
decimal=comma        (1,5; a point without it)
hours=12             (9:42 pm; 21:42 without it)
diskfonts=hide       (programs' font lists: only the system fonts)
boxsort=off          (programs' file boxes in the disk's order; sorted without it)
boxrows=5            (programs' file boxes with GEOS 2.0's 5 names; 8 and an info line without it)
wheel=off            (the mouse wheel does nothing; without it: GeoUltra's lists, gush, geoWrite 2)
input=joystick       (the input driver: joystick, neos, 1351, or NAME for drivers/NAME.gud in the
                      GEOULTRA folder; without it the 1351's; C=I in the desktop writes it)
autoexec=/a/CONFIGURE (one line per auto-exec program, in order)
home=usb1            (the home folder on that device: usb0, usb12 ..., sd; first or
                      without the key: the first device that has one; that
                      device is waited for, up to 10 s)
columns=80           (GeoUltra128: the desktop comes up in 80 columns, or 40, whatever the
                      40/80 key says; without it, as the key says)
reu=6                (the area for programs' REU and the print queue, MB: 4-8; default 6)
legacy=1024          (each task's own REU, KB: 512-4096; default 512)
reumax=2048          (a program's REU at most with what it borrows, KB: 512-4096; default 2048)
tasks=4              (task slots, 1-8; default 4)
spool=512            (the print queue's part never lent, KB: 128-2048; default 1024)

[desktop]
theme=GeoUltra
view=list            (list, icons, detailed; panel: GeoUltra128 in 80 columns)
sort=name            (name, date, size, type, off: the disk's own order;
                      "-" in front: reversed)
folded=-             (the sidebar's folded sections: d drives, u Ultimate,
                      f favourites, r recent; -: none)
clock=show           (show, off; until Beta 5 also 24 and 12: 12 becomes hours=12 above)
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
  "error N" (decimal: N = 5 is \$05). `$?` holds the last line's number.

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
| $54 | the folder holds hidden files (names starting with "."; gush's `rmdir` asks before it deletes them) |

gush's own messages ("wrong words (see help)", "no answer in time" and
the others) always show in words.
