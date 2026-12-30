# Debugging your own program on GeoUltra

For assembler programmers (ca65/ld65). Building and testing: [`DEVELOPER_GUIDE.md`](DEVELOPER_GUIDE.md). Differences from GEOS 2.0: [`DIFFERENCES.md`](DIFFERENCES.md).
Written with an AI from the code (2026-12-29).

<!-- toc -->
<ul>
<li><a href="#labels-and-maps">Labels and maps</a>
</li>
<li><a href="#system-error-near-xxxx">&quot;System error near $XXXX&quot;</a>
</li>
<li><a href="#vice">VICE</a>
<ul>
<li><a href="#geoultra128-x128">GeoUltra128 (x128)</a></li>
</ul></li>
<li><a href="#toolsdevharnessapprunpy">tools/dev/harness/apprun.py</a>
</li>
<li><a href="#common-mistakes">Common mistakes</a>
</li>
<li><a href="#testing-on-real-hardware">Testing on real hardware</a>
</li>
</ul>
<!-- /toc -->

## Labels and maps

    ca65 -g -l prog.lst -o prog.o prog.s
    ld65 -C app.cfg -m prog.map -Ln prog.lbl -o prog.bin prog.o

- `prog.map`: where each segment starts and ends, and the exported names.
- `prog.lbl`: lines such as `al 007AC3 .name`, which VICE's monitor reads. Assemble with `-g`: without it only exported names are written (seen with ca65/ld65 here).
- A source build of GeoUltra has the kernal's labels in `build/kernal64.lbl` and `build/kernal128.lbl`. <!-- src: tools/dev/harness/apprun.py:147; tools/dev/harness/start128.py -->

## "System error near $XXXX"

The CPU ran a `BRK`. `$XXXX` is its address. OK goes to the desktop. <!-- src: src/kernal/load.s:563-575,767-784 -->

| `$XXXX` | Look in |
| --- | --- |
| `$0400`-`$7FFF` | your label file and listing (for a desk accessory: its own load address) |
| `$7900`-`$7F3F` while printing | the printer driver, which the queue loads there ([`PRINTER_DRIVERS.md`](PRINTER_DRIVERS.md)) |
| `$9D80`-`$9F6F` | a kernal overlay: many modules share these addresses, so a label can mislead |
| `$C000` and up | the kernal's labels; on a C128 `$E000` and up has code in both RAM blocks |
<!-- src: src/kernal/spool.s:826-935; .claude/skills/geoultra-overlays/SKILL.md; .claude/skills/geoultra-vice-tests/SKILL.md:185 -->

- An address in data or far outside your code usually means a wrong jump or vector, or a stack out of step.
- Every program start points `BRKVector` (`$84AF`) back at the box. A handler of your own finds the address + 2 on the stack on a C64; a C128 leaves more bytes. <!-- src: src/kernal/load.s:929; src/kernal/irq.s:30-45; docs/reference/DIFFERENCES.md:206 -->
- A border that cycles colours for ever is a different stop: an entry that is not provided, such as the drivers' `SendTSBytes`. The word at `$C0F1` holds it. <!-- src: src/kernal/info.s:112,158-166; docs/reference/DIFFERENCES.md:66 -->

## VICE

    x64sc -cartcrt geoultra64.crt -reu -reusize 16384

VICE 3.10 or later. The ordinary VICE has no Ultimate (UCI): the file engine's Ultimate paths, the network and the Ultimate's clock cannot be tried. GEOS drives, the kernal and drive E work. <!-- src: docs/reference/DEVELOPER_GUIDE.md:244-249 -->

Monitor commands, tried in VICE 3.10 with the kernal's labels (`until` was
not; `chis` had nothing to show yet). Loading labels, VICE reports
"Unexpected token" for names such as `LOCAL-MACRO_SYMBOL`: ca65's own names
inside macros; the other labels are loaded.
<!-- src: a run of 2026-12-29; VICE's manual, chapter "Monitor" -->

| Command | Does |
| --- | --- |
| `ll "prog.lbl"` | loads labels (`-moncommands FILE` runs commands at the start) |
| `break .Start`, `until .Start` | breakpoint; temporary breakpoint |
| `watch store $84a9` | stops at a write |
| `bt`, `chis` | call chain (a best guess); the last instructions run |
| `bank NAME`, `m $0400` | chooses the memory view; shows memory |

- A breakpoint knows only an address. It can stop in a ROM, an overlay or another program that uses the same address: check the bytes there.
- A change of registers or PC from the monitor at any moment may land inside a driver or an interrupt, with another `$01`. To run test code, let `MainLoop` call it through `appMain` (`$849B`). <!-- src: .claude/skills/geoultra-vice-tests/SKILL.md:48,120 -->

### GeoUltra128 (x128)

| What | Where | VICE bank |
| --- | --- | --- |
| Your program, kernal variables at `$8000`, `$0200` and up | RAM block 1 | `ram01` |
| Zero page and stack | RAM block 0 | `ram00` |
<!-- src: docs/reference/TECHNICAL_REFERENCE.md:327-328; tools/dev/harness/vicemon.py:288-311 -->

- `cpu` shows what the MMU maps at that moment, which inside the kernal may differ.
- With a breakpoint in code at `$E000` or higher, check `$D506` bit 3 (clear: block 1). <!-- src: .claude/skills/geoultra-vice-tests/SKILL.md:185 -->
- `make system128` and `tools/dev/harness/start128.py` start it in x128 and save the 40-column screen. <!-- src: tools/dev/harness/start128.py:1-9 -->

## `tools/dev/harness/apprun.py`

Starts one application on GeoUltra in VICE and saves the screen. C64 only: it runs `x64sc` with `geoultra64.crt`. <!-- src: tools/dev/harness/apprun.py:47,126-129 -->

    python3 tools/dev/harness/apprun.py MYPROG --wait 8 --out shot.png

It needs: <!-- src: tools/dev/harness/apprun.py:1-48,94; tools/dev/harness/harness.py:83-92; tools/localcfg.py -->

- Python with Pillow; VICE 3.10 (`VICE_HEADLESS_BIN` or `VICE_BIN` in `.env`, or `VICE_HARNESS`);
- a built tree (`build/geoultra64.crt`, `build/kernal64.lbl`);
- your own disk images: `GEOS_APPS_DISK` (drive B, **with your program on it**) and a GEOS 2.0 disk for drive A (`GEOS_ORACLE`, or `APPRUN_DRIVE_A`).

Other variables: `APPRUN_VICE_ARGS`, `APPRUN_DRIVE_C`, `APPRUN_DRIVE_D`, `APPRUN_PORT`, `APPRUN_KEEP_REU`, `GEOULTRA_CRT`, `HARNESS_OUT`. Events after the name: `x,y,p` and `x,y,r` (press, release), `k:TEXT`, `w:SECONDS`, `s:FILE.png`, `h:FILE.py` (a Python hook with the monitor connection `v`).

It prints whether `GetFile` returned (with `X`), the trap word and the PC. The picture is the 40-column bitmap and colours, without sprites.

## Common mistakes

| Symptom | Cause | Remedy |
| --- | --- | --- |
| Wrong values at the first use only | Variables taken to be zero; BSS is not in the file and is not cleared | Set them at the start <!-- src: .claude/skills/geoultra-memory-reuse/SKILL.md:12 --> |
| Clicks never arrive | Neither `DoMenu` nor `DoIcons`, no `StartMouseMode` | [The mouse](DEVELOPER_GUIDE.md#more-examples) <!-- src: docs/reference/DEVELOPER_GUIDE.md:123-132 --> |
| A menu stays open | No `GotoFirstMenu` | Call it first <!-- src: docs/reference/DEVELOPER_GUIDE.md:119-121 --> |
| Changes to a file are lost | No `CloseRecordFile`, often after an error | Close on every path <!-- src: docs/reference/DEVELOPER_GUIDE.md:134-139 --> |
| A call behaves oddly now and then | A register it reads was left over (for example `r10L` for a desk accessory) | Set every input HG2G lists <!-- src: .claude/skills/geoultra-memory-reuse/SKILL.md:169 --> |
| A text is replaced by another | A string at `$D800`-`$DFFF` is taken as a GeoUltra text number | Keep strings elsewhere <!-- src: docs/reference/DIFFERENCES.md:94 --> |
| RAM under I/O unchanged after `FetchRAM` | The transfer runs with I/O visible | Transfer outside `$D000`-`$DFFF`, then copy <!-- src: .claude/skills/geoultra-rom-and-hardware/SKILL.md:16; src/kernal/reu.s:80-106 --> |
| Data of other programs or drives damaged | REU registers programmed directly | Use `DoRAMOp` and relatives <!-- src: docs/reference/DIFFERENCES.md:87 --> |
| `DEV_NOT_FOUND` from a REU call | Bank at or above `ramExpSize` | Read `ramExpSize` at each start <!-- src: docs/reference/DIFFERENCES.md:85-86 --> |
| C64: crash after `InitForIO` | A GEOS call with the KERNAL ROM mapped in | Call nothing before `DoneWithIO` <!-- src: .claude/skills/geoultra-rom-and-hardware/SKILL.md:40 --> |
| Timing differs between machines | Counted cycles; turbo | Count frames or use processes <!-- src: .claude/skills/geoultra-rom-and-hardware/SKILL.md:111; docs/reference/DIFFERENCES.md:105-112 --> |
| Works on GEOS 2.0, "System error" here or on the C128 | Code computes with, or jumps into, a jump table entry's target | Call only the jump table; do not read behind it <!-- src: .claude/skills/geoultra-rom-and-hardware/SKILL.md:219; docs/reference/DEVELOPER_GUIDE.md:45 --> |
| 80 columns: clicks right of x 511 fail | The pointer's x divided with one high bit only | Shift both high bits <!-- src: .claude/skills/geoultra-rom-and-hardware/SKILL.md:271 --> |
| Mouse and keys dead in a loop of the program's own | Interrupts are off: GEOS calls a program's start that way, MainLoop switches them on | `cli` before the loop <!-- src: src/kernal/irq.s MainLoop; docs/examples/columns.s --> |
| 80 columns: pointer stands still | A loop that never returns to `MainLoop` | Extension table +35 <!-- src: docs/reference/DEVELOPER_GUIDE.md:199 --> |
| Hangs on NTSC only | Waiting for raster bit 8 with interrupts on | `sei` round the wait <!-- src: .claude/skills/geoultra-rom-and-hardware/SKILL.md:276 --> |
| `GetFile` returns `X` = 14 on a C128 | The header's mode byte excludes this screen | Set `mode` <!-- src: docs/reference/DIFFERENCES.md:226 --> |

## Testing on real hardware

- A VICE pass is not a pass on an Ultimate. <!-- src: .claude/skills/geoultra-rom-and-hardware/SKILL.md, "Only fails on the real machine" -->
- Work on copies of disk images. GeoUltra writes a changed drive back to the image on the Ultimate by itself. <!-- src: docs/reference/TECHNICAL_REFERENCE.md:124 -->
- Do not replace a mounted image or the cartridge's files while GeoUltra runs. <!-- src: .claude/skills/geoultra-rom-and-hardware/SKILL.md, "The user's stick" -->
- **C128:** do not read a running machine's memory through the Ultimate (REST) at 2 MHz. The read is a DMA and damages the C128's RAM. It sees RAM block 1 only. <!-- src: docs/reference/DEVELOPER_GUIDE.md:263-267; tools/dev/hangread.py:1-17 -->
- A hang on a C128: a kernal built with `make NMISTOP=1` stops at RESTORE at 1 MHz; then `tools/dev/hangread.py` reads where it was. Tried in x128 only. <!-- src: docs/reference/DEVELOPER_GUIDE.md:261-265 -->
