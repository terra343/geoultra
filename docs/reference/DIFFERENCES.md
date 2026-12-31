# GeoUltra and GEOS 2.0: differences for programmers

What a program can notice on GeoUltra that differs from, or goes
beyond, GEOS 2.0 as the Hitchhiker's Guide to GEOS (HG2G) describes it.
It is not complete, and GeoUltra does not promise that every GEOS program
runs. It describes today's code: no call or address is promised to stay as
it is. The general background is in
[`TECHNICAL_REFERENCE.md`](TECHNICAL_REFERENCE.md), the
calls themselves in
[`GEOS_API_REFERENCE.md`](GEOS_API_REFERENCE.md) (HG2G).

**Basis** column: **T** = a named test checks it; **C** = read from the
code only; **O** = open. "HG2G: silent" means the reference says nothing on the point. What GEOS 2.0 really does is
stated only where HG2G or a test says so. Written with an AI from the code
(2026-12-29); the sources stand in the comments of this file's text.

<!-- toc -->
<ul>
<li><a href="#1-calls-that-behave-differently">1. Calls that behave differently</a>
<ul>
<li><a href="#files-and-disks">Files and disks</a></li>
<li><a href="#program-start-and-end">Program start and end</a></li>
<li><a href="#memory-and-reu">Memory and REU</a></li>
<li><a href="#screen-and-text">Screen and text</a></li>
<li><a href="#dialogue-boxes">Dialogue boxes</a></li>
<li><a href="#input-and-time">Input and time</a></li>
<li><a href="#printing">Printing</a></li>
</ul></li>
<li><a href="#2-the-file-box-dbgetfiles-as-a-program-sees-it">2. The file box (DBGETFILES) as a program sees it</a>
<ul>
<li><a href="#what-is-shown">What is shown</a></li>
<li><a href="#what-the-program-passes">What the program passes</a></li>
<li><a href="#what-comes-back">What comes back</a></li>
<li><a href="#programs-that-look-at-the-names-themselves">Programs that look at the names themselves</a></li>
<li><a href="#drive-letters-and-megapatch">Drive letters and MegaPatch</a></li>
</ul></li>
<li><a href="#3-geoultra128">3. GeoUltra128</a>
<ul>
<li><a href="#geos-128-20-itself-differs-from-hg2g-here">GEOS 128 2.0 itself differs from HG2G here</a></li>
<li><a href="#geoultra128s-own-differences-from-geos-128">GeoUltra128&#x27;s own differences from GEOS 128</a></li>
</ul></li>
<li><a href="#4-what-is-not-there">4. What is not there</a>
</li>
</ul>
<!-- /toc -->

## 1. Calls that behave differently

### Files and disks

| Call | GEOS 2.0 / HG2G | GeoUltra | What to do | Basis |
|---|---|---|---|---|
| `FindFile` `$C20B` | the current directory, which is the whole disk | for a desk accessory, font, printer driver or application not there: the parent folders (16 levels at most), then the program's own folder if it was started from there for a document | take the entry returned; do not assume it lies in the current folder | T `tests/drives/folders.py` (fonts), else C <!-- src: src/kernal/rootmerge.s:92,201-240; src/kernal/docfold.s:12-30 --> |
| `FindFile`, `GetFile`, `OpenRecordFile` | current drive only | after the folders, the read-only system drive E, for desk accessories, fonts and printer drivers (not applications) | expect `WR_PR_ON` when writing such a file; do not expect `DeleteFile` or `RenameFile` to find it | T `tests/drives/sysfont.py` (font); else C <!-- src: src/kernal/sysdrive.s:251-286; src/drivers/reudrv.s:262-266; src/kernal/vlir.s:62 --> |
| `DeleteFile` `$C238`, `RenameFile` `$C259` | call `FindFile` first | search the current folder only; no parents, no E. A VLIR file that another task has open is refused with `X` = `$52` | a file that `FindFile` found can give `FILE_NOT_FOUND` here; show any non-zero `X` as an error | search C; refusal T `tests/desktop/d23.py` <!-- src: src/kernal/filewrite.s:293,453; src/kernal/sysdrive.s:14-18 --> |
| `FindFTypes` `$C23B` | the current directory | `DESK_ACC`, `FONT`, `APPLICATION`: parent folders are added. `DESK_ACC`, `FONT`: E's too. Of E's desk accessories only the first is listed (GU Folder), before the others; one font per font ID. `PRINTER`: no E, no parents | pass a correct `r7H`; do not rely on directory order; a printer picker does not list E's drivers | T `folders.py` (parents); else C <!-- src: src/kernal/rootmerge.s:166-199; src/kernal/sysdrive.s:187-235,503-510 --> |
| `FindFile`, `DeleteFile`, `SaveFile` with a scrap name | scraps are files on the current disk | a name of 11 characters ending in " Scrap" (sequential) goes to one store in the REU, the same from every drive and task. `FindFile` falls back to an old scrap on the disk | reach scraps by name through these calls. The store holds 8 scrap files, about 127 KB | T `tests/apps/clipboard.py` <!-- src: src/kernal/scrap.s:89-110,204-220; src/inc/scrapname.inc:7; src/inc/sysdrive.inc:13-19 --> |
| `FindFTypes`, `RenameFile`, raw directory reads with scraps | the scrap is an ordinary entry | a stored scrap is in no disk directory: not listed, and `RenameFile` does not find it | do not list or rename scraps | C <!-- src: src/kernal/jumptab.txt:84,94,109; src/kernal/scrap.s:64-75 --> |
| `SaveFile` `$C1ED` of a scrap | returns `r1` = last block, `r6` = `fileTrScTab` | writes to the store; those returns are not set up the same way. It works with a write-protected disk | after saving a scrap, use only `X` | C <!-- src: src/kernal/scrap.s:204-260,356-430; src/inc/sysdrive.inc:14-16 --> |
| `OpenDisk`, `GetBlock`, directory calls on native and 1581 drives | no folders | each drive keeps a current folder. The program sees it as the whole disk; `curDirHead` is the folder's header and the disk name is the folder's name | do not take the disk name as the identity of an image; `OpenDisk` does not return to the root | T `folders.py`, `tests/drives/part81.py`; `OpenDisk` point C <!-- src: src/kernal/folders.s:46-60; src/drivers/reudrv.s:1990-2060 --> |
| Start with a document in another folder | one directory | the document's folder is made current before the program runs; `dataDiskName` gets that folder's name | open the document in the current folder, as usual | C <!-- src: src/kernal/docfold.s:12-32,171-200 --> |
| `OpenRecordFile` `$C274` | opens the VLIR file | a file that another task has open is refused with `X` = `$52`. `A` = number of records and `Y` = current record are left as GEOS 2.0 leaves them | show any non-zero `X` as an error | registers T `tests/conformance/vlir.py`; refusal C <!-- src: src/kernal/task.s:142-148,1307-1315; src/inc/engine.inc:95; src/kernal/vlir.s:117-121 --> |
| `driveType` `$848E` | bit 7 marks a RAM drive | every drive is an image in the REU, so bit 7 is set (1541, 1571, 1581, native) | mask with `$0F` for the format; do not refuse a disk because it is a RAM drive | C <!-- src: src/drivers/reudrv.s:1407; docs/reference/GEOS_REFERENCE.md:124 --> |
| `SetDevice` `$C2B0` | "establish communication"; returns an error code | stores the number and, for 8-11, `curDrive` and `curType`. Always `X` = 0. Device 12 (drive E) cannot be selected | test `OpenDisk` or `driveType`, not `SetDevice`'s `X` | C <!-- src: src/kernal/disk.s:12-28 --> |
| `EnterTurbo`, `ExitTurbo`, `PurgeTurbo`, `NewDisk` | disk turbo code in the drive | nothing to do for an image; `X` = 0 | call them as usual | C <!-- src: src/drivers/reudrv.s:195-204 --> |
| `SendTSBytes`, `CheckErrors` (driver `$9030` table) | serial drive routines | a trap: the machine stops with a cycling border | do not call them | C <!-- src: src/drivers/reudrv.s:65-66; src/kernal/info.s:159 --> |
| `ReadLink` | reads the link; the rest of the buffer may or may not change | reads the whole block | nothing | C <!-- src: src/drivers/reudrv.s:68 --> |

### Program start and end

| Call | GEOS 2.0 / HG2G | GeoUltra | What to do | Basis |
|---|---|---|---|---|
| `LdApplic` `$C21D`, `GetFile` | loads and starts | an application whose permanent name starts "Configure" is refused: the desktop restarts and says why. The call does not return. Loading only (`r0L` bit 0) is allowed | do not ship a replacement for CONFIGURE's job | C <!-- src: src/kernal/sysdrive.s:288-345,409 --> |
| `LdApplic`, `GetFile` | the file runs as on disk | known programs are changed in memory after loading: the century (year 2000), the A/B drive switch, geoBASIC's address | a self-checksum of a listed program would differ. `[system] y2k=off` stops the century change | T `tests/apps/y2k.py`, `tests/drives/drvletters.py` <!-- src: src/kernal/y2k.s:18-30,60-95; src/kernal/docfold.s:105-169 --> |
| `StartAppl` `$C22F` | warm start, then the program | also: the jump table is restored, the program's REU is set (see below), and BASIC/Kernal zero page `$90`-`$AF` is cleared | do not expect patches or those bytes to survive a start | StartAppl state T `tests/conformance/load.py`; rest C <!-- src: src/kernal/load.s:250-265,280-299; src/inc/hw.inc:29-30 --> |
| Patched jump table | stays patched | restored at every `StartAppl` and `EnterDeskTop` | patch again at each start | C <!-- src: src/kernal/load.s:272-299 --> |
| `LdDeskAcc` `$C217`, `RstrAppl` `$C23E` | the area is swapped out around the accessory | swapped to the REU, not to a swap file on disk. After a drive letter in the accessory's file box, the previous drive is restored | no free disk space is needed for swapping | round trip T `tests/conformance/load.py`; rest C <!-- src: src/kernal/load.s:53,304-390; src/kernal/drvlist.s:32-44 --> |
| `EnterDeskTop` `$C22C` | looks for `DESK TOP` on each drive | writes changed drives back, then auto-exec files, then gush or GeoUltra's desktop from drive E. `DESK TOP` is tried only if that fails | do not expect to return to a particular desktop | C <!-- src: src/kernal/load.s:625-700 --> |
| `ToBASIC` | loads a program from the disk and starts BASIC | writes drives back and saves the session first. `LOAD "name",8..11` for a file on a GeoUltra drive loads from that drive if it fits `$0801`-`$9FFF`. Boot files of other GEOS systems are refused | see [Leaving GEOS](TECHNICAL_REFERENCE.md#leaving-geos-tobasic) | T `tests/drives/tobasic.py`; write-back C <!-- src: src/kernal/tobasic.s:244-260,311-320 --> |

### Memory and REU

| Call | GEOS 2.0 / HG2G | GeoUltra | What to do | Basis |
|---|---|---|---|---|
| `ramExpSize` `$88C3` | the REU banks found or configured | the program's own banks only: 8 by default (`legacy=`), plus banks borrowed at start, 32 in all by default (`reumax=`). Programs of class "GU ..." and gush borrow none | read it at every start | T `tests/kernal/lend.py` <!-- src: src/kernal/init.s:181-182; src/kernal/lend.s:64-95,155-175 --> |
| `DoRAMOp` `$C2D4`, `StashRAM`, `FetchRAM`, `SwapRAM`, `VerifyRAM` | `r3L` is an REU bank | `r3L` is translated to the task's area; a bank at or above `ramExpSize` gives `DEV_NOT_FOUND` | always go through these calls | T `lend.py`, `tests/conformance/misc.py` <!-- src: src/kernal/reu.s:62-76 --> |
| REU registers at `$DF00` | the same memory as the calls | the physical 16 MB, which holds the system, drives and other tasks | do not program the REU yourself | C <!-- src: src/kernal/reu.s:5-10 --> |
| `sysRAMFlg`, `MoveData` `$C17E` | DMA moves if configured | bit 7 is set at the cold start: `MoveData` uses DMA through the program's bank 0 | keep nothing lasting at the start of bank 0 | DMA move T `misc.py`; flag C <!-- src: src/kernal/init.s:183-185; src/kernal/reu.s:121-170 --> |

### Screen and text

| Call | GEOS 2.0 / HG2G | GeoUltra | What to do | Basis |
|---|---|---|---|---|
| `PutString` `$C148`, `DBTXTSTR`, `DBVARSTR`, menu texts | the string at the address | an address in `$D800`-`$DFFF` is read as the number of a GeoUltra text, which is fetched and drawn; `r0` then points into the kernal's copy | never keep a string there | C <!-- src: src/kernal/text.s:990-1001; src/kernal/gettext.s:159-163 --> |
| Fonts found on every drive | fonts on the disk | system fonts and E's fonts are added. Their blocks appear as tracks 238-255 of each drive; scraps use 246-247 | treat track numbers from `FindFile` as opaque | T `sysfont.py`; tracks C <!-- src: src/inc/sysdrive.inc:5-30; src/drivers/reudrv.s:394-414 --> |
| Screen colours at a start | not compared | each application start fills the colour matrix from `screencolors` | set your own colours if you need others | C <!-- src: src/kernal/sysdrive.s:329-340 --> |

### Dialogue boxes

| Call | GEOS 2.0 / HG2G | GeoUltra | What to do | Basis |
|---|---|---|---|---|
| RETURN | HG2G: silent | presses OK. With a file list and no OK it presses OPEN | if the box has its own `keyVector`, neither is installed | T `tests/drives/filebox.py` <!-- src: src/kernal/dialog.s:248-258,389-412; src/kernal/filebox.s:207-213 --> |
| `DBGETFILES` with flags | type byte 16 | the two top bits (MegaPatch) are accepted: bit 6 asks for drive letters, bit 7 is ignored | see section 2 | T `tests/drives/mpdialog.py` <!-- src: src/kernal/dialog.s:147-153; src/kernal/drvlist.s:66-90 --> |

### Input and time

| Item | GEOS 2.0 / HG2G | GeoUltra | What to do | Basis |
|---|---|---|---|---|
| Right button, wheel | HG2G: silent | `guMouse2` at `$C0E6`: bit 7 clear while held, bit 6 set on a press (the reader clears it); MainLoop consumes the wheel | test the "GU" signature first | C <!-- src: src/kernal/info.s:89-93 --> |
| CTRL + cursor keys, CTRL + RETURN | keys, queued | move the pointer, click (held as long as RETURN) | do not use them as keys; a loop of your own that does not return to MainLoop does not see them | C <!-- src: src/kernal/keyboard.s KeyPost; src/kernal/task.s KeyPointer --> |
| `year` and dates | two digits, set by the user | set from the Ultimate's clock (or NTP) at the cold start; the build date before that | two-digit years are still what files carry | C <!-- src: src/kernal/time.s:40-60; src/kernal/init.s:22 --> |
| Ultimate 64 turbo; `Sleep`, processes | counted in interrupts | the interrupt stays once a frame; code itself runs faster. `InitForIO` drops to 1 MHz | do not time by counting cycles; `[system] slow=` keeps a program at 1 MHz | speed per program C; timing O <!-- src: src/kernal/speed.s:1-10; src/drivers/reudrv.s:107-135; docs/reference/TECHNICAL_REFERENCE.md:261-269 --> |
| `GetSerialNumber` `$C196` | the kernal's serial number | the `[serials]` entry for the running program, else the system's, else GeoUltra's own | do not tie data to the number | T `tests/engine/serials.py` <!-- src: src/kernal/misc.s:411-440 --> |

### Printing

| Call | GEOS 2.0 / HG2G | GeoUltra | What to do | Basis |
|---|---|---|---|---|
| Driver calls at `$7900` | print while the program waits | a driver loaded with `GetFile`/`LdFile` has its entries replaced (all but `GetDimensions`): calls go into a queue and return; MainLoop plays them | load the driver with `GetFile`; do not read or checksum its entries | T `tests/spool/sp3.py` <!-- src: src/kernal/spool.s:189-205,386-470 --> |
| `StartPrint`, `StopPrint` errors | `X` reports the printer | `X` = 0 once queued; printer errors pause the queue instead. a call that does not fit a paused, full queue gives `DEV_NOT_FOUND` (`StartPrint` when no whole page fits) | keep the error check; do not expect it to report the printer | C <!-- src: src/kernal/spool.s:500-560,1090-1095 --> |

## 2. The file box (`DBGETFILES`) as a program sees it

### What is shown

- A list with no 15-name limit (up to 1700 entries), sorted by name, folders
  first. Rows for `..` and `/name` appear on native drives and 1581
  partitions. `boxsort=off` keeps directory order. (T `filebox.py`,
  `filedialog.py`) <!-- src: src/inc/filebox.inc:7; src/kernal/filebox.s:318-380 -->
- **Exception:** for `DESK_ACC`, `APPLICATION` and `FONT` the files come from
  `FindFTypes`: 15 names at most, parents and E included as in section 1.
  A program that has put its own routine in the `FindFTypes` jump table
  gets that routine's 15 names for any type. (C) <!-- src: src/kernal/filebox.s:436-475 -->
- Printer drivers and documents come from the current folder only. (C) <!-- src: src/kernal/filebox.s:381-434 -->
- `r7L` is compared exactly: 0 lists files of GEOS type 0, not all files.
  HG2G says "NULL for all". What GEOS 2.0 does: O. <!-- src: src/kernal/filebox.s:396-399; docs/reference/GEOS_API_REFERENCE.md:21 -->
- Eight rows with size and date (`boxrows=5` gives GEOS 2.0's five). The box
  stays at five rows when one of the program's items lies below the list. (T
  `filebox.py`) <!-- src: src/kernal/filebox.s:1262-1300 -->
- The taller box covers 56 more lines. Things drawn there by the program's own
  `DB_USR_ROUT` are not detected. The screen is restored afterwards. (C;
  restore T `filebox.py`) <!-- src: docs/design/FILEBOX.md:113-129 -->

### What the program passes

As HG2G: `r5` = a 17-byte name buffer, `r7L` = GEOS type, `r10` = permanent
name or 0. A name already in the buffer starts selected. No larger buffer is
needed. <!-- src: src/kernal/filebox.s:66-70,731-795 -->

### What comes back

| Ending | `r0L` | Name buffer | Basis |
|---|---|---|---|
| OPEN, or double click, on a file | `OPEN` | the name | T `filebox.py`, `filedialog.py` <!-- src: src/kernal/filebox.s:797-860 --> |
| OPEN, double click or RETURN on a folder row | box stays open | emptied; the folder is entered | T `filedialog.py` <!-- src: src/kernal/filebox.s:254-312 --> |
| CANCEL, DISK or another icon | that icon | the selected file's name; empty when a folder row or nothing is selected | C <!-- src: src/kernal/filebox.s:696-727; src/kernal/dialog.s:376-388 --> |
| Drive letter, `DBGETFILES` with bit 6 | `$88`-`$8B` (A-D) | do not use it: switch drive and open the box again | T `mpdialog.py` <!-- src: src/kernal/drvlist.s:136-172 --> |

- **Empty names are normal.** When the list starts with a folder, that row is
  selected and the buffer is empty. Test for it. (C) <!-- src: src/kernal/filebox.s:696-714,731-735 -->
- **The current folder stays where the user went**, also after CANCEL. Nothing
  puts it back. If your program has files in another folder of the same drive,
  see what `FindFile` still reaches (section 1). (C) <!-- src: src/kernal/filebox.s:278-288 -->
- **The current drive is not changed by the box**, except where stated below.
  A letter only ends the box with the answer: switch drive, call `OpenDisk`,
  open the box again. (C) <!-- src: src/kernal/drvlist.s:136-172 -->

### Programs that look at the names themselves

`fileTrScTab` still holds up to 15 names, 17 bytes each. They are the names
**from the first visible row on**, not from the start of the list, and they
change with every scroll. Entries can be `..` or `/folder`. Do not compute a
file from a row number or an index; read the buffer at `r5`. (T `filebox.py`
for the 15 names) <!-- src: src/kernal/filebox.s:628-666 -->

### Drive letters and MegaPatch

- With bit 6 set, the letters of drives with an image are drawn; the current
  one is inverted. Bit 7 (partition icon) has no effect. <!-- src: src/kernal/drvlist.s:66-134 -->
- Some known GEOS 2.0 programs get letters without asking: their drive switch
  is changed in memory, and a letter gives the program's own Drive answer
  (T `drvletters.py`). Photo Manager and Text Manager: the box switches drive
  itself (C). <!-- src: src/kernal/drvlist.s:136-205; src/kernal/docfold.s:64-90 -->

## 3. GeoUltra128

Detect it with "GU" at `$C0E0` and `c128Flag` = `$80`. The overview is in
[GeoUltra128](TECHNICAL_REFERENCE.md#geoultra128).
<!-- src: src/kernal/info.s:28-32,82 -->

### GEOS 128 2.0 itself differs from HG2G here

These were observed on GEOS 128 2.0
([Findings](../design/C128.md#findings)). They are not GeoUltra's
choices. "Follows" means: there is a case in `tests/conformance128/`, and it
is not listed as a known difference in `known.py`. <!-- src: docs/design/C128.md:543-583; tests/conformance128/known.py:6-64 -->

| Call | HG2G | GEOS 128 2.0 | GeoUltra128 |
|---|---|---|---|
| `SwapBData`, `VerifyBData` | the opposite bank numbering | 0 = back, 1 = front, as `MoveBData` | follows <!-- src: docs/design/C128.md:596 --> |
| `DoBOp` mode 1 | from ADDR2's bank to ADDR1's, `r0`/`r1` exchanged | within `r3L`'s bank; `r3H` ignored, no exchange | follows <!-- src: docs/design/C128.md:597; src/kernal/screen80.s:334-337 --> |
| `AccessCache`, erased block | Z = 1 | Z = 0 | follows <!-- src: docs/design/C128.md:599 --> |
| `NormalizeX`, negative value in 80 columns | doubled | not twice the value | follows <!-- src: docs/design/C128.md:600 --> |
| `ExitTurbo` | `X` = error | `X` unchanged | **differs**: sets `X` = 0 <!-- src: docs/design/C128.md:608; tests/conformance128/known.py:42; src/drivers/reudrv.s:202-204 --> |
| Menu with `DOUBLE_W` on its right side | pointer cannot use it | it can; presses to the right also count | works, but presses beside it do **not** count <!-- src: docs/design/C128.md:609; tests/conformance128/known.py (menu right DOUBLE_W) --> |
| `GetFile` application with `ST_LD_AT_ADDR` | "optionally runs" | loads, then goes to the deskTop | **differs**: returns, as HG2G <!-- src: docs/design/C128.md:605; tests/conformance128/known.py:62 --> |
| `BRKVector` stack | | more bytes than on the C64, among them the MMU's `$FF00` | the bytes below the program differ <!-- src: docs/design/C128.md:612; tests/conformance128/known.py (BRK) --> |

Write code that works both ways: pull the right number of bytes in a BRK
handler, set `r3H` = `r3L` for `DoBOp` mode 1, and do not use `X` after
`ExitTurbo`.

### GeoUltra128's own differences from GEOS 128

| Item | GeoUltra128 | What to do | Basis |
|---|---|---|---|
| Desk accessory over 24 KB | allowed (GEOS 128: `X` = 11) | keep to 24 KB if it must run on GEOS 128 | known.py <!-- src: tests/conformance128/known.py:60 --> |
| KERNAL entries after `InitForIO` | `$FF90`-`$FFE9` as on GEOS 128; `$FF81`-`$FF8D` and `$FFEA`-`$FFF3` are not there | do not call those; GEOS's own serial printer drivers have not been tried | T, x128 only <!-- src: src/kernal/kcall128.s; tests/kernal/kcall128.py --> |
| Speed | 2 MHz in 80 columns; REU DMA is not safe at 2 MHz | use the kernal's RAM calls | C <!-- src: docs/reference/TECHNICAL_REFERENCE.md:316-340 --> |
| Soft pointer and sprites in a loop of your own | drawn at MainLoop only | call extension table +35; +40 for the hourglass | C <!-- src: src/kernal/folders.s:110-118 --> |
| `$D8C0`-`$DFFF`, block 1 | left free for the printer driver, where GEOS 128's deskTop puts it | do not use it | C <!-- src: docs/design/C128.md:905-915 --> |
| `DBGETFILES` in 80 columns | list and arrows twice as wide when the box is | nothing | T `tests/desktop80/b1.py` <!-- src: docs/design/C128.md:1122-1133 --> |
| ENTER and ESC | changed to RETURN and Cancel in GeoUltra's own boxes only | programs get the keys as before | C <!-- src: docs/design/C128.md:1006-1012 --> |
| `MoveData` to `$0000`-`$03FF` | by the CPU, because DMA does not see it | nothing | C <!-- src: src/kernal/reu.s:126-135 --> |
| Tasks, REU | at most four tasks | nothing | C <!-- src: docs/design/C128.md:1056-1058 --> |
| `ToBASIC` | BASIC 7.0; programs staged within `$1300`-`$FEFF` | | T `tests/drives/tobasic128.py` (VICE) <!-- src: docs/reference/ARCHITECTURE.md:1080-1095; src/kernal/tobasic128.s:1-20 --> |
| Program for the other screen | `GetFile` returns `X` = 14, as GEOS 128; GeoUltra's desktop then offers to switch | set the header byte `$60` correctly | T `tests/conformance128/disk128.py`, `tests/desktop80/o1.py` <!-- src: src/kernal/load.s:176-198; docs/design/C128.md:821-828 --> |
| VDC registers a program changed | set again when the next program starts; not kept across a task switch | do not rely on your own register values after a switch | C <!-- src: src/kernal/screen80.s:150-160; docs/design/C128.md:1057-1062 --> |

## 4. What is not there

- **Serial disk drives.** Drives A-D are images in the REU.
- **Drive code.** Code sent to a drive does not reach these drives. Some
  original-disk checks therefore fail; see
  [Serial numbers](TECHNICAL_REFERENCE.md#serial-numbers)
  (licensed copies only).
- **GEOS 2.0's internal addresses.** Only the documented jump table, variables
  and driver areas are meant to match. Code that jumps into the kernal
  elsewhere will find other code.
- **GEOS 2.0's input drivers.** They are not loaded. GeoUltra has its own for the
  1351, a joystick and the NEOS mouse, and takes driver files written for it (C= I in the
  desktop, [DRIVERS.md](../design/DRIVERS.md)).
- **Other disk drivers over `$9000`.** One driver serves all drive types; a
  program that loads its own will break the system.

The first three are in
[Compatibility notes](TECHNICAL_REFERENCE.md#compatibility-notes).
<!-- src: docs/reference/TECHNICAL_REFERENCE.md:342-353; src/kernal/sysdrive.s:288-298; C -->
