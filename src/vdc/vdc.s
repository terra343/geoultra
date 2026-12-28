; GeoUltra128, 80 columns: the VDC itself: registers and RAM, the 640 x 200
; bitmap, the colour modes and colour cards. Interface: src/inc/vdc.inc.
; Never (zp),y on the VDC's two addresses: the chip answers wrongly.

        .include "geos.inc"
        .include "vdc.inc"

        .export VdcInit, VdcShow, SetMode, VdcRamType, VdcSetColorMode, VdcColorCard, VdcColorRectangle
        .export VdcSeek, VdcReadAt, VdcWriteAt, VdcPutReg, VdcGetReg, VdcFillPages
        .export VdcEnter, VdcLeave, vdcBusy, vdc64K, vdcPal
        .import VdcTempHideMouse, VdcSpriteInit, Span, RowVdc
        .import spX1, spX2, spCol1, spCount, row

SCREEN_PAGES    = $40           ; the bitmap and the rest of the first 16 KB
HSCROLL_BITMAP  = $80           ; VDCR_HSCROLL: bitmap, no attributes
HSCROLL_COLOR   = $40           ; attributes on
HSCROLL_NEW     = $07           ; the VDC's versions from 1 on: scroll at 7
OFF_COLORS      = $00           ; black on black
MONO_CARD       = $0E           ; the same as a colour card

        .segment "VDCLODATA"

vdcBusy:        .res 1          ; not 0: the VDC is in use (vdc.inc)
vdc64K:         .res 1          ; $80: 64 KB of VDC RAM, 0: 16 KB
vdcPal:         .res 1          ; not 0: 50 Hz
hscroll:        .res 1          ; VDCR_HSCROLL without colour
cardColor:      .res 1
cardLast:       .res 1

        .segment "VDCLOCODE"

; VdcEnter: start of a drawing routine: the VDC taken, the pointer and the
; sprites off the screen. Destroys A, X.
VdcEnter:
        inc vdcBusy
        jmp VdcTempHideMouse

; VdcShow: the 80-column picture on (graphMode, by scr80colors) or black, as
; GEOS 128 has it in 40 columns; register 24 by scr80polar. Its RAM stays.
; Destroys A, X.
VdcShow:
        inc vdcBusy
        lda scr80polar
        ldx #VDCR_CONTROL
        jsr VdcPutReg
        lda #OFF_COLORS
        bit graphMode
        bpl :+
        lda scr80colors
:       inx
        inx
        .assert VDCR_COLORS = VDCR_CONTROL + 2, error, "VdcShow"
        jsr VdcPutReg
                                ; (on into VdcLeave)

; VdcLeave: the VDC given back. Destroys N, Z.
VdcLeave:
        dec vdcBusy
        rts

; VdcPutReg: A to VDC register X. Destroys no register.
VdcPutReg:
        stx vdcAddr
        VdcWait
        sta vdcData
        rts

; VdcGetReg: A = VDC register X.
VdcGetReg:
        stx vdcAddr
        VdcWait
        lda vdcData
        rts

; VdcSeek: the VDC's memory address = r5 + Y, its data register selected.
; Reading after it takes the byte there, writing puts one there; each moves
; on by one. Between reading and writing seek again. Destroys A, X.
VdcSeek:
        ldx #VDCR_ADDR_HI
        stx vdcAddr
        tya
        clc
        adc r5L
        sta seekLo + 1          ; (own code)
        lda r5H
        adc #0
        VdcWait
        sta vdcData
        inx
        stx vdcAddr
seekLo: lda #0
        VdcWait
        sta vdcData
        ldx #VDCR_DATA
        stx vdcAddr
        rts

; VdcReadAt: A = the VDC's byte at r5 + Y. Destroys X.
VdcReadAt:
        jsr VdcSeek
        VdcWait
        lda vdcData
        rts

; VdcWriteAt: A to the VDC's byte at r5 + Y. Destroys A, X.
VdcWriteAt:
        sta writeVal + 1
        jsr VdcSeek
writeVal:
        lda #0
        VdcWait
        sta vdcData
        rts

; VdcFillPages: X pages (1-255) of VDC RAM from r5 on filled with A.
; Destroys X, Y.
VdcFillPages:
        sta @value + 1
        txa
        pha
        ldy #0
        jsr VdcSeek
        pla
        tay
@page:  lda #VDCR_DATA
        sta vdcAddr
@value: lda #0
        VdcWait
        sta vdcData             ; one byte, and 255 more
        ldx #VDCR_COUNT
        lda #255
        jsr VdcPutReg
        dey
        bne @page
        VdcWait                 ; (all done)
        lda @value + 1
        rts

; VdcInit: the VDC from any state to the empty monochrome bitmap, the
; drawing's variables set. Input: A = 0: 60 Hz, else 50 Hz (PAL). Output:
; vdc64K. A's bit 7: a picture at $0000 and its colours at ATTR_CLR2 stay on,
; with the registers they need; bit 6 the VDC's 64 KB, known already (only the
; bitmap may be drawn in until the next VdcInit). The screen is off (black): VdcShow shows it. Destroys A, X, Y, r5.
VdcInit:
        pha
        and #1
        sta vdcPal
        lda #1
        sta vdcBusy             ; (nothing on the screen yet: no VdcEnter)
        ldy #0
        jsr PutRegs
        lda vdcAddr             ; the scroll's zero differs by version
        and #VDC_VERSION
        beq :+
        lda #HSCROLL_NEW
:       ora #HSCROLL_BITMAP
        sta hscroll
        pla
        bmi @keep
        lda #0
        tay
        sta vdc64K
        sta r5L                 ; 64 KB? A mark at 0 stays when a byte at
        sta r5H                 ; every single address bit is written; a
        jsr VdcWriteAt          ; 16 KB chip does not see two of the bits
        lda #1
        sta r5L
@bit:   lda #$FF
        jsr VdcWriteAt
        asl r5L
        rol r5H
        bcc @bit
        jsr VdcReadAt           ; (r5 is 0 again)
        cmp #0
        beq @64
        lda #0
        .byte $2C               ; (bit: skips the lda)
@64:    lda #$80
@ram:   sta vdc64K
        jsr VdcRamType
        lda #0
        ldx #SCREEN_PAGES
        jsr VdcFillPages
        jsr VdcSpriteInit
        lda #VDC_MONO
        jsr SetMode
        jmp VdcLeave
@keep:  asl a
        and #$80
        sta vdc64K
        jsr VdcRamType
        lda #VDC_MONO           ; (for the drawing: no colours changed)
        sta vdcClrMode
        jsr VdcSpriteInit
        jmp VdcLeave

; VdcRamType: register 28, the RAM's addressing, by vdc64K. Destroys A, X.
VdcRamType:
        lda #CHARSET_64K
        bit vdc64K
        bmi :+
        lda #CHARSET_16K
:       ldx #VDCR_CHARSET
        jmp VdcPutReg

; PutRegs: the VDC's registers from initRegs, from offset Y on. Destroys A,
; X, Y.
PutNext:
        lda initRegs + 1,y
        jsr VdcPutReg
        iny
        iny
PutRegs:
        ldx initRegs,y
        bpl PutNext
        rts

; VdcSetColorMode: A = colour mode 0-4. A mode the VDC's RAM is too small
; for, or an unknown one, gives monochrome. A colour mode starts with black
; on light grey in every card (GEOS 128: whatever was there). The timing and
; the picture's place are set again too: a program may have left them changed
; (MahJong VDC writes register 2 when it ends: it takes the status for a
; register's number). Destroys A, X, Y, r5.
VdcSetColorMode:
        pha
        jsr VdcEnter
        pla
        cmp #VDC_MODES
        bcs @mono
        cmp #VDC_CLR2
        bcc @set
        bit vdc64K
        bmi @set
@mono:  lda #VDC_MONO
@set:   jsr SetMode
        jmp VdcLeave

; SetMode: A = a mode the VDC can do. Destroys A, X, Y, r5.
SetMode:
        sta vdcClrMode
        ldy #timingRegs - initRegs
        jsr PutRegs
        lda vdcClrMode
        ldy #0
        sty r5L
        ldx #>ATTR_CLR2
        cmp #VDC_CLR2
        bcs :+
        lda #<ATTR_CLR1
        sta r5L
        ldx #>ATTR_CLR1
:       stx r5H
        ldy vdcClrMode
        beq @addr
        ldx cardPages,y         ; the cards before they are shown
        lda #MONO_CARD
        jsr VdcFillPages
@addr:  lda r5H
        ldx #VDCR_ATTR_HI
        jsr VdcPutReg
        lda r5L
        inx
        jsr VdcPutReg
        ldy vdcClrMode
        lda modeRows,y
        ldx #VDCR_ROWS
        jsr VdcPutReg
        lda modeCell,y
        ldx #VDCR_CELL_LINES
        jsr VdcPutReg
        lda modeRefresh,y
        ldx #VDCR_REFRESH
        jsr VdcPutReg
        lda hscroll
        cpy #VDC_MONO
        beq :+
        ora #HSCROLL_COLOR
:       ldx #VDCR_HSCROLL
        jsr VdcPutReg
        lda vdcPal
        beq :+
        tya
        clc
        adc #VDC_MODES
        tay
:       lda modeTotal,y
        ldx #VDCR_ROWS_TOTAL
        jsr VdcPutReg
        lda modeSync,y
        ldx #VDCR_VSYNC
        jmp VdcPutReg

; CardAddr: r5 = the address of the colour card at x = spCol1 (cards), line
; A; row = its card row. Output: carry set: no card there (monochrome, below
; the screen). Destroys A, X, Y.
CardAddr:
        ldx vdcClrMode
        beq @none
        cpx #VDC_CLR1
        bne :+
        cmp #MODE1_LINES
        bcs @none
:       cmp #VDC_HEIGHT
        bcs @none
        jsr CardRow
        sta row
        jsr RowVdc
        lda vdcClrMode
        cmp #VDC_CLR2
        bcs @upper
        lda r5L
        adc #<ATTR_CLR1
        sta r5L
        lda r5H
        adc #>ATTR_CLR1
        bne @set                ; (always)
@upper: lda r5H
        clc
        adc #>ATTR_CLR2
@set:   sta r5H
        clc
        rts
@none:  sec
        rts

; VdcColorCard: r3 = x (0-639, normalized), r11L = y; carry set: the colour
; card there = A, carry clear: A = the card (0 when there is none).
; Destroys A, X, Y, r5.
VdcColorCard:
        sta cardColor
        php
        jsr VdcEnter
        lda r3L                 ; column, and x inside the screen?
        cmp #<VDC_WIDTH
        lda r3H
        sbc #>VDC_WIDTH
        bcs @none
        lda r3H
        lsr
        sta spCol1
        lda r3L
        ror
        lsr spCol1
        ror
        lsr
        sta spCol1
        lda r11L
        jsr CardAddr
        bcs @none
        ldy #0
        plp
        bcc @get
        lda cardColor
        jsr VdcWriteAt
        jmp VdcLeave
@get:   jsr VdcReadAt
        jmp VdcLeave
@none:  plp
        lda #0
        jmp VdcLeave

; VdcColorRectangle: A = the colour (high nibble: the pixels, low nibble:
; the ground) of all cards that r3-r4 (x, normalized), r2L-r2H (y) touch.
; Destroys A, X, Y, r5, r11L.
VdcColorRectangle:
        sta cardColor
        jsr VdcEnter
        ldx #1
@x:     lda r3,x
        sta spX1,x
        lda r4,x
        sta spX2,x
        dex
        bpl @x
        jsr Span                ; spCol1, spCount
        bcs @done
        lda r2H                 ; the last card's row
        ldx vdcClrMode
        jsr CardRow
        sta cardLast
        lda r2L
        sta r11L
@row:   lda r11L
        jsr CardAddr
        bcs @done
        ldy #0
        jsr VdcSeek
        lda cardColor
        VdcWait
        sta vdcData
        ldx spCount
        dex
        beq @next
        txa
        ldx #VDCR_COUNT
        jsr VdcPutReg
@next:  lda row
        cmp cardLast
        bcs @done
        ldx vdcClrMode
        lda r11L
        adc cardLines,x
        sta r11L
        bcc @row
@done:  jmp VdcLeave

; CardRow: A = line A / the height of a card in mode X. Destroys Y.
CardRow:
        ldy cardShifts,x
        beq @end
@shift: lsr
        dey
        bne @shift
@end:   rts

        .segment "VDCLORODATA"

; By colour mode
cardShifts:     .byte 0, 3, 3, 2, 1             ; line to card
cardLines:      .byte 0, 8, 8, 4, 2
cardPages:      .byte 0, 7, 8, 16, 32           ; pages the cards take
MODE1_LINES     = 176
modeRows:       .byte 25, MODE1_LINES / 8, 25, 50, 100
modeCell:       .byte 7, 7, 7, 3, 1
modeRefresh:    .byte 5, 5, 5, 4, 2
; 60 Hz: 264 lines, then 50 Hz: 312 lines. The sync at line 232 and at line
; 256 as the C128's KERNAL has it, so that the picture stands where BASIC's
; does. (GEOS 128 2.0 has line 224 at 60 Hz (observed): 8 lines too low, #159.)
modeTotal:      .byte $20, $20, $20, $40, $80, $26, $26, $26, 77, 155
modeSync:       .byte $1D, $1D, $1D, $3A, $74, $20, $20, $20, 64, 128

; VDC register, value; $80 ends. The KERNAL's timing for 80 columns (Mapping
; the Commodore 128, "VDC registers"), a bitmap from $0000, 64 KB addressing
; (tested by VdcInit), black.
initRegs:
        .byte VDCR_COLORS, OFF_COLORS
        .byte VDCR_CONTROL, VDC_POLAR
        .byte VDCR_CHARSET, CHARSET_64K
timingRegs:                             ; (SetMode: these again)
        .byte 0, $7E, 1, VDC_LINE, 2, $66, 3, $49
        .byte 5, 0, 8, 0
        .byte 10, $20, 11, $07                  ; no cursor
        .byte 12, 0, 13, 0, 14, 0, 15, 0        ; the bitmap at $0000
        .byte 22, $78, 23, 8
        .byte 27, 0
        .byte 29, $18                           ; no underline
        .byte 34, $7D, 35, $64
        .byte $80
