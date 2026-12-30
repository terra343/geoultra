---
name: geoultra-rom-and-hardware
description: GeoUltra's known cartridge, ROM and Ultimate-hardware pitfalls - Megabyter banking, REU DMA, the kernal ROM window, UCI status and open files, $01 and interrupt state, 1 MHz and jiffy timing, firmware quirks, U64 vs VICE differences, C128 with U2+, SETTINGS.INI/MOUNTS.INI on the stick. Load before touching the boot ROM, drivers, file engine, timing code or any U64 test, and in every code sweep.
---

# ROM, cartridge and hardware: known patterns

## The REU trigger write clobbers $FF00
- Symptom: wild code in the desktop; a damaged toolbar; input driver misbehaves.
- Case: the boot ROM did `sta REU_TRIGGER` with A = $30 (RAM_ALL), so every image
  loaded after the input driver put $30 into $FF00 (driver at $FE80-). Found by a
  VICE store watch. Fix: `lda REU_TRIGGER / sta REU_TRIGGER`, as hibernate.s.
- Rule: a DMA trigger at $FF00 must write back the byte it read.
- Source: 7475801.

## DMA to a buffer under the I/O area
- Symptom: a text or buffer stays empty, no error; the sound or screen
  chips get odd values.
- Case: PutString's text by number was fetched into `textLine` at $D4xx:
  every numbered menu item came out blank (2026-12-23, branch localisation).
- Cause: SysRAMOp puts I/O on ($01 = $35) to reach the REU's registers; the
  DMA then writes $D000-$DFFF to the chips, not to the RAM under them.
- Rule: fetch to RAM outside $D000-$DFFF (or zero page, as `Find` does), then
  copy with the CPU at $01 = $30.
- Check: the address of every DMA target in the `.map` (IODATA, IOCODE).

## Megabyter banking and DMA from ROM
- Rule: I/O visible in $01 before writing $DE00 (bank) or $DE02 ($02 = off).
  REU registers are I/O, so images over $D000 are fetched with `$01 = $30` and
  the $FF00 trigger. At most 1 MiB. Stash ROM banks to REU $020000 first.
- Source: ARCHITECTURE.md "Cartridges"; VERIFIED.md (DMA from the ROM window passes).

## KERNAL ROM over $E000 on the block path
- Symptom: GEOS 2.0 deskTop on a 1581 ran the ROM's "BYTES FREE" text, stack overran.
- Cause: applications call ReadBlock between InitForIO and DoneWithIO, which leaves
  the KERNAL ROM visible; driver data above $D000 is then ROM.
- Rule: no kernal code or data above $D000 on the block path, or $01 = $35
  around it and the caller's value given back.
- Source: 5a66c1c; ARCHITECTURE.md "The KERNAL ROM window"; desktop81.py.
- **Other kernal calls between InitForIO and DoneWithIO** (#156, ScreenPhoto, 2026-12-28): 49 jump table routines
  are below $D000 in GEOS 2.0 but above it here (drawing, processes, MoveData, StashRAM ...), so with the ROM in the
  call runs ROM code. GetScanLine has a gate in KCODE (graphics.s ScanGate, genjumptab.py OWN_64); the others not (no
  report yet, KCODE is full). C64 only: the C128's InitForIO keeps the RAM in. **Check:** conformance/graphics.py
  "after InitForIO"; a program that crashes with the PC in $2020 or the ROM: look for `jsr $C25C` first.

## UCI and engine status ignored, files left open
- Symptom: silent data loss; the one open file blocks the next call.
- Cases: write-back cleared its change map after failed SEEK/SAVE_REU (sweep
  2026-10-30); fontact.s ignored FE_UMOUNT's error and said "Done" (2026-11-19);
  FE_PDFCOL left the PDF open when SEEK failed (f6545c7); UciData copied any
  reply in full over the mount table (2026-10-30); FE_RENAME built a command
  before checking length (2026-11-05).
- Rule: every UCI status and X error checked or ignored with a comment; every
  open closed on every path, error paths first; bound copies by the buffer.

## The firmware does not do what the name says
- Case: COPY (3.15a) writes the name up to the last "." and then the extension
  at most 3 characters in lower case: MANDEL01.UPIC became MANDEL01.upi (#22,
  a107d5b); fixed through GU.TMP.
- Case: a missing file is "FILE DOESN'T EXIST" from the file system
  (file_system.cc), a number ("82", "83", "88") only from dos.cc's own checks;
  mount.s module 172 knew only the numbers (#94, 2026-12-23).
- Case: READ_DIR has no sizes: FE_READDIR's FI_SIZE is 0 = unknown on an
  Ultimate folder; themetmp.s took every file as empty (#94). FE_STAT for one file.
- Rule: check the firmware source (GideonZ/1541ultimate) before relying on a
  command; a VICE test that plays the Ultimate uses the firmware's own words;
  a fix for the start or the stick is not done before its U64 test ran.

## $01 and interrupt state
- Rule: `sei` ends with `plp` (or a deliberate `cli`); a changed $01 is given back
  on every path, also errors. Reading the keyboard matrix needs I/O visible
  (the desktop's clicks failed once, sweep 2026-11-06 (2)).
- Check: grep `sei`/`php` and `sta $01` in the changed files; follow each error exit.

## php ... plp gives the caller's carry back
Symptom: an old program repeats a step for ever after a kernal call
(BlackJack's "Alter": GetString called again and again). Cause: our
routine keeps the flags with `php`/`plp`; GEOS 2.0's ended with a fixed
carry, documented nowhere, and the program branches on it. Rule: a jump
table routine that saves the flags sets the carry GEOS 2.0 ends with
before the `php`. Check: a conformance case with `flags` "C" and "" and
`after` storing the carry (tests/conformance/getstring.py CARRY). Source:
#9, f449d11; the other routines' differences: SWEEPS.md, "Thirty-second".

## The ROM's KERNAL is not as after BASIC's start
Symptom: an old program that calls the C64's KERNAL itself crashes or waits
for ever (GeoDOS 64's OPEN; geoWrite 2.2 DE's LISTEN, #32). Cause: the
cartridge starts without BASIC, so its variables and vectors held our
loader's code or the desktop's variables. Rule: nothing of ours stays in
`$0200`-`$03FF` after the cold start; `$90`-`$AF` are set in StartAppl
(RomFiles). Check: tests/engine/romfiles.py, conformance "KERNAL vectors".

## A register HG2G does not list under "Destroys" is lost
Symptom: a program goes wild after a harmless kernal call (LogiTron filled
all memory: its loop counts with X over FillRam). Cause: our routine used X
although "Destroys" says A, Y. Rule: compare the header comment and every
exit with "Destroys" in GEOS_API_REFERENCE.md. Check: a conformance case with
`x=0x12` and "X" in `compare`. Source: SWEEPS.md, "Registers kept" (2026-12-25).

## A reset does not reset the VIC-II (C128 cartridge start)
- Symptom: the cartridge starts from the menu, hangs after power-on
  (BASIC ran first until the Ultimate was ready); `$D019/$D01A` = F1.
- Cause: a raster interrupt left on, and the C128's JSRFAR calls the
  autostart ROM with interrupts allowed; the handler only did `rti`.
- Rule: a ROM's own IRQ vector switches the source off or restarts the
  set-up; never a bare `rti`. Set every chip, assume nothing is off.
- Check: `late_start` in tests/smoke/c128.py; REST `machine:reboot` with
  the cartridge set gives the same state as a power-on.
- Source: boot128.s, 2026-12-23.

## Time in jiffies, not cycles; 1 MHz
- Symptom: works on the U64, fails on a U2+ at 1 MHz or in a long step.
- Cases: double click at 1 MHz (#7, fadfcc5); a click redrew the whole list (#12);
  filebox.s Hold waited for an exact frame with `cmp frameCount / bne`: a step
  longer than the delay waited a whole counter wrap, 5 s (sweep 2026-12-16 (1));
  a release held back at most 60 interrupts (#72).
- Rule: timeouts counted in frames, compared with `>=` on a difference, never `==`.

## Only fails on the real machine
- Cases: GEOS 2.0 boots from 1541 images fail with the JiffyDOS ROM and Extra
  RAM (use stock ROM or D81); the Ultimate's printer needs the SoftIEC drive
  on (aed667a); C128 with U2+, firmware 3.15a: REU DMA flips single bits, boot
  hangs (GideonZ/1541ultimate #1164); on the C128 DMA reaches bank 0 only.
- Rule: a VICE pass is not a U64 pass. Ask the user before any U64 or U2+ run; never `timeout` it.

## The user's stick: INI files and test images
- Cases: a SETTINGS.INI line of 256+ bytes hung the cold start (#41, autoexec.s,
  sweep 2026-12-10 (1)); a PC's LF endings garbled pser.s (2026-11-20 (2));
  NTP reads only the first 511 bytes (2026-11-13 (2)); d8u64 refused a user's INI.
- Cases: e3u64/e4u64 wrote into the user's samples D81 on A (d6a9dde); gu64 with
  another image on A (67141e4); deploy replaced mounted images under a running
  session (sweep 2026-11-25 (7)).
- Case: "not found" or a short read taken as an empty SETTINGS.INI and written
  back by the desktop's VerCheck: only format= and version= left (#92).
- Rule: parsers handle any line length, CR/LF/CRLF, a missing final newline.
  Never write a file at the start that was not read whole; a save's .TMP
  without its .INI is the good copy, wherever the file is read: the
  kernal's cold start (mount.s module 172), the desktop, Settings, gush, the
  themes (themetmp.s), #94. Rename it only when the .INI is "not there".
  Tests write only on copies in /USB0/GEOULTRA/test and call
  `require_test_drives`; deploy only while GeoUltra is not running.

## REU layout moves
- Case: legacy area from bank 160 (192-255 until 2026-12-13); hard-coded banks
  in tests broke (7706775); a new build's BUILD_ID makes HIBERNAT.OLD (#24).
- Rule: use `src/inc/reumap.inc`; one image mounted twice gives two REU copies
  that overwrite each other (FE_MOUNT, sweep 2026-11-14).

## A picture under the I/O area (C128, 80 columns)
- Symptom: a bitmap is garbled in 80 columns, right in 40 (the file box's
  arrows).
- Cause: its data lies at $D000-$DFFF (IODATA); the VDC's bitmap routines read
  the program's memory with the I/O visible.
- Rule: pictures for BitmapUp outside $D000-$DFFF, or copied to the modules'
  scratch ($9F70) first.
- Check: the label's address in build/kernal128.lbl for every BitmapUp caller.
- Source: src/kernal/filebox.s module 152, 2026-12-24.

## A routine that returns past the C128's gate
- Symptom: geoPaint opened with a document waited for the VDC for ever
  (`bit $D600` read RAM); without one it worked, as a dialogue box came first.
- Cause: a program of GEOS 128 runs with I/O visible; the jump table's gate
  shows all RAM and puts I/O back in the shared exit (InlineReturn,
  DoInlineReturn). i_GraphicsString and i_PutString returned by a push and
  rts of their own.
- Rule: an inline routine leaves through InlineReturn, DoInlineReturn or
  InlineR0; any other own way back to the program calls InlineLeaveRts.
- Also: what the gate notes for one routine (`inlPort`, `inlSP`, `CallOut`'s
  address) is one set. An interrupt that comes the same way must save it
  (IrqMain) or find interrupts off (CallOut).
- Check: tests/kernal/inline128.py has a case for every i_ routine, and one
  with an inline call in the interrupt inside each of the main program's.
- Source: the user's C128, 2026-12-25; sweeps 30 and 31.

## The pointer in 80 columns is not sprite 0
- Cause: the soft pointer has a picture of its own (SetMsePic, 16 x 8);
  msePicPtr and SPRITE_PICS change only the 40-column one. It is drawn by
  MainLoop, and any drawing takes it off the screen.
- Rule: Pointer80 (extension + 40) for the hourglass; after drawing in a
  long job, extension + 35 (the desktop's LoopMouse).
- Check: tests/desktop80/g1.py. Source: the same.

## A program's own VDC code uses GEOS 128's shadow variables
- Symptom: GeoLudo in 80 columns light on black, its pawns' cards filled.
- Cause: it writes scr80polar ($88BC) to register 24 for each fill; the kernal
  had never set it, so the reverse bit went off.
- Rule: a GEOS 128 variable that only programs read still needs its value
  (HG2G's memory map; $88BC-$88BE); registers 24 and 26 from them (VdcShow).
- Check: tests/desktop80/l1.py (GeoLudo, the user's hint).
- Source: src/vdc/vdc.s, src/kernal/init.s, 2026-12-25.

## REU DMA does not see the C128's common RAM
- Symptom: geoWrite 128 opened a document as page "44128"; the value was
  right in RAM block 1's zero page, the CPU reads block 0's.
- Cause: MoveData by REU DMA with its destination at $00E2. The MMU's
  common 1 KB ($0000-$03FF) is the CPU's only.
- Rule: a DMA (MoveData, StashRAM, FetchRAM) for an area that starts below
  $0400 (COMMON_TOP) goes by the CPU, or through a buffer above it.
- Check: "MoveData to/from the zero page" in tests/conformance128/extra.py.
- Source: geoWrite 128 in x128, 2026-12-25.

## A real C128's REU copy can leave a byte out
- Symptom: GeoUltra128 hangs now and then on the real machine (80 to 40
  columns), never in x128.
- Cause: a fetch leaves one byte as it was (module 39, offset $0177, about 1 in
  240) while the Ultimate's "PHI2 edge recovery" is off.
- Rule: a copy test writes over *different* contents, else it sees nothing; the
  Ultimate's REST reads RAM block 1 only, and only at 1 MHz.
- Check: load128.s ReuCheck; tests/smoke/load128.py (a skipped byte).
- Source: the user's C128 (Ultimate II+, 3.14d), 2026-12-25, #124.

- **RAM under the I/O area on the C128: the MMU, not the port.** Symptom: GU
  PostScript's system font letters were garbled on the C128 (40 columns).
  Cause: `$01` = `$30` shows no RAM at `$D000` there; the I/O registers were
  read. Rule: `$FF00` = `$7F` with interrupts off (psw/font.s RamOn; the
  kernal's `RAM_ALL` differs by machine). Check: tests/uci/ps128.py.
  Source: #131, 2026-12-26.

## A program that computes with a jump table address
- Symptom: geoPublish 1.0's "Create" crashed on GeoUltra128 ("System error near
  $D637"), not on the C64.
- Cause: it adds 14 to OpenRecordFile's address in the table ($C275), calls it
  (past FindFile, dirEntryBuf filled by itself) and takes the 14 off again. The
  C128's entry was `jsr IoGate`: a wild jump.
- Rule: OpenRecordFile's entry stays a `jmp` to code where 14 bytes on is the
  part after FindFile (vlir.s OpenFound, asserted; C128: info.s OpenGate).
- Check: `tests/uci/drives128.py en64 "GEOS 64/GEOPUBLISH" 23 create`.
- Source: the user's C128 hand test E12, 2026-12-27.
- Also: programs that put a routine of their own in an entry (FindFTypes,
  PutChar, InvertRectangle, RstrAppl ...): with a `jsr` there it returns into
  the next entry. Such an entry is a `jmp` to a gate of its own
  (genjumptab.py OWN_GATE). And the kernal's own code that GEOS 2.0 reaches
  through the entry must look there too: the file box called FindFTypes
  directly and showed another list (#147, filebox.s OwnFTypes).
- Also: geoBASIC follows entries into the code (BitmapUp, GetNextChar) for
  addresses it writes to: with other bytes there it writes to a wild address
  without any sign (its 18 zeros of the key queue, on the C64 until Beta 6).
  A program that "works" may still do this: read what it does with the address.
- Also: `$BF40-$BF7F` is free in 40 columns only: in 80 the background screen
  goes to `$BF7F`. Gates put there passed every 40-column test and stopped the
  80-column start (2026-12-27). Resident C128 code: try both widths.
- Also: a program can carry such an address from the kernal it was made on (geoBASIC's programs: `$E45C`,
  BitmapUp's store in GEOS 2.0) and write there without looking, on both machines, when it quits (#158).
  docfold.s BasicApp empties it at the load, so that it searches; it finds graphics.s bmStore1, on the C128
  gate128.s BasicStores.
- Also: code recognised by its bytes may have a later version (#158: geoBASIC's runtime of 1996 has seven bytes
  more there; CLICKSUBJ changed ReadFile's size check in the C128's block 0 and got "swap error"). One sample
  program does not prove it: look for others.
- Also: CallRoutine is a jump in GEOS; anything a gate leaves on the stack breaks a routine that drops its
  caller's return address (#158: "System error near $3084"). gate128.s Out leaves nothing when I/O is visible.
  How it was found: VICE's history of the last 3,392 instructions (binary monitor command $86).
- Check: `tests/uci/basic128.py`, `tests/uci/basicapp128.py`, `tests/desktop/d57.py`, `tests/drives/filebox.py`.

## A program leaves the VDC's timing changed

- **Symptom:** after a program's end the 80-column desktop is shifted, 40/80
  does not help, a reboot does (#157, MahJong VDC, 2026-12-28). **Cause:** the
  program wrote register 2; only VdcInit (cold start) set the timing. **Rule:**
  registers that every screen needs are in vdc.s timingRegs, set again by each
  SetColorMode, which the desktop calls at its start. **Check:** tests/vdc/vdc.py
  "SetColorMode after a program changed the timing".
- **The same with registers 24 and 26** (the picture reversed, black behind
  every theme: VDC Solitaire, VDC Tet, #161, 2026-12-28), and with 28 (the RAM's
  type). GEOS 128 2.0 sets all of them again at every start of a program or the
  deskTop, and monochrome; so InitMachine (load.s) does too: LoRestore
  (screen80.s), not under the start picture (startPic). **Rule:** restore the
  whole set, not the register the last game left changed. **Check:**
  tests/uci/vdcregs128.py; a test program that writes the VDC must switch the
  I/O area on ($FF00 bit 0 off) first.

## The pointer's x in 80 columns has ten bits
- Symptom: a button that starts at pixel 512 or further right does nothing (#150: Save in Settings).
- Cause: x / 8 worked out as `lda hi`, `lsr`, `lda lo`, `ror`, `lsr`, `lsr`: only bit 8 is carried, bit 9 is lost.
- Rule: on the C128 shift both high bits in (icon.s FindIcon). Tests that call a button's routine do not see it: click.
- Check: `tests/uci/save128.py save`.
- **Waiting for a raster line with interrupts on** (screen80.s LoStart, #152, 2026-12-27): NTSC has only the lines
  256-262 with bit 8 of the raster set, and the frame's interrupt (line 250) lasts past them: the wait never ended,
  on PAL (56 lines) it always did. **Rule:** `sei` round every wait for vicCtrl1 bit 7. **Check:** `grep "bit vicCtrl1"`;
  tests with `-ntsc` (tests/uci/ntsc128.py, h1.py --ntsc). In x128 the NTSC 80-column picture starts at line 27, not 39.
- **A version number that a program reads** (2026-12-30). Symptom: geoWrite's draft and NLQ came as the Ultimate's
  own Epson page, letter case swapped, whatever driver was chosen. Cause: geoWrite 2.x uses a driver's text entries only
  from "V2.0" in its header; ours said V1.0. Rule: a file that stands in for one of GEOS's (driver, accessory) gets a
  version that fits what it offers. Check: `tests/print/gwcross.py draft`; test with the real program, not only the calls.
- **A cartridge bank that is not in the file** (2026-12-30). The Ultimate's firmware does not clear it: it holds
  what its memory held (VICE gives $FF, so VICE does not show it). Rule: nothing reads a bank that `mkcrt.py` leaves
  out; the loaders fill its place in the REU (`IMG_GAPS`, `IMG_PARTS`). Check: `tests/smoke/load64.py`, `load128.py`.
- **`$FF90-$FFF8` on the C128 is the KERNAL's table for programs** (#160, kcall128.s): no other code or data there,
  and nothing after `$FF8F` in SEG_FF.
