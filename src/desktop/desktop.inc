; GeoUltra Desktop: constants shared by its modules (code sweep
; 2026-11-11: one definition each instead of copies per file).

; GEOS jump table (and GeoUltra's extension table)
guExtTable      = $C0E4         ; GeoUltra: the extension table
guMouse2        = $C0E6         ; GeoUltra: the right mouse button (info.s)
guTaskBack      = $C0FF         ; GeoUltra: $80, back from another task (info.s)
guDrvFlags      = $C0E7         ; GeoUltra: drives A-D's flags (info.s)
F_WBFAIL        = $20           ; their "write-back did not finish" (drvflags.inc)
SetPattern      = $C139
GetScanLine     = $C13C
UseSystemFont   = $C14B
DoMenu          = $C151
MoveData        = $C17E
ReDoMenu        = $C193
GotoFirstMenu   = $C1BD
ToBasic         = $C241
GetCharWidth    = $C1C9
GetFile         = $C208
FindFTypes      = $C23B
EnterDeskTop    = $C22C
DoDlgBox        = $C256
OpenDisk        = $C2A1
SetDevice       = $C2B0
RstrFrmDialogue = $C2BF
StashRAM        = $C2C8
FetchRAM        = $C2CB
GetNextChar     = $C2A7
SwapRAM         = $C2CE

; 80 columns (COLS80 = 1: build/desktop80, the C128's; wide.s): the entries
; that take an x are wide.s's, which double it, and the pointer's x is in
; the layout's units.
.ifndef COLS80
COLS80          = 0
.endif
BTN_WIDE        = COLS80 * $80  ; a DBUSRICON's width: DOUBLE_B, as OK's own
.if COLS80
  .ifndef WIDE_SELF
        .global Rectangle, FrameRectangle, InvertRectangle, RecoverRectangle
        .global HorizontalLine, VerticalLine, BitmapUp, PutString, IsMseInRegion
        .global mouseUnits, PutChar, InSide
  .endif
.define mouseXPos mouseUnits
BOX_LEFT        = $8000         ; a dialog's own place: x doubled (DOUBLE_W),
BOX_RIGHT       = $A000         ; and one more (ADD1_W)
.else
Rectangle       = $C124
FrameRectangle  = $C127
InvertRectangle = $C12A
RecoverRectangle = $C12D
BitmapUp        = $C142
PutString       = $C148
PutChar         = $C145
IsMseInRegion   = $C2B3
HorizontalLine  = $C118
VerticalLine    = $C121
BOX_LEFT        = 0
BOX_RIGHT       = 0
.endif

; The file engine (docs/design/FILE_ENGINE.md): functions, flags, info block, kinds
NAME_SLASH      = $1F           ; in a path: a "/" of a name (engine.inc; #26)
FE_CD           = 11
FE_CLOSE        = 4
FE_COPY         = 5
FE_DELETE       = 7
FE_HOME         = 26
FE_MKIMG        = 24            ; (engine.inc: a new, empty disk image)
FE_REBOOT       = 28            ; (engine.inc: Y = 1 keeps the session)
FE_MKDIR        = 8
FE_MOUNT        = 17
FE_MOUNTINFO    = 23
FE_DRVSWAP      = 34            ; drive B and r0L swapped (kernal drvswap.s)
FE_DOCFOLD      = 42            ; the document's folder for the next start (kernal docfold.s)
FE_RMHIDDEN     = 43            ; FE_RMDIR with the Ultimate's hidden files in it (#53)
FE_RESIZE       = 44            ; a native drive at another size (0: to fit)
FE_MOVE         = 6
FE_OPEN         = 13
FE_INPUT        = 46            ; (engine.inc: the input driver, inputbox.s)
INPUT_OWN       = 3
INPUT_FILE      = $FE
INPUT_ASK       = $FF
FE_OPENDIR      = 2
FE_PWD          = 12
FE_READ         = 14
FE_READDIR      = 3
FE_RENAME       = 10
FE_RMDIR        = 9
FE_RUNSYS       = 22
FE_TASK         = 32            ; (engine.inc: the tasks, task.s)
FE_SPOOL        = 33            ; (engine.inc: the print queue, spool.s)
FE_SELECT       = 21
FE_RUNDOC       = 35            ; an application on E started with a document
FE_SERIALS      = 36            ; [serials]; r1 = 0: a refused class (serials.s)
FE_STAT         = 1
FE_VALIDATE     = 39            ; (engine.inc: a disk checked, its BAM anew)
FE_UMOUNT       = 18
FE_WRITE        = 15
FI_GTYPE        = 3
FI_KIND         = 0
FI_CBM          = 1             ; the CBM type byte (PRG: 2 in its low bits)
FO_READ         = 0
FO_WRITE        = 1
INFO_LEN        = 16            ; an info block (FE_STAT, FE_READDIR)
K_DRIVE         = 1
K_FOLDER        = 2
K_GEOS          = 3
K_UDIR          = 6
K_UFILE         = 5
FC_OVERWRITE    = $01
FE_ULTIMATE     = $4F           ; (an error: the Ultimate refused)
INSUFF_SPACE    = 3             ; the engine's errors errors.s words
WR_PR_ON        = $26           ; (src/inc/engine.inc)
FILE_EXISTS     = $40
DIR_NOT_EMPTY   = $41
FE_NOT_SUPPORTED = $4E
FE_NO_SLOT      = $50
FE_MOUNTED      = $51
FE_IN_TASK      = $52           ; (engine.inc: open in another task)
FE_NO_TASK      = $53           ; (engine.inc: no task slot free)
FE_HIDDEN       = $54           ; (engine.inc: the folder holds hidden files)
ERR_IMAGE       = $60           ; the desktop's own: a disk image onto A-D
ERR_REU         = $61           ; a disk image gone into: no room in the REU
ERR_INIMG       = $62           ; a program or document inside a disk image
ERR_PRINTER     = $63           ; (no error: a printer driver chosen)
                                ; refused (tree.s, errors.s)

; Layout (docs/design/DESKTOP.md, "Screen"), the entry name, dialogs, modifiers
BASELINE        = 7             ; a row's baseline below its top
LIST_LEFT       = 82
LIST_TOP        = 28            ; the list: rows of ROW_H pixels
MENU_BOTTOM     = 14
GEOS_R          = 99            ; the geos menu's right edge (at least: FitMenu)
SYS_L           = GEOS_R - 4    ; geos > GeoUltra: its left (theme.s Recover)
MOD_CBM         = 2
MOD_SHIFT       = 1
NAME_LEN        = 61            ; a long name and its zero (entryName)
PATH_Y          = 24            ; the path line's baseline
ROW_H           = 9
SCREEN_RIGHT    = 319
SIDE_RIGHT      = 79            ; the sidebar: x 0-79
STRIP_LEFT      = 312           ; the scroll strip: x 312-319

; GEOS's date and time (year in geos.inc)
month           = $8517
day             = $8518
hour            = $8519
minutes         = $851A
GU_CLOCK_FRESH  = $C0FB         ; the kernal's info block: the clock fresh
                                ; from the Ultimate's (inifile.s ClockAdjust)
FE_SETTIME      = 27

; The icons (icons.s)
IC_FOLDER       = 0
IC_APP          = 1
IC_DOC          = 2
IC_DA           = 3
IC_FONT         = 4
IC_IMAGE        = 5
IC_FILE         = 6
IC_DRIVE        = 7
IC_RAM          = 8
IC_USB          = 9
IC_SD           = 10
IC_ARROW        = 11
IC_EJECT80      = IC_ARROW + 1  ; (80 columns: mkicons80.py)
IC_UP           = 12
IC_DOWN         = 13

; More file engine functions
FE_DF           = 16
DrawPoint       = $C133

; Theme styles (theme.s; the mock-up's buttons in order, 0 the first)
THEMES_N        = 7             ; built-in themes
ST_CLOCK        = 1             ; menubar: 0 plain
ST_NARROW       = 1             ; sidebar: 0 wide
ST_UNDERLINED   = 2             ; headings: 0 inverted, 1 band
ST_PLAIN        = 3
ST_SOLID        = 1             ; titlebar: 0 stripes
ST_LINE         = 2
ST_NONE         = 3
ST_BAR          = 1             ; selection: 0 invert
ST_FRAME        = 2
ST_MARK         = 1             ; cursor: 0 dotted, 2 underline
ST_THIN         = 1             ; scrollbar: 0 arrows
ST_OFF          = 1             ; icons, status: 0 on

; A row of the list as drawn (list.s RowLook, rowLook)
LOOK_SEL        = 1             ; selected
LOOK_CUR        = 2             ; the cursor's row
STATUS_OTHER    = $FF           ; selShown+1: another text on the status line
ICON_CELL_H     = 32            ; the icon view's cell in 40 columns (iconview.s)
ROW_LOOKS       = 32            ; (more rows, or icon cells, 6 x 5, than fit)

; The view (theme.s viewMode) and the clock (clockMode)
THM_STYLES      = 11            ; a theme record: style bytes, then colour
THM_LEN         = 23            ; bytes (theme.s's record, themefile.s's)
ITYPES_N        = 6             ; the icon colours by type after it
ITYPE_NONE      = $FF           ; (themedef.inc: not set)
BIG_BANK        = 6             ; the icon view's generic icons in the REU
BIG_PAGE        = $FE           ; (tooldraw.s puts them, iconview.s reads;
                                ; after the icon cache, iconview.s)
CTX_N           = 15            ; the context menu's items (ctxmenu.s):
                                ; open, open in new task, copy, cut,
                                ; paste, rename, delete,
                                ; info, favourite, new folder, copy and move
                                ; to the other pane (the submenu "other
                                ; pane >"), then "disk >"'s: validate, fit
                                ; to files, size... (list.s CtxDo)
PANE_ITEM       = 10            ; "other pane >"'s first (copy to other)
DISK_ITEM       = 12            ; "disk >"'s first (validate)
; The sidebar's menu (ctxmenu.s SidePop; #75): its actions, in the order
; of side.s SideDo and ctxmenu.s SideTexts
SA_OPEN         = 0
SA_OTHER        = 1             ; open in the other pane
SA_DROP         = 2             ; remove from the list
SA_UP           = 3
SA_DOWN         = 4
SA_GOTO         = 5             ; a recent document's folder
SA_CLEAR        = 6             ; the recent list emptied
SA_VALIDATE     = 7
SA_UNMOUNT      = 8
SA_MOUNT        = 9             ; the disk image under the cursor, here
SA_FIT          = 10
SA_SIZE         = 11
SA_STICK        = 12            ; remove stick
SA_INFO         = 13            ; a drive's image, its size and free space
SA_N            = 14
CODE_FAV        = $80           ; sidebar codes: favourites (CODE_REC below)
APP_SPARE       = $7F40         ; GEOS leaves $7F40-$7FFF to the application
                                ; (above the background screen, $6000-$7F3F);
                                ; nothing else in the desktop or the kernal
                                ; uses it (2026-12-17, overlay 7 full):
                                ; Info's and Validate's lines (infobox.s),
DISK_PATH       = APP_SPARE     ; and between the context menu and the
                                ; resize (resize.s) "/x", the drive "disk
                                ; >" is for, then a 64-byte buffer; also a
                                ; paste's full drive (tree.s Grow). No owner
                                ; flag: each user holds it only within one
                                ; action (a box open, a menu item's run, one
                                ; paste), and actions do not nest; a new
                                ; user must keep to that (sweep, 2026-12-19)
.if COLS80                      ; two panes: x 64-191 and 192-319, beside the
PANE_LEFT       = 64            ; sidebar at its narrow width
PANE_W          = 128
.else
PANE_LEFT       = 0             ; two panes: x 0-159 and 160-319 (panes.s,
PANE_W          = 160           ; listin.s's letters), no sidebar
.endif
.if COLS80                      ; the list with the information panel beside it
VIEW_PANEL      = VIEW_LIST     ; (in 80 columns the plain list's place; with
PANEL_STRIP     = 224           ; two panes: the plain list): its strip, the
PANE_SIZE_ROOM  = 26            ; (two panes: the sizes' room)
PANEL_LEFT      = 232           ; panel's line and how far the size and date
PANEL_SHIFT     = 60            ; columns are to the left of the wide list's
.endif
; COLS_Q: Z set when the list has columns (size, date). Destroys A.
.macro  COLS_Q
.if COLS80
        lda noCols
.else
        lda viewMode
        cmp #VIEW_DETAILED
.endif
.endmacro
; NOSIDE_BNE: to `there` when there is no sidebar (two panes in 40 columns).
.macro  NOSIDE_BNE there
.if COLS80 = 0
        lda panes
        bne there
.endif
.endmacro
PANE_BANK       = 5             ; the other pane's state (list.s SwapPane):
PANE_PAGE       = $FC           ; after the clipboard (actions.s), 4 pages
PREF_COPY       = $03           ; deskPrefs (side.s; SETTINGS.INI [desktop],
COPY_ASK        = 0             ; the user, 2026-11-12, after GeoDesk64):
COPY_REPLACE    = 1             ; copy= what an existing file at the
COPY_SKIP       = 2             ; target gets (tree.s CopyFile)
COPY_NEWER      = 3
PREF_NOASK      = $04           ; delete=now: no question first (actions.s)
PREF_PLAIN      = $08           ; iconcolours=off: no icon colours by type
                                ; (iconview.s; the user, 2026-11-14)
ENTRY_MAX       = 1024          ; a pane's entries (list.s: two REU banks)
SEL_LEN         = ENTRY_MAX / 8 ; the selection's bytes
DROP_OTHER_COPY = 2             ; a drop (listin.s -> desktop.s DropDo; 0
                                ; none): into the other pane, or into the
DROP_PATH_COPY  = 4             ; folder dropPath; + 1: moved (bit 0)
DROP_TRASH      = 6             ; onto the toolbar's delete button: deleted
APPS_ROOT       = 255           ; path + APPS_ROOT: not 0: the list came here through "Programs",
                                ; and that is the length of apps/'s path: no ".." there
                                ; (open.s TopHere, Into; kept with the path in
                                ; the history and in the other pane)
CODE_APPS       = 'z'           ; sidebar code: "Programs" (apps.s); from 'e' on and
                                ; below $80 a code has no eject icon
CODE_REC        = $90           ; sidebar codes: favourites $80 + the slot,
                                ; recent documents CODE_REC + the slot
TB_TWO          = 0             ; the toolbar (tbMode): two lines, 16 px,
TB_ONE          = 1             ; one line, 8 px,
TB_OFF          = 2             ; none
TB_Y            = MENU_BOTTOM + 2 ; the toolbar's first pixel row (16)
TB_BUTTONS      = 17            ; (toolbar.s, tooldraw.s)
VIEW_LIST       = 0
VIEW_ICONS      = 1
VIEW_DETAILED   = 2
THEME_VIEW      = VIEW_LIST + COLS80 * (VIEW_DETAILED - VIEW_LIST)
                                ; a theme without columns= (80 columns: the
                                ; wide list, the user, 2026-12-24)
SORT_REV        = $80           ; sortMode: the order reversed (sort=-date;
SORT_KEYS       = $7F           ; the user, 2026-11-13), the rest the key
SORT_DATE       = 1             ; (0 name, 3 type)
SORT_SIZE       = 2
SORT_TYPE       = 3
SORT_OFF        = 4             ; the disk's own order (sort=off, #54)
.if COLS80                      ; the wide list (units of two pixels): name,
COL_NAME_END    = 162           ; type, size, date, time (wide.s)
COL_TYPE        = 165
COL_TYPE_END    = 217
COL_SIZE        = 240
COL_DATE        = 246
COL_TIME        = 282
.else
COL_NAME_END    = 202           ; names are clipped here
COL_SIZE        = 246           ; the detailed view (list.s): sizes end
COL_DATE        = 254           ; here, dates start here (their headings
                                ; on the path line: a click sorts, listin.s)
.endif
KINDS_N         = 7             ; FE_STAT's kinds: 0 root, 1 drive, 2 folder, 3 GEOS file,
                                ; ... (infobox.s: their texts from T_KIND_ROOT)
GTYPES_N        = 16            ; the GEOS file types (HG2G: 0 non-GEOS ... 15 INPUT_128)
ARROW_ROOM      = 10            ; one list: the sort arrow's room at the
                                ; path line's right end (list.s, listin.s)
CLOCK_ON        = 0             ; clockMode (12 or 24 hours: guHours)
CLOCK_OFF       = 1
FI_SIZE         = 4             ; 4 bytes: blocks (GEOS drives), bytes (Ultimate)
FI_DATE         = 8             ; year, month, day, hour, minute (GEOS files)
K_CBM           = 4

; The sidebar's lists and the INI files (side.s, inifile.s)
LIST_MAX        = 4             ; favourites, recent documents, [desktop] lines
PATH_LEN        = 63            ; a path and its zero (entryName's size:
                                ; SidePress shows one in the question)
TEXT_MAX        = 2048          ; an INI file's bytes, at most (3072 until
                                ; 2026-11-13: 1 KB back for the core; the
                                ; files are far smaller; settings.inc INI_MAX,
                                ; gush sysset.s the same)
L_FAV           = 0             ; the lists ("which")
L_REC           = 1
ROOTS_SEEN      = %11           ; rootsSeen (theme.s): these bits
L_DESK          = 2             ; SETTINGS.INI's [desktop] lines
WANT_LEN        = 16            ; the theme's name a [desktop] line names
OPEN_MOUNT      = $80           ; openReq: mount the cursor's disk image
                                ; (listin.s IconHit -> desktop.s OpenReq)

; The release (the Makefile's VERSION_MAJOR, _MINOR, _PATCH, given to the
; desktop's assembly): SETTINGS.INI's [system] version= (inifile.s
; VerCheck) and the update note (note.s). Issue #24.
.define VERSION_TEXT .sprintf("%d.%d.%d", VERSION_MAJOR, VERSION_MINOR, VERSION_PATCH)
VER_MAX         = 15            ; an older version= kept, at most (desktop.s
                                ; oldVer: VER_MAX + 1; inifile.s VerCheck, note.s)

PHRASE_LINE     = 40            ; list.s PhraseTo: a line's bytes

; Picture place, number: the button picture PIC_... (lang/texts.txt) in the
; language in use to place (PIC_ROOM bytes; errors.s TextR0). Before each
; dialogue: a fresh overlay has the places empty. Destroys A, X, Y, r0, r2L.
.macro Picture place, number
        lda #<(place)
        sta r0L
        lda #>(place)
        sta r0H
        lda #<(number)
        ldx #>(number)
        ldy #PIC_ROOM
        jsr TextR0
.endmacro

; desktop.s's desk accessories in the geos menu (daNames)
DA_MAX          = 8
DA_NAME_LEN     = 17            ; a GEOS name and its zero

; The C128's screen in use (geos.inc has them for MACHINE = 128)
graphMode       = $3F
GR_80           = $80           ; its bit: 80 columns
