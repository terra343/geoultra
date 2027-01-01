# GeoUltra: verified in VICE and on hardware

> **Design record.** This document records how a part of GeoUltra was
> decided and planned; parts describe plans that changed later. The
> manuals (docs/manuals/) describe GeoUltra as it is.

What was checked in VICE and on the Ultimate, and the applications tried (moved out of DESIGN.md on 2026-12-09).

<!-- toc -->
<ul>
<li><a href="#verified-in-vice">Verified in VICE</a>
</li>
<li><a href="#verified-on-hardware">Verified on hardware</a>
</li>
<li><a href="#applications-tried-2026-10-29-vice">Applications tried (2026-10-29, VICE)</a>
</li>
</ul>
<!-- /toc -->

## Verified in VICE

- 2026-10-28: GEOS 2.0's own deskTop, loaded and started by GeoUltra's
  `EnterDeskTop` from an REU image drive (VICE 3.10, harness REU image),
  runs on the GeoUltra kernal: menus, disk, printer and trash icons, the
  notepad with all files, icons and names as on GEOS 2.0 (no clock yet;
  one title bar pattern differs, see the open points).
- 2026-10-29: geoWrite 1.1 and geoPaint 1.1 (GEOS 1.2 applications disk)
  start from REU drive B (`tools/dev/harness/apprun.py`): geoWrite creates a
  document and takes typed text, geoPaint creates a picture and draws
  pencil strokes; geoWrite's "Open" lists its documents with DBGETFILES
  and opens the selected one. The file list scrolls with GeoUltra's own
  arrow icon (six desk accessories on drive B).
- 2026-10-29: `ToBASIC` gives the same BASIC screen as GEOS 2.0 (`PRINT
  7*6`), `SYS49152` (`BootGEOS`) reboots GeoUltra with drive A mounted.
- 2026-10-29: writing to a native drive (DNP): `make test-native` saves,
  reads back and deletes sequential and VLIR files, grows the directory
  and checks that BAM changes without `PutDirHead` are dropped; geoWrite
  2.0 from the user's ramapps.DNP creates a document ("GU native doc",
  VLIR, type 7) and takes typed text.
- 2026-10-29: writing to a 1571 drive (D71): `make test-d71` on an empty
  D71 formatted by the test: save, read back, delete, BAM changes dropped
  without `PutDirHead`, directory growth, and `SetNextFree` sequences
  across both sides matching a model of GEOS 2.0's 1571 driver.
- 2026-12-16: programs' file boxes with the list in the REU (#62, stage
  1; docs/design/FILEBOX.md): `tests/drives/filebox.py` (40 files all
  listed, fileTrScTab, the four arrow parts, held repeat, a row clicked,
  Cancel, an application box from FindFTypes' list), the existing
  filedialog/mpdialog tests, a full regression (16 of 18 suites at once;
  the settings failure was a bug in the application box, fixed) and the
  affected suites again (7 of 7, 744 checks). Intermittent: a GetString
  conformance case (prompt or shortcut keys) failed in 2 of 9 full
  conformance runs with this change, never in 3 runs of getstring.py
  alone, 0 of 2 on the commit before; not explained yet (GetString's
  code is in module 100, whose file box entry was emptied).
- 2026-12-16: the sorted file box (#62, stage 2): filebox.py 15 checks
  (40 files written in reverse order listed F01-F40; boxsort=off: the
  directory's order), the affected suites (8 of 9 at once; conformance's
  three DBGETFILES cases now run with boxsort=off on GeoUltra's side,
  harness `ours_mem`, as GEOS 2.0 shows the directory's order), then
  conformance again: 336 of 337, the one a DBGETSTRING case, the same
  intermittent GetString family (passed in 6 further runs of
  dialog.py and getstring.py).

## Verified on hardware

- 2026-12-26, U64-II, **firmware 3.16** (as released), main as of that night:
  no fault that comes from the firmware. The tests `*u64.py` for the file engine
  (e3, e4), mounting and images (mnt, img, long, size, auto, imgcopy, hidden,
  resizemove, spu, d16, d19), the desktop (home, s5, theme, keep, filebox),
  tasks and hibernation (task, hibtask, hibspool, hibsplit, hibmove, lend),
  Settings (s3c, s12), printing (prn: all drivers, PDF in colour and black), gush
  (gu) and GeoLudo pass. The upgrade from Beta 5 (d55): its session is set aside
  as HIBERNAT.OLD, drives and settings kept. Found there: gush's `reboot`
  (#134, fixed), a program's colours in the taller file box (#135, open).
- 2026-12-26, the same machine: a colour page with GU PDF A4 (pdftimeu64.py, 94
  strips of random dots, USB stick): 95 s from the first call to the complete file
  with the build of 25 December, 32 s with the colours in the REU, 5 s with
  the rows there too (#130). The file read back dot for dot (prnu64.py).

- 2026-12-19, U64-II (firmware 3.15a), merge-dnp 1ea7208: drives moved together (#91). Drive A grown 80 -> 100 tracks with FE_RESIZE while C (13 banks) and D (2) lay behind it: C moved 123 -> 43, D 136 -> 56, A loaded at 58; files on A, C and D found afterwards; A back to 80 tracks. Growing D to 24 tracks into the free stretch behind it (no move) also worked (gush: df 6144 blocks).
- 2026-12-19, C128 flat with an Ultimate II+, firmware 3.14d, C64 mode: tests/smoke/gud64.c. LOAD_REU of a whole D64 to REU $400000 (address and length) works (block 18/0 as expected); the firmware's GEOS RAM disk commands do not (LOAD_INTO_RAMDISK trial: error 91; GET_RAMDISK_INFO only zeros), as they came with 3.15. The same machine on master 3.16-6-ga7c16e895: GeoUltra boots, but its jump table at $C167 reads $A2 for $A3 (one bit; GideonZ/1541ultimate#1164).

**A fresh install's refusal note (2026-12-19, Ultimate 64-II, firmware
3.15a; #85, Werner Weicht's report on an Ultimate II+):**
tests/desktop/freshu64.py plants bytes in REU bank 17 at
SERIALS_REFUSED, moves every GEOULTRA folder aside (USB0 and SD) and
starts a cartridge from the stick's root. Beta 4: the bytes survive the
cold start under the "No GEOULTRA folder found" box, and after Yes the
desktop asks "<garbage> refused to run" (refCls = the planted bytes,
Werner's box). The fix (efb0ebd, in the Beta 4a build): the note is
zero under the box, and after Yes the desktop starts without a box. The
user's folders were put back. (VICE cannot show it: its REU starts
zeroed. The test's DMA stubs map I/O in: GEOS runs with $01 = $30.)

**The REU reorganisation (2026-12-16, Ultimate 64-II, firmware 3.15a;
the user's decisions of 2026-12-13):** tests/kernal/lendu64.py: DeskPack's
Icon Editor started from a test copy on drive C (FE_SELECT, GetFile)
borrows at its start: ramExpSize 32 (2 MB), lentBase 192 (legacyFirst
160 + 4 x 8), the lending table in REU bank 1 slot 0 = 192, 24 banks, the
other slots empty; its bank 8 lands on physical bank 192, its bank 7 on
167 (its own area's last), bank 32 refused (error $0D); LendTop 56 (13
checks). tests/desktop/hibtasku64.py (9 checks, after the lending table
was cleared at the cold start: a stale table from an earlier session
made hibernation save 6.4 MB) and hibsplitu64.py (a session saved with
reu=6 set aside as HIBERNAT.OLD after reu=5; the same split resumes).
Both in `make test-desktop-u64`.

**Programs' file boxes with the list in the REU (2026-12-16, Ultimate
64-II, firmware 3.15a; #62 stage 1):** tests/drives/fileboxu64.py, 14
checks: the generation byte in REU bank 17 is 0 after the cold start; a
DBGETFILES box on drive C (the apps DNP test copy) lists its 11 root
folders first (rows from 1-5 shown, all 11 in fileTrScTab); the four
arrow parts move the window with the selection in view; the down part
held for a second repeats in real time to the end; a folder row clicked
gives the caller an empty name; the box's generation is set in bank 17;
Cancel closes. The box's variables are in IODATA, under the I/O chips:
the test reads them through an appMain probe with $01 = $30 (a REST read
shows the chips). In `make test-desktop-u64`.

**The backup copy's settings (2026-12-11, Ultimate 64-II, firmware
3.15a; #17, the user's decision of the same day):** backupu64.py with the
user's MOUNTS.INI, SETTINGS.INI and HIBERNAT.BIN set aside and put back:
a D64 gets its copy by default; a DNP of 40 tracks (2.5 MB, FE_MKIMG)
gets none by default and one with `backup=all`; `backup=off` none; all
written back. tests/engine/backuptime.py (a measurement, not in a suite): the
hourglass after a save on mounted drives, first save with the copy at 1 /
64 MHz: D64 1.4 / 1.2 s, D81 2.3 / 2.4 s, DNP 2 MB 3.3 / 3.5 s, DNP 8 MB
12.5 / 13.8 s; without the copy and later saves 0.3-1.1 s; the copy is
the firmware's (about 0.6-0.7 MB/s), the C64's speed does not matter.
Budgets after the change: INIT and DRVEXT exactly full
(for the next sweep).

**Beta 3 hand tests, first part (2026-12-11, Ultimate 64-II, firmware
3.15a; the user):** the pointer a program sets (#15), geoPaint from a
folder above (#16), themes with a palette and task switches (#19), the
hourglass (#20), the task popup, Text and Photo Manager (#25), the C=
sign in menus (#29), the keyboard as GEOS 2.0 (#34), Settings' image
list up to 128 (#27), screen leftovers (#35), ifconfig with WiFi on
and off (#6), gufetch: all work (HANDTESTS.md, Beta 3).

**Upgrades and SETTINGS.INI (2026-12-10, Ultimate 64-II, firmware
3.15a; #23, #24, #41):** `make test-upgrade-u64`. s12u64.py: GeoUltra
started from the .crt with fourteen SETTINGS.INI files (Beta 1's and
Beta 2's layout, unknown keys and sections with a newer format number,
wrong values, LF-only, CR-only, missing, empty, long lines (three
kinds), garbage, larger than the desktop reads): desktop, interrupt,
pointer, keys, gush and Settings each time; unknown lines kept, version=
and format=1 written (a newer format number kept); 110 of 110. It found
#41 (a line of 256 characters or more hung the start; fixed). d55u64.py:
Beta 2's release cartridge hibernated, then this build on the same
files: HIBERNAT.OLD, the drives, SETTINGS.INI kept, MOUNTS.INI with its
format number; all passed.
The same note seen by the user on the U64 (2026-12-12): after the deploy
of the #47 build, a session hibernated by the build before it was set
aside as HIBERNAT.OLD with the note "A session of another build is kept
as HIBERNAT.OLD.", settings, mounts and recent list kept (same version,
another build ID; HANDTESTS.md, third list).

**Reported by users after Beta 1 (2026-11-27, Facebook):** a stock C64
(breadbin) with an Ultimate II+L runs GeoUltra at 1 MHz: the user's
original GEOS applications work once the serial is set, desk accessories
start quickly, printing the brochure to PDF takes its time (as at
1 MHz). Phase 4 (the Ultimate II+) may therefore be mostly testing and
documentation (1 MHz timings, the .cfg's U64 lines ignored, no turbo or
palette). Not tested by us; documentation says "reported working" only.

Firmware baseline: 3.15a (GideonZ/1541ultimate tag v3.15a, 2026-09-12).
The C64 Ultimate numbers its firmware itself (2026-11-18, from its
changelog-1.2.1.txt and the 1541ultimate repository): 1.0.0 is 3.14,
1.2.0 (2026-09-10) matches 3.15a (the same 37 time zones), 1.2.1
(2026-11-07) a later master build (SoftIEC rework, "UCI Only", 66 time
zones; master still says "3.15a"). Gideon's printer queue work (merged
2026-11-12/13) is newer than 1.2.1. A user's report after Beta 1
(2026-11-27, Facebook): on a C64 Ultimate with firmware 1.1.0 starting
geoultra64.crt gives "This command is not supported on this
architecture": the firmware's cartridge loader (c64_crt.cc) returns
SSRET_NOT_IMPLEMENTED for a type it does not know, and the Megabyter
(86) came with 3.15 (C64U 1.2.0). The requirement now names both
numberings; the .cfg's Ultimate 64 turbo line is ignored silently on
1.2.1 (the user). Not tested on a C64 Ultimate yet;
worth a check there: the UCI drive list (1.2.1 adds the SoftIEC drive
and the printer to it).

Smoke tests in `tests/smoke/` (`make smoke-vice`, `make smoke-u64`), run
2026-10-28 on the Ultimate 64-II (firmware 3.15a) and in VICE 3.10:

| Check | Result |
| --- | --- |
| Right mouse button (2026-11-11, the user's hand test, tests/desktop/mouse2u64.py): the U64's USB mouse as a 1351 in port 1 | Passes: four right presses each seen in `guMouse2` ($80 -> $40 held -> $C0 released, the press kept), the left button only in `mouseData`; the context menu can use it |
| REU DMA reads the Megabyter ROM window (banks 1-7 stashed from `$8000`, compared with the CPU's view) | Pass on the U64 at 1 MHz and at 64 MHz (manual turbo), and in VICE 3.10 |
| The REU keeps its content across a reset | Pass: signature and boot counter survive `machine:reset`, and also starting another cartridge with `run_crt` |
| The Megabyter cartridge autostarts again after a reset | Pass (the basis of reset recovery) |
| `SAVE_REU` after a seek writes at the file position | Pass: 256 bytes written in place at `$1000` in a 64 KB file opened with attribute `$03` (read/write, existing), size unchanged |
| `LOAD_REU` after a seek reads from the file position | Pass (the basis of the later track-cache mode) |
| Disk images open and load into the REU whole (`tests/smoke/gud64.c`, 2026-10-29): `OPEN_FILE` with `$01` (and `$03`) then `LOAD_REU` | Pass for a D64 in `/Temp`, and read-only from the USB stick for a D64 (174 848 bytes), a D81 (819 200) and a DNP (4 521 984); headers (18/0, 40/0, 1/1) correct in the REU. The UCI manual's note that a read-open of a disk image returns `89,NOT A DISK IMAGE` does not hold on the U64-II with firmware 3.15a (corrected in library 1.4.3). The firmware's GEOS RAM disk trial load (`$41`) returns `91` |
| Write-back (2026-10-29, test copies in `/USB0/GEOULTRA/test`) | Pass: a block written on drive B (D64) reached the image a few seconds later, only that block changed, size unchanged; two separate blocks on drive A (D81, first and last block) likewise; the backup in `GEOULTRA/BACKUP/` equals the image as mounted; after a reset with an unsaved change the session was kept and written back. The firmware's copy command (`$0B`) copies into a folder, keeping the name |
| GeoLudo (2026-11-15) | Pass on the U64-II, firmware 3.15a: the user's own GeoLudo (build 20230302-1343) from drive C (the apps DNP, Games folder), started in a new task through FE_TASK as the desktop's "open in new task" does; a game with four AI players, File > Save, six throws, File > Load restores the board pixel for pixel (tests/apps/geoludou64.py; VICE: tests/apps/geoludo.py, from a D81 root and from a DNP folder). Found: drive C had GeoLudo's older build (geoludo.cvt of 2023-02-28, ~/git/ludo), which does not reopen its VLIR file after a save ("VLIR file error / Reading record 1" in a folder, the same on a pre-task-switching build): replaced on C by the D81's build (private/apps.toml now takes it from the D81). GeoLudo's own D81 gives its directory entry a size of 1 block (shown so by GeoUltra too); its saves are type $01 (SEQ without the closed bit), GeoLudo's header. A 16-character save name overflows GeoLudo's name field: GetString drops the last character, as GEOS 2.0 does |
| Themes with original programs (2026-11-15) | Pass on the U64-II, firmware 3.15a, theme Night (tests/apps/themeu64.py, screens repainted with the theme's palette for viewing): the desktop dark; geoWrite 2.1 (drive C) and GeoLudo start in GEOS's colours (dark grey on light grey, `programs=` not set), which Night's palette turns into near black on a cool light grey: readable, GeoLudo's pawns and board in Night's shades, the border the theme's. Not tried yet: a theme with dark `programs=` colours |
| geoWrite documents (2026-11-15, VICE) | tests/apps/geowrite.py: geoWrite 1.1 creates a document, takes typed text, file > close saves it, Open shows the same text pixel for pixel, an edit at its start is saved and shown again, quit leaves the document on the disk (FindFile) |
| Palette control (2026-11-11) | Pass on the U64-II, firmware 3.15a: `GET_PALETTE`, `SET_PALETTE` and `RESET_PALETTE` through `FE_UCI` (control target 4); the desktop's theme palettes (tests/desktop/d7u64.py). Not yet released for the C64 Ultimate |
| Boot mounts from `MOUNTS.INI` (2026-10-29) | Pass: the first boot created `/USB0/GEOULTRA` with an empty list (`[drives]`); with `A=/USB0/Geos/GEOS64.D81` and `B=/USB0/Geos/neos-mouse-driver-for-geos.d64` both images loaded into the REU (banks 31 and 44), the kernal opened drive A ("GEOS 64"), and GEOS 2.0's deskTop, started through `EnterDeskTop`, showed both drives and the D81's 45 files |
| Serial number and applications (2026-10-29, test copies: A = GEOS64.D81, B = ramapps.DNP) | Pass: the cold start read the user's serial (`$58B5`) from GEOBOOT on drive A; geoWrite 2.1 from drive A starts without the "same GEOS disk" refusal, geoWrite 2.0 from the native drive B starts (both to their start dialog, launched with `GetFile` through `appMain`) |
| Clock from the Ultimate's real-time clock (2026-10-29) | Pass: after the cold start GEOS showed the Ultimate's date and time (`DOS_CMD_GET_TIME`, "2026/10/29 18:44:..."); a first try showed the next day: `ClockInit`'s read of the TOD hours left the TOD latched on 12 AM, so the first `TimeUpdate` saw an afternoon hour on a morning clock (fixed: `TodSet` reads the tenths first) |
| Hibernation core (2026-10-29) | Pass: `HibSuspend` (called through `appMain`) wrote `GEOULTRA/HIBERNAT.BIN` (720 896 bytes); after a change in RAM and on the screen and a reset, the cold start resumed the session (the change gone, the code after the call running on, the clock continuing from 00:00:53 to 00:01:10), the file deleted. Quiet moment: after a marked change and about 10 s without input the file was written by itself, and resumed after a reset. The power cycle itself not tested yet |
| Hibernation, real power cycle (2026-10-30) | Pass after three fixes. Boot from the U64's flash (Cartridge = geoultra64.crt, REU and Command Interface saved), drives A/B on test copies, the deskTop with an icon selected, 30 s quiet: `HIBERNAT.BIN` written; power off about 5 s and on: the deskTop came back with the icon still selected, the file deleted, the clock right. With C= held: a fresh start (banner, drives mounted, file kept). Found on the way: (1) at power-on `/USB0` appears seconds after the C64 starts: `FindHome` made a second, empty home on SD; it now searches up to 10 s first. (2) The U64 keeps the REU on the board: after the power-off the old mount table still had its signature, with noise elsewhere and a noise bit as "unsaved changes", and was kept on every boot (no drives); `KeepDirty` now checks every entry. (3) `ClearTable` never cleared the table (`ldx #$9F` / `bpl`), and the paths of unused drives kept old REU contents, so the session's mounts never matched after a power cycle; both cleared now. (4) Right after power-on the Ultimate's clock reads 2025/01/11 until its network time: a year before 2026 is taken as not set, the session's time goes on, asked again each minute (`RtcCheck`). U64 firmware 3.15a has US daylight-saving dates for "Western Europe" (CEST until 1 November); fixed upstream (1541ultimate `cea55764`, issues #659/#660), not in 3.15a |
| Drive E with the deskTop (2026-10-30) | The deskTop showed drive A as "GEOULTRA SYSTEM" and asked for that disk: searching E's directory replaced `curDirHead`; now kept in REU bank 1 `$1800` meanwhile. GU Folder does not appear in the GEOS 2.0 deskTop's geos menu: traced in VICE, the deskTop never calls `FindFTypes` for desk accessories (at its start only once, for type SYSTEM; opening the geos menu calls no kernal routine); it lists the desk accessories of the open disk from its own directory reading. Left so (getting them in would mean adding drive E's files to every disk's directory, which the deskTop would then offer to copy, rename and delete): GeoUltra's own desktop will list drive E's desk accessories; meanwhile GU Folder can be copied to a disk (`build/tools/gufolder.cvt`). Applications that use `FindFTypes` (geoWrite) show it |
| DirMaster and native folders (2026-10-30) | DirMaster's DNP (folders TEST/INNER, a file) read by GeoUltra: entering, the file found, up and to the root. GeoUltra's folder with a file opened by DirMaster, Validate clean. Header byte `$26` (entry offset) is the same in both (offset of the type byte). DirMaster leaves `$04-$13` (name), `$24/$25` and "1H" empty; GeoUltra fills them (CMD layout); DirMaster shows our name bytes where the ID should be (cosmetic). Inside a DirMaster folder GeoUltra's disk name is empty (to take the entry's name then) |
| Turbo (2026-10-30) | Pass on the U64-II: after `TurboInit` the CPU reads `$D031` = `$8F`, and a 64 200-cycle loop (the method of the Ultimate library's `uii_turbo_probe_max`) took 16 raster lines three times: 64 MHz (48 MHz would be about 22, 1 MHz about 1000). Code injected through `appMain` runs with `$01` = `$30`: a measurement must switch I/O on itself (a first try waited on RAM at `$D012` and hung) |
| Write-back retry (2026-10-30) | Pass on the U64: drive B's image (a test copy) renamed over FTP, the drive changed (`GetDirHead`/`PutDirHead`): the write-back failed, the drive stayed marked changed and the write-back was scheduled again every 5 s; after renaming the image back it was written within the next retry (the flag cleared, the file's time updated) |
| DNP resizing (2026-11-04) | Pass on the U64 with copies of the applications DNP (36 tracks, data on tracks 1-29): `tracks=48` mounted with 5 116 of 12 288 blocks free, `tracks=30` with 508 of 7 680 (`CalcBlksFree`, as computed from the BAM), both flagged `F_RESIZED`; after a change each write-back wrote its image anew at its size (3 145 728 and 1 966 080 bytes; the originals in BACKUP), BAM header and free blocks agreeing and all 183 files byte-identical to the source; `tracks=20` on the 30-track image was refused (drive not mounted, file untouched) |
| GeoUltra Settings writing SETTINGS.INI (2026-11-12, step S1) | Pass on the U64 (tests/settings/s1u64.py, 6 checks): started from the desktop, two Desktop-page options clicked, Save wrote the file through SETTINGS.TMP with the two keys changed and every other line (a comment, [favourites]) byte for byte as before; OK went back to the desktop, which started with the chosen view. The user's SETTINGS.INI set aside and restored (compared) |
| Desktop regression after two panes and drag and drop (2026-11-12, build 47739f0) | Pass on the U64: d6u64 9 (mount and unmount through the desktop), d8u64 7 (copy, move, delete on the Ultimate, CVT paste), d10u64 14 (copy, move, delete on native drive C), d12u64 3 (Info on Ultimate files); the user's SETTINGS.INI kept and restored byte for byte, MOUNTS.INI unchanged. Two panes and drag and drop themselves: VICE (d13) and the user's hand tests |
| Refusing CONFIGURE (2026-10-30) | Pass on the U64 and in VICE: GEOS 2.0's CONFIGURE (it loads its own disk drivers over `$9000` and crashed GeoUltra) is stopped at the start of `LdApplic` (the GEOS 2.0 deskTop calls it directly, not through `GetFile`); the desktop is started anew and shows "Configure is not for GeoUltra" first. Returning to the deskTop instead gave "System error near $4D77", and showing the dialog before the restart also broke it: by the time it calls `LdApplic` the deskTop has dismantled part of itself |
| GEOS 2.0 system disk survey (2026-10-30, U64, the GEOS 2.0 deskTop) | PAINT DRIVERS and CONVERT V2.5 start and quit cleanly. RBOOT (BASIC type) leaves through `ToBasic`: the deskTop passes `LOAD"RBOOT",8`, which goes to the U64's real IEC drive 8 (not GeoUltra's REU drive A) and finds nothing; the session saved on the way out was resumed by a reboot. GEOS and GEOBOOT (also BASIC) take the same path. CONFIGURE: refused (above) |
| Writing to a native drive (2026-10-29, test copy of ramapps.DNP as drive B) | Pass: `SaveFile` of a 1000-byte file through GeoUltra's driver; after the write-back the image file on the stick has exactly the directory block, header, 4 data blocks and BAM block 1/5 changed, the entry and data read back from the file are right, the free count went down by 5; the backup was made in `GEOULTRA/BACKUP` first |
| SETTINGS.INI and the serial number per application (2026-10-29, a temporary SETTINGS.INI, removed again) | Pass: `serial=1234` sets the serial (geoWrite 2.1 then refuses: "Please reboot your system using the same GEOS disk"); with `protection=bypass` added, the same geoWrite 2.1 starts |
| GeoUltra cartridge boots its own kernal to the GEOS screen (phase 1 milestone) | Pass on the U64 and in VICE 3.10 |
| 1351 input driver with the U64's USB mouse emulation (Mouse Mode "Mouse", port 1) | Pass: smooth movement, clamped exactly to 0-319 / 0-199, button presses in `mouseData`, `MOUSE_BIT`/`INPUT_BIT` set |
| 1351 input driver with a real Commodore 1351 in port 1 | Pass: smooth movement, clamped to 0-319 / 0-199, button presses, no drift while the mouse lies still (15 s of identical samples) |
| Keyboard driver (matrix scan, repeat, queue, GEOS key codes) | Pass on the U64: letters, Shift, `C=` shortcuts (`$80` + key), F1/F7/F2, cursor keys, RETURN, DEL; repeat after holding; space with the 1351 in port 1 arrives as a key, not as a click |
| Processes and MainLoop dispatch | Pass in VICE (blinking process, injected mouse press reaches `otherPressVec`) |
| Printing the sample brochure from geoWrite 2.1 (the user's U64, 2026-11-25, after the fixes of that day: text past x 319 kept out of the printer driver, pictures at most 144 lines) | Pass: GU PDF A4 (5 pages right), GU Epson FX-80 (PNGs), make PostScript (ps2pdf: 5 pages right); before, the print hung on page 3 and the text after the first picture was garbled |
| The geos > GeoUltra submenu (the user's U64 and tests/desktop/d36u64.py, d37u64.py, 2026-11-25) | Pass: hibernate now, reboot (also with the .crt run from the file browser: GeoUltra restarts through its own ROM), reboot fresh, BASIC; two tasks back after hibernate now and a restart |
| Themes chosen in Settings, the blank rectangle when geoWrite scrolls up (the user's U64, 2026-11-21) | Pass |
| Settings > Drives > choose with a big folder (2026-12-09, #27) | Pass on the U64-II, firmware 3.15a (tests/settings/s11u64.py): a test folder of 140 images lists 128 entries (".." first), the last one "(more here, not shown)", reached with [+]; the note clicked twice does nothing. The Ultimate's FTP makes no file of 0 bytes (the test uses one-byte files) |
| SETTINGS.INI after a save cut short, empty, garbled or too long (2026-12-23, #92) | Pass on the U64-II (tests/settings/s12u64.py, 75 checks): SETTINGS.TMP put back as SETTINGS.INI, nothing of the user's own lines lost; Werner Weicht's own case not reproduced |
| A DNP drive with unsaved changes made larger while another drive has to move (2026-12-23, sweep 27) | Pass on the U64-II (tests/engine/resizemoveu64.py): no block of the other drive in its image; the build before had 16. With it resizeu64, backupu64, mntu64 and tasku64 pass |
| gush on the Ultimate (2026-12-23, #90) | Pass on the U64-II (tests/gush/gu64.py): the new resize message, growing on y; the last check (n: "disk full" said, not grown) read from the screen, its comparison corrected afterwards and not run again. `free` (#88) in VICE only |
| The write-back's scratch moved out of the screen's way (2026-12-23, #102) | Pass on the U64-II (tests/engine/backupu64.py, 11 checks); names up to the longest in VICE (tests/engine/wblong.py) |
| GeoUltra in German (2026-12-23, #33) | On the U64-II with `language=de`, `dates=dot`: desktop, menus, dialogues, Settings and gush (`gufetch`, `ifconfig`, `turbo`, a question with j/n/a) looked at on the screen; the full texts are checked in VICE (`make test-lang`) |
| The desktop's own buttons in German (2026-12-23, #33) | On the U64-II with build 815c338: Startbild, Pause and Schließen looked at on the screen; Ja für alle, Weiter and the clicks in VICE (tests/lang/buttons.py) |
| The sidebar's right-click menu (2026-12-23, #75) | On the U64-II: a DNP drive's items, info with the image's path, unmount with its question, mount selected; remove stick and an Ultimate root's own items only in VICE (its line planted) |

Still to check: on the C128, REU DMA from the external function ROM
(DMA reaches bank 0 RAM only, UCILIB manual) and the maximum C128
cartridge size on a U2+, plus the purpose of `$DF7E`.

## Applications tried (2026-10-29, VICE)

Every C64 application and desk accessory of the user's "GEOS64Unkeyed"
collection (unkeyed or de-protected versions, from the USB stick),
started with `GetFile` from drive B on GeoUltra (`apprun.py`), screen
after 10 s; failures compared with GEOS 2.0 in VICE (application disk in
drive 9). Only starting is tested here, not working with the program.

| Program (permanent name) | Kind | Disk | Result |
| --- | --- | --- | --- |
| grabber basic | APP | GeoBasic (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| basic       V1.0 | APP | GeoBasic (Unkeyed).D64 | stopped at once: calls `ClearRam` with I/O on, which GeoUltra had under I/O (fixed: routines placed as on GEOS 2.0); still no start dialog, not pursued (GeoBasic was never finished and is known to be buggy). 2026-12-12: it hung searching BitmapUp for GEOS 2.0's bytes to patch (#50); fixed, starts with its option box as on GEOS 2.0 (tests/desktop/d57.py) |
| geoClock-40 V1.1 | DA | GeoBasic (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| GEOMERGE    V1.0 | APP | GeoCalc (Unkeyed).D64 | GetFile error `$02`, the same on GEOS 2.0 |
| geoText     V1.0 | APP | GeoCalc (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Grabber     V2.0 | APP | GeoCalc (Unkeyed).D64 | refuses: "System unter Verwendung der ... GEOS-Diskette rebooten" (German version, keyed, not unkeyed) |
| TEXT GRABBER 2.0 | APP | GeoCalc (Unkeyed).D64 | crashed in code under I/O (fixed); now the same screen as on GEOS 2.0 |
| GEOLASER    V2.0 | APP | GeoCalc (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| geoWrite    V2.0 | APP | GeoCalc (Unkeyed).D64 | refuses: keyed to another serial (runs with `protection=bypass`) |
| WRITE 2 KEY V1.0 | DA | GeoCalc (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| GEOCHART    V1.0 | APP | GeoChart (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Text Mgr    V2.1 | DA | GeoChart (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Photo Mgr   V2.1 | DA | GeoChart (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| geoDex      V1.0 | DA | GeoDex (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| GEOMERGE    V2.0 | APP | GeoFile (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| GEOFONT     V2.0 | APP | GeoFont (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| GEOLABEL    V1.2 | APP | GeoLabel (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| geoPaint    V2.0 | APP | GeoPaint (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Geo_PxlPzzlrV1.0 | APP | GeoPaint (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| GeoReplicatrV2.0 | APP | GeoPaint (Unkeyed).D64 | "Cannot find printer driver": none on the disk (as expected) |
| GP_Viewer   V1.0 | DA | GeoPaint (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| GEOPRINT    V1.2 | APP | GeoPrint (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| geoSidPlayer  V1 | APP | GeoPrint (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| FontViewer  V1.0 | APP | GeoPrint (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| GEOS>PM/PS  V1.0 | DA | GeoPrint (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| geoProgPatchV2.0 | APP | GeoProgrammer Patch 2.1.D64 | dialog box with GEOS 128 position flags (`DOUBLE_W`) was drawn into the kernal; fixed to draw as GEOS 2.0 does (the box partly off to the side, as there) |
| geoPublish  V1.0 | APP | GeoPublish (Unkeyed).D64 | garbled screen (mosaic) - **the same on genuine GEOS 2.0** on the U64 (2026-10-29, this image as drive B, started with `GetFile` from the deskTop's MainLoop), so a defect of this unkeyed image, not of GeoUltra. Details: geoPublish patches the `OpenRecordFile` vector (+14, past `FindFile`) and fills `dirEntryBuf` from its own table at `$750F`, which nothing initialises; with zeros there it happens to start |
| GEOSPELL    V1.1 | APP | GeoSpell (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| geoWrite    V2.1 | APP | GeoWrite (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Linker .obj V1.0 | APP | GeoWrite (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Converter   V7.0 | APP | GeoWrite (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Calculator  V1.0 | DA | GEOS Applications (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| note pad    V2.0 | DA | GEOS Applications (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Word P W P  V1.0 | APP | GEOS Better Working Publisher Side 1 (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Photo Mgr   V1.3 | DA | GEOS Better Working Publisher Side 1 (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Calendar I  V1.2 | DA | GEOS Desk Pack Plus (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Blackjack   V1.2 | DA | GEOS Desk Pack Plus (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Icon Editor V2.0 | APP | GEOS Desk Pack Plus (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| geoDex      V2.0 | DA | GEOS Desk Pack Plus (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| geoDex      V2.1 | DA | DeskPack Plus D81 (2026-12-25, VICE) | starts since `$C2D7` returns on the C64; a name and first name typed |
| GeoDOS 64 V2.98 | app | gd64e298.d81 (2026-12-25, VICE) | its hardware test ends and its tools, drives and printer show since the ROM's KERNAL starts as on GEOS 2.0; nothing copied or converted with it |
| GeoDOS 64 V2.991 | app | gd64e2991.d81 (2027-01-01, VICE; by hand on the U64 and a C128) | starts, and leaves to the desktop (Beta 6 stopped there with an empty grey screen, as in #160; Beta 7 and later do not); nothing copied or converted with it. On a tester's C64 with an Ultimate II+L Beta 7 did not start it: not repeated here |
| LogiTron (DPT Logic V2.2) | DA | 4 games disks, 1 (2026-12-25, VICE) | starts since FillRam keeps X: the puzzle and its list |
| blackjack   V1.2 | DA | DeskPack Plus D81 (2026-12-25, VICE) | bet altered by keyboard and by icons, a hand played to its end (#9) |
| Photo Mgr   V2.0 | DA | GEOS Desk Pack Plus (Unkeyed).D64 | "This program can only run on a C128" (correct) |
| TEXT GRABBER 2.3 | APP | Write Utilities (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| GEOLASER    V2.1 | APP | Write Utilities (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| GEOMERGE    V2.1 | APP | Write Utilities (Unkeyed).D64 | starts (dialog, menu or window as expected) |
| Prfrnce Mgr V1.0 | DA | GEOS 64 v2.0 (UnKeyed).D64 | starts (dialog, menu or window as expected) |
| Pad Color Mgr  V | DA | GEOS 64 v2.0 (UnKeyed).D64 | starts (dialog, menu or window as expected) |
| Alarm clock V1.0 | DA | GEOS 64 v2.0 (UnKeyed).D64 | starts (dialog, menu or window as expected) |
| Paint Drvr  V1.0 | APP | GEOS 64 v2.0 (UnKeyed).D64 | starts (dialog, menu or window as expected) |
| CONVERT     V2.5 | APP | GEOS 64 v2.0 (UnKeyed).D64 | starts (dialog, menu or window as expected) |
| GEOSBUSTERS V4.0 | APP | GEOS Busters 4.0.D64 | asks for its own disk (correct) |
| geoMusic    V1.0 | APP | GeoMusic (Unkeyed).D64 | starts (dialog, menu or window as expected) |

