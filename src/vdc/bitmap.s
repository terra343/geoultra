; GeoUltra128, 80 columns: BitmapUp, BitmapClip, BitOtherClip. Interface:
; src/inc/vdc.inc. The compacted data as in graphics.s (HG2G2022, "GEOS
; Compacted Bitmap Format"): COUNT 1-127 repeats the next byte COUNT times,
; 128-219 copies the next COUNT-128 bytes, 220-255 repeats the next COUNT-220
; bytes of packets BIGCOUNT times (the byte after COUNT). One stream over
; all lines.
;
; Each line is unpacked into vdcLine first and then drawn, so no VDC
; sequence is open while BitOtherClip's routines of the program run.

        .include "geos.inc"
        .include "vdc.inc"

        .export VdcBitmapUp, VdcBitmapClip, VdcBitOtherClip
        .export twice
        .import VdcEnter, VdcLeave, VdcAppCall13, VdcAppCall14, vdcBusy
        .import RowAddr, RowBits
        .import spCol1, spCount, spL, spR, spLast, row, vdcLine

DOUBLE_B        = $80
PACK_UNIQUE     = 128           ; COUNT from here on: a run of single bytes
PACK_BIG        = 220           ; and from here: a repeated group

        .segment "VDCLODATA"

bmOther:        .res 1          ; $FF: BitOtherClip (data from r13)
bmCount:        .res 1          ; bytes left in the current packet
bmRepeat:       .res 1          ; 0: repeated byte, $80: single bytes
bmValue:        .res 1
bmBig:          .res 1          ; not 0: inside a repeated group
bmBigLeft:      .res 1
bmBigStart:     .res 2
bmBigEnd:       .res 2
bmDouble:       .res 1          ; bit 7: every byte twice as wide
bmHalf:         .res 1          ; $80: bmRight waits
bmRight:        .res 1
bmCol:          .res 1          ; the first byte in the line
bmWidth:        .res 1          ; bytes on the screen
bmLeft:         .res 1          ; the window: bytes left and right of it
bmAfter:        .res 1
bmAbove:        .res 2          ; lines above it

        .segment "VDCLORODATA"

; a nibble with each pixel twice
twice:  .byte $00, $03, $0C, $0F, $30, $33, $3C, $3F
        .byte $C0, $C3, $CC, $CF, $F0, $F3, $FC, $FF

        .segment "VDCLOCODE"

; VdcBitmapUp: r0 = compacted bitmap, r1L = x in cards, r1H = y, r2L = width
; in cards, r2H = height; DOUBLE_B in r1L doubles x, in r2L the width: each
; pixel twice. Per dispBufferOn. What lies right of or below the screen is
; left out. On return r0 is behind the data read, r1H behind the last line,
; r2H 0. Destroys A, X, Y, r5, r6.
VdcBitmapUp:
        jsr VdcEnter
        lda #0
        sta bmOther
        sta bmLeft
        sta bmAfter
        sta bmAbove
        sta bmAbove+1
        beq BitmapDo            ; (always)

; VdcBitmapClip: as VdcBitmapUp, but a window of a larger bitmap: r2 = the
; window's size, r11L, r11H = cards left and right of it, r12 = lines above
; it. With DOUBLE_B in r2L, r11's cards count on the screen, each half a
; byte of the data (as GEOS 128 2.0 does; HG2G: cards of the bitmap).
; VdcBitOtherClip: the same with the data from the program: r13 = routine
; that puts the next byte at (r0), r14 = routine called before each packet
; (it sets r0 to its buffer). On return r12 is 0. Destroy A, X, Y, r5, r6.
VdcBitmapClip:
        lda #0
        .byte $2C               ; bit abs: skips the next lda
VdcBitOtherClip:
        lda #$FF
        pha
        jsr VdcEnter
        pla
        sta bmOther
        lda r11L
        sta bmLeft
        lda r11H
        sta bmAfter
        lda r12L
        sta bmAbove
        lda r12H
        sta bmAbove+1
        lda #0
        sta r12L
        sta r12H

BitmapDo:
        lda #0
        sta bmCount
        sta bmBig
        sta bmHalf
        lda r1L
        bpl :+
        asl                     ; (DOUBLE_B falls out)
:       sta bmCol
        lda r2L
        sta bmDouble
        bpl :+
        asl
:       sta bmWidth
@above: lda bmAbove             ; the lines above the window
        ora bmAbove+1
        beq @line
        lda bmLeft
        jsr Skip
        lda bmWidth
        jsr Skip
        lda bmAfter
        jsr Skip
        lda bmAbove
        bne :+
        dec bmAbove+1
:       dec bmAbove
        jmp @above
@line:  lda bmLeft
        jsr Skip
        ldy #0
@byte:  tya
        pha
        jsr NextByte
        tax
        pla
        tay
        cpy #VDC_LINE           ; (wider than a line: read only)
        bcs :+
        txa
        sta vdcLine,y
:       iny
        cpy bmWidth
        bne @byte
        lda bmAfter
        jsr Skip
        jsr LineShow
        inc r1H
        dec r2H
        bne @line
        jmp VdcLeave

; LineShow: vdcLine to line r1H from byte bmCol on, as much as the screen
; has. Destroys A, X, Y, r5, r6.
LineShow:
        lda r1H
        cmp #VDC_HEIGHT
        bcs @end
        sta row
        lda #VDC_LINE
        sec
        sbc bmCol
        beq @end
        bcc @end
        cmp bmWidth
        bcc :+
        lda bmWidth
:       sta spCount
        tax
        dex
        stx spLast
        lda bmCol
        sta spCol1
        jsr RowAddr
        lda #0                  ; whole bytes only
        sta spL
        sta spR
        jmp RowBits
@end:   rts

; Skip: A bytes of the stream (as they go to the screen) left out. Destroys
; A, X, Y.
Skip:   tax
        beq @end
@byte:  txa
        pha
        jsr NextByte
        pla
        tax
        dex
        bne @byte
@end:   rts

; NextByte: A = the next byte for the screen: a byte of the stream, or half
; of one that is doubled. Destroys X, Y.
NextByte:
        bit bmDouble
        bpl BitmapByte
        bit bmHalf
        bmi @right
        jsr BitmapByte
        tay
        and #$0F
        tax
        lda twice,x
        sta bmRight
        lda #$80
        sta bmHalf
        tya
        lsr
        lsr
        lsr
        lsr
        tax
        lda twice,x
        rts
@right: lda #0
        sta bmHalf
        lda bmRight
        rts

; BitmapByte: A = the next byte of the compacted stream at r0. Destroys X,
; Y. The same steps as graphics.s's.
BitmapByte:
        lda bmCount             ; inside a packet
        beq @packet
        dec bmCount
        bit bmRepeat
        bpl :+
        jmp StreamByte
:       lda bmValue
        rts
@packet:
        lda bmBig               ; the end of a repeated group: again or done
        beq @header
        lda r0L
        cmp bmBigEnd
        bne @header
        lda r0H
        cmp bmBigEnd+1
        bne @header
        dec bmBigLeft
        beq @bigDone
        lda bmBigStart
        sta r0L
        lda bmBigStart+1
        sta r0H
        jmp @header
@bigDone:
        lda #0
        sta bmBig
@header:
        bit bmOther             ; BitOtherClip: r14 before a new packet
        bpl @read               ; (not inside a group)
        lda bmBig
        bne @read
        dec vdcBusy             ; (the VDC is free in the program's code)
        jsr VdcAppCall14
        inc vdcBusy
@read:  jsr StreamByte
        cmp #PACK_BIG
        bcs @big
        cmp #PACK_UNIQUE
        bcs @unique
        sta bmCount
        jsr StreamByte
        sta bmValue
        lda #0
        beq @kind               ; (always)
@unique:
        sbc #PACK_UNIQUE        ; (carry set)
        sta bmCount
        lda #$80
@kind:  sta bmRepeat
        jmp BitmapByte
@big:   sbc #PACK_BIG           ; (carry set)
        pha
        jsr StreamByte
        sta bmBigLeft
        pla
        clc
        adc r0L
        sta bmBigEnd
        lda r0H
        sta bmBigStart+1
        adc #0
        sta bmBigEnd+1
        lda r0L
        sta bmBigStart
        lda #1
        sta bmBig
        jmp @packet

; StreamByte: A = (r0), r0 + 1. BitOtherClip: r13 puts it there first.
; Destroys X, Y.
StreamByte:
        bit bmOther
        bpl :+
        dec vdcBusy
        jsr VdcAppCall13
        inc vdcBusy
:       ldy #0
        lda (r0),y
        inc r0L
        bne :+
        inc r0H
:       rts
