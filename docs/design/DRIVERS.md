# Extra drivers (design)

How GeoUltra will load drivers for input devices and for real disk drives. The design is
part of 1.0, so that it is clear what is coming and that nothing fixed in 1.0 stands in its
way. **Built (branch `after-1.0`, 2026-12-31): input drivers**, the three of our own and files, chosen with C= I.
Drive drivers come later. "Proposed" is open to change until the interface is fixed (below).

## Decided (the user, 2026-12-30)

- **Old drivers: printer drivers only.** GEOS 2.0's printer drivers keep working at `$7900`,
  behind the print queue ([PRINTER_DRIVERS.md](../reference/PRINTER_DRIVERS.md)). GEOS 2.0's
  input and disk drivers are not supported, nor those of Wheels and MegaPatch.
- **Input and drive drivers are written for GeoUltra**, by us or by others.
- Two promises, apart from each other: the calls for programs are fixed at 1.0
  ([SDK.md](SDK.md), "What is fixed at 1.0"), the drivers' interfaces when they have proved
  themselves: input when our own NEOS mouse and joystick drivers work with it (1.1), drives
  when two different drivers do (1.2 or later). Until then they may change with each version.

- **C= I in the desktop chooses the input driver, C= D (details) shows a file's info** (the user; C= Q on 2026-12-31, as GEOS 2.0's deskTop,
  but that reads as "quit": C= D since 2027-01-01). C= I is as in
  GEOS 2.0's deskTop; until 1.0 C= I was the info.
- **CTRL + cursor keys move the pointer and CTRL + RETURN clicks**, always, next to any driver (the user,
  2026-12-31): the kernal's keyboard, not a driver. Plain keys stay the programs'. **Built 2026-12-31:** two
  dots a press, eight while the key repeats, twice as far to the sides in 80 columns; RETURN is held as long
  as the key. `keyboard.s` KeyPost leaves `$40` + the key in taskReq, `task.s` KeyPointer (module 99, entry 3)
  does it at MainLoop's end, TaskTick lets go. So it works where a program returns to MainLoop, not in one
  that reads the mouse in a loop of its own.

| | 1.0 | 1.1 | 1.2 or later |
|---|---|---|---|
| Printer | as GEOS 2.0's | | |
| Input | the 1351's in the kernal; this design | drivers as files; NEOS, joystick; C= I; fixed after that | |
| Real drives | this design | | copying whole disks to an image and back; a general driver; fixed with the second one; faster ones for a type of drive |

## A driver's file

One file, `NAME.gud`, in the folder `drivers` of the home folder (`GEOULTRA`, `GEOULTRA128`): the descriptor, the
code for the C64, then the code for the C128. A plain file like the pointers and language packs, so that a PC can
make it and the start can read it without a GEOS disk (the first proposal was a VLIR file).

| Offset | Bytes | Meaning |
|---|---|---|
| 0 | 4 | `GUDR` |
| 4 | 1 | kind: 1 input, 2 drive |
| 5 | 2 | the interface it was written for: major, minor (now 1, 0) |
| 7 | 1 | what it needs: 0. Set aside: bit 0: 1 MHz while it runs; bit 1: the C64 KERNAL's ROM (drives) |
| 8 | 1 | set aside for what it has (0). Input: bit 0 a right button, bit 1 a wheel, bit 2 port 2. Drives: bit 0 writes, bit 1 formats, bit 2 tells when the disk was changed |
| 9 | 2 | the length of the code for the C64, low byte first (0: not for it) |
| 11 | 2 | the length of the code for the C128 (0: not for it) |
| 13 | 3 | 0, for later |
| 16 | 16 | its name, ended with a 0: the file's name without `.gud`, or the box cannot mark it as the one in use |

The file's name: up to 15 characters, the first a letter.

GeoUltra loads a driver only when the major number is its own and the minor one not higher
than its own; bits it does not know under "needs" make it refuse as well. A new minor number
adds, a new major one changes.

## Input drivers

**Place:** where GEOS has it, `$FE80`-`$FFF9` on the C64 (378 bytes) and `$FD00`-`$FE7F` on the
C128 (384), code and variables. The 1351's driver of today takes 375. The entries stay GEOS's,
so a program that calls them finds them:

| Entry | When | What |
|---|---|---|
| +0 `InitMouse` | at the start, and when it is chosen | the driver's own state, the pointer at the top left. X = 0, or `DEV_NOT_FOUND`: the device is not there (an old caller ignores it) |
| +3 `SlowMouse` | a menu opens | for a joystick: its speed back to the slowest |
| +6 `UpdateMouse` | each interrupt with the pointer on | the device read (below) |
| +9 `SetMouse` | C128, after the keyboard | the ports set for the next reading |

**`UpdateMouse`** changes `mouseXPos` and `mouseYPos` (the kernal keeps them within the limits
and draws the pointer), puts the direction into `inputData` and the left button into
`mouseData`, with their bits in `pressFlag`, as HG2G has it; and the right button and the wheel
into `guMouse2`, as programs read them (TECHNICAL_REFERENCE.md, "Input").

**Rules:**
- It is called with interrupts off and I/O in, 50 or 60 times a second. It must be short: at
  1 MHz it takes time from everything else. How long at most is measured with the NEOS driver.
- It counts in calls, never in loops for a delay, unless it asks for 1 MHz: the kernal then
  slows an Ultimate 64 or the C128 down around `UpdateMouse`.
- It leaves the CIA's port A as it found it: the keyboard is read after it.
- No zero page but `r0`-`r2`, no kernal calls, no memory outside its place.
- Its variables start with what is in the file, each time it is loaded: a task switch and
  hibernation keep them, as they are part of the kernal's memory.

**Chosen** with C= I in the desktop (`src/desktop/inputbox.s`): the kernal's three and the files, with the mouse or
the cursor keys; in use at once, and kept as `input=NAME` in `[system]` of `SETTINGS.INI` (`1351`, `joystick`,
`neos`, or a file's name). The start reads the key after the home folder is found (`inputset.s`, module 188).
**Never without a pointer:** when the file is not there or does not fit, nothing changes; when the device does not
answer, the 1351's driver is put back; a safe start leaves the key alone and uses the 1351's.

**In the kernal** (`input.s`, module 184, call `FE_INPUT`; [TECHNICAL_REFERENCE.md](../reference/TECHNICAL_REFERENCE.md)):
the three drivers are modules 185-187. A copy of the driver in use lies in the REU (bank 1, `$F800`) with a count of
the changes: a task that comes back with an older count gets the driver in use now, not the one it left with.
Interrupts are off during a change, or the first one would call a driver that has not been started; the right
button counts as released after it.

## Drive drivers (proposed)

A driver only finds a drive and carries blocks. The directory, folders, free blocks and files
stay in GeoUltra's own disk driver, the same for every kind of drive.

**Why it fits:** all of `ReadBlock`, `WriteBlock` and `VerWriteBlock` goes through one routine
(`reudrv.s` `Locate`) to a block of an image in the REU. So a real drive takes the place of A,
B, C or D, with an image in the REU that is filled as blocks are asked for:

- **Read:** a map tells which blocks are there. One that is not is fetched by the driver first;
  after that it comes from the REU, as fast as today.
- **Write:** into the REU, with the dirty map of today; the write-back that runs for an
  image on the Ultimate writes the blocks to the drive through the driver.
- **Programs** see a drive like the others; `FE_MOUNTINFO` tells which kind it is (r2H).

The entries, called by GeoUltra only, not by programs:

| Entry | In | Out |
|---|---|---|
| +0 find | A = device number (8-30) | X = 0 and A = GEOS's drive type (1541, 1571, 1581, native), Y = its tracks; or `DEV_NOT_FOUND` |
| +3 open | A = device number | X = 0, or the drive's error: what the next calls need (a channel, fast code sent) |
| +6 read | r1 = track and sector, r4 = 256 bytes | X = 0, or GEOS's disk error |
| +9 write | the same | the same |
| +12 close | | X = 0: nothing of it left in the drive |
| +15 changed | | C set: another disk may be in it |
| +18 format | r0 = the disk's name | X, `FE_NOT_SUPPORTED` when it cannot |

**To be shown before this is fixed** (none of it is certain):
1. **Room.** The code must lie in RAM while the KERNAL's ROM is in at `$E000`: an overlay's
   place holds 496 bytes. Enough for the standard protocol, probably not for a fast one.
2. **A read from a program with the KERNAL's ROM in** (between `InitForIO` and `DoneWithIO`):
   a block that is not there yet has to be fetched there too.
3. **Another disk put in** while blocks wait to be written: they must never reach the wrong
   disk. A 1541 cannot be asked; its disk's ID has to be read before each write-back.
4. **Speed.** The standard protocol is slow: a whole 1541 disk takes minutes.
5. **SD2IEC** answers blocks only inside a mounted image; its own FAT folders are no disk.

So the first step is the one decided earlier: **copying a whole disk** to an image and back. It
needs find, open, read, write and close, and shows 1 and 4 without 2 and 3.

## What 1.0 leaves room for

- `FE_VERSION` tells what is there: a bit for input drivers (engine.inc `FV_INPUT`, set
  since they are in) and one set aside for real drives (`FV_REALDRV`, 0 until they come).
- `FE_MOUNTINFO` gives a drive's kind, 0 for an image; 1 is set aside for a real drive. A
  program must not take a drive for an image without asking.
- `guMouse2` is what programs read, whatever driver fills it.

## Tests

Input: `tests/input/drivers.py` (the drivers with made-up port readings), `tests/uci/inputdrv.py` (the call, the
key at the start, tasks), `tests/uci/inputbox.py` (C= I); not on a real NEOS mouse yet. Drives (planned): VICE's true drive emulation for 1541, 1571 and 1581;
real drives and an SD2IEC by hand. Both: a file with a wrong version, for the other machine, or
too long must be refused.
