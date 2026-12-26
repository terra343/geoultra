# The mouse wheel (#69)

For Beta 6 when the user's test on the U64 is good, else Beta 7 (the user,
2026-12-26): GeoUltra's own lists (the desktop, Settings, the file boxes, also
when an old program opens them). gush keeps no lines that have left the
screen, so there is nothing to scroll back to yet. It can be switched off. Other
programs come after 1.0, one by one.

## The signal

A MicroMys, a MouSTer and the Ultimate 64's "Mouse + Wheel" mode (firmware
3.15a) send the same: a click pulls a line of control port 1 low for about
50 ms, bit 2 for up, bit 3 for down. The 1351's position and buttons stay as
they are. The keyboard scan skips a pass while a line of port 1 is low, so a
click types nothing.

## The way of a click

1. The mouse driver (`src/input/mouse1351.s`, `Right`) sees the line go low
   and sets the same bit, 2 or 3, of `guMouse2` (`$C0E6`).
2. MainLoop calls `WheelCheck` (filebox.s, in IOCODE; it goes on to
   `TaskCheck`): with a bit set, module 162 `OvWheel`.
3. `OvWheel` clears the bits. With a file list on the screen (`otherPressVec`
   is `GfPress`) that has arrows, module 161 makes the arrows' move, a row up
   or down.
4. Else a screen of GeoUltra's that wants the clicks gets them as a key,
   `KEY_WHEEL_UP` or `KEY_WHEEL_DOWN` ($FE, $FF): it has the two letters
   `WHEEL_MARK` right before its `keyVector` routine. So a dialog box, a name
   being typed and an old program (each with another routine there) get
   nothing, and there is no flag to clear. Nor does it count with a menu open.
5. The desktop (`Key`, `ListKey`) moves the rows by one and leaves the cursor.

6. Settings (`Wheel`) hands it to the pages with a list that scrolls, Serials
   and Drives, as a press; they and the scroll bar tell it by `keyData`
   (`WheelKeyed`, sbar.s).

Settings > Look > Pointer > Wheel, `wheel=off` in `[system]`: bit 4 of
`guMouse2` (`WHEEL_OFF`), set at the start (module 157) and by the page at once;
module 162 then drops the clicks.

There is no queue: clicks that come while a row is drawn count as one, so a
slow machine does not go on scrolling after the wheel has stopped.

## State (in main since 2026-12-26)

- Done: the driver, the file boxes, the desktop's list, Settings, the switch.
  Tests: `tests/drives/filebox.py`, `tests/desktop/d68.py`,
  `tests/settings/wheel.py`, `tests/desktop80/w3.py` (the lines of port 1 set by the emulator).
- Tried by the user on a U64-II with firmware 3.16 (2026-12-26): a MouSTer
  (firmware 3.23.5313) and "Mouse + Wheel", all good. The Ultimate sends as
  many clicks as its "Mouse Wheel Sensitivity" says (1-16, 8 by default), so
  that many rows; the MouSTer one.
- gush (Beta 7): a row of the lines kept a click (back.s; GUSH.md, "Scrolling
  back"). Not yet tried on real hardware.

## geoWrite (built 2026-12-26 for Beta 7)

geoWrite 2 has a process, every frame, that scrolls the text a line when the
pointer is at the screen's top (y 0) or bottom (y 199); the text cursor
keeps its place. (Read in mist64's reverse-engineered geoWrite 2.1,
https://github.com/mist64/geowrite, `mouseScrollingProcess`; behaviour only.)
So a click of the wheel can be handed over without a patch: `mouseYPos` 0 or
199 for the one pass of `RunProcesses` in which that process is due, then its
own value again. The process is blocked by geoWrite itself where scrolling
makes no sense, so its dialogues need no check.

Tried in VICE from outside (stops before and after `RunProcesses`): geoWrite
2.1 English and the German one, 12 clicks up and 12 down, a line each, the screen at the end as at
the start. geoWrite 1.1 has no such process: nothing happens, nothing breaks.

As built: `OvWheel` hands a click nobody took to `OvOldWheel` (module 123,
sysdrive.s, there for its room): only when the running program's permanent
name (`taskName`) starts with "geoWrite", so all its versions, the German one and
geoWrite 128 in 80 columns. It waits for the next interrupt (the process is due
then), puts `mouseYPos` at the edge and `mouseXPos` in the middle for one
`RunProcesses`, and puts them back; bit 7 of `mouseOn` is off meanwhile, so the
interrupt neither draws nor moves the pointer. One line a click, as in the lists.
Under an open menu nothing happens. Tests: `tests/apps/gwwheel.py` (German
geoWrite 2.1), `tests/uci/gwwheel128.py` (geoWrite 128). Not yet tried on real
hardware; its speed at 1 MHz neither.
