; GeoUltra Desktop in 80 columns (C128; docs/design/C128.md, "The 80-column
; desktop"): the layer between the desktop's layout and the kernal. The
; layout keeps the C64's units, 0 to 319 across; one unit is two pixels of
; the VDC's screen (GEOS 128's DOUBLE_W, ADD1_W), so the sidebar's 80 are
; 160 pixels, and 128 with two panes. Text is not doubled: its width in
; units is half its pixels, which gives the room for the wide list. Only
; assembled into build/desktop80 (COLS80 = 1, desktop.inc: the names below
; are then these routines instead of the jump table's entries).

WIDE_SELF       = 1

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"

.if COLS80

        .export Rectangle, FrameRectangle, InvertRectangle, RecoverRectangle
        .export HorizontalLine, VerticalLine, BitmapUp, PutString, IsMseInRegion
        .export mouseUnits, MouseUnits, LoopMouse, Blank, Paint, WideStrip, HalfWidth
        .export WideCols, WideHeads, MenuCells, ShadowCells, ColourMode, MonoMode, RecoverPixels
        .export RecoverUnits, MenuUnits, PutChar, InSide
        .import sideW, panes, viewMode, sortPending, cur, Panel
        .import SizeText, RightAtSize, stBuf
        .export PaneSize, PanelTick, panelDue, statR, colShift, noCols
        .import Recover
        .import cMenu, shadow
        .importzp shp

VDC_CLR2        = 2             ; 640 x 200, a colour for 8 x 8 pixels (vdc.inc)
        .import entryInfo, ry, listR, pathY, HeadBold, TextNo, TimeText, DateEnd
        .import textBuf, dateBuf
        .import px0, px1, py0, py1, pcol, stripL, stY0, stY1, StripByte

DOUBLE_W        = $80           ; in a word's high byte: x doubled
ADD1_W          = $20           ; and one more (a right edge)
DOUBLE_B        = $80           ; the same in a byte (cards)

        .segment "CODE"

; Spans: r3 doubled, r4 doubled and one more: the unit's second pixel; the
; units kept for Units. Keeps A, X, Y (the line routines' pattern in A).
Spans:  pha
        lda r3L
        sta units
        lda r3H
        sta units+1
        ora #DOUBLE_W
        sta r3H
        lda r4L
        sta units+2
        lda r4H
        sta units+3
        ora #DOUBLE_W | ADD1_W
        sta r4H
        pla
        rts

; Units: r3 and r4 in units again (callers go on with them). Keeps A, X,
; Y and the flags.
Units:  php
        pha
        lda units
        sta r3L
        lda units+1
        sta r3H
        lda units+2
        sta r4L
        lda units+3
        sta r4H
        pla
        plp
        rts

Rectangle:
        jsr Spans
        jsr $C124
        jmp Units
FrameRectangle:
        jsr Spans
        jsr $C127
        jmp Units
InvertRectangle:
        jsr Spans
        jsr $C12A
        jmp Units
RecoverRectangle:
        jsr Spans
        jsr $C12D
        jmp Units
HorizontalLine:
        jsr Spans
        jsr $C118
        jmp Units
VerticalLine:
        jsr Spans
        pha
        lda units+1             ; (r3 is the lines here, not an x)
        sta r3H
        pla
        jsr $C121
        jmp Units
IsMseInRegion:
        jsr Spans
        jsr $C2B3
        jmp Units

; BitmapUp: at the unit's card, each pixel doubled (until the icons drawn
; for 80 columns are there).
BitmapUp:
        lda r1L
        ora #DOUBLE_B
        sta r1L
        lda r2L
        ora #DOUBLE_B
        sta r2L
        jmp $C142

; PutString, PutChar: r11 and rightMargin in units; the margin afterwards the
; whole width in units again, as the callers leave it, and r11 where the
; text ended.
PutString:
        jsr TextIn
        jsr $C148
        jmp TextOut
PutChar:
        pha
        jsr TextIn
        pla
        jsr $C145
TextOut:
        lda #<SCREEN_RIGHT
        sta rightMargin
        lda #>SCREEN_RIGHT
        sta rightMargin+1
        lsr r11H
        ror r11L
        rts
TextIn: lda r11H
        ora #DOUBLE_W
        sta r11H
        lda rightMargin         ; * 2 + 1
        sec
        rol a
        sta rightMargin
        rol rightMargin+1
        rts

; InSide: C clear when the pointer is on the sidebar. Destroys A.
InSide: lda mouseUnits+1
        cmp #1
        bcs :+
        lda mouseUnits
        cmp sideW
:       rts

; PanelTick (theme.s ClockTick, each MainLoop): the information panel
; (infobox.s) drawn when the list was (panelDue), and once the cursor has
; been on another entry for half a second: Sleep only looks and marks, as
; it may wake in a dialog, where appMain and so this does not run. Not
; under an open menu. The entries' low bytes are enough: from one to
; another 256 further the list is drawn.
PanelTick:
        lda viewMode            ; (VIEW_PANEL, one list)
        ora panes
        ora menuNumber
        ora sortPending
        bne @end
        lda panelDue
        bne @draw
        lda panelWait
        bne @end
        lda cur
        cmp panelCur
        beq @end
        inc panelWait           ; (one Sleep at a time)
@sleep: lda cur
        sta seen
        lda #PANEL_DELAY
        sta r0L
        lda #0
        sta r0H
        jsr Sleep               ; (back to the caller; from here later)
        lda cur
        cmp seen
        bne @sleep              ; (moved on: the same again)
        lsr panelWait           ; (1: 0)
        inc panelDue
@end:   rts
@draw:  lda #0
        sta panelDue
        lda cur
        sta panelCur
        jmp Panel               ; (overlay 10)

; PaneSize (list.s RowTexts, two panes): the entry's size at the right end
; of row ry.
PaneSize:
        jsr SizeText
        bcs @end
        jsr RightAtSize         ; r2 = its width
        lda listR
        sec
        sbc r2L
        sta r11L
        lda listR+1
        sbc #0
        sta r11H
        lda ry
        clc
        adc #BASELINE
        sta r1H
        lda #<stBuf
        sta r0L
        lda #>stBuf
        sta r0H
        jmp PutString
@end:   rts

PANEL_DELAY     = 30            ; jiffies
Sleep           = $C199

; HalfWidth: r2 = a text's pixels: its units, rounded up. (theme.s
; TextWidth.) Destroys A.
HalfWidth:
        lsr r2H
        ror r2L
        bcc :+
        inc r2L
        bne :+
        inc r2H
:       rts

; MouseUnits: mouseUnits = the pointer's x in units; called where the
; kernal comes in: a press, a key, MainLoop (appMain). Destroys A.
MouseUnits:
        lda $3B                 ; mouseXPos
        lsr a
        sta mouseUnits+1
        lda $3A
        ror a
        sta mouseUnits
        rts

; LoopMouse: the same in a loop of our own, where MainLoop does not come by
; to draw the pointer and the dragged icon: the kernal's extension + 35
; does (folders.s). Destroys A, X, Y.
LoopMouse:
        lda feVec
        clc
        adc #SPRITES80 - FE_ENTRY
        sta @draw+1
        lda feVec+1
        adc #0
        sta @draw+2
@draw:  jsr $FFFF
        jmp MouseUnits
FE_ENTRY        = 30            ; (feVec: guExtTable + 30)
SPRITES80       = 35
        .import feVec

; The colours: the VDC's attributes, 8 x 8 pixels each, so two for a cell
; of the layout (px0-px1 by py0-py1, as on the C64); the shadow holds the
; desktop's colours in the C64's numbers, as there.

; ColourMode: 80 columns in colour (with 64 KB of VDC RAM; else the kernal
; stays in monochrome and the colours do nothing). Destroys A, X, Y, r5.
ColourMode:
        lda #VDC_CLR2
        bne :+                  ; (always)
MonoMode:
        lda #0
:       jmp $C2F5               ; SetColorMode

; Paint: the cells in colour pcol, and in the shadow. MenuCells: in the
; menu bar's colours, the shadow kept. ShadowCells: back from the shadow.
; Destroy A, X, Y, r2-r5, r11L.
Paint:  ldx py0
@row:   jsr ShadowRow
        ldy px0
@cell:  lda pcol
        sta (shp),y
        cpy px1
        iny
        bcc @cell
        inx
        cpx py1
        bcc @row
        beq @row
        lda pcol
        bcs PaintAs             ; (always)
MenuCells:
        lda cMenu
PaintAs:
        sta run
        lda px0
        sta runL
        lda px1
        sta runR
        lda py0
        ldx py1
        jmp Run
ShadowCells:
        lda py0
        sta runY
@row:   ldx runY
        jsr ShadowRow
        ldy px0
@start: sty runL                ; a run of cells with one colour
        lda (shp),y
        sta run
@next:  sty runR
        iny
        cpy px1
        beq @same
        bcs @put
@same:  lda (shp),y
        cmp run
        beq @next
@put:   tya
        pha
        lda runY
        tax
        jsr Run
        ldx runY
        jsr ShadowRow
        pla
        tay
        cpy px1
        bcc @start
        beq @start
        inc runY
        lda py1
        cmp runY
        bcs @row
        rts

; Run: cells runL-runR in the cell rows A to X get colour run.
Run:    asl a
        asl a
        asl a
        sta r2L
        txa
        asl a
        asl a
        asl a
        ora #7
        sta r2H
        lda runL
        jsr Sixteen
        sta r3L
        stx r3H
        lda runR
        jsr Sixteen
        ora #15
        sta r4L
        stx r4H
        lda run
        lsr a
        lsr a
        lsr a
        lsr a
        tax
        lda VdcInk,x
        asl a
        asl a
        asl a
        asl a
        sta runL
        lda run
        and #$0F
        tax
        lda VdcPaper,x
        ora runL
        jmp $C2FB               ; ColorRectangle

; Sixteen: A/X (low, high) = A * 16.
Sixteen:
        pha
        lsr a
        lsr a
        lsr a
        lsr a
        tax
        pla
        asl a
        asl a
        asl a
        asl a
        rts

; ShadowRow: shp = the shadow of cell row X (X * 40). Destroys A.
ShadowRow:
        lda #0
        sta shp+1
        txa
        asl a
        asl a
        asl a
        sta shp
        asl a
        rol shp+1
        asl a
        rol shp+1
        clc
        adc shp
        sta shp
        bcc :+
        inc shp+1
:       lda shp
        clc
        adc #<shadow
        sta shp
        lda shp+1
        adc #>shadow
        sta shp+1
        rts

; The C64's sixteen colours on the VDC's (RGBI). As ink, dark grey is
; black: on the VDC's two greys text in it is hard to read.
VdcInk: .byte 0, 15, 8, 7, 10, 4, 2, 13, 12, 12, 9, 0, 1, 5, 3, 14
VdcPaper:
        .byte 0, 15, 8, 7, 10, 4, 2, 13, 12, 12, 9, 1, 14, 5, 3, 14

; RecoverUnits, MenuUnits: theme.s's Recover and MenuNeutral for the desktop's
; own boxes (context menu, drive list), whose x are in units: those two take
; pixels, as the kernal's menus and dialogues give them.
RecoverUnits:
        asl r3L
        rol r3H
        sec
        rol r4L
        rol r4H
        jmp Recover
MenuUnits:
        ldy #0
        lda (r0),y
        jsr Eighth
        sta py0
        iny
        lda (r0),y
        jsr Eighth
        sta py1
        iny
        lda (r0),y              ; (x < 256, as in MenuNeutral)
        jsr Eighth
        sta px0
        ldy #5
        lda (r0),y
        lsr a
        dey
        lda (r0),y
        ror a
        lsr a
        lsr a
        sta px1
        jmp MenuCells
Eighth: lsr a
        lsr a
        lsr a
        rts

; RecoverPixels (theme.s Recover, from the kernal: x in pixels): the
; rectangle back, px0 and px1 its cells.
RecoverPixels:
        ldx #2
@x:     lda r3H,x               ; (r3, then r4 at + 2)
        and #$03
        lsr a
        sta runL
        lda r3L,x
        ror a
        lsr runL
        ror a
        lsr a
        lsr a
        cpx #0
        beq :+
        sta px1
        ldx #0
        beq @x                  ; (always)
:       sta px0
        jmp $C12D

; Blank: cells px0-px1 by py0-py1 cleared. Destroys what Rectangle does.
Blank:  lda #0
        jsr SetPattern
        lda py0
        asl a
        asl a
        asl a
        sta r2L
        lda py1
        asl a
        asl a
        asl a
        ora #7
        sta r2H
        lda #0
        sta r3H
        sta r4H
        lda px0
        asl a
        asl a
        asl a
        rol r3H
        sta r3L
        lda px1
        asl a
        asl a
        asl a
        rol r4H
        ora #7
        sta r4L
        jmp Rectangle

; WideStrip (list.s Strip: r2 the thumb's lines, its pattern set): the
; strip's lines, 8 pixels wide, in the right half of its card.
WideStrip:
        ldx stY0                ; on the background screen, then shown: a
@addr:  jsr GetScanLine         ; byte a line at r6, from the screen's start
        lda stripL+1            ; and at its second part
        lsr a
        lda stripL
        ror a
        lsr a
        sec                     ; (+ 1: the card's right half)
        adc r6L
        sta r6L
        bcc @line
        inc r6H
@line:  jsr StripByte
        ldy #0
        sta (r6),y
        cpx stY1
        bcs @show
        inx
        cpx #BACK_SPLIT
        beq @addr
        lda r6L
        clc
        adc #SCREEN_BYTES
        sta r6L
        bcc @line
        inc r6H
        bcs @line               ; (always)
@show:  stx r2H
        lda stY0
        sta r2L
        ldy stripL+1
        lda stripL
        ora #4                  ; (a multiple of 8)
        sta r3L
        sty r3H
        ora #3
        sta r4L
        sty r4H
        jsr RecoverRectangle
        lda #0
        jmp SetPattern
BACK_SPLIT      = 100           ; the background screen's second part
SCREEN_BYTES    = 80            ; a line

; WideCols (list.s RowTexts, after Columns): an entry's type at COL_TYPE,
; a GEOS file's time at COL_TIME, on row ry. Destroys A, X, Y, r0-r2, r11,
; textBuf, dateBuf.
WideCols:
        lda entryInfo + FI_KIND
        cmp #K_GEOS
        bne @kind
        lda entryInfo + FI_GTYPE
        beq @geos
        cmp #GTYPES_N
        bcs @geos
        adc #KINDS_N - 1        ; (C clear; as infobox.s KindLine)
        bne @text
@geos:  lda #K_GEOS
@kind:  cmp #KINDS_N
        bcc @text
        lda #KINDS_N - 1
@text:  clc
        adc #<T_KIND_ROOT
        tay
        lda #0
        adc #>T_KIND_ROOT
        tax
        tya
        jsr TextNo
        ldx #0                  ; ("Kind: folder", the info box's: what is
@colon: lda textBuf,x           ; after its colon and space; without one
        beq @whole              ; the whole text)
        inx
        cmp #':'
        bne @colon
        inx
        bne :+                  ; (always)
@whole: ldx #0
:       lda ry
        clc
        adc #BASELINE
        sta r1H
        txa
        clc
        adc #<textBuf
        sta r0L
        lda #>textBuf
        adc #0
        jsr TypeAt1
        lda entryInfo + FI_KIND
        cmp #K_GEOS
        bne @end
        lda entryInfo + FI_DATE + 1
        beq @end                ; (no date: no time)
        cmp #13
        bcs @end
        ldy #0
        lda entryInfo + FI_DATE + 3
        ldx entryInfo + FI_DATE + 4
        jsr TimeText
        jsr DateEnd
        lda ry
        clc
        adc #BASELINE
        sta r1H
        lda #<dateBuf
        ldx #>dateBuf
        bne TimeAt              ; (always)
@end:   rts

; WideHeads (list.s Header): "Type" and "Time" on the path line; Type is
; bold when the list is sorted by it.
WideHeads:
        lda #SORT_TYPE
        jsr HeadBold
        lda #<T_THM_TYPE
        ldx #>T_THM_TYPE
        jsr TextNo
        lda pathY
        sta r1H
        jsr TypeAt
        lda #SORT_DATE
        jsr HeadBold
        lda #<T_LANG_TIME
        ldx #>T_LANG_TIME
        jsr TextNo
        lda pathY
        sta r1H
        lda #<textBuf
        ldx #>textBuf
; TimeAt: the text at A/X at COL_TIME, baseline r1H, clipped at the
; list's right edge. TypeAt: textBuf at COL_TYPE.
TimeAt: sta r0L
        stx r0H
        lda #<COL_TIME
        sta r11L
        lda #>COL_TIME
        sta r11H
        lda listR
        sta rightMargin
        lda listR+1
        sta rightMargin+1
        jmp PutString
TypeAt: lda #<textBuf
        sta r0L
        lda #>textBuf
TypeAt1:                        ; (r0L set, A = r0H)
        sta r0H
        lda #COL_TYPE
        sta r11L
        lda #0
        sta r11H
        sta rightMargin+1
        lda #COL_TYPE_END
        sta rightMargin
        jmp PutString

        .segment "DATA"

panelDue:       .byte 0         ; 1: to be drawn
panelWait:      .byte 0         ; 1: a Sleep runs

        .segment "BSS"

mouseUnits:     .res 2
panelCur:       .res 1          ; the panel's entry
seen:           .res 1          ; the cursor when Sleep began
noCols:         .res 1          ; not 0: the list without columns (COLS_Q)
statR:          .res 2          ; the status line's right end (panes.s SetGeom)
colShift:       .res 1          ; the columns' places: that much to the left
run:            .res 1          ; Run: its colour, cells, row
runL:           .res 1
runR:           .res 1
runY:           .res 1
units:          .res 4          ; Spans: r3 and r4

.endif
