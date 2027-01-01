; GeoUltra Desktop: themes (docs/design/DESKTOP.md, "Look and themes"). A theme
; is a style byte per design element and a colour byte per
; colour (THM_LEN bytes); the six built-in themes are from the approved
; mock-up (2026-11-06), the seventh Wheels's (2026-12-17). ThemeSet copies one into the record and derives
; the layout the drawing routines use (sidebar width, title bar, row
; height, list top, rows, status line, scroll track). Colours: every
; cell the desktop paints goes to the colour matrix and to a shadow copy
; (Paint); dialogs (Dialog) and the desktop's menus (MenuNeutral, from
; their DYN_SUB_MENU routines) get the menu bar's colours, desk
; accessories and programs (Neutral) GEOS's own, and Recover
; (RecoverVector) gives a rectangle back
; its bitmap and its shadow colours. The clock in the menu bar is drawn
; by ClockDraw, kept current by ClockTick (appMain). Own design and code.

        .include "geos.inc"
        .include "desktop.inc"

        .export ThemeName, themeNo, tCols
        .export tMenu, tHead, tTitle, tCols, tIcons, tSel, tCur, tScroll, tStatus
        .export cSide, cSel, cHeadP, cToolbar
        .export cProgs
        .export cSideIconP, cAccentP
        .export sideW, listL, ejectCard, pathY, listTop, rowH, rows, bottom
        .export trackTop, trackBot, trackH, iconCard, nameX, sideTx, stY0, stY1
        .import geosMenu, viewMenu
.if COLS80
        .import Blank, Paint, HalfWidth, MouseUnits, MenuCells, ShadowCells, PanelTick
        .import RecoverPixels
        .export shadow
.else
        .export Blank, Paint
.endif
        .export px0, px1, py0, py1, pcol, PaintAll, PaintSide, PaintList
        .export Neutral, ThemeBorder, Dialog, MenuNeutral, Recover, ClockTick
.if COLS80 = 0
        .export MenuCells, ShadowCells
.else
        .exportzp shp
        .export cMenu
        .import MonoMode, ColourMode
.endif
        .export TextWidth, boldOn, clockMode, viewMode, Ov_Derive
        .export lettersDue, rootsSeen, sortDue, cIconT, cDesk, tByType, cIconP
        .import TaskBack, FontImport
        .export fontDue
        .import PaneLetters, PaneNames
        .export lastMin, lastDay, clockX, stripL, listR, paneR
        .import ClockDraw       ; (ovl.s: overlay 5, tooldraw.s)
        .import SpoolTick       ; (spool.s: the print queue's indicator)
        .export tbMode, topY, titleEnd
        .import ToolPaint, IconLayout, step, sortPending, SortNow, RightPress
        .import SetGeom, panes, sortMode, Reread, SortSave
        .import BusyPause, BusyResume

CPU_PORT        = $01
RAM_IO          = $35
VIC_BORDER      = $D020
STRIP_TOP_PAD   = 9             ; an arrow box's height (8) and a line

        .segment "ZEROPAGE"

cp:             .res 2          ; a colour matrix row (Paint)
shp:            .res 2          ; its shadow row

        .segment "CODE"

        .segment "OV1"          ; (Derive: 380 bytes of the core, 2026-11-15)

Ov_Derive = DeriveOv
; Derive: the layout from the record; a colour bar selection forces
; 8-pixel rows (9-pixel rows cross the 8 x 8 cells).
DeriveOv:                       ; (overlay 1: the core calls the stub Derive)
        lda tSel
        cmp #ST_BAR
        bne :+
        lda #8
        sta tRows
:       lda tRows
        sta rowH
        ldx #80                 ; sidebar width
        lda tSide
.if COLS80
        ora panes               ; (two panes: the narrow one)
.endif
        beq :+
        ldx #64
:       stx sideW
        stx listL
        txa                     ; the eject icon: two cards from the edge
        lsr a
        lsr a
        lsr a
        sec
        sbc #2
        sta ejectCard
        txa                     ; the icons' card: one in from the list's
        lsr a                   ; edge; names after it, or near the edge
        lsr a
        lsr a
        clc
        adc #1
        sta iconCard
        ldy #5
        lda tIcons
        bne :+
        ldy #18
:       tya
        clc
        adc listL
        sta nameX
        ldy #8                  ; the sidebar's text: after its icon
        lda tIcons
        bne :+
        ldy #19
:       sty sideTx
        jsr SetGeom             ; (panes.s: two panes' edges, or the list's)
        ldx tbMode              ; the content's top: under the toolbar
        lda #MENU_BOTTOM + 2
        clc
        adc BarH,x
        sta topY
        clc
        adc #8
        sta titleEnd            ; (the title bar: topY to titleEnd - 1)
        lda #7                  ; the path line's baseline: under the title
        ldx tTitle
        cpx #ST_NONE
        beq :+
        lda #15
:       clc
        adc topY
        sta pathY
        ldx #199                ; the bottom: above the status line
        lda tStatus
        bne :+
        ldx #191
:       stx bottom
        lda pathY               ; the list on whole cells (one ink per
        clc                     ; cell): its top in the cell row under the
        adc #3 + 7              ; path line's, its rows ending above the
        and #$F8                ; bottom line's (#35; xinteksik's
        sta listTop             ; suggestion)
        lda bottom              ; rows: the whole ones in
        and #$F8                ; (bottom & $F8) - top
        sec
        sbc listTop
        ldx #0
@rows:  cmp rowH
        bcc :+
        sbc rowH
        inx
        bne @rows
:       stx rows
        lda #1                  ; scrolling a row at a time; the icon view:
        sta step                ; its grid (iconview.s)
        lda viewMode
        cmp #VIEW_ICONS
        bne :+
        jsr IconLayout
:
        lda listTop             ; the scroll strip and its track
        sta stY0
        sta trackTop
        ldx bottom
        dex
        stx stY1
        stx trackBot
        lda tScroll
        bne :+
        lda trackTop
        clc
        adc #STRIP_TOP_PAD
        sta trackTop
        lda trackBot
        sec
        sbc #STRIP_TOP_PAD
        sta trackBot
:       lda trackBot
        sec
        sbc trackTop
        sta trackH
        lda cHead               ; elements drawn inverted (heading boxes
        ldx tHead               ; and bands, the solid title bar, the
        cpx #ST_UNDERLINED      ; status line): their colours swapped, so
        bcs :+                  ; "white on red" is white text on red
        jsr Swap                ; (the user's reading, 2026-11-11)
:       sta cHeadP
        lda cTitle
        ldx tTitle
        cpx #ST_SOLID
        bne :+
        jsr Swap
:       sta cTitleP
        lda cStatus
        jsr Swap
        sta cStatusP
        lda cDesk               ; the ink-only colours on their papers
        and #$0F
        sta tmp
        lda cIcon
        jsr OnPaper
        sta cIconP
        lda cAccent
        jsr OnPaper
        sta cAccentP
        lda cSide
        and #$0F
        sta tmp
        lda cIcon
        jsr OnPaper
        sta cSideIconP
        php                     ; the border
        sei
        lda CPU_PORT
        pha
        lda #RAM_IO
        sta CPU_PORT
        lda VIC_BORDER
        ldx bordSaved
        bne :+
        sta origBorder          ; (GEOS's, for Neutral: kept once)
        inc bordSaved
:       lda cBorder
        sta VIC_BORDER
        pla
        sta CPU_PORT
        plp
        rts

; Swap: A's ink and paper exchanged.
Swap:   asl a                   ; (the nibble swap: twice asl, adc #$80,
        adc #$80                ; rol)
        rol a
        asl a
        adc #$80
        rol a
        rts

; OnPaper: A = ink A on the paper in tmp (a colour byte).
OnPaper:
        asl a
        asl a
        asl a
        asl a
        ora tmp
        rts

        .segment "CODE"

; ThemeName: r1 = built-in theme A's name. Destroys X.
ThemeName:
        tax
        lda NameLo,x
        sta r1L
        lda NameHi,x
        sta r1H
        rts

; --- Colours -------------------------------------------------------------

.if COLS80 = 0                   ; (80 columns: wide.s)
; Paint: cells px0-px1 (columns) by py0-py1 (rows) get colour pcol, in
; the colour matrix and its shadow. Destroys A, X, Y.
Paint:  ldx py0
@row:   jsr RowAt
        ldy px0
@cell:  lda pcol
        sta (cp),y
        sta (shp),y
        cpy px1
        iny
        bcc @cell
        inx
        cpx py1
        beq @row
        bcc @row
        rts

; RowAt: cp and shp at cell row X (X * 40). Destroys A.
RowAt:  lda #0
        sta cp+1
        txa
        asl a                   ; * 8 (row < 32: fits)
        asl a
        asl a
        sta cp
        asl a                   ; * 32
        rol cp+1
        asl a
        rol cp+1
        clc
        adc cp                  ; * 40
        sta cp
        bcc :+
        inc cp+1
:       lda cp
        clc
        adc #<shadow
        sta shp
        lda cp+1
        adc #>shadow
        sta shp+1
        lda cp
        clc
        adc #<COLOR_MATRIX
        sta cp
        lda cp+1
        adc #>COLOR_MATRIX
        sta cp+1
        rts

.endif

; PaintAll: the whole screen in the desk's colours, the menu bar's rows
; in the menu's, the sidebar and the list area as theirs.
PaintAll:
        lda #0
        sta px0
        sta py0
        lda #39
        sta px1
        lda #24
        sta py1
        lda cDesk
        sta pcol
        jsr Paint
        jsr Blank               ; (and the bitmap cleared)
        lda #1
        sta py1
        lda cMenu
        sta pcol
        jsr Paint
        jsr ToolPaint           ; (toolbar.s: its rows, when it is on)
        NOSIDE_BNE @list        ; (two panes: no sidebar)
        jsr PaintSide
@list:  jsr ListCells
        jmp ListRest

; PaintSide: the sidebar's cells (below the menu bar, to the bottom).
PaintSide:
        lda #0
        sta px0
        lda sideW
        jsr Cells
        sec
        sbc #1
        sta px1
        lda topY
        jsr Cells
        sta py0
        lda bottom
        jsr Cells
        sta py1
        lda cSide
        sta pcol
        jmp Paint

; PaintList: the list area cleared (Blank), its cells (desk; the title
; bar's row, the icon column), and the status line's row. ListRest: the
; same after ListCells on an area in the desk's colour (PaintAll).
PaintList:
        jsr ListCells
        lda cDesk
        sta pcol
        jsr Paint
        jsr Blank
ListRest:
        lda tTitle
        cmp #ST_NONE
        beq @icons
        lda topY
        jsr Cells
        sta py0
        sta py1
        lda cTitleP
        sta pcol
        jsr Paint
@icons: lda viewMode            ; the icon column (not in the icon view: it
        cmp #VIEW_ICONS         ; colours its own cells): the list's cell rows
        beq @status
        lda tIcons
        bne @status             ; (on whole cells, Derive), not the
        lda iconCard            ; bottom line's (one ink per cell: the
        sta px0                 ; line would turn blue; #35)
        sta px1
        lda listTop
        jsr Cells
        sta py0
        lda bottom
        jsr Cells
        sta py1
        dec py1                 ; (not the bottom line's cell)
        lda cIconP
        sta pcol
        jsr Paint
@status:
        lda tStatus
        bne @end
        lda #0
        sta px0
        lda #39
        sta px1
        lda #24
        sta py0
        sta py1
        lda cStatusP
        sta pcol
        jmp Paint
@end:   rts

; ListCells: px0-px1, py0-py1 = the list area's cells, the scroll strip's
; card and the bottom line's row with them.
ListCells:
        lda listL
        jsr Cells
        sta px0
        lda paneR+1             ; to the pane's right edge (a card)
        lsr a
        lda paneR
        ror a
        lsr a
        lsr a
        sta px1
        lda topY
        jsr Cells
        sta py0
        lda bottom
        jsr Cells
        sta py1
        rts

.if COLS80 = 0                   ; (80 columns: wide.s)
; Blank: the bitmap under cells px0-px1 by py0-py1 cleared in both
; screens (dispBufferOn as the desktop has it): the first row by the
; CPU, the others by REU DMA from it, by way of the application's
; bank 0 (MoveData's scratch area). As a Rectangle the list's area took
; 14 frames at 1 MHz (#12), so about one. Destroys A, X, Y, r0-r3.
Blank:  ldx py0
        jsr RowAt               ; r0 = (X * 40 + px0) * 8 + SCREEN_BASE
        lda cp
        clc
        adc px0
        sta r0L
        lda cp+1
        adc #0                  ; (px0 < 40: C clear after it)
        sbc #>COLOR_MATRIX - 1
        ldx #3
@mul:   asl r0L
        rol a
        dex
        bne @mul
        adc #>SCREEN_BASE       ; (C clear)
        sta r0H
        stx r1L                 ; (X = 0)
        stx r1H
        stx r3L
        lda px1                 ; r2 = the cells * 8, at most 320
        sec
        sbc px0
        adc #0                  ; (C set: + 1)
        asl a
        asl a
        asl a
        sta r2L
        rol r2H                 ; (bit 8: 256 to 320)
        lda #1
        and r2H
        sta r2H
        tay                     ; the first row: a page when there is one,
        lda #0                  ; then the rest
        cpy #0
        beq @rest
        tay
@page:  sta (r0),y
        iny
        bne @page
        inc r0H
@rest:  ldy r2L
        beq :+                  ; (256 bytes: 32 cells)
@byte:  dey
        sta (r0),y
        bne @byte
:       ldy r2H
        beq :+
        dec r0H
:       jsr StashRAM
        lda py0
        sta r3H
@row:   jsr FetchRAM            ; (keeps r0-r3; the first row once more)
        lda r0H
        pha
        sec
        sbc #>(SCREEN_BASE - BACK_SCR_BASE)
        sta r0H
        jsr FetchRAM
        pla
        sta r0H
        lda r0L                 ; the next row: + 320
        clc
        adc #<320
        sta r0L
        lda r0H
        adc #>320
        sta r0H
        inc r3H
        lda py1
        cmp r3H
        bcs @row
        rts

.endif

; Cells: A = pixel A's cell (A / 8).
Cells:  lsr a
        lsr a
        lsr a
        rts

; Neutral: the whole colour matrix in GEOS's colours (screencolors) and
; GEOS's border, for a desk accessory or a program (the shadow keeps the
; desktop's for its return).
Neutral:
.if COLS80
        jsr MonoMode            ; (programs start in monochrome, as in GEOS)
.endif
        ldx #0
        lda screencolors
@c:     sta COLOR_MATRIX,x
        sta COLOR_MATRIX + $100,x
        sta COLOR_MATRIX + $200,x
        sta COLOR_MATRIX + $2E8,x
        inx
        bne @c
        lda origBorder
; SetBorder: the VIC's border A. ThemeBorder: the theme's (open.s Back:
; a desk accessory leaves GEOS's, Neutral; the user's hand test
; 2026-12-05). Destroy A, X.
SetBorder:
        php
        sei
        pha
        lda CPU_PORT
        tax
        lda #RAM_IO
        sta CPU_PORT
        pla
        sta VIC_BORDER
        stx CPU_PORT
        plp
        rts
ThemeBorder:
.if COLS80
        jsr ColourMode          ; (back from a program: Redraw paints)
.endif
        lda cBorder
        jmp SetBorder

.if COLS80 = 0                   ; (80 columns: wide.s)
; MenuCells: cells px0-px1 by py0-py1 in the menu bar's colours (the
; matrix only: the shadow keeps the desktop's), under a menu or one of
; the desktop's dialogs (the user, 2026-11-11: themed, with any palette;
; desk accessories and programs keep GEOS's, Neutral).
MenuCells:
        ldx py0
@row:   jsr RowAt
        ldy px0
@cell:  lda cMenu
        sta (cp),y
        cpy px1
        iny
        bcc @cell
        inx
        cpx py1
        beq @row
        bcc @row
        rts

; ShadowCells: cells px0-px1 by py0-py1 back from the shadow.
ShadowCells:
        ldx py0
@row:   jsr RowAt
        ldy px0
@cell:  lda (shp),y
        sta (cp),y
        cpy px1
        iny
        bcc @cell
        inx
        cpx py1
        beq @row
        bcc @row
        rts

.endif

; Dialog: DoDlgBox (r0 = the dialog) with the menu bar's colours under
; it (a DEF_DB_POS box and its shadow); the desktop's back afterwards. r0L =
; DoDlgBox's result, as from DoDlgBox.
Dialog: jsr DlgCells
        jsr MenuCells
        lda #DLG_X0             ; the two corners its shadow leaves free keep
        sta px1                 ; the desktop's colours (a white block there
        lda #DLG_Y1             ; on a coloured sidebar, 2027-01-01): lower
        sta py0                 ; left,
        jsr ShadowCells
        lda #DLG_X1             ; and upper right
        sta px0
        sta px1
        lda #DLG_Y0
        sta py0
        sta py1
        jsr ShadowCells
        jsr BusyPause           ; (icons.s: the arrow while it is open)
        jsr DoDlgBox
        jsr BusyResume
        jsr DlgCells
        jmp ShadowCells
DlgCells:
        lda #DLG_X0
        sta px0
        lda #DLG_X1
        sta px1
        lda #DLG_Y0
        sta py0
        lda #DLG_Y1
        sta py1
        rts
DLG_X0          = 64 / 8        ; DEF_DB_POS: x 64-255, y 32-127, and the
DLG_X1          = (255 + 8) / 8 ; shadow 8 pixels right and below
DLG_Y0          = 32 / 8
DLG_Y1          = (127 + 8) / 8

; Recover (RecoverVector): RecoverRectangle, then the rectangle's cells
; back from the shadow (menus and dialogs closing). r2-r4 as GEOS
; passes them: y r2L-r2H, x r3-r4. A submenu lies partly on the menu it came
; from, which stays open: that one's cells in the menu bar's colours again
; (the user's hand test, 2026-12-26). Falls into MenuNeutral.
Recover:
        lda r2L
        jsr Cells
        sta py0
        lda r2H
        jsr Cells
        sta py1
.if COLS80 = 0
        lda r3H
        lsr a
        lda r3L
        ror a
        lsr a
        lsr a
        sta px0
        lda r4H
        lsr a
        lda r4L
        ror a
        lsr a
        lsr a
        sta px1
.endif
.if COLS80
        jsr RecoverPixels       ; (wide.s: x in pixels; px0, px1 too)
.else
        jsr RecoverRectangle
.endif
        jsr ShadowCells
        lda menuNumber          ; (still the closing menu's)
        cmp #2
        bne NotSub
        lda #<geosMenu          ; geos > GeoUltra, or one of view's
        ldx #>geosMenu
        ldy px0
        cpy #SYS_CELL + 1
        bcc :+
        lda #<viewMenu
        ldx #>viewMenu
:       sta r0L
        stx r0H

; MenuNeutral: the menu table at r0 (a DYN_SUB_MENU routine's result)
; gets the menu bar's colours under it before GEOS draws it; Recover
; gives the
; desktop's back when it closes. r0 kept.
MenuNeutral:
        ldy #0                  ; top, bottom, left (word), right (word)
        lda (r0),y
        jsr Cells
        sta py0
        iny
        lda (r0),y
        jsr Cells
        sta py1
        iny
        lda (r0),y              ; (x < 256 for the desktop's menus)
        jsr Cells
.if COLS80
        lsr a                   ; (menus are in pixels, a cell has 16)
.endif
        sta px0
        ldy #4
        lda (r0),y
        sta tmp
        iny
        lda (r0),y
        lsr a
        lda tmp
        ror a
        lsr a
        lsr a
.if COLS80
        lsr a
.endif
        sta px1
        jmp MenuCells
NotSub: rts
.if COLS80
SYS_CELL        = SYS_L / 16    ; the cell geos > GeoUltra starts in
.else
SYS_CELL        = SYS_L / 8
.endif

; --- The clock ------------------------------------------------------------

; ClockTick (appMain): a new sort order (sortDue, from a click in
; overlay 8) saved and the list sorted again (two panes: both read
; again; the disk's own order: read again too); a list waiting to be sorted sorted (list.s, SortNow); the
; clock drawn again when the minute changed.
ClockTick:
.if COLS80
        jsr MouseUnits
        jsr PanelTick
.endif
        asl fontDue             ; ($80 or 0; the first pass after the start:
        bcc :+                  ; fontact.s's import, its question over the
                                ; drawn desktop)
        jsr FontImport
:       bit guTaskBack          ; (back from the task popup: the tasks'
        bpl :+                  ; count again, list.s TaskInd; only
        lsr guTaskBack          ; ever $80: lsr clears bit 7, 2 bytes
        jsr TaskBack            ; less, room for PaneNames, #59); drives
                                ; changed there: drawn too (taskback.s)
:       lsr sortDue             ; (only ever 1, listin.s: lsr clears it)
        bcc @sort
        jsr SortSave            ; (overlay 4: sort=)
        lda panes
        bne @read               ; (its active pane sorted at the next tick)
        lda sortMode            ; the disk's own order (SORT_OFF, never with
        cmp #SORT_OFF           ; SORT_REV): only the disk has it now
        bne :+
@read:  jmp Reread              ; (panes.s)
:       inc sortPending
@sort:  lda sortPending         ; (list.s: a folder read, to be sorted;
        beq :+                  ; here, in MainLoop, an overlay may run:
                                ; never in a dialog, as DoDlgBox clears
                                ; appMain while it runs, dialog.s)
        jsr SortNow
:       lda guMouse2            ; the right button pressed (the 1351
        and #$40                ; driver sets bit 6, the reader clears it):
        beq :+                  ; the context menu (list.s)
        php
        sei
        lda guMouse2
        and #$FF - $40
        sta guMouse2
        plp
        jmp RightPress
:       lda lettersDue          ; two panes drawn: their drive letters
        beq :+                  ; (here, as ListDraw also runs inside
        jsr PaneLetters         ; overlays; listin.s, overlay 8) and
        jmp PaneNames           ; their disk names (pnames.s, overlay 6)
:       lda minutes
        cmp lastMin
        beq :+
        jmp ClockDraw           ; (overlay 5, tooldraw.s)
:       jmp SpoolTick           ; (spool.s: once a second)


; TextWidth: r2 = the width of the text at r0 in the current font
; (boldOn: a pixel more per character; control codes below 32 not
; counted). Destroys A, X, Y.
TextWidth:
        lda #0
        sta r2L
        sta r2H
        ldy #0
@ch:    lda (r0),y
        beq @end
        cmp #32
        bcc @next
        sty tmp
        jsr GetCharWidth
        clc
        adc boldOn
        adc r2L
        sta r2L
        bcc :+
        inc r2H
:       ldy tmp
@next:  iny
        bne @ch
@end:
.if COLS80
        jmp HalfWidth           ; (in the layout's units)
.else
        rts
.endif

BarH:           .byte 16, 8, 0  ; the toolbar's height by tbMode

Name0:  .byte "GeoUltra", 0
Name1:  .byte "GEOS classic", 0
Name2:  .byte "Flat", 0
Name3:  .byte "Detailed", 0
Name4:  .byte "Night", 0
Name5:  .byte "Mono", 0
Name6:  .byte "Wheels", 0
NameLo: .byte <Name0, <Name1, <Name2, <Name3, <Name4, <Name5, <Name6
NameHi: .byte >Name0, >Name1, >Name2, >Name3, >Name4, >Name5, >Name6
        .assert * - NameHi = THEMES_N, error, "theme.s: a name per built-in theme"

        .segment "DATA"

; The theme record (THM_LEN bytes, in Themes' order; themefile.s): at
; the start GeoUltra's, the built-in default
tMenu:          .byte 1
tSide:          .byte 0
tHead:          .byte 0
tTitle:         .byte 0
tRows:          .byte 9
tCols:          .byte 0
tIcons:         .byte 0
tSel:           .byte 0
tCur:           .byte 0
tScroll:        .byte 0
tStatus:        .byte 0
cBorder:        .byte 15
cDesk:          .byte $BF
cMenu:          .byte $BF
cSide:          .byte $BF
cHead:          .byte $1E
cTitle:         .byte $BF
cIcon:          .byte 6
cSel:           .byte $14
cAccent:        .byte 6
cStatus:        .byte $1C
cToolbar:       .byte $BF         ; (the toolbar's row: ink << 4 | paper)
cProgs:         .byte $BF         ; programs' colours (themefile.s: to the
                                  ; kernal's progColours and screencolors)
cIconT:         .res ITYPES_N, ITYPE_NONE ; after the record (THM_LEN): the
                                ; icon view's ink by type (apps, documents,
                                ; desk accessories, system, folders and
                                ; drives, Ultimate files; iconview.s),
                                ; ITYPE_NONE: the desk's (themefile.s)
        .assert cIconT - tMenu = THM_LEN, error, "cIconT: right after the record"
tByType:        .byte 0         ; icons-bytype: 0 on, 1 off (cIconT unused)
        .assert tByType - tMenu = 29, error, "tByType: themefile.s's LStyle"

; Derived (Derive)
themeNo:        .byte 0
cIconP:         .byte 0         ; icon ink on the desk's paper
cSideIconP:     .byte 0         ; and on the sidebar's
cAccentP:       .byte 0
cHeadP:         .byte 0         ; the colours painted for headings, the
cTitleP:        .byte 0         ; title bar and the status line (swapped
cStatusP:       .byte 0         ; where drawn inverted)
sideW:          .byte 80        ; the sidebar's width (its line at sideW - 1)
listL:          .byte 80        ; the list area's left edge
ejectCard:      .byte 8         ; the eject icon's card in the sidebar
iconCard:       .byte 11        ; the list's icon column (a card)
nameX:          .byte 98        ; the list's names
sideTx:         .byte 19        ; the sidebar's text
pathY:          .byte 31        ; the path line's baseline
listTop:        .byte 35        ; the first row's top
rowH:           .byte 9
rows:           .byte 17        ; whole rows that fit
bottom:         .byte 191       ; the last pixel row above the status line
stY0:           .byte 35        ; the scroll strip
stY1:           .byte 190
trackTop:       .byte 44        ; its thumb's track
trackBot:       .byte 181
trackH:         .byte 137
boldOn:         .byte 0         ; TextWidth: 1 with SET_BOLD
origBorder:     .byte 0
bordSaved:      .byte 0
lastMin:        .byte $FF       ; the minute shown ($FF: the bar just painted)
lastDay:        .byte 0         ; the day shown (ClockDraw)
clockX:         .word 200       ; the clock text's left edge (tooldraw.s,
                                ; ClockDraw; 200 before a first text)
clockMode:      .byte 0         ; the clock: CLOCK_ON, CLOCK_OFF
viewMode:       .byte COLS80 * VIEW_DETAILED ; the list: 0 list, 1 icons, 2 detailed
tbMode:         .byte TB_TWO    ; the toolbar (TB_*; a view option)
topY:           .byte 32        ; the content's top (under the toolbar)
titleEnd:       .byte 40        ; the title bar's end (topY + 8)
stripL:         .word STRIP_LEFT ; the list's scroll strip (its left edge),
listR:          .word STRIP_LEFT - 3 ; the list's right edge,
lettersDue:     .byte 0         ; list.s PaneMark: the letters to draw
sortDue:        .byte 0         ; listin.s: the order changed by a click
                                ; (ClockTick: saved, sorted, drawn)
rootsSeen:      .byte 0         ; listin.s: the Ultimate's roots (0 not yet
                                ; counted, 1 none, 2 some: ROOTS_SEEN), above
                                ; them the letters a pane's path line has
paneR:          .word SCREEN_RIGHT ; the list area's (with the strip) right
                                ; edge: the whole list now; a pane's with
                                ; two panes (DESKTOP.md)
at:             .byte 0
tmp:            .byte 0
px0:            .byte 0
px1:            .byte 0
py0:            .byte 0
py1:            .byte 0
pcol:           .byte 0

        .segment "BSS"

.if COLS80
shadow          = COLOR_MATRIX  ; (the VIC-II's, not shown in 80 columns)
.else
shadow:         .res 1000       ; the desktop's colours (Paint)
.endif

        .segment "BSS"

fontDue:        .res 1          ; $80: FontImport at the next tick (desktop.s
                                ; Start sets it; ClockTick clears it)
