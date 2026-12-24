; GeoUltra128, 80 columns: NormalizeX, GetScanLine, lines, rectangles,
; points and runs of bits (text), on the VDC's bitmap and the background
; screen in block 1. Interface: src/inc/vdc.inc. Written from the HG2G2022
; descriptions; what a routine does with two different screens, and with
; values outside, as seen on GEOS 128 2.0 (tests/vdc/record.py), but
; nothing is drawn outside the screen (GEOS goes on in the next line).
;
; Every line and rectangle goes through Area: Span works out once which
; bytes of a line are touched (spL: mask of a partial first byte, spMid:
; whole bytes, spR: mask of a partial last one), then one row routine draws
; it line by line: RowPattern, RowInvert, RowRecover, RowImprint.
;
; The background screen is the source when it is drawn to (as on the C64):
; the foreground gets its byte with the new pixels.

        .include "geos.inc"
        .include "vdc.inc"

        .export VdcNormalizeX, VdcGetScanLine
        .export VdcHorizontalLine, VdcInvertLine, VdcRecoverLine, VdcVerticalLine
        .export VdcRectangle, VdcFrameRectangle, VdcInvertRectangle
        .export VdcRecoverRectangle, VdcImprintRectangle
        .export VdcDrawPoint, VdcTestPoint, VdcDrawLine, VdcBitRows
        .export Span, RowVdc, RowAddr, RowBits
        .export spX1, spX2, spCol1, spCount, spL, spR, spLast, row, vdcLine
        .import VdcEnter, VdcLeave, VdcSeek, VdcReadAt, VdcWriteAt
        .import vdcParPattern


        .segment "VDCDATA"

spX1:           .res 2          ; Span: the run's first and last pixel
spX2:           .res 2
spCol1:         .res 1          ; its first byte in the line
spCount:        .res 1          ; its bytes,
spLast:         .res 1          ; - 1
spL:            .res 1          ; mask of a partial first byte, 0: none
spMid:          .res 1          ; whole bytes
spR:            .res 1          ; mask of a partial last byte, 0: none
spFirst:        .res 1          ; offset of the first whole byte: 0 or 1
spBlocks:       .res 1          ; FillBack: spMid / 16
row:            .res 1          ; the line
rowLast:        .res 1          ; Area: the last one
patRow:         .res 8          ; the pattern's byte for each line & 7
pat:            .res 1          ; this line's
edgeL:          .res 1          ; a line's new first and last byte
edgeR:          .res 1
old:            .res 1
framePat:       .res 1
vdcLine:        .res VDC_LINE   ; a line's bytes (RowBits, RowInvert)
ptMask:         .res 1          ; the point's bit
ptPat:          .res 1          ; $FF: set, 0: clear
ptRecover:      .res 1          ; bit 7: from the background screen
lineLeft:       .res 2          ; VdcDrawLine: points to do
bitShift:       .res 1          ; VdcBitRows
bitFirst:       .res 1
bitRows:        .res 1

        .segment "VDCRODATA"

leftMask:       .byte $FF, $7F, $3F, $1F, $0F, $07, $03, $01
rightMask:      .byte $80, $C0, $E0, $F0, $F8, $FC, $FE, $FF
bitMask:        .byte $80, $40, $20, $10, $08, $04, $02, $01
colHi:          .byte 0, 32, 64                 ; x high byte: bytes

        .segment "VDCCODE"

; VdcNormalizeX: X = zero page address of an x word: DOUBLE_W doubles it
; (ADD1_W: and one more) in 80 columns; in 40 columns only the bits go.
; Bits 15 and 14 equal: nothing to do. A negative number doubled is not
; HG2G's value but GEOS 128 2.0's (observed, all 65536 words). Destroys A.
VdcNormalizeX:
        lda 1,x
        asl
        eor 1,x
        bpl @end
        bit graphMode
        bpl @narrow
        lda 1,x
        and #>$2000             ; ADD1_W
        cmp #>$2000
        rol 0,x                 ; low byte * 2 + ADD1_W
        lda 1,x
        bpl @negative
        rol
        and #$1F
        sta 1,x
@end:   rts
@negative:
        php                     ; (carry: from the low byte)
        and #$1F
        cmp #$1F                ; bit 12 set and the sum below too big for
        bne :+                  ; 13 bits: one more
        lda 0,x
        ora #1
        sta 0,x
:       plp
        lda 1,x
        rol
        and #$1F
        clc
        adc #>$0200
        ora #$E0
        sta 1,x
        rts
@narrow:
        lda 1,x
        asl                     ; carry: DOUBLE_W set, so a positive number
        lda 1,x
        and #$1F
        bcs :+
        ora #$E0
:       sta 1,x
        rts

; VdcGetScanLine: X = line. Output: r5, r6 = its addresses, by dispBufferOn:
; both screens: r5 in the VDC's RAM, r6 the background screen's in memory;
; one screen: both that one's; none: both the VDC's. A line below the
; screen gives the last one (GEOS 128: an address behind the screens, in
; block 1 inside the kernal). Destroys A.
VdcGetScanLine:
        txa
        cmp #VDC_HEIGHT
        bcc :+
        lda #VDC_HEIGHT - 1
:       sta row
        lda #0
        sta spCol1
        jsr RowAddr
        bit dispBufferOn
        bvc @fore
        bmi @end
        lda r6L                 ; background only
        sta r5L
        lda r6H
        sta r5H
        rts
@fore:  lda r5L
        sta r6L
        lda r5H
        sta r6H
@end:   rts

; RowVdc: r5 = the VDC's address of line `row`, byte spCol1. Also for the
; colour cards (row = card row). Output: A = r5H. Destroys nothing else.
RowVdc:
        lda #0
        sta r5H
        lda row                 ; row * 5 (at most 11 bits)
        asl
        rol r5H
        asl
        rol r5H
        adc row
        bcc :+
        inc r5H
:       .repeat 4               ; * 16
        asl
        rol r5H
        .endrepeat
        adc spCol1
        sta r5L
        lda r5H
        adc #0
        sta r5H
        rts

; RowAddr: r5 as RowVdc, r6 = the same byte of the background screen.
; Destroys A.
RowAddr:
        jsr RowVdc
        lda r5L
        sta r6L
        lda row
        cmp #BACK_SPLIT
        lda r5H
        bcs @lower
        adc #>BACK_UPPER
        sta r6H
        rts
@lower: adc #>(BACK_LOWER - BACK_SPLIT * VDC_LINE) - 1     ; (carry set)
        sta r6H
        rts
        .assert <BACK_UPPER = 0 && <(BACK_LOWER - BACK_SPLIT * VDC_LINE) = 0, error, "RowAddr"

; Span: which bytes the pixels spX1-spX2 touch (sp... above). The ends may
; come in any order, as on GEOS 128; the part right of the screen is left
; out. Output: carry set: nothing on the screen. Destroys A, X, Y.
Span:
        lda spX1
        cmp spX2
        lda spX1+1
        sbc spX2+1
        bcc @order
        ldx #1
@swap:  lda spX1,x
        ldy spX2,x
        sta spX2,x
        tya
        sta spX1,x
        dex
        bpl @swap
@order: lda spX1
        cmp #<VDC_WIDTH
        lda spX1+1
        sbc #>VDC_WIDTH
        bcc :+
        rts
:       lda spX2
        cmp #<VDC_WIDTH
        lda spX2+1
        sbc #>VDC_WIDTH
        bcc @in
        lda #<(VDC_WIDTH - 1)
        sta spX2
        lda #>(VDC_WIDTH - 1)
        sta spX2+1
@in:    ldy spX1+1              ; its bytes
        lda spX1
        lsr
        lsr
        lsr
        ora colHi,y
        sta spCol1
        ldy spX2+1
        lda spX2
        lsr
        lsr
        lsr
        ora colHi,y
        sec
        sbc spCol1
        sta spLast
        tax
        inx
        stx spCount             ; X = whole bytes, so far
        lda spX2                ; the masks
        and #7
        tay
        lda rightMask,y
        sta spR
        lda spX1
        and #7
        tay
        lda leftMask,y
        ldy #0
        cpx #1
        bne @left
        and spR                 ; one byte: one mask
        sty spR
        cmp #$FF
        beq @none
        dex
        iny
        bne @first              ; (always)
@left:  cmp #$FF
        beq @none
        dex
        iny
        .byte $2C               ; bit abs: skips the next lda
@none:  lda #0
@first: sta spL
        sty spFirst
        lda spR
        beq @mid
        cmp #$FF
        bne @right
        lda #0
        sta spR
        beq @mid
@right: dex
@mid:   stx spMid
        txa                     ; FillBack: 16 bytes a pass, the first pass
        lsr                     ; begins at 16 - spMid & 15
        lsr
        lsr
        lsr
        sta spBlocks
        txa
        and #15
        sta old
        asl
        adc old
        eor #$FF
        adc #FILL_UNIT * 16 + 1 ; (carry clear)
        sta fillEntry + 1
        clc
        rts

; AreaOf: spX1, spX2 = r3, r4 normalized; r3 and r4 themselves stay as they
; are, as on GEOS 128. Destroys A, X.
AreaOf: ldx #3
@save:  lda r3,x                ; (r4 follows r3)
        pha
        dex
        bpl @save
        jsr NormR3R4
        ldx #3
@copy:  lda r3,x
        sta spX1,x
        dex
        bpl @copy
        inx
@back:  pla
        sta r3,x
        inx
        cpx #4
        bne @back
        rts
        .assert r4 = r3 + 2 && spX2 = spX1 + 2, error, "AreaOf"

; NormR3R4: destroys A, X.
NormR3R4:
        ldx #r3
        jsr VdcNormalizeX
        ldx #r4
        jmp VdcNormalizeX

; VdcHorizontalLine: A = pattern byte, r3 = x1, r4 = x2, r11L = y.
; Destroys A, X, Y, r5, r6.
VdcHorizontalLine:
        pha
        jsr VdcEnter
        pla
        jsr Horizontal
        jmp VdcLeave

; Horizontal: as VdcHorizontalLine, inside.
Horizontal:
        pha
        lda r11L
        sta row
        sta rowLast
        and #7
        tax
        pla
        sta patRow,x
        jsr AreaOf
        ldx #OP_PATTERN
        jmp Area

; VdcInvertLine, VdcRecoverLine: r3 = x1, r4 = x2, r11L = y. Inverting per
; dispBufferOn (both screens: the background gets the foreground's new
; bytes); recovering: background to foreground whatever it says. Destroy A, X, Y, r5, r6.
VdcInvertLine:
        lda #OP_INVERT
        .byte $2C               ; bit abs: skips the next lda
VdcRecoverLine:
        lda #OP_RECOVER
        pha
        lda r11L
        sta rowLast
        jmp AreaCall

; VdcRectangle: r2L = y1, r2H = y2, r3 = x1, r4 = x2, filled with the
; pattern at vdcParPattern. VdcInvertRectangle, VdcRecoverRectangle,
; VdcImprintRectangle (foreground to background): the same area, as the
; lines. r11L = r2H on return. Destroy A, X, Y, r5, r6.
VdcRectangle:
        ldx #7
@pat:   lda vdcParPattern,x
        sta patRow,x
        dex
        bpl @pat
        lda #OP_PATTERN
        .byte $2C
VdcInvertRectangle:
        lda #OP_INVERT
        .byte $2C
VdcRecoverRectangle:
        lda #OP_RECOVER
        .byte $2C
VdcImprintRectangle:
        lda #OP_IMPRINT
        pha
        lda r2H
        sta rowLast
        lda r2L
AreaCall:                       ; A = first line, rowLast; the op pushed
        sta row
        jsr VdcEnter
        jsr AreaOf
        pla
        tax
        jsr Area
        lda rowLast
        sta r11L
        jmp VdcLeave

; VdcVerticalLine: A = pattern byte (bit 7 for the lines with y & 7 = 0),
; r3L = y1, r3H = y2, r4 = x (normalized on return). Destroys A, X, Y, r5,
; r6.
VdcVerticalLine:
        pha
        jsr VdcEnter
        ldx #r4
        jsr VdcNormalizeX
        lda r3L
        sta row
        lda r3H
        sta rowLast
        ldx #0
        pla
        jsr Vertical
        jmp VdcLeave

; Vertical: A = pattern byte, row, rowLast; x = r3 or r4: X = 0: r4, X =
; r3 - r4: r3.
Vertical:
        pha
        lda r4L,x
        sta spX1
        sta spX2
        lda r4H,x
        sta spX1+1
        sta spX2+1
        ldx #7                  ; each line its own byte: all ones or none
        pla
@bit:   lsr
        tay
        lda #0
        bcc :+
        lda #$FF
:       sta patRow,x
        tya
        dex
        bpl @bit
        ldx #OP_PATTERN
        jmp Area

; VdcFrameRectangle: A = pattern byte, r2L/r2H = y1/y2, r3/r4 = x1/x2
; (r4 is normalized on return). The sides are drawn last. Destroys A, X, Y, r5,
; r6, r11L.
VdcFrameRectangle:
        sta framePat
        jsr VdcEnter
        lda r3H
        pha
        lda r3L
        pha
        jsr NormR3R4
        lda r2L
        jsr @horizontal
        lda r2H
        jsr @horizontal
        ldx #<(r3 - r4)
        jsr @vertical
        ldx #0
        jsr @vertical
        pla
        sta r3L
        pla
        sta r3H
        jmp VdcLeave
@horizontal:
        sta r11L
        lda framePat
        jmp Horizontal
@vertical:
        lda r2L
        sta row
        lda r2H
        sta rowLast
        lda framePat
        jmp Vertical

; --- The lines of an area ----------------------------------------------------

OP_PATTERN      = 0
OP_INVERT       = 1
OP_RECOVER      = 2
OP_IMPRINT      = 3

        .segment "VDCRODATA"
opLo:   .byte <RowPattern, <RowInvert, <RowRecover, <RowImprint
opHi:   .byte >RowPattern, >RowInvert, >RowRecover, >RowImprint
        .segment "VDCCODE"

; Area: row routine X (OP_...) for the lines row to rowLast (a last line
; above the first: down to 255 and on from 0, as GEOS), pixels spX1-spX2.
; Lines below the screen are left out. Destroys A, X, Y, r5, r6.
Area:
        lda opLo,x
        sta rowDo + 1
        lda opHi,x
        sta rowDo + 2
        jsr Span
        bcs areaEnd
areaStart:
        jsr RowAddr
areaRow:
        lda row
        cmp #VDC_HEIGHT
        bcs :+
rowDo:  jsr RowPattern          ; (own code: the row routine)
:       lda row
        cmp rowLast
        beq areaEnd
        jsr RowDown
        bne areaRow
        beq areaStart           ; (from 255 to 0)
areaEnd:
        rts

; RowDown: row + 1, r5 and r6 moved with it. Output: Z set: row is 0 now,
; r5 and r6 are not right. Destroys A.
RowDown:
        clc
        lda r5L
        adc #VDC_LINE
        sta r5L
        bcc :+
        inc r5H
        clc
:       lda r6L
        adc #VDC_LINE
        sta r6L
        bcc :+
        inc r6H
:       inc row
        lda row
        cmp #BACK_SPLIT
        bne @end
        lda r6H                 ; to the second part (carry set)
        adc #SPLIT_PAGES - 1
        sta r6H
@end:   lda row
        rts
SPLIT_PAGES     = >(BACK_LOWER - BACK_UPPER - BACK_SPLIT * VDC_LINE)
        .assert <(BACK_LOWER - BACK_UPPER - BACK_SPLIT * VDC_LINE) = 0, error, "SPLIT_PAGES"

; RowUp: row - 1 the same way (row not 0). Destroys A.
RowUp:
        lda row
        cmp #BACK_SPLIT
        bne :+
        lda r6H                 ; to the first part (carry set)
        sbc #SPLIT_PAGES
        sta r6H
:       dec row
        sec
        lda r5L
        sbc #VDC_LINE
        sta r5L
        bcs :+
        dec r5H
        sec
:       lda r6L
        sbc #VDC_LINE
        sta r6L
        bcs :+
        dec r6H
:       rts

; The row routines: one line at r5/r6. Destroy A, X, Y.

; RowPattern: patRow's byte, per dispBufferOn.
RowPattern:
        lda row
        and #7
        tax
        lda patRow,x
        sta pat
        bit dispBufferOn
        bvc PatNoBack
        ldy #0                  ; the edges, from the background
        lda spL
        beq @right
        lda (r6),y
        eor pat                 ; (new = old ^ ((old ^ pattern) & mask))
        and spL
        eor (r6),y
        sta (r6),y
        sta edgeL
@right: lda spR
        beq @edges
        ldy spLast
        lda (r6),y
        eor pat
        and spR
        eor (r6),y
        sta (r6),y
        sta edgeR
@edges: bit dispBufferOn
        bpl FillBack
        jsr FillFore            ; (first: the VDC goes on by itself
                                ; meanwhile)
; FillBack: the whole bytes of the background screen = pat.
FillBack:
        lda spMid
        beq fillEnd
        ldy spFirst
        ldx spBlocks
        lda pat
        clc
fillEntry:
        bcc @bytes              ; (own code: where the first pass begins)
@bytes:
        .repeat 16
        sta (r6),y
        iny
        .endrepeat
        dex
        bpl @bytes
fillEnd:
        rts
FILL_UNIT       = 3             ; bytes of sta (r6),y and iny

PatNoBack:                      ; (RowPattern; N as dispBufferOn's bit 7)
        bpl fillEnd
        lda spL                 ; the edges, from the VDC
        beq @right2
        ldy #0
        jsr VdcReadAt
        sta old
        eor pat
        and spL
        eor old
        sta edgeL
@right2:
        lda spR
        beq FillFore
        ldy spLast
        jsr VdcReadAt
        sta old
        eor pat
        and spR
        eor old
        sta edgeR

; FillFore: a line into the VDC: edgeL if there is one, spMid times pat,
; edgeR. The whole bytes are the VDC's own work.
FillFore:
        ldy #0
        jsr VdcSeek
        lda spL
        beq @mid
        lda edgeL
        VdcWait
        sta vdcData
@mid:   ldx spMid
        beq @right
        lda pat
        VdcWait
        sta vdcData
        dex
        beq @right
        lda #VDCR_COUNT
        sta vdcAddr
        VdcWait
        stx vdcData
        lda #VDCR_DATA
        sta vdcAddr
@right: lda spR
        beq @end
        lda edgeR
        VdcWait
        sta vdcData
@end:   rts

; RowInvert: per dispBufferOn; both screens: the foreground is the source.
RowInvert:
        bit dispBufferOn
        bpl @backOnly
        ldy #0
        jsr VdcSeek
        lda spL
        beq @mid
        VdcWait
        lda vdcData
        eor spL
        sta vdcLine,y
        iny
@mid:   ldx spMid
        beq @right
@byte:  VdcWait
        lda vdcData
        eor #$FF
        sta vdcLine,y
        iny
        dex
        bne @byte
@right: lda spR
        beq @out
        VdcWait
        lda vdcData
        eor spR
        sta vdcLine,y
@out:   jmp LineOut
@backOnly:
        bvc @end
        ldy #0
        lda spL
        beq @mid2
        eor (r6),y
        sta (r6),y
        iny
@mid2:  ldx spMid
        beq @right2
@byte2: lda (r6),y
        eor #$FF
        sta (r6),y
        iny
        dex
        bne @byte2
@right2:
        lda spR
        beq @end
        eor (r6),y
        sta (r6),y
@end:   rts

; RowBits: spCount bytes of vdcLine, with their edges' other pixels from the
; background (or the only) screen, per dispBufferOn. LineOut: without that.
RowBits:
        ldy #0
        bit dispBufferOn
        bvc @fore
        lda spL                 ; (new = old ^ ((old ^ new) & mask))
        beq @right
        lda vdcLine
        eor (r6),y
        and spL
        eor (r6),y
        sta vdcLine
@right: lda spR
        beq @line
        ldy spLast
        lda vdcLine,y
        eor (r6),y
        and spR
        eor (r6),y
        sta vdcLine,y
@line:  jmp LineOut
@fore:  bpl LineOut             ; (no screen)
        lda spL
        beq @right2
        jsr VdcReadAt
        sta old
        eor vdcLine
        and spL
        eor old
        sta vdcLine
@right2:
        lda spR
        beq LineOut
        ldy spLast
        jsr VdcReadAt
        sta old
        eor vdcLine,y
        and spR
        eor old
        sta vdcLine,y

LineOut:
        bit dispBufferOn
        bvc @fore
        ldy spLast
@back:  lda vdcLine,y
        sta (r6),y
        dey
        bpl @back
@fore:  bit dispBufferOn
        bpl @end
        ldy #0
        jsr VdcSeek
@byte:  lda vdcLine,y
        VdcWait
        sta vdcData
        iny
        cpy spCount
        bne @byte
@end:   rts

; RowRecover: background to foreground.
RowRecover:
        lda spL
        beq @right
        ldy #0
        jsr VdcReadAt
        sta old
        eor (r6),y
        and spL
        eor old
        sta edgeL
@right: lda spR
        beq @out
        ldy spLast
        jsr VdcReadAt
        sta old
        eor (r6),y
        and spR
        eor old
        sta edgeR
@out:   ldy #0
        jsr VdcSeek
        lda spL
        beq @mid
        lda edgeL
        VdcWait
        sta vdcData
        iny
@mid:   ldx spMid
        beq @last
@byte:  lda (r6),y
        VdcWait
        sta vdcData
        iny
        dex
        bne @byte
@last:  lda spR
        beq @end
        lda edgeR
        VdcWait
        sta vdcData
@end:   rts

; RowImprint: foreground to background.
RowImprint:
        ldy #0
        jsr VdcSeek
        lda spL
        beq @mid
        VdcWait
        lda vdcData
        eor (r6),y              ; (kept: the bits outside)
        and spL
        eor (r6),y
        sta (r6),y
        iny
@mid:   ldx spMid
        beq @right
@byte:  VdcWait
        lda vdcData
        sta (r6),y
        iny
        dex
        bne @byte
@right: lda spR
        beq @end
        VdcWait
        lda vdcData
        eor (r6),y
        and spR
        eor (r6),y
        sta (r6),y
@end:   rts

; --- Points --------------------------------------------------------------------

; PointMode: A = the flags of the caller (php): N: recover from the
; background, else C: set, or clear. Destroys A.
PointMode:
        sta ptRecover           ; (N is bit 7 of the flags)
        lsr
        lda #0
        bcc :+
        lda #$FF
:       sta ptPat
        rts

; PointSet: the point r3 (normalized), r11L for Plot: Y = its byte in the
; line, ptMask, row, r5, r6 = its line. Output: carry set: not on the screen
; (nothing set). PointAddr: without that test (x below 2048). Destroys A, X.
PointSet:
        lda r3L
        cmp #<VDC_WIDTH
        lda r3H
        sbc #>VDC_WIDTH
        bcs @end
        lda r11L
        cmp #VDC_HEIGHT
        bcc PointAddr
@end:   rts
PointAddr:
        lda r11L
        sta row
        lda #0
        sta spCol1
        jsr RowAddr
        lda r3L
        and #7
        tay
        lda bitMask,y
        sta ptMask
        lda r3H                 ; x / 8
        sta old
        lda r3L
        lsr old
        ror
        lsr old
        ror
        lsr old
        ror
        tay
        clc
        rts

; Plot: the point of PointSet, by ptPat, ptRecover and dispBufferOn: the
; background is the source when it is drawn to. Destroys A, X; keeps Y.
Plot:
        bit ptRecover
        bmi @recover
        bit dispBufferOn
        bvc @fore
        lda (r6),y
        eor ptPat
        and ptMask
        eor (r6),y
        sta (r6),y
        bit dispBufferOn
        bpl @end
        jmp VdcWriteAt
@fore:  bpl @end                ; (N as dispBufferOn's bit 7)
        jsr VdcReadAt
        sta old
        eor ptPat
@put:   and ptMask
        eor old
        jmp VdcWriteAt
@recover:
        jsr VdcReadAt
        sta old
        eor (r6),y
        jmp @put
@end:   rts

; VdcDrawPoint: r3 = x (normalized on return), r11L = y. N set: recover from
; the background screen; else carry set: set, clear: clear, per
; dispBufferOn. Destroys A, X, Y, r5, r6.
VdcDrawPoint:
        php
        jsr VdcEnter
        ldx #r3
        jsr VdcNormalizeX
        pla
        jsr PointMode
        jsr PointSet
        bcs :+
        jsr Plot
:       jmp VdcLeave

; VdcTestPoint: r3 = x (normalized on return), r11L = y. Output: carry set:
; the pixel is set (in the background screen when dispBufferOn has it);
; clear also for a point not on the screen. Destroys A, X, Y, r5, r6.
VdcTestPoint:
        jsr VdcEnter
        ldx #r3
        jsr VdcNormalizeX
        jsr PointSet
        bcs @off
        bit dispBufferOn
        bvs @back
        jsr VdcReadAt
        .byte $2C               ; bit abs: skips the next lda
@back:  lda (r6),y
        and ptMask
        cmp #1
        jmp VdcLeave
@off:   clc
        jmp VdcLeave

; VdcDrawLine: r3/r11L to r4/r11H; the flags as VdcDrawPoint. A horizontal
; line that is not recovered is a VdcHorizontalLine. Destroys A, X, Y,
; r3-r11 (r3, r4, r11: the ends, perhaps exchanged).
;
; Bresenham, the steps as on the C64 (graphics.s): along the longer way from
; the end with the smaller coordinate; error = 2 * minor - major; negative:
; add 2 * minor, else a step along the other way and add 2 * (minor -
; major). The address and the bit move with the point.
VdcDrawLine:
        php
        jsr VdcEnter
        jsr NormR3R4
        pla
        jsr PointMode
        bit ptRecover
        bmi @any
        lda r11L
        cmp r11H
        bne @any
        lda ptPat
        jsr Horizontal
@leave: jmp VdcLeave
@any:   lda r3H                 ; wild x: nothing (the byte in the line has
        ora r4H                 ; 8 bits)
        cmp #>2048
        bcs @leave
        lda r4L                 ; lineLeft = |dx|, X = $FF when x2 < x1
        sec
        sbc r3L
        sta lineLeft
        lda r4H
        sbc r3H
        sta lineLeft+1
        ldx #0
        bcs :+
        dex
        lda #0
        sbc lineLeft            ; (carry clear: one too many)
        sta lineLeft
        lda #0
        sbc lineLeft+1
        sta lineLeft+1
        inc lineLeft
        bne :+
        inc lineLeft+1
:       ldy #0                  ; r9L = |dy|, Y = $FF when y2 < y1
        lda r11H
        sec
        sbc r11L
        bcs :+
        dey
        eor #$FF
        adc #1
:       sta r9L
        lda lineLeft+1          ; shallow: dx >= dy
        bne @shallow
        lda lineLeft
        cmp r9L
        bcs @shallow

        lda r9L                 ; steep: down; x goes left or right
        ldx lineLeft
        sta lineLeft
        stx r9L
        tya                     ; (y2 < y1: exchange the ends)
        beq :+
        jsr SwapEnds
:       lda r3L
        cmp r4L
        lda r3H
        sbc r4H
        ldx #STEP_RIGHT
        bcc :+                  ; (equal: no step ever comes)
        ldx #STEP_LEFT
:       ldy #STEP_DOWN
        bne @steps              ; (always)
@shallow:
        txa                     ; right; y goes up or down
        beq :+
        jsr SwapEnds
:       ldx #STEP_DOWN
        lda r11H
        cmp r11L
        bcs :+
        ldx #STEP_UP
:       ldy #STEP_RIGHT
@steps: lda stepLo - 1,x
        sta minorStep + 1
        lda stepHi - 1,x
        sta minorStep + 2
        lda stepLo - 1,y
        sta majorStep + 1
        lda stepHi - 1,y
        sta majorStep + 2

        lda #0                  ; r9 = 2 * minor
        sta r9H
        asl r9L
        rol r9H
        lda r9L                 ; r8 = r9 - major
        sec
        sbc lineLeft
        sta r8L
        lda r9H
        sbc lineLeft+1
        sta r8H
        lda r8L                 ; r10 = r8 - major
        sec
        sbc lineLeft
        sta r10L
        lda r8H
        sbc lineLeft+1
        sta r10H
        jsr PointAddr
linePoint:
        cpy #VDC_LINE           ; (outside: only the steps)
        bcs :+
        lda row
        cmp #VDC_HEIGHT
        bcs :+
        jsr Plot
:       lda lineLeft
        bne :+
        lda lineLeft+1
        beq lineEnd
        dec lineLeft+1
:       dec lineLeft
majorStep:
        jsr RowDown             ; (own code)
        bit r8H
        bpl minorStep
        clc
        lda r8L
        adc r9L
        sta r8L
        lda r8H
        adc r9H
        sta r8H
        jmp linePoint
minorStep:
        jsr RowDown             ; (own code)
        clc
        lda r8L
        adc r10L
        sta r8L
        lda r8H
        adc r10H
        sta r8H
        jmp linePoint
lineEnd:
        jmp VdcLeave

STEP_RIGHT      = 1
STEP_LEFT       = 2
STEP_DOWN       = 3
STEP_UP         = 4
        .segment "VDCRODATA"
stepLo: .byte <StepRight, <StepLeft, <RowDown, <RowUp
stepHi: .byte >StepRight, >StepLeft, >RowDown, >RowUp
        .segment "VDCCODE"

StepRight:
        lsr ptMask
        bcc :+
        ror ptMask
        iny
:       rts
StepLeft:
        asl ptMask
        bcc :+
        rol ptMask
        dey
:       rts

; SwapEnds: r3/r11L and r4/r11H exchanged. Destroys A, X; keeps Y.
SwapEnds:
        ldx #1
@byte:  lda r3,x
        pha
        lda r4,x
        sta r3,x
        pla
        sta r4,x
        dex
        bpl @byte
        lda r11L
        ldx r11H
        sta r11H
        stx r11L
        rts

; --- Runs of bits ------------------------------------------------------------------

; VdcBitRows: a block of bits onto the screen, for text: the pixels r3-r4 of
; Y lines from line X on become the source's bits, set or clear; all other
; pixels stay. r3 <= r4, normalized, 0-639: the part of a glyph inside the
; margins. r2 = the source's first byte (in block 1, below $C000), A = the
; bit in it (0-7, 0 is bit 7) for the pixel at r3, r9 = bytes from one line
; of the source to the next (a font's set width). One line: Y = 1. Per
; dispBufferOn, the background as the source of the other pixels in a byte,
; as the text on the C64. Reads at most one byte before and one behind the
; bits it needs. Destroys A, X, Y, r5-r8.
VdcBitRows:
        sta bitFirst
        stx row
        sty bitRows
        jsr VdcEnter
        jsr AreaOf
        jsr Span
        bcs @leave
        lda spX1                ; a line's byte n is made of (r7),n and the
        and #7                  ; one after it, shifted right
        sec
        sbc bitFirst
        ldx #1                  ; r7 = r2 - 1, or r2
        bcs :+
        adc #8
        dex
:       sta bitShift
        stx old
        lda r2L
        sec
        sbc old
        sta r7L
        lda r2H
        sbc #0
        sta r7H
        jsr RowAddr
@row:   lda row
        cmp #VDC_HEIGHT
        bcs @leave
        ldy #0
@byte:  lda (r7),y
        iny
        ldx bitShift
        beq @plain
        sta r8H
        lda (r7),y
        cpx #5
        bcs @left
@r:     lsr r8H
        ror
        dex
        bne @r
        beq @store              ; (always)
@left:  sta r8L                 ; 5-7 to the right: 3-1 to the left
        txa
        eor #7
        tax
        lda r8H
        inx
@l:     asl r8L
        rol
        dex
        bne @l
        beq @store              ; (always)
@plain: lda (r7),y
@store: sta vdcLine - 1,y
        cpy spCount
        bne @byte
        jsr RowBits
        dec bitRows
        beq @leave
        clc
        lda r7L
        adc r9L
        sta r7L
        lda r7H
        adc r9H
        sta r7H
        jsr RowDown
        jmp @row
@leave: jmp VdcLeave
