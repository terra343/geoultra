; GeoUltra Settings: constants shared by its modules (docs/design/SETTINGS.md).

; GEOS jump table (and GeoUltra's extension table)
; 80 columns (COLS80 = 1: build/settings80, the C128's; wide.s):
; the calls that take an x are wide.s's; every x in the sources is in the
; units of the 40-column layout, the pointer's too.
.ifndef COLS80
COLS80          = 0
.endif
.if COLS80
  .ifndef WIDE_SELF
        .global HorizontalLine, VerticalLine, Rectangle, FrameRectangle
        .global InvertRectangle, RecoverRectangle, IsMseInRegion, BitmapUp, PutChar, PutString
        .global mouseUnits
  .endif
.define mouseXPos mouseUnits
.else
HorizontalLine  = $C118
VerticalLine    = $C121
Rectangle       = $C124
FrameRectangle  = $C127
InvertRectangle = $C12A
RecoverRectangle = $C12D
IsMseInRegion   = $C2B3
BitmapUp        = $C142
PutChar         = $C145
PutString       = $C148
.endif
guExtTable      = $C0E4         ; GeoUltra: the extension table
SetPattern      = $C139
UseSystemFont   = $C14B
DoIcons         = $C15A
GetCharWidth    = $C1C9
EnterDeskTop    = $C22C
DoDlgBox        = $C256
FindFile        = $C20B
OpenDisk        = $C2A1
StashRAM        = $C2C8
FetchRAM        = $C2CB

; The folder browsers' list (pdrives.s, pstart.s; the buffers kinds and
; names in the core, settings.s): at most NAMES_MAX entries of NAME_LEN
; bytes, ".." and a "more" note included (#27: was 24).
.if COLS80
NAMES_MAX       = 96            ; (the core's room for wide.s)
.else
NAMES_MAX       = 128
.endif
NAME_LEN        = 48

FE_ENTRY        = 30            ; the file engine: guExtTable + 30
TXT_LN_4_Y      = 64            ; a dialog's fourth text line (16 to 80 in steps of 16)

; The screen (docs/design/SETTINGS.md, "Decisions": a side list of pages, the
; page on the right, OK, Cancel and Save at the bottom)
TITLE_Y         = 11            ; the title's baseline (the bar: y 0-15)
TITLE_LINE      = 15            ; the line under it
SIDE_W          = 80            ; the side list: x 0-79
SIDE_LINE       = 82            ; the line between list and page
SIDE_TOP        = 16            ; the first page name's row top (rows on
SIDE_ROW        = 16            ; whole cards: the mark's colours; from 16
                                ; since 2026-11-19: ten pages to the button
                                ; line, 176)
PAGE_LEFT       = 90            ; the page: x 90-319
PAGE_WIDTH      = SCREEN_RIGHT - PAGE_LEFT - 3 ; a page's note, at most
PAGE_TOP        = 16            ; y 16 to PAGE_BOTTOM
PAGE_BOTTOM     = 171
PAGE_CLEAR      = BUTTON_LINE - 1 ; DrawPage clears to here: a page may draw a
                                ; little below PAGE_BOTTOM (the REU page's
                                ; second steppers reach y 173; #35)
BUTTON_LINE     = 176           ; the line above the buttons (the buttons'
                                ; strip: card rows 22-24)
BUTTON_Y        = 180           ; the buttons' top
SCREEN_RIGHT    = 319           ; the page's right edge
.if COLS80
FULL_RIGHT      = 426           ; and the screen's: beside the page the help
.else                           ; (help.s)
FULL_RIGHT      = SCREEN_RIGHT
.endif
SCALE_PAGE      = 0             ; wide.s: 3 pixels for 2 units; 2 for 1 from
SCALE_CELLS     = 1             ; the page's left edge on (pages with colour
SCALE_BOX       = 2             ; cells: Theme, REU); 2 for 1 (a dialogue)
PAGE_CARD       = PAGE_LEFT / 8 ; the page's first card (11: x 88)
PAGES_N         = 14            ; Theme, Desktop, System, Time, Drives,
                                ; REU, Pointer, Start, Printing, Serials,
                                ; Compatibility, Language, Tasks (PAGE_*;
                                ; the user, 2026-11-12: Time its own page;
                                ; 2026-11-19: Serials; 2026-12-10:
                                ; Compatibility and Language; 2026-12-13:
                                ; Tasks)
GROUPS_N        = 5             ; the side list: groups of pages, each
                                ; page a tab in the title bar (the user,
                                ; 2026-12-10: Look, System, Storage,
                                ; Printing, Programs; settings.s Groups)
GROUPS_MAX      = 10            ; the side list's room
TABS_MAX        = 4             ; a group's pages, at most (the bar's room:
                                ; System's four take about 190 of 228 pixels)
        .assert GROUPS_N <= GROUPS_MAX, error, "settings.inc: more groups than the side list holds"
        .assert SIDE_TOP + GROUPS_MAX * SIDE_ROW <= BUTTON_LINE, error, "settings.inc: the side list into the buttons"
PAGE_THEME      = 0
PAGE_DESKTOP    = 1
PAGE_SYSTEM     = 2
PAGE_TIME       = 3
PAGE_DRIVES     = 4
PAGE_REU        = 5
PAGE_POINTER    = 6
PAGE_START      = 7             ; auto-exec files at the cold start (pstart.s)
PAGE_PRINT      = 8             ; the printer (pprint.s)
PAGE_SERIALS    = 9             ; serial numbers (pser.s)
PAGE_COMPAT     = 10            ; old programs: year 2000, backup, bypass
                                ; (pcompat.s)
PAGE_LANG       = 11            ; the programs' character set, later the
                                ; screens' language (#33; pcompat.s)
PAGE_TASKS      = 12            ; task slots, their own REU, a program's
                                ; REU at most (preu.s)
PAGE_BOXES      = 13            ; programs' file boxes (pdesk.s; #62)

; The INI text (src/inc/ini.inc): SETTINGS.INI whole, at most 2048 bytes
; as the desktop and gush read it
INI_MAX         = 2048          ; (as the desktop's TEXT_MAX; 3072 until 2026-11-13)
THEME_MAX       = 1024          ; a theme file (the desktop's FILE_MAX)
THEME_NAME      = 16            ; a theme's name and its zero
THEMES_MAX      = 10            ; theme files listed (as the desktop's menu)

; A theme's line (chrome.s ReadLine)
VAL_MAX         = 60            ; a line's value, at most
DEF_INK         = 11            ; a missing line: dark grey on light grey
DEF_PAPER       = 15

NOTE_MORE       = $8000         ; widgets.s Notes: the next text goes on with this one
