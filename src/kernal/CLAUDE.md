# Kernal (src/kernal/)

Module context; the project rules are in the root CLAUDE.md. Before touching overlays, memory shared between modules, the ROM or hardware, load the skills `geoultra-overlays`, `geoultra-memory-reuse` and `geoultra-rom-and-hardware`. Design: `docs/design/DESIGN.md`, `docs/design/FILE_ENGINE.md`; layout, driver, REU map and overlay table: `docs/reference/ARCHITECTURE.md` ("C64 memory map", "Overlays", "REU map"). Grep `build/xref.txt` (`make xref`) before searching the source.

## What it is
- A clean-room GEOS 2.0 kernal: jump table `$C100-$C2D6`, information block `$C000-$C0FF` (info.s), variables `$8000-$88FF`. Sources are written from HG2G2022; Berkeley's reassembled code (mist64/geos) was read for behaviour only, with a credit comment. Never copy code, tables or structure from it, MegaPatch or GDOS64.
- The disk driver (`DRIVER`, `DRVEXT`, `KEXT` at `$9000-$9C7F`) is `src/drivers/reudrv.s`; this folder's disk.s only selects devices.
- Build: ca65 per source, `tools/dev/genjumptab.py` makes `build/gen/jumptab.s` from `jumptab.txt` (an unexported routine's entry jumps to a trap with its number), ld65 with `kernal64.cfg` writes `build/kernal64.map`. `mkimage.py` packs the images and the overlay modules into the system image, `src/boot/` is bank 0 and `mkcrt.py` makes `build/geoultra64.crt` (Megabyter). The boot ROM stashes the image into the REU at `$020000`, then fetches each image to its address and jumps to `ColdStart` at `$4E80`. Drive E's image is relocated by `tools/dev/sysreloc.py`.

- Two machines, one source (`src/inc/machine.inc`, `docs/design/C128.md` "The MACHINE switch"): `.if MACHINE = 64` for code of one machine, `PORT128 "what"` for a place the C128 port still has to change (no bytes). New code that uses `$01` goes through `CPU_PORT` and `RAM_IO`/`RAM_ALL`/`ROM_IO`/`ROM_ALL` (never `#$35`); new VIC-II, sprite, bitmap or turbo code gets a mark. `make port128` must keep assembling.

## Source files
| Files | Job |
|---|---|
| info.s, data.s, jumptab.txt | information block, trap, patterns, vectors, the jump table list |
| init.s, startpic.s (module 119: the start picture's status line), mount.s (INIT part, OVL166), safe.s, autoexec.s, locale.s, localefont.s | cold start, boot mounts, SETTINGS.INI keys, safe start, auto-exec, German charset |
| irq.s, process.s, keyboard.s, menu.s, icon.s, dialog.s, filebox.s, getstring.s, text.s, graphics.s, gstring.s, sprites.s, pointer.s, ptrfile.s, misc.s, time.s, y2k.s | GEOS 2.0 interface: interrupt, MainLoop, input, menus, icons, dialogs, file boxes, drawing, text, arithmetic, clock |
| input.s, inputset.s, homefile.inc, ../input/ | input drivers: `FE_INPUT`, the key `input=`, the three drivers (modules 184-188) |
| disk.s, files.s, filewrite.s, vlir.s, folders.s, rootmerge.s, drvlist.s, drvswap.s, docfold.s, sysdrive.s, sysenter.s | files, VLIR, native folders and 1581 partitions, extension jump table (`ExtTable`, `guExtTable`), drive E, drive letters |
| gettext.s, textnum.s | texts by number (lang/texts.txt): GetText from the language's table in the REU, PutString's numbers (module 170), numbers and dates in them (174, 175) |
| load.s, task.s, palette.s, lend.s, scrap.s, spool.s, reu.s, tobasic.s, tobasic128.s (C128) | loading and starting, tasks, REU for programs, scrap store, print spooler, RAM ops, ToBASIC |
| engine.s, engine*.s | file engine `FileEngine` (ext table +30, `FE_*`); functions by path over GEOS drives and the Ultimate; module list in engine.s's header |
| writeback.s, busy.s, hibernate.s, hibresume.s, hibmoved.s, speed.s | write-back to images, hourglass, hibernation (modules 8-10, 115), turbo per application |
| gate128.s, screen80.s, draw80.s, font128.s, kernal128.cfg, ../vdc/ | the C128: gates between programs and the kernal's two RAM blocks, 80 columns (docs/design/C128.md); a new REU DMA uses `REU_RUN` (hw.inc: 1 MHz) |
| kcall128.s | the C128: the KERNAL's jump table for programs, `$FF90-$FFE9` (#160); its work in block 0's page 2, set up at the cold start |
| bypass.s, serials.s | serial number per application (optional, `BYPASS=0` leaves module 4 out), `[serials]`, licensed copies only |

## Memory (`kernal64.cfg`, `build/kernal64.map` on 2026-12-25; recheck after every build)
- Free bytes per memory area (area size minus the segment end): `$C000` KLO (RODATA, DATA, KSTATE, KCODE) 2; `$D000` KIO (IODATA, IOCODE, runs with `$01` = `$30`) 6; `$E000` KHI (CODE, to `$FE7F`) 6; `FE80` input driver 18; `$BF40` BFCODE 1; INIT (`$4E80-$5FFF`) 50; `$9000-$9C7F` driver area 1 (DRVEXT, then KEXT to `$9C7E`), besides the 11 bytes at Wheels' addresses (reudrv.s `wheels1-3`).
- The resident segments are nearly full. A new routine usually goes into an overlay module, or another resident one moves out; say so in the commit.
- The C128 (2026-12-27): BFCODE is at `$BF80` there, not `$BF40` (jump table gates, `JtRamOp`; the 80-column background screen is `$A040-$BF7F`); block 0 `$CF2C-$CFFF` free, but its `$E000-$FEFF` (B0CODE to VDCDATA) is full to the byte since 2026-12-29: work that need not be there goes to block 1 (filewrite.s FindFree); the information page 0 before `guSignature` ($C0E0; since 2026-12-30 INFOCODE: y2k.s, keyboard.s `Rows`), the C64 118; `$FF05-$FFF9` 2 (SEG_FF, before the KERNAL's table at `$FF90`, kcall128.s); BFCODE 1 since then; block 0's page 2: 21 (KCLOW, to `$02A1`).
- KCODE and CODE hold what interrupts, ToBASIC and the NMI may reach; the I/O area's code must not be called from the IRQ.
- INIT is cold-start code run once from `$4E80`; applications overwrite it later. `$4000-$4E7F` holds mount.s buffers.
- Zero page and `$8000-$88FF` follow the contract in the root CLAUDE.md.

## Overlay modules (overlay.s, engine.s header, ARCHITECTURE.md "Overlays")
- Segments `OVL0` to `OVL176` (177 in `kernal64.cfg`; `OVL4` optional), each linked at the slot `$9D80`, size `OVL_SIZE` `$1F0` (496 bytes). Stored in the REU from `$020000` at a `$200` stride: modules 0-127 in bank 2, 128 and up in bank 3. `$FF` is no module.
- `$9F70-$9FFF` is scratch for the running module and survives loads (write-back, hibernation, the engine's work area, engine.inc).
- A routine has a resident stub: `jsr OvlCall` then `.byte module, entry` (entry = offset in the module's jump list, 3 per `jmp`). OvlCall loads the module (one DMA), calls it with A, X, Y and flags, loads the previous module back and returns to the stub's caller. Stubs must be their own `jsr`, never inline in the middle of a routine.
- A module's own bytes are fetched anew after every nested overlay call: lasting variables live outside the module. No vector into the slot.
- Full (0 bytes free) on 2026-12-18: modules 0, 9, 22, 24, 102, 141; 114 and 163 have 1; 90, 95, 109 and 168 have 2.
- Numbers: 0 EnterDeskTop; 1-2 write-back; 8-10, 115 hibernation; 11 dialog; 12-14, 18-21, 117 folders; 15 drive E; 16 turbo; 22-85, 88-91, 164 file engine (22 is the dispatcher; the engine.s header lists them); 86 pointer; 87 drive letters; 92-93 auto-exec; 95-99 tasks; 101-104 scrap; 105-114, 120 spooler; 126-127 `[serials]`; 140-142 German charset; 149 palette; 150 docfold (also BasicApp, DaDrives); 151 lend; 152-162 file box (157 also hibmoved.s); 165 italic and outline; 166 HomeSwitch; 167 the refusal note; 168 FE_RESIZE; 169 drives moved together, task resync; 170 a text by its number for PutString (gettext.s `Numbered`); 171 `[system]` language, dates, decimal, and the devices the home folder is looked for on (DEVS); 172 a save of SETTINGS.INI or MOUNTS.INI cut short, and a language pack (entry 3); 173 a task's current folder (taskcwd.s); 174-175 texts with a number, the file box's date (textnum.s; 175 entry 3: a program's name box known, #70, then 160 entries 3 and 6); 176 a pointer file's text (ptrfile.s); 177-178 the C128's tasks and hibernation: the 80-column picture, the memory (task128.s), in 178 also the start's two screens (twoscreens.s); 179 BASIC 7.0 started (tobasic128.s); 180 the user's pointer in 80 columns (pointer80.s); 181 geoPaint 128's drive switch (flip128.s); 182 the text on the other screen in 40 columns, and the file box's arrows (entry 3; sidenote.s); 183 the colours under the taller file box in 80 columns (filebox80.s); 184-188 the input driver: the call and the cold start (input.s), the three drivers (src/input/), SETTINGS.INI's `input=` (inputset.s). Check the cfg comments for the rest; 189-192 Wheels mode (wheels.s; 190 is linked at `$5000`).
- Adding a module: a new `OVLn` segment and `KOVLn` area in `kernal64.cfg`, the next free number, a comment at both ends.

## Extension jump table and engine
- `ExtTable` (folders.s, 5 bytes a call) is reached through `guExtTable` in the info block: folders (+0 to +25), `FileEngine` (+30) and, on the C128, +35 (a plain `jmp Sprites80`: the soft pointer and sprites drawn, for a loop of a program's own) and +40 (`jmp Pointer80`: the same with A = 1: the pointer an hourglass, $FF: its own picture again).
- `FileEngine`: A = `FE_*` function (engine.inc), arguments in r0-r4, Y = handle; X = 0 or an error. The `Funcs` table in engine.s maps a function to (module, entry). A new function: add `FE_*` in engine.inc, the table row in the right order, its module, FILE_ENGINE.md, and conformance or engine tests.
- Engine calls destroy r5-r15, diskBlkBuf, fileHeader, fileTrScTab and dirEntryBuf, and reopen the caller's drive at the end.

## REU banks code here must not collide with (full map: ARCHITECTURE.md "REU map", `src/inc/reumap.inc`)
- 0 reboot copy and MoveData scratch; 1 system (mount table, dirty bitmaps, config, lend table at `$E980`, home folder); 2-17 ROM mirror with the overlay modules (bank 17 low part: file box lists; high part `[serials]` at `$F000`); 18 DA swap; 19-26 task slots; 27-28 spooler; 29-30 clipboard; 31-38 system fonts; 39-42 engine listings; 43 to legacyFirst-1 drives; legacyFirst-255 legacy area (programs' own and lent banks, the spool queue from 255 down). Use the constants in reumap.inc, never numbers.

## Cold start (init.s `ColdStart`; the order matters)
The loader's marks (startpic.inc) to `StartState`: the start picture stays, `StartSay` writes each step in it, cleared after `TaskInit` or before a resume. Hardware, screen, pointer, IRQ; `ClockInit`; `MountAll` (mount.s: finds the home folder, `ReadSettings`, then `HomeSwitch` module 166; boot mounts from MOUNTS.INI); `SafeStart` (CTRL: defaults); `TurboInit`; `LendClear`; `HibResumeOvl` (a hibernated session resumes and does not return); `RtcClockOvl`; `PointerInit`; system font; `DiskInit` (drives from the REU mount table); `LocaleGerman` when `charset=de`; `SerialFromDisk`; `SaveJumpTab`; `cli`; `FE_NTP`; `TaskInit`; `StartEnd` (C128: always started in 80 columns, with a line on the 40-column screen; now to the screen of `columns=` or the key, unless a restart keeps the one in use or 4 is held: twoscreens.s, #167); `AutoStart` (autoexec=); then gush (`start=gush`, `FE_RUNSYS`) or `EnterDeskTop`. BSS and variables are not cleared: set what must be zero.

## Tests
- `make conformance` (GEOS 2.0 1541 oracle, `GEOS_ORACLE`) and `make conformance81` (1581) run `tests/conformance/*.py`, `tests/conformance81/*.py` through `tools/dev/harness/`. Every new or changed jump table routine gets cases there, written from HG2G.
- `make test-engine` (`tests/engine/e1.py`, `e2.py`, `long.py`, `dst.py` ...), `test-native`, `test-folders`, `test-filedialog`, `test-part81`, `test-tobasic`, `test-keys` (`tests/kernal/keys.py`), `test-bypass`. A kernal change needs `test-engine`. Run the full set with the `regression` agent, not here. U64 suites (`*u64.py`): ask the user first.
- VICE has no UCI: Ultimate paths need the U64 tests.
