; GeoUltra Settings in 80 columns (COLS80 = 1: build/settings80,
; the C128's; the user's choice on mock-ups, 2026-12-25: groups and tabs as on
; the C64, a panel at the right that explains; docs/design/SETTINGS.md, "80
; columns"). The same sources: they reckon in the units of the 320-pixel
; layout, and the calls that take an x come here (settings.inc). `scale` says
; what a unit is:
;   SCALE_PAGE   3 pixels for 2 units: x 0-319 are the left three quarters, up
;                to 426 (FULL_RIGHT) the whole screen. The 80-column system
;                font is at most 1.5 times as wide as the 40-column one.
;   SCALE_CELLS  the page (x 82 on) 2 pixels a unit: colours are in cells of 8
;                pixels, the swatches and the REU's banks each two of them.
;   SCALE_BOX    2 pixels a unit: a dialogue box, whose place GEOS doubles.
; The colours: the sources write the VIC-II's colour matrix, which nobody sees
; in 80 columns; Flush puts it on the VDC's cells. Own code.

WIDE_SELF       = 1
        .include "geos.inc"
        .include "settings.inc"
.if COLS80
        .export HorizontalLine, VerticalLine, Rectangle, FrameRectangle
        .export InvertRectangle, RecoverRectangle, IsMseInRegion, BitmapUp, PutChar, PutString
        .export mouseUnits, scale, flushDue, PageScale, MouseUnits, Flush, ColourMode
        .export BoxColours, UnitsUp, Pixels
        .import noteHi, pcol
        .import page

VDC_CLR2        = 2             ; 640 x 200, a colour for 8 x 8 pixels (vdc.inc)
SetColorMode    = $C2F5         ; GEOS 128's jump table
ColorRectangle  = $C2FB
SPLIT           = SIDE_LINE     ; SCALE_CELLS: the page's units from here on
SPLIT_OFF       = 40            ; 2 * x - 40: 82 -> 124, near 82 * 3 / 2

        .segment "CODE"

ColourMode:
        lda #0
        sta noteHi              ; (BSS is not cleared)
        sta scale
        sta flushDue
        lda #VDC_CLR2           ; (with 16 KB the kernal stays monochrome)
        jmp SetColorMode

; PageScale: scale = page X's. Destroys A.
PageScale:
        lda #SCALE_PAGE
        cpx #PAGE_THEME
        beq :+
        cpx #PAGE_REU
        bne :++
:       lda #SCALE_CELLS
:       sta scale
        rts

; Pixels: A/X = the units A/X (low, high) in pixels, at most 640 (just past
; the screen: Spans takes one off). Destroys
; nothing else.
Pixels: sta pxL
        stx pxH
        lda scale
        beq @half
        cmp #SCALE_BOX
        beq @double
        lda pxL                 ; the page's part?
        cmp #<SPLIT
        lda pxH
        sbc #>SPLIT
        bcc @half
        jsr @twice
        sec
        sbc #SPLIT_OFF
        bcs @max
        dex
        bcc @max                ; (always)
@double:
        jsr @twice
        jmp @max
@half:  lda pxH                 ; x + x / 2
        lsr a
        tax
        lda pxL
        ror a
        clc
        adc pxL
        pha
        txa
        adc pxH
        tax
        pla
@max:   cpx #>640
        bcc @end
        bne @edge
        cmp #<640
        bcc @end
@edge:  lda #<640
        ldx #>640
@end:   rts
@twice: lda pxH
        lsr a                   ; (C: 0; x is below 512)
        lda pxL
        asl a
        pha
        lda pxH
        rol a
        tax
        pla
        rts

; UnitsUp: A = a width of A/X pixels in units, rounded up (at most 255).
UnitsUp:
        ldy scale
        beq @thirds
        clc
        adc #1
        bcc :+
        inx
:       sta pxL
        txa
        lsr a
        lda pxL
        ror a
        rts
@thirds:
        sta pxL                 ; (2 * x + 2) / 3
        txa
        asl pxL
        rol a
        tax
        lda pxL
        clc
        adc #2
        bcc Third
        inx
; Third: A/X = A/X / 3; A its low byte. Destroys Y.
Third:  sta pxL
        stx pxH
        lda #0
        ldy #16
@bit:   asl pxL
        rol pxH
        rol a
        cmp #3
        bcc :+
        sbc #3
        inc pxL
:       dey
        bne @bit
        lda pxL
        ldx pxH
        rts

; Units: A/X = the pixel A/X in units (rounded down). Destroys Y.
Units:  ldy scale
        beq @thirds
        cpy #SCALE_BOX
        beq @halve
        cpx #0                  ; left of the page's part: as SCALE_PAGE
        bne :+
        cmp #2 * SPLIT - SPLIT_OFF
        bcc @thirds
:       clc
        adc #SPLIT_OFF
        bcc @halve
        inx
@halve: sta pxL
        txa
        lsr a
        tax
        lda pxL
        ror a
        rts
@thirds:
        sta pxL
        txa
        asl pxL
        rol a
        tax
        lda pxL
        jmp Third

; MouseUnits: mouseUnits = the pointer's x in units. Destroys A, X, Y.
MouseUnits:
        lda $3A                 ; mouseXPos
        ldx $3B
        jsr Units
        sta mouseUnits
        stx mouseUnits+1
        rts

; Spans: r3 the first pixel of its unit, r4 the last one of its; the units
; kept for Back, which puts them back: callers go on with them. Both keep A,
; X, Y; Back the flags too.
Spans:  pha
        txa
        pha
        lda r3L
        sta units
        ldx r3H
        stx units+1
        jsr Pixels
        sta r3L
        stx r3H
        lda r4L
        sta units+2
        ldx r4H
        stx units+3
        clc
        adc #1
        bcc :+
        inx
:       jsr Pixels
        sec
        sbc #1
        bcs @set
        dex
@set:   sta r4L
        stx r4H
        pla
        tax
        pla
        rts
Back:   php
        pha
        txa
        pha
        ldx #3
:       lda units,x
        sta r3L,x
        dex
        bpl :-
        pla
        tax
        pla
        plp
        rts
        .assert r4L = r3L + 2, error, "wide.s: r3 and r4"

Rectangle:
        jsr Spans
        jsr $C124
        jmp Back
FrameRectangle:
        jsr Spans
        jsr $C127
        jmp Back
InvertRectangle:
        jsr Spans
        jsr $C12A
        jmp Back
RecoverRectangle:
        jsr Spans
        jsr $C12D
        jmp Back
HorizontalLine:
        jsr Spans
        jsr $C118
        jmp Back
IsMseInRegion:
        jsr Spans
        jsr $C2B3
        jmp Back
VerticalLine:                   ; (r3 its lines, r4 its x)
        pha
        lda r4L
        pha
        lda r4H
        pha
        tax
        lda r4L
        jsr Pixels
        sta r4L
        stx r4H
        tsx
        lda $0103,x             ; (the pattern)
        jsr $C121
        pla
        sta r4H
        pla
        sta r4L
        pla
        rts

; BitmapUp: the card's unit in pixels, on a card; the picture as it is.
BitmapUp:
        lda r1L                 ; * 8 units
        ldx #0
        stx r1L
        asl a
        asl a
        asl a
        bcc :+
        inx
:       jsr Pixels
        stx r1L
        lsr r1L
        ror a
        lsr r1L
        ror a
        lsr a
        sta r1L
        jmp $C142

; PutString, PutChar: r11 and the right margin in units; the margin is the
; whole width afterwards, r11 where the text ended.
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
        lda #<639
        sta rightMargin
        lda #>639
        sta rightMargin+1
        lda r11L
        ldx r11H
        jsr Units
        sta r11L
        stx r11H
        rts
TextIn: lda r11L
        ldx r11H
        jsr Pixels
        sta r11L
        stx r11H
        lda rightMargin+1       ; (639, or a caller's in units: ptime.s)
        cmp #>639
        beq @end
        tax
        lda rightMargin
        jsr Pixels
        sta rightMargin
        stx rightMargin+1
@end:   rts

; Flush: the colour matrix on the VDC's cells, when something was written
; there (flushDue): a rectangle for each run of cells of one colour. Destroys
; A, X, Y, r0, r2-r5, r11.
Flush:  lda flushDue
        beq @end
        lda #0
        sta flushDue
        sta cellY
        lda #<COLOR_MATRIX
        sta r0L
        lda #>COLOR_MATRIX
        sta r0H
@row:   ldy #0
@run:   sty cell0
        lda (r0),y
        sta colour
@next:  iny
        cpy #40
        bcs @put
        lda (r0),y
        cmp colour
        beq @next
@put:   sty cell1
        lda r0L
        pha
        lda r0H
        pha
        jsr RunCells
        pla
        sta r0H
        pla
        sta r0L
        ldy cell1
        cpy #40
        bcc @run
        lda r0L
        adc #39                 ; (C set)
        sta r0L
        bcc :+
        inc r0H
:       inc cellY
        lda cellY
        cmp #25
        bcc @row
@end:   rts

; RunCells: the cells cell0 to cell1 - 1 of row cellY in `colour`.
RunCells:
        lda cellY
        asl a
        asl a
        asl a
        sta r2L
        ora #7
        sta r2H
        lda cell0
        jsr CellX
        sta r3L
        stx r3H
        lda cell1
        jsr CellX
        sec
        sbc #1
        bcs :+
        dex
:       sta r4L
        stx r4H
        lda colour
; Colour: the rectangle r2-r4 in colour A, the C64's ink << 4 | paper.
Colour: pha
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
        sta pxL
        pla
        and #$0F
        tax
        lda VdcPaper,x
        ora pxL
        jmp ColorRectangle

; CellX: A/X = the first pixel of the matrix's cell A (0-40), on a cell of the
; VDC: the edge of side list and page (PAGE_CARD) at 128, the last cell to the
; screen's edge.
CellX:  cmp #40
        bcs @edge
        cmp #PAGE_CARD
        beq @page
        ldx #0
        asl a
        asl a
        asl a                   ; (its unit)
        bcc :+
        inx
:       jsr Pixels
        and #$F8
        rts
@page:  lda #128
        ldx #0
        rts
@edge:  lda #<640
        ldx #>640
        rts

; BoxColours (chrome.s Dialog): the cells under a box at GEOS's own place and
; its shadow in pcol. Destroys A, X, Y, r2-r4, r11L.
BoxColours:
        ldx #5
:       lda BoxAt,x
        sta r2L,x
        dex
        bpl :-
        lda r5L                 ; (ColorRectangle takes r5, as GEOS 128's; a
        pha                     ; box's DBGETSTRING and DBGETFILES need it)
        lda r5H
        pha
        lda pcol
        jsr Colour
        pla
        sta r5H
        pla
        sta r5L
        rts
BoxAt:  .byte 32, 135
        .word 2 * 64, 2 * 264 - 1

; The C64's sixteen colours on the VDC's (RGBI), as the desktop's (wide.s
; there): as ink, dark grey is black.
VdcInk: .byte 0, 15, 8, 7, 10, 4, 2, 13, 12, 12, 9, 0, 1, 5, 3, 14
VdcPaper:
        .byte 0, 15, 8, 7, 10, 4, 2, 13, 12, 12, 9, 1, 14, 5, 3, 14

        .segment "BSS"

scale:          .res 1          ; SCALE_*
mouseUnits:     .res 2
units:          .res 4          ; Spans: r3 and r4 as they were
pxL:            .res 1
pxH:            .res 1
flushDue:       .res 1          ; the colour matrix was written
colour:         .res 1
cellY:          .res 1
cell0:          .res 1
cell1:          .res 1
.endif
