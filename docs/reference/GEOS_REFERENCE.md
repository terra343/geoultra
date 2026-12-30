---
name: geos-reference
description: GEOS 64/128 technical reference for writing GEOS applications in C (Oscar64/cc65) - memory and zero-page maps, application lifecycle, MainLoop/IRQ, menus/icons/dialogs, processes, text/graphics, file system, VLIR, file header, CVT, REU, GEOS 128 80-column, Wheels/MegaPatch3/GDOS64 differences, detection, gotchas
metadata:
  type: reference
---

# GEOS technical reference

Curated reference for writing GEOS applications (C64 and C128, GEOS 2.0,
Wheels, MegaPatch3, GDOS64) in C with Oscar64 or cc65. Built 2026-10-24 for
the GeoUTools Oscar64 port and the `geos-oscar64` library. The per-routine
API (address, parameters, returns, destroys for all ~200 jump-table
routines) is in the companion `GEOS_API_REFERENCE.md`
(`~/.claude/geos_api_reference.md`), generated from HG2G.

Sources, in order of authority for this document:

- **HG2G2022**: *The Hitchhiker's Guide to GEOS v2022* (Berkeley Softworks
  1988; digitised, merged with the Official GEOS Programmer's Reference
  Guide and extended with Wheels 4.4 by Paul B Murdaugh 2020-2022).
  https://github.com/geos64128/HG2G2022 (PDF, freely redistributable
  without fee, see its licence page). Text extraction:
  `mutool draw -F txt -o hg2g.txt HG2G-v2022.220411.pdf`. API entries are
  findable by searching `Name:` (with colon).
- **mist64/geos**: the GEOS 2.0 / GEOS 128 2.0 / Wheels kernal, reassembled
  as buildable ca65 source by Maciej Witkowiak and Michael Steil.
  https://github.com/mist64/geos. `inc/geossym.inc` (variables),
  `inc/const.inc` (constants), `inc/jumptab.inc` (jump table),
  `kernal/` (code), `drv/` (disk drivers).
- **area6510 (Markus Kanet)**: MegaPatch3 V3.3r12 and GDOS64 V1.03
  sources. https://bitbucket.org/mkgit64/area6510 `releases/geos-megapatch/src`
  and `releases/geos-gdos64/src`. The sources are MegaAssembler files in
  geoWrite VLIR format on D81 images; extract with
  `~/.claude/tools/geos/geosextract.py image.d81 outdir` (German comments,
  umlauts as `{ | }`).
- **cc65 GEOS library**: `libsrc/geos-common`, `libsrc/geos-cbm`,
  `include/geos/*.h` (zlib licence), https://github.com/cc65/cc65 and
  https://cc65.github.io/doc/geos.html. The C API naming convention
  (`Rectangle()`, `DoMenu(&menu)`, `struct fileheader`) comes from here.
- Lyonlabs/Cenbe GEOS pages, https://www.lyonlabs.org/commodore/onrequest/geos/
  (I/O banking idiom, programming tips).

Abbreviations: **r0..r15** GEOS pseudo-registers (zero page words),
**a0..a9** application pseudo-registers, **DA** desk accessory,
**HG2G 20-31** = HG2G page 31 of chapter 20.

---

## 1. Platforms and version detection

GEOS variants in use today, all with the same jump table at `$C100`:

| System | Machine | Notes |
|---|---|---|
| GEOS 64 2.0 (Berkeley) | C64 | Reference behaviour. 1541/1571/1581, REU up to 2 MB, RAM 1541/1571/1581 drives. |
| GEOS 128 2.0 | C128 | 40 and 80 columns, apps run in front RAM (bank 1), extra jump table entries. |
| Wheels 64 / 128 4.4 | C64 / C128 | Maurice Randall. Native-mode partitions, CMD support, extra jump table (HG2G ch. 21). `version` = `$44`. |
| MegaPatch3 64/128 V3.3 | C64 / C128 | Markus Kanet. Patches GEOS 2.0: CMD FD/HD/RL, SD2IEC, native RAM drives (REU, GeoRAM, SuperRAM, C=REU), TaskManager, spooler. "MP" at `MP3_CODE` (`$C014`). |
| GDOS64 V1.0x | C64 | Successor of MP3 64 (Markus Kanet, 2024+). bootName "GDOS64-V3". GeoDesk64 desktop. |
| Gateway | C64/C128 | Alternative desktop/kernal (not covered). |

Kernal information bytes (`$C000`-`$C02F`, preserved in all variants):

| Address | Name | Content |
|---|---|---|
| `$C000` | BootGEOS / SystemReBoot | `jmp` reboot GEOS |
| `$C003` | ResetHandle | internal vector |
| `$C006` | bootName | "GEOS BOOT" (GEOS/MP3), "GDOS64-V3" (GDOS64) |
| `$C00F` | version | `$20` = 2.0 (also MP3), `$44` = Wheels 4.4 |
| `$C010` | nationality | 0 = English, 1 = German |
| `$C011` | sysVersion | MP3/GDOS internal |
| `$C012` | sysFlgCopy | copy of sysRAMFlg |
| `$C013` | c128Flag | bit 7 set = GEOS 128 |
| `$C014` | MP3_CODE | "MP" when MegaPatch3 is installed |
| `$C018` | dateCopy | MP3: copy of the date |

C check (cc65's `get_ostype()` does the equivalent):

```c
#define c128Flag (*(volatile unsigned char *)0xC013)
#define geosVersion (*(volatile unsigned char *)0xC00F)
bool is128 = c128Flag & 0x80;
bool isMP3 = PEEK(0xC014) == 'M' && PEEK(0xC015) == 'P';
```

`graphMode` (`$3F`, GEOS 128 only): bit 7 set = 80 columns (`GR_80`).

---

## 2. Memory map (GEOS 64)

| Range | Use |
|---|---|
| `$0000`-`$0001` | 6510 port. GEOS runs with `$01` = `$30` (all RAM); I/O is banked in only inside GEOS routines and interrupts. |
| `$0002`-`$00FF` | zero page, see section 3 |
| `$0100`-`$01FF` | 6502 stack. `StartAppl` resets SP to `$FF`. |
| `$0200`-`$03FF` | C64 Kernal RAM (`APP_LVAR` `$0200`): free when the Kernal is not used, but disk drivers using Kernal IEC (MP3/GDOS CMD/SD2IEC/IEC-bus drivers) need `$0200`-`$03FF` parts; keep app use to buffers that are not live across disk calls. `$0314`-`$0319` IRQ/BRK/NMI vectors. |
| `$0400`-`$5FFF` | **application code and data** (`APP_RAM`), 23 KB |
| `$6000`-`$7F3F` | background screen buffer (`BACK_SCR_BASE`). Free for the application if it never sets `ST_WR_BACK` and does not use RecoverRectangle/menus/dialogs that restore from it (cc65: `__BACKBUFSIZE__`). |
| `$7900`-`$7F3F` | printer driver (`PRINTBASE`) when loaded (inside the back buffer) |
| `$7F40`-`$7FFF` | application RAM, 192 bytes |
| `$8000`-`$84FF` | `OS_VARS`: `diskBlkBuf` `$8000`, `fileHeader` `$8100`, `curDirHead` `$8200`, `fileTrScTab` `$8300`, `dirEntryBuf` `$8400`, GEOS variables `$841E`-`$8697` |
| `$8A00` | sprite pictures (`SPRITE_PICS`) |
| `$8C00` | colour matrix (`COLOR_MATRIX`) |
| `$9000`-`$9D7F` | disk driver (`DISK_BASE`, `$0D80` bytes) |
| `$A000`-`$BF3F` | foreground screen bitmap (`SCREEN_BASE`), VIC bank 2 |
| `$BF40`-`$FFFF` | GEOS kernal (jump table `$C100`), I/O at `$D000` when banked in, input driver at `$FE80` (`MOUSE_BASE`) |

AUTO_EXEC applications running during boot must not touch `$5000`-`$5FFF`:
the kernal boot code is still there (HG2G G: Special Notes).

GEOS 128: the application runs in front RAM (bank 1) `$0400`-`$5FFF` like on
the C64; the background buffer, desk-accessory save area and soft sprites
live in "backRAM" (bank 0). Input drivers sit at `$FD00` (`MOUSE_BASE_128`,
file type `INPUT_128`). Desk accessories are limited to 24 KB.

Important GEOS variables (`inc/geossym.inc`):

| Address | Name | Notes |
|---|---|---|
| `$8489` | curDrive | current drive 8-11. Never write directly: use `SetDevice`. |
| `$848D` | NUMDRV | number of drives |
| `$848E` | driveType[4] | per drive A-D; bit 7 = RAM drive, bit 6 = shadowed, low nibble DRV_1541=1/1571=2/1581=3, MP3/Wheels add native (4) |
| `$841E`/`$8430` | DrACurDkNm/DrBCurDkNm | current disk names |
| `$8442`/`$8453` | dataFileName/dataDiskName | passed by deskTop on open/print |
| `$849B` | appMain | vector called every MainLoop pass |
| `$849D`/`$849F` | intTopVector/intBotVector | IRQ hooks (default InterruptMain / NULL) |
| `$84A1` | mouseVector | called on mouse press |
| `$84A3` | keyVector | called on key press (key in `keyData` `$8504`) |
| `$84A5` | inputVector | input device change |
| `$84A7` | mouseFaultVec | pointer left the `mouseTop..mouseRight` box |
| `$84A9` | otherPressVec | press not on menu/icon |
| `$84AB` | StringFaultVec | text input fault |
| `$84AD` | alarmTmtVector | alarm |
| `$84AF` | BRKVector | BRK handler |
| `$84B1` | RecoverVector | menu background recover routine |
| `$8504`/`$8505` | keyData/mouseData | last key / button state (bit 7 = released) |
| `$8516`-`$851B` | year month day hour minutes seconds | system clock (year = 2 digits) |
| `$851F` | dlgBoxRamBuf | 417-byte system state save area of dialogs and DAs |

---

## 3. Zero page map, and what it means for C compilers

| Range | Owner |
|---|---|
| `$00`-`$01` | 6510 port |
| `$02`-`$21` | **r0-r15** pseudo-registers: parameters/results of GEOS routines; saved and restored by the GEOS IRQ handler |
| `$22`-`$3F` (`$48` on GEOS 128) | GEOS kernal variables: `curPattern $22`, `string $24`, `baselineOffset $26`, `curSetWidth $27`, `curHeight $29`, `curIndexTable $2A`, `cardDataPntr $2C`, `currentMode $2E`, `dispBufferOn $2F`, `mouseOn $30`, `msePicPtr $31`, `windowTop $33`, `windowBottom $34`, `leftMargin $35`, `rightMargin $37`, `pressFlag $39`, `mouseXPos $3A` (word), `mouseYPos $3C`, `returnAddress $3D`, `graphMode $3F` (128), internal vectors `$3F`-`$48` (IconDescVec, CallRLo/Hi, DBoxDesc) |
| `$49`-`$6F` | officially "GEOS and application", in practice unused by the kernal; cc65 puts its 32-byte runtime ZP at `$58`-`$77` |
| `$70`-`$7F` | **a2-a9**: application only |
| `$80`-`$FA` | C64 Kernal/BASIC area ("swappable Kernal I/O / application zpage space", `APP_ZIO`). GEOS itself uses: `$8B`-`$8F` disk driver work/TurboDOS flags (`d0`-`d2`, `TURBO_DD00`), `$90` STATUS, `$BA` curDevice. MP3/GDOS drivers that call Kernal IEC routines also use `$90`-`$95`, `$A3`-`$A5`, `$B7`-`$BC`; MP3 ToBasic and TaskMan use `$C6`, `$D3`, `$D6`. |
| `$FB`-`$FE` | **a0-a1**: application only |
| `$FF` | Kernal |

What the GEOS IRQ handler saves (mist64 `kernal/irq/irq.s`): A/X/Y,
`CallRLo`, `returnAddress` and **r0-r15**. It does not touch `$80`-`$FA`;
neither do InterruptMain, the mouse/keyboard scan or the standard input
drivers.

### C compiler implications

- **cc65** needs only 26+6 bytes of runtime ZP (`sp`, `sreg`, `regsave`,
  `ptr1-4`, `tmp1-4`, `regbank`) because locals live on a software stack in
  RAM. Its linker places them; the geos-cbm config uses `$58`-`$77`.
- **Oscar64** uses zero page as a register file: about 86-98 bytes at
  addresses fixed in the compiler per target (`oscar64/MachineTypes.cpp`,
  `Compiler.cpp`). Default C64 layout `$02`-`$63` collides with r0-r15 and
  the kernal variables. `-tm=atari` puts it at `$80`-`$D5`
  (WORK_Y `$80`, WORK `$81`, FPARAMS `$8B`-`$96`, IP `$97`, ACCU `$99`,
  ADDR `$9D`, STACK `$A1`, LOCALS `$A3`, TMP `$A5`, TMP_SAVED `$C5`-`$D4`)
  and the `zeropage` section at `$E0`-`$FF`. Combined with `-tf=bin` and a
  custom runtime (`-rt=`), nothing else Atari-specific applies (only the
  `__ATARI__` define and default regions, both overridden).
- `$80`-`$D5` overlaps the GEOS-owned `$8B`-`$90` and `$BA`, so a C runtime
  there must keep a **shadow copy of GEOS's `$80`-`$D5`** and exchange it:
  on every entry from GEOS into C (callback trampolines) and around every
  GEOS call that can reach a disk driver or the Kernal. The `geos-oscar64`
  library does this (I/O-class wrappers only by default,
  `-dGEOS_SWAP_ALL` for every call).
- Pointers passed to GEOS "zero page pointer" parameters (DBVARSTR,
  DBGETSTRING, `GetString`) must be r-registers or a0-a9, never a C
  register.

---

## 4. Application lifecycle

### Loading and start

1. The deskTop (or `GetFile`/`LdApplic`) loads the file at `O_GHST_ADDR`
   from its header (normally `$0400`).
2. `StartAppl` (mist64 `kernal/load/load1a.s`): `sei`, `cld`, **SP = `$FF`**,
   `InitMachine` (system state reset), `UseSystemFont`, then
   `CallRoutine(O_GHST_VEC)` from MainLoop entry (`_MNLP`): the
   initialisation routine is called with `jsr` and **must return with
   `rts`** to MainLoop.
3. GEOS 64/128 have cleared/initialised the screen; Apple GEOS did not
   (cc65 sets pattern 2 and `dispBufferOn = ST_WR_FORE|ST_WR_BACK` anyway).
4. Passed in: `r0L` = load options (`ST_LD_DATA $80` open data file,
   `ST_PR_DATA $40` print data file), `r2` -> `dataDiskName`, `r3` ->
   `dataFileName`.

Default state at start of a dialog box or auto-exec (HG2G 8): `currentMode`
plain text, `dispBufferOn` = fore|back, `mouseOn` = `%11100000`, arrow
pointer, window `0..199` x `0..319` (639 in 80 columns), `appMain` NULL,
`intTopVector` = InterruptMain, other vectors NULL.

### The event model

Applications never loop. After initialisation the application returns to
**MainLoop**, which repeatedly:

1. calls `appMain` if non-NULL (with Wheels: screensaver check first),
2. processes queued input: key presses (`keyVector`), mouse presses on
   menus, icons, or elsewhere (`otherPressVec`, `mouseVector`), input
   device changes (`inputVector`), mouse faults (`mouseFaultVec`),
3. runs expired processes (timers decremented by the IRQ) and sleeping
   routines (`Sleep`),
4. handles alarm, string input (`GetString`) and menu/dialog state.

Every application routine GEOS calls (menu item, icon handler, vector,
process event, dialog user routine) is entered by `jsr` from MainLoop and
must return with `rts` quickly. Long work must be split up (processes,
`appMain`) or the UI freezes. The C stack therefore only needs to survive
within one callback: at every callback entry the C runtime can start from
the same stack top.

The program's start is called with **interrupts off** (`StartAppl` does
`sei`; the `cli` comes after `CallRoutine` in `_MNLP`). A program that stays
in a loop of its own must do `cli` itself, or mouse and keyboard are dead
(GeoUltra's `columns` example, on a real C128, 2026-12-30).

Interrupt level (`IRQHandler`, every raster frame at line ~$FA): saves
r0-r15, scans keyboard and input driver (`ProcessMouse`), decrements
process timers and `Sleep` delays, double-click counter, alarm, random
number, then `intTopVector` and `intBotVector`. Code hooked into these
vectors runs with I/O banked in and must be IRQ-safe: a C function hooked
here would need the full C register block saved (not the shadow swap).

### Exiting

- `EnterDeskTop` (`$C22C`): reloads the deskTop, never returns. The
  normal way to quit.
- `ToBasic` (`$C241`): leaves GEOS to BASIC loading a program.
- `Panic` (`$C2C2`): system error box ("System error near $xxxx").
- A desk accessory ends with `RstrAppl` (`$C23E`), which restores the
  application, its screen and state from `dlgBoxRamBuf` and the swap
  file.

### File types that run

| Type | Value | Notes |
|---|---|---|
| APPLICATION | 6 | normal program, started by double click |
| AUTO_EXEC | 14 | run at boot by the kernal (before the deskTop), in directory order, each with `LdApplic`; also runnable by the user. Check `firstBoot` (`$88C5`, `FALSE` at boot): at boot do the boot job and exit with `EnterDeskTop` (the kernal patches `EnterDeskTop` during the boot loop to continue with the next auto-exec), otherwise act as a normal application. Only the joystick input driver is loaded at boot. No writes to `$5000`-`$5FFF` at boot. Using dialogs: back up `dlgBoxRamBuf` (417 bytes) around `DoDlgBox`. Full drive support only after Configure has run (place the file after CONFIGURE in the directory). |
| DESK_ACC | 5 | loaded on top of an application, which is saved to a swap file first; may only use the memory range in its header (`O_GHST_ADDR`..`O_GHEND_ADDR`); must not use the top 16 scanlines; must restore curDrive; cannot use dialogs unless it saves `dlgBoxRamBuf`. Ends with `RstrAppl`; can't abort from its init code directly: `appMain = RstrAppl`, then `rts`. |

Header flag `O_128_FLAGS` (header offset `$60`): bits 7/6 = `00` 40
columns only, `01` (`CF_40_80 $40`) 40 and 80, `10` not under GEOS 128,
`11` 80 columns only. GEOS 128's `LdApplic`/`LdDeskAcc` return
`INCOMPATIBLE` (14) if the flags don't allow the current `graphMode`.

---

## 5. Menus

`DoMenu` (`$C151`): `r0` = menu structure, `a` = item to centre the pointer
on. Only one menu tree is active; `DoMenu` replaces the previous one.

Menu structure (`OFF_MY_TOP` etc. in `const.inc`):

```
.byte top, bottom          ; y, pixels
.word left, right          ; x (| DOUBLE_W for 80 columns)
.byte type | count         ; HORIZONTAL ($00) or VERTICAL ($80) | CONSTRAINED ($40), item count (max 31)
; per item:
.word textPtr              ; null-terminated item text
.byte itemType             ; MENU_ACTION $00, DYN_SUB_MENU $40, SUB_MENU $80
.word pointer              ; routine (MENU_ACTION/DYN_SUB_MENU) or submenu structure
```

- `MENU_ACTION` routine: called with `a` = item number; it must call one of
  `ReDoMenu` (`$C193`, redraw the current level, stay in it),
  `GotoFirstMenu` (`$C1BD`, close all submenus, back to the main menu) or
  `DoPreviousMenu` (`$C190`) before returning, otherwise the menu stays
  "open". Typical: `GotoFirstMenu(); doTheThing(); return;`.
- `DYN_SUB_MENU` routine: called before the submenu opens, returns the
  submenu pointer in `r0` (used to change item texts, e.g. check marks with
  a leading `*`).
- `RecoverAllMenus` / `RecoverMenu` restore the screen under menus from
  the background buffer (or via `RecoverVector`).
- Menu text that needs to fit 80-column BSW 128 font: make `right` depend on
  `graphMode`.
- C API pattern (cc65 `struct menu`/`struct menuitem`): the routine pointer
  in an item is a function GEOS calls; with Oscar64 it must point to a
  callback trampoline, not directly to the C function.

---

## 6. Icons

`DoIcons` (`$C15A`): `r0` = icon table. **Every application must install at
least one icon**, even a dummy (1 scanline high, 1 byte wide, picture
pointer NULL), otherwise GEOS may misbehave (HG2G 13). Max 31 icons
(`MAX_ICONS`).

```
.byte count                 ; OFF_NM_ICNS
.word mouseX                ; OFF_IC_XMOUSE: pointer position after DoIcons
.byte mouseY                ; OFF_IC_YMOUSE
; per icon (8 bytes):
.word picture               ; OFF_PIC_ICON: compacted bitmap, NULL = disabled (not drawn, not clickable)
.byte x                     ; OFF_X_ICON_POS: in cards (8 pixels) (| DOUBLE_B for 80 columns)
.byte y                     ; OFF_Y_ICON_POS: pixels
.byte width                 ; OFF_WDTH_ICON: bytes (| DOUBLE_B)
.byte height                ; OFF_HEIGHT_ICON: pixels
.word service               ; OFF_SRV_RT_ICON: routine called on click, r0L = icon number
```

- `iconSelFlg` (`$84B5`): `ST_FLASH $80` flash the icon on selection,
  `ST_INVERT $40` leave it inverted.
- Double click: a second click while `dblClickCount` (`$8515`) is non-zero
  calls the routine again with `r0H` = TRUE.
- Icon pictures are in GEOS compacted bitmap format (section 9).

---

## 7. Dialog boxes

`DoDlgBox` (`$C256`): `r0` = dialog definition. Saves the system state to
`dlgBoxRamBuf`, runs its own MainLoop until an exit icon or
`RstrFrmDialog` ends it, restores the state, returns with `r0L` = the
command that ended it (OK=1, CANCEL=2, YES=3, NO=4, OPEN=5, DISK=6, or a
user value).

```
.byte DEF_DB_POS | pattern  ; $80 | shadow pattern: default position (32..127 x 64..255)
                            ; or SET_DB_POS ($00) | pattern followed by:
.byte top, bottom           ; .word left, right
; commands:
.byte OK, x_card, y         ; system icons OK..DISK: x in cards, y in pixels (DBI_X_0/1/2, DBI_Y_0/1/2)
.byte DBTXTSTR, x, y        ; .word text  - PutString at offset (baseline)
.byte DBVARSTR, x, y, zp    ; text pointer in zero-page register zp (r5-r10, r15, a0-a9)
.byte DBGETSTRING, x, y, zp, maxChars   ; input into buffer at (zp)
.byte DBSYSOPV              ; return on any press outside icons
.byte DBGRPHSTR             ; .word graphicsString  (must be the last command)
.byte DBGETFILES, x, y      ; file selector: r7L = GEOS type, r5 = 17-byte name buffer, r10 = class or NULL
.byte DBOPVEC               ; .word routine -> otherPressVec
.byte DBUSRICON, x, y       ; .word icon (pic, NULL, width, height, routine)
.byte DB_USR_ROUT           ; .word routine: called after the box is drawn, before the icons
.byte NULL                  ; end
```

Text constants: `TXT_LN_1_Y`..`TXT_LN_5_Y` = 16..80, `TXT_LN_X` = 16.
`BOLDON` (24), `PLAINTEXT` (27) etc. can be embedded in strings.

Library dialogs built on DoDlgBox (cc65 names): `DlgBoxOk`, `DlgBoxYesNo`,
`DlgBoxOkCancel`, `DlgBoxGetString`, `DlgBoxFileSelect`, `MessageBox`.

Notes: a dialog inside a dialog or a DA overwrites `dlgBoxRamBuf`;
`DBGETFILES` reads the disk (so for an Oscar64 runtime it is an I/O-class
call); `RstrFrmDialog` (`$C2BF`) ends a dialog from a user routine with
`sysDBData` (`$851D`) as result.

---

## 8. Processes, sleep and time

`InitProcesses` (`$C103`): `a` = count (max `MAX_PROCESSES` = 20), `r0` =
table of 4-byte entries `.word routine, .word timerReload` (timer in
frames, 60 Hz NTSC / 50 Hz PAL). All start frozen;
`RestartProcess(n)` starts one (reloads the timer).
`EnableProcess` forces it runnable now, `BlockProcess`/`UnblockProcess`
stop/allow the event call (timer keeps running), `FreezeProcess`/
`UnfreezeProcess` stop/continue the timer. Event routines run from
MainLoop, not from the IRQ.

`Sleep` (`$C199`): `r0` = frames; the code after the `jsr Sleep` is
resumed by MainLoop after the delay, the caller's return goes back to
MainLoop immediately. Hard to use from C (it captures the return address):
avoid, use a process instead.

System clock: `year`..`seconds` at `$8516`-`$851B`, updated by the kernal
from CIA1 TOD. Setting the GEOS time = write these bytes and the CIA TOD
(GeoUTime does both).

---

## 9. Graphics

Coordinates: x 0-319 (word), y 0-199 (byte). On GEOS 128 in 80 columns
x is 0-639: OR x and widths with `DOUBLE_W` ($8000) to have GEOS double
them in 80 columns (ignored in 40), add `ADD1_W` ($2000) to set bit 0 after
doubling (e.g. right edge `319|DOUBLE_W|ADD1_W`). Card x positions and byte
widths (icons, bitmaps) use `DOUBLE_B` ($80) / `ADD1_B` ($20).

`dispBufferOn` (`$2F`): `ST_WR_FORE $80` draw on screen, `ST_WR_BACK $40`
draw into the background buffer at `$6000`, both = normal. Both zero is an
undefined state. Applications that use the background buffer memory for
themselves must keep `ST_WR_BACK` clear and can't rely on
RecoverRectangle/menu recovery.

Main routines (registers: `r2L` top y, `r2H` bottom y, `r3` left x, `r4`
right x; `r11L` y for lines):

| Routine | Address | Does |
|---|---|---|
| SetPattern | `$C139` | `a` = pattern 0-33 (0 white, 1 black, 2 50% grey) |
| Rectangle / i_Rectangle | `$C124` / `$C19F` | fill with current pattern |
| FrameRectangle | `$C127` | `a` = bit pattern of the frame |
| InvertRectangle | `$C12A` | XOR |
| RecoverRectangle | `$C12D` | copy from background buffer |
| ImprintRectangle | `$C250` | copy screen to background buffer |
| HorizontalLine / VerticalLine | `$C118` / `$C121` | `a` = pattern byte |
| DrawLine / DrawPoint | `$C130` / `$C133` | carry/negative flags select draw/erase/recover |
| GraphicsString / i_GraphicsString | `$C136` / `$C1A8` | interpreted commands: MOVEPENTO 1, LINETO 2, RECTANGLETO 3, NEWPATTERN 5, ESC_PUTSTRING 6, FRAME_RECTO 7, PEN_X/Y/XY_DELTA 8-10, NULL end |
| BitmapUp / i_BitmapUp | `$C142` / `$C1AB` | draw compacted bitmap: `r0` data, `r1L` x card, `r1H` y, `r2L` width bytes, `r2H` height |
| BitmapClip, BitOtherClip | `$C2AA`, `$C2C5` | clipped / streamed bitmap |

Inline (`i_`) variants take their parameters from the bytes following the
`jsr`; unusable from C directly, the library uses the register versions.

**Compacted bitmap format** (icons, BitmapUp): sequence of records, count
byte first: `0-127` = repeat next byte n times; `128-220` = n-128 literal
bytes follow; `221-255` = "BIGCOUNT" pattern repeat: n-220 bytes of a
pattern follow, then a count byte, repeated. File icons are 3 bytes x 21
lines = 63 bytes: header byte `$BF` (128+63) then 63 literal bytes (the
same layout as a C64 sprite without the last byte).

Colour: GEOS 64 is hires monochrome with a colour matrix at `$8C00`
(`screencolors` `$851E` = default fore/background). MP3/GDOS/Wheels add
colour routines (`ColorRectangle`/`i_ColorRectangle` in GEOS 128 2.0 /
Wheels, `ColorCard`, MP3 colour schemes).

---

## 10. Text, fonts, keyboard

- `PutString` (`$C148`): `r0` = string, `r11` = x, `r1H` = y (baseline).
  Control codes inside strings: BACKSPACE 8, TAB 9, LF 10, HOME 11,
  UPLINE 12, CR 13, ULINEON/OFF 14/15, REV_ON/OFF 18/19, GOTOX 20 (+word),
  GOTOY 21 (+byte), GOTOXY 22 (+word, byte), NEWCARDSET 23, BOLDON 24,
  ITALICON 25, OUTLINEON 26, PLAINTEXT 27. ESC_GRAPHICS 16 (+graphics
  string) and ESC_RULER 17 are geoWrite-only.
- `PutChar` (`$C145`), `PutDecimal` (`$C184`, `a` = format
  `SET_LEFTJUST $80`/`SET_SURPRESS $40`, `r0` value), `GetCharWidth`
  (`$C1C9`), `SmallPutChar`.
- Text clipping: `windowTop/Bottom`, `leftMargin/rightMargin`; leaving
  them calls `StringFaultVec`.
- Fonts: `UseSystemFont` (`$C14B`, BSW 9 point), `LoadCharSet` (`$C1CC`,
  `r0` = font data), font files are VLIR, one record per point size.
  `currentMode` (`$2E`) bits: SET_UNDERLINE $80, SET_BOLD $40,
  SET_REVERSE $20, SET_ITALIC $10, SET_OUTLINE $08, SET_SUPERSCRIPT $04,
  SET_SUBSCRIPT $02.
- Character set is ASCII (not PETSCII): strings in C sources can stay
  plain ASCII. **Oscar64: do not include `petscii.h`** and do not pass
  `-psci`; check `#pragma charmap` is identity.
- Keyboard: `keyVector` is called per key press with the key in
  `keyData`; codes are ASCII plus KEY_F1..F8 (1-6, 14, 15), KEY_UP 16,
  KEY_DOWN 17, KEY_HOME 18, KEY_CLEAR 19, KEY_LARROW 20, KEY_UPARROW 21,
  KEY_STOP 22, KEY_RUN 23, KEY_LEFT = BACKSPACE 8, KEY_RIGHT 30,
  KEY_INSERT 28, KEY_DELETE 29 (C128 adds HELP 25, ALT 26, ESC 27, TAB,
  LF, ENTER). Commodore-key + letter = shortcut (`SHORTCUT` $80 | key) for
  menu items whose text contains it.
- What the C64 keys really give in GEOS 2.0 (its decode tables, verified
  against the GEOS 2.0 boot disk and the mist64 reassembly, GeoUltra
  2026-12-09): the up-arrow key gives `^` ($5E), **not** KEY_UPARROW 21;
  the pound key gives KEY_BPS (24); CTRL + a letter gives $01-$1A (so
  CTRL+A = KEY_F1, CTRL+M = CR, CTRL+V = KEY_STOP); C= sets bit 7, after
  which nine codes are replaced: C= + `:` `;` `↑` `-` `/` `*` `@` give
  `{ } | _ \ ~ `` ` ``, and C= + SHIFT + `:` `;` (`[` `]`) give `{ }`. C=
  uses the unshifted table unless SHIFT is held. German GEOS (DIN):
  QWERTZ (Y/Z swapped), `:`→ö `;`→ä `@`→ü `+`→ß as codes `|{}~`, and
  C= + SHIFT + `,` `.` `-` give `< > ^`; `nationality` ($C010) = 1.
  German GEOS 64 2.0 (Markt & Technik, read from its running kernal in
  VICE, GeoUltra 2026-12-09; tables at $FC2B, English 2.0's at $FC26),
  what each key gives where it differs from English 2.0 — unshifted: Z y,
  Y z, `+` `~`(ß), `-` `'`, `:` `|`(ö), `@` `}`(ü), pound none, `*` `+`,
  `;` `{`(ä), `=` `#`, up arrow none, `/` `-`; shifted: 3 `@`(§), Z Y,
  7 `/`, Y Z, 0 `=`, `+` `?`, `-` `` ` ``, `.` `:`, `:` `\`(Ö), `@` `]`(Ü),
  `,` `;`, pound `^`, `;` `[`(Ä), `=` `'`, up arrow none, `/` `_`. Its C=
  replacement list has three entries ($BB, $BA, $E0 → `<` `>` `^`).
- Menu shortcut labels in Berkeley's programs: `CBM_LOGO` ($80, a
  character of the BSW system font: 97 characters 32-128, the C= sign 11
  pixels wide), then `BOLDON`, the capital letter, `PLAINTEXT`
  (geoWrite 2.1: `"cut", GOTOX, $52, 0, CBM_LOGO, BOLDON, "X", PLAINTEXT`).
  A replacement system font without character 128 loses the C= sign.
- German fonts (ISO 646-DE / DIN 66003) put national characters in ASCII
  slots: `@`=§ `[`=Ä `\`=Ö `]`=Ü `{`=ä `|`=ö `}`=ü `~`=ß.
- `GetString` (`$C1BA`): (GEOS 2.0 ends the buffer with a 0 only at RETURN: after a click on an icon, letters taken back are still there; GeoUltra always ends it.) `r0` buffer, `r1L` flags, `r2L` max length,
  `r11`/`r1H` position, `keyVector` = completion routine; runs
  asynchronously from MainLoop.

---

## 11. Mouse and input drivers

- `mouseXPos` (`$3A`, word), `mouseYPos` (`$3C`), `mouseData` (`$8505`,
  bit 7 = button up), `pressFlag` (`$39`: KEYPRESS_BIT 7, INPUT_BIT 6,
  MOUSE_BIT 5).
- `mouseOn` (`$30`): MOUSEON_BIT 7, MENUON_BIT 6, ICONSON_BIT 5.
- `StartMouseMode` (`$C14E`), `ClearMouseMode` (`$C19C`), `MouseOff`/
  `MouseUp` (`$C18D`/`$C18A`), `IsMseInRegion` (`$C2B3`), mouse limits
  `mouseTop/Bottom/Left/Right` (`$84B8`...).
- Input drivers are separate files (type INPUT_DEVICE 10 / INPUT_128 15)
  loaded at `$FE80` (64) / `$FD00` (128): joystick, 1351, SmartMouse,
  NEOS, KoalaPad, lightpen. Entry points: InitMouse, SlowMouse,
  UpdateMouse (called from the IRQ). The driver adds movement to
  `mouseXPos/YPos`: test tools can therefore position the pointer by
  writing these variables directly, and press the button through the
  joystick fire line with the joystick driver.

---

## 12. File system

### Disk calls and the current drive

`SetDevice(dev)` (`$C2B0`) selects drive 8-11 (sets `curDevice`,
`curDrive`, `curType`), `OpenDisk` (`$C2A1`) reads the BAM/dir header and
disk name, `NewDisk` (`$C1E1`) re-initialises the drive after a disk
change. Always use the drive driver routines (`GetDirHead`, `PutDirHead`,
`Get1stDirEntry`, `GetNxtDirEntry`): never assume the directory is at
18/1 (1581: 40/3, native: partition-specific).

High level:

| Routine | Address | In | Out |
|---|---|---|---|
| FindFile | `$C20B` | `r6` name | `x` error, `dirEntryBuf` |
| GetFile | `$C208` | `r6` name, `r0L` options, `r7` load address | runs apps/DAs, loads data files |
| SaveFile | `$C1ED` | `x`=0 / `r10L` dir page, `r9` header | `x` error |
| DeleteFile | `$C238` | `r0` name | `x` error |
| RenameFile | `$C259` | `r6` old, `r0` new | `x` error |
| GetFHdrInfo | `$C229` | `r9` dir entry | `fileHeader` loaded |
| FindFTypes | `$C23B` | `r6` buffer, `r7L` type, `r7H` max, `r10` class | names |
| ReadFile / WriteFile | `$C1FF` / `$C1F9` | track/sector chain | `x` error |
| GetBlock / PutBlock | `$C1E4` / `$C1E7` | `r1` track/sector, `r4` buffer | `x` error |
| CalcBlksFree | `$C1DB` | `r5` dir header | `r4` free blocks |

Error codes (`x` after the call, 0 = OK): NO_BLOCKS 1, INV_TRACK 2,
INSUFF_SPACE 3, FULL_DIRECTORY 4, FILE_NOT_FOUND 5, BAD_BAM 6,
UNOPENED_VLIR 7, INV_RECORD 8, OUT_OF_RECORDS 9, STRUCT_MISMAT 10,
BFR_OVERFLOW 11, CANCEL_ERR 12, DEV_NOT_FOUND 13, INCOMPATIBLE 14 (128);
drive errors $20-$2E (HDR_NOT_THERE, NO_SYNC, DBLK_NOT_THERE,
DAT_CHKSUM_ERR, WR_VER_ERR, WR_PR_ON, HDR_CHKSUM_ERR, DSK_ID_MISMAT,
BYTE_DEC_ERR), DOS_MISMATCH $73.

### Directory entry (30 bytes; `dirEntryBuf`, `OFF_*`)

| Offset | Content |
|---|---|
| 0 | CBM file type (bit 7 closed, bit 6 locked): DEL 0, SEQ 1, PRG 2, USR 3 |
| 1-2 | first data block T/S (VLIR: index block) |
| 3-18 | file name, padded with `$A0` |
| 19-20 | GEOS file header block T/S (`OFF_GHDR_PTR`) |
| 21 | structure: SEQUENTIAL 0, VLIR 1 (`OFF_GSTRUC_TYPE`) |
| 22 | GEOS file type (`OFF_GFILE_TYPE`): NOT_GEOS 0, BASIC 1, ASSEMBLY 2, DATA 3, SYSTEM 4, DESK_ACC 5, APPLICATION 6, APPL_DATA 7, FONT 8, PRINTER 9, INPUT_DEVICE 10, DISK_DEVICE 11, SYSTEM_BOOT 12, TEMPORARY 13, AUTO_EXEC 14, INPUT_128 15 |
| 23-27 | date: year, month, day, hour, minute |
| 28-29 | size in blocks |

On disk each entry is preceded by the 2 link bytes of its 32-byte slot.

### File header block (`fileHeader` `$8100`, `O_*` offsets)

| Offset | Constant | Content |
|---|---|---|
| `$00` | | `$00 $FF` (single-block chain) |
| `$02` | O_GHIC_WIDTH | 3 |
| `$03` | O_GHIC_HEIGHT | 21 |
| `$04` | O_GHIC_PIC | `$BF` + 63 bytes icon |
| `$44` | O_GHCMDR_TYPE | CBM type (e.g. `$83` USR closed) |
| `$45` | O_GHGEOS_TYPE | GEOS type |
| `$46` | O_GHSTR_TYPE | SEQUENTIAL / VLIR |
| `$47` | O_GHST_ADDR | load address |
| `$49` | O_GHEND_ADDR | end address (DA): the byte *after* the last one (`LdDeskAcc` saves end - start bytes), else start-1 |
| `$4B` | O_GHST_VEC | init routine (executables) |
| `$4D` | O_GHFNAME | permanent name / class: 12 chars padded with spaces + "V1.0" + 3 NULs |
| `$60` | O_128_FLAGS | GEOS 128 40/80 flags |
| `$61` | O_GH_AUTHOR | author, 20 bytes, null-terminated (applications) |
| `$75` | O_GHP_FNAME | parent application permanent name (data files) |
| `$89` | O_GHAPDAT | **23 bytes for application use** |
| `$A0` | O_GHINFO_TXT | info text (shown by deskTop Info), null-terminated, to `$FF` |

Applications can keep settings in their own header: `GetFHdrInfo` (or
`LoadFileHeader`-style helper: FindFile + GetBlock of `OFF_GHDR_PTR`),
change `O_GHAPDAT`.., write it back with `PutBlock`. GeoUMount does this
(`fileHeader.author[40..45]` = header `$89`-`$8E`).

### VLIR files

Index block = first block (dir entry T/S): 127 record pointers (T/S pairs)
after the link bytes; `00 FF` = empty record, `00 00` = end of records.
API: `OpenRecordFile` (`$C274`), `CloseRecordFile` (`$C277`),
`NextRecord`, `PreviousRecord`, `PointRecord` (`$C280`, `a` = record),
`ReadRecord` (`$C28C`, `r7` buffer, `r2` max size), `WriteRecord`
(`$C28F`), `AppendRecord`, `InsertRecord`, `DeleteRecord`,
`UpdateRecordFile`. Only one VLIR file open at a time. VLIR applications
load record 0 as the resident part and overlay modules with ReadRecord.

geoWrite documents: VLIR, records 0-60 = pages, 61-63 = header,
footer and reserved, 64-126 = pictures (photo scraps referenced by
ESC_GRAPHICS); page text uses ESC_RULER (17 + 26 bytes), NEWCARDSET (23 + font
id word + style byte), ESC_GRAPHICS (16 + 4 bytes: width, height, record),
CR 13, PAGE_BREAK 12.

A text scrap for geoWrite 2.1 (tried 2026-12-30): begin with one NEWCARDSET, and
never put two of them in a row. When geoWrite pastes from the file it steps 5
bytes over each (the 4 and the letter after it), lands on the second one's zero
byte and hangs. geoWrite looks for a text scrap only at its start and after a
desk accessory; one saved while it runs is not seen.

### CVT (Convert) file format

The interchange format for GEOS files on non-GEOS media (`c1541
-geoswrite`/`-geosread`, Convert 2.5, GEOS archives). Blocks of 254 bytes
(sector payload without link bytes):

1. **Signature block**: the 30-byte directory entry (as above; T/S fields
   meaningless), then the ASCII signature, zero padded to 254 bytes:
   `"SEQ formatted GEOS file V1.0"` for sequential files and
   `"PRG formatted GEOS file V1.0"` for VLIR files (as VICE c1541
   `-geosread` writes them; verified 2026-10-24).
   Reading: accept both before either structure, and without " V1.0". Of 88
   real CVT files (2026-12-29) all 10 sequential ones say "PRG", and 18 VLIR ones
   have zeros for " V1.0"; the entry's structure byte decides.
2. **File header block**: 254 bytes (header from offset 2).
3. Sequential file: the data, sector by sector.
   VLIR file: a 254-byte **record table** replacing the index block: per
   record 2 bytes = number of blocks and the index of the last used byte
   in the record's last block (as in a sector link: data bytes = index - 1);
   `00 FF` = empty record, `00 00` = no more records. Then every record's
   data in order, each padded to whole 254-byte blocks, **except the last
   block of the file**, which is not padded.

Verified 2026-10-24 on `gEOutOOLS dOCuk.cvt` (geoWrite VLIR, 20 records:
137 blocks, file length = 3*254 + 136*254 + 63-1). Sequential files: the
data follows the header block directly, last block unpadded.

Format as implemented by Convert 2.5 and VICE c1541; verify any writer by
round-tripping through `c1541 -geoswrite` and `-geosread`.

---

### 1581 partitions and sub-directories (verified with the real 1581 DOS)

Checked 2026-11-04 in GeoUltra with VICE's true 1581 emulation (the
drive's own ROM): a BASIC program on a blank D81. Matches Peter Schepers'
D81.TXT where it says something; the commands and nesting are from the
test.
- Commands (channel 15): create `"/0:name,"+CHR$(track)+CHR$(sector)+
  CHR$(blocks lo)+CHR$(blocks hi)+",C"`; select `"/0:name"` (status
  `02,SELECTED PARTITION,first,last`); back to the root `"/"`
  (`02,...,1,80`); a selected partition becomes a sub-directory with
  `"N0:name,id"`.
- Parent entry: type `$85` (CBM), start track/sector, size in blocks at
  `$1E/$1F`; the parent's BAM has the partition's blocks allocated.
- A usable sub-directory starts at sector 0, is a multiple of 40 blocks,
  at least 120, and does not include track 40.
- Inside (first track t): header `t/0` (link `t/3`, `$02` = "D", name
  `$04`, ID `$16/$17`, "3D" `$19/$1A`), BAM `t/1` (link `t/2`) and `t/2`
  (link `00/FF`), same layout as 40/1-40/2 and covering all 80 tracks:
  tracks outside the partition 0 free; directory from `t/3`.
- No lower/upper track bytes and no parent pointer on disk: the DOS keeps
  the selection in its own RAM; a host must find the parent by walking
  from the root.
- Nesting works: a partition created inside a selected sub-directory lies
  in that sub-directory's tracks and is allocated in its BAM.

## 13. REU and RAM routines

`ramExpSize` (`$88C3`, `sysRAMFlg` `$88C4`): number of 64 KB banks. `StashRAM` (`$C2C8`),
`FetchRAM` (`$C2CB`), `SwapRAM` (`$C2CE`), `VerifyRAM` (`$C2D1`),
`DoRAMOp` (`$C2D4`): `r0` C64 address, `r1` REU address, `r2` length,
`r3L` bank, `y` command. Bank 0 is reserved for the kernal (RAM reboot,
MoveData via REU); RAM drives occupy further banks (MP3/GDOS keep a bank
allocation table: allocate with their routines, never assume free banks).
MegaPatch3/GDOS64 can redirect these routines to GeoRAM, SuperRAM,
RAMLink or C=REU: on those systems "REU" calls are driver calls.

`MoveData` (`$C17E`, `r0` source, `r1` dest, `r2` length) may use the REU
(DMA) when the user enabled that in Configure. `FillRam` (`$C17B`),
`ClearRam` (`$C178`), `CopyString` (`$C265`), `CopyFString` (`$C268`),
`CmpString`/`CmpFString` (`$C26B`/`$C26E`).

---

## 14. GEOS 128 and 80 columns

- Same jump table plus 128-only routines: `SetNewMode` (`$C2DD`, apply
  `graphMode`), `TempHideMouse`, `SetMsePic`, `HideOnlyMouse`,
  `NormalizeX`, `MoveBData`/`SwapBData`/`VerifyBData`/`DoBOp` (bank 0/1
  copies), `AccessCache`, `ColorRectangle`, `ColorCard`...
- 40/80 switching: menu item toggles bit 7 of `graphMode`, calls
  `SetNewMode`, redraws. All coordinates written with
  `DOUBLE_W`/`DOUBLE_B` work in both modes unchanged.
- Fonts are wider in 80 columns (BSW 128): size menus and text areas with
  `graphMode`.
- Apps that call C64 Kernal/BASIC ROM routines are not 128-compatible.
- C128 GEOS 1.3 1571 driver bug: call `EnterTurbo` before `PutDirHead`
  (fixed in 2.0).

---

## 15. Wheels, MegaPatch3 and GDOS64 differences that matter to applications

- **Wheels**: version `$44`; extra jump table (HG2G ch. 21: partitions,
  `OpenPartition`, `GetPartInfo`, directory paths, `Wheels`-specific RAM
  allocation); the screensaver runs from MainLoop; `EnterDeskTop` loads
  Dashboard/Toolbox.
- **MegaPatch3** (`MP` at `$C014`): native-mode and CMD drivers (Kernal IEC
  calls inside disk routines), TaskManager (hot-key task switch: saves
  the whole application memory to RAM), print spooler, REU bank manager,
  colour schemes, MoveData/RAM ops via GeoRAM/SuperRAM/SCPU.
- **GDOS64**: MP3-derived, C64 only; bootName "GDOS64-V3"; GeoDesk64 as
  desktop; adds SD2IEC/IEC-bus and WiC64 support.
- All three keep the GEOS 2.0 jump table and variable layout: a program
  written against GEOS 2.0 and the rules in this document runs on them.
  The practical differences for applications are zero-page and Kernal
  usage inside disk calls (section 3) and that drivers may stay in turbo
  mode between calls (do not touch the serial bus behind GEOS's back; use
  `InitForIO`/`DoneWithIO` (`$C25C`/`$C25F`) around own I/O).

---

## 16. Doing hardware I/O from an application

GEOS runs with I/O banked out. To access VIC/SID/CIA/cartridge registers
(e.g. the Ultimate Command Interface at `$DF1C`-`$DF1F`):

```asm
php / sei            ; save I flag, block interrupts
lda $01 / save       ; save memory configuration
and #$F8 / ora #$05  ; RAM + I/O ($35)
sta $01
...                  ; access I/O
lda saved / sta $01  ; restore
plp
```

(Cenbe, lyonlabs.org GEOS programming tips.) Alternatively `InitForIO`
(`$C25C`) / `DoneWithIO` (`$C25F`): bank in I/O and the Kernal, disable
sprites/IRQs as for disk I/O, slower but driver-safe. Never call GEOS
routines between the two: they expect their own memory configuration.

**A printer driver's version** (permanent name, "Name        V2.0"):
geoWrite 2.0 and 2.1 look at the digits at `$815A`/`$815C` after loading the
driver's header. From 2.0 on, draft and NLQ go through `StartASCII`,
`SetNLQ` and `PrintASCII`; below it geoWrite sends the text to device 4 itself
with the ROM's `LISTEN`/`CIOUT` (secondary address 7, letter case swapped as
for a Commodore printer). A new driver with these entries needs V2.0 or
later. And geoWrite 2.1's NLQ leaves out the spaces, also on GEOS 2.0 with
the "ASCII Only" driver (GeoUltra, 2026-12-30).

**Printer drivers and the C64 ROM's serial routines** (found with
GeoUltra's own Epson driver, 2026-11-16): a driver talks to device 4 with
`LISTEN`/`SECOND`/`CIOUT`/`UNLSN` ($FFB1/$FF93/$FFA8/$FFAE) between
`InitForIO` and `DoneWithIO`. The ROM's `LISTEN` first calls `$F0A4`,
which loops until the RS-232 flags at `$02A1` (`ENABL`) are 0; under GEOS
that byte holds whatever was there, so a driver must clear it (and put it
back) or hang. The ROM also uses `$90` (ST), `$94`, `$95`, `$A3`-`$A5`,
which lie in the application's zero page: save and restore them when the
driver may run inside another program (a spooler). `ST` bit 7 after
`SECOND` = device not present (return `DEV_NOT_FOUND`, 13, carry set from
StartPrint/StartASCII). State between calls belongs in the work buffer
`r1` (HG2G: kept intact by the application), at its start: StopPrint's
`r1` may be only 640 bytes after ASCII printing. `PrintBuffer`'s `r2`
points at 80 colour bytes (40-column format, one per card) or is 0.
Clear `$94` (C3PO, bit 7 = a byte buffered for the bus) and `$A3` before
`LISTEN`: the application's own value there makes the ROM send a "buffered"
byte first, and with no device its error path returns to a wrong address.
After a failed `LISTEN` (ST bit 7) call `UNLSN`, then `DoneWithIO`, and
never `UNLSN` again: after `DoneWithIO` the ROM is no longer mapped, so
`$FFAE` is RAM. The ROM's serial routines execute `CLI`; an interrupt
source that was pending when `InitForIO` masked it then calls the IRQ
routine `InitForIO` installed: if that routine does not acknowledge
(read `$DC0D`, write `$D019`), it is called again for ever (GeoUltra's
does since 2026-11-16).

---

## 17. Gotchas checklist

- **GEOS 128 entries called on a C64:** `TempHideMouse` ... `MoveBData`
  (`$C2D7`-`$C2E3`) are only for GEOS 128, but geoDex 2.1 and Calendar 1.2
  call `$C2D7` without a check. GEOS 64 2.0 happens to have a row of 3-byte
  `jsr`s there and returns; a kernal of one's own needs an `rts` at each
  (GeoUltra, 2026-12-25). In programs: test `version` and `c128Flag` first.
- **The C64 KERNAL under a GEOS that does not start from BASIC:** programs
  that switch the ROM in and call `OPEN`, `CHKIN`, `CHROUT` or `LISTEN`
  (GeoDOS 64, geoWrite 2.2 DE) count on what BASIC's start left: vectors
  `$0314`-`$0333`, ENABL `$02A1` = 0, no open file (`$98` = 0), nothing
  waiting for the bus (`$94`), input 0, output 3 (`$99`, `$9A`). GEOS 2.0's
  deskTop leaves these alone; a program that uses `$90`-`$AF` itself must not
  expect the KERNAL to work afterwards (GeoUltra, 2026-12-25).
- **X over FillRam and ClearRam** stays the caller's ("Destroys: a, y, r0,
  r1"), and programs count with it (LogiTron).
- **Undocumented carry:** GEOS 2.0's `PosSprite` and so `GetString` return
  with the carry clear, and BSW's BlackJack (DeskPack Plus) relies on it:
  `jsr GetString / bcs again`, so a kernal that returns it set loops for ever
  (GeoUltra #9, 2026-12-25). HG2G documents no carry there. Most routines'
  carry is only a leftover that depends on the input; do not rely on it in
  programs, and suspect it when an old program loops after a kernal call.
- Return to MainLoop with `rts`; never busy-wait for input.
- Install at least one icon (`DoIcons`) even if unused.
- Menu action routines must call `GotoFirstMenu`/`ReDoMenu`/
  `DoPreviousMenu`.
- Don't write `curDrive`/`curDevice`: `SetDevice`.
- Don't hard-code directory track/sector; use the driver routines.
- AUTO_EXEC at boot: no `$5000`-`$5FFF`, joystick only, back up
  `dlgBoxRamBuf` around dialogs, end with `EnterDeskTop`. `curPattern`
  is not valid (call `SetPattern` first) and the background buffer holds
  uninitialised memory: with `ST_WR_BACK` set, lines and rectangles merge
  their partial edge bytes through the background buffer
  (`LineCommon: and (r6),y`) and show garbage in the edge cards. Draw to
  the foreground only, or clear the screen with card-aligned rectangles
  first. (Found 2026-10-24 with the geos-oscar64 hello test.)
- Desk accessories: header end address bounds memory; restore curDrive;
  no top 16 lines; `RstrAppl` to exit.
- `dispBufferOn` must never be 0 in bits 6-7.
- Strings are ASCII, not PETSCII.
- Zero page: r0-r15 are clobbered by almost every GEOS call (see the
  "Destroys" lines in the API reference); C code must not keep values in
  them across calls. Compiler runtimes must stay out of `$02`-`$48` and
  protect GEOS's `$8B`-`$90`/`$BA` (section 3).
- GEOS 128: OR x/width with `DOUBLE_W`/`DOUBLE_B`; set `O_128_FLAGS`.
- The background buffer `$6000`-`$7F3F` is only free memory if the app
  never draws to it and never relies on recovery from it.
- `DrawLine` for a horizontal line from right to left (r3 > r4): GEOS
  2.0 draws it (geoWrite 2.0's filename box relies on it), while
  `HorizontalLine` itself needs r3 <= r4. A kernal that hands the pair
  straight to its HorizontalLine draws garbage across the bitmap.
- Desk accessory end address: `LdDeskAcc` saves (and `RstrAppl` puts
  back) only start..end address from the file header, but `ReadFile`
  loads every byte the file's blocks hold. If the last block holds more
  than the header says, the application's code beyond the end address is
  overwritten and it crashes after the DA returns. VICE 3.10's
  `c1541 -geoswrite` from a CVT whose last block is short wrote that block
  full (`$FF`-padded) plus an empty block (found in GeoUltra, 2026-10-29):
  pad a DA binary to whole 254-byte blocks before packing, so the end
  address covers what is loaded. The end address itself is the first byte
  after the DA: with the last byte's address, one byte of the application
  stays 0 (GeoUltra #143, 2026-12-26).
- VICE 3.10's `c1541` with several `-geoswrite` in one call: a sequential
  GEOS file (desk accessory, scrap) after a VLIR file gets only its first
  block (link 0/255), without an error. One `c1541` call a file (found in
  GeoUltra, 2026-12-23).

---

- **C128: `ColorRectangle` (`$C2FB`) also destroys r5** (it calls `ColorCard`,
  which does); HG2G2022 lists only a, x, y, r11L (reported as HG2G2022 issue
  2, 2026-12-25). Save r5 when it holds a DBGETSTRING/DBGETFILES buffer.

## 17c. geoPaint and geoWrite picture files written by tools

Measured 2026-11-20 (GeoUltra, VICE with genuine GEOS 2.0, geoPaint 2.0,
geoWrite 2.1). Files a PC tool writes must follow what the programs write
themselves, or the programs crash:
- **geoPaint strip records end with a 0 byte** (a literal run of length 0).
  geoPaint's unpacker stops there, not at 1448 bytes: without it it reads
  on and overwrote its own table of program modules ($5F58), giving "Disk
  error encountered" (a module read from block $BF/$BF) or a hang.
- geoPaint's own files cross the boundaries between a strip's parts (each
  card row 640 bytes, the 8 gap bytes, 160 colour bytes) only with byte
  runs, never with runs of 8-byte cards: pack each part on its own.
- geoPaint colour bytes: ink in the high nybble, paper in the low ($FB in
  a real file: light grey ink on dark grey paper). geoPaint without colour
  shows only set pixels: an import must make solid shapes set pixels, not
  paper in a card colour.
- **geoWrite 2.x picture records (64-126)**: width in cards, height (word),
  the compacted bitmap, then the **compacted colours, one byte per 8x8 card**
  (cards wide x height/8 rounded up), e.g. `06 BF`. Without the colours
  geoWrite reads on into whatever follows.
- **geoWrite pictures at most 144 lines high** (geoWrite's own limit for
  pasting a photo scrap): taller ones up to 168 lines still show on screen,
  but printing garbles the text after them and lets later lines run past
  the page (measured with GeoUltra's brochure, 2026-11-25); a 176-line
  picture crashes genuine GEOS 2.0 ("System error near $A73C") when
  scrolled back to. Scale taller pictures down.
- geoWrite 2.1 does not show picture colours on screen; pixels only.

## 17b. GEOS 2.0 (C64) layout facts applications depend on

(Measured in GeoUltra, 2026-10-29, on a running GEOS 2.0 in VICE.)

- Kernal code under I/O (`$D000`-`$DFFF`): only these jump table entries
  lead there: GetRealSize, i_FillRam, SaveFile, SetGDirEntry,
  BldGDirEntry, FollowChain, GetFile, FindFile, LdFile, LdDeskAcc,
  LdApplic, FreeFile, GetFHdrInfo, DeleteFile, FindFTypes, RstrAppl,
  FastDelFile, RenameFile, Open/Close/Next/Previous/Point/Delete/Insert/
  Append/Read/Write/UpdateRecordFile, SetDevice, ReadByte. Everything
  else (text, arithmetic, strings, memory fills, graphics) works with I/O
  banked in, and applications rely on it (GeoBasic calls ClearRam with
  `$01 = $35`). Data under I/O: the BSW font (`$D210`) and the fill
  patterns (`$D010`, `curPattern` after boot).
- System icon pictures sit outside I/O (`$BF58`, `$BFAC`, `$F914`-`$FA03`);
  the kernal starts at `$BF40`.
- x coordinates: GEOS 64 has no NormalizeX; the drawing routines take the
  low 3 bits for the mask, `r3L & $F8` for the card and count any high
  byte other than 0 as one page; the card count is the low byte of the
  card difference, computed as GEOS 2.0's HorizontalLine does: (x2 & $FFF8)
  - (x1 & $FFF8), ONE 16-bit shift right, then two shifts of the low byte
  only. For real x (< 320) that equals a full shift; for a wild x2 it caps
  the count (at most 63 cards). The German geoSpell 1.1 draws its start
  screen with RECTANGLETO x = $3F01 (319 with its bytes swapped): GEOS 2.0
  fills 33 cards (256 pixels) per line and stays on the screen; three full
  16-bit shifts give 223 cards and overwrite the kernal past `$BF40`
  (GeoUltra #51, 2026-12-12). Applications built for both GEOS 64 and 128 pass
  `DOUBLE_W` (`$8000`)/`ADD1_W` (`$2000`) on GEOS 64 too (geoProgPatch's
  dialog box), which then wraps oddly on screen but stays inside it.
  Exception: VerticalLine adds the whole x word to the line address, so
  with `$81xx` it writes off-screen (application memory and, through the
  back buffer, GEOS's own kernal at `$E1xx`); nothing shows on screen.

- Applications that patch the kernal by searching its code: geoBASIC 1.0
  follows BitmapUp's jump-table entry (`$C142`), finds the first `jsr` whose
  next instruction is `inc r1H` (`$E6 $05`), follows that `jsr` and finds
  `sta (r5),y` (`$91 $0C`) followed by `sta (r6),y`; it makes the second
  store `sta (r5),y` and switches the first between `sta`/`bit`/`ora`
  (`$91`/`$24`/`$11`) to OR bitmaps onto the screen (its program data
  lives in the background buffer). The scans have no limit: without those
  bytes it loops for ever with the interrupt off. On quitting it restores
  only the opcode. A replacement kernal needs that layout in BitmapUp's
  line routine (GeoUltra #50, 2026-12-12).
  On a C128 (`$C013` bit 7) it sets `$D506` to `$xB` (16 KB common RAM at
  the top: RAM block 0 from `$C000` up), takes the two bytes after the first
  at the entry's target as BitmapUp's address in block 0, and searches and
  changes that. GetNextChar (`$C2A7`), on both machines: the word at target
  + 5 is a routine, the word at + 3 in that the key queue's first variable;
  GEOS 2.0's queue is `$87D7` (next to read), `$87D8` (next free), `$87D9`,
  `$87DA`-`$87E9` (16 keys). It clears the two indexes and 16 bytes from
  `$87DA`, and polls `$87D8` and the key before it for STOP (`$16`).
- Applications that put a `FindFTypes` of their own in the jump table
  (`$C23C`) around DoDlgBox, to choose the files in a DBGETFILES box:
  geoBASIC (two classes in one list), P/S-Editor (also the opcode at
  `$C23B`), Silben, Checksummer. The kernal's file box must call the entry.
  Others replaced for a while: PutChar (Silben), InvertRectangle (GeoText
  IIa), RstrAppl (Album Timer), RstrFrmDialogue (geoBASIC), GetNextChar
  (key layout tools), EnterDeskTop (GeoTerm, boot makers). So the entries
  must stay `jmp`: a `jsr` returns into the next entry. geoDex and geoMerge
  change DoDlgBox's code only on GEOS 1.2 (`$C00F` = `$12`); geoPublish
  looks at SmallPutChar's code only on a C64 (GeoUltra #146, #147; found by
  a search of 21,930 program parts, 2026-12-27).

## 17a. Serial numbers and copy protection

(Learned in GeoUltra, 2026-10-29; sources: pagetable.com 149 "Copy
Protection Traps in GEOS for C64", 240 "Inside geoWrite 5: Copy
Protection", and the user's disks.)

- At its first boot GEOS picks a random non-zero 16-bit serial and stores it
  in its kernal (also on the backup boot disk). `GetSerialNumber` ($C196)
  returns it in r0. On the user's GEOS 2.0 D64 and D81 it sits in the file
  `GEOBOOT` (permanent name `GeoBoot     V1.0`), file block 82, offset 183.
  On GEOS 128 2.0 (the user's English and German disks) it is in
  `GEOBOOT128` (`GeoBoot_128 V1.0`), file block 84, offset 231 (blocks from
  0, offsets in the 256-byte sector). The protected originals (German
  GEOS 128 1.4, 2.0, 2.01 and GeoRAM, looked at 2026-12-25) have no such
  file, only the loader `GEOS BOOT`. How the protection of the C64's boot
  disks works, and why copies as D64 do not boot (the gaps' `55 55 55 67`
  signature needs a G64): pagetable.com 149, 191, 192, 194; these articles
  say nothing on GEOS 128.
- Applications key themselves on first run: geoWrite 2.1 checks the
  original disk with drive code (gap signature `55 55 55 67` over 16
  sectors), then stores the serial XOR `$DE` in its record 1 (encrypted
  with XOR `$DE`) and a copy rotated left one bit in the disk header at
  offset `$BE`. Later runs compare it (via `CallRoutine`) and on mismatch
  show "Please reboot your system using the same GEOS disk" and exit.
  Unkeyed copies (stored serial 0) install again.
- geoWrite's install (github.com/mist64/geowrite, `checkSerialOrInstall`,
  C64 version; read and tried 2026-12-25) goes to a track and sector fixed
  when it was built, not to where its file is. On an image of the original
  disk it changes its own block and the disk header at `$BE`; copied to
  another disk, German geoWrite 2.1 refused and wrote nothing. geoWrite 128
  2.1 keeps its number the same way, in record 1 XOR `$DE`.
- GEOS 128's kernal has the same two traps in mist64/geos (`bsw128`); the
  copy of the serial's high byte is made in another routine there
  (`load2.s`, not UseSystemFont).
- Sabotage on mismatch: the deskTop compares the high byte and increments
  the `LdDeskAcc` vector ($C218); other applications break the system in
  other ways.
- `InitGEOEnv` must run with interrupts off (or set `intTopVector` before
  clearing anything): geoWrite 2.0 calls it with IRQs enabled, and a
  raster IRQ between clearing and setting the vector jumps to $0000
  (a GeoUltra bug, 2026-10-29, first mistaken for copy-protection sabotage).
- GEOS's own kernal guards `GetSerialNumber`: a patched vector corrupts the
  `GraphicsString` vector, a patched routine makes FindFTypes increment
  `LdDeskAcc`. A replacement kernal has none of this.
- Drive-code checks cannot work on RAM/REU drives or disk images served by
  other means: unkeyed applications cannot install there.

## 18. Tools

- **VICE c1541**: `-geoswrite file.cvt` writes a CVT as a GEOS file into a
  D64/D71/D81 (converting the disk to GEOS format if needed);
  `-geosread name file.cvt` exports one.
  With a short last CVT block it writes a full `$FF`-padded block (see
  the desk accessory gotcha in section 17).
  `-geosread` of a VLIR file (VICE 3.10) writes only the directory entry,
  header and record table, no record data: the CVT is unusable (found
  with fonts in GeoUltra, 2026-10-29).
- **GEOSBuild** (Daniel England, https://github.com/M3wP/GEOSBuild,
  Lazarus/Pascal): builds GEOS files on images from header + binary
  (used by GeoUTools 1.x).
- **cc65** `grc65`: GEOS resource compiler (header, menus, icons from a
  `.grc` file).
- `~/.claude/tools/geos/geosextract.py`: geoWrite VLIR documents from
  D64/D71/D81 to text (for MP3/GDOS64 sources).
- `~/.claude/tools/geos/hg2gapi.py`: regenerates `GEOS_API_REFERENCE.md`
  from the HG2G text.
- **geoProgrammer 2.1** (Paul Murdaugh's 2022 release; geoAssembler,
  geoLinker, geoDebugger, with Jean Major's geoSourcer and Marc F.
  Brouillette's Disassembler): GEOS's own assembler suite. A program is
  three geoWrite files: source, header, linker file. Murdaugh also
  revised the Hitchhiker's Guide (860 pages; DiskName code p. 508).
- **geoModules** (Bo Zimmerman, https://www.zimmers.net/geos/geomods.html):
  22 assembler modules for GEOS applications (file box, file list,
  copying, CVT, sequential I/O, geoWrite 2.0 read/write with pictures,
  REU as a file, two windows, text boxes, RS-232 modem, X-Modem) over a
  common layer (APIcommon; a normal and an `i_` call per function).
  Assembled and source as .LNX. **No licence stated: read for behaviour
  only, do not copy** (ask the author for a licence first).
- **Wrong Is Write** (Joe Buckley; versions 6.2-8.1): converts geoWrite
  to PostScript/ASCII. Its output files are SEQ but keep a GEOS header
  link (directory entry bytes 19/20, the header's track/sector), so
  outside GEOS they start with a GEOS header block instead of `%!PS`;
  zeroing the two bytes makes them plain files (Bruce Thomas, column
  "Programming GEOS part III", November 2026; Bill Coleman's
  geoexport-v1.prg on zimmers.net exports geoWrite to text without it).

## 19. COMPUTE!'s Gazette: Bruce Thomas's GEOS column (2026)

The user's issues: `D:\Compute Gazette\YYYY-MM\` (WSL `/mnt/d/Compute Gazette/`;
text with `mutool draw -F txt`; the GEOS column is headed "THE GEOS
COLUMN"). Companion disks (e.g. `CGDISK-2026-11`) carry a GEOS D81.
- **2026-03, "Getting started with Ultimate GEOS"** (U2+L and C64
  Ultimate, firmware 3.12a): how Ultimate users run GEOS 2.0 today:
  folders geosd64/geosd81/RAMDisks0 on USB0; REU 4 MB (GEOS uses no
  more than 1581-size RAM drives), Dev A 1541 ID 8, saved to flash;
  boot disk from cbmfiles.com plus Gazette files (GazetteGEOS0326.zip on
  commodore.software): **1541U RTC** (auto-exec: GEOS clock from the
  Ultimate's RTC; also runnable from the deskTop), **M64DBL** (mouse
  driver: right button double-clicks), **GEOSCONF64** (a Configure that
  sees 4096K and offers RAM 1581, RAM reboot, DMA), MPS-803, Joystick-2;
  the REU saved as a .reu ("4MB-geoTemplate") and reloaded, then
  `LOAD"RBOOT",8,1` for a fast boot (auto-execs do not run then).
  MicroMys interface more reliable than mouSTer with GEOS on the U2+L.
- **2026-06, "GEOS Games: In Praise of Un-Productivity"**: Bruce has
  104 GEOS games on five sorted D81s on Commodore.Software (16 of them
  desk accessories, several in BASIC or geoBASIC; after a BASIC game
  reset the clock). Named: the Markt & Technik PD collection (4 disks,
  Dredge Driver by Volker Goehrke), geoPuzzle (Gazette Oct 1987, source
  in Nov 1987), geoBackgammon (Douglas Curtis, Gazette disk Oct 1990),
  Parachutes3 (geoBASIC sample), geoInvaders (Bill Coleman, 80-column
  colour, needs the 128's 64 KB VDC), geoMines/geoMille/ScoreUp (Dale
  D. Lutes; geoMines 40 and 80 columns), Sean Huxter's geoGlyph (2009,
  developer's diary) and geoComix source (http://www.huxter.org/c64/c64.htm),
  geoSenso (keeps the clock running), geoChopsticks (Bruce, geoBASIC,
  2026). Older reviews: GeoWorld #18, RUN #87, Commodore Network
  Australia Feb and Mar/Apr 1996, Gazette Mar 1994, Commodore World #2
  and #20 (all on archive.org).
- **2026-11, "Programming GEOS part III: geoProgrammer"**: see
  geoProgrammer 2.1, geoModules and Wrong Is Write in section 18; the
  companion disk has geoProgrammer sources with their binaries
  (BadHeaderGone, Beeper, geoElectric, Pause!, Demo-Appl., Dialogboxen;
  RPN, autodate, dirmaster, ClockCMD, RULER.64 as source).
- **2026-12, "Happy New Year! Die Hard With a Patch" (Y2K)**: unpatched
  GEOS programs keep "19" as static century digits. geoWrite replaces the
  upper-case keywords **TIME, PAGE and DATE in a header or footer** when
  printing (DATE with a four-digit year); geoPublish does the same for
  them as Special Text on a Master Page or in Page Graphics mode;
  geoMerge, geoLaser and geoPubLaser print those files too. The DeskPack
  (Plus) Calendar defaults to the 20th century ("to present" gives 19xx;
  Bruce's BASIC patch in Commodore World #10, Oct 1995). **Werner Weicht's
  Y2K patches** (1999-2000; German and US versions): geoWrite (64 and
  128 2.1), geoMerge, geoPublish, GEOSLQ (Perfect Print), both Calendars,
  geoLaser 2.1, geoPubLaser 1.0; zimmers.net geos/patches; installed with
  **PatchSystem V1.2 by Falk Rehwagen** (German; Bruce's English
  translation and docs on the disk); a patched program takes the patch's
  date. After patching geoLaser/geoPubLaser apply PS.Patch (disk) or
  PS.Patch (GC) again. Wheels with geoPublish 1.1 (Todd Elliott) prints
  only through PostPrint (Maurice Randall, 2004, Y2K-safe). Clock:
  Preference Manager, the 2.0 deskTop's clock (options > set clock),
  auto-execs AutoClock V1.6 (Rick Koch; 64 and 128 40/80), 1541U RTC
  (Ultimate), CMDTime (FD/HD/RAMLink), AutoSmartTime (SmartMouse,
  SmartTrack), MouseUp V3.0 (Greg King) + AutoCalendar V1.0 (Michael
  Landon); geoDOS sets all device clocks (geoDOS-with-en-docs.d81,
  LyonLabs). Companion disk 122026-Gazette.d81 (Commodore.Software): the
  patches unpacked, test documents (WrDatest, PubDatest), Y2K icons.
  Also in the issue: a TRS-80 CoCo GUI after GEOS ("TIGER OS", Sporadic
  Mongoose).
