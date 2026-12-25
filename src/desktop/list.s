; GeoUltra Desktop: the list (docs/design/DESKTOP.md). A folder's
; entries are read once (FE_OPENDIR, FE_READDIR) into an entry table in
; the application's REU, ENTRY_SIZE bytes each from bank ENTRY_BANK on
; (up to ENTRY_MAX), in directory order; the list area shows `rows`
; of them from `top`, with a scroll strip at the right edge, drawn in
; the theme's look (theme.s: title bar, icons, selection and
; cursor styles, the status line). The selection
; is a bit per entry (`sel`), the cursor (`cur`) the entry the keys move.
; Mouse: a click selects the entry under it alone, SHIFT+click the range
; from the cursor, C=+click toggles it; in the strip, its arrows a line,
; above or below its thumb a page. Keys: cursor up and down move the cursor (the
; selection follows), with C= held they extend the selection (on the
; C64 cursor up is SHIFT + CRSR DOWN, so SHIFT cannot extend), HOME to
; the first entry. Own design and code.

        .include "geos.inc"
        .include "desktop.inc"

        .import FileEngine, Open, OpenTask, Mount, IsImage, MountIcon
        .import IconUp, IconFor, TextWidth, Paint, PaintList, px0, px1, py0, py1, pcol
        .import tTitle, tIcons, tSel, tCur, tScroll, tStatus, cSel, cAccentP
        .import listL, iconCard, nameX, pathY, listTop, rowH, rows, bottom
.if COLS80
        .import WideStrip, WideCols, WideHeads
        .export StripByte, HeadBold
.endif
        .import stY0, stY1, trackTop, trackBot, trackH, viewMode
        .export ListRead, ListDraw, path, count
        .export TaskPress, Status
        .export RowY, RowBox, RowBase, ry
        .export entryInfo, entryName, cur, top, sel, IsSelected, Fetch
        .export Modifiers, mods, IsDotDot, row, RowEntry, path
        .export EntryR0, EntryBack, EscCh
        .import lettersDue
        .import IconsForget, DrawCell, CellAt, step, tbMode, stripL, listR, paneR
        .import panes, paneDim
.if COLS80
        .import active, statR, colShift, noCols, panelDue, PaneSize
        .export SizeText, RightAtSize
STAT_R          = statR         ; the status line's right edge
.else
STAT_R          = paneR
.endif
PANE_DIV        = PANE_LEFT + PANE_W - 1          ; two panes: the line between them
        .import SideAt, SideMenu
        .export Frame, Place, SortNow, sortPending, RightPress, SwapPane
        .export PaneInit, FreeRead, PutWhole, FullSpan
        .export EntryUnder, pick, last, Modifiers, mods, ClearSel, Select
        .export DrawRow, Status
        .export NameClip, RowLook, rowLook, RowTexts, Rows, Strip, listSeen, shownTop, selShown, SelCount
        .import ListShow, Icons
        .export freeOK, freeVal, freeMB, ListAgain, keepList
        .import wbShown
        .export TaskOrMount, ListRCard
        .export ThumbRows, SortArrow
        .import sortMode, boldOn
        .import Popup, Info, Validate, Copy, Cut, Paste, Rename, Delete, NewFolder, FavAdd, FontAct, MakePS
        .import ResizeFit, ResizeSize
        .import CopyOther, MoveOther
        .import SortList
        .import topY, titleEnd
        .export ProgressBlock, progN, progTotal, Phrase, Phrase0, PhraseTo, TextAt, LetterAt, textAt4, num1, num2, Dec16, stBuf, progLen, StatusShow
        .import TextNo, textBuf
        .import DateText, DateEnd, dDay, dMon, dYear, dateBuf   ; (dates.s)
        .include "texts.inc"
        .import Busy, Idle, IdleKeep
        .import text            ; (side.s's INI text, PathPress's path: not
                                ; in use while a folder is entered)
cutPath = text

; The list's right edge (the strip from STRIP_LEFT), the status line
LIST_RIGHT      = STRIP_LEFT - 3
STATUS_Y        = 192
FREE_PRE_MAX    = 5             ; "USB0" and ":"
PHRASE_NAME     = 20            ; Phrase: a name's characters, at most
TASK_GAP        = 3             ; spaces after "2 tasks"
ST_BUF_LEN      = 80            ; stBuf: a status line in any language, its
                                ; zero (Phrase stops there)
R_LEN           = 32            ; r0-r15
RAM_ALL         = $30
ARROW_DROP      = 5             ; the sort arrow's top above the baseline

; The entry table
ENTRY_SIZE      = 128           ; info (16), long name (61), spare
ENTRY_BANK      = 1             ; pane 1: banks 1-2 of the application's REU,
ENTRY_BANK2     = 3             ; pane 2: banks 3-4 (two panes, DESKTOP.md)
ENTRY_LEN       = INFO_LEN + NAME_LEN
COUNT_EVERY     = 32            ; ReadList: the count's step (a power of 2)

; CIA 1 for SHIFT and C= at a click (the keyboard matrix, as gush reads
; CTRL)
CIA1_PA         = $DC00
CIA1_PB         = $DC01
CPU_PORT        = $01
RAM_IO          = $35

        .segment "CODE"

; ListRead: the current folder (FE_PWD to path) read into the entry
; table; count entries, top, cur 0, nothing selected. Below "/" the
; first entry is "..", a folder (Open goes up; the actions leave it out,
; IsDotDot). Then its free space for the status line (FreeRead).
ListRead:
        jsr Busy                ; (icons.s: the hourglass meanwhile)
        jsr IconsForget         ; (iconview.s: a new folder, new icons)
        jsr ReadList
        jsr FreeRead
        lda count+1             ; two entries or more: to be sorted
        bne :+                  ; (SortNow, from MainLoop: ListRead is
        lda count               ; also called from overlays, the sort is
        cmp #2                  ; one)
        bcc :++
:       inc sortPending
        jmp IdleKeep            ; (the hourglass until SortNow has drawn it)
:       jmp Idle

; ListAgain (DrawRest, DrawPanes: the active pane's list): ListRead, or
; after TwoPanes (keepList) only what it does to a list that is in
; memory, read and sorted: at 1 MHz about 35 frames less (#12).
ListAgain:
        lsr keepList            ; (only ever 1: C, and cleared)
        bcc ListRead
        jsr IconsForget
        ; (falls into FromTop)

; FromTop: the list from its first entry, nothing selected, to be drawn
; whole. Destroys A, X, Y as ClearSel.
FromTop:
        lda #0
        sta top
        sta top+1
        sta cur
        sta cur+1
        sta listSeen
        jmp ClearSel

; FontsEntry (ReadList, ".." placed): in drive E's root ("/e"), when the
; file engine has /f (the system fonts, FONTS.DNP), an entry "installed
; fonts" of kind K_DRIVE after "..": Open goes to /f (open.s), the sort
; keeps it with ".." (sort.s). The user's choice, 2026-11-19.
FontsEntry:
        lda path + 1
        cmp #'e'
        bne @end
        lda path + 2
        bne @end
        lda #<FPath             ; is there a /f?
        sta r0L
        lda #>FPath
        sta r0H
        lda #<entryInfo
        sta r1L
        lda #>entryInfo
        sta r1H
        lda #0
        sta r2L
        sta r2H
        lda #FE_STAT
        jsr FileEngine
        txa
        bne @end
        ldx #INFO_LEN - 1
        lda #0
@info:  sta entryInfo,x
        dex
        bpl @info
        lda #K_DRIVE
        sta entryInfo + FI_KIND
        lda #T_INSTALLED_FONTS  ; "installed fonts"
        ldx #0
        jsr TextNo              ; (to textBuf)
        ldx #$FF
@name:  inx
        lda textBuf,x
        sta entryName,x
        bne @name
        lda count
        ldx count+1
        jsr Place
        jsr StashRAM
        inc count
@end:   rts

FPath:          .byte "/f", 0

; SortNow (theme.s, ClockTick, from MainLoop: the list marked by
; ListRead): sorted (sort.s, overlay 6), then drawn.
SortNow:
        lda #0
        sta sortPending
        jsr Busy
        jsr SortList
        jsr ListDraw
        jmp Idle                ; (and ListRead's hourglass, IdleKeep)
ReadList:
        lda #<path
        sta r0L
        lda #>path
        sta r0H
        lda #FE_PWD
        jsr FileEngine          ; (an error left: path keeps the folder it
        lda #0                  ; held, which the listing below then reads)
        sta count
        sta count+1
        jsr FromTop
        lda path + 1            ; below "/": ".." first
        beq @read
        ldx #INFO_LEN - 1
        lda #0
@info:  sta entryInfo,x
        dex
        bpl @info
        lda #K_FOLDER
        sta entryInfo + FI_KIND
        lda #'.'
        sta entryName
        sta entryName + 1
        lda #0
        sta entryName + 2
        tax
        jsr Place
        jsr StashRAM
        inc count
        jsr FontsEntry          ; (drive E's root: "installed fonts")
@read:  lda #<path
        sta r0L
        lda #>path
        sta r0H
        lda #FE_OPENDIR
        jsr FileEngine
        sta handle
        txa
        bne @end
@entry: lda count+1             ; (the table full: the rest left out)
        cmp #>ENTRY_MAX
        bcs @close
        lda #<entryInfo
        sta r1L
        lda #>entryInfo
        sta r1H
        lda #<entryName
        sta r2L
        lda #>entryName
        sta r2H
        lda #0
        sta r3L
        sta r3H
        ldy handle
        lda #FE_READDIR
        jsr FileEngine
        txa
        bne @close
        lda count
        ldx count+1
        jsr Place
        jsr StashRAM
        inc count
        bne :+
        inc count+1
:       lda count               ; every 32 entries: "reading... 340" on
        and #COUNT_EVERY - 1    ; the status line (#65; a small folder
        bne @entry              ; shows nothing; the file boxes' wording,
        lda tStatus             ; kernal dialog.s); the status line
        bne @entry              ; switched off: not drawn
        lda count
        sta num1
        lda count+1
        sta num1+1
        lda #T_STAT_READING
        jsr Phrase0
        jsr StatusShow          ; (r0-r4 and A, X, Y: set again above)
        jmp @entry
@close: ldy handle
        lda #FE_CLOSE
        jsr FileEngine
@end:   rts

; Fetch: entry A/X (low, high) into entryInfo and entryName.
Fetch:  jsr Place
        jmp FetchRAM

; Place: r0-r3 for entry A/X (low, high): entryInfo <-> its place in the
; REU (bank ENTRY_BANK + n / 512, (n mod 512) * 128).
Place:  sta r1H                 ; n * 128: low byte (n & 1) << 7, high
        txa                     ; byte (n >> 1) & $FF
        lsr a                   ; (n / 512 = high byte / 2)
        sta r3L
        lda r1H
        ror a
        sta r1H                 ; (bits 1-8 of n: the page)
        lda #0
        ror a
        sta r1L                 ; (bit 0 of n: $80 or 0)
        lda r3L                 ; bank: the pane's first + n / 512
        clc
        adc entryBank
        sta r3L
        lda #<entryInfo
        sta r0L
        lda #>entryInfo
        sta r0H
        lda #ENTRY_LEN
        sta r2L
        lda #0
        sta r2H
        rts

; ListDraw: the list area in the theme's look: the title bar, the path
; line, the rows from top (icon, name, selection, cursor), the scroll
; strip and the status line.
ListDraw:
        lda sortPending         ; (to be sorted: drawn once it is, SortNow)
        beq :+
        rts
:       jsr AlignTop            ; (the icon view: a whole row of cells)
        jsr PaintList           ; (its colours, and the bitmap cleared)
        jsr Title
        jsr NameClip
        lda listL               ; the path line, a line under it
        clc
        adc #4
        sta textX
        lda panes               ; one list: the sort arrow at the line's
        bne :+                  ; right end (two panes: in the letters,
        COLS_Q                  ; listin.s), the path clipped before it
                                ; (detailed: clipped before the columns)
        beq :+
        lda listR
        sec
        sbc #ARROW_ROOM
        sta textClip
        lda listR+1
        sbc #0
        sta textClip+1
:       lda #<path
        ldx #>path
        ldy pathY
        jsr Text
        jsr NameClip
        jsr PaneMark            ; (two panes: the active one's path line)
        jsr Header
        lda panes
        bne :+
        lda listR
        sec
        sbc #ARROW_ROOM - 2
        sta r11L
        lda listR+1
        sbc #0
        sta r11H
        jsr SortArrow
:
        lda pathY               ; (to the frame's right edge: the scroll
        clc                     ; strip starts below it)
        adc #2
        sta r11L
        jsr ListSpan
        lda paneR
        sta r4L
        lda paneR+1
        sta r4H
        lda #$FF
        jsr HorizontalLine
        jsr Rows
        jsr Strip
        jsr Status
        lda #1                  ; (listshow.s: from here on only what
        sta listSeen            ; changes needs drawing)
.if COLS80
        sta panelDue            ; (wide.s: the panel too)
.endif
        ; (falls into Frame)

; Frame (ListDraw; desktop.s, SideRedraw): the lines that box the
; desktop's areas (the user, 2026-11-11): the screen's left and right
; edges from under the menu bar's line to the bottom, the line above the
; status line, and the line under the toolbar (none when it is off: the
; menu bar's line is the top then). With the sidebar's line they frame
; the toolbar, the sidebar and the list. Drawn again after each of them,
; as their clearing takes the lines away. Destroys A, X, Y, r3, r4, r11.
Frame:  lda #0
        jsr Edge
        lda #<SCREEN_RIGHT
        ldx #>SCREEN_RIGHT
        jsr Edge2
        lda panes               ; two panes: the line between them (from
        beq :+                  ; the panes' top, under the toolbar)
        lda #PANE_DIV
        sta r4L
        lda #0
        sta r4H
        lda topY
        sta r3L
        lda bottom
        sta r3H
        lda #$FF
        jsr VerticalLine
:
        lda bottom
        jsr Across
        lda tbMode
        cmp #TB_OFF
        beq @end
        ldx topY
        dex
        txa
        jmp Across
@end:   rts

; Edge, Edge2: a line at x A (Edge2: A/X) from under the menu bar's line
; to bottom.
Edge:   ldx #0
Edge2:  sta r4L
        stx r4H
        lda #MENU_BOTTOM + 1
        sta r3L
        lda bottom
        sta r3H
        lda #$FF
        jmp VerticalLine

; Across: a line across the screen at y A.
Across: sta r11L
        jsr FullSpan
        lda #$FF
        jmp HorizontalLine

; PaneMark: with two panes, the active pane's path line inverted (no
; title bars then: the user, 2026-11-12); not while panes.s draws the
; inactive one (paneDim).
PaneMark:
        lda panes
        beq @end
        sta lettersDue          ; (ClockTick: the drive letters, overlay 8)
        lda paneDim
        bne @end
        lda pathY               ; its rows: the text's (9) and one more
        sec
        sbc #7
        sta r2L
        clc
        adc #8
        sta r2H
        lda listL
        sta r3L
        lda #0
        sta r3H
        lda listR
        sta r4L
        lda listR+1
        sta r4H
        jmp InvertRectangle
@end:   rts

; Rows (ListDraw; listshow.s, a page): the entries from top drawn on
; the cleared area; shownTop and rowLook as they are on the screen then.
; Destroys A, X, Y, r0-r15, row.
Rows:   lda top
        sta shownTop
        lda top+1
        sta shownTop+1
        ldx #ROW_LOOKS - 1
        lda #0
        sta row
@look:  sta rowLook,x
        dex
        bpl @look
@row:   lda row
        cmp rows
        bcs @end
        jsr RowEntry            ; (C set: past the end)
        bcs @end
        jsr Fetch
        jsr DrawEntry
        inc row
        bne @row
@end:   rts

; DrawEntry: row `row` drawn as a row of the list or a cell of the
; icon view (iconview.s).
DrawEntry:
        lda viewMode
        cmp #VIEW_ICONS
        beq :+
        jmp DrawRow
:       jmp DrawCell

; AlignTop: top a multiple of step (the icon view's columns; 1 in the
; list, nothing to do).
AlignTop:
        lda step
        cmp #2
        bcc @end
        lda top                 ; tmp/tmpH = top mod step
        sta tmp
        lda top+1
        sta tmpH
@sub:   lda tmp
        sec
        sbc step
        tax
        lda tmpH
        sbc #0
        bcc @mod
        sta tmpH
        stx tmp
        jmp @sub
@mod:   lda top                 ; top -= it
        sec
        sbc tmp
        sta top
        bcs @end
        dec top+1
@end:   rts

; ListSpan: r3 = listL, r4 = LIST_RIGHT (the list's width).
ListSpan:
        lda listL
        sta r3L
        lda #0
        sta r3H
        lda listR
        sta r4L
        lda listR+1
        sta r4H
        rts

; RowLook: A = row `row`'s look as it should be: LOOK_SEL selected,
; LOOK_CUR the cursor's row; 0 past the last entry. Destroys X, Y, tmp,
; tmpH.
RowLook:
        jsr RowEntry
        bcs @none
        ldy #0
        cmp cur
        bne :+
        cpx cur+1
        bne :+
        ldy #LOOK_CUR
:       sty look
        jsr IsSelected
        beq :+
        lda #LOOK_SEL
:       ora look
        rts
@none:  lda #0
        rts

; RowTexts: the fetched entry's name at row ry ("/" after a folder
; without icons, and "../" with them too), in the detailed view its size
; and date. (listshow.s: a row's letters that hang into the next one.)
RowTexts:
        lda tIcons
        bne @mark
        jsr IsDotDot            ; ("..", two dots: "../" with the icon too)
        bne @name
@mark:  jsr Mark
@name:  lda nameX
        sta textX
        jsr RowBase
        lda #<entryName
        ldx #>entryName
        jsr Text
        COLS_Q                  ; the detailed view: size and date
.if COLS80
        beq @cols
        jmp PaneSize            ; (two panes)
@cols:
        jsr Columns
        lda viewMode
        beq :+                  ; (VIEW_PANEL)
        jmp WideCols            ; (type and time)
.else
        bne :+
        jmp Columns
.endif
:       rts

; DrawRow: row `row`, its entry fetched: the selection's colour bar,
; the icon (or "/" after a folder without icons), the name, the
; selection inverted or framed, the cursor. Its look into rowLook.
; 80 columns: on the background screen, then shown (RowShow): much faster
; than each letter into the VDC, and the inversion need not read from it.
DrawRow:
.if COLS80
        jsr BackOnly
        jsr @draw
        jmp RowShow
@draw:
.endif
        lda row
        jsr RowY
        sta ry
        jsr RowLook
        ldx row
        sta rowLook,x
        and #LOOK_SEL
        sta selNow
        beq @icon
        lda tSel
        cmp #ST_BAR
        bne @icon
        lda listL               ; the bar: the row's cells (8-pixel rows)
        lsr a
        lsr a
        lsr a
        sta px0
        jsr ListRCard           ; (the list's right edge, a card)
        sta px1
        lda ry
        lsr a
        lsr a
        lsr a
        sta py0
        sta py1
        lda cSel
        sta pcol
        jsr Paint
@icon:  lda tIcons
        bne :+
        jsr IconFor
        ldx iconCard
        ldy ry
        jsr IconUp
:       jsr RowTexts
        jsr ImgIcon             ; (a disk image: the mount icon)
        lda selNow
        beq @cursor
        jsr RowBox
        lda tSel
        beq @inv
        cmp #ST_FRAME
        bne @cursor
        lda #$FF
        jsr FrameRectangle
        jmp @cursor
@inv:   jsr InvertRectangle
@cursor:
        ldx row
        lda rowLook,x
        and #LOOK_CUR
        bne :+
        rts
:       lda tCur
        beq @dotted
        cmp #ST_MARK
        beq @side
        lda #<entryName         ; underline: under the name
        sta r0L
        lda #>entryName
        sta r0H
        jsr TextWidth
        lda nameX
        sta r3L
        clc
        adc r2L
        sta r4L
        lda #0
        sta r3H
        adc r2H
        sta r4H
        cmp listR+1        ; (clipped at the list's edge)
        bne :+
        lda r4L
        cmp listR
:       bcc :+
        lda listR
        sta r4L
        lda listR+1
        sta r4H
:       lda ry                  ; (the row's last line: 7 or 8 below ry)
        clc
        adc rowH
        sta r11L
        dec r11L
        lda #$FF
        jmp HorizontalLine
@dotted:
        jsr RowBox
        lda #$AA
        jmp FrameRectangle
@side:  lda listL               ; a mark at the left edge, accent colour
        lsr a
        lsr a
        lsr a
        sta px0
        sta px1
        lda ry
        lsr a
        lsr a
        lsr a
        sta py0
        lda ry
        clc
        adc #7
        lsr a
        lsr a
        lsr a
        sta py1
        lda cAccentP
        sta pcol
        jsr Paint
        lda #1
        jsr SetPattern
        lda ry
        sta r2L
        clc
        adc #7
        sta r2H
        lda listL
        clc
        adc #1
        sta r3L
        adc #1
        sta r4L
        lda #0
        sta r3H
        sta r4H
        jsr Rectangle
        lda #0
        jmp SetPattern
@end:   rts

; NameClip: textClip = the list's right edge, or before the columns in
; the detailed view.
NameClip:
        lda listR
        ldx listR+1
.if COLS80
        sec                     ; (two panes: before the sizes)
        sbc #PANE_SIZE_ROOM
        bcs :+
        dex
:       ldy noCols
.else
        ldy viewMode
        cpy #VIEW_DETAILED
.endif
        bne :+
        lda #COL_NAME_END
        ldx #0
:       sta textClip
        stx textClip+1
        rts

; Header: "Size" and "Date" over the detailed view's columns, on the
; path line's right.
Header: COLS_Q
        bne @end
        lda #SORT_SIZE          ; (the sort's column in bold: a click on
        jsr HeadBold            ; it sorts, listin.s)
        lda #T_COL_SIZE
        jsr Phrase0
        jsr RightAtSize
        ldy pathY
        jsr ColText
        lda #SORT_DATE
        jsr HeadBold
        lda #T_COL_DATE
        jsr Phrase0
        lda #COL_DATE
.if COLS80
        sec
        sbc colShift
.endif
        sta textX
        ldy pathY
        jsr ColText
.if COLS80
        lda viewMode
        beq :+                  ; (VIEW_PANEL)
        jsr WideHeads           ; ("Type" and "Time")
:
.endif
        lda #0
        sta currentMode
        sta boldOn
@end:   rts

; HeadBold: bold (currentMode, and boldOn for TextWidth) when the list
; is sorted by column A (sortMode without SORT_REV), else plain.
HeadBold:
        sta tmpB
        lda sortMode
        and #SORT_KEYS
        ldx #0
        ldy #0
        cmp tmpB
        bne :+
        ldx #SET_BOLD
        iny
:       stx currentMode
        sty boldOn
        rts

; SortArrow: the sort order's arrow at x r11 (7 pixels wide), on the
; path line: pointing down as sort= says (names A-Z, the newest, the
; largest first), up when reversed (SORT_REV); the disk's own order
; (SORT_OFF, #54): "=", rows 1 and 3 whole. Destroys A, X, Y, r3, r4,
; r11L and what HorizontalLine destroys.
SortArrow:
        lda r11L
        sta arX
        lda r11H
        sta arX+1
        lda #0
        sta arI
@line:  ldx arI                 ; arW: the row's inset (arI; 0 for "=",
        lda sortMode            ; its even rows left out)
        and #SORT_KEYS
        cmp #SORT_OFF
        bne :+
        txa
        lsr a
        bcc @next
        ldx #0
:       stx arW
        lda arI                 ; its row: 0-3 down, 3-0 up
        bit sortMode
        bpl :+
        eor #3
:       clc
        adc pathY
        sec
        sbc #ARROW_DROP
        sta r11L
        lda arX                 ; x + i to x + 6 - i
        clc
        adc arW
        sta r3L
        lda arX+1
        adc #0
        sta r3H
        lda #6
        sec
        sbc arW
        clc
        adc arX
        sta r4L
        lda arX+1
        adc #0
        sta r4H
        lda #$FF
        jsr HorizontalLine
@next:  inc arI
        lda arI
        cmp #4
        bcc @line
        rts

; Columns: the entry's size (KB or MB; not for folders and drives) right-
; aligned at COL_SIZE, its date (GEOS files) at COL_DATE, on row ry.
Columns:
        jsr SizeText
        bcs @date
        jsr RightAtSize
        jsr RowBase
        jsr ColText
@date:  lda entryInfo + FI_KIND
        cmp #K_GEOS
        bne @end
        ldx entryInfo + FI_DATE + 1     ; "12 Nov 26" (as dates= asks)
        beq @end
        cpx #13
        bcs @end
        stx dMon
        lda entryInfo + FI_DATE + 2
        sta dDay
        lda entryInfo + FI_DATE
        sta dYear
        ldy #0
        clc
        jsr DateText
        jsr DateEnd
        lda #COL_DATE
.if COLS80
        sec
        sbc colShift
.endif
        sta textX
        jsr RowBase
        lda #<dateBuf
        ldx #>dateBuf
        jmp ColTextAt
@end:   rts

; SizeText: stBuf = the entry's size, "12 KB"; C set: it has none.
SizeText:
        jsr SizeKB
        bcs @end
        ldy #0
        jsr Dec16
        lda #' '
        sta stBuf,y
        iny
        lda unit
        sta stBuf,y
        iny
        lda #'B'
        sta stBuf,y
        iny
        lda #0
        sta stBuf,y
        clc
@end:   rts

; RightAtSize: textX = COL_SIZE - the width of stBuf.
RightAtSize:
        lda #<stBuf
        sta r0L
        lda #>stBuf
        sta r0H
        jsr TextWidth
        lda #COL_SIZE
        sec
        sbc r2L
.if COLS80
        sec
        sbc colShift
.endif
        sta textX
        rts

; RowBase: Y = row ry's baseline; in rows of 9 pixels one higher: the
; row's box starts a line above ry, so the text stands in its middle.
RowBase:
        lda rowH                ; (8 or 9)
        eor #1
        lsr a                   ; C set: 8
        lda ry
        adc #BASELINE - 1
        tay
        rts

; ColText: stBuf at textX, baseline Y, clipped at the list's right edge.
ColText:
        lda #<stBuf
        ldx #>stBuf
ColTextAt:
        pha
        lda listR
        sta textClip
        lda listR+1
        sta textClip+1
        pla
        jsr Text
        jmp NameClip

; SizeKB: A/X = the entry's size in KB (unit 'K'), or in MB (unit 'M')
; from 10240 KB; C set for an entry without a size (folders, drives,
; Ultimate files: their listing gives none).
; GEOS and CBM files: blocks / 4, rounded up; Ultimate files: bytes /
; 1024, rounded up.
SizeKB: lda entryInfo + FI_KIND
        cmp #K_GEOS
        beq @blocks
        cmp #K_CBM
        beq @blocks
        cmp #K_UFILE
        bne @none
        lda entryInfo + FI_SIZE         ; (the Ultimate's listings give
        ora entryInfo + FI_SIZE + 1     ; no sizes, FILE_ENGINE.md: 0 is
        ora entryInfo + FI_SIZE + 2     ; unknown, so nothing shown)
        ora entryInfo + FI_SIZE + 3
        bne @bytes
@none:  sec
        rts
@blocks:
        lda entryInfo + FI_SIZE         ; (blocks + 3) / 4
        clc
        adc #3
        sta numL
        lda entryInfo + FI_SIZE + 1
        adc #0
        sta numH
        lsr numH
        ror numL
        lsr numH
        ror numL
        jmp @unit
@bytes: lda entryInfo + FI_SIZE         ; (bytes + 1023) / 1024: bits
        clc                             ; 10-25 of the sum
        adc #<1023
        lda entryInfo + FI_SIZE + 1
        adc #>1023
        sta numL
        lda entryInfo + FI_SIZE + 2
        adc #0
        sta numH
        lda entryInfo + FI_SIZE + 3
        adc #0
        lsr a
        ror numH
        ror numL
        lsr a
        ror numH
        ror numL
@unit:  lda #'K'
        sta unit
        lda numH                ; 10240 KB and more: MB (KB / 1024)
        cmp #>10240
        bcc @end
        lsr a
        lsr a
        sta numL
        lda #0
        sta numH
        lda #'M'
        sta unit
@end:   lda numL
        ldx numH
        clc
        rts

.if COLS80
        .export BackOnly, RowShow
; BackOnly: drawing goes to the background screen only, until RowShow: both
; again, and the row at ry copied to the picture, with the two lines below
; it that its letters hang into. Destroy A, X, Y, r2-r8, r11.
BackOnly:
        lda #ST_WR_BACK
        sta dispBufferOn
        rts
RowShow:
        lda #ST_WR_FORE | ST_WR_BACK
        sta dispBufferOn
        jsr RowBox
        inc r2H
        inc r2H
        lda r4L                 ; up to the strip: a disk image's mount icon
        ora #7                  ; fills the last card (ImgIcon)
        sta r4L
        jmp RecoverRectangle
.endif

; RowBox: r2-r4 = row ry's box: from the gap above it on 9-pixel rows to
; its last line, x listL + 2 to LIST_RIGHT - 1.
RowBox: lda ry
        ldx rowH
        cpx #9
        bne :+
        sec
        sbc #1
:       sta r2L
        lda ry
        clc
        adc #7
        sta r2H
        lda listL
        clc
        adc #2
        sta r3L
        lda #0
        sta r3H
        lda listR
        sec
        sbc #1
        sta r4L
        lda listR+1
        sbc #0
        sta r4H
        rts

; RowEntry: A/X = entry top + row; C set when it is past the last.
RowEntry:
        lda row
        clc
        adc top
        pha
        lda top+1
        adc #0
        tax
        pla
        cpx count+1             ; (A/X >= count: C set)
        bne :+
        cmp count
:       rts

; RowY: A = row A's top pixel row (listTop + A * rowH).
RowY:   tax
        lda listTop
@add:   dex
        bmi @end
        clc
        adc rowH
        bne @add
@end:   rts

; Text: the text at A/X at x textX, baseline Y, clipped at textClip
; (the list's right edge, or before the detailed view's columns).
; PutWhole: PutString, then rightMargin the whole width again (also
; desktop.s and iconview.s, for room).
Text:   sta r0L
        stx r0H
        sty r1H
        lda textX
        sta r11L
        lda #0
        sta r11H
        lda textClip
        sta rightMargin
        lda textClip+1
        sta rightMargin+1
PutWhole:
        jsr PutString
        lda #<SCREEN_RIGHT
        sta rightMargin
        lda #>SCREEN_RIGHT
        sta rightMargin+1
        rts

; Mark: "/" after entryName when entryInfo says folder or drive.
Mark:   lda entryInfo + FI_KIND
        cmp #K_FOLDER
        beq @slash
        cmp #K_UDIR
        beq @slash
        cmp #K_DRIVE
        bne @end
@slash: ldy #$FF
@len:   iny
        lda entryName,y
        bne @len
        cpy #NAME_LEN - 2
        bcs @end
        lda #'/'
        sta entryName,y
        lda #0
        sta entryName + 1,y
@end:   rts

; Title: the title bar (y 16-23) with the folder's name: the path's last
; part ("GeoUltra" at "/"), by the theme's style.
Title:  lda tTitle
        cmp #ST_NONE
        bne :+
        rts
:       jsr TitleName           ; r0
        lda tTitle
        cmp #ST_LINE
        bne :+
        jmp @line
:       jsr TextWidth           ; cx = the bar's middle - width / 2
        lda r2L
        sta tw
        lda listL
        clc
        adc paneR
        sta cx
        lda paneR+1
        adc #0
        lsr a
        ror cx                  ; (listL + paneR) / 2
        lda tw
        lsr a
        sta tmp
        lda cx
        sec
        sbc tmp
        sta cx
        lda tTitle
        bne @solid
        ldx topY                ; stripes: every other line
@stripe:
        stx r11L
        stx tmp
        jsr TitleSpan
        lda #$FF
        jsr HorizontalLine
        ldx tmp
        inx
        inx
        cpx titleEnd
        bcc @stripe
        lda #0                  ; a gap for the name
        jsr SetPattern
        jsr TitleRows

        lda cx
        sec
        sbc #5
        sta r3L
        lda #0
        sta r3H
        lda cx
        clc
        adc tw
        sta r4L
        lda #0
        adc #0
        sta r4H
        lda r4L
        clc
        adc #4
        sta r4L
        bcc :+
        inc r4H
:       jsr Rectangle
        jmp TitleText
@solid: jsr TitleText           ; solid: the name, then the bar inverted
        jsr TitleRows
        jsr TitleSpan
        jmp InvertRectangle
@line:  lda listL               ; line: the name in bold at the left, a
        clc                     ; line under the bar
        adc #4
        sta cx
        lda #SET_BOLD
        sta currentMode
        jsr TitleText
        lda #0
        sta currentMode
        ldx titleEnd
        dex
        stx r11L
        jsr TitleSpan
        lda #$FF
        jmp HorizontalLine

; TitleRows: r2L-r2H = the title bar's rows (topY to titleEnd - 1).
TitleRows:
        lda topY
        sta r2L
        ldx titleEnd
        dex
        stx r2H
        rts

; TitleSpan: r3 = listL, r4 = the pane's right edge (paneR).
TitleSpan:
        lda listL
        sta r3L
        lda #0
        sta r3H
        lda paneR
        sta r4L
        lda paneR+1
        sta r4H
        rts

; TitleText: the title's name at x cx, baseline topY + 6.
TitleText:
        jsr TitleName
        lda cx
        sta r11L
        lda #0
        sta r11H
        ldx topY
        inx
        inx
        inx
        inx
        inx
        inx
        stx r1H
        jmp PutString

; TitleName: r0 = the path's last part, or "GeoUltra" at "/".
TitleName:
        lda path + 1
        bne :+
        lda #<RootTitle
        sta r0L
        lda #>RootTitle
        sta r0H
        rts
:       ldy #0
        ldx #1
@ch:    lda path,y
        beq @end
        iny
        cmp #'/'
        bne @ch
        tya
        tax
        bne @ch
@end:   txa
        clc
        adc #<path
        sta r0L
        lda #>path
        adc #0
        sta r0H
        rts

; Strip: the scroll strip (x stripL to paneR, one card, stY0-stY1):
; arrows in boxes and a grey thumb, or a thin line with a black one,
; written a byte a line (as rectangles, frames and icons it took 7 of a
; list's 68 frames at 1 MHz, #12). Its right edge is the screen's or
; the panes' line (Frame): kept. Destroys A, X, Y, r2, r5, r6.
Strip:  lda count
        ora count+1
        beq :+                  ; (nothing listed: no thumb)
        jsr ThumbRows
        bne :++                 ; (always: a pixel row below the top)
:       sta r2H                 ; (0: no line is a thumb's)
        lda #$FF
        sta r2L
:       lda #2                  ; (the thumb's grey)
        jsr SetPattern
.if COLS80
        jmp WideStrip           ; (wide.s)
.else
        ldx stY0
@addr:  jsr GetScanLine         ; r5, r6 = line X's byte, at the start and
        lda r5L                 ; in each card row
        clc
        adc stripL
        sta r5L
        sta r6L                 ; (the screens lie $4000 apart)
        lda r5H
        adc stripL+1
        sta r5H
        sec
        sbc #>(SCREEN_BASE - BACK_SCR_BASE)
        sta r6H
@line:  jsr StripByte
        ldy #0
        sta (r5),y
        sta (r6),y
        cpx stY1
        bcs @end
        inc r5L                 ; (within a card: no carry)
        inc r6L
        inx
        txa
        and #7
        bne @line
        beq @addr
@end:   lda #0
        jmp SetPattern
.endif

; StripByte: A = the strip's 8 pixels in line X (r2: the thumb's lines,
; the pattern its grey). Keeps X; destroys Y.
StripByte:
        cpx r2L
        bcc @no
        cpx r2H
        beq @thumb
        bcs @no
@thumb: lda tScroll             ; x + 1 to x + 6 grey, or x + 3 to x + 5
        bne @black
        txa
        and #7
        tay
        lda (curPattern),y
        and #$7E
@box:   ora #$81
        rts
@black: lda #$1D
        rts
@no:    lda tScroll             ; no thumb: the thin line (x + 4),
        beq @arrow
        lda #$09
        rts
@arrow: txa                     ; or the arrows, in boxes of 9 lines at
        sec                     ; the top and the end
        sbc stY0
        beq @full
        cmp #8
        beq @full
        bcs @low
        tay
        lda Icons + IC_UP * 9,y
        bcc @box                ; (always)
@low:   stx r2L + 2             ; (r3L)
        lda stY1
        sbc r2L + 2             ; (C set)
        beq @full
        cmp #8
        beq @full
        bcs @side
        eor #$FF                ; 9 - A
        adc #10                 ; (C clear)
        tay
        lda Icons + IC_DOWN * 9,y
        jmp @box
@side:  lda #0
        beq @box                ; (always)
@full:  lda #$FF
        rts

; ListRCard: A = the list's right edge's card (listR / 8; listR < 512).
ListRCard:
        lda listR+1
        lsr a
        lda listR
        ror a
        lsr a
        lsr a
        rts

; ThumbRows: r2L/r2H = the thumb's first and last pixel row: the
; track's height times top / count and (top + rows) / count. Counts
; above 255 are scaled down first (an approximate thumb is enough).
ThumbRows:
        lda top
        ldx top+1
        jsr Scale
        clc
        adc trackTop
        sta r2L
        lda top
        clc
        adc rows
        tay
        lda top+1
        adc #0
        tax
        tya
        jsr Scale
        clc
        adc trackTop
        sec
        sbc #1
        cmp trackBot
        bcc :+
        lda trackBot
:       cmp r2L                 ; (at least a line)
        bcs :+
        lda r2L
:       sta r2H
        rts

; Scale: A/X (an entry number) * trackH / count; at most trackH.
Scale:  sta numL
        stx numH
        lda count
        sta denL
        lda count+1
        sta denH
@fit:   lda denH                ; both under 256
        ora numH
        beq @mul
        lsr denH
        ror denL
        lsr numH
        ror numL
        jmp @fit
@mul:   lda numL                ; numL > denL (past the end): the whole
        cmp denL
        bcc :+
        lda trackH
        rts
:       lda #0                  ; numL * trackH (16 bits) / denL
        sta mulL
        sta mulH
        ldx trackH
        beq @done0
@add:   lda numL
        clc
        adc mulL
        sta mulL
        bcc :+
        inc mulH
:       dex
        bne @add
        lda denL
        beq @done0
        ldx #0
@div:   lda mulL
        sec
        sbc denL
        tay
        lda mulH
        sbc #0
        bcc @done
        sta mulH
        sty mulL
        inx
        bne @div
@done:  txa
        rts
@done0: lda #0
        rts

; Status: the status line (y 192-199): entries and selected ones at the
; left, the free space of the current drive or Ultimate root at the
; right (FreeRead), inverted in the status colours.
Status: lda tStatus
        beq :+
        rts
:       lda #0
        sta wbShown             ; (spool.s WbCheck: its warning again)
        jsr SetPattern
        lda #STATUS_Y
        sta r2L
        lda #199
        sta r2H
        jsr StatusSpan
        jsr Rectangle
        lda count               ; "21 entries, 2 selected" (".." not
        ldx count+1             ; counted; "1 entry"; no selection: no
        ldy path + 1            ; second part)
        beq :+
        sec
        sbc #1
        bcs :+
        dex
:       sta num1
        stx num1+1
        ldy #T_STAT_ENTRY
        cpx #0
        bne :+
        cmp #1
        beq @sel
:       iny                     ; (not one: the plural)
@sel:   jsr SelCount
        sta num2
        stx num2+1
        sta selShown            ; (listshow.s: drawn anew when it changes)
        stx selShown+1
        ora num2+1
        beq @text
        iny                     ; (with ", 2 selected")
        iny
        lda panes               ; (two panes: "2 selected" alone, half a
        beq @text               ; line has no room for both)
        lda num2
        sta num1
        stx num1+1
        ldy #T_STAT_SEL
@text:  tya
        jsr Phrase0
        lda #4                  ; (two panes: in the pane's half)
        ldx panes
        beq :+
.if COLS80
        ldx active              ; (the left one's from the screen's edge)
        beq :+
.endif
        clc
        adc listL
:       sta textX
        lda #<stBuf
        ldx #>stBuf
        jsr StatusText
        jsr TaskWords           ; ("N tasks" first, at the right end)
        lda freeOK              ; the free space, right-aligned
        bne @free
        tya
        bne @draw
        jmp @inv
@free:  lda freeVal
        sta num1
        lda freeVal+1
        sta num1+1
        lda #<freePre
        ldx #>freePre
        jsr TextAt
        lda freeMB              ; KB or MB ('K', 'M'), " free" left out with
        cmp #'M'                ; two panes
        lda #T_STAT_KB
        ldx panes
        beq :+
        lda #T_STAT_KB_PANE
:       adc #0                  ; (C: MB, the next number)
        jsr Phrase
@draw:  lda #0
        sta stBuf,y
        lda #<stBuf
        sta r0L
        lda #>stBuf
        sta r0H
        jsr TextWidth
        lda STAT_R              ; x = the right edge - 3 - the width
        sec
        sbc #3
        sta r11L
        lda STAT_R+1
        sbc #0
        sta r11H
        lda r11L
        sec
        sbc r2L
        sta r11L
        lda r11H
        sbc r2H
        sta r11H
        bit taskOn              ; (the tasks: a click from there, TaskPress)
        bpl :+
        lda r11L
        sta taskX
        lda r11H
        sta taskX+1
:       lda #198
        sta r1H
        jsr PutString
@inv:   lda #STATUS_Y
        sta r2L
        lda #199
        sta r2H
        jsr StatusSpan
        jmp InvertRectangle

; TaskWords (Status): in the pane that ends at the screen's right edge,
; "N tasks" (FE_TASK; the user's decision of 2026-11-14) to stBuf, Y
; after it (else Y = 0); taskOn set when it is there, taskX not shown
; ($FFFF) until Status places it. Destroys A, X, r0-r4.
TaskWords:
        ldx #$FF
        stx taskX+1
        inx
        stx taskOn
        ldy #0
        lda STAT_R+1
        cmp #>SCREEN_RIGHT
        bne @end
        lda STAT_R
        cmp #<SCREEN_RIGHT
        bne @end
        lda #FE_TASK
        jsr FileEngine
        ldy #0
        cpx #0
        bne @end
        sta num1
        stx num1+1
        ldy #T_STAT_TASK        ; "1 task", "2 tasks"
        cmp #1
        beq :+
        iny
:       tya
        jsr Phrase0
        ldx #TASK_GAP           ; the gap to the free space
        lda #' '
:       sta stBuf,y
        iny
        dex
        bne :-
        dec taskOn
@end:   rts

; TaskPress (desktop.s, Press): C clear when the press was on the tasks
; (the status line from taskX): the popup asked for (FE_TASK; it opens
; at MainLoop's end), the status line drawn again after (guTaskBack).
TaskPress:
        lda mouseYPos
        cmp #STATUS_Y
        bcc @no
        lda mouseXPos
        cmp taskX
        lda mouseXPos+1
        sbc taskX+1
        bcc @no
        ldy #1                  ; (the popup at MainLoop's end, task.s; a
        lda #FE_TASK            ; switch gives each task its own palette:
        jsr FileEngine          ; palette.s, issue #19)
        lda #$80                ; (only $80: ClockTick clears it with lsr)
        sta guTaskBack
        clc
        rts
@no:    sec
        rts

; StatusSpan: r3-r4 = the status line: the full width, or with two
; panes the pane's half (each pane its own), short of the middle by a
; pixel each (x 159-160 left blank: the divider).
StatusSpan:
        jsr FullSpan
        lda panes
        beq @end
.if COLS80
        lda active              ; (the left pane's: the sidebar's too)
        beq :+
.endif
        lda listL
        sta r3L
:       lda paneR
        sta r4L
        lda paneR+1
        sta r4H
.if COLS80
        lda active
.else
        lda listL               ; a gap in the middle (the user: a divider):
.endif
        beq :+                  ; the right half from x 161, the left one to
        inc r3L                 ; x 158
        rts
:       dec r4L
@end:   rts

; ProgressBlock (FE_COPY's and FE_MOVE's progress routine, r3): ", 40
; blocks" after ProgressStart's text (r4 = the blocks done); C set when
; RUN/STOP is held (the engine stops: FE_CANCELLED). Keeps r0-r15 and the
; CPU port as the engine had them; the drawing with the font in view.
ProgressBlock:
        ldx #R_LEN - 1          ; the engine's registers kept
@keep:  lda r0L,x
        sta regSave,x
        dex
        bpl @keep
        lda CPU_PORT
        pha
        lda #RAM_ALL            ; (the system font lies under I/O)
        sta CPU_PORT
        lda r4L
        sta num1
        lda r4H
        sta num1+1
        ldy progLen
        lda #T_PROG_BLOCKS
        jsr Phrase
        jsr StatusShow
.if COLS80
        .import LoopMouse
        jsr LoopMouse           ; (drawing takes the pointer, the hourglass now,
.endif                          ; off the screen: back)
        jsr Stopped             ; (C set: RUN/STOP held)
        pla
        sta CPU_PORT
        php
        ldx #R_LEN - 1
@back:  lda regSave,x
        sta r0L,x
        dex
        bpl @back
        plp
        rts

; StatusShow: stBuf on the status line (with two panes the active
; pane's half), in its colours, inverted as the status line is. The
; list's next change draws the status line itself again (selShown:
; listshow.s Count, PaneFlip).
StatusShow:
        lda #STATUS_OTHER
        sta selShown+1
        lda #0
        jsr SetPattern
        lda #STATUS_Y
        sta r2L
        lda #199
        sta r2H
        jsr StatusSpan          ; (two panes: the active one's half)
        jsr Rectangle           ; (r3, r4 kept)
        lda r4L                 ; the text from its left + 4 to its right - 3
        sec
        sbc #3
        sta rightMargin
        lda r4H
        sbc #0
        sta rightMargin+1
        lda r3L
        clc
        adc #4
        sta textX
        lda #<stBuf
        ldx #>stBuf
        jsr StatusText
        lda #<SCREEN_RIGHT
        sta rightMargin
        lda #>SCREEN_RIGHT
        sta rightMargin+1
        lda #STATUS_Y
        sta r2L
        lda #199
        sta r2H
        jsr StatusSpan
        jmp InvertRectangle

; Stopped: C set when RUN/STOP is held (the keyboard matrix's row 7,
; bit 7; I/O switched in for the read).
Stopped:
        php
        sei
        lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        lda CIA1_PA
        pha
        lda #%01111111
        sta CIA1_PA
        lda CIA1_PB
        sta tmp
        pla
        sta CIA1_PA
        pla
        sta CPU_PORT
        plp
        lda tmp                 ; (bit 7 low: held)
        asl a
        bcc :+
        clc
        rts
:       sec
        rts

; StatusText: the text at A/X at x textX (< 256), baseline 198.
StatusText:
        sta r0L
        stx r0H
        lda textX
        sta r11L
        lda #0
        sta r11H
        lda #198
        sta r1H
        jmp PutString

; FullSpan: r3-r4 = x 0 to 319 (also desktop.s, for room).
FullSpan:
        lda #0
        sta r3L
        sta r3H
        lda #<SCREEN_RIGHT
        sta r4L
        lda #>SCREEN_RIGHT
        sta r4H
        rts

; Phrase0: Phrase from stBuf's start.
Phrase0:
        ldy #0
; Phrase: text A (T_*, below 256; lang/texts.txt) into stBuf from Y on,
; zero-ended, Y at its zero: %1 and %2 in it become num1 and num2 in
; decimal, %3 and %4 the texts at textAt and textAt4 (up to PHRASE_NAME
; characters), %% a percent sign. A whole
; sentence, so that a language can put its parts in its own order. What
; does not fit in stBuf is left out. Destroys A, X, r0, r2L, textBuf.
Phrase: sty phAt
        ldx #0
        jsr TextNo              ; (errors.s Text: to textBuf)
        ldy phAt
        ldx #0
@char:  lda textBuf,x
        beq @end
        inx
        cmp #'%'
        beq @part
        jsr @put
        bne @char
@part:  lda textBuf,x           ; '1' to '4' or '%'
        inx
        cmp #'1'
        bcs :+
        jsr @put
        bne @char
:       stx phAt
        cmp #'2'
        beq @two
        bcs @name
        lda num1
        ldx num1+1
        bcc @num
@two:   lda num2
        ldx num2+1
@num:   cpy #ST_BUF_LEN - 6
        bcs @next
        jsr Dec16
        jmp @next
@name:  lsr a                   ; (C set: '3')
        lda textAt
        ldx textAt+1
        bcs :+
        lda textAt4
        ldx textAt4+1
:       sta r0L
        stx r0H
        ldx #PHRASE_NAME
@copy:  sty tmp                 ; (r0's own index: PHRASE_NAME - X)
        txa
        eor #$FF
        sec
        adc #PHRASE_NAME
        tay
        lda (r0),y
        ldy tmp
        cmp #0
        beq @next
        jsr @put
        dex
        bne @copy
@next:  ldx phAt
        bne @char
@end:   lda #0
        sta stBuf,y
        rts
@put:   cpy #ST_BUF_LEN - 1     ; (A to stBuf; Z clear)
        bcs :+
        sta stBuf,y
        iny
:       cpy #0
        rts

; PhraseTo: text A filled in as Phrase0, then copied to the line at X/Y
; (low, high; PHRASE_LINE bytes), cut there. Destroys A, X, Y, r0, r2L.
PhraseTo:
        stx lineAt
        sty lineAt+1
        jsr Phrase0
        lda lineAt
        sta r0L
        lda lineAt+1
        sta r0H
        ldy #0
@ch:    lda stBuf,y
        sta (r0),y
        beq @end
        iny
        cpy #PHRASE_LINE - 1
        bcc @ch
        lda #0
        sta (r0),y
@end:   rts

; LetterAt: Phrase's %3 = the drive letter A in capitals. TextAt: = the
; text at A/X. Keep Y.
LetterAt:
        and #$DF
        sta letterText
        lda #<letterText
        ldx #>letterText
TextAt: sta textAt
        stx textAt+1
        rts

; SelCount: A/X = the selected entries (the bits set in sel). Keeps Y.
SelCount:
        sty tmp
        lda #0
        sta numL
        sta numH
        ldy #0
@byte:  lda sel,y
        beq @next
@bit:   asl a
        bcc :+
        inc numL
        bne :+
        inc numH
:       cmp #0
        bne @bit
@next:  iny
        cpy #SEL_LEN
        bcc @byte
        ldy tmp
        lda numL
        ldx numH
        rts

; Dec16: A/X (low, high) in decimal to stBuf + Y, without leading
; zeros; Y on.
Dec16:  sta numL
        stx numH
        lda #0
        sta any
        ldx #0                  ; the powers of ten, 10000 down to 10
@pow:   lda #'0'
        sta digit
@sub:   lda numL
        sec
        sbc PowLo,x
        sta tmp
        lda numH
        sbc PowHi,x
        bcc @put
        sta numH
        lda tmp
        sta numL
        inc digit
        bne @sub
@put:   lda digit           ; (leading zeros left out)
        cmp #'0'
        bne @out
        lda any
        beq @skip
        lda digit
@out:   sta stBuf,y
        iny
        sta any
@skip:  inx
        cpx #4
        bcc @pow
        lda numL                ; the units, always
        ora #'0'
        sta stBuf,y
        iny
        rts

; FreeRead: the free space of the current folder's drive or Ultimate
; root for the status line (FE_DF; nothing at "/" or on an error):
; freePre its name ("B:", "USB0:"), freeVal and freeMB the amount in KB
; or MB ('K' or 'M').
FreeRead:
        lda #0
        sta freeOK
        lda path + 1
        beq @end
        ldy #1                  ; the name: the path's first part, upper case
        ldx #0
@pre:   lda path,y
        beq :+
        cmp #'/'
        beq :+
        cmp #'a'
        bcc @keep
        cmp #'z' + 1
        bcs @keep
        and #$DF
@keep:  sta freePre,x
        inx
        iny
        cpx #FREE_PRE_MAX
        bcc @pre
:       lda #':'
        sta freePre,x
        lda #0
        sta freePre + 1,x
        stx tmp                 ; (its length: 1 for a drive)
        lda #<path
        sta r0L
        lda #>path
        sta r0H
        lda #FE_DF
        jsr FileEngine
        txa
        bne @end
        lda r1L                 ; a drive's blocks: / 4 for KB
        sta freeVal
        lda r1H
        sta freeVal+1
        lda tmp
        cmp #1
        bne @kb
        lsr freeVal+1
        ror freeVal
        lsr freeVal+1
        ror freeVal
@kb:    lda #'K'
        sta freeMB
        lda freeVal+1           ; 10240 KB and more: MB
        cmp #>10240
        bcc @ok
        lda #'M'
        sta freeMB
        lda freeVal+1           ; KB / 1024 = the high byte / 4
        lsr a
        lsr a
        sta freeVal
        lda #0
        sta freeVal+1
@ok:    lda #1
        sta freeOK
@end:   rts

PowLo:  .byte <10000, <1000, <100, <10
PowHi:  .byte >10000, >1000, >100, >10
RootTitle:      .byte "GeoUltra", 0

; --- The selection -----------------------------------------------------

; ClearSel: nothing selected.
ClearSel:
        lda #0
        ldy #SEL_LEN - 1
@clr:   sta sel,y
        dey
        bpl @clr
        rts
        .assert SEL_LEN <= 128, error, "ClearSel: dey/bpl counts to 128"

; IsSelected: Z clear when entry A/X is selected. While panes.s draws
; the inactive pane (paneDim) none is: its selection is hidden, kept,
; and shown again when the pane is active (the user, 2026-11-13).
IsSelected:
        jsr Locate
        ldy paneDim
        beq :+
        lda #0
:       and sel,x
        rts

; Select (A/X, Y: 0 off, 1 on, 2 toggle).
Select: sty mode
        jsr Locate
        ldy mode
        beq @off
        cpy #1
        beq @on
        eor sel,x
        sta sel,x
        rts
@on:    ora sel,x
        sta sel,x
        rts
@off:   eor #$FF
        and sel,x
        sta sel,x
        rts

; Locate: X = the byte of entry A/X in sel (n / 8), A = its bit.
Locate: sta tmp
        stx tmpH
        and #7
        tay
        lda #0
        sec
@bit:   rol a
        dey
        bpl @bit
        pha
        lsr tmpH                ; n / 8
        ror tmp
        lsr tmpH
        ror tmp
        lsr tmpH
        ror tmp
        ldx tmp
        pla
        rts

; --- Input -------------------------------------------------------------

; IsDotDot: Z set when entryName is "..".
IsDotDot:
        lda entryName
        cmp #'.'
        bne @end
        lda entryName + 1
        cmp #'.'
        bne @end
        lda entryName + 2
@end:   rts

; EntryR0: entryName made a path for the file engine, in place: each
; "/" in it (GEOS allows "/" in a name) as NAME_SLASH, which the engine
; turns back (issue #26, enginepath.s Part); r0 and A/X = entryName. It
; stays so until the next Fetch (the list draws from Fetch) or EntryBack
; (a name shown after the call: errors.s Error, iconview.s). Destroys Y.
EntryR0:
        ldy #$FF
@c:     iny
        lda entryName,y
        beq @end
        jsr EscCh
        sta entryName,y
        bne @c                  ; (A is never 0 here)
@end:   lda #<entryName
        ldx #>entryName
        sta r0L
        stx r0H
        rts

; EntryBack: EntryR0 undone (NAME_SLASH as "/" again). Destroys A, Y.
EntryBack:
        ldy #$FF
@c:     iny
        lda entryName,y
        beq @r
        cmp #NAME_SLASH
        bne @c
        lda #'/'
        sta entryName,y
        bne @c
@r:     rts

; EscCh: A, a character of a name put into a path: "/" as NAME_SLASH.
; N and Z as A (a copy loop's zero test after it still works).
EscCh:  cmp #'/'
        bne :+
        lda #NAME_SLASH
:       cmp #0
        rts

; EntryUnder: A/X = the entry under the pointer (in the list's rows,
; or the icon view's cells), C clear; C set when there is none.
EntryUnder:
        lda viewMode            ; the icon view: the cell
        cmp #VIEW_ICONS
        bne @rows
        jsr CellAt
        bcc @got
        rts
@rows:  lda mouseYPos           ; the row
        sec
        sbc listTop
        ldx #0
@r:     cmp rowH
        bcc @got
        sbc rowH
        inx
        bne @r
@got:   cpx rows
        bcs @end                ; (below the last whole row)
        stx row
        jmp RowEntry            ; (C set: below the last entry)
@end:   rts

; RightPress (theme.s, ClockTick: the right button pressed): over the
; list, the entry under the pointer selected (unless it is already);
; then the context menu at the pointer (ctxmenu.s, overlay 7), and the
; item chosen done here (most actions are overlay 2's).
RightPress:
        jsr SideAt              ; (desktop.s: on a line of the sidebar:
        bcs :+                  ; its own menu, side.s; #75)
        jmp SideMenu
:       jsr InList
        bcs @menu
        jsr EntryUnder
        bcs @menu
        sta pick
        stx pick+1
        jsr IsSelected
        bne @menu
        jsr ClearSel
        lda pick
        ldx pick+1
        ldy #1
        jsr Select
        lda pick
        sta cur
        lda pick+1
        sta cur+1
        ldx #0
        jsr ListShow
@menu:  jsr Popup
        cmp #CTX_N
        bcs @end
        asl a
        tax
        lda CtxDo+1,x
        pha
        lda CtxDo,x
        pha
@end:   rts
CtxDo:  .word Open-1, TaskOrMount-1, Copy-1, Cut-1, Paste-1, Rename-1, Delete-1, Info-1
        .word FavAdd-1, NewFolder-1, CopyOther-1, MoveOther-1, Validate-1
        .word ResizeFit-1, ResizeSize-1
        .assert (* - CtxDo) / 2 = CTX_N, error, "an action per item"

; ImgIcon (DrawRow, the entry fetched): on a disk image's line on the
; Ultimate, the mount icon in the list's last card (the user,
; 2026-11-18: one click mounts it, listin.s IconHit; it also shows that
; the image can be mounted).
ImgIcon:
        lda entryInfo + FI_KIND
        cmp #K_UFILE
        bne @end
        jsr IsImage
        bcs @end
        lda #<MountIcon
        sta r0L
        lda #>MountIcon
        sta r0H
        jsr ListRCard
        sta r1L
        lda ry
        sta r1H
        lda #1
        sta r2L
        lda #8
        sta r2H
        jmp BitmapUp
@end:   rts

; TaskOrMount (the context menu's second item): a disk image on the
; Ultimate mounted on a drive (mount.s: the drive dialog), as opening
; it goes into it (the user, 2026-11-16: no way to mount was left);
; anything else opened in a new task (actions.s).
TaskOrMount:
        lda cur
        ldx cur+1
        jsr Fetch
        lda entryInfo + FI_KIND
        cmp #K_GEOS             ; a font: installed as a system font, or
        bne @ufile              ; one in /f uninstalled (item 1's text:
        lda entryInfo + FI_GTYPE ; ctxmenu.s; fontact.s FontAct)
        cmp #FONT_TYPE
        bne @doc
        jmp FontAct
@doc:   cmp #7                  ; APPL_DATA: a geoWrite 2.x document made
        bne @task               ; PostScript (ctxmenu.s MakePS; C set:
        jsr MakePS              ; none, a new task as before)
        bcs @task
        rts
@ufile: cmp #K_UFILE
        bne @task
        jsr IsImage
        bcs @task
        jmp Mount
@task:  jmp OpenTask

; InList: C clear when the pointer is over the list's rows or cells
; (listL to the scroll strip, listTop to bottom).
InList: lda mouseYPos
        cmp listTop
        bcc @no
        lda bottom
        cmp mouseYPos
        bcc @no
        lda mouseXPos+1         ; listL <= x (listL < 256)
        bne :+
        lda mouseXPos
        cmp listL
        bcc @no
:       lda mouseXPos           ; x < stripL
        cmp stripL
        lda mouseXPos+1
        sbc stripL+1
        bcs @no
        clc
        rts
@no:    sec
        rts

; Modifiers: mods = SHIFT and C= as held now (the keyboard matrix:
; row 1 bit 7 left SHIFT, row 6 bit 4 right SHIFT, row 7 bit 5 C=).
; Control port 1 shares the matrix's columns: a 1351's left button
; pulls bit 4 low (right SHIFT's) while it is pressed. The lines held
; low with no row selected are therefore ignored (joyMask), so a click
; is not taken for SHIFT+click; right SHIFT then does not count during
; a click, left SHIFT does.
Modifiers:
        lda #0
        sta mods
        php
        sei
        lda CPU_PORT            ; (I/O in: applications run with RAM there,
        pha                     ; as gush's Ctrl knows)
        lda #RAM_IO
        sta CPU_PORT
        lda CIA1_PA
        pha
        lda #$FF                ; no row: what control port 1 holds low
        sta CIA1_PA
        lda CIA1_PB
        eor #$FF
        sta joyMask             ; (those lines: read as not pressed)
        lda #%11111101          ; row 1
        sta CIA1_PA
        lda CIA1_PB
        ora joyMask
        and #%10000000
        bne :+
        lda #MOD_SHIFT
        sta mods
:       lda #%10111111          ; row 6
        sta CIA1_PA
        lda CIA1_PB
        ora joyMask
        and #%00010000
        bne :+
        lda mods
        ora #MOD_SHIFT
        sta mods
:       lda #%01111111          ; row 7
        sta CIA1_PA
        lda CIA1_PB
        ora joyMask
        and #%00100000
        bne :+
        lda mods
        ora #MOD_CBM
        sta mods
:       pla
        sta CIA1_PA
        pla
        sta CPU_PORT
        plp
        rts

; SwapPane: the active pane's state (path, count, top, cur, entryBank,
; sel, the free space) exchanged with the other pane's in the REU (bank
; PANE_BANK, a page a part, from
; PANE_PAGE: after the clipboard, actions.s; four parts, a page each:
; the path, the selection, count to entryBank, the free space). Destroys
; A, X, Y, r0-r3.
SwapPane:
        ldx #3
@part:  lda PartLo,x            ; r0 = the part here
        sta r0L
        lda PartHi,x
        sta r0H
        lda #0                  ; r1 = its place in the REU
        sta r1L
        txa
        clc
        adc #PANE_PAGE
        sta r1H
        lda PartLen,x
        sta r2L
        lda #0
        sta r2H
        cpx #0                  ; (the path: 256 bytes)
        bne :+
        sta r2L
        inc r2H
:       lda #PANE_BANK
        sta r3L
        txa
        pha
        jsr SwapRAM
        pla
        tax
        dex
        bpl @part
        rts
PartLo: .byte <path, <sel, <count, <freeOK
PartHi: .byte >path, >sel, >count, >freeOK
PartLen:.byte 0, SEL_LEN, PANE_VARS, FREE_LEN ; (the path: 256, see above)

; PaneInit (desktop.s, at the start): the other pane's state: "/" and
; empty, its table in banks 3-4.
PaneInit:
        jsr SwapPane            ; (its garbage here, ours there)
        lda #'/'
        sta path
        lda #0
        sta path + 1
        sta count
        sta count+1
        sta top
        sta top+1
        sta cur
        sta cur+1
        sta listSeen
        sta freeOK              ; (its free space not known yet)
        jsr ClearSel
        lda #ENTRY_BANK2
        sta entryBank
        jmp SwapPane            ; (ours back)


        .segment "DATA"

taskX:          .word $FFFF     ; the tasks' left end ($FFFF: not shown)
taskOn:         .byte 0         ; $FF: Status shows the tasks

sortPending:    .byte 0         ; 1: read, not yet sorted (SortNow)
tmpB:           .byte 0         ; HeadBold: the column
arX:            .word 0         ; SortArrow: its x
arI:            .byte 0         ; and its row
arW:            .byte 0         ; (SortArrow: a row's inset)

count:          .word 0         ; entries in the table
top:            .word 0         ; the first shown
cur:            .word 0         ; the cursor
entryBank:      .byte ENTRY_BANK ; the entry table's first bank (the pane's)
listSeen:       .byte 0         ; 1: the list is on the screen as shownTop and
                                ; rowLook say (ListDraw; 0 from ListRead on)
shownTop:       .word 0         ; the first entry drawn
PANE_VARS = * - count           ; count to entryBank: a pane's (SwapPane)
pick:           .word 0
last:           .word $FFFF         ; the entry clicked last
handle:         .byte 0
row:            .byte 0
tmp:            .byte 0
look:           .byte 0         ; RowLook
keepList:       .byte 0         ; 1: ListAgain does not read (TwoPanes)
selShown:       .word 0         ; the selected entries the status line shows
tmpH:           .byte 0
mode:           .byte 0
mods:           .byte 0
joyMask:        .byte 0         ; control port 1's low lines (Modifiers)
numL:           .byte 0
numH:           .byte 0
denL:           .byte 0
denH:           .byte 0
mulL:           .byte 0
mulH:           .byte 0
textX:          .byte 0         ; Text's x
textClip:       .word LIST_RIGHT ; and its right edge
unit:           .byte 'K'       ; SizeKB
num1:           .word 0         ; Phrase: its numbers
num2:           .word 0
textAt:         .word entryName ; and its name (TextAt)
textAt4:        .word entryName ; and a second one
letterText:     .byte 0, 0      ; (LetterAt)
lineAt:         .word 0         ; (PhraseTo)
phAt:           .byte 0
progN:          .word 0         ; ProgressStart: the item,
progTotal:      .word 0         ; of so many
progLen:        .byte 0         ; its text's length
regSave:        .res R_LEN      ; ProgressBlock: the engine's r0-r15
ry:             .byte 0         ; DrawRow's top
selNow:         .byte 0
cx:             .byte 0         ; the title's x
tw:             .byte 0         ; its width
digit:          .byte 0
any:            .byte 0
freeOK:         .byte 0         ; FreeRead: 1 when freeVal holds the space
freeVal:        .word 0
freeMB:         .byte 'K'
freePre:        .res FREE_PRE_MAX + 2
FREE_LEN = * - freeOK           ; (a pane's: SwapPane)

        .segment "BSS"

path:           .res 256
entryInfo:      .res INFO_LEN
entryName:      .res NAME_LEN + 2
sel:            .res SEL_LEN
rowLook:        .res ROW_LOOKS  ; each shown row's look (RowLook), as drawn
stBuf:          .res ST_BUF_LEN ; the status line's text
