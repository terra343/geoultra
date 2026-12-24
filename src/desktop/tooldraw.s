; GeoUltra Desktop: the toolbar's drawing and the clock (overlay 5,
; ovl.s; the clock moved here from theme.s on 2026-11-12 for room; split
; from toolbar.s on 2026-11-11 to give the core room). A button's
; bitmap is made when drawn: the frame template with the icon shifted
; into its middle (two lines), or the icon alone (one line). Called only
; from the core's Draw (an overlay calls no other overlay). Own design
; and drawings (the approved mock-up's icons).

        .include "geos.inc"
        .include "desktop.inc"
        .include "texts.inc"

        .import tbMode, topY, Cards
        .import bigOk, tMenu, clockMode, lastMin, lastDay, clockX, TextWidth
        .import DateText, DateCh, DateNum, DateNum2, DateWord, DateEnd, TimeText  ; (dates.s)
        .import dDay, dMon, dYear, dateBuf
        .import spShown, spX, QPut, QDraw0      ; (spool.s: the print queue)
        .export Ov_ToolDraw, Ov_BigInit, Ov_ClockDraw
Ov_ToolDraw = ToolDraw
Ov_BigInit = BigInit
Ov_ClockDraw = ClockDraw

FRAME_ROWS      = 14
FLAT_ROWS       = 8
ICON_ROW        = 3             ; the icon's first row in a frame
DOT_ROWS        = 4             ; a flat group line: 4 dots, 2 px apart

        .assert T_DAY_SAT = T_DAY_SUN + 6 && T_DAY_SAT < 256, error, "tooldraw.s: the weekdays"

        .segment "OV5"

; BigInit (desktop.s, at the start): the icon view's generic 24 x 21
; icons (build/gen/bigicons.inc, tools/dev/mkbigicons.py) into the REU,
; where iconview.s fetches them (bank 6 from $7000: between the overlays
; and the history); bigOk set. Here, not in the core: they cost it
; nothing.
BigInit:
        lda #<BigIcons
        sta r0L
        lda #>BigIcons
        sta r0H
        lda #0
        sta r1L
        sta r2L
        lda #BIG_PAGE
        sta r1H
        lda #>(BIG_N * 64)
        sta r2H
        lda #<(BIG_N * 64)
        sta r2L
        lda #BIG_BANK
        sta r3L
        jsr StashRAM
        lda #1
        sta bigOk
        rts

; ToolDraw: the toolbar drawn (nothing when it is off): its area
; cleared, each button, the line under two-line buttons or the dotted
; lines between the groups of flat ones. Destroys A, X, Y, r0-r4, r11.
ToolDraw:
        lda tbMode
        cmp #TB_OFF
        bne :+
        rts
:       lda #0
        jsr SetPattern
        lda #TB_Y
        sta r2L
        ldx topY
        dex
        stx r2H
        jsr Across
        jsr Rectangle
        lda #0
        sta at
@button:
        jsr Make
        ldx at
        lda Cards,x
.if COLS80
        ora #$80                ; DOUBLE_B: its place, not its width
.endif
        sta r1L
        lda #TB_Y
        sta r1H
        lda #<bits
        sta r0L
        lda #>bits
        sta r0H
        lda #2 + 2 * COLS80
        sta r2L
        lda #FRAME_ROWS
        ldx tbMode
        beq :+
        lda #FLAT_ROWS
:       sta r2H
        jsr $C142               ; BitmapUp
        inc at
        lda at
        cmp #TB_BUTTONS
        bcc @button
        lda tbMode              ; two lines: a line under the buttons
        bne @dots
        ldx topY
        dex
        stx r11L
        jsr Across
        lda #$FF
        jmp HorizontalLine
@dots:  ldx #GROUPS_N - 2       ; one line: dots between the groups
@group: stx at
        lda GroupLine,x         ; (x: a card's start + 4, in the gap)
        asl a
        asl a
        asl a
        clc
        adc #4
        sta r3L
        lda #0
        sta r3H
        lda #TB_Y
        sta r11L
@dot:   jsr DrawPoint1
        lda r11L
        clc
        adc #2
        sta r11L
        cmp #TB_Y + 2 * DOT_ROWS
        bcc @dot
        ldx at
        dex
        bpl @group
        rts

; DrawPoint1: a black point at r3 (x), r11L (y). Keeps r3, r11L.
DrawPoint1:
        sec                     ; (C set: drawn; N clear: in black)
.if COLS80
        lda r3H
        pha
        ora #$80                ; DOUBLE_W: the unit's first pixel
        sta r3H
        lda #0                  ; (C still set)
        jsr DrawPoint
        pla
        sta r3H
        rts
.else
        lda #0
        jmp DrawPoint
.endif

.if COLS80
; Make (80 columns): bits = button `at`'s compacted bitmap, four bytes a row:
; two lines, the frame and the icon 6 pixels in (rows 3-10); one line, the
; icon alone, as far in. Destroys A, X, Y, r4.
Make:   lda #$80 + 4 * FRAME_ROWS
        ldx tbMode
        beq :+
        lda #$80 + 4 * FLAT_ROWS
:       sta bits
        ldx #4 * FRAME_ROWS - 1 ; the frame (or zeros)
@t:     lda Frame,x
        ldy tbMode
        beq :+
        lda #0
:       sta bits + 1,x
        dex
        bpl @t
        inx
        stx r4H                 ; r4 = the icon: Icons + at * 16
        lda at
        asl a
        asl a
        asl a
        asl a
        rol r4H
        clc
        adc #<Icons
        sta r4L
        lda r4H
        adc #>Icons
        sta r4H
        ldx #4 * ICON_ROW       ; its first row's left byte in the frame
        lda tbMode
        beq :+
        ldx #0
:       ldy #0
@row:   lda (r4),y
        sta shift
        iny
        lda #0
        sta shift + 2
        lda (r4),y
        iny
        sty tmp
        ldy #6
@bit:   lsr shift
        ror a
        ror shift + 2
        dey
        bne @bit
        ora bits + 2,x
        sta bits + 2,x
        lda shift
        ora bits + 1,x
        sta bits + 1,x
        lda shift + 2
        ora bits + 3,x
        sta bits + 3,x
        inx
        inx
        inx
        inx
        ldy tmp
        cpy #16
        bcc @row
        rts
.else
; Make: bits = button `at`'s compacted bitmap: two lines, the frame
; template and the icon 3 pixels in (rows 3-10); one line, the icon
; alone, 4 pixels in. Destroys A, X, Y, r4.
Make:   lda #$80 + 2 * FRAME_ROWS  ; (a unique packet: its length)
        ldx tbMode
        beq :+
        lda #$80 + 2 * FLAT_ROWS
:       sta bits
        ldx #2 * FRAME_ROWS - 1 ; the template (or zeros)
@t:     lda Frame,x
        ldy tbMode
        beq :+
        lda #0
:       sta bits + 1,x
        dex
        bpl @t
        lda at                  ; r4 = the icon: Icons + at * 8
        asl a
        asl a
        asl a
        clc
        adc #<Icons
        sta r4L
        lda #>Icons
        adc #0
        sta r4H
        ldy #0
        ldx #2 * ICON_ROW       ; its first row's left byte in the frame
        lda tbMode
        beq @row
        ldx #0
@row:   lda (r4),y
        sta shift
        lda #0
        sta shift + 1
        lda tbMode              ; framed: 3 pixels right, flat: 4
        beq :+
        lsr shift
        ror shift + 1
:       lsr shift
        ror shift + 1
        lsr shift
        ror shift + 1
        lsr shift
        ror shift + 1
        lda shift
        ora bits + 1,x
        sta bits + 1,x
        lda shift + 1
        ora bits + 2,x
        sta bits + 2,x
        inx
        inx
        iny
        cpy #8
        bcc @row
        rts
.endif

; Across: r3-r4 = x 0 to 319.
Across: lda #0
        sta r3L
        sta r3H
        lda #<SCREEN_RIGHT
        sta r4L
        lda #>SCREEN_RIGHT
        sta r4H
        rts

GROUPS_N = 5
GroupLine:      .byte 9, 14, 21, 34     ; the gaps' cards (flat: dots)

.if COLS80
; The frame (26 x 12 pixels, a shadow right and below) and the icons
; (tools/dev/mkicons80.py: 14 x 8).
Frame:  .byte $00, $00, $00, $00
        .byte $FF, $FF, $FF, $C0
        .byte $C0, $00, $00, $C0
        .repeat 9
        .byte $C0, $00, $00, $F0
        .endrepeat
        .byte $FF, $FF, $FF, $F0
        .byte $1F, $FF, $FF, $F0
        .assert * - Frame = 4 * FRAME_ROWS, error, "the frame's rows"
        .include "icons80.inc"
Icons:  TOOLS80
        .assert * - Icons = 16 * TB_BUTTONS, error, "an icon per button"
.else
; The frame (16 x 14: rounded corners, a shadow right and below).
Frame:  .byte $00, $00, $7F, $F8, $80, $06, $80, $06, $80, $06, $80, $06
        .byte $80, $06, $80, $06, $80, $06, $80, $06, $80, $06, $80, $06
        .byte $7F, $FA, $7F, $FE

; The icons, 8 x 8, rows top to bottom (the approved mock-up).
Icons:  .byte $00, $20, $60, $FE, $60, $20, $00, $00    ; back
        .byte $00, $08, $0C, $FE, $0C, $08, $00, $00    ; forward
        .byte $10, $38, $7C, $FE, $38, $38, $38, $00    ; up
        .byte $06, $0C, $0C, $18, $30, $30, $60, $00    ; root "/"
        .byte $FE, $00, $10, $38, $7C, $10, $10, $00    ; top
        .byte $10, $10, $7C, $38, $10, $00, $FE, $00    ; end
        .byte $EE, $EE, $EE, $00, $EE, $EE, $EE, $00    ; view
        .byte $FF, $99, $99, $99, $99, $99, $FF, $00    ; two panes
        .byte $3A, $46, $8E, $80, $82, $44, $38, $00    ; refresh
        .byte $70, $8F, $81, $91, $B9, $91, $FF, $00    ; new folder
        .byte $38, $54, $82, $92, $92, $54, $38, $00    ; info
        .byte $AA, $01, $80, $01, $80, $01, $55, $00    ; select all
        .byte $F0, $9E, $92, $92, $F2, $12, $1E, $00    ; copy
        .byte $38, $EE, $82, $BA, $82, $BA, $FE, $00    ; paste
        .byte $38, $FE, $44, $54, $54, $54, $38, $00    ; delete
        .byte $60, $FE, $60, $00, $0C, $FE, $0C, $00    ; settings: two sliders
        .byte $00, $40, $20, $10, $20, $4E, $00, $00    ; gush: a ">_" prompt
        .assert * - Icons = 8 * TB_BUTTONS, error, "an icon per button"
.endif


; --- The clock (moved from theme.s; called from ClockTick, Draw and the
; clock menu, all in MainLoop) ----------------------------------------

; ClockDraw: "Wed 11 Nov 2026  21:42" right in the menu bar (menubar
; style clock; the user's format, 2026-11-11), from GEOS's date and time,
; the date in the format and language in use (dates.s). A new minute
; (ClockTick) draws the time only, over the old one: wiped and written
; again whole it flickered (the user's C128, 2026-12-25), and the date
; moved, as a "1" is narrower. All of it when the bar was painted (lastMin
; $FF: desktop.s DrawBar), on another day, with the print queue's indicator
; shown, or when called without a new minute (the menu). Destroys
; r0-r15's usual ones.
ClockDraw:
        lda tMenu
        cmp #ST_CLOCK
        beq :+
        jmp QDraw0              ; (no clock: the print queue's indicator)
:       lda lastMin
        ldx minutes
        stx lastMin
        cmp #$FF
        beq @all
        cmp minutes
        beq @all
        lda clockMode
        cmp #CLOCK_OFF
        beq @all
        lda day
        cmp lastDay
        bne @all
        lda spShown
        beq ClockTime
@all:   jsr ClockClear
        lda day
        sta lastDay
        lda clockMode
        cmp #CLOCK_OFF
        bne :+
        jmp QPut
:       jsr ClockField
        jsr Weekday             ; the date, up to the time's place
        ldy #0
        clc
        adc #T_DAY_SUN
        jsr DateWord
        lda #' '
        jsr DateCh
        lda day
        sta dDay
        lda month
        sta dMon
        lda year
        sta dYear
        sec                     ; (the year in four digits)
        jsr DateText
        lda #' '
        jsr DateCh
        jsr DateCh
        ldx #<fieldX
        jsr ClockPlace
        lda r11L
        sta clockX              ; (ClockClear's left edge next time)
        lda r11H
        sta clockX+1
        jsr ClockPut
        jsr ClockTime
        jmp QPut                ; (the indicator left of it: its place was
                                ; cleared with the clock's)

; ClockTime: the time, to the bar's right edge; what an older, wider one
; had left of it in its place cleared.
ClockTime:
        jsr ClockField
        lda hour
        ldx minutes
        jsr TimeAt
        lda r11L
        pha
        lda r11H
        pha
        sta r4H                 ; (up to the first column of the new one,
        lda r11L                ; which goes over it)
        sta r4L
        lda fieldX
        sta r3L
        lda fieldX+1
        sta r3H
        jsr ClockWipe           ; (Rectangle destroys r11)
.if COLS80
        lda #<315               ; (its end may be half a unit further left)
        sta r3L
        sta r4L
        lda #>315
        sta r3H
        sta r4H
        jsr ClockWipe
.endif
        pla
        sta r11H
        pla
        sta r11L
        ; (falls into ClockPut)

; ClockPut: dateBuf drawn at r11.
ClockPut:
        lda #10
        sta r1H
        lda #<dateBuf
        sta r0L
        lda #>dateBuf
        sta r0H
        jmp PutString

; ClockField: fieldX = the left edge of the time's place, that of the widest
; time: "00:00" or "10:00 pm" (in the system fonts 0 is as wide as any digit,
; 1, 2, 3 and 5 are narrower).
ClockField:
        lda #0
        bit GU_HOURS
        bpl :+
        lda #22
:       ldx #0
        jsr TimeAt
        lda r11L
        sta fieldX
        lda r11H
        sta fieldX+1
        rts

; TimeAt: the time A, X (minutes) in dateBuf, r11 = its left edge, ending at
; x 316.
TimeAt: ldy #0
        jsr TimeText
        ldx #<rightX
; ClockPlace: dateBuf (ended here, at Y) and r11 = its left edge when it ends
; at the word X points to (fieldX or rightX: in one page).
        .assert >fieldX = >rightX, lderror, "ClockPlace: one page"
ClockPlace:
        txa
        pha
        jsr DateEnd
        lda #<dateBuf
        sta r0L
        lda #>dateBuf
        sta r0H
        jsr TextWidth
        pla
        sta r0L
        lda #>rightX
        sta r0H
        ldy #0
        lda (r0),y
        sec
        sbc r2L
        sta r11L
        iny
        lda (r0),y
        sbc r2H
        sta r11H
        rts

rightX:         .word 316
fieldX:         .word 0

GU_HOURS        = $C0F0         ; guHours (dates.s): $80 9:42 pm
CLOCK_X0        = 200           ; the clear's left edge before a first text

; ClockClear: the clock's place in the menu bar cleared, from the last
; text's left edge (clockX: a wider text starts left of CLOCK_X0) to the
; edge.
ClockClear:
        lda #<318
        sta r4L
        lda #>318
        sta r4H
        lda clockX
        sta r3L
        lda clockX+1
        sta r3H
        lda spShown             ; the print queue's indicator too (left of
        beq ClockWipe           ; the clock, spool.s)
        lda spX
        sta r3L
        lda spX+1
        sta r3H
; ClockWipe: the bar from r3 to r4.
ClockWipe:
        lda #0
        jsr SetPattern
        lda #1
        sta r2L
        lda #12
        sta r2H
        jmp Rectangle

; Weekday: A = the day of the week of GEOS's date (0 Sunday), for 2000
; to 2099: (y + y / 4 + Month[m] + d) mod 7 with y one less in January
; and February (Sakamoto's method; 2000's own offset folds to 0, 1999's
; to 5 when y would go below 0).
Weekday:
        lda year
        ldx month
        cpx #3
        bcs @y
        sec
        sbc #1
        bcs @y
        lda #5                  ; (January or February 2000: 1999)
        bne @md
@y:     sta tmp
        lsr a
        lsr a
        clc
        adc tmp
@md:    ldx month
        clc
        adc MonthOff-1,x
        clc
        adc day
@mod:   cmp #7
        bcc @end
        sbc #7
        bcs @mod
@end:   rts

MonthOff:       .byte 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4

.include "bigicons.inc"
        .assert BIG_N * 64 <= $1C0, error, "big icons: into the palette kept at $FFC0 (themefile.s PalKeep)"

; Scratch while drawing (overlay data: fetched anew with the overlay).
bits:           .res 1 + (2 + 2 * COLS80) * FRAME_ROWS ; a button's compacted bitmap
shift:          .res 2 + COLS80
at:             .res 1
tmp:            .res 1
